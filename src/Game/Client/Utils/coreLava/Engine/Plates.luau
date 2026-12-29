-- The floor in great plates (the field's Plates, stage 3): the ground comes apart into ten of them, each many of the map's own blocks that move as one. A plate
-- jars, is driven up out of the ground by what is under it, goes over past how it will lie and swings back, slower each time, its edges shedding dust and
-- bricks; one after another out from the great pool, so the whole floor is seen to move. The server's lie at rest from the first: what is drawn swings about
-- that by a stud or so and nobody is thrown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Pace = require(script.Parent.Pace)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Plates = {}

local UP = Vector3.yAxis
-- What comes off its blocks as it gives: dust from so many of them.
local MOST = 7

type TDrawn = { Plate: coreField.TPlate, Parts: { BasePart }, HasGiven: boolean }

local folder: Instance? = nil
local plates: { TDrawn } = {}
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}
local mayFloat: (TDrawn) -> ()

-- The light of what lies under them along their feet, less of it where no lava lies at it: so thick, so high over what is there, and how far through the plate's coming it lights.
local FOOT_THICK, FOOT_HIGH, FOOT_LIGHTS = 0.2, 0.1, 1.1
local feet: { { Part: Part, At: number, Step: number, To: Color3 } } = {}
local FOOT_STEPS = 6

local function newBlock(row: coreField.TRow): Part
	local part = Pour.NewPart("Plate", Vector3.new(row.size[1], row.size[2], row.size[3]))
	part.Material = (Enum.Material :: any)[row.mat or "Plastic"]
	part.MaterialVariant = row.variant or "Studs"
	part.Color = Color3.fromRGB(row.color[1], row.color[2], row.color[3])
	part.CFrame = CFrame.new(unpack(row.rest, 1, 12))
	return part
end

-- The plate a point is nearest to begins when that does.
local function whenAt(field: coreField.TField, at: Vector3): number
	local best, near = 0, math.huge
	for _, plate in field.Plates do
		for index, rest in plate.Rests do
			local off = rest:PointToObjectSpace(at)
			local half = plate.Sizes[index] / 2
			local far = math.max(math.abs(off.X) - half.X, math.abs(off.Z) - half.Z)
			if far >= near then continue end
			near, best = far, plate.At
		end
	end
	return best
end

local function layFeet(field: coreField.TField, home: Instance, rows: { { number } }, clock: number)
	for index, row in rows do
		-- Longest first: the shorter half only where there is power for it.
		if index > #rows * math.max(fxBudget.Share(), 0.4) then break end
		Pace.Wait()
		local x, y, z, long = row[1], row[2], row[3], row[4]
		local isX = row[5] == 1
		local size = if isX then Vector3.new(long, 0.4, FOOT_THICK) else Vector3.new(FOOT_THICK, 0.4, long)
		local part = Pour.NewPart("PlateFoot", size)
		part.CFrame = CFrame.new(x, y + FOOT_HIGH - 0.2, z)
		part.Material, part.Color = Enum.Material.Neon, Tune.SHUT
		local at = whenAt(field, part.Position)
		local foot = {
			Part = part,
			At = at + coreField.JARS + FOOT_LIGHTS,
			Step = -1,
			To = if row[6] == 1 then Tune.HOT else Tune.EMBER:Lerp(Tune.WARM, 0.85),
		}
		if at == 0 or clock >= foot.At + 1 then
			part.Color, part.Parent = foot.To, home
		else
			table.insert(feet, foot)
		end
	end
end

local function stepFeet(clock: number)
	for index = #feet, 1, -1 do
		local foot = feet[index]
		if clock < foot.At then continue end
		local step = math.min(math.floor((clock - foot.At) * FOOT_STEPS), FOOT_STEPS)
		if step == foot.Step then continue end
		foot.Step = step
		foot.Part.Color = Tune.SHUT:Lerp(foot.To, step / FOOT_STEPS)
		if not foot.Part.Parent then foot.Part.Parent = folder end
		if step == FOOT_STEPS then table.remove(feet, index) end
	end
end

-- A few of them give a little under their own weight and come up again, slowly, once they lie: drawn only, down and never up, and none the eye is near to, so
-- nobody is seen to stand on air. Each `FLOAT_LONG` seconds or more, on so many heights.
local FLOATS, FLOAT_MOST, FLOAT_DEEP, FLOAT_LONG, FLOAT_STEP, NEAR = 3, 14, 0.35, 9, 0.02, 34
type TFloat = { Drawn: TDrawn, Phase: number, Down: number, Amount: number }
local floats: { TFloat } = {}

function mayFloat(drawn: TDrawn)
	if #floats >= FLOATS or #drawn.Parts < 2 or #drawn.Parts > FLOAT_MOST or fxBudget.Share() < 1 then return end
	table.insert(floats, { Drawn = drawn, Phase = #floats * 2.3, Down = 0, Amount = 0 })
end

local function stepFloats(clock: number)
	local camera = Workspace.CurrentCamera
	if #floats == 0 or not camera then return end
	local eye = camera.CFrame.Position
	for _, float in floats do
		local plate = float.Drawn.Plate
		local isNear = (plate.Middle - eye).Magnitude < NEAR
		float.Amount = math.clamp(float.Amount + (if isNear then -0.02 else 0.006), 0, 1)
		local wave = 0.5 - 0.5 * math.cos((clock + float.Phase) * 2 * math.pi / (FLOAT_LONG + float.Phase))
		local down = math.floor(FLOAT_DEEP * wave * float.Amount / FLOAT_STEP + 0.5) * FLOAT_STEP
		if down == float.Down then continue end
		float.Down = down
		for index, part in float.Drawn.Parts do
			table.insert(reusableParts, part)
			table.insert(reusableFrames, plate.Rests[index] - UP * down)
		end
	end
	if #reusableParts == 0 then return end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	Pour.Writes += #reusableParts
	table.clear(reusableParts)
	table.clear(reusableFrames)
end

local function layTorn(map: string, row: { any }, blocks: { BasePart })
	local part = blocks[row[1]]
	if not part then return end
	local torn = Instance.new("Texture")
	torn.Name, torn.Face, torn.Texture = "Side", (Enum.NormalId :: any)[row[2]], Tune.IMAGES.Side[map] or ""
	torn.StudsPerTileU, torn.StudsPerTileV = 8, 8
	torn.Parent = part
end

function Plates.Start(field: coreField.TField, home: Instance, clock: number, map: string, rim: coreField.TRim?)
	folder = home
	-- By the row's number in the field.
	local blocks: { BasePart } = {}
	for _, plate in field.Plates do
		Pace.Wait()
		local parts: { BasePart } = {}
		local isStill = coreField.PlateState(plate, clock) == "Still"
		for index, row in plate.Rows do
			local part = newBlock(row)
			parts[index] = part
			blocks[plate.Numbers[index]] = part
			if isStill then part.Parent = home end
		end
		local drawn = { Plate = plate, Parts = parts, HasGiven = false }
		if isStill then
			mayFloat(drawn)
		else
			table.insert(plates, drawn)
		end
	end
	if not rim or not rim.Feet then return end
	layFeet(field, home, rim.Feet, clock)
	if fxBudget.Share() < 0.6 then return end
	for _, row in rim.Torn or {} do
		Pace.Wait()
		layTorn(map, row, blocks)
	end
end

local function give(drawn: TDrawn)
	drawn.HasGiven = true
	local plate = drawn.Plate
	for index = 1, math.min(MOST, #drawn.Parts) do
		local part = drawn.Parts[(index * 3) % #drawn.Parts + 1]
		local half = part.Size / 2
		local isX = index % 2 == 0
		local side = if random:NextNumber() < 0.5 then 1 else -1
		local along = random:NextNumber(-1, 1)
		local at = plate.Rests[(index * 3) % #drawn.Parts + 1]
			* Vector3.new(
				if isX then half.X * side else half.X * along,
				half.Y,
				if isX then half.Z * along else half.Z * side
			)
		Air.Dust(at, 9)
		Air.Brick(part.Color, at + UP * 0.5, at.Y)
	end
	Air.OnFeel(plate.Middle, if #drawn.Parts > 2 then 1.9 else 0.6, 0.6)
end

function Plates.Step(clock: number)
	stepFeet(clock)
	stepFloats(clock)
	if #plates == 0 then return end
	for index = #plates, 1, -1 do
		local drawn = plates[index]
		local plate = drawn.Plate
		local state = coreField.PlateState(plate, clock)
		if state == "Waiting" then continue end
		if drawn.Parts[1].Parent == nil then
			for _, part in drawn.Parts do
				part.Parent = folder
			end
		end
		if not drawn.HasGiven and clock >= plate.At + coreField.JARS then give(drawn) end
		local move = if state == "Still" then CFrame.identity else coreField.PlateMove(plate, clock)
		for at, part in drawn.Parts do
			table.insert(reusableParts, part)
			table.insert(reusableFrames, move * plate.Rests[at])
		end
		if state ~= "Still" then continue end
		table.remove(plates, index)
		mayFloat(drawn)
	end
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(reusableParts)
		table.clear(reusableFrames)
	end
end

function Plates.Clear()
	for _, drawn in plates do
		for _, part in drawn.Parts do
			Bin.Throw(part)
		end
	end
	for _, foot in feet do
		Bin.Throw(foot.Part)
	end
	table.clear(plates)
	table.clear(feet)
	table.clear(floats)
	folder = nil
end

return Plates
