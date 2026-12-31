-- The Knight Sword as it is seen: one clean stroke of steel behind the tip, a cut line across each body, a few sparks
-- flung on along the blade's way and the wind of it on the floor. Templates: Effects.KnightSwordFx (make_kit.py); one the
-- place lacks is skipped.
-- The stroke is one Beam laid through where the tip has been (meleeStroke: end to end their joints showed, and a Trail between
-- points 40 degrees apart is a polygon). It leaves the blade and flies on out past the reach, thinning and cooling.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local kitLayers = require(script.Parent.Parent.kitLayers)
local meleeStroke = require(script.Parent.Parent.meleeStroke)

local swordFx = {}

local emit, roll = burstLayers.Emit, burstLayers.Roll

local Tune = table.freeze({
	EDGE = { Sparks = NumberRange.new(4, 5) },
	CLOSE_EDGES = { Sparks = NumberRange.new(2, 3) },
	CUT = { Line = NumberRange.new(1, 1) },
	DUST = { Puffs = NumberRange.new(2, 2) },
	-- First person draws its bursts at this share of their size.
	CLOSE_EDGE = 0.08,
	CLOSE_CUT = 1,
	-- The stroke: its points, how far apart the blade lays them, where along the blade it leaves it (1 its tip), how far it flies on out and how fast,
	-- its width at its front, how long a point lives, and how long after the press it begins (behind the shoulder in third
	-- person it is a hook in the air).
	POINTS = 12,
	APART = 1.1,
	CLOSE_APART = 0.42,
	ALONG = 1.02,
	CLOSE_ALONG = 0.97,
	FLY = 2.2,
	FLY_RATE = 11,
	WIDTH = 0.8,
	CLOSE_WIDTH = 0.85,
	CLOSE_FLY = 0.3,
	OPENS_AT = 0.145,
	-- It is drawn this share of the way from the eye to where it is (its width with it): the same line on the screen, but over
	-- the bodies it goes through instead of inside them.
	PULL = 0.78,
	CLOSE_PULL = 0.5,
	LIFE = 0.21,
})
-- What a point's colour goes through as it ages (seconds).
local COOLING = table.freeze({
	Color3.fromRGB(255, 255, 255),
	Color3.fromRGB(210, 217, 226),
	Color3.fromRGB(166, 175, 186),
	Color3.fromRGB(104, 111, 122),
	Color3.fromRGB(56, 61, 72),
})
local COOLS_AT = table.freeze({ 0, 0.022, 0.055, 0.095, 0.14 })

local cooled = meleeStroke.Cooling(Tune.LIFE, function(age: number): Color3
	local step = #COOLING
	while step > 1 and age < COOLS_AT[step] do
		step -= 1
	end
	return COOLING[step]
end)

local kit = kitLayers.New({})

type TPoint = { At: Vector3, Out: Vector3, BornAt: number }
export type TOn = { Host: BasePart, Palm: Vector3, Tip: number, IsClose: boolean }
export type TFx = {
	On: TOn,
	Stroke: meleeStroke.TStrip?,
	-- Newest last; the last one rides the tip while the edge cuts.
	Points: { TPoint },
	Places: { Vector3 },
	WasCutting: boolean,
	-- The blade and its clock a frame ago: a cut is four frames long, so the arc between two is filled in along the turn.
	LastHeld: CFrame?,
	LastAt: number,
	Clock: number,
	PressedAt: number,
	Tip: Vector3,
	TipWay: Vector3,
	-- Where on the blade the blow is thrown from: well up its edge, on the eye's side of what it is in.
	Contact: Vector3,
}

local function templates(): Instance?
	local found = kit.Templates
	if found and found.Parent then return found end
	local effects = ReplicatedStorage:FindFirstChild("Effects")
	kit.Templates = if effects then effects:FindFirstChild("KnightSwordFx") else nil
	return kit.Templates
end

local function burst(name: string, counts: { [string]: NumberRange }, at: Vector3, way: Vector3, size: number?)
	local folder = templates()
	if not folder or not folder:FindFirstChild(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, way)
	for layer, range in counts do
		emit(layers, layer, roll(range))
	end
end

function swordFx.New(on: TOn): TFx
	local self: TFx = {
		On = on,
		Stroke = nil,
		Points = {},
		Places = table.create(Tune.POINTS, Vector3.zero),
		WasCutting = false,
		LastHeld = nil,
		LastAt = 0,
		Clock = 0,
		PressedAt = -math.huge,
		Tip = Vector3.zero,
		TipWay = -Vector3.xAxis,
		Contact = Vector3.zero,
	}
	local folder = templates()
	local source = if folder then folder:FindFirstChild("Stroke") else nil
	if source and source:IsA("Beam") then
		self.Stroke = meleeStroke.New(source, meleeStroke.PICTURES.Stroke, "SwordStroke")
	end
	return self
end

function swordFx.Destroy(self: TFx)
	if self.Stroke then meleeStroke.Drop(self.Stroke) end
end

function swordFx.Swing(self: TFx)
	self.PressedAt = self.Clock
end

-- The blade crosses the aim: `feet` the holder's, `way` the swing's.
function swordFx.Blow(self: TFx, blow: { Feet: Vector3, Way: Vector3, HasBody: boolean })
	local flat = self.TipWay * Vector3.new(1, 0, 1)
	local at = blow.Feet + blow.Way * 5.5 + Vector3.new(0, 0.12, 0)
	burst("Dust", Tune.DUST, at, flat + blow.Way * 0.3)
	burst("Dust", Tune.DUST, at + flat * 2, flat + blow.Way * 0.8)
	if not blow.HasBody then return end
	local isClose = self.On.IsClose
	burst(
		"Edge",
		if isClose then Tune.CLOSE_EDGES else Tune.EDGE,
		self.Contact,
		self.TipWay,
		if isClose then Tune.CLOSE_EDGE else 1
	)
end

-- A body cut at its chest `at`, in the swing's first way (to the left) or back.
function swordFx.Bite(self: TFx, bite: { At: Vector3, Feet: Vector3, IsFirst: boolean, IsKill: boolean, Index: number })
	-- The blade's own way over this body: across it, falling on the cut from the right, flatter on the one back.
	local way = Vector3.new(if bite.IsFirst then -1 else 1, if bite.IsFirst then -0.42 else -0.2, 0)
	local toward = Vector3.new(bite.Feet.X - bite.At.X, 0, bite.Feet.Z - bite.At.Z)
	toward = if toward.Magnitude > 0.05 then toward.Unit else Vector3.zAxis
	local across = CFrame.lookAt(Vector3.zero, -toward):VectorToWorldSpace(way).Unit
	local size = if self.On.IsClose then Tune.CLOSE_CUT else 1
	burst("Cut", Tune.CUT, bite.At + toward * 0.6, across, if bite.IsKill then size * 1.3 else size)
end

export type TFrame = { Dt: number, Clock: number, Held: CFrame, IsCutting: boolean }

-- How much of its breadth a place `age` seconds old still has.
local function leftAt(age: number): number
	return math.sqrt(math.clamp(1 - age / Tune.LIFE, 0, 1))
end

-- The stroke through its points: laid while the edge cuts, then left to fly out and cool.
local function layStroke(self: TFx, frame: TFrame)
	-- The swing's own clock: the hit-stop holds the stroke as it holds the blade.
	local now = frame.Clock
	local on, points, places = self.On, self.Points, self.Places
	local isCutting = frame.IsCutting and (on.IsClose or self.Clock - self.PressedAt >= Tune.OPENS_AT)
	local held: CFrame = frame.Held
	local out = held.LookVector
	local at = held.Position + out * on.Tip * (if on.IsClose then Tune.CLOSE_ALONG else Tune.ALONG)
	if (at - self.Tip).Magnitude > 0.02 then self.TipWay = (at - self.Tip).Unit end
	self.Tip = at
	self.Contact = Workspace.CurrentCamera.CFrame.Position:Lerp(at, if on.IsClose then Tune.CLOSE_PULL else Tune.PULL)
	if isCutting then
		if not self.WasCutting then table.clear(points) end
		local from = self.LastHeld or held
		local apart = if on.IsClose then Tune.CLOSE_APART else Tune.APART
		local reach = on.Tip * (if on.IsClose then Tune.CLOSE_ALONG else Tune.ALONG)
		local count =
			math.clamp(math.ceil((at - (from.Position + from.LookVector * reach)).Magnitude / apart), 1, Tune.POINTS)
		for step = 1, count do
			local u = step / count
			local between = from:Lerp(held, u)
			local way = between.LookVector
			local point =
				{ At = between.Position + way * reach, Out = way, BornAt = self.LastAt + (now - self.LastAt) * u }
			local last, before = points[#points], points[#points - 1]
			if last and before and (last.At - before.At).Magnitude <= apart * 0.8 then
				points[#points] = point
				continue
			end
			if #points >= Tune.POINTS then table.remove(points, 1) end
			points[#points + 1] = point
		end
	end
	self.LastHeld, self.LastAt = held, now
	self.WasCutting = isCutting

	local count = #points
	local newest = points[count]
	local stroke = self.Stroke
	if not stroke then return end
	if count < 2 or now - newest.BornAt >= Tune.LIFE then
		meleeStroke.Show(stroke, false)
		return
	end
	local fly = if on.IsClose then Tune.CLOSE_FLY else Tune.FLY
	local pull = if on.IsClose then Tune.CLOSE_PULL else Tune.PULL
	local width = (if on.IsClose then Tune.CLOSE_WIDTH else Tune.WIDTH) * pull
	local eye = Workspace.CurrentCamera.CFrame.Position
	-- Its tail goes out first: the stroke begins where a place is just gone.
	local first = 1
	while first < count - 1 and now - points[first + 1].BornAt >= Tune.LIFE do
		first += 1
	end
	local laid = 0
	for index = first, count do
		local point = points[index]
		local age = now - point.BornAt
		laid += 1
		places[laid] = eye:Lerp(point.At + point.Out * fly * (1 - math.exp(-Tune.FLY_RATE * age)), pull)
	end
	local oldest, last = now - points[first].BornAt, now - newest.BornAt
	if oldest > Tune.LIFE then
		local after = now - points[first + 1].BornAt
		places[1] = places[1]:Lerp(places[2], (oldest - Tune.LIFE) / math.max(oldest - after, 1e-3))
		oldest = Tune.LIFE
	end
	local middle = now - points[(first + count) // 2].BornAt
	local a, b, c, d = meleeStroke.Fit(places, laid)
	local tail, front = meleeStroke.Ends(leftAt(oldest), leftAt(middle), leftAt(last))
	meleeStroke.Put(stroke, a, b, c, d, width * tail, width * front)
	meleeStroke.Paint(stroke, cooled(oldest, middle, last))
end

function swordFx.Step(self: TFx, frame: TFrame)
	self.Clock += frame.Dt
	layStroke(self, frame)
end

-- The frame's last burst is behind it, whoever's: once a frame after every holder's Step.
function swordFx.EndFrame(timeScale: number)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(swordFx)
