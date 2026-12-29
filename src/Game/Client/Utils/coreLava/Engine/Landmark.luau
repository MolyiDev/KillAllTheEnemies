-- The great things of the map that come down as a stage comes (the field's Toppled: the dig's crane, half of a mesa, the cave's roof): it cracks and leans by
-- jolts, hangs, goes, faster and faster, lands with all its weight along its whole length, and rocks once. Each is one rigid move of the map's own pieces
-- (`rest`), so where it lies is what the server has solid. What a block was split into (Cut) stands in its place from the first crack.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Burst = require(script.Parent.Burst)
local Light = require(script.Parent.Parent.Light)
local Pour = require(script.Parent.Pour)
local MapParts = require(script.Parent.Parent.MapParts)
local Pace = require(script.Parent.Pace)
local Sight = require(script.Parent.Sight)
local Tune = require(script.Parent.Tune)

local Landmark = {}

local UP = Vector3.yAxis
-- Pieces copied a frame, through the quiet.
local COPIED = 10
-- It gives in jolts while it hangs (shares of that time), each leaning it by JOLT more (radians), and trembles by TREMBLE.
local JOLTS = { 0, 0.42, 0.74 }
local JOLT, TREMBLE = 0.009, 0.07
-- How slowly it starts to go: the bigger, the later it is quick.
local START = 3.2
-- It rocks back by REBOUND of its way, over ROCKS.
local REBOUND, ROCKS = 0.022, 1.1
-- Crumbs off it, one every so long, while it hangs and as it goes.
local CRUMBS = 0.09
-- Where it strikes: this many places along it, the lowest of its pieces.
local STRIKES = 12
-- Clots of lava each throws up that lands in it.
local SPLASHES = 3
-- Of the first few a column of it stands up (as wide as a burst of that radius), and the whole map is a shade brighter, gone over FLASH_SECONDS.
local COLUMNS, COLUMN = 4, NumberRange.new(4, 7)
local FLASH, FLASH_SECONDS, FLASH_STEPS = 0.3, 0.4, 8
-- One more solid than this (cubic studs) is a rock: its shake and dust are a rock's.
local HUGE = 1500
-- Clouds that hide a split.
local VEILS = 10
-- A piece wider than twice this strikes by its corners and edges; what counts is within LOW of the lowest.
local WIDE_PIECE, LOW = 3, 5
-- One thinner or shorter than this hides nobody.
local THIN, SMALL = 1.2, 5

type TPiece = { Part: BasePart, From: CFrame }
type TFall = {
	Pieces: { TPiece },
	Originals: { BasePart },
	Copied: number,
	Blocks: { coreField.TRow },
	Pivot: Vector3,
	Drop: Vector3,
	Axis: Vector3,
	Angle: number,
	Rest: CFrame,
	Lean: Vector3,
	At: number,
	Goes: number,
	Lands: number,
	Heavy: number,
	Jolted: number,
	CrumbAt: number,
	State: "Waiting" | "Going" | "Landed" | "Over",
}

local folder: Instance? = nil
local of: coreField.TField? = nil
local falls: { TFall } = {}
local flashAt = -math.huge
local cuts: { { Part: BasePart, At: number } } = {}
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function frameFrom(row: { number }): CFrame
	return CFrame.new(unpack(row, 1, 12))
end

-- A block of the field's own ({ size, at, mat, variant, color }).
function Landmark.NewBlock(row: coreField.TRow): BasePart
	local part = Pour.NewPart("Landmark", Vector3.new(row.size[1], row.size[2], row.size[3]))
	part.Material = (Enum.Material :: any)[row.mat or "Plastic"]
	part.MaterialVariant = row.variant or ""
	local color = row.color or { 128, 110, 96 }
	part.Color = Color3.fromRGB(color[1], color[2], color[3])
	part.CFrame = frameFrom(row.at)
	return part
end

local function copy(fall: TFall, most: number): number
	while fall.Copied < #fall.Originals and most > 0 do
		most -= 1
		fall.Copied += 1
		local original = fall.Originals[fall.Copied]
		table.insert(fall.Pieces, { Part = MapParts.Copy(original), From = original.CFrame })
	end
	return most
end

local function read(row: coreField.TRow): TFall
	local rest = frameFrom(row.rest)
	local pivot = Vector3.new(row.pivot[1], row.pivot[2], row.pivot[3])
	local axis, angle = rest.Rotation:ToAxisAngle()
	local turn = math.rad(row.lean or 0)
	local fall: TFall = {
		Pieces = {},
		Originals = MapParts.Find(row.parts),
		Copied = 0,
		Blocks = row.blocks or {},
		Pivot = pivot,
		Drop = rest * pivot - pivot,
		Axis = if axis.Magnitude > 0.5 then axis else UP,
		Angle = angle,
		Rest = rest,
		Lean = Vector3.new(math.sin(turn), 0, math.cos(turn)),
		At = row.at,
		Goes = row.at + (row.hang or 0),
		Lands = row.lands + (row.at - (row.first or row.at)),
		Heavy = 0,
		Jolted = 0,
		CrumbAt = 0,
		State = "Waiting",
	}
	for _, block in fall.Blocks do
		local part = Landmark.NewBlock(block)
		table.insert(fall.Pieces, { Part = part, From = part.CFrame })
	end
	for _, original in fall.Originals do
		fall.Heavy += original.Size.X * original.Size.Y * original.Size.Z
	end
	for _, piece in fall.Pieces do
		fall.Heavy += piece.Part.Size.X * piece.Part.Size.Y * piece.Part.Size.Z
	end
	return fall
end

local function place(fall: TFall, move: CFrame)
	for _, piece in fall.Pieces do
		table.insert(reusableParts, piece.Part)
		table.insert(reusableFrames, move * piece.From)
	end
end

local function moved()
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
	table.clear(reusableParts)
	table.clear(reusableFrames)
end

local function begin(fall: TFall)
	fall.State = "Going"
	copy(fall, math.huge)
	for _, original in fall.Originals do
		MapParts.Out(Tune, original)
	end
	for _, piece in fall.Pieces do
		piece.Part.Parent = folder
	end
end

-- It lies: its blocks go see-through where they hide the player from himself. Bars and what is small do not hide anybody.
local function watch(fall: TFall)
	local parts: { BasePart }, frames: { CFrame } = {}, {}
	for _, piece in fall.Pieces do
		local size = piece.Part.Size
		if math.min(size.X, size.Y, size.Z) < THIN or size.Magnitude < SMALL then continue end
		table.insert(parts, piece.Part)
		table.insert(frames, fall.Rest * piece.From)
	end
	if #parts > 0 then Sight.Boxes(parts, frames) end
end

function Landmark.Start(field: coreField.TField, home: Instance, clock: number)
	folder, of = home, field
	local splits = coreField.SplitAt(field)
	for _, row in field.Fall do
		Pace.Wait()
		local fall = read(row)
		table.insert(falls, fall)
		if clock < fall.Lands + ROCKS then continue end
		begin(fall)
		fall.State = "Over"
		place(fall, fall.Rest)
		watch(fall)
	end
	moved()
	for _, row in field.Cut do
		Pace.Wait()
		local part = Landmark.NewBlock(row)
		-- One nothing of it is solid stands hidden behind what goes: there from the first.
		local at = if row.IsNew and row.solid ~= false then splits else 0
		if clock >= at then
			part.Parent = home
		else
			table.insert(cuts, { Part = part, At = at })
		end
	end
end

-- How far of its way it is at `u` of its fall: hardly at first, then all at once.
local function shareAt(u: number): number
	return (math.cosh(START * u) - 1) / (math.cosh(START) - 1)
end

local function moveOf(fall: TFall, clock: number): CFrame
	local share, extra = 0, 0
	local shake = Vector3.zero
	if clock < fall.Goes then
		local u = (clock - fall.At) / math.max(fall.Goes - fall.At, 0.01)
		for _, jolt in JOLTS do
			extra += JOLT * (1 - math.exp(-math.max(u - jolt, 0) * 14))
		end
		shake = Vector3.new(math.sin(clock * 57), 0, math.sin(clock * 43 + 1)) * TREMBLE * math.min(u * 2, 1)
	elseif clock < fall.Lands then
		local u = (clock - fall.Goes) / (fall.Lands - fall.Goes)
		share = shareAt(u)
		extra = JOLT * #JOLTS * (1 - share)
	else
		local since = clock - fall.Lands
		share = 1 - REBOUND * math.exp(-4.5 * since) * math.abs(math.sin(since * 9))
	end
	return CFrame.new(fall.Pivot + fall.Drop * share + shake)
		* CFrame.fromAxisAngle(fall.Axis, fall.Angle * share)
		* CFrame.fromAxisAngle(UP:Cross(fall.Lean), extra)
		* CFrame.new(-fall.Pivot)
end

-- A block that splits is changed for its halves in one frame: under a wall of dust off all its edges.
local function hideSwap(fall: TFall)
	for index = 1, if #fall.Blocks > 0 then VEILS else 0 do
		local piece = fall.Pieces[(index - 1) % #fall.Pieces + 1]
		local half = piece.Part.Size / 2
		local side = if index % 2 == 0 then 1 else -1
		Air.Splash(
			piece.Part.CFrame * Vector3.new(half.X * random:NextNumber(-1, 1), -half.Y * side, half.Z * side),
			0,
			12
		)
	end
end

local function crumble(fall: TFall, clock: number, move: CFrame)
	if clock < fall.CrumbAt or #fall.Pieces == 0 then return end
	fall.CrumbAt = clock + CRUMBS
	local piece = fall.Pieces[random:NextInteger(1, #fall.Pieces)]
	local half = piece.Part.Size / 2
	local at = move
		* piece.From
		* Vector3.new(half.X * random:NextNumber(-1, 1), -half.Y, half.Z * random:NextNumber(-1, 1))
	local field = of
	Air.Crumb(piece.Part.Color, at, if field then field.Origin.Y else at.Y - 20)
	Air.Dust(at, 2)
end

local function strike(fall: TFall, clock: number)
	local isHuge = fall.Heavy > HUGE
	-- Where it lies lowest, along the whole of it: points of its undersides, as far from each other as they come.
	local lain: { { At: Vector3, Color: Color3 } } = {}
	local lowest = math.huge
	for _, piece in fall.Pieces do
		local rest = fall.Rest * piece.From
		local half = piece.Part.Size / 2
		local steps = if half.X > WIDE_PIECE and half.Z > WIDE_PIECE then 3 else 0
		for x = 0, steps do
			for z = 0, steps do
				local off = if steps > 0
					then Vector3.new((x / steps * 2 - 1) * half.X, -half.Y, (z / steps * 2 - 1) * half.Z)
					else Vector3.zero
				local at = rest * off
				if steps == 0 then
					at -= UP * (math.abs(rest.RightVector.Y) * half.X + math.abs(rest.UpVector.Y) * half.Y + math.abs(
						rest.LookVector.Y
					) * half.Z)
				end
				lowest = math.min(lowest, at.Y)
				table.insert(lain, { At = at, Color = piece.Part.Color })
			end
		end
	end
	for index = #lain, 1, -1 do
		if lain[index].At.Y > lowest + LOW and #lain > 1 then table.remove(lain, index) end
	end
	random:Shuffle(lain)
	local count = math.min(STRIKES, #lain)
	local middle, thrown = Vector3.zero, 0
	flashAt = clock
	for index = 1, count do
		local row = lain[index]
		middle += row.At / count
		Air.Brick(row.Color, row.At + UP * 1.5, row.At.Y)
		local field = of
		local isLava = field ~= nil and coreField.LavaAt(field, row.At.X, row.At.Z, math.huge) ~= nil
		-- Into the lava: it is thrown up all round.
		Air.Splash(row.At + UP, if not isLava then 0 elseif isHuge then 34 else 28, if isHuge then 14 else 10)
		if isLava then
			if thrown < COLUMNS then
				thrown += 1
				Burst.Throw(clock + thrown * 0.05, row.At, random:NextNumber(COLUMN.Min, COLUMN.Max))
			end
			for _ = 1, SPLASHES do
				Air.Hot(row.At + UP * 1.2, row.At.Y)
			end
		end
	end
	Air.OnFeel(middle, if isHuge then 3.4 else math.clamp(#fall.Pieces / 30, 0.8, 3.2), if isHuge then 1.1 else 0.7, 5)
end

function Landmark.Step(clock: number)
	for index = #cuts, 1, -1 do
		local cut = cuts[index]
		if clock < cut.At then continue end
		cut.Part.Parent = folder
		cuts[index] = cuts[#cuts]
		cuts[#cuts] = nil
	end
	local most = COPIED
	for _, fall in falls do
		if fall.State == "Over" then continue end
		if fall.State == "Waiting" then
			if clock < fall.At then
				most = copy(fall, most)
				continue
			end
			begin(fall)
			hideSwap(fall)
		end
		local move = moveOf(fall, clock)
		if clock < fall.Goes then
			local u = (clock - fall.At) / math.max(fall.Goes - fall.At, 0.01)
			if JOLTS[fall.Jolted + 1] and u >= JOLTS[fall.Jolted + 1] then
				fall.Jolted += 1
				Air.OnFeel(fall.Pivot, 0.7 + 0.35 * fall.Jolted, 0.35)
				Air.Dust(fall.Pivot + UP, 10)
			end
		end
		if clock < fall.Lands then crumble(fall, clock, move) end
		if fall.State == "Going" and clock >= fall.Lands then
			fall.State = "Landed"
			strike(fall, clock)
		end
		if clock > fall.Lands + ROCKS then
			fall.State = "Over"
			place(fall, fall.Rest)
			watch(fall)
			continue
		end
		place(fall, move)
	end
	moved()
	local flash = 1 - (clock - flashAt) / FLASH_SECONDS
	if flash < -1 then return end
	Light.Blink(FLASH * math.ceil(math.clamp(flash, 0, 1) ^ 2 * FLASH_STEPS) / FLASH_STEPS)
end

function Landmark.Clear()
	flashAt = -math.huge
	for _, fall in falls do
		for _, piece in fall.Pieces do
			Bin.Throw(piece.Part)
		end
	end
	for _, cut in cuts do
		Bin.Throw(cut.Part)
	end
	table.clear(falls)
	table.clear(cuts)
	folder, of = nil, nil
end

return Landmark
