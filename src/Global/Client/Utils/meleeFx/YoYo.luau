-- The Yo-Yo as it is seen: a solid blue streak behind the disc out and home; where it stops, a saw of fat blue strokes
-- turning round it (as wide as it bites) that kicks at every bite, steel off its rim and the bodies' own bricks thrown the way
-- the rim goes; light down the string as it is hauled in, and the slap in the palm. Templates: Effects.YoYoFx (make_kit.py);
-- one the place lacks is skipped.
-- Everything hangs on the disc's own beats, read off the holder's motion (yoyoMotion's state: Phase, SpunAt, YankedAt,
-- CaughtAt); the view's answers and the cues Bite, Snap, Catch and the loop Spin are given here too, for no blow of it lands
-- on a fixed beat.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local burstLayers = require(script.Parent.Parent.burstLayers)
local kitLayers = require(script.Parent.Parent.kitLayers)
local thrownPieces = require(script.Parent.Parent.thrownPieces)
local Times = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.YoYo).Tune

local yoyoFx = {}

local KIT = "YoYoFx"
local V = Vector3.new
local Tune = table.freeze({
	-- The streak reaches back to where the disc was TAIL seconds ago; its widths as shares of the disc's.
	TAIL = 0.09,
	-- Its places remembered, a frame each.
	BEEN = 14,
	WIDE = 0.56,
	WIDE_CORE = 0.2,
	-- The saw: OUTER strokes with their middle this far out and this wide (so their edge is on what it bites), INNER ones
	-- between; how much of the circle each covers (radians), and how fast they turn.
	STROKES = 3,
	OUTER = { At = 2.25, Wide = 1.05, Span = 1.95, Rate = 27 },
	INNER = { At = 1.42, Wide = 0.62, Span = 2, Rate = 36 },
	OPENS = 0.05,
	SHUTS = 0.06,
	-- Each bite throws it wider for a moment.
	KICK = 0.16,
	-- It is never seen flatter than this from the eye (a cosine). It stands where it is: who is before it hides it.
	FACING = 0.66,
	-- Going through a body, out and (more of it, BACK its size) home: at most CUTS of them a frame.
	CUT = { Pixels = NumberRange.new(2, 3), Deep = 1, Sparks = NumberRange.new(2, 3) },
	CUT_BACK = {
		Pixels = NumberRange.new(2, 3),
		Deep = NumberRange.new(1, 2),
		Sparks = NumberRange.new(3, 4),
	},
	BACK = 1.2,
	CUTS = 5,
	-- The stroke that whips round each: its life, how far round and how far out it goes, how wide it is at its front.
	CUT_LIFE = 0.2,
	CUT_SPAN = 2.3,
	CUT_AT = 1.8,
	CUT_WIDE = 0.85,
	-- It is widest this far along, and cools a step at each of these shares of its life.
	PEAK = 0.6,
	COOLS_AT = { 0, 0.3, 0.62 },
	-- One Bite is heard at most this often (seconds).
	BITE_GAP = 0.06,
	MEET = { Core = 1, Pixels = NumberRange.new(6, 8), Deep = NumberRange.new(4, 5), Sparks = NumberRange.new(4, 5) },
	RIM = { Sparks = NumberRange.new(2, 3), Pixels = NumberRange.new(1, 2), Deep = 1 },
	RIMS = 3,
	-- The first BRICKS bodies of a bite throw a brick; the rest are left to the game's own burst.
	BRICKS = 3,
	BRICKS_MOST = 26,
	BRICK_SPEED = NumberRange.new(24, 38),
	BRICK_UP = NumberRange.new(9, 19),
	SWIRL = { Puffs = 2 },
	YANK = { Pixels = NumberRange.new(5, 6), Deep = NumberRange.new(3, 4) },
	CATCH = {
		Core = 1,
		Pixels = NumberRange.new(4, 5),
		Cream = NumberRange.new(5, 6),
		Chalk = 4,
	},
	-- First person: what is thrown nearer than NEAR has small pieces (its kit's Close copy), and the saw is as much smaller as it
	-- is nearer than this, no smaller than LEAST.
	NEAR = 9,
	LEAST = 0.6,
	-- The light down the hauled string.
	TAUT = 0.09,
	TAUT_WIDE = 0.34,
	LIGHT = 0.28,
	LIGHT_RANGE = 12,
})

-- The colours of a stroke round a body as it cools, its tail's and its nose's.
local WHITE, ICE, SKY = Color3.new(1, 1, 1), Color3.fromRGB(206, 238, 255), Color3.fromRGB(84, 186, 255)
local BLUE, NAVY, DARK = Color3.fromRGB(26, 122, 236), Color3.fromRGB(18, 62, 158), Color3.fromRGB(14, 34, 92)
local COOLING = table.freeze({
	{ Tail = ColorSequence.new(BLUE, SKY), Nose = ColorSequence.new(SKY, WHITE) },
	{ Tail = ColorSequence.new(NAVY, SKY), Nose = ColorSequence.new(SKY, ICE) },
	{ Tail = ColorSequence.new(DARK, BLUE), Nose = ColorSequence.new(BLUE, SKY) },
})

export type TOn = { [string]: any }
type TBand = { Beam: Beam, From: Attachment, To: Attachment, IsShown: boolean }
type TCut = { Id: any, At: Vector3, Time: number, Sign: number, Size: number }
type TStroke = { Tail: TBand, Nose: TBand, Step: number }
export type TFx = {
	On: TOn,
	Streak: TBand?,
	Core: TBand?,
	Taut: TBand?,
	Strokes: { TStroke },
	Light: PointLight?,
	LightAt: Attachment?,
	Clock: number,
	-- Where the disc was, newest first.
	Been: { { At: Vector3, Time: number } },
	Phase: string,
	Kind: string,
	At: Vector3,
	Axle: Vector3,
	TurnSpeed: number,
	-- Bodies bitten since the last frame, and by this throw.
	Bitten: number,
	Total: number,
	Ticks: number,
	KickedAt: number,
	ShutAt: number,
	Angle: number,
	-- The way it flies (unit).
	Going: Vector3,
	-- The strokes of the bodies gone through last, by the band that draws each, and whose turn is next.
	Cuts: { TCut },
	NextCut: number,
	HeardAt: number,
	Saw: number,
	Area: number,
}

local random = Random.new()
local kit = kitLayers.New({})
local bricks = thrownPieces.NewPool("YoYoBricks", Tune.BRICKS_MOST)
bricks.Landed = thrownPieces.BrickLanded

local function template(name: string): Instance?
	local folder = kit.Templates
	if not folder or not folder.Parent then
		local effects = ReplicatedStorage:FindFirstChild("Effects")
		folder = if effects then effects:FindFirstChild(KIT) else nil
		kit.Templates = folder
	end
	return if folder then folder:FindFirstChild(name) else nil
end

local function burst(name: string, counts: { [string]: any }, at: Vector3, up: Vector3, size: number?)
	if not template(name) then return end
	local layers = kitLayers.PlaceSized(kit, name, size or 1, at, up)
	for layer, count in counts do
		burstLayers.Emit(layers, layer, if type(count) == "number" then count else burstLayers.Roll(count))
	end
end

-- Template `name`, or first person's own of it for what is thrown at `at` near the eye.
local function copyFor(self: TFx, name: string, at: Vector3): string
	if not self.On.IsClose then return name end
	local far = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	return if far < Tune.NEAR then name .. "Close" else name
end

-- ================================================================ Its beams

local function newBand(name: string): TBand?
	local source = template(name)
	if not source or not source:IsA("Beam") then return nil end
	local from, to = Instance.new("Attachment"), Instance.new("Attachment")
	from.Name, to.Name = "YoYoFrom", "YoYoTo"
	from.Parent, to.Parent = Workspace.Terrain, Workspace.Terrain
	local beam = source:Clone()
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Parent = Workspace.Terrain
	return { Beam = beam, From = from, To = to, IsShown = false }
end

local function show(band: TBand?, isShown: boolean)
	if not band or band.IsShown == isShown then return end
	band.IsShown = isShown
	band.Beam.Enabled = isShown
end

local function layBand(band: TBand?, from: Vector3, to: Vector3, wide: number, narrow: number)
	if not band then return end
	show(band, true)
	band.From.WorldPosition, band.To.WorldPosition = from, to
	band.Beam.Width0, band.Beam.Width1 = wide, narrow
end

function yoyoFx.New(on: TOn): TFx
	bricks.FloorParams = on.FloorParams
	local self: TFx = {
		On = on,
		Streak = newBand("Streak"),
		Core = newBand("Core"),
		Taut = newBand("Taut"),
		Strokes = {},
		Light = nil,
		LightAt = nil,
		Clock = 0,
		Been = {},
		Phase = "Palm",
		Kind = "Over",
		At = Vector3.zero,
		Axle = Vector3.yAxis,
		TurnSpeed = 1,
		Bitten = 0,
		Total = 0,
		Ticks = 0,
		KickedAt = -math.huge,
		ShutAt = -math.huge,
		Angle = 0,
		Going = -Vector3.zAxis,
		Cuts = {},
		NextCut = 0,
		HeardAt = -math.huge,
		Saw = 0,
		-- What it bites grows with its holder's reach, and the saw with it.
		Area = if on.Gun then on.Gun.AreaScale or 1 else 1,
	}
	for index = 1, Tune.STROKES * 2 do
		local tail, nose = newBand("StrokeTail"), newBand("StrokeNose")
		if tail and nose then self.Strokes[index] = { Tail = tail, Nose = nose, Step = 0 } end
	end
	return self
end

local function drop(band: TBand?)
	if not band then return end
	band.Beam:Destroy()
	band.From:Destroy()
	band.To:Destroy()
end

function yoyoFx.Destroy(self: TFx)
	self.On.Loop("Spin", false)
	drop(self.Streak)
	drop(self.Core)
	drop(self.Taut)
	for _, stroke in self.Strokes do
		drop(stroke.Tail)
		drop(stroke.Nose)
	end
	if self.LightAt then self.LightAt:Destroy() end
end

-- Its glow falls on whoever it passes: one lamp that rides it from the hand to the hand.
local function stepLight(self: TFx, isOut: boolean)
	local holder, lamp = self.LightAt, self.Light
	if not isOut then
		if lamp and lamp.Enabled then lamp.Enabled = false end
		return
	end
	if not holder or not lamp then
		holder, lamp = Instance.new("Attachment"), Instance.new("PointLight")
		assert(holder and lamp)
		holder.Name = "YoYoLight"
		lamp.Shadows, lamp.Range, lamp.Color = false, Tune.LIGHT_RANGE, Color3.fromRGB(120, 200, 255)
		lamp.Brightness = Tune.LIGHT
		lamp.Parent = holder
		holder.Parent = Workspace.Terrain
		self.LightAt, self.Light = holder, lamp
	end
	assert(holder and lamp)
	holder.WorldPosition = self.At
	if not lamp.Enabled then lamp.Enabled = true end
end

local function answer(self: TFx, kick: Vector3, shake: number, zoom: number)
	if self.On.Answer then self.On.Answer(kick, shake, zoom) end
end

-- ================================================================ What the holder's side calls

function yoyoFx.Swing(self: TFx, swing: { Kind: string })
	self.Kind, self.Total = swing.Kind, 0
	local side = if swing.Kind == "Side" then 1 else -1
	answer(self, V(-1.5, 1.6 * side, 1.5 * side), 0, 0)
end

function yoyoFx.Blow(_self: TFx) end
function yoyoFx.Told(_self: TFx) end

-- The way the rim goes at `at` (a unit vector).
local function rimWay(self: TFx, at: Vector3): Vector3
	local out = at - self.At
	out = V(out.X, 0, out.Z)
	local way =
		self.Axle:Cross(if out.Magnitude > 0.2 then out else V(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)))
	way *= if self.TurnSpeed < 0 then -1 else 1
	-- Nothing is thrown at the lens: what of it goes to the eye goes up instead.
	local toEye = Workspace.CurrentCamera.CFrame.Position - at
	toEye = if toEye.Magnitude > 0.1 then toEye.Unit else Vector3.yAxis
	local towards = math.max(way:Dot(toEye), 0)
	way += V(0, 0.4 * towards, 0) - toEye * towards * 1.25
	return if way.Magnitude > 1e-3 then way.Unit else Vector3.xAxis
end

-- A body it goes through or grinds.
function yoyoFx.Bite(self: TFx, bite: { [string]: any })
	self.Bitten += 1
	self.Total += 1
	local at: Vector3 = bite.At
	local way = rimWay(self, at)
	local isThrough = self.Phase == "Out" or self.Phase == "Home"
	if isThrough then
		local going, isBack = self.Going, self.Phase == "Home"
		if self.Bitten <= Tune.CUTS then
			local index = self.NextCut % (Tune.STROKES * 2) + 1
			self.NextCut = index
			self.Cuts[index] = {
				Id = bite.Id,
				At = V(at.X, math.min(self.At.Y, at.Y + 0.5), at.Z),
				Time = self.Clock,
				Sign = if self.TurnSpeed < 0 then -1 else 1,
				Size = if isBack then Tune.BACK else 1,
			}
			-- Level with the disc as far as the body goes, on the side of it that is seen.
			local level = V(at.X, math.min(self.At.Y, at.Y + 0.7), at.Z)
			-- Coming home nothing is thrown at its holder.
			local thrown = if isBack
				then V(0, 1, 0) + going * (if self.On.IsClose then -0.3 else 0.35)
				else going + V(0, 0.45, 0)
			burst(
				copyFor(self, "Cut", level),
				if isBack then Tune.CUT_BACK else Tune.CUT,
				level,
				thrown,
				if isBack then Tune.BACK else 1
			)
		end
		-- Its brick goes on with the disc.
		way = (going + way * 0.35).Unit
	end
	if self.Bitten > Tune.BRICKS then return end
	local far = (at - Workspace.CurrentCamera.CFrame.Position).Magnitude
	-- Near first person's eye a brick is a wall before the disc: the game's own burst is enough there.
	if self.On.IsClose and far < Tune.NEAR then return end
	local folder = template("Debris")
	if not folder then return end
	if thrownPieces.Allowed(bricks, 1, far) < 1 then return end
	local parts = folder:GetChildren() :: { any }
	local colors = bite.Bricks
	thrownPieces.Throw(
		bricks,
		parts[random:NextInteger(1, #parts)],
		if colors and #colors > 0 then colors[random:NextInteger(1, #colors)] else Color3.fromRGB(206, 196, 168),
		at,
		way * burstLayers.Between(Tune.BRICK_SPEED) + V(0, burstLayers.Between(Tune.BRICK_UP), 0),
		(self.On.FloorUnder(at)).Y
	)
end

-- ================================================================ A frame

-- Where the disc was `ago` seconds ago.
local function beenAt(self: TFx, ago: number): Vector3
	local been = self.Been
	local time = self.Clock - ago
	for index = 1, #been do
		local old = been[index]
		if old.Time > time then continue end
		local new = been[index - 1]
		if not new then return old.At end
		return old.At:Lerp(new.At, (time - old.Time) / math.max(new.Time - old.Time, 1e-4))
	end
	return if #been > 0 then been[#been].At else self.At
end

local function stepStreak(self: TFx, phase: string, size: number)
	local tail = beenAt(self, Tune.TAIL)
	local long = (tail - self.At).Magnitude
	-- Only what is thrown leaves one, never the hand's own swing.
	if long < 0.9 or phase == "Palm" then
		show(self.Streak, false)
		show(self.Core, false)
		return
	end
	-- Thickest at full speed.
	local wide = math.min(long / 3.5, 1) * 1.79 * size
	layBand(self.Streak, self.At, tail, wide * Tune.WIDE, wide * Tune.WIDE * 0.35)
	layBand(self.Core, self.At, tail, wide * Tune.WIDE_CORE, wide * Tune.WIDE_CORE * 0.3)
end

-- An end of a stroke at `angle` round the circle of `a` and `b`, `far` out: X along the stroke's way, its width across it.
local function putEnd(
	holder: Attachment,
	at: Vector3,
	a: Vector3,
	b: Vector3,
	axle: Vector3,
	angle: number,
	far: number
)
	local out = a * math.cos(angle) + b * math.sin(angle)
	holder.WorldCFrame = CFrame.fromMatrix(at + out * far, axle:Cross(out), out)
end

-- The plane a stroke round `at` is drawn in: across `axle`, leant to the eye as far as it must be to be seen.
-- Its two ways, its axle (turned the way `sign` goes) and that sign as seen.
local function leaned(at: Vector3, axle: Vector3, sign: number): (Vector3, Vector3, Vector3, number)
	local toEye = (Workspace.CurrentCamera.CFrame.Position - at).Unit
	local normal = axle
	local facing = normal:Dot(toEye)
	if facing < 0 then
		normal, facing, sign = -normal, -facing, -sign
	end
	if facing < Tune.FACING then
		local flat = normal - toEye * facing
		normal = flat.Unit * math.sqrt(1 - Tune.FACING * Tune.FACING) + toEye * Tune.FACING
	end
	local a = normal:Cross(toEye)
	a = if a.Magnitude > 1e-3 then a.Unit else Vector3.xAxis
	return a, normal:Cross(a), normal * sign, sign
end

-- `band` laid from `back` to `front` (radians) round it, `far` out, `narrow` at its back and `wide` at its front.
local function layPart(
	band: TBand,
	at: Vector3,
	a: Vector3,
	b: Vector3,
	axle: Vector3,
	back: number,
	front: number,
	far: number,
	narrow: number,
	wide: number
)
	putEnd(band.From, at, a, b, axle, back, far)
	putEnd(band.To, at, a, b, axle, front, far)
	show(band, true)
	local bend = 4 / 3 * math.tan(math.abs(front - back) / 4) * far
	band.Beam.CurveSize0, band.Beam.CurveSize1 = bend, bend
	band.Beam.Width0, band.Beam.Width1 = narrow, wide
end

-- A whole stroke: thin at both ends, `wide` at PEAK of its way, in the colours of `step` (COOLING).
local function layStroke(
	stroke: TStroke,
	at: Vector3,
	a: Vector3,
	b: Vector3,
	axle: Vector3,
	back: number,
	front: number,
	far: number,
	wide: number,
	step: number
)
	if stroke.Step ~= step then
		stroke.Step = step
		stroke.Tail.Beam.Color, stroke.Nose.Beam.Color = COOLING[step].Tail, COOLING[step].Nose
	end
	local peak = back + (front - back) * Tune.PEAK
	layPart(stroke.Tail, at, a, b, axle, back, peak, far, 0.03, wide)
	layPart(stroke.Nose, at, a, b, axle, peak, front, far, wide, 0.03)
end

local function hideStroke(stroke: TStroke)
	show(stroke.Tail, false)
	show(stroke.Nose, false)
end

-- How much smaller first person has what is `at`, near its eye.
local function closeness(self: TFx, at: Vector3): number
	if not self.On.IsClose then return 1 end
	return math.clamp((at - Workspace.CurrentCamera.CFrame.Position).Magnitude / Tune.NEAR, Tune.LEAST, 1)
end

-- The strokes round the bodies it went through: each whips round the side of its body that is seen, the way the disc turns, cools
-- and is gone.
local function stepCuts(self: TFx)
	for index, stroke in self.Strokes do
		local cut = self.Cuts[index]
		local u = if cut then (self.Clock - cut.Time) / Tune.CUT_LIFE else 1
		if u >= 1 then
			hideStroke(stroke)
			continue
		end
		local step = if u >= Tune.COOLS_AT[3] then 3 elseif u >= Tune.COOLS_AT[2] then 2 else 1
		local at = self.On.Where(cut.Id)
		if at then cut.At = V(at.X, cut.At.Y, at.Z) end
		local a, b, axle, sign = leaned(cut.At, self.Axle, cut.Sign)
		local gone = 1 - (1 - u) * (1 - u)
		local front = (-3.7 + 4.3 * gone) * sign
		local back = front - Tune.CUT_SPAN * math.min(gone * 3, 1) * sign
		local size = cut.Size * closeness(self, cut.At)
		local far, wide = (Tune.CUT_AT + 0.4 * gone) * size, Tune.CUT_WIDE * (1 - u * u) * size
		layStroke(stroke, cut.At, a, b, axle, back, front, far, wide, step)
	end
end

local function stepSaw(self: TFx, dt: number, isOn: boolean)
	self.Saw = math.clamp(self.Saw + (if isOn then dt / Tune.OPENS else -dt / Tune.SHUTS), 0, 1)
	local open = self.Saw
	if open <= 0 then
		stepCuts(self)
		return
	end
	local turning = if self.TurnSpeed < 0 then -1 else 1
	self.Angle += dt
	local a, b, axle, sign = leaned(self.At, self.Axle, turning)
	local kick = 1 + Tune.KICK * math.exp(-(self.Clock - self.KickedAt) * 22)
	local size = closeness(self, self.At) * self.Area * kick
	-- Opens out of the disc, shuts back into it.
	local grown = (0.45 + 0.55 * open) * size
	for index, stroke in self.Strokes do
		local isOuter = index <= Tune.STROKES
		local own = if isOuter then Tune.OUTER else Tune.INNER
		local front = self.Angle * own.Rate * sign + (index + (if isOuter then 0 else 0.5)) * math.pi * 2 / Tune.STROKES
		layStroke(
			stroke,
			self.At,
			a,
			b,
			axle,
			front - own.Span * sign,
			front,
			own.At * grown,
			own.Wide * open * size,
			if isOuter then 3 else 2
		)
	end
end

-- One bite's worth off the rim, whether or not it has a body.
local function tick(self: TFx, hasBody: boolean)
	self.KickedAt = self.Clock
	local first = random:NextNumber(0, math.pi * 2)
	for index = 1, if hasBody then Tune.RIMS else 1 do
		local angle = first + index * math.pi * 2 / Tune.RIMS
		local out = V(math.cos(angle), 0, math.sin(angle))
		local from = self.At + out * 1.1
		burst(copyFor(self, "Rim", from), Tune.RIM, from, rimWay(self, self.At + out) + V(0, 0.28, 0))
	end
	local floor = self.On.FloorUnder(self.At)
	for index = 1, 2 do
		local out = V(math.cos(first + index * math.pi), 0, math.sin(first + index * math.pi))
		burst(
			"Swirl",
			Tune.SWIRL,
			floor + out * 1.9 + V(0, 0.45, 0),
			rimWay(self, self.At + out) * V(1, 0, 1) + out * 0.3
		)
	end
end

export type TFrame = { Dt: number, Clock: number, State: any, [string]: any }

function yoyoFx.Step(self: TFx, frame: TFrame)
	local state, on = frame.State, self.On
	self.Clock += frame.Dt
	local phase, was = state.Phase, self.Phase
	local part: BasePart? = on.Piece("Body")
	local moved = state.At - self.At
	if moved.Magnitude > 0.3 then self.Going = moved.Unit end
	self.At, self.Axle, self.TurnSpeed = state.At, state.Axle, state.TurnSpeed
	local been = self.Been
	local oldest = if #been >= Tune.BEEN then table.remove(been) else nil
	local newest = oldest or { At = self.At, Time = self.Clock }
	newest.At, newest.Time = self.At, self.Clock
	table.insert(been, 1, newest)
	-- What the last frame drew of it, before its rim is thrown.
	local hasBitten = self.Bitten > 0
	self.Bitten = 0
	local side = if self.Kind == "Side" then 1 else -1
	local toHand = if (state.Knot - self.At).Magnitude > 0.05 then (state.Knot - self.At).Unit else Vector3.yAxis

	if phase ~= was then
		self.Phase = phase
		if phase == "Spin" then
			self.Ticks = 0
			on.Loop("Spin", true, 1)
			if self.Total > 0 then
				local at = self.At
				burst(copyFor(self, "Meet", at), Tune.MEET, at, -toHand + V(0, 0.6, 0))
				answer(self, V(0.9, 0, -0.8 * side), 0.75, 2)
			end
		elseif phase == "Home" then
			on.Loop("Spin", false)
			on.Sound("Snap", self.At)
			local at = self.At
			-- Off the way it goes, never at its holder's own eye.
			burst(copyFor(self, "Yank", at), Tune.YANK, at, if on.IsClose then V(0, 1, 0) - toHand * 0.4 else toHand)
			answer(self, V(1.7, -1.3 * side, -1.2 * side), 0.35, 0)
		elseif phase == "Palm" then
			on.Loop("Spin", false)
			if was == "Home" then
				on.Sound("Catch", self.At)
				local back = -(frame.Way or Vector3.zAxis) + V(0, 0.8, 0)
				burst(copyFor(self, "Catch", self.At), Tune.CATCH, self.At, back)
				answer(self, V(2.6, -1.2, -2), 0.7, 1.5)
			end
		end
	end

	if hasBitten then
		if self.Clock - self.HeardAt >= Tune.BITE_GAP then
			self.HeardAt = self.Clock
			on.Sound("Bite", self.At)
		end
		if phase == "Spin" then
			answer(self, V(0.35, random:NextNumber(-0.4, 0.4), random:NextNumber(-0.5, 0.5)), 0.42, 0)
		elseif phase == "Out" then
			answer(self, V(-0.25, random:NextNumber(-0.3, 0.3), 0), 0.3, 0)
		elseif phase == "Home" then
			answer(self, V(0.45, random:NextNumber(-0.4, 0.4), 0), 0.5, 0)
		end
	end
	if phase == "Spin" then
		local due = math.floor((state.Clock - state.SpunAt - Times.FIRST_BITE) / Times.BITE_EVERY + 1e-3) + 1
		if due > self.Ticks and self.Ticks < 4 then
			self.Ticks = due
			tick(self, hasBitten)
		end
	end

	local size = if part then part.Size.X / 1.79 else 1
	stepStreak(self, phase, size)
	stepSaw(self, frame.Dt, phase == "Spin")

	-- Hauled: light runs the string and is gone.
	local since = state.Clock - state.YankedAt
	if phase == "Home" and since < Tune.TAUT then
		local left = 1 - since / Tune.TAUT
		local wide = Tune.TAUT_WIDE * left
		layBand(
			self.Taut,
			state.Exit,
			state.Knot,
			if on.IsClose then wide * 0.3 else wide,
			wide * (if on.IsClose then 0.35 else 1)
		)
	else
		show(self.Taut, false)
	end

	stepLight(self, phase ~= "Palm")
end

function yoyoFx.EndFrame(timeScale: number)
	thrownPieces.Step(bricks, timeScale)
	kitLayers.SetTimeScale(kit, timeScale)
	kitLayers.EndFrame(kit)
end

return table.freeze(yoyoFx)
