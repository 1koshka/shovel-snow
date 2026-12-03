-- Питомцы, которые ходят за игроками. Сервер пишет в атрибут игрока "Pets"
-- список Id через запятую, клиент строит модели из Config.PetModels и
-- каждый кадр плавно ведёт их за персонажем.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Pets = {}

local folder = Instance.new("Folder")
folder.Name = "ClientPets"
folder.Parent = workspace

-- Места питомцев относительно игрока (сзади и по бокам)
local SLOTS = {
	Vector3.new(-3.2, 0, 2.6),
	Vector3.new(3.2, 0, 2.6),
	Vector3.new(0, 0, 4.6),
}
local FOLLOW_SPEED = 6 -- чем больше, тем плотнее за игроком
local MAX_DIST = 200 -- дальше от камеры питомцев не рисуем

local tracked = {} -- [player] = { ids = "..", models = { {model, offset, pos, yaw} } }

local function buildModel(id)
	local def = Config.PetModels[id]
	if not def then
		return nil
	end
	local model = Instance.new("Model")
	model.Name = id
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.new(0.2, 0.2, 0.2)
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = CFrame.identity -- опорная точка модели: земля под питомцем
	root.Parent = model
	model.PrimaryPart = root
	for _, d in ipairs(def) do
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CanTouch = false
		p.CastShadow = false
		p.TopSurface = Enum.SurfaceType.Smooth
		p.BottomSurface = Enum.SurfaceType.Smooth
		p.Material = d.Neon and Enum.Material.Neon or Enum.Material.SmoothPlastic
		p.Color = Color3.fromRGB(d.Color[1], d.Color[2], d.Color[3])
		local s = d.Size
		local extra = CFrame.identity
		if d.Shape == "Ball" then
			p.Shape = Enum.PartType.Ball
			p.Size = Vector3.new(s[1], s[1], s[1])
		elseif d.Shape == "Ellipsoid" then
			p.Size = Vector3.new(s[1], s[2], s[3])
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = p
		elseif d.Shape == "VCyl" then
			p.Shape = Enum.PartType.Cylinder
			p.Size = Vector3.new(s[2], s[1], s[1]) -- ось цилиндра — X
			extra = CFrame.Angles(0, 0, math.pi / 2)
		else
			p.Size = Vector3.new(s[1], s[2], s[3])
		end
		local r = d.Rot or { 0, 0, 0 }
		local local_ = CFrame.new(d.Pos[1], d.Pos[2], d.Pos[3])
			* CFrame.Angles(math.rad(r[1]), math.rad(r[2]), math.rad(r[3])) * extra
		p.Parent = model
		p.CFrame = local_
	end
	return model
end

local function clear(entry)
	for _, m in ipairs(entry.models) do
		m.model:Destroy()
	end
	entry.models = {}
end

local function rebuild(player)
	local entry = tracked[player]
	if not entry then
		return
	end
	local ids = entry.getIds()
	if ids == entry.ids then
		return
	end
	entry.ids = ids
	clear(entry)
	local i = 0
	for id in string.gmatch(ids, "[^,]+") do
		local model = SLOTS[i + 1] and buildModel(id)
		if model then
			i += 1
			model.Parent = folder
			table.insert(entry.models, { model = model, offset = SLOTS[i], pos = nil, yaw = 0,
				phase = i * 1.7 })
		end
	end
end

local function track(player)
	tracked[player] = {
		ids = nil,
		models = {},
		getChar = function()
			return player.Character
		end,
		getIds = function()
			return player:GetAttribute("Pets") or ""
		end,
	}
	player:GetAttributeChangedSignal("Pets"):Connect(function()
		rebuild(player)
	end)
	rebuild(player)
end

local function untrack(player)
	local entry = tracked[player]
	if entry then
		clear(entry)
		tracked[player] = nil
	end
end

local function step(dt, camPos, now)
	if not camPos then
		local cam = workspace.CurrentCamera
		camPos = cam and cam.CFrame.Position
	end
	now = now or os.clock()
	local alpha = 1 - math.exp(-FOLLOW_SPEED * dt)
	for _, entry in pairs(tracked) do
		local char = entry.getChar()
		local root = char and char:FindFirstChild("HumanoidRootPart")
		local hum = char and char:FindFirstChildOfClass("Humanoid")
		local visible = root ~= nil and camPos ~= nil and (root.Position - camPos).Magnitude < MAX_DIST
		for _, m in ipairs(entry.models) do
			if not visible then
				if m.model.Parent then
					m.model.Parent = nil
				end
				m.pos = nil
			else
				if not m.model.Parent then
					m.model.Parent = folder
				end
				local feetY = root.Position.Y - root.Size.Y / 2
					- ((hum and hum.RigType == Enum.HumanoidRigType.R15) and hum.HipHeight or 2)
				local flat = CFrame.new(root.Position) * CFrame.Angles(0, select(2, root.CFrame:ToOrientation()), 0)
				local target = flat:PointToWorldSpace(m.offset)
				target = Vector3.new(target.X, feetY, target.Z)
				if not m.pos or (m.pos - target).Magnitude > 40 then
					m.pos = target
				end
				local prev = m.pos
				m.pos = prev:Lerp(target, alpha)
				local move = m.pos - prev
				if Vector3.new(move.X, 0, move.Z).Magnitude > 0.02 then
					m.yaw = math.atan2(-move.X, -move.Z)
				elseif (root.Position - m.pos).Magnitude > 0.5 then
					local look = root.Position - m.pos
					m.yaw = math.atan2(-look.X, -look.Z)
				end
				local moving = (target - m.pos).Magnitude > 0.3
				local bob = moving and math.abs(math.sin(now * 10 + m.phase)) * 0.35
					or (math.sin(now * 2 + m.phase) + 1) * 0.06
				m.model:PivotTo(CFrame.new(m.pos + Vector3.new(0, bob, 0)) * CFrame.Angles(0, m.yaw, 0))
			end
		end
	end
end

function Pets.Start()
	Players.PlayerAdded:Connect(track)
	Players.PlayerRemoving:Connect(untrack)
	for _, p in ipairs(Players:GetPlayers()) do
		track(p)
	end
	RunService.RenderStepped:Connect(step)
end

-- Для облачного теста (там нет LocalPlayer и кадров)
Pets._BuildModel = buildModel
Pets._Step = step
function Pets._TrackFake(key, char, ids)
	tracked[key] = {
		ids = nil,
		models = {},
		getChar = function()
			return char
		end,
		getIds = function()
			return ids
		end,
	}
	rebuild(key)
	return tracked[key]
end
Pets._Untrack = untrack

return Pets
