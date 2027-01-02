-- The Boxing Gloves as they are seen: thin lines of white air behind the glove only while it flies (not in first
-- person), the house's hit (the rocket's layers of light, VFX.md 51, and studded voxels) on the ONE body it lands on, and
-- on a kill a cannon's shot: the blast after the body. A small knock of gold as the glove comes home on its cuff. Red is
-- the glove's alone: on a body and off it all is warm white, gold and orange-brown.
-- Templates: ReplicatedStorage.Effects.BoxingGlovesFx (make_kit.py); one the place lacks is skipped.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local glovesMotion = require(script.Parent.Parent.glovesMotion)
local kitLayers = require(script.Parent.Parent.kitLayers)

local boxingGlovesFx = {}

local KIT = "BoxingGlovesFx"
local FLAT = Vector3.new(1, 0, 1)
local R = NumberRange.new

local Tune = table.freeze({
	LAUNCH = { Pixels = R(3, 4) },
	-- The blow, the house's layers: heart, rays and streaks on the landing frame, voxels off it.
	IMPACT = {
		Afterglow = 1,
		Heart = 1,
		Core = 1,
		Rays = R(9, 11),
		Streaks = R(4, 6),
		Pixels = R(5, 7),
		Shade = R(3, 4),
	},
	CLOSE_IMPACT = {
		Afterglow = 1,
		Heart = 1,
		Core = 1,
		Rays = R(8, 10),
		Streaks = R(3, 5),
		Pixels = R(3, 5),
		Shade = 2,
	},
	HEAVY = { Rays = 3, Streaks = R(3, 4), Pixels = 2 },
	SHOT = { Rays = R(4, 5), Streaks = R(4, 5), Smoke = R(5, 6), Pixels = R(2, 3) },
	DUST = { Puffs = R(2, 3) },
	CLACK = { Pixels = R(2, 3) },
	-- First person draws them at this share of their size: what is on the glove, and what is on the body.
	CLOSE_NEAR = 0.3,
	CLOSE_FAR = 0.5,
	-- That on the body grows with how far off the glove met it, as the glove does.
	CLOSE_GROWN = 1.15,
	CLOSE_DUST = 0.4,
	-- How near a body's front is to its middle, as a share of its half width, and a body no punch moves.
	FRONT = 0.62,
	FACE_WITHIN = 2,
	HEAVY_RADIUS = 1.8,
	HEAVY_SIZE = 1.35,
	-- The lines: where by the glove each begins (its own space at rest: x across, y up), clear of it all round, how long
	-- (studs), how wide. Fat, on its face and in its colours they were taken for pieces torn off it (the user, 2026-12-31).
	LINES = {
		{ At = Vector3.new(1.4, 0.65, -0.2), Long = 4.4, Wide = 0.13 },
		{ At = Vector3.new(-1.32, 0.78, -0.5), Long = 5.6, Wide = 0.17 },
		{ At = Vector3.new(0.17, 1.4, -0.3), Long = 3.8, Wide = 0.12 },
		{ At = Vector3.new(1.18, -0.94, -0.6), Long = 5.2, Wide = 0.15 },
		{ At = Vector3.new(-1.12, -1.03, -0.3), Long = 4, Wide = 0.12 },
	},
	-- None reaches further back than this past the coil: they would come out through the holder.
	LINE_BEHIND = 1.9,
	-- They are out in GROW seconds and let go in the flight's last GONE.
	GROW = 0.03,
	GONE = 0.024,
	LIGHT = 0.3,
	LIGHT_RANGE = 12,
	LIGHT_SECONDS = 0.09,
})

-- The frame before's: the right plate, and the punching glove with its coil and size.
type TWas = { Plate: CFrame?, Glove: CFrame, Coil: number, Grow: number }
type TLine = { Beam: Beam, Front: Attachment, Tail: Attachment }
export type TOn = {
	Host: BasePart,
	Scale: number,
	IsClose: boolean,
	Sound: (node: string, at: Vector3?) -> (),
	Answer: (kick: Vector3, shake: number, zoom: number) -> (),
	FloorUnder: (at: Vector3) -> (Vector3, Color3),
}
export type TFx = {
	On: TOn,
	Lines: { TLine },
	IsShown: boolean,
	-- Each arm as it was last frame: letting its glove go, and home again.
	RightHas: string,
	LeftHas: string,
	Clock: number,
	Met: TBite?,
	Was: TWas,
}
export type TBite = { At: Vector3, Feet: Vector3, From: Vector3, Radius: number, IsKill: boolean }

local kit = kitLayers.New({ Core = true, Heart = true, Afterglow = true })
local clock = 0
local light: PointLight? = nil
local lightAt: Attachment? = nil
local litAt = -math.huge

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

local function burst(name: string, counts: { [string]: any }, at: Vector3, way: Vector3, size: number)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, way)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, if type(count) == "number" then count else burstLayers.Roll(count))
	end
end

local function lampAt(at: Vector3)
	local lamp, holder = light, lightAt
	if not lamp or not holder then
		holder, lamp = Instance.new("Attachment"), Instance.new("PointLight")
		holder.Name = "BoxingGlovesLight"
		lamp.Shadows, lamp.Range, lamp.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(255, 226, 180)
		lamp.Parent = holder
		holder.Parent = Workspace.Terrain
		light, lightAt = lamp, holder
	end
	holder.WorldPosition = at
	lamp.Enabled = true
	litAt = clock
end

function boxingGlovesFx.New(on: TOn): TFx
	local self: TFx = {
		On = on,
		Lines = {},
		IsShown = false,
		RightHas = "Rested",
		LeftHas = "Rested",
		Clock = 0,
		Met = nil,
		Was = { Plate = nil, Glove = CFrame.identity, Coil = 0, Grow = 1 },
	}
	-- First person looks down along them: each was a chip beside the glove. The coil says how fast it goes there.
	local source = if on.IsClose then nil else template("Line")
	if not source or not source:IsA("Beam") then return self end
	for index = 1, #Tune.LINES do
		local beam = source:Clone()
		local front, tail = Instance.new("Attachment"), Instance.new("Attachment")
		front.Name, tail.Name = "GloveLine", "GloveLine"
		front.Parent, tail.Parent = Workspace.Terrain, Workspace.Terrain
		beam.Attachment0, beam.Attachment1 = front, tail
		beam.Parent = Workspace.Terrain
		self.Lines[index] = { Beam = beam, Front = front, Tail = tail }
	end
	return self
end

function boxingGlovesFx.Destroy(self: TFx)
	for _, line in self.Lines do
		line.Beam:Destroy()
		line.Front:Destroy()
		line.Tail:Destroy()
	end
end

function boxingGlovesFx.Swing(_: TFx) end

function boxingGlovesFx.Blow(_: TFx) end

-- The one body it lands on: drawn in this frame's Step, where the glove is.
function boxingGlovesFx.Bite(self: TFx, bite: TBite)
	self.Met = bite
end

local function land(self: TFx, bite: TBite, state: any, world: CFrame)
	local on = self.On
	local isClose = on.IsClose
	local out = (bite.At - bite.From) * FLAT
	local way = if out.Magnitude > 0.05 then out.Unit else -Vector3.zAxis
	local isHeavy = bite.Radius >= Tune.HEAVY_RADIUS
	-- As high as a fist reaches, however tall the body.
	local high = math.clamp(bite.At.Y, bite.From.Y + 3.2, bite.From.Y + 4)
	local body = Vector3.new(bite.At.X, high, bite.At.Z) - way * bite.Radius * Tune.FRONT
	-- On the glove's own face, unless word of the blow has come late or it was too far to reach.
	local arm = glovesMotion.Punching(state)
	local face = world * (arm.Glove * Vector3.new(0, 0, -glovesMotion.Tune.GLOVE * arm.Soft * arm.Grow))
	local at = if (face - body).Magnitude < Tune.FACE_WITHIN then face else body
	local size = (if isClose then math.clamp(arm.Grow * Tune.CLOSE_GROWN, Tune.CLOSE_FAR, 1) else 1)
		* (if isHeavy then Tune.HEAVY_SIZE else 1)
	burst("Impact", if isClose then Tune.CLOSE_IMPACT else Tune.IMPACT, at - way * 0.15, way, size)
	lampAt(at - way)
	on.Sound("Hit", at)
	if isHeavy then
		local across = Vector3.new(-way.Z, 0.35, way.X)
		burst("Heavy", Tune.HEAVY, at - way * 0.3, across, size)
		burst("Heavy", Tune.HEAVY, at - way * 0.3, Vector3.new(way.Z, 0.35, -way.X), size)
		on.Answer(Vector3.new(1.4, 0, 0), 1, 2)
		return
	end
	local floor = on.FloorUnder(bite.Feet)
	local low = if isClose then Tune.CLOSE_DUST else 1
	local side = Vector3.new(-way.Z, 0, way.X)
	burst("Dust", Tune.DUST, floor + Vector3.new(0, 0.3, 0), way + side * 0.5, low)
	burst("Dust", Tune.DUST, floor + Vector3.new(0, 0.3, 0), way - side * 0.5, low)
	if not bite.IsKill then return end
	burst("Shot", Tune.SHOT, body + way * 0.8, way, if isClose then 0.5 else 1)
end

function boxingGlovesFx.Told(_: TFx) end

-- `IsBehind`: the body in `Held` is drawn as it was a frame ago (the game's arms are posed after its effects are).
export type TFrame = { Dt: number, Clock: number, Held: CFrame, State: any, IsBehind: boolean? }

local function hideLines(self: TFx)
	if not self.IsShown then return end
	self.IsShown = false
	for _, line in self.Lines do
		line.Beam.Enabled = false
	end
end

-- The lines behind the punching glove. `world` takes the motion's own space to the world's.
local function layLines(self: TFx, state: any, world: CFrame, isBehind: boolean)
	local set = glovesMotion.Tune
	local age = state.Clock - state.SwingAt
	-- All of it drawn into the glove by the time it touches.
	local ends = set.HIT - Tune.GONE
	local starts = set.LOADED
	if age < starts or age >= set.HIT - 1e-3 then
		hideLines(self)
		return
	end
	local on = self.On
	local arm = glovesMotion.Punching(state)
	-- On the glove as it is seen.
	local seen: any = if isBehind then self.Was else arm
	local scale = seen.Grow
	local glove = world * seen.Glove
	local most = (seen.Coil * on.Scale + Tune.LINE_BEHIND * scale) / scale
	local back = -glove.LookVector
	local grown = math.min((age - starts) / Tune.GROW, 1)
	local left = math.clamp(1 - (age - ends) / Tune.GONE, 0, 1)
	local long = scale * grown
	for index, line in self.Lines do
		local own = Tune.LINES[index]
		local front = glove * (own.At * scale)
		-- As they let go each is drawn up into the glove from its tail.
		line.Front.WorldPosition = front
		line.Tail.WorldPosition = front + back * math.min(own.Long, most) * long * left
		line.Beam.Width0 = own.Wide * scale * left
		line.Beam.Width1 = own.Wide * scale * left * 0.4
	end
	if self.IsShown then return end
	self.IsShown = true
	for _, line in self.Lines do
		line.Beam.Enabled = true
	end
end

local function stepArm(self: TFx, arm: any, had: string, world: CFrame): string
	local has = arm.Has
	if has == had then return has end
	local near = if self.On.IsClose then Tune.CLOSE_NEAR else 1
	local plate = world * arm.Plate
	if has == "Flying" and not self.On.IsClose then
		burst("Launch", Tune.LAUNCH, plate.Position + plate.LookVector * 0.3 * self.On.Scale, plate.LookVector, near)
	elseif has == "Rested" and had == "Homing" then
		burst("Clack", Tune.CLACK, plate.Position + plate.LookVector * 0.2 * self.On.Scale, plate.LookVector, near)
	end
	return has
end

function boxingGlovesFx.Step(self: TFx, frame: TFrame)
	self.Clock = frame.Clock
	local state = frame.State
	-- The held frame is the right plate: what the motion has in its own space is placed from there.
	local was = self.Was
	local isBehind = frame.IsBehind == true and was.Plate ~= nil
	local world = frame.Held * (if isBehind then was.Plate :: CFrame else state.Right.Plate):Inverse()
	self.RightHas = stepArm(self, state.Right, self.RightHas, world)
	self.LeftHas = stepArm(self, state.Left, self.LeftHas, world)
	if #self.Lines > 0 then layLines(self, state, world, isBehind) end
	local arm = glovesMotion.Punching(state)
	was.Plate, was.Glove, was.Coil, was.Grow = state.Right.Plate, arm.Glove, arm.Coil, arm.Grow
	local met = self.Met
	if not met then return end
	self.Met = nil
	land(self, met, state, world)
end

-- Everybody's: once a frame after every holder's Step, `dt` the match's seconds.
function boxingGlovesFx.EndFrame(timeScale: number, dt: number)
	clock += dt
	local lamp = light
	if lamp and lamp.Enabled then
		local left = 1 - (clock - litAt) / Tune.LIGHT_SECONDS
		lamp.Enabled = left > 0
		lamp.Brightness = Tune.LIGHT * math.max(left, 0)
	end
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(boxingGlovesFx)
