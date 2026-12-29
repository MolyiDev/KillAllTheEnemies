-- The floor jumping under the crystal giant's hand: its own cells cut into the blocks its studs lie on (rockCut), thrown up a hand's
-- height by the blow as it runs out through them, falling back a little out of true with the light of the lava in the cracks, and closed
-- up again once it has cooled. On what the eruption has laid over the floor (his shelf of cooled rock) nothing is cut: its blocks
-- break up out of it, and go down into it again. Drawn alone: the floor under every body stays what it was.
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local rockCut = require(script.Parent.rockCut)

local coreGiantFloor = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	TILE = 2,
	THICK = 1.6,
	GAP = 0.06,
	-- Up by HIGH at the blow's middle, less to its edge, each its own by OWN; the blow runs out this fast. They fall at FALL and hop once
	-- more, HOP of the first.
	HIGH = 3.4,
	OWN = 0.45,
	RUNS = 60,
	FALL = 62,
	HOP = 0.2,
	SPIN = 0.55,
	-- How they lie after: this far out of the floor or into it, turned by this at most.
	OFF = 0.16,
	TURNED = 0.07,
	-- The cracks' light goes out over COOLS; the floor is whole again after MENDS, in MEND seconds.
	COOLS = 3.2,
	MENDS = 6,
	MEND = 0.6,
	-- At most this many broken at once, none past this from what the camera looks at.
	MOST = 3,
	SEEN = 120,
})
-- How proud of the shelf its blocks lie, and its light between them; not lit before the blow has run out through them.
local PROUD, GLOWS, GLOWS_AT = 0.42, 0.1, 0.13
-- They lie rougher than what falls back into its own hole.
local ROUGH = 1.9
-- How far over or under the blow the shelf may stand and still be struck.
local SLOPE = 0.6
local HOT, COLD = Color3.fromRGB(255, 128, 34), Color3.fromRGB(40, 26, 26)
-- Nearer the eye on the shelf, so deeper: bright, it reads as a tile of its own.
local EMBER = Color3.fromRGB(232, 96, 20)
local STEPS = 14

type TTile = {
	Part: Part,
	Rest: Vector3,
	High: number,
	From: number,
	Air: number,
	Axis: Vector3,
	Spin: number,
	Off: CFrame,
}
type TJump = {
	-- What was cut out of the map's floor, nil on the shelf; where it is.
	Cut: rockCut.TCut?,
	At: Vector3,
	Folder: Folder,
	Tiles: { TTile },
	Beds: { Part },
	StartsAt: number,
	Lit: number,
	IsStill: boolean,
	IsLit: boolean,
}

local jumps: { TJump } = {}
local clock = 0
local random = Random.new()
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function shut(index: number)
	local jump = table.remove(jumps, index) :: TJump
	if jump.Cut then rockCut.Shut(jump.Cut) end
	jump.Folder:Destroy()
end

-- `block` of the shelf wears what `shelf` does at `at`, its picture running on over it.
local function wear(block: Part, shelf: BasePart?, at: Vector3)
	if not shelf then return end
	block.Color = shelf.Color
	local skin = shelf:FindFirstChildOfClass("Texture")
	if not skin then return end
	local worn = skin:Clone()
	-- A Top face's picture hangs from its +X +Z corner.
	worn.OffsetStudsU = skin.OffsetStudsU + shelf.Position.X + shelf.Size.X / 2 - at.X - block.Size.X / 2
	worn.OffsetStudsV = skin.OffsetStudsV + shelf.Position.Z + shelf.Size.Z / 2 - at.Z - block.Size.Z / 2
	worn.Parent = block
end

local function isLevel(at: Vector3, half: number): boolean
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local _, floor = coreGiantGround.At(at + Vector3.new(x * (half + 0.5), 0, z * (half + 0.5)))
			if not floor or math.abs(floor.Y - at.Y) > 0.15 then return false end
		end
	end
	return true
end

-- The floor round `at` struck: `half` studs each way of it (whole tiles), `size` 1 the hardest. False where it cannot be cut (its owner
-- throws its own rubble there).
function coreGiantFloor.Jump(at: Vector3, half: number, size: number): boolean
	local arena = Workspace:FindFirstChild("Arena")
	if not arena or not creatureFx.IsNear(at, Tune.SEEN) then return false end
	-- Its edges on the ground's own cells, so the studs run on.
	local spot = Vector3.new(math.round(at.X / 2) * 2, at.Y, math.round(at.Z / 2) * 2)
	local isLaid = coreGiantGround.IsLaid(at)
	for _, jump in jumps do
		local off = (jump.At - spot) * Vector3.new(1, 0, 1)
		if math.max(math.abs(off.X), math.abs(off.Z)) < half * 2 then return isLaid end
	end
	-- As wide as the floor is level there: over a ledge its cells would hang open on their side.
	local wide = half
	while not isLaid and wide > 3 and not isLevel(spot, wide) do
		wide -= 2
	end
	half = wide
	local cut = if not isLaid and isLevel(spot, half)
		then rockCut.Plan(rockCut.GroundsOf(arena), spot, half, Tune.THICK + 1, false)
		else nil
	if not cut and not isLaid then return false end
	if #jumps >= Tune.MOST then shut(1) end
	if cut then rockCut.Open(cut) end

	local like: BasePart? = if cut then cut.Like else coreGiantGround.ShelfPart(at) or coreGiantGround.ShelfPart(spot)
	if not like then return isLaid end
	local folder = Instance.new("Folder")
	folder.Name = "CoreGiantFloor"
	local floor = Vector3.new(spot.X, if cut then cut.Face else spot.Y - 0.03, spot.Z)
	local count = half * 2 / Tune.TILE
	local tiles = table.create(count * count)
	local rough = if cut then 1 else ROUGH
	for x = 1, count do
		for z = 1, count do
			local off = Vector3.new((x - 0.5) * Tune.TILE - half, 0, (z - 0.5) * Tune.TILE - half)
			local rises = 0
			if isLaid then
				-- Of the shelf alone: over a bay of the lava, and past its edge, there is none of it.
				local top = coreGiantGround.ShelfAt(spot + off)
				if not top or math.abs(top - spot.Y) > SLOPE then continue end
				rises = top - spot.Y
			end
			local far = off.Magnitude / (half * 1.2)
			local high = Tune.HIGH * size * math.max(1 - far * far, 0.04) * (1 + Tune.OWN * random:NextNumber(-1, 1))
			local part = newPart("Block", Vector3.new(Tune.TILE - Tune.GAP, Tune.THICK, Tune.TILE - Tune.GAP))
			part.Material, part.MaterialVariant, part.Color = like.Material, like.MaterialVariant, like.Color
			if isLaid then wear(part, coreGiantGround.ShelfPart(spot + off), spot + off) end
			local rest = floor + off + UP * (rises - Tune.THICK / 2)
			part.CFrame = CFrame.new(rest)
			part.Parent = folder
			local share = math.max(1 - far, 0.15)
			table.insert(tiles, {
				Part = part,
				Rest = rest,
				High = high,
				From = off.Magnitude / Tune.RUNS,
				Air = 2 * math.sqrt(2 * high / Tune.FALL),
				Axis = if off.Magnitude > 0.1
					then (UP:Cross(off.Unit) + random:NextUnitVector() * 0.6).Unit
					else Vector3.xAxis,
				Spin = random:NextNumber(0.4, 1) * Tune.SPIN,
				Off = CFrame.new(0, random:NextNumber(-1, 1) * Tune.OFF * share * rough, 0) * CFrame.fromAxisAngle(
					random:NextUnitVector(),
					random:NextNumber(-1, 1) * Tune.TURNED * share * rough
				),
			})
		end
	end
	local beds: { Part } = {}
	local function newBed(extent: Vector3, middle: Vector3)
		local bed = newPart("Bed", extent)
		bed.Material = Enum.Material.Neon
		bed.Color = if cut then HOT else EMBER
		bed.CFrame = CFrame.new(middle)
		bed.Parent = folder
		table.insert(beds, bed)
	end
	if cut then
		-- The floor's own rock under the blocks (a cell at a ledge is open on its side), and the light lying on it, short of every edge.
		local deep = math.max(cut.Face - (cut.Like.Position.Y - cut.Like.Size.Y / 2) - Tune.THICK - 0.4, 0.4)
		local rock = newPart("Rock", Vector3.new(half * 2, deep, half * 2))
		rock.Material, rock.MaterialVariant, rock.Color = like.Material, like.MaterialVariant, like.Color
		rock.CFrame = CFrame.new(floor - UP * (Tune.THICK + 0.4 + deep / 2))
		rock.Parent = folder
		newBed(Vector3.new(half * 2 - 0.8, 0.1, half * 2 - 0.8), floor - UP * (Tune.THICK + 0.38))
	else
		-- On the shelf it lies under each row of them but the outer ones: those jump clear of it, and it would lie there bare.
		for x = 2, count - 1 do
			local first, last = math.huge, -math.huge
			local side = floor.X + (x - 0.5) * Tune.TILE - half
			for _, tile in tiles do
				if math.abs(tile.Rest.X - side) > 0.1 then continue end
				first, last = math.min(first, tile.Rest.Z), math.max(last, tile.Rest.Z)
			end
			if last - first < 2 * Tune.TILE then continue end
			newBed(
				Vector3.new(Tune.TILE, 0.1, last - first - Tune.TILE),
				Vector3.new(side, floor.Y + GLOWS, (first + last) / 2)
			)
		end
		for _, bed in beds do
			bed.Transparency = 1
		end
	end
	folder.Parent = Workspace
	table.insert(jumps, {
		Cut = cut,
		At = spot,
		Folder = folder,
		Tiles = tiles,
		Beds = beds,
		StartsAt = clock,
		Lit = STEPS,
		IsStill = false,
		IsLit = false,
	})
	return true
end

local function stepJump(jump: TJump): boolean
	local since = clock - jump.StartsAt
	if not jump.Cut and not jump.IsLit and since >= GLOWS_AT then
		jump.IsLit = true
		for _, bed in jump.Beds do
			bed.Transparency = 0
		end
	end
	local lit = math.ceil(math.clamp(1 - since / Tune.COOLS, 0, 1) * STEPS)
	if lit ~= jump.Lit then
		jump.Lit = lit
		local color = COLD:Lerp(if jump.Cut then HOT else EMBER, (lit / STEPS) ^ 1.3)
		for _, bed in jump.Beds do
			bed.Color = color
			-- Out before the blocks go down again: it lies over the shelf, and would be left there black.
			if not jump.Cut and lit == 0 then bed.Transparency = 1 end
		end
	end
	local mend = math.clamp((since - Tune.MENDS) / Tune.MEND, 0, 1)
	if mend >= 1 then return true end
	if jump.IsStill and mend == 0 then return false end

	table.clear(parts)
	table.clear(frames)
	local isStill = true
	for index, tile in jump.Tiles do
		local age = since - tile.From
		parts[index] = tile.Part
		if age <= 0 then
			frames[index] = CFrame.new(tile.Rest)
			isStill = false
			continue
		end
		local air = tile.Air
		local hopAir = air * math.sqrt(Tune.HOP)
		local high, turn, settled = 0, 0, 1
		if age < air then
			local u = age / air
			high, turn, settled = 4 * tile.High * u * (1 - u), tile.Spin * math.sin(math.pi * u), u
			isStill = false
		elseif age < air + hopAir then
			local u = (age - air) / hopAir
			high = 4 * tile.High * Tune.HOP * u * (1 - u)
			isStill = false
		end
		if not jump.Cut then
			high += PROUD * settled * (1 - mend)
		end
		local off = CFrame.identity:Lerp(tile.Off, settled * (1 - mend))
		frames[index] = CFrame.new(tile.Rest + UP * high) * CFrame.fromAxisAngle(tile.Axis, turn) * off
	end
	jump.IsStill = isStill
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	return false
end

-- Once a frame, `dt` of the enemies' time.
function coreGiantFloor.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	for index = #jumps, 1, -1 do
		if stepJump(jumps[index]) then shut(index) end
	end
end

-- Whole again at once (the run over).
function coreGiantFloor.Clear()
	for index = #jumps, 1, -1 do
		shut(index)
	end
end

return coreGiantFloor
