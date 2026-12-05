-- Облачный тест мира: декор загрузился, рельеф ровный там, где игра,
-- дома смотрят дверями к дороге, мир строится быстро.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	if ok then
		table.insert(results.passed, name)
	else
		table.insert(results.failed, name .. (detail and (" — " .. tostring(detail)) or ""))
	end
end
local function log(s)
	table.insert(results.logs, s)
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local t0 = os.clock()
local ok, err = pcall(function()
	require(server:WaitForChild("Main")).Start()
end)
local buildTime = os.clock() - t0
check("сервер запускается", ok, err)
if not ok then
	return results
end
log(string.format("мир построен за %.2f с", buildTime))
check("мир строится быстрее 8 с", buildTime < 8, buildTime)

local Props = require(server.Props)
local Decor = require(server.Decor)
check("3D-декор загрузился", Props.Has("PineA") and Props.Has("DriftA") and Props.Has("RockA"))

local parts, meshes = 0, 0
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") then
		parts += 1
		if d:IsA("MeshPart") then
			meshes += 1
		end
	end
end
log(string.format("деталей %d, из них мешей %d", parts, meshes))
check("деталей не слишком много", parts < 14000, parts)
check("ёлки стоят", meshes > 300, meshes)

-- рельеф: ровно на нуле у спавна, на дорогах и участках
task.wait(1)
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
local function terrainY(x, z)
	local hit = workspace:Raycast(Vector3.new(x, 200, z), Vector3.new(0, -400, 0), params)
	return hit and hit.Position.Y
end
for _, p in ipairs({ { 0, 10 }, { 0, -14 }, { 120, -14 }, { -240, -14 }, { 20, 30 } }) do
	local y = terrainY(p[1], p[2])
	check(string.format("земля ровная в (%d, %d)", p[1], p[2]), y and math.abs(y) < 0.3, y)
end
for _, cfg in ipairs(Config.Zones) do
	local half = Vector3.new(cfg.Size.X / 2, 0, cfg.Size.Y / 2)
	local worst = 0
	for _, k in ipairs({ { 0, 0 }, { -1, -1 }, { 1, -1 }, { -1, 1 }, { 1, 1 } }) do
		local x = cfg.Center.X + k[1] * (half.X + 4)
		local z = cfg.Center.Z + k[2] * (half.Z + 4)
		worst = math.max(worst, math.abs(terrainY(x, z) or 99), Decor.GroundY(x, z))
	end
	check("участок " .. cfg.Id .. " на ровной земле", worst < 0.3, worst)
end
local hill = terrainY(420, -14)
check("за краем карты холмы", hill and hill > 8, hill)
check("высота по формуле совпадает с рельефом", hill and math.abs(Decor.GroundY(420, -14) - hill) < 3,
	string.format("%.1f / %.1f", Decor.GroundY(420, -14), hill or -1))

-- дома: дверь ближе к дороге (z = -14), чем середина дома
local houses = workspace.Map:FindFirstChild("Houses")
check("дома построены", houses and #houses:GetChildren() >= 8)
for _, h in ipairs(houses and houses:GetChildren() or {}) do
	local door = h:FindFirstChild("Door")
	local walls = h:FindFirstChild("Walls")
	if door and walls then
		local toRoad = function(p)
			-- дома у площади смотрят к оси x = 0, остальные — к главной дороге
			if math.abs(p.Z - 86) < 20 and math.abs(p.X) < 80 then
				return math.abs(p.X)
			end
			return math.abs(p.Z + 14)
		end
		check("дверь дома у " .. tostring(math.floor(walls.Position.X)) .. "," .. tostring(math.floor(walls.Position.Z))
			.. " смотрит к дороге", toRoad(door.Position) < toRoad(walls.Position))
	end
	check("у дома есть дым из трубы", h:FindFirstChild("Smoke", true) ~= nil)
end

-- барьер участка: ледяные глыбы помнят свою прозрачность
local barrier = workspace.Zones:FindFirstChild("Backyard") and workspace.Zones.Backyard:FindFirstChild("Barrier")
local ice, marked = 0, 0
for _, p in ipairs(barrier and barrier:GetDescendants() or {}) do
	if p:IsA("BasePart") then
		ice += 1
		if p:GetAttribute("LockedT") ~= nil then
			marked += 1
		end
	end
end
check("ограда участка из льда", ice > 20, ice)
check("у всех деталей ограды есть LockedT", ice == marked, marked .. "/" .. ice)
check("ёлка на площади", workspace.Map:FindFirstChild("ChristmasTree") ~= nil)

return results
