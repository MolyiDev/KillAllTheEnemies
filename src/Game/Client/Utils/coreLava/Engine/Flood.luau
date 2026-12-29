-- Floor that goes under after the map has come to its last stage: the Core's flood, level by level (the field's Flood), and a strip of floor the third
-- giant tears out (Tear). One telling for both: the ground there goes dark, cracks run through it and light comes up in them, brighter and brighter, and as the
-- warning ends lava swells up through it. Still but for the skin's drift once it lies. When it is over it cools, sinks and is floor again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Air = require(script.Parent.Air)
local Landmark = require(script.Parent.Landmark)
local Pour = require(script.Parent.Pour)
local Sight = require(script.Parent.Sight)
local Tune = require(script.Parent.Tune)
local meteorPieces = require(script.Parent.Parent.Parent.meteorPieces)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local Flood = {}

local UP = Vector3.yAxis
local DEEP = 0.6
local SIDE_WIDE = 8
-- Over the floor while it is only told of, and as it lies (the lava's own: a mark lies on it by TopAt).
local TOLD, LIES = 0.04, 0.24
-- The ground is dark this far through the warning, by so many steps; then its cracks light up in so many.
local DIM, DIM_STEPS, LIT_STEPS = 0.22, 8, 12
-- The cracks open into their second picture this far through it.
local OPENS = 0.55
local DARK = Color3.fromRGB(14, 9, 11)
-- It comes up over itself and lies down.
local SWELL, SWELL_SECONDS = 0.28, 1.1
-- It cools and goes down into the floor over this long; the flood runs back to the pool, its far end first, over RUNS_BACK more.
local SINKS, RUNS_BACK = 1.4, 1.7
local SINK_STEPS = 10
-- How hot it is, from the lava's cool to its hot, as it breaks through and as it lies: less than what was there before, so that is still told from it.
local BLOWN, LAIN = 0.45, 0.1
-- What is thrown as it breaks through: one place in so many studs of it, this many at most.
local THROWS_EVERY, THROWS = 90, 14
-- The last of it, over all the map: squares this wide, out past the lava by ROUND, one after another outward (studs a second), rising by CLIMB over CLIMBS.
local SQUARE, ROUND, OUTWARD, CLIMB, CLIMBS = 64, 24, 110, 3.4, 5

type TSlab = {
	Part: Part,
	Skin: Texture,
	-- Its middle, level with the floor, and how it is turned.
	Middle: Vector3,
	Turn: CFrame,
	-- The keys of `nearby` it is under.
	Keys: { number },
	Wide: number,
	Long: number,
	From: number,
	Blows: number,
	Until: number,
	Level: number,
	-- How far it goes on rising once it is up, over CLIMBS.
	Climb: number,
	Step: number,
	Picture: string,
	IsHot: boolean,
	IsLaid: boolean,
	Drifts: any,
	-- Those of its sides that stand over a step down: the lava's side picture, or they are bars of bare light.
	Edges: { Enum.NormalId }?,
}

-- The posts that come up with a level (the field's Shade): what is left standing of the ground as the rest goes down. This long after it is told, over so
-- long, out of this far under the floor. Each is slabs of the map's own rock one on another, no two square with each other, burnt at the foot and broken at the
-- top: their sizes as shares of the row's box (the server's, which none leaves by more than 0.4 of a stud), their middles by its width, their turn and lean.
local STONE_AFTER, STONE_SECONDS, STONE_UNDER = 1, 1.5, 1
local SHARD_UNDER = 1.6
type TSlice = { Size: Vector3, Low: number, Off: Vector3, Turn: number, Lean: number, Burnt: number }
local STONE: { TSlice } = {
	{ Size = Vector3.new(1.04, 0.3, 1.02), Low = 0, Off = Vector3.zero, Turn = 0, Lean = 0, Burnt = 0.72 },
	{
		Size = Vector3.new(0.88, 0.27, 0.92),
		Low = 0.3,
		Off = Vector3.new(0.03, 0, -0.02),
		Turn = 6,
		Lean = 0,
		Burnt = 0.34,
	},
	{
		Size = Vector3.new(0.98, 0.21, 0.84),
		Low = 0.57,
		Off = Vector3.new(-0.02, 0, 0.03),
		Turn = -5,
		Lean = 0,
		Burnt = 0.08,
	},
	{
		Size = Vector3.new(0.62, 0.24, 0.74),
		Low = 0.76,
		Off = Vector3.new(0.12, 0, -0.04),
		Turn = 11,
		Lean = 9,
		Burnt = 0.2,
	},
}
local BURNT = Color3.fromRGB(30, 21, 22)
-- A brick of the islands' edge: so thick, so far over the floor.
local BRICK_TALL, BRICK_OVER = 1.2, 0.34
-- The line of the lava round their feet, and a crystal of this size out of one side, so high up it.
local FOOT_WIDE, FOOT_TALL, GROWN, GROWN_AT = 1.07, 0.24, 0.46, 0.46

type TStone = {
	Parts: { Part },
	-- Where each stands once it is up.
	Rests: { CFrame },
	Foot: Vector3,
	Tall: number,
	From: number,
	Until: number,
	Step: number,
	IsUp: boolean,
	Sights: { Sight.TGroup },
}

local folder: Instance? = nil
local field: coreField.TField? = nil
local slabs: { TSlab } = {}
-- By the cells of NEAR studs they touch: TopAt is asked for every cell of every warning, and a last stage has hundreds of slabs.
local NEAR, ROW = 16, 4096
local nearby: { [number]: { TSlab } } = {}
local told: { [number]: boolean } = {}
local stones: { TStone } = {}
-- When each level or strip is felt.
local feels: { { At: number, Where: Vector3, Shake: number, Seconds: number } } = {}
local throws: { { At: number, Where: Vector3 } } = {}
local random = Random.new()
local side = ""
local NONE: { TSlab } = {}

function Flood.Start(of: coreField.TField, home: Instance, map: string)
	field, folder = of, home
	side = Tune.IMAGES.Side[map] or ""
end

local function newSlab(middle: Vector3, turn: CFrame, wide: number, long: number, from: number, blows: number): TSlab
	local part = Pour.NewPart("Flood", Vector3.new(wide, DEEP, long))
	part.Material, part.Color, part.Transparency = Enum.Material.Neon, DARK, 1
	local skin = Instance.new("Texture")
	skin.Face, skin.Transparency = Enum.NormalId.Top, 1
	skin.StudsPerTileU, skin.StudsPerTileV = Pour.SKIN, Pour.SKIN
	skin.Parent = part
	return {
		Part = part,
		Skin = skin,
		Middle = middle,
		Turn = turn,
		Keys = {},
		Wide = wide,
		Long = long,
		From = from,
		Blows = blows,
		Until = math.huge,
		Level = 0,
		Climb = 0,
		Step = -1,
		Picture = "",
		IsHot = false,
		IsLaid = false,
		Drifts = nil,
		Edges = nil,
	}
end

local function add(slab: TSlab)
	table.insert(slabs, slab)
	local right, back = slab.Turn.RightVector, slab.Turn.ZVector
	local reachX = (math.abs(right.X) * slab.Wide + math.abs(back.X) * slab.Long) / 2
	local reachZ = (math.abs(right.Z) * slab.Wide + math.abs(back.Z) * slab.Long) / 2
	local at = slab.Middle
	for column = (at.X - reachX) // NEAR, (at.X + reachX) // NEAR do
		for row = (at.Z - reachZ) // NEAR, (at.Z + reachZ) // NEAR do
			local key = column * ROW + row
			local list = nearby[key] or {}
			nearby[key] = list
			table.insert(list, slab)
			table.insert(slab.Keys, key)
		end
	end
end

local function remove(index: number)
	local slab = table.remove(slabs, index) :: TSlab
	slab.Part:Destroy()
	for _, key in slab.Keys do
		local list = nearby[key]
		local at = if list then table.find(list, slab) else nil
		if at then table.remove(list, at) end
	end
end

local function place(slab: TSlab, over: number)
	slab.Part.CFrame = CFrame.new(slab.Middle + UP * (over - DEEP / 2)) * slab.Turn
end

local function wear(slab: TSlab, picture: string)
	if slab.Picture == picture then return end
	slab.Picture = picture
	slab.Skin.Texture = picture
end

local function throwAt(slab: TSlab, count: number)
	for _ = 1, count do
		local off = Vector3.new(slab.Wide / 2 * random:NextNumber(-1, 1), 0, slab.Long / 2 * random:NextNumber(-1, 1))
		table.insert(throws, { At = slab.Blows + random:NextNumber(0, 0.3), Where = slab.Middle + slab.Turn * off })
	end
end

-- The floor a level takes: the field's rows of it, or, past the last (DeepCore.FLOODS, whatever rows the field has of it), all of the map in great squares, whose lava goes on rising over every step of it.
local function rowsOf(of: coreField.TField, level: number): ({ any }, { [any]: { Enum.NormalId } })
	local rows = {}
	local edges: { [any]: { Enum.NormalId } } = {}
	local isAll = level > DeepCore.FLOODS
	for index, row in if isAll then {} else of.Flood do
		if row.level ~= level then continue end
		table.insert(rows, row)
		edges[row] = of.Edges[index]
	end
	if not isAll then return rows, edges end
	local x0, x1, z0, z1 = math.huge, -math.huge, math.huge, -math.huge
	for _, box in of.Lava do
		x0, x1 = math.min(x0, box.X0 - ROUND), math.max(x1, box.X1 + ROUND)
		z0, z1 = math.min(z0, box.Z0 - ROUND), math.max(z1, box.Z1 + ROUND)
	end
	-- Floor lies past the lava too.
	for _, row in of.Flood do
		x0, x1 = math.min(x0, row.x - row.w / 2), math.max(x1, row.x + row.w / 2)
		z0, z1 = math.min(z0, row.z - row.d / 2), math.max(z1, row.z + row.d / 2)
	end
	for x = x0, x1, SQUARE do
		for z = z0, z1, SQUARE do
			local at = Vector3.new(x + SQUARE / 2, of.Origin.Y, z + SQUARE / 2)
			table.insert(rows, {
				x = at.X,
				z = at.Z,
				w = SQUARE,
				d = SQUARE,
				y = at.Y,
				at = math.min((at - of.Origin).Magnitude / OUTWARD, 1.5),
				climb = CLIMB,
			})
		end
	end
	return rows, edges
end

-- One prism of the living crystal, as it stands on (0, 0, 0): made once and copied.
local prism: BasePart? = nil
local function newPrism(): BasePart
	local one = prism
	if not one then
		local drawn = meteorPieces.NewCrystal(-990, 0, Vector3.zero, CFrame.identity, 1, GROWN, "Living")
		meteorPieces.DropShine(drawn)
		local item = drawn.Prisms[1]
		local copy = item.Part:Clone()
		copy.CFrame = CFrame.new(item.Middle)
		copy.Anchored, copy.CanCollide, copy.CanQuery, copy.CanTouch, copy.CastShadow = true, false, false, false, false
		meteorPieces.FreeCrystal(drawn)
		prism, one = copy, copy
	end
	return (one :: BasePart):Clone()
end

local function standStone(row: any, from: number, isUp: boolean, rock: Color3)
	local size = Vector3.new(row.wide, row.tall, row.thick)
	local foot = CFrame.new(row.x, row.y, row.z) * CFrame.Angles(0, math.rad(row.yaw or 0), 0)
	local stone: TStone = {
		Parts = {},
		Rests = {},
		Foot = foot.Position,
		Tall = row.tall,
		From = from,
		Until = math.huge,
		Step = -1,
		IsUp = false,
		Sights = {},
	}
	-- Each its own way round, so the six are not one post.
	local way = if math.floor(row.x) % 2 == 0 then 1 else -1
	for index, slice in STONE do
		local under = if index == 1 then STONE_UNDER else 0.2
		local part = Pour.NewPart("Stone", size * slice.Size + UP * under)
		part.Material, part.MaterialVariant = Enum.Material.Plastic, "Studs"
		part.Color = rock:Lerp(BURNT, slice.Burnt)
		table.insert(stone.Parts, part)
		table.insert(
			stone.Rests,
			foot
				* CFrame.new(
					slice.Off.X * size.X * way,
					slice.Low * size.Y - under + part.Size.Y / 2,
					slice.Off.Z * size.Z
				)
				* CFrame.Angles(0, math.rad(slice.Turn * way), math.rad(slice.Lean * way))
		)
	end
	local line = Pour.NewPart("StoneFoot", Vector3.new(size.X * FOOT_WIDE, FOOT_TALL, size.Z * FOOT_WIDE))
	line.Material, line.Color = Enum.Material.Neon, Tune.WARM:Lerp(Tune.HOT, BLOWN)
	-- Dark on its top: seen through the slab over it, it was a sheet of light.
	local crust = Instance.new("Texture")
	crust.Face, crust.Texture = Enum.NormalId.Top, side
	crust.StudsPerTileU, crust.StudsPerTileV = SIDE_WIDE, SIDE_WIDE
	crust.Parent = line
	table.insert(stone.Parts, line)
	table.insert(stone.Rests, foot * CFrame.new(0, FOOT_TALL / 2, 0))
	local grown = newPrism()
	grown.Name = "StoneCrystal"
	table.insert(stone.Parts, grown :: any)
	table.insert(
		stone.Rests,
		foot
			* CFrame.new(size.X * 0.36 * way, size.Y * GROWN_AT, size.Z * 0.1)
			* CFrame.Angles(0, 0, math.rad(-52 * way))
			* grown.CFrame
	)
	table.insert(stones, stone)
	-- Not the line at its foot, which tells of the lava.
	local seen: { BasePart } = {}
	for _, part in stone.Parts do
		if part ~= line then table.insert(seen, part) end
	end
	table.insert(stone.Sights, Sight.One(seen, stone.Foot + UP * stone.Tall / 2, size.X / 2, Sight.COVER, 0))
	if isUp then return end
	table.insert(feels, { At = from, Where = stone.Foot, Shake = 1.2, Seconds = STONE_SECONDS })
end

-- The bricks of each island by themselves (the post on it is the nearest), so only the one the eye is at is asked about.
local function watchShards(of: coreField.TField, shard: TStone)
	local parts: { [any]: { BasePart } }, frames: { [any]: { CFrame } } = {}, {}
	for index, part in shard.Parts do
		local rest = shard.Rests[index]
		local best: any, near = 0, math.huge
		for number, row in of.Stones do
			local far = (Vector3.new(row.x, rest.Y, row.z) - rest.Position).Magnitude
			if far < near then
				best, near = number, far
			end
		end
		parts[best], frames[best] = parts[best] or {}, frames[best] or {}
		table.insert(parts[best], part)
		table.insert(frames[best], rest)
	end
	for number, list in parts do
		table.insert(shard.Sights, Sight.Boxes(list, frames[number]))
	end
end

-- The broken bricks along what stays dry, all of a level's at once: they come up with the lava they lie in.
local function standShards(of: coreField.TField, level: number, from: number, isUp: boolean)
	local shard: TStone? = nil
	local bricks: { Part } = {}
	for _, row in of.Shards do
		if row.level == level then table.insert(bricks, Landmark.NewBlock(row) :: Part) end
	end
	-- The islands' own edge, burnt, comes with the last of what goes under round them.
	local floor = Air.FloorColor()
	for _, row in if #bricks > 0 then of.Broken else {} do
		local part = Pour.NewPart("Shard", Vector3.new(row[5], BRICK_TALL, row[6]))
		part.Material, part.MaterialVariant = Enum.Material.Plastic, "Studs"
		part.Color = floor:Lerp(BURNT, 0.45 + 0.4 * row[8])
		part.CFrame = CFrame.new(row[1], row[2] + BRICK_OVER - BRICK_TALL / 2, row[3])
			* CFrame.Angles(0, math.rad(row[4]), 0)
			* CFrame.Angles(math.rad(row[7]), 0, 0)
		table.insert(bricks, part)
	end
	for _, part in bricks do
		shard = shard
			or {
				Parts = {},
				Rests = {},
				Foot = part.Position,
				Tall = SHARD_UNDER,
				From = from,
				Until = math.huge,
				Step = if isUp then 0 else math.huge,
				IsUp = false,
				Sights = {},
			}
		local all = shard :: TStone
		table.insert(all.Parts, part)
		table.insert(all.Rests, part.CFrame)
	end
	if not shard then return end
	table.insert(stones, shard)
	watchShards(of, shard)
end

-- Out of the ground quickly, a little past its height, and back; or down into it. True once it is gone.
local function stepStone(stone: TStone, clock: number): boolean
	if clock < stone.From then return false end
	if clock >= stone.Until then
		local u = (clock - stone.Until) / SINKS
		if u >= 1 then return true end
		for index, part in stone.Parts do
			part.CFrame = stone.Rests[index] - UP * (stone.Tall + 1) * u * u
		end
		return false
	end
	if stone.IsUp then return false end
	local u = math.min((clock - stone.From) / STONE_SECONDS, 1)
	stone.IsUp = u >= 1
	local v = u - 1
	local up = 1 + 2.2 * v * v * v + 1.2 * v * v
	for index, part in stone.Parts do
		part.CFrame = stone.Rests[index] - UP * (stone.Tall + 1) * (1 - up)
		if not part.Parent then part.Parent = folder end
	end
	-- Dust and crumbs off its foot, a few times on the way.
	local step = math.floor(u * 4)
	if step <= stone.Step or stone.Step == math.huge or u >= 1 then return false end
	stone.Step = step
	local off = Vector3.new(random:NextNumber(-3, 3), 0.4, random:NextNumber(-3, 3))
	Air.Dust(stone.Foot + off, math.ceil(4 * fxBudget.Share()))
	Air.Brick(Air.FloorColor(), stone.Foot + off, stone.Foot.Y)
	return false
end

-- Level `level` of the field's flood goes under in `seconds` (0 or less: it lies there already). isUnder: a giant's tide lies over all of it, so only its posts are seen to come.
function Flood.Rise(clock: number, level: number, seconds: number, isUnder: boolean?)
	local of = field
	if not of or told[level] then return end
	told[level] = true
	local blows = clock + seconds
	-- The map's own rock: what of it hangs.
	local block = if of.Lifted[1] and of.Lifted[1].blocks then of.Lifted[1].blocks[1] else nil
	local rock = if block then Color3.fromRGB(block.color[1], block.color[2], block.color[3]) else Air.FloorColor()
	for _, row in of.Stones do
		if row.level ~= level then continue end
		standStone(row, if seconds <= 0 then clock - STONE_SECONDS else clock + STONE_AFTER, seconds <= 0, rock)
	end
	if isUnder then
		if seconds <= 0 then return end
		table.insert(feels, { At = clock, Where = of.Origin, Shake = 0.7, Seconds = 0.8 })
		table.insert(feels, { At = blows, Where = of.Origin, Shake = 2, Seconds = 0.7 })
		return
	end
	standShards(of, level, if seconds <= 0 then clock - STONE_SECONDS else blows, seconds <= 0)
	local area, middle, count = 0, Vector3.zero, 0
	local rows, edges = rowsOf(of, level)
	local laid: { TSlab } = {}
	for _, row in rows do
		local at = Vector3.new(row.x, row.y - LIES, row.z)
		local slab = newSlab(at, CFrame.identity, row.w, row.d, clock + (row.at or 0), blows + (row.at or 0))
		slab.Level, slab.Climb, slab.Edges = level, row.climb or 0, edges[row]
		Pour.LaySkin(slab.Skin, row.x + row.w / 2, row.z + row.d / 2, 0)
		table.insert(laid, slab)
		add(slab)
		area += row.w * row.d
		middle += at
		count += 1
	end
	if count == 0 or seconds <= 0 then return end
	middle /= count
	local most = math.min(THROWS, math.ceil(area / THROWS_EVERY)) * fxBudget.Share()
	for _, slab in laid do
		local share = most * slab.Wide * slab.Long / area
		throwAt(slab, math.floor(share + random:NextNumber()))
	end
	table.insert(feels, { At = clock, Where = middle, Shake = 0.7, Seconds = 0.8 })
	table.insert(feels, { At = blows - 1.2, Where = middle, Shake = 0.9, Seconds = 1 })
	table.insert(feels, { At = blows, Where = middle, Shake = 2, Seconds = 0.7 })
end

-- All of it runs back to the great pool.
function Flood.Ebb(clock: number)
	table.clear(told)
	local of = field
	if not of then return end
	for _, stone in stones do
		stone.Until = math.min(stone.Until, math.max(clock, stone.From + STONE_SECONDS))
	end
	local far = 1
	for _, slab in slabs do
		if slab.Level > 0 then far = math.max(far, (slab.Middle - of.Origin).Magnitude) end
	end
	for _, slab in slabs do
		if slab.Level == 0 then continue end
		slab.Until = math.min(slab.Until, clock + RUNS_BACK * (1 - (slab.Middle - of.Origin).Magnitude / far))
	end
end

-- A strip of floor round `at`, `long` and `wide` its halves along and across `yaw` (radians, 0 along +Z), torn out in `seconds`: lava for `lasts`.
function Flood.Tear(clock: number, at: Vector3, yaw: number, long: number, wide: number, seconds: number, lasts: number)
	if not folder or seconds + lasts <= 0 then return end
	local slab = newSlab(at, CFrame.Angles(0, yaw, 0), wide * 2, long * 2, clock, clock + seconds)
	slab.Until = slab.Blows + lasts
	add(slab)
	if seconds <= 0 then return end
	throwAt(slab, math.ceil(math.min(THROWS, wide * long * 4 / 24) * fxBudget.Share()))
	table.insert(feels, { At = clock, Where = at, Shake = 0.8, Seconds = seconds })
	table.insert(feels, { At = slab.Blows, Where = at, Shake = 2.6, Seconds = 0.6 })
end

-- Whether any of the flood lies or is told: with none, TopAt has nothing to say.
function Flood.HasAny(): boolean
	return next(nearby) ~= nil
end

-- How high the lava of it, or what tells of it, stands at (x, z); nil for floor.
function Flood.TopAt(x: number, z: number, clock: number): number?
	local best: number? = nil
	for _, slab in nearby[x // NEAR * ROW + z // NEAR] or NONE do
		local off = slab.Turn:Inverse() * Vector3.new(x - slab.Middle.X, 0, z - slab.Middle.Z)
		if math.abs(off.X) > slab.Wide / 2 or math.abs(off.Z) > slab.Long / 2 then continue end
		local top = slab.Middle.Y + if clock >= slab.Blows and clock < slab.Until then LIES + slab.Climb else TOLD
		best = math.max(best or top, top)
	end
	return best
end

-- Told of, and lit from below; true once it is lava.
local function stepTold(slab: TSlab, clock: number): boolean
	local u = (clock - slab.From) / math.max(slab.Blows - slab.From, 0.01)
	if u >= 1 then return true end
	if u < 0 then return false end
	local dim = math.min(math.floor(u / DIM * DIM_STEPS), DIM_STEPS)
	local lit = math.floor(math.max(u - DIM, 0) / (1 - DIM) * LIT_STEPS)
	local step = dim + lit
	if step == slab.Step then return false end
	if slab.Step < 0 then
		place(slab, TOLD)
		slab.Part.Parent = folder
	end
	slab.Step = step
	wear(slab, if u < OPENS then Tune.IMAGES.Low else Tune.IMAGES.Mid)
	local clear = 1 - dim / DIM_STEPS
	slab.Part.Transparency, slab.Skin.Transparency = clear, clear
	local share = lit / LIT_STEPS
	slab.Part.Color = DARK:Lerp(Tune.EMBER, math.min(share * 1.6, 1)):Lerp(Tune.WARM, math.max(share - 0.6, 0) / 0.4)
	return false
end

local function stepHot(slab: TSlab, clock: number)
	local age = clock - slab.Blows
	if not slab.IsHot then
		slab.IsHot = true
		slab.Part.Transparency, slab.Skin.Transparency = 0, 0
		-- Half the map at once: as hot as fresh lava elsewhere it was one white flash.
		slab.Part.Color = Tune.WARM:Lerp(Tune.HOT, BLOWN)
		wear(slab, Tune.IMAGES.Grow3)
		if slab.Part.Parent == nil then slab.Part.Parent = folder end
	end
	if age < SWELL_SECONDS then
		local u = age / SWELL_SECONDS
		place(slab, LIES + SWELL * math.sin(math.pi * u ^ 0.6) * (1 - u * 0.5) - (LIES - TOLD) * (1 - u) ^ 4)
		return
	end
	if slab.Climb > 0 and age < SWELL_SECONDS + CLIMBS then
		local u = (age - SWELL_SECONDS) / CLIMBS
		place(slab, LIES + slab.Climb * u * u * (3 - 2 * u))
		return
	end
	if slab.IsLaid then return end
	slab.IsLaid = true
	for _, face in slab.Edges or {} do
		local edge = Instance.new("Texture")
		edge.Face, edge.Texture = face, side
		edge.StudsPerTileU, edge.StudsPerTileV = SIDE_WIDE, SIDE_WIDE
		edge.Parent = slab.Part
	end
	place(slab, LIES + slab.Climb)
	slab.Part.Color = Tune.WARM:Lerp(Tune.HOT, LAIN)
	wear(slab, Tune.IMAGES.Low)
	if slab.Level > 0 and fxBudget.Share() >= 1 then
		slab.Drifts = Pour.Adopt(slab.Part, slab.Skin, slab.Middle, slab.Wide, slab.Long)
	end
end

-- True once it is floor again.
local function stepOver(slab: TSlab, clock: number): boolean
	local u = (clock - slab.Until) / SINKS
	if u >= 1 or slab.Part.Parent == nil then return true end
	if slab.Drifts then
		Pour.LetGo(slab.Drifts)
		slab.Drifts = nil
	end
	local step = 100 + math.floor(u * SINK_STEPS)
	if step == slab.Step then return false end
	slab.Step = step
	wear(slab, Tune.IMAGES.Low)
	slab.Part.Color = Tune.WARM:Lerp(Tune.HOT, LAIN):Lerp(Tune.SHUT, math.min(u * 1.6, 1))
	place(slab, (LIES + slab.Climb) * (1 - math.min(u * 1.5, 1)) + TOLD * math.min(u * 1.5, 1))
	local clear = math.max(u - 0.6, 0) / 0.4
	slab.Part.Transparency = clear
	-- Its skin and its sides'.
	for _, laid in slab.Part:GetChildren() do
		(laid :: Texture).Transparency = clear
	end
	return false
end

function Flood.Step(clock: number)
	for index = #stones, 1, -1 do
		local stone = stones[index]
		if not stepStone(stone, clock) then continue end
		for _, part in stone.Parts do
			part:Destroy()
		end
		for _, group in stone.Sights do
			Sight.Remove(group)
		end
		table.remove(stones, index)
	end
	if #slabs == 0 and #feels == 0 then return end
	for index = #slabs, 1, -1 do
		local slab = slabs[index]
		if clock >= slab.Until then
			if not stepOver(slab, clock) then continue end
			remove(index)
			continue
		end
		if slab.IsLaid then continue end
		if slab.IsHot or stepTold(slab, clock) then stepHot(slab, clock) end
	end
	for index = #feels, 1, -1 do
		local feel = feels[index]
		if clock < feel.At then continue end
		Air.OnFeel(feel.Where, feel.Shake, feel.Seconds)
		table.remove(feels, index)
	end
	if Air.IsOver then table.clear(throws) end
	for index = #throws, 1, -1 do
		local thrown = throws[index]
		if clock < thrown.At then continue end
		Air.Flame(thrown.Where + UP * 0.5, 9)
		Air.Brick(Air.FloorColor(), thrown.Where + UP * 0.8, thrown.Where.Y)
		table.remove(throws, index)
	end
end

function Flood.Clear()
	for _, slab in slabs do
		Bin.Throw(slab.Part)
	end
	for _, stone in stones do
		for _, part in stone.Parts do
			Bin.Throw(part)
		end
	end
	table.clear(slabs)
	table.clear(nearby)
	table.clear(stones)
	table.clear(told)
	table.clear(feels)
	table.clear(throws)
	if prism then Bin.Throw(prism) end
	prism = nil
	field, folder = nil, nil
end

return Flood
