-- Модели снегоуборочной техники (мини-трактор и большая машина).
--
--   Vehicles.Build(id) → Model или nil
--
-- Начало координат модели — точка на земле прямо под водителем, вперёд — -Z.
-- Root — невидимая деталь в этой точке, остальные детали приварены к ней.
-- Колёса (Wheel) приварены обычным Weld: клиент крутит Weld.C0.
-- Driver — высота HumanoidRootPart водителя над землёй (сидит на сиденье).
-- LoadSnow1..3 — слои снега в отвале/кузове, сервер показывает их по загрузке.

local Vehicles = {}

local V = Vector3.new
local CF = CFrame.new
local ANG = CFrame.Angles
local rad = math.rad

local C = {
	dark = Color3.fromRGB(42, 43, 48),
	tire = Color3.fromRGB(30, 30, 32),
	steel = Color3.fromRGB(150, 155, 162),
	chrome = Color3.fromRGB(196, 200, 206),
	snow = Color3.fromRGB(244, 247, 252),
	glass = Color3.fromRGB(150, 180, 200),
	amber = Color3.fromRGB(255, 160, 30),
	lamp = Color3.fromRGB(255, 244, 214),
	red = Color3.fromRGB(200, 30, 30),
	seat = Color3.fromRGB(58, 52, 50),
}

local STYLE = {
	Tractor = { body = Color3.fromRGB(226, 118, 34), blade = Color3.fromRGB(238, 186, 44) },
	Snowplow = { body = Color3.fromRGB(232, 106, 24), blade = Color3.fromRGB(240, 178, 30) },
}

---------------------------------------------------------------------------
local function part(model, root, name, size, cf, color, material, shape)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.CFrame = cf
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Anchored = false
	p.CanCollide = false
	p.CanTouch = false
	p.CanQuery = false
	p.Massless = true
	p.CastShadow = size.Magnitude > 1.2
	if root then
		local w = Instance.new("WeldConstraint")
		w.Part0 = root
		w.Part1 = p
		w.Parent = p
	end
	p.Parent = model
	return p
end

-- Цилиндр вдоль оси: axis = "X" (по умолчанию у Roblox), "Y" или "Z"
local function cyl(model, root, name, len, radius, cf, color, axis, material)
	local turn = CFrame.identity
	if axis == "Y" then
		turn = ANG(0, 0, rad(90))
	elseif axis == "Z" then
		turn = ANG(0, rad(90), 0)
	end
	return part(model, root, name, V(len, radius * 2, radius * 2), cf * turn, color, material, Enum.PartType.Cylinder)
end

-- Деталь-«капля» (эллипсоид): Part + SpecialMesh Sphere
local function blob(model, root, name, size, cf, color, material)
	local p = part(model, root, name, size, cf, color, material)
	local m = Instance.new("SpecialMesh")
	m.MeshType = Enum.MeshType.Sphere
	m.Parent = p
	return p
end

-- Брусок между двумя точками
local function bar(model, root, name, a, b, thick, color, material)
	local d = (b - a).Magnitude
	return part(model, root, name, V(thick, thick, d), CFrame.lookAt((a + b) / 2, b), color, material)
end

-- Колесо: шина с протектором, диск, болты. Возвращает шину (Wheel).
local function wheel(model, root, pos, radius, width, rimColor, side)
	local tire = cyl(model, nil, "Wheel", width, radius, CF(pos), C.tire)
	tire:SetAttribute("Radius", radius)
	local w = Instance.new("Weld")
	w.Name = "Spin"
	w.Part0 = root
	w.Part1 = tire
	w.C0 = root.CFrame:ToObjectSpace(tire.CFrame)
	w.Parent = tire
	local function onTire(name, size, cf, color, material, shape)
		local p = part(model, nil, name, size, tire.CFrame * cf, color, material, shape)
		local wc = Instance.new("WeldConstraint")
		wc.Part0 = tire
		wc.Part1 = p
		wc.Parent = p
		return p
	end
	-- протектор: «ёлочка» из брусков по кругу
	local n = math.max(12, math.floor(radius * 11))
	for i = 1, n do
		local a = (i / n) * math.pi * 2
		local off = CF(0, math.cos(a) * (radius - 0.02), math.sin(a) * (radius - 0.02)) * ANG(a, 0, 0)
		for _, s in ipairs({ -1, 1 }) do
			onTire("Tread", V(width * 0.4, 0.1, 0.22), off * CF(s * width * 0.24, 0, 0) * ANG(0, s * rad(25), 0),
				Color3.fromRGB(24, 24, 26))
		end
	end
	-- диск и колпак (наружу смотрит сторона side)
	onTire("Rim", V(width + 0.04, radius * 1.2, radius * 1.2), CFrame.identity, rimColor, Enum.Material.SmoothPlastic,
		Enum.PartType.Cylinder)
	onTire("Hub", V(width + 0.14, radius * 0.5, radius * 0.5), CFrame.identity, C.dark, Enum.Material.Metal,
		Enum.PartType.Cylinder)
	for i = 1, 5 do
		local a = i / 5 * math.pi * 2
		onTire("Bolt", V(0.12, 0.12, 0.12), CF(side * (width / 2 + 0.08), math.cos(a) * radius * 0.36,
			math.sin(a) * radius * 0.36), C.chrome, Enum.Material.Metal)
	end
	return tire
end

-- Крыло над колесом: дуга из сегментов
local function fender(model, root, center, radius, width, from, to, segs, color)
	for i = 0, segs - 1 do
		local a = rad(from + (to - from) * (i + 0.5) / segs)
		local len = 2 * math.pi * radius * math.abs(to - from) / 360 / segs + 0.08
		part(model, root, "Fender", V(width, 0.14, len),
			CF(center) * ANG(a, 0, 0) * CF(0, radius, 0), color)
	end
end

local function headlight(model, root, pos, withLight)
	cyl(model, root, "LampRim", 0.18, 0.3, CF(pos + V(0, 0, 0.05)), C.chrome, "Z", Enum.Material.Metal)
	local l = cyl(model, root, "Headlight", 0.12, 0.24, CF(pos), C.lamp, "Z", Enum.Material.Neon)
	if withLight then
		local s = Instance.new("SpotLight")
		s.Face = Enum.NormalId.Front
		s.Brightness = 1.6
		s.Range = 28
		s.Angle = 70
		s.Color = C.lamp
		s.Shadows = false
		-- цилиндр повернут: «перед» детали смотрит вбок, ищем грань вдоль -Z модели
		local look = l.CFrame:VectorToObjectSpace(V(0, 0, -1))
		for _, face in ipairs(Enum.NormalId:GetEnumItems()) do
			if Vector3.FromNormalId(face):Dot(look) > 0.9 then
				s.Face = face
			end
		end
		s.Parent = l
	end
	return l
end

-- Проблесковый маячок
local function beacon(model, root, pos, size)
	part(model, root, "BeaconBase", V(size * 0.9, 0.18, size * 0.9), CF(pos), C.dark)
	local b = blob(model, root, "Beacon", V(size, size * 1.1, size), CF(pos + V(0, size * 0.5, 0)), C.amber,
		Enum.Material.Neon)
	b.Transparency = 0.1
	local l = Instance.new("PointLight")
	l.Color = C.amber
	l.Range = 10
	l.Brightness = 0
	l.Shadows = false
	l.Parent = b
	return b
end

local function exhaust(model, root, base, height)
	cyl(model, root, "ExhaustPipe", height, 0.15, CF(base + V(0, height / 2, 0)), C.chrome, "Y", Enum.Material.Metal)
	cyl(model, root, "ExhaustCap", 0.22, 0.2, CF(base + V(0, height, 0)), C.dark, "Y", Enum.Material.Metal)
	local tip = part(model, root, "ExhaustTip", V(0.2, 0.2, 0.2), CF(base + V(0, height + 0.15, 0)), C.dark)
	tip.Transparency = 1
	local a = Instance.new("Attachment")
	a.Name = "Exhaust"
	a.Parent = tip
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(90, 90, 96), Color3.fromRGB(170, 170, 176))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1.6) })
	e.Lifetime = NumberRange.new(0.8, 1.4)
	e.Speed = NumberRange.new(2, 3.5)
	e.SpreadAngle = Vector2.new(12, 12)
	e.EmissionDirection = Enum.NormalId.Top
	e.Acceleration = V(0, 1.5, 0)
	e.Rate = 5
	e.LightInfluence = 1
	e.Parent = a
end

-- Отвал: лицевая плита, рёбра, нож, свёрнутая кромка, кронштейны.
local function plowBlade(model, root, center, width, height, yaw, color, mount)
	local base = CF(center) * ANG(0, rad(yaw), 0)
	local face = base * ANG(rad(-12), 0, 0)
	part(model, root, "Blade", V(width, height, 0.24), face, color)
	-- кривизна: вторая полоса сверху, наклонена вперёд
	part(model, root, "BladeTop", V(width, height * 0.32, 0.22),
		face * CF(0, height * 0.55, -0.12) * ANG(rad(-28), 0, 0), color)
	cyl(model, root, "BladeRoll", width, 0.13, face * CF(0, height * 0.68, -0.22), color)
	part(model, root, "CuttingEdge", V(width + 0.02, 0.3, 0.32), face * CF(0, -height / 2 + 0.1, -0.04), C.steel,
		Enum.Material.Metal)
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "BladeSide", V(0.14, height * 1.05, 0.7), face * CF(s * width / 2, 0, -0.2), color)
	end
	local ribs = math.max(3, math.floor(width / 1.8))
	for i = 1, ribs do
		local x = -width / 2 + width * (i - 0.5) / ribs
		part(model, root, "BladeRib", V(0.16, height * 0.9, 0.36), face * CF(x, 0, 0.28), C.dark)
	end
	-- вешки по краям отвала (чтобы водитель видел края)
	for _, s in ipairs({ -1, 1 }) do
		local p = (face * CF(s * (width / 2 - 0.15), height / 2, 0.3)).Position
		cyl(model, root, "MarkerPole", 2.4, 0.05, CF(p + V(0, 1.2, 0)), C.dark, "Y")
		cyl(model, root, "MarkerTip", 0.5, 0.08, CF(p + V(0, 2.3, 0)), C.amber, "Y")
	end
	-- кронштейны и гидроцилиндры от рамы к отвалу
	for _, s in ipairs({ -1, 1 }) do
		local a = mount + V(s * 0.8, 0, 0)
		local b = (face * CF(s * 0.9, -height * 0.15, 0.3)).Position
		bar(model, root, "PushArm", a, b, 0.32, C.dark, Enum.Material.Metal)
		local c1 = a + V(0, 0.55, 0)
		local c2 = (face * CF(s * 0.9, height * 0.2, 0.3)).Position
		bar(model, root, "Hydraulic", c1, c1:Lerp(c2, 0.55), 0.24, C.dark, Enum.Material.Metal)
		bar(model, root, "HydraulicRod", c1:Lerp(c2, 0.5), c2, 0.12, C.chrome, Enum.Material.Metal)
	end
	return face
end

local function newModel(id, driver)
	local model = Instance.new("Model")
	model.Name = "Vehicle"
	model:SetAttribute("VehicleId", id)
	model:SetAttribute("Driver", driver)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = V(1, 1, 1)
	root.Transparency = 1
	root.CanCollide = false
	root.CanTouch = false
	root.CanQuery = false
	root.Massless = true
	root.Anchored = false
	root.CFrame = CFrame.identity
	root.Parent = model
	model.PrimaryPart = root
	return model, root
end

---------------------------------------------------------------------------
-- Мини-трактор: открытое сиденье, дуга с маячком, отвал спереди.
---------------------------------------------------------------------------
local function buildTractor()
	local st = STYLE.Tractor
	local model, root = newModel("Tractor", 3.9)
	local seatTop = 2.7

	-- рама и мосты
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "Frame", V(0.45, 0.55, 7.4), CF(s * 0.85, 1.35, -0.7), C.dark, Enum.Material.Metal)
	end
	cyl(model, root, "RearAxle", 3.4, 0.34, CF(0, 1.6, 1.6), C.dark, "X", Enum.Material.Metal)
	cyl(model, root, "FrontAxle", 2.6, 0.22, CF(0, 0.95, -3.0), C.dark, "X", Enum.Material.Metal)
	part(model, root, "Diff", V(1.2, 1.0, 1.0), CF(0, 1.6, 1.6), C.dark, Enum.Material.Metal)

	-- колёса
	for _, s in ipairs({ -1, 1 }) do
		wheel(model, root, V(s * 2.2, 1.6, 1.6), 1.6, 1.1, st.blade, s)
		wheel(model, root, V(s * 1.55, 0.95, -3.0), 0.95, 0.75, st.blade, s)
		fender(model, root, V(s * 2.2, 1.6, 1.6), 1.85, 1.3, -80, 75, 7, st.body)
		fender(model, root, V(s * 1.55, 0.95, -3.0), 1.15, 0.9, -70, 60, 5, st.body)
		-- площадка под ноги над крылом
		part(model, root, "Step", V(0.9, 0.12, 1.4), CF(s * 1.55, 1.55, -0.6), C.dark, Enum.Material.DiamondPlate)
	end

	-- капот
	part(model, root, "Hood", V(2.1, 1.45, 3.1), CF(0, 2.4, -2.75), st.body)
	part(model, root, "HoodTop", V(1.9, 0.24, 3.0), CF(0, 3.2, -2.75), st.body)
	part(model, root, "HoodTopEdge", V(2.12, 0.08, 3.12), CF(0, 3.08, -2.75), st.body:Lerp(Color3.new(0, 0, 0), 0.25))
	part(model, root, "Grille", V(1.8, 1.25, 0.12), CF(0, 2.35, -4.31), C.dark)
	for i = 1, 5 do
		part(model, root, "GrilleSlat", V(1.7, 0.08, 0.1), CF(0, 1.85 + i * 0.2, -4.38), C.chrome, Enum.Material.Metal)
	end
	for _, s in ipairs({ -1, 1 }) do
		headlight(model, root, V(s * 0.72, 3.0, -4.33), s == 1)
		for i = 1, 4 do
			part(model, root, "Vent", V(0.06, 0.08, 0.9), CF(s * 1.06, 2.2 + i * 0.16, -2.6), C.dark)
		end
	end
	part(model, root, "Badge", V(0.5, 0.16, 0.05), CF(0, 3.06, -4.36), C.chrome, Enum.Material.Metal)
	exhaust(model, root, V(0.65, 3.3, -3.6), 1.4)

	-- приборная панель и руль
	part(model, root, "Dash", V(1.5, 0.9, 0.5), CF(0, 2.75, -1.35), C.dark)
	part(model, root, "Gauge", V(0.5, 0.3, 0.05), CF(0, 3.05, -1.09) * ANG(rad(-20), 0, 0), C.lamp, Enum.Material.Neon)
	local col = CF(0, 3.05, -1.15) * ANG(rad(55), 0, 0)
	cyl(model, root, "Column", 0.9, 0.08, col * CF(0, 0.3, 0), C.dark, "Y", Enum.Material.Metal)
	local wheelCf = col * CF(0, 0.75, 0)
	cyl(model, root, "SteeringWheel", 0.1, 0.5, wheelCf, C.dark, "Y")
	cyl(model, root, "SteeringHub", 0.16, 0.14, wheelCf, st.body, "Y")

	-- сиденье на стойке
	part(model, root, "SeatPost", V(0.5, 0.9, 0.5), CF(0, 1.95, 0.4), C.dark, Enum.Material.Metal)
	part(model, root, "Seat", V(1.5, 0.32, 1.35), CF(0, seatTop - 0.16, 0.35), C.seat, Enum.Material.Fabric)
	part(model, root, "SeatBack", V(1.5, 1.3, 0.28), CF(0, seatTop + 0.62, 1.12) * ANG(rad(-10), 0, 0), C.seat,
		Enum.Material.Fabric)
	-- пол под ногами
	part(model, root, "Floor", V(1.8, 0.16, 1.5), CF(0, 1.5, -0.8), C.dark, Enum.Material.DiamondPlate)

	-- дуга безопасности с маячком
	for _, s in ipairs({ -1, 1 }) do
		cyl(model, root, "Rops", 3.7, 0.11, CF(s * 1.2, 3.75, 1.55), C.dark, "Y", Enum.Material.Metal)
	end
	cyl(model, root, "RopsTop", 2.4, 0.11, CF(0, 5.6, 1.55), C.dark, "X", Enum.Material.Metal)
	beacon(model, root, V(0, 5.72, 1.55), 0.42)

	-- сзади: противовес и ящик
	part(model, root, "Weight", V(2.0, 0.9, 0.5), CF(0, 1.5, 3.25), C.dark, Enum.Material.Metal)
	part(model, root, "Toolbox", V(1.4, 0.6, 0.7), CF(0, 2.3, 2.65), st.body)
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "TailLight", V(0.24, 0.16, 0.06), CF(s * 0.8, 2.4, 3.01), C.red, Enum.Material.Neon)
	end

	-- отвал и снег перед ним
	local face = plowBlade(model, root, V(0, 1.0, -5.6), 6.4, 1.6, 0, st.blade, V(0, 1.2, -4.2))
	local snows = {
		{ V(5.6, 0.7, 1.0), face * CF(0, -0.45, -0.75) },
		{ V(4.6, 1.15, 1.4), face * CF(0.3, -0.25, -0.95) },
		{ V(3.6, 1.6, 1.7), face * CF(-0.2, -0.05, -1.1) },
	}
	for i, s in ipairs(snows) do
		local p = blob(model, root, "LoadSnow" .. i, s[1], s[2], C.snow, Enum.Material.Snow)
		p.Transparency = 1
		p.CastShadow = false
	end
	return model
end

---------------------------------------------------------------------------
-- Большая снегоуборочная машина: кабина с водителем слева, кузов-бункер,
-- косой отвал.
---------------------------------------------------------------------------
local function buildSnowplow()
	local st = STYLE.Snowplow
	local model, root = newModel("Snowplow", 5.9)
	local seatTop = 4.7
	local cx = 1.3 -- водитель сидит слева: центр машины правее него
	local function P(x, y, z)
		return V(cx + x, y, z)
	end

	-- рама
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "Frame", V(0.5, 0.8, 17.2), CF(P(s * 1.3, 1.95, 2.4)), C.dark, Enum.Material.Metal)
	end
	for _, z in ipairs({ -3.2, 6.2, 8.9 }) do
		cyl(model, root, "Axle", 4.6, 0.3, CF(P(0, 1.75, z)), C.dark, "X", Enum.Material.Metal)
	end
	-- колёса (сзади спарка)
	for _, s in ipairs({ -1, 1 }) do
		wheel(model, root, P(s * 2.6, 1.75, -3.2), 1.75, 1.2, C.steel, s)
		for _, z in ipairs({ 6.2, 8.9 }) do
			wheel(model, root, P(s * 2.55, 1.75, z), 1.75, 1.6, C.steel, s)
		end
		fender(model, root, P(s * 2.6, 1.75, -3.2), 2.05, 1.4, -75, 15, 5, st.body)
		part(model, root, "RearFender", V(1.8, 0.16, 4.8), CF(P(s * 2.55, 3.8, 7.55)), C.dark, Enum.Material.Metal)
		part(model, root, "Mudflap", V(1.6, 1.3, 0.08), CF(P(s * 2.55, 1.3, 10.2)), C.tire)
	end

	-- кабина (полая, чтобы видеть водителя)
	local cabZ0, cabZ1 = -6.4, -1.6
	local cabMid = (cabZ0 + cabZ1) / 2
	local cabLen = cabZ1 - cabZ0
	part(model, root, "CabFloor", V(6.2, 0.3, cabLen), CF(P(0, 2.8, cabMid)), C.dark)
	part(model, root, "CabFront", V(6.2, 1.9, 0.3), CF(P(0, 3.85, cabZ0 + 0.15)), st.body)
	part(model, root, "CabRoof", V(6.4, 0.35, cabLen + 0.3), CF(P(0, 7.7, cabMid)), st.body)
	part(model, root, "CabBack", V(6.2, 4.9, 0.3), CF(P(0, 5.25, cabZ1 - 0.15)), st.body)
	local ws = part(model, root, "Windshield", V(5.7, 2.75, 0.1), CF(P(0, 6.15, cabZ0 + 0.2)) * ANG(rad(-6), 0, 0),
		C.glass, Enum.Material.Glass)
	ws.Transparency = 0.6
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "PillarA", V(0.26, 2.9, 0.32), CF(P(s * 2.97, 6.15, cabZ0 + 0.2)), st.body)
		part(model, root, "Door", V(0.3, 2.0, cabLen - 0.3), CF(P(s * 2.95, 3.9, cabMid + 0.15)), st.body)
		local win = part(model, root, "SideWindow", V(0.1, 2.5, 3.0), CF(P(s * 2.95, 6.15, cabMid - 0.55)), C.glass,
			Enum.Material.Glass)
		win.Transparency = 0.6
		part(model, root, "PillarB", V(0.3, 2.9, 1.3), CF(P(s * 2.95, 6.15, cabZ1 - 0.65)), st.body)
		part(model, root, "WindowSill", V(0.34, 0.14, cabLen), CF(P(s * 2.97, 4.9, cabMid)), C.dark)
		part(model, root, "DoorHandle", V(0.1, 0.12, 0.5), CF(P(s * 3.12, 4.5, cabZ1 - 1.0)), C.chrome, Enum.Material.Metal)
		-- ступеньки
		part(model, root, "CabStep", V(0.9, 0.12, 1.2), CF(P(s * 2.85, 1.2, cabZ1 - 1.2)), C.dark, Enum.Material.DiamondPlate)
		part(model, root, "CabStep", V(0.9, 0.12, 1.2), CF(P(s * 2.85, 2.15, cabZ1 - 1.2)), C.dark, Enum.Material.DiamondPlate)
		-- зеркала
		local arm0 = P(s * 3.1, 6.6, cabZ0 + 0.5)
		local arm1 = P(s * 3.9, 6.4, cabZ0 + 0.3)
		bar(model, root, "MirrorArm", arm0, arm1, 0.08, C.dark, Enum.Material.Metal)
		part(model, root, "Mirror", V(0.14, 1.0, 0.55), CF(arm1 + V(s * 0.05, -0.4, 0)), C.dark)
		part(model, root, "MirrorGlass", V(0.04, 0.85, 0.45), CF(arm1 + V(s * 0.0, -0.4, 0.29)) * ANG(0, 0, 0),
			C.glass, Enum.Material.Glass)
	end
	-- салон: сиденья, панель, руль
	part(model, root, "Seat", V(1.5, 0.35, 1.4), CF(0, seatTop - 0.18, -2.75), C.seat, Enum.Material.Fabric)
	part(model, root, "SeatBack", V(1.5, 1.6, 0.3), CF(0, seatTop + 0.75, -2.05) * ANG(rad(-10), 0, 0), C.seat,
		Enum.Material.Fabric)
	part(model, root, "SeatBase", V(1.2, 1.55, 1.2), CF(0, 3.7, -2.75), C.dark)
	part(model, root, "SeatPassenger", V(1.5, 0.35, 1.4), CF(P(1.6, 4.5, -2.75)), C.seat, Enum.Material.Fabric)
	part(model, root, "SeatPassengerBack", V(1.5, 1.6, 0.3), CF(P(1.6, 5.3, -2.05)), C.seat, Enum.Material.Fabric)
	part(model, root, "SeatPassengerBase", V(1.2, 1.4, 1.2), CF(P(1.6, 3.6, -2.75)), C.dark)
	part(model, root, "Dash", V(6.0, 0.8, 0.9), CF(P(0, 5.0, cabZ0 + 0.75)), C.dark)
	part(model, root, "Gauge", V(0.8, 0.3, 0.05), CF(0, 5.35, cabZ0 + 1.22) * ANG(rad(-25), 0, 0), C.lamp,
		Enum.Material.Neon)
	local col = CF(0, 5.2, cabZ0 + 1.3) * ANG(rad(50), 0, 0)
	cyl(model, root, "Column", 1.0, 0.09, col * CF(0, 0.35, 0), C.dark, "Y", Enum.Material.Metal)
	local wheelCf = col * CF(0, 0.85, 0)
	cyl(model, root, "SteeringWheel", 0.1, 0.62, wheelCf, C.dark, "Y")
	cyl(model, root, "SteeringHub", 0.16, 0.16, wheelCf, st.body, "Y")

	-- перед: решётка, фары, бампер
	part(model, root, "Grille", V(3.6, 1.2, 0.12), CF(P(0, 3.75, cabZ0 - 0.02)), C.dark)
	for i = 1, 4 do
		part(model, root, "GrilleSlat", V(3.5, 0.1, 0.1), CF(P(0, 3.2 + i * 0.22, cabZ0 - 0.08)), C.chrome,
			Enum.Material.Metal)
	end
	part(model, root, "Bumper", V(6.6, 0.65, 0.6), CF(P(0, 2.35, cabZ0 - 0.2)), C.steel, Enum.Material.Metal)
	for _, s in ipairs({ -1, 1 }) do
		headlight(model, root, P(s * 2.45, 3.75, cabZ0 - 0.08), true)
		part(model, root, "Indicator", V(0.4, 0.22, 0.06), CF(P(s * 2.45, 3.2, cabZ0 - 0.05)), C.amber, Enum.Material.Neon)
	end
	-- маячки на крыше
	part(model, root, "BeaconBar", V(4.2, 0.28, 0.7), CF(P(0, 8.0, cabZ0 + 0.9)), C.dark)
	beacon(model, root, P(-1.7, 8.14, cabZ0 + 0.9), 0.5)
	beacon(model, root, P(1.7, 8.14, cabZ0 + 0.9), 0.5)
	part(model, root, "RoofSign", V(1.8, 0.45, 0.08), CF(P(0, 8.35, cabZ0 + 0.9)), C.lamp, Enum.Material.Neon)

	-- выхлоп за кабиной, бак
	exhaust(model, root, P(2.85, 4.0, cabZ1 + 0.35), 4.6)
	part(model, root, "HeatShield", V(0.42, 1.6, 0.42), CF(P(2.85, 6.2, cabZ1 + 0.35)), C.chrome, Enum.Material.DiamondPlate)
	cyl(model, root, "FuelTank", 2.4, 0.55, CF(P(-2.2, 2.3, 0.6)), C.chrome, "Z", Enum.Material.Metal)
	part(model, root, "Battery", V(1.0, 0.9, 1.4), CF(P(2.2, 2.3, 0.6)), C.dark)

	-- кузов-бункер
	local bz0, bz1 = -0.9, 10.5
	local bMid, bLen = (bz0 + bz1) / 2, bz1 - bz0
	part(model, root, "BodyFloor", V(6.0, 0.3, bLen), CF(P(0, 3.05, bMid)), C.dark, Enum.Material.Metal)
	part(model, root, "BodyFront", V(6.0, 3.6, 0.3), CF(P(0, 4.95, bz0)), st.body)
	part(model, root, "Tailgate", V(6.0, 2.6, 0.3), CF(P(0, 4.45, bz1)), st.body)
	for _, s in ipairs({ -1, 1 }) do
		part(model, root, "BodySide", V(0.3, 2.6, bLen), CF(P(s * 3.0, 4.45, bMid)), st.body)
		part(model, root, "BodyRail", V(0.42, 0.18, bLen + 0.1), CF(P(s * 3.0, 5.8, bMid)), C.dark)
		for i = 0, 5 do
			part(model, root, "BodyRib", V(0.2, 2.6, 0.3), CF(P(s * 3.18, 4.45, bz0 + 0.8 + i * (bLen - 1.6) / 5)), C.dark)
		end
		part(model, root, "TailLight", V(0.5, 0.3, 0.08), CF(P(s * 2.4, 2.4, bz1 + 0.2)), C.red, Enum.Material.Neon)
	end
	-- снег в кузове (слоями)
	local snows = {
		{ V(5.5, 0.7, bLen - 0.6), CF(P(0, 3.5, bMid)), false },
		{ V(5.5, 1.0, bLen - 0.6), CF(P(0, 4.3, bMid)), false },
		{ V(5.6, 2.6, bLen - 1.0), CF(P(0, 5.0, bMid)), true },
	}
	for i, s in ipairs(snows) do
		local p
		if s[3] then
			p = blob(model, root, "LoadSnow" .. i, s[1], s[2], C.snow, Enum.Material.Snow)
		else
			p = part(model, root, "LoadSnow" .. i, s[1], s[2], C.snow, Enum.Material.Snow)
		end
		p.Transparency = 1
		p.CastShadow = false
	end
	-- пескоразбрасыватель сзади
	cyl(model, root, "Spreader", 0.2, 0.8, CF(P(0, 1.5, bz1 + 0.6)), C.dark, "Y", Enum.Material.Metal)
	part(model, root, "SpreaderChute", V(0.8, 1.0, 0.8), CF(P(0, 2.2, bz1 + 0.6)), C.dark)

	-- большой косой отвал
	plowBlade(model, root, P(0, 1.35, -9.6), 9.4, 2.4, 12, st.blade, P(0, 2.1, -6.9))
	return model
end

local BUILDERS = {
	Tractor = buildTractor,
	Snowplow = buildSnowplow,
}

function Vehicles.Build(id)
	local b = BUILDERS[id]
	return b and b() or nil
end

-- Сколько слоёв снега показать при загрузке frac (0..1)
function Vehicles.ShowLoad(model, frac)
	for i = 1, 3 do
		local p = model:FindFirstChild("LoadSnow" .. i)
		if p then
			p.Transparency = frac >= (i - 0.75) / 3 and 0 or 1
		end
	end
end

return Vehicles
