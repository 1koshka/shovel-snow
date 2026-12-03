-- Облачный тест: питомцы ходят за персонажем. Клиентский модуль Pets
-- запускается на сервере с настоящими R15/R6 персонажами и «кадрами»
-- по 1/60 секунды (в облаке нет игрока и камеры).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local Pets = require(client:WaitForChild("Pets"))

local DT = 1 / 60
local clock = 0
local function run(entry, seconds, camPos, onFrame)
	for _ = 1, math.floor(seconds / DT + 0.5) do
		clock += DT
		if onFrame then
			onFrame()
		end
		Pets._Step(DT, camPos(), clock)
	end
end

local function minY(model)
	local cf, size = model:GetBoundingBox()
	return cf.Position.Y - size.Y / 2
end

local function testRig(rigType)
	local name = rigType.Name
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), rigType)
	end)
	check(name .. ": персонаж создан", ok and rig ~= nil, rig)
	if not ok then
		return
	end
	local root = rig:WaitForChild("HumanoidRootPart")
	root.Anchored = true
	rig.Parent = workspace
	local start = Vector3.new(500, 0, 500) -- подальше от карты
	rig:PivotTo(CFrame.new(start + Vector3.new(0, 10, 0)))
	-- ставим ноги на y = 0
	rig:PivotTo(rig:GetPivot() - Vector3.new(0, minY(rig), 0))
	local feet = minY(rig)

	local ids = "Reindeer,Bear,Snowman"
	local key = {}
	local entry = Pets._TrackFake(key, rig, ids)
	check(name .. ": 3 модели питомцев", #entry.models == 3, #entry.models)
	local cam = function()
		return root.Position + Vector3.new(0, 10, 20)
	end

	run(entry, 2, cam)
	for i, m in ipairs(entry.models) do
		local pet = m.model
		local rel = root.CFrame:PointToObjectSpace(pet:GetPivot().Position)
		check(string.format("%s: питомец %d за спиной", name, i), rel.Z > 1.5, tostring(rel))
		local flat = Vector3.new(rel.X, 0, rel.Z).Magnitude
		check(string.format("%s: питомец %d рядом, но не в игроке", name, i), flat > 2 and flat < 7, flat)
		local gap = minY(pet) - feet
		check(string.format("%s: питомец %d стоит на земле", name, i), gap > -0.15 and gap < 0.3,
			string.format("%.2f", gap))
	end
	for i = 1, 3 do
		for j = i + 1, 3 do
			local a = entry.models[i].model:GetPivot().Position
			local b = entry.models[j].model:GetPivot().Position
			check(string.format("%s: питомцы %d и %d не слиплись", name, i, j), (a - b).Magnitude > 2,
				(a - b).Magnitude)
		end
	end

	-- Игрок бежит 3 секунды со скоростью 16
	local dir = Vector3.new(1, 0, 0)
	run(entry, 3, cam, function()
		rig:PivotTo(CFrame.lookAt(root.Position + dir * 16 * DT, root.Position + dir * 17 * DT)
			* CFrame.new(0, 0, 0))
	end)
	local maxLag = 0
	for _, m in ipairs(entry.models) do
		maxLag = math.max(maxLag, (Vector3.new(m.model:GetPivot().X, 0, m.model:GetPivot().Z)
			- Vector3.new(root.Position.X, 0, root.Position.Z)).Magnitude)
	end
	check(name .. ": на бегу питомцы не отстают", maxLag < 10, string.format("%.1f", maxLag))
	local m1 = entry.models[1].model:GetPivot()
	check(name .. ": на бегу смотрят вперёд", m1.LookVector:Dot(dir) > 0.8, tostring(m1.LookVector))

	-- Телепорт
	rig:PivotTo(rig:GetPivot() + Vector3.new(0, 0, 150))
	run(entry, DT, cam)
	local far = (entry.models[1].model:GetPivot().Position - root.Position).Magnitude
	check(name .. ": после телепорта питомцы сразу рядом", far < 8, far)

	-- Камера далеко — питомцев не рисуем
	run(entry, DT, function()
		return root.Position + Vector3.new(0, 0, 1000)
	end)
	check(name .. ": далеко от камеры питомцы скрыты", entry.models[1].model.Parent == nil)
	run(entry, DT, cam)
	check(name .. ": вернулись, когда камера рядом", entry.models[1].model.Parent ~= nil)

	Pets._Untrack(key)
	rig:Destroy()
end

local ok, err = pcall(function()
	testRig(Enum.HumanoidRigType.R15)
	testRig(Enum.HumanoidRigType.R6)
	local key = {}
	local entry = Pets._TrackFake(key, nil, "")
	check("без питомцев моделей нет", #entry.models == 0)
	Pets._Step(DT, Vector3.zero, 1)
	check("без персонажа шаг не падает", true)
	Pets._Untrack(key)
	local entry2 = Pets._TrackFake({}, nil, "Owl,Unknown,Fox,Bear")
	check("неизвестный Id пропускается", #entry2.models == 3, #entry2.models)
end)
check("тест без ошибок", ok, err)
return results
