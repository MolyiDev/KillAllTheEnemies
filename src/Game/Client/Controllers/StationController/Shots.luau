-- Where the station's scene is seen from, in the room's own space (Room), so the films and the game look from one place.
local Shots = {}

-- The long move: a beat held behind the last pod, then up the lane, slow at first (Kane's and Doc's hatches go out before
-- the lens), to the commander's shoulder by the last voice.
local MOVE_FROM, MOVE_TO = 0.5, 6.1
local EYES = {
	{ 0, Vector3.new(9.5, 0.9, 71) },
	{ 0.3, Vector3.new(8, 1.6, 58) },
	{ 0.62, Vector3.new(3.2, 2.4, 33) },
	{ 0.86, Vector3.new(-1.2, 3.4, 11) },
	{ 1, Vector3.new(-2.8, 3.5, 3.4) },
}
local LOOKS =
	{ { 0, Vector3.new(-1.6, 4.6, -14) }, { 0.6, Vector3.new(-0.6, 6, -15.7) }, { 1, Vector3.new(-1.2, 8.6, -15.7) } }

local function ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end
Shots.Ease = ease

-- A smooth way through `keys` ({ share, place }) at `u`, easing nowhere but where its own clock does.
local function along(keys: { { any } }, u: number): Vector3
	for i = 2, #keys do
		local b = keys[i]
		if u > b[1] and i < #keys then continue end
		local a = keys[i - 1]
		local before, after = keys[i - 2] or a, keys[i + 1] or b
		local span = b[1] - a[1]
		local from = if before == a then (b[2] - a[2]) / span else (b[2] - before[2]) / (b[1] - before[1])
		local to = if after == b then (b[2] - a[2]) / span else (after[2] - a[2]) / (after[1] - a[1])
		local s = math.clamp((u - a[1]) / span, 0, 1)
		local s2, s3 = s * s, s * s * s
		return a[2] * (2 * s3 - 3 * s2 + 1)
			+ from * span * (s3 - 2 * s2 + s)
			+ b[2] * (3 * s2 - 2 * s3)
			+ to * span * (s3 - s2)
	end
	return keys[1][2]
end

-- The long move `t` seconds in: where from, at what, the field of view, and how far along it is.
function Shots.Opening(t: number): (Vector3, Vector3, number, number)
	local share = ease(math.clamp((t - MOVE_FROM) / (MOVE_TO - MOVE_FROM), 0, 1) ^ 1.45)
	-- A breath of drift under it, so the holds at either end are alive.
	local drift = Vector3.new(-0.5, 0.1, -1) * 0.22 * t * (1 - share)
	return along(EYES, share) + drift, along(LOOKS, share), 58 - share * 11, share
end

-- Across the desk from the screen's side, low: the dent in front of the lens and behind it, down the whole room, the pod.
-- `u` is 0 to 1 over the shot.
function Shots.Desk(u: number): (Vector3, Vector3, number)
	local share = ease(u)
	return Vector3.new(3.9 - share * 0.5, 3.6 - share * 0.1, -11.6 + share * 0.8),
		Vector3.new(0.8 - share * 1.3, 4 - share * 0.5, -3 + share * 1.5),
		48 - share * 5
end

-- The last pod before its window, from down the lane in to the seat; `u` 0 to 1.
function Shots.Pod(u: number): (Vector3, Vector3, number)
	local share = ease(u)
	return Vector3.new(-5 + share * 6.6, 1.4 + share * 0.9, 33 + share * 15),
		Vector3.new(0, 4 - share * 1.2, 58),
		50 + share * 2
end

return Shots
