-- Облачный тест звуков: каждый звук и трек из Config грузится на сервере
-- Roblox и взят из разрешённой бесплатной библиотеки. Если Roblox удалит
-- или закроет звук, тест упадёт — тогда замени Id в Config.Sounds/Music.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local MarketplaceService = game:GetService("MarketplaceService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(ServerScriptService:WaitForChild("Server"):WaitForChild("DataService"))

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local ALLOWED = { ProSoundEffects = true, APMOfficial = true, DistrokidOfficial = true, Roblox = true }

local entries = {}
for name, def in pairs(Config.Sounds) do
	check("звук " .. name .. ": громкость 0..1", def.Volume > 0 and def.Volume <= 1, def.Volume)
	for _, id in ipairs(def.Ids) do
		table.insert(entries, { label = name, id = id })
	end
end
for i, id in ipairs(Config.Music.Ids) do
	table.insert(entries, { label = "музыка " .. i, id = id })
end

local sounds = {}
for _, e in ipairs(entries) do
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. e.id
	s.Parent = workspace
	sounds[e] = s
end
local t0 = os.clock()
while os.clock() - t0 < 20 do
	local all = true
	for _, s in pairs(sounds) do
		all = all and s.IsLoaded
	end
	if all then
		break
	end
	task.wait(0.5)
end

for _, e in ipairs(entries) do
	local s = sounds[e]
	check(string.format("%s (%d) загружается", e.label, e.id), s.IsLoaded and s.TimeLength > 0)
	local ok, info = pcall(MarketplaceService.GetProductInfo, MarketplaceService, e.id)
	local creator = ok and info.Creator and info.Creator.Name
	check(string.format("%s (%d) из разрешённой библиотеки", e.label, e.id), ALLOWED[creator] == true, creator)
	table.insert(results.logs, string.format("%s %d %.1fс %s «%s»", e.label, e.id, s.TimeLength,
		tostring(creator), ok and info.Name or "?"))
	s:Destroy()
end

local d = DataService._DefaultData()
check("в сохранении есть настройки музыки и звуков", d.Settings and d.Settings.Music == true and d.Settings.Sfx == true)
local old = DataService._Reconcile({ Coins = 5 })
check("старое сохранение получает настройки", old.Settings and old.Settings.Music == true)
return results
