-- Dragon Form's way back, from the moment its time is up (DragonFormCore.Back): the beast draws its weight back over its
-- haunches, rears up off its hands with its wings thrown open, and shrinks from there onto the player who has been inside
-- it: their body stands where its trunk is, so they come up out of it, land in their knees, straighten hips first and
-- breathe out. Every piece goes into what it came from and never fades: the big wings are laid joint by joint on the worn
-- ones as those are held open (WORN: fit.py's numbers), the tail on the worn tail, and go on shrinking under them into the
-- back; a player who wears none sees the same without what is left standing.
-- Curves only: what is drawn is dragonFormShow's, what is thrown dragonBackFx's. A row is dragonBody's (the kit's axes: its
-- left -X, +Y ahead, +Z up), a place of the player's the game's, from the floor under them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local dragonBody = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dragonBody)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)

local dragonFormBack = {}

local Back = DragonFormCore.Back
local soft, smooth = DragonFormCore.Soft, DragonFormCore.Smooth
local IX = dragonBody.IX

local Tune = table.freeze({
	-- Out of whatever it was doing over this long.
	BLEND = 0.26,
	-- The feet step in under it: when each lifts (the left, the right), for how long, how high, and to where.
	STEP_AT = table.freeze({ 0.04, 0.15 }) :: { number },
	STEP_SECONDS = 0.22,
	STEP_HIGH = 1,
	STEP_X = 1.9,
	STEP_Y = -0.8,
	-- The big wing over the worn one, where they change over (fit.py's).
	RATIO = 0.43,
	-- The worn ones' sizes there.
	WINGS_FROM = 1.5,
	TAIL_FROM = 1.35,
	-- Its trunk is this much under the pitch of the torso it goes into at the hips, the spine and the chest.
	TRUNK = table.freeze({ 0.76, 0.12, 0.12 }) :: { number },
	-- It rears no higher than this many studs over the floor in the open: under a lower roof all of it is as much smaller.
	TALL = 17,
	SMALLEST = 0.4,
	-- Where on the torso the worn wings turn and the worn tail begins, and where the beast's chest and head go.
	SHOULDER = Vector3.new(0, 0.62, 1.02),
	TAIL_ROOT = Vector3.new(0, -0.6, 0.45),
	CHEST = Vector3.new(0, 0.35, 0.05),
	HEAD = Vector3.new(0, 1.45, 0),
	-- A piece this small (times itself) is inside the body it went into, and is put away.
	GONE_BODY = 0.12,
	GONE_WINGS = 0.04,
	GONE_TAIL = 0.04,
	GONE_NECK = 0.065,
})
dragonFormBack.Tune = Tune

-- ============================== Curves ==============================

type TCurve = (at: number) -> number

local PER_SECOND = 120
local OVER, GONE = Back.OVER / Back.SLOWER, Back.GONE / Back.SLOWER
local COUNT = math.ceil((Back.END / Back.SLOWER + 0.3) * PER_SECOND)

-- Through `keys` (time, value, time, value ...) with no corner and no way past any of them, then followed by a spring
-- (rad/s, damping ratio): one curve, worked out once.
local function track(rate: number, damping: number, keys: { number }): TCurve
	local count = #keys // 2
	local slope = table.create(count, 0)
	local function rise(index: number): number
		return (keys[index * 2 + 2] - keys[index * 2]) / (keys[index * 2 + 1] - keys[index * 2 - 1])
	end
	for index = 2, count - 1 do
		local before, after = rise(index - 1), rise(index)
		if before * after > 0 then slope[index] = 2 * before * after / (before + after) end
	end
	local function goal(at: number): number
		if at <= keys[1] then return keys[2] end
		if at >= keys[count * 2 - 1] then return keys[count * 2] end
		local index = 1
		while at > keys[index * 2 + 1] do
			index += 1
		end
		local gap = keys[index * 2 + 1] - keys[index * 2 - 1]
		local s = (at - keys[index * 2 - 1]) / gap
		local s2, s3 = s * s, s * s * s
		return (2 * s3 - 3 * s2 + 1) * keys[index * 2]
			+ (s3 - 2 * s2 + s) * slope[index] * gap
			+ (-2 * s3 + 3 * s2) * keys[index * 2 + 2]
			+ (s3 - s2) * slope[index + 1] * gap
	end
	local values = table.create(COUNT + 1)
	local value, speed = goal(0), 0
	for index = 0, COUNT do
		values[index + 1] = value
		for part = 0, 1 do
			local pull = rate * rate * (goal((index + part / 2) / PER_SECOND) - value) - 2 * damping * rate * speed
			speed += pull / (2 * PER_SECOND)
			value += speed / (2 * PER_SECOND)
		end
	end

	return function(at: number): number
		local x = math.clamp(at * PER_SECOND, 0, COUNT)
		local index = math.min(math.floor(x), COUNT - 1)
		return values[index + 1] + (values[index + 2] - values[index + 1]) * (x - index)
	end
end

-- The beast. Sizes are times its own; lengths, of its limbs, tail and neck; the rest degrees and studs over how it stands.
local size = track(26, 0.9, { 0, 1, 0.26, 1, 0.42, 0.93, 0.6, 0.76, 0.78, 0.52, 0.92, 0.31, 1.06, 0.15, 1.2, 0.1 })
local wingSize =
	track(26, 0.9, { 0, 1, 0.3, 1.02, 0.5, 0.98, 0.7, 0.83, 0.9, 0.63, 1.02, 0.44, 1.14, 0.14, 1.22, 0.02 })
local tailSize = track(26, 0.9, { 0, 1, 0.24, 1, 0.5, 0.86, 0.7, 0.68, 0.86, 0.54, 1.02, 0.36, 1.14, 0.12, 1.22, 0.02 })
local neckSize = track(26, 0.9, { 0, 1, 0.3, 1, 0.5, 0.86, 0.7, 0.58, 0.86, 0.34, 1, 0.13, 1.1, 0.04 })
local limbLength = track(24, 1, { 0, 1, 0.5, 1, 0.9, 0.62, 1.1, 0.5 })
local tailLength = track(24, 1, { 0, 1, 0.22, 1, 0.6, 0.8, 0.86, 0.82, 1.1, 0.7 })
local neckLength = track(24, 1, { 0, 1, 0.28, 0.94, 0.55, 0.62, 0.8, 0.34, 1, 0.24 })
-- How far it is reared (0 to 1): the hips lead, the spine and the chest come after.
local rear = track(15, 0.72, { 0, 0, 0.16, 0.05, 0.24, 0.1, 0.52, 0.94, 0.62, 1 })
local sink = track(20, 0.7, { 0, 0, 0.16, -1.5, 0.24, -1.4, 0.5, 0.55, 0.7, 0.3 })
local ahead = track(18, 0.9, { 0, 0, 0.12, -0.5, 0.24, 0, 0.5, 2, 0.7, 2.2 })
local bow = track(15, 0.7, { 0, 0, 0.14, 0.4, 0.3, 0.45, 0.5, 0.75, 0.74, 1 })
-- The wings: out of its fold into the open arch over it, then onto the worn ones, then folded with them.
local arch = track(17, 0.62, { 0, 0, 0.05, 0, 0.4, 1 })
local laid = track(26, 1, { 0, 0, 0.56, 0, 0.88, 1 })
local fold = track(10, 0.72, { 0, 0, 0.99, 0, 1.46, 1 })

-- The player. The torso's middle over the floor (never lower than their legs hold it), how far it leans, then the rest.
local height = track(20, 0.5, { 0, 5.6, 0.6, 5.6, 0.72, 5, 0.86, 3.6, 0.98, 2, 1.08, 2, 1.36, 3 })
local lean = track(12, 0.5, { 0, 6, 0.72, 8, 0.98, 36, 1.08, 34, 1.36, 0 })
local front = track(18, 0.62, { 0, 12, 0.74, 20, 0.97, 62, 1.08, 60, 1.38, 0 })
local rearLeg = track(18, 0.66, { 0, -8, 0.74, -24, 0.97, -92, 1.08, -88, 1.42, 0 })
local armRight = track(14, 0.42, { 0, 46, 0.76, 50, 0.98, 26, 1.1, 20, 1.42, 0 })
local armLeft = track(13, 0.42, { 0, 46, 0.78, 50, 1, -36, 1.12, -34, 1.46, 0 })
local armsOut = track(13, 0.42, { 0, -10, 0.78, -8, 1, 34, 1.12, 30, 1.48, 0 })
local nod = track(11, 0.45, { 0, -34, 1.08, -34, 1.2, -26, 1.5, 0 })
-- One breath let go: the chest and head give a little and come back.
local breath = track(12, 0.9, { 0, 0, 1.36, 0, 1.48, -0.6, 1.66, 1, 1.92, 0 })

-- What the player wears that is not the Dragon's: on the body, and on the back.
local wornBody = track(18, 0.6, { 0, 0.6, 0.8, 0.6, 1.05, 1 })
local wornBack = track(12, 0.6, { 0, 0.03, OVER, 0.03, 1.36, 1 })
local wornWings = track(12, 0.62, { 0, Tune.WINGS_FROM, OVER + 0.03, Tune.WINGS_FROM, 1.42, 1 })
local wornTail = track(12, 0.62, { 0, Tune.TAIL_FROM, OVER + 0.03, Tune.TAIL_FROM, 1.42, 1 })

-- How large what the player wears is drawn `age` seconds in, into `to`.
function dragonFormBack.Worn(age: number, to: { Wings: number, Tail: number, Back: number, Body: number })
	local at = age / Back.SLOWER
	to.Wings, to.Tail, to.Back, to.Body = wornWings(at), wornTail(at), wornBack(at), wornBody(at)
end

-- ============================== The wings ==============================

local WINGS = table.freeze({ "up", "fwd", "elbow", "over", "off", "fan", "bend", "roll" })
type TWing = { [string]: number }
-- Thrown open over it as it rears.
local ARCHED: TWing =
	table.freeze({ up = 30, fwd = 50, elbow = 52, over = -22, off = 34, fan = 1.04, bend = -8, roll = -8 })

-- The worn wings' poses as they fold (DragonWings' nine numbers) and the big ones laid on each (fit.py, RATIO).
type TWorn = { At: number, Pose: { number }, Big: TWing }
local WORN: { TWorn } = table.freeze({
	{
		At = 0,
		Pose = { 24, 10, -4, 124, 101.5, 79, 56.5, -4, -6 },
		Big = { up = 22.6, fwd = 48.7, elbow = 88.9, over = -22.7, off = 24.3, fan = 1.15, bend = 5.4, roll = -13.2 },
	},
	{
		At = 0.3,
		Pose = { 16, 6, -4, 89.3, 73.1, 56.9, 40.7, 0, 0 },
		Big = { up = 15.5, fwd = 53.1, elbow = 88.9, over = -13, off = 56.7, fan = 0.959, bend = -13, roll = -18.3 },
	},
	{
		At = 0.62,
		Pose = { 9, 3, -2, 49.6, 40.6, 31.6, 22.6, 0, 0 },
		Big = { up = 13.2, fwd = 59.6, elbow = 88.9, over = 6.8, off = 97.7, fan = 0.617, bend = -26.1, roll = -10.8 },
	},
	{
		At = 1,
		Pose = { 0, 0, 0, 0, 0, 0, 0, 0, 0 },
		Big = { up = 10.6, fwd = 67.7, elbow = 88.8, over = 17.4, off = 143.9, fan = 0.261, bend = -10, roll = -3.8 },
	},
}) :: any
-- What is left of the big wing's arm and forearm where its joints are the worn one's, and those from their parents' (the
-- game's axes, the left's).
local ARM, FORE = 0.989, 0.662
local ARM_BONE = Vector3.new(-3.6, 0.8, 1.25)
local FORE_BONE = Vector3.new(-4.2, 0.35, -2.95)

local function between(share: number): (TWorn, TWorn, number)
	local index = 1
	while index < #WORN - 1 and share > WORN[index + 1].At do
		index += 1
	end
	local a, b = WORN[index], WORN[index + 1]
	return a, b, math.clamp((share - a.At) / (b.At - a.At), 0, 1.1)
end

-- The worn wings' nine numbers `age` seconds in, into `into`.
function dragonFormBack.WornPose(age: number, into: { number })
	local a, b, s = between(fold(age / Back.SLOWER))
	for index = 1, 9 do
		into[index] = a.Pose[index] + (b.Pose[index] - a.Pose[index]) * s
	end
end

-- ============================== The beast's row ==============================

-- Everything one way back keeps: what it begins from, and what was worked out last.
export type TState = {
	From: { number },
	FromChest: Vector3,
	Row: { number },
	Sizes: any,
	Pose: any,
	-- How large each piece is drawn, times its own, and how far it is moved onto what it goes into.
	Drawn: { [string]: number },
	-- Cut short: how large it was.
	Whole: { [string]: number },
	Shift: { [string]: CFrame },
	-- Under a low roof.
	Low: number,
	IsGone: boolean,
	Torso: CFrame,
	Limbs: { [string]: CFrame },
	Bones: { [string]: Bone },
}

function dragonFormBack.New(row: { number }, chest: Vector3, room: number?): TState
	return {
		From = table.clone(row),
		FromChest = chest,
		Row = table.create(#row, 0),
		Sizes = { All = 1, Wings = 1, Tail = 1, Neck = 1, Body = 1, Lengths = { Neck = 1, Tail = 1, Limbs = 1 } },
		Pose = {},
		Drawn = { Body = 1, Wings = 1, Tail = 1, Neck = 1 },
		Whole = { Body = 1, Wings = 1, Tail = 1, Neck = 1 },
		Shift = {},
		Low = if room then math.clamp(room / Tune.TALL, Tune.SMALLEST, 1) else 1,
		IsGone = false,
		Torso = CFrame.identity,
		Limbs = {},
		Bones = {},
	}
end

local FEET = table.freeze({ { "FL", -1 }, { "FR", 1 } })
local HANDS = table.freeze({ "HL", "HR" })
-- Its hands folded before its chest, in the chest's own space at rest (the left's; the limb's solver mirrors it).
local HAND_AIR = table.freeze({ ax = -1.7, ay = 1.7, az = 2.2, afoot = -58, atoes = -20 })
-- Its tail on the worn one as that hangs: each length off the one before it, once its trunk stands (degrees up), and its
-- swing.
local TAIL_HANG = table.freeze({ 52, -4, 3, 10, 6, 6 })

local function rowAt(state: TState, age: number, tilt: number)
	local from, row = state.From, state.Row
	local begun = soft(age / Tune.BLEND)
	for index, value in from do
		row[index] = value
	end
	local function toward(name: string, value: number, share: number)
		local index = IX[name]
		row[index] += (value - row[index]) * share
	end
	-- What it was doing is let go of.
	for _, name in { "x", "bank", "croll", "cyaw", "hyaw", "jaw", "tongue", "fire", "travel" } do
		toward(name, 0, begun)
	end

	-- The trunk: up to where the torso it goes into stands.
	local up = 90 - tilt
	toward("hips", 0, begun)
	toward("spine", 0, begun)
	toward("chest", 0, begun)
	row[IX.hips] += up * Tune.TRUNK[1] * rear(age)
	row[IX.spine] += up * Tune.TRUNK[2] * rear(age - 0.035)
	row[IX.chest] += up * Tune.TRUNK[3] * rear(age - 0.07)
	toward("y", 0, begun)
	toward("z", 0, begun)
	row[IX.y] += ahead(age)
	row[IX.z] += sink(age)

	-- The hind feet step in under it one after the other, the hands leave the floor and are folded.
	for index, foot in FEET do
		local name, side = foot[1] :: any, foot[2] :: any
		local at = (age - Tune.STEP_AT[index]) / Tune.STEP_SECONDS
		local share = smooth(at)
		toward(`{name}x`, -Tune.STEP_X, share)
		toward(`{name}y`, Tune.STEP_Y + 0.35 * side, share)
		toward(`{name}z`, 0.54, begun)
		row[IX[`{name}z`]] += Tune.STEP_HIGH * math.sin(math.pi * math.clamp(at, 0, 1))
		for _, own in { "foot", "out", "toes", "air" } do
			toward(`{name}{own}`, 0, math.max(begun, share))
		end
		toward(`{name}set`, 1, begun)
		toward(`{name}wide`, 0.25, share)
	end
	for index, hand in HANDS do
		local share = soft((age - 0.2 - 0.03 * index) / 0.3)
		for name, value in HAND_AIR do
			toward(`{hand}{name}`, value, math.max(share, begun))
		end
		toward(`{hand}air`, 1, share)
		toward(`{hand}out`, 0, begun)
		toward(`{hand}wide`, 0.3, share)
	end

	-- The neck draws in and bows over the chest, the head last.
	local bowed = bow(age)
	toward("n1", -8 * bowed - 14 * rear(age), begun)
	toward("n2", -20 * bowed, begun)
	toward("n3", -34 * bow(age - 0.03), begun)
	toward("n4", -30 * bow(age - 0.05), begun)
	toward("aim", -4 - 40 * bow(age - 0.06), begun)

	-- The tail curls in, then hangs as the worn one does.
	local hung = rear(age - 0.05)
	for index = 1, 6 do
		local late = soft((age - 0.03 * index) / 0.4)
		toward(`t{index}`, TAIL_HANG[index] * hung + (1 - hung) * (if index < 3 then -4 else 5), late)
		toward(
			`s{index}`,
			7 * math.sin(math.pi * math.clamp((age - 0.05 * index) / 0.75, 0, 1)) * (1 - 0.1 * index),
			late
		)
	end

	-- The wings.
	local a, b, s = between(fold(age))
	for _, side in { "L", "R" } do
		-- The left a moment after the right: never the two as one.
		local lag = if side == "L" then 0.014 else 0
		local open, on = arch(age - lag), laid(age - lag)
		row[IX[`{side}furl`]] *= 1 - soft((age - lag) / 0.2)
		for _, name in WINGS do
			local index = IX[`{side}{name}`]
			local big = a.Big[name] + (b.Big[name] - a.Big[name]) * s
			local value = row[index] + (ARCHED[name] - row[index]) * open
			row[index] = value + (big - value) * on
		end
	end
end

-- ============================== The player ==============================

local HIP, FOOT = 1, 2

-- How high the torso's middle has to be for a leg swung `degrees` to stand on the floor and not in it.
local function stand(torso: CFrame, side: number, degrees: number): number
	local leg = torso * CFrame.new(side * 0.5, -HIP, 0) * CFrame.Angles(math.rad(degrees), 0, 0)
	local least = math.huge
	for _, z in { -0.5, 0.5 } do
		least = math.min(least, (leg * Vector3.new(0, -FOOT, z)).Y, (leg * Vector3.new(0, 0, z)).Y)
	end
	return least
end

local function poseAt(state: TState, age: number, ground: CFrame, trunk: Vector3, scale: number)
	local let = breath(age)
	local tilt = lean(age) + 3.5 * let
	local turn = CFrame.Angles(-math.rad(tilt), 0, 0)
	local right, left = front(age), rearLeg(age)
	local high = height(age) - 0.05 * let
	local low = math.min(stand(turn, 1, right + tilt), stand(turn, -1, left + tilt))
	high = math.max(high, -low)
	-- Until it goes in they are where its trunk is, in the middle of it.
	local inside = 1 - soft((age - 0.7) / 0.26)
	local middle = Vector3.new(0, high, 0):Lerp(trunk * scale, inside)
	local torso = ground * CFrame.new(middle) * turn
	state.Torso = torso
	local limbs = state.Limbs
	local out = armsOut(age)
	limbs.Torso = torso
	limbs.Head = torso * CFrame.new(0, 1, 0) * CFrame.Angles(math.rad(nod(age) - 9 * let), 0, 0) * CFrame.new(0, 0.5, 0)
	limbs["Right Arm"] = torso
		* CFrame.new(1.5, 0.75, 0)
		* CFrame.Angles(math.rad(armRight(age)), 0, math.rad(out + 2 * let))
		* CFrame.new(0, -0.75, 0)
	limbs["Left Arm"] = torso
		* CFrame.new(-1.5, 0.75, 0)
		* CFrame.Angles(math.rad(armLeft(age)), 0, -math.rad(out + 2 * let))
		* CFrame.new(0, -0.75, 0)
	limbs["Right Leg"] = torso
		* CFrame.new(0.5, -1, 0)
		* CFrame.Angles(math.rad(right + tilt), 0, 0)
		* CFrame.new(0, -1, 0)
	limbs["Left Leg"] = torso
		* CFrame.new(-0.5, -1, 0)
		* CFrame.Angles(math.rad(left + tilt), 0, 0)
		* CFrame.new(0, -1, 0)
end

-- ============================== One frame ==============================

local function boneOf(state: TState, body: any, name: string): Bone?
	local found = state.Bones[name]
	if found then return found end
	local wings = body.Skins.Wings
	local bone = if wings then wings:FindFirstChild(name, true) else nil
	if bone then state.Bones[name] = bone end
	return bone
end

-- The big wings' arms drawn in to the worn ones' lengths, `share` of the way.
local function shorten(state: TState, body: any, share: number)
	local wings = body.Skins.Wings
	local model = if wings then wings.Parent else nil
	if share <= 0 or not model then return end
	local scale = model:GetScale()
	for index, side in { "L", "R" } do
		local mirror = Vector3.new(if index == 1 then 1 else -1, 1, 1)
		for name, off in { WingFore = ARM_BONE * (ARM - 1), WingHand = FORE_BONE * (FORE - 1) } do
			local bone = boneOf(state, body, `{name}_{side}`)
			if bone then bone.Transform = bone.Transform.Rotation + off * mirror * (scale * share) end
		end
	end
end

-- Moves a piece so `from` (a frame of it, as drawn) is `share` of the way onto `to`, turned and all.
local function seat(state: TState, body: any, name: string, from: CFrame, to: CFrame, share: number)
	local skin = body.Skins[name]
	local moved = from:Lerp(to, share) * from:Inverse()
	state.Shift[name] = moved
	if skin and state.Drawn[name] > 0 then skin.CFrame = moved * skin.CFrame end
end

-- The chest's and the hips' turn on a torso that stands.
local CHEST_TURN = CFrame.Angles(math.rad(90), 0, 0)
local HIPS_TURN = CFrame.Angles(math.rad(90 * Tune.TRUNK[1]), 0, 0)

-- Lays the beast on `ground` (the floor under the player, -Z the way they face) `age` seconds in, `dt` on, with the player's
-- own body in it (Limbs, Torso). `torso`: theirs is somebody else's to pose (cut short): it goes into that one.
function dragonFormBack.Step(state: TState, body: any, age: number, dt: number, ground: CFrame, torso: CFrame?)
	local at = age / Back.SLOWER
	rowAt(state, at, lean(at))
	local low = 1 + (state.Low - 1) * smooth(at / 0.35)
	local all = size(at) * low
	-- Its trunk's middle, between its hips and its chest, the game's axes.
	local row, chest = state.Row, body:ChestOf(state.Row) :: Vector3
	local hips = Vector3.new(row[IX.x], row[IX.z] + 5.15, 2.9 - row[IX.y])
	local trunk = hips:Lerp(Vector3.new(chest.X, chest.Z, -chest.Y), 0.55)
	poseAt(state, at, ground, trunk, all)
	local into = torso or state.Torso
	if at >= GONE then
		if state.IsGone then return end
		state.IsGone = true
		for name in state.Drawn do
			state.Drawn[name] = 0
		end
		state.Sizes.Wings, state.Sizes.Tail, state.Sizes.Neck, state.Sizes.Body = 0, 0, 0, 0
		body:SetSizes(state.Sizes)
		body:Pose(state.Row, state.Pose)
		return
	end

	local sizes, drawn = state.Sizes, state.Drawn
	drawn.Body = if size(at) < Tune.GONE_BODY then 0 else all
	drawn.Wings = if wingSize(at) < Tune.GONE_WINGS then 0 else wingSize(at) * low
	drawn.Tail = if tailSize(at) < Tune.GONE_TAIL then 0 else tailSize(at) * low
	drawn.Neck = if neckSize(at) < Tune.GONE_NECK then 0 else neckSize(at) * low
	sizes.All = all
	sizes.Body = if drawn.Body > 0 then 1 else 0
	sizes.Wings, sizes.Tail, sizes.Neck = drawn.Wings / all, drawn.Tail / all, drawn.Neck / all
	sizes.Lengths.Neck, sizes.Lengths.Tail, sizes.Lengths.Limbs = neckLength(at), tailLength(at), limbLength(at)
	body:SetSizes(sizes)

	-- It shrinks about the floor between its feet, then onto the torso it goes into.
	local natural = ground * (Vector3.new(chest.X, chest.Z, -chest.Y) * all)
	local place = state.FromChest:Lerp(natural, soft(at / Tune.BLEND))
	place = place:Lerp(into * Tune.CHEST, soft((at - 0.6) / 0.34))
	local pose = state.Pose
	table.clear(pose)
	pose.Dt = dt
	pose.ChestAt = place
	pose.TailRate = 12 + 14 * smooth((at - 0.6) / 0.25)
	pose.TailDamp = 1
	pose.IsTailFree = true
	body:Pose(state.Row, pose)

	local on = soft((at - 0.52) / 0.36)
	local right, left = body:BoneAt("WingArm_R") :: CFrame, body:BoneAt("WingArm_L") :: CFrame
	local shoulders = (body:Chest() :: CFrame).Rotation + (right.Position + left.Position) / 2
	-- Once the worn wings stand in for them, they go on into the back.
	local sunk = soft((at - OVER) / 0.22)
	local inward = Vector3.new(1, 1, 1 - 0.85 * sunk)
	seat(state, body, "Wings", shoulders, into * CFrame.new(Tune.SHOULDER * inward) * CHEST_TURN, on)
	local tail = (body:BoneAt("Hips") :: CFrame).Rotation + (body:BoneAt("Tail1") :: CFrame).Position
	seat(state, body, "Tail", tail, into * CFrame.new(Tune.TAIL_ROOT * inward) * HIPS_TURN, on)
	local head = body:BoneAt("Head") :: CFrame
	seat(state, body, "Neck", head, head.Rotation + into * Tune.HEAD, soft((at - 0.66) / 0.28))
	shorten(state, body, laid(at))
end

-- Cut short (they went down, a scene has them): as it was, folding its wings, all of it is drawn into the body it had, whose
-- `torso` is somebody else's to move. True once it is in there.
function dragonFormBack.Short(state: TState, body: any, age: number, dt: number, torso: CFrame): boolean
	local share = age / Back.SHORT
	local from, row = state.From, state.Row
	local begun = soft(share * 1.4)
	for index, value in from do
		row[index] = value
	end
	for _, side in { "L", "R" } do
		local furl = IX[`{side}furl`]
		row[furl] += (1 - row[furl]) * begun
	end
	for index = 1, 4 do
		row[IX[`n{index}`]] -= 26 * begun
	end
	local left = 1 - 0.97 * soft(share)
	local sizes, drawn, whole = state.Sizes, state.Drawn, state.Whole
	sizes.All = whole.Body * left
	for name, much in whole do
		sizes[name] = much / whole.Body
		drawn[name] = much * left
	end
	sizes.Lengths.Neck, sizes.Lengths.Tail, sizes.Lengths.Limbs = 1 - 0.7 * begun, 1 - 0.5 * begun, 1 - 0.4 * begun
	body:SetSizes(sizes)
	local pose = state.Pose
	table.clear(pose)
	pose.Dt = dt
	pose.ChestAt = state.FromChest:Lerp(torso * Tune.CHEST, soft(share * 1.15))
	pose.IsTailFree = true
	body:Pose(row, pose)
	state.Torso = torso
	return share >= 1
end

return dragonFormBack
