--!native
-- Where the dragon's four feet stand and how each goes to its next place: planted in the world, a clock each, set down where the
-- body will be over it. Floor places are (x, y) of the kit's space (the game's X and -Z), heights the world's.
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local Tune = require(script.Parent.Tune)

local along, between, smooth, softly, wrap = Maths.Along, Maths.Between, Maths.Smooth, Maths.Softly, Maths.Wrap
local HEADS, BONE, IX, BASE = Rest.HEADS, Pose.BONE, Pose.IX, Rest.BASE
local GAITS = Tune.GAITS

-- How a foot goes over the floor, how its claws hang, by the share of its way.
local QUICK = Maths.Curve({ { 0, 0, 0 }, { 0.42, 0.52 }, { 1, 1, 0 } })
local SWING = Maths.Curve({ { 0, 0, 0 }, { 0.48, 0.5 }, { 1, 1, 0 } })
local CLAWS = Maths.Curve({ { 0, 0 }, { 0.34, -36 }, { 0.78, 14 }, { 1, 0 } })

export type TFoot = {
	Index: number,
	IsHand: boolean,
	-- -1 its left, 1 its right; its first channel in a row.
	Side: number,
	At: number,
	Twin: TFoot,
	-- The one of its own side in the other pair.
	Mate: TFoot,
	X: number,
	Y: number,
	Yaw: number,
	-- The floor's height under it.
	Floor: number,
	IsUp: boolean,
	-- The share of its way through the air; the share of a round it has stood.
	Way: number,
	Clock: number,
	Lift: number,
	Pitch: number,
	Toes: number,
	PitchFrom: number,
	-- Where it left from and where it is to land (HasGoal: it has one).
	FromX: number,
	FromY: number,
	FromYaw: number,
	FromFloor: number,
	HasGoal: boolean,
	GoalX: number,
	GoalY: number,
	GoalYaw: number,
	GoalFloor: number,
	AsideX: number,
	AsideY: number,
	High: number,
	-- When it let go of the floor at a take off (nil: it has not), from where it hung and how fast it went.
	Gone: number?,
	Hang: { number },
	HangSpeed: { number },
	-- How near its leg is to straight, now and .15 s on; how fast that goes.
	Taut: number,
	Soon: number,
	Goes: number,
	HasRoot: boolean,
	RootX: number,
	RootY: number,
	RootZ: number,
	Spare: number,
	Block: number,
	Hold: number,
	Quick: number,
	-- Its place at rest, written outward.
	HomeX: number,
	HomeY: number,
}

local Feet = { SWING = SWING, QUICK = QUICK, CLAWS = CLAWS }

local function head(name: string, axis: number): number
	return HEADS[(BONE[name] - 1) * 3 + axis]
end

local HAND_Z, TOES_Z = head("Hand_L", 3), head("Toes_L", 3)
Feet.HAND_Z, Feet.TOES_Z = HAND_Z, TOES_Z
local HEEL = head("Toes_L", 2) - head("Foot_L", 2)
local FOOT_Z = head("Foot_L", 3)
local ARM_ROOT = { head("UpperArm_L", 1), head("UpperArm_L", 2), head("UpperArm_L", 3) }
local LEG_ROOT = { head("Thigh_L", 1), head("Thigh_L", 2), head("Thigh_L", 3) }
local REACH_ARM, REACH_LEG = Pose.ARM, Pose.LEG

function Feet.Clear(u: number): number
	return (16 * u * u * (1 - u) * (1 - u)) ^ 0.92
end

function Feet.New(index: number): TFoot
	local isHand = index <= 2
	local side = if index % 2 == 1 then -1 else 1
	local name = if isHand then "Hand_L" else "Toes_L"
	return {
		Index = index,
		IsHand = isHand,
		Side = side,
		At = ({ IX.HLx, IX.HRx, IX.FLx, IX.FRx })[index],
		Twin = nil :: any,
		Mate = nil :: any,
		X = 0,
		Y = 0,
		Yaw = 0,
		Floor = 0,
		IsUp = false,
		Way = 0,
		Clock = 0.3,
		Lift = 0,
		Pitch = 0,
		Toes = 0,
		PitchFrom = 0,
		FromX = 0,
		FromY = 0,
		FromYaw = 0,
		FromFloor = 0,
		HasGoal = false,
		GoalX = 0,
		GoalY = 0,
		GoalYaw = 0,
		GoalFloor = 0,
		AsideX = 0,
		AsideY = 0,
		High = 1,
		Gone = nil,
		Hang = table.create(5, 0),
		HangSpeed = table.create(5, 0),
		Taut = 0,
		Soon = 0,
		Goes = 0,
		HasRoot = false,
		RootX = 0,
		RootY = 0,
		RootZ = 0,
		Spare = 1,
		Block = 0,
		Hold = 0,
		Quick = 0,
		HomeX = -head(name, 1) * side,
		HomeY = head(name, 2),
	}
end

local function pair(feet: { TFoot })
	feet[1].Twin, feet[2].Twin, feet[3].Twin, feet[4].Twin = feet[2], feet[1], feet[4], feet[3]
	feet[1].Mate, feet[2].Mate, feet[3].Mate, feet[4].Mate = feet[3], feet[4], feet[1], feet[2]
end

-- Where a foot stands under the body, in its own space: as it stands, and as it goes and turns.
local function home(foot: TFoot, pace: number, turn: number, wide: number): (number, number)
	local side = foot.Side
	local going = math.min(1, pace / 3.85)
	local x = -BASE[foot.At] * side
	local y = BASE[foot.At + 1]
	y += (foot.HomeY - y) * going + between(pace, GAITS.PACE, if foot.IsHand then GAITS.HAND_ON else GAITS.HIND_ON)
	if not foot.IsHand then return x, y end
	local spot = turn * (1 - 0.45 * going) * (1 - smooth((pace - 8) / 5))
	x += side * 0.65 * wide
	y += math.abs(spot) * (if (spot > 0) == (side > 0) then Tune.CROSS else Tune.OPEN) + (if foot.Index == 2
		then 0.3
		else 0) * wide
	return x, y
end

function Feet.All(): { TFoot }
	local feet = table.create(4)
	for index = 1, 4 do
		feet[index] = Feet.New(index)
	end
	pair(feet)
	return feet
end

-- All four under the body where it stands.
function Feet.Settle(s: any)
	local c, n = math.cos(s.Face), math.sin(s.Face)
	for _, foot in s.Feet do
		local x, y = home(foot, 0, 0, 0)
		foot.X, foot.Y = s.X + c * x - n * y, s.Y + n * x + c * y
		foot.Yaw, foot.Floor = s.Face, s.FloorAt(foot, s.X + c * x - n * y, s.Y + n * x + c * y)
		foot.IsUp, foot.Clock, foot.Lift, foot.Pitch, foot.Toes, foot.Gone, foot.HasRoot =
			false, 0.3, 0, 0, 0, nil, false
	end
end

-- How near its end the most stretched standing leg is (1: no further), of those the body's going is stretching more; a hand
-- crossed far under it counts too.
function Feet.Stretch(s: any): number
	local most = 0
	local c, n = math.cos(s.Face), math.sin(s.Face)
	for _, foot in s.Feet do
		if foot.IsUp then continue end
		local across = c * (foot.X - s.X) + n * (foot.Y - s.Y) - foot.HomeX
		if foot.Goes > -0.05 then most = math.max(most, (foot.Soon - 0.8) / 0.17) end
		most = math.max(most, -across * foot.Side / (if foot.IsHand then 1.6 else 2.3))
	end
	return most
end

-- A place for a foot, off those of the other side by as much as it comes too near. A hand never crosses the other's line, nor
-- a hind foot: it stays on its own side of it, or is a whole foot ahead or behind.
local function clear(
	s: any,
	foot: TFoot,
	x: number,
	y: number,
	face: number,
	midX: number,
	midY: number,
	wider: number
): (number, number)
	local c, n = math.cos(face), math.sin(face)
	local side = foot.Side
	local across = (c * (x - midX) + n * (y - midY)) * side
	local least = if foot.IsHand then 1.45 + 1.3 * s.Run + wider else 1.1
	local out = side * 0.15 * softly((least - across) / 0.15)
	x, y = x + c * out, y + n * out
	for _, other in s.Feet do
		if other == foot or other.Side == side then continue end
		local toGoal = other.IsUp and other.HasGoal and other.Way > 0.5
		local dx, dy = x - (if toGoal then other.GoalX else other.X), y - (if toGoal then other.GoalY else other.Y)
		local a, b = c * dx + n * dy, -n * dx + c * dy
		if foot.IsHand == other.IsHand then
			local room = if foot.IsHand then Tune.ROOM_HANDS else Tune.ROOM_HINDS
			local wide = room[1] * (if foot.IsHand then 1 - 0.16 * s.Walk else 1)
			local far = math.min(1, math.abs(b) / room[2])
			far *= far
			local need = wide * math.max(0, 1 - far * far) ^ 0.25
			if need > 0 then
				local push = side * 0.1 * softly((need - a * side) / 0.1) * math.min(1, need)
				x, y = x + c * push, y + n * push
			end
		else
			local room = Tune.ROOM_MIXED
			local near = ((a / room[1]) ^ 4 + (b / room[2]) ^ 4) ^ 0.25
			if near < 1 then
				local k = (1 - near) / math.max(near, 1e-2)
				x, y = x + (c * a - n * b) * k, y + (n * a + c * b) * k
			end
		end
	end

	return x, y
end

-- No further from under its shoulder or hip, as it comes down, than the leg reaches with a bend left in it.
local function near(
	s: any,
	foot: TFoot,
	x: number,
	y: number,
	midX: number,
	midY: number,
	face: number
): (number, number)
	local root = if foot.IsHand then ARM_ROOT else LEG_ROOT
	local rx, ry, rz = root[1], root[2], root[3]
	if foot.HasRoot then
		rx, ry, rz = foot.RootX, foot.RootY, foot.RootZ
	end
	rx *= -foot.Side
	local heel = if foot.IsHand then 0 else HEEL
	local tall = rz - (if foot.IsHand then HAND_Z else FOOT_Z) - (if foot.HasGoal then foot.GoalFloor - s.Ground else 0)
	local far = math.sqrt(math.max(1, (0.905 * (if foot.IsHand then REACH_ARM else REACH_LEG)) ^ 2 - tall * tall))
	local c, n = math.cos(face), math.sin(face)
	local dx, dy = x - midX, y - midY
	local ox, oy = c * dx + n * dy - rx, -n * dx + c * dy - ry - heel
	local long = math.sqrt(ox * ox + oy * oy)
	if long <= far then return x, y end
	ox, oy = ox * far / long + rx, oy * far / long + ry + heel
	return midX + c * ox - n * oy, midY + n * ox + c * oy
end

-- A hind foot never passes the hand on its own side: it stays a foot's length behind it, wherever that is.
local function behind(
	x: number,
	y: number,
	face: number,
	midX: number,
	midY: number,
	handX: number,
	handY: number
): (number, number)
	local ax, ay = -math.sin(face), math.cos(face)
	local over = ax * (x - midX)
		+ ay * (y - midY)
		- (ax * (handX - midX) + ay * (handY - midY) - Tune.ROOM_MIXED[2] - 0.15)
	local back = 0.25 * softly(over / 0.25)
	return x - ax * back, y - ay * back
end

local function lift(foot: TFoot)
	foot.IsUp, foot.Way, foot.PitchFrom, foot.Block = true, 0, foot.Pitch, 0
	foot.AsideX, foot.AsideY = 0, 0
	foot.FromX, foot.FromY, foot.FromYaw, foot.FromFloor = foot.X, foot.Y, foot.Yaw, foot.Floor
	foot.HasGoal = false
end

-- A foot in the air: on its way to where the body will be over it in the middle of its stand.
local function carry(s: any, foot: TFoot, dt: number, swing: number, stand: number, standShare: number)
	local mate, side, isHand = foot.Mate, foot.Side, foot.IsHand
	-- The hand it would land on still stands: it waits.
	local wait = if not isHand
			and not mate.IsUp
			and foot.Way > 0.35
		then math.clamp((foot.Block - 0.5) / 0.8, 0, 1)
		else 0
	foot.Hold += (wait - foot.Hold) * (1 - math.exp(-20 * dt))
	foot.Way += dt / swing * (1 - 0.75 * foot.Hold) * foot.Spare
	foot.Spare = 1
	local u = foot.Way
	local share = math.min(1, u)
	local left = math.max(0, (1 - u) * swing)
	local ahead = left + stand / 2
	local pace, err = s.Pace, s.Err
	local goal = if s.State == "ground" or s.State == "land" then s.Goal else pace
	local paceMid = math.max(0, pace + math.clamp(goal - pace, -Tune.STOP * ahead * 0.5, Tune.GO * ahead * 0.5))
	local paceLand = math.max(0, pace + math.clamp(goal - pace, -Tune.STOP * left * 0.5, Tune.GO * left * 0.5))
	local most = (if s.IsBig then Tune.BIG else math.rad(56)) * math.min(1, math.abs(err) / math.rad(40))
	local turning = s.Turning
	local push = math.clamp((if err < 0 then -most else most) - turning, -math.rad(45), math.rad(45))
	local w = turning + push * (1 - math.max(s.Walk, s.Run)) * 0.6
	local angle = math.clamp(w * ahead, -math.rad(34), math.rad(34))
	if math.abs(err) > 1e-4 and angle * err > 0 then
		local held = math.min(math.abs(angle), math.abs(err))
		angle = if angle < 0 then -held else held
	else
		angle *= 0.35
	end

	-- The body's place and facing in the middle of the foot's stand, and as it lands.
	local face0, pivot = s.Face, s.Pivot
	local pivotX, pivotY = s.X - math.sin(face0) * pivot, s.Y + math.cos(face0) * pivot
	local face = face0 + angle
	local gone = paceMid * ahead
	local midX = pivotX - math.sin(face0 + angle / 2) * gone + math.sin(face) * pivot
	local midY = pivotY + math.cos(face0 + angle / 2) * gone - math.cos(face) * pivot
	local faceLand = face0 + w * left
	gone = paceLand * left
	local landX = pivotX - math.sin(face0 + w * left / 2) * gone + math.sin(faceLand) * pivot
	local landY = pivotY + math.cos(face0 + w * left / 2) * gone - math.cos(faceLand) * pivot

	local hx, hy = home(foot, paceMid, s.Turn * math.min(1, math.abs(err) / math.rad(25)), s.Wide)
	local c, n = math.cos(face), math.sin(face)
	local bx, by = clear(s, foot, midX + c * hx - n * hy, midY + n * hx + c * hy, face, midX, midY, 0)
	bx, by = near(s, foot, bx, by, landX, landY, faceLand)
	bx, by = clear(s, foot, bx, by, faceLand, landX, landY, 0)
	bx, by = near(s, foot, bx, by, landX, landY, faceLand)
	if not isHand then
		-- `stays`: the hand will still be there as it comes down.
		local stays = 1
		if not mate.IsUp then
			local over = (between(pace, GAITS.PACE, GAITS.HAND) - mate.Clock) * stand / standShare
			stays = math.clamp((over - left + 0.1) / 0.07, 0, 1)
		end
		local toGoal = mate.IsUp and mate.HasGoal
		local x, y = behind(
			bx,
			by,
			faceLand,
			landX,
			landY,
			if toGoal then mate.GoalX else mate.X,
			if toGoal then mate.GoalY else mate.Y
		)
		x, y = bx + (x - bx) * stays, by + (y - by) * stays
		foot.Block = if mate.IsUp then 0 else math.sqrt((x - bx) ^ 2 + (y - by) ^ 2)
		bx, by = x, y
	elseif not mate.IsUp then
		local ax, ay = -math.sin(faceLand), math.cos(faceLand)
		local over = ax * (bx - mate.X) + ay * (by - mate.Y)
		local on = 0.25 * softly((Tune.ROOM_MIXED[2] - 0.15 - over) / 0.25)
		bx, by = bx + ax * on, by + ay * on
	end

	if not foot.HasGoal then
		foot.HasGoal = true
		foot.GoalX, foot.GoalY, foot.GoalYaw = bx, by, face
		foot.GoalFloor = s.FloorAt(foot, bx, by)
	elseif u < 0.82 then
		local toward = 1 - math.exp(-dt * 14)
		foot.GoalX += (bx - foot.GoalX) * toward
		foot.GoalY += (by - foot.GoalY) * toward
		foot.GoalYaw += wrap(face - foot.GoalYaw) * toward
	else
		-- Late on it is only ever drawn in.
		local x, y = near(s, foot, foot.GoalX, foot.GoalY, landX, landY, faceLand)
		local toward = 1 - math.exp(-dt * 30)
		foot.GoalX += (x - foot.GoalX) * toward
		foot.GoalY += (y - foot.GoalY) * toward
	end
	local floor = s.FloorAt(foot, foot.GoalX, foot.GoalY)
	foot.GoalFloor = if u >= 1 then floor else foot.GoalFloor + (floor - foot.GoalFloor) * (1 - math.exp(-dt * 25))

	local e = along(SWING, share)
	if isHand then
		e += (along(QUICK, share) - e) * s.Run
	end
	local wx, wy = foot.GoalX - foot.FromX, foot.GoalY - foot.FromY
	local far = math.min(1, math.sqrt(wx * wx + wy * wy) / 2.5)
	foot.High = (0.3 + 0.7 * far)
		* (1 - 0.45 * math.clamp(-s.Turn * side, 0, 1) * s.Run)
		* (if isHand then 1 else 1 - 0.3 * math.min(1, math.abs(s.Turn)) * (1 - s.Walk))
	local x, y = foot.FromX + wx * e, foot.FromY + wy * e
	local ca, sa = math.cos(face0), math.sin(face0)
	if isHand then
		local round = math.sin(math.pi * e) ^ 2 * (if (s.Turn > 0) == (side > 0) then 1 else -0.5)
		local on = Tune.ROUND * math.abs(s.Turn) * (1 - 0.45 * s.Walk) * (1 - s.Run) * round
		x, y = x - sa * on, y + ca * on
	else
		local held = math.clamp(5 * u, 0, 1) * math.clamp(6 * (1 - u), 0, 1)
		if mate.IsUp then
			held *= 1 - smooth((mate.Way - 0.2) / 0.42)
		end
		local px, py = behind(x, y, face0, s.X, s.Y, mate.X, mate.Y)
		x, y = x + (px - x) * held, y + (py - y) * held
	end
	local over = math.sin(math.pi * share) ^ 2
	if isHand then
		-- Round the chest, not under it.
		local out = side * (0.3 + 0.45 * s.Run) * over
		x, y = x + ca * out, y + sa * out
	end
	local cx, cy = clear(s, foot, x, y, face0, s.X, s.Y, 0.8 * over * (1 - s.Run))
	local open = math.min(1, 5 * (1 - u))
	local toward = 1 - math.exp(-dt * 30)
	foot.AsideX += ((cx - x) * open - foot.AsideX) * toward
	foot.AsideY += ((cy - y) * open - foot.AsideY) * toward
	local aside = math.clamp(6 * (1 - u), 0, 1) * math.min(1, 6 * u)
	foot.X, foot.Y = x + foot.AsideX * aside, y + foot.AsideY * aside
	foot.Yaw = foot.FromYaw + wrap(foot.GoalYaw - foot.FromYaw) * e

	local up = between(pace, GAITS.PACE, if isHand then GAITS.HAND_UP else GAITS.HIND_UP)
	if isHand then
		up *= 1 - 0.45 * math.abs(s.Turn) * s.Walk * (1 - s.Run)
	end
	local rise = Feet.Clear(math.clamp(u, 0, 1))
	local claws = along(CLAWS, share)
	-- Up a step it goes over the edge before it goes on, down one it goes on before it goes down.
	local climb = foot.GoalFloor - foot.FromFloor
	local early = if climb > 0 then smooth(share / 0.55) else smooth((share - 0.4) / 0.6)
	foot.Floor = foot.FromFloor + climb * early
	foot.Lift = up * foot.High * rise
	foot.Pitch = claws * foot.High * (1 + (if isHand then 0 else 0.5 * s.Run)) + foot.PitchFrom * (1 - smooth(u / 0.55))
	foot.Toes = claws * foot.High
	if u < 1 then return end

	foot.IsUp = false
	-- What is left of the frame is its stand's.
	foot.Clock = math.clamp((u - 1) * swing * standShare / math.max(0.05, stand), 0, 0.05)
	foot.X, foot.Y, foot.Yaw, foot.Floor = foot.GoalX, foot.GoalY, foot.GoalYaw, foot.GoalFloor
	foot.Lift, foot.Pitch, foot.Toes = 0, 0, 0
	-- The weight comes onto it a moment after it is down.
	s.DipSpeed -= (if isHand then 0.55 else 0.35) * foot.High * (1 + 0.8 * s.Run)
	s.Landed(foot)
end

-- When in a round a foot lands: the lion's walk into the gallop.
local function onset(s: any, index: number): number
	local walk = Tune.WALK_ON[index]
	local run = Tune.RUN_ON[index] + (if index % 2 == 1 then -Tune.LEAD_ON else Tune.LEAD_ON) * s.Lead
	return walk + ((run - walk + 0.5) % 1 - 0.5) * s.Run
end

local offFar, offYaw = table.create(4, 0), table.create(4, 0)

-- A frame of all four. `mayLift`: false once it is leaving the floor.
function Feet.Walk(s: any, dt: number, mayLift: boolean)
	local pace, goal = s.Pace, s.Goal
	local gait = math.max(pace, 0.6 * goal)
	local big = s.Bigness * (1 - s.Walk)
	local cycle = between(gait, GAITS.PACE, GAITS.CYCLE)
		* (1 - 0.12 * big)
		* (1 - 0.3 * math.min(1, math.abs(s.Turn)) * s.Walk * (1 - s.Run))
	local c, n = math.cos(s.Face), math.sin(s.Face)
	local isBusy, isOff = false, false
	for index, foot in s.Feet do
		local x, y = home(foot, pace, 0, s.Wide)
		local dx, dy = s.X + c * x - n * y - foot.X, s.Y + n * x + c * y - foot.Y
		offFar[index], offYaw[index] = math.sqrt(dx * dx + dy * dy), math.abs(wrap(s.Face - foot.Yaw))
		if foot.IsUp then isBusy = true end
		if offFar[index] > 0.4 or offYaw[index] > math.rad(7) then isOff = true end
	end
	local isNeeded = pace > 0.15 or math.abs(s.Turning) > math.rad(5) or goal > 0.1 or isOff
	if isNeeded and not s.IsGoing then
		s.IsGoing = true
		s.Phase = if goal > 0.1 and math.abs(s.Err) < math.rad(30) then 0.655 elseif s.Err > 0 then 0.755 else 0.255
		for index, foot in s.Feet do
			foot.Clock = (s.Phase - onset(s, index)) % 1
			-- It stands: its turn is still to come.
			if foot.Clock > between(gait, GAITS.PACE, if foot.IsHand then GAITS.HAND else GAITS.HIND) then
				foot.Clock = 0.3
			end
		end
	end
	if not isNeeded and not isBusy then s.IsGoing = false end
	if not s.IsGoing then
		for _, foot in s.Feet do
			foot.Pitch += math.clamp(-foot.Pitch, -120 * dt, 120 * dt)
		end
		return
	end

	local rate = (1 + 0.45 * s.Hurry * (1 - 0.8 * s.Run)) / cycle
	s.Phase = (s.Phase + rate * dt * (1 - math.clamp(1.5 * s.Drift, -0.3, 0.3))) % 1
	-- Those in the air as the frame begins, and those that go in it.
	local handsUp, hindsUp = 0, 0
	for _, foot in s.Feet do
		if not foot.IsUp then continue end
		if foot.IsHand then
			handsUp += 1
		else
			hindsUp += 1
		end
	end
	local drift, counted = 0, 0
	for index, foot in s.Feet do
		if foot.Gone then continue end
		local isHand, twin, mate = foot.IsHand, foot.Twin, foot.Mate
		local down = between(gait, GAITS.PACE, if isHand then GAITS.HAND else GAITS.HIND) - 0.05 * big
		-- Behind (+) or ahead (-) of the round.
		local clock = if foot.IsUp then down + (1 - down) * foot.Way else foot.Clock
		local late = (s.Phase - onset(s, index) - clock + 0.5) % 1 - 0.5
		drift += late
		counted += 1
		if not foot.IsUp then
			foot.Clock += rate * dt * (1 + math.clamp(3 * late, -0.55, 0.6))
			local goes = pace > 0.3
				or math.abs(s.Turning) > math.rad(8)
				or math.abs(s.Err) > math.rad(9) and (s.IsComing or s.Want > 0)
				or goal > 0.1
				or offFar[index] > 0.3
				or offYaw[index] > math.rad(5)
			local others = if isHand then handsUp else hindsUp
			local mayGo = others == 0 and handsUp + hindsUp < (if pace > 5 then 3 else 2) or s.Run > 0.3
			local under = (c * (foot.X - s.X) + n * (foot.Y - s.Y)) * foot.Side
			local isOver = foot.Clock >= down
				or foot.Soon > 0.975 and foot.Clock > 0.1
				or under < (if isHand then 1.35 else 0.9) and foot.Clock > 0.16
				or isHand
					and mate.IsUp
					and mate.Block > 0.6
					and mate.Way > 0.3
					and foot.Clock > 0.14
					and twin.Soon < 0.86
			if not mayGo then
				-- At its very end it goes though its twin is up, if the other pair stands.
				local isAlone = not mate.IsUp and not mate.Twin.IsUp
				mayGo = foot.Soon > 0.985 and isAlone or foot.Taut > 0.99 and pace > 3
			end
			if isOver and goes and mayGo and mayLift then
				-- Of a pair the one with less left goes first, and the one it turns to.
				local isTwinFirst = not twin.IsUp
					and twin.Soon > 0.9
					and twin.Soon > foot.Soon + 0.04
					and twin.Clock > 0.1
				if not isTwinFirst and isHand and foot.Taut < 0.9 and twin.Clock > 0.14 and not twin.IsUp then
					local reach = (c * (twin.X - s.X) + n * (twin.Y - s.Y)) * twin.Side
					isTwinFirst = s.Walk < 0.5
						and math.abs(s.Err) > math.rad(25)
						and s.Err * twin.Side < 0
						and s.Turning * s.Err >= 0
						and reach < 2.9
				end
				if isTwinFirst then
					lift(twin)
					foot.Clock = math.min(foot.Clock, down)
				else
					lift(foot)
					foot.Spare = if foot.Clock >= down
						then math.clamp((foot.Clock - down) / math.max(1e-6, rate * dt), 0, 1)
						else 1
				end
				if isHand then
					handsUp += 1
				else
					hindsUp += 1
				end
			elseif isOver then
				foot.Clock = math.min(foot.Clock, down)
			end
			if not foot.IsUp then
				-- The heel goes up over the last of its stand, if it is to leave.
				local to = 0
				if goes and not isHand and mayLift then
					to = -34 * (0.45 + 0.55 * math.max(s.Walk, s.Run)) * smooth((foot.Clock - down + 0.24) / 0.24)
				end
				local most = (230 + 200 * s.Run) * dt
				foot.Pitch += math.clamp(to - foot.Pitch, -most, most)
				foot.Toes += math.clamp(-foot.Toes, -300 * dt, 300 * dt)
				continue
			end
		end

		-- Its twin is at its end: it hurries down.
		local press = 0
		if not twin.IsUp then
			press = math.clamp((twin.Soon - 0.9) / 0.08, 0, 1) * (1 - 0.6 * s.Run)
			if isHand then
				local reach = (c * (twin.X - s.X) + n * (twin.Y - s.Y)) * twin.Side
				press = math.max(press, math.clamp((2.2 - reach) / 1.1, 0, 1))
			end
		end
		foot.Quick += (press - foot.Quick) * (1 - math.exp(-9 * dt))
		local hurry = 1 + 0.3 * s.Hurry * (1 - s.Run) + 0.4 * foot.Quick + math.clamp(1.2 * late, -0.16, 0.2)
		carry(s, foot, dt, (1 - down) * cycle / hurry, down * cycle, down)
	end
	-- The body's beat gives way to its feet as they do to it.
	s.Drift += (drift / math.max(1, counted) - s.Drift) * (1 - math.exp(-8 * dt))
end

Feet.Home = home

return Feet
