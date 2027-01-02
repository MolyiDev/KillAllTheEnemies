-- The Giant Hands' holder in third person (giantHandsMotion has first person): an R6 body that throws its whole weight into
-- what the giant's hand does, built as the Boxing Gloves' is (glovesBody; Animations.md 20, 82). The torso does it: it coils
-- down under the hand that is to come, bursts up with it, falls with it, and is already going round under the other one. An arm
-- leaves its shoulder and never goes into the chest, a leg stands whole on its own sole whatever the hips do over it, and the
-- hand that does not work swings the other way.
-- Rows: the torso slid and turned about its middle; an arm slid off its shoulder (across, up, ahead) and how it points as
-- whoever stands there sees it: over level (90 straight up, past it behind; -90 down, past it behind) and round to the left; a leg by its own tip over
-- its own sole. Degrees and studs, from the holder's feet (-Z the way they face), told for the right hand. Pure.
local giantHandsBody = {}

local rad, sin, pi = math.rad, math.sin, math.pi

local TORSO, RIGHT, LEFT, LEGS, COUNT = 0, 6, 11, 16, 20
-- The chest and the legs go this much before the arms, which are thrown by them.
local LEAD = 0.018

type TStance = { Torso: { number }, Right: { number }, Left: { number }, Legs: { number } }
type TRow = { number }
-- `Still`: come to rest in. `Hits`: arrived at faster and faster, and gone on from slowly.
type TKey = { At: number, Row: TRow, Kind: string? }
type TFeet = { Vector2 }
type TStep = { At: number, Seconds: number, To: TFeet }
type TMove = { Keys: { TKey }, Steps: { TStep } }

local function rowOf(stance: TStance): TRow
	local row = table.create(COUNT, 0)
	table.move(stance.Torso, 1, 6, TORSO + 1, row)
	table.move(stance.Right, 1, 5, RIGHT + 1, row)
	table.move(stance.Left, 1, 5, LEFT + 1, row)
	table.move(stance.Legs, 1, 4, LEGS + 1, row)
	return table.freeze(row)
end

-- The same pose for the other hand.
local function mirrorOf(row: TRow): TRow
	local other = table.clone(row)
	other[1], other[5], other[6] = -row[1], -row[5], -row[6]
	for channel = 1, 5 do
		local sign = if channel == 1 or channel == 5 then -1 else 1
		other[RIGHT + channel], other[LEFT + channel] = row[LEFT + channel] * sign, row[RIGHT + channel] * sign
	end
	other[LEGS + 1], other[LEGS + 2], other[LEGS + 3], other[LEGS + 4] =
		row[LEGS + 3], row[LEGS + 4], row[LEGS + 1], row[LEGS + 2]
	return table.freeze(other)
end

-- Where each sole stands (across, behind): the right one's, the left one's.
local STAND: TFeet = table.freeze({ Vector2.new(0.68, 0.7), Vector2.new(-0.66, -0.55) })
local LUNGED: TFeet = table.freeze({ Vector2.new(0.74, 1.5), Vector2.new(-0.62, -1.15) })
local HAULED: TFeet = table.freeze({ Vector2.new(0.78, 1.15), Vector2.new(-0.7, -0.75) })
local SPREAD: TFeet = table.freeze({ Vector2.new(0.95, 0.5), Vector2.new(-0.92, -0.25) })
local STAMPED: TFeet = table.freeze({ Vector2.new(0.95, 0.95), Vector2.new(-0.85, -1.05) })

-- As the right hand's blow leaves it: the left one hangs low, the next to go.
local GUARD: TStance = {
	Torso = { 0, -0.34, 0.1, -13, 12, 0 },
	Right = { 0.1, 0.06, 0.14, -14, -12 },
	Left = { -0.12, 0.04, -0.04, -46, 20 },
	Legs = { -20, 5, 8, 6 },
}
-- Gathered under the left hand: what a held trigger goes on from.
local GATHERED: TStance = {
	Torso = { -0.1, -0.72, 0.1, -30, 30, 5 },
	Right = { 0.14, 0.1, 0.3, -8, -8 },
	Left = { -0.14, 0.02, -0.3, -98, 14 },
	Legs = { -30, 6, 4, 8 },
}
-- Sunk under the hand that is to burst out, which is drawn back past the hip.
local COILED: TStance = {
	Torso = { 0.14, -0.95, 0.22, -38, -36, -8 },
	Right = { 0.16, 0, -0.34, -116, -14 },
	Left = { -0.14, 0.12, 0.4, -4, 6 },
	Legs = { -32, 7, 6, 7 },
}

-- How a leg would tip from its sole to its own hip (degrees; `side` 1 the right), under a torso slid and turned by `row`.
local function toHip(row: TRow, sole: Vector2, side: number): number
	local hip = CFrame.new(row[1], 3 + row[2], row[3])
		* CFrame.Angles(0, rad(row[5]), 0)
		* CFrame.Angles(rad(row[4]), 0, 0)
		* CFrame.Angles(0, 0, rad(row[6]))
		* Vector3.new(0.5 * side, -1, 0)
	return math.deg(math.atan2(hip.Z - sole.Y, math.max(hip.Y, 0.8)))
end

-- `stance`'s row with its legs told as how far each is off that, standing on `feet`: a foot still on its way takes its leg along.
local function stood(stance: TStance, feet: TFeet): TRow
	local row = table.clone(rowOf(stance))
	row[LEGS + 1] -= toHip(row, feet[1], 1)
	row[LEGS + 3] -= toHip(row, feet[2], -1)
	return table.freeze(row)
end

local function move(keys: { { any } }, steps: { { any } }): TMove
	local made, feet = {}, {}
	for index, key in keys do
		local on = STAND
		for _, step in steps do
			if step[1] + step[2] * 0.6 <= key[1] then on = step[3] end
		end
		made[index] = { At = key[1], Row = stood(key[2], on), Kind = key[3] }
	end
	for index, step in steps do
		feet[index] = { At = step[1], Seconds = step[2], To = step[3] }
	end
	return { Keys = made, Steps = feet }
end

-- The times are GiantHandsCore.Tune's: RISE 0.14, FALL 0.42, SHUT 0.38, CLAP_RISE 0.16, MEET 0.56.
local MOVES: { [string]: TMove } = {
	Slam = move({
		{ 0.075, COILED, "Still" },
		-- Up on its toes with it, the shoulder thrown up off the chest.
		{
			0.15,
			{
				Torso = { -0.05, 0.1, -0.05, 6, -20, 7 },
				Right = { 0.08, 0.5, 0.1, 82, -4 },
				Left = { -0.16, 0, -0.1, -104, 18 },
				Legs = { -6, 4, -4, 5 },
			},
		},
		-- Stood there, going on back ever slower.
		{
			0.325,
			{
				Torso = { -0.16, 0.16, 0.42, 21, -42, 10 },
				Right = { 0.12, 0.56, -0.1, 118, -10 },
				Left = { -0.12, 0.14, 0.42, 6, 2 },
				Legs = { 6, 4, 12, 5 },
			},
			"Still",
		},
		{
			0.42,
			{
				Torso = { 0.22, -0.98, -0.78, -48, 46, -10 },
				Right = { 0.06, 0.16, 0.62, -34, 6 },
				Left = { -0.2, 0.16, -0.5, -150, 12 },
				Legs = { -58, 5, 10, 5 },
			},
			"Hits",
		},
		{
			0.58,
			{
				Torso = { 0.26, -1.12, -0.9, -54, 54, -12 },
				Right = { 0.08, 0.1, 0.66, -42, 8 },
				Left = { -0.22, 0.2, -0.54, -162, 12 },
				Legs = { -61, 5, 13, 5 },
			},
		},
		{ 0.82, GATHERED },
		{ 1.25, GUARD, "Still" },
	}, {
		{ 0.28, 0.15, LUNGED },
		{ 0.62, 0.22, STAND },
	}),
	Grab = move({
		{ 0.075, COILED, "Still" },
		-- Scooped up ahead, the arm a stud out of its shoulder.
		{
			0.17,
			{
				Torso = { 0.1, -0.62, -0.4, -30, 22, -6 },
				Right = { 0.06, 0.06, 0.6, -16, 2 },
				Left = { -0.18, 0.06, -0.3, -120, 14 },
				Legs = { -44, 6, 6, 5 },
			},
		},
		{
			0.275,
			{
				Torso = { 0.16, -0.36, -0.6, -22, 42, -7 },
				Right = { 0.05, 0.16, 0.8, 16, 4 },
				Left = { -0.2, 0.12, -0.45, -142, 12 },
				Legs = { -50, 6, 8, 5 },
			},
			"Still",
		},
		-- Shut: hauled back with all the body, the other hand thrown ahead for it.
		{
			0.38,
			{
				Torso = { -0.2, -0.5, 0.4, 12, -46, 8 },
				Right = { 0.2, 0.2, -0.36, 30, -12 },
				Left = { -0.12, 0.12, 0.5, 2, 4 },
				Legs = { -10, 6, 20, 6 },
			},
			"Hits",
		},
		{
			0.49,
			{
				Torso = { -0.24, -0.4, 0.52, 17, -55, 10 },
				Right = { 0.22, 0.26, -0.42, 38, -14 },
				Left = { -0.12, 0.14, 0.56, 6, 4 },
				Legs = { -7, 6, 24, 6 },
			},
			"Still",
		},
		-- And wrung once.
		{
			0.6,
			{
				Torso = { -0.1, -0.86, 0.2, -12, -34, 3 },
				Right = { 0.2, 0.06, -0.16, 8, -14 },
				Left = { -0.14, 0.1, 0.34, -20, 10 },
				Legs = { -20, 6, 10, 7 },
			},
			"Hits",
		},
		{ 0.82, GATHERED },
		{ 1.25, GUARD, "Still" },
	}, {
		{ 0.1, 0.15, LUNGED },
		{ 0.29, 0.11, HAULED },
		{ 0.64, 0.2, STAND },
	}),
	Clap = move({
		{
			0.08,
			{
				Torso = { 0, -1.05, 0.12, -44, 3, 0 },
				Right = { 0.18, 0, -0.26, -100, -18 },
				Left = { -0.18, 0, -0.22, -96, 18 },
				Legs = { -24, 9, 2, 9 },
			},
			"Still",
		},
		-- Torn up and open.
		{
			0.21,
			{
				Torso = { 0, 0.06, 0, 4, -2, 0 },
				Right = { 0.12, 0.36, 0, 24, -66 },
				Left = { -0.12, 0.34, 0, 18, 64 },
				Legs = { -8, 9, 4, 9 },
			},
		},
		{
			0.45,
			{
				Torso = { 0, 0.14, 0.44, 24, -5, 0 },
				Right = { 0.16, 0.44, -0.16, 30, -96 },
				Left = { -0.16, 0.42, -0.14, 26, 94 },
				Legs = { 5, 8, 12, 8 },
			},
			"Still",
		},
		{
			0.56,
			{
				Torso = { 0, -0.7, -0.6, -26, 4, 0 },
				Right = { 0, 0.3, 0.62, 30, 20 },
				Left = { 0, 0.3, 0.62, 30, -20 },
				Legs = { -46, 7, 8, 7 },
			},
			"Hits",
		},
		{
			0.69,
			{
				Torso = { 0, -0.84, -0.7, -32, 5, 0 },
				Right = { 0, 0.28, 0.66, 26, 22 },
				Left = { 0, 0.28, 0.66, 26, -22 },
				Legs = { -50, 7, 11, 7 },
			},
		},
		-- Thrown open by what it made.
		{
			0.87,
			{
				Torso = { 0, -0.3, 0.16, -4, 8, 0 },
				Right = { 0.2, 0.14, 0.2, 6, -34 },
				Left = { -0.2, 0.1, 0.1, -12, 38 },
				Legs = { -14, 7, 8, 7 },
			},
		},
		{ 1.35, GUARD, "Still" },
	}, {
		{ 0.03, 0.12, SPREAD },
		{ 0.43, 0.13, STAMPED },
		{ 0.78, 0.22, STAND },
	}),
}

-- Its keys for the other hand, and its feet.
local function otherOf(one: TMove): TMove
	local keys, steps = {}, {}
	for index, key in one.Keys do
		keys[index] = { At = key.At, Row = mirrorOf(key.Row), Kind = key.Kind }
	end
	for index, step in one.Steps do
		local right, left = step.To[1], step.To[2]
		steps[index] = {
			At = step.At,
			Seconds = step.Seconds,
			To = { Vector2.new(-left.X, left.Y), Vector2.new(-right.X, right.Y) },
		}
	end
	return { Keys = keys, Steps = steps }
end
local OTHERS: { [string]: TMove } = {}
for name, one in MOVES do
	OTHERS[name] = otherOf(one)
end
local REST = stood(GUARD, STAND)
local REST_OTHER = mirrorOf(REST)

local Tune = table.freeze({
	FOOT_LIFTS = 0.32,
	-- At rest: a breath (seconds) in the chest and then the arms; the weight going over from foot to foot.
	BREATH = 3.4,
	BREATH_SINKS = 0.05,
	BREATH_LEANS = 1.6,
	BREATH_LIFTS = 4,
	WEIGHT = 0.15,
	WEIGHT_TILTS = 2.2,
	WEIGHT_TURNS = 3,
	ARM_DRIFTS = 5,
	-- It comes in from so long after a press, over so long.
	IDLES_AT = 0.9,
	IDLES_IN = 0.5,
	-- On the move the legs are the walk's own, and what stands on them is square enough to run: how much is left of the
	-- torso's slide, drop and step ahead, of its lean, its turn and its tilt; the arms come down from a chest held up.
	WALKING = { 0, 0.3, 0.35, 0.45, 0.5, 0.25 },
	WALKING_LOWER = 0.3,
	-- The eyes stay ahead: how much of the chest's lean, turn and tilt the head takes back.
	HEAD = { 0.75, 0.85, 0.6 },
	-- An arm may be this deep in the chest, as the R6 references' are at rest (studs).
	TOUCHES = 0.06,
	SPEED_MOST = 2600,
})

type TFoot = { From: Vector2, To: Vector2, At: number, Seconds: number, Now: Vector2 }
export type TBody = {
	Clock: number,
	At: number,
	Move: TMove?,
	Stepped: number,
	Rest: TRow,
	From: TRow,
	Speed: TRow,
	Row: TRow,
	Feet: { TFoot },
	-- What is drawn: the torso from the feet, each arm part in the torso, each leg part from the feet, the head's turn.
	Torso: CFrame,
	Right: CFrame,
	Left: CFrame,
	Legs: { CFrame },
	Head: CFrame,
}

local function newFoot(at: Vector2): TFoot
	return { From = at, To = at, At = -9, Seconds = 0.2, Now = at }
end

function giantHandsBody.New(clock: number): TBody
	return {
		Clock = clock,
		At = -math.huge,
		Move = nil,
		Stepped = 0,
		-- The first shot is the right hand's (GiantHandsCore.Of): that one hangs low.
		Rest = REST_OTHER,
		From = table.clone(REST_OTHER),
		Speed = table.create(COUNT, 0),
		Row = table.clone(REST_OTHER),
		Feet = { newFoot(Vector2.new(-STAND[2].X, STAND[2].Y)), newFoot(Vector2.new(-STAND[1].X, STAND[1].Y)) },
		Torso = CFrame.new(0, 3, 0),
		Right = CFrame.identity,
		Left = CFrame.identity,
		Legs = { CFrame.identity, CFrame.identity },
		Head = CFrame.identity,
	}
end

-- `kind` by the hand of `side` (1 right, -1 left), now.
function giantHandsBody.Cast(self: TBody, kind: string, side: number)
	table.move(self.Row, 1, COUNT, 1, self.From)
	self.At = self.Clock
	self.Move = (if side < 0 then OTHERS else MOVES)[kind]
	self.Rest = if side < 0 then REST_OTHER else REST
	self.Stepped = 0
end

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- Every channel from `first` to `last` at `age`: through each key at the pace of its neighbours, but for those come to rest in
-- or hit.
local function flow(self: TBody, keys: { TKey }, first: number, last: number, age: number)
	local row, from, speed = self.Row, self.From, self.Speed
	local count = #keys
	local index = 0
	while index < count and keys[index + 1].At <= age do
		index += 1
	end
	if index == count then
		table.move(keys[count].Row, first, last, first, row)
		return
	end
	local before: TKey?, here: TKey? = keys[index - 1], keys[index]
	local there, after: TKey? = keys[index + 1], keys[index + 2]
	local startAt = if here then here.At else 0
	local long = there.At - startAt
	local s = math.clamp((age - startAt) / long, 0, 1)
	local s2, s3 = s * s, s * s * s
	local leave, reach, rise = (s3 - 2 * s2 + s) * long, (s3 - s2) * long, 3 * s2 - 2 * s3
	local a = if here then here.Row else from
	local b = there.Row
	local leaves, comes = if here then here.Kind else nil, there.Kind
	for channel = first, last do
		local p, q = a[channel], b[channel]
		local way = (q - p) / long
		local out, into = 0, 0
		if not here then
			out = speed[channel]
		elseif leaves == "Hits" then
			out = way * 2
		elseif leaves ~= "Still" and before then
			out = (q - before.Row[channel]) / (there.At - before.At)
		end
		if comes == "Hits" then
			into = way * 1.9
		elseif comes ~= "Still" and after then
			into = (after.Row[channel] - p) / (after.At - startAt)
		end
		-- Never past a key it turns on.
		if here and leaves ~= "Hits" and out * way <= 0 then out = 0 end
		if comes ~= "Hits" and into * way <= 0 then into = 0 end
		row[channel] = p + (q - p) * rise + out * leave + into * reach
	end
end

-- -1 to 1, two waves that never come round together.
local function drift(t: number, rate: number, from: number): number
	return (sin(t * rate + from) + 0.6 * sin(t * rate * 1.618 + from * 2.3)) / 1.6
end

local ARM_HALF = Vector3.new(0.5, 1, 0.5)
local CHEST_HALF = Vector3.new(1, 1, 0.5)

-- How far, and which way, an arm part at `arm` (the torso's space) is to be moved to be out of the chest.
local function outOfChest(arm: CFrame): Vector3
	local at = arm.Position
	local x, y, z = arm.XVector, arm.YVector, arm.ZVector
	local least, way = math.huge, Vector3.zero
	local function try(axis: Vector3): boolean
		local long = axis.Magnitude
		if long < 0.05 then return true end
		axis /= long
		local far = axis:Dot(at)
		local reach = math.abs(axis.X) * CHEST_HALF.X
			+ math.abs(axis.Y) * CHEST_HALF.Y
			+ math.abs(axis.Z) * CHEST_HALF.Z
			+ math.abs(axis:Dot(x)) * ARM_HALF.X
			+ math.abs(axis:Dot(y)) * ARM_HALF.Y
			+ math.abs(axis:Dot(z)) * ARM_HALF.Z
		local deep = reach - math.abs(far)
		if deep <= 0 then return false end
		if deep < least then
			least, way = deep, if far < 0 then -axis else axis
		end
		return true
	end
	if not (try(Vector3.xAxis) and try(Vector3.yAxis) and try(Vector3.zAxis)) then return Vector3.zero end
	if not (try(x) and try(y) and try(z)) then return Vector3.zero end
	return way * math.max(least - Tune.TOUCHES, 0)
end

-- An R6 arm part's frame in the torso (`side` 1 the right), pointing where it was aimed whatever the chest does.
local function armOf(row: TRow, first: number, side: number, chest: CFrame, lower: number): CFrame
	local unchest = chest:Inverse()
	local slide = unchest * Vector3.new(row[first + 1], row[first + 2] - lower, -row[first + 3])
	local arm = CFrame.new(1.5 * side + slide.X, 0.5 + slide.Y, slide.Z)
		* unchest
		* CFrame.Angles(0, rad(row[first + 5]), 0)
		* CFrame.Angles(rad(90 + row[first + 4]), 0, 0)
		* CFrame.new(0, -0.5, 0)
	return arm + outOfChest(arm)
end

local last = table.create(COUNT, 0)
local posed = table.create(COUNT, 0)

-- `walk`: how much it is on the move (0 to 1); `drag`: what it holds dragged after its motion (degrees: across, up, along).
function giantHandsBody.Step(self: TBody, dt: number, walk: number, drag: Vector3, roll: number)
	self.Clock += dt
	local row, clock = self.Row, self.Clock
	table.move(row, 1, COUNT, 1, last)
	local age = clock - self.At
	local one = self.Move
	if one then
		-- Ahead of the arms, but not from the first frame on: the press itself would be a jerk.
		local early = age + LEAD * smooth(age / 0.1)
		flow(self, one.Keys, TORSO + 1, TORSO + 6, early)
		flow(self, one.Keys, LEGS + 1, LEGS + 4, early)
		flow(self, one.Keys, RIGHT + 1, LEFT + 5, age)
		local step = one.Steps[self.Stepped + 1]
		if step and age >= step.At then
			self.Stepped += 1
			for index, foot in self.Feet do
				foot.From, foot.To = foot.Now, step.To[index]
				foot.At, foot.Seconds = clock + (index - 1) * 0.02, step.Seconds
			end
		end
	end
	if dt > 1e-4 then
		for channel = 1, COUNT do
			self.Speed[channel] = math.clamp((row[channel] - last[channel]) / dt, -Tune.SPEED_MOST, Tune.SPEED_MOST)
		end
	end

	table.move(row, 1, COUNT, 1, posed)
	local life = smooth((age - Tune.IDLES_AT) / Tune.IDLES_IN)
	local still = life * (1 - walk)
	if life > 0 then
		local phase = clock * 2 * pi / Tune.BREATH + 0.5 * sin(clock * 0.37)
		local breath, later = sin(phase), sin(phase - 0.55)
		local weight = math.tanh(2 * drift(clock, 0.8, 0.4))
		posed[1] += Tune.WEIGHT * weight * still
		posed[2] += Tune.BREATH_SINKS * breath * still
		posed[4] += Tune.BREATH_LEANS * breath * life
		posed[5] += Tune.WEIGHT_TURNS * drift(clock, 0.52, 3) * still
		posed[6] -= Tune.WEIGHT_TILTS * weight * still
		posed[RIGHT + 4] += (Tune.BREATH_LIFTS * later + Tune.ARM_DRIFTS * drift(clock, 0.83, 2) * (1 - walk)) * life
		posed[LEFT + 4] += (Tune.BREATH_LIFTS * sin(phase - 0.8) + Tune.ARM_DRIFTS * drift(clock, 0.74, 6.3) * (1 - walk)) * life
		posed[RIGHT + 5] += Tune.ARM_DRIFTS * drift(clock, 0.67, 5) * still
		posed[LEFT + 5] += Tune.ARM_DRIFTS * drift(clock, 0.61, 9.3) * still
	end
	posed[RIGHT + 4] += 0.5 * drag.Y - 0.7 * drag.Z + roll
	posed[LEFT + 4] += 0.5 * drag.Y - 0.7 * drag.Z - roll
	posed[RIGHT + 5] -= 0.6 * drag.X
	posed[LEFT + 5] -= 0.6 * drag.X
	for channel, left in Tune.WALKING do
		posed[channel] *= 1 + (left - 1) * walk
	end

	local chest = CFrame.Angles(0, rad(posed[5]), 0)
		* CFrame.Angles(rad(posed[4]), 0, 0)
		* CFrame.Angles(0, 0, rad(posed[6]))
	self.Torso = CFrame.new(posed[1], 3 + posed[2], posed[3]) * chest
	local lower = Tune.WALKING_LOWER * walk
	self.Right, self.Left = armOf(posed, RIGHT, 1, chest, lower), armOf(posed, LEFT, -1, chest, lower)
	local head = Tune.HEAD
	self.Head = CFrame.Angles(-head[1] * rad(posed[4]), 0, 0)
		* CFrame.Angles(0, -head[2] * rad(posed[5]), 0)
		* CFrame.Angles(0, 0, -head[3] * rad(posed[6]))
	for index, foot in self.Feet do
		local u = math.clamp((clock - foot.At) / foot.Seconds, 0, 1)
		foot.Now = foot.From:Lerp(foot.To, smooth(u))
		local tipped = rad(posed[LEGS + index * 2 - 1] + toHip(posed, foot.Now, if index == 1 then 1 else -1))
		local out = rad(posed[LEGS + index * 2])
		local lift = if (foot.To - foot.From).Magnitude > 0.05 then Tune.FOOT_LIFTS * sin(pi * u) ^ 2 else 0
		self.Legs[index] = CFrame.new(
			foot.Now.X,
			lift + 0.42 * (math.abs(sin(tipped)) + math.abs(sin(out))),
			foot.Now.Y
		) * CFrame.Angles(tipped, 0, (if index == 1 then 1 else -1) * out) * CFrame.new(0, 1, 0)
	end
end

return giantHandsBody
