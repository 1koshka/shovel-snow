-- Звуки и музыка на клиенте. Список звуков — Config.Sounds и Config.Music.
--
--   Sounds.Play("Coins")            — обычный (не в мире) звук
--   Sounds.PlayAt("Scoop", pos)     — звук в точке мира, тише издалека
--   Sounds.SetBlowing(true/false)   — мотор своего снегоуборщика
--   Sounds.Loop("Engine", part)     — зацикленный звук на детали (мотор техники)
--   Sounds.SetBlizzard(true/false)  — ветер громче в метель
--   Sounds.SetMusic(on), Sounds.SetSfx(on)

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sounds = {}

local musicGroup = Instance.new("SoundGroup")
musicGroup.Name = "Music"
musicGroup.Parent = SoundService
local sfxGroup = Instance.new("SoundGroup")
sfxGroup.Name = "Sfx"
sfxGroup.Parent = SoundService

local holder = Instance.new("Folder")
holder.Name = "ClientSounds"
holder.Parent = SoundService

local lastPlayed = {}
local rng = Random.new()

local function newSound(id, volume, parent, group)
	local s = Instance.new("Sound")
	s.SoundId = "rbxassetid://" .. id
	s.Volume = volume
	s.SoundGroup = group or sfxGroup
	s.Parent = parent or holder
	return s
end

local function pickId(def)
	return def.Ids[rng:NextInteger(1, #def.Ids)]
end

-- Не даём одному звуку звучать чаще, чем раз в def.Gap секунд
local function allowed(name, def)
	local now = os.clock()
	if lastPlayed[name] and now - lastPlayed[name] < (def.Gap or 0) then
		return false
	end
	lastPlayed[name] = now
	return true
end

local function playOnce(sound, pitchVar)
	if pitchVar then
		sound.PlaybackSpeed = 1 + (rng:NextNumber() * 2 - 1) * pitchVar
	end
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	task.delay(10, function()
		if sound.Parent then
			sound:Destroy()
		end
	end)
end

function Sounds.Play(name, volumeMult)
	local def = Config.Sounds[name]
	if not def then
		return
	end
	-- монеты после кассы не звеним: касса уже прозвучала
	if name == "Coins" and lastPlayed.Sell and os.clock() - lastPlayed.Sell < 1 then
		return
	end
	if not allowed(name, def) then
		return
	end
	playOnce(newSound(pickId(def), def.Volume * (volumeMult or 1)), 0.05)
end

local function listenerPos()
	local cam = workspace.CurrentCamera
	local char = Players.LocalPlayer.Character
	local root = char and char:FindFirstChild("HumanoidRootPart")
	return root and root.Position or (cam and cam.CFrame.Position)
end

function Sounds.PlayAt(name, pos)
	local def = Config.Sounds[name]
	if not def then
		return
	end
	local range = def.Range or 80
	local here = listenerPos()
	if not here or (here - pos).Magnitude > range or not allowed(name, def) then
		return
	end
	local att = Instance.new("Attachment")
	att.Parent = workspace.Terrain
	att.WorldPosition = pos
	local s = newSound(pickId(def), def.Volume, att)
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 12
	s.RollOffMaxDistance = range
	s.Destroying:Once(function()
		att:Destroy()
	end)
	playOnce(s, 0.1)
end

-- Зацикленный звук, привязанный к детали в мире (мотор техники).
-- Громкость и высоту дальше меняет вызывающий.
function Sounds.Loop(name, parent, range)
	local def = Config.Sounds[name]
	if not def or not parent then
		return nil
	end
	local s = newSound(def.Ids[1], 0, parent)
	s.Looped = true
	s.RollOffMode = Enum.RollOffMode.InverseTapered
	s.RollOffMinDistance = 10
	s.RollOffMaxDistance = range or def.Range or 90
	s:Play()
	return s
end

---------------------------------------------------------------------------
-- Петли: мотор и ветер
---------------------------------------------------------------------------
local function fade(sound, volume, time)
	TweenService:Create(sound, TweenInfo.new(time or 0.3), { Volume = volume }):Play()
end

local blower, wind
local blowing = false

function Sounds.SetBlowing(on)
	if on == blowing then
		return
	end
	blowing = on
	local def = Config.Sounds.Blower
	if not blower then
		blower = newSound(def.Ids[1], 0)
		blower.Looped = true
	end
	if on then
		if not blower.IsPlaying then
			blower.Volume = 0
			blower:Play()
		end
		fade(blower, def.Volume, 0.15)
	else
		fade(blower, 0, 0.35)
		task.delay(0.4, function()
			if not blowing then
				blower:Stop()
			end
		end)
	end
end

function Sounds.SetBlizzard(on)
	if wind then
		fade(wind, on and Config.WindBlizzardVolume or Config.Sounds.Wind.Volume, 4)
	end
end

---------------------------------------------------------------------------
-- Музыка: зимний плейлист по кругу, начиная со случайного трека
---------------------------------------------------------------------------
local function startMusic()
	local ids = Config.Music.Ids
	local order = table.clone(ids)
	for i = #order, 2, -1 do
		local j = rng:NextInteger(1, i)
		order[i], order[j] = order[j], order[i]
	end
	local track = newSound(order[1], Config.Music.Volume, holder, musicGroup)
	track.Name = "Music"
	local index = 1
	track.Ended:Connect(function()
		index = index % #order + 1
		track.SoundId = "rbxassetid://" .. order[index]
		task.wait(2)
		track:Play()
	end)
	track:Play()
end

function Sounds.SetMusic(on)
	musicGroup.Volume = on and 1 or 0
end

function Sounds.SetSfx(on)
	sfxGroup.Volume = on and 1 or 0
end

function Sounds.Start()
	local def = Config.Sounds.Wind
	wind = newSound(def.Ids[1], def.Volume)
	wind.Looped = true
	wind:Play()
	startMusic()
end

return Sounds
