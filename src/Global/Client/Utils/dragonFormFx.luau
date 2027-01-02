-- What a Dragon Form throws (VFX.md, "Dragon Form"), beat by beat, as its change was filmed (Assets/models/Abilities/Dragon/transform/film3): the
-- press draws light into the chest, the leap kicks fire out of the floor and streams it behind and to both sides, each part
-- of the dragon comes out in its own licks of fire, the two bodies change behind a ball of it, the one great wing stroke
-- sends the air out over the floor and on ahead, the jaws belch as the flame begins, its landing breaks into fire and
-- dust, its feet lift it.
-- The way back's are dragonBackFx's. One cause, one effect; every beat is asked for once, by the clock it is stepped with.
-- The flame itself and the burning floor are dragonFireFx's, and so is what every host here burns with (Cubes, Flame). It
-- plays no sound. Its hosts are made as their beat first comes, so no frame makes them all, and are kept for the next dragon.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local dragonFireFx = require(script.Parent.dragonFireFx)
local fxBudget = require(script.Parent.fxBudget)
local heldFx = require(script.Parent.heldFx)
local houseFire = require(script.Parent.houseFire)
local kitLayers = require(script.Parent.kitLayers)
local DragonFormCore = require(ReplicatedStorage.GlobalShared.Core.DragonFormCore)

local dragonFormFx = {}

local KIT = "DragonFormFx"
local UP = Vector3.yAxis
local Beats = DragonFormCore.Beats
local smooth = DragonFormCore.Smooth

local Tune = table.freeze({
	-- The pass's front, a second; its light; a length of the road each so many studs (by tier), alight for so long, thrown so
	-- many a second over no more than MOST of them. Every ROAD_BED studs of it are thrown from one place, which stands still
	-- (dragonFireFx.Rested), ROAD_HOSTS of them at the most.
	FOOT = table.freeze({ Flame = 30, Billow = 8, Fire = 90, Shade = 36, Ahead = 44, Body = 14 }) :: { [string]: number },
	FOOT_LIGHT = 0.32,
	ROAD_STEP = table.freeze({ 9, 6, 6 }) :: { number },
	ROAD_SECONDS = 2.7,
	-- The pass over, its front and its light burn down over this.
	DIMS = 0.55,
	ROAD_RATE = 52,
	-- For each of its cubes, so many big ones.
	ROAD_FLAME = 0.3,
	ROAD_MOST = 9,
	ROAD_BED = table.freeze({ 27, 24, 24 }) :: { number },
	ROAD_HOSTS = table.freeze({ 6, 7, 7 }) :: { number },
	-- By tier (low, medium, high): the handfuls in a ring of dust, how much bigger they are for being fewer, and the studs
	-- between two scorches of the leap's.
	DUST_SHARE = table.freeze({ 0.22, 0.75, 1 }) :: { number },
	DUST_BIGGER = table.freeze({ 1.4, 1, 1 }) :: { number },
	SCORCH_STEP = table.freeze({ 6, 3.2, 3.2 }) :: { number },
	GUST_STEP = table.freeze({ 13, 6.5, 6.5 }) :: { number },
	BURST_LIGHT = 0.8,
	CHEST_RANGE = 26,
	BURST_RANGE = 40,
})

-- What it is stepped with: seconds from its beginning (the press) and at the last step,
-- the torso's or the chest's middle, where it was pressed (its floor, -Z the way it leapt), how large the dragon is,
-- whether there is one, the torso (nil once the player's body is gone), a bone of it, and the floor under a place.
export type TState = {
	Age: number,
	Last: number,
	Dt: number,
	At: Vector3,
	Base: CFrame,
	Size: number,
	Torso: CFrame?,
	BoneAt: ((name: string) -> CFrame?)?,
}
type TRoadBed = { Host: dragonFireFx.THost, At: CFrame, Lengths: { number }, Marks: TMarks }
type TMarks = { Glow: kitLayers.TLayers, Scorch: kitLayers.TLayers }
export type TFx = {
	Hosts: { [string]: any },
	Lamps: { [string]: { Part: BasePart, Light: PointLight, Shown: number } },
	LastAt: Vector3?,
	ScorchAt: Vector3?,
	GustAt: number,
	StrokeAt: Vector3?,
	-- The pass's road: its beds still alight, each with when its lengths were laid; what they are thrown from; where the last
	-- length was laid, and how many have been.
	Road: { TRoadBed },
	RoadPool: dragonFireFx.TPool,
	-- What each of those marks the floor with: a copy a bed, where one a length was twenty more to draw.
	RoadMarks: { [dragonFireFx.THost]: TMarks },
	RoadAt: Vector3?,
	RoadLaid: number,
	RoadClock: number,
	-- Where its light last stood over the front, and since when there is none.
	FootAt: Vector3?,
	FootGone: number,
}

local kit = heldFx.Kit(kitLayers.New({
	Ring = true,
	Scorch = true,
	Afterglow = true,
	Core = true,
}))
-- (a burst's copy stands still until it is burnt out: dragonFireFx's head)
kitLayers.KeepApart(kit)
local random = Random.new()
local spare: { TFx } = {}
local warned = false

local function tier(): number
	return GraphicsQualityController.Tier()
end

-- ============================== What is thrown ==============================

local function template(name: string): Instance?
	local found = kit.Templates
	if not found or not found.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		found = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = found
	end
	local one = if found then found:FindFirstChild(name) else nil
	if not one and not warned then
		warned = true
		warn(`[dragonFormFx] no ReplicatedStorage.Effects.{KIT}.{name}`)
	end
	return one
end

local function throw(name: string, counts: { [string]: number }, at: Vector3, up: Vector3?, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, count in counts do
		local emitter = layers.Emitters[layer]
		if emitter then fxBudget.Emit(emitter, count, at) end
	end
end

-- How many puffs a handful is, by the kit's layer (one of any other). A clump of them is the house's dust, one alone a ball.
local HANDFUL = table.freeze({ Puff = 3 }) :: { [string]: number }

-- `count` handfuls of dust off the floor out from `at`, each its own way, beginning `first` studs from it: the house's own,
-- as Bull Rush kicks it up (one pale tone that no light touches, near solid as it opens, turning, gone thin).
local function dustPuffs(at: Vector3, count: number, size: number, first: number)
	if not template("Dust") then return end
	local bigger = Tune.DUST_BIGGER[tier()]
	local turn = random:NextNumber(0, 2 * math.pi)
	for index = 1, count do
		-- (never spaced evenly: that is a ring of balls)
		local angle = turn + (index + random:NextNumber(-0.4, 0.4)) * 2 * math.pi / count
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local spot = at + out * (first * random:NextNumber(0.75, 1.2)) + UP * 0.5
		local layers = kitLayers.PlaceSized(kit, "Dust", size * bigger, spot, out + UP * 0.12)
		for layer, emitter in layers.Emitters do
			fxBudget.Emit(emitter, HANDFUL[layer] or 1, spot)
		end
	end
end

-- The same all round a blow, as many as the graphics afford.
local function dustRing(at: Vector3, count: number, size: number, first: number)
	if not fxBudget.IsDrawn(at) then return end
	dustPuffs(at, math.max(3, math.round(count * Tune.DUST_SHARE[tier()])), size, first)
end

local function airDust(at: Vector3, way: Vector3, size: number)
	if not template("AirDust") or not fxBudget.IsDrawn(at) then return end
	local layers = kitLayers.PlaceSized(kit, "AirDust", size, at + UP * 0.6, way + UP * 0.1)
	for _, emitter in layers.Emitters do
		fxBudget.Emit(emitter, 3, at)
	end
end

local function floorUnder(at: Vector3): Vector3
	local found = dragonFireFx.FloorUnder(at, 2, 60)
	return (found or at - UP * 3) + UP * 0.06
end

-- ============================== What rides the bodies ==============================

type TFire = houseFire.TFire

local function fire(
	size: number,
	life: { number },
	speed: { number },
	spread: number,
	rise: number,
	drag: number
): TFire
	return {
		Size = size,
		Life = NumberRange.new(life[1], life[2]),
		Speed = NumberRange.new(speed[1], speed[2]),
		Spread = spread,
		Rise = rise,
		Drag = drag,
	}
end

local CHEST = fire(0.75, { 0.18, 0.32 }, { 2, 5 }, 60, 14, 2)
local COMET = fire(1.5, { 0.2, 0.42 }, { 1, 7 }, 180, 9, 3)
local COMET_HOT = fire(1.15, { 0.12, 0.24 }, { 1, 5 }, 180, 6, 3)
local WAVE = fire(1.7, { 0.3, 0.55 }, { 16, 34 }, 13, 10, 3.4)
local LICK = fire(1.3, { 0.2, 0.42 }, { 3, 9 }, 180, 13, 2.5)
local EMBER = fire(0.8, { 0.35, 0.7 }, { 1, 5 }, 180, 11, 1.6)

local FOOT = fire(6.2, { 0.34, 0.62 }, { 9, 27 }, 26, 14, 2.2)
local AHEAD = fire(5.2, { 0.36, 0.6 }, { 58, 84 }, 14, 9, 3)
local ROAD = fire(4.4, { 0.4, 0.75 }, { 4, 11 }, 24, 9, 2)

local function tongue(of: TFire, direction: Enum.NormalId?): (ParticleEmitter) -> ()
	return function(emitter)
		dragonFireFx.Cubes(emitter, of)
		if direction then emitter.EmissionDirection = direction end
	end
end
local function shade(of: TFire, direction: Enum.NormalId?): (ParticleEmitter) -> ()
	return function(emitter)
		houseFire.Shade(emitter, of)
		if direction then emitter.EmissionDirection = direction end
	end
end
-- The bigger cubes among them (dragonFireFx.Flame), `size` twice a cube's; `isBall`: thrown every way.
local function painted(size: number, of: TFire, isBall: boolean?, direction: Enum.NormalId?): (ParticleEmitter) -> ()
	local own = table.clone(of)
	own.Size = size
	return function(emitter)
		dragonFireFx.Flame(emitter, own, isBall)
		if direction then emitter.EmissionDirection = direction end
	end
end
local function ball(isShade: boolean): (ParticleEmitter) -> ()
	return function(emitter)
		if isShade then
			houseFire.BodyShade(emitter, 3.2)
		else
			houseFire.Body(emitter, 3.4)
		end
		emitter.Lifetime = if isShade then NumberRange.new(0.1, 0.17) else NumberRange.new(0.09, 0.15)
		emitter.Speed = if isShade then NumberRange.new(5, 15) else NumberRange.new(3, 12)
		emitter.LockedToPart = true
	end
end
local LICKS = table.freeze({ Flame = painted(4.6, LICK), Fire = tongue(LICK), Shade = shade(LICK) })
local ROADS = table.freeze({
	Flame = painted(8.5, ROAD),
	Fire = tongue(ROAD),
	Shade = shade(ROAD),
	Soot = function(emitter: ParticleEmitter)
		houseFire.Soot(emitter, 6)
	end,
})

-- Every host, by name: its box and what it throws.
local HOSTS: { [string]: { Size: Vector3, Fires: { [string]: (ParticleEmitter) -> () } } } = table.freeze({
	Chest = {
		Size = Vector3.new(1.8, 1.6, 1.2),
		Fires = { Flame = painted(2.6, CHEST), Fire = tongue(CHEST) },
	},
	Comet = {
		Size = Vector3.new(2.4, 1.8, 2),
		Fires = {
			Flame = painted(4.4, COMET, true),
			Fire = tongue(COMET),
			Hot = tongue(COMET_HOT),
			Shade = shade(COMET),
			Soot = function(emitter)
				houseFire.Soot(emitter, 3.2)
			end,
		},
	},
	Skirt = {
		Size = Vector3.new(3, 1.1, 3.5),
		Fires = {
			LeftFlame = painted(5, WAVE, false, Enum.NormalId.Left),
			RightFlame = painted(5, WAVE, false, Enum.NormalId.Right),
			Left = tongue(WAVE, Enum.NormalId.Left),
			LeftShade = shade(WAVE, Enum.NormalId.Left),
			Right = tongue(WAVE, Enum.NormalId.Right),
			RightShade = shade(WAVE, Enum.NormalId.Right),
		},
	},
	-- The pass's: a wide front that stands up where the flame meets the floor and runs on ahead; the road burning behind it.
	Foot = {
		Size = Vector3.new(20, 1.2, 5),
		Fires = {
			Flame = painted(13, FOOT),
			Billow = painted(14, FOOT, true),
			Fire = tongue(FOOT),
			Shade = shade(FOOT),
			Ahead = tongue(AHEAD, Enum.NormalId.Front),
			Body = function(emitter)
				houseFire.Body(emitter, 7.5)
				emitter.Lifetime = NumberRange.new(0.3, 0.5)
				emitter.Speed = NumberRange.new(4, 14)
			end,
		},
	},
	Ball = {
		Size = Vector3.new(3, 3, 4),
		Fires = { Flame = painted(5, COMET, true), Fire = ball(false), Shade = ball(true) },
	},
	Embers = {
		Size = Vector3.new(2, 2, 3),
		Fires = { Flame = painted(4.4, EMBER), Fire = tongue(EMBER), Shade = shade(EMBER) },
	},
	Hips = { Size = Vector3.new(3, 3, 4), Fires = LICKS },
	Neck = { Size = Vector3.new(2, 3, 2.4), Fires = LICKS },
	Head = { Size = Vector3.new(1.8, 2, 3), Fires = LICKS },
	TailA = { Size = Vector3.new(1.6, 1.4, 4), Fires = LICKS },
	TailB = { Size = Vector3.new(1, 1, 4), Fires = LICKS },
	ArmL = { Size = Vector3.new(3.4, 1, 1), Fires = LICKS },
	ArmR = { Size = Vector3.new(3.4, 1, 1), Fires = LICKS },
	HandL = { Size = Vector3.new(4, 1, 3), Fires = LICKS },
	HandR = { Size = Vector3.new(4, 1, 3), Fires = LICKS },
})

-- The licks: whose bone each rides, when it catches and for how long it is lit, when it dies and over how long, its rate.
local LICK_BEATS: { { Host: string, Bone: string, On: number, Catch: number, Off: number, Die: number, Rate: number } } =
	{
		{ Host = "ArmL", Bone = "WingFore_L", On = 0.89, Catch = 0.05, Off = 1.06, Die = 0.2, Rate = 74 },
		{ Host = "ArmR", Bone = "WingFore_R", On = 0.89, Catch = 0.05, Off = 1.06, Die = 0.2, Rate = 74 },
		{ Host = "HandL", Bone = "WingHand_L", On = 0.98, Catch = 0.07, Off = 1.18, Die = 0.2, Rate = 74 },
		{ Host = "HandR", Bone = "WingHand_R", On = 0.98, Catch = 0.07, Off = 1.18, Die = 0.2, Rate = 74 },
		{ Host = "TailA", Bone = "Tail2", On = 1.1, Catch = 0.03, Off = 1.24, Die = 0.12, Rate = 74 },
		{ Host = "TailB", Bone = "Tail5", On = 1.18, Catch = 0.05, Off = 1.34, Die = 0.2, Rate = 74 },
		{ Host = "Hips", Bone = "Hips", On = 1.2, Catch = 0.02, Off = 1.27, Die = 0.1, Rate = 74 },
		{ Host = "Neck", Bone = "Neck2", On = 1.26, Catch = 0.05, Off = 1.42, Die = 0.2, Rate = 74 },
		{ Host = "Head", Bone = "Head", On = 1.32, Catch = 0.08, Off = 1.6, Die = 0.22, Rate = 62 },
	}
local LICKS_FROM, LICKS_UNTIL = 0.89, 1.82

local ROAD_WIDE = Vector3.new(21, 0.8, 0)
local function newRoadHost(): dragonFireFx.THost
	return dragonFireFx.NewHost("FormRoad", ROAD_WIDE + Vector3.zAxis * 6, ROADS)
end

local function hostOf(fx: TFx, name: string): any
	local host = fx.Hosts[name]
	if host then return host end
	local made = HOSTS[name]
	host = dragonFireFx.NewHost(`Form{name}`, made.Size, made.Fires)
	fx.Hosts[name] = host
	return host
end

local function shine(fx: TFx, name: string, range: number, at: Vector3, brightness: number)
	local lamp = fx.Lamps[name]
	if not lamp then
		if brightness <= 0 then return end
		local part, light = dragonFireFx.NewLight(`Form{name}`, range)
		lamp = { Part = part, Light = light, Shown = 0 }
		fx.Lamps[name] = lamp
	end
	local shown = math.max(brightness, 0)
	if shown > 0 then dragonFireFx.Undim(lamp.Light) end
	if shown > 0 then lamp.Part.CFrame = CFrame.new(at) end
	if math.abs(shown - lamp.Shown) < 0.01 and (shown > 0) == (lamp.Shown > 0) then return end
	lamp.Shown = shown
	lamp.Light.Brightness = shown
end

function dragonFormFx.New(): TFx
	local fx = table.remove(spare)
		or {
			Hosts = {},
			Lamps = {},
			LastAt = nil,
			ScorchAt = nil,
			GustAt = 0,
			StrokeAt = nil,
			Road = {},
			RoadPool = dragonFireFx.NewPool(newRoadHost),
			RoadMarks = {},
			RoadAt = nil,
			RoadLaid = 0,
			RoadClock = 0,
			FootAt = nil,
			FootGone = 0,
		} :: TFx
	fx.LastAt, fx.ScorchAt, fx.StrokeAt = nil, nil, nil
	fx.GustAt = 0
	fx.FootAt, fx.FootGone, fx.RoadAt = nil, 0, nil
	for _, bed in fx.Road do
		bed.Host.IsHeld = false
	end
	table.clear(fx.Road)
	return fx
end

-- Out: what is in the air dies by itself, its hosts wait for the next.
function dragonFormFx.Free(fx: TFx)
	for _, lamp in fx.Lamps do
		dragonFireFx.Dim(lamp.Light, Tune.DIMS)
		lamp.Shown = 0
	end
	table.insert(spare, fx)
end

-- ============================== The change ==============================

local function between(at: number, from: number, to: number): boolean
	return at > from and at < to
end

local function stepLeap(fx: TFx, state: TState, way: Vector3)
	local age, dt, at = state.Age, state.Dt, state.At
	local base = state.Base.Position
	local function waited(beat: number): boolean
		return state.Last < beat and age >= beat
	end

	-- The press: the wings' snap beats dust off the floor; light and embers are drawn into the chest until it goes.
	if waited(0.11) then
		local right = state.Base.RightVector
		dustRing(floorUnder(base + UP), 8, 1.2, 3.4)
		for _, side in { -1, 1 } do
			local out = right * side + UP * 0.5 - way * 0.3
			throw("Gust", { Grit = 7 }, base + right * (side * 5) + UP * 4.5 - way, out, 1.3)
		end
	end
	if between(age, 0.02, 0.3) then
		local gather = template("Gather")
		if gather then
			local layers = kitLayers.Place(kit, "Gather", at)
			fxBudget.Emit(layers.Emitters.Motes, 90 * smooth(age / 0.15) * dt, at)
		end
	end
	local torso = state.Torso
	if torso then
		local host = hostOf(fx, "Chest")
		dragonFireFx.Place(host, torso * CFrame.new(0, 0.25, -0.7))
		local rate = (16 + 110 * smooth((age - 0.08) / 0.3)) * (1 - 0.6 * smooth((age - 0.5) / 0.2))
		dragonFireFx.Feed(host, "Fire", rate * 0.8 * dt)
		dragonFireFx.Feed(host, "Flame", rate * 0.16 * dt)
	end

	-- The leap: the beat's kick on the floor, then fire streams off the body, and a bow wave of it to either side.
	if waited(Beats.LEAP + 0.03) then
		local foot = floorUnder(base + UP)
		throw("LeapKick", { Puffs = 5, Sparks = 12, Scorch = 1 }, foot, nil, 1.4)
		throw("Burst", { Shell = 9, Sparks = 10, Embers = 5 }, foot + UP * 0.8, nil, 0.75)
		dustRing(foot, 7, 1.9, 3)
	end
	local last = fx.LastAt
	local path = if last then at - last else Vector3.zero
	if between(age, Beats.LEAP + 0.05, 1.22) and path.Magnitude > 0.05 then
		local host = hostOf(fx, "Comet")
		local size = 1 + 1.1 * smooth((age - 0.9) / 0.25)
		-- Under them and behind: the player is seen over it.
		local middle = at - path * 0.5 - path.Unit * (3 * size) - UP * (0.9 * size)
		local length = Vector3.new(1.9 * size, 1.5 * size, path.Magnitude + 1.5)
		dragonFireFx.Place(host, CFrame.lookAt(middle, middle + path), length)
		local studs = path.Magnitude * (1 - smooth((age - 1.02) / 0.2))
		dragonFireFx.Feed(host, "Flame", studs * 0.2)
		dragonFireFx.Feed(host, "Fire", studs * 0.95)
		dragonFireFx.Feed(host, "Hot", studs * 0.25)
		dragonFireFx.Feed(host, "Shade", studs * 0.22)
		dragonFireFx.Feed(host, "Soot", studs * 0.12)
	end
	if between(age, Beats.LEAP + 0.06, 1.12) then
		local ground = floorUnder(at)
		local host = hostOf(fx, "Skirt")
		local fade = 1 - smooth((age - 0.92) / 0.2)
		local bow = floorUnder(at + way * 1.8) + UP * 1.1
		local wide = Vector3.new(2 + 2 * smooth((age - 0.85) / 0.3), 1.1, 3.5)
		dragonFireFx.Place(host, CFrame.lookAt(bow, bow + way), wide)
		dragonFireFx.Feed(host, "LeftFlame", 14 * fade * dt)
		dragonFireFx.Feed(host, "RightFlame", 14 * fade * dt)
		dragonFireFx.Feed(host, "Left", 60 * fade * dt)
		dragonFireFx.Feed(host, "Right", 60 * fade * dt)
		dragonFireFx.Feed(host, "LeftShade", 14 * fade * dt)
		dragonFireFx.Feed(host, "RightShade", 14 * fade * dt)
		local level = tier()
		local scorched = fx.ScorchAt
		if not scorched or (ground - scorched).Magnitude > Tune.SCORCH_STEP[level] then
			fx.ScorchAt = ground
			local size = (0.7 + 0.4 * smooth((age - 0.8) / 0.3)) * (if level == 1 then 1.5 else 1)
			local off = Vector3.new(random:NextNumber(-0.5, 0.5), random:NextNumber(0, 0.03), 0)
			throw("Scorch", { Scorch = 1, Cinders = 3 }, ground + off, nil, size)
			throw("Burning", { Flames = 4, Embers = 3 }, ground + off * 3 + UP * 0.1, nil, 1.2)
		end
	end
end

local function stepParts(fx: TFx, state: TState, way: Vector3)
	local age, dt, at = state.Age, state.Dt, state.At
	local boneAt = state.BoneAt
	if boneAt and between(age, LICKS_FROM, LICKS_UNTIL) then
		for _, lick in LICK_BEATS do
			local hot = smooth((age - lick.On) / lick.Catch) * (1 - smooth((age - lick.Off) / lick.Die))
			if hot < 0.03 then continue end
			local bone = boneAt(lick.Bone)
			if not bone then continue end
			local host = hostOf(fx, lick.Host)
			dragonFireFx.Place(host, bone, HOSTS[lick.Host].Size * state.Size)
			dragonFireFx.Feed(host, "Flame", lick.Rate * 0.2 * hot * dt)
			dragonFireFx.Feed(host, "Fire", lick.Rate * 0.8 * hot * dt)
			if tier() > 1 then dragonFireFx.Feed(host, "Shade", 14 * hot * dt) end
		end
	end

	-- The two bodies change behind this, and it is thrown off at once.
	if between(age, Beats.TAIL - 0.09, Beats.BODY) then
		local host = hostOf(fx, "Ball")
		local size = 2.6 + 2 * smooth((age - Beats.TAIL + 0.09) / 0.12)
		local middle = at - way * 0.9 - UP * 0.4
		dragonFireFx.Place(host, CFrame.lookAt(middle, middle + way), Vector3.new(size, size * 0.95, size * 1.7))
		dragonFireFx.Feed(host, "Flame", 34 * dt)
		dragonFireFx.Feed(host, "Fire", 230 * dt)
		dragonFireFx.Feed(host, "Shade", 60 * dt)
	end
	if state.Last < Beats.BODY + 0.012 and age >= Beats.BODY + 0.012 then
		local counts = { Afterglow = 1, Streaks = 16, Pops = 6, Shell = 8, ShellShade = 3, Sparks = 14 }
		throw("Swap", counts, at - way, nil, 0.85)
	end
end

local function stepStroke(fx: TFx, state: TState, way: Vector3)
	local age, last = state.Age, state.Last
	local boneAt = state.BoneAt
	if last < 1.47 and age >= 1.47 and boneAt then
		for _, side in { "L", "R" } do
			local hand = boneAt(`WingHand_{side}`)
			if hand then throw("Gust", { Grit = 9, Dust = 3 }, hand.Position - UP * 2, way * 0.12 - UP, 2.2) end
		end
	end
	if last < Beats.STROKE and age >= Beats.STROKE then
		local ground = floorUnder(state.At)
		fx.StrokeAt = ground
		dustRing(ground, 8, 2.1, 4)
		if tier() > 1 then dustRing(ground, 5, 1.5, 9) end
	end

	-- And on ahead of it, to where the fire will land: who stands there is thrown as it goes by.
	local from = fx.StrokeAt
	if not from or not between(age, Beats.STROKE + 0.02, Beats.FLAME + 0.1) then return end
	local run = (age - Beats.STROKE) * DragonFormCore.Tune.GUST_SPEED
	local level = tier()
	if run - fx.GustAt < Tune.GUST_STEP[level] then return end
	fx.GustAt = run
	local right = Vector3.new(-way.Z, 0, way.X)
	for _, side in if level == 1 then { 0 } else { -1, 1 } do
		local spot = floorUnder(from + way * run + right * (side * random:NextNumber(3, 8)) + UP * 6)
		airDust(spot, (way + right * (side * 0.45)).Unit, 2)
	end
end

-- ============================== Its beats ==============================

function dragonFormFx.Step(fx: TFx, state: TState)
	local way = state.Base.LookVector

	local age, at = state.Age, state.At
	if age < 1.25 then stepLeap(fx, state, way) end
	if age < LICKS_UNTIL then stepParts(fx, state, way) end
	if age > 1.4 and age < Beats.FLAME + 0.2 then stepStroke(fx, state, way) end
	local lit = 0.38 * smooth((age - 0.05) / 0.35) + 0.22 * smooth((age - 0.95) / 0.2)
	shine(fx, "Chest", Tune.CHEST_RANGE, at - UP * 0.3, lit * (1 - smooth((age - 1.28) / 0.45)))
	local swapped = smooth((age - Beats.TAIL) / 0.08) * (1 - smooth((age - Beats.BODY - 0.02) / 0.3))
	local belched = smooth((age - Beats.FLAME) / 0.05) * (1 - smooth((age - Beats.FLAME - 0.12) / 0.5))
	shine(fx, "Burst", Tune.BURST_RANGE, at, 0.6 * swapped + Tune.BURST_LIGHT * belched)
	fx.LastAt = at
end

-- The kit's `name`, for its owner to clone (nil until the kit is in the place).
dragonFormFx.Template = template

-- The flame bursts out of the jaws (`mouth` looks the way it goes), at `size` of the pass's.
function dragonFormFx.Belch(mouth: CFrame, size: number)
	local counts = { Afterglow = 1, Rays = 14, Shell = 22, ShellShade = 8, Streaks = 18, Sparks = 14 }
	local at = mouth.Position + mouth.LookVector * 3 * size
	throw("JawBurst", counts, at, nil, 2.4 * size)
end

-- The flame's foot first meets the floor at `at`.
function dragonFormFx.Caught(at: Vector3)
	local counts = { Fireball = 12, FireShade = 7, Shell = 18, ShellShade = 9, Embers = 12 }
	throw("Blast", counts, at + UP * 2, nil, 1.9)
	-- (no ring: in the dark of the cave it lay under the flames as an orange sheet)
	throw("BlastFloor", { Chips = 14 }, at + UP * 0.06, nil, 1.2)
	dustRing(at + UP * 0.06, 7, 1.9, 7)
end

-- A length of the road, laid at `at` (-Z the way it goes) at `now`: on the last bed while it lies on it, else on a new one that
-- begins with it.
local function layLength(fx: TFx, at: CFrame, now: number): TRoadBed?
	local level = tier()
	local long, step = Tune.ROAD_BED[level], Tune.ROAD_STEP[level]
	local last = fx.Road[#fx.Road]
	if last then
		local off = last.At:PointToObjectSpace(at.Position)
		local isOn = math.abs(off.X) < 4 and math.abs(off.Y) < 2 and math.abs(off.Z) < (long - step) / 2 + 1.5
		if isOn then
			table.insert(last.Lengths, now)
			return last
		end
	end
	local host = dragonFireFx.Rested(fx.RoadPool, Tune.ROAD_HOSTS[level])
	if not host then return nil end
	host.IsHeld = true
	local marks = fx.RoadMarks[host]
	if not marks then
		local glow, scorch = template("RoadGlow"), template("Scorch")
		if not glow or not scorch then return nil end
		marks = { Glow = kitLayers.CopyOf(kit, glow), Scorch = kitLayers.CopyOf(kit, scorch, 2.3) }
		fx.RoadMarks[host] = marks
	end
	local bed = { Host = host, At = at * CFrame.new(0, 0, -(long - step) / 2), Lengths = { now }, Marks = marks }
	dragonFireFx.Place(host, bed.At, ROAD_WIDE + Vector3.zAxis * long)
	table.insert(fx.Road, bed)
	return bed
end

-- One length's mark on the floor at `at`.
local function mark(layers: kitLayers.TLayers, counts: { [string]: number }, at: Vector3)
	layers.Attachment.CFrame = CFrame.new(at)
	for layer, count in counts do
		fxBudget.Emit(layers.Emitters[layer], count, at)
	end
end

local function feedRoad(fx: TFx, now: number, dt: number)
	local road = fx.Road
	local count = 0
	for index = #road, 1, -1 do
		local bed = road[index]
		while bed.Lengths[1] and now - bed.Lengths[1] > Tune.ROAD_SECONDS do
			table.remove(bed.Lengths, 1)
		end
		count += #bed.Lengths
		if bed.Lengths[1] then continue end
		bed.Host.IsHeld = false
		table.remove(road, index)
	end
	local each = Tune.ROAD_RATE * dt * math.min(count, Tune.ROAD_MOST) / math.max(count, 1)
	for _, bed in road do
		local lit = 0
		for _, since in bed.Lengths do
			local age = now - since
			lit += smooth(age / 0.08) * (1 - 0.6 * smooth((age - 0.45) / 0.6)) * (1 - smooth((age - 2.1) / 0.6))
		end
		local host = bed.Host
		dragonFireFx.Feed(host, "Flame", each * Tune.ROAD_FLAME * lit)
		dragonFireFx.Feed(host, "Fire", each * lit)
		dragonFireFx.Feed(host, "Shade", each * 0.34 * lit)
		dragonFireFx.Feed(host, "Soot", each * 0.02 * lit)
	end
end

-- The pass's fire where it meets the floor at `foot` (nil: it is over, what burns burns out), going the flat unit `way`: the
-- front standing up there, and the road it leaves alight for a moment (what burns on is the server's fires, dragonFireFx's).
function dragonFormFx.Road(fx: TFx, foot: Vector3?, way: Vector3, dt: number)
	if not foot and #fx.Road == 0 and not fx.FootAt then return end
	fx.RoadClock += dt
	local now = fx.RoadClock
	if foot then
		local turn = CFrame.lookAlong(Vector3.zero, way)
		local host = hostOf(fx, "Foot")
		dragonFireFx.Place(host, CFrame.new(foot + UP * 2.4) * turn * CFrame.Angles(math.rad(-24), 0, 0))
		for name, rate in Tune.FOOT do
			dragonFireFx.Feed(host, name, rate * dt)
		end
		fx.FootAt, fx.FootGone = foot + UP * 6, 0
		shine(fx, "Foot", 60, foot + UP * 6, Tune.FOOT_LIGHT * (0.92 + 0.08 * math.sin(now * 31)))
		local last = fx.RoadAt
		if not last or ((last - foot) * Vector3.new(1, 0, 1)).Magnitude > Tune.ROAD_STEP[tier()] then
			fx.RoadAt = foot
			fx.RoadLaid += 1
			local bed = layLength(fx, CFrame.new(foot + UP * 2.4) * turn, now)
			if bed then
				-- (half a length behind the front: laid under it, they were before it one frame and over it the next)
				local behind = foot - way * 3
				mark(bed.Marks.Glow, { Glow = 1 }, behind + UP * (0.09 + 0.004 * (fx.RoadLaid % 12)))
				mark(bed.Marks.Scorch, { Scorch = 1, Cinders = 5 }, behind + UP * 0.06)
			end
		end
	else
		-- It burns down where it last stood.
		fx.FootGone += dt
		local burns = 1 - smooth(fx.FootGone / Tune.DIMS)
		local host, stood = fx.Hosts.Foot, fx.FootAt
		if host and stood and burns > 0 then
			for name, rate in Tune.FOOT do
				dragonFireFx.Feed(host, name, rate * burns * dt)
			end
			shine(fx, "Foot", 60, stood, Tune.FOOT_LIGHT * burns)
		elseif stood then
			fx.FootAt = nil
			shine(fx, "Foot", 60, Vector3.zero, 0)
		end
	end
	feedRoad(fx, now, dt)
end

-- The air of a wing beat comes down on the floor under it, `size` of a whole one.
function dragonFormFx.Beat(at: Vector3, size: number)
	local ground = floorUnder(at)
	dustRing(ground, 7 * size, 2, 4)
	if tier() > 1 then dustRing(ground, 4.5 * size, 1.4, 9) end
end

-- It comes down at `at`: the hind feet's blow, or the hands' and the chest's, which breaks out to `reach`.
function dragonFormFx.Land(at: Vector3, reach: number, isWhole: boolean)
	local ground = at + UP * 0.06
	if not isWhole then
		dustRing(ground, 6, 1.8, 4)
		throw("LeapKick", { Puffs = 4, Sparks = 8, Scorch = 1 }, ground, nil, 1.6)
		return
	end
	local size = reach / 14
	throw("LeapKick", { Puffs = 8, Sparks = 18, Scorch = 1 }, ground, nil, 2.4 * size)
	throw(
		"Blast",
		{ Shell = 20, ShellShade = 10, Embers = 16, Fireball = 9, FireShade = 6 },
		at + UP * 1.4,
		nil,
		1.7 * size
	)
	throw("BlastFloor", { Chips = 18 }, ground, nil, 1.5 * size)
	throw("Scorch", { Scorch = 1, Cinders = 10 }, ground + UP * 0.02, nil, 2.6 * size)
	dustRing(ground, 9, 2.4, 6)
	dustRing(ground, 6, 1.7, 12)
end

-- One of its feet comes down at `at`, `weight` (0 to 1) of the heaviest.
function dragonFormFx.Footfall(at: Vector3, weight: number)
	if weight < 0.35 or not fxBudget.IsDrawn(at) then return end
	-- A handful, two under the heaviest: it walks for a long time.
	dustPuffs(at + UP * 0.06, if weight > 0.75 then 2 else 1, 0.5 + 0.4 * weight, 1.4)
end

-- It goes at once, wherever it is: a last breath of embers where it was.
function dragonFormFx.Vanish(at: Vector3)
	throw("Burst", { Shell = 4, Sparks = 8, Embers = 10 }, at, nil, 1)
	dustRing(floorUnder(at), 4, 1.4, 3)
end

-- Once a frame, after everything it throws that frame.
function dragonFormFx.EndFrame()
	kitLayers.EndFrame(kit)
end

-- What the way back (dragonBackFx) throws its own beats with.
dragonFormFx.Throw = throw
dragonFormFx.DustRing = dustRing
dragonFormFx.FloorUnder = floorUnder
dragonFormFx.HostOf = hostOf
dragonFormFx.Shine = shine
dragonFormFx.FireOf = fire
dragonFormFx.TongueOf = tongue
dragonFormFx.ShadeOf = shade

return dragonFormFx
