-- Keyed motion for a show's moves: keys of named values (numbers, Vector2s, Vector3s) at times, passed through on a
-- cubic, each key's speed the mean of its two sides' (axeMotion's keys are joined the same way), flat at the first
-- and the last key. Eased key to key, a body stops on every key: that reads as robotic.
local Keys = {}

export type TKey = { [string]: any }

-- Keys from a list of (At, values) where each key need only name what changes: the rest is carried from the key
-- before it. The first key names everything.
function Keys.Build(list: { TKey }): { TKey }
	local built = table.create(#list)
	for index, key in list do
		local full = if index > 1 then table.clone(built[index - 1]) else {}
		for name, value in key do
			full[name] = value
		end
		built[index] = full
	end
	return built
end

-- Every value of `keys` at time `t` (held before the first key and after the last), written into `into` (a table the
-- caller keeps, so a frame makes none).
function Keys.Sample(keys: { TKey }, t: number, into: TKey): TKey
	local count = #keys
	local held = if t <= keys[1].At then keys[1] elseif t >= keys[count].At then keys[count] else nil
	if held then
		for name, value in held do
			into[name] = value
		end
		return into
	end
	local index = 1
	while keys[index + 1].At <= t do
		index += 1
	end

	local a, b = keys[index], keys[index + 1]
	local before, after = keys[index - 1], keys[index + 2]
	local span = b.At - a.At
	local u = (t - a.At) / span
	local u2, u3 = u * u, u * u * u
	local h00, h10, h01, h11 = 2 * u3 - 3 * u2 + 1, u3 - 2 * u2 + u, -2 * u3 + 3 * u2, u3 - u2
	local out = into
	out.At = t
	for name, from in a do
		if name == "At" then continue end
		local to = b[name]
		local zero = from * 0
		local m0 = if before then (to - before[name]) / (b.At - before.At) else zero
		local m1 = if after then (after[name] - from) / (after.At - a.At) else zero
		out[name] = from * h00 + m0 * (span * h10) + to * h01 + m1 * (span * h11)
	end

	return out
end

return Keys
