-- A body that glides instead of walking (BodyPoseController.Glide: the Glide movement). It floats over where it would
-- stand on a slow bob, on a lift spring that takes up the root's jolts near the floor (a stair floated up, a step off a
-- ledge floated down) and is thrown by a hop and a landing; it tilts about its chest into its push, its drift and its
-- turns; its legs (and, holding nothing, its arms) hang from it as pendulums that trail its way and swing on past a
-- stop. Read off the root's motion alone, which every client has for every body; Motion.Pose and init write the joints
-- from what it leaves. A winged glide (Gargoyle Flight) flies on its wings' beat instead of the slow bob (Wingbeat): each
-- downstroke hauls it up and swings its legs. Requires only Wingbeat, so a film can run it on a stand-in.
local Wingbeat = require(script.Parent.Wingbeat)

local Glide = {}

local TAU = math.pi * 2
local FLAT = Vector3.new(1, 0, 1)
local UP = Vector3.yAxis

-- Distances are at an avatar's own size (grown with the body), angles radians, rates a second.
local Tune = table.freeze({
	-- How far the glide is in eases toward its goal at this rate.
	SHARE_RATE = 6,
	-- Its feet LIFT over the floor, bobbing BOB at BOB_RATE (MOVING_BOB of that at full speed: a glide is smooth),
	-- the chest swaying SWAY_PITCH and SWAY_ROLL at their rates. It tilts about a point PIVOT over the root's middle.
	LIFT = 1.1,
	BOB = 0.14,
	BOB_RATE = 0.5,
	MOVING_BOB = 0.45,
	SWAY_PITCH = 0.03,
	SWAY_PITCH_RATE = 0.41,
	SWAY_ROLL = 0.035,
	SWAY_ROLL_RATE = 0.27,
	PIVOT = 0.4,
	-- Its lift off that (studs) is a spring. Within STEP_MEMORY seconds of the floor it takes up the root's climb as it
	-- changes (the body stays where it was and is pulled after), all of it under STEP_SLOW studs a second and none
	-- past STEP_FAST (a jump's launch); a hop throws it down HOP_DIP, its chest back HOP_NOD of that and its legs back
	-- HOP_LEGS, and a landing down LAND_PER_SPEED a stud a second of the fall (LAND_LEAST to LAND_MOST, spring
	-- speeds), its chest forward LAND_NOD of that and its legs and arms swung on forward LAND_LEGS and LAND_ARMS of
	-- it. Held to LAG_MOST and drawn eased into DIP_MOST under and RISE_MOST over (tanh), so its feet never reach the
	-- floor. Moved farther than TELEPORT in a frame, it starts again.
	HEIGHT_FREQUENCY = 9,
	HEIGHT_DAMPING = 0.45,
	STEP_MEMORY = 0.15,
	STEP_SLOW = 18,
	STEP_FAST = 30,
	HOP_DIP = 2.5,
	HOP_NOD = 0.6,
	HOP_LEGS = 1.2,
	LAND_PER_SPEED = 0.12,
	LAND_LEAST = 1.5,
	LAND_MOST = 6,
	LAND_NOD = 0.15,
	LAND_LEGS = { 0.25, 0.2 },
	LAND_ARMS = 0.25,
	LAG_MOST = 1.3,
	DIP_MOST = 0.6,
	RISE_MOST = 0.85,
	TELEPORT = 12,
	-- Its way and push are smoothed over these (seconds), its turn at YAW_SMOOTHING a second. Full speed and a full
	-- push are SPEED_REFERENCE and ACCEL_REFERENCE (studs a second, and a second a second).
	VELOCITY_SMOOTHING = 0.05,
	ACCEL_SMOOTHING = 0.08,
	YAW_SMOOTHING = 8,
	SPEED_REFERENCE = 22,
	ACCEL_REFERENCE = 80,
	-- The tilt (+ pitch forward, + roll to its right): into its speed and its push, back as it climbs (CLIMB a stud a
	-- second, at most CLIMB_MOST), banked into a turn BANK a radian a second (at most BANK_MOST, STILL_BANK of it
	-- turning on the spot), at most TILT_MOST, on springs that overshoot and drift back: a floating body.
	PITCH_SPEED = 0.2,
	PITCH_ACCEL = 0.24,
	ROLL_SPEED = 0.1,
	ROLL_ACCEL = 0.26,
	CLIMB = 0.006,
	CLIMB_MOST = 0.16,
	BANK = 0.08,
	BANK_MOST = 0.26,
	STILL_BANK = 0.35,
	TILT_MOST = 0.5,
	TILT_FREQUENCY = 6.5,
	TILT_DAMPING = 0.42,
	-- The legs, as hanging from the hips, in the world's terms (each leg's own angle less the body's tilt): HANG back
	-- at rest (one a little ahead of the other), trailing DRAG at full speed and PUSH more under a full push (so they
	-- lag a start and swing on past a stop), drifting DRIFT at their own rates, a slow wave WAVE down them at full
	-- speed, and SIDE_DRAG / SIDE_PUSH out the other way of a drift. Both legs share the sideways swing (rolled apart
	-- they would cross), each SPLAY out. Springs at their own FREQUENCY, damped LEG_DAMPING. Held to PITCH_LEAST and
	-- PITCH_MOST off the body.
	LEG_HANG = { 0.16, 0.04 },
	LEG_DRAG = 0.34,
	LEG_PUSH = 0.3,
	LEG_DRIFT = 0.05,
	LEG_DRIFT_RATE = { 0.31, 0.37 },
	LEG_WAVE = 0.06,
	LEG_WAVE_RATE = 0.9,
	LEG_WAVE_LAG = 0.7,
	LEG_SIDE_DRAG = 0.2,
	LEG_SIDE_PUSH = 0.2,
	LEG_SPLAY = 0.05,
	LEG_FREQUENCY = { 5.2, 5.8 },
	LEG_DAMPING = 0.3,
	LEG_ROLL_FREQUENCY = 5.5,
	LEG_PITCH_LEAST = -0.6,
	LEG_PITCH_MOST = 1.1,
	LEG_ROLL_MOST = 0.35,
	-- The legs' turn lags the body's (+ to the left): TWIST a radian a second of turn, at most TWIST_MOST.
	TWIST = 0.06,
	TWIST_MOST = 0.45,
	TWIST_FREQUENCY = 7,
	TWIST_DAMPING = 0.4,
	-- Arms holding nothing: hung a little ahead (ARM_HANG, - ahead) and OUT from the body, trailing as the legs do but
	-- lighter, never rolled in past ARM_IN of out (into the torso).
	ARM_HANG = -0.16,
	ARM_OUT = 0.13,
	ARM_IN = 0.03,
	ARM_DRAG = 0.24,
	ARM_PUSH = 0.22,
	ARM_DRIFT = 0.05,
	ARM_DRIFT_RATE = { 0.43, 0.39 },
	ARM_SIDE_DRAG = 0.12,
	ARM_FREQUENCY = { 6.6, 7.2 },
	ARM_DAMPING = 0.34,
	-- Winged: its feet WING_LIFT over the floor (the stroke's foot, its wing down by the body's side, reaches within 0.5
	-- of the floor from there: Animations.md 46) on its wingbeat's lift instead of the bob, its legs hung
	-- WING_LEGS further back (tucked under a flyer), and each downstroke swings them back FLAP_LEGS (spring speed, at a
	-- stroke of 1) and nods the chest FLAP_NOD.
	WING_LIFT = 1.4,
	WING_LEGS = 0.14,
	FLAP_LEGS = 1.1,
	FLAP_NOD = 0.25,
	-- In the air: off the floor by its Humanoid and rising faster than AIRBORNE_SPEED (a jump), or off it AIR_GRACE
	-- seconds. A run down stairs leaves the floor for a moment each step, and a stair or a slope climbs as fast as a
	-- jump: neither is the air. A hop: climbing past HOP_SPEED within HOP_WINDOW of the floor. A landing: down from
	-- faster than LAND_SPEED, its strength full at LAND_FULL. A push: past PUSH_SPEED within PUSH_WINDOW of resting
	-- under REST_SPEED. No two cues within CUE_GAP.
	AIRBORNE_SPEED = 6,
	AIR_GRACE = 0.2,
	HOP_SPEED = 35,
	HOP_WINDOW = 0.2,
	LAND_SPEED = 14,
	LAND_FULL = 60,
	PUSH_SPEED = 13,
	PUSH_WINDOW = 0.3,
	REST_SPEED = 3,
	CUE_GAP = 0.15,
})

-- A limb hanging from the body: its angles in the world's terms (+ pitch: its end back; + roll: its end to the body's
-- right) and their speeds. The legs share one roll (TGlide.LegRoll), so theirs is unused.
export type TLimb = { Pitch: number, PitchVelocity: number, Roll: number, RollVelocity: number }

export type TCue = "Hop" | "Land" | "Push" | Wingbeat.TCue

export type TGlide = {
	-- How far it glides (0 to 1), eased toward Want.
	Want: number,
	-- A winged glide's wingbeat, nil for none.
	Wings: Wingbeat.TWingbeat?,
	Share: number,
	Seed: number,
	Clock: number,
	-- The root's motion: where it was, its way and push (smoothed), its yaw and turn.
	LastAt: Vector3?,
	Velocity: Vector3,
	Accel: Vector3,
	LastFlat: Vector3,
	LastYaw: number,
	YawRate: number,
	-- The lift spring off the root (studs, and a second), and the root's own climb last frame.
	Height: number,
	HeightVelocity: number,
	Rise: number,
	Pitch: number,
	PitchVelocity: number,
	Roll: number,
	RollVelocity: number,
	Twist: number,
	TwistVelocity: number,
	Legs: { TLimb },
	LegRoll: number,
	LegRollVelocity: number,
	Arms: { TLimb },
	IsAirborne: boolean,
	FallSpeed: number,
	-- The fall the last landing came down from.
	LandFall: number,
	-- When it was last on the floor.
	GroundedAt: number,
	HasHopped: boolean,
	RestAt: number,
	HasPushed: boolean,
	CueAt: number,
	-- What is drawn this frame, all scaled by Share: the body's frame in the root's space, its tilt (for what undoes
	-- it), the legs' and arms' angles off the body (index 1 the right, 2 the left) and the legs' turn.
	Frame: CFrame,
	DrawnPitch: number,
	DrawnRoll: number,
	LegPitch: { number },
	LegRolls: { number },
	ArmPitch: { number },
	ArmRolls: { number },
	LegTwist: number,
}

-- How high a glide at rest holds the feet over the floor at the lowest of its bob, at an avatar's own size (studs);
-- `isWinged`, a flyer's on its wingbeat.
function Glide.Hover(isWinged: boolean?): number
	return if isWinged then Tune.WING_LIFT - Wingbeat.HoverDip() else Tune.LIFT - Tune.BOB
end

local function newLimb(): TLimb
	return { Pitch = 0, PitchVelocity = 0, Roll = 0, RollVelocity = 0 }
end

-- A glide; `isWinged` flies on wings (Wingbeat).
function Glide.New(seed: number, isWinged: boolean?): TGlide
	return {
		Want = 0,
		Wings = if isWinged then Wingbeat.New(seed) else nil,
		Share = 0,
		Seed = seed,
		Clock = 0,
		LastAt = nil,
		Velocity = Vector3.zero,
		Accel = Vector3.zero,
		LastFlat = Vector3.zero,
		LastYaw = 0,
		YawRate = 0,
		Height = 0,
		HeightVelocity = 0,
		Rise = 0,
		Pitch = 0,
		PitchVelocity = 0,
		Roll = 0,
		RollVelocity = 0,
		Twist = 0,
		TwistVelocity = 0,
		Legs = { newLimb(), newLimb() },
		LegRoll = 0,
		LegRollVelocity = 0,
		Arms = { newLimb(), newLimb() },
		IsAirborne = false,
		FallSpeed = 0,
		LandFall = 0,
		GroundedAt = -math.huge,
		HasHopped = false,
		RestAt = -math.huge,
		HasPushed = true,
		CueAt = -math.huge,
		Frame = CFrame.identity,
		DrawnPitch = 0,
		DrawnRoll = 0,
		LegPitch = { 0, 0 },
		LegRolls = { 0, 0 },
		ArmPitch = { 0, 0 },
		ArmRolls = { 0, 0 },
		LegTwist = 0,
	}
end

-- One damped spring step toward `target` (explicit Euler; the caller holds dt under 1/30).
local function spring(
	position: number,
	velocity: number,
	target: number,
	frequency: number,
	damping: number,
	dt: number
): (number, number)
	velocity += (frequency * frequency * (target - position) - 2 * damping * frequency * velocity) * dt
	return position + velocity * dt, velocity
end

-- `offset` eased into `most` (tanh): near zero as it is, never past.
local function soft(offset: number, most: number): number
	return most * math.tanh(offset / most)
end

-- Starts again from where the root is: a body first seen, or teleported.
local function settle(glide: TGlide, yaw: number)
	glide.Height = 0
	glide.HeightVelocity = 0
	glide.Velocity = Vector3.zero
	glide.Accel = Vector3.zero
	glide.LastFlat = Vector3.zero
	glide.LastYaw = yaw
	glide.YawRate = 0
end

-- What happened this frame, by the Humanoid (`isOffFloor`) and the root's climb and fall: a hop off the floor, a landing
-- or a push off from a stand (nil: none), and how hard (0 to 1). The climb is the engine's own (`rise`), which changes
-- on the frame it happens: a smoothed one told a landing six frames late.
local function cueOf(glide: TGlide, rise: number, isOffFloor: boolean, speed: number, now: number): (TCue?, number)
	local wasAirborne = glide.IsAirborne
	local fall = glide.FallSpeed
	if isOffFloor then
		glide.FallSpeed = math.max(fall, -rise)
		if rise > Tune.AIRBORNE_SPEED or now - glide.GroundedAt >= Tune.AIR_GRACE then glide.IsAirborne = true end
	else
		glide.IsAirborne = false
		glide.FallSpeed = 0
		glide.GroundedAt = now
		glide.HasHopped = false
	end
	local isAirborne = glide.IsAirborne
	if speed < Tune.REST_SPEED then
		glide.RestAt = now
		glide.HasPushed = false
	end
	if now - glide.CueAt < Tune.CUE_GAP then return nil, 0 end

	if not glide.HasHopped and rise > Tune.HOP_SPEED and now - glide.GroundedAt < Tune.HOP_WINDOW then
		glide.HasHopped = true
		glide.CueAt = now
		return "Hop", 1
	end
	if not isAirborne and wasAirborne then
		if fall < Tune.LAND_SPEED then return nil, 0 end
		glide.CueAt = now
		glide.LandFall = fall
		return "Land", math.clamp((fall - Tune.LAND_SPEED) / (Tune.LAND_FULL - Tune.LAND_SPEED), 0, 1)
	end
	if not glide.HasPushed and not isOffFloor and speed > Tune.PUSH_SPEED and now - glide.RestAt < Tune.PUSH_WINDOW then
		glide.HasPushed = true
		glide.CueAt = now
		return "Push", math.clamp(speed / Tune.SPEED_REFERENCE, 0, 1)
	end

	return nil, 0
end

-- The glide one frame, from `root` (a body `scale` times an avatar's size) moved over `dt` seconds by `now`
-- (os.clock), off the floor or not (`isOffFloor`: its Humanoid Jumping or in Freefall). Returns what happened (Hop,
-- Land, Push or nil) and how hard.
function Glide.Step(
	glide: TGlide,
	root: BasePart,
	isOffFloor: boolean,
	scale: number,
	dt: number,
	now: number
): (TCue?, number)
	if glide.Share ~= glide.Want then
		local share = glide.Share + (glide.Want - glide.Share) * (1 - math.exp(-Tune.SHARE_RATE * dt))
		glide.Share = if math.abs(share - glide.Want) < 1e-3 then glide.Want else share
	end
	if glide.Share <= 0 or dt <= 0 then
		if glide.Share <= 0 then
			glide.LastAt = nil
			glide.DrawnPitch, glide.DrawnRoll, glide.LegTwist = 0, 0, 0
		end
		local wings = glide.Wings
		if wings then
			table.clear(wings.Cues)
			table.clear(wings.Strengths)
		end
		return nil, 0
	end

	local cframe = root.CFrame
	local at = cframe.Position
	local look = cframe.LookVector
	local yaw = math.atan2(-look.X, -look.Z)
	local last = glide.LastAt
	glide.LastAt = at
	if not last or (at - last).Magnitude > Tune.TELEPORT * scale then
		settle(glide, yaw)
		last = at
	end

	local raw = (at - last) / dt
	glide.Velocity = glide.Velocity:Lerp(raw, 1 - math.exp(-dt / Tune.VELOCITY_SMOOTHING))
	local velocity = glide.Velocity
	local flat = velocity * FLAT
	glide.Accel = glide.Accel:Lerp((flat - glide.LastFlat) / dt, 1 - math.exp(-dt / Tune.ACCEL_SMOOTHING))
	glide.LastFlat = flat
	local turned = (yaw - glide.LastYaw + math.pi) % TAU - math.pi
	glide.LastYaw = yaw
	glide.YawRate += (turned / dt - glide.YawRate) * (1 - math.exp(-dt * Tune.YAW_SMOOTHING))
	local speed = flat.Magnitude
	local rise = root.AssemblyLinearVelocity.Y
	local cue, strength = cueOf(glide, rise, isOffFloor, speed, now)

	-- Winged: a hop and a push are hard strokes, a landing a flare; each downstroke swings the legs and nods the chest.
	local wings = glide.Wings
	if wings then
		if cue == "Hop" then
			Wingbeat.Kick(wings, now, 1)
		elseif cue == "Push" then
			Wingbeat.Kick(wings, now, strength)
		elseif cue == "Land" then
			Wingbeat.Land(wings, now, strength)
		end
		Wingbeat.Step(wings, dt, now, speed, math.clamp(speed / Tune.SPEED_REFERENCE, 0, 1), rise, glide.IsAirborne)
		-- As a stroke begins, not on its cues (which are timed for a sound and the floor's dust).
		local stroke = wings.Stroke
		if stroke > 0 then
			glide.PitchVelocity += Tune.FLAP_NOD * stroke
			for _, leg in glide.Legs do
				leg.PitchVelocity += Tune.FLAP_LEGS * stroke
			end
		end
	end

	-- The lift: near the floor the root's change of climb is taken up (read off the engine's velocity, which a
	-- jump's launch changes in one step), then the spring pulls it back.
	local riseChange = rise - glide.Rise
	glide.Rise = rise
	local fastest = math.max(math.abs(rise), math.abs(rise - riseChange))
	local taken = if now - glide.GroundedAt < Tune.STEP_MEMORY
		then math.clamp((Tune.STEP_FAST - fastest) / (Tune.STEP_FAST - Tune.STEP_SLOW), 0, 1)
		else 0
	local offset, relative = glide.Height, glide.HeightVelocity - riseChange * taken
	if cue == "Hop" then
		relative -= Tune.HOP_DIP
		glide.PitchVelocity -= Tune.HOP_DIP * Tune.HOP_NOD
		for _, leg in glide.Legs do
			leg.PitchVelocity += Tune.HOP_LEGS
		end
	elseif cue == "Land" then
		local dip = math.clamp(glide.LandFall * Tune.LAND_PER_SPEED, Tune.LAND_LEAST, Tune.LAND_MOST)
		relative -= dip
		glide.PitchVelocity += dip * Tune.LAND_NOD
		for index, leg in glide.Legs do
			leg.PitchVelocity -= dip * Tune.LAND_LEGS[index]
		end
		for _, arm in glide.Arms do
			arm.PitchVelocity -= dip * Tune.LAND_ARMS
		end
	end
	local omega, zeta = Tune.HEIGHT_FREQUENCY, Tune.HEIGHT_DAMPING
	relative += (-omega * omega * offset - 2 * zeta * omega * relative) * dt
	offset += relative * dt
	local lagMost = Tune.LAG_MOST * scale
	if offset > lagMost then
		offset, relative = lagMost, math.min(relative, 0)
	elseif offset < -lagMost then
		offset, relative = -lagMost, math.max(relative, 0)
	end
	glide.Height = offset
	glide.HeightVelocity = relative

	-- In the body's frame: forward is -Z, right +X.
	local localVelocity = cframe:VectorToObjectSpace(flat)
	local localAccel = cframe:VectorToObjectSpace(glide.Accel)
	local speedRef, accelRef = Tune.SPEED_REFERENCE, Tune.ACCEL_REFERENCE
	local ahead = math.clamp(-localVelocity.Z / speedRef, -1, 1)
	local aside = math.clamp(localVelocity.X / speedRef, -1, 1)
	local push = math.clamp(-localAccel.Z / accelRef, -1, 1)
	local pushAside = math.clamp(localAccel.X / accelRef, -1, 1)
	local speedShare = math.clamp(speed / speedRef, 0, 1)
	glide.Clock += dt
	local t = glide.Clock + glide.Seed

	local bank = math.clamp(-glide.YawRate * Tune.BANK, -Tune.BANK_MOST, Tune.BANK_MOST)
		* (Tune.STILL_BANK + (1 - Tune.STILL_BANK) * speedShare)
	local pitch = ahead * Tune.PITCH_SPEED
		+ push * Tune.PITCH_ACCEL
		- math.clamp(velocity.Y * Tune.CLIMB, -Tune.CLIMB_MOST, Tune.CLIMB_MOST)
		+ math.sin(t * TAU * Tune.SWAY_PITCH_RATE) * Tune.SWAY_PITCH
		- (if wings then wings.Lean else 0)
	local roll = aside * Tune.ROLL_SPEED
		+ pushAside * Tune.ROLL_ACCEL
		+ bank
		+ math.sin(t * TAU * Tune.SWAY_ROLL_RATE + 1.3) * Tune.SWAY_ROLL
	local tiltFrequency, tiltDamping = Tune.TILT_FREQUENCY, Tune.TILT_DAMPING
	glide.Pitch, glide.PitchVelocity = spring(glide.Pitch, glide.PitchVelocity, pitch, tiltFrequency, tiltDamping, dt)
	glide.Roll, glide.RollVelocity = spring(glide.Roll, glide.RollVelocity, roll, tiltFrequency, tiltDamping, dt)
	glide.Pitch = math.clamp(glide.Pitch, -Tune.TILT_MOST, Tune.TILT_MOST)
	glide.Roll = math.clamp(glide.Roll, -Tune.TILT_MOST, Tune.TILT_MOST)
	local twist = math.clamp(-glide.YawRate * Tune.TWIST, -Tune.TWIST_MOST, Tune.TWIST_MOST)
	glide.Twist, glide.TwistVelocity =
		spring(glide.Twist, glide.TwistVelocity, twist, Tune.TWIST_FREQUENCY, Tune.TWIST_DAMPING, dt)

	-- The legs and arms hang in the world's terms; drawn off the body, its tilt is taken back off them.
	local share = glide.Share
	local legRoll = -aside * Tune.LEG_SIDE_DRAG - pushAside * Tune.LEG_SIDE_PUSH
	glide.LegRoll, glide.LegRollVelocity =
		spring(glide.LegRoll, glide.LegRollVelocity, legRoll, Tune.LEG_ROLL_FREQUENCY, Tune.LEG_DAMPING, dt)
	local legRollOff = math.clamp(glide.LegRoll + glide.Roll, -Tune.LEG_ROLL_MOST, Tune.LEG_ROLL_MOST)
	local wave = Tune.LEG_WAVE * speedShare
	for index, leg in glide.Legs do
		local side = if index == 1 then 1 else -1
		local want = Tune.LEG_HANG[index]
			+ (if wings then Tune.WING_LEGS else 0)
			+ ahead * Tune.LEG_DRAG
			+ push * Tune.LEG_PUSH
			+ math.sin(t * TAU * Tune.LEG_DRIFT_RATE[index] + index) * Tune.LEG_DRIFT
			+ math.sin(t * TAU * Tune.LEG_WAVE_RATE - (index - 1) * Tune.LEG_WAVE_LAG) * wave
		leg.Pitch, leg.PitchVelocity =
			spring(leg.Pitch, leg.PitchVelocity, want, Tune.LEG_FREQUENCY[index], Tune.LEG_DAMPING, dt)
		local off = math.clamp(leg.Pitch - glide.Pitch, Tune.LEG_PITCH_LEAST, Tune.LEG_PITCH_MOST)
		glide.LegPitch[index] = off * share
		glide.LegRolls[index] = (legRollOff + side * Tune.LEG_SPLAY) * share
	end
	for index, arm in glide.Arms do
		local side = if index == 1 then 1 else -1
		local want = Tune.ARM_HANG
			+ ahead * Tune.ARM_DRAG
			+ push * Tune.ARM_PUSH
			+ math.sin(t * TAU * Tune.ARM_DRIFT_RATE[index] + 2 * index) * Tune.ARM_DRIFT
		arm.Pitch, arm.PitchVelocity =
			spring(arm.Pitch, arm.PitchVelocity, want, Tune.ARM_FREQUENCY[index], Tune.ARM_DAMPING, dt)
		arm.Roll, arm.RollVelocity = spring(
			arm.Roll,
			arm.RollVelocity,
			side * Tune.ARM_OUT - aside * Tune.ARM_SIDE_DRAG,
			Tune.ARM_FREQUENCY[index],
			Tune.ARM_DAMPING,
			dt
		)
		glide.ArmPitch[index] = (arm.Pitch - glide.Pitch) * share
		-- Out is + for the right arm and - for the left: never rolled in past ARM_IN of out.
		local rollOff = (arm.Roll + glide.Roll) * side
		glide.ArmRolls[index] = math.max(rollOff, Tune.ARM_IN) * side * share
	end
	glide.LegTwist = glide.Twist * share

	local bob = if wings
		then wings.Lift
		else Tune.BOB * (1 - (1 - Tune.MOVING_BOB) * speedShare) * math.sin(t * TAU * Tune.BOB_RATE)
	local drawnOffset = if offset < 0 then soft(offset, Tune.DIP_MOST * scale) else soft(offset, Tune.RISE_MOST * scale)
	local lift = ((if wings then Tune.WING_LIFT else Tune.LIFT) + bob) * scale + drawnOffset
	local pivot = UP * (Tune.PIVOT * scale)
	glide.DrawnPitch = glide.Pitch * share
	glide.DrawnRoll = glide.Roll * share
	glide.Frame = CFrame.new(UP * (lift * share) + pivot)
		* CFrame.Angles(-glide.DrawnPitch, 0, 0)
		* CFrame.Angles(0, 0, -glide.DrawnRoll)
		* CFrame.new(-pivot)

	return cue, strength
end

return Glide
