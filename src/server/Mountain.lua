-- Горный посёлок (второе место на карте) и автобусные остановки.
--
--   Mountain.BusStop(parent, H, pos, yaw, toRegion, here, lookAt, side) — остановка с автобусом
--   Mountain.Build(map, H, rng) — посёлок: дороги, озеро, база, подъёмник
--
-- H — помощники WorldBuilder: part, model, surfaceText, prompt, buildTruck,
-- bench, crate, stall, zoneBounds.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Decor = require(script.Parent.Decor)

local Mountain = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad

local SNOW = Color3.fromRGB(244, 248, 255)
local DARK = Color3.fromRGB(42, 46, 54)
local GLASS = Color3.fromRGB(150, 182, 205)
local STEEL = Color3.fromRGB(150, 156, 166)

Mountain.CENTER = V(2000, 0, 0)
Mountain.PLAY = { minX = 1790, maxX = 2210, minZ = -170, maxZ = 210, mountains = 1.8 }
Mountain.ROADS = {
	{ c = V(2000, 0, -118), s = V(400, 0, 10) }, -- вдоль посёлка
	{ c = V(2000, 0, -34), s = V(10, 0, 168) }, -- к подъёмнику
}

---------------------------------------------------------------------------
-- Автобус: пригородный, белый с полосой; дверь справа спереди.
-- Начало — земля под серединой, вперёд — -Z.
---------------------------------------------------------------------------
local function bus(parent, H, base, routeText, stripe)
	local part, model = H.part, H.model
	local m = model("Bus", parent)
	local function at(x, y, z)
		return base * CF(x, y, z)
	end
	local white = Color3.fromRGB(236, 236, 230)
	local L, W = 22, 7
	part({ Name = "Body", Size = V(W, 3.0, L), CFrame = at(0, 2.7, 0), Color = white, Parent = m })
	part({ Name = "Stripe", Size = V(W + 0.06, 0.7, L - 1), CFrame = at(0, 3.6, 0.4), Color = stripe, Parent = m })
	part({ Name = "Skirt", Size = V(W - 0.2, 0.9, L - 0.6), CFrame = at(0, 1.25, 0), Color = DARK, Parent = m })
	part({ Name = "Roof", Size = V(W - 0.1, 0.5, L - 0.2), CFrame = at(0, 7.65, 0), Color = white, Parent = m })
	part({ Name = "RoofCap", Size = V(W - 1.6, 0.5, L - 3), CFrame = at(0, 8.1, 0.6), Color = Color3.fromRGB(210, 212, 210),
		Parent = m })
	part({ Name = "RoofSnow", Size = V(W - 2, 0.35, L - 5), CFrame = at(0.2, 8.5, 1.2), Color = SNOW,
		Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	-- окна по бокам: стекло лентой, между ними стойки
	for _, s in ipairs({ -1, 1 }) do
		part({ Name = "Windows", Size = V(0.1, 3.0, L - 2.4), CFrame = at(s * (W / 2 + 0.02), 5.7, 0.9), Color = GLASS,
			Material = Enum.Material.Glass, Transparency = 0.25, Parent = m })
		for i = 0, 6 do
			local z = -L / 2 + 1.7 + i * ((L - 2.6) / 6)
			if not (s == 1 and z < -5.5) then
				part({ Name = "Pillar", Size = V(0.16, 3.0, 0.35), CFrame = at(s * (W / 2 + 0.06), 5.7, z), Color = white,
					Parent = m })
			end
		end
		part({ Name = "BeltLine", Size = V(0.14, 0.25, L), CFrame = at(s * (W / 2 + 0.05), 4.25, 0), Color = DARK,
			Parent = m })
	end
	-- дверь (справа спереди) — на ней кнопка поездки
	local door = part({ Name = "Door", Size = V(0.14, 5.6, 2.6), CFrame = at(W / 2 + 0.08, 4.1, -L / 2 + 3.4),
		Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.3, Parent = m })
	part({ Name = "DoorFrame", Size = V(0.1, 5.8, 0.18), CFrame = at(W / 2 + 0.12, 4.1, -L / 2 + 3.4), Color = DARK,
		Parent = m })
	-- перед: лобовое стекло, табло маршрута, фары
	part({ Name = "Windshield", Size = V(W - 0.4, 3.6, 0.1), CFrame = at(0, 5.6, -L / 2 - 0.02) * ANG(rad(-4), 0, 0),
		Color = GLASS, Material = Enum.Material.Glass, Transparency = 0.25, Parent = m })
	local sign = part({ Name = "RouteSign", Size = V(W - 1.2, 0.8, 0.12), CFrame = at(0, 7.0, -L / 2 - 0.12),
		Color = Color3.fromRGB(20, 20, 22), Parent = m })
	local label = H.surfaceText(sign, Enum.NormalId.Front, routeText, Color3.fromRGB(255, 170, 40))
	label.Font = Enum.Font.Arcade
	part({ Name = "FrontPanel", Size = V(W, 2.6, 0.2), CFrame = at(0, 2.7, -L / 2 - 0.05), Color = white, Parent = m })
	part({ Name = "Bumper", Size = V(W + 0.2, 0.7, 0.5), CFrame = at(0, 1.3, -L / 2 - 0.2), Color = DARK, Parent = m })
	part({ Name = "Bumper", Size = V(W + 0.2, 0.7, 0.5), CFrame = at(0, 1.3, L / 2 + 0.2), Color = DARK, Parent = m })
	for _, s in ipairs({ -1, 1 }) do
		part({ Name = "Headlight", Size = V(1.0, 0.5, 0.1), CFrame = at(s * 2.4, 2.2, -L / 2 - 0.16),
			Color = Color3.fromRGB(255, 244, 214), Material = Enum.Material.Neon, Parent = m })
		part({ Name = "TailLight", Size = V(0.6, 1.0, 0.1), CFrame = at(s * 2.9, 2.6, L / 2 + 0.06),
			Color = Color3.fromRGB(190, 30, 30), Material = Enum.Material.Neon, Parent = m })
		-- зеркала на «рожках»
		part({ Name = "MirrorArm", Size = V(0.12, 0.12, 1.4), CFrame = at(s * 3.8, 6.9, -L / 2 - 0.4) * ANG(0, s * rad(-30), 0),
			Color = DARK, CanCollide = false, Parent = m })
		part({ Name = "Mirror", Size = V(0.2, 1.2, 0.5), CFrame = at(s * 4.1, 6.3, -L / 2 - 0.9), Color = DARK,
			CanCollide = false, Parent = m })
	end
	part({ Name = "RearWindow", Size = V(W - 1.2, 2.0, 0.1), CFrame = at(0, 6.0, L / 2 + 0.02), Color = GLASS,
		Material = Enum.Material.Glass, Transparency = 0.25, Parent = m })
	-- колёса и арки
	for _, s in ipairs({ -1, 1 }) do
		for _, z in ipairs({ -L / 2 + 4, L / 2 - 4.5 }) do
			part({ Name = "Arch", Size = V(0.3, 1.6, 3.6), CFrame = at(s * (W / 2 - 0.05), 2.1, z), Color = DARK, Parent = m })
			part({ Name = "Wheel", Shape = Enum.PartType.Cylinder, Size = V(1.0, 2.7, 2.7), CFrame = at(s * (W / 2 - 0.45), 1.35, z),
				Color = Color3.fromRGB(28, 28, 30), Parent = m })
			part({ Name = "Rim", Shape = Enum.PartType.Cylinder, Size = V(1.06, 1.5, 1.5), CFrame = at(s * (W / 2 - 0.45), 1.35, z),
				Color = STEEL, Material = Enum.Material.Metal, Parent = m })
		end
	end
	return m, door
end

-- Остановка: навес со скамейкой и табличкой, рядом автобус.
-- Начало — край тротуара, навес смотрит на дорогу (локальная -Z).
function Mountain.BusStop(parent, H, pos, yaw, toRegion, here, lookAt, side)
	local part, model = H.part, H.model
	local region = Config.GetRegion(toRegion)
	local m = model("BusStop", parent)
	m:SetAttribute("To", toRegion)
	local base = CF(pos) * ANG(0, yaw, 0)
	local function at(x, y, z)
		return base * CF(x, y, z)
	end
	-- навес
	part({ Name = "Pad", Size = V(12, 0.3, 6), CFrame = at(0, 0.15, 2), Color = Color3.fromRGB(150, 150, 156),
		Material = Enum.Material.Concrete, Parent = m })
	for _, x in ipairs({ -5, 5 }) do
		part({ Name = "Post", Size = V(0.3, 7, 0.3), CFrame = at(x, 3.5, 4.4), Color = DARK, Material = Enum.Material.Metal, Parent = m })
		part({ Name = "Post", Size = V(0.3, 7, 0.3), CFrame = at(x, 3.5, 0.4), Color = DARK, Material = Enum.Material.Metal, Parent = m })
	end
	part({ Name = "Roof", Size = V(11.4, 0.35, 5.4), CFrame = at(0, 7.1, 2.2) * ANG(rad(4), 0, 0), Color = DARK,
		Material = Enum.Material.Metal, Parent = m })
	part({ Name = "RoofSnow", Size = V(10.8, 0.5, 4.8), CFrame = at(0.2, 7.5, 2.3) * ANG(rad(4), 0, 0), Color = SNOW,
		Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	part({ Name = "BackGlass", Size = V(10, 4.6, 0.12), CFrame = at(0, 3.6, 4.4), Color = GLASS,
		Material = Enum.Material.Glass, Transparency = 0.45, Parent = m })
	part({ Name = "SideGlass", Size = V(0.12, 4.6, 3.6), CFrame = at(-5, 3.6, 2.4), Color = GLASS,
		Material = Enum.Material.Glass, Transparency = 0.45, Parent = m })
	H.bench(m, at(0.6, 0.3, 3.2) * ANG(0, math.pi, 0))
	-- табличка на столбе: «А» и куда идёт автобус
	part({ Name = "SignPole", Size = V(0.25, 8.5, 0.25), CFrame = at(6.6, 4.25, 0.4), Color = DARK, Parent = m })
	local plate = part({ Name = "StopSign", Size = V(2.4, 2.4, 0.15), CFrame = at(6.6, 7.4, 0.4), Color = Color3.fromRGB(255, 205, 40),
		Parent = m })
	H.surfaceText(plate, Enum.NormalId.Front, "А", Color3.fromRGB(30, 60, 140))
	H.surfaceText(plate, Enum.NormalId.Back, "А", Color3.fromRGB(30, 60, 140))
	local route = part({ Name = "RoutePlate", Size = V(4.6, 1.4, 0.12), CFrame = at(-1, 6.2, 4.3), Color = Color3.fromRGB(30, 60, 140),
		Parent = m })
	H.surfaceText(route, Enum.NormalId.Front, region.Name, Color3.new(1, 1, 1))
	-- автобус у остановки, дверью к навесу
	local busBase = base * CF(0, 0, -6) * ANG(0, rad(-90), 0)
	local _, door = bus(m, H, busBase, string.upper(region.Name),
		toRegion == "Mountain" and Color3.fromRGB(40, 130, 150) or Color3.fromRGB(200, 70, 50))
	local pp = H.prompt(door, "Поехать", "Автобус: " .. region.Name, 0)
	pp.Name = "TravelPrompt"
	pp.MaxActivationDistance = 14
	pp:SetAttribute("To", toRegion)
	CollectionService:AddTag(door, "BusDoor")
	-- Точка, куда приезжают в это место: за краем автобуса и в стороне от
	-- навеса (side: -1 слева, 1 справа), лицом к lookAt — камера встанет за
	-- спину и не упрётся в стекло
	local spot = at(14.5 * (side or -1), 0.1, 0).Position
	local face = lookAt and V(lookAt.X, spot.Y, lookAt.Z) or (spot + base.LookVector)
	local arrive = part({ Name = "Arrival", Size = V(2, 0.2, 2), CFrame = CFrame.lookAt(spot, face),
		Transparency = 1, CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
	arrive:SetAttribute("Region", here)
	CollectionService:AddTag(arrive, "Arrival")
	return m, arrive
end

---------------------------------------------------------------------------
-- Подъёмник: станция внизу, опоры по склону, канат, кресла
---------------------------------------------------------------------------
local function station(parent, H, pos, yaw, title)
	local part, model = H.part, H.model
	local m = model("LiftStation", parent)
	local base = CF(pos) * ANG(0, yaw, 0)
	local function at(x, y, z)
		return base * CF(x, y, z)
	end
	local blue = Color3.fromRGB(40, 92, 160)
	part({ Name = "Platform", Size = V(18, 1, 16), CFrame = at(0, 0.5, 0), Color = Color3.fromRGB(140, 140, 146),
		Material = Enum.Material.Concrete, Parent = m })
	for _, x in ipairs({ -7.5, 7.5 }) do
		for _, z in ipairs({ -6.5, 6.5 }) do
			part({ Name = "Column", Size = V(0.8, 9, 0.8), CFrame = at(x, 5.5, z), Color = blue, Material = Enum.Material.Metal,
				Parent = m })
		end
	end
	part({ Name = "Roof", Size = V(17, 0.6, 15), CFrame = at(0, 10.2, 0), Color = blue, Material = Enum.Material.Metal,
		Parent = m })
	part({ Name = "RoofSnow", Size = V(16, 0.6, 14), CFrame = at(0, 10.7, 0), Color = SNOW, Material = Enum.Material.Snow,
		CanCollide = false, Parent = m })
	-- приводной шкив
	part({ Name = "Bullwheel", Shape = Enum.PartType.Cylinder, Size = V(0.5, 5.6, 5.6),
		CFrame = at(0, 7.2, 0) * ANG(0, 0, rad(90)), Color = Color3.fromRGB(210, 60, 50), Material = Enum.Material.Metal, Parent = m })
	part({ Name = "WheelHub", Shape = Enum.PartType.Cylinder, Size = V(1.6, 1.2, 1.2),
		CFrame = at(0, 7.6, 0) * ANG(0, 0, rad(90)), Color = DARK, Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Drive", Size = V(4, 2.4, 3), CFrame = at(0, 9, 2.4), Color = DARK, Material = Enum.Material.Metal, Parent = m })
	-- будка оператора
	part({ Name = "Booth", Size = V(4, 4.4, 4), CFrame = at(-6, 3.2, 4.5), Color = Color3.fromRGB(230, 226, 214),
		Material = Enum.Material.WoodPlanks, Parent = m })
	part({ Name = "BoothWindow", Size = V(4.1, 1.6, 2.6), CFrame = at(-6, 3.9, 4.5), Color = GLASS,
		Material = Enum.Material.Glass, Transparency = 0.3, Parent = m })
	part({ Name = "BoothRoof", Size = V(4.6, 0.4, 4.6), CFrame = at(-6, 5.6, 4.5), Color = blue, Parent = m })
	if title then
		local sign = part({ Name = "Sign", Size = V(11, 1.6, 0.25), CFrame = at(0, 11.6, -7.6), Color = blue, Parent = m })
		H.surfaceText(sign, Enum.NormalId.Front, title, Color3.new(1, 1, 1))
	end
	return m
end

local function pylon(parent, H, foot, top, yaw)
	local part, model = H.part, H.model
	local m = model("Pylon", parent)
	local h = top.Y - foot.Y
	local blue = Color3.fromRGB(40, 92, 160)
	part({ Name = "Footing", Size = V(3, 1.6, 3), CFrame = CF(foot + V(0, 0.4, 0)), Color = Color3.fromRGB(140, 140, 146),
		Material = Enum.Material.Concrete, Parent = m })
	part({ Name = "Mast", Shape = Enum.PartType.Cylinder, Size = V(h, 1.1, 1.1), CFrame = CF(foot + V(0, h / 2, 0))
		* ANG(0, 0, rad(90)), Color = blue, Material = Enum.Material.Metal, Parent = m })
	local arm = CF(top) * ANG(0, yaw, 0)
	part({ Name = "Crossarm", Size = V(6.4, 0.6, 0.8), CFrame = arm * CF(0, 0.4, 0), Color = blue, Material = Enum.Material.Metal,
		Parent = m })
	for _, s in ipairs({ -1, 1 }) do
		part({ Name = "Sheaves", Size = V(0.6, 0.5, 3.2), CFrame = arm * CF(s * 2.4, -0.05, 0), Color = DARK,
			Material = Enum.Material.Metal, Parent = m })
	end
	-- лесенка
	for i = 1, math.floor(h / 1.4) do
		part({ Name = "Rung", Size = V(0.9, 0.1, 0.1), CFrame = CF(foot + V(0, i * 1.4, 0.65)) * ANG(0, yaw, 0), Color = DARK,
			CanCollide = false, Parent = m })
	end
	part({ Name = "CapSnow", Size = V(5.8, 0.3, 0.7), CFrame = arm * CF(0, 0.85, 0), Color = SNOW, Material = Enum.Material.Snow,
		CanCollide = false, Parent = m })
	return m
end

local function chair(parent, H, cf)
	local part, model = H.part, H.model
	local m = model("LiftChair", parent)
	local function at(x, y, z)
		return cf * CF(x, y, z)
	end
	part({ Name = "Grip", Size = V(0.5, 0.6, 0.8), CFrame = at(0, 0, 0), Color = DARK, Material = Enum.Material.Metal,
		CanCollide = false, Parent = m })
	part({ Name = "Hanger", Size = V(0.18, 3.4, 0.18), CFrame = at(0, -1.8, 0), Color = STEEL, Material = Enum.Material.Metal,
		CanCollide = false, Parent = m })
	part({ Name = "Frame", Size = V(3.4, 0.18, 0.18), CFrame = at(0, -3.5, 0), Color = STEEL, Material = Enum.Material.Metal,
		CanCollide = false, Parent = m })
	part({ Name = "Seat", Size = V(3.2, 0.3, 1.3), CFrame = at(0, -3.75, -0.5), Color = Color3.fromRGB(40, 92, 160),
		CanCollide = false, Parent = m })
	part({ Name = "Back", Size = V(3.2, 1.3, 0.2), CFrame = at(0, -3.05, 0.1), Color = Color3.fromRGB(40, 92, 160),
		CanCollide = false, Parent = m })
	part({ Name = "Bar", Size = V(3.2, 0.12, 0.12), CFrame = at(0, -2.7, -1.15), Color = STEEL, Material = Enum.Material.Metal,
		CanCollide = false, Parent = m })
	part({ Name = "SeatSnow", Size = V(2.6, 0.18, 1.0), CFrame = at(0.2, -3.5, -0.5), Color = SNOW,
		Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	m.PrimaryPart = m.Grip
	return m
end

local function cable(parent, H, a, b)
	local d = (b - a).Magnitude
	H.part({ Name = "Cable", Size = V(0.14, 0.14, d), CFrame = CFrame.lookAt((a + b) / 2, b), Color = DARK,
		Material = Enum.Material.Metal, CanCollide = false, CastShadow = false, Parent = parent })
end

-- Возвращает папку SkiLift: точки маршрута в атрибутах P1..Pn (верх по
-- середине каната), Offset — полуширина между ветками, кресла в Chairs.
local function buildLift(parent, H, bottom, top)
	local folder = Instance.new("Model")
	folder.Name = "SkiLift"
	folder.Parent = parent
	local dir = (top - bottom)
	dir = V(dir.X, 0, dir.Z).Unit
	local yaw = math.atan2(-dir.X, -dir.Z)
	station(folder, H, bottom, yaw + math.pi, "КАНАТНАЯ ДОРОГА")
	local topY = Decor.GroundY(top.X, top.Z)
	station(folder, H, V(top.X, topY, top.Z), yaw, nil)

	local points = { bottom + V(0, 7.6, 0) }
	local flat = V(top.X - bottom.X, 0, top.Z - bottom.Z)
	local len = flat.Magnitude
	local n = math.floor(len / 46)
	for i = 1, n - 1 do
		local p = bottom + flat * (i / n)
		local g = Decor.GroundY(p.X, p.Z)
		local t = V(p.X, g + 13, p.Z)
		pylon(folder, H, V(p.X, g, p.Z), t, yaw)
		table.insert(points, t)
	end
	table.insert(points, V(top.X, topY + 7.6, top.Z))
	local right = V(-dir.Z, 0, dir.X)
	local OFF = 2.4
	for i = 1, #points - 1 do
		cable(folder, H, points[i] + right * OFF, points[i + 1] + right * OFF)
		cable(folder, H, points[i] - right * OFF, points[i + 1] - right * OFF)
	end
	for i, p in ipairs(points) do
		folder:SetAttribute("P" .. i, p)
	end
	folder:SetAttribute("Count", #points)
	folder:SetAttribute("Offset", OFF)
	-- кресла: по канату вверх справа, вниз слева (клиент их двигает)
	local chairs = Instance.new("Folder")
	chairs.Name = "Chairs"
	chairs.Parent = folder
	local total = 0
	for i = 1, #points - 1 do
		total += (points[i + 1] - points[i]).Magnitude
	end
	local count = math.floor(total * 2 / 22)
	for i = 0, count - 1 do
		local s = i / count * 2 * total
		local up = s < total
		local d = up and s or (2 * total - s)
		local p = points[1]
		for k = 1, #points - 1 do
			local seg = (points[k + 1] - points[k]).Magnitude
			if d <= seg then
				p = points[k]:Lerp(points[k + 1], d / seg)
				break
			end
			d -= seg
		end
		local side = up and right * OFF or -right * OFF
		local facing = up and dir or -dir
		local c = chair(chairs, H, CFrame.lookAt(p + side, p + side + facing))
		c:SetAttribute("S", i / count)
	end
	return folder
end

---------------------------------------------------------------------------
-- Мелочи посёлка
---------------------------------------------------------------------------
local function skiRack(parent, H, cf, rng)
	local part, model = H.part, H.model
	local m = model("SkiRack", parent)
	local wood = Color3.fromRGB(120, 84, 56)
	for _, x in ipairs({ -3, 3 }) do
		part({ Name = "Post", Size = V(0.3, 2.6, 0.3), CFrame = cf * CF(x, 1.3, 0), Color = wood, Material = Enum.Material.Wood, Parent = m })
	end
	part({ Name = "Rail", Size = V(6.6, 0.3, 0.4), CFrame = cf * CF(0, 2.4, 0), Color = wood, Material = Enum.Material.Wood, Parent = m })
	part({ Name = "RailSnow", Size = V(6.4, 0.2, 0.5), CFrame = cf * CF(0, 2.65, 0), Color = SNOW, Material = Enum.Material.Snow,
		CanCollide = false, Parent = m })
	local colors = { Color3.fromRGB(220, 50, 50), Color3.fromRGB(40, 110, 210), Color3.fromRGB(250, 190, 40),
		Color3.fromRGB(40, 170, 110), Color3.fromRGB(30, 30, 34) }
	for i = 0, 7 do
		local x = -2.6 + i * 0.75
		local c = colors[rng:NextInteger(1, #colors)]
		local lean = CF(x, 1.5, 0.45) * ANG(rad(-14), 0, rng:NextNumber(-0.05, 0.05))
		part({ Name = "Ski", Size = V(0.22, 3.4, 0.06), CFrame = cf * lean * CF(-0.13, 0, 0), Color = c, CanCollide = false, Parent = m })
		part({ Name = "Ski", Size = V(0.22, 3.4, 0.06), CFrame = cf * lean * CF(0.13, 0, 0), Color = c, CanCollide = false, Parent = m })
	end
	return m
end

local function snowCannon(parent, H, pos, yaw)
	local part, model = H.part, H.model
	local m = model("SnowCannon", parent)
	local base = CF(pos) * ANG(0, yaw, 0)
	part({ Name = "Base", Size = V(2.6, 0.8, 2.6), CFrame = base * CF(0, 0.4, 0), Color = DARK, Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Post", Shape = Enum.PartType.Cylinder, Size = V(5, 0.5, 0.5), CFrame = base * CF(0, 3, 0) * ANG(0, 0, rad(90)),
		Color = STEEL, Material = Enum.Material.Metal, Parent = m })
	local head = base * CF(0, 5.6, 0) * ANG(rad(25), 0, 0)
	part({ Name = "Barrel", Shape = Enum.PartType.Cylinder, Size = V(2.6, 2.2, 2.2), CFrame = head * ANG(0, rad(90), 0),
		Color = Color3.fromRGB(230, 200, 40), Material = Enum.Material.Metal, Parent = m })
	local ring = part({ Name = "Nozzle", Shape = Enum.PartType.Cylinder, Size = V(0.3, 2.4, 2.4),
		CFrame = head * CF(0, 0, -1.3) * ANG(0, rad(90), 0), Color = DARK, Material = Enum.Material.Metal, Parent = m })
	local att = Instance.new("Attachment")
	att.Parent = ring
	att.WorldCFrame = head * CF(0, 0, -1.5)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Spray"
	e.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
	e.LightEmission = 0.3
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 0.6) })
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	e.Lifetime = NumberRange.new(1.6, 2.4)
	e.Speed = NumberRange.new(18, 26)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Acceleration = V(0, -6, 0)
	e.Rate = 60
	e.EmissionDirection = Enum.NormalId.Front
	e.Parent = att
	-- направление эмиттера — по -Z головы
	local localFwd = att.WorldCFrame:VectorToObjectSpace(head.LookVector)
	for _, face in ipairs(Enum.NormalId:GetEnumItems()) do
		if Vector3.FromNormalId(face):Dot(localFwd) > 0.9 then
			e.EmissionDirection = face
		end
	end
	return m
end

-- Замёрзшее озеро вокруг участка: неровный лёд, камыш и сугробы по берегу
local function frozenLake(parent, H, center, rx, rz, rng)
	local part = H.part
	local m = H.model("FrozenLake", parent)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		local r = rng:NextNumber(0.55, 0.75)
		local c = center + V(math.cos(a) * rx * 0.45, 0, math.sin(a) * rz * 0.45)
		part({ Name = "Ground", Shape = Enum.PartType.Cylinder, Size = V(0.2, rx * r * 2, rx * r * 2),
			CFrame = CF(c.X, 0.0, c.Z) * ANG(0, 0, rad(90)), Color = Color3.fromRGB(150, 196, 226),
			Material = Enum.Material.Ice, Parent = m })
	end
	part({ Name = "Ground", Shape = Enum.PartType.Cylinder, Size = V(0.2, rz * 1.6, rz * 1.6),
		CFrame = CF(center.X, 0.0, center.Z) * ANG(0, 0, rad(90)), Color = Color3.fromRGB(150, 196, 226),
		Material = Enum.Material.Ice, Parent = m })
	-- камыш на западном берегу
	for _ = 1, 9 do
		local a = rng:NextNumber(rad(120), rad(240))
		local c = center + V(math.cos(a) * rx * 1.1, 0, math.sin(a) * rz * 1.1)
		for _ = 1, 5 do
			local h = rng:NextNumber(2, 3.6)
			local p = c + V(rng:NextNumber(-1.2, 1.2), 0, rng:NextNumber(-1.2, 1.2))
			part({ Name = "Reed", Size = V(0.12, h, 0.12), CFrame = CF(p + V(0, h / 2, 0)) * ANG(rng:NextNumber(-0.2, 0.2), 0,
				rng:NextNumber(-0.2, 0.2)), Color = Color3.fromRGB(150, 120, 70), CanCollide = false, Parent = m })
		end
	end
	return m
end

-- Указатель на перекрёстке
local function signpost(parent, H, pos, arrows)
	local part = H.part
	local m = H.model("Signpost", parent)
	local wood = Color3.fromRGB(110, 76, 50)
	part({ Name = "Pole", Size = V(0.5, 9, 0.5), CFrame = CF(pos + V(0, 4.5, 0)), Color = wood, Material = Enum.Material.Wood, Parent = m })
	for i, a in ipairs(arrows) do
		local cf = CF(pos + V(0, 8.4 - i * 1.3, 0)) * ANG(0, a[2], 0) * CF(2.2, 0, 0)
		local board = part({ Name = "Arrow", Size = V(4.6, 1.0, 0.2), CFrame = cf, Color = Color3.fromRGB(150, 104, 64),
			Material = Enum.Material.Wood, Parent = m })
		part({ Name = "ArrowTip", Size = V(0.7, 0.7, 0.2), CFrame = cf * CF(2.45, 0, 0) * ANG(0, 0, rad(45)),
			Color = Color3.fromRGB(150, 104, 64), Material = Enum.Material.Wood, Parent = m })
		H.surfaceText(board, Enum.NormalId.Front, a[1], Color3.fromRGB(255, 240, 210))
		H.surfaceText(board, Enum.NormalId.Back, a[1], Color3.fromRGB(255, 240, 210))
	end
	part({ Name = "PoleSnow", Size = V(0.7, 0.3, 0.7), CFrame = CF(pos + V(0, 9.1, 0)), Color = SNOW,
		Material = Enum.Material.Snow, CanCollide = false, Parent = m })
	return m
end

---------------------------------------------------------------------------
-- Посёлок
---------------------------------------------------------------------------
function Mountain.Build(map, H, rng)
	local part, model = H.part, H.model
	local root = model("Mountain", map)
	local road = Color3.fromRGB(78, 80, 88)
	for _, r in ipairs(Mountain.ROADS) do
		part({ Name = "Road", Size = V(r.s.X, 0.2, r.s.Z), CFrame = CF(r.c.X, 0.05, r.c.Z), Color = road,
			Material = Enum.Material.Asphalt, Parent = root })
	end
	for x = 1806, 2194, 9 do
		if math.abs(x - 2000) > 7 then
			part({ Name = "Road", Size = V(4, 0.02, 0.3), CFrame = CF(x, 0.16, -118), Color = Color3.fromRGB(230, 226, 205),
				Material = Enum.Material.SmoothPlastic, CanCollide = false, Transparency = rng:NextNumber(0, 0.35), Parent = root })
		end
	end
	-- площадка перед подъёмником
	part({ Name = "Road", Size = V(60, 0.2, 14), CFrame = CF(2000, 0.05, 152), Color = Color3.fromRGB(120, 122, 130),
		Material = Enum.Material.Slate, Parent = root })
	part({ Name = "Road", Size = V(10, 0.2, 10), CFrame = CF(2000, 0.05, 54), Color = road,
		Material = Enum.Material.Asphalt, Parent = root })

	-- остановка (автобус обратно в город) и грузовик для сдачи снега
	local _, arrive = Mountain.BusStop(root, H, V(1972, 0, -126.5), math.pi, "Town", "Mountain", V(2000, 0, 0))
	H.buildTruck(root, V(2030, 0, -102), rad(-90))
	signpost(root, H, V(2008.5, 0, -108), {
		{ "Каток", rad(180) }, { "Лыжная база", 0 }, { "Подъёмник", rad(90) },
	})

	-- фонари
	for _, x in ipairs({ 1820, 1850, 1880, 1910, 1940, 2060, 2090, 2120, 2150, 2180 }) do
		Decor.Lamp(root, V(x, 0, -124.5), math.pi)
	end
	for _, z in ipairs({ -90, -60, -30, 0, 30 }) do
		Decor.Lamp(root, V(1993, 0, z), rad(-90))
		Decor.Lamp(root, V(2007, 0, z), rad(90))
	end

	-- дома вдоль дороги и у озера
	local houses = model("Houses", root)
	local function house(pos, size, wall, roof, facing)
		Decor.House(houses, pos, size, wall, roof, facing, rng)
	end
	local wood1, wood2 = Color3.fromRGB(150, 98, 62), Color3.fromRGB(118, 78, 52)
	house(V(1860, 0, -146), V(24, 13, 14), wood1, Color3.fromRGB(70, 56, 52), math.pi)
	house(V(1915, 0, -147), V(20, 12, 14), Color3.fromRGB(196, 186, 160), Color3.fromRGB(92, 60, 50), math.pi)
	house(V(2075, 0, -147), V(22, 12, 14), wood2, Color3.fromRGB(60, 64, 72), math.pi)
	house(V(2135, 0, -146), V(26, 14, 15), Color3.fromRGB(176, 78, 66), Color3.fromRGB(62, 58, 62), math.pi)
	-- лыжная база (большое шале) и кафе у катка
	house(V(2100, 0, 28), V(38, 17, 18), wood1, Color3.fromRGB(56, 60, 72), 0)
	house(V(1905, 0, 26), V(28, 13, 14), wood2, Color3.fromRGB(88, 58, 52), 0)

	-- озеро вокруг катка
	frozenLake(root, H, V(1905, 0, -40), 62, 50, rng)
	-- прокат коньков у входа на каток
	local kiosk = H.stall(root, "SkateRental", CF(1968, 0, 6) * ANG(0, rad(90), 0), 7,
		Color3.fromRGB(60, 140, 210), Color3.fromRGB(240, 244, 250), "КОНЬКИ", Color3.fromRGB(40, 90, 170))
	kiosk:SetAttribute("Decor", true)

	-- лыжи у базы
	skiRack(root, H, CF(2084, 0, 14) * ANG(0, 0, 0), rng)
	skiRack(root, H, CF(2116, 0, 14) * ANG(0, 0, 0), rng)
	H.bench(root, CF(2100, 0, 12.5))

	-- подъёмник: внизу у площадки, наверх по склону на север
	local lift = buildLift(root, H, V(2000, 0, 168), V(2000, 0, 560))
	snowCannon(root, H, V(1962, 0, 168), rad(200))
	snowCannon(root, H, V(2038, 0, 168), rad(160))
	for _, x in ipairs({ 1976, 2024 }) do
		H.bench(root, CF(x, 0, 146) * ANG(0, math.pi, 0))
	end

	return root, arrive, lift
end

-- Где можно ставить декор в посёлке
function Mountain.Free(p, r, zoneBounds)
	local P = Mountain.PLAY
	if p.X < P.minX - 400 or p.X > P.maxX + 400 then
		return false
	end
	for _, rd in ipairs(Mountain.ROADS) do
		if math.abs(p.X - rd.c.X) < rd.s.X / 2 + 6 + r and math.abs(p.Z - rd.c.Z) < rd.s.Z / 2 + 6 + r then
			return false
		end
	end
	-- озеро, подъёмник, остановка
	local lake = (p.X - 1905) ^ 2 / 70 ^ 2 + (p.Z + 40) ^ 2 / 58 ^ 2
	if lake < 1 then
		return false
	end
	if math.abs(p.X - 2000) < 22 + r and p.Z > 130 and p.Z < 600 then
		return false
	end
	for _, cfg in ipairs(Config.Zones) do
		if cfg.Region == "Mountain" then
			local minC, maxC = zoneBounds(cfg)
			if p.X > minC.X - 7 - r and p.X < maxC.X + 7 + r and p.Z > minC.Z - 7 - r and p.Z < maxC.Z + 7 + r then
				return false
			end
		end
	end
	return true
end

return Mountain
