-- The Gargoyle's tail (make_gargoyle_tail.py's groups, exported as Tail1 to Tail7 and Spade; TailRoot stays on the
-- back), stone with a living end (Animations.md 53): each piece turns on the one before it at its Pivot, in the Pivot's
-- own frame (pitch about X curls it up and away from the legs, yaw about Y swings it aside). Every angle shown eases
-- into make_gargoyle_tail.py's JOINT_LIMITS (soft), which its check_joints held the model to, and the lowest pieces are
-- kept over the floor; Assets/effects/gargoyle/check_tail_motion.py holds a film of this module to the same.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local fxPaint = require(script.Parent.Parent.Parent.Utils.fxPaint)
local gargoyleFx = require(script.Parent.Parent.Parent.Utils.gargoyleFx)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

-- Degrees a joint, root first, as radians.
local function joints(degrees: { number }): { number }
	local out = table.create(#degrees)
	for index, value in degrees do
		out[index] = math.rad(value)
	end
	return table.freeze(out)
end

-- The pieces that turn, root first (make_gargoyle_tail.py CHAIN, as the export names their meshes).
local NAMES = table.freeze({ "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tail7", "Spade" })
local COUNT = #NAMES
-- The pieces whose boxes are kept over the floor: the bottom of the J and the curl.
local LOW_FROM = 4

local Tune = table.freeze({
	-- make_gargoyle_tail.py JOINT_LIMITS: lift (pitch up, curling the end tighter), tuck (pitch down, letting it out)
	-- and swing (yaw either way).
	LIFT = joints({ 20, 24, 26, 26, 24, 22, 22, 30 }),
	TUCK = joints({ 4, 5, 7, 10, 14, 18, 22, 30 }),
	SWING = joints({ 16, 20, 24, 26, 28, 30, 32, 34 }),
	-- A joint's spring may run this many times its limit past it: what is shown eases toward the limit instead.
	OVERRUN = 2.5,
	-- Each joint's spring (radians a second) and damping ratio: the stone near the root slow and nearly settled (one
	-- small overshoot, never a wag), the curl's last two quick and lively, so the blade snaps where the root heaves.
	SPRING = table.freeze({ 9, 9.5, 10, 10.5, 11, 12, 15, 18 }),
	DAMPING = table.freeze({ 0.68, 0.66, 0.64, 0.62, 0.6, 0.56, 0.5, 0.45 }),
	-- How much the body's push and a landing move each joint (the end, on a longer arm, more).
	WEIGHT = table.freeze({ 1, 1.05, 1.1, 1.2, 1.3, 1.4, 1.5, 1.6 }),
	-- A turn of the body is taken back off each joint by this share, root to end: it keeps its heading and comes round
	-- after, heavily.
	INERTIA_ROOT = 0.1,
	INERTIA_TIP = 0.32,
	-- It hangs behind the hips, not the torso (an armed torso turns up to a right angle off the root): the torso's turn
	-- is taken back off the first joints at once (COUNTER); WHIP of the torso's turning still swings it.
	COUNTER = table.freeze({ 0.3, 0.3, 0.2, 0.1, 0, 0, 0, 0 }),
	WHIP = 0.25,
	-- Its root is at the waist, so a leg turned under it (the torso turned off the legs, a right angle all of it) or,
	-- flying, swung back past LEGS_BACK_FROM (LEGS_BACK_FULL more all of it: the glide trails the legs back on a jump)
	-- comes up into its first length: those lift this much (the first one's shown at its limit), eased at LEGS_EASE (a
	-- share a second). As the legs are drawn, read off the leg parts. Not cleared, and no joint can (its own pivot is
	-- in the leg's sweep): a turn past 45 degrees still puts the first length up to 0.25 studs into the leg
	-- (Assets/effects/gargoyle/check_tail_motion.py). On foot the walk clip swings each leg up to 74 degrees back,
	-- through the tail's line every step (the bull's too): followed, it flicked the root up and down with each step.
	LEGS_LIFT = joints({ 32, 8, 4, 0, 0, 0, 0, 0 }),
	LEGS_BACK_FROM = math.rad(30),
	LEGS_BACK_FULL = math.rad(12),
	LEGS_EASE = 16,
	-- Standing: the curl breathes (pitch, degrees a joint either way) COIL_HZ swings a second, each joint COIL_LAG
	-- radians of it behind the one before; the whole J leans slowly (LEAN, yaw) at LEAN_HZ, the end leaning the other
	-- way, so the curl balances the lean.
	COIL = joints({ 0, 0, 0.4, 0.9, 1.6, 2.4, 3.2, 4.2 }),
	COIL_HZ = 0.16,
	COIL_LAG = 0.35,
	LEAN = joints({ 1.2, 1.6, 1.8, 1.4, 0.6, -0.4, -1.2, -1.8 }),
	LEAN_HZ = 0.06,
	-- Walking: the hips swing it (yaw, a joint either way, each GAIT_LAG behind the one before) at the gait's rate,
	-- and it is carried a little out behind (STRIDE, pitch: the curl let out). Walking this fast is full walk; going up
	-- or down faster than AIRBORNE (studs a second) off the wings is a jump or a fall, not a walk.
	GAIT = joints({ 2.5, 3, 3, 2.5, 2, 2, 2.5, 3 }),
	GAIT_LAG = 0.55,
	GAIT_HZ = 0.2,
	GAIT_HZ_PER_SPEED = 1 / 18,
	STRIDE = joints({ 3, 4, 4, 3, 0, -3, -5, -6 }),
	WALK_SPEED = 16,
	WALK_EASE = 4,
	AIRBORNE = 7,
	-- Flying: streamed out behind (make_gargoyle_tail.py POSES "flight", this share of it), more at full speed
	-- (GOING); it dips as the wings drive the body up and rises as they lift (pitch, a joint either way at a full
	-- stroke, a stroke counted up to STROKE_MOST), each joint WAVE_LAG of a beat later than the one before; turning (radians a second of heading, full at
	-- TURN_FULL, eased at TURN_EASE) it bends into the turn.
	FLIGHT = joints({ 10, 12, 10, 6, 0, -8, -12, -14 }),
	FLIGHT_SHARE = 0.9,
	GOING = joints({ 2, 2, 1, 0, -1, -2, -3, -3 }),
	WAVE = joints({ 1.2, 1.6, 2, 2.4, 2.8, 3.2, 3.8, 4.4 }),
	WAVE_LAG = 0.06,
	STROKE_MOST = 1.2,
	RUDDER = joints({ 2, 3, 4, 5, 6, 7, 8, 9 }),
	TURN_FULL = 3,
	TURN_EASE = 5,
	-- The body's acceleration (studs a second squared, in the torso's space) moves each joint this far a stud a second
	-- squared, times its weight, eased this fast (a share a second) first; stopping swings it in only BRAKE as far, and
	-- only a push up presses it down. No push moves a joint more than PUSH_MOST times its weight.
	PUSH = 0.0025,
	PUSH_UP = 0.0018,
	BRAKE = 0.5,
	PUSH_MOST = math.rad(8),
	SMOOTH = 12,
	-- Falling (studs a second) floats it this much at AIR_SPEED, rising holds it down.
	AIR = joints({ 1, 1.5, 2, 2, 2.5, 3, 3, 3 }),
	AIR_SPEED = 35,
	-- Coming down faster than LAND_SPEED and stopping is a landing: slammed down (radians a second at LAND_FULL and over,
	-- times the weight), the end curled in after it (COIL_WAVE, LAND_COIL of it at full) LAND_CURL seconds later. Stone:
	-- a thud, not a bounce.
	LAND_SPEED = 12,
	LAND_FULL = 45,
	LAND_SLAM = 3,
	LAND_CURL = 0.08,
	LAND_COIL = 0.7,
	-- The blade's twitch, standing or hovering: every TWITCH_EVERY seconds (least, most), TWITCH_SIZE of the wave's own
	-- size, a second one back the other way this often, TWITCH_AGAIN later and TWITCH_BACK_SIZE. A body just stopped
	-- waits TWITCH_SETTLE first.
	TWITCH_EVERY = table.freeze({ 2.5, 7 }),
	TWITCH_SIZE = table.freeze({ 0.7, 1.1 }),
	TWITCH_BACK_SIZE = table.freeze({ 0.5, 0.8 }),
	TWITCH_TWICE = 0.3,
	TWITCH_AGAIN = 0.3,
	TWITCH_SETTLE = 1,
	-- A kill: a crack, sides in turn, at most one each CRACK_GAP seconds; each kill raises the excitement this much (to
	-- 1), which falls by EXCITE_FADE of itself a second. Excited, it is held raised over the hips (POSES "raised", this
	-- share at 1) and its curl breathes EXCITED_HZ times as fast.
	CRACK_GAP = 0.4,
	EXCITE = 0.3,
	EXCITE_FADE = 0.4,
	RAISED = joints({ 18, 22, 20, 12, 2, -8, -14, -10 }),
	RAISED_SHARE = 0.7,
	EXCITED_HZ = 1.8,
	-- A blow taken shivers it: TREMBLE degrees a joint at TREMBLE_HZ, by its share of the health (TREMBLE_LEAST to all of
	-- it at TREMBLE_FULL), dying over TREMBLE_SECONDS.
	TREMBLE = joints({ 0, 0, 0.3, 0.5, 0.8, 1.2, 1.6, 2.2 }),
	TREMBLE_HZ = 13,
	TREMBLE_LEAST = 0.5,
	TREMBLE_FULL = 0.25,
	TREMBLE_SECONDS = 0.45,
	-- The casts: Stone Ward cracks it WARD_CRACK as big; Shatter coils it (COIL_WAVE's pose, held) shaking harder until
	-- its fire beat, then cracks it SHATTER_CRACK as big; Awakening holds it raised (RAISED, all of it) over its roar
	-- (ROAR_SECONDS for an equipment roar with none), the blade shaking. Eased in over CUE_IN and out over CUE_OUT.
	WARD_CRACK = 1.4,
	SHATTER_CRACK = 1,
	SHATTER_SHAKE = 1.6,
	AWAKEN_SHAKE = 0.6,
	ROAR_SECONDS = 0.8,
	CUE_IN = 0.15,
	CUE_OUT = 0.35,
	-- The waves a move sends down the tail (`Pulses`): seconds long, each joint this many seconds behind the one
	-- before, and its shape (keys: a share of the way, then its height, from 0 to 0 again); how far each joint goes at a
	-- height of 1 (yaw to the side, pitch up). A crack's height goes past -1: curled up and back, then snapped out.
	TWITCH = table.freeze({
		Seconds = 0.55,
		Delay = 0.02,
		Keys = { 0, 0, 0.14, 1, 0.4, 0.55, 1, 0 },
		Yaw = joints({ 0, 0, 0, 0, 0, 2, 6, 14 }),
		Pitch = joints({ 0, 0, 0, 0, 0, 1, 2, 4 }),
	}),
	CRACK = table.freeze({
		Seconds = 0.5,
		Delay = 0.022,
		Keys = { 0, 0, 0.3, 1, 0.46, -1, 0.68, 0.3, 1, 0 },
		Yaw = joints({ 2, 3, 4, 4, 4, 6, 8, 12 }),
		Pitch = joints({ 5, 7, 8, 8, 9, 10, 12, 16 }),
	}),
	FLINCH = table.freeze({
		Seconds = 0.45,
		Delay = 0.025,
		Keys = { 0, 0, 0.2, 1, 1, 0 },
		Yaw = joints({ 3, 5, 6, 4, 0, -6, -10, -8 }),
		Pitch = joints({ -1, -2, -2, -2, 0, 6, 10, 14 }),
	}),
	COIL_WAVE = table.freeze({
		Seconds = 0.6,
		Delay = 0.035,
		Keys = { 0, 0, 0.35, 1, 1, 0 },
		Yaw = joints({ 0, 0, 0, 0, 0, 0, 0, 0 }),
		Pitch = joints({ 3, 4, 6, 8, 9, 9, 8, 6 }),
	}),
	-- Where along a crack the blade snaps (its shape's fastest), when its grit is thrown and the amber flares; the
	-- spade's trail streams from CRACK_TRAIL's first share to its second.
	CRACK_SNAP = 0.4,
	CRACK_TRAIL = table.freeze({ 0.24, 0.7 }),
	-- The amber: its glow at rest is the model's (build_models.luau's Amber), breathing BREATH of it with the curl,
	-- raised EXCITED_GLOW of it at full excitement and BLAZE times it at a crack's snap (fading FLARE_FADE of itself a
	-- second) and through a cast. Written when it moves GLOW_STEP or more.
	BREATH = 0.15,
	EXCITED_GLOW = 0.8,
	BLAZE = 3,
	FLARE_FADE = 4,
	GLOW_STEP = 0.05,
	-- The grit a crack throws off the blade's point (gargoyleFx's Chips), at this size, within FX_RANGE studs of the
	-- camera; the trail from the point back TRAIL_LENGTH of the way to the blade's joint.
	CHIP_COUNTS = table.freeze({
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(3, 5),
		Grit = NumberRange.new(4, 7),
		Sparks = NumberRange.new(3, 5),
		Dust = NumberRange.new(1, 2),
	}),
	CHIP_SIZE = 0.5,
	FX_RANGE = 90,
	TRAIL_LENGTH = 0.25,
	-- The floor in the waist attachment's space (studs: R6's WaistCenterAttachment is 2 over it), how far over it the
	-- lowest pieces' corners stay, and the halvings that find the share of the downward angles that clears it.
	FLOOR = -2,
	FLOOR_CLEAR = 0.05,
	EASE_STEPS = 6,
	-- At most this many waves at once; an older one is let go for a new one.
	MAX_PULSES = 6,
	-- Longer than this between two frames is taken as this (a hitch never flings the tail).
	MAX_DT = 1 / 20,
})

-- The wingbeat the body flies on (BodyPoseController's Wingbeat): only what is read here.
export type TBeat = {
	Phase: number,
	Size: number,
	Going: number,
}

export type TCue = "Ward" | "Shatter" | "Awaken"
export type TJolt = "Stomp" | "Roar" | "ShieldBurst" | "ShieldGrown"

type TWave = typeof(Tune.CRACK)

type TPulse = {
	Wave: TWave,
	At: number,
	-- +1 one way, -1 the other; how big (1 the wave's own size).
	Side: number,
	Size: number,
	-- A crack's snap: whether its grit and flare have been thrown.
	IsSnapped: boolean,
}

type TLink = {
	Piece: equipmentPieces.TPiece,
	-- Its joint's frame in its spot's space (the body attachment's), and that undone.
	Pivot: CFrame,
	Unpivot: CFrame,
	Yaw: number,
	YawVelocity: number,
	Pitch: number,
	PitchVelocity: number,
	-- The angles last shown (radians), and where its turn puts it (its spot's space).
	ShownYaw: number,
	ShownPitch: number,
	Carried: CFrame,
	-- The corners of its handle's box at rest in its spot's space, for the lowest pieces (the floor guard).
	Corners: { Vector3 }?,
	Inertia: number,
}

export type TRig = {
	Links: { TLink },
	-- The part it hangs from, the body it is on (for its painted glow) and its legs.
	Torso: BasePart,
	Character: Model?,
	Legs: { BasePart },
	-- How far the legs have come up under the root, as shown (0 to 1).
	Under: number,
	-- The blade (its handle, and its piece, whose Scale its grit is thrown at), its point and its trail.
	Spade: BasePart,
	SpadePiece: equipmentPieces.TPiece,
	Tip: Attachment?,
	Trail: Trail?,
	TrailOn: boolean,
	Random: Random,
	Pulses: { TPulse },
	CoilPhase: number,
	LeanPhase: number,
	GaitPhase: number,
	Walk: number,
	Turn: number,
	Velocity: Vector3?,
	-- Which way the root faces (radians about up), and the torso's turn off it.
	Heading: number?,
	Twist: number,
	FallSpeed: number,
	Excitement: number,
	CrackedAt: number,
	-- Which way the next crack and flinch go.
	Side: number,
	TwitchAt: number,
	-- A blow's shiver: when, how big.
	TrembleAt: number,
	Tremble: number,
	-- A cast: which, when, and its seconds (Shatter's fire beat, Awakening's roar).
	Cue: TCue?,
	CueAt: number,
	CueSeconds: number,
	-- Whether Shatter's crack at its fire beat is still to come.
	IsCueCrackDue: boolean,
	-- The glow: the model's own, a crack's flare (0 to 1, fading), what was last written.
	GlowBase: number,
	Flare: number,
	GlowShown: number,
	-- Not stepped yet: its first step puts every joint where its layers are, so it never swings in from rest.
	IsFresh: boolean,
}

local GargoyleTail = {}

-- The painted amber of the tail `character` wears (EquipmentWearController.LookGlowOf), set by EquipmentWearController;
-- nil: its own amber.
GargoyleTail.GlowOf = nil :: ((character: Model) -> ColorsCore.TPaint?)?

local function linkOf(piece: equipmentPieces.TPiece, pivot: Attachment, share: number): TLink
	-- In the body attachment's space, the frame Move works in: the handle's attachment undone, the pivot's turn kept.
	local at = piece.Attachment.CFrame:Inverse() * pivot.CFrame
	return {
		Piece = piece,
		Pivot = at,
		Unpivot = at:Inverse(),
		Yaw = 0,
		YawVelocity = 0,
		Pitch = 0,
		PitchVelocity = 0,
		ShownYaw = 0,
		ShownPitch = 0,
		Carried = CFrame.identity,
		Corners = nil,
		Inertia = Tune.INERTIA_ROOT + (Tune.INERTIA_TIP - Tune.INERTIA_ROOT) * share,
	}
end

local function cornersOf(piece: equipmentPieces.TPiece): { Vector3 }
	local handle = piece.Attachment.CFrame:Inverse()
	local half = piece.Handle.Size / 2
	local corners = table.create(8)
	for _, x in { -1, 1 } do
		for _, y in { -1, 1 } do
			for _, z in { -1, 1 } do
				table.insert(corners, handle * (half * Vector3.new(x, y, z)))
			end
		end
	end
	return corners
end

-- The blade's point (the far end of its handle from its joint) and a trail streaming back from it, from the kit's
-- WingTrail: the air the stone tears.
local function pointOf(piece: equipmentPieces.TPiece): (Attachment?, Trail?)
	local pivot = piece.Pivot
	if not pivot then return nil, nil end
	local handle = piece.Handle
	local tip = Instance.new("Attachment")
	tip.Name = "SpadeTip"
	tip.Position = -pivot.Position
	tip.Parent = handle
	local template = gargoyleFx.Template("WingTrail")
	if not template or not template:IsA("Trail") then return tip, nil end
	local back = Instance.new("Attachment")
	back.Name = "SpadeBack"
	back.Position = tip.Position + (pivot.Position - tip.Position) * Tune.TRAIL_LENGTH
	back.Parent = handle
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = tip, back
	trail.Enabled = false
	trail.Parent = handle
	return tip, trail
end

-- The tail among `parts` (one look's), or nil when they are not it.
function GargoyleTail.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		if piece.Pivot then byName[piece.Accessory.Name] = piece end
	end
	local first = byName[NAMES[1]]
	local spade = byName[NAMES[COUNT]]
	local spot = if first then first.BodyAttachment else nil
	if not first or not spade or not spot then return nil end

	local links = table.create(COUNT)
	for index, name in NAMES do
		local piece = byName[name]
		-- A piece missing from the model breaks the chain there.
		if not piece then break end
		local link = linkOf(piece, piece.Pivot :: Attachment, (index - 1) / (COUNT - 1))
		if index >= LOW_FROM then link.Corners = cornersOf(piece) end
		links[index] = link
	end

	local torso = spot.Parent :: BasePart
	local body = torso.Parent
	local legs = {}
	for _, name in { "Left Leg", "Right Leg" } do
		local leg = if body then body:FindFirstChild(name) else nil
		if leg and leg:IsA("BasePart") then table.insert(legs, leg) end
	end
	local tip, trail = pointOf(spade)
	local surface = spade.Handle:FindFirstChildOfClass("SurfaceAppearance")
	local glow = if surface then surface.EmissiveStrength else 0
	local random = Random.new()
	return {
		Links = links,
		Torso = torso,
		Character = if body and body:IsA("Model") then body else nil,
		Legs = legs,
		Under = 0,
		Spade = spade.Handle,
		SpadePiece = spade,
		Tip = tip,
		Trail = trail,
		TrailOn = false,
		Random = random,
		Pulses = {},
		CoilPhase = random:NextNumber(0, math.pi * 2),
		LeanPhase = random:NextNumber(0, math.pi * 2),
		GaitPhase = random:NextNumber(0, math.pi * 2),
		Walk = 0,
		Turn = 0,
		Velocity = nil,
		Heading = nil,
		Twist = 0,
		FallSpeed = 0,
		Excitement = 0,
		CrackedAt = -math.huge,
		Side = 1,
		TwitchAt = os.clock() + random:NextNumber(Tune.TWITCH_EVERY[1], Tune.TWITCH_EVERY[2]),
		TrembleAt = -math.huge,
		Tremble = 0,
		Cue = nil,
		CueAt = -math.huge,
		CueSeconds = 0,
		IsCueCrackDue = false,
		GlowBase = glow,
		Flare = 0,
		GlowShown = glow,
		IsFresh = true,
	}
end

local function pulse(rig: TRig, wave: TWave, at: number, side: number, size: number)
	local pulses = rig.Pulses
	if #pulses >= Tune.MAX_PULSES then table.remove(pulses, 1) end
	table.insert(pulses, { Wave = wave, At = at, Side = side, Size = size, IsSnapped = false })
end

local function nextSide(rig: TRig): number
	local side = rig.Side
	rig.Side = -side
	return side
end

local function crack(rig: TRig, now: number, size: number)
	rig.CrackedAt = now
	pulse(rig, Tune.CRACK, now, nextSide(rig), size)
end

-- Its wearer killed something: a crack, and more excitement.
function GargoyleTail.Lash(rig: TRig, now: number)
	rig.Excitement = math.min(rig.Excitement + Tune.EXCITE, 1)
	if now - rig.CrackedAt < Tune.CRACK_GAP then return end
	crack(rig, now, 1)
end

-- Its wearer took a blow worth `share` of their health (0 to 1): clamped in, the blade flicked, a shiver.
function GargoyleTail.Flinch(rig: TRig, now: number, share: number)
	local size = Tune.TREMBLE_LEAST + (1 - Tune.TREMBLE_LEAST) * math.clamp(share / Tune.TREMBLE_FULL, 0, 1)
	pulse(rig, Tune.FLINCH, now, nextSide(rig), size)
	rig.TrembleAt = now
	rig.Tremble = size
end

local function land(rig: TRig, now: number, share: number)
	for index, link in rig.Links do
		link.PitchVelocity -= Tune.LAND_SLAM * share * Tune.WEIGHT[index]
	end
	pulse(rig, Tune.COIL_WAVE, now + Tune.LAND_CURL, 1, share * Tune.LAND_COIL)
end

-- A cast of the class, `seconds` its beat (Shatter's fire, Awakening's roar).
function GargoyleTail.Cue(rig: TRig, cue: TCue, now: number, seconds: number?)
	rig.Cue = cue
	rig.CueAt = now
	rig.CueSeconds = seconds or 0
	rig.IsCueCrackDue = cue == "Shatter"
	if cue == "Ward" then crack(rig, now, Tune.WARD_CRACK) end
end

-- An equipment trick's jolt (EquipmentWearController.Jolt): a stomp slams it as a landing does, a roar raises it as
-- Awakening does, the shield bursting flinches it, the shield growing twitches the blade.
function GargoyleTail.Jolt(rig: TRig, jolt: TJolt, now: number, seconds: number?)
	if jolt == "Stomp" then
		land(rig, now, 1)
	elseif jolt == "Roar" then
		rig.Excitement = 1
		GargoyleTail.Cue(rig, "Awaken", now, seconds or Tune.ROAR_SECONDS)
	elseif jolt == "ShieldBurst" then
		GargoyleTail.Flinch(rig, now, 1)
	elseif jolt == "ShieldGrown" then
		pulse(rig, Tune.TWITCH, now, nextSide(rig), 1)
	end
end

-- The rig is let go. Its pieces may stay on and be rigged again (a body grown): its trail goes with it, or each rig would
-- add its own, and its glow goes back to what the next one takes for its rest.
function GargoyleTail.Drop(rig: TRig)
	local trail = rig.Trail
	if trail then
		if trail.Attachment1 then trail.Attachment1:Destroy() end
		trail:Destroy()
	end
	if rig.Tip then rig.Tip:Destroy() end
	local surface = rig.Spade:FindFirstChildOfClass("SurfaceAppearance")
	if surface and rig.GlowShown ~= rig.GlowBase then surface.EmissiveStrength = rig.GlowBase end
end

-- `angle` as shown: itself near rest, easing toward `high` above 0 or `-low` below it and never reaching them.
local function soft(angle: number, low: number, high: number): number
	if angle >= 0 then return high * math.tanh(angle / high) end
	return low * math.tanh(angle / low)
end

-- One step of a spring toward `target`, held in [low, high] (a stop takes the speed into it).
local function spring(
	angle: number,
	velocity: number,
	target: number,
	omega: number,
	damping: number,
	low: number,
	high: number,
	dt: number
): (number, number)
	angle, velocity = springStep(angle, velocity, target, omega, damping, dt)
	if angle > high then
		angle = high
		if velocity > 0 then velocity = 0 end
	elseif angle < low then
		angle = low
		if velocity < 0 then velocity = 0 end
	end
	return angle, velocity
end

local function wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

local function smooth(u: number): number
	return u * u * (3 - 2 * u)
end

-- A wave's height `u` of the way through it: eased between its keys.
local function height(wave: TWave, u: number): number
	if u <= 0 or u >= 1 then return 0 end
	local keys = wave.Keys
	for index = 3, #keys, 2 do
		local at = keys[index]
		if u <= at then
			local from = keys[index - 2]
			local was = keys[index - 1]
			return was + (keys[index + 1] - was) * smooth((u - from) / (at - from))
		end
	end
	return 0
end

-- How far a cast's pose is `age` seconds into a beat of `seconds`: eased in, held, eased out.
local function held(age: number, seconds: number): number
	if age < 0 or age > seconds + Tune.CUE_OUT then return 0 end
	if age < Tune.CUE_IN then return smooth(age / Tune.CUE_IN) end
	if age <= seconds then return 1 end
	return 1 - smooth((age - seconds) / Tune.CUE_OUT)
end

local function schedule(rig: TRig, now: number)
	local random = rig.Random
	rig.TwitchAt = now + random:NextNumber(Tune.TWITCH_EVERY[1], Tune.TWITCH_EVERY[2])
	local side = if random:NextNumber() < 0.5 then 1 else -1
	pulse(rig, Tune.TWITCH, now, side, random:NextNumber(Tune.TWITCH_SIZE[1], Tune.TWITCH_SIZE[2]))
	if random:NextNumber() < Tune.TWITCH_TWICE then
		local size = random:NextNumber(Tune.TWITCH_BACK_SIZE[1], Tune.TWITCH_BACK_SIZE[2])
		pulse(rig, Tune.TWITCH, now + Tune.TWITCH_AGAIN, -side, size)
	end
end

-- The crack's snap at the blade's point: its grit thrown off the point the way the blade goes, in the tail's painted
-- amber, and the amber flared.
local function snap(rig: TRig)
	rig.Flare = 1
	local tip = rig.Tip
	if not tip then return end
	local at = tip.WorldPosition
	local camera = Workspace.CurrentCamera
	if not camera or (at - camera.CFrame.Position).Magnitude > Tune.FX_RANGE then return end
	local way = at - rig.Spade.Position
	local up = if way.Magnitude > 1e-3 then way.Unit else Vector3.yAxis
	local glowOf = GargoyleTail.GlowOf
	local character = rig.Character
	local glow = if glowOf and character then glowOf(character) else nil
	local paint = if glow then fxPaint.Of(gargoyleFx.AMBER, glow.Top, glow.Bottom) else nil
	local size = gargoyleFx.Sized(Tune.CHIP_SIZE * rig.SpadePiece.Scale)
	if not paint then
		gargoyleFx.Burst("Chips", Tune.CHIP_COUNTS, at, up, size)
		return
	end
	gargoyleFx.Painted(paint, function()
		gargoyleFx.Burst("Chips", Tune.CHIP_COUNTS, at, up, size)
	end)
end

-- Each joint at its shown angles, its downward ones times `tuck`, composed down the chain (each joint's turn is on the
-- one before it, so the parent's carries it) into its Carried. With `isMeasured`, returns the lowest the low pieces'
-- corners go (studs, in the waist attachment's space).
local function lay(rig: TRig, tuck: number, isMeasured: boolean): number
	local carried = CFrame.identity
	local lowest = math.huge
	for _, link in rig.Links do
		local pitch = link.ShownPitch
		if pitch < 0 then
			pitch *= tuck
		end
		carried = carried
			* link.Pivot
			* CFrame.fromAxisAngle(Vector3.yAxis, link.ShownYaw)
			* CFrame.fromAxisAngle(Vector3.xAxis, pitch)
			* link.Unpivot
		link.Carried = carried
		local corners = link.Corners
		if not corners or not isMeasured then continue end
		for _, corner in corners do
			lowest = math.min(lowest, (carried * corner).Y)
		end
	end
	return lowest
end

-- Lays the chain at its shown angles, the downward ones eased back by the largest share that keeps the low pieces over
-- the floor (in EASE_STEPS halvings), and keeps that share in the angles shown. Only a downward angle can be eased, so
-- with none the floor is not measured.
local function layOverFloor(rig: TRig)
	local isTucked = false
	for _, link in rig.Links do
		if link.ShownPitch < 0 then
			isTucked = true
			break
		end
	end
	local floor = Tune.FLOOR + Tune.FLOOR_CLEAR
	if lay(rig, 1, isTucked) >= floor then return end
	local clears, fails = 0, 1
	for _ = 1, Tune.EASE_STEPS do
		local share = (clears + fails) / 2
		if lay(rig, share, true) >= floor then
			clears = share
		else
			fails = share
		end
	end

	lay(rig, clears, false)
	for _, link in rig.Links do
		if link.ShownPitch < 0 then
			link.ShownPitch *= clears
		end
	end
end

-- The amber's glow and the blade's trail for this frame; `cast` how far a cast holds it (0 to 1).
local function stepShine(rig: TRig, dt: number, now: number, cast: number)
	rig.Flare *= math.exp(-Tune.FLARE_FADE * dt)
	local breath = 0.5 + 0.5 * math.sin(rig.CoilPhase)
	local blaze = math.max(rig.Flare, cast)
	local glow = rig.GlowBase
		* (1 + Tune.BREATH * breath + Tune.EXCITED_GLOW * rig.Excitement + (Tune.BLAZE - 1) * blaze)
	if math.abs(glow - rig.GlowShown) >= Tune.GLOW_STEP then
		rig.GlowShown = glow
		-- Looked up at each write: a painting replaces the appearance.
		local surface = rig.Spade:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = glow end
	end

	local isOn = false
	local from, to = Tune.CRACK_TRAIL[1], Tune.CRACK_TRAIL[2]
	for _, each in rig.Pulses do
		local wave = each.Wave
		if wave ~= Tune.CRACK then continue end
		local u = (now - each.At - wave.Delay * (COUNT - 1)) / wave.Seconds
		if u >= from and u <= to then
			isOn = true
			break
		end
	end
	if isOn == rig.TrailOn then return end
	rig.TrailOn = isOn
	local trail = rig.Trail
	if trail then trail.Enabled = isOn end
end

-- How far the legs have come up under the root (0 to 1): turned under the torso or, `flying` that far, swung back.
local function legsUnder(rig: TRig, torso: CFrame, flying: number): number
	local under = 0
	for _, leg in rig.Legs do
		local frame = torso:ToObjectSpace(leg.CFrame)
		local look = frame.LookVector
		under = math.max(under, math.abs(math.atan2(-look.X, -look.Z)) / (math.pi / 2))
		if flying <= 0 then continue end
		-- The foot behind the hip tips the leg's up forward.
		local back = math.asin(math.clamp(-frame.UpVector.Z, -1, 1))
		under = math.max(under, math.clamp((back - Tune.LEGS_BACK_FROM) / Tune.LEGS_BACK_FULL, 0, 1) * flying)
	end

	return math.min(under, 1)
end

-- One frame of `rig` on a body whose root is `root`, flying on `beat` (nil: none) as far as `flying` (0 to 1).
function GargoyleTail.Step(rig: TRig, dt: number, now: number, root: BasePart, beat: TBeat?, flying: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 then return end
	local torso = rig.Torso.CFrame
	-- The body's speed eased first: a frame's own difference of it is mostly the physics' jitter.
	local measured = root.AssemblyLinearVelocity
	local was = rig.Velocity or measured
	local velocity = was + (measured - was) * (1 - math.exp(-Tune.SMOOTH * dt))
	rig.Velocity = velocity
	local push = torso:VectorToObjectSpace((velocity - was) / dt)
	local look = root.CFrame.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	local torsoLook = torso.LookVector
	local twist = wrap(math.atan2(-torsoLook.X, -torsoLook.Z) - heading)
	local headingTurn = if rig.Heading then wrap(heading - rig.Heading) else 0
	local turned = if rig.Heading then headingTurn + Tune.WHIP * wrap(twist - rig.Twist) else 0
	rig.Heading = heading
	rig.Twist = twist
	rig.Under += (legsUnder(rig, torso, flying) - rig.Under) * (1 - math.exp(-Tune.LEGS_EASE * dt))
	local under = rig.Under
	local turn = math.clamp(headingTurn / dt / Tune.TURN_FULL, -1, 1) * flying
	rig.Turn += (turn - rig.Turn) * (1 - math.exp(-Tune.TURN_EASE * dt))

	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local isAirborne = flying < 0.5 and math.abs(velocity.Y) > Tune.AIRBORNE
	local walkTarget = if isAirborne then 0 else math.min(speed / Tune.WALK_SPEED, 1) * (1 - flying)
	rig.Walk += (walkTarget - rig.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))
	local walk = rig.Walk
	local excited = rig.Excitement
	rig.Excitement = excited * math.exp(-Tune.EXCITE_FADE * dt)
	rig.CoilPhase += 2 * math.pi * Tune.COIL_HZ * (1 + (Tune.EXCITED_HZ - 1) * excited) * dt
	rig.LeanPhase += 2 * math.pi * Tune.LEAN_HZ * dt
	rig.GaitPhase += 2 * math.pi * (Tune.GAIT_HZ + speed * Tune.GAIT_HZ_PER_SPEED) * dt
	local still = (1 - walk) * (1 - flying)
	local air = math.clamp(-velocity.Y / Tune.AIR_SPEED, -1, 1) * (1 - flying)
	local stroke = if beat then math.clamp(beat.Size, 0, Tune.STROKE_MOST) * flying else 0
	local going = if beat then math.clamp(beat.Going, 0, 1) * flying else 0
	local phase = if beat then beat.Phase else 0

	if rig.FallSpeed > Tune.LAND_SPEED and velocity.Y > -1 then
		land(rig, now, math.clamp((rig.FallSpeed - Tune.LAND_SPEED) / (Tune.LAND_FULL - Tune.LAND_SPEED), 0.25, 1))
	end
	rig.FallSpeed = math.max(-velocity.Y, 0)

	-- Twitches only standing or hovering; a body walking or flying fast puts its next one off.
	if walk > 0.3 or isAirborne or going > 0.4 then
		rig.TwitchAt = math.max(rig.TwitchAt, now + Tune.TWITCH_SETTLE)
	elseif now >= rig.TwitchAt then
		schedule(rig, now)
	end

	-- The cast: Shatter's coil and Awakening's raise, each held over its beat; a shake that grows to Shatter's fire.
	local cue = rig.Cue
	local cueAge = now - rig.CueAt
	local coiled, raised, shake, cast = 0, excited * Tune.RAISED_SHARE, 0, 0
	if cue == "Shatter" then
		local hold = held(cueAge, rig.CueSeconds)
		coiled = hold
		cast = hold
		if cueAge <= rig.CueSeconds then
			shake = Tune.SHATTER_SHAKE * smooth(math.clamp(cueAge / math.max(rig.CueSeconds, 0.01), 0, 1))
		elseif rig.IsCueCrackDue then
			rig.IsCueCrackDue = false
			crack(rig, now, Tune.SHATTER_CRACK)
		end
	elseif cue == "Awaken" then
		local hold = held(cueAge, rig.CueSeconds)
		raised = math.max(raised, hold)
		shake = Tune.AWAKEN_SHAKE * hold
		cast = hold
	elseif cue == "Ward" then
		cast = 1 - smooth(math.clamp(cueAge / (Tune.CRACK.Seconds + Tune.CUE_OUT), 0, 1))
	end
	if cue and cueAge > rig.CueSeconds + Tune.CRACK.Seconds + Tune.CUE_OUT then rig.Cue = nil end
	local trembleAge = now - rig.TrembleAt
	local tremble = shake
	if trembleAge < Tune.TREMBLE_SECONDS then
		tremble += rig.Tremble * (1 - smooth(trembleAge / Tune.TREMBLE_SECONDS))
	end
	local shiver = if tremble > 0 then tremble * math.sin(now * Tune.TREMBLE_HZ * 2 * math.pi) else 0

	local pulses = rig.Pulses
	for index = #pulses, 1, -1 do
		local each = pulses[index]
		local wave = each.Wave
		local age = now - each.At
		if wave == Tune.CRACK and not each.IsSnapped then
			if (age - wave.Delay * (COUNT - 1)) / wave.Seconds >= Tune.CRACK_SNAP then
				each.IsSnapped = true
				snap(rig)
			end
		end
		if age > wave.Seconds + wave.Delay * COUNT then table.remove(pulses, index) end
	end

	local lean = math.sin(rig.LeanPhase)
	for index, link in rig.Links do
		local weight = Tune.WEIGHT[index]
		local most = Tune.PUSH_MOST * weight
		local coil = Tune.COIL[index] * math.sin(rig.CoilPhase - Tune.COIL_LAG * (index - 1))
		local gait = Tune.GAIT[index] * math.sin(rig.GaitPhase - Tune.GAIT_LAG * (index - 1))
		local wave = Tune.WAVE[index] * stroke * math.sin(2 * math.pi * (phase - Tune.WAVE_LAG * (index - 1)))
		local yawTarget = Tune.LEAN[index] * lean * still
			+ gait * walk
			+ Tune.RUDDER[index] * rig.Turn
			+ Tune.TREMBLE[index] * shiver
			+ math.clamp(-push.X * Tune.PUSH * weight, -most, most)
		local swung = math.clamp(-push.Z * Tune.PUSH * weight, -most, most)
		local pitchTarget = coil * (still + excited * (1 - still))
			+ Tune.STRIDE[index] * walk
			+ (Tune.FLIGHT[index] * Tune.FLIGHT_SHARE + Tune.GOING[index] * going) * flying
			- wave
			+ Tune.RAISED[index] * raised
			+ Tune.COIL_WAVE.Pitch[index] * coiled
			+ Tune.AIR[index] * air
			+ (if swung < 0 then swung * Tune.BRAKE else swung)
			- math.clamp(push.Y * Tune.PUSH_UP * weight, 0, most)
		for _, each in pulses do
			local shape = each.Wave
			local u = (now - each.At - shape.Delay * (index - 1)) / shape.Seconds
			local up = height(shape, u) * each.Size
			if up == 0 then continue end
			yawTarget += shape.Yaw[index] * math.abs(up) * each.Side
			pitchTarget += shape.Pitch[index] * up
		end

		if rig.IsFresh then
			link.Yaw = yawTarget
			link.Pitch = pitchTarget
		end
		link.Yaw -= turned * link.Inertia
		local swing, lift, tuck = Tune.SWING[index], Tune.LIFT[index], Tune.TUCK[index]
		local omega, damping = Tune.SPRING[index], Tune.DAMPING[index]
		link.Yaw, link.YawVelocity = spring(
			link.Yaw,
			link.YawVelocity,
			yawTarget,
			omega,
			damping,
			-swing * Tune.OVERRUN,
			swing * Tune.OVERRUN,
			dt
		)
		link.Pitch, link.PitchVelocity = spring(
			link.Pitch,
			link.PitchVelocity,
			pitchTarget,
			omega,
			damping,
			-tuck * Tune.OVERRUN,
			lift * Tune.OVERRUN,
			dt
		)
		link.ShownYaw = soft(link.Yaw - twist * Tune.COUNTER[index], swing, swing)
		link.ShownPitch = soft(link.Pitch + Tune.LEGS_LIFT[index] * under, tuck, lift)
	end

	layOverFloor(rig)
	for _, link in rig.Links do
		equipmentPieces.Move(link.Piece, link.Carried)
	end
	stepShine(rig, dt, now, cast)
	rig.IsFresh = false
end

-- What another tail hung from the same place is laid with (DragonTail): its links, over the same floor, and how it makes
-- way for the legs and the torso's turn.
GargoyleTail.Chain = table.freeze({
	LinkOf = linkOf,
	CornersOf = cornersOf,
	Lay = lay,
	LayOverFloor = layOverFloor,
	LegsUnder = legsUnder,
	LOW_FROM = LOW_FROM,
	LEGS_LIFT = Tune.LEGS_LIFT,
	COUNTER = Tune.COUNTER,
})

-- The angles each joint is shown at (radians: yaw, then pitch, root first), into `into` (emptied first): for a probe or
-- a film to read.
function GargoyleTail.Angles(rig: TRig, into: { number }): { number }
	table.clear(into)
	for _, link in rig.Links do
		table.insert(into, link.ShownYaw)
		table.insert(into, link.ShownPitch)
	end
	return into
end

return GargoyleTail
