-- Every timer the UI shows (a reset, an offer ending, a refill): the two largest units that apply, in capitals as all
-- of the UI's words are ("20D 20H", "8H 20M", "5M 12S", "42S"). One formatter, so no two screens write a time apart.

local function pair(major: number, majorUnit: string, minor: number, minorUnit: string): string
	if minor == 0 then return `{major}{majorUnit}` end

	return `{major}{majorUnit} {minor}{minorUnit}`
end

return function(seconds: number): string
	-- Whole seconds rounded up, so the timer never reads 0s while time is left, and never prints "42.3s".
	seconds = math.max(0, math.ceil(seconds))

	if seconds < 60 then return `{seconds}S` end
	if seconds < 3600 then return pair(seconds // 60, "M", seconds % 60, "S") end
	if seconds < 86400 then return pair(seconds // 3600, "H", seconds % 3600 // 60, "M") end

	return pair(seconds // 86400, "D", seconds % 86400 // 3600, "H")
end
