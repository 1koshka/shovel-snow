-- Титулы игроков (Config.Titles): надпись над головой + атрибут Title,
-- по которому клиент добавляет префикс в чат.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local TitleService = {}

function TitleService.TitleFor(userId)
	return Config.Titles[userId]
end

function TitleService.MakeTag(title)
	local bb = Instance.new("BillboardGui")
	bb.Name = "TitleTag"
	bb.Size = UDim2.fromOffset(200, 30)
	bb.StudsOffset = Vector3.new(0, 2.4, 0)
	bb.MaxDistance = 70
	bb.LightInfluence = 0
	bb.AlwaysOnTop = false

	local text = Instance.new("TextLabel")
	text.BackgroundTransparency = 1
	text.Size = UDim2.fromScale(1, 1)
	text.Font = Enum.Font.FredokaOne
	text.TextScaled = true
	text.Text = title
	text.TextColor3 = Color3.fromRGB(255, 212, 90)
	local stroke = Instance.new("UIStroke")
	stroke.Thickness = 2
	stroke.Color = Color3.fromRGB(60, 40, 0)
	stroke.Parent = text
	text.Parent = bb
	return bb
end

local function onCharacter(player, char)
	local title = TitleService.TitleFor(player.UserId)
	if not title then
		return
	end
	local head = char:WaitForChild("Head", 10)
	if head and not head:FindFirstChild("TitleTag") then
		local tag = TitleService.MakeTag(title)
		tag.Adornee = head
		tag.Parent = head
	end
end

function TitleService.AddPlayer(player)
	local title = TitleService.TitleFor(player.UserId)
	if title then
		player:SetAttribute("Title", title)
	end
	player.CharacterAdded:Connect(function(char)
		onCharacter(player, char)
	end)
	if player.Character then
		task.spawn(onCharacter, player, player.Character)
	end
end

return TitleService
