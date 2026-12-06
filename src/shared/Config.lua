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
Config.WorkProtectTime = 8     -- сек после работы на участке: снегопад не пачкает расчищенные клетки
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
-- Места на карте. Между ними ходит автобус (остановки строит WorldBuilder).
---------------------------------------------------------------------------
Config.Regions = {
	{ Id = "Town", Name = "Город", Center = Vector3.new(0, 0, 0) },
	{ Id = "Mountain", Name = "Горный посёлок", Center = Vector3.new(2000, 0, 0) },
}

function Config.GetRegion(id)
	for _, r in ipairs(Config.Regions) do
		if r.Id == id then
			return r
		end
	end
	return nil
end

---------------------------------------------------------------------------
-- Участки. Center.Y = высота земли. Size = ширина x длина в стадах.
-- Размер должен делиться на CellSize. Region — где участок (по умолчанию
-- город), Front — сторона со входом ("+X", "-X", "+Z", "-Z"; по умолчанию
-- та, что смотрит к центру места).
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
	-- Горный посёлок: туда ходит автобус. Перерождение по-прежнему
	-- открывает Аэропорт, а эти участки — для тех, кто хочет дальше.
	{
		Id = "Lake",
		Name = "Каток на озере",
		Price = 12000000,
		Center = Vector3.new(1905, 0, -40),
		Size = Vector2.new(96, 72),
		CellSize = 6,
		Ground = "Ice",
		SnowValue = 34,
		Snowfall = 0.003,
		Bonus = 250000,
		Region = "Mountain",
		Front = "+X",
	},
	{
		Id = "SkiBase",
		Name = "Лыжная база",
		Price = 30000000,
		Center = Vector3.new(2095, 0, -40),
		Size = Vector2.new(96, 72),
		CellSize = 6,
		Ground = "Wood",
		SnowValue = 46,
		Snowfall = 0.003,
		Bonus = 400000,
		Region = "Mountain",
		Front = "-X",
	},
	{
		Id = "LiftStation",
		Name = "Нижняя станция подъёмника",
		Price = 75000000,
		Center = Vector3.new(2000, 0, 95),
		Size = Vector2.new(132, 72),
		CellSize = 6,
		Ground = "Concrete",
		SnowValue = 62,
		Snowfall = 0.003,
		Bonus = 700000,
		Region = "Mountain",
		Front = "-Z",
	},
}

---------------------------------------------------------------------------
-- Инструменты
--   Kind = "Scoop": набирает снег в ведро, потом его нужно сдать в грузовик.
--   Kind = "Blow":  выдувает снег вперёд на Throw стадов. Если снег улетел
--                   за пределы участков — сразу платят монеты.
--   Kind = "Plow":  техника. Игрок садится за руль, едет со скоростью Speed,
--                   машина сама собирает снег перед отвалом в бункер
--                   (рюкзак × Hopper) и сама сдаёт его у грузовика/контейнера.
---------------------------------------------------------------------------
Config.Tools = {
	{
		Id = "Shovel",
		Name = "Старая лопата",
		Desc = "Скрипит, но держится. Дедушкина",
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
		Desc = "Берёт вдвое больше снега за раз",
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
		Desc = "Дует снегом вперёд. Целься за забор",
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
		Desc = "Ревёт как самолёт и бьёт далеко",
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
		Desc = "Для больших площадей. Стреляет через полкарты",
		Price = 60000,
		Kind = "Blow",
		Reach = 12,
		Radius = 6,
		Amount = 0.5,
		Cooldown = 0.1,
		Throw = 60,
	},
	{
		Id = "Tractor",
		Name = "Мини-трактор",
		Desc = "Садишься и едешь. Отвал сам собирает снег, сдаёт тоже сам",
		Price = 250000,
		Kind = "Plow",
		Model = "Tractor",
		Reach = 5.6,
		Radius = 4,
		Amount = 1,
		Cooldown = 0.15,
		Hopper = 8,
		Speed = 28,
	},
	{
		Id = "Rotor",
		Name = "Роторный снегомёт",
		Desc = "Как на настоящих снегоуборочных машинах",
		Price = 600000,
		Kind = "Blow",
		Reach = 14,
		Radius = 8,
		Amount = 0.6,
		Cooldown = 0.08,
		Throw = 80,
	},
	{
		Id = "Snowplow",
		Name = "Снегоуборочная машина",
		Desc = "Огромный отвал и кузов на тонну снега",
		Price = 3000000,
		Kind = "Plow",
		Model = "Snowplow",
		Reach = 9.6,
		Radius = 6.5,
		Amount = 1.2,
		Cooldown = 0.12,
		Hopper = 16,
		Speed = 34,
	},
}

---------------------------------------------------------------------------
-- Улучшения. Cost(level) — цена перехода с level на level + 1.
---------------------------------------------------------------------------
Config.Upgrades = {
	{
		Id = "Capacity",
		Name = "Большой рюкзак",
		Desc = "Влезает на 15 снега больше",
		MaxLevel = 10,
		Cost = function(level)
			return math.floor(60 * 1.6 ^ level)
		end,
	},
	{
		Id = "Boots",
		Name = "Зимние ботинки",
		Desc = "Бегаешь быстрее, сугробы не держат",
		MaxLevel = 5,
		Cost = function(level)
			return math.floor(150 * 1.8 ^ level)
		end,
	},
	{
		Id = "Contract",
		Name = "Договор с ЖКХ",
		Desc = "Платят на 10% больше за любой снег",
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
-- Подарки с неба: время от времени рядом с игроком на парашюте спускается
-- коробка. Кто первым откроет — монеты (Coins × RewardScale) или «Тёплый чай».
---------------------------------------------------------------------------
Config.Gifts = {
	IntervalMin = 150, -- секунды между подарками
	IntervalMax = 240,
	MaxActive = 2,     -- столько подарков одновременно лежит на карте
	Life = 120,        -- через столько секунд неоткрытый подарок исчезает
	FallTime = 6,      -- сколько секунд спускается на парашюте
	Height = 70,
	MinDist = 25,      -- от игрока, рядом с которым падает
	MaxDist = 70,
	Coins = 150,
	TeaChance = 0.2,
	NotifyRadius = 300,
}

---------------------------------------------------------------------------
-- Цели: ежедневная награда, задания дня, достижения
---------------------------------------------------------------------------
Config.DayOffsetHours = 3 -- новый день начинается в полночь по Москве (UTC+3)

-- Награда за вход по дням серии (по кругу). Умножается на RewardScale.
Config.DailyRewards = { 50, 100, 150, 250, 350, 500, 1000 }

-- «Тёплый чай»: если пропустил день, серия не сгорает, а тратится чашка.
-- Одна есть с начала, ещё одну дают за каждые 7 дней подряд и иногда в подарке с неба.
Config.StreakFreezeStart = 1
Config.StreakFreezeMax = 3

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
	{ Id = "Sell", Stat = "Sold", Text = "Сдай %s снега", Goal = 200, Reward = 150 },
	{ Id = "Blow", Stat = "Blown", Text = "Выдуй %s снега за забор", Goal = 250, Reward = 200, NeedsBlower = true },
	{ Id = "Clear", Stat = "Cleared", Text = "Дочисть участок %s раза", Goal = 2, Reward = 250 },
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
	{ Id = "Hatched", Stat = "Hatched", Name = "Коллекционер", Text = "Открой %s яиц",
		Tiers = { { 1, 500 }, { 10, 5000 }, { 50, 50000 }, { 200, 400000 } } },
}

-- Перерождение: доступно, когда открыт последний участок. Сбрасывает
-- монеты, инструменты, улучшения и участки; навсегда даёт +RebirthBonus
-- ко всем монетам за каждое перерождение.
Config.RebirthBonus = 0.5

function Config.RebirthZone()
	return "Airport"
end

function Config.RebirthMult(rebirths)
	return 1 + Config.RebirthBonus * (rebirths or 0)
end

-- Итоговый множитель монет игрока (ЖКХ × перерождения × питомцы)
function Config.CoinMult(data)
	return Config.ValueMult(data.Upgrades.Contract) * Config.RebirthMult(data.Stats and data.Stats.Rebirths)
		* Config.PetMult(data.Pets)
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
	-- значок — имя картинки из Icons, цвет — цвет надписи и префикса в чате
	[12103883284] = { Text = "Разработчик", Icon = "crown", Color = Color3.fromRGB(255, 212, 90) },
	[1184996846] = { Text = "Тестировщик", Icon = "flask", Color = Color3.fromRGB(130, 230, 140) }, -- walik23427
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
-- Обучение для новичка: цели по порядку, за каждую — награда. Done(data,
-- flags) — выполнено ли (flags.Full — ведро наполнялось). Target — куда
-- ведёт золотой луч: Zone:<Id>, Sell, Shop, Gate:<Id>.
---------------------------------------------------------------------------
Config.Tutorial = {
	{ Text = "Набей рюкзак снегом", Reward = 25, Target = "Zone:Path",
		Done = function(d, f)
			return f.Full == true or d.Stats.Sold > 0
		end },
	{ Text = "Отнеси снег на сдачу", Reward = 50, Target = "Sell",
		Done = function(d)
			return d.Stats.Sold > 0
		end },
	{ Text = "Купи широкую лопату", Reward = 100, Target = "Shop",
		Done = function(d)
			return d.Tools.WideShovel == true
		end },
	{ Text = "Открой задний двор", Reward = 150, Target = "Gate:Backyard",
		Done = function(d)
			return d.Zones.Backyard == true
		end },
	{ Text = "Купи снегоуборщик", Reward = 300, Target = "Shop",
		Done = function(d)
			return d.Tools.Blower == true
		end },
}

---------------------------------------------------------------------------
-- Жители с заданиями. Подходишь, жмёшь «Поговорить», берёшь задание,
-- выполняешь, возвращаешься за наградой. Задания идут по порядку.
--   Stat + Goal — набрать столько (считается с момента, когда взял):
--     Snow, Sold, Blown, Cleared, Earned, BlizzardSnow, Hatched, Trips
--   Tool — купить инструмент; Zone — открыть участок.
--   Reward умножается на RewardScale (как у заданий дня), ScaleGoal — и цель.
-- Look — цвета тела (кожа, куртка, штаны) и что надето (Hat).
---------------------------------------------------------------------------
Config.QuestNpcs = {
	{
		Id = "Grandma",
		Name = "Баба Нина",
		Role = "Соседка",
		Pos = Vector3.new(17, 0, -67),
		Yaw = math.pi,
		Look = { Skin = { 236, 196, 168 }, Coat = { 142, 56, 70 }, Pants = { 70, 62, 66 }, Hat = "Scarf" },
		Hello = "Ой, выручай! Снегу намело по колено",
		Bye = "Заходи ещё, пирожков напеку",
		AllDone = "Всё у меня чисто, спасибо тебе! Ты лучший помощник во дворе",
		Steps = {
			{ Text = "Убери %s снега", Stat = "Snow", Goal = 100, Reward = 200,
				Say = "Расчисти дорожку, а то я до магазина не дойду" },
			{ Text = "Сдай %s снега", Stat = "Sold", Goal = 300, Reward = 400,
				Say = "Снег надо куда-то девать. Неси его снеговику у грузовика" },
			{ Text = "Дочисть участок до конца %s раза", Stat = "Cleared", Goal = 3, Reward = 800,
				Say = "Мой дед всегда дочищал всё до последней снежинки. И ты так сможешь" },
			{ Text = "Убери %s снега", Stat = "Snow", Goal = 5000, Reward = 3000,
				Say = "Весь город на тебя смотрит. Покажи, на что способен" },
		},
	},
	{
		Id = "Mechanic",
		Name = "Петрович",
		Role = "Механик",
		Pos = Vector3.new(-27, 0, 18),
		Yaw = -math.pi / 2,
		Look = { Skin = { 226, 176, 140 }, Coat = { 236, 126, 40 }, Pants = { 46, 66, 108 }, Hat = "Cap" },
		Hello = "Здорово! Техника любит заботу, а снег любит технику",
		Bye = "Если что сломается, я тут",
		AllDone = "Лучшего водителя снегоуборки я не видел. Уважаю",
		Steps = {
			{ Text = "Купи снегоуборщик", Tool = "Blower", Reward = 500,
				Say = "Лопатой много не накопаешь. Возьми в лавке снегоуборщик" },
			{ Text = "Выдуй %s снега за забор", Stat = "Blown", Goal = 2000, Reward = 2500,
				Say = "Целься за ограду, тогда снег сразу превращается в монеты" },
			{ Text = "Открой Стадион", Zone = "Stadium", Reward = 6000,
				Say = "На стадионе снега тьма. Там развернёшься" },
			{ Text = "Купи мини-трактор", Tool = "Tractor", Reward = 30000,
				Say = "Пора на колёса. Мини-трактор сам гребёт и сам сдаёт снег" },
			{ Text = "Сдай %s снега", Stat = "Sold", Goal = 60000, Reward = 50000,
				Say = "Обкатай технику как следует" },
		},
	},
	{
		Id = "Driver",
		Name = "Саша",
		Role = "Водитель автобуса",
		-- За навесом со стороны города, на открытом месте: подходят из города,
		-- и камере за спиной игрока ничего не мешает
		Pos = Vector3.new(36, 0, 1.5),
		Yaw = math.pi, -- лицом к городу
		Look = { Skin = { 214, 164, 128 }, Coat = { 52, 84, 148 }, Pants = { 40, 42, 50 }, Hat = "DriverCap" },
		Hello = "Привет! Автобус ходит в горный посёлок. Садись в любое время",
		Bye = "Двери закрываются, следующая остановка горы",
		AllDone = "Ты теперь и в горах свой. Удачи на склонах!",
		Steps = {
			{ Text = "Съезди в горный посёлок", Stat = "Trips", Goal = 1, Reward = 600,
				Say = "Прокатись в горы: там озеро, лыжная база и подъёмник" },
			{ Text = "Заработай %s монет", Stat = "Earned", Goal = 20000, Reward = 4000, ScaleGoal = true,
				Say = "Участки в горах дорогие. Копи монеты" },
			{ Text = "Открой каток на озере", Zone = "Lake", Reward = 40000,
				Say = "Каток на озере ждёт. Там снег дороже, чем в городе" },
		},
	},
	{
		Id = "Instructor",
		Name = "Лена",
		Role = "Инструктор",
		Pos = Vector3.new(2072, 0, 12),
		Yaw = math.pi / 2,
		Look = { Skin = { 240, 200, 170 }, Coat = { 222, 52, 62 }, Pants = { 36, 40, 60 }, Hat = "Beanie" },
		Hello = "Привет! Склон закрыт, пока не расчистим базу",
		Bye = "Увидимся на склоне",
		AllDone = "Подъёмник работает, лыжники счастливы. Спасибо!",
		Steps = {
			{ Text = "Убери %s снега в метель", Stat = "BlizzardSnow", Goal = 3000, Reward = 20000,
				Say = "В метель снег дороже. Настоящие горцы её не боятся" },
			{ Text = "Открой лыжную базу", Zone = "SkiBase", Reward = 30000,
				Say = "На базе лыжи под снегом. Откопай нас" },
			{ Text = "Убери %s снега", Stat = "Snow", Goal = 100000, Reward = 40000,
				Say = "Склон большой, работы много" },
			{ Text = "Открой нижнюю станцию подъёмника", Zone = "LiftStation", Reward = 60000,
				Say = "Последний рывок. Расчисти станцию, и подъёмник поедет" },
		},
	},
}

function Config.GetQuestNpc(id)
	for _, n in ipairs(Config.QuestNpcs) do
		if n.Id == id then
			return n
		end
	end
	return nil
end

function Config.QuestStatValue(data, stat)
	if stat == "Snow" then
		return data.TotalSnow or 0
	end
	return data.Stats and data.Stats[stat] or 0
end

-- Состояние задания у жителя для игрока:
--   status: "offer" (можно взять), "active", "ready" (за наградой), "done" (всё)
--   step, progress, goal
function Config.QuestStatus(data, npcId)
	local npc = Config.GetQuestNpc(npcId)
	if not npc or not data then
		return "done"
	end
	local q = data.Quests and data.Quests[npcId] or {}
	local step = npc.Steps[q.Step or 1]
	if not step then
		return "done"
	end
	local goal = q.Goal or step.Goal or 1
	if not q.Active then
		-- купить то, что уже куплено (открыть открытое) не нужно: сразу награда
		if (step.Tool and data.Tools and data.Tools[step.Tool]) or (step.Zone and data.Zones and data.Zones[step.Zone]) then
			return "ready", step, 1, 1
		end
		if step.Stat and step.ScaleGoal then
			goal = math.floor(step.Goal * Config.RewardScale(data.Zones))
		end
		return "offer", step, 0, goal
	end
	local progress
	if step.Tool then
		progress, goal = (data.Tools and data.Tools[step.Tool]) and 1 or 0, 1
	elseif step.Zone then
		progress, goal = (data.Zones and data.Zones[step.Zone]) and 1 or 0, 1
	else
		progress = Config.QuestStatValue(data, step.Stat) - (q.Base or 0)
	end
	progress = math.clamp(progress, 0, goal)
	if progress >= goal - 1e-6 then
		return "ready", step, goal, goal
	end
	return "active", step, progress, goal
end

function Config.QuestReward(data, step)
	return math.floor(step.Reward * Config.RewardScale(data.Zones))
end

-- 1234567 → «1 234 567»
function Config.FormatNumber(n)
	local s = tostring(math.floor(n)):reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (s:gsub("^ ", ""))
end

function Config.QuestText(step, goal)
	if step.Text:find("%%s") then
		return string.format(step.Text, Config.FormatNumber(goal))
	end
	return step.Text
end

---------------------------------------------------------------------------
-- Питомцы. Яйца покупаются за монеты. Питомцы не теряются при
-- перерождении. Лучшие PetSlots питомцев сами надеваются, ходят за игроком
-- и складывают свои бонусы к монетам.
---------------------------------------------------------------------------
Config.PetSlots = 3

Config.Rarities = {
	Common = { Name = "Обычный", Color = Color3.fromRGB(220, 225, 235) },
	Rare = { Name = "Редкий", Color = Color3.fromRGB(110, 180, 255) },
	Epic = { Name = "Эпический", Color = Color3.fromRGB(190, 120, 255) },
	Legendary = { Name = "Легендарный", Color = Color3.fromRGB(255, 205, 70) },
}

Config.Pets = {
	{ Id = "Snowman", Name = "Снеговичок", Rarity = "Common", Bonus = 0.03 },
	{ Id = "Penguin", Name = "Пингвин", Rarity = "Common", Bonus = 0.05 },
	{ Id = "Bunny", Name = "Снежный зайчик", Rarity = "Rare", Bonus = 0.08 },
	{ Id = "Fox", Name = "Полярный лис", Rarity = "Rare", Bonus = 0.12 },
	{ Id = "Owl", Name = "Полярная сова", Rarity = "Epic", Bonus = 0.18 },
	{ Id = "Bear", Name = "Белый медвежонок", Rarity = "Epic", Bonus = 0.25 },
	{ Id = "Reindeer", Name = "Северный олень", Rarity = "Legendary", Bonus = 0.5 },
}

-- Chances — веса (сумма 100 = проценты)
Config.Eggs = {
	-- Color/Material — как яйцо выглядит на прилавке и в анимации открытия
	{ Id = "SnowEgg", Name = "Снежное яйцо", Price = 3000, Color = { 150, 200, 255 }, Material = "SmoothPlastic",
		Chances = { { "Snowman", 50 }, { "Penguin", 35 }, { "Bunny", 12 }, { "Fox", 3 } } },
	{ Id = "IceEgg", Name = "Ледяное яйцо", Price = 120000, Color = { 60, 220, 230 }, Material = "Glass",
		Chances = { { "Penguin", 30 }, { "Bunny", 30 }, { "Fox", 25 }, { "Owl", 12 }, { "Bear", 3 } } },
	{ Id = "NorthEgg", Name = "Северное яйцо", Price = 1500000, Color = { 255, 200, 80 }, Material = "Neon",
		Chances = { { "Fox", 35 }, { "Owl", 35 }, { "Bear", 24 }, { "Reindeer", 6 } } },
}

function Config.GetPet(id)
	for _, p in ipairs(Config.Pets) do
		if p.Id == id then
			return p
		end
	end
	return nil
end

function Config.GetEgg(id)
	for _, e in ipairs(Config.Eggs) do
		if e.Id == id then
			return e
		end
	end
	return nil
end

-- Какой питомец выпал: roll — число от 0 до 1
function Config.RollEgg(egg, roll)
	local total = 0
	for _, c in ipairs(egg.Chances) do
		total += c[2]
	end
	local x = roll * total
	for _, c in ipairs(egg.Chances) do
		x -= c[2]
		if x < 0 then
			return c[1]
		end
	end
	return egg.Chances[#egg.Chances][1]
end

-- Лучшие питомцы из коллекции { [Id] = сколько }: список Id, до PetSlots штук
function Config.BestPets(owned)
	local list = {}
	for _, p in ipairs(Config.Pets) do
		for _ = 1, math.min((owned and owned[p.Id]) or 0, Config.PetSlots) do
			table.insert(list, p)
		end
	end
	table.sort(list, function(a, b)
		return a.Bonus > b.Bonus
	end)
	local best = {}
	for i = 1, math.min(Config.PetSlots, #list) do
		best[i] = list[i].Id
	end
	return best
end

function Config.PetMult(owned)
	local m = 1
	for _, id in ipairs(Config.BestPets(owned)) do
		m += Config.GetPet(id).Bonus
	end
	return m
end

-- Модели питомцев из простых деталей. Начало координат — земля под
-- питомцем, перед смотрит в -Z. Shape: Ball (Size — диаметр),
-- Ellipsoid, Block, VCyl (вертикальный цилиндр: {диаметр, высота, диаметр}).
-- Rot — градусы по X, Y, Z. Neon = светится.
local WHITE = { 245, 248, 252 }
local BLACK = { 25, 25, 30 }
local ORANGE = { 255, 140, 40 }
local PINK = { 255, 150, 180 }
Config.PetModels = {
	Snowman = {
		{ Shape = "Ball", Size = { 1.4 }, Pos = { 0, 0.7, 0 }, Color = WHITE },
		{ Shape = "Ball", Size = { 1.0 }, Pos = { 0, 1.7, 0 }, Color = WHITE },
		{ Shape = "VCyl", Size = { 1.0, 0.2, 1.0 }, Pos = { 0, 1.28, 0 }, Color = { 220, 50, 50 } },
		{ Shape = "Ball", Size = { 0.13 }, Pos = { -0.18, 1.82, -0.44 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.13 }, Pos = { 0.18, 1.82, -0.44 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.14, 0.14, 0.5 }, Pos = { 0, 1.7, -0.62 }, Color = ORANGE },
		{ Shape = "Ball", Size = { 0.12 }, Pos = { 0, 0.95, -0.66 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.12 }, Pos = { 0, 0.65, -0.7 }, Color = BLACK },
		{ Shape = "VCyl", Size = { 1.0, 0.06, 1.0 }, Pos = { 0, 2.12, 0 }, Color = BLACK },
		{ Shape = "VCyl", Size = { 0.65, 0.45, 0.65 }, Pos = { 0, 2.36, 0 }, Color = BLACK },
	},
	Penguin = {
		{ Shape = "Ellipsoid", Size = { 1.1, 1.6, 1.0 }, Pos = { 0, 0.85, 0 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.85, 1.2, 0.5 }, Pos = { 0, 0.75, -0.3 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.24 }, Pos = { -0.2, 1.3, -0.38 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.24 }, Pos = { 0.2, 1.3, -0.38 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.11 }, Pos = { -0.2, 1.31, -0.49 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.11 }, Pos = { 0.2, 1.31, -0.49 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.2, 0.12, 0.38 }, Pos = { 0, 1.14, -0.55 }, Color = ORANGE },
		{ Shape = "Block", Size = { 0.3, 0.08, 0.42 }, Pos = { -0.25, 0.04, -0.2 }, Color = ORANGE },
		{ Shape = "Block", Size = { 0.3, 0.08, 0.42 }, Pos = { 0.25, 0.04, -0.2 }, Color = ORANGE },
		{ Shape = "Ellipsoid", Size = { 0.2, 0.85, 0.42 }, Pos = { -0.58, 0.85, 0 }, Rot = { 0, 0, -15 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.2, 0.85, 0.42 }, Pos = { 0.58, 0.85, 0 }, Rot = { 0, 0, 15 }, Color = BLACK },
	},
	Bunny = {
		{ Shape = "Ellipsoid", Size = { 1.0, 0.9, 1.2 }, Pos = { 0, 0.45, 0.1 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.8 }, Pos = { 0, 1.0, -0.4 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.2, 0.8, 0.12 }, Pos = { -0.16, 1.68, -0.32 }, Rot = { 0, 0, 10 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.2, 0.8, 0.12 }, Pos = { 0.16, 1.68, -0.32 }, Rot = { 0, 0, -10 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.1, 0.55, 0.05 }, Pos = { -0.16, 1.68, -0.39 }, Rot = { 0, 0, 10 }, Color = PINK },
		{ Shape = "Ellipsoid", Size = { 0.1, 0.55, 0.05 }, Pos = { 0.16, 1.68, -0.39 }, Rot = { 0, 0, -10 }, Color = PINK },
		{ Shape = "Ball", Size = { 0.12 }, Pos = { 0, 0.98, -0.8 }, Color = PINK },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { -0.18, 1.1, -0.74 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { 0.18, 1.1, -0.74 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.36 }, Pos = { 0, 0.5, 0.72 }, Color = WHITE },
	},
	Fox = {
		{ Shape = "Ellipsoid", Size = { 0.8, 0.8, 1.5 }, Pos = { 0, 0.75, 0.1 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.2, 0.5, 0.2 }, Pos = { -0.22, 0.25, -0.4 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.2, 0.5, 0.2 }, Pos = { 0.22, 0.25, -0.4 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.2, 0.5, 0.2 }, Pos = { -0.22, 0.25, 0.55 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.2, 0.5, 0.2 }, Pos = { 0.22, 0.25, 0.55 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.8, 0.7, 0.75 }, Pos = { 0, 1.2, -0.75 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.34, 0.3, 0.5 }, Pos = { 0, 1.08, -1.15 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.13 }, Pos = { 0, 1.12, -1.4 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { -0.18, 1.3, -1.08 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { 0.18, 1.3, -1.08 }, Color = BLACK },
		{ Shape = "Block", Size = { 0.3, 0.3, 0.12 }, Pos = { -0.24, 1.58, -0.7 }, Rot = { 0, 0, 45 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.3, 0.3, 0.12 }, Pos = { 0.24, 1.58, -0.7 }, Rot = { 0, 0, 45 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.5, 0.5, 1.2 }, Pos = { 0, 1.0, 1.05 }, Rot = { -30, 0, 0 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.36, 0.36, 0.45 }, Pos = { 0, 1.24, 1.47 }, Rot = { -30, 0, 0 }, Color = { 200, 215, 235 } },
	},
	Owl = {
		{ Shape = "Ellipsoid", Size = { 1.1, 1.4, 1.0 }, Pos = { 0, 0.75, 0 }, Color = WHITE },
		{ Shape = "Ball", Size = { 0.36 }, Pos = { -0.22, 1.12, -0.36 }, Color = { 255, 210, 60 } },
		{ Shape = "Ball", Size = { 0.36 }, Pos = { 0.22, 1.12, -0.36 }, Color = { 255, 210, 60 } },
		{ Shape = "Ball", Size = { 0.17 }, Pos = { -0.22, 1.12, -0.52 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.17 }, Pos = { 0.22, 1.12, -0.52 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.13, 0.22, 0.16 }, Pos = { 0, 0.94, -0.5 }, Color = { 60, 60, 60 } },
		{ Shape = "Block", Size = { 0.22, 0.22, 0.1 }, Pos = { -0.34, 1.42, -0.15 }, Rot = { 0, 0, 45 }, Color = WHITE },
		{ Shape = "Block", Size = { 0.22, 0.22, 0.1 }, Pos = { 0.34, 1.42, -0.15 }, Rot = { 0, 0, 45 }, Color = WHITE },
		{ Shape = "Ellipsoid", Size = { 0.22, 0.95, 0.7 }, Pos = { -0.55, 0.72, 0.05 }, Color = { 225, 230, 240 } },
		{ Shape = "Ellipsoid", Size = { 0.22, 0.95, 0.7 }, Pos = { 0.55, 0.72, 0.05 }, Color = { 225, 230, 240 } },
		{ Shape = "Ball", Size = { 0.09 }, Pos = { -0.66, 0.85, 0.1 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.09 }, Pos = { 0.66, 0.6, 0.0 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.09 }, Pos = { -0.2, 0.45, -0.44 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.09 }, Pos = { 0.15, 0.6, -0.47 }, Color = BLACK },
		{ Shape = "Block", Size = { 0.3, 0.06, 0.25 }, Pos = { -0.2, 0.03, -0.25 }, Color = ORANGE },
		{ Shape = "Block", Size = { 0.3, 0.06, 0.25 }, Pos = { 0.2, 0.03, -0.25 }, Color = ORANGE },
	},
	Bear = {
		{ Shape = "Ellipsoid", Size = { 1.3, 1.1, 1.7 }, Pos = { 0, 0.85, 0.1 }, Color = { 240, 240, 230 } },
		{ Shape = "VCyl", Size = { 0.45, 0.6, 0.45 }, Pos = { -0.38, 0.3, -0.45 }, Color = { 235, 235, 225 } },
		{ Shape = "VCyl", Size = { 0.45, 0.6, 0.45 }, Pos = { 0.38, 0.3, -0.45 }, Color = { 235, 235, 225 } },
		{ Shape = "VCyl", Size = { 0.45, 0.6, 0.45 }, Pos = { -0.38, 0.3, 0.6 }, Color = { 235, 235, 225 } },
		{ Shape = "VCyl", Size = { 0.45, 0.6, 0.45 }, Pos = { 0.38, 0.3, 0.6 }, Color = { 235, 235, 225 } },
		{ Shape = "Ball", Size = { 1.0 }, Pos = { 0, 1.45, -0.85 }, Color = { 240, 240, 230 } },
		{ Shape = "Ellipsoid", Size = { 0.5, 0.4, 0.4 }, Pos = { 0, 1.32, -1.28 }, Color = { 245, 245, 238 } },
		{ Shape = "Ball", Size = { 0.18 }, Pos = { 0, 1.42, -1.47 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.12 }, Pos = { -0.22, 1.6, -1.28 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.12 }, Pos = { 0.22, 1.6, -1.28 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.36 }, Pos = { -0.36, 1.9, -0.78 }, Color = { 240, 240, 230 } },
		{ Shape = "Ball", Size = { 0.36 }, Pos = { 0.36, 1.9, -0.78 }, Color = { 240, 240, 230 } },
	},
	Reindeer = {
		{ Shape = "Ellipsoid", Size = { 0.9, 0.9, 1.7 }, Pos = { 0, 1.3, 0.1 }, Color = { 140, 92, 55 } },
		{ Shape = "Ellipsoid", Size = { 0.7, 0.5, 1.2 }, Pos = { 0, 1.08, 0.1 }, Color = { 225, 205, 175 } },
		{ Shape = "Block", Size = { 0.18, 0.95, 0.18 }, Pos = { -0.24, 0.47, -0.5 }, Color = { 110, 72, 42 } },
		{ Shape = "Block", Size = { 0.18, 0.95, 0.18 }, Pos = { 0.24, 0.47, -0.5 }, Color = { 110, 72, 42 } },
		{ Shape = "Block", Size = { 0.18, 0.95, 0.18 }, Pos = { -0.24, 0.47, 0.65 }, Color = { 110, 72, 42 } },
		{ Shape = "Block", Size = { 0.18, 0.95, 0.18 }, Pos = { 0.24, 0.47, 0.65 }, Color = { 110, 72, 42 } },
		{ Shape = "Ellipsoid", Size = { 0.42, 0.9, 0.42 }, Pos = { 0, 1.85, -0.62 }, Rot = { -30, 0, 0 }, Color = { 140, 92, 55 } },
		{ Shape = "Ellipsoid", Size = { 0.5, 0.5, 0.85 }, Pos = { 0, 2.25, -0.95 }, Color = { 140, 92, 55 } },
		{ Shape = "Ball", Size = { 0.24 }, Pos = { 0, 2.2, -1.38 }, Color = { 255, 40, 40 }, Neon = true },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { -0.2, 2.36, -1.1 }, Color = BLACK },
		{ Shape = "Ball", Size = { 0.1 }, Pos = { 0.2, 2.36, -1.1 }, Color = BLACK },
		{ Shape = "Ellipsoid", Size = { 0.12, 0.28, 0.12 }, Pos = { -0.3, 2.45, -0.82 }, Rot = { 0, 0, 50 }, Color = { 140, 92, 55 } },
		{ Shape = "Ellipsoid", Size = { 0.12, 0.28, 0.12 }, Pos = { 0.3, 2.45, -0.82 }, Rot = { 0, 0, -50 }, Color = { 140, 92, 55 } },
		{ Shape = "Block", Size = { 0.08, 0.65, 0.08 }, Pos = { -0.22, 2.75, -0.88 }, Rot = { 0, 0, 25 }, Color = { 225, 205, 165 } },
		{ Shape = "Block", Size = { 0.08, 0.65, 0.08 }, Pos = { 0.22, 2.75, -0.88 }, Rot = { 0, 0, -25 }, Color = { 225, 205, 165 } },
		{ Shape = "Block", Size = { 0.08, 0.32, 0.08 }, Pos = { -0.42, 2.92, -0.88 }, Rot = { 0, 0, 70 }, Color = { 225, 205, 165 } },
		{ Shape = "Block", Size = { 0.08, 0.32, 0.08 }, Pos = { 0.42, 2.92, -0.88 }, Rot = { 0, 0, -70 }, Color = { 225, 205, 165 } },
		{ Shape = "Block", Size = { 0.08, 0.3, 0.08 }, Pos = { -0.26, 2.95, -1.0 }, Rot = { -40, 0, 10 }, Color = { 225, 205, 165 } },
		{ Shape = "Block", Size = { 0.08, 0.3, 0.08 }, Pos = { 0.26, 2.95, -1.0 }, Rot = { -40, 0, -10 }, Color = { 225, 205, 165 } },
		{ Shape = "Ball", Size = { 0.25 }, Pos = { 0, 1.5, 0.95 }, Color = WHITE },
	},
}

---------------------------------------------------------------------------
-- Звуки и музыка. Только бесплатные библиотеки, которые Roblox разрешает
-- во всех играх: Pro Sound Effects, APM Music, DistroKid, сам Roblox.
-- Что все звуки грузятся, проверяет tests/sounds.luau.
---------------------------------------------------------------------------
Config.Sounds = {
	Scoop = { Ids = { 9119317907, 9119318062 }, Volume = 0.45, Gap = 0.12, Range = 70 }, -- лопата в снегу
	Land = { Ids = { 9119310905, 9119310356 }, Volume = 0.3, Gap = 0.3, Range = 90 }, -- снег падает
	Blower = { Ids = { 9116247699 }, Volume = 0.3, Looped = true }, -- мотор снегоуборщика
	Engine = { Ids = { 9116247699 }, Volume = 0.22, Range = 90 }, -- мотор техники (тот же мотор, ниже тоном)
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
