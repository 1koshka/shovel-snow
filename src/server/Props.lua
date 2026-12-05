-- Низкополигональный декор (ёлки, камни, сугробы, кусты) из своей 3D-модели.
-- Модель собирает tools/meshes/make.py, загружает tools/meshes/upload.py.
--
--   Props.Load()                         — один раз при старте; false, если не загрузилось
--   Props.Place(name, parent, cf, scale) — копия модели (PineA, RockB, DriftC…) или nil
--
-- Если модель не загрузилась (сбой Roblox), WorldBuilder ставит простые детали вместо неё.

local InsertService = game:GetService("InsertService")

local ASSET_ID = 119907135893697

local Props = {}

-- Как выглядит каждая деталь: цвет, материал, твёрдая ли
local LOOK = {
	Needles = { Color = Color3.fromRGB(46, 104, 72), Material = Enum.Material.SmoothPlastic, Solid = false },
	Snow = { Color = Color3.fromRGB(244, 248, 255), Material = Enum.Material.Snow, Solid = false },
	Trunk = { Color = Color3.fromRGB(104, 72, 50), Material = Enum.Material.Wood, Solid = true },
	Stone = { Color = Color3.fromRGB(122, 128, 138), Material = Enum.Material.Slate, Solid = true },
	Leaves = { Color = Color3.fromRGB(62, 108, 66), Material = Enum.Material.SmoothPlastic, Solid = false },
}
-- У сугробов снег твёрдый: по ним можно ходить
local SOLID_SNOW = { DriftA = true, DriftB = true, DriftC = true }

local templates = nil -- [model] = { { piece, part, offset } }

function Props.Load()
	if templates ~= nil then
		return templates ~= false
	end
	if ASSET_ID == 0 then
		templates = false
		return false
	end
	local ok, model = pcall(InsertService.LoadAsset, InsertService, ASSET_ID)
	if not ok or not model then
		warn("Декор не загрузился, ставлю простые детали: " .. tostring(model))
		templates = false
		return false
	end
	templates = {}
	for _, d in ipairs(model:GetDescendants()) do
		if d:IsA("MeshPart") then
			local name, piece = d.Name:match("^(%w+)_(%w+)$")
			if name then
				templates[name] = templates[name] or {}
				table.insert(templates[name], { piece = piece, part = d, offset = d.Position })
			end
		end
	end
	for _, list in pairs(templates) do
		for _, t in ipairs(list) do
			t.part.Parent = nil
		end
	end
	model:Destroy()
	return true
end

function Props.Has(name)
	return templates and templates[name] ~= nil or false
end

-- cf — точка на земле и поворот; scale — число или Vector3; tint — {Needles = Color3, ...}
function Props.Place(name, parent, cf, scale, tint)
	local list = templates and templates[name]
	if not list then
		return nil
	end
	local s = typeof(scale) == "Vector3" and scale or Vector3.one * (scale or 1)
	local m = Instance.new("Model")
	m.Name = name
	for _, t in ipairs(list) do
		local p = t.part:Clone()
		local look = LOOK[t.piece] or LOOK.Snow
		p.Anchored = true
		p.Size = t.part.Size * s
		p.CFrame = cf * CFrame.new(t.offset * s)
		p.Color = (tint and tint[t.piece]) or look.Color
		p.Material = look.Material
		p.CanCollide = look.Solid or (t.piece == "Snow" and SOLID_SNOW[name] == true)
		p.CanTouch = false
		p.CanQuery = p.CanCollide
		p.CastShadow = true
		p.Name = t.piece
		p:SetAttribute("Mesh", name .. "_" .. t.piece)
		p.Parent = m
	end
	m.Parent = parent
	return m
end

return Props
