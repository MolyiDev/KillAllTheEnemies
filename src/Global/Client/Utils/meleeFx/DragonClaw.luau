-- The Dragon Claws as they are seen. A rake cuts the air behind three talons, along the way they really go round their holder; as
-- the blow lands that claw of three edges leaves the hand and flies on ahead in one piece, bent as it was, where the rule has it
-- (MeleeRules/DragonClaw: ArcAt), and at its reach it crumbles into cubes. The seams of both hands burn higher with each. Then the
-- two rake across each other: an X of two such claws flies out, and the tear it leaves in the air opens for the giant's claw, the
-- weapon's own model grown: its talons push out and take hold of the rim, it hauls the rest of itself out, hangs over the crowd's
-- left for a moment and falls, digs in, and drags across everybody to the right, slower as it goes: four furrows behind its
-- talons, the floor broken up along them; and it burns away from the wrist down, its talons last. Nothing else marks the floor.
-- What it is after: the Scythe's crescent, that leaves the blade and flies on (meleeFx/Scythe); the strokes are meleeStroke's.
-- Templates: ReplicatedStorage.Effects.DragonClawFx (Assets/effects/dragonclaw/make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local Rule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.DragonClaw)
local brokenFloor = require(script.Parent.Parent.brokenFloor)
local burstLayers = require(script.Parent.Parent.burstLayers)
local clawMotion = require(script.Parent.Parent.clawMotion)
local fxBudget = require(script.Parent.Parent.fxBudget)
local fxLater = require(script.Parent.Parent.fxLater)
local heldFx = require(script.Parent.Parent.heldFx)
local kitLayers = require(script.Parent.Parent.kitLayers)
local meleeStroke = require(script.Parent.Parent.meleeStroke)
local thrownPieces = require(script.Parent.Parent.thrownPieces)

local dragonClawFx = {}

local KIT = "DragonClawFx"
local UP = Vector3.yAxis
local R = NumberRange.new
local RuleTune = Rule.Tune
local GIANT = RuleTune.GIANT
local EDGES = RuleTune.EDGES

-- In the hand: how far out from its talon a cut begins (times the talon's way from the chest) and how long a place of it lives;
-- first person's hands are half as big and by the eye, so there it is as much thinner.
local GROW = 1.5
local CLOSE_GROW = 1.1
local LIFE = 0.24
local WIDE = 1.6
local CLOSE_WIDE = 0.46
-- The chest the talons go round, over the feet; a place of a cut every so many radians of their way, and how many are kept.
local CHEST = 3.6
local PLACES_APART = 0.13
local PLACES_MOST = 28

-- White-hot, gold, and dark as it goes.
local cooled = meleeStroke.Cooling(LIFE, function(age: number): Color3
	local u = age / LIFE
	if u < 0.4 then return Color3.new(1, 1, 1):Lerp(Color3.fromRGB(255, 214, 160), u / 0.4) end
	if u < 0.7 then return Color3.fromRGB(255, 214, 160):Lerp(Color3.fromRGB(244, 110, 56), (u - 0.4) / 0.3) end
	return Color3.fromRGB(244, 110, 56):Lerp(Color3.fromRGB(120, 36, 26), (u - 0.7) / 0.3)
end)
local inHand: meleeStroke.TLook = { Life = LIFE, Fly = 0.8, FlyRate = 7, Pull = 1, Width = WIDE, Cooled = cooled }
local inHandClose: meleeStroke.TLook =
	{ Life = LIFE, Fly = 0.4, FlyRate = 7, Pull = 1, Width = WIDE * CLOSE_WIDE, Cooled = cooled }

local Tune = table.freeze({
	-- A claw on its way: laid through so many places, the half the hand has still to go drawn in LAYS seconds; its edges a little
	-- broader at its reach. There it is eaten from its old end in GONE. How far its colour has cooled by then (a share).
	PLACES = 7,
	LAYS = 0.05,
	WIDE_FAR = 1.7,
	-- The X's edges, times a rake's: the biggest thing these hands cut.
	CROSS_WIDE = 1.5,
	GONE = 0.13,
	COOLED = 0.5,
	-- The soft light along its middle edge, and the sheet of heat between the three (times how far apart they are). None on Low.
	GLOW = 3.2,
	HEAT = 1.5,
	GLOW_TIER = 0.5,
	-- First person: laid at this share of its way from the eye, as much smaller (the same picture, over whoever stands in front
	-- of it), from where the hand's own cut was to FAR within so many studs.
	CLOSE_FROM = 0.5,
	CLOSE_FAR = 0.62,
	CLOSE_OVER = 14,
	-- Never under the floor.
	OVER_GROUND = 0.25,
	-- Cubes: one off each edge every so many studs, and so many out of each as it goes.
	SHEDS_EVERY = 8,
	CRUMBLES = 6,
	CRUMBS = { Fire = R(1) },
	CRUMBS_DARK = { Shade = R(1) },

	-- The giant's furrows.
	LINE_THINS = 0.3,
	LINES = 8,
	OVER_FLOOR = 0.07,

	CUT = { Line = R(1), Fire = R(2), Coal = R(1, 2) },
	CUT_REST = { Line = R(1), Fire = R(1) },
	BURNT = { Bricks = R(4, 5), Hot = R(2, 3), Fire = R(2) },
	BURNT_REST = { Bricks = R(2), Hot = R(1) },
	-- The bodies of a blow past these throw less, and nothing.
	FULL = 9,
	NONE = 30,
	-- First person's bursts by the eye and on the bodies.
	CLOSE_CUT = 0.5,
	CLOSE_PALM = 0.2,

	-- The hands: the fire a second of each for each rake they hold, and what bursts out of both palms as the arms are thrown wide
	-- (by the eye, only a few embers).
	SEAM_RATE = 5.5,
	-- With none held a few embers still rise from them, as from this much of a rake.
	SEAM_REST = 0.22,
	-- A talon drawn over the other hand's (clawStance's Scrape).
	SPARK = { Fire = R(3, 4) },
	SPARK_SIZE = 0.13,
	SPARK_CLOSE = 0.03,
	PALM = { Bars = R(3), Fire = R(6, 8), Shade = R(3) },
	PALM_CLOSE = { Fire = R(2, 3) },
	PALM_AT = 0.05,
	TALONS = { "Talon1", "Talon2", "Talon3" },
	FIRES = { "Fire", "Left_Fire" },

	-- The tear the X leaves: how far out and how high it opens (third person's over its holder's head, not behind it), how big,
	-- how soon. The giant comes out of it.
	EX = {
		Near = 7.4,
		High = 5.4,
		Over = 1.8,
		Rift = 7.5,
		RiftOpens = 0.055,
		Close = 0.44,
	},
	-- Few: it is the X that is to be seen.
	CROSS_BURST = {
		Core = R(1),
		Bars = R(5),
		Darks = R(3),
		Rays = R(4, 5),
		Streaks = R(8, 10),
		Fire = R(6, 8),
		Shade = R(3),
	},
	CROSS_CLOSE = { Core = R(1), Bars = R(4), Rays = R(3), Streaks = R(6), Fire = R(3), Shade = R(1) },
	CROSS_LIGHT = 0.8,
	CROSS_LIGHT_SECONDS = 0.3,
	-- A talon's point on its mesh, as shares of its box: ahead, hooked under. The trail behind it is this much of its height wide.
	TIP = Vector3.new(0, -0.5, -0.46),
	TRAIL_WIDE = 0.2,

	-- The giant: how many times the hand it is. Seconds after the press: its fingers are on the rim, it begins to haul, its cuff
	-- is clear of the tear, it hangs highest. It comes OUT, it does not grow: what is seen of it is what has come through (EXPOSED:
	-- studs of its length from the talons' points back, at its own size), and it only takes the last of its size on the way.
	GROWN = 10.4,
	HOOKED = 0.31,
	HAULS = 0.37,
	FREE = 0.55,
	TOP = 0.635,
	EXPOSED = {
		{ At = 0.225, Is = 0.7 },
		{ At = 0.31, Is = 1.7 },
		{ At = 0.37, Is = 1.9 },
		{ At = 0.55, Is = 3.17 },
	},
	SIZES = {
		{ At = 0.225, Is = 0.5 },
		{ At = 0.37, Is = 0.55 },
		{ At = 0.55, Is = 0.74 },
		{ At = 0.72, Is = 1 },
	},
	-- Which way its talons point (degrees, + down): up out of the tear, over as it hauls, down into the floor, its wrist over them.
	TURNS = {
		{ At = 0.225, Is = -50 },
		{ At = 0.31, Is = -38 },
		{ At = 0.37, Is = -36 },
		{ At = 0.55, Is = -23 },
		{ At = 0.635, Is = -15 },
		{ At = 0.71, Is = 6 },
		{ At = 0.76, Is = 38 },
	},
	-- Out of the tear toward whoever looks at it (degrees, under 0 away over the crowd), and square again as it hangs.
	LEANS = { { At = 0.225, Is = 14 }, { At = 0.37, Is = 4 }, { At = 0.55, Is = -26 }, { At = 0.7, Is = 0 } },
	-- First person's is by the eye: so much of its size in the tear, and the tear itself.
	CLOSE_SIZE = 0.62,
	CLOSE_TEAR = 0.75,
	-- Its length ahead of its wrist and in all, and where its Hand begins and ends (studs from the wrist, at its own size).
	AHEAD = 1.98,
	LONG = 3.17,
	KNUCKLES = 0.736,
	-- Where its wrist hangs: over the floor (lower for first person, or it is over the view) and to the left.
	HANGS = 14,
	HANGS_CLOSE = 10.5,
	HANGS_LEFT = 8,
	-- It lands going across already (studs a second).
	SWEEPS_IN = 170,
	-- The tear is torn wider by it, so many times.
	WRENCHED = 1.35,
	-- A piece of it this near a camera is not drawn for that camera (a teammate's, beside its way), or it fills the screen.
	LENS = 2,
	LENS_CLOSE = 0.3,
	-- Its talons this deep in the floor.
	DEEP = 0.8,
	-- Spent, it creeps on so far and lets go, and burns away from the wrist to the knuckles, then its fingers, its talons last.
	GOES_ON = 2.6,
	GOES_SECONDS = 0.5,
	LIFTS = 1.4,
	BURNS_FROM = 0.02,
	BURNS_HAND = 0.26,
	BURNS_OVER = 0.24,
	EMBERS_EVERY = 0.035,
	BLAZE_HAND = 34,
	BLAZE_TALON = 30,
	GLOW_HAND = 4,
	FALL = {
		Core = R(1),
		Bars = R(5),
		Darks = R(3),
		Afterglow = R(1),
		Rays = R(8, 10),
		Streaks = R(12, 16),
		Molten = R(7, 9),
		Rock = R(9, 12),
		Glints = R(8),
	},
	-- What its landing does to its holder's view (SpecialMeleeController's Answer).
	LANDS_KICK = Vector3.new(-5, -1.5, -2),
	LANDS_SHAKE = 2.4,
	LANDS_ZOOM = 5,
	DUSTS = 8,
	SCRAPES = 7,
	SCRAPE = { Fire = R(2), Shade = R(1), Chips = R(1, 2), Sparks = R(1) },
	BURN = { Fire = R(3), Shade = R(2) },
	BIRTH = { Fire = R(6, 8), Shade = R(3) },
	BIRTH_CLOSE = { Fire = R(3), Shade = R(1) },
	FURROW_WIDE = 6,
	FURROW_LIFE = 1.7,
	-- What sweeps after each talon: how long, how wide, how high over the floor.
	SWEEP_LONG = 15,
	SWEEP_WIDE = 2.6,
	SWEEP_HIGH = 1.8,
	SLABS_MOST = 60,
	SLAB_HOLD = 0.75,
	BRICKS_MOST = 40,
	BRICKS = 12,
	LIGHT = 0.4,
	GIANT_LIGHT = 0.8,
	LIGHT_SECONDS = 0.22,
	GIANT_LIGHT_SECONDS = 0.5,
})

-- What glows in a gouge as it cools, by the share of its life gone: in so many steps, each a colour that is kept.
local COOLS = table.freeze({
	{ At = 0, Color = Color3.fromRGB(255, 255, 255) },
	{ At = 0.18, Color = Color3.fromRGB(255, 226, 180) },
	{ At = 0.4, Color = Color3.fromRGB(246, 150, 96) },
	{ At = 0.62, Color = Color3.fromRGB(196, 82, 56) },
	{ At = 0.82, Color = Color3.fromRGB(112, 42, 36) },
	{ At = 1, Color = Color3.fromRGB(44, 22, 22) },
})
local COOL_STEPS = 14
local LINE_COLORS: { ColorSequence } = {}
for step = 1, COOL_STEPS do
	local share = (step - 1) / (COOL_STEPS - 1)
	local index = 1
	while index < #COOLS - 1 and share > COOLS[index + 1].At do
		index += 1
	end
	local from, to = COOLS[index], COOLS[index + 1]
	LINE_COLORS[step] = ColorSequence.new(from.Color:Lerp(to.Color, (share - from.At) / (to.At - from.At)))
end
-- Each gouge is one of these, by turns: side by side no two are the same cut.
local GOUGES = 2

local kit = kitLayers.New({ Core = true })
-- It is thrown all round its holder: a copy moved from a burst in view to one behind them would leave the first hanging.
kitLayers.KeepApart(kit)
local random = Random.new()
local slabs = brokenFloor.NewPool("DragonClawSlabs", Tune.SLABS_MOST)
local bricks = thrownPieces.NewPool("DragonClawBricks", Tune.BRICKS_MOST)
bricks.Landed = thrownPieces.BrickLanded
local slabParts: { BasePart } = {}
local brickParts: { BasePart } = {}

-- A claw of three edges: behind the talons while its hand cuts, then on its way.
type TCut = {
	Strips: { meleeStroke.TStrip },
	Points: { { meleeStroke.TPoint } },
	Glow: meleeStroke.TStrip?,
	Heat: Beam?,
	HeatEnds: { Attachment },
	-- Where its holder stood at the last step: in the hand it goes with them.
	Feet: Vector3?,
	-- Whose hand it is, right then left, and the last way of each talon from the chest.
	Hand: number,
	Last: { Vector3? },
	LastAt: number,
	-- How often it has shed cubes on its way, and whether it has crumbled.
	Shed: number,
	HasCrumbled: boolean,
}
type TLine = {
	Hot: Beam,
	Char: Beam,
	Ends: { Attachment },
	Wide: number,
	Life: number,
	-- When it was whole, and which of LINE_COLORS it was last painted.
	WholeAt: number,
	Step: number,
	Thin: number,
	IsShown: boolean,
}
type TCross = {
	Cuts: { TCut },
	Rift: meleeStroke.TStrip?,
	CutAt: number,
	IsCut: boolean,
	Feet: Vector3,
	Way: Vector3,
}
-- A rake: its claw, when it leaves the hand, and from where and which way once it has (nil: still in it).
type TSlash = {
	Kind: string,
	Cut: TCut,
	HitAt: number,
	Feet: Vector3?,
	Way: Vector3,
	Area: number,
}
type TGiantPiece = {
	Name: string,
	Part: BasePart,
	Center: CFrame,
	Size: Vector3,
	IsShown: boolean,
	IsBurning: boolean,
	Emitters: { ParticleEmitter },
}
type TGiant = {
	Pieces: { TGiantPiece },
	-- Its own hand, posed as the held one is (clawMotion's joints).
	State: any,
	Parts: { BasePart },
	Frames: { CFrame },
	Sweeps: { meleeStroke.TStrip },
	Lines: { TLine? },
	StartAt: number,
	IsOut: boolean,
	-- When it was last asked for (it is still going then, at a quick pace), and when its burning edge last threw embers.
	CallAt: number,
	EmberAt: number,
	-- How much of its Hand is there (1 whole), from the knuckles back.
	Hand: number,
	IsDown: boolean,
	Feet: Vector3,
	Way: Vector3,
	Area: number,
	Floor: number,
	FloorColor: Color3,
	Scraped: number,
	Burnt: number,
	-- Where each talon's point is on the hand (its own size, the held frame's space).
	Tips: { Vector3 },
	-- How big it is drawn now, by its whole size.
	Grown: number,
}
export type TFx = {
	On: any,
	Clock: number,
	Slashes: { TSlash },
	Spare: { TSlash },
	Lines: { TLine },
	SpareLines: { TLine },
	Giant: TGiant?,
	Cross: TCross?,
	Calls: fxLater.TCalls,
	Seam: { ParticleEmitter },
	Charge: number,
	-- How many sparks its talons had struck off each other.
	Struck: number,
	IsHidden: boolean,
	-- Behind the talons of each hand, right then left, and whether each is on.
	Trails: { { Trail } },
	Cutting: { boolean },
	Gouged: number,
	Flash: PointLight?,
	FlashAt: number,
	FlashPeak: number,
	FlashSeconds: number,
	Side: number,
	Way: Vector3,
	Feet: Vector3,
	Held: CFrame,
}

local function partsOf(folder: Instance?, into: { BasePart })
	if #into > 0 or not folder then return end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
end

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
		if not folder then return nil end
		partsOf(folder:FindFirstChild("Slabs"), slabParts)
		partsOf(folder:FindFirstChild("Debris"), brickParts)
	end
	return folder:FindFirstChild(name)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, range in counts do
		burstLayers.Emit(layers, layer, burstLayers.Roll(range))
	end
end

local function leftOf(way: Vector3): Vector3
	return Vector3.new(way.Z, 0, -way.X)
end

-- ================================================================ What it is made of

local function newCut(): TCut?
	local source, soft, heat = template("Scratch"), template("HeatFace"), template("Heat")
	if not source or not source:IsA("Beam") then return nil end
	local isLit = fxBudget.Share() > Tune.GLOW_TIER
	local strips, points = {}, {}
	for talon = 1, EDGES do
		strips[talon] = meleeStroke.New(source, source.Texture, "DragonClawCut")
		points[talon] = {}
	end
	local sheet: Beam? = nil
	local ends = {}
	if isLit and heat and heat:IsA("Beam") then
		local copy = heat:Clone()
		for index = 1, 2 do
			local attachment = Instance.new("Attachment")
			attachment.Name = "DragonClawHeat"
			attachment.Parent = Workspace.Terrain
			ends[index] = attachment
		end
		copy.Attachment0, copy.Attachment1 = ends[1], ends[2]
		copy.Segments = 24
		copy.Parent = Workspace.Terrain
		sheet = copy
	end
	return {
		Strips = strips,
		Points = points,
		Glow = if isLit
				and soft
				and soft:IsA("Beam")
			then meleeStroke.New(soft, soft.Texture, "DragonClawCut")
			else nil,
		Heat = sheet,
		HeatEnds = ends,
		Feet = nil,
		Hand = 1,
		Last = {},
		LastAt = 0,
		Shed = 0,
		HasCrumbled = false,
	}
end

local function hideCut(cut: TCut)
	for _, strip in cut.Strips do
		meleeStroke.Show(strip, false)
	end
	if cut.Glow then meleeStroke.Show(cut.Glow, false) end
	if cut.Heat and cut.Heat.Enabled then cut.Heat.Enabled = false end
end

local function dropCut(cut: TCut)
	for _, strip in cut.Strips do
		meleeStroke.Drop(strip)
	end
	if cut.Glow then meleeStroke.Drop(cut.Glow) end
	if cut.Heat then cut.Heat:Destroy() end
	for _, attachment in cut.HeatEnds do
		attachment:Destroy()
	end
end

-- Made ready for a swing of hand `hand` (1 the right).
local function readyCut(cut: TCut, hand: number)
	for _, points in cut.Points do
		table.clear(points)
	end
	table.clear(cut.Last)
	cut.Feet, cut.Hand, cut.Shed, cut.HasCrumbled = nil, hand, 0, false
	hideCut(cut)
end

local function newSlash(): TSlash?
	local cut = newCut()
	if not cut then return nil end
	return { Kind = "Left", Cut = cut, HitAt = 0, Feet = nil, Way = -Vector3.zAxis, Area = 1 }
end

local function newLine(which: number): TLine?
	local hot, char = template(`GougeHot{which}`), template(`GougeChar{which}`)
	if not hot or not char or not hot:IsA("Beam") or not char:IsA("Beam") then return nil end
	local ends = { Instance.new("Attachment"), Instance.new("Attachment") }
	for _, attachment in ends do
		attachment.Name = "DragonClawLine"
		attachment.Parent = Workspace.Terrain
	end
	local beams = {}
	for index, source in { hot, char } do
		local beam = source:Clone()
		beam.Attachment0, beam.Attachment1 = ends[1], ends[2]
		beam.Parent = Workspace.Terrain
		beams[index] = beam
	end
	return {
		Hot = beams[1],
		Char = beams[2],
		Ends = ends,
		Wide = 1,
		Life = 1,
		WholeAt = math.huge,
		Step = 0,
		Thin = 1,
		IsShown = false,
	}
end

local function showLine(line: TLine, isShown: boolean)
	if line.IsShown == isShown then return end
	line.IsShown = isShown
	line.Hot.Enabled, line.Char.Enabled = isShown, isShown
end

local function widen(line: TLine, share: number)
	line.Thin = share
	local hot, char = line.Hot, line.Char
	hot.Width0, hot.Width1 = line.Wide * share, line.Wide * share
	char.Width0, char.Width1 = line.Wide, line.Wide
end

-- A line of the floor that begins at `at` and runs `along`: its far end is moved by whoever draws it.
local function takeLine(self: TFx, at: Vector3, along: Vector3, wide: number, life: number): TLine?
	local line = table.remove(self.SpareLines)
	if not line then
		if #self.Lines >= Tune.LINES then return nil end
		self.Gouged += 1
		line = newLine(self.Gouged % GOUGES + 1)
	end
	if not line then return nil end
	line.Wide, line.Life, line.WholeAt, line.Step = wide, life, math.huge, 1
	line.Hot.Color, line.Char.Color = LINE_COLORS[1], LINE_COLORS[1]
	line.Hot.Transparency, line.Char.Transparency = NumberSequence.new(0), NumberSequence.new(0)
	widen(line, 1)
	local frame = CFrame.fromMatrix(at + UP * Tune.OVER_FLOOR, along, -leftOf(along))
	line.Ends[1].CFrame, line.Ends[2].CFrame = frame, frame
	self.Lines[#self.Lines + 1] = line
	return line
end

local function runLine(line: TLine?, to: Vector3)
	if not line then return end
	line.Ends[2].Position = to + UP * Tune.OVER_FLOOR
	showLine(line, true)
end

local function stepLines(self: TFx)
	for index = #self.Lines, 1, -1 do
		local line = self.Lines[index]
		local age = self.Clock - line.WholeAt
		if age < 0 then continue end
		local share = age / line.Life
		if share >= 1 then
			showLine(line, false)
			table.remove(self.Lines, index)
			self.SpareLines[#self.SpareLines + 1] = line
			continue
		end
		local step = math.min(math.floor(share * COOL_STEPS) + 1, COOL_STEPS)
		if step ~= line.Step then
			line.Step = step
			line.Hot.Color = LINE_COLORS[step]
		end
		-- It closes from its edges in, in steps: a line is written when it has changed.
		local thin = math.ceil(math.clamp((1 - share) / Tune.LINE_THINS, 0, 1) * 8) / 8
		if thin ~= line.Thin then
			widen(line, thin)
			if thin < 1 then line.Char.Transparency = NumberSequence.new(1 - thin) end
		end
	end
end

-- The weapon's own model, grown: every piece of it apart, waiting under the map.
local PARK = CFrame.new(0, -400, 0)
local function newGiant(on: any): TGiant?
	local model = GunsCore.GetModel(on.Gun)
	if not model then return nil end
	local pieces: { TGiantPiece } = {}
	local scale = Tune.GROWN
	local fire = template("Blaze")
	local function add(name: string, source: BasePart?, rate: number)
		if not source then return end
		local origin = source:FindFirstChild("Origin")
		local center = if origin and origin:IsA("Attachment")
			then CFrame.new(-origin.Position * scale)
			else (model.PrimaryPart :: BasePart).CFrame:ToObjectSpace(source.CFrame)
		if not origin then
			-- What never moves lies where the model has it, measured from the palm.
			local palm = (model.PrimaryPart :: BasePart):FindFirstChild("Palm") :: Attachment?
			local at = if palm then palm.WorldCFrame:ToObjectSpace(source.CFrame) else center
			center = CFrame.new(at.Position * scale) * at.Rotation
		end
		local part = source:Clone()
		for _, child in part:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child:Destroy() end
		end
		part.Name = "DragonClawGiant"
		part.Size = source.Size * scale
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
		part.Transparency = 1
		part.CFrame = PARK
		local emitters = {}
		for _, child in if fire and rate > 0 then fire:GetChildren() else {} do
			if not child:IsA("ParticleEmitter") then continue end
			local emitter = child:Clone()
			emitter.Rate = rate * (if child.Name == "Smoke" then 0.45 else 1) * math.min(fxBudget.Share(), 1) ^ 2
			emitter.Enabled = false
			emitter.Parent = part
			heldFx.Add(emitter)
			emitters[#emitters + 1] = emitter
		end
		part.Parent = Workspace.Terrain
		pieces[#pieces + 1] = {
			Name = name,
			Part = part,
			Center = center,
			Size = part.Size,
			IsShown = false,
			IsBurning = false,
			Emitters = emitters,
		}
	end
	local function meshOf(name: string): BasePart?
		local found = model:FindFirstChild(name)
		if found and found:IsA("Model") then return found.PrimaryPart end
		return if found and found:IsA("BasePart") then found else nil
	end
	add("Hand", meshOf("Hand"), Tune.BLAZE_HAND)
	add("Fire", meshOf("Fire"), 0)
	for _, joint in clawMotion.JOINTS do
		add(joint.Name, meshOf(joint.Name), if joint.IsTalon then Tune.BLAZE_TALON else 0)
	end
	if #pieces == 0 then return nil end
	local parts, frames = table.create(#pieces), table.create(#pieces, PARK)
	for index, piece in pieces do
		parts[index] = piece.Part
		local surface = piece.Part:FindFirstChildOfClass("SurfaceAppearance")
		if piece.Name == "Fire" and surface then surface.EmissiveStrength = Tune.GLOW_HAND end
	end
	local tips = {}
	for finger = 1, 4 do
		local mesh = meshOf(`Talon{finger}`)
		local origin = if mesh then mesh:FindFirstChild("Origin") else nil
		tips[finger] = if mesh
				and origin
				and origin:IsA("Attachment")
			then (mesh.Size * Tune.TIP - origin.Position) * (scale / Tune.GROWN)
			else Vector3.new(0, 0, -1)
	end
	local sweeps = {}
	for finger = 1, 4 do
		local source = template("Scratch")
		if source and source:IsA("Beam") then
			sweeps[finger] = meleeStroke.New(source, source.Texture, "DragonClawSweep")
		end
	end
	return {
		Pieces = pieces,
		State = nil,
		Parts = parts,
		Frames = frames,
		Sweeps = sweeps :: any,
		Lines = {},
		StartAt = -math.huge,
		IsOut = false,
		CallAt = -math.huge,
		EmberAt = 0,
		Hand = 1,
		IsDown = false,
		Feet = Vector3.zero,
		Way = -Vector3.zAxis,
		Area = 1,
		Floor = 0,
		FloorColor = Color3.new(0.5, 0.5, 0.5),
		Scraped = 0,
		Burnt = 0,
		Tips = tips,
		Grown = 1,
	}
end

function dragonClawFx.New(on: any): TFx
	slabs.Params, bricks.FloorParams = on.FloorParams, on.FloorParams
	local self: TFx = {
		On = on,
		Clock = 0,
		Slashes = {},
		Spare = {},
		Lines = {},
		SpareLines = {},
		Giant = nil,
		Cross = nil,
		Calls = {},
		Seam = {},
		Charge = -1,
		Struck = 0,
		IsHidden = false,
		Trails = { {}, {} },
		Cutting = { false, false },
		Gouged = 0,
		Flash = nil,
		FlashAt = -math.huge,
		FlashPeak = 0,
		FlashSeconds = 1,
		Side = 0,
		Way = -Vector3.zAxis,
		Feet = Vector3.zero,
		Held = CFrame.identity,
	}
	if not template("Scratch") then return self end
	self.Giant = newGiant(on)
	local seam = template(if on.IsClose then "SeamClose" else "Seam")
	for _, fire in Tune.FIRES do
		-- Out of its seams, all over the back of the hand.
		local worn = on.Piece(fire) or on.Host
		for _, child in if seam then seam:GetChildren() else {} do
			if not child:IsA("ParticleEmitter") then continue end
			local emitter = child:Clone()
			emitter.Rate, emitter.Enabled = 0, false
			emitter.Parent = worn
			heldFx.Add(emitter)
			self.Seam[#self.Seam + 1] = emitter
		end
	end
	local ribbon = template("TalonTrail")
	for hand, side in { "", "Left_" } do
		for _, name in Tune.TALONS do
			local talon = on.Piece(side .. name)
			if not ribbon or not ribbon:IsA("Trail") or not talon then continue end
			local tip = talon.Size * Tune.TIP
			local over, under = Instance.new("Attachment"), Instance.new("Attachment")
			over.Name, under.Name = "DragonClawTip", "DragonClawTip"
			over.Position, under.Position = tip + Vector3.new(0, talon.Size.Y * Tune.TRAIL_WIDE, 0), tip
			over.Parent, under.Parent = talon, talon
			local trail = ribbon:Clone()
			trail.Attachment0, trail.Attachment1 = over, under
			trail.Parent = talon
			table.insert(self.Trails[hand], trail)
		end
	end
	local light = template("Light")
	if light then
		local copy = light:Clone()
		copy.Parent = Workspace.Terrain
		self.Flash = copy:FindFirstChildOfClass("PointLight")
	end
	return self
end

function dragonClawFx.Destroy(self: TFx)
	for _, list in { self.Slashes, self.Spare } do
		for _, slash in list do
			dropCut(slash.Cut)
		end
	end
	for _, list in { self.Lines, self.SpareLines } do
		for _, line in list do
			line.Hot:Destroy()
			line.Char:Destroy()
			line.Ends[1]:Destroy()
			line.Ends[2]:Destroy()
		end
	end
	local giant = self.Giant
	if giant then
		for _, piece in giant.Pieces do
			piece.Part:Destroy()
		end
		for _, mark in giant.Sweeps do
			meleeStroke.Drop(mark)
		end
	end
	for _, emitter in self.Seam do
		emitter:Destroy()
	end
	for _, trails in self.Trails do
		for _, trail in trails do
			local over, under = trail.Attachment0, trail.Attachment1
			trail:Destroy()
			if over then over:Destroy() end
			if under then under:Destroy() end
		end
	end
	local cross = self.Cross
	if cross then
		for _, own in cross.Cuts do
			dropCut(own)
		end
		if cross.Rift then meleeStroke.Drop(cross.Rift) end
	end
	local flash = self.Flash
	if flash and flash.Parent then flash.Parent:Destroy() end
	table.clear(self.Calls)
end

local function lit(self: TFx, at: Vector3, peak: number, seconds: number)
	local flash = self.Flash
	if not flash then return end
	(flash.Parent :: Attachment).WorldPosition = at
	flash.Enabled = true
	self.FlashAt, self.FlashPeak, self.FlashSeconds = self.Clock, peak, seconds
end

-- ================================================================ The claw of three edges

-- One way from the chest turned into the other by `share`, its length with it: the talons go round, never straight across.
local function swung(from: Vector3, to: Vector3, share: number): Vector3
	local a, b = from.Unit, to.Unit
	local angle = math.acos(math.clamp(a:Dot(b), -1, 1))
	local long = from.Magnitude + (to.Magnitude - from.Magnitude) * share
	if angle < 1e-3 then return b * long end
	return (a * math.sin((1 - share) * angle) + b * math.sin(share * angle)) / math.sin(angle) * long
end

-- Where the three talons went since the last frame, put down behind them.
local function trace(self: TFx, cut: TCut)
	local side = if cut.Hand == 1 then "" else "Left_"
	local chest = self.Feet + UP * CHEST
	local grow = GROW * (if self.On.IsClose then CLOSE_GROW else 1)
	-- The three fly as one, with the middle talon: each by its own way they drew apart and crossed, seen from beside.
	local heart = self.On.Piece(side .. Tune.TALONS[2])
	if not heart then return end
	local heartWay = heart.CFrame * (heart.Size * Tune.TIP) - chest
	local heartLast = cut.Last[2]
	for index, name in Tune.TALONS do
		local talon = self.On.Piece(side .. name)
		if not talon then continue end
		local way = talon.CFrame * (talon.Size * Tune.TIP) - chest
		local last = cut.Last[index]
		local points = cut.Points[index]
		local count = 1
		if last then
			local angle = math.acos(math.clamp(last.Unit:Dot(way.Unit), -1, 1))
			-- It stands on what it hit for a moment: nothing new until it goes on.
			if angle < 0.02 then continue end
			count = math.clamp(math.ceil(angle / PLACES_APART), 1, 12)
		end
		for step = 1, count do
			local u = step / count
			local at = if last then swung(last, way, u) else way
			local middle = if heartLast then swung(heartLast, heartWay, u) else heartWay
			if #points >= PLACES_MOST then table.remove(points, 1) end
			points[#points + 1] = {
				At = chest + middle * (grow - 1) + at,
				Out = middle.Unit,
				BornAt = if last then cut.LastAt + (self.Clock - cut.LastAt) * u else self.Clock,
			}
		end
		cut.Last[index] = way
	end
	cut.LastAt = self.Clock
end

-- The light along `cut`'s middle edge and the heat between its three, `share` of them, `scale` as big.
local function dressCut(cut: TCut, share: number, scale: number)
	local middle = cut.Strips[2]
	local glow, heat = cut.Glow, cut.Heat
	local isLit = middle.IsShown and share > 0.02
	local long = middle.Beam.CurveSize0 + middle.Beam.CurveSize1
	if glow then
		if isLit then
			glow.Tail.CFrame, glow.Front.CFrame = middle.Tail.CFrame, middle.Front.CFrame
			glow.Beam.CurveSize0, glow.Beam.CurveSize1 = middle.Beam.CurveSize0, middle.Beam.CurveSize1
			local wide = Tune.GLOW * scale * share * math.clamp(long / 3 - 0.2, 0, 1)
			glow.Beam.Width0, glow.Beam.Width1 = wide, wide
		end
		meleeStroke.Show(glow, isLit)
	end
	if not heat then return end
	local one, three = cut.Strips[1], cut.Strips[3]
	local isWhole = isLit and one.IsShown and three.IsShown
	if isWhole then
		for index, key in { "Tail", "Front" } do
			local at = (middle :: any)[key].CFrame
			local across = (three :: any)[key].Position - (one :: any)[key].Position
			local x = at.XVector
			across -= x * across:Dot(x)
			cut.HeatEnds[index].CFrame = if across.Magnitude > 1e-2
				then CFrame.fromMatrix(at.Position, x, across.Unit)
				else at
			local wide = across.Magnitude * Tune.HEAT * share
			if index == 1 then
				heat.Width0 = wide
			else
				heat.Width1 = wide
			end
		end
		heat.CurveSize0, heat.CurveSize1 = middle.Beam.CurveSize0, middle.Beam.CurveSize1
	end
	if heat.Enabled ~= isWhole then heat.Enabled = isWhole end
end

-- Still in the hand: behind the talons, going with their holder.
local function followHand(self: TFx, cut: TCut)
	local isClose = self.On.IsClose
	local before = cut.Feet
	cut.Feet = self.Feet
	if before then
		local moved = self.Feet - before
		if moved.Magnitude > 1e-3 then
			for _, points in cut.Points do
				for _, point in points do
					point.At += moved
				end
			end
		end
	end
	local look = if isClose then inHandClose else inHand
	for index, strip in cut.Strips do
		meleeStroke.Follow(strip, cut.Points[index], self.Clock, look)
		if not strip.IsShown then continue end
		-- Short, it is thin too: never a blob where it begins.
		local share = math.clamp((strip.Beam.CurveSize0 + strip.Beam.CurveSize1) / (if isClose then 1.6 else 2.8), 0, 1)
		strip.Beam.Width0 *= share
		strip.Beam.Width1 *= share
	end
	dressCut(cut, 1, if isClose then CLOSE_WIDE else 1)
end

local places = table.create(Tune.PLACES, Vector3.zero)

-- On its way, `since` it left the hand: where the rule has it. `side`: 1 where the hand went to the left (or down), -1 to the
-- right. True once nothing is left of it.
local function flyCut(
	self: TFx,
	cut: TCut,
	kind: string,
	side: number,
	since: number,
	feet: Vector3,
	way: Vector3,
	area: number,
	eye: Vector3
): boolean
	local claw = RuleTune.CLAWS[kind]
	local flight = Rule.FlightOf(kind, area)
	local over = math.max(since - flight, 0) / Tune.GONE
	if over >= 1 then
		hideCut(cut)
		return true
	end
	local flown = since * RuleTune.FLIGHT
	local round, out, gap = Rule.ArcAt(kind, flown, area)
	local isClose = self.On.IsClose
	local left = leftOf(way)
	local lean, stand = math.cos(claw.Tilt), math.sin(claw.Tilt)
	-- Along the way the hand went, and across it: where the edges lie beside each other.
	local along, across = left * side * lean - UP * stand, left * side * stand + UP * lean
	local from, to = math.rad(claw.From), math.rad(claw.To)
	-- The hand was at its middle: the rest of it is drawn as it sets off. Going, its old end goes first.
	local head = to * math.clamp(since / Tune.LAYS, 0, 1)
	local tail = from + (to - from) * over
	local middle = feet + UP * claw.High + way * out
	local pull = if isClose
		then Tune.CLOSE_FROM + (Tune.CLOSE_FAR - Tune.CLOSE_FROM) * math.clamp(flown / Tune.CLOSE_OVER, 0, 1)
		else 1
	local share = math.clamp(since / flight, 0, 1)
	local wide = WIDE
		* (if kind == "Cross" then Tune.CROSS_WIDE else 1)
		* (1 + (Tune.WIDE_FAR - 1) * share)
		* math.sqrt(1 - over)
		* pull
	local cool = LIFE * (Tune.COOLED * share + (1 - Tune.COOLED) * over)
	local color = cooled(math.min(cool + LIFE * 0.3, LIFE), cool, cool * 0.6)
	local low = feet.Y + Tune.OVER_GROUND
	local isShedding = flown >= (cut.Shed + 1) * Tune.SHEDS_EVERY / math.min(fxBudget.Share(), 1)
	if isShedding then
		cut.Shed += 1
	end
	local isCrumbling = over > 0 and not cut.HasCrumbled
	if isCrumbling then cut.HasCrumbled = true end
	for index, strip in cut.Strips do
		local beside = across * (index - (EDGES + 1) / 2) * gap
		for place = 1, Tune.PLACES do
			local angle = tail + (head - tail) * (place - 1) / (Tune.PLACES - 1)
			local at = middle + (way * math.cos(angle) + along * math.sin(angle)) * round + beside
			if at.Y < low then at = Vector3.new(at.X, low, at.Z) end
			places[place] = at
		end
		-- Its cubes, where it is: off its back as it goes, and out of the whole of it at the last.
		if isShedding then
			burst(
				"Crumble",
				if (index + cut.Shed) % 2 == 0 then Tune.CRUMBS else Tune.CRUMBS_DARK,
				places[random:NextInteger(1, Tune.PLACES)],
				UP * 0.4 - way,
				1
			)
		end
		if isCrumbling then
			local count = math.max(math.round(Tune.CRUMBLES * math.min(fxBudget.Share(), 1)), 2)
			for crumb = 1, count do
				burst(
					"Crumble",
					if (crumb + index) % 2 == 0 then Tune.CRUMBS else Tune.CRUMBS_DARK,
					places[1 + math.floor((crumb - 0.5) / count * Tune.PLACES)],
					way * 1.4 + along * 0.6 + UP * 0.3,
					1.8
				)
			end
		end
		if pull < 1 then
			for place = 1, Tune.PLACES do
				places[place] = eye:Lerp(places[place], pull)
			end
		end
		local a, b, c, d = meleeStroke.Fit(places, Tune.PLACES)
		meleeStroke.Put(strip, a, b, c, d, wide, wide)
		meleeStroke.Paint(strip, color)
	end
	dressCut(cut, 1 - over, pull)
	return false
end

local function stepSlash(self: TFx, slash: TSlash, eye: Vector3): boolean
	local feet = slash.Feet
	if feet then
		return flyCut(
			self,
			slash.Cut,
			slash.Kind,
			if slash.Kind == "Right" then -1 else 1,
			self.Clock - slash.HitAt,
			feet,
			slash.Way,
			slash.Area,
			eye
		)
	end
	followHand(self, slash.Cut)
	-- One that never landed (its holder fell, or let go of it).
	if self.Clock < slash.HitAt + 1 then return false end
	hideCut(slash.Cut)
	return true
end

-- ================================================================ The X

local function newCross(): TCross?
	local one, two = newCut(), newCut()
	if not one or not two then return nil end
	local rift = template("Rift")
	return {
		Cuts = { one, two },
		Rift = if rift and rift:IsA("Beam") then meleeStroke.New(rift, rift.Texture, "DragonClawCross") else nil,
		CutAt = -math.huge,
		IsCut = false,
		Feet = Vector3.zero,
		Way = -Vector3.zAxis,
	}
end

-- Where the air is torn open: the X's middle as it was cut.
local function tearAt(feet: Vector3, way: Vector3, area: number, isClose: boolean): Vector3
	local set = Tune.EX
	return feet + way * set.Near * area + UP * (set.High + (if isClose then 0 else set.Over))
end

local function stepCross(self: TFx, eye: Vector3)
	local cross = self.Cross
	if not cross or cross.CutAt == -math.huge then return end
	local set, area = Tune.EX, PassivesCore.Area(self.On.Gun)
	local since = self.Clock - cross.CutAt
	if since < 0 then
		for _, own in cross.Cuts do
			followHand(self, own)
		end
		return
	end
	local isClose = self.On.IsClose
	if not cross.IsCut then
		cross.IsCut = true
		cross.Feet, cross.Way = self.Feet, self.Way
		local at = tearAt(cross.Feet, cross.Way, area, isClose)
		burst(
			"Cross",
			if isClose then Tune.CROSS_CLOSE else Tune.CROSS_BURST,
			eye:Lerp(at, if isClose then set.Close else 1),
			-cross.Way,
			if isClose then 0.55 else 1
		)
		lit(self, at, Tune.CROSS_LIGHT, Tune.CROSS_LIGHT_SECONDS)
		self.On.Answer(Vector3.new(-2.6, 0, 0), 1.3, 3)
	end
	local isOver = true
	for hand, own in cross.Cuts do
		if not flyCut(self, own, "Cross", if hand == 1 then 1 else -1, since, cross.Feet, cross.Way, area, eye) then
			isOver = false
		end
	end
	local rift = cross.Rift
	if rift then
		-- Open at once, and shut again behind the hand that comes out of it.
		local opens = math.clamp((since - 0.012) / set.RiftOpens, 0, 1)
		-- The hand takes hold of its rim, drags it wider, and is let go of.
		local pressed = since + RuleTune.CLAWS.Cross.Hit
		local shuts = math.clamp((pressed - Tune.FREE + 0.02) / 0.15, 0, 1)
		local wrench = math.clamp((pressed - Tune.HOOKED) / (Tune.FREE - Tune.HOOKED), 0, 1)
		local pull = if isClose then set.Close else 1
		local size = set.Rift
			* (if isClose then Tune.CLOSE_TEAR else 1)
			* area
			* pull
			* (1 - (1 - opens) ^ 3)
			* (1 + (Tune.WRENCHED - 1) * wrench * wrench)
			* (1 - shuts * shuts)
		if size > 0.2 then
			local side = leftOf(cross.Way) * size / 2
			local at = eye:Lerp(tearAt(cross.Feet, cross.Way, area, isClose), pull)
			meleeStroke.Put(rift, at + side, at + side / 3, at - side / 3, at - side, size, size)
			isOver = false
		else
			meleeStroke.Show(rift, false)
		end
	end
	if isOver then cross.CutAt = -math.huge end
end

-- ================================================================ The giant

-- The cut behind one of its talons: bowed over the floor, as the hand came.
local function sweepStrip(strip: meleeStroke.TStrip, tail: Vector3, front: Vector3, wide: number)
	if (front - tail).Magnitude < 1 then return end
	local bow = UP * 1.6
	meleeStroke.Put(strip, tail, tail:Lerp(front, 1 / 3) + bow, tail:Lerp(front, 2 / 3) + bow, front, wide, wide)
	meleeStroke.Paint(strip, cooled(LIFE * 0.6, LIFE * 0.3, 0))
end

-- `keys` at `t`, in one smooth line that stops on none of them but its ends.
local function through(keys: { { At: number, Is: number } }, t: number): number
	local last = #keys
	if t <= keys[1].At then return keys[1].Is end
	if t >= keys[last].At then return keys[last].Is end
	local index = 1
	while keys[index + 1].At <= t do
		index += 1
	end
	local a, b = keys[index], keys[index + 1]
	local before, after = keys[index - 1], keys[index + 2]
	local span = b.At - a.At
	local slope = (b.Is - a.Is) / span
	local function speed(own: number?): number
		if not own or own * slope <= 0 then return 0 end
		return math.sign(slope) * math.min(math.abs(own + slope) / 2, 3 * math.abs(slope), 3 * math.abs(own))
	end
	local from = speed(if before then (a.Is - before.Is) / (a.At - before.At) else nil)
	local to = speed(if after then (after.Is - b.Is) / (after.At - b.At) else nil)
	local u = (t - a.At) / span
	local u2, u3 = u * u, u * u * u
	return a.Is * (2 * u3 - 3 * u2 + 1)
		+ from * span * (u3 - 2 * u2 + u)
		+ b.Is * (3 * u2 - 2 * u3)
		+ to * span * (u3 - u2)
end

local function bent(u: number, span: number, from: Vector3, to: Vector3, leaves: Vector3, comes: Vector3): Vector3
	local u2, u3 = u * u, u * u * u
	return from * (2 * u3 - 3 * u2 + 1)
		+ leaves * (span * (u3 - 2 * u2 + u))
		+ to * (3 * u2 - 2 * u3)
		+ comes * (span * (u3 - u2))
end

-- How it is turned with its talons `down` degrees under level, leaning `out` of the tear.
local function giantTurn(way: Vector3, left: Vector3, down: number, out: number): CFrame
	local angle, lean = math.rad(down), math.rad(out)
	local flat = (left * math.cos(angle) - UP * math.sin(angle)).Unit
	local along = flat * math.cos(lean) - way * math.sin(lean)
	-- It leans into its way as it drags.
	local up = UP * math.cos(angle) + left * math.sin(angle)
	local back = (up - along * up:Dot(along)).Unit
	return CFrame.fromMatrix(Vector3.zero, along:Cross(back), back, -along)
end

-- Its wrist while it is still in the tear at `tear`: as much of it is out as has come through.
local function comingOut(giant: TGiant, t: number, tear: Vector3, left: Vector3, by: number): (CFrame, number)
	local size = through(Tune.SIZES, t) * by
	local turn = giantTurn(giant.Way, left, through(Tune.TURNS, t), through(Tune.LEANS, t))
	local out = (through(Tune.EXPOSED, t) - Tune.AHEAD) * Tune.GROWN * giant.Area * size
	return turn + tear + turn.LookVector * out, size
end

-- Where its hand is `t` seconds after the press, and how big: out of the tear, over, down on the far left, across, and on.
local function giantFrame(giant: TGiant, t: number, eye: Vector3, isClose: boolean): (CFrame, number)
	local way, area = giant.Way, giant.Area
	local left = leftOf(way)
	local since = t - GIANT.Hit
	local ground = Vector3.new(giant.Feet.X, giant.Floor - Tune.DEEP, giant.Feet.Z)
		+ way * (GIANT.Near + GIANT.Far) / 2 * area
	local tear = tearAt(giant.Feet, way, area, isClose)
	-- First person's X is laid nearer than it is: so is what comes out of it, the same picture, until it is clear of it.
	local clear = if isClose then math.clamp((t - Tune.HAULS) / (GIANT.Hit - 0.02 - Tune.HAULS), 0, 1) else 1
	clear *= clear * (3 - 2 * clear)
	local by = Tune.CLOSE_SIZE + (1 - Tune.CLOSE_SIZE) * clear
	local frame, size
	if t < Tune.FREE then
		frame, size = comingOut(giant, t, tear, left, by)
	else
		size = through(Tune.SIZES, t) * by
		local past = math.clamp((since - GIANT.Seconds) / Tune.GOES_SECONDS, 0, 1)
		local turn = giantTurn(way, left, through(Tune.TURNS, t) - 9 * past, through(Tune.LEANS, t))
		-- The points of its talons are what is where the rule says, not its wrist.
		local tip = Vector3.zero
		for finger = 1, 4 do
			tip += clawMotion.TalonAt(giant.State, `Talon{finger}`, giant.Tips[finger])
		end
		local point = tip / 4 * Tune.GROWN * area * size
		tip = turn * point
		local at
		if since >= 0 then
			at = ground
				+ left * (Rule.GiantAt(since, area) - Tune.GOES_ON * area * (1 - (1 - past) ^ 2))
				+ UP * Tune.LIFTS * past * past
				- tip
		else
			local hangs = Vector3.new(ground.X, giant.Floor, ground.Z)
				+ left * Tune.HANGS_LEFT * area
				+ UP * (if isClose then Tune.HANGS_CLOSE else Tune.HANGS)
			if t < Tune.TOP then
				-- Flung over the top by its own haul: slower and slower, never still.
				local from = comingOut(giant, Tune.FREE, tear, left, by).Position
				local leaves = (from - comingOut(giant, Tune.FREE - 0.02, tear, left, by).Position) / 0.02
				local span = Tune.TOP - Tune.FREE
				at = bent((t - Tune.FREE) / span, span, from, hangs, leaves, left * 40)
			else
				-- And down by its weight, faster to the last: the points of its talons, coming across already.
				local span = GIANT.Hit - Tune.TOP
				local u = (t - Tune.TOP) / span
				local high = hangs
					+ giantTurn(way, left, through(Tune.TURNS, Tune.TOP), through(Tune.LEANS, Tune.TOP)) * point
				local to = ground + left * GIANT.Side * area
				at = bent(u, span, high, to, left * 40, -left * Tune.SWEEPS_IN)
				at = Vector3.new(at.X, high.Y + (to.Y - high.Y) * u ^ 2.1, at.Z) - tip
			end
		end
		frame = turn + at
	end
	if isClose and since < 0 then
		local near = Tune.EX.Close * 0.92
		local pull = near + (1 - near) * clear
		return frame.Rotation + eye + (frame.Position - eye) * pull, size * pull
	end
	return frame, size
end

local function burn(piece: TGiantPiece, isOn: boolean)
	if piece.IsBurning == isOn then return end
	piece.IsBurning = isOn
	for _, emitter in piece.Emitters do
		emitter.Enabled = isOn
	end
end

local function showPiece(piece: TGiantPiece, isShown: boolean)
	if piece.IsShown == isShown then return end
	piece.IsShown = isShown
	piece.Part.Transparency = if isShown then 0 else 1
	if not isShown then burn(piece, false) end
end

local function putGiantAway(giant: TGiant)
	giant.IsOut = false
	for index, piece in giant.Pieces do
		showPiece(piece, false)
		giant.Frames[index] = PARK
	end
	Workspace:BulkMoveTo(giant.Parts, giant.Frames, Enum.BulkMoveMode.FireCFrameChanged)
	for _, mark in giant.Sweeps do
		meleeStroke.Show(mark, false)
	end
end

-- Out of the tear: where the X was cut is where it all happens (the rule's too), wherever its holder goes.
local function startGiant(self: TFx, giant: TGiant)
	if giant.IsOut then putGiantAway(giant) end
	local cross = self.Cross
	giant.State = clawMotion.NewHand()
	giant.StartAt, giant.CallAt, giant.IsOut, giant.IsDown = giant.CallAt, -math.huge, true, false
	giant.Grown, giant.Hand = 0, 1
	giant.Scraped, giant.Burnt, giant.EmberAt = 0, 0, 0
	giant.Area = PassivesCore.Area(self.On.Gun)
	table.clear(giant.Lines)
	giant.Feet, giant.Way = self.Feet, self.Way
	if cross and cross.IsCut then
		giant.Feet, giant.Way = cross.Feet, cross.Way
	end
	local floor, color = self.On.FloorUnder(giant.Feet)
	giant.Floor, giant.FloorColor = floor.Y, color
	self.On.Sound("GiantFall")
end

-- A talon's point in the world and on the floor under it.
local function tipOf(giant: TGiant, frame: CFrame, finger: number): Vector3
	local own = clawMotion.TalonAt(giant.State, `Talon{finger}`, giant.Tips[finger])
	return frame * (own * Tune.GROWN * giant.Area * giant.Grown)
end

local function throwBricks(giant: TGiant, at: Vector3, way: Vector3, count: number)
	if #brickParts == 0 then return end
	local away = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	for _ = 1, thrownPieces.Allowed(bricks, count, away) do
		thrownPieces.Throw(
			bricks,
			brickParts[random:NextInteger(1, #brickParts)],
			giant.FloorColor,
			at + Vector3.new(random:NextNumber(-3, 3), 0.8, random:NextNumber(-3, 3)),
			way * random:NextNumber(14, 34)
				+ Vector3.new(random:NextNumber(-8, 8), random:NextNumber(26, 46), random:NextNumber(-8, 8)),
			giant.Floor
		)
	end
end

local function land(self: TFx, giant: TGiant, frame: CFrame)
	giant.IsDown = true
	local isClose = self.On.IsClose
	local left = leftOf(giant.Way)
	local middle = Vector3.zero
	for finger = 1, 4 do
		local tip = tipOf(giant, frame, finger)
		local on = Vector3.new(tip.X, giant.Floor, tip.Z)
		middle += on / 4
		giant.Lines[finger] = takeLine(self, on, -left, Tune.FURROW_WIDE, Tune.FURROW_LIFE)
		if finger % 2 == 1 then burst("Scrape", Tune.SCRAPE, on + UP * 0.6, UP, 1.2) end
	end
	burst("Fall", Tune.FALL, middle + UP * 0.8, UP, if isClose then 0.8 else 1.15)
	for index = 1, Tune.DUSTS do
		local turn = index / Tune.DUSTS * 2 * math.pi
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		burst("Dust", { Puffs = R(1) }, middle + out * 5 + UP * 0.4, out + UP * 0.08, 1)
	end
	throwBricks(giant, middle, -left, math.floor(Tune.BRICKS / 2))
	lit(self, middle + UP * 7, Tune.GIANT_LIGHT, Tune.GIANT_LIGHT_SECONDS)
	self.On.Sound("GiantRake")
	self.On.Answer(Tune.LANDS_KICK, Tune.LANDS_SHAKE, Tune.LANDS_ZOOM)
end

local function stepGiant(self: TFx, dt: number)
	local giant = self.Giant
	if not giant then return end
	if self.Clock >= giant.CallAt + GIANT.Out and giant.CallAt > -math.huge then startGiant(self, giant) end
	if not giant.IsOut then return end
	local t = self.Clock - giant.StartAt
	local ending = t - GIANT.Hit - GIANT.Seconds
	-- Open as it comes through, shut on the rim to haul, open again over the crowd, and hooked into the floor.
	local isShut = (t > Tune.HOOKED - 0.03 and t < Tune.FREE - 0.03) or (t > GIANT.Hit - 0.02 and ending < 0.06)
	clawMotion.PoseHand(
		giant.State,
		if isShut then "Hook" elseif ending >= 0.06 then "Rest" else "Spread",
		if ending >= 0.06 then 9 elseif t < Tune.FREE then 30 else 34,
		math.min(dt, 0.1)
	)
	local eye = Workspace.CurrentCamera.CFrame.Position
	local frame, grown = giantFrame(giant, t, eye, self.On.IsClose)
	local left = leftOf(giant.Way)

	-- What there is of its Hand: what has come through the tear, and what has not burnt yet.
	local count = #giant.Pieces
	local exposed = through(Tune.EXPOSED, t)
	local behind = Tune.LONG - Tune.AHEAD + Tune.KNUCKLES
	local hand = math.clamp((exposed - Tune.AHEAD + Tune.KNUCKLES) / behind, 0, 1)
	if ending > Tune.BURNS_FROM then
		local burnt = math.clamp((ending - Tune.BURNS_FROM) / Tune.BURNS_HAND, 0, 1)
		hand = 1 - burnt * burnt * (3 - 2 * burnt)
		if burnt < 1 and t - giant.EmberAt >= Tune.EMBERS_EVERY then
			giant.EmberAt = t
			local edge = (Tune.KNUCKLES - behind * hand) * Tune.GROWN * giant.Area
			burst(
				"Burn",
				Tune.BURN,
				frame * Vector3.new(random:NextNumber(-7, 7), random:NextNumber(-4, 4), -edge),
				UP - left * 0.5,
				if self.On.IsClose then 0.85 else 1
			)
		end
		local due = 0
		if burnt >= 1 then
			local gone = (ending - Tune.BURNS_FROM - Tune.BURNS_HAND) / Tune.BURNS_OVER
			due = math.min(2 + math.floor(gone * (count - 2) + 1), count)
		end
		while giant.Burnt < due do
			giant.Burnt += 1
			local piece = giant.Pieces[giant.Burnt]
			showPiece(piece, false)
			-- The Hand and its fire are embers already.
			if giant.Burnt > 2 then
				burst("Burn", Tune.BURN, piece.Part.Position, UP - left * 0.5, if self.On.IsClose then 0.85 else 1)
			end
		end
		if giant.Burnt >= count then
			putGiantAway(giant)
			return
		end
	end

	local size = giant.Area * grown
	local isSized = grown ~= giant.Grown or hand ~= giant.Hand
	giant.Grown, giant.Hand = grown, hand
	for index, piece in giant.Pieces do
		-- Its Hand and the fire in it are as long as what is out, held at the knuckles.
		local isHand = piece.Name == "Hand" or piece.Name == "Fire"
		local long = if isHand then math.max(hand, 0.04) else 1
		if isSized then piece.Part.Size = piece.Size * size * Vector3.new(long, 1, 1) end
		local isThrough = if isHand
			then hand > 0.04
			else exposed > Tune.AHEAD - (if clawMotion.IsTalon(piece.Name) then 1.25 else 0.7)
		if index <= giant.Burnt or not isThrough then
			giant.Frames[index] = PARK
			continue
		end
		if not piece.IsShown then
			showPiece(piece, true)
			if piece.Name == "Hand" then
				burst(
					"Burn",
					if self.On.IsClose then Tune.BIRTH_CLOSE else Tune.BIRTH,
					frame.Position,
					UP + left * 0.6,
					if self.On.IsClose then 0.5 else 1.1
				)
			end
		end
		-- By the eye its flames would be all there is to see of it.
		burn(piece, not self.On.IsClose or t > Tune.TOP)
		local center = piece.Center.Position
		if isHand then
			local knuckles = -Tune.KNUCKLES * Tune.GROWN
			center = Vector3.new(knuckles + (center.X - knuckles) * long, center.Y, center.Z)
		end
		local at = clawMotion.PieceAt(giant.State, piece.Name, frame, Tune.GROWN * size)
			* (CFrame.new(center * size) * piece.Center.Rotation)
		giant.Frames[index] = at
		local own, half =
			at:PointToObjectSpace(eye),
			piece.Part.Size / 2 + Vector3.one * (if self.On.IsClose and t < GIANT.Hit
				then Tune.LENS_CLOSE
				else Tune.LENS)
		local unseen = if math.abs(own.X) < half.X
				and math.abs(own.Y) < half.Y
				and math.abs(own.Z) < half.Z
			then 1
			else 0
		if piece.Part.LocalTransparencyModifier ~= unseen then piece.Part.LocalTransparencyModifier = unseen end
	end
	Workspace:BulkMoveTo(giant.Parts, giant.Frames, Enum.BulkMoveMode.FireCFrameChanged)

	if t < GIANT.Hit then return end
	if not giant.IsDown then land(self, giant, frame) end
	local since = t - GIANT.Hit
	local isRaking = since < GIANT.Seconds
	for finger = 1, 4 do
		local tip = tipOf(giant, frame, finger)
		local on = Vector3.new(tip.X, giant.Floor, tip.Z)
		local line = giant.Lines[finger]
		if line and line.WholeAt == math.huge then
			if isRaking then
				runLine(line, on)
			else
				line.WholeAt = self.Clock
			end
		end
		local mark = giant.Sweeps[finger]
		local start = if line then line.Ends[1].Position else on
		local ran = math.min(((on - start) * Vector3.new(1, 0, 1)).Magnitude, Tune.SWEEP_LONG)
		local thin = 1 - math.clamp((since - GIANT.Seconds) / 0.12, 0, 1)
		if not mark then continue end
		if thin <= 0 then
			meleeStroke.Show(mark, false)
			continue
		end
		local over = UP * (Tune.SWEEP_HIGH + math.max(tip.Y - giant.Floor, 0))
		sweepStrip(mark, on + left * ran + UP * 0.6, on + over, Tune.SWEEP_WIDE * thin * math.min(ran / 8, 1))
	end
	-- By the way it has gone, not by the clock: it slows.
	local gone = 0.5 - Rule.GiantAt(since, 1) / (2 * GIANT.Side)
	local due = math.min(math.floor(gone * Tune.SCRAPES), Tune.SCRAPES)
	while giant.Scraped < due do
		giant.Scraped += 1
		for finger = 1, 4 do
			local tip = tipOf(giant, frame, finger)
			local on = Vector3.new(tip.X, giant.Floor, tip.Z)
			if (finger + giant.Scraped) % 2 == 0 then
				burst("Scrape", Tune.SCRAPE, on + UP * 0.8, UP * 0.9 - left, if self.On.IsClose then 0.85 else 1)
			end
			-- The banks of its furrow, turned up as it goes by.
			if #slabParts > 0 and (finger + giant.Scraped) % 2 == 1 and random:NextNumber() < fxBudget.Share() then
				local bank = on + giant.Way * (if random:NextNumber() < 0.5 then -1 else 1) * 1.9
				brokenFloor.Push(
					slabs,
					slabParts[random:NextInteger(1, #slabParts)],
					giant.FloorColor,
					bank,
					on + UP * 3,
					0,
					Tune.SLAB_HOLD + random:NextNumber(0, 0.3)
				)
			end
		end
		if giant.Scraped % 2 == 0 then throwBricks(giant, tipOf(giant, frame, 2 + giant.Scraped % 3), -left, 2) end
	end
end

-- ================================================================ What it is told

function dragonClawFx.Swing(self: TFx, swing: { Kind: string, Count: number, Feet: Vector3, Way: Vector3 })
	self.Feet, self.Way = swing.Feet, swing.Way
	self.Side = Rule.Side(swing.Kind)
	if swing.Kind == "Giant" then
		if self.Giant then self.Giant.CallAt = self.Clock end
		local cross = self.Cross or newCross()
		self.Cross = cross
		if cross then
			for hand, own in cross.Cuts do
				readyCut(own, hand)
			end
			cross.CutAt, cross.IsCut = self.Clock + RuleTune.CLAWS.Cross.Hit, false
		end
		fxLater.Add(self.Calls, self.Clock + Tune.PALM_AT, function()
			local isClose = self.On.IsClose
			for _, name in Tune.FIRES do
				local fire = self.On.Piece(name)
				if not fire then continue end
				burst(
					"Palm",
					if isClose then Tune.PALM_CLOSE else Tune.PALM,
					fire.Position,
					self.Way * 0.4 + UP,
					if isClose then Tune.CLOSE_PALM else 0.8
				)
			end
		end)
		return
	end
	local slash = table.remove(self.Spare) or newSlash()
	if not slash then return end
	slash.Kind, slash.HitAt, slash.Feet = swing.Kind, self.Clock + Rule.HitAfter(swing.Kind), nil
	slash.Area = PassivesCore.Area(self.On.Gun)
	readyCut(slash.Cut, if swing.Kind == "Right" then 2 else 1)
	self.Slashes[#self.Slashes + 1] = slash
end

function dragonClawFx.Blow(self: TFx, blow: { Kind: string, Feet: Vector3, Way: Vector3, HasBody: boolean })
	if blow.Kind == "Giant" then return end
	local slash: TSlash? = nil
	for _, own in self.Slashes do
		-- The oldest still in the hand.
		if not own.Feet then
			slash = own
			break
		end
	end
	if not slash then return end
	slash.Feet, slash.Way, slash.HitAt = blow.Feet, blow.Way, self.Clock
	lit(self, blow.Feet + blow.Way * 9 + UP * 4, Tune.LIGHT, Tune.LIGHT_SECONDS)
end

function dragonClawFx.Bite(self: TFx, bite: any)
	local isKill = bite.IsKill
	-- A crowd's bites are what fills a phone's budget: fewer of them there, each as whole.
	local share = math.min(fxBudget.Share(), 1)
	if bite.Index > Tune.NONE * share * (if isKill then 1 else share) then return end
	local left = leftOf(self.Way)
	local side = self.Side
	local along = if bite.Kind == "Giant"
		then -left + UP * 0.5
		elseif side == 0 then self.Way * 0.8 - UP
		else left * side + self.Way * 0.45 - UP * 0.25
	local toEye = Workspace.CurrentCamera.CFrame.Position - bite.At
	local at = bite.At + toEye.Unit * math.min(bite.Radius or 1, toEye.Magnitude * 0.4)
	local size = if self.On.IsClose then Tune.CLOSE_CUT else 1
	local isFew = bite.Index > Tune.FULL * share * share
	burst(
		"Cut",
		if isFew then Tune.CUT_REST else Tune.CUT,
		at,
		along,
		size * math.min(math.sqrt(bite.Radius or 1), 1.8)
	)
	if isKill then burst("Burnt", if isFew then Tune.BURNT_REST else Tune.BURNT, bite.At, along + UP * 0.9, size) end
end

function dragonClawFx.Told(_self: TFx, _code: number, _value: number, _spot: Vector3?) end

-- ================================================================ A frame

local function stepHand(self: TFx, frame: any)
	local charge = frame.State.Charge or 0
	local first = self.Seam[1]
	local worn = if first then first.Parent else nil
	-- With its holder hidden (the Dragon Form, a scene) nothing burns where the hand was.
	local isHidden = worn ~= nil and worn:IsA("BasePart") and worn.LocalTransparencyModifier >= 1
	if charge ~= self.Charge or isHidden ~= self.IsHidden then
		if charge ~= self.Charge and charge == clawMotion.Tune.RAKES then self.On.Sound("Full") end
		self.Charge, self.IsHidden = charge, isHidden
		for _, emitter in self.Seam do
			emitter.Rate = Tune.SEAM_RATE
				* math.max(charge, Tune.SEAM_REST)
				* (if emitter.Name == "Smoke" then 0.4 else 1)
				* math.min(fxBudget.Share() * 1.4, 1)
			emitter.Enabled = not isHidden
		end
	end
	local struck = frame.State.Stance.Sparks
	if struck ~= self.Struck then
		-- A new count of sixteen is no spark (clawStance).
		local talon = if struck % 16 > 0 and not isHidden then self.On.Piece("Talon1") else nil
		self.Struck = struck
		if talon then
			burst(
				"Crumble",
				Tune.SPARK,
				talon.CFrame * (talon.Size * Tune.TIP),
				UP * 0.6 - self.Way * 0.3,
				if self.On.IsClose then Tune.SPARK_CLOSE else Tune.SPARK_SIZE
			)
		end
	end
	local rightCuts, leftCuts = clawMotion.Cuts(frame.State)
	local newest, cross = self.Slashes[#self.Slashes], self.Cross
	if frame.State.Kind == "Giant" then
		if cross and self.Clock < cross.CutAt then
			if rightCuts then trace(self, cross.Cuts[1]) end
			if leftCuts then trace(self, cross.Cuts[2]) end
		end
	elseif newest and not newest.Feet and (if newest.Cut.Hand == 1 then rightCuts else leftCuts) then
		trace(self, newest.Cut)
	end
	for hand, trails in self.Trails do
		-- The talons' own trails are the X's alone.
		local isCutting = frame.State.Kind == "Giant" and (if hand == 1 then rightCuts else leftCuts)
		if isCutting == self.Cutting[hand] then continue end
		self.Cutting[hand] = isCutting
		for _, trail in trails do
			trail.Enabled = isCutting
		end
	end
	local flash = self.Flash
	if flash and flash.Enabled then
		local left = 1 - (self.Clock - self.FlashAt) / self.FlashSeconds
		flash.Enabled = left > 0
		if left > 0 then flash.Brightness = self.FlashPeak * left end
	end
end

function dragonClawFx.Step(self: TFx, frame: any)
	self.Clock += frame.Dt
	self.Feet, self.Way, self.Held = frame.Feet, frame.Way, frame.Held
	fxLater.Step(self.Calls, self.Clock)
	local eye = Workspace.CurrentCamera.CFrame.Position
	-- The hand first: its cuts end at the talons, not a frame behind them.
	stepHand(self, frame)
	for index = #self.Slashes, 1, -1 do
		local slash = self.Slashes[index]
		if not stepSlash(self, slash, eye) then continue end
		table.remove(self.Slashes, index)
		self.Spare[#self.Spare + 1] = slash
	end
	stepLines(self)
	stepCross(self, eye)
	stepGiant(self, frame.Dt)
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function dragonClawFx.EndFrame(timeScale: number)
	kitLayers.SetTimeScale(kit, timeScale)
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(dragonClawFx)
