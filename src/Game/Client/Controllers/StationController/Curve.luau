-- Curves through keys, for the scenes acted by hand (Photo's moment, Escape's pod). Every key is passed at the slope
-- between its neighbours, so nothing stops at one (a pause is two keys alike); level before the first and after the last.
local Curve = {}

-- { seconds, value, ... } in order of time.
export type TKeys = { { any } }

-- The curve at `t` as the four keys it is made of (their places in `keys`) and the share each has in it: for keys whose
-- values are worked out as they are needed, or are lists of channels. At is this for plain values.
function Curve.Shares(keys: TKeys, t: number): (number, number, number, number, number, number, number, number)
	local count = #keys
	if t <= keys[1][1] then return 1, 1, 1, 1, 0, 1, 0, 0 end
	if t >= keys[count][1] then return count, count, count, count, 0, 1, 0, 0 end

	local i = 1
	while keys[i + 1][1] < t do
		i += 1
	end
	local before, after = math.max(i - 1, 1), math.min(i + 2, count)
	local from, to = keys[i][1], keys[i + 1][1]
	local long = to - from
	local s = (t - from) / long
	local s2, s3 = s * s, s * s * s
	-- The slopes the two keys are left and reached at (none at the ends of the list).
	local leave = if before < i then (s3 - 2 * s2 + s) * long / (to - keys[before][1]) else 0
	local reach = if after > i + 1 then (s3 - s2) * long / (keys[after][1] - from) else 0
	local share = 3 * s2 - 2 * s3
	return before, i, i + 1, after, -leave, 1 - share - reach, share + leave, reach
end

-- The curve through numbers or Vector3s at `t`.
function Curve.At(keys: TKeys, t: number): any
	local a, b, c, d, wa, wb, wc, wd = Curve.Shares(keys, t)
	return keys[a][2] * wa + keys[b][2] * wb + keys[c][2] * wc + keys[d][2] * wd
end

-- `share` (held to 0 to 1) eased in and out: the scenes' one ease.
function Curve.Ease(share: number): number
	share = math.clamp(share, 0, 1)
	return share * share * (3 - 2 * share)
end

-- How far `t` is from `from` to `to`, held to 0 to 1.
function Curve.Span(t: number, from: number, to: number): number
	return math.clamp((t - from) / (to - from), 0, 1)
end

return Curve
