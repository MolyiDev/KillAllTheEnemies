-- A warned burst of lava out of whole floor (the server's, stage 2 on): the floor there parts into its own bricks with the light coming up between them,
-- no higher than the warning lies on it, so that is never covered; then they are thrown, a stepped column of lava stands in the hole for a moment and
-- falls back, and the hole cools dark at once (what glows burns, and this hits once). Every part is kept for the next one; nothing is stepped while none is up.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Air = require(script.Parent.Air)
local Pour = require(script.Parent.Pour)
local Tune = require(script.Parent.Tune)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Burst = {}

local UP = Vector3.yAxis
-- At once; past them the oldest gives way.
local MOST = 6
-- For a burst of this radius (another is scaled): the bricks (across and deep: from, wide), the seam between two, and the lava in them.
local RADIUS = 6
local BRICKS = table.freeze({
	table.freeze({ -2, -6, 4, 4 }),
	table.freeze({ -2, -2, 4, 4 }),
	table.freeze({ -2, 2, 4, 4 }),
	table.freeze({ -5.4, -4, 3.4, 4 }),
	table.freeze({ -5.4, 0, 3.4, 4 }),
	table.freeze({ 2, -4, 3.4, 4 }),
	table.freeze({ 2, 0, 3.4, 4 }),
}) :: { { number } }
local SEAM = 0.34
local BEDS = table.freeze({ Vector3.new(3.8, 0.4, 11.6), Vector3.new(10.4, 0.4, 7.6) })
-- Over the floor: the light, then the bricks over it, both under the warning's own lift (floorWarning's 0.05).
local LIT, LAID, THICK = 0.015, 0.04, 1.2
-- They tremble through the last SHAKES of the warning.
local SHAKES, SHAKE = 0.55, 0.05
-- The column: how wide and how high each step is, and how much after the first.
local STEPS = table.freeze({
	table.freeze({ 7, 3.4, 0 }),
	table.freeze({ 4.6, 8, 0.03 }),
	table.freeze({ 2.4, 13, 0.07 }),
}) :: { { number } }
local RISE, STANDS = 0.11, 0.85
local RUNS, LONG, WIDE = 26, 16, 6
local SIDES = { Enum.NormalId.Front, Enum.NormalId.Back, Enum.NormalId.Left, Enum.NormalId.Right }
-- The bricks: out, up and round, and how they fall.
local OUT, HIGH, SPIN, GRAVITY = NumberRange.new(4, 12), NumberRange.new(26, 44), 7, 88
-- The hole is dark this long after, and gone (down into the floor) between these.
local COOLS, COOL_STEPS = 0.5, 6
local SHUTS = NumberRange.new(1.5, 2.3)
local LIGHT_STEPS = 10

type TBrick = { Part: Part, Off: Vector3, Way: Vector3, Up: number, Axis: Vector3, Spin: number }
type TColumn = { Part: Part, Skins: { Texture } }
type TBurst = {
	Bricks: { TBrick },
	Beds: { Part },
	Columns: { TColumn },
	At: Vector3,
	Turn: CFrame,
	Scale: number,
	From: number,
	Blows: number,
	Lit: number,
	Cooled: number,
	HasBlown: boolean,
}

local folder: Instance? = nil
local going: { TBurst } = {}
local kept: { TBurst } = {}
local random = Random.new()
local reusableParts: { BasePart } = {}
local reusableFrames: { CFrame } = {}

local function build(): TBurst
	local bricks: { TBrick } = {}
	for index in BRICKS do
		bricks[index] = {
			Part = Pour.NewPart("BurstBrick", Vector3.one),
			Off = Vector3.zero,
			Way = Vector3.zero,
			Up = 0,
			Axis = UP,
			Spin = 0,
		}
	end
	local beds = {}
	for index in BEDS do
		local bed = Pour.NewPart("BurstBed", Vector3.one)
		bed.Material = Enum.Material.Neon
		beds[index] = bed
	end
	local columns = {}
	for index in STEPS do
		local part = Pour.NewPart("BurstColumn", Vector3.one)
		part.Material, part.Color = Enum.Material.Neon, Tune.HOT
		local skins = {}
		for _, face in SIDES do
			local skin = Instance.new("Texture")
			skin.Face, skin.Texture = face, Tune.IMAGES.Fall
			skin.StudsPerTileU, skin.StudsPerTileV = WIDE, LONG
			skin.Parent = part
			table.insert(skins, skin)
		end
		columns[index] = { Part = part, Skins = skins }
	end
	return {
		Bricks = bricks,
		Beds = beds,
		Columns = columns,
		At = Vector3.zero,
		Turn = CFrame.identity,
		Scale = 1,
		From = 0,
		Blows = 0,
		Lit = -1,
		Cooled = -1,
		HasBlown = false,
	}
end

local function takeOut(burst: TBurst)
	for _, brick in burst.Bricks do
		brick.Part.Parent = nil
	end
	for _, bed in burst.Beds do
		bed.Parent = nil
	end
	for _, column in burst.Columns do
		column.Part.Parent = nil
	end
end

function Burst.Start(home: Instance)
	folder = home
end

local function take(): TBurst
	if #going >= MOST then
		local oldest = table.remove(going, 1) :: TBurst
		takeOut(oldest)
		table.insert(kept, oldest)
	end
	return table.remove(kept) or build()
end

-- Its column alone, out of lava that something has come down in.
function Burst.Throw(clock: number, at: Vector3, radius: number)
	if not folder then return end
	local burst = take()
	takeOut(burst)
	burst.At, burst.Turn, burst.Scale = at, CFrame.Angles(0, random:NextNumber(0, math.pi), 0), radius / RADIUS
	burst.From, burst.Blows, burst.Lit, burst.Cooled, burst.HasBlown = clock, clock, -1, -1, true
	table.insert(going, burst)
end

-- One at `at` on the floor, blowing `seconds` from `clock`.
function Burst.Show(clock: number, at: Vector3, seconds: number, radius: number)
	local home = folder
	if not home or Air.IsOver then return end
	local burst = take()
	local result = sightCast(at + UP * 2, -UP * 6)
	local like = if result then result.Instance :: BasePart else nil
	local floor = if result then result.Position else at
	local scale = radius / RADIUS
	-- On the floor's own studs, turned a quarter or two.
	local turn = CFrame.Angles(0, math.pi / 2 * random:NextInteger(0, 3), 0)
	burst.At = Vector3.new(math.round(floor.X), floor.Y, math.round(floor.Z))
	burst.Turn, burst.Scale = turn, scale
	burst.From, burst.Blows, burst.Lit, burst.Cooled, burst.HasBlown = clock, clock + seconds, -1, -1, false
	for index, brick in burst.Bricks do
		local rect = BRICKS[index]
		local part = brick.Part
		part.Size = Vector3.new((rect[3] - SEAM) * scale, THICK, (rect[4] - SEAM) * scale)
		part.Material = if like then like.Material else Enum.Material.Plastic
		part.MaterialVariant = if like then like.MaterialVariant else "Studs"
		part.Color = if like then like.Color else Tune.CRUST
		brick.Off = turn * Vector3.new(rect[1] + rect[3] / 2, 0, rect[2] + rect[4] / 2) * scale
		local angle = random:NextNumber(0, 2 * math.pi)
		local way = if brick.Off.Magnitude > 0.5
			then brick.Off.Unit
			else Vector3.new(math.cos(angle), 0, math.sin(angle))
		brick.Way = way * random:NextNumber(OUT.Min, OUT.Max)
		brick.Up = random:NextNumber(HIGH.Min, HIGH.Max)
		brick.Axis = (way:Cross(UP) + way * random:NextNumber(-0.7, 0.7)).Unit
		brick.Spin = -random:NextNumber(0.5, 1) * SPIN
		part.CFrame = CFrame.new(burst.At + brick.Off + UP * (LAID - THICK / 2)) * turn
		part.Parent = home
	end
	for index, bed in burst.Beds do
		local size = BEDS[index]
		bed.Size = Vector3.new(size.X * scale, size.Y, size.Z * scale)
		bed.Color = Color3.new()
		bed.CFrame = CFrame.new(burst.At + UP * (LIT - size.Y / 2 - index * 0.004)) * turn
		bed.Parent = home
	end
	table.insert(going, burst)
end

local function blow(burst: TBurst)
	burst.HasBlown = true
	Air.Flame(burst.At + UP, 24)
	Air.Dust(burst.At + UP * 0.5, 8)
	Air.OnFeel(burst.At, 1.1, 0.32)
end

-- The light in the seams as it comes, and the hole's as it goes.
local function lightBeds(burst: TBurst, clock: number)
	if not burst.HasBlown then
		local u = math.clamp((clock - burst.From) / (burst.Blows - burst.From), 0, 1)
		local step = math.floor(u * LIGHT_STEPS)
		if step == burst.Lit then return end
		burst.Lit = step
		local share = step / LIGHT_STEPS
		local color =
			Color3.new():Lerp(Tune.EMBER, math.min(share * 3, 1)):Lerp(Tune.HOT, math.max(share - 0.3, 0) / 0.7)
		for _, bed in burst.Beds do
			bed.Color = color
		end
		return
	end
	local step = math.floor(math.clamp((clock - burst.Blows - 0.15) / COOLS, 0, 1) * COOL_STEPS)
	if step == burst.Cooled then return end
	burst.Cooled = step
	for _, bed in burst.Beds do
		bed.Color = Tune.FRESH:Lerp(Tune.SHUT, step / COOL_STEPS)
	end
end

local function stepColumns(burst: TBurst, clock: number)
	for index, column in burst.Columns do
		local spec = STEPS[index]
		local own = clock - burst.Blows - spec[3]
		local part = column.Part
		if own <= 0 then continue end
		if own >= STANDS then
			if part.Parent then part.Parent = nil end
			continue
		end
		local up = 1 - (1 - math.min(own / RISE, 1)) ^ 3
		local down = math.clamp((own - RISE) / (STANDS - RISE), 0, 1)
		local high = spec[2] * burst.Scale * up * (1 - down ^ 1.6)
		local wide = math.floor(spec[1] * burst.Scale * (1 - 0.3 * down) * 4 + 0.5) / 4
		part.Size = Vector3.new(wide, math.max(high, 0.05) + 1, wide)
		part.CFrame = CFrame.new(burst.At + UP * (math.max(high, 0.05) - 1) / 2) * burst.Turn
		if part.Parent == nil then part.Parent = folder end
		local run = math.floor(-clock * RUNS * (0.8 + 0.15 * index) * 8) / 8 % LONG
		for _, skin in column.Skins do
			skin.OffsetStudsV = run
		end
	end
end

local function stepBricks(burst: TBurst, clock: number)
	local age = clock - burst.Blows
	if age < -SHAKES then return end
	for index, brick in burst.Bricks do
		local part = brick.Part
		if part.Parent == nil then continue end
		local rest = burst.At + brick.Off + UP * (LAID - THICK / 2)
		if age < 0 then
			local u = 1 + age / SHAKES
			local shake = math.floor(math.sin(clock * 60 + index * 2.1) + 0.5) * SHAKE * u
			table.insert(reusableParts, part)
			table.insert(reusableFrames, CFrame.new(rest + brick.Way.Unit * shake) * burst.Turn)
			continue
		end
		local at = rest + brick.Way * age + UP * (brick.Up * age - GRAVITY / 2 * age * age)
		-- Down through the floor, and gone.
		if at.Y < burst.At.Y - 2.6 then
			part.Parent = nil
			continue
		end
		table.insert(reusableParts, part)
		table.insert(reusableFrames, CFrame.new(at) * CFrame.fromAxisAngle(brick.Axis, brick.Spin * age) * burst.Turn)
	end
end

-- True once it is over.
local function stepBurst(burst: TBurst, clock: number): boolean
	if not burst.HasBlown and clock >= burst.Blows then blow(burst) end
	lightBeds(burst, clock)
	stepBricks(burst, clock)
	local age = clock - burst.Blows
	if age < 0 then return false end
	stepColumns(burst, clock)
	if age < SHUTS.Min then return false end
	-- The dark hole goes down into the floor.
	local down = math.clamp((age - SHUTS.Min) / (SHUTS.Max - SHUTS.Min), 0, 1)
	for index, bed in burst.Beds do
		table.insert(reusableParts, bed)
		table.insert(
			reusableFrames,
			CFrame.new(burst.At + UP * (LIT - BEDS[index].Y / 2 - index * 0.004 - 0.05 * down * down)) * burst.Turn
		)
	end
	return down >= 1
end

function Burst.Step(clock: number)
	if #going == 0 then return end
	table.clear(reusableParts)
	table.clear(reusableFrames)
	for index = #going, 1, -1 do
		local burst = going[index]
		if not stepBurst(burst, clock) then continue end
		takeOut(burst)
		table.insert(kept, burst)
		table.remove(going, index)
	end
	if #reusableParts > 0 then
		Workspace:BulkMoveTo(reusableParts, reusableFrames, Enum.BulkMoveMode.FireCFrameChanged)
	end
end

function Burst.Clear()
	for _, list in { going, kept } do
		for _, burst in list do
			for _, brick in burst.Bricks do
				brick.Part:Destroy()
			end
			for _, bed in burst.Beds do
				bed:Destroy()
			end
			for _, column in burst.Columns do
				column.Part:Destroy()
			end
		end
		table.clear(list)
	end
	folder = nil
end

return Burst
