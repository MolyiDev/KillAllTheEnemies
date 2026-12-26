-- What the Gargoyle's abilities draw with (statueFx over this): their kit's bursts, a blow on the floor in the house
-- look (a square ring, the floor broken up and its bricks thrown, a light), and stone shards flown at bodies. The look is on templates at ReplicatedStorage.Effects.GargoyleFx, a place instance, not Rojo, made by
-- Assets/effects/gargoyle. A template the place lacks is skipped, so this ships before it is in it.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local builtAhead = require(script.Parent.builtAhead)
local burstLayers = require(script.Parent.burstLayers)
local fxLater = require(script.Parent.fxLater)
local fxPaint = require(script.Parent.fxPaint)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local gargoyleFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "GargoyleFx"
local UP = Vector3.yAxis

-- The kit's colours its lights take (make_gargoyle_effects_rbxmx.py's): the statue's amber, and its white-hot.
gargoyleFx.AMBER = Color3.fromRGB(255, 168, 56)
gargoyleFx.HOT = Color3.fromRGB(255, 236, 200)

local Tune = table.freeze({
	-- A blow's burst (the `Slam` template, drawn SLAM_DRAWN studs out at a size of 1), thrown at the nearest of SIZES
	-- in beats (VFX.md 68): its first frame's long bars and rays; the glow, sparks, the brew's fountain and a body; the
	-- shell, rock and pops; glints, dust and the stain that stays.
	SLAM_STAGES = {
		{
			At = 0,
			Layers = {
				Core = NumberRange.new(1, 1),
				Slit = NumberRange.new(4, 5),
				DarkSlit = NumberRange.new(2, 3),
				Rays = NumberRange.new(12, 15),
			},
		},
		{
			At = 0.05,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Streaks = NumberRange.new(10, 14),
				Molten = NumberRange.new(6, 8),
				Rock = NumberRange.new(6, 9),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(12, 16),
				ShellShade = NumberRange.new(5, 7),
				Chips = NumberRange.new(20, 28),
				Pops = NumberRange.new(5, 7),
			},
		},
		{
			At = 0.1,
			Layers = {
				Puffs = NumberRange.new(10, 14),
				Scorch = NumberRange.new(1, 1),
			},
		},
	},
	SLAM_DRAWN = 7,
	SIZES = { 0.35, 0.5, 0.75, 1, 1.25, 1.5, 2, 3 },
	-- Its shockwave: the kit's `Ring`, a square baked to RING_DRAWN studs of reach, drawn at RING_STEPS steps of it
	-- (rounded down: a player's blow is never drawn past what it deals).
	RING = {
		Under = NumberRange.new(1, 1),
		Wash = NumberRange.new(1, 1),
		Shock = NumberRange.new(1, 1),
		Echo = NumberRange.new(1, 1),
	},
	RING_DRAWN = 7,
	RING_STEPS = 8,
	RING_AT = 0.04,
	FLOOR_AT = 0.07,
	DUST_AT = 0.08,
	DUST_PUFFS = 9,
	DUST_FLAT = { Dust = NumberRange.new(1, 1) },
	CRUMBS_AT = 0.36,
	RING_CRUMBS = { Pixels = NumberRange.new(1, 2), Shade = NumberRange.new(0, 1) },
	-- Bursts laid for later (Later) wait in a list of at most LATER, LATER_A_FRAME of them thrown a frame, none over
	-- LATER_RANGE studs from the camera.
	LATER = 160,
	LATER_A_FRAME = 18,
	LATER_RANGE = 160,
	-- The floor it breaks: at most SLABS chunks out at once, none for a blow over SLAB_RANGE studs from the camera;
	-- its bricks thrown BRICK_OUT out and BRICK_LIFT up, BRICKS in the air at once at most.
	SLABS = 160,
	SLAB_RANGE = 150,
	BRICKS = 40,
	BRICK_OUT = NumberRange.new(12, 28),
	BRICK_LIFT = NumberRange.new(22, 40),
	-- A light: this bright (times its strength), this far, gone in LIGHT_SECONDS, its range growing LIGHT_SPREAD more
	-- as it goes out, LIGHT_UP over where it is asked for; none over LIGHT_REACH studs from the camera. LIGHTS at once.
	LIGHT_BRIGHTNESS = 0.48,
	LIGHT_RANGE = 26,
	LIGHT_SECONDS = 0.42,
	LIGHT_SPREAD = 0.45,
	LIGHT_UP = 3,
	LIGHT_REACH = 120,
	LIGHTS = 4,
	-- The floor under a point is looked for from this far over it to this far under it.
	FLOOR_LOOK_UP = 5,
	FLOOR_SEARCH = 40,
	FLOOR_COLOR = Color3.fromRGB(200, 190, 170),
	-- A shard: a chip of the statue's stone SHARD_SIZE big with the kit's `Shard` ribbon behind it, flown on an arc
	-- SHARD_ARC studs high at its middle, turning SHARD_SPIN times a second; at most SHARDS in the air (eight statues' 9
	-- and the Gargoyle's own 4; the oldest lands at once past them), none thrown over SHARD_RANGE studs from the camera
	-- (its blow still lands).
	SHARD_SIZE = Vector3.new(0.9, 0.8, 1.8),
	SHARD_COLOR = Color3.fromRGB(150, 146, 138),
	SHARD_ARC = 2.2,
	SHARD_SPIN = 2.5,
	SHARDS = 76,
	SHARD_RANGE = 240,
	-- A shard leaving its chest spits SHARD_OUT of the hit's layers along its way, at SHARD_OUT_SIZE.
	SHARD_OUT = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(1, 2),
		Pixels = NumberRange.new(1, 2),
		Dust = NumberRange.new(0, 1),
	},
	SHARD_OUT_SIZE = 0.5,
	SHARD_HIT = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(5, 8),
		Pixels = NumberRange.new(4, 6),
		Shade = NumberRange.new(2, 3),
		Sparks = NumberRange.new(3, 5),
		Dust = NumberRange.new(1, 2),
	},
})

-- A shard in flight: its part, its ribbon, where from (asked as it leaves: its thrower moves) and to (`To` asked each
-- frame: a body moves), its span and age (below 0 it waits its turn, with no part yet), and what is called as it lands
-- (with where, and the way it was going).
type TShard = {
	Part: BasePart?,
	Trail: Trail?,
	FromAt: () -> Vector3?,
	From: Vector3,
	To: () -> Vector3?,
	Last: Vector3,
	Seconds: number,
	Age: number,
	Spin: Vector3,
	OnLand: ((at: Vector3, way: Vector3) -> ())?,
}

-- A burst for later keeps the paint the kit had when it was asked for (Painted), or it would go off in amber.
type TLater = {
	Name: string,
	Counts: { [string]: NumberRange },
	At: Vector3,
	Up: Vector3,
	Size: number,
	ThrowAt: number,
	Paint: fxPaint.TPaint?,
}
type TLight = { Holder: Attachment, Light: PointLight, From: number, Peak: number, Seconds: number }

-- The ring's layers too: grown by the square root of its share, as the rest are.
local kit = kitLayers.New({
	Pool = true,
	Scorch = true,
	Under = true,
	Wash = true,
	Shock = true,
	Echo = true,
	Ring = true,
})
local slabs = brokenFloor.NewPool("GargoyleSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("GargoyleBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local laters: { TLater } = {}
local calls: fxLater.TCalls = {}
local lights: { TLight } = {}
local partsFolder: Folder? = nil
local shards: { TShard } = {}
local spareShards: { BasePart } = {}
-- Each shard part's ribbon (none while the place lacks the template), kept so a reused part is not searched.
local trailOf: { [BasePart]: Trail } = {}
local steppedAt = -1
local lastStepAt = -1
-- Where it draws: the world its parts are in, the camera its distances are measured from, and a flat floor at a height
-- in its colour instead of the arena's (nil: the Workspace's own).
local drawnIn = {
	Root = Workspace :: WorldRoot,
	Camera = nil :: Camera?,
	Floor = nil :: number?,
	FloorColor = Tune.FLOOR_COLOR,
}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- What the slabs, the bricks, the shards and Floor stand on; nil is Workspace.Arena. The lobby's range names its
-- own hall.
function gargoyleFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	bricks.FloorParams = params
end

-- Draws in `root` from now on (a copy of this module required for a show's viewport: its WorldModel), its distances
-- measured from `camera`, standing on a flat floor at `floor` in `floorColor`: no light is made there (a viewport
-- draws none) and its bricks land silent. Never called on the game's own copy.
function gargoyleFx.SetWorld(root: WorldRoot, camera: Camera, floor: number, floorColor: Color3)
	drawnIn.Root, drawnIn.Camera, drawnIn.Floor, drawnIn.FloorColor = root, camera, floor, floorColor
	slabs.Parts.Parent = root
	slabs.FlatFloor = floor
	bricks.Parts.Parent = root
	bricks.FlatFloor = floor
	bricks.Landed = nil
end

-- The world it draws in (the Workspace, or SetWorld's).
function gargoyleFx.Root(): WorldRoot
	return drawnIn.Root
end

-- Whether it draws in the Workspace (lights), not a show's viewport.
function gargoyleFx.IsInWorkspace(): boolean
	return drawnIn.Root == Workspace
end

-- The flat floor's height it stands on in a show's viewport (SetWorld's), nil in the Workspace.
function gargoyleFx.FlatFloor(): number?
	return drawnIn.Floor
end

-- Where the camera its distances are measured from is.
function gargoyleFx.Eye(): Vector3
	return (drawnIn.Camera or Workspace.CurrentCamera).CFrame.Position
end

-- The kit's template `name`, or nil while the place lacks it.
function gargoyleFx.Template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- Where this kit's own parts live: outside Workspace.Arena (nothing aims at or lands on them) and outside every
-- character (nothing that copies or cuts up a body finds them).
function gargoyleFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "GargoyleFx"
	made.Parent = drawnIn.Root
	partsFolder = made
	return made
end

-- The one of SIZES nearest `size`.
function gargoyleFx.Sized(size: number): number
	local best, bestOff = 1, math.huge
	for _, candidate in Tune.SIZES do
		local off = math.abs(candidate - size)
		if off < bestOff then
			best, bestOff = candidate, off
		end
	end
	return best
end

-- Runs `run` (calls of this kit's, for the Stone Wings' painted gem: wingsFx) with the copies it hands out in `paint`
-- (nil: as authored). The abilities' never are.
function gargoyleFx.Painted(paint: fxPaint.TPaint?, run: () -> ())
	kitLayers.Painted(kit, paint, run)
end

-- Throws template `name` at `at` (+Y along `up`), each layer as many as `counts` says, grown to `size` (one of SIZES).
function gargoyleFx.Burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	if not gargoyleFx.Template(name) then return end
	local layers: TLayers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Template `name` thrown `delay` seconds from now at `at` (+Y along `up`), grown to `size`. Skipped past LATER or far
-- from the camera.
function gargoyleFx.Later(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	delay: number
)
	if #laters >= Tune.LATER then return end
	if (at - gargoyleFx.Eye()).Magnitude > Tune.LATER_RANGE then return end
	laters[#laters + 1] = {
		Name = name,
		Counts = counts,
		At = at,
		Up = up,
		Size = size,
		ThrowAt = os.clock() + delay,
		Paint = kit.Paint,
	}
end

-- `run` called `delay` seconds from now (os.clock), from the frame's Step.
function gargoyleFx.After(delay: number, run: () -> ())
	fxLater.Add(calls, os.clock() + delay, run)
end

-- The floor under `at` and its colour, or `at` and a plain floor's over none.
function gargoyleFx.Floor(at: Vector3): (Vector3, Color3)
	local flat = drawnIn.Floor
	if flat then return Vector3.new(at.X, flat, at.Z), drawnIn.FloorColor end
	local result = sightCast(at + UP * Tune.FLOOR_LOOK_UP, -UP * (Tune.FLOOR_LOOK_UP + Tune.FLOOR_SEARCH), floorParams)
	if not result then return at, Tune.FLOOR_COLOR end
	local hit = result.Instance
	return result.Position, if hit:IsA("BasePart") then hit.Color else Tune.FLOOR_COLOR
end

-- The kit's parts under folder `name`, kept in `into` once found (empty while the place lacks them).
local function partsOf(name: string, into: { BasePart }): { BasePart }
	if #into > 0 and into[1].Parent then return into end
	table.clear(into)
	local found = gargoyleFx.Template(name)
	if not found then return into end
	for _, child in found:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	table.sort(into, function(a, b)
		return a.Name < b.Name
	end)
	return into
end

-- The floor broken up in a ring round `at` out to `radius`, standing `hold` seconds.
function gargoyleFx.Crater(at: Vector3, radius: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - gargoyleFx.Eye()).Magnitude > Tune.SLAB_RANGE then return end
	local floor, color = gargoyleFx.Floor(at)
	brokenFloor.Crater(slabs, chunks, floor, color, radius, hold, {})
end

-- `count` of the floor's bricks thrown out of `at` (on the floor), all round it.
function gargoyleFx.Bricks(at: Vector3, count: number)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	local _, color = gargoyleFx.Floor(at)
	local distance = (at - gargoyleFx.Eye()).Magnitude
	for _ = 1, thrownPieces.Allowed(bricks, count, distance) do
		local turn = random:NextNumber(-math.pi, math.pi)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			bricks,
			thrown[random:NextInteger(1, #thrown)],
			color,
			at + out * random:NextNumber(0, 2) + UP * 0.6,
			out * random:NextNumber(Tune.BRICK_OUT.Min, Tune.BRICK_OUT.Max)
				+ UP * random:NextNumber(Tune.BRICK_LIFT.Min, Tune.BRICK_LIFT.Max),
			at.Y
		)
	end
end

-- A light that is out, a new one while fewer than LIGHTS are made, or else the one lit longest ago.
local function takeLight(): TLight
	local oldest: TLight? = nil
	for _, light in lights do
		if not light.Light.Enabled then return light end
		if not oldest or light.From < oldest.From then oldest = light end
	end
	if oldest and #lights >= Tune.LIGHTS then return oldest end

	local holder = Instance.new("Attachment")
	holder.Name = "GargoyleLight"
	holder.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Shadows = false
	made.Parent = holder
	local light: TLight = { Holder = holder, Light = made, From = 0, Peak = 0, Seconds = Tune.LIGHT_SECONDS }
	lights[#lights + 1] = light
	return light
end

-- A light at `at` in `color` (amber when nil) for `seconds` (LIGHT_SECONDS when nil), `strength` of a full blow's.
function gargoyleFx.Flash(at: Vector3, strength: number, color: Color3?, seconds: number?)
	if drawnIn.Root ~= Workspace then return end
	if (at - gargoyleFx.Eye()).Magnitude > Tune.LIGHT_REACH then return end
	local now = os.clock()
	local light = takeLight()
	light.Holder.WorldPosition = at + UP * Tune.LIGHT_UP
	light.Light.Color = color or gargoyleFx.AMBER
	light.Light.Range = Tune.LIGHT_RANGE
	light.Light.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	light.Light.Enabled = true
	light.From, light.Peak, light.Seconds = now, Tune.LIGHT_BRIGHTNESS * strength, seconds or Tune.LIGHT_SECONDS
end

-- A shockwave on the floor from `at` out to `radius`: the kit's square ring, its pool and its echo, `delay` from now.
function gargoyleFx.Shock(at: Vector3, radius: number, delay: number?)
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share <= 0 then return end
	if delay and delay > 0 then
		gargoyleFx.Later("Ring", Tune.RING, at, UP, share, delay)
	else
		gargoyleFx.Burst("Ring", Tune.RING, at, UP, share)
	end
end

-- The blow's dust thrown flat along the floor all round it, and its ring ending as pixels on its square's edge.
local function settle(floor: Vector3, radius: number, size: number)
	for index = 1, Tune.DUST_PUFFS do
		local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.05, math.sin(angle))
		gargoyleFx.Later("DustFlat", Tune.DUST_FLAT, floor + UP * 0.8, way, size, Tune.DUST_AT)
	end
	local half = radius * 0.7071
	for edge = 0, 3 do
		for step = -1, 1 do
			local along = step * half * 0.62 + random:NextNumber(-0.5, 0.5)
			local offset = if edge == 0
				then Vector3.new(along, 0, half)
				elseif edge == 1 then Vector3.new(along, 0, -half)
				elseif edge == 2 then Vector3.new(half, 0, along)
				else Vector3.new(-half, 0, along)
			gargoyleFx.Later("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP, 1, Tune.CRUMBS_AT)
		end
	end
end

-- A blow on the floor at `floor` reaching `radius`: its burst in beats (the kit's `Slam` at that size), its square
-- ring and its light (amber, or `lightColor`), the floor broken up `crater` studs round it (none at 0: a caller that
-- breaks its own) and `brickCount` of its bricks thrown.
function gargoyleFx.Blow(floor: Vector3, radius: number, crater: number, brickCount: number, lightColor: Color3?)
	local strength = math.clamp(radius / Tune.SLAM_DRAWN, 0.5, 1.6)
	local size = gargoyleFx.Sized(radius / Tune.SLAM_DRAWN)
	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			gargoyleFx.Burst("Slam", stage.Layers, floor, UP, size)
		else
			gargoyleFx.Later("Slam", stage.Layers, floor, UP, size, stage.At)
		end
	end
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share > 0 then
		gargoyleFx.Later("Ring", Tune.RING, floor, UP, share, Tune.RING_AT)
		settle(floor, Tune.RING_DRAWN * share, size)
	end
	gargoyleFx.Flash(floor, strength, lightColor)
	gargoyleFx.After(Tune.FLOOR_AT, function()
		gargoyleFx.Bricks(floor, brickCount)
		if crater > 0 then gargoyleFx.Crater(floor, crater, 1.4) end
	end)
end

-- ================================================================ Shards

-- Template `name` thrown this frame through the laters' line: a crowd of shards can still land or leave on one frame,
-- past the copies one frame can throw of a template (kitLayers' COPIES, 24), where the ones past it drew nothing; the
-- line throws LATER_A_FRAME a frame, so the rest follow on the next.
local function queueBurst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3, size: number)
	if #laters >= Tune.LATER then return end
	laters[#laters + 1] =
		{ Name = name, Counts = counts, At = at, Up = up, Size = size, ThrowAt = 0, Paint = kit.Paint }
end

local function newShardPart(): BasePart
	local made = Instance.new("Part")
	made.Name = "Shard"
	made.Size = Tune.SHARD_SIZE
	made.Color = Tune.SHARD_COLOR
	made.Material = Enum.Material.Slate
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	local template = gargoyleFx.Template("Shard")
	if template and template:IsA("Trail") then
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, 0.38, 0.6), Vector3.new(0, -0.38, 0.6)
		a.Parent, b.Parent = made, made
		local trail = template:Clone()
		trail.Attachment0, trail.Attachment1 = a, b
		trail.Parent = made
		trailOf[made] = trail
	end
	return made
end

local function landShard(index: number, at: Vector3)
	local shard = shards[index]
	shards[index] = shards[#shards]
	shards[#shards] = nil
	local trail = shard.Trail
	if trail then trail.Enabled = false end
	local part = shard.Part
	if part then
		part.Parent = nil
		spareShards[#spareShards + 1] = part
	end
	local way = at - shard.Last
	local onLand = shard.OnLand
	if onLand then onLand(at, if way.Magnitude > 1e-3 then way.Unit else UP) end
end

-- A stone shard leaving `delay` seconds from now from wherever `from` says then, flown to wherever `to` says (asked
-- each frame, so it follows a body; nil keeps its last) in `seconds`, on a low arc, its ribbon behind it; `onLand`
-- called where it lands. Too far from the camera only `onLand` is called, as it would land.
function gargoyleFx.Shard(
	from: () -> Vector3?,
	to: () -> Vector3?,
	delay: number,
	seconds: number,
	onLand: ((at: Vector3, way: Vector3) -> ())?
)
	local start = from()
	if not start then return end
	if (start - gargoyleFx.Eye()).Magnitude > Tune.SHARD_RANGE then
		if not onLand then return end
		local target = to() or start
		fxLater.Add(calls, os.clock() + delay + seconds, function()
			onLand(to() or target, UP)
		end)
		return
	end
	if #shards >= Tune.SHARDS then landShard(1, shards[1].Last) end

	local spin = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1))
	shards[#shards + 1] = {
		Part = nil,
		Trail = nil,
		FromAt = from,
		From = start,
		To = to,
		Last = start,
		Seconds = math.max(seconds, 0.05),
		Age = -delay,
		Spin = if spin.Magnitude > 1e-3 then spin.Unit else UP,
		OnLand = onLand,
	}
end

builtAhead.Add("GargoyleFx", slabs, bricks, function()
	return partsOf("Rubble", rubble), partsOf("Debris", debris)
end)

-- Its turn: it leaves its thrower's chest as it is now, spitting stone along its way.
local function launchShard(shard: TShard)
	local start = shard.FromAt() or shard.From
	shard.From = start
	shard.Last = start
	local way = (shard.To() or start) - start
	local up = if way.Magnitude > 1e-3 then way.Unit else UP
	local part = table.remove(spareShards) or newShardPart()
	part.CFrame = CFrame.lookAt(start, start + up)
	part.Parent = gargoyleFx.Folder()
	shard.Part = part
	local trail = trailOf[part]
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	shard.Trail = trail
	queueBurst("ShardHit", Tune.SHARD_OUT, start, up, Tune.SHARD_OUT_SIZE)
end

local function stepShards(dt: number)
	for index = #shards, 1, -1 do
		local shard = shards[index]
		shard.Age += dt
		if shard.Age < 0 then continue end
		if not shard.Part then launchShard(shard) end
		local target = shard.To() or shard.Last
		local share = math.min(shard.Age / shard.Seconds, 1)
		if share >= 1 then
			landShard(index, target)
			continue
		end
		local at = shard.From:Lerp(target, share) + UP * (Tune.SHARD_ARC * 4 * share * (1 - share))
		local way = at - shard.Last
		local turn = CFrame.fromAxisAngle(shard.Spin, shard.Age * Tune.SHARD_SPIN * 2 * math.pi)
		local part = shard.Part :: BasePart
		part.CFrame = (if way.Magnitude > 1e-3 then CFrame.lookAt(at, at + way) else CFrame.new(at)) * turn
		shard.Last = at
	end
end

-- A shard going into a body or the floor at `at`, flying along `way`.
function gargoyleFx.ShardHit(at: Vector3, way: Vector3)
	queueBurst("ShardHit", Tune.SHARD_HIT, at, way, 1)
end

-- ================================================================ The frame

-- Once a frame, whichever of the kinds calls it first: `timeScale` is the match's.
function gargoyleFx.Step(timeScale: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	local now = os.clock()
	if lastStepAt < 0 then lastStepAt = now end
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
	stepShards((now - lastStepAt) * timeScale)
	thrownPieces.Step(bricks, timeScale)
	for _, light in lights do
		if not light.Light.Enabled then continue end
		local left = 1 - (now - light.From) / light.Seconds
		if left <= 0 then
			light.Light.Enabled = false
		else
			light.Light.Brightness = light.Peak * left * left
			light.Light.Range = Tune.LIGHT_RANGE * (1 + Tune.LIGHT_SPREAD * (1 - left))
		end
	end
	fxLater.Step(calls, now)
	local thrown = 0
	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.ThrowAt then continue end
		if thrown >= Tune.LATER_A_FRAME then break end
		thrown += 1
		laters[index] = laters[#laters]
		laters[#laters] = nil
		local was = kitLayers.SetPaint(kit, due.Paint)
		gargoyleFx.Burst(due.Name, due.Counts, due.At, due.Up, due.Size)
		kit.Paint = was
	end
	kitLayers.EndFrame(kit)
	lastStepAt = now
end

return gargoyleFx
