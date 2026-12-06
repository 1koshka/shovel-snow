-- Облачный тест техники: модели, посадка водителя, сбор снега отвалом.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	if ok then
		table.insert(results.passed, name)
	else
		table.insert(results.failed, name .. (detail and (" — " .. tostring(detail)) or ""))
	end
end
local function test(name, fn)
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then
		check(name, false, err)
	end
end

local server = ServerScriptService:WaitForChild("Server")
local deps = require(server:WaitForChild("Main")).Start()
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Vehicles = require(server.Vehicles)
local ToolService, DataService, SnowService = deps.ToolService, deps.DataService, deps.SnowService

local plows = {}
for _, t in ipairs(Config.Tools) do
	if t.Kind == "Plow" then
		table.insert(plows, t)
	end
end
check("в магазине есть техника (2 машины)", #plows == 2, #plows)

for _, cfg in ipairs(plows) do
	test("модель " .. cfg.Id, function()
		check(cfg.Id .. ": все настройки", cfg.Model and cfg.Hopper and cfg.Speed and cfg.Reach and cfg.Radius
			and cfg.Amount and cfg.Cooldown and cfg.Price > 0)
		local m = Vehicles.Build(cfg.Model)
		check(cfg.Id .. ": модель строится", m ~= nil and m.PrimaryPart ~= nil)
		local parts, wheels, solid, anchored = 0, 0, 0, 0
		local minY, bladeZ, seatTop = math.huge, nil, nil
		for _, d in ipairs(m:GetDescendants()) do
			if d:IsA("BasePart") then
				parts += 1
				if d.CanCollide or not d.Massless then
					solid += 1
				end
				if d.Anchored then
					anchored += 1
				end
				if d.Name == "Wheel" then
					wheels += 1
					minY = math.min(minY, d.Position.Y - d.Size.Y / 2)
					check(cfg.Id .. ": колесо крутится на Weld", d:FindFirstChild("Spin") ~= nil)
				elseif d.Name == "Blade" then
					bladeZ = d.Position.Z
				elseif d.Name == "Seat" then
					seatTop = d.Position.Y + d.Size.Y / 2
				end
			end
		end
		check(cfg.Id .. ": детали без столкновений и массы", solid == 0, solid)
		check(cfg.Id .. ": ничего не закреплено", anchored == 0, anchored)
		check(cfg.Id .. ": не больше 800 деталей", parts <= 800, parts)
		check(cfg.Id .. ": минимум 4 колеса", wheels >= 4, wheels)
		check(cfg.Id .. ": колёса стоят на земле", math.abs(minY) < 0.15, minY)
		check(cfg.Id .. ": отвал впереди", bladeZ and bladeZ < -4, bladeZ)
		check(cfg.Id .. ": снег собирается у отвала",
			bladeZ and math.abs(cfg.Reach - -bladeZ) < cfg.Radius, bladeZ and (cfg.Reach .. " vs " .. -bladeZ))
		local driver = m:GetAttribute("Driver")
		check(cfg.Id .. ": водитель сидит на сиденье", seatTop and math.abs(driver - seatTop - 1.2) < 0.3,
			seatTop and (driver - seatTop))
		for i = 1, 3 do
			check(cfg.Id .. ": слой снега " .. i, m:FindFirstChild("LoadSnow" .. i) ~= nil)
		end
		check(cfg.Id .. ": маячок", m:FindFirstChild("Beacon", true) ~= nil)
		check(cfg.Id .. ": выхлоп с дымом", m:FindFirstChild("Exhaust", true) ~= nil
			and m:FindFirstChild("Smoke", true) ~= nil)
		Vehicles.ShowLoad(m, 0)
		check(cfg.Id .. ": пустой — снега не видно", m.LoadSnow1.Transparency == 1 and m.LoadSnow3.Transparency == 1)
		Vehicles.ShowLoad(m, 1)
		check(cfg.Id .. ": полный — весь снег виден", m.LoadSnow1.Transparency == 0 and m.LoadSnow3.Transparency == 0)
		m:Destroy()

		local tool = ToolService.MakeTool(cfg.Id)
		check(cfg.Id .. ": инструмент без ручки", tool and tool:IsA("Tool") and not tool.RequiresHandle
			and tool:FindFirstChild("Handle") == nil and tool:GetAttribute("Kind") == "Plow")
	end)
end

local function makeRig(pos)
	local rig = Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"),
		Enum.HumanoidRigType.R15)
	rig:PivotTo(CFrame.new(pos))
	rig.Parent = workspace
	return rig
end

test("посадка и высадка", function()
	local rig = makeRig(Vector3.new(400, 50, 400))
	local hum = rig:FindFirstChildOfClass("Humanoid")
	local hrp = rig.HumanoidRootPart
	hrp.Anchored = true
	local hip0, jump0 = hum.HipHeight, hum.JumpPower
	local stand = hum.HipHeight + hrp.Size.Y / 2
	local m = ToolService.MountVehicle(rig, "Snowplow")
	check("машина у персонажа", m and m.Parent == rig and rig:FindFirstChild("Vehicle") == m)
	check("машина приварена к персонажу", m and m.Root:FindFirstChild("VehicleWeld") ~= nil
		and m.Root.VehicleWeld.Part0 == hrp)
	local driver = m:GetAttribute("Driver")
	check("персонаж поднят на высоту сиденья", math.abs(hum.HipHeight - (hip0 + driver - stand)) < 0.01,
		hum.HipHeight)
	check("в машине не прыгают", hum.JumpPower == 0 and hum.JumpHeight == 0)
	check("метка Vehicle для эффектов", game:GetService("CollectionService"):HasTag(m, "Vehicle"))
	task.wait(0.2)
	local rootY = m.Root.Position.Y
	check("низ машины на земле под ногами", math.abs((hrp.Position.Y - driver) - rootY) < 0.05,
		hrp.Position.Y - rootY)
	-- повторная посадка не плодит машины
	ToolService.MountVehicle(rig, "Tractor")
	local count = 0
	for _, c in ipairs(rig:GetChildren()) do
		if c.Name == "Vehicle" then
			count += 1
		end
	end
	check("одна машина за раз", count == 1, count)
	ToolService.UnmountVehicle(rig)
	check("высадка: машины нет", rig:FindFirstChild("Vehicle") == nil)
	check("высадка: рост вернулся", math.abs(hum.HipHeight - hip0) < 0.01, hum.HipHeight)
	check("высадка: прыжок вернулся", hum.JumpPower == jump0)
	rig:Destroy()
end)

test("отвал собирает снег", function()
	local cfg = Config.GetTool("Tractor")
	-- середина Стадиона: далеко от точек сдачи (там техника сдала бы снег сама)
	local zoneCfg = Config.GetZone("Stadium")
	local zone = SnowService.GetZone("Stadium")
	local rig = makeRig(Vector3.new(zoneCfg.Center.X, 3, zoneCfg.Center.Z + 8))
	rig.HumanoidRootPart.Anchored = true
	local tool = ToolService.MakeTool("Tractor")
	tool.Parent = rig
	ToolService.MountVehicle(rig, cfg.Model)
	local attrs = {}
	local fake = {
		Character = rig,
		SetAttribute = function(_, k, v)
			attrs[k] = v
		end,
		FindFirstChildOfClass = function()
			return nil
		end,
		FindFirstChild = function()
			return nil
		end,
	}
	local data = DataService._DefaultData()
	data.Tools.Tractor = true
	data.Zones.Stadium = true
	DataService._SetProfile(fake, data)
	local st = { load = 0, loadValue = 0, lastUse = 0, lastFullNotice = 0, blowCoins = 0 }
	ToolService._SetState(fake, st)
	local before = SnowService.ZoneCleanRatio and SnowService.ZoneCleanRatio(zone) or nil
	local got = 0
	local now = os.clock() + 100
	for i = 1, 6 do
		got += ToolService.PlowStep(fake, now + i * cfg.Cooldown * 1.01)
	end
	check("техника набрала снег сама", got > 0 and st.load > 0, got)
	check("в бункер влезает больше рюкзака", attrs.Capacity == Config.Capacity(0) * cfg.Hopper, attrs.Capacity)
	check("снег в отвале виден", rig.Vehicle.LoadSnow1.Transparency == 0)
	-- чаще Cooldown не работает
	local again = ToolService.PlowStep(fake, now + 6 * cfg.Cooldown * 1.01 + 0.01)
	check("не чаще перезарядки", again == 0, again)
	-- без купленной техники не работает
	data.Tools.Tractor = nil
	check("без покупки не собирает", ToolService.PlowStep(fake, now + 100) == 0)
	ToolService._SetState(fake, nil)
	DataService._SetProfile(fake, nil)
	rig:Destroy()
	if before then
		table.insert(results.logs, "clean before " .. tostring(before))
	end
end)

test("клиентские эффекты техники", function()
	local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
	local Fx = require(client.VehicleFx)
	Fx.Start()
	local m = Vehicles.Build("Tractor")
	local cam = workspace.CurrentCamera
	m:PivotTo(CFrame.new((cam and cam.CFrame.Position or Vector3.zero) + Vector3.new(0, 0, -20)))
	for _, d in ipairs(m:GetDescendants()) do
		if d:IsA("BasePart") then
			d.Anchored = d.Name == "Root"
		end
	end
	m.Parent = workspace
	game:GetService("CollectionService"):AddTag(m, "Vehicle")
	task.wait(0.3)
	local t = Fx._tracked()[m]
	check("эффекты нашли машину", t ~= nil)
	if not t then
		return
	end
	check("эффекты нашли колёса", #t.wheels >= 4, #t.wheels)
	local c0 = t.wheels[1].weld.C0
	local now = os.clock()
	Fx._step(1 / 30, now)
	for i = 1, 10 do
		m.Root.CFrame = m.Root.CFrame * CFrame.new(0, 0, -0.8)
		Fx._step(1 / 30, now + i / 30)
	end
	check("на ходу колёса крутятся", (t.wheels[1].weld.C0.LookVector - c0.LookVector).Magnitude > 0.05)
	check("на ходу скорость растёт", t.speed > 5, t.speed)
	check("мотор звучит", t.sound ~= nil)
	m:Destroy()
	task.wait(0.1)
	Fx._step(1 / 30, now + 1)
	check("убранная машина забыта", Fx._tracked()[m] == nil)
end)

return results
