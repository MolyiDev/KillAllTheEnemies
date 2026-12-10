-- What the Witch's abilities draw with (potionFx, cauldronFx and rideFx over this): their kit's bursts, a blow on the
-- floor in the house look (a square ring, the floor broken up and its bricks thrown, a light), what rides a part, a
-- heart that pops over a healed body, and the class's models (the Healing Potion, the Cauldron, the Broom) cloned with
-- their pixel art drawn crisp. The look is on templates at ReplicatedStorage.Effects.WitchFx, a place instance, not
-- Rojo, made by Assets/effects/witch; the models are ReplicatedStorage.Models.Witch (Assets/models/Abilities/Witch).
-- A template or a model the place lacks is skipped, so this ships before either is in it.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.brokenFloor)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local fxLater = require(script.Parent.fxLater)
local kitLayers = require(script.Parent.kitLayers)
local thrownPieces = require(script.Parent.thrownPieces)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local witchFx = {}

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "WitchFx"
local UP = Vector3.yAxis

-- The kit's colours its lights take (make_witch_effects_rbxmx.py's): the potion's rose, the campfire's flame.
witchFx.ROSE = Color3.fromRGB(255, 84, 108)
witchFx.FLAME = Color3.fromRGB(255, 150, 60)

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
				DarkSlit = NumberRange.new(1, 2),
				Rays = NumberRange.new(12, 15),
			},
		},
		{
			At = 0.05,
			Layers = {
				Afterglow = NumberRange.new(1, 1),
				Streaks = NumberRange.new(14, 20),
				Brew = NumberRange.new(16, 22),
				BrewShade = NumberRange.new(6, 8),
				Molten = NumberRange.new(6, 8),
			},
		},
		{
			At = 0.07,
			Layers = {
				Shell = NumberRange.new(12, 16),
				ShellShade = NumberRange.new(5, 7),
				Chips = NumberRange.new(18, 26),
				Pops = NumberRange.new(5, 7),
			},
		},
		{
			At = 0.1,
			Layers = {
				Glints = NumberRange.new(14, 18),
				Puffs = NumberRange.new(8, 11),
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
	-- A heal's heart: the potion's mark (make_healingpotion.py's HEART, seven by six) drawn in squares over the head,
	-- HEART_PIXEL studs a square at a size of 1, HEART_UP over the head; it pops in past its size over HEART_POP,
	-- rises HEART_RISE and is gone in HEART_SECONDS. HEARTS at once at the most; none over HEART_REACH from the eye.
	HEART_PIXEL = 0.24,
	HEART_UP = 2.4,
	HEART_POP = 0.16,
	HEART_RISE = 2.2,
	HEART_SECONDS = 0.95,
	-- What a healed structure's burst throws lives this long before its box goes.
	MEND_LINGER = 1.6,
	HEARTS = 16,
	HEART_REACH = 160,
})

-- The potion's heart, seven by six: 2 its outline (wine), 1 its body (rose), 3 its glint (white).
local HEART_ROWS = table.freeze({
	"0220220",
	"2112112",
	"2311112",
	"0211120",
	"0021200",
	"0002000",
})
local HEART_COLORS = table.freeze({
	Color3.fromRGB(255, 84, 108),
	Color3.fromRGB(120, 10, 40),
	Color3.fromRGB(255, 246, 240),
})

-- A box of emitters riding a part: the emitters by name, and what each is owed (a rate over frames of any length).
-- (`Weld` is nil for a box that stands by itself: Stand.)
export type TRider = { Box: BasePart, Weld: Weld?, Emitters: { [string]: ParticleEmitter }, Owed: { [string]: number } }

type TLater =
	{ Name: string, Counts: { [string]: NumberRange }, At: Vector3, Up: Vector3, Size: number, ThrowAt: number }
type TLight = { Holder: Attachment, Light: PointLight, From: number, Peak: number, Seconds: number }
-- A heart over a body: the gui, the part it rides, when it popped and how big it is.
type THeart = { Gui: BillboardGui, Host: BasePart, From: number, Size: number }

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
local slabs = brokenFloor.NewPool("WitchSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("WitchBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local floorParams: RaycastParams? = nil
local rubble: { BasePart } = {}
local debris: { BasePart } = {}
local laters: { TLater } = {}
local calls: fxLater.TCalls = {}
local lights: { TLight } = {}
local hearts: { THeart } = {}
local spareHearts: { BillboardGui } = {}
local pixelated: { [Instance]: true } = setmetatable({}, { __mode = "k" }) :: any
local partsFolder: Folder? = nil
local steppedAt = -1
local random = Random.new()
-- Where it draws: the world its parts are in, the camera its distances are measured from, and a flat floor at a height
-- in its colour instead of the arena's (nil: the Workspace's own).
local drawnIn = {
	Root = Workspace :: WorldRoot,
	Camera = nil :: Camera?,
	Floor = nil :: number?,
	FloorColor = Tune.FLOOR_COLOR,
}

local function eye(): Vector3
	return (drawnIn.Camera or Workspace.CurrentCamera).CFrame.Position
end

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

-- What the slabs, the bricks and Floor stand on; nil is Workspace.Arena. The lobby's range names its own hall.
function witchFx.SetFloorParams(params: RaycastParams?)
	floorParams = params
	slabs.Params = params
	bricks.FloorParams = params
end

-- Draws in `root` from now on (a copy of this module required for a show's viewport, with potionFx, cauldronFx and
-- rideFx over it: its WorldModel), its distances measured from `camera`, standing on a flat floor at `floor` in
-- `floorColor`: no light or heart is made there (a viewport draws neither) and its bricks land silent. Never called on
-- the game's own copy.
function witchFx.SetWorld(root: WorldRoot, camera: Camera, floor: number, floorColor: Color3)
	drawnIn.Root, drawnIn.Camera, drawnIn.Floor, drawnIn.FloorColor = root, camera, floor, floorColor
	slabs.Parts.Parent = root
	slabs.FlatFloor = floor
	bricks.Parts.Parent = root
	bricks.FlatFloor = floor
	bricks.Landed = nil
end

-- Where the camera its distances are measured from is (the Workspace's, or SetWorld's).
function witchFx.Eye(): Vector3
	return eye()
end

-- The world its parts are in (the Workspace, or SetWorld's).
function witchFx.Root(): WorldRoot
	return drawnIn.Root
end

-- The kit's template `name`, or nil while the place lacks it.
function witchFx.Template(name: string): Instance?
	local folder = templates()
	return if folder then folder:FindFirstChild(name) else nil
end

-- Where this kit's own parts live: outside Workspace.Arena (nothing aims at or lands on them) and outside every
-- character (nothing that copies or cuts up a body finds them).
function witchFx.Folder(): Folder
	local found = partsFolder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "WitchFx"
	made.Parent = drawnIn.Root
	partsFolder = made
	return made
end

-- The one of SIZES nearest `size`.
function witchFx.Sized(size: number): number
	local best, bestOff = 1, math.huge
	for _, candidate in Tune.SIZES do
		local off = math.abs(candidate - size)
		if off < bestOff then
			best, bestOff = candidate, off
		end
	end
	return best
end

-- Throws template `name` at `at` (+Y along `up`), each layer as many as `counts` says, grown to `size` (one of SIZES).
function witchFx.Burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	if not witchFx.Template(name) then return end
	local layers: TLayers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- Template `name` thrown `delay` seconds from now at `at` (+Y along `up`), grown to `size`. Skipped past LATER or far
-- from the camera.
function witchFx.Later(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	delay: number
)
	if #laters >= Tune.LATER then return end
	if (at - eye()).Magnitude > Tune.LATER_RANGE then return end
	laters[#laters + 1] = { Name = name, Counts = counts, At = at, Up = up, Size = size, ThrowAt = os.clock() + delay }
end

-- `run` called `delay` seconds from now (os.clock), from the frame's Step.
function witchFx.After(delay: number, run: () -> ())
	fxLater.Add(calls, os.clock() + delay, run)
end

-- The floor under `at` and its colour, or `at` and a plain floor's over none.
function witchFx.Floor(at: Vector3): (Vector3, Color3)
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
	local found = witchFx.Template(name)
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
function witchFx.Crater(at: Vector3, radius: number, hold: number)
	local chunks = partsOf("Rubble", rubble)
	if #chunks == 0 then return end
	if (at - eye()).Magnitude > Tune.SLAB_RANGE then return end
	local floor, color = witchFx.Floor(at)
	brokenFloor.Crater(slabs, chunks, floor, color, radius, hold, {})
end

-- `count` of the floor's bricks thrown out of `at` (on the floor), all round it.
function witchFx.Bricks(at: Vector3, count: number)
	local thrown = partsOf("Debris", debris)
	if #thrown == 0 then return end
	local _, color = witchFx.Floor(at)
	local distance = (at - eye()).Magnitude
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
	holder.Name = "WitchLight"
	holder.Parent = Workspace.Terrain
	local made = Instance.new("PointLight")
	made.Shadows = false
	made.Parent = holder
	local light: TLight = { Holder = holder, Light = made, From = 0, Peak = 0, Seconds = Tune.LIGHT_SECONDS }
	lights[#lights + 1] = light
	return light
end

-- A light at `at` in `color` (rose when nil) for `seconds` (LIGHT_SECONDS when nil), `strength` of a full blow's.
function witchFx.Flash(at: Vector3, strength: number, color: Color3?, seconds: number?)
	if drawnIn.Root ~= Workspace then return end
	if (at - eye()).Magnitude > Tune.LIGHT_REACH then return end
	local now = os.clock()
	local light = takeLight()
	light.Holder.WorldPosition = at + UP * Tune.LIGHT_UP
	light.Light.Color = color or witchFx.ROSE
	light.Light.Range = Tune.LIGHT_RANGE
	light.Light.Brightness = Tune.LIGHT_BRIGHTNESS * strength
	light.Light.Enabled = true
	light.From, light.Peak, light.Seconds = now, Tune.LIGHT_BRIGHTNESS * strength, seconds or Tune.LIGHT_SECONDS
end

-- A shockwave on the floor from `at` out to `radius`: the kit's square ring, its pool and its echo, `delay` from now.
function witchFx.Shock(at: Vector3, radius: number, delay: number?)
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share <= 0 then return end
	if delay and delay > 0 then
		witchFx.Later("Ring", Tune.RING, at, UP, share, delay)
	else
		witchFx.Burst("Ring", Tune.RING, at, UP, share)
	end
end

-- The blow's dust thrown flat along the floor all round it, and its ring ending as pixels on its square's edge.
local function settle(floor: Vector3, radius: number, size: number)
	for index = 1, Tune.DUST_PUFFS do
		local angle = (index + random:NextNumber()) / Tune.DUST_PUFFS * 2 * math.pi
		local way = Vector3.new(math.cos(angle), 0.05, math.sin(angle))
		witchFx.Later("DustFlat", Tune.DUST_FLAT, floor + UP * 0.8, way, size, Tune.DUST_AT)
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
			witchFx.Later("RingCrumbs", Tune.RING_CRUMBS, floor + offset + UP * 0.3, UP, 1, Tune.CRUMBS_AT)
		end
	end
end

-- A blow on the floor at `floor` reaching `radius`: its burst in beats (the kit's `Slam` at that size), its square
-- ring and its light, the floor broken up `crater` studs round it and `brickCount` of its bricks thrown.
function witchFx.Blow(floor: Vector3, radius: number, crater: number, brickCount: number)
	local strength = math.clamp(radius / Tune.SLAM_DRAWN, 0.5, 1.6)
	local size = witchFx.Sized(radius / Tune.SLAM_DRAWN)
	for _, stage in Tune.SLAM_STAGES do
		if stage.At == 0 then
			witchFx.Burst("Slam", stage.Layers, floor, UP, size)
		else
			witchFx.Later("Slam", stage.Layers, floor, UP, size, stage.At)
		end
	end
	local share = math.floor(radius / Tune.RING_DRAWN * Tune.RING_STEPS) / Tune.RING_STEPS
	if share > 0 then
		witchFx.Later("Ring", Tune.RING, floor, UP, share, Tune.RING_AT)
		settle(floor, Tune.RING_DRAWN * share, size)
	end
	witchFx.Flash(floor, strength)
	witchFx.After(Tune.FLOOR_AT, function()
		witchFx.Bricks(floor, brickCount)
		witchFx.Crater(floor, crater, 1.4)
	end)
end

-- ================================================================ What rides a part

local function box(name: string, size: Vector3): BasePart
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.Transparency = 1
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.Massless = true
	return made
end

local function fill(template: Instance, into: BasePart): { [string]: ParticleEmitter }
	local emitters = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = into
		emitters[copy.Name] = copy
	end
	return emitters
end

-- Template `name`'s emitters in an unseen box `size` big riding `host` at `offset` (in the host's space), or nil
-- while the place lacks the template. Fed by Feed or thrown by Throw, let go by Unride.
function witchFx.Ride(name: string, host: BasePart, size: Vector3, offset: CFrame): TRider?
	local template = witchFx.Template(name)
	if not template then return nil end
	local made = box(name, size)
	local emitters = fill(template, made)
	made.CFrame = host.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = host
	weld.Part1 = made
	weld.C0 = offset
	weld.Parent = made
	made.Parent = witchFx.Folder()
	local rider: TRider = { Box = made, Weld = weld, Emitters = emitters, Owed = {} }
	return rider
end

-- Template `name`'s emitters in an unseen box `size` big standing at `at` by itself (a point of a ring on the floor),
-- moved by whoever made it. nil while the place lacks the template.
function witchFx.Stand(name: string, size: Vector3, at: CFrame): TRider?
	local template = witchFx.Template(name)
	if not template then return nil end
	local made = box(name, size)
	made.Anchored = true
	made.CFrame = at
	local emitters = fill(template, made)
	made.Parent = witchFx.Folder()
	local rider: TRider = { Box = made, Weld = nil, Emitters = emitters, Owed = {} }
	return rider
end

-- `rate` particles a second of the rider's `layer` over a frame of `dt` seconds, whatever the frame's length.
function witchFx.Feed(rider: TRider, layer: string, rate: number, dt: number)
	local emitter = rider.Emitters[layer]
	if not emitter then return end
	local owed = (rider.Owed[layer] or 0) + rate * dt
	local count = math.floor(owed)
	rider.Owed[layer] = owed - count
	if count <= 0 then return end
	fxBudget.Emit(emitter, count, rider.Box.Position)
end

-- Each of the rider's layers thrown once, as many as `counts` says.
function witchFx.Throw(rider: TRider, counts: { [string]: NumberRange })
	local at = rider.Box.Position
	for layer, range in counts do
		local emitter = rider.Emitters[layer]
		if emitter then fxBudget.Emit(emitter, roll(range), at) end
	end
end

-- Lets a rider go: what it has thrown lives out its life, then it is gone.
function witchFx.Unride(rider: TRider, linger: number)
	task.delay(linger, rider.Box.Destroy, rider.Box)
end

-- Template `name` thrown once on a body (its layers locked to it), riding `host` at `offset`: a heal landing.
function witchFx.OnBody(name: string, host: BasePart, offset: CFrame, counts: { [string]: NumberRange }, linger: number)
	local rider = witchFx.Ride(name, host, Vector3.new(1, 1, 1), offset)
	if not rider then return end
	witchFx.Throw(rider, counts)
	witchFx.Unride(rider, linger)
end

-- A copy of the kit's Trail `name` between `from` and `to` in `host`'s space, dark until its Enabled is set; nil while
-- the place lacks it. It goes with its host.
function witchFx.Ribbon(name: string, host: BasePart, from: Vector3, to: Vector3): Trail?
	local template = witchFx.Template(name)
	if not template or not template:IsA("Trail") then return nil end
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position, b.Position = from, to
	a.Parent, b.Parent = host, host
	local trail = template:Clone()
	trail.Attachment0, trail.Attachment1 = a, b
	trail.Enabled = false
	trail.Parent = a
	return trail
end

-- ================================================================ A heart over a healed body

local function newHeart(): BillboardGui
	local gui = Instance.new("BillboardGui")
	gui.Name = "WitchHeart"
	gui.AlwaysOnTop = false
	gui.LightInfluence = 0
	gui.ResetOnSpawn = false
	gui.ClipsDescendants = false
	for row, line in HEART_ROWS do
		for column = 1, #line do
			local index = tonumber(string.sub(line, column, column)) or 0
			if index == 0 then continue end
			local pixel = Instance.new("Frame")
			pixel.BorderSizePixel = 0
			pixel.BackgroundColor3 = HEART_COLORS[index]
			pixel.Size = UDim2.fromScale(1 / 7, 1 / 6)
			pixel.Position = UDim2.fromScale((column - 1) / 7, (row - 1) / 6)
			pixel.Parent = gui
		end
	end
	return gui
end

-- The potion's heart popping over `host` (a body's head or root), `size` times its own: in past its size, rising and
-- gone. Drawn in squares, so it is the mark from any side.
function witchFx.Heart(host: BasePart, size: number)
	if drawnIn.Root ~= Workspace then return end
	if (host.Position - eye()).Magnitude > Tune.HEART_REACH then return end
	if #hearts >= Tune.HEARTS then
		local oldest = table.remove(hearts, 1) :: THeart
		oldest.Gui.Enabled = false
		spareHearts[#spareHearts + 1] = oldest.Gui
	end
	local gui = table.remove(spareHearts) or newHeart()
	gui.Adornee = host
	gui.Enabled = true
	gui.Parent = witchFx.Folder()
	hearts[#hearts + 1] = { Gui = gui, Host = host, From = os.clock(), Size = size }
end

local function stepHearts(now: number)
	for index = #hearts, 1, -1 do
		local heart = hearts[index]
		local age = now - heart.From
		if age >= Tune.HEART_SECONDS or not heart.Host.Parent then
			table.remove(hearts, index)
			heart.Gui.Enabled = false
			spareHearts[#spareHearts + 1] = heart.Gui
			continue
		end
		-- In past its size and back (a pop), then held, then shrinking away as it rises.
		local pop = math.clamp(age / Tune.HEART_POP, 0, 1)
		local swell = if pop < 1 then 1.35 * math.sin(pop * math.pi * 0.5) else 1
		if pop >= 1 then
			local back = math.clamp((age - Tune.HEART_POP) / 0.12, 0, 1)
			swell = 1.35 - 0.35 * back
		end
		local share = age / Tune.HEART_SECONDS
		local fade = if share > 0.7 then 1 - (share - 0.7) / 0.3 else 1
		local studs = Tune.HEART_PIXEL * 7 * heart.Size * swell * fade
		heart.Gui.Size = UDim2.fromScale(studs, studs * 6 / 7)
		heart.Gui.StudsOffsetWorldSpace =
			Vector3.new(0, Tune.HEART_UP + Tune.HEART_RISE * (1 - (1 - share) * (1 - share)), 0)
	end
end

-- ================================================================ A healed structure

-- A structure healed (a defense, a statue) whose top is `top`: template `name` thrown once on the floor under it, as
-- many as `counts` says, and the potion's heart `heart` times its size popping over it (none for nil).
function witchFx.Mend(name: string, counts: { [string]: NumberRange }, top: Vector3, heart: number?)
	local floor = witchFx.Floor(top)
	local rider = witchFx.Stand(name, Vector3.one, CFrame.new(floor))
	if rider then
		witchFx.Throw(rider, counts)
		witchFx.Unride(rider, Tune.MEND_LINGER)
	end
	if not heart then return end
	local host = box("WitchMendHeart", Vector3.one)
	host.Anchored = true
	host.CFrame = CFrame.new(top)
	host.Parent = witchFx.Folder()
	witchFx.Heart(host, heart)
	task.delay(Tune.HEART_SECONDS + 0.1, host.Destroy, host)
end

-- ================================================================ The models

-- A copy of the class's model `name` (a child of ReplicatedStorage.Models.Witch), its pixel art drawn crisp, its
-- parts scenery; nil while the place lacks it. Not parented: the caller places it first.
function witchFx.Model(name: string): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local witch = if models then models:FindFirstChild("Witch") else nil
	local source = if witch then witch:FindFirstChild(name) else nil
	if not source or not source:IsA("Model") then return nil end
	-- Switched once on the model every copy is cloned from.
	if not pixelated[source] then
		pixelated[source] = true
		for _, descendant in source:GetDescendants() do
			if descendant:IsA("SurfaceAppearance") then descendant.ResampleMode = Enum.ResamplerMode.Pixelated end
		end
	end
	local model = source:Clone()
	for _, descendant in model:GetDescendants() do
		if not descendant:IsA("BasePart") then continue end
		descendant.Anchored = true
		descendant.CanCollide = false
		descendant.CanQuery = false
		descendant.CanTouch = false
		descendant.CastShadow = false
	end
	return model
end

-- The part `name` of `model`, or nil.
function witchFx.Piece(model: Model, name: string): BasePart?
	local found = model:FindFirstChild(name)
	return if found and found:IsA("BasePart") then found else nil
end

-- The attachment `name` on `part`, in the part's own space, or nil.
function witchFx.Point(part: BasePart?, name: string): CFrame?
	local found = if part then part:FindFirstChild(name) else nil
	return if found and found:IsA("Attachment") then found.CFrame else nil
end

-- ================================================================ The frame

-- Once a frame, whichever of the kinds calls it first: `timeScale` is the match's.
function witchFx.Step(timeScale: number)
	local frame = time()
	if frame == steppedAt then return end
	steppedAt = frame

	local now = os.clock()
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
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
	stepHearts(now)
	fxLater.Step(calls, now)
	local thrown = 0
	for index = #laters, 1, -1 do
		local due = laters[index]
		if now < due.ThrowAt then continue end
		if thrown >= Tune.LATER_A_FRAME then break end
		thrown += 1
		laters[index] = laters[#laters]
		laters[#laters] = nil
		witchFx.Burst(due.Name, due.Counts, due.At, due.Up, due.Size)
	end
	kitLayers.EndFrame(kit)
end

return witchFx
