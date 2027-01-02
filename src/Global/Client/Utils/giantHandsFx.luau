-- The Giant Hands as they are seen, all but the holder's own body (GiantHandsController's): a shot is GiantHandsCore's plan, and
-- this lays its hands by giantHandsPose and throws what each of its beats throws, on the seconds they are dealt.
--   Crack  the floor shakes where a hand will come, and splits from the middle out with molten light in it.
--   Rise   the hand is through: the floor's own blocks stood up round its hole, a short column of fire and dark out of it.
--   Open   a fist opens, a cage begins to shut, two palms begin to come.
--   Fall   the palm's blow: the floor runs out from under it to where the blow reaches, split from each claw, stamped.
--   Shut   the fist: light and the bricks of what it holds squeezed out of every gap between its fingers.
--   Meet   two palms: a wall of light, fire and bricks forced up and out of the line they meet on, and the floor in a wave.
--   Sink   it is dragged under, its claws furrowing the floor, and the hole shuts behind it.
-- The floor's part is giantHandsFloor's, the heart giantHandsHeld's and the holder's arms giantHandsStone's. The hands are pooled, eight
-- at most of each look (GiantHand, in Models.Guns.Mythic and Models.GoldGuns), and built ahead one a frame (Warm), so none is made in
-- the frame of a shot.
-- Templates: ReplicatedStorage.Effects.GiantHandsFx (Assets/effects/gianthands/make_kit.py); one the place lacks is skipped.
local Lighting = game:GetService("Lighting")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local burstLayers = require(script.Parent.burstLayers)
local fxBudget = require(script.Parent.fxBudget)
local giantHandsFloor = require(script.Parent.giantHandsFloor)
local giantHandsHeld = require(script.Parent.giantHandsHeld)
local giantHandsStone = require(script.Parent.giantHandsStone)
local giantHandsPose = require(script.Parent.giantHandsPose)
local kitLayers = require(script.Parent.kitLayers)
local targetHits = require(script.Parent.targetHits)
local thrownPieces = require(script.Parent.thrownPieces)
local worldParams = require(script.Parent.worldParams)

local giantHandsFx = {}

export type TPlan = GiantHandsCore.TPlan
export type TBeat = "Crack" | "Break" | "Rise" | "Open" | "Fall" | "Shut" | "Meet" | "Sink"
export type TView = giantHandsHeld.TView

-- Told each beat as it is drawn, and where: the view's shakes and giantHandsSounds hang on it (GiantHandsController).
giantHandsFx.OnBeat = nil :: ((plan: TPlan, beat: TBeat, at: Vector3, isOwn: boolean) -> ())?

local KIT = "GiantHandsFx"
local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local R = NumberRange.new
local PARK = CFrame.new(0, -400, 0)
local STONE = Color3.fromRGB(150, 146, 140)
local WHITE = Color3.new(1, 1, 1)
-- A plan's hand that comes up this far from where it was is another's word.
local MOVED = 0.5

local Tune = table.freeze({
	-- Hands at once, and how many stand ready (two of each side: a Clap's come up as the last shot's goes down).
	HANDS = 8,
	READY = 4,
	-- Nothing of a shot further than this from the eye but its hands.
	RANGE = 190,
	-- A burst nearer the eye than NEAR is as much smaller, never under LEAST of it: what fills the view hides the fight.
	NEAR = 26,
	NEAR_LEAST = 0.36,
	-- Nor any of a blow's soft light this near: it is the whole view.
	NEAR_GLOW = 15,
	-- Of each layer, what somebody else's hands throw: a squad may hold four of it.
	OTHERS = 0.45,
	-- A piece of a hand this near a camera is not drawn for it (a teammate's in its way), or it fills the screen.
	LENS = 1.6,

	-- At the press. What is a hand's own is times its size.
	TREMBLES = 4.4,
	TREMBLE_SECONDS = 0.13,
	CRACK = { Grit = R(7, 9), Embers = R(4, 5) },
	CRACKS = 4,
	-- As long as the blow that follows reaches, by these shares.
	CRACK_LONG = R(0.68, 0.92),
	CRACK_WIDE = 0.34,
	CRACK_RUNS = 0.1,
	CRACK_LIVES = 0.85,

	-- What falls off the hand that pulls, and where it lands.
	DRIP = { Fire = R(3) },
	DRIPS = { Embers = R(3), Grit = R(2) },
	-- The floor breaks this long before the hand's blow: it is coming through it already.
	BREAKS = 0.05,
	HOLE = 2.7,
	-- It is shutting already as the last of the hand goes.
	SHUTS = 0.2,
	-- Its blocks stand from so far out of the middle to so far.
	CROWN_IN = 2.6,
	CROWN_OUT = 4.8,
	CROWN_HIGH = 2.1,
	RISE = {
		Core = R(1),
		Bars = R(4, 5),
		Darks = R(3),
		Fire = R(9, 11),
		Shade = R(5, 6),
		Rock = R(7, 8),
		Violet = R(6, 7),
		Puffs = R(3),
	},
	RISE_BRICKS = 4,
	BREATH = { Embers = R(1, 2) },
	BREATH_EVERY = 0.1,
	-- The heat of its hole behind a single hand: a dark one in the dark has its shape against it.
	HALO = { Haze = R(1) },
	-- That, and the light that goes with it, only in a place no brighter than this (the cave is 0.3, the lobby 1): under a
	-- bright sky the haze was a sun on the horizon.
	DARK = 0.6,

	FALL = {
		Core = R(1),
		Afterglow = R(1),
		Bars = R(6),
		Darks = R(3),
		Streaks = R(5, 6),
		Rock = R(7, 9),
		Fire = R(8, 10),
		Violet = R(6, 7),
	},
	DUST = { Puffs = R(1), Grit = R(2) },
	FALL_DUSTS = 8,
	FALL_BRICKS = 6,
	FALL_CRACKS = 6,
	-- A crown of its slabs round it, out to the dealt edge: no higher than its knuckles, or the hand that lies there is hidden.
	FALL_HIGH = 2.3,
	FALL_SPEED = 90,
	FALL_HOLDS = 0.04,
	-- The stamp is this many studs of a hand's size across.
	PRINT = 12.5,
	PRINT_LIVES = 1.1,

	-- The furrows of its claws as it is dragged home.
	RAKE_WIDE = 2,
	RAKE_LIVES = 0.7,
	RAKE = { Embers = R(1, 2), Grit = R(2, 3) },
	RAKE_EVERY = 0.07,

	SHUT = { Core = R(1), Afterglow = R(1), Bars = R(5), Rays = R(5, 6) },
	SQUEEZE = { Bars = R(1), Violet = R(3, 4), Fire = R(2), Dry = R(2, 3), Shade = R(1, 2) },
	-- Again as it is shaken, this long after.
	SQUEEZE_AGAIN = { Dry = R(2), Violet = R(1, 2) },
	SHAKES = { 0.1, 0.19 },
	SHUT_BRICKS = 6,

	MEET = {
		Core = R(1),
		Afterglow = R(1),
		Bars = R(6),
		Rays = R(6),
		Streaks = R(8),
		Molten = R(5, 6),
		Fire = R(8, 9),
		Violet = R(9, 10),
		Shade = R(6),
		Glints = R(7),
	},
	-- Out of the line they meet on: so far along it (a share of its half), so many degrees off straight up. A wall, not a ball.
	SEAMS = {
		{ Along = 0, Lean = 0 },
		{ Along = 0.45, Lean = 24 },
		{ Along = -0.45, Lean = -12 },
		{ Along = 0.9, Lean = 54 },
		{ Along = -0.9, Lean = -22 },
	},
	SEAM = { Glow = R(1), Fan = R(2), Fire = R(2), Violet = R(3), Dry = R(2), Shade = R(1) },
	SEAM_LOW = 2.2,
	SEAM_CLEAR = 9,
	MEET_BRICKS = 22,
	MEET_DUSTS = 10,
	-- Out to the ring, as its wave goes.
	MEET_CRACKS = 8,
	MEET_LONG = R(0.55, 0.84),
	MEET_WIDE = 0.25,
	-- The floor's wave after it, out to the ring.
	WAVE_FROM = 4,
	WAVE_HIGH = 2.8,
	-- Their wrists go through the floor to get there: blocks pushed aside.
	PLOUGH_HIGH = 2,
	PLOUGH_HALF = 2.4,

	-- A stone of a holder's arm as it locks.
	LOCK = { Glow = R(1), Cubes = R(5) },
	-- The glow of a small stone hand as its giant one works: at the press, just before the blow, at it, and where it cools to.
	HEATS = { From = 1, To = 2, Blow = 2.8, Cold = 0.8 },
	HEAT_COOLS = 5,

	-- Its paint's glow, what each beat adds (gone at FLARE_COOLS a second), and what is left of it going down.
	-- Past 3 its golds are white.
	GLOW = 1.2,
	FLARES = { Rise = 0.8, Fall = 0.8, Shut = 1.2, Meet = 1.8 },
	FLARE_COOLS = 3.5,
	-- The light that goes with it: how bright, and how far before its palm and over it.
	GLOW_LIGHT = 0.35,
	GLOW_BEFORE = 5,
	GLOW_OVER = 3,
	GLOW_SINKS = 0.2,

	SINK = { Embers = R(5, 6), Grit = R(6, 7), Puffs = R(3) },
	CLOSES = 0.3,

	-- The first bodies of a blow answer whole, the next with little, the rest not at all (their own bursts are theirs).
	BITES = 7,
	BITES_REST = 18,
	BITE = { Violet = R(2), Fire = R(2) },
	BITE_REST = { Violet = R(1), Fire = R(1) },
	BITE_LATE = 0.5,

	BRICKS = 90,
	COLORS = 8,
})
-- The flash of a beat: how bright, how long.
local LIGHTS: { [string]: { number } } = table.freeze({
	Rise = { 0.3, 0.2 },
	Fall = { 0.3, 0.22 },
	Shut = { 0.35, 0.25 },
	Meet = { 0.6, 0.4 },
})

local GLOWS: { [string]: boolean } = table.freeze({ Core = true, Afterglow = true, Glow = true })

-- A body with no bricks of its own.
local PLAIN =
	table.freeze({ Color3.fromRGB(216, 192, 146), Color3.fromRGB(236, 218, 180), Color3.fromRGB(122, 94, 66) })
-- A claw's point, and the part it is on.
local CLAWS = table.freeze({ { "PointA", "TipA" }, { "PointB", "TipB" }, { "PointC", "TipC" }, { "PointD", "TipD" } })
-- What a shut fist's middle is the middle of.
local FIST = table.freeze({ "Palm", "FingerB", "FingerC", "TipA", "TipB", "TipC", "TipD" })
-- The gaps of a fist light comes out of: between these two.
local GAPS = table.freeze({
	{ "FingerA", "FingerB" },
	{ "FingerB", "FingerC" },
	{ "FingerC", "FingerD" },
	{ "Thumb", "FingerA" },
	{ "TipB", "TipC" },
})

type TPiece = {
	Part: BasePart,
	Paint: SurfaceAppearance?,
	Name: string,
	Offset: CFrame,
	Size: Vector3,
	Half: Vector3,
	Unseen: number,
}
type TRig = {
	Side: number,
	-- In the donors' gold, for a holder who wears it.
	IsGold: boolean,
	Pieces: { TPiece },
	-- The model's own marks (a claw's point, a crystal's), from the joint of the part each is on.
	Points: { [string]: Vector3 },
	Size: number,
	-- How much over its own glow it burns now, and how bright its paint was last written.
	Flare: number,
	Glow: number,
	IsOut: boolean,
	TakenAt: number,
	-- Whose hand it is now.
	Holder: TDrawn?,
}
type TDrawn = {
	Rig: TRig?,
	Frames: { [string]: CFrame },
	IsOut: boolean,
	Hole: giantHandsFloor.TMark?,
	-- Its claws' furrows, and a wrist's way through the floor.
	Rakes: { [string]: giantHandsFloor.TMark },
	Wrist: Vector3?,
	-- Where its plan had it come up, and the floor there.
	At: Vector3,
	Floor: Vector3,
	Color: Color3,
}
type TDue = { At: number, Beat: TBeat }
type TCast = {
	Shooter: Model,
	-- Its holder's, as they fired.
	Eye: Vector3,
	Plan: TPlan,
	Kind: string,
	IsOwn: boolean,
	IsGold: boolean,
	Age: number,
	Hands: { TDrawn },
	Dues: { TDue },
	Next: number,
	SinkAt: number,
	BreathAt: number,
	RakeAt: number,
	Shaken: number,
	-- The colours of what it has hold of, and how many bodies its last blow has been seen to find.
	Colors: { Color3 },
	Turn: number,
	Bitten: number,
	BlowAt: number,
	IsNear: boolean,
}

local kit = kitLayers.New({ Core = true, Afterglow = true })
-- Thrown all round its holder: a copy moved from a burst in view to one behind them would leave the first hanging.
kitLayers.KeepApart(kit)
local bricks = thrownPieces.NewPool("GiantHandsBricks", Tune.BRICKS)
bricks.Landed = thrownPieces.BrickLanded
local brickParts: { BasePart } = {}
local random = Random.new()
local casts: { TCast } = {}
local rigs: { TRig } = {}
local isWarming = false
-- Whether somebody has it plain, and in gold: the looks hands are built ahead in.
local hasPlain, hasGold = false, false
-- Each holder's, as the controller gave it this frame.
local views: { [Model]: TView } = {}
-- How much of a burst the cast being stepped may throw.
local allowed = 1
local clock = 0
local light: PointLight? = nil
local lightHolder: Attachment? = nil
local litAt, litPeak, litSeconds = -math.huge, 0, 1
local handLight: PointLight? = nil
local handLightHolder: Attachment? = nil
local isHandLit = false
-- What is moved this frame, all in one call.
local parts: { BasePart } = {}
local frames: { CFrame } = {}
local laid = 0

-- ================================================================ What it is made of

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
		giantHandsFloor.SetKit(folder)
		giantHandsHeld.SetKit(folder)
		if not folder then return nil end
		local debris = folder:FindFirstChild("Debris")
		for _, child in if debris and #brickParts == 0 then debris:GetChildren() else {} do
			if child:IsA("BasePart") then brickParts[#brickParts + 1] = child end
		end
	end
	return folder:FindFirstChild(name)
end

local function resize(rig: TRig, size: number)
	if rig.Size == size then return end
	rig.Size = size
	for _, piece in rig.Pieces do
		piece.Part.Size = piece.Size * size
		piece.Half = piece.Size * (size / 2) + Vector3.one * Tune.LENS
	end
end

-- How many hands there are, plain or in gold.
local function countRigs(isGold: boolean): number
	local count = 0
	for _, rig in rigs do
		if rig.IsGold == isGold then
			count += 1
		end
	end
	return count
end

local function newRig(side: number, isGold: boolean): TRig?
	local source = giantHandsStone.Source(side, isGold)
	if not source then return nil end
	local pieces: { TPiece } = {}
	local points: { [string]: Vector3 } = {}
	for _, child in source:GetDescendants() do
		if not child:IsA("BasePart") then continue end
		local part = child:Clone()
		local joint = child.PivotOffset.Position
		for _, item in part:GetChildren() do
			if item:IsA("SurfaceAppearance") then continue end
			if item:IsA("Attachment") then points[item.Name] = item.Position - joint end
			item:Destroy()
		end
		part.Name = "GiantHand"
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		-- A great hand that throws no shadow is a picture of one.
		part.CastShadow = true
		part.CFrame = PARK
		part.Parent = Workspace.Terrain
		pieces[#pieces + 1] = {
			Part = part,
			Paint = part:FindFirstChildOfClass("SurfaceAppearance"),
			Name = child.Name,
			Offset = child.PivotOffset:Inverse(),
			Size = child.Size,
			Half = child.Size / 2 + Vector3.one * Tune.LENS,
			Unseen = 0,
		}
	end
	local rig = {
		Side = side,
		IsGold = isGold,
		Pieces = pieces,
		Points = points,
		Size = 1,
		Flare = 0,
		Glow = Tune.GLOW,
		IsOut = false,
		TakenAt = -math.huge,
		Holder = nil,
	}
	rigs[#rigs + 1] = rig
	return rig
end

-- A free hand of `side`, one that is `size` already before any other; the oldest out when all of them are.
local function takeRig(side: number, size: number, isGold: boolean, holder: TDrawn): TRig?
	local best: TRig?, oldest: TRig? = nil, nil
	for _, rig in rigs do
		if rig.Side ~= side or rig.IsGold ~= isGold then continue end
		if rig.IsOut then
			if not oldest or rig.TakenAt < oldest.TakenAt then oldest = rig end
		elseif not best or (best.Size ~= size and rig.Size == size) then
			best = rig
		end
	end
	local found = best or (if countRigs(isGold) < Tune.HANDS then newRig(side, isGold) else nil) or oldest
	if not found then return nil end
	-- Taken from a hand still out: that one is not to lay it any more, nor put it away.
	if found.IsOut and found.Holder then found.Holder.Rig = nil end
	found.Holder = holder
	resize(found, size)
	found.IsOut, found.TakenAt, found.Flare = true, clock, 0
	return found
end

local function move(part: BasePart, frame: CFrame)
	laid += 1
	parts[laid], frames[laid] = part, frame
end

local function park(rig: TRig)
	rig.IsOut, rig.Holder = false, nil
	for _, piece in rig.Pieces do
		move(piece.Part, PARK)
	end
end

-- Where mark `point` of a hand is, on its part `name`.
local function pointOf(drawn: TDrawn, point: string, name: string): Vector3?
	local frame, rig = drawn.Frames[name], drawn.Rig
	if not frame then return nil end
	local off = if rig then rig.Points[point] else nil
	return if rig and off then frame * (off * rig.Size) else frame.Position
end

-- ================================================================ What it throws

local dries: { [string]: ColorSequence } = {}
local painted: { [ParticleEmitter]: ColorSequence } = setmetatable({}, { __mode = "k" }) :: any

-- A dry thing's voxel: paler as it is born, its own colour, and darker while still solid.
local function dry(color: Color3): ColorSequence
	local key = color:ToHex()
	local own = dries[key]
	if own then return own end
	own = ColorSequence.new({
		ColorSequenceKeypoint.new(0, color:Lerp(WHITE, 0.2)),
		ColorSequenceKeypoint.new(0.4, color),
		ColorSequenceKeypoint.new(1, color:Lerp(Color3.new(), 0.45)),
	})
	dries[key] = own
	return own
end

local function paint(emitter: ParticleEmitter?, color: Color3)
	if not emitter then return end
	local own = dry(color)
	if painted[emitter] == own then return end
	painted[emitter] = own
	emitter.Color = own
end

-- `counts` of template `name`'s layers out of `at` round `up`, smaller the nearer the eye it is; what is the floor's in `floor`,
-- what was a body's in `body`.
local function burst(
	name: string,
	counts: { [string]: NumberRange },
	at: Vector3,
	up: Vector3,
	size: number,
	floor: Color3?,
	body: Color3?
)
	if not template(name) then return end
	local away = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local layers = kitLayers.PlaceSized(kit, name, size * math.clamp(away / Tune.NEAR, Tune.NEAR_LEAST, 1), at, up)
	local emitters = layers.Emitters
	if floor then
		paint(emitters.Grit, floor)
		paint(emitters.Puffs, floor:Lerp(WHITE, 0.3))
	end
	if body then paint(emitters.Dry, body) end
	for layer, range in counts do
		if away < Tune.NEAR_GLOW and GLOWS[layer] then continue end
		burstLayers.Emit(layers, layer, math.ceil(burstLayers.Roll(range) * allowed))
	end
end

-- `count` bricks from about `at` over a floor at height `floor`: `aim` says from where, how fast and in what colour each goes.
local function throwBricks(
	at: Vector3,
	count: number,
	floor: number,
	aim: (index: number) -> (Vector3, Vector3, Color3)
)
	if #brickParts == 0 then return end
	local away = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	for index = 1, thrownPieces.Allowed(bricks, count, away) do
		local from, velocity, color = aim(index)
		-- None at the lens: what would fly that way flies off it.
		local toEye = (Workspace.CurrentCamera.CFrame.Position - from) * FLAT
		if toEye.Magnitude > 0.1 then
			local nearing = velocity:Dot(toEye.Unit)
			if nearing > 0 then
				velocity -= toEye.Unit * (nearing * 1.7)
			end
		end
		thrownPieces.Throw(bricks, brickParts[random:NextInteger(1, #brickParts)], color, from, velocity, floor)
	end
end

local function newLight(): (PointLight?, Attachment?)
	local source = template("Light")
	if not source then return nil, nil end
	local copy = source:Clone() :: Attachment
	copy.Parent = Workspace.Terrain
	return copy:FindFirstChildOfClass("PointLight"), copy
end

local function lit(at: Vector3, beat: string)
	if not light then
		light, lightHolder = newLight()
	end
	local holder = lightHolder
	if not light or not holder then return end
	local peak, seconds = LIGHTS[beat][1], LIGHTS[beat][2]
	-- A small one never puts out a great one.
	if litPeak * (1 - (clock - litAt) / litSeconds) > peak then return end
	holder.WorldPosition = at
	light.Enabled = true
	litAt, litPeak, litSeconds = clock, peak, seconds
end

-- A soft one that goes with a single hand, of its holder's own alone: dark stone over a dark floor has no shape without it (two
-- palms light each other).
local function lightHand()
	local at: Vector3? = nil
	local isDark = #casts > 0 and Lighting.Brightness < Tune.DARK
	for index = #casts, 1, -1 do
		local cast = casts[index]
		local drawn = cast.Hands[1]
		if not isDark then break end
		if not cast.IsOwn or cast.Kind == "Clap" or not drawn.IsOut or not drawn.Frames.Palm then continue end
		at = drawn.Frames.Palm.Position - cast.Plan.Way * Tune.GLOW_BEFORE + UP * Tune.GLOW_OVER
		break
	end
	if at and not handLight then
		handLight, handLightHolder = newLight()
		if handLight then handLight.Brightness = Tune.GLOW_LIGHT end
	end
	local lamp, holder = handLight, handLightHolder
	if not lamp or not holder then return end
	if at then holder.WorldPosition = at end
	local isOn = at ~= nil
	if isOn ~= isHandLit then
		isHandLit = isOn
		lamp.Enabled = isOn
	end
end

local function around(turn: number): Vector3
	return Vector3.new(math.cos(turn), 0, math.sin(turn))
end

-- Its crystals and melt burn up, to cool again by themselves.
local function flare(drawn: TDrawn, glow: number)
	local rig = drawn.Rig
	if rig then rig.Flare = math.max(rig.Flare, glow) end
end

local function anyWay(): Vector3
	return around(random:NextNumber(0, 2 * math.pi))
end

-- `count` cracks out of `at`, each from `inner` studs off it and as `long` as that says, whole for `life`.
local function cracks(
	at: Vector3,
	normal: Vector3,
	count: number,
	inner: number,
	long: NumberRange,
	life: number,
	wide: number?,
	runs: number?
)
	local own = math.max(math.round(count * math.clamp(fxBudget.Share(), 0.5, 1)), 3)
	local offset = random:NextNumber(0, 2 * math.pi)
	for index = 1, own do
		local way = around(offset + (index + random:NextNumber(-0.25, 0.25)) / own * 2 * math.pi)
		local far = random:NextNumber(long.Min, long.Max)
		giantHandsFloor.Mark(
			"Crack",
			at + way * inner,
			normal,
			way,
			far,
			far * (wide or Tune.CRACK_WIDE),
			random:NextNumber(0, 0.03),
			runs or Tune.CRACK_RUNS,
			life
		)
	end
end

-- Dust run out flat from a ring `from` studs round `at`.
local function dustRing(at: Vector3, count: number, from: number, size: number, color: Color3)
	for index = 1, count do
		local out = around(index / count * 2 * math.pi)
		burst("Dust", Tune.DUST, at + out * from + UP * 0.5, out + UP * 0.1, size, color)
	end
end

-- ================================================================ Its beats

-- Of what it has hold of, one after another.
local function colorOf(cast: TCast): Color3
	cast.Turn += 1
	local colors = if #cast.Colors > 0 then cast.Colors else PLAIN
	return colors[cast.Turn % #colors + 1]
end

local function crack(cast: TCast)
	for _, hand in cast.Plan.Hands do
		if not cast.IsNear then break end
		giantHandsHeld.Feed(cast.Shooter, hand.Side)
		local palm = giantHandsHeld.Palm(cast.Shooter, hand.Side)
		local foot = if palm then giantHandsFloor.Under(palm) else nil
		if not palm or not foot then continue end
		burst("Drip", Tune.DRIP, palm, -UP, 1)
		burst("Crack", Tune.DRIPS, foot + UP * 0.2, UP, 0.6)
	end
	for index, hand in cast.Plan.Hands do
		local drawn = cast.Hands[index]
		local spot, normal, part = giantHandsFloor.Under(hand.At)
		drawn.Floor = spot or hand.At
		drawn.Color = if part then part.Color else STONE
		if not cast.IsNear or not spot then continue end
		local size, reach = hand.Size, cast.Plan.Blows[1].Radius
		giantHandsFloor.Tremble(spot, Tune.TREMBLES * size, Tune.TREMBLE_SECONDS)
		cracks(
			spot,
			normal,
			Tune.CRACKS,
			0.4,
			R(Tune.CRACK_LONG.Min * reach, Tune.CRACK_LONG.Max * reach),
			Tune.CRACK_LIVES
		)
		burst("Crack", Tune.CRACK, spot + UP * 0.3, UP, size, drawn.Color)
	end
end

local function openHole(drawn: TDrawn, at: Vector3, size: number)
	local _, normal = giantHandsFloor.Under(at)
	-- The picture's own edge is at four fifths of it.
	local wide = Tune.HOLE * 2.5 * size
	local way = around(random:NextInteger(0, 3) * math.pi / 2)
	drawn.Hole = giantHandsFloor.Mark("Hole", at - way * wide / 2, normal, way, wide, wide, 0, 0, math.huge)
end

local function shutHole(drawn: TDrawn)
	if drawn.Hole then giantHandsFloor.End(drawn.Hole, Tune.CLOSES) end
	drawn.Hole = nil
end

local function breakFloor(cast: TCast)
	local isClap = cast.Plan.Kind == "Clap"
	for index, hand in cast.Plan.Hands do
		local drawn = cast.Hands[index]
		local at, size = drawn.Floor, hand.Size
		-- None of it past what the rise deals: a Clap's wrists deal less than they are wide.
		local most = cast.Plan.Blows[index].Radius
		local outer = math.min(Tune.CROWN_OUT * size, most - 0.3)
		openHole(drawn, at, math.min(size, most * 0.9 / Tune.HOLE))
		giantHandsFloor.Crown(
			at,
			math.min(Tune.CROWN_IN * size, outer * 0.7),
			outer,
			Tune.CROWN_HIGH * size,
			-- A Clap's wrists leave theirs.
			(if isClap then giantHandsPose.Beats(cast.Plan).Open + 0.1 else cast.SinkAt) - cast.Age
		)
		throwBricks(at, Tune.RISE_BRICKS, at.Y, function()
			local out = anyWay()
			return at + out * 2.4 * size + UP * 0.8,
				out * random:NextNumber(5, 12) + UP * random:NextNumber(20, 30),
				drawn.Color
		end)
	end
end

local function rise(cast: TCast)
	for index, hand in cast.Plan.Hands do
		local drawn = cast.Hands[index]
		burst("Rise", Tune.RISE, drawn.Floor + UP * 0.6, UP, hand.Size ^ 0.7, drawn.Color)
		lit(drawn.Floor + UP * 5, "Rise")
		flare(drawn, Tune.FLARES.Rise)
	end
end

local function fall(cast: TCast, blow: GiantHandsCore.TBlow)
	local plan, hand = cast.Plan, cast.Plan.Hands[1]
	local spot, normal, part = giantHandsFloor.Under(blow.Center)
	local at = spot or blow.Center
	local color = if part then part.Color else cast.Hands[1].Color
	local size, reach = hand.Size, blow.Radius
	local long = Tune.PRINT * size
	-- The stamp is the palm's as it lies, which is not always square to the shot.
	local palm, fingers, middle = cast.Hands[1].Frames.Palm, plan.Way, at
	if palm then
		local flat = palm.ZVector * FLAT
		if flat.Magnitude > 0.3 then
			fingers = flat.Unit
			middle = palm.Position * FLAT + UP * at.Y + fingers * ((at - palm.Position) * FLAT).Magnitude
		end
	end
	giantHandsFloor.Mark(
		if hand.Side == 1 then "Print" else "PrintLeft",
		middle + fingers * long / 2,
		normal,
		-fingers,
		long,
		long,
		0,
		0,
		Tune.PRINT_LIVES
	)
	cracks(at, normal, Tune.FALL_CRACKS, reach * 0.36, R(reach * 0.45, reach * 0.63), Tune.CRACK_LIVES)
	giantHandsFloor.Ripple(at, reach * 0.52, reach, Tune.FALL_SPEED, Tune.FALL_HIGH, cast.Eye, Tune.FALL_HOLDS)
	burst("Fall", Tune.FALL, at + UP * 2.4, (UP + plan.Way * 0.5).Unit, size ^ 0.6, color)
	dustRing(at, Tune.FALL_DUSTS, reach * 0.42, 0.9 * size, color)
	throwBricks(at, Tune.FALL_BRICKS, at.Y, function()
		local out = anyWay()
		return at + out * reach * 0.5 + UP * 0.8,
			out * random:NextNumber(18, 30) + UP * random:NextNumber(14, 22),
			color
	end)
	lit(at + UP * 5, "Fall")
	flare(cast.Hands[1], Tune.FLARES.Fall)
end

-- Where the fist's own heart is, by its pieces.
local function heartOf(at: { [string]: CFrame }): Vector3
	local sum = Vector3.zero
	for _, name in FIST do
		sum += at[name].Position
	end
	return sum / #FIST
end

local function squeeze(cast: TCast, counts: { [string]: NumberRange }, scale: number)
	local hand, drawn = cast.Plan.Hands[1], cast.Hands[1]
	local heart, low = heartOf(drawn.Frames), drawn.Floor.Y + 0.4
	for _, gap in GAPS do
		local from = (drawn.Frames[gap[1]].Position + drawn.Frames[gap[2]].Position) / 2
		local out = from - heart
		out = (if out.Magnitude > 0.1 then out.Unit else UP) + UP * 0.35
		if from.Y < low then from = Vector3.new(from.X, low, from.Z) end
		burst("Squeeze", counts, from, out, hand.Size ^ 0.6 * scale, drawn.Color, colorOf(cast))
	end
end

local function shut(cast: TCast)
	local hand, drawn = cast.Plan.Hands[1], cast.Hands[1]
	if not drawn.Frames.Palm then return end
	local heart = heartOf(drawn.Frames)
	burst("Shut", Tune.SHUT, heart, UP, hand.Size ^ 0.6, drawn.Color)
	squeeze(cast, Tune.SQUEEZE, 1)
	throwBricks(heart, Tune.SHUT_BRICKS, drawn.Floor.Y, function(index)
		local out = around(index / Tune.SHUT_BRICKS * 2 * math.pi + random:NextNumber(-0.3, 0.3))
		return heart + out * 1.6 * hand.Size + UP,
			out * random:NextNumber(16, 28) + UP * random:NextNumber(10, 20),
			colorOf(cast)
	end)
	lit(heart + UP * 2, "Shut")
	flare(drawn, Tune.FLARES.Shut)
end

local function meet(cast: TCast, blow: GiantHandsCore.TBlow)
	local plan, one, two = cast.Plan, cast.Hands[1], cast.Hands[2]
	local size = plan.Hands[1].Size
	local spot, normal, part = giantHandsFloor.Under(blow.Center)
	local floor = spot or blow.Center
	local color = if part then part.Color else one.Color
	local a, b = one.Frames.Palm, two.Frames.Palm
	local high = if a and b then (a.Position.Y + b.Position.Y) / 2 - floor.Y else 4 * size
	local heart = floor + UP * math.max(high, 3)
	local half = blow.Half or 6
	local scale = size ^ 0.55
	-- The line they meet on goes the way it was fired. What is thrown back along it goes up, not at the eye behind its holder.
	local way = plan.Way
	burst("Meet", Tune.MEET, heart, (UP * 0.9 + way * 0.45).Unit, scale * 0.9, color)
	for index, seam in Tune.SEAMS do
		local lean = math.rad(seam.Lean)
		local out = UP * math.cos(lean) + way * math.sin(lean)
		local from = floor + way * half * seam.Along + UP * (Tune.SEAM_LOW + high * (1 - math.abs(seam.Along)))
		-- Never up through its holder.
		if ((from - cast.Eye) * FLAT).Magnitude < Tune.SEAM_CLEAR then continue end
		burst("Seam", Tune.SEAM, from, out, scale, color, colorOf(cast))
		if index % 2 == 0 then burst("Seam", Tune.SQUEEZE_AGAIN, from - UP, out, scale, color, colorOf(cast)) end
	end
	local aside = Vector3.new(-way.Z, 0, way.X)
	throwBricks(heart, Tune.MEET_BRICKS, floor.Y, function(index)
		local sign = if index % 2 == 0 then 1 else -1
		local lean = random:NextNumber(0.1, if sign > 0 then 1.1 else 0.4) * sign
		return floor + way * half * random:NextNumber(0, 0.9) * sign + UP * random:NextNumber(2, 9),
			(UP * math.cos(lean) + way * math.sin(lean)) * random:NextNumber(38, 66) + aside * random:NextNumber(-7, 7),
			if index % 3 == 0 then color else colorOf(cast)
	end)
	dustRing(floor, Tune.MEET_DUSTS, 6, 1.6, color)
	lit(heart + UP * 2, "Meet")
	flare(one, Tune.FLARES.Meet)
	flare(two, Tune.FLARES.Meet)
	for _, drawn in cast.Hands do
		for _, mark in drawn.Rakes do
			giantHandsFloor.End(mark, Tune.RAKE_LIVES)
		end
		table.clear(drawn.Rakes)
	end
	-- One hole for both of them now.
	openHole(one, floor, size * 0.8)
	local ring = plan.Ring
	if not ring then return end
	local far = ring.Radius
	cracks(
		floor,
		normal,
		Tune.MEET_CRACKS,
		far * 0.03,
		R(far * Tune.MEET_LONG.Min, far * Tune.MEET_LONG.Max),
		Tune.CRACK_LIVES * 1.3,
		Tune.MEET_WIDE,
		far / ring.Speed
	)
	giantHandsFloor.Ripple(floor, Tune.WAVE_FROM * size, ring.Radius, ring.Speed, Tune.WAVE_HIGH, cast.Eye)
end

local function sink(cast: TCast)
	for index, hand in cast.Plan.Hands do
		local drawn = cast.Hands[index]
		local at = (if cast.Plan.Kind == "Clap" then drawn.Wrist else nil) or drawn.Floor
		burst("Sink", Tune.SINK, at + UP * 0.6, UP, hand.Size ^ 0.5 * 0.9, drawn.Color)
	end
end

local function play(cast: TCast, beat: TBeat)
	local plan = cast.Plan
	local blow: GiantHandsCore.TBlow? = nil
	for _, own in plan.Blows do
		if own.Beat == beat then
			blow = own
			cast.Bitten, cast.BlowAt = 0, cast.Age
			break
		end
	end
	if beat == "Crack" then
		crack(cast)
	elseif cast.IsNear then
		if beat == "Break" then
			breakFloor(cast)
		elseif beat == "Rise" then
			rise(cast)
		elseif beat == "Fall" and blow then
			fall(cast, blow)
		elseif beat == "Shut" then
			shut(cast)
		elseif beat == "Meet" and blow then
			meet(cast, blow)
		elseif beat == "Sink" then
			sink(cast)
		end
	end
	local told = giantHandsFx.OnBeat
	-- The floor's breaking is this module's own.
	if told and beat ~= "Break" then
		told(plan, beat, if blow and beat ~= "Rise" then blow.Center else plan.Floor, cast.IsOwn)
	end
end

-- ================================================================ What it is told

-- Hands, blocks and bricks are built from now on, a few a frame: as somebody takes the weapon (`isGold`: in the donors' gold).
function giantHandsFx.Warm(isGold: boolean)
	if isGold then
		if hasGold then return end
		hasGold = true
	else
		if hasPlain then return end
		hasPlain = true
	end
	isWarming = true
end

local function duesOf(plan: TPlan): ({ TDue }, number)
	local own = giantHandsPose.Beats(plan)
	local dues: { TDue } = {
		{ At = 0, Beat = "Crack" },
		{ At = plan.Blows[1].At - Tune.BREAKS, Beat = "Break" },
		{ At = own.Open, Beat = "Open" },
		{ At = own.Sink, Beat = "Sink" },
	}
	local seen: { [string]: boolean } = {}
	for _, blow in plan.Blows do
		-- Two hands rise on one beat.
		if seen[blow.Beat] then continue end
		seen[blow.Beat] = true
		dues[#dues + 1] = { At = blow.At, Beat = blow.Beat }
	end
	table.sort(dues, function(a, b)
		return a.At < b.At
	end)
	return dues, own.Sink
end

local function newDrawn(at: Vector3): TDrawn
	return {
		Rig = nil,
		Frames = {},
		IsOut = false,
		Hole = nil,
		Rakes = {},
		Wrist = nil,
		At = at,
		Floor = at,
		Color = STONE,
	}
end

local function handsOf(plan: TPlan): { TDrawn }
	local hands = {}
	for index, hand in plan.Hands do
		hands[index] = newDrawn(hand.At)
	end
	return hands
end

-- A shot of `shooter`'s as it is fired (everybody's). The plan is kept, not copied: the server's word is written over the own
-- shot's in place until its hand is out (stepPlan).
function giantHandsFx.Cast(shooter: Model, plan: TPlan, eye: Vector3, isOwn: boolean, isGold: boolean)
	local dues, sinkAt = duesOf(plan)
	casts[#casts + 1] = {
		Shooter = shooter,
		Eye = eye,
		Plan = plan,
		Kind = plan.Kind,
		IsOwn = isOwn,
		IsGold = isGold,
		Age = 0,
		Hands = handsOf(plan),
		Dues = dues,
		Next = 1,
		SinkAt = sinkAt,
		BreathAt = 0,
		RakeAt = 0,
		Shaken = 0,
		Colors = {},
		Turn = random:NextInteger(0, 7),
		Bitten = 0,
		BlowAt = -math.huge,
		IsNear = (Workspace.CurrentCamera.CFrame.Position - plan.Floor).Magnitude < Tune.RANGE,
	}
end

-- Each frame, `shooter`'s heart and arms.
function giantHandsFx.Held(shooter: Model, view: TView)
	if not template("Heart") then return end
	-- Drawn in Step, once its shots are where they are this frame.
	views[shooter] = view
end

function giantHandsFx.Drop(shooter: Model)
	views[shooter] = nil
	giantHandsHeld.Drop(shooter)
	giantHandsStone.Drop(shooter, true)
end

-- How the giant hand of `shooter`'s `side` burns now; nil with none out.
local function heatOf(shooter: Model, side: number): number?
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if cast.Shooter ~= shooter then continue end
		for _, hand in cast.Plan.Hands do
			if hand.Side ~= side then continue end
			if cast.Age >= cast.Plan.Gone then return nil end
			local lands = cast.Plan.Blows[#cast.Plan.Blows].At
			local late = cast.Age - lands
			return if late < 0
				then Tune.HEATS.From + (Tune.HEATS.To - Tune.HEATS.From) * (cast.Age / lands) ^ 2
				else Tune.HEATS.Cold + (Tune.HEATS.Blow - Tune.HEATS.Cold) * math.exp(-late * Tune.HEAT_COOLS)
		end
	end
	return nil
end

local holding = {} :: giantHandsStone.THolding

local function stepHolders(dt: number)
	for shooter, view in views do
		holding.IsClose, holding.IsFresh = view.IsClose, view.IsFresh
		holding.Heart, holding.Beat = view.Heart.Position, view.Beat or 1
		holding.Base, holding.Meet, holding.Ground = view.Base, view.Meet, view.Ground
		holding.RightThrow, holding.LeftThrow = view.RightThrow, view.LeftThrow
		holding.IsGold = view.IsGold
		giantHandsStone.Hold(shooter, holding, heatOf(shooter, 1), heatOf(shooter, -1), dt)
		giantHandsHeld.Held(shooter, view)
	end
	table.clear(views)
end

-- A stone of the arm locks: a flash in the gap and grit off it.
giantHandsStone.OnLock = function(_shooter: Model, stone: string, at: Vector3, isClose: boolean)
	burst(if isClose then "CatchClose" else "Catch", Tune.LOCK, at, UP, if stone == "Lower" then 1.2 else 0.9)
end

-- ================================================================ What a struck body shows

-- The shot of `attackerId`'s that has just reached a body at `chest`.
local function castOf(attackerId: number, chest: Vector3): TCast?
	if #casts == 0 then return nil end
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	if not character then return nil end
	for index = #casts, 1, -1 do
		local cast = casts[index]
		if cast.Shooter ~= character or cast.Age - cast.BlowAt > Tune.BITE_LATE then continue end
		for _, blow in cast.Plan.Blows do
			if blow.At > cast.Age then continue end
			if GiantHandsCore.InBlow(blow, chest.X, blow.Center.Y, chest.Z, 3) then return cast end
		end
	end
	return nil
end

local function struck(id: number, attackerId: number, chest: Vector3, half: number?)
	local cast = castOf(attackerId, chest)
	if not cast or not cast.IsNear then return end
	allowed = if cast.IsOwn then 1 else Tune.OTHERS
	cast.Bitten += 1
	if #cast.Colors < Tune.COLORS then
		local entity = EnemyWorldRef:Search(id)
		local data = if entity then EnemyWorld:get(entity, Components.Data) else nil
		local pieces = if data then data.Pieces else nil
		local own = if pieces then pieces.Bricks else nil
		if own then table.move(own, 1, math.min(#own, 3), #cast.Colors + 1, cast.Colors) end
	end
	local share = math.min(fxBudget.Share(), 1)
	if cast.Bitten > Tune.BITES_REST * share then return end
	local toEye = Workspace.CurrentCamera.CFrame.Position - chest
	local radius = half or 1
	burst(
		"Bite",
		if cast.Bitten > Tune.BITES * share then Tune.BITE_REST else Tune.BITE,
		chest + toEye.Unit * math.min(radius, toEye.Magnitude * 0.4),
		UP + toEye.Unit * 0.3,
		math.min(math.sqrt(radius), 1.8)
	)
end

targetHits.Damaged:Connect(function(id: number, attackerId: number, _: number, chest: Vector3, half: number?)
	struck(id, attackerId, chest, half)
end)
targetHits.Killed:Connect(function(id: number, killerId: number, _: number, _: boolean, chest: Vector3, half: number?)
	struck(id, killerId, chest, half)
end)

-- ================================================================ A frame

-- Written in steps of a half: each is one for every part of it.
local function burn(rig: TRig, dt: number, isSinking: boolean)
	rig.Flare = math.max(rig.Flare - Tune.FLARE_COOLS * dt, 0)
	local glow = math.round(((if isSinking then Tune.GLOW_SINKS else Tune.GLOW) + rig.Flare) * 5) / 5
	if glow == rig.Glow then return end
	rig.Glow = glow
	for _, piece in rig.Pieces do
		if piece.Paint then piece.Paint.EmissiveStrength = glow end
	end
end

local function layRig(rig: TRig, at: { [string]: CFrame }, eye: Vector3)
	local size = rig.Size
	for _, piece in rig.Pieces do
		local frame = at[piece.Name]
		if not frame then continue end
		local offset = piece.Offset
		local own = frame * CFrame.new(offset.Position * size) * offset.Rotation
		move(piece.Part, own)
		local off, half = own:PointToObjectSpace(eye), piece.Half
		local isInside = math.abs(off.X) < half.X and math.abs(off.Y) < half.Y and math.abs(off.Z) < half.Z
		local unseen = if isInside then 1 else 0
		if unseen == piece.Unseen then continue end
		piece.Unseen = unseen
		piece.Part.LocalTransparencyModifier = unseen
	end
end

-- A Clap's wrist going through the floor to the middle: the floor pushed aside before it, a furrow behind.
local function plough(cast: TCast, index: number, drawn: TDrawn)
	local size = cast.Plan.Hands[index].Size
	local cuff = drawn.Frames.Cuff.Position
	local now = Vector3.new(cuff.X, drawn.Floor.Y, cuff.Z)
	local last = drawn.Wrist or drawn.Floor
	local off = now - last
	local gone = off.Magnitude
	if gone < 1 then return end
	if not drawn.Wrist then shutHole(drawn) end
	drawn.Wrist = now
	local way = off / gone
	local across = Vector3.new(-way.Z, 0, way.X)
	local half = Tune.PLOUGH_HALF * size
	for step = 1, math.ceil(gone / 2) do
		local at = last + way * math.min(step * 2, gone)
		for side = -1, 1, 2 do
			for row = 0, 1 do
				giantHandsFloor.Lift(
					at + across * side * (half + row * 2),
					row * 0.02,
					Tune.PLOUGH_HIGH * (1 - row * 0.45) * random:NextNumber(0.7, 1.2),
					(across * side + way * 0.5).Unit,
					0.6,
					0.7,
					0.1,
					false
				)
			end
		end
	end
	local furrow = drawn.Rakes.Wrist
	if not furrow then
		local _, normal = giantHandsFloor.Under(drawn.Floor)
		local made = giantHandsFloor.Mark("Rake", drawn.Floor, normal, way, 1, half * 2.6, 0, 0, math.huge)
		if not made then return end
		furrow = made
		drawn.Rakes.Wrist = made
	end
	giantHandsFloor.Run(furrow, now)
end

-- A slammed hand dragged home: each claw's furrow from where it lay.
local function rake(cast: TCast, drawn: TDrawn)
	local plan, hand = cast.Plan, cast.Plan.Hands[1]
	local isThrowing = cast.Age >= cast.RakeAt
	if isThrowing then
		cast.RakeAt = cast.Age + Tune.RAKE_EVERY
		cast.Turn += 1
	end
	for index, claw in CLAWS do
		local tip = pointOf(drawn, claw[1], claw[2])
		-- Up in the air it cuts nothing, and at the hole there is no floor.
		if not tip or tip.Y > drawn.Floor.Y + 1.2 * hand.Size then continue end
		local on = Vector3.new(tip.X, drawn.Floor.Y, tip.Z)
		if (on - drawn.Floor):Dot(plan.Way) < Tune.HOLE * hand.Size * 0.8 then continue end
		local own = drawn.Rakes[claw[1]]
		if not own then
			local _, normal = giantHandsFloor.Under(on)
			own = giantHandsFloor.Mark("Rake", on, normal, -plan.Way, 1, Tune.RAKE_WIDE * hand.Size, 0, 0, math.huge)
			if not own then continue end
			drawn.Rakes[claw[1]] = own
		end
		giantHandsFloor.Run(own, on)
		if isThrowing and (index + cast.Turn) % 2 == 0 then
			burst("Sink", Tune.RAKE, on + UP * 0.5, UP - plan.Way * 0.7, 0.8 * hand.Size ^ 0.5, drawn.Color)
		end
	end
end

local function letGo(drawn: TDrawn)
	drawn.IsOut = false
	if drawn.Rig then park(drawn.Rig) end
	drawn.Rig = nil
	shutHole(drawn)
	for _, mark in drawn.Rakes do
		giantHandsFloor.End(mark, Tune.RAKE_LIVES)
	end
	table.clear(drawn.Rakes)
end

-- What goes on between its beats.
local function stepBetween(cast: TCast)
	local plan, age = cast.Plan, cast.Age
	local isClap, isUp = plan.Kind == "Clap", age > plan.Blows[1].At
	local isBreathing = age >= cast.BreathAt
	if isBreathing then cast.BreathAt = age + Tune.BREATH_EVERY / math.clamp(fxBudget.Share(), 0.4, 1) end
	for index, hand in plan.Hands do
		local drawn = cast.Hands[index]
		if not drawn.IsOut then continue end
		if isBreathing then
			local at = (if isClap then drawn.Wrist else nil) or drawn.Floor
			local palm = drawn.Frames.Palm
			if palm and not isClap and Lighting.Brightness < Tune.DARK then
				local back = palm.Position + plan.Way * 2 * hand.Size
				burst("Halo", Tune.HALO, back, UP, hand.Size)
			end
			if isUp then
				burst(
					"Breath",
					Tune.BREATH,
					at + anyWay() * Tune.HOLE * 0.8 * hand.Size + UP * 0.3,
					UP,
					hand.Size ^ 0.5
				)
			end
		end
		-- Once they have met the way there is done, and cools.
		if isClap and isUp and age < plan.Blows[#plan.Blows].At then
			plough(cast, index, drawn)
		elseif plan.Kind == "Slam" and age >= cast.SinkAt then
			rake(cast, drawn)
		end
	end
	if plan.Kind ~= "Grab" or not cast.Hands[1].IsOut then return end
	local due = Tune.SHAKES[cast.Shaken + 1]
	if not due or age < plan.Blows[#plan.Blows].At + due then return end
	cast.Shaken += 1
	squeeze(cast, Tune.SQUEEZE_AGAIN, 0.9)
end

-- Before its hand is out the server may have it elsewhere, rarely another kind of shot: the floor splits there too.
local function stepPlan(cast: TCast)
	local plan = cast.Plan
	local isSame = #plan.Hands == #cast.Hands and plan.Kind == cast.Kind
	for index, hand in if isSame then plan.Hands else {} do
		if (hand.At - cast.Hands[index].At).Magnitude > MOVED then isSame = false end
	end
	if isSame then return end
	for _, drawn in cast.Hands do
		if drawn.Rig then park(drawn.Rig) end
	end
	cast.Kind, cast.Hands = plan.Kind, handsOf(plan)
	cast.Dues, cast.SinkAt = duesOf(plan)
	-- Its crack has been told of.
	cast.Next = 2
	crack(cast)
end

-- True once nothing of it is left to come.
local function stepCast(cast: TCast, dt: number, eye: Vector3): boolean
	cast.Age += dt
	allowed = if cast.IsOwn then 1 else Tune.OTHERS
	local plan, age = cast.Plan, cast.Age
	if cast.Next == 2 and age < plan.Blows[1].At then stepPlan(cast) end
	-- The hands first: what a beat throws comes off them where they are now.
	for index, hand in plan.Hands do
		local drawn = cast.Hands[index]
		if giantHandsPose.IsOut(plan, age) then
			if not drawn.IsOut then
				drawn.IsOut = true
				drawn.Rig = takeRig(hand.Side, hand.Size, cast.IsGold, drawn)
			end
			giantHandsPose.Write(plan, index, age, drawn.Frames)
			local rig = drawn.Rig
			if rig then
				burn(rig, dt, age >= cast.SinkAt)
				layRig(rig, drawn.Frames, eye)
			end
			if drawn.Hole and age >= plan.Gone - Tune.SHUTS then shutHole(drawn) end
		elseif drawn.IsOut then
			letGo(drawn)
		end
	end
	while cast.Next <= #cast.Dues and age >= cast.Dues[cast.Next].At do
		local due = cast.Dues[cast.Next]
		cast.Next += 1
		play(cast, due.Beat)
	end
	if cast.IsNear then stepBetween(cast) end
	return age >= plan.Gone and cast.Next > #cast.Dues
end

-- A hand of a look somebody has, while fewer than READY of it stand by; false with no more to build.
local function warmRig(isGold: boolean): boolean
	local count = countRigs(isGold)
	if count >= Tune.READY then return false end
	-- With no model in this place yet, asked again next frame.
	newRig(if count % 2 == 0 then 1 else -1, isGold)
	return true
end

local function stepWarm()
	if not template("Rise") then return end
	if hasPlain and warmRig(false) then return end
	if hasGold and warmRig(true) then return end
	if not giantHandsFloor.Warm(2) then return end
	if not thrownPieces.Warm(bricks, brickParts) then return end
	isWarming = false
end

-- Nobody holds one and nothing of one is left: most frames of most matches.
local function isStill(): boolean
	if isWarming or #casts > 0 or next(views) or #bricks.Pieces > 0 then return false end
	if light and light.Enabled then return false end
	return giantHandsFloor.IsStill() and giantHandsStone.IsStill()
end

-- Once a frame after every holder's Held: `dt` of the match's time, which runs at `timeScale`.
function giantHandsFx.Step(dt: number, timeScale: number)
	clock += dt
	kitLayers.SetTimeScale(kit, timeScale)
	if isStill() then return end

	if isWarming then stepWarm() end
	local world = worldParams()
	giantHandsFloor.SetParams(world)
	bricks.FloorParams = world
	local eye = Workspace.CurrentCamera.CFrame.Position
	for index = #casts, 1, -1 do
		if not stepCast(casts[index], dt, eye) then continue end
		for _, drawn in casts[index].Hands do
			if drawn.IsOut then letGo(drawn) end
		end
		table.remove(casts, index)
	end
	stepHolders(dt)
	if laid > 0 then
		for index = #parts, laid + 1, -1 do
			parts[index], frames[index] = nil :: any, nil :: any
		end
		Workspace:BulkMoveTo(parts, frames, Enum.BulkMoveMode.FireCFrameChanged)
		laid = 0
	end
	lightHand()
	local lamp = light
	if lamp and lamp.Enabled then
		local left = 1 - (clock - litAt) / litSeconds
		lamp.Enabled = left > 0
		if left > 0 then lamp.Brightness = litPeak * left * left end
	end
	giantHandsFloor.Step(dt)
	giantHandsHeld.Step(dt)
	giantHandsStone.Step(dt)
	thrownPieces.Step(bricks, timeScale)
	kitLayers.EndFrame(kit)
end

return giantHandsFx
