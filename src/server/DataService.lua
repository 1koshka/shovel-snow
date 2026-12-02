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

local function makeLeaderstats(player, data)
	local ls = Instance.new("Folder")
	ls.Name = "leaderstats"

	local coins = Instance.new("IntValue")
	coins.Name = "Монеты"
	coins.Value = math.floor(data.Coins)
	coins.Parent = ls

	local snow = Instance.new("IntValue")
	snow.Name = "Снег"
	snow.Value = math.floor(data.TotalSnow)
	snow.Parent = ls

	ls.Parent = player
end

local function refreshLeaderstats(player, data)
	local ls = player:FindFirstChild("leaderstats")
	if not ls then
		return
	end
	ls["Монеты"].Value = math.floor(data.Coins)
	ls["Снег"].Value = math.floor(data.TotalSnow)
end

function DataService.Load(player)
	local data = nil
	local ok = true
	if store then
		local success, result
		for attempt = 1, 3 do
			success, result = pcall(function()
				return store:GetAsync(keyFor(player))
			end)
			if success then
				break
			end
			task.wait(attempt)
		end
		if success then
			data = result
		else
			ok = false
			warn("[DataService] Не удалось загрузить данные", player.Name, result)
		end
	end

	data = reconcile(type(data) == "table" and data or {}, defaultData())
	profiles[player] = data
	loadedOk[player] = ok and store ~= nil
	makeLeaderstats(player, data)
	return data
end

function DataService.Save(player)
	local data = profiles[player]
	if not data or not loadedOk[player] or not store then
		return
	end
	local success, err = pcall(function()
		store:SetAsync(keyFor(player), data)
	end)
	if not success then
		warn("[DataService] Не удалось сохранить", player.Name, err)
	end
end

function DataService.Release(player)
	DataService.Save(player)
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
				DataService.Save(player)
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
