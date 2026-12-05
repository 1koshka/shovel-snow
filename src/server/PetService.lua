-- Питомцы: открытие яиц и надетые питомцы (атрибут игрока "Pets").
--
-- Ядро Hatch работает только с таблицей данных — его проверяет
-- tests/pets.luau. Бонус к монетам считает Config.CoinMult через
-- Config.PetMult(data.Pets).

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local PetService = {}

local DataService
local GoalsService
local rng = Random.new()

local function petLabel(pet)
	local r = Config.Rarities[pet.Rarity]
	return string.format("%s %s (+%d%%)", r.Icon, pet.Name, math.floor(pet.Bonus * 100 + 0.5))
end
PetService.Label = petLabel

-- Открывает яйцо. roll (0..1) — для тестов; по умолчанию случайный.
-- Возвращает ok, сообщение, Id питомца.
function PetService.Hatch(data, eggId, roll)
	local egg = Config.GetEgg(eggId)
	if not egg then
		return false, "Нет такого яйца"
	end
	if data.Coins < egg.Price then
		return false, "Не хватает монет"
	end
	data.Coins -= egg.Price
	local id = Config.RollEgg(egg, roll or rng:NextNumber())
	data.Pets[id] = (data.Pets[id] or 0) + 1
	data.Stats.Hatched = (data.Stats.Hatched or 0) + 1
	local pet = Config.GetPet(id)
	local first = data.Pets[id] == 1
	return true, string.format("🥚 %s: %s%s", first and "Новый питомец" or "Питомец", petLabel(pet),
		first and "!" or ""), id
end

-- Атрибут видят все клиенты и рисуют питомцев за игроком
function PetService.Refresh(player)
	local data = DataService.Get(player)
	if data then
		player:SetAttribute("Pets", table.concat(Config.BestPets(data.Pets), ","))
	end
end

function PetService.HatchFor(player, data, eggId)
	local ok, msg, id = PetService.Hatch(data, eggId)
	if ok then
		PetService.Refresh(player)
		DataService.Changed(player)
		-- достижение «Коллекционер» — чуть позже, чтобы не перебить анимацию яйца
		task.delay(3.5, function()
			if player.Parent then
				GoalsService.Record(player, {})
			end
		end)
	end
	return ok, msg, id, ok and data.Pets[id] == 1
end

function PetService.Init(deps)
	DataService = deps.DataService
	GoalsService = deps.GoalsService
end

return PetService
