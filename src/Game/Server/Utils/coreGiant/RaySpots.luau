-- Where The Core's hand may stand with its prism on platforms: in the lava between them, clear of every one by the platforms' own edges.
-- Looked for all over the band between him and the far platforms, never along one ring at a few turns: the clear places are a few
-- degrees wide and lie elsewhere on every layout and at every level of the flood.
local Types = require(script.Parent.Types)

local RaySpots = {}

local Tune = table.freeze({
	-- How far out from him, and the steps the band is looked over in: studs out, degrees round.
	NEAREST = 20,
	FARTHEST = 32,
	OUT_STEP = 2,
	TURN_STEP = 3,
	-- Lava each way it wants, the prism's 3 and a player's body; and what it makes do with where there is no such place.
	CLEAR = 4,
	LEAST = 3,
	-- Two of them are this far apart: a step aside is no other answer to anybody.
	APART = 6,
})

local FLAT = vector.create(1, 0, 1)

local spots: { vector } = {}
-- The set and the middle they were found for.
local foundOf: { Types.TPlatform }? = nil
local foundAt = vector.zero

-- Studs of lava between `at` and the nearest edge of a platform.
local function clearOf(platforms: { Types.TPlatform }, at: vector): number
	local least = math.huge
	for _, platform in platforms do
		local frame, half = platform.Frame, platform.Size / 2
		local right, look = frame.RightVector, frame.LookVector
		local x, z = at.x - frame.X, at.z - frame.Z
		local aside = math.max(math.abs(x * right.X + z * right.Z) - half.X, 0)
		local along = math.max(math.abs(x * look.X + z * look.Z) - half.Z, 0)
		least = math.min(least, math.sqrt(aside * aside + along * along))
	end

	return least
end

-- All of them round `root`, the clearest first; none only where the platforms leave no lava LEAST clear.
function RaySpots.Of(platforms: { Types.TPlatform }, root: vector): { vector }
	if platforms == foundOf and root == foundAt then return spots end
	foundOf, foundAt = platforms, root
	local found: { { At: vector, Clear: number } } = {}
	for out = Tune.NEAREST, Tune.FARTHEST, Tune.OUT_STEP do
		for degrees = 0, 360 - Tune.TURN_STEP, Tune.TURN_STEP do
			local yaw = math.rad(degrees)
			local at = root + vector.create(math.sin(yaw), 0, math.cos(yaw)) * out
			local clear = clearOf(platforms, at)
			if clear >= Tune.LEAST then table.insert(found, { At = at, Clear = clear }) end
		end
	end
	table.sort(found, function(a, b)
		return a.Clear > b.Clear
	end)
	spots = {}
	for _, one in found do
		if one.Clear < Tune.CLEAR and #spots > 0 then break end
		local isNew = true
		for _, spot in spots do
			isNew = isNew and vector.magnitude((spot - one.At) * FLAT) >= Tune.APART
		end
		if isNew then table.insert(spots, one.At) end
	end

	return spots
end

return RaySpots
