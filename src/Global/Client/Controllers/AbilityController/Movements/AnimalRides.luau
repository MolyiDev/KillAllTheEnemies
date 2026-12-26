-- The Animal Box's looks on the body and in the ear (Utils/animalBox, worn by EquipmentWearController): a body on one of its three rides
-- (the Ghost Fox, the Turtle Surf, the Snake Body) is sat on it through BodyPoseController's seat and its own steps are hushed, and what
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
	-- A loop comes in and goes out over this long (seconds).
	FADE = 0.25,
})
-- The cues that begin and end a loop, and its clip.
local BEGINS = table.freeze({ SurfOn = "Surf", SlitherOn = "Slither", FlameOn = "Flame" }) :: { [string]: string }
local ENDS = table.freeze({ SurfOff = "Surf", SlitherOff = "Slither", FlameOff = "Flame" }) :: { [string]: string }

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

-- `clip`'s loop on `root` toward its volume, or to silence.
local function loop(root: BasePart, group: string, clip: string, isOn: boolean)
	local takes = SoundsCore.FindTakes(group, clip)
	if not takes then return end
	local take = takes[1]
	local voice = voiceOf(root, take)
	voice.Looped = true
	if isOn and not voice.IsPlaying then
		voice.Volume = 0
		voice:Play()
	end
	TweenService:Create(voice, TweenInfo.new(Tune.FADE), { Volume = if isOn then take.Volume else 0 }):Play()
end

animalBox.OnCue = function(root: BasePart, name: string, what: string)
	local group = `{Tune.GROUP}.{name}`
	-- A loop's end is always heard, or it would go on for a body that went out of hearing.
	local ends = ENDS[what]
	if ends then
		loop(root, group, ends, false)
		return
	end
	if (Workspace.CurrentCamera.CFrame.Position - root.Position).Magnitude > Tune.HEARD then return end
	local begins = BEGINS[what]
	if begins then
		loop(root, group, begins, true)
		return
	end
	local takes = SoundsCore.FindTakes(group, what)
	if not takes then return end
	local take = SoundsCore.RollTake(takes)
	local voice = voiceOf(root, take)
	voice.PlaybackSpeed = take.PlaybackSpeed * (1 + (math.random() * 2 - 1) * Tune.PITCH)
	voice:Play()
end

animalBox.OnSeat = function(character: Model, isSeated: boolean)
	BodyPoseController.Seat(character, isSeated)
	FootstepsController.Hush(character, isSeated)
end

BodyPoseController.AddSeat(animalBox.SeatPose)

return AnimalRides :: Types.TPassive
