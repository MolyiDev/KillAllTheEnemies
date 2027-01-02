-- The Drum Sticks' invisible kit as it is seen: only where a stick meets it. On the contact the skin lights up under the tip and the
-- light runs out over about half that drum (its paint, the near rim, a bit of the shell), then goes back in to the spot and out; a
-- shockwave leaves from under it, ahead: a drum's is its own skin's ripples let go over the floor, a cymbal's one bright line in the
-- air, the bass drum's a wall all the way round.
-- `New` is one holder's kit: two parts a beat (LitDrums, Assets/effects/pairs/drums/make_lit.py), anchored, clear but for the two or three last
-- hit. `Hit` lights a drum at a stick's tip in the space `Step` is given each frame (the view's own in first person, the body's in
-- third). `Wave` runs a front over the floor, as far as DrumCore deals it. The waves' strips are pooled for everybody. The look is on templates at ReplicatedStorage.Effects.DrumFx.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.burstLayers)
local floorMap = require(script.Parent.floorMap)
local kitLayers = require(script.Parent.kitLayers)
local DrumCore = require(ReplicatedStorage.GlobalShared.Core.DrumCore)

local rad = math.rad
local UP = Vector3.yAxis

local drumFx = {}

local Tune = table.freeze({
	BEATS = DrumCore.Tune.BEATS,
	-- How far under the stick's middle line the skin is, of a hold's size 1.
	TIP_UNDER = 0.11,
	-- The light on a drum: the spot is there at once and is the last to go; the rest runs out in GROW and is gone sooner. How solid each is
	-- at its most, and the bass drum's.
	NEAR = 0.86,
	NEAR_HOLD = 0.07,
	NEAR_SECONDS = 1.1,
	WIDE = 0.8,
	WIDE_GROW = 0.085,
	WIDE_SECONDS = 0.85,
	BASS_MORE = 1.12,
	-- A struck cymbal's swing about its middle and its wobble to the sides (degrees, a second's turns, how fast they die).
	SWING = 24,
	SWING_HZ = 2.7,
	SWING_FADE = 3.4,
	WOBBLE = 7,
	WOBBLE_HZ = 4.3,
	-- A drum is squashed under the stick (a share of its depth) and springs; then its rim jumps by so much of its radius.
	SQUASH = 0.08,
	SQUASH_HZ = 8,
	SQUASH_FADE = 11,
	SQUASH_SECONDS = 0.45,
	JUMP = 0.05,
	-- A front is drawn on this long after its reach, coming apart.
	LINGER = 0.12,
	-- Loose bits are thrown up along a front at these shares of its way, one place to so many studs of it.
	CREST_AT = { 0.12, 0.3, 0.52 },
	CREST_EVERY = 6.5,
	CREST_CUBES = NumberRange.new(2, 3),
	-- Of the bodies one front meets, this many throw bits; the rest only take the blow.
	STRUCK_MOST = 5,
	LENS = 5,
	LIGHT = 0.55,
	LIGHT_SECONDS = 0.14,
})
drumFx.Tune = Tune

type TWaveKind = DrumCore.TWaveKind
export type TWave = {
	Kind: TWaveKind,
	Beat: number,
	At: Vector3,
	-- The way it runs, flat.
	Way: Vector3,
	BornAt: number,
	Crests: number,
	Arcs: { TArc },
	Area: number,
}
type TStrip = { Beam: Beam, A: Attachment, B: Attachment, IsShown: boolean, Clear: NumberSequence? }
type TArc = { Floor: TStrip, Wall: TStrip, Line: TStrip }
type TLit = {
	Near: MeshPart,
	Wide: MeshPart,
	NearSpot: CFrame,
	WideSpot: CFrame,
	NearSize: Vector3,
	WideSize: Vector3,
	Radius: number,
	IsCymbal: boolean,
	More: number,
	-- Where the spot lies in the holder's space and how the drum is turned; its size.
	At: CFrame,
	Size: number,
	DrawnScale: Vector3,
	-- The way its skin faces: on the drum, and in the world.
	Along: Vector3,
	Axis: Vector3,
	HitAt: number,
	IsOn: boolean,
	DrawnNear: number,
	DrawnWide: number,
}
export type TKit = { Lit: { TLit }, Spec: any, Folder: Folder }

-- What the waves' floors are looked for with (nil: the arena's).
drumFx.FloorParams = nil :: RaycastParams?
-- Where each wave's front is, every frame it runs: the films'.
drumFx.OnFront = nil :: ((wave: TWave, front: number) -> ())?

local layers = kitLayers.New({})
local waves: { TWave } = {}
local freeArcs: { TArc } = {}
local lights: { { Part: BasePart, Light: PointLight, At: number, Bright: number } } = {}
local lightTurn = 1
local now = 0
local eye = Vector3.zero
-- Strips' see-through by which ends melt away and how spent the front is.
local CLEAR_STEPS = 12
local clears: { NumberSequence } = {}

local function newStrip(name: string): TStrip
	local a, b = Instance.new("Attachment"), Instance.new("Attachment")
	a.Name, b.Name = "DrumWave", "DrumWave"
	a.Parent, b.Parent = Workspace.Terrain, Workspace.Terrain
	local source = (layers.Templates :: any):FindFirstChild(name)
	local beam = source:Clone()
	beam.Attachment0, beam.Attachment1 = a, b
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return { Beam = beam, A = a, B = b, IsShown = false, Clear = nil }
end

local function takeArc(): TArc
	local arc = table.remove(freeArcs)
	return arc or { Floor = newStrip("Band"), Wall = newStrip("Wall"), Line = newStrip("Line") }
end

local function show(strip: TStrip, isShown: boolean)
	if strip.IsShown == isShown then return end
	strip.IsShown = isShown
	strip.Beam.Enabled = isShown
end

-- Once: the templates and the lights.
function drumFx.Build()
	layers.Templates = (ReplicatedStorage:FindFirstChild("Effects") :: any):FindFirstChild("DrumFx")
	for index = 1, 3 do
		local part = Instance.new("Part")
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		part.Transparency, part.Size = 1, Vector3.one
		part.Name = "DrumLight"
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(150, 170, 255)
		light.Shadows, light.Range, light.Enabled = false, 14, false
		light.Parent = part
		part.Parent = Workspace
		lights[index] = { Part = part, Light = light, At = -math.huge, Bright = 0 }
	end
end

-- A holder's kit, all of it clear: `models` a Model a drum (LitDrums), `radii` what is struck on each (drumLit), `spec` the kind's.
function drumFx.New(models: Instance, radii: { [string]: number }, spec: any): TKit
	local folder = Instance.new("Folder")
	folder.Name = "GhostKit"
	local kit = { Lit = {}, Spec = spec, Folder = folder }
	for beat, drum in spec.Kit do
		local model = models:FindFirstChild(drum.Drum) :: any
		local near, wide = model.Near:Clone(), model.Wide:Clone()
		near.Transparency, wide.Transparency = 1, 1
		near.Parent, wide.Parent = folder, folder
		kit.Lit[beat] = {
			Near = near,
			Wide = wide,
			NearSpot = near.Spot.CFrame:Inverse(),
			WideSpot = wide.Spot.CFrame:Inverse(),
			NearSize = near.Size,
			WideSize = wide.Size,
			Radius = radii[drum.Drum],
			IsCymbal = DrumCore.Wave(beat).High ~= nil,
			More = if beat == Tune.BEATS then Tune.BASS_MORE else 1,
			At = CFrame.identity,
			Size = 1,
			DrawnScale = Vector3.zero,
			Along = if beat == Tune.BEATS then Vector3.zAxis else UP,
			Axis = UP,
			HitAt = -math.huge,
			IsOn = false,
			DrawnNear = 1,
			DrawnWide = 1,
		}
	end
	folder.Parent = Workspace
	return kit
end

local function burst(name: string, counts: { [string]: number }, at: Vector3, up: Vector3, size: number)
	local placed = kitLayers.PlaceSized(layers, name, size, at, up)
	for layer, count in counts do
		burstLayers.Emit(placed, layer, count)
	end
end

local function flash(at: Vector3, bright: number)
	local light = lights[lightTurn]
	lightTurn = lightTurn % #lights + 1
	light.Part.Position = at
	light.At, light.Bright = now, bright
	light.Light.Enabled = true
end

local function floorUnder(at: Vector3): Vector3
	return floorMap.Under(at + UP * 2, 60, drumFx.FloorParams) or at - UP * 3
end

local function writeSeen(part: MeshPart, drawn: number, solid: number): number
	local clear = 1 - math.floor(solid * 50 + 0.5) / 50
	if clear ~= drawn then part.Transparency = clear end
	return clear
end

-- How solid the spot and the rest are, `age` after the hit.
local function lightAt(age: number, more: number): (number, number)
	local near = 0
	if age < Tune.NEAR_HOLD then
		near = 1
	else
		local u = math.min((age - Tune.NEAR_HOLD) / (Tune.NEAR_SECONDS - Tune.NEAR_HOLD), 1)
		near = (1 - u) ^ 1.6
	end
	local wide = 0
	if age < Tune.WIDE_GROW then
		local u = age / Tune.WIDE_GROW
		wide = 0.35 + 0.65 * u * (2 - u)
	else
		local u = math.min((age - Tune.WIDE_GROW) / (Tune.WIDE_SECONDS - Tune.WIDE_GROW), 1)
		wide = (1 - u ^ 1.35) * (1 - 0.25 * u)
	end
	return math.min(near * Tune.NEAR * more, 1), math.min(wide * Tune.WIDE * more, 1)
end

local function layLit(lit: TLit, frame: CFrame)
	local age = now - lit.HitAt
	local near, wide = lightAt(age, lit.More)
	lit.DrawnNear = writeSeen(lit.Near, lit.DrawnNear, near)
	lit.DrawnWide = writeSeen(lit.Wide, lit.DrawnWide, wide)
	if near <= 0.005 and wide <= 0.005 then
		lit.IsOn = false
		return
	end
	local at = frame * lit.At
	lit.Axis = at:VectorToWorldSpace(lit.Along)
	local size = lit.Size
	-- What it does under the stick begins as the stick is let go of.
	local moved = math.max(age - 0.04, 0)
	local give = 0
	if lit.IsCymbal then
		-- About its own middle, that far behind the edge that was struck.
		local back = -0.8 * lit.Radius * size
		local swing = rad(Tune.SWING)
			* math.sin(moved * Tune.SWING_HZ * 2 * math.pi)
			* math.exp(-moved * Tune.SWING_FADE)
		local wobble = rad(Tune.WOBBLE)
			* math.sin(moved * Tune.WOBBLE_HZ * 2 * math.pi)
			* math.exp(-moved * Tune.SWING_FADE)
		at = at * CFrame.new(0, 0, back) * CFrame.Angles(swing, 0, wobble) * CFrame.new(0, 0, -back)
	else
		-- Whole under the stick while it stands on it: the skin stays where it was met and the shell comes up to it.
		local spring = math.exp(-moved * Tune.SQUASH_FADE)
		give = if age < Tune.SQUASH_SECONDS
			then Tune.SQUASH * math.cos(moved * Tune.SQUASH_HZ * 2 * math.pi) * spring
			else 0
		at += lit.Axis * (Tune.JUMP * lit.Radius * size * math.sin(moved * 26) * math.exp(-moved * 12))
	end
	-- In steps, so it is written only as it is seen to change.
	give = math.floor(give * 250 + 0.5) / 250
	local scale = (Vector3.one - lit.Along * give) * size
	if lit.DrawnScale ~= scale then
		lit.DrawnScale = scale
		lit.Near.Size, lit.Wide.Size = lit.NearSize * scale, lit.WideSize * scale
	end
	lit.Near.CFrame = at * CFrame.new(lit.NearSpot.Position * scale)
	lit.Wide.CFrame = at * CFrame.new(lit.WideSpot.Position * scale)
end

-- The drum of `beat` is met at `tip` (in the holder's space `frame`; the bass drum's: between the two tips): lit there. `size`: the
-- drum's, `scale`: the hold's. Where the skin is (world).
function drumFx.Hit(kit: TKit, beat: number, tip: Vector3, frame: CFrame, size: number, scale: number): Vector3
	local lit, drum = kit.Lit[beat], kit.Spec.Kit[beat]
	local turned = CFrame.Angles(0, rad(drum.Turn), 0) * CFrame.Angles(rad(drum.Tilt), 0, 0)
	local out = if beat == Tune.BEATS then turned.ZVector else turned.YVector
	lit.At = turned + (tip - out * Tune.TIP_UNDER * scale)
	lit.Size, lit.HitAt, lit.IsOn = size, now, true
	layLit(lit, frame)
	local at = (frame * lit.At).Position
	flash(at + UP * 0.6, if beat == Tune.BEATS then Tune.LIGHT * 1.4 else Tune.LIGHT)
	return at
end

-- The stick on the skin, and the two clicked together.
function drumFx.Tip(at: Vector3, size: number)
	burst("Tip", { Flash = 1, Cubes = math.random(3, 5) }, at, UP, size)
end

-- A body met by a front, the `count`th of its wave (count them: the house's own hit bursts are held to STRUCK_MOST a wave too).
function drumFx.Struck(at: Vector3, count: number)
	if count > Tune.STRUCK_MOST then return end
	burst("Struck", { Flash = 1, Cubes = if count > 2 then 1 else 2 }, at, UP, 1)
end

-- How far a front of `wave` is, `age` after its hit.
local function frontAt(wave: TWave, age: number): number
	return DrumCore.Run(wave.Beat, age + DrumCore.Tune.HIT, nil) * wave.Area
end

-- The wave of `beat` leaves from under `at` (the drum), for `way`. `area`: how much further its holder's passives send it.
function drumFx.Wave(beat: number, at: Vector3, way: Vector3, area: number)
	local kind = DrumCore.Wave(beat)
	local floor = floorUnder(at)
	local wave: TWave = {
		Kind = kind,
		Beat = beat,
		At = if kind.High then floor + UP * kind.High else floor + UP * 0.08,
		Way = way,
		BornAt = now,
		Crests = 0,
		Arcs = {},
		Area = area,
	}
	for index = 1, if kind.Half >= 180 then 4 else math.ceil(kind.Half / 62) do
		wave.Arcs[index] = takeArc()
	end
	waves[#waves + 1] = wave
end

-- An end of a strip on a circle about `middle`, `angle` off `way` and `radius` out. `lean`: its breadth goes up, tipped out by that much.
local function layEnd(
	attachment: Attachment,
	middle: Vector3,
	way: Vector3,
	angle: number,
	radius: number,
	lean: number?
)
	local out = CFrame.fromAxisAngle(UP, -angle):VectorToWorldSpace(way)
	local breadth = if lean then (UP + out * lean).Unit else out
	attachment.CFrame = CFrame.fromMatrix(middle + out * radius, out:Cross(UP), breadth)
end

-- One strip as an arc of that circle, from `from` to `to` (radians off `way`), `width` broad and as see-through as `clear`.
local function layArc(
	strip: TStrip,
	middle: Vector3,
	way: Vector3,
	from: number,
	to: number,
	radius: number,
	width: number,
	clear: NumberSequence,
	lean: number?
)
	layEnd(strip.A, middle, way, from, radius, lean)
	layEnd(strip.B, middle, way, to, radius, lean)
	local control = 4 / 3 * math.tan((to - from) / 4) * radius
	local beam = strip.Beam
	beam.CurveSize0, beam.CurveSize1 = control, control
	beam.Width0, beam.Width1 = width, width
	if strip.Clear ~= clear then
		strip.Clear = clear
		beam.Transparency = clear
	end
	show(strip, true)
end

local function crest(wave: TWave, radius: number, half: number)
	local places = math.max(math.floor(2 * half * radius / Tune.CREST_EVERY), 2)
	local tall = wave.Kind.Tall or 1
	for index = 1, places do
		local angle = -half * 0.86 + 1.72 * half * (index - math.random()) / places
		local out = CFrame.fromAxisAngle(UP, -angle):VectorToWorldSpace(wave.Way)
		local at = wave.At + out * radius
		if (at - eye).Magnitude < Tune.LENS then continue end
		burst("Crest", { Cubes = burstLayers.Roll(Tune.CREST_CUBES) }, at, (UP + out * 0.45).Unit, 0.75 + tall * 0.2)
	end
end

-- An arc's own two ends melt away; a whole ring has none.
local function clearOf(isFirst: boolean, isLast: boolean, fade: number): NumberSequence
	local step = math.floor(fade * CLEAR_STEPS + 0.5)
	local key = step * 4 + (if isFirst then 1 else 0) + (if isLast then 2 else 0) + 1
	local kept = clears[key]
	if kept then return kept end
	local clear = 0.06 + 0.94 * step / CLEAR_STEPS
	local made = NumberSequence.new({
		NumberSequenceKeypoint.new(0, if isFirst then 1 else clear),
		NumberSequenceKeypoint.new(0.25, clear),
		NumberSequenceKeypoint.new(0.75, clear),
		NumberSequenceKeypoint.new(1, if isLast then 1 else clear),
	})
	clears[key] = made
	return made
end

local function stepWave(wave: TWave): boolean
	local kind = wave.Kind
	local age = now - wave.BornAt
	if age > kind.Seconds + Tune.LINGER then
		for _, arc in wave.Arcs do
			show(arc.Floor, false)
			show(arc.Wall, false)
			show(arc.Line, false)
			freeArcs[#freeArcs + 1] = arc
		end
		return false
	end
	local front = frontAt(wave, age)
	local onFront = drumFx.OnFront
	if onFront then onFront(wave, front) end
	local radius = math.max(front, 0.6)
	local u = math.clamp(age / kind.Seconds, 0, 1)
	-- A blow's force goes out with its distance: lower and clearer from half way.
	local fade = math.clamp((age - kind.Seconds * 0.45) / (kind.Seconds * 0.55 + Tune.LINGER), 0, 1)
	local half = rad(kind.Half)
	local count = #wave.Arcs
	local isRing = kind.Half >= 180
	-- A line in the air, or a swell over the floor.
	local thick, wideMost, tallMost = kind.Thick or 0, kind.Wide or 0, kind.Tall or 1
	for index, arc in wave.Arcs do
		local clear = clearOf(index == 1 and not isRing, index == count and not isRing, fade)
		local from, to = -half + 2 * half * (index - 1) / count, -half + 2 * half * index / count
		if kind.High then
			-- Tipped, so it is seen from over it and from its side.
			layArc(
				arc.Line,
				wave.At,
				wave.Way,
				from,
				to,
				radius,
				thick * math.min(0.3 + radius / 9, 1) * (1 - 0.35 * u),
				clear,
				1.1
			)
		else
			local wide = math.min(wideMost, radius * 0.95)
			layArc(arc.Floor, wave.At, wave.Way, from, to, radius - wide * 0.43, wide, clear)
			local tall = tallMost * math.min(0.4 + radius / (tallMost * 2.2), 1) * (1 - 0.64 * u)
			layArc(arc.Wall, wave.At + UP * tall * 0.47, wave.Way, from, to, radius - 0.1, tall, clear, 0.3)
		end
	end
	local due = Tune.CREST_AT[wave.Crests + 1]
	if due and u >= due then
		wave.Crests += 1
		if not kind.High then crest(wave, radius, half) end
	end
	return true
end

-- `frame`: the holder's space now.
function drumFx.StepKit(kit: TKit, frame: CFrame)
	for _, lit in kit.Lit do
		if lit.IsOn then layLit(lit, frame) end
	end
end

-- A holder's kit is put away: the lights on it go at once, its waves run on.
function drumFx.Drop(kit: TKit)
	kit.Folder:Destroy()
end

function drumFx.Step(clock: number)
	now = clock
	eye = Workspace.CurrentCamera.CFrame.Position
	local index = 1
	while index <= #waves do
		if stepWave(waves[index]) then
			index += 1
		else
			table.remove(waves, index)
		end
	end
	for _, light in lights do
		if not light.Light.Enabled then continue end
		local left = 1 - (now - light.At) / Tune.LIGHT_SECONDS
		light.Light.Enabled = left > 0
		light.Light.Brightness = light.Bright * math.max(left, 0)
	end
	kitLayers.EndFrame(layers)
end

return drumFx
