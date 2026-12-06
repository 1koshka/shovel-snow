-- Строит карту кодом при запуске сервера: освещение, землю, хаб с магазином
-- и грузовиком, участки с барьерами и табличками, декор (дома, ёлки, фонари).
-- Так плейс полностью живёт в git, а в Studio можно потом всё украсить руками.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Props = require(script.Parent.Props)
local Decor = require(script.Parent.Decor)
local Mountain = require(script.Parent.Mountain)

local WorldBuilder = {}

local GROUND_TOP = 0.05 -- верх площадок участков, на нём лежит снег

local function part(props)
	local p = Instance.new(props.ClassName or "Part")
	props.ClassName = nil
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

local function model(name, parent)
	local m = Instance.new("Model")
	m.Name = name
	m.Parent = parent
	return m
end

local function surfaceText(target, face, text, textColor, bgColor)
	local gui = Instance.new("SurfaceGui")
	gui.Face = face
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 40
	gui.Parent = target
	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundColor3 = bgColor or Color3.fromRGB(60, 40, 30)
	label.BackgroundTransparency = bgColor and 0 or 1
	label.TextColor3 = textColor or Color3.new(1, 1, 1)
	label.TextScaled = true
	label.Font = Enum.Font.FredokaOne
	label.Text = text
	label.Parent = gui
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0.05, 0)
	pad.PaddingRight = UDim.new(0.05, 0)
	pad.PaddingTop = UDim.new(0.1, 0)
	pad.PaddingBottom = UDim.new(0.1, 0)
	pad.Parent = label
	return label
end

local function prompt(parent, actionText, objectText, holdDuration)
	local pp = Instance.new("ProximityPrompt")
	pp.ActionText = actionText
	pp.ObjectText = objectText or ""
	pp.HoldDuration = holdDuration or 0
	pp.MaxActivationDistance = 12
	pp.RequiresLineOfSight = false
	pp.Parent = parent
	return pp
end

---------------------------------------------------------------------------
-- Освещение: зимний солнечный день
---------------------------------------------------------------------------
local function buildLighting()
	Lighting.ClockTime = 14.8
	Lighting.Brightness = 2.2
	Lighting.Ambient = Color3.fromRGB(120, 130, 150)
	Lighting.OutdoorAmbient = Color3.fromRGB(150, 160, 185)
	Lighting.EnvironmentDiffuseScale = 0.6
	Lighting.EnvironmentSpecularScale = 0.6
	Lighting.GlobalShadows = true

	local atmosphere = Lighting:FindFirstChildOfClass("Atmosphere") or Instance.new("Atmosphere")
	atmosphere.Density = 0.32
	atmosphere.Offset = 0.1
	atmosphere.Color = Color3.fromRGB(205, 220, 240)
	atmosphere.Decay = Color3.fromRGB(140, 160, 200)
	atmosphere.Glare = 0.2
	atmosphere.Haze = 1.6
	atmosphere.Parent = Lighting

	local cc = Instance.new("ColorCorrectionEffect")
	cc.Name = "WinterTint"
	cc.TintColor = Color3.fromRGB(240, 246, 255)
	cc.Saturation = -0.05
	cc.Contrast = 0.05
	cc.Parent = Lighting

	local bloom = Instance.new("BloomEffect")
	bloom.Intensity = 0.4
	bloom.Size = 24
	bloom.Threshold = 1.6
	bloom.Parent = Lighting

	local rays = Instance.new("SunRaysEffect")
	rays.Intensity = 0.03
	rays.Spread = 0.55
	rays.Parent = Lighting
	pcall(function()
		Lighting.ShadowSoftness = 0.3
	end)
	-- солнце пониже: длинные мягкие тени, тёплый свет
	Lighting.GeographicLatitude = 52
end

---------------------------------------------------------------------------
-- Декор
---------------------------------------------------------------------------
local function buildTruck(parent, pos, facing)
	local m = model("SnowTruck", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, facing or 0, 0)
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local orange = Color3.fromRGB(236, 118, 32)
	local deep = Color3.fromRGB(196, 92, 24)
	local dark = Color3.fromRGB(46, 48, 54)
	local snow = Color3.fromRGB(244, 248, 255)
	local function p(name, size, cf, color, mat, extra)
		local props = { Name = name, Size = size, CFrame = cf, Color = color, Material = mat or Enum.Material.Metal, Parent = m }
		for k, v in pairs(extra or {}) do
			props[k] = v
		end
		return part(props)
	end
	p("Chassis", Vector3.new(5.6, 0.8, 16.4), at(0, 2.1, -0.2), dark)
	-- Кузов-самосвал (сюда сдают снег)
	local bed = p("Bed", Vector3.new(7, 3.4, 10), at(0, 4.2, 2.2), orange)
	p("BedRim", Vector3.new(7.3, 0.35, 10.3), at(0, 6.05, 2.2), deep)
	for i = 0, 4 do
		for _, sx in ipairs({ -1, 1 }) do
			p("BedRib", Vector3.new(0.25, 3.4, 0.4), at(sx * 3.55, 4.2, -2.2 + i * 2.2), deep)
		end
	end
	if not Props.Place("DriftB", m, at(0, 5.6, 2.2) * CFrame.Angles(0, math.rad(90), 0), Vector3.new(1.05, 1.1, 1.3)) then
		p("BedSnow", Vector3.new(6.4, 1.2, 9.4), at(0, 6.2, 2.2), snow, Enum.Material.Snow)
	end
	-- Кабина
	p("Cab", Vector3.new(7, 3.2, 4.4), at(0, 4.1, -5.6), orange)
	p("CabTop", Vector3.new(6.6, 2.6, 3.6), at(0, 7.0, -5.3), orange)
	p("CabRoof", Vector3.new(6.9, 0.3, 3.9), at(0, 8.45, -5.3), deep)
	p("RoofSnow", Vector3.new(6.2, 0.4, 3.3), at(0.1, 8.75, -5.2), snow, Enum.Material.Snow, { CanCollide = false })
	local glass = Color3.fromRGB(120, 160, 196)
	p("Windshield", Vector3.new(5.8, 1.9, 0.15), at(0, 7.1, -7.12), glass, Enum.Material.Glass, { Transparency = 0.15 })
	for _, sx in ipairs({ -1, 1 }) do
		p("SideWindow", Vector3.new(0.15, 1.7, 2.4), at(sx * 3.32, 7.1, -5.6), glass, Enum.Material.Glass, { Transparency = 0.15 })
		p("Mirror", Vector3.new(0.25, 0.9, 0.5), at(sx * 3.9, 7.0, -6.7), dark)
		p("Headlight", Vector3.new(1.1, 0.8, 0.2), at(sx * 2.55, 4.4, -7.86), Color3.fromRGB(255, 244, 210), Enum.Material.Neon,
			{ CanCollide = false })
		p("Step", Vector3.new(0.6, 0.25, 1.4), at(sx * 3.75, 2.8, -5.2), dark)
	end
	p("Grille", Vector3.new(3.6, 1.8, 0.2), at(0, 4.2, -7.84), dark)
	for i = 0, 3 do
		p("GrilleBar", Vector3.new(3.4, 0.15, 0.1), at(0, 3.6 + i * 0.4, -7.96), Color3.fromRGB(150, 154, 162), Enum.Material.Metal,
			{ CanCollide = false })
	end
	p("Bumper", Vector3.new(7.4, 0.7, 0.6), at(0, 2.5, -8.0), Color3.fromRGB(120, 124, 132))
	-- Выхлопная труба
	p("Exhaust", Vector3.new(0.5, 5.2, 0.5), at(3.0, 6.3, -3.2), Color3.fromRGB(170, 174, 182), Enum.Material.Metal)
	-- Мигалка на крыше
	p("LightBar", Vector3.new(4.4, 0.35, 0.8), at(0, 8.95, -4.6), dark)
	local beacon
	for _, sx in ipairs({ -1, 1 }) do
		beacon = p("Beacon", Vector3.new(1.2, 0.5, 0.7), at(sx * 1.5, 9.3, -4.6), Color3.fromRGB(255, 170, 40), Enum.Material.Neon,
			{ CanCollide = false })
	end
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 40)
	light.Range = 12
	light.Parent = beacon
	-- Колёса: шина, диск, крыло
	for _, z in ipairs({ -5.2, 3.0, 5.6 }) do
		for _, sx in ipairs({ -1, 1 }) do
			p("Wheel", Vector3.new(1.2, 3.2, 3.2), at(sx * 3.3, 1.6, z), Color3.fromRGB(28, 28, 30), Enum.Material.Rubber,
				{ Shape = Enum.PartType.Cylinder })
			p("Hub", Vector3.new(1.3, 1.5, 1.5), at(sx * 3.32, 1.6, z), Color3.fromRGB(176, 180, 188), Enum.Material.Metal,
				{ Shape = Enum.PartType.Cylinder, CanCollide = false })
		end
	end
	for _, sx in ipairs({ -1, 1 }) do
		p("Fender", Vector3.new(1.5, 0.35, 4), at(sx * 3.3, 3.4, -5.2), dark)
	end
	-- Отвал: изогнутый из трёх полос, на рамах к бамперу
	local yellow = Color3.fromRGB(242, 196, 40)
	for i, a in ipairs({ -28, -8, 14 }) do
		p("Plow", Vector3.new(9.6, 1.0, 0.4), at(0, 0.7 + (i - 1) * 0.95, -9.4 + (i - 1) * 0.05 - (i == 3 and 0.25 or 0))
			* CFrame.Angles(math.rad(a), 0, 0), yellow)
	end
	for _, sx in ipairs({ -1.8, 1.8 }) do
		p("PlowArm", Vector3.new(0.4, 0.4, 1.6), at(sx, 2.0, -8.6), dark, Enum.Material.Metal, { CanCollide = false })
	end
	for i = 0, 4 do
		p("PlowStripe", Vector3.new(0.5, 0.95, 0.1), at(-3.8 + i * 1.9, 1.65, -9.65) * CFrame.Angles(math.rad(-8), 0, math.rad(30)),
			dark, Enum.Material.SmoothPlastic, { CanCollide = false })
	end
	Props.Place("DriftB", m, at(0, 0, -11.2), Vector3.new(0.9, 0.6, 0.45))

	surfaceText(bed, Enum.NormalId.Right, "СНЕГ СЮДА", Color3.new(1, 1, 1))
	surfaceText(bed, Enum.NormalId.Left, "СНЕГ СЮДА", Color3.new(1, 1, 1))

	m.PrimaryPart = bed
	prompt(bed, "Сдать снег", "Снегоуборочный грузовик")
	CollectionService:AddTag(bed, "SellPoint")
	return m
end

local function buildDumpster(parent, pos)
	local m = model("SnowBin", parent)
	local green = Color3.fromRGB(46, 118, 78)
	local dark = Color3.fromRGB(34, 74, 52)
	local bin = part({
		Name = "Bin",
		Size = Vector3.new(5, 3, 3.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.9, 0)),
		Color = green,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	part({ Name = "Rim", Size = Vector3.new(5.3, 0.3, 3.8), CFrame = CFrame.new(pos + Vector3.new(0, 3.45, 0)), Color = dark,
		Material = Enum.Material.Metal, Parent = m })
	-- открытая крышка откинута назад
	part({ Name = "Lid", Size = Vector3.new(5.2, 0.2, 3.6), CFrame = CFrame.new(pos + Vector3.new(0, 4.4, 2.6))
		* CFrame.Angles(math.rad(70), 0, 0), Color = dark, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	for _, x in ipairs({ -2, 2 }) do
		for _, z in ipairs({ -1.3, 1.3 }) do
			part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.35, 0.8, 0.8),
				CFrame = CFrame.new(pos + Vector3.new(x, 0.4, z)), Color = Color3.fromRGB(30, 30, 32), Material = Enum.Material.Rubber,
				CanCollide = false, Parent = m })
		end
		part({ Name = "Handle", Size = Vector3.new(0.25, 0.25, 1.6), CFrame = CFrame.new(pos + Vector3.new(x * 1.37, 2.8, 0)),
			Color = dark, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	end
	if not Props.Place("DriftB", m, CFrame.new(pos + Vector3.new(0, 3.0, 0)), Vector3.new(0.5, 0.5, 0.62)) then
		part({ Name = "Pile", Size = Vector3.new(4.6, 0.6, 3.1), CFrame = CFrame.new(pos + Vector3.new(0, 3.6, 0)),
			Color = Color3.fromRGB(245, 248, 255), Material = Enum.Material.Snow, Parent = m })
	end
	surfaceText(bin, Enum.NormalId.Front, "СНЕГ", Color3.new(1, 1, 1))
	surfaceText(bin, Enum.NormalId.Back, "СНЕГ", Color3.new(1, 1, 1))
	prompt(bin, "Сдать снег", "Контейнер для снега")
	CollectionService:AddTag(bin, "SellPoint")
	return m
end

-- Большой снеговик-приёмщик: подходишь — он втягивает снег из рюкзака.
-- yaw поворачивает лицо (по умолчанию лицо смотрит в -Z).
local function buildSnowman(parent, pos, yaw)
	local m = model("SellSnowman", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local snow = Color3.fromRGB(245, 248, 255)
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local function ball(name, d, y, props)
		local p = part({
			Name = name,
			Shape = Enum.PartType.Ball,
			Size = Vector3.new(d, d, d),
			CFrame = at(0, y, 0),
			Color = snow,
			Material = Enum.Material.Snow,
			Parent = m,
		})
		for k, v in pairs(props or {}) do
			p[k] = v
		end
		return p
	end
	local bottom = ball("Bottom", 9, 4.2)
	ball("Middle", 7, 10)
	ball("Head", 5.2, 14.8)
	-- угольки-пуговицы
	for _, y in ipairs({ 8.6, 10.2, 11.8 }) do
		local r = 3.5
		local dz = -math.sqrt(math.max(r * r - (y - 10) ^ 2, 0)) + 0.1
		part({ Name = "Button", Shape = Enum.PartType.Ball, Size = Vector3.new(0.7, 0.7, 0.7),
			CFrame = at(0, y, dz), Color = Color3.fromRGB(30, 30, 35), Parent = m })
	end
	-- глаза
	for _, x in ipairs({ -0.9, 0.9 }) do
		part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = Vector3.new(0.75, 0.75, 0.75),
			CFrame = at(x, 15.8, -2.25), Color = Color3.fromRGB(25, 25, 30), Parent = m })
	end
	-- нос-морковка
	part({ Name = "Nose", Shape = Enum.PartType.Cylinder, Size = Vector3.new(2.2, 0.7, 0.7),
		CFrame = at(0, 15, -3.2) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(240, 130, 40),
		Material = Enum.Material.SmoothPlastic, Parent = m })
	part({ Name = "NoseTip", Shape = Enum.PartType.Ball, Size = Vector3.new(0.5, 0.5, 0.5),
		CFrame = at(0, 15, -4.3), Color = Color3.fromRGB(240, 130, 40), Parent = m })
	-- широко открытый рот: сюда летит снег
	local mouth = part({ Name = "MouthHole", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 1.8, 1.8),
		CFrame = at(0, 13.75, -2.45) * CFrame.Angles(0, math.rad(90), 0),
		Color = Color3.fromRGB(40, 20, 30), Material = Enum.Material.SmoothPlastic, Parent = m })
	-- цилиндр
	part({ Name = "HatBrim", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 5.4, 5.4),
		CFrame = at(0, 17.1, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(30, 30, 40), Parent = m })
	part({ Name = "Hat", Shape = Enum.PartType.Cylinder, Size = Vector3.new(3.2, 3.6, 3.6),
		CFrame = at(0, 18.9, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(30, 30, 40), Parent = m })
	part({ Name = "HatBand", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.6, 3.7, 3.7),
		CFrame = at(0, 17.7, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(210, 50, 60), Parent = m })
	-- шарф
	part({ Name = "Scarf", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1, 5.6, 5.6),
		CFrame = at(0, 12.6, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(210, 50, 60),
		Material = Enum.Material.Fabric, Parent = m })
	part({ Name = "ScarfEnd", Size = Vector3.new(1.2, 3, 0.4), CFrame = at(1.4, 11, -2.9) * CFrame.Angles(0, 0, math.rad(-8)),
		Color = Color3.fromRGB(210, 50, 60), Material = Enum.Material.Fabric, Parent = m })
	-- руки-веточки
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Arm", Shape = Enum.PartType.Cylinder, Size = Vector3.new(5, 0.4, 0.4),
			CFrame = at(sx * 5.6, 11.5, 0) * CFrame.Angles(0, 0, math.rad(sx * 25)), Color = Color3.fromRGB(110, 70, 40),
			Material = Enum.Material.Wood, Parent = m })
	end
	-- табличка
	local sign = part({ Name = "Sign", Size = Vector3.new(6, 1.6, 0.3), CFrame = at(0, 1.6, -5.2) * CFrame.Angles(math.rad(-10), 0, 0),
		Color = Color3.fromRGB(150, 100, 65), Material = Enum.Material.Wood, Parent = m })
	surfaceText(sign, Enum.NormalId.Front, "СНЕГ СЮДА", Color3.new(1, 1, 1))
	part({ Name = "SignPost", Size = Vector3.new(0.4, 1.2, 0.4), CFrame = at(0, 0.6, -5.1),
		Color = Color3.fromRGB(110, 70, 40), Material = Enum.Material.Wood, Parent = m })
	-- точка, куда летит снег (Attachment у рта)
	local att = Instance.new("Attachment")
	att.Name = "Mouth"
	att.Parent = bottom -- WorldPosition задаём уже после Parent
	att.WorldPosition = mouth.Position
	local pp = prompt(bottom, "Сдать снег", "Снеговик-приёмщик")
	pp.MaxActivationDistance = 14
	CollectionService:AddTag(bottom, "SellPoint")
	CollectionService:AddTag(m, "SnowmanSeller")
	m.PrimaryPart = bottom
	return m
end

-- Деревянный ларёк: прилавок (Counter — точка взаимодействия), задняя стенка,
-- крыша со снегом, полосатый навес, вывеска, гирлянда. Перед смотрит в -Z (base).
local function stall(parent, name, base, W, stripeA, stripeB, title, titleColor)
	local m = model(name, parent)
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local wood = Color3.fromRGB(150, 104, 68)
	local dark = Color3.fromRGB(104, 70, 46)
	part({ Name = "Floor", Size = Vector3.new(W + 1, 0.4, 5.4), CFrame = at(0, 0.2, 1.2), Color = dark,
		Material = Enum.Material.WoodPlanks, Parent = m })
	local counter = part({ Name = "Counter", Size = Vector3.new(W, 3.5, 2.2), CFrame = at(0, 1.75, 0), Color = wood,
		Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "CounterTop", Size = Vector3.new(W + 0.5, 0.3, 2.6), CFrame = at(0, 3.62, -0.1), Color = dark,
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "BackWall", Size = Vector3.new(W, 8.6, 0.4), CFrame = at(0, 4.3, 3.6), Color = wood,
		Material = Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "SideWall", Size = Vector3.new(0.4, 5, 3.8), CFrame = at(sx * W / 2, 2.5, 1.7), Color = wood,
			Material = Enum.Material.WoodPlanks, Parent = m })
		part({ Name = "Post", Size = Vector3.new(0.6, 9, 0.6), CFrame = at(sx * (W / 2 - 0.1), 4.5, -1.0), Color = dark,
			Material = Enum.Material.Wood, Parent = m })
		part({ Name = "Post", Size = Vector3.new(0.6, 9.8, 0.6), CFrame = at(sx * (W / 2 - 0.1), 4.9, 3.6), Color = dark,
			Material = Enum.Material.Wood, Parent = m })
	end
	-- крыша: выше сзади, снег сверху
	local roof = at(0, 9.6, 1.3) * CFrame.Angles(math.rad(10), 0, 0)
	part({ Name = "Roof", Size = Vector3.new(W + 1.6, 0.4, 6.4), CFrame = roof, Color = dark, Material = Enum.Material.WoodPlanks,
		Parent = m })
	part({ Name = "RoofSnow", Size = Vector3.new(W + 1.2, 0.6, 6), CFrame = roof * CFrame.new(0.1, 0.45, 0.05),
		Color = Color3.fromRGB(244, 248, 255), Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	-- полосатый навес с фестонами
	local n = math.floor(W + 1)
	local slat = (W + 1) / n
	for i = 1, n do
		local x = -(W + 1) / 2 + (i - 0.5) * slat
		local c = i % 2 == 0 and stripeA or stripeB
		local aw = at(x, 8.2, -2.2) * CFrame.Angles(math.rad(24), 0, 0)
		part({ Name = "Awning", Size = Vector3.new(slat, 0.15, 2.8), CFrame = aw, Color = c, Material = Enum.Material.Fabric,
			CanCollide = false, Parent = m })
		part({ ClassName = "WedgePart", Name = "Scallop", Size = Vector3.new(slat * 0.98, 0.7, 0.12),
			CFrame = aw * CFrame.new(0, -0.35, -1.38) * CFrame.Angles(0, 0, math.pi), Color = c,
			Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
	end
	-- вывеска над крышей
	local board = part({ Name = "Board", Size = Vector3.new(W * 0.8, 2, 0.3), CFrame = at(0, 11.4, -0.6), Color = Color3.fromRGB(64, 42, 30),
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "BoardFrame", Size = Vector3.new(W * 0.8 + 0.4, 2.4, 0.2), CFrame = at(0, 11.4, -0.42), Color = Color3.fromRGB(236, 232, 222),
		Material = Enum.Material.Wood, Parent = m })
	surfaceText(board, Enum.NormalId.Front, title, titleColor)
	part({ Name = "BoardSnow", Size = Vector3.new(W * 0.8 + 0.2, 0.3, 0.5), CFrame = at(0, 12.6, -0.5),
		Color = Color3.fromRGB(244, 248, 255), Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	-- гирлянда под навесом
	local colors = { Color3.fromRGB(255, 90, 80), Color3.fromRGB(255, 210, 90), Color3.fromRGB(110, 220, 130),
		Color3.fromRGB(110, 170, 255) }
	local count = math.floor(W / 1.2)
	for i = 0, count do
		local x = -W / 2 + i * W / count
		local sag = math.sin(i / count * math.pi) * 0.5
		part({ Name = "Light", Shape = Enum.PartType.Ball, Size = Vector3.new(0.4, 0.4, 0.4), CFrame = at(x, 7.0 - sag, -1.2),
			Color = colors[i % #colors + 1], Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
	end
	return m, counter, at
end

local function buildShop(parent, pos, yaw)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local m, counter, at = stall(parent, "Shop", base, 10, Color3.fromRGB(214, 52, 48), Color3.fromRGB(246, 242, 236),
		"ЛАВКА", Color3.fromRGB(255, 230, 160))
	-- лопаты у задней стенки
	for i, x in ipairs({ -3.2, -1.2, 1.2, 3.2 }) do
		local lean = at(x, 3.0, 3.0) * CFrame.Angles(math.rad(-12), 0, math.rad((i % 2 == 0) and 6 or -6))
		part({ Name = "DisplayShaft", Size = Vector3.new(0.25, 4.6, 0.25), CFrame = lean * CFrame.new(0, 0.8, 0),
			Color = Color3.fromRGB(130, 90, 55), Material = Enum.Material.Wood, CanCollide = false, Parent = m })
		part({ Name = "DisplayGrip", Size = Vector3.new(1, 0.25, 0.25), CFrame = lean * CFrame.new(0, 3.1, 0),
			Color = Color3.fromRGB(40, 40, 46), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
		part({ Name = "DisplayBlade", Size = Vector3.new(1.5, 1.7, 0.15), CFrame = lean * CFrame.new(0, -2.2, 0),
			Color = i == 2 and Color3.fromRGB(70, 140, 220) or Color3.fromRGB(170, 176, 186), Material = Enum.Material.Metal,
			CanCollide = false, Parent = m })
	end
	-- ведро и рукавицы на прилавке
	part({ Name = "Bucket", Shape = Enum.PartType.Cylinder, Size = Vector3.new(1.3, 1.3, 1.3),
		CFrame = at(-3, 4.4, -0.2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(70, 140, 220),
		Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	part({ Name = "Mitten", Size = Vector3.new(0.9, 0.3, 1.2), CFrame = at(2.6, 3.92, -0.3) * CFrame.Angles(0, 0.4, 0),
		Color = Color3.fromRGB(200, 50, 50), Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
	prompt(counter, "Открыть магазин", "Лавка инструментов")
	CollectionService:AddTag(counter, "ShopPoint")
	return m
end

-- Прилавок с яйцами питомцев. Перед смотрит по направлению yaw (-Z модели).
local function buildPetShop(parent, pos, yaw)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local m, counter, at = stall(parent, "PetShop", base, 9, Color3.fromRGB(150, 92, 214), Color3.fromRGB(246, 242, 236),
		"ПИТОМЦЫ", Color3.fromRGB(255, 220, 255))
	-- Яйца в гнёздах на прилавке (цвета яиц из Config.Eggs по порядку)
	for i, x in ipairs({ -2.8, 0, 2.8 }) do
		local look = Config.Eggs[i]
		part({ Name = "Nest", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.5, 1.9, 1.9),
			CFrame = at(x, 4.0, -0.2) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(176, 140, 90),
			Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
		local egg = part({
			Name = "Egg" .. i,
			Size = Vector3.new(1.4, 1.9, 1.4),
			CFrame = at(x, 4.95, -0.2),
			Color = Color3.fromRGB(look.Color[1], look.Color[2], look.Color[3]),
			Material = Enum.Material[look.Material],
			CanCollide = false,
			Parent = m,
		})
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = egg
	end
	prompt(counter, "Питомцы", "Яйца питомцев")
	CollectionService:AddTag(counter, "PetShopPoint")
	return m
end

---------------------------------------------------------------------------
-- Участки
---------------------------------------------------------------------------
local groundStyles = {
	Path = { Material = Enum.Material.Brick, Color = Color3.fromRGB(150, 105, 90) },
	Grass = { Material = Enum.Material.Grass, Color = Color3.fromRGB(95, 115, 70) },
	Asphalt = { Material = Enum.Material.Asphalt, Color = Color3.fromRGB(62, 62, 68) },
	Cobble = { Material = Enum.Material.Cobblestone, Color = Color3.fromRGB(135, 128, 120) },
	Concrete = { Material = Enum.Material.Concrete, Color = Color3.fromRGB(150, 150, 155) },
	Ice = { Material = Enum.Material.Ice, Color = Color3.fromRGB(170, 214, 240) },
	Wood = { Material = Enum.Material.WoodPlanks, Color = Color3.fromRGB(150, 108, 72) },
}

-- Возвращает min/max углы участка в плоскости XZ.
function WorldBuilder.ZoneBounds(cfg)
	local half = Vector3.new(cfg.Size.X / 2, 0, cfg.Size.Y / 2)
	local c = Vector3.new(cfg.Center.X, 0, cfg.Center.Z)
	return c - half, c + half
end

-- Сторона участка со входом (табличка, ворота, контейнер). По умолчанию —
-- та, что обращена к центру своего места. Возвращает { axis, at, out }:
-- граница по оси axis ("X"/"Z") на координате at, «наружу» = out (±1).
local function frontInfo(cfg)
	local minC, maxC = WorldBuilder.ZoneBounds(cfg)
	local f = cfg.Front
	if not f then
		local region = Config.GetRegion(cfg.Region or "Town")
		local rz = region and region.Center.Z or 0
		f = cfg.Center.Z < rz and "+Z" or "-Z"
	end
	local axis = f:sub(2, 2)
	local out = f:sub(1, 1) == "+" and 1 or -1
	local at
	if axis == "Z" then
		at = out > 0 and maxC.Z or minC.Z
	else
		at = out > 0 and maxC.X or minC.X
	end
	return { axis = axis, at = at, out = out }
end
WorldBuilder.FrontInfo = frontInfo

local function buildZone(zonesFolder, cfg)
	local folder = Instance.new("Folder")
	folder.Name = cfg.Id
	folder:SetAttribute("DisplayName", cfg.Name)
	folder:SetAttribute("Price", cfg.Price)
	folder:SetAttribute("Clean", 0)
	folder.Parent = zonesFolder

	local minC, maxC = WorldBuilder.ZoneBounds(cfg)
	local style = groundStyles[cfg.Ground] or groundStyles.Path

	part({
		Name = "Ground",
		Size = Vector3.new(cfg.Size.X, 0.4, cfg.Size.Y),
		CFrame = CFrame.new(cfg.Center.X, GROUND_TOP - 0.2, cfg.Center.Z),
		Material = style.Material,
		Color = style.Color,
		Parent = folder,
	})

	-- Разметка на парковке
	if cfg.Ground == "Asphalt" then
		local stalls = math.floor(cfg.Size.X / 6)
		for i = 0, stalls do
			local x = minC.X + i * (cfg.Size.X / stalls)
			for _, zc in ipairs({ minC.Z + 7, maxC.Z - 7 }) do
				part({
					Name = "Line",
					Size = Vector3.new(0.3, 0.02, 12),
					CFrame = CFrame.new(x, GROUND_TOP + 0.01, zc),
					Color = Color3.fromRGB(235, 210, 60),
					Material = Enum.Material.SmoothPlastic,
					CanCollide = false,
					Parent = folder,
				})
			end
		end
	end

	-- Табличка
	local front = frontInfo(cfg)
	local out = front.out
	local alongZ = front.axis == "Z"
	-- точка на линии входа: along — вдоль границы, off — наружу от неё
	local function onFront(along, off)
		if alongZ then
			return Vector3.new(along, 0, front.at + out * off)
		end
		return Vector3.new(front.at + out * off, 0, along)
	end
	local outDir = alongZ and Vector3.new(0, 0, out) or Vector3.new(out, 0, 0)
	local signPos = alongZ and onFront(minC.X + 3, 2.5) or onFront(minC.Z + 3, 2.5)
	part({
		Name = "SignPost",
		Size = Vector3.new(0.5, 5, 0.5),
		CFrame = CFrame.new(signPos + Vector3.new(0, 2.5, 0)),
		Color = Color3.fromRGB(110, 75, 50),
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	local sign = part({
		Name = "Sign",
		Size = Vector3.new(6, 2.5, 0.3),
		CFrame = CFrame.lookAt(signPos + Vector3.new(0, 5.5, 0), signPos + Vector3.new(0, 5.5, 0) + outDir * 10),
		Color = Color3.fromRGB(70, 45, 30),
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	surfaceText(sign, Enum.NormalId.Front, cfg.Name, Color3.fromRGB(255, 240, 210))

	-- Контейнер для снега у входа
	buildDumpster(folder, alongZ and onFront(maxC.X - 4, 4) or onFront(maxC.Z - 4, 4))

	-- Барьер платных участков: невидимые стены (держат игрока) и низкая
	-- ограда из неровных ледяных глыб, у входа две ледяные колонны и замок.
	if cfg.Price > 0 then
		local barrier = model("Barrier", folder)
		local h = 9
		local t = 0.6
		local walls = {
			{ Vector3.new(cfg.Size.X + t, h, t), Vector3.new(cfg.Center.X, h / 2, minC.Z) },
			{ Vector3.new(cfg.Size.X + t, h, t), Vector3.new(cfg.Center.X, h / 2, maxC.Z) },
			{ Vector3.new(t, h, cfg.Size.Y + t), Vector3.new(minC.X, h / 2, cfg.Center.Z) },
			{ Vector3.new(t, h, cfg.Size.Y + t), Vector3.new(maxC.X, h / 2, cfg.Center.Z) },
		}
		for i, w in ipairs(walls) do
			local wall = part({
				Name = i == (alongZ and (out > 0 and 2 or 1) or (out > 0 and 4 or 3)) and "Gate" or "Wall",
				Size = w[1],
				CFrame = CFrame.new(w[2]),
				Transparency = 1,
				CastShadow = false,
				Parent = barrier,
			})
			wall:SetAttribute("LockedT", 1)
			if wall.Name == "Gate" then
				local pp = prompt(wall, "Открыть участок", cfg.Name .. ", " .. cfg.Price .. " монет", 0.5)
				pp.MaxActivationDistance = 16
				pp.Name = "UnlockPrompt"
				pp:SetAttribute("ZoneId", cfg.Id)
			end
		end
		local rng = Random.new(#cfg.Id * 131 + cfg.Price % 977)
		local ice = { Color3.fromRGB(176, 220, 255), Color3.fromRGB(150, 205, 250), Color3.fromRGB(200, 232, 255) }
		local function block(pos, along, len)
			local hgt = rng:NextNumber(4.2, 6.8)
			local p = part({
				Name = "Ice",
				Size = Vector3.new(len, hgt, rng:NextNumber(1.6, 2.6)),
				CFrame = CFrame.new(pos + Vector3.new(0, hgt / 2 - 0.4, 0))
					* CFrame.Angles(0, along + rng:NextNumber(-0.12, 0.12), rng:NextNumber(-0.06, 0.06)),
				Color = ice[rng:NextInteger(1, #ice)],
				Material = Enum.Material.Ice,
				Transparency = 0.12,
				CanCollide = false,
				CastShadow = false,
				Parent = barrier,
			})
			p:SetAttribute("LockedT", 0.12)
			local cap = part({
				Name = "IceSnow",
				Size = Vector3.new(len * 0.85, 0.35, p.Size.Z * 0.8),
				CFrame = p.CFrame * CFrame.new(rng:NextNumber(-0.2, 0.2), hgt / 2 + 0.1, 0),
				Color = Color3.fromRGB(244, 248, 255),
				Material = Enum.Material.Snow,
				CanCollide = false,
				Parent = barrier,
			})
			cap:SetAttribute("LockedT", 0)
		end
		local gateMid = alongZ and onFront(cfg.Center.X, 0) or onFront(cfg.Center.Z, 0)
		-- направление вдоль ворот
		local gateAlong = alongZ and Vector3.new(1, 0, 0) or Vector3.new(0, 0, 1)
		local gateTurn = alongZ and CFrame.identity or CFrame.Angles(0, math.rad(90), 0)
		local function side(a, b)
			local dir = b - a
			local len = dir.Magnitude
			local yaw = math.atan2(-dir.Z, dir.X)
			local s = 0
			while s < len - 0.5 do
				local l = math.min(rng:NextNumber(2.4, 4.4), len - s)
				local pos = a + dir.Unit * (s + l / 2)
				-- у входа проход между колоннами
				if (pos - gateMid).Magnitude > 3.2 then
					block(pos, yaw, l + 0.2)
				end
				s += l
			end
		end
		side(Vector3.new(minC.X, 0, minC.Z), Vector3.new(maxC.X, 0, minC.Z))
		side(Vector3.new(maxC.X, 0, minC.Z), Vector3.new(maxC.X, 0, maxC.Z))
		side(Vector3.new(maxC.X, 0, maxC.Z), Vector3.new(minC.X, 0, maxC.Z))
		side(Vector3.new(minC.X, 0, maxC.Z), Vector3.new(minC.X, 0, minC.Z))
		-- Вход: две колонны, между ними цепь с замком
		for _, sx in ipairs({ -1, 1 }) do
			local col = part({
				Name = "IcePillar",
				Size = Vector3.new(2.2, 9, 2.2),
				CFrame = CFrame.new(gateMid + gateAlong * (sx * 3.4) + Vector3.new(0, 4.3, 0)) * CFrame.Angles(0, math.rad(45), 0),
				Color = Color3.fromRGB(160, 214, 255),
				Material = Enum.Material.Ice,
				Transparency = 0.08,
				CanCollide = false,
				Parent = barrier,
			})
			col:SetAttribute("LockedT", 0.08)
			local tip = part({
				Name = "IceTip",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(2.4, 2.4, 2.4),
				CFrame = CFrame.new(gateMid + gateAlong * (sx * 3.4) + Vector3.new(0, 9.2, 0)),
				Color = Color3.fromRGB(244, 248, 255),
				Material = Enum.Material.Snow,
				CanCollide = false,
				Parent = barrier,
			})
			tip:SetAttribute("LockedT", 0)
		end
		for i = 0, 7 do
			local x = -2.6 + i * (5.2 / 7)
			local y = 6.2 - math.sin(i / 7 * math.pi) * 1.2
			local link = part({
				Name = "Chain",
				Shape = Enum.PartType.Ball,
				Size = Vector3.new(0.45, 0.45, 0.45),
				CFrame = CFrame.new(gateMid + gateAlong * x + Vector3.new(0, y, 0)),
				Color = Color3.fromRGB(90, 96, 108),
				Material = Enum.Material.Metal,
				CanCollide = false,
				Parent = barrier,
			})
			link:SetAttribute("LockedT", 0)
		end
		local lockCf = CFrame.new(gateMid + Vector3.new(0, 4.4, 0)) * gateTurn
		local body = part({ Name = "Padlock", Size = Vector3.new(1.6, 1.3, 0.6), CFrame = lockCf,
			Color = Color3.fromRGB(240, 190, 60), Material = Enum.Material.Metal, CanCollide = false, Parent = barrier })
		body:SetAttribute("LockedT", 0)
		local shackle = part({ Name = "Shackle", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.4, 1.3, 1.3),
			CFrame = lockCf * CFrame.new(0, 0.85, 0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(150, 156, 168),
			Material = Enum.Material.Metal, CanCollide = false, Parent = barrier })
		shackle:SetAttribute("LockedT", 0)
	end

	return folder
end

---------------------------------------------------------------------------
-- Сборка всей карты
---------------------------------------------------------------------------
local PLAY = { minX = -250, maxX = 250, minZ = -135, maxZ = 270 }

local function bench(parent, cf)
	local m = model("Bench", parent)
	local wood = Color3.fromRGB(140, 96, 62)
	local iron = Color3.fromRGB(40, 46, 56)
	for _, x in ipairs({ -2.2, 2.2 }) do
		part({ Name = "Leg", Size = Vector3.new(0.3, 1.6, 1.6), CFrame = cf * CFrame.new(x, 0.8, 0), Color = iron,
			Material = Enum.Material.Metal, Parent = m })
		part({ Name = "Leg", Size = Vector3.new(0.3, 2.2, 0.3), CFrame = cf * CFrame.new(x, 2.1, 0.75)
			* CFrame.Angles(math.rad(-10), 0, 0), Color = iron, Material = Enum.Material.Metal, Parent = m })
	end
	for i = 0, 2 do
		part({ Name = "Seat", Size = Vector3.new(5.4, 0.2, 0.45), CFrame = cf * CFrame.new(0, 1.65, -0.55 + i * 0.52),
			Color = wood, Material = Enum.Material.Wood, Parent = m })
	end
	for i = 0, 1 do
		part({ Name = "Back", Size = Vector3.new(5.4, 0.4, 0.15), CFrame = cf * CFrame.new(0, 2.35 + i * 0.6, 0.85 + i * 0.1)
			* CFrame.Angles(math.rad(-10), 0, 0), Color = wood, Material = Enum.Material.Wood, Parent = m })
	end
	part({ Name = "SeatSnow", Size = Vector3.new(4.6, 0.18, 1.2), CFrame = cf * CFrame.new(0.3, 1.84, 0),
		Color = Color3.fromRGB(244, 248, 255), Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	return m
end

local function crate(parent, cf, s)
	local p = part({ Name = "Crate", Size = Vector3.new(s, s, s), CFrame = cf * CFrame.new(0, s / 2, 0),
		Color = Color3.fromRGB(150, 110, 70), Material = Enum.Material.WoodPlanks, Parent = parent })
	part({ Name = "CrateSnow", Size = Vector3.new(s - 0.2, 0.25, s - 0.3), CFrame = cf * CFrame.new(0.05, s + 0.1, 0.05),
		Color = Color3.fromRGB(244, 248, 255), Material = Enum.Material.Snow, CanCollide = false, Parent = parent })
	return p
end

local function gift(parent, pos, s, color, rng)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi), 0)
	part({ Name = "Gift", Size = Vector3.new(s, s * 0.8, s), CFrame = cf * CFrame.new(0, s * 0.4, 0), Color = color,
		Material = Enum.Material.SmoothPlastic, Parent = parent })
	local ribbon = Color3.fromRGB(255, 225, 120)
	part({ Name = "Ribbon", Size = Vector3.new(s + 0.05, s * 0.8 + 0.05, s * 0.18), CFrame = cf * CFrame.new(0, s * 0.4, 0),
		Color = ribbon, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
	part({ Name = "Ribbon", Size = Vector3.new(s * 0.18, s * 0.8 + 0.05, s + 0.05), CFrame = cf * CFrame.new(0, s * 0.4, 0),
		Color = ribbon, Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = parent })
end

-- Большая ёлка с игрушками, гирляндой, звездой и подарками
local function christmasTree(parent, pos, rng)
	local m = model("ChristmasTree", parent)
	local scale = 1.6
	local tree = Props.Place("PineB", m, CFrame.new(pos - Vector3.new(0, 0.3, 0)), scale)
		or Decor.Pine(m, pos, scale, Random.new(7), "PineB")
	-- ярусы PineB (см. tools/meshes/make.py): высота 22, ширина 10, 5 ярусов
	local H = 22 * scale
	local colors = { Color3.fromRGB(230, 50, 50), Color3.fromRGB(255, 200, 60), Color3.fromRGB(70, 140, 255),
		Color3.fromRGB(240, 240, 255), Color3.fromRGB(200, 80, 220) }
	local base, span = 22 * 0.16, 22 * 0.84
	for k = 0, 4 do
		local f = k / 5
		local y0 = (base + span * f * 0.82) * scale
		local r = 5 * (1 - f * 0.68) * scale
		local n = math.floor(r * 2.2)
		for i = 1, n do
			local a = (i + rng:NextNumber(-0.3, 0.3)) / n * math.pi * 2
			local big = i % 3 == 0
			part({ Name = big and "Ornament" or "TreeLight", Shape = Enum.PartType.Ball,
				Size = Vector3.one * (big and 0.95 or 0.45),
				CFrame = CFrame.new(pos + Vector3.new(math.cos(a) * r * 0.9, y0 + (big and -0.25 or 0.35), math.sin(a) * r * 0.9)),
				Color = big and colors[rng:NextInteger(1, #colors)] or colors[(i + k) % #colors + 1],
				Material = big and Enum.Material.SmoothPlastic or Enum.Material.Neon,
				CanCollide = false, CastShadow = false, Parent = m })
		end
	end
	local R = 5 * scale
	local star = part({ Name = "Star", Size = Vector3.new(1.6, 1.6, 0.4), CFrame = CFrame.new(pos + Vector3.new(0, H + 0.9, 0))
		* CFrame.Angles(0, 0, math.rad(45)), Color = Color3.fromRGB(255, 214, 80), Material = Enum.Material.Neon,
		CanCollide = false, Parent = m })
	part({ Name = "Star", Size = Vector3.new(1.6, 1.6, 0.4), CFrame = CFrame.new(pos + Vector3.new(0, H + 0.9, 0)),
		Color = Color3.fromRGB(255, 214, 80), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	local glow = Instance.new("PointLight")
	glow.Range = 16
	glow.Color = Color3.fromRGB(255, 220, 120)
	glow.Parent = star
	local giftColors = { Color3.fromRGB(200, 40, 50), Color3.fromRGB(40, 120, 200), Color3.fromRGB(60, 160, 80),
		Color3.fromRGB(230, 160, 40), Color3.fromRGB(150, 70, 190) }
	for i = 1, 9 do
		local a = i / 9 * math.pi * 2 + rng:NextNumber(-0.2, 0.2)
		local r = R + rng:NextNumber(0.8, 2.5)
		gift(m, pos + Vector3.new(math.cos(a) * r, 0, math.sin(a) * r), rng:NextNumber(1.2, 2.2),
			giftColors[i % #giftColors + 1], rng)
	end
	return m, tree
end

function WorldBuilder.Build()
	Decor.ResetTerrain()
	buildLighting()
	Props.Load()
	local rng = Random.new(2026)

	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	-- Дороги с разметкой
	local road = Color3.fromRGB(78, 80, 88)
	part({
		Name = "Road",
		Size = Vector3.new(520, 0.2, 10),
		CFrame = CFrame.new(0, 0.05, -14),
		Color = road,
		Material = Enum.Material.Asphalt,
		Parent = map,
	})
	part({
		Name = "Road",
		Size = Vector3.new(10, 0.2, 60),
		CFrame = CFrame.new(0, 0.05, 25),
		Color = road,
		Material = Enum.Material.Asphalt,
		Parent = map,
	})
	for x = -250, 250, 9 do
		if math.abs(x) > 7 then
			part({ Name = "Road", Size = Vector3.new(4, 0.02, 0.3), CFrame = CFrame.new(x + rng:NextNumber(-0.3, 0.3), 0.16, -14),
				Color = Color3.fromRGB(230, 226, 205), Material = Enum.Material.SmoothPlastic, CanCollide = false,
				Transparency = rng:NextNumber(0, 0.35), Parent = map })
		end
	end

	-- Спавн: круглая площадка из брусчатки
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Shape = Enum.PartType.Cylinder
	spawn.Size = Vector3.new(0.4, 13, 13)
	spawn.CFrame = CFrame.new(0, 0.2, 10) * CFrame.Angles(0, 0, math.rad(90))
	spawn.Color = Color3.fromRGB(150, 156, 168)
	spawn.Material = Enum.Material.Cobblestone
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map
	part({ Name = "Road", Shape = Enum.PartType.Cylinder, Size = Vector3.new(0.3, 14.4, 14.4),
		CFrame = CFrame.new(0, 0.15, 10) * CFrame.Angles(0, 0, math.rad(90)), Color = Color3.fromRGB(110, 112, 120),
		Material = Enum.Material.Slate, Parent = map })

	-- Хаб
	buildShop(map, Vector3.new(-20, 0, 6), math.rad(-90))
	buildPetShop(map, Vector3.new(-24, 0, 38), math.rad(-90))
	buildTruck(map, Vector3.new(20, 0, 6), math.rad(180))
	buildSnowman(map, Vector3.new(26, 0, 40), math.rad(90))
	bench(map, CFrame.new(-10.5, 0, 12) * CFrame.Angles(0, math.rad(-90), 0))
	bench(map, CFrame.new(10.5, 0, 30) * CFrame.Angles(0, math.rad(90), 0))
	local crates = model("Crates", map)
	crate(crates, CFrame.new(-28.5, 0, 3) * CFrame.Angles(0, 0.3, 0), 2.6)
	crate(crates, CFrame.new(-28.8, 0, 6.2) * CFrame.Angles(0, -0.2, 0), 2.2)
	crate(crates, CFrame.new(-28.6, 2.6, 3.1) * CFrame.Angles(0, 0.8, 0), 1.8)

	-- Фонари вдоль главной дороги и на улице к площади
	for _, x in ipairs({ -230, -200, -170, -140, -110, -80, -50, -20, 20, 50, 80, 110, 140, 170, 200, 230 }) do
		Decor.Lamp(map, Vector3.new(x, 0, -20.5), math.pi)
	end
	for _, z in ipairs({ 0, 20, 40 }) do
		Decor.Lamp(map, Vector3.new(-7, 0, z), math.rad(-90))
		Decor.Lamp(map, Vector3.new(7, 0, z), math.rad(90))
	end

	-- Участки
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = workspace
	for _, cfg in ipairs(Config.Zones) do
		buildZone(zonesFolder, cfg)
	end

	-- Дома (двери к дороге)
	local houses = model("Houses", map)
	local function house(pos, size, wall, roof, facing)
		Decor.House(houses, pos, size, wall, roof, facing, rng)
	end
	house(Vector3.new(0, 0, -78), Vector3.new(26, 12, 16), Color3.fromRGB(176, 78, 66), Color3.fromRGB(62, 58, 62), math.pi)
	house(Vector3.new(64, 0, -90), Vector3.new(30, 12, 16), Color3.fromRGB(108, 138, 178), Color3.fromRGB(56, 60, 72), math.pi)
	house(Vector3.new(-70, 0, -91), Vector3.new(40, 15, 18), Color3.fromRGB(206, 194, 168), Color3.fromRGB(86, 62, 56), math.pi)
	house(Vector3.new(-61, 0, 86), Vector3.new(16, 14, 28), Color3.fromRGB(212, 168, 92), Color3.fromRGB(92, 60, 50), math.rad(-90))
	house(Vector3.new(61, 0, 86), Vector3.new(16, 14, 28), Color3.fromRGB(138, 168, 118), Color3.fromRGB(88, 58, 52), math.rad(90))
	house(Vector3.new(165, 0, -113), Vector3.new(46, 14, 16), Color3.fromRGB(70, 108, 158), Color3.fromRGB(48, 54, 64), math.pi)
	house(Vector3.new(-180, 0, -113), Vector3.new(62, 17, 18), Color3.fromRGB(188, 118, 88), Color3.fromRGB(78, 50, 46), math.pi)
	house(Vector3.new(130, 0, 103), Vector3.new(38, 12, 14), Color3.fromRGB(204, 200, 150), Color3.fromRGB(146, 58, 50), 0)
	house(Vector3.new(-140, 0, 108), Vector3.new(46, 15, 18), Color3.fromRGB(108, 128, 140), Color3.fromRGB(58, 68, 80), 0)
	house(Vector3.new(0, 0, 254), Vector3.new(60, 18, 24), Color3.fromRGB(198, 204, 214), Color3.fromRGB(88, 94, 110), 0)

	-- Заборчик вокруг заднего двора
	Decor.Fence(map, Vector3.new(38, 0, -76), Vector3.new(38, 0, -24), rng)
	Decor.Fence(map, Vector3.new(90, 0, -76), Vector3.new(90, 0, -24), rng)

	-- Ёлка на площади
	christmasTree(map, Vector3.new(0, 0, 128), rng)

	-- Где можно ставить декор: не на участках, дорогах, хабе и не впритык к постройкам
	local overlap = OverlapParams.new()
	overlap.FilterType = Enum.RaycastFilterType.Exclude
	overlap.FilterDescendantsInstances = { workspace.Terrain }
	local function free(p, r)
		if math.abs(p.X) < 36 + r and p.Z > -26 - r and p.Z < 54 + r then
			return false
		end
		if math.abs(p.Z + 14) < 7 + r and math.abs(p.X) < 262 then
			return false
		end
		for _, cfg in ipairs(Config.Zones) do
			local minC, maxC = WorldBuilder.ZoneBounds(cfg)
			if p.X > minC.X - 7 - r and p.X < maxC.X + 7 + r and p.Z > minC.Z - 7 - r and p.Z < maxC.Z + 7 + r then
				return false
			end
		end
		for _, hit in ipairs(workspace:GetPartBoundsInBox(CFrame.new(p.X, 12, p.Z), Vector3.new(r * 2, 26, r * 2), overlap)) do
			if hit.Name ~= "Ground" then
				return false
			end
		end
		return true
	end

	-- Остановка автобуса в горный посёлок (у дороги рядом с хабом)
	local H = {
		part = part, model = model, surfaceText = surfaceText, prompt = prompt, buildTruck = buildTruck,
		bench = bench, crate = crate, stall = stall, zoneBounds = WorldBuilder.ZoneBounds,
	}
	Mountain.BusStop(map, H, Vector3.new(36, 0, -7), 0, "Mountain", "Town", Vector3.new(30, 0, 40), 1)

	-- Рельеф, лес, камни
	Decor.Terrain(PLAY, free, rng)
	Decor.Scatter(map, PLAY, free, rng)

	-- Горный посёлок: сначала рельеф (опоры подъёмника встают на склон), потом постройки
	local MP = Mountain.PLAY
	Decor.Terrain(MP, function()
		return false
	end, rng, {
		fill = { Vector3.new(2016, -8, 64), Vector3.new(1344, 12, 1408) },
		bounds = { x0 = 1344, x1 = 2688, z0 = -640, z1 = 768 },
		mounds = 0,
	})
	local mountainRoot = Mountain.Build(map, H, rng)
	local function freeM(p, r)
		if not Mountain.Free(p, r, WorldBuilder.ZoneBounds) then
			return false
		end
		for _, hit in ipairs(workspace:GetPartBoundsInBox(CFrame.new(p.X, 12, p.Z), Vector3.new(r * 2, 26, r * 2), overlap)) do
			if hit.Name ~= "Ground" then
				return false
			end
		end
		return true
	end
	Decor.AddMounds(MP, freeM, rng, 14)
	Decor.Scatter(mountainRoot, MP, freeM, rng, { name = "MountainNature", clusters = 12, singles = 24, edge = 300, bushes = false,
		maxY = 90 })

	-- Отвалы снега вдоль главной дороги (с разрывами, чтобы можно было перейти)
	local piles = model("RoadPiles", map)
	local function nearLamp(x)
		return (math.abs(x) + 10) % 30 < 7 or (math.abs(x) + 10) % 30 > 23
	end
	for x = -248, 248, 13 do
		local px = x + rng:NextNumber(-2, 2)
		local busStop = px > 20 and px < 54 -- там остановка автобуса
		if rng:NextNumber() < 0.6 and math.abs(px) > 40 and not busStop then
			Decor.Drift(piles, Vector3.new(px, 0, -6.6 + rng:NextNumber(-0.4, 0.4)), rng:NextNumber(-0.08, 0.08),
				rng:NextNumber(8, 13), rng)
		end
		local inZone = false
		for _, cfg in ipairs(Config.Zones) do
			local minC, maxC = WorldBuilder.ZoneBounds(cfg)
			if cfg.Center.Z < 0 and px > minC.X - 9 and px < maxC.X + 9 then
				inZone = true
			end
		end
		if not inZone and not nearLamp(px) and math.abs(px) > 40 and rng:NextNumber() < 0.7 then
			Decor.Drift(piles, Vector3.new(px, 0, -21.4), math.pi + rng:NextNumber(-0.08, 0.08), rng:NextNumber(7, 10), rng)
		end
	end

	return zonesFolder
end

WorldBuilder.GroundTop = GROUND_TOP

return WorldBuilder
