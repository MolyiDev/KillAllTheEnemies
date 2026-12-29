-- A loaner burning while it is held (loanerFx; VFX.md 143), with THE GUITAR'S FIRE ITSELF: the layers of the Electric Guitar's kit
-- (`GuitarFx.Ablaze`), at its rates, sizes, stoke and eruption (guitarFx.Blaze), in boxes laid over the weapon's parts as the
-- Guitar's lie over its own. Nothing of its look is written here: change the Guitar's and this follows.
-- What is the loaner's own is where the boxes lie (loanerShapes), how high it burns (the more it has just killed), what the size
-- and the distance of any of 36 weapons make of the Guitar's numbers, and the middle of the view kept clear.
-- The boxes are welded to the carrier that rides the weapon (heldRide), never anything on the weapon.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local guitarFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.guitarFx)
local heldRide = require(script.Parent.Parent.Parent.GlobalClient.Utils.heldRide)
local loanerShapes = require(script.Parent.loanerShapes)

local loanerFlames = {}

local Blaze = guitarFx.Blaze
local KIT, BURNING = "GuitarFx", "Ablaze"
-- The layers that are never in first person (guitarFx has them so), and those a swing's edge and a burst are made of.
local FLAMES = "Flames"

local Tune = table.freeze({
	-- How hard it burns with nothing killed, of the Guitar's fire at its full charge, and how big its flames are then, from its first
	-- strum's to its last's: well alight from the first. The more it has just killed the nearer it is to that charge, in STEPS.
	HELD = 0.75,
	HELD_SIZE = 0.5,
	STEPS = 4,
	-- The square studs of fire a whole Guitar burns with, its seven boxes together: a bigger weapon has the same fire spread over
	-- it, never more of it.
	AREA = 2.9,
	-- What a gun looked along burns with instead: part of it is behind the gun, and what is seen of it is the Guitar's (its fire is 8 to 9%
	-- of the view: cover.py).
	ALONG = 3.8,
	-- No length of a gun looked along has more of it than this: the ones at the lens, half out of the view, took it all.
	SECTION = 2.4,
	-- And from its back to its front, how much of it each has: big by the player, little by the crosshair.
	LENGTHS = table.freeze({ 1.4, 1.2, 1, 0.9 }),
	-- Its sections catch from its back to its front over so long, each with the Guitar's eruption.
	CATCH = 0.3,
	-- By the lens a section burns as the Guitar would where it stands: the Guitar is held FAR studs from the eye, and one nearer
	-- than that has its flames smaller by as much and more of them. In steps of NEARER, within NEAR.
	FAR = 3.6,
	NEARER = 0.15,
	NEAR = NumberRange.new(0.3, 1.5),
	-- By the lens nothing burns nearer the eye than EYE studs, and nothing climbs into the middle of the view, AIM across for each stud
	-- out. A gun is looked along, so it burns off three boxes a length: one down each flank, SPILL studs out of its side and SUNK into it,
	-- SLICE of its height from the top, and one over its top, CROWN of its width: its whole outline is lit. (All of it on the far side
	-- kept the aim clear and left the near side bare.) Toward the crosshair its flames are lower and smaller instead (roomOf).
	SPILL = 0.07,
	SUNK = 0.02,
	SLICE = 0.6,
	CROWN = 0.8,
	-- What the left flank and the right have of a length's fire, from its back to its front; the rest burns over its top. The right one is
	-- seen whole at the back alone: further on it stands behind the gun.
	LEFT = table.freeze({ 0.45, 0.58, 0.62, 0.64 }),
	RIGHT = table.freeze({ 0.42, 0.3, 0.2, 0.18 }),
	-- Their flames lean out off the side and back to the player, of the Guitar's own pull, and back harder the less they may climb.
	LEAN = 0.55,
	LEAN_TOP = 0.25,
	BACK = 0.2,
	BACK_LOW = 0.9,
	-- A flank slides down the weapon until its flames have ROOMY of their height under the aim, LOWS steps down to UNDER below its foot.
	-- With no room left: how small they are and how fast they leave. Of their number they lose FAINT, and the top all.
	ROOMY = 0.7,
	LOWS = 5,
	BORN = 0.4,
	UNDER = 0.08,
	LOW_SIZE = 0.92,
	LOW_SPEED = 0.35,
	FAINT = 0.5,
	-- What the aim takes from it burns on the rest of the gun, up to so many times as thick.
	FILL = 3.2,
	-- Any other weapon by the lens: its boxes reach this much past it, so its fire stands out round it.
	ROUND = 0.08,
	-- How much of a turned box's whole reach is taken for its shape: an axe's corners reach where no axe is.
	REACH = 0.6,
	EYE = 0.45,
	AIM = 0.1,
	-- And for a weapon held across the view.
	AIM_ROUND = 0.125,
	SHORTS = 5,
	SIGHTED = 0.3,
	-- How far its flames climb in their lives, by the Guitar's own pull and drag (studs), for the room under the aim.
	TALL = 1.2,
	-- And how far to a side they spread meanwhile, of that.
	WIDE = 0.4,
	-- The way it climbs, in the weapon's own space by the lens, is written again once it has turned by this much of it.
	TURNED = 0.12,
	-- What a swing's edge leaves in the air a second.
	SHED = 110,
})

-- The weapons whose fire is not of the Guitar's own amount, so that it covers as much of them as the Guitar's does of the Guitar
-- (cover.py): how much of it they have, and what is so by the lens alone.
local AMOUNTS: { [string]: number } = table.freeze({ DiceCup = 0.8, Whip = 0.7, Spatula = 0.85 })
local AMOUNTS_FIRST: { [string]: number } = table.freeze({
	DoubleAxe = 1.6,
	HandCrossbow = 0.75,
	MultiPistol = 0.6,
	Revolver = 0.75,
	RocketLauncher = 0.85,
	Scar = 0.8,
	Ump45 = 0.55,
	Uzi = 0.45,
})

-- How much more of a gun's fire is down its left flank than LEFT says, or less, by how much of the right one it hides (cover.py). The
-- Boombox faces its player: its left is the far side.
local LEFTS: { [string]: number } = table.freeze({
	Boombox = 0.5,
	GrenadeLauncher = 0.8,
	HarpoonGun = 0.65,
	M107 = 0.8,
	M249 = 1.15,
	Ump45 = 1.15,
})
-- Looked along as a gun is, though it is held as none.
local ALSO_ALONG: { [string]: boolean } = table.freeze({ Boombox = true })

-- How many lengths it burns in, and by the lens the sides of each a gun burns off: over it (all there is of anything else), then its flanks.
local SECTIONS = 4
local SIDES = { 0, -1, 1 }
local STEPS = 9
local UP = Vector3.yAxis

type TLayers = { [string]: ParticleEmitter }
type TSection = {
	Part: Part,
	Weld: Weld,
	Layers: TLayers,
	-- Its square studs as the Guitar's are counted (their broadest face outside, seenOf by the lens), and half its box as it is drawn.
	Area: number,
	Half: Vector3,
	-- The left flank's box beside a right one's.
	Twin: TSection?,
	-- Its flames' size and its own share of the Guitar's distance by the lens, as last drawn.
	Drawn: number,
	Near: number,
	-- Which length of the weapon it is on, which side of it, and whether this weapon burns there; its share of that length's fire.
	Place: number,
	Side: number,
	IsUsed: boolean,
	Portion: number,
	-- Its box at its highest, off the host's middle, how far down it goes for the aim, and how far it is.
	Middle: Vector3,
	Lower: number,
	Down: number,
	-- Which way is away from the aim, across the weapon, for what burns over its top.
	Away: number,
	-- Half of what it burns for: the weapon's own box there.
	Whole: Vector3,
	-- A gun's, looked along.
	IsAlong: boolean,
	-- How much of its height there is room for under the aim (roomOf), and as last pulled.
	Room: number,
	IsLit: boolean,
	HasCaught: boolean,
}
-- What another fire's colours are, laid over the Guitar's: its flames over their lives, its embers and its heat.
export type TPalette = { Flames: ColorSequence, Embers: ColorSequence, Heat: ColorSequence }
-- Takes a layer among those the match's pause holds (scaledEmitters).
type TAdopt = (emitter: ParticleEmitter) -> ()
export type TFlames = {
	Host: BasePart,
	Sections: { TSection },
	-- Left in the air by a swinging edge.
	Shed: ParticleEmitter?,
	Edge: Part,
	EdgeWeld: Weld,
	Front: Vector3,
	-- When it caught (-1: it has not).
	LitAt: number,
	Share: number,
	IsFirst: boolean,
	Burn: number,
	Way: Vector3,
	Rates: { [ParticleEmitter]: number },
}

-- The Guitar's burning layers in the place's kit. nil: the place has none, and nothing burns, as on the Guitar itself.
local function kitOf(): Instance?
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local kit = if effects then effects:FindFirstChild(KIT) else nil
	return if kit then kit:FindFirstChild(BURNING) else nil
end

local function colored(emitter: ParticleEmitter, palette: TPalette?)
	if not palette then return end
	if emitter.Name == "Embers" then
		emitter.Color = palette.Embers
	elseif emitter.Name == "Heat" then
		emitter.Color = palette.Heat
	elseif emitter.Name ~= "Smoke" then
		emitter.Color = palette.Flames
	end
end

local function sizeAt(emitter: ParticleEmitter, from: NumberSequence, by: number)
	local keys = {}
	for index, key in from.Keypoints do
		keys[index] = NumberSequenceKeypoint.new(key.Time, key.Value * by, key.Envelope * by)
	end
	emitter.Size = NumberSequence.new(keys)
end

-- The Guitar's flames as a burst's own emitter `name` under `parent`, `by` their size, for what the same fire does where it lands.
function loanerFlames.Burst(
	name: string,
	parent: Instance,
	by: number,
	palette: TPalette?,
	adopt: TAdopt
): ParticleEmitter
	local kit = kitOf()
	local source = if kit then kit:FindFirstChild(FLAMES) else nil
	local made = if source then source:Clone() :: ParticleEmitter else Instance.new("ParticleEmitter")
	colored(made, palette)
	made.Name = name
	made.Enabled = false
	sizeAt(made, made.Size, by)
	adopt(made)
	made.Parent = parent
	return made
end

local function newPart(name: string, host: BasePart): (Part, Weld)
	local part, weld = heldRide.Carrier(name)
	weld.Part0 = host
	part.Parent = host
	return part :: Part, weld
end

-- A layer of the kit's in `part`, born anywhere in it, so all of it burns.
local function layerIn(part: Part, source: ParticleEmitter, palette: TPalette?, adopt: TAdopt): ParticleEmitter
	local made = source:Clone()
	made.Rate = 0
	made.Enabled = false
	made.Shape = Enum.ParticleEmitterShape.Box
	made.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	colored(made, palette)
	adopt(made)
	made.Parent = part
	return made
end

-- One weapon's fire under `host`, out; `palette`, other colours than the Guitar's. `rest` is called between its parts: whoever builds
-- ahead stops there for the frame.
function loanerFlames.New(host: BasePart, palette: TPalette?, adopt: TAdopt, rest: () -> ()): TFlames
	local kit = kitOf()
	local sections = table.create(SECTIONS * #SIDES)
	for index = 1, SECTIONS * #SIDES do
		local part, weld = newPart(`Section{index}`, host)
		local side = SIDES[(index - 1) // SECTIONS + 1]
		local layers: TLayers = {}
		for name, spec in Blaze.Rates :: { [string]: any } do
			if side ~= 0 and spec.IsFar then continue end
			local source = if kit then kit:FindFirstChild(name) else nil
			if source and source:IsA("ParticleEmitter") then layers[name] = layerIn(part, source, palette, adopt) end
		end
		sections[index] = {
			Part = part,
			Weld = weld,
			Layers = layers,
			Area = 0,
			Half = Vector3.zero,
			Drawn = 0,
			Near = 1,
			Place = (index - 1) % SECTIONS + 1,
			Side = side,
			IsUsed = false,
			Twin = if side > 0 then sections[index - SECTIONS] else nil,
			Portion = 1,
			Middle = Vector3.zero,
			Lower = 0,
			Down = 0,
			Away = 1,
			Whole = Vector3.zero,
			IsAlong = false,
			Room = 1,
			IsLit = false,
			HasCaught = false,
		}
		rest()
	end
	local edge, edgeWeld = newPart("Edge", host)
	local source = if kit then kit:FindFirstChild(FLAMES) else nil
	local shed = if source then layerIn(edge, source :: ParticleEmitter, palette, adopt) else nil
	if shed then shed.Name = "Shed" end
	return {
		Host = host,
		Sections = sections,
		Shed = shed,
		Edge = edge,
		EdgeWeld = edgeWeld,
		Front = Vector3.zero,
		LitAt = -1,
		Share = 1,
		IsFirst = false,
		Burn = -1,
		Way = Vector3.zero,
		Rates = {},
	}
end

-- The box round the weapon's lines from their point `from` to `to`, in shares of its own box; one with no lines, a slice of it.
local function boxOf(shape: { { Vector3 } }?, from: number, to: number): (Vector3, Vector3)
	if not shape then
		return Vector3.new(0.25, 0.25, 1 - (to - 1) / (STEPS - 1)),
			Vector3.new(0.75, 0.75, 1 - (from - 1) / (STEPS - 1))
	end
	local low, high = Vector3.one, Vector3.zero
	for _, line in shape do
		for step = from, to do
			low, high = low:Min(line[step]), high:Max(line[step])
		end
	end
	return low, high
end

-- Laid over the weapon of `modelName`, its box `size` big, as it is drawn, about the host's middle.
-- `isFirst`: by the lens. `isAimed`: a gun, looked along there.
function loanerFlames.Fit(flames: TFlames, modelName: string, size: Vector3, isFirst: boolean, isAimed: boolean)
	flames.Share = (if isFirst then AMOUNTS_FIRST[modelName] else nil) or AMOUNTS[modelName] or 1
	flames.IsFirst = isFirst
	flames.Burn = -1
	flames.Way = Vector3.zero
	local shape = loanerShapes[modelName]
	local half = Vector3.one * 0.5
	local isAlong = isFirst and (isAimed or ALSO_ALONG[modelName] == true)
	local lefts = LEFTS[modelName] or 1
	for _, section in flames.Sections do
		section.IsUsed = section.Side == 0 or isAlong
		section.IsLit = false
		if not section.IsUsed then continue end
		local from = 1 + (section.Place - 1) * (STEPS - 1) // SECTIONS
		local low, high = boxOf(shape, from, from + (STEPS - 1) // SECTIONS)
		local box = ((high - low) * size):Max(Vector3.one * 0.05)
		local middle = ((low + high) / 2 - half) * size
		section.Whole = box / 2
		section.IsAlong = isAlong
		-- What the others have left of it.
		local right = (1 - Tune.LEFT[section.Place] * lefts) / (1 - Tune.LEFT[section.Place])
		section.Portion = 1
		section.Lower = 0
		section.Down = 0
		if isAlong and section.Side == 0 then
			middle += UP * (box.Y / 2 + Tune.SPILL / 2)
			box = Vector3.new(box.X * Tune.CROWN, Tune.SPILL + Tune.SUNK, box.Z)
			section.Portion = (1 - Tune.LEFT[section.Place] - Tune.RIGHT[section.Place]) * right
		elseif isAlong then
			local wide, tall = Tune.SPILL + Tune.SUNK, box.Y * Tune.SLICE
			middle += Vector3.new(section.Side * (box.X / 2 + (Tune.SPILL - Tune.SUNK) / 2), (box.Y - tall) / 2, 0)
			box = Vector3.new(wide, tall, box.Z)
			section.Lower = section.Whole.Y * 2 - tall + Tune.UNDER
			section.Portion = if section.Side < 0
				then Tune.LEFT[section.Place] * lefts
				else Tune.RIGHT[section.Place] * right
		elseif isFirst then
			box += Vector3.new(2, 2, 0) * Tune.ROUND
		end
		section.Middle = middle
		section.Weld.C0 = CFrame.new(middle)
		section.Part.Size = box
		section.Half = box / 2
		-- Its broadest face, as the Guitar's are measured.
		local least = math.min(box.X, box.Y, box.Z)
		section.Area = box.X * box.Y * box.Z / least
		section.Drawn = 0
		section.Near = 1
		section.Room = 1
		for _, layer in section.Layers do
			-- In first person the copy moves with the view: flames left in the world smeared across it as it turned.
			layer.LockedToPart = isFirst
		end
	end

	local low, high = boxOf(shape, STEPS - 2, STEPS)
	local kit = kitOf()
	local source = if kit then kit:FindFirstChild(FLAMES) else nil
	if flames.Shed and source then
		sizeAt(flames.Shed, (source :: ParticleEmitter).Size, Blaze.Size * (if isFirst then Blaze.Close else 1))
	end
	flames.EdgeWeld.C0 = CFrame.new(((low + high) / 2 - half) * size)
	flames.Edge.Size = ((high - low) * size):Max(Vector3.one * 0.05)
	flames.Front = ((if shape then shape[1][STEPS] else Vector3.new(0.5, 0.5, 0)) - half) * size
end

local function setRate(flames: TFlames, emitter: ParticleEmitter, perSecond: number)
	local whole = math.round(perSecond)
	if flames.Rates[emitter] == whole then return end
	flames.Rates[emitter] = whole
	emitter.Rate = whole
	emitter.Enabled = whole > 0
end

-- Every layer of `section` `by` the kit's size, thrown `scale` as fast.
local function draw(section: TSection, by: number, scale: number)
	if section.Drawn == by then return end
	section.Drawn = by
	local kit = kitOf()
	if not kit then return end
	for name, layer in section.Layers do
		local source = kit:FindFirstChild(name)
		if not source then continue end
		local authored = source :: ParticleEmitter
		sizeAt(layer, authored.Size, by)
		layer.Speed = NumberRange.new(authored.Speed.Min * scale, authored.Speed.Max * scale)
	end
end

-- Pulled up as the kit's are: `up`, the world's up in the space the layers are pulled in. Off a gun looked along they lean out and back too.
local function pull(section: TSection, up: Vector3, scale: number)
	local kit = kitOf()
	if not kit then return end
	local way = up * section.Room
	if section.IsAlong then
		local back = Tune.BACK + (Tune.BACK_LOW - Tune.BACK) * (1 - section.Room)
		way += Vector3.new(
			if section.Side == 0 then section.Away * Tune.LEAN_TOP else section.Side * Tune.LEAN,
			0,
			back
		)
	end
	for name, layer in section.Layers do
		local source = kit:FindFirstChild(name)
		if source then layer.Acceleration = way * ((source :: ParticleEmitter).Acceleration.Y * scale) end
	end
end

-- How much of the height of a fire in `section` (0 to 1) leaves the view of `eye` its middle, and how far out it is, `tall` its height
-- there.
local function roomOf(section: TSection, tall: number, eye: CFrame): (number, number)
	local frame = eye:ToObjectSpace(section.Part.CFrame)
	local seen, half = frame.Position, section.Half
	local out = -seen.Z
	if out < Tune.EYE then return 0, out end
	local aim = (if section.IsAlong then Tune.AIM else Tune.AIM_ROUND) * out
	local wide = math.abs(frame.XVector.X) * half.X
		+ math.abs(frame.YVector.X) * half.Y
		+ math.abs(frame.ZVector.X) * half.Z
	local high = math.abs(frame.XVector.Y) * half.X
		+ math.abs(frame.YVector.Y) * half.Y
		+ math.abs(frame.ZVector.Y) * half.Z
	if seen.Y - high * Tune.REACH > aim then return 1, out end
	if not section.IsAlong and math.abs(seen.X) - wide * Tune.REACH > aim then return 1, out end

	-- Beside the aim the less it is over it the more room it has.
	local beside = if section.IsAlong then math.clamp((math.abs(seen.X) - wide - aim) / (tall * Tune.WIDE), 0, 1) else 0
	section.Away = if seen.X < 0 then -1 else 1
	-- Its flames are born all down its side: few at its very top.
	if section.Side ~= 0 then
		high *= Tune.BORN
	end
	-- Asked of its box at its highest, or it would go up and down by turns.
	local room = -aim - seen.Y - high - section.Down
	if section.Lower > 0 then
		local step = section.Lower / Tune.LOWS
		local wanted = if beside >= Tune.ROOMY then 0 else tall * Tune.ROOMY - room
		local down = math.clamp(math.ceil(wanted / step), 0, Tune.LOWS) * step
		if down ~= section.Down then
			section.Down = down
			section.Weld.C0 = CFrame.new(section.Middle - UP * down)
		end
		room += down
	end
	local share = math.max(math.clamp(room / tall, 0, 1), beside)
	return math.floor(share * Tune.SHORTS) / Tune.SHORTS, out
end

-- The square studs of `section` that `eye` sees, as they would be where the Guitar is held: a gun is looked along, and shows far less
-- of itself than the Guitar's broad side does. Counted by its own broadest face it was buried in its fire.
local function seenOf(section: TSection, eye: CFrame): number
	local frame = section.Part.CFrame
	local way = frame:VectorToObjectSpace((frame.Position - eye.Position).Unit)
	local half = section.Whole
	local face = math.abs(way.X) * half.Y * half.Z
		+ math.abs(way.Y) * half.X * half.Z
		+ math.abs(way.Z) * half.X * half.Y
	return 4 * face / (section.Near * section.Near)
end

-- Whether the layer `name` shoots higher than `section` has room for under the aim: its tongues and embers, near the crosshair. A
-- right flank has none where the left one has not, or the gun burns to its right.
local function isOver(section: TSection, name: string): boolean
	if name == FLAMES then return false end
	return section.Room < 0.6 or section.Down > 0 or (section.Twin ~= nil and section.Twin.Down > 0)
end

-- Thrown at once off every section that burns: `counts` a square stud (guitarFx.Blaze's), `by` of them.
local function throw(flames: TFlames, section: TSection, counts: { [string]: number }, by: number)
	for name, count in counts do
		local layer = section.Layers[name]
		if not layer or isOver(section, name) then continue end
		local thrown = math.floor(count * by + 0.5)
		if thrown > 0 then fxBudget.Emit(layer, thrown, flames.Host.Position) end
	end
end

-- What keeps the whole of it to the Guitar's own amount.
local function capOf(flames: TFlames): number
	local area = 0
	for _, section in flames.Sections do
		if section.IsLit then
			area += section.Area
		end
	end
	if area <= 0 then return 1 end
	return if flames.Sections[1].IsAlong then math.min(Tune.ALONG / area, Tune.FILL) else math.min(Tune.AREA / area, 1)
end

-- A shot: the fire flares up off all that burns, `strength` (a stream's tick is a little of one) for its holder's `share`.
function loanerFlames.Stoke(flames: TFlames, strength: number, share: number)
	local by = capOf(flames) * strength * share * math.max(flames.Burn, 0) * (if flames.IsFirst then Blaze.Close else 1)
	for _, section in flames.Sections do
		if section.IsLit then throw(flames, section, Blaze.Stoke, section.Area * by) end
	end
end

-- One frame of it at `now`, burning at `power` (0 to 1), hotter by `heat` (0 to 1), for its holder's `share`. `eye`, in first
-- person alone, is what sees it, its sights `sighted` of the way up to it. `isSwinging`: its edge leaves fire behind it.
function loanerFlames.Step(
	flames: TFlames,
	now: number,
	power: number,
	heat: number,
	share: number,
	eye: CFrame?,
	sighted: number,
	isSwinging: boolean
)
	if power > 0 and flames.LitAt < 0 then flames.LitAt = now end
	local hot = math.round(heat * Tune.STEPS) / Tune.STEPS
	local burn = power * (Tune.HELD + (1 - Tune.HELD) * hot)
	flames.Burn = burn
	local size = Blaze.Size + (Blaze.SizeHot - Blaze.Size) * (Tune.HELD_SIZE + (1 - Tune.HELD_SIZE) * hot)
	local up = if flames.IsFirst then flames.Host.CFrame:VectorToObjectSpace(UP) else UP
	local isTurned = (up - flames.Way).Magnitude > Tune.TURNED
	if isTurned then flames.Way = up end

	local caught = if flames.LitAt < 0 then -1 else (now - flames.LitAt) / Tune.CATCH
	local isOut = burn <= 0 or sighted > Tune.SIGHTED
	for _, section in flames.Sections do
		if not section.IsUsed then continue end
		-- Outside it is the Guitar's to the stud, however big the body that holds it.
		local by, scale, room = size, 1, 1
		if eye then
			local out
			room, out = roomOf(section, Tune.TALL * section.Near, eye)
			if out < Tune.EYE then
				section.IsLit = false
				continue
			end
			local near = math.clamp(out / Tune.FAR, Tune.NEAR.Min, Tune.NEAR.Max)
			if math.abs(near - section.Near) > Tune.NEARER * section.Near then section.Near = near end
			section.Area = seenOf(section, eye)
			if section.IsAlong then
				section.Area = math.min(section.Area, Tune.SECTION) * section.Portion * Tune.LENGTHS[section.Place]
			end
			local isCrown = section.IsAlong and section.Side == 0
			section.Area *= if isCrown then room else 1 - Tune.FAINT * (1 - room)
			by = size * Blaze.Close * section.Near * (Tune.LOW_SIZE + (1 - Tune.LOW_SIZE) * room)
			scale = section.Near
		end
		if section.Drawn ~= by or isTurned or (room ~= section.Room) then
			section.Room = room
			draw(section, by, scale * (Tune.LOW_SPEED + (1 - Tune.LOW_SPEED) * room))
			pull(section, flames.Way, scale)
		end
		section.IsLit = not isOut and caught >= (section.Place - 1) / SECTIONS
	end

	local cap = capOf(flames)
	local roar = 1 + (Blaze.Roar - 1) * hot
	local rate = burn * roar * cap * share * flames.Share * fxBudget.Scale()
	for _, section in flames.Sections do
		local area = section.Area
		for name, layer in section.Layers do
			local spec = Blaze.Rates[name]
			local isOn = section.IsLit and not (flames.IsFirst and (spec.IsFar or isOver(section, name)))
			setRate(flames, layer, if isOn then spec.Rate * area * rate else 0)
		end
		if section.IsLit and not section.HasCaught then
			section.HasCaught = true
			throw(flames, section, Blaze.Erupt, area * cap * share * (if flames.IsFirst then Blaze.Close else 1))
		end
	end
	if flames.Shed then
		setRate(flames, flames.Shed, if isSwinging then Tune.SHED * share * math.min(fxBudget.Scale(), 1) else 0)
	end
end

-- Out at once; what is in the air burns down.
function loanerFlames.Rest(flames: TFlames)
	for emitter in flames.Rates do
		setRate(flames, emitter, 0)
	end
	for _, section in flames.Sections do
		section.IsLit = false
	end
end

-- Out, and cold: the next weapon catches from its back again.
function loanerFlames.Cool(flames: TFlames)
	loanerFlames.Rest(flames)
	for _, section in flames.Sections do
		section.HasCaught = false
	end
	flames.LitAt = -1
end

return loanerFlames
