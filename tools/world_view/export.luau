-- Строит мир как настоящий сервер и отдаёт все детали (и рельеф) в JSON
-- для просмотра в three.js: python3 tools/world_view/export.py
local HttpService = game:GetService("HttpService")
local ServerScriptService = game:GetService("ServerScriptService")

require(ServerScriptService:WaitForChild("Server"):WaitForChild("Main")).Start()
-- живность (клиентский модуль) — чтобы видеть её на снимках
local client = game:GetService("StarterPlayer").StarterPlayerScripts:FindFirstChild("Client")
local okA, Ambient = pcall(require, client and client:FindFirstChild("Ambient"))
if okA and Ambient and Ambient.Start then
	Ambient.Start()
	local now = os.clock()
	for _ = 1, 40 do
		now += 1 / 30
		Ambient._step(1 / 30, now)
	end
end
task.wait(1)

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
	if d:IsA("BasePart") and d.Transparency < 0.98 and not d:IsA("Terrain") then
		local shape = 0
		if d:IsA("WedgePart") then
			shape = 3
		elseif d:IsA("CornerWedgePart") then
			shape = 4
		elseif d:IsA("Part") then
			shape = SHAPES[d.Shape.Name] or 0
		end
		local meshName = d:IsA("MeshPart") and d:GetAttribute("Mesh") or nil
		local body = d:IsA("MeshPart") and not meshName and d.Parent and d.Parent:FindFirstChildOfClass("Humanoid")
		if d:IsA("MeshPart") and not meshName and not body then
			continue
		end
		if meshName then
			shape = 5
		end
		local mesh = d:FindFirstChildOfClass("SpecialMesh")
		if mesh and mesh.MeshType == Enum.MeshType.Sphere then
			shape = 1
		end
		local cf = d.CFrame
		local x, y, z, r00, r01, r02, r10, r11, r12, r20, r21, r22 = cf:GetComponents()
		local s = body and d.Size * 0.9 or d.Size
		local light = 0
		if d.Material == Enum.Material.Neon then
			light = 1
		end
		table.insert(parts, {
			shape, r(s.X), r(s.Y), r(s.Z),
			r(x), r(y), r(z), r(r00), r(r01), r(r02), r(r10), r(r11), r(r12), r(r20), r(r21), r(r22),
			d.Color:ToHex(), mat(d.Material), r(d.Transparency), meshName,
		})
	end
end

-- Рельеф: высота земли по сетке (лучами только по Terrain)
local STEP, HALF = 6, 600
local OX, OZ = 0, 60 -- @center (export.py --center x,z)
local heights = {}
local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Include
params.FilterDescendantsInstances = { workspace.Terrain }
for gz = -HALF, HALF, STEP do
	for gx = -HALF, HALF, STEP do
		local hit = workspace:Raycast(Vector3.new(gx + OX, 400, gz + OZ), Vector3.new(0, -500, 0), params)
		table.insert(heights, hit and r(hit.Position.Y) or -20)
	end
end
local terrain = { step = STEP, half = HALF, ox = OX, oz = OZ, h = heights }
local okT = true

local L = game:GetService("Lighting")
return {
	json = HttpService:JSONEncode({
		parts = parts,
		materials = mats,
		terrain = terrain,
		terrainOk = okT,
		clock = L.ClockTime,
	}),
}
