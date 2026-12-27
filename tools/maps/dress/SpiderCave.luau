-- Readies Matt's cave before tools/maps/build.luau bakes its floor (Maps.md sections 18 and 21): the rock ceiling set apart
-- from what is walked, the ground laid as one field, a second way up to each deck, and nothing left standing in the
-- crowd's way. His rock, crystals, lanterns and moss are the look: nothing of ours is added but the ways up.
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")
local serde = require("@lune/serde")
local kit = require("../kit")
local stall = require("../stall")
local crystals = require("../crystals")
local bores = require("../bores")
local places = require("../places")
local den = require("../den")
local silk = require("../silk")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local V = Vector3.new
local INK, part, group, sweep = kit.INK, kit.Part, kit.Group, kit.Sweep

-- The floors, each a hair over his own, whose slabs' ends are buried in them.
local FLOOR, PLATE, SHELF, LANDING, EAST, WEST, HIGH = 2.4, 3.2, 4.2, 7.6, 10, 14.4, 20.4
local BOTTOM = -4
-- What hangs this far over the floor under it is the ceiling: out of every jump's reach and every enemy's way.
local OVERHEAD = 14
local WARM = roblox.Color3.fromRGB(255, 150, 70)
local STAIR_INKS = { "CaveStair", "CaveWall" }

-- The decks as he drew them, their edges moved onto the ground's 4-stud cells (3 past a multiple of 4).
local function deckAt(x: number, z: number): number?
	if x < -57 and z < -109 then return HIGH end
	if x < -29 and z < -45 then return WEST end
	if x < 3 and z > -97 and z < -53 then return LANDING end
	if x > 59 and z > 7 then return EAST end
	return nil
end

-- One way up is a wait for whoever is on the far side: each deck has two, at opposite ends, so a squad runs in rings.
local STAIRS = {
	{ From = -25, To = 1, Head = -53, Down = 1, Deck = LANDING, Floor = FLOOR },
	{ From = -93, To = -69, Head = -29, Down = 1, Deck = WEST, Floor = LANDING, IsAlongX = true },
	{ From = -111, To = -73, Head = -109, Down = 1, Deck = HIGH, Floor = WEST },
	{ From = 23, To = 53, Head = 59, Down = -1, Deck = EAST, Floor = FLOOR, IsAlongX = true },
	-- Ours.
	{ From = -83, To = -53, Head = -45, Down = 1, Deck = WEST, Floor = FLOOR },
	{ From = -153, To = -123, Head = -29, Down = 1, Deck = WEST, Floor = FLOOR, IsAlongX = true },
	{ From = -145, To = -119, Head = -57, Down = 1, Deck = HIGH, Floor = WEST, IsAlongX = true },
	{ From = 71, To = 101, Head = 7, Down = -1, Deck = EAST, Floor = FLOOR },
}

-- Where a shelf of his is (x, z), its top and what its top becomes. One a hop up and too high for the horde to step onto had
-- to be walled off, and a wall over a rock that low is felt as wrong (the user, 2026-12-23): it is let down to a step, 2.4 over
-- the floor before it, for all to walk on. One about head high is raised out of a jump's reach.
local SHELVES = {
	{ -107, 85, 10.6, 9.0 },
	{ -37, 104, 7.3, 6.6 },
	{ 31, 111, 13.7, 11.3 },
	{ -126, 66, 9.8, 9.0 },
	{ -111, -48, 17.7, 16.8 },
	{ -102.7, 8.3, 10.2, 9.8 },
	{ 136, -49, 10.4, 8.2 },
	{ 119, -159, 8.6, 8.1 },
	{ 70, -168, 12.7, 11.0 },
	{ 126, -142, 8.6, 8.2 },
	{ -135, -105, 24.8, 22.8 },
	{ 133, -68, 9.6, 8.2 },
	{ -121, -46, 17.0, 16.6 },
	{ -131.2, -34.6, 17.0, 16.6 },
	-- Raised.
	{ 100, 95, 15.9, 19.0 },
	{ 28, -158, 11.2, 14.4 },
	{ 48, -166, 14.5, 20.0 },
	{ 82, -162, 16.6, 20.0 },
	{ -139, -147, 26.2, 29.4 },
	{ -55, -173, 26.2, 29.4 },
	{ -110, -175, 26.2, 29.4 },
	{ 138, -84, 12.9, 17.2 },
	-- A stalagmite's step over a blind ledge one body wide: the first there held up the rest.
	{ 77, -143, 13.0, 16.4 },
	{ -122.8, -7, 11.0, 21.5 },
	{ -117.8, 86.6, 14.8, 20.0 },
	{ -84.8, 99, 14.8, 20.0 },
	{ -130.3, -17.6, 19.7, 26.0 },
	{ 132.1, -35.5, 13.5, 17.2 },
	{ -146.7, -81.6, 27.2, 31.8 },
}

-- How far along its face a crystal is moved to have all of its rock on it.
local SLIDE = 10

local TIMBER = {
	["6c584b"] = roblox.Color3.fromHex("574c46"),
	["7d6557"] = roblox.Color3.fromHex("6a5e56"),
}
local stallLayout = stall.Read("SpiderCave")
-- The floor the stall needs with nothing on it (StallCore.Layout's body and corner boxes, about that layout's middle).
local STALL_ROOM = { { -63, -11, -14, 28 }, { -44, -30, 28, 52 } }
-- Where what drills comes in and goes (bores.luau), and the floor before the stall where the pods stand: level, with nothing
-- on it.
local kept = places.Read(stallLayout)
local holes = bores.Read(kept)
local PODS_FLOOR = { -73, -5, 43, 75 }
local BORE_ROOM = { { -71, -6, 42, 74 } }
for _, hole in holes do
	if hole.Kind ~= "Upgrade" then continue end
	table.insert(BORE_ROOM, { hole.At.X - 12, hole.At.X + 12, hole.At.Z - 12, hole.At.Z + 12 })
end

-- Where more crystals hang from the roof: over the open floor the crowd crosses.
local HUNG_OVER =
	{ { 60, -90 }, { 43, -34 }, { 8, -4 }, { 90, -60 }, { 20, 30 }, { -45, 40 }, { 95, 50 }, { -80, -80 } }

type TThing = { Root: any, Parts: { any }, Low: any, High: any, Ink: string }

return function(map: any, island: any, backdrop: any)
	local added = Instance.new("Folder")
	added.Name = "Cave"
	added.Parent = island
	-- The rock overhead: never floor, never a wall to enemies (ArenaCore.Bake skips it), solid to shots and cameras.
	local ceiling = Instance.new("Folder")
	ceiling.Name = "Ceiling"
	ceiling.Parent = map
	local posts = Instance.new("Folder")
	posts.Name = "Posts"
	posts.Parent = map

	local function boundsOf(piece: any): (any, any)
		local frame, half = piece.CFrame, piece.Size / 2
		local right, up, look = frame.RightVector, frame.UpVector, frame.LookVector
		local reach = V(
			math.abs(right.X) * half.X + math.abs(up.X) * half.Y + math.abs(look.X) * half.Z,
			math.abs(right.Y) * half.X + math.abs(up.Y) * half.Y + math.abs(look.Y) * half.Z,
			math.abs(right.Z) * half.X + math.abs(up.Z) * half.Y + math.abs(look.Z) * half.Z
		)
		return frame.Position - reach, frame.Position + reach
	end

	-- His things: a loose slab, or a model of several pieces, each with its box.
	local things: { TThing } = {}
	for _, root in island:GetChildren() do
		if root == added then continue end
		local parts = {}
		if root:IsA("BasePart") then table.insert(parts, root) end
		for _, piece in root:GetDescendants() do
			if piece:IsA("BasePart") then table.insert(parts, piece) end
		end
		if #parts == 0 then continue end
		local low, high = V(math.huge, math.huge, math.huge), V(-math.huge, -math.huge, -math.huge)
		for _, piece in parts do
			local from, to = boundsOf(piece)
			low = V(math.min(low.X, from.X), math.min(low.Y, from.Y), math.min(low.Z, from.Z))
			high = V(math.max(high.X, to.X), math.max(high.Y, to.Y), math.max(high.Z, to.Z))
		end
		table.insert(things, {
			Root = root,
			Parts = parts,
			Low = low,
			High = high,
			Ink = parts[1].Color:ToHex():lower(),
		})
	end

	local slabs, mosses = {}, {}
	-- Where his crystals were, as boxes: ours come in their place once every rock is where it stays (spotOf).
	local crystalsWas: { { any } } = {}
	local seen = {}
	local function isAlone(thing: TThing): boolean
		return #thing.Parts == 1 and thing.Root.Name == "sand"
	end
	for index = #things, 1, -1 do
		local thing = things[index]
		local low, high = thing.Low, thing.High
		local middle = (low + high) / 2
		local area = (high.X - low.X) * (high.Z - low.Z)
		local deck = deckAt(middle.X, middle.Z) or FLOOR
		-- One lying outside the walls, and one block laid twice in one place.
		local key = `{thing.Root.Name} {low} {high} {thing.Ink}`
		local isFloor = isAlone(thing)
			and high.Y - low.Y > 0.5
			and thing.Ink ~= "4c8429"
			and (area > 5000 or (high.Y > 2.2 and high.Y < 4.9 and low.Y < 3.2 and area > 120))
		if middle.Z > 170 or seen[key] then
			thing.Root:Destroy()
			table.remove(things, index)
		elseif isFloor and high.Y < 21 then
			table.insert(slabs, thing)
			thing.Root:Destroy()
			table.remove(things, index)
		elseif low.Y > deck + OVERHEAD and thing.Root.Name == "CRYSTAL" then
			table.insert(crystalsWas, { low, high })
			thing.Root:Destroy()
			table.remove(things, index)
		elseif low.Y > deck + OVERHEAD then
			thing.Root.Parent = ceiling
			for _, piece in thing.Parts do
				-- Nothing up here stands between the light and the floor (MapLightCore: it falls through the roof).
				piece.CastShadow = false
			end
			table.remove(things, index)
		end
		seen[key] = true
	end

	-- His moss lies on the floors as sheets a third of a stud thick: laid again as cells of the ground itself.
	for index = #things, 1, -1 do
		local thing = things[index]
		if thing.Ink ~= "4c8429" then continue end
		local isLeft = false
		for _, piece in thing.Parts do
			local from, to = boundsOf(piece)
			local deck = deckAt((from.X + to.X) / 2, (from.Z + to.Z) / 2) or FLOOR
			if to.Y - from.Y < 0.7 and math.abs(to.Y - deck) < 1.3 then
				table.insert(mosses, { from, to })
				piece:Destroy()
			else
				isLeft = true
			end
		end
		if not isLeft then
			thing.Root:Destroy()
			table.remove(things, index)
		end
	end

	-- Whether (x, z) is under a stair or where it is stepped off at its foot.
	local function isAtStair(x: number, z: number): boolean
		for _, stair in STAIRS do
			if stair.Floor ~= FLOOR then continue end
			local across, along = if stair.IsAlongX then z else x, if stair.IsAlongX then x else z
			local out = (along - stair.Head) * stair.Down
			local long = math.ceil((stair.Deck - FLOOR) / 1.22) * 2
			if across > stair.From - 4 and across < stair.To + 4 and out > 0 and out < long + 8 then return true end
		end
		return false
	end

	-- What is in a box, out of it: his small things alone, never a wall.
	local function clear(x0: number, x1: number, z0: number, z1: number)
		for index = #things, 1, -1 do
			local thing = things[index]
			local low, high = thing.Low, thing.High
			local wide = math.max(high.X - low.X, high.Z - low.Z)
			if low.X > x1 or high.X < x0 or low.Z > z1 or high.Z < z0 or wide > 46 then continue end
			thing.Root:Destroy()
			table.remove(things, index)
		end
	end

	------------------------------------------------------------------------------------------------------------------
	-- The ground: one field of 4-stud cells, each with one top, their edges on odd studs (the bake samples even ones).
	------------------------------------------------------------------------------------------------------------------
	local ground = group(added, "Ground")
	local tops: { [number]: { [number]: number } } = {}
	do
		local LOW_X, HIGH_X, LOW_Z, HIGH_Z = -35, 38, -43, 28
		local caps = {}
		for cx = LOW_X, HIGH_X do
			tops[cx], caps[cx] = {}, {}
			for cz = LOW_Z, HIGH_Z do
				local x, z = cx * 4 + 1, cz * 4 + 1
				local top = deckAt(x, z)
				local ink = "CaveFloor"
				if not top then
					top = FLOOR
					local isPods = x > PODS_FLOOR[1] and x < PODS_FLOOR[2] and z > PODS_FLOOR[3] and z < PODS_FLOOR[4]
					for _, slab in if isPods or isAtStair(x, z) then {} else slabs do
						local isOver = x > slab.Low.X and x < slab.High.X and z > slab.Low.Z and z < slab.High.Z
						if not isOver or slab.High.Y < 2.5 or slab.High.Y > 4.9 then continue end
						top = math.max(top, if slab.High.Y < 3.3 then PLATE else SHELF)
						ink = if top == SHELF then "CaveShelf" else "CavePlate"
					end
				end
				for _, moss in mosses do
					if x > moss[1].X - 0.6 and x < moss[2].X + 0.6 and z > moss[1].Z - 0.6 and z < moss[2].Z + 0.6 then
						ink = "CaveMoss"
					end
				end
				tops[cx][cz] = top - 0.6
				caps[cx][cz] = `{ink} {top}`
			end
		end
		-- The trader robot's chest comes up out of a shaft (tools/maps/stall.luau), its Lid the plain floor whatever lay there.
		local lowX, lowZ = stall.HoleCell(stallLayout)
		for cx = lowX, lowX + stall.HOLE_CELLS - 1 do
			for cz = lowZ, lowZ + stall.HOLE_CELLS - 1 do
				assert(tops[cx][cz] == FLOOR - 0.6, "the chest's hole is not on the plain floor")
				tops[cx][cz], caps[cx][cz] = nil, nil
			end
		end
		stall.Lid(added, lowX, lowZ, FLOOR, "CaveFloor")
		for cx = LOW_X, HIGH_X do
			for cz = LOW_Z, HIGH_Z do
				if not bores.IsOver(holes, cx * 4 + 1, cz * 4 + 1, 0) then continue end
				assert(tops[cx][cz] == FLOOR - 0.6, `a hole at {cx * 4 + 1}, {cz * 4 + 1} is not on the plain floor`)
				tops[cx][cz], caps[cx][cz] = nil, nil
			end
		end
		bores.Floor(map, holes, "CaveFloor")
		places.Lay(map, kept)
		sweep(tops, LOW_X, HIGH_X, LOW_Z, HIGH_Z, function(top, x0, x1, z0, z1)
			part(
				ground,
				"Earth",
				V((x1 - x0 + 1) * 4, top - BOTTOM, (z1 - z0 + 1) * 4),
				CFrame.new((x0 + x1) * 2 + 1, (top + BOTTOM) / 2, (z0 + z1) * 2 + 1),
				"CaveDeep",
				{ Solid = true, Shade = false }
			)
		end)
		sweep(caps, LOW_X, HIGH_X, LOW_Z, HIGH_Z, function(key, x0, x1, z0, z1)
			local ink, top = key:match("(%S+) (%S+)")
			part(
				ground,
				"Ground",
				V((x1 - x0 + 1) * 4, 0.6, (z1 - z0 + 1) * 4),
				CFrame.new((x0 + x1) * 2 + 1, tonumber(top) :: number - 0.3, (z0 + z1) * 2 + 1),
				ink,
				{ Solid = true, Shade = false }
			)
		end)
	end

	------------------------------------------------------------------------------------------------------------------
	-- The ways up.
	------------------------------------------------------------------------------------------------------------------
	for index = #things, 1, -1 do
		if things[index].Root.Name ~= "Stairs" then continue end
		things[index].Root:Destroy()
		table.remove(things, index)
	end
	-- A lantern of his that stood in the pods' camera's way, a few steps aside.
	for _, thing in things do
		local low, high = thing.Low, thing.High
		local isLamp = thing.Root:FindFirstChild("light", true) ~= nil
		if not isLamp or low.X < -30 or high.X > -18 or low.Z < 28 or high.Z > 38 then continue end
		for _, piece in thing.Parts do
			piece.CFrame += V(12, 0, 0)
		end
		thing.Low, thing.High = low + V(12, 0, 0), high + V(12, 0, 0)
		print("a lantern stood aside")
	end
	-- A boulder of his a body's width from a stalagmite, and a stalagmite as near the wall: the big ones jammed between.
	clear(20, 30, -115, -105)
	clear(-62, -58, 61, 65)
	for _, rooms in { STALL_ROOM, BORE_ROOM } do
		for _, room in rooms do
			clear(room[1], room[2], room[3], room[4])
		end
	end
	local ways = group(added, "Ways")
	for _, stair in STAIRS do
		local long = math.ceil((stair.Deck - stair.Floor) / 1.22) * 2
		-- The steps, their walls, and room to come off them at both ends.
		local a, b = stair.Head - stair.Down * 7, stair.Head + stair.Down * (long + 9)
		local from, to = math.min(a, b), math.max(a, b)
		if stair.IsAlongX then
			clear(from, to, stair.From - 4, stair.To + 4)
		else
			clear(stair.From - 4, stair.To + 4, from, to)
		end
		kit.Stairs(
			ways,
			stair.Floor,
			stair.From,
			stair.To,
			stair.Head,
			stair.Down,
			stair.Deck,
			stair.IsAlongX,
			STAIR_INKS
		)
	end

	-- Ways one body wide between a stair's wall and his rock, or two of his rocks: the horde took them for a short cut.
	for _, fill in
		{
			{ 55, 59, 7, 19, 12.2 },
			{ 107, 115, 7, 21, 11.6 },
			{ 105, 109, 1, 7, 9.4 },
		}
	do
		part(
			ways,
			"Wall",
			V(fill[2] - fill[1], fill[5] + 3, fill[4] - fill[3]),
			CFrame.new((fill[1] + fill[2]) / 2, (fill[5] - 3) / 2, (fill[3] + fill[4]) / 2),
			"CaveWall",
			{ Solid = true }
		)
	end
	-- A stair's wall is no way either: a body dropped onto one from the deck beside it and stayed.
	for _, piece in ways:GetChildren() do
		if piece.Name ~= "Tread" and piece.CanCollide then piece.Name = "terrain" end
	end

	------------------------------------------------------------------------------------------------------------------
	-- What stands on the floors.
	------------------------------------------------------------------------------------------------------------------
	local function post(name: string, x: number, z: number, low: number, wide: number, tall: number)
		part(
			posts,
			name,
			V(wide, tall + 1, wide),
			CFrame.new(x, low + tall / 2 - 0.5, z),
			"CaveWall",
			{ Solid = true, Clear = 1, Shade = false, Flat = true }
		)
	end
	for index = #things, 1, -1 do
		local thing = things[index]
		local low, high = thing.Low, thing.High
		local middle = (low + high) / 2
		local count = #thing.Parts
		local isWood = thing.Ink == "6c584b" or thing.Ink == "7d6557"
		local isOnMain = low.Y < 4 and not deckAt(middle.X, middle.Z)
		-- A fence or a crate out on the main floor: a rail thinner than a cell, which the horde walks through or snags on.
		if (thing.Root.Name == "Crates" or (count == 4 and isWood and high.Y - low.Y < 5)) and isOnMain then
			thing.Root:Destroy()
			table.remove(things, index)
			continue
		end
		local isLantern = count == 8 and thing.Root:FindFirstChild("light", true) ~= nil
		local isTimber = isWood or thing.Root:FindFirstChild("light", true) ~= nil or (count == 10)
		if isTimber then
			-- Timber stops nobody but at its posts, and those only a player and the boulder.
			for _, piece in thing.Parts do
				piece.CanCollide = false
				piece.CanQuery = false
				-- His browns under a lantern came out bright orange.
				local wood = TIMBER[piece.Color:ToHex():lower()]
				if wood then piece.Color = wood end
				local from, to = boundsOf(piece)
				if to.Y - from.Y > 7 and to.X - from.X < 2 and to.Z - from.Z < 2 then
					local at = (from + to) / 2
					post(if isLantern then "Lantern" else "Timber", at.X, at.Z, from.Y, 1.6, 13)
				end
			end
		end
	end
	-- The lowest and the highest of the ground under a box, of what lies `below` a height.
	local function groundUnder(from: any, to: any, below: number?): (number, number)
		local least, most = math.huge, -math.huge
		for cx = math.floor((from.X + 1) / 4), math.floor((to.X + 1) / 4) do
			for cz = math.floor((from.Z + 1) / 4), math.floor((to.Z + 1) / 4) do
				local top = if tops[cx] then tops[cx][cz] else nil
				if below and top and top + 0.6 >= below then continue end
				-- Past the ground's end there is nothing to be under.
				least = math.min(least, if top then top + 0.6 else -math.huge)
				most = math.max(most, if top then top + 0.6 else -math.huge)
			end
		end
		return least, most
	end

	-- A block half under a deck and half out over the floor below is cut to what is out: whole, its wall stood across the
	-- deck, and without one it was a ledge.
	local function trim(piece: any, from: any, to: any): (any, any)
		local lowX, highX, lowZ, highZ = math.huge, -math.huge, math.huge, -math.huge
		for cx = math.floor((from.X + 1) / 4), math.floor((to.X + 1) / 4) do
			for cz = math.floor((from.Z + 1) / 4), math.floor((to.Z + 1) / 4) do
				local top = if tops[cx] then tops[cx][cz] else nil
				if not top or top + 0.6 > to.Y then continue end
				lowX, highX = math.min(lowX, cx * 4 - 1), math.max(highX, cx * 4 + 3)
				lowZ, highZ = math.min(lowZ, cz * 4 - 1), math.max(highZ, cz * 4 + 3)
			end
		end
		if lowX > highX then return from, to end
		-- A hair into the deck, so its cut end is not on the deck's own face.
		local x0, x1 = math.max(from.X, lowX - 0.3), math.min(to.X, highX + 0.3)
		local z0, z1 = math.max(from.Z, lowZ - 0.3), math.min(to.Z, highZ + 0.3)
		if x1 - x0 > to.X - from.X - 0.6 and z1 - z0 > to.Z - from.Z - 0.6 then return from, to end
		piece.Size = V(x1 - x0, to.Y - from.Y, z1 - z0)
		piece.CFrame = CFrame.new((x0 + x1) / 2, (from.Y + to.Y) / 2, (z0 + z1) / 2)
		-- Asked for again a little in from its ends, clear of the cells it only touches.
		return V(x0 + 0.5, from.Y, z0 + 0.5), V(x1 - 0.5, to.Y, z1 - 0.5)
	end

	-- A stalagmite thin as a post is one. Rock that stands over its floor at all is a wall's foot, never a way up (build.luau's "terrain"): his ledges
	-- climbed two studs at a time to where a body stayed.
	for _, thing in things do
		local low, high = thing.Low, thing.High
		local middle = (low + high) / 2
		local deck = deckAt(middle.X, middle.Z) or FLOOR
		if thing.Root.Name == "CRYSTAL" then
			-- Ours in its place, once every rock is where it stays (spotOf).
			table.insert(crystalsWas, { low, high })
			thing.Root:Destroy()
		elseif #thing.Parts == 3 and high.X - low.X < 3 and high.Z - low.Z < 3 then
			for _, piece in thing.Parts do
				piece.CanCollide = false
			end
			if low.Y < deck + 1 then post("Needle", middle.X, middle.Z, low.Y, 1.6, 13) end
		else
			for _, piece in thing.Parts do
				if not piece.CanCollide then continue end
				local from, to = boundsOf(piece)
				local least, most = groundUnder(from, to)
				if to.Y < least + 0.05 then
					-- Under the new ground whole.
					piece:Destroy()
					continue
				end
				if to.Y < most then
					from, to = trim(piece, from, to)
					_, most = groundUnder(from, to, to.Y)
				end
				if to.Y > most + 0.7 then piece.Name = "terrain" end
			end
		end
	end
	-- His shelves at the foot of the walls, by where each is and how high it stood.
	for _, shelf in SHELVES do
		local rock
		for _, piece in island:GetDescendants() do
			if not piece:IsA("BasePart") or piece.Name ~= "terrain" then continue end
			local at = piece.CFrame.Position
			if math.abs(at.X - shelf[1]) > 1 or math.abs(at.Z - shelf[2]) > 1 then continue end
			local _, to = boundsOf(piece)
			if math.abs(to.Y - shelf[3]) < 0.15 then rock = piece end
		end
		assert(rock, `no shelf at {shelf[1]}, {shelf[2]} with its top at {shelf[3]}`)
		local frame, half = rock.CFrame, rock.Size / 2
		local _, to = boundsOf(rock)
		local top = to.Y
		local up = shelf[4] - top
		-- Whether the middle of a box is over the shelf.
		local function isOn(low: any, high: any): boolean
			local middle = (low + high) / 2
			local over = (frame:Inverse() * CFrame.new(middle.X, frame.Position.Y, middle.Z)).Position
			return math.abs(over.X) <= half.X and math.abs(over.Y) <= half.Y and math.abs(over.Z) <= half.Z
		end
		-- What lies and stands on it goes with it: its moss, whatever its size (sheets of it were left in the air), and a lantern, a
		-- needle, a boulder, but never the next rock of the wall.
		local moved: { [any]: boolean } = { [rock] = true }
		local function carry(piece: any)
			if moved[piece] or not piece.Parent then return end
			moved[piece] = true
			piece.CFrame += V(0, up, 0)
		end
		for _, piece in island:GetDescendants() do
			if not piece:IsA("BasePart") or piece.Name ~= "terrain" then continue end
			local low, high = boundsOf(piece)
			if high.Y - low.Y <= 1 and math.abs(low.Y - top) <= 0.3 and isOn(low, high) then carry(piece) end
		end
		for _, thing in things do
			local low, high = thing.Low, thing.High
			if math.abs(low.Y - top) > 0.6 or math.max(high.X - low.X, high.Z - low.Z) > 12 then continue end
			if not thing.Root.Parent or not isOn(low, high) then continue end
			for _, piece in thing.Parts do
				carry(piece)
			end
			thing.Low, thing.High = low + V(0, up, 0), high + V(0, up, 0)
		end
		rock.Size += V(math.abs(frame.RightVector.Y), math.abs(frame.UpVector.Y), math.abs(frame.LookVector.Y)) * up
		rock.CFrame = frame + V(0, up / 2, 0)
	end
	-- Two rags of his moss that hung over an edge.
	for _, piece in island:GetDescendants() do
		if not piece:IsA("BasePart") or math.min(piece.Size.X, piece.Size.Y, piece.Size.Z) >= 1 then continue end
		local at = piece.CFrame.Position
		local isRag = (at - V(-116.2, 5.5, -23.6)).Magnitude < 0.4 or (at - V(-90.7, 4.8, 8.6)).Magnitude < 0.4
		if isRag then piece:Destroy() end
	end
	-- What touches nothing: a few of his own hung in the air, and what lay on a piece taken out. Let down onto the ground
	-- from a stud over it, or gone.
	do
		local BIN = 12
		local bins: { [number]: { any } } = {}
		local owners = {}
		local function own(root: any)
			local parts = {}
			if root:IsA("BasePart") then table.insert(parts, root) end
			for _, piece in root:GetDescendants() do
				if piece:IsA("BasePart") then table.insert(parts, piece) end
			end
			table.insert(owners, { Root = root, Parts = parts })
			for _, piece in parts do
				if piece.Transparency >= 1 then continue end
				local from, to = boundsOf(piece)
				local box = { Root = root, From = from, To = to }
				for bx = math.floor(from.X / BIN), math.floor(to.X / BIN) do
					for bz = math.floor(from.Z / BIN), math.floor(to.Z / BIN) do
						local key = bx * 4096 + bz
						bins[key] = bins[key] or {}
						table.insert(bins[key], box)
					end
				end
			end
		end
		for _, folder in { island, ceiling, ground, ways } do
			for _, root in folder:GetChildren() do
				if root ~= added then own(root) end
			end
		end
		for _, owner in owners do
			if owner.Root.Parent == ground or owner.Root.Parent == ways or #owner.Parts == 0 then continue end
			local isHeld = false
			local lowest = math.huge
			for _, piece in owner.Parts do
				local from, to = boundsOf(piece)
				lowest = math.min(lowest, from.Y)
				for bx = math.floor(from.X / BIN), math.floor(to.X / BIN) do
					for bz = math.floor(from.Z / BIN), math.floor(to.Z / BIN) do
						for _, box in bins[bx * 4096 + bz] or {} do
							isHeld = isHeld
								or box.Root ~= owner.Root
									and box.From.X < to.X + 0.12
									and box.To.X > from.X - 0.12
									and box.From.Y < to.Y + 0.12
									and box.To.Y > from.Y - 0.12
									and box.From.Z < to.Z + 0.12
									and box.To.Z > from.Z - 0.12
						end
					end
				end
			end
			if isHeld then continue end
			local from, to = boundsOf(owner.Parts[1])
			local _, most = groundUnder(from, to)
			local isMoss = owner.Parts[1].Color:ToHex():lower() == "4c8429"
			if not isMoss and lowest - most > 0 and lowest - most < 1.5 then
				for _, piece in owner.Parts do
					piece.CFrame -= V(0, lowest - most + 0.1, 0)
				end
			else
				owner.Root:Destroy()
			end
		end
	end
	for index = #things, 1, -1 do
		if not things[index].Root.Parent then table.remove(things, index) end
	end

	bores.Roof(ceiling, holes, boundsOf)

	------------------------------------------------------------------------------------------------------------------
	-- The crystals: ours, each grown out of the rock face nearest where one of his was, square to it, and a few more hung
	-- over the open floor (broken, they fall on what is under them: MapCrystalsService).
	------------------------------------------------------------------------------------------------------------------
	do
		local boxes = {}
		for _, folder in { island, ceiling } do
			for _, piece in folder:GetDescendants() do
				if not piece:IsA("Part") or piece.Transparency >= 1 or not piece.CanCollide then continue end
				local from, to = boundsOf(piece)
				table.insert(boxes, { from, to })
			end
		end
		-- How far from `at` along a world axis the first rock is, and whether `at` is inside one.
		local function castTo(at: any, way: any): number
			local best = math.huge
			for _, box in boxes do
				local from, to = box[1], box[2]
				local enter, leave = -math.huge, math.huge
				for _, axis in { "X", "Y", "Z" } do
					local step = way[axis]
					if step == 0 then
						if at[axis] < from[axis] or at[axis] > to[axis] then enter = math.huge end
					else
						local a, b = (from[axis] - at[axis]) / step, (to[axis] - at[axis]) / step
						enter, leave = math.max(enter, math.min(a, b)), math.min(leave, math.max(a, b))
					end
				end
				if enter <= leave and leave > 0 then best = math.min(best, math.max(enter, 0)) end
			end
			return best
		end
		local WAYS = { V(0, -1, 0), V(0, 1, 0), V(1, 0, 0), V(-1, 0, 0), V(0, 0, 1), V(0, 0, -1) }
		local spots: { crystals.TSpot } = {}
		-- Whether there is rock right behind all of a base `reach` round `foot`: at its rim and half way in. Four points a third
		-- of the way out let ten of them hang over an edge.
		local function isHeld(foot: any, up: any, reach: number): boolean
			local side = if math.abs(up.Y) > 0.5 then V(1, 0, 0) else V(0, 1, 0)
			local other = side:Cross(up)
			for turn = 0, 15 do
				local angle = turn * math.pi / 8
				local way = side * math.cos(angle) + other * math.sin(angle)
				for _, share in { 0.5, 1 } do
					if castTo(foot + up * 0.6 + way * (reach * share), up * -1) > 0.9 then return false end
				end
			end
			return true
		end
		-- The spot nearest `foot` on its face where a base `reach` across holds, slid along it up to SLIDE; nil for none.
		local function settle(foot: any, up: any, reach: number): any?
			local side = if math.abs(up.Y) > 0.5 then V(1, 0, 0) else V(0, 1, 0)
			local other = side:Cross(up)
			for far = 0, SLIDE do
				for turn = 0, if far == 0 then 0 else 15 do
					local angle = turn * math.pi / 8
					local at = foot + (side * math.cos(angle) + other * math.sin(angle)) * far
					if isHeld(at, up, reach) then return at end
				end
			end
			return nil
		end
		-- One on the nearest face to `at` (in `ways`) that holds all of it; whether there is one with room to stand.
		local function grow(at: any, ways: { any }, turn: number): boolean
			local faces = {}
			for _, way in ways do
				local far = castTo(at, way)
				if far > 0 and far <= 60 then table.insert(faces, { far, way }) end
			end
			table.sort(faces, function(a, b)
				return a[1] < b[1]
			end)
			for _, face in faces do
				local up = face[2] * -1
				local foot = at + face[2] * face[1]
				local free = castTo(foot + up * 0.05, up)
				local _, most = groundUnder(foot - V(0.5, 0, 0.5), foot + V(0.5, 0, 0.5))
				local isFloor = up.Y > 0.5 and math.abs(foot.Y - most) < 0.3
				-- One overhead is far from whoever looks: bigger.
				local scale = math.min(
					if isFloor then crystals.FLOOR_SCALE else crystals.HUNG_SCALE,
					(free - 3) / crystals.SIZE.Y
				)
				if scale < 0.8 then continue end
				local held = settle(foot, up, crystals.ROCK * scale)
				for _ = 1, 2 do
					if held or scale * 0.8 < 0.8 then break end
					scale *= 0.8
					held = settle(foot, up, crystals.ROCK * scale)
				end
				if not held then continue end
				foot = held
				-- Never where a drill comes through.
				local isCrowded = bores.IsOver(holes, foot.X, foot.Z, 7)
				for _, spot in spots do
					if (spot.Anchor.Position - foot).Magnitude < 11 then isCrowded = true end
				end
				if isCrowded then continue end
				local side = if math.abs(up.Y) > 0.5 then V(1, 0, 0) else V(0, 1, 0)
				-- A hair into the rock.
				local anchor = CFrame.fromMatrix(foot - up * 0.15, side:Cross(up) * -1, up) * CFrame.Angles(0, turn, 0)
				table.insert(spots, { Anchor = anchor, Scale = scale, IsHung = not isFloor })
				return true
			end
			return false
		end
		local lost = 0
		for index, box in crystalsWas do
			local low, high = box[1], box[2]
			if not grow((low + high) / 2, WAYS, index * 2.4) then
				lost += 1
			end
		end
		for index, at in HUNG_OVER do
			local ground = deckAt(at[1], at[2]) or FLOOR
			-- The roof is slabs: the nearest one there wide enough.
			local isHung = false
			for reach = 0, 12, 4 do
				for turn = 0, 7 do
					if isHung then break end
					local angle = turn * math.pi / 4
					local x, z = at[1] + math.cos(angle) * reach, at[2] + math.sin(angle) * reach
					isHung = grow(V(x, ground + 24, z), { V(0, 1, 0) }, index * 1.7)
				end
			end
			assert(isHung, `no roof to hang a crystal over {at[1]}, {at[2]}`)
		end
		-- In one order whatever the parts' was, so a slot keeps its look from build to build.
		table.sort(spots, function(a, b)
			local p, q = a.Anchor.Position, b.Anchor.Position
			return if math.abs(p.X - q.X) > 0.01 then p.X < q.X else p.Z < q.Z
		end)
		crystals.Lay(map, spots)
		local hung = 0
		for _, spot in spots do
			if spot.IsHung then
				hung += 1
			end
		end
		print(`crystals: {#spots - hung} on the floor, {hung} hung, {lost} of his with no room`)
	end

	-- The stalactite her shell hangs into in the Red Queen's fight (tools/maps/shell_clear.luau took it out of the built map).
	for _, piece in ceiling:GetDescendants() do
		if not piece:IsA("BasePart") then continue end
		local at = piece.CFrame.Position
		if math.max(math.abs(at.X + 38), math.abs(at.Z - 26)) > 6 or at.Y - piece.Size.Y / 2 > 52 then continue end
		piece:Destroy()
	end

	------------------------------------------------------------------------------------------------------------------
	-- The Spider Queen's (Maps.md 21): her den cut up into the roof, once all that hangs from it is hung, and her silk, which
	-- tools/maps/webs.py ties to this very rock: a build that moves any of it asks for that again.
	------------------------------------------------------------------------------------------------------------------
	do
		assert(den.Cut(ceiling) > 0, "her den cut nothing")
		local made = serde.decode("json", fs.readFile("tools/maps/dress/SpiderCave.silk.json"))
		local ready, waiting = {}, {}
		for _, piece in made.parts do
			local isSent = piece.mesh ~= "" and made.pictures[piece.picture or "silk"] ~= ""
			table.insert(if isSent then ready else waiting, piece)
		end
		silk.Lay(map, ready, made.pictures, nil, nil, made.packs)
		-- What is drawn from near, and from far or below High: never both.
		local near, far = 0, 0
		for _, piece in ready do
			local isFar, isAlways = string.sub(piece.name, -3) == "Far", string.sub(piece.name, 1, 7) == "Corners"
			if not isFar then near += piece.triangles end
			if isFar or isAlways then far += piece.triangles end
		end
		print(`silk: {#ready} meshes, {near} triangles near, {far} and its ropes as pictures`)
		for _, piece in waiting do
			print(`  SILK NOT UPLOADED: {piece.name}`)
		end
	end

	-- Dark rock behind every crack between his walls, where the sky showed.
	for _, wall in
		{
			{ -182, -178, -210, 146, -8, 92 },
			{ 184, 188, -210, 146, -8, 92 },
			{ -182, 188, -214, -210, -8, 92 },
			{ -182, 188, 146, 150, -8, 92 },
			{ -182, 188, -214, 150, 92, 96 },
			{ -182, 188, -214, 150, -12, -8 },
		}
	do
		part(
			backdrop,
			"Shell",
			V(wall[2] - wall[1], wall[6] - wall[5], wall[4] - wall[3]),
			CFrame.new((wall[1] + wall[2]) / 2, (wall[5] + wall[6]) / 2, (wall[3] + wall[4]) / 2),
			"CaveDeep"
		)
	end

	------------------------------------------------------------------------------------------------------------------
	-- The light: warm pools at his lanterns (the cold ones are the crystals' own). He had a wide light on an
	-- unseen part beside most lanterns, and they washed the whole cave pink. The Spider Queen's scenes are written over
	-- this brightness (Assets/cinematics/queen_story/game: export.py's LANTERN, stage.luau's).
	------------------------------------------------------------------------------------------------------------------
	for _, folder in { island, ceiling } do
		for _, piece in folder:GetDescendants() do
			if piece:IsA("PointLight") then piece:Destroy() end
		end
	end
	local function light(holder: any, color: any, range: number, brightness: number)
		local made = Instance.new("PointLight")
		made.Color, made.Range, made.Brightness, made.Shadows = color, range, brightness, false
		made.Parent = holder
	end
	for index = #things, 1, -1 do
		local thing = things[index]
		if thing.Root.Name == "lighting" then
			thing.Root:Destroy()
			table.remove(things, index)
			continue
		end
		local flame = thing.Root:FindFirstChild("light", true)
		if flame then light(flame, WARM, 36, 0.78) end
	end
	for _, piece in map:GetDescendants() do
		if not piece:IsA("BasePart") then continue end
		local size = piece.Size
		if math.min(size.X, size.Y, size.Z) < 1.3 and size.X * size.Y * size.Z < 20 then piece.CastShadow = false end
	end
	stall.Lay(map, stallLayout)
	print(
		`dressed: {#things} of his things standing, {#ceiling:GetChildren()} overhead, {#mosses} sheets of moss relaid`
	)
end
