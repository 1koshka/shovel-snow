-- Аналитика Roblox (Creator Hub → Analytics): воронка обучения, монеты
-- (откуда пришли и на что потрачены) и свои события.
--
-- Все вызовы AnalyticsService завёрнуты в pcall: ошибка аналитики не должна
-- ломать игру. Для тестов события ещё и складываются в Analytics.Log.

local AnalyticsService = game:GetService("AnalyticsService")

local Analytics = {}

Analytics.Log = {} -- последние события (для тестов)
local MAX_LOG = 200

local function remember(e)
	table.insert(Analytics.Log, e)
	if #Analytics.Log > MAX_LOG then
		table.remove(Analytics.Log, 1)
	end
end

local function txType(name)
	local ok, item = pcall(function()
		return Enum.AnalyticsEconomyTransactionType[name]
	end)
	return ok and item and item.Name or name
end

local function call(fn, ...)
	local args = table.pack(...)
	task.spawn(function()
		pcall(fn, AnalyticsService, table.unpack(args, 1, args.n))
	end)
end

-- Шаг воронки обучения: 1 — зашёл впервые, дальше — выполненные цели.
function Analytics.Onboarding(player, step, name)
	remember({ Kind = "Onboarding", Player = player, Step = step, Name = name })
	call(AnalyticsService.LogOnboardingFunnelStepEvent, player, step, name)
end

-- Монеты пришли. kind — Gameplay / Onboarding / TimedReward, sku — откуда.
function Analytics.Earn(player, amount, balance, kind, sku)
	if amount <= 0 then
		return
	end
	remember({ Kind = "Earn", Player = player, Amount = amount, Balance = balance, Type = kind, Sku = sku })
	call(AnalyticsService.LogEconomyEvent, player, Enum.AnalyticsEconomyFlowType.Source, "Coins",
		amount, balance, txType(kind), sku)
end

-- Монеты потрачены (покупка в магазине).
function Analytics.Spend(player, amount, balance, sku)
	if amount <= 0 then
		return
	end
	remember({ Kind = "Spend", Player = player, Amount = amount, Balance = balance, Sku = sku })
	call(AnalyticsService.LogEconomyEvent, player, Enum.AnalyticsEconomyFlowType.Sink, "Coins",
		amount, balance, txType("Shop"), sku)
end

function Analytics.Custom(player, name, value)
	remember({ Kind = "Custom", Player = player, Name = name, Value = value })
	call(AnalyticsService.LogCustomEvent, player, name, value or 1)
end

return Analytics
