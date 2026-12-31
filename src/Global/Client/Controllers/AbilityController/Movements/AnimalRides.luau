-- The Animal Box's looks on the body and in the ear (Utils/animalBox, worn by EquipmentWearController): a body on one of its rides
-- (the Ghost Fox, the Turtle Surf, the Snake Body, the Mine Cart) is sat on it through BodyPoseController's seat and its own steps are hushed, and what
-- any look does is heard from its wearer (Sounds.Cosmetics.<look>.<cue>), each on voices kept on their root.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local FootstepsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.FootstepsController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Types = require(script.Parent.Parent.Types)

local Tune = table.freeze({
	GROUP = "Cosmetics",
	-- Each is played this much faster or slower.
	PITCH = 0.03,
	-- Cues this far from the camera are not played.
	HEARD = 110,
	-- A loop comes in and goes out over this long (seconds); the Mine Cart's sparks are over sooner.
	FADE = 0.25,
	GRIND_FADE = 0.06,
	-- What a ride was at as it stood is let go of over this long as it sets off.
	ACT_FADE = 0.12,
})
-- The cues that begin and end a loop, and its clip.
local BEGINS =
	table.freeze({ SurfOn = "Surf", SlitherOn = "Slither", FlameOn = "Flame", GrindOn = "Grind" }) :: { [string]: string }
local ENDS =
	table.freeze({ SurfOff = "Surf", SlitherOff = "Slither", FlameOff = "Flame", GrindOff = "Grind" }) :: { [string]: string }

-- The long cues of standing about, over as the ride sets off.
local STANDING = table.freeze({ "Polish", "Wheel" })

-- No Step of its own: they are stepped with every other look of the box.
local AnimalRides = {}

-- Each wearer's own voices, on their root: template take -> its voice.
local voices: { [BasePart]: { [Sound]: Sound } } = setmetatable({}, { __mode = "k" }) :: any

local function voiceOf(root: BasePart, take: Sound): Sound
	local own = voices[root]
	if not own then
		own = {}
		voices[root] = own
	end
	local voice = own[take]
	if not voice then
		voice = take:Clone()
		voice.Parent = root
		own[take] = voice
	end
	return voice
end

-- `voice` ended, never while it still fetches its audio (the engine would stand behind it until it is in).
local function stop(voice: Sound)
	if voice.IsLoaded then
		voice:Stop()
		return
	end
	voice.Volume = 0
	voice.Loaded:Once(function()
		if voice.Volume == 0 then voice:Stop() end
	end)
end

-- `voice` begun at any place of its clip, so a loop that comes and goes is never heard from its start each time.
local function playAnywhere(voice: Sound)
	voice.Looped = true
	voice.TimePosition = math.random() * voice.TimeLength
	voice:Play()
end

-- `voice` toward `volume` over `seconds`.
local function fade(voice: Sound, volume: number, seconds: number): Tween
	local tween = TweenService:Create(voice, TweenInfo.new(seconds), { Volume = volume })
	tween:Play()
	return tween
end

-- `clip`'s loop on `root` toward its volume, or to silence and its end.
local function loop(root: BasePart, group: string, clip: string, isOn: boolean)
	local takes = SoundsCore.FindTakes(group, clip)
	if not takes then return end
	local take = takes[1]
	local voice = voiceOf(root, take)
	local seconds = if clip == "Grind" then Tune.GRIND_FADE else Tune.FADE
	if isOn then
		if not voice.IsPlaying then
			voice.Volume = 0
			playAnywhere(voice)
		end
		fade(voice, take.Volume, seconds)
	elseif voice.IsPlaying then
		fade(voice, 0, seconds).Completed:Once(function(state)
			-- (Cancelled: it came back on before it was out.)
			if state == Enum.PlaybackState.Completed then stop(voice) end
		end)
	end
end

-- The ride on `root` sets off: what it was at as it stood is let go of.
local function hushStanding(root: BasePart, group: string)
	local own = voices[root]
	if not own then return end
	for _, act in STANDING do
		for _, take in SoundsCore.FindTakes(group, act) or {} do
			local voice = own[take]
			if voice and voice.IsPlaying then fade(voice, 0, Tune.ACT_FADE) end
		end
	end
end

local function isHeard(root: BasePart): boolean
	return (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude <= Tune.HEARD
end

animalBox.OnCue = function(root: BasePart, name: string, what: string)
	local group = `{Tune.GROUP}.{name}`
	-- A loop's end is always heard, or it would go on for a body that went out of hearing.
	local ends = ENDS[what]
	if ends then
		loop(root, group, ends, false)
		return
	end
	if not isHeard(root) then return end
	local begins = BEGINS[what]
	if begins then
		loop(root, group, begins, true)
		return
	end
	if what == "RollOn" then
		hushStanding(root, group)
		return
	end
	local takes = SoundsCore.FindTakes(group, what)
	if not takes then return end
	local take = SoundsCore.RollTake(takes)
	local voice = voiceOf(root, take)
	voice.PlaybackSpeed = take.PlaybackSpeed * (1 + (math.random() * 2 - 1) * Tune.PITCH)
	voice.Volume = take.Volume
	voice:Play()
end

-- The Mine Cart's wheels: its one loop, as loud and as fast as they go, told by steps. It ends at 0, and out of hearing.
animalBox.OnRoll = function(root: BasePart, name: string, loud: number, fast: number)
	local takes = SoundsCore.FindTakes(`{Tune.GROUP}.{name}`, "Roll")
	if not takes then return end
	local take = takes[1]
	if loud <= 0 or not isHeard(root) then
		local own = voices[root]
		local voice = if own then own[take] else nil
		if voice and voice.IsPlaying then stop(voice) end
		return
	end
	-- (Told by steps: it is written only when one changes, or as it comes back.)
	local voice = voiceOf(root, take)
	voice.Volume = take.Volume * loud
	voice.PlaybackSpeed = take.PlaybackSpeed * fast
	if not voice.IsPlaying then playAnywhere(voice) end
end

animalBox.OnSeat = function(character: Model, isSeated: boolean)
	BodyPoseController.Seat(character, isSeated)
	FootstepsController.Hush(character, isSeated)
end

animalBox.IsStopped = BodyPoseController.IsMatchHeld

BodyPoseController.AddSeat(animalBox.SeatPose)

return AnimalRides :: Types.TPassive
