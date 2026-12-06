-- Сервер «Разгребать Снег». Вынесен в модуль, чтобы его можно было
-- запустить из облачного теста (tools/cloud_test.py): там скрипты плейса
-- сами не стартуют.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService = require(script.Parent.DataService)
local WorldBuilder = require(script.Parent.WorldBuilder)
local SnowService = require(script.Parent.SnowService)
local ToolService = require(script.Parent.ToolService)
local ShopService = require(script.Parent.ShopService)
local GoalsService = require(script.Parent.GoalsService)
local TitleService = require(script.Parent.TitleService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local PetService = require(script.Parent.PetService)
local TutorialService = require(script.Parent.TutorialService)
local TravelService = require(script.Parent.TravelService)
local QuestService = require(script.Parent.QuestService)
local GiftService = require(script.Parent.GiftService)
local Analytics = require(script.Parent.Analytics)

local Main = {}
local started = nil

-- Возвращает зависимости (сервисы и Remotes) — пригодится тестам.
function Main.Start()
	if started then
		return started
	end

	---------------------------------------------------------------------------
	-- Remotes
	---------------------------------------------------------------------------
	local remotesFolder = Instance.new("Folder")
	remotesFolder.Name = "Remotes"
	local Remotes = {}
	for _, name in ipairs({ "UseTool", "Fx", "Notify", "OpenShop", "State", "SetSetting", "Track" }) do
		local r = Instance.new("RemoteEvent")
		r.Name = name
		r.Parent = remotesFolder
		Remotes[name] = r
	end
	for _, name in ipairs({ "ShopAction", "GetState", "Quest" }) do
		local r = Instance.new("RemoteFunction")
		r.Name = name
		r.Parent = remotesFolder
		Remotes[name] = r
	end

	---------------------------------------------------------------------------
	-- Мир
	---------------------------------------------------------------------------
	local zonesFolder = WorldBuilder.Build()
	SnowService.Init(zonesFolder)
	remotesFolder.Parent = ReplicatedStorage -- клиенты начинают работу, когда мир готов

	local deps = {
		DataService = DataService,
		SnowService = SnowService,
		ToolService = ToolService,
		GoalsService = GoalsService,
		LeaderboardService = LeaderboardService,
		PetService = PetService,
		TravelService = TravelService,
		QuestService = QuestService,
		GiftService = GiftService,
		Remotes = Remotes,
	}
	GoalsService.Init(deps)
	PetService.Init(deps)
	TutorialService.Init(deps)
	LeaderboardService.Init(deps)
	ToolService.Init(deps)
	ShopService.Init(deps)
	TravelService.Init(deps)
	QuestService.Init(deps)
	GiftService.Init(deps)
	DataService.Start()
	SnowService.Start()

	---------------------------------------------------------------------------
	-- Синхронизация данных с клиентом
	---------------------------------------------------------------------------
	local function snapshot(data)
		return {
			Coins = math.floor(data.Coins),
			TotalSnow = math.floor(data.TotalSnow),
			Tools = data.Tools,
			Upgrades = data.Upgrades,
			Zones = data.Zones,
			Stats = data.Stats,
			Achievements = data.Achievements,
			Daily = data.Daily,
			Settings = data.Settings,
			Pets = data.Pets,
			Tutorial = data.Tutorial,
			Quests = data.Quests,
			Visited = data.Visited,
		}
	end

	DataService.OnChanged(function(player, data)
		Remotes.State:FireClient(player, snapshot(data))
	end)

	-- Настройки игрока (музыка, звуки) — сохраняются вместе с прогрессом
	Remotes.SetSetting.OnServerEvent:Connect(function(player, key, value)
		local data = DataService.Get(player)
		if data and (key == "Music" or key == "Sfx" or key == "FavAsked") and type(value) == "boolean" then
			data.Settings[key] = value
		end
	end)

	-- События с клиента для аналитики (приглашения, избранное)
	local TRACKED = { InviteOpened = true, InviteSent = true, FavoritePrompt = true, Favorited = true }
	local trackCount = {}
	Remotes.Track.OnServerEvent:Connect(function(player, name, value)
		if type(name) ~= "string" or not TRACKED[name] then
			return
		end
		trackCount[player] = (trackCount[player] or 0) + 1
		if trackCount[player] > 30 then
			return -- не даём клиенту засыпать аналитику
		end
		value = type(value) == "number" and math.clamp(math.floor(value), 1, 100) or 1
		Analytics.Custom(player, name, value)
	end)
	Players.PlayerRemoving:Connect(function(player)
		trackCount[player] = nil
	end)

	Remotes.GetState.OnServerInvoke = function(player)
		local data = DataService.Get(player)
		local waited = 0
		while not data and waited < 10 and player.Parent do
			waited = waited + task.wait(0.2)
			data = DataService.Get(player)
		end
		return data and snapshot(data) or nil
	end

	---------------------------------------------------------------------------
	-- Бонус за очищенный участок
	---------------------------------------------------------------------------
	SnowService.OnZoneCleared(function(zone, contributors)
		for player, _ in pairs(contributors) do
			local data = player.Parent and DataService.Get(player)
			if data then
				local bonus = math.floor(zone.cfg.Bonus * Config.CoinMult(data))
				DataService.AddCoins(player, bonus)
				Analytics.Earn(player, bonus, data.Coins, "Gameplay", "ZoneCleared")
				Remotes.Fx:FireClient(player, "coins", bonus)
				Remotes.Notify:FireClient(player,
					string.format("%s чистый. Бонус +%d монет", zone.cfg.Name, bonus), "big", "zone")
				GoalsService.Record(player, { Cleared = 1, Earned = bonus })
			end
		end
		Remotes.Fx:FireAllClients("cleared", zone.cfg.Center, zone.cfg.Size)
	end)

	---------------------------------------------------------------------------
	-- Метель
	---------------------------------------------------------------------------
	task.spawn(function()
		local b = Config.Blizzard
		while true do
			task.wait(math.random(b.MinInterval, b.MaxInterval))
			SnowService.SetBlizzard(true)
			Remotes.Notify:FireAllClients(
				string.format("Метель. Снега больше, и он дороже в %.1f раза", b.ValueMult), "big", "snowflake")
			task.wait(b.Duration)
			SnowService.SetBlizzard(false)
			Remotes.Notify:FireAllClients("Метель стихла", "info", "snowflake")
		end
	end)

	---------------------------------------------------------------------------
	-- Игроки
	---------------------------------------------------------------------------
	local function onPlayerAdded(player)
		if not DataService.Load(player) or not player.Parent then
			return
		end
		ToolService.AddPlayer(player)
		TitleService.AddPlayer(player)
		PetService.Refresh(player)
		TutorialService.AddPlayer(player)
		DataService.Changed(player)
		GoalsService.OnJoin(player)
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	Players.PlayerRemoving:Connect(function(player)
		ToolService.RemovePlayer(player)
		TutorialService.RemovePlayer(player)
		LeaderboardService.SubmitPlayer(player)
		DataService.Release(player)
	end)

	started = deps
	return deps
end

return Main
