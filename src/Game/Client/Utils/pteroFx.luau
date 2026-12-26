-- What the Pterodactyl throws, breaks and leaves (its kind in CreaturesController times it): the wind and the green streak
-- of its fall, the floor broken round its pick and cracking further with each tug, its beats pressing the sand out, its
-- deaths. Up to 45 fly and about ten fall at once, so what runs is pooled and capped, what is solid has its own small
-- pools, and the rest is bursts through fxBudget. What it shares with the Long Neck is dinoFx's. Stepped by its kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local motorParts = require(script.Parent.Parent.Parent.GlobalClient.Utils.motorParts)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local pteroFx = {}

local C = dinoFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local CRACK_DARK = Color3.fromRGB(40, 24, 14)

local Tune = table.freeze({
	-- Each burst layer is taken from these many copies in turn: two landing in one frame both draw.
	COPIES = 4,
	-- Falls wearing their streak and wind at once; past it one falls without.
	MAX_FALLS = 10,
	FADE_SECONDS = 0.6,
	-- Its body falls behind its pick and would hide a narrow streak: a wide faint one shows round it, a bright one past it.
	SHEATH_WIDTH = 3.4,
	STREAK_WIDTH = 1.5,
	TIP_WIDTH = 0.34,
	-- Slabs standing, rocks in the air or lying, and cracked floors, for all of them.
	MAX_SLABS = 72,
	MAX_ROCKS = 44,
	CLODS = table.freeze({ Vector3.new(0.6, 0.5, 0.6), Vector3.new(0.9, 0.7, 0.8), Vector3.new(0.9, 0.7, 0.8) }),
	MAX_BREAKS = 10,
	SOLID_SEEN = 95,
	-- A cracked floor: this many cracks out of the point, each longer by a piece at every tug.
	CRACKS = 6,
	CRACK_LIFT = 0.05,
	CRACK_TURN = 30,
	CRACK_SHADE = 0.34,
	CRACK_SHUTS = 0.45,
	-- A crack is born in the pick's light and cools to the floor's dark in this long, in this many steps.
	CRACK_COOLS = 0.3,
	CRACK_STEPS = 5,
	-- The slabs stand on this ring round the point, one more past it a tug.
	SLAB_RING = 2.1,
	FLOOR_SEARCH = 34,
	-- A beat's ring of sand: copies of it, its ways out and how far from the middle they start.
	PRESSES = 3,
	PRESS_WAYS = 12,
	PRESS_FROM = 1.6,
})

type TRibbon = { Top: Attachment, Bottom: Attachment, Trail: Trail, Half: number }
type TFall = {
	Pick: Attachment,
	Streaks: { TRibbon },
	Glow: ParticleEmitter,
	Shed: ParticleEmitter,
	Gather: ParticleEmitter,
	-- An emitter fills a part's volume and only a part's: what gathers is born on a ball, the wind in a slab.
	Ball: Part,
	Wind: ParticleEmitter,
	Slab: Part,
	Tips: { TRibbon },
	Heat: number,
	FreeAt: number,
}
type TCrack = { Mover: motorParts.TMover, BornAt: number, Cooled: number }
type TBreak = {
	Floor: CFrame,
	Color: Color3,
	-- What its cracks cool to, and until when any of them still does.
	Dark: Color3,
	HotUntil: number,
	-- Each crack's end and which way it runs on.
	Ends: { Vector3 },
	Ways: { number },
	Pieces: { TCrack },
	Grown: number,
	Turn: number,
	ShutAt: number,
	Written: number,
}

export type TPteroFall = TFall
export type TPteroBreak = TBreak

local spareFalls: { TFall } = {}
local fading: { TFall } = {}
local fallsMade = 0
local breaks: { TBreak } = {}
local slabs: brokenFloor.TPool? = nil
local rocks: thrownPieces.TPool? = nil
local cracks: motorParts.TPool = motorParts.NewPool("PteroCracks", Tune.MAX_BREAKS * 22)
local crackTemplates: { BasePart } = {}
local clods: { BasePart } = {}
local presses: { { Host: Part, Ways: { ParticleEmitter } } } = {}
local pressTurn = 0
local clock = 0
local random = Random.new()

-- ============================== Bursts

local throw = dinoFx.NewThrower("PteroBursts", Tune.COPIES, function(layer)
	-- The landing's first frame: its white-hot heart and very long bars, gone in three.
	layer("Heart", SPRITES.BLOCK, function(it)
		it.Lifetime = NumberRange.new(0.09, 0.12)
		it.Speed = NumberRange.new(0)
		it.Size = numbers({ 0, 6.5, 0.4, 3.6, 1, 0.4 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN_HOT, C.GREEN)
		it.LightEmission = 0.7
		it.Brightness = 1.8
		it.ZOffset = 1.5
	end)
	layer("Spears", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(82, 82)
		it.Orientation = Enum.ParticleOrientation.VelocityParallel
		it.Squash = numbers({ 0, -3.6, 1, -2 })
		it.Lifetime = NumberRange.new(0.12, 0.2)
		it.Speed = NumberRange.new(70, 115)
		it.Drag = 5
		it.Size = numbers({ 0, 1.25, 1, 0.4 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		it.LightEmission = 0.8
		it.Brightness = 2
	end)
	-- Green pixels that jump out and hang, a third of them in its dark, unlit.
	layer("Shell", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(78, 78)
		it.Lifetime = NumberRange.new(0.4, 0.75)
		it.Speed = NumberRange.new(26, 52)
		it.Drag = 7
		it.Acceleration = Vector3.new(0, 3, 0)
		it.Size = numbers({ 0, 0.7, 0.2, 1.25, 0.7, 0.9, 1, 0 })
		it.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0.4
		it.Brightness = 1.5
	end)
	layer("Shade", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(78, 78)
		it.Lifetime = NumberRange.new(0.45, 0.8)
		it.Speed = NumberRange.new(24, 46)
		it.Drag = 7
		it.Size = numbers({ 0, 0.7, 0.2, 1.1, 0.7, 0.85, 1, 0 })
		it.Color = ramp(C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0
	end)
	-- The floor blown up out of the hole, in clods, and the sand that stands after.
	layer("Column", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(24, 24)
		it.Lifetime = NumberRange.new(0.55, 1)
		it.Speed = NumberRange.new(20, 50)
		it.Acceleration = Vector3.new(0, -74, 0)
		it.Size = numbers({ 0, 0.95, 0.7, 0.75, 1, 0.4 })
		it.Color = ramp(C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	layer("Plume", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(34, 34)
		it.Lifetime = NumberRange.new(0.7, 1.3)
		it.Speed = NumberRange.new(9, 26)
		it.Drag = 4.5
		it.Acceleration = Vector3.new(0, -3, 0)
		it.Size = numbers({ 0, 1.6, 0.25, 3.4, 1, 4.6 })
		it.Transparency = numbers({ 0, 0.3, 0.4, 0.62, 1, 1 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- Low and out of a wing's slap or a skid, along its way.
	layer("Sweep", SPRITES.PUFF, function(it)
		it.SpreadAngle = Vector2.new(34, 26)
		it.Lifetime = NumberRange.new(0.4, 0.75)
		it.Speed = NumberRange.new(12, 26)
		it.Drag = 5
		it.Acceleration = Vector3.new(0, 2, 0)
		it.Size = numbers({ 0, 0.8, 0.3, 2, 1, 2.8 })
		it.Transparency = numbers({ 0, 0.15, 0.5, 0.45, 1, 1 })
		it.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	layer("Grit", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(38, 38)
		it.Lifetime = NumberRange.new(0.35, 0.65)
		it.Speed = NumberRange.new(11, 24)
		it.Acceleration = Vector3.new(0, -62, 0)
		it.Size = numbers({ 0, 0.5, 1, 0.3 })
		it.Color = ramp(C.SAND, C.SAND_DEEP)
		it.LightEmission = 0
	end)
	-- Its light seeping up out of the cracks.
	layer("Seep", SPRITES.BLOCK, function(it)
		it.SpreadAngle = Vector2.new(24, 24)
		it.Lifetime = NumberRange.new(0.4, 0.75)
		it.Speed = NumberRange.new(4, 10)
		it.Drag = 2
		it.Acceleration = Vector3.new(0, 5, 0)
		it.Size = numbers({ 0, 0.6, 0.3, 0.55, 1, 0 })
		it.Color = ramp(C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		it.LightEmission = 0.2
		it.Brightness = 1.6
	end)
end)

-- ============================== The floor

-- The floor under `at`, from as high as it flies: where, its normal and its colour.
function pteroFx.FloorUnder(at: Vector3): (Vector3?, Vector3, Color3)
	local result = sightCast(at + UP * 3, UP * -Tune.FLOOR_SEARCH)
	if not result then return nil, UP, C.SAND end
	return result.Position, result.Normal, result.Instance.Color
end

local function slabPool(): brokenFloor.TPool
	local pool = slabs or brokenFloor.NewPool("PteroSlabs", Tune.MAX_SLABS)
	slabs = pool
	return pool
end

-- A slab of `floor` `out` studs from its middle at `angle`, leaning back off it; `size` 1 to 4.
local function heave(
	floor: CFrame,
	color: Color3,
	angle: number,
	out: number,
	size: number,
	hold: number,
	delay: number
)
	local pool = slabPool()
	if #pool.Slabs >= pool.Limit then return end
	local around = floor:VectorToWorldSpace(Vector3.new(math.sin(angle), 0, math.cos(angle)))
	local middle = floor.Position
	local spot = middle + around * out
	brokenFloor.Push(pool, creatureFx.Rubble()[size], color, spot, middle + UP * out * 0.75, delay, hold)
end

local function rockPool(): thrownPieces.TPool
	local pool = rocks or thrownPieces.NewPool("PteroRocks", Tune.MAX_ROCKS)
	rocks = pool
	if #clods == 0 then clods = dinoFx.Chunks("Clod", Tune.CLODS) end
	return pool
end

local function throwRocks(at: Vector3, color: Color3, count: number, out: number, up: number, way: Vector3?)
	local pool = rockPool()
	dinoFx.ThrowRocks(pool, clods, at, color, { Count = count, Reach = 0.8, Lift = 0.9, Out = out, Up = up, Way = way })
end

local function crackTemplate(index: number): BasePart
	if #crackTemplates == 0 then
		for i, size in
			{
				Vector3.new(0.62, 0.05, 1.7),
				Vector3.new(0.46, 0.05, 1.5),
				Vector3.new(0.34, 0.05, 1.3),
				Vector3.new(0.22, 0.05, 1.1),
			}
		do
			local part = Instance.new("Part")
			part.Name = `Crack{i}`
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.CastShadow = false
			part.Material = Enum.Material.SmoothPlastic
			part.TopSurface = Enum.SurfaceType.Smooth
			part.BottomSurface = Enum.SurfaceType.Smooth
			part.Size = size
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Brick
			mesh.Parent = part
			crackTemplates[i] = part
		end
	end
	return crackTemplates[math.min(index, #crackTemplates)]
end

-- Every crack of `broken` (every other one with `isHalf`) runs on by a piece, turned off its way.
local function crackOn(broken: TBreak, isHalf: boolean?)
	broken.Grown += 1
	broken.HotUntil = clock + Tune.CRACK_COOLS
	local grown = broken.Grown
	for i, from in broken.Ends do
		if isHalf and (i + grown) % 2 == 0 then continue end
		local template = crackTemplate(grown)
		local mover = motorParts.Take(cracks, template)
		if not mover then return end
		mover.Part.Color = C.GREEN_HOT
		if mover.Mesh then mover.Mesh.Scale = Vector3.one end
		-- Turned one way and then the other: a crack, never a curve.
		local side = if (i + grown) % 2 == 0 then 1 else -1
		local yaw = broken.Ways[i] + math.rad(Tune.CRACK_TURN) * side * random:NextNumber(0.5, 1.1)
		local long = template.Size.Z
		local way = Vector3.new(math.sin(yaw), 0, math.cos(yaw))
		local spot = from + way * long * 0.5
		mover.Joint.Transform = broken.Floor * CFrame.new(spot) * CFrame.Angles(0, yaw, 0)
		broken.Ends[i] = from + way * long * 0.93
		table.insert(broken.Pieces, { Mover = mover, BornAt = clock, Cooled = 0 })
	end
end

-- ============================== The fall

local function newRibbon(name: string, width: number, seconds: number): TRibbon
	local top, bottom = creatureFx.NewHost(name), creatureFx.NewHost(name)
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.FaceCamera = true
	trail.LightInfluence = 0
	trail.MinLength = 0.05
	trail.Lifetime = seconds
	trail.Enabled = false
	trail.Parent = Workspace.Terrain
	return { Top = top, Bottom = bottom, Trail = trail, Half = width / 2 }
end

local function newFall(): TFall
	local pick = creatureFx.NewHost("PteroPick")
	local sheath = newRibbon("PteroSheath", Tune.SHEATH_WIDTH, 0.4)
	sheath.Trail.LightEmission = 0.18
	sheath.Trail.Color = ramp(C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	sheath.Trail.WidthScale = numbers({ 0, 0.35, 0.18, 1, 0.6, 0.7, 1, 0.1 })
	sheath.Trail.Transparency = numbers({ 0, 0.35, 0.6, 0.5, 1, 1 })
	-- As long as the fall itself: as it lands one line stands from where it tipped over to the floor.
	local streak = newRibbon("PteroStreak", Tune.STREAK_WIDTH, 0.6)
	streak.Trail.LightEmission = 0.18
	streak.Trail.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	streak.Trail.WidthScale = numbers({ 0, 0.6, 0.2, 1, 0.7, 0.75, 1, 0 })
	streak.Trail.Transparency = numbers({ 0, 0, 0.75, 0.1, 1, 1 })

	local glow = creatureFx.NewEmitter("PickGlow", SPRITES.SOFT, pick)
	glow.LockedToPart = true
	glow.Rate = 24
	glow.Lifetime = NumberRange.new(0.1, 0.13)
	glow.Speed = NumberRange.new(0)
	glow.Transparency = numbers({ 0, 0.45, 1, 0.85 })
	glow.Color = ramp(C.GREEN, C.GREEN_DEEP)
	glow.LightEmission = 0.8
	glow.ZOffset = 0.4

	-- Light drawn into the pick as it is hauled back.
	local ball = dinoFx.HiddenPart("PteroGather", Vector3.one * 5)
	ball.Parent = Workspace.Terrain
	local gather = creatureFx.NewEmitter("PickGather", SPRITES.BLOCK, ball)
	gather.LockedToPart = true
	gather.Shape = Enum.ParticleEmitterShape.Sphere
	gather.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gather.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gather.SpreadAngle = Vector2.zero
	gather.Rate = 44
	gather.Lifetime = NumberRange.new(0.2, 0.24)
	gather.Speed = NumberRange.new(10, 12)
	gather.Size = numbers({ 0, 0, 0.3, 0.75, 1, 0.35 })
	gather.Color = ramp(C.GREEN_DEEP, C.GREEN, C.GREEN_HOT)
	gather.LightEmission = 0.4
	gather.Brightness = 1.4

	-- Pixels the streak sheds, left hanging where it fell.
	local shed = creatureFx.NewEmitter("PickShed", SPRITES.BLOCK, pick)
	shed.Rate = 46
	shed.Lifetime = NumberRange.new(0.4, 0.7)
	shed.Speed = NumberRange.new(3, 9)
	shed.Drag = 4
	shed.Size = numbers({ 0, 0.75, 0.6, 0.6, 1, 0 })
	shed.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	shed.LightEmission = 0.4
	shed.Brightness = 1.4

	-- The air it falls through, streaming off it back along its way.
	local slab = dinoFx.HiddenPart("PteroWind", Vector3.new(6, 0.4, 6))
	slab.Parent = Workspace.Terrain
	local wind = creatureFx.NewEmitter("Wind", SPRITES.BLOCK, slab)
	wind.EmissionDirection = Enum.NormalId.Top
	wind.SpreadAngle = Vector2.new(4, 4)
	wind.Orientation = Enum.ParticleOrientation.VelocityParallel
	wind.Rate = 48
	wind.Lifetime = NumberRange.new(0.18, 0.28)
	wind.Speed = NumberRange.new(16, 30)
	wind.Squash = numbers({ 0, -3.2, 1, -3.8 })
	wind.Size = numbers({ 0, 0.6, 0.5, 0.8, 1, 0.1 })
	wind.Transparency = numbers({ 0, 0.2, 0.7, 0.35, 1, 1 })
	wind.Color = ramp(Color3.fromRGB(255, 252, 240), C.SAND_PALE)
	wind.LightEmission = 0.4

	local tips = table.create(2)
	for i = 1, 2 do
		local tip = newRibbon("PteroTip", Tune.TIP_WIDTH, 0.32)
		tip.Trail.LightEmission = 0.18
		tip.Trail.Color = ramp(Color3.fromRGB(255, 252, 240), C.SAND_PALE)
		tip.Trail.WidthScale = numbers({ 0, 1, 1, 0 })
		tip.Trail.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
		tips[i] = tip
	end

	return {
		Pick = pick,
		Streaks = { sheath, streak },
		Glow = glow,
		Shed = shed,
		Gather = gather,
		Ball = ball,
		Wind = wind,
		Slab = slab,
		Tips = tips,
		Heat = -1,
		FreeAt = 0,
	}
end

-- What one dive wears, from its wind-up on; nil with none to spare or too far to be seen.
function pteroFx.TakeFall(at: Vector3): TFall?
	if not creatureFx.IsNear(at, Tune.SOLID_SEEN) then return nil end
	local fall = table.remove(spareFalls)
	if not fall then
		if fallsMade >= Tune.MAX_FALLS then return nil end
		fallsMade += 1
		fall = newFall()
	end
	return fall
end

local function placeRibbon(ribbon: TRibbon, at: Vector3, across: Vector3)
	ribbon.Top.WorldPosition = at + across * ribbon.Half
	ribbon.Bottom.WorldPosition = at - across * ribbon.Half
end

local function lightUp(ribbons: { TRibbon }, isOn: boolean)
	for _, ribbon in ribbons do
		if isOn then ribbon.Trail:Clear() end
		ribbon.Trail.Enabled = isOn
	end
end

-- Its pick, its middle and its wings' ends this frame, `heat` (0 to 1) how bright the pick burns, falling along `way`.
function pteroFx.PlaceFall(fall: TFall, pick: Vector3, middle: Vector3, tips: { Vector3 }, way: Vector3, heat: number)
	fall.Pick.WorldPosition = pick
	if fall.Gather.Enabled then fall.Ball.CFrame = CFrame.new(pick) end
	-- Flat to this camera across its way: ends laid along the way it falls are a ribbon with no width.
	local camera = Workspace.CurrentCamera
	local across = if camera then way:Cross(camera.CFrame.LookVector) else UP
	across = if across.Magnitude > 1e-3 then across.Unit else UP
	for _, streak in fall.Streaks do
		placeRibbon(streak, pick, across)
	end
	for i, tip in fall.Tips do
		placeRibbon(tip, tips[i], across)
	end
	if fall.Wind.Enabled then
		fall.Slab.CFrame = CFrame.lookAt(middle, middle - way) * CFrame.Angles(-math.pi / 2, 0, 0)
	end
	-- In steps: each size is a new sequence.
	local step = math.round(heat * 6) / 6
	if step == fall.Heat then return end
	fall.Heat = step
	fall.Glow.Enabled = step > 0
	fall.Glow.Size = NumberSequence.new(1.2 + 2.4 * step)
	for _, streak in fall.Streaks do
		streak.Trail.Brightness = 0.8 + 1.2 * step
	end
end

-- It hauls back: light drawn into the pick.
function pteroFx.Gather(fall: TFall, isOn: boolean)
	fall.Gather.Enabled = isOn
end

-- It tips over and falls: the streak off its pick, the wind off it.
function pteroFx.Drop(fall: TFall)
	fall.Gather.Enabled = false
	lightUp(fall.Streaks, true)
	lightUp(fall.Tips, true)
	-- What runs is not fxBudget's to thin: on Low the streaks fall alone.
	local isRich = fxBudget.Share() > 0.5
	fall.Wind.Enabled = isRich
	fall.Shed.Enabled = isRich
end

function pteroFx.FreeFall(fall: TFall)
	fall.Gather.Enabled = false
	fall.Glow.Enabled = false
	fall.Shed.Enabled = false
	fall.Wind.Enabled = false
	lightUp(fall.Streaks, false)
	lightUp(fall.Tips, false)
	fall.Heat = -1
	fall.FreeAt = clock + Tune.FADE_SECONDS
	table.insert(fading, fall)
end

-- ============================== Its moves

-- The sand under a beat pressed out over the floor round `at`, `count` puffs a way: a hollow ring, all its puffs at nearly
-- one speed. The shared ring's are thrown from the middle and far apart, a cloud and not a ring.
local function press(at: Vector3, count: number)
	pressTurn = pressTurn % Tune.PRESSES + 1
	local ring = presses[pressTurn]
	if not ring then
		local host = dinoFx.HiddenPart("PteroPress", Vector3.one * 0.2)
		host.Parent = Workspace.Terrain
		local ways = table.create(Tune.PRESS_WAYS)
		for i = 1, Tune.PRESS_WAYS do
			local spot = Instance.new("Attachment")
			spot.CFrame = CFrame.Angles(0, (i + random:NextNumber(-0.2, 0.2)) / Tune.PRESS_WAYS * 2 * math.pi, 0)
				* CFrame.new(0, 0, -Tune.PRESS_FROM)
			spot.Parent = host
			local puffs = creatureFx.NewEmitter("Press", SPRITES.PUFF, spot)
			puffs.EmissionDirection = Enum.NormalId.Front
			puffs.SpreadAngle = Vector2.new(14, 3)
			puffs.Lifetime = NumberRange.new(0.4, 0.6)
			puffs.Speed = NumberRange.new(27, 33)
			puffs.Drag = 6
			puffs.Acceleration = Vector3.new(0, 1, 0)
			puffs.Size = numbers({ 0, 0.9, 0.3, 2.1, 1, 3 })
			-- Near solid and dark: a pale puff is lost on pale sand.
			puffs.Transparency = numbers({ 0, 0.05, 0.55, 0.3, 1, 1 })
			puffs.Color = ramp(C.SAND, C.SAND:Lerp(C.SAND_DEEP, 0.5), C.SAND_DEEP)
			puffs.LightEmission = 0
			-- The floor cuts those that come toward the camera.
			puffs.ZOffset = 1
			ways[i] = puffs
		end
		ring = { Host = host, Ways = ways }
		presses[pressTurn] = ring
	end
	ring.Host.CFrame = CFrame.new(at + UP * 0.9)
	-- A burst of one is always drawn (fxBudget), so on Low every other way is left out here.
	local every = if fxBudget.Share() < 0.5 then 2 else 1
	for i = 1, Tune.PRESS_WAYS, every do
		fxBudget.Emit(ring.Ways[i], count, at)
	end
end

-- A beat of its wings with its middle at `at`, `size` 1 its hardest: the sand under it pressed out in a ring, less the
-- higher it is.
function pteroFx.Beat(at: Vector3, size: number)
	if not creatureFx.IsNear(at, Tune.SOLID_SEEN) then return end
	local floor = pteroFx.FloorUnder(at)
	if not floor then return end
	local felt = size * math.clamp(1.25 - (at.Y - floor.Y) / 16, 0, 1)
	if felt < 0.15 then return end
	press(floor, if felt > 0.6 then 2 else 1)
	throw(floor + UP * 0.2, nil, { { "Grit", math.round(9 * felt) } })
end

-- The pick at `at` catches the light, a moment before it falls.
function pteroFx.Glint(at: Vector3)
	dinoFx.Burst("Core", 1, at)
	dinoFx.Burst("Glow", 1, at)
end

-- The pick goes into the floor at `at`, falling along `way`. Returns the floor it broke, to be cracked on and shut; nil
-- where nothing solid stands.
function pteroFx.Land(at: Vector3, way: Vector3): TBreak?
	local floor, normal, color = pteroFx.FloorUnder(at)
	local ground = floor or at
	local flat = way * FLAT
	flat = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	throw(ground + UP * 0.8, nil, {
		{ "Heart", 1 },
		{ "Spears", 14 },
		{ "Shell", 14 },
		{ "Shade", 7 },
	})
	-- The floor goes on the way it fell.
	throw(ground + UP * 0.4, UP + flat * 0.45, { { "Column", 16 }, { "Plume", 4 } })
	dinoFx.Burst("Glow", 1, ground + UP)
	dinoFx.Ring("RingSand", 2, ground + UP * 0.4, 0.7)
	dinoFx.Flash(ground + UP * 2)
	creatureFx.Shake(ground, 1.7, 42)
	creatureFx.Later(0.05, function()
		dinoFx.Burst("Bone", 6, ground + UP * 1.4)
	end)
	creatureFx.Later(0.14, function()
		dinoFx.Burst("Embers", 7, ground + UP * 1.2)
	end)
	if not floor or not creatureFx.IsNear(ground, Tune.SOLID_SEEN) then return nil end
	throwRocks(ground, color, 8, 19, 24)
	if #breaks >= Tune.MAX_BREAKS then return nil end

	local count = math.ceil(Tune.CRACKS * dinoFx.SolidShare())
	local spin = random:NextNumber(0, 2 * math.pi)
	local broken: TBreak = {
		Floor = CFrame.fromMatrix(floor + normal * Tune.CRACK_LIFT, normal:Cross(Vector3.zAxis).Unit, normal),
		Color = color,
		Dark = color:Lerp(CRACK_DARK, 1 - Tune.CRACK_SHADE),
		HotUntil = 0,
		Ends = table.create(count),
		Ways = table.create(count),
		Pieces = {},
		Grown = 0,
		Turn = spin,
		ShutAt = math.huge,
		Written = 1,
	}
	for i = 1, count do
		local angle = spin + (i + random:NextNumber(-0.2, 0.2)) / count * 2 * math.pi
		broken.Ways[i] = angle
		broken.Ends[i] = Vector3.new(math.sin(angle), 0, math.cos(angle)) * 0.5
	end
	table.insert(breaks, broken)
	crackOn(broken)
	crackOn(broken)
	local slabCount = math.ceil(5 * dinoFx.SolidShare())
	for i = 1, slabCount do
		heave(
			broken.Floor,
			color,
			spin + (i + random:NextNumber(-0.25, 0.25)) / slabCount * 2 * math.pi,
			Tune.SLAB_RING * random:NextNumber(0.9, 1.15),
			if i % 2 == 0 then 1 else 2,
			30,
			0
		)
	end
	return broken
end

-- Its wings slap the floor under their ends, `size` 1 the hardest.
function pteroFx.Slap(tips: { Vector3 }, middle: Vector3, size: number)
	for _, tip in tips do
		local floor = pteroFx.FloorUnder(tip)
		if not floor then continue end
		local out = (floor - middle) * FLAT
		out = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
		throw(floor + UP * 0.3, out + UP * 0.35, {
			{ "Sweep", math.round(6 * size) },
			{ "Grit", math.round(6 * size) },
		})
	end
	creatureFx.Shake(middle, 0.35 * size, 26)
end

-- It heaves at the floor holding its pick, `step` its first, its second: the cracks run on, another slab comes up.
function pteroFx.Tug(at: Vector3, broken: TBreak?, step: number)
	throw(at + UP * 0.3, nil, { { "Grit", 7 + 3 * step }, { "Seep", 3 + 2 * step } })
	throw(at + UP * 0.3, nil, { { "Sweep", 2 } })
	creatureFx.Shake(at, 0.3 + 0.15 * step, 28)
	if not broken then return end
	crackOn(broken, step == 1)
	broken.Turn += 2.4
	heave(broken.Floor, broken.Color, broken.Turn, Tune.SLAB_RING * 1.5, 2, 30, 0)
	heave(broken.Floor, broken.Color, broken.Turn + 2.6, Tune.SLAB_RING * 1.35, step, 30, 0.04)
end

-- The broken floor sinks back `delay` seconds from now.
function pteroFx.Shut(broken: TBreak, delay: number)
	if broken.ShutAt < math.huge then return end
	broken.ShutAt = clock + delay + 0.5
	if slabs then brokenFloor.SinkNear(slabs, broken.Floor.Position, 4.5, delay) end
end

-- Its pick breaks loose of the floor at `at`, flung back toward `back` (flat).
function pteroFx.Loose(at: Vector3, broken: TBreak?, back: Vector3)
	throw(at + UP * 0.6, UP + back * 0.5, { { "Column", 14 }, { "Plume", 4 }, { "Grit", 8 } })
	throw(at + UP * 0.6, nil, { { "Spears", 5 }, { "Shell", 8 }, { "Seep", 6 } })
	dinoFx.Burst("Core", 1, at + UP)
	dinoFx.Ring("RingSand", 1, at + UP * 0.4, 0.55)
	creatureFx.Shake(at, 0.9, 34)
	throwRocks(at, if broken then broken.Color else C.SAND, 6, 9, 40, back)
	if broken then pteroFx.Shut(broken, 0.1) end
end

-- Dirt shaken off its pick at `at`.
function pteroFx.Crumbs(at: Vector3)
	throw(at, -UP, { { "Grit", 2 } })
end

-- ============================== Its coming and its deaths

-- It bursts up out of the floor at `at`.
function pteroFx.BurstOut(at: Vector3)
	local floor, _, color = pteroFx.FloorUnder(at)
	local ground = floor or at
	throw(ground + UP * 0.4, nil, { { "Column", 14 }, { "Plume", 6 }, { "Seep", 6 } })
	dinoFx.Ring("RingSand", 1, ground + UP * 0.4, 0.55)
	creatureFx.Shake(ground, 0.5, 28)
	if not floor or not creatureFx.IsNear(ground, Tune.SOLID_SEEN) then return end
	throwRocks(ground, color, 5, 11, 30)
	-- A wave of them comes up at once: the dives keep half the slabs.
	if #slabPool().Slabs > Tune.MAX_SLABS / 2 then return end
	local spin = random:NextNumber(0, 2 * math.pi)
	for i = 1, 3 do
		heave(CFrame.new(floor), color, spin + i * 2.1, 1.7, if i == 1 then 2 else 1, 0.5, 0)
	end
end

-- Its wings thrown open at `at`: the sand it came through shaken off them.
function pteroFx.Unfold(at: Vector3, tips: { Vector3 })
	dinoFx.Burst("Linen", 5, at)
	for _, tip in tips do
		throw(tip, (tip - at) * FLAT + UP * 2, { { "Grit", 7 } })
	end
	pteroFx.Beat(at, 1)
end

-- Shot down out of the air at `at`, away along `way` from whoever did it; `isFalling`, out of its dive, the better shot.
function pteroFx.ShotDown(at: Vector3, way: Vector3, isFalling: boolean)
	local more = if isFalling then 1.7 else 1
	throw(at, way + UP * 0.6, {
		{ "Spears", math.round(7 * more) },
		{ "Shell", math.round(10 * more) },
		{ "Shade", math.round(5 * more) },
	})
	dinoFx.Burst("Core", if isFalling then 2 else 1, at)
	dinoFx.Burst("Bone", math.round(10 * more), at, way + UP)
	dinoFx.Burst("Linen", math.round(8 * more), at)
	if isFalling then
		dinoFx.Flash(at)
		dinoFx.Burst("Glow", 1, at)
	end
	creatureFx.Shake(at, 0.5 * more, 32)
end

-- Its body falls on the floor at `at`, `size` 1 its hardest, sliding on along `way`.
function pteroFx.Thud(at: Vector3, way: Vector3, size: number)
	throw(at + UP * 0.3, way + UP * 0.6, {
		{ "Sweep", math.round(10 * size) },
		{ "Grit", math.round(14 * size) },
		{ "Plume", math.round(3 * size) },
	})
	creatureFx.Shake(at, 0.8 * size, 32)
	if size < 1 then return end
	throw(at + UP * 0.3, UP - way, { { "Sweep", 6 }, { "Column", 10 } })
	dinoFx.Ring("RingSand", 2, at + UP * 0.35, 0.7)
	dinoFx.Burst("Bone", 7, at + UP * 0.6)
	local floor, _, color = pteroFx.FloorUnder(at)
	if floor then throwRocks(floor, color, 4, 11, 20, way) end
end

-- It slides over the floor at `at` along `way`, ploughing it.
function pteroFx.Skid(at: Vector3, way: Vector3)
	throw(at + UP * 0.25, way + UP * 0.8, { { "Sweep", 2 }, { "Grit", 3 } })
end

-- Killed while the floor held it, its pick at `at` and its middle at `middle`: the right answer, and the loudest thing it
-- ever does. Its light bursts out of the pick; the floor does nothing new, its pick is still in it (the user, 2026-12-24).
function pteroFx.DieStuck(at: Vector3, middle: Vector3, broken: TBreak?)
	throw(at + UP * 0.8, nil, { { "Heart", 2 }, { "Spears", 18 }, { "Shell", 24 }, { "Shade", 10 } })
	throw(at + UP * 0.4, nil, { { "Seep", 10 } })
	dinoFx.Burst("Glow", 3, at + UP * 1.5)
	dinoFx.Flash(at + UP * 2)
	creatureFx.Shake(at, 1.9, 44)
	creatureFx.Later(0.05, function()
		dinoFx.Burst("Linen", 14, middle)
		dinoFx.Burst("Bone", 12, middle)
	end)
	creatureFx.Later(0.16, function()
		dinoFx.Burst("Embers", 14, at + UP * 2)
	end)
	if broken then pteroFx.Shut(broken, 1.1) end
end

-- A blow on it while the floor holds it, at `at` from `from`: its light knocked out of it.
function pteroFx.Wound(at: Vector3, from: Vector3?)
	local back = if from then from - at else UP
	throw(at, back + UP * back.Magnitude * 0.6, { { "Shell", 4 }, { "Shade", 2 } })
end

-- ============================== The step

local function coolCracks(broken: TBreak)
	if clock > broken.HotUntil + 0.1 then return end
	for _, piece in broken.Pieces do
		if piece.Cooled >= Tune.CRACK_STEPS then continue end
		local step =
			math.min(math.floor((clock - piece.BornAt) / Tune.CRACK_COOLS * Tune.CRACK_STEPS), Tune.CRACK_STEPS)
		if step == piece.Cooled then continue end
		piece.Cooled = step
		local u = step / Tune.CRACK_STEPS
		piece.Mover.Part.Color = if u < 0.5
			then C.GREEN_HOT:Lerp(C.GREEN, u * 2)
			else C.GREEN:Lerp(broken.Dark, u * 2 - 1)
	end
end

local function writeCracks(broken: TBreak, open: number)
	-- In steps: a mesh's scale is written only as it changes by one.
	local step = math.round(open * 6) / 6
	if step == broken.Written then return end
	broken.Written = step
	for _, piece in broken.Pieces do
		local mesh = piece.Mover.Mesh
		if mesh then mesh.Scale = Vector3.new(math.max(step, 0.05), 1, 1) end
	end
end

-- Once a frame: `dt` of enemy time, 0 while the match is held.
function pteroFx.Step(dt: number)
	clock += dt
	if slabs then brokenFloor.Step(slabs, TimeCore.TimeScale) end
	if rocks then thrownPieces.Step(rocks, TimeCore.TimeScale) end
	for i = #fading, 1, -1 do
		local fall = fading[i]
		if clock < fall.FreeAt then continue end
		table.insert(spareFalls, fall)
		fading[i] = fading[#fading]
		fading[#fading] = nil
	end
	for i = #breaks, 1, -1 do
		local broken = breaks[i]
		coolCracks(broken)
		local shut = (clock - broken.ShutAt) / Tune.CRACK_SHUTS
		if shut <= 0 then continue end
		if shut < 1 then
			writeCracks(broken, 1 - shut)
			continue
		end
		for _, piece in broken.Pieces do
			motorParts.Release(cracks, piece.Mover)
		end
		breaks[i] = breaks[#breaks]
		breaks[#breaks] = nil
	end
end

-- The floor it breaks and the rocks it throws built ahead, a piece a call: true once they are.
function pteroFx.Warm(): boolean
	return brokenFloor.Warm(slabPool(), creatureFx.Rubble(), Tune.MAX_SLABS, 1) and thrownPieces.Warm(rockPool(), clods)
end

return pteroFx
