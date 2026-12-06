-- Разговор с жителями (Config.QuestNpcs): окно внизу экрана с репликой,
-- заданием, прогрессом и кнопками; «!» и «?» над головами; житель
-- поворачивается к игроку и машет рукой.
--
--   Dialog.Build(root?)          — окно (root — рамка для облачного теста)
--   Dialog.Start(questRemote, notify, onReward) — подсказки, повороты, «Поговорить»
--   Dialog.SetState(state)       — новые данные игрока
--   Dialog.Open(npcId) / Dialog.Close()

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
local ProximityPromptService = game:GetService("ProximityPromptService")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Style = require(script.Parent.Style)
local Sounds = require(script.Parent.Sounds)

local Dialog = {}

local player = Players.LocalPlayer
local make = Style.make
local C = Style.C

local state = nil
local remote = nil
local notifyFn = nil
local rewardFn = nil
local frame, nameL, roleL, speechL, taskBox, taskL, progL, barFill, rewardL, primary, secondary
local openId = nil
local lastStatus = {} -- [npcId] = status (для «вернись за наградой»)
local busy = false

local WAVE_ANIM = "rbxassetid://507770239"
local FACE_DIST = 14
local CLOSE_DIST = 18
Dialog.HOTBAR_GAP = 78

local function fmt(n)
	return Config.FormatNumber(n)
end

---------------------------------------------------------------------------
-- Окно
---------------------------------------------------------------------------
function Dialog.Build(root)
	local parent = root
	if not parent then
		parent = make("ScreenGui", {
			Name = "QuestDialog",
			ResetOnSpawn = false,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = 5,
			Parent = player:WaitForChild("PlayerGui"),
		})
	end
	frame = make("Frame", {
		Name = "Dialog",
		AnchorPoint = Vector2.new(0.5, 1),
		-- над панелью инструментов Roblox внизу экрана (иначе она закрывает кнопки)
		Position = UDim2.new(0.5, 0, 1, -Dialog.HOTBAR_GAP),
		Size = UDim2.new(0.94, 0, 0, 196),
		Visible = false,
		ZIndex = 15, -- над окнами интерфейса, под летящими монетами (20) и затемнением поездки (50)
		Parent = parent,
	})
	make("UISizeConstraint", { MaxSize = Vector2.new(560, 196), Parent = frame })
	Style.panel(frame)

	nameL = make("TextLabel", {
		Name = "NpcName", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 10), Size = UDim2.new(0.5, 0, 0, 26),
		Font = Style.FONT, TextSize = 24, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, ZIndex = 31,
		AutomaticSize = Enum.AutomaticSize.X, Parent = frame,
	})
	Style.textStroke(nameL, 1.5)
	roleL = make("TextLabel", {
		Name = "Role", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 36), Size = UDim2.new(0.6, 0, 0, 16),
		Font = Style.FONT_BODY, TextSize = 13, TextColor3 = C.muted, TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 31, Parent = frame,
	})
	speechL = make("TextLabel", {
		Name = "Speech", BackgroundTransparency = 1, Position = UDim2.fromOffset(16, 54), Size = UDim2.new(1, -32, 0, 40),
		Font = Style.FONT_BODY, TextSize = 15, TextColor3 = C.text, TextWrapped = true,
		TextXAlignment = Enum.TextXAlignment.Left, TextYAlignment = Enum.TextYAlignment.Top, ZIndex = 31, Parent = frame,
	})
	make("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = 15, Parent = speechL })
	speechL.TextScaled = true

	taskBox = make("Frame", {
		Name = "Task", BackgroundColor3 = C.card, Position = UDim2.fromOffset(12, 98), Size = UDim2.new(1, -24, 0, 44),
		ZIndex = 31, Parent = frame,
	})
	Style.corner(10).Parent = taskBox
	Style.icon("target", { Position = UDim2.fromOffset(8, 7), Size = UDim2.fromOffset(22, 22), ZIndex = 32, Parent = taskBox })
	taskL = make("TextLabel", {
		Name = "TaskText", BackgroundTransparency = 1, Position = UDim2.fromOffset(36, 4), Size = UDim2.new(1, -150, 0, 26),
		Font = Style.FONT_BODY, TextColor3 = C.text, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true,
		ZIndex = 32, Parent = taskBox,
	})
	make("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = 15, Parent = taskL })
	progL = make("TextLabel", {
		Name = "Progress", BackgroundTransparency = 1, AnchorPoint = Vector2.new(1, 0), Position = UDim2.new(1, -8, 0, 4),
		Size = UDim2.fromOffset(108, 26), Font = Style.FONT, TextColor3 = C.ice, TextXAlignment = Enum.TextXAlignment.Right,
		TextScaled = true, ZIndex = 32, Parent = taskBox,
	})
	make("UITextSizeConstraint", { MinTextSize = 10, MaxTextSize = 16, Parent = progL })
	local barBg = make("Frame", {
		Name = "Bar", BackgroundColor3 = Color3.fromRGB(26, 38, 64), Position = UDim2.new(0, 36, 1, -11),
		Size = UDim2.new(1, -44, 0, 6), ZIndex = 32, Parent = taskBox,
	})
	Style.corner(3).Parent = barBg
	barFill = make("Frame", { Name = "Fill", BackgroundColor3 = C.good, Size = UDim2.fromScale(0, 1), ZIndex = 33, Parent = barBg })
	Style.corner(3).Parent = barFill

	rewardL = make("TextLabel", {
		Name = "Reward", BackgroundTransparency = 1, Position = UDim2.new(0, 16, 1, -44), Size = UDim2.new(0.4, -16, 0, 34),
		Font = Style.FONT, TextColor3 = C.gold, TextXAlignment = Enum.TextXAlignment.Left, TextScaled = true, ZIndex = 31,
		Parent = frame,
	})
	make("UITextSizeConstraint", { MinTextSize = 11, MaxTextSize = 18, Parent = rewardL })
	Style.textStroke(rewardL, 1.2)

	secondary = Style.button({
		Name = "Bye", Text = "Пока", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(1, -12, 1, -10),
		Size = UDim2.new(0.22, 0, 0, 38), ZIndex = 31, Parent = frame,
	}, C.card, nil, 18)
	primary = Style.button({
		Name = "Action", Text = "", AnchorPoint = Vector2.new(1, 1), Position = UDim2.new(0.78, -28, 1, -10),
		Size = UDim2.new(0.36, 0, 0, 38), ZIndex = 31, Parent = frame,
	}, C.green, nil, 18)
	-- Modal: пока окно на экране, мышь свободна, даже если камера ушла в вид
	-- от первого лица (у стены или навеса камера прижимается к голове, Roblox
	-- прячет курсор и кнопки окна не нажимались)
	secondary.Modal = true
	primary.Modal = true
	secondary.Activated:Connect(function()
		Dialog._press("bye", "кнопка")
	end)
	primary.Activated:Connect(function()
		Dialog._press("primary", "кнопка")
	end)
	return frame
end

-- На компьютере подсказываем клавиши: Q — «Пока», F — главная кнопка
local function keyHint(k)
	if UserInputService.KeyboardEnabled and not UserInputService.TouchEnabled then
		return " [" .. k .. "]"
	end
	return ""
end

local function render()
	if not frame or not openId then
		return
	end
	local npc = Config.GetQuestNpc(openId)
	if not npc then
		return
	end
	local data = state or {}
	local status, step, progress, goal = Config.QuestStatus(data, openId)
	nameL.Text = npc.Name
	roleL.Text = npc.Role
	local q = data.Quests and data.Quests[openId] or {}
	local reward = step and Config.QuestReward(data, step) or 0
	taskBox.Visible = status ~= "done"
	rewardL.Visible = status == "offer" or status == "ready"
	rewardL.Text = "Награда " .. fmt(reward)
	if status == "offer" then
		speechL.Text = ((q.Step or 1) == 1 and (npc.Hello .. ". ") or "") .. step.Say
		taskL.Text = Config.QuestText(step, goal)
		progL.Text = ""
		barFill.Size = UDim2.fromScale(0, 1)
		primary.Text = "Взять задание" .. keyHint("F")
		Style.recolor(primary, C.green)
	elseif status == "active" then
		speechL.Text = step.Say
		taskL.Text = Config.QuestText(step, goal)
		progL.Text = (step.Tool or step.Zone) and "ещё нет" or (fmt(progress) .. " / " .. fmt(goal))
		barFill.Size = UDim2.fromScale(math.clamp(progress / math.max(goal, 1), 0, 1), 1)
		primary.Text = "Хорошо" .. keyHint("F")
		Style.recolor(primary, C.blue)
	elseif status == "ready" then
		speechL.Text = "Вот это да! Держи награду, честно заработано"
		taskL.Text = Config.QuestText(step, goal)
		progL.Text = "готово"
		barFill.Size = UDim2.fromScale(1, 1)
		primary.Text = "Забрать " .. fmt(reward) .. keyHint("F")
		Style.recolor(primary, C.orange)
	else
		speechL.Text = npc.AllDone
		primary.Text = "Пока" .. keyHint("F")
		Style.recolor(primary, C.blue)
	end
	secondary.Visible = status ~= "done"
	secondary.Text = "Пока" .. keyHint("Q")
	primary:SetAttribute("Status", status)
end

-- Нажатие «Пока» / главной кнопки. Приходит и от кнопки, и от своего
-- разбора нажатий мыши (см. Start), и с клавиатуры: повтор в пределах
-- 0,35 с — то же нажатие.
local lastPress = 0
function Dialog._press(which, how)
	if not openId or os.clock() - lastPress < 0.35 then
		return
	end
	lastPress = os.clock()
	print(string.format("[Разговор] нажата «%s» (%s)", which == "bye" and "Пока" or primary.Text, how or "?"))
	if which == "bye" then
		Sounds.Play("Click")
		Dialog.Close()
	else
		Dialog._primary()
	end
end

local function inside(btn, p)
	if not btn.Visible then
		return false
	end
	local a, b = btn.AbsolutePosition, btn.AbsolutePosition + btn.AbsoluteSize
	return p.X >= a.X and p.X <= b.X and p.Y >= a.Y and p.Y <= b.Y
end
Dialog._inside = inside

-- Где на самом деле нажали, в координатах кнопок. В игре координаты нажатия
-- и положения кнопок у этого окна расходились на высоту верхней панели
-- Roblox, поэтому пробуем оба варианта: точку нажатия и её же со сдвигом.
local function pressAt(p)
	local inset = GuiService:GetGuiInset()
	local mouse = UserInputService:GetMouseLocation()
	for _, q in ipairs({ p, mouse - inset, p + inset, mouse }) do
		if inside(secondary, q) then
			return "bye"
		elseif inside(primary, q) then
			return "primary"
		end
	end
	return nil
end
Dialog._pressAt = pressAt

-- что лежит под точкой (для консоли F9)
local function describeAt(p)
	local names = {}
	local pg = player and player:FindFirstChildOfClass("PlayerGui")
	if pg then
		for i, o in ipairs(pg:GetGuiObjectsAtPosition(p.X, p.Y)) do
			if i > 4 then
				break
			end
			table.insert(names, o.Name .. (o:IsA("GuiButton") and "[кн]" or "") .. (o.Active and "[A]" or ""))
		end
	end
	return table.concat(names, " > ")
end

function Dialog._primary()
	if not openId or busy then
		return
	end
	local status = primary:GetAttribute("Status")
	if status == "offer" or status == "ready" then
		busy = true
		local id = openId
		task.spawn(function()
			local ok, res = pcall(function()
				return remote and remote:InvokeServer(status == "offer" and "Accept" or "Claim", id)
			end)
			busy = false
			if ok and res and res.ok then
				Sounds.Play(status == "offer" and "Click" or "Reward")
				if status == "ready" then
					lastStatus[id] = nil
					if rewardFn and res.reward then
						rewardFn(res.reward, primary.AbsolutePosition + primary.AbsoluteSize / 2)
					end
				end
			else
				Sounds.Play("Deny")
			end
		end)
	else
		Sounds.Play("Click")
		Dialog.Close()
	end
end

-- Пока окно открыто, подсказки рядом («Поговорить», «Поехать», «Сдать
-- снег»...) прячем: их можно нажать мышью, и нажатие по кнопке окна
-- уходило в подсказку за ним. Включаем обратно при закрытии.
local hiddenPrompts = {}
local onOpenFn = nil

local function hidePrompts()
	local char = player and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then
		return
	end
	for _, pp in ipairs(workspace:GetDescendants()) do
		if pp:IsA("ProximityPrompt") and pp.Enabled then
			local at = pp.Parent
			local pos = at and (at:IsA("BasePart") and at.Position or at:IsA("Attachment") and at.WorldPosition)
			if pos and (pos - hrp.Position).Magnitude < 40 then
				pp.Enabled = false
				table.insert(hiddenPrompts, pp)
			end
		end
	end
end

local function restorePrompts()
	for _, pp in ipairs(hiddenPrompts) do
		if pp.Parent then
			pp.Enabled = true
		end
	end
	table.clear(hiddenPrompts)
end
Dialog._hiddenPrompts = hiddenPrompts

-- fn() вызывается при открытии окна (закрыть магазин и т.п.)
function Dialog.OnOpen(fn)
	onOpenFn = fn
end

function Dialog.Open(npcId)
	if not frame or not Config.GetQuestNpc(npcId) then
		return
	end
	local wasOpen = openId ~= nil
	openId = npcId
	render()
	if not wasOpen then
		-- для поиска причины «кнопки не нажимаются»: какие экраны сейчас есть
		local pg = player and player:FindFirstChildOfClass("PlayerGui")
		if pg then
			local guis = {}
			for _, g in ipairs(pg:GetChildren()) do
				if g:IsA("ScreenGui") and g.Enabled then
					table.insert(guis, g.Name .. "(" .. g.DisplayOrder .. ")")
				end
			end
			print("[Разговор] открыт; мышь=" .. UserInputService.MouseBehavior.Name .. "; экраны: " .. table.concat(guis, ", "))
		end
		hidePrompts()
		if onOpenFn then
			onOpenFn()
		end
	end
	if not frame.Visible then
		frame.Visible = true
		local sc = frame:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = frame })
		sc.Scale = 0.85
		TweenService:Create(sc, TweenInfo.new(0.22, Enum.EasingStyle.Back, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	end
end

function Dialog.Close()
	openId = nil
	restorePrompts()
	if frame then
		frame.Visible = false
	end
end

function Dialog.IsOpen()
	return openId
end

---------------------------------------------------------------------------
-- Значки над головами и «вернись за наградой»
---------------------------------------------------------------------------
local MARK = {
	offer = { "!", Color3.fromRGB(255, 208, 74) },
	ready = { "?", Color3.fromRGB(255, 208, 74) },
	active = { "?", Color3.fromRGB(170, 184, 206) },
}

local function markOf(model)
	local head = model:FindFirstChild("Head")
	if not head then
		return nil
	end
	local bb = head:FindFirstChild("QuestMark")
	if not bb then
		bb = make("BillboardGui", {
			Name = "QuestMark", Size = UDim2.fromOffset(40, 48), StudsOffset = Vector3.new(0, 3.8, 0),
			AlwaysOnTop = false, LightInfluence = 0, MaxDistance = 120, Parent = head,
		})
		local l = make("TextLabel", {
			Name = "Mark", BackgroundTransparency = 1, Size = UDim2.fromScale(1, 1), Font = Style.FONT, TextScaled = true,
			Text = "", TextColor3 = C.gold, Parent = bb,
		})
		Style.textStroke(l, 3)
	end
	return bb
end

local function refreshMarks()
	for _, m in ipairs(CollectionService:GetTagged("QuestNpc")) do
		local id = m:GetAttribute("QuestNpc")
		local bb = markOf(m)
		if bb and id then
			local status = state and Config.QuestStatus(state, id) or "offer"
			local mk = MARK[status]
			bb.Enabled = mk ~= nil
			if mk then
				bb.Mark.Text = mk[1]
				bb.Mark.TextColor3 = mk[2]
			end
		end
	end
end

function Dialog.SetState(s)
	state = s
	for _, npc in ipairs(Config.QuestNpcs) do
		local status = Config.QuestStatus(s, npc.Id)
		if lastStatus[npc.Id] == "active" and status == "ready" and notifyFn then
			notifyFn(npc.Name .. ": задание готово, загляни за наградой", "good", "quests")
		end
		lastStatus[npc.Id] = status
	end
	refreshMarks()
	render()
end

---------------------------------------------------------------------------
-- Жители поворачиваются к игроку и машут
---------------------------------------------------------------------------
local npcs = {} -- [model] = { yaw, baseYaw, lastWave }

local function step(dt, now)
	local char = player and player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	for _, m in ipairs(CollectionService:GetTagged("QuestNpc")) do
		local root = m:FindFirstChild("HumanoidRootPart")
		if root then
			local t = npcs[m]
			if not t then
				local base = m:GetAttribute("BaseYaw") or 0
				t = { yaw = base, base = base, lastWave = -100, pos = root.Position }
				npcs[m] = t
			end
			local want = t.base
			local dist = math.huge
			if hrp then
				local d = hrp.Position - t.pos
				dist = Vector3.new(d.X, 0, d.Z).Magnitude
				if dist < FACE_DIST and dist > 0.5 then
					want = math.atan2(-d.X, -d.Z)
				end
			end
			if dist < 60 then
				local diff = (want - t.yaw + math.pi) % (2 * math.pi) - math.pi
				if math.abs(diff) > 0.01 then
					t.yaw += diff * math.min(1, dt * 5)
					root.CFrame = CFrame.new(t.pos) * CFrame.Angles(0, t.yaw, 0)
				end
			end
			if dist < 11 and now - t.lastWave > 25 then
				t.lastWave = now
				local hum = m:FindFirstChildOfClass("Humanoid")
				local animator = hum and hum:FindFirstChildOfClass("Animator")
				if animator then
					local a = Instance.new("Animation")
					a.AnimationId = WAVE_ANIM
					local ok, track = pcall(function()
						return animator:LoadAnimation(a)
					end)
					if ok and track then
						track.Priority = Enum.AnimationPriority.Action
						track:Play(0.2)
					end
				end
			end
			if openId == m:GetAttribute("QuestNpc") and dist > CLOSE_DIST then
				Dialog.Close()
			end
		end
	end
end
Dialog._step = step

-- onReward(amount, screenPos) — монеты летят в счётчик от кнопки «Забрать»
function Dialog.Start(questRemote, notify, onReward)
	-- Свой разбор нажатий: в игре нажатия по кнопкам окна иногда не доходили
	-- до самих кнопок. Ловим нажатие мыши/пальца сами и смотрим, куда попало.
	UserInputService.InputBegan:Connect(function(input, processed)
		if not openId or not frame or not frame.Visible then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			local a, b = secondary.AbsolutePosition, primary.AbsolutePosition
			print(string.format("[Разговор] нажатие %d,%d (мышь %s, полоса %s) занято=%s; «Пока» %d,%d; главная %d,%d; под ним: %s",
				p.X, p.Y, tostring(UserInputService:GetMouseLocation()), tostring(GuiService:GetGuiInset()),
				tostring(processed), a.X, a.Y, b.X, b.Y, describeAt(p)))
		elseif t == Enum.UserInputType.Keyboard and not processed then
			if input.KeyCode == Enum.KeyCode.Q then
				Dialog._press("bye", "клавиша Q")
			elseif input.KeyCode == Enum.KeyCode.F then
				Dialog._press("primary", "клавиша F")
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if not openId or not frame or not frame.Visible then
			return
		end
		local t = input.UserInputType
		if t == Enum.UserInputType.MouseButton1 or t == Enum.UserInputType.Touch then
			local p = Vector2.new(input.Position.X, input.Position.Y)
			-- кнопка сама сработает в этом же кадре; если нет — срабатываем мы
			local which = pressAt(p)
			if which then
				task.defer(Dialog._press, which, "своё нажатие")
			end
		end
	end)
	remote = questRemote
	notifyFn = notify
	rewardFn = onReward
	-- после смерти или перезахода окно закрывается и подсказки включаются
	player.CharacterAdded:Connect(function()
		Dialog.Close()
	end)
	ProximityPromptService.PromptTriggered:Connect(function(prompt, who)
		if who == player and prompt.Name == "TalkPrompt" then
			local id = prompt:GetAttribute("NpcId")
			if id then
				Dialog.Open(id)
			end
		end
	end)
	CollectionService:GetInstanceAddedSignal("QuestNpc"):Connect(function()
		task.wait(0.2)
		refreshMarks()
	end)
	refreshMarks()
	RunService.Heartbeat:Connect(function(dt)
		step(dt, os.clock())
	end)
end

return Dialog
