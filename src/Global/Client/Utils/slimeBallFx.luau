-- The Slime Ball as every client draws it (over slimeFx): a ball of jelly grown in the hand and thrown, its face first and
-- its tail streaming; on what it hits it slaps flat, leaves a splash of itself round their head, and is thrown up over the
-- crowd, where it is seen to draw out, pinch and be two, hanging there face to face; then each drops its own way onto the
-- monster the server gave it (SlimeBallCore's beats), and the last ones pop. One with nobody to go for sits on the floor, breathing and looking round. Said when by the SlimeBall
-- kind.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local flungBodies = require(script.Parent.flungBodies)
local fxBudget = require(script.Parent.fxBudget)
local slimeFx = require(script.Parent.slimeFx)
local springStep = require(script.Parent.springStep)
local SlimeBallCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBallCore)

local slimeBallFx = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local GENERATIONS = SlimeBallCore.GENERATIONS

local Tune = table.freeze({
	-- Grown in the hand from GROW_FROM of its size on a spring, wobbling; one the server never answers for goes after
	-- GIVE_UP. In first person it is drawn this much smaller there, and grows to its size as it goes.
	GROW_FROM = 0.15,
	GROW_OMEGA = 30,
	GROW_DAMP = 0.36,
	GIVE_UP = 0.7,
	NEAR_SCALE = 0.42,
	NEAR_GROWS = 0.22,
	SWELL_EVERY = 0.05,
	-- The throw's arc, over the straight line between its ends, at most, and a stud of it for each of the way.
	THROW_UP = 8.5,
	THROW_UP_PER_STUD = 0.26,
	-- Off a body: up to the top (SlimeBallCore's HIGH) this much either way, its first moment squashed on the head it hit
	-- (SQUASHED seconds, to FLAT of its height), drawn out UP_STRETCH as it goes.
	HIGH_SPREAD = 1.2,
	SQUASHED = 0.05,
	SQUASH_TO = 0.42,
	UP_STRETCH = 1.45,
	-- The two at the top: one drawn out and pinched, from this narrow to this wide (of the model's own); then two, this far
	-- apart (of their own height, either way), turned this far to one another, bobbing.
	DRAW_FROM = 0.5,
	DRAW_TO = 1.3,
	APART = 0.62,
	LOOKS = math.rad(48),
	BOB = 0.3,
	-- Down onto its body: off sideways and a little up, then steeply (the pulls of its curve).
	DIVE_OUT = table.freeze({ 0, 11, 9, 8 }),
	DIVE_UP = 9,
	DIVE_DOWN = 22,
	-- One that was turned in the air, or leaps off the floor: up, and down.
	HOP_UP = 24,
	HOP_DOWN = 24,
	-- A half turns from the other onto its own way over this share of its dive.
	TURNS = 0.4,
	-- Drawn out along its way by its speed (a share for each stud a second), at most; and the wobble it is born with:
	-- how far, how fast it swings and how fast it dies.
	STRETCH = 0.0055,
	STRETCH_MOST = 1.42,
	WOBBLE = 0.26,
	WOBBLE_SWING = 34,
	WOBBLE_DIES = 7,
	-- One turn over about its own way on a hop, some to the left and some to the right.
	ROLLS = math.rad(200),
	-- What comes off it as it flies: a drop each this many seconds, none this near the eye.
	DRIP_EVERY = 0.035,
	DRIP_CLEAR = 6,
	-- Sitting: it slaps flat, wobbles, and breathes this deep at this pace; it looks round, hopping on the spot now and
	-- then.
	SIT_KICK = -9,
	SIT_OMEGA = 21,
	SIT_DAMP = 0.16,
	LOOK_EVERY = NumberRange.new(0.28, 0.5),
	LOOK_HOP = 7,
	-- Counts, by what is thrown.
	SWELL = { Pixels = NumberRange.new(2, 3) },
	THROW = { Bars = NumberRange.new(4, 6), Drops = NumberRange.new(8, 11), Deep = NumberRange.new(3, 5) },
	THROW_NEAR = { Drops = NumberRange.new(4, 6), Deep = NumberRange.new(2, 3) },
	DRIP = { Drops = NumberRange.new(1, 1), Deep = NumberRange.new(0, 1) },
	SPLAT = {
		Core = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		DeepBars = NumberRange.new(2, 3),
		Drops = NumberRange.new(11, 15),
		Deep = NumberRange.new(5, 7),
		Fat = NumberRange.new(2, 3),
	},
	SPLIT = {
		Core = NumberRange.new(1, 1),
		Drops = NumberRange.new(5, 8),
		Bubbles = NumberRange.new(2, 4),
	},
	POP = {
		Core = NumberRange.new(1, 1),
		Skin = NumberRange.new(1, 1),
		Shell = NumberRange.new(9, 12),
		Drops = NumberRange.new(9, 12),
		Deep = NumberRange.new(4, 6),
		Bubbles = NumberRange.new(4, 6),
	},
	WET = { Lip = NumberRange.new(1, 1) },
	-- The splash round a hit body's head, by generation, for a body of 5 studs.
	CAPS = table.freeze({ 1.4, 1.15, 0.95, 0.75 }),
	-- The last ones pop over the heads, where they are seen.
	POP_UP = 2.6,
	CAP_AT = 0.68,
	-- A burst's size and how much of it is thrown, by generation: the first is the biggest, the eight are many.
	SIZE = table.freeze({ 1.5, 1.2, 0.95, 1.35 }),
	MORE = table.freeze({ 1.2, 0.75, 0.5, 0.55 }),
	-- The puddle a splat leaves (5.4 studs at size 1), and its fat drops: how many, how big.
	PRINTS = table.freeze({ 1.7, 1.25, 1, 0.95 }),
	GLOBS = table.freeze({ 5, 3, 2, 1.6 }),
	GLOB_SIZE = table.freeze({ 1, 0.8, 0.62, 0.55 }),
	CHEST = 2.5,
	-- A ball the server says no more of goes this long after it was due.
	LOST = 1.2,
	-- The dealt reach a ball's burst is drawn for.
	DRAWN_REACH = 4,
})

export type TBodies = flungBodies.TBodies
slimeBallFx.Bodies = nil :: TBodies?

-- What is seen as it happens, for the kind's sounds and the view (generation, whether it is the local player's, and which of its throw's hits it is).
slimeBallFx.OnSplat = nil :: ((at: Vector3, generation: number, isOwn: boolean, count: number) -> ())?
slimeBallFx.OnPop = nil :: ((at: Vector3, isOwn: boolean, count: number) -> ())?
slimeBallFx.OnSit = nil :: ((at: Vector3, generation: number) -> ())?
slimeBallFx.OnLeap = nil :: ((at: Vector3, generation: number) -> ())?

-- A ball on its way: a curve from From (left at Out, the pull it leaves with) to its body's chest as drawn now, or Spot.
type TBall = {
	Generation: number,
	IsOwn: boolean,
	Reach: number,
	-- How many times its size it is (a giant's), and what its throw's balls count their hits in.
	Size: number,
	Count: { Hits: number },
	Jelly: slimeFx.TJelly?,
	-- Up and in two with its other half, until it drops; nil after, and for one alone.
	Pair: TPair?,
	Side: number,
	Body: number,
	Spot: Vector3,
	From: Vector3,
	Out: Vector3,
	In: Vector3,
	LeftAt: number,
	Seconds: number,
	-- The way it looked as it left, how it rolls, and its size at its birth against its own (first person's).
	Look: Vector3,
	Roll: number,
	Grows: number,
	At: Vector3,
	Velocity: Vector3,
	DripsAt: number,
	-- On the floor: its squash and its speed, when it looks elsewhere next, and the way it looks.
	IsSitting: boolean,
	Squash: number,
	Speed: number,
	LooksAt: number,
	Height: number,
	Rise: number,
}
type TPair = {
	-- One until the pinch is over, then the two.
	Jelly: slimeFx.TJelly?,
	-- Where it was born and the top it goes to.
	At: Vector3,
	Top: Vector3,
	Generation: number,
	Size: number,
	-- The way its halves draw apart, and the way it looks.
	Across: Vector3,
	Look: Vector3,
	BornAt: number,
	-- Its shorter half's hop, whose shares are its beats.
	Seconds: number,
	HasRisen: boolean,
	HasParted: boolean,
}
type THeld = {
	Jelly: slimeFx.TJelly?,
	Hand: () -> (CFrame?, boolean),
	Tall: number,
	Size: number,
	Speed: number,
	BornAt: number,
	SwellsAt: number,
}

local balls: { [number]: TBall } = {}
local splits: { TPair } = {}
local helds: { [string]: THeld } = {}
local random = Random.new()
local lastThrow = { At = -1, IsOwn = false, Count = { Hits = 0 } }

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

local function chestOf(id: number): Vector3?
	local bodies = slimeBallFx.Bodies
	if not bodies or id <= 0 then return nil end
	local frame = bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = bodies.Shape(id)
	return frame.Position + UP * (if shape then shape.x else Tune.CHEST)
end

-- The flat way from `at` to whoever watches.
local function toEye(at: Vector3): Vector3
	local way = (Workspace.CurrentCamera.CFrame.Position - at) * FLAT
	return if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
end

-- `ball` off from `from`: `out` its pull as it leaves, `seconds` to its end.
local function send(ball: TBall, from: Vector3, out: Vector3, pull: Vector3, seconds: number)
	ball.From, ball.Out, ball.In = from, out, pull
	ball.LeftAt, ball.Seconds = slimeFx.Now(), math.max(seconds, 0.05)
	ball.IsSitting = false
end

local function newBall(
	generation: number,
	isOwn: boolean,
	reach: number,
	size: number,
	count: { Hits: number },
	body: number,
	spot: Vector3
): TBall
	return {
		Generation = generation,
		IsOwn = isOwn,
		Reach = reach,
		Size = size,
		Count = count,
		Jelly = nil,
		Pair = nil,
		Side = 1,
		Body = body,
		Spot = spot,
		From = spot,
		Out = Vector3.zero,
		In = Vector3.zero,
		LeftAt = 0,
		Seconds = 1,
		Look = Vector3.zAxis,
		Roll = 0,
		Grows = 1,
		At = spot,
		Velocity = Vector3.zero,
		DripsAt = 0,
		IsSitting = false,
		Squash = 1,
		Speed = 0,
		LooksAt = 0,
		Height = 0,
		Rise = 0,
	}
end

-- ================================================================ In the hand

-- A ball grows in the hand `hand` says each frame (its place, and whether it is seen from first person), for `key`, until it
-- is thrown (Throw, or Release for a pad's).
function slimeBallFx.Hold(key: string, hand: () -> (CFrame?, boolean), tall: number)
	slimeBallFx.Release(key)
	helds[key] = {
		Jelly = slimeFx.Take("SlimeBall"),
		Hand = hand,
		Tall = tall,
		Size = Tune.GROW_FROM,
		Speed = 0,
		BornAt = slimeFx.Now(),
		SwellsAt = 0,
	}
end

-- It leaves the hand: where it was, and how big against its size; nil when none was held.
function slimeBallFx.Release(key: string): (Vector3?, number)
	local held = helds[key]
	if not held then return nil, 1 end
	helds[key] = nil
	slimeFx.Give(held.Jelly)
	local frame, isNear = held.Hand()
	return if frame then frame.Position else nil, held.Size * (if isNear then Tune.NEAR_SCALE else 1)
end

local function stepHeld(key: string, held: THeld, now: number, dt: number)
	local frame, isNear = held.Hand()
	if not frame or now - held.BornAt > Tune.GIVE_UP then
		slimeBallFx.Release(key)
		return
	end
	held.Size, held.Speed = springStep(held.Size, held.Speed, 1, Tune.GROW_OMEGA, Tune.GROW_DAMP, dt)
	local tall = held.Tall * held.Size * (if isNear then Tune.NEAR_SCALE else 1)
	local jelly = held.Jelly
	-- Its swelling is a wobble: tall as it fills, wide as it settles.
	if jelly then slimeFx.Pose(jelly, frame, tall, slimeFx.Upright(math.clamp(1 + held.Speed * 0.03, 0.7, 1.35))) end
	if now < held.SwellsAt or isNear then return end
	held.SwellsAt = now + Tune.SWELL_EVERY
	local out = random:NextUnitVector()
	slimeFx.Burst("Swell", Tune.SWELL, frame.Position + out * 2.1, -out)
end

-- ================================================================ In the air

-- Ball `id` thrown from `from` at body `body` (0: the floor at `spot`), there in `seconds`; `size` is how big it left the hand
-- against its own. Its splat reaches `reach`; `giant` times its size out of a Giant Slime's mouth.
function slimeBallFx.Throw(
	id: number,
	from: Vector3,
	size: number,
	body: number,
	spot: Vector3,
	seconds: number,
	reach: number,
	isOwn: boolean,
	giant: number
)
	local to = chestOf(body) or spot
	-- A giant's two are one throw.
	local now = slimeFx.Now()
	if giant <= 1 or now - lastThrow.At > 0.3 or lastThrow.IsOwn ~= isOwn then
		lastThrow = { At = now, IsOwn = isOwn, Count = { Hits = 0 } }
	end
	local ball = newBall(1, isOwn, reach, giant, lastThrow.Count, body, spot)
	local way = to - from
	local up = math.min(way.Magnitude * Tune.THROW_UP_PER_STUD, Tune.THROW_UP) * 4
	send(ball, from, way + UP * up, way - UP * up, seconds)
	ball.Look = if (way * FLAT).Magnitude > 0.1 then (way * FLAT).Unit else Vector3.zAxis
	ball.Grows = size
	ball.Jelly = slimeFx.Take("SlimeBall")
	balls[id] = ball
	local isNear = slimeFx.Away(from) < Tune.DRIP_CLEAR
	slimeFx.Burst("Throw", if isNear then Tune.THROW_NEAR else Tune.THROW, from, way, if isNear then 0.5 else 1)
end

-- Ball `id` goes for another from where it is: through the air it bends onto its new way, off the floor it jumps.
function slimeBallFx.Turn(id: number, body: number, spot: Vector3, seconds: number)
	local ball = balls[id]
	if not ball then return end
	local wasSitting = ball.IsSitting
	ball.Body, ball.Spot = body, spot
	local to = chestOf(body) or spot
	local up = UP * Tune.HOP_UP
	-- Its other half goes on alone.
	if ball.Pair then
		ball.Pair = nil
		ball.Jelly = ball.Jelly or slimeFx.Take("SlimeBall")
	end
	if wasSitting then
		send(ball, ball.At, (to - ball.At) * 0.5 + up, (to - ball.At) * 0.5 - UP * Tune.HOP_DOWN, seconds)
		local onLeap = slimeBallFx.OnLeap
		if onLeap then onLeap(ball.At, ball.Generation) end
	else
		send(ball, ball.At, ball.Velocity * seconds, (to - ball.At) * 0.5 - UP * Tune.HOP_DOWN * 0.7, seconds)
	end
end

local function letGo(id: number)
	local ball = balls[id]
	if not ball then return end
	slimeFx.Give(ball.Jelly)
	balls[id] = nil
end

-- The floor under a splat at `at`, wet.
local function wet(at: Vector3, generation: number, giant: number): Vector3
	local floor = slimeFx.Floor(at)
	-- One high over the floor (a boss's chest) leaves its wet on the body alone.
	if at.Y - floor.Y < 9 then
		local size = Tune.PRINTS[generation] * random:NextNumber(0.9, 1.1) * giant
		slimeFx.Burst("Wet", Tune.WET, floor + UP * 0.05, UP, size)
		slimeFx.Puddle("Wet", floor, size)
	end
	return floor
end

-- Body `id` takes a ball of `generation` on the head, from the side of `from`: pressed into the floor under it, a splash of
-- jelly round its head and shoulders that slides off.
local function slap(id: number, generation: number, giant: number, from: Vector3)
	local bodies = slimeBallFx.Bodies
	if not bodies or id <= 0 then return end
	flungBodies.Nudge(bodies, id, "Dip", from)
	local size = Tune.CAPS[generation] * (0.6 + 0.4 * giant)
	local shape, isBoss = bodies.Shape(id)
	local tall = if shape then shape.y else 5
	local function head(): CFrame?
		local frame = bodies.GetCFrame(id)
		if not frame then return nil end
		return CFrame.new(frame.Position + UP * (tall * Tune.CAP_AT + flungBodies.DipOf(id))) * frame.Rotation
	end
	local at = head()
	if at and size > 0 and not isBoss then slimeFx.Cap(at, size * math.clamp(tall / 5, 0.8, 1.6), head) end
end

export type THalf = { Id: number, Body: number, Spot: Vector3, Seconds: number }

-- The ball of generation `generation` met a body, or the floor, at `at`: two of it now, `halves`, or with none it popped.
function slimeBallFx.Land(id: number, generation: number, at: Vector3, isHit: boolean, halves: { THalf })
	local ball = balls[id]
	local isOwn = ball ~= nil and ball.IsOwn
	local reach = if ball then ball.Reach else Tune.DRAWN_REACH
	-- Where this client drew it come down, as near as its body still stands.
	if ball and (ball.At - at).Magnitude < 8 then at = ball.At end
	local back = if ball and ball.Velocity.Magnitude > 1 then -ball.Velocity.Unit + UP * 0.8 else UP
	letGo(id)

	local count = if ball then ball.Count else { Hits = 0 }
	local giant = if ball then ball.Size else 1
	count.Hits += 1
	local size = Tune.SIZE[generation] * reach / Tune.DRAWN_REACH
	local more = Tune.MORE[generation]
	local floor = wet(at, generation, giant)
	slimeFx.Globs(at, Tune.GLOBS[generation], Tune.GLOB_SIZE[generation] * giant, 14, 17, floor.Y)
	if ball and isHit then slap(ball.Body, generation, giant, floor - ball.Velocity * FLAT) end
	if #halves == 0 then
		slimeFx.Burst("Pop", Tune.POP, at + UP * Tune.POP_UP, UP, size, more)
		local onPop = slimeBallFx.OnPop
		if onPop then onPop(at, isOwn, count.Hits) end
		return
	end

	slimeFx.Burst("Splat", Tune.SPLAT, at, back, size, more)
	if generation == 1 then slimeFx.Flash(at, 1) end
	local onSplat = slimeBallFx.OnSplat
	if onSplat then onSplat(at, generation, isOwn, count.Hits) end

	-- The two draw apart across the view, the one that goes left on the left: whoever watches sees both leave.
	local look = toEye(at)
	local across = UP:Cross(look)
	local first, second = halves[1], halves[2]
	local toFirst = (chestOf(first.Body) or first.Spot) - at
	local toSecond = if second then (chestOf(second.Body) or second.Spot) - at else -toFirst
	if (toFirst - toSecond):Dot(across) < 0 then across = -across end
	local younger = generation + 1
	local high = SlimeBallCore.Tune.HIGH[younger] + random:NextNumber(-Tune.HIGH_SPREAD, Tune.HIGH_SPREAD)
	local top = Vector3.new(at.X, floor.Y + 3, at.Z)
		+ UP * high * (0.7 + 0.3 * giant)
		+ across * random:NextNumber(-2, 2)
	local pair: TPair = {
		Jelly = slimeFx.Take("SlimeBall"),
		At = at,
		Top = top,
		Generation = younger,
		Size = giant,
		Across = across,
		Look = look,
		BornAt = slimeFx.Now(),
		Seconds = if second then math.min(first.Seconds, second.Seconds) else first.Seconds,
		HasRisen = false,
		HasParted = false,
	}
	table.insert(splits, pair)
	for index, half in halves do
		local side = if index == 1 then 1 else -1
		local born = newBall(younger, isOwn, reach, giant, count, half.Body, half.Spot)
		send(born, at, Vector3.zero, Vector3.zero, half.Seconds)
		born.Pair = pair
		born.Side = side
		born.Look = look
		born.Roll = (if random:NextNumber() < 0.5 then 1 else -1) * Tune.ROLLS * random:NextNumber(0.2, 1)
		balls[half.Id] = born
	end
end

-- Ball `id` has nobody to go for: it sits where it came down.
function slimeBallFx.Sit(id: number, at: Vector3)
	local ball = balls[id]
	if not ball then return end
	local floor = slimeFx.Floor(at)
	ball.IsSitting = true
	ball.LeftAt = slimeFx.Now()
	ball.Spot = floor
	ball.At = floor
	ball.Squash, ball.Speed = 0.6, Tune.SIT_KICK
	ball.Height, ball.Rise = 0, 0
	ball.Look = toEye(floor)
	ball.LooksAt = slimeFx.Now() + 0.35
	slimeFx.Give(ball.Jelly)
	ball.Jelly = slimeFx.Take("Slimeling")
	slimeFx.Burst("Splat", Tune.SPLAT, floor + UP * 0.4, UP, 0.6, 0.35)
	wet(floor, ball.Generation, ball.Size)
	local onSit = slimeBallFx.OnSit
	if onSit then onSit(floor, ball.Generation) end
end

-- ================================================================ The frame

local function stepSitting(ball: TBall, now: number, dt: number)
	if now >= ball.LooksAt then
		ball.LooksAt = now + between(Tune.LOOK_EVERY)
		local angle = random:NextNumber(-1.3, 1.3)
		local eye = toEye(ball.Spot)
		ball.Look = CFrame.Angles(0, angle, 0):VectorToWorldSpace(eye)
		if ball.Height <= 0 then ball.Rise = Tune.LOOK_HOP end
	end
	ball.Squash, ball.Speed = springStep(ball.Squash, ball.Speed, 1, Tune.SIT_OMEGA, Tune.SIT_DAMP, dt)
	if ball.Height > 0 or ball.Rise > 0 then
		ball.Rise -= 60 * dt
		ball.Height += ball.Rise * dt
		if ball.Height <= 0 then
			ball.Height, ball.Rise = 0, 0
			ball.Speed -= 5
		end
	end
	local jelly = ball.Jelly
	if not jelly then return end
	local tall = GENERATIONS[ball.Generation].Tall * ball.Size
	local squash = math.clamp(ball.Squash, 0.4, 1.6)
	local at = ball.Spot + UP * (ball.Height + tall * squash / 2)
	ball.At = ball.Spot + UP * ball.Height
	slimeFx.Pose(jelly, CFrame.lookAlong(at, ball.Look), tall, slimeFx.Upright(squash))
end

-- Where `ball` is `share` of the way along its curve, and its speed there.
local function curve(ball: TBall, to: Vector3, share: number): (Vector3, Vector3)
	local t2, t3 = share * share, share * share * share
	local at = ball.From * (2 * t3 - 3 * t2 + 1)
		+ ball.Out * (t3 - 2 * t2 + share)
		+ to * (3 * t2 - 2 * t3)
		+ ball.In * (t3 - t2)
	local speed = ball.From * (6 * t2 - 6 * share)
		+ ball.Out * (3 * t2 - 4 * share + 1)
		+ to * (6 * share - 6 * t2)
		+ ball.In * (3 * t2 - 2 * share)
	return at, speed / ball.Seconds
end

-- What is thrown up off a body, till its halves part (each is then its ball's own to draw). False once it has.
local function stepPair(pair: TPair, now: number): boolean
	local beats = SlimeBallCore.Tune
	local since = now - pair.BornAt
	local share = since / pair.Seconds
	local jelly = pair.Jelly
	if share >= beats.PARTS then
		pair.HasParted = true
		slimeFx.Burst(
			"Split",
			Tune.SPLIT,
			pair.Top,
			UP,
			Tune.SIZE[pair.Generation - 1] * pair.Size,
			Tune.MORE[pair.Generation - 1]
		)
		slimeFx.Give(jelly)
		return false
	end
	local tall = GENERATIONS[pair.Generation].Tall * pair.Size
	local frame = CFrame.lookAlong(pair.At, pair.Look)
	if share < beats.RISES then
		if not jelly then return true end
		-- Quick off the head, slowing into the top.
		local up = 1 - (1 - share / beats.RISES) ^ 2
		local at = pair.At:Lerp(pair.Top, up)
		local press = math.clamp(since / Tune.SQUASHED, 0, 1)
		local long = if press < 1
			then Tune.SQUASH_TO + (Tune.UP_STRETCH - Tune.SQUASH_TO) * press * press
			else 1 + (Tune.UP_STRETCH - 1) * (1 - up)
		slimeFx.Pose(jelly, frame.Rotation + at, tall * 1.15, slimeFx.Upright(long))
		return true
	end
	if not pair.HasRisen then
		pair.HasRisen = true
		slimeFx.Give(jelly)
		jelly = slimeFx.Take("SlimeSplit")
		pair.Jelly = jelly
	end
	if not jelly then return true end
	local wide = Tune.DRAW_FROM
		+ (Tune.DRAW_TO - Tune.DRAW_FROM) * smooth((share - beats.RISES) / (beats.PARTS - beats.RISES))
	local thin = 1 / math.sqrt(wide)
	slimeFx.Pose(jelly, frame.Rotation + pair.Top, tall, Vector3.new(wide, thin, thin))
	return true
end

-- `ball` while it is up with its other half: where it is, and once they are two, itself hanging there and looking at the
-- other. False when it drops.
local function pairedFrame(ball: TBall, pair: TPair, now: number): boolean
	local beats = SlimeBallCore.Tune
	local share = (now - pair.BornAt) / pair.Seconds
	if share >= beats.LEAVES then return false end
	ball.At = pair.Top
	ball.Velocity = Vector3.zero
	if not pair.HasParted then return true end

	local jelly = ball.Jelly or slimeFx.Take("SlimeBall")
	ball.Jelly = jelly
	local tall = GENERATIONS[pair.Generation].Tall * pair.Size
	local hangs = (share - beats.PARTS) / (beats.LEAVES - beats.PARTS)
	local apart = tall * (0.5 + (Tune.APART - 0.5 + 0.35) * (1 - (1 - hangs) ^ 3))
	local out = pair.Across * ball.Side
	ball.At = pair.Top + out * apart + UP * math.sin(hangs * math.pi) * Tune.BOB * tall * 0.5
	ball.Out = out
	-- Each turned from whoever watches toward the other.
	local look = pair.Look * math.cos(Tune.LOOKS) - out * math.sin(Tune.LOOKS)
	ball.Look = look
	if jelly then
		local wobble = 1 + math.sin(hangs * math.pi * 3) * (1 - hangs) * Tune.WOBBLE
		slimeFx.Pose(jelly, CFrame.lookAlong(ball.At, look), tall, slimeFx.Upright(wobble))
	end
	return true
end

local function stepFlying(ball: TBall, now: number)
	local since = now - ball.LeftAt
	if ball.Pair then
		if pairedFrame(ball, ball.Pair, now) then return end
		-- Off the top, down onto its own.
		ball.Pair = nil
		ball.Jelly = ball.Jelly or slimeFx.Take("SlimeBall")
		local to = chestOf(ball.Body) or ball.Spot
		local out = ball.Out * Tune.DIVE_OUT[ball.Generation] + UP * Tune.DIVE_UP
		send(ball, ball.At, out, (to - ball.At) * 0.5 - UP * Tune.DIVE_DOWN, ball.LeftAt + ball.Seconds - now)
		since = 0
	end
	local share = math.clamp(since / ball.Seconds, 0, 1)
	local chest = chestOf(ball.Body)
	if chest then ball.Spot = chest end
	local at, velocity = curve(ball, ball.Spot, share)
	ball.At, ball.Velocity = at, velocity

	local jelly = ball.Jelly
	if not jelly then return end
	local tall = GENERATIONS[ball.Generation].Tall * ball.Size
	local grown = 1 + (ball.Grows - 1) * (1 - smooth(since / Tune.NEAR_GROWS))
	local speed = velocity.Magnitude
	local way = if speed > 0.5 then velocity / speed else ball.Look
	local look = ball.Look:Lerp(way, smooth(share / Tune.TURNS))
	if look.Magnitude < 0.05 then look = way end
	local frame = CFrame.lookAlong(at, look, if math.abs(look.Unit.Y) > 0.98 then Vector3.zAxis else UP)
	local wobble = math.sin(since * Tune.WOBBLE_SWING) * math.exp(-since * Tune.WOBBLE_DIES) * Tune.WOBBLE
	local long = math.clamp(1 + speed * Tune.STRETCH + wobble, 0.65, Tune.STRETCH_MOST)
	slimeFx.Pose(jelly, frame * CFrame.Angles(0, 0, ball.Roll * smooth(share)), tall * grown, slimeFx.Along(long))
	if now < ball.DripsAt or slimeFx.Away(at) < Tune.DRIP_CLEAR then return end
	ball.DripsAt = now + Tune.DRIP_EVERY / math.max(fxBudget.Scale(), 0.4)
	slimeFx.Burst("Drip", Tune.DRIP, at, UP, Tune.SIZE[ball.Generation] * ball.Size)
end

function slimeBallFx.Step(dt: number)
	local now = slimeFx.Now()
	for key, held in helds do
		stepHeld(key, held, now, dt)
	end
	for index = #splits, 1, -1 do
		if stepPair(splits[index], now) then continue end
		table.remove(splits, index)
	end
	for id, ball in balls do
		if now - ball.LeftAt > ball.Seconds + Tune.LOST + (if ball.IsSitting then 2 else 0) then
			letGo(id)
		elseif ball.IsSitting then
			stepSitting(ball, now, dt)
		else
			stepFlying(ball, now)
		end
	end
end

return slimeBallFx
