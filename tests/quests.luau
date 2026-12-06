-- Облачный тест жителей с заданиями и автобуса в горный посёлок.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local StarterPlayer = game:GetService("StarterPlayer")
local StarterGui = game:GetService("StarterGui")
local CollectionService = game:GetService("CollectionService")

local results = { passed = {}, failed = {}, logs = {} }
local function check(name, ok, detail)
	if ok then
		table.insert(results.passed, name)
	else
		table.insert(results.failed, name .. (detail ~= nil and (" — " .. tostring(detail)) or ""))
	end
end
local function test(name, fn)
	local ok, err = xpcall(fn, debug.traceback)
	if not ok then
		check(name, false, err)
	end
end

local server = ServerScriptService:WaitForChild("Server")
local deps = require(server:WaitForChild("Main")).Start()
local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))
local DataService, GoalsService, QuestService = deps.DataService, deps.GoalsService, deps.QuestService
local TravelService = deps.TravelService

test("настройки жителей", function()
	check("жителей 4", #Config.QuestNpcs == 4, #Config.QuestNpcs)
	local ids = {}
	for _, npc in ipairs(Config.QuestNpcs) do
		check(npc.Id .. ": уникальный", not ids[npc.Id])
		ids[npc.Id] = true
		check(npc.Id .. ": реплики", npc.Name and npc.Role and npc.Hello and npc.Bye and npc.AllDone)
		check(npc.Id .. ": есть задания", #npc.Steps >= 3, #npc.Steps)
		for i, st in ipairs(npc.Steps) do
			local kind = (st.Stat and 1 or 0) + (st.Tool and 1 or 0) + (st.Zone and 1 or 0)
			check(npc.Id .. " #" .. i .. ": одна цель", kind == 1)
			check(npc.Id .. " #" .. i .. ": реплика и награда", st.Say and st.Reward and st.Reward > 0)
			if st.Tool then
				check(npc.Id .. " #" .. i .. ": инструмент существует", Config.GetTool(st.Tool) ~= nil, st.Tool)
			end
			if st.Zone then
				check(npc.Id .. " #" .. i .. ": участок существует", Config.GetZone(st.Zone) ~= nil, st.Zone)
			end
			if st.Stat then
				check(npc.Id .. " #" .. i .. ": цель с числом", st.Goal and st.Goal > 0
					and (st.Goal == 1 or st.Text:find("%%s") ~= nil))
			end
		end
		-- не стоит на участке
		for _, z in ipairs(Config.Zones) do
			local inside = math.abs(npc.Pos.X - z.Center.X) < z.Size.X / 2 + 2
				and math.abs(npc.Pos.Z - z.Center.Z) < z.Size.Y / 2 + 2
			check(npc.Id .. ": не на участке " .. z.Id, not inside)
		end
	end
end)

test("жители на карте", function()
	local list = CollectionService:GetTagged("QuestNpc")
	check("все жители поставлены", #list == #Config.QuestNpcs, #list)
	for _, m in ipairs(list) do
		local id = m:GetAttribute("QuestNpc")
		local npc = Config.GetQuestNpc(id)
		local hrp = m:FindFirstChild("HumanoidRootPart")
		local pp = hrp and hrp:FindFirstChild("TalkPrompt")
		check(id .. ": кнопка «Поговорить»", pp and pp:IsA("ProximityPrompt") and pp:GetAttribute("NpcId") == id)
		check(id .. ": закреплён", hrp and hrp.Anchored)
		check(id .. ": есть шапка/платок", #m:GetChildren() > 18, #m:GetChildren())
		check(id .. ": табличка с именем", m.Head:FindFirstChild("NameTag") ~= nil)
		-- Игрок стоит перед жителем, камера за спиной игрока: между ними ничего
		-- нет. Иначе камера уходит в вид от первого лица и прячет курсор.
		if hrp then
			local look = hrp.CFrame.LookVector * Vector3.new(1, 0, 1)
			local head = hrp.Position * Vector3.new(1, 0, 1) + Vector3.new(0, 4.6, 0) + look.Unit * 6
			local cam = head + look.Unit * 13 + Vector3.new(0, 5, 0)
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { workspace.Terrain, m }
			local hit = workspace:Raycast(head, cam - head, rp)
			check(id .. ": камере игрока свободно", hit == nil, hit and hit.Instance:GetFullName())
		end
		-- ноги на земле
		local minY = math.huge
		for _, p in ipairs(m:GetDescendants()) do
			if p:IsA("BasePart") and (p.Name:find("Foot")) then
				minY = math.min(minY, p.Position.Y - p.Size.Y / 2)
			end
		end
		check(id .. ": стоит на земле", math.abs(minY - npc.Pos.Y) < 0.6, minY)
		-- ни во что не врезается
		local params = OverlapParams.new()
		params.FilterType = Enum.RaycastFilterType.Exclude
		params.FilterDescendantsInstances = { m, workspace.Terrain }
		local hits = {}
		for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(npc.Pos + Vector3.new(0, 3, 0)),
			Vector3.new(2.6, 4.6, 2.6), params)) do
			if p.Name ~= "Ground" and p.Name ~= "Road" and p.CanCollide then
				table.insert(hits, p:GetFullName())
			end
		end
		check(id .. ": место свободно", #hits == 0, table.concat(hits, ", "))
	end
end)

test("цепочка заданий", function()
	local fake = Instance.new("Folder")
	fake.Name = "QuestFake"
	local d = DataService._DefaultData()
	DataService._SetProfile(fake, d)
	check("сначала можно взять", Config.QuestStatus(d, "Grandma") == "offer")
	check("награду без задания не дают", QuestService.Handle(fake, "Claim", "Grandma").ok == false)
	check("задание берётся", QuestService.Handle(fake, "Accept", "Grandma").ok == true)
	check("второй раз не берётся", QuestService.Handle(fake, "Accept", "Grandma").ok == false)
	local status, _, progress, goal = Config.QuestStatus(d, "Grandma")
	check("задание в работе с нуля", status == "active" and progress == 0 and goal == 100, status .. " " .. progress)
	GoalsService.Apply(d, { Snow = 60 })
	status, _, progress = Config.QuestStatus(d, "Grandma")
	check("прогресс считается", status == "active" and math.abs(progress - 60) < 0.01, progress)
	check("рано за наградой", QuestService.Handle(fake, "Claim", "Grandma").ok == false)
	GoalsService.Apply(d, { Snow = 50 })
	check("готово", Config.QuestStatus(d, "Grandma") == "ready")
	local before = d.Coins
	local res = QuestService.Handle(fake, "Claim", "Grandma")
	check("награда выдана", res.ok and d.Coins - before == Config.GetQuestNpc("Grandma").Steps[1].Reward,
		d.Coins - before)
	local st2, step2 = Config.QuestStatus(d, "Grandma")
	check("дальше второе задание", st2 == "offer" and step2 == Config.GetQuestNpc("Grandma").Steps[2])
	-- снег, убранный до взятия задания, не засчитывается
	QuestService.Handle(fake, "Accept", "Grandma")
	local _, _, p2 = Config.QuestStatus(d, "Grandma")
	check("старый прогресс не засчитан", p2 == 0, p2)

	-- инструмент, который уже куплен, засчитывается сразу
	d.Tools.Blower = true
	QuestService.Handle(fake, "Accept", "Mechanic")
	check("купленный инструмент — сразу готово", Config.QuestStatus(d, "Mechanic") == "ready")
	-- цель «заработай» растёт с участками, награда тоже
	d.Quests.Driver = { Step = 2 }
	d.Zones.Airport = true
	local _, step, _, g = Config.QuestStatus(d, "Driver")
	check("цель растёт с участками", g == math.floor(step.Goal * Config.RewardScale(d.Zones)), g)
	check("награда растёт с участками", Config.QuestReward(d, step) == step.Reward * 25, Config.QuestReward(d, step))
	-- всё пройдено
	d.Quests.Instructor = { Step = #Config.GetQuestNpc("Instructor").Steps + 1 }
	check("после последнего — всё", Config.QuestStatus(d, "Instructor") == "done")
	check("неизвестный житель", QuestService.Handle(fake, "Accept", "Nobody").ok == false)
	-- инструмент из задания уже куплен: сразу награда, брать задание не нужно
	local d2 = DataService._DefaultData()
	d2.Tools.Blower = true
	check("купленный снегоуборщик сразу засчитан", Config.QuestStatus(d2, "Mechanic") == "ready",
		Config.QuestStatus(d2, "Mechanic"))
	DataService._SetProfile(fake, nil)
	local old = DataService._Reconcile({ Coins = 1, Stats = { Sold = 3 } })
	check("старые сохранения получают Quests", type(old.Quests) == "table" and type(old.Visited) == "table")
end)

test("автобус", function()
	task.wait(1) -- лучи по свежему рельефу работают после шага физики
	local doors = CollectionService:GetTagged("BusDoor")
	check("две остановки с автобусом", #doors == 2, #doors)
	for _, door in ipairs(doors) do
		local pp = door:FindFirstChild("TravelPrompt")
		check("кнопка поездки " .. tostring(pp and pp:GetAttribute("To")), pp and Config.GetRegion(pp:GetAttribute("To")))
		check("поездка по короткому нажатию", pp and pp.HoldDuration == 0, pp and pp.HoldDuration)
	end
	for _, r in ipairs(Config.Regions) do
		local a = TravelService.ArrivalFor(r.Id)
		check("точка прибытия: " .. r.Id, a ~= nil)
		if a then
			local dest = TravelService.Destination(r.Id)
			-- в точке прибытия свободно и есть земля
			local params = OverlapParams.new()
			params.FilterType = Enum.RaycastFilterType.Exclude
			params.FilterDescendantsInstances = { workspace.Terrain }
			local hits = {}
			for _, p in ipairs(workspace:GetPartBoundsInBox(CFrame.new(a.Position + Vector3.new(0, 3, 0)),
				Vector3.new(3, 4.5, 3), params)) do
				if p.CanCollide and p.Name ~= "Ground" and p.Name ~= "Road" and p.Name ~= "Pad" then
					table.insert(hits, p:GetFullName())
				end
			end
			check("у остановки свободно: " .. r.Id, #hits == 0, table.concat(hits, ", "))
			-- камера встанет за спину персонажа: между ней и головой ни навеса,
			-- ни автобуса (на них раньше упиралась камера после поездки)
			local head = a.Position + Vector3.new(0, 4.6, 0)
			local camPos = head - a.CFrame.LookVector * 13 + Vector3.new(0, 5, 0)
			local rp = RaycastParams.new()
			rp.FilterType = Enum.RaycastFilterType.Exclude
			rp.FilterDescendantsInstances = { workspace.Terrain }
			local block = workspace:Raycast(head, camPos - head, rp)
			check("камере за спиной свободно: " .. r.Id, block == nil, block and block.Instance:GetFullName())
			-- и впереди не стена: можно сразу идти
			local front = workspace:Raycast(head - Vector3.new(0, 2, 0), a.CFrame.LookVector * 10, rp)
			check("впереди свободно: " .. r.Id, front == nil, front and front.Instance:GetFullName())
			local hit = workspace:Raycast(dest.Position, Vector3.new(0, -20, 0))
			check("под ногами земля: " .. r.Id, hit ~= nil and hit.Position.Y > -1 and hit.Position.Y < 2,
				hit and hit.Position.Y)
		end
	end
	local mt = Config.GetRegion("Mountain")
	check("перерождение по-прежнему за Аэропорт", Config.RebirthZone() == "Airport")
	local mz = 0
	for _, z in ipairs(Config.Zones) do
		if z.Region == "Mountain" then
			mz += 1
			check(z.Id .. ": в посёлке", (Vector3.new(z.Center.X, 0, z.Center.Z) - mt.Center).Magnitude < 260)
			check(z.Id .. ": дороже Аэропорта", z.Price > Config.GetZone("Airport").Price)
		end
	end
	check("в посёлке 3 участка", mz == 3, mz)
	-- подъёмник
	local lift = workspace.Map:FindFirstChild("Mountain") and workspace.Map.Mountain:FindFirstChild("SkiLift")
	check("подъёмник построен", lift ~= nil and (lift:GetAttribute("Count") or 0) >= 4)
	check("кресла на канате", lift and #lift.Chairs:GetChildren() >= 20, lift and #lift.Chairs:GetChildren())
end)

test("окно разговора на телефоне", function()
	local client = StarterPlayer:WaitForChild("StarterPlayerScripts"):WaitForChild("Client")
	local Dialog = require(client.Dialog)
	local sg = Instance.new("ScreenGui")
	sg.Parent = StarterGui
	for _, sc in ipairs({ { "маленький телефон", 640, 324 }, { "планшет", 1024, 732 } }) do
		local root = Instance.new("Frame")
		root.Size = UDim2.fromOffset(sc[2], sc[3])
		root.BackgroundTransparency = 1
		root.Parent = sg
		Dialog.Build(root)
		local d = DataService._DefaultData()
		d.Zones.Airport = true
		d.Tools.Blower = true
		local cases = {
			{ "offer", "Driver", nil },
			{ "active", "Grandma", { Step = 4, Active = true, Base = 0, Goal = 5000 } },
			{ "ready", "Mechanic", { Step = 5, Active = true, Base = 0, Goal = 60000 } },
			{ "done", "Instructor", { Step = 99 } },
		}
		d.TotalSnow = 1234
		d.Stats.Sold = 999999
		for _, c in ipairs(cases) do
			d.Quests = {}
			if c[3] then
				d.Quests[c[2]] = c[3]
			end
			Dialog.SetState(d)
			Dialog.Open(c[2])
			task.wait(0.15)
			local frame = root:FindFirstChild("Dialog")
			local where = sc[1] .. "/" .. c[1]
			check(where .. ": окно открыто", frame and frame.Visible)
			local bad, out = {}, {}
			local r0, r1 = root.AbsolutePosition, root.AbsolutePosition + root.AbsoluteSize
			for _, o in ipairs(frame:GetDescendants()) do
				local vis = true
				local x = o
				while x and x ~= root do
					if x:IsA("GuiObject") and not x.Visible then
						vis = false
					end
					x = x.Parent
				end
				if vis and (o:IsA("TextLabel") or o:IsA("TextButton")) and o.Text ~= "" then
					if o.TextScaled then
						if o.TextBounds.Y < 9 then
							table.insert(bad, "мелко «" .. o.Text .. "»")
						end
					elseif not o.TextFits then
						table.insert(bad, "«" .. o.Text .. "»")
					end
				end
				if vis and o:IsA("GuiObject") and o.AbsoluteSize.X > 0 then
					local p0, p1 = o.AbsolutePosition, o.AbsolutePosition + o.AbsoluteSize
					if p0.X < r0.X - 1 or p1.X > r1.X + 1 or p0.Y < r0.Y - 1 or p1.Y > r1.Y + 1 then
						table.insert(out, o.Name)
					end
				end
			end
			check(where .. ": текст влезает", #bad == 0, table.concat(bad, "; "))
			-- панель инструментов Roblox занимает низ экрана (~70 точек)
			local bottomGap = root.AbsolutePosition.Y + root.AbsoluteSize.Y - (frame.AbsolutePosition.Y + frame.AbsoluteSize.Y)
			check(where .. ": окно над панелью инструментов", bottomGap >= 72, bottomGap)
			local act, bye = frame:FindFirstChild("Action"), frame:FindFirstChild("Bye")
			check(where .. ": кнопки освобождают мышь (Modal)", act.Modal and bye.Modal)
			if bye.Visible then
				local gap = bye.AbsolutePosition.X - (act.AbsolutePosition.X + act.AbsoluteSize.X)
				check(where .. ": между кнопками зазор", gap >= 14, gap)
			end
			check(where .. ": на экране", #out == 0, table.concat(out, ", "))
			local action = frame:FindFirstChild("Action")
			check(where .. ": кнопка «" .. action.Text .. "»", action:GetAttribute("Status") == c[1],
				action:GetAttribute("Status"))
			local speech = frame:FindFirstChild("Speech")
			table.insert(results.logs, where .. ": «" .. speech.Text .. "» шрифт " .. speech.TextBounds.Y)
		end
		Dialog.Close()
		check(sc[1] .. ": подсказки включены после закрытия", #Dialog._hiddenPrompts == 0)
		-- магазин и разговор не открыты одновременно
		local closedByShop = false
		Dialog.OnOpen(function()
			closedByShop = true
		end)
		Dialog.Open("Driver")
		check(sc[1] .. ": открытие разговора закрывает магазин", closedByShop)
		Dialog.OnOpen(nil)
		-- своё нажатие: точка в середине «Пока» попадает в неё, «Пока» закрывает окно
		local bye = root:FindFirstChild("Dialog"):FindFirstChild("Bye")
		check(sc[1] .. ": точка в «Пока» распознаётся", Dialog._inside(bye, bye.AbsolutePosition + bye.AbsoluteSize / 2)
			and not Dialog._inside(bye, bye.AbsolutePosition - Vector2.new(5, 5)))
		check(sc[1] .. ": нажатие в «Пока» распознаётся", Dialog._pressAt(bye.AbsolutePosition + bye.AbsoluteSize / 2) == "bye")
		local act = root:FindFirstChild("Dialog"):FindFirstChild("Action")
		check(sc[1] .. ": нажатие в главную кнопку распознаётся",
			Dialog._pressAt(act.AbsolutePosition + act.AbsoluteSize / 2) == "primary")
		task.wait(0.4)
		Dialog._press("bye", "тест")
		check(sc[1] .. ": «Пока» закрывает окно", Dialog.IsOpen() == nil)
		Dialog.Close()
		root:Destroy()
	end
	sg:Destroy()
end)

return results
