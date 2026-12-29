-- The crystals the deep giants stand in the floor, and light turns in: thrown, struck in, standing, cracked by their health, blazing as the light is on its way
-- to them, and burst. A look is a loose part of its own (whole, cracked, blazing), one of them there at a time, so what it glows with may be written; a
-- crystal in a giant's hand is one of them carried (Carry).
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local coreGiantFloor = require(script.Parent.coreGiantFloor)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local Sight = require(script.Parent.coreLava.Engine.Sight)
local creatureFx = require(script.Parent.creatureFx)
local deepLayers = require(script.Parent.deepLayers)
local deepRay = require(script.Parent.deepRay)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local deepPrism = {}

local UP = Vector3.yAxis
local numbers = creatureFx.Numbers
local VIOLET = coreGiantLayers.VIOLET
local COLORS = deepRay.COLORS

local Tune = table.freeze({
	-- His Ray's charge: from its line on the floor to the light in it.
	CHARGE = 2.6,
	-- How high it stands, how high in it light turns, and how far off upright it may lean (radians).
	TALL = 13,
	TURNS = 5.5,
	LEAN = 0.09,
	-- Its flight bends over a straight one by this much a stud, and it turns over so many times.
	ARC = 0.16,
	SPINS = 1,
	-- Struck in, it rings: radians, turns a second, how fast that dies.
	RING = 0.11,
	RING_HZ = 9,
	RING_DIES = 5,
	-- Hit, it shivers this much; about to burn, it shakes, more and more, and a chip flies off it so often.
	SHIVER = 0.035,
	SHAKES = 0.022,
	SHAKE_HZ = 17,
	CHIPS = NumberRange.new(0.12, 0.42),
	-- Left with less than each of these shares of its health, it cracks: a piece out of it, and it leans this much further.
	CRACKS = table.freeze({ 0.67, 0.34 }),
	CRACK_LEANS = 0.06,
	-- Its own light at rest, and what blazing adds; both written in steps.
	GLOW = 1.4,
	BLAZE = 2.6,
	GLOW_STEP = 0.25,
	-- The gold one is painted lit, and shows its paint up to about 1: over that its amber is yellow and all else white.
	GOLD = 0.75,
	GOLD_BLAZE = 0.4,
	GOLD_STEP = 0.1,
	-- The light that stands over one that blazes, to be seen from the whole arena.
	SHAFT = 34,
	SHAFT_WIDE = 3.2,
	-- Lit by the ray in it, it crackles so often.
	CRACKLE = 0.08,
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
type TLook = "Whole" | "Cracked" | "Blazing"
-- What they are made of, each with its pivot at the prism's foot: it whole and in its other states (`Whole` again where there is none), and the
-- pieces it breaks into, each where it was.
export type TLooks = { Whole: BasePart, Cracked: BasePart?, Blazing: BasePart?, Pieces: { BasePart }? }
type TPrism = {
	-- The one that is there, out of its looks.
	Part: BasePart,
	Look: TLook,
	Looks: { [TLook]: BasePart },
	-- Its foot, as it was last put.
	Foot: CFrame,
	Trails: { Trail },
	Shaft: { Beam },
	Tip: Attachment,
	Top: Attachment,
	Draw: ParticleEmitter,
	State: TState,
	From: Vector3,
	To: Vector3,
	StartsAt: number,
	Flight: number,
	Rest: CFrame,
	Turn: number,
	Lean: CFrame,
	OnLand: ((at: Vector3) -> ())?,
	-- What share of its health is left, how many cracks that has made, and when it was last struck.
	Left: number,
	Cracked: number,
	StruckAt: number,
	-- What gives way while it stands between the eye and its player.
	Seen: Sight.TGroup?,
	-- How brightly it blazes and is wanted to, and what was last written of it.
	Lit: number,
	Wants: number,
	Written: number,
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
local templates: TLooks? = nil
local pieces: thrownPieces.TPool? = nil
local clock = 0
local random = Random.new()

function deepPrism.Make(looks: TLooks)
	templates = looks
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

local function build(from: TLooks): TPrism
	local part = stone(from.Whole)
	local looks: { [TLook]: BasePart } = { Whole = part }
	looks.Cracked = if from.Cracked then stone(from.Cracked) else part
	looks.Blazing = if from.Blazing then stone(from.Blazing) else part
	local trails = {}
	for index, look in
		{
			{ 2.2, creatureFx.Ramp(VIOLET.Deep, VIOLET.Cool), 0, 1.7 },
			{ 1.4, creatureFx.Ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep), 0.6, 1 },
		}
	do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Position, b.Position = Vector3.new(0, look[1], 0), Vector3.new(0, -look[1], 0)
		a.Parent, b.Parent = part, part
		local trail = Instance.new("Trail")
		trail.Attachment0, trail.Attachment1 = a, b
		trail.FaceCamera = true
		trail.Color = look[2]
		trail.LightEmission = look[3]
		trail.LightInfluence = 0
		trail.Transparency = numbers({ 0, 0.15, 0.5, 0.45, 1, 1 })
		trail.WidthScale = NumberSequence.new(1, 0.2)
		trail.Lifetime = Tune.TRAIL * look[4]
		trail.MinLength = 0.5
		trail.Enabled = false
		trail.Parent = part
		trails[index] = trail
	end
	local tip, top = Instance.new("Attachment"), Instance.new("Attachment")
	tip.Parent, top.Parent = Workspace.Terrain, Workspace.Terrain
	local shaft = {}
	for index, look in
		{
			{ deepRay.IMAGES.Glow, Tune.SHAFT_WIDE * 2.4, COLORS.Pale, 0.35 },
			{ "", 0.45, COLORS.Pale, 0 },
		}
	do
		local beam = Instance.new("Beam")
		beam.Name = "Shaft"
		beam.Attachment0, beam.Attachment1 = tip, top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = look[1]
		beam.TextureMode = Enum.TextureMode.Static
		beam.TextureLength = 8
		beam.Width0, beam.Width1 = look[2], look[2] * 0.35
		beam.Color = ColorSequence.new(COLORS.Pale)
		beam.Transparency = numbers({ 0, look[4], 0.5, look[4] + (1 - look[4]) * 0.45, 1, 1 })
		beam.LightEmission = 1
		beam.LightInfluence = 0
		beam.Brightness = 1.5
		beam.Enabled = false
		beam.Parent = tip
		shaft[index] = beam
	end
	-- What is drawn into one that blazes.
	local draw = creatureFx.NewEmitter("Draw", creatureFx.SPRITES.BLOCK, part)
	draw.Shape = Enum.ParticleEmitterShape.Sphere
	draw.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	draw.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	draw.EmissionDirection = Enum.NormalId.Top
	draw.SpreadAngle = Vector2.new(24, 24)
	draw.Lifetime = NumberRange.new(0.5, 0.9)
	draw.Speed = NumberRange.new(4, 11)
	draw.Acceleration = Vector3.new(0, 12, 0)
	draw.Size = numbers({ 0, 0.3, 0.3, 0.85, 1, 0 })
	draw.Color = deepRay.LIGHT
	draw.LightEmission = 0.8
	draw.Brightness = 1.6
	tip.WorldPosition = Vector3.new(0, -400, 0)
	top.WorldPosition = Vector3.new(0, Tune.SHAFT - 400, 0)
	return {
		Part = part,
		Look = "Whole" :: TLook,
		Looks = looks,
		Foot = AWAY,
		Trails = trails,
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
		Turn = 0,
		Lean = CFrame.identity,
		OnLand = nil,
		Left = 1,
		Cracked = 0,
		StruckAt = -100,
		Seen = nil,
		Lit = 0,
		Wants = 0,
		Written = -1,
		IsRay = false,
		IsWeak = false,
		CrackleAt = 0,
		IsStill = false,
		BlazeFrom = 0,
		BlazeFor = 0,
		ChipsAt = 0,
	}
end

-- `look` is there now, in the other's place.
local function wear(prism: TPrism, look: TLook)
	if prism.Look == look then return end
	local was, now = prism.Part, prism.Looks[look]
	prism.Look, prism.Part, prism.Written = look, now, -1
	if was == now then return end
	now.CFrame = was.CFrame
	was.CFrame = AWAY
	prism.Draw.Parent = now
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

-- It stands: as cover it goes half see-through at most, in all its looks at once. The light over it stays, or the one to break would be lost.
local function watch(prism: TPrism)
	unseen(prism)
	local parts = {}
	for _, look in prism.Looks do
		if not table.find(parts, look) then table.insert(parts, look) end
	end
	prism.Seen = Sight.One(parts, prism.Rest.Position + UP * Tune.TALL / 2, parts[1].Size.X / 2, Sight.COVER, 0)
end

local function take(id: any): TPrism?
	local from = templates
	if not from then return nil end
	local prism = prisms[id] or table.remove(spare) or build(from)
	prisms[id] = prism
	prism.Left, prism.Cracked, prism.StruckAt = 1, 0, -100
	prism.Wants, prism.IsRay, prism.IsWeak, prism.IsStill = 0, false, false, false
	unseen(prism)
	prism.StartsAt, prism.BlazeFor = clock, 0
	wear(prism, "Whole")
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

-- Its foot at `foot`.
local function put(prism: TPrism, foot: CFrame)
	prism.Foot = foot
	prism.Part.CFrame = foot * prism.Part.PivotOffset:Inverse()
end

local function standing(prism: TPrism): CFrame
	local further = prism.Cracked * Tune.CRACK_LEANS
	return prism.Rest * prism.Lean * CFrame.Angles(further, 0, further * 0.6)
end

-- Thrown from `start` at the floor at `at`, there in `flight` seconds.
function deepPrism.Throw(id: any, start: Vector3, at: Vector3, flight: number, onLand: ((at: Vector3) -> ())?)
	local prism = take(id)
	if not prism then return end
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

-- In a hand from now on, its middle at `at` (each frame).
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
	prism.Wants, prism.Lit, prism.BlazeFor = 0, 0, 0
	wear(prism, "Whole")
	put(prism, AWAY)
	prism.Written = -1
	prism.Draw.Enabled = false
	trailing(prism, false)
	for _, beam in prism.Shaft do
		beam.Enabled = false
	end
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

-- `count` of its own pieces thrown out of where they were as it stood at `foot`, `out` studs a second at most.
local function throwPieces(foot: CFrame, count: number, out: number, up: number)
	local own = if templates then templates.Pieces else nil
	if not own then return end
	local kept = pieces or thrownPieces.NewPool("DeepPieces", Tune.PIECES)
	pieces = kept
	local begin = random:NextInteger(0, #own - 1)
	for index = 1, thrownPieces.Allowed(kept, count, creatureFx.DistanceTo(foot.Position)) do
		local piece = own[(begin + index) % #own + 1]
		-- Where it was in the whole: thrown away from its middle.
		local at = (foot * piece.PivotOffset:Inverse()).Position
		local turn = index / count * 2 * math.pi + random:NextNumber(-0.5, 0.5)
		thrownPieces.Throw(
			kept,
			piece,
			nil,
			at,
			Vector3.new(math.cos(turn), 0, math.sin(turn)) * out * random:NextNumber(0.5, 1)
				+ UP * up * random:NextNumber(0.5, 1),
			foot.Y
		)
	end
end

-- Struck, `left` of its health left (0 to 1), at `at`.
function deepPrism.Hurt(id: any, left: number, at: Vector3?)
	local prism = prisms[id]
	if not prism or prism.State == "Flying" then return end
	prism.Left, prism.StruckAt, prism.IsStill = left, clock, false
	local cracked = 0
	for _, share in Tune.CRACKS do
		if left < share then
			cracked += 1
		end
	end
	if cracked <= prism.Cracked then return end
	prism.Cracked = cracked
	if prism.Look == "Whole" then wear(prism, "Cracked") end
	local from = at or prism.Foot * Vector3.new(0, random:NextNumber(3, 9), 0)
	coreGiantFx.Shatter(from, UP, 0.55)
	throwPieces(prism.Foot, 1, 14, 20)
end

-- It blazes for `seconds`: the one the light comes to first, as long as it can be broken. White-gold where every other is violet, a light standing over it,
-- shaking harder and harder with chips flying off it. 0: it is over; nil: as long as his Ray's charge.
function deepPrism.Blaze(id: any, charge: number?)
	local prism = prisms[id]
	if not prism then return end
	local seconds = charge or Tune.CHARGE
	local isOn = seconds > 0
	if not isOn and prism.BlazeFor == 0 then return end
	prism.Wants, prism.IsStill = if isOn then 1 else 0, false
	prism.BlazeFrom, prism.BlazeFor, prism.ChipsAt = clock, seconds, clock
	wear(prism, if isOn then "Blazing" elseif prism.Cracked > 0 then "Cracked" else "Whole")
	local middle = if isOn then deepPrism.Middle(id) else nil
	if middle then deepLayers.Throw(middle, UP, { { "Star", 1 }, { "Heart", 1 }, { "Halo", 1 }, { "Pixels", 10 } }) end
end

-- The ray is in it, or out of it.
function deepPrism.Ray(id: any, isIn: boolean)
	local prism = prisms[id]
	if not prism or prism.IsRay == isIn then return end
	prism.IsRay, prism.IsStill, prism.CrackleAt = isIn, false, clock
	if not isIn then return end
	local middle = deepPrism.Middle(id)
	if middle then deepLayers.Throw(middle, UP, { { "Star", 1 }, { "Heart", 1 }, { "Halo", 1 }, { "Pixels", 9 } }) end
end

-- It burns gold with the light that is held in it, and nothing stands over it: it is not the one to break.
function deepPrism.Glow(id: any, isOn: boolean)
	local prism = prisms[id]
	if not prism or prism.IsWeak or prism.BlazeFor > 0 or (prism.Wants > 0) == isOn then return end
	prism.Wants, prism.IsStill = if isOn then 0.6 else 0, false
	wear(prism, if isOn then "Blazing" elseif prism.Cracked > 0 then "Cracked" else "Whole")
end

-- The one that is to be broken of all that are lit: it stays violet and pulses, with the light over it.
function deepPrism.Weak(id: any, isWeak: boolean)
	local prism = prisms[id]
	if not prism or prism.IsWeak == isWeak then return end
	-- One linked with the rest already burns gold: it is violet now.
	if isWeak and prism.BlazeFor == 0 then deepPrism.Glow(id, false) end
	prism.IsWeak, prism.IsStill = isWeak, false
	for _, beam in prism.Shaft do
		beam.Color = if isWeak then ColorSequence.new(COLORS.Rose, COLORS.Hue) else ColorSequence.new(COLORS.Pale)
	end
end

-- Broken: all of it, at once. `isBlazing` with the light that was in it.
function deepPrism.Burst(id: any)
	local prism = prisms[id]
	if not prism then return end
	prisms[id] = nil
	local middle, up = prism.Foot * Vector3.new(0, Tune.TURNS, 0), prism.Foot.UpVector
	local foot = prism.Foot
	local wasLit = prism.Look == "Blazing"
	stow(prism)
	table.insert(spare, prism)
	throwPieces(foot, Tune.THROWN, 30, 34)
	creatureFx.Shake(middle, 0.8, 60)
	coreGiantFx.Flash(middle, if wasLit then 0.8 else 0.5, 44, 0.4, true)
	if wasLit then
		-- All of it light: gold, and gone before what it does to him.
		deepLayers.Throw(
			middle,
			UP,
			{ { "Star", 1 }, { "Heart", 1 }, { "Halo", 1 }, { "Streaks", 16 }, { "Pixels", 14 }, { "Chips", 14 } }
		)
		return
	end
	coreGiantFx.Shatter(middle, UP, 1.5)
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
	local beat = if prism.IsWeak then 0.5 + 0.5 * math.sin(clock * Tune.PULSE_HZ * 2 * math.pi) else 0
	local lit = math.max(prism.Lit * (0.86 + 0.14 * math.sin(clock * 23)), beat)
	local glow = if prism.Look == "Blazing"
		then math.round((Tune.GOLD + Tune.GOLD_BLAZE * lit) / Tune.GOLD_STEP) * Tune.GOLD_STEP
		else math.round((Tune.GLOW + Tune.BLAZE * lit) / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if glow == prism.Written then return end
	-- The light stands over the one to break alone: over any other it would send them to shoot that.
	local isOn, wasOn = prism.BlazeFor > 0 or prism.IsWeak, prism.Shaft[1].Enabled
	prism.Written = glow
	local surface = prism.Part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = glow end
	if isOn == wasOn then return end
	for _, beam in prism.Shaft do
		beam.Enabled = isOn
	end
	prism.Draw.Rate = 22 * fxBudget.Share()
	prism.Draw.Enabled = isOn
end

-- Once a frame, `dt` of the enemies' time. Seen through by Sight, which Giant steps.
function deepPrism.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	if pieces then thrownPieces.Step(pieces, TimeCore.TimeScale) end
	for _, prism in prisms do
		shine(prism, dt)
		local since = clock - prism.StartsAt
		if prism.State == "Flying" then
			local u = since / prism.Flight
			if u >= 1 then
				land(prism)
				continue
			end
			local high = (prism.To - prism.From).Magnitude * Tune.ARC
			local at = prism.From:Lerp(prism.To, u) + UP * (4 * high * u * (1 - u) + Tune.TURNS * u)
			-- Over and over, and upright as it comes down.
			put(
				prism,
				CFrame.new(at)
					* prism.Rest.Rotation
					* CFrame.Angles((1 - u) * Tune.SPINS * 2 * math.pi, 0, 0)
					* MIDDLE:Inverse()
			)
			continue
		end
		if prism.IsRay and clock >= prism.CrackleAt then
			prism.CrackleAt = clock + Tune.CRACKLE
			local middle = if prism.State == "Carried"
				then prism.Rest.Position
				else prism.Rest.Position + UP * Tune.TURNS
			deepLayers.Throw(middle, UP, { { "Crackle", 1 }, { "Streaks", 1 }, { "Pixels", 2 } })
		end
		if prism.State == "Carried" then
			put(prism, prism.Rest * MIDDLE:Inverse())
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
					deepLayers.Throw(from, random:NextUnitVector() + UP, { { "Chips", 4 }, { "Streaks", 1 } })
				end
			end
			local rest = standing(prism)
			put(prism, prism.Rest * CFrame.Angles(ring, 0, ring * 0.7) * prism.Rest:ToObjectSpace(rest))
			-- What stands over it is placed with it: still only once its light has come.
			prism.IsStill = since > 1.2 and struck > 0.6 and prism.Lit == prism.Wants and prism.BlazeFor == 0
		else
			continue
		end
		if prism.Shaft[1].Enabled then
			local tip = tipOf(prism)
			prism.Tip.WorldPosition, prism.Top.WorldPosition = tip, tip + UP * Tune.SHAFT
		end
	end
end

return deepPrism
