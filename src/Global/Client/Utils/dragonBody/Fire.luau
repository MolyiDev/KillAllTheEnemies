--!native
-- One breath: drawn in, blown for as long as it is held (at least LEAST seconds), let go. All it does to the body is read off
-- three numbers (Pull, Blow, Push), each a moment later down the neck.
local Maths = require(script.Parent.Maths)

local along, curve = Maths.Along, Maths.Curve

export type TFire = {
	-- Seconds into the breath (99: none), and when it was let go of.
	Age: number,
	Off: number?,
}

local Fire = {
	-- The flame starts this long after it begins to draw it in.
	ON = 0.58,
}

local LEAST = 0.45
-- Let go of, it is this long until nothing of it is left.
local DYING = 1
local IDLE = 99
local IN = curve({ { 0, 0 }, { 0.5, 1 }, { 0.55, 1 }, { 0.64, -0.12 }, { 0.88, 0 }, { 9, 0 } })
-- In flight it is thrown on, not let go.
local IN_AIR = curve({ { 0, 0 }, { 0.45, 1 }, { 0.57, 0.15 }, { 0.68, -0.12 }, { 0.9, 0 }, { 9, 0 } })
local UP = curve({ { 0, 0 }, { 0.51, 0 }, { 0.65, 1.05 }, { 0.84, 1 }, { 3, 0.88 }, { 9, 0.84 } })
local LET = curve({ { 0, 1 }, { 0.14, 1.1 }, { 0.72, 0 }, { 9, 0 } })
local BACK = curve({ { 0, 0 }, { 0.58, 0 }, { 0.74, 0.7 }, { 2.6, 1 }, { 9, 1 } })
local BACK_LET = curve({ { 0, 1 }, { 0.14, -0.18 }, { 0.5, 0 }, { 9, 0 } })

function Fire.New(): TFire
	return { Age = IDLE, Off = nil }
end

function Fire.Step(fire: TFire, dt: number, isHeld: boolean)
	fire.Age += dt
	local off = fire.Off
	if isHeld and (off and fire.Age > off + 0.74 or fire.Age > 90) then
		fire.Age, fire.Off = 0, nil
	end
	if not isHeld and not fire.Off and fire.Age < 90 then fire.Off = math.max(fire.Age, Fire.ON + LEAST) end
	off = fire.Off
	if off and fire.Age > off + DYING then
		fire.Age, fire.Off = IDLE, 0
	end
end

function Fire.Pull(fire: TFire, late: number, isAir: boolean): number
	local t = fire.Age - late
	return if t > 0 and t < 9 then along(if isAir then IN_AIR else IN, t) else 0
end

function Fire.Blow(fire: TFire, late: number): number
	local t = fire.Age - late
	if t <= 0 or t > 90 then return 0 end
	local off = fire.Off
	if not off or t < off then return along(UP, math.min(t, 8)) end
	return along(UP, math.min(off, 8)) * along(LET, t - off)
end

function Fire.Push(fire: TFire): number
	local t = fire.Age
	if t <= 0 or t > 90 then return 0 end
	local off = fire.Off
	if not off or t < off then return along(BACK, math.min(t, 8)) end
	return along(BACK, math.min(off, 8)) * along(BACK_LET, t - off)
end

function Fire.IsBusy(fire: TFire): boolean
	local off = fire.Off
	return fire.Age < 90 and (not off or fire.Age < off + 0.6)
end

-- Seconds until nothing of it is left, let go of `late` seconds from now. `drawnIn`: until it draws a breath it has not begun (0
-- or less: none is to come).
function Fire.QuietIn(fire: TFire, late: number, drawnIn: number): number
	if drawnIn > 0 then return math.max(late, drawnIn + Fire.ON + LEAST) + DYING end
	local age = fire.Age
	if age >= 90 then return 0 end
	return (fire.Off or math.max(age + late, Fire.ON + LEAST)) + DYING - age
end

-- 0 to 1: how far the flame is lit.
function Fire.Burning(fire: TFire): number
	if fire.Age >= 90 then return 0 end
	local off = fire.Off
	return Maths.Smooth((fire.Age - Fire.ON) / 0.1) * (1 - (if off then Maths.Smooth((fire.Age - off) / 0.15) else 0))
end

return Fire
