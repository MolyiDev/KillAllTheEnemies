-- The punch out of the camera's field of view, and the widenings held through a move (a leap, a charge, an axe
-- growing), for whatever writes FieldOfView in a place (the match's TweensController, the lobby's range) to add on: a
-- leaf, so an effect widens it without knowing which place it is in.
-- State shared across modules: require it by the running PlayerScripts path from every side.
local fovPunch = {}

local degrees = 0
-- Seconds the punch eases back over, set per punch by the caller.
local returnSeconds = 0.18
-- What each holder holds the view out by: where it is drawn now, where it is going, and how fast (a time constant).
type THold = { Degrees: number, Target: number, Seconds: number }
local holds: { [string]: THold } = {}

-- Punches the view out by `punchDegrees` (in, below 0), easing back over `seconds`. The larger of the running punch and
-- the new one wins rather than their sum: two hits a frame apart must not stack into a lurch.
function fovPunch.Punch(punchDegrees: number, seconds: number)
	if punchDegrees == 0 then return end
	if math.abs(punchDegrees) > math.abs(degrees) then degrees = punchDegrees end
	if seconds > 0 then returnSeconds = seconds end
end

-- Holds the view out by `holdDegrees` for `key` (an ability's name), easing there from where it is drawn with a time
-- constant of `seconds`: a widening that grows through a move and is let go (0) as it ends. Each holder is its own;
-- they add up.
function fovPunch.Hold(key: string, holdDegrees: number, seconds: number)
	local hold = holds[key]
	if not hold then
		if holdDegrees == 0 then return end
		hold = { Degrees = 0, Target = 0, Seconds = seconds }
		holds[key] = hold
	end
	hold.Target = holdDegrees
	hold.Seconds = math.max(seconds, 1e-3)
end

-- Eases the punch back and the holds toward their targets by `dt`, and returns them, in degrees: called once a frame
-- by the place's one writer.
function fovPunch.Step(dt: number): number
	-- Snapped to zero at the tail rather than left creeping toward it, so an ordinary frame skips it.
	if degrees ~= 0 then
		degrees -= degrees * math.clamp(dt / returnSeconds, 0, 1)
		if math.abs(degrees) < 0.01 then degrees = 0 end
	end

	local held = 0
	for key, hold in holds do
		hold.Degrees += (hold.Target - hold.Degrees) * math.clamp(dt / hold.Seconds, 0, 1)
		if hold.Target == 0 and math.abs(hold.Degrees) < 0.01 then
			holds[key] = nil
			continue
		end
		held += hold.Degrees
	end

	return degrees + held
end

return fovPunch
