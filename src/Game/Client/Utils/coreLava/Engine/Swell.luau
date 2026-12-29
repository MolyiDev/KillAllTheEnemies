-- The ground round the great pool (the field's Shelf) as the root pushes it up from under: columns of the floor's own
-- blocks heaved up out of it blow by blow, the ones round the pool first and highest, light in the cracks between them;
-- the ring sinks onto its level as the middle falls in, and each stretch is one box again; once all are, they give way to the
-- bricks the ground stays as (Rim). How high the ground stands when is the field's to say (coreField.ShareAt, SwellAt): the
-- server's floor there is the same boxes.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Ground = require(script.Parent.Ground)
local Pour = require(script.Parent.Pour)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Swell = {}

local UP = Vector3.yAxis
-- The most columns at once, by the graphics' share: a stretch past them comes up whole.
local MOST = 130
-- Made a frame, through the quiet.
local MADE = 8
-- A column's side, and how far it goes on under what it is at rest: the swell never shows its foot.
local UNIT, UNDER = 4, 2.6
-- Tipped out from the middle by up to this, and turned a hair.
local TILT, TURN = 0.24, 0.09
-- The light under them: this far under their tops.
-- and in from their sides, or it is seen on them from the pit.
local GLOW_UNDER, GLOW_IN = 0.75, 0.4
-- Settled COOLS after it stands, its deep ground's colour gone over to the floor's.
local COOLS, COOL_STEPS = 0.6, 6
-- One this deep fills a pit.
local PIT = 2
-- A dust burst round the ring at each blow.
local PUFFS, PUFF_FAR = 7, 21

type TColumn = { Part: Part, Rest: Vector3, Far: number, Own: number, Axis: Vector3, Turn: number, Color: Color3 }
type TStretch = {
	Shelf: coreField.TShelf,
	Middle: Vector3,
	Far: number,
	-- What it is once it is over, and until then where it is not cut into columns.
	Whole: Part,
	Color: Color3,
	From: Color3,
	Rects: { { number } },
	Columns: { TColumn },
	Glow: Part?,
	Lit: number,
	Cooled: number,
}

local folder: Instance? = nil
local stretches: { TStretch } = {}
local wholes: { Part } = {}
local queue: { { Stretch: TStretch, Rect: { number } } } = {}
local queued = 1
local puffed = 0
local origin = Vector3.zero
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

-- The ground a stretch comes up out of, by a cast down through its middle.
local function groundOf(shelf: coreField.TShelf): (BasePart?, number)
	local at = Vector3.new((shelf.X0 + shelf.X1) / 2, shelf.Y + 1, (shelf.Z0 + shelf.Z1) / 2)
	local result = sightCast(at, -UP * (shelf.High + 2))
	if not result then return nil, -math.huge end
	return result.Instance :: BasePart, result.Position.Y
end

local function makeColumn(stretch: TStretch, rect: { number })
	local shelf = stretch.Shelf
	local part = Pour.NewPart("Heaved", Vector3.new(rect[3], shelf.High + UNDER, rect[4]))
	part.Material, part.MaterialVariant = stretch.Whole.Material, stretch.Whole.MaterialVariant
	-- No two quite alike until they have cooled.
	local color = stretch.From:Lerp(Color3.new(), random:NextNumber(0, 0.16))
	part.Color = color
	local rest = Vector3.new(rect[1] + rect[3] / 2, shelf.Y - (shelf.High + UNDER) / 2, rect[2] + rect[4] / 2)
	local off = (rest - origin) * Vector3.new(1, 0, 1)
	local way = if off.Magnitude > 0.1 then off.Unit else Vector3.xAxis
	table.insert(stretch.Columns, {
		Part = part,
		Rest = rest,
		Far = off.Magnitude,
		Own = random:NextNumber(0.4, 1),
		Axis = (UP:Cross(way) + way * random:NextNumber(-0.6, 0.6)).Unit,
		Turn = random:NextNumber(-TURN, TURN),
		Color = color,
	})
end

local function stepQueue()
	for _ = 1, MADE do
		local job = queue[queued]
		if not job then return end
		queued += 1
		makeColumn(job.Stretch, job.Rect)
	end
end

-- One stretch at `clock`; true once it is over and stands as one box.
local function stepStretch(stretch: TStretch, clock: number): boolean
	local shelf = stretch.Shelf
	local cooled = math.floor(math.clamp((clock - shelf.At) / COOLS, 0, 1) * COOL_STEPS)
	local isCooler = cooled ~= stretch.Cooled
	stretch.Cooled = cooled
	local columns = stretch.Columns
	if cooled >= COOL_STEPS then
		stretch.Whole.Color = stretch.Color
		stretch.Whole.CFrame = CFrame.new(stretch.Middle)
		stretch.Whole.Parent = folder
		for _, column in columns do
			column.Part:Destroy()
		end
		if stretch.Glow then stretch.Glow:Destroy() end
		return true
	end

	local lit = 0
	if #columns < #stretch.Rects or #columns == 0 then
		-- Whole, for want of columns.
		local share = coreField.ShareAt(stretch.Far, clock)
		if share <= 0 then return false end
		stretch.Whole.Parent = folder
		if isCooler then stretch.Whole.Color = stretch.From:Lerp(stretch.Color, cooled / COOL_STEPS) end
		table.insert(reusableParts, stretch.Whole)
		table.insert(reusableFrames, CFrame.new(stretch.Middle - UP * shelf.High * (1 - share)))
		return false
	end
	for _, column in columns do
		local share = coreField.ShareAt(column.Far, clock)
		if share <= 0 then continue end
		if column.Part.Parent == nil then column.Part.Parent = folder end
		if isCooler then column.Part.Color = column.Color:Lerp(stretch.Color, cooled / COOL_STEPS) end
		local swell = coreField.SwellAt(column.Far, clock)
		local loose = math.min(share * 1.4, 1) * coreField.LooseAt(column.Far, clock)
		lit = math.max(lit, loose)
		table.insert(reusableParts, column.Part)
		table.insert(
			reusableFrames,
			CFrame.new(
				column.Rest + UP * (swell * column.Own - shelf.High * (1 - share) + 1.3 * loose * (column.Own - 0.7))
			)
				* CFrame.fromAxisAngle(column.Axis, TILT * loose * column.Own)
				* CFrame.Angles(0, column.Turn * loose, 0)
		)
	end

	-- Its light rises with them and is shut in as they close.
	local step = math.floor(lit * 8)
	local glow = stretch.Glow
	if not glow and step > 0 then
		local made =
			Pour.NewPart("Glow", Vector3.new(shelf.X1 - shelf.X0 - GLOW_IN * 2, 0.3, shelf.Z1 - shelf.Z0 - GLOW_IN * 2))
		made.Material = Enum.Material.Neon
		made.Parent = folder
		stretch.Glow, glow = made, made
	end
	if not glow then return false end
	if step ~= stretch.Lit then
		stretch.Lit = step
		glow.Color = Tune.EMBER:Lerp(Tune.HOT, step / 8)
	end
	local share = coreField.ShareAt(stretch.Far, clock)
	table.insert(reusableParts, glow)
	table.insert(
		reusableFrames,
		CFrame.new(stretch.Middle.X, shelf.Y - GLOW_UNDER - shelf.High * (1 - share), stretch.Middle.Z)
	)
	return false
end

function Swell.Start(field: coreField.TField, home: Instance, clock: number)
	folder, origin = home, field.Origin
	-- All of it stands: Rim's bricks are there already.
	if clock > Swell.StandsAt(field) then
		puffed = math.huge
		return
	end
	local count, most = 0, MOST * fxBudget.Share()
	-- Nearest the pool first: those are the ones cut up when not all can be.
	local shelves = table.clone(field.Shelf)
	table.sort(shelves, function(a, b)
		return a.At < b.At
	end)
	-- The ground beside it is of the highest step it covers.
	local likes: { [coreField.TShelf]: BasePart? } = {}
	local beside, highest = Tune.CRUST, -math.huge
	for _, shelf in shelves do
		Pace.Wait()
		local like, y = groundOf(shelf)
		likes[shelf] = like
		if like and y > highest then
			highest, beside = y, like.Color
		end
	end
	for _, shelf in shelves do
		Pace.Wait()
		local top = Vector3.new((shelf.X0 + shelf.X1) / 2, shelf.Y, (shelf.Z0 + shelf.Z1) / 2)
		local like = likes[shelf]
		local whole = Pour.NewPart("Shelf", Vector3.new(shelf.X1 - shelf.X0, shelf.High, shelf.Z1 - shelf.Z0))
		whole.Material = if like then like.Material else Enum.Material.Plastic
		whole.MaterialVariant = if like then like.MaterialVariant else "Studs"
		local from = if like then like.Color else Tune.CRUST
		-- In a pit that is the ground beside it, not its own floor's.
		local color = if shelf.High > PIT then beside else from
		local far = ((top - origin) * Vector3.new(1, 0, 1)).Magnitude
		local middle = top - UP * (shelf.High / 2)
		table.insert(wholes, whole)
		if clock > shelf.At + COOLS then
			whole.Color, whole.CFrame = color, CFrame.new(middle)
			whole.Parent = home
			continue
		end
		whole.Color = from
		local stretch: TStretch = {
			Shelf = shelf,
			Middle = middle,
			Far = far,
			Whole = whole,
			Color = color,
			From = from,
			Rects = Ground.CutUp(shelf.X0, shelf.X1, shelf.Z0, shelf.Z1, UNIT),
			Columns = {},
			Glow = nil,
			Lit = -1,
			Cooled = 0,
		}
		table.insert(stretches, stretch)
		count += #stretch.Rects
		if clock > coreField.HEAVES_FROM - 0.6 or count > most then continue end
		for _, rect in stretch.Rects do
			table.insert(queue, { Stretch = stretch, Rect = rect })
		end
	end
	puffed = if clock > coreField.HEAVES_FROM then math.huge else 0
end

-- When its last stretch is one box.
function Swell.StandsAt(field: coreField.TField): number
	local last = 0
	for _, shelf in field.Shelf do
		last = math.max(last, shelf.At + COOLS)
	end
	return last
end

-- Whether every stretch is one box, and what they are to be let go of for Rim's bricks.
function Swell.IsOver(): boolean
	return #stretches == 0
end

function Swell.LetGo()
	for _, whole in wholes do
		whole:Destroy()
	end
	table.clear(wholes)
end

function Swell.Step(clock: number)
	if #stretches == 0 then return end
	if queue[queued] then stepQueue() end
	if clock < coreField.HEAVES_FROM then return end
	table.clear(reusableParts)
	table.clear(reusableFrames)
	for index = #stretches, 1, -1 do
		if not stepStretch(stretches[index], clock) then continue end
		stretches[index] = stretches[#stretches]
		stretches[#stretches] = nil
	end
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end

	local heave = coreField.HEAVES[puffed + 1]
	if not heave or clock < heave[1] + PUFF_FAR / coreField.HEAVE_PACE then return end
	puffed += 1
	local turn = random:NextNumber(0, math.pi)
	for index = 1, PUFFS do
		local angle = turn + index / PUFFS * 2 * math.pi
		Air.Dust(origin + Vector3.new(math.cos(angle) * PUFF_FAR, 0.4, math.sin(angle) * PUFF_FAR), 2 + puffed)
	end
end

function Swell.Clear()
	for _, stretch in stretches do
		Bin.Throw(stretch.Whole)
		if stretch.Glow then Bin.Throw(stretch.Glow) end
		for _, column in stretch.Columns do
			Bin.Throw(column.Part)
		end
	end
	table.clear(stretches)
	Swell.LetGo()
	table.clear(queue)
	queued, puffed, folder = 1, 0, nil
end

return Swell
