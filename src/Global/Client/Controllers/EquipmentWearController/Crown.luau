-- The Lich's crown (make_crown.py's groups, exported as Crown and Crystal), floating over every Lich's head. It rides
-- the root (never the Head, which every clip moves) and everything it does is in the root's space: the hat point read
-- down the joints and followed on a stiff spring, a small trail and lean from the body's eased velocity, a little tilt
-- back, a bob out of step with the glide. Its crystal bobs, turns about its length and flares over the front crest
-- inside what make_crown.py's check_crystal held it to (Tune.CRYSTAL_*). Its points burn, its crystal has a halo and a
-- light, its band leaves wisps (Assets/effects/lich's Crown templates, through lichFx).
-- What its Lich does moves it: a cast hops and twirls it ablaze, the Doom mark landing nods it that way, a Doomsday
-- lifts it high, spinning and ablaze until it is over, the ray kicks it back (Cue); every kill sends the body's soul
-- into the crystal (Soul); a blow knocks it (Flinch); it forms as the body comes in. Every motion is a spring that
-- settles, and what is drawn (a size, a glow) is written only when it changes. Its soul painted (the COLORS pass), its
-- fire, light and souls are drawn in that colour (Paint).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local fxPaint = require(script.Parent.Parent.Parent.Utils.fxPaint)
local lichFx = require(script.Parent.Parent.Parent.Utils.lichFx)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

local RAD = math.pi / 180
local TAU = 2 * math.pi
local UP = Vector3.yAxis

export type TCue = "Mark" | "Cast" | "Rise" | "Fire" | "Settle"

local Tune = table.freeze({
	-- Where things are on the crown, in studs at an avatar's size from the head's HatAttachment it is worn by
	-- (LichCrown.json: the band's foot is 0.3305 over it), the crown's front -Z: the middle it turns about, and each
	-- point's tip (make_crown.py's tusks and hooks, the temples' pair first, then the back's, then the hooks').
	MIDDLE = Vector3.new(0, 0.58, 0),
	POINTS = table.freeze({
		Vector3.new(0.347, 2.151, -0.676),
		Vector3.new(-0.347, 2.151, -0.676),
		Vector3.new(0.194, 1.75, 0.882),
		Vector3.new(-0.194, 1.75, 0.882),
		Vector3.new(0.322, 1.427, -0.877),
		Vector3.new(-0.322, 1.427, -0.877),
	}),
	-- How much of the fire each point burns with (the temples' tall, the hooks' small).
	POINT_SHARE = table.freeze({ 1, 1, 0.8, 0.8, 0.55, 0.55 }),
	-- Studs the model's pixel is (make_crown.py's units), and how far its band's foot is over the HatAttachment.
	UNIT = 0.125,
	BAND_FOOT = 0.3305,

	-- The float, all in the root's space: the hat point followed on a stiff spring (radians a second, damping ratio:
	-- it smooths a clip's jolts and never trails the body); the body's speed eased at VELOCITY_EASE a share a second
	-- (its velocity, which comes smooth, never its place, which comes in uneven steps); trailed TRAIL studs a stud a
	-- second of that (TRAIL_UP up and down), eased toward TRAIL_MOST at most; leaning back from its way LEAN radians a
	-- stud a second, eased toward LEAN_MOST, on a spring that overshoots once as it stops.
	FOLLOW = 22,
	FOLLOW_DAMPING = 0.9,
	VELOCITY_EASE = 7,
	TRAIL = 0.006,
	TRAIL_UP = 0.004,
	TRAIL_MOST = 0.15,
	LEAN = 0.0045,
	LEAN_MOST = 8 * RAD,
	LEAN_SPRING = 9,
	LEAN_DAMPING = 0.5,
	-- Which way it faces follows the head's turn on the body on a spring, held back from the body's own turning
	-- TURN_LAG radians a radian a second (eased toward TURN_LAG_MOST); and this share of the head's pitch and roll on
	-- another (it floats level more than it nods).
	TURN_FOLLOW = 16,
	TURN_DAMPING = 0.85,
	TURN_LAG = 0.05,
	TURN_LAG_MOST = 6 * RAD,
	TILT_FOLLOW = 9,
	TILT_DAMPING = 0.45,
	TILT_SHARE = 0.35,
	-- Tilted back (its front up) this much at rest.
	BACK = 6 * RAD,
	-- It bobs BOB studs at BOB_HZ (the glide's is 0.5: never in step), sways YAW either way at YAW_HZ and rolls ROLL at
	-- ROLL_HZ.
	BOB = 0.06,
	BOB_HZ = 0.37,
	YAW = 5 * RAD,
	YAW_HZ = 0.11,
	ROLL = 2 * RAD,
	ROLL_HZ = 0.23,

	-- Kicks: its lift on a bouncy spring (a cast's hop, studs a second; a Doomsday's end drops it SETTLE_DROP, a soul
	-- caught hops it CATCH_HOP); a tip either way (radians a second, held softly inside TIP_MOST); a twirl about its up
	-- (radians a second), sprung back to the nearest whole turn; a push off its place (the ray's, studs a second).
	LIFT_SPRING = 12,
	LIFT_DAMPING = 0.35,
	TIP_SPRING = 14,
	TIP_DAMPING = 0.3,
	TIP_MOST = 22 * RAD,
	TWIRL_SPRING = 6,
	TWIRL_DAMPING = 0.55,
	CAST_HOP = 3.2,
	SETTLE_DROP = 1.6,
	CATCH_HOP = 0.5,
	CAST_TWIRL = 7,
	MARK_NOD = 2.6,
	FIRE_KICK = 6,
	FIRE_TIP = 4,
	NUDGE_SPRING = 10,
	NUDGE_DAMPING = 0.45,
	FLINCH_TIP = 6,
	FLINCH_DROP = 2.5,
	-- A Doomsday: it climbs RISE studs over its place, spins at SPIN radians a second (eased in at SPIN_EASE a share a
	-- second) and blazes until it is over, then settles back onto its whole turn.
	RISE = 1.3,
	SPIN = 3.2,
	SPIN_EASE = 2.5,

	-- The flare (0 at rest, 1 a full answer, at most FLARE_MOST): a spring the cues kick, held at FLARE_RISEN while a
	-- Doomsday lasts. It lifts and grows the crystal, raises the glow and the light.
	FLARE_SPRING = 9,
	FLARE_DAMPING = 0.45,
	FLARE_MOST = 1.33,
	FLARE_RISEN = 1,
	FLARE_CAST = 9,
	FLARE_MARK = 6,
	FLARE_FIRE = 14,
	FLARE_CATCH = 2.6,
	FLARE_FLINCH = -3,
	-- The blaze (how much harder the fire burns, 0 at rest, fed at most BLAZE_MOST): a cast adds BLAZE_CAST, a soul
	-- caught BLAZE_CATCH; it fades by BLAZE_FADE a second, held at BLAZE_RISEN while a Doomsday lasts.
	BLAZE_CAST = 1.2,
	BLAZE_CATCH = 0.3,
	BLAZE_FADE = 1.6,
	BLAZE_RISEN = 1.3,
	BLAZE_MOST = 1.5,

	-- The crystal (make_crown.py's units over its pivot): it rides CRYSTAL_LIFT up, bobs CRYSTAL_BOB at
	-- CRYSTAL_BOB_HZ, lifts CRYSTAL_FLARE_LIFT and grows CRYSTAL_GROW a whole flare (make_crown.py's check_crystal, swept
	-- over every flare and bob: 0.34 clear at the worst), and turns CRYSTAL_TURN radians a second, CRYSTAL_TURN_FLARE
	-- more a whole flare.
	CRYSTAL_LIFT = 0.5,
	CRYSTAL_BOB = 0.6,
	CRYSTAL_BOB_HZ = 0.53,
	CRYSTAL_FLARE_LIFT = 2.6,
	CRYSTAL_GROW = 0.3,
	CRYSTAL_TURN = 1.1,
	CRYSTAL_TURN_FLARE = 9,
	-- A size is written again only past this much change.
	SIZE_STEP = 0.004,

	-- The glow: the emissive mask's strength at rest (build_models.luau's Violet), breathing BREATH of it at
	-- BREATH_HZ, and FLARE_GLOW more a whole flare; written past GLOW_STEP of change. The light in the crystal: its
	-- range, LIGHT at rest and LIGHT_FLARE more a whole flare.
	GLOW = 0.7,
	BREATH = 0.25,
	BREATH_HZ = 0.6,
	FLARE_GLOW = 2.4,
	GLOW_STEP = 0.02,
	LIGHT = 0.12,
	LIGHT_FLARE = 0.15,
	LIGHT_RANGE = 12,

	-- What rides it, fed so many a second: each point's fire (its POINT_SHARE of it) and, blazing, its Blaze; a mote
	-- now and then; the crystal's halo, glints and drip; the band's wake, by how fast it goes (WAKE_SPEED studs a second
	-- is all of it).
	POINT_SIZE = 0.14,
	FLAMES = 9,
	BLAZE = 16,
	POINT_MOTES = 0.5,
	CRYSTAL_SIZE = Vector3.new(0.3, 0.6, 0.2),
	CRYSTAL_FEED = table.freeze({ Halo = 2.2, Glints = 2.5, Drip = 1.2 } :: { [string]: number }),
	CRYSTAL_FEED_FLARE = table.freeze({ Halo = 4, Glints = 10, Drip = 6 } :: { [string]: number }),
	WAKE_SIZE = Vector3.new(1.9, 0.2, 1.9),
	WAKE_DOWN = 0.05,
	WAKE = table.freeze({ Wisps = 2, Shade = 1 } :: { [string]: number }),
	WAKE_MOVING = table.freeze({ Wisps = 16, Shade = 5 } :: { [string]: number }),
	WAKE_SPEED = 18,
	-- Bursts: a cast's and the ray's (CrownFlare) and a mark's, smaller; at each point as a cast lands; its forming.
	CAST_BURST = table.freeze({
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		Pixels = NumberRange.new(5, 8),
		Shade = NumberRange.new(2, 3),
		Motes = NumberRange.new(3, 5),
		Afterglow = NumberRange.new(1, 1),
		Glints = NumberRange.new(3, 5),
	}),
	MARK_BURST = table.freeze({
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(3, 4),
		Pixels = NumberRange.new(3, 4),
		Motes = NumberRange.new(1, 2),
		Glints = NumberRange.new(1, 2),
	}),
	POINT_BURST = table.freeze({ Core = NumberRange.new(1, 1), Pixels = NumberRange.new(1, 2) }),
	CATCH_BURST = table.freeze({ Core = NumberRange.new(1, 1), Pixels = NumberRange.new(2, 4) }),
	FORM_BURST = table.freeze({
		Core = NumberRange.new(1, 1),
		Flames = NumberRange.new(10, 14),
		Pixels = NumberRange.new(6, 9),
		Shade = NumberRange.new(3, 4),
		Motes = NumberRange.new(4, 6),
		Glints = NumberRange.new(3, 4),
	}),
	CAST_SIZE = 0.75,
	FIRE_SIZE = 1.25,
	MARK_SIZE = 0.5,
	POINT_BURST_SIZE = 0.4,
	CATCH_SIZE = 0.5,
	FORM_SIZE = 0.6,

	-- Forming: it grows out of nothing over FORM seconds, overshooting, and turns FORM_TURNS on the way; the crystal
	-- comes CRYSTAL_LATE after it. Only near the camera (further it is just there).
	FORM = 0.75,
	FORM_TURNS = 1,
	CRYSTAL_LATE = 0.12,
	FORM_RANGE = 90,

	-- Souls: a kill within SOUL_REACH studs sends one to the crystal, at most SOULS in the air a crown. It flies
	-- SOUL_SECONDS (by its way's length: SOUL_PER_STUD more a stud, at most SOUL_LONGEST) on a curve bent up
	-- SOUL_ARC of the way (SOUL_ARC_LEAST studs at least, SOUL_BEND of the way along) and to a side, quickening into the
	-- crystal; its head is fed SOUL_HEAD a second and it sheds SOUL_SHED.
	SOUL_REACH = 70,
	SOULS = 6,
	SOUL_SECONDS = 0.38,
	SOUL_PER_STUD = 1 / 110,
	SOUL_LONGEST = 0.85,
	SOUL_ARC = 0.3,
	SOUL_ARC_LEAST = 3,
	SOUL_BEND = 0.35,
	SOUL_SIDE = 0.25,
	SOUL_HEAD = 90,
	SOUL_SHED = 40,
	SOUL_SIZE = Vector3.new(0.2, 0.2, 0.2),
	-- Spare soul boxes kept for the next kills.
	SPARE_SOULS = 16,

	-- Longer than this between two frames is taken as this.
	MAX_DT = 1 / 20,
})

type TSoul = {
	Rider: lichFx.TRider,
	Trail: Trail?,
	From: Vector3,
	Bend: Vector3,
	At: number,
	Seconds: number,
}

export type TRig = {
	Crown: equipmentPieces.TPiece,
	Crystal: equipmentPieces.TPiece?,
	Root: BasePart,
	Hat: Attachment,
	-- The joints the head hangs from the root by (nil when the body has none: the head is read then).
	Waist: Motor6D?,
	Neck: Motor6D?,
	-- How many times its own size it is drawn (its piece's Scale: the body's times ADJUST's size), and how many times an
	-- avatar's own size its body is (what its speeds and reach are measured against).
	Scale: number,
	BodyScale: number,
	-- Its pieces' handles: the glow is written to whatever appearance each wears when it is (a painting replaces it).
	Handles: { BasePart },
	Light: PointLight,
	-- Its fire's colours as its soul is painted (fxPaint), nil for its own.
	Paint: fxPaint.TPaint?,
	Phase: number,
	-- All in the root's space: where it floats and that spring's speed; the body's eased speed; its lean either way;
	-- a kick's push; its turn off the body, pitch and roll and their speeds; the body's eased turning.
	Rel: Vector3?,
	RelVelocity: Vector3,
	Velocity: Vector3,
	LeanX: number,
	LeanXVelocity: number,
	LeanZ: number,
	LeanZVelocity: number,
	Nudge: Vector3,
	NudgeVelocity: Vector3,
	Yaw: number?,
	YawVelocity: number,
	Turning: number,
	Pitch: number,
	PitchVelocity: number,
	Roll: number,
	RollVelocity: number,
	-- The kicks' springs: its lift, its tip either way, its twirl about its up.
	Lift: number,
	LiftVelocity: number,
	TipX: number,
	TipXVelocity: number,
	TipZ: number,
	TipZVelocity: number,
	Twirl: number,
	TwirlVelocity: number,
	-- The way the next cast twirls it (1 or -1).
	TwirlWay: number,
	-- A Doomsday lasts: risen, spinning, held flared and ablaze.
	IsRisen: boolean,
	Flare: number,
	FlareVelocity: number,
	Blaze: number,
	-- The crystal's turn about its length; the sizes and glow last written.
	Turn: number,
	CrownScale: number,
	CrystalScale: number,
	Glow: number,
	-- os.clock it began to form (nil: not yet stepped).
	FormAt: number?,
	-- What rides it (nil while the place lacks the kit).
	Points: { lichFx.TRider },
	Halo: lichFx.TRider?,
	Wake: lichFx.TRider?,
	Souls: { TSoul },
	-- Its last drawn frames: the spot in the world, the crown in the spot's space.
	Spot: CFrame,
	Frame: CFrame,
	IsHidden: boolean,
	-- Both joints' C0, written once: the float goes in their Transform (a C0 write solves the whole body again,
	-- performance/18). The Adjusts it was written against: equipmentPieces.Readjust writes a C0 of its own, and a new
	-- Adjust with it.
	Rest: CFrame,
	RestInverse: CFrame,
	CrownAdjust: CFrame,
	CrystalAdjust: CFrame,
}

local Crown = {}

local NAMES = table.freeze({ Crown = "Crown", Crystal = "Crystal" })

local spareSouls: { TSoul } = {}
local random = Random.new()

-- The crown's parts among `parts` (one mark's), or nil when they are not it. Both ride the root from here on, put at
-- the hat point as it is now until the first step.
function Crown.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local crown, crystal = nil, nil
	for _, piece in parts do
		local name = piece.Accessory.Name
		if name == NAMES.Crown then
			crown = piece
		elseif name == NAMES.Crystal and piece.Pivot then
			crystal = piece
		end
	end
	-- A crown with no crystal is another's (a champion's, worn as a cosmetic), welded on as any piece.
	if not crown or not crystal then return nil end
	local hat = crown.BodyAttachment
	local weld = crown.Weld
	local head = if hat then hat.Parent else nil
	local body = if head then head.Parent else nil
	local root = if body then body:FindFirstChild("HumanoidRootPart") else nil
	if not hat or not weld or not head or not head:IsA("BasePart") or not root or not root:IsA("BasePart") then
		return nil
	end

	local spot = root.CFrame:ToObjectSpace(hat.WorldCFrame) * crown.Adjust
	local waist = root:FindFirstChild("RootJoint")
	local torso = (body :: Model):FindFirstChild("Torso")
	local neck = if torso then torso:FindFirstChild("Neck") else nil
	local handles = table.create(#parts)
	for _, piece in parts do
		local held = piece.Weld
		if held then
			held.Part0 = root
			held.C0 = spot
		end
		table.insert(handles, piece.Handle)
	end
	local light = Instance.new("PointLight")
	light.Name = "CrownLight"
	light.Color = lichFx.VIOLET
	light.Shadows = false
	light.Brightness = Tune.LIGHT
	light.Parent = if crystal then crystal.Handle else crown.Handle

	local scale = crown.Scale
	light.Range = Tune.LIGHT_RANGE * scale
	return {
		Crown = crown,
		Crystal = crystal,
		Root = root,
		Hat = hat,
		Waist = if waist and waist:IsA("Motor6D") then waist else nil,
		Neck = if neck and neck:IsA("Motor6D") then neck else nil,
		Scale = scale,
		BodyScale = equipmentPieces.BodyScale(body :: Model),
		Handles = handles,
		Light = light,
		Paint = nil,
		Phase = random:NextNumber(0, 100),
		Rel = nil,
		RelVelocity = Vector3.zero,
		Velocity = Vector3.zero,
		LeanX = 0,
		LeanXVelocity = 0,
		LeanZ = 0,
		LeanZVelocity = 0,
		Nudge = Vector3.zero,
		NudgeVelocity = Vector3.zero,
		Yaw = nil,
		YawVelocity = 0,
		Turning = 0,
		Pitch = 0,
		PitchVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
		Lift = 0,
		LiftVelocity = 0,
		TipX = 0,
		TipXVelocity = 0,
		TipZ = 0,
		TipZVelocity = 0,
		Twirl = 0,
		TwirlVelocity = 0,
		TwirlWay = 1,
		IsRisen = false,
		Flare = 0,
		FlareVelocity = 0,
		Blaze = 0,
		Turn = random:NextNumber(0, TAU),
		CrownScale = 1,
		CrystalScale = 1,
		Glow = -1,
		FormAt = nil,
		Points = {},
		Halo = nil,
		Wake = nil,
		Souls = {},
		Spot = hat.WorldCFrame,
		Frame = CFrame.identity,
		IsHidden = false,
		Rest = spot,
		RestInverse = spot:Inverse(),
		CrownAdjust = crown.Adjust,
		CrystalAdjust = crystal.Adjust,
	}
end

-- Where the crystal's middle is in the world now (the crown's middle when it has none).
local function crystalPoint(rig: TRig): Vector3
	local crystal = rig.Crystal
	local pivot = if crystal then crystal.Pivot else nil
	if crystal and pivot then return crystal.Handle.CFrame * pivot.Position end
	return rig.Spot * rig.Frame * (Tune.MIDDLE * rig.Scale)
end

-- Throws the kit's template `name` in the crown's paint (lichFx.Burst).
local function burst(rig: TRig, name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3, size: number)
	local paint = rig.Paint
	if not paint then
		lichFx.Burst(name, counts, at, up, size)
		return
	end
	lichFx.Painted(paint, function()
		lichFx.Burst(name, counts, at, up, size)
	end)
end

-- Draws its fire, light and souls in `glow`, its soul's paint (EquipmentCore.GlowOf; a fade runs over a particle's
-- life), or its own violet with none.
function Crown.Paint(rig: TRig, glow: ColorsCore.TPaint?)
	local paint = if glow then fxPaint.Of(lichFx.VIOLET, glow.Top, glow.Bottom) else nil
	if rig.Paint == paint then return end
	rig.Paint = paint
	rig.Light.Color = fxPaint.Color(lichFx.VIOLET, paint)
	for _, rider in rig.Points do
		fxPaint.Apply(rider.Box, paint)
	end
	if rig.Halo then fxPaint.Apply(rig.Halo.Box, paint) end
	if rig.Wake then fxPaint.Apply(rig.Wake.Box, paint) end
	for _, soul in rig.Souls do
		fxPaint.Apply(soul.Rider.Box, paint)
	end
end

-- What its Lich did: `at` is where the Doom mark landed (Mark).
function Crown.Cue(rig: TRig, cue: TCue, at: Vector3?)
	if rig.IsHidden then return end
	local size = lichFx.Sized(Tune.CAST_SIZE * rig.Scale)
	if cue == "Cast" then
		rig.LiftVelocity += Tune.CAST_HOP * rig.Scale
		-- Twirled the other way each time.
		rig.TwirlVelocity += Tune.CAST_TWIRL * rig.TwirlWay
		rig.TwirlWay = -rig.TwirlWay
		rig.FlareVelocity += Tune.FLARE_CAST
		rig.Blaze += Tune.BLAZE_CAST
		burst(rig, "CrownFlare", Tune.CAST_BURST, crystalPoint(rig), UP, size)
		local drawn = rig.Spot * rig.Frame
		local pointSize = lichFx.Sized(Tune.POINT_BURST_SIZE * rig.Scale)
		for _, point in Tune.POINTS do
			burst(rig, "CrownCatch", Tune.POINT_BURST, drawn * (point * rig.Scale), UP, pointSize)
		end
	elseif cue == "Mark" then
		rig.FlareVelocity += Tune.FLARE_MARK
		rig.Blaze += Tune.BLAZE_CATCH
		burst(rig, "CrownFlare", Tune.MARK_BURST, crystalPoint(rig), UP, lichFx.Sized(Tune.MARK_SIZE * rig.Scale))
		if not at then return end
		-- Nodded toward it, in the crown's own space (its front -Z).
		local toward = (rig.Spot * rig.Frame):VectorToObjectSpace(at - rig.Spot.Position)
		local flat = Vector3.new(toward.X, 0, toward.Z)
		if flat.Magnitude < 1e-3 then return end
		flat = flat.Unit
		rig.TipXVelocity += flat.Z * Tune.MARK_NOD
		rig.TipZVelocity -= flat.X * Tune.MARK_NOD
	elseif cue == "Rise" then
		rig.IsRisen = true
		rig.FlareVelocity += Tune.FLARE_CAST
		burst(rig, "CrownFlare", Tune.CAST_BURST, crystalPoint(rig), UP, size)
	elseif cue == "Fire" then
		rig.FlareVelocity += Tune.FLARE_FIRE
		rig.Blaze += Tune.BLAZE_CAST
		rig.TipXVelocity += Tune.FIRE_TIP
		-- Back off its front, in the root's space (+Z).
		rig.NudgeVelocity += Vector3.zAxis * (Tune.FIRE_KICK * rig.Scale)
		burst(rig, "CrownFlare", Tune.CAST_BURST, crystalPoint(rig), UP, lichFx.Sized(Tune.FIRE_SIZE * rig.Scale))
	elseif cue == "Settle" then
		rig.IsRisen = false
		rig.LiftVelocity -= Tune.SETTLE_DROP * rig.Scale
		burst(rig, "CrownFlare", Tune.MARK_BURST, crystalPoint(rig), UP, size)
	end
end

-- Its Lich took a blow worth `share` of their health: it is knocked aside and down, and its light dims a moment.
function Crown.Flinch(rig: TRig, share: number)
	local strength = math.clamp(0.4 + share * 4, 0.4, 1.5)
	local angle = random:NextNumber(0, TAU)
	rig.TipXVelocity += math.cos(angle) * Tune.FLINCH_TIP * strength
	rig.TipZVelocity += math.sin(angle) * Tune.FLINCH_TIP * strength
	rig.LiftVelocity -= Tune.FLINCH_DROP * strength * rig.Scale
	rig.FlareVelocity += Tune.FLARE_FLINCH * strength
end

local function takeSoul(at: Vector3): TSoul?
	local spare = table.remove(spareSouls)
	if spare then
		spare.Rider.Box.CFrame = CFrame.new(at)
		return spare
	end
	local rider = lichFx.Stand("CrownSoul", Tune.SOUL_SIZE, CFrame.new(at))
	if not rider then return nil end
	local trail = lichFx.Ribbon("CrownSoulTrail", rider.Box, Vector3.new(0, 0.2, 0), Vector3.new(0, -0.2, 0))
	return { Rider = rider, Trail = trail, From = at, Bend = at, At = 0, Seconds = 0 }
end

local function giveSoul(soul: TSoul)
	local trail = soul.Trail
	if trail then trail.Enabled = false end
	if #spareSouls < Tune.SPARE_SOULS then
		table.insert(spareSouls, soul)
		return
	end
	lichFx.Unride(soul.Rider, 1)
end

-- Its Lich killed a body whose chest was at `from`: its soul flies into the crystal.
function Crown.Soul(rig: TRig, from: Vector3, now: number)
	if rig.IsHidden or not rig.FormAt or #rig.Souls >= Tune.SOULS then return end
	local to = crystalPoint(rig)
	local way = to - from
	local far = way.Magnitude
	if far > Tune.SOUL_REACH * rig.BodyScale or far < 1e-3 then return end
	local soul = takeSoul(from)
	if not soul then return end
	-- A spare soul may have flown to another crown, in another paint.
	fxPaint.Apply(soul.Rider.Box, rig.Paint)

	local side = way:Cross(UP)
	side = if side.Magnitude > 1e-3 then side.Unit else Vector3.xAxis
	local arc = math.max(Tune.SOUL_ARC * far, Tune.SOUL_ARC_LEAST)
	soul.From = from
	soul.Bend = from + way * Tune.SOUL_BEND + UP * arc + side * (random:NextNumber(-1, 1) * Tune.SOUL_SIDE * far)
	soul.At = now
	soul.Seconds = math.min(Tune.SOUL_SECONDS + far * Tune.SOUL_PER_STUD, Tune.SOUL_LONGEST)
	local trail = soul.Trail
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	table.insert(rig.Souls, soul)
end

-- Lets the fire, halo and wake go: what they threw lives out its life where it is.
local function shedRiders(rig: TRig)
	local riders = table.clone(rig.Points)
	if rig.Halo then table.insert(riders, rig.Halo) end
	if rig.Wake then table.insert(riders, rig.Wake) end
	for _, rider in riders do
		rider.Box.Anchored = true
		local weld = rider.Weld
		if weld then weld:Destroy() end
		lichFx.Unride(rider, 1.2)
	end
	table.clear(rig.Points)
	rig.Halo = nil
	rig.Wake = nil
end

-- Lets everything that rides it go (the crown is taken off or its body is gone).
function Crown.Drop(rig: TRig)
	shedRiders(rig)
	for _, soul in rig.Souls do
		giveSoul(soul)
	end
	table.clear(rig.Souls)
	-- Its light is its own, never its piece's: a stage that rigs the same crown again (ADJUST's size) added one each
	-- time, and they stacked.
	rig.Light:Destroy()
end

local function soft(angle: number, most: number): number
	return most * math.tanh(angle / most)
end

local function spring(value: number, velocity: number, target: number, omega: number, damping: number, dt: number)
	velocity += (omega * omega * (target - value) - 2 * damping * omega * velocity) * dt
	return value + velocity * dt, velocity
end

local function springVector(
	value: Vector3,
	velocity: Vector3,
	target: Vector3,
	omega: number,
	damping: number,
	dt: number
): (Vector3, Vector3)
	velocity += ((target - value) * (omega * omega) - velocity * (2 * damping * omega)) * dt
	return value + velocity * dt, velocity
end

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

-- Out of nothing to past whole and back (an overshoot of about a tenth), slow to leave nothing.
local function backOut(t: number): number
	t = t * t * (3 - 2 * t)
	local c = 1.70158
	local u = t - 1
	return 1 + (c + 1) * u * u * u + c * u * u
end

-- What rides it, made once the kit is in the place (until then nothing does).
local function dress(rig: TRig)
	local handle = rig.Crown.Handle
	local at = rig.Crown.Attachment.Position
	local scale = rig.Scale
	if #rig.Points == 0 then
		for _, point in Tune.POINTS do
			local rider = lichFx.Ride(
				"CrownPoint",
				handle,
				Vector3.one * (Tune.POINT_SIZE * scale),
				CFrame.new(at + point * scale),
				scale
			)
			if not rider then break end
			fxPaint.Apply(rider.Box, rig.Paint)
			table.insert(rig.Points, rider)
		end
	end
	local crystal = rig.Crystal
	local pivot = if crystal then crystal.Pivot else nil
	if not rig.Halo and crystal and pivot then
		rig.Halo =
			lichFx.Ride("CrownCrystal", crystal.Handle, Tune.CRYSTAL_SIZE * scale, CFrame.new(pivot.Position), scale)
		if rig.Halo then fxPaint.Apply(rig.Halo.Box, rig.Paint) end
	end
	if not rig.Wake then
		local band = at + Vector3.new(0, (Tune.BAND_FOOT - Tune.WAKE_DOWN) * scale, 0)
		rig.Wake = lichFx.Ride("CrownWake", handle, Tune.WAKE_SIZE * scale, CFrame.new(band), scale)
		if rig.Wake then fxPaint.Apply(rig.Wake.Box, rig.Paint) end
	end
end

-- The hat point in the root's space, worked out down the joints (the root, the waist, the neck), as the body will be
-- drawn: read off the head against the root, the two came from different moments and it jumped up to 0.3 studs a
-- frame at a run.
local function hatOnBody(rig: TRig, root: CFrame): CFrame
	local waist, neck = rig.Waist, rig.Neck
	if not waist or not neck then return root:ToObjectSpace(rig.Hat.WorldCFrame) * rig.Crown.Adjust end
	return waist.C0
		* waist.Transform
		* waist.C1:Inverse()
		* neck.C0
		* neck.Transform
		* neck.C1:Inverse()
		* rig.Hat.CFrame
		* rig.Crown.Adjust
end

-- The float this frame, in the root's space: the spot (where it floats and faces) and the crown about its middle in
-- the spot's space (its lean, tips, tilt, twirl, bob and lift). Nothing here reads where the root is in the world (its
-- place comes in uneven steps: chased through the world, the crown jumped about): it rides the root exactly, and only
-- the body's pose and eased velocity move it on it.
local function float(rig: TRig, dt: number, now: number): (CFrame, CFrame)
	local root = rig.Root.CFrame
	local hat = hatOnBody(rig, root)
	local scale = rig.Scale

	-- The hat point on the body, on a stiff spring.
	local rel
	rel, rig.RelVelocity =
		springVector(rig.Rel or hat.Position, rig.RelVelocity, hat.Position, Tune.FOLLOW, Tune.FOLLOW_DAMPING, dt)
	rig.Rel = rel

	-- The body's speed and turning, eased, in its own space.
	local ease = 1 - math.exp(-Tune.VELOCITY_EASE * dt)
	local velocity = root:VectorToObjectSpace(rig.Root.AssemblyLinearVelocity)
	rig.Velocity += (velocity - rig.Velocity) * ease
	rig.Turning += (rig.Root.AssemblyAngularVelocity.Y - rig.Turning) * ease
	local moving = rig.Velocity / rig.BodyScale
	local trail = Vector3.new(-moving.X * Tune.TRAIL, -moving.Y * Tune.TRAIL_UP, -moving.Z * Tune.TRAIL)
	local far = trail.Magnitude
	if far > 1e-4 then trail = trail * (Tune.TRAIL_MOST * math.tanh(far / Tune.TRAIL_MOST) / far) end
	-- Leaning back from its way: going ahead its front lifts, going right its top goes left.
	rig.LeanX, rig.LeanXVelocity = spring(
		rig.LeanX,
		rig.LeanXVelocity,
		soft(-moving.Z * Tune.LEAN, Tune.LEAN_MOST),
		Tune.LEAN_SPRING,
		Tune.LEAN_DAMPING,
		dt
	)
	rig.LeanZ, rig.LeanZVelocity = spring(
		rig.LeanZ,
		rig.LeanZVelocity,
		soft(moving.X * Tune.LEAN, Tune.LEAN_MOST),
		Tune.LEAN_SPRING,
		Tune.LEAN_DAMPING,
		dt
	)
	rig.Nudge, rig.NudgeVelocity =
		springVector(rig.Nudge, rig.NudgeVelocity, Vector3.zero, Tune.NUDGE_SPRING, Tune.NUDGE_DAMPING, dt)

	-- The head's turn on the body, pitch and roll, followed on springs.
	local look = hat.LookVector
	local heading = math.atan2(-look.X, -look.Z)
	-- Toward the heading the shorter way round.
	local was = rig.Yaw or heading
	local yaw
	yaw, rig.YawVelocity =
		spring(was, rig.YawVelocity, was + wrap(heading - was), Tune.TURN_FOLLOW, Tune.TURN_DAMPING, dt)
	yaw = heading + wrap(yaw - heading)
	rig.Yaw = yaw
	local turnLag = soft(-rig.Turning * Tune.TURN_LAG, Tune.TURN_LAG_MOST)
	-- Pitch is the look's climb; roll is how far the head's right side has climbed (+ to its left, as an angle about
	-- its front is).
	local headPitch = math.asin(math.clamp(look.Y, -1, 1))
	local headRoll = math.asin(math.clamp(hat.RightVector.Y, -1, 1))
	rig.Pitch, rig.PitchVelocity =
		spring(rig.Pitch, rig.PitchVelocity, headPitch * Tune.TILT_SHARE, Tune.TILT_FOLLOW, Tune.TILT_DAMPING, dt)
	rig.Roll, rig.RollVelocity =
		spring(rig.Roll, rig.RollVelocity, headRoll * Tune.TILT_SHARE, Tune.TILT_FOLLOW, Tune.TILT_DAMPING, dt)

	-- The kicks.
	rig.Lift, rig.LiftVelocity = spring(
		rig.Lift,
		rig.LiftVelocity,
		if rig.IsRisen then Tune.RISE * scale else 0,
		Tune.LIFT_SPRING,
		Tune.LIFT_DAMPING,
		dt
	)
	rig.TipX, rig.TipXVelocity = spring(rig.TipX, rig.TipXVelocity, 0, Tune.TIP_SPRING, Tune.TIP_DAMPING, dt)
	rig.TipZ, rig.TipZVelocity = spring(rig.TipZ, rig.TipZVelocity, 0, Tune.TIP_SPRING, Tune.TIP_DAMPING, dt)
	if rig.IsRisen then
		rig.TwirlVelocity += (Tune.SPIN - rig.TwirlVelocity) * (1 - math.exp(-Tune.SPIN_EASE * dt))
		rig.Twirl = (rig.Twirl + rig.TwirlVelocity * dt) % TAU
	else
		-- Back onto the nearest whole turn the way it goes, so a spin ends facing front.
		local home = math.round(rig.Twirl / TAU) * TAU
		rig.Twirl, rig.TwirlVelocity =
			spring(rig.Twirl, rig.TwirlVelocity, home, Tune.TWIRL_SPRING, Tune.TWIRL_DAMPING, dt)
		if math.abs(rig.Twirl - home) < 1e-3 and math.abs(rig.TwirlVelocity) < 1e-2 then
			rig.Twirl -= home
		end
	end

	local spot = CFrame.new(rel + trail + rig.Nudge) * CFrame.fromEulerAnglesYXZ(0, yaw + turnLag, 0)
	local phase = rig.Phase + now
	local bob = Tune.BOB * scale * math.sin(phase * Tune.BOB_HZ * TAU) + rig.Lift
	local sway = Tune.YAW * math.sin(phase * Tune.YAW_HZ * TAU)
	local wobble = Tune.ROLL * math.sin(phase * Tune.ROLL_HZ * TAU + 1.3)
	local tipX = soft(rig.TipX, Tune.TIP_MOST)
	local tipZ = soft(rig.TipZ, Tune.TIP_MOST)
	local middle = CFrame.new(Tune.MIDDLE * scale)
	local frame = CFrame.new(0, bob, 0)
		* middle
		* CFrame.fromEulerAnglesYXZ(
			Tune.BACK + rig.Pitch + rig.LeanX + tipX,
			sway + rig.Twirl,
			rig.Roll + rig.LeanZ + tipZ + wobble
		)
		* middle:Inverse()
	return spot, frame
end

local function stepCrystal(rig: TRig, crystal: equipmentPieces.TPiece, dt: number, now: number, frame: CFrame)
	local pivot = crystal.Pivot
	if not pivot then return end
	local flare = math.clamp(rig.Flare, -0.15, Tune.FLARE_MOST)
	rig.Turn = (rig.Turn + (Tune.CRYSTAL_TURN + Tune.CRYSTAL_TURN_FLARE * math.max(flare, 0)) * dt) % TAU
	local units = Tune.CRYSTAL_LIFT
		+ Tune.CRYSTAL_BOB * math.sin((rig.Phase + now) * Tune.CRYSTAL_BOB_HZ * TAU + 2.1)
		+ Tune.CRYSTAL_FLARE_LIFT * flare
	local grow = 1 + Tune.CRYSTAL_GROW * flare
	-- Forming, it comes in a beat after the crown.
	local formAt = rig.FormAt
	if formAt then
		local t = math.clamp((now - formAt - Tune.CRYSTAL_LATE) / Tune.FORM, 0, 1)
		if t < 1 then
			grow *= math.max(backOut(t), 0.01)
		end
	end
	-- The pivot in the spot's space: where it turns about its length (the crown's own frame carries it).
	local about = pivot.Position - crystal.Attachment.Position
	local at = CFrame.new(about)
	local moved = frame
		* CFrame.new(0, units * Tune.UNIT * rig.Scale, 0)
		* at
		* CFrame.Angles(0, rig.Turn, 0)
		* at:Inverse()
	if math.abs(grow - rig.CrystalScale) > Tune.SIZE_STEP then
		rig.CrystalScale = grow
		equipmentPieces.MoveScaled(crystal, moved, pivot.Position, Vector3.one * grow)
	else
		equipmentPieces.MoveAt(crystal, moved, pivot.Position, Vector3.one * rig.CrystalScale)
	end
end

local function feed(rig: TRig, dt: number, speed: number)
	local blaze = rig.Blaze
	for index, rider in rig.Points do
		local share = Tune.POINT_SHARE[index] or 1
		lichFx.Feed(rider, "Flames", Tune.FLAMES * share, dt)
		lichFx.Feed(rider, "Motes", Tune.POINT_MOTES, dt)
		if blaze > 0 then lichFx.Feed(rider, "Blaze", Tune.BLAZE * share * math.min(blaze, Tune.BLAZE_MOST), dt) end
	end
	local halo = rig.Halo
	if halo then
		local flare = math.clamp(rig.Flare, 0, Tune.FLARE_MOST)
		for layer, rate in Tune.CRYSTAL_FEED do
			lichFx.Feed(halo, layer, rate + Tune.CRYSTAL_FEED_FLARE[layer] * flare, dt)
		end
	end
	local wake = rig.Wake
	if wake then
		local moving = math.clamp(speed / (Tune.WAKE_SPEED * rig.BodyScale), 0, 1)
		for layer, rate in Tune.WAKE do
			lichFx.Feed(wake, layer, rate + Tune.WAKE_MOVING[layer] * moving, dt)
		end
	end
end

local function glow(rig: TRig, now: number)
	local flare = math.clamp(rig.Flare, -0.3, Tune.FLARE_MOST)
	local breath = math.sin((rig.Phase + now) * Tune.BREATH_HZ * TAU)
	local strength = math.max(Tune.GLOW * (1 + Tune.BREATH * breath) + Tune.FLARE_GLOW * flare, 0)
	if math.abs(strength - rig.Glow) < Tune.GLOW_STEP then return end
	rig.Glow = strength
	for _, handle in rig.Handles do
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = strength end
	end
	rig.Light.Brightness = math.max(Tune.LIGHT * (1 + Tune.BREATH * breath) + Tune.LIGHT_FLARE * flare, 0)
end

local function stepSouls(rig: TRig, dt: number, now: number)
	local souls = rig.Souls
	if #souls == 0 then return end
	local to = crystalPoint(rig)
	for index = #souls, 1, -1 do
		local soul = souls[index]
		local t = math.clamp((now - soul.At) / soul.Seconds, 0, 1)
		-- Quickening into the crystal, on a curve through its bend toward where the crystal is now.
		local u = t * t * (1.6 - 0.6 * t)
		local a = soul.From:Lerp(soul.Bend, u)
		local b = soul.Bend:Lerp(to, u)
		local at = a:Lerp(b, u)
		soul.Rider.Box.CFrame = CFrame.new(at)
		if t < 1 then
			lichFx.Feed(soul.Rider, "Head", Tune.SOUL_HEAD, dt)
			lichFx.Feed(soul.Rider, "Shed", Tune.SOUL_SHED, dt)
			continue
		end
		souls[index] = souls[#souls]
		souls[#souls] = nil
		local came = to - b
		burst(
			rig,
			"CrownCatch",
			Tune.CATCH_BURST,
			to,
			if came.Magnitude > 1e-3 then came.Unit else UP,
			lichFx.Sized(Tune.CATCH_SIZE * rig.Scale)
		)
		rig.FlareVelocity += Tune.FLARE_CATCH
		rig.Blaze += Tune.BLAZE_CATCH
		rig.LiftVelocity += Tune.CATCH_HOP * rig.Scale
		giveSoul(soul)
	end
end

-- Puts both joints' C0 back at the rest a Readjust wrote over.
local function rest(rig: TRig)
	local crown, crystal = rig.Crown, rig.Crystal
	rig.CrownAdjust = crown.Adjust
	if crown.Weld then crown.Weld.C0 = rig.Rest end
	if not crystal then return end
	rig.CrystalAdjust = crystal.Adjust
	if crystal.Weld then crystal.Weld.C0 = rig.Rest end
end

-- Follows a new size of its piece (ADJUST's, set in place by equipmentPieces.Readjust) without forming again: its light
-- reaches as far as it is big, and what rides it is made again at the size and the spots it now has.
local function resize(rig: TRig)
	rest(rig)
	local scale = rig.Crown.Scale
	rig.Scale = scale
	rig.Light.Range = Tune.LIGHT_RANGE * scale
	shedRiders(rig)
end

-- One frame of `rig`.
function Crown.Step(rig: TRig, dt: number, now: number)
	dt = math.min(dt, Tune.MAX_DT)
	if dt <= 0 or not rig.Root.Parent then return end
	-- A body gone down is hidden (its bricks are its look): nothing burns over it.
	local isHidden = rig.Crown.Handle.Transparency > 0.99
	if isHidden ~= rig.IsHidden then
		rig.IsHidden = isHidden
		rig.Light.Enabled = not isHidden
		for _, soul in rig.Souls do
			giveSoul(soul)
		end
		table.clear(rig.Souls)
	end
	if isHidden then return end
	if math.abs(rig.Crown.Scale - rig.Scale) > 1e-4 then resize(rig) end
	if #rig.Points == 0 or not rig.Halo or not rig.Wake then dress(rig) end

	local formAt = rig.FormAt
	if not formAt then
		local root = rig.Root.CFrame
		local isNear = (root.Position - Workspace.CurrentCamera.CFrame.Position).Magnitude <= Tune.FORM_RANGE
		formAt = if isNear then now else now - Tune.FORM - Tune.CRYSTAL_LATE
		rig.FormAt = formAt
		if isNear then
			local middle = root * hatOnBody(rig, root) * (Tune.MIDDLE * rig.Scale)
			burst(rig, "CrownForm", Tune.FORM_BURST, middle, UP, lichFx.Sized(Tune.FORM_SIZE * rig.Scale))
			rig.FlareVelocity += Tune.FLARE_CAST
		end
	end
	local formed = math.clamp((now - formAt) / Tune.FORM, 0, 1)

	rig.Flare, rig.FlareVelocity = spring(
		rig.Flare,
		rig.FlareVelocity,
		if rig.IsRisen then Tune.FLARE_RISEN else 0,
		Tune.FLARE_SPRING,
		Tune.FLARE_DAMPING,
		dt
	)
	local blazeFloor = if rig.IsRisen then Tune.BLAZE_RISEN else 0
	rig.Blaze = math.max(rig.Blaze - Tune.BLAZE_FADE * dt, blazeFloor)

	local spot, frame = float(rig, dt, now)
	-- Forming: grown out of nothing about its middle, turning in.
	if formed < 1 then
		local middle = CFrame.new(Tune.MIDDLE * rig.Scale)
		local eased = 1 - (1 - formed) ^ 3
		frame = frame * middle * CFrame.Angles(0, (1 - eased) * Tune.FORM_TURNS * TAU, 0) * middle:Inverse()
	end
	rig.Spot = rig.Root.CFrame * spot
	rig.Frame = frame
	local crystal = rig.Crystal
	-- The same CFrame, not an equal one: a Readjust to an equal Adjust (a spread moving no middle piece) still wrote a C0.
	local isReadjusted = not rawequal(rig.Crown.Adjust, rig.CrownAdjust)
		or (crystal ~= nil and not rawequal(crystal.Adjust, rig.CrystalAdjust))
	if isReadjusted then rest(rig) end
	-- Over a C0 at rest, the spot goes in front of the frame: C0 * Transform is the spot * frame it was.
	local lifted = rig.RestInverse * spot * frame

	-- Its size is written when it has changed enough, and always once it is whole; between, the weld alone holds it at
	-- the size last written (placed as if whole, it jumped a third of a stud at the start).
	local grow = if formed < 1 then math.max(backOut(formed), 0.01) else 1
	local about = Tune.MIDDLE * rig.Scale + rig.Crown.Attachment.Position
	if math.abs(grow - rig.CrownScale) > Tune.SIZE_STEP or (grow == 1 and rig.CrownScale ~= 1) then
		rig.CrownScale = grow
		equipmentPieces.MoveScaled(rig.Crown, lifted, about, Vector3.one * grow)
	elseif rig.CrownScale == 1 then
		equipmentPieces.Move(rig.Crown, lifted)
	else
		equipmentPieces.MoveAt(rig.Crown, lifted, about, Vector3.one * rig.CrownScale)
	end
	if crystal then stepCrystal(rig, crystal, dt, now, lifted) end

	if formed >= 1 then feed(rig, dt, rig.Velocity.Magnitude) end
	glow(rig, now)
	stepSouls(rig, dt, now)
end

return Crown
