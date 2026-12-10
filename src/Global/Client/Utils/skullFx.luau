-- What the Skull Staff draws (PlanWeapons.md, the Lich bundle's tier 4 Mythic): its flaming skulls, each the staff's
-- own horned skull in small (a model of its own, below) with a jaw that snaps, wrapped in violet fire, bursting out of
-- the staff's jaws in a fan, then steered onto each body the server's hunt says (SkullStaffCore.Plan) so it arrives on
-- that bite's beat, its jaws opening as it closes and snapping on the bite; the Death's Head, the same skull grown in
-- the staff's jaws while the staff is raised, let out and flown down its line chomping, swallowing what it kills
-- (Utils/swallows), and bursting where it stops, its skull and jaw flung apart as its swarm comes out. A volley or a
-- Death's Head starts on the cast (the holder's own press, or the Shot of anyone else's) and takes the server's word
-- when it comes: the hunt's bites (Weapons.Skulled), the head's line (Weapons.DeathsHead) and its chomps
-- (Weapons.Chomped). What it hits and when is the server's (WeaponService's Spells/Skulls, RangeService); this only
-- lands its pictures on those beats.
-- The look is on templates at ReplicatedStorage.Effects.SkullFx (Assets/effects/skull, its README); a blow on the floor
-- is the Lich's (lichFx). A template or the model the place lacks is skipped. It plays no sound, so its previews run
-- with no bank: its beats are hooks (On*) its controller sets (Client/Utils/skullSounds). No --!native: engine calls end
-- to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local kitLayers = require(script.Parent.kitLayers)
local lichFx = require(script.Parent.lichFx)
local swallows = require(script.Parent.swallows)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)

local skullFx = {}

local SkullTune = SkullStaffCore.Tune

local Tune = table.freeze({
	-- A flying skull: how far its fan carries it out of the jaws (studs), how much it rises and how far either way it
	-- spreads, how big it comes out (a share of its size, grown to it over its fan), and its jaws: wide as it leaves,
	-- closing to JAW_FAN over JAW_SHUT_SECONDS, then opening again over the last 1 - JAW_FROM of each hop.
	FAN_STUDS = 5,
	FAN_RISE = 0.35,
	FAN_SPREAD_DEG = 34,
	OUT_FROM = 0.35,
	JAW_FAN = 0.25,
	JAW_SHUT_SECONDS = 0.2,
	JAW_FROM = 0.55,
	-- Turns while it flies: a wobble about its way (radians at this rate), and on a bite its jaws snapped shut over
	-- SNAP_SECONDS and its head jerked up SNAP_JERK radians.
	WOBBLE = 0.22,
	WOBBLE_RATE = 9,
	SNAP_SECONDS = 0.07,
	SNAP_JERK = 0.35,
	-- A skull with no word from the server drifts on at DRIFT_SPEED studs a second, and after WAIT_SECONDS burns out.
	WAIT_SECONDS = 1.4,
	DRIFT_SPEED = 4,
	-- A hop never lands sooner than this (a word that came late), nor one onto the aim with nothing to hunt.
	MIN_HOP_SECONDS = 0.12,
	-- Off a bite it carries on BITE_CARRY of its speed and BITE_LIFT studs a second up into its turn. After its last
	-- bite it flies on AFTER_SECONDS, turning up to RISE_SPEED at RISE_GRIP a second, and burns out.
	BITE_CARRY = 0.45,
	BITE_LIFT = 6,
	AFTER_SECONDS = 0.12,
	RISE_SPEED = 12,
	RISE_GRIP = 8,
	-- What a bite kills is thrown on along the skull's way (Utils/blasts): a throw BITE_THROW across whose middle is
	-- BITE_BEHIND studs back along it.
	BITE_THROW = 3.5,
	BITE_BEHIND = 1.5,
	-- The Death's Head: how big it is in the jaws as it grows (a share of its size), how far before the staff's fangs,
	-- and how much bigger it grows over GROW_ON after it is let out; how far its line is drawn ahead of its holder's own
	-- first-person eye (a 4 stud skull at 2.5 studs from the eye fills the view); its chomping rhythm while it flies;
	-- how hard it bobs.
	GROW_FROM = 0.12,
	GROW_TO = 0.55,
	GROW_AHEAD = 0.9,
	GROW_ON = 0.25,
	SWOOP_SECONDS = 0.45,
	CLOSE_AHEAD = 6,
	CHOMP_EVERY = 0.38,
	BOB = 0.35,
	BOB_RATE = 2.6,
	-- Its line comes from the server; held in the jaws this long past its release waiting, it bursts where it is.
	HEAD_WAIT = 1.2,
	-- The light drawn into it while it grows: its gather's Rates from GATHER_FROM to GATHER_TO a second.
	GATHER_FROM = 20,
	GATHER_TO = 90,
	-- Its pieces flung off when it bursts: how fast, how far up, for how long, falling at GRAVITY.
	SHATTER_SPEED = 26,
	SHATTER_UP = 18,
	SHATTER_SECONDS = 1.1,
	GRAVITY = 70,
	-- Its blow on the floor (lichFx.Blow): radius, crater, bricks.
	BLOW_RADIUS = 9,
	BLOW_CRATER = 5,
	BLOW_BRICKS = 14,
	-- What dies within this of its middle goes down its throat (swallows).
	SWALLOW_RADIUS = SkullTune.HEAD_RADIUS + 2.5,
	-- Lights: a flying skull's own and the Death's Head's, and the flash of a bite and a chomp (a pool of FLASHES lights,
	-- none lit past FLASH_REACH from the camera).
	SKULL_LIGHT_RANGE = 12,
	SKULL_LIGHT = 0.25,
	HEAD_LIGHT_RANGE = 21,
	HEAD_LIGHT = 0.3,
	BITE_FLASH = 0.35,
	BITE_FLASH_RANGE = 14,
	CHOMP_FLASH = 0.42,
	CHOMP_FLASH_RANGE = 21,
	FLASH_SECONDS = 0.22,
	FLASH_REACH = 90,
	FLASHES = 12,
	-- The most skulls flying at once: past it a volley lets out fewer.
	MOST_SKULLS = 60,
})

local UP = Vector3.yAxis

local COUNTS = table.freeze({
	Mouth = {
		Core = NumberRange.new(1),
		Ring = NumberRange.new(1),
		Spray = NumberRange.new(8, 11),
		SprayShade = NumberRange.new(4, 6),
		Embers = NumberRange.new(4, 6),
		Puff = NumberRange.new(1, 2),
	},
	Bite = {
		Core = NumberRange.new(1),
		Bars = NumberRange.new(2),
		Ring = NumberRange.new(1),
		Pixels = NumberRange.new(5, 7),
		Shade = NumberRange.new(3, 4),
		Bone = NumberRange.new(2, 3),
		Embers = NumberRange.new(2, 3),
	},
	BurnOut = {
		Core = NumberRange.new(1),
		Fire = NumberRange.new(6, 8),
		Shade = NumberRange.new(3, 4),
		Embers = NumberRange.new(4, 6),
		Wisp = NumberRange.new(1),
	},
	HeadRelease = {
		Core = NumberRange.new(1),
		Ring = NumberRange.new(1),
		Bars = NumberRange.new(4, 5),
		DarkBars = NumberRange.new(3, 4),
		Spray = NumberRange.new(12, 16),
		SprayShade = NumberRange.new(6, 8),
		Embers = NumberRange.new(6, 8),
		Puff = NumberRange.new(2, 3),
	},
	Chomp = {
		Core = NumberRange.new(1),
		Bars = NumberRange.new(3, 4),
		Pixels = NumberRange.new(8, 11),
		Shade = NumberRange.new(4, 6),
		Bone = NumberRange.new(4, 6),
		Souls = NumberRange.new(3, 4),
	},
	Gulp = {
		Core = NumberRange.new(1),
		Souls = NumberRange.new(6, 8),
		Embers = NumberRange.new(6, 8),
		Bone = NumberRange.new(4, 5),
	},
	HeadBurst = {
		Core = NumberRange.new(1),
		Bloom = NumberRange.new(1),
		Slit = NumberRange.new(6, 8),
		DarkSlit = NumberRange.new(5, 6),
		Afterglow = NumberRange.new(1),
		Rays = NumberRange.new(8, 10),
		Streaks = NumberRange.new(10, 13),
		Pops = NumberRange.new(4, 6),
		Shell = NumberRange.new(14, 18),
		ShellShade = NumberRange.new(7, 9),
		Body = NumberRange.new(7, 9),
		BodyShade = NumberRange.new(4, 5),
		Sparks = NumberRange.new(10, 14),
		Souls = NumberRange.new(10, 14),
		Glints = NumberRange.new(8, 12),
		Bone = NumberRange.new(10, 14),
		Smoke = NumberRange.new(3, 4),
	},
})

-- ================================================================ The skull, a model

-- The flaming skull (Assets/models/GunSources/FlamingSkull, Models.md 58) is ReplicatedStorage.Models.Guns.Mythic
-- .FlamingSkull, built beside the staff's own model: two meshes, its Body and its Jaw, under one colour map and a mask
-- of everything on it that burns. The Jaw's `Pivot` is its hinge (its X the axis) and `Peak` the hinge with the jaw
-- thrown open; the Frame's `Port` is the skull's middle, crown to chin, which a rig is placed by. The file lies as a
-- gun does, its crown toward -X and its face toward +Z; a rig's frame has its face toward -Z and its crown up. A place
-- without the model draws a skull's fire, ribbon and light and no skull.
local MODEL_RARITY, MODEL_NAME = "Mythic", "FlamingSkull"
-- The Death's Head is the same model this many times as big: 5.3 studs from chin to crown, 3.4 across.
local HEAD_SCALE = 3.8
-- The mask's glow (EmissiveStrength): a skull burns all the time it is out.
local GLOW = 6
-- The braincase as a box in a rig's frame, at a skull's own size (0.9 studs across): its fire is born all through it,
-- and its ribbon and light ride it.
local CORE_SIZE = Vector3.new(0.9, 0.68, 0.9)
local CORE_AT = CFrame.new(0, 0.36, 0)

-- The model as rigs read it: its two meshes to copy and, in a rig's frame at the model's own size, where the body
-- sits, the jaw's hinge, the jaw from its hinge, and how far the jaw turns thrown open (radians about the hinge's X).
type TShape = {
	Body: MeshPart,
	Jaw: MeshPart,
	BodyAt: CFrame,
	HingeAt: CFrame,
	JawFromHinge: CFrame,
	Turn: number,
}

-- A skull: its meshes (the body, then the jaw; none where the place lacks the model) and their sizes at the model's
-- own, how big it is made, and its core: the unseen box of the braincase that carries its fire, ribbon and light.
type TRig = {
	Parts: { BasePart },
	Sizes: { Vector3 },
	Scale: number,
	IsHead: boolean,
	Core: BasePart,
	FlameEmitters: { ParticleEmitter },
	Streak: Trail?,
	Light: PointLight,
}

-- A flying skull of a volley: its rig, where it is and how fast it goes, its fan out of the jaws, its hunt's next bite
-- (and the hop to it: from where, how fast, when it left and when it lands), the body it is after as last drawn, and
-- its jaws.
type TSkull = {
	Rig: TRig?,
	Index: number,
	At: Vector3,
	Velocity: Vector3,
	LeftAt: number,
	Fan: Vector3,
	FanFrom: Vector3,
	Next: number,
	HopFrom: Vector3,
	HopVelocity: Vector3,
	HopAt: number,
	HopTo: number,
	Target: Vector3,
	Jaw: number,
	SnapAt: number,
	-- When it burns out once its hunt is over (nil while it hunts), whether it has begun hunting, whether it has grown to
	-- its size, and whether it is gone.
	EndAt: number?,
	IsHunting: boolean,
	IsGrown: boolean,
	IsDone: boolean,
}

-- A volley out: whose and which cast, whether it is a Death's Head's swarm, when its hunt began (os.clock: its bites'
-- beats are from here), when its skulls leave, where they leave from and where the aim was, its skulls, and its hunt
-- once the server has said (the bodies by id and their beats, in seconds).
type TVolley = {
	Shooter: Model,
	Count: number,
	IsSwarm: boolean,
	StartAt: number,
	LeaveAt: number,
	Mouth: () -> (Vector3?, Vector3?),
	Aim: Vector3,
	Skulls: { TSkull },
	Hunts: { SkullStaffCore.THunt }?,
	HasLeft: boolean,
}

-- A Death's Head: whose and which cast, its holder's own (and drawn from a first-person eye), when it was cast
-- (os.clock), its rig and what rides it, its line once the server has said, and where it is.
export type THead = {
	Shooter: Model,
	Count: number,
	IsOwn: boolean,
	IsClose: () -> boolean,
	StartAt: number,
	Mouth: () -> (Vector3?, Vector3?),
	Rig: TRig?,
	Gather: BasePart?,
	GatherEmitters: { ParticleEmitter },
	Start: Vector3?,
	Way: Vector3?,
	Reach: number,
	At: Vector3,
	LetOutAt: Vector3?,
	HasLeft: boolean,
	ChompedAt: number,
	IsDone: boolean,
}

-- A small light of a bite or a chomp, fading: what it lights is the bitten body, never the crowd (the Lich's blow
-- light reaches 34 studs).
type TFlash = { Holder: Attachment, Light: PointLight, From: number, Peak: number }

-- A flung piece of a burst Death's Head, and the rig it is of (kept once its last piece is down).
type TShard = { Part: BasePart, Rig: TRig, At: Vector3, Velocity: Vector3, Spin: Vector3, Turn: CFrame, EndAt: number }

-- The bodies as this place draws them (the match's enemies or the range's dummies): the controller sets them.
skullFx.Bodies = {
	GetCFrame = function(_: number): CFrame?
		return nil
	end,
	Shape = function(_: number): (vector?, boolean)
		return nil, false
	end,
}
-- Called on every chomp and burst a Death's Head makes, with where and whether it is this client's own (for the view).
skullFx.OnHeadBlow = nil :: ((at: Vector3, isBurst: boolean, isOwn: boolean) -> ())?
-- Its sounds' beats: a cast pressed (its skulls leave the jaws SkullStaffCore.Tune.RELEASE later), a skull's bite and
-- its hunt's end, a Death's Head begun in the jaws, let out (with the part it rides), its chomp (once a word, however
-- many bodies), a body it swallows, its burst, and one gone without bursting (its holder dropped).
skullFx.OnCast = nil :: ((at: Vector3) -> ())?
skullFx.OnBite = nil :: ((at: Vector3) -> ())?
skullFx.OnBurnOut = nil :: ((at: Vector3) -> ())?
skullFx.OnGrow = nil :: ((at: Vector3) -> ())?
skullFx.OnRelease = nil :: ((head: THead, at: Vector3, part: BasePart?) -> ())?
skullFx.OnChomp = nil :: ((at: Vector3) -> ())?
skullFx.OnGulp = nil :: ((at: Vector3) -> ())?
skullFx.OnBurst = nil :: ((head: THead, at: Vector3) -> ())?
skullFx.OnHeadGone = nil :: ((head: THead) -> ())?

local kit = kitLayers.New({})
local volleys: { TVolley } = {}
local heads: { THead } = {}
local shards: { TShard } = {}
local flashes: { TFlash } = {}
local spareSkulls: { TRig } = {}
local spareHeads: { TRig } = {}
-- How many of each burst Death's Head's pieces are still flying.
local shardsLeft: { [TRig]: number } = {}
local partsFolder: Folder? = nil
local modelShape: TShape? = nil
local flying = 0
local random = Random.new()

-- Every part this frame moves, for one BulkMoveTo: the lists and how many are filled.
local moveParts: { BasePart } = {}
local moveFrames: { CFrame } = {}
local moveCount = 0

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild("SkullFx") else nil
	kit.Templates = folder
	return folder
end

local function template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

local function folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "SkullFx"
	made.Parent = lichFx.Root()
	partsFolder = made
	return made
end

-- Template `name` thrown at `at` (+Y along `up`), each layer as COUNTS says.
local function burst(name: string, at: Vector3, up: Vector3?)
	if not template(name) then return end
	local layers = kitLayers.Place(kit, name, at, up)
	for layer, range in COUNTS[name] do
		burstLayers.Emit(layers, layer, burstLayers.Roll(range))
	end
end

-- A light at `at`, `brightness` reaching `range` studs, fading out over FLASH_SECONDS.
local function flash(at: Vector3, brightness: number, range: number)
	if not lichFx.IsInWorkspace() or (at - lichFx.Eye()).Magnitude > Tune.FLASH_REACH then return end
	-- A light that is out, a new one while fewer than FLASHES are made, or else the one lit longest ago.
	local free, oldest = nil, nil
	for _, candidate in flashes do
		if not candidate.Light.Enabled then
			free = candidate
			break
		end
		if not oldest or candidate.From < oldest.From then oldest = candidate end
	end
	local made: TFlash
	if free then
		made = free
	elseif oldest and #flashes >= Tune.FLASHES then
		made = oldest
	else
		local holder = Instance.new("Attachment")
		holder.Name = "SkullLight"
		holder.Parent = Workspace.Terrain
		local light = Instance.new("PointLight")
		light.Color = lichFx.VIOLET
		light.Shadows = false
		light.Parent = holder
		made = { Holder = holder, Light = light, From = 0, Peak = 0 }
		flashes[#flashes + 1] = made
	end
	made.Holder.WorldPosition = at
	made.Light.Range = range
	made.Light.Brightness = brightness
	made.Light.Enabled = true
	made.From, made.Peak = os.clock(), brightness
end

local function stepFlashes(now: number)
	for _, made in flashes do
		if not made.Light.Enabled then continue end
		local left = 1 - (now - made.From) / Tune.FLASH_SECONDS
		if left <= 0 then
			made.Light.Enabled = false
		else
			made.Light.Brightness = made.Peak * left * left
		end
	end
end

-- ================================================================ Rigs

-- The model as rigs read it (read once), or nil where the place lacks it.
local function readShape(): TShape?
	if modelShape then return modelShape end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local rarity = if guns then guns:FindFirstChild(MODEL_RARITY) else nil
	local model = if rarity then rarity:FindFirstChild(MODEL_NAME) else nil
	if not model then return nil end

	local frame = model:FindFirstChild("Frame")
	local middle = if frame then frame:FindFirstChild("Port") else nil
	local body = model:FindFirstChild("Body")
	local piece = model:FindFirstChild("Jaw")
	local jaw = if piece then piece:FindFirstChild("Jaw") else nil
	local pivot = if jaw then jaw:FindFirstChild("Pivot") else nil
	local peak = if jaw then jaw:FindFirstChild("Peak") else nil
	if not (frame and frame:IsA("BasePart") and middle and middle:IsA("Attachment")) then return nil end
	if not (body and body:IsA("MeshPart") and jaw and jaw:IsA("MeshPart")) then return nil end
	if not (pivot and pivot:IsA("Attachment") and peak and peak:IsA("Attachment")) then return nil end

	-- A rig's X, Y and Z are the file's -Y, -X and -Z, about the skull's middle.
	local basis = frame.CFrame
		* middle.CFrame
		* CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, -Vector3.xAxis, -Vector3.zAxis)
	local hingeAt = basis:ToObjectSpace(jaw.CFrame * pivot.CFrame)
	local swing = pivot.CFrame:ToObjectSpace(peak.CFrame)
	local made: TShape = {
		Body = body,
		Jaw = jaw,
		BodyAt = basis:ToObjectSpace(body.CFrame),
		HingeAt = hingeAt,
		JawFromHinge = hingeAt:ToObjectSpace(basis:ToObjectSpace(jaw.CFrame)),
		Turn = math.atan2(swing.UpVector.Z, swing.UpVector.Y),
	}
	modelShape = made
	return made
end

-- A rig's part: moved by the frame's one BulkMoveTo, touching nothing, casting no shadow, unseen until its rig is
-- taken.
local function asRigPart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
end

-- A copy of one of the model's meshes for a rig, `scale` times its size: unseen until its rig is taken, its mask lit,
-- its pixels sharp, nothing else on it.
local function copyMesh(mesh: MeshPart, scale: number): MeshPart
	local part = mesh:Clone()
	for _, child in part:GetChildren() do
		if child:IsA("SurfaceAppearance") then
			child.ResampleMode = Enum.ResamplerMode.Pixelated
			child.EmissiveStrength = GLOW
		else
			child:Destroy()
		end
	end
	part.Size = mesh.Size * scale
	asRigPart(part)
	return part
end

local function newRig(isHead: boolean): TRig
	local scale = if isHead then HEAD_SCALE else 1
	local core = Instance.new("Part")
	core.Name = "Core"
	core.Size = CORE_SIZE * scale
	asRigPart(core)

	local parts: { BasePart }, sizes: { Vector3 } = {}, {}
	local built = readShape()
	if built then
		parts[1], sizes[1] = copyMesh(built.Body, scale), built.Body.Size
		parts[2], sizes[2] = copyMesh(built.Jaw, scale), built.Jaw.Size
	end

	-- Its fire is born all through the braincase (the emitters on the core itself, a box's volume) and rises out of it,
	-- so the whole skull burns and sheds its fire behind it: born at one point it was a plume off the skull.
	local emitters = {}
	local flameTemplate = template(if isHead then "HeadFlame" else "Flame")
	if flameTemplate then
		for _, child in flameTemplate:GetChildren() do
			if not child:IsA("ParticleEmitter") then continue end
			local copy = child:Clone()
			copy.Enabled = false
			copy.Parent = core
			emitters[#emitters + 1] = copy
		end
	end

	local streak: Trail? = nil
	local streakTemplate = template(if isHead then "HeadStreak" else "Streak")
	if streakTemplate and streakTemplate:IsA("Trail") then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position = Vector3.new(0, CORE_SIZE.Y / 2, 0) * scale
		b.Position = Vector3.new(0, -CORE_SIZE.Y / 2, 0) * scale
		a.Parent, b.Parent = core, core
		local made = streakTemplate:Clone()
		made.Attachment0, made.Attachment1 = a, b
		made.Enabled = false
		made.Parent = core
		streak = made
	end

	local light = Instance.new("PointLight")
	light.Color = lichFx.VIOLET
	light.Shadows = false
	light.Range = if isHead then Tune.HEAD_LIGHT_RANGE else Tune.SKULL_LIGHT_RANGE
	light.Brightness = 0
	light.Enabled = false
	light.Parent = core

	local parent = folder()
	core.Parent = parent
	for _, part in parts do
		part.Parent = parent
	end
	return {
		Parts = parts,
		Sizes = sizes,
		Scale = scale,
		IsHead = isHead,
		Core = core,
		FlameEmitters = emitters,
		Streak = streak,
		Light = light,
	}
end

local function takeRig(isHead: boolean): TRig
	local spares = if isHead then spareHeads else spareSkulls
	local rig = table.remove(spares) or newRig(isHead)
	for _, part in rig.Parts do
		part.Transparency = 0
	end
	for _, emitter in rig.FlameEmitters do
		emitter.Enabled = true
	end
	if rig.Streak then
		rig.Streak:Clear()
		rig.Streak.Enabled = true
	end
	rig.Light.Enabled = true
	rig.Light.Brightness = if isHead then Tune.HEAD_LIGHT else Tune.SKULL_LIGHT
	return rig
end

-- Hidden and kept: its fire stops, what it shed lives out its life where it is.
local function giveRig(rig: TRig)
	for _, part in rig.Parts do
		part.Transparency = 1
	end
	for _, emitter in rig.FlameEmitters do
		emitter.Enabled = false
	end
	if rig.Streak then rig.Streak.Enabled = false end
	rig.Light.Enabled = false
	local spares = if rig.IsHead then spareHeads else spareSkulls
	spares[#spares + 1] = rig
end

-- `frame`, a place in a rig's frame at the model's own size, in a rig `scale` times as big.
local function sized(frame: CFrame, scale: number): CFrame
	return if scale == 1 then frame else frame.Rotation + frame.Position * scale
end

-- Lays `rig`'s parts for this frame's one move: its middle at `frame`, `grow` times its size, its jaw `open` (0 to 1).
-- A grow that is given writes every part's Size: a skull coming out of the jaws and the Death's Head growing in them.
local function pose(rig: TRig, frame: CFrame, open: number, grow: number?)
	local scale = rig.Scale * (grow or 1)
	if grow then
		rig.Core.Size = CORE_SIZE * scale
		for index, part in rig.Parts do
			part.Size = rig.Sizes[index] * scale
		end
	end
	moveCount += 1
	moveParts[moveCount] = rig.Core
	moveFrames[moveCount] = frame * sized(CORE_AT, scale)

	local built = modelShape
	local body, jaw = rig.Parts[1], rig.Parts[2]
	if not built or not jaw then return end
	moveParts[moveCount + 1] = body
	moveFrames[moveCount + 1] = frame * sized(built.BodyAt, scale)
	moveParts[moveCount + 2] = jaw
	moveFrames[moveCount + 2] = frame
		* sized(built.HingeAt, scale)
		* CFrame.Angles(built.Turn * open, 0, 0)
		* sized(built.JawFromHinge, scale)
	moveCount += 2
end

-- A frame at `at` facing `way` (its face toward -Z), upright where it can be, rolled `roll` about its way.
local function facing(at: Vector3, way: Vector3, roll: number): CFrame
	local look = if way.Magnitude > 1e-3 then way.Unit else -Vector3.zAxis
	local frame = if math.abs(look.Y) > 0.98
		then CFrame.lookAt(at, at + look, Vector3.zAxis)
		else CFrame.lookAt(at, at + look)
	return if roll ~= 0 then frame * CFrame.Angles(0, 0, roll) else frame
end

local function smooth(x: number): number
	local c = math.clamp(x, 0, 1)
	return c * c * (3 - 2 * c)
end

-- ================================================================ Volleys

-- Where body `id` is drawn now (its chest), or nil.
local function chestOf(id: number): Vector3?
	local frame = skullFx.Bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = skullFx.Bodies.Shape(id)
	return frame.Position + UP * (if shape then shape.x else 2)
end

local function findVolley(shooter: Model, count: number, isSwarm: boolean): TVolley?
	for _, volley in volleys do
		if volley.Shooter == shooter and volley.Count == count and volley.IsSwarm == isSwarm then return volley end
	end
	return nil
end

-- A volley of `shooter`'s cast `count` begins now (`isSwarm`: a Death's Head's, from where it burst): its skulls leave
-- `mouth()` (a place and a look) after the cast's release, toward `aim`, and hunt once the server says how.
local function startVolley(
	shooter: Model,
	count: number,
	isSwarm: boolean,
	mouth: () -> (Vector3?, Vector3?),
	aim: Vector3,
	startAt: number
): TVolley
	local volley: TVolley = {
		Shooter = shooter,
		Count = count,
		IsSwarm = isSwarm,
		StartAt = startAt,
		LeaveAt = startAt + (if isSwarm then 0 else SkullTune.RELEASE),
		Mouth = mouth,
		Aim = aim,
		Skulls = {},
		Hunts = nil,
		HasLeft = false,
	}
	volleys[#volleys + 1] = volley
	return volley
end

function skullFx.Cast(shooter: Model, count: number, mouth: () -> (Vector3?, Vector3?), aim: Vector3)
	if findVolley(shooter, count, false) then return end
	startVolley(shooter, count, false, mouth, aim, os.clock())
	if skullFx.OnCast then skullFx.OnCast(mouth() or aim) end
end

-- The server's hunt for `shooter`'s cast `count` (Weapons.Skulled): each skull's bodies and beats (thousandths).
function skullFx.Hunt(shooter: Model, count: number, from: Vector3, isSwarm: boolean, hunts: { SkullStaffCore.THunt })
	local volley = findVolley(shooter, count, isSwarm)
	if not volley then
		-- Nothing drawn yet (its Shot lost, or a swarm whose head this client never drew): it starts from here.
		local at = from
		volley = startVolley(shooter, count, isSwarm, function()
			return at, nil
		end, from, os.clock() - (if isSwarm then 0 else SkullTune.RELEASE))
	end
	local planned = table.create(#hunts)
	for index, hunt in hunts do
		local beats = table.create(#hunt.Beats)
		for bite, beat in hunt.Beats do
			beats[bite] = beat / 1000
		end
		planned[index] = { Ids = hunt.Ids, Beats = beats }
	end
	volley.Hunts = planned
end

-- The skulls leave the jaws: a fan out of `at` along `look` (a cast's), or all round it (a swarm's).
local function leave(volley: TVolley, now: number)
	volley.HasLeft = true
	local at, look = volley.Mouth()
	local from = at or volley.Aim
	local count = if volley.IsSwarm then SkullTune.SWARM else SkullTune.SKULLS
	local toAim = volley.Aim - from
	local ahead = if toAim.Magnitude > 1e-3 then toAim.Unit else (look or -Vector3.zAxis)
	if look then ahead = (ahead + look).Unit end
	if not volley.IsSwarm then burst("Mouth", from, ahead) end

	for index = 1, count do
		if flying >= Tune.MOST_SKULLS then break end
		local fan: Vector3
		if volley.IsSwarm then
			local angle = (index - 1 + random:NextNumber(-0.2, 0.2)) / count * 2 * math.pi
			fan = Vector3.new(math.cos(angle), 0.75 + random:NextNumber(0, 0.3), math.sin(angle)).Unit
		else
			local share = if count > 1 then (index - 1) / (count - 1) * 2 - 1 else 0
			local yaw = math.rad(Tune.FAN_SPREAD_DEG) * share
			local flat = Vector3.new(ahead.X, 0, ahead.Z)
			flat = if flat.Magnitude > 1e-3 then flat.Unit else -Vector3.zAxis
			local turned = CFrame.Angles(0, yaw, 0):VectorToWorldSpace(flat)
			fan = (turned + UP * (Tune.FAN_RISE + ahead.Y) * (1 - math.abs(share) * 0.4)).Unit
		end
		flying += 1
		volley.Skulls[index] = {
			Rig = takeRig(false),
			Index = index,
			At = from,
			Velocity = fan * (Tune.FAN_STUDS / SkullTune.FAN_SECONDS),
			LeftAt = now,
			Fan = fan,
			FanFrom = from,
			Next = 1,
			HopFrom = from,
			HopVelocity = fan,
			HopAt = now,
			HopTo = now,
			Target = from + fan * Tune.FAN_STUDS,
			Jaw = 1,
			SnapAt = -math.huge,
			EndAt = nil,
			IsHunting = false,
			IsGrown = false,
			IsDone = false,
		}
	end
end

-- A skull's next hop begins at `now` from where it is, onto bite `bite` of its hunt (landing on its beat, or a moment
-- from now when the word came late).
local function hop(volley: TVolley, skull: TSkull, beats: { number }, now: number)
	skull.HopFrom = skull.At
	skull.HopVelocity = skull.Velocity
	skull.HopAt = now
	skull.HopTo = math.max(volley.StartAt + beats[skull.Next], now + Tune.MIN_HOP_SECONDS)
end

local function burnOut(skull: TSkull)
	skull.IsDone = true
	burst("BurnOut", skull.At, UP)
	if skullFx.OnBurnOut then skullFx.OnBurnOut(skull.At) end
	local rig = skull.Rig
	if rig then
		skull.Rig = nil
		flying -= 1
		giveRig(rig)
	end
end

-- Out of the jaws in a fan, slowing; still there with no word from the server, it drifts on and waits. Once its fan is
-- over and its hunt is known it begins its first hop (or, with nothing to hunt, one onto the aim). false once it has
-- waited too long and burnt out.
local function fanOut(volley: TVolley, skull: TSkull, hunt: SkullStaffCore.THunt?, now: number, dt: number): boolean
	local out = now - skull.LeftAt
	if out < SkullTune.FAN_SECONDS then
		local share = out / SkullTune.FAN_SECONDS
		skull.At = skull.FanFrom + skull.Fan * Tune.FAN_STUDS * (1 - (1 - share) * (1 - share))
	else
		skull.At += skull.Fan * Tune.DRIFT_SPEED * dt
	end
	skull.Jaw = math.max(1 - out / Tune.JAW_SHUT_SECONDS, Tune.JAW_FAN)
	if not hunt then
		if out <= Tune.WAIT_SECONDS then return true end
		burnOut(skull)
		return false
	end
	if out < SkullTune.FAN_SECONDS then return true end

	skull.IsHunting = true
	if #hunt.Ids > 0 then
		hop(volley, skull, hunt.Beats, now)
		return true
	end
	-- Nothing to hunt: it flies at the aim and burns out there (Next 0 marks the hop as no bite's).
	skull.Next = 0
	skull.Target = volley.Aim
	skull.HopFrom, skull.HopVelocity, skull.HopAt = skull.At, skull.Velocity, now
	skull.HopTo = now + (volley.Aim - skull.At).Magnitude / SkullTune.SPEED + Tune.MIN_HOP_SECONDS
	return true
end

-- On its hop: on a curve from where it left (as fast as it was going) onto the body it is after as drawn now, landing
-- on the bite's beat, its jaws opening as it closes. On the beat it bites and turns on the next, or its hunt is over.
-- false once it has burnt out (a hop onto the aim, at its end).
local function chase(volley: TVolley, skull: TSkull, hunt: SkullStaffCore.THunt, now: number, dt: number): boolean
	local id = if skull.Next > 0 then hunt.Ids[skull.Next] else nil
	local chest = if id then chestOf(id) else nil
	if chest then skull.Target = chest end
	local previous = skull.At
	local span = math.max(skull.HopTo - skull.HopAt, 0.05)
	local s = math.clamp((now - skull.HopAt) / span, 0, 1)
	local p0, p1 = skull.HopFrom, skull.Target
	local line = p1 - p0
	local m0 = skull.HopVelocity * span
	local m1 = (if line.Magnitude > 1e-3 then line.Unit else skull.Fan) * SkullTune.SPEED * span * 0.8
	local s2, s3 = s * s, s * s * s
	skull.At = p0 * (2 * s3 - 3 * s2 + 1) + m0 * (s3 - 2 * s2 + s) + p1 * (-2 * s3 + 3 * s2) + m1 * (s3 - s2)
	skull.Jaw = math.max(smooth((s - Tune.JAW_FROM) / (1 - Tune.JAW_FROM)), skull.Jaw * (1 - math.min(dt * 12, 1)))
	if now < skull.HopTo then return true end

	if skull.Next == 0 then
		burnOut(skull)
		return false
	end
	-- The bite: the jaws snap on it, and what it kills is thrown on along its way (the throw's middle a little behind
	-- the body).
	local way = skull.At - previous
	local along = if way.Magnitude > 1e-3 then way.Unit else skull.Fan
	burst("Bite", skull.Target, along)
	if skullFx.OnBite then skullFx.OnBite(skull.Target) end
	blasts.Add(skull.Target - along * Tune.BITE_BEHIND, Tune.BITE_THROW)
	flash(skull.Target, Tune.BITE_FLASH, Tune.BITE_FLASH_RANGE)
	skull.Jaw = 0
	skull.SnapAt = now
	skull.Next += 1
	skull.Velocity = along * SkullTune.SPEED * Tune.BITE_CARRY + UP * Tune.BITE_LIFT
	if skull.Next > #hunt.Ids then
		skull.EndAt = now + Tune.AFTER_SECONDS
	else
		hop(volley, skull, hunt.Beats, now)
	end
	return true
end

-- One skull's frame: out of the jaws, onto each body of its hunt, a moment's rise and out; then its parts laid.
local function stepSkull(volley: TVolley, skull: TSkull, now: number, dt: number)
	local hunt = if volley.Hunts then volley.Hunts[skull.Index] else nil
	local previous = skull.At
	local endAt = skull.EndAt
	if endAt then
		if now >= endAt then
			burnOut(skull)
			return
		end
		skull.Velocity = skull.Velocity:Lerp(UP * Tune.RISE_SPEED, math.min(dt * Tune.RISE_GRIP, 1))
		skull.At += skull.Velocity * dt
	elseif not skull.IsHunting then
		if not fanOut(volley, skull, hunt, now, dt) then return end
	elseif not chase(volley, skull, hunt :: SkullStaffCore.THunt, now, dt) then
		return
	end

	if dt > 0 then skull.Velocity = (skull.At - previous) / dt end
	local rig = skull.Rig
	if not rig then return end
	local snap = math.clamp((now - skull.SnapAt) / Tune.SNAP_SECONDS, 0, 1)
	local wobble = math.sin(now * Tune.WOBBLE_RATE + skull.Index * 2.1) * Tune.WOBBLE
	local frame = facing(skull.At, skull.Velocity, wobble)
	if snap < 1 then
		frame *= CFrame.Angles(Tune.SNAP_JERK * (1 - snap), 0, 0)
	end
	-- Out of the jaws small, grown to its size over its fan (its parts' Sizes written only while it grows).
	local out = (now - skull.LeftAt) / SkullTune.FAN_SECONDS
	local grow = if out < 1 then Tune.OUT_FROM + (1 - Tune.OUT_FROM) * smooth(out) else nil
	if not grow and not skull.IsGrown then
		skull.IsGrown = true
		grow = 1
	end
	pose(rig, frame, skull.Jaw, grow)
end

-- ================================================================ The Death's Head

local function findHead(shooter: Model, count: number): THead?
	for _, head in heads do
		if head.Shooter == shooter and head.Count == count then return head end
	end
	return nil
end

local function startHead(
	shooter: Model,
	count: number,
	mouth: () -> (Vector3?, Vector3?),
	isOwn: boolean,
	isClose: () -> boolean
): THead
	local at = mouth() or Vector3.zero
	local rig = takeRig(true)
	local gather: BasePart? = nil
	local emitters = {}
	local gatherTemplate = template("Gather")
	if gatherTemplate and gatherTemplate:IsA("BasePart") then
		gather = gatherTemplate:Clone()
		local made = gather :: BasePart
		made.CFrame = CFrame.new(at)
		for _, child in made:GetChildren() do
			if child:IsA("ParticleEmitter") then
				child.Rate = 0
				child.Enabled = true
				emitters[#emitters + 1] = child
			end
		end
		made.Parent = folder()
	end
	local head: THead = {
		Shooter = shooter,
		Count = count,
		IsOwn = isOwn,
		IsClose = isClose,
		StartAt = os.clock(),
		Mouth = mouth,
		Rig = rig,
		Gather = gather,
		GatherEmitters = emitters,
		Start = nil,
		Way = nil,
		Reach = 0,
		At = at,
		LetOutAt = nil,
		HasLeft = false,
		ChompedAt = -math.huge,
		IsDone = false,
	}
	heads[#heads + 1] = head
	return head
end

-- `shooter`'s Death's Head of cast `count` begins now in the staff's jaws at `mouth()`; its line comes from the server
-- (HeadLine). `isClose` says whether it is drawn from its holder's own first-person eye.
function skullFx.Head(
	shooter: Model,
	count: number,
	mouth: () -> (Vector3?, Vector3?),
	isOwn: boolean,
	isClose: () -> boolean
)
	if findHead(shooter, count) then return end
	local head = startHead(shooter, count, mouth, isOwn, isClose)
	if skullFx.OnGrow then skullFx.OnGrow(head.At) end
end

-- The server's line for `shooter`'s Death's Head of cast `count` (Weapons.DeathsHead).
function skullFx.HeadLine(
	shooter: Model,
	count: number,
	start: Vector3,
	way: Vector3,
	reach: number,
	mouth: () -> (Vector3?, Vector3?),
	isClose: () -> boolean
)
	-- Its cast never drawn here (its Shot lost): it starts now.
	local head = findHead(shooter, count) or startHead(shooter, count, mouth, false, isClose)
	head.Start, head.Way, head.Reach = start, way, reach
end

-- The bodies `shooter`'s Death's Head of cast `count` just closed on (Weapons.Chomped): its jaws snap and each is bitten.
function skullFx.Chomp(shooter: Model, count: number, ids: { number })
	local head = findHead(shooter, count)
	if head then head.ChompedAt = os.clock() end
	local first: Vector3? = nil
	for _, id in ids do
		local chest = chestOf(id)
		if not chest then continue end
		first = first or chest
		burst("Chomp", chest, UP)
		flash(chest, Tune.CHOMP_FLASH, Tune.CHOMP_FLASH_RANGE)
		if skullFx.OnHeadBlow then skullFx.OnHeadBlow(chest, false, head ~= nil and head.IsOwn) end
	end
	if first and skullFx.OnChomp then skullFx.OnChomp(first) end
end

local function dropGather(head: THead)
	local gather = head.Gather
	if not gather then return end
	head.Gather = nil
	for _, emitter in head.GatherEmitters do
		emitter.Enabled = false
	end
	task.delay(0.6, gather.Destroy, gather)
end

-- The Death's Head bursts where it is: its blow on the floor, its pieces flung off, its swarm let out.
local function burstHead(head: THead, now: number)
	head.IsDone = true
	swallows.Close(head)
	dropGather(head)
	local at = head.At
	burst("HeadBurst", at, UP)
	if skullFx.OnBurst then skullFx.OnBurst(head, at) end
	lichFx.Blow(at, Tune.BLOW_RADIUS, Tune.BLOW_CRATER, Tune.BLOW_BRICKS)
	lichFx.Bones(at, 10)
	if skullFx.OnHeadBlow then skullFx.OnHeadBlow(at, true, head.IsOwn) end

	local rig = head.Rig
	if rig then
		head.Rig = nil
		for _, emitter in rig.FlameEmitters do
			emitter.Enabled = false
		end
		if rig.Streak then rig.Streak.Enabled = false end
		rig.Light.Enabled = false
		-- Its pieces fly off and fall; the rig is kept once they are down.
		for _, part in rig.Parts do
			local out = part.Position - at
			local way = if out.Magnitude > 1e-3 then out.Unit else UP
			shards[#shards + 1] = {
				Part = part,
				Rig = rig,
				At = part.Position,
				Velocity = way * Tune.SHATTER_SPEED * random:NextNumber(0.6, 1.2)
					+ UP * Tune.SHATTER_UP * random:NextNumber(0.6, 1.2),
				Spin = Vector3.new(random:NextNumber(-9, 9), random:NextNumber(-9, 9), random:NextNumber(-9, 9)),
				Turn = part.CFrame.Rotation,
				EndAt = now + Tune.SHATTER_SECONDS * random:NextNumber(0.75, 1),
			}
		end
		if #rig.Parts > 0 then
			shardsLeft[rig] = #rig.Parts
		else
			spareHeads[#spareHeads + 1] = rig
		end
	end

	if not findVolley(head.Shooter, head.Count, true) then
		local burstAt = at
		startVolley(head.Shooter, head.Count, true, function()
			return burstAt, UP
		end, at, now)
	end
end

local function stepHead(head: THead, now: number)
	local age = now - head.StartAt
	local rig = head.Rig
	local mouthAt, look = head.Mouth()
	local release = SkullTune.HEAD_RELEASE
	local open = 1
	local grow = 1
	local frame: CFrame

	if age < release or not head.Start then
		if age > release + Tune.HEAD_WAIT then
			burstHead(head, now)
			return
		end
		-- Growing in the jaws, gaping, light drawn into it.
		local share = smooth(age / release)
		grow = Tune.GROW_FROM + (Tune.GROW_TO - Tune.GROW_FROM) * share
		local ahead = look or -Vector3.zAxis
		local size = SkullTune.HEAD_SIZE * grow
		head.At = (mouthAt or head.At) + ahead * (Tune.GROW_AHEAD + size * 0.45)
		local shiver = Vector3.new(math.sin(now * 61), math.sin(now * 47), math.sin(now * 53)) * 0.04 * share
		frame = facing(head.At + shiver, ahead, 0)
		local gather = head.Gather
		if gather then
			gather.CFrame = CFrame.new(head.At)
			for _, emitter in head.GatherEmitters do
				emitter.Rate = Tune.GATHER_FROM + (Tune.GATHER_TO - Tune.GATHER_FROM) * share
			end
		end
		if rig then rig.Light.Brightness = Tune.HEAD_LIGHT * (0.3 + 0.7 * share) end
	else
		if not head.HasLeft then
			head.HasLeft = true
			head.LetOutAt = head.At
			dropGather(head)
			burst("HeadRelease", head.At, head.Way)
			if skullFx.OnRelease then skullFx.OnRelease(head, head.At, if rig then rig.Core else nil) end
			swallows.Open(head, function(): Vector3?
				return if head.IsDone then nil else head.At
			end, Tune.SWALLOW_RADIUS)
			if skullFx.OnHeadBlow then skullFx.OnHeadBlow(head.At, false, head.IsOwn) end
		end
		local start, way = head.Start :: Vector3, head.Way :: Vector3
		local at, along = SkullStaffCore.HeadAt(start, way, head.Reach, age)
		if head.IsClose() then at = start + way * math.min(along + Tune.CLOSE_AHEAD, head.Reach) end
		local flown = age - release
		-- From where it was let out (the raised staff's jaws, studs over its line) it swoops down onto its line as it
		-- goes, and grows on to its size.
		local onto = smooth(flown / Tune.SWOOP_SECONDS)
		local letOut = head.LetOutAt or at
		local bob = UP * math.sin(flown * Tune.BOB_RATE * 2 * math.pi) * Tune.BOB
		head.At = letOut:Lerp(at, onto) + bob * onto
		grow = Tune.GROW_TO + (1 - Tune.GROW_TO) * smooth(flown / Tune.GROW_ON)
		-- Chomping as it flies, and snapped shut on each body it closes on.
		local cycle = (flown % Tune.CHOMP_EVERY) / Tune.CHOMP_EVERY
		open = if cycle < 0.7 then smooth(cycle / 0.7) else 1 - smooth((cycle - 0.7) / 0.12)
		local sinceChomp = now - head.ChompedAt
		if sinceChomp < 0.18 then open = math.min(open, smooth(sinceChomp / 0.18)) end
		local wobble = math.sin(flown * 3.1) * 0.08
		frame = facing(head.At, way, wobble) * CFrame.Angles(math.sin(flown * 5.3) * 0.06 - 0.12 * open, 0, 0)
		if along >= head.Reach then
			if rig then pose(rig, frame, 0, grow) end
			burstHead(head, now)
			return
		end
	end

	if rig then pose(rig, frame, open, if grow ~= 1 or age < release + Tune.GROW_ON + 0.05 then grow else nil) end
end

-- ================================================================ The frame

local function stepShards(now: number, dt: number)
	for index = #shards, 1, -1 do
		local shard = shards[index]
		if now >= shard.EndAt then
			shard.Part.Transparency = 1
			shards[index] = shards[#shards]
			shards[#shards] = nil
			-- Its rig is kept once its last piece is down, at its own size again.
			local rig = shard.Rig
			local left = shardsLeft[rig] - 1
			shardsLeft[rig] = if left > 0 then left else nil
			if left > 0 then continue end
			rig.Core.Size = CORE_SIZE * rig.Scale
			for pieceIndex, part in rig.Parts do
				part.Size = rig.Sizes[pieceIndex] * rig.Scale
			end
			spareHeads[#spareHeads + 1] = rig
			continue
		end
		shard.Velocity -= UP * Tune.GRAVITY * dt
		shard.At += shard.Velocity * dt
		shard.Turn = CFrame.fromAxisAngle(shard.Spin.Unit, shard.Spin.Magnitude * dt) * shard.Turn
		moveCount += 1
		moveParts[moveCount] = shard.Part
		moveFrames[moveCount] = CFrame.new(shard.At) * shard.Turn
	end
end

-- Once a frame: `dt` the place's seconds (the match's, scaled by its time scale), `timeScale` that scale.
function skullFx.Step(dt: number, timeScale: number)
	local now = os.clock()
	kitLayers.SetTimeScale(kit, timeScale)
	lichFx.Step(timeScale)
	moveCount = 0

	for index = #heads, 1, -1 do
		local head = heads[index]
		if not head.IsDone then stepHead(head, now) end
		if head.IsDone then
			heads[index] = heads[#heads]
			heads[#heads] = nil
		end
	end

	for index = #volleys, 1, -1 do
		local volley = volleys[index]
		if not volley.HasLeft and now >= volley.LeaveAt then leave(volley, now) end
		local isOver = volley.HasLeft
		for _, skull in volley.Skulls do
			if skull.IsDone then continue end
			stepSkull(volley, skull, now, dt)
			isOver = isOver and skull.IsDone
		end
		if isOver then
			volleys[index] = volleys[#volleys]
			volleys[#volleys] = nil
		end
	end

	if #shards > 0 then stepShards(now, dt) end
	stepFlashes(now)
	-- The lists keep last frame's tail past this frame's count: cut it off, so nothing is moved twice.
	for index = #moveParts, moveCount + 1, -1 do
		moveParts[index] = nil
		moveFrames[index] = nil
	end
	if moveCount > 0 then lichFx.Root():BulkMoveTo(moveParts, moveFrames, Enum.BulkMoveMode.FireCFrameChanged) end
	kitLayers.EndFrame(kit)
end

-- Every skull and Death's Head of `shooter` put away at once (its holder gone).
function skullFx.Drop(shooter: Model)
	for _, volley in volleys do
		if volley.Shooter ~= shooter then continue end
		volley.HasLeft = true
		for _, skull in volley.Skulls do
			if not skull.IsDone then burnOut(skull) end
		end
	end
	for _, head in heads do
		if head.Shooter == shooter and not head.IsDone then
			head.IsDone = true
			if skullFx.OnHeadGone then skullFx.OnHeadGone(head) end
			swallows.Close(head)
			dropGather(head)
			if head.Rig then
				giveRig(head.Rig)
				head.Rig = nil
			end
		end
	end
end

-- The held staff's box of `Held` emitters, fed by its controller (Feed).
function skullFx.HeldTemplate(): Instance?
	return template("Held")
end

-- `rate` a second of `emitter` over a frame of `dt` seconds, `owed` carrying what was short of a whole particle.
function skullFx.Feed(emitter: ParticleEmitter?, rate: number, dt: number, owed: number, at: Vector3): number
	if not emitter or rate <= 0 then return 0 end
	local total = owed + rate * dt
	local count = math.floor(total)
	if count > 0 then fxBudget.Emit(emitter, count, at) end
	return total - count
end

-- A body gone down a Death's Head's throat: a flash in its jaws and its soul let out.
swallows.OnGulp = function(at: Vector3)
	burst("Gulp", at, UP)
	if skullFx.OnGulp then skullFx.OnGulp(at) end
end

return skullFx
