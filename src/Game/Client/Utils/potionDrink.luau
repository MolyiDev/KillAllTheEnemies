-- A potion thrown to a player and drunk, as numbers in time: the bottle flicked up off its pad, caught in the left hand
-- (whose arm gives with its weight), brought to the lips, tipped back and gulped down, then thrown away over the
-- shoulder as what was in it takes hold. Keys and springs: a key says where a thing is going, its spring how it gets
-- there, so the arm, the bottle, the head and the chest each arrive in their own time and nothing stops in a frame. The
-- right hand is never asked for: a gun stays in it. Pure: it owns no instance, so a body, first person and a film are
-- posed by the same numbers.
--
-- Spaces: the torso's at an avatar's own size (-Z ahead, +X right, its middle the origin), and first person's, the
-- view's. A bottle's frame has +Y to its mouth and -Z out of its face.
local StarterPlayer = game:GetService("StarterPlayer")
local springStep = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.springStep)

local potionDrink = {}

-- Seconds from its start: it leaves the pad, is caught, is opened, meets the lips, each gulp, leaves them, what was in it
-- takes hold, it is thrown away, and the arm is given back.
local Beats = table.freeze({
	Launch = 0.12,
	Catch = 0.66,
	Open = 0.98,
	Lips = 1.2,
	Gulps = table.freeze({ 1.36, 1.6, 1.84 }),
	Off = 2.08,
	Power = 2.18,
	Away = 2.4,
	Done = 2.95,
})
potionDrink.Beats = Beats

local Tune = table.freeze({
	-- A bottle in the hand against its size on the stall, where it is shown off.
	IN_HAND = 0.62,
	-- Its flight: how high over the straight way it goes, and its whole tumbles (it comes to the hand upright).
	ARC = 2.5,
	TURNS = 1,
	-- On the pad before it leaves: squashed this much, sprung up as it goes.
	SQUASH = 0.16,
	-- What it gives the hand as it is caught (studs a second), and each gulp the head, the hand and the view (radians a
	-- second; studs a second; radians a second).
	CATCH_KICK = Vector3.new(0.6, -13, 3.5),
	CATCH_TIP = Vector3.new(4, 0, 5),
	GULP_HEAD = 2.6,
	GULP_HAND = Vector3.new(0, 1.7, 0.9),
	GULP_VIEW = 0.75,
	-- The springs: (rate, damping).
	HAND = { 24, 0.62 },
	TIP = { 19, 0.55 },
	HEAD = { 15, 0.62 },
	CHEST = { 10.5, 0.5 },
	VIEW = { 13, 0.6 },
	-- The left shoulder, the neck the head turns about and the lips off it.
	SHOULDER = Vector3.new(-1, 0.5, 0),
	NECK = Vector3.new(0, 1, 0),
	LIPS = Vector3.new(0, 0.38, -0.68),
	-- The palm on the bottle's side, this far from its middle toward the shoulder.
	PALM = 0.34,
	-- First person: the shoulder its arm comes from and the lips, off the eye.
	VIEW_SHOULDER = Vector3.new(-1.5, -2.6, 0.4),
	VIEW_LIPS = Vector3.new(-0.42, -1.02, -1.05),
	VIEW_PALM = 0.42,
	-- Thrown away: its speed in the torso's space (over the left shoulder), its fall and its spin (radians a second).
	AWAY = Vector3.new(-6.5, 15, 13),
	GRAVITY = 62,
	AWAY_SPIN = 15,
})
potionDrink.Tune = Tune

type TKey<T> = { At: number, To: T }

local function key<T>(at: number, to: T): TKey<T>
	return { At = at, To = to }
end

-- Where the bottle's middle is sent (an open hand held out for it before it is there), and where its mouth points.
local HOLD: { TKey<Vector3> } = {
	key(0.04, Vector3.new(-0.15, 0.15, -1.7)),
	key(0.44, Vector3.new(-1.05, 1.0, -1.7)),
	key(Beats.Catch, Vector3.new(-1.1, 0.95, -1.65)),
	key(Beats.Catch + 0.16, Vector3.new(-0.95, 0.35, -1.6)),
	key(Beats.Open, Vector3.new(-0.55, 0.5, -1.6)),
	key(Beats.Lips - 0.06, Vector3.new(-0.3, 1.1, -1.5)),
	key(Beats.Off, Vector3.new(-0.3, 1.2, -1.5)),
	key(Beats.Power, Vector3.new(-1.1, 0.35, -1.45)),
	key(Beats.Away - 0.1, Vector3.new(-1.35, 0.1, -1.2)),
	key(Beats.Away, Vector3.new(-1.75, 1.5, -0.5)),
	key(Beats.Away + 0.14, Vector3.new(-1.9, 1.7, 0.5)),
	key(Beats.Done, Vector3.new(-0.15, 0.15, -1.7)),
}
local TOP: { TKey<Vector3> } = {
	key(0, Vector3.new(0, 1, 0)),
	key(Beats.Catch + 0.16, Vector3.new(-0.2, 1, 0.1)),
	key(Beats.Open, Vector3.new(0.25, 1, 0.15)),
	key(Beats.Lips, Vector3.new(0.42, 0.45, 0.8)),
	key(Beats.Gulps[1], Vector3.new(0.36, -0.12, 0.92)),
	key(Beats.Gulps[3], Vector3.new(0.3, -0.5, 0.82)),
	key(Beats.Off, Vector3.new(0.3, 0.2, 0.9)),
	key(Beats.Power, Vector3.new(-0.3, 1, 0)),
	key(Beats.Away, Vector3.new(-0.3, 0.7, 0.8)),
}
-- How much its mouth is held to the lips (over HOLD).
local LIPS: { TKey<number> } = {
	key(Beats.Open + 0.06, 0),
	key(Beats.Lips, 1),
	key(Beats.Off - 0.06, 1),
	key(Beats.Off + 0.08, 0),
}
-- The head back (radians, + up), the chest back (+) and the arm's own share of the drink against whatever held it.
local HEAD: { TKey<number> } = {
	key(0, 0),
	key(0.24, math.rad(14)),
	key(Beats.Catch + 0.14, math.rad(-12)),
	key(Beats.Open, math.rad(-7)),
	key(Beats.Gulps[1], math.rad(24)),
	key(Beats.Gulps[3], math.rad(36)),
	key(Beats.Off + 0.04, math.rad(14)),
	key(Beats.Power, math.rad(-20)),
	key(Beats.Power + 0.2, math.rad(13)),
	key(Beats.Done, 0),
}
local CHEST: { TKey<number> } = {
	key(0, 0),
	key(0.4, math.rad(3)),
	key(Beats.Catch + 0.16, math.rad(-8)),
	key(Beats.Open, math.rad(-2)),
	key(Beats.Gulps[3], math.rad(13)),
	key(Beats.Power, math.rad(-12)),
	key(Beats.Power + 0.22, math.rad(9)),
	key(Beats.Done, 0),
}
local SHARE: { TKey<number> } = {
	key(0.04, 0),
	key(0.34, 1),
	key(Beats.Away + 0.18, 1),
	key(Beats.Done, 0),
}
-- First person's own: the same beats framed for the eye. The bottle comes in from the left, stands before the view, and
-- its foot swings up over the middle as it is tipped.
local VIEW_HOLD: { TKey<Vector3> } = {
	key(0.04, Vector3.new(-1.9, -2.6, -2.4)),
	key(0.44, Vector3.new(-1.15, -0.72, -3.1)),
	key(Beats.Catch, Vector3.new(-1.1, -0.72, -3.0)),
	key(Beats.Catch + 0.16, Vector3.new(-0.95, -1.2, -2.8)),
	key(Beats.Open, Vector3.new(-0.62, -0.62, -2.7)),
	key(Beats.Lips - 0.06, Vector3.new(-0.5, -0.6, -2.3)),
	key(Beats.Off, Vector3.new(-0.55, -0.7, -2.3)),
	key(Beats.Power, Vector3.new(-1.1, -1.15, -2.5)),
	key(Beats.Away - 0.1, Vector3.new(-1.2, -1.2, -2.3)),
	key(Beats.Away, Vector3.new(-1.9, 0.1, -1.7)),
	key(Beats.Away + 0.14, Vector3.new(-2.8, 0.5, -0.5)),
	key(Beats.Done - 0.15, Vector3.new(-2.2, -2.8, -1.8)),
}
local VIEW_TOP: { TKey<Vector3> } = {
	key(0, Vector3.new(0, 1, 0)),
	key(Beats.Catch + 0.16, Vector3.new(-0.2, 1, -0.1)),
	key(Beats.Open, Vector3.new(0.3, 1, 0.1)),
	key(Beats.Lips, Vector3.new(0.08, 0.4, 0.9)),
	key(Beats.Gulps[1], Vector3.new(0, -0.42, 1)),
	key(Beats.Gulps[3], Vector3.new(-0.04, -0.72, 0.8)),
	key(Beats.Off, Vector3.new(0.1, 0.3, 0.9)),
	key(Beats.Power, Vector3.new(-0.3, 1, 0)),
	key(Beats.Away, Vector3.new(-0.4, 0.7, 0.8)),
}
-- What the drink adds to the view's own pitch (radians, + up): eased in and out, never held.
local VIEW: { TKey<number> } = {
	key(0, 0),
	key(Beats.Catch + 0.12, math.rad(-1.4)),
	key(Beats.Open, 0),
	key(Beats.Gulps[1], math.rad(4)),
	key(Beats.Gulps[3], math.rad(7)),
	key(Beats.Off + 0.04, math.rad(2.5)),
	key(Beats.Power, math.rad(-3)),
	key(Beats.Power + 0.24, math.rad(1.4)),
	key(Beats.Done, 0),
}

type TSpring = { Value: any, Speed: any }

export type TBeat = "Launch" | "Catch" | "Open" | "Gulp" | "Power" | "Away" | "Done"

export type TState = {
	-- Seconds since it began.
	At: number,
	-- The bottle's middle and mouth, on a body and as first person draws them.
	Hold: TSpring,
	Top: TSpring,
	ViewHold: TSpring,
	ViewTop: TSpring,
	Head: TSpring,
	Chest: TSpring,
	View: TSpring,
}

local function spring(value: any): TSpring
	return { Value = value, Speed = value * 0 }
end

function potionDrink.New(): TState
	return {
		At = 0,
		Hold = spring(HOLD[1].To),
		Top = spring(TOP[1].To),
		ViewHold = spring(VIEW_HOLD[1].To),
		ViewTop = spring(VIEW_TOP[1].To),
		Head = spring(0),
		Chest = spring(0),
		View = spring(0),
	}
end

-- Where `keys` are at `t`: eased from each to the next, still at both.
local function at(keys: { TKey<any> }, t: number): any
	local last = keys[1]
	for _, one in keys do
		if t < one.At then
			if one == last then return one.To end
			local u = (t - last.At) / (one.At - last.At)
			return last.To + (one.To - last.To) * (u * u * u * (u * (6 * u - 15) + 10))
		end
		last = one
	end

	return last.To
end

local function pull(one: TSpring, to: any, by: { number }, dt: number)
	one.Value, one.Speed = springStep(one.Value, one.Speed, to, by[1], by[2], dt)
end

-- One frame. Returns the beats passed, in order (nil on most frames).
function potionDrink.Step(state: TState, dt: number): { TBeat }?
	local before = state.At
	local t = before + dt
	state.At = t
	local passed: { TBeat }? = nil
	local function pass(beat: TBeat, when: number): boolean
		if before >= when or t < when then return false end
		local list: { TBeat } = passed or {}
		table.insert(list, beat)
		passed = list
		return true
	end

	pass("Launch", Beats.Launch)
	if pass("Catch", Beats.Catch) then
		state.Hold.Speed += Tune.CATCH_KICK
		state.ViewHold.Speed += Tune.CATCH_KICK * 0.8
		state.Top.Speed += Tune.CATCH_TIP
		state.ViewTop.Speed += Tune.CATCH_TIP
	end
	pass("Open", Beats.Open)
	for _, when in Beats.Gulps do
		if not pass("Gulp", when) then continue end
		state.Head.Speed += Tune.GULP_HEAD
		state.Hold.Speed += Tune.GULP_HAND
		state.ViewHold.Speed += Tune.GULP_HAND
		state.View.Speed += Tune.GULP_VIEW
	end
	pass("Power", Beats.Power)
	pass("Away", Beats.Away)
	pass("Done", Beats.Done)

	pull(state.Hold, at(HOLD, t), Tune.HAND, dt)
	pull(state.Top, at(TOP, t), Tune.TIP, dt)
	pull(state.ViewHold, at(VIEW_HOLD, t), Tune.HAND, dt)
	pull(state.ViewTop, at(VIEW_TOP, t), Tune.TIP, dt)
	pull(state.Head, at(HEAD, t), Tune.HEAD, dt)
	pull(state.Chest, at(CHEST, t), Tune.CHEST, dt)
	pull(state.View, at(VIEW, t), Tune.VIEW, dt)
	return passed
end

-- `middle` with its mouth along `top` and its face along `face`.
local function framed(middle: Vector3, top: Vector3, face: Vector3): CFrame
	local y = top.Unit
	local z = -(face - y * face:Dot(y))
	z = if z.Magnitude > 1e-3 then z.Unit else Vector3.xAxis:Cross(y).Unit
	return CFrame.fromMatrix(middle, y:Cross(z), y, z)
end

-- The head's pitch and the chest's lean now (radians, + back).
function potionDrink.Body(state: TState): (number, number)
	return state.Head.Value, state.Chest.Value
end

-- How much of the left arm is the drink's (0 to 1).
function potionDrink.Share(state: TState): number
	return at(SHARE, state.At)
end

-- What the view is tipped by (radians, + up).
function potionDrink.View(state: TState): number
	return state.View.Value
end

-- How empty it is (0 to 1), each gulp its share.
function potionDrink.Drained(state: TState): number
	local gulps = Beats.Gulps
	local drunk = 0
	for _, when in gulps do
		drunk += math.clamp((state.At - when) / 0.18, 0, 1)
	end

	return drunk / #gulps
end

-- The held bottle (`half` its height in the hand) and the palm on it, in the torso's space: its mouth on the lips of the
-- head as it is tipped while it is drunk from.
function potionDrink.Held(state: TState, half: number): (CFrame, Vector3)
	local middle, top = state.Hold.Value, state.Top.Value.Unit
	local share = at(LIPS, state.At)
	if share > 0 then
		local lips = Tune.NECK + CFrame.Angles(state.Head.Value, 0, 0) * Tune.LIPS
		middle = middle:Lerp(lips - top * half, share)
	end
	return framed(middle, top, Vector3.new(-0.5, 0, -1)), middle + (Tune.SHOULDER - middle).Unit * Tune.PALM
end

-- The same as first person draws them, in the view's space: its face to the eye.
function potionDrink.HeldInView(state: TState, half: number): (CFrame, Vector3)
	local middle, top = state.ViewHold.Value, state.ViewTop.Value.Unit
	local share = at(LIPS, state.At)
	if share > 0 then middle = middle:Lerp(Tune.VIEW_LIPS - top * half, share) end
	return framed(middle, top, Vector3.new(0.15, -0.3, 1)), middle + (Tune.VIEW_SHOULDER - middle).Unit * Tune.VIEW_PALM
end

-- In the air from its place on the pad (`from`, its middle's frame) to `to` (where the hand has it): its frame, and its
-- size against the one it has on the pad. `to` may move: the flight ends on it.
function potionDrink.Flight(state: TState, from: CFrame, to: CFrame): (CFrame, number)
	local u = math.clamp((state.At - Beats.Launch) / (Beats.Catch - Beats.Launch), 0, 1)
	local place = from.Position:Lerp(to.Position, u) + Vector3.yAxis * (Tune.ARC * 4 * u * (1 - u))
	local way = (to.Position - from.Position) * Vector3.new(1, 0, 1)
	local axis = if way.Magnitude > 1e-3 then Vector3.yAxis:Cross(way.Unit) else Vector3.xAxis
	local tumble = CFrame.fromAxisAngle(axis, u * Tune.TURNS * 2 * math.pi)
	local turn = tumble * from.Rotation:Lerp(to.Rotation, u * u * (3 - 2 * u))
	return CFrame.new(place) * turn, 1 + (Tune.IN_HAND - 1) * u
end

-- On its pad before it leaves: how tall it is against its own height (its foot stays down).
function potionDrink.Squash(state: TState): number
	local u = math.clamp(state.At / Beats.Launch, 0, 1)
	return 1 - Tune.SQUASH * math.sin(u * math.pi * 0.85)
end

-- Thrown away from `from` (its frame in the world as it left the hand) by a body facing `torso`: its frame now.
function potionDrink.Thrown(state: TState, from: CFrame, torso: CFrame): CFrame
	local t = math.max(state.At - Beats.Away, 0)
	local speed = torso:VectorToWorldSpace(Tune.AWAY)
	local place = from.Position + speed * t - Vector3.yAxis * (Tune.GRAVITY * t * t / 2)
	local axis = speed:Cross(Vector3.yAxis).Unit
	return CFrame.new(place) * CFrame.fromAxisAngle(axis, -Tune.AWAY_SPIN * t) * from.Rotation
end

return table.freeze(potionDrink)
