-- Жители с заданиями (Config.QuestNpcs): ставит их на карту и принимает
-- от клиента «взять задание» / «забрать награду» (Remotes.Quest).

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local CollectionService = game:GetService("CollectionService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Analytics = require(script.Parent.Analytics)

local QuestService = {}

local DataService, Remotes
local TALK_DISTANCE = 24
local IDLE_ANIM = "rbxassetid://507766666"

local function rgb(t)
	return Color3.fromRGB(t[1], t[2], t[3])
end

---------------------------------------------------------------------------
-- Внешность: тело R15 нужных цветов + головной убор и шарф из деталей
---------------------------------------------------------------------------
local function accessory(model, head, name, size, offset, color, material, shape, sphere)
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = material or Enum.Material.SmoothPlastic -- ткань в тени выглядела бурой
	if shape then
		p.Shape = shape
	end
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Massless = true
	p.Anchored = false
	p.CFrame = head.CFrame * offset
	if sphere then
		local m = Instance.new("SpecialMesh")
		m.MeshType = Enum.MeshType.Sphere
		m.Parent = p
	end
	local w = Instance.new("WeldConstraint")
	w.Part0 = head
	w.Part1 = p
	w.Parent = p
	p.Parent = model
	return p
end

local HATS = {}
function HATS.Scarf(model, head, h, look)
	local cloth = Color3.fromRGB(252, 206, 52)
	accessory(model, head, "Headscarf", Vector3.new(1.22, 0.82, 1.22) * h, CFrame.new(0, 0.3 * h, 0.07 * h), cloth,
		nil, nil, true)
	accessory(model, head, "ScarfBack", Vector3.new(0.98 * h, 0.85 * h, 0.22 * h), CFrame.new(0, -0.05 * h, 0.46 * h),
		cloth)
	accessory(model, head, "ScarfKnot", Vector3.new(0.3, 0.26, 0.26) * h, CFrame.new(0, -0.56 * h, -0.36 * h),
		cloth:Lerp(Color3.new(0, 0, 0), 0.15), nil, nil, true)
end
function HATS.Cap(model, head, h)
	local navy = Color3.fromRGB(44, 92, 190)
	accessory(model, head, "CapCrown", Vector3.new(1.2, 0.64, 1.2) * h, CFrame.new(0, 0.4 * h, 0.04 * h), navy,
		nil, nil, true)
	accessory(model, head, "CapVisor", Vector3.new(0.8 * h, 0.06 * h, 0.5 * h), CFrame.new(0, 0.24 * h, -0.62 * h),
		navy)
end
function HATS.DriverCap(model, head, h)
	local navy = Color3.fromRGB(30, 40, 72)
	accessory(model, head, "CapCrown", Vector3.new(0.36 * h, 1.16 * h, 1.16 * h),
		CFrame.new(0, 0.52 * h, 0) * CFrame.Angles(0, 0, math.rad(90)), navy, nil, Enum.PartType.Cylinder)
	accessory(model, head, "CapBand", Vector3.new(0.14 * h, 1.18 * h, 1.18 * h),
		CFrame.new(0, 0.38 * h, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(20, 20, 24), nil,
		Enum.PartType.Cylinder)
	accessory(model, head, "CapVisor", Vector3.new(0.8 * h, 0.06 * h, 0.42 * h), CFrame.new(0, 0.34 * h, -0.66 * h)
		* CFrame.Angles(math.rad(-12), 0, 0), Color3.fromRGB(16, 16, 18), Enum.Material.SmoothPlastic)
	accessory(model, head, "CapBadge", Vector3.new(0.2, 0.16, 0.05) * h, CFrame.new(0, 0.5 * h, -0.59 * h),
		Color3.fromRGB(240, 196, 70), Enum.Material.Metal)
end
function HATS.Beanie(model, head, h)
	accessory(model, head, "Beanie", Vector3.new(1.3, 0.84, 1.3) * h, CFrame.new(0, 0.38 * h, 0.02 * h),
		Color3.fromRGB(250, 250, 252), nil, nil, true)
	accessory(model, head, "BeanieBand", Vector3.new(0.18 * h, 1.32 * h, 1.32 * h),
		CFrame.new(0, 0.2 * h, 0) * CFrame.Angles(0, 0, math.rad(90)), Color3.fromRGB(222, 52, 62), nil,
		Enum.PartType.Cylinder)
	accessory(model, head, "Pompom", Vector3.new(0.38, 0.38, 0.38) * h, CFrame.new(0, 0.84 * h, 0.02 * h),
		Color3.fromRGB(222, 52, 62), nil, nil, true)
	accessory(model, head, "Goggles", Vector3.new(0.92 * h, 0.22 * h, 0.12 * h), CFrame.new(0, 0.5 * h, -0.56 * h)
		* CFrame.Angles(math.rad(-15), 0, 0), Color3.fromRGB(255, 150, 40), Enum.Material.Glass)
end

local function scarf(model, head, h, color)
	accessory(model, head, "NeckScarf", Vector3.new(0.28 * h, 0.92 * h, 0.92 * h),
		CFrame.new(0, -0.6 * h, 0.02 * h) * CFrame.Angles(0, 0, math.rad(90)), color, nil, Enum.PartType.Cylinder)
	accessory(model, head, "ScarfTail", Vector3.new(0.24 * h, 0.7 * h, 0.1 * h), CFrame.new(0.22 * h, -1.0 * h, -0.44 * h)
		* CFrame.Angles(math.rad(-8), 0, math.rad(6)), color)
end

local function nameTag(head, npc)
	local bb = Instance.new("BillboardGui")
	bb.Name = "NameTag"
	bb.Size = UDim2.fromOffset(150, 44)
	bb.StudsOffset = Vector3.new(0, 2.2, 0)
	bb.MaxDistance = 45
	bb.LightInfluence = 0
	bb.Parent = head
	-- тёмная плашка: надпись читается и на фоне других табличек
	local bg = Instance.new("Frame")
	bg.Name = "Plate"
	bg.AnchorPoint = Vector2.new(0.5, 0)
	bg.Position = UDim2.fromScale(0.5, 0)
	bg.Size = UDim2.new(0, 0, 1, 0)
	bg.AutomaticSize = Enum.AutomaticSize.X
	bg.BackgroundColor3 = Color3.fromRGB(22, 32, 52)
	bg.BackgroundTransparency = 0.25
	bg.Parent = bb
	Instance.new("UICorner", bg).CornerRadius = UDim.new(0, 10)
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft = UDim.new(0, 10)
	pad.PaddingRight = UDim.new(0, 10)
	pad.Parent = bg
	local list = Instance.new("UIListLayout")
	list.HorizontalAlignment = Enum.HorizontalAlignment.Center
	list.SortOrder = Enum.SortOrder.LayoutOrder
	list.Parent = bg
	local n = Instance.new("TextLabel")
	n.Name = "NpcName"
	n.BackgroundTransparency = 1
	n.Size = UDim2.fromOffset(0, 24)
	n.AutomaticSize = Enum.AutomaticSize.X
	n.Font = Enum.Font.FredokaOne
	n.TextSize = 21
	n.TextColor3 = Color3.fromRGB(255, 255, 255)
	n.Text = npc.Name
	n.LayoutOrder = 1
	n.Parent = bg
	local r = Instance.new("TextLabel")
	r.Name = "Role"
	r.BackgroundTransparency = 1
	r.Size = UDim2.fromOffset(0, 17)
	r.AutomaticSize = Enum.AutomaticSize.X
	r.Font = Enum.Font.GothamBold
	r.TextSize = 13
	r.TextColor3 = Color3.fromRGB(200, 214, 236)
	r.Text = npc.Role
	r.LayoutOrder = 2
	r.Parent = bg
end

function QuestService.BuildNpc(npc, parent)
	local look = npc.Look
	local desc = Instance.new("HumanoidDescription")
	desc.HeadColor = rgb(look.Skin)
	desc.LeftArmColor = rgb(look.Coat)
	desc.RightArmColor = rgb(look.Coat)
	desc.TorsoColor = rgb(look.Coat)
	desc.LeftLegColor = rgb(look.Pants)
	desc.RightLegColor = rgb(look.Pants)
	local ok, model = pcall(function()
		return Players:CreateHumanoidModelFromDescription(desc, Enum.HumanoidRigType.R15)
	end)
	if not ok or not model then
		warn("[QuestService] не удалось создать жителя", npc.Id, model)
		return nil
	end
	model.Name = npc.Id
	local hum = model:FindFirstChildOfClass("Humanoid")
	local hrp = model:FindFirstChild("HumanoidRootPart")
	local head = model:FindFirstChild("Head")
	hum.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	hum.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
	hrp.Anchored = true
	-- ладони в цвет кожи (варежки — в цвет куртки было бы мрачно)
	for _, n in ipairs({ "LeftHand", "RightHand" }) do
		local p = model:FindFirstChild(n)
		if p then
			p.Color = rgb(look.Skin)
		end
	end
	local standY = hum.HipHeight + hrp.Size.Y / 2
	model:PivotTo(CFrame.new(npc.Pos + Vector3.new(0, standY, 0)) * CFrame.Angles(0, npc.Yaw or 0, 0))
	local h = head.Size.Y
	if HATS[look.Hat] then
		HATS[look.Hat](model, head, h, look)
	end
	scarf(model, head, h, rgb(look.Coat):Lerp(Color3.new(1, 1, 1), 0.45))
	nameTag(head, npc)

	local pp = Instance.new("ProximityPrompt")
	pp.Name = "TalkPrompt"
	pp.ActionText = "Поговорить"
	pp.ObjectText = npc.Name
	pp.MaxActivationDistance = 10
	pp.RequiresLineOfSight = false
	pp.HoldDuration = 0
	pp:SetAttribute("NpcId", npc.Id)
	pp.Parent = hrp

	model:SetAttribute("QuestNpc", npc.Id)
	model:SetAttribute("BaseYaw", npc.Yaw or 0)
	CollectionService:AddTag(model, "QuestNpc")
	model.Parent = parent

	local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
	local anim = Instance.new("Animation")
	anim.AnimationId = IDLE_ANIM
	local okA, track = pcall(function()
		return animator:LoadAnimation(anim)
	end)
	if okA and track then
		track.Looped = true
		track:Play()
	end
	return model
end

---------------------------------------------------------------------------
-- Взять задание / забрать награду
---------------------------------------------------------------------------
local function npcModel(npcId)
	for _, m in ipairs(CollectionService:GetTagged("QuestNpc")) do
		if m:GetAttribute("QuestNpc") == npcId then
			return m
		end
	end
	return nil
end

local function closeEnough(player, npcId)
	local char = typeof(player) == "Instance" and player:IsA("Player") and player.Character
	if not char then
		return true -- тесты без персонажа
	end
	local hrp = char:FindFirstChild("HumanoidRootPart")
	local m = npcModel(npcId)
	if not hrp or not m then
		return false
	end
	return (m:GetPivot().Position - hrp.Position).Magnitude <= TALK_DISTANCE
end

function QuestService.Handle(player, action, npcId)
	local data = DataService.Get(player)
	local npc = type(npcId) == "string" and Config.GetQuestNpc(npcId)
	if not data or not npc or not closeEnough(player, npcId) then
		return { ok = false }
	end
	data.Quests = data.Quests or {}
	local status, step, _, goal = Config.QuestStatus(data, npcId)
	local q = data.Quests[npcId] or {}
	if action == "Accept" and status == "offer" then
		data.Quests[npcId] = {
			Step = q.Step or 1,
			Active = true,
			Base = step.Stat and Config.QuestStatValue(data, step.Stat) or 0,
			Goal = goal,
		}
		DataService.Changed(player)
		Analytics.Custom(player, "QuestAccepted", q.Step or 1)
		return { ok = true }
	elseif action == "Claim" and status == "ready" then
		local reward = Config.QuestReward(data, step)
		data.Coins += reward
		data.Quests[npcId] = { Step = (q.Step or 1) + 1 }
		DataService.Changed(player)
		Analytics.Earn(player, reward, data.Coins, "Gameplay", "Quest:" .. npcId)
		if typeof(player) == "Instance" and player:IsA("Player") then
			Remotes.Fx:FireClient(player, "coins", reward)
			Remotes.Notify:FireClient(player, string.format("%s: задание выполнено. +%s монет", npc.Name,
				Config.FormatNumber(reward)), "big", "quests")
		end
		return { ok = true, reward = reward }
	end
	return { ok = false }
end

function QuestService.Init(deps)
	DataService = deps.DataService
	Remotes = deps.Remotes
	local map = workspace:FindFirstChild("Map")
	local folder = Instance.new("Folder")
	folder.Name = "NPCs"
	folder.Parent = map or workspace
	for _, npc in ipairs(Config.QuestNpcs) do
		local ok, err = pcall(QuestService.BuildNpc, npc, folder)
		if not ok then
			warn("[QuestService]", npc.Id, err)
		end
	end
	if Remotes.Quest then
		Remotes.Quest.OnServerInvoke = function(player, action, npcId)
			return QuestService.Handle(player, action, npcId)
		end
	end
end

return QuestService
