-- A drop pod's launch out of its bay as fire and steam, in the house fire (houseFire, VFX.md 101): its charge, its
-- hatch letting go, the bells' ignition, the jet and the tail it lays as it falls, and the hatch belching fire after it.
-- No shock rings as it falls, as the match's pod has: its rider looks straight down its fall, and rings left behind
-- crossed the screen edge-on.
-- A plain module: the lobby's DropBayController makes a launch for a place the first time it leaves and steps it, and so
-- does the tutorial's station (StationController/Scene).
local Players = game:GetService("Players")
local dropPodRig = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.dropPodRig)
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local voxels = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.voxels)

local Launch = {}

local Sprites = table.freeze({
	BLOCK = houseFire.Sprites.BLOCK,
	PUFF = houseFire.Sprites.PUFF,
	FATFRAME = "rbxassetid://75984748419851",
})
local Flame = houseFire.Flame
local WHITE = Color3.new(1, 1, 1)
local Steam = table.freeze({
	Pale = Color3.fromRGB(214, 240, 255),
	Grey = Color3.fromRGB(150, 166, 196),
})

Launch.Tune = table.freeze({
	-- Its bells light this long after it drops.
	BURN_AFTER = 0.18,
	-- Charging: steam a second at full charge, and sparks dripping off its bells (on the charge squared).
	HISS = 22,
	DRIP = 18,
	-- Bursts: as its hatch lets go, as its bells light, and out of the hatch once its top is through it (BELCH_AT
	-- seconds after it drops: 10.4 studs of pod at the fall's 85 studs a second squared).
	HATCH = table.freeze({ Steam = 26 }),
	IGNITE = table.freeze({ Core = 1, Bars = 8, Ring = 1, Spray = 24, SprayShade = 11, Sparks = 14 }),
	-- The belch pours for BELCH_SECONDS at up to BELCH a second, thinning: thrown at once, every pixel was white-hot on
	-- the same frame and the lot bloomed into one ball.
	BELCH_AT = 0.46,
	BELCH = 55,
	BELCH_SECONDS = 0.35,
	BELCH_EMBERS = 12,
	-- Its jet: fire, its twin and its white-hot heart out of the bells, each this many a second, locked to it.
	JET = table.freeze({ Jet = 64, JetShade = 28, Heart = 18 }),
	-- Its tail, laid along the way it came: a piece of each layer every this many studs (so the tail is unbroken at any
	-- speed, as the Fireball's is), out of a box this wide.
	TAIL_SPACING = table.freeze({ Fire = 1.1, Shade = 2.4, Soot = 3.6, Embers = 5 }),
	TAIL_WIDTH = 3.4,
	-- Its ribbon: this wide, this long lived.
	RIBBON_WIDTH = 3.6,
	RIBBON_LIFE = 0.22,
	-- Its light (a flash at ignition settling to a glow that stays, VFX.md 86; at 0.8 with the hatch's it washed its
	-- own hull pale), and the hatch's flash from under it.
	LIGHT = 0.3,
	LIGHT_FLASH = 0.55,
	LIGHT_SETTLE = 0.35,
	LIGHT_RANGE = 28,
	HATCH_FLASH = 0.45,
	HATCH_FADE = 0.7,
	HATCH_RANGE = 30,
	-- As the pour ends, one cloud of soot rolls up out of the hole with its last embers and thins away: soot kept
	-- coming a second through 2.4 s read as the hole puffing again and again after the pods had gone.
	SMOKE = table.freeze({ Smoke = 7, Embers = 8 }),
})
local Tune = Launch.Tune

export type TLaunch = {
	-- On its bells (riding its Heart): what it throws and pours out of them.
	Bells: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Ribbon: Trail,
	Light: PointLight,
	-- Laid along the way it came: a box placed over each frame's way, and each of its emitters' studs between pieces.
	Tail: Part,
	TailEmitters: { [ParticleEmitter]: number },
	-- At its hatch: what comes out of the hole.
	Hatch: Attachment,
	HatchEmitters: { [string]: ParticleEmitter },
	HatchLight: PointLight,
	-- Where its bells were last frame (nil: not burning), and what has happened (IsOn: stepped since it last stopped).
	Last: Vector3?,
	IsOn: boolean,
	IsBurning: boolean,
	IsBelched: boolean,
	IsSmoked: boolean,
	-- Its lights' Brightness as last written.
	Glow: number,
	HatchGlow: number,
	-- Each Rate as last written.
	Rates: { [ParticleEmitter]: number },
}

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function colors(...: Color3): ColorSequence
	local list = { ... }
	local keys = table.create(#list)
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == Sprites.BLOCK then voxels.Dress(emitter) end
	if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.Rotation = NumberRange.new(0)
	emitter.SpreadAngle = Vector2.new(180, 180)
	emitter.Parent = parent
	return emitter
end

-- A square frame of `color` thrown open flat across its holder's Top: `from` to `to` studs, 70% of it in its first
-- quarter (VFX.md 30: a ring that grows in reads soft).
local function ringOf(name: string, parent: Instance, color: ColorSequence, from: number, to: number): ParticleEmitter
	local ring = newEmitter(name, Sprites.FATFRAME, parent)
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Size = numbers({ 0, from, 0.25, from + (to - from) * 0.7, 1, to })
	ring.Color = color
	return ring
end

-- What its bells throw and pour: the charge's drip, the ignition's burst, the jet.
local function bellsOf(bells: Attachment): { [string]: ParticleEmitter }
	local emitters: { [string]: ParticleEmitter } = {}

	local drip = newEmitter("Drip", Sprites.BLOCK, bells)
	drip.EmissionDirection = Enum.NormalId.Bottom
	drip.SpreadAngle = Vector2.new(50, 50)
	drip.Lifetime = NumberRange.new(0.3, 0.5)
	drip.Speed = NumberRange.new(3, 9)
	drip.Acceleration = Vector3.new(0, -40, 0)
	drip.Size = numbers({ 0, 0.55, 1, 0.2 })
	drip.Color = colors(Flame.Hot, Flame.Amber, Flame.Red)
	drip.LightEmission = 1
	drip.Brightness = 1.8
	emitters.Drip = drip

	-- The ignition, on its first frame: the heart, long bars of light, a square ring of fire flat under it, fire flung
	-- out and down, sparks.
	local core = newEmitter("Core", Sprites.BLOCK, bells)
	core.Lifetime = NumberRange.new(0.1, 0.12)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 11, 1, 0 })
	core.Color = colors(WHITE, Flame.Hot, Flame.Yellow)
	core.LightEmission = 1
	core.Brightness = 2
	core.ZOffset = 1
	emitters.Core = core

	local bars = newEmitter("Bars", Sprites.BLOCK, bells)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.EmissionDirection = Enum.NormalId.Bottom
	bars.SpreadAngle = Vector2.new(80, 80)
	bars.Squash = numbers({ 0, -3, 1, -3 })
	bars.Lifetime = NumberRange.new(0.08, 0.12)
	bars.Speed = NumberRange.new(60, 95)
	bars.Drag = 10
	bars.Size = numbers({ 0, 1.6, 1, 1.1 })
	bars.Transparency = numbers({ 0, 0.15, 1, 0.8 })
	bars.Color = colors(WHITE, Flame.Hot, Flame.Amber)
	bars.LightEmission = 1
	bars.Brightness = 2
	emitters.Bars = bars

	local ring = ringOf("Ring", bells, colors(Flame.Hot, Flame.Amber, Flame.Orange, Flame.Deep), 4, 20)
	ring.Lifetime = NumberRange.new(0.26, 0.3)
	ring.Transparency = numbers({ 0, 0.1, 0.5, 0.45, 1, 1 })
	ring.LightEmission = 1
	ring.Brightness = 1.6
	emitters.Ring = ring

	local spray: houseFire.TFire = {
		Size = 2.6,
		Life = NumberRange.new(0.3, 0.48),
		Speed = NumberRange.new(22, 42),
		Spread = 80,
		Direction = Enum.NormalId.Bottom,
		Rise = 2,
		Drag = 6,
	}
	emitters.Spray = houseFire.Tongue(newEmitter("Spray", Sprites.BLOCK, bells), spray)
	emitters.SprayShade = houseFire.Shade(newEmitter("SprayShade", Sprites.BLOCK, bells), spray)

	-- Thick glowing streaks flung out: gone while they still fly (VFX.md 69).
	local sparks = newEmitter("Sparks", Sprites.BLOCK, bells)
	sparks.Orientation = Enum.ParticleOrientation.VelocityParallel
	sparks.EmissionDirection = Enum.NormalId.Bottom
	sparks.SpreadAngle = Vector2.new(75, 75)
	sparks.Squash = numbers({ 0, -2.4, 1, -1.2 })
	sparks.Lifetime = NumberRange.new(0.3, 0.5)
	sparks.Speed = NumberRange.new(40, 70)
	sparks.Drag = 2.5
	sparks.Size = numbers({ 0, 0.9, 1, 0.4 })
	sparks.Color = colors(Flame.Hot, Flame.Yellow, Flame.Orange, Flame.Deep)
	sparks.LightEmission = 1
	sparks.Brightness = 2
	emitters.Sparks = sparks

	-- The jet: the house fire blasting out of the bells and its dark twin, locked to the pod so it stays one flame at
	-- any speed, and a white-hot heart flickering in its mouth.
	local jet: houseFire.TFire = {
		Size = 2.8,
		Life = NumberRange.new(0.1, 0.17),
		Speed = NumberRange.new(20, 34),
		Spread = 22,
		Direction = Enum.NormalId.Bottom,
		Rise = 0,
		Drag = 3,
	}
	local flame = houseFire.Tongue(newEmitter("Jet", Sprites.BLOCK, bells), jet)
	local shade = houseFire.Shade(newEmitter("JetShade", Sprites.BLOCK, bells), jet)
	flame.LockedToPart, shade.LockedToPart = true, true
	emitters.Jet, emitters.JetShade = flame, shade
	local heart = newEmitter("Heart", Sprites.BLOCK, bells)
	heart.Lifetime = NumberRange.new(0.05, 0.08)
	heart.Speed = NumberRange.new(0)
	-- Small and half light: bigger and wholly light, it stacked into a glowing ball over the pixels.
	heart.Size = numbers({ 0, 2.6, 1, 1.6 })
	heart.Transparency = numbers({ 0, 0.2, 1, 0.7 })
	heart.Color = colors(Flame.Hot, Flame.Yellow)
	heart.LightEmission = 0.6
	heart.Brightness = 1.6
	heart.LockedToPart = true
	heart.ZOffset = 0.5
	emitters.Heart = heart

	return emitters
end

-- What is laid along the way it came, from a box over each frame's way (Rates by its speed), each with its spacing.
local function tailOf(box: Part): { [ParticleEmitter]: number }
	local tail: houseFire.TFire = {
		Size = 3.1,
		Life = NumberRange.new(0.3, 0.48),
		Speed = NumberRange.new(0.5, 3),
		Spread = 180,
		Rise = 2,
		Drag = 4,
	}
	local fire = houseFire.Tongue(newEmitter("Tail", Sprites.BLOCK, box), tail)
	local shade = houseFire.Shade(newEmitter("TailShade", Sprites.BLOCK, box), tail)

	-- Soot left hanging down its chute, swelling as it thins: the way it went, still there after it is gone.
	local soot = houseFire.Soot(newEmitter("Soot", Sprites.PUFF, box), 6)
	soot.SpreadAngle = Vector2.new(180, 180)
	soot.Lifetime = NumberRange.new(1, 1.6)
	soot.Speed = NumberRange.new(0.5, 2)
	soot.Drag = 2
	soot.Acceleration = Vector3.new(0, 2, 0)
	soot.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })

	local embers = newEmitter("TailEmbers", Sprites.BLOCK, box)
	embers.Lifetime = NumberRange.new(0.6, 1)
	embers.Speed = NumberRange.new(2, 6)
	embers.Drag = 1.5
	embers.Size = numbers({ 0, 0.5, 0.7, 0.4, 1, 0 })
	embers.Color = colors(Flame.Hot, Flame.Amber, Flame.Red)
	embers.Transparency = numbers({ 0, 0, 0.3, 0.1, 0.4, 0.6, 0.5, 0, 0.75, 0.5, 1, 1 })
	embers.LightEmission = 1
	embers.Brightness = 1.8
	local spacing = Tune.TAIL_SPACING
	return { [fire] = spacing.Fire, [shade] = spacing.Shade, [soot] = spacing.Soot, [embers] = spacing.Embers }
end

-- What comes out of its hatch: steam along the floor (hissing as it charges, rolled out as the leaves let go; never a
-- square ring of it: that painted a pale square over the hall's floor), fire belched up after it, soot and embers.
local function hatchOf(hatch: Attachment): { [string]: ParticleEmitter }
	local emitters: { [string]: ParticleEmitter } = {}

	local steam = newEmitter("Steam", Sprites.PUFF, hatch)
	steam.Lifetime = NumberRange.new(0.45, 0.8)
	steam.Speed = NumberRange.new(9, 16)
	steam.Drag = 5
	steam.SpreadAngle = Vector2.new(180, 8)
	steam.EmissionDirection = Enum.NormalId.Front
	steam.RotSpeed = NumberRange.new(-60, 60)
	steam.Size = numbers({ 0, 1.2, 0.4, 2.8, 1, 3.8 })
	steam.Transparency = numbers({ 0, 0.3, 0.5, 0.65, 1, 1 })
	steam.Color = colors(Steam.Pale, Steam.Grey)
	steam.LightInfluence = 0.6
	emitters.Steam = steam

	local belch: houseFire.TFire = {
		Size = 2.8,
		Life = NumberRange.new(0.32, 0.52),
		Speed = NumberRange.new(10, 22),
		Spread = 32,
		Rise = 8,
		Drag = 2.5,
		Colors = houseFire.LATE_RAMP,
	}
	emitters.Belch = houseFire.Tongue(newEmitter("Belch", Sprites.BLOCK, hatch), belch)
	emitters.BelchShade = houseFire.Shade(newEmitter("BelchShade", Sprites.BLOCK, hatch), belch)

	local smoke = houseFire.Soot(newEmitter("Smoke", Sprites.PUFF, hatch), 6)
	smoke.SpreadAngle = Vector2.new(28, 28)
	smoke.Lifetime = NumberRange.new(1.3, 1.9)
	smoke.Speed = NumberRange.new(4, 9)
	emitters.Smoke = smoke

	local embers = newEmitter("Embers", Sprites.BLOCK, hatch)
	embers.EmissionDirection = Enum.NormalId.Top
	embers.SpreadAngle = Vector2.new(30, 30)
	embers.Lifetime = NumberRange.new(0.8, 1.4)
	embers.Speed = NumberRange.new(6, 14)
	embers.Drag = 1.5
	embers.Acceleration = Vector3.new(0, 3, 0)
	embers.Size = numbers({ 0, 0.45, 0.7, 0.35, 1, 0 })
	embers.Color = colors(Flame.Hot, Flame.Amber, Flame.Red)
	embers.Transparency = numbers({ 0, 0, 0.3, 0.1, 0.4, 0.6, 0.5, 0, 0.75, 0.5, 1, 1 })
	embers.LightEmission = 1
	embers.Brightness = 1.8
	emitters.Embers = embers
	return emitters
end

local function lightOf(parent: Instance, range: number): PointLight
	local light = Instance.new("PointLight")
	light.Color = Flame.Orange
	light.Range = range
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

-- A launch for the pod `rig` over its hatch (`hatch`, at the floor in the hole's middle), its tail's box under
-- `holder`.
function Launch.New(rig: dropPodRig.TRig, hatch: Attachment, holder: Instance): TLaunch
	local bells = Instance.new("Attachment")
	bells.Name = "Bells"
	bells.Position = dropPodRig.Points.Bell
	bells.Parent = rig.Heart

	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Position = dropPodRig.Points.Bell + Vector3.new(Tune.RIBBON_WIDTH / 2, 0, 0)
	b.Position = dropPodRig.Points.Bell - Vector3.new(Tune.RIBBON_WIDTH / 2, 0, 0)
	a.Parent, b.Parent = rig.Heart, rig.Heart
	-- Thick and glowing, white-hot at its head, gone before it settles (VFX.md 69).
	local ribbon = Instance.new("Trail")
	ribbon.Attachment0, ribbon.Attachment1 = a, b
	ribbon.FaceCamera = true
	ribbon.Lifetime = Tune.RIBBON_LIFE
	ribbon.MinLength = 0.2
	ribbon.LightEmission = 1
	ribbon.LightInfluence = 0
	ribbon.Brightness = 2
	ribbon.Color = colors(Flame.Hot, Flame.Yellow, Flame.Orange, Flame.Deep)
	ribbon.Transparency = numbers({ 0, 0, 0.6, 0.3, 1, 1 })
	ribbon.WidthScale = numbers({ 0, 1, 1, 0.15 })
	ribbon.Enabled = false
	ribbon.Parent = rig.Heart

	local box = Instance.new("Part")
	box.Name = "LaunchTail"
	box.Size = Vector3.one * Tune.TAIL_WIDTH
	box.Transparency = 1
	box.Anchored = true
	box.CanCollide = false
	box.CanQuery = false
	box.CanTouch = false
	box.CastShadow = false
	box.CFrame = rig.Frame
	box.Parent = holder

	return {
		Bells = bells,
		Emitters = bellsOf(bells),
		Ribbon = ribbon,
		Light = lightOf(bells, Tune.LIGHT_RANGE),
		Tail = box,
		TailEmitters = tailOf(box),
		Hatch = hatch,
		HatchEmitters = hatchOf(hatch),
		HatchLight = lightOf(hatch, Tune.HATCH_RANGE),
		Last = nil,
		IsOn = false,
		IsBurning = false,
		IsBelched = false,
		IsSmoked = false,
		Glow = 0,
		HatchGlow = 0,
		Rates = {},
	}
end

local function setRate(launch: TLaunch, emitter: ParticleEmitter, rate: number)
	local rounded = math.round(rate)
	if launch.Rates[emitter] == rounded then return end
	launch.Rates[emitter] = rounded
	emitter.Rate = rounded
	emitter.Enabled = rounded > 0
end

local function emitAll(emitters: { [string]: ParticleEmitter }, layers: { [string]: number }, at: Vector3)
	for name, count in layers do
		fxBudget.Emit(emitters[name], count, at)
	end
end

-- Its hatch's leaves let go under it: the air out of the hole, steam rolled out along the floor.
function Launch.Hatch(launch: TLaunch)
	emitAll(launch.HatchEmitters, Tune.HATCH, launch.Hatch.WorldPosition)
end

-- Its bells light at `at`: the burst, the jet on, its light flashing and the hatch lit from under.
local function ignite(launch: TLaunch, at: Vector3)
	launch.IsBurning = true
	launch.Last = at
	emitAll(launch.Emitters, Tune.IGNITE, at)
	local scale = fxBudget.Scale()
	for name, rate in Tune.JET :: { [string]: number } do
		setRate(launch, launch.Emitters[name], rate * scale)
	end
	setRate(launch, launch.Emitters.Drip, 0)
	launch.Ribbon:Clear()
	launch.Ribbon.Enabled = true
	launch.Light.Enabled = true
	launch.HatchLight.Enabled = true
end

-- One frame of its launch: `charge` (0 to 1) as it charges in its bay, `fallen` seconds since it let go (none yet: 0
-- or less), falling at `speed` studs a second.
function Launch.Step(launch: TLaunch, charge: number, fallen: number, speed: number)
	launch.IsOn = true
	local scale = fxBudget.Scale()
	if fallen <= 0 then
		setRate(launch, launch.HatchEmitters.Steam, Tune.HISS * charge * scale)
		setRate(launch, launch.Emitters.Drip, Tune.DRIP * charge * charge * scale)
		return
	end
	setRate(launch, launch.HatchEmitters.Steam, 0)
	if fallen < Tune.BURN_AFTER then return end
	local at = launch.Bells.WorldPosition
	if not launch.IsBurning then ignite(launch, at) end
	local age = fallen - Tune.BURN_AFTER

	-- The tail's box over the way it came since the last frame, each layer a piece every so many studs of it.
	local last = launch.Last or at
	local came = (at - last).Magnitude
	launch.Last = at
	if came > 1e-3 then
		launch.Tail.Size = Vector3.new(Tune.TAIL_WIDTH, came, Tune.TAIL_WIDTH)
		launch.Tail.CFrame = CFrame.new(last:Lerp(at, 0.5))
	end
	for emitter, spacing in launch.TailEmitters do
		setRate(launch, emitter, speed / spacing * scale)
	end

	-- Its light flashes and settles to a glow; the hatch's flash fades. Each in steps of 0.01, written on a change.
	local settle = math.clamp(age / Tune.LIGHT_SETTLE, 0, 1)
	local glow = math.round((Tune.LIGHT_FLASH + (Tune.LIGHT - Tune.LIGHT_FLASH) * settle) * 100) / 100
	if glow ~= launch.Glow then
		launch.Glow = glow
		launch.Light.Brightness = glow
	end
	local fade = math.max(1 - age / Tune.HATCH_FADE, 0)
	local hatchGlow = math.round(Tune.HATCH_FLASH * fade * fade * 100) / 100
	if hatchGlow ~= launch.HatchGlow then
		launch.HatchGlow = hatchGlow
		launch.HatchLight.Brightness = hatchGlow
		launch.HatchLight.Enabled = hatchGlow > 0
	end

	-- Its top through the hatch: fire poured up after it, then one cloud of smoke as the pour ends.
	local hatch = launch.HatchEmitters
	if fallen >= Tune.BELCH_AT and not launch.IsBelched then
		launch.IsBelched = true
		fxBudget.Emit(hatch.Embers, Tune.BELCH_EMBERS, launch.Hatch.WorldPosition)
	end
	local belch = if launch.IsBelched then 1 - math.clamp((fallen - Tune.BELCH_AT) / Tune.BELCH_SECONDS, 0, 1) else 0
	setRate(launch, hatch.Belch, Tune.BELCH * belch * scale)
	setRate(launch, hatch.BelchShade, Tune.BELCH * 0.45 * belch * scale)
	if fallen >= Tune.BELCH_AT + Tune.BELCH_SECONDS * 0.6 and not launch.IsSmoked then
		launch.IsSmoked = true
		emitAll(hatch, Tune.SMOKE, launch.Hatch.WorldPosition)
	end
end

-- All of it off: a launch that went nowhere, its pod back in its bay. What it threw fades where it is.
function Launch.Stop(launch: TLaunch)
	if not launch.IsOn then return end
	launch.IsOn = false
	for _, emitter in launch.Emitters do
		setRate(launch, emitter, 0)
	end
	for emitter in launch.TailEmitters do
		setRate(launch, emitter, 0)
	end
	for _, emitter in launch.HatchEmitters do
		setRate(launch, emitter, 0)
	end
	launch.Ribbon.Enabled = false
	launch.Light.Enabled = false
	launch.HatchLight.Enabled = false
	launch.Last = nil
	launch.IsBurning = false
	launch.IsBelched = false
	launch.IsSmoked = false
	launch.Glow = 0
	launch.HatchGlow = 0
end

return Launch
