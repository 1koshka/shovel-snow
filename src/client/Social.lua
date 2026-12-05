-- Приглашение друзей и предложение добавить игру в избранное.
--
--   Social.Invite()                 — окно Roblox «Пригласить друзей»
--   Social.StartFavoriteTimer(...)  — через FAVORITE_AFTER секунд игры один
--                                     раз предложить ⭐ (если ещё не в избранном)
-- Клиент сообщает серверу события для аналитики через Remotes.Track.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SocialService = game:GetService("SocialService")
local AvatarEditorService = game:GetService("AvatarEditorService")

local Social = {}

Social.FAVORITE_AFTER = 600 -- 10 минут в игре

local function track(name, value)
	local remotes = ReplicatedStorage:FindFirstChild("Remotes")
	local r = remotes and remotes:FindFirstChild("Track")
	if r then
		r:FireServer(name, value)
	end
end

local hooked = false
local function hookInviteClosed()
	if hooked then
		return
	end
	hooked = true
	SocialService.GameInvitePromptClosed:Connect(function(_, recipients)
		if type(recipients) == "table" and #recipients > 0 then
			track("InviteSent", #recipients)
		end
	end)
end

-- notify(text, kind) — показать сообщение, если приглашать нельзя
function Social.Invite(notify)
	local player = Players.LocalPlayer
	hookInviteClosed()
	local ok, can = pcall(SocialService.CanSendGameInviteAsync, SocialService, player)
	if ok and can then
		track("InviteOpened")
		pcall(SocialService.PromptGameInvite, SocialService, player)
	elseif notify then
		notify("Приглашения недоступны на этом аккаунте", "info")
	end
end

-- isAsked() — уже предлагали? markAsked() — запомнить (сохраняется на сервере)
function Social.StartFavoriteTimer(isAsked, markAsked, notify)
	task.delay(Social.FAVORITE_AFTER, function()
		if isAsked() then
			return
		end
		local okF, fav = pcall(AvatarEditorService.GetFavorite, AvatarEditorService, game.PlaceId,
			Enum.AvatarItemType.Asset)
		markAsked()
		if okF and fav then
			return -- уже в избранном
		end
		if notify then
			notify("Нравится игра? Добавь её в избранное ⭐", "big")
		end
		task.wait(1.5)
		track("FavoritePrompt")
		local conn
		conn = AvatarEditorService.PromptSetFavoriteCompleted:Connect(function(result)
			conn:Disconnect()
			if result == Enum.AvatarPromptResult.Success then
				track("Favorited")
			end
		end)
		local ok = pcall(AvatarEditorService.PromptSetFavorite, AvatarEditorService, game.PlaceId,
			Enum.AvatarItemType.Asset, true)
		if not ok then
			conn:Disconnect()
		end
	end)
end

return Social
