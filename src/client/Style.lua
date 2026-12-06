-- Единый стиль интерфейса: цвета, «объёмные» кнопки с нижней кромкой,
-- тёмный контур как у иконок, пружинящее нажатие, иконки-картинки.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local Style = {}

Style.Icons = Icons
Style.OUTLINE = Color3.fromRGB(27, 36, 64) -- тот же, что контур у иконок
Style.FONT = Enum.Font.FredokaOne
Style.FONT_BODY = Enum.Font.GothamBold

Style.C = {
	panel = Color3.fromRGB(34, 52, 86),
	panelTop = Color3.fromRGB(52, 78, 122),
	card = Color3.fromRGB(48, 70, 110),
	cardDone = Color3.fromRGB(48, 102, 78),
	text = Color3.fromRGB(246, 250, 255),
	muted = Color3.fromRGB(176, 196, 222),
	gold = Color3.fromRGB(255, 208, 74),
	ice = Color3.fromRGB(130, 205, 255),
	good = Color3.fromRGB(120, 222, 120),
	warn = Color3.fromRGB(255, 160, 80),
	red = Color3.fromRGB(232, 74, 70),
	green = Color3.fromRGB(70, 186, 92),
	blue = Color3.fromRGB(64, 146, 232),
	purple = Color3.fromRGB(150, 96, 220),
	orange = Color3.fromRGB(244, 140, 50),
	disabled = Color3.fromRGB(98, 110, 134),
}

function Style.make(className, props, children)
	local inst = Instance.new(className)
	for k, v in pairs(props or {}) do
		if k ~= "Parent" then
			inst[k] = v
		end
	end
	for _, child in ipairs(children or {}) do
		child.Parent = inst
	end
	if props and props.Parent then
		inst.Parent = props.Parent
	end
	return inst
end
local make = Style.make

function Style.corner(r)
	return make("UICorner", { CornerRadius = UDim.new(0, r or 12) })
end

function Style.outline(thickness, color)
	return make("UIStroke", {
		Color = color or Style.OUTLINE,
		Thickness = thickness or 3,
		ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		LineJoinMode = Enum.LineJoinMode.Round,
	})
end

-- Тёмная обводка текста (читается на любом фоне)
function Style.textStroke(label, thickness)
	make("UIStroke", { Color = Style.OUTLINE, Thickness = thickness or 2, Parent = label })
	return label
end

local function darker(c, k)
	return Color3.new(c.R * k, c.G * k, c.B * k)
end
local function lighter(c, k)
	return c:Lerp(Color3.new(1, 1, 1), k)
end
Style.darker = darker

-- Градиент «объёма»: светлый верх, тёмная нижняя кромка
function Style.bevel(obj, color)
	local g = obj:FindFirstChild("Bevel") or make("UIGradient", { Name = "Bevel", Rotation = 90, Parent = obj })
	obj.BackgroundColor3 = Color3.new(1, 1, 1)
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, lighter(color, 0.18)),
		ColorSequenceKeypoint.new(0.55, color),
		ColorSequenceKeypoint.new(0.8, darker(color, 0.92)),
		ColorSequenceKeypoint.new(0.81, darker(color, 0.68)),
		ColorSequenceKeypoint.new(1, darker(color, 0.62)),
	})
	obj:SetAttribute("BaseColor", color)
	return g
end

-- Панель окна: глубокий синий с мягким градиентом
function Style.panel(frame)
	frame.BackgroundColor3 = Color3.new(1, 1, 1)
	make("UIGradient", {
		Rotation = 90,
		Color = ColorSequence.new(Style.C.panelTop, Style.C.panel),
		Parent = frame,
	})
	Style.corner(18).Parent = frame
	Style.outline(4).Parent = frame
	return frame
end

-- Нажатие: кнопка чуть сжимается и пружинит обратно
function Style.pressable(btn)
	local scale = btn:FindFirstChildOfClass("UIScale") or make("UIScale", { Parent = btn })
	local function to(v, t, style)
		TweenService:Create(scale, TweenInfo.new(t, style or Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
			{ Scale = v }):Play()
	end
	btn.AutoButtonColor = false
	btn.MouseButton1Down:Connect(function()
		to(0.92, 0.06)
	end)
	btn.MouseButton1Up:Connect(function()
		to(1, 0.25, Enum.EasingStyle.Back)
	end)
	btn.MouseLeave:Connect(function()
		to(1, 0.15)
	end)
	btn.MouseEnter:Connect(function()
		to(1.04, 0.12)
	end)
	return btn
end

-- Иконка-картинка. size — сторона в пикселях или UDim2.
function Style.icon(name, props)
	props = props or {}
	props.Name = props.Name or "Icon"
	props.Image = Icons[name] or ""
	props.BackgroundTransparency = 1
	props.ScaleType = Enum.ScaleType.Fit
	return make("ImageLabel", props)
end

-- Объёмная кнопка с иконкой слева и подписью. Текст остаётся в btn.Text,
-- чтобы его было видно тестам и чтобы TextScaled работал как обычно.
function Style.button(props, color, iconName, maxText)
	local cornerR = props.Corner or 12
	props.Corner = nil
	props.BackgroundColor3 = color
	props.TextColor3 = props.TextColor3 or Style.C.text
	props.Font = props.Font or Style.FONT
	local btn = make("TextButton", props)
	Style.corner(cornerR).Parent = btn
	Style.outline(3).Parent = btn
	Style.bevel(btn, color)
	btn.TextScaled = true
	make("UITextSizeConstraint", { MaxTextSize = maxText or 20, Parent = btn })
	-- Градиент объёма красит и собственный текст кнопки (белый становился
	-- цвета кнопки и плохо читался). Поэтому текст рисует отдельная надпись
	-- поверх, а btn.Text остаётся источником: надпись повторяет его.
	btn.TextTransparency = 1
	local text = make("TextLabel", {
		Name = "Label",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Font = btn.Font,
		Text = btn.Text,
		TextColor3 = btn.TextColor3,
		TextScaled = true,
		ZIndex = btn.ZIndex,
		Parent = btn,
	})
	make("UITextSizeConstraint", { MaxTextSize = maxText or 20, Parent = text })
	Style.textStroke(text, 1.5)
	btn:GetPropertyChangedSignal("Text"):Connect(function()
		text.Text = btn.Text
	end)
	btn:GetPropertyChangedSignal("TextColor3"):Connect(function()
		text.TextColor3 = btn.TextColor3
	end)
	btn:GetPropertyChangedSignal("ZIndex"):Connect(function()
		text.ZIndex = btn.ZIndex
	end)
	local pad = make("UIPadding", {
		PaddingLeft = UDim.new(0, 6),
		PaddingRight = UDim.new(0, 6),
		PaddingTop = UDim.new(0, 5),
		PaddingBottom = UDim.new(0, 7), -- под нижней кромкой текст не нужен
		Parent = btn,
	})
	if iconName then
		local ic = Style.icon(iconName, { Parent = btn })
		btn:SetAttribute("HasIcon", true)
		-- UIPadding двигает и детей, поэтому иконку ставим с отрицательным отступом
		local function fit()
			local sz = math.max(btn.AbsoluteSize.Y - 8, 8)
			ic.Size = UDim2.fromOffset(sz, sz)
			if btn.Text == "" then
				ic.AnchorPoint = Vector2.new(0.5, 0.5)
				ic.Position = UDim2.fromScale(0.5, 0.5)
				pad.PaddingLeft = UDim.new(0, 6)
			else
				ic.AnchorPoint = Vector2.new(0, 0.5)
				pad.PaddingLeft = UDim.new(0, sz + 4)
				ic.Position = UDim2.new(0, -sz - 1, 0.5, 0)
			end
		end
		btn:GetPropertyChangedSignal("AbsoluteSize"):Connect(fit)
		btn:GetPropertyChangedSignal("Text"):Connect(fit)
		fit()
	end
	Style.pressable(btn)
	return btn
end

-- Перекрасить объёмную кнопку (например, «доступно» / «нельзя»)
function Style.recolor(btn, color)
	Style.bevel(btn, color)
end

-- Надпись кнопки из Style.button (или сама кнопка, если надписи нет)
function Style.textOf(btn)
	return btn:FindFirstChild("Label") or btn
end

-- Круглая кнопка закрытия с иконкой
function Style.closeButton(parent)
	local b = make("ImageButton", {
		Name = "Close",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -4, 0, 4),
		Size = UDim2.fromOffset(44, 44),
		BackgroundTransparency = 1,
		Image = Icons.close or "",
		Modal = true, -- окно открыто — мышь свободна и в виде от первого лица
		ScaleType = Enum.ScaleType.Fit,
		Parent = parent,
	})
	Style.pressable(b)
	return b
end

return Style
