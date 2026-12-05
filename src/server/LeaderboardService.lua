-- Таблицы рекордов по всем серверам (OrderedDataStore): «за неделю» и
-- «за всё время», по количеству убранного снега. Две доски в центре карты.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local LeaderboardService = {}

local DataService
local prefix = "Leaders_Snow_"
local lastSubmitted = {} -- ["AllTime:123"] = score — не пишем одно и то же
local nameCache = {}
local boards = {} -- [kind] = { rows = {...} }

---------------------------------------------------------------------------
-- Хранилища
---------------------------------------------------------------------------
local function storeFor(kind, week)
	local name = kind == "AllTime" and (prefix .. "AllTime") or (prefix .. "Week_" .. week)
	return DataStoreService:GetOrderedDataStore(name)
end

-- Для облачных тестов: отдельные хранилища
function LeaderboardService._SetPrefix(p)
	prefix = p
	lastSubmitted = {}
end

local function submitOne(kind, week, userId, score)
	score = math.floor(score)
	if score <= 0 then
		return
	end
	local cacheKey = kind .. ":" .. tostring(week) .. ":" .. userId
	if lastSubmitted[cacheKey] == score then
		return
	end
	local ok, err = pcall(function()
		storeFor(kind, week):SetAsync(tostring(userId), score)
	end)
	if ok then
		lastSubmitted[cacheKey] = score
	else
		warn("[Leaderboard] Не удалось записать", kind, userId, err)
	end
end

-- Записывает результаты игрока (data — его сохранение).
function LeaderboardService.Submit(userId, data, now)
	local week = Config.Week(now or os.time())
	submitOne("AllTime", 0, userId, data.TotalSnow or 0)
	if data.Weekly and data.Weekly.Week == week then
		submitOne("Week", week, userId, data.Weekly.Snow or 0)
	end
end

-- Возвращает { { UserId, Score }, ... } по убыванию или nil при ошибке.
function LeaderboardService.FetchTop(kind, now)
	local week = Config.Week(now or os.time())
	local ok, result = pcall(function()
		local pages = storeFor(kind, week):GetSortedAsync(false, Config.LeaderboardSize)
		local list = {}
		for _, entry in ipairs(pages:GetCurrentPage()) do
			table.insert(list, { UserId = tonumber(entry.key), Score = entry.value })
		end
		return list
	end)
	if not ok then
		warn("[Leaderboard] Не удалось прочитать", kind, result)
		return nil
	end
	return result
end

local function nameOf(userId)
	if nameCache[userId] then
		return nameCache[userId]
	end
	local player = Players:GetPlayerByUserId(userId)
	if player then
		nameCache[userId] = player.Name
		return player.Name
	end
	local ok, name = pcall(function()
		return Players:GetNameFromUserIdAsync(userId)
	end)
	if ok and name then
		nameCache[userId] = name
		return name
	end
	return "Игрок"
end

---------------------------------------------------------------------------
-- Доски
---------------------------------------------------------------------------
local function fmt(n)
	local s = tostring(math.floor(n))
	local out = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (out:gsub("^ ", ""))
end

local MEDAL_COLORS = {
	Color3.fromRGB(255, 212, 90),
	Color3.fromRGB(215, 225, 240),
	Color3.fromRGB(230, 160, 100),
}

local function newPart(props)
	local p = Instance.new("Part")
	p.Anchored = true
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		if k ~= "Parent" then
			p[k] = v
		end
	end
	p.Parent = props.Parent
	return p
end

local function buildBoard(parent, kind, title, subtitle, pos, facing)
	local model = Instance.new("Model")
	model.Name = "Leaderboard_" .. kind
	model.Parent = parent

	local cf = CFrame.lookAt(pos, pos + facing)
	local board = newPart({
		Name = "Board",
		Size = Vector3.new(11, 9, 0.6),
		CFrame = cf * CFrame.new(0, 6.5, 0),
		Color = Color3.fromRGB(28, 40, 62),
		Material = Enum.Material.SmoothPlastic,
		Parent = model,
	})
	newPart({
		Name = "Frame",
		Size = Vector3.new(11.6, 9.6, 0.4),
		CFrame = cf * CFrame.new(0, 6.5, 0.4),
		Color = Color3.fromRGB(110, 75, 50),
		Material = Enum.Material.Wood,
		Parent = model,
	})
	newPart({
		Name = "Cap",
		Size = Vector3.new(12.4, 0.4, 1.6),
		CFrame = cf * CFrame.new(0, 11.5, 0.2),
		Color = Color3.fromRGB(90, 60, 40),
		Material = Enum.Material.Wood,
		Parent = model,
	})
	newPart({
		Name = "CapSnow",
		Size = Vector3.new(12, 0.45, 1.4),
		CFrame = cf * CFrame.new(0.1, 11.9, 0.2),
		Color = Color3.fromRGB(244, 248, 255),
		Material = Enum.Material.Snow,
		CanCollide = false,
		Parent = model,
	})
	for _, x in ipairs({ -4.5, 4.5 }) do
		newPart({
			Name = "Leg",
			Size = Vector3.new(0.6, 2.4, 0.6),
			CFrame = cf * CFrame.new(x, 1.2, 0.3),
			Color = Color3.fromRGB(110, 75, 50),
			Material = Enum.Material.Wood,
			Parent = model,
		})
	end

	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 50
	gui.LightInfluence = 0
	gui.Parent = board

	local function label(text, size, pos, color, font, xAlign)
		local l = Instance.new("TextLabel")
		l.BackgroundTransparency = 1
		l.Size = size
		l.Position = pos
		l.Text = text
		l.TextColor3 = color or Color3.fromRGB(240, 246, 255)
		l.Font = font or Enum.Font.GothamBold
		l.TextScaled = true
		l.TextXAlignment = xAlign or Enum.TextXAlignment.Center
		l.Parent = gui
		return l
	end
	label(title, UDim2.new(1, -40, 0, 56), UDim2.fromOffset(20, 12), Color3.fromRGB(255, 212, 90), Enum.Font.FredokaOne)
	label(subtitle, UDim2.new(1, -40, 0, 26), UDim2.fromOffset(20, 70), Color3.fromRGB(160, 180, 205))

	local rows = {}
	local rowH = 30
	for i = 1, Config.LeaderboardSize do
		local y = 110 + (i - 1) * (rowH + 4)
		local color = MEDAL_COLORS[i]
		local nameLabel = label("", UDim2.new(0.68, -30, 0, rowH), UDim2.fromOffset(24, y), color,
			Enum.Font.GothamBold, Enum.TextXAlignment.Left)
		local scoreLabel = label("", UDim2.new(0.32, -30, 0, rowH), UDim2.new(0.68, 0, 0, y), color,
			Enum.Font.GothamBold, Enum.TextXAlignment.Right)
		rows[i] = { name = nameLabel, score = scoreLabel }
	end
	local empty = label("Пока пусто. Будь первым", UDim2.new(1, -40, 0, 30), UDim2.fromOffset(20, 200))
	boards[kind] = { rows = rows, empty = empty, model = model }
	return model
end

function LeaderboardService.ShowOnBoard(kind, entries)
	local b = boards[kind]
	if not b or not entries then
		return
	end
	b.empty.Visible = #entries == 0
	for i, row in ipairs(b.rows) do
		local e = entries[i]
		if e then
			row.name.Text = string.format("%d. %s", i, nameOf(e.UserId))
			row.score.Text = fmt(e.Score)
		else
			row.name.Text = ""
			row.score.Text = ""
		end
	end
end

function LeaderboardService.BuildBoards()
	local parent = workspace:FindFirstChild("Map") or workspace
	buildBoard(parent, "Week", "Рекорды недели", "Убрано снега · обнуляется в понедельник",
		Vector3.new(-16, 0, 26), Vector3.new(1, 0, 0))
	buildBoard(parent, "AllTime", "Рекорды за всё время", "Убрано снега",
		Vector3.new(16, 0, 26), Vector3.new(-1, 0, 0))
end

---------------------------------------------------------------------------
function LeaderboardService.SubmitPlayer(player)
	local data = DataService and DataService.Get(player)
	if data then
		LeaderboardService.Submit(player.UserId, data)
	end
end

function LeaderboardService.Refresh()
	for _, player in ipairs(Players:GetPlayers()) do
		LeaderboardService.SubmitPlayer(player)
	end
	for _, kind in ipairs({ "Week", "AllTime" }) do
		LeaderboardService.ShowOnBoard(kind, LeaderboardService.FetchTop(kind))
	end
end

function LeaderboardService.Init(deps)
	DataService = deps.DataService
	LeaderboardService.BuildBoards()
	task.spawn(function()
		task.wait(10)
		while true do
			LeaderboardService.Refresh()
			task.wait(Config.LeaderboardRefresh)
		end
	end)
end

return LeaderboardService
