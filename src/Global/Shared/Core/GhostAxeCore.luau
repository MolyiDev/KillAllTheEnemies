-- The Ghost Axe as both sides keep it (PlanAbilities.md, Minotaur): a ghost axe that rises over its caster and grows
-- in three jumps, a rectangle on the floor ahead growing with it, and comes down on a second press or by itself a
-- beat after its last jump, crushing everything in the rectangle and throwing it up. The server deals on these numbers
-- (AbilityService/Kinds/GhostAxe) and the clients draw them (AbilityController/Kinds/GhostAxe). No engine object at
-- load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local GhostAxeCore = {}

GhostAxeCore.Tune = table.freeze({
	-- It appears at START of its full size and cannot be brought down in its first MIN_SECONDS. It grows in JUMPS
	-- jumps, evenly through the time it grows, the last one to full size: never smoothly. It stands at full size for
	-- FULL_HOLD before it comes down by itself, so the last jump is seen.
	START = 0.3,
	MIN_SECONDS = 0.12,
	JUMPS = 3,
	FULL_HOLD = 0.24,
	-- The rectangle starts FROM studs ahead of the caster's feet (times their size).
	FROM = 2.5,
	-- The blow lands SLAM_SECONDS after the word (the axe coming down). FULL_HOLD after its last jump the caster's
	-- client sends the word itself, with its own aim; the server waits LATE more for it before bringing the axe down
	-- the way the body faces.
	SLAM_SECONDS = 0.26,
	LATE = 0.35,
	-- Dealt GRACE past what is drawn (a player's area blow never falls short of its picture), on the caster's floor.
	GRACE = 1.5,
	HEIGHT = 8,
	-- An axe brought down as it appears deals EARLY of its blow, rising to all of it at full size.
	EARLY = 0.4,
	-- Survivors are thrown up (studs a second, the smallest axe and the full one) and SHOVE studs along the blow.
	TOSS_MIN = 34,
	TOSS_MOST = 56,
	SHOVE = 3,
})
local Tune = GhostAxeCore.Tune

-- How long an axe takes to grow for a caster `size` times their own body: twice as big, twice as fast.
function GhostAxeCore.GrowSeconds(ability: TData.TAbility, size: number): number
	return ability.Duration / size
end

-- How many of its jumps an axe has made `age` seconds after it rose.
function GhostAxeCore.Jumps(age: number, growSeconds: number): number
	return math.clamp(math.floor(age / growSeconds * Tune.JUMPS + 1e-4), 0, Tune.JUMPS)
end

-- How grown an axe is `age` seconds after it rose (0 as it appears, 1 at full size): a step a jump.
function GhostAxeCore.Growth(age: number, growSeconds: number): number
	return GhostAxeCore.Jumps(age, growSeconds) / Tune.JUMPS
end

-- How long after it rose an axe that grows for `growSeconds` comes down by itself.
function GhostAxeCore.FullSeconds(growSeconds: number): number
	return growSeconds + Tune.FULL_HOLD
end

-- An axe's size at `growth`, as a share of its full size.
function GhostAxeCore.Share(growth: number): number
	return Tune.START + (1 - Tune.START) * growth
end

-- The rectangle under an axe at `growth` for a caster `size` times their own body: how far ahead of the feet it
-- starts, its length and its half width.
function GhostAxeCore.Rect(ability: TData.TAbility, size: number, growth: number): (number, number, number)
	local share = GhostAxeCore.Share(growth) * size
	return Tune.FROM * size, ability.Range * share, ability.Radius * share
end

function GhostAxeCore.Damage(ability: TData.TAbility, growth: number): number
	return (ability.Damage or 0) * (Tune.EARLY + (1 - Tune.EARLY) * growth)
end

function GhostAxeCore.Toss(growth: number): number
	return Tune.TOSS_MIN + (Tune.TOSS_MOST - Tune.TOSS_MIN) * growth
end

-- Whether a body `radius` wide at (dx, dz) from the caster's feet is under a rectangle along the flat unit way
-- (wayX, wayZ), padded by `pad`.
function GhostAxeCore.IsUnder(
	dx: number,
	dz: number,
	radius: number,
	wayX: number,
	wayZ: number,
	from: number,
	length: number,
	halfWidth: number,
	pad: number
): boolean
	local along = dx * wayX + dz * wayZ
	if along < from - pad - radius or along > from + length + pad + radius then return false end
	return math.abs(dz * wayX - dx * wayZ) <= halfWidth + pad + radius
end

return GhostAxeCore
