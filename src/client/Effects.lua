-- Визуальные эффекты: снежные брызги, летящий снег, снегопад, метель.

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")

local Effects = {}

local player = Players.LocalPlayer
local fxFolder = Instance.new("Folder")
fxFolder.Name = "ClientFx"
fxFolder.Parent = workspace

local SNOW_COLOR = Color3.fromRGB(245, 248, 255)
local MAX_FLYING = 120
local flying = 0

local function snowBall(size, pos)
	local p = Instance.new("Part")
	p.Shape = Enum.PartType.Ball
	p.Size = Vector3.new(size, size, size)
	p.Material = Enum.Material.Snow
	p.Color = SNOW_COLOR
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.CFrame = CFrame.new(pos)
	p.Parent = fxFolder
	return p
end

local function nearCamera(pos, dist)
	local cam = workspace.CurrentCamera
	return cam and (cam.CFrame.Position - pos).Magnitude < (dist or 150)
end

-- Брызги снега там, где копнули
function Effects.Scoop(pos, volume)
	if not nearCamera(pos) then
		return
	end
	local count = math.clamp(math.floor(volume * 2) + 3, 3, 10)
	for _ = 1, count do
		if flying >= MAX_FLYING then
			return
		end
		flying = flying + 1
		local start = Vector3.new(pos.X, 0.6, pos.Z) + Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1)
		local ball = snowBall(math.random() * 0.4 + 0.25, start)
		local target = start + Vector3.new(math.random() * 3 - 1.5, math.random() * 2 + 1.5, math.random() * 3 - 1.5)
		local info = TweenInfo.new(0.35 + math.random() * 0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ball, info, { Position = target, Transparency = 1, Size = ball.Size * 0.3 }):Play()
		task.delay(0.6, function()
			ball:Destroy()
			flying = flying - 1
		end)
	end
end

-- Снег, летящий по дуге из снегоуборщика
function Effects.Throw(from, to, volume)
	if not (nearCamera(from) or nearCamera(to)) then
		return
	end
	local count = math.clamp(math.floor(volume * 1.5) + 1, 1, 4)
	local dist = (to - from).Magnitude
	local duration = math.clamp(dist / 35, 0.4, 1.3)
	local height = math.clamp(dist * 0.35, 4, 16)
	for _ = 1, count do
		if flying >= MAX_FLYING then
			return
		end
		flying = flying + 1
		local jitter = Vector3.new(math.random() * 2 - 1, 0, math.random() * 2 - 1)
		local endPos = Vector3.new(to.X, 0.5, to.Z) + jitter
		local ball = snowBall(math.random() * 0.5 + 0.35, from)
		local t0 = os.clock() + math.random() * 0.08
		local conn
		conn = RunService.RenderStepped:Connect(function()
			local t = math.clamp((os.clock() - t0) / duration, 0, 1)
			local p = from:Lerp(endPos, t) + Vector3.new(0, math.sin(t * math.pi) * height, 0)
			ball.CFrame = CFrame.new(p)
			if t >= 1 then
				conn:Disconnect()
				ball:Destroy()
				flying = flying - 1
				Effects.Puff(endPos)
			end
		end)
	end
end

function Effects.Puff(pos)
	for _ = 1, 3 do
		local ball = snowBall(0.6, pos)
		local target = pos + Vector3.new(math.random() * 2 - 1, math.random() * 1 + 0.5, math.random() * 2 - 1)
		TweenService:Create(ball, TweenInfo.new(0.4), { Position = target, Transparency = 1, Size = Vector3.new(1.6, 1.6, 1.6) }):Play()
		task.delay(0.45, function()
			ball:Destroy()
		end)
	end
end

-- Снег «высасывается» из рюкзака в точку сдачи: поток комочков с ускорением.
-- fromFn() — откуда вылетают (рюкзак может двигаться), amount — сколько сдано.
function Effects.Suck(fromFn, to, amount, onDone)
	local start = fromFn()
	if not start or not (nearCamera(start) or nearCamera(to)) then
		if onDone then
			onDone()
		end
		return
	end
	local count = math.clamp(math.floor((amount or 10) / 6) + 5, 5, 22)
	local spread = 0.9 -- секунд на весь поток
	local arrived = 0
	for i = 1, count do
		task.delay((i - 1) / count * spread, function()
			local from = fromFn() or start
			if flying >= MAX_FLYING then
				arrived += 1
				return
			end
			flying += 1
			local ball = snowBall(math.random() * 0.35 + 0.35, from)
			local side = Vector3.new(math.random() * 2 - 1, math.random() * 1.5, math.random() * 2 - 1)
			local dur = 0.45 + math.random() * 0.15
			local t0 = os.clock()
			local conn
			conn = RunService.RenderStepped:Connect(function()
				local t = math.clamp((os.clock() - t0) / dur, 0, 1)
				local e = t * t -- ускоряется, как будто засасывает
				local p = from:Lerp(to, e) + side * math.sin(t * math.pi) * 1.2
				ball.CFrame = CFrame.new(p)
				ball.Size = Vector3.new(1, 1, 1) * math.max(0.15, (1 - e * 0.7) * 0.6)
				if t >= 1 then
					conn:Disconnect()
					ball:Destroy()
					flying -= 1
					arrived += 1
					if arrived == count and onDone then
						onDone()
					end
				end
			end)
		end)
	end
end

-- Снеговик-приёмщик «глотает»: голова и шляпа подпрыгивают
function Effects.Gulp(pos)
	local CollectionService = game:GetService("CollectionService")
	for _, m in ipairs(CollectionService:GetTagged("SnowmanSeller")) do
		if m:IsA("Model") and m.PrimaryPart and (m.PrimaryPart.Position - pos).Magnitude < 25
			and not m:GetAttribute("Gulping") then
			m:SetAttribute("Gulping", true)
			local base = m.PrimaryPart.Position.Y
			for _, part in ipairs(m:GetDescendants()) do
				if part:IsA("BasePart") and part.Position.Y - base > 7.5 then
					local cf = part.CFrame
					local tw = TweenService:Create(part, TweenInfo.new(0.14, Enum.EasingStyle.Quad,
						Enum.EasingDirection.Out, 0, true), { CFrame = cf + Vector3.new(0, 0.6, 0) })
					tw:Play()
				end
			end
			Effects.Puff(pos)
			task.delay(0.35, function()
				m:SetAttribute("Gulping", nil)
			end)
		end
	end
end

-- Салют из снежинок над очищенным участком
function Effects.Cleared(center, size)
	local colors = {
		Color3.fromRGB(255, 210, 80),
		Color3.fromRGB(120, 200, 255),
		Color3.fromRGB(255, 120, 160),
		Color3.fromRGB(140, 240, 150),
	}
	for _ = 1, 40 do
		local p = Vector3.new(
			center.X + (math.random() - 0.5) * size.X,
			center.Y + 1,
			center.Z + (math.random() - 0.5) * size.Y
		)
		local ball = snowBall(0.7, p)
		ball.Material = Enum.Material.Neon
		ball.Color = colors[math.random(1, #colors)]
		local info = TweenInfo.new(1.2 + math.random() * 0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(ball, info, {
			Position = p + Vector3.new(0, 10 + math.random() * 10, 0),
			Transparency = 1,
		}):Play()
		task.delay(2, function()
			ball:Destroy()
		end)
	end
end

---------------------------------------------------------------------------
-- Снегоуборщик в руках: локальный «выхлоп» снега
---------------------------------------------------------------------------
function Effects.AttachBlowerEmitter(tool)
	local muzzle = tool:FindFirstChild("Muzzle")
	local att = muzzle and muzzle:FindFirstChild("MuzzleAttachment")
	if not att or att:FindFirstChild("SnowJet") then
		return att and att:FindFirstChild("SnowJet")
	end
	local pe = Instance.new("ParticleEmitter")
	pe.Name = "SnowJet"
	pe.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	pe.Color = ColorSequence.new(SNOW_COLOR)
	pe.LightEmission = 0.2
	pe.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.4), NumberSequenceKeypoint.new(1, 1.2) })
	pe.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.1), NumberSequenceKeypoint.new(1, 1) })
	pe.Lifetime = NumberRange.new(0.4, 0.7)
	pe.Rate = 60
	pe.Speed = NumberRange.new(18, 26)
	pe.SpreadAngle = Vector2.new(12, 12)
	pe.Acceleration = Vector3.new(0, -20, 0)
	pe.EmissionDirection = Enum.NormalId.Front
	pe.Enabled = false
	pe.Parent = att
	return pe
end

---------------------------------------------------------------------------
-- Снегопад вокруг камеры
---------------------------------------------------------------------------
local snowEmitter
local snowPart
local baseAtmo = nil

function Effects.StartSnowfall()
	snowPart = Instance.new("Part")
	snowPart.Name = "SnowfallEmitter"
	snowPart.Anchored = true
	snowPart.CanCollide = false
	snowPart.CanQuery = false
	snowPart.CanTouch = false
	snowPart.Transparency = 1
	snowPart.Size = Vector3.new(90, 1, 90)
	snowPart.Parent = fxFolder

	snowEmitter = Instance.new("ParticleEmitter")
	snowEmitter.Texture = "rbxasset://textures/particles/sparkles_main.dds"
	snowEmitter.Color = ColorSequence.new(Color3.new(1, 1, 1))
	snowEmitter.LightEmission = 0.3
	snowEmitter.Size = NumberSequence.new(0.18)
	snowEmitter.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(1, 0.6) })
	snowEmitter.Lifetime = NumberRange.new(7, 9)
	snowEmitter.Rate = 120
	snowEmitter.Speed = NumberRange.new(3, 5)
	snowEmitter.SpreadAngle = Vector2.new(25, 25)
	snowEmitter.RotSpeed = NumberRange.new(-60, 60)
	snowEmitter.EmissionDirection = Enum.NormalId.Bottom
	snowEmitter.Acceleration = Vector3.new(0.6, -0.5, 0.3)
	snowEmitter.Parent = snowPart

	RunService.RenderStepped:Connect(function()
		local cam = workspace.CurrentCamera
		if cam then
			local p = cam.CFrame.Position
			snowPart.CFrame = CFrame.new(p.X, p.Y + 28, p.Z)
		end
	end)
end

function Effects.SetBlizzard(on)
	local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
	if atmo and not baseAtmo then
		baseAtmo = { Density = atmo.Density, Haze = atmo.Haze }
	end
	local info = TweenInfo.new(4)
	if on then
		if snowEmitter then
			snowEmitter.Rate = 900
			snowEmitter.Size = NumberSequence.new(0.28)
			snowEmitter.Speed = NumberRange.new(8, 12)
			snowEmitter.Acceleration = Vector3.new(14, -2, 6)
			snowEmitter.Lifetime = NumberRange.new(3, 4)
		end
		if atmo then
			TweenService:Create(atmo, info, { Density = 0.55, Haze = 3.5 }):Play()
		end
	else
		if snowEmitter then
			snowEmitter.Rate = 120
			snowEmitter.Size = NumberSequence.new(0.18)
			snowEmitter.Speed = NumberRange.new(3, 5)
			snowEmitter.Acceleration = Vector3.new(0.6, -0.5, 0.3)
			snowEmitter.Lifetime = NumberRange.new(7, 9)
		end
		if atmo and baseAtmo then
			TweenService:Create(atmo, info, baseAtmo):Play()
		end
	end
end

return Effects
