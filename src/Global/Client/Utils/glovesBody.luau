-- The Boxing Gloves' body: HUSS (EmotesController/Bodies/Dances, Animations.md 82) thrown by a trigger. Its stances, its
-- feet, its curve and its times are that dance's, number for number; a punch is wound up against to a stop, there in three
-- frames, carried on a little further, and that is the next one's wind-up. What is the gloves' own: the hooks, the two from
-- below (out of its duck), and the arm that stays bent on a body standing right here.
-- Rows are the dance's: the torso slid and turned about its middle, an arm slid off its shoulder and turned on it in the
-- torso's axes, a leg by its own tip over its own sole. Everything is from the holder's feet (-Z the way they face).
local glovesBody = {}

local rad, sin, cos, pi = math.rad, math.sin, math.cos, math.pi

-- Seconds after the press: wound up (come to rest there), the fist out, carried on, the weight gathered under the other hand
-- (just before a held trigger's next press), and back on its toes.
local WOUND, OUT, CARRIED, GATHERED, HOME = 0.042, 0.1, 0.2, 0.325, 0.56
-- How far of the way to the next punch's wind-up it has gathered by then.
local GATHERS = 0.72
-- The chest and the legs go this much before the arms, which are thrown by them.
local LEAD = 0.016
local TORSO, RIGHT, LEFT, LEGS, COUNT = 0, 6, 12, 18, 22

type TStance = { Torso: { number }, Right: { number }, Left: { number }, Legs: { number } }
type TRow = { number }
type TKeys = { { At: number, Row: TRow } }

-- Dances' `aimed`: an arm of five numbers (off its shoulder across, up and ahead; over level; inward) as whoever stands
-- before it sees it, laid on the chest by the chest's whole turn.
local function aimed(torso: { number }, arm: { number }): { number }
	local chest = CFrame.Angles(rad(torso[4]), rad(torso[5]), rad(torso[6])):Inverse()
	local slide = chest * Vector3.new(arm[1], arm[2], -arm[3])
	local x, y, z = (chest * CFrame.Angles(0, rad(arm[5]), 0) * CFrame.Angles(rad(90 + arm[4]), 0, 0)):ToEulerAnglesXYZ()
	return { slide.X, slide.Y, slide.Z, math.deg(x), math.deg(y), math.deg(z) }
end

local function rowOf(stance: TStance): TRow
	local row = table.create(COUNT, 0)
	table.move(stance.Torso, 1, 6, TORSO + 1, row)
	table.move(aimed(stance.Torso, stance.Right), 1, 6, RIGHT + 1, row)
	table.move(aimed(stance.Torso, stance.Left), 1, 6, LEFT + 1, row)
	table.move(stance.Legs, 1, 4, LEGS + 1, row)
	return table.freeze(row)
end

-- HUSS's own, but that a hand not out is held some half a stud further off to its side and points a little less inward: a
-- glove two studs long went through his chin and his chest where the bare fist passed them.
local GUARD: TStance = {
	Torso = { 0, -0.45, 0.15, -23, -24, 0 },
	Right = { 0.12, 0.1, -0.1, 22, 12 },
	Left = { 0.1, 0.1, 0.1, 16, -12 },
	Legs = { -26, 6, 10, 5 },
}
local JAB: TStance = {
	Torso = { 0.18, -0.32, -0.5, -25, -54, -5 },
	Right = { 0.6, 0, -0.95, 8, -3 },
	Left = { 0.2, 0.84, 0.15, 14, -4 },
	Legs = { -24, 5, 17, 4 },
}
local CROSS: TStance = {
	Torso = { -0.25, -0.36, -0.72, -30, 58, 6 },
	Right = { -0.2, 1, 0.15, 14, 4 },
	Left = { -0.8, -0.06, -0.88, 8, 3 },
	Legs = { -70, 4, -4, 4 },
}
local WIND_RIGHT: TStance = {
	Torso = { 0.2, -0.45, 0.15, -16, -64, -6 },
	Right = { 0.58, 0.12, -0.95, 6, -4 },
	Left = { 0.2, 0.1, -0.35, 16, -8 },
	Legs = { -30, 5, 12, 4 },
}
local WIND_LEFT: TStance = {
	Torso = { -0.15, -0.5, 0.05, -18, 48, 5 },
	Right = { 0, 0.1, -0.35, 16, 6 },
	Left = { -0.4, 0.05, -1, 6, 4 },
	Legs = { -44, 4, 4, 4 },
}
local SLIP: TStance = {
	Torso = { 0.85, -0.6, 0.1, -20, -34, -27 },
	Right = { 0.25, -0.05, 0.2, 18, 4 },
	Left = { -0.12, 0.15, -0.3, 14, -2 },
	Legs = { -14, -4, 8, 30 },
}
local UNDER: TStance = {
	Torso = { 0.1, -1.3, -0.1, -42, -6, 0 },
	Right = { -0.05, 0.1, -0.35, 16, 3 },
	Left = { 0.05, 0.1, -0.25, 12, -3 },
	Legs = { -32, 8, 0, 8 },
}
local UP: TStance = {
	Torso = { -0.8, -0.65, 0.2, -16, -44, 22 },
	Right = { 0.05, 0.4, -1.1, 4, -4 },
	Left = { 0.1, 0.1, -0.35, 18, -10 },
	Legs = { -22, 30, 4, -4 },
}
-- What a punch goes on by, out there: the chest further in and round.
local CARRIES = { 0, -0.05, -0.16, -4, 9, 1 }

local function with(stance: TStance, change: { [string]: { number } }): TStance
	local made = table.clone(stance) :: any
	for name, value in change do
		made[name] = value
	end
	return made
end

-- `stance` gone on by CARRIES, turned the way `side` turns (1 the right hand's).
local function carried(stance: TStance, side: number, change: { [string]: { number } }?): TStance
	local torso = table.clone(stance.Torso)
	for channel, by in CARRIES do
		torso[channel] += if channel >= 5 then by * side else by
	end
	-- The chest further round, the drawn hand is a little further off it.
	local drawn = if side == 1 then "Left" else "Right"
	local arm = table.clone((stance :: any)[drawn])
	arm[1] -= side * 0.22
	arm[3] += 0.12
	return with(with(stance, { Torso = torso, [drawn] = arm }), change or {})
end

-- `following`: the torso of the next one's wind-up in the combination, whose place, lean and tilt it gathers to; the turn is
-- its own, which already is that wind-up.
local function punch(
	side: number,
	wound: TStance,
	out: TStance,
	following: { number },
	past: { [string]: { number } }?
): TKeys
	local on = carried(out, side, past)
	local torso = table.clone(on.Torso)
	for channel, to in following do
		if channel ~= 5 then
			torso[channel] += (to - torso[channel]) * GATHERS
		end
	end
	return table.freeze({
		{ At = WOUND, Row = rowOf(wound) },
		{ At = OUT, Row = rowOf(out) },
		{ At = CARRIED, Row = rowOf(on) },
		{ At = GATHERED, Row = rowOf(with(on, { Torso = torso })) },
		{ At = HOME, Row = rowOf(GUARD) },
	}) :: any
end

-- The hooks are the same two punches come round from the side, the elbow out; the two from below come up out of its duck.
local HOOK_RIGHT = with(CROSS, { Torso = { -0.3, -0.36, -0.62, -27, 59, 7 }, Right = { 0, 0.95, 0.1, 9, 16 } })
local HOOK_LEFT = with(JAB, { Torso = { 0.24, -0.34, -0.45, -24, -55, -6 }, Left = { 0, 0.84, 0.1, 9, -16 } })
local LOW_RIGHT, LOW_LEFT = { 0.35, -1, 0.05, -36, -46, -10 }, { -0.3, -1, 0, -36, 40, 9 }
local PUNCHES: { [string]: TKeys } = {
	RightStraight = punch(1, WIND_RIGHT, CROSS, WIND_LEFT.Torso),
	LeftStraight = punch(-1, WIND_LEFT, JAB, WIND_RIGHT.Torso),
	RightHook = punch(
		1,
		with(WIND_RIGHT, { Right = { 0.5, 0.1, -0.6, 5, -44 } }),
		HOOK_RIGHT,
		LOW_LEFT,
		{ Right = { -0.25, 0.95, 0, 7, 38 } }
	),
	LeftHook = punch(
		-1,
		with(WIND_LEFT, { Left = { -0.5, 0.1, -0.6, 5, 44 } }),
		HOOK_LEFT,
		WIND_RIGHT.Torso,
		{ Left = { 0.25, 0.84, 0, 7, -38 } }
	),
	RightUnder = punch(1, {
		Torso = LOW_RIGHT,
		Right = { 0.6, 0, -0.8, -34, -2 },
		Left = { 0.15, 0.1, -0.3, 14, -10 },
		Legs = { -34, 8, 10, 6 },
	}, {
		Torso = { -0.2, -0.3, -0.6, -16, 54, 5 },
		Right = { -0.1, 0.4, 0.2, 10, 5 },
		Left = { -0.8, -0.06, -0.88, 8, 3 },
		Legs = { -66, 4, 0, 4 },
	}, WIND_LEFT.Torso, { Torso = { -0.2, -0.02, -0.5, -3, 57, 4 }, Right = { -0.1, 0.6, 0.15, 36, 6 } }),
	LeftUnder = punch(-1, {
		Torso = LOW_LEFT,
		Right = { -0.1, 0.1, -0.3, 16, 10 },
		Left = { -0.55, 0, -0.8, -34, 2 },
		Legs = { -40, 6, 4, 8 },
	}, {
		Torso = { 0.16, -0.26, -0.45, -13, -52, -5 },
		Right = { 0.6, 0, -0.95, 8, -3 },
		Left = { 0.1, 0.4, 0.2, 10, -5 },
		Legs = { -24, 5, 15, 4 },
	}, LOW_RIGHT, { Torso = { 0.16, 0, -0.38, -2, -55, -4 }, Left = { 0.1, 0.55, 0.15, 36, -6 } }),
}

-- On its toes at rest, and now and then under something nobody else sees: the dance's slip, duck and rise.
local REST = rowOf(GUARD)
local DUCKS: TKeys = {
	{ At = 0.24, Row = rowOf(SLIP) },
	{ At = 0.44, Row = rowOf(UNDER) },
	{ At = 0.62, Row = rowOf(UP) },
	{ At = 1, Row = REST },
}
local BOUNCE_SECONDS, BOUNCE = 0.44, 0.13
glovesBody.BOUNCE_SECONDS = BOUNCE_SECONDS
local DUCK_EVERY, DUCK_SHARE = 3.6, 0.55

-- Where each sole stands (across, behind) in the guard and as each hand is out: every punch comes up out of the floor.
local STEP, STRIDE = 0.17, 0.09
local FEET = table.freeze({
	Guard = { Vector2.new(0.62, 0.75), Vector2.new(-0.55, -0.8) },
	Left = { Vector2.new(0.62, 0.55), Vector2.new(-0.55, -1.35) },
	Right = { Vector2.new(0.62, 1.35), Vector2.new(-0.55, -1) },
})

type TFoot = { From: Vector2, To: Vector2, At: number, Seconds: number, Now: Vector2 }
-- On the move the legs are the walk's own, and what stands on them is square enough to run: how much is left of the stance's
-- slide, drop and step ahead, of its lean, its turn and its tilt. The bounce, the duck and the sway are standing still's.
local WALKING = { 0, 0.3, 0.35, 0.45, 0.5, 0.25 }
-- A chest held up lifts its shoulders: the arms come down from it by this.
local WALKING_LOWER = 0.4
export type TBody = {
	Clock: number,
	At: number,
	Keys: TKeys?,
	Side: number,
	IsHome: boolean,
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
	return { From = at, To = at, At = -9, Seconds = STEP, Now = at }
end

function glovesBody.New(): TBody
	return {
		Clock = 0,
		At = -9,
		Keys = nil,
		Side = 1,
		IsHome = true,
		From = table.clone(REST),
		Speed = table.create(COUNT, 0),
		Row = table.clone(REST),
		Feet = { newFoot(FEET.Guard[1]), newFoot(FEET.Guard[2]) },
		Torso = CFrame.new(0, 3, 0),
		Right = CFrame.identity,
		Left = CFrame.identity,
		Legs = { CFrame.identity, CFrame.identity },
		Head = CFrame.identity,
	}
end

local function stepTo(self: TBody, stance: { Vector2 }, at: number, seconds: number)
	for index, foot in self.Feet do
		foot.From, foot.To = foot.Now, stance[index]
		-- The front one a moment after the back one.
		foot.At, foot.Seconds = at + (index - 1) * 0.015, seconds
	end
end

function glovesBody.Swing(self: TBody, kind: string)
	table.move(self.Row, 1, COUNT, 1, self.From)
	self.At = self.Clock
	self.Keys = PUNCHES[kind] or PUNCHES.RightStraight
	self.Side = if string.sub(kind, 1, 5) == "Right" then 1 else -1
	self.IsHome = false
	stepTo(self, if self.Side == 1 then FEET.Right else FEET.Left, self.Clock + OUT - STRIDE - 0.015, STRIDE)
end

local function smooth(share: number): number
	local t = math.clamp(share, 0, 1)
	return t * t * (3 - 2 * t)
end

-- The dance's curve: through each key at the speed between its neighbours, but come to rest in the first (the wind-up).
-- The channels from `first` to `last` at `age`, each key `lead` seconds early.
local function flow(self: TBody, keys: TKeys, first: number, last: number, age: number, lead: number)
	local row, from, speed = self.Row, self.From, self.Speed
	local count = #keys
	local index = 0
	while index < count and keys[index + 1].At - lead <= age do
		index += 1
	end
	if index == count then
		table.move(keys[count].Row, first, last, first, row)
		return
	end
	local startAt = if index == 0 then 0 else keys[index].At - lead
	local endAt = keys[index + 1].At - lead
	local long = endAt - startAt
	local s = math.clamp((age - startAt) / long, 0, 1)
	local s2, s3 = s * s, s * s * s
	local leave, reach, rise = (s3 - 2 * s2 + s) * long, (s3 - s2) * long, 3 * s2 - 2 * s3
	local a: TRow = if index == 0 then from else keys[index].Row
	local b = keys[index + 1].Row
	local before: TRow? = if index >= 2 then keys[index - 1].Row else nil
	local after: TRow? = if index >= 1 and index + 2 <= count then keys[index + 2].Row else nil
	local beforeAt = if before then keys[index - 1].At - lead else 0
	local afterAt = if after then keys[index + 2].At - lead else 0
	for channel = first, last do
		local p, q = a[channel], b[channel]
		local out = if index == 0
			then speed[channel]
			elseif before then (q - before[channel]) / (endAt - beforeAt)
			else 0
		local into = if after then (after[channel] - p) / (afterAt - startAt) else 0
		row[channel] = p + (q - p) * rise + out * leave + into * reach
	end
end

local ducked = glovesBody.New()
local posed = table.create(6, 0)

local last = table.create(COUNT, 0)

-- An R6 arm part's frame in the torso from its row (`side` 1 the right). `turned`: the chest the row was aimed from, seen
-- from the one it hangs on, so a chest held squarer still sends the fist where it was aimed.
local function armOf(row: TRow, first: number, side: number, turned: CFrame, lower: number): CFrame
	local slide = turned * Vector3.new(row[first + 1], row[first + 2], row[first + 3])
	return CFrame.new(1.5 * side + slide.X, 0.5 + slide.Y - lower, slide.Z)
		* turned
		* CFrame.Angles(rad(row[first + 4]), rad(row[first + 5]), rad(row[first + 6]))
		* CFrame.new(0, -0.5, 0)
end

-- `walk`: how much it is on the move (0 to 1).
function glovesBody.Step(self: TBody, dt: number, walk: number)
	self.Clock += dt
	local row = self.Row
	table.move(row, 1, COUNT, 1, last)
	local clock = self.Clock
	local age = clock - self.At
	local keys = self.Keys
	if keys then
		flow(self, keys, TORSO + 1, TORSO + 6, age, LEAD)
		flow(self, keys, LEGS + 1, LEGS + 4, age, LEAD)
		flow(self, keys, RIGHT + 1, LEFT + 6, age, 0)
		if not self.IsHome and age > 0.44 then
			self.IsHome = true
			stepTo(self, FEET.Guard, clock, STEP)
		end
	else
		table.move(REST, 1, COUNT, 1, row)
	end
	-- What it does while nobody is hit comes in as the last punch goes home.
	local idle = smooth((age - 0.4) / 0.3) * (1 - walk)
	if idle > 0 then
		local beat = clock / BOUNCE_SECONDS
		row[2] += BOUNCE * cos(2 * pi * beat) * idle
		row[1] += 0.12 * sin(pi * beat) * idle
		row[5] += 4 * sin(pi * beat) * idle
		row[4] += 1.5 * sin(2 * pi * beat) * idle
		local since = (age - 1.4) % DUCK_EVERY
		if age > 1.4 and since < 1 then
			flow(ducked, DUCKS, 1, COUNT, since, 0)
			for channel = 1, COUNT do
				row[channel] += (ducked.Row[channel] - REST[channel]) * DUCK_SHARE * (1 - walk)
			end
		end
	end
	if dt > 1e-4 then
		for channel = 1, COUNT do
			self.Speed[channel] = math.clamp((row[channel] - last[channel]) / dt, -900, 900)
		end
	end

	for channel, left in WALKING do
		posed[channel] = row[channel] * (1 + (left - 1) * walk)
	end
	local aimedFrom = CFrame.Angles(rad(row[4]), rad(row[5]), rad(row[6]))
	local chest = CFrame.Angles(rad(posed[4]), rad(posed[5]), rad(posed[6]))
	self.Torso = CFrame.new(posed[1], 3 + posed[2], posed[3]) * chest
	local turned = chest:Inverse() * aimedFrom
	self.Right, self.Left =
		armOf(row, RIGHT, 1, turned, WALKING_LOWER * walk), armOf(row, LEFT, -1, turned, WALKING_LOWER * walk)
	-- The eyes stay ahead: what the chest turned under them, taken back.
	self.Head = CFrame.Angles(-0.7 * rad(posed[4]), -0.85 * rad(posed[5]), -0.6 * rad(posed[6]))
	for index, foot in self.Feet do
		local u = math.clamp((clock - foot.At) / foot.Seconds, 0, 1)
		foot.Now = foot.From:Lerp(foot.To, smooth(u))
		local tipped, out = rad(row[LEGS + index * 2 - 1]), rad(row[LEGS + index * 2])
		local lift = if (foot.To - foot.From).Magnitude > 0.05 then 0.3 * sin(pi * u) ^ 2 else 0
		self.Legs[index] = CFrame.new(
			foot.Now.X,
			lift + 0.42 * (math.abs(sin(tipped)) + math.abs(sin(out))),
			foot.Now.Y
		) * CFrame.Angles(tipped, 0, (if index == 1 then 1 else -1) * out) * CFrame.new(0, 1, 0)
	end
end

return glovesBody
