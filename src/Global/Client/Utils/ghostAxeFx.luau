-- The Ghost Axe as it is seen (minotaurFx's kit, VFX.md 66): a ghost of the Double Axe's own model that comes up out
-- of the floor in front of its caster and stands over them, growing in jumps (it gathers, then pops a size bigger
-- and hot, GhostAxeCore's JUMPS times), a rectangle on the floor under where it will lie growing with it (drawn as
-- an enemy's line warning is: its outline pulsing, its fill sweeping to full as it grows, its edge a fence of rising
-- pixels), then the axe tipped back a beat and brought down flat onto the rectangle: a
-- burst where its head lands, pillars of pixels and the floor broken up along its edges, a glowing gash down its
-- middle, and the ghost breaking up.
-- The axe is as long as its rectangle and its blades as wide, so what it covers is what it crushes.
-- A drawn thing is written only when it changes: the rectangle while the axe grows or its caster moves.
-- The rectangle is minotaurFx's warning, drawn as an enemy's line warning is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local floorWarning = require(script.Parent.floorWarning)
local minotaurFx = require(script.Parent.minotaurFx)
local paintedShapes = require(script.Parent.paintedShapes)
local GhostAxeCore = require(ReplicatedStorage.GlobalShared.Core.GhostAxeCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local ghostAxeFx = {}

-- Called as an axe lands: its caster, the rectangle's middle on the floor, its flat way, length and half width.
ghostAxeFx.OnLanded =
	nil :: ((casterId: number, middle: Vector3, way: Vector3, length: number, halfWidth: number) -> ())?
-- Called as an axe jumps a size: its caster and which jump it is (1 to GhostAxeCore's JUMPS).
ghostAxeFx.OnJumped = nil :: ((casterId: number, jump: number) -> ())?

local AxeTune = GhostAxeCore.Tune
local Look = floorWarning.Look
local UP = Vector3.yAxis

local Tune = table.freeze({
	RISE = {
		Pool = NumberRange.new(1, 1),
		Slit = NumberRange.new(2, 3),
		Bars = NumberRange.new(5, 7),
		Embers = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
	},
	BREAK = { Pixels = NumberRange.new(6, 9), Embers = NumberRange.new(6, 8), Shade = NumberRange.new(3, 4) },
	-- A jump's pop: its first frame long bars up the haft, light and dark.
	JUMP = {
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(1, 2),
		Bars = NumberRange.new(4, 6),
		Embers = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 5),
	},
	FENCE = { Pixels = NumberRange.new(1, 1) },
	PILLAR = {
		Core = NumberRange.new(1, 1),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Dust = NumberRange.new(1, 2),
	},
	ERUPT = {
		Chips = NumberRange.new(3, 5),
		Puffs = NumberRange.new(2, 3),
		Sparks = NumberRange.new(3, 5),
		Flames = NumberRange.new(3, 5),
	},
	-- The ghost: the Double Axe in its own pixels turned to fire (the kit's `Axe`, one unit long down its haft), drawn
	-- in its white-hot paint (`AxeHot`) while a jump's heat is over JUMP_WHITE and over the fall's last FALL_WHITE;
	-- its light rises HEAT_LIGHT with its heat.
	JUMP_WHITE = 0.62,
	FALL_WHITE = 0.12,
	HEAT_LIGHT = 0.55,
	-- Half as thick as its haft is long: what it lies on the floor with.
	THICK = 0.047,
	-- The fire burning behind its blades while it stands: where on the axe (along the haft from its middle, across the
	-- blades), how far over from upright (degrees), how tall for its length and how wide.
	FLAMES = {
		{ Shape = "Deep1", Along = -0.36, Across = 0, Tip = 0, Tall = 0.034, Wide = 0.034 },
		{ Shape = "Deep2", Along = -0.33, Across = 0.13, Tip = 16, Tall = 0.04, Wide = 0.034 },
		{ Shape = "Deep2", Along = -0.33, Across = -0.13, Tip = -16, Tall = 0.04, Wide = 0.034 },
		{ Shape = "Deep3", Along = -0.22, Across = 0.17, Tip = 34, Tall = 0.042, Wide = 0.034 },
		{ Shape = "Deep3", Along = -0.22, Across = -0.17, Tip = -34, Tall = 0.042, Wide = 0.034 },
	},
	FLAME_LICK = 0.18,
	-- Coming down, its head tears three trails along the circle it falls on (across the blades, how far down the haft,
	-- how wide): ARCS are their lengths in degrees, the longest it has swept shown; once it has landed they run out over
	-- ARC_GONE.
	ARC_AT = { { 0, 0.97, 1 }, { 0.19, 0.83, 1.15 }, { -0.19, 0.83, 1.15 } },
	ARCS = { 16, 32, 52, 74 },
	ARC_GONE = 0.16,
	-- The hole it comes up out of and stamps at each jump: a ring of spikes (how many, how tall, how far out).
	-- No rock: the game breaks none here, and it stood between the body and the camera.
	RISE_RING = { 7, 3.2, 1.9 },
	JUMP_RINGS = { { 8, 4, 2.4 }, { 9, 5.4, 3 }, { 11, 7, 3.6 } },
	-- The pieces it breaks into (PIECE_AT: where each `Piece` sits on an axe one unit long), flung up and out, spinning,
	-- gone in PIECE_LIFE.
	PIECE_AT = {
		Vector3.new(-0.4413, -0.1795, 0.0),
		Vector3.new(-0.2906, -0.1453, 0.0),
		Vector3.new(-0.2387, -0.1453, 0.0),
		Vector3.new(-0.1351, -0.1538, 0.0),
		Vector3.new(-0.3291, 0.0, 0.0),
		Vector3.new(-0.1966, 0.0, 0.0),
		Vector3.new(0.0855, 0.0, 0.0),
		Vector3.new(0.359, 0.0, 0.0),
		Vector3.new(-0.4413, 0.1795, 0.0),
		Vector3.new(-0.334, 0.1453, 0.0),
		Vector3.new(-0.2308, 0.1453, 0.0),
		Vector3.new(-0.1351, 0.141, 0.0),
	},
	PIECE_UP = NumberRange.new(26, 46),
	PIECE_OUT = NumberRange.new(4, 16),
	PIECE_LIFE = NumberRange.new(0.6, 0.85),
	-- It comes up out of the floor over RISE_SECONDS, past where it stands and back; standing, its butt hovers HOVER
	-- studs over the floor (times the caster's size), it leans LEAN radians back over its caster and sways SWAY at
	-- SWAY_RATE, bobbing BOB studs.
	RISE_SECONDS = 0.32,
	RISE_OVERSHOOT = 1.6,
	HOVER = 1.4,
	LEAN = 0.2,
	SWAY = 0.035,
	SWAY_RATE = 2.3,
	BOB = 0.3,
	-- A jump: over the JUMP_WIND before it the axe gathers (JUMP_SQUEEZE of its size smaller, JUMP_GLOW of the way to
	-- its heat), then pops to its new size over JUMP_SECONDS, JUMP_OVERSHOOT past it and back, hot for JUMP_FLASH (the
	-- rectangle's outline as hot), rocked JUMP_ROCK radians further back and hopped JUMP_HOP studs (times the caster's
	-- size), its embers thrown off (JUMP_EMBERS for the first, as many again for each after) and a light at its foot
	-- (JUMP_LIGHT of a blow's for the first, JUMP_LIGHT_MORE more a jump). The last jump keeps READY_HEAT of its heat:
	-- the axe is ready.
	JUMP_WIND = 0.16,
	JUMP_SQUEEZE = 0.07,
	JUMP_GLOW = 0.4,
	JUMP_SECONDS = 0.2,
	JUMP_OVERSHOOT = 2.6,
	JUMP_FLASH = 0.24,
	JUMP_ROCK = 0.16,
	JUMP_HOP = 0.9,
	JUMP_EMBERS = 14,
	JUMP_LIGHT = 0.22,
	JUMP_LIGHT_MORE = 0.14,
	READY_HEAT = 0.35,
	-- Coming down: tipped a further WIND radians back over the first WIND_SHARE of the fall, then down faster and
	-- faster onto the floor.
	WIND = 0.3,
	WIND_SHARE = 0.34,
	-- Embers off it a second while it stands, by how grown it is (the least, the most).
	MOTE_RATE = NumberRange.new(10, 44),
	FLAME_RATE = NumberRange.new(6, 30),
	-- The rectangle is a floor warning in the class's colour (floorWarning, minotaurFx.WARNING: it pops in, its outline
	-- pulses faster as the axe grows,
	-- its fill sweeps to full as it finishes growing, it heats as the axe falls and flashes as it lands). Its edge also
	-- throws a fence of pixels (FENCE_RATE a second by how grown the axe is, FENCE_JUMP at once at a jump, FENCE_LAND as
	-- it lands).
	FENCE_RATE = NumberRange.new(14, 40),
	FENCE_JUMP = 14,
	FENCE_LAND = 22,
	-- Landed, the ghost lies white-hot for LIE_SECONDS, cools over BREAK_SECONDS and bursts into its pieces, its light
	-- thrown from BREAK_POINTS places along it: on the hit, never lying there first.
	LIE_SECONDS = 0.05,
	BREAK_SECONDS = 0.05,
	BREAK_POINTS = 6,
	-- The blow: a burst where the head lands (HEAD_AT of the rectangle's length from its near end), HEAD_RADIUS of
	-- its half width out. The floor breaks as the game's does: slabs outside both long edges every BANK_EVERY studs and
	-- across the far end, bigger toward the head (the first of BANK_WIDTHS widths at the near end), the wave running
	-- from the caster's end at WAVE_SPEED studs a second. Between them, every SPIKE_EVERY studs (times how long the axe
	-- is), a spike (SPIKE_TALL), and in the far end's gaps the CROWN (where, as shares of the half width). The mark it
	-- leaves cools over MARK_LIFE. Bricks from BRICK_POINTS places.
	HEAD_AT = 0.76,
	HEAD_RADIUS = 1.15,
	WAVE_SPEED = 240,
	PILLAR_EVERY = 4,
	PILLAR_SIZE = NumberRange.new(0.6, 1.5),
	PILLARS_MOST = 16,
	BANK_EVERY = 3.6,
	BANK_OUT = 0.9,
	BANK_LEAN = 1.6,
	BANK_HOLD = 1,
	BANK_WIDTHS = 5,
	BANK_SHAPES = 4,
	SPIKE_EVERY = 5.4,
	SPIKE_OUT = 0.2,
	SPIKE_TALL = NumberRange.new(3.6, 9.5),
	-- Nearly upright: leaned out further, their points stood past what the blow is dealt to.
	SPIKE_LEAN = 8,
	SPIKE_HOLD = 0.42,
	CROWN = { -1.02, -0.35, 0.35, 1.02 },
	CROWN_TALL = 11,
	MARK_LIFE = 2.6,
	BRICK_POINTS = 3,
	BRICKS_EACH = 4,
})

type TAxe = {
	Root: BasePart,
	-- How many times their own body the caster is, how long the axe grows, and its rectangle at full size.
	Size: number,
	GrowSeconds: number,
	Length: number,
	HalfWidth: number,
	From: number,
	-- The jumps it has made, the age it made the last at, and the share of its full size it was drawn at as it did.
	Jumps: number,
	JumpAge: number,
	JumpFrom: number,
	-- Game seconds since it rose, and since it was brought down (nil while it stands).
	Age: number,
	FallAge: number?,
	FallSeconds: number,
	-- The way its caster's own client aims it (nil: the way the body faces).
	Aim: Vector3?,
	-- The feet it stands at, the flat way it will fall, and the rectangle's length and half width now (all fixed once it
	-- is brought down).
	Feet: Vector3,
	Way: Vector3,
	Long: number,
	Half: number,
	-- Landed: the os.clock it did.
	LandedAt: number?,
	-- The ghost and its white-hot twin (one shown at a time), its fire, and its trails by length.
	Cold: paintedShapes.TRider?,
	Hot: paintedShapes.TRider?,
	IsHot: boolean,
	Flames: { paintedShapes.TRider },
	Arcs: { { paintedShapes.TRider } },
	Boxed: number,
	Motes: minotaurFx.TRider?,
	Rect: floorWarning.TFlat,
	-- The fence's pixels owed (a rate over frames of any length).
	FenceOwed: number,
}

local axes: { [number]: TAxe } = {}
local random = Random.new()

-- 0 to 1 past 1 and back: `overshoot` is how hard.
local function backOut(share: number, overshoot: number): number
	local t = share - 1
	return 1 + (overshoot + 1) * t * t * t + overshoot * t * t
end

-- Spikes driven up round the axe's foot: `spec` is how many, how tall and how far out; none on the side the caster
-- stands (back along the flat unit `way`).
local function ringOfSpikes(foot: Vector3, way: Vector3, spec: { number }, size: number)
	local count, tall, out = spec[1], spec[2], spec[3]
	for index = 1, count do
		local angle = (index + random:NextNumber(-0.2, 0.2)) / count * 2 * math.pi
		local to = Vector3.new(math.cos(angle), 0, math.sin(angle))
		if to:Dot(way) < -0.45 then continue end
		minotaurFx.Spike(
			foot + to * (out * size),
			to,
			24 + random:NextNumber(-5, 6),
			tall * size * (if index % 2 == 0 then 1 else 0.68) * random:NextNumber(0.9, 1.1),
			random:NextNumber(0, 0.03),
			0.2,
			0.28
		)
	end
end

-- A ghost axe rises over character `casterId` (their `root`): it grows for `growSeconds` to a rectangle `length` long
-- and `halfWidth` either side, starting `from` ahead of their feet; `size` is how many times their own body they are.
function ghostAxeFx.Raise(
	casterId: number,
	root: BasePart,
	growSeconds: number,
	length: number,
	halfWidth: number,
	from: number,
	size: number
)
	ghostAxeFx.Drop(casterId)
	local cold = paintedShapes.Take(minotaurFx.Shapes, minotaurFx.Shape("Axe"))
	local hot = paintedShapes.Take(minotaurFx.Shapes, minotaurFx.Shape("AxeHot"))
	if cold then paintedShapes.Hide(cold) end
	if hot then paintedShapes.Hide(hot) end
	local flames, arcs = {}, {}
	for _, spec in Tune.FLAMES do
		local rider = paintedShapes.Take(minotaurFx.Shapes, minotaurFx.Shape(spec.Shape))
		if not rider then break end
		paintedShapes.Hide(rider)
		flames[#flames + 1] = rider
	end
	local feet = minotaurFx.Floor(root.Position)
	local look = root.CFrame.LookVector
	local way = Vector3.new(look.X, 0, look.Z)
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis
	local motes = if cold then minotaurFx.Ride("GhostMotes", cold.Mover.Part, Vector3.one, CFrame.identity) else nil
	axes[casterId] = {
		Root = root,
		Size = size,
		GrowSeconds = growSeconds,
		Length = length,
		HalfWidth = halfWidth,
		From = from,
		Jumps = 0,
		JumpAge = -math.huge,
		JumpFrom = AxeTune.START,
		Age = 0,
		FallAge = nil,
		FallSeconds = AxeTune.SLAM_SECONDS,
		Aim = nil,
		Feet = feet,
		Way = way,
		Long = 0,
		Half = 0,
		LandedAt = nil,
		Cold = cold,
		Hot = hot,
		IsHot = false,
		Flames = flames,
		Arcs = arcs,
		Boxed = 0,
		Motes = motes,
		Rect = floorWarning.NewFlat("GhostRect", ETelegraphs.Line, 0, minotaurFx.Folder()),
		FenceOwed = 0,
	}
	local foot = minotaurFx.Floor(feet + way * from)
	minotaurFx.Burst("GhostRise", Tune.RISE, foot, UP, minotaurFx.Sized(size))
	ringOfSpikes(foot, way, Tune.RISE_RING, size)
end

-- The caster's own client aims `casterId`'s axe along the flat unit `way` while it stands.
function ghostAxeFx.Aim(casterId: number, way: Vector3)
	local axe = axes[casterId]
	if axe and not axe.FallAge then axe.Aim = way end
end

-- How grown `casterId`'s standing axe is (0 to 1), or nil when they have none standing.
function ghostAxeFx.Growth(casterId: number): number?
	local axe = axes[casterId]
	if not axe or axe.FallAge then return nil end
	return GhostAxeCore.Growth(axe.Age, axe.GrowSeconds)
end

-- `casterId`'s axe is brought down: from `feet` along the flat unit `way` onto a rectangle starting `from` ahead,
-- `length` long and `halfWidth` either side, landing in `seconds`.
function ghostAxeFx.Slam(
	casterId: number,
	feet: Vector3,
	way: Vector3,
	from: number,
	length: number,
	halfWidth: number,
	seconds: number
)
	local axe = axes[casterId]
	if not axe or axe.FallAge then return end
	axe.FallAge = axe.Age
	axe.FallSeconds = seconds
	axe.Feet = minotaurFx.Floor(feet)
	axe.Way = way
	axe.From = from
	axe.Long = length
	axe.Half = halfWidth
end

-- The rectangle `casterId`'s falling axe comes down on is made the one the server deals: `from` ahead of the feet,
-- `length` long and `halfWidth` either side.
function ghostAxeFx.Fit(casterId: number, from: number, length: number, halfWidth: number)
	local axe = axes[casterId]
	if not axe or not axe.FallAge or axe.LandedAt then return end
	axe.From = from
	axe.Long = length
	axe.Half = halfWidth
end

local function dropFlames(axe: TAxe)
	for _, flame in axe.Flames do
		paintedShapes.Give(minotaurFx.Shapes, flame)
	end
	table.clear(axe.Flames)
end

local function dropArcs(axe: TAxe)
	for _, set in axe.Arcs do
		for _, arc in set do
			paintedShapes.Give(minotaurFx.Shapes, arc)
		end
	end
	table.clear(axe.Arcs)
end

local function dropAxe(axe: TAxe)
	dropFlames(axe)
	local cold, hot = axe.Cold, axe.Hot
	if cold then paintedShapes.Give(minotaurFx.Shapes, cold) end
	if hot then paintedShapes.Give(minotaurFx.Shapes, hot) end
	axe.Cold, axe.Hot = nil, nil
end

local function dropShapes(axe: TAxe)
	dropAxe(axe)
	dropArcs(axe)
end

local function release(axe: TAxe)
	dropShapes(axe)
	local motes = axe.Motes
	if motes then minotaurFx.Unride(motes, 0) end
	floorWarning.FreeFlat(axe.Rect)
end

-- Gone at once, with nothing dealt.
function ghostAxeFx.Drop(casterId: number)
	local axe = axes[casterId]
	if not axe then return end
	axes[casterId] = nil
	release(axe)
end

-- The rectangle drawn from the axe's feet along its way: its outline at `scale`, `bodyClear` clear in `bodyTint`,
-- its fill swept `filled` of the way along it in `sweepTint` (floorWarning.FillTint's).
local function drawRect(
	axe: TAxe,
	scale: number,
	bodyTint: Color3,
	bodyClear: number,
	filled: number,
	sweepTint: Color3
)
	if axe.Long <= 0 or axe.Half <= 0 then return end
	local way = axe.Way
	local frame = CFrame.fromMatrix(axe.Feet + way * axe.From, UP:Cross(way), UP)
	floorWarning.DrawFlat(axe.Rect, frame, axe.Long, axe.Half * 2, scale, bodyTint, bodyClear, filled, sweepTint, 0)
end

-- `count` of the fence's pixels thrown up off the rectangle's outline at points round it.
local function fence(axe: TAxe, count: number)
	local feet, way, long, half = axe.Feet, axe.Way, axe.Long, axe.Half
	if long <= 0 or half <= 0 then return end
	local side = Vector3.new(-way.Z, 0, way.X)
	local near = feet + way * axe.From
	local around = 2 * (long + 2 * half)
	for _ = 1, count do
		-- A point round the outline, the long sides and the ends by their lengths.
		local along = random:NextNumber(0, around)
		local at
		if along < long then
			at = near + way * along - side * half
		elseif along < 2 * long then
			at = near + way * (along - long) + side * half
		elseif along < 2 * long + 2 * half then
			at = near + side * (along - 2 * long - half)
		else
			at = near + way * long + side * (along - 2 * long - 3 * half)
		end
		minotaurFx.Burst("Fence", Tune.FENCE, at, UP)
	end
end

-- The ghost posed: its butt at `pivot`, its haft `tilt` radians off upright toward the axe's way, `long` long; `heat` 0
-- to 1 is how bright, `isHot` its white-hot paint, `fire` how much of its flames stand behind it (0 none).
local function pose(axe: TAxe, pivot: Vector3, tilt: number, long: number, heat: number, isHot: boolean, fire: number)
	local cold, hot = axe.Cold, axe.Hot
	if not cold or not hot then return end
	local way = axe.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local haft = UP * math.cos(tilt) + way * math.sin(tilt)
	-- The model's own frame: +X down the haft to the butt, +Y across the blades, its faces along Z.
	local frame = CFrame.fromMatrix(pivot + haft * (long / 2), -haft, side)
	if axe.IsHot ~= isHot then
		axe.IsHot = isHot
		paintedShapes.Hide(if isHot then cold else hot)
	end
	paintedShapes.Place(if isHot then hot else cold, frame, Vector3.one * long, 1 + Tune.HEAT_LIGHT * heat)
	local motes = axe.Motes
	if motes and math.abs(long - axe.Boxed) > long * 0.1 then
		axe.Boxed = long
		minotaurFx.Refit(motes, Vector3.new(long, long * 0.45, 1), CFrame.identity)
	end

	local now = os.clock()
	for index, flame in axe.Flames do
		if fire <= 0.01 then
			paintedShapes.Hide(flame)
			continue
		end
		local spec = Tune.FLAMES[index]
		local beat = now * 12 + index * 1.7
		local tip = math.rad(spec.Tip) + 0.06 * math.sin(beat * 0.5)
		-- Behind its blades as its caster sees them, streaming up off them.
		local up = haft * math.cos(tip) + side * math.sin(tip) + way * 0.06
		local at = frame * Vector3.new(spec.Along * long, spec.Across * long, 0) + way * (long * 0.045)
		local tall = spec.Tall
			* long
			* fire
			* (1 + Tune.FLAME_LICK * (0.6 * math.sin(beat) + 0.4 * math.sin(beat * 1.7)))
		paintedShapes.Place(
			flame,
			paintedShapes.Along(at, up, index),
			Vector3.new(spec.Wide * long, math.max(tall, 0.01), spec.Wide * long),
			1 + 0.4 * heat
		)
	end
end

-- The trails off the falling head: the longest of them it has `swept` (degrees), along the circle round `pivot`, the
-- haft `tilt` off upright and `long` long.
local function layArcs(axe: TAxe, pivot: Vector3, tilt: number, long: number, swept: number)
	if #axe.Arcs == 0 then
		for length = 1, #Tune.ARCS do
			local set = {}
			for index = 1, #Tune.ARC_AT do
				local rider = paintedShapes.Take(minotaurFx.Shapes, minotaurFx.Shape(`Arc{length}`))
				if not rider then break end
				paintedShapes.Hide(rider)
				set[index] = rider
			end
			axe.Arcs[length] = set
		end
	end
	local shown = 0
	for length, degrees in Tune.ARCS do
		if swept >= degrees * 0.8 then shown = length end
	end
	local way = axe.Way
	local side = Vector3.new(-way.Z, 0, way.X)
	local haft = UP * math.cos(tilt) + way * math.sin(tilt)
	local behind = UP * math.sin(tilt) - way * math.cos(tilt)
	for length, set in axe.Arcs do
		for index, arc in set do
			if length ~= shown then
				paintedShapes.Hide(arc)
				continue
			end
			local spec = Tune.ARC_AT[index]
			local across = haft:Cross(behind)
			local frame = CFrame.fromMatrix(pivot + side * (spec[1] * long), across, haft, behind)
			paintedShapes.Place(arc, frame, Vector3.new(spec[3], spec[2], spec[2]) * long, 1.1)
		end
	end
end

-- The spikes of an axe landed along its rectangle (BreakFloor's), up both long edges and across the far end: between
-- the game's slabs, never in their place (the user's, 2026-12-17).
local function raiseSpikes(near: Vector3, way: Vector3, long: number, half: number)
	if not minotaurFx.IsNear(near + way * (long / 2)) then return end
	local side = Vector3.new(-way.Z, 0, way.X)
	local grow = math.clamp(long / 24, 0.45, 2)
	local banks = math.max(math.floor(long / Tune.BANK_EVERY), 1)
	local every = math.max(math.round(Tune.SPIKE_EVERY * grow / Tune.BANK_EVERY / minotaurFx.SpikeShare()), 1)
	for sign = -1, 1, 2 do
		for index = random:NextInteger(0, every - 1), banks - 1, every do
			local share = (index + 0.5) / banks
			local tall = (Tune.SPIKE_TALL.Min + (Tune.SPIKE_TALL.Max - Tune.SPIKE_TALL.Min) * share) * grow
			minotaurFx.Spike(
				(minotaurFx.Floor(near + way * (long * share) + side * (sign * (half + Tune.SPIKE_OUT)))),
				side * sign,
				Tune.SPIKE_LEAN + random:NextNumber(-6, 6),
				tall * random:NextNumber(0.85, 1.15),
				long * share / Tune.WAVE_SPEED,
				Tune.SPIKE_HOLD + random:NextNumber(0, 0.15),
				0.32
			)
		end
	end
	for _, across in Tune.CROWN do
		minotaurFx.Spike(
			(minotaurFx.Floor(near + way * (long - 0.2) + side * (across * half))),
			(way + side * (across * 0.6)).Unit,
			7 + random:NextNumber(-3, 3),
			Tune.CROWN_TALL * grow * (1 - 0.4 * math.abs(across)) * random:NextNumber(0.9, 1.1),
			long / Tune.WAVE_SPEED,
			Tune.SPIKE_HOLD + random:NextNumber(0.05, 0.2),
			0.34
		)
	end
end

-- The floor an axe landed along its rectangle (from `near`, `long` along the flat unit `way`, `half` either side, the
-- floor in `color`) breaks: outside both edges and across the far end, bigger toward the head (the blow's force is
-- the head's), and its bricks thrown; in `into` (another world's pools: minotaurFx.TRubble) or the match's.
function ghostAxeFx.BreakFloor(
	near: Vector3,
	way: Vector3,
	long: number,
	half: number,
	color: Color3,
	into: minotaurFx.TRubble?
)
	local side = Vector3.new(-way.Z, 0, way.X)
	local chunks = minotaurFx.Chunks()
	if #chunks > 0 then
		local shapes = Tune.BANK_SHAPES
		local out = half + Tune.BANK_OUT
		local banks = math.max(math.floor(long / Tune.BANK_EVERY), 1)
		for index = 0, banks do
			local share = index / banks
			local along = near + way * (long * share)
			local first = math.floor(share * (Tune.BANK_WIDTHS - 0.01)) * shapes
			for sign = -1, 1, 2 do
				minotaurFx.PushSlab(
					chunks[math.min(first + random:NextInteger(1, shapes), #chunks)],
					color,
					along + way * random:NextNumber(-0.7, 0.7) + side * (sign * (out + random:NextNumber(-0.2, 0.5))),
					along + UP * Tune.BANK_LEAN,
					long * share / Tune.WAVE_SPEED,
					Tune.BANK_HOLD + random:NextNumber(0, 0.5),
					into
				)
			end
		end
		local far = near + way * long
		local cap = (Tune.BANK_WIDTHS - 2) * shapes
		for across = -1, 1 do
			minotaurFx.PushSlab(
				chunks[math.min(cap + random:NextInteger(1, shapes), #chunks)],
				color,
				far + way * (Tune.BANK_OUT + 0.6 - math.abs(across) * 0.5) + side * (across * half * 0.7),
				far - way * 4 + UP * Tune.BANK_LEAN,
				long / Tune.WAVE_SPEED,
				Tune.BANK_HOLD + random:NextNumber(0.2, 0.6),
				into
			)
		end
	end
	if not into then raiseSpikes(near, way, long, half) end
	for index = 1, Tune.BRICK_POINTS do
		local at = near + way * (long * (index - 0.5) / Tune.BRICK_POINTS)
		minotaurFx.Bricks(at, color, Tune.BRICKS_EACH, nil, nil, into)
	end
end

-- The axe has landed along its rectangle: the blow where its head came down, the blades of light and the broken
-- floor along its edges, its bricks.
local function land(casterId: number, axe: TAxe)
	local feet, way, long, half = axe.Feet, axe.Way, axe.Long, axe.Half
	local near = feet + way * axe.From
	local middle = near + way * (long / 2)
	local size = long / axe.Length * axe.Size
	local _, color = minotaurFx.Floor(middle)
	minotaurFx.Blow({
		At = near + way * (long * Tune.HEAD_AT),
		Radius = half * Tune.HEAD_RADIUS,
		IsBare = true,
	})

	-- What it leaves: its own outline burnt into the floor, one flat picture.
	local scale = math.clamp(size, 0.45, 2)
	minotaurFx.Mark("AxeMark", (minotaurFx.Floor(middle)), way, half * 2, long, Tune.MARK_LIFE)

	minotaurFx.Cubes(
		near + way * (long * Tune.HEAD_AT) + UP,
		9,
		NumberRange.new(14, 30),
		NumberRange.new(28, 52),
		1.05 * scale
	)

	-- The game's own columns of pixels up both long edges, in a wave from the caster's end, between the spikes.
	local side = Vector3.new(-way.Z, 0, way.X)
	local count = math.clamp(math.floor(long / Tune.PILLAR_EVERY), 1, Tune.PILLARS_MOST // 2)
	for index = 0, count do
		local share = index / count
		local big = (Tune.PILLAR_SIZE.Min + (Tune.PILLAR_SIZE.Max - Tune.PILLAR_SIZE.Min) * share)
			* math.clamp(axe.Size, 0.5, 2)
			* random:NextNumber(0.8, 1.2)
		for sign = -1, 1, 2 do
			local at = minotaurFx.Floor(near + way * (long * share) + side * (half * sign))
			minotaurFx.Later("Pillar", Tune.PILLAR, at, UP, minotaurFx.Sized(big), long * share / Tune.WAVE_SPEED)
			minotaurFx.Burst("Erupt", Tune.ERUPT, at, UP)
		end
	end

	ghostAxeFx.BreakFloor(near, way, long, half, color)

	fence(axe, Tune.FENCE_LAND)

	local landed = ghostAxeFx.OnLanded
	if landed then landed(casterId, middle, way, long, half) end
end

-- The axe lying from `near` breaks into its pieces, flung up and out of the gash.
local function shatter(axe: TAxe, near: Vector3)
	local way, long = axe.Way, axe.Long
	local side = Vector3.new(-way.Z, 0, way.X)
	local frame = CFrame.fromMatrix(near + way * (long / 2), -way, side)
	for index, spot in Tune.PIECE_AT do
		local at = frame * (spot * long)
		local out = side * math.sign(spot.Y) * random:NextNumber(0.6, 1) + way * random:NextNumber(-0.5, 0.7)
		paintedShapes.Fling(
			minotaurFx.Shapes,
			minotaurFx.Shape("Piece" .. index),
			at + UP * 0.4,
			out * random:NextNumber(Tune.PIECE_OUT.Min, Tune.PIECE_OUT.Max)
				+ UP * random:NextNumber(Tune.PIECE_UP.Min, Tune.PIECE_UP.Max),
			long,
			random:NextNumber(Tune.PIECE_LIFE.Min, Tune.PIECE_LIFE.Max),
			random:NextNumber(5, 11),
			frame
		)
	end
	for index = 1, Tune.BREAK_POINTS do
		minotaurFx.Burst("GhostBreak", Tune.BREAK, near + way * (long * (index - 0.5) / Tune.BREAK_POINTS) + UP, UP)
	end
	minotaurFx.Cubes(near + way * (long * 0.75) + UP, 6, NumberRange.new(6, 16), NumberRange.new(26, 44), 0.8)
end

-- One axe, `dt` game seconds on. False once it is gone.
local function stepAxe(casterId: number, axe: TAxe, dt: number): boolean
	local root = axe.Root
	if not root.Parent then return false end
	axe.Age += dt
	local age = axe.Age
	local now = os.clock()
	local hover = Tune.HOVER * axe.Size

	local landedAt = axe.LandedAt
	if landedAt then
		-- Lying white-hot, then breaking up; the rectangle's flash fading under it.
		local since = now - landedAt
		-- The warning's flash: white-hot, swelling a little and fading.
		local t = math.clamp(since / Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(minotaurFx.WARNING, t)
		drawRect(axe, swell, tint, clear, 0, tint)
		local near = axe.Feet + axe.Way * axe.From + UP * (Tune.THICK * axe.Long)
		if axe.Cold and since < Tune.LIE_SECONDS + Tune.BREAK_SECONDS then
			local cooled = math.clamp((since - Tune.LIE_SECONDS) / Tune.BREAK_SECONDS, 0, 1)
			pose(axe, near, math.pi / 2, axe.Long, 1 - cooled, since < Tune.LIE_SECONDS, 0)
		elseif axe.Cold then
			shatter(axe, near)
			dropAxe(axe)
			local motes = axe.Motes
			if motes then minotaurFx.Unride(motes, 0) end
			axe.Motes = nil
		end
		-- Its trails run out, the longest first.
		local left = 1 - since / Tune.ARC_GONE
		if left > 0 then
			layArcs(axe, near, math.pi / 2, axe.Long, Tune.ARCS[#Tune.ARCS] * left)
		else
			dropArcs(axe)
		end
		return since < math.max(Look.IMPACT_SECONDS, Tune.LIE_SECONDS + Tune.BREAK_SECONDS, Tune.ARC_GONE)
	end

	local fallAge = axe.FallAge
	if fallAge then
		-- Tipped back a beat, then down faster and faster onto the rectangle.
		local share = math.clamp((age - fallAge) / math.max(axe.FallSeconds, 1e-3), 0, 1)
		local wind = Tune.WIND_SHARE
		local tilt = if share < wind
			then -Tune.LEAN - Tune.WIND * math.sin(share / wind * math.pi / 2)
			else -Tune.LEAN - Tune.WIND + (math.pi / 2 + Tune.LEAN + Tune.WIND) * ((share - wind) / (1 - wind)) ^ 3
		local lift = hover * (1 - share) + Tune.THICK * axe.Long * share
		local pivot = axe.Feet + axe.Way * axe.From + UP * lift
		-- Heating as it comes down, white-hot only over its last moment; its fire blown out into the trails.
		pose(
			axe,
			pivot,
			tilt,
			axe.Long,
			0.3 + 0.7 * share * share,
			share > 1 - Tune.FALL_WHITE,
			math.clamp(1 - (share - wind) / 0.2, 0, 1)
		)
		if share > wind then layArcs(axe, pivot, tilt, axe.Long, math.deg(tilt + Tune.LEAN + Tune.WIND)) end
		-- Full, heating toward white as it comes down.
		local hot = Look.WARN_HEAT * share
		local color = minotaurFx.WARNING
		drawRect(
			axe,
			1,
			floorWarning.Pulse(axe.Rect, color, dt, Look.PULSE_HZ_END, hot),
			0,
			1,
			floorWarning.FillTint(color, hot)
		)
		if share >= 1 then
			axe.LandedAt = now
			land(casterId, axe)
		end
		return true
	end

	-- Standing over its caster, growing in jumps: where they stand, the way they aim.
	local jumps = GhostAxeCore.Jumps(age, axe.GrowSeconds)
	local hasJumped = jumps > axe.Jumps
	if hasJumped then
		-- From the size it is drawn at now, mid-gather.
		axe.JumpFrom = axe.Long / axe.Length
		axe.Jumps = jumps
		axe.JumpAge = age
	end
	local growth = jumps / AxeTune.JUMPS
	local since = age - axe.JumpAge
	local popShare = math.clamp(since / Tune.JUMP_SECONDS, 0, 1)
	local pop = backOut(popShare, Tune.JUMP_OVERSHOOT)
	local hop = math.sin(popShare * math.pi)
	local isFull = jumps >= AxeTune.JUMPS
	local heat = math.max(1 - since / Tune.JUMP_FLASH, if isFull then Tune.READY_HEAT else 0, 0)
	-- Gathering for the next one.
	local nextAt = (jumps + 1) / AxeTune.JUMPS * axe.GrowSeconds
	local wind = if isFull then 0 else math.clamp((age - (nextAt - Tune.JUMP_WIND)) / Tune.JUMP_WIND, 0, 1)
	wind = wind * wind * (3 - 2 * wind)
	local share = (axe.JumpFrom + (GhostAxeCore.Share(growth) - axe.JumpFrom) * pop) * (1 - Tune.JUMP_SQUEEZE * wind)
	local long, half = axe.Length * share, axe.HalfWidth * share
	local aim = axe.Aim
	if not aim then
		local look = root.CFrame.LookVector
		local flat = Vector3.new(look.X, 0, look.Z)
		aim = if flat.Magnitude > 1e-3 then flat.Unit else axe.Way
	end
	axe.Feet = minotaurFx.Floor(root.Position)
	axe.Way = aim
	axe.Long, axe.Half = long, half

	local rise = math.clamp(age / Tune.RISE_SECONDS, 0, 1)
	local up = backOut(rise, Tune.RISE_OVERSHOOT)
	local tilt = -Tune.LEAN + Tune.SWAY * math.sin(now * Tune.SWAY_RATE) - Tune.JUMP_ROCK * heat * heat
	local lift = hover + Tune.BOB * math.sin(now * Tune.SWAY_RATE * 1.7) + Tune.JUMP_HOP * axe.Size * hop
	local pivot = axe.Feet + aim * axe.From + UP * (lift - long * (1 - up))
	local glow = math.max(heat * heat, Tune.JUMP_GLOW * wind)
	pose(
		axe,
		pivot,
		tilt,
		long,
		glow,
		since < Tune.JUMP_FLASH and heat > Tune.JUMP_WHITE,
		math.clamp(rise * 1.2 - 0.2, 0, 1) * (1 + 0.5 * heat)
	)
	-- The warning: popped in, its outline pulsing faster as the axe grows and flaring with each jump, its fill swept
	-- along it to full as the axe finishes growing.
	local seen = 1 - floorWarning.PopClear(age)
	local charged = math.clamp(age / axe.GrowSeconds, 0, 1)
	local hot = Look.WARN_HEAT * heat
	local color = minotaurFx.WARNING
	drawRect(
		axe,
		floorWarning.PopScale(age),
		floorWarning.Pulse(axe.Rect, color, dt, floorWarning.PulseHz(charged), hot),
		1 - seen,
		charged,
		floorWarning.FillTint(color, hot)
	)
	-- Its edge, a fence of pixels rising faster as it grows; a jump throws a ring of them at once.
	local rate = Tune.FENCE_RATE.Min + (Tune.FENCE_RATE.Max - Tune.FENCE_RATE.Min) * growth
	local owed = axe.FenceOwed + rate * dt * seen
	local count = math.floor(owed)
	axe.FenceOwed = owed - count
	fence(axe, if hasJumped then count + Tune.FENCE_JUMP else count)

	local motes = axe.Motes
	if motes then
		local span = Tune.MOTE_RATE.Max - Tune.MOTE_RATE.Min
		minotaurFx.Feed(motes, "Embers", Tune.MOTE_RATE.Min + span * growth, dt)
		minotaurFx.Feed(motes, "Flames", Tune.FLAME_RATE.Min + (Tune.FLAME_RATE.Max - Tune.FLAME_RATE.Min) * growth, dt)
		-- A jump throws its embers off all at once.
		if hasJumped then minotaurFx.Feed(motes, "Embers", Tune.JUMP_EMBERS * jumps, 1) end
	end
	if not hasJumped then return true end

	local foot = axe.Feet + aim * axe.From
	minotaurFx.Burst("GhostRise", Tune.JUMP, foot, UP, minotaurFx.Sized(axe.Size * share))
	ringOfSpikes((minotaurFx.Floor(foot)), aim, Tune.JUMP_RINGS[math.min(jumps, #Tune.JUMP_RINGS)], axe.Size)
	minotaurFx.Flash(foot + UP * hover, Tune.JUMP_LIGHT + Tune.JUMP_LIGHT_MORE * (jumps - 1))
	local jumped = ghostAxeFx.OnJumped
	if jumped then jumped(casterId, jumps) end
	return true
end

-- Every axe, `dt` game seconds on; `timeScale` is the match's.
function ghostAxeFx.Step(dt: number, timeScale: number)
	for casterId, axe in axes do
		if stepAxe(casterId, axe, dt) then continue end
		axes[casterId] = nil
		release(axe)
	end
	minotaurFx.Step(timeScale)
end

return ghostAxeFx
