-- Облачный тест таблиц рекордов и титулов. Пишет в отдельные хранилища
-- Test_Leaders_*, настоящие рекорды не трогает.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DataStoreService = game:GetService("DataStoreService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local server = ServerScriptService:WaitForChild("Server")
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local LB = require(server:WaitForChild("LeaderboardService"))
local Titles = require(server:WaitForChild("TitleService"))

local prefix = "Test_Leaders_" .. math.random(1, 1e6) .. "_"
LB._SetPrefix(prefix)
local now = os.time()
local week = Config.Week(now)

local ok, err = pcall(function()
	-- Неделя начинается в понедельник по Москве
	local monday = 1767560400 -- 2026-01-05 00:00 MSK (понедельник)
	check("понедельник — новая неделя", Config.Week(monday) == Config.Week(monday - 1) + 1)
	check("внутри недели номер один", Config.Week(monday) == Config.Week(monday + 6 * 86400 + 3600))

	-- Запись и чтение (UserId 1 = Roblox, 156 = builderman — у них есть имена)
	LB.Submit(1, { TotalSnow = 500, Weekly = { Week = week, Snow = 50 } }, now)
	LB.Submit(156, { TotalSnow = 900, Weekly = { Week = week, Snow = 10 } }, now)
	LB.Submit(2, { TotalSnow = 0, Weekly = { Week = week - 1, Snow = 999 } }, now)
	task.wait(1)
	local all = LB.FetchTop("AllTime", now)
	check("топ за всё время прочитан", all ~= nil)
	check("порядок по убыванию", all and #all == 2 and all[1].UserId == 156 and all[2].UserId == 1,
		all and #all)
	check("ноль не записывается", all and #all == 2)
	local wk = LB.FetchTop("Week", now)
	check("недельный топ", wk and #wk == 2 and wk[1].UserId == 1 and wk[1].Score == 50, wk and #wk)

	-- Доски
	LB.BuildBoards()
	LB.ShowOnBoard("AllTime", all)
	local board = workspace:FindFirstChild("Leaderboard_AllTime", true)
	check("доска построена", board ~= nil)
	local texts = {}
	for _, d in ipairs(board:GetDescendants()) do
		if d:IsA("TextLabel") then
			texts[d.Text] = true
		end
	end
	check("имя на доске", texts["1. builderman"] == true)
	check("счёт на доске", texts["900"] == true)
	LB.ShowOnBoard("Week", {})
	local weekBoard = workspace:FindFirstChild("Leaderboard_Week", true)
	local emptyShown = false
	for _, d in ipairs(weekBoard:GetDescendants()) do
		if d:IsA("TextLabel") and d.Text:find("Пока пусто") then
			emptyShown = d.Visible
		end
	end
	check("пустая доска показывает подсказку", emptyShown)

	-- Титулы
	check("титул разработчика", Titles.TitleFor(12103883284) ~= nil)
	check("у обычного игрока титула нет", Titles.TitleFor(1) == nil)
	local tag = Titles.MakeTag(Titles.TitleFor(1184996846))
	check("табличка титула", tag:IsA("BillboardGui") and tag:FindFirstChildOfClass("TextLabel").Text == "Тестировщик"
		and tag:FindFirstChild("Icon") and tag.Icon.Image ~= "")
end)
if not ok then
	check("тест выполнился без ошибок", false, err)
end
pcall(function()
	for _, id in ipairs({ "1", "156", "2" }) do
		DataStoreService:GetOrderedDataStore(prefix .. "AllTime"):RemoveAsync(id)
		DataStoreService:GetOrderedDataStore(prefix .. "Week_" .. week):RemoveAsync(id)
	end
end)
return results
