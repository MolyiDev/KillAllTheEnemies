-- How a board's champion moves on its plinth, in code on its joints (no uploaded clip): a keyed loop of its own a
-- board, eased between its keys (Catmull-Rom, so it passes through each with no stop), written to the statue's Motor6Ds
-- each frame a player is near. MOST KILLS stands with its fists on its hips, winds up and punches a fist at the sky,
-- holds it shaking, lowers it; HIGHEST WAVE stands with a hand on its hip, looks out, points ahead and sweeps the
-- point across, lowers it; #1 ON BOTH stands nonchalant (the user's picture, 2026-12-06: leaning back, chin up, arms
-- hanging a little forward and out), shifts its weight, looks aside past whoever is watching, then lifts its chin and
-- opens its chest and arms as its aura bursts, and settles back as if nothing happened; TOP DONATORS stands easy with a
-- hand on its hip, reaches into its coat, raises its hand high and makes it rain, flinging the money out twice, then
-- looks round at whoever saw. Each loop names the moment its blow peaks (Cue), where its aura throws its flare.
--
-- A key is written for the R6 body as the aircraft squad's are (Animations.md, the squad): the torso's place (studs)
-- and turn (degrees, CFrame.Angles order) on the root, the head's turn on its neck, then the right arm, left arm, right
-- leg and left leg, each slid off its joint and turned on it. Turns: X lifts a limb forward (an arm out front at 90) and tips
-- the torso and head back (looking up); Z swings a right limb out to the right, a left one out to the left at
-- negative. An arm raised overhead goes up its own column (X, a little Z out), never by way of its side over the head.
local Pose = {}

type TKey = {
	Torso: { number },
	Head: { number },
	RightArm: { number },
	LeftArm: { number },
	RightLeg: { number },
	LeftLeg: { number },
}
type TClip = { Seconds: number, Cue: number, Keys: { TKey } }

-- The stances the loops come back to.
local SLAYER_STANCE: TKey = {
	Torso = { 0, 0, 0, 4, 0, 0 },
	Head = { 4, 0, 0 },
	RightArm = { 0, 0, 0, -14, 0, 32 },
	LeftArm = { 0, 0, 0, -14, 0, -32 },
	RightLeg = { 0, 0, 0, 0, 0, 7 },
	LeftLeg = { 0, 0, 0, 0, 0, -7 },
}
local SURVIVOR_STANCE: TKey = {
	Torso = { 0, 0, 0, 3, 10, 0 },
	Head = { 2, -6, 0 },
	RightArm = { 0, 0, 0, 4, 0, 9 },
	LeftArm = { 0, 0, 0, -14, 0, -34 },
	RightLeg = { 0, 0, 0, -4, 0, 9 },
	LeftLeg = { 0, 0, 0, 6, 0, -6 },
}

-- Leaning back with the chest turned a little off its facing, chin up and the head turned back to the front, arms
-- hanging forward and out with the backs of the hands turned ahead, the left foot a little forward.
local OVERLORD_STANCE: TKey = {
	Torso = { 0, 0, 0, 6, -12, 0 },
	Head = { 8, 14, -5 },
	RightArm = { 0, 0, 0, 26, -16, 20 },
	LeftArm = { 0, 0, 0, 22, 16, -18 },
	RightLeg = { 0, 0, 0, -5, 0, 6 },
	LeftLeg = { 0, 0, 0, 11, 0, -5 },
}

-- Easy and pleased with itself: the left hand on the hip, the right hanging loose, the chin a little up.
local DONOR_STANCE: TKey = {
	Torso = { 0, 0, 0, 3, -8, 0 },
	Head = { 6, 6, 0 },
	RightArm = { 0, 0, 0, 6, 0, 10 },
	LeftArm = { 0, 0, 0, -14, 0, -34 },
	RightLeg = { 0, 0, 0, -3, 0, 7 },
	LeftLeg = { 0, 0, 0, 5, 0, -6 },
}

-- `base` with some parts replaced.
local function with(base: TKey, changes: { [string]: { number } }): TKey
	local key = table.clone(base)
	for part, channels in changes do
		(key :: any)[part] = channels
	end
	return key
end

local CLIPS: { [string]: TClip } = {
	-- Keys a beat (Seconds / #Keys) apart; the punch peaks at the fourth.
	Kills = {
		Seconds = 7.2,
		Cue = 2.4,
		Keys = {
			SLAYER_STANCE,
			with(SLAYER_STANCE, {
				Torso = { 0, 0.05, 0, 6, 0, 0 },
				Head = { 7, 4, 0 },
				RightArm = { 0, 0, 0, -12, 0, 35 },
				LeftArm = { 0, 0, 0, -12, 0, -35 },
			}),
			with(SLAYER_STANCE, {
				Torso = { 0, -0.12, 0, -8, -14, 0 },
				Head = { -4, -8, 0 },
				RightArm = { 0, 0, 0, 30, 0, 42 },
				LeftArm = { 0, 0, 0, 22, 0, -26 },
				RightLeg = { 0, 0, 0, 10, 0, 11 },
				LeftLeg = { 0, 0, 0, -8, 0, -11 },
			}),
			with(SLAYER_STANCE, {
				Torso = { 0, 0.08, 0, 10, 8, 0 },
				Head = { 24, 6, 0 },
				RightArm = { 0, 0.12, 0, 172, 0, 12 },
				LeftArm = { 0, 0, 0, -12, 0, -40 },
			}),
			with(SLAYER_STANCE, {
				Torso = { 0, 0.07, 0, 11, 8, -2 },
				Head = { 26, 6, 0 },
				RightArm = { 0, 0.14, 0, 175, 0, 8 },
				LeftArm = { 0, 0, 0, -14, 0, -42 },
			}),
			with(SLAYER_STANCE, {
				Torso = { 0, 0.06, 0, 10, 8, 2 },
				Head = { 23, 4, 0 },
				RightArm = { 0, 0.12, 0, 170, 0, 14 },
				LeftArm = { 0, 0, 0, -12, 0, -40 },
			}),
			with(SLAYER_STANCE, {
				Torso = { 0, 0, 0, 5, 4, 0 },
				Head = { 9, 2, 0 },
				RightArm = { 0, 0, 0, 42, 0, 48 },
				LeftArm = { 0, 0, 0, -14, 0, -34 },
			}),
			SLAYER_STANCE,
			with(SLAYER_STANCE, {
				Torso = { 0, 0.04, 0, 5, -3, 0 },
				Head = { 5, -6, 0 },
			}),
		},
	},
	-- The point lands at the fourth key and sweeps across the next two.
	Wave = {
		Seconds = 8,
		Cue = 2.4,
		Keys = {
			SURVIVOR_STANCE,
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0.04, 0, 4, 6, 0 },
				Head = { 5, -14, 0 },
			}),
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0, 0, 2, 14, 0 },
				Head = { 7, -20, 0 },
				RightArm = { 0, 0, 0, 62, 0, 22 },
			}),
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0.03, -0.05, -5, -6, 0 },
				Head = { 12, -4, 0 },
				RightArm = { 0, 0.08, -0.05, 120, 0, 5 },
				RightLeg = { 0, 0, 0, -10, 0, 9 },
				LeftLeg = { 0, 0, 0, 10, 0, -6 },
			}),
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0.03, -0.05, -5, -16, 0 },
				Head = { 12, -14, 0 },
				RightArm = { 0, 0.08, -0.05, 118, -16, 5 },
				RightLeg = { 0, 0, 0, -10, 0, 9 },
				LeftLeg = { 0, 0, 0, 10, 0, -6 },
			}),
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0.03, -0.05, -4, 4, 0 },
				Head = { 11, 8, 0 },
				RightArm = { 0, 0.08, -0.05, 116, 10, 5 },
				RightLeg = { 0, 0, 0, -10, 0, 9 },
				LeftLeg = { 0, 0, 0, 10, 0, -6 },
			}),
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0, 0, 2, 8, 0 },
				Head = { 5, -4, 0 },
				RightArm = { 0, 0, 0, 34, 0, 14 },
			}),
			SURVIVOR_STANCE,
			with(SURVIVOR_STANCE, {
				Torso = { 0, 0.04, 0, 4, 12, 0 },
				Head = { 3, -10, 0 },
			}),
			SURVIVOR_STANCE,
		},
	},
	-- Slower than the others: it has nothing to prove. The aura bursts at the fifth key and holds through the sixth.
	Both = {
		Seconds = 9,
		Cue = 3.6,
		Keys = {
			OVERLORD_STANCE,
			-- Its weight onto the right foot, a lazy tilt.
			with(OVERLORD_STANCE, {
				Torso = { 0.08, -0.03, 0, 5, -16, -3 },
				Head = { 9, 18, -9 },
				RightLeg = { 0, 0, 0, -4, 0, 4 },
				LeftLeg = { 0, 0, 0, 13, 0, -8 },
			}),
			-- A look aside, past whoever is watching.
			with(OVERLORD_STANCE, {
				Torso = { 0.08, -0.03, 0, 5, -18, -3 },
				Head = { 5, 38, -11 },
				RightArm = { 0, 0, 0, 24, -18, 22 },
				RightLeg = { 0, 0, 0, -4, 0, 4 },
				LeftLeg = { 0, 0, 0, 13, 0, -8 },
			}),
			-- Back to the front, the chin coming up, the arms starting to open.
			with(OVERLORD_STANCE, {
				Torso = { 0, 0.02, 0, 8, -9, 0 },
				Head = { 14, 6, -4 },
				RightArm = { 0, 0, 0, 18, -24, 30 },
				LeftArm = { 0, 0, 0, 16, 24, -28 },
			}),
			-- The burst: chest out, chin up, the arms flung open and back, the feet planted wider.
			with(OVERLORD_STANCE, {
				Torso = { 0, 0.12, 0, 13, -4, 0 },
				Head = { 22, 2, -9 },
				RightArm = { 0, 0.06, 0, 4, -32, 42 },
				LeftArm = { 0, 0.06, 0, 2, 32, -40 },
				RightLeg = { 0, 0, 0, -6, 0, 10 },
				LeftLeg = { 0, 0, 0, 8, 0, -10 },
			}),
			with(OVERLORD_STANCE, {
				Torso = { 0, 0.11, 0, 12, -6, 1 },
				Head = { 20, 5, -11 },
				RightArm = { 0, 0.05, 0, 6, -30, 39 },
				LeftArm = { 0, 0.05, 0, 4, 30, -37 },
				RightLeg = { 0, 0, 0, -6, 0, 10 },
				LeftLeg = { 0, 0, 0, 8, 0, -10 },
			}),
			-- Letting it go: the arms drop back, the lean comes back.
			with(OVERLORD_STANCE, {
				Torso = { 0, 0.03, 0, 7, -10, 0 },
				Head = { 11, 10, -6 },
				RightArm = { 0, 0, 0, 30, -14, 18 },
				LeftArm = { 0, 0, 0, 26, 14, -16 },
			}),
			OVERLORD_STANCE,
			-- A small shrug.
			with(OVERLORD_STANCE, {
				Torso = { 0, 0.04, 0, 5, -13, 0 },
				Head = { 6, 16, -2 },
				RightArm = { 0, 0.1, 0, 24, -16, 22 },
				LeftArm = { 0, 0.1, 0, 20, 16, -20 },
			}),
			OVERLORD_STANCE,
		},
	},
	-- The first fling lands at the fourth key (the flare's coins thrown out of the hand), the second at the sixth.
	Donations = {
		Seconds = 8,
		Cue = 2.4,
		Keys = {
			DONOR_STANCE,
			-- Into the coat for the money, a glance down at it.
			with(DONOR_STANCE, {
				Torso = { 0, 0, 0, 5, 6, 0 },
				Head = { 16, 4, 0 },
				RightArm = { 0, 0, 0, 46, 0, -18 },
			}),
			-- Up high, the weight back.
			with(DONOR_STANCE, {
				Torso = { 0, 0.06, 0, -3, 12, 0 },
				Head = { 18, -8, 0 },
				RightArm = { 0, 0.08, 0, 158, 0, 18 },
				RightLeg = { 0, 0, 0, 6, 0, 8 },
				LeftLeg = { 0, 0, 0, -4, 0, -7 },
			}),
			-- Flung forward and out.
			with(DONOR_STANCE, {
				Torso = { 0, 0.02, -0.05, -8, -12, 0 },
				Head = { 10, -12, 0 },
				RightArm = { 0, 0.06, -0.05, 102, 0, 34 },
				RightLeg = { 0, 0, 0, -8, 0, 9 },
				LeftLeg = { 0, 0, 0, 9, 0, -6 },
			}),
			-- Up again for the second.
			with(DONOR_STANCE, {
				Torso = { 0, 0.05, 0, -4, 4, 0 },
				Head = { 16, -2, 0 },
				RightArm = { 0, 0.08, 0, 140, 0, 26 },
			}),
			with(DONOR_STANCE, {
				Torso = { 0, 0.02, -0.04, -7, -16, 0 },
				Head = { 9, -16, 0 },
				RightArm = { 0, 0.06, -0.04, 96, 0, 40 },
				RightLeg = { 0, 0, 0, -8, 0, 9 },
				LeftLeg = { 0, 0, 0, 9, 0, -6 },
			}),
			-- The hand comes down, dusting off.
			with(DONOR_STANCE, {
				Torso = { 0, 0, 0, 2, -6, 0 },
				Head = { 8, -6, 0 },
				RightArm = { 0, 0, 0, 34, 0, 20 },
			}),
			DONOR_STANCE,
			-- A look round: did everybody see that?
			with(DONOR_STANCE, {
				Torso = { 0, 0.03, 0, 4, -14, 0 },
				Head = { 7, -22, 0 },
			}),
			DONOR_STANCE,
		},
	},
}

local COUNT = 33
local PARTS = { "Torso", "Head", "RightArm", "LeftArm", "RightLeg", "LeftLeg" }
-- Which of a key's 33 channels are turns (degrees in the keys, radians here).
local IS_TURN = {}
do
	local index = 0
	for _, part in PARTS do
		local width = if part == "Head" then 3 else 6
		for channel = 1, width do
			index += 1
			IS_TURN[index] = part == "Head" or channel > 3
		end
	end
end

-- Each clip's keys as rows of 33 channels.
local ROWS: { [string]: { Seconds: number, Keys: { { number } } } } = {}
for name, clip in CLIPS do
	local keys = table.create(#clip.Keys)
	for k, key in clip.Keys do
		local row = table.create(COUNT)
		for _, part in PARTS do
			for _, value in (key :: any)[part] do
				local index = #row + 1
				row[index] = if IS_TURN[index] then math.rad(value) else value
			end
		end
		keys[k] = row
	end
	ROWS[name] = { Seconds = clip.Seconds, Keys = keys }
end

-- When `stat`'s loop throws its flare, and how long it is.
function Pose.Cue(stat: string): (number, number)
	local clip = CLIPS[stat]
	return clip.Cue, clip.Seconds
end

local sampled = table.create(COUNT, 0)

-- `stat`'s loop at `seconds` into `sampled`: Catmull-Rom between its keys, looping.
local function sample(stat: string, seconds: number)
	local clip = ROWS[stat]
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
		sampled[i] = 0.5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u2 + (3 * b - a - 3 * c + d) * u3)
	end
end

-- The place's avatar joints are AnimationConstraints (`IsA("Motor6D")` is false for them; Motor6Ds if that setting is
-- turned off): both take Transform the same way, and an AnimationConstraint's C0 reads its Attachment0.
type TJoint = Motor6D | AnimationConstraint

export type TJoints = {
	Root: TJoint,
	Neck: TJoint,
	RightShoulder: TJoint,
	LeftShoulder: TJoint,
	RightHip: TJoint,
	LeftHip: TJoint,
	-- Each joint's C0 turn, which a pose's turn is written through.
	Turns: { [TJoint]: CFrame },
	Scale: number,
}

-- A joint with both its ends: an AnimationConstraint's C0 is its Attachment0's frame, so one whose attachments have
-- not arrived yet would pose the limb about nothing.
local function find(model: Model, name: string): TJoint?
	local found = model:FindFirstChild(name, true)
	if found and found:IsA("Motor6D") then return if found.Part0 and found.Part1 then found else nil end
	if found and found:IsA("AnimationConstraint") then
		return if found.Attachment0 and found.Attachment1 then found else nil
	end
	return nil
end

-- The statue's six joints (an R15 body: its waist, elbows, wrists, knees and ankles stay straight, so the body moves
-- as the R6 one the keys are written for), or nil for a body without them.
function Pose.Joints(model: Model, scale: number): TJoints?
	local root, neck = find(model, "Root"), find(model, "Neck")
	local right, left = find(model, "RightShoulder"), find(model, "LeftShoulder")
	local rightHip, leftHip = find(model, "RightHip"), find(model, "LeftHip")
	if not (root and neck and right and left and rightHip and leftHip) then return nil end

	local turns = {}
	for _, joint in { root, neck, right, left, rightHip, leftHip } do
		turns[joint] = joint.C0.Rotation
	end

	return {
		Root = root,
		Neck = neck,
		RightShoulder = right,
		LeftShoulder = left,
		RightHip = rightHip,
		LeftHip = leftHip,
		Turns = turns,
		Scale = scale,
	}
end

-- A part slid `slide` (at unit size) and turned by the sampled channels `start`..+2 about its joint, in its parent
-- part's axes: the C0's turn is undone around it, so the pose reads the same whichever way a rig's joint frames turn.
local function write(joints: TJoints, joint: TJoint, slide: Vector3, start: number)
	local v = sampled
	local turn = joints.Turns[joint]
	joint.Transform = turn:Inverse()
		* CFrame.new(slide * joints.Scale)
		* CFrame.Angles(v[start], v[start + 1], v[start + 2])
		* turn
end

-- Poses `joints` as `stat`'s loop at `seconds`.
function Pose.Apply(joints: TJoints, stat: string, seconds: number)
	sample(stat, seconds)
	local v = sampled
	write(joints, joints.Root, Vector3.new(v[1], v[2], v[3]), 4)
	write(joints, joints.Neck, Vector3.zero, 7)
	write(joints, joints.RightShoulder, Vector3.new(v[10], v[11], v[12]), 13)
	write(joints, joints.LeftShoulder, Vector3.new(v[16], v[17], v[18]), 19)
	write(joints, joints.RightHip, Vector3.new(v[22], v[23], v[24]), 25)
	write(joints, joints.LeftHip, Vector3.new(v[28], v[29], v[30]), 31)
end

return Pose
