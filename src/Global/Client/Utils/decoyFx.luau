-- The Decoy as it is seen, in the house look (VFX.md 30 and 37): the inflatable doll (ReplicatedStorage.Models.Decoy,
-- a place instance put in by Assets/models/Abilities/Decoy/put_model.py, Models.md 106), thrown small in an arc
-- folded into a ball, blowing itself up where it lands and springing open into a pose of its own (GlobalShared/Utils/decoyPose),
-- swaying and calling while it stands, knocked about and squeaking on every blow with its limbs
-- flopping, swelling with its limbs spreading as its time runs out and bursting into scraps of its own colours
-- (GlobalClient/Utils/thrownPieces) with a blast across the floor as wide as the blow it deals.
-- AbilityController says when and steps it. The look is on templates at ReplicatedStorage.Effects.HumanFx, a place
-- instance, not Rojo, made by Assets/effects/abilities (its README.md). The beats it draws (a blow, the call, the
-- pop) play their sounds here, so they land on the beat. No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local thrownPieces = require(script.Parent.thrownPieces)
local burstLayers = require(script.Parent.burstLayers)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)
local EAbilitiesIds = require(ReplicatedStorage.Types.Enums.Data.EAbilitiesIds)

local decoyFx = {}

type TLayers = burstLayers.TLayers

local layersOf = burstLayers.Clone
local emit = burstLayers.Emit
local roll = burstLayers.Roll
local between = burstLayers.Between

local KIT = "HumanFx"

local Tune = table.freeze({
	-- Its sounds, under ReplicatedStorage.Sounds.Abilities: DecoySqueak (a blow), DecoyCall (the ping), DecoyPop.
	SOUND_GROUP = "Abilities",
	-- The doll stands this much bigger than the avatar, so it is seen over a crowd, and flies this small.
	SCALE = 1.2,
	FLIGHT_SCALE = 0.34,
	-- The throw: its top is this far over the higher end plus this share of its length, and it tumbles this many
	-- turns on the way.
	ARC_HEIGHT = 7,
	ARC_SHARE = 0.16,
	TUMBLES = 1.5,
	-- Landed, it blows up to full size over this long, past it and back.
	INFLATE_SECONDS = 0.3,
	INFLATE_OVERSHOOT = 2.6,
	-- It sways on its feet: two slow swings at different rates (degrees and radians a second), so it never repeats.
	SWAY = math.rad(4),
	SWAY_RATE = 2.3,
	SWAY_RATE_SIDE = 1.7,
	-- A blow knocks it over this far (radians a second into its lean) on this spring, and squeezes it this much for
	-- this long: the squeak.
	KNOCK = 5.5,
	KNOCK_FREQUENCY = 17,
	KNOCK_DAMPING = 0.22,
	SQUEEZE = 0.16,
	SQUEEZE_SECONDS = 0.2,
	-- The call: a ring on the floor this often.
	PING_SECONDS = 0.85,
	-- About to burst (the last of its time): it swells this much more over this long, shaking this far (radians) at
	-- this rate, and calls this often. One popped early by blows skips it.
	SWELL_SECONDS = 0.5,
	SWELL = 0.3,
	SWELL_SHAKE = math.rad(3.5),
	SWELL_SHAKE_RATE = 58,
	SWELL_PING_SECONDS = 0.16,
	-- Landed, each part opens from the fold it flew in to its pose on its own spring (a beat after the last, at its own
	-- rate, in decoyPose.PARTS' order and then the body's facing): past it a third and back, so the doll pops open.
	OPEN_DELAYS = table.freeze({ 0, 0.05, 0.03, 0.045, 0.01, 0.02, 0 }),
	OPEN_FREQUENCIES = table.freeze({ 2.6, 2.2, 3.1, 2.9, 3.6, 3.4, 2.4 }),
	OPEN_DAMPING = 0.33,
	-- By then every spring has settled: the pose is laid once and kept.
	OPEN_SECONDS = 1.6,
	-- A doll dancing in turn (a story's) eases out of one dance into the next over this long.
	DANCE_BLEND = 0.45,
	-- A blow flops the head, arms and legs (radians a second into each one's swing forward and out) on this spring:
	-- an inflatable's soft limbs, the legs stiffer, as they stand on the floor.
	FLOP = table.freeze({ 0, 5, 9, 9, 3, 3 }),
	FLOP_FREQUENCY = 30,
	FLOP_DAMPING = 0.2,
	-- About to burst, the arms and the legs are pushed out this far (radians) as it swells.
	SWELL_ARMS = math.rad(24),
	SWELL_LEGS = math.rad(9),
	-- A spring is stepped no longer than this, so a long frame cannot throw it off.
	SPRING_STEP = 1 / 30,
	-- Nothing but the doll is drawn further than this from the camera.
	RANGE = 220,
	LAND_PIXELS = NumberRange.new(6, 8),
	LAND_SHADES = NumberRange.new(3, 4),
	LAND_PUFFS = NumberRange.new(5, 7),
	SQUEAK_PIXELS = NumberRange.new(2, 4),
	SQUEAK_SHADES = NumberRange.new(1, 2),
	POP_PIXELS = NumberRange.new(13, 17),
	POP_FLECKS = NumberRange.new(8, 12),
	POP_PUFFS = NumberRange.new(5, 7),
	-- The pop's glow, by layer name.
	POP_GLOW = table.freeze({
		Afterglow = NumberRange.new(1, 1),
		Rays = NumberRange.new(10, 13),
		Streaks = NumberRange.new(12, 16),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(10, 12),
		-- The 2026-12-05 layers (VFX.md 68), missing from an older kit, where they throw nothing: a third of the
		-- pixels in the wine, its first frame's long bars light and dark, a body that comes a beat later.
		Shade = NumberRange.new(6, 8),
		Slit = NumberRange.new(4, 5),
		DarkSlit = NumberRange.new(3, 3),
		Molten = NumberRange.new(5, 7),
	}),
	-- The blast under a standing doll's pop (DecoyBlast, on the floor): its rings were made for a BlastRadius of
	-- BLAST_MADE_FOR, and are grown to the Decoy's own (Data/Abilities/Decoy), so what is seen is what is struck.
	BLAST_MADE_FOR = 12,
	BLAST_PILLAR = NumberRange.new(10, 14),
	BLAST_PIXELS = NumberRange.new(18, 23),
	BLAST_SHADES = NumberRange.new(8, 11),
	BLAST_FLECKS = NumberRange.new(14, 20),
	BLAST_PUFFS = NumberRange.new(10, 14),
	-- The scraps it pops into: this many, thrown this fast across the floor and up.
	SCRAPS = NumberRange.new(14, 18),
	SCRAP_SIDE = NumberRange.new(8, 26),
	SCRAP_LIFT = NumberRange.new(12, 30),
	PIECE_PARTS = 40,
	-- A doll whose pop never came is taken down this long after it should have gone.
	LATE_SECONDS = 1.5,
	-- The doll's scraps: its paint's own tones (decoy.py's ramps), as its parts are white under their map. The skin
	-- twice, as there is most of it.
	DOLL_COLORS = table.freeze({
		Color3.fromHex("fcc72e"),
		Color3.fromHex("ffdc4a"),
		Color3.fromHex("2b83ee"),
		Color3.fromHex("52ba38"),
		Color3.fromHex("f43b90"),
		Color3.fromHex("f5e3c2"),
	}),
	-- While the doll is not in the place, a block one of R6's shape stands in, in an inflatable's skin and colours.
	MATERIAL = Enum.Material.SmoothPlastic,
	REFLECTANCE = 0.18,
	SKIN = Color3.fromRGB(245, 205, 48),
	TOP = Color3.fromRGB(43, 131, 238),
	LEGS = Color3.fromRGB(82, 186, 56),
})

-- Blast is nil in a place saved before the kit had it: the doll then goes with its pop alone.
type TKit = { Bricks: { BasePart }, Land: TLayers, Ping: TLayers, Squeak: TLayers, Pop: TLayers, Blast: TLayers? }

-- The doll: its six parts in decoyPose.PARTS' order and their sizes at the doll's own size, so any size is a write
-- of each part's Size and CFrame.
type TDoll = {
	Model: Model,
	Parts: { BasePart },
	Sizes: { Vector3 },
	-- Scratch for BulkMoveTo, and the size it was last written at.
	CFrames: { CFrame },
	Scale: number,
	Height: number,
	Colors: { Color3 },
	-- How it is posed (decoyPose): each part's place in the torso's rest frame, the torso's rest in the feet's frame,
	-- and the body's size.
	Locals: { CFrame },
	TorsoRest: CFrame,
	Unit: number,
	-- Scratch: each part's move, and every part's place from its feet as posed now.
	Frames: { CFrame },
	Posed: { CFrame },
}

type TDecoy = {
	Doll: TDoll,
	From: Vector3,
	To: Vector3,
	-- Where its feet are now.
	At: Vector3,
	Facing: CFrame,
	ThrownAt: number,
	LandsAt: number,
	EndsAt: number,
	HasLanded: boolean,
	NextPingAt: number,
	-- The lean a blow gave it (radians, about X and Z) and how fast it is going, and the GameClock of its last squeak.
	LeanX: number,
	LeanZ: number,
	LeanVelocityX: number,
	LeanVelocityZ: number,
	SqueakedAt: number,
	SwayPhase: number,
	-- Its pose, the rows a dance moves it to this frame and the rows it stands in (decoyPose.TRows), each limb's flop
	-- (forward and out, radians, and how fast), and whether the pose it holds is the settled one.
	Pose: decoyPose.TPose,
	Target: { { number } },
	Rows: { { number } },
	Flop: { number },
	FlopVelocity: { number },
	IsStill: boolean,
	-- The dances it does in turn through its life, each an equal share of it (a story's), and scratch rows for the one
	-- it leaves as it blends into the next; nil holds Pose all its life.
	Dances: { decoyPose.TPose }?,
	Leaving: { { number } },
}

local random = Random.new()
local pieces = thrownPieces.NewPool("DecoyPieces", Tune.PIECE_PARTS)
local kit: TKit? = nil
local hasWarned = false
local hasWarnedDoll = false
local decoys: { [number]: TDecoy } = {}
local folder: Folder? = nil

-- Every particle of `layers` grown `factor` times, in size and in how far it flies: one copy, grown once.
local function grow(layers: TLayers, factor: number)
	if factor == 1 then return end
	for _, emitter in layers.Emitters do
		local points = {}
		for _, point in emitter.Size.Keypoints do
			points[#points + 1] = NumberSequenceKeypoint.new(point.Time, point.Value * factor, point.Envelope * factor)
		end
		emitter.Size = NumberSequence.new(points)
		emitter.Speed = NumberRange.new(emitter.Speed.Min * factor, emitter.Speed.Max * factor)
	end
end

-- The kit's templates; nil (said once) while they are not in the place, when the doll stands and goes with no burst.
-- A miss is asked again, so templates that reach the client late are still found.
local function kitOf(): TKit?
	if kit then return kit end

	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local templates = if effects then effects:FindFirstChild(KIT) else nil
	local land = if templates then layersOf(templates:FindFirstChild("DecoyLand")) else nil
	local ping = if templates then layersOf(templates:FindFirstChild("DecoyPing")) else nil
	local squeak = if templates then layersOf(templates:FindFirstChild("DecoySqueak")) else nil
	local pop = if templates then layersOf(templates:FindFirstChild("DecoyPop")) else nil
	if not templates or not land or not ping or not squeak or not pop then
		if not hasWarned then
			hasWarned = true
			warn(`[decoyFx] no ReplicatedStorage.Effects.{KIT}; the decoy's bursts are not drawn`)
		end
		return nil
	end

	local bricks = {}
	local debris = templates:FindFirstChild("Debris")
	if debris then
		for _, child in debris:GetChildren() do
			if child:IsA("BasePart") then bricks[#bricks + 1] = child end
		end
	end

	local blast = layersOf(templates:FindFirstChild("DecoyBlast"))
	local decoy = DataCore.Abilities.ById[EAbilitiesIds.Decoy]
	if blast and decoy and decoy.BlastRadius then grow(blast, decoy.BlastRadius / Tune.BLAST_MADE_FOR) end
	local found = {
		Bricks = bricks,
		Land = land,
		Ping = ping,
		Squeak = squeak,
		Pop = pop,
		Blast = blast,
	}
	kit = found
	return found
end

local function isNear(position: Vector3): boolean
	return (Workspace.CurrentCamera.CFrame.Position - position).Magnitude <= Tune.RANGE
end

local function folderOf(): Folder
	local found = folder
	if found then return found end
	local made = Instance.new("Folder")
	made.Name = "Decoys"
	made.Parent = Workspace
	folder = made
	return made
end

-- An R6 shape in the block doll's colours, feet at the origin, while the doll is not in the place.
local function blockBody(): Model
	local model = Instance.new("Model")
	local function limb(name: string, size: Vector3, at: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(at)
		part.Color = color
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
	end

	limb("Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, 1, 0), Tune.LEGS)
	limb("Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, 1, 0), Tune.LEGS)
	limb("Torso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), Tune.TOP)
	limb("Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 3, 0), Tune.SKIN)
	limb("Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 3, 0), Tune.SKIN)
	limb("Head", Vector3.new(1.2, 1.2, 1.2), Vector3.new(0, 4.6, 0), Tune.SKIN)
	return model
end

-- A copy of the doll, or the block one (said once) while it is not in the place.
local function dollModel(): (Model, boolean)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local template = if models then models:FindFirstChild("Decoy") else nil
	if template and template:IsA("Model") then return template:Clone(), true end
	if not hasWarnedDoll then
		hasWarnedDoll = true
		warn("[decoyFx] no ReplicatedStorage.Models.Decoy; a block doll stands in")
	end
	return blockBody(), false
end

-- A doll parked out of sight: every part anchored and out of every query.
local function buildDoll(): TDoll
	local model, isDoll = dollModel()
	model.Name = "Decoy"

	local bounds, extents = model:GetBoundingBox()
	local feet = CFrame.new(bounds.Position - Vector3.new(0, extents.Y / 2, 0))
	local count = #decoyPose.PARTS
	local parts, sizes, offsets, colors =
		table.create(count), table.create(count), table.create(count), table.create(count)
	for index, name in decoyPose.PARTS do
		local part = model:FindFirstChild(name) :: BasePart
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		if not isDoll then
			part.Material = Tune.MATERIAL
			part.Reflectance = Tune.REFLECTANCE
		end
		parts[index] = part
		sizes[index] = part.Size
		offsets[index] = feet:ToObjectSpace(part.CFrame)
		colors[index] = part.Color
	end

	local torsoRest = offsets[1]
	local locals = table.create(count)
	for index, offset in offsets do
		locals[index] = torsoRest:ToObjectSpace(offset)
	end
	model.Parent = folderOf()
	return {
		Model = model,
		Parts = parts,
		Sizes = sizes,
		CFrames = table.create(count),
		Scale = 0,
		Height = extents.Y,
		Colors = if isDoll then Tune.DOLL_COLORS else colors,
		Locals = locals,
		TorsoRest = torsoRest,
		Unit = sizes[1].Y / 2,
		Frames = table.create(count),
		Posed = offsets,
	}
end

-- Lays `doll` out in `rows` (decoyPose.TRows) into its Posed, its lowest corner on its feet's floor.
local function pose(doll: TDoll, rows: decoyPose.TRows)
	local frames, posed, locals, sizes, rest = doll.Frames, doll.Posed, doll.Locals, doll.Sizes, doll.TorsoRest
	decoyPose.Frames(rows, doll.Unit, frames)
	local lowest = math.huge
	for index, frame in frames do
		local at, half = rest * frame * locals[index], sizes[index] / 2
		posed[index] = at
		local reach = math.abs(at.XVector.Y) * half.X
			+ math.abs(at.YVector.Y) * half.Y
			+ math.abs(at.ZVector.Y) * half.Z
		lowest = math.min(lowest, at.Y - reach)
	end

	local lift = Vector3.new(0, rows[#rows][2] * doll.Unit - lowest, 0)
	for index, at in posed do
		posed[index] = at + lift
	end
end

-- Stands the doll with its feet at `feet`, `scale` times the avatar. A change of size rewrites every part's Size; the
-- rest is one BulkMoveTo.
local function place(doll: TDoll, feet: CFrame, scale: number)
	local parts, cframes = doll.Parts, doll.CFrames
	local isResized = scale ~= doll.Scale
	doll.Scale = scale
	for index, offset in doll.Posed do
		cframes[index] = feet * (offset.Rotation + offset.Position * scale)
		if isResized then parts[index].Size = doll.Sizes[index] * scale end
	end

	Workspace:BulkMoveTo(parts, cframes, Enum.BulkMoveMode.FireCFrameChanged)
end

-- What a popped doll's scraps fall onto; nil is Workspace.Arena. The lobby's range names its own hall.
function decoyFx.SetFloorParams(params: RaycastParams?)
	pieces.FloorParams = params
end

-- Throws a decoy: `key` names it (and picks its pose), and it goes from `from` to the floor at `to` in
-- `flightSeconds`, then stands for `lifeSeconds`. `dances` (decoyPose names) it does in turn instead.
function decoyFx.Throw(
	key: number,
	from: Vector3,
	to: Vector3,
	flightSeconds: number,
	lifeSeconds: number,
	dances: { string }?
)
	if decoys[key] then decoyFx.Pop(key) end

	local now = TimeCore.GameClock
	local back = Vector3.new(from.X - to.X, 0, from.Z - to.Z)
	local doll = buildDoll()
	pose(doll, decoyPose.TUCK)
	local rows, target = table.create(#decoyPose.TUCK), table.create(#decoyPose.TUCK)
	local leaving = table.create(#decoyPose.TUCK)
	for index, row in decoyPose.TUCK do
		rows[index] = table.clone(row)
		target[index] = table.clone(row)
		leaving[index] = table.clone(row)
	end
	local dancing: { decoyPose.TPose } = {}
	for _, name in dances or {} do
		local found = decoyPose.Named(name)
		if found then table.insert(dancing, found) end
	end
	decoys[key] = {
		Doll = doll,
		From = from,
		To = to,
		At = from,
		-- It lands looking back at whoever threw it.
		Facing = if back.Magnitude > 0.1 then CFrame.lookAt(Vector3.zero, back) else CFrame.identity,
		ThrownAt = now,
		LandsAt = now + flightSeconds,
		EndsAt = now + flightSeconds + lifeSeconds,
		HasLanded = false,
		NextPingAt = 0,
		LeanX = 0,
		LeanZ = 0,
		LeanVelocityX = 0,
		LeanVelocityZ = 0,
		SqueakedAt = -math.huge,
		SwayPhase = random:NextNumber(0, math.pi * 2),
		Pose = if #dancing > 0 then dancing[1] else decoyPose.Of(key),
		Target = target,
		Rows = rows,
		Flop = table.create(#decoyPose.PARTS * 2, 0),
		FlopVelocity = table.create(#decoyPose.PARTS * 2, 0),
		IsStill = false,
		Dances = if #dancing > 0 then dancing else nil,
		Leaving = leaving,
	}
end

-- A blow landed on it: it is knocked over a way, squeezed, and throws a ring and a few pixels.
function decoyFx.Squeak(key: number)
	local decoy = decoys[key]
	if not decoy or not decoy.HasLanded then return end

	local turn = random:NextNumber(0, math.pi * 2)
	decoy.LeanVelocityX += math.cos(turn) * Tune.KNOCK
	decoy.LeanVelocityZ += math.sin(turn) * Tune.KNOCK
	decoy.SqueakedAt = TimeCore.GameClock
	for part, kick in Tune.FLOP do
		local way = random:NextNumber(0, math.pi * 2)
		decoy.FlopVelocity[part * 2 - 1] += math.cos(way) * kick
		decoy.FlopVelocity[part * 2] += math.sin(way) * kick
	end
	decoy.IsStill = false

	local chest = decoy.To + Vector3.new(0, decoy.Doll.Height * Tune.SCALE * 0.6, 0)
	SoundsCore.PlayWorldNamed(Tune.SOUND_GROUP, "DecoySqueak", chest)

	local found = kitOf()
	if not found or not isNear(chest) then return end
	local squeak = found.Squeak
	squeak.Attachment.CFrame = CFrame.new(chest)
	emit(squeak, "Frame", 1)
	emit(squeak, "Pixels", roll(Tune.SQUEAK_PIXELS))
	emit(squeak, "Shade", roll(Tune.SQUEAK_SHADES))
end

-- It goes: a burst where its chest was and scraps in its own colours. One that was standing blasts the floor round
-- it too, and its feet are returned for whoever shakes the view; nil for one caught in the air.
function decoyFx.Pop(key: number): Vector3?
	local decoy = decoys[key]
	if not decoy then return nil end
	decoys[key] = nil

	local doll = decoy.Doll
	local chest = decoy.At + Vector3.new(0, doll.Height * doll.Scale * 0.6, 0)
	local blastAt = if decoy.HasLanded then decoy.To else nil
	doll.Model:Destroy()
	SoundsCore.PlayWorldNamed(Tune.SOUND_GROUP, "DecoyPop", chest)

	local found = kitOf()
	if not found or not isNear(chest) then return blastAt end
	local pop = found.Pop
	pop.Attachment.CFrame = CFrame.new(chest)
	emit(pop, "Bloom", 1)
	emit(pop, "Core", 1)
	emit(pop, "Frame", 1)
	emit(pop, "Pixels", roll(Tune.POP_PIXELS))
	emit(pop, "Flecks", roll(Tune.POP_FLECKS))
	emit(pop, "Puffs", roll(Tune.POP_PUFFS))
	for name, count in Tune.POP_GLOW do
		emit(pop, name, roll(count))
	end

	local blast = found.Blast
	if blast and blastAt then
		blast.Attachment.CFrame = CFrame.new(blastAt + Vector3.new(0, 0.08, 0))
		emit(blast, "Wash", 1)
		emit(blast, "Shock", 1)
		emit(blast, "Echo", 1)
		emit(blast, "Pillar", roll(Tune.BLAST_PILLAR))
		emit(blast, "Pixels", roll(Tune.BLAST_PIXELS))
		emit(blast, "Shade", roll(Tune.BLAST_SHADES))
		emit(blast, "Under", 1)
		emit(blast, "Scorch", 1)
		emit(blast, "Flecks", roll(Tune.BLAST_FLECKS))
		emit(blast, "Puffs", roll(Tune.BLAST_PUFFS))
	end

	local bricks = found.Bricks
	local distance = (Workspace.CurrentCamera.CFrame.Position - chest).Magnitude
	local count = thrownPieces.Allowed(pieces, roll(Tune.SCRAPS), distance)
	local colors = doll.Colors
	local floor = thrownPieces.FloorUnder(chest, pieces.FloorParams)
	for _ = 1, if #bricks > 0 then count else 0 do
		local turn = random:NextNumber(0, math.pi * 2)
		local velocity = Vector3.new(math.cos(turn), 0, math.sin(turn)) * between(Tune.SCRAP_SIDE)
			+ Vector3.new(0, between(Tune.SCRAP_LIFT), 0)
		thrownPieces.Throw(
			pieces,
			bricks[random:NextInteger(1, #bricks)],
			colors[random:NextInteger(1, #colors)],
			chest + random:NextUnitVector() * (doll.Height * 0.25),
			velocity,
			floor
		)
	end

	return blastAt
end

-- Where a thrown doll is `share` of the way through its flight: up over the higher end and down, tumbling.
local function inFlight(decoy: TDecoy, share: number): CFrame
	local from, to = decoy.From, decoy.To
	local top = math.max(from.Y, to.Y) + Tune.ARC_HEIGHT + (to - from).Magnitude * Tune.ARC_SHARE
	local position = from:Lerp(to, share)
	local lift = top - (from.Y + (to.Y - from.Y) * share)
	local height = position.Y + lift * 4 * share * (1 - share)
	return CFrame.new(position.X, height, position.Z)
		* decoy.Facing
		* CFrame.Angles(-share * Tune.TUMBLES * math.pi * 2, 0, 0)
end

local function land(decoy: TDecoy)
	decoy.HasLanded = true
	decoy.At = decoy.To
	local found = kitOf()
	if not found or not isNear(decoy.To) then return end
	local layers = found.Land
	layers.Attachment.CFrame = CFrame.new(decoy.To + Vector3.new(0, 0.08, 0))
	emit(layers, "Wash", 1)
	emit(layers, "Frame", 1)
	emit(layers, "Pixels", roll(Tune.LAND_PIXELS))
	emit(layers, "Shade", roll(Tune.LAND_SHADES))
	emit(layers, "Puffs", roll(Tune.LAND_PUFFS))
end

-- How far a part has opened from its fold `seconds` after it began, on a spring of `hertz`: 0 to 1, past 1 a third
-- and back.
local function opening(seconds: number, hertz: number): number
	if seconds <= 0 then return 0 end
	local omega = 2 * math.pi * hertz
	local zeta = Tune.OPEN_DAMPING
	local damped = omega * math.sqrt(1 - zeta * zeta)
	local fade = math.exp(-zeta * omega * seconds)
	return 1 - fade * (math.cos(damped * seconds) + zeta * omega / damped * math.sin(damped * seconds))
end

-- `held`'s rows `seconds` into it, on a stand `lifeSeconds` long from there: its own, or a dance's moved into `out`.
local function posed(held: decoyPose.TPose, out: decoyPose.TRows, seconds: number, lifeSeconds: number): decoyPose.TRows
	local move = held.Move
	if not move then return held.Rows end
	for part, row in held.Rows do
		table.move(row, 1, #row, 1, out[part])
	end
	move(out, seconds, lifeSeconds)
	return out
end

-- The pose `decoy` is in `opened` seconds after landing, of a stand `life` long: its own, or with dances the one whose
-- share of its life this is, run as if its stand began there (67 speeding up to the pop), the one before it blended
-- out over DANCE_BLEND.
local function danced(decoy: TDecoy, opened: number, life: number): decoyPose.TRows
	local dances = decoy.Dances
	if not dances then return posed(decoy.Pose, decoy.Target, opened, life) end
	local share = life / #dances
	local index = math.clamp(math.floor(opened / share) + 1, 1, #dances)
	local from = share * (index - 1)
	decoy.Pose = dances[index]
	local target = posed(decoy.Pose, decoy.Target, opened - from, life - from)
	local into = (opened - from) / Tune.DANCE_BLEND
	if index == 1 or into >= 1 then return target end

	local before = from - share
	local last = posed(dances[index - 1], decoy.Leaving, opened - before, life - before)
	local k = into * into * (3 - 2 * into)
	local blended = decoy.Target
	for part, row in target do
		local out, was = blended[part], last[part]
		for channel, value in row do
			out[channel] = was[channel] + (value - was[channel]) * k
		end
	end

	return blended
end

-- The rows `decoy` stands in `opened` seconds after landing: each part between its fold and its pose (a dance's moved
-- for this moment), its limbs' flops on top, the arms and legs pushed out by the `swell`.
local function mix(decoy: TDecoy, opened: number, swell: number)
	local tuck, rows, flop = decoyPose.TUCK, decoy.Rows, decoy.Flop
	local target = danced(decoy, opened, decoy.EndsAt - decoy.LandsAt)

	for part, row in rows do
		local share = opening(opened - Tune.OPEN_DELAYS[part], Tune.OPEN_FREQUENCIES[part])
		local from, to = tuck[part], target[part]
		for channel, value in from do
			row[channel] = value + (to[channel] - value) * share
		end
	end

	for part = 2, #decoyPose.PARTS do
		rows[part][4] += flop[part * 2 - 1]
		rows[part][6] += flop[part * 2]
	end
	local spread = swell * swell
	rows[3][6] += Tune.SWELL_ARMS * spread
	rows[4][6] -= Tune.SWELL_ARMS * spread
	rows[5][6] += Tune.SWELL_LEGS * spread
	rows[6][6] -= Tune.SWELL_LEGS * spread
end

-- One step of `decoy`'s springs: the lean its blows gave it and each limb's flop. Whether a limb still flops.
local function stepSprings(decoy: TDecoy, dt: number): boolean
	local frequency = Tune.KNOCK_FREQUENCY
	local damping = 2 * Tune.KNOCK_DAMPING * frequency
	decoy.LeanVelocityX += (-frequency * frequency * decoy.LeanX - damping * decoy.LeanVelocityX) * dt
	decoy.LeanVelocityZ += (-frequency * frequency * decoy.LeanZ - damping * decoy.LeanVelocityZ) * dt
	decoy.LeanX += decoy.LeanVelocityX * dt
	decoy.LeanZ += decoy.LeanVelocityZ * dt

	local flopFrequency = Tune.FLOP_FREQUENCY
	local flopDamping = 2 * Tune.FLOP_DAMPING * flopFrequency
	local flop, velocity = decoy.Flop, decoy.FlopVelocity
	local isFlopping = false
	for index, value in flop do
		local speed = velocity[index] + (-flopFrequency * flopFrequency * value - flopDamping * velocity[index]) * dt
		value += speed * dt
		if math.abs(value) < 1e-3 and math.abs(speed) < 1e-2 then
			value, speed = 0, 0
		else
			isFlopping = true
		end
		flop[index], velocity[index] = value, speed
	end
	return isFlopping
end

-- A standing doll this frame: blown up (past full size and back as it lands) and sprung open into its pose, swaying,
-- leaning from its last blows on a spring with its limbs flopping, squeezed by a squeak, and calling; in the last of
-- its time swelling, its limbs spreading, shaking and calling faster. The pop is the server's word, so one whose word
-- is late stays swollen.
local function stand(decoy: TDecoy, now: number, dt: number)
	-- In steps no longer than SPRING_STEP: a long frame steps a stiff spring past where it can come back from.
	local isFlopping = false
	local left = dt
	while left > 0 do
		local step = math.min(left, Tune.SPRING_STEP)
		isFlopping = stepSprings(decoy, step)
		left -= step
	end

	local t = math.clamp((now - decoy.LandsAt) / Tune.INFLATE_SECONDS, 0, 1)
	local u = t - 1
	local inflated = 1 + (Tune.INFLATE_OVERSHOOT + 1) * u * u * u + Tune.INFLATE_OVERSHOOT * u * u
	local squeeze = math.clamp((now - decoy.SqueakedAt) / Tune.SQUEEZE_SECONDS, 0, 1)
	local swell = math.clamp(1 - (decoy.EndsAt - now) / Tune.SWELL_SECONDS, 0, 1)
	local scale = (Tune.FLIGHT_SCALE + (Tune.SCALE - Tune.FLIGHT_SCALE) * inflated)
		* (1 - Tune.SQUEEZE * math.sin(squeeze * math.pi))
		* (1 + Tune.SWELL * swell * swell)
	local phase = now + decoy.SwayPhase
	local shake = Tune.SWELL_SHAKE * swell * math.sin(now * Tune.SWELL_SHAKE_RATE)
	local feet = CFrame.new(decoy.To)
		* decoy.Facing
		* CFrame.Angles(
			decoy.LeanX + Tune.SWAY * math.sin(phase * Tune.SWAY_RATE),
			0,
			decoy.LeanZ + Tune.SWAY * math.sin(phase * Tune.SWAY_RATE_SIDE) + shake
		)
	-- Once its springs have settled a held pose is laid once and kept, until a blow or the swell moves it again.
	local opened = now - decoy.LandsAt
	local isStill = opened >= Tune.OPEN_SECONDS
		and swell == 0
		and not isFlopping
		and not decoy.Pose.Move
		and not decoy.Dances
	if not isStill or not decoy.IsStill then
		mix(decoy, opened, swell)
		pose(decoy.Doll, decoy.Rows)
	end
	decoy.IsStill = isStill
	-- Sizes are written in steps of a hundredth: a doll at rest rewrites none.
	place(decoy.Doll, feet, math.round(scale * 100) / 100)

	if now < decoy.NextPingAt then return end
	decoy.NextPingAt = now + (if swell > 0 then Tune.SWELL_PING_SECONDS else Tune.PING_SECONDS)
	-- The first ping is on the landing, which DecoyThrow already carries.
	if now - decoy.LandsAt >= Tune.PING_SECONDS then
		SoundsCore.PlayWorldNamed(Tune.SOUND_GROUP, "DecoyCall", decoy.To)
	end

	local found = kit
	if not found or not isNear(decoy.To) then return end
	found.Ping.Attachment.CFrame = CFrame.new(decoy.To + Vector3.new(0, 0.08, 0))
	emit(found.Ping, "Ping", 1)
end

-- Once a frame: every doll in the air or standing, and the scraps.
function decoyFx.Step(dt: number)
	thrownPieces.Step(pieces, TimeCore.TimeScale)
	local now = TimeCore.GameClock
	for key, decoy in decoys do
		if now >= decoy.EndsAt + Tune.LATE_SECONDS then
			decoyFx.Pop(key)
			continue
		end

		if now < decoy.LandsAt then
			local share = (now - decoy.ThrownAt) / math.max(decoy.LandsAt - decoy.ThrownAt, 1e-3)
			local feet = inFlight(decoy, share)
			decoy.At = feet.Position
			place(decoy.Doll, feet, Tune.FLIGHT_SCALE)
			continue
		end

		if not decoy.HasLanded then land(decoy) end
		stand(decoy, now, dt)
	end
end

return decoyFx
