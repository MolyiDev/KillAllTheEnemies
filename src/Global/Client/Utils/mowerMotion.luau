-- The Lawn Mower's motion: not a swing but a machine on its wheels, run while the trigger is held. Its place is worked out
-- on the FLOOR ahead of the holder's feet and the hands hold its bar wherever that puts it, so whatever the deck does (buck
-- on a body, trail a turn, tug ahead) goes up the arms into the body. It answers meleeMotion's calls and reads its Torso
-- and ArmFrame's reach; the spaces are meleeMotion's (the held frame on the right palm: -Z ahead, +Y up, +X right).
-- First person is the same machine seen from the eye, drawn `Hold.Scale` of its size that much nearer (the same picture),
-- tipped up a little into the view.
-- Pure: it owns no instance.
local meleeMotion = require(script.Parent.meleeMotion)
local recoilSpring = require(script.Parent.recoilSpring)

local mowerMotion = {}

local V = Vector3.new

local Tune = table.freeze({
	-- The mower's own origin (on the floor under its middle) ahead of the feet, the bar's grips in its frame and the foot of
	-- its back wheels, which it rears on.
	AHEAD = 5.25,
	GRIP = V(0.9, 3, 3.7),
	HEEL = V(0, 0, 1.01),
	BLADE = V(0, 0.425, -1.085),
	WHEEL = 0.4616,
	-- A press counts as held for this long: the next comes in a tenth.
	HELD = 0.24,
	-- How quick the engine picks up and lets go (a second), and what it does before the cord has caught.
	PICKS_UP = 13,
	LETS_GO = 3.2,
	CATCH = 0.1,
	CRANK = 0.4,
	-- The blade at full revs (radians a second): under half a turn of its two arms in a 60th, or it reads as going backwards.
	BLADE_RATE = 66,
	-- The cord is pulled only on a machine this still, and takes this long: out by YANK_OUT, back by YANK.
	STILL = 0.12,
	YANK_OUT = 0.11,
	YANK = 0.34,
	-- The deck's springs: rate a second and damping.
	PITCH_RATE = 21,
	PITCH_DAMPING = 0.34,
	BANK_RATE = 26,
	BANK_DAMPING = 0.3,
	-- A body under it throws the front up: a nibble, one that breaks, and how far it may rear (radians).
	NIBBLE = 1.35,
	GULP = 3.7,
	MOST_REAR = 0.32,
	-- It rears and stays reared on something too big to swallow.
	BIG_REAR = 0.2,
	-- The front comes down on its wheels and hops.
	HOP = 0.32,
	-- The engine's tremble at full revs (radians, studs), and what a full load adds.
	TREMBLE = 0.011,
	LOAD_TREMBLE = 0.016,
	-- How far it tugs ahead of its holder when it runs, how far it is rocked at rest and how often.
	TUG = 0.22,
	ROCK = 0.13,
	ROCK_RATE = 0.42,
	-- It trails a turn: radians for each radian a second, and the most.
	TRAIL = 0.11,
	MOST_TRAIL = 0.3,
	-- The jet out of its right side kicks its tail round.
	KICK_YAW = 0.55,
	-- The body: its lean at rest, leaning into it as it runs and as it walks.
	LEAN = -0.17,
	LEAN_RUN = -0.09,
	-- Pushed ahead he leans on it; backed off he hangs from it, arms out; sideways he leans in the way he goes, and the deck,
	-- on wheels that only roll ahead, is dragged round after him.
	LEAN_WALK = -0.15,
	LEAN_BACK = 0.42,
	PULL_BACK = 0.12,
	LEAN_SIDE = 0.07,
	DRAG_SIDE = 0.14,
	FULL_WALK = 16,
	-- First person: tipped up into the view about the eye (radians), and the machine itself back on its heels.
	EYE = 4.5,
	TIP_UP = 0.13,
	TIP_BACK = 0.05,
	-- And held this much further off than it is (studs), so the fists are seen on their bar.
	NEARER = -0.45,
	-- As it rears its bar goes down: here it is lifted by so much of that (studs a radian), and rears that share less, so the
	-- fists stay in the view and the front under the aim.
	BAR_STAYS = 1.7,
	REARS_LESS = 0.3,
	-- How much of a look up or down the machine does not follow: it stays on its floor.
	STAYS_DOWN = 0.7,
})
mowerMotion.Tune = Tune

local TAU = math.pi * 2
-- The blade is blown by the engine, the four wheels by the ground.
local WHEELS: { [string]: Vector3 } = table.freeze({
	WheelFR = V(1.498, 0.4616, -0.93),
	WheelFL = V(-1.498, 0.4616, -0.93),
	WheelBR = V(1.498, 0.4616, 1.01),
	WheelBL = V(-1.498, 0.4616, 1.01),
}) :: any
-- The mower's frame in the held one, everything at rest on it.
local AT_REST = CFrame.new(-Tune.GRIP)
local GRIP_APART = -Tune.GRIP.X * 2

type TPiece = { Frame: CFrame }
export type TState = {
	Clock: number,
	Kind: string?,
	PressedAt: number,
	-- When the cord was pulled last, and how many times it has been.
	YankAt: number,
	Starts: number,
	IsRunning: boolean,
	-- The engine's speed (0 still, 1 full), how much it has in its teeth (0 to 1), and what is under it now is too big.
	Rev: number,
	Load: number,
	BigUntil: number,
	BladeTurn: number,
	Rolled: number,
	Pitch: number,
	PitchSpeed: number,
	Bank: number,
	BankSpeed: number,
	Yaw: number,
	YawSpeed: number,
	Ahead: number,
	AheadSpeed: number,
	-- How fast its holder goes, shares of FULL_WALK: ahead (under 0 back), and to their right.
	Walk: number,
	Side: number,
	Root: CFrame?,
	Was: Vector3?,
	Look: number,
	-- How many times its front has come down hard, for the dust it knocks out.
	Slams: number,
	Shiver: number,
	Now: any,
	View: any,
	Place: CFrame,
	Parts: { [string]: TPiece },
	Random: Random,
}

function mowerMotion.New(_spec: any): TState
	local parts: { [string]: TPiece } = { Body = { Frame = AT_REST }, Blade = { Frame = AT_REST } }
	for name in WHEELS do
		parts[name] = { Frame = AT_REST }
	end
	local state: TState = {
		Clock = 0,
		Kind = nil,
		PressedAt = -math.huge,
		YankAt = -math.huge,
		Starts = 0,
		IsRunning = false,
		Rev = 0,
		Load = 0,
		BigUntil = 0,
		BladeTurn = 0.4,
		Rolled = 0,
		Pitch = 0,
		PitchSpeed = 0,
		Bank = 0,
		BankSpeed = 0,
		Yaw = 0,
		YawSpeed = 0,
		Ahead = Tune.AHEAD,
		AheadSpeed = 0,
		Walk = 0,
		Side = 0,
		Root = nil,
		Was = nil,
		Look = 0,
		Slams = 0,
		Shiver = 0,
		Now = {
			Hand = V(1, 0, -1.4),
			Off = V(-1, 0, -1.4),
			Left = 0,
			Twist = 0,
			Chest = Tune.LEAN,
			Tilt = 0,
			Drop = 0,
			Lunge = 0,
			Stride = 0.3,
		},
		View = {},
		Place = CFrame.new(0, 0, -Tune.AHEAD),
		Parts = parts,
		Random = Random.new(),
	}
	mowerMotion.Step(state, 0, false, 0)
	return state
end

-- A press, or another tick of a held one.
function mowerMotion.Swing(state: TState, kind: string, _interval: number)
	state.Kind = kind
	state.PressedAt = state.Clock
	if state.Rev < Tune.STILL and not state.IsRunning then
		state.YankAt = state.Clock
		state.Starts += 1
	end
end

function mowerMotion.Struck(_state: TState) end

function mowerMotion.IsCutting(state: TState): boolean
	return state.IsRunning
end

-- What it bit since the last frame: `bodies` met by the blade, `kills` of them broken, `isBig` something it cannot swallow.
function mowerMotion.Feed(state: TState, bodies: number, kills: number, isBig: boolean)
	local random = state.Random
	local gulp = Tune.NIBBLE * math.min(bodies, 3) * random:NextNumber(0.5, 0.9)
		+ Tune.GULP * math.min(kills, 2) * random:NextNumber(0.85, 1.1)
	state.PitchSpeed += gulp
	state.BankSpeed += (random:NextInteger(0, 1) * 2 - 1) * (0.9 + 1.5 * math.min(kills, 2)) * random:NextNumber(0.6, 1)
	state.YawSpeed += Tune.KICK_YAW * math.min(kills, 2)
	state.AheadSpeed -= 1.6 * math.min(kills, 2) + 0.35
	state.Load = math.min(state.Load + 0.3 + kills * 0.3, 1)
	if isBig then state.BigUntil = state.Clock + 0.25 end
end

-- How far the cord is pulled now (0 on the bar, 1 all the way out).
function mowerMotion.Pulled(state: TState): number
	local age = state.Clock - state.YankAt
	if age >= Tune.YANK then return 0 end
	if age < Tune.YANK_OUT then
		local u = age / Tune.YANK_OUT
		return 1 - (1 - u) * (1 - u)
	end
	local u = (age - Tune.YANK_OUT) / (Tune.YANK - Tune.YANK_OUT)
	return 1 - u * u * (3 - 2 * u)
end

-- The mower on the floor (its origin's frame in the root's), its bar in the holder's hands.
local function placed(state: TState, yaw: number, pitch: number, bank: number, lift: number): CFrame
	return CFrame.Angles(0, yaw, 0)
		* CFrame.new(0, lift, -state.Ahead - math.sin(pitch) * 2.3)
		* CFrame.Angles(0, 0, bank)
		* CFrame.new(Tune.HEEL)
		* CFrame.Angles(pitch, 0, 0)
		* CFrame.new(-Tune.HEEL)
end

local settle = recoilSpring.Settle

-- `speed` studs a second the way they face; `turn` radians a second they turn (+ left), `look` the view's pitch (+ up).
function mowerMotion.Step(state: TState, dt: number, _isClose: boolean, speed: number, turn: number?, look: number?)
	state.Clock += dt
	local clock = state.Clock
	local isRunning = clock - state.PressedAt <= Tune.HELD
	state.IsRunning = isRunning
	local isCranking = clock - state.YankAt < Tune.CATCH
	local wantsRev = if not isRunning then 0 elseif isCranking then Tune.CRANK else 1
	state.Rev += (wantsRev - state.Rev) * (1 - math.exp(-(if isRunning then Tune.PICKS_UP else Tune.LETS_GO) * dt))
	if not isRunning and state.Rev < 0.004 then state.Rev = 0 end
	local rev = state.Rev
	state.Load *= math.exp(-3.5 * dt)
	state.Walk += (math.clamp(speed / Tune.FULL_WALK, -1, 1) - state.Walk) * (1 - math.exp(-9 * dt))
	-- The caller's speed is the one along their way: what goes sideways is read off their root (state.Root, the caller's).
	local root, side = state.Root, 0
	-- The frame's own seconds: the root goes on through a blow's stop, which holds `dt` back.
	local frameDt = state.FrameDt or dt
	if root and frameDt > 0 then
		local was = state.Was
		if was then side = (root.Position - was):Dot(root.RightVector) / frameDt / Tune.FULL_WALK end
		state.Was = root.Position
	end
	state.Side += (math.clamp(side, -1, 1) - state.Side) * (1 - math.exp(-9 * dt))
	state.Look = look or 0
	local load, walk, strafe = state.Load, state.Walk, state.Side

	-- The deck: thrown up by what goes under it, down on its wheels and hopping.
	local isBig = clock < state.BigUntil
	local rear = if isBig then Tune.BIG_REAR + math.sin(clock * 31) * 0.05 else load * 0.035
	state.Pitch, state.PitchSpeed = settle(state.Pitch, state.PitchSpeed, rear, Tune.PITCH_RATE, Tune.PITCH_DAMPING, dt)
	if state.Pitch < 0 then
		if state.PitchSpeed < -1.6 then
			state.Slams += 1
		end
		state.Pitch, state.PitchSpeed = 0, math.abs(state.PitchSpeed) * Tune.HOP
	elseif state.Pitch > Tune.MOST_REAR then
		state.Pitch, state.PitchSpeed = Tune.MOST_REAR, math.min(state.PitchSpeed, 0)
	end
	state.Bank, state.BankSpeed = settle(state.Bank, state.BankSpeed, 0, Tune.BANK_RATE, Tune.BANK_DAMPING, dt)
	local trail = math.clamp(-(turn or 0) * Tune.TRAIL, -Tune.MOST_TRAIL, Tune.MOST_TRAIL) + strafe * Tune.DRAG_SIDE
	state.Yaw, state.YawSpeed = settle(state.Yaw, state.YawSpeed, trail, 11, 0.55, dt)

	-- The cord's pull drags it back, the engine tugs it ahead; at rest it is rocked on its wheels.
	local pulled = mowerMotion.Pulled(state)
	local idle = 1 - math.min(rev * 2 + (math.abs(walk) + math.abs(strafe)) * 2, 1)
	local rock = math.sin(clock * Tune.ROCK_RATE * TAU) * Tune.ROCK * idle
	local before = state.Ahead
	state.Ahead, state.AheadSpeed = settle(
		state.Ahead,
		state.AheadSpeed,
		Tune.AHEAD + Tune.TUG * rev + rock - pulled * 0.3 + math.max(-walk, 0) * Tune.PULL_BACK,
		16,
		0.6,
		dt
	)
	local ground = speed * dt + (state.Ahead - before)
	state.Rolled = (state.Rolled + ground / Tune.WHEEL) % TAU
	state.BladeTurn = (state.BladeTurn + Tune.BLADE_RATE * rev * dt) % TAU

	-- An engine's tremble: two beats that never meet, through deck, bar and arms.
	local tremble = (Tune.TREMBLE + Tune.LOAD_TREMBLE * load) * rev
	local a, b = math.sin(clock * 121), math.sin(clock * 151 + 1)
	-- Over the ground a wheel finds a stud now and then.
	local rough = math.sin(clock * 23) * math.sin(clock * 8.3) * 0.012 * math.abs(walk)
	local pitch = state.Pitch + math.max(a * tremble + rough, -0.01) + pulled * 0.05
	local bank = state.Bank * 0.09 + b * tremble * 1.3
	local lift = math.abs(b) * tremble * 1.2 + math.abs(state.Bank) * 0.05
	state.Shiver = a * tremble
	state.Place = placed(state, state.Yaw, pitch, bank, lift)

	-- The body: leaning on the bar, thrown back as the front rears, round to the left with the cord.
	local now = state.Now
	local chest = Tune.LEAN
		+ Tune.LEAN_RUN * rev
		+ (if walk > 0 then Tune.LEAN_WALK * walk else -Tune.LEAN_BACK * walk)
		+ rock * 0.35
	now.Chest = chest + state.Pitch * 0.45 + pulled * 0.26 + a * tremble * 0.7
	now.Twist = state.Yaw + pulled * 0.42
	now.Tilt = -strafe * Tune.LEAN_SIDE + state.Bank * 0.03 + b * tremble * 0.6 + pulled * 0.05
	now.Drop = 0.06 + 0.1 * rev + state.Pitch * 0.35
	now.Lunge = 0.1 * rev + rock * 0.5 - pulled * 0.12
	-- Walking, the legs are the walk's own.
	now.Stride = (0.3 + 0.12 * rev) * (1 - math.min((math.abs(walk) + math.abs(strafe)) * 2.5, 1))
	now.Hand = (meleeMotion.Torso(state :: any, 2):Inverse() * state.Place) * Tune.GRIP

	-- The pieces that turn, in the held frame.
	local parts = state.Parts
	parts.Blade.Frame = AT_REST
		* CFrame.new(Tune.BLADE)
		* CFrame.Angles(0, state.BladeTurn, 0)
		* CFrame.new(-Tune.BLADE)
	local roll = CFrame.Angles(-state.Rolled, 0, 0)
	for name, hub in WHEELS do
		parts[name].Frame = AT_REST * CFrame.new(hub) * roll * CFrame.new(-hub)
	end
end

-- The held frame (torso space): the bar's right grip.
function mowerMotion.Held(state: TState): CFrame
	return meleeMotion.Torso(state :: any, 2):Inverse() * state.Place * CFrame.new(Tune.GRIP)
end

-- The left fist (torso space): on its grip, or away with the cord, up and out past the shoulder.
local PULLED = V(-2.15, 1.05, -0.35)
function mowerMotion.LeftHand(state: TState): Vector3
	local grip = mowerMotion.Held(state) * V(GRIP_APART, 0, 0)
	local pulled = mowerMotion.Pulled(state)
	return if pulled > 0 then grip:Lerp(PULLED, pulled) + V(0, math.sin(pulled * math.pi) * 0.2, 0) else grip
end

local function seen(state: TState): CFrame
	return CFrame.Angles(Tune.TIP_UP - state.Look * Tune.STAYS_DOWN, 0, 0)
		* CFrame.new(0, -Tune.EYE, Tune.NEARER)
		* CFrame.new(0, state.Pitch * Tune.BAR_STAYS, 0)
		* state.Place
		* CFrame.Angles(Tune.TIP_BACK - state.Pitch * Tune.REARS_LESS, 0, 0)
end

-- The held frame as first person draws it (view space), at `scale` of its size.
function mowerMotion.HeldFirstPerson(state: TState): CFrame
	local at = seen(state) * CFrame.new(Tune.GRIP)
	return CFrame.new(at.Position * mowerMotion.CLOSE) * at.Rotation
end

-- First person's size (the spec's Hold.Scale).
mowerMotion.CLOSE = 0.42

local PULLED_CLOSE = V(-0.24, 0.3, 0)
function mowerMotion.FirstPersonFists(state: TState, _apart: number): (Vector3, Vector3)
	local held = mowerMotion.HeldFirstPerson(state)
	local left = held * V(GRIP_APART * mowerMotion.CLOSE, 0, 0)
	local pulled = mowerMotion.Pulled(state)
	return held.Position, if pulled > 0 then left + PULLED_CLOSE * pulled else left
end

-- First person's shoulders go with what the arms are given.
function mowerMotion.ViewNow(state: TState): any
	local view = state.View
	view.Off = Vector3.zero
	view.Push = 0
	return view
end

function mowerMotion.Pieces(state: TState): { [string]: TPiece }
	return state.Parts
end

return mowerMotion
