-- The Pocket Spider's six legs: where a foot can stand on the player (torso, arms, the back of the head), a planted foot that
-- goes with what it stands on, a step, and the two bones that reach it (plant() of Assets/models/CosmeticBoxes/AnimalBox/src/PocketSpider.py).
-- Everything is in the TORSO's space: a standing body with its feet at y = 0, in studs, its front -Z, its right +X.
local Rig = require(script.Parent.Parent.Rig)

local legs = {}

local NAMES = { "Leg_L1", "Leg_L2", "Leg_L3", "Leg_R1", "Leg_R2", "Leg_R3" }
-- The two tripods that take turns.
local TRIPOD = { 1, 2, 1, 2, 1, 2 }
-- What it can stand on: the middle and half size of each box, then the head (a round one, by its radius).
local BOXES = {
	{ Name = "Torso", Rest = CFrame.new(0, 3, 0), Half = Vector3.new(1, 1, 0.5) },
	{ Name = "Left Arm", Rest = CFrame.new(-1.5, 3, 0), Half = Vector3.new(0.5, 1, 0.5) },
	{ Name = "Right Arm", Rest = CFrame.new(1.5, 3, 0), Half = Vector3.new(0.5, 1, 0.5) },
}
local HEAD = 4
local HEAD_RADIUS, HEAD_LOW, HEAD_HIGH = 0.6, 3.95, 5.1
local HEAD_REST = CFrame.new(0, 4.5, 0)
-- A step: how high it lifts, how long it takes standing and at a dash.
local LIFT, SLOW, QUICK = 0.24, 0.13, 0.075
-- How far a foot may be from where it wants to stand before its tripod steps.
local LOOSE = 0.13
-- How far a leg may swing from its own way out of the chest, and how far under its hip its ankle may hang: past either it goes
-- through the body or dangles, so there the foot lets go of what it stands on.
local SWING, HANG = math.rad(46), 0.4
-- Nor in front of its face or under its abdomen: from dead ahead, at least and at most.
local FACE, TAIL = math.rad(26), math.rad(136)

export type TLeg = {
	Name: string,
	Bones: { string },
	Group: number,
	-- The joint on the chest, from the body's own hub; its sole, ankle and two bones as built.
	Hold: CFrame,
	-- How it stands under the hub on this shoulder: the leg by the player's neck swings out of its way.
	Home: CFrame,
	Turn: number,
	-- Home's turn past the hold's, to its right.
	Yaw: number,
	Reach: number,
	Sole: Vector3,
	Ankle: Vector3,
	Thigh: Vector3,
	Shin: Vector3,
	-- The frames those two are built in, undone.
	ThighBack: CFrame,
	ShinBack: CFrame,
	Out: Vector3,
	-- What it stands on, and the sole there, in that limb's own space (its rotation: how the leg stood).
	Limb: number,
	Stand: CFrame,
	-- The sole now, and where a step began (torso space).
	At: CFrame,
	From: CFrame,
	Step: number,
	Takes: number,
	-- Held in the air by an act: where, from the hub, and how strongly.
	Free: boolean,
	-- Raised: its knee goes out and the mitten over it (a wave); else it hangs from its knee.
	Raised: boolean,
	Want: Vector3,
	Held: number,
}

local function basis(x: Vector3, z: Vector3): CFrame
	return CFrame.fromMatrix(Vector3.zero, x, z:Cross(x), z)
end

function legs.New(rig: any, hub: Vector3): { TLeg }
	local made = {}
	for index, name in NAMES do
		local joint = rig.Joints[name]
		local function vector(told: { number }): Vector3
			return Vector3.new(told[1], told[2], told[3])
		end
		local at, knee, ankle = vector(joint.At), vector(joint.Bones[2]), vector(joint.Bones[3])
		local side = if index <= 3 then -1 else 1
		local across = knee:Cross(ankle - knee).Unit
		made[index] = {
			Name = name,
			Bones = { `{name}.1`, `{name}.2`, `{name}.3` },
			Group = TRIPOD[index],
			Hold = CFrame.new(at - hub) * CFrame.Angles(0, math.rad(joint.Turn[2]), 0),
			Home = CFrame.identity,
			Turn = math.rad(joint.Turn[2]),
			Yaw = 0,
			Reach = (knee.Magnitude + (ankle - knee).Magnitude) * 0.94,
			Sole = ankle + Vector3.new(-side * 0.0125, -0.2, -0.0125 * (2 - (index - 1) % 3 - 1)),
			Ankle = ankle,
			Thigh = knee,
			Shin = ankle - knee,
			ThighBack = basis(knee.Unit, across):Inverse(),
			ShinBack = basis((ankle - knee).Unit, across):Inverse(),
			Out = Vector3.new(side, 0, 0),
			Limb = 1,
			Stand = CFrame.identity,
			At = CFrame.identity,
			From = CFrame.identity,
			Step = 1,
			Takes = SLOW,
			Free = false,
			Raised = false,
			Want = Vector3.zero,
			Held = 0,
		}
	end
	return made
end

-- Which shoulder it is on: 1 the left one (as it is built), -1 the right.
function legs.Side(all: { TLeg }, side: number)
	local k = (side + 1) / 2
	for index, leg in all do
		local twin = all[if index <= 3 then index + 3 else index - 3]
		local turn = leg.Turn * k - twin.Turn * (1 - k)
		leg.Home = CFrame.new(leg.Hold.Position) * CFrame.Angles(0, turn, 0)
		leg.Yaw = leg.Turn - turn
	end
end

-- Each limb's place in the torso's space, into `into`.
function legs.Limbs(into: { CFrame }, limbs: { [string]: CFrame }): CFrame
	local torso = limbs.Torso * BOXES[1].Rest:Inverse()
	local back = torso:Inverse()
	for index, box in BOXES do
		into[index] = back * limbs[box.Name]
	end
	into[HEAD] = back * limbs.Head * HEAD_REST:Inverse()
	return torso
end

-- The first thing met from `from` along `way` (one stud long) within `reach`: which limb, how far, and the way its side looks.
local function meets(places: { CFrame }, from: Vector3, way: Vector3, reach: number): (number, number, Vector3)
	local best, limb, normal = reach, 0, Vector3.yAxis
	for index, box in BOXES do
		local place = places[index]
		local p, d, half = place:PointToObjectSpace(from), place:VectorToObjectSpace(way), box.Half
		local enter, leave, side = -math.huge, math.huge, Vector3.yAxis
		local px, py, pz = p.X, p.Y, p.Z
		local dx = if math.abs(d.X) < 1e-5 then 1e-5 else d.X
		local dy = if math.abs(d.Y) < 1e-5 then 1e-5 else d.Y
		local dz = if math.abs(d.Z) < 1e-5 then 1e-5 else d.Z
		local a, b = (-half.X - px) / dx, (half.X - px) / dx
		enter, leave, side = math.min(a, b), math.max(a, b), Vector3.new(-math.sign(dx), 0, 0)
		a, b = (-half.Y - py) / dy, (half.Y - py) / dy
		if math.min(a, b) > enter then
			enter, side = math.min(a, b), Vector3.new(0, -math.sign(dy), 0)
		end
		leave = math.min(leave, math.max(a, b))
		a, b = (-half.Z - pz) / dz, (half.Z - pz) / dz
		if math.min(a, b) > enter then
			enter, side = math.min(a, b), Vector3.new(0, 0, -math.sign(dz))
		end
		leave = math.min(leave, math.max(a, b))
		if enter <= leave and enter > 0 and enter < best then
			best, limb, normal = enter, index, place:VectorToWorldSpace(side)
		end
	end
	local p, d = places[HEAD]:PointToObjectSpace(from), places[HEAD]:VectorToObjectSpace(way)
	local a = d.X * d.X + d.Z * d.Z
	if a > 1e-4 then
		local b, c = p.X * d.X + p.Z * d.Z, p.X * p.X + p.Z * p.Z - HEAD_RADIUS * HEAD_RADIUS
		local under = b * b - a * c
		if under > 0 then
			local t = (-b - math.sqrt(under)) / a
			local y = p.Y + d.Y * t
			if t > 0 and t < best and y > HEAD_LOW and y < HEAD_HIGH then
				best, limb = t, HEAD
				normal = places[HEAD]:VectorToWorldSpace(Vector3.new(p.X + d.X * t, 0, p.Z + d.Z * t).Unit)
			end
		end
	end
	return limb, best, normal
end

-- Where a leg would stand under a body: the limb and the sole there. What hangs over an edge is drawn in until it stands.
local function home(leg: TLeg, body: CFrame, places: { CFrame }, lead: Vector3): (number, CFrame)
	local up = body.UpVector
	local sole = leg.Home * leg.Sole
	local flat = Vector3.new(sole.X, 0, sole.Z)
	for try = 0, 4 do
		local over = body * (flat * (1 - 0.13 * try)) + lead + up * 0.32
		local limb, far, normal = meets(places, over, -up, 1.25)
		local at = over - up * far
		-- Within its reach: an arm swung away under it is no ground.
		-- On the shoulder it stands on an arm's top alone: its front and back turn to walls as it swings.
		local firm = limb == 1 or limb == HEAD or up.Y < 0.8
		if not firm and limb > 0 then firm = normal:Dot(places[limb].UpVector) > 0.9 end
		if limb > 0 and firm and normal:Dot(up) > 0.25 and (at - body * leg.Home.Position).Magnitude < leg.Reach then
			-- It stands flat on what is there, turned as the leg is.
			local whole = body.Rotation * leg.Home.Rotation
			local tilt = CFrame.identity
			local axis = up:Cross(normal)
			if axis.Magnitude > 1e-3 then
				tilt = CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(up:Dot(normal), -1, 1)))
			end
			return limb, CFrame.new(at) * tilt * whole
		end
	end
	return 1, CFrame.new(body * (sole * Vector3.new(0.62, 0.8, 0.62))) * body.Rotation * leg.Home.Rotation
end

-- All six put down at once under a body, with no step.
function legs.Plant(all: { TLeg }, body: CFrame, places: { CFrame })
	for _, leg in all do
		local limb, at = home(leg, body, places, Vector3.zero)
		leg.Limb, leg.Stand, leg.At, leg.Step, leg.Free, leg.Held =
			limb, places[limb]:ToObjectSpace(at), at, 1, false, 0
	end
end

-- Whether a planted foot is at the end of what its leg can do.
local function strained(leg: TLeg, body: CFrame): boolean
	-- Back on the shoulder, a foot still on a wall (the back, an arm's side) hangs through what it stands on.
	if leg.Limb ~= HEAD and body.UpVector.Y > 0.8 and leg.At.UpVector.Y < 0.7 then return true end
	local to = body:PointToObjectSpace(leg.At.Position) - leg.Home.Position
	if to.Magnitude > leg.Reach or to.Y < -HANG - 0.17 then return true end
	local out = leg.Home.Rotation * leg.Sole
	if math.abs(math.atan2(to.X, -to.Z)) > TAIL - 0.05 then return true end
	return math.abs((math.atan2(to.X, -to.Z) - math.atan2(out.X, -out.Z) + math.pi) % (2 * math.pi) - math.pi)
		> SWING * 0.8
end

-- One frame. `velocity`: how the body goes, in its torso's space; `spin`: how it turns (radians a second); `ride`: how hard its player runs (0 to 1): on a swinging arm it
-- holds on and rides, and does not step after every swing. Returns whether a tripod set off now.
function legs.Move(
	all: { TLeg },
	body: CFrame,
	places: { CFrame },
	velocity: Vector3,
	spin: number,
	ride: number,
	dt: number
): boolean
	local quick = math.clamp(math.max(velocity.Magnitude / 3, math.abs(spin) / 5), 0, 1)
	local takes = SLOW + (QUICK - SLOW) * quick
	local lead = velocity * takes * 0.9
	-- It steps to where it will be, turn and all.
	local next = body * CFrame.Angles(0, math.clamp(spin * takes * 0.8, -0.6, 0.6), 0)
	local loose = LOOSE + 0.24 * ride * (1 - quick)
	-- Whose turn it is: a tripod steps only while the other stands.
	local busy1, busy2, worst1, worst2 = false, false, 0, 0
	for _, leg in all do
		if leg.Free then continue end
		if leg.Step < 1 then
			if leg.Group == 1 then
				busy1 = true
			else
				busy2 = true
			end
			continue
		end
		leg.At = places[leg.Limb] * leg.Stand
		local wants = body * (leg.Home * leg.Sole) + lead * 0.5
		local off = wants - leg.At.Position
		-- Up and down it only minds a foot that has gone well under its place (an arm that swung away).
		local deep = off:Dot(body.UpVector)
		off -= body.UpVector * (deep - math.sign(deep) * math.max(math.abs(deep) - 0.24, 0))
		-- Stretched to its end it lets go at once.
		if strained(leg, body) and off.Magnitude > 0.02 then off = off.Unit * 9 end
		if leg.Group == 1 then
			worst1 = math.max(worst1, off.Magnitude)
		else
			worst2 = math.max(worst2, off.Magnitude)
		end
	end
	local goes = 0
	if not busy1 and not busy2 and math.max(worst1, worst2) > loose * 1.4 then
		goes = if worst1 >= worst2 then 1 else 2
	end
	local setOff = false
	for _, leg in all do
		-- A foot at the end of its leg does not wait for its tripod: it would be dragged.
		local must = not leg.Free and leg.Step >= 1 and strained(leg, body)
		if must or (not leg.Free and leg.Step >= 1 and goes == leg.Group) then
			local limb, at = home(leg, next, places, lead)
			local far = (at.Position - leg.At.Position).Magnitude
			if far > (if must then 0.05 else loose * 0.5) then
				leg.From, leg.Limb, leg.Stand = leg.At, limb, places[limb]:ToObjectSpace(at)
				leg.Step, leg.Takes, setOff = 0, takes, true
			end
		end
		if leg.Step < 1 then
			leg.Step = math.min(1, leg.Step + dt / leg.Takes)
			local k = leg.Step
			local eased = k * k * (3 - 2 * k)
			local down = places[leg.Limb] * leg.Stand
			local lift = LIFT * math.min(1, 0.45 + (down.Position - leg.From.Position).Magnitude)
			leg.At = leg.From:Lerp(down, eased) + body.UpVector * lift * 4 * k * (1 - k)
		end
	end
	return setOff
end

-- One foot picked up and put down again a little aside: all that moves in a long still look.
function legs.Shift(leg: TLeg, body: CFrame, places: { CFrame }, aside: Vector3)
	if leg.Free or leg.Step < 1 then return end
	local limb, at = home(leg, body, places, aside)
	leg.From, leg.Limb, leg.Stand = leg.At, limb, places[limb]:ToObjectSpace(at)
	leg.Step, leg.Takes = 0, SLOW
end

-- A leg lifted off to a place from the hub (its ankle), `raised` over its knee or hanging from it; Down sets it on its way back to the ground.
function legs.Lift(leg: TLeg, want: Vector3, raised: boolean)
	if not leg.Free then
		leg.At *= CFrame.new(leg.Ankle - leg.Sole)
	end
	leg.Free, leg.Want, leg.Raised, leg.Step = true, want, raised, 1
end

function legs.Down(leg: TLeg, body: CFrame, places: { CFrame }, takes: number)
	if not leg.Free then return end
	leg.At *= CFrame.new(leg.Sole - leg.Ankle)
	local limb, at = home(leg, body, places, Vector3.zero)
	leg.Free, leg.From, leg.Limb, leg.Stand = false, leg.At, limb, places[limb]:ToObjectSpace(at)
	leg.Step, leg.Takes = 0, takes
end

-- The bones of every leg, from where its sole is.
function legs.Reach(all: { TLeg }, rig: any, body: CFrame, dt: number, rate: number)
	local follow = 1 - math.exp(-dt * rate)
	for _, leg in all do
		local hold = body * leg.Hold
		leg.Held += ((if leg.Free and leg.Raised then 1 else 0) - leg.Held) * (1 - math.exp(-dt * 24))
		if leg.Free then
			-- In the air the mitten goes with its shin.
			local goal = CFrame.new(body * leg.Want)
				* hold.Rotation
				* CFrame.Angles(if leg.Raised then 0.5 else -0.35, 0, 0)
			-- A raised foot goes round the player's head.
			local wide = math.sqrt(goal.X * goal.X + goal.Z * goal.Z)
			if wide < 0.78 and wide > 0.01 then
				goal += Vector3.new(goal.X, 0, goal.Z) * (0.78 / wide - 1)
			end
			leg.At = leg.At:Lerp(goal, follow)
		end
		local foot = leg.At
		local ankle = hold:PointToObjectSpace(foot * (leg.Ankle - leg.Sole))
		if leg.Free then
			ankle = hold:PointToObjectSpace(foot.Position)
		else
			local x, z = ankle.X, ankle.Z
			local wide = math.max(math.sqrt(x * x + z * z), 0.26)
			local out = math.atan2(leg.Ankle.X, -leg.Ankle.Z) + leg.Yaw
			local off = (math.atan2(x, -z) - out + math.pi) % (2 * math.pi) - math.pi
			local way = out + math.clamp(off, -SWING, SWING)
			-- (The hold's own turn, to its left, is part of where that is.)
			local ahead = (way - leg.Turn) * leg.Out.X
			way = math.clamp(ahead, FACE, TAIL) * leg.Out.X + leg.Turn
			ankle = Vector3.new(math.sin(way) * wide, math.max(ankle.Y, -HANG), -math.cos(way) * wide)
		end
		local a, b = leg.Thigh.Magnitude, leg.Shin.Magnitude
		local far = math.clamp(ankle.Magnitude, math.abs(a - b) + 0.02, a + b - 0.02)
		local way = if ankle.Magnitude > 1e-4 then ankle.Unit else -Vector3.yAxis
		-- The knee is over the line between, and out to its own side when the leg is up.
		local pole = Vector3.yAxis:Lerp((leg.Out - Vector3.yAxis * 0.35).Unit, leg.Held)
		pole -= way * pole:Dot(way)
		pole = if pole.Magnitude > 1e-3 then pole.Unit else Vector3.yAxis
		local along = (a * a - b * b + far * far) / (2 * far)
		local thigh = way * along + pole * math.sqrt(math.max(a * a - along * along, 0))
		local shin = way * far - thigh
		local new = thigh:Cross(shin).Unit
		local first = basis(thigh.Unit, new) * leg.ThighBack
		local second = basis(shin.Unit, new) * leg.ShinBack
		Rig.Set(rig, leg.Bones[1], first)
		Rig.Set(rig, leg.Bones[2], first:Inverse() * second)
		local flat = second:Inverse() * (hold.Rotation:Inverse() * foot.Rotation)
		Rig.Set(rig, leg.Bones[3], flat)
	end
end

return legs
