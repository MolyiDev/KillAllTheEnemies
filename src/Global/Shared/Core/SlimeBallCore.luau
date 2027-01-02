-- The Slime Ball's numbers, for both sides: how many times it splits, how big, quick and hard each generation is, and
-- the way it flies. The server deals a landing on the beat Seconds gives it, and every client draws the ball there on the
-- same beat (Client/Utils/slimeBallFx).
local SlimeBallCore = {}

-- By generation: 1 ball, then 2, 4 and 8. Tall: studs, as drawn (big: over a crowd, from its thrower's eyes). Damage: of the ability's. Splat: of
-- its Radius. Each is a clear step under the last, or the eight would read as more of the same.
SlimeBallCore.GENERATIONS = table.freeze({
	table.freeze({ Tall = 5, Damage = 1, Splat = 1 }),
	table.freeze({ Tall = 3.65, Damage = 0.75, Splat = 0.9 }),
	table.freeze({ Tall = 2.65, Damage = 0.6, Splat = 0.8 }),
	table.freeze({ Tall = 1.75, Damage = 0.5, Splat = 0.75 }),
})
SlimeBallCore.LAST = #SlimeBallCore.GENERATIONS

SlimeBallCore.Tune = table.freeze({
	-- The throw: this fast, between these.
	THROW_SPEED = 62,
	THROW_SECONDS = NumberRange.new(0.28, 0.85),
	-- A hop from one body to the next, by generation, and what each stud of it adds.
	HOP_SECONDS = table.freeze({ 0, 0.64, 0.56, 0.5 }),
	HOP_STUD_SECONDS = 0.007,
	-- The last ones come down one after another, all of a throw's within CHAIN seconds, the first CHAIN_WAITS after a hop
	-- of its own (its brothers are still to be born), none in under CHAIN_LEAST.
	CHAIN = 0.35,
	CHAIN_WAITS = 0.08,
	CHAIN_LEAST = 0.36,
	-- No two of a brood land on one frame: each hop is this much longer or shorter.
	HOP_SPREAD = 0.1,
	-- A hop as it is seen, in shares of its seconds: thrown up off the body still one (to RISES), drawn out and pinched in two
	-- at the top (to PARTS), the two hanging there looking at each other (to LEAVES), then down onto their own.
	RISES = 0.26,
	PARTS = 0.46,
	LEAVES = 0.64,
	-- How far over the body that top is, by generation of what was born there.
	HIGH = table.freeze({ 0, 8.5, 8, 7.5 }),
	-- How far a half looks for its next monster.
	SEEK = 26,
	-- What a body is worth less for, in studs of distance: each ball already on its way to it (never picked while another
	-- is free), having been hit by this throw before, and lying the way the other half goes.
	TAKEN = 1000,
	HIT = 9,
	SAME_WAY = 10,
	-- The nearest few are looked at for a wall in between.
	CHECKS = 4,
	-- One whose monster is gone turns to another with at least this long left to fly there.
	TURN_LEAST = 0.2,
	-- With no monster near, it sits on the floor looking round this long, then pops; how often it looks.
	WAIT_SECONDS = 1.4,
	LOOK_SECONDS = 0.12,
	-- How far the halves of one that met the floor go, and how far under a spot the floor is looked for.
	FLOOR_HOP = 7,
	-- A splat reaches bodies this far over or under it, and moves them this far off.
	HEIGHT = 7,
	SHOVE = 1.6,
	-- Thrown by a Giant Slime (Empower): this many at once, this far apart when nobody is there to go for.
	PAIR = 2,
	PAIR_APART = 5,
})

local Tune = SlimeBallCore.Tune

-- How long a throw over `studs` flies.
function SlimeBallCore.ThrowSeconds(studs: number): number
	return math.clamp(studs / Tune.THROW_SPEED, Tune.THROW_SECONDS.Min, Tune.THROW_SECONDS.Max)
end

-- How long a ball of `generation` takes over a hop of `studs`; `roll` (0 to 1) makes each its own.
function SlimeBallCore.HopSeconds(generation: number, studs: number, roll: number): number
	local seconds = Tune.HOP_SECONDS[generation] + studs * Tune.HOP_STUD_SECONDS
	return seconds * (1 + (roll * 2 - 1) * Tune.HOP_SPREAD)
end

return table.freeze(SlimeBallCore)
