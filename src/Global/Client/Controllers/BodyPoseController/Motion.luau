-- How a body moves under the aim: the lean from the feet (toward its acceleration, and a little toward its speed, on
-- springs that overshoot once), the hips turned toward the walk (a backpedal past BACKPEDAL_ANGLE), and every
-- C0 of the torso, hips and head. Plain functions over a rig; init owns the rigs and calls these once a frame.
local Stampede = require(script.Parent.Stampede)
local Tune = require(script.Parent.Tune)
local Types = require(script.Parent.Types)

local TAU = math.pi * 2
-- An R6 leg, hip to foot, at an avatar's own size.
local LEG_LENGTH = 2

local Motion = {}

local function wrap(angle: number): number
	return (angle + math.pi) % TAU - math.pi
end

-- One damped spring step toward `target` (explicit Euler; the caller holds dt under 1/30, well inside its stability).
local function spring(position: number, velocity: number, target: number, dt: number): (number, number)
	local omega = Tune.LEAN_FREQUENCY
	velocity += (omega * omega * (target - position) - 2 * Tune.LEAN_DAMPING * omega * velocity) * dt
	return position + velocity * dt, velocity
end

-- The lean springs and the hips' turn, from how the root moves.
function Motion.Step(rig: Types.TRig, dt: number)
	local velocity = rig.Root.AssemblyLinearVelocity
	local flatVelocity = Vector3.new(velocity.X, 0, velocity.Z)
	local rawAccel = (flatVelocity - rig.LastVelocity) / dt
	rig.LastVelocity = flatVelocity
	rig.Accel = rig.Accel:Lerp(rawAccel, 1 - math.exp(-dt / Tune.ACCEL_SMOOTHING))

	local isAirborne = math.abs(velocity.Y) > Tune.AIRBORNE_SPEED
	if isAirborne then
		rig.FallSpeed = math.max(rig.FallSpeed, -velocity.Y)
	elseif rig.WasAirborne then
		rig.LeanPitchVelocity += math.min(rig.FallSpeed * Tune.LAND_KICK_PER_SPEED, Tune.LAND_KICK_MAX)
		rig.FallSpeed = 0
	end
	rig.WasAirborne = isAirborne

	-- In the body's frame: forward is -Z, right is +X.
	local rootCFrame = rig.Root.CFrame
	local localVelocity = rootCFrame:VectorToObjectSpace(flatVelocity)
	local localAccel = rootCFrame:VectorToObjectSpace(rig.Accel)
	local share = if isAirborne then Tune.LEAN_AIR_SHARE else 1
	local speedRef, accelRef = Tune.LEAN_SPEED_REFERENCE, Tune.LEAN_ACCEL_REFERENCE
	local targetPitch = (
		math.clamp(-localVelocity.Z / speedRef, -1, 1) * Tune.LEAN_SPEED_PITCH
		+ math.clamp(-localAccel.Z / accelRef, -1, 1) * Tune.LEAN_ACCEL_PITCH
	) * share
	local targetRoll = (
		math.clamp(localVelocity.X / speedRef, -1, 1) * Tune.LEAN_SPEED_ROLL
		+ math.clamp(localAccel.X / accelRef, -1, 1) * Tune.LEAN_ACCEL_ROLL
	) * share
	targetPitch = math.clamp(targetPitch, -Tune.LEAN_MAX, Tune.LEAN_MAX)
	targetRoll = math.clamp(targetRoll, -Tune.LEAN_MAX, Tune.LEAN_MAX)
	rig.LeanPitch, rig.LeanPitchVelocity = spring(rig.LeanPitch, rig.LeanPitchVelocity, targetPitch, dt)
	rig.LeanRoll, rig.LeanRollVelocity = spring(rig.LeanRoll, rig.LeanRollVelocity, targetRoll, dt)
	-- The overshoot may pass LEAN_MAX, but a landing on a lean never folds the body in half.
	rig.LeanPitch = math.clamp(rig.LeanPitch, -Tune.LEAN_MAX * 1.5, Tune.LEAN_MAX * 1.5)
	rig.LeanRoll = math.clamp(rig.LeanRoll, -Tune.LEAN_MAX * 1.5, Tune.LEAN_MAX * 1.5)

	-- The walk's angle off the facing: 0 ahead, + to the right. Backpedalling flips at BACKPEDAL_ANGLE, held there by
	-- the hysteresis so a sideways walk does not flicker between the two.
	local speed = flatVelocity.Magnitude
	-- Standing, the legs turn a share of the way with a hold's blade, so the waist does not wring round all of it.
	local legTarget = if rig.Hold then rig.Hold.Blade * Tune.LEG_BLADE else 0
	if speed >= Tune.LEG_MIN_SPEED and not isAirborne then
		local angle = math.atan2(localVelocity.X, -localVelocity.Z)
		local threshold = Tune.BACKPEDAL_ANGLE
			+ (if rig.IsBackpedalling then -Tune.BACKPEDAL_HYSTERESIS else Tune.BACKPEDAL_HYSTERESIS)
		rig.IsBackpedalling = math.abs(angle) > threshold
		local facing = if rig.IsBackpedalling then wrap(angle - math.pi) else angle
		legTarget = math.clamp(facing, -Tune.LEG_MAX, Tune.LEG_MAX)
	elseif speed < Tune.LEG_MIN_SPEED then
		rig.IsBackpedalling = false
	end

	local still = if speed < Tune.LEG_MIN_SPEED and not isAirborne then 1 else 0
	rig.SwingStill += (still - rig.SwingStill) * (1 - math.exp(-Tune.LEG_RATE * dt))
	rig.LegYaw += (legTarget - rig.LegYaw) * (1 - math.exp(-Tune.LEG_RATE * dt))
end

-- How much of the walk's lean from the feet `rig` is drawn with: none seated or gliding, a little stampeding.
function Motion.Standing(rig: Types.TRig): number
	local glide, stampede = rig.Glide, rig.Stampede
	return (1 - rig.Seat)
		* (if glide then 1 - glide.Share else 1)
		* (if stampede then 1 - (1 - Tune.STAMPEDE_LEAN) * stampede.Share else 1)
end

local function stanceSpring(position: number, velocity: number, target: number, dt: number): (number, number)
	local omega = Tune.STANCE_FREQUENCY
	velocity += (omega * omega * (target - position) - 2 * Tune.STANCE_DAMPING * omega * velocity) * dt
	return position + velocity * dt, velocity
end

-- The stance springs, one frame: nothing while the body rests in no stance.
function Motion.Stance(rig: Types.TRig, dt: number)
	local rest = Tune.STANCE_REST
	local isResting = rig.WantChest == 0
		and rig.WantDrop == 0
		and rig.WantNod == 0
		and math.abs(rig.StanceChest) + math.abs(rig.StanceDrop) + math.abs(rig.StanceNod) < rest
		and math.abs(rig.StanceChestVelocity)
				+ math.abs(rig.StanceDropVelocity)
				+ math.abs(rig.StanceNodVelocity)
			< rest
	if isResting then
		rig.StanceChest, rig.StanceDrop, rig.StanceNod = 0, 0, 0
		return
	end

	rig.StanceChest, rig.StanceChestVelocity = stanceSpring(rig.StanceChest, rig.StanceChestVelocity, rig.WantChest, dt)
	rig.StanceDrop, rig.StanceDropVelocity = stanceSpring(rig.StanceDrop, rig.StanceDropVelocity, rig.WantDrop, dt)
	rig.StanceNod, rig.StanceNodVelocity = stanceSpring(rig.StanceNod, rig.StanceNodVelocity, rig.WantNod, dt)
end

-- The head's turn and tip toward a worn piece's point (HeadOf) on top of the aim's `turn` and `pitch` (the neck's, in
-- the torso's frame): as far as it takes to face it, held to a little, by the piece's weight.
local function toward(rig: Types.TRig, turn: number, pitch: number): (number, number)
	local point = rig.HeadPoint
	if not point or rig.HeadWeight <= 0 then return 0, 0 end
	local offset = rig.Torso.CFrame:VectorToObjectSpace(point - rig.Head.Position)
	if offset.Magnitude < 0.1 then return 0, 0 end
	local wantTurn = math.atan2(-offset.X, -offset.Z)
	local wantTilt = math.asin(math.clamp(offset.Unit.Y, -1, 1))
	local weight = rig.HeadWeight
	return math.clamp(wantTurn - turn, -Tune.HEAD_TOWARD_TURN, Tune.HEAD_TOWARD_TURN) * weight,
		math.clamp(wantTilt - pitch, -Tune.HEAD_TOWARD_TILT, Tune.HEAD_TOWARD_TILT) * weight
end

-- `joint`'s C0 set to `value` when it has moved: a joint write solves the body's whole assembly again, every worn piece
-- welded to it with it (about 5 us on a dressed body, performance/18), and a body standing still poses the same every
-- frame.
local function setC0(joint: Motor6D, value: CFrame)
	if joint.C0:FuzzyEq(value, 1e-4) then return end
	joint.C0 = value
end

-- The same, eased toward the joint's `rest` by how much of the body something else acts (TRig.Acted).
local function poseC0(joint: Motor6D, value: CFrame, rest: CFrame, acted: number)
	setC0(joint, if acted > 0 then value:Lerp(rest, acted) else value)
end

-- How far a travelling body (Types.TRig.IsTravelling) is moved, in the root's frame, for `posed` (its RootJoint's C0)
-- to turn it about where its clip puts it: the C0 comes before the Transform that carries the torso from the root, so a
-- turn of the chest (a held gun's stance) swung the whole walk about the root, 2.6 studs aside out of a drop pod. The
-- legs, posed against the unturned torso, stay under it.
local function travelShift(rig: Types.TRig, posed: CFrame, base: CFrame): Vector3
	local joint = rig.RootJoint
	local transform = joint.Transform
	local still = transform.Rotation
	local unC1 = joint.C1:Inverse()
	local walk = (base * transform * unC1).Position - (base * still * unC1).Position
	return (posed * still * unC1).Position + walk - (posed * transform * unC1).Position
end

-- Lean (from the feet), the torso's twist and kick (about the hips), the hips turned back under it to where the legs
-- walk, and the head: the aim's pitch, held level through the lean.
function Motion.Pose(rig: Types.TRig)
	-- Seated on a broom, its hover is the lean (rig.SeatFrame, which the broom is drawn on too): a lean from the feet
	-- under it would tip the body off what it sits on. Gliding, the glide's frame is (its lift, its tilt about the
	-- chest), and its legs hang instead of walking.
	local seat = rig.Seat
	local glide = rig.Glide
	local gliding = if glide then glide.Share else 0
	local standing = Motion.Standing(rig)
	local more = rig.SwingMore
	local leaning = if more and more.IsLevel then 0 else standing
	local lean = rig.SeatFrame
		* (if glide and gliding > 0 then glide.Frame else CFrame.identity)
		* rig.UnfeetCFrame
		* CFrame.Angles(-rig.LeanPitch * leaning, 0, 0)
		* CFrame.Angles(0, 0, -rig.LeanRoll * leaning)
		* rig.FeetCFrame
	local seatPose = rig.SeatPose
	local seatChest = if seatPose then seatPose.Chest else 0
	local drink = rig.Drink
	local rootJoint = rig.RootJoint
	local base = rig.Bases[rootJoint]
	-- A swing's drop sinks the torso over the legs, which stand where they stood (an R6 landing).
	-- A blow stepped into: only by a body on its feet, standing still (a walk's own legs are under it).
	local step = rig.SwingLunge * rig.SwingStill * standing * rig.Scale
	local still = rig.SwingStill * standing
	local sway = if more then (more.Sway or 0) * still * rig.Scale else 0
	-- Walking, a stance's crouch goes: the walk's own legs do not bend under it, and stood inside the torso.
	local drop = if more and more.Legs then rig.SwingDrop * still else rig.SwingDrop
	local chest = CFrame.new(sway, -(drop + rig.StanceDrop) * rig.Scale, -step)
		* rig.HipCFrame
		* CFrame.fromAxisAngle(Vector3.yAxis, rig.Twist + rig.SwingTwist + rig.SwingSpin)
		* CFrame.fromAxisAngle(
			Vector3.xAxis,
			rig.Kick * Tune.KICK_CHEST
				+ rig.RoarChest
				+ rig.SwingChest
				+ rig.StanceChest
				+ seatChest
				+ (if drink then drink.Chest else 0)
		)
		* CFrame.Angles(0, 0, rig.SwingTilt)
		* rig.UnhipCFrame
	rig.ChestFrame = chest
	local rootC0 = lean * chest * base
	if rig.IsTravelling then rootC0 = CFrame.new(travelShift(rig, rootC0, base)) * rootC0 end
	local acted = rig.Acted
	poseC0(rootJoint, rootC0, base, acted)

	-- The legs keep the lean but not the twist or kick, and turn about the torso's centre toward the walk; they pivot
	-- with LEG_SWING of a held tool's swing, as feet turn under a full-body swing. Seated, they stay on the broom.
	local clip = if rig.Stampede then rig.ClipTorso else rootJoint.Transform
	local rest = clip * rootJoint.C1:Inverse()
	-- Seated, the legs (and the mount: its seat was handed this turn) still turn toward the walk, so a turn reads at once.
	local legTurn = -rig.LegYaw * (1 - gliding)
		+ ((rig.SwingTwist - (if more then more.Stance or 0 else 0)) * Tune.LEG_SWING + rig.SwingSpin) * (1 - seat) * (1 - gliding)
		+ (if glide and gliding > 0 then glide.LegTwist else 0)
	rig.LegTurn = legTurn
	-- Stepped into a blow, the legs go with the body, split about the hips and as much lower for it.
	local stride = rig.SwingStride * rig.SwingStill * standing
	local stepped = if step ~= 0 or stride ~= 0
		then CFrame.new(0, -LEG_LENGTH * rig.Scale * (1 - math.cos(stride)), -step)
		else CFrame.identity
	local under = lean * stepped * base * rest
	local ownLegs, ownSpread = rig.OwnLegs, rig.OwnSpread or 0
	if ownLegs then under = ownLegs * under end
	local hipFrame = (rootC0 * rest):Inverse() * under * CFrame.Angles(0, legTurn, 0)
	for _, hip in rig.Hips do
		local hipBase = rig.Bases[hip]
		if glide and gliding > 0 and seat <= 0 then
			-- Hanging: each leg swung about its own hip (+ pitch its foot back, + roll its foot to the right).
			local at = hipBase.Position
			local index = if at.X >= 0 then 1 else 2
			poseC0(
				hip,
				hipFrame
					* CFrame.new(at)
					* CFrame.Angles(0, 0, glide.LegRolls[index])
					* CFrame.Angles(-glide.LegPitch[index], 0, 0)
					* CFrame.new(-at)
					* hipBase,
				hipBase,
				acted
			)
			continue
		end
		if seat <= 0 then
			local frame = hipFrame
			local stance = if more then more.Legs else nil
			if stance and still > 0 and gliding <= 0 then
				-- A stance's own leg, placed from the feet whatever the hips do over it: all of it standing, the walk's walking.
				local at = stance[if hipBase.Position.X >= 0 then 1 else 2]
				local scaled = CFrame.new(at.Position * rig.Scale) * at.Rotation
				local placed = (rootC0 * rest):Inverse()
					* lean
					* rig.FeetCFrame
					* CFrame.Angles(0, rig.SwingSpin - rig.LegYaw, 0)
					* scaled
					* hip.C1
					* hip.Transform:Inverse()
				poseC0(hip, (hipFrame * hipBase):Lerp(placed, still), hipBase, acted)
				continue
			end
			if stride ~= 0 then
				local at = hipBase.Position
				frame *= CFrame.new(at) * CFrame.Angles(if at.X >= 0 then stride else -stride, 0, 0) * CFrame.new(-at)
			end
			poseC0(hip, frame * hipBase, hipBase, acted)
			continue
		end
		-- Seated: the thigh lifted forward (its foot toward the torso's -Z) and splayed out, about the hip itself, and
		-- swung on that by the seat (its idle, a sweep back as it goes).
		local at = hipBase.Position
		local side = if at.X >= 0 then 1 else -1
		local swung = if ownSpread ~= 0
			then CFrame.new(at) * CFrame.Angles(0, 0, ownSpread * side) * CFrame.new(-at) * hipBase
			else hipBase
		local laid = if seatPose then seatPose.Legs else nil
		if laid then
			poseC0(hip, hipFrame * CFrame.identity:Lerp(laid[if side > 0 then 1 else 2], seat) * swung, hipBase, acted)
			continue
		end
		local kick = if seatPose then seatPose.Kicks[if side > 0 then 1 else 2] else 0
		poseC0(
			hip,
			hipFrame
				* CFrame.new(at)
				* CFrame.Angles(0, 0, Tune.SEAT_SPLAY * side * seat)
				* CFrame.Angles((Tune.SEAT_THIGH + kick) * seat, 0, 0)
				* CFrame.new(-at)
				* swung,
			hipBase,
			acted
		)
	end

	local neckBase = rig.Bases[rig.Neck]
	-- A hold's blade turns the torso off the aim; the head takes it back, past its own reach, so the eyes stay on it.
	local blade = if rig.Hold then rig.Hold.Blade else 0
	local turn = math.clamp(rig.Yaw - rig.Twist - rig.SwingTwist, -Tune.TWIST_HEAD, Tune.TWIST_HEAD + blade)
	local pitch = rig.Pitch * Tune.HEAD_SHARE
	if drink then
		-- Drinking, the face is on the bottle, not on the aim.
		turn *= 1 - drink.Share
		pitch *= 1 - drink.Share
	end
	-- A stance keeps the eyes on what it fights by its own turn of the head, in place of the plain one.
	local own = if more and more.Head then CFrame.identity:Lerp(more.Head, still) else nil
	if own then
		turn = math.clamp(rig.Yaw - rig.Twist, -Tune.TWIST_HEAD, Tune.TWIST_HEAD)
			+ (turn - (rig.Yaw - rig.Twist)) * (1 - still)
	end
	local towardTurn, towardTilt = toward(rig, turn, pitch)
	if seatPose then
		turn += seatPose.Look
		pitch += seatPose.Nod
	end
	local neckC0 = CFrame.new(neckBase.Position)
		* (own or CFrame.identity)
		* CFrame.fromAxisAngle(Vector3.yAxis, turn + rig.RoarYaw + towardTurn + (if drink then drink.Turn else 0))
		* CFrame.fromAxisAngle(
			Vector3.xAxis,
			pitch
				+ rig.Kick * Tune.KICK_HEAD
				+ (rig.LeanPitch * leaning + (if glide then glide.DrawnPitch else 0)) * Tune.HEAD_LEVEL
				+ rig.RoarRear
				+ towardTilt
				+ rig.HeadNod
				+ (if more and more.Nod then more.Nod * (1 - rig.Seat) else 0)
				+ rig.StanceNod
				+ (if drink then drink.Head else 0)
		)
		* CFrame.fromAxisAngle(
			Vector3.zAxis,
			(rig.LeanRoll * leaning + (if glide then glide.DrawnRoll else 0)) * Tune.HEAD_LEVEL
				+ rig.RoarRoll
				+ (if rig.Hold then rig.Hold.HeadRoll or 0 else 0) * rig.Raise
		)
		* neckBase.Rotation
	poseC0(rig.Neck, neckC0, neckBase, acted)
end

-- `rig`'s stampede written over what the clips left on its joints (after the Animator), its arms only with empty hands. It is laid between the lean and the torso's own twist, in the frame the legs walk in, so a chest turned to a gun
-- still leans the way the body goes; the legs are then brought back from under it and the head held level over it. A
-- Transform a joint, never a C0: it moves every frame (performance/18).
function Motion.Stampede(rig: Types.TRig, stampede: Stampede.TStampede)
	local share = stampede.Share * (1 - rig.Seat)
	local rootJoint = rig.RootJoint
	local clip = rootJoint.Transform
	rig.ClipTorso = clip:Lerp(CFrame.identity, share)
	if share <= 0 then
		rig.StampedeTurn, rig.TorsoNow = CFrame.identity, nil
		return
	end

	local heave = (1 - Tune.STAMPEDE_LEAN) * Tune.STAMPEDE_HEAVE
	local legTurn = CFrame.Angles(0, rig.LegTurn, 0)
	local laid = rig.HipCFrame
		* CFrame.Angles(-rig.LeanPitch * heave, 0, 0)
		* CFrame.Angles(0, 0, -rig.LeanRoll * heave)
		* rig.UnhipCFrame
		* legTurn
		* stampede.Torso
		* legTurn:Inverse()
	local chest = rig.ChestFrame
	local base = rig.Bases[rootJoint]
	local over = chest:Inverse() * laid * chest
	local torso = clip:Lerp(base:Inverse() * over * base, share)
	rootJoint.Transform = torso
	rig.StampedeTurn = CFrame.identity:Lerp(over.Rotation, share)
	rig.TorsoNow = rig.Root.CFrame * rootJoint.C0 * torso * rootJoint.C1:Inverse()

	local underLegs = legTurn:Inverse() * laid:Inverse() * legTurn
	for _, hip in rig.Hips do
		local hipBase = rig.Bases[hip]
		local leg = stampede.Legs[if hipBase.Position.X >= 0 then 1 else 2]
		local wanted = hipBase:Inverse() * underLegs * CFrame.new(hipBase.Position) * leg * hipBase.Rotation
		hip.Transform = hip.Transform:Lerp(wanted, share)
	end

	-- The head: what the torso was turned by taken back, then its own nod (+ down) and roll about its own axes.
	local neck = rig.Neck
	local aimed = neck.C0.Rotation
	local rotation = rig.Bases[neck].Rotation
	local undo = over.Rotation:Inverse()
	local level = aimed:Inverse() * undo * aimed
	local nod = CFrame.Angles(-stampede.HeadNod, 0, 0) * CFrame.Angles(0, 0, -stampede.HeadRoll)
	neck.Transform = neck.Transform:Lerp(level * rotation:Inverse() * nod * rotation, share)
	if rig.HasTool then return end

	-- The arms hang level with the body's root, whatever the torso does over it, off shoulders that go with it.
	for index = 1, 2 do
		local joint = if index == 1 then rig.Right else rig.Left
		local armRotation = rig.Bases[joint].Rotation
		local slid = CFrame.new(stampede.ArmSlides[index]) * undo * stampede.Arms[index]
		joint.Transform = joint.Transform:Lerp(armRotation:Inverse() * slid * armRotation, share)
	end
end

return Motion
