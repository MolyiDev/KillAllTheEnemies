-- The slimelings a Giant Slime bursts into (its kit is giantSlimeFx's): each thrown up and out of the burst, then
-- hopping after the monster the server gave it, last onto its head, where it sits a moment, swells and pops. They go by
-- the seconds they are given, each hop squashed and stretched, at a monster that moves; given another one mid-way, they
-- go on from where they are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local giantSlimeFx = require(script.Parent.giantSlimeFx)
local slimeModels = require(script.Parent.slimeModels)
local GiantSlimeCore = require(ReplicatedStorage.GlobalShared.Core.GiantSlimeCore)

local slimelings = {}

local SlimeTune = GiantSlimeCore.Tune
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local random = Random.new()

local Tune = table.freeze({
	-- How big each is drawn, times its model (1.8 studs).
	SIZE = NumberRange.new(1.35, 1.75),
	-- The throw out of the burst takes this long (never more than THROW_SHARE of its way), this high, out to this far.
	THROW_SECONDS = 0.5,
	THROW_SHARE = 0.55,
	THROW_HIGH = NumberRange.new(9, 17),
	THROW_OUT = NumberRange.new(9, 17),
	-- A hop after it, about.
	HOP_SECONDS = 0.27,
	HOP_HIGH = 2.6,
	-- Squashed as it lands, stretched as it goes.
	SQUASH = 0.42,
	STRETCH = 0.26,
	-- Its shape is written in steps this fine: a small mesh, but a write each.
	SHAPE_STEP = 0.06,
	-- Sat on a head: a wobble dying out, and the swelling over the last of it.
	SIT_HZ = 7,
	SWELL_FROM = 0.55,
	SWELL = 0.55,
	-- With no monster it hops where it is and pops smaller.
	HEAD = 5,
	POP = {
		Core = NumberRange.new(1, 1),
		Glow = NumberRange.new(1, 1),
		Bars = NumberRange.new(5, 7),
		Drops = NumberRange.new(6, 9),
		Pixels = NumberRange.new(7, 10),
		Shade = NumberRange.new(3, 4),
		Bubbles = NumberRange.new(2, 4),
	},
	PATTER = { Drops = NumberRange.new(2, 3) },
	PARK = CFrame.new(0, -420, 60),
	MOST = 32,
})

type TBody = {
	Model: Model,
	Part: BasePart,
	-- The part's size and place off its feet as built.
	Size: Vector3,
	Offset: CFrame,
	Tall: number,
	Wide: number,
}

type TLittle = {
	Body: TBody?,
	Size: number,
	-- Where it set off from, when, how long it takes; the point its throw goes out through (nil: it is past that).
	From: Vector3,
	Out: Vector3?,
	Age: number,
	Seconds: number,
	ThrowSeconds: number,
	ThrowHigh: number,
	Target: number,
	-- Where its monster was last seen (its feet), and how tall it is.
	Goal: Vector3,
	Head: number,
	At: Vector3,
	Yaw: number,
	Hops: number,
}

local packs: { [number]: { [number]: TLittle } } = {}
local spare: { TBody } = {}
local made = 0

-- Where monster `id` stands and how tall it is, or nil: its driver sets it (Bodies').
slimelings.BodyOf = nil :: ((id: number) -> (Vector3?, number?))?
-- (at) One popped, one touched the floor.
slimelings.OnPop = nil :: ((at: Vector3) -> ())?
slimelings.OnHop = nil :: ((at: Vector3) -> ())?

local function build(): TBody?
	if made >= Tune.MOST then return nil end
	local model = slimeModels.Clone("Slimeling")
	local part = if model then model.PrimaryPart else nil
	if not model or not part then return nil end
	made += 1
	local offset = model:GetPivot():ToObjectSpace(part.CFrame)
	model.Parent = giantSlimeFx.Folder()
	return { Model = model, Part = part, Size = part.Size, Offset = offset, Tall = 1, Wide = 1 }
end

local function free(little: TLittle)
	local body = little.Body
	if not body then return end
	little.Body = nil
	body.Part.CFrame = Tune.PARK
	slimeModels.SetMood(body.Model, "Awake")
	spare[#spare + 1] = body
end

-- `count` of them parked ahead, one a call; true once they are.
function slimelings.Warm(count: number): boolean
	if #spare >= count or made >= count then return true end
	local body = build()
	if not body then return false end
	body.Part.CFrame = Tune.PARK
	spare[#spare + 1] = body
	return false
end

giantSlimeFx.WarmMore = function(): boolean
	return slimelings.Warm(SlimeTune.LITTLE_MOST)
end

-- `count` thrown out of the burst of `casterId`'s slime at `at` (its floor), `reach` across: they wait in it for Hunt.
function slimelings.Burst(casterId: number, at: Vector3, count: number, reach: number)
	slimelings.Clear(casterId)
	local pack = {}
	packs[casterId] = pack
	local turned = random:NextNumber(0, TAU)
	for number = 1, count do
		local turn = turned + (number + random:NextNumber(-0.3, 0.3)) / count * TAU
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local far = random:NextNumber(Tune.THROW_OUT.Min, Tune.THROW_OUT.Max)
		local from = at + way * reach * 0.35 + UP * reach * random:NextNumber(0.5, 0.9)
		pack[number] = {
			Body = table.remove(spare) or build(),
			Size = random:NextNumber(Tune.SIZE.Min, Tune.SIZE.Max),
			From = from,
			Out = at + way * far,
			Age = 0,
			Seconds = math.huge,
			ThrowSeconds = Tune.THROW_SECONDS,
			ThrowHigh = random:NextNumber(Tune.THROW_HIGH.Min, Tune.THROW_HIGH.Max),
			Target = 0,
			Goal = at + way * far,
			Head = 0,
			At = from,
			Yaw = math.atan2(way.X, way.Z),
			Hops = 0,
		}
	end
end

-- Slimeling `number` of `casterId` goes after monster `target` (0: nobody is left) and is on it in `seconds`.
function slimelings.Hunt(casterId: number, number: number, target: number, seconds: number)
	local pack = packs[casterId]
	local little = if pack then pack[number] else nil
	if not little then return end
	little.Target = target
	if little.Seconds == math.huge then
		-- From the burst: its throw is the first of its way.
		little.Seconds = seconds
		little.ThrowSeconds = math.min(Tune.THROW_SECONDS, seconds * Tune.THROW_SHARE)
		return
	end
	local floor = giantSlimeFx.Floor(little.At)
	little.From = Vector3.new(little.At.X, if floor then floor.Y else little.At.Y, little.At.Z)
	little.Out = nil
	little.Age, little.Seconds, little.ThrowSeconds, little.Hops = 0, seconds, 0, 0
end

-- `casterId`'s slimelings are gone, popping nothing.
function slimelings.Clear(casterId: number)
	local pack = packs[casterId]
	if not pack then return end
	packs[casterId] = nil
	for _, little in pack do
		free(little)
	end
end

-- Laid at `at` (its feet), looking along `yaw`, `tall` and `wide` times its size.
local function lay(little: TLittle, at: Vector3, tall: number, wide: number)
	local body = little.Body
	if not body then return end
	local step = Tune.SHAPE_STEP
	local high, broad = math.round(tall * little.Size / step) * step, math.round(wide * little.Size / step) * step
	if high ~= body.Tall or broad ~= body.Wide then
		body.Tall, body.Wide = high, broad
		body.Part.Size = body.Size * Vector3.new(broad, high, broad)
	end
	local offset = body.Offset
	local face = CFrame.lookAlong(at, Vector3.new(math.sin(little.Yaw), 0, math.cos(little.Yaw)))
	body.Part.CFrame = face * (offset.Rotation + offset.Position * Vector3.new(broad, high, broad))
end

local function turnTo(little: TLittle, way: Vector3, rate: number, dt: number)
	local flat = way * FLAT
	if flat.Magnitude < 0.02 then return end
	local off = (math.atan2(flat.X, flat.Z) - little.Yaw + math.pi) % TAU - math.pi
	little.Yaw += off * (1 - math.exp(-rate * dt))
end

-- Sat on its head since `since` seconds: true once it has popped.
local function sit(little: TLittle, since: number, dt: number): boolean
	local at = little.Goal + UP * little.Head
	little.At = at
	local share = since / SlimeTune.SIT_SECONDS
	if share >= 1 then
		giantSlimeFx.Burst("Pop", Tune.POP, at + UP * little.Size, UP, if little.Target == 0 then 0.7 else 1)
		local onPop = slimelings.OnPop
		if onPop then onPop(at) end
		return true
	end
	-- Delighted to be there: it looks round at whoever watches.
	turnTo(little, Workspace.CurrentCamera.CFrame.Position - at, 16, dt)
	local wobble = math.cos(since * TAU * Tune.SIT_HZ) * math.exp(-since * 9) * Tune.SQUASH
	local swell = math.max((share - Tune.SWELL_FROM) / (1 - Tune.SWELL_FROM), 0)
	local grown = 1 + swell * swell * Tune.SWELL
	lay(little, at, (1 - wobble) * grown, (1 + wobble * 0.6) * grown)
	if little.Body and share > 0.3 then slimeModels.SetMood(little.Body.Model, "Blink") end
	return false
end

-- One frame: true once it has popped.
local function stepLittle(little: TLittle, dt: number): boolean
	little.Age += dt
	local bodyOf = slimelings.BodyOf
	if bodyOf and little.Target ~= 0 then
		local feet, tall = bodyOf(little.Target)
		if feet then
			little.Goal = feet
			little.Head = tall or Tune.HEAD
		end
	elseif little.Target == 0 then
		little.Goal, little.Head = little.Out or little.From, 0
	end

	local age, whole = little.Age, little.Seconds
	if age >= whole then return sit(little, age - whole, dt) end

	local before = little.At
	local out, thrown = little.Out, little.ThrowSeconds
	local at: Vector3
	local phase: number
	if out and age < thrown then
		-- Out of the burst on one high arc.
		phase = age / thrown
		local floor = Vector3.new(out.X, little.Goal.Y, out.Z)
		at = little.From:Lerp(floor, phase) + UP * (4 * little.ThrowHigh * phase * (1 - phase))
	else
		local from = if out then Vector3.new(out.X, little.Goal.Y, out.Z) else little.From
		local left = if whole == math.huge then 1 else whole - thrown
		local hops = math.max(math.round(left / Tune.HOP_SECONDS), 1)
		local along = math.min((age - thrown) / left, 1) * hops
		local hop = math.floor(along)
		phase = along - hop
		local isLast = hop >= hops - 1
		local rise = if isLast then little.Head * math.min(phase * 1.25, 1) else 0
		local high = Tune.HOP_HIGH * (if isLast then 1.7 else 1)
		at = from:Lerp(little.Goal, along / hops) + UP * (4 * high * phase * (1 - phase) + rise)
		if hop ~= little.Hops then
			little.Hops = hop
			local foot = Vector3.new(at.X, from.Y, at.Z) + UP * 0.12
			giantSlimeFx.Burst("Patter", Tune.PATTER, foot, UP)
			giantSlimeFx.Splat("Patter", foot, 1)
			local onHop = slimelings.OnHop
			if onHop then onHop(at) end
		end
	end
	little.At = at
	turnTo(little, at - before, 18, dt)
	-- Flat on the floor at both ends of a hop, long in the middle of each side of it.
	local near = math.max(1 - math.min(phase, 1 - phase) * 7, 0)
	local shape = 1 - near * Tune.SQUASH + (1 - near) * Tune.STRETCH * math.abs(1 - 2 * phase)
	lay(little, at, shape, 1 / math.sqrt(shape))
	return false
end

function slimelings.Step(dt: number)
	if dt <= 0 then return end
	for casterId, pack in packs do
		for number, little in pack do
			if not stepLittle(little, dt) then continue end
			free(little)
			pack[number] = nil
		end
		if next(pack) == nil then packs[casterId] = nil end
	end
end

return slimelings
