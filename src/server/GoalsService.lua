-- Цели игрока: ежедневная награда за вход, задания дня, достижения.
--
-- Ядро (CheckDay, Apply) работает с таблицей данных игрока и ничего не знает
-- о Player — так его проверяют облачные тесты (tests/goals.luau).
-- Каждая функция ядра начисляет монеты в data.Coins и возвращает список
-- событий { Text, Reward } для показа игроку.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Analytics = require(script.Parent.Analytics)

local GoalsService = {}

local DataService
local Remotes

local function fmt(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

local function statValue(data, stat)
	if stat == "Snow" then
		return data.TotalSnow or 0
	end
	return data.Stats[stat] or 0
end

local function checkAchievements(data, events)
	for _, a in ipairs(Config.Achievements) do
		local level = data.Achievements[a.Id] or 0
		local value = statValue(data, a.Stat)
		while level < #a.Tiers and value >= a.Tiers[level + 1][1] do
			level += 1
			local reward = a.Tiers[level][2]
			data.Coins += reward
			table.insert(events, {
				Text = string.format("%s, уровень %d. +%s монет", a.Name, level, fmt(reward)),
				Icon = "trophy",
				Reward = reward,
				Sku = "Achievement",
			})
		end
		data.Achievements[a.Id] = level
	end
end

local function pickTasks(data, day)
	local hasBlower = data.Tools.Blower or data.Tools.TurboBlower
	local pool = {}
	for _, t in ipairs(Config.TaskPool) do
		if not t.NeedsBlower or hasBlower then
			table.insert(pool, t)
		end
	end
	local scale = Config.RewardScale(data.Zones)
	local rng = Random.new(day * 7919 + #pool)
	local tasks = {}
	for _ = 1, math.min(Config.TasksPerDay, #pool) do
		local t = table.remove(pool, rng:NextInteger(1, #pool))
		table.insert(tasks, {
			Id = t.Id,
			Goal = t.ScaleGoal and math.floor(t.Goal * scale) or t.Goal,
			Reward = math.floor(t.Reward * scale),
			Progress = 0,
			Done = false,
		})
	end
	return tasks
end

-- Если начался новый день: серия, награда за вход, новые задания.
function GoalsService.CheckDay(data, now)
	local events = {}
	local day = Config.Day(now or os.time())
	local d = data.Daily
	if d.Day == day then
		return events
	end
	-- пропущенные дни закрываем «тёплым чаем», если его хватает
	local missed = day - d.Day - 1
	local tea = d.Freezes or 0
	local saved = 0
	if d.Day > 0 and d.Streak > 0 and missed == 0 then
		d.Streak += 1
	elseif d.Day > 0 and d.Streak > 0 and missed >= 1 and missed <= tea then
		d.Freezes = tea - missed
		d.Streak += 1
		saved = missed
	else
		d.Streak = 1
	end
	d.Day = day
	if saved > 0 then
		table.insert(events, {
			Text = string.format("Тёплый чай сохранил серию дней (пропущено: %d). Осталось чашек: %d", saved, d.Freezes),
			Icon = "fire",
		})
	end
	if d.Streak % 7 == 0 and (d.Freezes or 0) < Config.StreakFreezeMax then
		d.Freezes = (d.Freezes or 0) + 1
		table.insert(events, {
			Text = "Неделя подряд! +1 тёплый чай: пропустишь день, и серия не сгорит",
			Icon = "fire",
		})
	end
	d.Tasks = pickTasks(data, day)
	d.AllDone = false

	local idx = (d.Streak - 1) % #Config.DailyRewards + 1
	local reward = math.floor(Config.DailyRewards[idx] * Config.RewardScale(data.Zones))
	data.Coins += reward
	table.insert(events, {
		Text = string.format("День %d подряд. Держи +%s монет", d.Streak, fmt(reward)),
		Icon = "gift",
		Reward = reward,
		Sku = "DailyReward",
	})
	if d.Streak > (data.Stats.BestStreak or 0) then
		data.Stats.BestStreak = d.Streak
	end
	checkAchievements(data, events)
	return events
end

-- stats = { Snow = 3.5, Sold = 3.5, Earned = 12, ... } — что игрок только что сделал.
function GoalsService.Apply(data, stats, now)
	local events = GoalsService.CheckDay(data, now)
	-- Снег за неделю (для недельной таблицы рекордов)
	local week = Config.Week(now or os.time())
	if data.Weekly.Week ~= week then
		data.Weekly.Week = week
		data.Weekly.Snow = 0
	end
	if type(stats.Snow) == "number" and stats.Snow > 0 then
		data.Weekly.Snow += stats.Snow
	end
	for stat, amount in pairs(stats) do
		if type(amount) == "number" and amount > 0 then
			if stat == "Snow" then
				data.TotalSnow = (data.TotalSnow or 0) + amount
			else
				data.Stats[stat] = (data.Stats[stat] or 0) + amount
			end
		end
	end

	local d = data.Daily
	for _, t in ipairs(d.Tasks) do
		local cfg = Config.GetTask(t.Id)
		local amount = cfg and stats[cfg.Stat]
		if amount and amount > 0 and not t.Done then
			t.Progress = math.min(t.Goal, t.Progress + amount)
			if t.Progress >= t.Goal - 1e-6 then
				t.Progress = t.Goal
				t.Done = true
				data.Coins += t.Reward
				table.insert(events, {
					Text = string.format("Задание готово. +%s монет", fmt(t.Reward)),
					Icon = "check",
					Reward = t.Reward,
					Sku = "Task",
				})
			end
		end
	end
	if not d.AllDone and #d.Tasks > 0 then
		local all = true
		for _, t in ipairs(d.Tasks) do
			all = all and t.Done
		end
		if all then
			d.AllDone = true
			local bonus = math.floor(Config.TaskAllBonus * Config.RewardScale(data.Zones))
			data.Coins += bonus
			table.insert(events, {
				Text = string.format("Все задания на сегодня закрыты. +%s монет", fmt(bonus)),
				Icon = "star",
				Reward = bonus,
				Sku = "AllTasks",
			})
		end
	end

	checkAchievements(data, events)
	return events
end

---------------------------------------------------------------------------
-- Обёртки для игроков
---------------------------------------------------------------------------
local function announce(player, events)
	if #events == 0 then
		return
	end
	local total = 0
	local data = DataService.Get(player)
	for _, e in ipairs(events) do
		Remotes.Notify:FireClient(player, e.Text, "big", e.Icon)
		total += e.Reward or 0
		if data and (e.Reward or 0) > 0 then
			Analytics.Earn(player, e.Reward, data.Coins, e.Sku == "DailyReward" and "TimedReward" or "Gameplay",
				e.Sku or "Goal")
		end
	end
	if total > 0 then
		Remotes.Fx:FireClient(player, "coins", total)
	end
	DataService.Changed(player)
end

-- Вызывать, когда игрок что-то сделал (после изменения монет/снега).
function GoalsService.Record(player, stats)
	local data = DataService.Get(player)
	if data then
		announce(player, GoalsService.Apply(data, stats))
	end
end

local function checkDayFor(player)
	local data = DataService.Get(player)
	if data then
		announce(player, GoalsService.CheckDay(data))
	end
end

function GoalsService.OnJoin(player)
	-- небольшая пауза, чтобы клиент успел построить интерфейс
	task.delay(4, function()
		if player.Parent then
			checkDayFor(player)
		end
	end)
end

function GoalsService.Init(deps)
	DataService = deps.DataService
	Remotes = deps.Remotes
	-- игроки, которые сидят в игре через полночь, тоже получают новый день
	task.spawn(function()
		while true do
			task.wait(60)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(checkDayFor, player)
			end
		end
	end)
end

return GoalsService
