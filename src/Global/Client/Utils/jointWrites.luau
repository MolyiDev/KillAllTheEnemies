-- A joint's C0 written only when it has moved: a C0 or C1 write solves again the whole assembly the joint is in, a held
-- Tool's model and the body holding it together (4.7 us on a dressed body, performance/18), while a hold or a rattle
-- at rest works out the same pose every frame. A joint written here is written only here: the value kept is the last
-- one written, never read back off the joint (a property holds fewer digits).
local jointWrites = {}

-- Studs and radians a pose may drift unwritten: worked out from moving arms, a still pose comes out a few float digits
-- apart frame to frame.
local TOLERANCE = 1e-4

local written: { [JointInstance]: CFrame } = setmetatable({}, { __mode = "k" }) :: any

-- Writes `value` to `joint`'s C0 unless it is already there.
function jointWrites.C0(joint: JointInstance, value: CFrame)
	local was = written[joint]
	if was and was:FuzzyEq(value, TOLERANCE) then return end
	written[joint] = value
	joint.C0 = value
end

-- Holds a Tool's handle at `handle` through its grip Weld into an arm at `arm`, both in one space (the world's, or the
-- torso's).
function jointWrites.Grip(grip: Weld, arm: CFrame, handle: CFrame)
	jointWrites.C0(grip, arm:Inverse() * handle * grip.C1)
end

return jointWrites
