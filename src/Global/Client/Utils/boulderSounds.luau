-- The Boulder as it is heard (Sounds.Guns.Boulder, Assets/sounds/Review/Boulder), on boulderFx.OnCue (BoulderController
-- sets it): boulderFx stays silent so its previews run with no bank. The throw rides the rock's heart and is cut where
-- that heart bursts; a burst is a world one-shot heard to its reach; the rest are pooled, flat as a gun's shot and hits.
-- Window, Perfect and Crack only ever come from the holder's own rock (boulderFx draws them on its own screen alone).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local boulderSounds = {}

boulderSounds.Tune = table.freeze({
	VOICES = 3,
	-- The stones torn and snapping in (about 16 a rock) and a burst's pieces bouncing come by the dozen: one of a kind
	-- never plays within this of the last (the user's rule for a cue repeated fast, crossbowSounds' TICK_GAP).
	MANY_GAP = 0.083,
	-- A throw's sound is cut with this fade where its rock bursts (the review's film: 0.06 s).
	CUT_SECONDS = 0.06,
	-- The rocks up to this throw are the small model (BoulderCore's STAGES), and the boulder is the last.
	SMALL_LAST = 3,
	BOULDER = 8,
})
local Tune = boulderSounds.Tune

local SOUND_GROUP = "Guns.Boulder"
local CUT = TweenInfo.new(Tune.CUT_SECONDS, Enum.EasingStyle.Sine)
local SPACED = table.freeze({ Tear = true, Click = true, Bounce = true })
local POOLED = table.freeze({
	Ignite = true,
	Grow = true,
	Window = true,
	Perfect = true,
	Snap = true,
	Crack = true,
	Plough = true,
})

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
-- Each flying rock's throw Sound, by its heart.
local throws: { [BasePart]: Sound } = {}
local lastPlayedAt: { [string]: number } = {}

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

local function cutThrow(part: BasePart)
	local sound = throws[part]
	throws[part] = nil
	if not sound or not sound.Parent then return end
	local tween = TweenService:Create(sound, CUT, { Volume = 0 })
	tween.Completed:Once(function()
		sound:Destroy()
	end)
	tween:Play()
end

-- boulderFx's beat `cue` at `at`, of a throw of `stage` (0 for a loose piece), its rock's heart `part` for the throw and
-- the burst.
function boulderSounds.Cue(cue: string, at: Vector3, stage: number, part: BasePart?)
	if SPACED[cue] then
		local now = os.clock()
		if now - (lastPlayedAt[cue] or -math.huge) < Tune.MANY_GAP then return end
		lastPlayedAt[cue] = now
		SoundsCore.PlayPooledRandom(poolsOf(cue), at)
	elseif POOLED[cue] then
		SoundsCore.PlayPooledRandom(poolsOf(cue), at)
	elseif cue == "Throw" then
		if not part then return end
		local source = SoundsCore.FindRandom(SOUND_GROUP, if stage <= Tune.SMALL_LAST then "ThrowSmall" else "ThrowBig")
		if source then throws[part] = SoundsCore.PlaySoundOnPart(source, part) end
	elseif cue == "Burst" then
		if part then cutThrow(part) end
		local bag = if stage <= Tune.SMALL_LAST
			then "BurstSmall"
			elseif stage >= Tune.BOULDER then "BurstBoulder"
			else "BurstBig"
		SoundsCore.PlayWorldNamed(SOUND_GROUP, bag, at)
	end
end

return boulderSounds
