-- A potion thrown to a player and drunk, as numbers in time: the bottle flicked up off its pad, caught in the left hand
-- (whose arm gives with its weight), its stopper bitten and worried until the bottle is yanked off it, the stopper spat
-- aside, the drink tipped back and gulped down, the bottle then thrown away over the shoulder as what was in it takes hold.
-- Keys and springs: a key says where a thing is going, its spring how it gets there, so the arm, the bottle, the head and
-- the chest each arrive in their own time and nothing stops in a frame. The right hand is never asked for: a gun stays in
-- it. Pure: it owns no instance, so a body, first person and a film are posed by the same numbers.
--
-- Spaces: the torso's at an avatar's own size (-Z ahead, +X right, its middle the origin), and first person's, the
-- view's. A bottle's frame has +Y up it and -Z out of its face; where its mouth is and which way that looks is its own
-- (TGrip): a mosquito's is behind it, a hat's hangs from its tip.
local StarterPlayer = game:GetService("StarterPlayer")
local springStep = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.springStep)

local potionDrink = {}

-- Seconds from its start: it leaves the pad, is caught, the teeth close on its stopper, the stopper is out, it is spat, the
-- mouth meets the lips, each gulp, leaves them, what was in it takes hold, it is thrown away, and the arm is given back.
local Beats = table.freeze({
	Launch = 0.12,
	Catch = 0.66,
	Bite = 1.16,
	Pop = 1.5,
	Spit = 1.94,
	Lips = 2.66,
	Gulps = table.freeze({ 3.0, 3.42, 3.84 }),
	-- What it is about to do begins to be heard.
	Swell = 4.28,
	Off = 4.3,
	Power = 4.48,
	Away = 4.84,
	Done = 5.45,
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
	-- The stopper worried in the teeth: shakes a second, how far the head turns and nods with it (radians), how far it
	-- goes in the view, and how far it has crept out by the time it gives (studs).
	WORRY = 7.5,
	WORRY_TURN = math.rad(7),
	WORRY_NOD = math.rad(3),
	WORRY_VIEW = 0.05,
	CREEP = 0.09,
	-- As it gives: what the hand, the bottle, the head and the view are thrown by.
	POP_HAND = Vector3.new(-5, -15, -7),
	POP_TIP = Vector3.new(-1, 1, -3),
	POP_HEAD = 4,
	POP_CHEST = 2.6,
	POP_VIEW = 0.8,
	-- Spat: its speed in the torso's space, its spin (radians a second), and what each bounce leaves of its speed and spin.
	SPIT = Vector3.new(5.6, 4.6, -8.4),
	-- The same in the view's: higher and straighter, so the drinker sees it go.
	VIEW_SPIT = Vector3.new(4.2, 7.5, -5.6),
	SPIT_HEAD = -5,
	SPIN = 17,
	BOUNCE = 0.4,
	SLOWED = 0.55,
	BOUNCES = 3,
	-- After its last bounce it lies this long before it sinks into the floor, over this long and this deep (the biggest is 1.25 studs across).
	LIES = 1.1,
	SINKS = 0.3,
	SINK_DEPTH = 1.6,
	-- The springs: (rate, damping).
	HAND = { 24, 0.62 },
	TIP = { 19, 0.55 },
	-- How the bottle is tipped from the bite on: led to and from the lips, never swung.
	POUR = { 12, 0.9 },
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
	-- Where the teeth hold the stopper: over the lips, on the view's bottom edge, so it is just seen to come out.
	VIEW_TEETH = Vector3.new(-0.36, -0.88, -1.25),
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
	key(Beats.Bite, Vector3.new(-0.35, 0.75, -1.75)),
	key(Beats.Pop, Vector3.new(-0.4, 0.65, -1.85)),
	key(Beats.Pop + 0.14, Vector3.new(-1.0, -0.15, -1.95)),
	key(Beats.Spit + 0.04, Vector3.new(-0.95, 0.05, -1.75)),
	key(Beats.Lips - 0.04, Vector3.new(-0.3, 1.1, -1.5)),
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
	key(Beats.Bite, Vector3.new(0.3, 0.75, 0.75)),
	key(Beats.Pop, Vector3.new(0.3, 0.72, 0.8)),
	key(Beats.Pop + 0.3, Vector3.new(0.12, 0.95, 0.35)),
	key(Beats.Spit + 0.1, Vector3.new(0.15, 0.95, 0.35)),
	key(Beats.Lips, Vector3.new(0.35, 0.5, 0.8)),
	key(Beats.Gulps[1], Vector3.new(0.34, 0.05, 0.94)),
	key(Beats.Gulps[3], Vector3.new(0.3, -0.35, 0.89)),
	key(Beats.Off, Vector3.new(0.3, -0.1, 0.95)),
	key(Beats.Power + 0.2, Vector3.new(-0.1, 1, 0.25)),
	key(Beats.Away, Vector3.new(-0.3, 0.8, 0.6)),
}
-- How much it is held to the lips over HOLD: by its stopper, let go as that gives, then by its mouth.
local LIPS: { TKey<number> } = {
	key(Beats.Catch + 0.14, 0),
	key(Beats.Bite, 1),
	key(Beats.Pop, 1),
	key(Beats.Pop + 0.06, 0),
	key(Beats.Spit + 0.02, 0),
	key(Beats.Lips, 1),
	key(Beats.Off - 0.06, 1),
	key(Beats.Off + 0.14, 0),
}
-- From the whole bottle standing up in the hand (0) to its mouth being what TOP points (1), and so to its end.
local LEAD: { TKey<number> } = {
	key(Beats.Catch + 0.1, 0),
	key(Beats.Bite, 1),
}
-- The head back (radians, + up), its turn (+ to the left), the chest back (+) and the arm's own share of the drink against
-- whatever held it.
local HEAD: { TKey<number> } = {
	key(0, 0),
	key(0.24, math.rad(14)),
	key(Beats.Catch + 0.14, math.rad(-12)),
	key(Beats.Bite, math.rad(-8)),
	key(Beats.Pop, math.rad(2)),
	key(Beats.Pop + 0.1, math.rad(10)),
	key(Beats.Spit - 0.1, math.rad(13)),
	key(Beats.Spit + 0.1, math.rad(-12)),
	key(Beats.Lips, math.rad(6)),
	key(Beats.Gulps[1], math.rad(24)),
	key(Beats.Gulps[3], math.rad(38)),
	key(Beats.Off + 0.04, math.rad(14)),
	key(Beats.Power, math.rad(-20)),
	key(Beats.Power + 0.2, math.rad(13)),
	key(Beats.Done, 0),
}
local TURN: { TKey<number> } = {
	key(Beats.Pop, 0),
	key(Beats.Spit - 0.1, math.rad(16)),
	key(Beats.Spit + 0.1, math.rad(-36)),
	key(Beats.Lips - 0.1, 0),
}
local CHEST: { TKey<number> } = {
	key(0, 0),
	key(0.4, math.rad(3)),
	key(Beats.Catch + 0.16, math.rad(-8)),
	key(Beats.Bite, math.rad(-6)),
	key(Beats.Pop + 0.1, math.rad(7)),
	key(Beats.Spit - 0.05, math.rad(9)),
	key(Beats.Spit + 0.08, math.rad(-7)),
	key(Beats.Lips, 0),
	key(Beats.Gulps[3], math.rad(14)),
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
	key(Beats.Bite, Vector3.new(-0.6, -0.7, -2.5)),
	key(Beats.Pop, Vector3.new(-0.62, -0.75, -2.55)),
	key(Beats.Pop + 0.14, Vector3.new(-1.25, -1.35, -2.75)),
	key(Beats.Spit + 0.04, Vector3.new(-1.15, -1.1, -2.7)),
	key(Beats.Lips - 0.04, Vector3.new(-0.5, -0.6, -2.3)),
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
	key(Beats.Bite, Vector3.new(0.3, 0.75, 0.6)),
	key(Beats.Pop, Vector3.new(0.3, 0.72, 0.65)),
	key(Beats.Pop + 0.3, Vector3.new(0.05, 0.95, 0.35)),
	key(Beats.Spit + 0.1, Vector3.new(0.1, 0.95, 0.35)),
	key(Beats.Lips, Vector3.new(0.08, 0.45, 0.9)),
	key(Beats.Gulps[1], Vector3.new(0.02, -0.2, 1)),
	key(Beats.Gulps[3], Vector3.new(-0.02, -0.55, 0.85)),
	key(Beats.Off, Vector3.new(0.04, -0.25, 0.97)),
	key(Beats.Power + 0.2, Vector3.new(-0.1, 1, 0.25)),
	key(Beats.Away, Vector3.new(-0.4, 0.8, 0.6)),
}
-- What the drink adds to the view's own pitch (radians, + up): eased in and out, never held.
local VIEW: { TKey<number> } = {
	key(0, 0),
	key(Beats.Catch + 0.12, math.rad(-1.4)),
	key(Beats.Bite, math.rad(-1)),
	key(Beats.Pop + 0.12, math.rad(2)),
	key(Beats.Spit - 0.04, math.rad(2.4)),
	key(Beats.Spit + 0.08, math.rad(-1.8)),
	key(Beats.Lips, 0),
	key(Beats.Gulps[1], math.rad(4)),
	key(Beats.Gulps[3], math.rad(7)),
	key(Beats.Off + 0.04, math.rad(2.5)),
	key(Beats.Power, math.rad(-3)),
	key(Beats.Power + 0.24, math.rad(1.4)),
	key(Beats.Done, 0),
}

type TSpring = { Value: any, Speed: any }

export type TBeat = "Launch" | "Catch" | "Bite" | "Pop" | "Spit" | "Gulp" | "Off" | "Swell" | "Power" | "Away" | "Done"

-- A bottle's mouth as the hand holds it, from its middle in its own frame at an avatar's size: its place, the way it looks,
-- and how far past it the teeth close on what stops it.
export type TGrip = { Mouth: Vector3, Way: Vector3, Teeth: number }

export type TState = {
	-- Seconds since it began.
	At: number,
	-- The bottle's middle and mouth, on a body and as first person draws them.
	Hold: TSpring,
	Top: TSpring,
	ViewHold: TSpring,
	ViewTop: TSpring,
	Head: TSpring,
	Turn: TSpring,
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
		Turn = spring(0),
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
	pass("Bite", Beats.Bite)
	if pass("Pop", Beats.Pop) then
		state.Hold.Speed += Tune.POP_HAND
		state.ViewHold.Speed += Tune.POP_HAND * 0.7
		state.Top.Speed += Tune.POP_TIP
		state.ViewTop.Speed += Tune.POP_TIP * 0.6
		state.Head.Speed += Tune.POP_HEAD
		state.Chest.Speed += Tune.POP_CHEST
		state.View.Speed += Tune.POP_VIEW
	end
	if pass("Spit", Beats.Spit) then
		state.Head.Speed += Tune.SPIT_HEAD
		state.View.Speed -= Tune.GULP_VIEW
	end
	for _, when in Beats.Gulps do
		if not pass("Gulp", when) then continue end
		state.Head.Speed += Tune.GULP_HEAD
		state.Hold.Speed += Tune.GULP_HAND
		state.ViewHold.Speed += Tune.GULP_HAND
		state.View.Speed += Tune.GULP_VIEW
	end
	pass("Swell", Beats.Swell)
	pass("Off", Beats.Off)
	pass("Power", Beats.Power)
	pass("Away", Beats.Away)
	pass("Done", Beats.Done)

	pull(state.Hold, at(HOLD, t), Tune.HAND, dt)
	local tip = if t < Beats.Bite then Tune.TIP else Tune.POUR
	pull(state.Top, at(TOP, t), tip, dt)
	pull(state.ViewHold, at(VIEW_HOLD, t), Tune.HAND, dt)
	pull(state.ViewTop, at(VIEW_TOP, t), tip, dt)
	pull(state.Head, at(HEAD, t), Tune.HEAD, dt)
	pull(state.Turn, at(TURN, t), Tune.HEAD, dt)
	pull(state.Chest, at(CHEST, t), Tune.CHEST, dt)
	pull(state.View, at(VIEW, t), Tune.VIEW, dt)
	return passed
end

-- Standing with its face along `face`, then tipped the least that lays its up along `top` (a unit): it never rolls about itself, however
-- far over it goes (faced anew each frame, it spun half round as `top` crossed the way it faces).
local function framed(top: Vector3, face: Vector3): CFrame
	local stood = CFrame.lookAlong(Vector3.zero, Vector3.new(face.X, 0, face.Z))
	local axis = Vector3.yAxis:Cross(top)
	if axis.Magnitude < 1e-3 then return stood end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(top.Y, -1, 1))) * stood
end

-- `share` of the turn that puts a bottle's mouth, looking `way`, where its top was.
local function led(way: Vector3, share: number): CFrame
	local axis = way:Cross(Vector3.yAxis)
	if share <= 0 or axis.Magnitude < 1e-3 then return CFrame.identity end
	return CFrame.fromAxisAngle(axis.Unit, math.acos(math.clamp(way.Y, -1, 1)) * share)
end

-- How far into worrying the stopper it is (0 before the bite and once it is out, up to 1 as it gives).
local function strain(state: TState): number
	local t = state.At
	if t < Beats.Bite or t >= Beats.Pop then return 0 end
	return (t - Beats.Bite) / (Beats.Pop - Beats.Bite)
end

-- The shake of the head that worries the stopper now, side to side and up and down (-1 to 1, 0 but between bite and pop).
local function worry(state: TState): (number, number)
	local much = math.min(strain(state) * 3, 1)
	local wave = (state.At - Beats.Bite) * Tune.WORRY * 2 * math.pi
	return math.sin(wave) * much, math.sin(wave * 0.8) * much
end

-- The head's pitch (+ back), its turn (+ to the left) and the chest's lean (+ back) now, in radians.
function potionDrink.Body(state: TState): (number, number, number)
	local side, nod = worry(state)
	return state.Head.Value + nod * Tune.WORRY_NOD, state.Turn.Value + side * Tune.WORRY_TURN, state.Chest.Value
end

-- The head in the torso's space, about its neck.
function potionDrink.Head(state: TState): CFrame
	local pitch, turn = potionDrink.Body(state)
	return CFrame.new(Tune.NECK) * CFrame.Angles(0, turn, 0) * CFrame.Angles(pitch, 0, 0)
end

-- How far its stopper has crept out of its mouth (studs).
function potionDrink.Creep(state: TState): number
	local share = strain(state)
	return Tune.CREEP * share * share
end

-- How much of the left arm is the drink's (0 to 1).
function potionDrink.Share(state: TState): number
	return at(SHARE, state.At)
end

-- What the view is tipped by (radians, + up).
function potionDrink.View(state: TState): number
	return state.View.Value
end

-- Held in the hand at `middle` along `top`, `share` of it brought to `lips` instead: by its stopper before that is out, by
-- its mouth after.
local function brought(state: TState, grip: TGrip, middle: Vector3, top: Vector3, face: Vector3, lips: Vector3): CFrame
	local turned = framed(top, face) * led(grip.Way, at(LEAD, state.At))
	local share = at(LIPS, state.At)
	if share > 0 then
		local reach = if state.At < Beats.Spit then grip.Teeth + potionDrink.Creep(state) else 0
		middle = middle:Lerp(lips - turned * (grip.Mouth + grip.Way * reach), share)
	end
	return CFrame.new(middle) * turned
end

-- The held bottle and the palm on it, in the torso's space: to the lips of the head as it is tipped and turned.
function potionDrink.Held(state: TState, grip: TGrip): (CFrame, Vector3)
	local lips = potionDrink.Head(state) * Tune.LIPS
	local held = brought(state, grip, state.Hold.Value, state.Top.Value.Unit, Vector3.new(-0.5, 0, -1), lips)
	local middle = held.Position
	return held, middle + (Tune.SHOULDER - middle).Unit * Tune.PALM
end

-- The same as first person draws them, in the view's space: its face to the eye.
function potionDrink.HeldInView(state: TState, grip: TGrip): (CFrame, Vector3)
	local lips = if state.At < Beats.Spit
		then Tune.VIEW_TEETH + Vector3.xAxis * (worry(state) * Tune.WORRY_VIEW)
		else Tune.VIEW_LIPS
	local held = brought(state, grip, state.ViewHold.Value, state.ViewTop.Value.Unit, Vector3.new(0.15, -0.3, 1), lips)
	local middle = held.Position
	return held, middle + (Tune.VIEW_SHOULDER - middle).Unit * Tune.VIEW_PALM
end

-- What of the view the teeth move with once the stopper is out: it jumps up a little and settles.
function potionDrink.TeethInView(state: TState): CFrame
	local t = math.max(state.At - Beats.Pop, 0)
	return CFrame.new(0, 0.1 * math.sin(math.min(t * 16, math.pi)) * math.exp(-t * 3), 0)
end

-- Spat `t` seconds ago from `from` at `speed` (the world's), over a floor at `floor` with its middle `half` over it as it
-- lies: its frame now and how many times it has struck the floor.
function potionDrink.Spat(t: number, from: CFrame, speed: Vector3, floor: number, half: number): (CFrame, number)
	local flat, up = speed * Vector3.new(1, 0, 1), speed.Y
	local place, spin, turned, hits = from.Position, Tune.SPIN, 0, 0
	local ground = floor + half
	local axis = Vector3.yAxis:Cross(flat).Unit
	while true do
		local over = math.max(place.Y - ground, 0)
		local fall = (up + math.sqrt(up * up + 2 * Tune.GRAVITY * over)) / Tune.GRAVITY
		if hits >= Tune.BOUNCES then
			local sunk = math.clamp((t - Tune.LIES) / Tune.SINKS, 0, 1)
			local down = Vector3.yAxis * (sunk * sunk * Tune.SINK_DEPTH)
			return CFrame.new(place - down) * CFrame.fromAxisAngle(axis, turned) * from.Rotation, hits
		end
		if t < fall then
			local now = place + flat * t + Vector3.yAxis * (up * t - Tune.GRAVITY * t * t / 2)
			return CFrame.new(now) * CFrame.fromAxisAngle(axis, turned + spin * t) * from.Rotation, hits
		end
		t -= fall
		place = Vector3.new(place.X + flat.X * fall, ground, place.Z + flat.Z * fall)
		turned += spin * fall
		up = (Tune.GRAVITY * fall - up) * Tune.BOUNCE
		flat *= Tune.SLOWED
		spin *= Tune.SLOWED
		hits += 1
	end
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
