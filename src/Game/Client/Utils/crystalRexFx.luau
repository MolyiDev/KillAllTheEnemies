-- The Crystal T-Rex's own effects: the club's arc and what it strikes, a crystal leaving him and a crystal landing, his
-- breath, his armor cracking and bursting, his heart, and every crystal home again. The floor broken, the rise, the roar
-- and the waves are the T-Rex's (GlobalClient/Utils/trexFx), so he weighs what he always did; what is his alone is
-- crystal: green, born white-hot, ending dark, splinters of it falling. In the house look (VFX.md 30, 44, 51, 68, 69).
-- BossController/Crystal says when and where; Step is called once a frame.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local trexFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.trexFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local crystalRexFx = {}

local C = dinoFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
-- What he lights the world with: bluer than his crystal, which turned the dusk's orange sand yellow.
local LIGHT = Color3.fromRGB(56, 222, 132)

local Tune = table.freeze({
	-- Nothing of a small burst past this from what the camera looks at.
	SEEN = 170,
	-- A landing breaks the floor round it within this, this many slabs of it.
	SLABS_SEEN = 100,
	SLABS = 2,
	SLAB_OUT = 1.7,
	SLAB_HOLD = 1.3,
	-- The club's arc: this long behind it.
	ARC_LIFE = 0.24,
	-- The breath, a second: its pixels, their dark, its haze; and what it throws where it meets the floor, this often.
	POUR_RATES = table.freeze({ Pixels = 95, Shade = 42, Haze = 24 }),
	POUR_LANDS_EVERY = 0.05,
	-- His heart's own light: at rest behind his armor, bare, and the most a beat adds. Under what washes a model's
	-- paint flat (VFX.md 86).
	HEART_LIGHT = 0.12,
	BARE_LIGHT = 0.2,
	BEAT_LIGHT = 0.15,
	HEART_RANGE = 24,
	LIGHT_STEP = 0.03,
	-- A blow's light on the world, gone in its seconds.
	FLASH_MOST = 0.45,
	-- A beat's sand is thrown this many ways round, so many grains each.
	RING_WAYS = 12,
	RING_GRAINS = 3,
})

-- The hot edge of the club's arc: a ribbon this wide in white is a pane.
local ARC_HOT = Color3.fromRGB(176, 255, 150)

-- ============================== Layers ==============================

local throwLayers = dinoFx.NewThrower("CrystalRexBurst", 6, function(layer)
	-- The white-hot heart of a blow, its glow, and the glow that stays after it.
	layer("Core", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.07, 0.1)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 3.4, 1, 0.4 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
		emitter.ZOffset = 1
	end)
	layer("Heart", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(0.09, 0.12)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 9, 0.4, 5, 1, 0.8 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
		emitter.ZOffset = 1.5
	end)
	layer("Glow", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.4, 0.5)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 13, 0.4, 17, 1, 19 })
		emitter.Transparency = numbers({ 0, 0.55, 0.5, 0.75, 1, 1 })
		emitter.Color = ramp(C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 1
		emitter.ZOffset = -0.5
	end)
	-- A beat of his heart seen through his ribs.
	layer("Pulse", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.24, 0.3)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 7.5, 0.3, 9.5, 1, 11 })
		emitter.Transparency = numbers({ 0, 0.45, 0.4, 0.7, 1, 1 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 0.9
		emitter.ZOffset = 2.5
	end)
	-- Its first frame's long bars, light and dark, and the thick sparks thrown out of it.
	layer("Bars", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.2, 1, -1.6 })
		emitter.Lifetime = NumberRange.new(0.1, 0.16)
		emitter.Speed = NumberRange.new(60, 100)
		emitter.Drag = 6
		emitter.Size = numbers({ 0, 1.1, 1, 0.35 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 1
		emitter.Brightness = 1.8
	end)
	layer("DarkBars", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(75, 75)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3, 1, -1.6 })
		emitter.Lifetime = NumberRange.new(0.1, 0.15)
		emitter.Speed = NumberRange.new(50, 80)
		emitter.Drag = 6
		emitter.Size = numbers({ 0, 0.8, 1, 0.3 })
		emitter.Color = ramp(C.GREEN_DEEP, C.GREEN_DARK)
		emitter.LightEmission = 0
	end)
	layer("Streaks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(65, 65)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -2.6, 1, -1 })
		emitter.Lifetime = NumberRange.new(0.28, 0.42)
		emitter.Speed = NumberRange.new(50, 95)
		emitter.Drag = 2.5
		emitter.Acceleration = Vector3.new(0, -34, 0)
		emitter.Size = numbers({ 0, 1, 0.6, 0.7, 1, 0.1 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 1
		emitter.Brightness = 2
	end)
	-- The burst's own pixels: painted, a third of them its deep tone with no light, all ending dark while solid.
	layer("Pixels", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(0.35, 0.65)
		emitter.Speed = NumberRange.new(16, 42)
		emitter.Drag = 5
		emitter.Acceleration = Vector3.new(0, 3, 0)
		emitter.Size = numbers({ 0, 0.6, 0.25, 1.25, 0.7, 1, 1, 0 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		emitter.LightEmission = 0.45
		emitter.Brightness = 1.4
	end)
	layer("Shade", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(80, 80)
		emitter.Lifetime = NumberRange.new(0.45, 0.75)
		emitter.Speed = NumberRange.new(14, 36)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 0.6, 0.25, 1.2, 0.75, 0.95, 1, 0 })
		emitter.Color = ramp(C.GREEN_DEEP, C.GREEN_DARK)
		emitter.LightEmission = 0
	end)
	-- A burst's body: big slow squares of his green, going dark before they are gone.
	layer("Chunks", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(85, 85)
		emitter.Lifetime = NumberRange.new(0.5, 0.8)
		emitter.Speed = NumberRange.new(10, 30)
		emitter.Drag = 4.5
		emitter.Size = numbers({ 0, 1.2, 0.2, 2.9, 0.65, 2.4, 1, 0 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
		emitter.LightEmission = 0.35
		emitter.Brightness = 1.3
	end)
	-- Splinters of crystal that fall back, and what glints on in the air.
	layer("Splinters", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(55, 55)
		emitter.Lifetime = NumberRange.new(0.6, 1)
		emitter.Speed = NumberRange.new(18, 40)
		emitter.Acceleration = Vector3.new(0, -72, 0)
		emitter.Size = numbers({ 0, 0.55, 0.8, 0.42, 1, 0 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 0.3
		emitter.Brightness = 1.3
	end)
	layer("Embers", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Lifetime = NumberRange.new(0.9, 1.6)
		emitter.Speed = NumberRange.new(5, 14)
		emitter.Drag = 2.5
		emitter.Acceleration = Vector3.new(0, 4, 0)
		emitter.Size = numbers({ 0, 0.45, 0.7, 0.34, 1, 0 })
		emitter.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.65, 0.7, 0.8, 0.1, 1, 1 })
		emitter.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 0.7
	end)
	-- The floor's own: sand heaved up, and grains that fall back.
	layer("Sand", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(65, 65)
		emitter.Lifetime = NumberRange.new(0.55, 0.95)
		emitter.Speed = NumberRange.new(7, 16)
		emitter.Drag = 4
		emitter.Acceleration = Vector3.new(0, -6, 0)
		emitter.Size = numbers({ 0, 1.3, 0.3, 2.7, 1, 3.6 })
		emitter.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
		emitter.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		emitter.LightEmission = 0
	end)
	layer("Grains", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(42, 42)
		emitter.Lifetime = NumberRange.new(0.5, 0.85)
		emitter.Speed = NumberRange.new(14, 28)
		emitter.Acceleration = Vector3.new(0, -62, 0)
		emitter.Size = numbers({ 0, 0.55, 1, 0.3 })
		emitter.Color = ramp(C.SAND, C.SAND_DEEP)
		emitter.LightEmission = 0
	end)
	-- Light lying on the floor under a beat.
	layer("Pool", SPRITES.SOFT, function(emitter)
		emitter.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		emitter.SpreadAngle = Vector2.zero
		emitter.Lifetime = NumberRange.new(0.3, 0.38)
		emitter.Speed = NumberRange.new(0.01)
		emitter.Size = numbers({ 0, 16, 1, 27 })
		emitter.Transparency = numbers({ 0, 0.72, 1, 1 })
		emitter.Color = ramp(C.GREEN, C.GREEN_DEEP)
		emitter.LightEmission = 1
	end)
end)

type TPour = {
	Mouth: () -> (Vector3?, Vector3?),
	EndsAt: number,
	LandsAt: number,
}

local pourHost: Attachment? = nil
local pourEmitters: { [string]: ParticleEmitter } = {}
local pour: TPour? = nil
-- The club's arc: its two edges and the ribbons between them, on while `arc` says where they are.
local arcEnds: { Attachment } = {}
local arcTrails: { Trail } = {}
local arc: { Edge: () -> (Vector3?, Vector3?), EndsAt: number }? = nil
-- His heart's lamp, and a blow's.
local lamp: PointLight? = nil
local lampLit = -1
local flash: PointLight? = nil
local flashFrom, flashSeconds, flashPeak, flashRange = 0, 1, 0, 0
-- The ring's throws round one holder, and what they were last set to.
local ringHolder: Part? = nil
local ringEmitters: { ParticleEmitter } = {}
local ringSpeed, ringReach = 0, 0
local clock = 0
local random = Random.new()

local function burst(at: Vector3, direction: Vector3?, list: { { any } })
	if creatureFx.IsNear(at, Tune.SEEN) then throwLayers(at, direction, list) end
end

local function lightAt(at: Vector3, brightness: number, range: number, seconds: number)
	if not creatureFx.IsNear(at, Tune.SEEN) or fxBudget.Share() <= 0.4 then return end
	local made = flash
	if not made then
		local host = creatureFx.NewHost("CrystalRexFlash")
		local new = Instance.new("PointLight")
		new.Color = LIGHT
		new.Shadows = false
		new.Parent = host
		flash = new
		made = new
	end
	local light = made :: PointLight
	(light.Parent :: Attachment).WorldPosition = at
	light.Range = range
	light.Enabled = true
	flashPeak, flashFrom, flashSeconds, flashRange = math.min(brightness, Tune.FLASH_MOST), clock, seconds, range
end

-- Its emitters made ahead of the fight: all of them on the first blow would hold that frame.
function crystalRexFx.Warm()
	throwLayers(Vector3.zero, nil, {})
end

-- ============================== The club ==============================

local function buildArc()
	for i = 1, 2 do
		arcEnds[i] = creatureFx.NewHost(`CrystalRexArc{i}`)
	end
	local function ribbon(color: ColorSequence, light: number, clear: { number }, life: number, lift: number)
		local trail = Instance.new("Trail")
		trail.Attachment0 = arcEnds[1]
		trail.Attachment1 = arcEnds[2]
		trail.Color = color
		trail.LightEmission = light
		trail.LightInfluence = 0
		trail.Transparency = numbers(clear)
		trail.WidthScale = NumberSequence.new(1, 0.35)
		trail.Lifetime = life
		trail.MinLength = 0.3
		trail.Brightness = lift
		trail.Enabled = false
		trail.Parent = Workspace.Terrain
		arcTrails[#arcTrails + 1] = trail
	end
	-- Its dark behind its light, and longer: the front is hot, the back only a stain in the air.
	ribbon(ramp(C.GREEN_DEEP, C.GREEN_DARK), 0, { 0, 0.35, 0.6, 0.55, 1, 1 }, Tune.ARC_LIFE * 1.5, 1)
	ribbon(ramp(ARC_HOT, C.GREEN, C.GREEN_DEEP), 0.5, { 0, 0.1, 0.5, 0.4, 1, 1 }, Tune.ARC_LIFE, 1.3)
end

-- The club swung for `seconds`: `edge` says where its near and its far side are every frame.
function crystalRexFx.Arc(edge: () -> (Vector3?, Vector3?), seconds: number)
	if #arcTrails == 0 then buildArc() end
	arc = { Edge = edge, EndsAt = clock + seconds }
end

local function stepArc()
	local running = arc
	if not running then return end
	local near, far = running.Edge()
	local isOver = not near or not far or clock >= running.EndsAt
	if near and far then
		arcEnds[1].WorldPosition = near
		arcEnds[2].WorldPosition = far
	end
	for _, trail in arcTrails do
		trail.Enabled = not isOver
	end
	if isOver then arc = nil end
end

-- The club on the floor at `floor`, `size` 1 its hardest: the T-Rex's own stamp under it, and crystal knocked off it.
function crystalRexFx.Slam(floor: Vector3, normal: Vector3, color: Color3, size: number)
	trexFx.Stomp(floor, normal, color, size)
	burst(floor + UP, UP, {
		{ "Streaks", math.round(8 * size) },
		{ "Splinters", math.round(14 * size) },
		{ "DarkBars", 3 },
	})
end

-- A crystal leaving him at `at`, along `way`.
function crystalRexFx.Loose(at: Vector3, way: Vector3)
	burst(at, way, { { "Core", 1 }, { "Bars", 3 }, { "Pixels", 3 }, { "Splinters", 3 } })
end

-- A crystal struck into the floor at `at`: the floor breaks round it, and splinters fly.
function crystalRexFx.Land(at: Vector3)
	burst(at + UP * 0.4, UP, {
		{ "Core", 1 },
		{ "Bars", 3 },
		{ "Pixels", 4 },
		{ "Shade", 2 },
		{ "Splinters", 4 },
		{ "Sand", 3 },
		{ "Grains", 3 },
	})
	if not creatureFx.IsNear(at, Tune.SLABS_SEEN) then return end
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local rubble = creatureFx.Rubble()
	local turn = random:NextNumber(0, 2 * math.pi)
	for i = 1, math.round(Tune.SLABS * math.max(fxBudget.Share(), 0.5)) do
		local angle = turn + i / Tune.SLABS * 2 * math.pi
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle)) * Tune.SLAB_OUT
		brokenFloor.Push(creatureFx.Slabs(), rubble[1], color, floor + out, floor + UP, 0, Tune.SLAB_HOLD)
	end
end

-- Its sand running off him at `at`.
function crystalRexFx.Shed(at: Vector3)
	burst(at, -UP, { { "Grains", 6 }, { "Splinters", 1 } })
	burst(at, UP, { { "Sand", 1 } })
end

-- The floor heaved up over him at `floor`, `size` 1 the hardest: pushed up in slabs, sand off it and his light welling
-- through. No ring: under an ambush the warning's is the only one.
function crystalRexFx.Heave(floor: Vector3, size: number)
	burst(floor + UP * 0.5, UP, {
		{ "Sand", math.round(9 * size) },
		{ "Grains", math.round(14 * size) },
		{ "Pixels", math.round(8 * size) },
		{ "Shade", math.round(3 * size) },
	})
	creatureFx.Crater(floor, 9 * size, 0.7, 0.5 + 0.4 * size)
end

-- His back bucking its crystals at the sky, at each of `spots`.
function crystalRexFx.Buck(spots: { Vector3 })
	for _, spot in spots do
		burst(spot, UP, {
			{ "Core", 1 },
			{ "Bars", 5 },
			{ "Streaks", 5 },
			{ "Pixels", 6 },
			{ "Shade", 3 },
			{ "Splinters", 6 },
		})
	end
end

-- One going back into the floor at `at`.
function crystalRexFx.Crumble(at: Vector3)
	burst(at, UP, { { "Sand", 2 }, { "Splinters", 3 } })
end

-- ============================== The breath ==============================

local function buildPour(): Attachment
	local host = burstHost.New("CrystalRexBreath")
	local function layer(name: string, texture: string): ParticleEmitter
		local emitter = creatureFx.NewEmitter(name, texture, host)
		emitter.EmissionDirection = Enum.NormalId.Front
		emitter.SpreadAngle = Vector2.new(5, 5)
		pourEmitters[name] = emitter
		return emitter
	end
	local pixels = layer("Pixels", SPRITES.BLOCK)
	pixels.Lifetime = NumberRange.new(0.2, 0.26)
	pixels.Speed = NumberRange.new(62, 84)
	pixels.Acceleration = Vector3.new(0, -12, 0)
	pixels.Size = numbers({ 0, 0.5, 0.4, 1.35, 1, 0.9 })
	pixels.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4
	local shade = layer("Shade", SPRITES.BLOCK)
	shade.SpreadAngle = Vector2.new(8, 8)
	shade.Lifetime = NumberRange.new(0.21, 0.28)
	shade.Speed = NumberRange.new(55, 76)
	shade.Size = numbers({ 0, 0.5, 0.4, 1.3, 1, 0.8 })
	shade.Color = ramp(C.GREEN_DEEP, C.GREEN_DARK)
	shade.LightEmission = 0
	local haze = layer("Haze", SPRITES.SOFT)
	haze.Lifetime = NumberRange.new(0.2, 0.26)
	haze.Speed = NumberRange.new(60, 74)
	haze.Size = numbers({ 0, 2.4, 1, 7.5 })
	haze.Transparency = numbers({ 0, 0.6, 0.6, 0.78, 1, 1 })
	haze.Color = ramp(C.GREEN, C.GREEN_DEEP)
	haze.LightEmission = 1
	haze.ZOffset = -0.5
	return host
end

local function setPouring(isOn: boolean)
	for name, emitter in pourEmitters do
		emitter.Rate = (Tune.POUR_RATES :: { [string]: number })[name] * fxBudget.Share()
		emitter.Enabled = isOn
	end
end

-- It is let go: out of `mouth` (where, and which way; nil ends it) for `seconds`.
function crystalRexFx.Pour(mouth: () -> (Vector3?, Vector3?), seconds: number)
	pourHost = pourHost or buildPour()
	pour = { Mouth = mouth, EndsAt = clock + seconds, LandsAt = 0 }
	setPouring(true)
	local at, way = mouth()
	if not at or not way then return end
	burst(
		at,
		way,
		{ { "Heart", 1 }, { "Glow", 1 }, { "Bars", 9 }, { "DarkBars", 4 }, { "Streaks", 10 }, { "Pixels", 10 } }
	)
	lightAt(at, 0.45, 32, 0.35)
end

function crystalRexFx.StopPour()
	if not pour then return end
	pour = nil
	setPouring(false)
end

local function stepPour()
	local running, host = pour, pourHost
	if not running or not host then return end
	local at, way = running.Mouth()
	if not at or not way or clock >= running.EndsAt then
		crystalRexFx.StopPour()
		return
	end
	burstHost.Place(host, CFrame.lookAt(at, at + way))
end

-- The stream striking the floor at `at`: thinned to what the eye takes.
function crystalRexFx.PourLands(at: Vector3)
	local running = pour
	if not running or clock < running.LandsAt then return end
	running.LandsAt = clock + Tune.POUR_LANDS_EVERY
	burst(at, UP, { { "Pixels", 3 }, { "Splinters", 3 }, { "Sand", 2 }, { "Grains", 2 }, { "Shade", 1 } })
end

-- A row's piece breaking out at `at`; every other one throws.
function crystalRexFx.RowUp(at: Vector3, index: number)
	if index % 2 == 0 then
		burst(at + UP * 0.5, UP, { { "Splinters", 3 }, { "Grains", 3 }, { "Bars", 1 } })
	else
		burst(at + UP * 0.5, UP, { { "Sand", 2 }, { "Pixels", 3 }, { "Shade", 1 } })
	end
end

-- ============================== His armor ==============================

-- A piece cracks at `spots`, `out` the way off him: light through every crack, splinters off it.
function crystalRexFx.Crack(spots: { Vector3 }, out: Vector3)
	for i, spot in spots do
		burst(spot, out + UP * 0.6, {
			{ "Core", 1 },
			{ "Bars", 5 },
			{ "DarkBars", 2 },
			{ "Splinters", 9 },
			{ "Pixels", 5 },
			{ "Glow", if i == 1 then 1 else 0 },
		})
	end
	if spots[1] then lightAt(spots[1], 0.45, 32, 0.25) end
end

-- A piece bursts off him at `spots`: the biggest burst of his fight, and its light raining down after.
function crystalRexFx.Break(spots: { Vector3 }, out: Vector3)
	for i, spot in spots do
		burst(spot, out + UP, {
			{ "Heart", 1 },
			{ "Bars", 7 },
			{ "DarkBars", 4 },
			{ "Streaks", 9 },
			{ "Chunks", 8 },
			{ "Pixels", 12 },
			{ "Shade", 8 },
			{ "Splinters", 12 },
			{ "Glow", if i == 1 then 1 else 0 },
		})
	end
	local first = spots[1]
	if not first then return end
	lightAt(first, 0.45, 32, 0.45)
	creatureFx.Later(0.12, function()
		for _, spot in spots do
			burst(spot, UP, { { "Embers", 7 } })
		end
	end)
end

-- All of him on the floor at `floor`, `size` 1 the first time he hits it.
function crystalRexFx.Fall(floor: Vector3, normal: Vector3, color: Color3, size: number)
	trexFx.Stomp(floor, normal, color, size)
	burst(floor + UP, UP, { { "Sand", math.round(9 * size) }, { "Grains", math.round(10 * size) }, { "Splinters", 5 } })
	dinoFx.Ring("RingSand", math.round(3 * size), floor + UP * 0.6, 1)
end

-- ============================== His heart ==============================

-- A beat at `heart` over `floor`, `strength` 0 to 1: his own light thrown. One that throws a ring lights the floor under
-- him and blows the sand off it; the ring is the warning's.
function crystalRexFx.Beat(heart: Vector3, floor: Vector3?, strength: number, hasRing: boolean)
	if not hasRing then
		burst(heart, UP, { { "Pulse", 1 }, { "Embers", 2 } })
		return
	end
	burst(heart, UP, {
		{ "Heart", 1 },
		{ "Pulse", 1 },
		{ "Glow", 1 },
		{ "Bars", math.round(5 + 5 * strength) },
		{ "DarkBars", 2 },
		{ "Streaks", math.round(2 + 4 * strength) },
		{ "Pixels", math.round(4 + 5 * strength) },
		{ "Shade", 3 },
		{ "Embers", 3 },
	})
	lightAt(heart, 0.3 + 0.15 * strength, 34, 0.3)
	if not floor then return end
	burst(floor + UP * 0.12, UP, { { "Pool", 1 } })
end

local function buildRing(): Part
	local holder = dinoFx.HiddenPart("CrystalRexRing", Vector3.one * 0.2)
	for way = 1, Tune.RING_WAYS do
		local out = Instance.new("Attachment")
		out.CFrame = CFrame.Angles(0, (way - 1) / Tune.RING_WAYS * 2 * math.pi, 0)
		out.Parent = holder
		local grains = creatureFx.NewEmitter("RingGrains", SPRITES.BLOCK, out)
		grains.EmissionDirection = Enum.NormalId.Front
		grains.SpreadAngle = Vector2.new(180 / Tune.RING_WAYS, 3)
		grains.Size = numbers({ 0, 0.4, 0.15, 0.75, 0.8, 0.6, 1, 0 })
		grains.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
		grains.LightEmission = 0
		ringEmitters[way] = grains
	end
	holder.Parent = Workspace.Terrain
	return holder
end

-- Sand skipping out over `floor` on the front of a ring that goes at `speed` as far as `reach`.
function crystalRexFx.RingSand(floor: Vector3, speed: number, reach: number)
	if speed <= 0 or not creatureFx.IsNear(floor, Tune.SEEN) then return end
	local holder = ringHolder or buildRing()
	ringHolder = holder
	holder.CFrame = CFrame.new(floor + UP * 0.35) * CFrame.Angles(0, random:NextNumber(0, 1), 0)
	if ringSpeed ~= speed or ringReach ~= reach then
		ringSpeed, ringReach = speed, reach
		for _, grains in ringEmitters do
			grains.Speed = NumberRange.new(speed * 0.96, speed)
			grains.Lifetime = NumberRange.new(reach / speed * 0.8, reach / speed)
		end
	end
	for _, grains in ringEmitters do
		fxBudget.Emit(grains, Tune.RING_GRAINS, floor)
	end
end

-- It lies bare: the last of his armor gone and all its light let out.
function crystalRexFx.Open(heart: Vector3)
	burst(heart, UP, {
		{ "Heart", 1 },
		{ "Glow", 1 },
		{ "Bars", 14 },
		{ "DarkBars", 5 },
		{ "Streaks", 12 },
		{ "Pixels", 14 },
		{ "Shade", 6 },
		{ "Embers", 8 },
	})
	lightAt(heart, 0.3, 32, 0.4)
end

-- A crystal torn out of the floor at `at`, toward `way`.
function crystalRexFx.Tear(at: Vector3, way: Vector3)
	burst(
		at + UP * 0.4,
		UP + way * 0.8,
		{ { "Core", 1 }, { "Sand", 4 }, { "Grains", 6 }, { "Splinters", 4 }, { "Bars", 2 } }
	)
end

-- One home in him at `heart`.
function crystalRexFx.Taken(heart: Vector3, from: Vector3)
	burst(heart, from - heart, { { "Core", 1 }, { "Bars", 4 }, { "Pixels", 5 }, { "Splinters", 5 }, { "Shade", 2 } })
	lightAt(heart, 0.3, 28, 0.15)
end

-- The lamp of his heart at `heart`, bare or behind his armor, `beat` 0 to 1 how hard it beats now; nil puts it out.
function crystalRexFx.HeartLight(heart: Vector3?, isBare: boolean, beat: number)
	local made = lamp
	if not heart or fxBudget.Share() <= 0.4 then
		if made and lampLit ~= 0 then
			made.Enabled = false
			lampLit = 0
		end
		return
	end
	if not made then
		local host = creatureFx.NewHost("CrystalRexHeart")
		local new = Instance.new("PointLight")
		new.Color = LIGHT
		new.Shadows = false
		new.Range = Tune.HEART_RANGE
		new.Parent = host
		lamp = new
		made = new
	end
	local light = made :: PointLight
	(light.Parent :: Attachment).WorldPosition = heart
	local wants = (if isBare then Tune.BARE_LIGHT else Tune.HEART_LIGHT) + Tune.BEAT_LIGHT * beat
	local lit = math.round(wants / Tune.LIGHT_STEP) * Tune.LIGHT_STEP
	if lit == lampLit then return end
	if lampLit <= 0 then light.Enabled = true end
	lampLit = lit
	light.Brightness = lit
end

-- ============================== Wiring ==============================

-- His moves let go: what still pours stops, what is out lives out its life.
function crystalRexFx.LetGo()
	crystalRexFx.StopPour()
	if arc then arc.EndsAt = clock end
end

-- Once a frame, on the enemies' clock.
function crystalRexFx.Step()
	clock = TimeCore.EnemyClock
	stepArc()
	stepPour()

	local made = flash
	if not made or not made.Enabled then return end
	local u = (clock - flashFrom) / flashSeconds
	if u >= 1 then
		made.Enabled = false
		return
	end
	made.Brightness = flashPeak * (1 - u) * (1 - u)
	made.Range = flashRange * (1 + 0.45 * u)
end

return crystalRexFx
