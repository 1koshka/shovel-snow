-- Живность и оживший снеговик (только у клиента, на игру не влияет):
--   пингвины ходят вперевалку у хаба и вокруг ёлки на площади,
--   снегири сидят на заборах и фонарях, улетают, если подойти,
--   снеговик-приёмщик покачивает головой, моргает, машет рукой и говорит.
--
--   Ambient.Start()
--   Ambient.SnowmanSay(text) — реплика снеговика (например, после сдачи снега)

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Style = require(script.Parent:WaitForChild("Style"))

local Ambient = {}

local player = Players.LocalPlayer
local folder = Instance.new("Folder")
folder.Name = "Ambient"

local V = Vector3.new
local NEAR = 130

local function part(props, parent, sphere)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Material = Enum.Material.SmoothPlastic
	for k, v in pairs(props) do
		p[k] = v
	end
	if sphere then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	p.Parent = parent
	return p
end

-- Модель из деталей, заданных смещениями от «корня» (точка на земле)
local function rig(name, defs)
	local m = Instance.new("Model")
	m.Name = name
	local root = part({ Name = "Root", Size = V(0.2, 0.2, 0.2), Transparency = 1 }, m)
	m.PrimaryPart = root
	local pieces = {}
	for _, d in ipairs(defs) do
		local p = part({ Name = d[1], Size = d[2], Color = d[4] }, m, d[5] ~= false)
		pieces[d[1]] = p
		p:SetAttribute("Offset", d[3])
		p.CFrame = d[3]
	end
	return m, pieces
end

local function nearestPlayerDist(pos)
	local best = math.huge
	for _, plr in ipairs(Players:GetPlayers()) do
		local hrp = plr.Character and plr.Character:FindFirstChild("HumanoidRootPart")
		if hrp then
			best = math.min(best, (hrp.Position - pos).Magnitude)
		end
	end
	return best
end

local function camNear(pos)
	local cam = workspace.CurrentCamera
	return not cam or (cam.CFrame.Position - pos).Magnitude < NEAR
end

---------------------------------------------------------------------------
-- Пингвины
---------------------------------------------------------------------------
local BLACK = Color3.fromRGB(34, 38, 48)
local WHITE = Color3.fromRGB(244, 246, 250)
local ORANGE = Color3.fromRGB(246, 150, 40)

local function penguinModel(scale)
	local s = scale
	local m, p = rig("Penguin", {
		{ "Body", V(1.5, 2.1, 1.3) * s, CFrame.new(0, 1.15 * s, 0), BLACK },
		{ "Belly", V(1.15, 1.7, 0.8) * s, CFrame.new(0, 1.05 * s, -0.33 * s), WHITE },
		{ "Head", V(1.1, 1.05, 1.05) * s, CFrame.new(0, 2.35 * s, -0.05 * s), BLACK },
		{ "Face", V(0.8, 0.7, 0.5) * s, CFrame.new(0, 2.3 * s, -0.36 * s), WHITE },
		{ "EyeL", V(0.16, 0.2, 0.1) * s, CFrame.new(-0.2 * s, 2.45 * s, -0.6 * s), BLACK },
		{ "EyeR", V(0.16, 0.2, 0.1) * s, CFrame.new(0.2 * s, 2.45 * s, -0.6 * s), BLACK },
		{ "Beak", V(0.28, 0.18, 0.45) * s, CFrame.new(0, 2.25 * s, -0.72 * s), ORANGE },
		{ "WingL", V(0.22, 1.3, 0.7) * s, CFrame.new(-0.78 * s, 1.3 * s, 0) * CFrame.Angles(0, 0, math.rad(-8)), BLACK },
		{ "WingR", V(0.22, 1.3, 0.7) * s, CFrame.new(0.78 * s, 1.3 * s, 0) * CFrame.Angles(0, 0, math.rad(8)), BLACK },
		{ "FootL", V(0.45, 0.14, 0.6) * s, CFrame.new(-0.32 * s, 0.07 * s, -0.25 * s), ORANGE },
		{ "FootR", V(0.45, 0.14, 0.6) * s, CFrame.new(0.32 * s, 0.07 * s, -0.25 * s), ORANGE },
	})
	return m, p
end

local penguins = {}

-- area: { center, half (Vector3), avoid = { center, r } }
local function pickTarget(pg)
	local a = pg.area
	for _ = 1, 12 do
		local t = a.center + V((math.random() * 2 - 1) * a.half.X, 0, (math.random() * 2 - 1) * a.half.Z)
		local ok = true
		if a.avoid then
			-- не через ёлку: и точка, и середина пути вне круга
			local mid = (t + pg.pos) / 2
			ok = (t - a.avoid.c).Magnitude > a.avoid.r and (mid - a.avoid.c).Magnitude > a.avoid.r
		end
		if ok then
			return t
		end
	end
	return pg.pos
end

local function addPenguin(area, scale)
	local m, p = penguinModel(scale)
	m.Parent = folder
	local pg = {
		model = m, parts = p, area = area, scale = scale,
		pos = area.center + V((math.random() - 0.5) * area.half.X, 0, (math.random() - 0.5) * area.half.Z),
		yaw = math.random() * math.pi * 2, phase = math.random() * 10, wait = math.random() * 3, target = nil,
		hop = 0,
	}
	table.insert(penguins, pg)
	return pg
end

local function stepPenguin(pg, dt, now)
	if not camNear(pg.pos) then
		return
	end
	local walking = false
	if pg.wait > 0 then
		pg.wait -= dt
		if pg.wait <= 0 then
			pg.target = pickTarget(pg)
		end
	elseif pg.target then
		local d = pg.target - pg.pos
		d = V(d.X, 0, d.Z)
		if d.Magnitude < 0.3 then
			pg.target = nil
			pg.wait = 1 + math.random() * 4
			if math.random() < 0.3 then
				pg.hop = 1 -- радостный подскок
			end
		else
			local want = math.atan2(-d.X, -d.Z)
			local diff = (want - pg.yaw + math.pi) % (math.pi * 2) - math.pi
			pg.yaw += math.clamp(diff, -dt * 4, dt * 4)
			if math.abs(diff) < 0.6 then
				local speed = 2.6 * pg.scale
				pg.pos += d.Unit * math.min(speed * dt, d.Magnitude)
				walking = true
			end
		end
	end
	-- шаг вперевалку: покачивание с боку на бок, лапки по очереди
	pg.phase += dt * (walking and 9 or 1.5)
	local roll = walking and math.sin(pg.phase) * math.rad(11) or math.sin(pg.phase) * math.rad(2)
	local bob = walking and math.abs(math.sin(pg.phase)) * 0.12 * pg.scale or 0
	local hopY = 0
	if pg.hop > 0 then
		pg.hop = math.max(0, pg.hop - dt * 2.2)
		hopY = math.sin((1 - pg.hop) * math.pi) * 0.9 * pg.scale
	end
	local base = CFrame.new(pg.pos + V(0, bob + hopY, 0)) * CFrame.Angles(0, pg.yaw, 0) * CFrame.Angles(0, 0, roll)
	local flap = walking and math.sin(pg.phase * 2) * math.rad(10) or (pg.hop > 0 and math.rad(40) or 0)
	for name, piece in pairs(pg.parts) do
		local off = piece:GetAttribute("Offset")
		if name == "WingL" then
			off = off * CFrame.Angles(0, 0, -flap)
		elseif name == "WingR" then
			off = off * CFrame.Angles(0, 0, flap)
		elseif name == "FootL" or name == "FootR" then
			local lift = walking and math.max(0, math.sin(pg.phase + (name == "FootL" and 0 or math.pi))) * 0.25 * pg.scale or 0
			off = CFrame.new(0, lift - bob - hopY * 0.3, 0) * off
		end
		piece.CFrame = base * off
	end
end

---------------------------------------------------------------------------
-- Снегири
---------------------------------------------------------------------------
local birds = {}
local perches = {}

local function birdModel()
	local m, p = rig("Bullfinch", {
		{ "Body", V(0.5, 0.45, 0.7), CFrame.new(0, 0.3, 0), Color3.fromRGB(96, 104, 122) },
		{ "Belly", V(0.44, 0.38, 0.45), CFrame.new(0, 0.24, -0.16), Color3.fromRGB(222, 70, 56) },
		{ "Head", V(0.34, 0.34, 0.34), CFrame.new(0, 0.55, -0.27), Color3.fromRGB(28, 30, 36) },
		{ "Beak", V(0.12, 0.1, 0.14), CFrame.new(0, 0.53, -0.47), Color3.fromRGB(40, 40, 46) },
		{ "Tail", V(0.18, 0.05, 0.38), CFrame.new(0, 0.33, 0.45) * CFrame.Angles(math.rad(15), 0, 0), Color3.fromRGB(28, 30, 36), false },
		{ "WingL", V(0.08, 0.3, 0.5), CFrame.new(-0.26, 0.33, 0.04), Color3.fromRGB(40, 44, 56) },
		{ "WingR", V(0.08, 0.3, 0.5), CFrame.new(0.26, 0.33, 0.04), Color3.fromRGB(40, 44, 56) },
	})
	return m, p
end

local function freePerch()
	for _ = 1, 10 do
		local pr = perches[math.random(1, #perches)]
		if not pr.taken and nearestPlayerDist(pr.pos) > 14 then
			return pr
		end
	end
	return nil
end

local function seat(b, pr)
	if b.perch then
		b.perch.taken = false
	end
	b.perch = pr
	pr.taken = true
	b.pos = pr.pos
	b.yaw = math.random() * math.pi * 2
	b.state = "sit"
	b.model.Parent = folder
end

local function stepBird(b, dt, now)
	if b.state == "gone" then
		if now >= b.back then
			local pr = freePerch()
			if pr then
				seat(b, pr)
			else
				b.back = now + 5
			end
		end
		return
	end
	if not camNear(b.pos) then
		return
	end
	local pitch, hopY, flap = 0, 0, 0
	if b.state == "sit" then
		if nearestPlayerDist(b.pos) < 7 then
			b.state = "fly"
			b.t0 = now
			b.from = b.pos
			local a = math.random() * math.pi * 2
			b.dir = V(math.cos(a), 0, math.sin(a))
			b.yaw = math.atan2(-b.dir.X, -b.dir.Z)
			if b.perch then
				b.perch.taken = false
				b.perch = nil
			end
		else
			b.act = b.act or { kind = "idle", t0 = now, len = 1 }
			local t = (now - b.act.t0) / b.act.len
			if t >= 1 then
				local r = math.random()
				b.act = { kind = r < 0.35 and "peck" or r < 0.6 and "turn" or r < 0.75 and "hop" or "idle", t0 = now,
					len = 0.25 + math.random() * 0.25, yaw0 = b.yaw, yaw1 = b.yaw + (math.random() - 0.5) * 2.2 }
				if b.act.kind == "idle" then
					b.act.len = 0.6 + math.random() * 1.8
				end
			elseif b.act.kind == "peck" then
				pitch = math.sin(t * math.pi) * math.rad(45)
			elseif b.act.kind == "turn" then
				b.yaw = b.act.yaw0 + (b.act.yaw1 - b.act.yaw0) * t
			elseif b.act.kind == "hop" then
				hopY = math.sin(t * math.pi) * 0.3
				b.yaw = b.act.yaw0 + (b.act.yaw1 - b.act.yaw0) * t
			end
		end
	elseif b.state == "fly" then
		local t = (now - b.t0) / 2.2
		if t >= 1 then
			b.state = "gone"
			b.model.Parent = nil
			b.back = now + 8 + math.random() * 10
			return
		end
		b.pos = b.from + b.dir * (t * 40) + V(0, t * 14 + math.sin(t * math.pi) * 4, 0)
		flap = math.sin(now * 40) * math.rad(70)
		pitch = math.rad(-10)
	end
	local base = CFrame.new(b.pos + V(0, hopY, 0)) * CFrame.Angles(0, b.yaw, 0)
	for name, piece in pairs(b.parts) do
		local off = piece:GetAttribute("Offset")
		if name == "Head" or name == "Beak" then
			off = CFrame.new(0, 0.4, -0.2) * CFrame.Angles(-pitch, 0, 0) * CFrame.new(0, -0.4, 0.2) * off
		elseif name == "WingL" then
			off = off * CFrame.Angles(0, 0, -flap)
		elseif name == "WingR" then
			off = off * CFrame.Angles(0, 0, flap)
		end
		piece.CFrame = base * off
	end
end

local function collectPerches()
	local map = workspace:FindFirstChild("Map")
	if not map then
		return
	end
	local spawn = map:FindFirstChild("Spawn")
	local center = spawn and spawn.Position or Vector3.zero
	for _, d in ipairs(map:GetDescendants()) do
		if d:IsA("BasePart") and (d.Name == "PostSnow" or d.Name == "HoodSnow" or d.Name == "BoardSnow" or d.Name == "MailSnow") then
			local top = d.Position + V(0, d.Size.Y / 2, 0)
			if (top - center).Magnitude < 160 then
				table.insert(perches, { pos = top, taken = false })
			end
		end
	end
end

---------------------------------------------------------------------------
-- Снеговик-приёмщик
---------------------------------------------------------------------------
local snowman = nil -- { model, head = {part, base}, arms = {...}, eyes, pivot, bubble, ... }

local HEAD = { Head = true, Eye = true, Nose = true, NoseTip = true, MouthHole = true, HatBrim = true, Hat = true,
	HatBand = true }

local PHRASES = { "Неси снег сюда!", "Я голодный!", "Снежок? Давай!", "Хрум-хрум", "Привет!" }
local THANKS = { "Вкусно!", "Ещё!", "Спасибо!", "Мм, свежий!" }

local function makeBubble(adornee)
	local bb = Instance.new("BillboardGui")
	bb.Name = "SnowmanBubble"
	bb.Size = UDim2.fromOffset(190, 54)
	bb.StudsOffset = V(0, 6.2, 0)
	bb.MaxDistance = 60
	bb.LightInfluence = 0
	bb.Enabled = false
	bb.Adornee = adornee
	local f = Style.make("Frame", { Size = UDim2.fromScale(1, 0.82), BackgroundColor3 = Color3.new(1, 1, 1), Parent = bb },
		{ Style.corner(14), Style.outline(3) })
	local tail = Style.make("Frame", { AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.new(0.5, 0, 0.84, 0),
		Size = UDim2.fromOffset(14, 14), Rotation = 45, BackgroundColor3 = Color3.new(1, 1, 1), Parent = bb },
		{ Style.outline(3) })
	tail.ZIndex = 0
	local l = Style.make("TextLabel", { Name = "Text", Size = UDim2.new(1, -16, 1, -8), Position = UDim2.fromOffset(8, 4),
		BackgroundTransparency = 1, Font = Style.FONT, TextColor3 = Style.OUTLINE, TextScaled = true, Text = "", Parent = f })
	Style.make("UITextSizeConstraint", { MaxTextSize = 24, Parent = l })
	Style.make("UIScale", { Scale = 1, Parent = bb:FindFirstChildOfClass("Frame") })
	bb.Parent = adornee -- у каждого клиента свой пузырь, сервер его не видит
	return bb, l, f
end

local function setupSnowman()
	local m = CollectionService:GetTagged("SnowmanSeller")[1]
	if not m or not m:IsA("Model") then
		return
	end
	local s = { model = m, head = {}, arms = {}, eyes = {}, nextBlink = os.clock() + 2, nextWave = os.clock() + 4,
		waveT0 = -10, lastSay = 0, wasNear = false }
	local headPart = m:FindFirstChild("Head")
	local middle = m:FindFirstChild("Middle")
	if not headPart or not middle then
		return
	end
	s.pivot = headPart.CFrame * CFrame.new(0, -2.3, 0)
	s.fwd = (m.PrimaryPart or middle).CFrame
	for _, d in ipairs(m:GetChildren()) do
		if d:IsA("BasePart") then
			if HEAD[d.Name] then
				table.insert(s.head, { part = d, base = d.CFrame })
			end
			if d.Name == "Eye" then
				table.insert(s.eyes, d)
			end
			if d.Name == "Arm" then
				-- плечо — конец палки ближе к телу
				local axis = d.CFrame.RightVector * (d.Size.X / 2)
				local a, b = d.Position + axis, d.Position - axis
				local shoulder = (a - middle.Position).Magnitude < (b - middle.Position).Magnitude and a or b
				local side = (d.Position - middle.Position):Dot(s.fwd.RightVector) > 0 and 1 or -1
				table.insert(s.arms, { part = d, base = d.CFrame, pivot = CFrame.new(shoulder), side = side })
			end
		end
	end
	s.bubble, s.bubbleText, s.bubbleFrame = makeBubble(headPart)
	snowman = s
end

function Ambient.SnowmanSay(text)
	local s = snowman
	if not s or not s.bubble then
		return
	end
	s.lastSay = os.clock()
	s.bubbleText.Text = text
	s.bubble.Enabled = true
	local sc = s.bubbleFrame:FindFirstChildOfClass("UIScale") or Style.make("UIScale", { Parent = s.bubbleFrame })
	sc.Scale = 0.3
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	local token = s.lastSay
	task.delay(2.6, function()
		if s.lastSay == token then
			s.bubble.Enabled = false
		end
	end)
end

-- Снег сдан в точке pos: если это снеговик — он благодарит и машет
function Ambient.OnSold(pos)
	if snowman and (snowman.pivot.Position - pos).Magnitude < 25 then
		Ambient.SnowmanSay(THANKS[math.random(1, #THANKS)])
		snowman.waveT0 = os.clock()
	end
end

local function stepSnowman(dt, now)
	local s = snowman
	if not s or not s.model.Parent then
		return
	end
	local center = s.pivot.Position
	if not camNear(center) then
		return
	end
	-- реплика, когда подходишь
	local hrp = player and player.Character and player.Character:FindFirstChild("HumanoidRootPart")
	local near = hrp and (hrp.Position - center).Magnitude < 24
	if near and not s.wasNear and now - s.lastSay > 10 then
		Ambient.SnowmanSay(PHRASES[math.random(1, #PHRASES)])
		s.waveT0 = now
	end
	s.wasNear = near
	if s.model:GetAttribute("Gulping") then
		return -- глотает: Effects.Gulp сам двигает голову
	end
	-- голова чуть покачивается и поворачивается к игроку
	local tilt = math.sin(now * 0.9) * math.rad(3)
	local turn = math.sin(now * 0.37) * math.rad(6)
	if near and hrp then
		local rel = s.fwd:PointToObjectSpace(hrp.Position)
		turn = math.clamp(math.atan2(-rel.X, -rel.Z), -0.5, 0.5)
	end
	s.turn = (s.turn or 0) + (turn - (s.turn or 0)) * math.min(1, dt * 3)
	local rot = s.pivot * CFrame.fromAxisAngle(s.fwd.UpVector, s.turn) * CFrame.fromAxisAngle(s.fwd.LookVector, tilt)
		* s.pivot:Inverse()
	for _, h in ipairs(s.head) do
		h.part.CFrame = rot * h.base
	end
	-- моргание
	if now >= s.nextBlink then
		for _, e in ipairs(s.eyes) do
			e.Transparency = 1
		end
		task.delay(0.12, function()
			for _, e in ipairs(s.eyes) do
				e.Transparency = 0
			end
		end)
		s.nextBlink = now + 2.5 + math.random() * 3.5
	end
	-- руки: лёгкое покачивание, иногда машет правой
	if now >= s.nextWave then
		s.waveT0 = now
		s.nextWave = now + 7 + math.random() * 6
	end
	local wt = now - s.waveT0
	for _, a in ipairs(s.arms) do
		local ang = math.sin(now * 1.3 + a.side) * math.rad(4)
		if wt < 1.6 and a.side > 0 then
			ang += math.sin(math.min(wt / 0.25, 1) * math.pi / 2) * math.rad(35) + math.sin(wt * 14) * math.rad(14)
				* math.min(1, (1.6 - wt) * 3)
		end
		local r = a.pivot * CFrame.fromAxisAngle(s.fwd.LookVector, -ang * a.side) * a.pivot:Inverse()
		a.part.CFrame = r * a.base
	end
end

---------------------------------------------------------------------------
local started = false
---------------------------------------------------------------------------
-- Подъёмник в горном посёлке: кресла едут по канату вверх и обратно
---------------------------------------------------------------------------
local lift = nil -- { loop = { точки }, cum = { длины }, total, chairs = { {model, s} } }
local LIFT_SPEED = 2.4

local function setupLift()
	local map = workspace:FindFirstChild("Map")
	local m = map and map:FindFirstChild("Mountain")
	local f = m and m:FindFirstChild("SkiLift")
	if not f then
		return
	end
	local n = f:GetAttribute("Count") or 0
	local off = f:GetAttribute("Offset") or 2.4
	local pts = {}
	for i = 1, n do
		table.insert(pts, f:GetAttribute("P" .. i))
	end
	if #pts < 2 then
		return
	end
	local d = pts[#pts] - pts[1]
	local dir = V(d.X, 0, d.Z).Unit
	local right = V(-dir.Z, 0, dir.X)
	local loop = {}
	for _, p in ipairs(pts) do
		table.insert(loop, p + right * off)
	end
	for i = #pts, 1, -1 do
		table.insert(loop, pts[i] - right * off)
	end
	table.insert(loop, loop[1])
	local cum, total = { 0 }, 0
	for i = 2, #loop do
		total += (loop[i] - loop[i - 1]).Magnitude
		cum[i] = total
	end
	local chairs = {}
	local folder = f:FindFirstChild("Chairs")
	for _, c in ipairs(folder and folder:GetChildren() or {}) do
		if c:IsA("Model") and c.PrimaryPart then
			table.insert(chairs, { model = c, s = c:GetAttribute("S") or 0 })
		end
	end
	lift = { loop = loop, cum = cum, total = total, chairs = chairs, dir = dir, center = (pts[1] + pts[#pts]) / 2 }
end

local function liftPoint(dist)
	local loop, cum = lift.loop, lift.cum
	for i = 2, #loop do
		if dist <= cum[i] then
			local seg = cum[i] - cum[i - 1]
			local t = seg > 0 and (dist - cum[i - 1]) / seg or 0
			return loop[i - 1]:Lerp(loop[i], t), i <= #loop / 2 + 0.5
		end
	end
	return loop[#loop], false
end

local function stepLift(now)
	if not lift then
		return
	end
	local cam = workspace.CurrentCamera
	if cam and (cam.CFrame.Position - lift.center).Magnitude > 700 then
		return
	end
	for _, c in ipairs(lift.chairs) do
		if c.model.Parent then
			local dist = ((c.s * lift.total) + now * LIFT_SPEED) % lift.total
			local p, up = liftPoint(dist)
			local face = up and lift.dir or -lift.dir
			c.model:PivotTo(CFrame.lookAt(p, p + face))
		end
	end
end

function Ambient.Start()
	if started then
		return
	end
	started = true
	folder.Parent = workspace
	-- карта и снеговик могут прийти не сразу
	workspace:WaitForChild("Map", 30)
	local t0 = os.clock()
	while #CollectionService:GetTagged("SnowmanSeller") == 0 and os.clock() - t0 < 20 do
		task.wait(0.5)
	end
	-- пингвины: у хаба (справа от грузовика) и вокруг ёлки на площади
	local hub = { center = V(30, 0, 25.5), half = V(3, 0, 5) }
	addPenguin(hub, 1.25)
	addPenguin(hub, 0.9)
	local tree = { center = V(0, 0, 133), half = V(14, 0, 12), avoid = { c = V(0, 0, 128), r = 12 } }
	tree.center = V(0, 0, 134)
	for _, sc in ipairs({ 1.3, 1.0, 0.8, 1.1 }) do
		local pg = addPenguin(tree, sc)
		pg.pos = V((math.random() - 0.5) * 24, 0, 141 + math.random() * 4)
	end
	collectPerches()
	for _ = 1, math.min(9, #perches) do
		local m, p = birdModel()
		local b = { model = m, parts = p, state = "gone", back = 0 }
		table.insert(birds, b)
	end
	setupSnowman()
	setupLift()
	-- пингвины у катка в горном посёлке
	local rink = { center = V(1972, 0, 22), half = V(3, 0, 5) }
	addPenguin(rink, 1.1)
	addPenguin(rink, 0.8)
	RunService.Heartbeat:Connect(function(dt)
		local now = os.clock()
		for _, pg in ipairs(penguins) do
			stepPenguin(pg, dt, now)
		end
		for _, b in ipairs(birds) do
			stepBird(b, dt, now)
		end
		stepSnowman(dt, now)
		stepLift(now)
	end)
end

-- Для облачного теста
Ambient._penguins = penguins
Ambient._birds = birds
Ambient._perches = perches
Ambient._step = function(dt, now)
	for _, pg in ipairs(penguins) do
		stepPenguin(pg, dt, now)
	end
	for _, b in ipairs(birds) do
		stepBird(b, dt, now)
	end
	stepSnowman(dt, now)
end
Ambient._lift = function()
	return lift
end
Ambient._stepLift = stepLift

Ambient._snowman = function()
	return snowman
end

return Ambient
