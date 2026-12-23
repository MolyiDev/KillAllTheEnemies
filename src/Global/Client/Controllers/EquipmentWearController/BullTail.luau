-- The Minotaur's tail (make_tail.py's groups, exported as Tail1 to Tail6, Tuft and TuftTip): each piece turns on the
-- one before it at its Pivot, in the Pivot's own frame (pitch about X lifts it up and back, away from the legs; yaw
-- about Y swings it to the side), so a turn near the root carries the rest. It hangs from the Torso as a heavy whip:
-- left behind as the body sets off, thrown out by a turn (an axe's swing too), streamed out behind on a run with the
-- gait's sway running down it, floated by a fall and slammed by a landing. Standing it breathes and now
-- and then swishes at a fly. Its wearer's kills lash it, a run of them carries it high and lively, and a blow taken
-- tucks it in with the tuft flicked. Every angle shown eases into make_tail.py's JOINT_LIMITS (soft), which
-- check_joints held the model to, so it never goes into the legs; Assets/effects/minotaur/check_motion.py poses the
-- model by a film of this module and holds it clear of the legs, the floor and itself, the torso turned over the hips
-- too.
local equipmentPieces = require(script.Parent.Parent.Parent.Utils.equipmentPieces)
local springStep = require(script.Parent.Parent.Parent.Utils.springStep)

-- Degrees a joint, root first, as radians.
local function joints(degrees: { number }): { number }
	local out = table.create(#degrees)
	for index, value in degrees do
		out[index] = math.rad(value)
	end
	return table.freeze(out)
end

-- The pieces that turn, root first (make_tail.py CHAIN, as the export names their meshes).
local NAMES = table.freeze({ "Tail1", "Tail2", "Tail3", "Tail4", "Tail5", "Tail6", "Tuft", "TuftTip" })

local Tune = table.freeze({
	-- make_tail.py JOINT_LIMITS: lift (pitch up), tuck (pitch down) and swing (yaw either way). The tuck is the
	-- model's toward the root and under it toward the end (its 18, 30, 36 put the tuft's tip on the floor at a stop
	-- and a landing: check_motion.py).
	LIFT = joints({ 22, 28, 30, 30, 30, 30, 36, 36 }),
	TUCK = joints({ 4, 5, 7, 10, 13, 16, 18, 16 }),
	SWING = joints({ 16, 20, 24, 26, 28, 30, 34, 36 }),
	-- A joint's spring may run this many times its limit past it: what is shown eases toward the limit instead.
	OVERRUN = 2.5,
	-- Each joint's spring (radians a second, the root's and the tip's) and damping ratio: under 1, so a move
	-- overshoots once and the tuft trails the root.
	SPRING_ROOT = 14,
	SPRING_TIP = 8,
	DAMPING = 0.42,
	-- How much the body's push moves each joint (the tip, heavier at the end of a longer arm, more).
	WEIGHT = table.freeze({ 1, 1.1, 1.2, 1.3, 1.4, 1.5, 1.7, 1.9 }),
	-- A turn of the body is taken back off each joint by this share (the root's, growing toward the tip): it keeps
	-- its heading and swings in after.
	INERTIA_ROOT = 0.12,
	INERTIA_TIP = 0.4,
	-- It hangs behind the hips, not the torso: the torso turned over the hips (to aim, up to a right angle, or an
	-- axe's swing) is taken back off the joints at once by these shares, the first ones lifted this much at a right
	-- angle so the root clears the top of the leg it turns over (followed, the tail went 0.85 units into it at 70
	-- degrees: check_motion.py). This share of the torso's turning still whips it.
	COUNTER = table.freeze({ 0.3, 0.3, 0.2, 0.1, 0, 0, 0, 0 }),
	COUNTER_LIFT = joints({ 12, 8, 4, 0, 0, 0, 0, 0 }),
	WHIP = 0.35,
	-- Walking: streamed out behind at full walk (make_tail.py POSES "walk"), the tuft trailing.
	STREAM = joints({ 4, 7, 8, 8, 6, 2, -6, -10 }),
	WALK_SPEED = 16,
	WALK_EASE = 4,
	-- The sway, a wave running down the tail (radians a joint either way, standing and at full walk), each joint this
	-- far behind the one before (radians of the sway); swings a second standing, and more a stud a second walked.
	SWAY_IDLE = joints({ 0.6, 0.9, 1.2, 1.5, 1.8, 2.1, 2.6, 3.2 }),
	SWAY_WALK = joints({ 1.5, 2.4, 3, 3.5, 4, 4.5, 5.5, 6.5 }),
	SWAY_LAG = 0.45,
	SWAY_HZ = 0.25,
	SWAY_HZ_PER_SPEED = 1 / 16,
	-- Standing it breathes up and down this much, at half the sway's rate.
	BREATHE = joints({ 0.4, 0.6, 0.7, 0.8, 0.8, 0.8, 1, 1.2 }),
	-- The body's acceleration (studs a second squared, in the torso's space) moves each joint this far a stud a second
	-- squared, times its weight: setting off lifts it back, stopping swings it in, a step aside throws it the other
	-- way, a jump presses it down. The speed is eased this fast (a share a second) before its change is read.
	PUSH = 0.0035,
	PUSH_UP = 0.002,
	-- Stopping swings it in toward the legs only this share as far as setting off lifts it. Only a push up (a take-off,
	-- a landing) presses it down: a fall's own acceleration read as one curled it over the back (AIR floats it
	-- instead). No push moves a joint more than PUSH_MOST times its weight.
	BRAKE = 0.5,
	PUSH_MOST = math.rad(10),
	SMOOTH = 12,
	-- Falling (studs a second) floats it up this much at AIR_SPEED, and rising holds it down.
	AIR = joints({ 1.5, 2, 2.5, 3, 3, 3.5, 4, 4 }),
	AIR_SPEED = 35,
	-- Coming down faster than LAND_SPEED and stopping is a landing: slammed down (radians a second at LAND_FULL and
	-- over, times the weight), then curled up behind as it rebounds, LAND_CURL seconds after.
	LAND_SPEED = 12,
	LAND_FULL = 45,
	LAND_SLAM = 2.6,
	LAND_CURL = 0.06,
	-- Now and then standing, a swish at a fly: every SWISH_EVERY seconds (least, most), a second one back the other
	-- way this often, SWISH_AGAIN seconds after the first. A body just stopped waits SWISH_SETTLE first.
	SWISH_EVERY = table.freeze({ 2.6, 7 }),
	SWISH_TWICE = 0.35,
	SWISH_AGAIN = 0.42,
	SWISH_SETTLE = 1.2,
	-- A kill: a lash, sides in turn, at most one each LASH_GAP seconds; each kill raises the excitement this much
	-- (to 1), which falls by EXCITE_FADE of itself a second. Excited, the tail is carried high (HIGH at 1), sways
	-- this many times as far and as fast.
	LASH_GAP = 0.32,
	EXCITE = 0.3,
	EXCITE_FADE = 0.45,
	HIGH = joints({ 8, 11, 12, 10, 6, 0, -6, -10 }),
	EXCITED_SWAY = 1.2,
	EXCITED_HZ = 1.4,
	-- The waves a move sends down the tail (`Pulses`): seconds long, each joint this many seconds behind the one
	-- before, how far each joint goes (yaw to the side, pitch up) at the wave's height.
	SWISH = table.freeze({
		Seconds = 0.75,
		Delay = 0.05,
		Rise = 0.32,
		Yaw = joints({ 4, 6, 7, 7, 7, 8, 10, 12 }),
		Pitch = joints({ 0, 1, 2, 2, 1, 0, -2, -3 }),
	}),
	LASH = table.freeze({
		Seconds = 0.5,
		Delay = 0.035,
		Rise = 0.22,
		Yaw = joints({ 7, 10, 12, 11, 10, 12, 16, 18 }),
		Pitch = joints({ 3, 5, 4, 0, -3, 4, 8, 10 }),
	}),
	-- A blow taken: the root clamped in, the tuft flicked up and aside (make_tail.py POSES "flinch").
	FLINCH = table.freeze({
		Seconds = 0.42,
		Delay = 0.03,
		Rise = 0.2,
		Yaw = joints({ 3, 5, 6, 4, 0, -6, -10, -8 }),
		Pitch = joints({ -1, -2, -2, -2, 0, 6, 12, 16 }),
	}),
	-- A landing's follow-through: curled up behind the back (POSES "curl", most of it).
	CURL = table.freeze({
		Seconds = 0.6,
		Delay = 0.04,
		Rise = 0.35,
		Yaw = joints({ 0, 0, 0, 0, 0, 0, 0, 0 }),
		Pitch = joints({ 10, 14, 16, 16, 14, 10, 4, 0 }),
	}),
	-- The floor in the waist attachment's space (studs: R6's WaistCenterAttachment is a stud under the Torso's middle,
	-- 3 over the floor), and how far over it the tuft's corners stay. The joints' small tucks add up down the chain (a
	-- landing's, -63 degrees summed, put the tip 0.07 studs through the floor), so whenever the tuft would go under,
	-- the downward angles are eased back by the largest share that clears, found in EASE_STEPS halvings (in steps of a
	-- quarter, the pose jumped between frames as the share did).
	FLOOR = -2,
	FLOOR_CLEAR = 0.05,
	EASE_STEPS = 6,
	-- At most this many waves at once; an older one is let go for a new one.
	MAX_PULSES = 6,
	-- Longer than this between two frames is taken as this (a hitch never flings the tail).
	MAX_DT = 1 / 20,
})

export type TJolt = "Stomp" | "Roar" | "ShieldBurst" | "ShieldGrown"

type TWave = typeof(Tune.SWISH)

type TPulse = {
	Wave: TWave,
	At: number,
	-- +1 to the right, -1 to the left; how big (1 the wave's own size).
	Side: number,
	Size: number,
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
	-- The corners of its handle's box at rest in its spot's space, for the tuft's pieces (the floor guard).
	Corners: { Vector3 }?,
	Spring: number,
	Inertia: number,
}

export type TRig = {
	Links: { TLink },
	-- The part it hangs from.
	Torso: BasePart,
	Random: Random,
	Pulses: { TPulse },
	SwayPhase: number,
	Walk: number,
	Velocity: Vector3?,
	-- Which way the root faces (radians about up), and the torso's turn off it.
	Heading: number?,
	Twist: number,
	FallSpeed: number,
	Excitement: number,
	LashedAt: number,
	-- Which way the next lash and flinch go.
	Side: number,
	SwishAt: number,
	-- Not stepped yet: its first step puts every joint where its sway is, so it never swings in from rest.
	IsFresh: boolean,
}

local BullTail = {}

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
		Spring = Tune.SPRING_ROOT + (Tune.SPRING_TIP - Tune.SPRING_ROOT) * share,
		Inertia = Tune.INERTIA_ROOT + (Tune.INERTIA_TIP - Tune.INERTIA_ROOT) * share,
	}
end

-- The tail among `parts` (one piece's), or nil when they are not it.
function BullTail.Rig(parts: { equipmentPieces.TPiece }): TRig?
	local byName: { [string]: equipmentPieces.TPiece } = {}
	for _, piece in parts do
		if piece.Pivot then byName[piece.Accessory.Name] = piece end
	end
	local first = byName[NAMES[1]]
	local tuft = byName[NAMES[#NAMES - 1]]
	local spot = if first then first.BodyAttachment else nil
	if not first or not tuft or not spot then return nil end

	local links = table.create(#NAMES)
	for index, name in NAMES do
		local piece = byName[name]
		-- A piece missing from the model breaks the chain there.
		if not piece then break end
		links[index] = linkOf(piece, piece.Pivot :: Attachment, (index - 1) / (#NAMES - 1))
	end
	for index = #NAMES - 1, #NAMES do
		local link = links[index]
		if not link then continue end
		local handle = link.Piece.Attachment.CFrame:Inverse()
		local half = link.Piece.Handle.Size / 2
		local corners = table.create(8)
		for _, x in { -1, 1 } do
			for _, y in { -1, 1 } do
				for _, z in { -1, 1 } do
					table.insert(corners, handle * (half * Vector3.new(x, y, z)))
				end
			end
		end
		link.Corners = corners
	end

	local random = Random.new()
	return {
		Links = links,
		Torso = spot.Parent :: BasePart,
		Random = random,
		Pulses = {},
		SwayPhase = random:NextNumber(0, math.pi * 2),
		Walk = 0,
		Velocity = nil,
		Heading = nil,
		Twist = 0,
		FallSpeed = 0,
		Excitement = 0,
		LashedAt = -math.huge,
		Side = 1,
		SwishAt = os.clock() + random:NextNumber(Tune.SWISH_EVERY[1], Tune.SWISH_EVERY[2]),
		IsFresh = true,
	}
end

local function pulse(rig: TRig, wave: TWave, at: number, side: number, size: number)
	local pulses = rig.Pulses
	if #pulses >= Tune.MAX_PULSES then table.remove(pulses, 1) end
	table.insert(pulses, { Wave = wave, At = at, Side = side, Size = size })
end

local function nextSide(rig: TRig): number
	local side = rig.Side
	rig.Side = -side
	return side
end

-- Its wearer killed something: a lash, and more excitement.
function BullTail.Lash(rig: TRig, now: number)
	rig.Excitement = math.min(rig.Excitement + Tune.EXCITE, 1)
	if now - rig.LashedAt < Tune.LASH_GAP then return end
	rig.LashedAt = now
	pulse(rig, Tune.LASH, now, nextSide(rig), 1)
end

-- Its wearer took a blow worth `share` of their health (0 to 1): tucked in, the tuft flicked.
function BullTail.Flinch(rig: TRig, now: number, share: number)
	pulse(rig, Tune.FLINCH, now, nextSide(rig), 0.55 + 0.45 * math.clamp(share * 4, 0, 1))
end

local function land(rig: TRig, now: number, share: number)
	for index, link in rig.Links do
		link.PitchVelocity -= Tune.LAND_SLAM * share * Tune.WEIGHT[index]
	end
	pulse(rig, Tune.CURL, now + Tune.LAND_CURL, 1, share)
end

-- An equipment trick's jolt (EquipmentWearController.Jolt): a stomp slams it as a landing does, a roar excites it
-- and lashes it, the shield bursting flinches it, the shield growing swishes it.
function BullTail.Jolt(rig: TRig, jolt: TJolt, now: number)
	if jolt == "Stomp" then
		land(rig, now, 1)
	elseif jolt == "Roar" then
		rig.Excitement = 1
		rig.LashedAt = -math.huge
		BullTail.Lash(rig, now)
	elseif jolt == "ShieldBurst" then
		BullTail.Flinch(rig, now, 1)
	elseif jolt == "ShieldGrown" then
		pulse(rig, Tune.SWISH, now, nextSide(rig), 0.6)
	end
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
	low: number,
	high: number,
	dt: number
): (number, number)
	angle, velocity = springStep(angle, velocity, target, omega, Tune.DAMPING, dt)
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

-- A wave's height `u` of the way through it: eased out to 1 by its Rise, eased back to 0 by its end.
local function height(wave: TWave, u: number): number
	if u <= 0 or u >= 1 then return 0 end
	local rise = wave.Rise
	if u < rise then return smooth(u / rise) end
	return 1 - smooth((u - rise) / (1 - rise))
end

local function schedule(rig: TRig, now: number)
	local random = rig.Random
	rig.SwishAt = now + random:NextNumber(Tune.SWISH_EVERY[1], Tune.SWISH_EVERY[2])
	local side = if random:NextNumber() < 0.5 then 1 else -1
	pulse(rig, Tune.SWISH, now, side, random:NextNumber(0.75, 1.1))
	if random:NextNumber() < Tune.SWISH_TWICE then
		pulse(rig, Tune.SWISH, now + Tune.SWISH_AGAIN, -side, random:NextNumber(0.6, 0.9))
	end
end

-- Each joint at its shown angles, its downward ones times `tuck`, composed down the chain (each joint's turn is on
-- the one before it, so the parent's carries it) into its Carried. Returns the lowest the tuft's corners go (studs,
-- in the waist attachment's space).
local function lay(rig: TRig, tuck: number): number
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
		if not corners then continue end
		for _, corner in corners do
			lowest = math.min(lowest, (carried * corner).Y)
		end
	end
	return lowest
end

-- Lays the chain at its shown angles, the downward ones eased back by the largest share that keeps the tuft over the
-- floor (in EASE_STEPS halvings), and keeps that share in the angles shown.
local function layOverFloor(rig: TRig)
	local floor = Tune.FLOOR + Tune.FLOOR_CLEAR
	if lay(rig, 1) >= floor then return end
	local clears, under = 0, 1
	for _ = 1, Tune.EASE_STEPS do
		local share = (clears + under) / 2
		if lay(rig, share) >= floor then
			clears = share
		else
			under = share
		end
	end

	lay(rig, clears)
	for _, link in rig.Links do
		if link.ShownPitch < 0 then
			link.ShownPitch *= clears
		end
	end
end

-- One frame of `rig` on a body whose root is `root`.
function BullTail.Step(rig: TRig, dt: number, now: number, root: BasePart)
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
	local turned = if rig.Heading then wrap(heading - rig.Heading) + Tune.WHIP * wrap(twist - rig.Twist) else 0
	rig.Heading = heading
	rig.Twist = twist
	local turnedOver = math.min(math.abs(twist) / (math.pi / 2), 1)

	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	local isAirborne = math.abs(velocity.Y) > Tune.AIR_SPEED * 0.2
	local walkTarget = if isAirborne then 0 else math.min(speed / Tune.WALK_SPEED, 1)
	rig.Walk += (walkTarget - rig.Walk) * (1 - math.exp(-Tune.WALK_EASE * dt))
	local walk = rig.Walk
	local excited = rig.Excitement
	rig.Excitement = excited * math.exp(-Tune.EXCITE_FADE * dt)
	rig.SwayPhase += 2 * math.pi * (Tune.SWAY_HZ + speed * Tune.SWAY_HZ_PER_SPEED) * (1 + (Tune.EXCITED_HZ - 1) * excited) * dt
	local swayGrow = 1 + Tune.EXCITED_SWAY * excited
	local air = math.clamp(-velocity.Y / Tune.AIR_SPEED, -1, 1)

	if rig.FallSpeed > Tune.LAND_SPEED and velocity.Y > -1 then
		land(rig, now, math.clamp((rig.FallSpeed - Tune.LAND_SPEED) / (Tune.LAND_FULL - Tune.LAND_SPEED), 0.25, 1))
	end
	rig.FallSpeed = math.max(-velocity.Y, 0)

	-- Swishes only standing; a body walking or just stopped puts its next one off.
	if walk > 0.3 or isAirborne then
		rig.SwishAt = math.max(rig.SwishAt, now + Tune.SWISH_SETTLE)
	elseif now >= rig.SwishAt then
		schedule(rig, now)
	end

	local pulses = rig.Pulses
	for index = #pulses, 1, -1 do
		local wave = pulses[index].Wave
		if now - pulses[index].At > wave.Seconds + wave.Delay * #NAMES then table.remove(pulses, index) end
	end

	for index, link in rig.Links do
		local weight = Tune.WEIGHT[index]
		local sway = (Tune.SWAY_IDLE[index] + (Tune.SWAY_WALK[index] - Tune.SWAY_IDLE[index]) * walk) * swayGrow
		local behind = Tune.SWAY_LAG * (index - 1)
		local most = Tune.PUSH_MOST * weight
		local yawTarget = sway * math.sin(rig.SwayPhase - behind)
			+ math.clamp(-push.X * Tune.PUSH * weight, -most, most)
		local swung = math.clamp(-push.Z * Tune.PUSH * weight, -most, most)
		local pitchTarget = Tune.STREAM[index] * walk
			+ Tune.HIGH[index] * excited
			+ Tune.BREATHE[index] * (1 - walk) * math.sin(rig.SwayPhase * 0.5 - behind)
			+ Tune.AIR[index] * air
			+ (if swung < 0 then swung * Tune.BRAKE else swung)
			- math.clamp(push.Y * Tune.PUSH_UP * weight, 0, most)
		for _, wave in pulses do
			local shape = wave.Wave
			local u = (now - wave.At - shape.Delay * (index - 1)) / shape.Seconds
			local up = height(shape, u) * wave.Size
			if up <= 0 then continue end
			yawTarget += shape.Yaw[index] * up * wave.Side
			pitchTarget += shape.Pitch[index] * up
		end

		if rig.IsFresh then
			link.Yaw = yawTarget
			link.Pitch = pitchTarget
		end
		link.Yaw -= turned * link.Inertia
		local swing, lift, tuck = Tune.SWING[index], Tune.LIFT[index], Tune.TUCK[index]
		link.Yaw, link.YawVelocity =
			spring(link.Yaw, link.YawVelocity, yawTarget, link.Spring, -swing * Tune.OVERRUN, swing * Tune.OVERRUN, dt)
		link.Pitch, link.PitchVelocity = spring(
			link.Pitch,
			link.PitchVelocity,
			pitchTarget,
			link.Spring,
			-tuck * Tune.OVERRUN,
			lift * Tune.OVERRUN,
			dt
		)
		local yaw = soft(link.Yaw - twist * Tune.COUNTER[index], swing, swing)
		local pitch = soft(link.Pitch + Tune.COUNTER_LIFT[index] * turnedOver, tuck, lift)
		link.ShownYaw = yaw
		link.ShownPitch = pitch
	end

	layOverFloor(rig)
	for _, link in rig.Links do
		equipmentPieces.Move(link.Piece, link.Carried)
	end
	rig.IsFresh = false
end

-- The angles each joint is shown at (radians: yaw, then pitch, root first), into `into` (emptied first): for a
-- probe or a film to read.
function BullTail.Angles(rig: TRig, into: { number }): { number }
	table.clear(into)
	for _, link in rig.Links do
		table.insert(into, link.ShownYaw)
		table.insert(into, link.ShownPitch)
	end
	return into
end

return BullTail
