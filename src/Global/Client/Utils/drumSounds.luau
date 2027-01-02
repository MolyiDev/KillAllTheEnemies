-- The Drum Sticks' sounds (Sounds.Guns.DrumSticks, Assets/sounds/Review/DrumSticks/round3): a drummer alone, every stroke the next
-- step of a two bar groove (Bar1Step1 to Bar2Step7), so a held trigger plays a song and the squad's guitar and Boombox have room. A
-- stroke chokes the last one's ring as it lands. DrumController plays these; a cue the bank lacks is silent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local drumSounds = {}

drumSounds.Tune = table.freeze({
	-- The last stroke fades this fast, from as the new one lands (a take's own contact is LEAD into it): any sooner leaves a hole.
	CHOKE = 0.05,
	LEAD = 0.045,
	-- Heard as a gun's shot: flat, fading to nothing this far from the camera (SoundsCore's pooled reach).
	FLAT_REACH = 150,
})
local Tune = drumSounds.Tune
local GROUP = "Guns.DrumSticks"
local CHOKE_INFO = TweenInfo.new(Tune.CHOKE, Enum.EasingStyle.Linear, Enum.EasingDirection.Out, 0, false, Tune.LEAD)
local CUT_INFO = TweenInfo.new(Tune.CHOKE, Enum.EasingStyle.Linear)

-- What a holder has ringing: the last stroke, and the fill of the rest or the roll into the skull.
local strokes: { [any]: Sound } = {}
local fills: { [any]: Sound } = {}

local function fade(sound: Sound?, info: TweenInfo)
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, info, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- A take of `node` played flat from SoundService, faded by how far `at` is from the camera, its own Sound so it can be choked. nil
-- past FLAT_REACH or with no bag.
local function playFlat(node: string, at: Vector3): Sound?
	local source = SoundsCore.FindRandom(GROUP, node)
	if not source then return nil end
	local distance = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	if distance >= Tune.FLAT_REACH then return nil end

	local sound = source:Clone()
	sound.Volume = source.Volume * (1 - distance / Tune.FLAT_REACH)
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
	return sound
end

-- `beat` of `bar` by `key`, its holder at `at`: played at the shot, its contact where the stick lands.
function drumSounds.Stroke(key: any, bar: number, beat: number, at: Vector3)
	fade(strokes[key], CHOKE_INFO)
	fade(fills[key], CHOKE_INFO)
	fills[key] = nil
	strokes[key] = playFlat(`Bar{bar}Step{beat}`, at) :: any
end

-- The roll into the skull ("Lift"), the fill in the rest ("Twirl"), or the sticks twice round the fingers ("TwirlTwice").
function drumSounds.Fill(key: any, node: string, at: Vector3)
	fade(fills[key], CUT_INFO)
	fills[key] = playFlat(node, at) :: any
end

function drumSounds.CutFill(key: any)
	fade(fills[key], CUT_INFO)
	fills[key] = nil
end

-- A one-off: "Raise" as the sticks come to hand, "Catch" as the hands close on them.
function drumSounds.Play(node: string, at: Vector3)
	playFlat(node, at)
end

-- The sticks of `key` are put away.
function drumSounds.Stop(key: any)
	fade(strokes[key], CUT_INFO)
	fade(fills[key], CUT_INFO)
	strokes[key], fills[key] = nil, nil
end

return drumSounds
