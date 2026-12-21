--[[
	AreaAimCore on the cases that sent it back: a grid of bodies with the crosshair on the floor beside them, on a body
	at the group's front, and on one in its middle; straight shots (a rocket, a fireball) and lobbed ones (a grenade, a
	flask, a Potion Toss). Prints which body each picks and how many its burst reaches, against the best there is.

		lune run tools/lune/areaaim.luau "$PWD"
]]
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local Vector3 = (roblox :: any).Vector3
local GunsCore = H.require("ReplicatedStorage/GlobalShared/Core/GunsCore")
local AreaAimCore = H.require("ReplicatedStorage/GlobalShared/Core/AreaAimCore")

-- A 3 by 3 grid 5 studs apart, its front row 20 studs ahead of the shooter (+X), as the range's stands are.
local bodies = GunsCore.NewBodies()
local names = {}
for row = 0, 2 do
	for column = -1, 1 do
		GunsCore.AddBody(bodies, Vector3.new(20 + row * 5, 0, column * 5), 1, 5)
		names[bodies.Count] = ({ "front", "middle", "back" })[row + 1] .. ({ "-left", "", "-right" })[column + 2]
	end
end
local origin = Vector3.new(0, 4.5, 0)

local function bestOverall(radius: number): number
	local best = 0
	for index = 1, bodies.Count do
		local count = 0
		for other = 1, bodies.Count do
			local dx, dz = bodies.X[other] - bodies.X[index], bodies.Z[other] - bodies.Z[index]
			if math.sqrt(dx * dx + dz * dz) <= radius * AreaAimCore.Tune.EDGE then
				count += 1
			end
		end
		best = math.max(best, count)
	end
	return best
end

local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")

local function lobCast(from, offset)
	local length = offset.Magnitude
	if length < 1e-6 then return nil, nil, 0 end
	local unit = offset / length
	local body, distance = GunsCore.CastBodies(bodies, from, unit, length, 0, -1)
	local floorAt = if unit.Y < 0 then -from.Y / unit.Y else math.huge
	if body > 0 and distance <= floorAt then return distance, nil, body end
	if floorAt <= length then return floorAt, { Normal = Vector3.yAxis, Position = from + unit * floorAt } :: any, 0 end
	return nil, nil, 0
end

-- The flat floor alone (AreaAimCore's CastArena).
local function castArena(from, offset)
	local length = offset.Magnitude
	local floorAt = if offset.Y < 0 then -from.Y / (offset.Y / length) else math.huge
	if floorAt > length then return nil, length end
	return { Normal = Vector3.yAxis, Position = from + offset / length * floorAt } :: any, floorAt
end

local function gunNamed(name)
	for _, candidate in DataCore.Weapons.Every do
		if candidate.Name == name then return candidate end
	end
	return nil
end

local function try(label: string, aim: Vector3, aimed: number, radius: number, isStraight: boolean, lob)
	local index, hits = AreaAimCore.Best({
		Bodies = bodies,
		Origin = origin,
		Range = 200,
		Aim = aim,
		Aimed = aimed,
		Radius = radius,
		IsStraight = isStraight,
		Lob = lob,
		CastArena = castArena,
		CastWall = function(_, vector)
			return vector.Magnitude
		end,
	})
	print(
		string.format(
			"%-44s r=%-4g %-8s -> %-13s reaches %d (if it could burst anywhere: %d)",
			label,
			radius,
			if isStraight then "straight" elseif lob then "traced" else "on spot",
			if index > 0 then names[index] else "nothing",
			hits,
			bestOverall(radius)
		)
	)
end

for _, case in
	{
		{ 8, false, "Potion Toss" },
		{ 9, false, "Potion Flask" },
		{ 12, false, "Grenade Launcher" },
		{ 6, true, "Fireball" },
		{ 25, true, "Rocket Launcher" },
	}
do
	local radius, isStraight, name = case[1], case[2], case[3]
	local gun = gunNamed(name)
	local lob = if gun and gun.Lob then gun else nil
	print("-- " .. name)
	try("crosshair on the floor right of the group", Vector3.new(27, 0, 11), 0, radius, isStraight, lob)
	try("crosshair on the front-left body", Vector3.new(20, 3, -5), 1, radius, isStraight, lob)
	try("crosshair on the middle body", Vector3.new(25, 3, 0), 5, radius, isStraight, lob)
	try("crosshair on the floor far from it", Vector3.new(60, 0, 40), 0, radius, isStraight, lob)
end

-- ---------------------------------------------------------------- the lobs' real flights
-- A lob is traced as the game traces it (GunsCore.Lob over the drawn bodies, then a flat floor at y = 0), aimed where
-- AreaAimCore sent it: where it really bursts and how many that burst reaches, against what the pick counted.
local function reachedAt(at, radius)
	local count = 0
	for index = 1, bodies.Count do
		local dx, dz = bodies.X[index] - at.X, bodies.Z[index] - at.Z
		if math.sqrt(dx * dx + dz * dz) <= radius * AreaAimCore.Tune.EDGE then
			count += 1
		end
	end
	return count
end

print("\n-- lobs as they really fly (aimed where the smart aim sends them)")
for _, gunName in { "Grenade Launcher", "Potion Flask" } do
	local gun
	for _, candidate in DataCore.Weapons.Every do
		if candidate.Name == gunName then gun = candidate end
	end
	local radius = gun.SplashRadius
	for _, case in
		{
			{ "crosshair on the floor right of the group", Vector3.new(27, 0, 11), 0 },
			{ "crosshair on the front-left body", Vector3.new(20, 3, -5), 1 },
			{ "crosshair on the middle body", Vector3.new(25, 3, 0), 5 },
		}
	do
		for _, isTraced in { false, true } do
			local index, hits = AreaAimCore.Best({
				Bodies = bodies,
				Origin = origin,
				Range = gun.Range,
				Aim = case[2],
				Aimed = case[3],
				Radius = radius,
				IsStraight = false,
				Lob = if isTraced then gun else nil,
				CastArena = castArena,
				CastWall = function(_, vector)
					return vector.Magnitude
				end,
			})
			if index == 0 then continue end
			local path = GunsCore.Lob(gun, origin, AreaAimCore.Point(bodies, index), lobCast)
			local burst = path.At
			local real = reachedAt(burst, radius)
			print(
				string.format(
					"%-6s %-17s %-42s sent at %-12s counted %d | bursts %s, reaches %d | apex %.2f studs over its line",
					if isTraced then "TRACED" else "flat",
					gunName,
					case[1],
					names[index],
					hits,
					if path.Body > 0 then "on " .. names[path.Body] else "on the floor",
					real,
					(function()
						local leg = path.Legs[1]
						local top = leg.Velocity.Y / path.Gravity
						return leg.Velocity.Y * top - 0.5 * path.Gravity * top * top
					end)()
				)
			)
		end
	end
end
