-- Анимация открытия яйца поверх экрана:
-- яйцо качается три раза всё сильнее, вспышка, появляется питомец
-- на фоне лучей цвета редкости, имя и бонус. Нажатие ускоряет / закрывает.
--
--   Hatch.Play(root, eggId, petId, isNew, onDone)
--
-- Анимация идёт на Heartbeat и task.wait, поэтому её можно прогнать
-- в облачном тесте (tests/ui_layout.luau).

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local Pets = require(script.Parent:WaitForChild("Pets"))
local Sounds = require(script.Parent:WaitForChild("Sounds"))

local Hatch = {}

Hatch.SHAKES = 3
Hatch.SHOW_TIME = 3.5 -- сколько показывать питомца, если не нажали

local playing = nil
local closeCurrent = nil

local function new(class, props, children)
	local o = Instance.new(class)
	for k, v in pairs(props) do
		if k ~= "Parent" then
			o[k] = v
		end
	end
	for _, c in ipairs(children or {}) do
		c.Parent = o
	end
	o.Parent = props.Parent
	return o
end

local function label(props)
	props.BackgroundTransparency = 1
	props.Font = props.Font or Enum.Font.FredokaOne
	props.TextColor3 = props.TextColor3 or Color3.new(1, 1, 1)
	props.TextScaled = true
	local l = new("TextLabel", props)
	new("UIStroke", { Thickness = 2, Color = Color3.fromRGB(20, 25, 45), Parent = l })
	return l
end

local function tween(o, t, goal, style)
	local tw = TweenService:Create(o, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out), goal)
	tw:Play()
	return tw
end

local function eggModel(egg)
	local m = Instance.new("Model")
	local c = egg.Color
	local shell = new("Part", {
		Name = "Shell",
		Anchored = true,
		Size = Vector3.new(2.4, 3.2, 2.4),
		CFrame = CFrame.new(0, 1.6, 0),
		Color = Color3.fromRGB(c[1], c[2], c[3]),
		Material = Enum.Material[egg.Material] or Enum.Material.SmoothPlastic,
		Parent = m,
	})
	new("SpecialMesh", { MeshType = Enum.MeshType.Sphere, Parent = shell })
	for _, s in ipairs({ { -0.55, 2.3, -1.0, 0.5 }, { 0.6, 1.4, -1.08, 0.6 }, { -0.2, 0.8, -1.12, 0.4 } }) do
		local spot = new("Part", {
			Shape = Enum.PartType.Ball,
			Anchored = true,
			Size = Vector3.new(s[4], s[4], s[4] * 0.4),
			CFrame = CFrame.new(s[1], s[2], s[3]),
			Color = Color3.new(1, 1, 1),
			Material = Enum.Material.SmoothPlastic,
			Parent = m,
		})
		spot.Transparency = 0.25
	end
	m.PrimaryPart = shell
	return m
end

-- Подогнать модель питомца под размер кадра
local function fitPet(model)
	local _, size = model:GetBoundingBox()
	local k = 3.2 / math.max(size.Y, size.Z * 0.8, 0.1)
	pcall(function()
		model:ScaleTo(k)
	end)
	return model
end

-- Закрыть анимацию сразу (как нажатие после появления питомца)
function Hatch.Close()
	if closeCurrent then
		closeCurrent()
	end
end

function Hatch.IsPlaying()
	return playing ~= nil
end

function Hatch.Play(root, eggId, petId, isNew, onDone)
	local egg = Config.GetEgg(eggId)
	local pet = Config.GetPet(petId)
	if not egg or not pet or not root then
		if onDone then
			onDone()
		end
		return
	end
	if playing then
		playing:Destroy()
	end
	local rarity = Config.Rarities[pet.Rarity]
	local W, H = root.AbsoluteSize.X, root.AbsoluteSize.Y
	local S = math.floor(math.min(W * 0.6, H * 0.58))

	local overlay = new("TextButton", {
		Name = "Hatch",
		Text = "",
		AutoButtonColor = false,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.fromRGB(10, 15, 30),
		BackgroundTransparency = 1,
		ZIndex = 50,
		Parent = root,
	})
	playing = overlay
	tween(overlay, 0.3, { BackgroundTransparency = 0.35 })

	local center = UDim2.new(0.5, 0, 0.42, 0)
	-- Лучи цвета редкости (видны после вспышки)
	local rays = new("Frame", {
		Name = "Rays",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(S * 1.25, S * 1.25),
		BackgroundTransparency = 1,
		Visible = false,
		ZIndex = 51,
		Parent = overlay,
	})
	for i = 0, 7 do
		new("Frame", {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(0.09, 0, 1, 0),
			Rotation = i * 22.5,
			BackgroundColor3 = rarity.Color,
			BackgroundTransparency = 0.45,
			BorderSizePixel = 0,
			ZIndex = 51,
			Parent = rays,
		}, {
			new("UIGradient", {
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5, 0.2),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Rotation = 90,
			}),
		})
	end

	local view = new("ViewportFrame", {
		Name = "View",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = center,
		Size = UDim2.fromOffset(S, S),
		BackgroundTransparency = 1,
		Ambient = Color3.fromRGB(170, 175, 190),
		LightColor = Color3.fromRGB(255, 250, 240),
		LightDirection = Vector3.new(-0.5, -1, 0.6),
		ZIndex = 52,
		Parent = overlay,
	})
	local cam = new("Camera", { FieldOfView = 40, Parent = view })
	cam.CFrame = CFrame.lookAt(Vector3.new(0, 2.2, -7.5), Vector3.new(0, 1.55, 0))
	view.CurrentCamera = cam

	local eggM = eggModel(egg)
	eggM.Parent = view
	local base = CFrame.new(0, 1.6, 0)

	local flash = new("Frame", {
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(1, 1, 1),
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ZIndex = 58,
		Parent = overlay,
	})

	local hint = label({
		Name = "Hint",
		Text = egg.Name,
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0.42, S / 2 + 6),
		Size = UDim2.new(0.8, 0, 0, math.clamp(H * 0.07, 18, 34)),
		ZIndex = 55,
		Parent = overlay,
	})

	local skip = false
	local done = false
	local function finish()
		if done then
			return
		end
		done = true
		if playing == overlay then
			playing = nil
			closeCurrent = nil
		end
		tween(overlay, 0.2, { BackgroundTransparency = 1 })
		for _, d in ipairs(overlay:GetDescendants()) do
			if d:IsA("GuiObject") then
				d.Visible = false
			end
		end
		task.delay(0.25, function()
			overlay:Destroy()
		end)
		if onDone then
			onDone()
		end
	end

	closeCurrent = finish
	local revealed = false
	overlay.Activated:Connect(function()
		if revealed then
			finish()
		else
			skip = true
		end
	end)

	task.spawn(function()
		-- Яйцо качается: три раза, всё сильнее
		local amps = { 10, 18, 28 }
		for i = 1, Hatch.SHAKES do
			if skip or done then
				break
			end
			Sounds.Play("Click", 0.8 + i * 0.2)
			local t0 = os.clock()
			local dur = 0.42
			while os.clock() - t0 < dur and not skip and not done do
				local t = (os.clock() - t0) / dur
				local a = math.rad(amps[i]) * math.sin(t * math.pi * 4) * (1 - t * 0.5)
				local sc = 1 + 0.04 * i
				eggM:PivotTo(base * CFrame.Angles(0, 0, a) * CFrame.new(0, math.abs(math.sin(t * math.pi * 2)) * 0.15, 0))
				pcall(function()
					eggM:ScaleTo(sc)
				end)
				RunService.Heartbeat:Wait()
			end
			eggM:PivotTo(base)
			if not skip then
				task.wait(0.22)
			end
		end
		if done then
			return
		end

		-- Вспышка и питомец
		flash.BackgroundTransparency = 0
		tween(flash, 0.6, { BackgroundTransparency = 1 })
		Sounds.Play("Unlock")
		eggM:Destroy()
		local petM = fitPet(Pets._BuildModel(petId) or Instance.new("Model"))
		petM.Parent = view
		rays.Visible = true
		revealed = true

		hint.Visible = false
		local textTop = 0.42
		local y0 = S / 2 + 4
		local lineH = math.clamp(H * 0.075, 18, 40)
		if isNew then
			label({
				Name = "New",
				Text = "НОВЫЙ!",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, textTop, -S / 2 + lineH * 0.2),
				Size = UDim2.new(0.5, 0, 0, lineH),
				TextColor3 = Color3.fromRGB(255, 220, 80),
				ZIndex = 56,
				Parent = overlay,
			})
		end
		label({
			Name = "Rarity",
			Text = rarity.Icon .. " " .. rarity.Name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, textTop, y0),
			Size = UDim2.new(0.8, 0, 0, lineH * 0.7),
			TextColor3 = rarity.Color,
			ZIndex = 56,
			Parent = overlay,
		})
		label({
			Name = "PetName",
			Text = pet.Name,
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, textTop, y0 + lineH * 0.7),
			Size = UDim2.new(0.9, 0, 0, lineH),
			ZIndex = 56,
			Parent = overlay,
		})
		label({
			Name = "Bonus",
			Text = string.format("+%d%% монет", math.floor(pet.Bonus * 100 + 0.5)),
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, textTop, y0 + lineH * 1.7),
			Size = UDim2.new(0.6, 0, 0, lineH * 0.65),
			TextColor3 = Color3.fromRGB(255, 220, 80),
			ZIndex = 56,
			Parent = overlay,
		})

		-- Конфетти
		for i = 1, 24 do
			local a = i / 24 * math.pi * 2
			local c = new("Frame", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = center,
				Size = UDim2.fromOffset(8, 14),
				Rotation = math.random(0, 360),
				BackgroundColor3 = (i % 3 == 0) and rarity.Color or Color3.fromHSV(math.random(), 0.6, 1),
				BorderSizePixel = 0,
				ZIndex = 57,
				Parent = overlay,
			})
			local r = S * (0.45 + math.random() * 0.4)
			tween(c, 0.9, {
				Position = center + UDim2.fromOffset(math.cos(a) * r, math.sin(a) * r),
				Rotation = c.Rotation + 180,
				BackgroundTransparency = 1,
			})
			task.delay(1, function()
				c:Destroy()
			end)
		end

		-- Питомец покачивается и появляется с «пружинкой»
		local t0 = os.clock()
		local petBase = CFrame.new(0, 0, 0)
		while not done and os.clock() - t0 < Hatch.SHOW_TIME do
			local t = os.clock() - t0
			local pop = t < 0.35 and (0.6 + 0.4 * math.sin(t / 0.35 * math.pi / 2) + 0.15 * math.sin(t / 0.35 * math.pi)) or 1
			petM:PivotTo(petBase * CFrame.new(0, (1 - pop) * -1 + math.abs(math.sin(t * 3)) * 0.12, 0)
				* CFrame.Angles(0, math.sin(t * 1.4) * 0.5, 0))
			rays.Rotation = t * 25
			RunService.Heartbeat:Wait()
		end
		finish()
	end)
	return overlay
end

return Hatch
