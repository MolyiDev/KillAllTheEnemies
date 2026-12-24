-- A number (or a few together, or a frame in space) over a story scene's time, as its data module packs it: keys joined
-- by straight lines, only as many as keep it to the film. Read forward: each remembers the key it was last at.
local Track = {}

-- N keys of C numbers: T their times (u16, 60ths of a second), V their values (u16, Lo + Step * value), both base64.
export type TRaw = { N: number, C: number, T: string, V: string, Lo: { number }, Step: { number } }
export type TTrack = { N: number, C: number, Times: { number }, Values: { number }, I: number }

local RATE = 60
local DIGITS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"

local digits = table.create(256, 0)
for i = 1, #DIGITS do
	digits[string.byte(DIGITS, i)] = i - 1
end

-- The u16s packed in `text`.
function Track.Numbers(text: string): { number }
	local count = (#text // 4 * 3) // 2
	local numbers = table.create(count)
	local n, low = 0, -1
	for i = 1, #text, 4 do
		local a, b, c, d = string.byte(text, i, i + 3)
		local held = digits[a] * 262144 + digits[b] * 4096 + digits[c] * 64 + digits[d]
		local first, second, third = held // 65536, held // 256 % 256, held % 256
		if low < 0 then
			n += 1
			numbers[n] = first + second * 256
			low = third
		else
			numbers[n + 1] = low + first * 256
			numbers[n + 2] = second + third * 256
			n += 2
			low = -1
		end
	end
	return numbers
end

function Track.Read(raw: TRaw): TTrack
	local n, c = raw.N, raw.C
	local times = Track.Numbers(raw.T)
	local values = Track.Numbers(raw.V)
	for i = 1, n do
		times[i] /= RATE
	end
	local lo, step = raw.Lo, raw.Step
	for i = 1, n * c do
		local channel = (i - 1) % c + 1
		values[i] = lo[channel] + values[i] * step[channel]
	end
	return { N = n, C = c, Times = times, Values = values, I = 1 }
end

-- The key at or before `t`, and how far on to the next one (0 to 1).
local function find(track: TTrack, t: number): (number, number)
	local times, n = track.Times, track.N
	local i = track.I
	if times[i] > t then i = 1 end
	while i < n and times[i + 1] <= t do
		i += 1
	end
	track.I = i
	if i >= n or t <= times[i] then return i, 0 end
	return i, (t - times[i]) / (times[i + 1] - times[i])
end

-- Channel `channel` (the first without one) at `t`; held before the first key and after the last.
function Track.At(track: TTrack, t: number, channel: number?): number
	local i, u = find(track, t)
	local at = (i - 1) * track.C + (channel or 1)
	local value = track.Values[at]
	return if u > 0 then value + (track.Values[at + track.C] - value) * u else value
end

-- Three channels from `first` as a Vector3.
function Track.VectorAt(track: TTrack, t: number, first: number): Vector3
	local i, u = find(track, t)
	local values, at = track.Values, (i - 1) * track.C + first
	local from = Vector3.new(values[at], values[at + 1], values[at + 2])
	if u <= 0 then return from end
	at += track.C
	return from:Lerp(Vector3.new(values[at], values[at + 1], values[at + 2]), u)
end

-- A track of places and turns (x, y, z and a quaternion) at `t`.
function Track.FrameAt(track: TTrack, t: number): CFrame
	local i, u = find(track, t)
	local v, a = track.Values, (i - 1) * 7
	local x, y, z = v[a + 1], v[a + 2], v[a + 3]
	local qx, qy, qz, qw = v[a + 4], v[a + 5], v[a + 6], v[a + 7]
	if u > 0 then
		local w = 1 - u
		x, y, z = x * w + v[a + 8] * u, y * w + v[a + 9] * u, z * w + v[a + 10] * u
		qx, qy = qx * w + v[a + 11] * u, qy * w + v[a + 12] * u
		qz, qw = qz * w + v[a + 13] * u, qw * w + v[a + 14] * u
	end
	local size = 1 / math.sqrt(qx * qx + qy * qy + qz * qz + qw * qw)
	return CFrame.new(x, y, z, qx * size, qy * size, qz * size, qw * size)
end

-- The curve through keys evenly spaced (the lens's), smooth in its speed too: channel `channel` at `t`.
function Track.SmoothAt(track: TTrack, t: number, channel: number): number
	local i, u = find(track, t)
	local values, c, n = track.Values, track.C, track.N
	local at = (i - 1) * c + channel
	if u <= 0 then return values[at] end
	local b, d = values[at], values[at + c]
	local a = if i > 1 then values[at - c] else 2 * b - d
	local e = if i + 2 <= n then values[at + 2 * c] else 2 * d - b
	return b + 0.5 * u * (d - a + u * (2 * a - 5 * b + 4 * d - e + u * (3 * (b - d) + e - a)))
end

-- Its last key's second.
function Track.EndsAt(track: TTrack): number
	return track.Times[track.N]
end

return Track
