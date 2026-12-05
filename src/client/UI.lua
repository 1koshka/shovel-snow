-- Интерфейс: монеты, ведро, уведомления, магазин.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local player = Players.LocalPlayer
local UI = {}

local COLORS = {
	panel = Color3.fromRGB(28, 40, 62),
	panel2 = Color3.fromRGB(40, 56, 84),
	accent = Color3.fromRGB(120, 200, 255),
	gold = Color3.fromRGB(255, 210, 80),
	good = Color3.fromRGB(110, 220, 130),
	warn = Color3.fromRGB(255, 170, 80),
	text = Color3.fromRGB(240, 246, 255),
	muted = Color3.fromRGB(160, 180, 205),
	disabled = Color3.fromRGB(90, 100, 120),
}

local function make(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end

local function corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 10) })
end

local function stroke(color, thickness)
	return make("UIStroke", { Color = color or Color3.new(0, 0, 0), Thickness = thickness or 2, Transparency = 0.3 })
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.GothamBold
	props.TextColor3 = props.TextColor3 or COLORS.text
	return make("TextLabel", props)
end

local function formatNumber(n)
	local s = tostring(math.floor(n))
	local formatted = s:reverse():gsub("(%d%d%d)", "%1 "):reverse()
	return (formatted:gsub("^ ", ""))
end
UI.FormatNumber = formatNumber

---------------------------------------------------------------------------
-- HUD
---------------------------------------------------------------------------
local gui, coinsLabel, loadFill, loadText, toastHolder, shopFrame, shopList, tabButtons
local goalsBtn, goalsFrame, goalsList, goalsHeader, goalsTabButtons
local goalsTab = "Tasks"
local currentTab = "Tools"
local rebirthConfirm = false
local state = nil
local shopActionFn = nil
local settingFn = nil
local settingButtons = {} -- [key] = { button, on }
local inviteFn = nil

-- Что делать по кнопке «Позвать друзей»
function UI.OnInvite(fn)
	inviteFn = fn
end

local SETTING_TEXT = {
	Music = { on = "🎵 Музыка", off = "🎵 Музыка", short = "🎵" },
	Sfx = { on = "🔊 Звуки", off = "🔇 Звуки", short = "🔊", shortOff = "🔇" },
}
local compact = false -- короткий экран (телефон): кнопки слева в два ряда

local function paintSetting(key)
	local b = settingButtons[key]
	if not b then
		return
	end
	local t = SETTING_TEXT[key]
	if compact then
		b.button.Text = b.on and t.short or (t.shortOff or t.short)
	else
		b.button.Text = b.on and t.on or t.off
	end
	b.button.BackgroundColor3 = b.on and COLORS.panel2 or COLORS.panel
	b.button.TextTransparency = b.on and 0 or 0.5
end

function UI.SetSettings(settings)
	for key, b in pairs(settingButtons) do
		b.on = settings[key] ~= false
		paintSetting(key)
	end
end

-- root — только для облачного теста: строить интерфейс в готовую рамку
-- размером с экран телефона (там нет игрока и PlayerGui).
function UI.Build(onShopAction, onSetting, root)
	shopActionFn = onShopAction
	settingFn = onSetting
	gui = root or make("ScreenGui", {
		Name = "SnowHUD",
		ResetOnSpawn = false,
		IgnoreGuiInset = false,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		Parent = player:WaitForChild("PlayerGui"),
	})

	-- Монеты
	local coinsBox = make("Frame", {
		Name = "Coins",
		Size = UDim2.fromOffset(190, 46),
		Position = UDim2.fromOffset(12, 12),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.15,
		Parent = gui,
	}, { corner(12), stroke(COLORS.gold, 2) })
	label({
		Text = "💰",
		Size = UDim2.new(0, 40, 1, 0),
		TextSize = 26,
		Parent = coinsBox,
	})
	coinsLabel = label({
		Text = "0",
		Size = UDim2.new(1, -48, 1, 0),
		Position = UDim2.fromOffset(42, 0),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.gold,
		TextScaled = true, -- миллионы тоже должны влезать
		Font = Enum.Font.FredokaOne,
		Parent = coinsBox,
	})
	make("UITextSizeConstraint", { MaxTextSize = 26, Parent = coinsLabel })

	-- Ведро
	local loadBox = make("Frame", {
		Name = "Load",
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.fromOffset(12, 64),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.15,
		Parent = gui,
	}, { corner(12), stroke(COLORS.accent, 2) })
	local barBg = make("Frame", {
		Size = UDim2.new(1, -16, 0, 22),
		Position = UDim2.new(0, 8, 0.5, -11),
		BackgroundColor3 = COLORS.panel2,
		Parent = loadBox,
	}, { corner(8) })
	loadFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = COLORS.accent,
		Parent = barBg,
	}, { corner(8) })
	loadText = label({
		Text = "Ведро: 0 / 10",
		Size = UDim2.fromScale(1, 1),
		TextSize = 15,
		ZIndex = 2,
		Parent = barBg,
	})

	-- Кнопка магазина
	local shopBtn = make("TextButton", {
		Name = "ShopButton",
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.fromOffset(12, 110),
		BackgroundColor3 = Color3.fromRGB(200, 60, 60),
		Text = "🛒 Магазин",
		TextColor3 = COLORS.text,
		TextSize = 20,
		Font = Enum.Font.FredokaOne,
		Parent = gui,
	}, { corner(12), stroke(Color3.fromRGB(90, 20, 20), 2) })
	shopBtn.Activated:Connect(function()
		Sounds.Play("Click")
		UI.ToggleShop()
	end)

	-- Кнопка заданий
	goalsBtn = make("TextButton", {
		Name = "GoalsButton",
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.fromOffset(12, 156),
		BackgroundColor3 = Color3.fromRGB(60, 120, 200),
		Text = "📋 Задания",
		TextColor3 = COLORS.text,
		TextSize = 20,
		Font = Enum.Font.FredokaOne,
		Parent = gui,
	}, { corner(12), stroke(Color3.fromRGB(20, 50, 100), 2) })
	goalsBtn.Activated:Connect(function()
		Sounds.Play("Click")
		UI.ToggleGoals()
	end)

	-- Кнопка питомцев (открывает магазин на вкладке «Питомцы»)
	local petsBtn = make("TextButton", {
		Name = "PetsButton",
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.fromOffset(12, 202),
		BackgroundColor3 = Color3.fromRGB(150, 90, 200),
		Text = "🐾 Питомцы",
		TextColor3 = COLORS.text,
		TextSize = 20,
		Font = Enum.Font.FredokaOne,
		Parent = gui,
	}, { corner(12), stroke(Color3.fromRGB(60, 30, 90), 2) })
	petsBtn.Activated:Connect(function()
		Sounds.Play("Click")
		if shopFrame and shopFrame.Visible and currentTab == "Pets" then
			shopFrame.Visible = false
		else
			UI.OpenShop("Pets")
		end
	end)

	-- Переключатели музыки и звуков
	for i, key in ipairs({ "Music", "Sfx" }) do
		local btn = make("TextButton", {
			Name = key .. "Toggle",
			Size = UDim2.fromOffset(92, 32),
			Position = UDim2.fromOffset(12 + (i - 1) * 98, 248),
			BackgroundColor3 = COLORS.panel2,
			BackgroundTransparency = 0.15,
			Text = SETTING_TEXT[key].on,
			TextColor3 = COLORS.text,
			TextSize = 15,
			Font = Enum.Font.GothamBold,
			Parent = gui,
		}, { corner(10), stroke(COLORS.panel, 1) })
		settingButtons[key] = { button = btn, on = true }
		btn.Activated:Connect(function()
			local b = settingButtons[key]
			b.on = not b.on
			paintSetting(key)
			if settingFn then
				settingFn(key, b.on)
			end
			Sounds.Play("Click")
		end)
	end

	-- Позвать друзей (окно приглашения Roblox)
	local inviteBtn = make("TextButton", {
		Name = "InviteButton",
		Size = UDim2.fromOffset(190, 34),
		Position = UDim2.fromOffset(12, 286),
		BackgroundColor3 = Color3.fromRGB(60, 170, 90),
		Text = "👥 Позвать друзей",
		TextColor3 = COLORS.text,
		TextSize = 18,
		Font = Enum.Font.FredokaOne,
		Parent = gui,
	}, { corner(12), stroke(Color3.fromRGB(20, 80, 40), 2) })
	inviteBtn.Activated:Connect(function()
		Sounds.Play("Click")
		if inviteFn then
			inviteFn()
		end
	end)

	-- Номер версии плейса — тестировщик указывает его в отчёте
	local versionLabel = label({
		Name = "Version",
		Text = "v" .. tostring(game.PlaceVersion),
		Position = UDim2.fromOffset(16, 286),
		Size = UDim2.fromOffset(80, 16),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.text,
		TextSize = 14,
		Font = Enum.Font.GothamBold,
		Parent = gui,
	})
	make("UIStroke", { Thickness = 1.5, Color = Color3.fromRGB(20, 30, 50), Parent = versionLabel })

	-- Уведомления
	toastHolder = make("Frame", {
		Name = "Toasts",
		Size = UDim2.new(0, 420, 0, 200),
		Position = UDim2.new(0.5, -210, 0, 10),
		BackgroundTransparency = 1,
		Parent = gui,
	}, {
		make("UIListLayout", {
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})

	-- Раскладка кнопок слева и уведомлений под размер экрана
	local mainButtons = { shopBtn, goalsBtn, petsBtn, inviteBtn }
	for _, b in ipairs(mainButtons) do
		b.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = 20, Parent = b })
		make("UIPadding", { PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 6),
			PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 4), Parent = b })
	end
	local function place(o, x, y, w, h)
		o.Position = UDim2.fromOffset(x, y)
		o.Size = UDim2.fromOffset(w, h)
	end
	local function layoutHud()
		local size = gui.AbsoluteSize
		compact = size.Y < 500
		if compact then
			place(coinsBox, 12, 12, 150, 40)
			place(settingButtons.Music.button, 168, 12, 34, 40)
			place(loadBox, 12, 58, 150, 34)
			place(settingButtons.Sfx.button, 168, 58, 34, 34)
			place(shopBtn, 12, 98, 92, 36)
			place(goalsBtn, 110, 98, 92, 36)
			place(petsBtn, 12, 140, 92, 36)
			place(inviteBtn, 110, 140, 92, 36)
			inviteBtn.Text = "👥 Позвать"
			place(versionLabel, 16, 180, 80, 16)
		else
			place(coinsBox, 12, 12, 190, 46)
			place(loadBox, 12, 64, 190, 40)
			place(shopBtn, 12, 110, 190, 40)
			place(goalsBtn, 12, 156, 190, 40)
			place(petsBtn, 12, 202, 190, 40)
			place(settingButtons.Music.button, 12, 248, 92, 32)
			place(settingButtons.Sfx.button, 110, 248, 92, 32)
			place(inviteBtn, 12, 286, 190, 36)
			inviteBtn.Text = "👥 Позвать друзей"
			place(versionLabel, 16, 328, 80, 16)
		end
		paintSetting("Music")
		paintSetting("Sfx")
		-- Уведомления по центру, но не поверх кнопок слева
		local width = math.min(420, size.X - 226)
		local x = math.max(214, (size.X - width) / 2)
		place(toastHolder, x, 10, width, 200)
	end
	layoutHud()
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(layoutHud)

	UI.BuildShop()
	UI.BuildGoals()
end

function UI.SetCoins(n)
	if coinsLabel then
		coinsLabel.Text = formatNumber(n)
	end
end

function UI.SetLoad(load, cap)
	if not loadFill then
		return
	end
	cap = math.max(cap or 1, 1)
	local frac = math.clamp(load / cap, 0, 1)
	TweenService:Create(loadFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(frac, 1) }):Play()
	if frac >= 0.999 then
		loadFill.BackgroundColor3 = COLORS.warn
		loadText.Text = "Ведро полное — сдай снег!"
	else
		loadFill.BackgroundColor3 = COLORS.accent
		loadText.Text = string.format("Ведро: %d / %d", math.floor(load + 0.5), cap)
	end
end

local toastOrder = 0
function UI.Notify(text, kind)
	if not toastHolder then
		return
	end
	toastOrder = toastOrder + 1
	local color = ({ good = COLORS.good, warn = COLORS.warn, big = COLORS.gold })[kind] or COLORS.accent
	local big = kind == "big"
	local toast = make("Frame", {
		Size = UDim2.new(1, 0, 0, big and 48 or 36),
		BackgroundColor3 = COLORS.panel,
		BackgroundTransparency = 0.1,
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	}, { corner(10), stroke(color, 2) })
	local l = label({
		Text = text,
		Size = UDim2.new(1, -16, 1, 0),
		Position = UDim2.fromOffset(8, 0),
		TextColor3 = color,
		TextSize = big and 22 or 17,
		TextWrapped = true,
		Font = big and Enum.Font.FredokaOne or Enum.Font.GothamBold,
		Parent = toast,
	})
	-- не больше 4 сообщений одновременно
	local toasts = {}
	for _, c in ipairs(toastHolder:GetChildren()) do
		if c:IsA("Frame") and c.Name ~= "Objective" then
			table.insert(toasts, c)
		end
	end
	table.sort(toasts, function(a, b)
		return a.LayoutOrder < b.LayoutOrder
	end)
	for i = 1, #toasts - 4 do
		toasts[i]:Destroy()
	end
	task.delay(big and 4 or 2.5, function()
		if toast.Parent then
			local info = TweenInfo.new(0.4)
			TweenService:Create(toast, info, { BackgroundTransparency = 1 }):Play()
			TweenService:Create(l, info, { TextTransparency = 1 }):Play()
			task.wait(0.4)
			toast:Destroy()
		end
	end)
end

-- Текущая цель обучения — постоянная плашка над уведомлениями
local objective
-- Корневая рамка интерфейса (для анимаций поверх всего)
function UI.Root()
	return gui
end

function UI.SetTutorial(step)
	if not toastHolder then
		return
	end
	if objective and objective.Parent ~= toastHolder then
		objective = nil -- интерфейс пересобран
	end
	local cfg = step and Config.Tutorial[step]
	if not cfg then
		if objective then
			objective:Destroy()
			objective = nil
		end
		return
	end
	if not objective then
		objective = make("Frame", {
			Name = "Objective",
			Size = UDim2.new(1, 0, 0, 44),
			BackgroundColor3 = Color3.fromRGB(40, 60, 30),
			BackgroundTransparency = 0.1,
			LayoutOrder = -1000000,
			Parent = toastHolder,
		}, { corner(10), stroke(COLORS.gold, 2) })
		local t = label({
			Name = "Text",
			Size = UDim2.new(1, -16, 1, -4),
			Position = UDim2.fromOffset(8, 2),
			TextColor3 = COLORS.text,
			TextScaled = true,
			TextWrapped = true,
			Font = Enum.Font.GothamBold,
			Parent = objective,
		})
		make("UITextSizeConstraint", { MaxTextSize = 17, Parent = t })
	end
	objective:FindFirstChild("Text").Text = string.format("🎯 Цель %d/%d: %s · 💰 %d", step, #Config.Tutorial, cfg.Text, cfg.Reward)
end

function UI.CoinPopup(amount)
	if not gui then
		return
	end
	local l = label({
		Text = "+" .. formatNumber(amount),
		Size = UDim2.fromOffset(120, 30),
		Position = UDim2.fromOffset(150, 18),
		TextColor3 = COLORS.gold,
		TextSize = 24,
		Font = Enum.Font.FredokaOne,
		TextXAlignment = Enum.TextXAlignment.Left,
		Parent = gui,
	}, {})
	make("UIStroke", { Thickness = 2, Color = Color3.fromRGB(80, 50, 0), Parent = l })
	local info = TweenInfo.new(0.9, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	TweenService:Create(l, info, { Position = UDim2.fromOffset(210, -6), TextTransparency = 1 }):Play()
	task.delay(0.9, function()
		l:Destroy()
	end)
end

---------------------------------------------------------------------------
-- Магазин
---------------------------------------------------------------------------
function UI.BuildShop()
	shopFrame = make("Frame", {
		Name = "Shop",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.8),
		BackgroundColor3 = COLORS.panel,
		Visible = false,
		Parent = gui,
	}, {
		corner(16),
		stroke(COLORS.accent, 3),
		make("UISizeConstraint", { MaxSize = Vector2.new(560, 480) }),
	})

	label({
		Text = "❄ Лавка снегоуборщика",
		Size = UDim2.new(1, -60, 0, 44),
		Position = UDim2.fromOffset(16, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 24,
		Font = Enum.Font.FredokaOne,
		Parent = shopFrame,
	})
	local close = make("TextButton", {
		Name = "Close",
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, -46, 0, 10),
		BackgroundColor3 = Color3.fromRGB(200, 60, 60),
		Text = "X",
		TextColor3 = COLORS.text,
		TextSize = 20,
		Font = Enum.Font.GothamBold,
		Parent = shopFrame,
	}, { corner(8) })
	close.Activated:Connect(function()
		shopFrame.Visible = false
	end)

	local tabs = make("Frame", {
		Name = "Tabs",
		Size = UDim2.new(1, -32, 0, 36),
		Position = UDim2.fromOffset(16, 54),
		BackgroundTransparency = 1,
		Parent = shopFrame,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	tabButtons = {}
	for i, t in ipairs({ { "Tools", "Инструменты" }, { "Upgrades", "Улучшения" }, { "Zones", "Участки" },
		{ "Pets", "🐾 Питомцы" }, { "Rebirth", "♻ Перерождение" } }) do
		local b = make("TextButton", {
			Size = UDim2.new(1 / 5, -7, 1, 0),
			BackgroundColor3 = COLORS.panel2,
			Text = t[2],
			TextColor3 = COLORS.text,
			TextSize = 16,
			Font = Enum.Font.GothamBold,
			LayoutOrder = i,
			Parent = tabs,
		}, { corner(8) })
		b.TextScaled = true
		make("UITextSizeConstraint", { MaxTextSize = 16, Parent = b })
		make("UIPadding", { PaddingLeft = UDim.new(0, 4), PaddingRight = UDim.new(0, 4), Parent = b })
		b.Activated:Connect(function()
			currentTab = t[1]
			rebirthConfirm = false
			UI.RefreshShop()
		end)
		tabButtons[t[1]] = b
	end

	shopList = make("ScrollingFrame", {
		Size = UDim2.new(1, -32, 1, -110),
		Position = UDim2.fromOffset(16, 98),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = shopFrame,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function card(order, title, desc, buttonText, enabled, onClick)
	local c = make("Frame", {
		Size = UDim2.new(1, -8, 0, 72),
		BackgroundColor3 = COLORS.panel2,
		LayoutOrder = order,
		Parent = shopList,
	}, { corner(10) })
	label({
		Text = title,
		Size = UDim2.new(1, -150, 0, 28),
		Position = UDim2.fromOffset(12, 8),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 18,
		Parent = c,
	})
	local descLabel = label({
		Text = desc,
		Size = UDim2.new(1, -150, 0, 32),
		Position = UDim2.fromOffset(12, 34),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = COLORS.muted,
		TextScaled = true,
		TextWrapped = true,
		Font = Enum.Font.Gotham,
		Parent = c,
	})
	make("UITextSizeConstraint", { MaxTextSize = 14, Parent = descLabel })
	local b = make("TextButton", {
		Size = UDim2.fromOffset(124, 44),
		Position = UDim2.new(1, -134, 0.5, -22),
		BackgroundColor3 = enabled and Color3.fromRGB(70, 170, 90) or COLORS.disabled,
		AutoButtonColor = enabled,
		Text = buttonText,
		TextColor3 = COLORS.text,
		TextSize = 16,
		TextWrapped = true,
		Font = Enum.Font.GothamBold,
		Parent = c,
	}, { corner(8) })
	b.Activated:Connect(function()
		if enabled then
			onClick()
		end
	end)
end

local function doAction(action, id)
	if shopActionFn then
		shopActionFn(action, id)
	end
end

function UI.RefreshShop()
	if not shopList then
		return
	end
	for name, b in pairs(tabButtons) do
		b.BackgroundColor3 = name == currentTab and Color3.fromRGB(60, 130, 200) or COLORS.panel2
	end
	for _, c in ipairs(shopList:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	if not state then
		return
	end
	local coins = state.Coins

	if currentTab == "Tools" then
		for i, t in ipairs(Config.Tools) do
			local owned = state.Tools[t.Id]
			local text = owned and "Куплено" or ("💰 " .. formatNumber(t.Price))
			card(i, t.Name, t.Desc, text, not owned and coins >= t.Price, function()
				doAction("BuyTool", t.Id)
			end)
		end
	elseif currentTab == "Upgrades" then
		for i, u in ipairs(Config.Upgrades) do
			local level = state.Upgrades[u.Id] or 0
			local maxed = level >= u.MaxLevel
			local cost = maxed and 0 or u.Cost(level)
			local title = string.format("%s  (ур. %d/%d)", u.Name, level, u.MaxLevel)
			local text = maxed and "Макс." or ("💰 " .. formatNumber(cost))
			card(i, title, u.Desc, text, not maxed and coins >= cost, function()
				doAction("BuyUpgrade", u.Id)
			end)
		end
	elseif currentTab == "Rebirth" then
		local n = state.Stats and state.Stats.Rebirths or 0
		local need = Config.GetZone(Config.RebirthZone())
		local ready = state.Zones[need.Id] == true
		local now, after = Config.RebirthMult(n), Config.RebirthMult(n + 1)
		local text
		if not ready then
			text = "Нужен «" .. need.Name .. "»"
		elseif rebirthConfirm then
			text = "Точно? Нажми ещё раз"
		else
			text = "Переродиться"
		end
		card(1, string.format("♻ Перерождение (было: %d)", n),
			string.format("Все монеты навсегда ×%s, станет ×%s. Сбросятся монеты, инструменты, улучшения и участки.",
				tostring(now), tostring(after)),
			text, ready, function()
				if rebirthConfirm then
					rebirthConfirm = false
					doAction("Rebirth", "now")
				else
					rebirthConfirm = true
					UI.RefreshShop()
				end
			end)
		card(2, "Что останется", "Питомцы, достижения, рекорды, серия дней, задания и титулы.", "—", false,
			function() end)
	elseif currentTab == "Pets" then
		local owned = state.Pets or {}
		local best = Config.BestPets(owned)
		local names, bonus = {}, 0
		local inBest = {}
		for _, id in ipairs(best) do
			local p = Config.GetPet(id)
			table.insert(names, p.Name)
			bonus += p.Bonus
			inBest[id] = (inBest[id] or 0) + 1
		end
		card(1, #best > 0 and string.format("🐾 Питомцы: монеты +%d%%", math.floor(bonus * 100 + 0.5))
			or "🐾 Питомцев пока нет",
			#best > 0 and ("Надеты: " .. table.concat(names, ", ") .. ". Лучшие " .. Config.PetSlots
				.. " надеваются сами и остаются после перерождения.")
				or ("Открой яйцо! Лучшие " .. Config.PetSlots .. " питомца ходят за тобой и дают бонус к монетам."),
			"—", false, function() end)
		for i, egg in ipairs(Config.Eggs) do
			local parts = {}
			for _, c in ipairs(egg.Chances) do
				local p = Config.GetPet(c[1])
				local known = (owned[p.Id] or 0) > 0
				table.insert(parts, string.format("%s %s %d%%", Config.Rarities[p.Rarity].Icon,
					known and p.Name or "???", c[2]))
			end
			card(10 + i, "🥚 " .. egg.Name, table.concat(parts, " · "), "💰 " .. formatNumber(egg.Price),
				coins >= egg.Price, function()
					doAction("HatchEgg", egg.Id)
				end)
		end
		for i, p in ipairs(Config.Pets) do
			local r = Config.Rarities[p.Rarity]
			local n = owned[p.Id] or 0
			if n > 0 then
				card(100 + i, string.format("%s %s ×%d", r.Icon, p.Name, n),
					string.format("+%d%% к монетам · %s", math.floor(p.Bonus * 100 + 0.5), r.Name),
					inBest[p.Id] and "Надет" or "Есть", false, function() end)
			else
				local from = {}
				for _, egg in ipairs(Config.Eggs) do
					for _, c in ipairs(egg.Chances) do
						if c[1] == p.Id then
							table.insert(from, (egg.Name:gsub(" яйцо", "")))
						end
					end
				end
				card(100 + i, r.Icon .. " ???", string.format("%s · выпадает из яиц: %s", r.Name,
					table.concat(from, ", ")), "Нет", false, function() end)
			end
		end
	else
		for i, z in ipairs(Config.Zones) do
			local owned = state.Zones[z.Id]
			local desc = string.format("Снег дороже ×%s, бонус за уборку %d", tostring(z.SnowValue), z.Bonus)
			local text = owned and "Открыт" or ("💰 " .. formatNumber(z.Price))
			card(i, z.Name, desc, text, not owned and coins >= z.Price, function()
				doAction("UnlockZone", z.Id)
			end)
		end
	end
end


---------------------------------------------------------------------------
-- Задания и достижения
---------------------------------------------------------------------------
local function goalCard(order, title, progress, goal, rightText, done)
	local c = make("Frame", {
		Size = UDim2.new(1, -8, 0, 66),
		BackgroundColor3 = done and Color3.fromRGB(45, 80, 60) or COLORS.panel2,
		LayoutOrder = order,
		Parent = goalsList,
	}, { corner(10) })
	label({
		Text = title,
		Size = UDim2.new(1, -120, 0, 26),
		Position = UDim2.fromOffset(12, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 16,
		TextWrapped = true,
		Parent = c,
	})
	local barBg = make("Frame", {
		Size = UDim2.new(1, -132, 0, 18),
		Position = UDim2.fromOffset(12, 38),
		BackgroundColor3 = COLORS.panel,
		Parent = c,
	}, { corner(6) })
	make("Frame", {
		Size = UDim2.fromScale(goal > 0 and math.clamp(progress / goal, 0, 1) or 0, 1),
		BackgroundColor3 = done and COLORS.good or COLORS.accent,
		Parent = barBg,
	}, { corner(6) })
	label({
		Text = formatNumber(math.min(progress, goal)) .. " / " .. formatNumber(goal),
		Size = UDim2.fromScale(1, 1),
		TextSize = 13,
		ZIndex = 2,
		Parent = barBg,
	})
	label({
		Text = rightText,
		Size = UDim2.fromOffset(104, 50),
		Position = UDim2.new(1, -112, 0.5, -25),
		TextColor3 = done and COLORS.good or COLORS.gold,
		TextSize = 17,
		TextWrapped = true,
		Font = Enum.Font.FredokaOne,
		Parent = c,
	})
end

local function timeUntilNextDay()
	local now = workspace:GetServerTimeNow()
	local nextDay = (Config.Day(now) + 1) * 86400 - Config.DayOffsetHours * 3600
	local left = math.max(0, nextDay - now)
	return string.format("%d ч %02d мин", math.floor(left / 3600), math.floor(left % 3600 / 60))
end

function UI.BuildGoals()
	goalsFrame = make("Frame", {
		Name = "Goals",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(0.9, 0.8),
		BackgroundColor3 = COLORS.panel,
		Visible = false,
		Parent = gui,
	}, {
		corner(16),
		stroke(COLORS.accent, 3),
		make("UISizeConstraint", { MaxSize = Vector2.new(560, 480) }),
	})
	label({
		Text = "📋 Цели",
		Size = UDim2.new(1, -60, 0, 44),
		Position = UDim2.fromOffset(16, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 24,
		Font = Enum.Font.FredokaOne,
		Parent = goalsFrame,
	})
	local close = make("TextButton", {
		Name = "Close",
		Size = UDim2.fromOffset(36, 36),
		Position = UDim2.new(1, -46, 0, 10),
		BackgroundColor3 = Color3.fromRGB(200, 60, 60),
		Text = "X",
		TextColor3 = COLORS.text,
		TextSize = 20,
		Font = Enum.Font.GothamBold,
		Parent = goalsFrame,
	}, { corner(8) })
	close.Activated:Connect(function()
		goalsFrame.Visible = false
	end)

	local tabs = make("Frame", {
		Name = "Tabs",
		Size = UDim2.new(1, -32, 0, 36),
		Position = UDim2.fromOffset(16, 54),
		BackgroundTransparency = 1,
		Parent = goalsFrame,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 8),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	goalsTabButtons = {}
	for i, t in ipairs({ { "Tasks", "Задания дня" }, { "Achievements", "Достижения" } }) do
		local b = make("TextButton", {
			Size = UDim2.new(0.5, -4, 1, 0),
			BackgroundColor3 = COLORS.panel2,
			Text = t[2],
			TextColor3 = COLORS.text,
			TextSize = 16,
			Font = Enum.Font.GothamBold,
			LayoutOrder = i,
			Parent = tabs,
		}, { corner(8) })
		b.Activated:Connect(function()
			goalsTab = t[1]
			UI.RefreshGoals()
		end)
		goalsTabButtons[t[1]] = b
	end

	goalsHeader = label({
		Text = "",
		Size = UDim2.new(1, -32, 0, 40),
		Position = UDim2.fromOffset(16, 94),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.muted,
		TextSize = 15,
		TextWrapped = true,
		Font = Enum.Font.GothamBold,
		Parent = goalsFrame,
	})

	goalsList = make("ScrollingFrame", {
		Size = UDim2.new(1, -32, 1, -150),
		Position = UDim2.fromOffset(16, 138),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = goalsFrame,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
	})
end

local function statValue(stat)
	if stat == "Snow" then
		return state.TotalSnow or 0
	end
	return state.Stats and state.Stats[stat] or 0
end

function UI.RefreshGoals()
	if not goalsList then
		return
	end
	for name, b in pairs(goalsTabButtons) do
		b.BackgroundColor3 = name == goalsTab and Color3.fromRGB(60, 130, 200) or COLORS.panel2
	end
	for _, c in ipairs(goalsList:GetChildren()) do
		if c:IsA("Frame") then
			c:Destroy()
		end
	end
	if not state or not state.Daily then
		goalsHeader.Text = ""
		return
	end

	if goalsTab == "Tasks" then
		local d = state.Daily
		local streak = d.Streak or 0
		local nextIdx = streak % #Config.DailyRewards + 1
		local nextReward = math.floor(Config.DailyRewards[nextIdx] * Config.RewardScale(state.Zones))
		goalsHeader.Text = string.format("🔥 Дней подряд: %d. Завтра за вход: 💰 %s\nНовые задания через %s",
			streak, formatNumber(nextReward), timeUntilNextDay())
		for i, t in ipairs(d.Tasks or {}) do
			local cfg = Config.GetTask(t.Id)
			if cfg then
				goalCard(i, string.format(cfg.Text, formatNumber(t.Goal)), t.Progress, t.Goal,
					t.Done and "Готово" or ("💰 " .. formatNumber(t.Reward)), t.Done)
			end
		end
		local bonus = math.floor(Config.TaskAllBonus * Config.RewardScale(state.Zones))
		local doneCount = 0
		for _, t in ipairs(d.Tasks or {}) do
			if t.Done then
				doneCount += 1
			end
		end
		goalCard(100, "Выполни все задания дня", doneCount, #(d.Tasks or {}),
			d.AllDone and "Готово" or ("💰 " .. formatNumber(bonus)), d.AllDone)
	else
		goalsHeader.Text = "Награды за достижения начисляются сразу."
		for i, a in ipairs(Config.Achievements) do
			local level = state.Achievements and state.Achievements[a.Id] or 0
			local maxed = level >= #a.Tiers
			local tier = a.Tiers[math.min(level + 1, #a.Tiers)]
			local title = string.format("%s %d/%d: %s", a.Name, level, #a.Tiers,
				string.format(a.Text, formatNumber(tier[1])))
			goalCard(i, title, statValue(a.Stat), tier[1],
				maxed and "Всё" or ("💰 " .. formatNumber(tier[2])), maxed)
		end
	end
end

function UI.UpdateGoalsButton()
	if not goalsBtn or not state or not state.Daily then
		return
	end
	local tasks = state.Daily.Tasks or {}
	local done = 0
	for _, t in ipairs(tasks) do
		if t.Done then
			done += 1
		end
	end
	goalsBtn.Text = string.format("📋 Задания %d/%d", done, #tasks)
end

function UI.ToggleGoals()
	if not goalsFrame then
		return
	end
	if goalsFrame.Visible then
		goalsFrame.Visible = false
	else
		if shopFrame then
			shopFrame.Visible = false
		end
		goalsFrame.Visible = true
		UI.RefreshGoals()
	end
end

function UI.SetState(s)
	state = s
	UI.SetTutorial(s.Tutorial)
	UI.SetCoins(s.Coins)
	if shopFrame and shopFrame.Visible then
		UI.RefreshShop()
	end
	UI.UpdateGoalsButton()
	if goalsFrame and goalsFrame.Visible then
		UI.RefreshGoals()
	end
end

function UI.OpenShop(tab)
	if tab then
		currentTab = tab
		rebirthConfirm = false
	end
	if shopFrame then
		if goalsFrame then
			goalsFrame.Visible = false
		end
		shopFrame.Visible = true
		UI.RefreshShop()
	end
end

-- Закрыть магазин; возвращает true, если он был открыт
function UI.CloseShop()
	local was = shopFrame ~= nil and shopFrame.Visible
	if shopFrame then
		shopFrame.Visible = false
	end
	return was
end

function UI.ToggleShop()
	if shopFrame then
		if shopFrame.Visible then
			shopFrame.Visible = false
		else
			UI.OpenShop()
		end
	end
end

return UI
