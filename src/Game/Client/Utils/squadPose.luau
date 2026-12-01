-- The squad's bodies in the aircraft's scenes (HeliController), posed in code on the copies standing in for them: a
-- crouch riding in, getting up, a run down the ramp, standing on the line, glances round, the wave from the cabin.
-- The clips are keyed (squadClips, read off the R6 movement clips the user picked) and eased between their keys; a
-- scene asks for a pose (a clip, with the arms held their own way or not), every joint channel is sprung toward it, so
-- no change of pose snaps, and the run is blended over it by a gait weight. Pure maths: the preview
-- (Assets/models/Heli/preview) runs it outside the engine.
local squadClips = require(script.Parent.squadClips)

local squadPose = {}

-- A pose's 33 channels, as squadClips' keys (radians here): the torso's place and turn on the root (1-6), the head's
-- turn (7-9), then the right arm, left arm, right leg and left leg, each slid off its joint and turned on it (6 each).
export type TChannels = { number }
-- A pose the scenes ask for: a clip, mirrored for a body leading with its left when `Mirror`, leaned on this much more
-- (radians, forward positive), and its arms held at their own turns when given (radians, CFrame.Angles order).
export type TTarget = {
	Clip: string,
	Mirror: boolean?,
	Lean: number?,
	RightArm: { number }?,
	LeftArm: { number }?,
}
export type TPose = {
	Value: TChannels,
	Velocity: TChannels,
	-- What the scene puts on the torso over the clip, sprung the same way: its drop (studs), lean forward and turn
	-- (radians), all about the hips, the legs left standing where the clip has them.
	Extra: { number },
	ExtraVelocity: { number },
	-- The run: its cycle (radians, a step each pi), its weight, sprung, and the speed it was last run at.
	Phase: number,
	Gait: number,
	GaitVelocity: number,
	RunSpeed: number,
	-- The wave: its weight, sprung, and its own clock.
	Wave: number,
	WaveVelocity: number,
	WaveClock: number,
	-- The slope underfoot (radians, up ahead positive).
	Incline: number,
	-- Which side leads a crouch (1 the right, -1 the left), and this body's own offset on every clock.
	Side: number,
	Seed: number,
	Clock: number,
}
-- A Motor6D's two frames, read off the copy (the rig's own).
export type TJoint = { C0: CFrame, C1: CFrame }
export type TRig = {
	Root: TJoint,
	Neck: TJoint,
	RightShoulder: TJoint,
	LeftShoulder: TJoint,
	RightHip: TJoint,
	LeftHip: TJoint,
}

local COUNT = 33
-- Where each part's channels start, and the head's pitch and turn.
local TORSO, HEAD, RIGHT_ARM, LEFT_ARM, RIGHT_LEG, LEFT_LEG = 1, 7, 10, 16, 22, 28
local HEAD_PITCH, HEAD_YAW = HEAD, HEAD + 1
-- The extras' slots (TPose.Extra).
local DROP, LEAN, YAW = 1, 2, 3

local Tune = table.freeze({
	-- The springs: how fast a channel follows (radians a second) and how much it carries past (under 1 overshoots).
	FREQUENCY = 9,
	DAMPING = 0.62,
	GAIT_FREQUENCY = 7,
	WAVE_FREQUENCY = 8,
	-- A frame advances them at most this much (explicit springs fly off on a long one).
	MAX_DT = 1 / 30,
	-- An R6 body's root over its feet.
	ROOT_HEIGHT = 3,
	-- Studs a step: the run's cycle (two steps) takes squadClips.Run.Seconds at 2 * STRIDE / Seconds studs a second.
	STRIDE = 4,
	-- The lean put on per radian of slope underfoot (up a ramp the body goes into it, down it it sits back): little,
	-- as the run already leans hard, and more read as diving up the ramp.
	INCLINE_LEAN = 0.25,
	-- The glances round: how far and how often.
	GLANCE = 0.55,
	GLANCE_EVERY = 1.7,
	-- The wave: the right arm out to the side and up, short of over the head, swung across this much this fast.
	WAVE_UP = 2.35,
	WAVE_FORWARD = 0.3,
	WAVE_SWING = 0.3,
	WAVE_RATE = 13,
})

-- Channels holding a turn, which the clips key in degrees; and those a mirror negates (across places, and turns about
-- the up and front axes).
local IS_TURN, IS_MIRRORED = {}, {}
do
	-- A part's channels from `start`: placed (across, up, front, then its turn) or a turn alone.
	local function mark(start: number, isPlaced: boolean)
		local turn = if isPlaced then start + 3 else start
		IS_TURN[turn], IS_TURN[turn + 1], IS_TURN[turn + 2] = true, true, true
		IS_MIRRORED[turn + 1], IS_MIRRORED[turn + 2] = true, true
		if isPlaced then IS_MIRRORED[start] = true end
	end
	mark(TORSO, true)
	mark(HEAD, false)
	for _, start in { RIGHT_ARM, LEFT_ARM, RIGHT_LEG, LEFT_LEG } do
		mark(start, true)
	end
end

-- The clips' keys in radians.
local CLIPS: { [string]: { Seconds: number, Keys: { TChannels } } } = {}
for name, clip in squadClips do
	local keys = table.create(#clip.Keys)
	for i, key in clip.Keys do
		local channels = table.create(COUNT)
		for j, value in key do
			channels[j] = if IS_TURN[j] then math.rad(value) else value
		end
		keys[i] = channels
	end
	CLIPS[name] = { Seconds = clip.Seconds, Keys = keys }
end

squadPose.POSES = table.freeze({
	Stand = table.freeze({ Clip = "Stand" }),
	-- Riding in: low over its legs, one arm across the front, the other up and out.
	Crouch = table.freeze({ Clip = "Crouch", Mirror = true }),
	-- Up and ready: a little forward, arms held off the body.
	Ready = table.freeze({
		Clip = "Stand",
		Lean = 0.12,
		RightArm = table.freeze({ 0.3, 0, 0.14 }),
		LeftArm = table.freeze({ 0.22, 0, -0.16 }),
	}),
	-- Hands low together in front, where the gun comes up from as the real body takes over.
	Low = table.freeze({
		Clip = "Stand",
		Lean = 0.08,
		RightArm = table.freeze({ 0.62, 0, -0.32 }),
		LeftArm = table.freeze({ 0.72, 0, 0.36 }),
	}),
})

-- `clip` at `seconds` into `out`: Catmull-Rom between its keys, looping, so it passes through every key with no stop.
local function sample(clip: { Seconds: number, Keys: { TChannels } }, seconds: number, out: TChannels)
	local keys = clip.Keys
	local count = #keys
	local at = (seconds / clip.Seconds % 1) * count
	local index = math.floor(at)
	local u = at - index
	local p0 = keys[(index - 1) % count + 1]
	local p1 = keys[index % count + 1]
	local p2 = keys[(index + 1) % count + 1]
	local p3 = keys[(index + 2) % count + 1]
	local u2, u3 = u * u, u * u * u
	for i = 1, COUNT do
		local a, b, c, d = p0[i], p1[i], p2[i], p3[i]
		out[i] = 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u2 + (3 * b - a - 3 * c + d) * u3)
	end
end

-- `channels` as the other side's: the limbs swapped, across and about the up and front axes negated.
local function mirror(channels: TChannels)
	for i = 0, 5 do
		channels[RIGHT_ARM + i], channels[LEFT_ARM + i] = channels[LEFT_ARM + i], channels[RIGHT_ARM + i]
		channels[RIGHT_LEG + i], channels[LEFT_LEG + i] = channels[LEFT_LEG + i], channels[RIGHT_LEG + i]
	end
	for i = 1, COUNT do
		if IS_MIRRORED[i] then channels[i] = -channels[i] end
	end
end

-- What `target`'s clip asks of `pose` now, into `out`.
local function goal(pose: TPose, target: TTarget, out: TChannels)
	sample(CLIPS[target.Clip], pose.Clock + pose.Seed * 0.83, out)
	if target.Mirror and pose.Side < 0 then mirror(out) end
	local right, left = target.RightArm, target.LeftArm
	if right then
		out[RIGHT_ARM], out[RIGHT_ARM + 1], out[RIGHT_ARM + 2] = 0, 0, 0
		out[RIGHT_ARM + 3], out[RIGHT_ARM + 4], out[RIGHT_ARM + 5] = right[1], right[2], right[3]
	end
	if left then
		out[LEFT_ARM], out[LEFT_ARM + 1], out[LEFT_ARM + 2] = 0, 0, 0
		out[LEFT_ARM + 3], out[LEFT_ARM + 4], out[LEFT_ARM + 5] = left[1], left[2], left[3]
	end
end

-- A new body standing still; `seed` sets which side leads its crouch and its own timing.
function squadPose.new(seed: number): TPose
	local pose: TPose = {
		Value = table.create(COUNT, 0),
		Velocity = table.create(COUNT, 0),
		Extra = table.create(3, 0),
		ExtraVelocity = table.create(3, 0),
		Phase = seed * 1.7,
		Gait = 0,
		GaitVelocity = 0,
		RunSpeed = 0,
		Wave = 0,
		WaveVelocity = 0,
		WaveClock = 0,
		Incline = 0,
		Side = if seed % 2 == 0 then 1 else -1,
		Seed = seed,
		Clock = 0,
	}
	goal(pose, squadPose.POSES.Stand, pose.Value)
	return pose
end

-- Puts `pose` in `target` at once, with nothing moving (a scene's first frame).
function squadPose.Set(pose: TPose, target: TTarget)
	goal(pose, target, pose.Value)
	for i = 1, COUNT do
		pose.Velocity[i] = 0
	end
	for i = 1, 3 do
		pose.Extra[i] = 0
		pose.ExtraVelocity[i] = 0
	end
	pose.Extra[LEAN] = target.Lean or 0
end

-- A beat's jolt, which the springs carry and bring back: "Drop" sinks the torso (studs a second), "Lean" pitches it
-- forward (radians a second; back when negative).
function squadPose.Kick(pose: TPose, channel: string, speed: number)
	if channel == "Drop" then
		pose.ExtraVelocity[DROP] += speed
	elseif channel == "Lean" then
		pose.ExtraVelocity[LEAN] += speed
	end
end

local function spring(value: number, velocity: number, target: number, frequency: number, dt: number): (number, number)
	local acceleration = frequency * frequency * (target - value) - 2 * Tune.DAMPING * frequency * velocity
	velocity += acceleration * dt
	return value + velocity * dt, velocity
end

local wanted = table.create(COUNT, 0)

-- Advances `pose` `dt` seconds toward `target` (a POSES entry or one like it), running with weight `gait` (0 to 1) at
-- `speed` studs a second up a slope of `incline` radians, waving with weight `wave`, and glancing round with weight
-- `glance`.
function squadPose.Step(
	pose: TPose,
	target: TTarget,
	gait: number,
	speed: number,
	incline: number,
	wave: number,
	glance: number,
	dt: number
)
	dt = math.min(dt, Tune.MAX_DT)
	pose.Clock += dt
	if speed > 0 then pose.RunSpeed = speed end
	-- Running out of the run, the legs carry on at the pace they had while it fades: stopped dead they would skate.
	local pace = if speed > 0 then speed else pose.RunSpeed * math.clamp(pose.Gait, 0, 1)
	pose.Phase += math.pi * pace / Tune.STRIDE * dt
	pose.Gait, pose.GaitVelocity = spring(pose.Gait, pose.GaitVelocity, gait, Tune.GAIT_FREQUENCY, dt)
	pose.Wave, pose.WaveVelocity = spring(pose.Wave, pose.WaveVelocity, wave, Tune.WAVE_FREQUENCY, dt)
	if wave > 0 then
		pose.WaveClock += dt
	end
	pose.Incline = incline

	goal(pose, target, wanted)
	-- Glances: a look one way, held, then another, each body on its own clock.
	local beat = math.floor((pose.Clock + pose.Seed * 0.61) / Tune.GLANCE_EVERY)
	local look = math.sin(beat * 2.39 + pose.Seed) * Tune.GLANCE * glance
	wanted[HEAD_YAW] += look

	local values, velocities = pose.Value, pose.Velocity
	for i = 1, COUNT do
		values[i], velocities[i] = spring(values[i], velocities[i], wanted[i], Tune.FREQUENCY, dt)
	end
	local extra, extraVelocity = pose.Extra, pose.ExtraVelocity
	extra[DROP], extraVelocity[DROP] = spring(extra[DROP], extraVelocity[DROP], 0, Tune.FREQUENCY, dt)
	extra[LEAN], extraVelocity[LEAN] = spring(extra[LEAN], extraVelocity[LEAN], target.Lean or 0, Tune.FREQUENCY, dt)
	extra[YAW], extraVelocity[YAW] = spring(extra[YAW], extraVelocity[YAW], look * 0.3, Tune.FREQUENCY, dt)
end

local layer = table.create(COUNT, 0)
local running = table.create(COUNT, 0)

-- The run's and the wave's share of each channel now, over the sprung pose: running, the run is the pose (the gait
-- weight blends it in and out), and the sprung pose keeps what the run leaves alone. Also the lean and roll they put
-- on the torso over the scene's own.
local function layered(pose: TPose): (TChannels, number, number)
	table.move(pose.Value, 1, COUNT, 1, layer)
	local lean, roll = 0, 0
	local gait = math.clamp(pose.Gait, 0, 1)
	if gait > 1e-3 then
		local run = CLIPS.Run
		sample(run, pose.Phase / (2 * math.pi) * run.Seconds, running)
		for i = 1, COUNT do
			layer[i] += gait * (running[i] - layer[i])
		end
		lean += gait * Tune.INCLINE_LEAN * pose.Incline
	end

	-- The wave: the right arm up and out, swung across, the body leaning off it and the head toward it.
	local wave = math.clamp(pose.Wave, 0, 1)
	if wave > 1e-3 then
		local swing = math.sin(pose.WaveClock * Tune.WAVE_RATE) * Tune.WAVE_SWING
		layer[RIGHT_ARM + 3] += wave * (Tune.WAVE_FORWARD - layer[RIGHT_ARM + 3])
		layer[RIGHT_ARM + 4] *= 1 - wave
		layer[RIGHT_ARM + 5] += wave * (Tune.WAVE_UP + swing - layer[RIGHT_ARM + 5])
		roll += wave * (-0.08 + swing * 0.12)
		layer[HEAD_YAW] += wave * 0.15
		layer[HEAD_PITCH] += wave * 0.12
	end

	return layer, lean, roll
end

local function limb(v: TChannels, start: number, joint: Vector3, onPart: Vector3): CFrame
	return CFrame.new(joint + Vector3.new(v[start], v[start + 1], v[start + 2]))
		* CFrame.Angles(v[start + 3], v[start + 4], v[start + 5])
		* CFrame.new(onPart)
end

-- The leg whose channels start at `start`, its hip `x` across, in the torso's frame (`fromTorso` takes the clip's torso,
-- `standing`, to it). A foot under the floor, which rises `floorSlope` a stud ahead, is slid up into the hip.
local function leg(
	v: TChannels,
	standing: CFrame,
	fromTorso: CFrame,
	floorSlope: number,
	start: number,
	x: number
): CFrame
	local frame = limb(v, start, Vector3.new(x, -1, 0), Vector3.new(0, -1, 0))
	local world = standing * frame
	local foot = world * Vector3.new(0, -1, 0)
	local floor = -Tune.ROOT_HEIGHT - foot.Z * floorSlope
	local up = world.UpVector.Y
	if foot.Y < floor and up >= 0.2 then
		frame *= CFrame.new(0, math.min((floor - foot.Y) / up, 1.4), 0)
	end
	return fromTorso * frame
end

-- Where each part of the body is now: the torso in the root's frame, the head and every limb in the torso's. What the
-- scene puts on the torso turns it about its hips and sinks it, over legs left where the clip stands them. A foot
-- sunk under the floor (sloping up ahead by `incline`) is slid up its leg's length into the hip, as an R6 knee.
function squadPose.Frames(pose: TPose, incline: number): (CFrame, CFrame, CFrame, CFrame, CFrame, CFrame)
	local v, lean, roll = layered(pose)
	local extra = pose.Extra

	local standing = CFrame.new(v[TORSO], v[TORSO + 1], v[TORSO + 2])
		* CFrame.Angles(v[TORSO + 3], v[TORSO + 4], v[TORSO + 5])
	local hips = standing * Vector3.new(0, -1, 0)
	local torso = CFrame.new(hips - Vector3.new(0, extra[DROP], 0))
		* CFrame.Angles(0, extra[YAW], 0)
		* CFrame.Angles(-(extra[LEAN] + lean), 0, 0)
		* CFrame.Angles(0, 0, roll)
		* CFrame.new(-hips)
		* standing
	local fromTorso = torso:Inverse() * standing
	local head = CFrame.new(0, 1, 0) * CFrame.Angles(v[HEAD], v[HEAD + 1], v[HEAD + 2]) * CFrame.new(0, 0.5, 0)
	local armR = limb(v, RIGHT_ARM, Vector3.new(1, 0.5, 0), Vector3.new(0.5, -0.5, 0))
	local armL = limb(v, LEFT_ARM, Vector3.new(-1, 0.5, 0), Vector3.new(-0.5, -0.5, 0))

	local floorSlope = math.tan(incline)
	local legR = leg(v, standing, fromTorso, floorSlope, RIGHT_LEG, 0.5)
	local legL = leg(v, standing, fromTorso, floorSlope, LEFT_LEG, -0.5)

	return torso, head, armR, armL, legR, legL
end

-- The Transform that puts a joint's Part1 at `frame` in its Part0's frame.
local function transform(joint: TJoint, frame: CFrame): CFrame
	return joint.C0:Inverse() * frame * joint.C1
end

-- Each joint's Transform for the frames above, on `rig`'s own C0s and C1s: (root, neck, right shoulder, left shoulder,
-- right hip, left hip).
function squadPose.Transforms(pose: TPose, rig: TRig, incline: number): (CFrame, CFrame, CFrame, CFrame, CFrame, CFrame)
	local torso, head, armR, armL, legR, legL = squadPose.Frames(pose, incline)
	return transform(rig.Root, torso),
		transform(rig.Neck, head),
		transform(rig.RightShoulder, armR),
		transform(rig.LeftShoulder, armL),
		transform(rig.RightHip, legR),
		transform(rig.LeftHip, legL)
end

return squadPose
