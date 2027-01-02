--!native
-- The tail's own springs, run on a row after everything else is laid on it: each length turns after the one before it, unhurried
-- and with no swing past where it is going, is left behind when the body heaves, and stops on the floor. What the row asks of t1
-- to t6 and s1 to s6 becomes what it does (clip_kit.py `tail_run`).
local Pose = require(script.Parent.Pose)
local Rest = require(script.Parent.Rest)

export type TTail = {
	HasBegun: boolean,
	-- Each length's pitch and turn over the body's way, and their speeds (radians).
	Up: { number },
	Side: { number },
	UpSpeed: { number },
	SideSpeed: { number },
	-- The body's height followed twice: how hard it heaves is read off how far this lags (its true second difference jumps with
	-- every uneven frame).
	Height: number,
	Climb: number,
}

local Tail = {}

local IX, BONE, HEADS = Pose.IX, Pose.BONE, Rest.HEADS
local Z, HIPS, T1, S1 = IX.z, IX.hips, IX.t1, IX.s1
local DRAG = 1 / 22
local FOLLOW = 50
local HEAVE_MOST = 260
-- A joint over the floor with its plates lying on it.
local THICK = { 1.3, 1.1, 0.95, 0.85, 0.75, 0.64 }
local HIPS_Z = HEADS[BONE.Hips * 3]
local ROOT_Y = HEADS[(BONE.Tail1 - 1) * 3 + 2] - HEADS[(BONE.Hips - 1) * 3 + 2]
local ROOT_Z = HEADS[BONE.Tail1 * 3] - HIPS_Z
-- The last length has no joint after it: where its blade is, from its own.
local TIP_Y, TIP_Z = -2.6, 0.1
local LENGTH, REST = table.create(6, 0), table.create(6, 0)
for index = 1, 6 do
	local p = (BONE.Tail1 + index - 2) * 3
	local y = if index < 6 then HEADS[p + 5] - HEADS[p + 2] else TIP_Y
	local z = if index < 6 then HEADS[p + 6] - HEADS[p + 3] else TIP_Z
	LENGTH[index], REST[index] = math.sqrt(y * y + z * z), math.atan2(z, -y)
end

function Tail.New(): TTail
	return {
		HasBegun = false,
		Up = table.create(6, 0),
		Side = table.create(6, 0),
		UpSpeed = table.create(6, 0),
		SideSpeed = table.create(6, 0),
		Height = 0,
		Climb = 0,
	}
end

-- `slope`: how far the floor rises ahead under the body, `behind`: under the tail itself (radians): it hangs over that floor. `heave`: studs of climb the row does not show.
function Tail.Run(
	tail: TTail,
	row: { number },
	dt: number,
	rate: number,
	damp: number,
	isFree: boolean,
	slope: number,
	behind: number,
	heave: number
)
	local up, side, upSpeed, sideSpeed = tail.Up, tail.Side, tail.UpSpeed, tail.SideSpeed
	local hips = math.rad(row[HIPS]) - behind
	local z = row[Z]
	if slope ~= 0 then
		z -= HEADS[(BONE.Hips - 1) * 3 + 2] * math.tan(slope)
	end
	if not tail.HasBegun then
		tail.HasBegun = true
		local a, b = -hips, 0
		for index = 1, 6 do
			a += math.rad(row[T1 + index - 1])
			b += math.rad(row[S1 + index - 1])
			up[index], side[index], upSpeed[index], sideSpeed[index] = a, b, 0, 0
		end
		tail.Height, tail.Climb = z + heave, 0
		return
	end

	local sub = math.max(1, math.ceil(dt * 240 - 0.01))
	local h = dt / sub
	local rootZ = z + HIPS_Z + ROOT_Y * math.sin(hips) + ROOT_Z * math.cos(hips)
	for _ = 1, sub do
		local pull =
			math.clamp(FOLLOW * FOLLOW * (z + heave - tail.Height) - 2 * FOLLOW * tail.Climb, -HEAVE_MOST, HEAVE_MOST)
		tail.Climb += pull * h
		tail.Height += tail.Climb * h
		local want, turned, at = -hips, 0, rootZ
		for index = 1, 6 do
			local w = rate * (1 + 0.05 * (index - 1))
			local way = up[index]
			local speed = upSpeed[index]
			speed += (w * w * (want + math.rad(row[T1 + index - 1]) - way) - 2 * damp * w * speed - pull * DRAG * (0.45 + 0.15 * index) * math.cos(
				way + REST[index]
			)) * h
			way += speed * h
			local turn = side[index]
			local turning = sideSpeed[index]
			turning += (w * w * (turned + math.rad(row[S1 + index - 1]) - turn) - 2 * damp * w * turning) * h
			turn += turning * h
			local rise = LENGTH[index] * math.sin(way + REST[index])
			if not isFree and rise < THICK[index] - at then
				rise = math.clamp(THICK[index] - at, -LENGTH[index], LENGTH[index])
				way = math.asin(rise / LENGTH[index]) - REST[index]
				speed = math.max(speed, -0.18 * speed)
			end
			up[index], upSpeed[index], side[index], sideSpeed[index] = way, speed, turn, turning
			at += rise
			want, turned = way, turn
		end
	end

	local before, aside = -hips, 0
	for index = 1, 6 do
		row[T1 + index - 1], row[S1 + index - 1] = math.deg(up[index] - before), math.deg(side[index] - aside)
		before, aside = up[index], side[index]
	end
end

return Tail
