-- Снег на участках. Каждый участок — сетка клеток, у каждой клетки есть
-- глубина снега. Клетка отображается отдельной деталью (Part), высота
-- которой равна глубине. Снег можно забирать (лопата), выдувать и
-- насыпать в другом месте (снегоуборщик). Снегопад постоянно добавляет снег.

local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))

local SnowService = {}

local GROUND_TOP = 0.05
local MIN_VISIBLE = 0.03

local zones = {} -- массив объектов участков
local zonesById = {}
local clearedCallbacks = {}
local blizzard = false
local rng = Random.new()

local function cellVolume(zone, depth)
	return depth * zone.cs * zone.cs / 4
end

local function depthFromVolume(zone, volume)
	return volume * 4 / (zone.cs * zone.cs)
end

local function cellCenter(zone, ix, iz)
	return zone.minX + (ix - 0.5) * zone.cs, zone.minZ + (iz - 0.5) * zone.cs
end

local function index(zone, ix, iz)
	return (iz - 1) * zone.nx + ix
end

local function updateVisual(zone, i, force)
	local d = zone.depth[i]
	local shown = zone.shown[i]
	if not force and math.abs(d - shown) < Config.VisualStep and not (d < MIN_VISIBLE and shown >= MIN_VISIBLE) then
		return
	end
	zone.shown[i] = d
	local p = zone.parts[i]
	if d < MIN_VISIBLE then
		p.Transparency = 1
		return
	end
	local h = d
	p.Size = Vector3.new(zone.cs + 0.02, h, zone.cs + 0.02)
	p.CFrame = CFrame.new(zone.cellX[i], GROUND_TOP + h / 2, zone.cellZ[i])
	if p.Transparency ~= 0 then
		p.Transparency = 0
	end
end

local function setDepth(zone, i, d)
	if d < 0 then
		d = 0
	end
	local old = zone.depth[i]
	local wasDirty = old > Config.DirtyDepth
	local isDirty = d > Config.DirtyDepth
	if wasDirty ~= isDirty then
		zone.dirty = zone.dirty + (isDirty and 1 or -1)
		zone.cleanChanged = true
	end
	zone.depth[i] = d
	updateVisual(zone, i, false)
end

local function buildZone(folder, cfg)
	local cs = cfg.CellSize
	local nx = math.floor(cfg.Size.X / cs)
	local nz = math.floor(cfg.Size.Y / cs)
	local zone = {
		cfg = cfg,
		id = cfg.Id,
		folder = folder,
		cs = cs,
		nx = nx,
		nz = nz,
		n = nx * nz,
		minX = cfg.Center.X - nx * cs / 2,
		minZ = cfg.Center.Z - nz * cs / 2,
		depth = {},
		shown = {},
		parts = {},
		cellX = {},
		cellZ = {},
		dirty = 0,
		cleanChanged = true,
		contributors = {},
		awarded = true, -- первый бонус только после того, как участок испачкается
		restUntil = 0,
	}
	zone.maxX = zone.minX + nx * cs
	zone.maxZ = zone.minZ + nz * cs

	local snowFolder = Instance.new("Folder")
	snowFolder.Name = "Snow"

	local seed = rng:NextNumber(0, 1000)
	for iz = 1, nz do
		for ix = 1, nx do
			local i = index(zone, ix, iz)
			local x, z = cellCenter(zone, ix, iz)
			zone.cellX[i] = x
			zone.cellZ[i] = z

			-- Неровные сугробы: шум + у краёв участка снега больше
			local noise = math.noise(x / 14, z / 14, seed)
			local edge = math.min(ix - 1, nx - ix, iz - 1, nz - iz)
			local edgeBoost = math.max(0, 1 - edge / 3) * 0.25
			local d = Config.MaxDepth * math.clamp(0.62 + noise * 0.35 + edgeBoost, 0.25, 1)

			local p = Instance.new("Part")
			p.Name = "Snow"
			p.Anchored = true
			p.CanCollide = false
			p.CanTouch = false
			p.CanQuery = false
			p.CastShadow = false
			p.Material = Enum.Material.Snow
			local tint = rng:NextInteger(242, 255)
			p.Color = Color3.fromRGB(tint - 4, tint - 2, 255)
			p.TopSurface = Enum.SurfaceType.Smooth
			p.BottomSurface = Enum.SurfaceType.Smooth
			p.Size = Vector3.new(cs, 0.05, cs)
			p.CFrame = CFrame.new(x, GROUND_TOP, z)
			p.Parent = snowFolder

			zone.parts[i] = p
			zone.depth[i] = d
			zone.shown[i] = -1
			if d > Config.DirtyDepth then
				zone.dirty = zone.dirty + 1
			end
			updateVisual(zone, i, true)
		end
	end
	snowFolder.Parent = folder
	return zone
end

---------------------------------------------------------------------------
-- Публичный API
---------------------------------------------------------------------------
function SnowService.Init(zonesFolder)
	for _, cfg in ipairs(Config.Zones) do
		local folder = zonesFolder:WaitForChild(cfg.Id)
		local zone = buildZone(folder, cfg)
		table.insert(zones, zone)
		zonesById[cfg.Id] = zone
	end
end

function SnowService.GetZone(id)
	return zonesById[id]
end

function SnowService.ZoneAt(pos, margin)
	margin = margin or 0
	for _, zone in ipairs(zones) do
		if pos.X >= zone.minX - margin and pos.X <= zone.maxX + margin
			and pos.Z >= zone.minZ - margin and pos.Z <= zone.maxZ + margin then
			return zone
		end
	end
	return nil
end

function SnowService.DepthAt(pos)
	local zone = SnowService.ZoneAt(pos)
	if not zone then
		return 0
	end
	local ix = math.clamp(math.floor((pos.X - zone.minX) / zone.cs) + 1, 1, zone.nx)
	local iz = math.clamp(math.floor((pos.Z - zone.minZ) / zone.cs) + 1, 1, zone.nz)
	return zone.depth[index(zone, ix, iz)]
end

function SnowService.Clean(zone)
	return 1 - zone.dirty / zone.n
end

-- Перебирает клетки, центры которых лежат в прямоугольнике XZ.
local function cellsInBox(zone, x0, z0, x1, z1, fn)
	local ix0 = math.max(1, math.floor((x0 - zone.minX) / zone.cs) + 1)
	local ix1 = math.min(zone.nx, math.floor((x1 - zone.minX) / zone.cs) + 1)
	local iz0 = math.max(1, math.floor((z0 - zone.minZ) / zone.cs) + 1)
	local iz1 = math.min(zone.nz, math.floor((z1 - zone.minZ) / zone.cs) + 1)
	for iz = iz0, iz1 do
		for ix = ix0, ix1 do
			fn(index(zone, ix, iz))
		end
	end
end

-- Лопата: снимает до amount глубины с клеток в круге, но не больше maxVolume.
-- Возвращает снятый объём.
function SnowService.Scoop(zone, center, radius, amount, maxVolume, player)
	local candidates = {}
	local r = radius + zone.cs * 0.5
	cellsInBox(zone, center.X - r, center.Z - r, center.X + r, center.Z + r, function(i)
		local dx = zone.cellX[i] - center.X
		local dz = zone.cellZ[i] - center.Z
		local dist = math.sqrt(dx * dx + dz * dz)
		if dist <= r and zone.depth[i] > 0.001 then
			table.insert(candidates, { i = i, dist = dist })
		end
	end)
	table.sort(candidates, function(a, b)
		return a.dist < b.dist
	end)

	local total = 0
	for _, c in ipairs(candidates) do
		local room = maxVolume - total
		if room <= 0.0001 then
			break
		end
		local take = math.min(zone.depth[c.i], amount, depthFromVolume(zone, room))
		setDepth(zone, c.i, zone.depth[c.i] - take)
		total = total + cellVolume(zone, take)
	end
	if total > 0 and player then
		zone.contributors[player] = true
		zone.lastWork = os.clock()
	end
	return total
end

-- Снегоуборщик: снимает снег в прямоугольнике перед игроком.
function SnowService.Blow(zone, origin, look, length, halfWidth, amount, player)
	local right = Vector3.new(-look.Z, 0, look.X)
	local corners = {
		origin + right * halfWidth,
		origin - right * halfWidth,
		origin + look * length + right * halfWidth,
		origin + look * length - right * halfWidth,
	}
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, c in ipairs(corners) do
		x0 = math.min(x0, c.X)
		x1 = math.max(x1, c.X)
		z0 = math.min(z0, c.Z)
		z1 = math.max(z1, c.Z)
	end

	local total = 0
	cellsInBox(zone, x0, z0, x1, z1, function(i)
		local rx = zone.cellX[i] - origin.X
		local rz = zone.cellZ[i] - origin.Z
		local f = rx * look.X + rz * look.Z
		local s = rx * right.X + rz * right.Z
		if f >= 0 and f <= length and math.abs(s) <= halfWidth and zone.depth[i] > 0.001 then
			local take = math.min(zone.depth[i], amount)
			setDepth(zone, i, zone.depth[i] - take)
			total = total + cellVolume(zone, take)
		end
	end)
	if total > 0 and player then
		zone.contributors[player] = true
		zone.lastWork = os.clock()
	end
	return total
end

-- Насыпает объём снега вокруг точки (снег, выдутый на участок).
function SnowService.Deposit(zone, pos, volume)
	local r = zone.cs * 1.3
	local cells = {}
	cellsInBox(zone, pos.X - r, pos.Z - r, pos.X + r, pos.Z + r, function(i)
		local dx = zone.cellX[i] - pos.X
		local dz = zone.cellZ[i] - pos.Z
		if dx * dx + dz * dz <= r * r then
			table.insert(cells, i)
		end
	end)
	if #cells == 0 then
		return
	end
	local add = depthFromVolume(zone, volume) / #cells
	for _, i in ipairs(cells) do
		setDepth(zone, i, math.min(Config.MaxPileDepth, zone.depth[i] + add))
	end
end

function SnowService.SetBlizzard(on)
	blizzard = on
	workspace:SetAttribute("Blizzard", on)
end

function SnowService.IsBlizzard()
	return blizzard
end

-- cb(zone, contributorsSet)
function SnowService.OnZoneCleared(cb)
	table.insert(clearedCallbacks, cb)
end

---------------------------------------------------------------------------
-- Циклы: снегопад и проверка чистоты
---------------------------------------------------------------------------
local function snowfallTick(dt)
	local now = os.clock()
	local mult = blizzard and Config.Blizzard.SnowfallMult or 1
	for _, zone in ipairs(zones) do
		if now >= zone.restUntil then
			local total = zone.cfg.Snowfall * zone.n * dt * mult
			local k = math.max(1, math.floor(zone.n * 0.08))
			local per = total / k
			-- Пока на участке работают, новый снег ложится на снежные клетки,
			-- а не на уже расчищенные: иначе большой участок не дочистить —
			-- пока чистишь один угол, снегопад пачкает остальные. Снега
			-- столько же, только он не портит сделанную работу.
			local working = now - (zone.lastWork or -math.huge) < Config.WorkProtectTime
			for _ = 1, k do
				local i = rng:NextInteger(1, zone.n)
				if working then
					for _ = 1, 6 do
						if zone.depth[i] > Config.DirtyDepth then
							break
						end
						i = rng:NextInteger(1, zone.n)
					end
				end
				local d = zone.depth[i]
				local cap = Config.MaxDepth
				if working and d <= Config.DirtyDepth then
					cap = math.min(cap, Config.DirtyDepth) -- чистая клетка остаётся чистой
				end
				if d < cap then
					setDepth(zone, i, math.min(cap, d + per))
				end
			end
		end
	end
end

local function cleanTick()
	local now = os.clock()
	for _, zone in ipairs(zones) do
		if zone.cleanChanged then
			zone.cleanChanged = false
			local clean = SnowService.Clean(zone)
			zone.folder:SetAttribute("Clean", math.floor(clean * 1000) / 1000)

			if zone.awarded and clean < Config.ZoneRearmRatio then
				zone.awarded = false
			end

			if not zone.awarded and clean >= Config.ZoneCompleteRatio then
				zone.awarded = true
				zone.restUntil = now + Config.ZoneRestTime
				zone.folder:SetAttribute("RestUntil", workspace:GetServerTimeNow() + Config.ZoneRestTime)
				local contributors = zone.contributors
				zone.contributors = {}
				for _, cb in ipairs(clearedCallbacks) do
					task.spawn(cb, zone, contributors)
				end
			end
		end
	end
end

SnowService._snowfallTick = snowfallTick

function SnowService.Start()
	task.spawn(function()
		while true do
			local dt = task.wait(1)
			snowfallTick(math.min(dt, 2))
		end
	end)
	task.spawn(function()
		while true do
			task.wait(0.5)
			cleanTick()
		end
	end)
end

return SnowService
