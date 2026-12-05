-- Облачный тест аналитики: события монет, воронки обучения и свои события
-- складываются в Analytics.Log; вызовы AnalyticsService не ломают игру.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local ok, err = pcall(function()
	local deps = require(server:WaitForChild("Main")).Start()
	local Analytics = require(server:WaitForChild("Analytics"))
	local Tutorial = require(server:WaitForChild("TutorialService"))
	local DataService = deps.DataService
	local ShopService = deps.ShopService or require(server:WaitForChild("ShopService"))

	check("в воронке по шагу на каждую цель обучения", #Tutorial.Funnel == #Config.Tutorial,
		#Tutorial.Funnel .. "/" .. #Config.Tutorial)

	local function last(kind)
		for i = #Analytics.Log, 1, -1 do
			if Analytics.Log[i].Kind == kind then
				return Analytics.Log[i]
			end
		end
	end

	-- Нулевые суммы не пишем
	local n = #Analytics.Log
	Analytics.Earn(nil, 0, 0, "Gameplay", "Sell")
	Analytics.Spend(nil, 0, 0, "X")
	check("нулевые суммы не логируются", #Analytics.Log == n)

	-- Вызов с «ненастоящим» игроком не падает (ошибка внутри pcall)
	local okCall = pcall(function()
		Analytics.Earn("not a player", 5, 5, "Gameplay", "Sell")
		Analytics.Onboarding("not a player", 1, "Joined")
		Analytics.Custom("not a player", "Test", 1)
	end)
	check("ошибки AnalyticsService не вылетают наружу", okCall)
	task.wait(0.3)

	-- Покупка участка: трата + событие ZoneUnlocked
	local fake = Instance.new("Folder")
	fake.Name = "FakePlayer"
	local data = DataService._DefaultData()
	data.Tutorial = 99
	local zone = Config.Zones[2]
	data.Coins = zone.Price + 10
	DataService._SetProfile(fake, data)
	local okBuy = ShopService.Handle(fake, "UnlockZone", zone.Id)
	check("участок куплен", okBuy and data.Zones[zone.Id] == true)
	local sp = last("Spend")
	check("трата записана", sp and sp.Player == fake and sp.Amount == zone.Price and sp.Balance == 10
		and sp.Sku == "UnlockZone:" .. zone.Id, sp and (sp.Amount .. " " .. sp.Sku))
	local cu = last("Custom")
	check("событие ZoneUnlocked с номером участка", cu and cu.Name == "ZoneUnlocked" and cu.Value == 2,
		cu and (cu.Name .. " " .. tostring(cu.Value)))

	-- Неудачная покупка ничего не пишет
	n = #Analytics.Log
	ShopService.Handle(fake, "UnlockZone", zone.Id)
	check("неудачная покупка не логируется", #Analytics.Log == n)

	-- Remote для событий с клиента есть
	check("есть Remotes.Track", ReplicatedStorage.Remotes:FindFirstChild("Track") ~= nil)
	DataService._SetProfile(fake, nil)
end)
check("тест выполнился без ошибок", ok, err)
return results
