-- The Skull Staff's sounds (Sounds.Guns.SkullStaff, Assets/sounds/Review/SkullStaff): the cast, each skull's bite and its
-- hunt burning out, the Death's Head due, growing in the jaws, let out, flying, chomping, swallowing and bursting.
-- skullFx stays silent so its previews run with no bank: SkullStaffController sets these as its hooks. The one-shots
-- are pooled, flat as a gun's shot and hits are; the flight is a Sound of its own on the head, cut with a short fade at
-- its burst as the review's film cut it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local skullFx = require(script.Parent.skullFx)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local skullSounds = {}

skullSounds.Tune = table.freeze({
	-- Voices a bag: a cast's nine bites and a swarm's 24 land within a second.
	VOICES = 3,
	BITE_VOICES = 6,
	-- The flight is cut with this fade at its burst (the review's film: 0.12 s).
	CUT_SECONDS = 0.12,
})
local Tune = skullSounds.Tune

local SOUND_GROUP = "Guns.SkullStaff"
local CUT = TweenInfo.new(Tune.CUT_SECONDS, Enum.EasingStyle.Sine)

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Each Death's Head's flight while it flies.
local flights: { [skullFx.THead]: Sound } = {}

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made =
		SoundsCore.CreateVariantPools(SOUND_GROUP, bag, if bag == "Bite" then Tune.BITE_VOICES else Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function play(bag: string, at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf(bag), at)
end

local function cutFlight(head: skullFx.THead)
	local sound = flights[head]
	if not sound then return end
	flights[head] = nil
	if not sound.Parent then return end
	local tween = TweenService:Create(sound, CUT, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- A cast pressed at the staff's fangs: the jaw snaps and the skulls burst out (each take's burst lands on their leaving).
function skullSounds.Cast(at: Vector3)
	play("Cast", at)
end

function skullSounds.Bite(at: Vector3)
	play("Bite", at)
end

function skullSounds.BurnOut(at: Vector3)
	play("BurnOut", at)
end

-- The cast that leaves the Death's Head due, a moment after it (SkullStaffController).
function skullSounds.Due(at: Vector3)
	play("Due", at)
end

-- The Death's Head begun in the jaws: a rise that peaks as it is let out.
function skullSounds.Grow(at: Vector3)
	play("Grow", at)
end

-- Let out at `at`: its roar, and its flight riding `part` until it bursts or is gone.
function skullSounds.Release(head: skullFx.THead, at: Vector3, part: BasePart?)
	play("Release", at)
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Fly")
	if not part or not source then return end
	flights[head] = SoundsCore.PlaySoundOnPart(source, part)
end

function skullSounds.Chomp(at: Vector3)
	play("Chomp", at)
end

function skullSounds.Gulp(at: Vector3)
	play("Gulp", at)
end

function skullSounds.Burst(head: skullFx.THead, at: Vector3)
	cutFlight(head)
	play("Burst", at)
end

-- Gone without bursting (its holder dropped): its flight is cut.
function skullSounds.Gone(head: skullFx.THead)
	cutFlight(head)
end

return skullSounds
