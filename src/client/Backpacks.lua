-- Рюкзак для снега на спине у каждого игрока (рисует клиент).
-- Размер растёт с вместимостью (атрибут игрока "Capacity"), шапка снега
-- сверху — с заполнением (атрибут "Load"). Полный рюкзак «переполнен».
--
--   Backpacks.Start()
--   Backpacks.MouthOf(player) — точка, откуда вылетает снег при сдаче

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Backpacks = {}

local folder = Instance.new("Folder")
folder.Name = "ClientBackpacks"
folder.Parent = workspace

local MAX_DIST = 160
local BODY = Vector3.new(1.7, 2.0, 0.95) -- при масштабе 1

local tracked = {} -- [key] = { getChar, getLoad, getCap, model, parts, scale, fill }

local function newPart(props, parent)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	for k, v in pairs(props) do
		p[k] = v
	end
	p.Parent = parent
	return p
end

-- Масштаб рюкзака по вместимости: 1 в начале, до 1.6 на максимуме ведра
function Backpacks.ScaleFor(capacity)
	local full = Config.CapacityPerLevel * 10
	local k = math.clamp(((capacity or Config.BaseCapacity) - Config.BaseCapacity) / full, 0, 1)
	return 1 + k * 0.6
end

-- Строит модель в масштабе 1; детали двигаются по смещениям каждый кадр
local function build()
	local m = Instance.new("Model")
	m.Name = "Backpack"
	local parts = {}
	local function add(name, props, offset)
		local p = newPart(props, m)
		p.Name = name
		table.insert(parts, { part = p, offset = offset, size = p.Size })
		return p
	end
	local blue = Color3.fromRGB(60, 130, 210)
	local dark = Color3.fromRGB(35, 70, 120)
	add("Body", { Size = BODY, Color = blue, Material = Enum.Material.SmoothPlastic }, CFrame.new(0, 0, 0))
	add("Pocket", { Size = Vector3.new(1.2, 0.8, 0.3), Color = dark, Material = Enum.Material.SmoothPlastic },
		CFrame.new(0, -0.45, BODY.Z / 2 + 0.12))
	add("Rim", { Size = Vector3.new(BODY.X + 0.14, 0.22, BODY.Z + 0.14), Color = dark,
		Material = Enum.Material.SmoothPlastic }, CFrame.new(0, BODY.Y / 2 - 0.05, 0))
	for _, x in ipairs({ -0.5, 0.5 }) do
		add("Strap", { Size = Vector3.new(0.22, 0.3, 0.5), Color = dark, Material = Enum.Material.SmoothPlastic },
			CFrame.new(x, BODY.Y / 2 - 0.25, -BODY.Z / 2 - 0.15))
	end
	-- на спинке рюкзака число: сколько снега внутри (видят все)
	local body = parts[1].part
	local gui = Instance.new("SurfaceGui")
	gui.Name = "Count"
	gui.Face = Enum.NormalId.Back
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = 60
	gui.LightInfluence = 0
	gui.MaxDistance = 60
	local text = Instance.new("TextLabel")
	text.Name = "Text"
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(0.94, 0.3)
	text.Position = UDim2.fromScale(0.03, 0.12)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.TextColor3 = Color3.new(1, 1, 1)
	text.Text = ""
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(20, 40, 70)
	stroke.Parent = text
	text.Parent = gui
	gui.Parent = body
	local snow = add("Snow", { Size = Vector3.new(BODY.X - 0.1, 1, BODY.Z - 0.1), Color = Color3.fromRGB(245, 248, 255),
		Material = Enum.Material.Snow, Transparency = 1 }, CFrame.new(0, BODY.Y / 2, 0))
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.Sphere
	mesh.Parent = snow
	return m, parts, snow, text
end

local function torsoOf(char)
	return char and (char:FindFirstChild("UpperTorso") or char:FindFirstChild("Torso"))
end

local function placeModel(e, torso)
	local s = e.scale
	-- спина — +Z торса; рюкзак прижат к спине
	local anchor = torso.CFrame * CFrame.new(0, 0.15 * s, torso.Size.Z / 2 + BODY.Z * s / 2 + 0.02)
	for _, p in ipairs(e.parts) do
		local o = p.offset
		if p.part.Name == "Snow" then
			local h = 0.15 + e.fill * 0.85 + (e.fill >= 0.999 and 0.25 or 0)
			p.part.Size = Vector3.new((BODY.X - 0.1) * s, h * s, (BODY.Z - 0.1) * s)
			p.part.Transparency = e.fill > 0.02 and 0 or 1
			p.part.CFrame = anchor * CFrame.new(0, (BODY.Y / 2 - 0.05) * s, 0)
		else
			p.part.Size = p.size * s
			p.part.CFrame = anchor * CFrame.new(o.Position * s) * (o - o.Position)
		end
	end
end

local function step(_, camPosArg)
	local cam = workspace.CurrentCamera
	local camPos = camPosArg or (cam and cam.CFrame.Position)
	for _, e in pairs(tracked) do
		local torso = torsoOf(e.getChar())
		local visible = torso ~= nil and (not camPos or (torso.Position - camPos).Magnitude < MAX_DIST)
		if not visible then
			if e.model.Parent then
				e.model.Parent = nil
			end
		else
			if not e.model.Parent then
				e.model.Parent = folder
			end
			local cap = e.getCap()
			e.scale = Backpacks.ScaleFor(cap)
			local target = math.clamp((e.getLoad() or 0) / math.max(cap or 1, 1), 0, 1)
			e.fill += (target - e.fill) * 0.25
			if math.abs(target - e.fill) < 0.01 then
				e.fill = target
			end
			placeModel(e, torso)
			local label = string.format("%d/%d", math.floor((e.getLoad() or 0) + 0.5), math.floor(cap or 0))
			if e.countText and e.countText.Text ~= label then
				e.countText.Text = label
				e.countText.TextColor3 = target >= 0.999 and Color3.fromRGB(255, 120, 110) or Color3.new(1, 1, 1)
			end
		end
	end
end

local function trackKey(key, getChar, getLoad, getCap)
	local model, parts, snow, countText = build()
	tracked[key] = { getChar = getChar, getLoad = getLoad, getCap = getCap, model = model, parts = parts,
		snow = snow, countText = countText, scale = 1, fill = 0 }
	return tracked[key]
end

local function untrack(key)
	local e = tracked[key]
	if e then
		e.model:Destroy()
		tracked[key] = nil
	end
end

function Backpacks.MouthOf(player)
	local e = tracked[player]
	if e and e.snow and e.model.Parent then
		return e.snow.Position + Vector3.new(0, 0.3, 0)
	end
	local torso = torsoOf(player.Character)
	return torso and torso.Position
end

function Backpacks.Start()
	local function add(p)
		trackKey(p, function()
			return p.Character
		end, function()
			return p:GetAttribute("Load")
		end, function()
			return p:GetAttribute("Capacity")
		end)
	end
	Players.PlayerAdded:Connect(add)
	Players.PlayerRemoving:Connect(untrack)
	for _, p in ipairs(Players:GetPlayers()) do
		add(p)
	end
	RunService.RenderStepped:Connect(step)
end

-- Для облачного теста
Backpacks._Track = trackKey
Backpacks._Untrack = untrack
Backpacks._Step = step

return Backpacks
