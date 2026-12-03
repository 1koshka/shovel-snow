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
if ok then
	table.insert(type(UI.SetSettings) == "function" and results.passed or results.failed, "UI.SetSettings")
end
return results
