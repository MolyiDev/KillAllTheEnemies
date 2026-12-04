-- The Hand Crossbow's bolt sounds (Sounds.Guns.HandCrossbowBolt, Assets/sounds/Review/HandCrossbow): a bolt stopping
-- in a body or in the arena, each beat of a stack's fuse, the stack drawing its breath into the blow, and the blow by
-- its bolts. boltFx stays silent so its previews run with no bank: WeaponController hands its hooks here. The shot and
-- the cycle are the gun's own Sound and CycleSound. Every one is pooled, flat as a gun's hits are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local crossbowSounds = {}

crossbowSounds.Tune = table.freeze({
	VOICES = 3,
	-- A fuse's beat this soon after the last one played, any stack's, is not played: two beeps never overlap (the
	-- user, 2026-12-03: "if one plays on like 5 frames apart of each other then don't play it"). A lone fuse's last
	-- beats come 0.055 s apart, so its end plays every other one.
	TICK_GAP = 5 / 60,
	-- A beat past this from the camera is not heard (SoundsCore's pooled reach), so it takes no turn from a nearer one.
	TICK_REACH = 150,
	-- The beat's take climbs as the fuse burns: this much faster (higher) and this much louder from its first to its
	-- last (the review's film).
	TICK_SPEED_RISE = 0.35,
	TICK_VOLUME_FROM = 0.55,
	-- The gather's volume by its stack's bolts: 1.5 dB louder for each past the first.
	GATHER_VOLUMES = table.freeze({ 1, 10 ^ (1.5 / 20), 10 ^ (3 / 20), 10 ^ (4.5 / 20) }),
	-- Each blow's take starts with its bolts' pops, 0.03 s apart, the last on the blow: played this long before it,
	-- by its bolts (boltFx.BlowLeads; the review's shipped.json).
	BLOW_LEADS = table.freeze({ 0, 0.03, 0.06, 0.09 }),
})
local Tune = crossbowSounds.Tune

local SOUND_GROUP = "Guns.HandCrossbowBolt"
local BLOW_BAGS = table.freeze({ "Blow1", "Blow2", "Blow3", "Blow4" })
local TICK_REACH_SQ = Tune.TICK_REACH * Tune.TICK_REACH

-- Pooled voices by bag, made on first play; an empty answer is asked again.
local pools: { [string]: { SoundsCore.TSoundPool } } = {}
local lastTickAt = -math.huge

local function poolsOf(bag: string): { SoundsCore.TSoundPool }
	local found = pools[bag]
	if found then return found end
	local made = SoundsCore.CreateVariantPools(SOUND_GROUP, bag, Tune.VOICES)
	if #made > 0 then pools[bag] = made end
	return made
end

-- A bolt stopping at `at`: in a body (point first), or in the arena.
function crossbowSounds.Stick(at: Vector3, isBody: boolean)
	SoundsCore.PlayPooledRandom(poolsOf(if isBody then "Thunk" else "Stick"), at)
end

-- A fuse's beat at `at`, `burned` (0 to 1) of the way to its blow.
function crossbowSounds.Tick(at: Vector3, burned: number)
	local now = os.clock()
	if now - lastTickAt < Tune.TICK_GAP then return end
	local offset = at - Workspace.CurrentCamera.CFrame.Position
	if offset:Dot(offset) > TICK_REACH_SQ then return end
	lastTickAt = now

	local volume = Tune.TICK_VOLUME_FROM + (1 - Tune.TICK_VOLUME_FROM) * burned
	SoundsCore.PlayPooledRandom(poolsOf("Tick"), at, 1 + Tune.TICK_SPEED_RISE * burned, volume)
end

-- A stack of `bolts` drawing its breath: the rise ends on its blow (boltFx GATHER_SECONDS later).
function crossbowSounds.Gather(at: Vector3, bolts: number)
	local volumes = Tune.GATHER_VOLUMES
	SoundsCore.PlayPooledRandom(poolsOf("Gather"), at, nil, volumes[math.clamp(bolts, 1, #volumes)])
end

-- A stack of `bolts` blowing BLOW_LEADS[bolts] from now.
function crossbowSounds.Blow(at: Vector3, bolts: number)
	SoundsCore.PlayPooledRandom(poolsOf(BLOW_BAGS[math.clamp(bolts, 1, #BLOW_BAGS)]), at)
end

return crossbowSounds
