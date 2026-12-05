-- Облачный тест: клиентские модули хотя бы компилируются и загружаются.
-- Сам интерфейс без игрока не запустить, но синтаксические ошибки и падения
-- при загрузке модуля этот тест ловит.

local StarterPlayer = game:GetService("StarterPlayer")

local results = { passed = {}, failed = {}, logs = {} }
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
for _, m in ipairs(client:GetChildren()) do
	if m:IsA("ModuleScript") then
		local ok, mod = pcall(require, m)
		if ok and type(mod) == "table" then
			table.insert(results.passed, "модуль " .. m.Name)
		else
			table.insert(results.failed, "модуль " .. m.Name .. " — " .. tostring(mod))
		end
	end
end
local ok, UI = pcall(require, client:FindFirstChild("UI"))
if ok then
	for _, fn in ipairs({ "Build", "SetState", "RefreshGoals", "ToggleGoals", "UpdateGoalsButton", "OpenShop" }) do
		table.insert(type(UI[fn]) == "function" and results.passed or results.failed, "UI." .. fn)
	end
end
local okS, Sounds = pcall(require, client:FindFirstChild("Sounds"))
if okS then
	for _, fn in ipairs({ "Play", "PlayAt", "SetBlowing", "SetBlizzard", "SetMusic", "SetSfx", "Start" }) do
		table.insert(type(Sounds[fn]) == "function" and results.passed or results.failed, "Sounds." .. fn)
	end
end
local okH, Hatch = pcall(require, client:FindFirstChild("Hatch"))
if okH then
	for _, fn in ipairs({ "Play", "Close", "IsPlaying" }) do
		table.insert(type(Hatch[fn]) == "function" and results.passed or results.failed, "Hatch." .. fn)
	end
end
local okB, Backpacks = pcall(require, client:FindFirstChild("Backpacks"))
if okB then
	for _, fn in ipairs({ "Start", "MouthOf", "ScaleFor" }) do
		table.insert(type(Backpacks[fn]) == "function" and results.passed or results.failed, "Backpacks." .. fn)
	end
end
local okE, Effects = pcall(require, client:FindFirstChild("Effects"))
if okE then
	for _, fn in ipairs({ "Suck", "Gulp" }) do
		table.insert(type(Effects[fn]) == "function" and results.passed or results.failed, "Effects." .. fn)
	end
end
local okSo, Social = pcall(require, client:FindFirstChild("Social"))
if okSo then
	for _, fn in ipairs({ "Invite", "StartFavoriteTimer" }) do
		table.insert(type(Social[fn]) == "function" and results.passed or results.failed, "Social." .. fn)
	end
	table.insert(Social.FAVORITE_AFTER >= 300 and results.passed or results.failed,
		"избранное предлагается не раньше 5 минут игры")
end
-- Объекты API, на которые опирается Social, существуют
for _, item in ipairs({ { "AvatarItemType", "Asset" }, { "AvatarPromptResult", "Success" } }) do
	local okE = pcall(function()
		return Enum[item[1]][item[2]]
	end)
	table.insert(okE and results.passed or results.failed, "Enum." .. item[1] .. "." .. item[2])
end
for _, m in ipairs({ "CanSendGameInviteAsync", "PromptGameInvite" }) do
	local okM = pcall(function()
		return game:GetService("SocialService")[m]
	end)
	table.insert(okM and results.passed or results.failed, "SocialService." .. m)
end
for _, m in ipairs({ "GetFavorite", "PromptSetFavorite", "PromptSetFavoriteCompleted" }) do
	local okM = pcall(function()
		return game:GetService("AvatarEditorService")[m]
	end)
	table.insert(okM and results.passed or results.failed, "AvatarEditorService." .. m)
end
for _, m in ipairs({ "LogOnboardingFunnelStepEvent", "LogEconomyEvent", "LogCustomEvent" }) do
	local okM = pcall(function()
		return game:GetService("AnalyticsService")[m]
	end)
	table.insert(okM and results.passed or results.failed, "AnalyticsService." .. m)
end
for _, item in ipairs({ { "AnalyticsEconomyTransactionType", "Shop" }, { "AnalyticsEconomyTransactionType", "Gameplay" },
	{ "AnalyticsEconomyTransactionType", "Onboarding" }, { "AnalyticsEconomyTransactionType", "TimedReward" },
	{ "AnalyticsEconomyFlowType", "Source" }, { "AnalyticsEconomyFlowType", "Sink" } }) do
	local okE = pcall(function()
		return Enum[item[1]][item[2]]
	end)
	table.insert(okE and results.passed or results.failed, "Enum." .. item[1] .. "." .. item[2])
end
if ok then
	table.insert(type(UI.SetSettings) == "function" and results.passed or results.failed, "UI.SetSettings")
end
return results
