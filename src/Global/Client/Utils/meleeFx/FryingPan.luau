-- The Frying Pan as it is seen, in two beats. THE CLANG: a small blast behind the pan, rays and sparks off all its rim,
-- more shaken off it as it rings. THE SHOT, with it: what it broke bursts at once, and their own bricks fly on into those behind
-- as from a shotgun: heavy, fast and low, half of them stopping dead on the body they meet and bouncing off it. No mark is drawn on a body
-- or on the floor.
-- Templates: ReplicatedStorage.Effects.FryingPanFx (make_kit.py); one the place lacks is skipped.
-- The bricks fly on motorParts of their own (straight, tumbling), and become thrownPieces where they strike.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local fxBudget = require(script.Parent.Parent.fxBudget)
local kitLayers = require(script.Parent.Parent.kitLayers)
local meleeStroke = require(script.Parent.Parent.meleeStroke)
local motorParts = require(script.Parent.Parent.motorParts)
local thrownPieces = require(script.Parent.Parent.thrownPieces)

local fryingPanFx = {}

local KIT = "FryingPanFx"
local FLAT = Vector3.new(1, 0, 1)
local Tune = table.freeze({
	-- The pan's middle along its handle, from the palm.
	PAN = 2.45,
	-- The stroke off its end as it is swung, the Knight Sword's in copper: its points, how far apart they are laid, how far it
	-- flies on out and how fast, its width at its front, how long a point lives. It is drawn PULL of the way from the eye to where
	-- it is (its width with it), so it lies over the bodies it goes through.
	POINTS = 12,
	APART = 0.8,
	CLOSE_APART = 0.36,
	ALONG = 1,
	CLOSE_ALONG = 0.95,
	FLY = 1.2,
	CLOSE_FLY = 0.2,
	FLY_RATE = 11,
	WIDTH = 0.85,
	CLOSE_WIDTH = 0.34,
	PULL = 0.78,
	CLOSE_PULL = 0.5,
	LIFE = 0.17,
	-- None in third person while the pan goes away from the eye or to it, less than this share of its way across the view: seen
	-- from its end a stroke is a ball.
	ACROSS = 0.55,
	-- None is laid while it rings (seconds after a blow that met somebody).
	STREAMS = 0.3,
	-- First person's clang is this much of its size, and what flies off its rim.
	CLOSE = 0.26,
	CLOSE_RIM_SIZE = 0.12,
	-- An odd count: turned over into the upper half, an even one lies two and two.
	CLOSE_POINTS = 5,
	CLOSE_RIM = { Rays = 2, Streaks = 1, Pixels = 1, Glints = 1 },
	-- Off its rim: RIM_POINTS places round it (off the handle's line, half the pan's breadth).
	RIM_OUT = 0.45,
	-- Half the pan's breadth, and how far out of its middle they start: past it, or half of each lies over the pan.
	RIM_WIDE = 1.7,
	RIM_POINTS = 6,
	RIM = {
		Rays = 2,
		Streaks = NumberRange.new(1, 2),
		Pixels = NumberRange.new(1, 2),
		Shade = NumberRange.new(0, 1),
		Glints = 1,
	},
	-- And shaken off it as it rings, this long after the blow each, from SHAKEN places.
	SHAKES = { 0.075, 0.15, 0.225 },
	SHAKEN = 2,
	SHAKE = { Pixels = 1, Glints = 1 },
	-- From a body's bricks leaving it to the first of them striking the row behind.
	STRIKES = 0.045,
	-- A spray, by which body of the swing it comes off (the last for all after): how many solid bricks, chips and streaks.
	BRICKS = { 7, 6, 5, 4, 3, 2, 1 },
	CHIPS = { 7, 6, 5, 4, 3, 2, 1 },
	STREAKS = { 5, 4, 4, 2, 2, 1, 1 },
	-- Off a body it did not break, this share of them.
	STRUCK = 0.5,
	MOST = 48,
	LEFT = 40,
	-- Faster than the rule's front, for they leave after it.
	SPEED = NumberRange.new(125, 165),
	-- They come down this far on (the rule's reach), this wide, from this high to this high.
	REACH = NumberRange.new(7, 15),
	WIDE = math.rad(17),
	FROM = NumberRange.new(2, 4.6),
	TO = NumberRange.new(0.6, 3.6),
	-- Every OVER_EVERY goes just over the first heads, where the holder sees it fly.
	OVER_EVERY = 3,
	OVER = NumberRange.new(4.8, 6.2),
	TUMBLE = NumberRange.new(14, 26),
	-- One within this of a body the spray has reached stops on it.
	STOPS = 1.9,
	-- This share of them: the rest go on into the row behind it.
	STOPPED = 0.55,
	-- What it does then: back, up, aside (studs a second); one that met nobody bounces on.
	BACK = NumberRange.new(-2, 9),
	UP = NumberRange.new(12, 24),
	SIDE = 9,
	ON = NumberRange.new(14, 24),
	ON_UP = NumberRange.new(6, 13),
	LANDS = 6,
	LAND = { Press = 1, Chips = NumberRange.new(2, 3) },
	LAND_REST = { Chips = 1 },
	DUST = { Puffs = 1 },
	DUSTS = 4,
	LIGHT = 0.35,
	LIGHT_RANGE = 12,
	LIGHT_SECONDS = 0.12,
})
-- The Mummy's, for a body that says none of its own.
local PLAIN =
	table.freeze({ Color3.fromRGB(216, 192, 146), Color3.fromRGB(122, 94, 66), Color3.fromRGB(236, 218, 180) })

type TBrick = {
	Mover: motorParts.TMover,
	Template: BasePart,
	Color: Color3,
	From: Vector3,
	To: Vector3,
	Way: Vector3,
	Axis: Vector3,
	Spin: number,
	Seconds: number,
	Age: number,
	Floor: number,
	-- What its swing's spray has met (the list is the swing's own), and whether this one stops on it.
	Walls: { Vector3 },
	Stops: boolean,
}
export type TOn = {
	Host: BasePart,
	Tip: number,
	Scale: number,
	IsClose: boolean,
	Sound: (node: string, at: Vector3?) -> (),
	FloorUnder: (at: Vector3) -> (Vector3, Color3),
	FloorParams: RaycastParams?,
}
export type TFx = {
	On: TOn,
	-- The stroke, and the points it is drawn through, newest last.
	Stroke: meleeStroke.TStrip?,
	Points: { meleeStroke.TPoint },
	WasCutting: boolean,
	-- The pan and the clock a frame ago: the arc between two frames is filled in along the turn.
	LastHeld: CFrame?,
	LastAt: number,
	-- Of the swing on now: bodies the pan met, bodies the sprays met, and whether the bricks have been heard.
	Smacked: number,
	Landed: number,
	IsHeard: boolean,
	-- When and where its bricks are heard to strike (the frames' own clock).
	HeardAt: number,
	HeardFrom: Vector3,
	-- Where what this swing's spray met stands.
	Walls: { Vector3 },
	-- The pan as it is drawn.
	Held: CFrame,
	-- It has landed and the clang is still to be thrown; when it did, and how many shakes it has given since.
	IsClanging: boolean,
	RangAt: number,
	Shaken: number,
}
export type TBite = {
	Id: any,
	At: Vector3,
	Feet: Vector3,
	From: Vector3,
	Share: number,
	IsKill: boolean,
	Bricks: { Color3 }?,
}

local random = Random.new()
local kit = kitLayers.New({ Core = true, Bloom = true, Afterglow = true })
local flying = motorParts.NewPool("PanBricks", Tune.MOST)
local left = thrownPieces.NewPool("PanBricksLeft", Tune.LEFT)
left.Landed = thrownPieces.BrickLanded
local bricks: { TBrick } = {}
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

local function burst(
	name: string,
	counts: { [string]: any },
	at: Vector3,
	up: Vector3,
	size: number,
	tones: { [string]: ColorSequence }?
)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size, at, up)
	for layer, count in counts do
		local emitter = layers.Emitters[layer]
		local tone = if tones then tones[layer] else nil
		if emitter and tone and emitter.Color ~= tone then emitter.Color = tone end
		burstLayers.Emit(layers, layer, if type(count) == "number" then count else burstLayers.Roll(count))
	end
end

-- A body's bricks as the particles take them: one record a list, made the first time it is struck.
local tonesOf: { [{ Color3 }]: { [string]: ColorSequence } } = setmetatable({}, { __mode = "k" }) :: any
local WHITE = Color3.new(1, 1, 1)
local function tones(list: { Color3 }): { [string]: ColorSequence }
	local found = tonesOf[list]
	if found then return found end
	local main, second = list[math.min(2, #list)], list[1]
	local dark = second:Lerp(Color3.new(), 0.35)
	found = {
		Streaks = ColorSequence.new({
			ColorSequenceKeypoint.new(0, main:Lerp(WHITE, 0.6)),
			ColorSequenceKeypoint.new(0.3, main:Lerp(WHITE, 0.35)),
			ColorSequenceKeypoint.new(1, second),
		}),
		Chips = ColorSequence.new({
			ColorSequenceKeypoint.new(0, main:Lerp(WHITE, 0.4)),
			ColorSequenceKeypoint.new(0.35, main),
			ColorSequenceKeypoint.new(0.75, second),
			ColorSequenceKeypoint.new(1, dark),
		}),
	}
	tonesOf[list] = found
	return found
end

local function lampAt(at: Vector3)
	local lamp, holder = light, lightAt
	if not lamp or not holder then
		local made = Instance.new("Attachment")
		made.Name = "PanLight"
		local own = Instance.new("PointLight")
		own.Shadows, own.Range, own.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(255, 196, 132)
		own.Parent = made
		made.Parent = Workspace.Terrain
		light, lightAt = own, made
		lamp, holder = own, made
	end
	(holder :: Attachment).WorldPosition = at;
	(lamp :: PointLight).Enabled = true
	litAt = clock
end

-- ================================================================ The bricks

-- `count` of `bite`'s own bricks fired from it along the flat `way`.
local function fire(bite: TBite, way: Vector3, count: number, floor: number, walls: { Vector3 })
	local folder = template("Bricks")
	if not folder then return end
	local parts = folder:GetChildren() :: { any }
	local colors = bite.Bricks or PLAIN
	local side = Vector3.new(-way.Z, 0, way.X)
	for index = 1, count do
		if #bricks >= Tune.MOST then return end
		local source = parts[random:NextInteger(1, #parts)]
		local mover = motorParts.Take(flying, source)
		if not mover then return end
		local color = colors[random:NextInteger(1, #colors)]
		mover.Part.Color = color
		-- Spread evenly over the cone, or two in three go one way.
		local turn = Tune.WIDE * math.clamp((index - 0.5) / count * 2 - 1 + random:NextNumber(-0.25, 0.25), -1, 1)
		local out = way * math.cos(turn) + side * math.sin(turn)
		local far = burstLayers.Between(Tune.REACH)
		local base = Vector3.new(bite.Feet.X, floor, bite.Feet.Z)
		local isOver = index % Tune.OVER_EVERY == 0
		if isOver then far = math.max(far, 11) end
		local from = base
			+ out * 0.7
			+ side * random:NextNumber(-0.6, 0.6)
			+ Vector3.new(0, burstLayers.Between(Tune.FROM), 0)
		local to = base + out * far + Vector3.new(0, burstLayers.Between(if isOver then Tune.OVER else Tune.TO), 0)
		bricks[#bricks + 1] = {
			Mover = mover,
			Template = source,
			Color = color,
			From = from,
			To = to,
			Way = out,
			Axis = (Vector3.new(-out.Z, 0, out.X) + random:NextUnitVector() * 0.35).Unit,
			Spin = burstLayers.Between(Tune.TUMBLE),
			Seconds = (to - from).Magnitude / burstLayers.Between(Tune.SPEED),
			Age = 0,
			Floor = floor,
			Walls = walls,
			Stops = random:NextNumber() < Tune.STOPPED,
		}
		mover.Joint.Transform = CFrame.new(from)
			* CFrame.fromAxisAngle(random:NextUnitVector(), random:NextNumber(0, 6))
	end
end

-- Brick `index` has flown its way: thrown off the body it met, or bouncing on.
local function strike(index: number, at: Vector3, hasMet: boolean)
	local brick = bricks[index]
	motorParts.Release(flying, brick.Mover)
	bricks[index] = bricks[#bricks]
	bricks[#bricks] = nil
	local way = brick.Way
	local side = Vector3.new(-way.Z, 0, way.X) * random:NextNumber(-Tune.SIDE, Tune.SIDE)
	local speed = if hasMet
		then side - way * burstLayers.Between(Tune.BACK) + Vector3.new(0, burstLayers.Between(Tune.UP), 0)
		else side * 0.4 + way * burstLayers.Between(Tune.ON) + Vector3.new(0, burstLayers.Between(Tune.ON_UP), 0)
	thrownPieces.Throw(left, brick.Template, brick.Color, at, speed, brick.Floor)
end

local function stepBricks(dt: number)
	for index = #bricks, 1, -1 do
		local brick = bricks[index]
		brick.Age += dt
		local u = brick.Age / brick.Seconds
		if u >= 1 then
			strike(index, brick.To, false)
			continue
		end
		local at = brick.From:Lerp(brick.To, u)
		if brick.Stops then
			local hasMet = false
			for _, wall in brick.Walls do
				local gap = (at - wall) * FLAT
				if gap:Dot(gap) < Tune.STOPS * Tune.STOPS then
					hasMet = true
					break
				end
			end
			if hasMet then
				strike(index, at - brick.Way * 0.6, true)
				continue
			end
		end
		brick.Mover.Joint.Transform = CFrame.new(at) * CFrame.fromAxisAngle(brick.Axis, brick.Age * brick.Spin)
	end
end

-- ================================================================ The stroke

-- What a point's colour goes through as it ages, over COOLED seconds.
local COOLING = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 251, 240)),
	ColorSequenceKeypoint.new(0.2, Color3.fromRGB(252, 226, 190)),
	ColorSequenceKeypoint.new(0.42, Color3.fromRGB(226, 170, 122)),
	ColorSequenceKeypoint.new(0.72, Color3.fromRGB(152, 106, 76)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(92, 66, 54)),
})
local COOLED = 0.125
local cooled = meleeStroke.Cooling(Tune.LIFE, function(age: number): Color3
	local share = age / COOLED
	local keys = COOLING.Keypoints
	for index = 2, #keys do
		local a, b = keys[index - 1], keys[index]
		if share <= b.Time then return a.Value:Lerp(b.Value, (share - a.Time) / (b.Time - a.Time)) end
	end
	return keys[#keys].Value
end)

local LOOK: meleeStroke.TLook = table.freeze({
	Life = Tune.LIFE,
	Fly = Tune.FLY,
	FlyRate = Tune.FLY_RATE,
	Pull = Tune.PULL,
	Width = Tune.WIDTH,
	Cooled = cooled,
})
local CLOSE_LOOK: meleeStroke.TLook = table.freeze({
	Life = Tune.LIFE,
	Fly = Tune.CLOSE_FLY,
	FlyRate = Tune.FLY_RATE,
	Pull = Tune.CLOSE_PULL,
	Width = Tune.CLOSE_WIDTH,
	Cooled = cooled,
})

-- Through its points: laid while the pan swings, then left to fly out and cool. On the frames' clock: the hit-stop holds the
-- pan, and its stroke is gone meanwhile.
local function layStroke(self: TFx, held: CFrame, isCutting: boolean)
	local now = clock
	local on, points = self.On, self.Points
	if isCutting and not on.IsClose then
		local was = self.LastHeld or held
		local tip = held.Position + held.LookVector * on.Tip
		local way = tip - was.Position - was.LookVector * on.Tip
		local sight = (tip - Workspace.CurrentCamera.CFrame.Position).Unit
		isCutting = (way - sight * way:Dot(sight)).Magnitude > way.Magnitude * Tune.ACROSS
	end
	if isCutting then
		if not self.WasCutting then table.clear(points) end
		meleeStroke.Trace(
			points,
			self.LastHeld or held,
			held,
			on.Tip * (if on.IsClose then Tune.CLOSE_ALONG else Tune.ALONG),
			if on.IsClose then Tune.CLOSE_APART else Tune.APART,
			Tune.POINTS,
			self.LastAt,
			now
		)
	end
	self.LastHeld, self.LastAt = held, now
	self.WasCutting = isCutting

	if self.Stroke then meleeStroke.Follow(self.Stroke, points, now, if on.IsClose then CLOSE_LOOK else LOOK) end
end

-- ================================================================ The stage's calls

function fryingPanFx.New(on: TOn): TFx
	left.FloorParams = on.FloorParams
	local self: TFx = {
		On = on,
		Stroke = nil,
		Points = {},
		WasCutting = false,
		LastHeld = nil,
		LastAt = 0,
		Smacked = 0,
		Landed = 0,
		IsHeard = true,
		HeardAt = math.huge,
		HeardFrom = Vector3.zero,
		Walls = {},
		Held = CFrame.identity,
		IsClanging = false,
		RangAt = -math.huge,
		Shaken = math.huge,
	}
	local source = template("Stroke")
	if source and source:IsA("Beam") then
		self.Stroke = meleeStroke.New(source, meleeStroke.PICTURES.Stroke, "PanStroke")
	end
	return self
end

function fryingPanFx.Destroy(self: TFx)
	if self.Stroke then meleeStroke.Drop(self.Stroke) end
end

function fryingPanFx.Swing(self: TFx)
	self.Smacked, self.Landed, self.IsHeard, self.HeardAt = 0, 0, true, math.huge
	-- A new list: the last swing's bricks keep theirs.
	self.Walls = {}
end

-- The pan lands: the clang is thrown in this frame's Step, where the pan is then.
function fryingPanFx.Blow(self: TFx, blow: { HasBody: boolean })
	if blow.HasBody or self.Smacked > 0 then self.IsClanging = true end
end

-- `count` places round the pan's rim, `layers` out of each.
local function offRim(self: TFx, held: CFrame, count: number, layers: { [string]: any }, isShaken: boolean?)
	local on = self.On
	local first = random:NextNumber(0, math.pi * 2)
	for index = 1, count do
		local turn = first + (index + random:NextNumber(-0.25, 0.25)) / count * math.pi * 2
		local out = Vector3.new(0, math.cos(turn), math.sin(turn))
		local way = held:VectorToWorldSpace(out)
		-- First person's all leave its upper half: under it they would hang over the pan as it goes on.
		if on.IsClose and way.Y < 0 then
			out, way = -out, -way
		end
		local at = (Vector3.new(Tune.RIM_OUT, 0, -Tune.PAN) + out * Tune.RIM_WIDE) * on.Scale
		-- What is shaken off it goes up and aside, never down over its holder; nor anything into the eye.
		if (isShaken or on.IsClose) and way.Y < 0.1 then way = Vector3.new(way.X, 0.1 - way.Y, way.Z).Unit end
		burst("Rim", layers, held * at, way, if on.IsClose then Tune.CLOSE_RIM_SIZE else 1)
	end
end

local function clang(self: TFx, held: CFrame)
	self.IsClanging = false
	self.RangAt, self.Shaken = clock, 0
	local on = self.On
	local at = held * (Vector3.new(0.6, 0, -Tune.PAN) * on.Scale)
	burst("Clang", { Core = 1, Bloom = 1, Afterglow = 1 }, at, held.RightVector, if on.IsClose then Tune.CLOSE else 1)
	if on.IsClose then
		offRim(self, held, Tune.CLOSE_POINTS, Tune.CLOSE_RIM)
	else
		offRim(self, held, Tune.RIM_POINTS, Tune.RIM)
	end
	lampAt(at)
	on.Sound("Bong", at)
end

local function pick(list: { number }, index: number): number
	return list[math.min(index, #list)]
end

-- The shot out of a body: its bricks, their chips and streaks.
local function shoot(bite: TBite, way: Vector3, index: number, floor: number, walls: { Vector3 })
	local share = if bite.IsKill then 1 else Tune.STRUCK
	burst("Spray", {
		Chips = math.ceil(pick(Tune.CHIPS, index) * share),
		Streaks = math.ceil(pick(Tune.STREAKS, index) * share),
	}, bite.At + way * 0.8, way + Vector3.new(0, -0.05, 0), 1, tones(bite.Bricks or PLAIN))
	if index <= Tune.DUSTS then
		burst("Dust", Tune.DUST, Vector3.new(bite.Feet.X, floor + 0.3, bite.Feet.Z) + way * 2, way, 1)
	end
	fire(bite, way, math.max(math.round(pick(Tune.BRICKS, index) * share * fxBudget.Share()), 1), floor, walls)
end

local function smacked(self: TFx, bite: TBite, way: Vector3)
	self.Smacked += 1
	local index = self.Smacked
	shoot(bite, way, index, self.On.FloorUnder(bite.Feet).Y, self.Walls)
	-- The first bricks strike this long after the blow.
	local due = clock + Tune.STRIKES
	if self.IsHeard or due > self.HeardAt then
		self.IsHeard = false
		self.HeardAt = due
		self.HeardFrom = bite.At + way * 9
	end
end

-- A body the spray has reached: half of what comes by stops on it.
local function sprayed(self: TFx, bite: TBite, way: Vector3)
	self.Landed += 1
	local index = self.Landed
	self.HeardFrom = bite.At
	self.Walls[#self.Walls + 1] = bite.At
	burst(
		"Land",
		if index <= Tune.LANDS then Tune.LAND else Tune.LAND_REST,
		bite.At - way * 0.9 + Vector3.new(0, random:NextNumber(-0.8, 0.6), 0),
		Vector3.new(0, 1, 0) - way * 0.8,
		if bite.IsKill then 1.25 else 1,
		tones(bite.Bricks or PLAIN)
	)
end

-- A body struck: by the pan itself (a whole blow), or by the spray (a share of one).
function fryingPanFx.Bite(self: TFx, bite: TBite)
	local out = (bite.At - bite.From) * FLAT
	local way = if out.Magnitude > 0.05 then out.Unit else -Vector3.zAxis
	if bite.Share > 0.9 then
		smacked(self, bite, way)
	else
		sprayed(self, bite, way)
	end
end

function fryingPanFx.Told(_self: TFx, _code: number, _value: number, _spot: Vector3?) end

function fryingPanFx.Step(self: TFx, frame: { Held: CFrame, IsCutting: boolean, Dt: number, State: any })
	-- The pan's shiver goes on through the hit-stop (meleeKinds' Pieces draws it).
	local state = frame.State
	if state.RingAge then
		state.RingAge += frame.Dt
	end
	local held = frame.Held
	-- Nothing streams off it while it hangs there ringing.
	local isCutting = frame.IsCutting and (not state.RingAge or state.RingAge > Tune.STREAMS)
	self.Held = held
	layStroke(self, held, isCutting)
	if self.IsClanging then clang(self, held) end
	local shake = Tune.SHAKES[self.Shaken + 1]
	if shake and clock - self.RangAt >= shake then
		self.Shaken += 1
		-- In first person the pan's own shiver is enough: a spark this near the eye is a white line across the view.
		if not self.On.IsClose then offRim(self, held, Tune.SHAKEN, Tune.SHAKE, true) end
	end
	if not self.IsHeard and clock >= self.HeardAt then
		self.IsHeard = true
		self.On.Sound("Bricks", self.HeardFrom)
	end
end

-- Everybody's bricks: once a frame, `dt` the match's seconds.
function fryingPanFx.EndFrame(timeScale: number, dt: number)
	clock += dt
	if #bricks > 0 then stepBricks(dt) end
	thrownPieces.Step(left, timeScale)
	local lamp = light
	if lamp and lamp.Enabled then
		local share = 1 - (clock - litAt) / Tune.LIGHT_SECONDS
		lamp.Enabled = share > 0
		lamp.Brightness = Tune.LIGHT * math.max(share, 0)
	end
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(fryingPanFx)
