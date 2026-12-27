-- The Frog Launcher's shot as it is seen (VFX.md 83 has every layer and why, Animations.md 51 the toad's motion), drawn
-- on FrogCore's beats: the toadstool's punch and the dish's water at the muzzle, a copy of the launcher's own toad
-- leaving exactly where that one is drawn and growing to its flying size as it goes; each flight an arc it is seen to
-- travel, legs kicked out behind as it leaves and tucked under it as it comes down, its nose on the arc, bog water
-- dripping off it and its arc drawn in the air behind it; each landing on a body's head a squash (the toad flattened,
-- the body's head knocked, a squish of rust) and a splash of bog water round it in beats (flat bars, a crown that falls
-- back, globs, the splash's square ring at its reach, bubbles, a stain that stays), what it kills slammed
-- flat; then a kick off the head into the next hop, and the last hop nose first into the floor with a plop. The
-- bullfrog (purple) is twice as big, slower and heavier: its landings slams that break the floor, throw bricks, light
-- the bog, toss the survivors out (Bodies.Drive) and throw what they kill high.
-- Every side draws the hops the server planned (Weapons.Frogged), following each body as the place draws it, so a
-- landing is drawn on the beat it is dealt. The shooter's own toad leaves as they fire and takes the plan when it
-- arrives (Plan). The look is on templates at ReplicatedStorage.Effects.FrogFx, a place instance, not Rojo, made by
-- Assets/effects/frog (its README.md); a template the place lacks is skipped, so this ships before they are pasted.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local fxLater = require(script.Parent.fxLater)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local TData = require(ReplicatedStorage.Types.TData)

local frogFx = {}

type TLayers = kitLayers.TLayers

-- The bodies it lands on and tosses, as the place draws them (AbilityController's Bodies leaf, which the match's
-- EnemiesController and the range's RangeController fill), and the ones near a point (FrogController's).
export type TBodies = {
	GetCFrame: (id: number) -> CFrame?,
	Shape: (id: number) -> (vector?, boolean),
	Drive: (id: number, driver: (() -> CFrame?)?) -> (),
	Near: (at: Vector3, radius: number, into: { number }) -> number,
}
frogFx.Bodies = nil :: TBodies?

local emit = burstLayers.Emit
local rollCount = burstLayers.Roll

local KIT = "FrogFx"
local FrogTune = FrogCore.Tune
local UP = Vector3.yAxis
local FLAT_XZ = Vector3.new(1, 0, 1)
local LIGHT_COLOR = Color3.fromRGB(196, 255, 120)
local BULL_LIGHT_COLOR = Color3.fromRGB(226, 150, 255)
-- The launched toad's model (Assets/models/GunSources/FrogLauncher, `leap_build`) and the bullfrog's purple one: each
-- at the launcher's own toad's size on a launcher of the data's 4.4 studs.
local LEAP_MODEL = "LeapFrog"
local BULL_MODEL = "LeapFrogBull"
local FALLBACK_LAUNCHER = 4.4
-- The splash reach every burst is drawn for (make_frog_effects_rbxmx.py's SPLAT_DRAWN).
local DRAWN_REACH = 5
-- A toad of plain blocks for a place without the model.
local SKIN = Color3.fromRGB(132, 176, 66)
local BELLY = Color3.fromRGB(243, 232, 191)
local BULL_SKIN = Color3.fromRGB(116, 62, 140)

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer.
	LAUNCH = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		Spray = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
		Leaves = NumberRange.new(3, 5),
		Mist = NumberRange.new(2, 3),
	},
	LAUNCH_CLOSE = {
		Spray = NumberRange.new(6, 8),
		Shade = NumberRange.new(2, 3),
		Leaves = NumberRange.new(2, 3),
	},
	RISE = {
		Spray = NumberRange.new(5, 7),
		Shade = NumberRange.new(2, 3),
		Bubbles = NumberRange.new(2, 3),
	},
	-- The kick off a head into the next hop: the Rise's spray thrown back down off its feet.
	KICK = {
		Spray = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
	},
	SQUISH = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		DarkBars = NumberRange.new(2, 3),
		Chips = NumberRange.new(6, 9),
	},
	-- A landing in beats: its first frame's picture, then the crown and the globs, then what hangs and what stays.
	SPLAT_STAGES = {
		{
			At = 0,
			Layers = { Core = NumberRange.new(1, 1), Slit = NumberRange.new(5, 6), DarkSlit = NumberRange.new(2, 3) },
		},
		{
			At = 0.03,
			Layers = {
				Crown = NumberRange.new(12, 16),
				CrownShade = NumberRange.new(5, 7),
				Globs = NumberRange.new(3, 5),
				Shell = NumberRange.new(8, 11),
			},
		},
		{
			At = 0.08,
			Layers = {
				Leaves = NumberRange.new(2, 4),
				Mist = NumberRange.new(2, 3),
				Bubbles = NumberRange.new(3, 5),
				Stain = NumberRange.new(1, 1),
			},
		},
	},
	-- The bullfrog's landing in beats.
	SLAM_STAGES = {
		{
			At = 0,
			Layers = { Core = NumberRange.new(1, 1), Slit = NumberRange.new(6, 8), DarkSlit = NumberRange.new(3, 4) },
		},
		{
			At = 0.03,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Rays = NumberRange.new(10, 13),
				Streaks = NumberRange.new(10, 14),
				Geyser = NumberRange.new(8, 11),
				Splash = NumberRange.new(14, 18),
				SplashShade = NumberRange.new(6, 8),
				Globs = NumberRange.new(5, 7),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(10, 13),
				ShellShade = NumberRange.new(4, 6),
				Plum = NumberRange.new(6, 9),
				Chips = NumberRange.new(10, 14),
				Pops = NumberRange.new(3, 5),
			},
		},
		{
			At = 0.12,
			Layers = {
				Puffs = NumberRange.new(6, 8),
				Mist = NumberRange.new(3, 4),
				Bubbles = NumberRange.new(4, 6),
				Stain = NumberRange.new(1, 1),
			},
		},
	},
	-- What a landing lays on the floor besides its stain: one bright ring at the splash's reach, the bullfrog's with
	-- its dark under-ring and its echo (the user, 2026-12-09: a toad's every landing had "too much effects echoes in the
	-- floor": the under-ring, the wash, the ring, its echo and two ripples after it, six things on the floor four times
	-- a shot).
	RING = { Shock = NumberRange.new(1, 1) },
	BULL_RING = { Under = NumberRange.new(1, 1), Shock = NumberRange.new(1, 1), Echo = NumberRange.new(1, 1) },
	PLOP = {
		Core = NumberRange.new(1, 1),
		Column = NumberRange.new(5, 7),
		Ring = NumberRange.new(8, 11),
		RingShade = NumberRange.new(3, 5),
		Bubbles = NumberRange.new(3, 5),
		Stain = NumberRange.new(1, 1),
	},
	CROAK = { Rings = NumberRange.new(2, 2) },
	DUST_FLAT = { Dust = NumberRange.new(3, 4) },
	-- Bursts within CLOSE_STUDS of the camera (first person) are drawn this much smaller; nothing drips off a toad
	-- within CAMERA_CLEAR (and half its height) of it.
	CLOSE_SCALE = 0.35,
	CLOSE_STUDS = 7,
	CAMERA_CLEAR = 6,
	-- A size worked out from a passive is kept to a few copies (kitLayers.PlaceSized): rounded to SIZE_STEP.
	SIZE_STEP = 0.1,
	-- The drawn toad's own Size is written only when it passes another PIECE_SIZE_STEP (squash and stretch in steps).
	PIECE_SIZE_STEP = 0.04,
	-- It leaves at the launcher's own toad's size and grows to its flying size over GROW_SECONDS of its leap.
	GROW_SECONDS = 0.16,
	-- Its nose follows the arc, never more than PITCH_MAX off level, and turns at most TURN_RATE radians a second.
	PITCH_MAX = math.rad(45),
	TURN_RATE = math.rad(900),
	-- Squash and stretch (its height's share; its length and width take the inverse square root, so it keeps its bulk):
	-- KICK_STRETCH as it leaves a head, easing out over KICK_SHARE of the flight; FALL_STRETCH as it comes down over
	-- the last FALL_SHARE; LAND_SQUASH flat on the landing, springing back through SPRING_OVER over SQUASH_SECONDS
	-- (the bullfrog BULL_SQUASH and BULL_SQUASH_SECONDS).
	KICK_STRETCH = 1.35,
	KICK_SHARE = 0.3,
	FALL_STRETCH = 1.15,
	FALL_SHARE = 0.25,
	LAND_SQUASH = 0.55,
	BULL_SQUASH = 0.45,
	SPRING_OVER = 0.12,
	SQUASH_SECONDS = 0.16,
	BULL_SQUASH_SECONDS = 0.24,
	-- Its legs (their Peak tucked): kicked straight out behind over KICK_SHARE_LEGS of the flight as it leaves, tucked
	-- under from TUCK_FROM of the flight to TUCK_TO, folded while it sits.
	KICK_SHARE_LEGS = 0.16,
	-- Tucked TUCK_SHARE of the model's Peak (70 degrees): all of it hung its straight legs down like stilts, the
	-- bullfrog's worst; half angles them down and back under it.
	TUCK_SHARE = 0.5,
	TUCK_FROM = 0.5,
	TUCK_TO = 0.85,
	-- Its jaw (its Peak gaping): thrown open as it leaves, shut by JAW_SHUT of the flight, open JAW_LAND before a landing
	-- from JAW_LAND_FROM.
	JAW_SHUT = 0.35,
	JAW_LAND = 0.35,
	JAW_LAND_FROM = 0.75,
	-- A wobble of WOBBLE radians about its nose in flight, the bullfrog none.
	WOBBLE = math.rad(10),
	-- The plop: nose down from PLOP_DIVE of its flight, then under the floor SINK_SECONDS after it lands (its own height
	-- down).
	PLOP_DIVE = 0.55,
	PLOP_PITCH = math.rad(70),
	SINK_SECONDS = 0.14,
	-- Its drip while it flies (a second) and its arc drawn as a ribbon off its middle, HALF_RIBBON of its height either
	-- side.
	DRIP_RATE = 26,
	BULL_DRIP_RATE = 44,
	HALF_RIBBON = 0.3,
	-- What a landing kills: the body under the toad slammed flat (a blast round its head of SQUASH_BLAST studs with
	-- SQUASH_LIFT times a blast's up: under 0, down), the rest of the splash thrown out of it (SPLASH_LIFT); the
	-- bullfrog's all thrown high (BULL_LIFT).
	SQUASH_BLAST = 1.6,
	SQUASH_LIFT = -1.2,
	SPLASH_LIFT = 0.55,
	BULL_LIFT = 2.3,
	-- The bullfrog's slam: a crater CRATER of its reach standing CRATER_HOLD, bricks thrown, its survivors tossed
	-- TOSS_HEIGHT up over TOSS_SECONDS, tipped TOSS_TILT; and every landing's light, the bullfrog's BULL_LIGHT times.
	CRATER = 0.45,
	CRATER_HOLD = 0.8,
	SLAB_RANGE = 160,
	SLABS = 90,
	BRICKS = 40,
	BRICKS_THROWN = NumberRange.new(7, 10),
	BRICK_OUT = NumberRange.new(10, 22),
	BRICK_LIFT = NumberRange.new(28, 48),
	TOSS_HEIGHT = 4,
	TOSS_SECONDS = 0.5,
	TOSS_TILT = math.rad(40),
	TOSS_PAD = 2,
	LIGHT_BRIGHTNESS = 0.35,
	LIGHT_RANGE = 24,
	LIGHT_SECONDS = 0.3,
	LIGHT_UP = 2.5,
	LIGHT_REACH = 120,
	BULL_LIGHT = 2,
	FLOOR_COLOR = Color3.fromRGB(150, 150, 150),
	-- The floor under a head is looked for this far down (a boss's head is high).
	HEAD_SEARCH = 60,
	-- A toad whose body went missing is let go of after it has plopped; one never told its plan is given up after
	-- GIVE_UP seconds.
	GIVE_UP = 3,
})
frogFx.Tune = Tune

-- What a shot is drawn from: whose and with what, where its toad leaves (the muzzle the shooter sees, read each frame
-- until it is out), the launcher's own toad as drawn (the copy starts on it), how big first person's copy is against
-- the held tool, the head it was fired from, where it was aimed and its count.
export type TShot = {
	Holder: Model,
	Tool: Tool?,
	Gun: TData.TGun,
	IsOwn: boolean,
	Muzzle: () -> Attachment?,
	NearScale: number,
	Lying: () -> BasePart?,
	Origin: Vector3,
	Aim: Vector3,
	Count: number,
}

-- One drawn piece of the copy: its part, its place in the toad's frame at size 1, its size, and which it is (0 the body,
-- 1 the jaw, 2 the legs).
type TPiece = { Part: BasePart, Offset: CFrame, Size: Vector3, Kind: number }

type TCopy = {
	Pieces: { TPiece },
	Hinge: Vector3,
	Hip: Vector3,
	JawTurn: number,
	LegsTurn: number,
	-- Its height and its lowest point under its middle, at size 1.
	Height: number,
	Bottom: number,
	-- The squash and size its parts were last written at.
	Drawn: Vector3,
	Source: Instance,
	Parts: { BasePart },
	Frames: { CFrame },
	TrailTop: Attachment?,
	TrailBottom: Attachment?,
	Trail: Trail?,
}

-- A landing as this client follows it: the body's id (0: the floor), where it was planned, its beat, and where the
-- body was last seen (its head).
type TLanding = { Id: number, At: Vector3, Beat: number, Seen: Vector3, HasLanded: boolean }

-- A body tossed by the bullfrog: its id, where it stood, where it lands, and when.
type TToss = { Id: number, From: CFrame, To: Vector3, At: number, Away: Vector3 }

export type TFrog = {
	Holder: Model,
	Gun: TData.TGun,
	IsOwn: boolean,
	IsBull: boolean,
	Count: number,
	Muzzle: () -> Attachment?,
	Lying: () -> BasePart?,
	StartSize: number,
	-- Its clock's zero (the press), its plan (provisional until the server's comes: HasPlan), the flight it is on and
	-- where that flight took off.
	BornAt: number,
	Plan: FrogCore.TPlan,
	Landings: { TLanding },
	HasPlan: boolean,
	Flight: number,
	TakeOff: Vector3,
	ArcHeight: number,
	HasLaunched: boolean,
	HasPlopped: boolean,
	PloppedAt: number,
	-- Where it is drawn and which way it faces (flat), its pitch, the size it is drawn at.
	Middle: Vector3,
	Facing: Vector3,
	Pitch: number,
	SteppedAt: number,
	Grown: number,
	-- When it last landed (its squash runs off it).
	LandedAt: number,
	Seed: number,
	Copy: TCopy?,
	Drip: TLayers?,
	IsDripping: boolean,
	Tossed: { TToss },
	Gone: boolean,
}

-- A frog's beats, for the view's answer and its sounds (FrogController, Client/Utils/frogSounds): this module plays none,
-- so its previews run with no bank. Out of the launcher (with where it is each frame until it plops: nil after); each
-- hop off a head; each landing (on a body or the floor, its splash's reach); the plop into the floor; gone.
frogFx.OnLaunch = nil :: ((frog: TFrog, at: Vector3, getAt: () -> Vector3?) -> ())?
frogFx.OnHop = nil :: ((frog: TFrog, at: Vector3) -> ())?
frogFx.OnLand = nil :: ((frog: TFrog, at: Vector3, radius: number, isOnBody: boolean) -> ())?
frogFx.OnPlop = nil :: ((frog: TFrog, at: Vector3) -> ())?
frogFx.OnFinish = nil :: ((frog: TFrog) -> ())?

local kit = heldFx.Kit(kitLayers.New({ Stain = true, Under = true, Shock = true, Echo = true }))
local slabs = brokenFloor.NewPool("FrogSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("FrogBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local frogs: { TFrog } = {}
local spareDrips: { TLayers } = {}
local spareCopies: { [Instance]: { TCopy } } = {}
local laters: fxLater.TCalls = {}
local near: { number } = {}
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local lightFrom, lightPeak = 0, 0
local random = Random.new()
local folder: Folder? = nil
local fallbacks: { [boolean]: Model } = {}
-- The module's clock: real seconds run at the scale each Step is given (the match's slows and stops with it).
local clock = 0
local lastReal = os.clock()
local cameraAt = Vector3.zero
local isCastKnown = false
local castParams: RaycastParams? = nil
-- Where it draws: the world its parts are in, the camera its distances are measured from, and a flat floor at a height
-- in its colour instead of the place's (nil: the Workspace's own).
local drawnIn = {
	Root = Workspace :: WorldRoot,
	Camera = nil :: Camera?,
	Floor = nil :: number?,
	FloorColor = Tune.FLOOR_COLOR,
}

local function later(delay: number, run: () -> ())
	fxLater.Add(laters, clock + delay, run)
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kitFolder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = kitFolder
	return kitFolder
end

local function template(name: string): Instance?
	local found = templates()
	return if found then found:FindFirstChild(name) else nil
end

local function stepped(size: number): number
	return math.max(math.round(size / Tune.SIZE_STEP) * Tune.SIZE_STEP, Tune.SIZE_STEP)
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	if not template(name) then return nil end
	return kitLayers.PlaceSized(kit, name, stepped(size or 1), at, up)
end

-- Template `name` thrown at `at` (+Y along `up`), grown `size`, each layer's count `more` times its roll.
local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3?,
	size: number?,
	more: number?
)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, math.round(rollCount(range) * (more or 1)))
	end
end

-- Template `name`'s stages thrown one after another from now.
local function staged(
	name: string,
	stages: { { At: number, Layers: { [string]: NumberRange } } },
	at: Vector3,
	size: number
)
	for _, stage in stages do
		if stage.At <= 0 then
			burst(name, stage.Layers, at, UP, size)
			continue
		end
		later(stage.At, function()
			burst(name, stage.Layers, at, UP, size)
		end)
	end
end

local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

local function getCastParams(): RaycastParams?
	if isCastKnown then return castParams end
	if Workspace:FindFirstChild("Arena") then
		isCastKnown = true
		return nil
	end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	isCastKnown, castParams = true, params
	return params
end

-- The floor under `at` (looked for from a little over it) and its colour, or `at` itself and a grey.
-- The floor under `at`, looked for from `over` studs over it down `depth` past it, and its colour; or `at` and a grey.
local function floorUnder(at: Vector3, over: number, depth: number): (Vector3, Color3)
	local flat = drawnIn.Floor
	if flat then return Vector3.new(at.X, flat, at.Z), drawnIn.FloorColor end
	local hit = sightCast(at + UP * over, -UP * (over + depth), getCastParams())
	if not hit then return at, Tune.FLOOR_COLOR end
	local part = hit.Instance
	return hit.Position, if part:IsA("BasePart") and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

local function ease(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function easeOut(t: number): number
	t = math.clamp(t, 0, 1)
	return 1 - (1 - t) * (1 - t)
end

local function cameraDistance(at: Vector3): number
	return (at - cameraAt).Magnitude
end

local function takeDrip(rate: number): TLayers?
	local layers = table.remove(spareDrips)
	if not layers then
		local found = template("Drip")
		if not found then return nil end
		layers = kitLayers.CopyOf(kit, found)
	end
	local taken = layers :: TLayers
	for _, emitter in taken.Emitters do
		emitter.Rate = rate
		emitter.Enabled = true
	end
	return taken
end

local function giveDrip(layers: TLayers?)
	if not layers then return end
	for _, emitter in layers.Emitters do
		emitter.Enabled = false
	end
	layers.Attachment.Parent = Workspace.Terrain
	spareDrips[#spareDrips + 1] = layers
end

-- ================================================================ The drawn toad

local function fxFolder(): Folder
	local made = folder
	if made and made.Parent then return made end
	local new = Instance.new("Folder")
	new.Name = "FrogFx"
	new.Parent = drawnIn.Root
	folder = new
	return new
end

-- A toad of plain blocks in the launcher's colours, for a place without the model: its nose to -X, 2.5 studs long.
local function fallbackFrog(isBull: boolean): Model
	local made = fallbacks[isBull]
	if made then return made end
	local skin = if isBull then BULL_SKIN else SKIN
	local model = Instance.new("Model")
	model.Name = "LeapFrog"
	local function block(name: string, size: Vector3, at: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.CFrame = CFrame.new(at)
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Parent = model
		return part
	end
	local body = block("Body", Vector3.new(1.3, 0.6, 1.0), Vector3.new(0, 0.1, 0), skin)
	block("Belly", Vector3.new(1.1, 0.2, 0.85), Vector3.new(0, -0.25, 0), BELLY)
	block("EyeLeft", Vector3.new(0.25, 0.3, 0.25), Vector3.new(-0.45, 0.45, 0.3), skin)
	block("EyeRight", Vector3.new(0.25, 0.3, 0.25), Vector3.new(-0.45, 0.45, -0.3), skin)
	block("Jaw", Vector3.new(0.5, 0.15, 0.8), Vector3.new(-0.5, -0.25, 0), BELLY)
	block("Legs", Vector3.new(1.1, 0.2, 0.9), Vector3.new(1.1, -0.1, 0), skin)
	model.PrimaryPart = body
	fallbacks[isBull] = model
	return model
end

-- What a copy is made from, how much it is grown to the gun's Length, and its frame (its box: nose to -X).
local function sourceOf(gun: TData.TGun, isBull: boolean): (Instance, number, CFrame)
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local rarity = if guns then guns:FindFirstChild(gun.Rarity) else nil
	local bull = if rarity and isBull then rarity:FindFirstChild(BULL_MODEL) else nil
	local leap = bull or (if rarity then rarity:FindFirstChild(LEAP_MODEL) else nil)
	local frame = if leap then leap:FindFirstChild("Frame") else nil
	if leap and leap:IsA("Model") and frame and frame:IsA("BasePart") then
		return leap, gun.Length / FALLBACK_LAUNCHER, frame.CFrame
	end
	local blocks = fallbackFrog(isBull)
	return blocks, gun.Length / FALLBACK_LAUNCHER, CFrame.identity
end

local function kindOf(part: Instance, root: Instance): number
	local at: Instance? = part
	while at and at ~= root do
		if string.find(at.Name, "Jaw") then return 1 end
		if string.find(at.Name, "Legs") then return 2 end
		at = at.Parent
	end
	return 0
end

-- A copy of the toad (its own meshes and paint), its pieces placed in its own frame; a spare one when there is.
local function takeCopy(gun: TData.TGun, isBull: boolean): TCopy
	local source, scale, reference = sourceOf(gun, isBull)
	local spares = spareCopies[source]
	local spare = if spares then table.remove(spares) else nil
	if spare then
		for _, part in spare.Parts do
			part.Parent = fxFolder()
		end
		return spare
	end

	local pieces: { TPiece } = {}
	local parts: { BasePart } = {}
	local hinge, hip = nil :: Vector3?, nil :: Vector3?
	local jawTurn, legsTurn = math.rad(28), math.rad(-70)
	local top, bottom = -math.huge, math.huge
	for _, descendant in source:GetDescendants() do
		if descendant:IsA("Attachment") and descendant.Name == "Pivot" then
			local kind = kindOf(descendant, source)
			local at = reference:PointToObjectSpace(descendant.WorldPosition) * scale
			-- Its travel is its Peak's turn about the Pivot's X (gunAction.Travel).
			local peak = descendant.Parent and descendant.Parent:FindFirstChild("Peak")
			local turn = 0
			if peak and peak:IsA("Attachment") then
				local travel = descendant.CFrame:ToObjectSpace(peak.CFrame)
				turn = math.atan2(travel.YVector.Z, travel.YVector.Y)
				-- The Pivot's X lies along the model's Z (a turn about the gun's own Z: bake.py's axis "z").
				if descendant.WorldCFrame.XVector:Dot(reference.ZVector) < 0 then turn = -turn end
			end
			if kind == 1 then
				hinge = at
				if turn ~= 0 then jawTurn = turn end
			elseif kind == 2 then
				hip = at
				if turn ~= 0 then legsTurn = turn end
			end
			continue
		end
		if not descendant:IsA("BasePart") or descendant.Name == "Frame" then continue end
		local part = descendant:Clone()
		for _, child in part:GetChildren() do
			if child:IsA("Attachment") or child:IsA("JointInstance") or child:IsA("Constraint") then child:Destroy() end
		end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Transparency = 0
		part.Parent = fxFolder()
		local offset = reference:ToObjectSpace(descendant.CFrame)
		offset = CFrame.new(offset.Position * scale) * offset.Rotation
		local size = descendant.Size * scale
		part.Size = size
		local kind = kindOf(descendant, source)
		if kind ~= 2 then
			top = math.max(top, offset.Position.Y + size.Y / 2)
			bottom = math.min(bottom, offset.Position.Y - size.Y / 2)
		end
		pieces[#pieces + 1] = { Part = part, Offset = offset, Size = size, Kind = kind }
		parts[#parts + 1] = part
	end
	if top == -math.huge then
		top, bottom = 0.5, -0.5
	end

	-- Its arc drawn behind it: a ribbon off its middle.
	local body = pieces[1] and pieces[1].Part
	for _, piece in pieces do
		if piece.Kind == 0 then body = piece.Part end
	end
	local streak = template("Streak")
	local trailTop, trailBottom, trail = nil, nil, nil
	if body and streak and streak:IsA("Trail") then
		trailTop = Instance.new("Attachment")
		trailTop.Parent = body
		trailBottom = Instance.new("Attachment")
		trailBottom.Parent = body
		local made = streak:Clone()
		made.Attachment0 = trailTop
		made.Attachment1 = trailBottom
		made.Parent = body
		trail = made
	end
	return {
		Pieces = pieces,
		Hinge = hinge or Vector3.new(-0.4, -0.1, 0) * scale,
		Hip = hip or Vector3.new(0.3, 0, 0) * scale,
		JawTurn = jawTurn,
		LegsTurn = legsTurn,
		Height = top - bottom,
		Bottom = bottom,
		Drawn = Vector3.zero,
		Source = source,
		Parts = parts,
		Frames = table.create(#parts, CFrame.identity),
		TrailTop = trailTop,
		TrailBottom = trailBottom,
		Trail = trail,
	}
end

local function giveCopy(copy: TCopy?)
	if not copy then return end
	for _, piece in copy.Pieces do
		piece.Part.Parent = nil
	end
	local trail = copy.Trail
	if trail then trail.Enabled = false end
	local spares = spareCopies[copy.Source]
	if not spares then
		spares = {}
		spareCopies[copy.Source] = spares
	end
	table.insert(spares :: { TCopy }, copy)
end

-- The copy drawn at `frame` (its middle; its nose the frame's -X, its back +Y), grown `size`, squashed `squash` (its
-- height's share: its length and width take the inverse square root), its jaw `jaw` and its legs `legs` shares of
-- their turns. Its parts' Size is written only when the squash or size passes another PIECE_SIZE_STEP.
local function pose(copy: TCopy, frame: CFrame, size: number, squash: number, jaw: number, legs: number)
	local wide = 1 / math.sqrt(squash)
	local stretch = Vector3.new(wide, squash, wide) * size
	local step = Tune.PIECE_SIZE_STEP
	local written = Vector3.new(
		math.round(stretch.X / step) * step,
		math.round(stretch.Y / step) * step,
		math.round(stretch.Z / step) * step
	)
	local resize = written ~= copy.Drawn
	if resize then copy.Drawn = written end
	local hinge = copy.Hinge * stretch
	local hip = copy.Hip * stretch
	local jawTurn = CFrame.new(hinge) * CFrame.Angles(0, 0, copy.JawTurn * jaw) * CFrame.new(-hinge)
	local legsTurn = CFrame.new(hip) * CFrame.Angles(0, 0, copy.LegsTurn * legs) * CFrame.new(-hip)
	local frames = copy.Frames
	for index, piece in copy.Pieces do
		local offset = piece.Offset
		local placed = CFrame.new(offset.Position * stretch) * offset.Rotation
		if piece.Kind == 1 then
			placed = jawTurn * placed
		elseif piece.Kind == 2 then
			placed = legsTurn * placed
		end
		frames[index] = frame * placed
		if resize then piece.Part.Size = piece.Size * written end
	end
	if resize and copy.TrailTop and copy.TrailBottom then
		local half = copy.Height * written.Y * Tune.HALF_RIBBON
		copy.TrailTop.Position = Vector3.new(0, half, 0)
		copy.TrailBottom.Position = Vector3.new(0, -half, 0)
	end
	drawnIn.Root:BulkMoveTo(copy.Parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
end

-- Its frame with its middle at `middle`, facing `facing` (flat) and pitched `pitch` nose up, rolled `roll`.
local function frameOf(middle: Vector3, facing: Vector3, pitch: number, roll: number): CFrame
	-- The model's +X is its tail, +Y its back. Z is left to fromMatrix (X:Cross(Y)): one given the other way round is
	-- kept as a mirror, which draws every face from behind (the flying toad came out inside out).
	local base = CFrame.fromMatrix(middle, -facing, UP)
	-- Nose up: the nose (-X) rises turning about -Z.
	return base * CFrame.Angles(roll, 0, -pitch)
end

-- ================================================================ The floor and the light

local function flash(at: Vector3, strength: number, color: Color3)
	if drawnIn.Root ~= Workspace then return end
	if cameraDistance(at) > Tune.LIGHT_REACH then return end
	local made, holderAttachment = light, lightHolder
	if not made or not holderAttachment then
		holderAttachment = Instance.new("Attachment")
		holderAttachment.Name = "FrogLight"
		holderAttachment.Parent = Workspace.Terrain
		made = Instance.new("PointLight")
		made.Shadows = false
		made.Parent = holderAttachment
		light, lightHolder = made, holderAttachment
	end
	holderAttachment.WorldPosition = at + UP * Tune.LIGHT_UP
	made.Color = color
	made.Range = Tune.LIGHT_RANGE * strength
	made.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	made.Enabled = true
	lightFrom, lightPeak = clock, Tune.LIGHT_BRIGHTNESS * strength
end

local function throwBricks(at: Vector3, color: Color3, count: number)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	bricks.FloorParams = getCastParams()
	for _ = 1, thrownPieces.Allowed(bricks, count, cameraDistance(at)) do
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(angle), 0, math.sin(angle))
		thrownPieces.Throw(
			bricks,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + way * random:NextNumber(0, 1.5) + UP * 0.6,
			way * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			at.Y
		)
	end
end

local function crater(at: Vector3, color: Color3, radius: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 or cameraDistance(at) > Tune.SLAB_RANGE then return end
	slabs.Params = getCastParams()
	brokenFloor.Crater(slabs, chunks, at, color, radius, Tune.CRATER_HOLD)
end

-- ================================================================ Bodies

-- Where a body's head is as this client draws it, or nil when it is not drawn.
local function headOf(id: number): Vector3?
	local bodies = frogFx.Bodies
	if not bodies or id <= 0 then return nil end
	local frame = bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = bodies.Shape(id)
	return frame.Position + UP * (if shape then shape.y else 5)
end

local function tossFrame(toss: TToss, now: number): CFrame?
	local share = (now - toss.At) / Tune.TOSS_SECONDS
	if share >= 1 then return nil end
	share = math.max(share, 0)
	local from = toss.From.Position
	local flat = from:Lerp(toss.To, easeOut(share))
	local height = Tune.TOSS_HEIGHT * 4 * share * (1 - share)
	local tilt = math.sin(math.pi * share) * Tune.TOSS_TILT
	local axis = toss.Away:Cross(UP)
	local turn = if axis.Magnitude > 1e-3 then CFrame.fromAxisAngle(axis.Unit, -tilt) else CFrame.identity
	return CFrame.new(flat + UP * height) * turn * toss.From.Rotation
end

-- The bodies a bullfrog's slam leaves standing, tossed up and out of it.
local function toss(frog: TFrog, at: Vector3, radius: number, now: number)
	local bodies = frogFx.Bodies
	if not bodies then return end
	local count = bodies.Near(at, radius + FrogTune.GRACE + Tune.TOSS_PAD, near)
	for index = 1, count do
		local id = near[index]
		local frame = bodies.GetCFrame(id)
		if not frame then continue end
		local shape, isBoss = bodies.Shape(id)
		if isBoss then continue end
		local flat = (frame.Position - at) * FLAT_XZ
		local distance = flat.Magnitude
		if distance > radius + FrogTune.GRACE + (if shape then shape.z else 1) then continue end
		local away = if distance > 0.3 then flat / distance else frog.Facing
		local shove = FrogCore.Shove(frog.Gun, true, distance, radius)
		local entry: TToss = { Id = id, From = frame, To = frame.Position + away * shove, At = now, Away = away }
		frog.Tossed[#frog.Tossed + 1] = entry
		bodies.Drive(id, function()
			return tossFrame(entry, clock)
		end)
	end
end

local function letGo(frog: TFrog, now: number?)
	local bodies = frogFx.Bodies
	for index = #frog.Tossed, 1, -1 do
		local entry = frog.Tossed[index]
		if now and now - entry.At < Tune.TOSS_SECONDS then continue end
		if bodies then bodies.Drive(entry.Id, nil) end
		if now then burst("DustFlat", Tune.DUST_FLAT, entry.To + UP * 0.6, entry.Away) end
		table.remove(frog.Tossed, index)
	end
end

-- ================================================================ A frog's life

-- Where landing `landing` is now: on its body's head as drawn (followed), else where it was last seen or planned; and
-- whether its body is drawn.
local function landingAt(landing: TLanding): (Vector3, boolean)
	local head = headOf(landing.Id)
	if head then
		landing.Seen = head
		return head, true
	end
	return landing.Seen, false
end

-- The splash where the toad comes down at `at` (a drawn body's head when `isOnBody`, else the floor).
local function land(frog: TFrog, at: Vector3, isOnBody: boolean)
	local radius = (FrogCore.Splash(frog.Gun, frog.IsBull))
	-- The splash is on the floor under it: a head is its body's height over it (nothing casts at a body).
	local floor, color = floorUnder(at, if isOnBody then 0.5 else 2, if isOnBody then Tune.HEAD_SEARCH else 12)
	local size = radius / DRAWN_REACH
	frog.LandedAt = clock

	if isOnBody then burst("Squish", Tune.SQUISH, at, UP, if frog.IsBull then 1.6 else 1) end
	if frog.IsBull then
		staged("Slam", Tune.SLAM_STAGES, floor, size)
		-- Each is skipped far from the camera on its own (SLAB_RANGE, thrownPieces.Allowed).
		crater(floor, color, radius * Tune.CRATER)
		throwBricks(floor, color, rollCount(Tune.BRICKS_THROWN))
		flash(floor, Tune.BULL_LIGHT, BULL_LIGHT_COLOR)
		toss(frog, floor, radius, clock)
		blasts.Add(floor + UP * 1.5, radius * 1.1, nil, Tune.BULL_LIFT)
	else
		staged("Splat", Tune.SPLAT_STAGES, floor, size)
		flash(floor, 1, LIGHT_COLOR)
		blasts.Add(floor + UP * 1.5, radius * 1.1, nil, Tune.SPLASH_LIFT)
		if isOnBody then blasts.Add(at - UP * 1.5, Tune.SQUASH_BLAST, nil, Tune.SQUASH_LIFT) end
	end
	burst("Ring", if frog.IsBull then Tune.BULL_RING else Tune.RING, floor + UP * 0.05, UP, size)

	local onLand = frogFx.OnLand
	if onLand then onLand(frog, floor, radius, isOnBody) end
end

-- The toad leaving the launcher: the toadstool's punch and the dish's water, its copy, drip and arc.
local function launch(frog: TFrog)
	frog.HasLaunched = true
	local muzzle = frog.Muzzle()
	local at = if muzzle then muzzle.WorldPosition else frog.Plan.Start
	local lying = frog.Lying()
	local way = frog.Facing
	-- Beside the eye (first person, or a camera over the shoulder) it is drawn small: full size it filled the view.
	local isClose = cameraDistance(at) < Tune.CLOSE_STUDS
	-- Its heart and bars at two studs from the eye were a white slab over the view: first person throws the water alone.
	burst(
		"Launch",
		if isClose then Tune.LAUNCH_CLOSE else Tune.LAUNCH,
		at,
		way + UP * 0.6,
		if isClose then Tune.CLOSE_SCALE else 1
	)

	local copy = takeCopy(frog.Gun, frog.IsBull)
	frog.Copy = copy
	-- It leaves from where the launcher's toad is drawn: its feet under that toad's middle.
	local middle = if lying then lying.Position else at
	frog.Middle = middle
	frog.TakeOff = middle + UP * (copy.Bottom * frog.StartSize)
	local trail = copy.Trail
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	frog.Drip = takeDrip(if frog.IsBull then Tune.BULL_DRIP_RATE else Tune.DRIP_RATE)

	local onLaunch = frogFx.OnLaunch
	if onLaunch then
		onLaunch(frog, at, function(): Vector3?
			return if frog.HasPlopped or frog.Gone then nil else frog.Middle
		end)
	end
end

-- Its flight `flight` from where it took off toward its end (a landing's body or the plop), `share` along it.
local function flightEnd(frog: TFrog, flight: number): (Vector3, boolean)
	local landing = frog.Landings[flight]
	if landing then return landingAt(landing), false end
	return frog.Plan.PlopAt, true
end

-- How squashed it is (its height's share) `since` seconds after it landed.
local function squashAt(frog: TFrog, since: number): number
	local seconds = if frog.IsBull then Tune.BULL_SQUASH_SECONDS else Tune.SQUASH_SECONDS
	local deepest = if frog.IsBull then Tune.BULL_SQUASH else Tune.LAND_SQUASH
	if since < 0 or since >= seconds then return 1 end
	local share = since / seconds
	-- Down at once, back up through a little over, settled.
	local spring = math.cos(share * math.pi * 1.5) * (1 - share)
	return 1 - (1 - deepest) * math.max(spring, 0) + Tune.SPRING_OVER * math.max(-spring, 0) * 2
end

-- One frog a frame on: false once it has plopped and sunk (or was given up).
local function stepFrog(frog: TFrog, now: number): boolean
	local age = now - frog.BornAt
	if not frog.HasPlan and age > Tune.GIVE_UP then return false end
	if not frog.HasLaunched then
		if age < FrogTune.RELEASE then return true end
		launch(frog)
	end
	local copy = frog.Copy
	if not copy then return false end

	if frog.HasPlopped then
		local sunk = (now - frog.PloppedAt) / Tune.SINK_SECONDS
		if sunk >= 1 then return false end
		local size = frog.Grown
		local middle = frog.Plan.PlopAt + UP * (copy.Height * size * (0.2 - sunk * 1.2))
		pose(copy, frameOf(middle, frog.Facing, -Tune.PLOP_PITCH, 0), size, 1 + 0.2 * sunk, 0, 0)
		return true
	end

	local flight, share, isSitting = FrogCore.Phase(frog.Plan, age)
	if not flight then
		-- Into the floor: a plop.
		frog.HasPlopped = true
		frog.PloppedAt = now
		local at = frog.Plan.PlopAt
		burst("Plop", Tune.PLOP, at, UP, if frog.IsBull then 1.6 else 1)
		local onPlop = frogFx.OnPlop
		if onPlop then onPlop(frog, at) end
		local trail = copy.Trail
		if trail then trail.Enabled = false end
		giveDrip(frog.Drip)
		frog.Drip = nil
		return true
	end

	-- Its size: from the launcher's own toad's to its flying size over its first moments.
	local target = FrogCore.Size(frog.IsBull)
	local grown = frog.StartSize + (target - frog.StartSize) * ease((age - FrogTune.RELEASE) / Tune.GROW_SECONDS)
	frog.Grown = grown
	local halfHeight = copy.Height * grown * 0.5
	local bellyUnder = -copy.Bottom * grown

	local squash, jaw, legs, pitch = 1, 0, 0, 0
	local middle: Vector3
	if isSitting then
		local landing = frog.Landings[flight]
		local head, isOnBody = landingAt(landing)
		if not landing.HasLanded then
			landing.HasLanded = true
			land(frog, head, isOnBody and landing.Id > 0)
		end
		squash = squashAt(frog, now - frog.LandedAt)
		legs = Tune.TUCK_SHARE
		middle = head + UP * (bellyUnder * squash)
		frog.TakeOff = head
	else
		-- A landing just passed between frames: it lands now, before going on.
		local previous = frog.Landings[flight - 1]
		if previous and not previous.HasLanded then
			previous.HasLanded = true
			local head, isOnBody = landingAt(previous)
			land(frog, head, isOnBody and previous.Id > 0)
			frog.TakeOff = head
		end
		local isFirstFrame = frog.Flight ~= flight
		local to, isPlop = flightEnd(frog, flight)
		if isFirstFrame then
			frog.Flight = flight
			-- A new flight: its arc's height worked out from where it takes off.
			local planned = frog.Landings[flight]
			frog.ArcHeight =
				FrogCore.ArcHeight(frog.TakeOff, if planned then planned.At else to, flight == 1, frog.IsBull)
			if flight > 1 then
				burst("Rise", Tune.KICK, frog.TakeOff, -frog.Facing + UP, if frog.IsBull then 1.4 else 0.8)
				local onHop = frogFx.OnHop
				if onHop then onHop(frog, frog.TakeOff) end
			end
		end
		local from = frog.TakeOff
		-- The point it is on is its feet's: its middle stands over it by its belly.
		local feet = FrogCore.Arc(from, to, frog.ArcHeight, share)
		local way = FrogCore.ArcWay(from, to, frog.ArcHeight, share)
		local flat = Vector3.new(to.X - from.X, 0, to.Z - from.Z)
		if flat.Magnitude > 0.2 then frog.Facing = flat.Unit end
		pitch = math.clamp(math.asin(math.clamp(way.Y, -1, 1)), -Tune.PITCH_MAX, Tune.PITCH_MAX)
		if isPlop and share > Tune.PLOP_DIVE then
			pitch = -Tune.PLOP_PITCH * ease((share - Tune.PLOP_DIVE) / (1 - Tune.PLOP_DIVE))
		end
		-- Stretched as it kicks off, again as it comes down; legs out, then tucked; mouth open as it leaves.
		local kick = 1 - ease(share / Tune.KICK_SHARE)
		local fall = ease((share - (1 - Tune.FALL_SHARE)) / Tune.FALL_SHARE)
		squash = 1 + (Tune.KICK_STRETCH - 1) * kick + (Tune.FALL_STRETCH - 1) * fall
		legs = 1 - ease(share / Tune.KICK_SHARE_LEGS)
		legs += ease((share - Tune.TUCK_FROM) / (Tune.TUCK_TO - Tune.TUCK_FROM))
		legs = math.clamp(legs, 0, 1) * Tune.TUCK_SHARE
		jaw = 1 - ease(share / Tune.JAW_SHUT)
		if not isPlop then
			jaw += Tune.JAW_LAND * ease((share - Tune.JAW_LAND_FROM) / (1 - Tune.JAW_LAND_FROM))
		end
		middle = feet + UP * bellyUnder
	end

	-- Its nose turned no faster than TURN_RATE.
	local maxTurn = Tune.TURN_RATE * math.clamp(now - frog.SteppedAt, 1 / 240, 0.1)
	frog.SteppedAt = now
	frog.Pitch += math.clamp(pitch - frog.Pitch, -maxTurn, maxTurn)
	frog.Middle = middle
	local roll = if frog.IsBull then 0 else Tune.WOBBLE * math.sin(now * 13 + frog.Seed) * (1 - math.abs(squash - 1))
	pose(copy, frameOf(middle, frog.Facing, frog.Pitch, roll), grown, squash, jaw, legs)

	local drip = frog.Drip
	if drip then
		drip.Attachment.WorldPosition = middle - UP * halfHeight * 0.4
		-- Nothing drips off it near the eye: in first person its drops filled the view.
		local isClear = cameraDistance(middle) > Tune.CAMERA_CLEAR + halfHeight
		if isClear ~= frog.IsDripping then
			frog.IsDripping = isClear
			local rate = if isClear then (if frog.IsBull then Tune.BULL_DRIP_RATE else Tune.DRIP_RATE) else 0
			for _, emitter in drip.Emitters do
				emitter.Rate = rate
			end
		end
	end
	return true
end

local function finish(frog: TFrog)
	frog.Gone = true
	letGo(frog, nil)
	giveCopy(frog.Copy)
	frog.Copy = nil
	giveDrip(frog.Drip)
	frog.Drip = nil
	local onFinish = frogFx.OnFinish
	if onFinish then onFinish(frog) end
end

-- ================================================================ API

-- A provisional plan for a toad whose server plan has not come yet: one landing on the floor under the aim.
local function provisional(frog: TFrog, origin: Vector3, aim: Vector3)
	local plan = frog.Plan
	plan.Start = FrogCore.Start(origin, aim)
	local floor = floorUnder(aim, 3, 12)
	local beat = FrogTune.RELEASE + FrogCore.FlightSeconds(plan.Start, floor, true, frog.IsBull)
	plan.Landings = { { Id = 0, At = floor, Beat = beat } }
	plan.PlopAt = floor
	plan.PlopBeat = beat + 10
	frog.Landings = { { Id = 0, At = floor, Beat = beat, Seen = floor, HasLanded = false } }
end

-- Draws in `root` from now on (a copy of this module required for a show's viewport: its WorldModel), its distances
-- measured from `camera`, standing on a flat floor at `floor` in `floorColor`: no light is made there (a viewport draws
-- none) and its bricks land silent. Never called on the game's own copy.
function frogFx.SetWorld(root: WorldRoot, camera: Camera, floor: number, floorColor: Color3)
	drawnIn.Root, drawnIn.Camera, drawnIn.Floor, drawnIn.FloorColor = root, camera, floor, floorColor
	slabs.Parts.Parent = root
	slabs.FlatFloor = floor
	bricks.Parts.Parent = root
	bricks.FlatFloor = floor
	bricks.Landed = nil
end

-- A shot of the launcher: the toad leaves now on its clock. The shooter's own is fired here before the server's plan
-- comes (Plan gives it); everyone else's is fired with it.
function frogFx.Fire(shot: TShot): TFrog
	local isBull = FrogCore.IsBull(shot.Count, shot.Gun)
	local flat = Vector3.new(shot.Aim.X - shot.Origin.X, 0, shot.Aim.Z - shot.Origin.Z)
	local frog: TFrog = {
		Holder = shot.Holder,
		Gun = shot.Gun,
		IsOwn = shot.IsOwn,
		IsBull = isBull,
		Count = shot.Count,
		Muzzle = shot.Muzzle,
		Lying = shot.Lying,
		StartSize = shot.NearScale,
		BornAt = clock,
		Plan = { Start = shot.Origin, Landings = {}, PlopAt = shot.Aim, PlopBeat = 0, IsBull = isBull },
		Landings = {},
		HasPlan = false,
		Flight = 0,
		TakeOff = shot.Origin,
		ArcHeight = 3,
		HasLaunched = false,
		HasPlopped = false,
		PloppedAt = 0,
		Middle = shot.Origin,
		Facing = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.new(0, 0, -1),
		Pitch = 0,
		SteppedAt = clock,
		Grown = shot.NearScale,
		LandedAt = -math.huge,
		Seed = random:NextNumber(0, 2 * math.pi),
		Copy = nil,
		Drip = nil,
		IsDripping = true,
		Tossed = {},
		Gone = false,
	}
	-- Another's comes with its plan (Plan, straight after): only the shooter's own waits for one.
	if shot.IsOwn then provisional(frog, shot.Origin, shot.Aim) end
	frogs[#frogs + 1] = frog
	return frog
end

-- The server's plan for `frog` (Weapons.Frogged): where it leaves from, its landings (each a body's id or 0, where it
-- was planned and its beat in seconds after the press), where and when it plops. A landing already drawn is kept.
function frogFx.Plan(
	frog: TFrog,
	start: Vector3,
	landings: { { Id: number, At: Vector3, Beat: number } },
	plopAt: Vector3,
	plopBeat: number
)
	frog.HasPlan = true
	local plan = frog.Plan
	plan.Start = start
	table.clear(plan.Landings)
	local drawn = frog.Landings
	local kept: { TLanding } = table.create(#landings)
	for index, landing in landings do
		plan.Landings[index] = { Id = landing.Id, At = landing.At, Beat = landing.Beat }
		local old = drawn[index]
		kept[index] = {
			Id = landing.Id,
			At = landing.At,
			Beat = landing.Beat,
			Seen = landing.At,
			HasLanded = if old then old.HasLanded else false,
		}
	end
	frog.Landings = kept
	plan.PlopAt = plopAt
	plan.PlopBeat = plopBeat
	-- The leap out re-aimed at its body.
	if frog.Flight == 1 and kept[1] then
		frog.ArcHeight = FrogCore.ArcHeight(frog.TakeOff, kept[1].At, true, frog.IsBull)
	end
end

builtAhead.Add("FrogFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end)

-- The shooter's own toad of shot `count` still waiting for its plan, or nil.
function frogFx.Waiting(holder: Model, count: number): TFrog?
	for _, frog in frogs do
		if frog.Holder == holder and frog.Count == count and not frog.HasPlan then return frog end
	end
	return nil
end

-- The launcher's next toad climbing up out of its dish at `at` (frogAction.OnRise): a splash, small in first person.
function frogFx.Rise(at: Vector3, isClose: boolean)
	burst("Rise", Tune.RISE, at, UP, if isClose then Tune.CLOSE_SCALE else 0.6)
end

-- A toad croaking at `at`, looking along `way`: its croak's rings out of its mouth, purple for the bullfrog.
function frogFx.Croak(at: Vector3, way: Vector3, isClose: boolean, isBull: boolean)
	burst(if isBull then "CroakBull" else "Croak", Tune.CROAK, at, way, if isClose then Tune.CLOSE_SCALE else 0.6)
end

-- Every toad of `holder` gone at once (its character is removed), its bodies given back.
function frogFx.Drop(holder: Model)
	for index = #frogs, 1, -1 do
		local frog = frogs[index]
		if frog.Holder ~= holder then continue end
		finish(frog)
		frogs[index] = frogs[#frogs]
		frogs[#frogs] = nil
	end
end

function frogFx.Count(): number
	return #frogs
end

-- A frame: the module's clock run on at `timeScale` (the match's; nil is real time).
function frogFx.Step(timeScale: number?)
	local real = os.clock()
	clock += (real - lastReal) * (timeScale or 1)
	lastReal = real
	local now = clock
	cameraAt = (drawnIn.Camera or Workspace.CurrentCamera).CFrame.Position
	if #laters > 0 then fxLater.Step(laters, now) end
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	local made = light
	if made and made.Enabled then
		local left = 1 - (now - lightFrom) / Tune.LIGHT_SECONDS
		if left <= 0 then
			made.Enabled = false
		else
			made.Brightness = lightPeak * left * left
		end
	end
	for index = #frogs, 1, -1 do
		local frog = frogs[index]
		letGo(frog, now)
		if stepFrog(frog, now) then continue end
		finish(frog)
		frogs[index] = frogs[#frogs]
		frogs[#frogs] = nil
	end
	kitLayers.EndFrame(kit)
end

return frogFx
