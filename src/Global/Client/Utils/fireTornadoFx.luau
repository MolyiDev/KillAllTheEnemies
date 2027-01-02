-- The Dragon's tornado of fire as it is seen. Its body is light: broad soft bands, each wound round the half of the funnel that
-- faces the eye (and a few round its far side, behind), running the way it turns and climbing it one after another, gold at the
-- foot and deep red at the lip: from anywhere they are an outline and a turn. Outside them ride the house fire's cubes
-- (dragonFireFx.Cubes), on an unseen part that turns, so each goes round and up its wall. What it lifts goes round inside,
-- seen through the light (FrameOf). Its top lags behind its foot as it travels, so it leans; fire is flung off its rim, dust is
-- drawn in at its foot. It is beaten up in two beats, grows as it drinks the floor's fire, falls in on itself and blows. The
-- kit is dragonFireFx's.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local blasts = require(script.Parent.blasts)
local dragonFireFx = require(script.Parent.dragonFireFx)
local fxBudget = require(script.Parent.fxBudget)
local houseFire = require(script.Parent.houseFire)
local DragonFireCore = require(ReplicatedStorage.GlobalShared.Core.DragonFireCore)

local fireTornadoFx = {}

-- Told where one goes off, and how far it reaches, as it is seen to: the view's shake and the sounds.
fireTornadoFx.OnBlast = nil :: ((key: any, at: Vector3, reach: number) -> ())?

local UP = Vector3.yAxis
local TAU = 2 * math.pi
local Twister = DragonFireCore.Tornado

local Flame = houseFire.Flame
-- The streams, by tier: how many wind up it, from how many places round its foot they are thrown in turn, and all their cubes
-- a second. A cube is up in CLIMB seconds, going round SPIN times a second; a stream itself goes round only WIND times.
local STREAMS = table.freeze({ 2, 3, 3 }) :: { number }
local SLOTS = table.freeze({ 8, 12, 12 }) :: { number }
local RATE = table.freeze({ 26, 95, 150 }) :: { number }
local Swirl = table.freeze({
	CLIMB = 0.86,
	SPIN = 1.3,
	WIND = 0.34,
	-- A cube is this share of the funnel's radius, no more nor less than these.
	OUT = 1.08,
	CUBE = 0.27,
	CUBE_LEAST = 1,
	CUBE_MOST = 4.4,
	SPREAD = 4,
	-- For each cube so much of its burnt twin.
	TWIN = 0.12,
	-- Its places are written again once its size is this much another.
	STEP = 0.12,
	-- The heat within it, a second, against its radius.
	HEAT = 7,
	HEAT_SIZE = 1.7,
	-- They stand this far out before what is lifted inside, toward the view.
	BEFORE = 3,
})

-- The bands, by tier: how many climb its near side and how many its far side. One is up in CLIMB seconds, going from one side of the
-- funnel to the other RISE of its height higher; it is as tall as its share of the funnel times TALL, less at
-- the foot; CLEAR at its strongest, come and gone over FADE of the way.
local BANDS = table.freeze({ 4, 6, 7 }) :: { number }
local BEHIND = table.freeze({ 1, 2, 2 }) :: { number }
-- Two more never climb: its lip, before and behind, the mouth it is known by.
local LIP = 2
local Wind = table.freeze({
	CLIMB = 1.5,
	-- It ends SHORT of the funnel's outline as seen from where the eye is (nearer, less of it is seen): right on it a band is
	-- end-on to the eye and splinters.
	SHORT = math.rad(13),
	LEAST = math.rad(26),
	BEHIND_ARC = math.rad(58),
	RISE = 0.2,
	-- The lip: where it stands, how tall it is of the funnel, how clear.
	LIP_AT = 0.96,
	LIP_TALL = 0.2,
	LIP_CLEAR = 0,
	-- Drawn narrower at the foot and wider at the mouth than it takes hold: these shares of its true width.
	FOOT = 0.78,
	MOUTH = 1.2,
	TALL = 2.8,
	CLEAR = 0.04,
	FADE = 0.14,
	-- Those behind: only up its upper part, where the mouth lets them be seen, darker and further.
	BEHIND_FROM = 0.45,
	BEHIND_CLEAR = 0.3,
	-- Colours and clearness are told in this many steps: nothing is made anew while it turns.
	STEPS = 16,
})
local WIND_COLORS, WIND_CLEAR = {}, {}
for index = 0, Wind.STEPS do
	local share = index / Wind.STEPS
	local color = if share < 0.4
		then Color3.fromRGB(255, 226, 112):Lerp(Color3.fromRGB(255, 146, 34), share / 0.4)
		else Color3.fromRGB(255, 146, 34):Lerp(Color3.fromRGB(232, 66, 16), (share - 0.4) / 0.6)
	WIND_COLORS[index] = ColorSequence.new(color)
	WIND_CLEAR[index] = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.18, share),
		NumberSequenceKeypoint.new(0.82, share),
		NumberSequenceKeypoint.new(1, 1),
	})
end

local Tune = table.freeze({
	-- Its foot is drawn toward the server's word at this rate (a second); its size too.
	FOLLOW = 12,
	SWELL = 7,
	-- The top is where the foot was this long ago, and sways this share of its radius round, this often a second.
	LAG = 0.42,
	SWAY = 0.16,
	SWAY_RATE = 0.8,
	-- How often where it was is kept.
	KEPT_EVERY = 0.03,
	-- Fire flung off it (a second): loose cubes, their deep twin, embers over its mouth, soot; what is drawn in at
	-- its foot.
	FLUNG = 34,
	FLUNG_SHADE = 16,
	EMBERS = 20,
	SOOT = 7,
	SKIRT = 30,
	SKIRT_SHADE = 14,
	DUST_EVERY = 0.16,
	-- The loose cubes go LUMP at once, each lump from a host that stands where it threw until they are dead
	-- (dragonFireFx.Rested), so many of them at the most by tier: off the wall, and round its foot.
	LUMP = 5,
	FLING_POOL = table.freeze({ 3, 5, 6 }) :: { number },
	SKIRT_POOL = table.freeze({ 2, 3, 4 }) :: { number },
	-- Its embers and soot come out of its mouth: so much of its height from the top down.
	MOUTH_TALL = 0.4,
	LIGHT = 0.35,
	LIGHT_RANGE = 40,
	SCORCH_STUDS = 5,
	-- It is beaten up: how much of it stands after the first beat, and the last of it comes with an overshoot.
	FIRST_BEAT = 0.34,
	SETTLE = 0.3,
	-- It falls in on itself over COLLAPSE (DragonFireCore's), to this share of its width and height.
	PINCH = 0.24,
	SQUASH = 0.72,
	-- Out with nothing dealt, it unwinds over this.
	UNWIND = 0.35,
	-- Whichever way it went, its light opens out by APART and comes to nothing over FADES, its lamp too; its last cubes fly
	-- out their time, and embers and smoke hang where it stood for LINGERS (a second). GONE: nothing of it is left to see.
	FADES = 0.55,
	APART = 0.7,
	LINGERS = 0.6,
	LAST_EMBERS = 60,
	LAST_SOOT = 12,
	GONE = 1.3,
	-- With the view this near its middle (its radii) it thins, by so much.
	NEAR = 2.1,
	NEAR_CLEAR = 0.6,
	-- Its body's bank as it goes round, and how fast it tumbles once thrown (turns).
	BANK = 0.9,
	INSIDE = 0.5,
	-- What it throws and what its blast kills is flung by this much.
	THROW_FORCE = 0.75,
	VIEW_STUDS = 60,
	BLAST_FORCE = 1,
	BLAST_LIFT = 1.35,
	BLAST_HELD = 0.7,
})

-- The part that turns, and round it the places its streams are thrown from.
type TSwirl = {
	Part: BasePart,
	Slots: {
		{
			Point: Attachment,
			Cubes: ParticleEmitter,
			Twin: ParticleEmitter,
			Points: ParticleEmitter,
		}
	},
	Heat: ParticleEmitter,
	Tier: number,
	-- Its size as last written, how far it has turned, and what each stream is owed.
	Size: number,
	Turned: number,
	Owed: { number },
	Warmth: number,
	Bands: { TBand },
	-- How far the bands have climbed, in their own lengths of time.
	Climbed: number,
}
type TBand = {
	Beam: Beam,
	From: Attachment,
	To: Attachment,
	IsBehind: boolean,
	IsLip: boolean,
	-- Where on the way it starts, and as last written: its colour, clearness and width.
	Start: number,
	Color: number,
	Clear: number,
	Wide: number,
}
type TTornado = {
	Swirl: TSwirl,
	Wanted: Vector3,
	At: Vector3,
	Radius: number,
	WantedRadius: number,
	Age: number,
	SpinUp: number,
	Spin: number,
	-- Where its foot was, newest first, one every KEPT_EVERY.
	Trail: { Vector3 },
	KeptAt: number,
	DustAt: number,
	Scorched: Vector3,
	Light: PointLight,
	Lamp: BasePart,
	Flings: dragonFireFx.TPool,
	Skirts: dragonFireFx.TPool,
	FlingOwed: number,
	SkirtOwed: number,
	-- What hangs over its mouth, thrown from its own middle there.
	Mouth: dragonFireFx.THost,
	HasBeaten: boolean,
	-- Its end: since when (its Age), the blast's reach (0: it only goes out), and whether it has gone off.
	EndsAt: number?,
	Reach: number,
	-- Since it was over, how wide and tall it stood then, and how much of it.
	Gone: number,
	Wide: number,
	Tall: number,
	Share: number,
}

local tornados: { [any]: TTornado } = {}
local spareSwirls: { TSwirl } = {}
local spare: { TTornado } = {}
-- Over: what is left of them comes apart.
local going: { TTornado } = {}
local random = Random.new()
-- The blasts just gone off: what they kill is thrown out of them.
local blown: { { At: Vector3, Reach: number, Until: number } } = {}
local clock = 0

local function smooth(x: number): number
	local u = math.clamp(x, 0, 1)
	return u * u * (3 - 2 * u)
end

-- ============================== The streams ==============================

local CLIMB = {
	Size = 1,
	Life = NumberRange.new(Swirl.CLIMB * 0.92, Swirl.CLIMB),
	Speed = NumberRange.new(1),
	Spread = Swirl.SPREAD,
	Rise = 0,
	Drag = 0,
}
-- Gold at its foot and red only by its mouth.
local CLIMB_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Yellow),
	ColorSequenceKeypoint.new(0.16, Flame.Amber),
	ColorSequenceKeypoint.new(0.45, Flame.Orange),
	ColorSequenceKeypoint.new(0.8, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.Deep),
})

local function newBands(tier: number, folder: Instance): { TBand }
	local bands = {}
	local template = dragonFireFx.Template("Wind")
	if not template or not template:IsA("Beam") then return bands end
	local host = Instance.new("Part")
	host.Name = "FireWind"
	host.Anchored = true
	host.CanCollide, host.CanQuery, host.CanTouch, host.CastShadow = false, false, false, false
	host.Transparency = 1
	host.Size = Vector3.one * 0.2
	host.CFrame = CFrame.identity
	local near, far = BANDS[tier], BEHIND[tier]
	for index = 1, near + far + LIP do
		local isLip = index > near + far
		local isBehind = index > near and index ~= near + far + 1
		local beam = template:Clone()
		local from, to = Instance.new("Attachment"), Instance.new("Attachment")
		from.Parent, to.Parent = host, host
		beam.Attachment0, beam.Attachment1 = from, to
		-- (a hair apart: level with the eye they are all as far)
		beam.ZOffset = (if isBehind then -2 else 1) + index * 0.03
		beam.Enabled = false
		beam.Parent = host
		bands[index] = {
			Beam = beam,
			From = from,
			To = to,
			IsBehind = isBehind,
			IsLip = isLip,
			Start = if isBehind then (index - near) / far else index / near,
			Color = -1,
			Clear = -1,
			Wide = 0,
		}
	end
	host.Parent = folder
	return bands
end

local function newSwirl(tier: number): TSwirl
	local part = Instance.new("Part")
	part.Name = "FireSwirl"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = Vector3.one
	local slots = {}
	for index = 1, SLOTS[tier] do
		local point = Instance.new("Attachment")
		point.Name = `Slot{index}`
		point.Parent = part
		local function rides(emitter: ParticleEmitter)
			emitter.LockedToPart = true
			emitter.Drag = 0
			emitter.Acceleration = Vector3.zero
		end
		slots[index] = {
			Point = point,
			Cubes = dragonFireFx.NewEmitter(point, "Cubes", function(emitter)
				dragonFireFx.Cubes(emitter, CLIMB)
				emitter.Color = CLIMB_COLOR
				emitter.ZOffset = Swirl.BEFORE
				rides(emitter)
			end),
			Twin = dragonFireFx.NewEmitter(point, "Twin", function(emitter)
				houseFire.Shade(emitter, CLIMB)
				rides(emitter)
			end),
			Points = dragonFireFx.NewEmitter(point, "Points", function(emitter)
				dragonFireFx.Points(emitter, 2.4)
				emitter.Lifetime = NumberRange.new(Swirl.CLIMB * 0.8, Swirl.CLIMB * 1.15)
				emitter.SpreadAngle = Vector2.new(11, 11)
				rides(emitter)
			end),
		}
	end
	local heat = dragonFireFx.NewEmitter(part, "Heat", function(emitter)
		dragonFireFx.Heat(emitter, 4)
		emitter.Lifetime = NumberRange.new(0.4, 0.6)
		emitter.Speed = NumberRange.new(6, 12)
		emitter.SpreadAngle = Vector2.new(12, 12)
	end)
	part.Parent = dragonFireFx.Folder()
	return {
		Part = part,
		Slots = slots,
		Heat = heat,
		Tier = tier,
		Size = -1,
		Turned = 0,
		Owed = {},
		Warmth = 0,
		Bands = newBands(tier, dragonFireFx.Folder()),
		Climbed = 0,
	}
end

local function takeSwirl(): TSwirl
	local tier = GraphicsQualityController.Tier()
	for index = #spareSwirls, 1, -1 do
		local swirl = table.remove(spareSwirls, index) :: TSwirl
		if swirl.Tier == tier then return swirl end
		swirl.Part:Destroy()
		local band = swirl.Bands[1]
		if band and band.From.Parent then band.From.Parent:Destroy() end
	end
	return newSwirl(tier)
end

-- What still climbs is put out with it: the blast covers it, and the part is another's next.
local function giveSwirl(swirl: TSwirl)
	for _, slot in swirl.Slots do
		slot.Cubes:Clear()
		slot.Points:Clear()
		slot.Twin:Clear()
	end
	swirl.Heat:Clear()
	for _, band in swirl.Bands do
		band.Beam.Enabled = false
	end
	swirl.Size = -1
	table.clear(swirl.Owed)
	spareSwirls[#spareSwirls + 1] = swirl
end

-- The places round its foot, each looking up the funnel's wall, and how fast and big its cubes go for that.
local function sizeSwirl(swirl: TSwirl, radius: number, height: number)
	-- (outside the light)
	local foot = DragonFireCore.FunnelAt(radius, 0) * Wind.FOOT * Swirl.OUT
	local top = DragonFireCore.FunnelAt(radius, 1) * Wind.MOUTH * Swirl.OUT
	local cube = math.clamp(radius * Swirl.CUBE, Swirl.CUBE_LEAST, Swirl.CUBE_MOST)
	local speed = math.sqrt((top - foot) ^ 2 + height ^ 2) / (Swirl.CLIMB * 0.84)
	local mixed = cube * dragonFireFx.Look.Mixed
	-- Small where it is thin, big at its mouth, solid until it is flung out of it.
	local grow = NumberSequence.new({
		NumberSequenceKeypoint.new(0, cube * 0.4, mixed * 0.35),
		NumberSequenceKeypoint.new(0.35, cube * 0.75, mixed * 0.7),
		NumberSequenceKeypoint.new(0.84, cube * 1.35, mixed),
		NumberSequenceKeypoint.new(1, 0),
	})
	for index, slot in swirl.Slots do
		local turn = index / #swirl.Slots * TAU
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local up = (UP * height + out * (top - foot)).Unit
		local side = Vector3.new(-out.Z, 0, out.X)
		slot.Point.CFrame = CFrame.fromMatrix(out * foot, side, up)
		for _, emitter in { slot.Cubes, slot.Twin :: ParticleEmitter } do
			emitter.Speed = NumberRange.new(speed * 0.93, speed * 1.04)
			dragonFireFx.SetSize(emitter, grow)
		end
		slot.Points.Speed = NumberRange.new(speed * 0.9, speed * 1.15)
	end
	dragonFireFx.SetSize(swirl.Heat, NumberSequence.new(radius * Swirl.HEAT_SIZE, radius * Swirl.HEAT_SIZE * 1.3))
	swirl.Heat.Speed = NumberRange.new(height * 0.5, height * 1.2)
end

local function stepSwirl(
	swirl: TSwirl,
	foot: Vector3,
	top: Vector3,
	radius: number,
	height: number,
	share: number,
	pull: number,
	dt: number
)
	local size = radius + height * 0.37
	if math.abs(size - swirl.Size) > math.max(swirl.Size, 1) * Swirl.STEP then
		swirl.Size = size
		sizeSwirl(swirl, radius, height)
	end
	swirl.Turned += Swirl.SPIN * pull * dt
	local up = (top - foot).Unit
	local right = up:Cross(Vector3.zAxis).Unit
	swirl.Part.CFrame = CFrame.fromMatrix(foot, right, up) * CFrame.Angles(0, -swirl.Turned * TAU, 0)

	local streams, slots = STREAMS[swirl.Tier], #swirl.Slots
	local each = RATE[swirl.Tier] * share / streams
	for stream = 1, streams do
		local owed = (swirl.Owed[stream] or stream / streams) + each * dt
		local whole = math.floor(owed)
		swirl.Owed[stream] = owed - whole
		if whole < 1 then continue end
		-- Where the stream is in the world, seen from the part that has turned under it.
		local turn = stream / streams + clock * Swirl.WIND - swirl.Turned
		local slot = swirl.Slots[math.round(turn * slots) % slots + 1]
		fxBudget.Emit(slot.Cubes, whole, foot)
		if random:NextNumber() < whole * Swirl.TWIN then fxBudget.Emit(slot.Twin, 1, foot) end
		if random:NextNumber() < whole * dragonFireFx.Look.Points then fxBudget.Emit(slot.Points, 1, foot) end
	end
	swirl.Warmth += Swirl.HEAT * share * dt
	if swirl.Warmth < 1 then return end
	swirl.Warmth -= 1
	fxBudget.Emit(swirl.Heat, 1, foot)
end

local FLING = {
	Size = 1.5,
	Life = NumberRange.new(0.3, 0.6),
	Speed = NumberRange.new(16, 30),
	Spread = 14,
	Direction = Enum.NormalId.Front,
	Rise = 12,
	Drag = 2.4,
}
local SKIRT = {
	Size = 1.7,
	Life = NumberRange.new(0.28, 0.5),
	Speed = NumberRange.new(9, 20),
	Spread = 18,
	Direction = Enum.NormalId.Front,
	Rise = 16,
	Drag = 2.4,
}

local function newFling(): dragonFireFx.THost
	return dragonFireFx.NewHost("TornadoFire", Vector3.new(1.4, 3, 1.4), {
		Fire = function(emitter)
			dragonFireFx.Cubes(emitter, FLING)
		end,
		Shade = function(emitter)
			houseFire.Shade(emitter, FLING)
		end,
	})
end

local function newSkirt(): dragonFireFx.THost
	return dragonFireFx.NewHost("TornadoFoot", Vector3.new(1.5, 0.8, 1.5), {
		Fire = function(emitter)
			dragonFireFx.Cubes(emitter, SKIRT)
		end,
		Shade = function(emitter)
			houseFire.Shade(emitter, SKIRT)
		end,
	})
end

local function newMouth(): dragonFireFx.THost
	return dragonFireFx.NewHost("TornadoMouth", Vector3.one * 8, {
		Ember = function(emitter)
			local ember = table.clone(FLING)
			ember.Size, ember.Life, ember.Speed, ember.Spread, ember.Drag =
				0.7, NumberRange.new(0.6, 1.1), NumberRange.new(22, 40), 28, 1.6
			dragonFireFx.Cubes(emitter, ember)
		end,
		Soot = function(emitter)
			houseFire.Soot(emitter, 5)
			emitter.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.6),
				NumberSequenceKeypoint.new(0.5, 0.75),
				NumberSequenceKeypoint.new(1, 1),
			})
		end,
	})
end

-- Out of the fight: what is left of it comes apart by itself (stepGoing).
local function drop(key: any, tornado: TTornado)
	tornados[key] = nil
	tornado.Gone = 0
	dragonFireFx.Dim(tornado.Light, Tune.FADES)
	going[#going + 1] = tornado
end

-- `key`'s tornado is beaten up at `at`, to go in `spinUp` seconds with a radius of `radius` (one there already is told
-- where it really stands).
function fireTornadoFx.Begin(key: any, at: Vector3, radius: number, spinUp: number)
	local known = tornados[key]
	if known and not known.EndsAt then
		known.Wanted, known.WantedRadius = at, radius
		return
	end
	if known then drop(key, known) end
	local tornado = table.remove(spare)
	if not tornado then
		local lamp, light = dragonFireFx.NewLight("TornadoLight", Tune.LIGHT_RANGE)
		tornado = {
			Flings = dragonFireFx.NewPool(newFling),
			Skirts = dragonFireFx.NewPool(newSkirt),
			Mouth = newMouth(),
			Lamp = lamp,
			Light = light,
		} :: any
	end
	local made = tornado :: TTornado
	made.Swirl = takeSwirl()
	made.Wanted, made.At = at, at
	made.Radius, made.WantedRadius = radius, radius
	made.Age, made.SpinUp, made.Spin = 0, spinUp, random:NextNumber(0, 1)
	made.Trail, made.KeptAt = { at }, 0
	made.DustAt, made.Scorched = 0, at
	made.FlingOwed, made.SkirtOwed = 0, 0
	made.HasBeaten = false
	made.EndsAt, made.Reach = nil, 0
	made.Gone, made.Wide, made.Tall, made.Share = 0, 1, 1, 0
	dragonFireFx.Undim(made.Light)
	tornados[key] = made
end

function fireTornadoFx.Move(key: any, at: Vector3, radius: number)
	local tornado = tornados[key]
	-- One this client was not told the start of (it came in meanwhile): it stands there whole.
	if not tornado then
		fireTornadoFx.Begin(key, at, radius, 0)
		tornados[key].Age = Tune.SETTLE
		return
	end
	if tornado.EndsAt then return end
	tornado.Wanted, tornado.WantedRadius = at, radius
end

-- It is over: with a `reach` it falls in on itself and blows that far, else it only unwinds.
function fireTornadoFx.End(key: any, at: Vector3, reach: number)
	local tornado = tornados[key]
	if not tornado or tornado.EndsAt then return end
	tornado.EndsAt, tornado.Reach = tornado.Age, reach
	tornado.Wanted = at
end

function fireTornadoFx.IsUp(key: any): boolean
	local tornado = tornados[key]
	return tornado ~= nil and tornado.EndsAt == nil
end

-- How wide and tall it stands now against its own size: the beats that raise it, its collapse, its unwinding.
local function stance(tornado: TTornado): (number, number)
	local wide, tall = 1, 1
	local spinUp = tornado.SpinUp
	if tornado.Age < spinUp + Tune.SETTLE and spinUp > 0 then
		local beat = spinUp / 2
		local first = smooth(tornado.Age / (beat * 0.8)) * Tune.FIRST_BEAT
		local rest = math.clamp((tornado.Age - beat) / (beat + Tune.SETTLE), 0, 1)
		-- Out past itself and back: thrown up by the second beat.
		local over = 1 - (1 - rest) ^ 3 * math.cos(rest * 5.2)
		wide = first + (1 - Tune.FIRST_BEAT) * (if rest > 0 then over else 0)
		tall = wide * (0.35 + 0.65 * smooth(rest * 1.6))
	end
	local endsAt = tornado.EndsAt
	if endsAt then
		local since = tornado.Age - endsAt
		if tornado.Reach > 0 then
			local share = math.clamp(since / Twister.COLLAPSE, 0, 1)
			local pulled = share * share
			wide *= 1 - (1 - Tune.PINCH) * pulled
			tall *= 1 - (1 - Tune.SQUASH) * pulled
		else
			local share = smooth(since / Tune.UNWIND)
			wide *= 1 + 0.35 * share
			tall *= 1 - 0.9 * share
		end
	end
	return math.max(wide, 0.02), math.max(tall, 0.02)
end

-- Where its middle is at `share` of its height: the foot leads, the top comes after and sways.
local function middleAt(tornado: TTornado, share: number, height: number): Vector3
	local trail = tornado.Trail
	local back = share * Tune.LAG / Tune.KEPT_EVERY
	local index = math.floor(back) + 1
	local a = trail[math.min(index, #trail)]
	local b = trail[math.min(index + 1, #trail)]
	local at = a:Lerp(b, back % 1)
	local foot = tornado.At
	local sway = tornado.Radius * Tune.SWAY * share
	local turn = clock * Tune.SWAY_RATE * TAU - share * 2.4
	return Vector3.new(at.X + math.cos(turn) * sway, foot.Y + share * height, at.Z + math.sin(turn) * sway)
end

-- How wide its light stands at `share` of its height.
local function drawnAt(radius: number, share: number): number
	return DragonFireCore.FunnelAt(radius, share) * (Wind.FOOT + (Wind.MOUTH - Wind.FOOT) * share)
end

-- Its bands where they stand now: round the half of it the eye sees, whatever side that is.
local function drawBands(tornado: TTornado, wide: number, height: number, clear: number, pull: number, dt: number)
	local swirl = tornado.Swirl
	swirl.Climbed += dt * pull / Wind.CLIMB
	local eye = Workspace.CurrentCamera.CFrame.Position
	local toEye = (eye - tornado.At) * Vector3.new(1, 0, 1)
	local facing = if toEye.Magnitude > 0.1 then math.atan2(toEye.Z, toEye.X) else 0
	local radius = tornado.Radius * wide
	local near = BANDS[swirl.Tier]
	for _, band in swirl.Bands do
		local along = (band.Start + swirl.Climbed) % 1
		local strong = if band.IsLip
			then math.min(if tornado.Gone > 0 then 1 else wide, 1)
			else smooth(along / Wind.FADE) * smooth((1 - along) / Wind.FADE)
		local share = if band.IsLip
			then Wind.LIP_AT
			elseif band.IsBehind then Wind.BEHIND_FROM + (1 - Wind.BEHIND_FROM) * along
			else along
		local least = if band.IsLip then Wind.LIP_CLEAR elseif band.IsBehind then Wind.BEHIND_CLEAR else Wind.CLEAR
		local seen = math.round((1 - (1 - least) * strong * (1 - clear)) * Wind.STEPS)
		local beam = band.Beam
		if seen ~= band.Clear then
			band.Clear = seen
			beam.Transparency = WIND_CLEAR[seen]
			beam.Enabled = seen < Wind.STEPS
		end
		if seen >= Wind.STEPS then continue end
		local color = math.min(math.round((share + (if band.IsBehind then 0.1 else 0)) * Wind.STEPS), Wind.STEPS)
		if color ~= band.Color then
			band.Color = color
			beam.Color = WIND_COLORS[color]
		end
		local middle = facing + (if band.IsBehind then math.pi else 0)
		-- (the lip lies level: it is the rim of the thing)
		local rise = if band.IsLip then 0 else Wind.RISE
		local low, high = math.max(share - rise / 2, 0), math.min(share + rise / 2, 1)
		local ring = middleAt(tornado, share, height)
		local gap = ((eye - ring) * Vector3.new(1, 0, 1)).Magnitude
		local across0 = drawnAt(radius, share)
		local arc = if band.IsBehind
			then Wind.BEHIND_ARC
			else math.max(math.acos(math.clamp(across0 / math.max(gap, 0.1), 0, 1)) - Wind.SHORT, Wind.LEAST)
		local handle = 4 / 3 * math.tan(arc / 2)
		local climb = height * (high - low) / 3
		for side = 0, 1 do
			local at = if side == 0 then low else high
			local angle = middle + (if side == 0 then -arc else arc)
			local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
			local on = Vector3.new(-out.Z, 0, out.X)
			local across = drawnAt(radius, at)
			local spot = middleAt(tornado, math.min(at, 1), height) + out * across
			local way = on * (handle * across) + UP * climb
			local point = if side == 0 then band.From else band.To
			point.CFrame = CFrame.lookAt(spot, spot + way) * CFrame.Angles(0, math.pi / 2, 0)
			if side == 0 then
				beam.CurveSize0 = way.Magnitude
			else
				beam.CurveSize1 = way.Magnitude
			end
		end
		local tall = if band.IsLip then height * Wind.LIP_TALL else height / near * Wind.TALL * (0.62 + 0.5 * share)
		if math.abs(tall - band.Wide) > math.max(band.Wide, 0.2) * 0.04 then
			band.Wide = tall
			beam.Width0, beam.Width1 = tall * 0.92, tall * 1.08
		end
	end
end

local function blow(key: any, tornado: TTornado)
	local at, reach = tornado.At, tornado.Reach
	local size = reach / 13
	dragonFireFx.Burst("Blast", {
		Core = 1,
		Bloom = 1,
		LongBars = 4,
		DarkBars = 3,
		Afterglow = 1,
		Rays = 10,
		Streaks = 20,
		Pops = 8,
		Glints = 10,
		Fireball = 18,
		FireShade = 8,
		Shell = 20,
		ShellShade = 8,
		Sparks = 18,
		Embers = 16,
		Smoke = 4,
	}, at + UP * 2.5, UP, size)
	dragonFireFx.Burst("Ground", { Wash = 1, Cinders = 14 }, at, UP, reach / 7)
	local puffs = 12
	for index = 1, puffs do
		local turn = index / puffs * TAU
		local out = Vector3.new(math.cos(turn), 0.06, math.sin(turn))
		dragonFireFx.Burst("Dust", { Dust = 1 }, at + out * 2 + UP * 0.5, out, 1.7)
	end
	blasts.Add(at - UP * 2, reach, dragonFireFx.BURN, Tune.BLAST_LIFT)
	blown[#blown + 1] = { At = at - UP * 2, Reach = reach, Until = clock + Tune.BLAST_HELD }
	local onBlast = fireTornadoFx.OnBlast
	if onBlast then onBlast(key, at, reach) end
end

local function throwFire(tornado: TTornado, wide: number, tall: number, dt: number)
	local radius = tornado.Radius * wide
	local height = DragonFireCore.HeightOf(tornado.Radius) * tall
	local size = math.clamp(tornado.Radius / 8, 0.8, 1.8)
	local share = math.min(wide, 1) * size * dt
	local tier = GraphicsQualityController.Tier()

	-- Off the wall, the way it winds, at a height of its own each time.
	tornado.FlingOwed = math.min(tornado.FlingOwed + Tune.FLUNG * share, Tune.LUMP * 2)
	local fling = if tornado.FlingOwed >= Tune.LUMP
		then dragonFireFx.Rested(tornado.Flings, Tune.FLING_POOL[tier])
		else nil
	if fling then
		local up = random:NextNumber(0.08, 1)
		local turn = random:NextNumber(0, TAU)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local on = Vector3.new(-out.Z, 0.12, out.X)
		local at = middleAt(tornado, up, height) + out * DragonFireCore.FunnelAt(radius, up)
		dragonFireFx.Place(fling, CFrame.lookAt(at, at + on + out * 0.35))
		dragonFireFx.Feed(fling, "Fire", tornado.FlingOwed, true)
		dragonFireFx.Feed(fling, "Shade", tornado.FlingOwed * Tune.FLUNG_SHADE / Tune.FLUNG, true)
		tornado.FlingOwed = 0
	end

	-- Turned about where it stands, so they leave every way.
	local mouthUp = 1 - Tune.MOUTH_TALL / 2
	local across = DragonFireCore.FunnelAt(radius, mouthUp) * 1.4
	dragonFireFx.Place(
		tornado.Mouth,
		CFrame.new(middleAt(tornado, mouthUp, height)) * CFrame.Angles(0, random:NextNumber(0, TAU), 0),
		Vector3.new(across, height * Tune.MOUTH_TALL, across)
	)
	dragonFireFx.Feed(tornado.Mouth, "Ember", Tune.EMBERS * share)
	dragonFireFx.Feed(tornado.Mouth, "Soot", Tune.SOOT * share)

	-- In toward its foot and round.
	tornado.SkirtOwed = math.min(tornado.SkirtOwed + Tune.SKIRT * share, Tune.LUMP * 2)
	local skirt = if tornado.SkirtOwed >= Tune.LUMP
		then dragonFireFx.Rested(tornado.Skirts, Tune.SKIRT_POOL[tier])
		else nil
	if skirt then
		local turn = random:NextNumber(0, TAU)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local rim = tornado.At + out * DragonFireCore.FunnelAt(radius, 0) * 1.35 + UP * 1.6
		dragonFireFx.Place(skirt, CFrame.lookAt(rim, rim + Vector3.new(-out.Z, 0.1, out.X) - out * 0.35))
		dragonFireFx.Feed(skirt, "Fire", tornado.SkirtOwed, true)
		dragonFireFx.Feed(skirt, "Shade", tornado.SkirtOwed * Tune.SKIRT_SHADE / Tune.SKIRT, true)
		tornado.SkirtOwed = 0
	end

	if tornado.Age < tornado.DustAt then return end
	tornado.DustAt = tornado.Age + Tune.DUST_EVERY
	local side = random:NextNumber(0, TAU)
	local from = Vector3.new(math.cos(side), 0, math.sin(side))
	local spot = tornado.At + from * radius * 1.25 + UP * 0.5
	dragonFireFx.Burst("Dust", { Dust = 1 }, spot, Vector3.new(-from.Z, 0.05, from.X) - from * 0.2, 1.2 * size)
	if (tornado.At - tornado.Scorched).Magnitude < Tune.SCORCH_STUDS then return end
	tornado.Scorched = tornado.At
	local floor, normal = dragonFireFx.FloorUnder(tornado.At, 2, 8)
	if not floor then return end
	dragonFireFx.Singe(floor, 3.4 * size)
	dragonFireFx.Burst("Ground", { Cinders = 3 }, floor, normal, 0.9 * size)
end

local function step(key: any, tornado: TTornado, dt: number)
	tornado.Age += dt
	-- The second beat of the wings: what it raises goes out under it.
	if not tornado.HasBeaten and tornado.Age >= tornado.SpinUp / 2 then
		tornado.HasBeaten = true
		for index = 1, 8 do
			local turn = index / 8 * TAU
			local out = Vector3.new(math.cos(turn), 0.05, math.sin(turn))
			dragonFireFx.Burst("Dust", { Dust = 1 }, tornado.At + out * 1.5 + UP * 0.5, out, 1.3)
		end
	end
	local endsAt = tornado.EndsAt
	if endsAt then
		local since = tornado.Age - endsAt
		if tornado.Reach > 0 and since >= Twister.COLLAPSE then
			tornado.At = tornado.Wanted
			blow(key, tornado)
			drop(key, tornado)
			return
		elseif since >= math.max(Tune.UNWIND, Twister.COLLAPSE) then
			drop(key, tornado)
			return
		end
	end

	local follow = 1 - math.exp(-dt * Tune.FOLLOW)
	local was = tornado.At
	tornado.At = was:Lerp(tornado.Wanted, follow)
	tornado.Radius += (tornado.WantedRadius - tornado.Radius) * (1 - math.exp(-dt * Tune.SWELL))
	-- Falling in, it winds faster, as anything pulled in does.
	local pull = if endsAt then 1 + 2.2 * smooth((tornado.Age - endsAt) / Twister.COLLAPSE) else 1
	tornado.Spin += dt * pull
	if tornado.Age >= tornado.KeptAt then
		tornado.KeptAt = tornado.Age + Tune.KEPT_EVERY
		table.insert(tornado.Trail, 1, tornado.At)
		local most = math.ceil(Tune.LAG / Tune.KEPT_EVERY) + 3
		while #tornado.Trail > most do
			tornado.Trail[#tornado.Trail] = nil
		end
	else
		tornado.Trail[1] = tornado.At
	end

	local wide, tall = stance(tornado)
	throwFire(tornado, wide, tall, dt)
	local height = DragonFireCore.HeightOf(tornado.Radius) * tall
	local top = middleAt(tornado, 1, height)
	local camera = Workspace.CurrentCamera.CFrame.Position
	local gap = ((camera - tornado.At) * Vector3.new(1, 0, 1)).Magnitude
	local isOver = camera.Y > tornado.At.Y + height * 1.3
	local near = if isOver then 0 else 1 - smooth((gap / math.max(tornado.Radius, 1) - 1) / (Tune.NEAR - 1))
	local share = math.min(wide, 1) * (1 - Tune.NEAR_CLEAR * near)
	tornado.Wide, tornado.Tall, tornado.Share = wide, tall, share
	drawBands(tornado, wide, height, Tune.NEAR_CLEAR * near, pull, dt)
	stepSwirl(tornado.Swirl, tornado.At, top, tornado.Radius * wide, height, share, pull, dt)
	tornado.Lamp.CFrame = CFrame.new(tornado.At + UP * (2 + height * 0.3))
	tornado.Light.Brightness = Tune.LIGHT * math.min(wide, 1) * (0.92 + 0.08 * math.sin(clock * 23))
end

-- One that is over: its light opens and thins, the cubes on it fly out their time as it goes on turning, and the last of its fire
-- hangs where it stood.
local function stepGoing(dt: number)
	for index = #going, 1, -1 do
		local tornado = going[index]
		tornado.Gone += dt
		local gone = tornado.Gone
		if gone >= Tune.GONE then
			table.remove(going, index)
			giveSwirl(tornado.Swirl)
			spare[#spare + 1] = tornado
			continue
		end
		local out = smooth(gone / Tune.FADES)
		local wide = math.max(tornado.Wide, 0.3) * (1 + Tune.APART * out)
		local height = DragonFireCore.HeightOf(tornado.Radius) * math.max(tornado.Tall, 0.2)
		local top = middleAt(tornado, 1, height)
		drawBands(tornado, wide, height, math.max(1 - tornado.Share, 0) * 0.5 * (1 - out) + out, 1 - 0.6 * out, dt)
		stepSwirl(tornado.Swirl, tornado.At, top, tornado.Radius * wide, height, 0, 1 - 0.6 * out, dt)
		if gone > Tune.LINGERS then continue end
		local host = tornado.Mouth
		local wideAt = drawnAt(tornado.Radius * math.max(tornado.Wide, 0.6), 0.5) * 1.3
		dragonFireFx.Place(
			host,
			CFrame.new(middleAt(tornado, 0.5, height)) * CFrame.Angles(0, random:NextNumber(0, TAU), 0),
			Vector3.new(wideAt, height * 0.85, wideAt)
		)
		local left = (1 - gone / Tune.LINGERS) * dt
		dragonFireFx.Feed(host, "Ember", Tune.LAST_EMBERS * left)
		dragonFireFx.Feed(host, "Soot", Tune.LAST_SOOT * left)
	end
end

-- Where a body lifted `age` seconds ago, from the angle `angle`, is drawn in `key`'s tornado: the frame of its feet's floor
-- (upright, as bodies are placed) and the frame it is drawn at, banked and turning; nil once there is none.
function fireTornadoFx.FrameOf(key: any, angle: number, age: number, spin: number): CFrame?
	local tornado = tornados[key]
	if not tornado then return nil end
	local wide, tall = stance(tornado)
	local radius = tornado.Radius * wide
	local spot = DragonFireCore.LiftedAt(tornado.At, radius, angle, age)
	-- Drawn further in than the server has them (that only says where they are thrown from): inside its light.
	spot = Vector3.new(
		tornado.At.X + (spot.X - tornado.At.X) * Tune.INSIDE,
		spot.Y,
		tornado.At.Z + (spot.Z - tornado.At.Z) * Tune.INSIDE
	)
	local height = DragonFireCore.HeightOf(tornado.Radius)
	local share = math.clamp((spot.Y - tornado.At.Y) / math.max(DragonFireCore.HeightOf(radius), 1), 0, 1)
	local middle = middleAt(tornado, share, height * tall)
	local at = Vector3.new(
		spot.X - tornado.At.X + middle.X,
		tornado.At.Y + (spot.Y - tornado.At.Y) / math.max(DragonFireCore.HeightOf(radius), 1) * height * tall,
		spot.Z - tornado.At.Z + middle.Z
	)
	local out = Vector3.new(at.X - middle.X, 0, at.Z - middle.Z)
	out = if out.Magnitude > 0.05 then out.Unit else Vector3.xAxis
	local on = Vector3.new(-out.Z, 0, out.X)
	local lifted = smooth(age / 0.35)
	return CFrame.lookAt(at, at - on)
		* CFrame.Angles(0, 0, -Tune.BANK * lifted)
		* CFrame.Angles(age * spin * lifted, 0, 0)
end

-- What dies in one, or in its blast, is thrown out of it (dragonFireFx asks before its own fires).
dragonFireFx.Sources.Tornado = function(point: Vector3): (Vector3?, number, number)
	for _, blast in blown do
		if (point - blast.At).Magnitude <= blast.Reach * 1.2 then
			local share = 1 - (point - blast.At).Magnitude / (blast.Reach * 1.5)
			return blast.At, math.clamp(share, 0.35, 1) * Tune.BLAST_FORCE, Tune.BLAST_LIFT
		end
	end
	for _, tornado in tornados do
		local offset = (point - tornado.At) * Vector3.new(1, 0, 1)
		if offset.Magnitude > tornado.Radius * 1.7 then continue end
		-- On round it and out.
		local out = if offset.Magnitude > 0.1 then offset.Unit else Vector3.xAxis
		local way = (out * 0.7 + Vector3.new(-out.Z, 0, out.X)).Unit
		-- Past the view, never into it: turned round off the way to it.
		local toView = (Workspace.CurrentCamera.CFrame.Position - point) * Vector3.new(1, 0, 1)
		if toView.Magnitude > 0.1 and toView.Magnitude < Tune.VIEW_STUDS then
			local toward = toView.Unit
			local share = way:Dot(toward)
			if share > 0 then way = (way - toward * (2 * share + 0.2)).Unit end
		end
		return point - way * 4 - UP, Tune.THROW_FORCE, 1.1
	end
	return nil, 0, 1
end

-- Once a frame, with the match's game seconds since the last.
function fireTornadoFx.Step(dt: number)
	if dt <= 0 then return end
	clock += dt
	for index = #blown, 1, -1 do
		if clock >= blown[index].Until then table.remove(blown, index) end
	end
	for key, tornado in tornados do
		step(key, tornado, dt)
	end
	stepGoing(dt)
end

return fireTornadoFx
