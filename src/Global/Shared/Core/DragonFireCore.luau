-- The Dragon's fire as both sides reckon with it: the breath's cone (what is drawn is what is dealt), the fire on the
-- floor, and the tornado's funnel with the bodies going up it. Pure numbers: the server's Fires and kinds deal by them,
-- the clients' dragonFireFx and fireTornadoFx draw by them.
local DragonFireCore = {}

local FLAT = Vector3.new(1, 0, 1)

local Breath = table.freeze({
	-- Seconds between two blows of a breath.
	TICK = 0.2,
	-- It leaves from here over the caster's root, this far ahead of it: between the chest and the mouth, under the eye.
	SOURCE_UP = 0.7,
	SOURCE_AHEAD = 1.3,
	-- How wide the flame is as it leaves, and how far over the floor its middle comes down at its reach.
	NEAR_WIDTH = 2.2,
	END_UP = 4,
	-- The floor at its reach counts no further than this over or under the caster's own.
	FLOOR_STEP = 9,
	-- Over and under its middle it reaches this share of its half width, and this much more.
	TALL_SHARE = 0.75,
	TALL_MORE = 2,
	-- How fast it follows the camera (degrees a second), and how often the caster's client says where it looks.
	TURN_DEG = 420,
	STEERS_PER_SECOND = 15,
	-- The fire it leaves lies at these shares of its reach.
	FLOOR_AT = table.freeze({ 0.36, 0.64, 0.92 }) :: { number },
	-- Its floor burns this long, hurting for this share of a blow's damage each second.
	FLOOR_SECONDS = 4.5,
	FLOOR_SHARE = 0.9,
	-- What it reaches walks at this share of its speed for a moment: pressed back, never held.
	SLOW_SHARE = 0.45,
	SLOW_SECONDS = 0.45,
	-- The chest fills for this long before the flame comes out of it.
	DRAW_IN = 0.1,
	-- A blow runs down the flame in BANDS, the last of them this long after the first: bodies catch and fall down the line.
	-- It hurts by NEAR_BLOW at the mouth and FAR_BLOW at its end.
	BANDS = 6,
	FRONT_SECONDS = 0.17,
	NEAR_BLOW = 1.25,
	FAR_BLOW = 0.8,
	-- Each blow shoves what stands in its first PUSH_SHARE back this many studs at the mouth, less further out.
	PUSH_STUDS = 1.1,
	PUSH_SHARE = 0.65,
})
DragonFireCore.Breath = Breath

local Tornado = table.freeze({
	-- The two wing beats that spin it up, before it goes.
	SPIN_UP = 0.5,
	-- Where it is born, ahead of its caster, and how fast it goes after what it hunts.
	BORN_AHEAD = 11,
	-- The same for one standing as a dragon (Dragon Form): clear of its head, between its wings.
	BORN_AHEAD_DRAGON = 21,
	SPEED = 22,
	-- Its funnel: as wide at the foot as FOOT of its Radius, its Radius at MIDDLE of its height, TOP of it at the top;
	-- HEIGHT times its Radius tall, never over HEIGHT_MOST studs.
	FOOT = 0.42,
	TOP = 1.45,
	HEIGHT = 2.5,
	HEIGHT_MOST = 34,
	-- Each burning patch it drinks makes it this much bigger, up to MOST times itself, and lets it go on this much
	-- longer, up to SECONDS_MOST in all.
	GROW = 0.1,
	MOST = 2.1,
	SECONDS_A_FIRE = 0.12,
	SECONDS_MOST = 2,
	-- A body it lifts goes up for LIFT seconds, TURNS_PER_SECOND round, at ORBIT of the funnel's width there, then flies
	-- to the floor in THROW seconds.
	LIFT = 1.25,
	TURNS_PER_SECOND = 1.15,
	ORBIT = 0.78,
	THROW = 0.6,
	THROW_RISE = 5,
	-- As many bodies as are up at once (each is drawn by its own hand on every client); the rest burn on the floor.
	LIFTED_MOST = 26,
	-- A body over this tall or this wide (half) is too heavy to lift: it burns where it stands.
	HEAVY_TALL = 9,
	HEAVY_HALF = 3,
	-- Over, it falls in on itself this long before it blows.
	COLLAPSE = 0.26,
	-- It moves a wire's word this often a second.
	SYNCS_PER_SECOND = 10,
})
DragonFireCore.Tornado = Tornado

-- Where a flame leaves a body whose root is at `root`, looking along the flat unit `way`.
function DragonFireCore.SourceOf(root: Vector3, way: Vector3): Vector3
	return root + Vector3.yAxis * Breath.SOURCE_UP + way * Breath.SOURCE_AHEAD
end

-- The way (a unit) a flame from `from` goes along the flat unit `flat`, coming down to the floor at its `reach`:
-- `floorY` is the floor's height there (nil: none), `feetY` the caster's own floor.
function DragonFireCore.WayOf(from: Vector3, flat: Vector3, reach: number, floorY: number?, feetY: number): Vector3
	local y = math.clamp(floorY or feetY, feetY - Breath.FLOOR_STEP, feetY + Breath.FLOOR_STEP)
	return Vector3.new(flat.X * reach, y + Breath.END_UP - from.Y, flat.Z * reach).Unit
end

-- How far the flame reaches to either side `along` it.
function DragonFireCore.HalfWidth(along: number, reach: number, width: number): number
	local near = Breath.NEAR_WIDTH / 2
	return near + (width / 2 - near) * math.clamp(along / reach, 0, 1)
end

-- Whether a flame from `from` along `way` reaches a body with its feet at `feet`, `height` tall and `half` wide.
function DragonFireCore.IsInBreath(
	from: Vector3,
	way: Vector3,
	reach: number,
	width: number,
	feet: Vector3,
	height: number,
	half: number
): boolean
	local flat = way * FLAT
	local length = flat.Magnitude
	if length < 1e-3 then return false end
	flat /= length
	local offset = feet - from
	local along = offset.X * flat.X + offset.Z * flat.Z
	if along < -half or along > reach + half then return false end
	local reachHalf = DragonFireCore.HalfWidth(along, reach, width)
	if math.abs(offset.Z * flat.X - offset.X * flat.Z) > reachHalf + half then return false end
	local middle = from.Y + way.Y / length * along
	local tall = reachHalf * Breath.TALL_SHARE + Breath.TALL_MORE
	return feet.Y <= middle + tall and feet.Y + height >= middle - tall
end

-- The flat unit `way` turned toward the flat unit `wanted`, at most `degrees`.
function DragonFireCore.Turned(way: Vector3, wanted: Vector3, degrees: number): Vector3
	local turn = math.atan2(way.X * wanted.Z - way.Z * wanted.X, way.X * wanted.X + way.Z * wanted.Z)
	local step = math.sign(turn) * math.min(math.abs(turn), math.rad(degrees))
	local cos, sin = math.cos(step), math.sin(step)
	return Vector3.new(way.X * cos - way.Z * sin, 0, way.X * sin + way.Z * cos).Unit
end

-- A tornado's height at `radius`.
function DragonFireCore.HeightOf(radius: number): number
	return math.min(radius * Tornado.HEIGHT, Tornado.HEIGHT_MOST)
end

-- How wide its funnel is (from its middle) at `share` of its height: a foot, a waist that opens, a wide mouth.
function DragonFireCore.FunnelAt(radius: number, share: number): number
	return radius * (Tornado.FOOT + (Tornado.TOP - Tornado.FOOT) * share ^ 1.25)
end

-- Where a body lifted `age` seconds ago goes round a tornado of `radius` whose foot is at `at`, from the angle it was
-- taken at: its feet.
function DragonFireCore.LiftedAt(at: Vector3, radius: number, angle: number, age: number): Vector3
	local share = math.clamp(age / Tornado.LIFT, 0, 1)
	-- Slow off the floor, then borne up.
	local rise = share * share * (3 - 2 * share)
	local out = DragonFireCore.FunnelAt(radius, rise) * Tornado.ORBIT
	local turned = angle + age * Tornado.TURNS_PER_SECOND * 2 * math.pi * (0.55 + 0.45 * share)
	local up = DragonFireCore.HeightOf(radius) * 0.86 * rise
	return at + Vector3.new(math.cos(turned) * out, up, math.sin(turned) * out)
end

return table.freeze(DragonFireCore)
