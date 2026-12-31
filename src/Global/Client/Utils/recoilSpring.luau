-- What a shot's kick is made of, for the gun in the hands (viewMotion) and the player's own view (viewPunch) alike.
local recoilSpring = {}

-- Each shot is thrown another way: steps of the golden ratio never come round to a pattern.
local STEP = 0.618034

-- One frame of an underdamped spring toward `goal` (numbers or Vector3s), exactly: right at any frame time, a long one
-- included. Its place and its speed.
function recoilSpring.Settle(at: any, speed: any, goal: any, rate: number, damping: number, dt: number): (any, any)
	local swing = rate * math.sqrt(1 - damping * damping)
	local decay = math.exp(-damping * rate * dt)
	local cos, sin = math.cos(swing * dt), math.sin(swing * dt) / swing
	local offset, pull = at - goal, damping * rate
	return goal + (offset * cos + (speed + offset * pull) * sin) * decay,
		(speed * cos - (speed * pull + offset * (rate * rate)) * sin) * decay
end

-- The speed that carries a resting spring out to a peak of 1.
function recoilSpring.SpeedFor(rate: number, damping: number): number
	local ring = math.sqrt(1 - damping * damping)
	return rate * math.exp(damping / ring * math.atan2(ring, damping))
end

-- Which side shot number `shot` is thrown to, -1 to 1: never under half, or every few shots one lands with no roll at all.
function recoilSpring.Side(shot: number): number
	local way = (shot * STEP % 1) * 2 - 1
	return (if way < 0 then -1 else 1) * (0.5 + math.abs(way) / 2)
end

-- A second number a shot, -1 to 1, that never goes along with its Side.
function recoilSpring.Stray(shot: number): number
	return (shot * STEP * STEP % 1) * 2 - 1
end

return recoilSpring
