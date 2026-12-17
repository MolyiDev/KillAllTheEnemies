-- Bull Rush as it is seen (minotaurFx's kit, VFX.md 66): the ribbons off the horns, the arrow on the floor ahead as
-- wide as the heap (its bow wave) with the floor ploughed aside at its corners, the floor torn up behind the charge
-- with the hooves' prints glowing in it, and embers off the body, each body taken onto the horns, the skid as it
-- brakes, and its end: the heap's blow on the floor where it lands with the roar's shockwave round the charger, or the
-- slam where a wall or a boss stopped it. The bodies of the heap are the kind's (Bodies.Drive); where each rides is
-- HeapFrame's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local minotaurFx = require(script.Parent.minotaurFx)
local paintedShapes = require(script.Parent.paintedShapes)
local BullRushCore = require(ReplicatedStorage.GlobalShared.Core.BullRushCore)

local bullRushFx = {}

-- Called as a charge's end lands (the heap's blow and the roar, or the slam): its caster, the middle of the shockwave
-- on the floor, how far it reaches, and whether it was a slam.
bullRushFx.OnLanded = nil :: ((casterId: number, at: Vector3, radius: number, isSlam: boolean) -> ())?

local RushTune = BullRushCore.Tune
local UP = Vector3.yAxis

local Tune = table.freeze({
	-- A body taken every few frames: its pixels split between the hue and its deep third, never more of them.
	GORE = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 5),
		Sparks = NumberRange.new(5, 8),
		Pixels = NumberRange.new(2, 3),
		Shade = NumberRange.new(1, 2),
	},
	DUST = { Puffs = NumberRange.new(3, 5), Chips = NumberRange.new(4, 6), Heat = NumberRange.new(1, 1) },
	SKID = { Puffs = NumberRange.new(4, 6), Chips = NumberRange.new(4, 7), Heat = NumberRange.new(1, 1) },
	PLOUGH = { Dust = NumberRange.new(1, 2), Pixels = NumberRange.new(1, 2), Embers = NumberRange.new(0, 1) },
	ROAR = {
		Breath = NumberRange.new(14, 18),
		Steam = NumberRange.new(5, 7),
		Shade = NumberRange.new(4, 6),
		Flecks = NumberRange.new(8, 12),
	},
	ROAR_KICK = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(1, 2),
		Puffs = NumberRange.new(7, 9),
		Chips = NumberRange.new(6, 9),
		Sparks = NumberRange.new(8, 12),
		Scorch = NumberRange.new(1, 1),
		Shade = NumberRange.new(4, 6),
	},
	WALL = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(1, 2),
		Bars = NumberRange.new(10, 14),
		Sparks = NumberRange.new(16, 22),
		Pixels = NumberRange.new(8, 11),
		Shade = NumberRange.new(4, 6),
		Chips = NumberRange.new(10, 14),
		Puffs = NumberRange.new(6, 8),
	},
	-- The floor is torn up every DUST_EVERY studs of the charge; embers and flames stream off the body at these rates
	-- a second.
	DUST_EVERY = 2,
	-- The hooves' prints: a glowing square PRINT_SIZE across (times the body's size), HOOF_APART either side of the
	-- charge's middle in turn, one every PRINT_EVERY studs.
	HOOF_APART = 0.6,
	PRINT_SIZE = 0.75,
	PRINT_EVERY = 1.5,
	EMBER_RATE = 26,
	FLAME_RATE = 34,
	-- The horns run red hot, with the game's own ribbon off each tip (HORN_ROOT to HORN_TIP in the head's space,
	-- mirrored for the left; times the body's size). No flame is modelled on the body: refused twice (2026-12-16).
	-- Measured off the horn's mesh: the game's own (1.05, 1.25, -0.75) is a quarter of a stud beside the tip.
	HORN_ROOT = Vector3.new(1.37, 1.21, -0.69),
	HORN_TIP = Vector3.new(1.3, 1.33, -0.84),
	-- The furrow: every FURROW_EVERY studs a slab of the floor heaved up either side of the lane (FURROW_OUT past the
	-- heap's edge), tipped in toward it, standing FURROW_HOLD; every other gap a spike SPIKE_TALL studs tall leaning
	-- out and back, and where the hooves land a square print.
	FURROW_EVERY = 5.2,
	FURROW_OUT = 0.9,
	FURROW_HOLD = 0.5,
	FURROW_TILT = 44,
	FURROW_WIDE = NumberRange.new(2.1, 2.7),
	-- The smoke is thrown FURROW_SMOKE_UP over the floor, off the slabs' outer side and behind where they come up: off the
	-- floor itself the slabs stood in front of nearly all of it (the user's, 2026-12-17: "almost non-existant").
	FURROW_SMOKE = { Dust = NumberRange.new(2, 3), Pixels = NumberRange.new(2, 3), Embers = NumberRange.new(1, 2) },
	FURROW_SMOKE_UP = 1.3,
	FURROW_SMOKE_OUT = 1.1,
	FURROW_SMOKE_BACK = 1.5,
	SPIKE_TALL = NumberRange.new(3, 5),
	SPIKE_LEAN = 32,
	-- A body taken: this many painted shards and cubes of fire thrown on off the horns.
	GORE_SHARDS = 2,
	GORE_CUBES = 2,
	-- The roar: its shockwave is a wave of spikes rolling out round the charger in rings (how far out of its reach, how
	-- many, how tall, times the body's size), each down again as the next comes up; and tongues of fire out of the mouth.
	ROAR_RINGS = { { 0.42, 8, 6 }, { 0.68, 12, 5.2 }, { 0.9, 16, 3.6 } },
	ROAR_LEAN = 36,
	ROAR_RIPPLE = 46,
	ROAR_HOLD = 0.16,
	-- The slam against a wall: a crown of spikes out of its face (each ring: how far out, how many, how long, the lean off
	-- straight out of the wall) and a ring of its own slabs knocked loose round them. The crown opens along the wall and
	-- round the body: the player's camera is a dozen studs straight back, and a ring leaning 15 stood in its lens, a
	-- giant's through his head. A body `size` times as big has spikes only WALL_GROW of that longer.
	WALL_SPIKES = { { 3.2, 6, 9, 56 }, { 4.8, 7, 7, 68 } },
	WALL_GROW = 0.35,
	SLAM_CLEAR = 2.9,
	WALL_SLABS = 8,
	WALL_RING = 6.6,
	WALL_HOLD = 0.8,
	EMBER_BOX = Vector3.new(2.4, 2.6, 1.6),
	-- The arrow: two lines on the floor from WEDGE_AHEAD in front of the horns (times the body's size) back to the
	-- heap's edges WEDGE_BACK behind that, WEDGE_SEGMENTS Beams a side, a hot line over a red heat; it fades in over
	-- WEDGE_IN and out over WEDGE_OUT. The user liked it as it is (2026-12-05): kept when the rest went to pixels.
	WEDGE_AHEAD = 6.5,
	WEDGE_BACK = 7,
	WEDGE_SEGMENTS = 1,
	WEDGE_WIDTH = 0.5,
	WEDGE_GLOW = 2.6,
	WEDGE_IN = 0.12,
	WEDGE_OUT = 0.25,
	-- The floor thrown aside off the heap's two front corners (PLOUGH_AHEAD in front of the horns, times the body's
	-- size) every PLOUGH_EVERY studs, out and up at PLOUGH_UP.
	PLOUGH_AHEAD = 4,
	PLOUGH_EVERY = 1.2,
	PLOUGH_UP = 0.45,
	-- A body of the heap leans back off the horns LEAN (radians, the floor's layer), the ones piled on it LEAN_PILED,
	-- each jostling JOSTLE radians and JOSTLE_RISE studs at JOSTLE_RATE a second out of step with the rest.
	LEAN = 0.5,
	LEAN_PILED = 1.15,
	JOSTLE = 0.16,
	JOSTLE_RISE = 0.25,
	JOSTLE_RATE = 17,
	-- The dump's blow: drawn out to the clump's radius and DUMP_REACH (BullRushCore's), its crater CRATER of that out,
	-- of rock CRATER_SIZE big, standing CRATER_HOLD.
	CRATER = 0.85,
	CRATER_SIZE = 0.7,
	CRATER_HOLD = 1.1,
	BRICKS = NumberRange.new(12, 16),
	-- Both ends' craters burn on this long, cracked in this many rows of glowing squares.
	SMOULDER = 1.6,
	CRACKS = 7,
	SLAM_CRACKS = 7,
	-- Braking, the floor is torn up ahead of the hooves every SKID_EVERY studs, thrown on along the charge.
	SKID_EVERY = 1.6,
	SKID_AHEAD = 1.2,
	-- The roar: its shockwave is the server's reach; a second, thinner ring follows ROAR_ECHO seconds later at
	-- ROAR_ECHO_SHARE of it, the breath leaves the mouth MOUTH off the head's middle (times the body's size) along the
	-- way the body faces, tipped ROAR_UP up, and the floor is kicked out from under the hooves.
	ROAR_ECHO = 0.09,
	ROAR_ECHO_SHARE = 0.62,
	ROAR_UP = 0.35,
	MOUTH = Vector3.new(0, -0.1, -0.7),
	-- The slam: a blow as wide as the server's reach whose crater stands only on the charger's side (none within
	-- SLAM_OPEN of its radius of the point straight through the wall), the wall's own burst WALL_UP over the floor
	-- thrown back off it, and SLAM_BRICKS of the floor thrown back within SLAM_FAN degrees either side.
	SLAM_CRATER = 0.6,
	SLAM_CRATER_SIZE = 0.65,
	SLAM_HOLD = 1.3,
	SLAM_OPEN = 1.1,
	SLAM_BRICKS = NumberRange.new(14, 18),
	SLAM_FAN = 65,
	WALL_UP = 3,
})

-- One charge as it is drawn: its caster's root and how big they are, its heap's half width, the flat way it runs
-- and its feet on the floor (both as last worked out), how far it has run since the floor was last torn up, and when
-- it ended (os.clock, nil while it runs).
type TRun = {
	Root: BasePart,
	Head: BasePart?,
	IsBraking: boolean,
	Size: number,
	HalfWidth: number,
	Way: Vector3,
	Feet: Vector3,
	Since: number,
	Ploughed: number,
	PrintFrom: Vector3,
	Hoof: number,
	StartAt: number,
	EndedAt: number?,
	-- Its trails (one a TRAILS a side), the flat way they stream from and how long each is drawn.
	Ribbons: { minotaurFx.TRibbon },
	Torso: BasePart?,
	Furrowed: number,
	Furrows: number,
	Embers: minotaurFx.TRider?,
	Wedge: { minotaurFx.TRow },
	Glow: { minotaurFx.TRow },
	-- How clear the arrow was last painted: it is painted again only when that changes.
	Painted: number,
}

local runs: { [number]: TRun } = {}
-- A charge's end still to land: the os.clock it does, the heap's blow (nil with nothing to land), and its shockwave:
-- the roar's round `Root` (where the charger has skidded to by then) or the slam's at `At`, thrown back off the wall
-- along `Back`.
type TEnd = {
	CasterId: number,
	LandsAt: number,
	Blow: minotaurFx.TBlow?,
	Radius: number,
	IsSlam: boolean,
	At: Vector3,
	Back: Vector3,
	Root: BasePart?,
	Head: BasePart?,
	Size: number,
}

local dumps: { TEnd } = {}
-- The roars' second rings still to go out: the os.clock, where and how far.
local echoes: { { At: number, Where: Vector3, Radius: number } } = {}
local random = Random.new()

local function feetUnder(root: BasePart): Vector3
	local floor = minotaurFx.Floor(root.Position)
	return floor
end

-- A charge by character `casterId` begins: `root` and `head` are their body's, `size` how many times their own body
-- they are, `way` the flat unit way they set off.
function bullRushFx.Start(
	casterId: number,
	root: BasePart,
	head: BasePart?,
	torso: BasePart?,
	way: Vector3,
	halfWidth: number,
	size: number
)
	bullRushFx.Drop(casterId)
	local ribbons = {}
	if head then
		for side = -1, 1, 2 do
			local mirror = Vector3.new(side, 1, 1) * size
			local ribbon = minotaurFx.Ribbon(head, Tune.HORN_ROOT * mirror, Tune.HORN_TIP * mirror)
			if not ribbon then continue end
			minotaurFx.Lit(ribbon, true)
			ribbons[#ribbons + 1] = ribbon
		end
	end
	if head then minotaurFx.HeatHorns(head, true, "Rush") end

	local wedge, glow = {}, {}
	for index = 1, 2 do
		local line = minotaurFx.TakeRow("Wedge", Tune.WEDGE_SEGMENTS)
		local heat = minotaurFx.TakeRow("WedgeGlow", Tune.WEDGE_SEGMENTS)
		if not line or not heat then
			minotaurFx.GiveRow("Wedge", line)
			minotaurFx.GiveRow("WedgeGlow", heat)
			break
		end
		wedge[index], glow[index] = line, heat
	end

	runs[casterId] = {
		Root = root,
		Head = head,
		IsBraking = false,
		Size = size,
		HalfWidth = halfWidth,
		Way = way,
		Feet = feetUnder(root),
		Since = Tune.DUST_EVERY,
		Ploughed = 0,
		PrintFrom = feetUnder(root),
		Hoof = 1,
		StartAt = os.clock(),
		EndedAt = nil,
		Ribbons = ribbons,
		Torso = torso,
		Furrowed = 0,
		Furrows = 0,
		Embers = if torso then minotaurFx.Ride("RushEmbers", torso, Tune.EMBER_BOX * size, CFrame.identity) else nil,
		Wedge = wedge,
		Glow = glow,
		Painted = -1,
	}
end

-- The charge's feet on the floor and the flat way it runs, as last drawn; nil when `casterId` has none.
function bullRushFx.Frame(casterId: number): (Vector3?, Vector3?)
	local run = runs[casterId]
	if not run then return nil, nil end
	return run.Feet, run.Way
end

-- Where body number `index` of the heap is drawn: ahead of the charger's `feet` along `way`, piled, leaning back off
-- the horns and jostling. A ground frame, as EnemiesController draws one (the body faces its own +Z, back at the
-- charger).
function bullRushFx.HeapFrame(
	index: number,
	feet: Vector3,
	way: Vector3,
	halfWidth: number,
	size: number,
	clock: number
): CFrame
	local ahead, across, layer = BullRushCore.Slot(index, halfWidth, size)
	local side = Vector3.new(-way.Z, 0, way.X)
	local phase = clock * Tune.JOSTLE_RATE + index * 2.4
	local rise = layer * RushTune.LAYER_RISE + math.abs(math.sin(phase)) * Tune.JOSTLE_RISE
	local at = feet + way * ahead + side * across + UP * rise
	local lean = (if layer > 0 then Tune.LEAN_PILED else Tune.LEAN) + math.sin(phase * 0.7) * Tune.JOSTLE
	return CFrame.fromMatrix(at, UP:Cross(-way), UP, -way)
		* CFrame.Angles(-lean, 0, math.sin(phase * 1.3 + index) * Tune.JOSTLE)
end

-- A body was taken onto the horns `at` (its chest), along the charge's `way`.
function bullRushFx.Gore(at: Vector3, way: Vector3)
	minotaurFx.Burst("Gore", Tune.GORE, at, way)
	for _ = 1, Tune.GORE_SHARDS do
		local side = Vector3.new(-way.Z, 0, way.X) * random:NextNumber(-1, 1)
		paintedShapes.Fling(
			minotaurFx.Shapes,
			minotaurFx.Shape("Spike5"),
			at,
			way * random:NextNumber(40, 56) + side * 22 + UP * random:NextNumber(12, 30),
			random:NextNumber(0.8, 1.25),
			random:NextNumber(0.35, 0.5)
		)
	end
	minotaurFx.Cubes(at, Tune.GORE_CUBES, NumberRange.new(34, 52), NumberRange.new(14, 30), 0.7, way, 50)
end

-- The charge `casterId` runs is braking: the hooves dig in.
function bullRushFx.Brake(casterId: number)
	local run = runs[casterId]
	if run and not run.EndedAt then run.IsBraking = true end
end

-- The blow of a heap of `held` dumped at `clump` (minotaurFx.TBlow): what End lands, and the floor it breaks for a
-- scene drawing that alone (minotaurFx.BreakFloor).
function bullRushFx.DumpBlow(clump: Vector3, held: number): minotaurFx.TBlow
	local reach = BullRushCore.ClumpRadius(held) + RushTune.DUMP_REACH
	return {
		At = clump,
		Radius = reach,
		Crater = reach * Tune.CRATER,
		CraterSize = Tune.CRATER_SIZE,
		Hold = Tune.CRATER_HOLD,
		Bricks = random:NextInteger(Tune.BRICKS.Min, Tune.BRICKS.Max),
		Smoulder = Tune.SMOULDER,
		Cracks = Tune.CRACKS,
	}
end

-- The charge is over: its ribbons, embers and bow wave go out, and `after` seconds from now its end lands: the heap's
-- blow at `clump` (its reach by how many it holds: `held`) and a shockwave `radius` out, the roar's round the charger
-- or (`isSlam`: stopped by a wall or a boss) the slam's at `shockAt`, the charge having run along `way`.
function bullRushFx.End(
	casterId: number,
	clump: Vector3,
	held: number,
	after: number,
	isSlam: boolean,
	shockAt: Vector3,
	radius: number,
	way: Vector3
)
	local run = runs[casterId]
	if run and not run.EndedAt then
		run.EndedAt = os.clock()
		local embers = run.Embers
		if embers then minotaurFx.Unride(embers, 1) end
		run.Embers = nil
	end
	if radius <= 0 then return end

	local blow: minotaurFx.TBlow? = nil
	if isSlam then
		blow = {
			At = shockAt,
			Radius = radius,
			Crater = radius * Tune.SLAM_CRATER,
			CraterSize = Tune.SLAM_CRATER_SIZE,
			Hold = Tune.SLAM_HOLD,
			-- None of its spikes stands in the body that slammed, or between it and the player's camera.
			Clear = Tune.SLAM_CLEAR * (if run then run.Size else 1),
			-- No rock stands in the wall.
			OpenAt = shockAt + way * (radius * Tune.SLAM_CRATER),
			OpenRadius = radius * Tune.SLAM_CRATER * Tune.SLAM_OPEN,
			Smoulder = Tune.SMOULDER,
			Cracks = Tune.SLAM_CRACKS,
		}
	elseif held > 0 then
		blow = bullRushFx.DumpBlow(clump, held)
	end
	dumps[#dumps + 1] = {
		CasterId = casterId,
		LandsAt = os.clock() + after,
		Blow = blow,
		Radius = radius,
		IsSlam = isSlam,
		At = shockAt,
		Back = -way,
		Root = if run then run.Root else nil,
		Head = if run then run.Head else nil,
		Size = if run then run.Size else 1,
	}
end

-- The roar's shockwave: rings of spikes rolling out round `at`, each down as the next is up.
local function roarWave(at: Vector3, radius: number, size: number)
	if not minotaurFx.IsNear(at) then return end
	local turn = random:NextNumber(0, 6)
	local standing = minotaurFx.SpikeShare()
	for ring, spec in Tune.ROAR_RINGS do
		local out, count, tall = spec[1] * radius, math.round(spec[2] * standing), spec[3]
		for index = 1, count do
			local angle = turn + ring * 0.4 + (index + random:NextNumber(-0.18, 0.18)) / count * 2 * math.pi
			local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local lean = Tune.ROAR_LEAN + random:NextNumber(-5, 5)
			minotaurFx.Spike(
				(minotaurFx.Floor(at + way * (out - 1))),
				way,
				lean,
				tall * size * (if index % 2 == 0 then 1 else 0.72),
				out / Tune.ROAR_RIPPLE,
				Tune.ROAR_HOLD,
				0.22
			)
		end
	end
end

-- The face of the wall a charge slammed (`back` off it, at `at`): spikes out of it and its slabs knocked loose.
local function breakWall(at: Vector3, back: Vector3, size: number)
	if not minotaurFx.IsNear(at) then return end
	local side = Vector3.new(-back.Z, 0, back.X)
	for _, spec in Tune.WALL_SPIKES do
		local out, count, lean = spec[1] * size, spec[2], spec[4]
		local tall = spec[3] * (1 + (size - 1) * Tune.WALL_GROW)
		local turn = random:NextNumber(0, 6)
		for index = 1, count do
			local angle = turn + (index + random:NextNumber(-0.2, 0.2)) / count * 2 * math.pi
			local way = side * math.cos(angle) + UP * math.sin(angle)
			local hit = minotaurFx.Sight(at + way * out + back * 4, back * -8)
			if not hit or hit.Position.Y <= at.Y - Tune.WALL_UP * size + 0.4 then continue end
			local tilt = math.rad(lean + random:NextNumber(-5, 5))
			minotaurFx.SpikeAlong(
				hit.Position,
				back * math.cos(tilt) + way * math.sin(tilt),
				tall * random:NextNumber(0.7, 1.15),
				0.01 + out / 90,
				0.55 + random:NextNumber(0, 0.2),
				0.3
			)
		end
	end

	local chunks = minotaurFx.Chunks()
	if #chunks == 0 then return end
	-- Of the floor's chunks, the middling ones.
	local least = math.min(9, #chunks)
	local most = math.min(13, #chunks)
	for index = 1, Tune.WALL_SLABS do
		local angle = (index + 0.5) / Tune.WALL_SLABS * 2 * math.pi
		local way = side * math.cos(angle) + UP * math.sin(angle)
		local hit = minotaurFx.Sight(at + way * (Tune.WALL_RING * size) + back * 4, back * -8)
		if not hit or hit.Position.Y < at.Y - Tune.WALL_UP * size + 0.6 then continue end
		-- Studs out of the wall, its outer edge heaved.
		local tilt = math.rad(24 + random:NextNumber(-6, 6))
		local up = back * math.cos(tilt) - way * math.sin(tilt)
		local chunk = chunks[random:NextInteger(least, most)]
		local across = up:Cross(way).Unit
		paintedShapes.Stand(
			minotaurFx.Shapes,
			chunk,
			CFrame.fromMatrix(hit.Position + up * 0.15, across, up),
			chunk.Size,
			{
				Delay = 0.05,
				Drop = back * (chunk.Size.Y + 1),
				Hold = Tune.WALL_HOLD + random:NextNumber(0, 0.4),
				Sink = 0.7,
				Rise = 0.2,
				Color = if hit.Instance:IsA("BasePart") then hit.Instance.Color else nil,
			}
		)
	end
end

-- A charge's end lands: the heap's blow, and the roar round the charger or the slam against what stopped it.
local function landEnd(ended: TEnd)
	local blow = ended.Blow
	if blow then minotaurFx.Blow(blow) end
	local at = ended.At
	local size = minotaurFx.Sized(ended.Size)
	if ended.IsSlam then
		-- Thrown back off the wall: its own burst up the face, and the floor's bricks back the way the charge came.
		local floor, color = minotaurFx.Floor(at)
		local back = ended.Back
		minotaurFx.Burst("WallHit", Tune.WALL, floor + UP * (Tune.WALL_UP * ended.Size), back, size)
		breakWall(floor + UP * (Tune.WALL_UP * ended.Size), back, ended.Size)
		minotaurFx.Cubes(
			floor + UP * (Tune.WALL_UP * ended.Size) + back,
			6,
			NumberRange.new(16, 40),
			NumberRange.new(8, 34),
			0.95,
			back,
			70
		)
		minotaurFx.Bricks(
			floor,
			color,
			random:NextInteger(Tune.SLAM_BRICKS.Min, Tune.SLAM_BRICKS.Max),
			back,
			Tune.SLAM_FAN
		)
	else
		local root, head = ended.Root, ended.Head
		if root and root.Parent then at = feetUnder(root) end
		minotaurFx.Shock(at, ended.Radius)
		minotaurFx.Flash(at, 0.8)
		minotaurFx.Burst("LeapKick", Tune.ROAR_KICK, at, UP, size)
		roarWave(at, ended.Radius, ended.Size)
		echoes[#echoes + 1] =
			{ At = os.clock() + Tune.ROAR_ECHO, Where = at, Radius = ended.Radius * Tune.ROAR_ECHO_SHARE }
		if head and head.Parent then
			local look = head.CFrame.LookVector
			local out = (Vector3.new(look.X, 0, look.Z) + UP * Tune.ROAR_UP).Unit
			local mouth = head.CFrame * (Tune.MOUTH * ended.Size)
			local flat = Vector3.new(look.X, 0, look.Z).Unit
			minotaurFx.Cubes(
				mouth + flat * 0.6,
				8,
				NumberRange.new(26, 44),
				NumberRange.new(12, 26),
				0.6 * ended.Size,
				flat,
				26
			)
			minotaurFx.Burst("Roar", Tune.ROAR, head.CFrame * (Tune.MOUTH * ended.Size), out, size)
		end
	end

	local landed = bullRushFx.OnLanded
	if landed then landed(ended.CasterId, at, ended.Radius, ended.IsSlam) end
end

-- Gone at once (its caster's body went).
function bullRushFx.Drop(casterId: number)
	local run = runs[casterId]
	if not run then return end
	runs[casterId] = nil
	for _, ribbon in run.Ribbons do
		minotaurFx.Unribbon(ribbon)
	end
	table.clear(run.Ribbons)
	local head = run.Head
	if head and head.Parent then minotaurFx.HeatHorns(head, false, "Rush") end
	local embers = run.Embers
	if embers then minotaurFx.Unride(embers, 1) end
	for index, line in run.Wedge do
		minotaurFx.GiveRow("Wedge", line)
		minotaurFx.GiveRow("WedgeGlow", run.Glow[index])
	end
end

-- The arrow of `run`, `alpha` clear: from its point ahead of the horns back to the heap's two edges.
local function layWedge(run: TRun, alpha: number)
	local feet, way = run.Feet, run.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local point = feet + way * (Tune.WEDGE_AHEAD * run.Size)
	local back = point - way * Tune.WEDGE_BACK
	local steel, ember, flame, red = minotaurFx.STEEL, minotaurFx.EMBER, minotaurFx.FLAME, minotaurFx.RED
	local isPainted = alpha == run.Painted
	run.Painted = alpha
	for index, line in run.Wedge do
		local edge = back + side * (run.HalfWidth * (if index == 1 then 1 else -1))
		local along = (edge - point).Unit
		local heat = run.Glow[index]
		local first, last = minotaurFx.Flat(point, along), minotaurFx.Flat(edge, along)
		line.Ends[1].WorldCFrame = first
		line.Ends[2].WorldCFrame = last
		heat.Ends[1].WorldCFrame = first
		heat.Ends[2].WorldCFrame = last
		if isPainted then continue end
		minotaurFx.Paint(line.Beams[1], alpha, 1, steel, ember, Tune.WEDGE_WIDTH, Tune.WEDGE_WIDTH * 0.4)
		local glowAlpha = 1 - (1 - alpha) * 0.5
		minotaurFx.Paint(heat.Beams[1], glowAlpha, 1, flame, red, Tune.WEDGE_GLOW, Tune.WEDGE_GLOW * 0.5)
	end
end

-- The floor heaved up either side of the lane as the charge goes by.
local function furrow(run: TRun, side: Vector3)
	if not minotaurFx.IsNear(run.Feet) then return end
	run.Furrows += 1
	local grow = if run.IsBraking then 1.3 else 1
	local out = run.HalfWidth + Tune.FURROW_OUT
	for sign = -1, 1, 2 do
		local chunk = minotaurFx.SlabOf(
			random:NextNumber(Tune.FURROW_WIDE.Min, Tune.FURROW_WIDE.Max) * (if run.IsBraking then 1.25 else 1)
		)
		if not chunk then return end
		local at = run.Feet + run.Way * (2.4 * run.Size) + side * (sign * out)
		local spot, color = minotaurFx.Floor(at)
		minotaurFx.Heave(
			chunk,
			color,
			spot,
			side * -sign,
			Tune.FURROW_TILT + random:NextNumber(-8, 8),
			0,
			Tune.FURROW_HOLD
		)
		if (run.Furrows + (sign + 1) // 2) % 2 == 0 then
			minotaurFx.Spike(
				(minotaurFx.Floor(at - run.Way * (Tune.FURROW_EVERY * 0.5) + side * (sign * 0.7))),
				(side * sign - run.Way * 0.55).Unit,
				Tune.SPIKE_LEAN + random:NextNumber(-6, 6),
				random:NextNumber(Tune.SPIKE_TALL.Min, Tune.SPIKE_TALL.Max) * grow * run.Size,
				0.04,
				0.2,
				0.3
			)
		end
	end
end

-- Every charge, `dt` game seconds on; `timeScale` is the match's.
function bullRushFx.Step(dt: number, timeScale: number)
	local now = os.clock()
	for index = #dumps, 1, -1 do
		local dump = dumps[index]
		if now < dump.LandsAt then continue end
		dumps[index] = dumps[#dumps]
		dumps[#dumps] = nil
		landEnd(dump)
	end
	for index = #echoes, 1, -1 do
		local echo = echoes[index]
		if now < echo.At then continue end
		echoes[index] = echoes[#echoes]
		echoes[#echoes] = nil
		minotaurFx.Shock(echo.Where, echo.Radius)
	end
	for casterId, run in runs do
		local root = run.Root
		if not root.Parent then
			bullRushFx.Drop(casterId)
			continue
		end

		local endedAt = run.EndedAt
		if endedAt then
			-- The arrow fades where the charge stopped.
			local left = 1 - (now - endedAt) / Tune.WEDGE_OUT
			if left <= 0 then
				bullRushFx.Drop(casterId)
			else
				layWedge(run, 1 - left)
			end
			continue
		end

		local velocity = root.AssemblyLinearVelocity
		local flat = Vector3.new(velocity.X, 0, velocity.Z)
		local speed = flat.Magnitude
		if speed > 4 then run.Way = flat / speed end
		local last = run.Feet
		run.Feet = feetUnder(root)
		layWedge(run, 1 - math.clamp((now - run.StartAt) / Tune.WEDGE_IN, 0, 1))

		local moved = ((run.Feet - last) * Vector3.new(1, 0, 1)).Magnitude
		run.Since += moved
		run.Ploughed += moved
		run.Furrowed += moved
		if run.IsBraking then
			-- The hooves dig in: the floor thrown on ahead of them.
			if run.Since >= Tune.SKID_EVERY then
				run.Since = 0
				local ahead = run.Feet + run.Way * (Tune.SKID_AHEAD * run.Size)
				minotaurFx.Burst("RushDust", Tune.SKID, ahead, (run.Way + UP * 0.7).Unit, minotaurFx.Sized(run.Size))
			end
		elseif run.Since >= Tune.DUST_EVERY then
			run.Since = 0
			minotaurFx.Burst("RushDust", Tune.DUST, run.Feet - run.Way * 1.5, UP, minotaurFx.Sized(run.Size))
		end

		-- The floor thrown aside off the heap's front corners.
		local side = Vector3.new(-run.Way.Z, 0, run.Way.X)
		if run.Ploughed >= Tune.PLOUGH_EVERY and not run.IsBraking then
			run.Ploughed = 0
			local front = run.Feet + run.Way * (Tune.PLOUGH_AHEAD * run.Size)
			for sign = -1, 1, 2 do
				local out = (side * sign + run.Way * 0.4 + UP * Tune.PLOUGH_UP).Unit
				minotaurFx.Burst("Plough", Tune.PLOUGH, front + side * (run.HalfWidth * sign), out)
				minotaurFx.Burst(
					"Plough",
					Tune.FURROW_SMOKE,
					run.Feet
						+ side * (sign * (run.HalfWidth + Tune.FURROW_OUT + Tune.FURROW_SMOKE_OUT))
						- run.Way * Tune.FURROW_SMOKE_BACK
						+ UP * Tune.FURROW_SMOKE_UP,
					(side * sign * 0.5 + UP).Unit
				)
			end
		end

		if run.Furrowed >= Tune.FURROW_EVERY * (if run.IsBraking then 1.35 else 1) then
			run.Furrowed = 0
			furrow(run, side)
		end

		-- The hooves' prints, one foot then the other.
		if ((run.Feet - run.PrintFrom) * Vector3.new(1, 0, 1)).Magnitude >= Tune.PRINT_EVERY * run.Size then
			run.PrintFrom = run.Feet
			run.Hoof = -run.Hoof
			local at = run.Feet + side * (Tune.HOOF_APART * run.Size * run.Hoof)
			minotaurFx.Prints(at, at, Tune.PRINT_SIZE * run.Size, 0, 0)
		end

		local embers = run.Embers
		if embers then
			minotaurFx.Feed(embers, "Embers", Tune.EMBER_RATE, dt)
			minotaurFx.Feed(embers, "Flames", Tune.FLAME_RATE, dt)
		end
	end
	minotaurFx.Step(timeScale)
end

return bullRushFx
