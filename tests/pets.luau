-- Облачный тест питомцев: шансы яиц, открытие, выбор лучших, бонус к
-- монетам, перерождение не забирает питомцев, достижение «Коллекционер»,
-- модели строятся. Работает с таблицами данных, без игроков.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")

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
local PetService = require(server:WaitForChild("PetService"))

local ok, err = pcall(function()
	-- Настройки
	local inEgg = {}
	for _, egg in ipairs(Config.Eggs) do
		local sum = 0
		for _, c in ipairs(egg.Chances) do
			sum += c[2]
			inEgg[c[1]] = true
			check(egg.Id .. ": питомец " .. c[1] .. " существует", Config.GetPet(c[1]) ~= nil)
		end
		check(egg.Id .. ": шансы в сумме 100%", sum == 100, sum)
	end
	for _, p in ipairs(Config.Pets) do
		check(p.Id .. " выпадает хоть из одного яйца", inEgg[p.Id] == true)
		check(p.Id .. " есть модель", Config.PetModels[p.Id] ~= nil and #Config.PetModels[p.Id] > 0)
		check(p.Id .. " есть редкость", Config.Rarities[p.Rarity] ~= nil, p.Rarity)
	end

	-- Бросок яйца: границы шансов
	local snow = Config.GetEgg("SnowEgg")
	check("бросок 0 → первый питомец", Config.RollEgg(snow, 0) == snow.Chances[1][1])
	check("бросок 0.999 → последний", Config.RollEgg(snow, 0.999) == snow.Chances[#snow.Chances][1])
	check("бросок 0.5 → второй (после 50%)", Config.RollEgg(snow, 0.5) == snow.Chances[2][1])

	-- Открытие
	local d = DataService._DefaultData()
	d.Coins = snow.Price - 1
	local okH = PetService.Hatch(d, "SnowEgg", 0)
	check("без монет яйцо не открыть", okH == false and d.Coins == snow.Price - 1 and next(d.Pets) == nil)
	d.Coins = snow.Price * 3
	local okA, msgA, idA = PetService.Hatch(d, "SnowEgg", 0)
	check("яйцо открыто, монеты списаны", okA and d.Coins == snow.Price * 2 and d.Pets[idA] == 1, msgA)
	check("сообщение «Новый питомец»", type(msgA) == "string" and msgA:find("Новый") ~= nil, msgA)
	local _, msgB = PetService.Hatch(d, "SnowEgg", 0)
	check("второй такой же — без «Новый»", d.Pets[idA] == 2 and not msgB:find("Новый"), msgB)
	check("счётчик открытых яиц", d.Stats.Hatched == 2, d.Stats.Hatched)
	check("нет такого яйца", PetService.Hatch(d, "Nope", 0) == false)

	-- Лучшие питомцы и бонус
	local owned = { Snowman = 5, Penguin = 1, Fox = 1 }
	local best = Config.BestPets(owned)
	check("надеваются лучшие 3", #best == 3 and best[1] == "Fox" and best[2] == "Penguin" and best[3] == "Snowman",
		table.concat(best, ","))
	local expect = 1 + Config.GetPet("Fox").Bonus + Config.GetPet("Penguin").Bonus + Config.GetPet("Snowman").Bonus
	check("PetMult складывает бонусы", math.abs(Config.PetMult(owned) - expect) < 1e-9, Config.PetMult(owned))
	check("одинаковые питомцы надеваются несколько раз",
		table.concat(Config.BestPets({ Bear = 4 }), ",") == "Bear,Bear,Bear")
	check("без питомцев множитель 1", Config.PetMult({}) == 1 and Config.PetMult(nil) == 1)
	local d2 = DataService._DefaultData()
	local base = Config.CoinMult(d2)
	d2.Pets = { Bear = 1 }
	check("CoinMult учитывает питомцев", math.abs(Config.CoinMult(d2) - base * (1 + Config.GetPet("Bear").Bonus)) < 1e-9)

	-- Перерождение не забирает питомцев
	for _, z in ipairs(Config.Zones) do
		d2.Zones[z.Id] = true
	end
	Shop.ApplyRebirth(d2)
	check("питомцы остаются после перерождения", d2.Pets.Bear == 1)

	-- Достижение «Коллекционер»
	local d3 = DataService._DefaultData()
	d3.Coins = snow.Price
	PetService.Hatch(d3, "SnowEgg", 0.1)
	Goals.Apply(d3, {}, 1800000000)
	check("достижение «Коллекционер» за первое яйцо", d3.Achievements.Hatched == 1, d3.Achievements.Hatched)

	-- Старое сохранение без питомцев
	local old = DataService._Reconcile({ Coins = 1, Stats = { Sold = 3 } })
	check("старое сохранение получает Pets и Stats.Hatched", type(old.Pets) == "table" and old.Stats.Hatched == 0)

	-- Модели строятся (клиентский модуль)
	local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
	local Pets = require(client:WaitForChild("Pets"))
	for _, p in ipairs(Config.Pets) do
		local m = Pets._BuildModel(p.Id)
		local parts = m and #m:GetChildren() or 0
		check(p.Id .. ": модель из " .. (#Config.PetModels[p.Id] + 1) .. " деталей",
			parts == #Config.PetModels[p.Id] + 1 and m.PrimaryPart ~= nil, parts)
		if m then
			local size = m:GetExtentsSize()
			check(p.Id .. ": размер разумный", size.Y > 1 and size.Y < 4 and size.X < 3 and size.Z < 4,
				tostring(size))
			m:Destroy()
		end
	end
end)
check("тест без ошибок", ok, err)
return results
