-- Облачный тест обучения новичка: порядок целей, награды, тихий пропуск
-- для старых игроков, цели луча указывают на существующие места.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(server:WaitForChild("DataService"))
local Tutorial = require(server:WaitForChild("TutorialService"))

local ok, err = pcall(function()
	local steps = Config.Tutorial
	for i, s in ipairs(steps) do
		local kind, arg = s.Target:match("^(%w+):?(%w*)$")
		local valid = kind == "Sell" or kind == "Shop"
			or ((kind == "Zone" or kind == "Gate") and Config.GetZone(arg) ~= nil)
		check(string.format("цель %d: луч ведёт в понятное место (%s)", i, s.Target), valid)
		if kind == "Gate" then
			check(string.format("цель %d: у участка %s есть ворота (он платный)", i, arg), Config.GetZone(arg).Price > 0)
		end
	end

	-- Новичок
	local d = DataService._DefaultData()
	check("новичок начинает с цели 1", d.Tutorial == 1)
	local ev = Tutorial.Check(d, {}, false)
	check("пока ничего не сделал — ничего не происходит", #ev == 0 and d.Tutorial == 1 and d.Coins == 0)
	ev = Tutorial.Check(d, { Full = true }, false)
	check("полное ведро → цель 2 и награда", d.Tutorial == 2 and d.Coins == steps[1].Reward and #ev == 1,
		d.Tutorial .. "/" .. d.Coins)
	ev = Tutorial.Check(d, { Full = true }, false)
	check("повторно награда не даётся", #ev == 0 and d.Coins == steps[1].Reward)
	d.Stats.Sold = 5
	Tutorial.Check(d, { Full = true }, false)
	check("сдал снег → цель 3", d.Tutorial == 3)
	-- Купил всё сразу (например, накопил): цели проходятся подряд
	d.Tools.WideShovel = true
	d.Zones.Backyard = true
	d.Tools.Blower = true
	local before = d.Coins
	ev = Tutorial.Check(d, {}, false)
	local expect = steps[3].Reward + steps[4].Reward + steps[5].Reward
	check("несколько целей подряд", d.Tutorial == #steps + 1 and d.Coins - before == expect, d.Coins - before)
	check("в конце «Обучение пройдено»", ev[#ev] and ev[#ev].Text:find("пройдено") ~= nil)
	check("после конца ничего не меняется", #Tutorial.Check(d, { Full = true }, false) == 0)
	local total = 0
	for _, s in ipairs(steps) do
		total += s.Reward
	end
	check("награды за обучение скромные (< 1000)", total < 1000, total)

	-- Порядок важен: снегоуборщик без лопаты не засчитывается раньше времени
	local d2 = DataService._DefaultData()
	d2.Tools.Blower = true
	Tutorial.Check(d2, {}, false)
	check("цели идут по порядку", d2.Tutorial == 1)

	-- Старый игрок: всё сделано, проходит тихо
	local old = DataService._Reconcile({ Coins = 777, Stats = { Sold = 100 }, Tools = { Shovel = true,
		WideShovel = true, Blower = true }, Zones = { Path = true, Backyard = true } })
	check("старое сохранение получает Tutorial = 1", old.Tutorial == 1)
	ev = Tutorial.Check(old, {}, true)
	check("старый игрок проходит обучение молча и без монет", old.Tutorial == #steps + 1 and old.Coins == 777
		and #ev == 0)
end)
check("тест без ошибок", ok, err)
return results
