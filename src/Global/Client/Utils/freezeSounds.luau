-- The Freeze Ray's ray as it is heard (Sounds.Guns.Freeze, Assets/sounds/Review/FreezeRay): its charge riding the gun
-- and cut at its shot or its fizzle, the fizzle, a body frozen through, thawed, shattered, and each shard of a shatter
-- cracking into a body. freezeFx stays silent so its previews run with no bank: WeaponController sets these as its
-- hooks. The shot is the gun's data (Sound). The rest are pooled, flat as a gun's shot and hits are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local freezeSounds = {}

freezeSounds.Tune = table.freeze({
	VOICES = 3,
	-- A charge is cut with this fade where its shot or its fizzle comes (the review's film: 0.02 s).
	CUT_SECONDS = 0.02,
	-- A crowd freezes and shatters many at once (six shatters in 17 ms in the review's film): a freeze, a shatter or a
	-- shard never plays within this of the last of its kind (the user's rule for a cue repeated fast, crossbowSounds'
	-- TICK_GAP).
	MANY_GAP = 0.083,
})
local Tune = freezeSounds.Tune

local SOUND_GROUP = "Guns.Freeze"
local CUT = TweenInfo.new(Tune.CUT_SECONDS, Enum.EasingStyle.Sine)

type TShard = { At: number, To: Vector3 }

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Each charging character's charge Sound.
local charges: { [Model]: Sound } = {}
local lastPlayedAt: { [string]: number } = {}
local pendingShards: { TShard } = {}

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

-- `bag` played at `at` unless one of it played within MANY_GAP.
local function playSpaced(bag: string, at: Vector3)
	local now = os.clock()
	if now - (lastPlayedAt[bag] or -math.huge) < Tune.MANY_GAP then return end
	lastPlayedAt[bag] = now
	SoundsCore.PlayPooledRandom(poolsOf(bag), at)
end

-- `owner`'s shot begins to charge: its take (0.7 s, the charge's own length, drawn in at its end) rides the gun.
function freezeSounds.Charge(owner: Model, part: BasePart)
	local source = SoundsCore.FindRandom(SOUND_GROUP, "Charge")
	if not source then return end
	charges[owner] = SoundsCore.PlaySoundOnPart(source, part)
end

-- `owner`'s charge ended (its shot, its fizzle, a new charge): its sound cut.
function freezeSounds.ChargeEnd(owner: Model)
	local sound = charges[owner]
	charges[owner] = nil
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, CUT, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

function freezeSounds.Fizzle(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Fizzle"), at)
end

function freezeSounds.Freeze(at: Vector3)
	playSpaced("Freeze", at)
end

function freezeSounds.Thaw(at: Vector3)
	SoundsCore.PlayPooledRandom(poolsOf("Thaw"), at)
end

function freezeSounds.Shatter(at: Vector3)
	playSpaced("Shatter", at)
end

-- A shard flying `seconds` into the body at `to`: its crack played as it arrives (Step).
function freezeSounds.Shard(to: Vector3, seconds: number)
	pendingShards[#pendingShards + 1] = { At = os.clock() + seconds, To = to }
end

-- Each frame, after freezeFx.Step: the shards that have arrived.
function freezeSounds.Step(now: number)
	for index = #pendingShards, 1, -1 do
		local shard = pendingShards[index]
		if now < shard.At then continue end
		table.remove(pendingShards, index)
		playSpaced("Shard", shard.To)
	end
end

return freezeSounds
