-- The map's own floor in loose cells: blocks of it, each in the Material, MaterialVariant and Color (and, on the eruption's shelf, the picture) of the
-- ground under it, which come up out of the floor, lean, slide, fly and go down into it again. Nothing is cut: a block starts inside the floor it
-- is a copy of, and as deep as it will rise, so that what is seen is that floor pushed up. Whoever takes one moves it; all that moved are written
-- in one BulkMoveTo a frame. A block thrown (Throw) goes on by itself, bounces and sinks; one that comes down on lava goes into it. Drawn alone: the floor under every body stays what it was.
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)

local coreBlocks = {}

local UP = Vector3.yAxis

local Tune = table.freeze({
	-- Blocks out at once on High; below it as fxBudget's Share, never under LEAST of it.
	MOST = 420,
	LEAST = 0.3,
	-- A block is this much smaller than its cell, and its top lies this far under the floor's while it is down.
	GAP = 0.05,
	UNDER = 0.04,
	-- One thrown falls at this, bounces twice, keeps this much of its speed, lies for LIES and sinks.
	FALL = 82,
	BOUNCE = 0.3,
	SLIDE = 0.5,
	LIES = 0.7,
	SINKS = 5,
	-- Into lava it goes slower than it fell: this much of its speed is left, and it goes on down at so many studs a second, tipping over.
	WET = 0.16,
	WET_SINKS = 7,
	LOOKS = 5,
	LIES_NEAR = 34,
	SEEN = 200,
	-- A block whose side is nearer than this to the line from the player's eye to their body is drawn as if this share of nearView's reach away.
	-- They are big, and hang still there: seen through from this much further off than other loose pieces.
	NEAR = 1.6,
	BESIDE = 3.2,
	BETWEEN = 0.42,
})
local AWAY = CFrame.new(0, -400, 0)

-- One cell of the floor: what it wears and the middle of its top.
export type TCell = {
	At: Vector3,
	Color: Color3,
	Material: Enum.Material,
	Variant: string,
	-- The shelf's picture and where it is laid, nil on the map's own floor.
	Skin: Texture?,
	SkinU: number,
	SkinV: number,
}
export type TBlock = {
	Part: Part,
	Cell: TCell,
	Size: Vector3,
	-- Lying in the floor, flush with it.
	Rest: CFrame,
	Frame: CFrame,
	Faded: number,
	-- Its owner drew it hot (Light), not as its cell.
	IsLit: boolean,
}
type TThrown = {
	Block: TBlock,
	At: Vector3,
	Velocity: Vector3,
	Turn: CFrame,
	Axis: Vector3,
	Spin: number,
	Floor: number,
	Bounces: number,
	LiesUntil: number,
	-- In the lava, on its way under.
	IsIn: boolean,
}

local free: { Part } = {}
local out = 0
local made = 0
local home: Folder? = nil
local moved: { TBlock } = {}
local isMoved: { [TBlock]: boolean } = {}
local thrown: { TThrown } = {}
local clock = 0
local random = Random.new()
local parts: { BasePart } = {}
local frames: { CFrame } = {}

local function homeOf(): Folder
	local found = home
	if found and found.Parent then return found end
	local folder = Instance.new("Folder")
	folder.Name = "CoreBlocks"
	folder.Parent = Workspace
	home = folder
	return folder
end

local function newPart(): Part
	local part = Instance.new("Part")
	part.Name = "FloorBlock"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = AWAY
	part.Parent = homeOf()
	made += 1
	return part
end

-- The middle of the `size` cell of the floor's own grid that (x, z) is in: its studs run on over the block.
function coreBlocks.Snap(at: Vector3, size: number): Vector3
	return Vector3.new((math.floor(at.X / size) + 0.5) * size, at.Y, (math.floor(at.Z / size) + 0.5) * size)
end

-- What the floor is made of under `at`, nil over a drop and on bare lava.
function coreBlocks.Read(at: Vector3): TCell?
	local floor, part, shelf = coreGiantGround.Look(at + UP * 2)
	local of = shelf or part
	if not floor or not of then return nil end
	local skin = if shelf then shelf:FindFirstChildOfClass("Texture") else nil
	return {
		At = floor,
		Color = of.Color,
		Material = of.Material,
		Variant = of.MaterialVariant,
		Skin = skin,
		-- A Top face's picture hangs from its +X +Z corner.
		SkinU = if skin then skin.OffsetStudsU + of.Position.X + of.Size.X / 2 else 0,
		SkinV = if skin then skin.OffsetStudsV + of.Position.Z + of.Size.Z / 2 else 0,
	}
end

-- `color` a little lighter or darker (`by` at most), mostly lighter: fresh broken, and not one flat colour.
function coreBlocks.Toned(color: Color3, by: number): Color3
	local own = random:NextNumber(-by * 0.6, by)
	return if own > 0 then color:Lerp(Color3.new(1, 1, 1), own * 0.8) else color:Lerp(Color3.new(), -own)
end

local function capNow(): number
	return Tune.MOST * math.max(fxBudget.Share(), Tune.LEAST)
end

-- How many more may be out now, on this device.
function coreBlocks.Room(): number
	return math.max(math.floor(capNow()) - out, 0)
end

-- A block of `cell`, `size` with its height how deep it goes, lying unseen in the floor. nil where there are too many, or it is too far.
function coreBlocks.Take(cell: TCell, size: Vector3): TBlock?
	if out >= capNow() or not creatureFx.IsNear(cell.At, Tune.SEEN) then return nil end
	local part = table.remove(free) or newPart()
	out += 1
	local whole = Vector3.new(size.X - Tune.GAP, size.Y, size.Z - Tune.GAP)
	part.Size = whole
	part.Color = cell.Color
	part.Material = cell.Material
	part.MaterialVariant = cell.Variant
	local skin = cell.Skin
	if skin then
		local worn = skin:Clone()
		worn.OffsetStudsU = cell.SkinU - cell.At.X - whole.X / 2
		worn.OffsetStudsV = cell.SkinV - cell.At.Z - whole.Z / 2
		worn.Parent = part
	end
	local rest = CFrame.new(cell.At - UP * (whole.Y / 2 + Tune.UNDER))
	return { Part = part, Cell = cell, Size = whole, Rest = rest, Frame = AWAY, Faded = 0, IsLit = false }
end

-- Hot from now on: Neon, coloured by whoever holds it, and the pictures it puts on it.
function coreBlocks.Light(block: TBlock)
	block.IsLit = true
	block.Part.Material = Enum.Material.Neon
end

-- Its cell's own rock again, nothing on it.
function coreBlocks.Cool(block: TBlock)
	if not block.IsLit then return end
	block.IsLit = false
	local part, cell = block.Part, block.Cell
	part.Material, part.MaterialVariant, part.Color = cell.Material, cell.Variant, cell.Color
	for _, child in part:GetChildren() do
		child:Destroy()
	end
end

-- Where it is from this frame on.
function coreBlocks.Place(block: TBlock, frame: CFrame)
	block.Frame = frame
	if isMoved[block] then return end
	isMoved[block] = true
	table.insert(moved, block)
end

function coreBlocks.Free(block: TBlock)
	out -= 1
	if block.Faded > 0 then nearView.Write(block.Part, 0) end
	for _, child in block.Part:GetChildren() do
		child:Destroy()
	end
	coreBlocks.Place(block, AWAY)
	table.insert(free, block.Part)
end

-- Let go of where it is, at `velocity`: it falls, bounces, lies and sinks, and is free again by itself.
function coreBlocks.Throw(block: TBlock, velocity: Vector3, spin: number)
	local side = UP:Cross(velocity)
	local axis = (if side.Magnitude > 0.1 then side.Unit else Vector3.xAxis) + random:NextUnitVector() * 0.5
	table.insert(thrown, {
		Block = block,
		At = block.Frame.Position,
		Velocity = velocity,
		Turn = block.Frame.Rotation,
		Axis = axis.Unit,
		Spin = spin * random:NextNumber(0.7, 1.3),
		Floor = block.Cell.At.Y,
		Bounces = 0,
		LiesUntil = 0,
		IsIn = false,
	})
end

-- How many more may look for the floor under them this frame: the rest come down at the height they left.
local looks = 0
-- The player's eye, read once a frame.
local eyeNow = Vector3.zero

local function stepThrown(piece: TThrown, dt: number): boolean
	local block = piece.Block
	local half = math.min(block.Size.X, block.Size.Y, block.Size.Z) / 2
	if piece.IsIn then
		local goes = math.exp(-5 * dt)
		piece.Velocity = Vector3.new(
			piece.Velocity.X * goes,
			-Tune.WET_SINKS + (piece.Velocity.Y + Tune.WET_SINKS) * goes,
			piece.Velocity.Z * goes
		)
		piece.At += piece.Velocity * dt
		piece.Turn = CFrame.fromAxisAngle(piece.Axis, piece.Spin * dt) * piece.Turn
		coreBlocks.Place(block, CFrame.new(piece.At) * piece.Turn)
		return piece.At.Y < piece.Floor - block.Size.Magnitude / 2
	end
	if piece.LiesUntil > 0 then
		if clock < piece.LiesUntil then
			-- Lying still by the player's eye: asked of again, so it is seen through as it is on its way.
			if block.Faded > 0 or (piece.At - eyeNow).Magnitude < Tune.LIES_NEAR then
				coreBlocks.Place(block, block.Frame)
			end
			return false
		end
		piece.At -= UP * Tune.SINKS * dt
		coreBlocks.Place(block, CFrame.new(piece.At) * piece.Turn)
		return piece.At.Y < piece.Floor - block.Size.Magnitude / 2
	end
	piece.Velocity -= UP * Tune.FALL * dt
	piece.At += piece.Velocity * dt
	piece.Turn = CFrame.fromAxisAngle(piece.Axis, piece.Spin * dt) * piece.Turn
	if piece.Velocity.Y < 0 and piece.At.Y < piece.Floor + half + 6 and piece.Bounces == 0 then
		-- Down on other ground than it left.
		if looks > 0 then
			looks -= 1
			local _, floor = coreGiantGround.At(piece.At)
			if floor then piece.Floor = floor.Y end
		end
		piece.Bounces = 1
	end
	if piece.At.Y <= piece.Floor + half and piece.Velocity.Y < 0 then
		local top, isLava = coreLava.Under(piece.At.X, piece.At.Z)
		if isLava then
			piece.IsIn = true
			piece.Floor = top or piece.Floor
			piece.Velocity *= Tune.WET
			piece.Spin *= 0.25
			coreGiantLayers.Throw(Vector3.new(piece.At.X, piece.Floor + 0.4, piece.At.Z), UP, { { "Splash", 3 } })
			return false
		end
		piece.At = Vector3.new(piece.At.X, piece.Floor + half, piece.At.Z)
		piece.Bounces += 1
		piece.Spin *= 0.5
		piece.Velocity =
			Vector3.new(piece.Velocity.X * Tune.SLIDE, -piece.Velocity.Y * Tune.BOUNCE, piece.Velocity.Z * Tune.SLIDE)
		if piece.Bounces >= 4 then piece.LiesUntil = clock + Tune.LIES * random:NextNumber(0.6, 1.3) end
	end
	coreBlocks.Place(block, CFrame.new(piece.At) * piece.Turn)
	return false
end

-- Blocks made ahead of a fight, a few a call: true once `count` are.
function coreBlocks.Warm(count: number): boolean
	for _ = 1, 4 do
		if made >= math.min(count, capNow()) then return true end
		table.insert(free, newPart())
	end
	return false
end

-- Those out now.
function coreBlocks.Count(): number
	return out
end

-- Once a frame, after whoever moves some, `dt` of the enemies' time.
function coreBlocks.Step(dt: number)
	clock += dt
	if dt > 0 then
		looks, eyeNow = Tune.LOOKS, nearView.Eye()
		for index = #thrown, 1, -1 do
			local piece = thrown[index]
			if not stepThrown(piece, dt) then continue end
			coreBlocks.Free(piece.Block)
			thrown[index] = thrown[#thrown]
			thrown[#thrown] = nil
		end
	end
	if #moved == 0 then return end
	local eye = nearView.Eye()
	local camera = Workspace.CurrentCamera
	local look = if camera then camera.CFrame.LookVector else Vector3.zAxis
	local body = nearView.BodyAway() or 0
	-- Past this none of them is in the way of anything.
	local far = math.max(body, nearView.Reach(math.huge) * Tune.NEAR) + Tune.BESIDE
	table.clear(parts)
	table.clear(frames)
	for index, block in moved do
		parts[index] = block.Part
		frames[index] = block.Frame
		-- One flying past the lens is seen through.
		local off = block.Frame.Position - eye
		local away = off.Magnitude
		if away > far and block.Faded == 0 then continue end
		local reach = nearView.Reach(block.Size.Magnitude) * Tune.NEAR
		-- And one between the player's eye and their own body, wherever along the way.
		local ahead = off:Dot(look)
		if ahead > 0 and ahead < body and (off - look * ahead).Magnitude < Tune.BESIDE + block.Size.Magnitude * 0.4 then
			away = math.min(away, reach * Tune.BETWEEN)
		end
		if away < reach or block.Faded > 0 then block.Faded = nearView.Fade(block.Part, block.Faded, away, reach) end
		-- Neon seen through is a sheet of pure colour over the whole view: rock by the lens, for good.
		if block.Faded > 0 then coreBlocks.Cool(block) end
	end
	Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
	table.clear(moved)
	table.clear(isMoved)
end

-- All of it gone at once (the run over). Whoever holds one lets go of it first.
function coreBlocks.Clear()
	for _, piece in thrown do
		coreBlocks.Free(piece.Block)
	end
	table.clear(thrown)
end

return coreBlocks
