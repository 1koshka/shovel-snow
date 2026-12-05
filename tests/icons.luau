-- Облачный тест: все иконки интерфейса загружаются (прошли модерацию).

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local results = { passed = {}, failed = {}, logs = {} }
local Icons = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Icons"))

local labels, names = {}, {}
for name, id in pairs(Icons) do
	local l = Instance.new("ImageLabel")
	l.Image = id
	table.insert(labels, l)
	names[id] = name
end
local status = {}
local ok, err = pcall(function()
	ContentProvider:PreloadAsync(labels, function(id, st)
		status[id] = st
	end)
end)
for id, name in pairs(names) do
	local st = status[id]
	local good = st == Enum.AssetFetchStatus.Success
	table.insert(good and results.passed or results.failed, "иконка " .. name .. (good and "" or (" — " .. tostring(st))))
end
if not ok then
	table.insert(results.failed, "PreloadAsync: " .. tostring(err))
end
return results
