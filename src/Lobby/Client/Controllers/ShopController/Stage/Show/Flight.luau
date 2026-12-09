-- A hero carried from one spot to another by a move (the Gargoyle's flight, the Lich's glide), moved as a body that
-- flies does, never slid: eased in and out with no jerk at either end, over an arc (a rise and a bow out to the side),
-- leant into its acceleration and banked into its speed sideways in its own frame, so it tips forward setting off and
-- flares back coming in. A straight eased slide with the body turned in place read as a robot's (the user's,
-- 2026-12-09).
local Flight = {}

local UP = Vector3.yAxis

-- How a body tilts on its way: radians a stud a second squared of its acceleration (forward: a lean, sideways: part of
-- the bank) and a stud a second of its speed sideways (the bank), each held to Most.
export type TTilt = {
	AccelLean: number,
	SideBank: number,
	Most: number,
}

-- Eased in and out with no jerk at either end.
function Flight.Ease(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (u * (u * 6 - 15) + 10)
end

-- Where a way from `from` to `to`, bowed out by `bow` at its middle, is at share `u` of its time.
function Flight.At(from: Vector3, to: Vector3, bow: Vector3, u: number): Vector3
	local e = Flight.Ease(u)
	return from:Lerp(to, e) + bow * math.sin(math.pi * e)
end

-- How high over its hover a way rising `rise` at its middle is at share `u`.
function Flight.Rise(rise: number, u: number): number
	return rise * math.sin(math.pi * Flight.Ease(u))
end

-- The lean (+ forward) and roll (Hero's: + to the left) of a body facing the flat unit `facing` at share `u` of a way
-- of `seconds` from `from` to `to` bowed by `bow`.
function Flight.Tilt(
	from: Vector3,
	to: Vector3,
	bow: Vector3,
	u: number,
	seconds: number,
	facing: Vector3,
	tilt: TTilt
): (number, number)
	local du = 1 / 120
	local before = Flight.At(from, to, bow, math.max(u - du, 0))
	local here = Flight.At(from, to, bow, u)
	local after = Flight.At(from, to, bow, math.min(u + du, 1))
	local step = du * seconds
	local velocity = (after - before) / (2 * step)
	local acceleration = (after - here * 2 + before) / (step * step)
	local right = facing:Cross(UP)
	local most = tilt.Most
	local lean = math.clamp(acceleration:Dot(facing) * tilt.AccelLean, -most, most)
	local bank = velocity:Dot(right) * tilt.SideBank + acceleration:Dot(right) * tilt.AccelLean
	return lean, -math.clamp(bank, -most, most)
end

return Flight
