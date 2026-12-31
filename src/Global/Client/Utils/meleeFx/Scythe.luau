-- The Scythe as it is seen, in light of one colour: spectral green. A sweep throws one great blade of light, white where it
-- leaves the edge, that flies on out over the crowd as its rule cuts (MeleeRules/Scythe), thinning and cooling to the dark of
-- its hue. Out of every body it kills comes a soul, a glowing studded heart with a soft trail, that stands over it a moment
-- and is drawn into the blade, where a cell lights. Full, the blade smoulders; and the Harvest is a giant of the scythe
-- itself in clear light, swept once round its holder, with every soul let go of together.
-- What each is copied from: NOTES.md, "Copied from".
-- Templates: ReplicatedStorage.Effects.ScytheFx (make_kit.py); one the place lacks is skipped.
-- No --!native: engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local ScytheRule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.Scythe)
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxBudget = require(script.Parent.Parent.fxBudget)
local fxLater = require(script.Parent.Parent.fxLater)
local heldFx = require(script.Parent.Parent.heldFx)
local kitLayers = require(script.Parent.Parent.kitLayers)

local scytheFx = {}

local emit, roll = burstLayers.Emit, burstLayers.Roll
local R = NumberRange.new

local KIT = "ScytheFx"
local UP = Vector3.yAxis
local CELLS = ScytheRule.Tune.CELLS
local HARVEST = ScytheRule.Tune.SWEEPS.Harvest

local Tune = table.freeze({
	CUT = { Line = R(1), Steel = R(2), Green = R(1, 2) },
	-- The bodies of a blow past the first FULL_CUTS (the nearest are cut first) take only the bar.
	CUT_REST = { Line = R(1) },
	FULL_CUTS = 8,
	REAP = { Drawn = R(1), Left = R(2, 3) },
	REAP_REST = { Left = R(1) },
	WHIFF = { Bars = R(3), Darks = R(2), Green = R(2, 3), Steel = R(2, 3) },
	-- The Harvest's blow (the rocket's glow layers).
	BURST = { Afterglow = R(1), Rays = R(10, 13), Streaks = R(14, 18), Glints = R(8, 10) },
	SHRED = { Dark = R(1, 2), Green = R(0, 1) },
	CHAFF = { Bits = R(3, 4) },
	SIP = { Core = R(1), Drops = R(2) },
	LIT = { Core = R(1), Drops = R(6, 8), Darks = R(3) },
	FULL = { Drops = R(12, 15), Darks = R(5, 6) },
	-- Off the Harvest's blade as it goes by, WAKES times round.
	WAKE = { Green = R(5, 6), Steel = R(2, 3) },
	WAKES = 10,
	-- First person's bursts near the eye are this much of their size, and a body's this much.
	CLOSE = 0.5,
	CLOSE_CUT = 0.35,
	-- And one on the blade itself, two studs from the eye (kitLayers grows a sprite by the root of this).
	CLOSE_BLADE = 0.12,

	-- A crescent, as the Double Axe's slash (axeFx): Beams end to end across its arc, a blade of light that STANDS in the air at
	-- chest and neck height, thrown FROM studs out as the edge passes each point and flying out as its rule cuts; BAND wide
	-- in the middle when thrown (TILT degrees up off flat, so three quarters of that is seen from behind it), nothing LIFE
	-- later, its ends drawn to points. A span is LAYERS on one line: a white core in light that falls away on both sides.
	-- Its middle flies MIDDLE up and CLIMBS as it goes out, over the heads of the rows behind; a sweep's is banked, the end
	-- it goes to BANK studs higher than the one it comes from.
	SPANS = 8,
	HARVEST_SPANS = 12,
	FROM = 7.5,
	HARVEST_FROM = 15,
	-- In first person both set off before the first row, not behind it, and go out through the crowd.
	CLOSE_FROM = 3.2,
	-- Seconds in which it gets from there to where the rule's edge is.
	CATCHES = 0.03,
	CLOSE_CATCHES = 0.1,
	BAND = 4,
	HARVEST_BAND = 4.6,
	TILT = 50,
	MIDDLE = 3.1,
	HARVEST_MIDDLE = 3.6,
	CLIMBS = 1.6,
	BANK = 1.1,
	-- First person's leaves this far under the eye, before the first row, this much of its width, and rises to its own place
	-- as it goes out.
	CLOSE_UNDER = 0.95,
	CLOSE_OPENS = 0.22,
	LIFE = 0.44,
	HARVEST_LIFE = 0.55,
	-- It opens out of a point in this long: its newest end is the edge itself, never a sawn-off band.
	OPENS = 0.05,
	-- It tears where it is this far through its life, and mows the floor's colour up at CHAFFS places as it goes by.
	SHRED_AT = 0.5,
	CHAFFS = 4,
	CHAFF_OUT = 10,

	-- A soul: SOULS out at once at most. Pulled RISE studs up out of the body over RISE_SECONDS, it stands HANG more, then
	-- is drawn into the blade in STREAM seconds and STREAM_STUD more a stud, bending ASIDE of its way.
	SOULS = 20,
	-- Of those, a plain sweep's at most.
	SWEEP_SOULS = 12,
	RISE = 4.4,
	RISE_SECONDS = 0.16,
	HANG = 0.12,
	STREAM = 0.2,
	STREAM_STUD = 0.006,
	ASIDE = 0.22,
	-- What one sheds a second.
	SHED = 26,
	-- The Harvest's stand higher, all of them, until RELEASE seconds after the press.
	HARVEST_RISE = 5.6,
	RELEASE = 0.78,
	RELEASE_APART = 0.014,

	-- A cell lights this long after it is told of (scytheMotion's LIGHTS_AFTER), the blade is full FULL_AFTER later.
	LIGHTS_AFTER = 0.27,
	FULL_AFTER = 0.06,
	SMOULDER_RATES = { Flame = 20, Smoke = 8 },

	-- The giant, twice in a Harvest. First as the full blade is hoisted: it grows out of the real one, TOWER_SIZE times it,
	-- bent TOWER_BOW degrees ahead over the crowd (from TOWER_BORN, full by TOWER_GROWN, gone by TOWER_GONE, seconds after
	-- the press). Then the sweep: held by its butt over the feet, GHOST_UP up, SWEEP_SIZE times the scythe, it is there as the
	-- edge sets off, its blade on the edge (the shaft GHOST_LEAD degrees behind), all the way round, and carries on
	-- GHOST_PAST degrees more, slowing and going out by GHOST_GONE.
	GHOST_UP = 2.8,
	TOWER_BORN = 0.03,
	TOWER_GROWN = 0.15,
	TOWER_FADES = 0.2,
	TOWER_GONE = 0.27,
	TOWER_CLEAR = 0.35,
	TOWER_SIZE = 1.9,
	TOWER_BOW = 60,
	-- Held this much nearer its butt than the real one (studs of the scythe's own), or it goes down through its holder.
	TOWER_GRIP = 3.1,
	SWEEP_SIZE = 2.8,
	GHOST_LEAD = 26,
	GHOST_PAST = 160,
	GHOST_GONE = 0.87,
	GHOST_CLEAR = 0.3,
	-- Its blade leans up off flat, so its face is seen from the holder's side of it; the shaft's own pitch.
	GHOST_LEAN = 24,
	GHOST_PITCH = 5,
	-- First person's is a picture: where the real scythe was CLOSE_LATE frames ago, CLOSE_SIZE of it on the screen; far off
	-- behind the crowd as it towers, before the first row as it sweeps (times the real one's distance).
	CLOSE_LATE = 3,
	CLOSE_SIZE = 1.85,
	CLOSE_TOWER_SIZE = 1.9,
	CLOSE_FAR = 6,
	CLOSE_NEAR = 0.66,
	CLOSE_CLEAR = 0.45,

	LIGHT = 0.22,
	LIGHT_SECONDS = 0.45,
})

-- How a point of the crescent looks as it ages, by share of its life (axeFx's slashLook in the spirits' green): white only
-- where it was just thrown, green through its middle, ending in the hue's dark while it is still solid.
local LOOKS = table.freeze({
	{ At = 0, Color = Color3.fromRGB(214, 255, 232), Clear = 0 },
	{ At = 0.09, Color = Color3.fromRGB(128, 255, 190), Clear = 0.04 },
	{ At = 0.18, Color = Color3.fromRGB(48, 226, 146), Clear = 0.08 },
	{ At = 0.32, Color = Color3.fromRGB(18, 184, 120), Clear = 0.12 },
	{ At = 0.5, Color = Color3.fromRGB(8, 134, 98), Clear = 0.2 },
	{ At = 0.68, Color = Color3.fromRGB(6, 90, 78), Clear = 0.34 },
	{ At = 0.85, Color = Color3.fromRGB(6, 58, 60), Clear = 0.6 },
})
-- What each row makes of them: how far its colour is toward white, and its own clearness over theirs.
local function pairsOf(pale: number, clear: number): { { Color: ColorSequence, Clear: NumberSequence } }
	local list = {}
	local function through(own: number): number
		return 1 - (1 - own) * (1 - clear)
	end
	for a, from in LOOKS do
		for b, to in LOOKS do
			list[(a - 1) * #LOOKS + b] = {
				Color = ColorSequence.new(
					from.Color:Lerp(Color3.new(1, 1, 1), pale),
					to.Color:Lerp(Color3.new(1, 1, 1), pale)
				),
				Clear = NumberSequence.new(through(from.Clear), through(to.Clear)),
			}
		end
	end
	return list
end
-- From the core out: the kit's Beam, its share of the crescent's width, and its looks.
local LAYERS = table.freeze({
	{ Name = "SlashEdge", Wide = 0.2, Looks = pairsOf(0.6, 0) },
	{ Name = "Slash", Wide = 0.36, Looks = pairsOf(0.1, 0.2) },
	{ Name = "SlashGlow", Wide = 0.56, Looks = pairsOf(0, 0.56) },
	{ Name = "SlashGlow", Wide = 0.8, Looks = pairsOf(0, 0.74) },
	{ Name = "SlashGlow", Wide = 1.08, Looks = pairsOf(0, 0.86) },
})

local kit = kitLayers.New({})
-- A sweep throws all round its holder: a copy moved from a burst in view to one behind them would leave the first hanging.
kitLayers.KeepApart(kit)
local random = Random.new()
-- The floor colour each copy of `Chaff` was last tinted.
local tinted: { [ParticleEmitter]: Color3 } = {}

type TPoint = { At: Vector3, Out: Vector3, Along: Vector3, BornAt: number, IsShred: boolean }
type TCrescent = {
	Ends: { Attachment },
	-- Each span's Beams, LAYERS of them, from the core out.
	Spans: { { Beam } },
	Points: { TPoint },
	Live: TPoint,
	-- Which pair of LOOKS each span was last painted.
	Looks: { number },
	Kind: string,
	StartAt: number,
	Laid: number,
	Chaffed: number,
	Woken: number,
	IsOut: boolean,
}
type TSoul = {
	-- A small unseen box the frame flies: its cube, the heart in it and their halo ride it, its pixels are left hanging, its trail follows.
	Box: BasePart,
	Cube: ParticleEmitter?,
	Heart: ParticleEmitter?,
	Halo: ParticleEmitter?,
	Shed: ParticleEmitter?,
	Trail: Trail?,
	IsOut: boolean,
	From: Vector3,
	Rise: number,
	Aside: Vector3,
	BornAt: number,
	StreamAt: number,
	Seconds: number,
}
type TGhostPiece = { Part: BasePart, Offset: CFrame?, Size: Vector3, Name: string }
type TGhost = {
	-- The body first, then the six cells.
	Pieces: { TGhostPiece },
	Clear: number,
	Grown: number,
	IsOut: boolean,
	-- When the Harvest it belongs to was pressed (it outlives the swing).
	StartAt: number,
	-- First person's: where the real one was in the view, the last few frames.
	Seen: { CFrame },
}
export type TFx = {
	On: any,
	Clock: number,
	Crescents: { TCrescent },
	Ring: TCrescent?,
	Turn: number,
	Souls: { TSoul },
	Ghost: TGhost?,
	Smoulders: { { [string]: ParticleEmitter } },
	IsSmouldering: boolean,
	Flash: PointLight?,
	FlashAt: number,
	Calls: fxLater.TCalls,
	Cells: number,
	Kind: string,
	PressedAt: number,
	HasReaped: boolean,
	Feet: Vector3,
	Way: Vector3,
}

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	kit.Templates = if effects then effects:FindFirstChild(KIT) else nil
	return kit.Templates
end

local function place(name: string, at: Vector3, way: Vector3, size: number?): kitLayers.TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, way)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, way: Vector3, size: number?)
	local layers = place(name, at, way, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

-- The flat way `bearing` degrees to the left of `way`.
local function turned(way: Vector3, bearing: number): Vector3
	local c, s = math.cos(math.rad(bearing)), math.sin(math.rad(bearing))
	return Vector3.new(way.X * c + way.Z * s, 0, way.Z * c - way.X * s)
end

-- ================================================================ Built once a holder

local function newCrescent(folder: Instance, spans: number): TCrescent?
	local ends, list = {}, {}
	for index = 1, spans + 1 do
		local attachment = Instance.new("Attachment")
		attachment.Name = "ScytheCrescent"
		attachment.Parent = Workspace.Terrain
		ends[index] = attachment
	end
	for index = 1, spans do
		local beams = {}
		for layer, own in LAYERS do
			local source = folder:FindFirstChild(own.Name)
			if not source or not source:IsA("Beam") then return nil end
			local beam = source:Clone()
			beam.Attachment0, beam.Attachment1 = ends[index], ends[index + 1]
			beam.Parent = Workspace.Terrain
			beams[layer] = beam
		end
		list[index] = beams
	end
	local points = {}
	for index = 1, spans + 1 do
		points[index] = { At = Vector3.zero, Out = Vector3.zero, Along = Vector3.zero, BornAt = 0, IsShred = false }
	end
	return {
		Ends = ends,
		Spans = list,
		Points = points,
		Live = { At = Vector3.zero, Out = Vector3.zero, Along = Vector3.zero, BornAt = 0, IsShred = true },
		Looks = table.create(spans, 0),
		Kind = "Left",
		StartAt = 0,
		Laid = 0,
		Chaffed = 0,
		Woken = 0,
		IsOut = false,
	}
end

-- What nothing touches, waiting far under the map.
local PARK = CFrame.new(0, -400, 0)
local function unseen(part: BasePart)
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	part.CFrame = PARK
end

local function newSoul(source: Instance, ribbon: Instance?, thick: number): TSoul
	local box = Instance.new("Part")
	box.Name = "ScytheSoul"
	-- As small as a part goes: a particle is born anywhere inside it, and the heart must lie in the middle of its cube.
	box.Size = Vector3.one * 0.05
	box.Transparency = 1
	unseen(box)
	local own: { [string]: ParticleEmitter } = {}
	for _, child in source:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local copy = child:Clone()
		copy.Parent = box
		heldFx.Add(copy)
		own[copy.Name] = copy
	end
	local trail: Trail? = nil
	if ribbon and ribbon:IsA("Trail") then
		local wide = Vector3.yAxis * thick
		local over, under = Instance.new("Attachment"), Instance.new("Attachment")
		over.Position, under.Position = wide, -wide
		over.Parent, under.Parent = box, box
		local copy = ribbon:Clone()
		copy.Attachment0, copy.Attachment1, copy.Enabled = over, under, false
		copy.Parent = box
		trail = copy
	end
	box.Parent = Workspace.Terrain
	return {
		Box = box,
		Cube = own.Cube,
		Heart = own.Heart,
		Halo = own.Halo,
		Shed = own.Shed,
		Trail = trail,
		IsOut = false,
		From = Vector3.zero,
		Rise = 0,
		Aside = Vector3.zero,
		BornAt = 0,
		StreamAt = 0,
		Seconds = 1,
	}
end

-- The giant: the scythe's own meshes turned to light (the Ghost Axe's way): its body a clear plane of the spirits' green, its
-- six cells a shade deeper in it.
local GHOST_BODY, GHOST_CELL = Color3.fromRGB(64, 240, 160), Color3.fromRGB(44, 214, 138)
local function newGhost(on: any): TGhost?
	local pieces = {}
	local function add(name: string, color: Color3, material: Enum.Material)
		local source = on.Piece(name)
		if not source or not source:IsA("MeshPart") then return end
		local part = source:Clone()
		part:ClearAllChildren()
		part.Name = "ScytheGhost"
		part.TextureID = ""
		part.Material, part.Color, part.Transparency = material, color, 1
		unseen(part)
		part.Parent = Workspace.Terrain
		pieces[#pieces + 1] = { Part = part, Offset = nil, Size = source.Size / on.Scale, Name = name }
	end
	-- Neon has no planes: the body takes the light on its own faces.
	add("Body", GHOST_BODY, Enum.Material.SmoothPlastic)
	if #pieces == 0 then return nil end
	for index = 1, CELLS do
		add(`Charge{index}`, GHOST_CELL, Enum.Material.Neon)
	end
	return { Pieces = pieces, Clear = 1, Grown = 0, IsOut = false, StartAt = -math.huge, Seen = {} }
end

-- The full blade's fire: along the cells, on the scythe itself.
local SMOULDER_ON = { "Charge1", "Charge3", "Charge5" }

function scytheFx.New(on: any): TFx
	local self: TFx = {
		On = on,
		Clock = 0,
		Crescents = {},
		Ring = nil,
		Turn = 0,
		Souls = {},
		Ghost = nil,
		Smoulders = {},
		IsSmouldering = false,
		Flash = nil,
		FlashAt = -math.huge,
		Calls = {},
		Cells = 0,
		Kind = "Left",
		PressedAt = -math.huge,
		HasReaped = false,
		Feet = Vector3.zero,
		Way = -Vector3.zAxis,
	}
	local folder = templates()
	if not folder then return self end
	-- One is still out as the next is thrown.
	for index = 1, 2 do
		self.Crescents[index] = newCrescent(folder, Tune.SPANS) :: TCrescent
	end
	self.Ring = newCrescent(folder, Tune.HARVEST_SPANS)
	local soul = folder:FindFirstChild(if on.IsClose then "SoulClose" else "Soul")
	if soul then
		for index = 1, Tune.SOULS do
			self.Souls[index] = newSoul(soul, folder:FindFirstChild("SoulTrail"), if on.IsClose then 0.07 else 0.16)
		end
	end
	self.Ghost = newGhost(on)
	local fire = folder:FindFirstChild(if on.IsClose then "SmoulderClose" else "Smoulder")
	for _, name in SMOULDER_ON do
		local piece = on.Piece(name)
		if not fire or not piece then continue end
		local copy = fire:Clone()
		local emitters = {}
		for _, child in copy:GetChildren() do
			if child:IsA("ParticleEmitter") then
				emitters[child.Name] = child
				heldFx.Add(child)
			end
		end
		copy.Parent = piece
		self.Smoulders[#self.Smoulders + 1] = emitters
	end
	local flash = folder:FindFirstChild("Flash")
	if flash then
		local copy = flash:Clone()
		copy.Parent = Workspace.Terrain
		self.Flash = copy:FindFirstChildOfClass("PointLight")
	end
	return self
end

local function dropCrescent(crescent: TCrescent?)
	if not crescent then return end
	for _, beams in crescent.Spans do
		for _, beam in beams do
			beam:Destroy()
		end
	end
	for _, attachment in crescent.Ends do
		attachment:Destroy()
	end
end

function scytheFx.Destroy(self: TFx)
	for _, crescent in self.Crescents do
		dropCrescent(crescent)
	end
	dropCrescent(self.Ring)
	for _, soul in self.Souls do
		soul.Box:Destroy()
	end
	local ghost: TGhost? = self.Ghost
	if ghost then
		for _, piece in ghost.Pieces do
			piece.Part:Destroy()
		end
	end
	for _, emitters in self.Smoulders do
		for _, emitter in emitters do
			emitter:Destroy()
		end
	end
	local flash = self.Flash
	if flash and flash.Parent then flash.Parent:Destroy() end
	table.clear(self.Calls)
end

-- ================================================================ What it is told

local function show(beams: { Beam }, isShown: boolean)
	if beams[1].Enabled == isShown then return end
	for _, beam in beams do
		beam.Enabled = isShown
	end
end

local function hide(crescent: TCrescent)
	crescent.IsOut = false
	for _, beams in crescent.Spans do
		show(beams, false)
	end
end

function scytheFx.Swing(self: TFx, swing: { Kind: string, Feet: Vector3, Way: Vector3 })
	self.Kind, self.PressedAt, self.HasReaped = swing.Kind, self.Clock, false
	local crescent
	if swing.Kind == "Harvest" then
		crescent = self.Ring
		if self.Ghost then self.Ghost.StartAt = self.Clock end
	else
		self.Turn = self.Turn % math.max(#self.Crescents, 1) + 1
		crescent = self.Crescents[self.Turn]
	end
	if not crescent then return end
	if crescent.IsOut then hide(crescent) end
	crescent.Kind, crescent.StartAt, crescent.Laid = swing.Kind, self.Clock, 0
	crescent.Chaffed, crescent.Woken = 0, 0
	crescent.IsOut = true
end

function scytheFx.Blow(self: TFx, blow: { Kind: string, Feet: Vector3, Way: Vector3 })
	local isClose = self.On.IsClose
	local side = turned(blow.Way, 90 * ScytheRule.Side(blow.Kind))
	local at = blow.Feet + UP * Tune.MIDDLE
	if blow.Kind ~= "Harvest" then
		burst("Whiff", Tune.WHIFF, at + blow.Way * 7.5, side + blow.Way * 0.25, if isClose then Tune.CLOSE else 1)
		return
	end
	burst("Whiff", Tune.WHIFF, at + blow.Way * 14, side, if isClose then 1 else 1.5)
	burst("Burst", Tune.BURST, at + blow.Way * 9, UP, if isClose then Tune.CLOSE_CUT else 1)
	self.FlashAt = self.Clock
	local flash = self.Flash
	if flash and flash.Parent then
		(flash.Parent :: Attachment).CFrame = CFrame.new(blow.Feet + UP * 6 + blow.Way * 3)
		flash.Enabled = true
	end
end

local function free(self: TFx, most: number): TSoul?
	for index, soul in self.Souls do
		if index > most then break end
		if not soul.IsOut then return soul end
	end
	return nil
end

function scytheFx.Bite(self: TFx, bite: any)
	local isClose = self.On.IsClose
	local out = (bite.Feet - bite.From) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 0.05 then out.Unit else self.Way
	local along = turned(out, 90 * ScytheRule.Side(bite.Kind))
	local isFull = bite.Index <= Tune.FULL_CUTS
	-- A body reaped is bitten twice at once: the second is no cut.
	if bite.Share >= 0.99 then
		burst(
			"Cut",
			if isFull then Tune.CUT else Tune.CUT_REST,
			bite.At - out * 0.7 * bite.Radius,
			along + UP * (if bite.Kind == "Right" then 0.14 else -0.14),
			(if isClose then Tune.CLOSE_CUT else 1) * math.min(bite.Radius, 2.5)
		)
	end
	if not bite.IsKill then return end
	if not self.HasReaped then
		self.HasReaped = true
		self.On.Sound("Reap", bite.At)
	end
	burst("Reap", if isFull then Tune.REAP else Tune.REAP_REST, bite.At, UP, if isClose then Tune.CLOSE_CUT else 1)
	local isHarvest = bite.Kind == "Harvest"
	local soul = free(self, if isHarvest then Tune.SOULS else Tune.SWEEP_SOULS)
	if not soul or not fxBudget.IsDrawn(bite.At) then return end
	local now = self.Clock
	soul.IsOut, soul.From, soul.BornAt = true, bite.At, now
	soul.Rise = (if isHarvest then Tune.HARVEST_RISE else Tune.RISE) * random:NextNumber(0.85, 1.2)
	soul.Aside = (along * random:NextNumber(-1, 1) + UP * random:NextNumber(0.1, 0.6)) * Tune.ASIDE
	soul.StreamAt = now + Tune.RISE_SECONDS + Tune.HANG * random:NextNumber(0.7, 1.3)
	if isHarvest then
		soul.StreamAt = math.max(soul.StreamAt, self.PressedAt + Tune.RELEASE + bite.Index % 12 * Tune.RELEASE_APART)
	end
	soul.Seconds = Tune.STREAM + Tune.STREAM_STUD * (bite.Feet - bite.From).Magnitude
	-- Its heart and halo live just as long as it does.
	local long = NumberRange.new(soul.StreamAt - now + soul.Seconds)
	soul.Box.CFrame = CFrame.new(bite.At)
	for _, emitter in { soul.Cube, soul.Heart, soul.Halo } do
		emitter:Clear()
		emitter.Lifetime = long
		fxBudget.Throw(emitter, 1)
	end
	local trail = soul.Trail
	if trail then
		trail:Clear()
		trail.Enabled = true
	end
	local shed = soul.Shed
	if shed then
		shed.Rate = Tune.SHED * fxBudget.Share()
		shed.Enabled = true
	end
end

local function smoulder(self: TFx, isOn: boolean)
	if self.IsSmouldering == isOn then return end
	self.IsSmouldering = isOn
	local share = fxBudget.Share()
	for _, emitters in self.Smoulders do
		for name, emitter in emitters do
			emitter.Rate = (Tune.SMOULDER_RATES[name] or 0) * share
			emitter.Enabled = isOn
		end
	end
end

-- Code 1: how many cells are lit.
function scytheFx.Told(self: TFx, _code: number, cells: number)
	local was = self.Cells
	self.Cells = cells
	if cells < CELLS then smoulder(self, false) end
	if cells <= was then return end
	local now = self.Clock
	fxLater.Add(self.Calls, now + Tune.LIGHTS_AFTER, function()
		local piece = self.On.Piece(`Charge{cells}`)
		if not piece or self.Cells < cells then return end
		-- Its takes are the steps, heavier each time.
		self.On.Sound("Cell", piece.Position, cells)
		burst("Lit", Tune.LIT, piece.Position, piece.CFrame.LookVector, if self.On.IsClose then Tune.CLOSE_BLADE else 1)
	end)
	if cells < CELLS then return end
	fxLater.Add(self.Calls, now + Tune.LIGHTS_AFTER + Tune.FULL_AFTER, function()
		local piece = self.On.Piece("Charge3")
		if not piece or self.Cells < CELLS then return end
		self.On.Sound("Full", piece.Position)
		burst("Full", Tune.FULL, piece.Position, UP, if self.On.IsClose then Tune.CLOSE_BLADE else 1)
		smoulder(self, true)
	end)
end

-- ================================================================ A frame

local function stepCrescent(self: TFx, crescent: TCrescent)
	local kind, points = crescent.Kind, crescent.Points
	local isHarvest = kind == "Harvest"
	local spans = #crescent.Spans
	local t = self.Clock - crescent.StartAt
	local isClose = self.On.IsClose
	local blade, reach = ScytheRule.ReachOf(self.On.Gun, kind)
	local side = ScytheRule.Side(kind)
	local half = ScytheRule.Tune.SWEEPS[kind].Half
	local from = if isClose then Tune.CLOSE_FROM elseif isHarvest then Tune.HARVEST_FROM else Tune.FROM
	local catches = if isClose then Tune.CLOSE_CATCHES else Tune.CATCHES
	local life = if isHarvest then Tune.HARVEST_LIFE else Tune.LIFE
	local most = if isHarvest then Tune.HARVEST_BAND else Tune.BAND
	local middle = if isHarvest then Tune.HARVEST_MIDDLE else Tune.MIDDLE
	local bank = if isHarvest then 0 else Tune.BANK
	local tilt = math.rad(Tune.TILT)
	local rise, run = math.sin(tilt), math.cos(tilt)

	-- Each point is thrown from where its holder stands and faces as the edge passes it.
	while crescent.Laid <= spans do
		local bearing = (-half + 2 * half * crescent.Laid / spans) * side
		local at = ScytheRule.SweepAt(kind, bearing)
		if t < at then break end
		local point = points[crescent.Laid + 1]
		point.Out = turned(self.Way, bearing)
		point.Along = turned(self.Way, bearing + 90 * side)
		point.At = self.Feet
		point.BornAt = at
		point.IsShred = false
		crescent.Laid += 1
	end
	if crescent.Laid == 0 then return end

	local isAlive = crescent.Laid <= spans
	-- Its newest end runs with the edge itself, a point there, between the last place laid and the next.
	local live = crescent.Laid + 1
	local edge = (t - ScytheRule.SweepAt(kind, -half * side)) / ScytheRule.Tune.SWEEPS[kind].Seconds * spans
	local wasWide, wasLook, wasOut, wasAlong = 0, 1, 0, 0
	for index = 1, math.min(live, spans + 1) do
		local isLive = index == live
		local point = if isLive then crescent.Live else points[index]
		local along = if isLive then math.min(edge, spans) else index - 1
		if isLive then
			local bearing = (-half + 2 * half * along / spans) * side
			point.Out, point.Along = turned(self.Way, bearing), turned(self.Way, bearing + 90 * side)
			point.At, point.BornAt = self.Feet, t
		end
		local age = t - point.BornAt
		local share = math.clamp(age / life, 0, 1)
		if share < 1 then isAlive = true end
		-- Out of the blade and at once where the rule's edge is.
		local out =
			math.min(from + (blade - from + age * ScytheRule.Tune.FLIGHT) * (1 - math.exp(-(age / catches) ^ 2)), reach)
		-- Deep in the middle, drawn to a point at both ends.
		local arc = math.sin(math.pi * along / spans)
		local ends = if isHarvest then 0.6 + 0.4 * arc else math.max(arc, 0) ^ 1.25
		local wide = most * ends * (1 - share) ^ 0.7 * math.min(age / Tune.OPENS, 1)
		local look = 1
		while LOOKS[look + 1] and share >= LOOKS[look + 1].At do
			look += 1
		end
		-- Its hot edge is where the rule has got to: the ribbon lies inside it.
		local toward = point.Out * run + UP * rise
		local flown = math.clamp((out - from) / (reach - from), 0, 1)
		local up = middle + Tune.CLIMBS * flown + bank * (2 * along / spans - 1)
		if isClose then
			local under = Workspace.CurrentCamera.CFrame.Position.Y - point.At.Y - Tune.CLOSE_UNDER
			up = under + (up - under) * flown
			wide *= Tune.CLOSE_OPENS + (1 - Tune.CLOSE_OPENS) * flown
		end
		local at = point.At + point.Out * (out - run * wide / 2) + UP * up
		crescent.Ends[index].CFrame = CFrame.fromMatrix(at, point.Along, toward)
		if share >= Tune.SHRED_AT and not point.IsShred then
			point.IsShred = true
			burst("Shred", Tune.SHRED, at - toward * wide * 0.3, point.Out, if isHarvest then 1.4 else 1)
		end
		if index > 1 then
			local isShown = wasWide > 0.02 or wide > 0.02
			local beams = crescent.Spans[index - 1]
			show(beams, isShown)
			if isShown then
				local step = math.rad(2 * half / spans) * (along - wasAlong)
				local bend = 4 / 3 * math.tan(step / 4) * (wasOut + out) / 2
				local pair = (wasLook - 1) * #LOOKS + look
				local isPainted = crescent.Looks[index - 1] ~= pair
				crescent.Looks[index - 1] = pair
				for layer, own in LAYERS do
					local beam = beams[layer]
					beam.CurveSize0, beam.CurveSize1 = bend, bend
					beam.Width0, beam.Width1 = wasWide * own.Wide, wide * own.Wide
					if isPainted then
						beam.Color, beam.Transparency = own.Looks[pair].Color, own.Looks[pair].Clear
					end
				end
			end
		end
		wasWide, wasLook, wasOut, wasAlong = wide, look, out, along
	end

	-- Light and steel shed off the giant's blade, at the edge.
	while isHarvest and crescent.Woken < Tune.WAKES do
		local bearing = (-half + 2 * half * (crescent.Woken + 0.5) / Tune.WAKES) * side
		if t < ScytheRule.SweepAt(kind, bearing) then break end
		crescent.Woken += 1
		local out = turned(self.Way, bearing)
		burst("Wake", Tune.WAKE, self.Feet + out * 14 + UP * 3, turned(out, 90 * side) + UP * 0.35)
	end

	-- What it mows.
	while crescent.Chaffed < Tune.CHAFFS do
		local bearing = (-half + 2 * half * (crescent.Chaffed + 0.5) / Tune.CHAFFS) * side
		if t < ScytheRule.SweepAt(kind, bearing) + 0.03 then break end
		crescent.Chaffed += 1
		local spot, color = self.On.FloorUnder(self.Feet + turned(self.Way, bearing) * Tune.CHAFF_OUT)
		local layers = place("Chaff", spot + UP * 0.2, turned(self.Way, bearing + 70 * side) + UP * 0.7)
		if not layers then break end
		local bits = layers.Emitters.Bits
		if bits and tinted[bits] ~= color then
			tinted[bits] = color
			bits.Color = ColorSequence.new(color:Lerp(Color3.new(1, 1, 1), 0.12), color:Lerp(Color3.new(), 0.35))
		end
		for layer, range in Tune.CHAFF do
			emit(layers, layer, roll(range))
		end
	end
	if not isAlive then hide(crescent) end
end

local function soulAt(soul: TSoul, now: number, home: Vector3): Vector3
	local t = now - soul.BornAt
	local u = math.min(t / Tune.RISE_SECONDS, 1)
	local risen = 1 - (1 - u) * (1 - u)
	local at = soul.From + UP * soul.Rise * risen
	if u >= 1 then
		at += UP * 0.5 * (1 - math.exp(-3 * (t - Tune.RISE_SECONDS)))
	end
	if now <= soul.StreamAt then return at end
	local gone = math.min((now - soul.StreamAt) / soul.Seconds, 1)
	local share = gone * gone * (0.4 + 0.6 * gone)
	return at:Lerp(home, share) + soul.Aside * (home - at).Magnitude * math.sin(math.pi * share)
end

local function stepSouls(self: TFx)
	local on, now = self.On, self.Clock
	local target = on.Piece(`Charge{math.clamp(self.Cells, 1, CELLS)}`) or on.Host
	local home = target.Position
	for _, soul in self.Souls do
		if not soul.IsOut then continue end
		if now >= soul.StreamAt + soul.Seconds then
			soul.IsOut = false
			for _, emitter in { soul.Cube, soul.Heart, soul.Halo } do
				emitter:Clear()
			end
			if soul.Shed then soul.Shed.Enabled = false end
			if soul.Trail then soul.Trail.Enabled = false end
			burst("Sip", Tune.SIP, home, UP, if on.IsClose then Tune.CLOSE_BLADE else 1)
			continue
		end
		soul.Box.CFrame = CFrame.new(soulAt(soul, now, home))
	end
end

local function drawGhost(ghost: TGhost, frame: CFrame, grip: Vector3, size: number, clear: number)
	-- Written in steps: a size is a rebuilt mesh, a clearness a draw of its own.
	size = math.round(size * 12) / 12
	clear = math.round(clear * 32) / 32
	local isSized, isCleared = size ~= ghost.Grown, clear ~= ghost.Clear
	ghost.Grown, ghost.Clear = size, clear
	for _, piece in ghost.Pieces do
		local part, offset = piece.Part, piece.Offset :: CFrame
		if isSized then part.Size = piece.Size * size end
		if isCleared then part.Transparency = clear end
		part.CFrame = frame * CFrame.new((offset.Position - grip) * size) * offset.Rotation
	end
	ghost.IsOut = true
end

local function stepGhost(self: TFx, held: CFrame)
	local ghost = self.Ghost
	if not ghost then return end
	local on = self.On
	local body = ghost.Pieces[1]
	if not body.Offset then
		for _, piece in ghost.Pieces do
			local offset = held:ToObjectSpace(on.Piece(piece.Name).CFrame)
			piece.Offset = CFrame.new(offset.Position / on.Scale) * offset.Rotation
		end
	end
	local t = self.Clock - ghost.StartAt
	local isTower = t >= Tune.TOWER_BORN and t < Tune.TOWER_GONE
	local from = HARVEST.From
	if not isTower and (t < from or t >= Tune.GHOST_GONE) then
		if ghost.IsOut then
			ghost.IsOut = false
			for _, piece in ghost.Pieces do
				piece.Part.CFrame = PARK
			end
			table.clear(ghost.Seen)
		end
		return
	end

	-- Where the edge is, and carried on past its end.
	local swept = -HARVEST.Half + 2 * HARVEST.Half * math.min((t - HARVEST.From) / HARVEST.Seconds, 1)
	local grown, clear = 1, if on.IsClose then Tune.CLOSE_CLEAR else Tune.GHOST_CLEAR
	local edge = HARVEST.From + HARVEST.Seconds
	local past = math.clamp((t - edge) / (Tune.GHOST_GONE - edge), 0, 1)
	if isTower then
		grown = math.clamp((t - Tune.TOWER_BORN) / (Tune.TOWER_GROWN - Tune.TOWER_BORN), 0, 1)
		grown = 1 - (1 - grown) ^ 3
		local left = math.clamp((Tune.TOWER_GONE - t) / (Tune.TOWER_GONE - Tune.TOWER_FADES), 0, 1)
		clear = 1 - (1 - Tune.TOWER_CLEAR) * grown * left
	else
		local came = math.clamp((t - from) / 0.03, 0, 1)
		clear = 1 - (1 - clear) * came * (1 - past ^ 1.6)
	end

	if on.IsClose then
		local eye = Workspace.CurrentCamera.CFrame
		local seen = ghost.Seen
		if #seen > Tune.CLOSE_LATE then table.remove(seen, 1) end
		seen[#seen + 1] = eye:ToObjectSpace(held)
		local late = seen[1]
		local off = if isTower then Tune.CLOSE_FAR else Tune.CLOSE_NEAR
		local most = if isTower then Tune.CLOSE_TOWER_SIZE else Tune.CLOSE_SIZE
		local frame = eye * CFrame.new(late.Position * off) * late.Rotation
		drawGhost(ghost, frame, Vector3.zero, on.Scale * off * (1 + (most - 1) * grown), clear)
		return
	end
	if isTower then
		local ahead = CFrame.fromAxisAngle(self.Way:Cross(UP), -math.rad(Tune.TOWER_BOW) * grown)
		local frame = CFrame.new(held.Position) * ahead * held.Rotation
		drawGhost(ghost, frame, Vector3.new(0, 0, Tune.TOWER_GRIP * grown), 1 + (Tune.TOWER_SIZE - 1) * grown, clear)
		return
	end
	local bearing = swept + Tune.GHOST_PAST * (1 - (1 - past) ^ 2)
	local frame = CFrame.lookAlong(self.Feet + UP * Tune.GHOST_UP, self.Way)
		* CFrame.Angles(0, math.rad(bearing - Tune.GHOST_LEAD), 0)
		* CFrame.Angles(math.rad(Tune.GHOST_PITCH), 0, 0)
		* CFrame.Angles(0, 0, math.rad(-90 - Tune.GHOST_LEAN))
	-- Its butt over the feet: half the mesh's length behind its middle.
	local grip = Vector3.new(0, 0, (body.Offset :: CFrame).Position.Z + body.Size.X / 2)
	drawGhost(ghost, frame, grip, Tune.SWEEP_SIZE, clear)
end

function scytheFx.Step(self: TFx, frame: any)
	self.Clock += frame.Dt
	self.Feet, self.Way = frame.Feet, frame.Way
	fxLater.Step(self.Calls, self.Clock)
	for _, crescent in self.Crescents do
		if crescent.IsOut then stepCrescent(self, crescent) end
	end
	local ring = self.Ring
	if ring and ring.IsOut then stepCrescent(self, ring) end
	stepSouls(self)
	stepGhost(self, frame.Held)

	local flash = self.Flash
	if flash and flash.Enabled then
		local left = 1 - (self.Clock - self.FlashAt) / Tune.LIGHT_SECONDS
		if left <= 0 then
			flash.Enabled = false
		else
			flash.Brightness = Tune.LIGHT * left * left
		end
	end
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function scytheFx.EndFrame(timeScale: number)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(scytheFx)
