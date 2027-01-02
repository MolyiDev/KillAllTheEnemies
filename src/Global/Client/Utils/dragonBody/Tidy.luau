--!native
-- The last thing done to a row, and nothing the controller remembers: what would lie in the body, in its twin or in the floor for
-- a moment is led round it, from a little before to a little after. No foot that stands is moved, no time, no turn, no pace.
local Feet = require(script.Parent.Feet)
local Maths = require(script.Parent.Maths)
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)
local State = require(script.Parent.State)
local Tune = require(script.Parent.Tune)

type TState = State.TState
type TLed = State.TLed

local Tidy = {}

local along, between, smooth, wrap = Maths.Along, Maths.Between, Maths.Smooth, Maths.Wrap
local IX, BONE, HEADS = Pose.IX, Pose.BONE, Rest.HEADS

-- As it lies in the rest pose. The chest's keel: how low it hangs, by how far ahead. The hips and the tail as rings, by how far
-- ahead: the middle's height, half the height, half the width.
local KEEL_AT = { -0.5, 0.25, 1, 1.75, 2.5, 3.25, 4, 4.75, 5.5, 6.2 }
local KEEL = { 3.7, 3.23, 2.8, 2.63, 2.5, 2.62, 2.88, 3.2, 4, 5 }
local RING_AT = { -10.6, -9, -8.2, -7.4, -6.6, -5.8, -5, -4.2, -3.4, -2 }
local RING_Z = { 2.12, 2.87, 3.28, 3.7, 4.1, 4.49, 4.82, 5.09, 5.23, 5.4 }
local RING_TALL = { 0.79, 0.98, 1.06, 1.15, 1.22, 1.28, 1.32, 1.36, 1.33, 1.25 }
local RING_WIDE = { 0.79, 0.95, 1.03, 1.13, 1.23, 1.36, 1.51, 1.62, 1.66, 1.6 }
-- Points of a hand, of a hind foot's toes, of a wing's last finger, of an elbow, each from its own joint (x, y, z).
-- stylua: ignore
local HAND = {
	-0.09, 2.54, -0.96, 1.24, -0.65, -0.96, -0.24, 0.43, 0.33, 1.08, 1.27, -0.61, 0.24, -0.43, -0.33, 1.22, 2.04, -0.96,
	-0.06, 1.85, -0.45, 0.65, 0.96, -0.07, 0.58, 0.17, 0.14, 0.6, -0.33, -0.91, -0.04, 1.22, -0.07,
}
-- stylua: ignore
local TOES = {
	1.04, -1.07, -0.52, 1.26, 1.42, -0.04, 1.01, 0.46, 0.13, 1.26, 1.87, -0.52, 1.01, 0.93, -0.45, 1.1, 1.54, 0.1,
	0.22, -0.58, 0.12,
}
local FINGER = { 1.6, -9.4, -0.5, 1.6, -10.4, -0.9, 1.1, -9.4, -0.5 }
local ELBOW = { 0.33, -0.63, -0.8, -0.33, -0.64, -0.77, -0.15, -1.29, -0.21, -0.28, -1.95, 0.5 }
-- The share of each that goes with the forearm, the rest with the upper arm.
local ELBOW_SHARE = { 0.85, 0.85, 0.5, 0.5 }
local RING_BONES = { BONE.Hips, BONE.Tail1, BONE.Tail2, BONE.Tail3, BONE.Tail4 }
local UPPER = { BONE.UpperArm_L, BONE.UpperArm_R }
local FOREARM = { BONE.Forearm_L, BONE.Forearm_R }
local FINGERS = { BONE.Finger4_L, BONE.Finger4_R }

-- A limb's points now, and as something else sees them.
local spun = table.create(33, 0)
local seen = table.create(33, 0)
local moved = table.create(33, 0)

-- How far to move what would be `d` deep so that it ends `clear` outside. What only passes near is left alone.
local function ledOff(d: number, clear: number): number
	return if d <= 0 then 0 else smooth(d / 0.12) * (d + clear)
end

-- `from`'s points turned out by `yaw` and up by `pitch` (radians), into `into`.
local function spin(from: { number }, count: number, yaw: number, pitch: number, into: { number })
	local cy, sy, cp, sp = math.cos(yaw), math.sin(yaw), math.cos(pitch), math.sin(pitch)
	for index = 1, count * 3, 3 do
		local x, y, z = from[index], from[index + 1], from[index + 2]
		local on = cp * y - sp * z
		into[index] = cy * x - sy * on
		into[index + 1] = sy * x + cy * on
		into[index + 2] = sp * y + cp * z
	end
end

-- Aside and down, from what is asked: on a spring, never at once, and nothing at all once it is over.
local function lead(led: TLed, x: number, y: number, rate: number, dt: number): (number, number)
	local h = dt / 2
	for _ = 1, 2 do
		led.XSpeed += (rate * rate * (x - led.X) - 2 * rate * led.XSpeed) * h
		led.X += led.XSpeed * h
		led.YSpeed += (rate * rate * (y - led.Y) - 2 * rate * led.YSpeed) * h
		led.Y += led.YSpeed * h
	end
	if math.max(math.abs(led.X), math.abs(led.Y)) < 2e-3 and math.max(math.abs(x), math.abs(y)) < 1e-6 then
		led.IsOn, led.X, led.Y, led.XSpeed, led.YSpeed = false, 0, 0, 0, 0
		return 0, 0
	end
	led.IsOn = true
	return led.X, led.Y
end

-- How far aside and down these points have to go to be off the chest, `points` in its own space, written as the left's.
local function offKeel(points: { number }, floor: number): (number, number)
	local out, down = 0, 0
	for _ = 1, 3 do
		local worst, aside, low = -math.huge, 0, 0
		for index = 1, 33, 3 do
			local x, y, z = -(points[index] - out), points[index + 1], points[index + 2] - down
			local h = z - between(y, KEEL_AT, KEEL)
			local over = 0.4 + 2 * math.sqrt(math.max(h, 0) / 2.2) - x + math.min(h, 0) * 4
			local under = h - 2.2 * (math.max(x - 0.4, 0) / 2) ^ 2
			local n = math.sqrt(over * over + under * under) + 1e-6
			local deep = over * under / n
			if over <= 0 or under <= 0 then
				deep = -math.min(math.abs(deep) + (if over * under < 0 then 9 else 0), 9)
			end
			if deep > worst then
				worst, aside, low = deep, math.abs(under) / n, math.abs(over) / n
			end
		end
		local e = ledOff(worst - 0.05, 0.15)
		if e <= 0 then break end
		local dz = math.min(e * low, math.max(0, floor * 0.7 - down))
		down += dz
		out += e * aside + (e * low - dz) * 0.5
	end
	return out, down
end

-- A hand in the chest's space: `spun` about (x, y, z), in the body's space or (carried) already in the chest's.
local function toChest(s: TState, x: number, y: number, z: number, mirror: number, isAir: boolean, into: { number })
	if isAir then
		for index = 1, 33, 3 do
			into[index], into[index + 1], into[index + 2] = x + spun[index], y + spun[index + 1], z + spun[index + 2]
		end
		return
	end
	local g, at = s.Pose.Turn, s.Pose.Place
	local i, p = (BONE.Chest - 1) * 9, (BONE.Chest - 1) * 3
	local g1, g2, g3, g4, g5, g6, g7, g8, g9 =
		g[i + 1], g[i + 2], g[i + 3], g[i + 4], g[i + 5], g[i + 6], g[i + 7], g[i + 8], g[i + 9]
	local ax, ay, az = at[p + 1], at[p + 2], at[p + 3]
	for index = 1, 33, 3 do
		local dx, dy, dz = (x + spun[index]) * mirror - ax, y + spun[index + 1] - ay, z + spun[index + 2] - az
		into[index] = (g1 * dx + g4 * dy + g7 * dz + HEADS[p + 1]) * mirror
		into[index + 1] = g2 * dx + g5 * dy + g8 * dz + HEADS[p + 2]
		into[index + 2] = g3 * dx + g6 * dy + g9 * dz + HEADS[p + 3]
	end
end

-- `points` and where they will be `frames` on if they go on as they go, into `moved`; `was`: a frame ago.
local function ahead(points: { number }, was: { number }, has: boolean, count: number, rate: number, frames: number)
	for index = 1, count * 3 do
		local v = if has then math.clamp((points[index] - was[index]) * rate, -0.8, 0.8) else 0
		moved[index] = points[index] + v * frames
	end
end

local function offChest(
	s: TState,
	r: { number },
	foot: Feet.TFoot,
	led: TLed,
	isAir: boolean,
	dt: number
): (number, number)
	local o, side = foot.At, foot.Side
	local mirror = -side
	local first = if isAir then o + 7 else o
	local x, y, z = r[first], r[first + 1], r[first + 2]
	local turn = if isAir then r[o + 10] else r[o + 3]
	local yaw = if isAir then 0 else math.rad(r[o + 4])
	local out, down = 0, 0
	local rate = 1 / (dt * 60)
	spin(HAND, 11, yaw, math.rad(turn), spun)
	local ground = foot.Floor - s.Ground

	local was = led.Way
	led.Way = foot.Way
	if isAir then
		toChest(s, x, y, z, mirror, true, seen)
		for frames = 0, 4, 2 do
			ahead(seen, led.Points, led.HasPoints, 11, rate, frames)
			local a, b = offKeel(moved, 9)
			out, down = math.max(out, a), math.max(down, b)
		end
		table.move(seen, 1, 33, 1, led.Points)
		led.HasPoints = true
		return math.min(out, 0.9), math.min(down, 0.6)
	end

	local floor = math.huge
	for index = 3, 33, 3 do
		floor = math.min(floor, z + spun[index])
	end
	floor = math.max(0, floor - ground - 0.06)

	-- The standing twin, in its own space, its outer side to the left.
	local twin = foot.Twin
	local isBeside = not twin.IsUp and not twin.Gone
	if isBeside then
		local c, n = math.cos(s.Face), math.sin(s.Face)
		local dx, dy = twin.X - s.X, twin.Y - s.Y
		local wx, wy = c * dx + n * dy, -n * dx + c * dy
		local a = wrap(twin.Yaw - s.Face)
		local ca, sa = math.cos(a), math.sin(a)
		for index = 1, 33, 3 do
			local px, py = (x + spun[index]) * mirror - wx, y + spun[index + 1] - wy
			seen[index] = -(ca * px + sa * py) * twin.Side - 0.04
			seen[index + 1] = -sa * px + ca * py - 0.95
			seen[index + 2] = z + spun[index + 2] - (twin.Floor - s.Ground)
		end
		local aside = 0
		for frames = 0, 4, 2 do
			ahead(seen, led.Twin, led.HasTwin, 11, rate, frames)
			local worst = -math.huge
			for index = 1, 33, 3 do
				local near = (math.abs(moved[index] / 1.28) ^ 4 + math.abs(moved[index + 1] / 1.6) ^ 4) ^ 0.25
				local tall = math.clamp((1.4 - moved[index + 2]) / 0.4, 0, 1)
				worst = math.max(worst, (1 - near) * 1.28 - 9 * (1 - tall))
			end
			aside = math.max(aside, ledOff(worst - 0.02, 0.22))
		end
		table.move(seen, 1, 33, 1, led.Twin)
		led.HasTwin = true
		out = aside
	end

	-- Where it will be over the next frames on its own curve, the body going on as it goes.
	local step = if was then math.clamp((foot.Way - was) * rate, 0.01, 0.12) else 0.04
	local high = between(s.Pace, Tune.GAITS.PACE, Tune.GAITS.HAND_UP)
		* (1 - 0.45 * math.abs(s.Turn) * s.Walk * (1 - s.Run))
		* foot.High
	local round = 0.3 + 0.45 * s.Run
	local x0, y0, z0, yaw0, turn0 = 0, 0, 0, 0, 0
	for frames = 0, 6, 2 do
		local u = math.min(1, foot.Way + step * frames)
		local e = along(Feet.SWING, u)
		e += (along(Feet.QUICK, u) - e) * s.Run
		local face = s.Face + s.Turning * frames / 60
		local gone = s.Pace * frames / 60
		local dx = foot.FromX + (foot.GoalX - foot.FromX) * e - s.X + math.sin(s.Face) * gone
		local dy = foot.FromY + (foot.GoalY - foot.FromY) * e - s.Y - math.cos(s.Face) * gone
		local c, n = math.cos(face), math.sin(face)
		local px = -(c * dx + n * dy) * side - round * math.sin(math.pi * u) ^ 2
		local py = -n * dx + c * dy
		local pz = high * Feet.Clear(u)
		local pyaw = -math.deg(wrap(foot.FromYaw + wrap(foot.GoalYaw - foot.FromYaw) * e - face)) * side
		local pturn = along(Feet.CLAWS, u) * foot.High
		if frames == 0 then
			x0, y0, z0, yaw0, turn0 = px, py, pz, pyaw, pturn
		end
		spin(HAND, 11, yaw + math.rad(pyaw - yaw0), math.rad(turn + pturn - turn0), spun)
		toChest(s, x + px - x0, y + py - y0, z + pz - z0, mirror, false, moved)
		local a, b = offKeel(moved, floor)
		out, down = math.max(out, a), math.max(down, b)
	end

	return math.min(out, 0.9), math.min(down, 0.6)
end

-- How far aside a hind foot's toes have to go to be off the hips and the tail.
local function offTail(s: TState, r: { number }, foot: Feet.TFoot, led: TLed, isAir: boolean, dt: number): number
	local o, mirror = foot.At, -foot.Side
	local first = if isAir then o + 7 else o
	local x, y, z = r[first], r[first + 1], r[first + 2]
	local turn = if isAir then r[o + 11] else r[o + 5]
	spin(TOES, 7, if isAir then 0 else math.rad(r[o + 4]), math.rad(turn), spun)
	local g, at = s.Pose.Turn, s.Pose.Place
	local i, p = (BONE.Hips - 1) * 9, (BONE.Hips - 1) * 3
	for index = 1, 21, 3 do
		local px, py, pz = (x + spun[index]) * mirror, y + spun[index + 1], z + spun[index + 2]
		if isAir then
			px, py, pz = px - HEADS[p + 1], py - HEADS[p + 2], pz - HEADS[p + 3]
			px, py, pz =
				at[p + 1] + g[i + 1] * px + g[i + 2] * py + g[i + 3] * pz,
				at[p + 2] + g[i + 4] * px + g[i + 5] * py + g[i + 6] * pz,
				at[p + 3] + g[i + 7] * px + g[i + 8] * py + g[i + 9] * pz
		end
		spun[index], spun[index + 1], spun[index + 2] = px, py, pz
	end
	local best = 0
	local rate = 1 / (dt * 60)
	for ring, bone in RING_BONES do
		i, p = (bone - 1) * 9, (bone - 1) * 3
		local top = HEADS[p + 2]
		local last = if ring == 1 then -5 else top - 1.75
		for index = 1, 21, 3 do
			local dx, dy, dz = spun[index] - at[p + 1], spun[index + 1] - at[p + 2], spun[index + 2] - at[p + 3]
			seen[index] = g[i + 1] * dx + g[i + 4] * dy + g[i + 7] * dz + HEADS[p + 1]
			seen[index + 1] = g[i + 2] * dx + g[i + 5] * dy + g[i + 8] * dz + HEADS[p + 2]
			seen[index + 2] = g[i + 3] * dx + g[i + 6] * dy + g[i + 9] * dz + HEADS[p + 3]
		end
		local was = led.Rings[ring]
		for frames = 0, 4, 2 do
			ahead(seen, was, led.HasRing[ring], 7, rate, frames)
			local out = 0
			for _ = 1, 3 do
				local e = 0
				for index = 1, 21, 3 do
					local py = moved[index + 1]
					local on = math.clamp((py - last + 0.4) / 0.4, 0, 1)
					if ring > 1 then
						on *= math.clamp((top + 0.4 - py) / 0.4, 0, 1)
					end
					if on == 0 then continue end
					-- The tail's own spring runs after this and lifts or drops it by up to a stud.
					local tall = between(py, RING_AT, RING_TALL) + 0.9 * math.clamp((-6 - py) / 0.8, 0, 1)
					local wide = between(py, RING_AT, RING_WIDE)
					local n = math.abs((moved[index] - out * mirror) / wide) ^ 2.4
						+ math.abs((moved[index + 2] - between(py, RING_AT, RING_Z)) / tall) ^ 2.4
					if n >= 1 then continue end
					e = math.max(e, ledOff((1 - n ^ (1 / 2.4)) * math.min(wide, tall) - 0.03, 0.15) * on)
				end
				if e == 0 then break end
				out += e
			end
			best = math.max(best, out)
		end
		table.move(seen, 1, 21, 1, was)
		led.HasRing[ring] = true
	end

	return math.min(best, 0.9)
end

-- The lowest of an elbow's points with the arm turned out by `wide`.
local function lowest(s: TState, r: { number }, foot: Feet.TFoot, wide: number): number
	local o, index = foot.At, foot.Index
	local pose = s.Pose
	Pose.Limb(
		pose,
		index,
		r[o],
		r[o + 1],
		r[o + 2],
		r[o + 3],
		r[o + 4],
		r[o + 5],
		-0.25 * (1 - wide) - 0.75 * wide,
		-(1 - wide) - 0.75 * wide,
		0.1 * (1 - wide) + 0.55 * wide
	)
	local g, at = pose.Turn, pose.Place
	local upper, lower = UPPER[index], FOREARM[index]
	local i, j = (upper - 1) * 9, (lower - 1) * 9
	local topZ, midZ = at[upper * 3], at[lower * 3]
	local q = (lower - 1) * 3
	local ox, oy, oz = Pose.OFFSETS[q + 1], Pose.OFFSETS[q + 2], Pose.OFFSETS[q + 3]
	local mirror = -foot.Side
	local low = math.huge
	for point = 1, 4 do
		local k = point * 3 - 3
		local x, y, z = ELBOW[k + 1] * mirror, ELBOW[k + 2], ELBOW[k + 3]
		local a = midZ + g[j + 7] * x + g[j + 8] * y + g[j + 9] * z
		local b = topZ + g[i + 7] * (x + ox) + g[i + 8] * (y + oy) + g[i + 9] * (z + oz)
		low = math.min(low, b + (a - b) * ELBOW_SHARE[point])
	end
	return low - (foot.Floor - s.Ground)
end

-- An elbow that would dip into the floor under a deep crouch is turned out: the hand stays, the arm lies flatter.
local function elbowUp(s: TState, r: { number }, foot: Feet.TFoot, led: TLed, dt: number)
	local at = foot.At + 12
	local from = r[at]
	local wide = from
	local z = lowest(s, r, foot, wide)
	local was = led.Elbow
	led.Elbow = z
	local v = if was then math.clamp((z - was) / (dt * 60), -0.8, 0.8) else 0
	local rise = 0
	-- Only an elbow that is low already.
	if z < 0.14 then
		rise = math.max(ledOff(-0.1 - z, 0.05), ledOff(-0.1 - z - v * 8, 0.05)) * smooth((0.14 - z) / 0.1)
	end
	if rise > 0 then
		for _ = 1, 4 do
			local now = lowest(s, r, foot, wide)
			local slope = (lowest(s, r, foot, wide + 0.05) - now) / 0.05
			wide = math.min(from + 0.7, wide + math.clamp((z + rise - now) / math.max(0.15, slope), -0.5, 0.5))
		end
	end
	local to = wide - from
	if to == 0 and not led.IsWide then return end
	local h = dt / 2
	for _ = 1, 2 do
		led.WideSpeed += (576 * (to - led.Wide) - 48 * led.WideSpeed) * h
		led.Wide += led.WideSpeed * h
	end
	if math.abs(led.Wide) < 2e-3 and math.abs(to) < 1e-6 then
		led.IsWide, led.Wide, led.WideSpeed = false, 0, 0
		return
	end
	led.IsWide = true
	r[at] += led.Wide
end

-- As the wings fold after a landing their last finger is led round the hip.
local function fingerOut(s: TState, r: { number }, dt: number)
	local pose = s.Pose
	local g, at = pose.Turn, pose.Place
	local i, p = (BONE.Hips - 1) * 9, (BONE.Hips - 1) * 3
	local rate = 1 / (dt * 60)
	for wing, bone in FINGERS do
		local way = if wing == 1 then -1 else 1
		Pose.Wing(pose, r, wing)
		local j, q = (bone - 1) * 9, (bone - 1) * 3
		for index = 1, 9, 3 do
			local x, y, z = -FINGER[index] * way, FINGER[index + 1], FINGER[index + 2]
			local dx = at[q + 1] + g[j + 1] * x + g[j + 2] * y + g[j + 3] * z - at[p + 1]
			local dy = at[q + 2] + g[j + 4] * x + g[j + 5] * y + g[j + 6] * z - at[p + 2]
			local dz = at[q + 3] + g[j + 7] * x + g[j + 8] * y + g[j + 9] * z - at[p + 3]
			seen[index] = g[i + 1] * dx + g[i + 4] * dy + g[i + 7] * dz + HEADS[p + 1]
			seen[index + 1] = g[i + 2] * dx + g[i + 5] * dy + g[i + 8] * dz + HEADS[p + 2]
			seen[index + 2] = g[i + 3] * dx + g[i + 6] * dy + g[i + 9] * dz + HEADS[p + 3]
		end
		local led = s.Fingers[wing]
		local need = 0
		for frames = 0, 8, 2 do
			ahead(seen, led.Points, led.HasPoints, 3, rate, frames)
			for index = 1, 9, 3 do
				local y = moved[index + 1]
				local on = math.clamp((y + 6) / 0.6, 0, 1) * math.clamp((-1 - y) / 0.6, 0, 1)
				local tall, wide = between(y, RING_AT, RING_TALL), between(y, RING_AT, RING_WIDE)
				local n = math.abs(moved[index] / wide) ^ 2.4
					+ math.abs((moved[index + 2] - between(y, RING_AT, RING_Z)) / tall) ^ 2.4
				need = math.max(need, ledOff((1 - n ^ (1 / 2.4)) * math.min(wide, tall) - 0.05, 0.25) * on)
			end
		end
		table.move(seen, 1, 9, 1, led.Points)
		led.HasPoints = true
		local e = lead(led, math.min(need, 1), 0, 48, dt)
		local first = if wing == 1 then IX.Lup else IX.Rup
		r[first + 3] -= 6 * e
		r[first + 7] += 5 * e
	end
end

function Tidy.Run(s: TState, dt: number)
	if s.State == "land" and s.At < Tune.DROP then
		for _, led in s.Led do
			State.Forget(led)
		end
		for _, led in s.Fingers do
			State.Forget(led)
		end
		return
	end
	local r, pose = s.Row, s.Pose
	Pose.Trunk(pose, r)
	Pose.Tail(pose, r, 4)
	for index, foot in s.Feet do
		local led, o = s.Led[index], foot.At
		local isAir = r[o + 6] > 0.5
		local w = if isAir then 1 elseif foot.IsUp then smooth(11 * foot.Way) * smooth(8 * (1 - foot.Way)) else 0
		if w <= 0 then
			State.Drop(led)
			continue
		end
		local out, down = 0, 0
		if foot.IsHand then
			out, down = offChest(s, r, foot, led, isAir, dt)
		elseif s.State ~= "air" then
			out = offTail(s, r, foot, led, isAir, dt)
		end
		if out == 0 and down == 0 and not led.IsOn then continue end
		out, down = lead(led, out, down, 46, dt)
		local first = if isAir then o + 7 else o
		r[first] -= out * w
		r[first + 2] -= down * w
	end
	for index = 1, 2 do
		local foot = s.Feet[index]
		if r[foot.At + 6] < 0.5 then elbowUp(s, r, foot, s.Led[index], dt) end
	end
	local isFolding = s.LeftCount > 0 or s.Fingers[1].IsOn or s.Fingers[2].IsOn
	if isFolding and (s.State == "land" or s.State == "ground") then fingerOut(s, r, dt) end
end

return Tidy
