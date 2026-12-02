-- Облачный тест сервера: запускается tools/cloud_test.py в живом сервере
-- Roblox (Open Cloud Luau Execution). Игроков там нет, поэтому проверяем
-- мир и механику снега без них.

local LogService = game:GetService("LogService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")
local ServerScriptService = game:GetService("ServerScriptService")

local logs = {}
LogService.MessageOut:Connect(function(msg, kind)
	if kind == Enum.MessageType.MessageError or kind == Enum.MessageType.MessageWarning then
		table.insert(logs, tostring(kind.Name) .. ": " .. msg)
	end
end)

local results = { passed = {}, failed = {}, logs = logs }
local function check(name, ok, detail)
	if ok then
		table.insert(results.passed, name)
	else
		table.insert(results.failed, name .. (detail and (" — " .. tostring(detail)) or ""))
	end
end
local function test(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		check(name, false, err)
	end
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local deps
test("сервер запускается", function()
	deps = require(server:WaitForChild("Main")).Start()
	check("сервер запускается", deps ~= nil)
end)
if not deps then
	return results
end
local SnowService, ToolService = deps.SnowService, deps.ToolService

test("мир построен", function()
	check("Remotes в ReplicatedStorage", ReplicatedStorage:FindFirstChild("Remotes") ~= nil)
	local zones = workspace:FindFirstChild("Zones")
	check("все участки созданы", zones and #zones:GetChildren() == #Config.Zones, zones and #zones:GetChildren())
	local expectedCells = 0
	for _, z in ipairs(Config.Zones) do
		expectedCells += math.floor(z.Size.X / z.CellSize) * math.floor(z.Size.Y / z.CellSize)
	end
	local cells = 0
	for _, d in ipairs(zones:GetDescendants()) do
		if d:IsA("BasePart") and d.Name == "Snow" and d.Parent.Name == "Snow" then
			cells += 1
		end
	end
	check("клетки снега", cells == expectedCells, cells .. " из " .. expectedCells)
	check("точки сдачи (контейнеры + грузовик)",
		#CollectionService:GetTagged("SellPoint") == #Config.Zones + 1, #CollectionService:GetTagged("SellPoint"))
	check("прилавок магазина", #CollectionService:GetTagged("ShopPoint") == 1)
	local gates = 0
	for _, d in ipairs(zones:GetDescendants()) do
		if d:IsA("ProximityPrompt") and d.Name == "UnlockPrompt" then
			gates += 1
		end
	end
	local paid = 0
	for _, z in ipairs(Config.Zones) do
		if z.Price > 0 then
			paid += 1
		end
	end
	check("ворота платных участков", gates == paid, gates)
	check("спавн", workspace:FindFirstChild("Map") and workspace.Map:FindFirstChild("Spawn") ~= nil)
	check("доска рекордов недели", workspace.Map:FindFirstChild("Leaderboard_Week") ~= nil)
	check("доска рекордов за всё время", workspace.Map:FindFirstChild("Leaderboard_AllTime") ~= nil)
	-- Доски ни во что не врезаются (кроме земли и дороги)
	for _, name in ipairs({ "Leaderboard_Week", "Leaderboard_AllTime" }) do
		local m = workspace.Map[name]
		local cf, size = m:GetBoundingBox()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { m }
		local hits = {}
		for _, p in ipairs(workspace:GetPartBoundsInBox(cf, size + Vector3.new(1, 0, 1), params)) do
			if p.Name ~= "Ground" and p.Name ~= "Road" then
				table.insert(hits, p:GetFullName())
			end
		end
		check(name .. " стоит свободно", #hits == 0, table.concat(hits, ", "))
	end
end)

test("инструменты", function()
	for _, cfg in ipairs(Config.Tools) do
		local tool = ToolService.MakeTool(cfg.Id)
		check("модель " .. cfg.Id, tool and tool:IsA("Tool") and tool:FindFirstChild("Handle") ~= nil
			and tool:GetAttribute("ToolId") == cfg.Id)
		if cfg.Kind == "Blow" then
			check("сопло " .. cfg.Id, tool:FindFirstChild("Muzzle", true) ~= nil)
		end
		tool:Destroy()
	end
end)

test("лопата снимает снег", function()
	local cfg = Config.Zones[1]
	local zone = SnowService.GetZone(cfg.Id)
	local pos = cfg.Center
	local before = SnowService.DepthAt(pos)
	local vol = SnowService.Scoop(zone, pos, 1.6, 0.6, 40, nil)
	check("объём > 0", vol > 0, vol)
	check("снега стало меньше", SnowService.DepthAt(pos) < before)
	local capped = SnowService.Scoop(zone, pos + Vector3.new(4, 0, 4), 3, 5, 0.5, nil)
	check("не больше места в ведре", capped <= 0.5 + 1e-6, capped)
end)

test("снегоуборщик и сугробы", function()
	local cfg = Config.Zones[1]
	local zone = SnowService.GetZone(cfg.Id)
	local origin = cfg.Center + Vector3.new(0, 0, -10)
	local vol = SnowService.Blow(zone, origin, Vector3.new(0, 0, 1), 6, 2.5, 0.25, nil)
	check("выдул снег", vol > 0, vol)
	local spot = cfg.Center + Vector3.new(-6, 0, 12)
	local d0 = SnowService.DepthAt(spot)
	SnowService.Deposit(zone, spot, 5)
	check("сугроб вырос", SnowService.DepthAt(spot) > d0)
	check("сугроб не выше предела", SnowService.DepthAt(spot) <= Config.MaxPileDepth + 1e-6)
end)

test("бонус за очищенный участок", function()
	local cfg = Config.Zones[1]
	local zone = SnowService.GetZone(cfg.Id)
	local fired = false
	SnowService.OnZoneCleared(function(z)
		if z == zone then
			fired = true
		end
	end)
	task.wait(1) -- дать участку «испачкаться» (rearm)
	local minX, minZ = cfg.Center.X - cfg.Size.X / 2, cfg.Center.Z - cfg.Size.Y / 2
	for x = minX, minX + cfg.Size.X, 1 do
		for z = minZ, minZ + cfg.Size.Y, 1 do
			SnowService.Scoop(zone, Vector3.new(x, 0, z), 1.5, 100, 1e9, nil)
		end
	end
	check("участок чистый", SnowService.Clean(zone) >= Config.ZoneCompleteRatio, SnowService.Clean(zone))
	local t = 0
	while not fired and t < 3 do
		t += task.wait(0.25)
	end
	check("сработал бонус", fired)
	local folder = workspace.Zones[cfg.Id]
	check("атрибут Clean обновился", (folder:GetAttribute("Clean") or 0) >= Config.ZoneCompleteRatio,
		folder:GetAttribute("Clean"))
	check("отдых после уборки", (folder:GetAttribute("RestUntil") or 0) > workspace:GetServerTimeNow())
end)

test("снегопад идёт, но не на отдыхающем участке", function()
	local function total(zone)
		local s = 0
		for i = 1, zone.n do
			s += zone.depth[i]
		end
		return s
	end
	local busy = SnowService.GetZone(Config.Zones[#Config.Zones].Id) -- его не трогали
	local resting = SnowService.GetZone(Config.Zones[1].Id) -- только что очищен
	local a, r = total(busy), total(resting)
	SnowService.SetBlizzard(true)
	task.wait(2.5)
	SnowService.SetBlizzard(false)
	check("снега прибавилось", total(busy) > a, string.format("%.3f -> %.3f", a, total(busy)))
	check("на отдыхе снег не идёт", math.abs(total(resting) - r) < 1e-6,
		string.format("%.3f -> %.3f", r, total(resting)))
end)

test("конфиг", function()
	for _, u in ipairs(Config.Upgrades) do
		local prev = 0
		for l = 0, u.MaxLevel - 1 do
			local c = u.Cost(l)
			check("цена растёт " .. u.Id .. " ур." .. l, c > prev, c)
			prev = c
		end
	end
	for _, z in ipairs(Config.Zones) do
		check("размер делится на клетку " .. z.Id,
			z.Size.X % z.CellSize == 0 and z.Size.Y % z.CellSize == 0)
	end
end)

task.wait(0.5)
return results
