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
	check("Remote настроек (музыка/звуки)", deps.Remotes.SetSetting ~= nil
		and deps.Remotes.SetSetting:IsA("RemoteEvent"))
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
	check("точки сдачи (контейнеры + грузовик + снеговик)",
		#CollectionService:GetTagged("SellPoint") == #Config.Zones + 3, #CollectionService:GetTagged("SellPoint"))
	local snowman = workspace:FindFirstChild("SellSnowman", true)
	check("снеговик-приёмщик стоит", snowman ~= nil and CollectionService:HasTag(snowman, "SnowmanSeller"))
	if snowman then
		local mouth = snowman.PrimaryPart and snowman.PrimaryPart:FindFirstChild("Mouth")
		local hole = snowman:FindFirstChild("MouthHole")
		check("у снеговика есть рот, куда летит снег", mouth ~= nil and hole ~= nil
			and (mouth.WorldPosition - hole.Position).Magnitude < 0.5,
			mouth and hole and (mouth.WorldPosition - hole.Position).Magnitude)
		local sp = snowman.PrimaryPart
		local face = sp and (hole.Position - sp.Position)
		check("снеговик смотрит на дорогу (лицом к x = 0)", face ~= nil and face.X < -1, face)
		local pp = sp and sp:FindFirstChildOfClass("ProximityPrompt")
		check("у снеговика кнопка «Сдать снег»", pp ~= nil and pp.ActionText == "Сдать снег")
	end
	check("прилавок магазина", #CollectionService:GetTagged("ShopPoint") == 1)
	check("прилавок питомцев", #CollectionService:GetTagged("PetShopPoint") == 1)
	for i, step in ipairs(Config.Tutorial) do
		local kind, arg = step.Target:match("^(%w+):?(%w*)$")
		if kind == "Gate" then
			local folder = zones:FindFirstChild(arg)
			check("цель обучения " .. i .. ": ворота найдены", folder ~= nil and folder:FindFirstChild("Gate", true) ~= nil)
		end
	end
	for _, stallName in ipairs({ "PetShop", "SellSnowman" }) do
	local petShop = workspace:FindFirstChild(stallName, true)
	if petShop then
		local cf, size = petShop:GetBoundingBox()
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { petShop }
		local hits = {}
		for _, part in ipairs(workspace:GetPartBoundsInBox(cf, size + Vector3.new(2, 0, 2), params)) do
			if part.Name ~= "Ground" and part.Name ~= "Road" then
				table.insert(hits, part:GetFullName())
			end
		end
		check(stallName .. " стоит свободно", #hits == 0, table.concat(hits, ", "))
	end
	end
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

test("участки ни во что не врезаются", function()
	local zonesFolder = workspace.Zones
	for i, a in ipairs(Config.Zones) do
		for j = i + 1, #Config.Zones do
			local b = Config.Zones[j]
			local sepX = math.abs(a.Center.X - b.Center.X) - (a.Size.X + b.Size.X) / 2
			local sepZ = math.abs(a.Center.Z - b.Center.Z) - (a.Size.Y + b.Size.Y) / 2
			check("участки " .. a.Id .. " и " .. b.Id .. " не пересекаются", sepX >= 6 or sepZ >= 6,
				string.format("зазор %.0f/%.0f", sepX, sepZ))
		end
		-- над участком и у его входа (табличка, контейнер) нет чужих деталей
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { zonesFolder }
		local cf = CFrame.new(a.Center.X, 10.5, a.Center.Z)
		local size = Vector3.new(a.Size.X - 1, 20, a.Size.Y - 1)
		local hits = {}
		for _, part in ipairs(workspace:GetPartBoundsInBox(cf, size, params)) do
			if part.Name ~= "Ground" and part.Name ~= "Road" and not part:IsDescendantOf(workspace.Terrain) then
				hits[part.Parent and part.Parent.Name or part.Name] = true
			end
		end
		local list = {}
		for name in pairs(hits) do
			table.insert(list, name)
		end
		check("участок " .. a.Id .. " свободен", #list == 0, table.concat(list, ", "))
		-- контейнер для снега у входа ни во что не врезается
		local bin = zonesFolder[a.Id]:FindFirstChild("Bin", true)
		local binHits = {}
		if bin then
			local p2 = OverlapParams.new()
			p2.FilterType = Enum.RaycastFilterType.Exclude
			p2.FilterDescendantsInstances = { bin.Parent }
			for _, part in ipairs(workspace:GetPartsInPart(bin, p2)) do
				if part.Name ~= "Ground" and part.Name ~= "Road" then
					table.insert(binHits, part:GetFullName())
				end
			end
		end
		check("контейнер " .. a.Id .. " стоит свободно", bin ~= nil and #binHits == 0, table.concat(binHits, ", "))
	end
end)

test("инструменты", function()
	for _, cfg in ipairs(Config.Tools) do
		local tool = ToolService.MakeTool(cfg.Id)
		-- техника — без ручки (машина приваривается к персонажу)
		local needHandle = cfg.Kind ~= "Plow"
		check("модель " .. cfg.Id, tool and tool:IsA("Tool") and (tool:FindFirstChild("Handle") ~= nil) == needHandle
			and tool.RequiresHandle == needHandle and tool:GetAttribute("ToolId") == cfg.Id)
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
test("снегопад не пачкает расчищенное, пока на участке работают", function()
	local Config = require(game:GetService("ReplicatedStorage").Shared.Config)
	local zone = SnowService.GetZone("Stadium")
	-- половина клеток чистая, половина снежная
	local depth0 = {}
	for i = 1, zone.n do
		depth0[i] = zone.depth[i]
	end
	local function setAll(fn)
		for i = 1, zone.n do
			local d = fn(i)
			local old = zone.depth[i]
			zone.depth[i] = d
			if (old > Config.DirtyDepth) ~= (d > Config.DirtyDepth) then
				zone.dirty += (d > Config.DirtyDepth) and 1 or -1
			end
		end
	end
	setAll(function(i)
		return i % 2 == 0 and 0 or 1
	end)
	zone.restUntil = 0
	zone.lastWork = os.clock()
	local dirty0 = zone.dirty
	for _ = 1, 30 do
		SnowService._snowfallTick(1)
	end
	check("в работе: чистых клеток не меньше", zone.dirty == dirty0, string.format("%d -> %d", dirty0, zone.dirty))
	zone.lastWork = nil
	for _ = 1, 30 do
		SnowService._snowfallTick(1)
	end
	check("без работы снег снова падает везде", zone.dirty > dirty0, string.format("%d -> %d", dirty0, zone.dirty))
	setAll(function(i)
		return depth0[i]
	end)
end)

test("подарки с неба", function()
	local Gift = deps.GiftService
	check("сервис подарков запущен", Gift ~= nil)
	-- место у остановки автобуса в городе: ровно, не на участке
	local around = Vector3.new(20, 0, -10)
	local found, bad = 0, 0
	for _ = 1, 12 do
		local spot = Gift.FindSpot(around, Config.Gifts.MinDist, Config.Gifts.MaxDist)
		if spot then
			found += 1
			for _, z in ipairs(Config.Zones) do
				if math.abs(spot.X - z.Center.X) < z.Size.X / 2 and math.abs(spot.Z - z.Center.Z) < z.Size.Y / 2 then
					bad += 1
				end
			end
			if math.abs(spot.Y) > 3 then
				bad += 1
			end
		end
	end
	check("находится место для подарка", found >= 10, found)
	check("подарок не падает на участки со снегом и в ямы", bad == 0, bad)

	local spot = Gift.FindSpot(around, Config.Gifts.MinDist, Config.Gifts.MaxDist)
	local model = Gift.Spawn(spot, 0.3)
	local box = model.PrimaryPart
	check("подарок появился высоко в небе", box.Position.Y > spot.Y + 30, box.Position.Y)
	check("есть парашют", model:FindFirstChild("Canopy") ~= nil)
	local prompt = box:FindFirstChild("OpenPrompt")
	check("пока падает, открыть нельзя", prompt and prompt.Enabled == false)
	local beacon = box:FindFirstChild("Beacon")
	check("значок над подарком виден сквозь дома", beacon and beacon.AlwaysOnTop and beacon.MaxDistance >= 300)
	task.wait(0.8)
	check("подарок приземлился", math.abs(box.Position.Y - box.Size.Y / 2 - spot.Y) < 0.2, box.Position.Y - spot.Y)
	check("парашют убран после приземления", model:FindFirstChild("Canopy") == nil)
	check("после приземления можно открыть", prompt.Enabled == true)
	check("бант и лента на месте", model:FindFirstChild("RibbonA") ~= nil and (model:FindFirstChild("RibbonA").Position - box.Position).Magnitude < 1)

	local DataService = deps.DataService
	local fake = Instance.new("Folder")
	fake.Name = "GiftFake"
	local d = DataService._DefaultData()
	d.Daily.Freezes = Config.StreakFreezeMax -- чай уже полный, значит точно монеты
	DataService._SetProfile(fake, d)
	local kind, amount = Gift.Claim(fake, model)
	check("в подарке монеты", kind == "coins" and amount > 0 and d.Coins == amount, tostring(kind) .. " " .. tostring(amount))
	check("открытый подарок исчез", model.Parent == nil)
	check("второй раз не открыть", Gift.Claim(fake, model) == nil)

	-- с пустой чашкой иногда выпадает чай
	local teaSeen = false
	for _ = 1, 40 do
		local m = Gift.Spawn(spot, 0)
		d.Daily.Freezes = 0
		local k = Gift.Claim(fake, m)
		if k == "tea" then
			teaSeen = d.Daily.Freezes == 1
			break
		end
	end
	check("в подарке бывает тёплый чай", teaSeen)
	DataService._SetProfile(fake, nil)
	check("подарки не копятся", Gift.ActiveCount() == 0, Gift.ActiveCount())
end)

test("значки-маяки над местами", function()
	local client = game:GetService("StarterPlayer").StarterPlayerScripts:WaitForChild("Client")
	local Beacons = require(client:WaitForChild("Beacons"))
	local holder = Instance.new("Folder")
	holder.Parent = workspace
	Beacons.Start(holder)
	local items = Beacons._Items()
	local kinds = {}
	for _, e in pairs(items) do
		kinds[e.kind] = (kinds[e.kind] or 0) + 1
	end
	check("значки у магазина, питомцев, автобуса и сдачи", (kinds.ShopPoint or 0) >= 1 and (kinds.PetShopPoint or 0) >= 1
		and (kinds.BusDoor or 0) >= 1 and (kinds.SellPoint or 0) >= 2,
		string.format("%d %d %d %d", kinds.ShopPoint or 0, kinds.PetShopPoint or 0, kinds.BusDoor or 0, kinds.SellPoint or 0))
	local shop = CollectionService:GetTagged("ShopPoint")[1]
	local function shown(part)
		return items[part] and items[part].gui.Enabled
	end
	Beacons._Update(shop.Position + Vector3.new(0, 0, 8))
	check("у самого магазина значок прячется", not shown(shop))
	Beacons._Update(shop.Position + Vector3.new(0, 0, 100))
	check("издалека значок магазина виден", shown(shop))
	local sells = 0
	for part, e in pairs(items) do
		if e.kind == "SellPoint" and e.gui.Enabled then
			sells += 1
		end
	end
	check("из точек сдачи видна только ближайшая", sells == 1, sells)
	Beacons._Update(shop.Position + Vector3.new(0, 0, 100), true)
	sells = 0
	for part, e in pairs(items) do
		if e.kind == "SellPoint" and e.gui.Enabled then
			sells += 1
		end
	end
	check("с полным рюкзаком значок сдачи не дублирует луч", sells == 0, sells)
	holder:Destroy()
end)

return results
