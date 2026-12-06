-- Клиент «Разгребать Снег»: управление инструментами, интерфейс, эффекты,
-- барьеры и таблички участков.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local UI = require(script:WaitForChild("UI"))
local Effects = require(script:WaitForChild("Effects"))
local Sounds = require(script:WaitForChild("Sounds"))
local Pets = require(script:WaitForChild("Pets"))
local Social = require(script:WaitForChild("Social"))
local Hatch = require(script:WaitForChild("Hatch"))
local Style = require(script:WaitForChild("Style"))
local Backpacks = require(script:WaitForChild("Backpacks"))
local Beacons = require(script:WaitForChild("Beacons"))
local Motion = require(script:WaitForChild("Motion"))
local Ambient = require(script:WaitForChild("Ambient"))
local VehicleFx = require(script:WaitForChild("VehicleFx"))
local Dialog = require(script:WaitForChild("Dialog"))

local player = Players.LocalPlayer
local Remotes = ReplicatedStorage:WaitForChild("Remotes")
local zonesFolder = workspace:WaitForChild("Zones")

local state = nil

---------------------------------------------------------------------------
-- Барьеры и таблички участков
---------------------------------------------------------------------------
local zoneBoards = {}
local knownUnlocked = nil -- [zoneId] = true; nil до первого состояния

local function applyZoneLocks()
	if not state then
		return
	end
	local first = knownUnlocked == nil
	knownUnlocked = knownUnlocked or {}
	for _, cfg in ipairs(Config.Zones) do
		local folder = zonesFolder:FindFirstChild(cfg.Id)
		local barrier = folder and folder:FindFirstChild("Barrier")
		if barrier then
			local unlocked = state.Zones[cfg.Id] == true
			if unlocked and not knownUnlocked[cfg.Id] and not first then
				Sounds.Play("Unlock")
				Motion.Shake(0.45, 0.5)
			end
			knownUnlocked[cfg.Id] = unlocked or nil
			for _, p in ipairs(barrier:GetDescendants()) do
				if p:IsA("BasePart") then
					-- Локальное изменение: для этого игрока стена исчезает
					p.CanCollide = not unlocked
					p.Transparency = unlocked and 1 or (p:GetAttribute("LockedT") or 0.55)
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
			b.text.Text = string.format("%s\nОткрыть за %s", b.cfg.Name, UI.FormatNumber(b.cfg.Price))
		elseif restUntil > now then
			b.text.Text = string.format("%s\nЧисто. Новый снег через %d с", b.cfg.Name, math.ceil(restUntil - now))
		else
			b.text.Text = string.format("%s\nУбрано %d%%", b.cfg.Name, math.floor(clean * 100))
		end
	end
end

---------------------------------------------------------------------------
-- Инструменты
---------------------------------------------------------------------------
local holding = false
local loopRunning = false

local function startUsing(tool)
	holding = true
	if loopRunning then
		return
	end
	loopRunning = true
	local cfg = Config.GetTool(tool:GetAttribute("ToolId"))
	if cfg and cfg.Kind == "Plow" then
		loopRunning = false -- техника собирает снег сама, кликать не нужно
		return
	end
	local jet = cfg and cfg.Kind == "Blow" and Effects.AttachBlowerEmitter(tool)
	task.spawn(function()
		while holding and cfg and tool.Parent == player.Character do
			-- мышью: копаем, только пока левая кнопка правда зажата
			local last = UserInputService:GetLastInputType()
			if last == Enum.UserInputType.MouseButton1 or last == Enum.UserInputType.MouseMovement then
				if not UserInputService:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then
					holding = false
					break
				end
			end
			Remotes.UseTool:FireServer()
			if cfg.Kind == "Scoop" then
				-- Взмах — только рукой и корпусом. Хват (Tool.Grip) не трогаем:
				-- при каждом его изменении Roblox заново приваривает лопату к руке,
				-- и она дёргалась при копании.
				Motion.Swing(player.Character)
			elseif jet then
				jet.Enabled = true
				Sounds.SetBlowing(true)
				Motion.Shake(0.07, cfg.Cooldown + 0.15)
			end
			task.wait(cfg.Cooldown)
		end
		if jet then
			jet.Enabled = false
			Sounds.SetBlowing(false)
		end
		loopRunning = false
	end)
end

local function stopUsing()
	holding = false
end

-- Окно свернули или открыли меню Roblox — кнопку уже никто не держит, но
-- «отпускания» игра не получает. Иначе копание шло само при свёрнутой игре.
UserInputService.WindowFocusReleased:Connect(stopUsing)
GuiService.MenuOpened:Connect(stopUsing)

local plowHintShown = false

local function hookTool(tool)
	if tool:IsA("Tool") and tool:GetAttribute("Kind") == "Plow" and not plowHintShown then
		plowHintShown = true
		UI.Notify("Просто езжай по снегу: отвал соберёт его сам, а у грузовика машина сдаст снег", "info", "tools")
	end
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

-- Текст подсказки под устройство игрока
local function controlsHint()
	local last = UserInputService:GetLastInputType()
	if last == Enum.UserInputType.Touch
		or (UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled) then
		return "Зажми палец на снегу, чтобы копать"
	end
	if last.Name:find("Gamepad") or (UserInputService.GamepadEnabled and not UserInputService.KeyboardEnabled) then
		return "Подойди к снегу и держи R2"
	end
	return "Подойди к снегу и держи левую кнопку мыши"
end

local function onCharacter(char)
	holding = false
	char.ChildAdded:Connect(hookTool)
	for _, c in ipairs(char:GetChildren()) do
		hookTool(c)
	end
	-- Подсказка новичку (лопату сервер сам даёт в руки)
	task.delay(2, function()
		local load = player:GetAttribute("Load") or 0
		local newbie = not state or (state.TotalSnow or 0) < 30
		if load == 0 and newbie then
			UI.Notify(controlsHint(), "info", "tools")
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
		UI.ToggleShop("клавиша B")
	end
end)

---------------------------------------------------------------------------
-- Интерфейс и состояние
---------------------------------------------------------------------------
UI.Build(function(action, id)
	local ok, msg, petId, isNew = Remotes.ShopAction:InvokeServer(action, id)
	if ok and action == "HatchEgg" then
		local shopWasOpen = UI.CloseShop()
		Hatch.Play(UI.Root(), id, petId, isNew, function()
			Sounds.Play("Reward")
			UI.Notify(msg, "big", "egg")
			if shopWasOpen then
				UI.OpenShop("Pets", "после яйца") -- удобно открыть следующее яйцо
			end
		end)
		return
	end
	Sounds.Play(ok and "Buy" or "Deny")
	UI.Notify(msg or "Что-то пошло не так", ok and "good" or "warn", ok and "check" or "lock")
end, function(key, on)
	-- переключатели «Музыка» и «Звуки»
	if key == "Music" then
		Sounds.SetMusic(on)
	else
		Sounds.SetSfx(on)
	end
	Remotes.SetSetting:FireServer(key, on)
end)

-- Позвать друзей и (один раз, через 10 минут) предложить избранное
UI.OnInvite(function()
	Social.Invite(UI.Notify)
end)
local favAsked = false
Social.StartFavoriteTimer(function()
	return favAsked or (state and state.Settings and state.Settings.FavAsked == true)
end, function()
	favAsked = true
	Remotes.SetSetting:FireServer("FavAsked", true)
end, UI.Notify)

local settingsApplied = false
local function onState(s)
	state = s
	if not settingsApplied and s.Settings then
		settingsApplied = true
		Sounds.SetMusic(s.Settings.Music ~= false)
		Sounds.SetSfx(s.Settings.Sfx ~= false)
		UI.SetSettings(s.Settings)
	end
	UI.SetState(s)
	Dialog.SetState(s)
	applyZoneLocks()
end

Remotes.State.OnClientEvent:Connect(onState)
task.spawn(function()
	local s = Remotes.GetState:InvokeServer()
	if s and not state then
		onState(s)
	end
end)

local wasFull = false
local function onLoadChanged()
	local load = player:GetAttribute("Load") or 0
	local cap = player:GetAttribute("Capacity") or Config.BaseCapacity
	UI.SetLoad(load, cap)
	local full = load >= cap - 1e-3
	if full and not wasFull then
		Sounds.Play("Full")
	end
	wasFull = full
end
player:GetAttributeChangedSignal("Load"):Connect(onLoadChanged)
player:GetAttributeChangedSignal("Capacity"):Connect(onLoadChanged)
onLoadChanged()

Remotes.Notify.OnClientEvent:Connect(function(text, kind, icon)
	if kind == "big" then
		Sounds.Play("Reward")
	end
	UI.Notify(text, kind, icon)
end)
Remotes.OpenShop.OnClientEvent:Connect(function(tab)
	UI.OpenShop(tab, "прилавок (подсказка в мире)")
end)

-- Монеты от снегоуборщика приходят часто — собираем их в одну всплывашку
local pendingCoins = 0
local coinFlushScheduled = false
local lastSell = nil -- { pos, at } — куда только что сдали снег: монеты полетят оттуда
local lastReward = nil -- { pos, at } — точка на экране, где забрали награду жителя
Remotes.Fx.OnClientEvent:Connect(function(kind, a, b, c)
	if kind == "scoop" then
		Effects.Scoop(a, b)
		Sounds.PlayAt("Scoop", a)
		if c and c ~= player and c.Character then
			Motion.Swing(c.Character)
		end
	elseif kind == "throw" then
		Effects.Throw(a, b, c)
		task.delay(math.clamp((b - a).Magnitude / 35, 0.4, 1.3), Sounds.PlayAt, "Land", b)
	elseif kind == "travel" then
		UI.Travel(a)
		-- После переезда камера сохраняет прежний поворот и может оказаться
		-- в навесе или автобусе. Ставим её за спину: персонаж смотрит туда,
		-- куда стоит смотреть на новом месте (сервер переносит через 0,45 с).
		task.delay(0.7, function()
			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			local cam = workspace.CurrentCamera
			if hrp and cam then
				local look = hrp.CFrame.LookVector
				local head = hrp.Position + Vector3.new(0, 1.5, 0)
				cam.CFrame = CFrame.lookAt(head - look * 13 + Vector3.new(0, 5, 0), head)
			end
		end)
	elseif kind == "cleared" then
		Effects.Cleared(a, b)
		Sounds.PlayAt("Cleared", a)
		local root = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		if root and (root.Position - a).Magnitude < math.max(b.X, b.Y) then
			Motion.Shake(0.5, 0.6)
		end
	elseif kind == "sold" then
		-- a — игрок, b — куда летит снег, c — сколько сдано
		local who = a
		if who == player then
			lastSell = { pos = b, at = os.clock() }
		end
		Effects.Suck(function()
			return Backpacks.MouthOf(who)
		end, b, c, function()
			Effects.Gulp(b)
			if who ~= player then
				Sounds.PlayAt("Land", b)
			else
				Ambient.OnSold(b)
			end
		end)
	elseif kind == "giftland" then
		Effects.Puff(a + Vector3.new(0, 0.5, 0))
		Sounds.PlayAt("Land", a)
	elseif kind == "giftopen" then
		Effects.Cleared(a, Vector2.new(5, 5))
		Sounds.PlayAt("Cleared", a)
	elseif kind == "sfx" then
		Sounds.Play(a)
	elseif kind == "coins" then
		Sounds.Play("Coins")
		pendingCoins = pendingCoins + a
		if not coinFlushScheduled then
			coinFlushScheduled = true
			task.delay(0.4, function()
				coinFlushScheduled = false
				if pendingCoins > 0 then
					local amount = pendingCoins
					pendingCoins = 0
					local from = nil
					local cam = workspace.CurrentCamera
					if lastReward and os.clock() - lastReward.at < 1 then
						from = lastReward.pos -- награда жителя: летят от кнопки «Забрать»
						lastReward = nil
						UI.FlyCoins(from, amount)
						return
					end
					if lastSell and os.clock() - lastSell.at < 2 and cam then
						local sp, onScreen = cam:WorldToScreenPoint(lastSell.pos)
						if onScreen then
							from = Vector2.new(sp.X, sp.Y)
						end
					end
					-- снег сначала долетает до приёмщика, потом летят монеты
					task.delay(from and 0.45 or 0, UI.FlyCoins, from, amount)
				end
			end)
		end
	end
end)

---------------------------------------------------------------------------
-- Погода
---------------------------------------------------------------------------
Effects.StartSnowfall()
Sounds.Start()
Pets.Start()
Backpacks.Start()
Beacons.Start()
Motion.Start()
VehicleFx.Start()
Dialog.Build(UI.Root()) -- в общий экран интерфейса: там нажатия попадают куда надо
-- магазин и разговор не открыты одновременно
Dialog.OnOpen(UI.CloseShop)
UI.OnShopOpen(Dialog.Close)
Dialog.Start(Remotes:WaitForChild("Quest"), UI.Notify, function(_, pos)
	lastReward = { pos = pos, at = os.clock() }
end)
task.spawn(Ambient.Start) -- ждёт карту и снеговика
workspace:GetAttributeChangedSignal("Blizzard"):Connect(function()
	local on = workspace:GetAttribute("Blizzard") == true
	Effects.SetBlizzard(on)
	Sounds.SetBlizzard(on)
end)
if workspace:GetAttribute("Blizzard") then
	Effects.SetBlizzard(true)
	Sounds.SetBlizzard(true)
end

---------------------------------------------------------------------------
buildZoneBoards()
task.spawn(function()
	while true do
		updateZoneBoards()
		task.wait(0.5)
	end
end)

---------------------------------------------------------------------------
-- Указатель к ближайшей точке сдачи, когда ведро полное
---------------------------------------------------------------------------
local CollectionService = game:GetService("CollectionService")

local guideTarget = Instance.new("Part")
guideTarget.Name = "SellGuideTarget"
guideTarget.Anchored = true
guideTarget.CanCollide = false
guideTarget.CanQuery = false
guideTarget.CanTouch = false
guideTarget.Transparency = 1
guideTarget.Size = Vector3.new(0.2, 0.2, 0.2)
guideTarget.Parent = workspace

local targetAtt = Instance.new("Attachment")
targetAtt.Parent = guideTarget

local beam = Instance.new("Beam")
beam.Attachment1 = targetAtt
beam.Color = ColorSequence.new(Color3.fromRGB(255, 210, 80))
beam.LightEmission = 1
beam.LightInfluence = 0
beam.FaceCamera = true
beam.Width0 = 0.5
beam.Width1 = 0.5
beam.Segments = 24
beam.CurveSize0 = 0
beam.CurveSize1 = 0
beam.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 0.6),
	NumberSequenceKeypoint.new(0.5, 0.15),
	NumberSequenceKeypoint.new(1, 0.1),
})
beam.Enabled = false
beam.Parent = guideTarget

local guideLabel = Instance.new("BillboardGui")
guideLabel.Size = UDim2.fromOffset(200, 96)
guideLabel.StudsOffset = Vector3.new(0, 2.5, 0)
guideLabel.AlwaysOnTop = true
guideLabel.LightInfluence = 0
guideLabel.Adornee = guideTarget
guideLabel.Enabled = false
guideLabel.Parent = player:WaitForChild("PlayerGui")
local guideText
do
	local t = Instance.new("TextLabel")
	guideText = t
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, 44)
	t.Font = Enum.Font.FredokaOne
	t.Text = "Сдай снег"
	t.TextColor3 = Color3.fromRGB(255, 210, 80)
	t.TextScaled = true
	local s = Instance.new("UIStroke")
	s.Thickness = 3
	s.Color = Style.OUTLINE
	s.Parent = t
	t.Parent = guideLabel
	-- стрелка вниз подпрыгивает
	local arrow = Style.icon("arrow", {
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, 46),
		Size = UDim2.fromOffset(44, 44),
		Parent = guideLabel,
	})
	task.spawn(function()
		while true do
			local y = 46 + math.abs(math.sin(os.clock() * 5)) * 8
			arrow.Position = UDim2.new(0.5, 0, 0, y)
			task.wait()
		end
	end)
end

local function nearestSellPoint(pos)
	local best, bestDist = nil, math.huge
	for _, p in ipairs(CollectionService:GetTagged("SellPoint")) do
		if p:IsA("BasePart") and p:IsDescendantOf(workspace) then
			local d = (p.Position - pos).Magnitude
			if d < bestDist then
				best, bestDist = p, d
			end
		end
	end
	return best, bestDist
end

-- Куда вести по цели обучения: позиция и подпись (или nil)
local function tutorialTarget(hrp)
	local step = state and state.Tutorial and Config.Tutorial[state.Tutorial]
	if not step then
		return nil
	end
	local kind, arg = step.Target:match("^(%w+):?(%w*)$")
	if kind == "Sell" then
		local p = nearestSellPoint(hrp.Position)
		return p and p.Position + Vector3.new(0, p.Size.Y / 2 + 0.5, 0), "Сдай снег"
	elseif kind == "Shop" then
		local p = CollectionService:GetTagged("ShopPoint")[1]
		return p and p.Position + Vector3.new(0, p.Size.Y / 2 + 0.5, 0), "Магазин"
	elseif kind == "Gate" then
		local folder = zonesFolder:FindFirstChild(arg)
		local gate = folder and folder:FindFirstChild("Gate", true)
		return gate and gate.Position + Vector3.new(0, gate.Size.Y / 2 + 0.5, 0), "Открой участок"
	elseif kind == "Zone" then
		local cfg = Config.GetZone(arg)
		if not cfg then
			return nil
		end
		local rel = hrp.Position - cfg.Center
		if math.abs(rel.X) < cfg.Size.X / 2 and math.abs(rel.Z) < cfg.Size.Y / 2 then
			return nil -- уже на участке
		end
		return cfg.Center + Vector3.new(0, 2, 0), "Копай здесь"
	end
	return nil
end

local function updateGuide()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	local load = player:GetAttribute("Load") or 0
	local cap = player:GetAttribute("Capacity") or Config.BaseCapacity
	local full = load >= cap - 0.05
	local targetPos, text = nil, nil
	if hrp then
		if full then
			local p = nearestSellPoint(hrp.Position)
			if p then
				targetPos, text = p.Position + Vector3.new(0, p.Size.Y / 2 + 0.5, 0), "Сдай снег"
			end
		else
			targetPos, text = tutorialTarget(hrp)
		end
	end
	if not targetPos then
		beam.Enabled = false
		guideLabel.Enabled = false
		return
	end
	local dist = (targetPos - hrp.Position).Magnitude
	local att = hrp:FindFirstChild("SellGuideAttachment")
	if not att then
		att = Instance.new("Attachment")
		att.Name = "SellGuideAttachment"
		att.Position = Vector3.new(0, -1, 0)
		att.Parent = hrp
	end
	beam.Attachment0 = att
	guideTarget.Position = targetPos
	guideText.Text = text
	guideLabel.Enabled = true
	beam.Enabled = dist > 10 -- у самого контейнера луч не нужен, там есть кнопка
end

task.spawn(function()
	while true do
		updateGuide()
		task.wait(0.25)
	end
end)

---------------------------------------------------------------------------
-- Титул перед ником в чате (атрибут Title ставит сервер)
---------------------------------------------------------------------------
local TextChatService = game:GetService("TextChatService")

TextChatService.OnIncomingMessage = function(message)
	local source = message.TextSource
	local sender = source and Players:GetPlayerByUserId(source.UserId)
	local title = sender and sender:GetAttribute("Title")
	if not title then
		return nil
	end
	local props = Instance.new("TextChatMessageProperties")
	local color = sender:GetAttribute("TitleColor") or "FFD45A"
	props.PrefixText = string.format('<font color="#%s">[%s]</font> %s', color, title, message.PrefixText)
	return props
end
