-- Облачный тест: рюкзак для снега висит на спине у R15/R6 персонажа,
-- растёт с вместимостью и показывает снег, когда он есть.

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
local Backpacks = require(client:WaitForChild("Backpacks"))

check("масштаб в начале — 1", math.abs(Backpacks.ScaleFor(Config.BaseCapacity) - 1) < 1e-6)
local maxCap = Config.Capacity(10)
check("на максимуме ведра рюкзак больше", Backpacks.ScaleFor(maxCap) > 1.5, Backpacks.ScaleFor(maxCap))
check("масштаб не растёт бесконечно", Backpacks.ScaleFor(maxCap * 10) <= 1.6 + 1e-6)

local function testRig(rigType)
	local name = rigType.Name
	local ok, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), rigType)
	end)
	check(name .. ": персонаж создан", ok and rig ~= nil, rig)
	if not ok then
		return
	end
	rig:WaitForChild("HumanoidRootPart").Anchored = true
	rig.Parent = workspace
	rig:PivotTo(CFrame.new(600, 5, 600) * CFrame.Angles(0, math.rad(37), 0))
	local torso = rig:FindFirstChild("UpperTorso") or rig:FindFirstChild("Torso")
	local load, cap = 0, Config.BaseCapacity
	local key = {}
	local e = Backpacks._Track(key, function()
		return rig
	end, function()
		return load
	end, function()
		return cap
	end)
	for _ = 1, 30 do
		Backpacks._Step(1 / 60, rig:GetPivot().Position)
	end
	local body = e.model:FindFirstChild("Body")
	check(name .. ": рюкзак появился", e.model.Parent ~= nil and body ~= nil)
	local rel = torso.CFrame:PointToObjectSpace(body.Position)
	check(name .. ": рюкзак за спиной (сзади торса)", rel.Z > torso.Size.Z / 2, rel)
	check(name .. ": рюкзак по центру спины", math.abs(rel.X) < 0.1 and math.abs(rel.Y) < 0.6, rel)
	local snow = e.model:FindFirstChild("Snow")
	check(name .. ": пустой — снега не видно", snow.Transparency == 1)
	local small = body.Size
	local count = body:FindFirstChild("Count")
	check(name .. ": число на спинке рюкзака", count and count:IsA("SurfaceGui") and count.Face == Enum.NormalId.Back
		and count.Text.Text == string.format("0/%d", cap), count and count.Text.Text)
	-- спинка с числом смотрит назад, от персонажа
	local back = body.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 1))
	check(name .. ": число смотрит назад", back:Dot(torso.CFrame:VectorToWorldSpace(Vector3.new(0, 0, 1))) > 0.9)
	load, cap = maxCap, maxCap
	for _ = 1, 40 do
		Backpacks._Step(1 / 60, rig:GetPivot().Position)
	end
	check(name .. ": полный — снег виден сверху", snow.Transparency == 0
		and snow.Position.Y > body.Position.Y + body.Size.Y / 2 - 0.2, snow.Position.Y - body.Position.Y)
	check(name .. ": с большим ведром рюкзак больше", body.Size.Y > small.Y * 1.4, body.Size.Y / small.Y)
	check(name .. ": полный рюкзак — число красное", count.Text.Text == string.format("%d/%d", maxCap, maxCap)
		and count.Text.TextColor3.G < 0.6, count.Text.Text)
	local mouth = Backpacks.MouthOf and e.snow.Position
	check(name .. ": есть точка, откуда вылетает снег", mouth ~= nil)
	-- двигается вместе с персонажем
	rig:PivotTo(rig:GetPivot() + Vector3.new(10, 0, 0))
	Backpacks._Step(1 / 60, rig:GetPivot().Position)
	local rel2 = torso.CFrame:PointToObjectSpace(body.Position)
	check(name .. ": рюкзак двигается вместе с персонажем", (rel2 - torso.CFrame:PointToObjectSpace(body.Position)).Magnitude < 1e-3
		and rel2.Z > torso.Size.Z / 2)
	Backpacks._Untrack(key)
	check(name .. ": убран, когда игрок ушёл", e.model.Parent == nil)
	rig:Destroy()
end

local ok, err = pcall(function()
	testRig(Enum.HumanoidRigType.R15)
	testRig(Enum.HumanoidRigType.R6)
end)
check("тест без ошибок", ok, err)
return results
