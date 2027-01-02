-- The Red Queen's Haul as this client draws it: every web of hers near enough is taken up by a thread to her front blades
-- and on to her jaws, pulled taut (its rim lifting, trembling, still stuck to the floor all round), then ripped off the
-- floor on her first heave and dragged in on both, bunched up round whoever stood on it. A web is a net of threads lying
-- on its own picture's threads: only its middle is steered, every other knot is a point on strings, so it tents, tears
-- loose, trails, folds and closes on a body by itself. The body of this client's own player is moved here, on top of
-- whatever run its player makes against it, stopped by walls, ledges and rises it cannot take; everybody else's comes
-- to us moved. BossController says what the server says, and steps it on the enemies' clock after her bones are posed.
-- Her silk and her webs are spiderFx's.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local characterFrame = require(script.Parent.characterFrame)
local clawFx = require(script.Parent.clawFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local creatureFx = require(script.Parent.creatureFx)
local redQueenSounds = require(script.Parent.redQueenSounds)
local spiderLegs = require(script.Parent.spiderLegs)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local spiderFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.spiderFx)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local BossesCore = require(ReplicatedStorage.Shared.Core.BossesCore)

local redQueenHaul = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new()
-- What dust is pulled toward, so it reads on any floor.
local EARTH = Color3.fromRGB(150, 135, 115)

-- Her Haul clip's beats, its own seconds, and where she holds the threads, off the bones' places
-- (Assets/models/Bosses/Spider/story/fight/clips.json, Haul). Her blades come down on the threads at TAKE_UP and lift
-- them; they are taut at TAUT; the first heave is at PULL, the second HEAVE_2 of the way through the drag. STAMPS: each
-- foot she braces with, driven into the floor; the last two are the pair her second heave tore up.
local CLIP = table.freeze({
	TAKE_UP = 0.32,
	TAUT = 0.55,
	PULL = 0.9,
	HEAVE_2 = 0.524,
	HOLD_L = Vector3.new(0.17, -3.02, 0.85),
	HOLD_R = Vector3.new(-0.17, -3.02, 0.85),
	JAWS = Vector3.new(0, -2.57, 5.58),
})
type TStamp = { At: number, Tip: string }
local STAMPS: { TStamp } = table.freeze({
	{ At = 0.2, Tip = "Tip2_R" },
	{ At = 0.25, Tip = "Tip3_L" },
	{ At = 0.32, Tip = "Tip2_L" },
	{ At = 0.35, Tip = "Tip4_R" },
	{ At = 0.4, Tip = "Tip3_R" },
	{ At = 0.45, Tip = "Tip4_L" },
	{ At = 2.18, Tip = "Tip2_L" },
	{ At = 2.23, Tip = "Tip2_R" },
})
-- What is heard of it before her first heave, at its clip's seconds: how her threads run out until her blades have them,
-- the slack snapping out, and their strain, which ends as she heaves (`Ends`).
type TBeat = { At: number, Ends: number?, Cue: string }
local WINDUP: { TBeat } = table.freeze({
	{ At = 0, Ends = CLIP.TAKE_UP, Cue = "HaulReach" },
	{ At = CLIP.TAUT, Cue = "HaulTaut" },
	{ At = CLIP.TAUT, Ends = CLIP.PULL, Cue = "HaulStrain" },
} :: { TBeat })
-- And of the drag, at its shares (BossesCore.DragShare): her two heaves, what is dragged for as long as it moves
-- (`Until`), and her threads let go.
type THeave = { At: number, Until: number?, Cue: string }
local HEAVES: { THeave } = table.freeze({
	{ At = 0, Cue = "HaulHeave1" },
	{ At = 0, Until = 0.286, Cue = "HaulDrag" },
	{ At = CLIP.HEAVE_2, Cue = "HaulHeave2" },
	{ At = CLIP.HEAVE_2, Until = 1, Cue = "HaulDrag" },
	{ At = 1, Cue = "HaulLetGo" },
} :: { THeave })
-- The spokes of the web's picture, round it from its right (Assets/effects/spider/make_spider_sprites.py's web), and the
-- share of its radius each ring of the net lies at: three of the picture's own.
local SPOKES = table.freeze({ -0.036, 0.499, 1.173, 1.626, 2.292, 2.828, 3.336, 4.0, 4.474, 5.127, 5.624 })
local RINGS_FULL = table.freeze({ 0.35, 0.68, 1.04 })
local RINGS_FEW = table.freeze({ 0.5, 1.04 })
local LEGS = table.freeze({ "Left Leg", "Right Leg" })

local Tune = table.freeze({
	-- A thread from a web to a blade (its lengths, how thick), the stretch on to her jaws, and the net's own.
	CORD = 10,
	CORD_THICK = 0.1,
	REEL = 2,
	SPOKE_THICK = 0.065,
	-- How far under the floor the net's threads wait for it.
	UNDER = 4,
	RING_THICK = 0.05,
	-- Running over the floor to her it snakes this wide; picked up it hangs this share of its length low until it is taut.
	SNAKE = 0.9,
	SAG = 0.14,
	-- A pull on it: how wide it rings, how fast, how soon that dies, and the hump that runs down it to the web.
	RING_HZ = 7,
	RING_DECAY = 6,
	RING_SWELL = 0.2,
	HUMP_SECONDS = 0.17,
	HUMP_WIDE = 0.16,
	HUMP_HIGH = 0.7,
	-- Taut, a web's middle is held this high, trembling, and its rim on her side (spokes this near her way) comes loose.
	LIFT = 1.5,
	TREMBLE = 0.16,
	TREMBLE_HZ = 13,
	LOOSE_SIDE = 0.86,
	-- Its rim tears off the floor from the near side to the far one over this long.
	TEAR = 0.16,
	-- Dragged, its middle rides this high, and in BUNCH_SECONDS it bunches: its spokes are drawn in to SPOKES_IN of
	-- their length and its rings to RINGS_IN, or it would slide along open, a flat plate.
	RIDE = 1,
	SPOKES_IN = 0.8,
	RINGS_IN = 0.34,
	BUNCH_SECONDS = 0.45,
	-- Strings: a step, the most a frame, what is left of a knot's speed after a second, its fall, how many times a
	-- step they are drawn back to length, how much longer than flat they are, and what the floor leaves of a slide.
	STEP = 1 / 60,
	STEPS = 3,
	KEEP = 0.12,
	GRAVITY = 80,
	PASSES = 3,
	SLACK = 1.05,
	SCRAPE = 0.5,
	SCRAPE_UNEVEN = 0.35,
	-- Round an R6 body, in its own frame: how far off its middle it reaches (its arms' sides, its chest), how high (from
	-- its middle) and how near (times that) each ring closes on it, and how hard and how soon it is drawn there.
	BODY = Vector3.new(2.08, 0, 0.72),
	CLOSE_HIGH = table.freeze({ -2.5, -0.7, 1.05 }),
	CLOSE_NEAR = table.freeze({ 1.12, 1.1, 1.04 }),
	CLOSE = 0.3,
	CLOSE_SECONDS = 0.22,
	-- A body is in the web it stands on, or one whose edge is this near.
	NEAR = 3,
	-- Let go: the net falls and thins away, the threads spring back to her. Never pulled, it is let go after LATE.
	GONE = 0.5,
	SPRING = 0.24,
	LATE = 0.5,
	-- What comes off the floor as it is dragged: something every so many studs, slabs every so many.
	SCRAPE_EVERY = 0.9,
	SLAB_EVERY = 2.2,
	SLAB_OUT = NumberRange.new(1.1, 1.9),
	SLAB_HOLD = 0.7,
	SEEN = 130,
	LOOK_EVERY = 0.8,
	-- Past this, or on a weak device, a net has a ring fewer.
	WHOLE = 90,
	COPIES = 8,
	-- This client's own body: how much of its own run the net takes off it; a wall this near stops it, and so does a
	-- drop deeper than FALL or a rise higher than RISE; it stands FEET over its feet.
	HELD = 0.85,
	WALL = 1.6,
	FALL = 4,
	RISE = 2.6,
	FEET = 3,
	-- Nearer her than this nobody is pulled.
	CLOSE_TO_HER = 7,
	-- What drags is let go of over this as it stops. Another's body yanked is heard at this much of one's own.
	DRAG_FADE = 0.12,
	OTHERS = 0.5,
})

type TWeb = {
	Number: number,
	-- Its picture on the floor, while there is any of it.
	Taken: spiderFx.TTakenWeb?,
	Center: Vector3,
	Radius: number,
	Color: Color3,
	IsLeft: boolean,
	-- The clock it was taken up at, and how many times slower than authored her clip runs.
	At: number,
	Tempo: number,
	Cord: { motorParts.TMover },
	Reel: { motorParts.TMover },
	Net: { motorParts.TMover },
	-- How many of the net's are under it already (bringNet).
	Brought: number,
	-- Its knots, the middle one and then ring by ring round it, and where each was a step ago. Each rim knot's place on
	-- the floor, when it tears off it (seconds into the drag) and whether it has. How long the string in from each knot
	-- is and the one on to the knot beside it, and each spoke's own way.
	Rings: number,
	Knots: { Vector3 },
	Before: { Vector3 },
	Pins: { Vector3 },
	TearsAt: { number },
	IsTorn: { boolean },
	Spoke: { number },
	Chord: { number },
	Ways: { Vector3 },
	-- Its drag: since when (nil: only taken up), from where to where, for how long.
	HauledAt: number?,
	From: Vector3,
	To: Vector3,
	Seconds: number,
	HasHeaved: boolean,
	-- Whose body is in it (0: nobody's).
	Caught: number,
	GoneAt: number?,
	-- The last pull on its thread: when, and how hard.
	PulledAt: number,
	Pull: number,
	ScrapedAt: Vector3,
	SlabAt: Vector3,
	-- Where her blade holds its thread, as last seen.
	Hold: Vector3,
}
-- A copy of what it throws, and the floor's colour its dust and grit are in.
type TThrower = { At: Attachment, Layers: { [string]: ParticleEmitter }, Tinted: Color3? }
type TDrag = {
	Target: number,
	IsSelf: boolean,
	From: Vector3,
	To: Vector3,
	Seconds: number,
	At: number,
	-- How much of it was laid on this client's own body.
	Share: number,
	-- Where the floor under them was last looked at, and its colour there.
	LookedAt: Vector3,
	Color: Color3?,
}
type THaul = {
	Webs: { TWeb },
	Drags: { TDrag },
	At: number,
	Tempo: number,
	Stamped: number,
	-- What of WINDUP and HEAVES is heard already; since when it drags, and for how long; what is dragged, and until when.
	Wound: number,
	Heaved: number,
	HauledAt: number?,
	Seconds: number,
	Dragging: Sound?,
	DragsUntil: number,
}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES

local hauls: { [number]: THaul } = {}
local clock = 0
local steppedAt = -1
local random = Random.new()
local throwers: { TThrower } = {}
local thrower = 0

-- ============================== What it throws ==============================

local function newThrower()
	local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
	local host = burstHost.New("RedQueenHaul")
	local layers: { [string]: ParticleEmitter } = {}
	local function layer(name: string, texture: string, spread: number): ParticleEmitter
		local emitter = creatureFx.NewEmitter(name, texture, host)
		emitter.EmissionDirection = Enum.NormalId.Top
		emitter.SpreadAngle = Vector2.new(spread, spread)
		layers[name] = emitter
		return emitter
	end

	local dust = layer("Dust", SPRITES.PUFF, 62)
	dust.Lifetime = NumberRange.new(0.5, 0.9)
	dust.Speed = NumberRange.new(5, 13)
	dust.Drag = 4
	dust.Size = numbers({ 0, 0.9, 0.3, 2.1, 1, 3 })
	dust.Transparency = numbers({ 0, 0.2, 0.5, 0.5, 1, 1 })
	dust.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	dust.LightEmission = 0

	-- The floor's own grit, thrown up off what scrapes it.
	local grit = layer("Grit", SPRITES.BLOCK, 40)
	grit.Lifetime = NumberRange.new(0.35, 0.65)
	grit.Speed = NumberRange.new(10, 24)
	grit.Acceleration = Vector3.new(0, -66, 0)
	grit.Size = numbers({ 0, 0.5, 1, 0.24 })
	grit.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
	grit.LightEmission = 0

	-- Silk torn off a floor: pale to the end, or red bits fall round whoever stood on the web.
	local flecks = layer("Flecks", SPRITES.BLOCK, 100)
	flecks.Lifetime = NumberRange.new(0.5, 1)
	flecks.Speed = NumberRange.new(7, 22)
	flecks.Drag = 5
	flecks.Acceleration = Vector3.new(0, -9, 0)
	flecks.Size = numbers({ 0, 0.3, 0.15, 0.56, 0.75, 0.4, 1, 0 })
	flecks.Color = ramp(WHITE, C.SILK, C.SILK_DEEP)
	flecks.LightEmission = 0.35

	-- Splinters of it along the pull, gone before they slow.
	local bars = layer("Bars", SPRITES.BLOCK, 24)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.2, 1, -1.8 })
	bars.Lifetime = NumberRange.new(0.12, 0.2)
	bars.Speed = NumberRange.new(42, 80)
	bars.Drag = 5
	bars.Size = numbers({ 0, 0.8, 1, 0.3 })
	bars.Color = ramp(WHITE, C.RED_HOT, C.RED)
	bars.LightEmission = 0.8
	bars.Brightness = 1.6

	throwers[#throwers + 1] = { At = host, Layers = layers, Tinted = nil }
end

-- The layers of its next copy, at `at` and thrown along `way` (up with none), its dust and grit in the floor's `color`
-- (dust pulled toward earth, grit a little paler): an emitter thrown from two places in one frame draws at one of them.
local function throwAt(at: Vector3, way: Vector3?, color: Color3?): { [string]: ParticleEmitter }
	while #throwers < Tune.COPIES do
		newThrower()
	end
	thrower = thrower % Tune.COPIES + 1
	local it = throwers[thrower]
	burstHost.Place(
		it.At,
		if way
				and way.Magnitude > 1e-3
				and math.abs(way.Unit.Y) < 0.999
			then CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
			else CFrame.new(at)
	)
	if color and it.Tinted ~= color then
		it.Tinted = color
		it.Layers.Dust.Color = creatureFx.Ramp(color:Lerp(EARTH, 0.4), color:Lerp(EARTH, 0.4):Lerp(BLACK, 0.3))
		it.Layers.Grit.Color = creatureFx.Ramp(color:Lerp(WHITE, 0.2), color:Lerp(BLACK, 0.35))
	end
	return it.Layers
end

-- ============================== Where things are ==============================

local function smooth(u: number): number
	local t = math.clamp(u, 0, 1)
	return t * t * (3 - 2 * t)
end

local function unitOr(way: Vector3, other: Vector3): Vector3
	return if way.Magnitude > 1e-3 then way.Unit else other
end

local function bonePoint(id: number, name: string, offset: Vector3): Vector3?
	local bone = EnemiesController.BoneOf(id, name)
	return if bone then bone * offset else nil
end

-- Where this web's thread is on her blade; where it last was while she has no rig.
local function holdOf(id: number, web: TWeb): Vector3
	local at = if web.IsLeft then bonePoint(id, "Tarsus1_L", CLIP.HOLD_L) else bonePoint(id, "Tarsus1_R", CLIP.HOLD_R)
	if at then web.Hold = at end
	return web.Hold
end

-- ============================== The net ==============================

-- Its knots laid on its picture (`frame` the picture's), its rim stuck to the floor all round.
local function layNet(web: TWeb, frame: CFrame, toHer: Vector3)
	local rings: { number } = if web.Rings == #RINGS_FULL then RINGS_FULL else RINGS_FEW
	local count = #SPOKES
	for s, angle in SPOKES do
		-- The picture's right is the frame's -X and its top +Z; its own y runs down.
		web.Ways[s] = frame:VectorToWorldSpace(Vector3.new(-math.cos(angle), 0, -math.sin(angle)))
	end
	local inner = 0
	for ring, share in rings do
		local first = 1 + (ring - 1) * count
		for s, way in web.Ways do
			local at = web.Center + way * (web.Radius * share)
			web.Knots[first + s] = at
			web.Before[first + s] = at
			web.Spoke[first + s] = web.Radius * (share - inner) * Tune.SLACK
		end
		for s = 1, count do
			local beside = web.Knots[first + s % count + 1]
			web.Chord[first + s] = (web.Knots[first + s] - beside).Magnitude * Tune.SLACK
		end
		inner = share
	end
	for s, way in web.Ways do
		web.Pins[s] = web.Knots[1 + (web.Rings - 1) * count + s]
		web.TearsAt[s] = (1 - way:Dot(toHer)) / 2 * Tune.TEAR
	end
end

-- The string between knots `a` and `b` drawn back to `length` where it is stretched past it: silk pulls and never
-- pushes. `isHeld`: `a` is the middle, which only she moves.
local function tighten(knots: { Vector3 }, a: number, b: number, length: number, isHeld: boolean)
	local from, to = knots[a], knots[b]
	local gap = to - from
	local far = gap.Magnitude
	if far <= length or far < 1e-4 then return end
	local back = gap * ((far - length) / far)
	if isHeld then
		knots[b] = to - back
	else
		knots[a] = from + back * 0.5
		knots[b] = to - back * 0.5
	end
end

-- One step of the net, `h` seconds, its middle at `middle` over a floor at `floorY`: closed `closed` of the way on
-- `body` (the frame of whoever is in it), and bunched `bunched` of the way.
local function stepNet(
	web: TWeb,
	middle: Vector3,
	floorY: number,
	h: number,
	body: CFrame?,
	closed: number,
	bunched: number
)
	local knots, before, pins, torn, ways = web.Knots, web.Before, web.Pins, web.IsTorn, web.Ways
	local count = #SPOKES
	local rim = 1 + (web.Rings - 1) * count
	local keep = Tune.KEEP ^ h
	local fall = UP * (-Tune.GRAVITY * h * h)
	knots[1] = middle
	for knot = 2, #knots do
		local now = knots[knot]
		local s = (knot - 2) % count + 1
		if knot > rim and not torn[s] then continue end
		local moved = now + (now - before[knot]) * keep + fall
		if body and closed > 0 then
			-- With a ring fewer it is the lowest that is missing.
			local place = (knot - 2) // count + 1 + #RINGS_FULL - web.Rings
			local way = body:VectorToObjectSpace(ways[s])
			local goal = way * Tune.BODY * Tune.CLOSE_NEAR[place]
				+ UP * (Tune.CLOSE_HIGH[place] + 0.3 * math.sin(s * 2.4))
			local at = body:PointToObjectSpace(moved):Lerp(goal, Tune.CLOSE * closed)
			-- Out of the body it is on.
			local far = Vector3.new(at.X / Tune.BODY.X, 0, at.Z / Tune.BODY.Z).Magnitude
			if far < 1 and far > 1e-3 then
				at += Vector3.new(at.X, 0, at.Z) * (1 / far - 1)
			end
			moved = body * at
		end
		if moved.Y < floorY then
			-- Each knot catches on the floor as much as it likes: it folds, and never slides in one piece.
			local slid = now:Lerp(moved, Tune.SCRAPE + Tune.SCRAPE_UNEVEN * math.sin(s * 2.3 + web.Number))
			moved = Vector3.new(slid.X, floorY, slid.Z)
		end
		before[knot] = now
		knots[knot] = moved
	end

	local spoke, chord = web.Spoke, web.Chord
	local spokesIn, ringsIn = 1 + (Tune.SPOKES_IN - 1) * bunched, 1 + (Tune.RINGS_IN - 1) * bunched
	for _ = 1, Tune.PASSES do
		for knot = 2, #knots do
			local s = (knot - 2) % count + 1
			local isInner = knot <= 1 + count
			tighten(knots, if isInner then 1 else knot - count, knot, spoke[knot] * spokesIn, isInner)
			tighten(knots, knot, knot - s + s % count + 1, chord[knot] * ringsIn, false)
		end
		for s, at in pins do
			if not torn[s] then knots[rim + s] = at end
		end
	end
end

-- Before it is drawn, its threads brought under it unseen, `share` of them by now: all out of their park as it is first
-- drawn were 15 ms of one physics step for a volley's (a Studio playtest, 2026-12-25), some 200 on a phone.
local function bringNet(web: TWeb, share: number)
	local net = web.Net
	local wanted = math.min(math.ceil(#net * share), #net)
	local under = CFrame.new(web.Center - UP * Tune.UNDER)
	for index = web.Brought + 1, wanted do
		local mover = net[index]
		if mover.Mesh then mover.Mesh.Scale = Vector3.zero end
		mover.Joint.Transform = under + web.Ways[index % #SPOKES + 1] * (index % 7)
	end
	web.Brought = math.max(web.Brought, wanted)
end

local function drawNet(web: TWeb, thin: number)
	local knots, net = web.Knots, web.Net
	local count = #SPOKES
	local total = web.Rings * count
	local lay = spiderFx.LayThread
	for i = 1, total do
		local knot = i + 1
		local inner = if i <= count then 1 else knot - count
		local beside = if i % count == 0 then knot - count + 1 else knot + 1
		local spoke, chord = net[i], net[total + i]
		if spoke then lay(spoke, knots[inner], knots[knot], Tune.SPOKE_THICK * thin) end
		if chord then lay(chord, knots[knot], knots[beside], Tune.RING_THICK * thin) end
	end
end

-- ============================== The threads ==============================

-- Its thread from its middle to her blade at `hold` and on to her jaws, `t` of her clip's seconds in.
local function drawCord(web: TWeb, t: number, hold: Vector3, jaws: Vector3?)
	local lay = spiderFx.LayThread
	local from, to = web.Knots[1], hold
	local sag, snake, thick = 0, 0, Tune.CORD_THICK
	local gone = web.GoneAt
	local floorY = web.Center.Y + 0.1
	if gone then
		-- Sprung back to her.
		local u = math.min((clock - gone) / Tune.SPRING, 1)
		from = from:Lerp(hold, smooth(u))
		sag = 0.1 * math.sin(math.pi * u)
		thick *= 1 - u
	elseif t < CLIP.TAKE_UP then
		-- Running over the floor to where her blade comes down.
		local u = smooth(t / (CLIP.TAKE_UP * 0.85))
		to = from:Lerp(Vector3.new(hold.X, floorY, hold.Z), u)
		snake = Tune.SNAKE * (1 - 0.6 * u) * math.min(u * 3, 1)
		thick *= math.min(t / 0.08, 1)
	elseif t < CLIP.TAUT then
		local u = (t - CLIP.TAKE_UP) / (CLIP.TAUT - CLIP.TAKE_UP)
		to = Vector3.new(hold.X, math.min(floorY, hold.Y), hold.Z):Lerp(hold, math.min(u * 5, 1))
		sag = Tune.SAG * (1 - u * u)
		snake = Tune.SNAKE * 0.4 * (1 - u)
	end

	local way = to - from
	local side = unitOr(way:Cross(UP), Vector3.xAxis)
	local age = clock - web.PulledAt
	local rung = web.Pull * math.exp(-age * Tune.RING_DECAY)
	local swing = rung * math.sin(age * Tune.RING_HZ * 2 * math.pi)
	-- The pull runs from her to the web.
	local hump = 1 - age / Tune.HUMP_SECONDS
	local low = sag * way.Magnitude
	local last, lastSwell = from, 0
	for n = 1, Tune.CORD do
		local along = n / Tune.CORD
		local arch = 4 * along * (1 - along)
		local swell = math.max(1 - math.abs(along - hump) / Tune.HUMP_WIDE, 0)
		local point = from
			+ way * along
			+ UP * ((Tune.HUMP_HIGH * swell - low) * arch)
			+ side
				* (swing * math.sin(math.pi * along) + snake * math.sin(along * 9 + web.Number * 2 - t * 14) * arch)
		if point.Y < floorY then point = Vector3.new(point.X, floorY, point.Z) end
		local mover = web.Cord[n]
		if mover then lay(mover, last, point, thick * (1 + math.max(swell, lastSwell) + Tune.RING_SWELL * rung)) end
		last, lastSwell = point, swell
	end

	-- On from her blade to her jaws, where what she hauls in is held between two heaves.
	local held = if jaws and t >= CLIP.TAKE_UP and not gone then math.min((t - CLIP.TAKE_UP) / 0.1, 1) else 0
	local stop = if jaws then hold:Lerp(jaws, held) else hold
	for n, mover in web.Reel do
		lay(mover, hold:Lerp(stop, (n - 1) / Tune.REEL), hold:Lerp(stop, n / Tune.REEL), Tune.CORD_THICK * 0.8 * held)
	end
end

local function pull(web: TWeb, strength: number)
	web.PulledAt = clock
	web.Pull = strength
end

-- ============================== What the server says ==============================

local function haulOf(id: number, tempo: number): THaul
	local haul = hauls[id]
	if haul then return haul end
	local made: THaul = {
		Webs = {},
		Drags = {},
		At = clock,
		Tempo = tempo,
		Stamped = 0,
		Wound = 0,
		Heaved = 0,
		HauledAt = nil,
		Seconds = 1,
		Dragging = nil,
		DragsUntil = 0,
	}
	hauls[id] = made
	return made
end

-- Web number `number` at `at` is taken up by `id`, to be pulled in `seconds`.
function redQueenHaul.Taut(id: number, number: number, at: Vector3, seconds: number)
	local ground = EnemiesController.GetCFrame(id)
	if not ground then return end
	local tempo = math.max(seconds, 0.05) / CLIP.PULL
	local taken = spiderFx.TakeWeb(at)
	local center = if taken then taken.Center else at
	local isLeft = ground:PointToObjectSpace(center).X > 0
	local isFew = fxBudget.Share() < 0.5 or not creatureFx.IsNear(center, Tune.WHOLE)
	local rings = if isFew then #RINGS_FEW else #RINGS_FULL
	local count = #SPOKES
	local knots = 1 + rings * count
	local web: TWeb = {
		Number = number,
		Taken = taken,
		Center = center + UP * 0.05,
		Radius = if taken then taken.Radius else 6,
		Color = (creatureFx.FloorAt(center)),
		IsLeft = isLeft,
		At = clock,
		Tempo = tempo,
		Cord = spiderFx.TakeThreads(Tune.CORD),
		Reel = spiderFx.TakeThreads(Tune.REEL),
		Net = spiderFx.TakeThreads(rings * count * 2),
		Brought = 0,
		Rings = rings,
		Knots = table.create(knots, center),
		Before = table.create(knots, center),
		Pins = table.create(count, center),
		TearsAt = table.create(count, 0),
		IsTorn = table.create(count, false),
		Spoke = table.create(knots, 0),
		Chord = table.create(knots, 0),
		Ways = table.create(count, UP),
		HauledAt = nil,
		From = center,
		To = center,
		Seconds = 1,
		HasHeaved = false,
		Caught = 0,
		GoneAt = nil,
		PulledAt = -10,
		Pull = 0,
		ScrapedAt = center,
		SlabAt = center,
		Hold = ground * Vector3.new(if isLeft then 3 else -3, 5, 8),
	}
	local frame = if taken then taken.Frame else CFrame.new(center)
	layNet(web, frame, unitOr((ground.Position - center) * FLAT, Vector3.zAxis))
	local webs = haulOf(id, tempo).Webs
	webs[#webs + 1] = web
end

-- The web `at` is on, or the nearest, that holds nobody yet.
local function webUnder(haul: THaul, at: Vector3): TWeb?
	local best, nearest = nil, Tune.NEAR
	for _, web in haul.Webs do
		if web.Caught ~= 0 or web.GoneAt then continue end
		local far = ((web.Center - at) * FLAT).Magnitude - web.Radius
		if far >= nearest then continue end
		best, nearest = web, far
	end
	return best
end

-- The pull: web number `target` (`kind` 0), or the character `target` (`kind` 1), is dragged from `from` to `to` over
-- `seconds`, both her heaves.
function redQueenHaul.Haul(id: number, kind: number, target: number, from: Vector3, to: Vector3, seconds: number)
	local haul = haulOf(id, 1)
	local length = math.max(seconds, 0.05)
	if not haul.HauledAt then
		haul.HauledAt, haul.Seconds = clock, length
	end
	if kind == 0 then
		for _, web in haul.Webs do
			if web.Number ~= target or web.HauledAt or web.GoneAt then continue end
			web.HauledAt = clock
			web.From, web.To, web.Seconds = web.Center, to, length
			pull(web, 1.3)
		end
		return
	end

	local isSelf = characterFrame.IsSelf(target)
	haul.Drags[#haul.Drags + 1] = {
		Target = target,
		IsSelf = isSelf,
		From = from,
		To = to,
		Seconds = length,
		At = clock,
		Share = 0,
		LookedAt = Vector3.zero,
		Color = nil,
	}
	local web = webUnder(haul, from)
	if web then web.Caught = target end
	if isSelf then fovPunch.Punch(6, 0.35) end
	redQueenSounds.Play("HaulCaught", from, id, { Volume = if isSelf then 1 else Tune.OTHERS })
	local feet = from + UP * 0.2
	local layers = throwAt(feet, to - from + UP * 8, (creatureFx.FloorAt(feet)))
	fxBudget.Emit(layers.Dust, 8, feet)
	fxBudget.Emit(layers.Grit, 12, feet)
	creatureFx.Shake(feet, 1.6, 40)
end

-- Her thread springs back to her; the net falls off whoever it held and thins away.
local function letGo(web: TWeb)
	if web.GoneAt then return end
	web.GoneAt = clock
	for s in web.IsTorn do
		web.IsTorn[s] = true
	end
	if web.Taken then
		web.Taken.Free()
		web.Taken = nil
	end
	local isBody = web.Caught ~= 0
	local at = web.Knots[1] + UP * (if isBody then 0.8 else 0.2)
	fxBudget.Emit(throwAt(at, nil).Flecks, if isBody then 26 else 9, at)
	if isBody then creatureFx.Shake(at, 0.8, 30) end
end

-- Whatever ends it for `id` (she dies, a scene takes her, she is gone): every web falls, everybody is let go now.
function redQueenHaul.Clear(id: number)
	local haul = hauls[id]
	if not haul then return end
	table.clear(haul.Drags)
	haul.Stamped, haul.Wound, haul.Heaved = #STAMPS, #WINDUP, #HEAVES
	redQueenSounds.Fade(haul.Dragging, Tune.DRAG_FADE)
	haul.Dragging = nil
	for _, web in haul.Webs do
		letGo(web)
	end
end

-- ============================== The drag of a body ==============================

local function isDown(target: number): boolean
	local entity = CharacterCore.GetCharacterByInstanceId(target)
	local health = if entity then World:get(entity, Components.CurrentHealth) else nil
	return health ~= nil and health <= 0
end

-- How far of `want` along `unit` (level) this client's body can go: up to a wall, a drop or a rise it cannot take; and how
-- much higher it has to stand there.
local function roomFor(at: Vector3, unit: Vector3, want: number): (number, number)
	local _, clear = sightCast(at, unit * (Tune.WALL + want))
	local move = math.min(want, clear - Tune.WALL)
	if move <= 0 then return 0, 0 end
	-- Down from the height of its middle, a little ahead of it, past the deepest drop.
	local floor = sightCast(at + unit * (move + 0.6), UP * -(Tune.FEET + Tune.FALL))
	if not floor or floor.Position.Y - (at.Y - Tune.FEET) > Tune.RISE then return 0, 0 end
	return move, math.max(floor.Position.Y + Tune.FEET - at.Y, 0)
end
redQueenHaul.RoomFor = roomFor

-- This client's own body brought along its line by this frame's share of the haul, and held against its own run.
local function dragSelf(drag: TDrag, root: BasePart, her: Vector3?, dt: number)
	local share = BossesCore.DragShare((clock - drag.At) / drag.Seconds)
	local hauled = ((drag.To - drag.From) * FLAT).Magnitude * (share - drag.Share)
	drag.Share = share

	local at = root.Position
	local way = (drag.To - at) * FLAT
	local left = way.Magnitude
	if left < 0.3 then return end
	local unit = way / left
	local against = math.max(-(root.AssemblyLinearVelocity * FLAT):Dot(unit), 0) * Tune.HELD * dt
	local want = math.min(hauled + against, left)
	if her then want = math.min(want, ((her - at) * FLAT).Magnitude - Tune.CLOSE_TO_HER) end
	if want <= 1e-4 then return end
	local move, lift = roomFor(at, unit, want)
	-- Up a rise as it comes to it, not in one frame.
	if move > 0 then
		root.CFrame += unit * move + UP * math.min(lift, move * 1.5)
	end
end

-- Whoever is dragged digs their heels in: the floor is ploughed under each.
local function digHeels(drag: TDrag, root: BasePart)
	local character = root.Parent
	local torso = if character then character:FindFirstChild("Torso") else nil
	if not character or not torso or not torso:IsA("BasePart") then return end
	local floorY = root.Position.Y - Tune.FEET
	if (root.Position - drag.LookedAt).Magnitude > Tune.LOOK_EVERY then
		drag.LookedAt = root.Position
		local color = creatureFx.FloorAt(root.Position - UP * Tune.FEET)
		-- On another floor they come up for a frame, and dig in again in its colour.
		local isNew = color ~= drag.Color
		drag.Color = color
		if isNew then return end
	end
	for _, name in LEGS do
		local leg = character:FindFirstChild(name)
		if leg and leg:IsA("BasePart") then clawFx.Claw(leg, floorY, torso.Color, "Heel") end
	end
end

-- Whether whoever `drag` holds is held on.
local function stepDrag(drag: TDrag, her: Vector3?, dt: number): boolean
	local root = characterFrame.RootOf(drag.Target)
	if not root or clock - drag.At >= drag.Seconds or isDown(drag.Target) then return false end
	digHeels(drag, root)
	if not drag.IsSelf then return true end
	-- A scene, a pod or a machine has them.
	if root.Anchored then return false end
	if dt > 0 then dragSelf(drag, root, her, dt) end
	return true
end

-- ============================== Each frame ==============================

-- What the floor gives up under what is dragged over it at `at`, going `way` (level).
local function scrape(web: TWeb, at: Vector3, way: Vector3, isBody: boolean)
	if (at - web.ScrapedAt).Magnitude < Tune.SCRAPE_EVERY then return end
	web.ScrapedAt = at
	if way.Magnitude < 1e-3 or not creatureFx.IsNear(at, Tune.SEEN) then return end
	local unit = way.Unit
	local layers = throwAt(at + UP * 0.15, unit + UP * 1.1, web.Color)
	fxBudget.Emit(layers.Grit, if isBody then 5 else 3, at)
	fxBudget.Emit(layers.Dust, if isBody then 2 else 1, at)
	fxBudget.Emit(layers.Flecks, 1, at)
	if (at - web.SlabAt).Magnitude < Tune.SLAB_EVERY / math.max(fxBudget.Share(), 0.4) then return end
	web.SlabAt = at
	web.Color = (creatureFx.FloorAt(at))
	-- The floor ploughed up either side of it; a web alone does half as much.
	local side = unit:Cross(UP)
	for _, sign in { -1, 1 } do
		if not isBody and random:NextNumber() < 0.5 then continue end
		local spot = at + side * (sign * random:NextNumber(Tune.SLAB_OUT.Min, Tune.SLAB_OUT.Max))
		brokenFloor.Push(
			creatureFx.Slabs(),
			creatureFx.Rubble()[1],
			web.Color,
			spot,
			spot + side * sign + UP * 1.2,
			0,
			Tune.SLAB_HOLD
		)
	end
end

-- The rim tearing off the floor, `age` into the drag.
local function tearRim(web: TWeb, age: number)
	for s, at in web.TearsAt do
		if web.IsTorn[s] or age < at then continue end
		web.IsTorn[s] = true
		-- One in two shows: it is all torn in a sixth of a second.
		if s % 2 == 0 then continue end
		local spot = web.Pins[s]
		local layers = throwAt(spot, (web.Hold - spot) * FLAT + UP * 14, web.Color)
		fxBudget.Emit(layers.Grit, 3, spot)
		fxBudget.Emit(layers.Flecks, 3, spot)
		if s % 4 == 1 then fxBudget.Emit(layers.Dust, 2, spot) end
	end
end

-- Taken up and not pulled yet, `t` into her clip: the slack snaps out of its thread, then its middle is held off the floor
-- toward her (`unit`), trembling harder and harder. Where its middle is.
local function strainWeb(web: TWeb, t: number, unit: Vector3): Vector3
	if t < CLIP.TAUT then return web.Center end
	if web.Pull == 0 then
		pull(web, 1)
		local layers = throwAt(web.Center + UP * 0.3, unit + UP * 0.4, web.Color)
		fxBudget.Emit(layers.Dust, 5, web.Center)
		fxBudget.Emit(layers.Flecks, 6, web.Center)
		for s, way in web.Ways do
			if way:Dot(unit) > Tune.LOOSE_SIDE then web.IsTorn[s] = true end
		end
	end
	local up = smooth((t - CLIP.TAUT) / 0.12)
	local strain = math.clamp((t - CLIP.TAUT) / (CLIP.PULL - CLIP.TAUT), 0, 1)
	local tremble = math.sin(clock * Tune.TREMBLE_HZ * 2 * math.pi + web.Number) * Tune.TREMBLE * strain
	-- Its picture goes as the net comes up off it.
	if web.Taken then web.Taken.Fade(smooth((t - CLIP.TAUT) / 0.2)) end
	return web.Center + (unit * 0.8 + UP) * ((Tune.LIFT * (0.55 + 0.45 * strain) + tremble) * up)
end

-- On its way to her, `age` into the drag, with `body` in it. Where its middle is.
local function dragWeb(web: TWeb, age: number, unit: Vector3, body: BasePart?): Vector3
	tearRim(web, age)
	if web.Taken then
		web.Taken.Free()
		web.Taken = nil
	end

	local along = web.From:Lerp(web.To, BossesCore.DragShare(age / web.Seconds))
	local feet = if body then body.Position - UP * (Tune.FEET - 0.1) else along
	scrape(web, feet, (web.To - web.From) * FLAT, body ~= nil)
	if not web.HasHeaved and age / web.Seconds >= CLIP.HEAVE_2 then
		web.HasHeaved = true
		pull(web, 1.5)
		local layers = throwAt(feet, unit + UP * 0.8, web.Color)
		fxBudget.Emit(layers.Dust, 6, feet)
		fxBudget.Emit(layers.Grit, 9, feet)
		fxBudget.Emit(layers.Bars, 5, feet)
		if body then creatureFx.Shake(feet, 1.3, 40) end
		if body and characterFrame.IsSelf(web.Caught) then fovPunch.Punch(7, 0.35) end
	end
	-- In front of whoever is in it, at the waist: that is where the thread is seen to have them.
	if body then return body.Position + unit * 1.35 - UP * 0.4 end
	return along + UP * (Tune.RIDE + (Tune.LIFT - Tune.RIDE) * math.max(1 - age / 0.3, 0))
end

local function stepWeb(id: number, web: TWeb, jaws: Vector3?, dt: number): boolean
	local t = (clock - web.At) / web.Tempo
	local hold = holdOf(id, web)
	local unit = unitOr((hold - web.Knots[1]) * FLAT, Vector3.zAxis)
	local hauledAt = web.HauledAt
	local age = if hauledAt then clock - hauledAt else 0
	if hauledAt then
		if age >= web.Seconds then letGo(web) end
	elseif t > CLIP.PULL + Tune.LATE then
		letGo(web)
	end

	local root = if web.Caught ~= 0 then characterFrame.RootOf(web.Caught) else nil
	local gone = web.GoneAt
	local floorY = web.Center.Y
	local middle, closed, bunched
	local thin = smooth((t - CLIP.TAKE_UP) / (CLIP.TAUT - CLIP.TAKE_UP))
	if gone then
		local u = (clock - gone) / Tune.GONE
		if u >= 1 then return false end
		thin *= 1 - u * u
		-- What held it up is gone: it drops where it is.
		if root then floorY = root.Position.Y - Tune.FEET + 0.08 end
		middle = web.Knots[1]
		middle = Vector3.new(middle.X, math.max(middle.Y - 16 * dt, floorY), middle.Z)
		closed, bunched = 0, if root then 0 else 1
	elseif hauledAt then
		middle = dragWeb(web, age, unit, root)
		if root then
			floorY = root.Position.Y - Tune.FEET + 0.08
			closed, bunched = smooth(age / Tune.CLOSE_SECONDS), 0
		else
			-- The floor under it runs from where it lay to where it is brought.
			floorY = middle.Y - Tune.RIDE
			closed, bunched = 0, smooth(age / Tune.BUNCH_SECONDS)
		end
	else
		middle = strainWeb(web, t, unit)
		closed, bunched = 0, 0
	end

	if thin > 0 and dt > 0 then
		local steps = math.clamp(math.round(dt / Tune.STEP), 1, Tune.STEPS)
		local from = web.Knots[1]
		for step = 1, steps do
			local at = from:Lerp(middle, step / steps)
			stepNet(web, at, floorY, dt / steps, if root then root.CFrame else nil, closed, bunched)
		end
	end
	if thin > 0 then
		drawNet(web, thin)
	else
		bringNet(web, t / (CLIP.TAKE_UP * 0.9))
	end
	drawCord(web, t, hold, jaws)
	return true
end

-- Her feet driven into the floor as she braces, on her clip's beats.
local function stepStamps(id: number, haul: THaul)
	local stamp = STAMPS[haul.Stamped + 1]
	if not stamp or (clock - haul.At) / haul.Tempo < stamp.At then return end
	haul.Stamped += 1
	-- A blade's point is a spot on its last bone, not a bone.
	local blade, at = spiderLegs.BladePoint(stamp.Tip)
	local tip = if blade and at then bonePoint(id, blade, at) else nil
	if not tip then return end
	local floor, normal, color = trexFx.FloorUnder(tip)
	if not floor then return end
	redQueenSounds.Play("Digs", floor, id)
	spiderFx.Tick(floor, normal, color)
	local layers = throwAt(floor + UP * 0.2, nil, color)
	fxBudget.Emit(layers.Dust, 4, floor)
	fxBudget.Emit(layers.Grit, 4, floor)
end

-- Where the web nearest whoever this client watches is held: it is theirs they have to hear.
local function nearestWeb(haul: THaul): Vector3?
	local focus = Workspace.CurrentCamera.Focus.Position
	local best, nearest = nil, math.huge
	for _, web in haul.Webs do
		local far = (web.Knots[1] - focus).Magnitude
		if far >= nearest then continue end
		best, nearest = web.Knots[1], far
	end
	return best
end

-- What is due to be heard of it now.
local function hear(id: number, haul: THaul)
	local at = nearestWeb(haul)
	if not at then return end
	local beat = WINDUP[haul.Wound + 1]
	while beat and clock - haul.At >= beat.At * haul.Tempo and not haul.HauledAt do
		haul.Wound += 1
		local ends = beat.Ends
		local left = if ends then haul.At + ends * haul.Tempo - clock else 0
		redQueenSounds.Play(beat.Cue, at, id, {
			Skipped = if ends then math.max(redQueenSounds.Build(beat.Cue) - left, 0) else nil,
		})
		beat = WINDUP[haul.Wound + 1]
	end

	local hauledAt = haul.HauledAt
	if not hauledAt then return end
	if haul.Dragging and clock >= haul.DragsUntil then
		redQueenSounds.Fade(haul.Dragging, Tune.DRAG_FADE)
		haul.Dragging = nil
	end
	local heave = HEAVES[haul.Heaved + 1]
	while heave and clock - hauledAt >= heave.At * haul.Seconds do
		haul.Heaved += 1
		local sound = redQueenSounds.Play(heave.Cue, at, id, {
			Follow = function()
				return nearestWeb(haul)
			end,
		})
		if heave.Until then
			haul.Dragging, haul.DragsUntil = sound, hauledAt + heave.Until * haul.Seconds
		end
		heave = HEAVES[haul.Heaved + 1]
	end
end

local function freeWeb(web: TWeb)
	spiderFx.FreeThreads(web.Cord)
	spiderFx.FreeThreads(web.Reel)
	spiderFx.FreeThreads(web.Net)
end

-- Once a frame for each of her, after her bones are posed, `dt` of the enemies' time.
function redQueenHaul.Step(id: number, dt: number)
	if steppedAt ~= TimeCore.EnemyClock then
		steppedAt = TimeCore.EnemyClock
		clock += dt
	end
	local haul = hauls[id]
	if not haul then return end

	stepStamps(id, haul)
	hear(id, haul)
	local ground = EnemiesController.GetCFrame(id)
	local drags, webs = haul.Drags, haul.Webs
	for i = #drags, 1, -1 do
		local drag = drags[i]
		if stepDrag(drag, if ground then ground.Position else nil, dt) then continue end
		-- Out of the net before its end (down, gone, in a scene): it falls where they were.
		for _, web in webs do
			if web.Caught == drag.Target then letGo(web) end
		end
		drags[i] = drags[#drags]
		drags[#drags] = nil
	end

	local jaws = bonePoint(id, "Head", CLIP.JAWS)
	for i = #webs, 1, -1 do
		if stepWeb(id, webs[i], jaws, dt) then continue end
		freeWeb(webs[i])
		webs[i] = webs[#webs]
		webs[#webs] = nil
	end
	if #webs == 0 and #drags == 0 and haul.Stamped >= #STAMPS then hauls[id] = nil end
end

-- Once a frame with none of her there: what was let go falls to its end. Whether anything of it is left.
function redQueenHaul.StepAfter(dt: number): boolean
	for id in hauls do
		redQueenHaul.Step(id, dt)
	end
	return next(hauls) ~= nil
end

return redQueenHaul
