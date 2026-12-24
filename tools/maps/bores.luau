-- The holes a rock-roofed map has for what drills in and out (the pods, the upgrade pod, GOOBER; VFX.md 122): a shaft under
-- the floor and one over the roof at every place the map keeps for one (tools/maps/places.luau), each under Lids of the
-- rock's own look. The bake and the server see plain floor and plain roof: a client hides the Lids over a place as its drill
-- breaks through and shows the hole's own model (Assets/models/Events/BoreHole) in the shaft. The pods' places overlap (an
-- arrangement for each size of squad), so their shafts are one, its Lids cut along the edges of every hole that may open.
local roblox = require("@lune/roblox")
local kit = require("./kit")
local places = require("./places")

local Instance, Vector3, CFrame = roblox.Instance, roblox.Vector3, roblox.CFrame
local V = Vector3.new

local bores = {}

export type TBore = { Name: string, Kind: string, At: any, Half: number }

-- Half of each shaft (bore_hole.py's SHAFT), by what drills it: whole ground cells of 4 studs, whose edges lie 1 before a
-- multiple of 4, so its middle is on an odd stud 1 before one too.
local HALF = { Pod = 8, Upgrade = 8, Robot = 4 }
local CELL, EDGE = 4, -1
-- The roof's Lids are this thick. Where a cell round a shaft has its rock higher than the shaft's mouth, rock is laid there
-- from the mouth's height up FILL studs, a hair under what is beside it.
local LID, FILL, HAIR = 0.6, 12, 0.03

local function cellOf(at: number): number
	return math.round((at - EDGE) / CELL)
end

function bores.Read(list: { places.TPlace }): { TBore }
	local holes: { TBore } = {}
	for _, place in list do
		local kind = place.Name:match("^%a+") :: string
		local half = HALF[kind]
		for _, edge in { place.At.X - half, place.At.Z - half } do
			assert(math.abs(cellOf(edge) * CELL + EDGE - edge) < 0.01, `{place.Name} is not on the ground's cells`)
		end
		table.insert(holes, { Name = place.Name, Kind = kind, At = place.At, Half = half })
	end
	return holes
end

-- Whether (x, z) is within `past` of a hole's shaft.
function bores.IsOver(holes: { TBore }, x: number, z: number, past: number): boolean
	for _, one in holes do
		if math.abs(x - one.At.X) < one.Half + past and math.abs(z - one.At.Z) < one.Half + past then return true end
	end
	return false
end

type TShaft = { Name: string, Holes: { TBore }, Cells: { [number]: { [number]: string } }, Low: any, High: any }

-- The shafts: the pods' as one, every other hole its own. A cell's key is the holes over it.
local function shaftsOf(holes: { TBore }): { TShaft }
	local shafts, byName = {}, {}
	for _, one in holes do
		local name = if one.Kind == "Pod" then "Pods" else one.Name
		local shaft = byName[name]
		if not shaft then
			shaft = {
				Name = name,
				Holes = {},
				Cells = {},
				Low = V(math.huge, 0, math.huge),
				High = V(-math.huge, 0, -math.huge),
			}
			byName[name] = shaft
			table.insert(shafts, shaft)
		end
		table.insert(shaft.Holes, one)
		local x, z = cellOf(one.At.X - one.Half), cellOf(one.At.Z - one.Half)
		local wide = one.Half * 2 / CELL
		for cx = x, x + wide - 1 do
			shaft.Cells[cx] = shaft.Cells[cx] or {}
			for cz = z, z + wide - 1 do
				shaft.Cells[cx][cz] = `{shaft.Cells[cx][cz] or ""} {one.Name}`
			end
		end
		shaft.Low = V(math.min(shaft.Low.X, x), 0, math.min(shaft.Low.Z, z))
		shaft.High = V(math.max(shaft.High.X, x + wide - 1), 0, math.max(shaft.High.Z, z + wide - 1))
	end
	return shafts
end

local function sweepCells(cells: any, shaft: TShaft, past: number, lay: (any, number, number, number, number) -> ())
	kit.Sweep(cells, shaft.Low.X - past, shaft.High.X + past, shaft.Low.Z - past, shaft.High.Z + past, lay)
end

-- `shaft` shut by Lids from `bottom` up, one for each run of cells under the same holes.
local function lidsOver(parent: any, shaft: TShaft, like: any?, bottom: number, ink: string)
	sweepCells(shaft.Cells, shaft, 0, function(_, x0, x1, z0, z1)
		local wide, deep = (x1 - x0 + 1) * CELL, (z1 - z0 + 1) * CELL
		local lid = kit.Part(
			parent,
			"Lid",
			V(wide, LID, deep),
			CFrame.new(x0 * CELL + EDGE + wide / 2, bottom + LID / 2, z0 * CELL + EDGE + deep / 2),
			ink,
			{ Solid = true, Shade = false }
		)
		if like then
			lid.Color, lid.Material, lid.MaterialVariant = like.Color, like.Material, like.MaterialVariant
		end
	end)
end

-- The holes in the floor, whose cells the dressing has left out of its ground: their Lids, in the map's Bores folder.
function bores.Floor(map: any, holes: { TBore }, ink: string)
	local folder = Instance.new("Folder")
	folder.Name = "Bores"
	folder.Parent = map
	for _, shaft in shaftsOf(holes) do
		lidsOver(folder, shaft, nil, shaft.Holes[1].At.Y - LID, ink)
	end
end

-- The holes in the roof: every part of `ceiling` over a shaft is cut round it, and Lids shut it.
function bores.Roof(ceiling: any, holes: { TBore }, boundsOf: (any) -> (any, any))
	local folder = Instance.new("Folder")
	folder.Name = "Bores"
	for _, shaft in shaftsOf(holes) do
		local x0, x1 = shaft.Low.X * CELL + EDGE, (shaft.High.X + 1) * CELL + EDGE
		local z0, z1 = shaft.Low.Z * CELL + EDGE, (shaft.High.Z + 1) * CELL + EDGE
		local over = {}
		for _, piece in ceiling:GetDescendants() do
			if not piece:IsA("BasePart") then continue end
			local from, to = boundsOf(piece)
			if from.X >= x1 + CELL or to.X <= x0 - CELL or from.Z >= z1 + CELL or to.Z <= z0 - CELL then continue end
			table.insert(over, { Piece = piece, From = from, To = to })
		end
		-- The lowest rock over (x, z), and its slab.
		local function roofAt(x: number, z: number): (number, any?)
			local roof, slab = math.huge, nil
			for _, one in over do
				local isOver = one.From.X < x and one.To.X > x and one.From.Z < z and one.To.Z > z
				if isOver and one.From.Y < roof then
					roof, slab = one.From.Y, one.Piece
				end
			end
			return roof, slab
		end
		local roof, slab = math.huge, nil
		for _, one in shaft.Holes do
			-- A hair off its middle: two slabs may meet right over it.
			local height, piece = roofAt(one.At.X + 0.1, one.At.Z + 0.1)
			assert(piece, `no roof over the hole {one.Name}`)
			if height < roof then
				roof, slab = height, piece
			end
		end

		-- Kept: the slab itself is cut away below.
		slab = slab:Clone()

		-- The cells round it whose rock is higher than its mouth.
		local around = {}
		for cx = shaft.Low.X - 1, shaft.High.X + 1 do
			around[cx] = {}
			for cz = shaft.Low.Z - 1, shaft.High.Z + 1 do
				if shaft.Cells[cx] and shaft.Cells[cx][cz] then continue end
				local isBeside = false
				for ax = cx - 1, cx + 1 do
					for az = cz - 1, cz + 1 do
						if shaft.Cells[ax] and shaft.Cells[ax][az] then isBeside = true end
					end
				end
				if not isBeside then continue end
				local x, z = cx * CELL + EDGE, cz * CELL + EDGE
				for _, corner in { { 0.1, 0.1 }, { 3.9, 0.1 }, { 0.1, 3.9 }, { 3.9, 3.9 }, { 2, 2 } } do
					if roofAt(x + corner[1], z + corner[2]) > roof + 0.05 then around[cx][cz] = "Fill" end
				end
			end
		end

		for _, one in over do
			local piece, from, to = one.Piece, one.From, one.To
			-- Its cells left standing: cut along the shaft's cells, and the runs laid as boxes.
			local isCut = false
			local xs, zs = { from.X, to.X }, { from.Z, to.Z }
			local function add(list: { number }, low: number, high: number, first: number, last: number)
				for cell = first, last + 1 do
					local at = cell * CELL + EDGE
					if at > low + 0.05 and at < high - 0.05 then table.insert(list, at) end
				end
				table.sort(list)
			end
			add(xs, from.X, to.X, shaft.Low.X, shaft.High.X)
			add(zs, from.Z, to.Z, shaft.Low.Z, shaft.High.Z)
			local kept = {}
			for i = 1, #xs - 1 do
				kept[i] = {}
				for j = 1, #zs - 1 do
					local cx = math.floor(((xs[i] + xs[i + 1]) / 2 - EDGE) / CELL)
					local cz = math.floor(((zs[j] + zs[j + 1]) / 2 - EDGE) / CELL)
					if shaft.Cells[cx] and shaft.Cells[cx][cz] then
						isCut = true
					else
						kept[i][j] = "Rock"
					end
				end
			end
			if not isCut then continue end
			assert(
				math.abs(piece.CFrame.UpVector.Y) > 0.999 or math.abs(piece.CFrame.UpVector.Y) < 0.001,
				"a leaning roof"
			)
			kit.Sweep(kept, 1, #xs - 1, 1, #zs - 1, function(_, i0, i1, j0, j1)
				local ax, bx, az, bz = xs[i0], xs[i1 + 1], zs[j0], zs[j1 + 1]
				local made = piece:Clone()
				made.Size = V(bx - ax, to.Y - from.Y, bz - az)
				made.CFrame = CFrame.new((ax + bx) / 2, (from.Y + to.Y) / 2, (az + bz) / 2)
				made.Parent = piece.Parent
			end)
			piece:Destroy()
		end
		sweepCells(around, shaft, 1, function(_, i0, i1, j0, j1)
			local wide, deep = (i1 - i0 + 1) * CELL, (j1 - j0 + 1) * CELL
			local made = slab:Clone()
			made.Name = "Fill"
			made.Size = V(wide, FILL, deep)
			made.CFrame = CFrame.new(i0 * CELL + EDGE + wide / 2, roof - HAIR + FILL / 2, j0 * CELL + EDGE + deep / 2)
			made.Parent = folder
		end)
		lidsOver(folder, shaft, slab, roof, "CaveWall")
	end
	folder.Parent = ceiling
end

return bores
