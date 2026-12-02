-- Все настройки баланса в одном месте. Меняйте цифры здесь, код трогать не нужно.

local Config = {}

---------------------------------------------------------------------------
-- Снег
---------------------------------------------------------------------------
Config.MaxDepth = 1.6          -- максимальная глубина снега от снегопада (стадов)
Config.MaxPileDepth = 3.2      -- насколько высокий сугроб можно надуть снегоуборщиком
Config.DirtyDepth = 0.15       -- клетка считается «грязной», если снега больше этого
Config.VisualStep = 0.05       -- шаг, с которым обновляется высота клетки (экономия трафика)
Config.ZoneCompleteRatio = 0.95 -- какой процент чистоты нужен для бонуса за участок
Config.ZoneRestTime = 60       -- сколько секунд после бонуса на участке не идёт снег
Config.ZoneRearmRatio = 0.6    -- бонус снова доступен, когда чистота упадёт ниже этого

-- Объём клетки = глубина * (размер клетки ^ 2) / 4,
-- т.е. клетка 2x2 стада, засыпанная на 1 стад = 1 единица снега.
Config.CoinsPerUnit = 2        -- монет за единицу снега (до множителя участка)

---------------------------------------------------------------------------
-- Метель
---------------------------------------------------------------------------
Config.Blizzard = {
	MinInterval = 300,   -- секунды между метелями (мин)
	MaxInterval = 480,   -- секунды между метелями (макс)
	Duration = 45,
	SnowfallMult = 8,    -- снег идёт во столько раз быстрее
	ValueMult = 1.5,     -- и стоит во столько раз дороже
}

---------------------------------------------------------------------------
-- Участки. Center.Y = высота земли. Size = ширина x длина в стадах.
-- Размер должен делиться на CellSize.
---------------------------------------------------------------------------
Config.Zones = {
	{
		Id = "Path",
		Name = "Дорожка у дома",
		Price = 0,
		Center = Vector3.new(0, 0, -44),
		Size = Vector2.new(24, 36),
		CellSize = 2,
		Ground = "Path",
		SnowValue = 1,
		Snowfall = 0.002, -- глубина в секунду на клетку (в среднем)
		Bonus = 100,
	},
	{
		Id = "Backyard",
		Name = "Задний двор",
		Price = 400,
		Center = Vector3.new(64, 0, -50),
		Size = Vector2.new(48, 48),
		CellSize = 2,
		Ground = "Grass",
		SnowValue = 1.5,
		Snowfall = 0.002,
		Bonus = 400,
	},
	{
		Id = "Parking",
		Name = "Парковка",
		Price = 2000,
		Center = Vector3.new(-70, 0, -50),
		Size = Vector2.new(60, 48),
		CellSize = 3,
		Ground = "Asphalt",
		SnowValue = 2.5,
		Snowfall = 0.0025,
		Bonus = 1500,
	},
	{
		Id = "Square",
		Name = "Городская площадь",
		Price = 8000,
		Center = Vector3.new(0, 0, 86),
		Size = Vector2.new(80, 60),
		CellSize = 4,
		Ground = "Cobble",
		SnowValue = 4,
		Snowfall = 0.003,
		Bonus = 5000,
	},
}

---------------------------------------------------------------------------
-- Инструменты
--   Kind = "Scoop": набирает снег в ведро, потом его нужно сдать в грузовик.
--   Kind = "Blow":  выдувает снег вперёд на Throw стадов. Если снег улетел
--                   за пределы участков — сразу платят монеты.
---------------------------------------------------------------------------
Config.Tools = {
	{
		Id = "Shovel",
		Name = "Старая лопата",
		Desc = "Надёжная, хоть и скрипит.",
		Price = 0,
		Kind = "Scoop",
		Reach = 3.5,   -- как далеко перед игроком центр захвата
		Radius = 1.6,  -- радиус захвата
		Amount = 0.6,  -- сколько глубины снимает с клетки за взмах
		Cooldown = 0.4,
	},
	{
		Id = "WideShovel",
		Name = "Широкая лопата",
		Desc = "Захватывает в два раза больше снега.",
		Price = 350,
		Kind = "Scoop",
		Reach = 4,
		Radius = 2.8,
		Amount = 0.8,
		Cooldown = 0.4,
	},
	{
		Id = "Blower",
		Name = "Снегоуборщик",
		Desc = "Выдувает снег вперёд. Целься за забор!",
		Price = 1500,
		Kind = "Blow",
		Reach = 6,     -- длина зоны всасывания перед игроком
		Radius = 2.5,  -- полуширина зоны всасывания
		Amount = 0.25,
		Cooldown = 0.12,
		Throw = 26,    -- дальность выброса
	},
	{
		Id = "TurboBlower",
		Name = "Турбо-снегоуборщик",
		Desc = "Ревёт как самолёт. Кидает снег очень далеко.",
		Price = 7500,
		Kind = "Blow",
		Reach = 9,
		Radius = 4.5,
		Amount = 0.4,
		Cooldown = 0.1,
		Throw = 45,
	},
}

---------------------------------------------------------------------------
-- Улучшения. Cost(level) — цена перехода с level на level + 1.
---------------------------------------------------------------------------
Config.Upgrades = {
	{
		Id = "Capacity",
		Name = "Большое ведро",
		Desc = "+15 к вместимости ведра",
		MaxLevel = 10,
		Cost = function(level)
			return math.floor(60 * 1.6 ^ level)
		end,
	},
	{
		Id = "Boots",
		Name = "Зимние ботинки",
		Desc = "Быстрее ходишь, сугробы меньше тормозят",
		MaxLevel = 5,
		Cost = function(level)
			return math.floor(150 * 1.8 ^ level)
		end,
	},
	{
		Id = "Contract",
		Name = "Договор с ЖКХ",
		Desc = "+10% монет за весь снег",
		MaxLevel = 10,
		Cost = function(level)
			return math.floor(250 * 1.7 ^ level)
		end,
	},
}

Config.BaseCapacity = 40
Config.CapacityPerLevel = 15
Config.BaseWalkSpeed = 16
Config.WalkSpeedPerBoots = 1.5
Config.SnowSlowdown = 0.4      -- в самом глубоком снегу скорость падает на 40%
Config.BootsSlowdownCut = 0.12 -- каждый уровень ботинок срезает 12% от замедления
Config.ContractPerLevel = 0.1

---------------------------------------------------------------------------
-- Хелперы
---------------------------------------------------------------------------
function Config.GetTool(id)
	for _, t in ipairs(Config.Tools) do
		if t.Id == id then
			return t
		end
	end
	return nil
end

function Config.GetUpgrade(id)
	for _, u in ipairs(Config.Upgrades) do
		if u.Id == id then
			return u
		end
	end
	return nil
end

function Config.GetZone(id)
	for _, z in ipairs(Config.Zones) do
		if z.Id == id then
			return z
		end
	end
	return nil
end

function Config.Capacity(capacityLevel)
	return Config.BaseCapacity + Config.CapacityPerLevel * (capacityLevel or 0)
end

function Config.ValueMult(contractLevel)
	return 1 + Config.ContractPerLevel * (contractLevel or 0)
end

return Config
