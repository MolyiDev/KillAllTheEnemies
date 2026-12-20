-- How the mission map's globe turns and where its missions stand on the screen: plain maths in the page's 1080 px, no
-- engine objects, so it is checked headless (tools/lune/missionmap.luau). The globe is turned by a yaw and a pitch; a
-- place (TMission.At) is the turn that brings it to face the lens. Picked, its place is drawn to the front on a spring;
-- flung by hand it runs on under its own weight and is taken by the nearest place.
--
-- A mission's badge stands on its place on a stem; one gone round the back waits on the globe's rim, pointing over the
-- edge at it, so every mission is always there to press. Two badges never stand closer than ROOM, and one pushed aside
-- slides, never jumps.
local Turn = {}

-- The whole scene (the globe, everything on it and the space behind it) is drawn at this share of the size it was made
-- at, and as much nearer the lens: the same picture, with its farthest layer inside the 500 studs the engine still draws
-- at the lowest graphics level (GraphicsQualityController.DrawnStuds). Every length in Globe and Space is made times it.
local DRAWN = 0.3

Turn.Tune = table.freeze({
	DRAWN = DRAWN,
	-- The lens, degrees top to bottom of the screen, and the globe in studs of its own (Workspace.Planet's, SCALE of it).
	FOV = 20,
	RADIUS = 98.4 * DRAWN,
	-- The globe at rest on the 1920 x 1080 page: its middle and its radius.
	MIDDLE = Vector2.new(534, 592),
	DISC = 388,
	-- All the way in, before the view has drawn back at all, it is this much nearer than at rest.
	UNDER = 0.479,
	-- A picked place stands a little over the middle, so its light climbs off the globe; and the lens is off to the
	-- globe's right, so what faces it dead on is drawn left of the middle: turned back by this (degrees).
	LIFT = 12,
	ASIDE = 7.5,
	-- Drawn to a place: the spring's period and how much of it is damped. Flung: its drag and how hard the nearest place
	-- pulls. A hand turns it this far up and down at most.
	PERIOD = 0.95,
	PULL = 0.55,
	DAMP = 0.592,
	FLING_DRAG = 3.2,
	FLING_PULL = 12,
	FLING_SECONDS = 1.1,
	FLING_MOST = 9,
	PITCH_MOST = 40,
	-- A pick leans it back off the lens and in again.
	LEAN = 0.075,
	LEAN_SECONDS = 0.95,
	-- Badges: a stem's length, how far off the rim one round the back stands, the room between two, and the ease of a
	-- push from frame to frame (a second).
	STEM = 98,
	RIM = 54,
	ROOM = 134,
	SLIDE = 6.5,
})
local Tune = Turn.Tune
local TAN = math.tan(math.rad(Tune.FOV / 2))
local PAGE = Vector2.new(1920, 1080)
local STEP = 1 / 240

export type TPlace = { Yaw: number, Pitch: number, Out: Vector3 }
export type TState = {
	Yaw: number,
	Pitch: number,
	YawSpeed: number,
	PitchSpeed: number,
	-- The place it is drawn to, held by a hand, and how long since it was let go (math.huge: not flung).
	Goal: number,
	IsHeld: boolean,
	FlungFor: number,
	-- Seconds since the last pick (math.huge: none to lean for).
	LeanFor: number,
	Pushed: { Vector2 },
}
-- A mission's badge on the page: its place on the ground, the way it lies from the globe's middle (x right, y up), where
-- its badge stands and how far round the back it is (0 to 1).
export type TPin = { Place: Vector2, Way: Vector2, Badge: Vector2, Hidden: number }
export type TView = {
	-- The globe's middle from the lens (studs: right, up, away) and its turn.
	Offset: Vector3,
	Turn: CFrame,
	Pins: { TPin },
}

local function smoother(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * t * (t * (6 * t - 15) + 10)
end

-- The turn that brings the place at (`yaw`, `pitch`) radians to the front, for a lens looking along -Z.
function Turn.At(yaw: number, pitch: number): CFrame
	return CFrame.Angles(pitch, 0, 0) * CFrame.Angles(0, yaw, 0) * CFrame.Angles(math.pi / 2, 0, 0)
end

function Turn.Place(yawDeg: number, pitchDeg: number): TPlace
	local yaw, pitch = math.rad(yawDeg), math.rad(pitchDeg)
	return { Yaw = yaw, Pitch = pitch, Out = Turn.At(yaw, pitch):VectorToObjectSpace(Vector3.zAxis) }
end

local function goalOf(place: TPlace): (number, number)
	return place.Yaw + math.rad(Tune.ASIDE), place.Pitch - math.rad(Tune.LIFT)
end

function Turn.New(places: { TPlace }, goal: number): TState
	local yaw, pitch = goalOf(places[goal])
	return {
		Yaw = yaw,
		Pitch = pitch,
		YawSpeed = 0,
		PitchSpeed = 0,
		Goal = goal,
		IsHeld = false,
		FlungFor = math.huge,
		LeanFor = math.huge,
		Pushed = {},
	}
end

-- The shortest way round from `from` to `to`.
local function around(from: number, to: number): number
	return (to - from + math.pi) % (2 * math.pi) - math.pi
end

function Turn.Pick(state: TState, goal: number)
	state.Goal = goal
	state.FlungFor = math.huge
	state.LeanFor = 0
end

-- A hand has moved it by `across` and `down` page px over `dt`: the ground under the finger stays under it.
function Turn.Drag(state: TState, across: number, down: number, dt: number)
	local yaw, pitch = across / Tune.DISC, down / Tune.DISC
	local most = math.rad(Tune.PITCH_MOST)
	local before = state.Pitch
	state.Yaw += yaw
	state.Pitch = math.clamp(state.Pitch + pitch, -most, most)
	if dt <= 0 then return end
	-- The speed it is let go at: the hand's over its last few frames, not its last one alone.
	local share = math.min(dt * 20, 1)
	state.YawSpeed += (math.clamp(yaw / dt, -Tune.FLING_MOST, Tune.FLING_MOST) - state.YawSpeed) * share
	state.PitchSpeed += ((state.Pitch - before) / dt - state.PitchSpeed) * share
end

function Turn.Grab(state: TState)
	state.IsHeld = true
	state.YawSpeed, state.PitchSpeed = 0, 0
end

function Turn.Release(state: TState)
	state.IsHeld = false
	state.FlungFor = 0
end

-- The place a globe let go now comes to rest on: the nearest to where it would run on to by itself.
function Turn.Nearest(state: TState, places: { TPlace }): number
	local yaw = state.Yaw + state.YawSpeed / Tune.FLING_DRAG
	local pitch = state.Pitch
	local nearest, nearestSq = 1, math.huge
	for index, place in places do
		local goalYaw, goalPitch = goalOf(place)
		local across, up = around(yaw, goalYaw), goalPitch - pitch
		local sq = across * across + up * up
		if sq < nearestSq then
			nearest, nearestSq = index, sq
		end
	end
	return nearest
end

function Turn.Step(state: TState, places: { TPlace }, dt: number)
	state.LeanFor += dt
	if state.IsHeld then return end
	local goalYaw, goalPitch = goalOf(places[state.Goal])
	local w = 2 * math.pi / Tune.PERIOD
	local left = math.min(dt, 0.1)
	while left > 0 do
		local step = math.min(left, STEP)
		left -= step
		local across, up = around(state.Yaw, goalYaw), goalPitch - state.Pitch
		-- Flung, it runs on against its drag and is drawn in harder and harder until the place has it.
		local taken = math.clamp(state.FlungFor / Tune.FLING_SECONDS, 0, 1)
		state.FlungFor += step
		local pull = Tune.FLING_PULL + (w * w * Tune.PULL - Tune.FLING_PULL) * taken
		local drag = Tune.FLING_DRAG + (2 * w * Tune.DAMP - Tune.FLING_DRAG) * taken
		state.YawSpeed += (across * pull - state.YawSpeed * drag) * step
		state.PitchSpeed += (up * pull - state.PitchSpeed * drag) * step
		state.Yaw += state.YawSpeed * step
		state.Pitch += state.PitchSpeed * step
	end
end

-- Whether it has come to rest on its place, so nothing it carries moves.
function Turn.IsStill(state: TState, places: { TPlace }): boolean
	if state.IsHeld or state.LeanFor < Tune.LEAN_SECONDS then return false end
	local goalYaw, goalPitch = goalOf(places[state.Goal])
	return math.abs(around(state.Yaw, goalYaw)) < 2e-4
		and math.abs(goalPitch - state.Pitch) < 2e-4
		and math.abs(state.YawSpeed) < 2e-3
		and math.abs(state.PitchSpeed) < 2e-3
end

-- Badges kept apart from each other, the ones on the rim sliding round it.
local function keepApart(pins: { TPin }, middle: Vector2, rim: number)
	for _ = 1, 24 do
		for i = 2, #pins do
			for j = 1, i - 1 do
				local a, b = pins[i], pins[j]
				local gap = a.Badge - b.Badge
				local far = gap.Magnitude
				if far >= Tune.ROOM then continue end
				local way = if far > 1e-3 then gap / far else Vector2.xAxis
				local push = way * (Tune.ROOM - far) / 2
				-- The one seen on its place gives way least.
				local weightA, weightB = 0.15 + a.Hidden, 0.15 + b.Hidden
				local all = weightA + weightB
				a.Badge += push * weightA / all
				b.Badge -= push * weightB / all
			end
		end
		for _, pin in pins do
			if pin.Hidden <= 0.01 then continue end
			local gap = pin.Badge - middle
			local onRim = middle + (if gap.Magnitude > 1e-3 then gap.Unit else Vector2.xAxis) * rim
			pin.Badge = pin.Badge:Lerp(onRim, pin.Hidden)
		end
	end
end

-- The globe and its badges as the page shows them, on a window `tall` page px from top to bottom. `out` is how far the
-- view has drawn back, from all the way in (0) to at rest (1), `spin` a turn still to come as it comes out (radians). `dt` 0
-- puts every badge where it belongs at once.
function Turn.View(state: TState, places: { TPlace }, out: number, spin: number, tall: number, dt: number): TView
	local q = smoother(out)
	local lean = 0
	if state.LeanFor < Tune.LEAN_SECONDS then
		lean = Tune.LEAN * math.sin(math.pi * (state.LeanFor / Tune.LEAN_SECONDS) ^ 0.75)
	end
	local share = Tune.UNDER ^ (1 - q) + lean
	local turn = Turn.At(state.Yaw - spin, state.Pitch + spin / 6)
	local middle = (PAGE / 2):Lerp(Tune.MIDDLE, q)
	-- Page px to the lens's tangents: the whole window stands `tall` px across FOV.
	local perPx = TAN / (tall / 2)
	local rest = Tune.RADIUS / math.sin(math.atan(Tune.DISC * perPx))
	local depth = math.max(rest * share, Tune.RADIUS * 1.03)
	local offset =
		Vector3.new((middle.X - PAGE.X / 2) * perPx * depth, -(middle.Y - PAGE.Y / 2) * perPx * depth, -depth)

	local pins: { TPin } = table.create(#places)
	local disc = math.tan(math.asin(math.min(Tune.RADIUS / depth, 0.999))) / perPx
	local rim = disc + Tune.RIM
	for index, place in places do
		local way = turn:VectorToWorldSpace(place.Out)
		local at = offset + way * (Tune.RADIUS + 0.6 * DRAWN)
		local ground = PAGE / 2 + Vector2.new(at.X, -at.Y) / -at.Z / perPx
		local facing = way.Z - Tune.RADIUS / depth
		local hidden = 1 - smoother((facing + 0.1) / 0.24)
		local flat = Vector2.new(way.X, way.Y)
		local aside = if flat.Magnitude > 1e-3 then Vector2.new(flat.X, -flat.Y).Unit else Vector2.xAxis
		local stood = ground + Vector2.new(way.X * 30, -Tune.STEM - way.Y * 16)
		pins[index] = {
			Place = ground,
			Way = flat,
			Badge = stood:Lerp(middle + aside * rim, hidden),
			Hidden = hidden,
		}
	end
	local raw = table.create(#pins)
	for index, pin in pins do
		raw[index] = pin.Badge
	end
	keepApart(pins, middle, rim)
	local ease = if dt > 0 then 1 - math.exp(-Tune.SLIDE * dt) else 1
	for index, pin in pins do
		local push = pin.Badge - raw[index]
		local before = state.Pushed[index] or push
		local now = before:Lerp(push, ease)
		state.Pushed[index] = now
		pin.Badge = raw[index] + now
	end

	return { Offset = offset, Turn = turn, Pins = pins }
end

return Turn
