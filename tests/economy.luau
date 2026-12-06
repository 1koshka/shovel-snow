-- Модель экономики: виртуальный игрок копит монеты, покупает инструменты,
-- улучшения и участки. Проверяет, что до Аэропорта (участок для перерождения) ≥ 3 часов игры,
-- и печатает таймлайн (в logs). Цифры берутся из настоящего Config.
--
-- Допущения (грубые, но одинаковые для всех версий баланса):
--  • игрок работает на участке, где сейчас больше всего монет в секунду;
--  • лопата: снег в ведро, потом поход к контейнеру и обратно;
--  • снегоуборщик: половина снега улетает за участок (остальное — в сугробы);
--  • живой игрок работает на 60% от идеала (отвлекается, ходит, ошибается);
--  • покупки: участок — как только хватает; иначе самое дешёвое полезное,
--    если оно стоит меньше трети следующего участка;
--  • яйца: каждое — не больше EGG_LIMIT раз за забег (по тому же правилу),
--    питомцы выпадают по настоящим шансам (фиксированный seed) и остаются
--    после перерождения.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TARGET_HOURS = 3
local HUMAN = 0.6
local BLOW_AIM = 0.5
local DT = 1
local MAX_TIME = 12 * 3600
local EGG_LIMIT = 5

local results = { passed = {}, failed = {}, logs = {} }
local function log(fmt, ...)
	table.insert(results.logs, string.format(fmt, ...))
end
local function hms(t)
	return string.format("%d:%02d", math.floor(t / 3600), math.floor(t % 3600 / 60))
end

-- Средние множители метели
local b = Config.Blizzard
local cycle = (b.MinInterval + b.MaxInterval) / 2 + b.Duration
local blizzFrac = b.Duration / cycle
local snowfallAvg = 1 + (b.SnowfallMult - 1) * blizzFrac
local valueAvg = 1 + (b.ValueMult - 1) * blizzFrac

local function simulate(rebMult, verbose, startPets)
	local zones = {}
	for _, cfg in ipairs(Config.Zones) do
		local cs = cfg.CellSize
		local n = (cfg.Size.X / cs) * (cfg.Size.Y / cs)
		local cv = cs * cs / 4
		local initial = n * Config.MaxDepth * 0.68 * cv
		table.insert(zones, {
			cfg = cfg,
			n = n,
			cv = cv,
			stock = initial,
			initial = initial,
			max = n * Config.MaxDepth * cv,
			regen = cfg.Snowfall * n * cv * snowfallAvg,
			armed = true,
			restUntil = 0,
		})
	end

	local p = { coins = 0, tools = { Shovel = true }, up = { Capacity = 0, Boots = 0, Contract = 0 },
		pets = table.clone(startPets or {}), eggs = {} }
	local rng = Random.new(12345)

	local function rateOn(z, tool)
		local depth = z.stock / (z.n * z.cv)
		local cs = z.cfg.CellSize
		if tool.Kind == "Scoop" or tool.Kind == "Plow" then
			local r = tool.Radius + cs / 2
			local cells = math.pi * r * r / (cs * cs)
			local rate = cells * math.min(tool.Amount, depth) * z.cv / tool.Cooldown
			if rate <= 0 then
				return 0
			end
			local cap = Config.Capacity(p.up.Capacity) * (tool.Hopper or 1)
			local speed = (tool.Speed or Config.BaseWalkSpeed) + Config.WalkSpeedPerBoots * p.up.Boots
			local trip = 2 * (z.cfg.Size.Y / 2 + 6) / speed + 1.5
			return cap / (cap / rate + trip)
		else
			local cells = tool.Reach * 2 * tool.Radius / (cs * cs)
			return cells * math.min(tool.Amount, depth) * z.cv / tool.Cooldown * BLOW_AIM
		end
	end

	local function best()
		local bestZ, bestRate, bestIncome = nil, 0, 0
		for _, z in ipairs(zones) do
			if z.cfg.Price == 0 or p.zones and p.zones[z.cfg.Id] then
				for id in pairs(p.tools) do
					local tool = Config.GetTool(id)
					local r = rateOn(z, tool) * HUMAN
					local income = r * z.cfg.SnowValue
					if income > bestIncome then
						bestZ, bestRate, bestIncome = z, r, income
					end
				end
			end
		end
		return bestZ, bestRate
	end

	p.zones = { [Config.Zones[1].Id] = true }

	local function nextZone()
		for _, z in ipairs(Config.Zones) do
			if not p.zones[z.Id] then
				return z
			end
		end
		return nil
	end

	local function cheapestOther()
		local item, cost = nil, math.huge
		for _, t in ipairs(Config.Tools) do
			if not p.tools[t.Id] and t.Price < cost then
				item, cost = { kind = "tool", id = t.Id, name = t.Name }, t.Price
			end
		end
		for _, e in ipairs(Config.Eggs) do
			if (p.eggs[e.Id] or 0) < EGG_LIMIT and e.Price < cost then
				item, cost = { kind = "egg", id = e.Id, egg = e }, e.Price
			end
		end
		for _, u in ipairs(Config.Upgrades) do
			local lvl = p.up[u.Id]
			if lvl < u.MaxLevel then
				local c = u.Cost(lvl)
				if c < cost then
					item, cost = { kind = "up", id = u.Id, name = u.Name .. " " .. (lvl + 1) }, c
				end
			end
		end
		return item, cost
	end

	local t = 0
	local unlockedAt = {}
	local everythingAt = nil
	local lastLoggedTool = {}
	while t < MAX_TIME do
		-- снегопад
		for _, z in ipairs(zones) do
			if t >= z.restUntil then
				z.stock = math.min(z.max, z.stock + z.regen * DT)
			end
			if not z.armed and z.stock > 0.4 * z.initial then
				z.armed = true
			end
		end
		-- работа
		local z, rate = best()
		if z then
			local took = math.min(rate * DT, z.stock)
			z.stock -= took
			local mult = Config.ValueMult(p.up.Contract) * rebMult * Config.PetMult(p.pets)
			p.coins += took * Config.CoinsPerUnit * z.cfg.SnowValue * valueAvg * mult
			if z.armed and z.stock < 0.05 * z.initial then
				z.armed = false
				z.restUntil = t + Config.ZoneRestTime
				p.coins += z.cfg.Bonus * mult
			end
		end
		-- покупки
		local nz = nextZone()
		if nz and p.coins >= nz.Price then
			p.coins -= nz.Price
			p.zones[nz.Id] = true
			unlockedAt[nz.Id] = t
			if verbose then
				log("%s  открыт «%s»", hms(t), nz.Name)
			end
		else
			local item, cost = cheapestOther()
			if item and p.coins >= cost and (not nz or cost < nz.Price / 3) then
				p.coins -= cost
				if item.kind == "tool" then
					p.tools[item.id] = true
					if verbose then
						log("%s  куплен инструмент «%s»", hms(t), item.name)
					end
				elseif item.kind == "egg" then
					p.eggs[item.id] = (p.eggs[item.id] or 0) + 1
					local pet = Config.RollEgg(item.egg, rng:NextNumber())
					p.pets[pet] = (p.pets[pet] or 0) + 1
					if verbose then
						log("%s  %s → %s (питомцы ×%.2f)", hms(t), item.egg.Name, pet, Config.PetMult(p.pets))
					end
				else
					p.up[item.id] += 1
				end
			elseif not item and not nz and not everythingAt then
				everythingAt = t
			end
		end
		if everythingAt then
			break
		end
		t += DT
	end
	return unlockedAt[Config.RebirthZone()], everythingAt, p
end

local last = Config.GetZone(Config.RebirthZone())
local finalAt, everythingAt, p = simulate(1, true)
log("Последний участок «%s»: %s", last.Name, finalAt and hms(finalAt) or "не открыт за 12 ч")
log("Всё куплено: %s", everythingAt and hms(everythingAt) or "нет за 12 ч")
log("Улучшения в конце: ведро %d, ботинки %d, ЖКХ %d; питомцы ×%.2f", p.up.Capacity, p.up.Boots,
	p.up.Contract, Config.PetMult(p.pets))
local pets = p.pets
local rebirthTimes = {}
for r = 1, 3 do
	local f, _, pr = simulate(Config.RebirthMult(r), false, pets)
	pets = pr.pets
	rebirthTimes[r] = f
	log("После %d перерожд. (монеты ×%s, питомцы ×%.2f): «%s» за %s", r, tostring(Config.RebirthMult(r)),
		Config.PetMult(pets), last.Name, f and hms(f) or ">12 ч")
end

local ok = finalAt ~= nil and finalAt >= TARGET_HOURS * 3600
table.insert(ok and results.passed or results.failed,
	string.format("до последнего участка ≥ %d ч (сейчас %s)", TARGET_HOURS, finalAt and hms(finalAt) or ">12 ч"))
local f1 = rebirthTimes[1]
table.insert((f1 and f1 < finalAt and f1 > 3600) and results.passed or results.failed,
	"после перерождения быстрее, но не меньше часа")
return results
