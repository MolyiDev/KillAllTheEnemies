--!native
-- A spider rig's legs stood and walked by IK (TEnemy.HasLegIK): every blade planted on the floor where it stands, and
-- stepped onto a new spot ahead of the body when the body has carried it too far, in two groups that take turns (the
-- front and third legs of one side with the second and rear of the other). The body rides the feet: raised, pitched
-- and rolled to their heights. EnemiesController steps it after the Animator and its blends, over its Idle. For
-- every other move the weight hands the legs to the clips, whose first and last frames are this stance on a flat
-- floor: the body goes on riding the floor under its legs, and each blade the clip has near the floor is kept as
-- far over the real floor as the clip has it over the flat one, by the least change to the clip's pose.
--
-- Bones (Models.md section 16): `Thorax` > `Coxa{n}_{side}` > `Femur` > `Tibia` > `Tarsus` (the blade), every rest
-- rotation the identity, so a bone's Transform is a turn in Root's axes about its own pivot. A blade's point is no
-- bone: it never moves on its blade, so it is a spot on the `Tarsus` (TIP_AT, BladePoint). A leg is solved as the
-- clip tools solve it (Assets/models/Bosses/Spider/anim/spider_death.py, solve_leg): the coxa yaws it toward its
-- target, the knee bends on the law of cosines between the femur and the rigid lower leg (tibia to tip at rest), the
-- femur aims the chain.
local Workspace = game:GetService("Workspace")

local spiderLegs = {}

local Tune = table.freeze({
	-- At the rig's size as put in the place (its scale multiplies them): how far a foot may trail its spot before its
	-- group steps (a share of the stride), the stride, and a step's arc.
	STRIDE = 6,
	TRIGGER_SHARE = 0.5,
	ARC = 1.6,
	-- Standing still, a foot this far off its rest spot steps home, so the body ends in the stance every clip starts in.
	SETTLE = 0.25,
	-- A step lasts half a stride at the body's speed, within these (seconds).
	STEP_MIN = 0.07,
	STEP_MAX = 0.3,
	-- The body's run is read smoothed over this long, and a jump further than this in one frame (a snap, a respawn)
	-- puts every foot down on its spot.
	VELOCITY_SMOOTHING = 0.15,
	TELEPORT = 8,
	-- The floor is looked for this far over and under a foot's new spot.
	PROBE_UP = 6,
	PROBE_DOWN = 14,
	-- The body rides its feet: this share of their mean height, pitched and rolled to them at most this far (radians).
	RIDE = 0.8,
	TILT_MAX = 0.35,
	-- A step landing dips the body this much (a share of the arc) and lets it back up.
	LAND_DIP = 0.12,
	LAND_SECONDS = 0.18,
	-- Under a clip: a blade follows the floor wholly at the flat floor's height and not at all this far over it, a
	-- body with this many legs' worth of blades down rides the floor wholly, the floor's height under a blade is
	-- eased over this long (a blade swung across a step's edge), and looked for again once the blade has moved this far.
	GROUND_REACH = 10,
	SUPPORT_LEGS = 4,
	FLOOR_SMOOTHING = 0.08,
	PROBE_MOVE = 0.05,
	-- A blade the clip has this near its place over the real floor is left to the clip: on a flat floor every one is
	-- (the stream's height is a step of 0.05 studs), and nothing is solved or written.
	NEAR = 0.02,
	-- A body carried through the air (Fly) lets the floor go, and takes it back once down, over this long (seconds).
	AIR_SECONDS = 0.15,
})

local SIDES = { "L", "R" }
-- The two groups: legs 1 and 3 of one side with 2 and 4 of the other.
local GROUP_OF = { L = { 1, 2, 1, 2 }, R = { 2, 1, 2, 1 } }
-- A leg's joints in TLeg.Joints, hip to blade.
local COXA, FEMUR, TIBIA, TARSUS = 1, 2, 3, 4
-- A blade's point from its `Tarsus` pivot at the rig's own size, legs 1 to 4 of the left side (the right's X is the
-- other way): measured off the rig's file (Assets/models/Bosses/Spider/Spider.blend), which had a bone there until
-- the rig was cut to 49 bones.
local TIP_AT = table.freeze({
	Vector3.new(-0.2611, -4.8664, 1.4072),
	Vector3.new(0.0851, -5.916, -0.1791),
	Vector3.new(0.0304, -6.7024, -0.7158),
	Vector3.new(-1.3267, -6.1151, 0.503),
})
-- The same points by the names the cut `Tip` bones had (`Tip1_L`), each with the bone it is a spot on.
local BLADE_POINTS: { [string]: { Bone: string, At: Vector3 } } = {}
for n, at in TIP_AT do
	BLADE_POINTS[`Tip{n}_L`] = { Bone = `Tarsus{n}_L`, At = at }
	BLADE_POINTS[`Tip{n}_R`] = { Bone = `Tarsus{n}_R`, At = Vector3.new(-at.X, at.Y, at.Z) }
end
-- Nowhere: a floor not looked for yet.
local UNPROBED = Vector3.new(math.huge, math.huge, math.huge)

type TLeg = {
	Joints: { Bone },
	-- What this module wrote on each joint last and the clips' pose under it, so a frame where no clip rewrote a
	-- joint is not corrected twice.
	Written: { CFrame },
	Poses: { CFrame },
	Group: number,
	IsFront: boolean,
	Side: number,
	-- Rest pivots and tip in Root's space, and the tip's spot on the floor under the body.
	C: Vector3,
	F: Vector3,
	K: Vector3,
	Tip: Vector3,
	Home: Vector3,
	-- Each joint's rest pivot from its parent's, and the tip's from the tarsus.
	CoxaAt: Vector3,
	FemurAt: Vector3,
	TibiaAt: Vector3,
	TarsusAt: Vector3,
	TipAt: Vector3,
	-- Where its blade is (world), how far it trails its spot (startSteps), and its step when in the air.
	Foot: Vector3,
	Trail: number,
	IsStepping: boolean,
	StepFrom: Vector3,
	StepAt: number,
	StepSeconds: number,
	StepFloor: number,
	-- Under a clip (readClip), this frame: the femur's and tibia's frames and the tip in the thorax's, the tip in
	-- Root's space as the clip has it over its flat floor, and how far the blade follows the real one (0 to 1).
	FemurFrame: CFrame,
	TibiaFrame: CFrame,
	TipLocal: Vector3,
	Flat: Vector3,
	Grip: number,
	-- The real floor's height over the flat one under the clip's tip: where it was looked for, what was found, and
	-- that eased in time.
	Probed: Vector3,
	Floor: number,
	Rise: number,
	-- The floor's height under the leg that the body rides this frame.
	Height: number,
}

export type TLegs = {
	Root: Bone,
	-- Root's frame with no Transform: the rig is never moved, so read once.
	RootRest: CFrame,
	Thorax: Bone,
	ThoraxRest: CFrame,
	Legs: { TLeg },
	Scale: number,
	-- The stance's length (front tips to rear) and width (side to side), what the body pitches and rolls over.
	Length: number,
	Width: number,
	Clock: number,
	Velocity: Vector3,
	LastRoot: Vector3?,
	IsPlanted: boolean,
	-- The group in the air (0: none), when a group last landed (the dip), which, and how many landings so far (the
	-- boss's footfalls count them).
	Stepping: number,
	LandedAt: number,
	LandedGroup: number,
	Landings: number,
	Weight: number,
	-- Carried through the air until then (Fly, on Clock), and how much of the floor the body has under a clip (0 to 1).
	AirUntil: number,
	Grounded: number,
	-- The thorax turn written last frame and the clip's pose under it, so a frame where no clip rewrote it is not
	-- turned twice.
	ThoraxWritten: CFrame?,
	ThoraxBase: CFrame?,
}

local probeParams = RaycastParams.new()
probeParams.FilterType = Enum.RaycastFilterType.Include
-- The arena the floor is probed in, found once (and again if it is replaced).
local probedArena: Instance? = nil

-- ============================== Maths ==============================

-- `v` turned `angle` radians about the unit `axis`, right-handed (Rodrigues).
local function turn(v: Vector3, axis: Vector3, angle: number): Vector3
	local c, s = math.cos(angle), math.sin(angle)
	return v * c + axis:Cross(v) * s + axis * (axis:Dot(v) * (1 - c))
end

-- The turn about `axis` as a CFrame (columns are the turned basis): no dependence on any constructor's handedness.
local function rotation(axis: Vector3, angle: number): CFrame
	return CFrame.fromMatrix(
		Vector3.zero,
		turn(Vector3.xAxis, axis, angle),
		turn(Vector3.yAxis, axis, angle),
		turn(Vector3.zAxis, axis, angle)
	)
end

-- The least turn taking direction `from` onto direction `to`.
local function align(from: Vector3, to: Vector3): CFrame
	local a, b = from.Unit, to.Unit
	local cross = a:Cross(b)
	local sine = cross.Magnitude
	if sine < 1e-6 then return CFrame.identity end
	return rotation(cross / sine, math.atan2(sine, a:Dot(b)))
end

-- The leg's (coxa, femur, tibia) Transforms that put its tip on `target` (Root's rest space, the thorax's deform taken
-- off).
local function solve(leg: TLeg, target: Vector3): (CFrame, CFrame, CFrame)
	local C, F, K, tip = leg.C, leg.F, leg.K, leg.Tip
	local yaw = math.atan2(target.X - C.X, target.Z - C.Z) - math.atan2(tip.X - C.X, tip.Z - C.Z)
	local coxa = rotation(Vector3.yAxis, yaw)
	local F1 = C + coxa:VectorToWorldSpace(F - C)
	local K1 = C + coxa:VectorToWorldSpace(K - C)
	local P1 = C + coxa:VectorToWorldSpace(tip - C)

	local u, v = F1 - K1, P1 - K1
	local cross = u:Cross(v)
	local sine = cross.Magnitude
	if sine < 1e-6 then return coxa, CFrame.identity, CFrame.identity end
	local normal = cross / sine
	local upper, lower = u.Magnitude, v.Magnitude
	local reach = math.clamp((target - F1).Magnitude, math.abs(upper - lower) + 1e-3, upper + lower - 1e-3)
	local was = math.atan2(sine, u:Dot(v))
	local bend = math.acos(math.clamp((upper * upper + lower * lower - reach * reach) / (2 * upper * lower), -1, 1))
	local knee = rotation(normal, bend - was)
	local P2 = K1 + knee:VectorToWorldSpace(v)
	local aim = align(P2 - F1, target - F1)

	-- Each bone's turn against its parent's: the femur's is aim after the coxa, the tibia's the knee after both.
	local femur = coxa:Inverse() * aim * coxa
	local tibia = coxa:Inverse() * knee * coxa
	return coxa, femur, tibia
end

-- The (femur, tibia) Transforms that take the leg's tip from where its clip has it (readClip) onto `goal` (the
-- thorax's frame) by the least change to the clip's pose: the knee opened or closed in the plane it is bent in, then
-- the whole leg turned at the femur. Solved from rest instead, a leg the clip has raised or twisted would lose its
-- pose for the walk's.
local function settle(leg: TLeg, goal: Vector3): (CFrame, CFrame)
	local femur, tibia = leg.Poses[FEMUR], leg.Poses[TIBIA]
	local femurFrame, tibiaFrame = leg.FemurFrame, leg.TibiaFrame
	local F, K, tip = femurFrame.Position, tibiaFrame.Position, leg.TipLocal
	local toGoal = goal - F
	local reach = toGoal.Magnitude
	if reach < 1e-3 then return femur, tibia end

	local u, v = F - K, tip - K
	local cross = u:Cross(v)
	local sine = cross.Magnitude
	local knee = CFrame.identity
	local bent = tip
	if sine > 1e-6 then
		local upper, lower = u.Magnitude, v.Magnitude
		reach = math.clamp(reach, math.abs(upper - lower) + 1e-3, upper + lower - 1e-3)
		local was = math.atan2(sine, u:Dot(v))
		local bend = math.acos(math.clamp((upper * upper + lower * lower - reach * reach) / (2 * upper * lower), -1, 1))
		knee = rotation(cross / sine, bend - was)
		bent = K + knee:VectorToWorldSpace(v)
	end
	local aim = align(bent - F, toGoal)

	-- Each turn is in the thorax's axes: taken into the joint's own, after the pose its clip gave it.
	local femurTurn, tibiaTurn = femurFrame.Rotation, tibiaFrame.Rotation
	return femur * (femurTurn:Inverse() * aim * femurTurn), tibia * (tibiaTurn:Inverse() * knee * tibiaTurn)
end

-- ============================== Rig ==============================

local function child(parent: Instance, name: string): Bone?
	local found = parent:FindFirstChild(name)
	return if found and found:IsA("Bone") then found else nil
end

-- A blade's point asked for by the name the rig's old `Tip` bones had (`Tip1_L`): the bone it is a spot on and
-- where from that bone's pivot, at the rig's own size (times the model's scale in the game). Nil for any other name.
function spiderLegs.BladePoint(name: string): (string?, Vector3?)
	local found = BLADE_POINTS[name]
	if not found then return nil, nil end
	return found.Bone, found.At
end

-- The legs of `model`, or nil when it is not a spider rig.
function spiderLegs.New(model: Model, mesh: BasePart, root: Bone): TLegs?
	local thorax = child(root, "Thorax")
	if not thorax then return nil end
	local thoraxAt = thorax.CFrame.Position
	local scale = model:GetScale()
	local legs: { TLeg } = {}
	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, side in SIDES do
		for n = 1, 4 do
			local coxa = child(thorax, `Coxa{n}_{side}`)
			local femur = coxa and child(coxa, `Femur{n}_{side}`)
			local tibia = femur and child(femur, `Tibia{n}_{side}`)
			local tarsus = tibia and child(tibia, `Tarsus{n}_{side}`)
			if not coxa or not femur or not tibia or not tarsus then return nil end
			local coxaAt, femurAt, tibiaAt = coxa.CFrame.Position, femur.CFrame.Position, tibia.CFrame.Position
			local tarsusAt, bladeAt = tarsus.CFrame.Position, BLADE_POINTS[`Tip{n}_{side}`].At * scale
			local C = thoraxAt + coxaAt
			local F = C + femurAt
			local K = F + tibiaAt
			local tipAt = K + tarsusAt + bladeAt
			minX, maxX = math.min(minX, tipAt.X), math.max(maxX, tipAt.X)
			minZ, maxZ = math.min(minZ, tipAt.Z), math.max(maxZ, tipAt.Z)
			table.insert(legs, {
				Joints = { coxa, femur, tibia, tarsus },
				Written = {},
				Poses = table.create(4, CFrame.identity),
				Group = GROUP_OF[side][n],
				IsFront = n <= 2,
				Side = if side == "L" then 1 else -1,
				C = C,
				F = F,
				K = K,
				Tip = tipAt,
				Home = Vector3.new(tipAt.X, 0, tipAt.Z),
				CoxaAt = coxaAt,
				FemurAt = femurAt,
				TibiaAt = tibiaAt,
				TarsusAt = tarsusAt,
				TipAt = bladeAt,
				Foot = Vector3.zero,
				Trail = 0,
				IsStepping = false,
				StepFrom = Vector3.zero,
				StepAt = 0,
				StepSeconds = 0,
				StepFloor = 0,
				FemurFrame = CFrame.identity,
				TibiaFrame = CFrame.identity,
				TipLocal = Vector3.zero,
				Flat = Vector3.zero,
				Grip = 0,
				Probed = UNPROBED,
				Floor = 0,
				Rise = 0,
				Height = 0,
			})
		end
	end

	return {
		Root = root,
		RootRest = mesh.CFrame * root.CFrame,
		Thorax = thorax,
		ThoraxRest = CFrame.new(thoraxAt),
		Legs = legs,
		Scale = scale,
		Length = math.max(maxZ - minZ, 1e-3),
		Width = math.max(maxX - minX, 1e-3),
		Clock = 0,
		Velocity = Vector3.zero,
		LastRoot = nil,
		IsPlanted = false,
		Stepping = 0,
		LandedAt = -math.huge,
		LandedGroup = 0,
		Landings = 0,
		Weight = 0,
		AirUntil = -math.huge,
		Grounded = 1,
		ThoraxWritten = nil,
		ThoraxBase = nil,
	}
end

-- The floor under (x, z) near height `y`, or `y` itself where there is none.
local function floorAt(rig: TLegs, x: number, y: number, z: number): number
	if not probedArena or not probedArena.Parent then
		probedArena = Workspace:FindFirstChild("Arena")
		if not probedArena then return y end
		probeParams.FilterDescendantsInstances = { probedArena }
	end
	local up = Tune.PROBE_UP * rig.Scale
	local hit = Workspace:Raycast(
		Vector3.new(x, y + up, z),
		Vector3.new(0, -(up + Tune.PROBE_DOWN * rig.Scale), 0),
		probeParams
	)
	return if hit then hit.Position.Y else y
end

-- Where a leg's blade wants to be: its rest spot under the body, led by the body's run.
local function spotOf(rig: TLegs, leg: TLeg, body: CFrame, lead: number): Vector3
	local velocity = rig.Velocity
	return body:PointToWorldSpace(leg.Home) + Vector3.new(velocity.X, 0, velocity.Z) * lead
end

local function plantAll(rig: TLegs, body: CFrame)
	for _, leg in rig.Legs do
		local spot = spotOf(rig, leg, body, 0)
		leg.Foot = Vector3.new(spot.X, floorAt(rig, spot.X, body.Position.Y, spot.Z), spot.Z)
		leg.IsStepping = false
	end
	rig.Stepping = 0
	rig.IsPlanted = true
end

-- Lifts the group whose feet trail their spots the most, when any is past its trigger; standing still, any foot off
-- its rest spot steps home.
local function startSteps(rig: TLegs, body: CFrame, speed: number)
	if rig.Stepping ~= 0 then return end
	local scale = rig.Scale
	local stride = Tune.STRIDE * scale
	local isStill = speed < 0.5 * scale
	local stepSeconds = math.clamp(stride * 0.5 / math.max(speed, 1e-3), Tune.STEP_MIN, Tune.STEP_MAX)
	local lead = if isStill then 0 else stepSeconds
	local trigger = if isStill then Tune.SETTLE * scale else stride * Tune.TRIGGER_SHARE
	local worstOne, worstTwo = 0, 0
	for _, leg in rig.Legs do
		local spot = spotOf(rig, leg, body, lead)
		local trail = Vector3.new(leg.Foot.X - spot.X, 0, leg.Foot.Z - spot.Z).Magnitude
		leg.Trail = trail
		if leg.Group == 1 then
			worstOne = math.max(worstOne, trail)
		else
			worstTwo = math.max(worstTwo, trail)
		end
	end
	local group = if worstOne >= worstTwo then 1 else 2
	if math.max(worstOne, worstTwo) < trigger then return end

	rig.Stepping = group
	for _, leg in rig.Legs do
		if leg.Group ~= group or leg.Trail < trigger * 0.3 then continue end
		local spot = spotOf(rig, leg, body, lead)
		leg.IsStepping = true
		leg.StepFrom = leg.Foot
		leg.StepAt = rig.Clock
		leg.StepSeconds = stepSeconds
		leg.StepFloor = floorAt(rig, spot.X, body.Position.Y, spot.Z)
	end
end

-- Each foot in the air moved along its arc to its spot (which moves with the body), and put down at the end.
local function moveFeet(rig: TLegs, body: CFrame)
	local arc = Tune.ARC * rig.Scale
	local stillStepping = false
	for _, leg in rig.Legs do
		if not leg.IsStepping then continue end
		local u = math.min((rig.Clock - leg.StepAt) / leg.StepSeconds, 1)
		local left = leg.StepSeconds * (1 - u)
		local spot = spotOf(rig, leg, body, left)
		local landing = Vector3.new(spot.X, leg.StepFloor, spot.Z)
		local eased = u * u * (3 - 2 * u)
		leg.Foot = leg.StepFrom:Lerp(landing, eased) + Vector3.new(0, arc * math.sin(math.pi * u), 0)
		if u >= 1 then
			leg.IsStepping = false
			leg.Foot = landing
		else
			stillStepping = true
		end
	end

	if rig.Stepping ~= 0 and not stillStepping then
		rig.LandedGroup = rig.Stepping
		rig.Landings += 1
		rig.Stepping = 0
		rig.LandedAt = rig.Clock
	end
end

-- A leg joint's pose from its clips this frame: not this module's own write of the last, on a frame no clip rewrote it.
local function poseOf(leg: TLeg, joint: number): CFrame
	local current = leg.Joints[joint].Transform
	if current == leg.Written[joint] then return leg.Poses[joint] end
	-- Forgotten once a clip has written over it: a joint left alone since is not taken for this module's old write.
	leg.Written[joint] = nil
	leg.Poses[joint] = current
	return current
end

local function write(leg: TLeg, joint: number, pose: CFrame)
	leg.Written[joint] = pose
	leg.Joints[joint].Transform = pose
end

-- Under a clip: where it has each leg (`clipFrame`: the thorax's frame in Root's space as the clip poses it), how
-- far each blade follows the floor, and the floor's height under it. Returns how much of the floor the body rides
-- (0: every blade in the air, or the body carried through it).
local function readClip(rig: TLegs, rootWorld: CFrame, clipFrame: CFrame, dt: number): number
	local reach = Tune.GROUND_REACH * rig.Scale
	local probeMove = Tune.PROBE_MOVE * rig.Scale
	local grounded = rig.Grounded
	-- In the air the floor is not looked for: a body leaving it would hold its blades down on it as it rose.
	local ease = if dt > 0 and rig.Clock >= rig.AirUntil then 1 - math.exp(-dt / Tune.FLOOR_SMOOTHING) else 0
	local down = 0
	for _, leg in rig.Legs do
		local femurFrame = (poseOf(leg, COXA) + leg.CoxaAt) * (poseOf(leg, FEMUR) + leg.FemurAt)
		local tibiaFrame = femurFrame * (poseOf(leg, TIBIA) + leg.TibiaAt)
		local tarsusFrame = tibiaFrame * (poseOf(leg, TARSUS) + leg.TarsusAt)
		local tip = tarsusFrame * leg.TipAt
		local flat = clipFrame * tip
		leg.FemurFrame = femurFrame
		leg.TibiaFrame = tibiaFrame
		leg.TipLocal = tip
		leg.Flat = flat

		local share = math.clamp(flat.Y / reach, 0, 1)
		local low = 1 - share * share * (3 - 2 * share)
		down += low
		leg.Grip = low * grounded
		if ease <= 0 or leg.Grip <= 0 then continue end
		local under = rootWorld * Vector3.new(flat.X, 0, flat.Z)
		if (under - leg.Probed).Magnitude > probeMove then
			leg.Probed = under
			leg.Floor = floorAt(rig, under.X, under.Y, under.Z) - under.Y
		end
		leg.Rise += (leg.Floor - leg.Rise) * ease
	end

	return grounded * math.min(down / Tune.SUPPORT_LEGS, 1)
end

-- The thorax raised, pitched and rolled to the floor under its legs (TLeg.Height) by `share` of it, and dipped as a
-- group lands by `walk`: in Root's axes about its pivot. Sums over the eight legs, each half of them on one side of
-- the pitch or the roll.
local function ride(rig: TLegs, share: number, walk: number): CFrame
	local front, rear, left, right = 0, 0, 0, 0
	for _, leg in rig.Legs do
		local height = leg.Height
		if leg.IsFront then
			front += height
		else
			rear += height
		end
		if leg.Side > 0 then
			left += height
		else
			right += height
		end
	end

	local half = #rig.Legs / 2
	local rise = Tune.RIDE * (front + rear) / (2 * half)
	local pitch = math.clamp(-math.atan2((front - rear) / half, rig.Length * 0.6), -Tune.TILT_MAX, Tune.TILT_MAX)
	local roll = math.clamp(math.atan2((left - right) / half, rig.Width), -Tune.TILT_MAX, Tune.TILT_MAX)
	local since = (rig.Clock - rig.LandedAt) / Tune.LAND_SECONDS
	local dip = if since < 1 then -Tune.LAND_DIP * Tune.ARC * rig.Scale * math.sin(math.pi * since) else 0
	return CFrame.new(0, rise * share + dip * walk, 0) * CFrame.Angles(pitch * share, 0, roll * share)
end

-- Walking: every leg solved onto its foot. `deform`: Root's rest space into the world through the thorax's pose, so
-- the legs follow it.
local function walkLegs(rig: TLegs, deform: CFrame)
	for _, leg in rig.Legs do
		local coxa, femur, tibia = solve(leg, deform:PointToObjectSpace(leg.Foot))
		local joints = leg.Joints
		joints[COXA].Transform = coxa
		joints[FEMUR].Transform = femur
		joints[TIBIA].Transform = tibia
		joints[TARSUS].Transform = CFrame.identity
		-- No clip's pose was read under these (four reads a leg, every frame of the walk), so they are not kept as
		-- writes over one: the Idle rewrites every joint before a clip's first frame reads them.
		table.clear(leg.Written)
	end
end

-- A leg's (femur, tibia) under a clip (after readClip), and whether they are other than the clip's: a blade in the
-- air is the clip's, carried by the ridden body; one near the floor is taken to the clip's own height over the real
-- floor. `frame`: the ridden thorax's frame in Root's space.
local function floored(leg: TLeg, frame: CFrame): (CFrame, CFrame, boolean)
	local grip = leg.Grip
	if grip > 0 then
		local tip = leg.TipLocal
		local goal = tip:Lerp(frame:PointToObjectSpace(leg.Flat + Vector3.new(0, leg.Rise, 0)), grip)
		if (goal - tip).Magnitude > Tune.NEAR then
			local femur, tibia = settle(leg, goal)
			return femur, tibia, true
		end
	end

	return leg.Poses[FEMUR], leg.Poses[TIBIA], false
end

-- Under a clip: each leg the clip's, its blade kept on the floor.
local function floorLegs(rig: TLegs, frame: CFrame)
	for _, leg in rig.Legs do
		local femur, tibia, isMoved = floored(leg, frame)
		if not isMoved then continue end
		write(leg, FEMUR, femur)
		write(leg, TIBIA, tibia)
	end
end

-- Between the two (a hand-over): each joint `weight` of the way from the clip's leg on the floor to the walk's.
local function blendLegs(rig: TLegs, frame: CFrame, deform: CFrame, weight: number)
	for _, leg in rig.Legs do
		local femur, tibia = floored(leg, frame)
		local coxa, walkFemur, walkTibia = solve(leg, deform:PointToObjectSpace(leg.Foot))
		local poses = leg.Poses
		write(leg, COXA, poses[COXA]:Lerp(coxa, weight))
		write(leg, FEMUR, femur:Lerp(walkFemur, weight))
		write(leg, TIBIA, tibia:Lerp(walkTibia, weight))
		write(leg, TARSUS, poses[TARSUS]:Lerp(CFrame.identity, weight))
	end
end

-- The body is carried through the air for the next `seconds` (a leap): its clip is shown as it is, with no floor
-- under it, until it is down.
function spiderLegs.Fly(rig: TLegs, seconds: number)
	rig.AirUntil = rig.Clock + seconds
end

-- One frame. `dt`: the body's clip time this frame (0 holds the feet where they are); `weight`: 1 to stand and walk
-- the legs here, 0 to leave them to the clips (kept on the floor the body stands on), eased between by the caller.
function spiderLegs.Step(rig: TLegs, dt: number, weight: number)
	local isTakingOver = weight > 0 and rig.Weight <= 0
	rig.Weight = weight
	local rootWorld = rig.RootRest * rig.Root.Transform
	local at = rootWorld.Position
	local last = rig.LastRoot
	rig.LastRoot = at
	rig.Clock += dt

	-- Taking the legs back from a clip, every foot is put down in the stance the clip ended in, where the body is now:
	-- the body may have been moved under a clip (an intro's stage given back to the server's spot, a turn onto an aim),
	-- and feet left where they were stepped home in turn as the clip handed over.
	if isTakingOver then
		plantAll(rig, rootWorld)
		rig.Velocity = Vector3.zero
	elseif not rig.IsPlanted or (last and (at - last).Magnitude > Tune.TELEPORT * rig.Scale) then
		plantAll(rig, rootWorld)
	end
	if dt > 0 and last then
		local blend = 1 - math.exp(-dt / Tune.VELOCITY_SMOOTHING)
		rig.Velocity += ((at - last) / dt - rig.Velocity) * blend
	end
	local speed = Vector3.new(rig.Velocity.X, 0, rig.Velocity.Z).Magnitude
	-- No steps under a clip: every foot is put down again as the legs are taken back.
	if dt > 0 and weight > 0 then
		startSteps(rig, rootWorld, speed)
		moveFeet(rig, rootWorld)
	end
	local landing = if rig.Clock < rig.AirUntil then -dt else dt
	rig.Grounded = math.clamp(rig.Grounded + landing / Tune.AIR_SECONDS, 0, 1)

	-- The thorax's pose from its clips (or what was under last frame's write, when no clip rewrote it).
	local thorax = rig.Thorax
	local current = thorax.Transform
	local base = if current == rig.ThoraxWritten then rig.ThoraxBase or current else current
	local rest = rig.ThoraxRest

	-- The floor under each leg: under its planted foot walking, under the clip's tip under a clip. Walking, the
	-- clip's side is kept on the walk's, so a clip starts from the floor the body stands on.
	local support = if weight < 1 then readClip(rig, rootWorld, rest * base, dt) else 1
	for _, leg in rig.Legs do
		local planted = rootWorld:PointToObjectSpace(leg.Foot).Y
		if leg.IsStepping then planted = math.min(planted, 0) end
		if weight >= 1 then leg.Rise = planted end
		leg.Height = leg.Rise + (planted - leg.Rise) * weight
	end

	-- The ride on top, whoever has the legs: a body level over a slope would hang its blades in the air or the floor.
	local ridden = ride(rig, support + (1 - support) * weight, weight) * base
	rig.ThoraxBase = base
	rig.ThoraxWritten = ridden
	thorax.Transform = ridden

	local frame = rest * ridden
	if weight <= 0 then
		floorLegs(rig, frame)
	elseif weight >= 1 then
		walkLegs(rig, rootWorld * frame * rest:Inverse())
	else
		blendLegs(rig, frame, rootWorld * frame * rest:Inverse(), weight)
	end
end

-- Where each leg of group `group` has its blade now (world), for its footfalls.
function spiderLegs.FeetOf(rig: TLegs, group: number, into: { Vector3 }): { Vector3 }
	table.clear(into)
	for _, leg in rig.Legs do
		if leg.Group == group then table.insert(into, leg.Foot) end
	end

	return into
end

-- The rig let go to its clips for good (out of the animated set): every foot put down again when it comes back.
function spiderLegs.Release(rig: TLegs)
	rig.IsPlanted = false
	rig.LastRoot = nil
	rig.ThoraxWritten = nil
	rig.ThoraxBase = nil
end

return spiderLegs
