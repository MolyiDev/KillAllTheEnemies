-- The Game place's Baseplate map baked into ArenaCore.Nav as ArenaCore.Bake would, its rays worked out on the map's
-- blocks and wedges (turned about Y only: all it has), for the headless checks that run something on a real map
-- (boulder_map.luau, stairs.luau). Takes the harness and a saved Game place (Studio's Save to File, or Open Cloud's
-- asset delivery: tools/studio_mcp.py's download_asset).
local fs = require("@lune/fs")
local roblox = require("@lune/roblox")

return function(H: any, place: string): any
	local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")

	-- The map's solid parts: blocks and wedges turned about Y only (all the Baseplate has), its Caps left out as the bake
	-- leaves them.
	type TSolid = {
		CFrame: any,
		Size: any,
		IsWedge: boolean,
		IsBlocker: boolean,
		MinX: number,
		MaxX: number,
		MinZ: number,
		MaxZ: number,
		MinY: number,
	}
	local game = roblox.deserializePlace(fs.readFile(place))
	local map = game:GetService("ServerStorage").Maps.Baseplate
	local solids: { TSolid } = {}
	for _, part in map:GetDescendants() do
		if not part:IsA("BasePart") or not part.CanCollide then continue end
		if part:FindFirstAncestor("Caps") then continue end
		local cframe, size = part.CFrame, part.Size
		assert(
			math.abs(cframe.UpVector.Y) > 0.999,
			part:GetFullName() .. " is tilted: only turns about Y are baked here"
		)
		local extentX = math.abs(cframe.RightVector.X) * size.X / 2 + math.abs(cframe.LookVector.X) * size.Z / 2
		local extentZ = math.abs(cframe.RightVector.Z) * size.X / 2 + math.abs(cframe.LookVector.Z) * size.Z / 2
		local position = cframe.Position
		table.insert(solids, {
			CFrame = cframe,
			Size = size,
			IsWedge = part:IsA("WedgePart"),
			IsBlocker = part:FindFirstAncestor("Blockers") ~= nil,
			MinX = position.X - extentX,
			MaxX = position.X + extentX,
			MinZ = position.Z - extentZ,
			MaxZ = position.Z + extentZ,
			MinY = position.Y - size.Y / 2,
		})
	end

	-- The top of `solid` over (x, z), nil when it is not over it. A wedge rises toward its local +Z.
	local function topOver(solid: TSolid, x: number, z: number): number?
		local here = solid.CFrame:PointToObjectSpace(roblox.Vector3.new(x, solid.CFrame.Position.Y, z))
		local size = solid.Size
		if math.abs(here.X) > size.X / 2 or math.abs(here.Z) > size.Z / 2 then return nil end
		if not solid.IsWedge then return solid.MinY + size.Y end
		return solid.MinY + size.Y * (here.Z / size.Z + 0.5)
	end

	local minX, maxX, minZ, maxZ = math.huge, -math.huge, math.huge, -math.huge
	for _, solid in solids do
		if not solid.IsBlocker then continue end
		minX, maxX = math.min(minX, solid.MinX), math.max(maxX, solid.MaxX)
		minZ, maxZ = math.min(minZ, solid.MinZ), math.max(maxZ, solid.MaxZ)
	end
	local CELL = ArenaCore.CELL_SIZE
	local CLEARANCE = ArenaCore.CLEARANCE
	local width = math.ceil((maxX - minX) / CELL) + 1
	local depth = math.ceil((maxZ - minZ) / CELL) + 1
	local originX = (minX + maxX) / 2 - (width - 1) * CELL / 2
	local originZ = (minZ + maxZ) / 2 - (depth - 1) * CELL / 2

	-- Whether anything solid stands in the box the bake tests above a floor under another one (its footprint's bounds).
	local function isBoxFilled(x: number, z: number, lowY: number, highY: number): boolean
		local half = CELL * 0.4
		for _, solid in solids do
			if solid.IsBlocker then continue end
			if x + half <= solid.MinX or x - half >= solid.MaxX or z + half <= solid.MinZ or z - half >= solid.MaxZ then
				continue
			end
			local top = topOver(solid, x, z) or solid.MinY + solid.Size.Y
			if highY > solid.MinY and lowY < top then return true end
		end
		return false
	end

	-- Each column's floors, highest first, as the bake's rays find them: a ray from inside a part goes on through it.
	local floors = table.create(width * depth)
	local hits = {}
	for cz = 0, depth - 1 do
		for cx = 0, width - 1 do
			local x, z = originX + cx * CELL, originZ + cz * CELL
			table.clear(hits)
			for _, solid in solids do
				local top = topOver(solid, x, z)
				if top then table.insert(hits, { Y = top, IsBlocker = solid.IsBlocker }) end
			end
			table.sort(hits, function(a, b)
				return a.Y > b.Y
			end)
			local column = {}
			local ceilingY = math.huge
			for _, hit in hits do
				if #column >= ArenaCore.MAX_LAYERS or hit.IsBlocker then break end
				local y = hit.Y
				local isFloor = ceilingY - y >= CLEARANCE
				if isFloor and ceilingY ~= math.huge then
					isFloor = not isBoxFilled(x, z, y + 0.3, y + CLEARANCE - 0.3)
				end
				if isFloor then table.insert(column, y) end
				ceilingY = y
			end
			floors[cz * width + cx + 1] = column
		end
	end
	ArenaCore.Nav = ArenaCore.Build(width, depth, CELL, originX, originZ, floors)
	return ArenaCore.Nav
end
