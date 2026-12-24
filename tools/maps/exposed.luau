-- From how many of 16 sides the crowd comes at a player on the rocks of a built map (stands.luau's Sides), and from how many
-- it strikes them (Ways: 12 on open floor, a wall behind 9, a corner 5). By a wall it is half (the user,
-- 2026-12-23: "close to a wall makes less enemies can target you").
--
--   lune run tools/maps/exposed.luau "$PWD" <map.rbxm> <spawn x> <spawn z>
local process = require("@lune/process")
local H = require("../lune/harness")(process.args[1])
local map = require("./floors").Read(process.args[2])
local found = require("./stands")(H, map, tonumber(process.args[3]) :: number, tonumber(process.args[4]) :: number, 0.9)
local sides, ways, floor = {}, {}, {}
for count = 0, 16 do
	sides[count], ways[count], floor[count] = 0, 0, 0
end
for _, spot in found.Spots do
	if spot.IsFloor then
		floor[spot.Ways] += 1
	else
		sides[spot.Sides] += 1
		ways[spot.Ways] += 1
	end
end
local function tell(name: string, tally: { [number]: number })
	local all = 0
	for ways = 0, 16 do
		all += tally[ways]
	end
	local text = ""
	for ways = 0, 16 do
		text ..= string.format("%6.1f", tally[ways] / math.max(all, 1) * 100)
	end
	print(string.format("%-10s %6d spots |%s", name, all, text))
end
print("% of the spots, by how many of 16:             0 .. 16")
tell("floor ways", floor)
tell("rock ways", ways)
tell("rock sides", sides)
