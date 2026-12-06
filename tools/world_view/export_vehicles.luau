-- Выставка техники для просмотра: машины на пустой площадке, в каждой —
-- настоящий R15-персонаж с анимацией сидения (как у игрока).
-- python3 tools/world_view/export.py --script tools/world_view/export_vehicles.luau
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")
local server = ServerScriptService:WaitForChild("Server")
local Vehicles = require(server:WaitForChild("Vehicles"))
local ToolService = require(server:WaitForChild("ToolService"))

for _, c in ipairs(workspace:GetChildren()) do
	if c:IsA("BasePart") and not c:IsA("Terrain") then
		c:Destroy()
	end
end
local floor = Instance.new("Part")
floor.Anchored = true
floor.Size = Vector3.new(400, 2, 400)
floor.CFrame = CFrame.new(0, -1, 0)
floor.Color = Color3.fromRGB(235, 240, 248)
floor.Material = Enum.Material.Snow
floor.Parent = workspace

local log = {}
local function rig(at)
	local ok, m = pcall(function()
		local d = Instance.new("HumanoidDescription")
		d.HeadColor = Color3.fromRGB(234, 184, 146)
		d.TorsoColor = Color3.fromRGB(40, 90, 170)
		d.LeftArmColor = Color3.fromRGB(234, 184, 146)
		d.RightArmColor = Color3.fromRGB(234, 184, 146)
		d.LeftLegColor = Color3.fromRGB(50, 50, 60)
		d.RightLegColor = Color3.fromRGB(50, 50, 60)
		return Players:CreateHumanoidModelFromDescription(d, Enum.HumanoidRigType.R15)
	end)
	if not ok then
		table.insert(log, "rig: " .. tostring(m))
		return nil
	end
	m:PivotTo(CFrame.new(at + Vector3.new(0, 3, 0)))
	m.Parent = workspace
	return m
end

local spots = { Tractor = Vector3.new(-8, 0, 0), Snowplow = Vector3.new(12, 0, 0) }
for id, at in pairs(spots) do
	local char = rig(at)
	if char then
		char.HumanoidRootPart.Anchored = true
		local ok, err = pcall(ToolService.MountVehicle, char, id)
		table.insert(log, id .. " mount " .. tostring(ok) .. " " .. tostring(err))
	else
		local m = Vehicles.Build(id)
		m:PivotTo(CFrame.new(at))
		m.Parent = workspace
	end
end
task.wait(2)
for _, d in ipairs(workspace:GetDescendants()) do
	if d.Name:match("^LoadSnow") then
		d.Transparency = 0
	end
end

local SHAPES = { Block = 0, Ball = 1, Cylinder = 2, Wedge = 3, CornerWedge = 4 }
local mats, matIndex = {}, {}
local function mat(m)
	local n = m.Name
	if not matIndex[n] then
		table.insert(mats, n)
		matIndex[n] = #mats - 1
	end
	return matIndex[n]
end
local function r(x)
	return math.floor(x * 100 + 0.5) / 100
end
local parts = {}
for _, d in ipairs(workspace:GetDescendants()) do
	if d:IsA("BasePart") and d.Transparency < 0.98 and not d:IsA("Terrain") and d ~= floor then
		local shape = 0
		if d:IsA("Part") then
			shape = SHAPES[d.Shape.Name] or 0
		end
		local mesh = d:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Enum.MeshType.Sphere then
			shape = 1
		end
		local s = d.Size
		if d:IsA("MeshPart") then
			s = s * 0.92 -- части тела R15 — коробками чуть меньше
		end
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = d.CFrame:GetComponents()
		table.insert(parts, {
			shape, r(s.X), r(s.Y), r(s.Z),
			r(x), r(y), r(z), r(r00), r(r01), r(r02), r(r10), r(r11), r(r12), r(r20), r(r21), r(r22),
			d.Color:ToHex(), mat(d.Material), r(d.Transparency), nil,
		})
	end
end
local heights = {}
local STEP, HALF = 6, 600
for _ = -HALF, HALF, STEP do
	for _ = -HALF, HALF, STEP do
		table.insert(heights, 0)
	end
end
return {
	json = HttpService:JSONEncode({
		parts = parts,
		materials = mats,
		terrain = { step = STEP, half = HALF, oz = 60, h = heights },
		terrainOk = true,
		clock = 13,
		log = log,
	}),
}
