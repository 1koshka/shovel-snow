-- Декор карты: рельеф, дома с деталями, фонари, заборы, лес, камни, сугробы.
-- Всё, что не влияет на игру. Ёлки, камни и сугробы — своя 3D-модель (Props),
-- если она не загрузилась, ставятся простые детали.

local Props = require(script.Parent.Props)

local Decor = {}

local V = Vector3.new
local SNOW = Color3.fromRGB(244, 248, 255)
local TRIM = Color3.fromRGB(236, 232, 222)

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

local function snowPart(props)
	props.Color = SNOW
	props.Material = Enum.Material.Snow
	if props.CanCollide == nil then
		props.CanCollide = false
	end
	return part(props)
end

---------------------------------------------------------------------------
-- Рельеф
---------------------------------------------------------------------------
local terrain = workspace.Terrain

local PLAYS = {} -- прямоугольники игры (город, горный посёлок), задаются в Decor.Terrain
local mounds = {} -- пологие бугры внутри карты: { x, z, cy, r }

local function smooth(e0, e1, x)
	local t = math.clamp((x - e0) / (e1 - e0), 0, 1)
	return t * t * (3 - 2 * t)
end

local function fbm(x, z, seed)
	local v, amp, f = 0, 1, 1
	for _ = 1, 4 do
		v += math.noise(x * f, z * f, seed) * amp
		amp *= 0.5
		f *= 2.1
	end
	return v -- примерно от -1 до 1
end

-- Высота холмов за краем игровой зоны (внутри зоны 0). Считаем от
-- ближайшей области; у горного посёлка горы выше (play.mountains).
local function edgeHeight(x, z)
	local d, play = math.huge, nil
	for _, p in ipairs(PLAYS) do
		local dx = math.max(p.minX - x, 0, x - p.maxX)
		local dz = math.max(p.minZ - z, 0, z - p.maxZ)
		local dd = math.sqrt(dx * dx + dz * dz)
		if dd < d then
			d, play = dd, p
		end
	end
	if not play or d <= 0 then
		return 0
	end
	local k = play.mountains or 1
	local n = fbm(x / 110, z / 110, 3.7) * 0.5 + 0.5
	local near = smooth(4, 70, d) * (10 + 30 * n) * math.sqrt(k)
	local far = smooth(110, 380, d) * (40 + 90 * (fbm(x / 260, z / 260, 9.1) * 0.5 + 0.5)) * k
	-- отдельные пики у гор
	if k > 1 then
		far += smooth(60, 300, d) * math.max(0, fbm(x / 90, z / 90, 5.3)) * 70 * (k - 1)
	end
	return near + far
end

-- Забыть области (перед новой сборкой мира)
function Decor.ResetTerrain()
	table.clear(PLAYS)
	table.clear(mounds)
end

-- Высота земли в точке (считается по формуле, без лучей)
function Decor.GroundY(x, z)
	local y = edgeHeight(x, z)
	for _, m in ipairs(mounds) do
		local dd = (x - m.x) ^ 2 + (z - m.z) ^ 2
		if dd < m.r * m.r then
			y = math.max(y, m.cy + math.sqrt(m.r * m.r - dd))
		end
	end
	return y
end

-- Поверхность рельефа рисуется на 2 стада выше верха заливки, поэтому
-- заливка ровной земли идёт до y = -2, а занятость вокселя (центр c) = (H - c) / 4.
local R = 4
local function writeHills(play, bounds)
	local x0, x1 = bounds.x0, bounds.x1
	local z0, z1 = bounds.z0, bounds.z1
	local CH = 64
	local PLAY = play
	for cx = x0, x1 - 1, CH do
		for cz = z0, z1 - 1, CH do
			local inside = cx >= PLAY.minX and cx + CH <= PLAY.maxX and cz >= PLAY.minZ and cz + CH <= PLAY.maxZ
			if not inside then
				local n = CH / R
				local hs, maxH = {}, 0
				for ix = 1, n do
					hs[ix] = {}
					for iz = 1, n do
						local h = edgeHeight(cx + (ix - 0.5) * R, cz + (iz - 0.5) * R)
						hs[ix][iz] = h
						maxH = math.max(maxH, h)
					end
				end
				if maxH > 0.5 then
					local ny = math.ceil((maxH + 4) / R) + 1
					local mats, occ = {}, {}
					for ix = 1, n do
						mats[ix], occ[ix] = {}, {}
						for iy = 1, ny do
							local c = -4 + (iy - 0.5) * R
							local mr, orow = {}, {}
							for iz = 1, n do
								local o = math.clamp((hs[ix][iz] - c) / R, 0, 1)
								if c < 0 then
									o = math.max(o, math.clamp((0 - c) / R, 0, 1))
								end
								orow[iz] = o
								mr[iz] = o > 0 and Enum.Material.Snow or Enum.Material.Air
							end
							mats[ix][iy], occ[ix][iy] = mr, orow
						end
					end
					local region = Region3.new(Vector3.new(cx, -4, cz), Vector3.new(cx + CH, -4 + ny * R, cz + CH))
					terrain:WriteVoxels(region, R, mats, occ)
				end
			end
		end
	end
end

-- Ровная снежная земля до горизонта, холмы и горы за краем карты, пологие бугры внутри.
-- play = { minX, maxX, minZ, maxZ, mountains? } — где игра; free(pos, r) — можно ли тут бугор.
-- opts.fill = { center, size } — заливка ровной земли; opts.bounds = { x0, x1, z0, z1 } —
-- где писать холмы (кратно 64); opts.mounds — сколько бугров.
function Decor.Terrain(play, free, rng, opts)
	opts = opts or {}
	table.insert(PLAYS, play)
	if #PLAYS == 1 then
		table.clear(mounds)
	end
	terrain:SetMaterialColor(Enum.Material.Snow, Color3.fromRGB(238, 243, 252))
	local fill = opts.fill or { V(0, -8, 64), V(1408, 12, 1408) }
	terrain:FillBlock(CFrame.new(fill[1]), fill[2], Enum.Material.Snow) -- поверхность на y = 0
	writeHills(play, opts.bounds or { x0 = -704, x1 = 704, z0 = -640, z1 = 768 })
	Decor.AddMounds(play, free, rng, opts.mounds or 34)
end

-- Пологие бугры внутри области (там, где free(pos, r) разрешает)
function Decor.AddMounds(play, free, rng, want)
	local placed, tries = 0, 0
	while placed < want and tries < 1500 do
		tries += 1
		local r = rng:NextNumber(7, 15)
		local pos = V(rng:NextNumber(play.minX, play.maxX), 0, rng:NextNumber(play.minZ, play.maxZ))
		if free(pos, r + 2) then
			local h = rng:NextNumber(0.8, 2.2)
			local cy = h - r
			terrain:FillBall(V(pos.X, cy - 2, pos.Z), r, Enum.Material.Snow)
			table.insert(mounds, { x = pos.X, z = pos.Z, cy = cy, r = r })
			placed += 1
		end
	end
end

---------------------------------------------------------------------------
-- Ёлки, камни, кусты, сугробы
---------------------------------------------------------------------------
local PINES = { "PineA", "PineB", "PineC", "PineA" }

local function primitivePine(parent, pos, scale)
	local m = model("Pine", parent)
	part({
		Name = "Trunk",
		Shape = Enum.PartType.Cylinder,
		Size = V(4 * scale, 1.2 * scale, 1.2 * scale),
		CFrame = CFrame.new(pos + V(0, 2 * scale, 0)) * CFrame.Angles(0, 0, math.rad(90)),
		Color = Color3.fromRGB(90, 60, 40),
		Material = Enum.Material.Wood,
		Parent = m,
	})
	for i = 1, 4 do
		local w = (7 - i * 1.3) * scale
		local h = 2.2 * scale
		local y = (3 + (i - 1) * 2) * scale
		local rot = CFrame.Angles(0, math.rad(i % 2 == 0 and 45 or 0), 0)
		part({
			Name = "Needles",
			Size = V(w, h, w),
			CFrame = CFrame.new(pos + V(0, y + h / 2, 0)) * rot,
			Color = Color3.fromRGB(40, 85, 60),
			Material = Enum.Material.Grass,
			CanCollide = false,
			Parent = m,
		})
		snowPart({
			Name = "SnowCap",
			Size = V(w * 0.92, 0.45 * scale, w * 0.92),
			CFrame = CFrame.new(pos + V(0, y + h + 0.2 * scale, 0)) * rot,
			Parent = m,
		})
	end
	return m
end

-- Ёлка: случайный вид, поворот, наклон и оттенок хвои
function Decor.Pine(parent, pos, scale, rng, variant)
	scale = (scale or 1) * rng:NextNumber(0.88, 1.12)
	local name = variant or PINES[rng:NextInteger(1, #PINES)]
	local tilt = CFrame.Angles(math.rad(rng:NextNumber(-2.5, 2.5)), rng:NextNumber(0, math.pi * 2),
		math.rad(rng:NextNumber(-2.5, 2.5)))
	local base = Color3.fromRGB(46, 104, 72)
	local tint = base:Lerp(rng:NextNumber() < 0.5 and Color3.fromRGB(30, 74, 66) or Color3.fromRGB(70, 112, 60),
		rng:NextNumber(0, 0.6))
	local m = Props.Place(name, parent, CFrame.new(pos - V(0, 0.3, 0)) * tilt, scale, { Needles = tint })
	return m or primitivePine(parent, pos, scale * 0.9)
end

function Decor.Rock(parent, pos, scale, rng)
	local name = rng:NextNumber() < 0.5 and "RockA" or "RockB"
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	local s = V(rng:NextNumber(0.8, 1.3), rng:NextNumber(0.7, 1.2), rng:NextNumber(0.8, 1.3)) * (scale or 1)
	return Props.Place(name, parent, cf, s)
end

function Decor.Bush(parent, pos, scale, rng)
	local cf = CFrame.new(pos) * CFrame.Angles(0, rng:NextNumber(0, math.pi * 2), 0)
	return Props.Place("Bush", parent, cf, (scale or 1) * rng:NextNumber(0.8, 1.2))
end

-- Сугроб вдоль направления yaw; size — примерная длина
function Decor.Drift(parent, pos, yaw, length, rng)
	local name, base = "DriftA", 14
	if length < 11 then
		name, base = "DriftB", 9
	elseif length > 17 then
		name, base = "DriftC", 20
	end
	local k = length / base
	local s = V(k, rng:NextNumber(0.75, 1.15) * math.clamp(k, 0.7, 1.2), rng:NextNumber(0.8, 1.1) * math.clamp(k, 0.7, 1.3))
	return Props.Place(name, parent, CFrame.new(pos - V(0, 0.15, 0)) * CFrame.Angles(0, yaw, 0), s)
end

---------------------------------------------------------------------------
-- Дом
---------------------------------------------------------------------------
local LIGHT_COLORS = {
	Color3.fromRGB(255, 80, 70),
	Color3.fromRGB(255, 205, 80),
	Color3.fromRGB(90, 220, 120),
	Color3.fromRGB(90, 160, 255),
}

-- cf стены: локальная -Z смотрит наружу из стены
local function window(m, cf, ww, wh, shutterColor)
	local function at(x, y, z)
		return cf * CFrame.new(x, y, z)
	end
	part({ Name = "WindowFrame", Size = V(ww + 0.5, wh + 0.5, 0.25), CFrame = at(0, 0, -0.1), Color = TRIM,
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Window", Size = V(ww, wh, 0.1), CFrame = at(0, 0, -0.24), Color = Color3.fromRGB(255, 220, 156),
		Material = Enum.Material.SmoothPlastic, CastShadow = false, Parent = m })
	part({ Name = "Muntin", Size = V(0.18, wh, 0.12), CFrame = at(0, 0, -0.3), Color = TRIM,
		Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	part({ Name = "Muntin", Size = V(ww, 0.18, 0.12), CFrame = at(0, 0, -0.3), Color = TRIM,
		Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	part({ Name = "Sill", Size = V(ww + 0.9, 0.25, 0.6), CFrame = at(0, -wh / 2 - 0.32, -0.3), Color = TRIM,
		Material = Enum.Material.Wood, Parent = m })
	snowPart({ Name = "SillSnow", Size = V(ww + 0.6, 0.22, 0.5), CFrame = at(0, -wh / 2 - 0.1, -0.32), Parent = m })
	if shutterColor then
		for _, sx in ipairs({ -1, 1 }) do
			part({ Name = "Shutter", Size = V(ww * 0.42, wh + 0.4, 0.15), CFrame = at(sx * (ww / 2 + ww * 0.21 + 0.35), 0, -0.12),
				Color = shutterColor, Material = Enum.Material.WoodPlanks, Parent = m })
		end
	end
end

local function wreath(m, cf)
	for i = 0, 9 do
		local a = i / 10 * math.pi * 2
		part({ Name = "Wreath", Shape = Enum.PartType.Ball, Size = V(0.55, 0.55, 0.55),
			CFrame = cf * CFrame.new(math.cos(a) * 0.75, math.sin(a) * 0.75, 0),
			Color = i % 3 == 0 and Color3.fromRGB(36, 92, 52) or Color3.fromRGB(48, 112, 64),
			Material = Enum.Material.Grass, CanCollide = false, Parent = m })
	end
	part({ Name = "Bow", Shape = Enum.PartType.Ball, Size = V(0.5, 0.5, 0.5), CFrame = cf * CFrame.new(0, -0.8, -0.15),
		Color = Color3.fromRGB(210, 40, 40), Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
end

local function smoke(parent)
	local e = Instance.new("ParticleEmitter")
	e.Name = "Smoke"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(225, 228, 235))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1.2), NumberSequenceKeypoint.new(1, 5) })
	e.Lifetime = NumberRange.new(4, 6)
	e.Rate = 2.5
	e.Speed = NumberRange.new(2, 3)
	e.SpreadAngle = Vector2.new(8, 8)
	e.Acceleration = V(1.2, 0.3, 0.4)
	e.RotSpeed = NumberRange.new(-20, 20)
	e.Rotation = NumberRange.new(0, 360)
	e.EmissionDirection = Enum.NormalId.Top
	e.Parent = parent
end

-- Дом: фундамент, стены с наличниками, крыша со свесами и снегом, окна,
-- дверь с козырьком, труба с дымом. Дверь смотрит в локальную -Z (facing — поворот).
function Decor.House(parent, pos, size, wallColor, roofColor, facing, rng)
	local m = model("House", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, facing or 0, 0)
	local w, h, d = size.X, size.Y, size.Z
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local brick = rng:NextNumber() < 0.35
	local F = 1.2 -- высота фундамента

	part({ Name = "Foundation", Size = V(w + 0.8, F, d + 0.8), CFrame = at(0, F / 2, 0),
		Color = Color3.fromRGB(128, 126, 124), Material = Enum.Material.Cobblestone, Parent = m })
	part({ Name = "Walls", Size = V(w, h - F, d), CFrame = at(0, F + (h - F) / 2, 0), Color = wallColor,
		Material = brick and Enum.Material.Brick or Enum.Material.WoodPlanks, Parent = m })
	for _, sx in ipairs({ -1, 1 }) do
		for _, sz in ipairs({ -1, 1 }) do
			part({ Name = "Trim", Size = V(0.7, h - F, 0.7), CFrame = at(sx * w / 2, F + (h - F) / 2, sz * d / 2),
				Color = TRIM, Material = Enum.Material.Wood, Parent = m })
		end
	end
	part({ Name = "Trim", Size = V(w + 0.4, 0.5, d + 0.4), CFrame = at(0, h - 0.25, 0), Color = TRIM,
		Material = Enum.Material.Wood, Parent = m })

	-- Чердак (фронтоны) в цвет стен
	local roofH = math.min(h * 0.6, w * 0.42)
	for _, side in ipairs({ -1, 1 }) do
		part({ ClassName = "WedgePart", Name = "Gable", Size = V(d, roofH, w / 2),
			CFrame = at(side * w / 4, h + roofH / 2, 0) * CFrame.Angles(0, -side * math.pi / 2, 0),
			Color = wallColor, Material = brick and Enum.Material.Brick or Enum.Material.WoodPlanks, Parent = m })
	end

	-- Крыша: два ската со свесом, на каждом слой снега, на коньке снежный валик
	local o = 1.3
	local a = math.atan2(roofH, w / 2)
	local L = (w / 2 + o) / math.cos(a) + 0.3
	local t = 0.7
	local ridge = V(0, h + roofH, 0)
	local lights = rng:NextNumber() < 0.6
	for _, side in ipairs({ -1, 1 }) do
		local dir = V(side * math.cos(a), -math.sin(a), 0)
		local nrm = V(side * math.sin(a), math.cos(a), 0)
		local rot = CFrame.Angles(0, 0, -side * a)
		local c = ridge + dir * (L / 2 - 0.25) + nrm * (t / 2)
		part({ Name = "Roof", Size = V(L, t, d + 2 * o), CFrame = base * CFrame.new(c) * rot, Color = roofColor,
			Material = Enum.Material.Slate, Parent = m })
		local cs = ridge + dir * (L / 2 - 0.45) + nrm * (t + 0.3)
		snowPart({ Name = "RoofSnow", Size = V(L - 0.5, 0.6, d + 2 * o - 0.5), CFrame = base * CFrame.new(cs) * rot,
			Parent = m })
		-- сосульки под карнизом
		local eave = ridge + dir * (L - 0.3) + nrm * 0.1
		local count = math.floor((d + 2 * o) / 1.4)
		for i = 1, count do
			if rng:NextNumber() < 0.55 then
				local z = -d / 2 - o + (i - 0.5) * (d + 2 * o) / count
				local len = rng:NextNumber(0.6, 1.9)
				part({ ClassName = "WedgePart", Name = "Icicle", Size = V(0.28, len, 0.3),
					CFrame = base * CFrame.new(eave.X, eave.Y - len / 2 - 0.1, z) * CFrame.Angles(math.pi, 0, 0),
					Color = Color3.fromRGB(205, 232, 255), Material = Enum.Material.Ice, Transparency = 0.15,
					CanCollide = false, CastShadow = false, Parent = m })
			end
		end
		-- гирлянда по краю фронтона над дверью
		if lights then
			local n = math.floor(L / 1.5)
			for i = 1, n - 1 do
				local p = ridge + dir * (i * L / n) - nrm * 0.35
				part({ Name = "Garland", Shape = Enum.PartType.Ball, Size = V(0.45, 0.45, 0.45),
					CFrame = base * CFrame.new(p.X, p.Y, -d / 2 - o + 0.35),
					Color = LIGHT_COLORS[(i + (side > 0 and 2 or 0)) % #LIGHT_COLORS + 1],
					Material = Enum.Material.Neon, CanCollide = false, CastShadow = false, Parent = m })
			end
		end
	end
	snowPart({ Name = "RidgeSnow", Shape = Enum.PartType.Cylinder, Size = V(d + 2 * o - 0.4, 1.1, 1.1),
		CFrame = at(0, h + roofH + t * 0.9, 0) * CFrame.Angles(0, math.pi / 2, 0), Parent = m })

	-- Дверь (не всегда по центру), крыльцо, козырёк
	local doorX = w >= 20 and (rng:NextNumber() < 0.5 and -1 or 1) * rng:NextNumber(0, w / 5) or 0
	local fz = -d / 2
	local doorColor = ({ Color3.fromRGB(120, 62, 44), Color3.fromRGB(46, 84, 120), Color3.fromRGB(150, 40, 40),
		Color3.fromRGB(60, 90, 60) })[rng:NextInteger(1, 4)]
	part({ Name = "DoorFrame", Size = V(3.9, 6.9, 0.3), CFrame = at(doorX, F + 3.45, fz - 0.1), Color = TRIM,
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Door", Size = V(3, 6.3, 0.3), CFrame = at(doorX, F + 3.15, fz - 0.22), Color = doorColor,
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Knob", Shape = Enum.PartType.Ball, Size = V(0.35, 0.35, 0.35), CFrame = at(doorX + 1.05, F + 3, fz - 0.45),
		Color = Color3.fromRGB(220, 180, 80), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	part({ Name = "Step", Size = V(5, F, 1.8), CFrame = at(doorX, F / 2, fz - 1.3), Color = Color3.fromRGB(128, 126, 124),
		Material = Enum.Material.Cobblestone, Parent = m })
	local canopy = at(doorX, F + 7.5, fz - 1.1) * CFrame.Angles(math.rad(-14), 0, 0)
	part({ Name = "Canopy", Size = V(5.2, 0.35, 2.4), CFrame = canopy, Color = roofColor, Material = Enum.Material.Slate,
		Parent = m })
	snowPart({ Name = "CanopySnow", Size = V(4.9, 0.4, 2.1), CFrame = canopy * CFrame.new(0, 0.35, 0.05), Parent = m })
	local lamp = part({ Name = "PorchLamp", Size = V(0.55, 0.8, 0.55), CFrame = at(doorX + 2.5, F + 5, fz - 0.4),
		Color = Color3.fromRGB(255, 214, 140), Material = Enum.Material.Neon, CanCollide = false, Parent = m })
	local pl = Instance.new("PointLight")
	pl.Range = 10
	pl.Brightness = 0.8
	pl.Color = Color3.fromRGB(255, 205, 140)
	pl.Parent = lamp
	if rng:NextNumber() < 0.7 then
		wreath(m, at(doorX, F + 4.9, fz - 0.42))
	end

	-- Окна: спереди (кроме места двери), по бокам, на втором этаже и во фронтоне
	local shutter = rng:NextNumber() < 0.6 and ({ Color3.fromRGB(60, 100, 70), Color3.fromRGB(70, 90, 130),
		Color3.fromRGB(140, 60, 50), Color3.fromRGB(90, 70, 55) })[rng:NextInteger(1, 4)] or nil
	local rows = h >= 14 and { F + (h - F) * 0.32, F + (h - F) * 0.74 } or { F + (h - F) * 0.48 }
	local front = CFrame.Angles(0, 0, 0)
	for ri, y in ipairs(rows) do
		local step = 6.5
		local n = math.max(1, math.floor((w - 3) / step))
		for i = 1, n do
			local x = -w / 2 + (i - 0.5) * w / n
			if ri > 1 or math.abs(x - doorX) > 4.4 then
				window(m, at(x, y, fz) * front, 2.6, ri > 1 and 2.4 or 2.9, shutter)
			end
		end
		for _, side in ipairs({ -1, 1 }) do
			local ns = math.max(1, math.floor((d - 4) / 8))
			for i = 1, ns do
				local z = -d / 2 + (i - 0.5) * d / ns
				window(m, at(side * w / 2, y, z) * CFrame.Angles(0, -side * math.pi / 2, 0), 2.6, 2.6, nil)
			end
		end
	end
	window(m, at(0, h + roofH * 0.38, fz), 1.8, 1.8, nil)

	-- Труба с дымом
	local cx, cz = (rng:NextNumber() < 0.5 and -1 or 1) * w / 4, rng:NextNumber(-d / 4, d / 4)
	local roofY = h + roofH * (1 - math.abs(cx) / (w / 2)) + t
	local top = roofY + 3.2
	part({ Name = "Chimney", Size = V(2, top - (roofY - 1.5), 2), CFrame = at(cx, (top + roofY - 1.5) / 2, cz),
		Color = Color3.fromRGB(128, 72, 60), Material = Enum.Material.Brick, Parent = m })
	part({ Name = "ChimneyCap", Size = V(2.6, 0.4, 2.6), CFrame = at(cx, top + 0.2, cz), Color = Color3.fromRGB(70, 60, 58),
		Material = Enum.Material.Concrete, Parent = m })
	local smokeAt = part({ Name = "SmokeSource", Size = V(1, 0.2, 1), CFrame = at(cx, top + 0.5, cz), Transparency = 1,
		CanCollide = false, CanQuery = false, CanTouch = false, Parent = m })
	smoke(smokeAt)

	-- Почтовый ящик у дорожки
	local mx = doorX + (doorX >= 0 and -4.2 or 4.2)
	part({ Name = "MailPost", Size = V(0.35, 3.4, 0.35), CFrame = at(mx, 1.7, fz - 3.4), Color = Color3.fromRGB(100, 72, 52),
		Material = Enum.Material.Wood, Parent = m })
	part({ Name = "Mailbox", Size = V(0.9, 0.9, 1.6), CFrame = at(mx, 3.6, fz - 3.4), Color = Color3.fromRGB(60, 90, 140),
		Material = Enum.Material.Metal, Parent = m })
	part({ Name = "MailFlag", Size = V(0.1, 0.6, 0.35), CFrame = at(mx + 0.5, 3.9, fz - 3.1), Color = Color3.fromRGB(210, 40, 40),
		Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	snowPart({ Name = "MailSnow", Size = V(0.95, 0.25, 1.6), CFrame = at(mx, 4.15, fz - 3.4), Parent = m })

	-- У одной стены снеговик (вместо сугробов у стен — тестировщик просил),
	-- кусты у крыльца
	local manSide = rng:NextNumber() < 0.5 and -1 or 1
	if rng:NextNumber() < 0.75 then
		Decor.Snowman(m, (at(manSide * (w / 2 + 3.2), 0, rng:NextNumber(-d / 4, d / 6))).Position,
			(facing or 0) + rng:NextNumber(-0.6, 0.6), rng:NextNumber(0.85, 1.15), rng)
	end
	for _, side in ipairs({ -1, 1 }) do
		if rng:NextNumber() < 0.7 then
			Decor.Bush(m, (at(doorX + side * 3.6, 0, fz - 1.2)).Position, 0.7, rng)
		end
	end
	return m
end

---------------------------------------------------------------------------
-- Снеговик во дворе: три кома, угольки, морковка, ведро или шапка, шарф,
-- руки-веточки. Лицом в -Z после поворота yaw. Высота около 5,5 стада × k.
---------------------------------------------------------------------------
local SCARF_COLORS = {
	Color3.fromRGB(214, 52, 60), Color3.fromRGB(52, 120, 214), Color3.fromRGB(60, 168, 90),
	Color3.fromRGB(240, 170, 40), Color3.fromRGB(150, 84, 200),
}

function Decor.Snowman(parent, pos, yaw, k, rng)
	k = k or 1
	local m = model("Snowman", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local function at(x, y, z)
		return base * CFrame.new(x * k, y * k, z * k)
	end
	local snow = Color3.fromRGB(246, 249, 255)
	local function ball(name, d, y, x)
		return part({ Name = name, Shape = Enum.PartType.Ball, Size = V(d, d, d) * k, CFrame = at(x or 0, y, 0),
			Color = snow, Material = Enum.Material.Snow, Parent = m })
	end
	ball("Bottom", 2.8, 1.25)
	ball("Middle", 2.1, 3.15)
	local head = ball("Head", 1.55, 4.6)
	head.CanCollide = false
	local coal = Color3.fromRGB(28, 28, 34)
	for _, x in ipairs({ -0.28, 0.28 }) do
		part({ Name = "Eye", Shape = Enum.PartType.Ball, Size = V(0.22, 0.22, 0.22) * k, CFrame = at(x, 4.8, -0.68),
			Color = coal, CanCollide = false, Parent = m })
	end
	for i, y in ipairs({ 2.75, 3.2, 3.65 }) do
		local r = 1.05
		local dz = -math.sqrt(math.max(r * r - (y - 3.15) ^ 2, 0)) + 0.05
		part({ Name = "Button" .. i, Shape = Enum.PartType.Ball, Size = V(0.22, 0.22, 0.22) * k, CFrame = at(0, y, dz),
			Color = coal, CanCollide = false, Parent = m })
	end
	part({ Name = "Nose", Shape = Enum.PartType.Cylinder, Size = V(0.7, 0.2, 0.2) * k,
		CFrame = at(0, 4.6, -1.0) * CFrame.Angles(0, math.rad(90), 0), Color = Color3.fromRGB(240, 130, 40),
		Material = Enum.Material.SmoothPlastic, CanCollide = false, Parent = m })
	-- на голове ведро или вязаная шапка
	if rng:NextNumber() < 0.5 then
		part({ Name = "Bucket", Shape = Enum.PartType.Cylinder, Size = V(0.9, 1.0, 1.0) * k,
			CFrame = at(0.05, 5.5, 0) * CFrame.Angles(0, 0, math.rad(90 + rng:NextNumber(-12, 12))),
			Color = Color3.fromRGB(70, 110, 170), Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	else
		local hat = SCARF_COLORS[rng:NextInteger(1, #SCARF_COLORS)]
		part({ Name = "Hat", Shape = Enum.PartType.Ball, Size = V(1.3, 0.8, 1.3) * k, CFrame = at(0, 5.15, 0.02),
			Color = hat, Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
		part({ Name = "Pompom", Shape = Enum.PartType.Ball, Size = V(0.4, 0.4, 0.4) * k, CFrame = at(0, 5.6, 0.02),
			Color = snow, Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
	end
	local scarf = SCARF_COLORS[rng:NextInteger(1, #SCARF_COLORS)]
	part({ Name = "Scarf", Shape = Enum.PartType.Cylinder, Size = V(0.35, 1.7, 1.7) * k,
		CFrame = at(0, 3.95, 0) * CFrame.Angles(0, 0, math.rad(90)), Color = scarf, Material = Enum.Material.Fabric,
		CanCollide = false, Parent = m })
	part({ Name = "ScarfEnd", Size = V(0.4, 1.0, 0.14) * k, CFrame = at(0.4, 3.4, -0.85) * CFrame.Angles(math.rad(-10), 0, math.rad(-6)),
		Color = scarf, Material = Enum.Material.Fabric, CanCollide = false, Parent = m })
	local wood = Color3.fromRGB(110, 72, 44)
	for _, sx in ipairs({ -1, 1 }) do
		part({ Name = "Arm", Shape = Enum.PartType.Cylinder, Size = V(1.8, 0.14, 0.14) * k,
			CFrame = at(sx * 1.75, 3.5, 0) * CFrame.Angles(0, 0, math.rad(sx * rng:NextNumber(20, 35))), Color = wood,
			Material = Enum.Material.Wood, CanCollide = false, Parent = m })
	end
	return m
end

---------------------------------------------------------------------------
-- Фонарь: локальная -Z — куда смотрит плафон (к дороге)
---------------------------------------------------------------------------
function Decor.Lamp(parent, pos, yaw)
	local m = model("Lamp", parent)
	local base = CFrame.new(pos) * CFrame.Angles(0, yaw or 0, 0)
	local dark = Color3.fromRGB(38, 46, 56)
	local function at(x, y, z)
		return base * CFrame.new(x, y, z)
	end
	local up = CFrame.Angles(0, 0, math.pi / 2)
	part({ Name = "Base", Shape = Enum.PartType.Cylinder, Size = V(0.8, 1.2, 1.2), CFrame = at(0, 0.4, 0) * up,
		Color = dark, Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Pole", Shape = Enum.PartType.Cylinder, Size = V(10, 0.45, 0.45), CFrame = at(0, 5, 0) * up,
		Color = dark, Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Ring", Shape = Enum.PartType.Cylinder, Size = V(0.35, 0.7, 0.7), CFrame = at(0, 2.6, 0) * up,
		Color = dark, Material = Enum.Material.Metal, Parent = m })
	part({ Name = "Arm", Size = V(0.25, 0.25, 2.3), CFrame = at(0, 9.8, -1), Color = dark, Material = Enum.Material.Metal,
		CanCollide = false, Parent = m })
	part({ Name = "Hood", Size = V(1.5, 0.35, 1.5), CFrame = at(0, 9.6, -2.1) * CFrame.Angles(0, math.rad(45), 0),
		Color = dark, Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	snowPart({ Name = "HoodSnow", Size = V(1.3, 0.3, 1.3), CFrame = at(0, 9.9, -2.1) * CFrame.Angles(0, math.rad(45), 0),
		Parent = m })
	-- лампа — тёплый шарик под колпаком (большой светящийся куб днём
	-- выглядел как белая плита в воздухе)
	local bulb = part({ Name = "Bulb", Shape = Enum.PartType.Ball, Size = V(0.75, 0.75, 0.75), CFrame = at(0, 9.0, -2.1),
		Color = Color3.fromRGB(255, 196, 110), Material = Enum.Material.Neon, Transparency = 0.15, CanCollide = false,
		CastShadow = false, Parent = m })
	part({ Name = "LampBottom", Size = V(0.4, 0.16, 0.4), CFrame = at(0, 8.6, -2.1), Color = dark,
		Material = Enum.Material.Metal, CanCollide = false, Parent = m })
	local light = Instance.new("PointLight")
	light.Range = 18
	light.Brightness = 1
	light.Color = Color3.fromRGB(255, 215, 160)
	light.Parent = bulb
	snowPart({ Name = "BaseSnow", Size = V(1.6, 0.3, 1.6), CFrame = at(0.15, 0.1, 0.1) * CFrame.Angles(0, 0.6, 0), Parent = m })
	return m
end

---------------------------------------------------------------------------
-- Забор: столбики чуть кривые, на перекладинах снег
---------------------------------------------------------------------------
function Decor.Fence(parent, a, b, rng)
	local m = model("Fence", parent)
	local dir = b - a
	local len = dir.Magnitude
	local cf = CFrame.lookAt(a + dir / 2, b)
	local wood = Color3.fromRGB(122, 88, 62)
	for _, y in ipairs({ 1.1, 2.5 }) do
		part({ Name = "Rail", Size = V(0.25, 0.35, len), CFrame = cf + V(0, y, 0), Color = wood,
			Material = Enum.Material.Wood, Parent = m })
	end
	snowPart({ Name = "RailSnow", Size = V(0.4, 0.2, len - 0.4), CFrame = cf + V(0, 2.78, 0), Parent = m })
	local posts = math.max(2, math.floor(len / 3.5) + 1)
	for i = 0, posts - 1 do
		local p = a + dir * (i / (posts - 1))
		local hgt = 3.3 + rng:NextNumber(-0.2, 0.25)
		local lean = CFrame.Angles(math.rad(rng:NextNumber(-3, 3)), rng:NextNumber(-0.2, 0.2), math.rad(rng:NextNumber(-3, 3)))
		local post = CFrame.new(p + V(0, hgt / 2, 0)) * lean
		part({ Name = "Post", Size = V(0.5, hgt, 0.5), CFrame = post, Color = wood:Lerp(Color3.new(0, 0, 0), rng:NextNumber(0, 0.15)),
			Material = Enum.Material.Wood, Parent = m })
		snowPart({ Name = "PostSnow", Size = V(0.62, 0.3, 0.62), CFrame = post * CFrame.new(0, hgt / 2 + 0.12, 0), Parent = m })
	end
	return m
end

---------------------------------------------------------------------------
-- Лес и мелочи: ёлки группами, камни, кусты, по краю карты на холмах
---------------------------------------------------------------------------
function Decor.Scatter(parent, play, free, rng, opts)
	opts = opts or {}
	local folder = Instance.new("Folder")
	folder.Name = opts.name or "Nature"
	folder.Parent = parent
	local count = { pines = 0, rocks = 0 }
	local function pineAt(x, z, scale)
		Decor.Pine(folder, V(x, Decor.GroundY(x, z), z), scale, rng)
		count.pines += 1
	end
	-- Группы ёлок внутри карты
	local clusters, tries = 0, 0
	while clusters < (opts.clusters or 16) and tries < 800 do
		tries += 1
		local c = V(rng:NextNumber(play.minX, play.maxX), 0, rng:NextNumber(play.minZ, play.maxZ))
		if free(c, 8) then
			clusters += 1
			local n = rng:NextInteger(3, 7)
			for _ = 1, n do
				local p = c + V(rng:NextNumber(-1, 1), 0, rng:NextNumber(-1, 1)) * rng:NextNumber(3, 13)
				if free(p, 3.5) then
					pineAt(p.X, p.Z, rng:NextNumber(0.75, 1.35))
				end
			end
			if rng:NextNumber() < 0.6 then
				local p = c + V(rng:NextNumber(-8, 8), 0, rng:NextNumber(-8, 8))
				if free(p, 3) then
					Decor.Rock(folder, V(p.X, Decor.GroundY(p.X, p.Z), p.Z), rng:NextNumber(0.8, 1.4), rng)
					count.rocks += 1
				end
			end
		end
	end
	-- Одиночные ёлки, камни, кусты
	tries = 0
	local singles = 0
	while singles < (opts.singles or 40) and tries < 1500 do
		tries += 1
		local p = V(rng:NextNumber(play.minX, play.maxX), 0, rng:NextNumber(play.minZ, play.maxZ))
		if free(p, 4) then
			singles += 1
			local roll = rng:NextNumber()
			local y = Decor.GroundY(p.X, p.Z)
			if roll < 0.5 then
				pineAt(p.X, p.Z, rng:NextNumber(0.7, 1.2))
			elseif roll < 0.75 then
				Decor.Rock(folder, V(p.X, y, p.Z), rng:NextNumber(0.6, 1.5), rng)
				count.rocks += 1
			elseif opts.bushes == false then
				-- в горах вместо кустов молодые ёлочки: куст посреди
				-- снежного поля издали похож на упавшую ёлку
				pineAt(p.X, p.Z, rng:NextNumber(0.4, 0.6))
			else
				Decor.Bush(folder, V(p.X, y, p.Z), rng:NextNumber(0.8, 1.3), rng)
			end
		end
	end
	-- Лес на холмах по краю: густо, ёлки крупнее
	local edge = 0
	tries = 0
	local maxY = opts.maxY or 45
	while edge < (opts.edge or 260) and tries < 6000 do
		tries += 1
		local x = rng:NextNumber(play.minX - 120, play.maxX + 120)
		local z = rng:NextNumber(play.minZ - 120, play.maxZ + 120)
		local inside = x > play.minX - 6 and x < play.maxX + 6 and z > play.minZ - 6 and z < play.maxZ + 6
		-- гуще у подножия, реже выше; растут пятнами
		if not inside and math.noise(x / 40, z / 40, 1.3) > -0.1 and free(V(x, 0, z), 3) then
			local y = Decor.GroundY(x, z)
			if y < maxY then
				Decor.Pine(folder, V(x, y, z), rng:NextNumber(1.0, 1.9), rng)
				count.pines += 1
				edge += 1
			end
		end
	end
	return count
end

return Decor
