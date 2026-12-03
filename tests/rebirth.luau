-- Облачный тест перерождения: что сбрасывается, что остаётся, множитель
-- монет и достижение «Феникс». Работает с таблицами данных, без игроков.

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
local Shop = require(server:WaitForChild("ShopService"))
local Goals = require(server:WaitForChild("GoalsService"))

local ok, err = pcall(function()
	local d = DataService._DefaultData()
	d.Coins = 5000
	local okR, msg = Shop.ApplyRebirth(d)
	check("без последнего участка нельзя", okR == false and d.Coins == 5000, msg)

	-- «Прошёл игру»
	for _, z in ipairs(Config.Zones) do
		d.Zones[z.Id] = true
	end
	for _, t in ipairs(Config.Tools) do
		d.Tools[t.Id] = true
	end
	d.Upgrades = { Capacity = 10, Boots = 5, Contract = 20 }
	d.Coins = 123456
	d.TotalSnow = 99999
	d.Achievements.Snow = 3
	d.Daily.Streak = 4
	d.Stats.Cleared = 77
	Goals.Apply(d, {}, 1800000000) -- урегулировать день и достижения до перерождения
	d.Coins = 123456
	local snowLevel = d.Achievements.Snow
	local multBefore = Config.CoinMult(d)

	okR, msg = Shop.ApplyRebirth(d)
	check("перерождение прошло", okR == true, msg)
	check("монеты сброшены", d.Coins == 0)
	check("инструменты: только старая лопата", d.Tools.Shovel == true and d.Tools.Blower == nil)
	check("улучшения сброшены", d.Upgrades.Capacity == 0 and d.Upgrades.Contract == 0)
	local count = 0
	for _ in pairs(d.Zones) do
		count += 1
	end
	check("открыт только первый участок", count == 1 and d.Zones[Config.Zones[1].Id] == true)
	check("снег, достижения, серия, статистика на месте",
		d.TotalSnow == 99999 and d.Achievements.Snow == snowLevel and d.Daily.Day > 0 and d.Stats.Cleared == 77)
	check("счётчик перерождений", d.Stats.Rebirths == 1)
	check("множитель монет ×1.5 без ЖКХ", math.abs(Config.CoinMult(d) - 1.5) < 1e-9, Config.CoinMult(d))
	check("до перерождения множитель был от ЖКХ", math.abs(multBefore - 3) < 1e-9, multBefore)

	-- Достижение «Феникс» и награда
	local phoenix
	for _, a in ipairs(Config.Achievements) do
		if a.Id == "Rebirth" then
			phoenix = a
		end
	end
	local coins = d.Coins
	Goals.Apply(d, {}, 1800000000) -- тот же день: проверяются только достижения
	check("достижение «Феникс»", d.Achievements.Rebirth == 1, d.Achievements.Rebirth)
	check("награда за «Феникс»", d.Coins - coins == phoenix.Tiers[1][2],
		d.Coins - coins)

	-- Второе перерождение
	for _, z in ipairs(Config.Zones) do
		d.Zones[z.Id] = true
	end
	Shop.ApplyRebirth(d)
	check("второе перерождение ×2", d.Stats.Rebirths == 2 and math.abs(Config.CoinMult(d) - 2) < 1e-9)

	-- Старое сохранение без счётчика
	local old = DataService._Reconcile({ Coins = 1, TotalSnow = 0, Tools = { Shovel = true },
		Upgrades = { Capacity = 0, Boots = 0, Contract = 2 }, Zones = { Path = true }, Stats = { Sold = 5 } })
	check("старое сохранение: перерождений 0", old.Stats.Rebirths == 0 and math.abs(Config.CoinMult(old) - 1.2) < 1e-9)
end)
if not ok then
	check("тест выполнился без ошибок", false, err)
end
return results
