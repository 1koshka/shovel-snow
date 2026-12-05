-- Инструменты: модели лопат/снегоуборщиков, их применение, ведро со снегом,
-- сдача снега, замедление в сугробах.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Analytics = require(script.Parent.Analytics)

local ToolService = {}

local DataService
local SnowService
local GoalsService
local Remotes

local state = {} -- [player] = { load, loadValue, lastUse, lastFullNotice }

---------------------------------------------------------------------------
-- Модели инструментов
---------------------------------------------------------------------------
local function weldPart(handle, p, cframeRelative)
	p.Anchored = false
	p.CanCollide = false
	p.Massless = true
	p.CFrame = handle.CFrame * cframeRelative
	local w = Instance.new("WeldConstraint")
	w.Part0 = handle
	w.Part1 = p
	w.Parent = p
	p.Parent = handle.Parent
	return p
end

local function newPart(name, size, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CastShadow = false
	return p
end

-- Наклон древка лопаты вниз-вперёд. Если в Studio лопата смотрит не туда —
-- подкрутите эти числа.
local SHOVEL_TILT = math.rad(-55)
local SHAFT_LEN = 5.6
local HAND_FROM_TOP = 0.7

local function buildShovel(cfg, wide)
	local tool = Instance.new("Tool")
	tool.Name = cfg.Name
	tool.ToolTip = cfg.Desc
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("ToolId", cfg.Id)
	tool:SetAttribute("Kind", cfg.Kind)

	local handle = newPart("Handle", Vector3.new(0.25, 0.25, SHAFT_LEN), Color3.fromRGB(140, 95, 60), Enum.Material.Wood)
	handle.CFrame = CFrame.new()
	handle.Parent = tool

	-- Рука держит древко около верхнего конца, древко идёт вперёд-вниз.
	local handOffset = SHAFT_LEN / 2 - HAND_FROM_TOP
	tool.Grip = (CFrame.Angles(SHOVEL_TILT, 0, 0) * CFrame.new(0, 0, -handOffset)):Inverse()

	local tip = CFrame.new(0, 0, -SHAFT_LEN / 2)
	local bladeW = wide and 2.8 or 1.7
	local bladeCf = tip * CFrame.Angles(-SHOVEL_TILT, 0, 0) * CFrame.new(0, 0, -0.65)
	weldPart(handle, newPart("Blade", Vector3.new(bladeW, 0.12, 1.4), wide and Color3.fromRGB(40, 110, 200) or Color3.fromRGB(150, 155, 165), Enum.Material.Metal), bladeCf)
	-- бортики
	for _, side in ipairs({ -1, 1 }) do
		weldPart(handle, newPart("Rim", Vector3.new(0.1, 0.35, 1.4), Color3.fromRGB(110, 115, 125), Enum.Material.Metal), bladeCf * CFrame.new(side * bladeW / 2, 0.15, 0))
	end
	-- перекладина-ручка
	weldPart(handle, newPart("Crossbar", Vector3.new(0.9, 0.2, 0.2), Color3.fromRGB(30, 30, 30), Enum.Material.Plastic), CFrame.new(0, 0, SHAFT_LEN / 2 - 0.1))

	-- Снег на лопате (виден, когда в ведре что-то есть)
	local loadPart = newPart("LoadSnow", Vector3.new(bladeW * 0.8, 0.5, 1.1), Color3.fromRGB(245, 248, 255), Enum.Material.Snow)
	loadPart.Transparency = 1
	weldPart(handle, loadPart, bladeCf * CFrame.new(0, 0.3, 0))

	return tool
end

-- Цвет корпуса и длина сопла снегоуборщиков
local BLOWER_STYLE = {
	Blower = { Color3.fromRGB(240, 170, 30), 2.6 },
	TurboBlower = { Color3.fromRGB(200, 40, 40), 3.4 },
	Cannon = { Color3.fromRGB(40, 110, 200), 4.0 },
	Rotor = { Color3.fromRGB(120, 60, 180), 4.6 },
}

local function buildBlower(cfg)
	local style = BLOWER_STYLE[cfg.Id] or BLOWER_STYLE.Blower
	local tool = Instance.new("Tool")
	tool.Name = cfg.Name
	tool.ToolTip = cfg.Desc
	tool.CanBeDropped = false
	tool.RequiresHandle = true
	tool:SetAttribute("ToolId", cfg.Id)
	tool:SetAttribute("Kind", cfg.Kind)

	local bodyColor = style[1]
	local handle = newPart("Handle", Vector3.new(1.3, 1.3, 2.2), bodyColor, Enum.Material.SmoothPlastic)
	handle.CFrame = CFrame.new()
	handle.Parent = tool
	tool.Grip = CFrame.new(0, 0.2, 0.3)

	-- Сопло
	local nozzleLen = style[2]
	local nozzle = newPart("Nozzle", Vector3.new(nozzleLen, 0.6, 0.6), Color3.fromRGB(40, 40, 45), Enum.Material.Metal)
	nozzle.Shape = Enum.PartType.Cylinder
	weldPart(handle, nozzle, CFrame.new(0, -0.2, -1.1 - nozzleLen / 2 + 0.3) * CFrame.Angles(0, math.rad(90), 0) * CFrame.Angles(0, 0, math.rad(-10)))
	-- Мотор
	weldPart(handle, newPart("Motor", Vector3.new(1, 0.8, 1), Color3.fromRGB(50, 50, 55), Enum.Material.Metal), CFrame.new(0, 0.9, 0.4))
	-- Выход для эффекта
	local muzzle = newPart("Muzzle", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1))
	muzzle.Transparency = 1
	weldPart(handle, muzzle, CFrame.new(0, -0.45, -1.1 - nozzleLen + 0.3))
	local att = Instance.new("Attachment")
	att.Name = "MuzzleAttachment"
	att.Parent = muzzle

	return tool
end

function ToolService.MakeTool(id)
	local cfg = Config.GetTool(id)
	if not cfg then
		return nil
	end
	if cfg.Kind == "Scoop" then
		return buildShovel(cfg, id ~= "Shovel")
	else
		return buildBlower(cfg)
	end
end

local function hasTool(player, id)
	local backpack = player:FindFirstChildOfClass("Backpack")
	local char = player.Character
	for _, container in ipairs({ backpack, char }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") and t:GetAttribute("ToolId") == id then
					return true
				end
			end
		end
	end
	return false
end

function ToolService.GiveOwnedTools(player)
	local data = DataService.Get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack then
		return
	end
	for _, cfg in ipairs(Config.Tools) do
		if data.Tools[cfg.Id] and not hasTool(player, cfg.Id) then
			local tool = ToolService.MakeTool(cfg.Id)
			tool.Parent = backpack
		end
	end
end

---------------------------------------------------------------------------
-- Ведро
---------------------------------------------------------------------------
local function capacityOf(player)
	local data = DataService.Get(player)
	return Config.Capacity(data and data.Upgrades.Capacity or 0)
end

local function refreshLoad(player)
	local s = state[player]
	if not s then
		return
	end
	local cap = capacityOf(player)
	player:SetAttribute("Load", math.floor(s.load * 10 + 0.5) / 10)
	player:SetAttribute("Capacity", cap)

	-- Снег на лопатах
	local frac = math.clamp(s.load / cap, 0, 1)
	local char = player.Character
	local backpack = player:FindFirstChildOfClass("Backpack")
	for _, container in ipairs({ char, backpack }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") and t:GetAttribute("Kind") == "Scoop" then
					local lp = t:FindFirstChild("LoadSnow")
					if lp then
						lp.Transparency = frac > 0.01 and 0 or 1
					end
				end
			end
		end
	end
end

function ToolService.RefreshLoad(player)
	refreshLoad(player)
end

local function notify(player, text, kind, icon)
	Remotes.Notify:FireClient(player, text, kind, icon)
end

function ToolService.Sell(player, point)
	local s = state[player]
	local data = DataService.Get(player)
	if not s or not data then
		return
	end
	if s.load <= 0.05 then
		notify(player, "Рюкзак пустой. Сначала набери снега", "info", "backpack")
		return
	end
	local coins = math.floor(s.loadValue * Config.CoinsPerUnit * Config.CoinMult(data) + 0.5)
	data.Coins = data.Coins + coins
	local sold = s.load
	s.load = 0
	s.loadValue = 0
	DataService.Changed(player)
	refreshLoad(player)
	Analytics.Earn(player, coins, data.Coins, "Gameplay", "Sell")
	-- снег вылетает из рюкзака в точку сдачи (видят все)
	if point then
		local mouth = point:FindFirstChild("Mouth")
		local target = mouth and mouth.WorldPosition or point.Position + Vector3.new(0, point.Size.Y / 2, 0)
		Remotes.Fx:FireAllClients("sold", player, target, sold)
	end
	Remotes.Fx:FireClient(player, "sfx", "Sell")
	Remotes.Fx:FireClient(player, "coins", coins)
	notify(player, string.format("+%d монет за снег", coins), "good", "coin")
	GoalsService.Record(player, { Snow = sold, Sold = sold, Earned = coins })
end

---------------------------------------------------------------------------
-- Применение инструмента
---------------------------------------------------------------------------
local function zoneUnlocked(player, zone)
	local data = DataService.Get(player)
	return data and data.Zones[zone.id] == true
end

local function useTool(player)
	local s = state[player]
	local data = DataService.Get(player)
	local char = player.Character
	if not s or not data or not char then
		return
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local hum = char:FindFirstChildOfClass("Humanoid")
	local tool = char:FindFirstChildOfClass("Tool")
	if not hrp or not hum or hum.Health <= 0 or not tool then
		return
	end
	local id = tool:GetAttribute("ToolId")
	local cfg = id and Config.GetTool(id)
	if not cfg or not data.Tools[id] then
		return
	end

	local now = os.clock()
	if now - s.lastUse < cfg.Cooldown * 0.8 then
		return
	end
	s.lastUse = now

	local look = hrp.CFrame.LookVector
	look = Vector3.new(look.X, 0, look.Z)
	if look.Magnitude < 0.01 then
		return
	end
	look = look.Unit
	local origin = Vector3.new(hrp.Position.X, 0, hrp.Position.Z)
	local blizzardMult = SnowService.IsBlizzard() and Config.Blizzard.ValueMult or 1

	if cfg.Kind == "Scoop" then
		local cap = capacityOf(player)
		local room = cap - s.load
		if room <= 0.01 then
			if now - s.lastFullNotice > 3 then
				s.lastFullNotice = now
				notify(player, "Рюкзак полный. Неси снег снеговику или в контейнер", "warn", "backpack")
			end
			return
		end
		local center = origin + look * cfg.Reach
		local zone = SnowService.ZoneAt(center, cfg.Radius) or SnowService.ZoneAt(origin)
		if not zone then
			return
		end
		if not zoneUnlocked(player, zone) then
			notify(player, "Участок закрыт. Открыть можно у ворот", "warn", "lock")
			return
		end
		local vol = SnowService.Scoop(zone, center, cfg.Radius, cfg.Amount, room, player)
		if vol > 0 then
			s.load = s.load + vol
			s.loadValue = s.loadValue + vol * zone.cfg.SnowValue * blizzardMult
			refreshLoad(player)
			Remotes.Fx:FireAllClients("scoop", center, vol, player)
			if blizzardMult > 1 then
				GoalsService.Record(player, { BlizzardSnow = vol })
			end
		end
	elseif cfg.Kind == "Blow" then
		local zone = SnowService.ZoneAt(origin + look * (cfg.Reach / 2), cfg.Radius) or SnowService.ZoneAt(origin)
		if not zone then
			return
		end
		if not zoneUnlocked(player, zone) then
			return
		end
		local vol = SnowService.Blow(zone, origin + look * 0.5, look, cfg.Reach, cfg.Radius, cfg.Amount, player)
		if vol <= 0 then
			return
		end
		local right = Vector3.new(-look.Z, 0, look.X)
		local landing = origin + look * (cfg.Reach + cfg.Throw) + right * ((math.random() - 0.5) * 6)
		local landZone = SnowService.ZoneAt(landing)
		local from = hrp.Position + look * 2 + Vector3.new(0, 1, 0)
		if landZone then
			-- Снег упал обратно на участок — получится сугроб
			SnowService.Deposit(landZone, landing, vol)
			Remotes.Fx:FireAllClients("throw", from, landing, vol)
		else
			local coins = vol * Config.CoinsPerUnit * zone.cfg.SnowValue * blizzardMult * Config.CoinMult(data)
			s.blowCoins = (s.blowCoins or 0) + coins
			-- Целые монеты начисляем, дробную часть копим
			local whole = math.floor(s.blowCoins)
			if whole > 0 then
				s.blowCoins = s.blowCoins - whole
				data.Coins = data.Coins + whole
				Remotes.Fx:FireClient(player, "coins", whole)
			end
			GoalsService.Record(player, {
				Snow = vol,
				Blown = vol,
				Earned = whole,
				BlizzardSnow = blizzardMult > 1 and vol or 0,
			})
			DataService.Changed(player)
			Remotes.Fx:FireAllClients("throw", from, landing, vol)
		end
	end
end

---------------------------------------------------------------------------
-- Скорость ходьбы в сугробах
---------------------------------------------------------------------------
local function speedLoop()
	while true do
		task.wait(0.2)
		for player, _ in pairs(state) do
			local char = player.Character
			local data = DataService.Get(player)
			local hum = char and char:FindFirstChildOfClass("Humanoid")
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hum and hrp and data then
				local boots = data.Upgrades.Boots or 0
				local base = Config.BaseWalkSpeed + Config.WalkSpeedPerBoots * boots
				local depth = SnowService.DepthAt(hrp.Position)
				local slow = Config.SnowSlowdown * math.clamp(depth / Config.MaxDepth, 0, 1)
					* math.max(0, 1 - Config.BootsSlowdownCut * boots)
				local speed = base * (1 - slow)
				if math.abs(hum.WalkSpeed - speed) > 0.25 then
					hum.WalkSpeed = speed
				end
			end
		end
	end
end

---------------------------------------------------------------------------
-- После появления сразу даём в руки лучший инструмент: новичку не нужно
-- искать клавишу «1» (а на телефоне клавиш вообще нет).
---------------------------------------------------------------------------
local function equipBest(player, char)
	local data = DataService.Get(player)
	local backpack = player:FindFirstChildOfClass("Backpack")
	if not data or not backpack or player.Character ~= char then
		return
	end
	if not char:IsDescendantOf(workspace) then
		char.AncestryChanged:Wait()
	end
	local hum = char:FindFirstChildOfClass("Humanoid") or char:WaitForChild("Humanoid", 5)
	if not hum or hum.Health <= 0 or char:FindFirstChildOfClass("Tool") then
		return
	end
	local bestId = nil
	for _, cfg in ipairs(Config.Tools) do -- в Config инструменты идут от слабого к сильному
		if data.Tools[cfg.Id] then
			bestId = cfg.Id
		end
	end
	for _, t in ipairs(backpack:GetChildren()) do
		if t:IsA("Tool") and t:GetAttribute("ToolId") == bestId then
			hum:EquipTool(t)
			return
		end
	end
end

---------------------------------------------------------------------------
function ToolService.Init(deps)
	DataService = deps.DataService
	SnowService = deps.SnowService
	GoalsService = deps.GoalsService
	Remotes = deps.Remotes

	Remotes.UseTool.OnServerEvent:Connect(useTool)

	local function hookSellPoint(p)
		local pp = p:FindFirstChildOfClass("ProximityPrompt")
		if pp then
			pp.Triggered:Connect(function(player)
				ToolService.Sell(player, p)
			end)
		end
	end
	for _, p in ipairs(CollectionService:GetTagged("SellPoint")) do
		hookSellPoint(p)
	end
	CollectionService:GetInstanceAddedSignal("SellPoint"):Connect(hookSellPoint)

	task.spawn(speedLoop)
end

function ToolService.AddPlayer(player)
	state[player] = { load = 0, loadValue = 0, lastUse = 0, lastFullNotice = 0, blowCoins = 0 }
	refreshLoad(player)

	local function onCharacter(char)
		-- Backpack пересоздаётся при каждом спавне
		player:WaitForChild("Backpack")
		task.wait()
		ToolService.GiveOwnedTools(player)
		equipBest(player, char)
		refreshLoad(player)
		char.ChildAdded:Connect(function(c)
			if c:IsA("Tool") then
				refreshLoad(player)
			end
		end)
	end
	player.CharacterAdded:Connect(onCharacter)
	if player.Character then
		task.spawn(onCharacter, player.Character)
	end
end

-- После перерождения: пустое ведро, только старая лопата, игрок у спавна
-- (иначе он мог бы оказаться внутри снова закрытого участка).
function ToolService.ResetForRebirth(player)
	local s = state[player]
	if s then
		s.load, s.loadValue, s.blowCoins = 0, 0, 0
	end
	for _, container in ipairs({ player:FindFirstChildOfClass("Backpack"), player.Character }) do
		if container then
			for _, t in ipairs(container:GetChildren()) do
				if t:IsA("Tool") then
					t:Destroy()
				end
			end
		end
	end
	ToolService.GiveOwnedTools(player)
	local char = player.Character
	local spawn = workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Spawn")
	if char and spawn then
		char:PivotTo(spawn.CFrame + Vector3.new(0, 4, 0))
		task.spawn(equipBest, player, char)
	end
	refreshLoad(player)
end

function ToolService.RemovePlayer(player)
	state[player] = nil
end

return ToolService
