--!native
-- The young dragon's four feet under a rider: which of them stands, by its gait's own beat, planted in the world to the inch;
-- and how the others go to their next place, worked out in the body's own space, so they trail out behind it as they let go,
-- fold under it, reach out ahead and are drawn back as they land. Places are the kit's (dragonBody/Feet).
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local Tune = require(script.Parent.YoungTune)

local along, smooth, wrap = Maths.Along, Maths.Smooth, Maths.Wrap
local IX, BASE, HEADS, BONE = Pose.IX, Rest.BASE, Rest.HEADS, Pose.BONE

-- How high a foot is over its way, and how its paw hangs there (degrees): it folds back as it lets go, opens to land.
local HAND_RISE = Maths.Curve({ { 0, 0, 0.6 }, { 0.3, 0.8 }, { 0.58, 1 }, { 0.8, 0.72 }, { 1, 0, -1.7 } })
local HIND_RISE = Maths.Curve({ { 0, 0, 1.5 }, { 0.2, 0.8 }, { 0.55, 1 }, { 0.78, 0.62 }, { 1, 0, -1.6 } })
local HAND_ROLL = Maths.Curve({ { 0, -30 }, { 0.2, -96 }, { 0.46, -74 }, { 0.68, -10 }, { 0.86, 16 }, { 1, 0 } })
local HIND_ROLL = Maths.Curve({ { 0, -44 }, { 0.17, -114 }, { 0.38, -74 }, { 0.58, -26 }, { 0.82, 14 }, { 1, 0 } })
local HIND_TOES = Maths.Curve({ { 0, -8 }, { 0.17, -136 }, { 0.38, -84 }, { 0.58, -18 }, { 0.82, 20 }, { 1, 0 } })
-- A paw's length past its wrist: it rolls off over its fingers.
local PALM = 1.25

export type TFoot = {
	Index: number,
	IsHand: boolean,
	Side: number,
	At: number,
	-- Under its shoulder or hip, and its place as it stands about.
	UnderY: number,
	RestX: number,
	RestY: number,
	-- Where it is in the body's space, and how it is turned there (radians off the body's facing).
	BX: number,
	BY: number,
	BYaw: number,
	-- Where it stands in the world.
	X: number,
	Y: number,
	Yaw: number,
	Floor: number,
	IsUp: boolean,
	-- The share of its way it has gone, and of the last way when this one began (0: from the floor).
	Way: number,
	FromX: number,
	FromY: number,
	FromYaw: number,
	FromLift: number,
	FromPitch: number,
	FromToes: number,
	FromFloor: number,
	-- A step that is its own (standing about): how long it has left; nil: its gait's.
	Left: number?,
	-- Coming down out of a jump: straight to its place, with no stride of its own.
	IsDrop: boolean,
	-- How long it has been down.
	Stood: number,
	On: number,
	Lift: number,
	Pitch: number,
	Toes: number,
	High: number,
	-- How near its leg is to straight.
	Taut: number,
	-- How far aside it is led round the other foot of its side.
	Aside: number,
	-- And off the one across from it.
	Clear: number,
	Slack: number,
	-- Where it is going, what carries its way on out of the ground's speed and into it, and whether it has only just let go.
	ToX: number,
	ToY: number,
	ToFloor: number,
	WayX: number,
	WayY: number,
	IsFresh: boolean,
}

-- LANDED: where in its round it goes on from a landing, its hands down.
local Feet = { LANDED = 0.54 }

local function head(name: string, axis: number): number
	return HEADS[(BONE[name] - 1) * 3 + axis]
end
Feet.HAND_Z, Feet.TOES_Z, Feet.PALM = head("Hand_L", 3), head("Toes_L", 3), PALM

function Feet.All(): { TFoot }
	local feet = table.create(4)
	for index = 1, 4 do
		local isHand = index <= 2
		local side = if index % 2 == 1 then -1 else 1
		local at = ({ IX.HLx, IX.HRx, IX.FLx, IX.FRx })[index]
		feet[index] = {
			Index = index,
			IsHand = isHand,
			Side = side,
			At = at,
			UnderY = if isHand then head("Hand_L", 2) else head("Toes_L", 2),
			RestX = -BASE[at] * side,
			RestY = BASE[at + 1],
			BX = 0,
			BY = 0,
			BYaw = 0,
			X = 0,
			Y = 0,
			Yaw = 0,
			Floor = 0,
			IsUp = false,
			Way = 0,
			FromX = 0,
			FromY = 0,
			FromYaw = 0,
			FromLift = 0,
			FromPitch = 0,
			FromToes = 0,
			FromFloor = 0,
			Left = nil,
			IsDrop = false,
			Stood = 1,
			On = 0,
			Lift = 0,
			Pitch = 0,
			Toes = 0,
			High = 1,
			Taut = 0,
			Aside = 0,
			Clear = 0,
			Slack = 1,
			ToX = 0,
			ToY = 0,
			ToFloor = 0,
			WayX = 0,
			WayY = 0,
			IsFresh = true,
		}
	end

	return feet
end

-- Down where the body has it.
local function plant(s: any, foot: TFoot)
	local c, n = math.cos(s.Face), math.sin(s.Face)
	foot.X, foot.Y = s.X + c * foot.BX - n * foot.BY, s.Y + n * foot.BX + c * foot.BY
	foot.Yaw = s.Face + foot.BYaw
	foot.Floor = s.FloorAt(foot, foot.X, foot.Y)
	foot.IsUp, foot.Way, foot.Left, foot.Stood = false, 0, nil, 0
	foot.Lift, foot.Pitch, foot.Toes = 0, 0, 0
end

-- All four at rest under it.
function Feet.Settle(s: any)
	for _, foot in s.Feet do
		foot.BX, foot.BY, foot.BYaw = foot.RestX, foot.RestY, 0
		plant(s, foot)
		foot.Stood = 1
	end
end

-- Off the floor from here.
function Feet.Lift(foot: TFoot, left: number?)
	foot.IsUp, foot.Way, foot.Left, foot.IsDrop = true, 0, left, false
	foot.FromX, foot.FromY, foot.FromYaw = foot.BX, foot.BY, foot.BYaw
	foot.Aside, foot.Clear, foot.IsFresh = 0, 0, true
	foot.FromLift, foot.FromPitch, foot.FromToes, foot.FromFloor = foot.Lift, foot.Pitch, foot.Toes, foot.Floor
end

-- How near the two feet of a side are to being by each other (0 to 1).
function Feet.Close(s: any, foot: TFoot, y: number): number
	local mate = s.Feet[if foot.IsHand then foot.Index + 2 else foot.Index - 2]
	local ahead = if foot.IsHand then y - mate.BY else mate.BY - y
	return 1 - smooth((ahead - Tune.NEAR) / (Tune.FAR + s.Going - Tune.NEAR))
end

local function blend(s: any, of: { number }): number
	return of[1] * s.Walk + of[2] * s.Trot + of[3] * s.Gallop
end

-- The line no paw goes in over: further out sidelong and turned round, when they stand askew.
local function line(s: any): number
	return Tune.IN
		+ 0.3 * math.min(1, math.abs(s.AcrossPace) / 10)
		+ 0.2 * (1 - s.Going) * math.min(1, math.abs(s.Turning))
end

-- Where in the body's space a foot is to come down.
local function goal(s: any, foot: TFoot, stand: number, left: number): (number, number)
	local going = s.Going
	local isHand, side = foot.IsHand, foot.Side
	-- (Turned on the spot its hands come in and its hind feet go out, past each other.)
	local spun = math.min(1, math.abs(s.Turning) / 2) * (if isHand then 0 else 1.5) * side
	local x = (foot.RestX + spun) * (1 - going) + blend(s, if isHand then Tune.HAND_OUT else Tune.HIND_OUT) * side
	local y = foot.RestY * (1 - going) + foot.UnderY * going + blend(s, if isHand then Tune.HAND_ON else Tune.HIND_ON)
	-- Backward its hands and hind feet keep further from each other.
	y += (if isHand then 0.5 else -0.4) * s.Back
	-- Set down ahead by half of what it will stand through; braced ahead of a stop.
	-- (Sidelong it goes in no further than that line by the end of its stand, nor begins it over it.)
	local wide = math.abs(s.AcrossPace) * stand / 2
	x = side * math.max(x * side, line(s) + wide) + s.AcrossPace * stand / 2
	y += s.AlongPace * stand / 2 + (if isHand then 1.1 else 0.9) * s.Brake
	-- And for the turn that comes in that time.
	local turn = math.clamp(s.Turning * (stand / 2 + (if foot.Left then left + 0.07 else 0.03)), -0.7, 0.7)
	local c, n = math.cos(turn), math.sin(turn)
	x, y = c * x - n * y, n * x + c * y
	-- Never over the other side's line: a paw is 3 wide.
	return side * math.max(line(s), x * side), y
end

-- That place moved off any paw that will stand there still when it lands, `left` seconds from now.
local function room(s: any, foot: TFoot, x: number, y: number, left: number): (number, number)
	for _, other in s.Feet do
		if other == foot then continue end
		local otherX, otherY = other.ToX, other.ToY
		if not other.IsUp then
			local stays = if s.IsGoing then (s.Stand - (s.Phase - other.On) % 1) * s.Cycle else 1
			if stays < left then continue end
			otherX, otherY = other.BX - s.AcrossPace * left, other.BY - s.AlongPace * left
		elseif other.Way < 0.6 then
			continue
		end
		-- (One that stands turned takes more.)
		local broad = Tune.WIDE + (if other.IsUp then 0 else math.min(1, math.abs(other.BYaw)))
		local wide, long = broad - math.abs(x - otherX), Tune.LONG - math.abs(y - otherY)
		if wide <= 0 or long <= 0 then continue end
		-- From the other side's it goes further out; from its own side's, a hand ahead and a hind foot back, or out round it.
		if other.Side == foot.Side and (long < wide or foot.IsHand) then
			y = otherY + (if foot.IsHand then Tune.LONG else -Tune.LONG)
		else
			x += foot.Side * (broad - (x - otherX) * foot.Side)
		end
	end
	return x, y
end

-- `foot` in the air for a frame; `left`: seconds until it lands, `long`: how long the whole of its way takes.
local function carry(s: any, foot: TFoot, dt: number, left: number, long: number, stand: number)
	local isHand, side = foot.IsHand, foot.Side
	-- (Brought down in a hurry its paw has no time to fold.)
	local slack = math.clamp(left / math.max(1 - foot.Way, 0.05) / 0.26, 0.3, 1)
	foot.Slack = if foot.Way == 0 then slack else foot.Slack + (slack - foot.Slack) * (1 - math.exp(-20 * dt))
	foot.Way += (1 - foot.Way) * math.min(1, dt / math.max(left, 1e-4))
	local u = foot.Way
	local toX, toY = goal(s, foot, stand, left)
	toX, toY = room(s, foot, toX, toY, left)
	if not s.IsGoing and not foot.IsFresh then
		-- (A paw caught out by a stop is brought over to its new place, not there in a frame.)
		local over = 1 - math.exp(-20 * dt)
		toX, toY = foot.ToX + (toX - foot.ToX) * over, foot.ToY + (toY - foot.ToY) * over
	end
	foot.ToX, foot.ToY = toX, toY
	local isDrop = foot.IsDrop
	local isStep = foot.Left ~= nil and not isDrop
	local far = math.clamp(math.sqrt((toX - foot.FromX) ^ 2 + (toY - foot.FromY) ^ 2) / 2.2, 0, 1)

	-- Out of the ground's own speed and back into it.
	local mx, my = -s.AcrossPace * long, -s.AlongPace * long
	local fast = math.sqrt(mx * mx + my * my)
	if isDrop then
		mx, my = 0, 0
	elseif fast > Tune.SWING_MOST then
		mx, my = mx * Tune.SWING_MOST / fast, my * Tune.SWING_MOST / fast
	end
	-- (Sidelong a paw swings less wide than it reaches: the other one is there.)
	mx *= Tune.SIDELONG
	-- (A stop, or another gait's longer way, bends the way it is on, and throws no paw across.)
	local bends = if foot.IsFresh then 1 else 1 - math.exp(-16 * dt)
	foot.WayX += (mx - foot.WayX) * bends
	foot.WayY += (my - foot.WayY) * bends
	mx, my = foot.WayX, foot.WayY
	local u2 = u * u
	local u3 = u2 * u
	local h0, h1 = 2 * u3 - 3 * u2 + 1, 3 * u2 - 2 * u3
	-- (Backward each goes on and is drawn back the other way about: well out ahead and behind, little under the belly.)
	local set = if isHand then 1 else 2
	local follow, retract = Tune.FOLLOW[set], Tune.RETRACT[set]
	if my > 0 then
		follow, retract = retract, follow
	end
	-- (A hand let go of late, by the hind foot already, trails no further.)
	if isHand and my < 0 then
		follow *= smooth((foot.FromY - 0.2) / 1.2)
	end
	local m = (u3 - 2 * u2 + u) * follow + (u3 - u2) * retract
	local x, y = foot.FromX * h0 + toX * h1 + mx * m, foot.FromY * h0 + toY * h1 + my * m
	-- Nor through the other foot of its side: the hind foot is led round it outside, the hand inside.
	local mate = s.Feet[if isHand then foot.Index + 2 else foot.Index - 2]
	local close = Feet.Close(s, foot, y)
	local need = 0
	if close > 0 then
		local own, other = x * side, mate.BX * side
		need = if isHand
			then math.max(0, own - math.max(Tune.IN, other - Tune.APART))
			else math.max(0, math.max(other, Tune.IN) + Tune.APART - own)
		need *= close
	end
	foot.Aside += (need - foot.Aside) * (1 - math.exp(-70 * dt))
	x += (if isHand then -side else side) * foot.Aside
	-- And on its own side of the other one, wherever a turn or a sidestep has left that.
	local pair = s.Feet[if foot.Side < 0 then foot.Index + 1 else foot.Index - 1]
	local beside = 1 - smooth((math.abs(y - pair.BY) - Tune.LONG) / 1.2)
	local clear = math.max(line(s), pair.BX * side + Tune.WIDE)
	local across = math.max(0, clear - x * side) * beside
	foot.Clear += (across - foot.Clear) * (1 - math.exp(-70 * dt))
	x += side * foot.Clear
	foot.BX, foot.BY = x, y
	foot.BYaw = foot.FromYaw * (1 - smooth(u / 0.45)) + s.Turning * 0.03 * h1

	local going = s.Going
	local roll = (0.4 * (1 - going) + blend(s, Tune.ROLL)) * foot.Slack
	local up = (if isHand then 0.75 else 0.55) * (1 - going) + blend(s, if isHand then Tune.HAND_UP else Tune.HIND_UP)
	up *= if isStep then 0.35 + 0.65 * far else 0.55 + 0.45 * math.max(far, going)
	up *= foot.High * foot.Slack
	local keep = 1 - smooth(u / 0.7)
	foot.Lift = up * along(if isHand then HAND_RISE else HIND_RISE, u) + foot.FromLift * keep
	if isDrop then
		up, roll, keep = 0, 0, 1 - smooth(u)
	end
	local own = smooth(if isDrop then u else u / 0.26)
	foot.Pitch = along(if isHand then HAND_ROLL else HIND_ROLL, u) * roll * own + foot.FromPitch * (1 - own)
	foot.Toes = (if isHand then foot.Pitch else along(HIND_TOES, u) * roll * own + foot.FromToes * (1 - own))

	-- The floor it goes to and the one it is over, by how much of the ground between them has gone by: a step is met a
	-- little early.
	local c, n = math.cos(s.Face), math.sin(s.Face)
	local overX, overY = s.X + c * x - n * y, s.Y + n * x + c * y
	local goalX, goalY = s.X + c * toX - n * toY + s.GoX * left, s.Y + n * toX + c * toY + s.GoY * left
	local floor = s.FloorAt(foot, goalX, goalY)
	-- (Looked for once it is well on its way: what is found is gone over to, no step up in the air.)
	if not foot.IsFresh then floor = foot.ToFloor + (floor - foot.ToFloor) * (1 - math.exp(-24 * dt)) end
	foot.ToFloor, foot.IsFresh = floor, false
	local wayX, wayY = goalX - foot.X, goalY - foot.Y
	local ground = wayX * wayX + wayY * wayY
	local gone = if ground > 0.04 then ((overX - foot.X) * wayX + (overY - foot.Y) * wayY) / ground else u
	foot.Floor = foot.FromFloor + (floor - foot.FromFloor) * math.clamp(math.max(gone * 1.12, (u - 0.8) * 5), 0, 1)
	if u < 0.995 then return end

	foot.BY = toY
	plant(s, foot)
	s.Landed(foot, if isStep then 0.3 + 0.4 * far else 0.5 * s.Walk + 0.65 * s.Trot + 0.9 * s.Gallop)
end

-- A foot that stands: where the body has it now, its heel or wrist up over the last of its stand.
local function stand(s: any, foot: TFoot, dt: number, ends: number)
	foot.Stood += dt
	if s.Skid > 0 then
		foot.X += s.GoX * Tune.SKID * dt
		foot.Y += s.GoY * Tune.SKID * dt
	end
	local c, n = math.cos(s.Face), math.sin(s.Face)
	local dx, dy = foot.X - s.X, foot.Y - s.Y
	foot.BX, foot.BY, foot.BYaw = c * dx + n * dy, -n * dx + c * dy, wrap(foot.Yaw - s.Face)
	local to = (if foot.IsHand then -30 else -44)
		* smooth((ends - 0.45) / 0.55)
		* (0.6 * s.Walk + 0.8 * s.Trot + s.Gallop)
	foot.Pitch += (to - foot.Pitch) * (1 - math.exp(-40 * dt))
	foot.Toes += -foot.Toes * (1 - math.exp(-40 * dt))
end

-- Whether a foot that stands has been left in another's way: turned in under the other side, or its body gone so far over it
-- that it is by the other foot of its side.
local function isAstray(s: any, foot: TFoot): boolean
	-- (Where it will be in two frames: it is let go of before it is there.)
	if (foot.BX - 0.035 * s.AcrossPace) * foot.Side < Tune.ASTRAY then return true end
	local mate = s.Feet[if foot.IsHand then foot.Index + 2 else foot.Index - 2]
	local ahead = if foot.IsHand then foot.BY - mate.BY else mate.BY - foot.BY
	if foot.IsHand and foot.BY < Tune.LEFT then return true end
	return ahead < Tune.PASSED and foot.IsHand == (s.AlongPace > 0)
end

-- Down out of a jump.
local function drop(s: any, foot: TFoot, dt: number)
	local left = foot.Left or 0.05
	carry(s, foot, dt, left, 0.1, if s.IsGoing then s.Stand * s.Cycle else 0)
	if foot.IsUp then foot.Left = math.max(1e-4, left - dt) end
end

local offs = table.create(4, 0)

-- A frame of a body that stands: whichever foot is furthest from its place steps to it, a pair across from each other while
-- it is spun round.
local function about(s: any, dt: number)
	local c, n = math.cos(s.Face), math.sin(s.Face)
	local quick = math.clamp((math.abs(s.Turning) - 0.6) / 3.5, 0, 1)
	local ups, first, most = 0, 0, 0
	for index, foot in s.Feet do
		if foot.IsUp then
			ups += 1
			offs[index] = 0
			continue
		end
		local dx, dy = s.X + c * foot.RestX - n * foot.RestY - foot.X, s.Y + n * foot.RestX + c * foot.RestY - foot.Y
		local off = math.sqrt(dx * dx + dy * dy) + math.abs(wrap(s.Face - foot.Yaw)) * 1.2
		-- (Turned in under the other side it is in that one's way.)
		off += 2 * math.max(0, 1.3 - (c * (foot.X - s.X) + n * (foot.Y - s.Y)) * foot.Side)
		if foot.Stood < 0.05 then
			off *= 0.3
		end
		offs[index] = off
		if off > most then
			most, first = off, index
		end
	end
	local least = if s.StillFor > 0.3 and math.abs(s.Turning) < 0.3 then Tune.OFF_LATE else Tune.OFF
	if first > 0 and most > least then
		-- Across: a left hand's is the right hind foot.
		local across = 5 - first
		-- Whipped round, it hops: no foot waits for another.
		local isFree = ups == 0 or most > Tune.HOP
		if ups == 1 then
			local other = s.Feet[across]
			isFree = other.IsUp or quick > 0.3 and most > 1
			for _, foot in s.Feet do
				if foot.IsUp and foot.Way > 0.62 then isFree = true end
			end
		end
		if isFree then
			Feet.Lift(s.Feet[first], Tune.STEP + (Tune.STEP_QUICK - Tune.STEP) * math.max(quick, 0.8 * s.Brake))
		end
	end
	for _, foot in s.Feet do
		if foot.IsUp and foot.IsDrop then
			drop(s, foot, dt)
			continue
		end
		if not foot.IsUp then
			stand(s, foot, dt, 0)
			continue
		end
		local left = foot.Left or 0.12
		carry(s, foot, dt, left, 0.2, 0)
		if foot.IsUp then foot.Left = math.max(1e-4, left - dt) end
	end
end

-- A frame of all four.
function Feet.Walk(s: any, dt: number)
	if not s.IsGoing then
		about(s, dt)
		return
	end

	local cycle = s.Cycle
	-- (Nor is one quite as long as the last.)
	s.Phase = (s.Phase + dt / cycle * (1 + 0.03 * math.sin(s.Time * 0.53))) % 1
	local aim = 1 - math.exp(-Tune.BEAT_RATE * dt)
	for index, foot in s.Feet do
		foot.On = (foot.On + wrap((Feet.Onset(s, index) - foot.On) * 2 * math.pi) / (2 * math.pi) * aim) % 1
		local clock = (s.Phase - foot.On) % 1
		-- The hind legs drive on longer than the hands bear.
		local share = if foot.IsHand then s.Stand else s.Stand * (1 + (Tune.DRIVE - 1) * s.Gallop)
		if not foot.IsUp then
			-- (Too late in its round to go and be back, it stands this one out; nor is it off again as it lands.)
			local isDue = clock >= share and foot.Stood > 0.07 and (1 - clock) * cycle > 0.14
			if isDue or foot.Stood > 0.04 and foot.Taut > 0.985 or isAstray(s, foot) then
				Feet.Lift(foot)
			else
				stand(s, foot, dt, if clock < share then clock / share else 0)
				continue
			end
		end
		if foot.IsDrop then
			drop(s, foot, dt)
			continue
		end
		foot.Left = nil
		-- Behind its beat it hurries, never quicker than it can.
		local left = if clock >= share
			then (1 - clock) * cycle
			elseif foot.Way > 0.9 then 0
			else 0.03 + 0.05 * (1 - foot.Way)
		left = math.max(left, (1 - foot.Way) * Tune.HURRY)
		carry(s, foot, dt, left, (1 - share) * cycle, share * cycle)
	end
end

-- When in a round a foot lands in the gait it is in.
function Feet.Onset(s: any, index: number): number
	local gait = s.Gait
	if gait == "walk" then return Tune.WALK_ON[index] end
	if gait == "trot" then return Tune.TROT_ON[index] end
	local lead = if index <= 2 then Tune.HAND_LEAD else Tune.HIND_LEAD
	return Tune.GALLOP_ON[index] + (if index % 2 == 1 then -lead else lead) * s.Lead
end

-- In the air: every foot is drawn to where it hangs, `rise` (1 going up its fastest, -1 coming down) saying how: hands folded
-- under the chest and hind legs trailing the push, then all four reaching for the floor.
function Feet.Hang(s: any, dt: number, rise: number)
	local reach = smooth((0.35 - rise) / 1.1)
	for _, foot in s.Feet do
		if not foot.IsUp then Feet.Lift(foot) end
		foot.Left = nil
		local isHand = foot.IsHand
		local toward = 1 - math.exp(-(if isHand then 22 else 24) * dt)
		local x = (if isHand then 1.9 + 0.3 * reach else 3.8 + 0.1 * reach) * foot.Side
		local y = if isHand then 3.7 + 0.9 * reach else -7 + 4.3 * reach
		local lift = if isHand then 3.1 - 2.1 * reach else 1.7 - 0.4 * reach
		foot.BX += (x - foot.BX) * toward
		foot.BY += (y + (if foot.Side > 0 then 0.35 else -0.1) - foot.BY) * toward
		foot.BYaw -= foot.BYaw * toward
		foot.Lift += (lift - foot.Lift) * toward
		foot.Pitch += ((if isHand then -80 + 84 * reach else -112 + 106 * reach) - foot.Pitch) * toward
		foot.Toes += ((if isHand then -80 + 84 * reach else -132 + 132 * reach) - foot.Toes) * toward
		foot.Floor = s.Ground
		local c, n = math.cos(s.Face), math.sin(s.Face)
		foot.X, foot.Y = s.X + c * foot.BX - n * foot.BY, s.Y + n * foot.BX + c * foot.BY
	end
end

-- The floor again: its hands first, the hind feet a moment after, on into its gallop or into a stand.
function Feet.Land(s: any)
	for _, foot in s.Feet do
		local hinds = if s.IsGoing then (1 - Feet.LANDED) * s.Cycle else 0.09
		Feet.Lift(foot, if foot.IsHand then 0.05 + 0.02 * foot.Side else hinds + 0.02 * foot.Side)
		foot.IsDrop = true
		foot.Floor, foot.FromFloor = s.Ground, s.Ground
	end
end

return Feet
