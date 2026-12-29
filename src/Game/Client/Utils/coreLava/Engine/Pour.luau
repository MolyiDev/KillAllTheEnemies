-- The lava itself: a Neon slab a box, poured in from the side its neighbour gave it, its skin (a sheet of cooled crust with
-- cracks, laid by its place in the world so it runs on from box to box) closing over it as it cools and then drifting for
-- good a pixel at a time; and the falls down the walls. Its edge cools into patches of crust (a picture of each map's lava, still), and the great pool
-- falls back from its crest to lie under its broken steps (Rim), one slab of it then. At rest it writes a few offsets a frame, those near the view alone:
-- the coolest lava lies still, and below High all but the pool does, skin and edge one picture.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Pour = {}

type TBox = coreField.TBox

local PIXELS = 8
-- The skin's picture is this wide (studs), and drifts this fast (studs a second), in whole pixels.
local SKIN = 32
local DRIFT = 0.4
Pour.SKIN = SKIN
-- Each box's skin is moved this often a second at most, and none past FAR.
local DRIFTS = 3.2
-- And no more than this many skins a frame, however many lie there.
local MOST = 10
local FAR = 210
-- It swells over its height as it comes in, and settles.
local SWELL = 0.55
local SWELL_SECONDS = 1.1
-- The great pool fills from its floor over this long, and crests this much over its rim before it lies down.
local FILL_SECONDS = 1.35
local CREST, CREST_SECONDS = 0.8, 1.15
local POOL_OVER = coreField.EBBED - Tune.BURST
-- It falls back from this long after the burst till then, and is one slab from this far under its edge.
local EBBS = 1.5
local UNDER_EDGE = 0.1
-- The cooled edge comes over it from this long after its front, a step of EDGE_STEPS at a time, and is there by SETTLED.
local EDGE_FROM, EDGE_STEPS = 1.3, 5
-- How wide its pictures are: the great pool's, laid round the middle of it, and the other lava's, laid by the world's own studs.
local POOL_WIDE, ARMS_WIDE, SIDE_WIDE = 64, 128, 8
-- Lava this cool lies still.
local COOL = 0.34
-- Its skin is on it from its first frame and sets in steps of its picture: seconds after its front, each step begins.
-- By then it lies at rest.
local SETTLED = 2.5
local SETS = table.freeze({ 0, 0.5, 1.15, 2 })
-- The least heat the pool is drawn at.
local POOL_HEAT = 0.8
-- The lip rolling along its front.
local LIP = Vector3.new(1.3, 0.75, 1.3)
local LIPS = 26
-- A fall's picture, how fast it runs and how it comes down.
local FALL_LONG = 16
local FALL_SPEED = 9
local FALL_SECONDS = 1.3
local FALL_THICK = 0.7
-- A narrower run of it down its middle, standing proud and faster; and the rock its mouth is broken out of, pushed out of
-- the wall this long before it: (across in its widths, up, size, how far it leans).
local RUN_WIDE, RUN_PROUD, RUN_PACE = 0.42, 0.28, 1.45
local MOUTH_BEFORE, MOUTH_SECONDS = 0.9, 0.5
local MOUTH = table.freeze({
	table.freeze({ 0, 0.5, Vector3.new(1.32, 1.7, 2.6), 0.05 }),
	table.freeze({ -0.6, -1.4, Vector3.new(0.26, 3.6, 2), -0.09 }),
}) :: { { any } }

type TSheet = {
	Box: TBox,
	Part: Part,
	Skin: Texture,
	Color: number,
	-- How far its skin has set (SETS), and whether it lies at its height.
	Set: number,
	IsLevel: boolean,
	-- Its cooled edge, how much of that has come, and whether its skin is in the same picture, still.
	Edge: Texture?,
	Edged: number,
	IsStill: boolean,
	-- It comes over lava that lay there: as hot as that from the first, and no lip of its own.
	IsOver: boolean,
	Sides: { Texture },
	Lip: Part?,
	OffU: number,
	OffV: number,
}
type TFall = {
	Part: Part,
	Skin: Texture,
	Run: Part,
	RunSkin: Texture,
	Mouth: { BasePart },
	Out: number,
	Top: Vector3,
	Turn: CFrame,
	Wide: number,
	Long: number,
	At: number,
	Shown: number,
	OffV: number,
}

local folder: Instance? = nil
local mapName = ""
-- How far the skins are ahead of the clock.
local ahead = 0
-- And how far all that runs is behind it, once it runs slower.
local behind = 0
local isLean = false
local origin = Vector3.zero
-- The great pool: its boxes while it pours, one slab after.
local poolBoxes: { TBox } = {}
local poolLevel = 0
-- Its steps stand (Rim says when), so nothing shows beside the slab.
Pour.IsRimLaid = false
local waiting: { TSheet } = {}
local nextWaiting = 1
local pouring: { TSheet } = {}
local resting: { TSheet } = {}
local leftovers: { TSheet } = {}
-- The core's heat runs out through the lava that lay there: from when, how fast (studs a second), over so many studs of it, in so many steps.
local KINDLES_FROM, KINDLE_PACE, KINDLE_WIDE, KINDLE_STEPS = 1.4, 34, 40, 6
local kindling: { { Part: Part, To: Color3, From: Color3, Step: number } } = {}
local turnOf = 1
local falls: { TFall } = {}
local lips: { Part } = {}
Pour.Writes = 0

function Pour.NewPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

local function pixel(studs: number): number
	return math.floor(studs * PIXELS + 0.5) / PIXELS
end

-- The skin over a slab whose +X and +Z edges are at x1 and z1, drifted `drift`: a Top Texture is laid from that corner, so
-- the same point of the world shows the same point of the picture whichever box it is in.
-- The same for a skin of nobody's sheet (Shade's), as the lava's lies at `clock`, and how far that has drifted.
function Pour.DriftAt(clock: number): number
	return pixel((clock - behind) * DRIFT + ahead)
end

-- The drift at `clock` made `drift`: one stage's skins go on from the last one's.
function Pour.SetDrift(drift: number, clock: number)
	ahead = (drift - (clock - behind) * DRIFT) % SKIN
end

-- Everything that runs falls `by` seconds more behind.
function Pour.Lag(by: number)
	behind += by
end

function Pour.LaySkin(skin: Texture, x1: number, z1: number, clock: number)
	skin.OffsetStudsU, skin.OffsetStudsV = pixel(-x1) % SKIN, pixel(Pour.DriftAt(clock) - z1) % SKIN
	Pour.Writes += 2
end

local function layCorner(sheet: TSheet, x1: number, z1: number, drift: number)
	local u, v = pixel(-x1) % SKIN, pixel(drift - z1) % SKIN
	if u ~= sheet.OffU then
		sheet.OffU = u
		sheet.Skin.OffsetStudsU = u
		Pour.Writes += 1
	end
	if v == sheet.OffV then return end
	sheet.OffV = v
	sheet.Skin.OffsetStudsV = v
	Pour.Writes += 1
end

-- The pool is one heat right up to its lip: a cooler box at its side wore another picture, dark, and read as ground.
local function heatOf(box: TBox): number
	return if box.IsFirst then math.max(box.Heat, POOL_HEAT) else box.Heat
end

-- The picture of its skin `step` of the way to set.
local function skinOf(box: TBox, step: number): string
	local images, heat = Tune.IMAGES, heatOf(box)
	if step == 1 then return images.Grow1 end
	if step == 2 then return images.Grow2 end
	-- The hottest stay open: their crust is less than Grow3's.
	if step == 3 and heat < 0.67 then return images.Grow3 end
	return if heat < 0.34 then images.Low elseif heat < 0.67 then images.Mid else images.High
end

local function newSheet(box: TBox): TSheet
	local part = Pour.NewPart("Lava", Vector3.one)
	part.Material = Enum.Material.Neon
	local skin = Instance.new("Texture")
	skin.Face = Enum.NormalId.Top
	skin.StudsPerTileU, skin.StudsPerTileV = SKIN, SKIN
	skin.Parent = part
	return {
		Box = box,
		Part = part,
		Skin = skin,
		Color = -1,
		Set = 0,
		IsLevel = false,
		Edge = nil,
		Edged = 0,
		IsStill = not box.IsFirst and box.Picture ~= nil and (isLean or box.IsRiver or box.Heat < COOL),
		IsOver = false,
		Sides = {},
		Lip = nil,
		OffU = -1,
		OffV = -1,
	}
end

-- Its cooled edge laid over its skin, `share` of it there. A still one takes the skin's place once it is whole.
local function edge(sheet: TSheet, share: number)
	local step = math.floor(math.clamp(share, 0, 1) * EDGE_STEPS)
	if step == sheet.Edged then return end
	sheet.Edged = step
	local box, laid = sheet.Box, sheet.Edge
	if not laid then
		local images = Tune.IMAGES
		local image = if box.IsFirst
			then images.Pool[mapName]
			elseif box.Image then box.Image
			else Tune.PicturesOf(if sheet.IsStill and not box.IsRiver then "Still" else "Arms", mapName)[box.Picture or 0]
		if not image then return end
		local made = Instance.new("Texture")
		made.Name, made.Face, made.Texture, made.ZIndex = "Edge", Enum.NormalId.Top, image, 2
		local wide = if box.IsFirst then POOL_WIDE else ARMS_WIDE
		made.StudsPerTileU, made.StudsPerTileV = wide, wide
		if box.IsFirst then
			made.OffsetStudsU, made.OffsetStudsV = origin.X + wide / 2 - box.X1, origin.Z + wide / 2 - box.Z1
		else
			made.OffsetStudsU, made.OffsetStudsV = -box.X1 % wide, -box.Z1 % wide
		end
		made.Parent = sheet.Part
		sheet.Edge, laid = made, made
		for _, seen in box.Sides or {} do
			if isLean and not seen.IsStep then continue end
			local side = Instance.new("Texture")
			side.Name, side.Face, side.Texture = "Side", seen.Face, images.Side[mapName]
			side.StudsPerTileU, side.StudsPerTileV = SIDE_WIDE, SIDE_WIDE
			side.Parent = sheet.Part
			table.insert(sheet.Sides, side)
		end
	end
	if laid then laid.Transparency = 1 - step / EDGE_STEPS end
	for _, side in sheet.Sides do
		side.Transparency = 1 - step / EDGE_STEPS
	end
	if step == EDGE_STEPS and sheet.IsStill then sheet.Skin:Destroy() end
end

local function place(sheet: TSheet, x0: number, x1: number, z0: number, z1: number, top: number)
	local bottom = sheet.Box.Y - sheet.Box.Deep
	sheet.Part.Size = Vector3.new(x1 - x0, top - bottom, z1 - z0)
	sheet.Part.CFrame = CFrame.new((x0 + x1) / 2, (top + bottom) / 2, (z0 + z1) / 2)
end

local function hotOf(box: TBox): Color3
	return Tune.WARM:Lerp(Tune.HOT, math.clamp(heatOf(box) * 1.3, 0, 1))
end

-- `part`, of the stage before's heat at first, `heat` of the way from its cool to its hot; it takes this stage's (its colour now) as the front gets there.
local function kindle(part: Part, heat: number, clock: number)
	local was = Tune.WAS
	if not was or clock > Tune.Beats.Over then return end
	local own = { Part = part, To = part.Color, From = was.Warm:Lerp(was.Hot, heat), Step = 0 }
	part.Color = own.From
	table.insert(kindling, own)
end

local function stepKindling(clock: number)
	if #kindling == 0 then return end
	local front = (clock - Tune.LATER - KINDLES_FROM) * KINDLE_PACE
	for index = #kindling, 1, -1 do
		local own = kindling[index]
		local far = (own.Part.Position - origin).Magnitude
		local step = math.clamp(math.floor((front - far) / KINDLE_WIDE * KINDLE_STEPS), 0, KINDLE_STEPS)
		if step == own.Step then continue end
		own.Step = step
		own.Part.Color = own.From:Lerp(own.To, step / KINDLE_STEPS)
		Pour.Writes += 1
		if step < KINDLE_STEPS then continue end
		kindling[index] = kindling[#kindling]
		kindling[#kindling] = nil
	end
end

local function finish(sheet: TSheet, clock: number)
	local box = sheet.Box
	place(sheet, box.X0, box.X1, box.Z0, box.Z1, box.Y)
	sheet.Part.Color = hotOf(box)
	if box.At <= 0 or box.IsFirst then kindle(sheet.Part, math.clamp(heatOf(box) * 1.3, 0, 1), clock) end
	sheet.Skin.Texture = skinOf(box, #SETS)
	layCorner(sheet, box.X1, box.Z1, Pour.DriftAt(clock))
	if box.IsFirst or box.Picture then edge(sheet, 1) end
	sheet.Part.Parent = folder
	if not sheet.IsStill then table.insert(resting, sheet) end
end

local function dropLip(sheet: TSheet)
	local lip = sheet.Lip
	if not lip then return end
	sheet.Lip = nil
	lip.Parent = nil
	table.insert(lips, lip)
end

-- The great pool's level: one for all of it, whenever its front got to each part; up from the floor faster and faster, over
-- the rim, and down to where its steps show.
function Pour.PoolTop(box: TBox, clock: number): number
	local since = clock - Tune.BURST
	local filled = math.clamp(since / FILL_SECONDS, 0, 1)
	local crest = math.clamp((since - FILL_SECONDS * 0.72) / CREST_SECONDS, 0, 1)
	local ebb = math.clamp((since - EBBS) / (POOL_OVER - EBBS), 0, 1)
	return box.Floor
		+ (box.Rise - box.Floor) * filled ^ 1.5
		+ CREST * math.sin(math.pi * crest) ^ 2 * (1 - crest * 0.4)
		- (box.Rise - box.Y) * ebb * ebb * (3 - 2 * ebb)
end

-- Whether it has come to rest.
local function stepPour(sheet: TSheet, clock: number): boolean
	local box = sheet.Box
	local age = clock - box.At
	local x0, x1, z0, z1 = coreField.HotRect(box, clock)
	if x1 <= x0 then return false end
	local swell = math.clamp(age / SWELL_SECONDS, 0, 1)
	-- Up over its height as the push comes through, then back down onto it.
	local high = box.Y + SWELL * math.sin(math.pi * swell ^ 0.6) * (1 - swell * 0.5)
	local filled = 1
	if box.IsFirst then
		high = Pour.PoolTop(box, clock)
		filled = if clock < Tune.BURST + POOL_OVER then 0.99 else 1
	end
	if swell < 1 or filled < 1 then
		place(sheet, x0, math.max(x1, x0 + 0.1), z0, math.max(z1, z0 + 0.1), high)
	elseif not sheet.IsLevel then
		sheet.IsLevel = true
		place(sheet, box.X0, box.X1, box.Z0, box.Z1, box.Y)
	end
	if sheet.Part.Parent == nil then sheet.Part.Parent = folder end

	local way = box.Way
	if not box.IsFirst and age < box.Fill and way ~= Vector3.zero then
		local lip = sheet.Lip
		if not lip and not sheet.IsOver and #lips > 0 then
			lip = table.remove(lips) :: Part
			sheet.Lip = lip
			lip.Parent = folder
		end
		if lip then
			local isX = way.X ~= 0
			local front = if way.X > 0 then x1 elseif way.X < 0 then x0 elseif way.Z > 0 then z1 else z0
			local floor = box.Floor
			lip.Size = Vector3.new(if isX then LIP.X else x1 - x0, LIP.Y, if isX then z1 - z0 else LIP.Z)
			lip.CFrame = CFrame.new(
				if isX then front else (x0 + x1) / 2,
				floor + LIP.Y / 2 - 0.1,
				if isX then (z0 + z1) / 2 else front
			)
		end
	else
		dropLip(sheet)
	end

	local cooled = math.floor(math.clamp(age / 1.8, 0, 1) * 10)
	if cooled ~= sheet.Color then
		sheet.Color = cooled
		sheet.Part.Color = Tune.FRESH:Lerp(hotOf(box), if sheet.IsOver then 0.6 + cooled * 0.04 else cooled / 10)
	end
	local set = sheet.Set
	while set < #SETS and age >= SETS[set + 1] do
		set += 1
	end
	if set ~= sheet.Set then
		sheet.Set = set
		sheet.Skin.Texture = skinOf(box, set)
	end
	layCorner(sheet, x1, z1, Pour.DriftAt(clock))
	if box.Picture then edge(sheet, (age - EDGE_FROM) / (SETTLED - EDGE_FROM)) end
	return set == #SETS and sheet.IsLevel and (not box.Picture or sheet.Edged == EDGE_STEPS)
end

-- The great pool as one slab from here on: it lies under the bricks round it, whatever its outline was.
local function joinPool(clock: number)
	local whole = table.clone(poolBoxes[1])
	for _, box in poolBoxes do
		whole.X0, whole.X1 = math.min(whole.X0, box.X0), math.max(whole.X1, box.X1)
		whole.Z0, whole.Z1 = math.min(whole.Z0, box.Z0), math.max(whole.Z1, box.Z1)
		whole.Heat = math.max(whole.Heat, box.Heat)
		-- What a pit's fill is measured from is the same for all of it.
		whole.Floor = math.min(whole.Floor, box.Floor)
	end
	table.clear(poolBoxes)
	for index = #pouring, 1, -1 do
		local sheet = pouring[index]
		if not sheet.Box.IsFirst then continue end
		sheet.Part:Destroy()
		pouring[index] = pouring[#pouring]
		pouring[#pouring] = nil
	end
	local sheet = newSheet(whole)
	if clock > coreField.EBBED + SETTLED then
		finish(sheet, clock)
		return
	end
	sheet.Part.Color, sheet.Skin.Texture, sheet.Set = hotOf(whole), skinOf(whole, #SETS), #SETS
	table.insert(pouring, sheet)
end

-- Falling back, then its edge cools. True once it is at rest.
local function stepWhole(sheet: TSheet, clock: number): boolean
	local box = sheet.Box
	if not sheet.IsLevel then
		sheet.IsLevel = clock >= coreField.EBBED
		place(sheet, box.X0, box.X1, box.Z0, box.Z1, if sheet.IsLevel then box.Y else Pour.PoolTop(box, clock))
		if sheet.Part.Parent == nil then sheet.Part.Parent = folder end
	end
	layCorner(sheet, box.X1, box.Z1, Pour.DriftAt(clock))
	edge(sheet, (clock - coreField.EBBED + 0.5) / 1.6)
	return sheet.Edged == EDGE_STEPS
end

local function placeFall(fall: TFall, long: number)
	fall.Shown = long
	fall.Part.Size = Vector3.new(fall.Wide, long, FALL_THICK)
	fall.Part.CFrame = CFrame.new(fall.Top - Vector3.yAxis * long / 2) * fall.Turn * CFrame.new(0, 0, FALL_THICK * 0.2)
	fall.Run.Size = Vector3.new(fall.Wide * RUN_WIDE, long, FALL_THICK)
	fall.Run.CFrame = fall.Part.CFrame * CFrame.new(fall.Wide * 0.06, 0, RUN_PROUD)
end

-- Its mouth `share` of the way out of the wall.
local function placeMouth(fall: TFall, share: number)
	fall.Out = share
	for index, block in fall.Mouth do
		local row = MOUTH[index]
		block.Parent = folder
		block.CFrame = CFrame.new(fall.Top)
			* fall.Turn
			* CFrame.new(row[1] * fall.Wide, row[2], 0.3 - 2.6 * (1 - share))
			* CFrame.Angles(0, 0, row[4] * share)
	end
end

local function stepFalls(clock: number, eye: Vector3)
	for _, fall in falls do
		local age = clock - fall.At
		if fall.Out < 1 and age > -MOUTH_BEFORE then
			placeMouth(fall, 1 - (1 - math.min((age + MOUTH_BEFORE) / MOUTH_SECONDS, 1)) ^ 3)
		end
		if age < 0 then continue end
		if fall.Shown < fall.Long then
			-- Let go: it falls, faster and faster.
			local long = math.min(fall.Long * (age / FALL_SECONDS) ^ 1.7 + 0.3, fall.Long)
			if fall.Part.Parent == nil then
				fall.Part.Parent, fall.Run.Parent = folder, folder
			end
			placeFall(fall, long)
		end
		if (fall.Top - eye).Magnitude > FAR then continue end
		local v = pixel((clock - behind) * FALL_SPEED) % FALL_LONG
		if v == fall.OffV then continue end
		fall.OffV = v
		fall.Skin.OffsetStudsV = -v
		fall.RunSkin.OffsetStudsV = -pixel((clock - behind) * FALL_SPEED * RUN_PACE) % FALL_LONG
		Pour.Writes += 2
	end
end

-- Whether half of it comes over what lay there.
local function liesOver(box: TBox, left: { TBox }): boolean
	local under = 0
	for _, other in left do
		local wide = math.min(box.X1, other.X1) - math.max(box.X0, other.X0)
		local long = math.min(box.Z1, other.Z1) - math.max(box.Z0, other.Z0)
		if wide > 0 and long > 0 then
			under += wide * long
		end
	end
	return under > (box.X1 - box.X0) * (box.Z1 - box.Z0) * 0.5
end

-- The field's boxes and falls ready, those already poured at `clock` standing.
-- `left`: the lava of the stage before that this one's own takes over, lying there till that has come.
function Pour.Start(name: string, field: coreField.TField, home: Instance, clock: number, left: { TBox }?)
	folder, mapName, origin = home, name, field.Origin
	isLean = fxBudget.Share() < 1
	for _, box in field.Lava do
		Pace.Wait()
		if box.IsFirst then
			table.insert(poolBoxes, box)
			poolLevel = box.Rise
			if clock > coreField.EBBED then continue end
		end
		local sheet = newSheet(box)
		if clock > box.At + SETTLED then
			finish(sheet, clock)
		else
			sheet.IsOver = left ~= nil and liesOver(box, left)
			table.insert(waiting, sheet)
		end
	end
	for _, box in left or {} do
		Pace.Wait()
		local sheet = newSheet(box)
		sheet.IsStill = false
		finish(sheet, clock)
		table.insert(leftovers, sheet)
	end
	for index = 1, LIPS do
		Pace.Wait()
		local lip = Pour.NewPart("Lip", LIP)
		lip.Material = Enum.Material.Neon
		lip.Color = Tune.FRESH
		lips[index] = lip
	end
	for _, row in field.Falls do
		Pace.Wait()
		local turn = CFrame.Angles(0, math.rad(row.yaw), 0)
		local part = Pour.NewPart("LavaFall", Vector3.one)
		part.Material, part.Color = Enum.Material.Neon, Tune.HOT
		if row.at <= 0 then kindle(part, 1, clock) end
		local skin = Instance.new("Texture")
		skin.Face = Enum.NormalId.Back
		skin.Texture = Tune.IMAGES.Fall
		skin.StudsPerTileU, skin.StudsPerTileV = row.w, FALL_LONG
		skin.Parent = part
		local run = part:Clone()
		run.Name = "LavaRun"
		run.Color = Tune.HOT
		if row.at <= 0 then kindle(run, 1, clock) end
		local runSkin = run:FindFirstChildOfClass("Texture") :: Texture
		local mouth: { BasePart } = {}
		for index, spec in MOUTH do
			local size = spec[3]
			local block = Pour.NewPart("FallMouth", Vector3.new(size.X * row.w, size.Y, size.Z))
			block.Material, block.MaterialVariant, block.Color = Enum.Material.Plastic, "Studs", Tune.CRUST
			mouth[index] = block
		end
		local fall = {
			Part = part,
			Skin = skin,
			Run = run,
			RunSkin = runSkin,
			Mouth = mouth,
			Out = 0,
			Top = Vector3.new(row.x, row.top, row.z),
			Turn = turn,
			Wide = row.w,
			Long = row.top - row.foot,
			At = row.at,
			Shown = 0,
			OffV = -1,
		}
		if clock > row.at + FALL_SECONDS then
			placeFall(fall, fall.Long)
			placeMouth(fall, 1)
			part.Parent, run.Parent = folder, folder
		end
		table.insert(falls, fall)
	end
end

function Pour.Step(clock: number, dt: number)
	Pour.Writes = 0
	while waiting[nextWaiting] and clock >= waiting[nextWaiting].Box.At do
		table.insert(pouring, waiting[nextWaiting])
		nextWaiting += 1
	end
	local first = poolBoxes[1]
	if
		first
		and Pour.IsRimLaid
		and clock > Tune.BURST + EBBS
		and Pour.PoolTop(first, clock) < poolLevel - UNDER_EDGE
	then
		joinPool(clock)
	end
	for index = #pouring, 1, -1 do
		local sheet = pouring[index]
		local isOver = if sheet.Box.IsFirst and #poolBoxes == 0 then stepWhole(sheet, clock) else stepPour(sheet, clock)
		if not isOver then continue end
		pouring[index] = pouring[#pouring]
		pouring[#pouring] = nil
		if not sheet.IsStill then table.insert(resting, sheet) end
	end

	stepKindling(clock)
	for index = #leftovers, 1, -1 do
		local sheet = leftovers[index]
		-- 0: nothing comes over it, so it stays till all of it is over.
		local gone = sheet.Box.Gone or 0
		if gone <= 0 or clock < gone then continue end
		Pour.LetGo(sheet)
		sheet.Part:Destroy()
		leftovers[index] = leftovers[#leftovers]
		leftovers[#leftovers] = nil
	end

	local camera = Workspace.CurrentCamera
	local eye = if camera then camera.CFrame.Position else Vector3.zero
	stepFalls(clock, eye)
	-- A share of the skins each frame, round and round.
	local count = math.min(math.ceil(#resting * DRIFTS * math.min(fxBudget.Scale(), 1) * dt), #resting)
	for _ = 1, math.min(count, MOST) do
		turnOf = turnOf % #resting + 1
		local sheet = resting[turnOf]
		local box = sheet.Box
		local reach = Vector3.new((box.X0 + box.X1) / 2, box.Y, (box.Z0 + box.Z1) / 2) - eye
		if reach.Magnitude > FAR then continue end
		layCorner(sheet, box.X1, box.Z1, Pour.DriftAt(clock))
	end
end

-- A slab of somebody else's (the flood's) whose skin drifts with the lava's from here on, till it is let go of.
function Pour.Adopt(part: Part, skin: Texture, middle: Vector3, wide: number, long: number): any
	local sheet = {
		Box = {
			X0 = middle.X - wide / 2,
			X1 = middle.X + wide / 2,
			Z0 = middle.Z - long / 2,
			Z1 = middle.Z + long / 2,
			Y = middle.Y,
		} :: any,
		Part = part,
		Skin = skin,
		OffU = -1,
		OffV = -1,
	} :: any
	table.insert(resting, sheet)
	return sheet
end

function Pour.LetGo(sheet: any)
	local index = table.find(resting, sheet)
	if not index then return end
	resting[index] = resting[#resting]
	resting[#resting] = nil
end

-- What only the pouring needed, let go of.
function Pour.Rest()
	for _, sheet in leftovers do
		Pour.LetGo(sheet)
		sheet.Part:Destroy()
	end
	table.clear(leftovers)
	for _, lip in lips do
		lip:Destroy()
	end
	table.clear(lips)
end

function Pour.Clear()
	table.clear(waiting)
	table.clear(pouring)
	table.clear(resting)
	table.clear(leftovers)
	table.clear(kindling)
	table.clear(falls)
	table.clear(poolBoxes)
	Pour.IsRimLaid = false
	behind = 0
	table.clear(lips)
	nextWaiting, turnOf = 1, 1
	folder = nil
end

return Pour
