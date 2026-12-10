-- What the Minotaur's three abilities and its passive draw with (bullRushFx, ghostAxeFx, frenzyFx over this): their
-- kit's bursts, glowing squares laid on the floor, a blow on the floor (a burst, a square shockwave, the floor broken
-- up and its bricks thrown, a light), what rides a body (a box of emitters, a horn's ribbon), and the colour its
-- warnings on the floor take (floorWarning). Everything is the
-- house look (VFX.md 30): solid Beam rings, outlines and lines on the floor were sent back as not the game's style. The look is on templates at
-- ReplicatedStorage.Effects.MinotaurFx, a place instance, not Rojo, made by Assets/effects/minotaur (its README.md);
-- a template the place lacks is skipped, so this ships before they are pasted.
-- A row's Beams and Attachments are written only when they change, and a sized burst comes from a small set of sizes
-- (kitLayers keeps a copy of a template for every size it is asked for).
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local minotaurFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "MinotaurFx"
local UP = Vector3.yAxis

-- The kit's colours, white-hot to blood (make_minotaur_effects_rbxmx.py's).
minotaurFx.STEEL = Color3.fromRGB(255, 250, 238)
minotaurFx.PALE = Color3.fromRGB(255, 222, 170)
minotaurFx.EMBER = Color3.fromRGB(255, 132, 64)
minotaurFx.FLAME = Color3.fromRGB(244, 86, 40)
minotaurFx.RED = Color3.fromRGB(214, 40, 30)

local Tune = table.freeze({
	-- A blow's burst (the `Slam` template, the Double Axe's, drawn SLAM_DRAWN studs out at a size of 1), thrown at the
	-- nearest of SIZES in the axe's beats (VFX.md 68): its first frame's long bars light and dark and its rays; the
	-- glow, streaks that jump and hang, a geyser and a body; the shell, chips and pops; glints, dust and the scorch that
	-- stays. Thrown all on one frame, the bricks were born under the flash and nothing followed it.
	SLAM_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Slit = NumberRange.new(4, 5),
				DarkSlit = NumberRange.new(1, 2),
				Rays = NumberRange.new(12, 15),
				DarkRays = NumberRange.new(4, 5),
			},
		},
		{
			At = 0.05,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Streaks = NumberRange.new(16, 22),
				Geyser = NumberRange.new(10, 14),
				Molten = NumberRange.new(7, 9),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(14, 18),
				ShellShade = NumberRange.new(6, 8),
				Chips = NumberRange.new(20, 28),
				Pops = NumberRange.new(5, 7),
			},
		},
		{
			At = 0.1,
			Layers = {
				Glints = NumberRange.new(12, 16),
				Puffs = NumberRange.new(8, 11),
				Scorch = NumberRange.new(1, 1),
			},
		},
	},
	SLAM_DRAWN = 11,
	SIZES = { 0.35, 0.5, 0.75, 1, 1.5, 2, 3 },
	-- Its shockwave: the kit's `Ring`, a square baked to RING_DRAWN studs of reach, drawn at RING_STEPS steps of it
	-- (rounded down: a player's blow is never drawn past what it deals) and out to it in about RING_OUT seconds.
	RING_DRAWN = 11,
	RING_STEPS = 8,
	RING_OUT = 0.11,
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	-- The ring leaves RING_AT after the flash, the floor breaks and its bricks leave at FLOOR_AT, DUST_PUFFS puffs of
	-- dust are thrown flat along the floor at DUST_AT, and the ring ends as pixels on its edge at CRUMBS_AT.
	RING_AT = 0.04,
	FLOOR_AT = 0.07,
	DUST_AT = 0.08,
	DUST_PUFFS = 10,
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	CRUMBS_AT = 0.36,
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	FLOOR_HEIGHT = 0.12,
	-- The floor it breaks: at most SLABS chunks out at once, none for a blow over SLAB_RANGE studs from the camera;
	-- its bricks thrown BRICK_OUT out and BRICK_LIFT up, BRICKS in the air at once at most.
	SLABS = 220,
	SLAB_RANGE = 150,
	BRICKS = 48,
	BRICK_OUT = NumberRange.new(12, 32),
	BRICK_LIFT = NumberRange.new(24, 46),
	-- Its light: this bright (times the blow's strength), this far, gone in LIGHT_SECONDS, its range growing
	-- LIGHT_SPREAD more as it goes out (a blink read as a cut), LIGHT_UP over the floor; none for a blow over
	-- LIGHT_REACH studs from the camera.
	LIGHT_BRIGHTNESS = 0.48,
	LIGHT_RANGE = 34,
	LIGHT_SECONDS = 0.42,
	LIGHT_SPREAD = 0.45,
	LIGHT_UP = 3,
	LIGHT_REACH = 120,
	-- A row of glowing squares on the floor (Prints): the kit's `Print`, one every square's width, RISE of its pixels
	-- each. Bursts laid later (Later) wait in a list of at most LATER, LATER_A_FRAME of them thrown a frame (a template
	-- has 24 copies a frame), none over LATER_RANGE studs from the camera.
	PRINT = { Glow = NumberRange.new(1, 1), Rise = NumberRange.new(0, 1) },
	LATER = 240,
	LATER_A_FRAME = 18,
	LATER_RANGE = 160,
	-- A blow's crater smoulders (TBlow.Smoulder): SMOULDER of the kit's `Smoulder` every SMOULDER_EVERY seconds at a
	-- point inside SMOULDER_IN of its crater, thinning out to nothing by its end.
	SMOULDER = { Embers = NumberRange.new(3, 4), Flames = NumberRange.new(2, 3), Heat = NumberRange.new(1, 1) },
	SMOULDER_EVERY = 0.05,
	-- Its cracks (TBlow.Cracks): rows of glowing squares from CRACK_FROM of its crater out to CRACK_TO, in
	-- CRACK_PIECES bent pieces, CRACK_WIDTH wide for a blow SLAM_DRAWN out (more or less by its size), laid as the
	-- shock passes.
	CRACK_FROM = 0.12,
	CRACK_TO = 0.95,
	CRACK_PIECES = 3,
	CRACK_BEND = 0.35,
	CRACK_WIDTH = 0.6,
	SMOULDER_IN = 0.85,
	-- The floor under a point is looked for from this far over it to this far under it.
	FLOOR_LOOK_UP = 5,
	FLOOR_SEARCH = 24,
	FLOOR_COLOR = Color3.fromRGB(200, 190, 170),
})

-- The class's colour for its warnings on the floor (floorWarning draws them as an enemy's are drawn, in this colour):
-- ember, above 1 to brighten a Texture as the enemies' magenta is.
-- selene: allow(roblox_incorrect_color3_new_bounds)
minotaurFx.WARNING = Color3.new(1.6, 0.6, 0.14)

-- A row of Beams end to end on a row of attachments (each Beam from its point to the next).
export type TRow = { Beams: { Beam }, Ends: { Attachment } }

-- A blow on the floor at `At`, reaching `Radius`: its burst, shockwave and light, and with `Crater` the floor broken
-- up in a ring that far out (of rock `CraterSize` big, standing `Hold` seconds) and `Bricks` of it thrown. `IsClose`:
-- its caster's own first person, where it is drawn smaller. With `OpenAt`, no rock stands within `OpenRadius` of it
-- (a wall the blow is against). With `Smoulder`, the crater burns on that many seconds, `Cracks` rows of glowing
-- squares running out across it: the user's "underwhelming" next to the Double Axe was a blow that left nothing behind
-- (VFX.md 64, 66).
export type TBlow = {
	At: Vector3,
	Radius: number,
	Crater: number?,
	CraterSize: number?,
	Hold: number?,
	Bricks: number?,
	IsClose: boolean?,
	OpenAt: Vector3?,
	OpenRadius: number?,
	Smoulder: number?,
	Cracks: number?,
}

-- The floor's pieces the class's blows break and throw, in another world (a ViewportFrame's WorldModel) on its flat
-- floor: the shop's live shows lay the match's own rubble there (NewRubble; BreakFloor, PushSlab and Bricks take it).
export type TRubble = { Slabs: brokenFloor.TPool, Bricks: thrownPieces.TPool }

-- A box of emitters riding a part: the emitters by name, and what each is owed (a rate over frames of any length).
-- Each emitter's own Size, so a rider on a body that grew can draw its particles that much bigger (Refit).
export type TRider = {
	Box: BasePart,
	Weld: Weld,
	Emitters: { [string]: ParticleEmitter },
	Owed: { [string]: number },
	Sizes: { [string]: NumberSequence },
	Scale: number,
}

-- A ribbon between two points of a part.
export type TRibbon = { From: Attachment, To: Attachment, Trail: Trail }

-- A burst still to be thrown: the template, its counts, where (+Y along `Up`), how big, and the os.clock it goes.
type TLater =
	{ Name: string, Counts: { [string]: NumberRange }, At: Vector3, Up: Vector3, Size: number, ThrowAt: number }
-- A crater burning on: where, how far, from when to when, and when it next throws.
type TSmoulder = { At: Vector3, Radius: number, From: number, Until: number, NextAt: number }

-- The layers lying on the floor, grown with a burst's size (the rest thrown faster).
local kit = kitLayers.New({
	Under = true,
	Pool = true,
	Scorch = true,
	Heat = true,
	Wash = true,
	Shock = true,
	Echo = true,
	Glow = true,
	Ring = true,
})
local slabs = brokenFloor.NewPool("MinotaurSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("MinotaurBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
-- What the floor is (sightCast's params): nil for Workspace.Arena (SetFloorParams).
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local spareRows: { [string]: { TRow } } = {}
local laters: { TLater } = {}
-- Calls still to run, at an os.clock: a blow's floor and bricks, after its flash.
local calls: fxLater.TCalls = {}
local smoulders: { TSmoulder } = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = 0, 0
local partsFolder: Folder? = nil
local steppedAt = -1
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- The kit's template `name`, or nil while the place lacks it.
-- What the slabs, the bricks and Floor stand on; nil is Workspace.Arena. The lobby's range names its own hall.
function minotaurFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	bricks.FloorParams = params
end

function minotaurFx.Template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- Where this kit's own parts live: outside Workspace.Arena (nothing aims at or lands on them) and outside every
-- character (nothing that copies or cuts up a body finds them).
function minotaurFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "MinotaurFx"
	made.Parent = Workspace
	partsFolder = made
	return made
end

-- The one of SIZES nearest `size`.
function minotaurFx.Sized(size: number): number
	local best, bestOff = 1, math.huge
	for _, candidate in Tune.SIZES do
		local off = math.abs(candidate - size)
		if off < bestOff then
			best, bestOff = candidate, off
		end
	end
	return best
end

-- Throws template `name` at `at` (+Y along `up`), each layer as many as `counts` says, grown to `size` (one of SIZES).
function minotaurFx.Burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	if not minotaurFx.Template(name) then return end
	local layers: TLayers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- The floor under `at` and its colour, or `at` and a plain floor's over none.
function minotaurFx.Floor(at: Vector3): (Vector3, Color3)
	local result = sightCast(at + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH), floorParams)
	if not result then return at, Tune.FLOOR_COLOR end
	local hit = result.Instance
	return result.Position, if hit:IsA("BasePart") then hit.Color else Tune.FLOOR_COLOR
end

-- The kit's parts under folder `name`, in name order, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = minotaurFx.Template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- The floor's stud chunks a blow pushes up (narrowest first), for a kind laying its own (PushSlab).
function minotaurFx.Chunks(): { BasePart }
	return partsOf("Rubble", rubble)
end

-- Pools for the class's rubble in `place` (TRubble), stepped by StepRubble.
function minotaurFx.NewRubble(place: brokenFloor.TPlace): TRubble
	return {
		Slabs = brokenFloor.NewPool("ShowSlabs", Tune.SLABS, nil, place),
		Bricks = thrownPieces.NewPool("ShowBricks", Tune.BRICKS, place),
	}
end

-- `into`'s pieces on by a frame, `timeScale` slower (0 holds them).
function minotaurFx.StepRubble(into: TRubble, timeScale: number?)
	brokenFloor.Step(into.Slabs, timeScale)
	thrownPieces.Step(into.Bricks, timeScale)
end

-- One chunk of the floor (in `color`) pushed up at `at` after `delay`, its studs turned to `facing`, standing `hold`;
-- in `into` (another world's pools: TRubble) or the match's.
function minotaurFx.PushSlab(
	chunk: BasePart,
	color: Color3,
	at: Vector3,
	facing: Vector3,
	delay: number,
	hold: number,
	into: TRubble?
)
	if into then
		brokenFloor.Push(into.Slabs, chunk, color, at, facing, delay, hold)
		return
	end
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.SLAB_RANGE then return end
	brokenFloor.Push(slabs, chunk, color, at, facing, delay, hold)
end

-- `count` of the floor's bricks (in `color`) thrown out of `at`: all round it, or within `fanDeg` either side of the
-- flat unit `way`; in `into` (another world's pools: TRubble) or the match's.
function minotaurFx.Bricks(at: Vector3, color: Color3, count: number, way: Vector3?, fanDeg: number?, into: TRubble?)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	local pool = if into then into.Bricks else bricks
	local distance = if into then 0 else (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	local ahead = way or Vector3.zAxis
	local side = Vector3.new(-ahead.Z, 0, ahead.X)
	local fan = if way then math.rad(fanDeg or 180) else math.pi
	for _ = 1, thrownPieces.Allowed(pool, count, distance) do
		local turn = random:NextNumber(-fan, fan)
		local out = ahead * math.cos(turn) + side * math.sin(turn)
		thrownPieces.Throw(
			pool,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + out * random:NextNumber(0, 2) + UP * 0.6,
			out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			at.Y
		)
	end
end

-- A light at `at` for LIGHT_SECONDS, `strength` of a full blow's.
function minotaurFx.Flash(at: Vector3, strength: number)
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.LIGHT_REACH then return end
	local made, holder = light, lightHolder
	if not made or not holder then
		holder = Instance.new("Attachment")
		holder.Name = "MinotaurLight"
		holder.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Color = minotaurFx.EMBER
		made.Parent = holder
		light, lightHolder = made, holder
	end
	holder.WorldPosition = at + UP * Tune.LIGHT_UP
	made.Range = Tune.LIGHT_RANGE
	made.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	made.Enabled = true
	lightFrom, lightPeak = os.clock(), Tune.LIGHT_BRIGHTNESS * strength
end

-- `run` called `delay` seconds from now (os.clock), from the frame's Step.
local function later(delay: number, run: () -> ())
	fxLater.Add(calls, os.clock() + delay, run)
end

-- ================================================================ Rows of Beams

-- A spare row of `count` Beams of template `name`, or a new one; nil while the place lacks the template.
function minotaurFx.TakeRow(name: string, count: number): TRow?
	local spares = spareRows[name .. count]
	local spare = if spares then table.remove(spares) else nil
	if spare then return spare end
	local template = minotaurFx.Template(name)
	if not template or not template:IsA("Beam") then return nil end

	local ends = table.create(count + 1)
	for index = 1, count + 1 do
		local attachment = Instance.new("Attachment")
		attachment.Parent = Workspace.Terrain
		ends[index] = attachment
	end
	local beams = table.create(count)
	for index = 1, count do
		local beam = template:Clone()
		beam.Attachment0 = ends[index]
		beam.Attachment1 = ends[index + 1]
		beam.Enabled = false
		beam.Parent = Workspace.Terrain
		beams[index] = beam
	end
	return { Beams = beams, Ends = ends }
end

function minotaurFx.GiveRow(name: string, row: TRow?)
	if not row then return end
	for _, beam in row.Beams do
		beam.Enabled = false
	end
	local key = name .. #row.Beams
	local spares = spareRows[key]
	if not spares then
		spares = {}
		spareRows[key] = spares
	end
	spares[#spares + 1] = row
end

-- A Beam shown from `t0` to `t1` (transparencies along it) in `c0` to `c1`, `w0` to `w1` wide; hidden when both ends
-- are clear.
function minotaurFx.Paint(beam: Beam, t0: number, t1: number, c0: Color3, c1: Color3, w0: number, w1: number)
	local isShown = t0 < 0.99 or t1 < 0.99
	if beam.Enabled ~= isShown then beam.Enabled = isShown end
	if not isShown then return end
	beam.Transparency = NumberSequence.new({ NumberSequenceKeypoint.new(0, t0), NumberSequenceKeypoint.new(1, t1) })
	beam.Color = ColorSequence.new(c0, c1)
	beam.Width0 = w0
	beam.Width1 = w1
end

-- Where a point of a row lying flat on the floor goes: at `at`, the row running on along the flat `along`.
function minotaurFx.Flat(at: Vector3, along: Vector3): CFrame
	local side = Vector3.new(-along.Z, 0, along.X)
	return CFrame.fromMatrix(at + UP * Tune.FLOOR_HEIGHT, along, side)
end

-- A blow's shockwave from `at` out to `radius`: the kit's square `Ring`, its corners on the reach.
function minotaurFx.Shock(at: Vector3, radius: number)
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share <= 0 then return end
	minotaurFx.Burst("Ring", Tune.RING, at, UP, share)
end

-- Template `name` thrown `delay` seconds from now at `at` (+Y along `up`), grown to `size`. Skipped past LATER or far
-- from the camera.
function minotaurFx.Later(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	delay: number
)
	if #laters >= Tune.LATER then return end
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.LATER_RANGE then return end
	laters[#laters + 1] = { Name = name, Counts = counts, At = at, Up = up, Size = size, ThrowAt = os.clock() + delay }
end

-- A row of glowing squares `size` studs across lying on the floor from `from` to `to`, one every square's width, laid
-- from `delayFrom` seconds from now at the first to `delayTo` at the last.
function minotaurFx.Prints(from: Vector3, to: Vector3, size: number, delayFrom: number, delayTo: number)
	local flat = (to - from) * Vector3.new(1, 0, 1)
	local count = math.max(math.floor(flat.Magnitude / size + 0.5), 1)
	local drawn = minotaurFx.Sized(size)
	for index = 0, count - 1 do
		local share = if count > 1 then index / (count - 1) else 0
		local at = from:Lerp(to, share)
		minotaurFx.Later("Print", Tune.PRINT, at, UP, drawn, delayFrom + (delayTo - delayFrom) * share)
	end
end

-- ================================================================ A blow on the floor

-- `count` cracks running out from `floor` across a crater `reach` out: rows of glowing squares `width` across,
-- narrowing as they go, bent a little at each of CRACK_PIECES pieces, each laid as the blow's ring (`radius` out in
-- RING_OUT) passes it.
local function layCracks(floor: Vector3, reach: number, radius: number, width: number, count: number)
	local turn = random:NextNumber(0, 2 * math.pi)
	for index = 1, count do
		local angle = turn + (index + random:NextNumber(-0.3, 0.3)) / count * 2 * math.pi
		local out = reach * Tune.CRACK_FROM
		local last = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
		for piece = 1, Tune.CRACK_PIECES do
			local inner = out
			angle += random:NextNumber(-Tune.CRACK_BEND, Tune.CRACK_BEND)
			out = reach * (Tune.CRACK_FROM + (Tune.CRACK_TO - Tune.CRACK_FROM) * piece / Tune.CRACK_PIECES)
			local point = floor + Vector3.new(math.cos(angle), 0, math.sin(angle)) * out
			local thin = width * (1 - 0.4 * (piece - 1) / Tune.CRACK_PIECES)
			minotaurFx.Prints(last, point, thin, inner / radius * Tune.RING_OUT, out / radius * Tune.RING_OUT)
			last = point
		end
	end
end

-- The blow's dust thrown flat along the floor all round it, and its ring ending as pixels on its square's edge.
local function settle(floor: Vector3, radius: number, size: number)
	for index = 1, Tune.DUST_PUFFS do
		local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.05, math.sin(angle))
		minotaurFx.Later("DustFlat", Tune.DUST_FLAT, floor + UP * 0.9, way, size, Tune.DUST_AT)
	end
	local half = radius * 0.7071
	for edge = 0, 3 do
		for step = -1, 1 do
			local along = step * half * 0.62 + random:NextNumber(-0.6, 0.6)
			local offset = if edge == 0
				then Vector3.new(along, 0, half)
				elseif edge == 1 then Vector3.new(along, 0, -half)
				elseif edge == 2 then Vector3.new(half, 0, along)
				else Vector3.new(-half, 0, along)
			minotaurFx.Later("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP, 1, Tune.CRUMBS_AT)
		end
	end
end

function minotaurFx.Blow(blow: TBlow)
	local at, radius = blow.At, blow.Radius
	local scale = if blow.IsClose then 0.45 else 1
	local floor, color = minotaurFx.Floor(at)
	local size = minotaurFx.Sized(radius / Tune.SLAM_DRAWN * scale)
	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			minotaurFx.Burst("Slam", stage.Layers, floor, UP, size)
		else
			minotaurFx.Later("Slam", stage.Layers, floor, UP, size, stage.At)
		end
	end
	local ringShare = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if ringShare > 0 then minotaurFx.Later("Ring", Tune.RING, floor, UP, ringShare, Tune.RING_AT) end
	minotaurFx.Flash(floor, scale * math.clamp(radius / Tune.SLAM_DRAWN, 0.5, 1.5))
	if ringShare > 0 then settle(floor, Tune.RING_DRAWN * ringShare, size) end
	if blow.Bricks or blow.Crater then
		later(Tune.FLOOR_AT, function()
			minotaurFx.BreakFloor(blow, floor, color)
		end)
	end

	local burning = blow.Smoulder
	if burning and burning > 0 then
		local now = os.clock()
		smoulders[#smoulders + 1] = {
			At = floor,
			Radius = (blow.Crater or radius * 0.5) * Tune.SMOULDER_IN * scale,
			From = now,
			Until = now + burning,
			NextAt = now,
		}
	end

	local cracks = blow.Cracks
	if cracks and cracks > 0 then
		local width = scale * math.clamp(radius / Tune.SLAM_DRAWN, 0.5, 1.5) * Tune.CRACK_WIDTH
		layCracks(floor, (blow.Crater or radius) * scale, radius, width, cracks)
	end
end

-- The floor `blow` breaks where it lands (`floor`, in `color`): its Bricks thrown and its Crater of rock pushed up;
-- in `into` (another world's pools: TRubble) or the match's.
function minotaurFx.BreakFloor(blow: TBlow, floor: Vector3, color: Color3, into: TRubble?)
	local brickCount = blow.Bricks
	if brickCount then minotaurFx.Bricks(floor, color, brickCount, nil, nil, into) end

	local crater = blow.Crater
	local chunks = minotaurFx.Chunks()
	if not crater or #chunks == 0 then return end
	if not into and (floor - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.SLAB_RANGE then return end
	brokenFloor.Crater(
		if into then into.Slabs else slabs,
		chunks,
		floor,
		color,
		crater,
		blow.Hold or 1,
		{ Size = blow.CraterSize, OpenAt = blow.OpenAt, OpenRadius = blow.OpenRadius }
	)
end

-- ================================================================ What rides a body

-- Template `name`'s emitters in an unseen box `size` big riding `host` at `offset` (in the host's space), or nil
-- while the place lacks the template. Fed by Feed, let go by Unride.
function minotaurFx.Ride(name: string, host: BasePart, size: Vector3, offset: CFrame): TRider?
	local template = minotaurFx.Template(name)
	if not template then return nil end
	local box = Instance.new("Part")
	box.Name = name
	box.Size = size
	box.Transparency = 1
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.Massless = true
	local emitters, sizes = {}, {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = box
		emitters[copy.Name] = copy
		sizes[copy.Name] = child.Size
	end
	local weld = Instance.new("Weld")
	weld.Part0 = host
	weld.Part1 = box
	weld.C0 = offset
	weld.Parent = box
	box.Parent = minotaurFx.Folder()
	return { Box = box, Weld = weld, Emitters = emitters, Owed = {}, Sizes = sizes, Scale = 1 }
end

-- The rider's box made `size` big at `offset`: a body that grew. With `scale`, its particles are drawn that many times
-- their own size (a flame the size of an avatar's hand is a speck on a giant).
function minotaurFx.Refit(rider: TRider, size: Vector3, offset: CFrame, scale: number?)
	rider.Box.Size = size
	rider.Weld.C0 = offset
	if not scale or scale == rider.Scale then return end
	rider.Scale = scale
	for name, emitter in rider.Emitters do
		local base = rider.Sizes[name]
		local points = table.create(#base.Keypoints)
		for index, point in base.Keypoints do
			points[index] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
		end
		emitter.Size = NumberSequence.new(points)
	end
end

-- `rate` particles a second of the rider's `layer` over a frame of `dt` seconds, whatever the frame's length.
function minotaurFx.Feed(rider: TRider, layer: string, rate: number, dt: number)
	local emitter = rider.Emitters[layer]
	if not emitter then return end
	local owed = (rider.Owed[layer] or 0) + rate * dt
	local count = math.floor(owed)
	rider.Owed[layer] = owed - count
	if count > 0 then fxBudget.Emit(emitter, count, rider.Box.Position) end
end

-- Lets a rider go: what it has thrown lives out its life, then it is gone.
function minotaurFx.Unride(rider: TRider, linger: number)
	task.delay(linger, rider.Box.Destroy, rider.Box)
end

-- The kit's `HornTrail` between `from` and `to` in `host`'s space (a horn's root and tip), dark until Lit; nil while
-- the place lacks it.
function minotaurFx.Ribbon(host: BasePart, from: Vector3, to: Vector3): TRibbon?
	local template = minotaurFx.Template("HornTrail")
	if not template or not template:IsA("Trail") then return nil end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = from, to
	a.Parent, b.Parent = host, host
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Enabled = false
	trail.Parent = a
	return { From = a, To = b, Trail = trail }
end

function minotaurFx.Lit(ribbon: TRibbon, isOn: boolean)
	if ribbon.Trail.Enabled ~= isOn then ribbon.Trail.Enabled = isOn end
end

function minotaurFx.Unribbon(ribbon: TRibbon)
	ribbon.Trail.Enabled = false
	local lifetime = ribbon.Trail.Lifetime
	task.delay(lifetime, function()
		ribbon.From:Destroy()
		ribbon.To:Destroy()
	end)
end

-- ================================================================ The frame

-- Once a frame, whichever of the kinds calls it first: `timeScale` is the match's (0 holds the broken floor, the
-- bricks and the particles where they are).
function minotaurFx.Step(timeScale: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	local now = os.clock()
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	local made = light
	if made and made.Enabled then
		local left = 1 - (now - lightFrom) / Tune.LIGHT_SECONDS
		if left <= 0 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * left * left
			made.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * (1 - left))
		end
	end
	fxLater.Step(calls, now)
	-- Bursts laid for later, a few a frame (a template has so many copies a frame).
	local thrown = 0
	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.ThrowAt then continue end
		if thrown >= Tune.LATER_A_FRAME then break end
		thrown += 1
		laters[index] = laters[#laters]
		laters[#laters] = nil
		minotaurFx.Burst(due.Name, due.Counts, due.At, due.Up, due.Size)
	end

	-- A burning crater throws less and less toward its end, at points spread over it.
	for index = #smoulders, 1, -1 do
		local burning = smoulders[index]
		if now >= burning.Until then
			smoulders[index] = smoulders[#smoulders]
			smoulders[#smoulders] = nil
			continue
		end
		if now < burning.NextAt then continue end
		local left = (burning.Until - now) / (burning.Until - burning.From)
		burning.NextAt = now + Tune.SMOULDER_EVERY / math.max(left, 0.25)
		local turn = random:NextNumber(0, 2 * math.pi)
		local out = burning.Radius * math.sqrt(random:NextNumber(0.05, 1))
		local at = burning.At + Vector3.new(math.cos(turn) * out, 0, math.sin(turn) * out)
		minotaurFx.Burst("Smoulder", Tune.SMOULDER, at, UP)
	end
	kitLayers.EndFrame(kit)
end

return minotaurFx
