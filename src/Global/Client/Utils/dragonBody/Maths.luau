--!native
-- The curves and small numbers the dragon's body moves on.
local Maths = {}

export type TCurve = {
	At: { number },
	Value: { number },
	Slope: { number },
	Count: number,
}

function Maths.Smooth(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * (3 - 2 * u)
end

function Maths.Smoother(u: number): number
	u = math.clamp(u, 0, 1)
	return u * u * u * (10 - 15 * u + 6 * u * u)
end

function Maths.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- 0 well under, `z` well over, round in between: a push that has no corner.
function Maths.Softly(z: number): number
	return math.log(1 + math.exp(math.clamp(z, -30, 30)))
end

-- Through its keys and never past them: { at, value } or { at, value, slope }. A key's slope is 0 where the curve turns and
-- its neighbours' harmonic mean elsewhere, unless it is given.
function Maths.Curve(keys: { { number } }): TCurve
	local count = #keys
	local at, value, slope = table.create(count), table.create(count), table.create(count)
	for index, key in keys do
		at[index] = key[1]
		value[index] = key[2]
	end
	for index, key in keys do
		local own = key[3]
		if own then
			slope[index] = own
			continue
		end
		slope[index] = 0
		if index == 1 or index == count then continue end
		local before, after = at[index] - at[index - 1], at[index + 1] - at[index]
		local a, b = (value[index] - value[index - 1]) / before, (value[index + 1] - value[index]) / after
		if a * b > 0 then
			slope[index] = 3 * (before + after) / ((2 * after + before) / a + (after + 2 * before) / b)
		end
	end

	return { At = at, Value = value, Slope = slope, Count = count }
end

function Maths.Along(curve: TCurve, x: number): number
	local at, value, slope = curve.At, curve.Value, curve.Slope
	local count = curve.Count
	x = math.clamp(x, at[1], at[count])
	local index = 1
	while index < count - 1 and x >= at[index + 1] do
		index += 1
	end
	local h = at[index + 1] - at[index]
	local u = (x - at[index]) / h
	local u2 = u * u
	local u3 = u2 * u

	return (2 * u3 - 3 * u2 + 1) * value[index]
		+ (u3 - 2 * u2 + u) * slope[index] * h
		+ (3 * u2 - 2 * u3) * value[index + 1]
		+ (u3 - u2) * slope[index + 1] * h
end

-- Straight lines between (at, value), held at both ends.
function Maths.Between(x: number, at: { number }, value: { number }): number
	local count = #at
	if x <= at[1] then return value[1] end
	if x >= at[count] then return value[count] end
	local index = 1
	while x >= at[index + 1] do
		index += 1
	end

	return value[index] + (value[index + 1] - value[index]) * ((x - at[index]) / (at[index + 1] - at[index]))
end

return Maths
