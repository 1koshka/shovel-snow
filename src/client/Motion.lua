-- Движение персонажей и камеры (всё рисует клиент):
--   Motion.Swing(character)   — замах лопатой: рука и корпус
--   Motion.Shake(power, time) — встряска камеры
--   Motion.Start()            — следы на снегу, снег из-под ног, пар изо рта

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local Motion = {}

local player = Players.LocalPlayer

---------------------------------------------------------------------------
-- Замах лопатой
---------------------------------------------------------------------------
local SWING_TIME = 0.38 -- короче перерыва между взмахами лопатой (0,4 с)
local swings = {} -- [character] = { t0, motors = { {motor, base, kind} } }
local baseC0 = setmetatable({}, { __mode = "k" })

-- Суставы бывают двух видов: Motor6D (крутим C0) и AnimationConstraint
-- (новые аватары; крутим Attachment0 — это то же смещение, что C0)
local function motorsOf(char)
	local list = {}
	local function add(joint, kind)
		if not joint then
			return
		end
		local obj, prop
		if joint:IsA("AnimationConstraint") then
			obj, prop = joint.Attachment0, "CFrame"
		elseif joint:IsA("JointInstance") then
			obj, prop = joint, "C0"
		end
		if obj then
			baseC0[obj] = baseC0[obj] or obj[prop]
			table.insert(list, { obj = obj, prop = prop, kind = kind })
		end
	end
	local rua = char:FindFirstChild("RightUpperArm")
	if rua then -- R15
		add(rua:FindFirstChild("RightShoulder"), "R")
		local lua = char:FindFirstChild("LeftUpperArm")
		add(lua and lua:FindFirstChild("LeftShoulder"), "L")
		local ut = char:FindFirstChild("UpperTorso")
		add(ut and ut:FindFirstChild("Waist"), "W")
	else -- R6
		local torso = char:FindFirstChild("Torso")
		add(torso and torso:FindFirstChild("Right Shoulder"), "R6R")
		add(torso and torso:FindFirstChild("Left Shoulder"), "R6L")
	end
	return list
end

-- Кривая замаха: плавно вниз в снег, вверх, возврат. Углы в градусах.
-- Замахи идут подряд, пока держишь кнопку, поэтому кривая начинается и
-- кончается в нуле с нулевой скоростью: стыки не дёргаются.
local function curve(t)
	if t < 0.4 then
		local e = (1 - math.cos(t / 0.4 * math.pi)) / 2
		return -26 * e, -8 * e
	elseif t < 0.7 then
		local e = (1 - math.cos((t - 0.4) / 0.3 * math.pi)) / 2
		return -26 + 40 * e, -8 + 10 * e
	else
		local e = (1 - math.cos((t - 0.7) / 0.3 * math.pi)) / 2
		return 14 * (1 - e), 2 * (1 - e)
	end
end

local function offsetFor(kind, arm, waist)
	if kind == "R" then
		return CFrame.Angles(math.rad(arm), 0, 0)
	elseif kind == "L" then
		return CFrame.Angles(math.rad(arm * 0.6), 0, 0)
	elseif kind == "W" then
		return CFrame.Angles(math.rad(waist), 0, 0)
	elseif kind == "R6R" then
		return CFrame.Angles(0, 0, math.rad(arm))
	elseif kind == "R6L" then
		return CFrame.Angles(0, 0, math.rad(-arm * 0.6))
	end
	return CFrame.new()
end

function Motion.Swing(char)
	if not char or not char.Parent then
		return
	end
	local s = swings[char]
	if s then
		-- новый замах начинается, когда старый почти закончился (рука у
		-- нуля); посреди старого не обрываем — иначе рука скачет
		if (os.clock() - s.t0) / SWING_TIME > 0.85 then
			s.t0 = os.clock()
		end
		return
	end
	swings[char] = { t0 = os.clock(), motors = motorsOf(char) }
end

local function stepSwings()
	local now = os.clock()
	for char, s in pairs(swings) do
		local t = (now - s.t0) / SWING_TIME
		local done = t >= 1 or not char.Parent
		local arm, waist = curve(math.clamp(t, 0, 1))
		for _, m in ipairs(s.motors) do
			if m.obj.Parent then
				m.obj[m.prop] = baseC0[m.obj] * (done and CFrame.new() or offsetFor(m.kind, arm, waist))
			end
		end
		if done then
			swings[char] = nil
		end
	end
end

---------------------------------------------------------------------------
-- Встряска камеры
---------------------------------------------------------------------------
local shake = { power = 0, t0 = 0, time = 0 }

function Motion.Shake(power, time)
	local now = os.clock()
	local left = math.max(0, shake.time - (now - shake.t0))
	local cur = left > 0 and shake.power * (left / shake.time) or 0
	if power >= cur then
		shake.power, shake.t0, shake.time = power, now, time or 0.4
	end
end

local function stepShake()
	local cam = workspace.CurrentCamera
	if not cam or shake.power <= 0 then
		return
	end
	local t = (os.clock() - shake.t0) / shake.time
	if t >= 1 then
		shake.power = 0
		return
	end
	local k = shake.power * (1 - t) ^ 2
	local n = os.clock() * 28
	cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(math.noise(n, 1.3) * 2.2 * k), math.rad(math.noise(n, 7.1) * 2.2 * k),
		math.rad(math.noise(n, 3.7) * 1.2 * k))
end

---------------------------------------------------------------------------
-- Следы, снег из-под ног, пар изо рта
---------------------------------------------------------------------------
local PRINT_LIFE = 14
local POOL = 160
local STRIDE = 1.7
local NEAR = 70

local printsFolder = Instance.new("Folder")
printsFolder.Name = "Footprints"
local pool, nextPrint = {}, 1
local live = {} -- [part] = время появления

local function newPrint()
	local p = Instance.new("Part")
	p.Name = "Footprint"
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Size = Vector3.new(0.55, 0.06, 0.95)
	p.Color = Color3.fromRGB(196, 208, 228)
	p.Material = Enum.Material.SmoothPlastic
	p.Transparency = 1
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = p
	p.Parent = printsFolder
	return p
end

local function placePrint(cf)
	local p = pool[nextPrint]
	if not p then
		p = newPrint()
		pool[nextPrint] = p
	end
	nextPrint = nextPrint % POOL + 1
	p.CFrame = cf
	p.Transparency = 0.3
	live[p] = os.clock()
end

local function puffEmitter()
	local e = Instance.new("ParticleEmitter")
	e.Name = "StepPuff"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(246, 250, 255))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.35), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(1, 1.4) })
	e.Lifetime = NumberRange.new(0.4, 0.7)
	e.Speed = NumberRange.new(2, 4)
	e.SpreadAngle = Vector2.new(60, 60)
	e.Acceleration = Vector3.new(0, -8, 0)
	e.EmissionDirection = Enum.NormalId.Top
	e.Rate = 0
	return e
end

local function breathEmitter()
	local e = Instance.new("ParticleEmitter")
	e.Name = "Breath"
	e.Texture = "rbxasset://textures/particles/smoke_main.dds"
	e.Color = ColorSequence.new(Color3.fromRGB(250, 252, 255))
	e.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.55), NumberSequenceKeypoint.new(1, 1) })
	e.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 1.1) })
	e.Lifetime = NumberRange.new(1, 1.5)
	e.Speed = NumberRange.new(1.2, 1.8)
	e.SpreadAngle = Vector2.new(12, 12)
	e.Acceleration = Vector3.new(0, 0.8, 0)
	e.EmissionDirection = Enum.NormalId.Front
	e.Rate = 0
	return e
end

local tracked = {} -- [character] = { last, left, puff, breath, nextBreath }
local snowParams = RaycastParams.new()
snowParams.FilterType = Enum.RaycastFilterType.Include

-- Глубина снега (клетки участков) под точкой; 0, если снега нет
local function snowDepthAt(pos)
	local zones = workspace:FindFirstChild("Zones")
	if not zones then
		return 0
	end
	snowParams.FilterDescendantsInstances = { zones }
	local hit = workspace:Raycast(pos + Vector3.new(0, 6, 0), Vector3.new(0, -9, 0), snowParams)
	if hit and hit.Instance.Name == "Snow" then
		return math.max(0, hit.Position.Y - 0.05)
	end
	return 0
end

local function setupChar(char)
	local e = { last = nil, left = false, nextBreath = os.clock() + math.random() * 3 }
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local head = char:FindFirstChild("Head")
	if hrp then
		local att = Instance.new("Attachment")
		att.Name = "FeetFx"
		att.Position = Vector3.new(0, -2.6, 0)
		att.Parent = hrp
		e.puff = puffEmitter()
		e.puff.Parent = att
	end
	if head then
		local att = Instance.new("Attachment")
		att.Name = "MouthFx"
		att.Position = Vector3.new(0, -0.2, -0.6)
		att.Parent = head
		e.breath = breathEmitter()
		e.breath.Parent = att
	end
	tracked[char] = e
	return e
end

local function stepCharacters()
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position or Vector3.zero
	local now = os.clock()
	for _, plr in ipairs(Players:GetPlayers()) do
		local char = plr.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 and (hrp.Position - camPos).Magnitude < NEAR then
			local e = tracked[char] or setupChar(char)
			local flat = Vector3.new(hrp.Position.X, 0, hrp.Position.Z)
			local onGround = hum.FloorMaterial ~= Enum.Material.Air
			if not e.last then
				e.last = flat
			end
			local moved = (flat - e.last).Magnitude
			if moved > 6 then
				e.last = flat -- телепорт
			elseif onGround and moved >= STRIDE then
				local dir = (flat - e.last).Unit
				e.last = flat
				e.left = not e.left
				local footY = hrp.Position.Y - hrp.Size.Y / 2 - hum.HipHeight
				if hum.RigType == Enum.HumanoidRigType.R6 then
					footY = hrp.Position.Y - 3
				end
				local side = Vector3.new(-dir.Z, 0, dir.X) * (e.left and -0.45 or 0.45)
				local pos = Vector3.new(hrp.Position.X, footY + 0.02, hrp.Position.Z) + side
				local depth = snowDepthAt(pos)
				if depth > 0.35 then
					if e.puff then
						e.puff:Emit(3)
					end
				elseif hum.FloorMaterial == Enum.Material.Snow then
					placePrint(CFrame.lookAt(pos, pos + dir))
					if e.puff and hum.WalkSpeed > 0 and math.random() < 0.35 then
						e.puff:Emit(1)
					end
				end
			end
			if e.breath and now >= e.nextBreath then
				e.breath:Emit(math.random(4, 7))
				e.nextBreath = now + 2.4 + math.random() * 1.6
			end
		end
	end
	for char in pairs(tracked) do
		if not char.Parent then
			tracked[char] = nil
		end
	end
end

local function fadePrints()
	local now = os.clock()
	for p, t0 in pairs(live) do
		local age = now - t0
		if age >= PRINT_LIFE then
			p.Transparency = 1
			live[p] = nil
		elseif age > PRINT_LIFE * 0.5 then
			p.Transparency = 0.3 + 0.7 * (age - PRINT_LIFE * 0.5) / (PRINT_LIFE * 0.5)
		end
	end
end

local started = false
function Motion.Start()
	if started then
		return
	end
	started = true
	printsFolder.Parent = workspace
	RunService:BindToRenderStep("SnowShake", Enum.RenderPriority.Camera.Value + 1, stepShake)
	RunService.Heartbeat:Connect(stepSwings)
	RunService.Heartbeat:Connect(stepCharacters)
	task.spawn(function()
		while true do
			task.wait(0.25)
			fadePrints()
		end
	end)
end

-- Для облачного теста
Motion._curve = curve
Motion._placePrint = placePrint
Motion._stepSwings = stepSwings
Motion._SWING_TIME = SWING_TIME
Motion._swings = swings
Motion._baseC0 = baseC0

return Motion
