-- Интерфейс: монеты, ведро, уведомления, магазин.

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))
local Style = require(script.Parent:WaitForChild("Style"))

local player = Players.LocalPlayer
local UI = {}

local COLORS = {
	panel = Style.C.panel,
	panel2 = Style.C.card,
	accent = Style.C.ice,
	gold = Style.C.gold,
	good = Style.C.good,
	warn = Style.C.warn,
	text = Style.C.text,
	muted = Style.C.muted,
	disabled = Style.C.disabled,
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
local goalsBadge, coinIcon, goalsHeaderIcon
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
	Music = { on = "Музыка", off = "Музыка", icon = "music" },
	Sfx = { on = "Звуки", off = "Звуки", icon = "sound", iconOff = "mute" },
}
local compact = false -- короткий экран (телефон): кнопки-иконки в один ряд

local function paintSetting(key)
	local b = settingButtons[key]
	if not b then
		return
	end
	local t = SETTING_TEXT[key]
	b.button.Text = compact and "" or (b.on and t.on or t.off)
	local ic = b.button:FindFirstChild("Icon")
	if ic then
		ic.Image = Style.Icons[(not b.on and t.iconOff) or t.icon] or ""
		ic.ImageTransparency = b.on and 0 or 0.45
	end
	Style.recolor(b.button, b.on and Style.C.blue or Style.C.disabled)
	Style.textOf(b.button).TextTransparency = b.on and 0 or 0.35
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

	-- Монеты: иконка-монета наполовину снаружи плашки, число со счётчиком
	local coinsBox = make("Frame", {
		Name = "Coins",
		Size = UDim2.fromOffset(190, 46),
		Position = UDim2.fromOffset(12, 12),
		Parent = gui,
	}, { Style.corner(14), Style.outline(3) })
	Style.bevel(coinsBox, Style.C.panel)
	coinIcon = Style.icon("coin", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -6, 0.5, 0),
		Size = UDim2.fromOffset(46, 46),
		ZIndex = 2,
		Parent = coinsBox,
	})
	coinsLabel = label({
		Text = "0",
		Size = UDim2.new(1, -52, 1, -6),
		Position = UDim2.fromOffset(44, 1),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Style.C.gold,
		TextScaled = true, -- миллионы тоже должны влезать
		Font = Style.FONT,
		Parent = coinsBox,
	})
	Style.textStroke(coinsLabel, 2)
	make("UITextSizeConstraint", { MaxTextSize = 28, Parent = coinsLabel })

	-- Рюкзак: иконка и полоска заполнения
	local loadBox = make("Frame", {
		Name = "Load",
		Size = UDim2.fromOffset(190, 40),
		Position = UDim2.fromOffset(12, 64),
		Parent = gui,
	}, { Style.corner(14), Style.outline(3) })
	Style.bevel(loadBox, Style.C.panel)
	Style.icon("backpack", {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, -4, 0.5, 0),
		Size = UDim2.fromOffset(40, 40),
		ZIndex = 2,
		Parent = loadBox,
	})
	local barBg = make("Frame", {
		Name = "Bar",
		Size = UDim2.new(1, -50, 0, 20),
		Position = UDim2.new(0, 40, 0.5, -10),
		BackgroundColor3 = Color3.fromRGB(20, 30, 52),
		Parent = loadBox,
	}, { Style.corner(10) })
	loadFill = make("Frame", {
		Size = UDim2.fromScale(0, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		Parent = barBg,
	}, { Style.corner(10) })
	Style.bevel(loadFill, Style.C.ice)
	loadText = label({
		Text = "0 / 40",
		Size = UDim2.fromScale(1, 1),
		TextSize = 15,
		Font = Style.FONT,
		ZIndex = 2,
		Parent = barBg,
	})
	Style.textStroke(loadText, 1.5)

	-- Главные кнопки
	local shopBtn = Style.button({ Name = "ShopButton", Text = "Магазин", Parent = gui }, Style.C.red, "shop")
	shopBtn.Activated:Connect(function()
		Sounds.Play("Click")
		UI.ToggleShop("кнопка «Магазин»")
	end)
	goalsBtn = Style.button({ Name = "GoalsButton", Text = "Задания", Parent = gui }, Style.C.blue, "quests")
	goalsBadge = make("TextLabel", {
		Name = "Badge",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, 8, 0, -12),
		Size = UDim2.fromOffset(34, 20),
		BackgroundColor3 = Style.C.red,
		Text = "",
		TextColor3 = Style.C.text,
		TextSize = 14,
		Font = Style.FONT,
		ZIndex = 3,
		Visible = false,
		Parent = goalsBtn,
	}, { Style.corner(10), Style.outline(2) })
	goalsBtn.Activated:Connect(function()
		Sounds.Play("Click")
		UI.ToggleGoals()
	end)
	local petsBtn = Style.button({ Name = "PetsButton", Text = "Питомцы", Parent = gui }, Style.C.purple, "pets")
	petsBtn.Activated:Connect(function()
		Sounds.Play("Click")
		if shopFrame and shopFrame.Visible and currentTab == "Pets" then
			shopFrame.Visible = false
		else
			UI.OpenShop("Pets", "кнопка «Питомцы»")
		end
	end)
	local inviteBtn = Style.button({ Name = "InviteButton", Text = "Позвать друзей", Parent = gui }, Style.C.green,
		"invite")
	inviteBtn.Activated:Connect(function()
		Sounds.Play("Click")
		if inviteFn then
			inviteFn()
		end
	end)

	-- Переключатели музыки и звуков
	for _, key in ipairs({ "Music", "Sfx" }) do
		local btn = Style.button({ Name = key .. "Toggle", Text = SETTING_TEXT[key].on, Parent = gui },
			Style.C.blue, SETTING_TEXT[key].icon, 16)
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

	-- Номер версии плейса — тестировщик указывает его в отчёте
	local versionLabel = label({
		Name = "Version",
		Text = "v" .. tostring(game.PlaceVersion),
		Size = UDim2.fromOffset(80, 16),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = Style.C.text,
		TextSize = 14,
		Font = Style.FONT_BODY,
		Parent = gui,
	})
	Style.textStroke(versionLabel, 1.5)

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

	-- Раскладка под размер экрана
	local mainButtons = { shopBtn, goalsBtn, petsBtn, inviteBtn }
	local mainText = { "Магазин", "Задания", "Питомцы", "Позвать друзей" }
	local function place(o, x, y, w, h)
		o.Position = UDim2.fromOffset(x, y)
		o.Size = UDim2.fromOffset(w, h)
	end
	local function layoutHud()
		local size = gui.AbsoluteSize
		compact = size.Y < 500
		if compact then
			-- телефон: квадратные кнопки-иконки в один ряд
			place(coinsBox, 12, 12, 150, 40)
			place(settingButtons.Music.button, 168, 12, 36, 40)
			place(loadBox, 12, 58, 150, 34)
			place(settingButtons.Sfx.button, 168, 58, 36, 34)
			for i, b in ipairs(mainButtons) do
				place(b, 12 + (i - 1) * 49, 102, 45, 45)
				b.Text = ""
			end
			place(versionLabel, 14, 152, 80, 16)
		else
			place(coinsBox, 12, 12, 190, 46)
			place(loadBox, 12, 64, 190, 40)
			for i, b in ipairs(mainButtons) do
				place(b, 12, 110 + (i - 1) * 48, 190, 42)
				b.Text = mainText[i]
			end
			place(settingButtons.Music.button, 12, 304, 92, 34)
			place(settingButtons.Sfx.button, 110, 304, 92, 34)
			place(versionLabel, 14, 344, 80, 16)
		end
		paintSetting("Music")
		paintSetting("Sfx")
		UI.UpdateGoalsButton()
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

-- Число монет «набегает» к новому значению
local shownCoins, targetCoins, coinTicker = 0, 0, nil
local coinHoldUntil = 0 -- пока летят монеты, счётчик ждёт (UI.FlyCoins)
function UI.SetCoins(n)
	if not coinsLabel then
		return
	end
	targetCoins = n
	if coinTicker then
		return
	end
	if math.abs(n - shownCoins) < 1 or not coinsLabel.Parent then
		shownCoins = n
		coinsLabel.Text = formatNumber(n)
		return
	end
	if n > shownCoins then
		-- монеты сейчас полетят в счётчик (UI.FlyCoins уточнит время)
		coinHoldUntil = math.max(coinHoldUntil, os.clock() + 1.0)
	end
	coinTicker = task.spawn(function()
		while os.clock() < coinHoldUntil do
			task.wait()
		end
		local from, t0, dur = shownCoins, os.clock(), 0.45
		while true do
			local t = math.min((os.clock() - t0) / dur, 1)
			if targetCoins ~= n then
				-- пришло новое значение: продолжаем с текущего
				from, n, t0, t = shownCoins, targetCoins, os.clock(), 0
			end
			local e = 1 - (1 - t) ^ 3
			shownCoins = from + (n - from) * e
			coinsLabel.Text = formatNumber(shownCoins + 0.5)
			if t >= 1 then
				break
			end
			task.wait()
		end
		shownCoins = targetCoins
		coinsLabel.Text = formatNumber(targetCoins)
		coinTicker = nil
	end)
end

function UI.SetLoad(load, cap)
	if not loadFill then
		return
	end
	cap = math.max(cap or 1, 1)
	local frac = math.clamp(load / cap, 0, 1)
	TweenService:Create(loadFill, TweenInfo.new(0.15), { Size = UDim2.fromScale(frac, 1) }):Play()
	if frac >= 0.999 then
		Style.recolor(loadFill, Style.C.warn)
		loadText.Text = "Полный!"
	else
		Style.recolor(loadFill, Style.C.ice)
		loadText.Text = string.format("%d / %d", math.floor(load + 0.5), cap)
	end
end

local TOAST_ICON = { good = "coin", warn = "lock", big = "star", info = "snowflake" }
local toastOrder = 0
-- icon — имя картинки из Icons (по умолчанию по виду сообщения)
function UI.Notify(text, kind, icon)
	if not toastHolder then
		return
	end
	toastOrder = toastOrder + 1
	local color = ({ good = COLORS.good, warn = COLORS.warn, big = COLORS.gold })[kind] or COLORS.text
	local big = kind == "big"
	local h = big and 48 or 38
	local toast = make("Frame", {
		Size = UDim2.new(1, 0, 0, h),
		LayoutOrder = toastOrder,
		Parent = toastHolder,
	}, { Style.corner(14), Style.outline(3) })
	Style.bevel(toast, big and Color3.fromRGB(58, 74, 128) or Style.C.panel)
	local iconName = icon or TOAST_ICON[kind]
	local pad = iconName and h or 10
	if iconName then
		Style.icon(iconName, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, -1),
			Size = UDim2.fromOffset(h - 8, h - 8),
			Parent = toast,
		})
	end
	local l = label({
		Text = text,
		Size = UDim2.new(1, -pad - 10, 1, -8),
		Position = UDim2.fromOffset(pad, 3),
		TextColor3 = color,
		TextScaled = true,
		TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left,
		Font = Style.FONT,
		Parent = toast,
	})
	make("UITextSizeConstraint", { MaxTextSize = big and 22 or 17, Parent = l })
	Style.textStroke(l, 1.5)
	-- появление: выезжает сверху с пружинкой
	local sc = make("UIScale", { Scale = 0.6, Parent = toast })
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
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
			TweenService:Create(sc, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), { Scale = 0 }):Play()
			task.wait(0.2)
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
			LayoutOrder = -1000000,
			Parent = toastHolder,
		}, { Style.corner(14), Style.outline(3) })
		Style.bevel(objective, Color3.fromRGB(46, 96, 64))
		Style.icon("target", {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 4, 0.5, -1),
			Size = UDim2.fromOffset(36, 36),
			Parent = objective,
		})
		local t = label({
			Name = "Text",
			Size = UDim2.new(1, -110, 1, -8),
			Position = UDim2.fromOffset(44, 3),
			TextColor3 = COLORS.text,
			TextScaled = true,
			TextWrapped = true,
			TextXAlignment = Enum.TextXAlignment.Left,
			Font = Style.FONT,
			Parent = objective,
		})
		make("UITextSizeConstraint", { MaxTextSize = 18, Parent = t })
		Style.textStroke(t, 1.5)
		local reward = label({
			Name = "Reward",
			AnchorPoint = Vector2.new(1, 0.5),
			Size = UDim2.fromOffset(60, 28),
			Position = UDim2.new(1, -34, 0.5, -1),
			TextColor3 = COLORS.gold,
			TextScaled = true,
			TextXAlignment = Enum.TextXAlignment.Right,
			Font = Style.FONT,
			Parent = objective,
		})
		make("UITextSizeConstraint", { MaxTextSize = 18, Parent = reward })
		Style.textStroke(reward, 1.5)
		Style.icon("coin", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -4, 0.5, -1),
			Size = UDim2.fromOffset(28, 28),
			Parent = objective,
		})
	end
	objective:FindFirstChild("Text").Text = string.format("%d/%d  %s", step, #Config.Tutorial, cfg.Text)
	objective:FindFirstChild("Reward").Text = "+" .. formatNumber(cfg.Reward)
end

function UI.CoinPopup(amount)
	UI.FlyCoins(nil, amount)
end

-- Монеты вылетают из точки на экране (или из середины) и летят в счётчик.
-- Пока летят, число в счётчике ждёт и начинает набегать с первой долетевшей.
-- Поездка на автобусе: экран темнеет, название места, снова светлеет
function UI.Travel(placeName)
	if not gui then
		return
	end
	local veil = make("Frame", {
		Name = "TravelVeil",
		Size = UDim2.fromScale(1, 1),
		Position = UDim2.fromOffset(0, 0),
		BackgroundColor3 = Color3.fromRGB(14, 18, 28),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = gui,
	})
	-- закрываем и полосу Roblox сверху (интерфейс начинается под ней)
	veil.Position = UDim2.fromOffset(0, -80)
	veil.Size = UDim2.new(1, 0, 1, 80)
	local title = label({
		Text = placeName,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.46),
		Size = UDim2.new(0.8, 0, 0, 56),
		TextColor3 = Color3.fromRGB(240, 244, 252),
		TextSize = 44,
		Font = Style.FONT,
		TextTransparency = 1,
		ZIndex = 51,
		Parent = veil,
	}, {})
	local sub = label({
		Text = "Автобус приехал",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, 0, 0.46, 44),
		Size = UDim2.new(0.8, 0, 0, 28),
		TextColor3 = Color3.fromRGB(170, 184, 206),
		TextSize = 22,
		Font = Style.FONT,
		TextTransparency = 1,
		ZIndex = 51,
		Parent = veil,
	}, {})
	local inInfo = TweenInfo.new(0.4, Enum.EasingStyle.Quad)
	TweenService:Create(veil, inInfo, { BackgroundTransparency = 0 }):Play()
	TweenService:Create(title, inInfo, { TextTransparency = 0 }):Play()
	TweenService:Create(sub, inInfo, { TextTransparency = 0 }):Play()
	task.delay(1.3, function()
		local outInfo = TweenInfo.new(0.7, Enum.EasingStyle.Quad)
		TweenService:Create(veil, outInfo, { BackgroundTransparency = 1 }):Play()
		TweenService:Create(title, outInfo, { TextTransparency = 1 }):Play()
		TweenService:Create(sub, outInfo, { TextTransparency = 1 }):Play()
		task.delay(0.75, function()
			veil:Destroy()
		end)
	end)
	return veil
end

function UI.FlyCoins(from, amount)
	if not gui or not coinIcon then
		return
	end
	local origin = gui.AbsolutePosition
	local size = gui.AbsoluteSize
	from = from and (from - origin) or Vector2.new(size.X * 0.5, size.Y * 0.42)
	local target = coinIcon.AbsolutePosition + coinIcon.AbsoluteSize / 2 - origin
	local n = math.clamp(3 + math.floor(math.log10(math.max(amount, 1)) * 1.6), 3, 10)
	local flight = 0.55
	coinHoldUntil = os.clock() + 0.25 + flight

	-- «+N» всплывает там, откуда летят монеты
	local l = label({
		Text = "+" .. formatNumber(amount),
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(160, 36),
		Position = UDim2.fromOffset(from.X, from.Y - 24),
		TextColor3 = COLORS.gold,
		TextSize = 30,
		Font = Style.FONT,
		ZIndex = 20,
		Parent = gui,
	}, {})
	Style.textStroke(l, 2.5)
	local sc = make("UIScale", { Scale = 0.4, Parent = l })
	TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	TweenService:Create(l, TweenInfo.new(1.1, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
		{ Position = UDim2.fromOffset(from.X, from.Y - 70), TextTransparency = 1 }):Play()
	task.delay(1.15, function()
		l:Destroy()
	end)

	for i = 1, n do
		local c = Style.icon("coin", {
			Name = "FlyingCoin",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(30, 30),
			Position = UDim2.fromOffset(from.X, from.Y),
			ZIndex = 21,
			Parent = gui,
		})
		-- сначала разлетаются веером, потом по дуге в счётчик
		local burst = from + Vector2.new(math.random(-70, 70), math.random(-60, 20))
		local delay0 = (i - 1) * 0.045
		task.delay(delay0, function()
			local t0 = os.clock()
			local conn
			conn = game:GetService("RunService").Heartbeat:Connect(function()
				local t = (os.clock() - t0) / (0.22 + flight)
				if t >= 1 or not c.Parent then
					conn:Disconnect()
					c:Destroy()
					if coinIcon then
						local ic = coinIcon:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = coinIcon })
						ic.Scale = 1.22
						TweenService:Create(ic, TweenInfo.new(0.2, Enum.EasingStyle.Back, Enum.EasingDirection.Out),
							{ Scale = 1 }):Play()
					end
					return
				end
				local p
				local k = 0.22 / (0.22 + flight)
				if t < k then
					local e = 1 - (1 - t / k) ^ 2
					p = from:Lerp(burst, e)
				else
					local u = (t - k) / (1 - k)
					local e = u * u
					local mid = burst:Lerp(target, 0.5) + Vector2.new(0, -60)
					p = burst:Lerp(mid, e):Lerp(mid:Lerp(target, e), e)
				end
				c.Position = UDim2.fromOffset(p.X, p.Y)
				c.Rotation = t * 360
				local sz = 30 - 8 * t
				c.Size = UDim2.fromOffset(sz, sz)
			end)
		end)
	end
end

---------------------------------------------------------------------------
-- Магазин
---------------------------------------------------------------------------
-- Окно: панель с заголовком, иконкой, крестиком и вкладками
local function windowFrame(name, title, iconName)
	local f = make("Frame", {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.52),
		Size = UDim2.fromScale(0.9, 0.82),
		Visible = false,
		Parent = gui,
	}, { make("UISizeConstraint", { MaxSize = Vector2.new(580, 490) }) })
	Style.panel(f)
	Style.icon(iconName, {
		Name = "TitleIcon",
		Position = UDim2.fromOffset(-14, -16),
		Size = UDim2.fromOffset(58, 58),
		ZIndex = 2,
		Parent = f,
	})
	local t = label({
		Name = "Title",
		Text = title,
		Size = UDim2.new(1, -110, 0, 40),
		Position = UDim2.fromOffset(50, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextSize = 26,
		Font = Style.FONT,
		Parent = f,
	})
	Style.textStroke(t, 2)
	local close = Style.closeButton(f)
	close.Activated:Connect(function()
		Sounds.Play("Click")
		f.Visible = false
	end)
	-- Затемнение за окном: нажатие мимо окна тоже закрывает его (так
	-- привычнее, и не нужно целиться в крестик)
	local backdrop = make("TextButton", {
		Name = name .. "Backdrop",
		Text = "",
		AutoButtonColor = false,
		BackgroundColor3 = Color3.fromRGB(8, 12, 22),
		BackgroundTransparency = 0.6,
		BorderSizePixel = 0,
		Position = UDim2.fromOffset(0, -80),
		Size = UDim2.new(1, 0, 1, 80),
		Visible = false,
		ZIndex = 0,
		Parent = gui,
	})
	backdrop.Activated:Connect(function()
		f.Visible = false
	end)
	-- окно открывается с «пружинкой»
	local sc = make("UIScale", { Parent = f })
	f:GetPropertyChangedSignal("Visible"):Connect(function()
		backdrop.Visible = f.Visible
		if f.Visible then
			sc.Scale = 0.85
			TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
		end
	end)
	return f
end

local function tabRow(parent, defs, onPick)
	local tabs = make("Frame", {
		Name = "Tabs",
		Size = UDim2.new(1, -28, 0, 38),
		Position = UDim2.fromOffset(14, 52),
		BackgroundTransparency = 1,
		Parent = parent,
	}, {
		make("UIListLayout", {
			FillDirection = Enum.FillDirection.Horizontal,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
	})
	local buttons = {}
	for i, t in ipairs(defs) do
		local b = Style.button({
			Size = UDim2.new(1 / #defs, -6 * (#defs - 1) / #defs, 1, 0),
			Text = t[2],
			LayoutOrder = i,
			Corner = 10,
			Parent = tabs,
		}, Style.C.card, nil, 17)
		b.Activated:Connect(function()
			Sounds.Play("Click")
			onPick(t[1])
		end)
		buttons[t[1]] = b
	end
	return buttons
end

local function scrollList(parent, top)
	return make("ScrollingFrame", {
		Size = UDim2.new(1, -28, 1, -top - 12),
		Position = UDim2.fromOffset(14, top),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 6,
		ScrollBarImageColor3 = Style.C.ice,
		CanvasSize = UDim2.new(),
		AutomaticCanvasSize = Enum.AutomaticSize.Y,
		Parent = parent,
	}, {
		make("UIListLayout", { Padding = UDim.new(0, 8), SortOrder = Enum.SortOrder.LayoutOrder }),
		make("UIPadding", { PaddingTop = UDim.new(0, 4), PaddingBottom = UDim.new(0, 6),
			PaddingLeft = UDim.new(0, 3), PaddingRight = UDim.new(0, 3) }),
	})
end

function UI.BuildShop()
	shopFrame = windowFrame("Shop", "Лавка", "shop")
	tabButtons = tabRow(shopFrame, { { "Tools", "Инструменты" }, { "Upgrades", "Улучшения" },
		{ "Zones", "Участки" }, { "Pets", "Питомцы" }, { "Rebirth", "Перерождение" } }, function(id)
		currentTab = id
		rebirthConfirm = false
		UI.RefreshShop()
	end)
	shopList = scrollList(shopFrame, 98)
end

-- Карточка товара. opts: icon, titleColor, priceIcon (монетка на кнопке)
local function card(order, title, desc, buttonText, enabled, onClick, opts)
	opts = opts or {}
	local c = make("Frame", {
		Size = UDim2.new(1, -4, 0, 76),
		LayoutOrder = order,
		Parent = shopList,
	}, { Style.corner(14), Style.outline(3) })
	Style.bevel(c, opts.done and Style.C.cardDone or Style.C.card)
	local left = 12
	if opts.icon then
		Style.icon(opts.icon, {
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, 6, 0.5, -1),
			Size = UDim2.fromOffset(56, 56),
			ImageTransparency = opts.dim and 0.5 or 0,
			Parent = c,
		})
		left = 66
	end
	local tl = label({
		Name = "Title",
		Text = title,
		Size = UDim2.new(1, -left - 140, 0, 28),
		Position = UDim2.fromOffset(left, 7),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = opts.titleColor or COLORS.text,
		TextScaled = true,
		Font = Style.FONT,
		Parent = c,
	})
	make("UITextSizeConstraint", { MaxTextSize = 20, Parent = tl })
	Style.textStroke(tl, 1.5)
	local descLabel = label({
		Text = desc,
		Size = UDim2.new(1, -left - 140, 0, 32),
		Position = UDim2.fromOffset(left, 36),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		TextColor3 = COLORS.muted,
		TextScaled = true,
		TextWrapped = true,
		Font = Style.FONT_BODY,
		Parent = c,
	})
	make("UITextSizeConstraint", { MaxTextSize = 14, Parent = descLabel })
	if buttonText then
		local b = Style.button({
			Name = "Buy",
			Size = UDim2.fromOffset(124, 46),
			Position = UDim2.new(1, -132, 0.5, -24),
			Text = buttonText,
			Parent = c,
		}, enabled and Style.C.green or Style.C.disabled, opts.priceIcon and "coin" or nil, 18)
		b.Activated:Connect(function()
			if enabled then
				onClick()
			else
				Sounds.Play("Deny")
			end
		end)
	end
	return c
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
		Style.recolor(b, name == currentTab and Style.C.blue or Style.C.card)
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
	local function price(n)
		return formatNumber(n)
	end

	if currentTab == "Tools" then
		for i, t in ipairs(Config.Tools) do
			local owned = state.Tools[t.Id]
			card(i, t.Name, t.Desc, owned and "Есть" or price(t.Price), not owned and coins >= t.Price, function()
				doAction("BuyTool", t.Id)
			end, { icon = "tools", priceIcon = not owned, done = owned })
		end
	elseif currentTab == "Upgrades" then
		for i, u in ipairs(Config.Upgrades) do
			local level = state.Upgrades[u.Id] or 0
			local maxed = level >= u.MaxLevel
			local cost = maxed and 0 or u.Cost(level)
			local title = string.format("%s  %d/%d", u.Name, level, u.MaxLevel)
			card(i, title, u.Desc, maxed and "Максимум" or price(cost), not maxed and coins >= cost, function()
				doAction("BuyUpgrade", u.Id)
			end, { icon = u.Id == "Capacity" and "backpack" or "upgrade", priceIcon = not maxed, done = maxed })
		end
	elseif currentTab == "Rebirth" then
		local n = state.Stats and state.Stats.Rebirths or 0
		local need = Config.GetZone(Config.RebirthZone())
		local ready = state.Zones[need.Id] == true
		local now, after = Config.RebirthMult(n), Config.RebirthMult(n + 1)
		local text
		if not ready then
			text = "Нужен " .. need.Name
		elseif rebirthConfirm then
			text = "Точно?"
		else
			text = "Начать"
		end
		card(1, string.format("Перерождение %d", n + 1),
			(ready and "" or string.format("Сначала открой участок «%s» (%s монет). ", need.Name, price(need.Price)))
				.. string.format("Монеты навсегда x%s вместо x%s. Монеты, инструменты, улучшения и участки обнулятся.",
					tostring(after), tostring(now)),
			text, ready, function()
				if rebirthConfirm then
					rebirthConfirm = false
					doAction("Rebirth", "now")
				else
					rebirthConfirm = true
					UI.RefreshShop()
				end
			end, { icon = "rebirth" })
		card(2, "Что останется", "Питомцы, достижения, рекорды, серия дней и титулы", nil, false, nil,
			{ icon = "star" })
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
		card(1, #best > 0 and string.format("Бонус питомцев +%d%%", math.floor(bonus * 100 + 0.5))
			or "Питомцев пока нет",
			#best > 0 and ("С тобой: " .. table.concat(names, ", ") .. ". Лучшие " .. Config.PetSlots
				.. " идут с тобой сами")
				or ("Открой яйцо. Лучшие " .. Config.PetSlots .. " питомца ходят за тобой и приносят больше монет"),
			nil, false, nil, { icon = "pets" })
		for i, egg in ipairs(Config.Eggs) do
			local parts = {}
			for _, c in ipairs(egg.Chances) do
				local p = Config.GetPet(c[1])
				local known = (owned[p.Id] or 0) > 0
				table.insert(parts, string.format("%s %d%%", known and p.Name or "???", c[2]))
			end
			local col = egg.Color
			card(10 + i, egg.Name, table.concat(parts, ", "), price(egg.Price),
				coins >= egg.Price, function()
					doAction("HatchEgg", egg.Id)
				end, { icon = "egg", priceIcon = true, titleColor = Color3.fromRGB(col[1], col[2], col[3]):Lerp(Color3.new(1, 1, 1), 0.3) })
		end
		for i, p in ipairs(Config.Pets) do
			local r = Config.Rarities[p.Rarity]
			local n = owned[p.Id] or 0
			if n > 0 then
				card(100 + i, n > 1 and string.format("%s x%d", p.Name, n) or p.Name,
					string.format("%s, +%d%% монет", r.Name, math.floor(p.Bonus * 100 + 0.5)),
					inBest[p.Id] and "С тобой" or "В запасе", false, nil,
					{ icon = "pets", titleColor = r.Color, done = inBest[p.Id] ~= nil })
			else
				local from = {}
				for _, egg in ipairs(Config.Eggs) do
					for _, c in ipairs(egg.Chances) do
						if c[1] == p.Id then
							table.insert(from, (egg.Name:gsub(" яйцо", "")))
						end
					end
				end
				card(100 + i, "???", string.format("%s. Ищи в яйцах: %s", r.Name, table.concat(from, ", ")),
					nil, false, nil, { icon = "lock", titleColor = r.Color, dim = true })
			end
		end
	else
		for i, z in ipairs(Config.Zones) do
			local owned = state.Zones[z.Id]
			local desc = (z.Region == "Mountain" and "В горном посёлке, туда ходит автобус. " or "")
				.. (z.SnowValue > 1 and string.format("Снег дороже в %s раза. ", tostring(z.SnowValue)) or "")
				.. string.format("Бонус за уборку %s", formatNumber(z.Bonus))
			card(i, z.Name, desc, owned and "Открыт" or price(z.Price), not owned and coins >= z.Price, function()
				doAction("UnlockZone", z.Id)
			end, { icon = owned and "zone" or "lock", priceIcon = not owned, done = owned })
		end
	end
end

---------------------------------------------------------------------------
-- Задания и достижения
---------------------------------------------------------------------------
local function goalCard(order, title, progress, goal, rightText, done, iconName)
	local c = make("Frame", {
		Size = UDim2.new(1, -4, 0, 70),
		LayoutOrder = order,
		Parent = goalsList,
	}, { Style.corner(14), Style.outline(3) })
	Style.bevel(c, done and Style.C.cardDone or Style.C.card)
	Style.icon(done and "check" or (iconName or "target"), {
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, 6, 0.5, -1),
		Size = UDim2.fromOffset(50, 50),
		Parent = c,
	})
	local tl = label({
		Text = title,
		Size = UDim2.new(1, -180, 0, 26),
		Position = UDim2.fromOffset(62, 6),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextScaled = true,
		TextWrapped = true,
		Font = Style.FONT,
		Parent = c,
	})
	make("UITextSizeConstraint", { MaxTextSize = 17, Parent = tl })
	Style.textStroke(tl, 1.5)
	local barBg = make("Frame", {
		Size = UDim2.new(1, -184, 0, 20),
		Position = UDim2.fromOffset(62, 38),
		BackgroundColor3 = Color3.fromRGB(20, 30, 52),
		Parent = c,
	}, { Style.corner(10) })
	local fill = make("Frame", {
		Size = UDim2.fromScale(goal > 0 and math.clamp(progress / goal, 0, 1) or 0, 1),
		Parent = barBg,
	}, { Style.corner(10) })
	Style.bevel(fill, done and Style.C.good or Style.C.ice)
	local pl = label({
		Text = formatNumber(math.min(progress, goal)) .. " / " .. formatNumber(goal),
		Size = UDim2.fromScale(1, 1),
		TextSize = 14,
		Font = Style.FONT,
		ZIndex = 2,
		Parent = barBg,
	})
	Style.textStroke(pl, 1.5)
	local rl = label({
		Text = rightText,
		Size = UDim2.fromOffset(84, 40),
		Position = UDim2.new(1, -112, 0.5, -21),
		TextColor3 = done and COLORS.good or COLORS.gold,
		TextScaled = true,
		TextXAlignment = done and Enum.TextXAlignment.Center or Enum.TextXAlignment.Right,
		Font = Style.FONT,
		Parent = c,
	})
	make("UITextSizeConstraint", { MaxTextSize = 20, Parent = rl })
	Style.textStroke(rl, 1.5)
	if not done then
		Style.icon("coin", {
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(1, -6, 0.5, -1),
			Size = UDim2.fromOffset(26, 26),
			Parent = c,
		})
	else
		rl.Position = UDim2.new(1, -96, 0.5, -21)
	end
end

local function timeUntilNextDay()
	local now = workspace:GetServerTimeNow()
	local nextDay = (Config.Day(now) + 1) * 86400 - Config.DayOffsetHours * 3600
	local left = math.max(0, nextDay - now)
	return string.format("%d ч %02d мин", math.floor(left / 3600), math.floor(left % 3600 / 60))
end

function UI.BuildGoals()
	goalsFrame = windowFrame("Goals", "Задания", "quests")
	goalsTabButtons = tabRow(goalsFrame, { { "Tasks", "На сегодня" }, { "Achievements", "Достижения" } }, function(id)
		goalsTab = id
		UI.RefreshGoals()
	end)
	goalsHeader = label({
		Text = "",
		Size = UDim2.new(1, -72, 0, 40),
		Position = UDim2.fromOffset(58, 94),
		TextXAlignment = Enum.TextXAlignment.Left,
		TextColor3 = COLORS.muted,
		TextScaled = true,
		TextWrapped = true,
		Font = Style.FONT_BODY,
		Parent = goalsFrame,
	})
	make("UITextSizeConstraint", { MaxTextSize = 15, Parent = goalsHeader })
	goalsHeaderIcon = Style.icon("fire", {
		Position = UDim2.fromOffset(14, 94),
		Size = UDim2.fromOffset(40, 40),
		Parent = goalsFrame,
	})
	goalsList = scrollList(goalsFrame, 140)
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
		Style.recolor(b, name == goalsTab and Style.C.blue or Style.C.card)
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
		goalsHeaderIcon.Image = Style.Icons.fire or ""
		goalsHeader.Text = string.format("Серия %d %s, тёплый чай: %d. Завтра за вход %s монет\nНовые задания через %s",
			streak, (streak % 10 == 1 and streak % 100 ~= 11) and "день" or
				((streak % 10 >= 2 and streak % 10 <= 4 and (streak % 100 < 12 or streak % 100 > 14)) and "дня" or "дней"),
			d.Freezes or 0, formatNumber(nextReward), timeUntilNextDay())
		for i, t in ipairs(d.Tasks or {}) do
			local cfg = Config.GetTask(t.Id)
			if cfg then
				goalCard(i, string.format(cfg.Text, formatNumber(t.Goal)), t.Progress, t.Goal,
					t.Done and "Готово" or ("+" .. formatNumber(t.Reward)), t.Done, "quests")
			end
		end
		local bonus = math.floor(Config.TaskAllBonus * Config.RewardScale(state.Zones))
		local doneCount = 0
		for _, t in ipairs(d.Tasks or {}) do
			if t.Done then
				doneCount += 1
			end
		end
		goalCard(100, "Закрой все задания дня", doneCount, #(d.Tasks or {}),
			d.AllDone and "Готово" or ("+" .. formatNumber(bonus)), d.AllDone, "star")
	else
		goalsHeaderIcon.Image = Style.Icons.trophy or ""
		goalsHeader.Text = "Награда приходит сразу, как только дойдёшь до цели"
		for i, a in ipairs(Config.Achievements) do
			local level = state.Achievements and state.Achievements[a.Id] or 0
			local maxed = level >= #a.Tiers
			local tier = a.Tiers[math.min(level + 1, #a.Tiers)]
			local title = string.format("%s %d/%d. %s", a.Name, level, #a.Tiers,
				string.format(a.Text, formatNumber(tier[1])))
			goalCard(i, title, statValue(a.Stat), tier[1],
				maxed and "Всё" or ("+" .. formatNumber(tier[2])), maxed, "trophy")
		end
	end
end

function UI.UpdateGoalsButton()
	if not goalsBtn or not goalsBadge or not state or not state.Daily then
		return
	end
	local tasks = state.Daily.Tasks or {}
	local done = 0
	for _, t in ipairs(tasks) do
		if t.Done then
			done += 1
		end
	end
	-- бейдж: сколько заданий осталось
	local left = #tasks - done
	goalsBadge.Visible = left > 0
	goalsBadge.Text = tostring(left)
	goalsBadge.Size = UDim2.fromOffset(22, 22)
	goalsBadge.Position = UDim2.new(1, 6, 0, -8)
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

local shopOpenFn = nil
-- fn() вызывается при открытии магазина (закрыть окно разговора)
function UI.OnShopOpen(fn)
	shopOpenFn = fn
end

-- source — кто открыл (видно в консоли F9, помогает искать лишние открытия)
function UI.OpenShop(tab, source)
	print("[Магазин] открыт:", source or "?", tab or "")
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
		if shopOpenFn then
			shopOpenFn()
		end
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

function UI.ToggleShop(source)
	if shopFrame then
		if shopFrame.Visible then
			shopFrame.Visible = false
		else
			UI.OpenShop(nil, source)
		end
	end
end

return UI
