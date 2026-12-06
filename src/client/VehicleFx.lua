-- Оживляет снегоуборочную технику у всех игроков: крутятся колёса, мигают
-- маячки, дымит выхлоп, гудит мотор (громче и выше на ходу).
--
--   VehicleFx.Start()
--   VehicleFx._step(dt, now) — один кадр (для тестов)

local CollectionService = game:GetService("CollectionService")
local RunService = game:GetService("RunService")

local Sounds = require(script.Parent.Sounds)

local VehicleFx = {}

local FAR = 220 -- дальше этого не анимируем
local tracked = {} -- [model] = { root, wheels = { {weld, base, r, a} }, beacons, smoke, sound, last, speed }

local function add(model)
	if tracked[model] then
		return
	end
	local root = model:WaitForChild("Root", 5)
	if not root or not model.Parent then
		return
	end
	local t = { root = root, wheels = {}, beacons = {}, smoke = {}, speed = 0, phase = math.random() * 2 }
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("Weld") and d.Name == "Spin" and d.Part1 then
			table.insert(t.wheels, { weld = d, base = d.C0, r = d.Part1:GetAttribute("Radius") or 1, a = 0 })
		elseif d:IsA("BasePart") and d.Name == "Beacon" then
			table.insert(t.beacons, d)
		elseif d:IsA("ParticleEmitter") and d.Name == "Smoke" then
			table.insert(t.smoke, d)
		end
	end
	t.sound = Sounds.Loop("Engine", root)
	tracked[model] = t
end

local function remove(model)
	local t = tracked[model]
	if t and t.sound then
		t.sound:Destroy()
	end
	tracked[model] = nil
end

function VehicleFx._step(dt, now)
	local cam = workspace.CurrentCamera
	local camPos = cam and cam.CFrame.Position
	for model, t in pairs(tracked) do
		if not model.Parent or not t.root.Parent then
			remove(model)
			continue
		end
		local cf = t.root.CFrame
		local pos = cf.Position
		local fwd = 0
		if t.last and dt > 0 then
			fwd = (pos - t.last):Dot(cf.LookVector) / dt
			if math.abs(fwd) > 80 then
				fwd = 0 -- телепорт/респаун
			end
		end
		t.last = pos
		t.speed += (fwd - t.speed) * math.min(1, dt * 8)
		local near = not camPos or (camPos - pos).Magnitude < FAR
		if near then
			for _, w in ipairs(t.wheels) do
				w.a = (w.a + t.speed * dt / w.r) % (math.pi * 2)
				w.weld.C0 = w.base * CFrame.Angles(-w.a, 0, 0)
			end
			for i, b in ipairs(t.beacons) do
				local on = math.sin((now + t.phase) * 9 + i * math.pi) > 0
				b.Transparency = on and 0 or 0.55
				local l = b:FindFirstChildOfClass("PointLight")
				if l then
					l.Brightness = on and 1.4 or 0
				end
			end
		end
		local moving = math.clamp(math.abs(t.speed) / 30, 0, 1)
		for _, e in ipairs(t.smoke) do
			e.Rate = 4 + moving * 14
		end
		if t.sound then
			t.sound.Volume = (0.12 + 0.16 * moving) * (near and 1 or 0)
			t.sound.PlaybackSpeed = 0.42 + 0.3 * moving
		end
	end
end

function VehicleFx._tracked()
	return tracked
end

function VehicleFx.Start()
	for _, m in ipairs(CollectionService:GetTagged("Vehicle")) do
		task.spawn(add, m)
	end
	CollectionService:GetInstanceAddedSignal("Vehicle"):Connect(function(m)
		task.spawn(add, m)
	end)
	CollectionService:GetInstanceRemovedSignal("Vehicle"):Connect(remove)
	RunService.Heartbeat:Connect(function(dt)
		VehicleFx._step(dt, os.clock())
	end)
end

return VehicleFx
