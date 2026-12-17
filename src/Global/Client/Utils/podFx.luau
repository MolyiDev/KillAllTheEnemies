-- The Mandrake's Spitter Pods as every client sees them (PlanAbilities.md, Mandrake; Animations.md section 49):
-- each is a copy of ReplicatedStorage.Models.Bog.Pod<level>, one skinned mesh on 7 bones and one more for each mouth
-- it has grown beside its head (Side_L, Side_R: every mouth turns to a body of its own and throws its own thorn), its
-- clips its Animator's (BogCore.CLIPS). Its seed is thrown from its Mandrake's hand and goes in point first; the floor breaks, the bud
-- pushes up out of it (its Root bone raised) and bursts open into the pod, snapping at the air (Sprout); it sways
-- (Idle), turns its stalk to what it spits at FIRST (its Stalk1 bone's rest frame turned, timed as the server times its
-- thorns: BogCore.TurnSeconds) and only then thrusts to spit (Spit, the thorns leaving from inside its mouth on the
-- clip's Fire), flinches when bitten (Hurt) going browner the less health it has, bursts up a size when fed, and
-- withers back into the floor (Wither, its Root sunk after). Overgrown (its owner's ultimate) it stands as its
-- overgrown copy (Pod<level>Overgrown: fiery, gold sap, 1.2 times its size), its thorns gold. The ultimate's Giant Pod
-- (level 5) is a model of its own (Models.Bog.Giant, 21 bones): the floor rumbles, it erupts roaring and slams its head
-- down (GiantErupt), spits big gold thorns from its mouth, its buds take turns to fill a ball of sap and throw it
-- (GiantLobL / GiantLobR over the rest), and it collapses into the floor (GiantCollapse).
-- Every beat is timed on the receiver's own clock from the moment it hears, as the server times the blow. Effects are
-- bogFx's; sounds and shakes are whoever sets the hooks.
--
-- BUILT FOR MANY (a player stands a dozen): a rig done with is parked far away and reused, never destroyed while its
-- kind's pool has room (destroying a skinned mesh or parenting a new one rebuilds the crowd's FastCluster:
-- performance/17); an overgrown look is another parked rig swapped in, never a Size, colour-map or glow write; only the
-- nearest pods within reach of the camera play clips (scaled by the graphics level), the rest stand in their rest
-- pose and spit with no clip; the one write on a standing pod's look is its SurfaceAppearance's Color (free: VFX.md
-- 76), its wear. Bones only are written each frame.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local bogFx = require(script.Parent.bogFx)
local inertialBlend = require(script.Parent.inertialBlend)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local podFx = {}

-- Called with a sound's name and where it plays (AbilityController's Cues), and for a shake of the view at a point.
podFx.OnCue = nil :: ((name: string, at: Vector3) -> ())?
podFx.OnShake = nil :: ((at: Vector3, strength: number, seconds: number) -> ())?
-- Where body `id` is drawn and how high its chest is (the place's bodies), and where a character's throwing hand is.
podFx.BodyChest = nil :: ((id: number) -> Vector3?)?
podFx.CharacterHand = nil :: ((id: number) -> Vector3?)?
-- The graphics level's scale (GraphicsQualityController.Scale), set by whoever steps this: what it animates.
podFx.Scale = 1
-- The pod's clips by name when a preview holds them (registered sequences); nil for the uploaded ones (BogCore.CLIPS).
podFx.Clips = nil :: { [string]: Animation }?

local UP = Vector3.yAxis
local BEATS = BogCore.BEATS
local LENGTHS = BogCore.LENGTHS
local PodTune = BogCore.Pod
local GIANT = BogCore.Giant
local PARKED = CFrame.new(0, -4000, 0)
local WHITE = Color3.new(1, 1, 1)

local Tune = table.freeze({
	BLEND = 0.12,
	ONE_SHOT_BLEND = 0.08,
	-- Pods that play clips: within ANIMATE_RANGE studs of the camera and the nearest ANIMATED of those (both times the
	-- graphics scale), looked over every SORT_EVERY seconds. The giant always plays its clips.
	ANIMATE_RANGE = 150,
	ANIMATED = 28,
	SORT_EVERY = 0.25,
	-- Parked rigs a kind keeps (each holds a mesh in the cluster: past this a rig done with is destroyed).
	PARK = 14,
	-- The bud starts this far under its own top below the floor; the Sprout clip starts RISE_LEAD into the rise.
	UNDER = 0.35,
	RISE_LEAD = 0.5,
	-- Fed, or overgrown: the new rig's Sprout from GROW_FROM (its stretches already out: it rears and snaps).
	GROW_FROM = 0.4,
	-- A bite's flinch at most every HURT_GAP seconds; its wear browns it down to WORN at no health.
	HURT_GAP = 0.45,
	WORN = Color3.fromRGB(150, 118, 92),
	-- Withering: the Root sinks from SINK_AT into the clip for SINK seconds; a pod with no clip sinks at once.
	SINK_AT = 0.55,
	SINK = 0.7,
	-- The giant collapses: its Root sinks from GIANT_SINK_AT for GIANT_SINK seconds; it rumbles a crack every
	-- RUMBLE_EVERY before it erupts, RUMBLE_OUT studs round its spot.
	GIANT_SINK_AT = 0.5,
	GIANT_SINK = 0.9,
	RUMBLE_EVERY = 0.08,
	RUMBLE_OUT = 5,
	-- Overgrown: its Idle this much quicker (the giant's has its own tempo); motes thrown off it (and the giant) every
	-- OVERGROWN_EVERY seconds.
	OVERGROWN_SPEED = 1.7,
	OVERGROWN_EVERY = 0.3,
	-- What its bursts throw.
	DIRT = {
		Core = NumberRange.new(1, 1),
		Clods = NumberRange.new(8, 12),
		Grit = NumberRange.new(6, 10),
		Dust = NumberRange.new(3, 5),
		Leaves = NumberRange.new(3, 5),
		Sap = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
	},
	-- A side mouth whipping up out of the pod as it bursts open, and the sap it coughs.
	POP = {
		Core = NumberRange.new(1, 1),
		Leaves = NumberRange.new(3, 5),
		Petals = NumberRange.new(3, 5),
		Glints = NumberRange.new(3, 5),
	},
	SPROUT = {
		Core = NumberRange.new(1, 1),
		Leaves = NumberRange.new(8, 12),
		Petals = NumberRange.new(4, 6),
		Glints = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 4),
		Puff = NumberRange.new(2, 3),
	},
	-- Along the thorns' way out of the mouth: a blink, the sap's spray, a drop or two, mist.
	SPIT = {
		Core = NumberRange.new(1, 1),
		Spray = NumberRange.new(3, 5),
		Drops = NumberRange.new(0, 1),
		Mist = NumberRange.new(1, 2),
	},
	-- A side mouth's: the same, less of it.
	SIDE_SPIT = {
		Core = NumberRange.new(1, 1),
		Spray = NumberRange.new(2, 3),
	},
	HURT = {
		Core = NumberRange.new(1, 1),
		Leaves = NumberRange.new(4, 6),
		Drops = NumberRange.new(2, 4),
		Dust = NumberRange.new(1, 2),
	},
	WITHER = {
		Leaves = NumberRange.new(8, 12),
		Petals = NumberRange.new(3, 5),
		Dust = NumberRange.new(4, 6),
		Sap = NumberRange.new(4, 6),
	},
	GROW = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		Motes = NumberRange.new(14, 20),
		Leaves = NumberRange.new(10, 14),
		Glints = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
	},
	MEND = { Core = NumberRange.new(1, 1), Motes = NumberRange.new(10, 14), Glints = NumberRange.new(6, 9) },
	OVERGROWN = { Motes = NumberRange.new(1, 2), Leaves = NumberRange.new(0, 1) },
	CRACK = { Dust = NumberRange.new(1, 2), Grit = NumberRange.new(2, 4), Sap = NumberRange.new(1, 2) },
	ROOT_BURST = { Clods = NumberRange.new(6, 9), Dust = NumberRange.new(1, 2), Splinters = NumberRange.new(3, 5) },
	ROAR = {
		Breath = NumberRange.new(6, 9),
		Leaves = NumberRange.new(10, 14),
		Petals = NumberRange.new(8, 12),
		Motes = NumberRange.new(12, 16),
	},
	JUNGLE = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(6, 8),
		Leaves = NumberRange.new(16, 22),
		Small = NumberRange.new(14, 20),
		Petals = NumberRange.new(8, 12),
		Motes = NumberRange.new(10, 14),
		Puff = NumberRange.new(4, 6),
	},
	POOL = {
		Swamp = NumberRange.new(1, 1),
		Rim = NumberRange.new(1, 1),
		Bubbles = NumberRange.new(5, 8),
		Mist = NumberRange.new(1, 2),
	},
	-- A thorn leaves from inside a mouth, a level at a time (SpitterPod/pixel/anim/clips.json): the head's behind its
	-- teeth in its Head bone (the giant's: BogCore.Giant.MOUTH_IN_HEAD), the left side mouth's ball of sap in its
	-- Side_L bone and, for a pod playing no clip, in the pod's own space (the right's are the left's mirrored).
	HEAD_MOUTH = {
		Vector3.new(0, 0.04, 0.88),
		Vector3.new(0, 0.06, 1.16),
		Vector3.new(0, 0.07, 1.49),
		Vector3.new(0, 0.09, 1.92),
	},
	SIDE_MOUTH = {
		Vector3.zero,
		Vector3.new(1.13, 1.18, 0.4),
		Vector3.new(1.34, 1.45, 0.56),
		Vector3.new(1.57, 1.75, 0.74),
	},
	SIDE_MOUTH_REST = {
		Vector3.zero,
		Vector3.new(1.22, 2.99, 0.14),
		Vector3.new(1.45, 3.55, 0.26),
		Vector3.new(1.69, 4.13, 0.4),
	},
	-- A side mouth turns on its neck to its own body, at most this far out from the head's way and in across it
	-- (radians: past it its petals go into the stalk), over at least SIDE_TURN seconds.
	SIDE_OUT = 0.6,
	SIDE_IN = 0.3,
	SIDE_TURN = 0.12,
	-- Thorns out of one mouth together leave this far apart across it (times the pod's size); the giant's leave
	-- VOLLEY_GAP seconds apart; a chest this high when it is unknown.
	TWIN = 0.3,
	VOLLEY_GAP = 0.03,
	-- A thorn that leaves late flies quicker to land when the server deals it, never in less than this.
	LEAST_FLIGHT = 0.05,
	CHEST = 2.5,
	-- A glob climbs this high over its way at its middle. A bud's ball full and not thrown yet waits LOB_HOLD seconds
	-- for the server's word, then runs out of the bud; a word that comes with no ball filling for it is thrown at once
	-- from the next bud, its clip from LOB_LATE before its throw.
	GLOB_ARC = 9,
	LOB_HOLD = 0.45,
	LOB_LATE = 0.12,
	GLOB_HIT = {
		Core = NumberRange.new(1, 1),
		Slit = NumberRange.new(3, 4),
		DarkSlit = NumberRange.new(2, 3),
		Afterglow = NumberRange.new(1, 1),
		Crown = NumberRange.new(14, 18),
		Drops = NumberRange.new(10, 14),
		Petals = NumberRange.new(6, 9),
		Leaves = NumberRange.new(4, 6),
		Shell = NumberRange.new(12, 16),
		ShellShade = NumberRange.new(4, 6),
		Mist = NumberRange.new(4, 6),
	},
	SLAM = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(7, 9),
		DarkBars = NumberRange.new(4, 6),
		Afterglow = NumberRange.new(1, 1),
		Leaves = NumberRange.new(18, 24),
		Petals = NumberRange.new(12, 16),
		Spray = NumberRange.new(14, 18),
		Shell = NumberRange.new(14, 18),
		Dust = NumberRange.new(5, 7),
	},
})

type TPhase = "Seed" | "Rise" | "Stand" | "Wither"

-- A rig: a copy of a kind's pod (a level, its overgrown look, or the giant), its bones' rest frames, its clips.
type TRig = {
	Key: string,
	Level: number,
	Size: number,
	Model: Model,
	Mesh: MeshPart,
	Root: Bone,
	Stalk: Bone,
	Head: Bone,
	-- The giant's buds' bones (Vine_L2, Vine_R2), whose balls of sap its lobs throw.
	Buds: { Bone },
	-- The side mouths it has: left, right.
	Sides: { Bone },
	RootRest: CFrame,
	StalkRest: CFrame,
	SideRests: { CFrame },
	Animator: Animator?,
	Tracks: { [string]: AnimationTrack },
	Blend: inertialBlend.TInertialBlend,
	Surface: SurfaceAppearance?,
	Idle: AnimationTrack?,
	Sprout: AnimationTrack?,
	Tint: Color3,
}

type TPod = {
	Id: number,
	OwnerId: number,
	Level: number,
	IsGiant: boolean,
	-- The giant drawn this many times its size (a shop show's case, under its ceiling); 1 for every other.
	Size: number,
	At: Vector3,
	Yaw: number,
	Base: CFrame,
	Rig: TRig?,
	Phase: TPhase,
	-- os.clock it lands (the seed goes in, or the giant erupts) and its phase began.
	LandsAt: number,
	PhaseAt: number,
	-- Its stalk's turn off the way it faces: where its last turn left from and goes, when it began and how long it takes
	-- (os.clock): the server's thorns wait for the same turn.
	TurnFrom: number,
	TurnTo: number,
	TurnAt: number,
	TurnSeconds: number,
	Aim: number,
	-- Each side mouth's turn off the stalk's way (left, right): where its last turn left from and goes, what its rig was
	-- last given, and when they turned and how long it takes (os.clock).
	SideFrom: { number },
	SideTo: { number },
	LaidSide: { number },
	SideAt: number,
	SideSeconds: number,
	-- The level it has just been fed to, while it bursts up into it, and how many of its side mouths have popped.
	GrownTo: number?,
	Pops: number,
	-- Whether what bursts up is a standing pod's next rig, not a seed's bud.
	IsSwapped: boolean,
	-- Its health's share (1 whole), and when it last flinched.
	Worn: number,
	HurtAt: number,
	IsAnimated: boolean,
	-- Its Root's sink under the floor (studs), and what its rig was last given of it and of its aim.
	Sunk: number,
	LaidSunk: number,
	LaidAim: number,
	-- Overgrown until (os.clock), whether its overgrown rig stands, when it next throws motes.
	OvergrownUntil: number,
	IsOvergrownDrawn: boolean,
	OvergrownAt: number,
	-- The beats already thrown of its rise: the Sprout's snap, or the giant's roar and slam; its last rumble.
	Beats: number,
	RumbleAt: number,
	-- The giant's lobs: when the next is due to be thrown (os.clock, the server's timing), which bud fills next (1
	-- left, 2 right), and the balls filling or full.
	NextLobAt: number,
	NextBud: number,
	Lobs: { TLob },
}

-- A giant's bud filling a ball of sap: its side, when it is due to be thrown, and once the server's word has come
-- where it lands and when.
type TLob = { Bud: number, ThrowAt: number, Target: Vector3?, LandsAt: number }

-- What one mouth of a volley throws: the mouth (0 the head, 1 the left side's, 2 the right's) and a body a thorn.
type TShot = { Mouth: number, BodyIds: { number } }

-- A volley heard and not yet spat: its pod, what each mouth throws (the head first), the first body's chest as heard,
-- when its clip plays and its head's thorns leave (os.clock), whether the clip has played, how many mouths have thrown.
type TVolley = {
	Pod: TPod,
	Shots: { TShot },
	First: Vector3?,
	ClipAt: number,
	FireAt: number,
	IsClipped: boolean,
	Fired: number,
}

local pods: { [number]: TPod } = {}
local volleys: { TVolley } = {}
-- Owners whose Overgrowth lasts, until when (os.clock): their new pods come up overgrown.
local overgrownOwners: { [number]: number? } = {}
local parked: { [string]: { TRig } } = {}
local clips: { [string]: Animation } = {}
local sortAt = 0
local lastScale = 1
local order: { TPod } = {}
local random = Random.new()

-- ================================================================ Rigs

local function clipOf(name: string): Animation?
	local held = podFx.Clips
	if held then return held[name] end
	local found = clips[name]
	if found then return found end
	local id = BogCore.CLIPS[name]
	if not id or id == 0 then return nil end
	local made = Instance.new("Animation")
	made.AnimationId = `rbxassetid://{id}`
	clips[name] = made
	return made
end

-- The rig a pod stands as: its level's, its level's overgrown, or the giant.
local function keyOf(pod: TPod): string
	if pod.IsGiant then return if pod.Size == 1 then "Giant" else `Giant@{pod.Size}` end
	return if pod.IsOvergrownDrawn then `{pod.Level}o` else tostring(pod.Level)
end

local function source(key: string): Model?
	local isGiant = string.sub(key, 1, 5) == "Giant"
	local name = if isGiant
		then "Giant"
		elseif string.sub(key, -1) == "o" then `Pod{string.sub(key, 1, -2)}Overgrown`
		else `Pod{key}`
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Bog") else nil
	local found = if folder then folder:FindFirstChild(name) else nil
	return if found and found:IsA("Model") then found else nil
end

local function trackOf(rig: TRig, name: string): AnimationTrack?
	local found = rig.Tracks[name]
	if found then return found end
	local animator, clip = rig.Animator, clipOf(name)
	if not animator or not clip then return nil end
	local track = animator:LoadAnimation(clip)
	-- a lob keys its vine alone, over the spits and hurts that key every bone (at their rest there)
	track.Priority = if name == "Idle" or name == "GiantIdle"
		then Enum.AnimationPriority.Idle
		elseif string.sub(name, 1, 8) == "GiantLob" then Enum.AnimationPriority.Action4
		else Enum.AnimationPriority.Action
	rig.Tracks[name] = track
	return track
end

local function newRig(key: string): TRig?
	local template = source(key)
	if not template then return nil end
	local model = template:Clone()
	local isGiant = string.sub(key, 1, 5) == "Giant"
	local level = if isGiant then GIANT.LEVEL else tonumber(string.sub(key, 1, 1)) or 1
	local size = if string.sub(key, -1) == "o"
		then PodTune.OVERGROWN_SIZE
		elseif isGiant then tonumber(string.sub(key, 7)) or 1
		else 1
	-- grown once as it is made, never again (its bones grow with it): a Size write in the scene rebuilds the cluster
	if size ~= 1 then model:ScaleTo(size) end
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart?
	local root = if mesh then mesh:FindFirstChild("Root") else nil
	local stalk = if root then root:FindFirstChild("Stalk1") else nil
	local head = if mesh then mesh:FindFirstChild("Head", true) else nil
	if
		not mesh
		or not root
		or not root:IsA("Bone")
		or not stalk
		or not stalk:IsA("Bone")
		or not head
		or not head:IsA("Bone")
	then
		model:Destroy()
		return nil
	end
	local joints = {}
	for _, descendant in mesh:GetDescendants() do
		if descendant:IsA("Bone") and descendant ~= root then joints[#joints + 1] = descendant end
	end
	local buds = {}
	for index, name in { "Vine_L2", "Vine_R2" } do
		local bud = mesh:FindFirstChild(name, true)
		if bud and bud:IsA("Bone") then buds[index] = bud end
	end
	local sides, sideRests = {}, {}
	for index, name in { "Side_L", "Side_R" } do
		local side = mesh:FindFirstChild(name, true)
		if side and side:IsA("Bone") then
			sides[index] = side
			sideRests[index] = side.CFrame
		end
	end
	local rig: TRig = {
		Key = key,
		Level = level,
		Size = size,
		Model = model,
		Mesh = mesh,
		Root = root,
		Stalk = stalk,
		Head = head,
		Buds = buds,
		Sides = sides,
		RootRest = root.CFrame,
		StalkRest = stalk.CFrame,
		SideRests = sideRests,
		Animator = model:FindFirstChildWhichIsA("Animator", true),
		Tracks = {},
		Blend = inertialBlend.new(joints, false),
		Surface = mesh:FindFirstChildWhichIsA("SurfaceAppearance"),
		Idle = nil,
		Sprout = nil,
		Tint = WHITE,
	}
	model:PivotTo(PARKED)
	model.Parent = bogFx.Folder()
	-- Every clip is asked for as it comes into the world: one first loaded as it is played is still being fetched.
	local names = if isGiant
		then { "GiantErupt", "GiantCollapse", "GiantIdle", "GiantSpit", "GiantHurt", "GiantLobL", "GiantLobR" }
		else { `Sprout{level}`, `Wither{level}`, "Idle", "Spit", "Hurt" }
	for _, name in names do
		trackOf(rig, name)
	end
	return rig
end

local function takeRig(key: string): TRig?
	local pool = parked[key]
	return (if pool then table.remove(pool) else nil) or newRig(key)
end

-- A rig done with: every clip stopped at once, its bones at rest and its look whole, parked far off for the next pod
-- of its kind (or destroyed past PARK).
local function retire(rig: TRig)
	rig.Blend:Cancel()
	for _, track in rig.Tracks do
		if track.IsPlaying then track:Stop(0) end
	end
	rig.Idle = nil
	rig.Sprout = nil
	rig.Root.CFrame = rig.RootRest
	rig.Stalk.CFrame = rig.StalkRest
	for index, side in rig.Sides do
		side.CFrame = rig.SideRests[index]
	end
	if rig.Tint ~= WHITE and rig.Surface then
		rig.Surface.Color = WHITE
		rig.Tint = WHITE
	end
	local pool = parked[rig.Key]
	if not pool then
		pool = {}
		parked[rig.Key] = pool
	end
	if #pool >= Tune.PARK then
		rig.Model:Destroy()
		return
	end
	rig.Model:PivotTo(PARKED)
	pool[#pool + 1] = rig
end

-- The clip `name` is on `pod`: the giant's are its own (GiantSpit for Spit).
local function clipName(pod: TPod, name: string): string
	return if pod.IsGiant then `Giant{name}` else name
end

-- Clip `name` played once on `pod`'s rig over what it shows, blended in and out of it.
local function oneShot(pod: TPod, name: string): AnimationTrack?
	local rig = pod.Rig
	if not rig or not pod.IsAnimated then return nil end
	local track = trackOf(rig, clipName(pod, name))
	if not track then return nil end
	track.Looped = false
	rig.Blend:PlayOneShot(track, Tune.ONE_SHOT_BLEND)
	track:AdjustSpeed(lastScale)
	return track
end

local function idleSpeed(pod: TPod): number
	return lastScale * (if pod.IsOvergrownDrawn then Tune.OVERGROWN_SPEED else 1)
end

-- Its Idle looped under everything, or stopped.
local function setIdle(pod: TPod, isOn: boolean)
	local rig = pod.Rig
	if not rig then return end
	if isOn and not rig.Idle then
		local track = trackOf(rig, clipName(pod, "Idle"))
		if not track then return end
		track.Looped = true
		rig.Blend:Start(Tune.BLEND)
		track:Play(0, 1, idleSpeed(pod))
		-- each its own phase, so a garden does not sway as one
		track.TimePosition = random:NextNumber(0, LENGTHS.Idle)
		rig.Blend:Run()
		rig.Idle = track
	elseif not isOn and rig.Idle then
		rig.Blend:Start(Tune.BLEND)
		rig.Idle:Stop(0)
		rig.Blend:Run()
		rig.Idle = nil
	end
end

-- ================================================================ Where it is

local function cue(name: string, at: Vector3)
	local hook = podFx.OnCue
	if hook then hook(name, at) end
end

local function shake(at: Vector3, strength: number, seconds: number)
	local hook = podFx.OnShake
	if hook then hook(at, strength, seconds) end
end

-- How far along a turn begun at `from` and `span` seconds long is at `now`, eased.
local function turned(from: number, span: number, now: number): number
	if span <= 0 then return 1 end
	local share = math.clamp((now - from) / span, 0, 1)
	return share * share * (3 - 2 * share)
end

-- The stalk's turn at os.clock `now`: eased along its last turn.
local function aimAt(pod: TPod, now: number): number
	return pod.TurnFrom + BogCore.Wrap(pod.TurnTo - pod.TurnFrom) * turned(pod.TurnAt, pod.TurnSeconds, now)
end

-- Side mouth `index`'s turn off the stalk's way at `now`.
local function sideAimAt(pod: TPod, index: number, now: number): number
	local from = pod.SideFrom[index]
	return from + (pod.SideTo[index] - from) * turned(pod.SideAt, pod.SideSeconds, now)
end

-- The rig's root, stalk and side mouths written: its Root sunk `pod.Sunk` under the floor, the others turned by their
-- aims. Each written only when it has moved (an engine call a write).
local function lay(pod: TPod)
	local rig = pod.Rig
	if not rig then return end
	if pod.Sunk ~= pod.LaidSunk then
		pod.LaidSunk = pod.Sunk
		rig.Root.CFrame = rig.RootRest * CFrame.new(0, -pod.Sunk, 0)
	end
	if pod.Aim ~= pod.LaidAim then
		pod.LaidAim = pod.Aim
		rig.Stalk.CFrame = rig.StalkRest * CFrame.Angles(0, pod.Aim, 0)
	end
	local now = os.clock()
	for index, side in rig.Sides do
		local aim = sideAimAt(pod, index, now)
		if aim == pod.LaidSide[index] then continue end
		pod.LaidSide[index] = aim
		side.CFrame = rig.SideRests[index] * CFrame.Angles(0, aim, 0)
	end
end

-- Everything of `pod`'s rig to be written again (a new rig stands at its rest).
local function unlay(pod: TPod)
	pod.LaidSunk, pod.LaidAim = math.huge, math.huge
	pod.LaidSide[1], pod.LaidSide[2] = math.huge, math.huge
end

-- `offset`, a point of the left side mouth's, for side `index` (1 left, 2 right).
local function mirrored(offset: Vector3, index: number): Vector3
	return if index == 1 then offset else Vector3.new(-offset.X, offset.Y, offset.Z)
end

-- Where `pod`'s thorns leave from as drawn, and the way that mouth looks: inside its head's mouth (its bone with the
-- clip on it), or side mouth `side`'s (1 left, 2 right).
local function mouthOf(pod: TPod, side: number?): (Vector3, Vector3)
	local rig = pod.Rig
	local size = if rig then rig.Size else 1
	if rig and side and side > 0 then
		local bone = rig.Sides[side]
		if bone and pod.IsAnimated then
			local frame = bone.TransformedWorldCFrame
			return frame * (mirrored(Tune.SIDE_MOUTH[pod.Level], side) * size), frame:VectorToWorldSpace(Vector3.zAxis)
		elseif bone then
			local stood = pod.Base * CFrame.Angles(0, pod.Aim, 0)
			return stood * (mirrored(Tune.SIDE_MOUTH_REST[pod.Level], side) * size), stood.ZVector
		end
	end
	if rig and pod.IsAnimated then
		-- the bone is unturned at rest, so its +Z is the head's front and its offsets are the generator's
		local frame = rig.Head.TransformedWorldCFrame
		local inside = if pod.IsGiant then GIANT.MOUTH_IN_HEAD * size else Tune.HEAD_MOUTH[pod.Level] * size
		return frame * inside, frame:VectorToWorldSpace(Vector3.zAxis)
	end
	local stood = pod.Base * CFrame.Angles(0, pod.Aim, 0)
	return stood * (BogCore.MouthOf(pod.Level) * size), stood.ZVector
end

-- The middle of `pod`'s head as it stands.
local function headOf(pod: TPod): Vector3
	if pod.IsGiant then return pod.At + UP * GIANT.MOUTH.Y * pod.Size end
	return pod.At + UP * BogCore.MOUTH[pod.Level].Y * (if pod.IsOvergrownDrawn then PodTune.OVERGROWN_SIZE else 1)
end

-- The pod `id`'s head, as drawn (for the kinds' own effects), if it stands.
function podFx.HeadOf(id: number): Vector3?
	local pod = pods[id]
	return if pod and pod.Phase ~= "Seed" then headOf(pod) else nil
end

-- Where a ray from `origin` along unit `direction` within `length` meets a standing pod of `ownerId`'s (any pod with
-- nil) that can still grow, a hair short of it: a round column round its bulb up to its head. Pods are in no aim's way
-- (they are not the arena's), so a Spitter Pod aimed at one asks here and sends the point on it.
function podFx.Hit(origin: Vector3, direction: Vector3, length: number, ownerId: number?): Vector3?
	local best = length
	for _, pod in pods do
		if pod.IsGiant or pod.Phase ~= "Stand" or (ownerId and pod.OwnerId ~= ownerId) then continue end
		if not BogCore.UpgradeCost(pod.Level) then continue end
		local radius = PodTune.HALF + 0.4 + BogCore.LEVELS[pod.Level].Reach * 0.02
		local top = BogCore.GROWN_TOP[pod.Level]
		local ox, oz = origin.X - pod.At.X, origin.Z - pod.At.Z
		local a = direction.X * direction.X + direction.Z * direction.Z
		local b = 2 * (ox * direction.X + oz * direction.Z)
		local c = ox * ox + oz * oz - radius * radius
		local enter
		if c <= 0 then
			enter = 0
		elseif a > 1e-9 then
			local disc = b * b - 4 * a * c
			if disc < 0 then continue end
			enter = (-b - math.sqrt(disc)) / (2 * a)
		else
			continue
		end
		if enter < 0 or enter >= best then continue end
		local y = origin.Y + direction.Y * enter - pod.At.Y
		if y < -0.5 or y > top then continue end
		best = enter
	end

	if best >= length then return nil end
	return origin + direction * math.max(best - 0.05, 0)
end

-- The level of the pod `point` is on (podFx.Hit's), if any.
function podFx.LevelAt(point: Vector3): number?
	for _, pod in pods do
		if pod.IsGiant or pod.Phase ~= "Stand" then continue end
		local dx, dz = point.X - pod.At.X, point.Z - pod.At.Z
		local reach = PodTune.HALF + 0.6
		if dx * dx + dz * dz <= reach * reach then return pod.Level end
	end
	return nil
end

-- Every pod `ownerId` sprouts for `seconds` more comes up overgrown too (their Overgrowth); 0 ends it.
function podFx.OvergrowOwner(ownerId: number, seconds: number)
	overgrownOwners[ownerId] = if seconds > 0 then os.clock() + seconds else nil
end

-- Every pod of `ownerId`'s, by id (not the giant), into `out` (cleared).
function podFx.Of(ownerId: number, out: { number }): { number }
	table.clear(out)
	for id, pod in pods do
		if pod.OwnerId == ownerId and not pod.IsGiant then out[#out + 1] = id end
	end
	return out
end

-- ================================================================ What the server says

-- Pod `id` of `ownerId`'s: its seed thrown from its owner's hand to `at` (its bulb's foot), landing `seconds` from now,
-- and sprouting there at `level` facing `yaw`; at BogCore.Giant.LEVEL the giant, erupting there `seconds` from now,
-- drawn `size` times its size (a shop show's case; the game's is whole).
function podFx.Sprout(
	id: number,
	ownerId: number,
	at: Vector3,
	yaw: number,
	level: number,
	seconds: number,
	size: number?
)
	podFx.Remove(id)
	local now = os.clock()
	local isGiant = level == GIANT.LEVEL
	local overgrownUntil = overgrownOwners[ownerId] or 0
	local pod: TPod = {
		Id = id,
		OwnerId = ownerId,
		Level = level,
		IsGiant = isGiant,
		Size = if isGiant then size or 1 else 1,
		At = at,
		Yaw = yaw,
		Base = CFrame.new(at) * CFrame.Angles(0, yaw, 0),
		Rig = nil,
		Phase = "Seed",
		LandsAt = now + seconds,
		PhaseAt = now,
		TurnFrom = 0,
		TurnTo = 0,
		TurnAt = 0,
		TurnSeconds = 0,
		Aim = 0,
		SideFrom = { 0, 0 },
		SideTo = { 0, 0 },
		LaidSide = { math.huge, math.huge },
		SideAt = 0,
		SideSeconds = 0,
		GrownTo = nil,
		Pops = 0,
		IsSwapped = false,
		Worn = 1,
		HurtAt = -math.huge,
		IsAnimated = true,
		Sunk = if isGiant
			then (GIANT.BURIED_TOP + 1) * (size or 1)
			else BogCore.BUD_TOP[level] * (if overgrownUntil > now then PodTune.OVERGROWN_SIZE else 1) + Tune.UNDER,
		LaidSunk = math.huge,
		LaidAim = math.huge,
		OvergrownUntil = overgrownUntil,
		IsOvergrownDrawn = not isGiant and overgrownUntil > now,
		OvergrownAt = 0,
		Beats = 0,
		RumbleAt = 0,
		NextLobAt = now + seconds + GIANT.READY + GIANT.GLOB_EVERY * 0.5,
		NextBud = 1,
		Lobs = {},
	}
	pods[id] = pod

	if isGiant then
		local floor = bogFx.Floor(at)
		for index = 1, 10 do
			local turn = index / 10 * 2 * math.pi + random:NextNumber(-0.2, 0.2)
			local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
			bogFx.Slab(floor + out * Tune.RUMBLE_OUT * random:NextNumber(0.7, 1.1), out, index * 0.03, seconds + 1.2)
		end
		cue("GiantRumble", floor)
		return
	end
	local handOf = podFx.CharacterHand
	local from: Vector3 = (if handOf then handOf(ownerId) else nil) or (at + UP * 18)
	local floor = bogFx.Floor(at)
	cue("PodThrow", from)
	if seconds > 0.04 then
		local arc = math.max((floor - from).Magnitude * PodTune.ARC, 1)
		bogFx.Seed(from, floor + UP * 0.25, seconds, arc, nil)
	end
end

local function startClip(pod: TPod, name: string, from: number)
	local rig = pod.Rig
	if not rig or not pod.IsAnimated then return end
	local track = trackOf(rig, name)
	if not track then return end
	track.Looped = false
	rig.Blend:Start(0)
	track:Play(0, 1, lastScale)
	track.TimePosition = from
	rig.Blend:Run()
	rig.Sprout = track
end

-- The seed is in (the floor breaks round it and the bud comes up out of it), or the giant erupts.
local function land(pod: TPod)
	pod.Phase = "Rise"
	pod.PhaseAt = os.clock()
	pod.Beats = 0
	local rig = takeRig(keyOf(pod))
	pod.Rig = rig
	unlay(pod)
	if rig then
		rig.Model:PivotTo(pod.Base)
		lay(pod)
	end
	local floor = bogFx.Floor(pod.At)
	if pod.IsGiant then
		startClip(pod, "GiantErupt", 0)
		bogFx.Burst("Dirt", Tune.DIRT, floor, UP, 3)
		bogFx.Crater(floor, 7, 2.2)
		bogFx.Bricks(floor, 16)
		bogFx.Flash(floor, 1.4, bogFx.HOT, 0.6)
		for index = 1, 8 do
			local turn = index / 8 * 2 * math.pi
			local spot = floor + Vector3.new(math.cos(turn), 0, math.sin(turn)) * Tune.RUMBLE_OUT
			bogFx.Later("RootBurst", Tune.ROOT_BURST, spot, UP, 1.5, index * 0.02)
		end
		cue("GiantErupt", floor)
		shake(floor, 0.7, 0.45)
		return
	end
	local size = 0.6 + pod.Level * 0.12
	bogFx.Burst("Dirt", Tune.DIRT, floor, UP, bogFx.Sized(size))
	bogFx.Crater(floor, 1.6 + pod.Level * 0.35, 1.2)
	bogFx.Bricks(floor, 3)
	bogFx.Flash(floor, 0.45)
	cue("PodLand", floor)
	shake(floor, 0.18, 0.15)
end

-- `pod` stands as rig `key` from now, bursting up into it (its Sprout from GROW_FROM: it rears and snaps); the old rig
-- parked.
local function swapRig(pod: TPod)
	local old = pod.Rig
	local rig = takeRig(keyOf(pod))
	pod.Rig = rig
	if old then retire(old) end
	pod.Phase = "Rise"
	pod.PhaseAt = os.clock() - PodTune.RISE
	pod.Beats = 0
	pod.Pops = 0
	pod.IsSwapped = true
	pod.Sunk = 0
	unlay(pod)
	if not rig then return end
	rig.Model:PivotTo(pod.Base)
	lay(pod)
	if rig.Surface and pod.Worn < 1 then
		local tint = WHITE:Lerp(Tune.WORN, math.clamp(1 - pod.Worn, 0, 1))
		rig.Surface.Color = tint
		rig.Tint = tint
	end
	startClip(pod, `Sprout{pod.Level}`, Tune.GROW_FROM)
end

-- Pod `id` fed to `level`: the next size bursts up where it stood, rearing and snapping, whole again, and the mouth the
-- level gave it whips up out of it (stepRise).
function podFx.Grow(id: number, level: number)
	local pod = pods[id]
	if not pod or pod.IsGiant then return end
	pod.Level = level
	pod.Worn = 1
	if pod.Phase == "Seed" then return end
	swapRig(pod)
	pod.GrownTo = level
	local head = headOf(pod)
	bogFx.Burst("Grow", Tune.GROW, head, UP, bogFx.Sized(0.7 + level * 0.15))
	bogFx.Burst("Dirt", Tune.DIRT, pod.At, UP, bogFx.Sized(0.6 + level * 0.15))
	bogFx.Shock(pod.At, 3 + level)
	bogFx.Flash(head, 0.6 + level * 0.15, bogFx.HOT)
	cue("PodGrow", head)
	shake(pod.At, 0.25, 0.2)
end

-- Pod `id`'s health is `share` of what it stands with; `isBitten`: a bite did it, and it flinches.
function podFx.Worn(id: number, share: number, isBitten: boolean)
	local pod = pods[id]
	if not pod then return end
	pod.Worn = share
	local rig = pod.Rig
	if rig and rig.Surface then
		local tint = WHITE:Lerp(Tune.WORN, math.clamp(1 - share, 0, 1))
		if tint ~= rig.Tint then
			rig.Surface.Color = tint
			rig.Tint = tint
		end
	end
	if not isBitten or pod.Phase ~= "Stand" then return end
	local now = os.clock()
	if now - pod.HurtAt < Tune.HURT_GAP then return end
	pod.HurtAt = now
	if now - pod.TurnAt > pod.TurnSeconds + LENGTHS.Spit then oneShot(pod, "Hurt") end
	local turn = random:NextNumber(-math.pi, math.pi)
	local way = Vector3.new(math.cos(turn), 0.4, math.sin(turn)).Unit
	local size = if pod.IsGiant then 1.5 else 0.5 + pod.Level * 0.12
	bogFx.Burst("Hurt", Tune.HURT, headOf(pod) - UP * 0.6, way, bogFx.Sized(size))
	cue("PodHurt", headOf(pod))
end

-- Pod `id` mended (an Overgrowth): green rising off it.
function podFx.Mend(id: number)
	local pod = pods[id]
	if not pod then return end
	bogFx.Burst("Mend", Tune.MEND, headOf(pod), UP, bogFx.Sized(0.6 + pod.Level * 0.12))
end

-- Pod `id` overgrown for `seconds` more (0 ends it): it bursts up as its overgrown self, bigger and fiery, and back.
function podFx.Overgrow(id: number, seconds: number)
	local pod = pods[id]
	if not pod or pod.IsGiant then return end
	pod.OvergrownUntil = if seconds > 0 then os.clock() + seconds else 0
end

-- `bodyIds` shared out among `pod`'s mouths, its stalk turned to `aim`: the first is the head's; of the rest the
-- furthest to the pod's left is its left side mouth's, the furthest to its right its right one's, so no two thorns
-- cross, and what is left (the Devourer's fourth) is the head's too. Each side mouth starts its turn to its own body.
local function shareOut(pod: TPod, bodyIds: { number }, aim: number, now: number, turnSeconds: number): { TShot }
	local head: TShot = { Mouth = 0, BodyIds = { bodyIds[1] } }
	local shots = { head }
	local rig = pod.Rig
	local count = if rig then #rig.Sides else 0
	if not rig or count == 0 or #bodyIds < 2 then
		head.BodyIds = bodyIds
		return shots
	end
	local chestOf = podFx.BodyChest
	local stood = pod.Base * CFrame.Angles(0, aim, 0)
	local rest = table.move(bodyIds, 2, #bodyIds, 1, {})
	for index = 1, 2 do
		pod.SideFrom[index] = sideAimAt(pod, index, now)
	end
	for index = 1, count do
		if #rest == 0 then break end
		-- the pod's left is its +X
		local out = if index == 1 then 1 else -1
		local best, bestAcross, bestAt = 1, -math.huge, nil :: Vector3?
		for at, bodyId in rest do
			local chest = if chestOf then chestOf(bodyId) else nil
			local offset = if chest then stood:PointToObjectSpace(chest) else nil
			local across = if offset then offset.X * out else -math.huge
			if across > bestAcross then
				best, bestAcross, bestAt = at, across, offset
			end
		end
		shots[#shots + 1] = { Mouth = index, BodyIds = { table.remove(rest, best) :: number } }
		if bestAt then
			local way = bestAt - mirrored(Tune.SIDE_MOUTH_REST[pod.Level], index) * rig.Size
			pod.SideTo[index] = math.clamp(math.atan2(way.X * out, way.Z), -Tune.SIDE_IN, Tune.SIDE_OUT) * out
		end
	end
	pod.SideAt, pod.SideSeconds = now, math.max(turnSeconds, Tune.SIDE_TURN)
	for _, bodyId in rest do
		head.BodyIds[#head.BodyIds + 1] = bodyId
	end
	return shots
end

-- Pod `id` spits a volley: its stalk turns to the first of `bodyIds` (BogCore.TurnSeconds, as the server waits), it
-- thrusts, and from the clip's Fire on each of its mouths throws its own thorn (shareOut) one after the other, the
-- spit's burst thrown along its way (queued: Step plays the clip and fires them on their beats).
function podFx.Spit(id: number, bodyIds: { number })
	local pod = pods[id]
	if not pod or pod.Phase == "Seed" then return end
	local now = os.clock()
	local chestOf = podFx.BodyChest
	local first = if chestOf then chestOf(bodyIds[1]) else nil
	local turnSeconds = 0
	if first then
		local offset = pod.Base:PointToObjectSpace(first)
		local want = math.atan2(offset.X, offset.Z)
		local from = aimAt(pod, now)
		local rate = if pod.IsGiant then GIANT.TURN_RATE else PodTune.TURN_RATE
		turnSeconds = BogCore.TurnSeconds(BogCore.Wrap(want - from), rate)
		pod.TurnFrom, pod.TurnTo, pod.TurnAt, pod.TurnSeconds = from, want, now, turnSeconds
	end
	local scale = math.max(lastScale, 0.05)
	volleys[#volleys + 1] = {
		Pod = pod,
		Shots = shareOut(pod, bodyIds, pod.TurnTo, now, turnSeconds),
		First = first,
		ClipAt = now + turnSeconds / scale,
		FireAt = now + (turnSeconds + (if pod.IsGiant then BEATS.GiantSpitFire else BEATS.SpitFire)) / scale,
		IsClipped = false,
		Fired = 0,
	}
end

-- A thorn going in.
local function onThornLand(at: Vector3, way: Vector3)
	bogFx.ThornHit(at, way)
	cue("PodThornHit", at)
end

-- One mouth of `volley` throws its thorns now.
local function fire(volley: TVolley, shot: TShot)
	local pod = volley.Pod
	local bodyIds = shot.BodyIds
	local isSide = shot.Mouth > 0
	local chestOf = podFx.BodyChest
	local mouth, look = mouthOf(pod, shot.Mouth)
	local target = (if chestOf then chestOf(bodyIds[1]) else nil) or (if isSide then nil else volley.First)
	local way = if target and (target - mouth).Magnitude > 0.5 then (target - mouth).Unit else look
	local kind: bogFx.TFlightKind = if pod.IsGiant then "Giant" elseif pod.IsOvergrownDrawn then "Gold" else "Plain"
	local size = if pod.IsGiant then 2.4 elseif isSide then 0.25 + pod.Level * 0.1 else 0.4 + pod.Level * 0.12
	local spat = if kind == "Plain" then "Spit" else "SpitGold"
	bogFx.Burst(spat, if isSide then Tune.SIDE_SPIT else Tune.SPIT, mouth + way * 0.4 * size, way, bogFx.Sized(size))
	if pod.IsGiant then bogFx.Flash(mouth, 0.5, bogFx.GOLD, 0.15) end
	if not isSide then cue(if pod.IsGiant then "GiantSpit" else "PodSpit", mouth) end
	-- the server deals every thorn of a volley as if it left on Fire: one that leaves late makes the time up in flight
	local late = if isSide then os.clock() - volley.FireAt else 0
	local across = way:Cross(UP) * Tune.TWIN * (if pod.Rig then pod.Rig.Size else 1)
	for index, bodyId in bodyIds do
		local from = if pod.IsGiant or #bodyIds == 1 then mouth else mouth + across * (index - (#bodyIds + 1) / 2)
		local chest = (if chestOf then chestOf(bodyId) else nil) or (mouth + way * 6)
		local seconds = math.max((chest - from).Magnitude / PodTune.THORN_SPEED - late, Tune.LEAST_FLIGHT)
		bogFx.Thorn(
			from,
			bodyId,
			chest,
			if pod.IsGiant then (index - 1) * Tune.VOLLEY_GAP else 0,
			seconds,
			onThornLand,
			kind
		)
	end
end

-- Where the drop of sap in `pod`'s bud `bud` (1 left, 2 right) is drawn, or nil once it is gone.
local function budOf(pod: TPod, bud: number): Vector3?
	local rig = pod.Rig
	local bone = if rig then rig.Buds[bud] else nil
	if not bone then return nil end
	local offset = GIANT.BUD_IN_VINE * rig.Size
	-- the bones are unturned at rest, so the right bud's drop is the left's mirrored
	return bone.TransformedWorldCFrame * (if bud == 1 then offset else Vector3.new(-offset.X, offset.Y, offset.Z))
end

-- `pod`'s next bud begins to fill a ball of sap, to be thrown at `throwAt` (its lob clip from `from` seconds in).
local function beginLob(pod: TPod, throwAt: number, from: number): TLob
	local bud = pod.NextBud
	pod.NextBud = 3 - bud
	local lob: TLob = { Bud = bud, ThrowAt = throwAt, Target = nil, LandsAt = 0 }
	pod.Lobs[#pod.Lobs + 1] = lob
	local rig = pod.Rig
	local track = if rig and pod.IsAnimated then trackOf(rig, if bud == 1 then "GiantLobL" else "GiantLobR") else nil
	if track and rig then
		track.Looped = false
		rig.Blend:PlayOneShot(track, Tune.ONE_SHOT_BLEND)
		track:AdjustSpeed(lastScale)
		track.TimePosition = from
	end
	bogFx.Charge(lob, function()
		return budOf(pod, bud)
	end, math.max(throwAt - os.clock(), 0.05))
	cue("GiantCharge", budOf(pod, bud) or headOf(pod))
	return lob
end

-- The ball of `lob` thrown from its bud onto its target, landing when the server deals it.
local function throwLob(pod: TPod, lob: TLob)
	local target = lob.Target :: Vector3
	local from = budOf(pod, lob.Bud) or headOf(pod)
	local way = (target - from) * Vector3.new(1, 0, 1)
	local launch = if way.Magnitude > 0.1 then (way.Unit + UP).Unit else UP
	local center = bogFx.Release(lob, launch) or from
	cue("GiantGlob", center)
	shake(center, 0.18, 0.12)
	local floor = bogFx.Floor(target)
	bogFx.Glob(center, floor + UP * 0.8, math.max(lob.LandsAt - os.clock(), 0.15), Tune.GLOB_ARC, function()
		bogFx.Burst("GlobHit", Tune.GLOB_HIT, floor + UP * 1.5, UP, 1)
		bogFx.Burst("AmberPool", Tune.POOL, floor + UP * 0.05, UP, bogFx.Sized(0.9))
		bogFx.Shock(floor, 7, nil, true)
		bogFx.Shock(floor, 4, 0.12, true)
		bogFx.Crater(floor, 4, 1.6)
		bogFx.Bricks(floor, 8)
		bogFx.Flash(floor, 1.3, bogFx.GOLD, 0.5)
		cue("GiantGlobHit", floor)
		shake(floor, 0.4, 0.22)
	end)
end

-- The giant `id` throws a ball of sap onto `at`, landing `seconds` from now: the ball its next bud has been filling on
-- the server's timing (or, with none filling, one filled and thrown at once).
function podFx.Glob(id: number, at: Vector3, seconds: number)
	local pod = pods[id]
	if not pod or pod.Phase == "Seed" then return end
	local now = os.clock()
	local lob: TLob? = nil
	for _, filling in pod.Lobs do
		if not filling.Target and math.abs(filling.ThrowAt - now) < GIANT.GLOB_EVERY * 0.5 then
			lob = filling
			break
		end
	end
	local thrown = lob or beginLob(pod, now + Tune.LOB_LATE, BEATS.LobThrow - Tune.LOB_LATE)
	thrown.Target = at
	thrown.LandsAt = now + seconds
	-- the next is timed from this one, so a client's timing never wanders from the server's
	pod.NextLobAt = now + GIANT.GLOB_EVERY
end

-- The giant's balls this frame: the next bud begins to fill on time, a full one is thrown once its word is in, and one
-- with no word long past its time runs out of its bud.
local function stepLobs(pod: TPod, now: number)
	if pod.Phase ~= "Wither" and now >= pod.NextLobAt - BEATS.LobThrow then
		beginLob(pod, pod.NextLobAt, 0)
		pod.NextLobAt += GIANT.GLOB_EVERY
	end
	for index = #pod.Lobs, 1, -1 do
		local lob = pod.Lobs[index]
		if lob.Target and now >= lob.ThrowAt then
			table.remove(pod.Lobs, index)
			throwLob(pod, lob)
		elseif not lob.Target and now >= lob.ThrowAt + Tune.LOB_HOLD then
			table.remove(pod.Lobs, index)
			bogFx.Fizzle(lob)
		end
	end
end

-- Every ball of `pod`'s given up.
local function dropLobs(pod: TPod, isQuiet: boolean)
	for _, lob in pod.Lobs do
		if isQuiet then
			bogFx.EndCharge(lob)
		else
			bogFx.Fizzle(lob)
		end
	end
	table.clear(pod.Lobs)
end

-- Pod `id` withers (`isQuiet`: it only goes): it sags, folds back into its bud and sinks into the floor; the giant
-- collapses and sinks.
function podFx.Wither(id: number, isQuiet: boolean)
	local pod = pods[id]
	if not pod then return end
	if isQuiet or pod.Phase == "Seed" then
		podFx.Remove(id)
		return
	end
	pod.Phase = "Wither"
	pod.PhaseAt = os.clock()
	dropLobs(pod, false)
	local rig = pod.Rig
	if rig and pod.IsAnimated then
		setIdle(pod, false)
		local track = trackOf(rig, if pod.IsGiant then "GiantCollapse" else `Wither{pod.Level}`)
		if track then
			track.Looped = false
			rig.Blend:Start(Tune.BLEND)
			track:Play(0, 1, lastScale)
			rig.Blend:Run()
		end
	end
	local size = if pod.IsGiant then 2.5 else 0.6 + pod.Level * 0.12
	bogFx.Burst("Wither", Tune.WITHER, headOf(pod) - UP * 1, UP, size)
	cue(if pod.IsGiant then "GiantCollapse" else "PodWither", headOf(pod))
end

-- Pod `id` gone at once, its rig parked.
function podFx.Remove(id: number)
	local pod = pods[id]
	if not pod then return end
	pods[id] = nil
	dropLobs(pod, true)
	local rig = pod.Rig
	pod.Rig = nil
	if rig then retire(rig) end
end

-- ================================================================ The frame

-- Which pods play clips: the nearest within reach of the camera, by the graphics level (the giant always).
local function sortAnimated(camera: Vector3)
	table.clear(order)
	for _, pod in pods do
		if pod.Rig and not pod.IsGiant then order[#order + 1] = pod end
	end
	local scale = math.clamp(podFx.Scale, 0.3, 2)
	local range = Tune.ANIMATE_RANGE * scale
	local most = math.max(4, math.floor(Tune.ANIMATED * scale))
	table.sort(order, function(a, b)
		return (a.At - camera).Magnitude < (b.At - camera).Magnitude
	end)
	for index, pod in order do
		local isOn = index <= most and (pod.At - camera).Magnitude <= range
		if isOn == pod.IsAnimated then continue end
		pod.IsAnimated = isOn
		if not isOn then
			local rig = pod.Rig :: TRig
			setIdle(pod, false)
			for _, track in rig.Tracks do
				if track.IsPlaying then track:Stop(0) end
			end
			rig.Sprout = nil
		end
	end
	table.clear(order)
end

-- The giant's rise: out of the floor as its GiantErupt plays, its roar and its slam.
local function stepGiantRise(pod: TPod, age: number)
	local share = math.clamp(age / GIANT.RISE, 0, 1)
	local eased = 1 + 2.4 * (share - 1) ^ 3 + 1.4 * (share - 1) ^ 2
	pod.Sunk = (GIANT.BURIED_TOP + 1) * pod.Size * (1 - eased)
	if pod.Beats < 1 and age >= BEATS.EruptRoar then
		pod.Beats = 1
		local mouth, look = mouthOf(pod)
		bogFx.Burst("Roar", Tune.ROAR, mouth, look, 2)
		bogFx.Burst("Overgrown", Tune.OVERGROWN, mouth, UP, 3)
		bogFx.Flash(mouth, 1.2, bogFx.GOLD, 0.7)
		cue("GiantRoar", mouth)
		shake(pod.At, 0.5, 0.65)
	end
	if pod.Beats < 2 and age >= BEATS.EruptSlam then
		pod.Beats = 2
		local size = pod.Size
		local floor = bogFx.Floor(pod.Base * (GIANT.SLAM_AT * size))
		bogFx.Burst("SlamGold", Tune.SLAM, floor + UP * 0.5, UP, 1)
		bogFx.Burst("Jungle", Tune.JUNGLE, pod.At, UP, 1.5)
		bogFx.Shock(floor, 12 * size, nil, true)
		bogFx.Shock(floor, 7 * size, 0.14, true)
		bogFx.Crater(floor, 7 * size, 2.2)
		bogFx.Bricks(floor, 20)
		bogFx.Flash(floor, 1.6, bogFx.GOLD, 0.7)
		cue("GiantSlam", floor)
		shake(floor, 1, 0.5)
	end
	if age >= LENGTHS.GiantErupt - 0.1 then
		pod.Phase = "Stand"
		pod.Sunk = 0
		local rig = pod.Rig
		if rig and rig.Sprout then
			rig.Blend:Start(Tune.BLEND)
			rig.Sprout:Stop(0)
			rig.Blend:Run()
			rig.Sprout = nil
		end
	end
end

-- The side mouths of a pod bursting open, each as it tops its whip `at` seconds into the Sprout clip: leaves thrown and
-- a cough of sap along its way, the mouth it has just been fed for the biggest.
local function stepPops(pod: TPod, at: number)
	local rig = pod.Rig
	if not rig then return end
	while pod.Pops < #rig.Sides and at >= (if pod.Pops == 0 then BEATS.SproutPopL else BEATS.SproutPopR) do
		pod.Pops += 1
		local side = pod.Pops
		local mouth, look = mouthOf(pod, side)
		-- level 2 grew its left mouth, 3 its right; at 4 both have opened into flowers
		local grown = pod.GrownTo
		local isNew = grown ~= nil and (grown == 4 or grown == side + 1)
		local size = bogFx.Sized(if isNew then 0.5 + pod.Level * 0.12 else 0.3 + pod.Level * 0.06)
		bogFx.Burst("Sprout", Tune.POP, mouth, look, size)
		bogFx.Burst(if pod.IsOvergrownDrawn then "SpitGold" else "Spit", Tune.SPIT, mouth, look, size)
		if isNew then
			bogFx.Flash(mouth, 0.55, bogFx.HOT)
			shake(pod.At, 0.14, 0.1)
		end
	end
end

local function stepRise(pod: TPod, age: number)
	local rig = pod.Rig
	local size = if rig then rig.Size else 1
	local share = math.clamp(age / PodTune.RISE, 0, 1)
	local eased = 1 + 2.4 * (share - 1) ^ 3 + 1.4 * (share - 1) ^ 2
	if pod.Sunk > 0 then pod.Sunk = (BogCore.BUD_TOP[pod.Level] * size + Tune.UNDER) * (1 - eased) end
	if rig and not rig.Sprout and pod.IsAnimated and age >= PodTune.RISE * Tune.RISE_LEAD and pod.Beats == 0 then
		startClip(pod, `Sprout{pod.Level}`, 0)
	end
	local snapAt = PodTune.RISE * Tune.RISE_LEAD + BEATS.SproutSnap
	local sprout = if rig then rig.Sprout else nil
	if sprout then stepPops(pod, sprout.TimePosition) end
	-- by the clip where one plays: fed or overgrown, it starts partway in
	local hasSnapped = if sprout then sprout.TimePosition >= BEATS.SproutSnap else age >= snapAt
	if pod.Beats == 0 and hasSnapped then
		pod.Beats = 1
		local head = headOf(pod)
		bogFx.Burst("Sprout", Tune.SPROUT, head, UP, bogFx.Sized(0.55 + pod.Level * 0.12))
		bogFx.Flash(head, 0.5, if pod.IsOvergrownDrawn then bogFx.HOT else nil)
		-- swapped (fed, or overgrown) it has been heard already: PodGrow, PodOvergrow
		if not pod.IsSwapped then cue("PodSprout", head) end
		if pod.GrownTo == #BogCore.LEVELS then
			-- as big as it gets: the snap is felt through the floor
			bogFx.Shock(pod.At, 9)
			shake(pod.At, 0.4, 0.25)
		end
	end
	local isDone = if sprout then not sprout.IsPlaying or sprout.TimePosition >= LENGTHS.Sprout - 0.1 else age >= snapAt
	if age >= PodTune.RISE and isDone then
		pod.Phase = "Stand"
		pod.Sunk = 0
		pod.Beats = 1
		pod.GrownTo = nil
		if rig and sprout then
			rig.Blend:Start(Tune.BLEND)
			sprout:Stop(0)
			rig.Blend:Run()
			rig.Sprout = nil
		end
	end
end

local function stepPod(pod: TPod, now: number)
	if pod.Phase == "Seed" then
		if pod.IsGiant and now >= pod.RumbleAt then
			pod.RumbleAt = now + Tune.RUMBLE_EVERY
			local turn = random:NextNumber(0, 2 * math.pi)
			local spot = pod.At + Vector3.new(math.cos(turn), 0, math.sin(turn)) * random:NextNumber(0, Tune.RUMBLE_OUT)
			bogFx.Burst("Crack", Tune.CRACK, spot + UP * 0.3, UP, 1.5)
			shake(pod.At, 0.12, 0.1)
		end
		if now >= pod.LandsAt then land(pod) end
		return
	end
	local rig = pod.Rig
	local age = now - pod.PhaseAt

	if pod.Phase == "Rise" then
		if pod.IsGiant then
			stepGiantRise(pod, age)
		else
			stepRise(pod, age)
		end
	elseif pod.Phase == "Stand" then
		local wantIdle = pod.IsAnimated
		if rig and (rig.Idle ~= nil) ~= wantIdle then setIdle(pod, wantIdle) end
		-- overgrown: its fiery rig swapped in, and back once it is over
		local isOvergrown = not pod.IsGiant and pod.OvergrownUntil > now
		if isOvergrown ~= pod.IsOvergrownDrawn then
			pod.IsOvergrownDrawn = isOvergrown
			swapRig(pod)
			local head = headOf(pod)
			if isOvergrown then
				bogFx.Burst("Grow", Tune.GROW, head, UP, bogFx.Sized(0.7 + pod.Level * 0.15))
				bogFx.Flash(head, 0.7, bogFx.HOT)
				cue("PodOvergrow", head)
			else
				bogFx.Burst("Wither", Tune.WITHER, head, UP, bogFx.Sized(0.4 + pod.Level * 0.1))
			end
		elseif (isOvergrown or pod.IsGiant) and now >= pod.OvergrownAt then
			pod.OvergrownAt = now + Tune.OVERGROWN_EVERY
			bogFx.Burst("Overgrown", Tune.OVERGROWN, headOf(pod), UP, if pod.IsGiant then 2 else 0.75)
		end
	elseif pod.Phase == "Wither" then
		local sinkAt = if not pod.IsAnimated then 0 elseif pod.IsGiant then Tune.GIANT_SINK_AT else Tune.SINK_AT
		local seconds = if pod.IsGiant then Tune.GIANT_SINK else Tune.SINK
		-- its clip has folded it into its bud by the time it is under: sunk by its whole height it was gone well before
		-- the dirt closed over it
		local top = if pod.IsGiant
			then GIANT.TOP
			elseif pod.IsAnimated then BogCore.BUD_TOP[pod.Level]
			else BogCore.GROWN_TOP[pod.Level]
		local share = math.clamp((age - sinkAt) / seconds, 0, 1)
		pod.Sunk = (top * (if rig then rig.Size else 1) + 0.5) * share * share
		if share >= 1 then
			bogFx.Burst("Dirt", Tune.DIRT, pod.At, UP, if pod.IsGiant then 3 else bogFx.Sized(0.5 + pod.Level * 0.1))
			podFx.Remove(pod.Id)
			return
		end
	end

	-- its buds fill from its slam on, as the server's first ball is timed
	if pod.IsGiant and (pod.Phase ~= "Rise" or age >= BEATS.EruptSlam) then stepLobs(pod, now) end
	pod.Aim = aimAt(pod, now)
	if pod.IsAnimated or pod.Phase ~= "Stand" then lay(pod) end
end

-- Once a frame (real seconds `dt`), whichever of the kinds calls it.
function podFx.Step(_: number)
	local scale = TimeCore.TimeScale or 1
	bogFx.Step(scale)
	if scale ~= lastScale then
		lastScale = scale
		for _, pod in pods do
			local rig = pod.Rig
			if not rig then continue end
			for _, track in rig.Tracks do
				if track.IsPlaying then track:AdjustSpeed(if track == rig.Idle then idleSpeed(pod) else scale) end
			end
		end
	end
	local now = os.clock()
	if now >= sortAt then
		sortAt = now + Tune.SORT_EVERY
		sortAnimated(bogFx.Eye())
	end
	for _, pod in pods do
		stepPod(pod, now)
	end
	for index = #volleys, 1, -1 do
		local volley = volleys[index]
		local pod = volley.Pod
		if pods[pod.Id] ~= pod then
			table.remove(volleys, index)
			continue
		end
		if not volley.IsClipped and now >= volley.ClipAt then
			volley.IsClipped = true
			if pod.Phase == "Stand" then oneShot(pod, "Spit") end
		end
		while
			volley.Fired < #volley.Shots
			and now >= volley.FireAt + volley.Fired * BEATS.SpitGap / math.max(scale, 0.05)
		do
			volley.Fired += 1
			fire(volley, volley.Shots[volley.Fired])
		end
		if volley.Fired >= #volley.Shots then table.remove(volleys, index) end
	end
end

-- Every pod gone (a place's field set again).
function podFx.Clear()
	for id in pods do
		podFx.Remove(id)
	end
end

return podFx
