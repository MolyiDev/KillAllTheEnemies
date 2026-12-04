-- The Electric Guitar's sounds (Sounds.Guns.Guitar*, Assets/sounds/Review/ElectricGuitar): each strum's chord, one bag
-- a chord of the fretting hand's (guitarMotion's CHORDS), so a held trigger plays a riff; the pyro's chord and its arc
-- of fire; the feedback rising into the pyro; each row of jets where it bursts. A strum chokes the last one's ring and
-- the feedback, as a hand stops the strings. guitarFx stays silent so its previews run with no bank: GuitarController
-- plays these.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")
local guitarMotion = require(script.Parent.guitarMotion)
local GuitarCore = require(ReplicatedStorage.GlobalShared.Core.GuitarCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TData = require(ReplicatedStorage.Types.TData)

local guitarSounds = {}

guitarSounds.Tune = table.freeze({
	-- A chord's ring and the feedback fade out this fast as the next strum lands.
	CHOKE = 0.05,
	-- The strum, the pyro and the fire are heard as a gun's shot: flat, fading to nothing this far from the camera
	-- (SoundsCore's pooled reach).
	FLAT_REACH = 150,
	-- A jet's takes peak this long after they start, so each is played this much before its burst.
	JET_LEAD = 0.04,
})
local Tune = guitarSounds.Tune

-- What a holder's guitar has ringing: its last chord and the feedback, each faded out by the next strum.
type TRinging = { Chord: Sound?, Feedback: Sound? }

local CHORD_EVERY = guitarMotion.Tune.CHORD_EVERY
-- The bag of each of the fretting hand's chords, by its place in guitarMotion's CHORDS.
local STRUM_NODES = table.create(#guitarMotion.Tune.CHORDS)
for chord in guitarMotion.Tune.CHORDS do
	STRUM_NODES[chord] = `GuitarStrum{chord}`
end
-- The charge a strum leaves when the next is the pyro: the feedback starts on that strum.
local DUE_CHARGE = GuitarCore.Tune.PYRO_EVERY - 1
local CHOKE_INFO = TweenInfo.new(Tune.CHOKE, Enum.EasingStyle.Linear)

local ringing: { [any]: TRinging } = {}

-- A take of the bag `node` played flat from SoundService, faded by how far `at` is from the camera (a pool's way, but
-- its own Sound, so it can be choked). nil past FLAT_REACH or with no bag.
local function playFlat(node: string, at: Vector3): Sound?
	local source = SoundsCore.FindRandom("Guns", node)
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

local function choke(sound: Sound?)
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, CHOKE_INFO, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- What the guitar `key` has ringing, choked for a new strike: the hand on the strings.
local function restrike(key: any): TRinging
	local rung = ringing[key]
	if not rung then
		rung = {}
		ringing[key] = rung
	end
	choke(rung.Chord)
	choke(rung.Feedback)
	rung.Chord = nil
	rung.Feedback = nil
	return rung
end

-- Strum number `count` (not the pyro) of the guitar `key` crosses its strings at `at`: its chord (the fretting hand's
-- for that count), choking the last; on the strum that fills the pyro's charge, the feedback on `guitar` too, rising
-- to its loudest as the pyro lands one strum later. `gun`: the guitar as its holder has it.
function guitarSounds.Strum(key: any, count: number, at: Vector3, guitar: BasePart, gun: TData.TGun?)
	local rung = restrike(key)
	rung.Chord = playFlat(STRUM_NODES[(count // CHORD_EVERY) % #STRUM_NODES + 1], at)
	if GuitarCore.Charge(count, gun) ~= DUE_CHARGE then return end
	local source = SoundsCore.FindRandom("Guns", "GuitarDue")
	if source then rung.Feedback = SoundsCore.PlaySoundOnPart(source, guitar) end
end

-- The pyro of the guitar `key` is pressed, its holder at `at`: its chord (the pick's scrape leads it, so it is played at
-- the press), choking the last chord and the feedback, and the roar of its arc of fire (its takes wait out the arc's
-- FIRE_START).
function guitarSounds.Pyro(key: any, at: Vector3)
	restrike(key).Chord = playFlat("GuitarPyro", at)
	playFlat("GuitarFire", at)
end

-- A row of the pyro's jets bursts at `at` in JET_LEAD seconds.
function guitarSounds.Jet(at: Vector3)
	SoundsCore.PlayWorldRandom("Guns", "GuitarJet", at)
end

-- The guitar `key` is put away: what it has ringing is stopped as a strum would.
function guitarSounds.Stop(key: any)
	local rung = ringing[key]
	if not rung then return end
	ringing[key] = nil
	choke(rung.Chord)
	choke(rung.Feedback)
end

return guitarSounds
