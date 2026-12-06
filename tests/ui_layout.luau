-- Облачный тест интерфейса на экранах телефонов и планшета. Интерфейс
-- строится в рамку размером с экран (минус верхняя полоса Roblox), сервер
-- Roblox сам считает раскладку. Проверяем: всё на экране, кнопки слева не
-- налезают друг на друга, текст влезает в свои рамки (TextFits), мелкий
-- масштабируемый текст читается.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	table.insert(ok and results.passed or results.failed,
		ok and name or (name .. (detail ~= nil and (" — " .. tostring(detail)) or "")))
end

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local server = ServerScriptService:WaitForChild("Server")
local DataService = require(server:WaitForChild("DataService"))
local Goals = require(server:WaitForChild("GoalsService"))
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local UI = require(client:WaitForChild("UI"))
local Hatch = require(client:WaitForChild("Hatch"))
local Style = require(client:WaitForChild("Style"))

-- Экраны в точках, уже без верхней полосы Roblox (36)
local SCREENS = {
	{ "маленький телефон", 640, 324 },
	{ "iPhone SE", 667, 339 },
	{ "iPhone 14", 844, 354 },
	{ "планшет", 1024, 732 },
	{ "ноутбук", 1366, 625 },
	{ "монитор", 1920, 977 },
}

-- Состояние «середины игры» с длинными числами
local d = DataService._DefaultData()
Goals.CheckDay(d, 1800000000)
d.Coins = 123456789
d.TotalSnow = 98765
d.Tools.Blower = true
d.Upgrades = { Capacity = 4, Boots = 2, Contract = 11 }
for i = 1, 6 do
	d.Zones[Config.Zones[i].Id] = true
end
d.Pets = { Fox = 2, Snowman = 1, Owl = 1 }
d.Stats.Rebirths = 2
local state = {
	Coins = d.Coins, TotalSnow = d.TotalSnow, Tools = d.Tools, Upgrades = d.Upgrades, Zones = d.Zones,
	Stats = d.Stats, Achievements = d.Achievements, Daily = d.Daily, Settings = d.Settings, Pets = d.Pets, Tutorial = 4,
}

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "LayoutTest"
screenGui.Parent = StarterGui

local function shown(obj, root)
	while obj and obj ~= root do
		if obj:IsA("GuiObject") and not obj.Visible then
			return false
		end
		obj = obj.Parent
	end
	return true
end

-- Ближайший предок-ScrollingFrame: внутри него можно быть ниже края
local function inScroll(obj, root)
	obj = obj.Parent
	while obj and obj ~= root do
		if obj:IsA("ScrollingFrame") then
			return true
		end
		obj = obj.Parent
	end
	return false
end

local function rectOf(o)
	return o.AbsolutePosition, o.AbsolutePosition + o.AbsoluteSize
end

local function overlap(a, b)
	local a0, a1 = rectOf(a)
	local b0, b1 = rectOf(b)
	return a0.X < b1.X - 1 and b0.X < a1.X - 1 and a0.Y < b1.Y - 1 and b0.Y < a1.Y - 1
end

local function checkTexts(where, root, frame)
	local bad, tiny, outside = {}, {}, {}
	local r0, r1 = rectOf(root)
	for _, o in ipairs(frame:GetDescendants()) do
		if (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" and shown(o, root) then
			if o.TextScaled then
				if o.TextBounds.Y < 9 then
					table.insert(tiny, o.Text)
				end
			elseif not o.TextFits then
				table.insert(bad, string.format("«%s» (%dx%d, нужно %dx%d)", o.Text, o.AbsoluteSize.X,
					o.AbsoluteSize.Y, o.TextBounds.X, o.TextBounds.Y))
			end
		end
		if o:IsA("GuiObject") and shown(o, root) and not inScroll(o, root) and o.AbsoluteSize.X > 0 then
			local p0, p1 = rectOf(o)
			if p0.X < r0.X - 1 or p0.Y < r0.Y - 1 or p1.X > r1.X + 1 or p1.Y > r1.Y + 1 then
				table.insert(outside, (o:GetFullName():gsub("^.-LayoutTest%.", "")))
			end
		end
	end
	check(where .. ": текст влезает", #bad == 0, table.concat(bad, "; "))
	check(where .. ": мелкий текст читается", #tiny == 0, table.concat(tiny, "; "))
	check(where .. ": всё на экране", #outside == 0, table.concat(outside, "; "))
end

-- Что получит клик в центр кнопки: первый сверху GuiButton или Active-элемент
local function clickTarget(btn)
	local c = btn.AbsolutePosition + btn.AbsoluteSize / 2
	for _, o in ipairs(StarterGui:GetGuiObjectsAtPosition(c.X, c.Y)) do
		if o:IsA("GuiButton") or o.Active then
			return o
		end
	end
	return nil
end

-- Экран облачного сервера 800x600: на экранах больше него поиск элементов
-- под точкой не работает, поэтому клики там не проверяем.
local function checkClick(where, btn)
	local root = btn:FindFirstAncestor("Screen")
	local view = btn:FindFirstAncestorOfClass("ScreenGui").AbsoluteSize
	if root and (root.AbsoluteSize.X > view.X or root.AbsoluteSize.Y > view.Y) then
		return
	end
	local got = clickTarget(btn)
	check(where .. ": клик попадает в кнопку", got == btn,
		got and got:GetFullName():gsub("^.-LayoutTest%.", "") or "ничего")
end

local function settle()
	task.wait(0.15)
end

local ok, err = pcall(function()
	for _, sc in ipairs(SCREENS) do
		local name, w, h = sc[1], sc[2], sc[3]
		local root = Instance.new("Frame")
		root.Name = "Screen"
		root.Size = UDim2.fromOffset(w, h)
		root.BackgroundTransparency = 1
		root.Parent = screenGui
		UI.Build(function() end, function() end, root)
		UI.SetState(state)
		UI.SetSettings(state.Settings)
		UI.SetLoad(37, 70)
		settle()

		-- Кнопки и панели слева
		local hud = {}
		for _, n in ipairs({ "Coins", "Load", "ShopButton", "GoalsButton", "PetsButton", "MusicToggle",
			"SfxToggle", "InviteButton", "Version" }) do
			local o = root:FindFirstChild(n)
			check(name .. ": есть " .. n, o ~= nil)
			table.insert(hud, o)
		end
		local clash = {}
		local bottom = 0
		for i = 1, #hud do
			if hud[i] then
				bottom = math.max(bottom, hud[i].AbsolutePosition.Y + hud[i].AbsoluteSize.Y - root.AbsolutePosition.Y)
			end
			for j = i + 1, #hud do
				if hud[i] and hud[j] and overlap(hud[i], hud[j]) then
					table.insert(clash, hud[i].Name .. "/" .. hud[j].Name)
				end
			end
		end
		check(name .. ": элементы слева не налезают друг на друга", #clash == 0, table.concat(clash, ", "))
		table.insert(results.logs, string.format("%s %dx%d: левая колонка до y=%d (%.0f%% высоты)", name, w, h,
			bottom, bottom / h * 100))
		checkTexts(name .. ", экран", root, root)
		local sizes = {}
		for _, n in ipairs({ "ShopButton", "GoalsButton", "PetsButton", "InviteButton" }) do
			local b = root:FindFirstChild(n)
			local ic = b:FindFirstChild("Icon")
			check(name .. ": у кнопки " .. n .. " есть иконка", ic ~= nil and ic.Image ~= "" and ic.AbsoluteSize.X >= 28,
				ic and ic.AbsoluteSize.X)
			if b.Text ~= "" then
				table.insert(sizes, string.format("%s «%s» %d", n, b.Text, b.TextBounds.Y))
				check(name .. ": текст кнопки " .. n .. " не мельче 12", b.TextBounds.Y >= 12, b.TextBounds.Y)
				check(name .. ": иконка не налезает на текст " .. n, ic.AbsolutePosition.X + ic.AbsoluteSize.X
					<= b.AbsolutePosition.X + b.AbsoluteSize.X - b.TextBounds.X - 2, ic.AbsolutePosition.X)
			else
				table.insert(sizes, n .. " иконка " .. ic.AbsoluteSize.X)
				check(name .. ": кнопка-иконка " .. n .. " не меньше 40", b.AbsoluteSize.X >= 40, b.AbsoluteSize.X)
			end
		end
		table.insert(results.logs, name .. ": " .. table.concat(sizes, ", "))

		-- Уведомления
		UI.Notify("Новый питомец: Северный олень (+50%)", "big", "egg")
		UI.Notify("+1 234 567 монет за снег", "good", "coin")
		settle()
		checkTexts(name .. ", уведомления", root, root:FindFirstChild("Toasts"))
		local obj = root:FindFirstChild("Toasts"):FindFirstChild("Objective")
		check(name .. ": плашка цели обучения видна", obj ~= nil)
		if obj then
			local tl = obj:FindFirstChild("Text")
			table.insert(results.logs, string.format("%s: цель «%s», шрифт %d", name, tl.Text, tl.TextBounds.Y))
			check(name .. ": текст цели не мельче 11", tl.TextBounds.Y >= 11, tl.TextBounds.Y)
		end
		local toasts = root:FindFirstChild("Toasts")
		for _, t in ipairs(toasts:GetChildren()) do
			if t:IsA("Frame") then
				local covers = {}
				for _, o in ipairs(hud) do
					if o and overlap(t, o) then
						table.insert(covers, o.Name)
					end
				end
				check(name .. ": уведомление не закрывает кнопки слева", #covers == 0, table.concat(covers, ", "))
				break
			end
		end

		-- Кнопки слева
		for _, n in ipairs({ "ShopButton", "GoalsButton", "PetsButton", "MusicToggle", "SfxToggle", "InviteButton" }) do
			checkClick(name .. ", " .. n, root:FindFirstChild(n))
		end

		-- Магазин, все вкладки
		local shop = root:FindFirstChild("Shop")
		for _, tab in ipairs({ "Tools", "Upgrades", "Zones", "Pets", "Rebirth" }) do
			UI.OpenShop(tab)
			settle()
			checkTexts(name .. ", магазин/" .. tab, root, shop)
		end
		for _, b in ipairs(shop:GetDescendants()) do
			if b:IsA("GuiButton") and (b.Name == "Close" or b.Parent.Name == "Tabs") then
				checkClick(name .. ", магазин/" .. b.Name .. " «" .. (b:IsA("TextButton") and b.Text or "икона") .. "»", b)
			end
		end
		-- мимо окна: попадаем в затемнение, оно закрывает магазин
		local bd = root:FindFirstChild("ShopBackdrop")
		check(name .. ": затемнение за магазином", bd and bd.Visible)
		local view = screenGui.AbsoluteSize
		if bd and root.AbsoluteSize.X <= view.X and root.AbsoluteSize.Y <= view.Y then
			local pt = Vector2.new(root.AbsolutePosition.X + 4, root.AbsolutePosition.Y + root.AbsoluteSize.Y - 4)
			local got
			for _, o in ipairs(StarterGui:GetGuiObjectsAtPosition(pt.X, pt.Y)) do
				if o:IsA("GuiButton") or o.Active then
					got = o
					break
				end
			end
			check(name .. ": клик мимо окна попадает в затемнение", got == bd, got and got.Name or "ничего")
		end
		-- текст кнопок рисует отдельная надпись: градиент кнопки её не красит
		for _, n in ipairs({ "ShopButton", "GoalsButton" }) do
			local b = root:FindFirstChild(n)
			local l = b and b:FindFirstChild("Label")
			check(name .. ": " .. n .. " текст поверх градиента", l and b.TextTransparency == 1 and l.Text == b.Text
				and l.TextColor3 == Style.C.text and not l:FindFirstChildOfClass("UIGradient"))
		end
		UI.OpenShop("Pets") -- на этой вкладке больше всего карточек
		settle()
		local list = shop:FindFirstChildWhichIsA("ScrollingFrame")
		check(name .. ": список магазина прокручивается", list.ScrollingEnabled
			and list.AbsoluteCanvasSize.Y > list.AbsoluteWindowSize.Y, tostring(list.AbsoluteCanvasSize))
		shop.Visible = false
		check(name .. ": затемнение убирается вместе с окном", bd and not bd.Visible)

		-- Цели
		UI.ToggleGoals()
		settle()
		local goalsFrame = root:FindFirstChild("Goals")
		checkTexts(name .. ", задания", root, goalsFrame)
		for _, b in ipairs(goalsFrame:GetDescendants()) do
			if b:IsA("GuiButton") and (b.Name == "Close" or b.Parent.Name == "Tabs") then
				checkClick(name .. ", задания/" .. b.Name .. " «" .. (b:IsA("TextButton") and b.Text or "икона") .. "»", b)
			end
		end

		-- Монеты летят в счётчик, число набегает, когда долетят
		UI.SetCoins(100)
		task.wait(1.3)
		UI.SetCoins(600)
		UI.FlyCoins(Vector2.new(root.AbsolutePosition.X + root.AbsoluteSize.X / 2,
			root.AbsolutePosition.Y + root.AbsoluteSize.Y / 2), 500)
		task.wait(0.15)
		local function countFlying()
			local n = 0
			for _, d in ipairs(root:GetDescendants()) do
				if d.Name == "FlyingCoin" then
					n += 1
				end
			end
			return n
		end
		check(name .. ": монеты летят в счётчик", countFlying() >= 3, countFlying())
		task.wait(2)
		check(name .. ": монеты долетели и пропали", countFlying() == 0, countFlying())
		local coinsBox = root:FindFirstChild("Coins", true)
		local coinsText = nil
		for _, d in ipairs(coinsBox and coinsBox:GetDescendants() or {}) do
			if d:IsA("TextLabel") then
				coinsText = d.Text
			end
		end
		check(name .. ": счётчик досчитал до 600", coinsText == "600", coinsText)

		-- Анимация открытия яйца
		Hatch.SHOW_TIME = 30
		Hatch.Play(root, "SnowEgg", "Reindeer", true)
		task.wait(3.3) -- конфетти успело разлететься и исчезнуть
		local hatch = root:FindFirstChild("Hatch")
		check(name .. ": яйцо открылось, видно питомца", hatch ~= nil and hatch:FindFirstChild("PetName") ~= nil
			and hatch:FindFirstChild("View") and #hatch.View:GetChildren() >= 2)
		if hatch then
			checkTexts(name .. ", открытие яйца", root, hatch)
			local pn = hatch:FindFirstChild("PetName")
			if pn then
				table.insert(results.logs, string.format("%s: имя питомца шрифт %d", name, pn.TextBounds.Y))
				check(name .. ": имя питомца крупное (≥ 16)", pn.TextBounds.Y >= 16, pn.TextBounds.Y)
			end
			checkClick(name .. ", открытие яйца: нажатие закрывает", hatch)
		end
		Hatch.Close()
		task.wait(0.4)
		check(name .. ": окно яйца закрылось", root:FindFirstChild("Hatch") == nil)

		root:Destroy()
	end
end)
check("тест без ошибок", ok, err)
screenGui:Destroy()
return results
