-- The Poison Flask as it is seen, in the house look (VFX.md 30: glowing pixels, square rings), in its own poison green
-- (VFX.md 46: a special keeps its element's colour). In the hand fumes curl off the stopper and bubbles pop out of the
-- wax. Thrown, a copy of the flask leaves the hand in a puff, tumbles end over end along its lob shaking off drops, and
-- breaks: a flash and a ring, the glass flying apart, a crown of poison thrown up, a mist, the cork popping up and
-- spinning down where it broke. The puddle is smog: a ring of it rolls out along the floor to the reach, a bank of it
-- churns low over the reach for its life with glowing spores rising out of it, curls roll back in at its edge (where
-- the damage stops), a dark stain under it reads the reach from above, and at its end it lifts off. A body standing in
-- it stirs a puff and spores each tick; one it kills melts. Sizes in first person are a quarter (VFX.md 46's
-- CLOSE_SCALE).
-- The look is on templates at ReplicatedStorage.Effects.FlaskFx, a place instance, not Rojo, made by
-- Assets/effects/flask (its README.md); a template the place lacks is skipped, so this ships before they are pasted:
-- the flask still flies and its cork pops, which are parts made here.
-- No --!native: this is engine calls end to end.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local GraphicsQualityController = require(script.Parent.Parent.Controllers.GraphicsQualityController)
local kitLayers = require(script.Parent.kitLayers)
local burstLayers = require(script.Parent.burstLayers)
local heldRide = require(script.Parent.heldRide)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local TData = require(ReplicatedStorage.Types.TData)

local flaskFx = {}

-- Called where a flask breaks, for the view's shake and the sounds (FlaskController sets it): the floor its smog was
-- laid on (nil when none was) and the flying copy Throw returned, gone now.
flaskFx.OnBroke = nil :: ((at: Vector3, smog: Vector3?, flying: BasePart) -> ())?
-- Called where a popped cork comes to rest.
flaskFx.OnCorkLanded = nil :: ((at: Vector3) -> ())?

type TLayers = kitLayers.TLayers

local emit = burstLayers.Emit
local roll = burstLayers.Roll

local KIT = "FlaskFx"
local UP = Vector3.yAxis

-- The poison's ramp (make_poisonflask.py's L) and the wax (WAX), for the parts made here.
local GREEN = Color3.fromRGB(120, 214, 40)
local WAX = Color3.fromRGB(206, 88, 180)

local Tune = table.freeze({
	-- Counts a burst throws, by template and layer (a NumberRange each, so no two match).
	SHATTER = {
		Core = NumberRange.new(1, 1),
		-- The first frame, light and deep; a third of the crown in the murk; a body of globs (VFX.md 68).
		Bars = NumberRange.new(4, 5),
		DarkBars = NumberRange.new(3, 4),
		Frame = NumberRange.new(1, 1),
		Glass = NumberRange.new(10, 14),
		Crown = NumberRange.new(10, 13),
		CrownShade = NumberRange.new(5, 6),
		Goo = NumberRange.new(6, 8),
		Spray = NumberRange.new(10, 14),
		Streaks = NumberRange.new(8, 10),
		Mist = NumberRange.new(3, 4),
		Afterglow = NumberRange.new(1, 1),
		Pops = NumberRange.new(4, 6),
		Glints = NumberRange.new(8, 12),
	},
	RELEASE = { Frame = NumberRange.new(1, 1), Pixels = NumberRange.new(5, 7) },
	ROLL = { Puff = NumberRange.new(2, 2) },
	CURL = { Puff = NumberRange.new(1, 1) },
	-- A body in the smog is stirred every tick, a crowd at once: one puff a body.
	STIR = { Puff = NumberRange.new(1, 1), Spores = NumberRange.new(1, 2) },
	MELT = {
		Bubbles = NumberRange.new(8, 12),
		Fumes = NumberRange.new(3, 4),
		Drops = NumberRange.new(6, 9),
		Glints = NumberRange.new(4, 6),
	},
	-- The radius the smog is drawn to (make_flask_effects_rbxmx.py's PUDDLE_RADIUS); grown in code to another.
	FOG_DRAWN = 9,
	-- First person draws a quarter of the size (VFX.md 46); the held fumes, born round the stopper close to the eye,
	-- half.
	CLOSE_SCALE = 0.25,
	CLOSE_HELD = 0.5,
	-- The held box on the stopper's top: where the fumes and bubbles are born.
	HELD_BOX = Vector3.new(0.5, 0.5, 0.5),
	-- A thrown flask turns end over end this many radians a second about the way across its flight.
	TUMBLE = 15,
	-- The cork pops up this fast (studs a second), out along the throw this fast and to the side up to this, falls
	-- at CORK_GRAVITY spinning CORK_SPIN radians a second, lies where it lands and goes with its puddle (or after
	-- CORK_LIE seconds with none under it).
	CORK_UP = NumberRange.new(20, 26),
	CORK_OUT = NumberRange.new(3, 6),
	CORK_SIDE = 3,
	CORK_GRAVITY = 70,
	CORK_SPIN = 18,
	CORK_LIE = 1.2,
	CORK_SIZE = Vector3.new(0.55, 0.4, 0.55),
	-- The stain lies this far over the floor. The roll goes out this many ways along it, tipped up this much.
	STAIN_LIFT = 0.06,
	ROLL_WAYS = 10,
	ROLL_TIP = 0.12,
	-- The bank is born in a flat box this share of the reach across (its corners inside the circle) and this high.
	BANK_SHARE = 0.7,
	BANK_LIFT = 1.4,
	-- Curls a second at the edge, times the graphics Scale (each is one particle, which fxBudget never thins).
	CURL_RATE = 6,
	-- Its last DRY seconds the bank stops and every puff in it lifts off this fast; its box goes BANK_AFTER later, when
	-- the last of them are gone (destroyed sooner, they vanish in one frame).
	DRY = 0.9,
	LIFT = 8,
	BANK_AFTER = 2.4,
	-- Its light: come up over SPREAD seconds, this bright, this far a stud of radius, breathing by BREATH at
	-- BREATH_RATE.
	SPREAD = 0.4,
	LIGHT = 1.2,
	LIGHT_RANGE = 1.4,
	LIGHT_BREATH = 0.35,
	LIGHT_RATE = 1.1,
})

-- A holder's fumes: an unseen box riding the stopper, the Held emitters in it (locked to it), as authored.
type THeld = {
	Box: BasePart,
	BoxWeld: Weld,
	Emitters: { ParticleEmitter },
	Sizes: { NumberSequence },
	IsOn: boolean,
	IsClose: boolean,
}

-- A flask in the air: its copy (its drips ride it), the drawn path (its first leg from the hand), how far into it,
-- which way it turns, and what it leaves when it breaks.
type TFlight = {
	Part: BasePart,
	Path: GunsCore.TLobPath,
	Age: number,
	Axis: Vector3,
	Turn: CFrame,
	Floor: Vector3?,
	Normal: Vector3?,
	Way: Vector3,
	Puddle: TData.TGunPuddle?,
}

-- A puddle lying: where (its +Y up off the floor) and how wide, the part its light hangs on, the light, the box its
-- bank is born in and those emitters, how old it is and how long it lies, whether its bank has lifted off, when its
-- next curl comes and the seconds between curls, and its light's own beat.
type TPuddle = {
	Frame: CFrame,
	Radius: number,
	Core: BasePart,
	Light: PointLight,
	Bank: BasePart,
	BankEmitters: { ParticleEmitter },
	Age: number,
	Seconds: number,
	IsDry: boolean,
	NextCurl: number,
	CurlGap: number,
	Phase: number,
}

-- A cork popped off: where it is and how it flies, the axis it spins about, its turn, the floor it lands on (nil over
-- nothing), whether it has landed, how old it is and how long it lasts.
type TCork = {
	Part: BasePart,
	At: Vector3,
	Velocity: Vector3,
	SpinAxis: Vector3,
	Turn: CFrame,
	FloorY: number?,
	IsLying: boolean,
	Age: number,
	LieUntil: number,
}

local kit = kitLayers.New({ Frame = true, Stain = true })
local helds: { [any]: THeld } = {}
local flights: { TFlight } = {}
local puddles: { TPuddle } = {}
local corks: { TCork } = {}
local random = Random.new()

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	local folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function place(name: string, at: Vector3, up: Vector3?, size: number?): TLayers?
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return nil end
	return kitLayers.PlaceSized(kit, name, size or 1, at, up)
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3?, size: number?)
	local layers = place(name, at, up, size)
	if not layers then return end
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	return part
end

-- A copy of each emitter of template `name` in `box`, running on their own while enabled; nil while the place lacks it.
local function emittersInto(name: string, box: BasePart): { ParticleEmitter }?
	local folder = templates()
	local template = if folder then folder:FindFirstChild(name) else nil
	if not template then return nil end
	local made = {}
	for _, child in template:GetChildren() do
		if not child:IsA("ParticleEmitter") then continue end
		local emitter = child:Clone()
		emitter.Enabled = false
		emitter.Parent = box
		made[#made + 1] = emitter
	end
	return made
end

-- ================================================================ In the hand

local function heldOf(key: any): THeld?
	local found = helds[key]
	if found then return found end
	-- Not made, then thrown away, every frame while the place lacks the template.
	local folder = templates()
	if not folder or not folder:FindFirstChild("Held") then return nil end
	local box = newPart("FlaskFumes")
	box.Transparency = 1
	box.Size = Tune.HELD_BOX
	local emitters = emittersInto("Held", box)
	if not emitters then
		box:Destroy()
		return nil
	end
	local sizes = table.create(#emitters)
	for index, emitter in emitters do
		sizes[index] = emitter.Size
	end
	found = {
		Box = box,
		BoxWeld = heldRide.Weld(box),
		Emitters = emitters,
		Sizes = sizes,
		IsOn = false,
		IsClose = false,
	}
	helds[key] = found
	return found
end

-- `key`'s flask (a character) is drawn on `host` (the Handle it is drawn with, where it stands as `top` is read) with
-- its stopper's top at `top`, the flask standing along `up`: its fumes and bubbles ride it while `isHolding`.
-- `isClose`: the holder's own first person, where they are drawn smaller.
function flaskFx.Held(key: any, host: BasePart, top: Vector3, up: Vector3, isHolding: boolean, isClose: boolean)
	local found = heldOf(key)
	if not found then return end
	heldRide.Place(found.BoxWeld, host, host.CFrame:Inverse(), kitLayers.Aimed(top, up))
	if not found.Box.Parent then found.Box.Parent = Workspace end
	if isHolding ~= found.IsOn then
		found.IsOn = isHolding
		for _, emitter in found.Emitters do
			emitter.Enabled = isHolding
		end
	end
	if isClose == found.IsClose then return end
	found.IsClose = isClose
	local scale = if isClose then Tune.CLOSE_HELD else 1
	for index, emitter in found.Emitters do
		local keys = found.Sizes[index].Keypoints
		local scaled = table.create(#keys)
		for at, point in keys do
			scaled[at] = NumberSequenceKeypoint.new(point.Time, point.Value * scale, point.Envelope * scale)
		end
		emitter.Size = NumberSequence.new(scaled)
	end
end

-- The holder `key` has put the flask away: its fumes go. What it threw flies on.
function flaskFx.Drop(key: any)
	local found = helds[key]
	if not found then return end
	helds[key] = nil
	found.Box:Destroy()
end

-- ================================================================ The throw

-- A flask leaves the hand: `body` is the held flask's mesh (copied to fly), `bodyFrame` where it is drawn now. It flies
-- `path` (GunsCore.Lob, from the head), its first leg drawn from the hand instead: the same fall onto the same first
-- stop in the same time, so it leaves the hand and breaks where the server deals it. It breaks over `floor` (nil over
-- nothing) and leaves `puddle` there. `way` is the throw's flat way; `isClose` the holder's own first person.
function flaskFx.Throw(
	body: BasePart,
	bodyFrame: CFrame,
	path: GunsCore.TLobPath,
	floor: Vector3?,
	normal: Vector3?,
	puddle: TData.TGunPuddle?,
	way: Vector3,
	isClose: boolean
): BasePart
	local from = bodyFrame.Position
	burst("Release", Tune.RELEASE, from, way, if isClose then Tune.CLOSE_SCALE else 1)

	local leg = path.Legs[1]
	local seconds = leg.Seconds
	local drawn = table.clone(path)
	if seconds > 1e-3 then
		local stop = GunsCore.LobPoint(leg, path.Gravity, seconds)
		drawn.Legs = {
			{
				From = from,
				Velocity = (stop - from) / seconds + UP * (0.5 * path.Gravity * seconds),
				Start = 0,
				Seconds = seconds,
			},
		}
	end

	local copy = body:Clone()
	copy.Anchored = true
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy.Transparency = 0
	copy.LocalTransparencyModifier = 0
	-- Only its look flies: its joints and anything else hung on the held one stay behind.
	for _, child in copy:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("DataModelMesh") then child:Destroy() end
	end
	copy.CFrame = bodyFrame
	copy.Parent = Workspace

	local folder = templates()
	local template = if folder then folder:FindFirstChild("Drips") else nil
	if template and template:IsA("Attachment") then
		local drips = template:Clone()
		for _, child in drips:GetChildren() do
			if child:IsA("ParticleEmitter") then child.Enabled = true end
		end
		drips.Parent = copy
	end

	local flat = Vector3.new(way.X, 0, way.Z)
	local flatWay = if flat.Magnitude > 1e-3 then flat.Unit else Vector3.zAxis
	flights[#flights + 1] = {
		Part = copy,
		Path = drawn,
		Age = 0,
		Axis = flatWay:Cross(UP),
		Turn = bodyFrame.Rotation,
		Floor = floor,
		Normal = normal,
		Way = flatWay,
		Puddle = puddle,
	}
	return copy
end

-- ================================================================ The puddle

-- A puddle `puddle.Radius` wide on `floor` (its up `normal`) for its Seconds: the stain under it (one flat particle,
-- its copy given the puddle's lifetime), the roll out to its edge, its light, and the bank over it.
local function lay(floor: Vector3, normal: Vector3, puddle: TData.TGunPuddle)
	local up = if normal.Magnitude > 1e-3 then normal.Unit else UP
	local radius, seconds = puddle.Radius, puddle.Seconds
	local size = radius / Tune.FOG_DRAWN
	local frame = kitLayers.Aimed(floor, up)

	-- Not through fxBudget: it is where the damage is, so it is drawn whatever the tier and wherever the camera looks
	-- (a ground warning's rule).
	local layers = place("FogStain", floor + up * Tune.STAIN_LIFT, up, size)
	if layers then
		for _, emitter in layers.Emitters do
			-- Per copy: each holds the lifetime it was last given.
			if emitter.Lifetime.Min ~= seconds then emitter.Lifetime = NumberRange.new(seconds) end
			emitter:Emit(1)
		end
	end

	local turn = random:NextNumber(0, math.pi * 2)
	for index = 1, Tune.ROLL_WAYS do
		local angle = turn + index / Tune.ROLL_WAYS * math.pi * 2
		local out = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
		burst("FogRoll", Tune.ROLL, floor + up, (out + up * Tune.ROLL_TIP).Unit, size)
	end

	local core = newPart("FlaskPuddleLight")
	core.Transparency = 1
	core.Size = Vector3.one * 0.2
	core.CFrame = frame * CFrame.new(0, 1, 0)
	core.Parent = Workspace
	local light = Instance.new("PointLight")
	light.Color = GREEN
	light.Brightness = 0
	light.Range = radius * Tune.LIGHT_RANGE
	light.Shadows = false
	light.Parent = core

	local across = radius * 2 * Tune.BANK_SHARE
	local bank = newPart("FlaskSmog")
	bank.Transparency = 1
	bank.Size = Vector3.new(across, 0.5, across)
	bank.CFrame = frame * CFrame.new(0, Tune.BANK_LIFT, 0)
	bank.Parent = Workspace
	-- A Rate never passes through fxBudget: the bank is thinned here by the graphics Scale, read as each puddle is
	-- laid, so a puddle (4 s) follows a change of the setting without a listener.
	local scale = GraphicsQualityController.Scale()
	local emitters = emittersInto("FogBank", bank) or {}
	for _, emitter in emitters do
		emitter.Rate *= scale
		emitter.Enabled = true
	end

	puddles[#puddles + 1] = {
		Frame = frame,
		Radius = radius,
		Core = core,
		Light = light,
		Bank = bank,
		BankEmitters = emitters,
		Age = 0,
		Seconds = seconds,
		IsDry = false,
		NextCurl = 0.25,
		CurlGap = 1 / (Tune.CURL_RATE * scale),
		Phase = random:NextNumber(0, math.pi * 2),
	}
end

-- A curl rolling back in at a random spot on `puddle`'s edge.
local function curl(puddle: TPuddle)
	local frame = puddle.Frame
	local angle = random:NextNumber(0, math.pi * 2)
	local out = frame:VectorToWorldSpace(Vector3.new(math.cos(angle), 0, math.sin(angle)))
	local at = frame.Position + out * puddle.Radius * random:NextNumber(0.9, 1.02) + frame.UpVector * 0.8
	burst("FogCurl", Tune.CURL, at, (-out + frame.UpVector * 0.9).Unit)
end

-- The end of `puddle`'s life: its bank stops, and every puff still in it lifts off.
local function liftOff(puddle: TPuddle)
	puddle.IsDry = true
	for _, emitter in puddle.BankEmitters do
		emitter.Enabled = false
		-- Every live particle of an emitter takes its Acceleration.
		emitter.Acceleration = UP * Tune.LIFT
	end
	task.delay(Tune.BANK_AFTER, puddle.Bank.Destroy, puddle.Bank)
end

-- One puddle's frame (its light, its bank lifting off, its curls: the stain is a particle on its own); false once it
-- has gone.
local function stepPuddle(puddle: TPuddle, dt: number): boolean
	puddle.Age += dt
	local age, seconds = puddle.Age, puddle.Seconds
	if age >= seconds then
		puddle.Core:Destroy()
		return false
	end

	local shown = math.min(age / Tune.SPREAD, 1) * math.clamp((seconds - age) / Tune.DRY, 0, 1)
	local breath = 1 + Tune.LIGHT_BREATH * math.sin(age * Tune.LIGHT_RATE * math.pi * 2 + puddle.Phase)
	puddle.Light.Brightness = Tune.LIGHT * breath * shown
	if puddle.IsDry then return true end
	if age > seconds - Tune.DRY then
		liftOff(puddle)
		return true
	end

	while age >= puddle.NextCurl do
		puddle.NextCurl += puddle.CurlGap * random:NextNumber(0.5, 1.5)
		curl(puddle)
	end
	return true
end

-- ================================================================ The break

local function popCork(at: Vector3, way: Vector3, floor: Vector3?, lie: number)
	local part = newPart("FlaskCork")
	part.Material = Enum.Material.SmoothPlastic
	part.Color = WAX
	part.Size = Tune.CORK_SIZE
	part.CFrame = CFrame.new(at)
	part.Parent = Workspace
	local side = way:Cross(UP)
	corks[#corks + 1] = {
		Part = part,
		At = at,
		Velocity = UP * random:NextNumber(Tune.CORK_UP.Min, Tune.CORK_UP.Max)
			+ way * random:NextNumber(Tune.CORK_OUT.Min, Tune.CORK_OUT.Max)
			+ side * random:NextNumber(-Tune.CORK_SIDE, Tune.CORK_SIDE),
		SpinAxis = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-1, 1), random:NextNumber(-1, 1)).Unit,
		Turn = CFrame.identity,
		FloorY = if floor then floor.Y + Tune.CORK_SIZE.Y / 2 else nil,
		IsLying = false,
		Age = 0,
		LieUntil = lie,
	}
end

local function shatter(flight: TFlight)
	local path = flight.Path
	local at = path.At
	local surface = path.Surface
	local up = if surface then surface.Normal else UP
	burst("Shatter", Tune.SHATTER, at, up, 1)
	local puddle, floor, normal = flight.Puddle, flight.Floor, flight.Normal
	local smog: Vector3? = nil
	if puddle and floor and normal then
		lay(floor, normal, puddle)
		smog = floor
	end
	popCork(at + up * 0.5, flight.Way, floor, if puddle then puddle.Seconds else Tune.CORK_LIE)
	local onBroke = flaskFx.OnBroke
	if onBroke then onBroke(at, smog, flight.Part) end
end

local function stepFlight(flight: TFlight, dt: number): boolean
	flight.Age += dt
	local path = flight.Path
	local leg = path.Legs[1]
	local t = math.min(flight.Age, path.Seconds)
	local at = GunsCore.LobPoint(leg, path.Gravity, t)
	flight.Turn = CFrame.fromAxisAngle(flight.Axis, -Tune.TUMBLE * dt) * flight.Turn
	flight.Part.CFrame = CFrame.new(at) * flight.Turn
	if flight.Age < path.Seconds then return true end

	flight.Part:Destroy()
	shatter(flight)
	return false
end

local function stepCork(cork: TCork, dt: number): boolean
	cork.Age += dt
	if cork.Age >= cork.LieUntil then
		cork.Part:Destroy()
		return false
	end
	-- Landed for good: a Vector3 holds floats, so the floor height written into At can round a hair over FloorY, and a
	-- test of the height saw it fall and land (and sound) again every frame.
	if cork.IsLying then return true end

	cork.Velocity -= UP * Tune.CORK_GRAVITY * dt
	cork.At += cork.Velocity * dt
	cork.Turn = CFrame.fromAxisAngle(cork.SpinAxis, Tune.CORK_SPIN * dt) * cork.Turn
	local floorY = cork.FloorY
	if floorY and cork.At.Y <= floorY then
		cork.IsLying = true
		cork.At = Vector3.new(cork.At.X, floorY, cork.At.Z)
		-- Lands on its side, a little turned.
		cork.Turn = CFrame.Angles(0, random:NextNumber(0, math.pi * 2), math.pi / 2)
		local onLanded = flaskFx.OnCorkLanded
		if onLanded then onLanded(cork.At) end
	end
	cork.Part.CFrame = CFrame.new(cork.At) * cork.Turn

	return true
end

-- ================================================================ Bodies in it

-- A body standing in a puddle took its tick: a puff and spores stirred up round its `feet`.
function flaskFx.Sizzle(feet: Vector3)
	burst("FogStir", Tune.STIR, feet + UP * 0.8, UP, 1)
end

-- A body the poison killed lies at `at`: it melts.
function flaskFx.Melt(at: Vector3)
	burst("Melt", Tune.MELT, at, UP, 1)
end

-- Each frame, after everything thrown that frame: `dt` is the frame's seconds on the place's clock.
function flaskFx.Step(dt: number)
	for index = #flights, 1, -1 do
		if stepFlight(flights[index], dt) then continue end
		flights[index] = flights[#flights]
		flights[#flights] = nil
	end
	for index = #puddles, 1, -1 do
		if stepPuddle(puddles[index], dt) then continue end
		puddles[index] = puddles[#puddles]
		puddles[#puddles] = nil
	end
	for index = #corks, 1, -1 do
		if stepCork(corks[index], dt) then continue end
		corks[index] = corks[#corks]
		corks[#corks] = nil
	end
	kitLayers.EndFrame(kit)
end

return flaskFx
