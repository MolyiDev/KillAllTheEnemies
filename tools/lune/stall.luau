-- The trader robot's stall in numbers (StallCore): that no spot is in reach of two counters' goods, that a map's own Stall
-- keeps that too, and what the potion table may hold. Run after moving a piece or changing REACH, PADS or a recipe:
--   lune run tools/lune/stall.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local H = require("./harness")(process.args[1])
local StallCore = H.require("ReplicatedStorage/Shared/Core/StallCore")
local CFrame, Vector3 = (roblox :: any).CFrame, (roblox :: any).Vector3
local NAMES = {}
for name, stand in StallCore.EStands do
	NAMES[stand] = name
end

local function check(where: string, pieces)
	for one = 1, #StallCore.PADS do
		for other = one + 1, #StallCore.PADS do
			local least = math.huge
			for pad = 1, StallCore.PADS[one] do
				local a = StallCore.GoodAt(pieces, one, pad)
				for near = 1, StallCore.PADS[other] do
					local b = StallCore.GoodAt(pieces, other, near)
					least = math.min(least, ((a - b) * Vector3.new(1, 0, 1)).Magnitude)
				end
			end
			local isClear = least > 2 * StallCore.Tune.REACH
			print(
				string.format(
					"%-10s %s - %s: %.1f studs%s",
					where,
					NAMES[one],
					NAMES[other],
					least,
					if isClear then "" else "  <<< one spot reaches both"
				)
			)
			assert(isClear, "two counters share a spot")
		end
	end
end

-- Lune's CFrame.lookAt faces backwards, so the default layout's turned stands are checked by the map's own numbers.
for _, file in fs.readDir("tools/maps/dress") do
	local map = string.match(file, "^(.+)%.stall%.json$")
	if not map then continue end
	local placed = serde.decode("json", fs.readFile(`tools/maps/dress/{file}`)).pieces
	local pieces = {}
	for index, name in StallCore.PIECES do
		local at = assert(placed[name], `{map} places no {name}`)
		pieces[index] = CFrame.new(at.at[1], at.at[2], at.at[3]) * CFrame.Angles(0, math.rad(at.yaw), 0)
	end
	check(map, pieces)
end
for index, pool in StallCore.POTION_POOLS do
	local names = {}
	for _, potion in pool do
		table.insert(names, potion.Name)
	end
	print(`table {index}: {table.concat(names, ", ")}`)
end
