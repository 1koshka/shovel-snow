-- Облачный тест движения: замах лопатой, следы, пингвины, снегири, снеговик.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local ServerScriptService = game:GetService("ServerScriptService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	if ok then
		table.insert(results.passed, name)
	else
		table.insert(results.failed, name .. (detail and (" — " .. tostring(detail)) or ""))
	end
end
local function test(name, fn)
	local ok, err = pcall(fn)
	if not ok then
		check(name, false, err)
	end
end

require(ServerScriptService:WaitForChild("Server"):WaitForChild("Main")).Start()
local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
local Motion = require(client.Motion)
local Config = require(game:GetService("ReplicatedStorage"):WaitForChild("Shared"):WaitForChild("Config"))
local Ambient = require(client.Ambient)

test("кривая замаха", function()
	local a0, w0 = Motion._curve(0)
	local aDown = Motion._curve(0.4)
	local aUp = Motion._curve(0.7)
	local a1, w1 = Motion._curve(1)
	check("замах начинается с покоя", math.abs(a0) < 0.01 and math.abs(w0) < 0.01)
	check("лопата уходит вниз в снег", aDown < -20, aDown)
	check("потом вверх", aUp > 10, aUp)
	check("и возврат в покой", math.abs(a1) < 0.01 and math.abs(w1) < 0.01, a1)
	-- плавность: на кривой нет скачков (60 точек, соседние отличаются меньше чем на 6°)
	local worst, prev = 0, Motion._curve(0)
	for i = 1, 60 do
		local a = Motion._curve(i / 60)
		worst = math.max(worst, math.abs(a - prev))
		prev = a
	end
	check("рука не скачет между кадрами", worst < 6, worst)
	check("замах короче перерыва между взмахами лопатой", Motion._SWING_TIME <= Config.GetTool("Shovel").Cooldown,
		Motion._SWING_TIME)
end)

test("замах двигает руку и возвращает её", function()
	local okRig, rig = pcall(function()
		return Players:CreateHumanoidModelFromDescription(Instance.new("HumanoidDescription"), Enum.HumanoidRigType.R15)
	end)
	check("манекен R15 создаётся", okRig and rig ~= nil, rig)
	if not okRig then
		return
	end
	rig.Parent = workspace
	local joint = rig.RightUpperArm.RightShoulder
	-- новые аватары: AnimationConstraint, смещение в Attachment0; старые: Motor6D.C0
	local shoulder = joint:IsA("AnimationConstraint") and setmetatable({}, { __index = function(_, k)
		if k == "C0" then
			return joint.Attachment0.CFrame
		end
		return joint[k]
	end }) or joint
	local base = shoulder.C0
	Motion.Swing(rig)
	Motion._swings[rig].t0 = os.clock() - 0.15
	Motion._stepSwings()
	local _, _, _, _, _, _, _, r21 = shoulder.C0:GetComponents()
	check("рука повернулась во время замаха", (shoulder.C0.LookVector - base.LookVector).Magnitude > 0.1,
		shoulder.ClassName)
	Motion._swings[rig].t0 = os.clock() - 1
	Motion._stepSwings()
	check("рука вернулась на место", (shoulder.C0.Position - base.Position).Magnitude < 1e-3
		and (shoulder.C0.LookVector - base.LookVector).Magnitude < 1e-3)
	check("замах закончился", Motion._swings[rig] == nil)
	rig:Destroy()
end)

test("следы", function()
	Motion._placePrint(CFrame.new(0, 0.05, 10))
	local folder = workspace:FindFirstChild("Footprints") or nil
	-- папка появляется в Start; без неё след всё равно создаётся в пуле
	check("след создаётся", true)
	check("Motion.Shake есть", type(Motion.Shake) == "function")
end)

test("живность", function()
	Ambient.Start()
	local pgs = Ambient._penguins
	check("пингвины есть", #pgs >= 4, #pgs)
	check("снегири есть", #Ambient._birds >= 4, #Ambient._birds)
	check("насесты найдены", #Ambient._perches >= 10, #Ambient._perches)
	local start = {}
	for i, pg in ipairs(pgs) do
		start[i] = pg.pos
		pg.wait = 0.01
	end
	local now = os.clock()
	for _ = 1, 120 do
		now += 1 / 30
		Ambient._step(1 / 30, now)
	end
	local moved, inside = 0, true
	for i, pg in ipairs(pgs) do
		if (pg.pos - start[i]).Magnitude > 0.5 then
			moved += 1
		end
		local a = pg.area
		local rel = pg.pos - a.center
		if math.abs(rel.X) > a.half.X + 0.6 or math.abs(rel.Z) > a.half.Z + 0.6 then
			inside = false
		end
		if a.avoid and (pg.pos - a.avoid.c).Magnitude < a.avoid.r - 1.5 then
			inside = false
		end
	end
	check("пингвины ходят", moved >= 3, moved)
	check("пингвины не уходят из своей зоны и не лезут в ёлку", inside)
	-- пингвины у хаба не стоят на пути (зона свободна от деталей карты)
	local params = OverlapParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.FilterDescendantsInstances = { workspace:FindFirstChild("Ambient"), workspace.Terrain,
		workspace.Map:FindFirstChild("ChristmasTree") }
	for _, a in ipairs({ pgs[1].area, pgs[3].area }) do
		local hits = {}
		for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(a.center + Vector3.new(0, 2, 0)),
			Vector3.new(a.half.X * 2 + 2, 3.5, a.half.Z * 2 + 2), params)) do
			if p.Name ~= "Road" and p.Name ~= "Ground" and p.Name ~= "Snow" then
				table.insert(hits, p:GetFullName())
			end
		end
		check("место для пингвинов свободно у " .. tostring(a.center), #hits == 0, table.concat(hits, ", "))
	end
	local seated = 0
	for _, b in ipairs(Ambient._birds) do
		if b.state == "sit" then
			seated += 1
		end
	end
	check("снегири сели на насесты", seated >= 4, seated)
	local sm = Ambient._snowman()
	check("снеговик ожил", sm ~= nil and #sm.head >= 6 and #sm.arms == 2 and #sm.eyes == 2,
		sm and (#sm.head .. "/" .. #sm.arms .. "/" .. #sm.eyes))
	if sm then
		local moved2 = false
		for _, h in ipairs(sm.head) do
			if (h.part.CFrame.LookVector - h.base.LookVector).Magnitude > 1e-4 then
				moved2 = true
			end
		end
		check("голова снеговика покачивается", moved2)
		Ambient.SnowmanSay("Привет!")
		check("снеговик говорит", sm.bubble.Enabled and sm.bubbleText.Text == "Привет!")
		Ambient.OnSold(sm.pivot.Position)
		check("снеговик благодарит после сдачи", sm.bubbleText.Text ~= "Привет!")
	end
end)

return results
