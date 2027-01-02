-- The holder's keys as they are written (Mirror, for giantHandsMotion): a key with no speed of its own is passed at the pace of its neighbours,
-- or turned on where the way goes back, never past it; so nothing stops at a key that is not a blow.
local function eased(channel: { { number } }): { { number } }
	local own = {}
	for index, key in channel do
		local before, after = channel[index - 1], channel[index + 1]
		local speed = key[3]
		if not speed and before and after then
			local came = (key[2] - before[2]) / (key[1] - before[1])
			local goes = (after[2] - key[2]) / (after[1] - key[1])
			local most = 3 * math.min(math.abs(came), math.abs(goes))
			speed = if came * goes <= 0 then 0 else math.clamp((came + goes) / 2, -most, most)
		end
		own[index] = { key[1], key[2], speed or 0, key[4] or speed or 0 }
	end
	return own
end

local function flow(part: any): any
	if part[1] then return eased(part) end
	local own = {}
	for name, channel in part do
		own[name] = flow(channel)
	end
	return own
end

return flow
