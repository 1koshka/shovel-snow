-- Покупки: инструменты, улучшения, открытие участков.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Analytics = require(script.Parent.Analytics)

local ShopService = {}

local DataService
local ToolService
local GoalsService
local PetService
local Remotes

local function buyTool(player, data, id)
	local cfg = Config.GetTool(id)
	if not cfg then
		return false, "Нет такого инструмента"
	end
	if data.Tools[id] then
		return false, "Уже куплено"
	end
	if data.Coins < cfg.Price then
		return false, "Не хватает монет"
	end
	data.Coins = data.Coins - cfg.Price
	data.Tools[id] = true
	DataService.Changed(player)
	ToolService.GiveOwnedTools(player)
	return true, "Куплено: " .. cfg.Name
end

local function buyUpgrade(player, data, id)
	local cfg = Config.GetUpgrade(id)
	if not cfg then
		return false, "Нет такого улучшения"
	end
	local level = data.Upgrades[id] or 0
	if level >= cfg.MaxLevel then
		return false, "Максимальный уровень"
	end
	local cost = cfg.Cost(level)
	if data.Coins < cost then
		return false, "Не хватает монет"
	end
	data.Coins = data.Coins - cost
	data.Upgrades[id] = level + 1
	DataService.Changed(player)
	ToolService.RefreshLoad(player)
	return true, string.format("%s: уровень %d", cfg.Name, level + 1)
end

local function unlockZone(player, data, id)
	local cfg = Config.GetZone(id)
	if not cfg then
		return false, "Нет такого участка"
	end
	if data.Zones[id] then
		return false, "Участок уже открыт"
	end
	if data.Coins < cfg.Price then
		return false, string.format("Нужно %d монет", cfg.Price)
	end
	data.Coins = data.Coins - cfg.Price
	data.Zones[id] = true
	DataService.Changed(player)
	return true, "Открыт участок «" .. cfg.Name .. "»!"
end

-- Ядро перерождения: меняет только таблицу данных (проверяется тестами).
function ShopService.ApplyRebirth(data)
	local need = Config.GetZone(Config.RebirthZone())
	if not data.Zones[need.Id] then
		return false, "Сначала открой участок «" .. need.Name .. "»"
	end
	data.Coins = 0
	data.Tools = { Shovel = true }
	data.Upgrades = { Capacity = 0, Boots = 0, Contract = 0 }
	data.Zones = { [Config.Zones[1].Id] = true }
	data.Stats.Rebirths = (data.Stats.Rebirths or 0) + 1
	local n = data.Stats.Rebirths
	return true, string.format("♻ Перерождение %d! Теперь все монеты ×%s", n,
		tostring(Config.RebirthMult(n)))
end

local function rebirth(player, data)
	local ok, msg = ShopService.ApplyRebirth(data)
	if ok then
		ToolService.ResetForRebirth(player)
		DataService.Changed(player)
		GoalsService.Record(player, {}) -- проверить достижение «Феникс»
	end
	return ok, msg
end

local actions = {
	BuyTool = buyTool,
	BuyUpgrade = buyUpgrade,
	UnlockZone = unlockZone,
	Rebirth = rebirth,
	HatchEgg = function(player, data, id)
		return PetService.HatchFor(player, data, id)
	end,
}

function ShopService.Handle(player, action, id)
	local data = DataService.Get(player)
	local fn = actions[action]
	if not data or not fn or type(id) ~= "string" then
		return false, "Ошибка"
	end
	local before = data.Coins
	local ok, msg, a, b = fn(player, data, id)
	if ok then
		if action == "Rebirth" then
			Analytics.Custom(player, "Rebirth", data.Stats.Rebirths)
		elseif data.Coins < before then
			Analytics.Spend(player, before - data.Coins, data.Coins, action .. ":" .. id)
		end
		if action == "UnlockZone" then
			for i, z in ipairs(Config.Zones) do
				if z.Id == id then
					Analytics.Custom(player, "ZoneUnlocked", i)
				end
			end
		end
	end
	return ok, msg, a, b
end

function ShopService.Init(deps)
	DataService = deps.DataService
	ToolService = deps.ToolService
	GoalsService = deps.GoalsService
	PetService = deps.PetService
	Remotes = deps.Remotes

	Remotes.ShopAction.OnServerInvoke = function(player, action, id)
		return ShopService.Handle(player, action, id)
	end

	-- Прилавок магазина открывает окно
	local function hookShop(p, tab)
		local pp = p:FindFirstChildOfClass("ProximityPrompt")
		if pp then
			pp.Triggered:Connect(function(player)
				Remotes.OpenShop:FireClient(player, tab)
			end)
		end
	end
	for _, p in ipairs(CollectionService:GetTagged("ShopPoint")) do
		hookShop(p)
	end
	for _, p in ipairs(CollectionService:GetTagged("PetShopPoint")) do
		hookShop(p, "Pets")
	end

	-- Ледяные ворота участков
	for _, pp in ipairs(workspace:WaitForChild("Zones"):GetDescendants()) do
		if pp:IsA("ProximityPrompt") and pp.Name == "UnlockPrompt" then
			pp.Triggered:Connect(function(player)
				local ok, msg = ShopService.Handle(player, "UnlockZone", pp:GetAttribute("ZoneId"))
				Remotes.Notify:FireClient(player, msg, ok and "good" or "warn")
			end)
		end
	end
end

return ShopService
