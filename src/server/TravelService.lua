-- Автобус между городом и горным посёлком: кнопка на двери автобуса,
-- экран затемняется, игрок оказывается у остановки в другом месте.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TravelService = {}

local DataService, GoalsService, Remotes
local busy = {} -- [player] = os.clock() последней поездки
local FADE = 0.45
local COOLDOWN = 3

function TravelService.ArrivalFor(regionId)
	for _, a in ipairs(CollectionService:GetTagged("Arrival")) do
		if a:GetAttribute("Region") == regionId and a:IsDescendantOf(workspace) then
			return a
		end
	end
	return nil
end

-- Куда поставить персонажа: у точки прибытия, чуть разбросав (вдруг едут вдвоём)
function TravelService.Destination(regionId, extraHeight)
	local a = TravelService.ArrivalFor(regionId)
	if not a then
		return nil
	end
	local jitter = Vector3.new(math.random(-20, 20) / 10, 0, math.random(-10, 10) / 10)
	return a.CFrame + jitter + Vector3.new(0, 3.2 + (extraHeight or 0), 0)
end

function TravelService.Travel(player, regionId)
	local region = Config.GetRegion(regionId)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if not region or not hum or hum.Health <= 0 then
		return false
	end
	local now = os.clock()
	if busy[player] and now - busy[player] < COOLDOWN then
		return false
	end
	busy[player] = now
	local lift = 0
	local base = hum:GetAttribute("BaseHipHeight")
	if base then
		lift = hum.HipHeight - base -- сидит в технике
	end
	local dest = TravelService.Destination(regionId, lift)
	if not dest then
		return false
	end
	Remotes.Fx:FireClient(player, "travel", region.Name)
	task.delay(FADE, function()
		if player.Parent and player.Character == char and hum.Health > 0 then
			char:PivotTo(dest)
			local data = DataService.Get(player)
			if data then
				data.Visited = data.Visited or {}
				local first = not data.Visited[regionId]
				data.Visited[regionId] = true
				GoalsService.Record(player, { Trips = 1 })
				DataService.Changed(player)
				if first and regionId ~= "Town" then
					Remotes.Notify:FireClient(player, region.Name .. ". Здесь снег дороже, но и участки дороже",
						"big", "zone")
				end
			end
		end
	end)
	return true
end

function TravelService.Init(deps)
	DataService = deps.DataService
	GoalsService = deps.GoalsService
	Remotes = deps.Remotes
	local function hook(door)
		local pp = door:FindFirstChild("TravelPrompt")
		if pp then
			pp.Triggered:Connect(function(player)
				TravelService.Travel(player, pp:GetAttribute("To"))
			end)
		end
	end
	for _, d in ipairs(CollectionService:GetTagged("BusDoor")) do
		hook(d)
	end
	CollectionService:GetInstanceAddedSignal("BusDoor"):Connect(hook)
	Players.PlayerRemoving:Connect(function(p)
		busy[p] = nil
	end)
end

return TravelService
