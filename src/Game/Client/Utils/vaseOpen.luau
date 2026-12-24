-- A good bought out of the stall's vase (Assets/models/TraderRobot/goods/round5/vase): the vase squeezes and its cap is
-- blown off end over end, what is in it shoots up out of the jar's mouth, grows, stops facing its buyer in a fan of
-- light and is pulled into them (or handed to the hotbar: its order's `OnTaken` at its hang's end). The vase stays on its
-- pad: the cap comes down onto a fresh good and clacks shut, or, with none left, lands ajar on the dark, empty jar. The
-- stall's goods hand their vase over at the first buy (StallController/Goods), and one at rest again costs its good's turn;
-- the upgrade pod's open so as well, bigger and carried (upgradePodShow: `scale`, Move).
-- VFX.md 30, 68 and 69 for the layers: a first frame of its own, solid paint with unlit deep twins, beats a twentieth
-- of a second apart, streaks only while they fly, cubes for what hangs. Built in code from the house sprites.
local Workspace = game:GetService("Workspace")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local springStep = require(script.Parent.Parent.Parent.GlobalClient.Utils.springStep)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local BLOCK = "rbxassetid://89149759592651"
local FATFRAME = "rbxassetid://75984748419851"
local PUFF = "rbxassetid://137289777881204"
local RAY = "rbxassetid://127895582027365"
local WHITE = Color3.new(1, 1, 1)
local BLACK = Color3.new(0, 0, 0)
local UP = Vector3.yAxis
local TAU = 2 * math.pi
local GOLDEN = math.pi * (3 - math.sqrt(5))

local Tune = table.freeze({
	-- Squeezed to SQUEEZE_TO of its height for SQUEEZE seconds, then it goes: the vase kicked tall (KICK), ringing on a
	-- spring of STIFF rad a second at DAMP; a landing kicks it down (LAND_KICK), a fresh good up (FILL_KICK).
	SQUEEZE = 0.12,
	SQUEEZE_TO = 0.82,
	STIFF = 27,
	DAMP = 0.26,
	KICK = 5.2,
	LAND_KICK = -3.4,
	FILL_KICK = 1.6,
	-- The cap in the air: AIR seconds (it lands 0.3 s after GOOBER's snap, and 0.19 s before its good is in its buyer:
	-- two landings any closer are heard as one), HIGH studs up (over the good all the while it hangs, down
	-- behind it once it has gone) and BACK behind it, TURNS end over end and once about itself.
	AIR = 0.74,
	HIGH = 6.6,
	BACK = 1.7,
	TURNS = 2,
	-- The cap of one that is put away empty (ShutsEmpty): up off the jar just long enough for its good to be out, behind
	-- it, and shut again.
	SHORT_AIR = 0.32,
	SHORT_HIGH = 2.6,
	SHORT_BACK = 2.3,
	SHORT_TURNS = 1,
	-- Landed on a good: one small hop (HOP studs over HOP_SECONDS), then a rattle of RATTLE degrees dying at RATTLE_DIE.
	HOP = 0.24,
	HOP_SECONDS = 0.13,
	RATTLE = 5,
	RATTLE_HZ = 8,
	RATTLE_DIE = 11,
	-- Landed on an empty jar: propped AJAR degrees open toward the shoppers, rocking ROCK degrees more.
	AJAR = 35,
	ROCK = 15,
	-- The good, from the pop: up to RISE_UP over its place and FORWARD to its buyer over RISE, GROW of its size, WHIRL turns
	-- unwinding as it comes to face them; let go HANG after the pop, its last WIND of that a breath back; pulled in over
	-- PULL, bowed BOW up, to SHRINK of its size.
	RISE = 0.27,
	RISE_UP = 3.5,
	FORWARD = 1.4,
	GROW = 2.2,
	WHIRL = 2.4,
	WHIRL_DIE = 8,
	HANG = 0.62,
	WIND = 0.11,
	WIND_BACK = 0.45,
	PULL = 0.3,
	BOW = 1.7,
	SHRINK = 0.4,
	-- A fresh good comes REFILL after the buy (GOOBER's snap, Clips' Snap), out of nothing over FILL, turning in; at rest it
	-- turns SPIN rad a second and bobs BOB studs at BOB_HZ (as Goods' own).
	REFILL = 0.4167,
	FILL = 0.3,
	SPIN = 0.6,
	BOB = 0.07,
	BOB_HZ = 0.6,
	-- Shut (or ajar) this long, it can be bought from again.
	READY = 0.2,
	-- Its spring is still once this near its rest, and all of it this long after its cap landed.
	STILL = 0.002,
	STILL_SECONDS = 1.2,
	-- The fan of rays behind it: RAYS, each to RAY_LONG studs, opening as it stops and drawn in as it winds up.
	RAYS = 11,
	RAY_WIDE = NumberRange.new(0.3, 0.95),
	RAY_LONG = NumberRange.new(3, 5.8),
	RAY_TURN = 0.7,
	-- The jar's light let out: a shaft SHAFT studs up, SHAFT_WIDE across, gone in SHAFT_SECONDS.
	SHAFT = 8,
	SHAFT_WIDE = 1.5,
	SHAFT_SECONDS = 0.34,
	-- Its light: a flash (VFX.md 86) spreading as it dies.
	FLASH = 0.8,
	FLASH_SECONDS = 0.42,
	RANGE = NumberRange.new(13, 20),
	-- The tint of an empty jar's lights, and of one waiting for a fresh good.
	DARK = 0.2,
	WAITING = 0.55,
	-- What a pop throws is kept this long, for the last of it to drain.
	LINGER = 1.8,
})
-- The cap in the vase's own frame: where it sits on the jar, its middle, and the back edge it stands ajar on.
local SEAT = 2.55
local HEART = Vector3.new(0, 3.05, 0)
local HINGE = Vector3.new(0, SEAT, 1)
local CAPS = table.freeze({ Cap = true, Jewel = true })
local LIT = table.freeze({ Glass = true, Light = true, Jewel = true })

type TPiece = {
	Part: BasePart,
	Offset: CFrame,
	Size: Vector3,
	IsCap: boolean,
	Look: SurfaceAppearance?,
}

-- What the jar throws, by the seconds since the pop: each layer's count.
type TBeat = { At: number, Layers: { [string]: number } }
local BURST: { TBeat } = table.freeze({
	{ At = 0, Layers = { Core = 1, Bars = 5, BarsDeep = 2 } } :: TBeat,
	{ At = 0.03, Layers = { RingUnder = 1, Ring = 1, Streaks = 9 } } :: TBeat,
	{ At = 0.05, Layers = { Cubes = 17, CubesDeep = 8, Breath = 7 } } :: TBeat,
	{ At = 0.09, Layers = { RingUp = 1 } } :: TBeat,
	{ At = 0.15, Layers = { Glints = 8 } } :: TBeat,
})

-- A ray of the fan: its way out of the middle, how long it is and how far out it was last written.
type TRay = { Beam: Beam, Tip: Attachment, Way: Vector3, Long: number, Reach: number }

-- What one opening throws: parts of its own, lent to it by its colour and back in `idle` once they have drained (making one
-- is most of what an opening costs).
type TKit = {
	Key: string,
	Mouth: Part,
	Bursts: { [string]: ParticleEmitter },
	Shaft: { Beam },
	Light: PointLight,
	Fan: Part,
	Rays: { TRay },
	-- The next of BURST to throw, whether its light and shaft are still on, and when it has drained.
	Next: number,
	IsLit: boolean,
	EndsAt: number,
	-- The good it threw, kept unseen while its trail fades.
	Spent: BasePart?,
}

-- One bought out of it: it flies to `Target` (read each frame) and `OnTaken` runs as it gets there with its longest side
-- then. IsHanded: it is let go where it hangs instead (`OnTaken` there: the hotbar's picture carries it on), its model kept
-- until a later frame in which `HasDrawn`, as the HUD draws less often than the world on a phone. OnOpen runs as the vase
-- begins to open for it. Fresh makes the good that takes its place (nil: that was the last).
export type TOrder = {
	Target: () -> Vector3?,
	IsHanded: boolean,
	HasDrawn: (() -> boolean)?,
	OnOpen: (() -> ())?,
	OnTaken: (at: Vector3, size: number) -> (),
	Fresh: (() -> BasePart)?,
}

-- A good on its way from the jar to its buyer.
type TFlight = {
	Body: BasePart,
	Size: Vector3,
	SizeShown: number,
	From: Vector3,
	Hover: Vector3,
	PoppedAt: number,
	LetGo: Vector3?,
	Last: Vector3,
	Kit: TKit,
	-- Behind it as it goes into a body (nil: it is handed over).
	Trail: Trail?,
	Order: TOrder,
	-- Handed over, its model waiting for its picture.
	IsTaken: boolean,
}

-- A piece of a vase as it is given: where it stands over the foot, its size and its clearness (kept as it is).
export type TPart = { Part: BasePart, Offset: CFrame, Size: Vector3, Transparency: number }

export type TVase = {
	-- Its own clock: vases of two owners are stepped apart.
	Clock: number,
	Foot: CFrame,
	-- How many times the stall's size it is (its pieces, their places and its middle are given at that size).
	Scale: number,
	-- Moved since its pieces were last written.
	HasMoved: boolean,
	Tint: Color3,
	Middle: number,
	Pieces: { TPiece },
	-- What stands in it now (nil: empty), and when it came in.
	Inside: BasePart?,
	InsideSize: Vector3,
	InsideShown: number,
	FilledAt: number,
	-- Its good's turn about its up, and where its bob is (radians both).
	Turn: number,
	Sway: number,
	-- Its height as the spring rings, and as last written.
	Tall: number,
	Speed: number,
	TallShown: number,
	-- The squeeze's start, the pop, when the cap landed (nil: not yet).
	OpenedAt: number?,
	PoppedAt: number?,
	LandedAt: number?,
	IsAjar: boolean,
	-- With no fresh good its cap shuts it at once, for its owner to put it away (false: it stands ajar); whether this
	-- opening is such a one.
	ShutsEmpty: boolean,
	IsShort: boolean,
	HasHopped: boolean,
	LevelShown: number,
	-- The cap's frame as last written.
	CapShown: CFrame?,
	-- Those bought and waiting for it to be shut again, the one it is squeezed for, and the one whose place is still empty.
	Orders: { TOrder },
	Order: TOrder?,
	Owing: TOrder?,
	-- Its pieces are its good's again (Release): only what has left it is still drawn.
	IsReleased: boolean,
	Flight: TFlight?,
	Kits: { TKit },
}

local vaseOpen = {}

-- From a buy to its good reaching its buyer, or being let go for the hotbar, seconds.
vaseOpen.TAKEN = Tune.SQUEEZE + Tune.HANG + Tune.PULL
vaseOpen.HANDED = Tune.SQUEEZE + Tune.HANG

-- Told each beat as it happens (its sound's hook), `isHanded` whether its good goes to the hotbar: "Squeeze", "Pop"
-- ("PopShort": its cap is back at once), "LetGo", "Taken", "Filled", "Shut", "Hop", "Ajar".
vaseOpen.OnBeat = nil :: ((beat: string, at: Vector3, isHanded: boolean) -> ())?

local random = Random.new()
local particles = scaledEmitters.New()
local folder: Folder? = nil
local idle: { [string]: { TKit } } = {}

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

-- `list` spread over a life, or each at the share named before it.
local function ramp(points: { any }): ColorSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = ColorSequenceKeypoint.new(points[i], points[i + 1])
	end
	return ColorSequence.new(keys)
end

-- A hue's deep tone: its own hue, fuller and darker (a warm one turned toward red, so gold cools to bronze, never olive).
local function deepOf(color: Color3, value: number): Color3
	local h, s, v = color:ToHSV()
	if h > 0.05 and h < 0.18 then
		h -= (h - 0.03) * 0.45
	end
	return Color3.fromHSV(h, math.min(s * 1.2, 1), v * value)
end

local function outBack(t: number, over: number): number
	local u = math.clamp(t, 0, 1) - 1
	return 1 + (over + 1) * u * u * u + over * u * u
end

local function smooth(t: number): number
	local u = math.clamp(t, 0, 1)
	return u * u * (3 - 2 * u)
end

local function easeOut(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

local function folderOf(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "VaseOpen"
	made.Parent = Workspace
	folder = made
	return made
end

local function newPart(name: string, at: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = Vector3.one * 0.2
	part.Transparency = 1
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.CFrame = at
	part.Parent = parent
	return part
end

local function newEmitter(name: string, texture: string, parent: Instance, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == BLOCK and not props.Orientation and not props.IsFlat then voxels.Dress(emitter) end
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.LightInfluence = 0
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.SpreadAngle = Vector2.new(180, 180)
	for key, value in props do
		if key ~= "IsFlat" then (emitter :: any)[key] = value end
	end
	if texture == PUFF then houseFire.Sheet(emitter) end
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- Everything one opening throws, off the jar's mouth: named by its beat in `pop`.
local function newBursts(mouth: Part, tint: Color3): { [string]: ParticleEmitter }
	local pale, deep, dark = tint:Lerp(WHITE, 0.6), deepOf(tint, 0.62), deepOf(tint, 0.36)
	local along, across = Enum.ParticleOrientation.VelocityParallel, Enum.ParticleOrientation.VelocityPerpendicular
	local painted = ramp({ 0, WHITE, 0.12, pale, 0.35, tint, 0.75, deep, 1, dark })
	local shaded = ramp({ 0, deep, 1, dark })
	local bursts = {}
	local function add(name: string, texture: string, props: { [string]: any })
		bursts[name] = newEmitter(name, texture, mouth, props)
	end

	-- The first frame: a white heart and a few long bars up out of the jar, two of them dark.
	add("Core", BLOCK, {
		IsFlat = true,
		Lifetime = NumberRange.new(0.09, 0.1),
		Speed = NumberRange.new(0),
		Size = numbers({ 0, 3.4, 1, 0 }),
		Color = ramp({ 0, WHITE, 0.4, pale, 1, tint }),
		LightEmission = 1,
		Brightness = 2,
	})
	-- Let go: a wink of light where it hung.
	add("Wink", BLOCK, {
		IsFlat = true,
		Lifetime = NumberRange.new(0.08, 0.09),
		Speed = NumberRange.new(0),
		Size = numbers({ 0, 2.2, 1, 0 }),
		Color = ramp({ 0, pale, 1, tint }),
		LightEmission = 1,
		Brightness = 1.4,
	})
	local function bars(name: string, color: Color3, lit: number, bright: number)
		add(name, BLOCK, {
			Orientation = along,
			SpreadAngle = Vector2.new(58, 58),
			Squash = numbers({ 0, -3.8, 1, -3.8 }),
			Lifetime = NumberRange.new(0.05, 0.075),
			Speed = NumberRange.new(80, 130),
			Drag = 14,
			Size = numbers({ 0, 1.15, 1, 0.8 }),
			Color = ColorSequence.new(color),
			LightEmission = lit,
			Brightness = bright,
		})
	end
	bars("Bars", pale, 1, 2)
	bars("BarsDeep", deep, 0, 1)
	-- Square rings lying on the mouth: one thrown open, one puffed up after it, a deep one under them.
	local function ring(
		name: string,
		life: number,
		speed: number,
		sizes: { number },
		clear: { number },
		color: ColorSequence,
		lit: number
	)
		add(name, FATFRAME, {
			Orientation = across,
			SpreadAngle = Vector2.zero,
			Lifetime = NumberRange.new(life),
			Speed = NumberRange.new(speed),
			Drag = 5,
			Size = numbers(sizes),
			Transparency = numbers(clear),
			Color = color,
			LightEmission = lit,
			Brightness = 1.4,
		})
	end
	ring("RingUnder", 0.3, 0.01, { 0, 2, 0.3, 3.8, 1, 4.6 }, { 0, 0.45, 0.6, 0.65, 1, 1 }, ColorSequence.new(deep), 0)
	ring(
		"Ring",
		0.24,
		0.02,
		{ 0, 1.8, 0.25, 3.4, 1, 4.2 },
		{ 0, 0, 0.5, 0.3, 1, 1 },
		ramp({ 0, WHITE, 0.3, pale, 1, tint }),
		0.6
	)
	ring(
		"RingUp",
		0.34,
		17,
		{ 0, 1.7, 0.35, 2.9, 1, 3.6 },
		{ 0, 0.1, 0.55, 0.35, 1, 1 },
		ramp({ 0, pale, 0.5, tint, 1, deep }),
		0.5
	)
	-- The fountain: cubes of its colour up out of the jar and over its sides, a third of them deep and unlit.
	local function cubes(name: string, color: ColorSequence, lit: number, bright: number)
		add(name, BLOCK, {
			-- Behind the good, and wide: what stands in front of it hides what was bought.
			ZOffset = -1.5,
			SpreadAngle = Vector2.new(50, 50),
			Lifetime = NumberRange.new(0.6, 1),
			Speed = NumberRange.new(14, 26),
			Acceleration = Vector3.new(0, -52, 0),
			Size = numbers({ 0, 0.7, 0.2, 0.95, 0.75, 0.8, 1, 0 }),
			Color = color,
			LightEmission = lit,
			Brightness = bright,
		})
	end
	cubes("Cubes", painted, 0.45, 1.3)
	cubes("CubesDeep", shaded, 0, 1)
	-- Streaks, gone while they still fly.
	add("Streaks", BLOCK, {
		Orientation = along,
		SpreadAngle = Vector2.new(48, 48),
		Squash = numbers({ 0, -2.6, 1, -1.6 }),
		Lifetime = NumberRange.new(0.2, 0.32),
		Speed = NumberRange.new(24, 40),
		Drag = 2.5,
		Size = numbers({ 0, 0.95, 0.6, 0.8, 1, 0.2 }),
		Color = ramp({ 0, WHITE, 0.4, pale, 1, tint }),
		LightEmission = 1,
		Brightness = 2,
	})
	-- What the pressure in it breathes out, low round the mouth, once.
	add("Breath", PUFF, {
		SpreadAngle = Vector2.new(82, 82),
		Lifetime = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(6, 13),
		Drag = 6,
		Size = numbers({ 0, 0.7, 0.3, 1.5, 1, 2.1 }),
		Transparency = numbers({ 0, 0.35, 0.4, 0.6, 1, 1 }),
		Rotation = NumberRange.new(0, 360),
		Color = ramp({ 0, tint:Lerp(WHITE, 0.8), 1, tint:Lerp(WHITE, 0.45) }),
		LightInfluence = 0.6,
	})
	-- Points left twinkling where it burst.
	add("Glints", BLOCK, {
		Lifetime = NumberRange.new(0.6, 1.05),
		Speed = NumberRange.new(3, 10),
		Drag = 3,
		Acceleration = Vector3.new(0, 1.5, 0),
		Size = numbers({ 0, 0, 0.15, 0.36, 0.7, 0.28, 1, 0 }),
		Color = ramp({ 0, pale, 0.3, tint, 1, deep }),
		LightEmission = 0.5,
		Brightness = 1.6,
	})
	-- The cap's landing: chips of light struck out flat from under it, one ring, a spark on the jewel.
	add("Chips", BLOCK, {
		SpreadAngle = Vector2.new(88, 88),
		Lifetime = NumberRange.new(0.25, 0.42),
		Speed = NumberRange.new(9, 15),
		Drag = 6,
		Acceleration = Vector3.new(0, -26, 0),
		Size = numbers({ 0, 0.6, 0.6, 0.5, 1, 0 }),
		Color = painted,
		LightEmission = 0.45,
		Brightness = 1.3,
	})
	ring(
		"RingShut",
		0.2,
		0.01,
		{ 0, 2.4, 0.35, 3.4, 1, 3.9 },
		{ 0, 0.05, 0.5, 0.4, 1, 1 },
		ramp({ 0, WHITE, 0.4, pale, 1, tint }),
		0.6
	)
	return bursts
end

local function newBeam(a: Attachment, b: Attachment, parent: Instance, color: ColorSequence, lit: number): Beam
	local beam = Instance.new("Beam")
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = lit
	beam.Color = color
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function newPoint(parent: Instance, at: Vector3): Attachment
	local point = Instance.new("Attachment")
	point.Position = at
	point.Parent = parent
	return point
end

local function newKit(tint: Color3): TKit
	local parent = folderOf()
	local pale = tint:Lerp(WHITE, 0.6)
	local mouth = newPart("Mouth", CFrame.identity, parent)

	local light = Instance.new("PointLight")
	light.Color = tint
	light.Shadows = false
	light.Enabled = false
	light.Parent = mouth

	local foot, top = newPoint(mouth, UP * -1.6), newPoint(mouth, UP * Tune.SHAFT)
	-- Paint in its colour round a narrow bright core: light alone goes white over the sky.
	local stroke = newBeam(foot, top, mouth, ColorSequence.new(tint), 0.15)
	stroke.Transparency = numbers({ 0, 0.1, 0.45, 0.4, 1, 1 })
	local core = newBeam(foot, top, mouth, ColorSequence.new(pale), 1)
	core.Transparency = numbers({ 0, 0, 0.5, 0.35, 1, 1 })
	core.ZOffset = 0.05

	local fan = newPart("Fan", CFrame.identity, parent)
	local heart = newPoint(fan, Vector3.zero)
	local rayColor = ColorSequence.new(tint:Lerp(WHITE, 0.2))
	local rayClear = numbers({ 0, 0.75, 0.22, 0.15, 0.6, 0.45, 1, 1 })
	local rays = table.create(Tune.RAYS)
	for index = 1, Tune.RAYS do
		local tip = newPoint(fan, Vector3.zero)
		local beam = newBeam(heart, tip, fan, rayColor, 0.35)
		local wide = Tune.RAY_WIDE.Min + (Tune.RAY_WIDE.Max - Tune.RAY_WIDE.Min) * random:NextNumber() ^ 2
		beam.Width0, beam.Width1 = wide, wide * 1.3
		beam.Texture = RAY
		beam.TextureMode = Enum.TextureMode.Stretch
		beam.Transparency = rayClear
		beam.Brightness = 2.6
		local bearing = index * GOLDEN
		rays[index] = {
			Beam = beam,
			Tip = tip,
			Way = Vector3.new(math.cos(bearing), math.sin(bearing), 0),
			Long = random:NextNumber(Tune.RAY_LONG.Min, Tune.RAY_LONG.Max),
			Reach = 0,
		}
	end

	return {
		Key = tint:ToHex(),
		Mouth = mouth,
		Bursts = newBursts(mouth, tint),
		Shaft = { stroke, core },
		Light = light,
		Fan = fan,
		Rays = rays,
		Next = 1,
		IsLit = false,
		EndsAt = math.huge,
		Spent = nil,
	}
end

-- A kit in `tint` for an opening at `mouth`: one that has drained, or a new one.
local function lendKit(tint: Color3, mouth: Vector3): TKit
	local waiting = idle[tint:ToHex()]
	local kit = (if waiting then table.remove(waiting) else nil) or newKit(tint)
	kit.Mouth.CFrame = CFrame.new(mouth)
	kit.Next, kit.EndsAt = 1, math.huge
	return kit
end

-- Its shaft and its light on or off.
local function setLit(kit: TKit, isLit: boolean)
	if kit.IsLit == isLit then return end
	kit.IsLit = isLit
	kit.Light.Enabled = isLit
	for _, beam in kit.Shaft do
		beam.Enabled = isLit
	end
end

-- Its fan open by `share` (0: put away), a ray written only as it moves.
local function openFan(kit: TKit, share: number)
	for _, ray in kit.Rays do
		local reach = math.round(ray.Long * share * 20) / 20
		if reach == ray.Reach then continue end
		local isOut = reach > 0
		if isOut ~= (ray.Reach > 0) then ray.Beam.Enabled = isOut end
		ray.Reach = reach
		ray.Tip.Position = ray.Way * reach
	end
end

-- Drained: put away for the next opening in its colour.
local function returnKit(kit: TKit)
	setLit(kit, false)
	openFan(kit, 0)
	local spent = kit.Spent
	if spent then spent:Destroy() end
	kit.Spent = nil
	local waiting = idle[kit.Key] or {}
	idle[kit.Key] = waiting
	table.insert(waiting, kit)
end

local function destroyKit(kit: TKit)
	for _, emitter in kit.Bursts do
		scaledEmitters.Remove(particles, emitter)
	end
	if kit.Spent then kit.Spent:Destroy() end
	kit.Mouth:Destroy()
	kit.Fan:Destroy()
end

-- What an opening in `tint` throws made ahead of the first, so the buy itself makes nothing.
function vaseOpen.Warm(tint: Color3)
	local waiting = idle[tint:ToHex()]
	if not waiting or #waiting == 0 then returnKit(newKit(tint)) end
end

local function newTrail(body: BasePart, tint: Color3): Trail
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = newPoint(body, UP * 0.42), newPoint(body, UP * -0.42)
	trail.FaceCamera = true
	trail.Lifetime = 0.2
	trail.MinLength = 0.05
	trail.LightEmission = 0.5
	trail.Color = ramp({ 0, tint:Lerp(WHITE, 0.35), 0.4, tint, 1, deepOf(tint, 0.62) })
	trail.Transparency = numbers({ 0, 0.1, 0.6, 0.35, 1, 1 })
	trail.WidthScale = numbers({ 0, 1, 1, 0 })
	trail.Enabled = false
	trail.Parent = body
	return trail
end

local function tell(beat: string, at: Vector3, isHanded: boolean?)
	local hook = vaseOpen.OnBeat
	if hook then hook(beat, at, isHanded == true) end
end

local function longest(size: Vector3): number
	return math.max(size.X, size.Y, size.Z)
end

local function throw(kit: TKit, layer: string, count: number, at: CFrame?)
	if at then kit.Mouth.CFrame = at end
	fxBudget.Emit(kit.Bursts[layer], count, kit.Mouth.Position)
end

-- Where its good stands in it, and where its cap sits on it.
local function middleOf(vase: TVase): Vector3
	return vase.Foot * Vector3.new(0, vase.Middle, 0)
end

local function mouthOf(vase: TVase): Vector3
	return vase.Foot * Vector3.new(0, SEAT * vase.Scale, 0)
end

-- The vase standing at `foot` with `inside` in it: `pieces` are its MeshParts, each with its place over the foot,
-- `middle` its good's height, `turn` and `sway` where its good's turn and bob are now, `scale` how many times the stall's
-- size all of it is (1 when nil).
function vaseOpen.New(
	foot: CFrame,
	tint: Color3,
	pieces: { TPart },
	inside: BasePart,
	middle: number,
	turn: number,
	sway: number,
	scale: number?
): TVase
	local made = table.create(#pieces)
	for index, piece in pieces do
		local part = piece.Part
		made[index] = {
			Part = part,
			Offset = piece.Offset,
			Size = piece.Size,
			IsCap = CAPS[part.Name] == true,
			Look = if LIT[part.Name] then part:FindFirstChildWhichIsA("SurfaceAppearance") else nil,
		}
	end
	return {
		Clock = 0,
		Foot = foot,
		Scale = scale or 1,
		HasMoved = false,
		Tint = tint,
		Middle = middle,
		Pieces = made,
		Inside = inside,
		InsideSize = inside.Size,
		InsideShown = 1,
		FilledAt = -math.huge,
		Turn = turn,
		Sway = sway,
		Tall = 1,
		Speed = 0,
		TallShown = 0,
		OpenedAt = nil,
		PoppedAt = nil,
		LandedAt = nil,
		IsAjar = false,
		ShutsEmpty = false,
		IsShort = false,
		HasHopped = false,
		LevelShown = -1,
		CapShown = nil,
		Orders = {},
		Order = nil,
		Owing = nil,
		IsReleased = false,
		Flight = nil,
		Kits = {},
	}
end

-- Whether it stands full and shut, with none of its goods in the air.
local function isReady(vase: TVase): boolean
	if not vase.Inside or vase.Order or vase.Flight then return false end
	local landed = vase.LandedAt
	return vase.OpenedAt == nil or (landed ~= nil and vase.Clock - landed >= Tune.READY)
end

-- The first order waiting, if it can open for it now.
local function begin(vase: TVase)
	local order = vase.Orders[1]
	if not order or not isReady(vase) then return end
	table.remove(vase.Orders, 1)
	vase.OpenedAt, vase.PoppedAt, vase.LandedAt = vase.Clock, nil, nil
	vase.IsAjar, vase.HasHopped, vase.IsShort = false, false, false
	vase.Order = order
	table.insert(vase.Kits, lendKit(vase.Tint, mouthOf(vase)))
	tell("Squeeze", vase.Foot.Position, order.IsHanded)
	if order.OnOpen then order.OnOpen() end
end

-- Bought: it opens for `order`, at once or as soon as it is shut again.
function vaseOpen.Open(vase: TVase, order: TOrder)
	table.insert(vase.Orders, order)
	begin(vase)
end

-- It stands at `foot` from now on (one that is carried), its cap in the air and what is in it with it.
function vaseOpen.Move(vase: TVase, foot: CFrame)
	if vase.Foot == foot then return end
	vase.Foot = foot
	vase.HasMoved = true
end

-- Whether it is opening, or has an order waiting: not to be bought from yet (a last one's stays so until it stands ajar).
function vaseOpen.IsOpening(vase: TVase): boolean
	if vase.Order or #vase.Orders > 0 then return true end
	local landed = vase.LandedAt
	return vase.OpenedAt ~= nil and (landed == nil or vase.Clock - landed < Tune.READY)
end

-- Its pieces and what is in it are its owner's again, as they stand now. A good already in the air flies on; one bought and
-- not out yet is its buyer's at once.
function vaseOpen.Release(vase: TVase)
	if vase.IsReleased then return end
	vase.IsReleased = true
	local at = middleOf(vase)
	local size = longest(vase.InsideSize)
	local order = vase.Order
	vase.Order, vase.Owing = nil, nil
	if order then order.OnTaken(at, size) end
	for _, waiting in vase.Orders do
		waiting.OnTaken(at, size)
	end
	table.clear(vase.Orders)
end

-- Whether a released one has nothing of its own left to draw.
function vaseOpen.IsDone(vase: TVase): boolean
	return vase.IsReleased and not vase.Flight and #vase.Kits == 0
end

-- A fresh good for it: out of nothing in the jar, for the cap to come down on.
local function refill(vase: TVase, inside: BasePart)
	vase.Inside, vase.InsideSize, vase.InsideShown, vase.FilledAt = inside, inside.Size, 0, vase.Clock
	vase.Speed += Tune.FILL_KICK
	local middle = middleOf(vase)
	local kit = vase.Kits[#vase.Kits]
	if kit then throw(kit, "Glints", 12, CFrame.new(middle)) end
	tell("Filled", middle)
end

-- It goes: the cap off, the good up, and what the jar held in after it, a beat at a time.
local function pop(vase: TVase)
	local body, order = vase.Inside, vase.Order
	local kit = vase.Kits[#vase.Kits]
	if not body or not order or not kit then return end
	vase.PoppedAt, vase.Order, vase.Owing, vase.Inside = vase.Clock, nil, order, nil
	vase.Speed = Tune.KICK
	local hover = vase.Foot * Vector3.new(0, vase.Middle + Tune.RISE_UP, -Tune.FORWARD)
	vase.Flight = {
		Body = body,
		Size = vase.InsideSize,
		SizeShown = 1,
		From = middleOf(vase),
		Hover = hover,
		PoppedAt = vase.Clock,
		LetGo = nil,
		Last = hover,
		Kit = kit,
		Trail = if order.IsHanded then nil else newTrail(body, vase.Tint),
		Order = order,
		IsTaken = false,
	}
	setLit(kit, true)
	-- Nothing is coming to take its place, and its owner puts it away: the cap is back at once.
	vase.IsShort = vase.ShutsEmpty and order.Fresh == nil
	tell(if vase.IsShort then "PopShort" else "Pop", kit.Mouth.Position, order.IsHanded)
end

-- The cap `since` seconds after it was blown off, in the vase's frame: about its own middle in the air, about its back
-- edge once it stands ajar.
local function capAt(vase: TVase): CFrame
	local popped = vase.PoppedAt
	local dip = SEAT * (vase.Tall - 1)
	if not popped then return CFrame.new(0, dip, 0) end
	local landed = vase.LandedAt
	if not landed then
		local isShort = vase.IsShort
		local u = (vase.Clock - popped) / (if isShort then Tune.SHORT_AIR else Tune.AIR)
		local high = if isShort then Tune.SHORT_HIGH else Tune.HIGH
		local back = if isShort then Tune.SHORT_BACK else Tune.BACK
		local turns = if isShort then Tune.SHORT_TURNS else Tune.TURNS
		local last = if vase.Inside or isShort then 0 else math.rad(Tune.AJAR + Tune.ROCK)
		local home = HINGE + CFrame.Angles(last, 0, 0) * (HEART - HINGE)
		local on = math.max(1 - u * 8, 0) + math.max(u * 10 - 9, 0)
		local at = HEART:Lerp(home, u)
			+ UP * (high * 4 * u * (1 - u) + dip * on)
			+ Vector3.zAxis * (back * math.sin(math.pi * u))
		return CFrame.new(at)
			* CFrame.Angles(u * (turns * TAU + last), 0, 0)
			* CFrame.Angles(0, u * TAU, 0)
			* CFrame.new(-HEART)
	end
	local since = vase.Clock - landed
	if vase.IsAjar then
		local angle = Tune.AJAR + Tune.ROCK * math.exp(-since * 8) * math.cos(since * TAU * 4.5)
		return CFrame.new(0, dip, 0) * CFrame.new(HINGE) * CFrame.Angles(math.rad(angle), 0, 0) * CFrame.new(-HINGE)
	end
	local v = since / Tune.HOP_SECONDS
	local seat = CFrame.new(0, SEAT + dip, 0)
	if v < 1 then
		return seat
			* CFrame.new(0, Tune.HOP * 4 * v * (1 - v), 0)
			* CFrame.Angles(math.rad(6) * math.sin(math.pi * v), 0, math.rad(5) * math.sin(math.pi * v))
			* CFrame.new(0, -SEAT, 0)
	end
	-- A lid set down: its tilt runs round it as it dies.
	local after = since - Tune.HOP_SECONDS
	local tilt = math.rad(Tune.RATTLE) * math.exp(-after * Tune.RATTLE_DIE) * math.min(after * 30, 1)
	if tilt < 0.0005 then return CFrame.new(0, dip, 0) end
	local way = after * TAU * Tune.RATTLE_HZ
	return seat
		* CFrame.new(0, math.sin(tilt), 0)
		* CFrame.fromAxisAngle(Vector3.new(math.cos(way), 0, math.sin(way)), tilt)
		* CFrame.new(0, -SEAT, 0)
end

-- How lit the jar is: whiter than its tint above 1, dark under it.
local function levelOf(vase: TVase): number
	local popped = vase.PoppedAt
	local opened = vase.OpenedAt
	if not opened then return 1 end
	if not popped then return 1 + 0.9 * (vase.Clock - opened) / Tune.SQUEEZE end
	local filled = vase.Clock - vase.FilledAt
	if vase.Inside then return 1 + 0.8 * math.max(1 - filled / 0.35, 0) end
	local since = vase.Clock - popped
	local landed = vase.LandedAt
	if landed and vase.IsAjar then
		-- Its lights fail: two blinks, then out.
		local t = vase.Clock - landed
		if t > 0.34 then return Tune.DARK end
		return if (t > 0.06 and t < 0.12) or (t > 0.19 and t < 0.25) then Tune.DARK else Tune.WAITING
	end
	return Tune.WAITING + (1.9 - Tune.WAITING) * math.max(1 - since / 0.4, 0) ^ 2
end

-- Nothing of it moves but what stands in it.
local function isStill(vase: TVase): boolean
	if vase.HasMoved or vase.LevelShown < 0 or vase.TallShown ~= 1 or vase.Orders[1] then return false end
	if vase.Tall ~= 1 or vase.Speed ~= 0 then return false end
	local landed = vase.LandedAt
	return vase.OpenedAt == nil or (landed ~= nil and vase.Clock - landed > Tune.STILL_SECONDS)
end

-- Its height, ringing on its spring.
local function stepSpring(vase: TVase, dt: number)
	local isSqueezed = vase.Order ~= nil
	vase.Tall, vase.Speed = springStep(
		vase.Tall,
		vase.Speed,
		if isSqueezed then Tune.SQUEEZE_TO else 1,
		Tune.STIFF,
		if isSqueezed then 0.8 else Tune.DAMP,
		dt
	)
	if not isSqueezed and math.abs(vase.Tall - 1) < Tune.STILL and math.abs(vase.Speed) < Tune.STILL * Tune.STIFF then
		vase.Tall, vase.Speed = 1, 0
	end
end

-- The cap coming down after its AIR, and once more after its hop.
local function landCap(vase: TVase)
	local popped, landed = vase.PoppedAt, vase.LandedAt
	if not popped then return end
	local kit = vase.Kits[#vase.Kits]
	if not landed then
		if vase.Clock - popped < (if vase.IsShort then Tune.SHORT_AIR else Tune.AIR) then return end
		local seat = mouthOf(vase) + UP * 0.1
		vase.LandedAt = vase.Clock
		vase.IsAjar = vase.Inside == nil and not vase.IsShort
		vase.Speed += Tune.LAND_KICK * (if vase.IsAjar then 0.6 else 1)
		if kit then
			throw(kit, "Chips", if vase.IsAjar then 5 else 11, CFrame.new(seat))
			if not vase.IsAjar then throw(kit, "RingShut", 1) end
		end
		tell(if vase.IsAjar then "Ajar" else "Shut", seat)
		return
	end
	if vase.IsAjar or vase.HasHopped or vase.Clock - landed < Tune.HOP_SECONDS then return end
	local seat = mouthOf(vase) + UP * 0.1
	vase.HasHopped = true
	vase.Speed += Tune.LAND_KICK * 0.4
	if kit then throw(kit, "Chips", 4, CFrame.new(seat)) end
	tell("Hop", seat)
end

-- Its lights, in tenths, and its pieces, each written only as it changes.
local function drawShell(vase: TVase)
	local level = math.round(levelOf(vase) * 10) / 10
	if level ~= vase.LevelShown then
		vase.LevelShown = level
		local color = if level > 1 then vase.Tint:Lerp(WHITE, (level - 1) * 0.7) else vase.Tint:Lerp(BLACK, 1 - level)
		for _, piece in vase.Pieces do
			if piece.Look then piece.Look.Color = color end
		end
	end

	local tall = math.round(vase.Tall * 100) / 100
	local wide = 1 / math.sqrt(math.max(tall, 0.3))
	local isResized = tall ~= vase.TallShown
	vase.TallShown = tall
	local cap = capAt(vase)
	if vase.Scale ~= 1 then cap = CFrame.new(cap.Position * vase.Scale) * cap.Rotation end
	local hasMoved = vase.HasMoved
	vase.HasMoved = false
	local isCapMoved = hasMoved or cap ~= vase.CapShown
	vase.CapShown = cap
	for _, piece in vase.Pieces do
		local offset = piece.Offset
		if piece.IsCap then
			if isCapMoved then piece.Part.CFrame = vase.Foot * cap * offset end
		elseif isResized or hasMoved then
			local at = offset.Position
			piece.Part.CFrame = vase.Foot * CFrame.new(at.X * wide, at.Y * tall, at.Z * wide)
			if isResized then piece.Part.Size = piece.Size * Vector3.new(wide, tall, wide) end
		end
	end
end

-- What stands in it: turning, whirled up as it is squeezed, growing in when fresh.
local function stepInside(vase: TVase, dt: number)
	local inside = vase.Inside
	if not inside then return end
	local filled = vase.Clock - vase.FilledAt
	local whirl = if vase.Order then 14 else Tune.SPIN + 16 * math.exp(-filled * 6)
	vase.Turn = (vase.Turn + whirl * dt) % TAU
	vase.Sway = (vase.Sway + TAU * Tune.BOB_HZ * dt) % TAU
	local grown = math.max(outBack(filled / Tune.FILL, 2.2), 0.05)
	local shown = math.round(grown * 20) / 20
	if shown ~= vase.InsideShown then
		vase.InsideShown = shown
		inside.Size = vase.InsideSize * shown
	end
	local sunk = vase.Middle * (vase.Tall * 0.6 + 0.4)
	inside.CFrame = vase.Foot * CFrame.new(0, sunk + Tune.BOB * math.sin(vase.Sway), 0) * CFrame.Angles(0, vase.Turn, 0)
end

local function stepVase(vase: TVase, dt: number)
	if isStill(vase) then
		stepInside(vase, dt)
		return
	end
	begin(vase)
	local opened = vase.OpenedAt
	if opened then
		if vase.Order and vase.Clock - opened >= Tune.SQUEEZE then pop(vase) end
		local owing = vase.Owing
		if owing and vase.Clock - opened >= Tune.REFILL then
			vase.Owing = nil
			if owing.Fresh then refill(vase, owing.Fresh()) end
		end
	end
	stepSpring(vase, dt)
	landCap(vase)
	drawShell(vase)
	stepInside(vase, dt)
end

-- Where a good is `since` seconds after the pop until it is let go, its size, and how far it has drawn back (0 to 1): up out
-- of the mouth past its spot and back, grown as it clears the jar, then a breath back from its buyer.
local function hangAt(flight: TFlight, since: number): (Vector3, number, number)
	local rise = since / Tune.RISE
	local out = smooth((rise - 0.3) / 0.7)
	local at = flight.From
		+ (flight.Hover - flight.From) * Vector3.new(out, outBack(rise, 1.5), out)
		+ UP * 0.12 * math.sin(math.max(since - Tune.RISE, 0) * 7)
	local size = if rise < 0.25 then 1 else 1 + (Tune.GROW - 1) * outBack((rise - 0.25) / 0.85, 2.4)
	local wind = smooth((since - (Tune.HANG - Tune.WIND)) / Tune.WIND)
	local away = (at - flight.Last) * Vector3.new(1, 0, 1)
	if away.Magnitude > 0.01 then
		at += away.Unit * Tune.WIND_BACK * wind
	end
	return at - UP * 0.2 * wind, size * (1 - 0.12 * wind), wind
end

-- It goes to its buyer from `at`.
local function letGo(flight: TFlight, at: Vector3)
	flight.LetGo = at
	if flight.Trail then flight.Trail.Enabled = true end
	throw(flight.Kit, "Glints", 9, CFrame.new(at))
	throw(flight.Kit, "Wink", 1)
	tell("LetGo", at, flight.Order.IsHanded)
end

-- Its model unseen, left to its kit while its trail fades.
local function hide(vase: TVase, flight: TFlight)
	vase.Flight = nil
	flight.Body.Transparency = 1
	flight.Kit.Spent = flight.Body
end

-- With its buyer at `at`, `size` times its own.
local function take(vase: TVase, flight: TFlight, at: Vector3, size: number)
	local order = flight.Order
	flight.IsTaken = true
	if flight.Trail then flight.Trail.Enabled = false end
	openFan(flight.Kit, 0)
	tell("Taken", at, order.IsHanded)
	order.OnTaken(at, longest(flight.Size) * size)
	if not order.HasDrawn then hide(vase, flight) end
end

local function stepFlight(vase: TVase, flight: TFlight, eye: Vector3)
	local order = flight.Order
	if flight.IsTaken then
		if not order.HasDrawn or order.HasDrawn() then hide(vase, flight) end
		return
	end
	flight.Last = order.Target() or flight.Last
	local since = vase.Clock - flight.PoppedAt
	local at, size, wind = hangAt(flight, since)
	local turn = Tune.WHIRL * TAU * math.exp(-since * Tune.WHIRL_DIE)
	local tilt = 0
	local pull = (since - Tune.HANG) / Tune.PULL
	if pull >= 0 then
		if not flight.LetGo then letGo(flight, at) end
		local from = flight.LetGo or at
		local u = math.min(pull, 1) ^ 1.9
		local bend = from:Lerp(flight.Last, 0.3) + UP * Tune.BOW
		at = from:Lerp(bend, u):Lerp(bend:Lerp(flight.Last, u), u)
		size *= 1 + (Tune.SHRINK - 1) * u
		turn += u * TAU * 1.5
		tilt = -0.5 * u
		if pull >= 1 or order.IsHanded then
			take(vase, flight, at, size)
			return
		end
	end

	local facing = CFrame.lookAt(Vector3.zero, (eye - flight.Hover) * Vector3.new(1, 0, 1))
	flight.Body.CFrame = CFrame.new(at) * facing * CFrame.Angles(tilt, turn, 0)
	local shown = math.round(size * 20) / 20
	if shown ~= flight.SizeShown then
		flight.SizeShown = shown
		flight.Body.Size = flight.Size * shown
	end
	-- The fan behind it: open as it stops, drawn in as it breathes back.
	flight.Kit.Fan.CFrame = CFrame.lookAt(at, eye) * CFrame.Angles(0, 0, since * Tune.RAY_TURN)
	openFan(flight.Kit, easeOut((since - Tune.RISE * 0.55) / 0.2) * (1 - wind))
end

-- What the jar throws and its light, `since` seconds after the pop.
local function stepBurst(kit: TKit, since: number)
	while BURST[kit.Next] and since >= BURST[kit.Next].At do
		for layer, count in BURST[kit.Next].Layers do
			throw(kit, layer, count)
		end
		kit.Next += 1
	end

	if not kit.IsLit then return end
	local flash = 1 - since / Tune.FLASH_SECONDS
	if flash <= 0 then
		setLit(kit, false)
		return
	end
	kit.Light.Brightness = Tune.FLASH * flash * flash
	kit.Light.Range = Tune.RANGE.Max - (Tune.RANGE.Max - Tune.RANGE.Min) * flash
	local wide = Tune.SHAFT_WIDE * math.min(since / 0.04, 1) * math.max(1 - since / Tune.SHAFT_SECONDS, 0) ^ 1.6
	local stroke, core = kit.Shaft[1], kit.Shaft[2]
	stroke.Width0, stroke.Width1 = wide, wide * 1.5
	core.Width0, core.Width1 = wide * 0.35, wide * 0.35 * 1.5
end

local function stepKits(vase: TVase)
	local popped = vase.PoppedAt
	for index = #vase.Kits, 1, -1 do
		local kit = vase.Kits[index]
		local isLast = index == #vase.Kits
		if isLast and popped then stepBurst(kit, vase.Clock - popped) end
		local isSpent = not isLast or vase.LandedAt ~= nil or vase.IsReleased
		if isSpent and kit.EndsAt == math.huge then kit.EndsAt = vase.Clock + Tune.LINGER end
		if vase.Clock < kit.EndsAt then continue end
		returnKit(kit)
		table.remove(vase.Kits, index)
	end
end

-- All of it that is its own, gone at once: what is in the air is its buyer's now.
function vaseOpen.Destroy(vase: TVase)
	vaseOpen.Release(vase)
	local flight = vase.Flight
	vase.Flight = nil
	if flight then
		flight.Body:Destroy()
		if not flight.IsTaken then flight.Order.OnTaken(flight.Last, longest(flight.Size)) end
	end
	for _, kit in vase.Kits do
		destroyKit(kit)
	end
	table.clear(vase.Kits)
end

-- One frame of `vases`, `dt` of the match's clock, seen from `eye`.
function vaseOpen.Step(vases: { TVase }, dt: number, eye: Vector3)
	scaledEmitters.Tick(particles)
	for _, vase in vases do
		vase.Clock += dt
		if not vase.IsReleased then stepVase(vase, dt) end
		local flight = vase.Flight
		if flight then stepFlight(vase, flight, eye) end
		stepKits(vase)
	end
end

return vaseOpen
