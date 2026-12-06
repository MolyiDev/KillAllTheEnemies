-- A camera's way through a scene's shots, smoother than keys eased one to the next: each shot's keys are joined by a
-- cubic spline in TIME (its speed and acceleration carry through every key, however far apart they are; flat only as
-- the last shot ends), and the eye, the look point, the field of view and the roll follow that through a critically
-- damped spring, read a little ahead so the spring's delay is taken back. A cut puts the spring on the new shot at
-- once, at that shot's own speed. Eased key to key, the camera stopped on every key or changed speed there, which read
-- as rough (Assets/models/Bosses/Spider/anim/camera_curves.py is the same path, for the offline renders).
local cameraPath = {}

-- The spring's stiffness (radians a second: it settles in about half a second) and how far it trails a steady move.
local OMEGA = 9
local LAG = 2 / OMEGA
-- The step a shot's speed is read over where a cut joins it.
local SPEED_STEP = 1e-3

-- A key the camera passes through: when (seconds), where the eye is, what it looks at, its field of view and roll.
-- (BossesCore.TShotKey is one, with more.)
export type TKey = { Time: number, Eye: Vector3, Look: Vector3, Fov: number, Roll: number }
-- A value on the path: a Vector3 or a number (the arithmetic below is the same for both).
type TValue = any
type TCurve = { Values: { TValue }, Bends: { TValue } }
type TShot = { Times: { number }, Eye: TCurve, Look: TCurve, Fov: TCurve, Roll: TCurve }
export type TPath = { Shots: { TShot } }
-- Where a camera following a path is: what it shows and how fast each is changing, on which shot, read at what time.
export type TFollow = {
	Eye: Vector3,
	Look: Vector3,
	Fov: number,
	Roll: number,
	EyeSpeed: Vector3,
	LookSpeed: Vector3,
	FovSpeed: number,
	RollSpeed: number,
	Shot: number,
	Time: number,
}

-- The spline's second derivative at each key (a tridiagonal solve): free at both ends, or flat at the last.
local function bendsOf(times: { number }, values: { TValue }, isFlatEnd: boolean): { TValue }
	local n = #times
	local zero = values[1] * 0
	local bends = table.create(n, zero)
	if n < 3 and not isFlatEnd then return bends end

	local upper = table.create(n, 0)
	local right = table.create(n, zero)
	for i = 2, n do
		local before = times[i] - times[i - 1]
		local lower, middle, above, wanted
		if i < n then
			local after = times[i + 1] - times[i]
			lower, middle, above = before, 2 * (before + after), after
			wanted = ((values[i + 1] - values[i]) / after - (values[i] - values[i - 1]) / before) * 6
		elseif isFlatEnd then
			lower, middle, above = before, 2 * before, 0
			wanted = (values[i] - values[i - 1]) * (-6 / before)
		else
			lower, middle, above, wanted = 0, 1, 0, zero
		end
		local pivot = middle - lower * upper[i - 1]
		upper[i] = above / pivot
		right[i] = (wanted - right[i - 1] * lower) / pivot
	end

	bends[n] = right[n]
	for i = n - 1, 1, -1 do
		bends[i] = right[i] - bends[i + 1] * upper[i]
	end

	return bends
end

local function curveOf(times: { number }, values: { TValue }, isFlatEnd: boolean): TCurve
	return { Values = values, Bends = bendsOf(times, values, isFlatEnd) }
end

local function valueAt(curve: TCurve, times: { number }, segment: number, t: number): TValue
	local from, to = times[segment], times[segment + 1]
	local span = to - from
	local left, gone = to - t, t - from
	local values, bends = curve.Values, curve.Bends
	return (bends[segment] * left ^ 3 + bends[segment + 1] * gone ^ 3) / (6 * span)
		+ (values[segment] / span - bends[segment] * span / 6) * left
		+ (values[segment + 1] / span - bends[segment + 1] * span / 6) * gone
end

-- A shot at clock `t`, held at its ends: (eye, look, field of view, roll).
local function shotAt(shot: TShot, t: number): (Vector3, Vector3, number, number)
	local times = shot.Times
	local count = #times
	t = math.clamp(t, times[1], times[count])
	local segment = 1
	while segment < count - 1 and t >= times[segment + 1] do
		segment += 1
	end

	return valueAt(shot.Eye, times, segment, t),
		valueAt(shot.Look, times, segment, t),
		valueAt(shot.Fov, times, segment, t),
		valueAt(shot.Roll, times, segment, t)
end

-- One critically damped step of `value` (changing at `speed`) toward `goal` over `dt`: exact, so no overshoot at any dt.
local function spring(value: TValue, speed: TValue, goal: TValue, dt: number): (TValue, TValue)
	local off = value - goal
	local decay = math.exp(-OMEGA * dt)
	local carried = speed + off * OMEGA
	return goal + (off + carried * dt) * decay, (speed - carried * (OMEGA * dt)) * decay
end

-- The path through `shots` (runs of keys; each starts where the last ends, with a cut). The keys' eases are not
-- used: a key is somewhere the camera passes, not somewhere it arrives.
function cameraPath.new(shots: { { TKey } }): TPath
	local built = table.create(#shots)
	for index, keys in shots do
		local count = #keys
		local times = table.create(count)
		local eyes, looks, fovs, rolls =
			table.create(count), table.create(count), table.create(count), table.create(count)
		for i, key in keys do
			times[i], eyes[i], looks[i], fovs[i], rolls[i] = key.Time, key.Eye, key.Look, key.Fov, key.Roll
		end
		local isLast = index == #shots
		built[index] = {
			Times = times,
			Eye = curveOf(times, eyes, isLast),
			Look = curveOf(times, looks, isLast),
			Fov = curveOf(times, fovs, isLast),
			Roll = curveOf(times, rolls, isLast),
		}
	end

	return { Shots = built }
end

-- A camera at rest on (`eye`, `look`, `fov`), to follow a path from clock `t`: it is drawn onto the path's first shot
-- rather than cut to it.
function cameraPath.From(eye: Vector3, look: Vector3, fov: number, t: number): TFollow
	return {
		Eye = eye,
		Look = look,
		Fov = fov,
		Roll = 0,
		EyeSpeed = Vector3.zero,
		LookSpeed = Vector3.zero,
		FovSpeed = 0,
		RollSpeed = 0,
		Shot = 1,
		Time = t,
	}
end

-- Moves `follow` along `path` to clock `t` (never back). The path may be another than last time's (a scene whose
-- ending was just settled): the spring carries the camera over to it.
function cameraPath.Step(path: TPath, follow: TFollow, t: number)
	local shots = path.Shots
	local index = 1
	for i, shot in shots do
		if t >= shot.Times[1] then index = i end
	end

	local shot = shots[index]
	if index ~= follow.Shot then
		local eye, look, fov, roll = shotAt(shot, t)
		local nextEye, nextLook, nextFov, nextRoll = shotAt(shot, t + SPEED_STEP)
		follow.Shot = index
		follow.Eye, follow.Look, follow.Fov, follow.Roll = eye, look, fov, roll
		follow.EyeSpeed = (nextEye - eye) / SPEED_STEP
		follow.LookSpeed = (nextLook - look) / SPEED_STEP
		follow.FovSpeed = (nextFov - fov) / SPEED_STEP
		follow.RollSpeed = (nextRoll - roll) / SPEED_STEP
		follow.Time = t
		return
	end

	local dt = math.max(t - follow.Time, 0)
	follow.Time = t
	if dt <= 0 then return end
	local eye, look, fov, roll = shotAt(shot, t + LAG)
	follow.Eye, follow.EyeSpeed = spring(follow.Eye, follow.EyeSpeed, eye, dt)
	follow.Look, follow.LookSpeed = spring(follow.Look, follow.LookSpeed, look, dt)
	follow.Fov, follow.FovSpeed = spring(follow.Fov, follow.FovSpeed, fov, dt)
	follow.Roll, follow.RollSpeed = spring(follow.Roll, follow.RollSpeed, roll, dt)
end

return cameraPath
