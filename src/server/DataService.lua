-- Сохранение прогресса игроков (DataStore) + leaderstats.
-- В Studio сохранение работает, только если включено
-- Game Settings → Security → Enable Studio Access to API Services.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local DataService = {}

local STORE_NAME = "ShovelSnow_v1"
local AUTOSAVE_INTERVAL = 120

local store = nil
do
	local ok, result = pcall(function()
		return DataStoreService:GetDataStore(STORE_NAME)
	end)
	if ok then
		store = result
	else
		warn("[DataService] DataStore недоступен, прогресс не будет сохраняться:", result)
	end
end

local profiles = {} -- [player] = data
local loadedOk = {} -- [player] = true, если данные загрузились (иначе не перезаписываем сейв)
local changedCallbacks = {}

local function defaultData()
	return {
		Coins = 0,
		TotalSnow = 0,
		Tools = { Shovel = true },
		Upgrades = { Capacity = 0, Boots = 0, Contract = 0 },
		Zones = { Path = true },
		Stats = { Sold = 0, Blown = 0, Cleared = 0, Earned = 0, BlizzardSnow = 0, BestStreak = 0, Rebirths = 0, Hatched = 0, Trips = 0 },
		Achievements = {},
		Daily = { Day = 0, Streak = 0, Tasks = {}, AllDone = false, Freezes = 1 },
		Weekly = { Week = 0, Snow = 0 },
		Settings = { Music = true, Sfx = true },
		Pets = {}, -- [Id питомца] = сколько штук
		Tutorial = 1, -- номер цели обучения (больше числа целей — пройдено)
		Visited = { Town = true }, -- где игрок уже бывал (автобус)
		Quests = {}, -- [житель] = { Step, Active, Base, Goal }
	}
end


-- Добавляет в сохранение поля, которых там ещё нет (если игра обновилась).
local function reconcile(data, template)
	for k, v in pairs(template) do
		if data[k] == nil then
			data[k] = v
		elseif type(v) == "table" and type(data[k]) == "table" then
			reconcile(data[k], v)
		end
	end
	return data
end

local function keyFor(player)
	return "player_" .. player.UserId
end

-- Таблица игроков Roblox показывает столбцы в том порядке, в каком значения
-- пришли к клиенту. Если папка приходит сразу со всеми значениями, порядок
-- бывает любым (у тестировщика «Монеты» и «Снег» менялись местами). Поэтому
-- сначала папка, потом значения по одному: Монеты, Снег, Перерождения.
local function makeLeaderstats(player, data)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"
	ls.Parent = player

	local function stat(name, value, primary)
		local v = Instance.new("IntValue")
		v.Name = name
		v.Value = value
		if primary then
			local p = Instance.new("BoolValue")
			p.Name = "IsPrimary" -- по нему таблица сортирует игроков
			p.Value = true
			p.Parent = v
		end
		v.Parent = ls
		task.wait() -- следующий столбец придёт отдельно, после этого
		return v
	end
	stat("Монеты", math.floor(data.Coins), true)
	stat("Снег", math.floor(data.TotalSnow))
	stat("Перерождения", data.Stats and data.Stats.Rebirths or 0)
end

local function refreshLeaderstats(player, data)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	-- значения появляются по одному (см. makeLeaderstats)
	local c, sn, r = ls:FindFirstChild("Монеты"), ls:FindFirstChild("Снег"), ls:FindFirstChild("Перерождения")
	if c then
		c.Value = math.floor(data.Coins)
	end
	if sn then
		sn.Value = math.floor(data.TotalSnow)
	end
	if r then
		r.Value = data.Stats.Rebirths or 0
	end
end

---------------------------------------------------------------------------
-- Хранение. Запись в DataStore: { Version = 2, Data = <прогресс>, Lock = { JobId, Time } }.
-- Lock — «замок сессии»: пока игрок на сервере, другие серверы не затирают его
-- данные (иначе при переходе между серверами старый сервер мог сохранить
-- устаревший прогресс поверх нового). Старые сохранения (просто таблица
-- прогресса) переносятся автоматически.
---------------------------------------------------------------------------
local RECORD_VERSION = 2
local SESSION_TIMEOUT = 600 -- сек: чужой замок старше этого считаем брошенным (сервер упал)
local LOAD_ATTEMPTS = 5

local function toRecord(old)
	if type(old) ~= "table" then
		return { Version = RECORD_VERSION }
	end
	if old.Version == RECORD_VERSION then
		return old
	end
	return { Version = RECORD_VERSION, Data = old } -- старый формат
end

local function lockIsOurs(rec)
	return rec.Lock ~= nil and rec.Lock.JobId == game.JobId
end

-- Захватывает замок и возвращает (data или nil, ok).
local function loadKey(key)
	for attempt = 1, LOAD_ATTEMPTS do
		local force = attempt == LOAD_ATTEMPTS -- последняя попытка: забираем замок силой
		local acquired = false
		local success, result = pcall(function()
			return store:UpdateAsync(key, function(old)
				local rec = toRecord(old)
				local lock = rec.Lock
				acquired = false
				if lock and lock.JobId ~= game.JobId and not force
					and os.time() - (tonumber(lock.Time) or 0) < SESSION_TIMEOUT then
					return nil -- игрок ещё сохраняется на другом сервере, подождём
				end
				rec.Lock = { JobId = game.JobId, Time = os.time() }
				acquired = true
				return rec
			end)
		end)
		if success and acquired then
			local rec = toRecord(result)
			return rec.Data, true
		end
		if not success then
			warn("[DataService] Ошибка загрузки", key, result)
		end
		if attempt < LOAD_ATTEMPTS then
			task.wait(attempt)
		end
	end
	return nil, false
end

-- Сохраняет, только если замок наш. release = снять замок (игрок ушёл).
-- Возвращает true (записано), false (замок у другого сервера), nil (ошибка DataStore).
local function saveKey(key, data, release)
	for attempt = 1, 3 do
		local written = false
		local success, err = pcall(function()
			store:UpdateAsync(key, function(old)
				local rec = toRecord(old)
				written = false
				if not lockIsOurs(rec) then
					return nil -- игрока уже забрал другой сервер — не затираем
				end
				rec.Data = data
				rec.Lock = (not release) and { JobId = game.JobId, Time = os.time() } or nil
				written = true
				return rec
			end)
		end)
		if success then
			return written
		end
		warn("[DataService] Не удалось сохранить", key, err)
		task.wait(attempt)
	end
	return nil
end

-- Для облачных тестов (tests/*.luau).
DataService._DefaultData = defaultData
function DataService._Reconcile(data)
	return reconcile(data, defaultData())
end
DataService._LoadKey = loadKey
-- Для облачного теста: подставить данные «игрока» (любой ключ)
function DataService._SetProfile(key, data)
	profiles[key] = data
end
DataService._SaveKey = saveKey
function DataService._SetStore(s)
	store = s
end

function DataService.Load(player)
	local data = nil
	local ok = true
	if store then
		data, ok = loadKey(keyFor(player))
		if not ok and player.Parent then
			warn("[DataService] Не удалось загрузить данные", player.Name)
			player:Kick("Не удалось загрузить прогресс. Он цел, зайди снова через минуту")
			return nil
		end
		if not player.Parent then
			-- Игрок ушёл, пока грузились данные: сразу отдаём замок
			if ok then
				saveKey(keyFor(player), data, true)
			end
			return nil
		end
	end

	data = reconcile(type(data) == "table" and data or {}, defaultData())
	profiles[player] = data
	loadedOk[player] = ok and store ~= nil
	makeLeaderstats(player, data)
	return data
end

function DataService.Save(player, release)
	local data = profiles[player]
	if not data or not loadedOk[player] or not store then
		return
	end
	if saveKey(keyFor(player), data, release) == false then
		-- Замок у другого сервера: дальше не сохраняем, чтобы не затереть новый прогресс
		loadedOk[player] = false
	end
end

function DataService.Release(player)
	DataService.Save(player, true)
	profiles[player] = nil
	loadedOk[player] = nil
end

function DataService.Get(player)
	return profiles[player]
end

-- Вызывать после любого изменения данных игрока.
function DataService.Changed(player)
	local data = profiles[player]
	if not data then
		return
	end
	refreshLeaderstats(player, data)
	for _, cb in ipairs(changedCallbacks) do
		task.spawn(cb, player, data)
	end
end

function DataService.OnChanged(cb)
	table.insert(changedCallbacks, cb)
end

function DataService.AddCoins(player, amount)
	local data = profiles[player]
	if not data then
		return
	end
	data.Coins = data.Coins + amount
	DataService.Changed(player)
end

function DataService.Start()
	task.spawn(function()
		while true do
			task.wait(AUTOSAVE_INTERVAL)
			for _, player in ipairs(Players:GetPlayers()) do
				task.spawn(DataService.Save, player)
			end
		end
	end)

	game:BindToClose(function()
		if RunService:IsStudio() and not store then
			return
		end
		local pending = 0
		for _, player in ipairs(Players:GetPlayers()) do
			pending = pending + 1
			task.spawn(function()
				DataService.Save(player, true)
				pending = pending - 1
			end)
		end
		local started = os.clock()
		while pending > 0 and os.clock() - started < 25 do
			task.wait(0.1)
		end
	end)
end

return DataService
