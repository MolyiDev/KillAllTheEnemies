-- The Mandrake's spitter shoulders (make_spitters.py's groups, exported as RightHead / RightJaw / LeftHead / LeftJaw:
-- each head turns on its neck, each jaw on its hinge inside its head; RightArm / LeftArm stay still): two pods that
-- breathe, twitch, snap at their wearer's kills and play the class's casts (Cue), never in step, their sap glowing.
-- Every angle stays inside make_spitters.py's JOINT_LIMITS (eased toward them; the jaw opens past OPEN only as far as
-- its head is lifted), and an arm raised past SWING_LIFTED holds both at rest (its check_swing). What they throw is in
-- the look's painted sap (GlowOf); their sounds are the Abilities group's Spitter cues, silent until there.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bogFx = require(script.Parent.Parent.Parent.Utils.bogFx)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local fxPaint = require(script.Parent.Parent.Parent.Utils.fxPaint)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

local BITE = BogCore.Bite
local D = math.pi / 180

local Tune = table.freeze({
	-- make_spitters.py JOINT_LIMITS (radians): the head's nose up, down and either side on its neck; the jaw open past
	-- its rest alone, and shut from it (onto the upper teeth). Lifted, the jaw may open as much again as the head is.
	UP = 14 * D,
	DOWN = 5 * D,
	YAW = 14 * D,
	OPEN = 10 * D,
	SHUT = 20 * D,
	-- An arm turned this far forward about the shoulder starts taking both its head and its jaw back to rest, all of it
	-- by SWING_LIFTED (check_swing: clear at the limits up to there).
	SWING_FROM = 120,
	SWING_LIFTED = 135,
	-- The springs (radians a second) and damping: the head soft enough to overshoot once and wobble back (a pod on a
	-- stalk), the jaw stiff; a jaw shut onto the teeth bounces this share of its speed back open (the clack).
	HEAD_SPRING = 15,
	HEAD_DAMPING = 0.5,
	JAW_SPRING = 36,
	JAW_DAMPING = 0.7,
	JAW_BOUNCE = 0.38,
	-- A spring may run this many times past its limit: what is shown eases toward the limit instead.
	OVERRUN = 1.6,
	-- Breath: each head's own rate (turns a second, wandering BREATH_WANDER of it), its nose rising this much and its
	-- jaw parting this much on each breath in. The frenzy (Overgrowth) breathes FRENZY_BREATH times as fast.
	BREATH_HZ = { 0.23, 0.29 },
	BREATH_WANDER = 0.15,
	BREATH_PITCH = 1.6 * D,
	BREATH_JAW = 3.5 * D,
	FRENZY_BREATH = 2.4,
	-- The gait: walking this fast (studs a second) is a full walk, eased in this fast; each head bobs this much at
	-- STEP_HZ a stud a second, the two out of step as the arms swing.
	WALK_SPEED = 16,
	WALK_EASE = 4,
	BOB = 2.6 * D,
	STEP_HZ = 1 / 9,
	-- A turn of the body is taken back off each head's yaw by this share: it keeps looking where it looked and swings
	-- after. Going up (studs a second) dips the noses, coming down lifts them: this much at AIR_SPEED.
	INERTIA = 0.7,
	AIR = 4 * D,
	AIR_SPEED = 35,
	-- Coming down faster than LAND_SPEED and stopping slams the noses down (radians a second per stud a second of the
	-- fall) and knocks the jaws open.
	LAND_SPEED = 10,
	LAND_SLAM = 0.09,
	LAND_JAW = 0.12,
	-- A kill: the head on its side (the other if that one is still at its last) turns toward it and snaps: the jaw thrown
	-- open over SNAP_OPEN, slammed shut over SNAP_SHUT (aimed past the teeth so it hits them fast), the nose reared
	-- SNAP_REAR then lunged SNAP_LUNGE; the turn held to SNAP_HOLD and let go by SNAP_LET. A head snaps at most once a
	-- SNAP_GAP. Sap squirts out on the bite and the glow flares SNAP_FLARE.
	SNAP_OPEN = 0.07,
	SNAP_SHUT = 0.09,
	SNAP_REAR = 6 * D,
	SNAP_LUNGE = -5 * D,
	SNAP_HOLD = 0.4,
	SNAP_LET = 0.75,
	SNAP_GAP = 0.3,
	SNAP_FLARE = 0.6,
	SNAP_PRESS = 4 * D,
	-- How far a snap turns toward its kill at most (inside the limits, so the bite's own rear and lunge show).
	SNAP_YAW = 11 * D,
	SNAP_UP = 7 * D,
	SNAP_DOWN = 3 * D,
	-- Idle: each head does something every TWITCH_EVERY seconds (FRENZY_EVERY in a frenzy, which only snaps): a sniff
	-- (two quick lifts of SNIFF), a glance to the front or back (GLANCE, held GLANCE_HOLD), a clack (the jaw parted
	-- CLACK and snapped shut) or a yawn (YAWN of the head lifted and the jaw let open as far as that allows).
	TWITCH_EVERY = Vector2.new(2.4, 6),
	FRENZY_EVERY = Vector2.new(0.35, 0.9),
	SNIFF = 4 * D,
	GLANCE = 11 * D,
	GLANCE_HOLD = 0.9,
	CLACK = 7 * D,
	YAWN = 7 * D,
	-- A blow worth `share` of the health ducks both noses and shuts both jaws (full at FLINCH_FULL), let go over
	-- FLINCH_SECONDS; past HISS_SHARE they hiss.
	FLINCH_FULL = 0.25,
	FLINCH_SECONDS = 0.45,
	FLINCH_KICK = 5,
	HISS_SHARE = 0.08,
	-- The class's casts: the left head comes in CUE_LAG seconds after the right (never in step). Toss: the throwing
	-- (right) head shrieks wide over TOSS seconds, the other with TOSS_OTHER of it. Big Bite is BogCore.Bite's beats.
	-- Overgrowth: a roar of ROAR seconds, the jaws chattering CHATTER at CHATTER_HZ and the heads shaking SHAKE at
	-- SHAKE_HZ, then a frenzy until it ends.
	CUE_LAG = 0.04,
	TOSS = 0.55,
	TOSS_OTHER = 0.5,
	ROAR = 0.95,
	CHATTER = 2.2 * D,
	CHATTER_HZ = 17,
	SHAKE = 3 * D,
	SHAKE_HZ = 9,
	QUIVER = 1.5 * D,
	QUIVER_HZ = 14,
	-- The glow: the model's own strength (build_models.luau's Sap), breathing BREATH_GLOW of it, flared to
	-- 1 + FLARE_GLOW times it and fading at FLARE_FADE a second; FRENZY_GLOW times it through Overgrowth; written past
	-- GLOW_STEP of change.
	BREATH_GLOW = 0.18,
	FLARE_GLOW = 1.6,
	FLARE_FADE = 5,
	FRENZY_GLOW = 1.7,
	GLOW_STEP = 0.04,
	-- Where the mouth is, a share of the head's size in its own space (from RightHead.obj: between the beak and the
	-- hinge, under the upper jaw; the left's mirrored), and the way its beak points there (make_spitters.py PITCH).
	MOUTH = Vector3.new(0.32, -0.26, 0),
	ALONG = Vector3.new(math.cos(12 * D), math.sin(12 * D), 0),
	-- What is thrown out of the mouth (bogFx's templates, at SIZE), heard and drawn within FX_RANGE of the camera.
	SIZE = 0.35,
	FX_RANGE = 90,
	-- A kill's bite or a chew: sap drops and at most one short spray (no mist: its puffs are wider than the head; the
	-- Spray layer's streaks are the giant's length even at SIZE, and more read as sparks off a shoulder).
	CHEW = { Spray = NumberRange.new(0, 1), Drops = NumberRange.new(2, 3) },
	-- A spit: two or three streaks (five side by side read as a beam).
	SPIT = {
		Core = NumberRange.new(1, 1),
		Spray = NumberRange.new(2, 3),
		Drops = NumberRange.new(2, 3),
		Mist = NumberRange.new(1, 1),
	},
	-- The roar: the giant's torn leaves and petals and gold motes, never its Breath (clouds bigger than the body).
	ROAR_FX = { Leaves = NumberRange.new(2, 3), Petals = NumberRange.new(2, 3), Motes = NumberRange.new(5, 7) },
	-- Longer than this between two frames is taken as this (a hitch never flings a head).
	MAX_DT = 1 / 20,
})

export type TCue = "Toss" | "Bite" | "Overgrow" | "Wilt"
type TTwitch = "Sniff" | "Glance" | "Clack" | "Yawn" | "Snap"

type THead = {
	Head: equipmentPieces.TPiece,
	Jaw: equipmentPieces.TPiece,
	-- Each joint's frame in its spot's space (make_spitters.py's pivot and axes: a pitch about X, then a yaw about Y;
	-- the nose looks down -Z) and that undone.
	Frame: CFrame,
	Unframe: CFrame,
	JawFrame: CFrame,
	JawUnframe: CFrame,
	Arm: BasePart,
	-- 1 the right shoulder (which throws), -1 the left: a yaw toward the front is Sign times a positive one.
	Sign: number,
	-- Seconds behind the right head on a cue.
	Lag: number,
	Pitch: number,
	PitchVelocity: number,
	Yaw: number,
	YawVelocity: number,
	Open: number,
	OpenVelocity: number,
	-- The jaw as shown, and how far its arm's raise lets it move (1 free, 0 held at rest): for a film's probe.
	Shown: number,
	Free: number,
	BreathPhase: number,
	BreathHz: number,
	-- Its last snap: when, how far it turns toward the kill, and whether its sap has squirted.
	SnapAt: number,
	SnapPitch: number,
	SnapYaw: number,
	HasBitten: boolean,
	-- Its next idle twitch, and the one it is doing (kind, since, a glance's way, whether its beat has sounded).
	TwitchAt: number,
	Twitch: TTwitch?,
	TwitchFrom: number,
	TwitchWay: number,
	HasClacked: boolean,
	-- The beats of the cue playing it has thrown (its effects and sounds), by name.
	Thrown: { [string]: boolean },
}

export type TRig = {
	Heads: { THead },
	-- Every handle of the look (the arms' beads glow too), for the glow.
	Handles: { BasePart },
	Torso: BasePart?,
	Character: Model?,
	Random: Random,
	Walk: number,
	GaitPhase: number,
	Heading: number?,
	FallSpeed: number,
	-- The cast being played (its kind and when), the frenzy's end (os.clock), the last blow (when, how hard).
	Cue: TCue?,
	CueAt: number,
	FrenzyUntil: number,
	FlinchAt: number,
	Flinch: number,
	-- The glow: the model's own strength, the flare (0 to 1, fading) and what was last written.
	GlowBase: number,
	Flare: number,
	GlowShown: number,
	IsFresh: boolean,
	-- Set by whoever draws it where nothing may be heard (a shop show's: the card, a theatre with its sound off).
	IsHushed: boolean?,
}

local Spitters = {}

-- The painted sap of the look `character` wears (EquipmentWearController.LookGlowOf), set by EquipmentWearController;
-- nil: its own green.
Spitters.GlowOf = nil :: ((character: Model) -> ColorsCore.TPaint?)?

local SIDES = { "Right", "Left" }
local SOUNDS = "Abilities"
-- How long each cue's pose lasts (Overgrowth's frenzy runs on after its roar: FrenzyUntil).
local CUE_SECONDS: { [string]: number } = { Toss = Tune.TOSS, Bite = BITE.OVER, Overgrow = Tune.ROAR, Wilt = 0 }

-- Sound `name` played on `part`, unless the rig is hushed.
local function voice(rig: TRig, name: string, part: BasePart)
	if not rig.IsHushed then SoundsCore.PlayNamedOnPart(SOUNDS, name, part) end
end

local function frameOf(piece: equipmentPieces.TPiece): CFrame
	return piece.Attachment.CFrame:Inverse() * (piece.Pivot :: Attachment).CFrame
end

-- The heads among `parts` (one look's), or nil when it has none.
function Spitters.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		if piece.Pivot then byName[piece.Accessory.Name] = piece end
	end

	local random = Random.new()
	local heads: { THead } = {}
	local torso: BasePart? = nil
	local character: Model? = nil
	for index, side in SIDES do
		local head, jaw = byName[`{side}Head`], byName[`{side}Jaw`]
		local spot = if head then head.BodyAttachment else nil
		if not head or not jaw or not spot then continue end
		local arm = spot.Parent :: BasePart
		character = arm.Parent :: Model
		local found = if character then character:FindFirstChild("Torso") else nil
		if found and found:IsA("BasePart") then torso = found end
		local frame = frameOf(head)
		local jawFrame = frameOf(jaw)
		local hz = Tune.BREATH_HZ[index]
		table.insert(heads, {
			Head = head,
			Jaw = jaw,
			Frame = frame,
			Unframe = frame:Inverse(),
			JawFrame = jawFrame,
			JawUnframe = jawFrame:Inverse(),
			Arm = arm,
			Sign = if side == "Right" then 1 else -1,
			Lag = (index - 1) * Tune.CUE_LAG,
			Pitch = 0,
			PitchVelocity = 0,
			Yaw = 0,
			YawVelocity = 0,
			Open = 0,
			OpenVelocity = 0,
			Shown = 0,
			BreathPhase = random:NextNumber(0, 2 * math.pi),
			BreathHz = hz * (1 + random:NextNumber(-Tune.BREATH_WANDER, Tune.BREATH_WANDER)),
			SnapAt = -math.huge,
			SnapPitch = 0,
			SnapYaw = 0,
			HasBitten = true,
			TwitchAt = os.clock() + random:NextNumber(0.5, Tune.TWITCH_EVERY.Y),
			Twitch = nil,
			TwitchFrom = 0,
			TwitchWay = 1,
			HasClacked = true,
			Thrown = {},
			Free = 1,
		})
	end
	if #heads == 0 then return nil end

	local handles = table.create(#parts)
	for index, piece in parts do
		handles[index] = piece.Handle
	end
	local surface = heads[1].Head.Handle:FindFirstChildOfClass("SurfaceAppearance")
	local glow = if surface then surface.EmissiveStrength else 0
	return {
		Heads = heads,
		Handles = handles,
		Torso = torso,
		Character = character,
		Random = random,
		Walk = 0,
		GaitPhase = random:NextNumber(0, 2 * math.pi),
		Heading = nil,
		FallSpeed = 0,
		Cue = nil,
		CueAt = -math.huge,
		FrenzyUntil = -math.huge,
		FlinchAt = -math.huge,
		Flinch = 0,
		GlowBase = glow,
		Flare = 0,
		GlowShown = glow,
		IsFresh = true,
	}
end

-- The rig is let go. Its pieces may stay on and be rigged again (a body grown): their glow goes back to what the next one
-- takes for its rest.
function Spitters.Drop(rig: TRig)
	if rig.GlowShown == rig.GlowBase then return end
	for _, handle in rig.Handles do
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = rig.GlowBase end
	end
end

-- What the class did (`seconds`: how long Overgrowth lasts).
function Spitters.Cue(rig: TRig, cue: TCue, now: number, seconds: number?)
	if cue == "Wilt" then
		rig.FrenzyUntil = math.min(rig.FrenzyUntil, now)
		return
	end
	rig.Cue = cue
	rig.CueAt = now
	for _, head in rig.Heads do
		table.clear(head.Thrown)
		head.Twitch = nil
		head.SnapAt = -math.huge
	end
	if cue ~= "Overgrow" then return end
	-- The frenzy's snaps start as the roar ends.
	rig.FrenzyUntil = now + (seconds or 0)
	for _, head in rig.Heads do
		head.TwitchAt = now + Tune.ROAR + rig.Random:NextNumber(0, Tune.FRENZY_EVERY.X)
	end
end

-- The joint's world frame at rest (its arm's spot through its weld's C0).
local function jointWorld(piece: equipmentPieces.TPiece, frame: CFrame): CFrame?
	local weld = piece.Weld
	if not weld or not weld.Part0 then return nil end
	return weld.Part0.CFrame * weld.C0 * frame
end

local function snap(head: THead, now: number, from: Vector3?)
	head.SnapAt = now
	head.HasBitten = false
	head.SnapPitch = 0
	head.SnapYaw = 0
	head.Twitch = nil
	local world = if from then jointWorld(head.Head, head.Frame) else nil
	if not world or not from then return end
	local way = world:VectorToObjectSpace(from - world.Position)
	-- Held short of the limits, so the rear and the lunge still show on a kill far round or below.
	head.SnapYaw = math.clamp(math.atan2(-way.X, -way.Z), -Tune.SNAP_YAW, Tune.SNAP_YAW)
	head.SnapPitch =
		math.clamp(math.atan2(way.Y, math.sqrt(way.X * way.X + way.Z * way.Z)), -Tune.SNAP_DOWN, Tune.SNAP_UP)
end

-- Its wearer killed something whose chest was at `from`: the head on that side snaps at it (the other when that one
-- still is), neither when both are.
function Spitters.Lash(rig: TRig, now: number, from: Vector3?)
	local heads = rig.Heads
	local count = #heads
	local torso = rig.Torso
	-- With both, heads[1] is the right.
	local first = 1
	if count > 1 and from and torso then
		first = if (from - torso.Position):Dot(torso.CFrame.RightVector) >= 0 then 1 else 2
	elseif count > 1 then
		first = rig.Random:NextInteger(1, 2)
	end

	for step = 0, count - 1 do
		local head = heads[(first - 1 + step) % count + 1]
		if now - head.SnapAt < Tune.SNAP_GAP then continue end
		snap(head, now, from)
		return
	end
end

-- Its wearer took a blow worth `share` of their health: both duck and shut.
function Spitters.Flinch(rig: TRig, now: number, share: number)
	local strength = math.min(share / Tune.FLINCH_FULL, 1)
	local left = rig.Flinch * math.clamp(1 - (now - rig.FlinchAt) / Tune.FLINCH_SECONDS, 0, 1)
	rig.FlinchAt = now
	rig.Flinch = math.max(left, strength)
	for _, head in rig.Heads do
		head.PitchVelocity -= Tune.FLINCH_KICK * strength
		head.OpenVelocity -= Tune.FLINCH_KICK * 2 * strength
	end
	if share >= Tune.HISS_SHARE then voice(rig, "SpitterHiss", rig.Heads[1].Head.Handle) end
end

-- `angle` as shown: itself near rest, easing toward `high` above 0 or `-low` below it and never reaching them.
local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

local function smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Up as `u` goes from `a` to `b`, held, then down from `c` to `d` (each eased).
local function window(u: number, a: number, b: number, c: number, d: number): number
	return smooth((u - a) / (b - a)) * (1 - smooth((u - c) / (d - c)))
end

-- The mouth in the world, and the way the beak points (both as the head is drawn now).
local function mouthOf(head: THead): (Vector3, Vector3)
	local handle = head.Head.Handle
	local mouth = Tune.MOUTH * handle.Size
	local along = Tune.ALONG
	if head.Sign < 0 then
		mouth = Vector3.new(-mouth.X, mouth.Y, mouth.Z)
		along = Vector3.new(-along.X, along.Y, along.Z)
	end
	local frame = handle.CFrame
	return frame * mouth, frame:VectorToWorldSpace(along)
end

local function isNear(at: Vector3): boolean
	return (at - Workspace.CurrentCamera.CFrame.Position).Magnitude <= Tune.FX_RANGE
end

-- Template `name` thrown out of `head`'s mouth in the look's painted sap, and sound `sound` (silent until it is there).
local function spit(rig: TRig, head: THead, name: string, counts: { [string]: NumberRange }, sound: string?)
	local mouth, along = mouthOf(head)
	if not isNear(mouth) then return end
	if sound then voice(rig, sound, head.Head.Handle) end
	local glowOf = Spitters.GlowOf
	local character = rig.Character
	local glow = if glowOf and character then glowOf(character) else nil
	local paint = if glow then fxPaint.Of(bogFx.SAP, glow.Top, glow.Bottom) else nil
	-- As big as the head is drawn (the body's size times ADJUST's).
	local size = bogFx.Sized(Tune.SIZE * head.Head.Scale)
	if not paint then
		bogFx.Burst(name, counts, mouth, along, size)
		return
	end
	bogFx.Painted(paint, function()
		bogFx.Burst(name, counts, mouth, along, size)
	end)
end

-- Whether `head`'s beat `name` of the cue is due at `u` and not yet thrown (thrown now).
local function beat(head: THead, name: string, u: number, at: number): boolean
	if u < at or head.Thrown[name] then return false end
	head.Thrown[name] = true
	return true
end

-- A cue's pose of one head at `u` seconds into it: (pitch, yaw toward the front, jaw past rest), and its beats thrown.
local function cuePose(rig: TRig, head: THead, cue: string, u: number): (number, number, number)
	if cue == "Toss" then
		local share = if head.Sign == 1 then 1 else Tune.TOSS_OTHER
		local up = window(u, 0.04, 0.14, 0.32, Tune.TOSS) * share
		local wind = window(u, 0, 0.04, 0.04, 0.12) * share
		if head.Sign == 1 and beat(head, "Shriek", u, 0.12) then
			spit(rig, head, "Spit", Tune.SPIT, "SpitterSpit")
			rig.Flare = math.max(rig.Flare, 0.8)
		end
		return Tune.UP * up - Tune.DOWN * wind, 0, (Tune.OPEN + Tune.UP) * up - Tune.SHUT * wind
	end

	if cue == "Bite" then
		-- The call: ducked and clenched, quivering; the drag: rising and gaping ever wider; the snap; two chews; the
		-- spit; back to rest as the mouth sinks.
		local crouch = window(u, 0, 0.1, BITE.HOOK - 0.04, BITE.HOOK + 0.12)
		local gape = smooth((u - BITE.HOOK) / (BITE.SNAP - 0.06 - BITE.HOOK))
			* (1 - smooth((u - BITE.SNAP + 0.06) / 0.06))
		local clench = window(u, BITE.SNAP - 0.04, BITE.SNAP, BITE.SPIT - 0.12, BITE.SPIT - 0.06)
		local chew = window(u, BITE.CHEW1 - 0.1, BITE.CHEW1 - 0.02, BITE.CHEW1, BITE.CHEW1 + 0.05)
			+ window(u, BITE.CHEW2 - 0.1, BITE.CHEW2 - 0.02, BITE.CHEW2, BITE.CHEW2 + 0.05)
		local spat = window(u, BITE.SPIT - 0.08, BITE.SPIT, BITE.SPIT + 0.25, BITE.OVER - 0.3)
		local quiver = math.sin(u * Tune.QUIVER_HZ * 2 * math.pi) * Tune.QUIVER * (crouch + gape)
		if beat(head, "Snap", u, BITE.SNAP) then
			spit(rig, head, "Chew", Tune.CHEW, if head.Sign == 1 then "SpitterSnap" else nil)
			rig.Flare = 1
		end
		if beat(head, "Chew1", u, BITE.CHEW1 + 0.04) or beat(head, "Chew2", u, BITE.CHEW2 + 0.04) then
			spit(rig, head, "Chew", Tune.CHEW, if head.Sign == 1 then "SpitterChew" else nil)
			rig.Flare = math.max(rig.Flare, 0.4)
		end
		if beat(head, "Spit", u, BITE.SPIT) then
			spit(rig, head, "Spit", Tune.SPIT, if head.Sign == 1 then "SpitterSpit" else nil)
			rig.Flare = math.max(rig.Flare, 0.8)
		end
		-- Clenched from the snap to the spit, each chew opening from the clench and slammed back onto the teeth.
		local pitch = -Tune.DOWN * (crouch + clench * 0.7)
			+ Tune.DOWN * 0.8 * chew
			+ Tune.UP * 0.85 * gape
			+ Tune.UP * spat
			+ quiver * 0.5
		local open = -(Tune.SHUT + Tune.SNAP_PRESS) * (crouch + clench)
			+ (Tune.SHUT + Tune.SNAP_PRESS + Tune.CLACK) * chew
			+ (Tune.OPEN + Tune.UP * 0.85) * gape
			+ (Tune.OPEN + Tune.UP) * spat
			+ quiver
		return pitch, 0, open
	end

	-- Overgrowth's roar: thrown up and wide, chattering and shaking, then the frenzy carries on.
	local roar = window(u, 0, 0.12, Tune.ROAR - 0.3, Tune.ROAR)
	if beat(head, "Roar", u, 0.08) then
		spit(rig, head, "Roar", Tune.ROAR_FX, if head.Sign == 1 then "SpitterRoar" else nil)
		rig.Flare = 1
	end
	local chatter = math.sin(u * Tune.CHATTER_HZ * 2 * math.pi) * Tune.CHATTER * roar
	local shake = math.sin(u * Tune.SHAKE_HZ * 2 * math.pi + head.Sign) * Tune.SHAKE * roar
	return Tune.UP * roar, shake, (Tune.OPEN + Tune.UP) * roar + chatter
end

-- An idle twitch's pose at `u` seconds into it: (pitch, yaw toward the front, jaw past rest) and whether it is over.
local function twitchPose(rig: TRig, head: THead, twitch: string, u: number): (number, number, number, boolean)
	if twitch == "Sniff" then
		local lift = window(u, 0, 0.08, 0.1, 0.2) + window(u, 0.22, 0.3, 0.32, 0.45)
		return Tune.SNIFF * lift, 0, Tune.BREATH_JAW * lift, u > 0.5
	end
	if twitch == "Glance" then
		local look = window(u, 0, 0.15, Tune.GLANCE_HOLD, Tune.GLANCE_HOLD + 0.3)
		return Tune.SNIFF * 0.6 * look, Tune.GLANCE * head.TwitchWay * look, 0, u > Tune.GLANCE_HOLD + 0.35
	end
	if twitch == "Yawn" then
		local open = window(u, 0, 0.5, 0.9, 1.25)
		return Tune.YAWN * open, 0, (Tune.OPEN + Tune.YAWN) * open, u > 1.3
	end
	-- A clack, or a snap at nothing in a frenzy: parted, then slammed onto the teeth.
	local isSnap = twitch == "Snap"
	local size = if isSnap then Tune.OPEN + Tune.SNAP_REAR else Tune.CLACK
	local open = window(u, 0, 0.07, 0.07, 0.08)
	local shut = window(u, 0.07, 0.1, 0.14, 0.2)
	if u >= 0.1 and not head.HasClacked then
		head.HasClacked = true
		if isSnap then
			spit(rig, head, "Chew", Tune.CHEW, "SpitterSnap")
			rig.Flare = math.max(rig.Flare, Tune.SNAP_FLARE * 0.6)
		else
			voice(rig, "SpitterClack", head.Head.Handle)
		end
	end
	local rear = if isSnap then Tune.SNAP_REAR * open + Tune.SNAP_LUNGE * shut else 0
	return rear, 0, size * open - (Tune.SHUT + Tune.SNAP_PRESS) * shut, u > 0.35
end

local function nextTwitch(rig: TRig, head: THead, now: number)
	local random = rig.Random
	local every = if now < rig.FrenzyUntil then Tune.FRENZY_EVERY else Tune.TWITCH_EVERY
	head.TwitchAt = now + random:NextNumber(every.X, every.Y)
end

local function startTwitch(rig: TRig, head: THead, now: number)
	local random = rig.Random
	local roll = random:NextNumber()
	head.Twitch = if now < rig.FrenzyUntil
		then "Snap"
		elseif roll < 0.35 then "Sniff"
		elseif roll < 0.7 then "Glance"
		elseif roll < 0.9 then "Clack"
		else "Yawn"
	head.TwitchFrom = now
	head.TwitchWay = if random:NextNumber() < 0.6 then 1 else -1
	head.HasClacked = false
end

-- How far forward `arm` is turned about its shoulder, degrees (0 hanging, 90 straight ahead, 180 overhead).
local function swingOf(torso: BasePart, arm: BasePart): number
	local down = -torso.CFrame:VectorToObjectSpace(arm.CFrame.UpVector)
	return math.deg(math.atan2(-down.Z, -down.Y))
end

local function stepHead(rig: TRig, head: THead, dt: number, now: number, turned: number, air: number, landed: number)
	-- Its arm raised past check_swing's: everything shown goes back to rest.
	local torso = rig.Torso
	local free = if torso
		then 1 - smooth((swingOf(torso, head.Arm) - Tune.SWING_FROM) / (Tune.SWING_LIFTED - Tune.SWING_FROM))
		else 1
	head.Free = free

	local frenzy = now < rig.FrenzyUntil
	head.BreathPhase += 2 * math.pi * head.BreathHz * (if frenzy then Tune.FRENZY_BREATH else 1) * dt
	local breath = 0.5 - 0.5 * math.cos(head.BreathPhase)
	local walk = rig.Walk
	local bob = Tune.BOB * walk * math.sin(rig.GaitPhase * 2 + (if head.Sign == 1 then 0 else math.pi))

	local pitch = Tune.BREATH_PITCH * breath * (1 - walk) + bob + air
	local front = 0
	local open = Tune.BREATH_JAW * breath

	-- A cast's pose takes over the idle's.
	local isCued = false
	local cue = rig.Cue
	local intoCue = now - rig.CueAt - head.Lag
	if cue and intoCue >= 0 and intoCue <= CUE_SECONDS[cue] then
		isCued = true
		local p, f, o = cuePose(rig, head, cue, intoCue)
		pitch += p
		front += f
		open += o
	end

	-- A twitch, between casts and snaps.
	local sinceSnap = now - head.SnapAt
	if not head.Twitch and not isCued and sinceSnap >= Tune.SNAP_LET and now >= head.TwitchAt then
		startTwitch(rig, head, now)
	end
	local twitch = head.Twitch
	if twitch then
		local p, f, o, isOver = twitchPose(rig, head, twitch, now - head.TwitchFrom)
		if isCued then isOver = true end
		pitch += p
		front += f
		open += o
		if isOver then
			head.Twitch = nil
			nextTwitch(rig, head, now)
		end
	end

	-- A kill's snap, turned toward it.
	local yaw = front * head.Sign
	if sinceSnap < Tune.SNAP_LET then
		local turn = window(sinceSnap, 0, 0.06, Tune.SNAP_HOLD, Tune.SNAP_LET)
		pitch += head.SnapPitch * turn
		yaw += head.SnapYaw * turn
		local rise = window(sinceSnap, 0, Tune.SNAP_OPEN, Tune.SNAP_OPEN, Tune.SNAP_OPEN + 0.02)
		local shut = window(sinceSnap, Tune.SNAP_OPEN, Tune.SNAP_OPEN + Tune.SNAP_SHUT, Tune.SNAP_OPEN + 0.14, 0.32)
		pitch += Tune.SNAP_REAR * rise + Tune.SNAP_LUNGE * shut
		open += (Tune.OPEN + Tune.SNAP_REAR) * rise - (Tune.SHUT + Tune.SNAP_PRESS) * shut
		if not head.HasBitten and sinceSnap >= Tune.SNAP_OPEN + Tune.SNAP_SHUT * 0.6 then
			head.HasBitten = true
			spit(rig, head, "Chew", Tune.CHEW, "SpitterSnap")
			rig.Flare = math.max(rig.Flare, Tune.SNAP_FLARE)
		end
	end

	-- A blow: ducked and shut, let go.
	local flinch = rig.Flinch * (1 - smooth((now - rig.FlinchAt) / Tune.FLINCH_SECONDS))
	pitch -= Tune.DOWN * flinch
	open -= Tune.SHUT * flinch

	pitch *= free
	yaw *= free
	open *= free

	if rig.IsFresh then
		head.Pitch, head.Yaw, head.Open = pitch, yaw, open
	end
	head.Yaw -= turned * Tune.INERTIA * free
	head.PitchVelocity -= landed
	head.OpenVelocity += landed * Tune.LAND_JAW / Tune.LAND_SLAM
	head.Pitch, head.PitchVelocity =
		springStep(head.Pitch, head.PitchVelocity, pitch, Tune.HEAD_SPRING, Tune.HEAD_DAMPING, dt)
	head.Yaw, head.YawVelocity = springStep(head.Yaw, head.YawVelocity, yaw, Tune.HEAD_SPRING, Tune.HEAD_DAMPING, dt)
	head.Pitch = math.clamp(head.Pitch, -Tune.DOWN * Tune.OVERRUN, Tune.UP * Tune.OVERRUN)
	head.Yaw = math.clamp(head.Yaw, -Tune.YAW * Tune.OVERRUN, Tune.YAW * Tune.OVERRUN)
	local shownPitch = soft(head.Pitch, Tune.DOWN, Tune.UP)
	local shownYaw = soft(head.Yaw, Tune.YAW, Tune.YAW)

	-- The jaw: shut onto the upper teeth it stops dead and bounces (the clack); open, it eases toward what the lift
	-- allows.
	local wasOpen = head.Open > -Tune.SHUT
	head.Open, head.OpenVelocity = springStep(head.Open, head.OpenVelocity, open, Tune.JAW_SPRING, Tune.JAW_DAMPING, dt)
	if head.Open < -Tune.SHUT then
		head.Open = -Tune.SHUT
		if wasOpen and head.OpenVelocity < 0 then
			head.OpenVelocity = -head.OpenVelocity * Tune.JAW_BOUNCE
		elseif head.OpenVelocity < 0 then
			head.OpenVelocity = 0
		end
	end
	local high = Tune.OPEN + math.max(shownPitch, 0)
	head.Open = math.min(head.Open, high * Tune.OVERRUN)
	local shownOpen = if head.Open > 0 then soft(head.Open, Tune.SHUT, high) else head.Open
	head.Shown = shownOpen

	local headTurn = head.Frame * CFrame.fromEulerAnglesYXZ(shownPitch, shownYaw, 0) * head.Unframe
	equipmentPieces.Move(head.Head, headTurn)
	equipmentPieces.Move(head.Jaw, headTurn * head.JawFrame * CFrame.Angles(shownOpen, 0, 0) * head.JawUnframe)
end

local function glow(rig: TRig, dt: number, now: number)
	rig.Flare *= math.exp(-Tune.FLARE_FADE * dt)
	if rig.GlowBase <= 0 then return end
	local breath = 0
	for _, head in rig.Heads do
		breath += 0.5 - 0.5 * math.cos(head.BreathPhase)
	end
	breath /= #rig.Heads
	local frenzy = if now < rig.FrenzyUntil then Tune.FRENZY_GLOW else 1
	local strength = rig.GlowBase * frenzy * (1 + Tune.BREATH_GLOW * breath + Tune.FLARE_GLOW * rig.Flare)
	if math.abs(strength - rig.GlowShown) < Tune.GLOW_STEP then return end
	rig.GlowShown = strength
	-- Looked up at each write: a repaint swaps the appearance (lookPaint).
	for _, handle in rig.Handles do
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = strength end
	end
end

-- One frame of `rig` on a body whose root is `root`.
function Spitters.Step(rig: TRig, dt: number, now: number, root: BasePart)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local look = root.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local turned = if rig.Heading then wrap(heading - rig.Heading) else 0
	rig.Heading = heading
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local walkTarget = if math.abs(velocity.Y) > Tune.AIR_SPEED * 0.2 then 0 else math.min(speed / Tune.WALK_SPEED, 1)
	rig.Walk += (walkTarget - rig.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))
	rig.GaitPhase += 2 * math.pi * speed * Tune.STEP_HZ * dt
	local air = -math.clamp(velocity.Y / Tune.AIR_SPEED, -1, 1) * Tune.AIR
	local landed = 0
	if rig.FallSpeed > Tune.LAND_SPEED and velocity.Y > -1 then landed = rig.FallSpeed * Tune.LAND_SLAM end
	rig.FallSpeed = math.max(-velocity.Y, 0)

	for _, head in rig.Heads do
		stepHead(rig, head, dt, now, turned, air, landed)
	end
	local cue = rig.Cue
	if cue and now - rig.CueAt > CUE_SECONDS[cue] + Tune.CUE_LAG then rig.Cue = nil end
	glow(rig, dt, now)
	rig.IsFresh = false
end

return Spitters
