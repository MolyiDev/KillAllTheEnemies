-- The treasure hunt's mounds and chests as drawn (EventsController.Hunt, and `Assets/effects/hunt` films them through
-- this module): a mound of stud dirt Parts built up out of the floor a layer at a time on a patch of dug earth, squashed
-- and tipped by blows, shrinking with its health, a layer blown off at each step and sinking at the end, its patch left
-- lying a while after it; the Wooden Chest under one, coming up a notch a step, rattling, popping open and sinking. A
-- chest of any rarity is drawn here, its moves and its look by its grade (chestFx).
-- ReplicatedStorage.Models.Events.WoodenChest (Studio-owned, Assets/models/Events/WoodenChest: a MeshPart a bone, each
-- with an Attachment `Joint` at its pivot) or a plain box until it is in. Each thing is a table its owner keeps and
-- steps; nothing here keeps a list of them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local chestFx = require(script.Parent.chestFx)
local huntFx = require(script.Parent.huntFx)
local chestShapes = require(ReplicatedStorage.Shared.Utils.chestShapes)

local huntPieces = {}

local UP = Vector3.yAxis
local STUD = "rbxassetid://7447638591"
local STUD_FACES = table.freeze({
	Enum.NormalId.Top,
	Enum.NormalId.Front,
	Enum.NormalId.Back,
	Enum.NormalId.Left,
	Enum.NormalId.Right,
})

-- A mound's pieces, about its feet before its turn: each a block of stud dirt (Size, Offset of its middle, Angles in
-- degrees) on a layer, the base 1 to the top 4, lighter toward the top (lit from above), in greyed browns: the arena's
-- ColorCorrection (Saturation 0.85) turned a plain brown orange in the first playtest. A low, wide heap of lumps off
-- each other's middles, tipped every way, with loose clods and two stones round its foot: five centred tiers, each
-- smaller, read as a heap of dung (the user, 2026-12-10). It stands 4.5 over 11 across, and the Wooden Chest (5.6
-- across, 4.35 tall) comes up through it. A step blows its top layer off (4, then 3, then 2); the rest goes as it is
-- dug out.
export type TPiece = { Size: Vector3, Offset: Vector3, Angles: Vector3, Layer: number, Color: Color3 }
local function piece(layer: number, size: Vector3, offset: Vector3, angles: Vector3, color: Color3): TPiece
	return table.freeze({ Size = size, Offset = offset, Angles = angles, Layer = layer, Color = color })
end
-- A piece narrower than this is a clod: one stud a tile, and it lands a beat after its layer.
local CLOD_WIDTH = 2.5
-- Its earth by layer, lighter toward the top, and its clods and stones.
local FOOT = Color3.fromRGB(88, 71, 58)
local FOOT_DARK = Color3.fromRGB(84, 68, 55)
local LUMP = Color3.fromRGB(100, 81, 65)
local LUMP_DARK = Color3.fromRGB(96, 77, 62)
local CROWN = Color3.fromRGB(112, 90, 72)
local TOP = Color3.fromRGB(122, 99, 78)
local CLOD = Color3.fromRGB(76, 61, 50)
local CLOD_DARK = Color3.fromRGB(64, 52, 43)
local STONE = Color3.fromRGB(116, 116, 112)
local PIECES: { TPiece } = table.freeze({
	-- The foot: two slabs crossed at a slant, so its outline is ragged, not a square.
	piece(1, Vector3.new(10.5, 1.3, 7.5), Vector3.new(0.4, 0.65, -0.5), Vector3.new(0, 10, 0), FOOT),
	piece(1, Vector3.new(8, 1.3, 9), Vector3.new(-0.8, 0.65, 0.6), Vector3.new(0, -14, 0), FOOT_DARK),
	piece(1, Vector3.new(1.5, 0.9, 1.3), Vector3.new(5.7, 0.4, 1.9), Vector3.new(10, 25, -12), CLOD),
	piece(1, Vector3.new(1.1, 0.7, 1), Vector3.new(-5.4, 0.35, -2.4), Vector3.new(0, 40, 15), CLOD_DARK),
	piece(1, Vector3.new(1.3, 0.8, 1.5), Vector3.new(-2.3, 0.4, 5.3), Vector3.new(-12, 15, 0), CLOD),
	piece(1, Vector3.new(0.9, 0.6, 0.9), Vector3.new(3.3, 0.3, -4.6), Vector3.new(0, 20, 10), CLOD_DARK),
	piece(1, Vector3.new(1, 0.7, 0.9), Vector3.new(-4.8, 0.35, 2.8), Vector3.new(0, 30, 8), STONE),
	piece(1, Vector3.new(0.7, 0.5, 0.8), Vector3.new(4.6, 0.25, -2.8), Vector3.new(15, 0, 0), STONE),
	-- Two lumps off the middle, tipped apart.
	piece(2, Vector3.new(6.8, 1.5, 5.6), Vector3.new(-1.3, 1.9, 0.4), Vector3.new(0, 22, 4), LUMP),
	piece(2, Vector3.new(5.2, 1.5, 4.8), Vector3.new(2, 1.8, -0.9), Vector3.new(5, -12, -7), LUMP_DARK),
	piece(2, Vector3.new(1.3, 0.9, 1.2), Vector3.new(3.9, 1.5, 2.4), Vector3.new(20, 10, 25), CLOD),
	-- The crown, turned across them.
	piece(3, Vector3.new(5, 1.4, 4.4), Vector3.new(0.1, 3, 0.1), Vector3.new(0, 38, -4), CROWN),
	piece(3, Vector3.new(1.2, 0.8, 1), Vector3.new(-2.6, 2.7, -1.8), Vector3.new(-15, 5, 20), CLOD_DARK),
	-- Its top: a flat clod tipped back and a chunk beside it.
	piece(4, Vector3.new(3.2, 1, 2.8), Vector3.new(-0.6, 3.95, 0.3), Vector3.new(6, 12, 0), TOP),
	piece(4, Vector3.new(1.5, 1.1, 1.3), Vector3.new(1.6, 3.7, -0.5), Vector3.new(18, 30, 14), CLOD),
})
local LAYERS = 4
-- Each step's layer blown off, by the step (1 to 3).
local STEP_LAYER = table.freeze({ 4, 3, 2 })
-- The colours its bricks fly in.
huntPieces.BRICKS = table.freeze({ FOOT, CROWN, CLOD, CLOD_DARK }) :: { Color3 }
-- The dug earth under it (Assets/effects/hunt/dirt_patch.py), white under its tint.
local PATCH = "rbxassetid://106777675605154"

local Tune = table.freeze({
	-- Building: a layer rises out of the floor every LAYER_DELAY, each over LAYER_SECONDS on a back-out ease (this much
	-- overshoot), its clods a beat after.
	LAYER_DELAY = 0.08,
	LAYER_SECONDS = 0.3,
	OVERSHOOT = 2.2,
	CLOD_DELAY = 0.05,
	-- Dug, it shrinks to this share of its size; its shown size springs to the health it has (this stiff, this
	-- damped), written in SIZE_STEPS steps of its range.
	SMALLEST = 0.5,
	SIZE_STIFFNESS = 260,
	SIZE_DAMPING = 18,
	SIZE_STEPS = 40,
	-- A blow squashes it (down by SQUASH of its height, out by half that), easing back at SQUASH_DECAY, and tips it away
	-- from the view by TIP degrees easing at TIP_DECAY. Its dirt flies at most every HIT_FX_SECONDS.
	SQUASH = 0.11,
	SQUASH_MAX = 0.22,
	SQUASH_DECAY = 16,
	TIP = 4,
	TIP_MAX = 9,
	TIP_DECAY = 12,
	HIT_FX_SECONDS = 0.07,
	-- A step blows its layer off with a bigger squash.
	STEP_SQUASH = 0.2,
	-- Sinking at the end, never a smooth slide (the user's): it trembles where it stands for SINK_TREMBLE, then goes this
	-- far down over the rest of this long, slow at first (SINK_EASE), shaking all the way (SINK_SHAKE studs aside and
	-- SINK_WOBBLE degrees at SINK_SHAKE_HZ), the shake easing off over the last SINK_SETTLE share as it goes under.
	MOUND_SINK_DEPTH = 9,
	MOUND_SINK_SECONDS = 2.2,
	SINK_TREMBLE = 0.4,
	SINK_EASE = 1.4,
	SINK_SHAKE = 0.3,
	SINK_WOBBLE = 3,
	SINK_SHAKE_HZ = 14,
	SINK_SETTLE = 0.3,
	-- Its chest rises to these shares of its height out of the floor at each step, and whole once dug, on a spring this
	-- stiff and damped (it overshoots, a pop up through the dirt). Its light comes on at the first step it is told
	-- (EventsService/Kinds/Hunt's REVEAL_STAGE), this bright, and brightens as it rises. RISEN with a knock's pulse
	-- at its strongest (glow 1.15) peaks at 0.35, OPEN is a flash (VFX.md 86).
	CHEST_RISE = table.freeze({ 0.3, 0.6, 0.85 }),
	RISE_STIFFNESS = 240,
	RISE_DAMPING = 15,
	LIGHT_BURIED = 0.14,
	LIGHT_RISEN = 0.25,
	LIGHT_OPEN = 0.5,
	LIGHT_OPEN_DECAY = 1.6,
	-- Its rattle builds over its grade's Build to its full beat (the chest's film, Models.md 77), full as it opens; in
	-- the hush before it opens its light drops to this share of RISEN and it shivers HUSH_TREMBLE degrees about
	-- HUSH_HZ.
	HUSH_LIGHT = 0.35,
	HUSH_TREMBLE = 0.7,
	HUSH_HZ = 23,
	-- Its light pulses this share brighter on each knock at the full build.
	KNOCK_LIGHT = 0.35,
	-- A knock lifts the lid over KICK_UP of it and clacks again over CLACK; the lock and handles come LOCK_LAG of a
	-- knock behind the lid. The body rocks on the last KNOCKS_HELD knocks, each a swing of PUSH_SWING half-turns a
	-- knock dying at PUSH_DAMP, and hops over HOP_SPAN of one. The knocks drift off an even beat by up to KNOCK_DRIFT
	-- of one. In the hush, what the last knock had up slams down over HUSH_SLAM, the body easing still over HUSH_SETTLE
	-- as its shiver comes in.
	KICK_UP = 0.55,
	CLACK = 0.25,
	LOCK_LAG = 0.12,
	KNOCKS_HELD = 4,
	PUSH_SWING = 0.9,
	PUSH_DAMP = 1.6,
	HOP_SPAN = 0.6,
	KNOCK_DRIFT = 0.18,
	HUSH_SLAM = 0.035,
	HUSH_SETTLE = 0.08,
	-- A tease: its lid thrown TEASE_LID degrees (its lock swinging TEASE_LOCK) and slammed shut over TEASE_SECONDS.
	TEASE_LID = 30,
	TEASE_LOCK = 40,
	TEASE_SECONDS = 0.26,
	-- A nudge while it stands shut (a chest waiting to be opened calling for it): two knocks NUDGE_KNOCK apart, the
	-- lid kicked NUDGE_LID degrees, the body hopping NUDGE_HOP studs and rocking NUDGE_ROLL degrees, the second knock
	-- NUDGE_SECOND of the first.
	NUDGE_KNOCK = 0.3,
	NUDGE_LID = 16,
	NUDGE_HOP = 0.32,
	NUDGE_ROLL = 6,
	NUDGE_SECOND = 0.6,
	-- Open, it stands its grade's Hold, then sinks CHEST_SINK_DEPTH over CHEST_SINK_SECONDS the mounds' way: it
	-- trembles for CHEST_TREMBLE, then shakes its way down, faster and faster (CHEST_SINK_EASE).
	-- Sounds.Events.HuntChestSink is cut to this second: change them together.
	CHEST_SINK_SECONDS = 1,
	CHEST_TREMBLE = 0.2,
	CHEST_SINK_EASE = 1.6,
	-- The Wooden Chest's open lid stands 3 over its 4.35: all of it under (a bigger chest's grown with its size).
	CHEST_SINK_DEPTH = 9,
	-- Its light this many times its mouth's height over its foot (at its lid).
	LIGHT_OVER_MOUTH = 1.45,
	-- The dug earth under it: this wide, tinted this, growing in from PATCH_FROM of its size over the build in
	-- PATCH_STEPS steps; left behind it is dug out, it lies PATCH_HOLD, then fades over PATCH_FADE.
	PATCH_SIZE = 24,
	PATCH_TINT = Color3.fromRGB(100, 90, 82),
	PATCH_FROM = 0.35,
	PATCH_STEPS = 8,
	PATCH_BUILD = 0.5,
	PATCH_HOLD = 5,
	PATCH_FADE = 1.5,
	-- The plain box the chest is drawn as until its model is in.
	BOX_SIZE = Vector3.new(5.6, 4.3, 4.1),
	BOX_COLOR = Color3.fromRGB(150, 98, 52),
})

huntPieces.MOUND_SINK_SECONDS = Tune.MOUND_SINK_SECONDS
-- Seconds into a nudge its lid lands from each of its two knocks (its kick up is KICK_UP of a knock): where a knock is
-- heard.
huntPieces.NUDGE_LANDS = table.freeze({ Tune.KICK_UP * Tune.NUDGE_KNOCK, (1 + Tune.KICK_UP) * Tune.NUDGE_KNOCK })

-- A spring toward a target: where it is and how fast it moves.
type TSpring = { Value: number, Speed: number }

export type TMound = {
	InstanceId: number,
	Feet: Vector3,
	Turn: CFrame,
	MaxHealth: number,
	-- Its health as the blows this client saw took it (corrected down at each step the server tells).
	Health: number,
	Stage: number,
	HasChest: boolean,
	Model: Model,
	Parts: { BasePart },
	Pieces: { TPiece },
	-- Each piece's tip, from its Angles (mirrored with the layout).
	Tips: { CFrame },
	-- The dug earth it stands on: it outlives the mound (TakePatch).
	Patch: TPatch,
	-- The clock its building started at; nil once built.
	BuiltFrom: number?,
	-- Its shown size (a spring to the health share), the size step last written, its squash and tip.
	Size: TSpring,
	SizeStep: number,
	Squash: number,
	SquashStep: number,
	Tip: number,
	TipAxis: Vector3,
	-- The highest layer still on it.
	Top: number,
	HitFxAt: number,
	ReachAt: number,
	-- Sinking at the end: the clock it started, the next puff; nil while it stands.
	SinkFrom: number?,
	NextPuffAt: number,
	IsAwake: boolean,
}

-- The dug earth under a mound: its flat part and Decal, the clock it started growing in, and once its mound is gone, the
-- clock it starts fading; its size step and transparency last written.
export type TPatch = {
	Part: Part,
	Decal: Decal,
	From: number,
	FadeFrom: number?,
	Step: number,
	Shown: number,
}

-- A chest's drawn model: its root (placed each frame), the joints a pose turns, and its light.
type TChestModel = {
	Model: Model,
	Root: BasePart,
	Height: number,
	Shape: chestShapes.TChestShape,
	Lid: Motor6D?,
	Lock: Motor6D?,
	HandleL: Motor6D?,
	HandleR: Motor6D?,
	Loot: Motor6D?,
	Light: PointLight,
}

export type TChest = {
	InstanceId: number,
	Feet: Vector3,
	Turn: CFrame,
	Drawn: TChestModel,
	-- Its look by its rarity, and what it rolled for itself (chestFx).
	Fx: chestFx.TState,
	-- How far it is out of the floor (a spring, 0 buried to 1 standing on it) and where it is going.
	Rise: TSpring,
	RiseTo: number,
	-- Clock: its rattle's start (nil until dug), when it is due to open, its pop (nil until it opens), its sinking (nil
	-- until then).
	ShakeFrom: number?,
	OpensAt: number,
	PopFrom: number?,
	SinkFrom: number?,
	-- Whether its sink has started (StepChest tells its first frame once), and its tease has flashed.
	IsSinking: boolean,
	IsTeased: boolean,
	Light: number,
	-- Clock its last nudge started at (nil for none), and the way it rocks.
	NudgeFrom: number?,
	NudgeSide: number,
}

local random = Random.new()

-- One step of a spring toward `target`.
local function stepSpring(spring: TSpring, target: number, stiffness: number, damping: number, dt: number)
	spring.Speed += ((target - spring.Value) * stiffness - spring.Speed * damping) * dt
	spring.Value += spring.Speed * dt
end

-- 0 to 1 with an overshoot past 1 on the way (a back-out ease).
local function backOut(u: number): number
	local k = Tune.OVERSHOOT
	local v = u - 1
	return 1 + (k + 1) * v * v * v + k * v * v
end

-- A spring let go from 0 toward 1: where it is `t` seconds on (the chest's film's, Models.md 77).
local function letGo(t: number, hz: number, damp: number): number
	if t <= 0 then return 0 end
	local w = 2 * math.pi * hz
	local wd = w * math.sqrt(1 - damp * damp)
	return 1 - math.exp(-damp * w * t) * (math.cos(wd * t) + damp * w / wd * math.sin(wd * t))
end

-- ============================== A mound

local function newPart(spec: TPiece): Part
	local part = Instance.new("Part")
	part.Name = `Layer{spec.Layer}`
	part.Size = spec.Size
	part.Color = spec.Color
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	-- The plaza's stud, two studs a tile, one on a clod.
	local tile = if spec.Size.X < CLOD_WIDTH then 1 else 2
	for _, face in STUD_FACES do
		local texture = Instance.new("Texture")
		texture.Name = "Stud"
		texture.Texture = STUD
		texture.Face = face
		texture.StudsPerTileU = tile
		texture.StudsPerTileV = tile
		texture.Parent = part
	end
	return part
end

-- The dug earth under a mound at `feet`, turned `turn`, unseen until its mound is built (Build, or ShowPatch).
local function newPatch(feet: Vector3, turn: CFrame): TPatch
	local part = Instance.new("Part")
	part.Name = "Patch"
	part.Size = Vector3.new(Tune.PATCH_SIZE, 0.05, Tune.PATCH_SIZE)
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	-- Just over the floor: under any blow's floor marks, over the floor's own studs.
	part.CFrame = CFrame.new(feet + UP * 0.03) * turn
	local decal = Instance.new("Decal")
	decal.Texture = PATCH
	decal.Face = Enum.NormalId.Top
	decal.Color3 = Tune.PATCH_TINT
	decal.Transparency = 1
	decal.Parent = part
	return { Part = part, Decal = decal, From = math.huge, FadeFrom = nil, Step = -1, Shown = 0 }
end

-- A mound at `feet` of `maxHealth`, out of sight under the floor until it is drawn: each a turn and maybe a mirror of
-- the one layout, on its dug earth. Its owner parents its Model; its patch is in it until TakePatch.
function huntPieces.NewMound(instanceId: number, feet: Vector3, maxHealth: number): TMound
	local model = Instance.new("Model")
	model.Name = `Mound{instanceId}`
	local mirror = if random:NextNumber() < 0.5 then -1 else 1
	local placed: { TPiece } = table.create(#PIECES)
	local parts: { BasePart } = table.create(#PIECES)
	local tips: { CFrame } = table.create(#PIECES)
	for i, spec in PIECES do
		-- Mirrored across x: a turn about y or z changes sign.
		local angles = spec.Angles * Vector3.new(1, mirror, mirror)
		local mirrored = piece(spec.Layer, spec.Size, spec.Offset * Vector3.new(mirror, 1, 1), angles, spec.Color)
		placed[i] = mirrored
		tips[i] = CFrame.Angles(math.rad(angles.X), math.rad(angles.Y), math.rad(angles.Z))
		local part = newPart(mirrored)
		part.CFrame = CFrame.new(feet - UP * 20)
		part.Parent = model
		parts[i] = part
	end
	local turn = CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
	local patch = newPatch(feet, turn)
	patch.Part.Parent = model
	return {
		InstanceId = instanceId,
		Feet = feet,
		Turn = turn,
		MaxHealth = math.max(maxHealth, 1),
		Health = maxHealth,
		Stage = 0,
		HasChest = false,
		Model = model,
		Parts = parts,
		Pieces = placed,
		Tips = tips,
		Patch = patch,
		BuiltFrom = nil,
		Size = { Value = 1, Speed = 0 },
		SizeStep = -1,
		Squash = 0,
		SquashStep = -1,
		Tip = 0,
		TipAxis = Vector3.xAxis,
		Top = LAYERS,
		HitFxAt = -math.huge,
		ReachAt = -math.huge,
		SinkFrom = nil,
		NextPuffAt = 0,
		IsAwake = true,
	}
end

-- The shown size's share of its full size, from the spring: SMALLEST at no health, 1 at full.
local function sizeOf(mound: TMound): number
	return Tune.SMALLEST + (1 - Tune.SMALLEST) * math.clamp(mound.Size.Value, 0, 1.2)
end

-- Where its top is now (the middle of its highest layer's top), for what flies off it.
function huntPieces.TopOf(mound: TMound): Vector3
	local height = 0
	for _, spec in mound.Pieces do
		if spec.Layer <= mound.Top then height = math.max(height, spec.Offset.Y + spec.Size.Y / 2) end
	end
	return mound.Feet + UP * (height * sizeOf(mound))
end

-- Its building starts now (`clock`): layer by layer up out of the floor.
function huntPieces.Build(mound: TMound, clock: number)
	mound.BuiltFrom = clock
	mound.IsAwake = true
	mound.Patch.From = clock
end

-- Shown at once (a player who came in): its earth already lies there.
function huntPieces.ShowPatch(mound: TMound)
	mound.Patch.From = -math.huge
end

-- Its dug earth, to lie on after the mound is gone (into `parent`), fading from `clock` + PATCH_HOLD: where it was dug
-- stays marked while its chest stands.
function huntPieces.TakePatch(mound: TMound, clock: number, parent: Instance): TPatch
	local patch = mound.Patch
	patch.Part.Parent = parent
	-- One already fading (its mound sank) keeps its fade.
	if not patch.FadeFrom then patch.FadeFrom = clock + Tune.PATCH_HOLD end
	return patch
end

-- Fading at once from `clock` (the hunt over: it goes with its sinking mound).
function huntPieces.FadePatch(patch: TPatch, clock: number)
	local fadeFrom = patch.FadeFrom
	if fadeFrom and fadeFrom <= clock then return end
	patch.FadeFrom = clock
end

-- One frame of a patch at `clock`: grown in with its mound, faded out after it, its size and transparency written
-- only on a new step. Returns false once it has faded (its owner destroys it).
function huntPieces.StepPatch(patch: TPatch, clock: number): boolean
	local fadeFrom = patch.FadeFrom
	local steps = Tune.PATCH_STEPS
	-- Grown in whole and not fading: nothing to work out.
	if not fadeFrom and patch.Shown == 1 and patch.Step == steps then return true end
	local grow = math.clamp((clock - patch.From) / Tune.PATCH_BUILD, 0, 1)
	local fade = if fadeFrom then math.clamp((clock - fadeFrom) / Tune.PATCH_FADE, 0, 1) else 0
	if fade >= 1 then return false end
	local sizeStep = math.round((1 - (1 - grow) ^ 2) * steps)
	if sizeStep ~= patch.Step then
		patch.Step = sizeStep
		local share = Tune.PATCH_FROM + (1 - Tune.PATCH_FROM) * sizeStep / steps
		patch.Part.Size = Vector3.new(Tune.PATCH_SIZE * share, 0.05, Tune.PATCH_SIZE * share)
	end
	local shown = math.round(math.min(grow * 1.6, 1) * (1 - fade) * steps) / steps
	if shown ~= patch.Shown then
		patch.Shown = shown
		patch.Decal.Transparency = 1 - shown
	end
	return true
end

-- Dug to `stage` (0 to 3): its health no more than that step's, each step's layer gone. With `isShown`, the layers
-- that go are blown off with a squash (its top before, for what flies off it, is returned); else they are just gone
-- (a player who came in).
function huntPieces.DigTo(mound: TMound, stage: number, isShown: boolean): Vector3
	local top = huntPieces.TopOf(mound)
	mound.Stage = math.max(mound.Stage, stage)
	mound.Health = math.min(mound.Health, mound.MaxHealth * (1 - stage / 4))
	if not isShown then mound.Size.Value = mound.Health / mound.MaxHealth end
	for k = 1, math.min(stage, #STEP_LAYER) do
		mound.Top = math.min(mound.Top, STEP_LAYER[k] - 1)
	end
	for i, spec in mound.Pieces do
		if spec.Layer > mound.Top then mound.Parts[i].Parent = nil end
	end
	if isShown then mound.Squash = math.min(mound.Squash + Tune.STEP_SQUASH, Tune.SQUASH_MAX) end
	mound.IsAwake = true
	return top
end

-- A blow of `damage` on it landing at `at`, seen from `from`: squashed, tipped away from the view, its dirt thrown
-- where it landed (at most every HIT_FX_SECONDS of `clock`).
function huntPieces.Strike(mound: TMound, at: Vector3, damage: number, from: Vector3, clock: number)
	mound.Health = math.max(mound.Health - damage, 0)
	mound.Squash = math.min(mound.Squash + Tune.SQUASH, Tune.SQUASH_MAX)
	local away = mound.Feet - from
	away = Vector3.new(away.X, 0, away.Z)
	if away.Magnitude > 1e-3 then mound.TipAxis = UP:Cross(away.Unit) end
	mound.Tip = math.min(mound.Tip + Tune.TIP, Tune.TIP_MAX)
	mound.IsAwake = true
	if clock - mound.HitFxAt < Tune.HIT_FX_SECONDS then return end
	mound.HitFxAt = clock
	local top = huntPieces.TopOf(mound)
	local hit = Vector3.new(at.X, math.min(at.Y, top.Y), at.Z)
	huntFx.Hit(hit + Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)))
end

-- Sinking into the floor from `clock` (the hunt over).
function huntPieces.Sink(mound: TMound, clock: number)
	if mound.SinkFrom then return end
	mound.SinkFrom = clock
	mound.NextPuffAt = clock
	mound.IsAwake = true
end

-- Every piece still on it placed for its size, squash, tip, build and sinking at `clock`, its frames added to `parts`
-- and `frames` after `count` for one BulkMoveTo: sizes written only as their step changes. Returns the new count.
-- How a sinking thing shakes `t` seconds into its sink, `u` (0 to 1) of the way down, on its own `row` of noise: its
-- shift aside and its wobble, easing off over the last SINK_SETTLE share. Noise, not a sine: a shake that never
-- repeats. math.noise mostly stays within half its range: doubled, the shake reaches about SINK_SHAKE.
local function sinkShake(t: number, u: number, row: number): (Vector3, CFrame)
	local shake = 1 - math.clamp((u - (1 - Tune.SINK_SETTLE)) / Tune.SINK_SETTLE, 0, 1)
	local phase = t * Tune.SINK_SHAKE_HZ
	local aside = Vector3.new(math.noise(phase, row, 0), 0, math.noise(phase, row, 7)) * (2 * Tune.SINK_SHAKE * shake)
	local wobble = math.rad(2 * Tune.SINK_WOBBLE * shake)
	return aside, CFrame.Angles(math.noise(phase, row, 3) * wobble, 0, math.noise(phase, row, 5) * wobble)
end

local function drawMound(mound: TMound, clock: number, parts: { BasePart }, frames: { CFrame }, count: number): number
	local size = sizeOf(mound)
	local sizeStep = math.round(size * Tune.SIZE_STEPS)
	local squashStep = math.round(mound.Squash * Tune.SIZE_STEPS)
	local isResized = sizeStep ~= mound.SizeStep or squashStep ~= mound.SquashStep
	mound.SizeStep, mound.SquashStep = sizeStep, squashStep
	local across = sizeStep / Tune.SIZE_STEPS * (1 + squashStep / Tune.SIZE_STEPS * 0.5)
	local tall = sizeStep / Tune.SIZE_STEPS * (1 - squashStep / Tune.SIZE_STEPS)
	local scale = Vector3.new(across, tall, across)

	local base = CFrame.new(mound.Feet)
	local sinkFrom = mound.SinkFrom
	if sinkFrom then
		local t = clock - sinkFrom
		local u = math.clamp((t - Tune.SINK_TREMBLE) / (Tune.MOUND_SINK_SECONDS - Tune.SINK_TREMBLE), 0, 1)
		local aside, wobble = sinkShake(t, u, mound.InstanceId * 1.37)
		base = CFrame.new(mound.Feet - UP * (Tune.MOUND_SINK_DEPTH * u ^ Tune.SINK_EASE) + aside) * wobble
	end
	base = base * CFrame.fromAxisAngle(mound.TipAxis, math.rad(mound.Tip)) * mound.Turn

	local builtFrom = mound.BuiltFrom
	local isBuilding = false
	for i, spec in mound.Pieces do
		if spec.Layer > mound.Top then continue end
		local part = mound.Parts[i]
		local drop = 0
		if builtFrom then
			local isClod = spec.Size.X < CLOD_WIDTH
			local from = builtFrom + (spec.Layer - 1) * Tune.LAYER_DELAY + (if isClod then Tune.CLOD_DELAY else 0)
			local u = math.clamp((clock - from) / Tune.LAYER_SECONDS, 0, 1)
			if u < 1 then isBuilding = true end
			drop = (spec.Offset.Y + spec.Size.Y) * (1 - backOut(u))
		end
		if isResized then part.Size = spec.Size * scale end
		count += 1
		parts[count] = part
		frames[count] = base * CFrame.new(spec.Offset * scale - UP * drop) * mound.Tips[i]
	end
	if builtFrom and not isBuilding then mound.BuiltFrom = nil end

	return count
end

-- One frame of it at `clock`: its size springs to its health, its squash and tip ease off, and if anything moved it is
-- drawn (once more as it settles, so its last pose is the rest one), its frames added to `parts` and `frames` after
-- `count`. Returns the new count.
function huntPieces.StepMound(
	mound: TMound,
	clock: number,
	dt: number,
	parts: { BasePart },
	frames: { CFrame },
	count: number
): number
	local share = math.clamp(mound.Health / mound.MaxHealth, 0, 1)
	stepSpring(mound.Size, share, Tune.SIZE_STIFFNESS, Tune.SIZE_DAMPING, dt)
	mound.Squash *= math.exp(-Tune.SQUASH_DECAY * dt)
	mound.Tip *= math.exp(-Tune.TIP_DECAY * dt)
	if mound.Squash < 0.005 then mound.Squash = 0 end
	if mound.Tip < 0.05 then mound.Tip = 0 end
	local isMoving = math.abs(mound.Size.Value - share) > 1e-3 or math.abs(mound.Size.Speed) > 1e-3
	local isAwake = mound.BuiltFrom ~= nil or mound.SinkFrom ~= nil or mound.Squash > 0 or mound.Tip > 0 or isMoving
	if isAwake or mound.IsAwake then count = drawMound(mound, clock, parts, frames, count) end
	mound.IsAwake = isAwake

	return count
end

-- ============================== A chest

local function buildBox(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Size = Tune.BOX_SIZE
	body.Color = Tune.BOX_COLOR
	body.Material = Enum.Material.WoodPlanks
	body.CFrame = CFrame.new(0, Tune.BOX_SIZE.Y / 2, 0)
	body.Parent = model
	return model
end

local function template(name: string): Model
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild(name) else nil
	if found and found:IsA("Model") then return found:Clone() end
	return buildBox(name)
end

-- `part` on a Weld to `root` where it is now, its offset written (never a WeldConstraint: the root moves before it
-- is parented, Models.md 76).
local function weldTo(root: BasePart, part: BasePart)
	local weld = Instance.new("Weld")
	weld.Part0, weld.Part1 = root, part
	weld.C0 = root.CFrame:ToObjectSpace(part.CFrame)
	weld.Parent = part
end

-- `part` on a Motor6D to `parent` about its Attachment `Joint` (its bone's pivot), turned through its Transform.
local function jointTo(parent: BasePart, part: BasePart): Motor6D?
	local joint = part:FindFirstChild("Joint")
	if not joint or not joint:IsA("Attachment") then
		weldTo(parent, part)
		return nil
	end
	local motor = Instance.new("Motor6D")
	motor.Part0, motor.Part1 = parent, part
	motor.C0 = parent.CFrame:ToObjectSpace(joint.WorldCFrame)
	motor.C1 = joint.CFrame
	motor.Parent = part
	return motor
end

-- A chest's model: every piece on its root (only the root is placed), its bones on Motor6Ds turned by Transform, a
-- light at its lid.
local function buildChest(modelName: string): TChestModel
	local model = template(modelName)
	local shape = chestShapes(modelName)
	-- Its foot from its bounds, not its pivot: a model put in through an upload comes in pivoted at its middle.
	local center, bounds = model:GetBoundingBox()
	local pivot = center * CFrame.new(0, -bounds.Y / 2, -shape.CenterZ)
	local root = Instance.new("Part")
	root.Name = "Root"
	root.Size = Vector3.one
	root.Transparency = 1
	root.Anchored = true
	root.CanCollide = false
	root.CanQuery = false
	root.CanTouch = false
	root.CFrame = pivot
	root.Parent = model

	local parts: { [string]: BasePart } = {}
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") or part == root then continue end
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.Anchored = false
		parts[part.Name] = part
	end
	-- Its light at its lid: buried a step, that is inside the mound, and it lights the floor round it gold.
	local lightAt = Instance.new("Attachment")
	lightAt.Name = "Light"
	lightAt.Position = Vector3.new(0, shape.Mouth * Tune.LIGHT_OVER_MOUTH, 0)
	lightAt.Parent = root
	local made: TChestModel = {
		Model = model,
		Root = root,
		Height = bounds.Y,
		Shape = shape,
		Lid = nil,
		Lock = nil,
		HandleL = nil,
		HandleR = nil,
		Loot = nil,
		Light = huntFx.NewLight(lightAt),
	}
	local lid = parts.Lid
	for name, part in parts do
		if name == "Lid" then
			made.Lid = jointTo(root, part)
		elseif name == "Lock" and lid then
			made.Lock = jointTo(lid, part)
		elseif name == "HandleL" then
			made.HandleL = jointTo(root, part)
		elseif name == "HandleR" then
			made.HandleR = jointTo(root, part)
		elseif name == "Loot" then
			made.Loot = jointTo(root, part)
		else
			weldTo(root, part)
		end
	end
	model.PrimaryPart = root
	return made
end

-- A chest buried under mound `instanceId` at `feet`, its front (-Z) turned `turn`, parented to `parent`, its light on:
-- the Wooden Chest, or the chest `name` of ReplicatedStorage.Models.Events (they share its bones and poses; the
-- Crystal Siege's prizes).
function huntPieces.NewChest(instanceId: number, feet: Vector3, turn: CFrame, parent: Instance, name: string?): TChest
	local modelName = name or "WoodenChest"
	local drawn = buildChest(modelName)
	drawn.Root.CFrame = CFrame.new(feet - UP * drawn.Height) * turn
	local fx = chestFx.New(modelName, drawn.Root, drawn.Shape.Mouth, feet)
	drawn.Light.Color = fx.Grade.Light
	drawn.Light.Range = fx.Grade.Range
	drawn.Light.Enabled = true
	drawn.Model.Parent = parent
	return {
		InstanceId = instanceId,
		Feet = feet,
		Turn = turn,
		Drawn = drawn,
		Fx = fx,
		Rise = { Value = 0, Speed = 0 },
		RiseTo = 0,
		ShakeFrom = nil,
		OpensAt = math.huge,
		PopFrom = nil,
		SinkFrom = nil,
		IsSinking = false,
		IsTeased = false,
		Light = Tune.LIGHT_BURIED,
		NudgeFrom = nil,
		NudgeSide = 1,
	}
end

-- Up to where it stands at its mound's `stage` (1 to 3), on its spring; `isAtOnce` puts it there (a player who came in).
function huntPieces.RiseTo(chest: TChest, stage: number, isAtOnce: boolean)
	chest.RiseTo = Tune.CHEST_RISE[math.clamp(stage, 1, #Tune.CHEST_RISE)]
	if isAtOnce then chest.Rise.Value = chest.RiseTo end
end

-- All the way up out of the floor on its spring, shut (a chest set down to be opened); `isAtOnce` puts it there.
function huntPieces.Raise(chest: TChest, isAtOnce: boolean)
	chest.RiseTo = 1
	if isAtOnce then chest.Rise.Value = 1 end
end

-- A nudge at `clock` while it stands shut: two knocks of its lid and a hop, calling to be opened.
function huntPieces.Nudge(chest: TChest, clock: number)
	chest.NudgeFrom = clock
	chest.NudgeSide = if random:NextNumber() < 0.5 then -1 else 1
end

-- It sinks away shut from `clock` (its time up), the way an opened one does.
function huntPieces.SinkAway(chest: TChest, clock: number)
	if chest.SinkFrom and chest.SinkFrom <= clock then return end
	chest.SinkFrom = clock
end

-- Its mound dug out at `clock`: all the way up, rattling to open in `opensIn` seconds (its grade's build, or all of
-- `opensIn` when that is shorter).
function huntPieces.Dig(chest: TChest, clock: number, opensIn: number)
	chest.RiseTo = 1
	chest.ShakeFrom = clock + math.max(opensIn - chest.Fx.Grade.Build, 0)
	chest.OpensAt = clock + opensIn
	chest.Light = Tune.LIGHT_RISEN
end

-- It pops open at `clock` in its rarity's burst, flares its light, stands a while and sinks. Its grade's Shake and
-- Punch are the caller's to spend on the camera.
function huntPieces.Open(chest: TChest, clock: number)
	chest.PopFrom = clock
	chest.RiseTo = 1
	chest.Light = Tune.LIGHT_OPEN
	chest.SinkFrom = clock + chest.Fx.Grade.Hold
	chestFx.Pop(chest.Fx, clock)
end

-- Its grade: how hard its opening shakes the camera, and the rest of its numbers.
function huntPieces.GradeOf(chest: TChest): chestFx.TGrade
	return chest.Fx.Grade
end

-- A knock's lid at `v` knocks after it struck: knocked up and dropped on a rounded arc over its first KICK_UP knock,
-- then a smaller second clack. 0 before and after.
local function kick(v: number): number
	if v <= 0 then return 0 end
	if v < Tune.KICK_UP then return math.sin(math.pi * v / Tune.KICK_UP) end
	local after = v - Tune.KICK_UP
	if after < Tune.CLACK then return 0.28 * math.sin(math.pi * after / Tune.CLACK) end
	return 0
end

-- A knock's push on the whole body at `v` knocks after it: a damped swing that eases in from rest, so the knocks
-- still settling add up into one continuous rock, never a fresh start each knock.
local function push(v: number): number
	if v <= 0 then return 0 end
	return math.exp(-v * Tune.PUSH_DAMP) * math.sin(math.pi * v * Tune.PUSH_SWING)
end

-- A number 0 to 1 for knock `k` of a chest seeded `seed`: the same every frame of that knock.
local function knockRandom(k: number, seed: number): number
	local x = math.sin(k * 12.9898 + seed * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- A smooth wander about 0 (within about -1 to 1) at `t`: three waves no two of which ever line up again.
local function wander(t: number, seed: number): number
	return (math.sin(t * 1.7 + seed) + 0.6 * math.sin(t * 2.93 + seed * 1.3) + 0.3 * math.sin(t * 4.37 + seed * 2.1))
		/ 1.9
end

-- A chest's rattle as posed (rattlePose), one table filled again each call: read at once, never kept.
type TRattlePose = {
	Lid: number,
	Lock: number,
	HandleL: number,
	HandleR: number,
	Hop: number,
	Roll: number,
	Twist: number,
	Float: number,
	Knock: number,
	Glow: number,
}
local pose: TRattlePose =
	{ Lid = 0, Lock = 0, HandleL = 0, HandleR = 0, Hop = 0, Roll = 0, Twist = 0, Float = 0, Knock = 0, Glow = 0 }

-- Its rattle `t` seconds in, over a build of `span`: each knock a kick of its own strength and side, the knocks
-- speeding up from its grade's Hz to HzEnd and drifting off an even beat, the lock and handles a beat behind the lid,
-- a slow sway and a float that bobs under them. Never one wave repeated: that read as robotic (the user).
local function rattlePose(chest: TChest, t: number, span: number): TRattlePose
	local grade, vary = chest.Fx.Grade, chest.Fx.Vary
	local seed = vary.Seed
	local tt = math.min(t, span)
	local build = math.min(t / span, 1)
	local a = build ^ 1.6
	-- Its beat speeds up as it builds (the phase is the speed's integral) and holds HzEnd past it (a pop late over the
	-- network), drifting off even by a slow wander.
	local cycles = vary.Hz * (grade.Hz * tt + (grade.HzEnd - grade.Hz) * tt * tt / (2 * span) + grade.HzEnd * (t - tt))
		+ vary.Phase
		+ Tune.KNOCK_DRIFT * wander(t * 1.3, seed)
	local k = math.floor(cycles)
	local u = cycles - k
	-- The body rocks and hops on the last KNOCKS_HELD knocks added up, each of its own strength and side; the lid, lock
	-- and handles feel only this one (`back` 0).
	local strength, rock, bounce = 0, 0, 0
	for back = 0, Tune.KNOCKS_HELD - 1 do
		local knockOf = k - back
		local v = u + back
		local was = a * (0.5 + 0.65 * knockRandom(knockOf, seed))
		local side = if knockRandom(knockOf + 0.5, seed) < 0.5 then -1 else 1
		if back == 0 then strength = was end
		rock += was * side * push(v)
		bounce += was * (if v < Tune.HOP_SPAN then math.sin(math.pi * v / Tune.HOP_SPAN) else 0)
	end
	local lidKick = kick(u)
	local handleKick = strength * kick(u - Tune.LOCK_LAG * 0.5)
	local build3 = build * build * (3 - 2 * build)
	pose.Lid = grade.Lid * strength * lidKick
	pose.Lock = grade.Lock * strength * kick(u - Tune.LOCK_LAG)
	pose.HandleL = grade.Handle * handleKick * (0.6 + 0.4 * knockRandom(k + 0.25, seed))
	pose.HandleR = grade.Handle * handleKick * (0.6 + 0.4 * knockRandom(k + 0.75, seed))
	pose.Hop = grade.Hop * bounce
	pose.Roll = grade.Roll * (rock + 0.35 * vary.Side * a * wander(t * 2.1, seed + 3))
	pose.Twist = grade.Roll * 0.45 * (a * wander(t * 1.7, seed + 7) + 0.4 * rock)
	pose.Float = grade.Float * build3 * (1 + 0.05 * wander(t * 1.1, seed + 11))
	pose.Knock = k
	pose.Glow = strength * lidKick
	return pose
end

-- Its bones and its whole hop, roll, twist (degrees about its up) and float at `clock`, by its grade: the rattle
-- building and speeding up (a tease of its lid on the way), the hush before it opens (shut, shivering, dropped out of
-- its float), then the pop on springs let go (the chest's film, Models.md 77: the lid thrown past its rest, the lock
-- left behind and falling across the lid's mouth, the handles swinging, the loot jumping), each turned in the game's
-- frame (the export's half turn: a turn about x or z changes sign). Also the rattle's build (0 to 1), its knocks (-1
-- hushed or not rattling) and how far up its lid is on this knock (0 to 1, for its light).
local function poseChest(chest: TChest, clock: number): (number, number, number, number, number, number, number)
	local drawn = chest.Drawn
	local grade, vary = chest.Fx.Grade, chest.Fx.Vary
	local lid, lock, handleL, handleR, loot, hop, roll, twist, float = 0, 0, 0, 0, 0, 0, 0, 0, 0
	local build, knock, glow = 0, -1, 0
	local popFrom = chest.PopFrom
	local shakeFrom = chest.ShakeFrom
	if popFrom then
		local s = clock - popFrom
		lid = 106 * letGo(s, grade.PopHz * vary.Hz, 0.42)
		local hang = -math.min(lid, 88)
		lock = hang + 44 * math.exp(-4 * s) * math.cos(2 * math.pi * 2.3 * s)
		if lock < -88 then lock = -88 + (-88 - lock) * 0.45 end
		local swing = grade.Swing * math.exp(-2.6 * s) * math.abs(math.cos(2 * math.pi * 1.9 * s))
		handleL, handleR = swing, swing * 0.8
		loot = 0.12 * letGo(s, 3, 0.6)
			+ 0.42 * grade.Size * math.exp(-7 * s) * math.sin(math.pi * math.min(s / 0.22, 1))
		hop = if s < 0.3 then grade.PopHop * vary.Hop * math.sin(math.pi * s / 0.3) else 0
		roll = -grade.PopRoll * vary.Side * math.exp(-9 * s) * math.sin(2 * math.pi * 5 * s)
		twist = grade.Twist * vary.Twist * math.exp(-5 * s) * math.sin(2 * math.pi * 2.6 * s)
	elseif shakeFrom and clock >= shakeFrom then
		local t = clock - shakeFrom
		local hushFrom = chest.OpensAt - grade.Breath
		local span = math.max(hushFrom - shakeFrom, 0.05)
		if grade.Breath > 0 and clock >= hushFrom then
			-- The hush: slammed shut and still but for a fine shiver, dropping out of its float onto the floor as it
			-- opens. It slams out of the knock it was on (a fast ease, never one frame).
			local since = clock - hushFrom
			local u = math.clamp(since / grade.Breath, 0, 1)
			local held = math.exp(-since / Tune.HUSH_SLAM)
			local settled = math.exp(-since / Tune.HUSH_SETTLE)
			local shiver = Tune.HUSH_TREMBLE * (1 - settled)
			local p = rattlePose(chest, span, span)
			local seed = vary.Seed
			lid, lock, handleL, handleR = p.Lid * held, p.Lock * held, p.HandleL * held, p.HandleR * held
			hop = p.Hop * settled
			roll = p.Roll * settled + shiver * wander(t * Tune.HUSH_HZ, seed)
			twist = p.Twist * settled + shiver * 0.6 * wander(t * Tune.HUSH_HZ * 0.8, seed + 5)
			float = grade.Float * (1 - u * u)
			build = 1
		else
			build = math.min(t / span, 1)
			local p = rattlePose(chest, t, span)
			lid, lock, handleL, handleR = p.Lid, p.Lock, p.HandleL, p.HandleR
			hop, roll, twist, float = p.Hop, p.Roll, p.Twist, p.Float
			knock, glow = p.Knock, p.Glow
			local teaseAt = vary.TeaseAt
			if teaseAt then
				local d = t - teaseAt * span
				if d >= 0 and d < Tune.TEASE_SECONDS then
					lid = math.max(lid, Tune.TEASE_LID * math.sin(math.pi * d / Tune.TEASE_SECONDS))
					lock = math.max(lock, Tune.TEASE_LOCK * math.sin(math.pi * d / Tune.TEASE_SECONDS))
					if not chest.IsTeased then
						chest.IsTeased = true
						chestFx.Tease(chest.Fx)
					end
				end
			end
		end
	elseif chest.NudgeFrom and clock - chest.NudgeFrom < Tune.NUDGE_KNOCK * 3 then
		-- Two knocks, the second smaller: the lid kicked and clacked, the lock a beat behind, a hop and a rock.
		local u = (clock - chest.NudgeFrom) / Tune.NUDGE_KNOCK
		local second = Tune.NUDGE_SECOND
		local lidKick = kick(u) + second * kick(u - 1)
		lid = Tune.NUDGE_LID * lidKick
		lock = Tune.NUDGE_LID * 1.6 * (kick(u - Tune.LOCK_LAG) + second * kick(u - 1 - Tune.LOCK_LAG))
		handleL = grade.Handle * 0.6 * kick(u - Tune.LOCK_LAG * 0.5)
		handleR = handleL * 0.8
		local function hopOf(v: number): number
			return if v > 0 and v < Tune.HOP_SPAN then math.sin(math.pi * v / Tune.HOP_SPAN) else 0
		end
		hop = Tune.NUDGE_HOP * (hopOf(u) + second * hopOf(u - 1))
		roll = Tune.NUDGE_ROLL * chest.NudgeSide * (push(u) - second * push(u - 1))
		glow = math.min(lidKick, 1)
	end

	if drawn.Lid then drawn.Lid.Transform = CFrame.Angles(math.rad(lid), 0, 0) end
	if drawn.Lock then drawn.Lock.Transform = CFrame.Angles(math.rad(lock), 0, 0) end
	if drawn.HandleL then drawn.HandleL.Transform = CFrame.Angles(0, 0, -math.rad(handleL)) end
	if drawn.HandleR then drawn.HandleR.Transform = CFrame.Angles(0, 0, math.rad(handleR)) end
	-- The loot's lift is in the chest's own units, grown with it (its generator's SIZE).
	if drawn.Loot then drawn.Loot.Transform = CFrame.new(0, loot * drawn.Shape.Size, 0) end
	return hop, roll, twist, float, build, knock, glow
end

-- One frame of it at `clock`. Returns false once it has sunk out of sight (its owner destroys it), and true second on
-- the frame its sink starts.
function huntPieces.StepChest(chest: TChest, clock: number, dt: number): (boolean, boolean)
	local drawn = chest.Drawn
	local fx = chest.Fx
	stepSpring(chest.Rise, chest.RiseTo, Tune.RISE_STIFFNESS, Tune.RISE_DAMPING, dt)
	local hop, roll, twist, float, build, knock, glow = poseChest(chest, clock)
	chestFx.Step(fx, clock, dt)
	local sink = 0
	local aside, wobble = Vector3.zero, CFrame.identity
	local sinkFrom = chest.SinkFrom
	local isSinkStart = false
	if sinkFrom and clock >= sinkFrom then
		local t = clock - sinkFrom
		if t >= Tune.CHEST_SINK_SECONDS then return false, false end
		isSinkStart = not chest.IsSinking
		if isSinkStart then chestFx.Sink(fx) end
		chest.IsSinking = true
		local u = math.clamp((t - Tune.CHEST_TREMBLE) / (Tune.CHEST_SINK_SECONDS - Tune.CHEST_TREMBLE), 0, 1)
		sink = Tune.CHEST_SINK_DEPTH * drawn.Shape.Size / chestShapes("WoodenChest").Size * u ^ Tune.CHEST_SINK_EASE
		-- Half a row off its mound's (the same id): the two never shake as one.
		aside, wobble = sinkShake(t, u, chest.InstanceId * 1.37 + 0.5)
		chest.Light = Tune.LIGHT_RISEN * (1 - t / Tune.CHEST_SINK_SECONDS)
	elseif chest.PopFrom then
		chest.Light = Tune.LIGHT_RISEN + (chest.Light - Tune.LIGHT_RISEN) * math.exp(-Tune.LIGHT_OPEN_DECAY * dt)
	elseif not chest.ShakeFrom then
		chest.Light = (Tune.LIGHT_BURIED + (Tune.LIGHT_RISEN - Tune.LIGHT_BURIED) * math.clamp(chest.Rise.Value, 0, 1))
			* (1 + Tune.KNOCK_LIGHT * glow)
	elseif build > 0 then
		-- Rattling: light leaks out on each knock and pulses with it; hushed, it dims before the pop.
		chestFx.Rattle(fx, build, knock, chest.OpensAt - clock, dt)
		chest.Light = if knock < 0
			then Tune.LIGHT_RISEN * Tune.HUSH_LIGHT
			else Tune.LIGHT_RISEN * (1 + Tune.KNOCK_LIGHT * glow)
	end
	local up = drawn.Height * (chest.Rise.Value - 1) + hop + float - sink
	drawn.Root.CFrame = CFrame.new(chest.Feet + UP * up + aside)
		* wobble
		* chest.Turn
		* CFrame.Angles(0, math.rad(twist), math.rad(roll))
	local light = math.round(chest.Light * 80) / 80
	if drawn.Light.Brightness ~= light then drawn.Light.Brightness = light end
	return true, isSinkStart
end

-- Where its mouth is: the Gold and Gems fly out of it, its pop bursts there.
function huntPieces.MouthOf(chest: TChest): Vector3
	return chest.Feet + UP * chest.Drawn.Shape.Mouth
end

return huntPieces
