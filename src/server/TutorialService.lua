-- Обучение новичка (Config.Tutorial). data.Tutorial — номер текущей цели;
-- больше #Config.Tutorial — пройдено.
--
-- Ядро Check работает только с данными (tests/tutorial.luau). При входе
-- проверка «тихая»: старые игроки, которые всё это уже сделали, проходят
-- обучение без наград и сообщений.

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TutorialService = {}

local DataService
local Remotes
local fullFlag = {} -- [player] = true, если ведро уже наполнялось

-- Продвигает обучение, пока цели выполнены. Возвращает события { Text, Reward }.
function TutorialService.Check(data, flags, silent)
	local events = {}
	local steps = Config.Tutorial
	while (data.Tutorial or 1) <= #steps do
		local step = steps[data.Tutorial]
		if not step.Done(data, flags or {}) then
			break
		end
		data.Tutorial += 1
		if not silent then
			data.Coins += step.Reward
			table.insert(events, { Text = string.format("🎯 Цель выполнена: +%d монет", step.Reward),
				Reward = step.Reward })
			if data.Tutorial > #steps then
				table.insert(events, { Text = "🎓 Обучение пройдено! Дальше — задания 📋 и питомцы 🐾", Reward = 0 })
			end
		end
	end
	return events
end

local function run(player, silent)
	local data = DataService.Get(player)
	if not data or (data.Tutorial or 1) > #Config.Tutorial then
		return
	end
	local events = TutorialService.Check(data, { Full = fullFlag[player] }, silent)
	if #events > 0 then
		local total = 0
		for _, e in ipairs(events) do
			Remotes.Notify:FireClient(player, e.Text, "big")
			total += e.Reward
		end
		if total > 0 then
			Remotes.Fx:FireClient(player, "coins", total)
		end
		DataService.Changed(player)
	elseif silent then
		DataService.Changed(player)
	end
end

function TutorialService.AddPlayer(player)
	run(player, true)
	local function onLoad()
		local load = player:GetAttribute("Load") or 0
		local cap = player:GetAttribute("Capacity") or math.huge
		if not fullFlag[player] and load >= cap - 0.05 then
			fullFlag[player] = true
			run(player, false)
		end
	end
	player:GetAttributeChangedSignal("Load"):Connect(onLoad)
end

function TutorialService.RemovePlayer(player)
	fullFlag[player] = nil
end

function TutorialService.Init(deps)
	DataService = deps.DataService
	Remotes = deps.Remotes
	DataService.OnChanged(function(player, data)
		if (data.Tutorial or 1) <= #Config.Tutorial then
			run(player, false)
		end
	end)
end

return TutorialService
