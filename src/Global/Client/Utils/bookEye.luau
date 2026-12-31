-- The Eye Book's living eye: where its iris looks, how far its lids are shut and how thin its slit is, from the time and
-- what its holder does. Numbers in, numbers out: no Instance is touched, nothing is allocated in a frame, and between
-- two moves nothing changes, so whoever writes the welds writes nothing.
--
-- The eye's space is the cover's: +Y up the book, the cover facing -Z, so +X is to the left of whoever looks at it.
local bookEye = {}

local Tune = table.freeze({
	-- How far the iris goes from the middle, studs, and how much of it the glint follows (it is the light's, not the eye's).
	REACH_X = 0.13,
	REACH_Y = 0.045,
	GLINT_FOLLOWS = 0.35,
	-- A lid's way from hidden in the cover to meeting the other, and how far the slit sinks into the iris to be thin.
	UP_TRAVEL = 0.325,
	LOW_TRAVEL = 0.16,
	SLIT_SINK = 0.0115,
	-- A jump of the eye: its seconds, and more for each stud of it. Then it holds, briefly or long.
	JUMP_SECONDS = 0.035,
	JUMP_SECONDS_A_STUD = 0.13,
	GLANCE_SHARE = 0.4,
	GLANCE = NumberRange.new(0.18, 0.5),
	STARE = NumberRange.new(0.9, 2.7),
	-- The share of jumps that come back to look straight out, and the least a jump is, studs.
	HOME_SHARE = 0.35,
	LEAST_JUMP = 0.05,
	-- A blink: down, a moment shut, up slower; now and then a second at once; a wide jump may carry one.
	BLINK_DOWN = 0.08,
	BLINK_SHUT = 0.035,
	BLINK_UP = 0.19,
	BLINK_EVERY = NumberRange.new(2.4, 6.5),
	TWICE_SHARE = 0.2,
	TWICE_AFTER = 0.09,
	JUMP_BLINK_SHARE = 0.3,
	JUMP_BLINK_FROM = 0.15,
	-- The upper lid at rest (0 wide, 1 shut), and what looking all the way down adds to it, or up to the lower one.
	REST = 0.09,
	FOLLOW_UP = 0.12,
	FOLLOW_LOW = 0.14,
	-- Attacking: held on the aim, wide and thin-slitted this long after the last shot.
	ATTACK_SECONDS = 0.7,
	-- Left alone this long it drowses: the lids sink, it hardly looks about, and its blinks are heavy.
	DROWSY_AFTER = 9,
	DROWSY_UP = 0.5,
	DROWSY_LOW = 0.24,
	DROWSY_HOLD = 1.8,
	DROWSY_BLINK = 2.6,
	-- How fast the lids and the slit go where they are sent, a second: when it starts, when it settles, as it drowses.
	STARTLE_RATE = 34,
	SETTLE_RATE = 7,
	DROWSY_RATE = 1.6,
	-- Nearer than this to where it is going, it is there.
	THERE = 0.004,
})
bookEye.Tune = Tune
bookEye.PIECES = table.freeze({ "LidUp", "LidLow", "Iris", "Slit", "Glint" })

export type TState = {
	Clock: number,
	Random: Random,
	-- Where the iris is, and the jump it is on: from, to, since when, how long.
	X: number,
	Y: number,
	FromX: number,
	FromY: number,
	ToX: number,
	ToY: number,
	JumpAt: number,
	JumpSeconds: number,
	NextJump: number,
	-- The blink it is on (when it began, how many times slower than a plain one), the next, and whether that one is a second.
	BlinkAt: number,
	BlinkSlow: number,
	NextBlink: number,
	IsSecond: boolean,
	-- The lids as held (0 wide, 1 shut) before a blink, and the slit (0 wide, 1 thin).
	HeldUp: number,
	HeldLow: number,
	Up: number,
	Low: number,
	Thin: number,
	AttackAt: number,
	StirredAt: number,
}

local function between(state: TState, range: NumberRange): number
	return state.Random:NextNumber(range.Min, range.Max)
end

-- `seed`: a holder's own, so two books never look about together. It begins shut and opens.
function bookEye.New(seed: number): TState
	return {
		Clock = 0,
		Random = Random.new(seed),
		X = 0,
		Y = 0,
		FromX = 0,
		FromY = 0,
		ToX = 0,
		ToY = 0,
		JumpAt = 0,
		JumpSeconds = 0,
		NextJump = 0.8,
		BlinkAt = -math.huge,
		BlinkSlow = 1,
		NextBlink = 2,
		IsSecond = false,
		HeldUp = 1,
		HeldLow = 1,
		Up = 1,
		Low = 1,
		Thin = 0,
		AttackAt = -math.huge,
		StirredAt = 0,
	}
end

local function jump(state: TState, x: number, y: number)
	state.FromX, state.FromY = state.X, state.Y
	state.ToX, state.ToY = x, y
	state.JumpAt = state.Clock
	local dx, dy = x - state.X, y - state.Y
	state.JumpSeconds = Tune.JUMP_SECONDS + Tune.JUMP_SECONDS_A_STUD * math.sqrt(dx * dx + dy * dy)
end

local function blink(state: TState, slow: number)
	state.BlinkAt = state.Clock
	state.BlinkSlow = slow
end

-- Where a point of the world is for the eye, -1 to 1 each way, from the cover's frame.
function bookEye.Toward(cover: CFrame, target: Vector3): (number, number)
	local toward = cover:PointToObjectSpace(target)
	if toward.Magnitude < 1e-3 then return 0, 0 end
	toward = toward.Unit
	return math.clamp(toward.X * 1.4, -1, 1), math.clamp(toward.Y * 1.4, -1, 1)
end

-- A shot: the eye goes to the aim (-1 to 1 each way) and stays on it. Only an aim that has moved makes it jump again.
function bookEye.Attack(state: TState, x: number, y: number)
	x, y = x * Tune.REACH_X, y * Tune.REACH_Y
	local isNew = state.Clock - state.AttackAt > Tune.ATTACK_SECONDS
	state.AttackAt = state.Clock
	state.StirredAt = state.Clock
	if isNew or math.abs(x - state.ToX) + math.abs(y - state.ToY) > Tune.LEAST_JUMP / 2 then jump(state, x, y) end
	-- A blink it was on is thrown open, never waited for.
	if isNew then state.BlinkAt = -math.huge end
end

-- Kept from drowsing: a book on show is watched, whatever its holder does.
function bookEye.Stir(state: TState)
	state.StirredAt = state.Clock
end

-- The covers clapped shut: a blink with the blow.
function bookEye.Flinch(state: TState)
	blink(state, 1)
end

local function lookAbout(state: TState, isAttacking: boolean, isDrowsy: boolean)
	local clock = state.Clock
	if isAttacking then
		state.NextJump = clock + 0.25
	elseif clock >= state.NextJump then
		local random = state.Random
		local hold = between(state, if random:NextNumber() < Tune.GLANCE_SHARE then Tune.GLANCE else Tune.STARE)
		state.NextJump = clock + (if isDrowsy then hold * Tune.DROWSY_HOLD else hold)
		local reach = if isDrowsy then 0.45 else 1
		local x = random:NextNumber(-1, 1) * Tune.REACH_X * reach
		local y = random:NextNumber(-1, 1) * Tune.REACH_Y * reach
		if math.abs(state.X) + math.abs(state.Y) > Tune.LEAST_JUMP and random:NextNumber() < Tune.HOME_SHARE then
			x, y = 0, 0
		elseif math.abs(x - state.X) < Tune.LEAST_JUMP then
			x = if state.X > 0 then x - Tune.REACH_X * 0.8 else x + Tune.REACH_X * 0.8
		end
		x = math.clamp(x, -Tune.REACH_X, Tune.REACH_X)
		if math.abs(x - state.X) > Tune.JUMP_BLINK_FROM and random:NextNumber() < Tune.JUMP_BLINK_SHARE then
			blink(state, 1)
		end
		jump(state, x, y)
	end

	local k = math.clamp((clock - state.JumpAt) / math.max(state.JumpSeconds, 1e-3), 0, 1)
	k = 1 - (1 - k) * (1 - k)
	state.X = state.FromX + (state.ToX - state.FromX) * k
	state.Y = state.FromY + (state.ToY - state.FromY) * k
end

-- How far shut the blink holds the lids this frame (0 none, 1 shut).
local function blinking(state: TState, isAttacking: boolean, isDrowsy: boolean): number
	local clock = state.Clock
	if isAttacking then
		state.NextBlink = math.max(state.NextBlink, clock + 0.6)
	elseif clock >= state.NextBlink then
		blink(state, if isDrowsy then Tune.DROWSY_BLINK else 1)
		state.IsSecond = not state.IsSecond and not isDrowsy and state.Random:NextNumber() < Tune.TWICE_SHARE
		state.NextBlink = clock
			+ (
				if state.IsSecond
					then Tune.BLINK_DOWN + Tune.BLINK_SHUT + Tune.BLINK_UP + Tune.TWICE_AFTER
					else between(state, Tune.BLINK_EVERY)
			)
	end

	local t = (clock - state.BlinkAt) / state.BlinkSlow
	if t < Tune.BLINK_DOWN then
		local k = t / Tune.BLINK_DOWN
		return k * k * (3 - 2 * k)
	end
	t -= Tune.BLINK_DOWN + Tune.BLINK_SHUT
	if t < 0 then return 1 end
	if t >= Tune.BLINK_UP then return 0 end
	local left = 1 - t / Tune.BLINK_UP
	return left * left
end

local function toward(value: number, goal: number, rate: number, dt: number): number
	if math.abs(goal - value) < Tune.THERE then return goal end
	return value + (goal - value) * (1 - math.exp(-rate * dt))
end

-- One frame.
function bookEye.Step(state: TState, dt: number)
	state.Clock += dt
	local isAttacking = state.Clock - state.AttackAt < Tune.ATTACK_SECONDS
	local isDrowsy = state.Clock - state.StirredAt > Tune.DROWSY_AFTER
	lookAbout(state, isAttacking, isDrowsy)
	local shut = blinking(state, isAttacking, isDrowsy)

	-- The lids go with the look: down with it, and up from under it.
	local look = state.ToY / Tune.REACH_Y
	local up = Tune.REST + Tune.FOLLOW_UP * math.max(-look, 0) - Tune.REST * math.max(look, 0)
	local low = Tune.FOLLOW_LOW * math.max(look, 0)
	local rate = Tune.SETTLE_RATE
	if isAttacking then
		up, low, rate = 0, 0, Tune.STARTLE_RATE
	elseif isDrowsy then
		up, low, rate = Tune.DROWSY_UP, Tune.DROWSY_LOW, Tune.DROWSY_RATE
	end
	state.HeldUp = toward(state.HeldUp, up, rate, dt)
	state.HeldLow = toward(state.HeldLow, low, rate, dt)
	state.Thin = toward(state.Thin, if isAttacking then 1 else 0, rate, dt)
	state.Up = state.HeldUp + (1 - state.HeldUp) * shut
	state.Low = state.HeldLow + (1 - state.HeldLow) * shut
end

-- How far a piece is from where it lies in the model (the eye wide, looking straight out), studs in the cover's space.
function bookEye.Offset(state: TState, name: string): Vector3
	if name == "LidUp" then return Vector3.new(0, -Tune.UP_TRAVEL * state.Up, 0) end
	if name == "LidLow" then return Vector3.new(0, Tune.LOW_TRAVEL * state.Low, 0) end
	if name == "Iris" then return Vector3.new(state.X, state.Y, 0) end
	if name == "Slit" then return Vector3.new(state.X, state.Y, Tune.SLIT_SINK * state.Thin) end
	if name == "Glint" then return Vector3.new(state.X * Tune.GLINT_FOLLOWS, state.Y * Tune.GLINT_FOLLOWS, 0) end
	return Vector3.zero
end

return bookEye
