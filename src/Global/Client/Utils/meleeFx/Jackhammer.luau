-- The Jackhammer as it is seen: the floor itself, broken where the chisel stands and wider with every pound
-- (Client/Utils/brokenPatch: loose plates thrown up in a wave a pound, light in the cracks by the tool), dust and grains
-- of light punched up out of the cracks; and every eighth pound the break through: a burst at the chisel, fire
-- up out of the cracks, the floor heaved up on end round the patch's new edge (brokenFloor) with its bricks thrown.
-- The patch is worked out by the rule's own Pound, so its edge is the dealt reach. Templates: Effects.JackhammerFx
-- (make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local jackhammerRule = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.Jackhammer)
local brokenFloor = require(script.Parent.Parent.brokenFloor)
local brokenPatch = require(script.Parent.Parent.brokenPatch)
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxBudget = require(script.Parent.Parent.fxBudget)
local fxLater = require(script.Parent.Parent.fxLater)
local kitLayers = require(script.Parent.Parent.kitLayers)
local thrownPieces = require(script.Parent.Parent.thrownPieces)

local jackhammerFx = {}

local KIT = "JackhammerFx"
local RULE = jackhammerRule.Tune
local Tune = table.freeze({
	-- The chisel's point ahead of its part's middle, along the part (studs at full size: jackhammerMotion's model).
	POINT = 1.075,
	-- First person's tool is small and near the eye: its chisel bites where its point lies over the floor, no nearer the
	-- patch's edge than this.
	CLOSE_IN = 2,
	-- Its heat stays nearer than that, in the cracks either side of the tool.
	CLOSE_HEAT = 2.5,
	-- No crack breathes fire, and no brick is thrown, within this of the eye, whoever's it is.
	NEAR_EYE = 13,
	-- First person draws what the chisel throws at this share of its size, and what the patch does at this.
	CLOSE = 0.8,
	CLOSE_FAR = 0.8,
	-- The machine is heard to stop this long after its last pound (a trigger let go of for a beat, or an auto-fire waiting
	-- for the next body, is no stop), and its patch sinks this long after it (seconds).
	RUNS_ON = 0.34,
	OVER = 0.7,
	-- A pound's wave through the plates, and the break's.
	WAVE = 1,
	BREAK_WAVE = 3.1,
	-- The heat in the cracks is whole after this many pounds.
	HEATS = 10,
	POUND = { Core = 1, Sparks = NumberRange.new(2, 3), Chips = NumberRange.new(2, 3), Puffs = 1 },
	-- Cracks a pound punches dust out of, and what each throws.
	CRACKS = 4,
	CRACK = { Dust = NumberRange.new(2, 3), Grains = NumberRange.new(0, 1) },
	-- The burst, a beat after another (the Double Axe's slam's: axeFx.SLAM_STAGES).
	BURST = {
		{ At = 0, Layers = { Core = 1, Wash = 1, Rays = NumberRange.new(7, 9), Streaks = NumberRange.new(11, 14) } },
		{ At = 0.045, Layers = { Afterglow = 1, Molten = NumberRange.new(9, 11) } },
		{ At = 0.07, Layers = { Shell = 9, ShellShade = 5, Tar = 6, Pops = 5 } },
		{ At = 0.12, Layers = { Glints = 9, Puffs = 4 } },
	},
	BREAK_CRACKS = 8,
	BREAK_CRACK = { Wash = 1, Flames = 2, Shade = 1, Sparks = 1 },
	-- The rim: how many places throw, how many slabs stand (one every so many studs round), how long they stand.
	HEAVES = 11,
	HEAVE = { Lumps = 2, Tar = 1, Puffs = 1 },
	SLABS = 110,
	SLAB_EVERY = 4.7,
	SLAB_HOLD = 0.16,
	SLAB_LEAN = 3.5,
	-- No slab stands within this of its holder: on end they are as tall as the hips and hid the legs.
	SLAB_CLEAR = 8.5,
	-- Nor where they will be in this many seconds; and no crack breathes fire within FIRE_CLEAR of them.
	SLAB_AHEAD = 0.5,
	LEAD = 0.42,
	FIRE_CLEAR = 5,
	-- Slabs right ahead in first person are the low ones: this near the way (a cosine), the first LOW of them.
	LOW_AHEAD = 0.55,
	LOW = 2,
	-- Out from the chisel the break runs this fast.
	RIPPLE = 90,
	BRICKS_MOST = 40,
	BRICKS = 10,
	BRICK_UP = NumberRange.new(24, 38),
	BRICK_OUT = NumberRange.new(5, 13),
	-- Every POUND_BRICK-th pound a brick hops out by the chisel.
	POUND_BRICK = 2,
	-- Bodies thrown from under: how many a blow, and what each gets.
	TOSSES = 3,
	BREAK_TOSSES = 4,
	TOSS = { Tar = 1, Sparks = 1 },
	BREAK_TOSS = { Tar = 3, Sparks = 2, Puffs = 1 },
	DUST = Color3.fromRGB(236, 230, 214),
	-- A walk at its pace; faster than WALK_MOST is a teleport.
	WALKS = 12,
	WALK_MOST = 60,
	LIGHT = 0.35,
	LIGHT_RANGE = 16,
	LIGHT_SECONDS = 0.16,
	-- Further than this from the eye nothing of it is drawn but its bodies' own bricks.
	RANGE = 140,
})

export type TFx = {
	On: any,
	Area: number,
	Patch: jackhammerRule.TPatch?,
	Drawn: brokenPatch.TPatch?,
	Pounds: number,
	Clock: number,
	PoundAt: number,
	IsRunning: boolean,
	-- How its holder walks (studs a second), from where they stood a frame ago.
	Feet: Vector3?,
	Going: Vector3,
}

local random = Random.new()
local kit = kitLayers.New({ Core = true })
local slabs = brokenFloor.NewPool("JackhammerSlabs", Tune.SLABS)
local bricks = thrownPieces.NewPool("JackhammerBricks", Tune.BRICKS_MOST)
bricks.Landed = thrownPieces.BrickLanded
-- What everybody's pounds owe a moment later runs on one clock (EndFrame).
local laters: fxLater.TCalls = {}
local floorClock = 0
local light: PointLight? = nil
local lightAt: Attachment? = nil
local litAt = -math.huge
local plateRings: { { BasePart } } = {}
local slabParts: { BasePart } = {}
local brickParts: { BasePart } = {}

local function partsOf(folder: Instance?, into: { BasePart })
	if #into > 0 or not folder then return end
	for _, child in folder:GetChildren() do
		if child:IsA("BasePart") then into[#into + 1] = child end
	end
	-- The low ones first.
	table.sort(into, function(a, b)
		return a.Size.Z < b.Size.Z
	end)
end

local function template(name: string): Instance?
	local folder = kit.Templates
	if folder and folder.Parent then return folder:FindFirstChild(name) end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	if not folder then return nil end
	partsOf(folder:FindFirstChild("Slabs"), slabParts)
	partsOf(folder:FindFirstChild("Debris"), brickParts)
	local rings = folder:FindFirstChild("Plates")
	for index = 1, if rings and #plateRings == 0 then #rings:GetChildren() else 0 do
		local ring = {}
		partsOf((rings :: Instance):FindFirstChild(`Ring{index}`), ring)
		plateRings[index] = ring
	end
	return folder:FindFirstChild(name)
end

-- The dust a floor of `color` gives, light and then dark: each emitter is written only when the floor under it changes.
local dusts: { [string]: ColorSequence } = {}
local dusted: { [ParticleEmitter]: ColorSequence } = setmetatable({}, { __mode = "k" }) :: any
local function dust(layers: kitLayers.TLayers, color: Color3)
	local emitter = layers.Emitters.Dust
	if not emitter then return end
	local key = color:ToHex()
	local sequence = dusts[key]
	if not sequence then
		sequence = ColorSequence.new(color:Lerp(Tune.DUST, 0.45), color:Lerp(Color3.new(), 0.25))
		dusts[key] = sequence
	end
	if dusted[emitter] == sequence then return end
	dusted[emitter] = sequence
	emitter.Color = sequence
end

local function burst(name: string, counts: { [string]: any }, at: Vector3, up: Vector3, size: number, floor: Color3?)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	if floor then dust(layers, floor) end
	for layer, count in counts do
		burstLayers.Emit(layers, layer, if type(count) == "number" then count else burstLayers.Roll(count))
	end
end

local function around(center: Vector3, turn: number, out: number): Vector3
	return center + Vector3.new(math.cos(turn), 0, math.sin(turn)) * out
end

function jackhammerFx.New(on: any): TFx
	brokenPatch.SetFloorParams(on.FloorParams)
	slabs.Params, bricks.FloorParams = on.FloorParams, on.FloorParams
	return {
		On = on,
		Area = PassivesCore.Area(on.Gun),
		Patch = nil,
		Drawn = nil,
		Pounds = 0,
		Clock = 0,
		PoundAt = -math.huge,
		IsRunning = false,
		Feet = nil,
		Going = Vector3.zero,
	}
end

local function leave(self: TFx)
	if self.Drawn then brokenPatch.End(self.Drawn) end
	self.Drawn, self.Patch, self.Pounds = nil, nil, 0
end

function jackhammerFx.Destroy(self: TFx)
	if self.IsRunning then self.On.Loop("Run", false) end
	leave(self)
end

function jackhammerFx.Swing(_self: TFx) end

-- Where the chisel bites: under its point; in first person where that lies over the floor as the eye sees it.
local function biteAt(self: TFx, patch: jackhammerRule.TPatch, floor: Vector3, way: Vector3): Vector3
	local part = self.On.Piece("Chisel")
	local point = if part then part.CFrame * Vector3.new(-Tune.POINT * self.On.Scale, 0, 0) else patch.Center
	if not self.On.IsClose then return Vector3.new(point.X, floor.Y, point.Z) end
	local eye = Workspace.CurrentCamera.CFrame.Position
	local down = point - eye
	local out = patch.Radius - Tune.CLOSE_IN
	local at = if down.Y < -0.05 then eye + down * ((floor.Y - eye.Y) / down.Y) else floor + way * out
	local off = Vector3.new(at.X - floor.X, 0, at.Z - floor.Z)
	if off.Magnitude > out then off = off.Unit * out end
	return floor + off
end

local function makeLamp(): (PointLight, Attachment)
	local holder = Instance.new("Attachment")
	holder.Name = "JackhammerLight"
	local lamp = Instance.new("PointLight")
	lamp.Shadows, lamp.Range, lamp.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(255, 200, 70)
	lamp.Parent = holder
	holder.Parent = Workspace.Terrain
	return lamp, holder
end

local function lampAt(at: Vector3)
	if not light or not lightAt then
		light, lightAt = makeLamp()
	end
	(lightAt :: Attachment).WorldPosition = at + Vector3.new(0, 2, 0);
	(light :: PointLight).Enabled = true
	litAt = floorClock
end

local function isBy(at: Vector3, feet: Vector3, reach: number): boolean
	local dx, dz = at.X - feet.X, at.Z - feet.Z
	return dx * dx + dz * dz < reach * reach
end

local function isByEye(at: Vector3): boolean
	return (at - Workspace.CurrentCamera.CFrame.Position).Magnitude < Tune.NEAR_EYE
end

local function throwBricks(
	at: Vector3,
	color: Color3,
	wanted: number,
	out: NumberRange,
	spread: (number) -> Vector3,
	away: number
)
	if #brickParts == 0 then return end
	for index = 1, thrownPieces.Allowed(bricks, wanted, away) do
		local from = spread(index)
		if isByEye(from) then continue end
		local flat = Vector3.new(from.X - at.X, 0, from.Z - at.Z)
		local way = if flat.Magnitude > 0.1 then flat.Unit else Vector3.xAxis
		thrownPieces.Throw(
			bricks,
			brickParts[random:NextInteger(1, #brickParts)],
			color,
			from + Vector3.new(0, 0.5, 0),
			way * burstLayers.Between(out) + Vector3.new(0, burstLayers.Between(Tune.BRICK_UP), 0),
			at.Y
		)
	end
end

-- The floor heaved up on end round the patch's edge, each slab as the break gets there from `from`.
local function heave(
	self: TFx,
	patch: jackhammerRule.TPatch,
	floor: Vector3,
	color: Color3,
	from: Vector3,
	way: Vector3,
	feet: Vector3
)
	local isClose = self.On.IsClose
	local size = if isClose then Tune.CLOSE_FAR else 1
	local radius = patch.Radius
	local soon = feet + self.Going * Tune.SLAB_AHEAD
	local isWalking = self.Going.Magnitude > Tune.WALKS / 2
	if #slabParts > 0 then
		local count = math.max(math.round(2 * math.pi * radius / Tune.SLAB_EVERY * math.max(fxBudget.Share(), 0.5)), 5)
		local first = random:NextNumber(0, math.pi * 2)
		for index = 1, count do
			local at =
				around(floor, first + (index + random:NextNumber(-0.22, 0.22)) / count * math.pi * 2, radius - 0.9)
			if isBy(at, feet, Tune.SLAB_CLEAR) or isBy(at, soon, Tune.SLAB_CLEAR) then continue end
			local isLow = isWalking or isClose and (at - floor).Unit:Dot(way) > Tune.LOW_AHEAD
			brokenFloor.Push(
				slabs,
				slabParts[random:NextInteger(1, if isLow then Tune.LOW else #slabParts)],
				color,
				at,
				floor + Vector3.new(0, Tune.SLAB_LEAN, 0),
				(at - from).Magnitude / Tune.RIPPLE,
				Tune.SLAB_HOLD + random:NextNumber(0, 0.12)
			)
		end
	end
	local first = random:NextNumber(0, math.pi * 2)
	for index = 1, Tune.HEAVES do
		local at = around(floor, first + index / Tune.HEAVES * math.pi * 2, radius - 0.8)
		fxLater.Add(laters, floorClock + (at - from).Magnitude / Tune.RIPPLE, function()
			local out = (at - floor).Unit
			burst("Heave", Tune.HEAVE, at + Vector3.new(0, 0.5, 0), out + Vector3.new(0, 0.9, 0), size)
		end)
	end
end

local function breakThrough(
	self: TFx,
	patch: jackhammerRule.TPatch,
	floor: Vector3,
	color: Color3,
	at: Vector3,
	way: Vector3,
	feet: Vector3
)
	local isClose = self.On.IsClose
	local away = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	-- Further ahead of somebody walking into it, or they are in the middle of its fire a moment later.
	local heart = at + way * math.max(self.Going:Dot(way), 0) * Tune.LEAD + Vector3.new(0, 0.4, 0)
	for _, stage in Tune.BURST do
		if stage.At == 0 then
			burst("Burst", stage.Layers, heart, Vector3.yAxis, 1)
			continue
		end
		fxLater.Add(laters, floorClock + stage.At, function()
			burst("Burst", stage.Layers, heart, Vector3.yAxis, 1)
		end)
	end
	for index = 1, Tune.BREAK_CRACKS do
		local turn = (index + random:NextNumber(-0.3, 0.3)) / Tune.BREAK_CRACKS * math.pi * 2
		local spot = around(floor, turn, patch.Radius * random:NextNumber(0.35, 0.85)) + Vector3.new(0, 0.3, 0)
		if isByEye(spot) or isBy(spot, feet, Tune.FIRE_CLEAR) then continue end
		fxLater.Add(laters, floorClock + (spot - at).Magnitude / Tune.RIPPLE, function()
			burst("Crack", Tune.BREAK_CRACK, spot, Vector3.yAxis, if isClose then Tune.CLOSE_FAR else 1, color)
		end)
	end
	heave(self, patch, floor, color, at, way, feet)
	throwBricks(floor, color, Tune.BRICKS, Tune.BRICK_OUT, function(index)
		return around(floor, index / Tune.BRICKS * math.pi * 2, patch.Radius * random:NextNumber(0.5, 0.9))
	end, away)
	lampAt(at)
end

-- A pound lands: `Kind` "Pound", or "Break" for the one that breaks through.
function jackhammerFx.Blow(
	self: TFx,
	blow: {
		Kind: string,
		Feet: Vector3,
		Way: Vector3,
		FloorUnder: (at: Vector3) -> (Vector3, Color3),
	}
)
	local isBreak = blow.Kind == "Break"
	self.PoundAt = self.Clock
	local patch, isNew = jackhammerRule.Pound(self.Patch, blow.Feet, blow.Way, self.Clock, blow.Kind, self.Area)
	if isNew then leave(self) end
	self.Patch = patch
	self.Pounds += 1
	local away = (patch.Center - Workspace.CurrentCamera.CFrame.Position).Magnitude
	if away > Tune.RANGE * fxBudget.Scale() or not template("Pound") then return end
	local floor, color = blow.FloorUnder(patch.Center)
	local drawn = self.Drawn
	if not drawn then
		drawn = brokenPatch.New(
			floor,
			color,
			plateRings,
			template("Dark") :: BasePart?,
			template("Hot") :: BasePart?,
			RULE.MOST * self.Area,
			math.min(self.Going.Magnitude / Tune.WALKS, 1)
		)
		self.Drawn = drawn
	end
	local isClose = self.On.IsClose
	local at = biteAt(self, patch, floor, blow.Way)
	if drawn then
		brokenPatch.Grow(drawn, patch.Radius, at)
		brokenPatch.Warm(
			drawn,
			if isClose then patch.Center + blow.Way * Tune.CLOSE_HEAT else at,
			math.min(self.Pounds / Tune.HEATS, 1)
		)
		brokenPatch.Wave(drawn, at, if isBreak then Tune.BREAK_WAVE else Tune.WAVE, blow.Feet)
	end
	if isBreak then
		breakThrough(self, patch, floor, color, at, blow.Way, blow.Feet)
		return
	end
	burst("Pound", Tune.POUND, at + Vector3.new(0, 0.35, 0), Vector3.yAxis, if isClose then Tune.CLOSE else 1)
	for _ = 1, Tune.CRACKS do
		-- As many a stud everywhere on it.
		local out = patch.Radius * math.sqrt(random:NextNumber(0.08, 0.92))
		local spot = around(floor, random:NextNumber(0, math.pi * 2), out) + Vector3.new(0, 0.3, 0)
		burst("Crack", Tune.CRACK, spot, Vector3.yAxis, if isClose then Tune.CLOSE_FAR else 1, color)
	end
	if self.Pounds % Tune.POUND_BRICK == 0 then
		throwBricks(at, color, 1, Tune.BRICK_OUT, function()
			return around(at, random:NextNumber(0, math.pi * 2), 1)
		end, away)
	end
end

-- A body on the patch, thrown from under.
function jackhammerFx.Bite(self: TFx, bite: { Feet: Vector3, Kind: string, Index: number })
	local isBreak = bite.Kind == "Break"
	if bite.Index > (if isBreak then Tune.BREAK_TOSSES else Tune.TOSSES) then return end
	burst(
		"Toss",
		if isBreak then Tune.BREAK_TOSS else Tune.TOSS,
		Vector3.new(bite.Feet.X, bite.Feet.Y + 0.3, bite.Feet.Z),
		Vector3.yAxis,
		if self.On.IsClose then Tune.CLOSE_FAR else 1
	)
end

-- What the server's own patch is, where this client's has come to stand elsewhere (somebody walking as they began).
function jackhammerFx.Told(self: TFx, code: number, value: number, spot: Vector3?)
	local patch = self.Patch
	if not patch or not spot then return end
	local dx, dz = patch.Center.X - spot.X, patch.Center.Z - spot.Z
	if dx * dx + dz * dz > RULE.STRAY * RULE.STRAY then
		if code ~= RULE.TOLD_BEGUN then return end
		local feet = patch.Feet + (spot - patch.Center)
		leave(self)
		self.Patch = { Center = spot, Feet = feet, Radius = value / 10, At = self.Clock }
	elseif code == RULE.TOLD_BROKEN then
		patch.Radius = math.max(patch.Radius, value / 10)
	end
end

function jackhammerFx.Step(self: TFx, frame: { Dt: number, Feet: Vector3 })
	self.Clock += frame.Dt
	if frame.Dt > 0 then
		local went = (frame.Feet - (self.Feet or frame.Feet)) / frame.Dt
		self.Going = if went.Magnitude < Tune.WALK_MOST then self.Going:Lerp(went, 0.2) else Vector3.zero
		self.Feet = frame.Feet
	end
	local quiet = self.Clock - self.PoundAt
	local isRunning = quiet < Tune.RUNS_ON
	local patch = self.Patch
	if isRunning then
		local reach = if patch then patch.Radius / (RULE.MOST * self.Area) else 0
		self.On.Loop("Run", true, reach)
	elseif self.IsRunning then
		self.On.Loop("Run", false)
		self.On.Sound("Stop")
	end
	self.IsRunning = isRunning
	if self.Drawn and quiet > Tune.OVER then leave(self) end
end

-- What everybody's pounds left on the floor: once a frame, `dt` the match's seconds.
function jackhammerFx.EndFrame(timeScale: number, dt: number)
	floorClock += dt
	fxLater.Step(laters, floorClock)
	brokenPatch.Step(dt)
	brokenFloor.Step(slabs, timeScale)
	thrownPieces.Step(bricks, timeScale)
	local lamp = light
	if lamp and lamp.Enabled then
		local left = 1 - (floorClock - litAt) / Tune.LIGHT_SECONDS
		lamp.Enabled = left > 0
		lamp.Brightness = Tune.LIGHT * math.max(left, 0)
	end
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(jackhammerFx)
