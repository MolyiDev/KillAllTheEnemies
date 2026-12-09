-- The Frog Launcher as it is heard (Sounds.Guns.Frog, Sounds.md "The Frog Launcher"): FrogController plays these on
-- frogFx's and frogAction's beats, and both stay silent so their previews run with no bank. The launches, hops, squashes
-- and the reload are pooled, flat as a gun's shot is; a landing, a plop and a croak are heard from where they are. The
-- flight has no sound: the hops and landings carry it. The bullfrog has bags of its own for all but the hop, which is
-- the toad's played slower and louder.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local frogSounds = {}

frogSounds.Tune = table.freeze({
	VOICES = 3,
	-- Landings of several toads can come within a frame or two: one never plays within this of the last (the user's
	-- rule for a cue repeated fast).
	MANY_GAP = 0.06,
	-- The bullfrog's hop: the toad's this fast (the rate its own bags were built at in the review) and this much louder.
	BULL_SPEED = 0.78,
	BULL_DB = 3,
	-- A croak in first person, beside the ear, this much quieter.
	CLOSE_DB = -6,
})
local Tune = frogSounds.Tune

local SOUND_GROUP = "Guns.Frog"
local BULL_GAIN = 10 ^ (Tune.BULL_DB / 20)
local CLOSE_GAIN = 10 ^ (Tune.CLOSE_DB / 20)

local pools: { [string]: { SoundsCore.TSoundPool } } = {}
local lastLandAt = -math.huge

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function world(bag: string, at: Vector3, volume: number?)
	local source = SoundsCore.FindRandom(SOUND_GROUP, bag)
	if source then SoundsCore.PlayWorldSound(source, at, volume) end
end

-- The toadstool punching the toad out of the dish.
function frogSounds.Launch(at: Vector3, isBull: boolean)
	SoundsCore.PlayPooledRandom(poolsOf(if isBull then "BullLaunch" else "Launch"), at)
end

-- A kick off a head into the next hop.
function frogSounds.Hop(at: Vector3, isBull: boolean)
	if isBull then
		SoundsCore.PlayPooledRandom(poolsOf("Hop"), at, Tune.BULL_SPEED, BULL_GAIN)
		return
	end
	SoundsCore.PlayPooledRandom(poolsOf("Hop"), at)
end

-- A landing: the splash, and on a body the squash under it; the bullfrog's slam.
function frogSounds.Land(at: Vector3, isBull: boolean, isOnBody: boolean)
	local now = os.clock()
	if not isBull and now - lastLandAt < Tune.MANY_GAP then return end
	lastLandAt = now
	world(if isBull then "BullLand" else "Land", at)
	if isOnBody then SoundsCore.PlayPooledRandom(poolsOf(if isBull then "BullSquash" else "Squash"), at) end
end

-- The last hop into the floor.
function frogSounds.Plop(at: Vector3, isBull: boolean)
	world(if isBull then "BullPlop" else "Plop", at)
end

-- A toad in a launcher croaking (`isClose` beside the shooter's ear in first person).
function frogSounds.Croak(at: Vector3, isBull: boolean, isClose: boolean)
	world(if isBull then "BullCroak" else "Croak", at, if isClose then CLOSE_GAIN else nil)
end

-- The launcher's next toad climbing up out of its dish.
function frogSounds.Reload(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Reload"), at)
end

return frogSounds
