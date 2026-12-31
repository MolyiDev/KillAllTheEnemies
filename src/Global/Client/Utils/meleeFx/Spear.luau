-- The Spear as it is seen: the PIERCE. The point stops dead and the air goes on down the lane: a lance, one long tapered line
-- that leaves the point, and round it a few thin torn streaks, each a little outward of the lane, uneven, none across its
-- middle; from behind they burst out of the crosshair, from the side they are a bundle of lines going through the crowd.
-- Each body has a short line through it, longer out of its back. A streak off the blade's edges on the way out, grit off
-- the point, dust under the front foot; nothing glows at rest. The look is on templates at
-- ReplicatedStorage.Effects.SpearFx (make_kit.py); one the place lacks is skipped. The lines are made once at the start.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local kitLayers = require(script.Parent.Parent.kitLayers)
local burstLayers = require(script.Parent.Parent.burstLayers)
local meleeStroke = require(script.Parent.Parent.meleeStroke)

local spearFx = {}

local emit, roll = burstLayers.Emit, burstLayers.Roll
local KIT = "SpearFx"
local FLAT = Vector3.new(1, 0, 1)
local ONE = NumberRange.new(1, 1)

local HOT, PALE = Color3.fromRGB(255, 255, 255), Color3.fromRGB(218, 231, 243)
-- Greyer than the sparks' steel, or thin lines read blue against the sky.
local GREY, SLATE = Color3.fromRGB(198, 201, 207), Color3.fromRGB(104, 110, 122)

local Tune = table.freeze({
	PUNCH = { Pixels = NumberRange.new(4, 5), Shade = NumberRange.new(2, 3) },
	PIERCE = { Pin = ONE, Sparks = NumberRange.new(2, 3), Shade = ONE },
	PIERCE_CLOSE = { Pin = ONE, Sparks = NumberRange.new(2, 2) },
	STEP = { Dust = NumberRange.new(2, 2), Grit = NumberRange.new(1, 2) },
	-- The lane's end: how far out from the feet and how high there; in first person it runs into the crosshair.
	LANE = 17.5,
	LANE_HEIGHT = 3.5,
	CLOSE_HEIGHT = 4.5,
	-- Every line of air: its head is Head studs past the point as the blow lands and flies on at Speed, its tail Length
	-- behind it but never behind the point; it thins over the last of its Life and is gone while it still flies.
	LANCE = { Head = 7, Length = 14, Speed = 105, Width = 0.72, Life = 0.12 },
	-- First person's goes on along the shaft's own line, a little past the crosshair (down the lane it would be a dot), and
	-- keeps its tail at the point.
	CLOSE_LANCE = { Head = 3.5, Length = 20, Speed = 125, Width = 0.34, Life = 0.085 },
	-- How far back from its head the lance is widest, of its length as it is seen (its picture's: make_sprites.py).
	WIDEST = 0.33,
	THINS = 0.7,
	-- The torn air: where round the lane each flies (degrees, 0 to the right, 90 up; none low on the right, where first
	-- person's shaft is, nor across from it, where the lance goes), how far past the point it starts, how far off the lane it is at the last body.
	AIR = {
		{ Turn = 4, Start = 0.2, Out = 1.2, Head = 2.6, Length = 5.5, Speed = 120, Width = 0.13, Life = 0.08 },
		{ Turn = 44, Start = 1.4, Out = 1, Head = 1.6, Length = 3.6, Speed = 135, Width = 0.1, Life = 0.07 },
		{ Turn = 86, Start = 0, Out = 1.4, Head = 3.4, Length = 6.5, Speed = 115, Width = 0.14, Life = 0.09 },
		{ Turn = 182, Start = 0.9, Out = 1.1, Head = 2, Length = 4.2, Speed = 130, Width = 0.11, Life = 0.075 },
		{ Turn = 219, Start = 0.1, Out = 1.35, Head = 3, Length = 6, Speed = 120, Width = 0.13, Life = 0.085 },
		{ Turn = 264, Start = 1.1, Out = 1.05, Head = 1.8, Length = 3.8, Speed = 130, Width = 0.1, Life = 0.07 },
	},
	-- No two stabs alike: each is turned by up to this many degrees either way.
	AIR_ROLLS = 11,
	-- How far off the lane they start, and how far past the point they are Out of it.
	AIR_FROM = 0.22,
	AIR_REACH = 8.5,
	-- First person looks down the cone itself: opened this much, or it is a dot.
	CLOSE_OUT = 5,
	CLOSE_THICK = 1.7,
	-- The point is out of sight in the first body there: the air starts this far back from it, where it went in.
	CLOSE_FROM = 3,
	-- From behind the player the lane is three times as far off: its streaks this much thicker and longer there, their cone
	-- this wide, and all of it from the root of the blade, beside them, so that it is seen going by their right side.
	FAR_AIR = 3,
	FAR_LONG = 1.7,
	FAR_OUT = 1,
	FAR_FROM = 2.4,
	-- White, then steel, then slate: until when, and the colours of the tail and the head.
	STAGES = {
		{ Until = 0.04, Tail = PALE, Head = HOT },
		{ Until = 0.065, Tail = SLATE, Head = GREY },
		{ Until = math.huge, Tail = SLATE, Head = SLATE },
	},
	-- The lines are laid nearer the camera than they are, every point on its own line of sight and as much smaller, so they
	-- are where they were on the screen and no body hides them: just past their player (their place's depth and this much,
	-- then this share of what lies beyond), or this far from first person's eye.
	PAST = 0.6,
	SQUEEZE = 0.02,
	CLOSE_DEPTH = 2.2,
	CLOSE_SQUEEZE = 0.03,
	-- The blade's widest: how far back from the point, and half across; first person's streak is this much narrower.
	BLADE_BACK = 1.15,
	BLADE_HALF = 0.42,
	CLOSE_BLADE = 0.42,
})

-- Each stage's colours along the air and along the lance, one of its head from its widest on; and the lance's tail is see-through.
local AIR_COLORS, LANCE_COLORS = {}, {}
for stage, own in Tune.STAGES do
	AIR_COLORS[stage] = ColorSequence.new(own.Tail, own.Head)
	LANCE_COLORS[stage] = ColorSequence.new({
		ColorSequenceKeypoint.new(0, own.Tail),
		ColorSequenceKeypoint.new(1 - Tune.WIDEST, own.Head),
		ColorSequenceKeypoint.new(1, own.Head),
	})
end
local LANCE_CLEAR = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.35 * (1 - Tune.WIDEST), 0.35),
	NumberSequenceKeypoint.new(1 - Tune.WIDEST, 0),
	NumberSequenceKeypoint.new(1, 0),
})

type TFlight = { Head: number, Length: number, Speed: number, Width: number, Life: number }
-- A line of air: one Beam from its tail to its head. The lance's outline is painted in its picture (meleeStroke): of two Beams end
-- to end, their joint shows.
type TLine = {
	Strip: meleeStroke.TStrip,
	IsLance: boolean,
	Flight: TFlight,
	Thick: number,
	From: Vector3,
	Way: Vector3,
	Feet: Vector3,
	Stage: number,
	BornAt: number,
	IsOn: boolean,
}

local kit = kitLayers.New({})
-- Bodies one behind the other are pierced a frame or two apart: each burst keeps its copy until it has died away.
kitLayers.KeepApart(kit)

export type TOn = { Host: BasePart, Palm: Vector3, Tip: number, IsClose: boolean }
export type TFx = { On: TOn, Lance: TLine?, Air: { TLine }, Trail: Trail?, Ends: { Attachment }, Clock: number }
export type TFrame = { Dt: number, Clock: number, Held: CFrame, IsCutting: boolean }

local function templates(): Instance?
	local folder = kit.Templates
	if folder and folder.Parent then return folder end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	folder = if effects then effects:FindFirstChild(KIT) else nil
	kit.Templates = folder
	return folder
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, up: Vector3)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.Place(kit, name, at, up)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

local function makeLine(folder: Instance, name: string, flight: TFlight, thick: number): TLine?
	local source = folder:FindFirstChild(name)
	if not source or not source:IsA("Beam") then return nil end
	local isLance = name == "Lance"
	local strip = meleeStroke.New(source, if isLance then meleeStroke.PICTURES.Lance else nil, "SpearAir")
	if isLance then strip.Beam.Transparency = LANCE_CLEAR end
	return {
		Strip = strip,
		IsLance = isLance,
		Flight = flight,
		Thick = thick,
		From = Vector3.zero,
		Way = Vector3.zAxis,
		Feet = Vector3.zero,
		Stage = 0,
		BornAt = 0,
		IsOn = false,
	}
end

local function light(line: TLine, isOn: boolean)
	line.IsOn = isOn
	meleeStroke.Show(line.Strip, isOn)
end

-- `at` brought along its line of sight to just past its player's `feet` (first person: to just past the lens), and how
-- much smaller a thing is there.
local function nearer(view: CFrame, feet: Vector3, at: Vector3, isClose: boolean): (Vector3, number)
	local reach = at - view.Position
	local depth = math.max(reach:Dot(view.LookVector), 0.1)
	local to = if isClose
		then Tune.CLOSE_DEPTH + depth * Tune.CLOSE_SQUEEZE
		else math.max((feet - view.Position):Dot(view.LookVector) + Tune.PAST, 1)
	if not isClose then
		to += math.max(depth - to, 0) * Tune.SQUEEZE
	end
	local share = math.min(to / depth, 1)
	return view.Position + reach * share, share
end

-- Where a line is `age` seconds after the blow; false once it is gone.
local function lay(line: TLine, age: number, isClose: boolean): boolean
	local flight = line.Flight
	if age >= flight.Life then return false end
	local head = flight.Head + flight.Speed * age
	local tail = math.max(head - flight.Length, 0)
	local view = (Workspace.CurrentCamera :: Camera).CFrame
	local width = flight.Width * line.Thick * math.min((1 - age / flight.Life) / (1 - Tune.THINS), 1)

	local from, near = nearer(view, line.Feet, line.From + line.Way * tail, isClose)
	local to, far = nearer(view, line.Feet, line.From + line.Way * head, isClose)
	-- The lance is so wide where it is widest; a streak of air at its head, and nothing at its tail.
	width *= if line.IsLance then far + (near - far) * Tune.WIDEST else far
	meleeStroke.Put(
		line.Strip,
		from,
		from:Lerp(to, 1 / 3),
		from:Lerp(to, 2 / 3),
		to,
		if line.IsLance then width else 0,
		width
	)

	local stage = 1
	while age >= Tune.STAGES[stage].Until do
		stage += 1
	end
	if stage ~= line.Stage then
		line.Stage = stage
		meleeStroke.Paint(line.Strip, (if line.IsLance then LANCE_COLORS else AIR_COLORS)[stage])
	end
	return true
end

local function throw(self: TFx, line: TLine, from: Vector3, way: Vector3, feet: Vector3)
	line.From, line.Way, line.Feet, line.BornAt = from, way, feet, self.Clock
	lay(line, 0, self.On.IsClose)
	light(line, true)
end

local function step(self: TFx, line: TLine)
	if line.IsOn and not lay(line, self.Clock - line.BornAt, self.On.IsClose) then light(line, false) end
end

function spearFx.New(on: TOn): TFx
	local self: TFx = { On = on, Lance = nil, Air = {}, Trail = nil, Ends = {}, Clock = 0 }
	local folder = templates()
	if not folder then return self end
	local isClose = on.IsClose
	self.Lance = makeLine(folder, "Lance", if isClose then Tune.CLOSE_LANCE else Tune.LANCE, 1)
	for index, flight in Tune.AIR do
		local own = table.clone(flight)
		if not isClose then
			own.Head *= Tune.FAR_LONG
			own.Length *= Tune.FAR_LONG
			own.Life *= Tune.FAR_LONG
		end
		local line = makeLine(folder, "Air", own, if isClose then Tune.CLOSE_THICK else Tune.FAR_AIR)
		if not line then break end
		self.Air[index] = line
	end
	local source = folder:FindFirstChild("Streak")
	if not source or not source:IsA("Trail") then return self end
	-- A streak off the blade's edges, on the weapon as it is drawn (heldRide's way: its attachments on the Handle).
	local made = source:Clone()
	local half = Tune.BLADE_HALF * (if isClose then Tune.CLOSE_BLADE else 1)
	for index = 1, 2 do
		local edge = Instance.new("Attachment")
		edge.Name = "SpearEdge"
		edge.Position = on.Palm + Vector3.new(0, if index == 1 then half else -half, Tune.BLADE_BACK - on.Tip)
		edge.Parent = on.Host
		self.Ends[index] = edge
	end
	made.Enabled = false
	made.Attachment0, made.Attachment1 = self.Ends[1], self.Ends[2]
	made.Parent = on.Host
	self.Trail = made
	return self
end

function spearFx.Destroy(self: TFx)
	if self.Lance then meleeStroke.Drop(self.Lance.Strip) end
	for _, line in self.Air do
		meleeStroke.Drop(line.Strip)
	end
	if self.Trail then self.Trail:Destroy() end
	for _, edge in self.Ends do
		edge:Destroy()
	end
end

function spearFx.Swing(_: TFx) end

function spearFx.Blow(self: TFx, blow: { Feet: Vector3, Way: Vector3, HasBody: boolean, Held: CFrame })
	local isClose, held = self.On.IsClose, blow.Held
	local tip = held * Vector3.new(0, 0, (if isClose then Tune.CLOSE_FROM else Tune.FAR_FROM) - self.On.Tip)
	local ends = blow.Feet
		+ blow.Way * Tune.LANE
		+ Vector3.new(0, if isClose then Tune.CLOSE_HEIGHT else Tune.LANE_HEIGHT, 0)
	local way = (ends - tip).Unit
	if self.Lance then throw(self, self.Lance, tip, if isClose then held.LookVector else way, blow.Feet) end
	local right = way:Cross(Vector3.yAxis).Unit
	local up = right:Cross(way)
	for index, line in self.Air do
		local set = Tune.AIR[index]
		local turn = math.rad(set.Turn + (math.random() * 2 - 1) * Tune.AIR_ROLLS)
		local out = right * math.cos(turn) + up * math.sin(turn)
		local off = set.Out * (if isClose then Tune.CLOSE_OUT else Tune.FAR_OUT) - Tune.AIR_FROM
		throw(
			self,
			line,
			tip + way * set.Start + out * Tune.AIR_FROM,
			(way * (Tune.AIR_REACH - set.Start) + out * off).Unit,
			blow.Feet
		)
	end
	if isClose then return end

	burst("Punch", Tune.PUNCH, tip, way)
	-- The front foot down: the floor's dust out to either side of it.
	local side = blow.Way:Cross(Vector3.yAxis)
	local foot = blow.Feet + blow.Way * 1.7 - side * 0.5 + Vector3.new(0, 0.3, 0)
	burst("Step", Tune.STEP, foot, (side - blow.Way * 0.3).Unit)
	burst("Step", Tune.STEP, foot, (-side - blow.Way * 0.3).Unit)
end

-- A body run through at its chest `at`.
function spearFx.Bite(self: TFx, bite: { At: Vector3, Feet: Vector3, IsFirst: boolean, IsKill: boolean, Index: number })
	-- In at the front of its chest and out of its back, down the lane; the line longer out of the back.
	local way = (bite.At - bite.Feet) * FLAT
	way = if way.Magnitude > 0.05 then way.Unit else -Vector3.zAxis
	burst(
		"Pierce",
		if self.On.IsClose then Tune.PIERCE_CLOSE else Tune.PIERCE,
		bite.At - Vector3.new(0, 0.2, 0) + way * 0.75,
		way
	)
end

function spearFx.Step(self: TFx, frame: TFrame)
	self.Clock = frame.Clock
	local trail = self.Trail
	if trail and trail.Enabled ~= frame.IsCutting then trail.Enabled = frame.IsCutting end
	if self.Lance then step(self, self.Lance) end
	for _, line in self.Air do
		step(self, line)
	end
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function spearFx.EndFrame(timeScale: number)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(spearFx)
