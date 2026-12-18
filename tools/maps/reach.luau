-- Prints every spot of a built map a player can stand on out of every enemy's reach (tools/maps/stands.luau): none, or
-- the map does not ship. build.luau closes them as it builds, so one here is one it could not close.
--
--   lune run tools/maps/reach.luau "$PWD" <map.rbxm> <spawn x> <spawn z> [<spots.txt>]
--
-- `spots.txt` gets the awkward spots (off the enemies' own floor), for tools/maps/crowd.luau to stand a player on.
local fs = require("@lune/fs")
local process = require("@lune/process")
local H = require("../lune/harness")(process.args[1])
local found = require("./stands")(
	H,
	require("./floors").Read(process.args[2]),
	tonumber(process.args[3]) :: number,
	tonumber(process.args[4]) :: number,
	0.9
)
print(
	string.format(
		"a blow reaches %.1f studs out and %.1f up; %d spots a player can stand on, %d of them out of every blow's reach",
		found.Arm,
		found.Head,
		found.Total,
		#found.Safe
	)
)
-- Neighbours told as one place.
local function places(spots: { any }): { any }
	local out = {}
	table.sort(spots, function(a, b)
		return if a[1] == b[1] then a[3] < b[3] else a[1] < b[1]
	end)
	for _, spot in spots do
		local into
		for _, place in out do
			if
				math.abs(place[1] - spot[1]) < 6
				and math.abs(place[3] - spot[3]) < 6
				and math.abs(place[2] - spot[2]) < 4
			then
				into = place
				break
			end
		end
		if into then
			into.Count += 1
		else
			spot.Count = 1
			table.insert(out, spot)
		end
	end
	return out
end
for order, place in places(found.Safe) do
	if order > 40 then break end
	print(
		string.format("  SAFE %.1f, %.1f, %.1f (%d studs) on %s", place[1], place[2], place[3], place.Count, place[4])
	)
end
local odd = places(found.Awkward)
print(#odd .. " awkward places (off the enemies' own floor, within a blow)")
if process.args[5] then
	local rows = {}
	for _, place in odd do
		table.insert(rows, string.format("%.1f %.2f %.1f %s", place[1], place[2], place[3], place[4]))
	end
	fs.writeFile(process.args[5], table.concat(rows, "\n"))
end
