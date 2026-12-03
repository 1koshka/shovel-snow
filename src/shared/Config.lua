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
	-- Поздняя игра. Цены подобраны моделью экономики (tests/economy.luau):
	-- до Аэропорта обычный игрок идёт около 3 часов.
	{
		Id = "Stadium",
		Name = "Стадион",
		Price = 90000,
		Center = Vector3.new(165, 0, -58),
		Size = Vector2.new(90, 70),
		CellSize = 5,
		Ground = "Grass",
		SnowValue = 6,
		Snowfall = 0.003,
		Bonus = 10000,
	},
	{
		Id = "Station",
		Name = "Вокзал",
		Price = 400000,
		Center = Vector3.new(-180, 0, -58),
		Size = Vector2.new(100, 70),
		CellSize = 5,
		Ground = "Concrete",
		SnowValue = 9,
		Snowfall = 0.003,
		Bonus = 20000,
	},
	{
		Id = "Market",
		Name = "Рынок",
		Price = 1100000,
		Center = Vector3.new(130, 0, 50),
		Size = Vector2.new(100, 60),
		CellSize = 5,
		Ground = "Cobble",
		SnowValue = 13,
		Snowfall = 0.003,
		Bonus = 40000,
	},
	{
		Id = "Port",
		Name = "Порт",
		Price = 2200000,
		Center = Vector3.new(-140, 0, 52),
		Size = Vector2.new(110, 70),
		CellSize = 5,
		Ground = "Concrete",
		SnowValue = 18,
		Snowfall = 0.003,
		Bonus = 80000,
	},
	{
		Id = "Airport",
		Name = "Аэропорт",
		Price = 6500000,
		Center = Vector3.new(0, 0, 190),
		Size = Vector2.new(120, 78),
		CellSize = 6,
		Ground = "Asphalt",
		SnowValue = 25,
		Snowfall = 0.003,
		Bonus = 150000,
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
	{
		Id = "Cannon",
		Name = "Снежная пушка",
		Desc = "Стреляет снегом очень далеко — для больших участков.",
		Price = 60000,
		Kind = "Blow",
		Reach = 12,
		Radius = 6,
		Amount = 0.5,
		Cooldown = 0.1,
		Throw = 60,
	},
	{
		Id = "Rotor",
		Name = "Роторный снегомёт",
		Desc = "Как у настоящих снегоуборочных машин.",
		Price = 600000,
		Kind = "Blow",
		Reach = 14,
		Radius = 8,
		Amount = 0.6,
		Cooldown = 0.08,
		Throw = 80,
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
		MaxLevel = 20,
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
-- Цели: ежедневная награда, задания дня, достижения
---------------------------------------------------------------------------
Config.DayOffsetHours = 3 -- новый день начинается в полночь по Москве (UTC+3)

-- Награда за вход по дням серии (по кругу). Умножается на RewardScale.
Config.DailyRewards = { 50, 100, 150, 250, 350, 500, 1000 }

-- Задания дня. Stat — что считаем:
--   Snow — любой убранный снег (сдан или выдут за участок)
--   Sold — снег, сданный в контейнер/грузовик
--   Blown — снег, выдутый за пределы участков
--   Cleared — сколько раз помог очистить участок
--   Earned — заработанные монеты (без наград за цели)
--   BlizzardSnow — снег, убранный во время метели
-- Reward (и Goal при ScaleGoal) умножаются на RewardScale.
Config.TasksPerDay = 3
Config.TaskAllBonus = 300
Config.TaskPool = {
	{ Id = "Snow", Stat = "Snow", Text = "Убери %s снега", Goal = 300, Reward = 150 },
	{ Id = "Sell", Stat = "Sold", Text = "Сдай %s снега в контейнер или грузовик", Goal = 200, Reward = 150 },
	{ Id = "Blow", Stat = "Blown", Text = "Выдуй %s снега за пределы участков", Goal = 250, Reward = 200, NeedsBlower = true },
	{ Id = "Clear", Stat = "Cleared", Text = "Помоги очистить участок %s раза", Goal = 2, Reward = 250 },
	{ Id = "Earn", Stat = "Earned", Text = "Заработай %s монет", Goal = 600, Reward = 200, ScaleGoal = true },
	{ Id = "Blizzard", Stat = "BlizzardSnow", Text = "Убери %s снега во время метели", Goal = 40, Reward = 250 },
}

-- Достижения: Tiers = { {цель, награда}, ... }. Stat — как у заданий, плюс
-- BestStreak (лучшая серия дней подряд).
Config.Achievements = {
	{ Id = "Snow", Stat = "Snow", Name = "Снегоуборщик", Text = "Убери %s снега",
		Tiers = { { 100, 50 }, { 1000, 300 }, { 10000, 2000 }, { 50000, 8000 }, { 200000, 25000 },
			{ 1000000, 150000 } } },
	{ Id = "Cleared", Stat = "Cleared", Name = "Чистюля", Text = "Очисть участки %s раз",
		Tiers = { { 1, 50 }, { 10, 400 }, { 50, 2500 }, { 200, 10000 }, { 1000, 60000 } } },
	{ Id = "Earned", Stat = "Earned", Name = "Копилка", Text = "Заработай %s монет",
		Tiers = { { 1000, 100 }, { 10000, 800 }, { 100000, 6000 }, { 1000000, 40000 },
			{ 10000000, 300000 }, { 100000000, 2000000 } } },
	{ Id = "Blizzard", Stat = "BlizzardSnow", Name = "Охотник за метелью", Text = "Убери %s снега в метель",
		Tiers = { { 100, 150 }, { 1000, 1500 }, { 10000, 12000 } } },
	{ Id = "Streak", Stat = "BestStreak", Name = "Постоянный гость", Text = "Заходи %s дней подряд",
		Tiers = { { 3, 200 }, { 7, 1000 }, { 30, 10000 } } },
	{ Id = "Rebirth", Stat = "Rebirths", Name = "Феникс", Text = "Переродись %s раз",
		Tiers = { { 1, 1000 }, { 3, 5000 }, { 10, 50000 } } },
}

-- Перерождение: доступно, когда открыт последний участок. Сбрасывает
-- монеты, инструменты, улучшения и участки; навсегда даёт +RebirthBonus
-- ко всем монетам за каждое перерождение.
Config.RebirthBonus = 0.5

function Config.RebirthZone()
	return Config.Zones[#Config.Zones].Id
end

function Config.RebirthMult(rebirths)
	return 1 + Config.RebirthBonus * (rebirths or 0)
end

-- Итоговый множитель монет игрока (ЖКХ × перерождения)
function Config.CoinMult(data)
	return Config.ValueMult(data.Upgrades.Contract) * Config.RebirthMult(data.Stats and data.Stats.Rebirths)
end

-- Множитель наград: «Снег дороже» самого дорогого открытого участка.
function Config.RewardScale(zones)
	local best = 1
	for _, z in ipairs(Config.Zones) do
		if zones and zones[z.Id] and z.SnowValue > best then
			best = z.SnowValue
		end
	end
	return best
end

function Config.Day(unixTime)
	return math.floor((unixTime + Config.DayOffsetHours * 3600) / 86400)
end

function Config.GetTask(id)
	for _, t in ipairs(Config.TaskPool) do
		if t.Id == id then
			return t
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Титулы: надпись над головой и префикс в чате. Ключ — UserId в Roblox
-- (число из ссылки на профиль: roblox.com/users/<UserId>/profile).
---------------------------------------------------------------------------
Config.Titles = {
	[12103883284] = "👑 Разработчик",
	-- [UserId] = "🧪 Тестировщик",
}

---------------------------------------------------------------------------
-- Таблицы рекордов
---------------------------------------------------------------------------
Config.LeaderboardSize = 10
Config.LeaderboardRefresh = 120 -- секунд между обновлениями досок

-- Номер недели (с понедельника, по Москве)
function Config.Week(unixTime)
	return math.floor((Config.Day(unixTime) + 3) / 7)
end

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

---------------------------------------------------------------------------
-- Звуки и музыка. Только бесплатные библиотеки, которые Roblox разрешает
-- во всех играх: Pro Sound Effects, APM Music, DistroKid, сам Roblox.
-- Что все звуки грузятся, проверяет tests/sounds.luau.
---------------------------------------------------------------------------
Config.Sounds = {
	Scoop = { Ids = { 9119317907, 9119318062 }, Volume = 0.45, Gap = 0.12, Range = 70 }, -- лопата в снегу
	Land = { Ids = { 9119310905, 9119310356 }, Volume = 0.3, Gap = 0.3, Range = 90 }, -- снег падает
	Blower = { Ids = { 9116247699 }, Volume = 0.3, Looped = true }, -- мотор снегоуборщика
	Coins = { Ids = { 9113849492 }, Volume = 0.4, Gap = 0.9 },
	Sell = { Ids = { 9113728625 }, Volume = 0.5, Gap = 0.3 }, -- касса при сдаче снега
	Full = { Ids = { 12221990 }, Volume = 0.5, Gap = 1 }, -- ведро полное
	Buy = { Ids = { 10066947742 }, Volume = 0.6, Gap = 0.1 },
	Deny = { Ids = { 9119717523 }, Volume = 0.5, Gap = 0.1 },
	Reward = { Ids = { 9126073001 }, Volume = 0.5, Gap = 0.5 }, -- задание, достижение, награда
	Cleared = { Ids = { 9116395089 }, Volume = 0.6, Gap = 0.5, Range = 160 }, -- участок очищен
	Unlock = { Ids = { 9114855870 }, Volume = 0.6, Gap = 0.3 }, -- ледяная стена разбилась
	Wind = { Ids = { 9114057128 }, Volume = 0.12, Looped = true }, -- ветер, в метель громче
	Click = { Ids = { 15675059323 }, Volume = 0.35, Gap = 0.05 },
}
Config.WindBlizzardVolume = 0.55

Config.Music = {
	Volume = 0.22,
	Ids = {
		9046740461, -- APM: Winter Holidays
		1838091800, -- APM: Winter Sunshine
		103630142893067, -- DistroKid: Lofi Study Beats (Snow Day)
		99418398003871, -- DistroKid: Sleepy Snow Day
	},
}

return Config
