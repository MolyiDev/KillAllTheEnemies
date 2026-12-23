-- One frame of a damped spring toward `target` (a number, Vector2 or Vector3), `omega` its stiffness in radians a second,
-- `damping` its ratio: the value and its speed. Stepped by hand once a frame, a stiff spring gains speed on every slow
-- frame instead of losing it (a 22 at 24 fps threw a crown out of the world), so a long frame is cut into steps it can
-- take; at 60 fps one under 30 is still the single step it was tuned with.
local STEPS_PER_RADIAN = 2

return function(value: any, velocity: any, target: any, omega: number, damping: number, dt: number): (any, any)
	local steps = math.max(math.ceil(dt * omega * STEPS_PER_RADIAN), 1)
	local h = dt / steps
	local pull, drag = omega * omega, 2 * damping * omega
	for _ = 1, steps do
		velocity += ((target - value) * pull - velocity * drag) * h
		value += velocity * h
	end

	return value, velocity
end
