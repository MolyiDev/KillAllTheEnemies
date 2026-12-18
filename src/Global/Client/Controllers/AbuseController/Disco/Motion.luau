-- How the disco's ball moves, all of it worked out from the beat: pure, in studs, seconds and beats (0 the first drop).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)

local Motion = {}

local Tune = table.freeze({
	-- How far over its place it comes from and goes back to.
	FAR = 56.5,
	-- How fast it falls as it starts and as the cable takes it (studs a second), and its bounce on the cable: how fast
	-- (radians a second) and how soon it settles.
	FALL_SPEED = 95,
	LAND_SPEED = 26,
	BOUNCE = 9,
	SETTLE = 3.4,
	-- A half's turn a beat and through the drop (degrees), this share of it on the beat and the rest steadily; the belt's,
	-- a lamp on every two beats.
	TURN_BEAT = 30,
	TURN_DROP = 140,
	TURN_SNAP = 0.7,
	BELT_BEAT = 18,
	-- It dips on each beat, this far, twice on the drop.
	PUMP = 0.45,
	-- The drop: open this soon, held to here.
	OPEN = 0.08,
	HOLD = 0.34,
	-- How far it leans as it is carried along (radians a stud a second, at most) and how it swings back.
	LEAN = 0.02,
	MOST_LEAN = 0.3,
	SWING = 3.2,
	SWING_DAMP = 0.9,
})

-- The beats in a bar: each bar's first is the drop.
Motion.BAR = 4
-- It comes down over two beats, and the cable takes it on the first drop.
Motion.LAND_SECONDS = 2 * AbuseCore.DISCO_BEAT
-- Shut again, this long after the drop.
Motion.SHUT_SECONDS = 0.72

-- The ball's lean under its cable (x and z, radians) and how fast that changes.
export type TSwing = { Lean: Vector3, Speed: Vector3 }

-- How far over its place it is `since` the cable took it (under 0: still falling): a fall that slows into the cable, and
-- the bounce on it.
function Motion.Fallen(since: number): number
	if since >= 0 then
		return -Tune.LAND_SPEED / Tune.BOUNCE * math.sin(Tune.BOUNCE * since) * math.exp(-Tune.SETTLE * since)
	end

	local t = math.max(1 + since / Motion.LAND_SECONDS, 0)
	return (2 * t ^ 3 - 3 * t ^ 2 + 1) * Tune.FAR
		- (t ^ 3 - 2 * t ^ 2 + t) * Tune.FALL_SPEED * Motion.LAND_SECONDS
		- (t ^ 3 - t ^ 2) * Tune.LAND_SPEED * Motion.LAND_SECONDS
end

-- How far up it has been hauled, `leaving` of the way through its leaving: it sinks on its cable first, then goes.
function Motion.Hauled(leaving: number): number
	return leaving * leaving * (1.9 * leaving - 0.9) * Tune.FAR
end

-- Its dip, `sinceBeat` after a beat.
function Motion.Pump(sinceBeat: number, isDrop: boolean): number
	return -Tune.PUMP * (if isDrop then 2 else 1) * math.sin(13 * sinceBeat) * math.exp(-7 * sinceBeat)
end

-- How far open it is `since` the drop, 0 to 1.
function Motion.Open(since: number): number
	if since < Tune.OPEN then return math.sin(since / Tune.OPEN * math.pi / 2) end
	if since < Tune.HOLD then return 1 end
	local t = math.clamp((since - Tune.HOLD) / (Motion.SHUT_SECONDS - Tune.HOLD), 0, 1)
	return 1 - t * t * (3 - 2 * t)
end

-- A half's turn at `beats`, in radians: most of each beat's on the beat, never standing still.
function Motion.Turn(beats: number): number
	local index = math.floor(beats)
	local into = beats - index
	local inBar = index % Motion.BAR
	local whole = index // Motion.BAR * (Tune.TURN_DROP + Tune.TURN_BEAT * (Motion.BAR - 1))
	if inBar > 0 then
		whole += Tune.TURN_DROP + Tune.TURN_BEAT * (inBar - 1)
	end

	local step = if inBar == 0 then Tune.TURN_DROP else Tune.TURN_BEAT
	local snapped = 1 - (1 - into) ^ 3
	return math.rad(whole + step * (into + (snapped - into) * Tune.TURN_SNAP))
end

-- The belt's turn at `beats`, in radians.
function Motion.BeltTurn(beats: number): number
	return math.rad(Tune.BELT_BEAT) * beats
end

function Motion.NewSwing(): TSwing
	return { Lean = Vector3.zero, Speed = Vector3.zero }
end

-- The ball's lean once it has been carried `moved` over the floor in `dt`.
function Motion.Swing(swing: TSwing, moved: Vector3, dt: number): CFrame
	if dt > 0 then
		local pull = moved / dt * -Tune.LEAN
		if pull.Magnitude > Tune.MOST_LEAN then pull = pull.Unit * Tune.MOST_LEAN end
		local step = math.min(dt, 1 / 30)
		swing.Speed += ((pull - swing.Lean) * Tune.SWING ^ 2 - swing.Speed * 2 * Tune.SWING_DAMP) * step
		swing.Lean += swing.Speed * step
	end

	return CFrame.Angles(swing.Lean.Z, 0, -swing.Lean.X)
end

return Motion
