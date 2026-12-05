-- Строит карту кодом при запуске сервера: освещение, землю, хаб с магазином
-- и грузовиком, участки с барьерами и табличками, декор (дома, ёлки, фонари).
-- Так плейс полностью живёт в git, а в Studio можно потом всё украсить руками.

local CollectionService = game:GetService("CollectionService")
local Lighting = game:GetService("Lighting")

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local WorldBuilder = {}

local GROUND_TOP = 0.05 -- верх площадок участков, на нём лежит снег

local function part(props)
	local p = Instance.new("Part")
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
end

---------------------------------------------------------------------------
-- Декор
---------------------------------------------------------------------------
local function buildPine(parent, pos, scale)
	local m = model("Pine", parent)
	scale = scale or 1
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = Vector3.new(4 * scale, 1.2 * scale, 1.2 * scale),
		CFrame = CFrame.new(pos + Vector3.new(0, 2 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 60, 40),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- Ярусы хвои: квадратные блоки, повёрнутые через один, сверху шапка снега.
	local tiers = 4
	for i = 1, tiers do
		local w = (7 - i * 1.3) * scale
		local h = 2.2 * scale
		local y = (3 + (i - 1) * 2) * scale
		local rot = CFrame.Angles(0, math.rad(i % 2 == 0 and 45 or 0), 0)
		part({
			Name = "Needles",
			Size = Vector3.new(w, h, w),
			CFrame = CFrame.new(pos + Vector3.new(0, y + h / 2, 0)) * rot,
			Color = Color3.fromRGB(40, 85, 60),
			Material = Enum.Material.Grass,
			Parent = m,
		})
		part({
			Name = "SnowCap",
			Size = Vector3.new(w * 0.92, 0.45 * scale, w * 0.92),
			CFrame = CFrame.new(pos + Vector3.new(0, y + h + 0.2 * scale, 0)) * rot,
			Color = Color3.fromRGB(245, 248, 255),
			Material = Enum.Material.Snow,
			Parent = m,
		})
	end
	return m
end

local function buildHouse(parent, pos, size, wallColor, roofColor, facing)
	-- facing: угол поворота по Y (радианы), дверь смотрит в -Z локально
	local m = model("House", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, facing or 0, 0)
	local w, h, d = size.X, size.Y, size.Z

	part({
		Name = "Walls",
		Size = Vector3.new(w, h, d),
		CFrame = base * CFrame.new(0, h / 2, 0),
		Color = wallColor,
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	-- Двускатная крыша из двух клиньев
	local roofH = h * 0.6
	for _, side in ipairs({ -1, 1 }) do
		part({
			Name = "Roof",
			Shape = Enum.PartType.Wedge,
			Size = Vector3.new(d + 2, roofH, w / 2 + 1),
			CFrame = base
				* CFrame.new(side * (w / 4 + 0.5), h + roofH / 2, 0)
				* CFrame.Angles(0, math.rad(-side * 90), 0),
			Color = roofColor,
			Material = Enum.Material.Slate,
			Parent = m,
		})
	end
	-- Дверь
	part({
		Name = "Door",
		Size = Vector3.new(3, 6, 0.3),
		CFrame = base * CFrame.new(0, 3, -d / 2 - 0.1),
		Color = Color3.fromRGB(110, 60, 40),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	-- Окна со светом
	for _, x in ipairs({ -w / 3, w / 3 }) do
		local win = part({
			Name = "Window",
			Size = Vector3.new(3, 3, 0.3),
			CFrame = base * CFrame.new(x, h * 0.55, -d / 2 - 0.1),
			Color = Color3.fromRGB(255, 215, 140),
			Material = Enum.Material.Neon,
			Parent = m,
		})
		local light = Instance.new("SurfaceLight")
		light.Face = Enum.NormalId.Front
		light.Brightness = 1.5
		light.Range = 10
		light.Color = Color3.fromRGB(255, 210, 150)
		light.Parent = win
	end
	-- Труба
	part({
		Name = "Chimney",
		Size = Vector3.new(2, 4, 2),
		CFrame = base * CFrame.new(w / 4, h + roofH * 0.7, d / 4),
		Color = Color3.fromRGB(120, 70, 60),
		Material = Enum.Material.Brick,
		Parent = m,
	})
	return m
end

local function buildLamp(parent, pos)
	local m = model("Lamp", parent)
	part({
		Name = "Pole",
		Size = Vector3.new(0.5, 10, 0.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 5, 0)),
		Color = Color3.fromRGB(40, 40, 45),
		Material = Enum.Material.Metal,
		Parent = m,
	})
	local bulb = part({
		Name = "Bulb",
		Size = Vector3.new(1.4, 1.4, 1.4),
		Shape = Enum.PartType.Ball,
		CFrame = CFrame.new(pos + Vector3.new(0, 10.4, 0)),
		Color = Color3.fromRGB(255, 225, 170),
		Material = Enum.Material.Neon,
		CanCollide = false,
		Parent = m,
	})
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1.2
	light.Color = Color3.fromRGB(255, 215, 160)
	light.Parent = bulb
	return m
end

local function buildFence(parent, a, b)
	local m = model("Fence", parent)
	local dir = b - a
	local len = dir.Magnitude
	local cf = CFrame.lookAt(a + dir / 2, b)
	for _, y in ipairs({ 1.2, 2.6 }) do
		part({
			Name = "Rail",
			Size = Vector3.new(0.3, 0.3, len),
			CFrame = cf + Vector3.new(0, y, 0),
			Color = Color3.fromRGB(120, 85, 60),
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	local posts = math.max(2, math.floor(len / 4) + 1)
	for i = 0, posts - 1 do
		local p = a + dir * (i / (posts - 1))
		part({
			Name = "Post",
			Size = Vector3.new(0.5, 3.4, 0.5),
			CFrame = CFrame.new(p + Vector3.new(0, 1.7, 0)),
			Color = Color3.fromRGB(110, 75, 50),
			Material = Enum.Material.Wood,
			Parent = m,
		})
		part({
			Name = "PostSnow",
			Size = Vector3.new(0.6, 0.25, 0.6),
			CFrame = CFrame.new(p + Vector3.new(0, 3.5, 0)),
			Color = Color3.fromRGB(245, 248, 255),
			Material = Enum.Material.Snow,
			CanCollide = false,
			Parent = m,
		})
	end
	return m
end

local function buildTruck(parent, pos, facing)
	local m = model("SnowTruck", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, facing or 0, 0)
	local orange = Color3.fromRGB(235, 120, 30)
	-- Кузов (сюда сдают снег)
	local bed = part({
		Name = "Bed",
		Size = Vector3.new(7, 4, 10),
		CFrame = base * CFrame.new(0, 3.5, 2),
		Color = orange,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	part({
		Name = "BedSnow",
		Size = Vector3.new(6.4, 1.2, 9.4),
		CFrame = base * CFrame.new(0, 5.8, 2),
		Color = Color3.fromRGB(245, 248, 255),
		Material = Enum.Material.Snow,
		Parent = m,
	})
	-- Кабина
	part({
		Name = "Cab",
		Size = Vector3.new(7, 5, 4),
		CFrame = base * CFrame.new(0, 4, -5.5),
		Color = orange,
		Material = Enum.Material.Metal,
		Parent = m,
	})
	part({
		Name = "Windshield",
		Size = Vector3.new(6, 2, 0.2),
		CFrame = base * CFrame.new(0, 5.2, -7.55),
		Color = Color3.fromRGB(150, 190, 220),
		Material = Enum.Material.Glass,
		Transparency = 0.3,
		Parent = m,
	})
	-- Отвал
	part({
		Name = "Plow",
		Size = Vector3.new(9, 2.5, 0.6),
		CFrame = base * CFrame.new(0, 1.4, -8.6) * CFrame.Angles(math.rad(-15), 0, 0),
		Color = Color3.fromRGB(240, 200, 40),
		Material = Enum.Material.Metal,
		Parent = m,
	})
	for _, z in ipairs({ -5, 4 }) do
		for _, x in ipairs({ -3.6, 3.6 }) do
			part({
				Name = "Wheel",
				Shape = Enum.PartType.Cylinder,
				Size = Vector3.new(1, 3, 3),
				CFrame = base * CFrame.new(x, 1.5, z),
				Color = Color3.fromRGB(30, 30, 30),
				Material = Enum.Material.Rubber,
				Parent = m,
			})
		end
	end
	local beacon = part({
		Name = "Beacon",
		Size = Vector3.new(1, 0.6, 1),
		CFrame = base * CFrame.new(0, 6.8, -5.5),
		Color = Color3.fromRGB(255, 170, 40),
		Material = Enum.Material.Neon,
		Parent = m,
	})
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 170, 40)
	light.Range = 12
	light.Parent = beacon

	surfaceText(bed, Enum.NormalId.Right, "СНЕГ СЮДА", Color3.new(1, 1, 1))
	surfaceText(bed, Enum.NormalId.Left, "СНЕГ СЮДА", Color3.new(1, 1, 1))

	m.PrimaryPart = bed
	prompt(bed, "Сдать снег", "Снегоуборочный грузовик")
	CollectionService:AddTag(bed, "SellPoint")
	return m
end

local function buildDumpster(parent, pos)
	local m = model("SnowBin", parent)
	local bin = part({
		Name = "Bin",
		Size = Vector3.new(5, 3, 3.5),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.5, 0)),
		Color = Color3.fromRGB(50, 120, 80),
		Material = Enum.Material.Metal,
		Parent = m,
	})
	part({
		Name = "Snow",
		Size = Vector3.new(4.6, 0.6, 3.1),
		CFrame = CFrame.new(pos + Vector3.new(0, 3.2, 0)),
		Color = Color3.fromRGB(245, 248, 255),
		Material = Enum.Material.Snow,
		Parent = m,
	})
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

local function buildShop(parent, pos)
	local m = model("Shop", parent)
	local wood = Color3.fromRGB(150, 100, 65)
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(10, 3.5, 3),
		CFrame = CFrame.new(pos + Vector3.new(0, 1.75, 0)),
		Color = wood,
		Material = Enum.Material.WoodPlanks,
		Parent = m,
	})
	for _, x in ipairs({ -4.6, 4.6 }) do
		part({
			Name = "Pillar",
			Size = Vector3.new(0.6, 8, 0.6),
			CFrame = CFrame.new(pos + Vector3.new(x, 4, 1.2)),
			Color = wood,
			Material = Enum.Material.Wood,
			Parent = m,
		})
	end
	part({
		Name = "Awning",
		Size = Vector3.new(11, 0.4, 5),
		CFrame = CFrame.new(pos + Vector3.new(0, 8.2, 0.2)) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = Color3.fromRGB(200, 50, 50),
		Material = Enum.Material.Fabric,
		Parent = m,
	})
	local board = part({
		Name = "Board",
		Size = Vector3.new(8, 2, 0.3),
		CFrame = CFrame.new(pos + Vector3.new(0, 9.6, -1.6)),
		Color = Color3.fromRGB(60, 40, 30),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	surfaceText(board, Enum.NormalId.Front, "ИНСТРУМЕНТЫ", Color3.fromRGB(255, 230, 160))
	-- Лопаты на витрине
	for i, x in ipairs({ -3, 0, 3 }) do
		part({
			Name = "DisplayShaft",
			Size = Vector3.new(0.25, 4, 0.25),
			CFrame = CFrame.new(pos + Vector3.new(x, 5.5, 1.6)) * CFrame.Angles(0, 0, math.rad(10 - i * 5)),
			Color = Color3.fromRGB(130, 90, 55),
			Material = Enum.Material.Wood,
			CanCollide = false,
			Parent = m,
		})
	end
	prompt(counter, "Открыть магазин", "Лавка инструментов")
	CollectionService:AddTag(counter, "ShopPoint")
	return m
end

-- Прилавок с яйцами питомцев. Перед смотрит по направлению yaw (-Z модели).
local function buildPetShop(parent, pos, yaw)
	local m = model("PetShop", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw, 0)
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local counter = part({
		Name = "Counter",
		Size = Vector3.new(9, 3.2, 3),
		CFrame = at(0, 1.6, 0),
		Color = Color3.fromRGB(150, 95, 205),
		Material = Enum.Material.SmoothPlastic,
		Parent = m,
	})
	part({
		Name = "Top",
		Size = Vector3.new(9.6, 0.3, 3.4),
		CFrame = at(0, 3.35, 0),
		Color = Color3.fromRGB(245, 248, 255),
		Material = Enum.Material.Snow,
		Parent = m,
	})
	for _, x in ipairs({ -4.2, 4.2 }) do
		part({
			Name = "Pillar",
			Size = Vector3.new(0.5, 7.5, 0.5),
			CFrame = at(x, 3.75, 1.2),
			Color = Color3.fromRGB(110, 60, 160),
			Material = Enum.Material.SmoothPlastic,
			Parent = m,
		})
	end
	part({
		Name = "Roof",
		Size = Vector3.new(10, 0.4, 4.6),
		CFrame = at(0, 7.7, 0.2) * CFrame.Angles(math.rad(-12), 0, 0),
		Color = Color3.fromRGB(150, 90, 200),
		Material = Enum.Material.Fabric,
		Parent = m,
	})
	local board = part({
		Name = "Board",
		Size = Vector3.new(7, 1.8, 0.3),
		CFrame = at(0, 9.0, -1.4),
		Color = Color3.fromRGB(60, 40, 80),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	surfaceText(board, Enum.NormalId.Front, "ПИТОМЦЫ", Color3.fromRGB(255, 220, 255))
	-- Яйца на прилавке (цвета яиц из Config.Eggs по порядку)
	for i, x in ipairs({ -2.8, 0, 2.8 }) do
		local look = Config.Eggs[i]
		local egg = part({
			Name = "Egg" .. i,
			Size = Vector3.new(1.4, 1.9, 1.4),
			CFrame = at(x, 4.45, 0),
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
}

-- Возвращает min/max углы участка в плоскости XZ.
function WorldBuilder.ZoneBounds(cfg)
	local half = Vector3.new(cfg.Size.X / 2, 0, cfg.Size.Y / 2)
	local c = Vector3.new(cfg.Center.X, 0, cfg.Center.Z)
	return c - half, c + half
end

-- Сторона участка, обращённая к центру карты (там табличка и вход).
local function frontInfo(cfg)
	local minC, maxC = WorldBuilder.ZoneBounds(cfg)
	if cfg.Center.Z < 0 then
		return maxC.Z, 1 -- передняя граница z = max, «наружу» = +Z
	else
		return minC.Z, -1
	end
end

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
	local frontZ, out = frontInfo(cfg)
	local signPos = Vector3.new(minC.X + 3, 0, frontZ + out * 2.5)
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
		CFrame = CFrame.lookAt(signPos + Vector3.new(0, 5.5, 0), signPos + Vector3.new(0, 5.5, out * 10)),
		Color = Color3.fromRGB(70, 45, 30),
		Material = Enum.Material.Wood,
		Parent = folder,
	})
	surfaceText(sign, Enum.NormalId.Front, cfg.Name, Color3.fromRGB(255, 240, 210))

	-- Контейнер для снега у входа
	buildDumpster(folder, Vector3.new(maxC.X - 4, 0, frontZ + out * 4))

	-- Ледяной барьер для платных участков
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
				Name = i == (out > 0 and 2 or 1) and "Gate" or "Wall",
				Size = w[1],
				CFrame = CFrame.new(w[2]),
				Color = Color3.fromRGB(170, 215, 255),
				Material = Enum.Material.Ice,
				Transparency = 0.55,
				CastShadow = false,
				Parent = barrier,
			})
			if wall.Name == "Gate" then
				local pp = prompt(wall, "Открыть участок", cfg.Name .. " — " .. cfg.Price .. " монет", 0.5)
				pp.MaxActivationDistance = 16
				pp.Name = "UnlockPrompt"
				pp:SetAttribute("ZoneId", cfg.Id)
			end
		end
	end

	return folder
end

---------------------------------------------------------------------------
-- Сборка всей карты
---------------------------------------------------------------------------
function WorldBuilder.Build()
	buildLighting()

	local map = Instance.new("Folder")
	map.Name = "Map"
	map.Parent = workspace

	-- Заснеженная земля вокруг
	part({
		Name = "Ground",
		Size = Vector3.new(600, 4, 600),
		CFrame = CFrame.new(0, -2, 0),
		Color = Color3.fromRGB(235, 240, 250),
		Material = Enum.Material.Snow,
		Parent = map,
	})

	-- Дороги
	local road = Color3.fromRGB(85, 85, 92)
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

	-- Спавн
	local spawn = Instance.new("SpawnLocation")
	spawn.Name = "Spawn"
	spawn.Anchored = true
	spawn.Size = Vector3.new(10, 0.4, 10)
	spawn.CFrame = CFrame.new(0, 0.2, 10)
	spawn.Color = Color3.fromRGB(120, 170, 220)
	spawn.Material = Enum.Material.Ice
	spawn.Neutral = true
	spawn.Duration = 0
	spawn.TopSurface = Enum.SurfaceType.Smooth
	spawn.Parent = map

	-- Хаб
	buildShop(map, Vector3.new(-20, 0, 6))
	buildPetShop(map, Vector3.new(-24, 0, 38), math.rad(-90))
	buildTruck(map, Vector3.new(20, 0, 6), math.rad(180))
	buildSnowman(map, Vector3.new(26, 0, 40), math.rad(90))

	for _, x in ipairs({ -230, -200, -170, -140, -110, -80, -50, -20, 20, 50, 80, 110, 140, 170, 200, 230 }) do
		buildLamp(map, Vector3.new(x, 0, -20))
	end
	for _, z in ipairs({ 0, 20, 40 }) do
		buildLamp(map, Vector3.new(-7, 0, z))
		buildLamp(map, Vector3.new(7, 0, z))
	end

	-- Участки
	local zonesFolder = Instance.new("Folder")
	zonesFolder.Name = "Zones"
	zonesFolder.Parent = workspace
	for _, cfg in ipairs(Config.Zones) do
		buildZone(zonesFolder, cfg)
	end

	-- Дома
	buildHouse(map, Vector3.new(0, 0, -76), Vector3.new(26, 12, 16), Color3.fromRGB(180, 80, 70), Color3.fromRGB(70, 60, 60), 0)
	buildHouse(map, Vector3.new(64, 0, -88), Vector3.new(30, 12, 16), Color3.fromRGB(110, 140, 180), Color3.fromRGB(60, 60, 70), 0)
	buildHouse(map, Vector3.new(-70, 0, -90), Vector3.new(44, 16, 20), Color3.fromRGB(200, 190, 170), Color3.fromRGB(80, 70, 70), 0)
	buildHouse(map, Vector3.new(-56, 0, 86), Vector3.new(16, 14, 30), Color3.fromRGB(210, 170, 90), Color3.fromRGB(90, 60, 50), math.rad(-90))
	buildHouse(map, Vector3.new(56, 0, 86), Vector3.new(16, 14, 30), Color3.fromRGB(140, 170, 120), Color3.fromRGB(90, 60, 50), math.rad(90))

	-- Здания у дальних участков
	buildHouse(map, Vector3.new(165, 0, -112), Vector3.new(50, 14, 16), Color3.fromRGB(70, 110, 160), Color3.fromRGB(50, 55, 65), 0)
	buildHouse(map, Vector3.new(-180, 0, -112), Vector3.new(70, 18, 18), Color3.fromRGB(190, 120, 90), Color3.fromRGB(80, 50, 45), 0)
	buildHouse(map, Vector3.new(130, 0, 102), Vector3.new(40, 12, 14), Color3.fromRGB(200, 200, 150), Color3.fromRGB(150, 60, 50), 0)
	buildHouse(map, Vector3.new(-140, 0, 108), Vector3.new(50, 16, 18), Color3.fromRGB(110, 130, 140), Color3.fromRGB(60, 70, 80), 0)
	buildHouse(map, Vector3.new(0, 0, 252), Vector3.new(70, 20, 28), Color3.fromRGB(200, 205, 215), Color3.fromRGB(90, 95, 110), 0)

	-- Заборчик вокруг заднего двора
	buildFence(map, Vector3.new(38, 0, -76), Vector3.new(38, 0, -24))
	buildFence(map, Vector3.new(90, 0, -76), Vector3.new(90, 0, -24))

	-- Ёлка на площади
	buildPine(map, Vector3.new(0, 0, 124), 2.2)

	-- Ёлки вокруг (случайно, но одинаково при каждом запуске)
	local rng = Random.new(2026)
	local function blocked(p)
		if math.abs(p.X) < 34 and p.Z > -26 and p.Z < 52 then
			return true -- хаб и дорога на площадь
		end
		if math.abs(p.Z + 14) < 10 and math.abs(p.X) < 125 then
			return true -- главная дорога
		end
		for _, cfg in ipairs(Config.Zones) do
			local minC, maxC = WorldBuilder.ZoneBounds(cfg)
			if p.X > minC.X - 8 and p.X < maxC.X + 8 and p.Z > minC.Z - 30 and p.Z < maxC.Z + 8 then
				return true -- участок и дом за ним
			end
		end
		return false
	end
	local placed = 0
	local tries = 0
	while placed < 70 and tries < 2000 do
		tries = tries + 1
		local p = Vector3.new(rng:NextNumber(-180, 180), 0, rng:NextNumber(-160, 180))
		if not blocked(p) then
			buildPine(map, p, rng:NextNumber(0.8, 1.6))
			placed = placed + 1
		end
	end

	return zonesFolder
end

WorldBuilder.GroundTop = GROUND_TOP

return WorldBuilder
