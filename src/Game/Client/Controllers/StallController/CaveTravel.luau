-- The upright travel of GOOBER's cave clips, and his drill's spin and heat (written by
-- Assets/models/TraderRobot/anim/cave/travel.py: change it there).
-- ArriveY(t, h): studs over his hover place at t seconds into CaveArrive, h the rock's underside over his stall's floor.
-- LeaveY(t): the same into CaveLeave (0 to -26). Added to his Heart's frame; the clips' own bobs are in their poses.
-- Spin and Heat: 0 to 1 (full speed: the Bit +620 degrees a second, the Cutter -290, about the Thruster's upright line).
local HOVER, POINT, TOP = 3, 1.95, 20.05
local CLEAR, BRAKE, STOP = 2.2, 2.6, 2.95
local OUT_SPEED = 26

-- Time, value, its speed there.
local GRIND = {
	{ 0, -1.6, 2.5 },
	{ 0.42, -0.5, 3.5 },
	{ 0.5, 0, 11 },
	{ 0.62, 1.15, 5 },
	{ 1.1, 4.1, 7.5 },
	{ 1.48, 9, 13 },
	{ 1.66, 10.7, 7 },
	{ 1.85, 13.2, 19 },
	{ 2.2, 22, 26 },
}
local SINK = {
	{ 2.3, 0, 0 },
	{ 2.5, 1.05, 8 },
	{ 2.64, 1.6, 2.2 },
	{ 3, 2.9, 5 },
	{ 3.4, 6, 10.5 },
	{ 3.8, 11.2, 14.4 },
	{ 4.6, 23.05, 14.9 },
	{ 4.8, 26, 14.8 },
}
local SPIN = {
	CaveArrive = { { 0, 0.85, 0 }, { 0.5, 1, 0 }, { 2.2, 1, 0 }, { 2.95, 0.5, -0.6 }, { 4.3, 0, 0 } },
	CaveLeave = { { 1.45, 0, 0 }, { 2.3, 1, 0 }, { 2.5, 1, 0 }, { 2.66, 0.72, 0 }, { 3.1, 1, 0 } },
}
local HEAT = {
	CaveArrive = { { 0, 0.6, 0.6 }, { 0.7, 1, 0 }, { 2.2, 1, 0 }, { 2.95, 0.62, -0.55 }, { 5.2, 0, 0 } },
	CaveLeave = { { 2.5, 0, 0 }, { 3.2, 0.9, 0.5 }, { 3.6, 1, 0 } },
}

local function curve(keys: { { number } }, t: number): number
	if t <= keys[1][1] then return keys[1][2] end
	for index = 2, #keys do
		local to = keys[index]
		if t < to[1] then
			local from = keys[index - 1]
			local h = to[1] - from[1]
			local u = (t - from[1]) / h
			local v = 1 - u
			return (1 + 2 * u) * v * v * from[2]
				+ u * v * v * h * from[3]
				+ u * u * (3 - 2 * u) * to[2]
				- u * u * v * h * to[3]
		end
	end
	return keys[#keys][2]
end

local Travel = {}

function Travel.ArriveY(t: number, h: number): number
	if t < CLEAR then return h - HOVER + POINT - curve(GRIND, t) end
	if t >= STOP then return 0 end
	local fall, brake = BRAKE - CLEAR, STOP - BRAKE
	local drop = h - HOVER - TOP
	local pull = (drop - OUT_SPEED * (fall + brake / 2)) / (fall * fall / 2 + fall * brake / 2)
	if t < BRAKE then
		local u = t - CLEAR
		return drop - OUT_SPEED * u - pull * u * u / 2
	end
	return (OUT_SPEED + pull * fall) * (STOP - t) ^ 2 / (2 * brake)
end

function Travel.LeaveY(t: number): number
	return -curve(SINK, t)
end

function Travel.Spin(clip: string, t: number): number
	return curve(SPIN[clip], t)
end

function Travel.Heat(clip: string, t: number): number
	return curve(HEAT[clip], t)
end

return Travel
