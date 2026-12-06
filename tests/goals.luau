-- Облачный тест целей (GoalsService): награда за вход, серия, задания дня,
-- бонус за все задания, достижения. Работает с таблицами данных, без игроков.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Goals = require(server:WaitForChild("GoalsService"))
local DataService = require(server:WaitForChild("DataService"))

local DAY = 86400
local T0 = 1800000000 -- фиксированное «сегодня»

local function fresh()
	return DataService._DefaultData()
end

local ok, err = pcall(function()
	-- Первый вход
	local d = fresh()
	local ev = Goals.CheckDay(d, T0)
	check("награда за первый вход", d.Coins == Config.DailyRewards[1] and #ev >= 1, d.Coins)
	check("серия = 1", d.Daily.Streak == 1)
	check("заданий " .. Config.TasksPerDay, #d.Daily.Tasks == Config.TasksPerDay, #d.Daily.Tasks)
	local noBlow = true
	for _, t in ipairs(d.Daily.Tasks) do
		noBlow = noBlow and t.Id ~= "Blow"
	end
	check("без снегоуборщика нет задания на выдувание", noBlow)
	check("повторный вход в тот же день ничего не даёт", #Goals.CheckDay(d, T0 + 3600) == 0 and d.Coins == Config.DailyRewards[1])

	-- Серия
	Goals.CheckDay(d, T0 + DAY)
	check("второй день подряд: серия 2", d.Daily.Streak == 2)
	check("награда дня 2", d.Coins == Config.DailyRewards[1] + Config.DailyRewards[2], d.Coins)
	check("с начала есть одна чашка тёплого чая", d.Daily.Freezes == Config.StreakFreezeStart, d.Daily.Freezes)
	local evTea = Goals.CheckDay(d, T0 + 3 * DAY)
	check("пропуск дня: тёплый чай сохраняет серию", d.Daily.Streak == 3 and d.Daily.Freezes == 0,
		string.format("серия %d, чай %d", d.Daily.Streak, d.Daily.Freezes))
	local told = false
	for _, e in ipairs(evTea) do
		told = told or (e.Text:find("Тёплый чай") ~= nil)
	end
	check("игроку сказали, что чай сохранил серию", told)
	Goals.CheckDay(d, T0 + 5 * DAY)
	check("пропуск без чая сбрасывает серию", d.Daily.Streak == 1)
	-- неделя подряд даёт чашку
	local dw = fresh()
	dw.Daily.Freezes = 0
	for i = 0, 6 do
		Goals.CheckDay(dw, T0 + i * DAY)
	end
	check("7 дней подряд: +1 тёплый чай", dw.Daily.Streak == 7 and dw.Daily.Freezes == 1, dw.Daily.Freezes)
	dw.Daily.Freezes = Config.StreakFreezeMax
	for i = 7, 13 do
		Goals.CheckDay(dw, T0 + i * DAY)
	end
	check("чая не больше максимума", dw.Daily.Freezes == Config.StreakFreezeMax, dw.Daily.Freezes)

	-- Задания
	local d2 = fresh()
	Goals.CheckDay(d2, T0)
	d2.Daily.Tasks = {
		{ Id = "Sell", Goal = 10, Reward = 100, Progress = 0, Done = false },
		{ Id = "Clear", Goal = 2, Reward = 200, Progress = 0, Done = false },
		{ Id = "Earn", Goal = 50, Reward = 300, Progress = 0, Done = false },
	}
	local c0 = d2.Coins
	Goals.Apply(d2, { Snow = 6, Sold = 6, Earned = 20 }, T0)
	check("прогресс задания", d2.Daily.Tasks[1].Progress == 6 and not d2.Daily.Tasks[1].Done)
	Goals.Apply(d2, { Snow = 6, Sold = 6, Earned = 20 }, T0)
	check("задание выполнено", d2.Daily.Tasks[1].Done and d2.Daily.Tasks[1].Progress == 10)
	check("награда за задание", d2.Coins == c0 + 100, d2.Coins - c0)
	Goals.Apply(d2, { Snow = 5, Sold = 5 }, T0)
	check("награда только один раз", d2.Coins == c0 + 100, d2.Coins - c0)
	check("TotalSnow копится", d2.TotalSnow == 17, d2.TotalSnow)
	check("Stats.Sold копится", d2.Stats.Sold == 17, d2.Stats.Sold)

	Goals.Apply(d2, { Cleared = 1, Earned = 5 }, T0)
	Goals.Apply(d2, { Cleared = 1, Earned = 5 }, T0)
	check("второе задание", d2.Daily.Tasks[2].Done and d2.Daily.Tasks[3].Done)
	check("бонус за все задания", d2.Daily.AllDone
		and d2.Coins == c0 + 100 + 200 + 300 + Config.TaskAllBonus + Config.Achievements[2].Tiers[1][2],
		d2.Coins - c0)

	-- Новый день сбрасывает задания
	Goals.Apply(d2, { Snow = 1 }, T0 + DAY)
	check("новый день — новые задания", not d2.Daily.AllDone and d2.Daily.Tasks[1].Progress <= 1)

	-- Достижения
	local d3 = fresh()
	Goals.CheckDay(d3, T0)
	local before = d3.Coins
	Goals.Apply(d3, { Snow = 1500 }, T0)
	check("сразу два уровня «Снегоуборщика»", d3.Achievements.Snow == 2, d3.Achievements.Snow)
	local snowRewards = Config.Achievements[1].Tiers[1][2] + Config.Achievements[1].Tiers[2][2]
	local taskRewards = 0
	for _, t in ipairs(d3.Daily.Tasks) do
		if t.Done then
			taskRewards += t.Reward
		end
	end
	check("награды за достижения", d3.Coins - before - taskRewards >= snowRewards, d3.Coins - before)

	local d4 = fresh()
	for i = 0, 2 do
		Goals.CheckDay(d4, T0 + i * DAY)
	end
	check("достижение за 3 дня подряд", d4.Achievements.Streak == 1 and d4.Stats.BestStreak == 3)

	-- Масштаб наград
	local d5 = fresh()
	d5.Zones.Square = true
	Goals.CheckDay(d5, T0)
	check("награда растёт с участками", d5.Coins == math.floor(Config.DailyRewards[1] * 4), d5.Coins)

	-- Задание на снегоуборщик появляется, когда он куплен
	local seen = false
	for i = 0, 20 do
		local d6 = fresh()
		d6.Tools.Blower = true
		Goals.CheckDay(d6, T0 + i * DAY)
		for _, t in ipairs(d6.Daily.Tasks) do
			seen = seen or t.Id == "Blow"
		end
	end
	check("со снегоуборщиком бывает задание на выдувание", seen)

	-- Старое сохранение без новых полей: дополняется и работает с целями
	local old = DataService._Reconcile({
		Coins = 10, TotalSnow = 5, Tools = { Shovel = true }, Upgrades = { Capacity = 2 }, Zones = { Path = true },
	})
	check("старое сохранение дополнено", old.Daily and old.Stats and old.Achievements and old.Upgrades.Boots == 0
		and old.Upgrades.Capacity == 2 and old.Coins == 10)
	Goals.CheckDay(old, T0)
	Goals.Apply(old, { Snow = 100, Sold = 100 }, T0)
	check("цели работают со старым сохранением", old.Achievements.Snow == 1 and old.TotalSnow == 105, old.TotalSnow)

	-- Снег за неделю для таблицы рекордов
	local d7 = fresh()
	Goals.Apply(d7, { Snow = 40 }, T0)
	check("снег недели копится", d7.Weekly.Snow == 40 and d7.Weekly.Week == Config.Week(T0))
	Goals.Apply(d7, { Snow = 5 }, T0 + 8 * DAY)
	check("новая неделя обнуляет", d7.Weekly.Snow == 5 and d7.Weekly.Week == Config.Week(T0 + 8 * DAY))
end)
if not ok then
	check("тест выполнился без ошибок", false, err)
end
return results
