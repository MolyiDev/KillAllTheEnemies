-- The Gargoyle's statues as every client sees them (PlanAbilities.md, Gargoyle; Animations.md section 44): each is a
-- copy of ReplicatedStorage.Models.Gargoyle.Gargoyle, one skinned mesh on 17 bones, its clips its Animator's
-- (GargoyleCore.CLIPS). It falls out of the sky holding its Land clip's first frame and slams down; stands as stone in
-- one of four perched poses, laid on its bones' rest frames so every clip plays on top of it; is knocked by bites with
-- chips flying off it, its stone darker the less health it has; gathers and throws itself open for a Shatter, its
-- shards flown at bodies (in the air, hunched on a spring and thrown open over its flight's clip); and in an
-- Awakening comes alive, its eyes blazing, and flies (on springs), swoops and settles as the server says. It crumbles
-- when it breaks, and sinks away.
--
-- An awake statue's plinth stays where it stood (the Root bone, the model's pivot) and its flight is laid on its Body
-- bone's CFrame (the clip keys only its Transform): the "air place" is the floor point under it, about which every clip
-- in the air is written. Every beat is timed on the receiver's own clock from the moment it hears, in game seconds,
-- as the server times the blow. Effects are gargoyleFx's; sounds and shakes are whoever sets the hooks.
-- No --!native: this is engine calls end to end.
--
-- Nothing that changes how the stone is shaded is written while it is in the world (VFX.md 76, measured 2026-12-07):
-- an EmissiveStrength or EmissiveTint write, like Material or Transparency crossing 0, rebuilds the FastCluster it
-- shares with about two statues near it, 1.4 ms a write, so its glow is a light at its chest; and every Bone it will
-- ever carry is added before it is parented. Its SurfaceAppearance's Color is the one write that is free (the same
-- measure), so its wear is drawn there, written only when its step changes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.fxBudget)
local gargoyleFx = require(script.Parent.gargoyleFx)
local inertialBlend = require(script.Parent.inertialBlend)
local wingsFx = require(script.Parent.wingsFx)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local statueFx = {}

-- Called with a sound's name and where it plays (AbilityController's Cues), and for a shake of the view at a point
-- (its strength, seconds).
statueFx.OnCue = nil :: ((name: string, at: Vector3) -> ())?
statueFx.OnShake = nil :: ((at: Vector3, strength: number, seconds: number) -> ())?
-- Where body `id` is drawn and how high its chest is (the place's bodies: AbilityController's Bodies).
statueFx.BodyChest = nil :: ((id: number) -> Vector3?)?
-- Where a character is (its root), for a Gargoyle's own shards.
statueFx.CharacterChest = nil :: ((id: number) -> Vector3?)?
-- The statue's clips by name when a preview holds them (registered sequences); nil for the uploaded ones
-- (GargoyleCore.CLIPS).
statueFx.Clips = nil :: { [string]: Animation }?
-- The statue's model when a preview holds it; nil for ReplicatedStorage.Models.Gargoyle.Gargoyle.
statueFx.Source = nil :: Model?

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local BEATS = GargoyleCore.BEATS
local LENGTHS = GargoyleCore.LENGTHS
local Tune = table.freeze({
	-- Blends into a clip and out of a one-shot (inertialBlend).
	BLEND = 0.15,
	AIR_BLEND = 0.25,
	-- Its perched pose (one of GargoyleCore.POSES, laid on its bones' rest frames) eases in while its landing still
	-- shakes it (from LAND_POSE_AT after the floor over LAND_POSE), out as it wakes (WAKE_POSE) and back in as it settles
	-- (from its second hand down over SETTLE_POSE): never after a clip has stopped, where a lone ease read robotic.
	LAND_POSE_AT = 0.05,
	LAND_POSE = 0.75,
	WAKE_POSE = 0.45,
	SETTLE_POSE = 0.55,
	-- A one-shot is cut this long before it runs out, while its pose is still on screen: cut later, a long frame let
	-- it run out first and its body snapped back whole (a broken statue stood up again before it sank).
	CUT = 0.1,
	-- A bite knocks a statue within CLIP_RANGE studs of the camera, no sooner than HIT_AGAIN after the last, and throws
	-- at most CHIPS bursts of chips a bite.
	CLIP_RANGE = 160,
	HIT_AGAIN = 0.35,
	-- A wingbeat's sound peaks FLAP_LEAD into it, so it is played that long before the downstroke's fastest moment
	-- (GargoyleCore.FLAPS); a flight's first FLY_QUIET seconds are StatueWings' own beats.
	FLAP_LEAD = 0.1,
	FLY_QUIET = 0.45,
	-- As each downstroke ends (GargoyleCore.GUSTS) the air it pushed blows the floor's dust out under the statue (GUST
	-- puffs, each GUST_SIZE: a giant's wings, twice a player's) and shakes grit off its wings.
	GUST = 3,
	GUST_SIZE = 0.9,
	GUST_GRIT = { Grit = NumberRange.new(3, 5) },
	-- StatueFall swells into the landing 0.53 s after it starts: a drop shorter than FALL_HEARD (the ultimate's 0.2 s)
	-- lands before it would, and is heard by its landing alone.
	FALL_HEARD = 0.45,
	-- A Shatter's shard hits are heard no closer together than this (five frames and a bit).
	HIT_CUE_GAP = 0.09,
	CHIPS = 3,
	CHIP_COUNTS = {
		Chips = NumberRange.new(5, 8),
		Grit = NumberRange.new(4, 7),
		Sparks = NumberRange.new(2, 3),
		Dust = NumberRange.new(1, 1),
	},
	-- Its glow: stone, at a bite's flick, at a Shatter's Fire, and awake, on the scale the stone's EmissiveStrength had
	-- when it was written (1 is the stone's own, which stays). Drawn as an amber light at its chest, HEAT_LIGHT of
	-- Brightness for each step over stone (a Shatter's 4.5 is a little over half its Fire's flash), HEAT_RANGE studs.
	GLOW_STONE = 1,
	GLOW_BITE = 1.8,
	GLOW_SHATTER = 4.5,
	-- A Shatter's glow stays hot this long past its last shard's leaving.
	HOT_AFTER = 0.08,
	GLOW_AWAKE = 3.2,
	GLOW_ROAR = 5,
	GLOW_STEP = 0.05,
	HEAT_LIGHT = 0.0875,
	HEAT_RANGE = 22,
	-- A Shatter in the air (awake, its clip its flight's): it hunches AIR_HUNCH radians forward and AIR_SINK studs down
	-- as it gathers, and on Fire is kicked back AIR_KICK radians a second and up AIR_LIFT studs a second on springs of
	-- AIR_SPRING (a second) damped AIR_DAMP, so it swings past upright and rings back; its wings and arms thrown open
	-- by AIR_FLARE of the Shatter card's pose over AIR_FLARE_IN, held AIR_FLARE_HOLD and let go over AIR_FLARE_OUT. Its
	-- downwash's AIR_GUST puffs blow the floor under it as it throws, and a shock reaching AIR_SHOCK.
	AIR_HUNCH = 0.32,
	AIR_SINK = 0.9,
	AIR_KICK = 9,
	AIR_LIFT = 14,
	AIR_SPRING = 15,
	AIR_DAMP = 0.42,
	AIR_FLARE = 0.75,
	AIR_FLARE_IN = 0.07,
	AIR_FLARE_HOLD = 0.18,
	AIR_FLARE_OUT = 0.5,
	AIR_FLARE_BONES = {
		"Wing_L",
		"WingHand_L",
		"Wing_R",
		"WingHand_R",
		"UpperArm_L",
		"Forearm_L",
		"UpperArm_R",
		"Forearm_R",
		"Head",
		"Jaw",
		"Tail1",
	},
	AIR_GUST = 5,
	AIR_SHOCK = 7,
	-- Its wear: the stone's colour at no health left (whole: WORN_WHOLE), eased to each step told at WORN_EASE a second
	-- (down) and WORN_HEAL (back up: an Awakening, a Witch's heal), written in WORN_WRITE steps. Healed by more than a
	-- step, it sheds its dark crust as HEAL dust and grit off its chest.
	WORN_DARK = Color3.new(0.4, 0.37, 0.36),
	WORN_WHOLE = Color3.new(1, 1, 1),
	WORN_EASE = 6,
	WORN_HEAL = 2.2,
	WORN_WRITE = 48,
	HEAL = { Dust = NumberRange.new(3, 4), Grit = NumberRange.new(10, 14), Chips = NumberRange.new(6, 9) },
	-- Where its Gather kit rides on its Body bone (its chest).
	GATHER_AT = Vector3.new(0, 2.2, 1.2),
	-- An awake statue's place over the floor follows where it is wanted on a critically damped spring of FOLLOW (its
	-- natural rate, a second), so a flight eases off, runs on into the next and never stops dead; it settles back over
	-- its plinth on SETTLE_FOLLOW. Its speed is held under SPEED_MOST studs a second.
	FOLLOW = 4.2,
	SETTLE_FOLLOW = 6,
	SPEED_MOST = 140,
	-- It turns on a spring of TURN, banks into its turns (BANK radians for each radian a second it turns, BANK_DRIFT for
	-- each stud a second it drifts sideways) and leans into its speed (LEAN a stud a second), never past TILT_MOST, eased
	-- at TILT_EASE; on the floor and coming down onto it, it is upright.
	TURN = 5,
	BANK = 0.22,
	BANK_DRIFT = 0.012,
	LEAN = 0.007,
	TILT_MOST = 0.42,
	TILT_EASE = 6,
	-- Hovering with nothing to do, it drifts round where it waits, DRIFT studs on two slow sines.
	DRIFT = 1.3,
	-- Its landing: the blow's crater and bricks, its shake (strength, seconds) and its light.
	LAND_CRATER = 0.8,
	LAND_BRICKS = 14,
	LAND_SHAKE = 3,
	LAND_SHAKE_SECONDS = 0.45,
	SWOOP_CRATER = 0.7,
	SWOOP_BRICKS = 16,
	SWOOP_SHAKE = 2.6,
	CLAW_CRATER = 2.4,
	ROAR_SHAKE = 1.2,
	-- What its bursts throw.
	FALL_RATE = { Dust = 40, Grit = 55, Sparks = 30 },
	SHADOW = { Shadow = NumberRange.new(1, 1) },
	SETTLE = { Dust = NumberRange.new(5, 7), Grit = NumberRange.new(8, 12) },
	GATHER_RATE = { Inward = 70, Grit = 25, Glow = 6 },
	BURST = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(14, 20),
		Pixels = NumberRange.new(10, 14),
		Shade = NumberRange.new(4, 6),
		Dust = NumberRange.new(3, 4),
	},
	-- Waking is thrown at WAKE_BONES at once, so the whole body is seen to crack and shake loose.
	WAKE_BONES = { "Body", "Head", "Wing_L", "Wing_R", "UpperArm_L", "UpperArm_R", "Thigh_L", "Thigh_R" },
	WAKE_CRACK = {
		Core = NumberRange.new(1, 1),
		Dust = NumberRange.new(1, 2),
		Grit = NumberRange.new(5, 7),
		Chips = NumberRange.new(3, 4),
		Cracks = NumberRange.new(3, 5),
	},
	WAKE_SHAKE = {
		Dust = NumberRange.new(1, 2),
		Grit = NumberRange.new(7, 10),
		Chips = NumberRange.new(4, 6),
		Cracks = NumberRange.new(2, 3),
		Motes = NumberRange.new(3, 5),
	},
	ROAR = {
		Breath = NumberRange.new(4, 6),
		Dust = NumberRange.new(5, 7),
		Motes = NumberRange.new(10, 14),
	},
	EYES_RATE = { Trail = 26 },
	WINGS_RATE = { Grit = 18, Dust = 5, Motes = 8 },
	CRUMBLE = {
		Core = NumberRange.new(1, 1),
		Dust = NumberRange.new(8, 11),
		Chips = NumberRange.new(18, 26),
		Rock = NumberRange.new(6, 9),
		Sparks = NumberRange.new(10, 14),
		Embers = NumberRange.new(8, 12),
		Smoke = NumberRange.new(3, 4),
	},
	CRUMBLE_BRICKS = 10,
	-- Its plinth breaks as it sinks: a smaller crumble at its top and its own bricks.
	PLINTH = {
		Core = NumberRange.new(1, 1),
		Dust = NumberRange.new(4, 6),
		Chips = NumberRange.new(10, 14),
		Rock = NumberRange.new(3, 5),
		Embers = NumberRange.new(4, 6),
	},
	PLINTH_BRICKS = 6,
	PLINTH_TOP = 3.4,
	-- Broken in the air over its own plinth, it is thrown CLEAR studs off it along its look over CLEAR_SECONDS, or its
	-- pieces fall through the plinth.
	CLEAR = 7.5,
	CLEAR_SECONDS = 0.35,
	-- A bite knocks it away from its biter on top of its clip: KNOCK studs at most, tipping KNOCK_TIP radians a stud,
	-- rung down at KNOCK_RING a second and dying at KNOCK_DAMP over KNOCK_SECONDS.
	KNOCK = 0.5,
	KNOCK_TIP = 0.14,
	KNOCK_RING = 26,
	KNOCK_DAMP = 9,
	KNOCK_SECONDS = 0.55,
	-- A broken statue lies SINK_AFTER past its last beat, then sinks SINK_DEPTH studs into the floor over SINK; one
	-- taken away quietly sinks over FADE, deeper by as high as its body stands over its rest. Nothing fades it (the
	-- file header: a Transparency write rebuilds its cluster), so SINK_DEPTH is its whole height
	-- (GargoyleCore.HEIGHT) and a little: it is under the floor by the time it goes.
	SINK_AFTER = 1.2,
	SINK = 1.1,
	SINK_DEPTH = 12,
	FADE = 0.5,
	-- Its eyes, in the Head bone's space; its claws' blow on the floor in a swoop, in its own space (clips.json).
	EYES = { Vector3.new(0.42, 0.55, 1.15), Vector3.new(-0.42, 0.55, 1.15) },
	CLAWS = Vector3.new(1.9, 0, 2.2),
})

type TPhase =
	"Falling"
	| "Perched"
	| "Land"
	| "Hit"
	| "Shatter"
	| "Wake"
	| "Hover"
	| "Fly"
	| "Swoop"
	| "Settle"
	| "Crumble"
	| "Fading"

-- Emitters copied into a bone (a template's layers riding it as it is animated), and what each is owed.
type TBoneKit = { Bone: Bone, Emitters: { [string]: ParticleEmitter }, Owed: { [string]: number } }

type TStatue = {
	Id: number,
	-- Its plinth's foot, the way it faces (radians about Y) and the pivot that makes (where it stands).
	At: Vector3,
	Yaw: number,
	Perch: CFrame,
	Pose: { [string]: CFrame },
	Model: Model,
	-- Its glow's light, in an Attachment of its own in Terrain, outside the rig.
	Heat: PointLight,
	Animator: Animator?,
	Blend: inertialBlend.TInertialBlend,
	Joints: { Bone },
	ByName: { [string]: Bone },
	Body: Bone,
	Head: Bone,
	Tracks: { [string]: AnimationTrack },
	Playing: AnimationTrack?,
	PlayingName: string?,
	-- The clip its wingbeats were last read off and where it was in it (FlapAt -1: from its start).
	FlapName: string?,
	FlapAt: number,
	-- Its state, and game seconds since it began (beats are read off this).
	Phase: TPhase,
	Age: number,
	Beat: number,
	-- Falling: how long, how far its landing reaches.
	FallSeconds: number,
	Reach: number,
	-- Awake: the floor point under it and where its flight or swoop goes, the way it faces (world yaw) and wants to.
	Air: Vector3,
	From: Vector3,
	To: Vector3,
	Seconds: number,
	Face: number,
	FaceWant: number,
	IsLeft: boolean,
	-- Its flight's spring: where it is and how fast it goes, how fast it turns, its bank and lean, the place a dive
	-- starts from, and how long it has hovered.
	Spring: Vector3,
	Vel: Vector3,
	FaceVel: number,
	Roll: number,
	Pitch: number,
	DiveFrom: Vector3?,
	IdleAge: number,
	-- What its glow is drawn at, and what it eases to; in a Shatter, held hot to HotUntil (its age then), its last
	-- shard's leaving.
	Glow: number,
	GlowWant: number,
	HotUntil: number,
	HitAt: number,
	-- A bite's knock: the way it is knocked in its plinth's space, and its age (past KNOCK_SECONDS: none).
	KnockWay: Vector3,
	KnockAge: number,
	-- Its perched pose's share now (0: the model's rest, 1: its pose), eased from PoseFrom to PoseTo over PoseSeconds;
	-- each bone's rest frame as it came, which the pose is laid on.
	PoseWeight: number,
	PoseFrom: number,
	PoseTo: number,
	PoseAge: number,
	PoseSeconds: number,
	Rests: { [Bone]: CFrame },
	-- A break heard while it still falls, kept for its landing.
	IsCrumbleDue: boolean,
	IsAir: boolean,
	-- Taken away quietly: where its pivot was then and how far it sinks from there.
	SinkFrom: CFrame,
	SinkDepth: number,
	-- Its stone's tint (nil in a model with none), its health drawn (1 whole) and told, and the step last written.
	Surface: SurfaceAppearance?,
	Worn: number,
	WornWant: number,
	WornWritten: number,
	-- A Shatter in the air: its age (math.huge: none; below 0, waiting its turn), whether it has fired, its springs'
	-- pitch and lift and their speeds, and its wings' flare share as last written (0: none).
	AirAge: number,
	IsAirFired: boolean,
	Kick: number,
	KickVel: number,
	Lift: number,
	LiftVel: number,
	Flare: number,
	-- Its kits, made before it is parented and kept for its life; its eyes are fed only while IsEyesLit.
	Eyes: { TBoneKit },
	IsEyesLit: boolean,
	Wings: TBoneKit?,
	Gather: TBoneKit?,
	Fall: TBoneKit?,
}

local statues: { [number]: TStatue } = {}
-- How far back toward the eye statueFx.Hit sends its hit from.
local HIT_BACK = 0.05
local clips: { [string]: Animation } = {}
local steppedAt = -1
local lastScale = 1
-- When a shard's hit was last heard (os.clock).
local hitCueAt = -math.huge

-- ================================================================ Its model and clips

local function clipOf(name: string): Animation?
	local held = statueFx.Clips
	if held then return held[name] end
	local found = clips[name]
	if found then return found end
	local id = GargoyleCore.CLIPS[name]
	if not id or id == 0 then return nil end
	local made = Instance.new("Animation")
	made.AnimationId = `rbxassetid://{id}`
	clips[name] = made
	return made
end

local function source(): Model?
	if statueFx.Source then return statueFx.Source end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild("Gargoyle") else nil
	local found = if folder then folder:FindFirstChild("Gargoyle") else nil
	return if found and found:IsA("Model") then found else nil
end

local function trackOf(statue: TStatue, name: string): AnimationTrack?
	local found = statue.Tracks[name]
	if found then return found end
	local animator, clip = statue.Animator, clipOf(name)
	if not animator or not clip then return nil end
	local track = animator:LoadAnimation(clip)
	track.Priority = Enum.AnimationPriority.Action
	statue.Tracks[name] = track
	return track
end

-- Clip `name` played on `statue` over whatever it showed, blended in from the pose on screen over `blend`.
local function play(statue: TStatue, name: string, isLooped: boolean, blend: number): AnimationTrack?
	local track = trackOf(statue, name)
	if not track then return nil end
	track.Looped = isLooped
	statue.Blend:Start(blend)
	local playing = statue.Playing
	if playing and playing ~= track then playing:Stop(0) end
	track:Play(0, 1, lastScale)
	statue.Blend:Run()
	statue.Playing = track
	statue.PlayingName = name
	return track
end

-- A clip that ends on the perched pose cut, carried into standing still by the blend (its pose is on its bones' rest
-- frames: no clip, a Transform of nothing, is it).
local function perch(statue: TStatue)
	statue.Blend:Start(Tune.BLEND)
	local playing = statue.Playing
	if playing then playing:Stop(0) end
	statue.Blend:Run()
	statue.Playing = nil
	statue.PlayingName = nil
	statue.Phase = "Perched"
	statue.Age = 0
end

-- Its perched pose's share eased to `to` over `seconds`, `delay` from now.
local function easePose(statue: TStatue, to: number, seconds: number, delay: number)
	statue.PoseFrom = statue.PoseWeight
	statue.PoseTo = to
	statue.PoseAge = -delay
	statue.PoseSeconds = math.max(seconds, 1e-3)
end

-- The Body's turn of the perched pose at its share now.
local function bodyTurn(statue: TStatue): CFrame
	local turn = statue.Pose.Body
	return if turn and statue.PoseWeight > 0 then CFrame.identity:Lerp(turn, statue.PoseWeight) else CFrame.identity
end

-- Each posed bone's rest frame with the pose at its share now (the Body's is written by whoever places it).
local function layPose(statue: TStatue)
	local weight = statue.PoseWeight
	for name, turn in statue.Pose do
		local bone = statue.ByName[name]
		if not bone or bone == statue.Body then continue end
		local rest = statue.Rests[bone]
		if not rest then
			rest = bone.CFrame
			statue.Rests[bone] = rest
		end
		bone.CFrame = rest * CFrame.identity:Lerp(turn, weight)
	end
end

-- The pose's ease this frame; true while it moves.
local function stepPose(statue: TStatue, dt: number): boolean
	if statue.PoseAge >= statue.PoseSeconds then return false end
	statue.PoseAge += dt
	if statue.PoseAge < 0 then return false end
	local share = math.clamp(statue.PoseAge / statue.PoseSeconds, 0, 1)
	local eased = share * share * (3 - 2 * share)
	statue.PoseWeight = statue.PoseFrom + (statue.PoseTo - statue.PoseFrom) * eased
	layPose(statue)
	return true
end

-- ================================================================ Its effects

local function boneKit(name: string, bone: Bone, offset: Vector3?): TBoneKit?
	local template = gargoyleFx.Template(name)
	if not template then return nil end
	local holder: Bone = bone
	if offset then
		local made = Instance.new("Bone")
		made.Name = name
		made.Position = offset
		made.Parent = bone
		holder = made
	end
	local emitters = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = holder
		emitters[copy.Name] = copy
	end
	return { Bone = holder, Emitters = emitters, Owed = {} }
end

local function feed(kit: TBoneKit?, rates: { [string]: number }, dt: number, share: number)
	if not kit then return end
	local at = kit.Bone.TransformedWorldCFrame.Position
	for layer, rate in rates do
		local emitter = kit.Emitters[layer]
		if not emitter then continue end
		local owed = (kit.Owed[layer] or 0) + rate * share * dt
		local count = math.floor(owed)
		kit.Owed[layer] = owed - count
		if count > 0 then fxBudget.Emit(emitter, count, at) end
	end
end

local function cue(name: string, at: Vector3)
	local onCue = statueFx.OnCue
	if onCue then onCue(name, at) end
end

local function shake(at: Vector3, strength: number, seconds: number)
	local onShake = statueFx.OnShake
	if onShake then onShake(at, strength, seconds) end
end

local function chestOf(statue: TStatue): Vector3
	return (statue.Body.TransformedWorldCFrame * CFrame.new(0, 2.2, 1.2)).Position
end

-- Its Body laid over the air place, facing its world yaw, banked and leant about where it hovers: the clip's Transform
-- rides on it (a hover's Transform lifts the Body from its rest to HOVER_BODY, so the tilt is about the body itself).
local HOVER_TO_REST = CFrame.new(GargoyleCore.BODY_REST - GargoyleCore.HOVER_BODY)
local function placeBody(statue: TStatue)
	local localAt = statue.Perch:PointToObjectSpace(statue.Air)
	statue.Body.CFrame = CFrame.new(localAt + UP * statue.Lift)
		* CFrame.Angles(0, statue.Face - statue.Yaw, 0)
		* CFrame.new(GargoyleCore.HOVER_BODY)
		* CFrame.Angles(statue.Pitch + statue.Kick, 0, statue.Roll)
		* HOVER_TO_REST
		* bodyTurn(statue)
end

local function restBody(statue: TStatue)
	statue.Body.CFrame = CFrame.new(GargoyleCore.BODY_REST) * bodyTurn(statue)
end

-- Its glow as its light (the file header: never the stone's own emissive).
local function setGlow(statue: TStatue, glow: number)
	local stepped = math.floor(glow / Tune.GLOW_STEP + 0.5) * Tune.GLOW_STEP
	if stepped == statue.Glow then return end
	statue.Glow = stepped
	local brightness = (stepped - Tune.GLOW_STONE) * Tune.HEAT_LIGHT
	local light = statue.Heat
	light.Enabled = brightness > 0
	if brightness > 0 then light.Brightness = brightness end
end

local function newHeat(): PointLight
	local holder = Instance.new("Attachment")
	holder.Name = "StatueHeat"
	local made = Instance.new("PointLight")
	made.Color = gargoyleFx.AMBER
	made.Range = Tune.HEAT_RANGE
	made.Shadows = false
	made.Enabled = false
	made.Parent = holder
	holder.Parent = Workspace.Terrain
	return made
end

-- ================================================================ What the server says

-- Where a ray from `origin` along `direction` (a unit) first meets a statue standing on its plinth, within `length`:
-- a point on its outline (GargoyleCore.OUTLINE: wings and all, turned its way) its height up, a hair toward
-- `origin`, or nil; `isWornOnly` passes over the statues drawn whole. Statues are in no ray's way (they are not the
-- arena's), so an aim that should stop on one asks here: Stone Ward sends it, and the server puts its statue on the
-- side aimed at; Potion Toss heals a worn one aimed at.
function statueFx.Hit(origin: Vector3, direction: Vector3, length: number, isWornOnly: boolean?): Vector3?
	local best = length
	local shape = GargoyleCore.OUTLINE
	local count = #shape
	for _, statue in statues do
		local phase = statue.Phase
		if phase ~= "Perched" and phase ~= "Land" and phase ~= "Hit" and phase ~= "Shatter" then continue end
		if isWornOnly and statue.WornWant >= 1 then continue end
		local at = statue.At
		local c, s = math.cos(statue.Yaw), math.sin(statue.Yaw)
		-- Clipped by each side's plane (the outline's edges, its floor and its top): the ray is inside between its
		-- latest entry and earliest exit.
		local enter, leave = 0, best
		local fromFloor = origin.Y - at.Y
		if math.abs(direction.Y) < 1e-6 then
			if fromFloor < 0 or fromFloor > GargoyleCore.HEIGHT then continue end
		else
			local a, b = -fromFloor / direction.Y, (GargoyleCore.HEIGHT - fromFloor) / direction.Y
			enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
		end
		for index, corner in shape do
			if enter > leave then break end
			local nextCorner = shape[index % count + 1]
			local px, pz = corner.X * c + corner.Z * s, -corner.X * s + corner.Z * c
			local qx, qz = nextCorner.X * c + nextCorner.Z * s, -nextCorner.X * s + nextCorner.Z * c
			-- Wound from +X toward +Z, so (ez, -ex) points out of it.
			local nx, nz = qz - pz, px - qx
			local toCorner = nx * (at.X + px - origin.X) + nz * (at.Z + pz - origin.Z)
			local along = nx * direction.X + nz * direction.Z
			if math.abs(along) < 1e-9 then
				if toCorner < 0 then enter = math.huge end
			elseif along < 0 then
				enter = math.max(enter, toCorner / along)
			else
				leave = math.min(leave, toCorner / along)
			end
		end
		if enter <= leave and enter < best then best = enter end
	end

	if best >= length then return nil end
	return origin + direction * math.max(best - HIT_BACK, 0)
end

-- Statue `id` drops onto `at` (its plinth's foot) facing `yaw`, standing in perched pose `poseIndex`, landing `seconds`
-- from now as a blow reaching `reach`.
function statueFx.Drop(id: number, at: Vector3, yaw: number, poseIndex: number, seconds: number, reach: number)
	statueFx.Remove(id)
	local template = source()
	if not template then return end
	local model = template:Clone()
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true) :: MeshPart?
	local root = if mesh then mesh:FindFirstChild("Root") else nil
	local body = if root then root:FindFirstChild("Body") else nil
	local head = if body then body:FindFirstChild("Head") else nil
	if not mesh or not body or not body:IsA("Bone") or not head or not head:IsA("Bone") then
		model:Destroy()
		return
	end

	local joints, byName = {}, {}
	for _, descendant in mesh:GetDescendants() do
		if not descendant:IsA("Bone") or descendant.Name == "Root" then continue end
		joints[#joints + 1] = descendant
		byName[descendant.Name] = descendant
	end
	local statue: TStatue = {
		Id = id,
		At = at,
		Yaw = yaw,
		Perch = CFrame.new(at) * CFrame.Angles(0, yaw, 0),
		Pose = GargoyleCore.POSES[poseIndex] or GargoyleCore.POSES[1],
		Model = model,
		Heat = newHeat(),
		Animator = model:FindFirstChildWhichIsA("Animator", true),
		Blend = inertialBlend.new(joints, false),
		Joints = joints,
		ByName = byName,
		Body = body,
		Head = head,
		Tracks = {},
		Playing = nil,
		PlayingName = nil,
		FlapName = nil,
		FlapAt = -1,
		Phase = "Falling",
		Age = 0,
		Beat = 0,
		FallSeconds = math.max(seconds, 0.05),
		Reach = reach,
		Air = at,
		From = at,
		To = at,
		Seconds = 0,
		Face = yaw,
		FaceWant = yaw,
		IsLeft = true,
		Spring = at,
		Vel = Vector3.zero,
		FaceVel = 0,
		Roll = 0,
		Pitch = 0,
		DiveFrom = nil,
		IdleAge = 0,
		Glow = -1,
		GlowWant = Tune.GLOW_STONE,
		HotUntil = 0,
		HitAt = -math.huge,
		KnockWay = Vector3.zero,
		KnockAge = math.huge,
		PoseWeight = 0,
		PoseFrom = 0,
		PoseTo = 0,
		PoseAge = 0,
		PoseSeconds = 0,
		Rests = {},
		IsCrumbleDue = false,
		IsAir = false,
		SinkFrom = CFrame.identity,
		SinkDepth = 0,
		Surface = mesh:FindFirstChildWhichIsA("SurfaceAppearance"),
		Worn = 1,
		WornWant = 1,
		WornWritten = Tune.WORN_WRITE,
		AirAge = math.huge,
		IsAirFired = false,
		Kick = 0,
		KickVel = 0,
		Lift = 0,
		LiftVel = 0,
		Flare = 0,
		Eyes = {},
		IsEyesLit = false,
		Wings = boneKit("Wings", body),
		Gather = boneKit("Gather", body, Tune.GATHER_AT),
		Fall = boneKit("Fall", body),
	}
	for _, offset in Tune.EYES do
		local kit = boneKit("Eyes", head, offset)
		if kit then statue.Eyes[#statue.Eyes + 1] = kit end
	end
	model:PivotTo(statue.Perch + UP * GargoyleCore.Ward.DROP_HEIGHT)
	model.Parent = gargoyleFx.Folder()
	statues[id] = statue
	setGlow(statue, Tune.GLOW_STONE)
	-- Every clip is asked for as it comes into the world: one first loaded as it is played is still being fetched.
	for name in GargoyleCore.CLIPS do
		trackOf(statue, name)
	end
	-- Its Land's first frame is held through the fall, and let go so its Impact is the floor.
	local land = play(statue, "Land", false, 0)
	if land then land:AdjustSpeed(0) end
	local floor = gargoyleFx.Floor(at)
	gargoyleFx.Burst("Shadow", Tune.SHADOW, floor + UP * 0.05, UP)
	if seconds >= Tune.FALL_HEARD then cue("StatueFall", at + UP * GargoyleCore.Ward.DROP_HEIGHT * 0.5) end
end

local function land(statue: TStatue)
	statue.Phase = "Land"
	statue.Age = math.min(statue.FallSeconds, BEATS.LandImpact)
	statue.Beat = 0
	statue.Model:PivotTo(statue.Perch)
	local held = statue.Playing
	if held and held.Speed == 0 then held:AdjustSpeed(lastScale) end
	easePose(statue, 1, Tune.LAND_POSE, Tune.LAND_POSE_AT)
	if statue.Fall then
		for _, emitter in statue.Fall.Emitters do
			emitter:Destroy()
		end
		statue.Fall = nil
	end

	local floor = gargoyleFx.Floor(statue.At)
	gargoyleFx.Blow(floor, statue.Reach, statue.Reach * Tune.LAND_CRATER, Tune.LAND_BRICKS)
	gargoyleFx.Burst("Settle", Tune.SETTLE, floor + UP * 0.3, UP)
	gargoyleFx.Flash(floor, 0.85)
	shake(floor, Tune.LAND_SHAKE, Tune.LAND_SHAKE_SECONDS)
	cue("StatueLand", floor)

	if statue.IsCrumbleDue then
		statue.IsCrumbleDue = false
		statueFx.Crumble(statue.Id, false)
	end
end

-- Chips knocked off stone at `chest` into the faces of monsters `ids` (at most CHIPS bursts), with the bite's sound;
-- where the first of them is, nil when none is drawn.
local function throwChips(chest: Vector3, ids: { number }): Vector3?
	local bodyChest = statueFx.BodyChest
	if not bodyChest then return nil end
	local first: Vector3? = nil
	local count = 0

	for _, bodyId in ids do
		if count >= Tune.CHIPS then break end
		local at = bodyChest(bodyId)
		if not at then continue end
		count += 1
		first = first or at
		local way = at - chest
		gargoyleFx.Burst("Chips", Tune.CHIP_COUNTS, chest:Lerp(at, 0.35), if way.Magnitude > 1e-3 then way.Unit else UP)
	end

	if first then cue("StatueChip", chest) end
	return first
end

-- Monsters `ids` bit statue `id` and broke their teeth on it: chips knocked off it into their faces, and it is knocked
-- away from the first of them.
function statueFx.Bitten(id: number, ids: { number })
	local statue = statues[id]
	if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" then return end
	local chest = chestOf(statue)
	local first = throwChips(chest, ids)
	if not first then return end

	local away = (statue.At - first) * FLAT
	if away.Magnitude > 1e-3 and (statue.Phase == "Perched" or statue.Phase == "Hit" or statue.Phase == "Land") then
		statue.KnockWay = statue.Perch:VectorToObjectSpace(away.Unit)
		statue.KnockAge = 0
	end

	local now = os.clock()
	if statue.Phase ~= "Perched" and statue.Phase ~= "Hit" then return end
	if now - statue.HitAt < Tune.HIT_AGAIN then return end
	if (chest - gargoyleFx.Eye()).Magnitude > Tune.CLIP_RANGE then return end
	statue.HitAt = now
	local way = GargoyleCore.Way(statue.Yaw)
	local to = (first - statue.At) * FLAT
	local ahead = to:Dot(way)
	local left = to:Dot(Vector3.new(way.Z, 0, -way.X))
	local name = if ahead >= math.abs(left) then "Hit" elseif left >= 0 then "HitLeft" else "HitRight"
	if not play(statue, name, false, 0.06) then return end
	statue.Phase = "Hit"
	statue.Age = 0
	setGlow(statue, Tune.GLOW_BITE)
end

-- Monsters `ids` bit Gargoyle `characterId`, who is stone too: chips knocked off their chest into the biters' faces, as
-- off a statue.
function statueFx.CharacterBitten(characterId: number, ids: { number })
	local characterChest = statueFx.CharacterChest
	local chest = if characterChest then characterChest(characterId) else nil
	if chest then throwChips(chest, ids) end
end

-- The Shatter card's pose laid over its wings, arms, head and tail by `flare` of it, on their rest frames with its
-- perched pose's share (layPose's), the clip's Transform riding on top. Written only while it or that share changes
-- (layPose writes the same bones).
local SHATTER_CARD = GargoyleCore.CARDS.Shatter
local function layFlare(statue: TStatue, flare: number, isPosing: boolean)
	if flare == statue.Flare and not isPosing then return end
	statue.Flare = flare
	local weight = statue.PoseWeight
	for _, name in Tune.AIR_FLARE_BONES do
		local bone = statue.ByName[name]
		local turn = SHATTER_CARD[name]
		if not bone or not turn then continue end
		local rest = statue.Rests[bone]
		if not rest then
			rest = bone.CFrame
			statue.Rests[bone] = rest
		end
		local posed = statue.Pose[name]
		local perched = if posed and weight > 0 then CFrame.identity:Lerp(posed, weight) else CFrame.identity
		bone.CFrame = rest * perched * CFrame.identity:Lerp(turn, flare * Tune.AIR_FLARE)
	end
end

local function startShatter(statue: TStatue)
	play(statue, "Shatter", false, Tune.BLEND)
	statue.Beat = 0
	cue("StatueGather", chestOf(statue))
end

-- Statues `ids` gather and throw themselves open (their shards come with ShardsThrown), in that order, the first
-- GargoyleCore.Shatter.STATUE_GAP after their Gargoyle and each that long after the last: the server fires their
-- volleys as far apart. One on its plinth plays its clip; one awake does it over its flight's (stepAirShatter).
function statueFx.Shatter(ids: { number })
	for index, id in ids do
		local statue = statues[id]
		if not statue then continue end
		local phase = statue.Phase
		local startAge = -index * GargoyleCore.Shatter.STATUE_GAP
		if phase == "Wake" or phase == "Hover" or phase == "Fly" or phase == "Swoop" or phase == "Settle" then
			statue.AirAge = startAge
			statue.IsAirFired = false
			statue.HotUntil = BEATS.ShatterFire + Tune.HOT_AFTER
			continue
		end
		if phase ~= "Perched" and phase ~= "Hit" and phase ~= "Land" then continue end
		statue.Phase = "Shatter"
		statue.Age = startAge
		-- -1 while it waits its turn.
		statue.Beat = -1
		statue.HotUntil = BEATS.ShatterFire + Tune.HOT_AFTER
	end
end

-- Statue `id` has `share` of its health left: its stone drawn that much darker.
function statueFx.Worn(id: number, share: number)
	local statue = statues[id]
	if not statue then return end
	share = math.clamp(share, 0, 1)
	-- Healed (an Awakening, a Witch): it sheds its dark crust as it lightens.
	if share - statue.WornWant > 0.05 and statue.Phase ~= "Falling" then
		local chest = chestOf(statue)
		gargoyleFx.Burst("Wake", Tune.HEAL, chest, UP)
		cue("StatueShake", chest)
	end
	statue.WornWant = share
end

-- A shard's stone hitting something: heard at most once every HIT_CUE_GAP across every volley, so a barrage rattles
-- instead of blurring into one noise.
local function hitCue(at: Vector3)
	local now = os.clock()
	if now - hitCueAt < Tune.HIT_CUE_GAP then return end
	hitCueAt = now
	cue("ShardHit", at)
end

local function bodyHit(at: Vector3, way: Vector3)
	gargoyleFx.ShardHit(at, way)
	hitCue(at)
end

local function floorHit(at: Vector3)
	gargoyleFx.ShardHit(at + UP * 0.2, UP)
	hitCue(at)
end

-- A volley of shards: from statue `id`'s chest (0: character `ownerId`'s own), one at each body of `ids` (nearest
-- first), then the spare ones at the floor's `spots`, each GargoyleCore.Shatter.SHARD_GAP after the last, as the server
-- deals them.
function statueFx.Shards(id: number, ownerId: number, ids: { number }, spots: { Vector3 })
	local statue = statues[id]
	local characterChest = statueFx.CharacterChest
	-- Read again as each shard leaves: the chest moves through the clip.
	local fromAt: (() -> Vector3?)? = if statue
		then function(): Vector3?
			return chestOf(statue)
		end
		elseif characterChest then function(): Vector3?
			return characterChest(ownerId)
		end
		else nil
	local from = if fromAt then fromAt() else nil
	if not fromAt or not from then return end

	local tune = GargoyleCore.Shatter
	local flight, gap = tune.FLIGHT, tune.SHARD_GAP
	local bodyChest = statueFx.BodyChest
	for index, bodyId in ids do
		local last: Vector3? = nil
		gargoyleFx.Shard(fromAt, function(): Vector3?
			local at = if bodyChest then bodyChest(bodyId) else nil
			last = at or last
			return last
		end, (index - 1) * gap, flight, bodyHit)
	end
	for index, spot in spots do
		gargoyleFx.Shard(fromAt, function(): Vector3?
			return spot
		end, (#ids + index - 1) * gap, flight, floorHit)
	end
	if statue then
		local throwing = (#ids + #spots - 1) * gap
		local age = if statue.AirAge < math.huge then statue.AirAge else statue.Age
		statue.HotUntil = math.max(statue.HotUntil, age + throwing + Tune.HOT_AFTER)
	end
	cue("ShardsThrown", from)
end

-- Statues `ids` come alive, each GargoyleCore.Awake.STAGGER after the last.
function statueFx.Wake(ids: { number })
	for index, id in ids do
		local statue = statues[id]
		if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" or statue.Phase == "Falling" then
			continue
		end
		statue.Phase = "Wake"
		statue.Age = -(index - 1) * GargoyleCore.Awake.STAGGER
		statue.Beat = 0
		statue.Air = statue.At
		statue.Spring = statue.At
		statue.To = statue.At
		statue.Vel = Vector3.zero
		statue.Face = statue.Yaw
		statue.FaceWant = statue.Yaw
		statue.FaceVel = 0
		statue.Roll = 0
		statue.Pitch = 0
	end
end

local function startWake(statue: TStatue)
	play(statue, "Wake", false, Tune.BLEND)
	easePose(statue, 0, Tune.WAKE_POSE, 0)
	statue.IsEyesLit = true
end

-- An awake statue flies to over `to` in `seconds`, from where this client draws it (the server's start is where it
-- stopped there: taking it would be a jump).
function statueFx.Fly(id: number, _: Vector3, to: Vector3, seconds: number)
	local statue = statues[id]
	if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" then return end
	if statue.Phase ~= "Fly" then play(statue, "Fly", true, Tune.AIR_BLEND) end
	statue.Phase = "Fly"
	statue.Age = 0
	statue.From = statue.Spring
	statue.To = to
	statue.Seconds = math.max(seconds, 0.05)
	local way = (to - statue.Spring) * FLAT
	if way.Magnitude > 0.5 then statue.FaceWant = GargoyleCore.Yaw(way.Unit) end
	cue("StatueWings", statue.Spring + UP * GargoyleCore.HOVER_BODY.Y)
end

-- An awake statue swoops onto `to` from where this client draws it, its landing reaching `reach`, down on its left
-- hand or right.
function statueFx.Swoop(id: number, _: Vector3, to: Vector3, isLeft: boolean, reach: number)
	local statue = statues[id]
	if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" then return end
	play(statue, if isLeft then "SwoopLeft" else "SwoopRight", false, Tune.AIR_BLEND)
	statue.Phase = "Swoop"
	statue.Age = 0
	statue.Beat = 0
	statue.From = statue.Spring
	statue.To = to
	statue.Reach = reach
	statue.IsLeft = isLeft
	statue.DiveFrom = nil
	local way = (to - statue.Spring) * FLAT
	if way.Magnitude > 0.5 then statue.FaceWant = GargoyleCore.Yaw(way.Unit) end
end

-- An awake statue sits back down on its plinth and is stone again.
function statueFx.Settle(id: number)
	local statue = statues[id]
	if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" then return end
	play(statue, "Settle", false, Tune.AIR_BLEND)
	statue.Phase = "Settle"
	statue.Age = 0
	statue.Beat = 0
	statue.From = statue.Air
	statue.To = statue.At
	statue.FaceWant = statue.Yaw
end

-- Its eyes stop throwing; their bones stay for the next wake (the file header).
local function dropEyes(statue: TStatue)
	statue.IsEyesLit = false
end

-- Statue `id` breaks, on its plinth or in the air (where this client draws it says which); `isQuiet`, it only sinks
-- away.
function statueFx.Crumble(id: number, isQuiet: boolean)
	local statue = statues[id]
	if not statue or statue.Phase == "Crumble" or statue.Phase == "Fading" then return end
	if isQuiet then
		statue.Phase = "Fading"
		statue.Age = 0
		statue.SinkFrom = statue.Model:GetPivot()
		local rise = statue.Body.TransformedWorldCFrame.Position.Y - statue.Perch.Y - GargoyleCore.BODY_REST.Y
		statue.SinkDepth = Tune.SINK_DEPTH + math.max(rise, 0)
		statue.GlowWant = 0
		dropEyes(statue)
		return
	end
	if statue.Phase == "Falling" then
		statue.IsCrumbleDue = true
		return
	end
	statue.AirAge = math.huge
	statue.Kick, statue.KickVel, statue.Lift, statue.LiftVel = 0, 0, 0, 0
	layFlare(statue, 0, false)
	local phase, age = statue.Phase, statue.Age
	statue.IsAir = phase == "Hover"
		or phase == "Fly"
		or phase == "Swoop"
		or (phase == "Wake" and age >= BEATS.WakeLeap)
		or (phase == "Settle" and age < BEATS.SettleTouch)
	play(statue, if statue.IsAir then "CrumbleAir" else "Crumble", false, 0.08)
	statue.From = statue.Air
	statue.To = statue.Air
	local off = (statue.Air - statue.At) * FLAT
	if statue.IsAir and off.Magnitude < Tune.CLEAR then
		local way = if off.Magnitude > 0.5 then off.Unit else GargoyleCore.Way(statue.Face)
		statue.To = statue.At + way * Tune.CLEAR + UP * (statue.Air.Y - statue.At.Y)
	end
	statue.Phase = "Crumble"
	statue.Age = 0
	statue.Beat = 0
	statue.GlowWant = 0
	dropEyes(statue)
	shake(chestOf(statue), 1.4, 0.3)
end

-- Gone at once.
function statueFx.Remove(id: number)
	local statue = statues[id]
	if not statue then return end
	statues[id] = nil
	statue.Blend:Cancel()
	statue.Model:Destroy()
	local holder = statue.Heat.Parent
	if holder then holder:Destroy() end
end

-- ================================================================ The frame

-- Each beat of `statue`'s clip crossed this frame, once: `beats` in order, `run` called with its index.
local function crossBeats(statue: TStatue, beats: { number }, run: (index: number) -> ())
	while statue.Beat < #beats and statue.Age >= beats[statue.Beat + 1] do
		statue.Beat += 1
		run(statue.Beat)
	end
end

-- Whether the clip went past one of `beats` (its own seconds, each told `lead` early) between `last` and `now`. A
-- looped clip's beats wrap round its `length` (one told early lands at its end); a one-shot's (`length` 0) do not.
local function crossed(beats: { number }, lead: number, last: number, now: number, length: number): boolean
	local isWrapped = length > 0 and now < last
	for _, beat in beats do
		local at = if length > 0 then (beat - lead) % length else beat - lead
		local isCrossed = if isWrapped then at > last or at <= now else at > last and at <= now
		if isCrossed then return true end
	end
	return false
end

-- A flap each time the clip playing crosses one of its wingbeats (GargoyleCore.FLAPS: its downstroke at its fastest),
-- FLAP_LEAD early, and its downwash as that downstroke ends (GargoyleCore.GUSTS: the floor's dust blown out under it,
-- grit off its wings), read off the track itself so a looped clip's beats stay on its wings whatever restarted it.
local function stepFlaps(statue: TStatue)
	local playing, name = statue.Playing, statue.PlayingName
	local beats = if name then GargoyleCore.FLAPS[name] else nil
	local gusts = if name then GargoyleCore.GUSTS[name] else nil
	if not playing or not beats or not gusts then
		statue.FlapName = nil
		return
	end
	local now = playing.TimePosition
	local last = if statue.FlapName == name then statue.FlapAt else -1
	statue.FlapName = name
	statue.FlapAt = now
	local length = if playing.Looped then playing.Length else 0

	local body = statue.Air + UP * GargoyleCore.HOVER_BODY.Y
	if crossed(gusts, 0, last, now, length) then
		gargoyleFx.Burst("Wings", Tune.GUST_GRIT, body, UP)
		wingsFx.Downwash(statue.Air, Tune.GUST, Tune.GUST_SIZE)
	end
	if statue.Phase == "Fly" and statue.Age < Tune.FLY_QUIET then return end
	if crossed(beats, Tune.FLAP_LEAD, last, now, length) then cue("StatueFlap", body) end
end

local WAKE_BEATS = { BEATS.WakeCrack, BEATS.WakeShake, BEATS.WakeRoar, BEATS.WakeLeap }
local SWOOP_BEATS = { BEATS.SwoopDive, BEATS.SwoopImpact, BEATS.SwoopClaw, BEATS.SwoopRoar, BEATS.SwoopLeap }
local SETTLE_BEATS = { BEATS.SettleTouch, BEATS.SettleHand, BEATS.SettleHand2, BEATS.SettleStone }
local CRUMBLE_BEATS = { BEATS.CrumbleBreak, BEATS.CrumbleDown }
local AIR_BEATS = { BEATS.CrumbleAirImpact, BEATS.CrumbleAirDown }

local function roar(statue: TStatue, strength: number)
	local head = statue.Head.TransformedWorldCFrame
	gargoyleFx.Burst("Roar", Tune.ROAR, (head * CFrame.new(0, 0.4, 1.6)).Position, head.LookVector)
	statue.GlowWant = Tune.GLOW_ROAR
	shake(head.Position, Tune.ROAR_SHAKE * strength, 0.5)
	cue("StatueRoar", head.Position)
end

-- Template Wake thrown at each of WAKE_BONES as drawn.
local function throwWake(statue: TStatue, counts: { [string]: NumberRange })
	for _, name in Tune.WAKE_BONES do
		local bone = if name == "Body" then statue.Body else statue.ByName[name]
		if bone then gargoyleFx.Burst("Wake", counts, bone.TransformedWorldCFrame.Position, UP) end
	end
end

local function stepWake(statue: TStatue)
	crossBeats(statue, WAKE_BEATS, function(beat: number)
		local chest = chestOf(statue)
		if beat == 1 then
			throwWake(statue, Tune.WAKE_CRACK)
			gargoyleFx.Flash(chest, 0.8)
			statue.GlowWant = Tune.GLOW_AWAKE
			cue("StatueCrack", chest)
		elseif beat == 2 then
			throwWake(statue, Tune.WAKE_SHAKE)
			cue("StatueShake", chest)
		elseif beat == 3 then
			roar(statue, 1)
		else
			local floor = gargoyleFx.Floor(statue.At)
			gargoyleFx.Burst("Settle", Tune.SETTLE, floor + UP * 0.3, UP)
			gargoyleFx.Shock(floor, 6)
			statue.GlowWant = Tune.GLOW_AWAKE
			cue("StatueLeap", floor)
		end
	end)
	if statue.Age >= LENGTHS.Wake - Tune.CUT then
		statue.Phase = "Hover"
		statue.Age = 0
		play(statue, "Hover", true, Tune.AIR_BLEND)
	end
end

local function stepSwoop(statue: TStatue)
	crossBeats(statue, SWOOP_BEATS, function(beat: number)
		if beat == 1 then
			cue("StatueDive", statue.Air + UP * GargoyleCore.HOVER_BODY.Y)
		elseif beat == 2 then
			local floor = gargoyleFx.Floor(statue.To)
			gargoyleFx.Blow(floor, statue.Reach, statue.Reach * Tune.SWOOP_CRATER, Tune.SWOOP_BRICKS)
			gargoyleFx.Flash(floor, 1)
			shake(floor, Tune.SWOOP_SHAKE, Tune.LAND_SHAKE_SECONDS)
			cue("StatueSlam", floor)
		elseif beat == 3 then
			local side = if statue.IsLeft then 1 else -1
			local claws = CFrame.new(statue.Air)
				* CFrame.Angles(0, statue.Face, 0)
				* Vector3.new(Tune.CLAWS.X * side, 0, Tune.CLAWS.Z)
			gargoyleFx.Crater(gargoyleFx.Floor(claws), Tune.CLAW_CRATER, 1.2)
			gargoyleFx.Bricks(claws, 5)
		elseif beat == 4 then
			roar(statue, 0.6)
		else
			local floor = gargoyleFx.Floor(statue.Air)
			gargoyleFx.Burst("Settle", Tune.SETTLE, floor + UP * 0.3, UP)
			statue.GlowWant = Tune.GLOW_AWAKE
			cue("StatueLeap", floor)
		end
	end)
	if statue.Age >= LENGTHS.Swoop - Tune.CUT then
		statue.Phase = "Hover"
		statue.Age = 0
		statue.IdleAge = 0
		play(statue, "Hover", true, Tune.AIR_BLEND)
	end
end

local function stepSettle(statue: TStatue)
	crossBeats(statue, SETTLE_BEATS, function(beat: number)
		local floor = gargoyleFx.Floor(statue.At)
		if beat == 1 then
			gargoyleFx.Burst("Settle", Tune.SETTLE, floor + UP * 0.3, UP)
			shake(floor, 0.8, 0.25)
			cue("StatueSettle", floor)
		elseif beat == 3 then
			easePose(statue, 1, Tune.SETTLE_POSE, 0)
		elseif beat == 4 then
			statue.GlowWant = Tune.GLOW_STONE
			dropEyes(statue)
		end
	end)
	if statue.Age >= LENGTHS.Settle - Tune.CUT then
		statue.Air = statue.At
		statue.Spring = statue.At
		statue.Face = statue.Yaw
		statue.Roll = 0
		statue.Pitch = 0
		restBody(statue)
		perch(statue)
	end
end

local function stepCrumble(statue: TStatue)
	if statue.IsAir and statue.To ~= statue.From then
		local share = math.clamp(statue.Age / Tune.CLEAR_SECONDS, 0, 1)
		statue.Air = statue.From:Lerp(statue.To, share * share * (3 - 2 * share))
		placeBody(statue)
		if share >= 1 then statue.From = statue.To end
	end
	local beats = if statue.IsAir then AIR_BEATS else CRUMBLE_BEATS
	crossBeats(statue, beats, function(beat: number)
		if beat ~= 1 then return end
		local at = if statue.IsAir then gargoyleFx.Floor(statue.Air) + UP * 1.5 else chestOf(statue)
		gargoyleFx.Burst("Crumble", Tune.CRUMBLE, at, UP)
		gargoyleFx.Bricks(gargoyleFx.Floor(if statue.IsAir then statue.Air else statue.At), Tune.CRUMBLE_BRICKS)
		gargoyleFx.Flash(at, 0.7)
		cue("StatueCrumble", at)
	end)
	local length = if statue.IsAir then LENGTHS.CrumbleAir else LENGTHS.Crumble
	local playing = statue.Playing
	if playing and playing.Speed ~= 0 and statue.Age >= length - Tune.CUT then
		-- Its last frame held from here on, well before the end: a clip that runs out stops, and its body stands
		-- whole again (the user saw it get up before it sank). The pieces lie still on the plinth and the floor.
		if playing.Length > 0 then playing.TimePosition = math.max(playing.Length - 0.02, 0) end
		playing:AdjustSpeed(0)
	end
	local sinkAt = (if statue.IsAir then BEATS.CrumbleAirDown else BEATS.CrumbleDown) + Tune.SINK_AFTER
	if statue.Age < sinkAt then return end
	if statue.Beat < #beats + 1 then
		statue.Beat = #beats + 1
		local top = statue.At + UP * Tune.PLINTH_TOP
		gargoyleFx.Burst("Crumble", Tune.PLINTH, top, UP)
		gargoyleFx.Bricks(gargoyleFx.Floor(statue.At), Tune.PLINTH_BRICKS)
		cue("PlinthCrumble", top)
	end
	local share = math.clamp((statue.Age - sinkAt) / Tune.SINK, 0, 1)
	statue.Model:PivotTo(statue.Perch - UP * (Tune.SINK_DEPTH * share * share))
	if share >= 1 then statueFx.Remove(statue.Id) end
end

-- An awake statue's place over the floor, its facing and its tilt this frame (Air, Face, Roll, Pitch). Where it wants
-- to be is the phase's: on its plinth waking; along its flight at an even pace (the spring eases it off and on); round
-- where it waits hovering; and over its plinth settling. A swoop's dive is exact, from wherever the dive starts to the
-- spot on the clip's own travel, so its feet meet the floor where and when the blow is dealt.
local function stepFlight(statue: TStatue, dt: number)
	local phase, age = statue.Phase, statue.Age
	dt = math.min(dt, 0.05)
	local follow = Tune.FOLLOW
	local goal = statue.To
	local exact: Vector3? = nil
	if phase == "Wake" then
		exact = statue.At
	elseif phase == "Fly" then
		goal = statue.From:Lerp(statue.To, math.clamp(age / statue.Seconds, 0, 1))
	elseif phase == "Hover" then
		statue.IdleAge += dt
		local t = statue.IdleAge
		local drift = math.min(t, 1)
		goal = statue.To + Vector3.new(math.sin(t * 1.9), 0, math.sin(t * 1.37)) * (Tune.DRIFT * drift)
	elseif phase == "Swoop" then
		if age >= BEATS.SwoopDive then
			statue.DiveFrom = statue.DiveFrom or statue.Spring
			exact = (statue.DiveFrom :: Vector3):Lerp(statue.To, GargoyleCore.SwoopTravel(age))
		else
			goal = statue.From
		end
	elseif phase == "Settle" then
		follow = Tune.SETTLE_FOLLOW
		goal = statue.At
	end

	if exact then
		local moved = (exact - statue.Spring) / math.max(dt, 1e-3)
		statue.Vel = if moved.Magnitude > Tune.SPEED_MOST then moved.Unit * Tune.SPEED_MOST else moved
		statue.Spring = exact
	else
		local pull = (goal - statue.Spring) * (follow * follow) - statue.Vel * (2 * follow)
		local vel = statue.Vel + pull * dt
		statue.Vel = if vel.Magnitude > Tune.SPEED_MOST then vel.Unit * Tune.SPEED_MOST else vel
		statue.Spring += statue.Vel * dt
	end
	statue.Air = statue.Spring
	if phase == "Settle" then
		-- Over its plinth by its Touch, whatever the spring still owes.
		local share = math.clamp(age / BEATS.SettleTouch, 0, 1)
		statue.Air = statue.Spring:Lerp(statue.At, share * share * (3 - 2 * share))
	end

	-- Its facing: where it flies, or the way it drifts when it drifts fast enough, sprung.
	local flat = statue.Vel * FLAT
	if phase == "Hover" and flat.Magnitude > 4 then statue.FaceWant = GargoyleCore.Yaw(flat.Unit) end
	local turn = (statue.FaceWant - statue.Face + math.pi) % (2 * math.pi) - math.pi
	statue.FaceVel += (turn * Tune.TURN * Tune.TURN - statue.FaceVel * 2 * Tune.TURN) * dt
	statue.Face += statue.FaceVel * dt

	-- Banked into its turn and its sideways drift, leant into its speed; upright on and near the floor.
	local upright = 1
	if phase == "Wake" then
		upright = 0
	elseif phase == "Swoop" then
		upright = if age < BEATS.SwoopDive
			then 1 - age / BEATS.SwoopDive
			elseif age < BEATS.SwoopLeap then 0
			else math.clamp((age - BEATS.SwoopLeap) / 0.4, 0, 1)
	elseif phase == "Settle" then
		upright = math.clamp(1 - age / 0.5, 0, 1)
	end
	local ahead = GargoyleCore.Way(statue.Face)
	local left = Vector3.new(ahead.Z, 0, -ahead.X)
	local most = Tune.TILT_MOST
	local roll = math.clamp(-(statue.FaceVel * Tune.BANK + flat:Dot(left) * Tune.BANK_DRIFT), -most, most)
	local pitch = math.clamp(flat:Dot(ahead) * Tune.LEAN, -0.15, most)
	local ease = math.min(Tune.TILT_EASE * dt, 1)
	statue.Roll += (roll * upright - statue.Roll) * ease
	statue.Pitch += (pitch * upright - statue.Pitch) * ease
end

-- A bite's knock on its Body, over its clip (the Animator keys the Transform; the knock moves where the Body rests):
-- out away from the biter and back, tipping with it, rung down to nothing. Its rest written back once it is over.
local function stepKnock(statue: TStatue, dt: number)
	if statue.KnockAge >= Tune.KNOCK_SECONDS then return end
	statue.KnockAge += dt
	local t = statue.KnockAge
	if t >= Tune.KNOCK_SECONDS then
		restBody(statue)
		return
	end
	local off = Tune.KNOCK * math.sin(t * Tune.KNOCK_RING) * math.exp(-Tune.KNOCK_DAMP * t)
	local way = statue.KnockWay
	local axis = UP:Cross(way)
	local tip = if axis.Magnitude > 1e-3 then CFrame.fromAxisAngle(axis.Unit, off * Tune.KNOCK_TIP) else CFrame.identity
	statue.Body.CFrame = CFrame.new(GargoyleCore.BODY_REST + way * off) * bodyTurn(statue) * tip
end

-- A Shatter in the air, over whatever clip it flies on: it hunches and sinks as it gathers (its Gather kit drawing in,
-- its glow climbing), and on Fire is kicked back and up on its springs as its burst goes off, its wings thrown open,
-- the air it throws blowing the floor under it; then it rings back into its flight.
local function stepAirShatter(statue: TStatue, dt: number, isPosing: boolean)
	local age = statue.AirAge
	if age == math.huge and statue.Kick == 0 and statue.Lift == 0 then return end
	if age < math.huge then
		age += dt
		statue.AirAge = age
	end

	local fire = BEATS.ShatterFire
	local kickWant, liftWant = 0, 0
	if age >= 0 and age < fire then
		local share = age / fire
		local eased = share * share * (3 - 2 * share)
		kickWant, liftWant = Tune.AIR_HUNCH * eased, -Tune.AIR_SINK * eased
		feed(statue.Gather, Tune.GATHER_RATE, dt, 1)
		statue.GlowWant = Tune.GLOW_STONE + (Tune.GLOW_SHATTER - Tune.GLOW_STONE) * share
	elseif age >= fire and age < math.huge then
		if not statue.IsAirFired then
			statue.IsAirFired = true
			statue.KickVel -= Tune.AIR_KICK
			statue.LiftVel += Tune.AIR_LIFT
			local chest = chestOf(statue)
			gargoyleFx.Burst("Burst", Tune.BURST, chest, UP)
			gargoyleFx.Flash(chest, 1.2)
			local floor = gargoyleFx.Floor(statue.Air)
			wingsFx.Downwash(statue.Air, Tune.AIR_GUST, Tune.GUST_SIZE)
			gargoyleFx.Shock(floor, Tune.AIR_SHOCK, 0.06)
			gargoyleFx.Burst("Wings", Tune.GUST_GRIT, chest, UP)
			shake(chest, 1.6, 0.35)
			cue("StatueShatter", chest)
		end
		statue.GlowWant = if age < statue.HotUntil
			then Tune.GLOW_SHATTER
			elseif statue.IsEyesLit then Tune.GLOW_AWAKE
			else Tune.GLOW_STONE
		local after = age - fire
		local flare = if after < Tune.AIR_FLARE_IN
			then after / Tune.AIR_FLARE_IN
			elseif after < Tune.AIR_FLARE_IN + Tune.AIR_FLARE_HOLD then 1
			else 1 - (after - Tune.AIR_FLARE_IN - Tune.AIR_FLARE_HOLD) / Tune.AIR_FLARE_OUT
		flare = math.clamp(flare, 0, 1)
		layFlare(statue, flare * flare * (3 - 2 * flare), isPosing)
		if flare <= 0 then statue.AirAge = math.huge end
	end

	-- Sprung, so the hunch eases in, the kick swings past upright and rings back; at rest once both are spent.
	local omega = Tune.AIR_SPRING
	local step = math.min(dt, 1 / 30)
	statue.KickVel += ((kickWant - statue.Kick) * omega * omega - statue.KickVel * 2 * Tune.AIR_DAMP * omega) * step
	statue.Kick += statue.KickVel * step
	statue.LiftVel += ((liftWant - statue.Lift) * omega * omega - statue.LiftVel * 2 * Tune.AIR_DAMP * omega) * step
	statue.Lift += statue.LiftVel * step
	local motion = math.abs(statue.Kick)
		+ math.abs(statue.Lift)
		+ (math.abs(statue.KickVel) + math.abs(statue.LiftVel)) * 0.05
	if statue.AirAge == math.huge and motion < 1e-3 then
		statue.Kick, statue.KickVel, statue.Lift, statue.LiftVel = 0, 0, 0, 0
	end
end

-- Its wear eased to what it was told, darker the less health is left, written in steps.
local function stepWorn(statue: TStatue, dt: number)
	local want, worn = statue.WornWant, statue.Worn
	if want == worn then return end
	local rate = if want > worn then Tune.WORN_HEAL else Tune.WORN_EASE
	worn += (want - worn) * math.min(rate * dt, 1)
	if math.abs(want - worn) < 1e-3 then worn = want end
	statue.Worn = worn
	local step = math.floor(worn * Tune.WORN_WRITE + 0.5)
	local surface = statue.Surface
	if step == statue.WornWritten or not surface then return end
	statue.WornWritten = step
	surface.Color = Tune.WORN_DARK:Lerp(Tune.WORN_WHOLE, step / Tune.WORN_WRITE)
end

-- Its glow eases to where it is wanted, quickly up and slowly down; its light, while lit, rides its chest.
local function stepGlow(statue: TStatue, dt: number)
	local glow = if statue.Glow < 0 then statue.GlowWant else statue.Glow
	local rate = if statue.GlowWant > glow then 14 else 2.5
	setGlow(statue, glow + (statue.GlowWant - glow) * math.min(rate * dt, 1))
	local heat = statue.Heat
	if heat.Enabled then (heat.Parent :: Attachment).WorldPosition = chestOf(statue) end
end

local function stepStatue(statue: TStatue, dt: number)
	local phase = statue.Phase
	statue.Age += dt
	if phase == "Falling" then
		local share = math.clamp(statue.Age / statue.FallSeconds, 0, 1)
		statue.Model:PivotTo(statue.Perch + UP * (GargoyleCore.Ward.DROP_HEIGHT * (1 - share * share)))
		feed(statue.Fall, Tune.FALL_RATE, dt, 1)
		-- Its Land is let go a tenth of a second before the floor, so its Impact is the floor.
		local held = statue.Playing
		if held and held.Speed == 0 and statue.Age >= statue.FallSeconds - BEATS.LandImpact then
			held:AdjustSpeed(lastScale)
		end
		if share >= 1 then land(statue) end
		return
	elseif phase == "Land" or phase == "Hit" or phase == "Shatter" then
		local length = if phase == "Land" then LENGTHS.Land elseif phase == "Hit" then LENGTHS.Hit else LENGTHS.Shatter
		if phase == "Shatter" then
			if statue.Beat < 0 and statue.Age >= 0 then startShatter(statue) end
			if statue.Beat == 0 then
				feed(statue.Gather, Tune.GATHER_RATE, dt, 1)
				statue.GlowWant = Tune.GLOW_STONE
					+ (Tune.GLOW_SHATTER - Tune.GLOW_STONE) * math.clamp(statue.Age / BEATS.ShatterFire, 0, 1)
			end
			if statue.Beat == 0 and statue.Age >= BEATS.ShatterFire then
				statue.Beat = 1
				local chest = chestOf(statue)
				gargoyleFx.Burst("Burst", Tune.BURST, chest, UP)
				gargoyleFx.Flash(chest, 1.1)
				shake(chest, 1.4, 0.3)
				cue("StatueShatter", chest)
			end
			if statue.Beat == 1 then
				statue.GlowWant = if statue.Age < statue.HotUntil then Tune.GLOW_SHATTER else Tune.GLOW_STONE
			end
		end
		if statue.Age >= length - Tune.CUT then perch(statue) end
	elseif phase == "Perched" then
		statue.GlowWant = Tune.GLOW_STONE
	elseif phase == "Wake" then
		if statue.Age >= 0 and statue.Beat == 0 and statue.PlayingName ~= "Wake" then startWake(statue) end
		if statue.Age >= 0 then stepWake(statue) end
	elseif phase == "Fly" then
		if statue.Age >= statue.Seconds + 0.15 then
			cue("StatueBrake", statue.Air + UP * GargoyleCore.HOVER_BODY.Y)
			statue.Phase = "Hover"
			statue.Age = 0
			statue.IdleAge = 0
			play(statue, "Hover", true, Tune.AIR_BLEND)
		end
	elseif phase == "Swoop" then
		stepSwoop(statue)
	elseif phase == "Settle" then
		stepSettle(statue)
	elseif phase == "Crumble" then
		stepCrumble(statue)
		-- Sunk away, it is gone and its light with it.
		if statues[statue.Id] then stepGlow(statue, dt) end
		return
	elseif phase == "Fading" then
		local share = math.clamp(statue.Age / Tune.FADE, 0, 1)
		statue.Model:PivotTo(statue.SinkFrom - UP * (statue.SinkDepth * share * share))
		if share >= 1 then
			statueFx.Remove(statue.Id)
			return
		end
		stepGlow(statue, dt)
		return
	end

	-- Its pose's ease, every phase it can run in; the Body takes it with whatever places it.
	local isPosing = stepPose(statue, dt)
	stepAirShatter(statue, dt, isPosing)
	if phase == "Perched" or phase == "Hit" or phase == "Land" or phase == "Shatter" or phase == "Settle" then
		if statue.KnockAge < Tune.KNOCK_SECONDS then
			stepKnock(statue, dt)
		elseif isPosing and phase ~= "Settle" then
			restBody(statue)
		end
	end
	local isAwake = phase == "Wake" or phase == "Hover" or phase == "Fly" or phase == "Swoop" or phase == "Settle"
	if isAwake then
		stepFlight(statue, dt)
		placeBody(statue)
		local speed = if phase == "Fly" or phase == "Swoop" then 1 else 0.35
		feed(statue.Wings, Tune.WINGS_RATE, dt, speed)
		stepFlaps(statue)
		if statue.IsEyesLit then
			for _, kit in statue.Eyes do
				feed(kit, Tune.EYES_RATE, dt, 1)
			end
		end
	end

	stepWorn(statue, dt)
	stepGlow(statue, dt)
end

-- Once a frame, whichever of the kinds calls it first: `dt` is the match's seconds since the last.
function statueFx.Step(dt: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	gargoyleFx.Step(TimeCore.TimeScale)
	local scale = TimeCore.TimeScale
	if scale ~= lastScale then
		lastScale = scale
		for _, statue in statues do
			local playing = statue.Playing
			if playing and playing.Speed ~= 0 then playing:AdjustSpeed(scale) end
		end
	end
	for _, statue in statues do
		stepStatue(statue, dt)
	end
end

return statueFx
