-- Dragon's Hoard as it is seen, in the house fire (houseFire, VFX.md 149): the coin of a monster that paid its wearer pulled out of
-- it and flown into the gap under the lid; sparks out of the gap as it nears full; the breath drawn in before the burst; the lid
-- thrown open on a column of fire, and the coins themselves going up white-hot out of it, one after another, each turning over at
-- the top and coming down on its own monster: a splash of fire where it hits, one bounce off it with a ring of sparks, then it lies
-- on the floor, cools and is gone, a small scorch under it. Then smoke, embers, and the lid's own puff.
-- A coin is the game's own (lootPieces' template, ReplicatedStorage.Models.Coin), kept and used again. No --!native: this is engine
-- calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local codeKit = require(script.Parent.codeKit)
local blasts = require(script.Parent.blasts)
local dragonFireFx = require(script.Parent.dragonFireFx)
local fxBudget = require(script.Parent.fxBudget)
local heldFx = require(script.Parent.heldFx)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local looseParts = require(script.Parent.looseParts)
local nearView = require(script.Parent.nearView)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local dragonHoardFx = {}

-- Where the body with an id is drawn (its feet's frame), set by whoever has the bodies (EquipmentTricksController).
dragonHoardFx.BodyOf = nil :: ((id: number) -> CFrame?)?
-- And how big it is (x wide, y tall, z half its width), as dragonFireFx.ShapeOf: a boss takes them all over, not on one spot.
dragonHoardFx.ShapeOf = nil :: ((id: number) -> vector?)?
-- How high (in the world) the tallest body within `radius` of `at` stands, nil with none: what the chest keeps over.
dragonHoardFx.HeadsNear = nil :: ((at: Vector3, radius: number) -> number?)?

-- Where its sounds are (Sounds.Equipment.DragonHoard): one not there is silent.
local SOUNDS = "Equipment.DragonHoard"
-- Its streams are thinned, whoever's they are, so a burst is a patter under the guns: none within Apart seconds of the last heard, and
-- of a burst the First ones, then one in Every, those at Later of their loudness. A teammate's chest is at MATE_VOLUME beside one's own.
type THeard = { Apart: number, First: number?, Every: number?, Later: number? }
local HEARD: { [string]: THeard } = table.freeze({
	CoinIn = { Apart = 0.083 },
	CoinOut = { Apart = 0.119 },
	CoinHit = { Apart = 0.15, First = 3, Every = 3, Later = 0.8 },
	CoinBounce = { Apart = 0.25, First = 1, Every = 3, Later = 1 },
})
local MATE_VOLUME = 0.5

local UP = Vector3.yAxis
local TAU = 2 * math.pi
local Flame = houseFire.Flame
local Numbers, Ramp = codeKit.Numbers, codeKit.Ramp
local SOFT, BLOCK = codeKit.Sprites.SOFT, codeKit.Sprites.BLOCK

local Tune = table.freeze({
	-- In at the lid: up out of the body over LIFT seconds, then in on an arc in FLY (and FLY_PER_STUD more a stud), over the crowd
	-- and down into the gap from before it. No more in the air than MOST by tier: the rest go in unseen.
	LIFT = 0.15,
	LIFT_UP = 1.6,
	FLY = 0.34,
	FLY_PER_STUD = 0.011,
	ARC = 0.28,
	ARC_MOST = 6,
	MOST = table.freeze({ 8, 12, 16 }) :: { number },
	IN_SIZE = 0.8,
	-- Out of it: how high over the straight way it goes, how far out of its way it swings (a fountain, never one column), how big, how
	-- fast it spins (radians a second).
	APEX = NumberRange.new(12, 17),
	FAN = NumberRange.new(3, 7),
	OUT_SIZE = 2.2,
	SPIN = NumberRange.new(8, 13),
	-- The ones that count for nothing: a spout of small gold coins thrown wide with the first, some low, gone before they are down.
	SPOUT = table.freeze({ 8, 14, 22 }) :: { number },
	SPOUT_OVER = 0.28,
	SPOUT_SIZE = NumberRange.new(0.9, 1.3),
	SPOUT_LIFE = NumberRange.new(0.6, 1),
	SPOUT_SPEED = NumberRange.new(20, 33),
	SPOUT_LOW = 0.35,
	SPOUT_GRAVITY = 52,
	-- It hits a body this far up it, on its head: over a packed crowd what lands lower is not seen; it hops off by HOP_UP and HOP_OUT in HOP seconds, then lies LIE, the last of it shrinking.
	CHEST = 4.9,
	HOP = 0.82,
	HOP_UP = 6.5,
	HOP_OUT = NumberRange.new(2, 5),
	HOP_SPIN = 1.7,
	-- The dead near where it hits are thrown off it burning, this far round and this high.
	THROW_PAST = 5,
	THROW_LIFT = 1.15,
	LIE = NumberRange.new(0.45, 0.75),
	SHRINK = 0.2,
	-- The cubes one sheds on its way.
	SHED = 3,
	FLAT = 0.1,
	-- The burn left where it lies.
	SCORCH = 1.5,
	-- Close by the eye its own bursts are this size.
	CLOSE = 0.35,
	-- Nothing bursts at full size nearer the eye than this, nor in first person this near the middle of the view (the cosine of 7
	-- degrees).
	NEAR_STUDS = 9,
	SIGHT = 0.9925,
	-- There the chest is out of sight at the left: its glow is let in from that side, this far ahead of it.
	SIDE_AHEAD = 3.2,
	SPARK_RATE = 9,
	-- Its light on its wearer and what stands by: a flash as it is thrown open, a glow while it throws.
	LIGHT_RANGE = 15,
	LIGHT_FLASH = 0.8,
	LIGHT_BURNS = 0.32,
	LIGHT_FALL = 5,
	-- The open chest's fire and what is left of it (a second).
	BLAZE = 22,
	SMOKE = 10,
	PARK = CFrame.new(0, -400, 0),
})

-- A coin's heat, from white-hot out of the chest to its own gold: the dye keeps its face dark enough to be read in the glow.
type THeat = { Strength: number, Tint: Color3, Dye: Color3 }
local HEATS = table.freeze({
	{ Strength = 0.6, Tint = Color3.fromRGB(255, 226, 180), Dye = Color3.new(1, 1, 1) },
	{ Strength = 1.6, Tint = Color3.fromRGB(255, 170, 80), Dye = Color3.fromRGB(255, 205, 140) },
	{ Strength = 3.5, Tint = Color3.fromRGB(255, 196, 110), Dye = Color3.fromRGB(255, 175, 100) },
	{ Strength = 9, Tint = Color3.fromRGB(255, 240, 212), Dye = Color3.fromRGB(245, 165, 100) },
}) :: { THeat }

local HOT = Ramp(Flame.Hot, Flame.Yellow, Flame.Amber, Flame.Orange, Flame.Red)
local COOLING = Ramp(Flame.Yellow, Flame.Orange, Flame.Red, Flame.Deep)

local function square(emitter: ParticleEmitter, size: number, life: NumberRange, speed: NumberRange, spread: number)
	emitter.Size = Numbers({ 0, size * 0.7, 0.2, size, 1, 0 })
	emitter.Lifetime, emitter.Speed = life, speed
	emitter.SpreadAngle = Vector2.new(spread, spread)
	emitter.Color = HOT
end

local function glow(size: number, clear: number, life: number)
	return function(emitter: ParticleEmitter)
		emitter.Size = Numbers({ 0, size * 0.5, 0.25, size, 1, size * 1.1 })
		emitter.Transparency = Numbers({ 0, clear, 0.4, clear + (1 - clear) * 0.4, 1, 1 })
		emitter.Color = Ramp(Flame.Amber, Flame.Orange, Flame.Red)
		emitter.Lifetime = NumberRange.new(life)
		emitter.Speed = NumberRange.new(0)
		-- (over the bright sky, orange light added is white: VFX.md 149)
		emitter.LightEmission = 0.25
		emitter.ZOffset = -0.5
	end
end

local kit = heldFx.Kit(codeKit.New("HoardFx", {
	-- A coin goes in.
	Catch = function(layer)
		layer("HoardGlow", SOFT, glow(1.5, 0.35, 0.16))
		layer("HoardPixels", BLOCK, function(emitter)
			square(emitter, 0.2, NumberRange.new(0.2, 0.38), NumberRange.new(4, 9), 55)
			emitter.Acceleration = Vector3.new(0, -16, 0)
			emitter.Color = COOLING
		end)
	end,
	-- Near full: what is let out of the gap.
	Leak = function(layer)
		layer("HoardPixels", BLOCK, function(emitter)
			square(emitter, 0.17, NumberRange.new(0.35, 0.7), NumberRange.new(2, 5), 35)
			emitter.Acceleration = Vector3.new(0, 5, 0)
		end)
	end,
	-- The breath in: drawn to the gap from all round.
	Breath = function(layer)
		layer("HoardPixels", BLOCK, function(emitter)
			square(emitter, 0.26, NumberRange.new(0.16, 0.24), NumberRange.new(-20, -13), 180)
			emitter.Size = Numbers({ 0, 0, 0.3, 0.26, 1, 0.12 })
			emitter.Color = Ramp(Flame.Orange, Flame.Yellow, Flame.Hot)
		end)
	end,
	-- Thrown open: a flash, a column, sparks wide.
	Release = function(layer)
		layer("HoardGlow", SOFT, glow(6.5, 0.5, 0.26))
		-- (the shock of warm air: a soft swell, gone at once)
		layer("HoardAir", SOFT, function(emitter)
			emitter.Size = Numbers({ 0, 3, 0.4, 14, 1, 22 })
			emitter.Transparency = Numbers({ 0, 0.72, 0.5, 0.9, 1, 1 })
			emitter.Color = Ramp(Flame.Amber, Flame.Orange)
			emitter.Lifetime = NumberRange.new(0.3)
			emitter.Speed = NumberRange.new(0)
			emitter.LightEmission = 0.2
			emitter.ZOffset = -2
		end)
		layer("HoardColumn", BLOCK, function(emitter)
			square(emitter, 0.85, NumberRange.new(0.3, 0.62), NumberRange.new(16, 38), 11)
			emitter.Drag = 2.5
		end)
		layer("HoardShade", BLOCK, function(emitter)
			square(emitter, 0.6, NumberRange.new(0.3, 0.55), NumberRange.new(12, 30), 15)
			emitter.Drag = 2.5
			emitter.Color = Ramp(Flame.Burnt, Flame.BurntDark)
			emitter.LightEmission = 0
		end)
		layer("HoardSparks", BLOCK, function(emitter)
			square(emitter, 0.24, NumberRange.new(0.4, 0.8), NumberRange.new(16, 34), 60)
			emitter.Drag = 2
			emitter.Acceleration = Vector3.new(0, -26, 0)
		end)
	end,
	-- The open chest burning, while it throws.
	Blaze = function(layer)
		layer("HoardPixels", BLOCK, function(emitter)
			square(emitter, 0.5, NumberRange.new(0.25, 0.5), NumberRange.new(7, 16), 14)
			emitter.Drag = 1.5
			emitter.Acceleration = Vector3.new(0, 6, 0)
		end)
	end,
	-- A coin hits: a small splash of fire up off the body.
	Splash = function(layer)
		layer("HoardGlow", SOFT, glow(5.6, 0.3, 0.26))
		-- Crisp, gold-white, over in a blink.
		layer("HoardFlash", SOFT, function(emitter)
			emitter.Size = Numbers({ 0, 3.6, 1, 1.2 })
			emitter.Transparency = Numbers({ 0, 0, 0.6, 0.1, 1, 1 })
			emitter.Color = Ramp(Flame.Hot, Flame.Yellow)
			emitter.Lifetime = NumberRange.new(0.11)
			emitter.Speed = NumberRange.new(0)
			emitter.LightEmission = 0.4
			emitter.ZOffset = 1.5
		end)
		-- What burns on over its head.
		layer("HoardBurn", BLOCK, function(emitter)
			square(emitter, 1.15, NumberRange.new(0.6, 1), NumberRange.new(1.5, 5), 25)
			emitter.Acceleration = Vector3.new(0, 5, 0)
			emitter.Size = Numbers({ 0, 0.3, 0.15, 1.15, 0.6, 0.8, 1, 0 })
		end)
		layer("HoardSparks", BLOCK, function(emitter)
			square(emitter, 0.3, NumberRange.new(0.3, 0.5), NumberRange.new(20, 32), 65)
			emitter.Drag = 3
			emitter.Acceleration = Vector3.new(0, -22, 0)
		end)
		layer("HoardFire", BLOCK, function(emitter)
			square(emitter, 1.05, NumberRange.new(0.3, 0.5), NumberRange.new(14, 22), 48)
			emitter.Drag = 2
			emitter.Acceleration = Vector3.new(0, -10, 0)
		end)
		layer("HoardShade", BLOCK, function(emitter)
			square(emitter, 0.6, NumberRange.new(0.3, 0.5), NumberRange.new(8, 16), 40)
			emitter.Drag = 2
			emitter.Color = Ramp(Flame.Burnt, Flame.BurntDark)
			emitter.LightEmission = 0
		end)
	end,
	-- It bounces: sparks low and all round.
	Ring = function(layer)
		layer("HoardSparks", BLOCK, function(emitter)
			square(emitter, 0.2, NumberRange.new(0.18, 0.34), NumberRange.new(10, 15), 82)
			emitter.Drag = 3
			emitter.Acceleration = Vector3.new(0, -12, 0)
		end)
	end,
	-- Off a coin on its way.
	Shed = function(layer)
		layer("HoardPixels", BLOCK, function(emitter)
			square(emitter, 0.42, NumberRange.new(0.2, 0.4), NumberRange.new(0.5, 2), 180)
			emitter.Acceleration = Vector3.new(0, 4, 0)
			emitter.Color = COOLING
		end)
	end,
	Smoke = function(layer)
		layer("HoardSmoke", codeKit.Sprites.PUFF, function(emitter)
			houseFire.Soot(emitter, 1.3)
			emitter.Speed = NumberRange.new(2, 4)
			emitter.Transparency = Numbers({ 0, 1, 0.2, 0.35, 0.6, 0.6, 1, 1 })
		end)
		layer("HoardEmbers", BLOCK, function(emitter)
			square(emitter, 0.16, NumberRange.new(0.5, 1), NumberRange.new(2, 5), 30)
			emitter.Acceleration = Vector3.new(0, 3, 0)
			emitter.Color = COOLING
		end)
	end,
}))

type TTrail = { Half: number, Life: number, Color: ColorSequence, Clear: NumberSequence }
local HOT_TRAILS = table.freeze({
	{
		Half = 0.42,
		Life = 0.1,
		Color = Ramp(Flame.Amber, Flame.Orange, Flame.Red),
		Clear = Numbers({ 0, 0.45, 0.5, 0.75, 1, 1 }),
	},
	{
		Half = 0.2,
		Life = 0.08,
		Color = Ramp(Flame.Hot, Flame.Yellow, Flame.Orange),
		Clear = Numbers({ 0, 0, 0.5, 0.35, 1, 1 }),
	},
}) :: { TTrail }
local GOLD_TRAILS = table.freeze({
	{
		Half = 0.16,
		Life = 0.1,
		Color = Ramp(Flame.Yellow, Flame.Amber, Flame.Orange),
		Clear = Numbers({ 0, 0.3, 0.5, 0.65, 1, 1 }),
	},
}) :: { TTrail }

local COUNTS = table.freeze({
	Catch = { HoardGlow = NumberRange.new(1), HoardPixels = NumberRange.new(2, 3) },
	Release = {
		HoardGlow = NumberRange.new(1),
		HoardAir = NumberRange.new(1),
		HoardColumn = NumberRange.new(20, 24),
		HoardShade = NumberRange.new(5, 7),
		HoardSparks = NumberRange.new(18, 22),
	},
	Splash = {
		HoardFlash = NumberRange.new(1),
		HoardGlow = NumberRange.new(1),
		HoardFire = NumberRange.new(6, 8),
		HoardShade = NumberRange.new(1),
		HoardSparks = NumberRange.new(2, 4),
		HoardBurn = NumberRange.new(2),
	},
	-- One by the eye, or in the middle of the view: no flash and no crown there.
	Small = { HoardFire = NumberRange.new(2, 3), HoardSparks = NumberRange.new(2) },
	Shed = { HoardPixels = NumberRange.new(1) },
	Ring = { HoardSparks = NumberRange.new(3, 4) },
})

type TCoin = {
	IsHot: boolean,
	Part: BasePart,
	Trails: { Trail },
	Surface: SurfaceAppearance?,
	-- How hot it is drawn (HEATS), and the cubes it has shed.
	Heat: number,
	Shed: number,
	Size: number,
	Velocity: Vector3,
	-- What it is doing (In, Out, Spout, Hop, Lie; nil: spare), since when and for how long.
	Stage: string,
	Age: number,
	Seconds: number,
	From: Vector3,
	Side: Vector3,
	Apex: number,
	Axis: Vector3,
	Spin: number,
	Turned: number,
	To: (() -> Vector3?)?,
	OnIn: (() -> ())?,
	Target: Vector3,
	Offset: Vector3,
	Body: number?,
	Floor: number,
	-- How far up what it falls on it comes down, and how clear it is by the lens.
	High: number,
	Faded: number,
	Rest: CFrame,
	IsClose: boolean,
	IsOwn: boolean,
}

local coins: { TCoin } = {}
-- Put by, the gold ones that go in and the white-hot ones that come out: their light is written once.
local spare: { [boolean]: { TCoin } } = { [true] = {}, [false] = {} }
local random = Random.new()
-- Of each stream: when it was last heard, and in this burst how many were, and how many have gone unheard since.
local heardAt: { [string]: number } = {}
local heardCount: { [string]: number } = {}
local missedCount: { [string]: number } = {}
local inAir = 0
local folder: Folder? = nil
local coinSize = Vector3.new(0.92, 0.19, 0.92)
-- What each stream is owed, by whose and which.
local owed: { [any]: { [string]: number } } = setmetatable({}, { __mode = "k" }) :: any
local SHARED = {}
local batch = looseParts.NewBatch()
-- The spouts still coming out: where from, how many, over how long.
local spouts: { { From: () -> Vector3?, Left: number, Count: number, Age: number } } = {}
type TLight = { Part: BasePart, Light: PointLight, Shown: number, Bright: number, Wanted: number }
local lights: { [any]: TLight } = setmetatable({}, { __mode = "k" }) :: any

-- How loud one more of stream `name` is heard; nil: not at all.
local function hear(name: string, rule: THeard): number?
	local now = os.clock()
	local count, missed = heardCount[name] or 0, missedCount[name] or 0
	local isFirst = count < (rule.First or math.huge)
	if now - (heardAt[name] or -math.huge) < rule.Apart or not (isFirst or missed >= (rule.Every or 1) - 1) then
		missedCount[name] = missed + 1
		return nil
	end
	heardAt[name], heardCount[name], missedCount[name] = now, count + 1, 0
	return if isFirst then 1 else rule.Later or 1
end

-- Its sound `name` on `where`, a part it rides or a place; `isOwn`: the local player's. The Sound, when one started (none
-- under the loading screen: its wings beat from the moment its wearer stands).
function dragonHoardFx.Play(name: string, where: BasePart | Vector3, isOwn: boolean): Sound?
	if not LoadingGate.IsLifted then return nil end
	local volume = if isOwn then 1 else MATE_VOLUME
	local rule = HEARD[name]
	if rule then
		local share = hear(name, rule)
		if not share then return nil end
		volume *= share
	elseif name == "Open" then
		-- A burst is counted from its first coin, and the lid's own sound has those of its first moment in it.
		table.clear(heardCount)
		table.clear(missedCount)
		heardAt.CoinOut = os.clock()
	end
	if typeof(where) == "Vector3" then
		local _, placed = SoundsCore.PlayWorldNamed(SOUNDS, name, where, volume)
		return placed
	end
	local sound = SoundsCore.PlayNamedOnPart(SOUNDS, name, where)
	if sound then
		sound.Volume *= volume
	end
	return sound
end

-- `counts`: another of COUNTS thrown off the same template (nil: its own).
local function burst(name: string, at: Vector3, up: Vector3?, size: number?, counts: string?)
	codeKit.Burst(kit, name, (COUNTS :: any)[counts or name], at, up, size)
end

-- `rate` a second of template `name`'s `layer`, thrown as they are owed to `key`'s.
local function stream(key: any, name: string, layer: string, rate: number, at: Vector3, up: Vector3, dt: number)
	local mine = owed[key]
	if not mine then
		mine = {}
		owed[key] = mine
	end
	local which = name .. layer
	local due = (mine[which] or 0) + rate * dt
	local whole = math.floor(due)
	mine[which] = due - whole
	if whole < 1 then return end
	local layers = kitLayers.Place(kit, name, at, up)
	fxBudget.Emit(layers.Emitters[layer], whole, at)
end

local function takeCoin(isHot: boolean): TCoin?
	local known = table.remove(spare[isHot])
	if known then return known end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local template = if models then models:FindFirstChild("Coin") else nil
	if not template or not template:IsA("BasePart") then return nil end
	local home = folder
	if not home or not home.Parent then
		home = Instance.new("Folder")
		home.Name = "HoardCoins"
		home.Parent = Workspace
		folder = home
	end
	local part = template:Clone()
	coinSize = part.Size
	part.Name = if isHot then "HotCoin" else "GoldCoin"
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.CFrame = Tune.PARK

	-- The flame it drags: under half as wide as the coin, drawn to nothing in a tenth of a second, hot at the coin; a thin bright one
	-- inside a wide faint one, so its edge is soft. The coin is what is seen.
	local trails = {}
	for index, look in if isHot then HOT_TRAILS else GOLD_TRAILS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(-look.Half, 0, 0), Vector3.new(look.Half, 0, 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Name = "Flame"
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.MinLength = 0.05
		trail.Lifetime = look.Life
		trail.LightInfluence = 0
		trail.LightEmission = 0.2
		trail.Brightness = 1.3
		trail.Color = look.Color
		trail.Transparency = look.Clear
		trail.WidthScale = Numbers({ 0, 1, 0.35, 0.6, 1, 0 })
		trail.Enabled = false
		trail.Parent = part
		trails[index] = trail
	end
	part.Parent = home
	return {
		IsHot = isHot,
		Surface = part:FindFirstChildOfClass("SurfaceAppearance"),
		Heat = 0,
		Shed = 0,
		Size = 1,
		Velocity = Vector3.zero,
		Part = part,
		Trails = trails,
		Stage = "In",
		Age = 0,
		Seconds = 1,
		From = Vector3.zero,
		Side = Vector3.zero,
		Apex = 0,
		Axis = UP,
		Spin = 0,
		Turned = 0,
		To = nil,
		OnIn = nil,
		Target = Vector3.zero,
		Offset = Vector3.zero,
		Body = nil,
		Floor = 0,
		High = 0,
		Faded = 0,
		Rest = CFrame.identity,
		IsClose = false,
		IsOwn = false,
	}
end

local function drag(coin: TCoin, isOn: boolean)
	for _, trail in coin.Trails do
		trail.Enabled = isOn
	end
end

-- Written as it changes, a few times a coin.
local function heatTo(coin: TCoin, heat: number)
	if heat == coin.Heat then return end
	coin.Heat = heat
	local surface = coin.Surface
	if not surface then return end
	local look = HEATS[heat]
	surface.EmissiveStrength, surface.EmissiveTint, surface.Color = look.Strength, look.Tint, look.Dye
end

local function start(coin: TCoin, stage: string, from: Vector3, seconds: number, size: number)
	coin.Stage, coin.Age, coin.Seconds, coin.From = stage, 0, seconds, from
	coin.Turned = random:NextNumber(0, TAU)
	-- (heads over tails: about a line lying flat, so its face comes round to every eye)
	local facing = random:NextNumber(0, TAU)
	coin.Axis = Vector3.new(math.cos(facing), random:NextNumber(-0.25, 0.25), math.sin(facing)).Unit
	coin.Spin = random:NextNumber(Tune.SPIN.Min, Tune.SPIN.Max)
	coin.Size, coin.Shed = size, 0
	heatTo(coin, if stage == "Out" then #HEATS else 1)
	coin.Part.Size = coinSize * size
	coin.Part.CFrame = CFrame.new(from)
	for _, trail in coin.Trails do
		trail:Clear()
	end
	drag(coin, true)
	coins[#coins + 1] = coin
end

local function letGo(index: number)
	local coin = coins[index]
	coins[index] = coins[#coins]
	coins[#coins] = nil
	coin.To, coin.OnIn = nil, nil
	if coin.Faded > 0 then nearView.Write(coin.Part, 0) end
	coin.Faded = 0
	coin.Part.CFrame = Tune.PARK
	table.insert(spare[coin.IsHot], coin)
end

-- A coin out of the body whose chest is at `from`, into the chest wherever `to` says its gap is (nil: it is no longer drawn, and the
-- coin goes in unseen); `onIn` as it goes in. `isClose`: the local player's own, in first person.
function dragonHoardFx.Coin(from: Vector3, to: () -> Vector3?, onIn: () -> (), isClose: boolean)
	local gap = to()
	local coin = if gap and inAir < Tune.MOST[GraphicsQualityController.Tier()] then takeCoin(false) else nil
	if not coin or not gap then
		onIn()
		return
	end
	inAir += 1
	local way = gap - from
	start(coin, "In", from, Tune.LIFT + Tune.FLY + way.Magnitude * Tune.FLY_PER_STUD, Tune.IN_SIZE)
	local side = UP:Cross(way * Vector3.new(1, 0, 1))
	coin.Side = if side.Magnitude > 1e-3 then side.Unit * random:NextNumber(-0.5, 0.5) else Vector3.zero
	coin.Apex = math.min(way.Magnitude * Tune.ARC, Tune.ARC_MOST)
	coin.To, coin.OnIn, coin.IsClose = to, onIn, isClose
	-- (in first person it comes in right by the eye: the coin alone, no streak across the view)
	drag(coin, not isClose)
end

-- A coin thrown out of the mouth `from`, down in TricksCore.TRICKS.Hoard.FLIGHT seconds on the body `body` (its feet at `feet`), or on the floor at
-- `feet` where there is none. `isOwn`: the local player's.
function dragonHoardFx.Throw(from: Vector3, feet: Vector3, body: number?, isClose: boolean, isOwn: boolean)
	local coin = takeCoin(true)
	if not coin then return end
	start(coin, "Out", from, TricksCore.TRICKS.Hoard.FLIGHT, Tune.OUT_SIZE)
	coin.Apex = random:NextNumber(Tune.APEX.Min, Tune.APEX.Max)
	local turn = random:NextNumber(0, TAU)
	local shapeOf = dragonHoardFx.ShapeOf
	local shape = if body and shapeOf then shapeOf(body) else nil
	local wide, tall = if shape then shape.z else 1, if shape then shape.y else 5
	coin.Offset = Vector3.new(math.cos(turn), 0, math.sin(turn)) * (0.7 * wide * math.sqrt(random:NextNumber()))
	turn = random:NextNumber(0, TAU)
	coin.Side = Vector3.new(math.cos(turn), 0, math.sin(turn)) * random:NextNumber(Tune.FAN.Min, Tune.FAN.Max)
	-- (lower the bigger it is: on a giant's shoulders and back, not over its head)
	coin.High = if body then math.max(Tune.CHEST * tall / 5 * (if tall > 8 then 0.7 else 1), 1) else 0.3
	coin.Target, coin.Body, coin.Floor, coin.IsClose, coin.IsOwn = feet, body, feet.Y, isClose, isOwn
end

-- The breath drawn in at `at`, `share` of the way through it.
function dragonHoardFx.Breath(at: Vector3, share: number, isClose: boolean, dt: number)
	stream(SHARED, "Breath", "HoardPixels", (if isClose then 25 else 80) * share, at, UP, dt)
end

function dragonHoardFx.Release(at: Vector3, isClose: boolean)
	burst("Release", at, UP, if isClose then Tune.CLOSE else 1)
	if not isClose then return end
	-- Its light comes in from the side it flies on.
	local look = Workspace.CurrentCamera.CFrame.LookVector
	codeKit.Burst(kit, "Release", { HoardGlow = NumberRange.new(1) }, at + look * Tune.SIDE_AHEAD, UP, 0.7)
end

-- The spout of small coins that goes up with the first, out of wherever `from` says the mouth is.
function dragonHoardFx.Spout(from: () -> Vector3?)
	table.insert(spouts, {
		From = from,
		Left = Tune.SPOUT[GraphicsQualityController.Tier()],
		Count = Tune.SPOUT[GraphicsQualityController.Tier()],
		Age = 0,
	})
end

-- `key`'s light at `at`: a flash as it opens, `burns` (0 to 1) of its glow while it throws, eased down to nothing.
function dragonHoardFx.Light(key: any, at: Vector3, burns: number, isFlash: boolean, dt: number)
	local light = lights[key]
	if not light then
		if burns <= 0 and not isFlash then return end
		local part, made = dragonFireFx.NewLight("HoardLight", Tune.LIGHT_RANGE)
		light = { Part = part, Light = made, Shown = 0, Bright = 0, Wanted = 0 }
		lights[key] = light
	end
	light.Bright = if isFlash
		then Tune.LIGHT_FLASH
		else light.Bright + (Tune.LIGHT_BURNS * burns - light.Bright) * (1 - math.exp(-Tune.LIGHT_FALL * dt))
	local shown = math.round(light.Bright * 40) / 40
	if shown ~= light.Shown then
		light.Shown = shown
		light.Light.Brightness = shown
	end
	if shown > 0 then light.Part.CFrame = CFrame.new(at) end
end

-- `key`'s chest is gone.
function dragonHoardFx.Forget(key: any)
	local light = lights[key]
	if light then light.Part:Destroy() end
	lights[key] = nil
end

-- What the chest lets out at `at` along `up`: sparks as it nears full, its fire while it throws, smoke as it is spent (each 0 to 1).
function dragonHoardFx.Vent(
	key: any,
	at: Vector3,
	up: Vector3,
	sparks: number,
	blaze: number,
	smoke: number,
	dt: number
)
	if sparks > 0 then stream(key, "Leak", "HoardPixels", Tune.SPARK_RATE * sparks, at, up, dt) end
	if blaze > 0 then stream(key, "Blaze", "HoardPixels", Tune.BLAZE * blaze, at, up, dt) end
	if smoke <= 0 then return end
	stream(key, "Smoke", "HoardSmoke", Tune.SMOKE * smoke, at, UP, dt)
	stream(key, "Smoke", "HoardEmbers", Tune.SMOKE * 1.6 * smoke, at, UP, dt)
end

local function stepIn(coin: TCoin, index: number)
	local to = coin.To
	local gap = if to then to() else nil
	if not gap or coin.Age >= coin.Seconds then
		inAir -= 1
		if gap then burst("Catch", gap, UP, if coin.IsClose then Tune.CLOSE else 1) end
		local onIn = coin.OnIn
		drag(coin, false)
		letGo(index)
		if onIn then onIn() end
		return
	end
	local lifted = coin.From + UP * Tune.LIFT_UP
	local at
	if coin.Age < Tune.LIFT then
		local u = coin.Age / Tune.LIFT
		at = coin.From:Lerp(lifted, 1 - (1 - u) * (1 - u))
	else
		local t = (coin.Age - Tune.LIFT) / (coin.Seconds - Tune.LIFT)
		-- Slow off the top, faster and faster in.
		local eased = t * t * (1.6 - 0.6 * t)
		at = lifted:Lerp(gap, eased) + (UP + coin.Side) * (coin.Apex * math.sin(math.pi * t) * (1 - 0.3 * t))
	end
	looseParts.Move(batch, coin.Part, CFrame.new(at) * CFrame.fromAxisAngle(coin.Axis, coin.Turned))
end

local function land(coin: TCoin, at: Vector3)
	local camera = Workspace.CurrentCamera.CFrame
	local out = at - camera.Position
	local isInTheWay = out.Magnitude < Tune.NEAR_STUDS
		or (coin.IsClose and out.Unit:Dot(camera.LookVector) > Tune.SIGHT)
	burst("Splash", at, UP, if isInTheWay then 0.6 else 1, if isInTheWay then "Small" else nil)
	dragonHoardFx.Play("CoinHit", at, coin.IsOwn)
	-- What it kills is thrown off it burning, as by any fire that bursts.
	blasts.Add(at - UP * 2, Tune.THROW_PAST, dragonFireFx.BURN, Tune.THROW_LIFT)
	coin.Spin *= Tune.HOP_SPIN
	coin.Stage, coin.Age, coin.Seconds, coin.From = "Hop", 0, Tune.HOP, at
	-- (never at the lens: near it, it goes on away from it)
	local turn = if out.Magnitude < 17
		then math.atan2(out.Z, out.X) + random:NextNumber(-1, 1)
		else random:NextNumber(0, TAU)
	local far = random:NextNumber(Tune.HOP_OUT.Min, Tune.HOP_OUT.Max)
	coin.Target = Vector3.new(at.X + math.cos(turn) * far, coin.Floor, at.Z + math.sin(turn) * far)
	coin.Rest = CFrame.Angles(0, random:NextNumber(0, TAU), 0) * CFrame.Angles(random:NextNumber(-0.1, 0.1), 0, 0)
end

local function stepOut(coin: TCoin, dt: number)
	local bodyOf, body = dragonHoardFx.BodyOf, coin.Body
	local frame = if body and bodyOf then bodyOf(body) else nil
	-- (gone meanwhile, it comes down on the floor where it stood)
	if frame then
		-- (eased: thrown aside, it is followed on a curve, never a bend in the flame)
		coin.Target = coin.Target:Lerp(frame.Position, 1 - math.exp(-9 * dt))
		coin.Floor = frame.Position.Y
	else
		coin.High += (0.3 - coin.High) * (1 - math.exp(-8 * dt))
	end
	local to = coin.Target + coin.Offset + UP * coin.High
	local u = math.min(coin.Age / coin.Seconds, 1)
	local across = coin.From:Lerp(to, u) + coin.Side * math.sin(math.pi * u)
	local y = coin.From.Y + (to.Y - coin.From.Y) * u + 4 * coin.Apex * u * (1 - u)
	local at = Vector3.new(across.X, y, across.Z)
	if u >= 1 then
		land(coin, to)
		return
	end
	heatTo(coin, if u < 0.55 then 4 else 3)
	looseParts.Move(batch, coin.Part, CFrame.new(at) * CFrame.fromAxisAngle(coin.Axis, coin.Turned))
	if u * (Tune.SHED + 1) < coin.Shed + 1 then return end
	coin.Shed += 1
	if (at - Workspace.CurrentCamera.CFrame.Position).Magnitude > Tune.NEAR_STUDS then burst("Shed", at, UP, 1) end
end

local function stepHop(coin: TCoin)
	local u = math.min(coin.Age / coin.Seconds, 1)
	local rest = coin.Target + UP * Tune.FLAT
	local at = coin.From:Lerp(rest, u) + UP * (4 * Tune.HOP_UP * u * (1 - u))
	-- It comes down flat.
	local turned = CFrame.fromAxisAngle(coin.Axis, coin.Turned):Lerp(coin.Rest, math.clamp(u * 3 - 2, 0, 1))
	-- (at the top the light catches it)
	heatTo(coin, if u < 0.3 then 2 elseif u < 0.6 then 3 else 2)
	looseParts.Move(batch, coin.Part, CFrame.new(at) * turned)
	if u < 1 then return end
	burst("Ring", rest, UP, 1)
	dragonHoardFx.Play("CoinBounce", rest, coin.IsOwn)
	dragonFireFx.Singe(coin.Target, Tune.SCORCH)
	drag(coin, false)
	coin.Stage, coin.Age, coin.Seconds = "Lie", 0, random:NextNumber(Tune.LIE.Min, Tune.LIE.Max)
end

local function stepLie(coin: TCoin, index: number)
	local left = coin.Seconds - coin.Age
	if left <= 0 then
		letGo(index)
		return
	end
	heatTo(coin, 1)
	-- It rattles flat, then is gone small.
	local wobble = 0.35 * math.exp(-coin.Age * 9) * math.sin(coin.Age * 46)
	local share = math.min(left / Tune.SHRINK, 1)
	if share < 1 then coin.Part.Size = coinSize * (Tune.OUT_SIZE * math.max(share, 0.05)) end
	looseParts.Move(
		batch,
		coin.Part,
		CFrame.new(coin.Target + UP * Tune.FLAT) * coin.Rest * CFrame.Angles(wobble, 0, 0)
	)
end

local function stepSpouts(dt: number)
	for index = #spouts, 1, -1 do
		local spout = spouts[index]
		spout.Age += dt
		local from = spout.From()
		-- More than half in the first frame, the rest after them.
		local due = spout.Count * math.min(0.55 + 0.45 * spout.Age / Tune.SPOUT_OVER, 1)
		while from and spout.Left > 0 and spout.Count - spout.Left < due do
			spout.Left -= 1
			local coin = takeCoin(false)
			if not coin then break end
			start(
				coin,
				"Spout",
				from,
				random:NextNumber(Tune.SPOUT_LIFE.Min, Tune.SPOUT_LIFE.Max),
				random:NextNumber(Tune.SPOUT_SIZE.Min, Tune.SPOUT_SIZE.Max)
			)
			-- All round in turn, so the fan has no gap.
			local turn = (spout.Left + random:NextNumber(-0.4, 0.4)) * 2.4
			local isLow = random:NextNumber() < Tune.SPOUT_LOW
			local rise = if isLow then random:NextNumber(0.2, 0.6) else random:NextNumber(0.75, 1.3)
			local speed = random:NextNumber(Tune.SPOUT_SPEED.Min, Tune.SPOUT_SPEED.Max)
			coin.Velocity = Vector3.new(
				math.cos(turn) * math.cos(rise),
				math.sin(rise),
				math.sin(turn) * math.cos(rise)
			) * speed
			coin.Floor = from.Y - 4
			coin.Spin *= 1.6
		end
		if spout.Left <= 0 or not from then table.remove(spouts, index) end
	end
end

local function stepSpout(coin: TCoin, index: number)
	local at = coin.From + coin.Velocity * coin.Age - UP * (0.5 * Tune.SPOUT_GRAVITY * coin.Age * coin.Age)
	local left = coin.Seconds - coin.Age
	if left <= 0 or at.Y < coin.Floor then
		drag(coin, false)
		letGo(index)
		return
	end
	-- It burns up on its way: small, then gone.
	local share = math.min(left / 0.25, 1, (at.Y - coin.Floor) / 1.5)
	if share < 1 then coin.Part.Size = coinSize * (coin.Size * math.max(share, 0.05)) end
	looseParts.Move(batch, coin.Part, CFrame.new(at) * CFrame.fromAxisAngle(coin.Axis, coin.Turned))
end

-- Once a frame, `dt` match seconds.
function dragonHoardFx.Step(dt: number)
	local eye = nearView.Eye()
	stepSpouts(dt)
	for index = #coins, 1, -1 do
		local coin = coins[index]
		coin.Age += dt
		coin.Turned += coin.Spin * dt
		local away = (coin.Part.Position - eye).Magnitude
		local reach = nearView.Reach(coin.Part.Size.Magnitude)
		if away < reach or coin.Faded > 0 then coin.Faded = nearView.Fade(coin.Part, coin.Faded, away, reach) end
		if coin.Stage == "In" then
			stepIn(coin, index)
		elseif coin.Stage == "Out" then
			stepOut(coin, dt)
		elseif coin.Stage == "Spout" then
			stepSpout(coin, index)
		elseif coin.Stage == "Hop" then
			stepHop(coin)
		else
			stepLie(coin, index)
		end
	end
	looseParts.Flush(batch)
	kitLayers.EndFrame(kit)
end

return dragonHoardFx
