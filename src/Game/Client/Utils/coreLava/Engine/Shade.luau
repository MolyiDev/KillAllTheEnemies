-- The lava giving way under a warning: while one lies on it, the crust under it is closed and dark, so the red is read on
-- black instead of on orange. Laid between the lava and the warning, cell by cell of the lava's own grid (all the lava the
-- shape touches), with the same skin at the same place as the lava's: its plates grow shut and open again. The warning
-- itself is never touched. Nothing is stepped while none is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TelegraphCore = require(ReplicatedStorage.Shared.Core.TelegraphCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)

local Shade = {}

-- Closing and opening: seconds, and how many steps are written.
local EASE, STEPS = 0.15, 5
-- Over the lava, under the warning's own lift (floorWarning's 0.05).
local LIFT = 0.03
-- And down its sides, this far out of them: a step of the lava shows a side as bright as its top.
local DEEP, OUT = 2.4, 0.04
-- A cell is taken from this near the shape: half its diagonal, so all that is under the shape.
local REACH = coreField.CELL * 0.7072
-- A warning lies on lava this far over or under its centre (a pit's steps), not on a deck above it.
local HEIGHT = 5
-- Pieces up at once, for every warning together.
local MOST = 240

type TPiece = { Part: Part, Skin: Texture, X1: number, Z1: number }
type TShade = { Pieces: { TPiece }, Closed: number, Shown: number, IsLeaving: boolean }

local home: Instance? = nil
local shades: { [any]: TShade } = {}
-- Those opening again: their warning's id may already be another's.
local leaving: { TShade } = {}
local pool: { TPiece } = {}
local count = 0
local drifted = -1

local reusableRuns: { number } = {}

local function takePiece(): TPiece
	local kept = table.remove(pool)
	if kept then return kept end
	local part = Pour.NewPart("Shade", Vector3.one)
	part.Material = Enum.Material.Neon
	part.Color = Tune.SHUT
	local skin = Instance.new("Texture")
	skin.Face = Enum.NormalId.Top
	skin.Texture = Tune.IMAGES.Low
	skin.StudsPerTileU, skin.StudsPerTileV = Pour.SKIN, Pour.SKIN
	skin.Parent = part
	return { Part = part, Skin = skin, X1 = 0, Z1 = 0 }
end

local function free(shade: TShade)
	for _, piece in shade.Pieces do
		piece.Part.Parent = nil
		table.insert(pool, piece)
	end
	count -= #shade.Pieces
end

local function paint(shade: TShade, step: number)
	if step == shade.Shown then return end
	shade.Shown = step
	for _, piece in shade.Pieces do
		piece.Part.Transparency = 1 - step / STEPS
		piece.Skin.Transparency = 1 - step / STEPS
	end
end

-- The lava's cells under the shape as boxes: runs along X, one laid on the last where they are of one width and height
-- (x0, x1, z0, z1, y each).
local function gather(
	lavaAt: (x: number, z: number) -> number?,
	kind: number,
	center: Vector3,
	yaw: number,
	size: number,
	width: number
)
	table.clear(reusableRuns)
	local cell = coreField.CELL
	local cos, sin = math.cos(yaw), math.sin(yaw)
	local bx0, bx1, bz0, bz1 = TelegraphCore.Bounds(kind, size, width)
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for corner = 0, 3 do
		local x, z = if corner % 2 == 0 then bx0 else bx1, if corner < 2 then bz0 else bz1
		local wx, wz = center.X + x * cos + z * sin, center.Z - x * sin + z * cos
		x0, x1, z0, z1 = math.min(x0, wx), math.max(x1, wx), math.min(z0, wz), math.max(z1, wz)
	end
	x0, z0 = coreField.CellFrom(x0), coreField.CellFrom(z0)
	local distance = TelegraphCore.Distance
	for z = z0, z1, cell do
		local from, top = nil :: number?, 0
		for x = x0, x1 + cell, cell do
			local mx, mz = x + cell / 2, z + cell / 2
			local dx, dz = mx - center.X, mz - center.Z
			local y = nil
			if distance(kind, size, width, dx * cos - dz * sin, dx * sin + dz * cos) <= REACH then
				y = lavaAt(mx, mz)
				if y and math.abs(y - center.Y) > HEIGHT then y = nil end
			end
			if from and y ~= top then
				-- Onto the row before's, where it is the same.
				local isLaid = false
				for r = 1, #reusableRuns, 5 do
					if
						reusableRuns[r] == from
						and reusableRuns[r + 1] == x
						and reusableRuns[r + 3] == z
						and reusableRuns[r + 4] == top
					then
						reusableRuns[r + 3] = z + cell
						isLaid = true
						break
					end
				end
				if not isLaid then
					local at = #reusableRuns
					reusableRuns[at + 1], reusableRuns[at + 2], reusableRuns[at + 3] = from, x, z
					reusableRuns[at + 4], reusableRuns[at + 5] = z + cell, top
				end
				from = nil
			end
			if y and not from then
				from, top = x, y
			end
		end
	end
end

function Shade.Start(folder: Instance)
	home = folder
end

-- The lava under warning `id` (its shape as TelegraphCore.Distance takes it) shut until Open; `lavaAt` is its bare top at a place.
function Shade.Close(
	lavaAt: (x: number, z: number) -> number?,
	clock: number,
	id: any,
	kind: number,
	center: Vector3,
	yaw: number,
	size: number,
	width: number
)
	Shade.Open(id)
	gather(lavaAt, kind, center, yaw, size, width)
	local pieces = {}
	for r = 0, #reusableRuns - 5, 5 do
		if count >= MOST then break end
		count += 1
		local x0, x1, z0 = reusableRuns[r + 1], reusableRuns[r + 2], reusableRuns[r + 3]
		local z1, top = reusableRuns[r + 4], reusableRuns[r + 5]
		local piece = takePiece()
		piece.X1, piece.Z1 = x1, z1
		piece.Part.Size = Vector3.new(x1 - x0 + OUT * 2, DEEP, z1 - z0 + OUT * 2)
		piece.Part.CFrame = CFrame.new((x0 + x1) / 2, top + LIFT - DEEP / 2, (z0 + z1) / 2)
		Pour.LaySkin(piece.Skin, x1, z1, clock)
		table.insert(pieces, piece)
	end
	if #pieces == 0 then return end
	local shade: TShade = { Pieces = pieces, Closed = 0, Shown = -1, IsLeaving = false }
	paint(shade, 0)
	for _, piece in pieces do
		piece.Part.Parent = home
	end
	shades[id] = shade
end

function Shade.Open(id: any)
	local shade = shades[id]
	if not shade then return end
	shades[id] = nil
	shade.IsLeaving = true
	table.insert(leaving, shade)
end

local function stepShade(shade: TShade, clock: number, dt: number, isDrifting: boolean)
	local by = dt / EASE
	shade.Closed = math.clamp(shade.Closed + if shade.IsLeaving then -by else by, 0, 1)
	paint(shade, math.round(shade.Closed * STEPS))
	if not isDrifting then return end
	for _, piece in shade.Pieces do
		Pour.LaySkin(piece.Skin, piece.X1, piece.Z1, clock)
	end
end

function Shade.Step(clock: number, dt: number)
	if count == 0 then return end
	-- With the lava's skin, which moves a pixel at a time.
	local drift = Pour.DriftAt(clock)
	local isDrifting = drift ~= drifted
	drifted = drift
	for _, shade in shades do
		stepShade(shade, clock, dt, isDrifting)
	end
	for index = #leaving, 1, -1 do
		local shade = leaving[index]
		stepShade(shade, clock, dt, isDrifting)
		if shade.Closed > 0 then continue end
		free(shade)
		leaving[index] = leaving[#leaving]
		leaving[#leaving] = nil
	end
end

-- Whether a warning has (x, z) shut: nothing comes up through it.
function Shade.Covers(x: number, z: number): boolean
	for _, shade in shades do
		for _, piece in shade.Pieces do
			local at, size = piece.Part.Position, piece.Part.Size
			if math.abs(x - at.X) < size.X / 2 + 1 and math.abs(z - at.Z) < size.Z / 2 + 1 then return true end
		end
	end
	return false
end

function Shade.Clear()
	for _, shade in shades do
		free(shade)
	end
	for _, shade in leaving do
		free(shade)
	end
	table.clear(shades)
	table.clear(leaving)
	for _, piece in pool do
		Bin.Throw(piece.Part)
	end
	table.clear(pool)
	home, count = nil, 0
end

return Shade
