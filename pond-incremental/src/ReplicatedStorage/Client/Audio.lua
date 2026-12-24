--!nocheck
-- Sound effects and music. Every sound is an asset id from Config.SOUNDS; empty ids stay silent.
local RS = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Config = require(RS.Shared.Config)

local Audio = { sfx = true, music = true }
local rng = Random.new()
local group, musicGroup, musicSound
local ladder = 0
local ladderT = 0
local ContentProvider = game:GetService("ContentProvider")
-- UI sounds share one channel: a new one cuts the previous so they never stack
local UI = { click = true, open = true, close = true, buy = true, coins = true, hall = true, alert = true, win = true, power = true, pickup = true }
local uiSound

local function toId(v)
	if v == nil or v == "" then return nil end
	if tonumber(v) then return "rbxassetid://" .. v end
	return v
end

function Audio.init(state)
	Audio.sfx = state.sfx ~= false
	Audio.music = state.music ~= false
	group = Instance.new("SoundGroup"); group.Name = "PondSfx"; group.Volume = 0.8; group.Parent = SoundService
	musicGroup = Instance.new("SoundGroup"); musicGroup.Name = "PondMusic"; musicGroup.Volume = 0.35; musicGroup.Parent = SoundService
	Audio.refreshMusic()
	-- preload every effect so the first play has no download delay
	task.spawn(function()
		local list = {}
		for _, v in Config.SOUNDS do
			if type(v) == "table" then for _, x in v do local id = toId(x); if id then local p = Instance.new("Sound"); p.SoundId = id; list[#list + 1] = p end end
			else local id = toId(v); if id then local p = Instance.new("Sound"); p.SoundId = id; list[#list + 1] = p end end
		end
		pcall(function() ContentProvider:PreloadAsync(list) end)
		for _, p in list do p:Destroy() end
	end)
end

function Audio.refreshMusic()
	local id = toId(Config.SOUNDS.music)
	if not id then return end
	if not musicSound then
		musicSound = Instance.new("Sound"); musicSound.Looped = true; musicSound.SoundId = id; musicSound.SoundGroup = musicGroup; musicSound.Parent = SoundService
	end
	if Audio.music then if not musicSound.IsPlaying then musicSound:Play() end else musicSound:Pause() end
end

function Audio.play(name, pitch, vol)
	if not Audio.sfx or not group then return end
	local v = Config.SOUNDS[name]
	if type(v) == "table" then v = v[rng:NextInteger(1, #v)] end
	local id = toId(v)
	if not id then return end
	local s = Instance.new("Sound")
	s.SoundId = id; s.Volume = vol or 1; s.PlaybackSpeed = pitch or (0.96 + rng:NextNumber() * 0.08); s.SoundGroup = group
	s.Parent = SoundService
	if UI[name] then
		if uiSound and uiSound.Parent then uiSound:Destroy() end
		uiSound = s
	end
	s:Play()
	s.Ended:Once(function() s:Destroy() end)
	task.delay(6, function() if s.Parent then s:Destroy() end end)
end

-- rising pitch while the player keeps tapping
function Audio.tap()
	local now = os.clock()
	if now - ladderT > 0.6 then ladder = 0 end
	ladderT = now
	ladder = math.min(ladder + 1, 8)
	Audio.play("tap", 0.9 + ladder * 0.04)
end

function Audio.setSfx(on) Audio.sfx = on end
function Audio.setMusic(on) Audio.music = on; Audio.refreshMusic() end

return Audio
