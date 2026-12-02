-- Клиент «Разгребать Снег»: управление инструментами, интерфейс, эффекты,
-- барьеры и таблички участков.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script:WaitForChild("UI"))
local Effects = require(script:WaitForChild("Effects"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local zonesFolder = workspace:WaitForChild("Zones")

local state = nil

---------------------------------------------------------------------------
-- Барьеры и таблички участков
---------------------------------------------------------------------------
local zoneBoards = {}

local function applyZoneLocks()
	if not state then
		return
	end
	for _, cfg in ipairs(Config.Zones) do
		local folder = zonesFolder:FindFirstChild(cfg.Id)
		local barrier = folder and folder:FindFirstChild("Barrier")
		if barrier then
			local unlocked = state.Zones[cfg.Id] == true
			for _, p in ipairs(barrier:GetDescendants()) do
				if p:IsA("BasePart") then
					-- Локальное изменение: для этого игрока стена исчезает
					p.CanCollide = not unlocked
					p.Transparency = unlocked and 1 or 0.55
				elseif p:IsA("ProximityPrompt") then
					p.Enabled = not unlocked
				end
			end
		end
	end
end

local function buildZoneBoards()
	for _, cfg in ipairs(Config.Zones) do
		local folder = zonesFolder:WaitForChild(cfg.Id)
		local sign = folder:WaitForChild("Sign")
		local bb = Instance.new("BillboardGui")
		bb.Name = "ZoneInfo"
		bb.Size = UDim2.fromOffset(220, 64)
		bb.StudsOffset = Vector3.new(0, 3.6, 0)
		bb.MaxDistance = 140
		bb.LightInfluence = 0
		bb.Adornee = sign
		bb.Parent = player:WaitForChild("PlayerGui")

		local bg = Instance.new("Frame")
		bg.Size = UDim2.fromScale(1, 1)
		bg.BackgroundColor3 = Color3.fromRGB(28, 40, 62)
		bg.BackgroundTransparency = 0.2
		bg.Parent = bb
		Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 10)

		local text = Instance.new("TextLabel")
		text.BackgroundTransparency = 1
		text.Size = UDim2.new(1, -12, 0, 36)
		text.Position = UDim2.fromOffset(6, 2)
		text.Font = Enum.Font.GothamBold
		text.TextColor3 = Color3.fromRGB(240, 246, 255)
		text.TextScaled = true
		text.Parent = bg

		local barBg = Instance.new("Frame")
		barBg.Size = UDim2.new(1, -16, 0, 14)
		barBg.Position = UDim2.new(0, 8, 1, -20)
		barBg.BackgroundColor3 = Color3.fromRGB(50, 60, 80)
		barBg.Parent = bg
		Instance.new("UICorner", barBg).CornerRadius = UDim.new(0, 6)

		local fill = Instance.new("Frame")
		fill.Size = UDim2.fromScale(0, 1)
		fill.BackgroundColor3 = Color3.fromRGB(110, 220, 130)
		fill.Parent = barBg
		Instance.new("UICorner", fill).CornerRadius = UDim.new(0, 6)

		zoneBoards[cfg.Id] = { folder = folder, cfg = cfg, text = text, fill = fill }
	end
end

local function updateZoneBoards()
	local now = workspace:GetServerTimeNow()
	for _, b in pairs(zoneBoards) do
		local clean = b.folder:GetAttribute("Clean") or 0
		local restUntil = b.folder:GetAttribute("RestUntil") or 0
		local unlocked = state and state.Zones[b.cfg.Id]
		b.fill.Size = UDim2.fromScale(math.clamp(clean, 0, 1), 1)
		b.fill.BackgroundColor3 = clean >= Config.ZoneCompleteRatio and Color3.fromRGB(255, 210, 80)
			or Color3.fromRGB(110, 220, 130)
		if not unlocked then
			b.text.Text = string.format("🔒 %s\n%s монет", b.cfg.Name, UI.FormatNumber(b.cfg.Price))
		elseif restUntil > now then
			b.text.Text = string.format("%s\n✨ Чисто! Снег через %d с", b.cfg.Name, math.ceil(restUntil - now))
		else
			b.text.Text = string.format("%s\nЧисто: %d%%", b.cfg.Name, math.floor(clean * 100))
		end
	end
end

---------------------------------------------------------------------------
-- Инструменты
---------------------------------------------------------------------------
local holding = false
local loopRunning = false

local function swingShovel(tool)
	local original = tool:GetAttribute("BaseGrip")
	if not original then
		tool:SetAttribute("BaseGrip", tool.Grip)
		original = tool.Grip
	end
	local down = original * CFrame.Angles(math.rad(-20), 0, 0)
	local t1 = TweenService:Create(tool, TweenInfo.new(0.12, Enum.EasingStyle.Quad), { Grip = down })
	t1:Play()
	t1.Completed:Once(function()
		if tool.Parent then
			TweenService:Create(tool, TweenInfo.new(0.18, Enum.EasingStyle.Quad), { Grip = original }):Play()
		end
	end)
end

local function startUsing(tool)
	holding = true
	if loopRunning then
		return
	end
	loopRunning = true
	local cfg = Config.GetTool(tool:GetAttribute("ToolId"))
	local jet = cfg and cfg.Kind == "Blow" and Effects.AttachBlowerEmitter(tool)
	task.spawn(function()
		while holding and cfg and tool.Parent == player.Character do
			Remotes.UseTool:FireServer()
			if cfg.Kind == "Scoop" then
				swingShovel(tool)
			elseif jet then
				jet.Enabled = true
			end
			task.wait(cfg.Cooldown)
		end
		if jet then
			jet.Enabled = false
		end
		loopRunning = false
	end)
end

local function stopUsing()
	holding = false
end

local function hookTool(tool)
	if not tool:IsA("Tool") or tool:GetAttribute("Hooked") then
		return
	end
	tool:SetAttribute("Hooked", true)
	tool.Activated:Connect(function()
		startUsing(tool)
	end)
	tool.Deactivated:Connect(stopUsing)
	tool.Unequipped:Connect(stopUsing)
end

local function onCharacter(char)
	holding = false
	char.ChildAdded:Connect(hookTool)
	for _, c in ipairs(char:GetChildren()) do
		hookTool(c)
	end
	-- Подсказка
	task.delay(2, function()
		local load = player:GetAttribute("Load") or 0
		if load == 0 then
			UI.Notify("Возьми лопату (клавиша 1) и зажми ЛКМ, чтобы чистить снег", "info")
		end
	end)
end

player.CharacterAdded:Connect(onCharacter)
if player.Character then
	onCharacter(player.Character)
end

-- Горячая клавиша магазина
UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end
	if input.KeyCode == Enum.KeyCode.B then
		UI.ToggleShop()
	end
end)

---------------------------------------------------------------------------
-- Интерфейс и состояние
---------------------------------------------------------------------------
UI.Build(function(action, id)
	local ok, msg = Remotes.ShopAction:InvokeServer(action, id)
	UI.Notify(msg or "Ошибка", ok and "good" or "warn")
end)

local function onState(s)
	state = s
	UI.SetState(s)
	applyZoneLocks()
end

Remotes.State.OnClientEvent:Connect(onState)
task.spawn(function()
	local s = Remotes.GetState:InvokeServer()
	if s and not state then
		onState(s)
	end
end)

local function onLoadChanged()
	UI.SetLoad(player:GetAttribute("Load") or 0, player:GetAttribute("Capacity") or Config.BaseCapacity)
end
player:GetAttributeChangedSignal("Load"):Connect(onLoadChanged)
player:GetAttributeChangedSignal("Capacity"):Connect(onLoadChanged)
onLoadChanged()

Remotes.Notify.OnClientEvent:Connect(function(text, kind)
	UI.Notify(text, kind)
end)
Remotes.OpenShop.OnClientEvent:Connect(function()
	UI.OpenShop()
end)

-- Монеты от снегоуборщика приходят часто — собираем их в одну всплывашку
local pendingCoins = 0
local coinFlushScheduled = false
Remotes.Fx.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "scoop" then
		Effects.Scoop(a, b)
	elseif kind == "throw" then
		Effects.Throw(a, b, c)
	elseif kind == "cleared" then
		Effects.Cleared(a, b)
	elseif kind == "coins" then
		pendingCoins = pendingCoins + a
		if not coinFlushScheduled then
			coinFlushScheduled = true
			task.delay(0.4, function()
				coinFlushScheduled = false
				if pendingCoins > 0 then
					UI.CoinPopup(pendingCoins)
					pendingCoins = 0
				end
			end)
		end
	end
end)

---------------------------------------------------------------------------
-- Погода
---------------------------------------------------------------------------
Effects.StartSnowfall()
workspace:GetAttributeChangedSignal("Blizzard"):Connect(function()
	Effects.SetBlizzard(workspace:GetAttribute("Blizzard") == true)
end)
if workspace:GetAttribute("Blizzard") then
	Effects.SetBlizzard(true)
end

---------------------------------------------------------------------------
buildZoneBoards()
task.spawn(function()
	while true do
		updateZoneBoards()
		task.wait(0.5)
	end
end)
