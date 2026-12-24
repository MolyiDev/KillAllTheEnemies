-- Where the giant drill and the Gem Drill fit under a map's rock roof: the server's own roofSites over the map itself, baked by the
-- game's own ArenaCore (roofsites.sh). Prints how many of the grid's spots fit, by area, those the map's held floor leaves, and
-- how far apart three sites of a run would stand.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

return function(_Context)
	ReplicatedStorage:WaitForChild("Arena").Parent = workspace
	local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
	local mapRoom = require(ServerScriptService.Server.Utils.mapRoom)
	local roofSites = require(ServerScriptService.Server.Utils.roofSites)
	local mega = require(ReplicatedStorage.Shared.Utils.megaDrillTune)
	local gem = require(ReplicatedStorage.Shared.Utils.drillTune)
	ArenaCore.Bake(function() end, false)
	local nav = ArenaCore.Nav
	print(`grid: {nav and nav.NodeCount} nodes`)

	local function spec(
		scale: number,
		flat: number,
		roof: number,
		mouth: number,
		corner: number,
		shaft: number,
		keepsOff: boolean
	)
		return {
			Body = 3.4 * scale,
			BodyTall = 7.6 * scale,
			FootOut = 4.066 * scale,
			Foot = 1.05 * scale,
			FootTall = 3 * scale,
			Flat = flat,
			Roof = roof,
			Mouth = mouth,
			Corner = corner,
			Shaft = shaft,
			KeepsOff = keepsOff,
		}
	end
	-- As both Kinds/Drill's SITE.
	local list = {
		{ "giant", spec(mega.SCALE, 11, mega.ROOF_LEAST, 12.6, 19.9, mega.SHAFT, false) },
		{ "Gem Drill", spec(gem.SCALE, 5, 16 * gem.SCALE, 5.6, 7.8, gem.SHAFT, true) },
	}
	-- The rest's floor, held all run (arenaMap: the pods' and the stall's).
	mapRoom.Hold("PlacePods", vector.create(-37, 2.4, 65), 33)
	mapRoom.Hold("StallGround", vector.create(-37, 2.4, 30), 26)
	for _, case in list do
		local scan = roofSites.NewScan(case[2])
		local from, frames = os.clock(), 0
		while not roofSites.Scan(scan, 160) do
			frames += 1
		end
		local seconds = os.clock() - from
		local areas, left = {}, 0
		for _, at in scan.Spots do
			if not mapRoom.IsFree(at, case[2].FootOut + case[2].Foot, nil, "PlaceUpgrade") then continue end
			left += 1
			local key =
				`({math.round(at.x / 24) * 24}, {math.round(at.z / 24) * 24}) floor {math.round(at.y * 10) / 10}`
			areas[key] = (areas[key] or 0) + 1
		end
		print(
			`{case[1]}: {#scan.Spots} spots fit, {left} on floor nothing holds; {frames} frames of 160 nodes, {string.format(
				"%.2f",
				seconds * 1000 / math.max(frames, 1)
			)} ms each here`
		)
		local rows = {}
		for key, count in areas do
			table.insert(rows, `{key} x{count}`)
		end
		table.sort(rows)
		print("  " .. table.concat(rows, "   "))
		if case[1] ~= "giant" then continue end
		for _, at in scan.Spots do
			if mapRoom.IsFree(at, case[2].FootOut + case[2].Foot, nil, "PlaceUpgrade") then
				print(`  SPOT {at.x} {at.y} {at.z}`)
			end
		end
	end
end
