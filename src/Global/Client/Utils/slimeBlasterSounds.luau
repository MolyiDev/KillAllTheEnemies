-- The Slime Blaster as it is heard (Sounds.Guns.SlimeBlaster, Assets/sounds/Abilities/SlimeDragon/cues_slimeblaster.md):
-- SlimeBlasterController plays these on slimeBlasterFx's and slimeBlasterAction's beats, and both stay silent so their
-- films run with no bank. A cue the bank has not got yet is silent.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local slimeBlasterSounds = {}

slimeBlasterSounds.Tune = table.freeze({
	-- Of each take: a bag has four to ten of them, none longer than a third of a second but the boss's.
	VOICES = 2,
	-- A chain's pops come 0.07 s apart and more: one never plays within this of the last, and each is a little higher and
	-- a little louder than the one before it, up to CLIMBS of them.
	POP_GAP = 0.055,
	STICK_GAP = 0.05,
	CLIMBS = 12,
	CLIMB = 0.018,
	LOUDER_DB = 0.2,
	-- The blobs a pop throws, slapping on: under the pops.
	HOP_DB = -7,
	CLOSE_DB = -4,
	OTHERS_DB = -5,
})
local Tune = slimeBlasterSounds.Tune

local SOUND_GROUP = "Guns.SlimeBlaster"

local pools: { [string]: { SoundsCore.TSoundPool } } = {}
local lastAt: { [string]: number } = {}

local function gain(decibels: number): number
	return 10 ^ (decibels / 20)
end

local function play(bag: string, at: Vector3, speed: number?, volume: number?)
	local found = pools[bag]
	if not found then
		found = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
		if #found == 0 then return end
		pools[bag] = found
	end
	SoundsCore.PlayPooledRandom(found, at, speed, volume)
end

local function isTooSoon(bag: string, gap: number): boolean
	local now = os.clock()
	if now - (lastAt[bag] or -math.huge) < gap then return true end
	lastAt[bag] = now
	return false
end

-- It spits: played as the blob leaves the mouth (SlimeBlasterCore's RELEASE after the press), so a take has no lead.
function slimeBlasterSounds.Spit(at: Vector3, isOwn: boolean)
	play("Spit", at, nil, if isOwn then 1 else gain(Tune.OTHERS_DB))
end

-- A blob slaps on: one, two (fatter) or the last (tight), or one a pop threw.
function slimeBlasterSounds.Stick(at: Vector3, load: number, isHop: boolean)
	if isTooSoon("Stick", Tune.STICK_GAP) then return end
	play(`Stick{math.clamp(load, 1, 3)}`, at, nil, if isHop then gain(Tune.HOP_DB) else 1)
end

-- Full: it strains until it goes, `isBoss` a whole pile of them.
function slimeBlasterSounds.Full(at: Vector3, isBoss: boolean)
	play(if isBoss then "BossSwell" else "Swell", at)
end

-- Pop number `count` of its chain.
function slimeBlasterSounds.Pop(at: Vector3, count: number, isBoss: boolean, isLittle: boolean)
	if isBoss and not isLittle then
		play("BossPop", at)
		return
	end
	if isTooSoon("Pop", Tune.POP_GAP) then return end
	local step = math.min(count, Tune.CLIMBS) - 1
	play(if isLittle or count > 1 then "ChainPop" else "Pop", at, 1 + Tune.CLIMB * step, gain(Tune.LOUDER_DB * step))
end

-- One that met nobody, on the floor or a wall.
function slimeBlasterSounds.Splat(at: Vector3)
	play("Splat", at)
end

-- The slime in the gun turns round to look at its holder, or is delighted by what it did.
function slimeBlasterSounds.Peek(at: Vector3, isClose: boolean)
	play("Peek", at, nil, if isClose then gain(Tune.CLOSE_DB) else 1)
end

function slimeBlasterSounds.Joy(at: Vector3, isClose: boolean)
	play("Joy", at, nil, if isClose then gain(Tune.CLOSE_DB) else 1)
end

return slimeBlasterSounds
