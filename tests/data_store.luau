-- Облачный тест сохранений (DataService): замок сессии и перенос старого
-- формата. Работает с отдельным хранилищем ShovelSnow_test, настоящие
-- сохранения игроков не трогает.

local DataStoreService = game:GetService("DataStoreService")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local DataService = require(ServerScriptService:WaitForChild("Server"):WaitForChild("DataService"))
local store = DataStoreService:GetDataStore("ShovelSnow_test")
DataService._SetStore(store)

local key = "test_" .. math.random(1, 1e9) .. "_" .. os.time()
local function raw()
	return store:GetAsync(key)
end

local ok, err = pcall(function()
	-- 1. Старый формат (просто таблица) читается и переносится
	store:SetAsync(key, { Coins = 123, Tools = { Shovel = true } })
	local data, loaded = DataService._LoadKey(key)
	check("старое сохранение загружено", loaded and data and data.Coins == 123, data and data.Coins)
	local r = raw()
	check("запись переведена в новый формат", r and r.Version == 2 and r.Data and r.Data.Coins == 123)
	check("замок наш", r and r.Lock and r.Lock.JobId == game.JobId)

	-- 2. Сохранение со своим замком
	data.Coins = 200
	check("сохранение со своим замком", DataService._SaveKey(key, data, false) == true)
	check("монеты записаны", raw().Data.Coins == 200)

	-- 3. Чужой свежий замок: не затираем
	store:SetAsync(key, { Version = 2, Data = { Coins = 999 }, Lock = { JobId = "other-server", Time = os.time() } })
	check("чужой замок: сохранение отклонено", DataService._SaveKey(key, { Coins = 1 }, false) == false)
	check("чужие данные целы", raw().Data.Coins == 999)

	-- 4. Чужой свежий замок при загрузке: ждём, потом забираем силой
	local t0 = os.clock()
	local d2, loaded2 = DataService._LoadKey(key)
	check("загрузка после ожидания", loaded2 and d2 and d2.Coins == 999, d2 and d2.Coins)
	check("ждали чужой сервер", os.clock() - t0 >= 5, string.format("%.1f с", os.clock() - t0))

	-- 5. Чужой брошенный замок (сервер упал давно): забираем сразу
	store:SetAsync(key, { Version = 2, Data = { Coins = 7 }, Lock = { JobId = "dead-server", Time = os.time() - 100000 } })
	t0 = os.clock()
	local d3, loaded3 = DataService._LoadKey(key)
	check("брошенный замок забран сразу", loaded3 and d3.Coins == 7 and os.clock() - t0 < 5)

	-- 6. Выход игрока снимает замок
	check("сохранение при выходе", DataService._SaveKey(key, d3, true) == true)
	check("замок снят", raw().Lock == nil)
	check("после снятия замка чужие записи не затираем", DataService._SaveKey(key, d3, false) == false)

	-- 7. Новый игрок: пустая запись
	local key2 = key .. "_new"
	local d4, loaded4 = DataService._LoadKey(key2)
	check("новый игрок", loaded4 and d4 == nil)
	store:RemoveAsync(key2)
end)
if not ok then
	check("тест выполнился без ошибок", false, err)
end
pcall(function()
	store:RemoveAsync(key)
end)
return results
