-- The Giant Slime as both sides keep it (PlanAbilities.md, Slime): how it drops, hops and grows, what it covers and how
-- it bursts. The server swallows and bursts on these numbers (AbilityService/Kinds/GiantSlime); the caster's own client
-- runs the body on them and every client draws it (AbilityController/Kinds/GiantSlime). No engine object at load.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TData = require(ReplicatedStorage.Types.TData)

local GiantSlimeCore = {}

GiantSlimeCore.Tune = table.freeze({
	-- It is out of the sky onto its caster in FALL_SECONDS, from FALL_FROM studs up (or from the roof, under one): low and
	-- slow enough that its face is seen coming.
	FALL_SECONDS = 0.95,
	FALL_FROM = 58,
	-- Its reach (studs from its middle to its skin at the hem) starts at the ability's Radius and grows by GROW of it: half
	-- of that by GROW_COUNT bodies swallowed, each worth less than the last.
	-- A landing in a crowd takes 20 at once: were half of it theirs, nothing would be left to grow by in the ride.
	GROW = 1.6,
	GROW_COUNT = 50,
	-- And never past this many times its first.
	GROW_MOST = 1.9,
	-- The model at its own size reaches this far, and stands this tall without its curl.
	MODEL_REACH = 7.2,
	MODEL_HEIGHT = 11,
	-- Walls and a low roof make it smaller, never under LEAST: it squeezes to SQUEEZE times half the room between two walls,
	-- and lies down to LOWEST of its height under a roof.
	LEAST = 4,
	SQUEEZE = 1.2,
	LOWEST = 0.62,
	-- In the shooting range it is this share of its size: the hall is a room.
	RANGE_SHARE = 0.72,
	-- The most its size moves in a second.
	SIZE_SPEED = 9,
	-- One hop at a reach of HOP_REACH takes HOP_SECONDS and goes HOP_HEIGHT up, a bigger one slower and higher; HOP_GROUND
	-- of it is spent on the floor. It dips to HOP_DIP of its pace there.
	HOP_REACH = 9,
	HOP_SECONDS = 0.66,
	HOP_HEIGHT = 3.4,
	HOP_GROUND = 0.36,
	HOP_DIP = 0.68,
	-- It turns onto the way it is steered at TURN_DEG a second.
	TURN_DEG = 170,
	-- Its caster floats this share of its reach over where they would stand.
	FLOAT = 0.3,
	-- A body whose middle is within REACH_IN of its reach is swallowed, on its floor (FLOOR).
	REACH_IN = 0.92,
	FLOOR = 7,
	-- A body taller than this or this wide (half) is too big to swallow: struck for BUMP_SHARE of the Damage, at most every
	-- BUMP_SECONDS, shoved BUMP_SHOVE studs, and the slime bounces off it for BOUNCE_SECONDS.
	BIG_TALL = 9.5,
	BIG_WIDE = 2.6,
	BUMP_SHARE = 0.6,
	BUMP_SECONDS = 0.7,
	BUMP_SHOVE = 9,
	BOUNCE_SECONDS = 0.42,
	-- A swallowed body takes DIGEST_SHARE of the Damage first DIGEST_FROM seconds after it was, and every DIGEST_EVERY more.
	DIGEST_FROM = 1.5,
	DIGEST_EVERY = 0.8,
	DIGEST_SHARE = 0.75,
	-- The most it holds at once, the most seen inside (two see-through skins over more is mud), and how long a gulp takes.
	BELLY_MOST = 60,
	SEEN_MOST = 4,
	GULP_SECONDS = 0.46,
	-- Its landing on the crowd: what it does not come down on, out to LAND_PAST more, takes LAND_SHARE of the Damage and is
	-- thrown LAND_TOSS up and LAND_SHOVE out.
	LAND_PAST = 7,
	LAND_SHARE = 0.6,
	LAND_TOSS = 34,
	LAND_SHOVE = 7,
	-- Pressed again it bursts early, never sooner than this after it landed. It swells for SWELL_SECONDS first.
	RECAST_AFTER = 0.8,
	SWELL_SECONDS = 0.95,
	-- The burst is told this long before it is dealt, so the swallowed are out of the jelly on every screen when they fall.
	BURST_LEAD = 0.08,
	-- It hits FULL_BONUS harder for each body swallowed, FULL_MOST at most; survivors are thrown up and out.
	FULL_BONUS = 0.02,
	FULL_MOST = 0.6,
	BURST_TOSS = 50,
	BURST_SHOVE = 12,
	-- The slimelings: LITTLE_LEAST and one more every LITTLE_EACH swallowed, LITTLE_MOST at most, each onto a body within
	-- HUNT_REACH at HUNT_SPEED studs a second (HUNT_LEAST to HUNT_MOST seconds on the way), LITTLE_STAGGER apart. It sits
	-- SIT_SECONDS on its head and pops: LITTLE_SHARE of the Damage within LITTLE_REACH.
	LITTLE_LEAST = 7,
	LITTLE_EACH = 4,
	LITTLE_MOST = 14,
	HUNT_REACH = 48,
	HUNT_SPEED = 30,
	HUNT_LEAST = 0.75,
	HUNT_MOST = 1.8,
	LITTLE_STAGGER = 0.045,
	SIT_SECONDS = 0.34,
	LITTLE_SHARE = 0.9,
	LITTLE_REACH = 4.5,
	-- Nobody hurts its caster inside, nor this long after it burst (they come down on their feet among what is left).
	AFTER_SHIELD = 1.25,
	-- What the Slime Ball grows by meanwhile (Empower).
	EMPOWERED_SIZE = 1.4,
})
local Tune = GiantSlimeCore.Tune

-- The reach it wants with `swallowed` bodies taken.
function GiantSlimeCore.Reach(radius: number, swallowed: number): number
	return radius * math.min(1 + Tune.GROW * (1 - 0.5 ^ (swallowed / Tune.GROW_COUNT)), Tune.GROW_MOST)
end

-- How full it looks: 0 to 1, by what it has grown.
function GiantSlimeCore.Full(swallowed: number): number
	return 1 - 0.5 ^ (swallowed / Tune.GROW_COUNT)
end

-- `reach` as the place lets it be: `room` the studs from wall to wall where it stands (math.huge in the open), `roof`
-- from its floor up.
function GiantSlimeCore.Fit(reach: number, room: number, roof: number): number
	local tall = Tune.MODEL_HEIGHT / Tune.MODEL_REACH * Tune.LOWEST
	return math.max(math.min(reach, room * 0.5 * Tune.SQUEEZE, roof / tall), math.min(reach, Tune.LEAST))
end

-- The seconds a hop of a slime of `reach` takes, and how high it goes.
function GiantSlimeCore.Hop(reach: number): (number, number)
	local size = math.sqrt(reach / Tune.HOP_REACH)
	return Tune.HOP_SECONDS * size, Tune.HOP_HEIGHT * size * size
end

-- At `phase` of a hop (0 it touches down, HOP_GROUND it leaves the floor, 1 it touches down again): how high it is, as a
-- share of the hop's, and how fast it goes, times its own speed (1 over a whole hop).
function GiantSlimeCore.HopAt(phase: number): (number, number)
	local ground = Tune.HOP_GROUND
	local mean = 1 - (1 - Tune.HOP_DIP) * ground * 2 / math.pi
	if phase < ground then return 0, (1 - (1 - Tune.HOP_DIP) * math.sin(math.pi * phase / ground)) / mean end
	local up = (phase - ground) / (1 - ground)
	return 4 * up * (1 - up), 1 / mean
end

-- How high its caster floats over where they would stand, in a slime of `reach` on the floor.
function GiantSlimeCore.Float(reach: number): number
	return reach * Tune.FLOAT
end

-- Where its mouth is over its floor, and how far ahead of its middle.
function GiantSlimeCore.Mouth(reach: number): (number, number)
	return reach * 0.42, reach * 1.02
end

function GiantSlimeCore.BurstReach(ability: TData.TAbility, reach: number): number
	return (ability.BlastRadius or 0) + math.max(reach - ability.Radius, 0)
end

function GiantSlimeCore.BurstScale(swallowed: number): number
	return 1 + math.min(swallowed * Tune.FULL_BONUS, Tune.FULL_MOST)
end

function GiantSlimeCore.Littles(swallowed: number): number
	return math.min(Tune.LITTLE_LEAST + swallowed // Tune.LITTLE_EACH, Tune.LITTLE_MOST)
end

return GiantSlimeCore
