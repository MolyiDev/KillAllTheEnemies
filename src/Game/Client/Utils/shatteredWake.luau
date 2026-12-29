-- A hand of the shattered giant hunting under the ground: the map's floor heaved up over it in its own blocks as it runs and dropped behind it,
-- crooked; then the stop under somebody, the ground swelling there, drawing in once, and the fist up through it. Where it is under the floor is
-- the server's word, carried on between two of them; the hand itself is its owner's (Hand says where it is). One for each of his hands.
local Workspace = game:GetService("Workspace")
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local deepLamps = require(script.Parent.deepLamps)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBurst = require(script.Parent.shatteredBurst)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local springStep = require(script.Parent.Parent.Parent.GlobalClient.Utils.springStep)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local shatteredWake = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis

local Tune = table.freeze({
	CELL = 2,
	-- The ridge: half its width, how high its middle stands, how far ahead of the hand it begins and how long it stays up over it.
	HALF = 7,
	CREST = 5,
	-- Nearer its middle than this the claws are: the floor before them heaps up FRONT high, and as they go by is thrown aside like a bow wave or
	-- falls back broken over the light under it. Going at FULL studs a second the heap is as high as it gets.
	CLAWS = 5,
	FRONT = 3.4,
	FULL = 26,
	ASIDE = 0.45,
	ASIDE_OUT = NumberRange.new(15, 32),
	ASIDE_UP = NumberRange.new(16, 34),
	-- Lit from under, the bricks before it take on this much of his violet.
	LIT = 0.28,
	-- The light it leaves in the furrow: a strip every so many studs, this long along its way, out in GLOWS seconds.
	SEAM_EVERY = 1.6,
	SEAMS = 9,
	GLOWS = 0.5,
	LEAD = 4.5,
	CLAIM_EVERY = 0.7,
	BACK = 5,
	DEEP = 5.8,
	-- Every block of it its own by this much; a share of them are two cells long.
	OWN = 0.32,
	LONG_ONES = 0.4,
	-- Parted: leaning out by so much at its sides, pitched back on its front, and pushed out by so much.
	LEAN = 0.75,
	PITCH = 0.5,
	PARTS = 0.9,
	SHAKES = 0.16,
	-- Dropped: falling at this, one hop, then crooked and a little proud for LIES, and down in SINKS seconds.
	FALL = 58,
	HOP = 0.22,
	PROUD = NumberRange.new(0.3, 1.5),
	CROOKED = 0.42,
	-- Broken floor is not one flat colour: each block this much lighter or darker.
	TONE = 0.26,
	LIES = NumberRange.new(0.8, 1.9),
	SINKS = 0.45,
	-- Its way between two words of the server's: how fast it is made up, and nothing older than STALE carries it on.
	CLOSES = 14,
	STALE = 0.35,
	-- Bricks thrown off its crest this often, and lava where it runs through some.
	BRICK_EVERY = 0.045,
	LAVA_EVERY = 0.07,
	SHAKE_EVERY = 0.14,
	-- Sparks a claw cuts up in a second, and what is left of them this near.
	CUTS = 26,
	CLOSE = 12,
	CLOSE_LIT = 0.6,
	LIGHT = 0.3,
	-- The stop: there in STOPS seconds. The ground heaves in knocks (share of the time, how hard), draws in for BREATH before the blow.
	STOPS = 0.16,
	-- Then nothing at all for this long: it has found them.
	STILL = 0.2,
	-- Cells of its circle looked at a frame meanwhile, and lifted a frame after.
	READS = 8,
	-- It swells over this share of its circle: the warning's own edge is never under it.
	SWELLS = 0.72,
	-- And nothing of the furrow lies nearer than this outside it.
	CLEARS = 2.5,
	TAKES = 9,
	KNOCKS = table.freeze({
		table.freeze({ 0, 0.55 }),
		table.freeze({ 0.36, 0.8 }),
		table.freeze({ 0.62, 1.15 }),
		table.freeze({ 0.8, 1.5 }),
	}),
	DOME = 3.4,
	BREATH = 0.13,
	STIFFNESS = 20,
	DAMPING = 0.38,
	-- The blow: blocks nearer than INNER of the circle are thrown, the rest stand out round it like a crown for CROWN seconds.
	INNER = 0.42,
	CROWN = 1.15,
	CROWN_HIGH = NumberRange.new(2.6, 6),
	CROWN_LEAN = NumberRange.new(0.7, 1.2),
	CROWN_IN = 0.24,
	THROWN_UP = NumberRange.new(38, 82),
	THROWN_OUT = NumberRange.new(8, 32),
	-- Nearer than this it is in somebody's face.
	FACE = 34,
})
-- What its light leaves the furrow as.
local BURNT = Color3.fromRGB(58, 38, 44)
local GLOW_DARK, GLOW = Color3.fromRGB(52, 20, 96), Color3.fromRGB(150, 74, 255)

type TState = "Ridge" | "Falling" | "Lying" | "Swell" | "Crown" | "Sinking"
type TRow = {
	Block: coreBlocks.TBlock,
	State: TState,
	Key: number,
	Key2: number?,
	-- How far along the hand's way it stands, how far aside of it (-1 to 1), and that way.
	Along: number,
	Aside: number,
	Way: Vector3,
	High: number,
	IsMiddle: boolean,
	Phase: number,
	-- What it falls from and since when, and how it lies then.
	Since: number,
	From: CFrame,
	Fallen: CFrame,
	Until: number,
	-- In the swelling: out from its middle, and how far of its radius.
	Out: Vector3,
	Far: number,
}
-- A cell of the stop's circle, how far off its middle, and its floor once that was looked at.
type TAhead = { Spot: Vector3, Off: Vector3, Cell: coreBlocks.TCell? }
type TStop = {
	At: Vector3,
	From: number,
	Seconds: number,
	Radius: number,
	Knocked: number,
	Start: Vector3,
	Ahead: { TAhead },
	-- How many of those were looked at, and how many are up.
	Read: number,
	Took: number,
}
type TWake = {
	Name: string,
	At: Vector3,
	Way: Vector3,
	Travelled: number,
	-- How high it heaps the floor up, by how fast it goes.
	Pace: number,
	Said: Vector3,
	SaidAt: number,
	Velocity: Vector3,
	IsRunning: boolean,
	Rows: { TRow },
	Taken: { [number]: boolean },
	BrickAt: number,
	LavaAt: number,
	ShakesAt: number,
	-- The light in the furrow behind it, each strip taken in turn.
	Seams: { { Part: Part, From: number, Shown: number } },
	-- What its claws strike up, and whether it is told softer for being close.
	Cuts: { ParticleEmitter },
	IsClose: boolean,
	SeamAt: number,
	-- How far it will have gone when the floor ahead is next looked at.
	ClaimsAt: number,
	Host: Part?,
	Emitters: { ParticleEmitter },
	Light: PointLight?,
	Lit: number,
	-- The stop: where, since when, for how long, how wide; its dome, and what shines through it.
	Stop: TStop?,
	Lift: number,
	Speed: number,
	Beds: { Part },
	BedStage: number,
	OnBurst: ((at: Vector3) -> ())?,
}

local wakes: { [string]: TWake } = {}
local clock = 0
local random = Random.new()
local bricks = thrownPieces.NewPool("ShatteredWakeBricks", 56)
bricks.Landed = thrownPieces.BrickLanded
local templates: { BasePart } = {}

local function brickTemplates(): { BasePart }
	if #templates > 0 then return templates end
	templates =
		dinoFx.Chunks("WakeBrick", { Vector3.new(1, 0.8, 1), Vector3.new(1.4, 1.1, 1.2), Vector3.new(2, 1.4, 1.6) })
	return templates
end

local function keyOf(x: number, z: number): number
	return math.floor(x / Tune.CELL) * 4096 + math.floor(z / Tune.CELL)
end

local function newEmitter(host: Instance, name: string, texture: string): ParticleEmitter
	return creatureFx.NewEmitter(name, texture, host)
end

-- What it throws as it runs, all on one unseen part that goes with it, looking its way.
local function buildHost(wake: TWake): Part
	local host = dinoFx.HiddenPart("ShatteredWake", Vector3.new(5, 1, 3))
	for side = -1, 1, 2 do
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.new(side * 3.4, 0.2, 2) * CFrame.Angles(0, side * -1.9, 0) * CFrame.Angles(0.16, 0, 0)
		at.Parent = host
		local dust = newEmitter(at, "Dust", SPRITES.PUFF)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.SpreadAngle = Vector2.new(24, 16)
		dust.Lifetime = NumberRange.new(0.7, 1.15)
		dust.Speed = NumberRange.new(9, 20)
		dust.Drag = 3
		dust.Size = numbers({ 0, 0.9, 0.3, 1.8, 1, 2.4 })
		dust.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
		dust.Acceleration = Vector3.new(0, -5, 0)
		coreGiantLayers.Dusty(dust)
		dust.Rate = 7
		table.insert(wake.Emitters, dust)
	end
	local grit = newEmitter(host, "Grit", SPRITES.BLOCK)
	grit.EmissionDirection = Enum.NormalId.Top
	grit.SpreadAngle = Vector2.new(48, 48)
	grit.Lifetime = NumberRange.new(0.5, 0.85)
	grit.Speed = NumberRange.new(16, 36)
	grit.Acceleration = Vector3.new(0, -66, 0)
	grit.Size = numbers({ 0, 0.9, 0.8, 0.7, 1, 0 })
	coreGiantLayers.Dusty(grit)
	grit.Rate = 34
	table.insert(wake.Emitters, grit)
	-- The hand's own light let out through the ridge: sparks off its crystal, dragged back.
	local sparks = newEmitter(host, "Sparks", SPRITES.BLOCK)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(50, 50)
	sparks.Lifetime = NumberRange.new(0.45, 0.8)
	sparks.Speed = NumberRange.new(10, 26)
	sparks.Drag = 1.5
	sparks.Acceleration = Vector3.new(0, -16, 0)
	sparks.Size = numbers({ 0, 0.8, 0.3, 1.25, 0.75, 0.9, 1, 0 })
	sparks.Color = coreGiantLayers.Ramps.Violet
	sparks.LightEmission = 0.5
	sparks.Brightness = 1.4
	sparks.Rate = 24
	table.insert(wake.Emitters, sparks)
	-- Each claw cuts: a tail of light struck up behind it, seen from across the map.
	for claw = -1.5, 1.5 do
		local at = Instance.new("Attachment")
		at.CFrame =
			CFrame.lookAlong(Vector3.new(claw * 2.1, -1.4, -2.2 + math.abs(claw)), Vector3.new(claw * 0.12, 0.62, 1))
		at.Parent = host
		local cut = newEmitter(at, "Cut", SPRITES.BLOCK)
		cut.EmissionDirection = Enum.NormalId.Front
		cut.SpreadAngle = Vector2.new(9, 13)
		cut.Orientation = Enum.ParticleOrientation.VelocityParallel
		cut.Squash = numbers({ 0, -2.4, 1, -1.4 })
		cut.Lifetime = NumberRange.new(0.2, 0.36)
		cut.Speed = NumberRange.new(20, 40)
		cut.Acceleration = Vector3.new(0, -40, 0)
		cut.Size = numbers({ 0, 1.5, 0.4, 1.7, 1, 0.3 })
		cut.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		cut.LightEmission = 0.9
		cut.Brightness = 1.7
		cut.Rate = Tune.CUTS
		table.insert(wake.Cuts, cut)
		table.insert(wake.Emitters, cut)
	end
	-- And all of it glows from under.
	local glow = newEmitter(host, "Glow", SPRITES.SOFT)
	glow.Lifetime = NumberRange.new(0.3, 0.45)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 6, 0.3, 10, 1, 7 })
	glow.Transparency = numbers({ 0, 1, 0.25, 0.68, 1, 1 })
	glow.Color = ramp(VIOLET.Pale, VIOLET.Hue)
	glow.LightEmission = 1
	glow.Rate = 13
	table.insert(wake.Emitters, glow)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(170, 96, 255)
	light.Range = 24
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	local lamp = Instance.new("Attachment")
	lamp.Position = Vector3.new(0, 5, 0)
	lamp.Parent = host
	light.Parent = lamp
	wake.Light = light
	host.Parent = Workspace.Terrain
	wake.Host = host
	return host
end

local function wakeOf(name: string): TWake
	local found = wakes[name]
	if found then return found end
	local wake: TWake = {
		Name = name,
		At = Vector3.zero,
		Way = Vector3.zAxis,
		Travelled = 0,
		Pace = 1,
		Said = Vector3.zero,
		SaidAt = 0,
		Velocity = Vector3.zero,
		IsRunning = false,
		Rows = {},
		Taken = {},
		BrickAt = 0,
		LavaAt = 0,
		ShakesAt = 0,
		Seams = {},
		Cuts = {},
		IsClose = false,
		SeamAt = 0,
		ClaimsAt = 0,
		Host = nil,
		Emitters = {},
		Light = nil,
		Lit = 0,
		Stop = nil,
		Lift = 0,
		Speed = 0,
		Beds = {},
		BedStage = -1,
		OnBurst = nil,
	}
	wakes[name] = wake
	return wake
end

local function run(wake: TWake, isOn: boolean)
	wake.IsRunning = isOn
	local host = wake.Host or buildHost(wake)
	if isOn then host.CFrame = CFrame.lookAlong(wake.At, wake.Way) end
	for _, emitter in wake.Emitters do
		emitter.Enabled = isOn
	end
end

local function shine(wake: TWake, bright: number)
	local light = wake.Light
	if not light then return end
	local lit = if fxBudget.Share() <= 0.4 then 0 else math.round(bright / 0.02) * 0.02
	if lit == wake.Lit then return end
	light.Brightness = lit
	if (lit > 0) ~= (wake.Lit > 0) then deepLamps.Turn(light, lit > 0) end
	wake.Lit = lit
end

-- ============================== Its blocks ==============================

local function newRow(wake: TWake, block: coreBlocks.TBlock, state: TState, key: number, key2: number?): TRow
	local row: TRow = {
		Block = block,
		State = state,
		Key = key,
		Key2 = key2,
		Along = 0,
		Aside = 0,
		Way = wake.Way,
		High = 0,
		IsMiddle = false,
		Phase = random:NextNumber(0, 6.28),
		Since = clock,
		From = block.Rest,
		Fallen = block.Rest,
		Until = 0,
		Out = Vector3.xAxis,
		Far = 0,
	}
	wake.Taken[key] = true
	if key2 then wake.Taken[key2] = true end
	table.insert(wake.Rows, row)
	return row
end

-- The floor's cells the hand has come to: over its front, as wide as the ridge.
local function claim(wake: TWake)
	local at, way = wake.At, wake.Way
	local across = Vector3.new(way.Z, 0, -way.X)
	local cell = Tune.CELL
	local reach = math.ceil((Tune.HALF + Tune.LEAD) / cell)
	for ix = -reach, reach do
		for iz = -reach, reach do
			local spot = coreBlocks.Snap(at + Vector3.new(ix * cell, 0, iz * cell), cell)
			local key = keyOf(spot.X, spot.Z)
			if wake.Taken[key] then continue end
			local off = spot - at
			local ahead, aside = off:Dot(way), off:Dot(across)
			if ahead < -1 or ahead > Tune.LEAD or math.abs(aside) > Tune.HALF then continue end
			local found = coreBlocks.Read(spot)
			if not found or math.abs(found.At.Y - at.Y) > 5 then
				wake.Taken[key] = true
				continue
			end
			-- Some two cells long, across its way or along it.
			local size, middle, key2 = Vector3.new(cell, Tune.DEEP, cell), found.At, nil :: number?
			if random:NextNumber() < Tune.LONG_ONES then
				local isX = random:NextNumber() < 0.5
				local step = if isX then Vector3.new(cell, 0, 0) else Vector3.new(0, 0, cell)
				local other = keyOf(spot.X + step.X, spot.Z + step.Z)
				local beside = if wake.Taken[other] then nil else coreBlocks.Read(spot + step)
				if beside and math.abs(beside.At.Y - found.At.Y) < 0.05 then
					size += step
					middle += step / 2
					key2 = other
				end
			end
			local block = coreBlocks.Take({
				At = middle,
				Color = coreBlocks.Toned(found.Color, Tune.TONE),
				Material = found.Material,
				Variant = found.Variant,
				Skin = found.Skin,
				SkinU = found.SkinU,
				SkinV = found.SkinV,
			}, size)
			if not block then return end
			local row = newRow(wake, block, "Ridge", key, key2)
			local from = (middle - at):Dot(across) / Tune.HALF
			row.Along = wake.Travelled + (middle - at):Dot(way)
			row.Aside = math.clamp(from, -1, 1)
			local isMiddle = math.abs(from) * Tune.HALF < Tune.CLAWS
			row.IsMiddle = isMiddle
			-- Two banks, and a heap before the claws that is lower than they are.
			row.High = (if isMiddle then Tune.FRONT * (1 - 0.3 * math.abs(row.Aside)) else Tune.CREST)
				* (1 + Tune.OWN * random:NextNumber(-1, 1))
			block.Part.Color = block.Cell.Color:Lerp(VIOLET.Hue, Tune.LIT)
		end
	end
end

local function drop(row: TRow, wait: number)
	-- Its light has gone by.
	row.Block.Part.Color = row.Block.Cell.Color
	row.State = "Falling"
	row.Since = clock + wait
	row.From = row.Block.Frame
	-- On a weak device what lies is taken away sooner: it is most of what there is of it.
	row.Until = random:NextNumber(Tune.LIES.Min, Tune.LIES.Max) * math.clamp(fxBudget.Share(), 0.4, 1)
	row.Fallen = row.Block.Rest
		* CFrame.new(0, random:NextNumber(Tune.PROUD.Min, Tune.PROUD.Max), 0)
		* CFrame.fromAxisAngle(random:NextUnitVector(), random:NextNumber(-1, 1) * Tune.CROOKED)
end

-- True when its block is thrown aside: it is not the furrow's any more.
local function stepRidge(wake: TWake, row: TRow): boolean
	local u = wake.Travelled - row.Along
	local rise = math.clamp((u + Tune.LEAD) / Tune.LEAD, 0, 1)
	-- Up quickly, and a little over.
	local eased = 1 - (1 - rise) ^ 2.2
	local shake = Tune.SHAKES * math.sin(clock * 41 + row.Phase) * eased
	local high = row.High * eased * wake.Pace + shake
	local across = Vector3.new(row.Way.Z, 0, -row.Way.X)
	-- Its front leans back over it, its sides out: a furrow turned up.
	local pitch = Tune.PITCH * eased * math.clamp(1 - u / 3, -0.35, 1)
	local lean = Tune.LEAN * row.Aside * eased
	coreBlocks.Place(
		row.Block,
		CFrame.new(row.Block.Rest.Position + UP * high + across * (row.Aside * Tune.PARTS * eased))
			* CFrame.fromAxisAngle(row.Way, -lean)
			* CFrame.fromAxisAngle(across, -pitch)
	)
	if row.IsMiddle then
		if u < 0.4 then return false end
		-- The claws are there.
		row.Block.Part.Color = row.Block.Cell.Color
		if random:NextNumber() > Tune.ASIDE then
			drop(row, 0)
			return false
		end
		local side = if row.Aside == 0 then 1 else math.sign(row.Aside)
		coreBlocks.Throw(
			row.Block,
			across * side * random:NextNumber(Tune.ASIDE_OUT.Min, Tune.ASIDE_OUT.Max)
				+ UP * random:NextNumber(Tune.ASIDE_UP.Min, Tune.ASIDE_UP.Max) * wake.Pace
				+ row.Way * random:NextNumber(2, 14),
			random:NextNumber(4, 10)
		)
		return true
	end
	if u > Tune.BACK * (0.75 + 0.25 * math.sin(row.Phase)) then drop(row, 0) end
	return false
end

-- Down to how it lies, and once more a little up. True once it does.
local function stepFalling(row: TRow): boolean
	local age = clock - row.Since
	if age < 0 then return false end
	local from, to = row.From.Position, row.Fallen.Position
	local high = math.max(from.Y - to.Y, 0.05)
	local air = math.sqrt(2 * high / Tune.FALL)
	local hop = 2 * air * math.sqrt(Tune.HOP)
	local isDown = age >= air + hop
	local u = math.clamp(age / air, 0, 1)
	local y = if age < air
		then from.Y - 0.5 * Tune.FALL * age * age
		elseif isDown then to.Y
		else to.Y + 4 * high * Tune.HOP * ((age - air) / hop) * (1 - (age - air) / hop)
	local flat = from:Lerp(to, u)
	local turn = row.From.Rotation:Lerp(row.Fallen.Rotation, u)
	coreBlocks.Place(row.Block, CFrame.new(flat.X, y, flat.Z) * turn)
	return isDown
end

local function free(wake: TWake, index: number)
	local rows = wake.Rows
	local row = rows[index]
	coreBlocks.Free(row.Block)
	wake.Taken[row.Key] = nil
	if row.Key2 then wake.Taken[row.Key2] = nil end
	rows[index] = rows[#rows]
	rows[#rows] = nil
end

-- ============================== The swelling, and the fist ==============================

local function buildBeds(wake: TWake, at: Vector3, radius: number)
	local rows = math.floor(radius * 0.8 / Tune.CELL)
	for row = -rows, rows - 1 do
		local z = (row + 0.5) * Tune.CELL
		local half = math.floor(math.sqrt(math.max(radius * radius * 0.64 - z * z, 0)))
		if half < 1 then continue end
		local bed = dinoFx.HiddenPart("ShatteredGlow", Vector3.new(half * 2, 0.1, Tune.CELL))
		bed.Material = Enum.Material.Neon
		bed.Color = GLOW_DARK
		bed.Transparency = 0
		bed.CFrame = CFrame.new(at.X, at.Y - 0.3, at.Z + z)
		bed.Parent = Workspace.Terrain
		table.insert(wake.Beds, bed)
	end
	wake.BedStage = -1
end

local function dropBeds(wake: TWake)
	for _, bed in wake.Beds do
		bed:Destroy()
	end
	table.clear(wake.Beds)
end

-- All of the circle's cells: those the ridge has up already are taken over as they are.
local function claimCircle(wake: TWake, at: Vector3, radius: number)
	local function toSwell(row: TRow, middle: Vector3)
		local off = (middle - at) * Vector3.new(1, 0, 1)
		row.State = "Swell"
		row.Far = math.min(off.Magnitude / radius, 1)
		row.Out = if off.Magnitude > 0.2 then off.Unit else random:NextUnitVector() * Vector3.new(1, 0, 1)
		row.Since = clock
		row.From = row.Block.Frame
		row.High = random:NextNumber(-1, 1)
	end
	for _, row in wake.Rows do
		local off = (row.Block.Cell.At - at) * Vector3.new(1, 0, 1)
		if row.State == "Ridge" and off.Magnitude < radius then
			row.Block.Part.Color = row.Block.Cell.Color
			toSwell(row, row.Block.Cell.At)
		elseif off.Magnitude < radius / Tune.SWELLS + Tune.CLEARS then
			-- Nothing lies on the warning's edge.
			row.Block.Part.Color = row.Block.Cell.Color
			row.State = "Sinking"
			row.Since = clock
			row.From = row.Block.Frame
		elseif row.State == "Ridge" then
			drop(row, random:NextNumber(0, 0.15))
		end
	end
end

-- The circle's cells, its middle first: looked at while the hand comes to a stop, and lifted a few a frame after, so it swells from there outward.
local function planCircle(at: Vector3, radius: number): { TAhead }
	local list: { TAhead } = {}
	local reach = math.ceil(radius / Tune.CELL)
	for ix = -reach, reach do
		for iz = -reach, reach do
			local spot = coreBlocks.Snap(at + Vector3.new(ix * Tune.CELL, 0, iz * Tune.CELL), Tune.CELL)
			local off = (spot - at) * Vector3.new(1, 0, 1)
			if off.Magnitude > radius - 0.4 then continue end
			table.insert(list, { Spot = spot, Off = off, Cell = nil })
		end
	end
	table.sort(list, function(a, b)
		return a.Off.Magnitude < b.Off.Magnitude
	end)
	return list
end

local function takeCircle(wake: TWake, stop: TStop)
	for _ = 1, Tune.TAKES do
		local ahead = stop.Ahead[stop.Took + 1]
		if not ahead then return end
		stop.Took += 1
		local key = keyOf(ahead.Spot.X, ahead.Spot.Z)
		if wake.Taken[key] then continue end
		local cell = ahead.Cell or coreBlocks.Read(ahead.Spot)
		if not cell or math.abs(cell.At.Y - stop.At.Y) > 3 then continue end
		cell.Color = coreBlocks.Toned(cell.Color, Tune.TONE)
		local block = coreBlocks.Take(cell, Vector3.new(Tune.CELL, Tune.DEEP, Tune.CELL))
		if not block then continue end
		coreBlocks.Place(block, block.Rest)
		local row = newRow(wake, block, "Swell", key)
		row.Far = math.min(ahead.Off.Magnitude / (stop.Radius * Tune.SWELLS), 1)
		row.Out = if ahead.Off.Magnitude > 0.2 then ahead.Off.Unit else Vector3.xAxis
		row.Since = clock
		row.From = block.Frame
		row.High = random:NextNumber(-1, 1)
	end
end

local function stepSwell(wake: TWake, row: TRow)
	local lift = wake.Lift * (math.cos(row.Far * math.pi / 2) ^ 1.1)
	local high = Tune.DOME * lift * (1 + 0.3 * row.High)
	if lift > 0.04 then
		high += 0.13 * math.sin(clock * 47 + row.Phase) * math.min(lift * 3, 1)
	end
	local tilt = 0.5 * math.clamp(wake.Lift, -0.2, 1.4) * math.sin(row.Far * math.pi)
	local goal = CFrame.new(row.Block.Rest.Position + UP * high) * CFrame.fromAxisAngle(UP:Cross(row.Out), tilt)
	-- What was the ridge settles into it.
	local u = math.min((clock - row.Since) / 0.18, 1)
	coreBlocks.Place(row.Block, if u < 1 then row.From:Lerp(goal, u) else goal)
end

local function burstUp(wake: TWake, at: Vector3, radius: number)
	dropBeds(wake)
	wake.Stop = nil
	wake.Lift, wake.Speed = 0, 0
	for index = #wake.Rows, 1, -1 do
		local row = wake.Rows[index]
		if row.State ~= "Swell" then continue end
		if row.Far < Tune.INNER then
			local block = row.Block
			coreBlocks.Place(block, block.Rest + UP * random:NextNumber(2.5, 4))
			coreBlocks.Throw(
				block,
				row.Out * random:NextNumber(Tune.THROWN_OUT.Min, Tune.THROWN_OUT.Max)
					+ UP * random:NextNumber(Tune.THROWN_UP.Min, Tune.THROWN_UP.Max) * (1.1 - 0.5 * row.Far),
				random:NextNumber(4, 11)
			)
			wake.Taken[row.Key] = nil
			if row.Key2 then wake.Taken[row.Key2] = nil end
			wake.Rows[index] = wake.Rows[#wake.Rows]
			wake.Rows[#wake.Rows] = nil
			continue
		end
		row.State = "Crown"
		row.Since = clock + (row.Far - Tune.INNER) * 0.09
		-- A bud first, its petals all but shut round the fist; then it opens.
		row.From = CFrame.new(row.Block.Rest.Position + UP * 3.2 * (1 - 0.4 * row.Far) - row.Out * 0.3)
			* CFrame.fromAxisAngle(UP:Cross(row.Out), -0.28)
		row.Until = clock + Tune.CROWN * random:NextNumber(0.75, 1.2)
		-- Highest where the fist went by, lying down toward the edge.
		local near = 1 - (row.Far - Tune.INNER) / (1 - Tune.INNER)
		local high = Tune.CROWN_HIGH.Min
			+ (Tune.CROWN_HIGH.Max - Tune.CROWN_HIGH.Min) * near * random:NextNumber(0.7, 1.1)
		local lean = Tune.CROWN_LEAN.Min + (Tune.CROWN_LEAN.Max - Tune.CROWN_LEAN.Min) * random:NextNumber()
		row.Fallen = CFrame.new(row.Block.Rest.Position + UP * high + row.Out * (0.5 + 0.8 * near))
			* CFrame.fromAxisAngle(UP:Cross(row.Out), lean)
			* CFrame.Angles(0, random:NextNumber(-0.3, 0.3), 0)
	end
	local color = coreGiantGround.At(at + UP * 2)
	local throw = shatteredBurst.Throw
	throw(at + UP * 1.5, UP, {
		{ "VioletCore", 1 },
		{ "VioletBars", 12 },
		{ "VioletStreaks", 13 },
		{ "Chunks", 6 },
		{ "VioletGlow", 1 },
		{ "Dust", if creatureFx.IsNear(at, 14) then 2 else 5 },
		{ "Grit", 18 },
	})
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index = 1, 6 do
		local turn = (index + random:NextNumber(-0.2, 0.2)) * math.pi / 3
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		-- Its dust goes round who is looking at it from close by, never into their eyes.
		local to = (eye - at) * Vector3.new(1, 0, 1)
		local isInFace = to.Magnitude < Tune.FACE and way:Dot(to) > 0.5 * to.Magnitude
		throw(at + way * radius * 0.5 + UP * 0.7, (way + UP * 0.3).Unit, {
			{ "Press", if isInFace then 0 else 4 },
			{ "Grit", 5 },
			{ if index % 2 == 0 then "Violet" else "VioletShade", 5 },
		})
	end
	creatureFx.Later(0.05, function()
		throw(at + UP * 6, UP, { { "Splinters", 12 }, { "Glints", 9 }, { "VioletStreaks", 8 } })
	end)
	for index = 1, thrownPieces.Allowed(bricks, math.round(14 * dinoFx.SolidShare()), creatureFx.DistanceTo(at)) do
		local turn = random:NextNumber(0, 6.28)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			bricks,
			brickTemplates()[index % 3 + 1],
			color:Lerp(Color3.new(), random:NextNumber(0, 0.25)),
			at + way * 3 + UP * 2,
			way * random:NextNumber(12, 34) + UP * random:NextNumber(26, 58),
			at.Y
		)
	end
	coreGiantFx.Flash(at + UP * 5, 0.62, 48, 0.42, true)
	creatureFx.Shake(at, 3.4, 110)
end

local function stepStop(wake: TWake, dt: number)
	local stop = wake.Stop
	if not stop then return end
	local age = clock - stop.From
	if age < Tune.STOPS then
		local u = 1 - (1 - age / Tune.STOPS) ^ 2
		wake.At = stop.Start:Lerp(stop.At, u)
		wake.Travelled += (1 - age / Tune.STOPS) * 14 * dt
		for _ = 1, Tune.READS do
			local ahead = stop.Ahead[stop.Read + 1]
			if not ahead then break end
			stop.Read += 1
			ahead.Cell = coreBlocks.Read(ahead.Spot)
		end
		return
	end
	if #wake.Beds == 0 then
		wake.At = stop.At
		run(wake, false)
		claimCircle(wake, stop.At, stop.Radius * Tune.SWELLS)
		buildBeds(wake, stop.At, stop.Radius * Tune.SWELLS)
		creatureFx.Shake(stop.At, 0.8, 60)
	end
	if age < Tune.STOPS + Tune.STILL then return end
	takeCircle(wake, stop)
	local u = (age - Tune.STOPS - Tune.STILL) / (stop.Seconds - Tune.STOPS - Tune.STILL)
	local knock = Tune.KNOCKS[stop.Knocked + 1]
	if knock and u >= knock[1] then
		stop.Knocked += 1
		wake.Speed += 11 * knock[2]
		creatureFx.Shake(stop.At, 0.5 + 0.7 * knock[2], 60)
		local turn = random:NextNumber(0, 6.28)
		for index = 1, 3 do
			local way = Vector3.new(math.cos(turn + index * 2.09), 0, math.sin(turn + index * 2.09))
			shatteredBurst.Throw(stop.At + way * stop.Radius * 0.55 + UP * 1.2, UP, {
				{ "Violet", 4 },
				{ "Grit", 5 },
				{ "Dust", 1 },
			})
		end
	end
	local isBreath = stop.Seconds - age < Tune.BREATH
	local held = if isBreath then -0.2 else 0.2 + 0.6 * math.clamp(u, 0, 1)
	wake.Lift, wake.Speed = springStep(
		wake.Lift,
		wake.Speed,
		held,
		if isBreath then 46 else Tune.STIFFNESS,
		if isBreath then 0.8 else Tune.DAMPING,
		dt
	)
	-- Its light through the seams, brighter to the end; dark while it draws in.
	local glow = if isBreath then 0.15 else math.clamp(0.2 + 0.5 * u + 0.35 * wake.Lift, 0, 1)
	local stage = math.round(glow * 10)
	if stage ~= wake.BedStage then
		wake.BedStage = stage
		for _, bed in wake.Beds do
			bed.Color = GLOW_DARK:Lerp(GLOW, stage / 10)
			bed.CFrame = CFrame.new(bed.Position.X, stop.At.Y + (if isBreath then -0.3 else 0.04), bed.Position.Z)
		end
	end
	shine(wake, Tune.LIGHT * glow)
	if age >= stop.Seconds then
		local at = stop.At
		burstUp(wake, at, stop.Radius)
		shine(wake, 0)
		if wake.OnBurst then wake.OnBurst(at) end
	end
end

-- ============================== Public ==============================

-- The hand `name` ("L", "R") goes under the floor at `at`, looking `way`: the ground closes over it and the hunt begins.
function shatteredWake.Start(name: string, at: Vector3, way: Vector3)
	local wake = wakeOf(name)
	local _, floor = coreGiantGround.At(at + UP * 2)
	wake.At = floor or at
	wake.Said, wake.SaidAt, wake.Velocity = wake.At, clock, Vector3.zero
	local flat = way * Vector3.new(1, 0, 1)
	wake.Way = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	wake.Stop = nil
	run(wake, true)
	shatteredBurst.Throw(wake.At + UP, UP, { { "Dust", 8 }, { "Grit", 14 }, { "Violet", 6 } })
	creatureFx.Shake(wake.At, 1.4, 70)
end

-- The server's word on where it is, as often as it comes.
function shatteredWake.Go(name: string, at: Vector3)
	local wake = wakes[name]
	if not wake or not wake.IsRunning then return end
	local since = clock - wake.SaidAt
	if since > 1e-3 then wake.Velocity = (at - wake.Said) * Vector3.new(1, 0, 1) / since end
	wake.Said, wake.SaidAt = at, clock
end

-- It stops under `at`: the ground swells there, `radius` round, and the fist is up through it in `seconds`; `onBurst` as it is.
function shatteredWake.Stop(name: string, at: Vector3, radius: number, seconds: number, onBurst: ((at: Vector3) -> ())?)
	local wake = wakeOf(name)
	local _, floor = coreGiantGround.At(at + UP * 2)
	wake.OnBurst = onBurst
	wake.Stop = {
		At = floor or at,
		From = clock,
		Seconds = math.max(seconds, Tune.STOPS + 0.1),
		Radius = radius,
		Knocked = 0,
		Start = wake.At,
		Ahead = planCircle(floor or at, radius * Tune.SWELLS),
		Read = 0,
		Took = 0,
	}
end

-- Where the hand is while it hunts, level, looking its way, at the floor's height: its owner draws it under that. nil while it does not.
function shatteredWake.Hand(name: string): CFrame?
	local wake = wakes[name]
	if not wake or not (wake.IsRunning or wake.Stop) then return nil end
	return CFrame.lookAlong(wake.At, wake.Way)
end

-- It is called off: what it has up falls back.
function shatteredWake.LetGo(name: string)
	local wake = wakes[name]
	if not wake then return end
	run(wake, false)
	shine(wake, 0)
	dropBeds(wake)
	wake.Stop = nil
	for _, row in wake.Rows do
		if row.State == "Ridge" or row.State == "Swell" then drop(row, random:NextNumber(0, 0.2)) end
	end
end

function shatteredWake.Clear()
	for name, wake in wakes do
		shatteredWake.LetGo(name)
		for index = #wake.Rows, 1, -1 do
			free(wake, index)
		end
		table.clear(wake.Taken)
	end
end

-- The next strip of its light, in the furrow right behind the claws.
local function laySeam(wake: TWake)
	wake.SeamAt = wake.Travelled + Tune.SEAM_EVERY
	local seams = wake.Seams
	local seam = seams[1]
	if #seams < Tune.SEAMS then
		local part = dinoFx.HiddenPart("ShatteredSeam", Vector3.new(Tune.CLAWS * 1.7, 0.1, Tune.SEAM_EVERY + 0.5))
		part.Material = Enum.Material.Neon
		part.Transparency = 0
		part.Parent = Workspace.Terrain
		seam = { Part = part, From = 0, Shown = -1 }
	else
		table.remove(seams, 1)
	end
	seam.From, seam.Shown = clock, -1
	seam.Part.CFrame = CFrame.lookAlong(wake.At + UP * 0.05 - wake.Way * 0.8, wake.Way)
	table.insert(seams, seam)
end

-- Out from white violet to burnt rock; then under the floor.
local function stepSeams(wake: TWake)
	for _, seam in wake.Seams do
		if seam.From < 0 then continue end
		local age = (clock - seam.From) / Tune.GLOWS
		if age > 1.5 then
			seam.From = -1
			seam.Part.CFrame = CFrame.new(0, -400, 0)
			continue
		end
		local shown = math.min(math.floor(age * 8), 8)
		if shown == seam.Shown then continue end
		seam.Shown = shown
		local u = shown / 8
		seam.Part.Color = if u < 0.3 then VIOLET.Pale:Lerp(GLOW, u / 0.3) else GLOW:Lerp(BURNT, (u - 0.3) / 0.7)
	end
end

local function stepRun(wake: TWake, dt: number)
	-- Where the server has it by now, and a share of what the last word was off by.
	local age = math.min(clock - wake.SaidAt, Tune.STALE)
	local goal = wake.Said + wake.Velocity * age
	local at = wake.At + wake.Velocity * dt
	at += (goal - at) * (1 - math.exp(-Tune.CLOSES * dt))
	local moved_ = (at - wake.At) * Vector3.new(1, 0, 1)
	local far = moved_.Magnitude
	if far > 1e-3 then
		local way = wake.Way:Lerp(moved_.Unit, 1 - math.exp(-16 * dt))
		if way.Magnitude > 1e-2 then wake.Way = way.Unit end
	end
	wake.Travelled += far
	local pace = 0.6 + 0.5 * math.min(far / dt / Tune.FULL, 1)
	wake.Pace += (pace - wake.Pace) * (1 - math.exp(-6 * dt))
	if wake.Travelled >= wake.SeamAt then laySeam(wake) end
	local _, floor = coreGiantGround.At(Vector3.new(at.X, wake.At.Y + 2, at.Z))
	wake.At = Vector3.new(at.X, if floor then floor.Y else wake.At.Y, at.Z)
	if wake.Travelled >= wake.ClaimsAt then
		wake.ClaimsAt = wake.Travelled + Tune.CLAIM_EVERY
		claim(wake)
	end
	local host = wake.Host
	if host then host.CFrame = CFrame.lookAlong(wake.At + UP * 2.4, wake.Way) end
	shine(wake, Tune.LIGHT * (0.85 + 0.15 * math.sin(clock * 23)))
	-- Close by, its claws are to be seen and not their light.
	local isClose = creatureFx.IsNear(wake.At, Tune.CLOSE)
	if isClose ~= wake.IsClose then
		wake.IsClose = isClose
		for _, cut in wake.Cuts do
			cut.Rate = if isClose then Tune.CUTS * Tune.CLOSE_LIT else Tune.CUTS
			cut.Brightness = if isClose then 1.7 * Tune.CLOSE_LIT else 1.7
		end
	end
	if far < 1e-3 then return end

	if clock >= wake.BrickAt then
		wake.BrickAt = clock + Tune.BRICK_EVERY / math.max(fxBudget.Share(), 0.4)
		local across = Vector3.new(wake.Way.Z, 0, -wake.Way.X)
		local side = if random:NextNumber() < 0.5 then -1 else 1
		local color = coreGiantGround.At(wake.At + UP * 2)
		if thrownPieces.Allowed(bricks, 1, creatureFx.DistanceTo(wake.At)) > 0 then
			thrownPieces.Throw(
				bricks,
				brickTemplates()[random:NextInteger(1, 3)],
				color:Lerp(Color3.new(), random:NextNumber(0, 0.25)),
				wake.At + UP * 4 + across * side * random:NextNumber(0, 2.5),
				across * side * random:NextNumber(4, 17)
					+ UP * random:NextNumber(16, 38)
					+ wake.Way * random:NextNumber(-4, 12),
				wake.At.Y
			)
		end
	end
	if clock >= wake.LavaAt and coreGiantGround.IsLaid(wake.At) and not coreGiantGround.ShelfAt(wake.At) then
		wake.LavaAt = clock + Tune.LAVA_EVERY
		coreGiantFx.Splash(wake.At, 3, 5, 32)
		shatteredBurst.Throw(wake.At + UP * 0.6, UP, { { "Splash", 4 }, { "Skin", 2 } })
	end
	if clock >= wake.ShakesAt then
		wake.ShakesAt = clock + Tune.SHAKE_EVERY
		creatureFx.Shake(wake.At, 0.5, 34)
	end
end

local function stepRows(wake: TWake)
	for index = #wake.Rows, 1, -1 do
		local row = wake.Rows[index]
		local state = row.State
		if state == "Ridge" then
			if stepRidge(wake, row) then
				wake.Taken[row.Key] = nil
				if row.Key2 then wake.Taken[row.Key2] = nil end
				wake.Rows[index] = wake.Rows[#wake.Rows]
				wake.Rows[#wake.Rows] = nil
			end
		elseif state == "Swell" then
			stepSwell(wake, row)
		elseif state == "Falling" then
			if stepFalling(row) then
				row.State = "Lying"
				row.Until += clock
			end
		elseif state == "Lying" then
			if clock < row.Until then continue end
			row.State = "Sinking"
			row.Since = clock
			row.From = row.Block.Frame
		elseif state == "Crown" then
			local age = clock - row.Since
			if age < 0 then continue end
			local u = math.min(age / Tune.CROWN_IN, 1)
			if u < 1 or row.Far < 2 then
				local t = u - 1
				local eased = 1 + 2.7 * t * t * t + 1.7 * t * t
				coreBlocks.Place(row.Block, row.From:Lerp(row.Fallen, eased))
				-- Written once more as it comes to rest, then left alone.
				if u >= 1 then row.Far = 2 end
			end
			if clock >= row.Until then
				row.State = "Sinking"
				row.Since = clock
				row.From = row.Block.Frame
			end
		else
			local u = (clock - row.Since) / Tune.SINKS
			if u >= 1 then
				free(wake, index)
				continue
			end
			coreBlocks.Place(row.Block, row.From:Lerp(row.Block.Rest, u * u))
		end
	end
end

-- What it is made of, built ahead of the fight, a piece a call: true once it is.
function shatteredWake.Warm(): boolean
	for _, name in { "L", "R" } do
		local wake = wakeOf(name)
		if wake.Host then continue end
		buildHost(wake)
		return false
	end
	return thrownPieces.Warm(bricks, brickTemplates())
end

-- Once a frame, `dt` of the enemies' time; coreBlocks.Step after it.
function shatteredWake.Step(dt: number, scale: number)
	clock += dt
	thrownPieces.Step(bricks, scale)
	if dt <= 0 then return end
	for _, wake in wakes do
		if wake.Stop then
			stepStop(wake, dt)
		elseif wake.IsRunning then
			stepRun(wake, dt)
		end
		stepRows(wake)
		if #wake.Seams > 0 then stepSeams(wake) end
	end
end

return shatteredWake
