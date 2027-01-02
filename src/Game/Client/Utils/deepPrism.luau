-- The crystals the deep giants stand in the floor, and light turns in: thrown, struck in, standing, losing chunks with their health, alight as the light is on
-- its way to them, and burst. The game's own crystal (Assets/effects/core/style/shattered/prism): what it has lost is its shape, what is in it is its light, and
-- nothing is ever drawn on it. A look is a loose part of its own (a shape, violet or with light in it), one of them there at a time, so what it glows with may be
-- written; a crystal in a giant's hand, or hung in the air, is one of them carried (Carry).
local Workspace = game:GetService("Workspace")
local coreGiantFloor = require(script.Parent.coreGiantFloor)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local Sight = require(script.Parent.coreLava.Engine.Sight)
local breakerRay = require(script.Parent.breakerRay)
local creatureFx = require(script.Parent.creatureFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local deepPrism = {}

local UP = Vector3.yAxis
local numbers = creatureFx.Numbers
local VIOLET = coreGiantLayers.VIOLET
-- The light that stands in one: his white-gold; the one to break is a rose none of the rest is.
local LIGHT = table.freeze({
	Pale = Color3.fromRGB(255, 244, 214),
	Gold = Color3.fromRGB(255, 190, 76),
	Rose = Color3.fromRGB(255, 150, 246),
})

local Tune = table.freeze({
	-- His Ray's charge: from its line on the floor to the light in it.
	CHARGE = 2.6,
	-- How high it stands, how high in it light turns, and how far off upright it may lean (radians).
	TALL = 13,
	TURNS = 5.5,
	LEAN = 0.09,
	-- Its flight bends over a straight one by this much a stud.
	ARC = 0.16,
	-- Struck in, it rings: radians, turns a second, how fast that dies.
	RING = 0.11,
	RING_HZ = 9,
	RING_DIES = 5,
	-- It flies foot first, turned so within this share of its flight, and is upright again from this share of it on.
	TURNED = 0.22,
	UPRIGHT = 0.8,
	-- Hit, it shivers this much; about to burn, it shakes, more and more, and a chip flies off it so often.
	SHIVER = 0.035,
	SHAKES = 0.022,
	SHAKE_HZ = 17,
	CHIPS = NumberRange.new(0.12, 0.42),
	-- Left with less than each of these shares of its health, it loses chunks (Hurt1, Hurt2) and leans this much further.
	LOSES = table.freeze({ 0.67, 0.34 }),
	LOSES_LEANS = 0.05,
	-- Its own light at rest, with light in it, and what waiting to burn adds: written in steps.
	GLOW = 1,
	LIT = 0.9,
	LIT_MORE = 0.9,
	GLOW_STEP = 0.1,
	-- All of it white for a moment, inside out (crystalWhite): struck, as light comes into it or goes, and the most the weak one's rose stands on it; how fast
	-- that goes (a share a second), in how many steps it is written, and how much bigger than the stone it is.
	WHITE_HIT = 0.5,
	WHITE_LIT = 1,
	ROSE = 0.42,
	WHITE_GOES = 5,
	-- Struck into the floor it is white for one look and no more, and so many of its stones fly.
	WHITE_SNAPS = 34,
	FLIES = 7,
	WHITE_STEPS = 12,
	WHITE_GROWN = 1.03,
	-- The light that stands over the one to break, to be seen from the whole arena.
	SHAFT = 30,
	SHAFT_WIDE = 6.5,
	-- Lit by the ray in it, it crackles so often.
	CRACKLE = 0.09,
	-- The weak one's pulses a second.
	PULSE_HZ = 1.6,
	TRAIL = 0.24,
	-- It breaks into so many pieces, with so many of them all together about.
	THROWN = 7,
	PIECES = 26,
})

-- What is not there lies here; and where a crystal turns as it flies or is carried, over its foot.
local AWAY = CFrame.new(0, -400, 0)
local MIDDLE = CFrame.new(0, Tune.TURNS, 0)

type TState = "Gone" | "Flying" | "Standing" | "Carried"
-- A shape of it, and whether light is in it.
type TShape = "Whole" | "Hurt1" | "Hurt2"
type TLook = string
type TPrism = {
	-- The one that is there, out of its looks (each built as it is first worn).
	Part: BasePart,
	Look: TLook,
	Looks: { [TLook]: BasePart },
	Whites: { [TShape]: BasePart },
	-- The white over it: how much of it there is, what was last written of it, and in which colour.
	White: BasePart?,
	Whiteness: number,
	WhiteWritten: number,
	-- Its foot, as it was last put.
	Foot: CFrame,
	Trails: { Trail },
	TrailTops: { Attachment },
	TrailFeet: { Attachment },
	Shaft: Beam,
	Tip: Attachment,
	Top: Attachment,
	Draw: ParticleEmitter,
	State: TState,
	From: Vector3,
	To: Vector3,
	StartsAt: number,
	Flight: number,
	Rest: CFrame,
	-- How it was turned as it was let go.
	LetGo: CFrame?,
	Lean: CFrame,
	OnLand: ((at: Vector3) -> ())?,
	-- What share of its health is left, how many times that has cost it chunks, and when it was last struck.
	Left: number,
	Lost: number,
	StruckAt: number,
	RungAt: number,
	-- What gives way while it stands between the eye and its player.
	Seen: Sight.TGroup?,
	-- How much light is in it and is wanted to be, and what was last written of it.
	Lit: number,
	Wants: number,
	Written: number,
	IsLit: boolean,
	IsRay: boolean,
	IsWeak: boolean,
	CrackleAt: number,
	IsStill: boolean,
	-- For how long it has blazed (seconds of the charge, and of how many), and when the next chip flies off it.
	BlazeFrom: number,
	BlazeFor: number,
	ChipsAt: number,
}

local prisms: { [any]: TPrism } = {}
local spare: { TPrism } = {}
-- The stones it is made of, by their names in the place without "Deep" (Whole, WholeLit, Hurt1, ... each with its pivot at the foot), and those it throws.
local templates: { [string]: BasePart } = {}
local PIECES = { "Piece1", "Piece2", "Piece3", "Piece4", "Piece5" }
local CHUNKS: { [number]: { string } } = { { "Chunk1" }, { "Chunk2", "Chunk3" } }
local CHIPS = { "Chunk1", "Chunk2", "Chunk3" }
local pieces: thrownPieces.TPool? = nil
local clock = 0
local random = Random.new()

-- `models` holds its stones (ReplicatedStorage.Models.CoreGiant's Deep...). Nothing is drawn of any crystal until they are there; asked twice, nothing happens.
function deepPrism.Make(models: Instance?)
	if templates.Whole or not models then return end
	for _, part in models:GetChildren() do
		if part:IsA("BasePart") and string.sub(part.Name, 1, 4) == "Deep" then
			templates[string.sub(part.Name, 5)] = part
		end
	end
end

local function stone(like: BasePart): BasePart
	local part = like:Clone()
	part.Name = "DeepPrism"
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = true
	part.Transparency = 0
	part.CFrame = AWAY
	part.Parent = Workspace
	return part
end

-- The stone of that look, built as it is first worn; the whole one where the place has none.
local function lookOf(prism: TPrism, look: TLook): BasePart
	local known = prism.Looks[look]
	if known then return known end
	local made = stone(templates[look] or templates.Whole)
	prism.Looks[look] = made
	return made
end

local function build(): TPrism
	local part = stone(templates.Whole)
	-- One thick streak behind it and its glow (the Crystal T-Rex's thrown ones).
	local trails, trailTops, trailFeet = {}, {}, {}
	for index, look in
		{
			{ 1.9, creatureFx.Ramp(VIOLET.Hue, VIOLET.Deep), 0.25, 1.3 },
			{ 1, creatureFx.Ramp(VIOLET.Pale, VIOLET.Hue), 0.8, 1 },
		}
	do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = Workspace.Terrain, Workspace.Terrain
		a.Position, b.Position = AWAY.Position, AWAY.Position + UP * look[1]
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Color = look[2]
		trail.LightEmission = look[3]
		trail.LightInfluence = 0
		trail.Transparency = numbers({ 0, 0.25, 0.5, 0.55, 1, 1 })
		trail.WidthScale = NumberSequence.new(1, 0.15)
		trail.Lifetime = Tune.TRAIL * look[4]
		trail.MinLength = 0.5
		trail.Enabled = false
		trail.Parent = a
		trails[index], trailTops[index], trailFeet[index] = trail, a, b
	end
	local tip, top = Instance.new("Attachment"), Instance.new("Attachment")
	tip.Parent, top.Parent = Workspace.Terrain, Workspace.Terrain
	local shaft = Instance.new("Beam")
	shaft.Name = "Shaft"
	shaft.Attachment0, shaft.Attachment1 = tip, top
	shaft.FaceCamera = true
	shaft.Segments = 1
	shaft.Texture = breakerRay.GLOW
	shaft.TextureMode = Enum.TextureMode.Stretch
	shaft.TextureSpeed = 0
	shaft.Width0, shaft.Width1 = Tune.SHAFT_WIDE, Tune.SHAFT_WIDE * 0.5
	shaft.Transparency = numbers({ 0, 0.35, 0.4, 0.62, 1, 1 })
	shaft.LightEmission = 1
	shaft.LightInfluence = 0
	shaft.Brightness = 1.4
	shaft.Enabled = false
	shaft.Parent = tip
	-- What comes up off one that is to be broken.
	local draw = creatureFx.NewEmitter("Draw", creatureFx.SPRITES.BLOCK, part)
	draw.Shape = Enum.ParticleEmitterShape.Box
	draw.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	draw.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	draw.EmissionDirection = Enum.NormalId.Top
	draw.SpreadAngle = Vector2.new(24, 24)
	draw.Lifetime = NumberRange.new(0.7, 1.2)
	draw.Speed = NumberRange.new(3, 8)
	draw.Acceleration = Vector3.new(0, 9, 0)
	draw.Size = numbers({ 0, 0.3, 0.3, 0.9, 1, 0 })
	draw.LightEmission = 0.7
	draw.Brightness = 1.5
	tip.WorldPosition = AWAY.Position
	top.WorldPosition = AWAY.Position + UP * Tune.SHAFT
	return {
		Part = part,
		Look = "Whole",
		Looks = { Whole = part },
		Whites = {},
		White = nil,
		Whiteness = 0,
		WhiteWritten = 0,
		Foot = AWAY,
		Trails = trails,
		TrailTops = trailTops,
		TrailFeet = trailFeet,
		Shaft = shaft,
		Tip = tip,
		Top = top,
		Draw = draw,
		State = "Gone",
		From = Vector3.zero,
		To = Vector3.zero,
		StartsAt = 0,
		Flight = 1,
		Rest = CFrame.identity,
		LetGo = nil,
		Lean = CFrame.identity,
		OnLand = nil,
		Left = 1,
		Lost = 0,
		StruckAt = -100,
		RungAt = -100,
		Seen = nil,
		Lit = 0,
		Wants = 0,
		Written = -1,
		IsLit = false,
		IsRay = false,
		IsWeak = false,
		CrackleAt = 0,
		IsStill = false,
		BlazeFrom = 0,
		BlazeFor = 0,
		ChipsAt = 0,
	}
end

local function shapeOf(prism: TPrism): TShape
	return if prism.Lost == 0 then "Whole" elseif prism.Lost == 1 then "Hurt1" else "Hurt2"
end

-- Its foot at `foot`.
local function put(prism: TPrism, foot: CFrame)
	prism.Foot = foot
	prism.Part.CFrame = foot * prism.Part.PivotOffset:Inverse()
	local white = prism.White
	if white then white.CFrame = prism.Part.CFrame end
end

-- What it has lost and whether light is in it: that look is there now, in the other's place.
local function wear(prism: TPrism)
	local shape = shapeOf(prism)
	local look = if prism.IsLit then `{shape}Lit` else shape
	if prism.Look == look then return end
	local was, now = prism.Part, lookOf(prism, look)
	prism.Look, prism.Part, prism.Written = look, now, -1
	if was == now then return end
	was.CFrame = AWAY
	put(prism, prism.Foot)
	prism.Draw.Parent = now
	-- As see-through as the one before it was.
	local seen = prism.Seen
	if not seen then return end
	local item = seen.Items[1]
	nearView.Write(was, 0)
	item.Parts = { now }
	nearView.Write(now, item.Faded)
end

-- At least `level` of it white from now on, in `color`: it settles by itself.
local function whiten(prism: TPrism, level: number, color: Color3)
	local shape = shapeOf(prism)
	local white = prism.Whites[shape]
	if not white then
		local made = stone(templates[shape] or templates.Whole)
		made:ClearAllChildren()
		made.Name = "DeepPrismWhite"
		made.Material = Enum.Material.Neon
		made.CastShadow = false
		made.Transparency = 1
		made.Size *= Tune.WHITE_GROWN
		prism.Whites[shape] = made
		white = made
	end
	if prism.White ~= white then
		if prism.White then
			prism.White.CFrame, prism.White.Transparency = AWAY, 1
		end
		prism.White, prism.WhiteWritten = white, 0
		white.CFrame = prism.Part.CFrame
	end
	if white.Color ~= color then white.Color = color end
	prism.Whiteness = math.max(prism.Whiteness, level)
end

local function settle(prism: TPrism, dt: number)
	local white = prism.White
	if not white or (prism.Whiteness == 0 and prism.WhiteWritten == 0) then return end
	local goes = if clock - prism.RungAt < 0.12 then Tune.WHITE_SNAPS else Tune.WHITE_GOES
	prism.Whiteness *= math.exp(-goes * dt)
	if prism.Whiteness < 0.03 then prism.Whiteness = 0 end
	local shown = math.ceil(prism.Whiteness * Tune.WHITE_STEPS) / Tune.WHITE_STEPS
	if shown == prism.WhiteWritten then return end
	prism.WhiteWritten = shown
	white.Transparency = 1 - shown
	if shown == 0 then
		white.CFrame = AWAY
		prism.White = nil
	end
end

local function unseen(prism: TPrism)
	local seen = prism.Seen
	if not seen then return end
	prism.Seen = nil
	Sight.Remove(seen)
	if seen.Items[1].Faded == 0 then return end
	for _, part in seen.Items[1].Parts do
		nearView.Write(part, 0)
	end
end

-- It stands: as cover it goes half see-through at most, whatever it looks like by then. The light over it stays, or the one to break would be lost.
local function watch(prism: TPrism)
	unseen(prism)
	local parts = { prism.Part }
	prism.Seen = Sight.One(parts, prism.Rest.Position + UP * Tune.TALL / 2, prism.Part.Size.X / 2, Sight.COVER, 0)
end

local function take(id: any): TPrism?
	if not templates.Whole then return nil end
	local prism = prisms[id] or table.remove(spare) or build()
	prisms[id] = prism
	prism.Left, prism.Lost, prism.StruckAt = 1, 0, -100
	prism.Wants, prism.IsRay, prism.IsWeak, prism.IsStill = 0, false, false, false
	unseen(prism)
	prism.StartsAt, prism.BlazeFor, prism.IsLit = clock, 0, false
	wear(prism)
	return prism
end

local function trailing(prism: TPrism, isOn: boolean)
	for _, trail in prism.Trails do
		if isOn then trail:Clear() end
		trail.Enabled = isOn
	end
end

-- Its foot on the floor at `at`: each stands turned and leaning a little its own way.
local function plant(prism: TPrism, at: Vector3)
	local lean = random:NextNumber(0, 2 * math.pi)
	prism.Lean = CFrame.Angles(math.cos(lean) * Tune.LEAN, 0, math.sin(lean) * Tune.LEAN)
	prism.Rest = CFrame.new(at) * CFrame.Angles(0, random:NextNumber(0, 2 * math.pi), 0)
end

local function standing(prism: TPrism): CFrame
	local further = prism.Lost * Tune.LOSES_LEANS
	return prism.Rest * prism.Lean * CFrame.Angles(further, 0, further * 0.6)
end

-- Thrown from `start` at the floor at `at`, there in `flight` seconds: foot first, turning so out of how it was carried.
function deepPrism.Throw(id: any, start: Vector3, at: Vector3, flight: number, onLand: ((at: Vector3) -> ())?)
	local held = prisms[id]
	local turned = if held and held.State == "Carried" then held.Rest.Rotation else nil
	local prism = take(id)
	if not prism then return end
	prism.LetGo = turned
	prism.From, prism.To, prism.Flight, prism.OnLand = start, at, flight, onLand
	prism.State = "Flying"
	plant(prism, at)
	trailing(prism, true)
end

-- Standing there already, as a client that comes in late finds it.
function deepPrism.Stand(id: any, at: Vector3)
	local prism = take(id)
	if not prism then return end
	plant(prism, at)
	prism.State, prism.StartsAt = "Standing", clock - 10
	watch(prism)
end

-- In a hand, or hung in the air, from now on: its middle at `at`, its point the way that looks up (each frame).
function deepPrism.Carry(id: any, at: CFrame)
	local prism = prisms[id] or take(id)
	if not prism then return end
	unseen(prism)
	prism.State = "Carried"
	prism.Rest = at
end

-- Where a ray turns in it: nil when there is none.
function deepPrism.Middle(id: any): Vector3?
	local prism = prisms[id]
	if not prism or prism.State == "Flying" then return nil end
	return if prism.State == "Carried" then prism.Rest.Position else prism.Rest.Position + UP * Tune.TURNS
end

local function stow(prism: TPrism)
	prism.State = "Gone"
	unseen(prism)
	prism.Wants, prism.Lit, prism.BlazeFor, prism.Lost, prism.IsLit = 0, 0, 0, 0, false
	wear(prism)
	if prism.White then
		prism.White.CFrame, prism.White.Transparency = AWAY, 1
	end
	prism.White, prism.Whiteness, prism.WhiteWritten = nil, 0, 0
	put(prism, AWAY)
	prism.Written = -1
	prism.Draw.Enabled = false
	trailing(prism, false)
	prism.Shaft.Enabled = false
end

-- The one that stands within `within` studs of `at` on the floor, the nearest: nil when there is none.
function deepPrism.Near(at: Vector3, within: number): any
	local nearest, found = within, nil
	for id, prism in prisms do
		if prism.State ~= "Standing" then continue end
		local far = ((prism.Rest.Position - at) * Vector3.new(1, 0, 1)).Magnitude
		if far < nearest then
			nearest, found = far, id
		end
	end
	return found
end

-- Every one that stands now, put into `into`.
function deepPrism.Standing(into: { any })
	table.clear(into)
	for id, prism in prisms do
		if prism.State == "Standing" then table.insert(into, id) end
	end
end

-- The weak one's middle, while there is one.
function deepPrism.WeakAt(): Vector3?
	for id, prism in prisms do
		if prism.IsWeak then return deepPrism.Middle(id) end
	end
	return nil
end

-- What was thrown as `was` is known as `id` from now on: the server gives it a body, and that a number of its own, as it lands.
function deepPrism.Name(was: any, id: any)
	local prism = prisms[was]
	if not prism or was == id then return end
	prisms[was] = nil
	local there = prisms[id]
	if there then
		stow(there)
		table.insert(spare, there)
	end
	prisms[id] = prism
end

local function tipOf(prism: TPrism): Vector3
	return prism.Foot * Vector3.new(0, Tune.TALL - 0.6, 0)
end

-- `names` of its stones thrown out of where they were as it stood at `foot`, `out` studs a second at most, `count` of them (over again if there are fewer).
local function throwStones(foot: CFrame, names: { string }, isLit: boolean, count: number, out: number, up: number)
	local kept = pieces or thrownPieces.NewPool("DeepPieces", Tune.PIECES)
	pieces = kept
	local begin = random:NextInteger(0, #names - 1)
	for index = 1, thrownPieces.Allowed(kept, count, creatureFx.DistanceTo(foot.Position)) do
		local name = names[(begin + index) % #names + 1]
		local piece = if isLit then templates[`{name}Lit`] or templates[name] else templates[name]
		if not piece then continue end
		-- Where it was in the whole: thrown away from its middle.
		local at = (foot * piece.PivotOffset:Inverse()).Position
		local off = (at - foot.Position) * Vector3.new(1, 0, 1)
		local turn = index / count * 2 * math.pi + random:NextNumber(-0.5, 0.5)
		local way = if off.Magnitude > 0.9 then off.Unit else Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			kept,
			piece,
			nil,
			at,
			way * out * random:NextNumber(0.5, 1) + UP * up * random:NextNumber(0.5, 1),
			foot.Y
		)
	end
end

-- Light goes into it, or out of it: white from edge to edge as it does.
local function light(prism: TPrism, isLit: boolean)
	if prism.IsLit == isLit then return end
	prism.IsLit, prism.IsStill = isLit, false
	whiten(prism, if isLit then Tune.WHITE_LIT else Tune.WHITE_HIT, LIGHT.Pale)
	wear(prism)
end

-- Struck, `left` of its health left (0 to 1), at `at`.
function deepPrism.Hurt(id: any, left: number, at: Vector3?)
	local prism = prisms[id]
	if not prism or prism.State == "Flying" then return end
	prism.Left, prism.StruckAt, prism.IsStill = left, clock, false
	local lost = 0
	for _, share in Tune.LOSES do
		if left < share then
			lost += 1
		end
	end
	if lost <= prism.Lost then return end
	-- The very chunks it is without from now on, and those of a blow it skipped.
	for index = prism.Lost + 1, lost do
		throwStones(prism.Foot, CHUNKS[index], prism.IsLit, #CHUNKS[index], 16, 24)
	end
	prism.Lost = lost
	whiten(prism, Tune.WHITE_HIT, LIGHT.Pale)
	wear(prism)
	local from = at or prism.Foot * Vector3.new(0, if lost == 1 then 9.5 else 10.5, 0)
	coreGiantFx.Shatter(from, UP, 0.7)
	creatureFx.Shake(from, 0.4, 50)
end

-- The light that comes into it at `middle`, or turns in it.
local function catches(middle: Vector3)
	coreGiantLayers.Throw(
		middle,
		UP,
		{ { "FireCore", 1 }, { "FireGlow", 1 }, { "FireStreaks", 8 }, { "FireChips", 9 } }
	)
end

-- It blazes for `seconds`: the one the light comes to first, as long as it can be broken. Light in it where every other is violet, a light standing over it,
-- shaking harder and harder with chips flying off it. 0: it is over; nil: as long as his Ray's charge.
function deepPrism.Blaze(id: any, charge: number?)
	local prism = prisms[id]
	if not prism then return end
	local seconds = charge or Tune.CHARGE
	local isOn = seconds > 0
	if not isOn and prism.BlazeFor == 0 then return end
	prism.Wants, prism.IsStill = if isOn then 1 else 0, false
	prism.BlazeFrom, prism.BlazeFor, prism.ChipsAt = clock, seconds, clock
	light(prism, isOn)
	local middle = if isOn then deepPrism.Middle(id) else nil
	if middle then catches(middle) end
end

-- The ray is in it, or out of it.
function deepPrism.Ray(id: any, isIn: boolean)
	local prism = prisms[id]
	if not prism or prism.IsRay == isIn then return end
	prism.IsRay, prism.IsStill, prism.CrackleAt = isIn, false, clock
	light(prism, isIn or prism.Wants > 0)
	if not isIn then return end
	local middle = deepPrism.Middle(id)
	if middle then catches(middle) end
end

-- Struck into the floor by the hand that carries it: white from end to end for a moment, and it rings.
function deepPrism.Ring(id: any)
	local prism = prisms[id]
	if not prism then return end
	prism.StruckAt, prism.RungAt = clock, clock
	whiten(prism, Tune.WHITE_LIT, LIGHT.Pale)
	-- Chips off its foot, thrown out low and wide.
	local foot = prism.Rest * MIDDLE:Inverse()
	throwStones(foot, CHIPS, false, math.round(Tune.FLIES * math.max(fxBudget.Share(), 0.4)), 34, 40)
end

-- Light runs over it from outside, `level` of it (0 to 1), and is gone again.
function deepPrism.Catch(id: any, level: number)
	local prism = prisms[id]
	if prism then whiten(prism, level, LIGHT.Pale) end
end

-- It holds light, and nothing stands over it: it is not the one to break.
function deepPrism.Glow(id: any, isOn: boolean)
	local prism = prisms[id]
	if not prism or prism.IsWeak or prism.BlazeFor > 0 or (prism.Wants > 0) == isOn then return end
	prism.Wants, prism.IsStill = if isOn then 0.6 else 0, false
	light(prism, isOn or prism.IsRay)
end

-- The one that is to be broken of all that are lit: it stays violet and pulses, with the light over it.
function deepPrism.Weak(id: any, isWeak: boolean)
	local prism = prisms[id]
	if not prism or prism.IsWeak == isWeak then return end
	-- One linked with the rest already holds light: it is violet now.
	if isWeak and prism.BlazeFor == 0 then deepPrism.Glow(id, false) end
	prism.IsWeak, prism.IsStill = isWeak, false
end

-- Broken: all of it, at once. `isBlazing` with the light that was in it.
function deepPrism.Burst(id: any)
	local prism = prisms[id]
	if not prism then return end
	prisms[id] = nil
	local middle, up = prism.Foot * Vector3.new(0, Tune.TURNS, 0), prism.Foot.UpVector
	local foot = prism.Foot
	local wasLit = prism.IsLit
	stow(prism)
	table.insert(spare, prism)
	throwStones(foot, PIECES, wasLit, Tune.THROWN, 30, 34)
	creatureFx.Shake(middle, 0.8, 60)
	coreGiantFx.Flash(middle, if wasLit then 0.8 else 0.5, 44, 0.4, not wasLit)
	if wasLit then
		-- All of it light, and gone before what it does to him.
		coreGiantLayers.Throw(middle, UP, {
			{ "FireCore", 1 },
			{ "FireBars", 9 },
			{ "FireGlow", 1 },
			{ "FireStreaks", 14 },
			{ "FireChips", 16 },
			{ "Embers", 8 },
		})
	end
	coreGiantFx.Shatter(middle, UP, if wasLit then 0.9 else 1.5)
	coreGiantFx.Shatter(middle + up * 4, UP, 0.7)
end

function deepPrism.Clear()
	for _, prism in prisms do
		stow(prism)
		table.insert(spare, prism)
	end
	table.clear(prisms)
end

local function land(prism: TPrism)
	prism.State, prism.StartsAt = "Standing", clock
	trailing(prism, false)
	watch(prism)
	local at = prism.To
	local color, floor = coreGiantGround.At(at + UP * 2)
	local on = floor or at
	coreGiantFloor.Jump(on, 5, 0.9)
	coreGiantFx.Palm(on, color, 0.8)
	coreGiantFx.Shatter(on + UP * 1.5, UP, 0.8)
	creatureFx.Shake(on, 0.7, 60)
	if prism.OnLand then prism.OnLand(on) end
end

local function shine(prism: TPrism, dt: number)
	local wants = if prism.IsRay then 1 else prism.Wants
	prism.Lit += (wants - prism.Lit) * (1 - math.exp(-dt * (if wants > prism.Lit then 14 else 6)))
	if math.abs(wants - prism.Lit) < 0.01 then prism.Lit = wants end
	-- A pulse comes quickly and goes slowly, as a heart's.
	local beat = if prism.IsWeak then (1 - (clock * Tune.PULSE_HZ) % 1) ^ 2 else 0
	if prism.IsWeak and beat > 0.2 then whiten(prism, beat * Tune.ROSE, LIGHT.Rose) end
	settle(prism, dt)
	local glow = if prism.IsLit
		then Tune.LIT + Tune.LIT_MORE * prism.Lit * (0.86 + 0.14 * math.sin(clock * 23))
		else Tune.GLOW + beat
	glow = math.round(glow / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if glow ~= prism.Written then
		prism.Written = glow
		local surface = prism.Part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then surface.EmissiveStrength = glow end
	end
	-- The light stands over the one to break alone: over any other it would send them to shoot that.
	local isOn = prism.BlazeFor > 0 or prism.IsWeak
	if isOn == prism.Shaft.Enabled then return end
	local color = ColorSequence.new(if prism.IsWeak then LIGHT.Rose else LIGHT.Gold)
	prism.Shaft.Color, prism.Draw.Color =
		color,
		if prism.IsWeak
			then creatureFx.Ramp(VIOLET.Pale, LIGHT.Rose, VIOLET.Hue)
			else creatureFx.Ramp(LIGHT.Pale, LIGHT.Gold)
	prism.Shaft.Enabled = isOn
	prism.Draw.Rate = 16 * fxBudget.Share()
	prism.Draw.Enabled = isOn
end

-- How it is turned `u` of the way through its flight, going along `way`: foot first, out of how it was held and into how it will stand.
local function flying(prism: TPrism, u: number, way: Vector3): CFrame
	local up = -way.Unit
	local side = up:Cross(if math.abs(up.Y) > 0.95 then Vector3.xAxis else UP).Unit
	local dart = CFrame.fromMatrix(Vector3.zero, side, up)
	local held = prism.LetGo
	if held and u < Tune.TURNED then
		local v = u / Tune.TURNED
		return held:Lerp(dart, v * v * (3 - 2 * v))
	end
	if u <= Tune.UPRIGHT then return dart end
	local v = (u - Tune.UPRIGHT) / (1 - Tune.UPRIGHT)
	return dart:Lerp(standing(prism).Rotation, v * v)
end

-- Once a frame, `dt` of the enemies' time. Seen through by Sight, which Giant steps.
function deepPrism.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	if pieces then thrownPieces.Step(pieces, creatureFx.Pace()) end
	for _, prism in prisms do
		shine(prism, dt)
		local since = clock - prism.StartsAt
		if prism.State == "Flying" then
			local u = since / prism.Flight
			if u >= 1 then
				land(prism)
				continue
			end
			local over = prism.To - prism.From + UP * Tune.TURNS
			local high = (prism.To - prism.From).Magnitude * Tune.ARC
			local at = prism.From + over * u + UP * (4 * high * u * (1 - u))
			put(prism, CFrame.new(at) * flying(prism, u, over + UP * (4 * high * (1 - 2 * u))) * MIDDLE:Inverse())
			for index, a in prism.TrailTops do
				a.WorldPosition = at
				prism.TrailFeet[index].WorldPosition = at + UP * (if index == 1 then 1.9 else 1)
			end
			continue
		end
		if prism.IsRay and clock >= prism.CrackleAt then
			prism.CrackleAt = clock + Tune.CRACKLE
			local middle = if prism.State == "Carried"
				then prism.Rest.Position
				else prism.Rest.Position + UP * Tune.TURNS
			coreGiantLayers.Throw(middle, UP, { { "FireStreaks", 1 }, { "FireChips", 2 } })
		end
		if prism.State == "Carried" then
			-- (Struck, it shivers in the hand about its own foot.)
			local struck = clock - prism.StruckAt
			local foot = prism.Rest * MIDDLE:Inverse()
			local ring = if struck < 1
				then Tune.SHIVER * math.exp(-6 * struck) * math.sin(struck * 17 * 2 * math.pi)
				else 0
			put(prism, if ring ~= 0 then foot * CFrame.Angles(ring, 0, ring * 0.6) else foot)
		elseif not prism.IsStill then
			local struck = clock - prism.StruckAt
			local ring = Tune.RING * math.exp(-Tune.RING_DIES * since) * math.sin(since * Tune.RING_HZ * 2 * math.pi)
				+ Tune.SHIVER * math.exp(-9 * struck) * math.sin(struck * 19 * 2 * math.pi)
			if prism.BlazeFor > 0 then
				local u = math.min((clock - prism.BlazeFrom) / prism.BlazeFor, 1)
				ring += Tune.SHAKES * u * u * math.sin(clock * Tune.SHAKE_HZ * 2 * math.pi)
				if clock >= prism.ChipsAt and u < 1 then
					prism.ChipsAt = clock + Tune.CHIPS.Max + (Tune.CHIPS.Min - Tune.CHIPS.Max) * u
					local from = prism.Foot * Vector3.new(0, random:NextNumber(2, 11), 0)
					coreGiantLayers.Throw(
						from,
						random:NextUnitVector() + UP,
						{ { "FireChips", 4 }, { "HitSparks", 2 } }
					)
				end
			end
			local rest = standing(prism)
			put(prism, prism.Rest * CFrame.Angles(ring, 0, ring * 0.7) * prism.Rest:ToObjectSpace(rest))
			-- What stands over it is placed with it: still only once its light has come.
			prism.IsStill = since > 1.2
				and struck > 0.6
				and prism.Lit == prism.Wants
				and prism.BlazeFor == 0
				and not prism.IsWeak
		else
			continue
		end
		if prism.Shaft.Enabled then
			local tip = tipOf(prism)
			prism.Tip.WorldPosition, prism.Top.WorldPosition = tip, tip + UP * Tune.SHAFT
		end
	end
end

return deepPrism
