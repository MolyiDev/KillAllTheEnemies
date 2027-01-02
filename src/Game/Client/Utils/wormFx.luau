-- What the Rock Worm throws, breaks and leaves (its kind in CreaturesController times it): the ridge of rock it pushes up
-- as it hunts, the floor boiling over it, the burst, its hole, its jaws in the floor and out of it. The floor's own rock
-- everywhere, and what glints is that rock struck; the only red is its throat's own light. Stepped by its kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local viewEdges = require(script.Parent.Parent.Parent.GlobalClient.Utils.viewEdges)
local creatureFx = require(script.Parent.creatureFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local wormFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local LIGHT = creatureFx.LIGHTS.Rock

local Tune = table.freeze({
	-- Each layer is taken from these many copies in turn: two worms throwing it in one frame both draw.
	COPIES = 4,
	-- Slabs of every trail standing at once, and rocks in the air or lying.
	MAX_SLABS = 60,
	-- Of those, built ahead for the ridges (two worms' at once).
	RIDGE_WARM = 28,
	MAX_ROCKS = 40,
	-- Solid pieces are thrown and stood only this near the camera's focus, and never thinner than this share: the ridge is
	-- how a hunting worm is seen.
	SOLID_SEEN = 95,
	LEAST_SHARE = 0.6,
	-- A step of the ridge breaks the floor unless it is this many studs off the screen: its slabs are gone in a second, and
	-- each looks for its floor.
	RIDGE_OFF = 14,
	-- The ridge is one line of bars laid end to end, each turned this much off the way (degrees), left and right by turns, and
	-- standing this long: 13 up at most where two rows of slabs were 39 (the user's zigzag, 2026-12-31).
	RIDGE_TURN = 32,
	RIDGE_HOLD = 0.8,
	RIDGE_SIZE = Vector3.new(4.2, 2.8, 2.2),
	-- A hole opens and shuts in this long.
	HOLE_RADIUS = 3.5,
	HOLE_OPENS = 0.08,
	HOLE_SHUTS = 0.55,
	MAX_HOLES = 10,
	-- Off the floor, over a seam in it.
	HOLE_LIFT = 0.04,
	HOLE_DEEP = 0.1,
})

type THole = { Part: Part, At: Vector3, OpenAt: number, ShutAt: number, Written: number }

local layers: { [string]: { ParticleEmitter } } = {}
local anchors: { Attachment } = {}
local turn = 0
local slabs: brokenFloor.TPool? = nil
local rocks: thrownPieces.TPool? = nil
local holes: { THole } = {}
local freeHoles: { Part } = {}
local clock = 0
local random = Random.new()

local function layer(name: string, texture: string, parent: Attachment, set: (ParticleEmitter) -> ())
	local emitter = creatureFx.NewEmitter(name, texture, parent)
	set(emitter)
	local list = layers[name]
	if not list then
		list = {}
		layers[name] = list
	end
	table.insert(list, emitter)
end

local function build()
	for _ = 1, Tune.COPIES do
		local anchor = burstHost.New("WormBursts")
		table.insert(anchors, anchor)

		-- Dust pressed out of the seams as the ridge rises: low, and gone before the next step of it.
		layer("Seam", SPRITES.PUFF, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(60, 60)
			it.Lifetime = NumberRange.new(0.45, 0.75)
			it.Speed = NumberRange.new(3, 8)
			it.Drag = 4
			it.Size = numbers({ 0, 0.7, 0.3, 1.7, 1, 2.4 })
			it.Transparency = numbers({ 0, 0.2, 0.5, 0.45, 1, 1 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK)
			it.LightEmission = 0
		end)
		-- Grit hopping off it.
		layer("Grit", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(35, 35)
			it.Lifetime = NumberRange.new(0.35, 0.6)
			it.Speed = NumberRange.new(9, 18)
			it.Acceleration = Vector3.new(0, -62, 0)
			it.Size = numbers({ 0, 0.5, 1, 0.3 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
			it.LightEmission = 0
		end)
		-- Stone ground bright in the cracks: glints that rise and go out. Red, its trail is a line of drops.
		layer("Seep", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(20, 20)
			it.Lifetime = NumberRange.new(0.4, 0.7)
			it.Speed = NumberRange.new(3, 8)
			it.Drag = 2
			it.Acceleration = Vector3.new(0, 5, 0)
			it.Size = numbers({ 0, 0.75, 0.3, 0.65, 1, 0 })
			it.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
			it.LightEmission = 0.12
			it.Brightness = 1.8
		end)
		-- The rock blown straight up out of the hole as it breaks through.
		layer("Column", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(17, 17)
			it.Lifetime = NumberRange.new(0.6, 1.05)
			it.Speed = NumberRange.new(28, 62)
			it.Acceleration = Vector3.new(0, -72, 0)
			it.Size = numbers({ 0, 0.95, 0.7, 0.75, 1, 0.4 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
			it.LightEmission = 0
		end)
		-- And the dust that stands where it came up.
		layer("Plume", SPRITES.PUFF, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(30, 30)
			it.Lifetime = NumberRange.new(0.8, 1.4)
			it.Speed = NumberRange.new(12, 30)
			it.Drag = 4.5
			it.Acceleration = Vector3.new(0, -3, 0)
			it.Size = numbers({ 0, 2, 0.25, 4, 1, 5.4 })
			it.Transparency = numbers({ 0, 0.2, 0.5, 0.5, 1, 1 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
			it.LightEmission = 0
		end)
		-- The light of its throat, breathing up as it hauls itself back to strike.
		layer("Throat", SPRITES.SOFT, anchor, function(it)
			it.Lifetime = NumberRange.new(0.16, 0.2)
			it.Speed = NumberRange.new(0)
			it.Size = numbers({ 0, 3.2, 0.5, 4.6, 1, 3.4 })
			it.Transparency = numbers({ 0, 1, 0.3, 0.55, 1, 1 })
			it.Color = ramp(C.RED_HOT, C.RED, C.RED_DEEP)
			it.LightEmission = 1
			it.ZOffset = 0.8
		end)
		-- Chips of its bone jaws and of the rock they bite, flung along their way.
		layer("Chips", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(34, 34)
			it.Lifetime = NumberRange.new(0.3, 0.5)
			it.Speed = NumberRange.new(14, 32)
			it.Drag = 3
			it.Acceleration = Vector3.new(0, -26, 0)
			it.Size = numbers({ 0, 0.7, 0.4, 0.8, 1, 0 })
			it.Color = ramp(C.SILK, C.BONE, C.BONE_DEEP)
			it.LightEmission = 0
		end)
	end
end

local function isSolidSeen(at: Vector3): boolean
	return creatureFx.DistanceTo(at) <= Tune.SOLID_SEEN
		and random:NextNumber() <= math.max(fxBudget.Share(), Tune.LEAST_SHARE)
end

local function slabPool(): brokenFloor.TPool
	local pool = slabs or brokenFloor.NewPool("WormSlabs", Tune.MAX_SLABS)
	slabs = pool
	return pool
end

-- `list`: a layer a line, { name, count }, thrown together from one copy at `at`, up or along `direction`.
local function throw(at: Vector3, direction: Vector3?, list: { { any } })
	if #anchors == 0 then build() end
	turn = turn % Tune.COPIES + 1
	local way = if direction and direction.Magnitude > 1e-3 then direction.Unit else UP
	burstHost.Place(
		anchors[turn],
		if math.abs(way.Y) > 0.999
			then CFrame.new(at)
			else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
	)
	for _, entry in list do
		if entry[2] > 0 then fxBudget.Emit(layers[entry[1]][turn], entry[2], at) end
	end
end

-- A slab of the floor pushed up at `at`, its studs turned the way `leans` (flat) and up; `size` 1 to 4.
local function slab(at: Vector3, leans: Vector3, size: number, color: Color3, delay: number, hold: number)
	local pool = slabPool()
	if #pool.Slabs >= pool.Limit then return end
	brokenFloor.Push(pool, creatureFx.Rubble()[size], color, at, at + leans * 2 + UP * 2.4, delay, hold)
end

local function rockPool(): thrownPieces.TPool
	local pool = rocks or thrownPieces.NewPool("WormRocks", Tune.MAX_ROCKS)
	rocks = pool
	return pool
end

-- `count` rocks of the floor thrown from round `at`: out at `out` and up at `up` studs a second, most along `way` (flat)
-- when given.
local function throwRocks(at: Vector3, count: number, out: number, up: number, way: Vector3?)
	local distance = creatureFx.DistanceTo(at)
	local pool = rockPool()
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local templates = creatureFx.Rubble()
	local wanted = math.round(count * math.max(fxBudget.Share(), Tune.LEAST_SHARE))
	for i = 1, thrownPieces.Allowed(pool, wanted, distance) do
		local angle = (i + random:NextNumber(-0.3, 0.3)) / count * 2 * math.pi
		local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local flat = if way then (way + around * 0.55).Unit else around
		thrownPieces.Throw(
			pool,
			templates[if i % 3 == 0 then 2 else 1],
			color,
			floor + around * 1.6 + UP * 1.2,
			flat * out * random:NextNumber(0.6, 1.15) + UP * up * random:NextNumber(0.65, 1.1),
			floor.Y
		)
	end
end

-- The bar the ridge is made of, in the family's rubble.
local bar: BasePart? = nil
local function ridgeBar(): BasePart
	if bar then return bar end
	local made = creatureFx.Rubble()[4]:Clone()
	made.Size = Tune.RIDGE_SIZE
	bar = made
	return made
end

-- One step of the ridge over its head at `at`, going `way` (flat unit): the floor split along a zigzag, dust out of the
-- seam, its light in it.
function wormFx.Ridge(at: Vector3, way: Vector3, step: number)
	throw(at + UP * 0.3, nil, {
		{ "Seam", 3 },
		{ "Grit", 4 },
		{ "Seep", 2 },
	})
	if viewEdges.IsOff(at, Tune.RIDGE_OFF) or creatureFx.DistanceTo(at) > Tune.SOLID_SEEN then return end
	-- No slab left to push up: the look for the floor under it was most of what a crowd of trails cost.
	local pool = slabPool()
	if #pool.Slabs >= pool.Limit then return end
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local turned = math.rad(if step % 2 == 0 then Tune.RIDGE_TURN else -Tune.RIDGE_TURN)
	local across = CFrame.fromAxisAngle(UP, turned):VectorToWorldSpace(way):Cross(UP)
	-- Its studs up and a little to one side: that lays the bar along its own leg of the line.
	brokenFloor.Push(pool, ridgeBar(), color, floor, floor + UP * 3 + across * 0.7, 0, Tune.RIDGE_HOLD)
end

-- The rock over it boiling at `at`, `radius` wide, for `seconds`: quicker and higher until it draws its breath, a moment
-- before it comes.
function wormFx.Boil(at: Vector3, radius: number, seconds: number)
	local color, floor = creatureFx.FloorAt(at)
	local ground = floor or at
	local beats = 11
	for i = 0, beats - 1 do
		-- Closer and closer together, the last a breath before the burst.
		local u = i / beats
		local when = seconds * 0.88 * (1 - (1 - u) ^ 1.6)
		creatureFx.Later(when, function()
			local angle = i * 2.4 + random:NextNumber(-0.4, 0.4)
			local far = radius * random:NextNumber(0.2, 0.78)
			local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
			local spot = ground + around * far
			throw(spot + UP * 0.2, nil, {
				{ "Seam", 2 + math.round(2 * u) },
				{ "Grit", 3 + math.round(5 * u) },
				{ "Seep", 2 + math.round(4 * u) },
			})
			creatureFx.Shake(ground, 0.18 + 0.4 * u, 30)
			if floor and isSolidSeen(spot) then
				local hold = math.max(seconds - when - 0.3, 0)
				slab(spot, around, if u > 0.5 then 3 else 2, color, 0, hold)
			end
		end)
	end
end

-- It breaks the floor at `at`.
function wormFx.Burst(at: Vector3)
	throw(at + UP * 0.4, nil, { { "Column", 26 }, { "Plume", 9 }, { "Seep", 14 } })
	creatureFx.Burst("Core", 1, at + UP * 1.5, nil, "Rock")
	creatureFx.Burst("Glow", 2, at + UP * 1.5, nil, "Rock")
	creatureFx.Burst("Bars", 9, at + UP * 0.8, nil, "Rock")
	creatureFx.Burst("Pixels", 12, at + UP * 0.8, nil, "Rock")
	creatureFx.Ring("RingRock", 3, at + UP * 0.4, 0.9)
	-- A tight collar round the hole, gone early: its next warning lies on this floor and has to be seen (a wide one hid
	-- the lunge's cone from whoever stood in it).
	creatureFx.Crater(at, 4, 0.7, 0.4)
	throwRocks(at, 11, 17, 44)
	creatureFx.Shake(at, 2.3, 55)
	-- What went up comes down.
	creatureFx.Later(0.75, function()
		creatureFx.Burst("Dust", 5, at + UP * 0.3)
		creatureFx.Burst("Embers", 7, at + UP * 1.5, nil, "Rock")
	end)
end

-- A rock it threw breaks on the floor at `at`: what its warning's own landing does not say, that it was a rock.
function wormFx.RockLands(at: Vector3)
	creatureFx.Burst("Gravel", 10, at)
	throwRocks(at, 4, 12, 26)
end

local function newHolePart(): Part
	local part = Instance.new("Part")
	part.Name = "WormHole"
	part.Shape = Enum.PartType.Cylinder
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	-- Neon black: anything lit came out grey (VFX.md 122).
	part.Material = Enum.Material.Neon
	part.Color = Color3.new(0, 0, 0)
	part.Transparency = 1
	part.Parent = Workspace.Terrain
	return part
end

-- Its hole at `at`, open from `delay` seconds on until Shut.
function wormFx.Open(at: Vector3, delay: number): THole?
	if #holes >= Tune.MAX_HOLES then return nil end
	local _, floor = creatureFx.FloorAt(at)
	if not floor then return nil end
	local made = table.remove(freeHoles) or newHolePart()
	made.CFrame = CFrame.new(floor + UP * (Tune.HOLE_LIFT - Tune.HOLE_DEEP / 2)) * CFrame.Angles(0, 0, math.pi / 2)
	local hole: THole = { Part = made, At = floor, OpenAt = clock + delay, ShutAt = math.huge, Written = -1 }
	table.insert(holes, hole)
	return hole
end

-- The floor falls back into `hole` in `delay` seconds.
function wormFx.Shut(hole: THole, delay: number)
	if hole.ShutAt < math.huge then return end
	hole.ShutAt = clock + delay
	local at = hole.At
	creatureFx.Later(delay, function()
		creatureFx.Burst("Gravel", 8, at + UP * 0.4)
		throw(at + UP * 0.3, nil, { { "Seam", 6 }, { "Seep", 5 } })
		creatureFx.Crater(at, 2.1, 0.25, 0.42)
	end)
end

-- It hauls itself back to strike, `u` (0 to 1) of the way: light rising in its throat at `head` (its head's frame), crumbs
-- shaken off it.
function wormFx.Haul(head: CFrame, foot: Vector3, u: number)
	throw(head.Position + head.ZVector * 1.2, nil, { { "Throat", if u > 0.55 then 2 else 1 } })
	throw(foot:Lerp(head.Position, random:NextNumber(0.4, 1)), Vector3.new(0, -1, 0.01), { { "Grit", 1 } })
end

-- Its jaws go into the floor at `bite`, its body coming down behind them from `foot`.
function wormFx.Bite(bite: Vector3, foot: Vector3)
	local way = (bite - foot) * Vector3.new(1, 0, 1)
	way = if way.Magnitude > 1e-3 then way.Unit else Vector3.zAxis
	throw(bite + UP * 0.4, UP + way * 0.2, { { "Column", 14 }, { "Plume", 5 }, { "Chips", 10 } })
	creatureFx.Burst("Core", 1, bite + UP, nil, "Rock")
	creatureFx.Burst("Glow", 1, bite + UP, nil, "Rock")
	creatureFx.Burst("Bars", 10, bite + UP * 0.6, nil, "Rock")
	creatureFx.Ring("RingRock", 2, bite + UP * 0.4, 0.6)
	creatureFx.Crater(bite, 3.6, 1.1, 0.55)
	throwRocks(bite, 7, 16, 30, way)
	creatureFx.Shake(bite, 1.9, 50)
	-- Its weight lands behind them, ring after ring.
	for i = 1, 3 do
		creatureFx.Later(i * 0.05, function()
			throw(bite - way * i * 2.6 + UP * 0.3, nil, { { "Seam", 4 }, { "Grit", 4 } })
		end)
	end
end

-- A heave at what holds its jaws at `bite`.
function wormFx.Tug(bite: Vector3)
	throw(bite + UP * 0.3, nil, { { "Seam", 3 }, { "Grit", 6 }, { "Seep", 3 } })
	creatureFx.Shake(bite, 0.4, 30)
end

-- Its jaws out of the floor all at once, half of it coming with them back toward `foot`.
function wormFx.Tear(bite: Vector3, foot: Vector3)
	local back = (foot - bite) * Vector3.new(1, 0, 1)
	back = if back.Magnitude > 1e-3 then back.Unit else Vector3.zAxis
	throw(bite + UP * 0.6, UP + back * 0.7, { { "Column", 14 }, { "Plume", 4 }, { "Chips", 8 } })
	throwRocks(bite, 7, 13, 36, back)
	creatureFx.Shake(bite, 0.9, 40)
end

-- Its jaws shut on the air at `head` (its head's frame), over the floor `foot` stands on.
function wormFx.Snap(head: CFrame, foot: Vector3)
	local way = head.ZVector
	local tip = head.Position + way * 3.4
	throw(tip, way, { { "Chips", 14 } })
	creatureFx.Burst("Core", 1, tip, nil, "Rock")
	creatureFx.Burst("Glow", 1, tip, nil, "Rock")
	creatureFx.Burst("Bars", 8, tip, way, "Rock")
	creatureFx.Burst("Sparks", 10, tip, way + UP * 0.4)
	throw(Vector3.new(tip.X, foot.Y + 0.3, tip.Z), nil, { { "Seam", 5 }, { "Grit", 5 } })
	creatureFx.Shake(tip, 1.1, 42)
end

-- A shot into it while it is stuck, at `at`: its shell chips between its rings.
function wormFx.Chip(at: Vector3, from: Vector3?)
	local back = if from then from - at else UP
	throw(at, back + UP * back.Magnitude * 0.5, { { "Chips", 5 } })
	creatureFx.Burst("Sparks", 3, at, back)
	creatureFx.Burst("Bone", 3, at, back + UP * back.Magnitude * 0.6)
end

-- It screws itself down at `at`: one pull of it, its last when the crown goes under.
function wormFx.Pull(at: Vector3, isLast: boolean)
	throw(at + UP * 0.4, nil, { { "Seam", if isLast then 9 else 4 }, { "Grit", if isLast then 10 else 5 } })
	if isLast then creatureFx.Ring("RingRock", 1, at + UP * 0.3, 0.6) end
	creatureFx.Shake(at, if isLast then 0.7 else 0.35, 34)
end

-- The shot that kills it, at its `head` (its head's frame): its light goes out through its jaws.
function wormFx.Die(head: CFrame)
	throw(head.Position + head.ZVector * 1.5, head.ZVector + UP * 0.6, { { "Chips", 18 } })
	creatureFx.Burst("Glow", 2, head.Position + head.ZVector, nil, "Rock")
	creatureFx.Burst("Bars", 6, head.Position, head.ZVector + UP, "Rock")
	creatureFx.Burst("Bone", 8, head.Position)
end

-- Its dead length comes down on the floor with its head at `at`, lying back toward `foot`; `strength` 1 its hardest.
function wormFx.Slam(at: Vector3, foot: Vector3, strength: number)
	local back = (foot - at) * Vector3.new(1, 0, 1)
	local side = if back.Magnitude > 1e-3 then Vector3.new(-back.Z, 0, back.X).Unit else Vector3.xAxis
	-- Out from under it on both sides: straight up is behind its own body.
	for _, way in { side, -side } do
		throw(at + way * 2.4 + UP * 0.3, way + UP * 0.7, {
			{ "Seam", math.round(7 * strength) },
			{ "Grit", math.round(9 * strength) },
			{ "Plume", math.round(3 * strength) },
		})
		throw(at:Lerp(foot, 0.5) + way * 2.2 + UP * 0.3, way + UP * 0.7, { { "Seam", math.round(4 * strength) } })
	end
	creatureFx.Shake(at, 1.7 * strength, 46)
	if strength < 1 then return end
	creatureFx.Ring("RingRock", 2, at + UP * 0.4, 0.6)
	creatureFx.Crater(at, 4, 1.6, 0.5)
	throwRocks(at, 6, 13, 20)
end

-- What it is made of built ahead, a piece a call: true once it is.
function wormFx.Warm(): boolean
	if #anchors == 0 then
		build()
		return false
	end
	local rubble = creatureFx.Rubble()
	if not brokenFloor.Warm(slabPool(), { ridgeBar() }, Tune.RIDGE_WARM, 1) then return false end
	return brokenFloor.Warm(slabPool(), rubble, Tune.MAX_SLABS, 1)
		and thrownPieces.Warm(rockPool(), { rubble[1], rubble[2] })
end

-- Once a frame: `dt` of enemy time, 0 while the match is held.
function wormFx.Step(dt: number)
	clock += dt
	if slabs then brokenFloor.Step(slabs, TimeCore.TimeScale) end
	if rocks then thrownPieces.Step(rocks, TimeCore.TimeScale) end
	for index = #holes, 1, -1 do
		local hole = holes[index]
		local open = math.clamp((clock - hole.OpenAt) / Tune.HOLE_OPENS, 0, 1)
		local shut = math.clamp((clock - hole.ShutAt) / Tune.HOLE_SHUTS, 0, 1)
		-- In steps: a Size is written only as it changes by one.
		local share = math.round(open * (1 - shut * shut) * 20) / 20
		if share ~= hole.Written then
			hole.Written = share
			local part = hole.Part
			part.Transparency = if share <= 0 then 1 else 0
			local across = math.max(Tune.HOLE_RADIUS * 2 * share, 0.1)
			part.Size = Vector3.new(Tune.HOLE_DEEP, across, across)
		end
		if shut < 1 then continue end
		table.insert(freeHoles, hole.Part)
		holes[index] = holes[#holes]
		holes[#holes] = nil
	end
end

export type TWormHole = THole

return wormFx
