-- Значки-маяки над важными местами: магазин, питомцы, автобус и ближайшая
-- точка сдачи снега. Видны издалека и сквозь дома, вблизи прячутся (там уже
-- есть кнопка «E»).
--
--   Beacons.Start()

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")

local Style = require(script.Parent:WaitForChild("Style"))

local Beacons = {}

local NEAR = 28 -- ближе этого значок не нужен
local FAR = 320 -- дальше не показываем, чтобы не мельтешило

local KINDS = {
	ShopPoint = { icon = "shop", text = "Магазин", color = Color3.fromRGB(255, 214, 90) },
	PetShopPoint = { icon = "pets", text = "Питомцы", color = Color3.fromRGB(255, 160, 200) },
	BusDoor = { icon = "zone", text = "Автобус", color = Color3.fromRGB(140, 210, 255) },
	SellPoint = { icon = "coin", text = "Сдать снег", color = Color3.fromRGB(255, 214, 90), nearestOnly = true },
}

local folder = nil
local items = {} -- [part] = { gui, kind }

local function makeGui(part, kind)
	local cfg = KINDS[kind]
	local bb = Instance.new("BillboardGui")
	bb.Name = "Beacon_" .. kind
	bb.Size = UDim2.fromOffset(110, 66)
	bb.StudsOffsetWorldSpace = Vector3.new(0, math.max(part.Size.Y / 2, 1) + 7, 0)
	bb.AlwaysOnTop = true
	bb.LightInfluence = 0
	bb.Adornee = part
	bb.Enabled = false
	local circle = Instance.new("Frame")
	circle.Name = "Circle"
	circle.AnchorPoint = Vector2.new(0.5, 0)
	circle.Position = UDim2.new(0.5, 0, 0, 0)
	circle.Size = UDim2.fromOffset(42, 42)
	circle.BackgroundColor3 = Color3.fromRGB(30, 44, 70)
	circle.BackgroundTransparency = 0.15
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(1, 0)
	corner.Parent = circle
	local ring = Instance.new("UIStroke")
	ring.Thickness = 2.5
	ring.Color = cfg.color
	ring.Parent = circle
	circle.Parent = bb
	Style.icon(cfg.icon, {
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(28, 28),
		Parent = circle,
	})
	local t = Instance.new("TextLabel")
	t.Name = "Text"
	t.BackgroundTransparency = 1
	t.Position = UDim2.fromOffset(0, 44)
	t.Size = UDim2.new(1, 0, 0, 20)
	t.Font = Enum.Font.FredokaOne
	t.Text = cfg.text
	t.TextScaled = true
	t.TextColor3 = cfg.color
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(20, 26, 40)
	stroke.Parent = t
	t.Parent = bb
	bb.Parent = folder
	return bb
end

local function add(part, kind)
	if items[part] or not part:IsA("BasePart") then
		return
	end
	items[part] = { gui = makeGui(part, kind), kind = kind }
	part.AncestryChanged:Connect(function()
		if not part:IsDescendantOf(workspace) and items[part] then
			items[part].gui:Destroy()
			items[part] = nil
		end
	end)
end

-- Один проход: что показать при игроке в точке pos (вынесено для теста).
-- hideSell — рюкзак полный, к сдаче уже ведёт золотой луч с подписью.
function Beacons._Update(pos, hideSell)
	local nearestSell, nearestDist = nil, math.huge
	for part, e in pairs(items) do
		if e.kind == "SellPoint" then
			local d = (part.Position - pos).Magnitude
			if d < nearestDist then
				nearestSell, nearestDist = part, d
			end
		end
	end
	for part, e in pairs(items) do
		local d = (part.Position - pos).Magnitude
		local show = d > NEAR and d < FAR
		if KINDS[e.kind].nearestOnly then
			show = show and part == nearestSell and not hideSell
		end
		e.gui.Enabled = show
	end
end

function Beacons._Items()
	return items
end

function Beacons.Start(parentGui)
	folder = Instance.new("Folder")
	folder.Name = "Beacons"
	folder.Parent = parentGui or Players.LocalPlayer:WaitForChild("PlayerGui")
	for kind in pairs(KINDS) do
		for _, p in ipairs(CollectionService:GetTagged(kind)) do
			add(p, kind)
		end
		CollectionService:GetInstanceAddedSignal(kind):Connect(function(p)
			add(p, kind)
		end)
	end
	task.spawn(function()
		while true do
			local char = Players.LocalPlayer and Players.LocalPlayer.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp then
				local p = Players.LocalPlayer
				local load = p:GetAttribute("Load") or 0
				local cap = p:GetAttribute("Capacity") or 1
				Beacons._Update(hrp.Position, load >= cap - 0.05)
			end
			task.wait(0.5)
		end
	end)
end

return Beacons
