-- Подарки с неба (Config.Gifts). Время от времени рядом со случайным игроком
-- на парашюте спускается коробка. Над ней значок, видный издалека. Кто первым
-- откроет, получает монеты или «Тёплый чай» (пропущенный день не сбросит серию).
--
--   GiftService.Init(deps)
--   GiftService.FindSpot(around, minDist, maxDist) — ровное свободное место или nil
--   GiftService.Spawn(pos) — спустить подарок в точку на земле, вернёт модель
--   GiftService.Claim(player, model) — открыть: вернёт "coins"/"tea" и сколько

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared:WaitForChild("Config"))
local Icons = require(Shared:WaitForChild("Icons"))
local Analytics = require(script.Parent.Analytics)

local GiftService = {}

local DataService, Remotes
local folder = nil
local active = {} -- [model] = true, пока подарок не открыт
local rng = Random.new()

local COLORS = {
	{ Color3.fromRGB(214, 52, 64), Color3.fromRGB(255, 214, 90) },
	{ Color3.fromRGB(52, 120, 220), Color3.fromRGB(255, 255, 255) },
	{ Color3.fromRGB(60, 168, 86), Color3.fromRGB(230, 50, 60) },
	{ Color3.fromRGB(150, 80, 200), Color3.fromRGB(255, 214, 90) },
}

local function isPlayer(p)
	return typeof(p) == "Instance" and p:IsA("Player")
end

local function getFolder()
	if not folder or not folder.Parent then
		folder = Instance.new("Folder")
		folder.Name = "SkyGifts"
		folder.Parent = workspace
	end
	return folder
end

---------------------------------------------------------------------------
-- Куда упасть: ровная земля, над ней пусто, не на участке со снегом и не в воде
---------------------------------------------------------------------------
local function insideZone(pos)
	for _, z in ipairs(Config.Zones) do
		if math.abs(pos.X - z.Center.X) < z.Size.X / 2 + 4 and math.abs(pos.Z - z.Center.Z) < z.Size.Y / 2 + 4 then
			return true
		end
	end
	return false
end

local function rayParams()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = false
	params.RespectCanCollide = true
	local ignore = { getFolder() }
	for _, p in ipairs(Players:GetPlayers()) do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	params.FilterDescendantsInstances = ignore
	return params
end

-- Первая поверхность сверху вниз в столбе над точкой
local function groundAt(x, z, refY, params)
	local top = refY + Config.Gifts.Height + 10
	local hit = workspace:Raycast(Vector3.new(x, top, z), Vector3.new(0, -(top - refY + 30), 0), params)
	if not hit or hit.Material == Enum.Material.Water or hit.Normal.Y < 0.9 then
		return nil
	end
	return hit.Position
end

function GiftService.FindSpot(around, minDist, maxDist)
	local params = rayParams()
	for _ = 1, 40 do
		local a = rng:NextNumber(0, math.pi * 2)
		local r = rng:NextNumber(minDist, maxDist)
		local x, z = around.X + math.cos(a) * r, around.Z + math.sin(a) * r
		local c = Vector3.new(x, around.Y, z)
		if not insideZone(c) then
			local g = groundAt(x, z, around.Y, params)
			if g and math.abs(g.Y - around.Y) < 6 then
				-- коробке и куполу нужно место: по краям тоже ровно и пусто
				local ok = true
				for _, off in ipairs({ Vector3.new(2.5, 0, 0), Vector3.new(-2.5, 0, 0), Vector3.new(0, 0, 2.5), Vector3.new(0, 0, -2.5) }) do
					local e = groundAt(x + off.X, z + off.Z, around.Y, params)
					if not e or math.abs(e.Y - g.Y) > 0.8 then
						ok = false
						break
					end
				end
				if ok then
					return g
				end
			end
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Коробка с бантом и парашютом
---------------------------------------------------------------------------
local function part(props)
	local p = Instance.new("Part")
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanTouch = false
	p.CastShadow = true
	for k, v in pairs(props) do
		p[k] = v
	end
	return p
end

local function weldTo(root, p)
	local w = Instance.new("WeldConstraint")
	w.Part0 = root
	w.Part1 = p
	w.Parent = p
	p.Anchored = false
	p.Parent = root.Parent
end

local function build(pos)
	local colors = COLORS[rng:NextInteger(1, #COLORS)]
	local S = 2.6
	local model = Instance.new("Model")
	model.Name = "SkyGift"
	local start = CFrame.new(pos + Vector3.new(0, Config.Gifts.Height, 0)) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local box = part({ Name = "Box", Size = Vector3.new(S, S * 0.85, S), CFrame = start, Color = colors[1],
		Material = Enum.Material.SmoothPlastic, Anchored = true })
	box.Parent = model
	model.PrimaryPart = box
	local function add(name, size, offset, color, extra)
		local p = part({ Name = name, Size = size, CFrame = start * offset, Color = color,
			Material = Enum.Material.SmoothPlastic })
		for k, v in pairs(extra or {}) do
			p[k] = v
		end
		weldTo(box, p)
		return p
	end
	local h = S * 0.85
	add("Lid", Vector3.new(S + 0.2, 0.4, S + 0.2), CFrame.new(0, h / 2 + 0.1, 0), colors[1])
	add("RibbonA", Vector3.new(S + 0.24, h + 0.5, 0.45), CFrame.new(0, 0.12, 0), colors[2])
	add("RibbonB", Vector3.new(0.45, h + 0.5, S + 0.24), CFrame.new(0, 0.12, 0), colors[2])
	for _, yaw in ipairs({ 45, -45 }) do
		add("Bow", Vector3.new(1.0, 0.7, 0.4), CFrame.new(0, h / 2 + 0.6, 0) * CFrame.Angles(0, math.rad(yaw), math.rad(25)),
			colors[2])
	end

	-- парашют: купол и стропы, убираются при приземлении
	local canopy = add("Canopy", Vector3.new(7, 2.6, 7), CFrame.new(0, 6.2, 0), Color3.fromRGB(240, 70, 70),
		{ Material = Enum.Material.Fabric, CastShadow = false })
	local mesh = Instance.new("SpecialMesh") -- купол-полусфера по размеру детали
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = canopy
	local chute = { canopy }
	for _, c in ipairs({ { 1, 1 }, { 1, -1 }, { -1, 1 }, { -1, -1 } }) do
		local from = Vector3.new(c[1] * 0.9, h / 2, c[2] * 0.9)
		local to = Vector3.new(c[1] * 2.2, 5.6, c[2] * 2.2)
		local mid = (from + to) / 2
		local line = add("Line", Vector3.new(0.08, 0.08, (to - from).Magnitude), CFrame.lookAt(mid, to),
			Color3.fromRGB(230, 230, 230), { CastShadow = false })
		table.insert(chute, line)
	end

	-- значок над коробкой: видно издалека, сквозь дома
	local bb = Instance.new("BillboardGui")
	bb.Name = "Beacon"
	bb.Size = UDim2.fromOffset(84, 84)
	bb.StudsOffset = Vector3.new(0, 3.2, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.MaxDistance = 400
	local img = Instance.new("ImageLabel")
	img.BackgroundTransparency = 1
	img.Size = UDim2.fromOffset(56, 56)
	img.Position = UDim2.new(0.5, -28, 0, 0)
	img.Image = Icons.gift or ""
	img.Parent = bb
	local t = Instance.new("TextLabel")
	t.BackgroundTransparency = 1
	t.Size = UDim2.new(1, 0, 0, 24)
	t.Position = UDim2.fromOffset(0, 58)
	t.Font = Enum.Font.FredokaOne
	t.Text = "Подарок"
	t.TextScaled = true
	t.TextColor3 = Color3.fromRGB(255, 220, 90)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2.5
	stroke.Color = Color3.fromRGB(40, 30, 50)
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = box

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "OpenPrompt"
	prompt.ActionText = "Открыть"
	prompt.ObjectText = "Подарок с неба"
	prompt.HoldDuration = 0.4
	prompt.MaxActivationDistance = 10
	prompt.RequiresLineOfSight = false
	prompt.Enabled = false
	prompt.Parent = box

	return model, box, chute, prompt
end

---------------------------------------------------------------------------
-- Открытие
---------------------------------------------------------------------------
function GiftService.Claim(player, model)
	if not active[model] then
		return nil
	end
	local data = DataService.Get(player)
	if not data then
		return nil
	end
	active[model] = nil
	local cfg = Config.Gifts
	local kind, amount
	local tea = data.Daily.Freezes or 0
	if tea < Config.StreakFreezeMax and rng:NextNumber() < cfg.TeaChance then
		data.Daily.Freezes = tea + 1
		kind, amount = "tea", 1
	else
		amount = math.floor(cfg.Coins * Config.RewardScale(data.Zones) * rng:NextNumber(0.8, 1.4))
		data.Coins += amount
		kind = "coins"
		Analytics.Earn(player, amount, data.Coins, "Gameplay", "SkyGift")
	end
	DataService.Changed(player)
	local pos = model.PrimaryPart and model.PrimaryPart.Position
	if isPlayer(player) then
		if kind == "coins" then
			Remotes.Fx:FireClient(player, "coins", amount)
			Remotes.Notify:FireClient(player, string.format("В подарке %s монет", Config.FormatNumber(amount)), "big", "gift")
		else
			Remotes.Notify:FireClient(player,
				string.format("В подарке тёплый чай! Пропустишь день, и серия не сгорит (чашек: %d)", data.Daily.Freezes),
				"big", "gift")
		end
		Remotes.Fx:FireClient(player, "sfx", "Coins")
	end
	if pos then
		Remotes.Fx:FireAllClients("giftopen", pos)
	end
	model:Destroy()
	return kind, amount
end

---------------------------------------------------------------------------
-- Спуск
---------------------------------------------------------------------------
function GiftService.Spawn(pos, fallTime)
	local cfg = Config.Gifts
	local model, box, chute, prompt = build(pos)
	model.Parent = getFolder()
	active[model] = true
	prompt.Triggered:Connect(function(player)
		GiftService.Claim(player, model)
	end)

	local landed = CFrame.new(pos + Vector3.new(0, box.Size.Y / 2, 0)) * box.CFrame.Rotation
	local tween = TweenService:Create(box, TweenInfo.new(fallTime or cfg.FallTime, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
		{ CFrame = landed })
	tween.Completed:Connect(function()
		if not model.Parent then
			return
		end
		for _, p in ipairs(chute) do
			p:Destroy()
		end
		prompt.Enabled = true
		Remotes.Fx:FireAllClients("giftland", pos)
	end)
	tween:Play()

	for _, p in ipairs(Players:GetPlayers()) do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
		if hrp and (hrp.Position - pos).Magnitude < cfg.NotifyRadius then
			Remotes.Notify:FireClient(p, "С неба падает подарок! Ищи значок рядом", "info", "gift")
		end
	end

	task.delay(cfg.Life + (fallTime or cfg.FallTime), function()
		if active[model] then
			active[model] = nil
			model:Destroy()
		end
	end)
	return model
end

function GiftService.ActiveCount()
	local n = 0
	for m in pairs(active) do
		if m.Parent then
			n += 1
		else
			active[m] = nil
		end
	end
	return n
end

local function spawnLoop()
	local cfg = Config.Gifts
	while true do
		task.wait(rng:NextInteger(cfg.IntervalMin, cfg.IntervalMax))
		if GiftService.ActiveCount() < cfg.MaxActive then
			local candidates = {}
			for _, p in ipairs(Players:GetPlayers()) do
				local hum = p.Character and p.Character:FindFirstChildOfClass("Humanoid")
				local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart")
				if hum and hrp and hum.Health > 0 then
					table.insert(candidates, hrp)
				end
			end
			if #candidates > 0 then
				local hrp = candidates[rng:NextInteger(1, #candidates)]
				local feet = hrp.Position - Vector3.new(0, 3, 0)
				local spot = GiftService.FindSpot(feet, cfg.MinDist, cfg.MaxDist)
				if spot then
					GiftService.Spawn(spot)
				end
			end
		end
	end
end

function GiftService.Init(deps)
	DataService = deps.DataService
	Remotes = deps.Remotes
	task.spawn(spawnLoop)
end

return GiftService
