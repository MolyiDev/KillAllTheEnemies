-- What is left to stand on as a giant's tide takes the map (coreTide's Course): pieces of the map's own studded floor, broken off and thrown up. Each solid of the
-- server's is drawn as a whole top in the map's own colour, burnt rock under it that is not square with it, broken bricks hanging off its sides, a line of light where it
-- meets the lava and a shore of cooled crust round that. They come up out of the floor, light, shake before they sink, and go under and come back, all on
-- coreTide's own curves: what is drawn is where the server's solid is.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local Air = require(script.Parent.Air)
local Heard = require(script.Parent.Heard)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local floorRims = require(script.Parent.Parent.Parent.floorRims)
local floorSign = require(script.Parent.Parent.Parent.floorSign)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Platforms = {}

local UP = Vector3.yAxis
local BURNT = Color3.fromRGB(34, 23, 24)
-- The brightest of its top's colour, at least.
local SEEN, SEEN_COLD = 0.82, 0.8
local PALE, PALER = Color3.fromRGB(236, 222, 194), 0.5
-- The top is this thick of the solid; the rock under it so much narrower, down to this far under the lava.
local TOP, NARROW, UNDER = 0.55, 0.5, 1.4
-- The line of light: out of the rock, how tall, and how far of it stands over the lava.
local LINE_OUT, LINE_TALL, LINE_OVER = 0.16, 0.4, 0.13
-- The shore reaches this far out, this far over the lava: under what Shade lays there (0.03) and a warning (0.05).
local SHORE_OUT, SHORE_OVER, SHORE_TURN = 1.5, 0.02, 5
-- A brick every so many studs of its edge, their tops this far under its own.
local BRICK_EVERY, STONE_BRICKS = 4, 3
local BRICK_LOW = NumberRange.new(0.12, 0.55)
-- And a chip of its own top every so many, that breaks the line of its edge: level with it to a hair, no further out than a foot is held.
local CHIP_EVERY, CHIP_OUT, CHIP_LOW = 6.5, 0.38, 0.03
-- One that stays says so by its line alone, in the safe ground's yellow green (the nearest few wear more: tideSafe). One that goes under wears a giant's
-- warning, in their violet: its rim, its fill (so see-through, in so many steps, so far over the top).
local SAFE = floorSign.SAFE
local LEAVE, LEAVE_RIM = Color3.fromRGB(150, 30, 255), Color3.fromRGB(214, 120, 255)
local LEAVE_CLEAR, SWEEPS, LEAVE_LIFT = 0.2, 40, 0.07
-- It leans so far as it goes, and rocks so much over that (radians); a bit of it falls off this often.
local LEANS, ROCKS_OVER, CRUMB_EVERY = math.rad(4), math.rad(1.1), 0.06
-- A blow near them (Rattle): how far each is thrown about and leans by a whole one, and how fast that dies away.
local RATTLES, ROCKS, RATTLE_GOES = 0.2, 0.05, 0.3
-- How far it shakes before it goes under, and how it glows then.
local SHAKES, BLINKS = 0.1, 3.4

type TPiece = { Part: BasePart, Off: CFrame }
-- One a giant falls on: leaning this far (radians) in so many seconds, held so a moment, then rolling on and going under, faster and faster.
local BREAK_LEAN, BREAK_TIPS, BREAK_HANGS = 0.5, 0.22, 0.45
local BREAK_ROLLS, BREAK_FALLS = 0.55, 3.2

type TPlatform = {
	Slab: any,
	Pieces: { TPiece },
	Top: Part,
	Line: Part,
	-- The cooled lava round it, there only while lava is.
	Shore: Part,
	HasShore: boolean,
	Color: Color3,
	Lava: number,
	-- How far under its rest it is, and how it is lit, as last written.
	Down: number,
	Glow: number,
	-- Shaken and leaning as last written: once more straight after.
	IsTipped: boolean,
	Sinking: number?,
	-- A giant fell on it: from when, and the axis it tips over (its far side up, the one under him down).
	Broken: { From: number, Axis: Vector3, Late: number }?,
	-- Under for good (a level of the Core's flood): from when, over how long it was told. IsAll: only the last of it, all the map's, took this one.
	Gone: { From: number, Seconds: number, IsAll: boolean }?,
	-- Up again since, as that ran back.
	Back: number?,
	HasSplashed: boolean,
	HasRisen: boolean,
	IsShown: boolean,
}

type TLeave = {
	Host: BasePart,
	Rims: { floorSign.TStrip },
	Fills: {
		{
			Strip: floorSign.TStrip,
			Low: Vector3,
			Way: Vector3,
			Up: Vector3,
			Long: number,
			Wide: number,
			From: number,
		}
	},
	Edges: { { A: Vector3, B: Vector3, Top: number } },
	Middle: Vector3,
	Axis: Vector3,
	-- Where along it its fill begins and ends.
	From: number,
	To: number,
	Share: number,
	CrumbAt: number,
}
type TGroup = { Slabs: { any }, At: Vector3, Reach: number }

local folder: Instance? = nil
local platforms: { TPlatform } = {}
-- Those that came as the last one fell, and stay till the next.
local kept: { TPlatform } = {}
-- Stones that stand over the stage's own lava between two giants, and go under for the tide.
local stones: { TPlatform } = {}
-- Those near a place, by squares of NEAR studs: a warning asks for every cell under it, and there are seventy of them.
local NEAR, ROW = 16, 4096
local nearby: { [number]: { TPlatform } }? = nil
local NONE: { TPlatform } = {}
-- One comes up or goes under in so long.
local STONE_MOVES = 0.9
local clock = 0
local rattled, rattledAt = 0, 0
-- One more write once it is over: they lie as they lay.
local isRattled = false
-- A scene is up (InScene): nobody can go anywhere, so no platform says that it is safe.
local isInScene = false
-- A platform that goes under this near a scene's lens (studs) smokes less: its dust hung over the whole picture.
local LENS_CLEAR = 16
-- In how long the lava is by the first of those that tell that they stay: math.huge where none does.
local stays = math.huge
-- The warnings on those that go under, by their numbers, and what this frame made of each: how they stand.
local leaves: { [number]: TLeave } = {}
local tips: { [number]: CFrame } = {}
local reusableStrips: { floorSign.TStrip } = {}
-- The blocks of one platform (one Number) as one.
local groups: { TGroup }? = nil
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}
local shake = Random.new()

local function add(platform: TPlatform, part: BasePart, off: CFrame)
	table.insert(platform.Pieces, { Part = part, Off = off })
end

local function newRock(name: string, size: Vector3, color: Color3, row: any): Part
	local part = Pour.NewPart(name, size)
	part.Material = (Enum.Material :: any)[row.mat or "Plastic"]
	part.MaterialVariant = row.variant or "Studs"
	part.Color = color
	return part
end

-- `along` studs round its edge from a corner: where, and whether that side runs along X.
local function edgeAt(size: Vector3, along: number): (number, number, boolean)
	local half = size / 2
	if along < size.X then return along - half.X, half.Z, true end
	if along < size.X + size.Z then return half.X, half.Z - (along - size.X), false end
	if along < size.X * 2 + size.Z then return half.X - (along - size.X - size.Z), -half.Z, true end
	return -half.X, (along - size.X * 2 - size.Z) - half.Z, false
end

-- Broken off all round: none two of one size, turn or lean, none so high it could be taken for floor.
local function breakEdge(platform: TPlatform, size: Vector3, random: Random, row: any, isStone: boolean?)
	local round = (size.X + size.Z) * 2
	local share = math.max(fxBudget.Share(), 0.4)
	local count = if isStone
		then math.max(math.round(STONE_BRICKS * share), 1)
		else math.max(math.round(round / BRICK_EVERY * share), 3)
	local at = random:NextNumber(0, round / count)
	for _ = 1, count do
		local x, z, isX = edgeAt(size, at % round)
		at += round / count * random:NextNumber(0.6, 1.4)
		local long, deep = random:NextNumber(1, 3.2), random:NextNumber(1, 2.4)
		local box = Vector3.new(if isX then long else deep, random:NextNumber(0.8, 1.5), if isX then deep else long)
		local color = platform.Color:Lerp(BURNT, random:NextNumber(0.35, 0.85))
		local turn = CFrame.Angles(
			math.rad(random:NextNumber(-13, 13)),
			math.rad(random:NextNumber(-32, 32)),
			math.rad(random:NextNumber(-13, 13))
		)
		-- Leaning, a corner of it stands higher than its middle.
		local low = random:NextNumber(BRICK_LOW.Min, BRICK_LOW.Max) + (long + deep) * 0.07
		add(
			platform,
			newRock("PlatformBrick", box, color, row),
			CFrame.new(x * 1.03, size.Y / 2 - low - box.Y / 2, z * 1.03) * turn
		)
	end
	if isStone then return end
	local chips = math.max(math.round(round / CHIP_EVERY * share), 1)
	at = random:NextNumber(0, round)
	for _ = 1, chips do
		local x, z, isX = edgeAt(size, at % round)
		at += round / chips * random:NextNumber(0.6, 1.4)
		local long = math.min(random:NextNumber(0.9, 2.6), if isX then size.X else size.Z)
		local out, tall = random:NextNumber(0.18, CHIP_OUT), random:NextNumber(0.4, 0.8)
		-- Half in the top, half out of it, never past its corner.
		local half = size / 2
		if isX then
			x = math.clamp(x, long / 2 - half.X, half.X - long / 2)
		else
			z = math.clamp(z, long / 2 - half.Z, half.Z - long / 2)
		end
		add(
			platform,
			newRock(
				"PlatformChip",
				Vector3.new(if isX then long else out * 2, tall, if isX then out * 2 else long),
				platform.Color:Lerp(BURNT, random:NextNumber(0, 0.25)),
				row
			),
			CFrame.new(x, half.Y - CHIP_LOW - tall / 2, z)
		)
	end
end

-- `row` is the field's of it, `lava` how high the great lava lies there.
-- isStone: one that stands through the ordinary waves, all in one block and with little broken off it: there are forty, and they are paid for all that while.
local function newPlatform(slab: any, row: any, lava: number, isStone: boolean?): TPlatform
	local random = Random.new(slab.Number * 131 + math.floor(slab.Size.X * 10))
	local size = slab.Size :: Vector3
	-- Lighter than the ground it broke from: it is the one light thing in the dark, and has to be found on a phone.
	local color = if row.color then Color3.fromRGB(row.color[1], row.color[2], row.color[3]) else Air.FloorColor()
	local isBrown = color.R > color.G and color.G > color.B
	-- The third giant's light in the cave is all red, and dark: as light as a colour goes, and paler.
	local isDark = Tune.Stage == 3 and not isBrown
	local lit = math.max(
		(if isBrown then SEEN elseif isDark then 1 else SEEN_COLD) / math.max(color.R, color.G, color.B, 0.01),
		1
	)
	color = Color3.new(math.min(color.R * lit, 1), math.min(color.G * lit, 1), math.min(color.B * lit, 1))
	-- And brown ground paler: under the dig's red light it was the lava's own dark red.
	if isBrown or isDark then
		local grey = (color.R + color.G + color.B) / 3
		color = color:Lerp(Color3.new(grey, grey, grey):Lerp(PALE, 0.5), PALER)
	end
	local over = slab.Frame.Position.Y + size.Y / 2 - lava
	local thick = if isStone then over + UNDER else TOP
	local top = newRock("PlatformTop", Vector3.new(size.X, thick, size.Z), color, row)
	local line = Pour.NewPart(
		"PlatformLine",
		Vector3.new(size.X - NARROW + LINE_OUT * 2, LINE_TALL, size.Z - NARROW + LINE_OUT * 2)
	)
	line.Material, line.Color = Enum.Material.Neon, Tune.EMBER
	-- Whole and not a see-through picture: that was drawn over the warnings, whichever lay higher.
	local shore = Pour.NewPart("PlatformShore", Vector3.new(size.X + SHORE_OUT * 2, 0.3, size.Z + SHORE_OUT * 2))
	shore.Material, shore.Color = Enum.Material.Neon, Tune.SHUT
	local picture = Instance.new("Texture")
	picture.Face, picture.Texture = Enum.NormalId.Top, Tune.IMAGES.Low
	picture.StudsPerTileU, picture.StudsPerTileV = Pour.SKIN, Pour.SKIN
	picture.OffsetStudsU, picture.OffsetStudsV = random:NextInteger(0, 31), random:NextInteger(0, 31)
	picture.Parent = shore
	local platform: TPlatform = {
		Slab = slab,
		Pieces = {},
		Top = top,
		Line = line,
		Shore = shore,
		HasShore = false,
		Color = color,
		Lava = lava,
		Down = -1,
		Glow = -1,
		IsTipped = false,
		Sinking = nil,
		Gone = nil,
		Back = nil,
		HasSplashed = false,
		HasRisen = false,
		IsShown = false,
	}
	local rest = slab.Frame :: CFrame
	local flat = CFrame.lookAlong(rest.Position, rest.LookVector * Vector3.new(1, 0, 1))
	add(platform, top, CFrame.new(0, size.Y / 2 - thick / 2, 0))
	local tall = over + UNDER - TOP
	if isStone then
		line.Size += Vector3.new(NARROW, 0, NARROW)
	else
		add(
			platform,
			newRock("PlatformRock", Vector3.new(size.X - NARROW, tall, size.Z - NARROW), color:Lerp(BURNT, 0.72), row),
			CFrame.new(0, size.Y / 2 - TOP - tall / 2, 0) * CFrame.Angles(0, math.rad(random:NextNumber(-2.5, 2.5)), 0)
		)
	end
	-- These two lie level on the lava, however it is tipped.
	local level = rest:Inverse() * flat
	add(platform, line, level * CFrame.new(0, size.Y / 2 - over + LINE_OVER - LINE_TALL / 2, 0))
	add(
		platform,
		shore,
		level
			* CFrame.new(0, size.Y / 2 - over + SHORE_OVER - 0.15, 0)
			* CFrame.Angles(0, math.rad(random:NextNumber(-SHORE_TURN, SHORE_TURN)), 0)
	)
	breakEdge(platform, size, random, row, isStone)
	return platform
end

-- The stones of a stage; `ownAt` is the top of its own lava at a place.
function Platforms.StandStones(
	home: Instance,
	course: { any },
	rows: { any },
	ownAt: (x: number, z: number) -> number?,
	rest: () -> ()
)
	folder = home
	for index, slab in course do
		if not slab.IsWaves then continue end
		local at = slab.Frame.Position
		nearby = nil
		table.insert(stones, newPlatform(slab, rows[index] or {}, ownAt(at.X, at.Z) or at.Y, true))
		rest()
	end
end

-- `rows` the field's Course, in coreTide's own order; `lavaAt` the great lava's top at a place, `ownAt` the stage's own (which one that comes with the fall is left standing in).
-- `rest` is called between two of them.
function Platforms.Start(
	home: Instance,
	course: { any },
	rows: { any },
	lavaAt: (x: number, z: number) -> number,
	ownAt: (x: number, z: number) -> number?,
	rest: () -> ()
)
	folder, groups = home, nil
	for index, slab in course do
		if slab.IsWaves then continue end
		local at = slab.Frame.Position
		local lava = if slab.IsAfter then ownAt(at.X, at.Z) else nil
		nearby = nil
		table.insert(platforms, newPlatform(slab, rows[index] or {}, lava or lavaAt(at.X, at.Z)))
		rest()
	end
end

-- isDry: no lava round it yet, and its line is the light of what is safe, not of what burns.
local function light(platform: TPlatform, glow: number, isDry: boolean)
	-- 0 dark, 1 the lava's own, 2 white-hot, on tenths.
	local step = math.round(glow * 10)
	local kind = if isDry then -step - 1 else step
	if kind == platform.Glow then return end
	platform.Glow = kind
	local share = step / 10
	platform.Line.Color = if isDry
		then Tune.SHUT:Lerp(SAFE, math.min(share, 1))
		elseif share <= 1 then Tune.SHUT:Lerp(Tune.HOT, share)
		else Tune.HOT:Lerp(Color3.fromRGB(255, 236, 190), share - 1)
	Pour.Writes += 1
end

-- The warning on one that goes under: a giant's own (its rim round all its blocks, a fill that runs out over it and is full as it goes), on a part of its own
-- that is moved as the platform is, so it shakes and leans with it.
local function newLeave(number: number): TLeave
	local host = Pour.NewPart("PlatformLeave", Vector3.one * 0.2)
	host.Transparency = 1
	host.CFrame = CFrame.identity
	local slabs = {}
	for _, platform in platforms do
		if platform.Slab.Number == number and not platform.Slab.IsAfter then table.insert(slabs, platform.Slab) end
	end
	-- Along its greatest block, the way it is longer; it leans over that way too, which end is its own.
	local main = slabs[1]
	local along = if main.HalfZ >= main.HalfX then main.Frame.ZVector else main.Frame.XVector
	if number % 2 == 0 then along = -along end
	local leave: TLeave = {
		Host = host,
		Rims = {},
		Fills = {},
		Edges = {},
		Middle = main.Frame.Position,
		Axis = UP:Cross(along).Unit,
		From = math.huge,
		To = -math.huge,
		Share = -1,
		CrumbAt = 0,
	}
	floorRims.Around(slabs, floorRims.ALL, function(a, b, inner, top)
		table.insert(leave.Edges, { A = a, B = b, Top = top })
		table.insert(
			leave.Rims,
			floorRims.Strip(host, "PlatformLeave", a, b, inner, top, LEAVE_LIFT + 0.04 + #leave.Rims % 3 * 0.012)
		)
	end)
	for index, slab in slabs do
		local frame = slab.Frame :: CFrame
		local best, half, wide = frame.ZVector, slab.HalfZ, slab.HalfX * 2
		if math.abs(frame.XVector:Dot(along)) > math.abs(best:Dot(along)) then
			best, half, wide = frame.XVector, slab.HalfX, slab.HalfZ * 2
		end
		if best:Dot(along) < 0 then best = -best end
		local low = frame.Position + frame.YVector * (slab.HalfY + LEAVE_LIFT + index * 0.008) - best * half
		local from = low:Dot(along)
		leave.From, leave.To = math.min(leave.From, from), math.max(leave.To, from + half * 2)
		table.insert(leave.Fills, {
			Strip = floorSign.New(host, false, "PlatformLeave", true),
			Low = low,
			Way = best,
			Up = frame.YVector,
			Long = half * 2,
			Wide = wide,
			From = from,
		})
	end
	host.Parent = folder
	return leave
end

local function dropLeave(number: number)
	local leave = leaves[number]
	if not leave then return end
	leaves[number] = nil
	-- Its strips are its own.
	leave.Host:Destroy()
end

-- `share` of the way to its going, `glow` its rim's beat.
local function paintLeave(leave: TLeave, share: number, glow: number)
	if share ~= leave.Share then
		leave.Share = share
		local front = leave.From + (leave.To - leave.From) * share
		for _, fill in leave.Fills do
			local far = math.clamp(front - fill.From, 0, fill.Long)
			floorSign.Show(fill.Strip, far > 0.05)
			if far > 0.05 then floorSign.Lay(fill.Strip, fill.Low, fill.Low + fill.Way * far, fill.Up, fill.Wide) end
		end
		Pour.Writes += #leave.Fills * 2
	end
	for index, fill in leave.Fills do
		reusableStrips[index] = fill.Strip
	end
	floorSign.Paint(reusableStrips, LEAVE, LEAVE_CLEAR, 1.15, 0)
	table.clear(reusableStrips)
	for _, rim in leave.Rims do
		floorSign.Show(rim, true)
	end
	floorSign.Paint(leave.Rims, LEAVE_RIM, 0, glow, 0)
end

-- How it stands `u` of the way to its going: shaken and leaning, all its blocks as one.
local function tipOf(leave: TLeave, number: number, u: number): CFrame
	local own = number * 2.4
	local shaken = SHAKES * (0.5 + 0.5 * u)
	local off = Vector3.new(
		math.sin(clock * 47 + own),
		math.sin(clock * 39 + own * 2) * 0.5,
		math.sin(clock * 53 + own * 3)
	) * shaken
	local lean = LEANS * u * u + ROCKS_OVER * u * math.sin(clock * 21 + own)
	local middle = CFrame.new(leave.Middle)
	return CFrame.new(off) * middle * CFrame.fromAxisAngle(leave.Axis, lean) * middle:Inverse()
end

-- Bits of it fall off its edge into the lava.
local function crumble(leave: TLeave, platform: TPlatform, tip: CFrame, u: number)
	if clock < leave.CrumbAt or #leave.Edges == 0 then return end
	leave.CrumbAt = clock + CRUMB_EVERY * (1.4 - u) / math.max(fxBudget.Share(), 0.3)
	local edge = leave.Edges[shake:NextInteger(1, #leave.Edges)]
	local at = edge.A:Lerp(edge.B, shake:NextNumber())
	local from = tip * Vector3.new(at.X, edge.Top - 0.3, at.Z)
	local color = platform.Color:Lerp(BURNT, shake:NextNumber(0, 0.3))
	Air.Chip(color, from, platform.Lava)
end

local function move(platform: TPlatform, down: number, jitter: number, rock: number, tip: CFrame?)
	if down == platform.Down and jitter == 0 and not tip and not platform.IsTipped and not isRattled then return end
	platform.IsTipped = tip ~= nil
	platform.Down = down
	local frame = platform.Slab.Frame - UP * down
	if tip then frame = tip * platform.Slab.Frame - UP * down end
	local broken = platform.Broken
	if broken then
		local since = math.max(clock - broken.From - broken.Late, 0)
		local u = math.min(since / BREAK_TIPS, 1)
		-- Struck: over at once, a little back, and on over as it goes under.
		local turn = BREAK_LEAN * (1 - (1 - u) ^ 3) + BREAK_ROLLS * math.max(since - BREAK_HANGS, 0) ^ 2
		frame = CFrame.new(frame.Position) * CFrame.fromAxisAngle(broken.Axis, math.min(turn, 1.35)) * frame.Rotation
	end
	if jitter > 0 then
		frame = CFrame.new(
			shake:NextNumber(-jitter, jitter),
			shake:NextNumber(-jitter, 0),
			shake:NextNumber(-jitter, jitter)
		) * frame
	end
	if rock > 0 then
		local own = platform.Slab.Number * 2.4
		frame *= CFrame.Angles(math.sin(clock * 19 + own) * rock, 0, math.sin(clock * 23 + own * 1.7) * rock)
	end
	for _, piece in platform.Pieces do
		table.insert(reusableParts, piece.Part)
		-- The shore is the lava's: it stays on it, whatever the rock does.
		table.insert(reusableFrames, frame * piece.Off)
	end
end

local function flush()
	if #reusableParts == 0 then return end
	Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	Pour.Writes += #reusableParts
	table.clear(reusableParts)
	table.clear(reusableFrames)
end

local function show(platform: TPlatform, isShown: boolean)
	if platform.IsShown == isShown then return end
	platform.IsShown = isShown
	for _, piece in platform.Pieces do
		if piece.Part == platform.Shore and not platform.HasShore then continue end
		piece.Part.Parent = if isShown then folder else nil
	end
end

local function setShore(platform: TPlatform, isWet: boolean)
	if platform.HasShore == isWet then return end
	platform.HasShore = isWet
	platform.Shore.Parent = if isWet and platform.IsShown then folder else nil
end

local function splash(platform: TPlatform, fire: number)
	local at, size = platform.Slab.Frame.Position, platform.Slab.Size
	for corner = 0, 3 do
		local x = if corner % 2 == 0 then -1 else 1
		local z = if corner < 2 then -1 else 1
		local off = platform.Slab.Frame:VectorToWorldSpace(Vector3.new(x * size.X * 0.45, 0, z * size.Z * 0.45))
		Air.Flame(Vector3.new(at.X, platform.Lava + 0.3, at.Z) + off * Vector3.new(1, 0, 1), fire)
	end
end

-- Where each is at `seconds` of `phase` (coreTide's), `now` the stage's clock. `arrives` says when the front is at a place, in the phase's seconds; `passed` whether the
-- lava lies round it.
function Platforms.Step(phase: number, seconds: number, boss: number, now: number, arrives: (at: Vector3) -> number)
	clock = now
	local EPhases = coreTide.EPhases
	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	stays = math.huge
	local left = rattled * math.exp((rattledAt - os.clock()) / RATTLE_GOES)
	if left < 0.03 then left = 0 end
	isRattled = rattled > 0
	if left == 0 then rattled = 0 end
	for _, platform in platforms do
		local slab = platform.Slab
		local isLast = slab.IsAfter
		if isLast and phase ~= EPhases.Fall then
			show(platform, false)
			continue
		end
		local down, glow, jitter = 0, 1, 0
		-- In how long the lava is by, of one that tells that it stays; and how far one that goes under is on its way there.
		local lands: number?, leaving: number? = nil, nil
		if isLast then
			-- It comes up as the front goes by.
			local since = seconds - arrives(slab.Frame.Position) + 0.35
			if since < 0 then continue end
			down = coreTide.Tune.DEPTH * (1 - math.min(since / 0.9, 1)) ^ 2
			glow = 1 + math.clamp(1 - since / 2.4, 0, 1)
			if not platform.HasRisen then
				platform.HasRisen = true
				splash(platform, 7)
				Heard.PlatformUp(slab.Number, slab.Frame.Position)
			end
		elseif phase == EPhases.Told then
			down = coreTide.Under(slab, seconds)
			if not platform.HasRisen and down < coreTide.Tune.DEPTH and seconds < 3 then
				platform.HasRisen = true
				Air.Dust(slab.Frame.Position + UP * slab.Size.Y / 2, 14)
				Heard.PlatformUp(slab.Number, slab.Frame.Position, true)
				Air.OnFeel(slab.Frame.Position, 0.9, 0.5)
			end
			local u = math.clamp((seconds - 0.6) / 1.6, 0, 1)
			-- It breathes brighter and brighter till the lava comes.
			glow = u * (0.7 + 0.42 * (0.5 - 0.5 * math.cos(seconds * 4.2)))
			if u > 0 then lands = math.max(coreTide.Tune.TOLD - seconds, 0.01) end
			jitter = if down > 0 and down < coreTide.Tune.DEPTH then 0.04 else 0
		elseif phase == EPhases.Rise then
			local since = seconds - arrives(slab.Frame.Position)
			-- The front goes by: white-hot at its foot, and slowly the lava's own.
			glow = if since < 0 then 0.95 + 0.2 * math.cos(seconds * 4.2) else 1 + math.clamp(1 - since / 1.6, 0, 1)
			if since < 0 then lands = -since end
		elseif phase == EPhases.Fall then
			local since = seconds - arrives(slab.Frame.Position)
			glow = 1 - math.clamp(since / 2.5, 0, 1) * 0.8
			down = coreTide.FallUnder(slab, seconds, boss)
			local isGoing = down > 0 and down < coreTide.Tune.DEPTH
			jitter = if isGoing then 0.04 else 0
			if isGoing and not platform.HasSplashed then
				platform.HasSplashed = true
				Air.Dust(
					slab.Frame.Position,
					if isInScene and (slab.Frame.Position - eye).Magnitude < LENS_CLEAR then 3 else 12
				)
			end
		end
		local sinking = platform.Sinking
		if sinking then
			local since = clock - sinking
			local warns = coreTide.Tune.SINKS_WARNS
			down = math.max(down, coreTide.SinkUnder(since))
			if since < warns then
				-- Hot, dark, hot, faster and faster: never pale, that is what stays.
				glow = 0.5 + 0.5 * math.cos(since * since * BLINKS + since * 6)
				leaving = since / warns
			elseif not platform.HasSplashed then
				platform.HasSplashed = true
				splash(platform, 9)
				Air.OnFeel(slab.Frame.Position, 1.2, 0.35)
			end
			if since > warns + coreTide.Tune.SINKS_UNDER + 0.4 then
				platform.Sinking, platform.HasSplashed = nil, false
				down = 0
				splash(platform, 6)
			end
		end
		local broken = platform.Broken
		if broken then
			local since = clock - broken.From - broken.Late
			glow = 1.2
			if since > 0 then
				if not platform.HasSplashed then
					platform.HasSplashed = true
					-- Dust alone: fire off its corners would stand before who fell on it.
					Air.Dust(slab.Frame.Position + UP * slab.Size.Y / 2, 5)
				end
				down = 0.7 * math.min(since / 0.12, 1) + BREAK_FALLS * math.max(since - BREAK_HANGS, 0) ^ 2
				jitter = if since < BREAK_HANGS then 0.05 else 0.02
				if down > coreTide.Tune.DEPTH + 3 then
					show(platform, false)
					continue
				end
			end
		end
		local gone = platform.Gone
		if gone then
			local since = clock - gone.From
			if since < gone.Seconds then
				local u = since / math.max(gone.Seconds, 0.01)
				glow = 0.5 + 0.5 * math.cos(since * (5 + 5 * u))
				leaving = u
			else
				local u = math.min((since - gone.Seconds) / 1.1, 1)
				down = coreTide.Tune.DEPTH * u * u
				if not platform.HasSplashed and gone.Seconds > 0 then
					platform.HasSplashed = true
					splash(platform, 9)
				end
			end
		end
		local back = platform.Back
		if back then
			local u = math.min((clock - back) / coreTide.Tune.COMES, 1)
			down = math.max(down, coreTide.Tune.DEPTH * (1 - u) ^ 2)
			if u >= 1 then platform.Back = nil end
		end
		-- Hot rock under a lens close by: darker than the lava round it, or its edge is the brightest thing in the picture.
		if isInScene then
			glow, lands = math.min(glow, 0.7), nil
		end
		show(platform, broken ~= nil or down < coreTide.Tune.DEPTH - 0.01)
		light(
			platform,
			glow,
			not isInScene
				and (phase == EPhases.Told or (phase == EPhases.Rise and seconds < arrives(slab.Frame.Position)))
		)
		if lands then stays = math.min(stays, lands) end
		local number, tip = slab.Number, nil
		-- Its warning goes under with it.
		if leaves[number] and (sinking or gone) and down > 0 and down < coreTide.Tune.DEPTH - 0.01 then leaving = 1 end
		if leaving and not isInScene then
			local leave = leaves[number]
			if not leave then
				leave = newLeave(number)
				leaves[number] = leave
			end
			tip = tips[number]
			if not tip then
				-- The first of its blocks: the rest go as it does.
				local made = tipOf(leave :: TLeave, number, leaving)
				tips[number], tip = made, made
				paintLeave(leave :: TLeave, math.round(leaving * SWEEPS) / SWEEPS, if glow > 0.5 then 1.7 else 1.15)
				if down == 0 then crumble(leave :: TLeave, platform, made, leaving) end
				table.insert(reusableParts, (leave :: TLeave).Host)
				table.insert(reusableFrames, made - UP * down)
			end
		elseif leaves[number] then
			dropLeave(number)
		end
		-- The lava is there as the front has gone by, and not as it goes back; what comes with the fall stands in lava that stays.
		local passed = seconds - arrives(slab.Frame.Position)
		setShore(
			platform,
			isLast
				or phase == EPhases.Up
				or (phase == EPhases.Rise and passed > 0.2)
				or (phase == EPhases.Fall and passed < 0)
		)
		if not platform.IsShown then continue end
		move(platform, down, math.max(jitter, RATTLES * left), ROCKS * left, tip)
	end
	table.clear(tips)
	isRattled = false
	flush()
end

function Platforms.InScene(isOn: boolean)
	isInScene = isOn
end

local function readGroups(): { TGroup }
	local list: { TGroup } = {}
	local byNumber: { [number]: TGroup } = {}
	for _, platform in platforms do
		local slab = platform.Slab
		if slab.IsAfter then continue end
		local group = byNumber[slab.Number]
		if not group then
			-- The first is its greatest block.
			group = { Slabs = {}, At = slab.Frame.Position, Reach = slab.Reach }
			byNumber[slab.Number] = group
			table.insert(list, group)
		end
		table.insert(group.Slabs, slab)
	end
	return list
end

-- Those that tell that they stay, and in how long the lava is by the first: nil where none has to.
function Platforms.Staying(): ({ any }?, number)
	if stays == math.huge then return nil, 0 end
	local known = groups or readGroups()
	groups = known
	return known, stays
end

-- Something heavy came down near them, `size` 1 a whole blow: all of them rock in the lava, and lie still again.
function Platforms.Rattle(size: number)
	local now = os.clock()
	rattled = math.max(rattled * math.exp((rattledAt - now) / RATTLE_GOES), size)
	rattledAt = now
end

-- A giant falls on platform `number`, his weight at `at`: it gives `late` seconds from now.
function Platforms.Break(number: number, at: Vector3, late: number)
	for _, platform in platforms do
		if platform.Slab.Number ~= number or platform.Broken then continue end
		local out = (platform.Slab.Frame.Position - at) * Vector3.new(1, 0, 1)
		local way = if out.Magnitude > 0.1 then out.Unit else Vector3.xAxis
		-- The side by him goes down, the far one up.
		platform.Broken = { From = clock, Axis = Vector3.new(-way.Z, 0, way.X).Unit, Late = late }
		platform.HasSplashed = false
	end
end

-- Platform `number` is told to go under, `since` seconds ago.
function Platforms.Sink(number: number, since: number)
	for _, platform in platforms do
		if platform.Slab.Number == number then
			if not platform.Sinking then Heard.PlatformSinks(platform.Slab.Frame.Position, since) end
			platform.Sinking, platform.HasSplashed = clock - since, false
		end
	end
end

-- Those of the Core's `level` go under for good, or all of them, told for `seconds`.
function Platforms.Drown(level: number, seconds: number, isAll: boolean)
	for _, platform in platforms do
		-- What comes with the fall is none of the fight's.
		if platform.Slab.IsAfter or platform.Gone then continue end
		if isAll or platform.Slab.Level == level then
			platform.Gone = { From = clock, Seconds = seconds, IsAll = isAll }
		end
	end
end

-- The flood runs back: a level's own that are under stay there, and every other stands again, as the server's do from this moment (DeepService's Tide).
function Platforms.Ebb()
	for _, platform in platforms do
		local gone = platform.Gone
		if not gone then continue end
		local isUnder = clock - gone.From >= gone.Seconds
		if isUnder and not gone.IsAll then continue end
		platform.Gone, platform.HasSplashed = nil, false
		if isUnder then platform.Back = clock end
	end
end

-- The stones at `seconds` of `phase` (Platforms.Step's), or with no tide `since` seconds after they began to come up. True while they move.
function Platforms.StepStones(phase: number, seconds: number, arrives: (at: Vector3) -> number, since: number): boolean
	local EPhases = coreTide.EPhases
	local isMoving = false
	for _, stone in stones do
		local share = 1
		if phase == EPhases.Rise then
			share = 1 - math.clamp((seconds - arrives(stone.Slab.Frame.Position)) / STONE_MOVES, 0, 1)
		elseif phase == EPhases.Up then
			share = 0
		elseif phase == EPhases.Fall then
			share = math.clamp((seconds - arrives(stone.Slab.Frame.Position) + 0.2) / STONE_MOVES, 0, 1)
		elseif phase == EPhases.Gone then
			-- One after another.
			share = math.clamp((since - stone.Slab.Number * 0.618 % 1) / STONE_MOVES, 0, 1)
		end
		if share < 1 then isMoving = true end
		show(stone, share > 0)
		light(stone, if share < 1 and not isInScene then 1.6 else 1, false)
		setShore(stone, true)
		if stone.IsShown then move(stone, coreTide.Tune.DEPTH * (1 - share) ^ 2, 0, 0) end
	end
	flush()
	return isMoving
end

local function readNearby(): { [number]: { TPlatform } }
	local map: { [number]: { TPlatform } } = {}
	for _, list in { platforms, kept, stones } do
		for _, platform in list do
			local at, reach = platform.Slab.Frame.Position, platform.Slab.Reach
			for column = (at.X - reach) // NEAR, (at.X + reach) // NEAR do
				for row = (at.Z - reach) // NEAR, (at.Z + reach) // NEAR do
					local key = column * ROW + row
					map[key] = map[key] or {}
					table.insert(map[key], platform)
				end
			end
		end
	end
	nearby = map
	return map
end

-- The part whose top is stood on there, nil off them all.
function Platforms.PartAt(x: number, z: number): BasePart?
	for _, platform in (nearby or readNearby())[x // NEAR * ROW + z // NEAR] or NONE do
		if platform.IsShown and platform.Down <= 0 and coreTide.TopAt(platform.Slab, x, z) then return platform.Top end
	end
	return nil
end

-- How high one stands at (x, z) now, nil where there is none or it is under.
function Platforms.TopAt(x: number, z: number): number?
	local best: number? = nil
	for _, platform in (nearby or readNearby())[x // NEAR * ROW + z // NEAR] or NONE do
		if not platform.IsShown then continue end
		local top = coreTide.TopAt(platform.Slab, x, z)
		if not top then continue end
		top -= math.max(platform.Down, 0)
		if top > platform.Lava and (not best or top > best) then best = top end
	end
	return best
end

local function drop(platform: TPlatform)
	for _, piece in platform.Pieces do
		piece.Part:Destroy()
	end
end

-- What stands of the stage before as the next one takes its place: handed over (Leave), to go under by itself there (Inherit, StepLeaving).
local leaving: { TPlatform } = {}
local leavingFrom = 0

function Platforms.Leave(): { TPlatform }
	local left = {}
	for _, list in { kept, stones } do
		for _, platform in list do
			if platform.IsShown then
				table.insert(left, platform)
			else
				drop(platform)
			end
		end
		table.clear(list)
	end
	nearby = nil
	return left
end

function Platforms.Inherit(home: Instance, left: { TPlatform }, now: number)
	leaving, leavingFrom = left, now
	for _, platform in left do
		for _, piece in platform.Pieces do
			piece.Part.Parent = home
		end
	end
end

function Platforms.StepLeaving(now: number)
	if #leaving == 0 then return end
	for index = #leaving, 1, -1 do
		local platform = leaving[index]
		-- One after another.
		local u = (now - leavingFrom - platform.Slab.Number * 0.618 % 1) / STONE_MOVES
		if u >= 1 then
			drop(platform)
			table.remove(leaving, index)
		elseif u > 0 then
			move(platform, coreTide.Tune.DEPTH * u * u, 0.03, 0)
		end
	end
	flush()
end

function Platforms.HasKept(): boolean
	return #kept > 0 or #stones > 0
end

function Platforms.DropKept()
	if #kept == 0 then return end
	nearby = nil
	for _, platform in kept do
		drop(platform)
	end
	table.clear(kept)
end

function Platforms.DropStones()
	for _, platform in leaving do
		drop(platform)
	end
	table.clear(leaving)
	nearby = nil
	for _, stone in stones do
		drop(stone)
	end
	table.clear(stones)
end

-- isFallen: those that came with the fall stay, till DropKept.
function Platforms.Clear(isFallen: boolean?, trash: { Instance })
	nearby = nil
	for _, platform in platforms do
		if isFallen and platform.IsShown and platform.Slab.IsAfter then
			table.insert(kept, platform)
			continue
		end
		for _, piece in platform.Pieces do
			if piece.Part.Parent then piece.Part.Parent = nil end
			table.insert(trash, piece.Part)
		end
	end
	flush()
	table.clear(platforms)
	for number in leaves do
		dropLeave(number)
	end
	groups, stays = nil, math.huge
end

return Platforms
