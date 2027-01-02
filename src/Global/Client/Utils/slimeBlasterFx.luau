-- The Slime Blaster's blobs as every client draws them (SlimeBlasterController says when, on the server's words): a blob is
-- spat out of the mouth, flies a short arc with its face ahead and its tail streaming, and slaps onto the body it is for;
-- there it sits, pleased, and swells a size with each one more, until it is tight, eyes screwed shut
-- and trembling, and pops: a round wet burst, a crown of jelly standing up off the floor under it, its puddle as wide as it hurts,
-- and a little blob hopping onto each of those it splashed, who swell in turn. On a boss they pile up and go one after
-- another into one big burst.
-- The swelling is these models riding the bodies, never anything written to a monster. Their fat drops, crowns, puddles
-- and light are the Slime's own (slimeFx); the bursts are Assets/effects/slimeblaster's (Effects.SlimeBlasterFx). A model
-- or a template the place lacks draws nothing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local blasts = require(script.Parent.blasts)
local burstLayers = require(script.Parent.burstLayers)
local flungBodies = require(script.Parent.flungBodies)
local fxBudget = require(script.Parent.fxBudget)
local heldFx = require(script.Parent.heldFx)
local kitLayers = require(script.Parent.kitLayers)
local slimeFx = require(script.Parent.slimeFx)
local springStep = require(script.Parent.springStep)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)

local slimeBlasterFx = {}

local BlasterTune = SlimeBlasterCore.Tune
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local TAU = 2 * math.pi
local PARK = CFrame.new(0, -430, 0)
local RANGE = NumberRange.new

local Tune = table.freeze({
	-- How big a blob is as it leaves the mouth (in first person smaller: it leaves the copy by the eye), grown to its own
	-- size by this share of its way.
	LEAVES = 0.62,
	LEAVES_NEAR = 0.3,
	GROWS_BY = 0.4,
	-- Drawn out along its way as it flies, and the wobble it leaves with.
	STRETCH = 1.16,
	WOBBLE = 0.2,
	WOBBLE_SWING = 40,
	WOBBLE_DIES = 9,
	DRIP_EVERY = 0.03,
	DRIP_CLEAR = 5,
	-- A word of the server's that moves where it is going bends its way over this long.
	BENDS = 0.09,
	-- One thrown by a pop is this big, and hops this high.
	HOP_SIZE = 0.72,
	HOP_UP = 2.4,
	-- How many bodies wear blobs at once, by tier; past it only those with more on them than the least fed do.
	MOST = table.freeze({ 14, 26, 44 }),
	WEAR_RANGE = 190,
	-- On a body: this far into it, about its chest, this much up or down of it.
	SINK = 0.05,
	RAISED = 0.35,
	RAISED_BY = 0.25,
	-- A body's own height this is drawn for, and how far from its size it is taken.
	TALL = 5,
	TALLEST = 1.5,
	SHORTEST = 0.8,
	-- It comes in at IN of its size on a spring that goes over.
	IN = 0.62,
	GROW_OMEGA = 27,
	GROW_DAMP = 0.3,
	GROW_KICK = 7,
	-- Full: it trembles, and swells on to this much more until it goes.
	TREMBLE = 0.05,
	TREMBLE_RATE = 13,
	SWELLS = 1.24,
	SWEAT_EVERY = 0.06,
	-- One whose body fell, and nobody says it went, goes after this; so does a full one, and one nobody adds to a little
	-- after the server's own has dried (a blob drawn ahead of a word that never came).
	LOST = 0.7,
	LOST_FULL = 1.6,
	LOST_DRY = 1,
	-- One this near the eye is drawn smaller, down to NEAR_SIZE of it: full, it hid the whole fight in first person.
	NEAR = 11,
	NEAR_SIZE = 0.55,
	-- The game's sun is full on the face it turns to the player, and its pale jelly came out white: a little deeper.
	TINT = Color3.fromRGB(176, 214, 232),
	-- At rest on a body it breathes.
	BREATH = 0.03,
	BREATH_SECONDS = 1.1,
	-- A Size is written as it passes another of these steps.
	SIZE_STEP = 0.03,
	-- A boss's pile: how far apart they sit, and their pops, this far apart, before the big one.
	PILE = 1.15,
	PILE_POPS = 0.05,
	-- The pop: what its templates are drawn for (studs of reach).
	DRAWN = 5,
	-- In first person over one: nearer than this only so much of it is thrown.
	EYE = 8,
	EYE_SHARE = 0.12,
	-- Down the chain each is thrown a little thinner.
	LINK_SHARE = table.freeze({ 1, 1, 0.9, 0.8, 0.7, 0.6 }),
	-- The jelly that stands up off the floor, under a chain's first alone.
	CROWN = table.freeze({ Reach = 0.52, Tall = 4.6 }),
	CROWN_CLEAR = 13,
	GLOBS_NEAR = 0.35,
	GLOBS = table.freeze({ Count = 7, Size = 0.95, Out = 21, Lift = 25 }),
	FLASH = 0.8,
	-- The puddle's tongues reach as far as it hurts: the one mark on the floor.
	PUDDLE = 0.25,
	-- Those it reached and did not feed hop where they stand.
	HOPPERS = 5,
	-- Pops of one shooter this close together are one chain; done, one of JOY or more is told (OnChain).
	CHAIN_SECONDS = 0.5,
	JOY = 4,
	CHEST = 2.5,
	-- Counts, by what is thrown.
	-- No square and no ring anywhere: what lands is wet drops and a soft glint, and the floor's mark is the puddle itself.
	SPIT = { Glint = RANGE(1), Bars = RANGE(4, 6), Drops = RANGE(6, 9), Deep = RANGE(3, 4) },
	SPIT_NEAR = { Drops = RANGE(5, 7), Deep = RANGE(2, 3) },
	DRIP = { Drops = RANGE(1), Deep = RANGE(0, 1) },
	-- No flash of its own: it would wash out the face that has just landed.
	STICK = {
		Glint = RANGE(1),
		Bars = RANGE(5, 7),
		Drops = RANGE(7, 10),
		Deep = RANGE(3, 5),
	},
	HOP_STICK = { Bars = RANGE(2, 3), Drops = RANGE(2, 3) },
	SWEAT = { Drops = RANGE(2, 3), Glints = RANGE(1) },
	POP = {
		Bloom = RANGE(1),
		Splat = RANGE(1),
		Skin = RANGE(14, 18),
		SkinDeep = RANGE(7, 9),
		Bars = RANGE(9, 12),
		DeepBars = RANGE(4, 5),
		Drops = RANGE(12, 16),
		Deep = RANGE(7, 9),
		Fat = RANGE(4, 6),
		Rose = RANGE(4, 6),
		Bubbles = RANGE(6, 9),
	},
	POP_FLOOR = { Spray = RANGE(12, 16), Wash = RANGE(7, 9) },
	-- Down the chain, and any within WHOLE_EVERY of a whole one, each is only its burst and its ring, with no glow and no
	-- light: a dozen whole ones in a second were one white cloud with no pop to be seen in it.
	WHOLE_EVERY = 0.55,
	LINK_POP = {
		Glint = RANGE(1),
		Splat = RANGE(1),
		Skin = RANGE(6, 8),
		SkinDeep = RANGE(4, 5),
		Bars = RANGE(4, 6),
		Drops = RANGE(4, 6),
		Rose = RANGE(1, 3),
	},
	LINK_FLOOR = { Spray = RANGE(6, 8), Wash = RANGE(4, 5) },
	LITTLE_POP = { Glint = RANGE(1), Skin = RANGE(6, 8), Drops = RANGE(5, 7), Rose = RANGE(1, 2) },
})
slimeBlasterFx.Tune = Tune

-- Nothing here lies flat on the floor (the puddles are slimeFx's).
local LYING: { [string]: boolean } = table.freeze({})

-- A burst's flash, its glow and its splat: near the eye they are all there is to see.
local BLINDS = table.freeze({ Glint = true, Bloom = true, Splat = true })

-- What a body a pop kills does: it chars to the jelly's own blue as it is thrown.
local BURN: blasts.TBurn = {
	AshColor = Color3.fromRGB(56, 176, 238),
	OnThrown = function() end,
}

slimeBlasterFx.Bodies = nil :: flungBodies.TBodies?

-- What is seen as it happens, for the view and the sounds: a blob leaving the mouth; one sticking (how many that makes; of
-- a pop's own; the local player's); a body full and trembling; a pop (which of its chain it is, counted here; a boss's;
-- one of the little ones before a boss's); a chain of JOY or more over.
slimeBlasterFx.OnSpit = nil :: ((at: Vector3, isOwn: boolean, isNear: boolean) -> ())?
slimeBlasterFx.OnStick = nil :: ((at: Vector3, load: number, isHop: boolean, isOwn: boolean) -> ())?
slimeBlasterFx.OnFull = nil :: ((at: Vector3, isBoss: boolean, seconds: number) -> ())?
slimeBlasterFx.OnPop =
	nil :: ((at: Vector3, radius: number, count: number, isBoss: boolean, isLittle: boolean, isOwn: boolean) -> ())?
slimeBlasterFx.OnSplat = nil :: ((at: Vector3) -> ())?
slimeBlasterFx.OnChain = nil :: ((shooter: number, count: number) -> ())?

-- ================================================================ The kit

local kit = heldFx.Kit(kitLayers.New(LYING))
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild("SlimeBlasterFx") else nil
	kit.Templates = folder
	return folder
end

local function burst(name: string, counts: slimeFx.TCounts, at: Vector3, up: Vector3?, size: number?, more: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	local away = slimeFx.Away(at)
	local isByEye = away < Tune.EYE
	for layer, range in counts do
		if away < Tune.CROWN_CLEAR and BLINDS[layer] then continue end
		local count = burstLayers.Roll(range)
		-- The one of its kind is the moment itself: always whole.
		if range.Max > 1 then
			count *= (more or 1)
			if isByEye and not LYING[layer] then
				count *= Tune.EYE_SHARE
			end
		end
		burstLayers.Emit(layers, layer, math.floor(count + random:NextNumber()))
	end
end

-- ================================================================ The models

-- Middle: where its mesh is from its own pivot (its fat middle, or where it sits on a body's skin).
type TJelly = {
	Name: string,
	Part: BasePart,
	Size: Vector3,
	Middle: Vector3,
	Written: Vector3,
	Frame: CFrame,
	Trail: Trail?,
}

local spares: { [string]: { TJelly } } = {}
local movedParts: { BasePart } = {}
local movedFrames: { CFrame } = {}
local folder: Folder? = nil

local TRAIL_COLOR = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(180, 251, 240)),
	ColorSequenceKeypoint.new(0.4, Color3.fromRGB(98, 212, 240)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(56, 176, 238)),
})
local TRAIL_FADE = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.25), NumberSequenceKeypoint.new(1, 1) })
local TRAIL_TAPER = NumberSequence.new({ NumberSequenceKeypoint.new(0, 1), NumberSequenceKeypoint.new(1, 0.1) })

local function home(): Folder
	local made = folder
	if made and made.Parent then return made end
	local new = Instance.new("Folder")
	new.Name = "SlimeBlobs"
	new.Parent = Workspace
	folder = new
	return new
end

local function source(name: string): BasePart?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local guns = if models then models:FindFirstChild("Guns") else nil
	local mythic = if guns then guns:FindFirstChild("Mythic") else nil
	local blobs = if mythic then mythic:FindFirstChild("SlimeBlobs") else nil
	local model = if blobs then blobs:FindFirstChild(name) else nil
	return if model and model:IsA("Model") then model.PrimaryPart else nil
end

-- A solid line behind a flying one: at its speed what it sheds alone is a dotted one.
local function addTrail(part: BasePart, wide: number): Trail
	local edges = {}
	for index, side in { 1, -1 } do
		local edge = Instance.new("Attachment")
		edge.Position = Vector3.new(0, wide * side, part.Size.Z * 0.2)
		edge.Parent = part
		edges[index] = edge
	end
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = edges[1], edges[2]
	trail.FaceCamera = true
	trail.Lifetime = 0.09
	trail.Color = TRAIL_COLOR
	trail.Transparency = TRAIL_FADE
	trail.WidthScale = TRAIL_TAPER
	trail.LightEmission = 0.3
	trail.LightInfluence = 0
	trail.Enabled = false
	trail.Parent = part
	return trail
end

-- A model of `name`, out of sight until it is placed; nil while the place has none.
local function take(name: string): TJelly?
	local waiting = spares[name]
	local spare = if waiting then table.remove(waiting) else nil
	if spare then return spare end
	local from = source(name)
	if not from then return nil end
	local part = from:Clone()
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch = false, false, false
	part.CastShadow = false
	part.CFrame = PARK
	local jelly: TJelly = {
		Name = name,
		Part = part,
		Size = part.Size,
		Middle = part.PivotOffset:Inverse().Position,
		Written = Vector3.one,
		Frame = PARK,
		Trail = nil,
	}
	local skin = part:FindFirstChildOfClass("SurfaceAppearance")
	if skin then skin.Color = Tune.TINT end
	if name == "SlimeBlob" then jelly.Trail = addTrail(part, 0.4) end
	part.Parent = home()
	return jelly
end

local function give(jelly: TJelly?)
	if not jelly then return end
	if jelly.Trail then jelly.Trail.Enabled = false end
	jelly.Frame = PARK
	jelly.Part.CFrame = PARK
	local waiting = spares[jelly.Name]
	if not waiting then
		waiting = {}
		spares[jelly.Name] = waiting
	end
	table.insert(waiting, jelly)
end

-- `jelly` at `frame`, `scale` times its own size on each of its axes: moved with the rest at the frame's end.
local function put(jelly: TJelly, frame: CFrame, scale: Vector3)
	local step = Tune.SIZE_STEP
	local size = Vector3.new(
		math.max(math.round(scale.X / step), 1),
		math.max(math.round(scale.Y / step), 1),
		math.max(math.round(scale.Z / step), 1)
	) * step
	if size ~= jelly.Written then
		jelly.Written = size
		jelly.Part.Size = jelly.Size * size
	elseif frame == jelly.Frame then
		return
	end
	jelly.Frame = frame
	frame *= CFrame.new(jelly.Middle * size)
	table.insert(movedParts, jelly.Part)
	table.insert(movedFrames, frame)
end

-- ================================================================ On the bodies

-- One lump of slime on a body: which of its three sizes it is, where it sits in the body's ground frame, and its swell.
type TLump = {
	Stage: number,
	Jelly: TJelly?,
	Local: CFrame,
	Grown: number,
	Speed: number,
	-- A boss's: when it goes, before the big one.
	PopsAt: number?,
}

type TWorn = {
	Id: number,
	Load: number,
	IsBoss: boolean,
	-- Its size on this body.
	Scale: number,
	-- The body's ground frame as last drawn, and since when it is gone.
	Frame: CFrame,
	DeadAt: number?,
	Lumps: { TLump },
	FedAt: number,
	FullAt: number?,
	SweatsAt: number,
	Phase: number,
}

local worn: { [number]: TWorn } = {}
local wornCount = 0
-- Where the bodies killed a moment ago stood: a pop's blob is still thrown onto one its blow killed.
local fallen: { [number]: { Frame: CFrame, At: number } } = {}

local function frameOf(id: number): CFrame?
	local bodies = slimeBlasterFx.Bodies
	return if bodies and id > 0 then bodies.GetCFrame(id) else nil
end

local function shapeOf(id: number): (vector, boolean)
	local bodies = slimeBlasterFx.Bodies
	if bodies then
		local shape, isBoss = bodies.Shape(id)
		if shape then return shape, isBoss end
	end
	return vector.create(Tune.CHEST, Tune.TALL, 1), false
end

local function scaleOf(shape: vector): number
	return math.clamp(shape.y / Tune.TALL, Tune.SHORTEST, Tune.TALLEST)
end

-- Where a blob that came from `from` sits on the body standing at `frame`: on its front, back or side, its face out.
local function seatOn(frame: CFrame, shape: vector, from: Vector3): CFrame
	local way = frame:VectorToObjectSpace((from - frame.Position) * FLAT)
	way = if way.Magnitude > 0.1 then way.Unit else Vector3.zAxis
	-- A body is about half as deep as it is wide.
	local wide, deep = math.max(shape.z, 0.6), math.max(shape.z * 0.52, 0.45)
	local toSide = wide / math.max(math.abs(way.X), 1e-3)
	local toFront = deep / math.max(math.abs(way.Z), 1e-3)
	local out = if toSide < toFront
		then Vector3.xAxis * math.sign(way.X)
		else Vector3.zAxis * (if way.Z >= 0 then 1 else -1)
	local face = out * 0.65 + way * 0.35
	local at = way * (math.min(toSide, toFront) - Tune.SINK)
		+ UP * (shape.x + Tune.RAISED + random:NextNumber(-Tune.RAISED_BY, Tune.RAISED_BY))
	return CFrame.lookAlong(at, face)
end

-- The next one in a boss's pile, about where the first landed: each a step round and further out.
local function seatInPile(first: CFrame, index: number): CFrame
	if index <= 1 then return first end
	local angle = index * 2.4
	local out = Tune.PILE * math.sqrt(index - 1)
	return first * CFrame.new(math.cos(angle) * out, math.sin(angle) * out * 0.85, random:NextNumber(-0.1, 0.25))
end

local function stageLump(lump: TLump, stage: number)
	if stage == lump.Stage then return end
	give(lump.Jelly)
	lump.Stage = stage
	lump.Jelly = take(`SlimeStuck{stage}`)
	lump.Grown = Tune.IN
	lump.Speed = Tune.GROW_KICK
end

local function letGo(id: number)
	local own = worn[id]
	if not own then return end
	worn[id] = nil
	wornCount -= 1
	for _, lump in own.Lumps do
		give(lump.Jelly)
	end
end

-- Whether another body may wear one: with no room left, the least fed of all gives its place up to one fed more.
local function hasRoom(load: number): boolean
	if wornCount < Tune.MOST[GraphicsQualityController.Tier()] then return true end
	local least, leastLoad = nil, load
	for id, own in worn do
		if own.Load < leastLoad and not own.DeadAt then
			least, leastLoad = id, own.Load
		end
	end
	if not least then return false end
	letGo(least)
	return true
end

-- Body `id` has `load` blobs on it now, the last from `from` (`spot`: where on a boss it landed).
local function feed(id: number, load: number, from: Vector3, spot: Vector3?, isHop: boolean, now: number)
	local own = worn[id]
	if own and load <= own.Load then return end
	local frame = frameOf(id)
	local gone = fallen[id]
	local at = frame or (if gone then gone.Frame else nil)
	if not own then
		if not at or slimeFx.Away(at.Position) > Tune.WEAR_RANGE * fxBudget.Scale() or not hasRoom(load) then return end
		local shape, isBoss = shapeOf(id)
		own = {
			Id = id,
			Load = 0,
			IsBoss = isBoss,
			Scale = if isBoss then 1.25 else scaleOf(shape),
			Frame = at,
			DeadAt = if frame then nil else now,
			Lumps = {},
			FedAt = now,
			FullAt = nil,
			SweatsAt = 0,
			Phase = random:NextNumber(0, TAU),
		}
		worn[id] = own
		wornCount += 1
	end

	local shape = shapeOf(id)
	local first = own.Lumps[1]
	local seat = if first
		then first.Local
		elseif own.IsBoss and spot then CFrame.lookAlong(
			own.Frame:PointToObjectSpace(spot),
			own.Frame:VectorToObjectSpace((from - spot) * FLAT + UP * 0.01)
		)
		else seatOn(own.Frame, shape, from)
	own.Load, own.FedAt = load, now
	if own.IsBoss then
		while #own.Lumps < load do
			local lump: TLump =
				{ Stage = 0, Jelly = nil, Local = seatInPile(seat, #own.Lumps + 1), Grown = 0, Speed = 0, PopsAt = nil }
			table.insert(own.Lumps, lump)
			stageLump(lump, 1)
		end
		-- The first ones on it have swollen the most.
		for index, lump in own.Lumps do
			stageLump(lump, math.clamp(1 + (load - index) // 3, 1, 3))
		end
	else
		if not first then
			first = { Stage = 0, Jelly = nil, Local = seat, Grown = 0, Speed = 0, PopsAt = nil }
			own.Lumps[1] = first
		end
		stageLump(first, math.clamp(load, 1, 3))
	end

	local isFull = load >= SlimeBlasterCore.Full(own.IsBoss)
	if not isFull or own.FullAt then return end
	own.FullAt = now
	local seconds = if isHop then 0.05 else SlimeBlasterCore.Trembles(own.IsBoss)
	if own.IsBoss then
		-- They go one after another, the last of them with the big one.
		for index, lump in own.Lumps do
			lump.PopsAt = now + seconds - (#own.Lumps - index) * Tune.PILE_POPS
		end
	end
	local onFull = slimeBlasterFx.OnFull
	if onFull and not isHop then onFull((own.Frame * seat).Position, own.IsBoss, seconds) end
end

-- Where the blobs on body `id` are, or its chest.
local function middleOf(id: number): Vector3?
	local own = worn[id]
	if own and own.Lumps[1] then return (own.Frame * own.Lumps[1].Local).Position end
	local frame = frameOf(id)
	if frame then return frame.Position + UP * shapeOf(id).x end
	local gone = fallen[id]
	return if gone then gone.Frame.Position + UP * Tune.CHEST else nil
end

local function stepWorn(own: TWorn, now: number, dt: number): boolean
	local frame = frameOf(own.Id)
	if frame then
		own.Frame = frame
	elseif not own.DeadAt then
		-- Its body fell: it draws itself up at once, to go.
		own.DeadAt = now
		if not own.IsBoss then stageLump(own.Lumps[1], 3) end
	end
	local deadAt = own.DeadAt
	if deadAt and now - deadAt > Tune.LOST then return false end

	if own.FullAt and now - own.FullAt > Tune.LOST_FULL then return false end
	if now - own.FedAt > BlasterTune.STAYS + Tune.LOST_DRY then return false end

	local fullAt = own.FullAt or deadAt
	local swell, shiver = 1, 0
	if fullAt then
		local since = now - fullAt
		swell = 1 + (Tune.SWELLS - 1) * math.clamp(since / 0.2, 0, 1) ^ 2
		shiver = math.sin(since * TAU * Tune.TREMBLE_RATE)
	end
	local away = slimeFx.Away(own.Frame.Position)
	local near = if own.IsBoss then 1 else math.clamp(away / Tune.NEAR, Tune.NEAR_SIZE, 1)
	local breath = 1 + Tune.BREATH * math.sin(now * TAU / Tune.BREATH_SECONDS + own.Phase)
	for index, lump in own.Lumps do
		local jelly = lump.Jelly
		if not jelly then continue end
		local popsAt = lump.PopsAt
		if popsAt and now >= popsAt and index < #own.Lumps then
			lump.PopsAt, lump.Jelly = nil, nil
			local at = (own.Frame * lump.Local).Position
			give(jelly)
			burst("Pop", Tune.LITTLE_POP, at, UP, 0.42)
			local onPop = slimeBlasterFx.OnPop
			if onPop then onPop(at, 2, index, true, true, false) end
			continue
		end
		lump.Grown, lump.Speed = springStep(lump.Grown, lump.Speed, 1, Tune.GROW_OMEGA, Tune.GROW_DAMP, dt)
		-- Jelly: as tall as it grows it is thin, and flat as it falls back.
		local grown = math.max(lump.Grown, 0.2)
		local squash = math.clamp(1 + lump.Speed * 0.022, 0.8, 1.25)
		local wide = 1 / math.sqrt(squash)
		local size = own.Scale * near * grown * swell * breath * (1 + Tune.TREMBLE * shiver)
		local lean = CFrame.Angles(0, 0, 0.07 * shiver)
		put(jelly, own.Frame * lump.Local * lean, Vector3.new(wide, squash, wide) * size)
	end

	if own.FullAt and now >= own.SweatsAt then
		own.SweatsAt = now + Tune.SWEAT_EVERY
		local lump = own.Lumps[random:NextInteger(1, #own.Lumps)]
		local seat = own.Frame * lump.Local
		burst("Sweat", Tune.SWEAT, seat.Position + seat.LookVector * own.Scale, UP + seat.LookVector, own.Scale)
	end
	return true
end

-- ================================================================ In the air

type TFlight = {
	Shooter: number,
	Count: number,
	IsOwn: boolean,
	IsHop: boolean,
	Body: number,
	-- Where it is going when it is for nobody, or lands on a boss.
	Spot: Vector3,
	From: Vector3,
	-- Where it leaves from as it goes, for the one still in the mouth.
	Mouth: (() -> Vector3?)?,
	LeavesAt: number,
	LandsAt: number,
	Arc: number,
	-- A turn of its end by the server's word: how far off the new one it was going, and since when.
	Off: Vector3,
	OffAt: number,
	Leaves: number,
	Size: number,
	Jelly: TJelly?,
	HasLeft: boolean,
	IsNear: boolean,
	DripsAt: number,
	-- How many the server says that makes, once it does.
	Load: number?,
	At: Vector3,
}

local flights: { TFlight } = {}

-- A blob whose body falls on the way turns to the nearest one, as the server's will (SlimeBlasterCore's TURN_REACH).
local function retarget(flight: TFlight, now: number)
	local id = flight.Body
	local bodies = slimeBlasterFx.Bodies
	if flight.IsHop or id <= 0 or worn[id] or not bodies or bodies.GetCFrame(id) then return end
	local at = middleOf(id) or flight.Spot
	local best, bestWay = 0, math.huge
	for _, other in bodies.IdsNear(at, BlasterTune.TURN_REACH) do
		local frame = bodies.GetCFrame(other)
		local own = worn[other]
		if not frame or (own and (own.FullAt or own.DeadAt)) then continue end
		local way = ((frame.Position - at) * FLAT).Magnitude
		if way < bestWay then
			best, bestWay = other, way
		end
	end
	flight.Body, flight.Spot = best, at
	if best == 0 then return end
	flight.Off = at - (middleOf(best) or at)
	flight.OffAt = now
end

local function endOf(flight: TFlight): Vector3
	if flight.Body > 0 then
		local _, isBoss = shapeOf(flight.Body)
		local at = if isBoss then nil else middleOf(flight.Body)
		if at then return at end
	end
	return flight.Spot
end

export type TSpit = {
	Shooter: number,
	Count: number,
	IsOwn: boolean,
	IsNear: boolean,
	Mouth: () -> Vector3?,
	Body: number,
	Spot: Vector3,
	-- From the press to the slap.
	Seconds: number,
	-- How long ago it was pressed (another's shot, told of a moment late).
	Late: number,
}

-- A shot: the blob leaves RELEASE after its press.
function slimeBlasterFx.Spit(spit: TSpit)
	local now = heldFx.Now()
	local from = spit.Mouth() or spit.Spot
	local pressedAt = now - spit.Late
	table.insert(flights, {
		Shooter = spit.Shooter,
		Count = spit.Count,
		IsOwn = spit.IsOwn,
		IsHop = false,
		Body = spit.Body,
		Spot = spit.Spot,
		From = from,
		Mouth = spit.Mouth,
		LeavesAt = pressedAt + BlasterTune.RELEASE,
		LandsAt = pressedAt + spit.Seconds,
		Arc = SlimeBlasterCore.ArcHeight((spit.Spot - from).Magnitude),
		Off = Vector3.zero,
		OffAt = 0,
		Leaves = if spit.IsNear then Tune.LEAVES_NEAR else Tune.LEAVES,
		Size = 1,
		Jelly = nil,
		HasLeft = false,
		IsNear = spit.IsNear,
		DripsAt = 0,
		Load = nil,
		At = from,
	})
end

-- The server's word on shot `count` of the local player's: whom it is for, and where. False when it is no longer flying.
function slimeBlasterFx.Confirm(shooter: number, count: number, body: number, spot: Vector3): boolean
	for _, flight in flights do
		if flight.Shooter ~= shooter or flight.Count ~= count or flight.IsHop then continue end
		if flight.Body == body then
			flight.Spot = spot
			return true
		end
		local was = endOf(flight)
		flight.Body, flight.Spot = body, spot
		flight.Off = was - endOf(flight)
		flight.OffAt = heldFx.Now()
		return true
	end
	return false
end

-- The server has `load` blobs on `body`: the one landing now is drawn as it gets there.
function slimeBlasterFx.Stick(body: number, load: number)
	for _, flight in flights do
		if flight.Body == body and not flight.IsHop and not flight.Load then
			flight.Load = load
			return
		end
	end
	local eye = Workspace.CurrentCamera.CFrame.Position
	feed(body, load, eye, middleOf(body), false, heldFx.Now())
end

local function hop(from: Vector3, body: number, load: number, seconds: number, isOwn: boolean, now: number)
	table.insert(flights, {
		Shooter = 0,
		Count = 0,
		IsOwn = isOwn,
		IsHop = true,
		Body = body,
		Spot = middleOf(body) or from,
		From = from,
		Mouth = nil,
		LeavesAt = now,
		LandsAt = now + seconds,
		Arc = Tune.HOP_UP,
		Off = Vector3.zero,
		OffAt = 0,
		Leaves = 0.5,
		Size = Tune.HOP_SIZE,
		Jelly = nil,
		HasLeft = false,
		IsNear = false,
		DripsAt = math.huge,
		Load = load,
		At = from,
	})
end

local function land(flight: TFlight, now: number)
	give(flight.Jelly)
	flight.Jelly = nil
	local at, back = flight.At, (flight.From - flight.At) * FLAT
	back = (if back.Magnitude > 0.1 then back.Unit else UP) + UP * 0.5
	local id = flight.Body
	if id <= 0 then
		-- On the floor or a wall: wet, and gone.
		burst("Stick", Tune.STICK, at, back, 1)
		local floor = slimeFx.Floor(at)
		if at.Y - floor.Y < 6 then slimeFx.Puddle("Wet", floor, 0.8) end
		slimeFx.Globs(at, 3, 0.6, 12, 14, floor.Y)
		local onSplat = slimeBlasterFx.OnSplat
		if onSplat then onSplat(at) end
		return
	end

	local own = worn[id]
	-- Ahead of the server's word it is one more.
	local load = flight.Load or (if own then own.Load else 0) + 1
	feed(id, load, flight.From, at, flight.IsHop, now)
	burst(
		"Stick",
		if flight.IsHop then Tune.HOP_STICK else Tune.STICK,
		at,
		back,
		if flight.IsHop then 0.7 else 0.85 + 0.12 * load
	)
	if not flight.IsHop then slimeFx.Globs(at, 1.5, 0.5, 10, 14, slimeFx.Floor(at).Y) end
	local onStick = slimeBlasterFx.OnStick
	if onStick then onStick(at, load, flight.IsHop, flight.IsOwn) end
end

local function stepFlight(flight: TFlight, now: number): boolean
	if now < flight.LeavesAt then return true end
	if not flight.HasLeft then
		flight.HasLeft = true
		local mouth = flight.Mouth
		flight.From = (if mouth then mouth() else nil) or flight.From
		flight.Mouth = nil
		-- As many as this client draws; the rest are only told of where they land.
		if flight.IsNear or slimeFx.Away(flight.From) < Tune.WEAR_RANGE * fxBudget.Scale() then
			flight.Jelly = take("SlimeBlob")
			local trail = if flight.Jelly then flight.Jelly.Trail else nil
			if trail and not flight.IsHop then
				trail:Clear()
				trail.Enabled = not flight.IsNear
			end
		end
		if not flight.IsHop then
			local way = endOf(flight) - flight.From
			burst(
				"Spit",
				if flight.IsNear then Tune.SPIT_NEAR else Tune.SPIT,
				flight.From,
				if way.Magnitude > 0.1 then way else UP,
				if flight.IsNear then 0.4 else 1
			)
			local onSpit = slimeBlasterFx.OnSpit
			if onSpit then onSpit(flight.From, flight.IsOwn, flight.IsNear) end
		end
	end

	local whole = math.max(flight.LandsAt - flight.LeavesAt, 0.03)
	local share = (now - flight.LeavesAt) / whole
	retarget(flight, now)
	local to = endOf(flight)
	local bent = (now - flight.OffAt) / Tune.BENDS
	if bent < 1 then
		to += flight.Off * (1 - bent) * (1 - bent)
	end
	if share >= 1 then
		flight.At = to
		land(flight, now)
		return false
	end

	local line = to - flight.From
	flight.At = flight.From + line * share + UP * (4 * flight.Arc * share * (1 - share))
	local jelly = flight.Jelly
	if not jelly then return true end
	local way = line + UP * (4 * flight.Arc * (1 - 2 * share))
	way = if way.Magnitude > 0.1 then way.Unit else -Vector3.zAxis
	local since = now - flight.LeavesAt
	local grown = flight.Leaves + (1 - flight.Leaves) * math.clamp(share / Tune.GROWS_BY, 0, 1) ^ 0.7
	local wobble = Tune.WOBBLE * math.cos(since * Tune.WOBBLE_SWING) * math.exp(-since * Tune.WOBBLE_DIES)
	local long = Tune.STRETCH + wobble
	local thin = 1 / math.sqrt(long)
	local size = flight.Size * grown
	put(jelly, CFrame.lookAlong(flight.At, way), Vector3.new(thin, thin, long) * size)
	if flight.IsNear and jelly.Trail and not jelly.Trail.Enabled and share > 0.25 and not flight.IsHop then
		jelly.Trail:Clear()
		jelly.Trail.Enabled = true
	end
	if now >= flight.DripsAt and slimeFx.Away(flight.At) > Tune.DRIP_CLEAR then
		flight.DripsAt = now + Tune.DRIP_EVERY
		burst("Drip", Tune.DRIP, flight.At - way * 0.8, -way)
	end
	return true
end

-- ================================================================ The pops

type TChain = { Shooter: number, Count: number, LastAt: number, IsOwn: boolean }

local chains: { [number]: TChain } = {}
-- When the last whole pop was, anybody's.
local wholeAt = -math.huge

local function chainOf(shooter: number, isOwn: boolean, now: number): number
	local chain = chains[shooter]
	if not chain then
		chain = { Shooter = shooter, Count = 0, LastAt = now, IsOwn = isOwn }
		chains[shooter] = chain
	end
	chain.Count += 1
	chain.LastAt = now
	return chain.Count
end

export type TFed = { Body: number, Load: number, After: number }

-- Body `id` pops, its feet at `feet` as the server had them, reaching `radius`: `link` pops down its chain, with a blob of it
-- on its way to each of `fed`.
function slimeBlasterFx.Pop(
	shooter: number,
	id: number,
	feet: Vector3,
	radius: number,
	load: number,
	link: number,
	fed: { TFed },
	isOwn: boolean
)
	local now = heldFx.Now()
	local own = worn[id]
	local isBoss = if own then own.IsBoss else select(2, shapeOf(id))
	local at = middleOf(id) or feet + UP * Tune.CHEST
	-- A boss's goes off where its pile is; any other's round the body itself.
	if own and not isBoss then at = own.Frame.Position + UP * (at.Y - own.Frame.Position.Y) end
	letGo(id)
	-- One still on its way to it is lost in it.
	for index = #flights, 1, -1 do
		if flights[index].Body == id and flights[index].Load then
			give(flights[index].Jelly)
			table.remove(flights, index)
		end
	end

	local count = chainOf(shooter, isOwn, now)
	local size = radius / Tune.DRAWN
	local more = Tune.LINK_SHARE[math.min(link + 1, #Tune.LINK_SHARE)] * (0.7 + 0.1 * math.min(load, 3))
	if isBoss then more = 1.5 end
	blasts.Add(at, radius, BURN)
	local isWhole = isBoss or (link == 0 and now - wholeAt > Tune.WHOLE_EVERY)
	if isWhole then wholeAt = now end
	burst("Pop", if isWhole then Tune.POP else Tune.LINK_POP, at, UP, size, more)
	local floor = slimeFx.Floor(at)
	if at.Y - floor.Y < 9 then
		burst("PopFloor", if isWhole then Tune.POP_FLOOR else Tune.LINK_FLOOR, floor + UP * 0.08, UP, size, more)
		slimeFx.Puddle("Crash", floor, radius * Tune.PUDDLE)
		-- By the eye its jelly would be all there is to see.
		if isWhole and slimeFx.Away(floor) > Tune.CROWN_CLEAR then
			slimeFx.Crown("Splash", floor, radius * Tune.CROWN.Reach, Tune.CROWN.Tall * size)
		end
	end
	if isWhole then
		slimeFx.Flash(at, Tune.FLASH)
		local globs = Tune.GLOBS
		-- Nearer than its crown may be, few: one that flies at the lens hides the fight.
		if slimeFx.Away(at) < Tune.CROWN_CLEAR then
			more *= Tune.GLOBS_NEAR
		end
		slimeFx.Globs(at, globs.Count * more * (if isBoss then 2 else 1), globs.Size, globs.Out, globs.Lift, floor.Y)
	end

	local isFed: { [number]: boolean } = { [id] = true }
	for _, each in fed do
		isFed[each.Body] = true
		if each.Body > 0 then hop(at, each.Body, each.Load, each.After, isOwn, now) end
	end
	-- And those the first of a chain only splashed jump where they stand (one that wears any would leave it in the air).
	local bodies = slimeBlasterFx.Bodies
	if bodies and link == 0 then
		local hopped = 0
		for _, other in bodies.IdsNear(at, radius) do
			if hopped >= Tune.HOPPERS * fxBudget.Share() then break end
			if isFed[other] or worn[other] then continue end
			hopped += 1
			flungBodies.Nudge(bodies, other, "Hop", at, random:NextNumber(0, 0.05))
		end
	end
	local onPop = slimeBlasterFx.OnPop
	if onPop then onPop(at, radius, count, isBoss, false, isOwn) end
end

-- What was on `body` dried up: it lets go of it in a few drops.
function slimeBlasterFx.Dry(body: number)
	local at = middleOf(body)
	if not worn[body] or not at then return end
	letGo(body)
	slimeFx.Globs(at, 2, 0.6, 4, 4, slimeFx.Floor(at).Y)
end

-- Body `id` went down at `at` (Bodies.Killed).
function slimeBlasterFx.Killed(id: number, at: Vector3)
	local own = worn[id]
	fallen[id] = { Frame = if own then own.Frame else CFrame.new(at), At = heldFx.Now() }
end

-- How many blobs body `id` wears here, those on their way to it too: what the next shot is aimed by.
function slimeBlasterFx.LoadOf(id: number): number
	local own = worn[id]
	local load = if own then own.Load else 0
	for _, flight in flights do
		if flight.Body == id and flight.IsOwn and not flight.IsHop then
			load += 1
		end
	end
	return if own and own.FullAt then math.huge else load
end

-- ================================================================ The frame

-- One frame on, `dt` seconds of the match's.
function slimeBlasterFx.Step(dt: number)
	local now = heldFx.Now()
	for index = #flights, 1, -1 do
		local flight = flights[index]
		if flight and not stepFlight(flight, now) then
			-- Its landing may have taken others off the list.
			local place = table.find(flights, flight)
			if place then table.remove(flights, place) end
		end
	end
	for id, own in worn do
		if not stepWorn(own, now, dt) then letGo(id) end
	end
	for id, gone in fallen do
		if now - gone.At > 1.2 then fallen[id] = nil end
	end
	for shooter, chain in chains do
		if now - chain.LastAt < Tune.CHAIN_SECONDS then continue end
		chains[shooter] = nil
		local onChain = slimeBlasterFx.OnChain
		if onChain and chain.Count >= Tune.JOY then onChain(shooter, chain.Count) end
	end

	if #movedParts > 0 then
		Workspace:BulkMoveTo(movedParts, movedFrames, Enum.BulkMoveMode.FireCFrameChanged)
		table.clear(movedParts)
		table.clear(movedFrames)
	end
	kitLayers.EndFrame(kit)
end

return slimeBlasterFx
