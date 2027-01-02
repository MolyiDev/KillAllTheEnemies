-- The Vacuum as it is seen. While it runs the air itself streams in: twelve thick strokes winding down to the mouth over
-- the whole of what it reaches, the floor's own bricks lifted and drawn in after them, chips torn off the bodies, all of it
-- faster and tighter the nearer it is. Each body goes down with a gulp: a flash, crumbs, a kick
-- (vacuumMotion), and its bricks are kept. Full, it draws one breath and coughs: the same strokes blown out, clouds
-- of voxels down the cone, and a storm of the bricks it ate.
-- Templates: ReplicatedStorage.Effects.VacuumFx (make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxBudget = require(script.Parent.Parent.fxBudget)
local fxLater = require(script.Parent.Parent.fxLater)
local kitLayers = require(script.Parent.Parent.kitLayers)
local motorParts = require(script.Parent.Parent.motorParts)
local swallows = require(script.Parent.Parent.swallows)
local thrownPieces = require(script.Parent.Parent.thrownPieces)
local vacuumMotion = require(script.Parent.Parent.vacuumMotion)

local vacuumFx = {}

local V = Vector3.new
local UP = Vector3.yAxis
local KIT = "VacuumFx"
local range = NumberRange.new
local REST = vacuumMotion.Tune.BLAST_AT + vacuumMotion.Tune.BLAST_REST

local Tune = table.freeze({
	-- From the palm (the held frame, at full size): the mouth's middle and the end of the exhaust pipe.
	MOUTH = V(0, 0.95, -3.95),
	PIPE = V(0, 2.35, -0.25),
	-- The air's cone: its far end from the feet, how high that is, and how wide and tall it is there (half).
	FAR = 18,
	FAR_UP = 4.2,
	WIDE = 8.8,
	TALL = 6.4,
	-- The share of the strokes that come in over the heads, where they are seen; the rest run low, between the bodies.
	OVER = 0.8,
	-- Before something this wide (a boss: studs, its half width) the cone ends on its front, this far into it, or all of it is
	-- drawn inside the thing.
	BIG = 1.8,
	BIG_IN = 0.6,
	BIG_LEAST = 6.5,
	-- And at the mouth.
	THROAT = 0.42,
	-- A stroke: how many there are, seconds from the far end to the mouth, how far behind its head its tail is (seconds), its
	-- width out there and at the mouth, and how far round it winds (radians).
	STREAMS = 12,
	SECONDS = range(0.42, 0.6),
	TAIL = 0.24,
	WIDTH = 3.4,
	WIDTH_NEAR = 1.2,
	WINDS = 2.3,
	-- First person: everything near the eye is thinner.
	CLOSE_WIDTH = 1,
	CLOSE_NEAR = 0.2,
	CLOSE_SNATCH = 0.55,
	-- One that follows a body in: seconds, width.
	SNATCH_SECONDS = 0.34,
	SNATCH_WIDTH = 3,
	-- Blown out on a Blast.
	OUT_SECONDS = range(0.15, 0.26),
	OUT_FAR = 25,
	OUT_WIDE = 17,
	OUT_TALL = 9,
	OUT_WIDTH = 2.8,
	OUT_TAIL = 0.07,
	-- Bricks on their way in: at most, lifted off the floor a second, how they fly.
	BITS = 26,
	LIFTS = 16,
	BIT_SPEED = range(7, 58),
	BIT_RAMP = 0.5,
	BIT_GRIP = 9,
	BIT_SWIRL = 13,
	BIT_LIFE = 1.2,
	-- Off the bodies: one of each this many ticks' bites, at most this many a tick.
	TEAR_EVERY = 3,
	TEARS = 3,
	-- The mouth's own voxels a second, and the dust's.
	MOTES = 26,
	-- Off a boss: bricks a mouthful, seconds to the mouth. And full with nobody at the trigger, leaks a second.
	MOUTHFUL = 4,
	MOUTHFUL_AFTER = 0.26,
	LEAKS = 1.6,
	DEEP = 12,
	DRAGS = 9,
	PUFFS = 5,
	-- What a Blast throws: bricks by when, and how.
	BRICKS_MOST = 64,
	BRICKS = { 16, 14, 12, 8 },
	BRICKS_AT = { 0, 0.03, 0.07, 0.12 },
	BRICK_OUT = range(34, 92),
	BRICK_UP = range(6, 30),
	BRICK_HALF = 32,
	EATEN = 24,
	-- The clouds down the cone: studs from the mouth, seconds after it.
	CLOUDS = { V(5, 0, 0), V(11.5, 0.035, 0.42), V(12, 0.045, -0.42), V(18.5, 0.08, 0.15) },
	-- The explosion's glow: studs ahead of the feet, over the floor, seconds after it.
	BURST_AHEAD = 9.5,
	BURST_UP = 3.6,
	BURST_AT = 0.03,
	WINDS_OUT = 5,
	SLAMS = 7,
	-- The mouth's light: running, a gulp's on top, a Blast's. Weak and violet: a magenta one turned the sand-coloured bodies
	-- beside it red.
	LIGHT = 0.06,
	LIGHT_GULP = 0.08,
	LIGHT_BLAST = 0.38,
	LIGHT_COLOR = Color3.fromRGB(150, 120, 255),
	LIGHT_RANGE = 14,
	-- First person's bursts at the mouth and on the bodies, of their size.
	CLOSE = 0.3,
	CLOSE_GATHER = 0.12,
	CLOSE_BODY = 0.6,
	-- Voxels drawn in with the breath before a Blast.
	GATHERED = 14,
	-- The view's answer to it: degrees (pitch, yaw, roll), shake, narrowing.
	BLAST_KICK = V(4.6, -0.8, -1.6),
	BLAST_SHAKE = 1.5,
	BLAST_ZOOM = 5,
})
local COUNTS = table.freeze({
	DRAG = { Dust = range(1, 1), Grit = range(1, 2) },
	GRAB = { Pixels = range(2, 3), Shade = range(1, 2) },
	GULP = { Core = range(1, 1), Crumbs = range(3, 4), Shade = range(1, 2) },
	PUFF = { Smoke = range(1, 2), Sparks = range(0, 1) },
	GATHER = { Glow = range(1, 1) },
	BOOM = {
		Core = range(1, 1),
		Bars = range(4, 5),
		DarkBars = range(3, 3),
		Sparks = range(8, 10),
		Fireball = range(8, 9),
		FireShade = range(5, 6),
	},
	-- VFX.md 51's counts.
	BURST = {
		Heart = range(1, 1),
		Afterglow = range(1, 1),
		Rays = range(12, 14),
		Streaks = range(16, 18),
		Pops = range(6, 7),
		Glints = range(12, 14),
		Shell = range(10, 12),
		ShellShade = range(6, 7),
	},
	CLOUD = { Fireball = range(4, 5), Shade = range(3, 4), Pixels = range(3, 4), Smoke = range(2, 2) },
	WIND = { Dust = range(2, 2), Grit = range(3, 4) },
	SLAM = { Press = range(1, 1), Pixels = range(3, 4) },
	LEAK = { Smoke = range(3, 4), Pixels = range(3, 4) },
})

local WHITE = Color3.new(1, 1, 1)
-- A stroke's shade from its head to its tail, over its picture's own white core and magenta glow. Never written while it
-- flies.
local LILAC, ROSE, DUSK = Color3.fromRGB(226, 176, 255), Color3.fromRGB(255, 206, 236), Color3.fromRGB(176, 130, 176)
local AIR = table.freeze({
	ColorSequence.new(WHITE),
	ColorSequence.new(WHITE, DUSK),
	ColorSequence.new(LILAC, DUSK),
	ColorSequence.new(ROSE),
})
local SNATCHED = ColorSequence.new(WHITE, ROSE)
-- The bricks it coughs out when it does not know what it ate.
local TOYS = table.freeze({
	Color3.fromRGB(236, 218, 180),
	Color3.fromRGB(122, 94, 66),
	Color3.fromRGB(110, 170, 86),
	Color3.fromRGB(90, 130, 200),
	Color3.fromRGB(240, 190, 60),
	Color3.fromRGB(196, 200, 210),
})

type TStream = {
	Beam: Beam,
	Head: Attachment,
	Tail: Attachment,
	Angle: number,
	-- How far out it starts (1 the far end) and how wide of the cone's middle it runs (1 its skin).
	From: number,
	Skin: number,
	Born: number,
	Seconds: number,
	Width: number,
	-- "In", "Out" or "Snatch" (from Spot).
	Kind: string,
	Spot: Vector3,
	IsShown: boolean,
}
type TBit = {
	Mover: motorParts.TMover,
	At: Vector3,
	Speed: Vector3,
	Born: number,
	Axis: Vector3,
	Spin: number,
	Angle: number,
}

local random = Random.new()
local kit = kitLayers.New({})
local bits = motorParts.NewPool("VacuumBits", Tune.BITS)
local bricks = thrownPieces.NewPool("VacuumBricks", Tune.BRICKS_MOST)
bricks.Landed = thrownPieces.BrickLanded
-- What Blasts owe a beat later, everybody's, on the frames' own clock (EndFrame).
local laters: fxLater.TCalls = {}
local floorClock = 0

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, burstLayers.Roll(count))
	end
end

local function between(span: NumberRange): number
	return random:NextNumber(span.Min, span.Max)
end

export type TOn = {
	Host: BasePart,
	Scale: number,
	IsClose: boolean,
	FloorParams: RaycastParams?,
	FloorUnder: (at: Vector3) -> (Vector3, Color3),
	Sound: (node: string, at: Vector3?) -> (),
	Loop: (node: string, isOn: boolean, level: number?) -> (),
	Answer: ((kick: Vector3, shake: number, zoom: number) -> ())?,
}
export type TFx = {
	On: TOn,
	Clock: number,
	Streams: { TStream },
	Turned: number,
	Suck: BasePart?,
	-- What each of its emitters is owed of a whole voxel.
	Owed: { [string]: number },
	Bits: { TBit },
	Eaten: { Color3 },
	-- Bodies dead in this tick's pull, what was bitten last (where, a colour of it), and when mouthfuls off a boss go down.
	Killed: number,
	BittenAt: Vector3,
	BittenOf: Color3,
	Mouthfuls: { number },
	Held: CFrame,
	Mouth: Vector3,
	Feet: Vector3,
	Way: Vector3,
	State: any,
	IsRunning: boolean,
	IsOpen: boolean,
	Fill: number,
	-- When the last Blast lands or landed, and whether it has.
	BlastAt: number,
	HasBlasted: boolean,
	-- This tick's bites: how many, and where what it eats is.
	TickAt: number,
	Torn: number,
	Side: number,
	Weight: number,
	Load: number,
	-- Where the cone ends for what stands in it (studs from the feet), and when that was last met.
	Far: number,
	FarAt: number,
	LampPlace: Attachment?,
	Lamp: PointLight?,
	Lit: number,
	LitDrawn: number,
	Shut: () -> Vector3?,
	Takes: (point: Vector3) -> boolean,
	End: () -> (),
}

local function newStream(source: Beam): TStream
	local head, tail = Instance.new("Attachment"), Instance.new("Attachment")
	head.Name, tail.Name = "VacuumHead", "VacuumTail"
	head.Parent, tail.Parent = Workspace.Terrain, Workspace.Terrain
	local beam = source:Clone()
	beam.Attachment0, beam.Attachment1 = head, tail
	beam.Enabled = false
	beam.Parent = Workspace.Terrain
	return {
		Beam = beam,
		Head = head,
		Tail = tail,
		Angle = 0,
		From = 1,
		Skin = 1,
		-- Dead, each let go a little after the last, so they never come in step.
		Born = -math.huge,
		Seconds = 0.5,
		Width = Tune.WIDTH,
		Kind = "In",
		Spot = Vector3.zero,
		IsShown = false,
	}
end

-- The machine as it is heard while it pulls, harder the fuller the bag (`share`): its own loop, and the one that comes
-- in with the load.
local function runLoops(self: TFx, isOn: boolean, share: number)
	self.On.Loop("Run", isOn, share)
	self.On.Loop("Load", isOn, share)
end

function vacuumFx.New(on: TOn): TFx
	bricks.FloorParams = on.FloorParams
	local self: TFx = {
		On = on,
		Clock = 0,
		Streams = {},
		Turned = 0,
		Suck = nil,
		Owed = {},
		Bits = {},
		Eaten = {},
		Killed = 0,
		BittenAt = Vector3.zero,
		BittenOf = TOYS[1],
		Mouthfuls = {},
		Held = CFrame.identity,
		Mouth = Vector3.zero,
		Feet = Vector3.zero,
		Way = -Vector3.zAxis,
		State = nil,
		IsRunning = false,
		IsOpen = false,
		Fill = 0,
		BlastAt = -math.huge,
		HasBlasted = true,
		TickAt = 0,
		Torn = 0,
		Side = 0,
		Weight = 0,
		Load = 0,
		Far = math.huge,
		FarAt = 0,
		LampPlace = nil,
		Lamp = nil,
		Lit = 0,
		LitDrawn = 0,
		Shut = nil :: any,
		Takes = nil :: any,
		End = nil :: any,
	}
	local isGone = false
	-- Its mouth, for what dies before it: none while it coughs, so what was still on its way falls.
	self.Shut = function(): Vector3?
		if isGone or (self.State and self.HasBlasted and vacuumMotion.BlastAge(self.State) < REST) then return nil end
		return self.Mouth
	end
	-- Only what dies ahead of it.
	self.Takes = function(point: Vector3): boolean
		local away = (point - self.Feet) * V(1, 0, 1)
		return away.Magnitude < 3 or away.Unit:Dot(self.Way) > 0.75
	end
	local source = template("Stream")
	if source and source:IsA("Beam") then
		for index = 1, Tune.STREAMS do
			self.Streams[index] = newStream(source)
		end
	end
	local suck = template(if on.IsClose then "SuckClose" else "Suck")
	if suck and suck:IsA("BasePart") then
		local part = suck:Clone()
		part.Parent = Workspace.Terrain
		self.Suck = part
	end
	local place = Instance.new("Attachment")
	place.Name = "VacuumLight"
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Range, lamp.Color, lamp.Brightness, lamp.Enabled =
		false, Tune.LIGHT_RANGE, Tune.LIGHT_COLOR, 0, false
	lamp.Parent = place
	place.Parent = Workspace.Terrain
	self.Lamp, self.LampPlace = lamp, place
	self.End = function()
		isGone = true
	end
	return self
end

local function dropBit(self: TFx, index: number)
	local list = self.Bits
	motorParts.Release(bits, list[index].Mover)
	list[index] = list[#list]
	list[#list] = nil
end

function vacuumFx.Destroy(self: TFx)
	self.End()
	swallows.Close(self)
	runLoops(self, false, 0)
	for _, stream in self.Streams do
		stream.Beam:Destroy()
		stream.Head:Destroy()
		stream.Tail:Destroy()
	end
	for index = #self.Bits, 1, -1 do
		dropBit(self, index)
	end
	if self.Suck then self.Suck:Destroy() end
	if self.LampPlace then self.LampPlace:Destroy() end
end

-- ================================================================ The air

-- The cone's frame this frame: from the mouth to its far end, its right and up.
local coneFrom, coneTo, coneRight, coneUp, coneFloor, coneOpen = Vector3.zero, Vector3.zero, Vector3.xAxis, UP, 0, 1

local function aimCone(self: TFx, far: number)
	local way = self.Way
	coneFrom = self.Mouth
	coneFloor = self.Feet.Y + 0.35
	coneTo = self.Feet + way * math.min(far, self.Far) + UP * Tune.FAR_UP
	-- Ended on something big, it is not as wide.
	coneOpen = math.clamp(self.Far / far, 0.6, 1)
	coneRight = V(-way.Z, 0, way.X)
	coneUp = UP
end

-- A place in it: `out` 0 at the mouth and 1 at the far end, `angle` round it, `skin` from its middle, `wide` and `tall` out there.
local function inCone(out: number, angle: number, skin: number, wide: number, tall: number): Vector3
	local open = Tune.THROAT * math.min(out * 6, 1)
	wide *= coneOpen
	tall *= coneOpen
	local at = coneFrom:Lerp(coneTo, out)
		+ coneRight * math.cos(angle) * (open + (wide - open) * out) * skin
		+ coneUp * math.sin(angle) * (open + (tall - open) * out ^ 0.8) * skin
	return if at.Y < coneFloor then V(at.X, coneFloor, at.Z) else at
end

-- Where a stroke is `age` seconds after it was let go.
local function streamAt(self: TFx, stream: TStream, age: number): Vector3
	local u = math.clamp(age / stream.Seconds, 0, 1)
	if stream.Kind == "Out" then
		local out = 1 - (1 - u) ^ 1.7
		return inCone(out, stream.Angle, stream.Skin, Tune.OUT_WIDE, Tune.OUT_TALL)
	end
	-- Slow to be caught, then faster and faster, winding tighter as it comes.
	local gone = u ^ 1.65
	if stream.Kind == "Snatch" then
		local side = coneRight * math.sin(gone * math.pi) * stream.Angle + UP * math.sin(gone * math.pi) * 0.9
		return stream.Spot:Lerp(self.Mouth, gone) + side
	end
	local out = stream.From * (1 - gone)
	return inCone(out, stream.Angle + Tune.WINDS * gone, stream.Skin, Tune.WIDE, Tune.TALL)
end

local function letGo(self: TFx, stream: TStream, kind: string)
	stream.Kind = kind
	stream.Born = self.Clock
	if kind == "Out" then
		stream.Seconds = between(Tune.OUT_SECONDS)
		stream.Skin = random:NextNumber(0.35, 1)
		stream.Width = Tune.OUT_WIDTH * random:NextNumber(0.7, 1.15)
	else
		stream.Seconds = between(Tune.SECONDS)
		-- Each on from the last by the golden angle: spread round the cone, never in rows.
		self.Turned = (self.Turned + 2.39996) % (math.pi * 2)
		-- (Less than half a turn short of where it ends up: it winds on its way.)
		stream.Angle = if random:NextNumber() < Tune.OVER then self.Turned / 2 - Tune.WINDS * 0.3 else self.Turned
		stream.From = random:NextNumber(0.42, 1.02)
		stream.Skin = random:NextNumber(0.6, 1)
		stream.Width = Tune.WIDTH * random:NextNumber(0.6, 1.25)
	end
	stream.Beam.Color = AIR[random:NextInteger(1, #AIR)]
end

local function show(stream: TStream, isShown: boolean)
	if stream.IsShown == isShown then return end
	stream.IsShown = isShown
	stream.Beam.Enabled = isShown
end

local function layStream(self: TFx, stream: TStream)
	local age = self.Clock - stream.Born
	local isOut = stream.Kind == "Out"
	local tail = if isOut then Tune.OUT_TAIL else Tune.TAIL
	if age <= 0 or age - tail >= stream.Seconds then
		show(stream, false)
		return
	end
	-- What has reached the end waits there while the rest runs in.
	local head = streamAt(self, stream, age)
	local since = age - tail
	local step = (math.min(age, stream.Seconds) - math.max(since, 0)) / 3
	local a, c = head, streamAt(self, stream, since)
	since = math.max(since, 0)
	local b1, b2 = streamAt(self, stream, since + step * 2), streamAt(self, stream, since + step)
	local long = (a - c).Magnitude
	if long < 0.15 then
		show(stream, false)
		return
	end
	-- A cubic through four places on its way (a Beam's own curve: its two ends and where each looks).
	local p1 = (b1 * 18 - b2 * 9 - a * 5 + c * 2) / 6
	local p2 = (b2 * 18 - b1 * 9 + a * 2 - c * 5) / 6
	local out, into = p1 - a, c - p2
	if out.Magnitude < 1e-3 or into.Magnitude < 1e-3 then
		show(stream, false)
		return
	end
	stream.Head.WorldCFrame = CFrame.lookAt(a, a + out) * CFrame.Angles(0, math.pi / 2, 0)
	stream.Tail.WorldCFrame = CFrame.lookAt(c, c + into) * CFrame.Angles(0, math.pi / 2, 0)
	local beam = stream.Beam
	beam.CurveSize0, beam.CurveSize1 = out.Magnitude, into.Magnitude
	-- Its width by how far from the mouth its head is (the picture thins it to its tail).
	local isClose = self.On.IsClose
	local far = math.clamp((head - self.Mouth).Magnitude / 14, 0, 1)
	local wide = (if isClose then Tune.CLOSE_NEAR else Tune.WIDTH_NEAR) * (1 - far)
		+ stream.Width * (if isClose then Tune.CLOSE_WIDTH else 1) * far ^ 0.7
	if stream.Kind == "Snatch" then wide = math.max(wide, stream.Width * (if isClose then 0.16 else 0.42)) end
	if isOut then
		wide *= math.clamp((stream.Seconds + tail - age) / tail, 0, 1)
	end
	wide *= math.min(age / 0.06, 1)
	beam.Width0, beam.Width1 = wide, wide * 0.6
	show(stream, true)
end

local function stepStreams(self: TFx)
	local isBlowing = self.Clock - self.BlastAt < 0.35
	aimCone(self, if isBlowing then Tune.OUT_FAR else Tune.FAR)
	for index, stream in self.Streams do
		local age = self.Clock - stream.Born
		local isDone = age > stream.Seconds + (if stream.Kind == "Out" then Tune.OUT_TAIL else Tune.TAIL)
		-- One is let go again as it is done, held back by its number when the pull has only begun.
		if isDone and self.IsRunning and not isBlowing then
			letGo(self, stream, "In")
			if age > 1 then
				stream.Born += (index - 1) / #self.Streams * Tune.SECONDS.Max
			end
		end
		layStream(self, stream)
	end
end

-- The oldest stroke turned to one that follows a body in from `at`.
local function snatch(self: TFx, at: Vector3)
	local found, oldest = nil, -1
	for _, stream in self.Streams do
		local age = self.Clock - stream.Born
		if stream.Kind ~= "Snatch" and age > oldest then
			found, oldest = stream, age
		end
	end
	if not found then return end
	found.Kind, found.Spot, found.Born = "Snatch", at, self.Clock
	found.Seconds = Tune.SNATCH_SECONDS * math.clamp((at - self.Mouth).Magnitude / 10, 0.6, 1.3)
	found.Width = Tune.SNATCH_WIDTH * (if self.On.IsClose then Tune.CLOSE_SNATCH else 1)
	found.Angle = random:NextNumber(-1.8, 1.8)
	found.Beam.Color = SNATCHED
end

-- ================================================================ Bricks on their way in

local function lift(self: TFx, at: Vector3, color: Color3, speed: Vector3)
	local folder = template(if self.On.IsClose then "BitsClose" else "Bits")
	if not folder or #self.Bits >= Tune.BITS * fxBudget.Share() then return end
	local sizes = folder:GetChildren()
	local mover = motorParts.Take(bits, sizes[random:NextInteger(1, #sizes)] :: BasePart)
	if not mover then return end
	mover.Part.Color = color
	table.insert(self.Bits, {
		Mover = mover,
		At = at,
		Speed = speed,
		Born = self.Clock,
		Axis = random:NextUnitVector(),
		Spin = random:NextNumber(9, 20),
		Angle = random:NextNumber(0, 6),
	})
end

local function stepBits(self: TFx, dt: number)
	local list = self.Bits
	if #list == 0 then return end
	local mouth, way = self.Mouth, self.Way
	local isPulling = self.IsRunning
	local isClose = self.On.IsClose
	local gulpAt = if isClose then 0.5 else 0.9
	local eye = Workspace.CurrentCamera.CFrame.Position
	local lens = (mouth - eye).Magnitude * 0.85
	for index = #list, 1, -1 do
		local bit = list[index]
		local toMouth = mouth - bit.At
		local studs = toMouth.Magnitude
		local age = self.Clock - bit.Born
		-- (Between the lens and the mouth it would fill the view.)
		local isAtLens = isClose and (bit.At - eye).Magnitude < lens
		if studs < gulpAt or isAtLens or age > Tune.BIT_LIFE or bit.At.Y < self.Feet.Y - 0.5 then
			dropBit(self, index)
			continue
		end
		if isPulling and age > 0.09 then
			local ramp = math.min(age / Tune.BIT_RAMP, 1) ^ 1.5
			local fast = Tune.BIT_SPEED.Min + (Tune.BIT_SPEED.Max - Tune.BIT_SPEED.Min) * ramp
			local to = toMouth / studs
			local round = way:Cross(to)
			local want = to * math.min(fast, studs / math.max(dt, 1e-3))
				+ round * Tune.BIT_SWIRL * math.min(studs / 5, 1)
			bit.Speed = bit.Speed:Lerp(want, 1 - math.exp(-Tune.BIT_GRIP * dt))
		else
			bit.Speed -= UP * 40 * dt
		end
		bit.At += bit.Speed * dt
		bit.Angle += bit.Spin * dt
		bit.Mover.Joint.Transform = CFrame.fromAxisAngle(bit.Axis, bit.Angle) + bit.At
	end
end

-- ================================================================ What the holder does

function vacuumFx.Swing(self: TFx, swing: { Kind: string, Count: number, Feet: Vector3, Way: Vector3 })
	if swing.Kind ~= "Blast" then return end
	if self.Clock - self.BlastAt < vacuumMotion.Tune.BLAST_AGAIN then return end
	self.BlastAt = self.Clock + vacuumMotion.Tune.BLAST_AT
	-- At the press: each take holds the squeeze before the cough.
	self.On.Sound("Blast")
	self.HasBlasted = false
	burst("Gather", COUNTS.GATHER, self.Mouth, self.Way, if self.On.IsClose then Tune.CLOSE_GATHER else 1)
	local suck = self.Suck
	local motes = suck and suck:FindFirstChild("Motes")
	if motes then fxBudget.Emit(motes :: ParticleEmitter, Tune.GATHERED, self.Mouth) end
end

local function coughBricks(self: TFx, count: number, from: Vector3, way: Vector3, floor: number)
	local folder = template("Bricks")
	if not folder then return end
	local sizes = folder:GetChildren()
	local eaten = self.Eaten
	local wanted = thrownPieces.Allowed(bricks, count, (from - Workspace.CurrentCamera.CFrame.Position).Magnitude)
	for _ = 1, wanted do
		local turn = math.rad(Tune.BRICK_HALF) * random:NextNumber(-1, 1)
		local cos, sin = math.cos(turn), math.sin(turn)
		local out = V(way.X * cos - way.Z * sin, 0, way.X * sin + way.Z * cos)
		local color = if #eaten > 0 and random:NextNumber() < 0.8
			then eaten[random:NextInteger(1, #eaten)]
			else TOYS[random:NextInteger(1, #TOYS)]
		thrownPieces.Throw(
			bricks,
			sizes[random:NextInteger(1, #sizes)] :: BasePart,
			color,
			from + out * random:NextNumber(0.5, 2.5),
			out * between(Tune.BRICK_OUT) + UP * between(Tune.BRICK_UP),
			floor
		)
	end
end

local function boom(self: TFx, feet: Vector3, way: Vector3)
	local isClose = self.On.IsClose
	local mouth = self.Mouth
	local ahead = (way + UP * 0.02).Unit
	for _, stream in self.Streams do
		letGo(self, stream, "Out")
		stream.Angle = random:NextNumber(0, math.pi * 2)
	end
	self.Lit = Tune.LIGHT_BLAST
	local answer = self.On.Answer
	if answer then answer(Tune.BLAST_KICK, Tune.BLAST_SHAKE, Tune.BLAST_ZOOM) end
	burst(
		if isClose then "BoomClose" else "Boom",
		COUNTS.BOOM,
		mouth + ahead * (if isClose then 0.4 else 1.2),
		ahead,
		1
	)
	local floor = self.On.FloorUnder(feet + way * 4)
	for index, count in Tune.BRICKS do
		fxLater.Add(laters, floorClock + Tune.BRICKS_AT[index], function()
			coughBricks(self, count, mouth, way, floor.Y)
		end)
	end
	local heart = V(feet.X, floor.Y + Tune.BURST_UP, feet.Z) + way * math.min(Tune.BURST_AHEAD, self.Far - 1)
	fxLater.Add(laters, floorClock + Tune.BURST_AT, function()
		burst(if isClose then "BurstClose" else "Burst", COUNTS.BURST, heart, ahead, 1)
	end)
	local side = V(-way.Z, 0, way.X)
	for _, cloud in Tune.CLOUDS do
		local out = way * math.cos(cloud.Z) + side * math.sin(cloud.Z)
		local at = V(feet.X, floor.Y + 2.6, feet.Z) + out * math.min(cloud.X + 2, self.Far - 1)
		fxLater.Add(laters, floorClock + cloud.Y, function()
			burst("Cloud", COUNTS.CLOUD, at, out, 1)
		end)
	end
	fxLater.Add(laters, floorClock + 0.02, function()
		for index = 1, Tune.WINDS_OUT do
			local turn = (index - (Tune.WINDS_OUT + 1) / 2) / Tune.WINDS_OUT * 1.2
			local out = way * math.cos(turn) + side * math.sin(turn)
			burst("Wind", COUNTS.WIND, V(feet.X, floor.Y + 0.5, feet.Z) + out * 4.5, out + UP * 0.03, 1)
		end
	end)
	-- It is not quite done: two last coughs.
	for index, after in { 0.17, 0.31 } do
		fxLater.Add(laters, floorClock + after, function()
			burst("Leak", COUNTS.LEAK, self.Mouth, self.Way + UP * 0.25, if isClose then Tune.CLOSE else 1)
			coughBricks(self, 3 - index, self.Mouth, self.Way * 0.4, floor.Y)
			if index == 2 then table.clear(self.Eaten) end
		end)
	end
end

-- meleeFx's: its Blast is its own to time (Step).
function vacuumFx.Blow(_self: TFx) end

-- A body goes down the mouth.
local function gulp(self: TFx, at: Vector3)
	local on = self.On
	burst(if on.IsClose then "GulpClose" else "Gulp", COUNTS.GULP, at, self.Way, 1)
	self.Lit = math.max(self.Lit, Tune.LIGHT_GULP)
	on.Sound("Gulp", at)
	if self.State then vacuumMotion.Gulp(self.State) end
	if on.Answer then on.Answer(V(0.35, 0.12, 0), 0.4, 0) end
end

-- A brick of what it swallowed, kept for the Blast.
local function eat(self: TFx, color: Color3)
	local eaten = self.Eaten
	if #eaten >= Tune.EATEN then table.remove(eaten, 1) end
	eaten[#eaten + 1] = color
end

type TBite = {
	Id: any,
	At: Vector3,
	Feet: Vector3,
	From: Vector3,
	Kind: string,
	Share: number,
	Radius: number?,
	IsKill: boolean,
	Index: number,
	Bricks: { Color3 }?,
}

function vacuumFx.Bite(self: TFx, bite: TBite)
	local isClose = self.On.IsClose
	local radius = bite.Radius or 1
	if radius >= Tune.BIG then
		local studs = ((bite.Feet - bite.From) * V(1, 0, 1)).Magnitude
		self.Far = math.max(studs - radius + Tune.BIG_IN, Tune.BIG_LEAST)
		self.FarAt = self.Clock
	end
	local from = V(bite.From.X - bite.At.X, 0, bite.From.Z - bite.At.Z)
	local toward = if from.Magnitude > 0.05 then from.Unit else -self.Way
	if bite.Share > vacuumMotion.Tune.BLAST_OVER then
		if bite.Index <= Tune.SLAMS then
			burst(
				"Slam",
				COUNTS.SLAM,
				bite.At + toward * (radius * 0.7),
				toward,
				if isClose then Tune.CLOSE_BODY else 1
			)
		end
		return
	end
	-- What it eats, and where, for the tool to turn to.
	if self.Clock ~= self.TickAt then
		self.TickAt, self.Torn, self.Side, self.Weight, self.Load = self.Clock, 0, 0, 0, 0
	end
	local ahead = -toward
	local side = math.asin(math.clamp(self.Way:Cross(ahead).Y, -1, 1))
	local weight = bite.Share * bite.Share
	self.Side += side * weight
	self.Weight += weight
	self.Load = math.max(self.Load, (bite.Share - 0.35) / 0.65)
	local colors = bite.Bricks
	local color = if colors and #colors > 0
		then colors[random:NextInteger(1, #colors)]
		else TOYS[random:NextInteger(1, #TOYS)]
	self.BittenAt, self.BittenOf = bite.At + toward * radius, color
	if bite.IsKill then
		self.Killed += 1
		eat(self, color)
		snatch(self, bite.At)
		burst("Grab", COUNTS.GRAB, bite.At, toward, if isClose then Tune.CLOSE_BODY else 1)
	elseif self.Torn >= Tune.TEARS or random:NextInteger(1, Tune.TEAR_EVERY) > 1 then
		return
	end
	self.Torn += 1
	lift(
		self,
		bite.At + toward * (radius * 0.6) + random:NextUnitVector() * 0.7,
		color,
		toward * 9 + random:NextUnitVector() * 7
	)
end

function vacuumFx.Told(self: TFx, _code: number, value: number)
	local was = self.Fill
	self.Fill = value
	-- What it grew by with no body dead for it is off a boss: a mouthful of its bricks, on its way.
	for index = 1, value - was - self.Killed do
		self.Mouthfuls[#self.Mouthfuls + 1] = self.Clock + Tune.MOUTHFUL_AFTER + index * 0.05
		for _ = 1, Tune.MOUTHFUL do
			lift(
				self,
				self.BittenAt + random:NextUnitVector(),
				self.BittenOf,
				random:NextUnitVector() * 9 - self.Way * 9
			)
		end
		eat(self, self.BittenOf)
	end
	self.Killed = 0
	if value >= vacuumMotion.Tune.TANK and was < value then self.On.Sound("Full") end
	if self.IsRunning then runLoops(self, true, value / vacuumMotion.Tune.TANK) end
end

export type TFrame = { Dt: number, Clock: number, Held: CFrame, State: any, Feet: Vector3, Way: Vector3 }

-- `rate` a second of `name`, called with how many are due.
local function due(self: TFx, name: string, rate: number, dt: number): number
	local owed = (self.Owed[name] or 0) + rate * dt
	local whole = math.floor(owed)
	self.Owed[name] = owed - whole
	return whole
end

local function setRunning(self: TFx, isRunning: boolean)
	if isRunning == self.IsRunning then return end
	self.IsRunning = isRunning
	local on = self.On
	runLoops(self, isRunning, self.Fill / vacuumMotion.Tune.TANK)
	if isRunning then
		on.Sound("Start")
		swallows.Open(self, self.Shut, Tune.FAR - 1, function(at: Vector3)
			gulp(self, at)
		end, self.Takes)
		return
	end
	swallows.Close(self)
	-- Cut off by its Blast it does not wind down.
	if self.Clock > self.BlastAt then on.Sound("Stop") end
end

local function feedMouth(self: TFx, power: number, dt: number)
	local suck = self.Suck
	if suck then
		suck.CFrame = kitLayers.Aimed(self.Mouth, self.Way)
		for name, rate in { Motes = Tune.MOTES, Deep = Tune.DEEP } do
			local count = due(self, name, rate * power, dt)
			local emitter = suck:FindFirstChild(name)
			if count > 0 and emitter then fxBudget.Emit(emitter :: ParticleEmitter, count, self.Mouth) end
		end
	end
end

local function feedFloor(self: TFx, power: number, dt: number)
	local way, feet = self.Way, self.Feet
	local side = V(-way.Z, 0, way.X)
	local function spot(): Vector3
		local out = 4 + 13 * math.sqrt(random:NextNumber())
		return feet + way * out + side * random:NextNumber(-0.45, 0.45) * out
	end
	for _ = 1, due(self, "Drags", Tune.DRAGS * power, dt) do
		local at = self.On.FloorUnder(spot())
		local to = (self.Mouth - at) * V(1, 0, 1)
		burst("Drag", COUNTS.DRAG, at + UP * 0.35, to.Unit + UP * 0.08, 1)
	end
	for _ = 1, due(self, "Lifts", Tune.LIFTS * power, dt) do
		local at, color = self.On.FloorUnder(spot())
		lift(self, at + UP * 0.2, color:Lerp(WHITE, random:NextNumber(0, 0.25)), V(0, random:NextNumber(9, 17), 0))
	end
	for _ = 1, due(self, "Puffs", Tune.PUFFS * power, dt) do
		local pipe = self.Held * (Tune.PIPE * self.On.Scale)
		if not self.On.IsClose then burst("Puff", COUNTS.PUFF, pipe, UP - way * 0.7, 1) end
	end
end

local function stepLight(self: TFx, power: number, dt: number)
	self.Lit *= math.exp(-11 * dt)
	local lamp, place = self.Lamp, self.LampPlace
	if not lamp or not place then return end
	local pulse = 1 + 0.25 * math.sin(self.Clock * 24)
	local want = math.round((Tune.LIGHT * power * pulse + self.Lit) * 100) / 100
	if want ~= self.LitDrawn then
		self.LitDrawn = want
		lamp.Brightness = want
		lamp.Enabled = want > 0
	end
	if want > 0 then place.WorldPosition = self.Mouth + self.Way * 0.8 end
end

function vacuumFx.Step(self: TFx, frame: TFrame)
	self.Clock += frame.Dt
	local dt = frame.Dt
	local state = frame.State
	self.State, self.Held, self.Feet, self.Way = state, frame.Held, frame.Feet, frame.Way
	self.Mouth = frame.Held * (Tune.MOUTH * self.On.Scale)
	setRunning(self, vacuumMotion.IsRunning(state))
	if self.Clock - self.TickAt < 0.2 and self.Weight > 0 then
		vacuumMotion.Toward(state, self.Side / self.Weight, self.Load)
	else
		vacuumMotion.Toward(state, 0, 0)
	end
	if not self.HasBlasted and self.Clock >= self.BlastAt then
		self.HasBlasted = true
		boom(self, frame.Feet, frame.Way)
	end
	if self.Clock - self.FarAt > 0.8 then self.Far = math.huge end
	local power = if self.IsRunning then state.Power else 0
	stepStreams(self)
	feedMouth(self, power, dt)
	if power > 0.2 then feedFloor(self, power, dt) end
	stepBits(self, dt)
	while self.Mouthfuls[1] and self.Mouthfuls[1] <= self.Clock do
		table.remove(self.Mouthfuls, 1)
		if self.IsRunning then gulp(self, self.Mouth) end
	end
	if self.Fill >= vacuumMotion.Tune.TANK and not self.IsRunning and self.HasBlasted then
		for _ = 1, due(self, "Leaks", Tune.LEAKS, dt) do
			burst(
				"Leak",
				COUNTS.LEAK,
				self.Mouth,
				self.Way + UP * 0.25,
				if self.On.IsClose then Tune.CLOSE_GATHER else 1
			)
		end
	end
	stepLight(self, power, dt)
end

function vacuumFx.EndFrame(timeScale: number, dt: number)
	floorClock += dt
	fxLater.Step(laters, floorClock)
	thrownPieces.Step(bricks, timeScale)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(vacuumFx)
