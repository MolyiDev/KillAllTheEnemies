-- The ray the deep giants (the Molten and the Shattered) let out of their Heart, along a way of points from crystal to crystal: the breaker's and
-- Doomsday's ray (VFX.md 131, 67) in his violet. One Beam a layer, its outline in its picture (rayShape): a soft glow, a dark edge, violet paint, a thin
-- white heart and two rows of pixels racing down it. It leaves what lets it out thin and opens as it goes, white from edge to edge only as it is
-- struck. Before it a hairline shows its way, a thread that swells at each step of the charge and is cut for the breath. Let go of, its bands
-- close first and its heart is a hairline to the end.
-- On the floor under it lies its light, as wide as it burns; what it throws up there and where it lands (deepBurn) is its owner's. What burns is told by the
-- server's own lines on the floor (TelegraphController), as wide as WIDE. Its points may be moved every frame (a hand that carries a crystal turns it).
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local rayShape = require(script.Parent.Parent.Parent.GlobalClient.Utils.rayShape)

local deepRay = {}

local UP = Vector3.yAxis
local FLAT = Vector3.new(1, 0, 1)
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

-- The light a ray lays on the floor (Assets/effects/rays/sprites/glowstrip.png), and a row of it (Assets/effects/core/moltenfx/textures/ray_glow.png).
-- Paint: its body in pixels (Assets/effects/core/style/molten/ray/make_ray.py). NOT UPLOADED: a file of this PC until it is, then its id.
deepRay.IMAGES = {
	Strip = "rbxassetid://90037803065716",
	Glow = "rbxassetid://126223702934642",
	Paint = "rbxassetid://135916046424700",
}

local Tune = table.freeze({
	-- An end that moved further than this in a frame (studs) did not turn there.
	TURNS = 9,
	-- How wide it burns, and how wide its paint is; its layers' widths in paints: the glow, the dark edge, the heart, the rows of pixels.
	WIDE = 6,
	BODY = 4.4,
	GLOW = 3,
	EDGE = 1.12,
	HEART = 0.2,
	-- Its paint in pixels, from where it has opened on: over its plain edge, so what ends it is ragged. Its picture is so many times as long as it is wide.
	PAINT = 1.36,
	PAINT_LONG = 1024 / 192,
	PAINT_SPEED = 74,
	STREAM = 1.3,
	MOTES = 0.6,
	STREAM_SPEED = 120,
	MOTES_SPEED = 190,
	-- It opens over so many studs out of what lets it out; out of a crystal, shorter.
	NECK = 15,
	NECK_ON = 7,
	-- Ribbons on one pair of ends draw in no order: each pair stands this far toward the eye. Laid again once the eye has moved so far.
	EDGE_LIFT = -0.4,
	HIGH_LIFT = 0.9,
	EYE_MOVED = 0.6,
	-- The light runs the whole of its way in this long, and burns from then on: its owner fires it so much before the server's Fire, and no leg burns
	-- before it is seen.
	RUN = 0.2,
	-- Struck, its heart is nearly all of it, and it is this much too wide; gone at these rates.
	FLASH = 0.9,
	FLASH_RATE = 8,
	OVER = 0.6,
	SETTLES = 12,
	THROB = Vector2.new(0.06, 0.035),
	THROB_HZ = Vector2.new(13, 29),
	-- How high the light itself is over the floor where that is not known.
	HIGH = 5,
	-- Its light on the floor, how clear.
	BED_CLEAR = 0.42,
	-- Its way before it: a leg drawn every DRAWN seconds; and the breath at the end, with nothing of it left.
	DRAWN = 0.1,
	BREATH = 0.2,
	-- Let go of over so long: each layer's share goes by its own power of what is left.
	GOES_IN = 0.42,
	-- Written in steps of this.
	STEP = 0.05,
	-- Where it ends it burns: how often its owner is told.
	END_EVERY = 0.05,
	SEEN = 260,
	-- By the lens it would be all there is to see: from so far off its middle it is drawn see-through, the most of it (CLEAR) at so near.
	NEAR = 11,
	NEAREST = 4,
	CLEAR = 0.7,
	CLEAR_STEPS = 6,
	GLOW_CLEAR = 0.8,
	EDGE_CLEAR = 0.06,
	-- A leg that bends keeps to its corner by so much.
	CORNER = 0.85,
})
deepRay.WIDE, deepRay.RUN, deepRay.BREATH = Tune.WIDE, Tune.RUN, Tune.BREATH
-- The hairline at each step of the charge.
local HAIRS = table.freeze({ 0.1, 0.16, 0.25 })
-- Born white, then his violet, dark at its end.
local WHITE, PALE = Color3.fromRGB(252, 246, 255), Color3.fromRGB(226, 196, 255)
local ROSE, HUE = Color3.fromRGB(196, 132, 255), Color3.fromRGB(150, 78, 255)
local PAINT, DEEP, NIGHT = Color3.fromRGB(118, 50, 242), Color3.fromRGB(82, 26, 188), Color3.fromRGB(32, 10, 84)
deepRay.COLORS =
	table.freeze({ Gold = WHITE, Pale = PALE, Rose = ROSE, Hue = HUE, Paint = PAINT, Deep = DEEP, Night = NIGHT })
deepRay.LIGHT = ramp(WHITE, PALE, HUE, DEEP, NIGHT)

type TPair = { A: Attachment, B: Attachment }
-- One of its ribbons: its width in paints, how it goes as it is let go of, and what was last written of it.
type TRibbon = { Beam: Beam, Wide: number, Goes: number, Clear: number, IsRow: boolean, Width: number, IsOn: boolean }
type TLeg = {
	Holder: Part,
	-- The ends of the edge, the paint and glow, the heart, and the rows.
	Low: TPair,
	Mid: TPair,
	High: TPair,
	Rows: TPair,
	Ribbons: { TRibbon },
	Heart: TRibbon,
	Paint: TRibbon,
	Stream: TRibbon,
	Motes: TRibbon,
	Bed: Beam,
	BedEnds: TPair,
	Aim: Beam,
	AimWide: number,
	-- Where it goes: from, to, and the corner it bends round, if it does.
	From: Vector3,
	To: Vector3,
	Corner: Vector3?,
	Length: number,
	Neck: number,
	-- Where of it the floor begins to burn (studs along the floor), and the floor's height at both its ends.
	Bare: number,
	Low0: number,
	Low1: number,
	Asks: number,
	Reach: number,
	Laid: number,
	Eye: Vector3,
	IsTold: boolean,
	Faded: number,
	Tiled: number,
}
type TPhase = "Gone" | "Drawn" | "Fired" | "Cut"
export type TRay = {
	Legs: { TLeg },
	Used: number,
	Points: { Vector3 },
	-- The number of the point each leg ends at.
	Ends: { number },
	Phase: TPhase,
	Since: number,
	Seconds: number,
	Clock: number,
	OnPoint: ((index: number, at: Vector3, way: Vector3) -> ())?,
	OnEnd: ((at: Vector3, way: Vector3) -> ())?,
	EndsAt: number,
	Look: TLook,
	Before: number,
	Of: number,
}
-- Bare: its first legs that burn nobody (no light under them). Around, Inner: nor does any of it so near that point. Before: for one that leaves
-- another at its end, the legs that has. Bends: the numbers of the points it only bends round, on its way from one crystal to the next.
-- Wide: how wide it is drawn, of a ray's own.
export type TLook = {
	Bare: number?,
	Before: number?,
	Around: Vector3?,
	Inner: number?,
	Bends: { number }?,
	Wide: number?,
}

local function newBeam(name: string, parent: Instance, ends: TPair, color: ColorSequence, emission: number): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = ends.A, ends.B
	beam.FaceCamera = true
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.LightEmission = emission
	beam.Color = color
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

local function rowClear(clear: number): NumberSequence
	return numbers({ 0, 1, 0.16, clear, 1, clear })
end

local function buildLeg(): TLeg
	local holder = dinoFx.HiddenPart("DeepRayLeg", Vector3.one * 0.2)
	holder.CFrame = CFrame.identity
	local function pair(): TPair
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = holder, holder
		return { A = a, B = b }
	end
	local low, mid, high, rows = pair(), pair(), pair(), pair()
	local ribbons: { TRibbon } = {}
	local function ribbon(beam: Beam, wide: number, goes: number, clear: number, isRow: boolean): TRibbon
		local made = { Beam = beam, Wide = wide, Goes = goes, Clear = clear, IsRow = isRow, Width = 0, IsOn = false }
		table.insert(ribbons, made)
		return made
	end
	local function layer(
		name: string,
		ends: TPair,
		color: ColorSequence,
		emission: number,
		order: number,
		isSoft: boolean
	): Beam
		local beam = newBeam(name, holder, ends, color, emission)
		rayShape.Dress(beam, isSoft)
		beam.ZOffset = order
		return beam
	end
	if fxBudget.Share() > 0.4 then
		local glow = layer("Glow", mid, ramp(PAINT, HUE), 1, -0.6, true)
		glow.Transparency = NumberSequence.new(Tune.GLOW_CLEAR)
		ribbon(glow, Tune.GLOW, 2.2, Tune.GLOW_CLEAR, false)
	end
	local edge = layer("Edge", low, ColorSequence.new(NIGHT), 0, -0.3, false)
	edge.Transparency = NumberSequence.new(Tune.EDGE_CLEAR)
	ribbon(edge, Tune.EDGE, 1.6, Tune.EDGE_CLEAR, false)
	ribbon(layer("Body", mid, ramp(DEEP, PAINT), 0, 0, false), 1, 1.3, 0, false)
	local core = layer("Heart", high, ramp(PALE, WHITE), 1, 0.5, false)
	core.Brightness = 1.5
	local heart = ribbon(core, Tune.HEART, 0.6, 0, false)
	local painted = newBeam("Paint", holder, rows, ColorSequence.new(WHITE), 0)
	painted.Texture = deepRay.IMAGES.Paint
	painted.TextureMode = Enum.TextureMode.Wrap
	painted.Transparency = rowClear(0)
	painted.ZOffset = 0.3
	local paint = ribbon(painted, Tune.PAINT, 1.4, 0, true)
	local function row(name: string, wide: number, order: number, color: ColorSequence, clear: number): TRibbon
		local beam = newBeam(name, holder, rows, color, 1)
		beam.Texture = creatureFx.SPRITES.BLOCK
		beam.TextureMode = Enum.TextureMode.Wrap
		beam.Transparency = rowClear(clear)
		beam.Brightness = 1.7
		beam.ZOffset = order
		return ribbon(beam, wide, 2, clear, true)
	end
	local stream = row("Stream", Tune.STREAM, 0.7, ramp(PALE, HUE), 0.2)
	local motes = row("Motes", Tune.MOTES, 0.9, ramp(WHITE, PALE), 0.3)
	local bedEnds = pair()
	local bed = newBeam("Bed", holder, bedEnds, ColorSequence.new(HUE), 1)
	bed.FaceCamera = false
	bed.Texture = deepRay.IMAGES.Strip
	bed.TextureMode = Enum.TextureMode.Stretch
	bed.TextureLength = 1
	bed.TextureSpeed = 0
	bed.Transparency = NumberSequence.new(Tune.BED_CLEAR)
	local aim = newBeam("Aim", holder, high, ramp(PALE, WHITE), 1)
	aim.Brightness = 1.5
	aim.ZOffset = 0.5
	holder.Parent = Workspace.Terrain
	return {
		Holder = holder,
		Low = low,
		Mid = mid,
		High = high,
		Rows = rows,
		Ribbons = ribbons,
		Heart = heart,
		Paint = paint,
		Stream = stream,
		Motes = motes,
		Bed = bed,
		BedEnds = bedEnds,
		Aim = aim,
		AimWide = 0,
		From = Vector3.zero,
		To = Vector3.zero,
		Corner = nil,
		Length = 1,
		Neck = 1,
		Bare = 0,
		Low0 = 0,
		Low1 = 0,
		Asks = 0,
		Reach = 0,
		Laid = -1,
		Eye = Vector3.zero,
		IsTold = false,
		Faded = 0,
		Tiled = 0,
	}
end

function deepRay.New(): TRay
	return {
		Legs = {},
		Used = 0,
		Points = {},
		Ends = {},
		Phase = "Gone" :: TPhase,
		Since = 0,
		Seconds = 1,
		Clock = 0,
		OnPoint = nil,
		OnEnd = nil,
		EndsAt = 0,
		Look = {},
		Before = 0,
		Of = 1,
	}
end

-- Where a leg is `share` of its way along it, and which way it goes there.
local function pointOn(leg: TLeg, share: number): (Vector3, Vector3)
	local from, to, corner = leg.From, leg.To, leg.Corner
	if not corner then return from:Lerp(to, share), (to - from).Unit end
	-- The Beam's own curve: its two handles most of the way to the corner.
	local a, b = from:Lerp(corner, Tune.CORNER), to:Lerp(corner, Tune.CORNER)
	local rest = 1 - share
	local at = from * rest ^ 3 + a * (3 * rest * rest * share) + b * (3 * rest * share * share) + to * share ^ 3
	local way = (a - from) * (rest * rest) + (b - a) * (2 * rest * share) + (to - b) * (share * share)
	return at, way.Unit
end

local function floorAt(at: Vector3, isMissing: number): number
	local _, floor = coreGiantGround.At(at + UP, true)
	return if floor then floor.Y else isMissing
end

local function placeLeg(
	leg: TLeg,
	look: TLook,
	from: Vector3,
	to: Vector3,
	corner: Vector3?,
	isFirst: boolean,
	isBare: boolean
)
	if leg.From == from and leg.To == to and leg.Corner == corner then return end
	-- Cleared, or sent somewhere else altogether.
	local isNew = leg.From == Vector3.zero or ((to - leg.To) * FLAT).Magnitude > Tune.TURNS
	leg.From, leg.To, leg.Corner = from, to, corner
	leg.Length = if corner then (corner - from).Magnitude + (to - corner).Magnitude else (to - from).Magnitude
	leg.Neck = math.min(if isFirst then Tune.NECK else Tune.NECK_ON, leg.Length * 0.5)
	leg.Laid = -1
	local flat = (to - from) * FLAT
	local long = flat.Magnitude
	leg.Bare = if isBare then long else 0
	local around = look.Around
	if around and not isBare then
		leg.Bare = math.clamp((look.Inner or 0) - ((from - around) * FLAT).Magnitude, 0, long)
	end
	-- One that turns has its floor looked for at one end a frame, the other the next: each is a ray, and there are legs by the handful.
	leg.Asks += 1
	if isNew or leg.Asks % 2 == 0 then leg.Low1 = floorAt(to - UP, to.Y - Tune.HIGH) end
	if isNew or leg.Asks % 2 == 1 then
		leg.Low0 = floorAt(
			Vector3.new(from.X, leg.Low1, from.Z) + flat * math.clamp((leg.Bare + 2) / math.max(long, 1), 0, 1) + UP,
			leg.Low1
		)
	end
end

local function eyeNow(): Vector3
	return nearView.Eye()
end

-- Both ends of every pair where it is there up to `reach` of its length: only what moved.
local function lay(leg: TLeg, reach: number)
	local eye = eyeNow()
	if reach == leg.Laid and (eye - leg.Eye).Magnitude < Tune.EYE_MOVED then return end
	local isNew = reach ~= leg.Laid
	leg.Laid, leg.Eye, leg.Reach = reach, eye, reach
	local from, begins = leg.From, pointOn(leg, 0)
	local to, comes = pointOn(leg, reach)
	local _, leaves = pointOn(leg, 0)
	local start, along = pointOn(leg, math.min(leg.Neck / 2 / leg.Length, reach))
	local toA, toB = (eye - from).Unit, (eye - to).Unit
	local corner = leg.Corner
	local function put(ends: TPair, lift: number, a: Vector3, way: Vector3)
		if corner then
			-- A Beam leaves its ends along their X.
			ends.A.CFrame = CFrame.lookAlong(a + toA * lift, way) * CFrame.Angles(0, math.pi / 2, 0)
			ends.B.CFrame = CFrame.lookAlong(to + toB * lift, comes) * CFrame.Angles(0, math.pi / 2, 0)
		else
			ends.A.Position, ends.B.Position = a + toA * lift, to + toB * lift
		end
	end
	put(leg.Low, Tune.EDGE_LIFT, begins, leaves)
	put(leg.High, Tune.HIGH_LIFT, begins, leaves)
	put(leg.Rows, Tune.HIGH_LIFT, start, along)
	if not isNew then return end
	put(leg.Mid, 0, begins, leaves)
	-- What of a bend is there is a bend of its own: its handles by its speed at both ends.
	local c0, c1, segments = 0, 0, 1
	if corner then
		segments = 16
		c0 = (corner - from).Magnitude * Tune.CORNER * reach
		local a, b = from:Lerp(corner, Tune.CORNER), leg.To:Lerp(corner, Tune.CORNER)
		local rest = 1 - reach
		c1 = ((a - from) * (rest * rest) + (b - a) * (2 * rest * reach) + (leg.To - b) * (reach * reach)).Magnitude
			* reach
	end
	for _, ribbon in leg.Ribbons do
		local beam = ribbon.Beam
		if beam.Segments ~= segments then beam.Segments = segments end
		if corner then
			beam.CurveSize0, beam.CurveSize1 = if ribbon.IsRow then c0 * 0.6 else c0, c1
		elseif beam.CurveSize0 ~= 0 then
			beam.CurveSize0, beam.CurveSize1 = 0, 0
		end
		if not ribbon.IsRow then rayShape.Fit(beam, math.max(leg.Length * reach, 1), leg.Neck) end
	end
	local aim = leg.Aim
	aim.Segments, aim.CurveSize0, aim.CurveSize1 = segments, c0, c1
	-- Its light on the floor, from where it burns.
	local flat = (to - from) * FLAT
	local long = flat.Magnitude
	if long > leg.Bare + 1 then
		local way = flat.Unit
		local turn = CFrame.fromMatrix(Vector3.zero, way, UP:Cross(way))
		local high = 0.14
		leg.BedEnds.A.CFrame = turn + (from * FLAT + way * leg.Bare + UP * (leg.Low0 + high))
		leg.BedEnds.B.CFrame = turn + (to * FLAT + UP * (leg.Low0 + (leg.Low1 - leg.Low0) * reach + high))
	end
end

local function widen(ribbon: TRibbon, leg: TLeg, width: number)
	width = math.round(width / Tune.STEP) * Tune.STEP
	local isOn = width > 0
	if ribbon.IsOn ~= isOn then
		ribbon.IsOn = isOn
		ribbon.Beam.Enabled = isOn
	end
	if width == ribbon.Width then return end
	ribbon.Width = width
	ribbon.Beam.Width0 = if ribbon.IsRow then width * rayShape.OpenAt(leg.Neck / 2, leg.Neck) else width
	ribbon.Beam.Width1 = width
end

-- Its rows' tiles cut as long as a row is wide: its pixels are square.
local function tile(leg: TLeg, paint: number)
	local cut = math.max(math.round(paint * 2) / 2, 0.5)
	if cut == leg.Tiled then return end
	leg.Tiled = cut
	local long = cut * Tune.PAINT * Tune.PAINT_LONG
	leg.Paint.Beam.TextureLength, leg.Paint.Beam.TextureSpeed = long, Tune.PAINT_SPEED / long
	local stream, motes = cut * Tune.STREAM, cut * Tune.MOTES
	leg.Stream.Beam.TextureLength, leg.Stream.Beam.TextureSpeed = stream, Tune.STREAM_SPEED / stream
	leg.Motes.Beam.TextureLength, leg.Motes.Beam.TextureSpeed = motes, Tune.MOTES_SPEED / motes
end

local function lightFloor(leg: TLeg, width: number)
	local isOn = width > 0.05 and ((leg.To - leg.From) * FLAT).Magnitude * leg.Reach > leg.Bare + 1
	local bed = leg.Bed
	if bed.Enabled ~= isOn then bed.Enabled = isOn end
	-- The strip's picture fades to its sides: what is seen of it is about this much of it.
	local wide = math.round(width * 1.5 / Tune.STEP) * Tune.STEP
	if isOn and math.abs(bed.Width0 - wide) > 1e-3 then
		bed.Width0, bed.Width1 = wide, wide
	end
end

local function hair(leg: TLeg, wide: number)
	wide = math.round(wide / 0.02) * 0.02
	if wide == leg.AimWide then return end
	leg.AimWide = wide
	leg.Aim.Enabled = wide > 0
	leg.Aim.Width0, leg.Aim.Width1 = wide * 0.6, wide
end

local function fade(leg: TLeg, share: number)
	if share == leg.Faded then return end
	leg.Faded = share
	for _, ribbon in leg.Ribbons do
		local clear = ribbon.Clear + (1 - ribbon.Clear) * share
		ribbon.Beam.Transparency = if ribbon.IsRow then rowClear(clear) else NumberSequence.new(clear)
	end
	leg.Bed.Transparency = NumberSequence.new(Tune.BED_CLEAR + (1 - Tune.BED_CLEAR) * share)
end

-- Whoever stands in it sees through it: how near the eye its middle runs.
local function fadeByLens(leg: TLeg)
	local eye, way = eyeNow() - leg.From, leg.To - leg.From
	local along = math.clamp(eye:Dot(way) / math.max(way:Dot(way), 0.01), 0, math.max(leg.Reach, 0))
	local away = (eye - way * along).Magnitude
	local share = math.clamp((Tune.NEAR - away) / (Tune.NEAR - Tune.NEAREST), 0, 1)
	fade(leg, math.round(share * Tune.CLEAR_STEPS) / Tune.CLEAR_STEPS * Tune.CLEAR)
end

local function hideLeg(leg: TLeg)
	fade(leg, 0)
	for _, ribbon in leg.Ribbons do
		widen(ribbon, leg, 0)
	end
	hair(leg, 0)
	lightFloor(leg, 0)
	leg.IsTold = false
end

-- Its points now: his Heart first. The same number of them until it is over.
function deepRay.Move(ray: TRay, points: { Vector3 })
	local look = ray.Look
	local from = 1
	for index = 1, ray.Used do
		local to = ray.Ends[index]
		placeLeg(
			ray.Legs[index],
			look,
			points[from],
			points[to],
			-- One corner at most.
			if to - from > 1 then points[from + 1] else nil,
			index == 1 and ray.Before == 0,
			index <= (look.Bare or 0)
		)
		from = to
	end
	ray.Points = points
end

-- Its way is drawn, to run out in `seconds`: the owner fires it then.
function deepRay.Draw(ray: TRay, points: { Vector3 }, seconds: number, look: TLook?)
	deepRay.Clear(ray)
	if #points < 2 or not creatureFx.IsNear(points[1], Tune.SEEN) then return end
	ray.Look = look or {}
	local bends = ray.Look.Bends
	table.clear(ray.Ends)
	for index = 2, #points do
		if index == #points or not (bends and table.find(bends, index)) then table.insert(ray.Ends, index) end
	end
	ray.Used = #ray.Ends
	for index = 1, ray.Used do
		ray.Legs[index] = ray.Legs[index] or buildLeg()
	end
	ray.Phase, ray.Since, ray.Seconds = "Drawn", 0, seconds
	ray.Before = ray.Look.Before or 0
	ray.Of = ray.Before + ray.Used
	deepRay.Move(ray, points)
end

-- It burns until Cut. `onPoint` is told as the light comes to each point, `onEnd` again and again where it ends.
function deepRay.Fire(
	ray: TRay,
	onPoint: ((index: number, at: Vector3, way: Vector3) -> ())?,
	onEnd: ((at: Vector3, way: Vector3) -> ())?
)
	if ray.Phase ~= "Drawn" then return end
	ray.Phase, ray.Since, ray.EndsAt = "Fired", 0, 0
	ray.OnPoint, ray.OnEnd = onPoint, onEnd
	for index = 1, ray.Used do
		hideLeg(ray.Legs[index])
	end
end

function deepRay.Cut(ray: TRay)
	if ray.Phase ~= "Fired" then return end
	ray.Phase, ray.Since = "Cut", 0
end

function deepRay.IsOn(ray: TRay): boolean
	return ray.Phase ~= "Gone"
end

function deepRay.Clear(ray: TRay)
	for index = 1, ray.Used do
		hideLeg(ray.Legs[index])
		-- Laid again the next time, wherever it is.
		ray.Legs[index].From = Vector3.zero
	end
	ray.Used, ray.Phase = 0, "Gone"
	ray.OnPoint, ray.OnEnd = nil, nil
end

-- The hairline: `step` of the charge it is in, and how long it has been.
local function stepDrawn(ray: TRay)
	local left = ray.Seconds - ray.Since
	local isBreath = left < Tune.BREATH
	local draws = math.max(ray.Seconds - Tune.BREATH, 0.1)
	local step = math.clamp(math.floor(ray.Since / draws * #HAIRS) + 1, 1, #HAIRS)
	-- Each step comes in with a throb of the thread.
	local since = ray.Since - (step - 1) / #HAIRS * draws
	local wide = if isBreath then 0 else HAIRS[step] * (1 + 1.2 * math.exp(-12 * since)) * (ray.Look.Wide or 1)
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		local reach = math.clamp((ray.Since - (ray.Before + index - 1) * Tune.DRAWN) / Tune.DRAWN, 0, 1)
		if reach <= 0 then continue end
		lay(leg, reach)
		hair(leg, wide)
	end
end

local function drawLeg(ray: TRay, leg: TLeg, since: number, goes: number)
	local throb = 1
		+ Tune.THROB.X * math.sin(2 * math.pi * Tune.THROB_HZ.X * ray.Clock)
		+ Tune.THROB.Y * math.sin(2 * math.pi * Tune.THROB_HZ.Y * ray.Clock + 1.7)
	local paint = Tune.BODY * (ray.Look.Wide or 1) * (1 + Tune.OVER * math.exp(-Tune.SETTLES * since)) * throb
	local flash = math.exp(-Tune.FLASH_RATE * since)
	tile(leg, Tune.BODY * (ray.Look.Wide or 1))
	for _, ribbon in leg.Ribbons do
		local wide = ribbon.Wide
		if ribbon == leg.Heart then
			wide += (Tune.FLASH - wide) * flash
		end
		widen(ribbon, leg, paint * wide * (if goes >= 1 then 1 else goes ^ (ribbon.Goes * 1.6)))
	end
	lightFloor(leg, Tune.WIDE * (ray.Look.Wide or 1) * goes)
end

local function stepFired(ray: TRay)
	local part = Tune.RUN / ray.Of
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		local since = ray.Since - (ray.Before + index - 1) * part
		if since < 0 then return end
		lay(leg, math.clamp(since / part, 0.02, 1))
		fadeByLens(leg)
		drawLeg(ray, leg, since, 1)
		if since < part or leg.IsTold then continue end
		leg.IsTold = true
		local at, way = pointOn(leg, 1)
		if ray.OnPoint then ray.OnPoint(ray.Ends[index], at, way) end
	end
	local last = ray.Legs[ray.Used]
	if ray.OnEnd and last.IsTold and ray.Since >= ray.EndsAt then
		ray.EndsAt = ray.Since + Tune.END_EVERY
		local at, way = pointOn(last, 1)
		ray.OnEnd(at, way)
	end
end

-- Let go from the outside in: its glow, its rows, its edge and its paint, and its heart to the last.
local function stepCut(ray: TRay)
	local left = 1 - ray.Since / Tune.GOES_IN
	if left <= 0 then
		deepRay.Clear(ray)
		return
	end
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		lay(leg, 1)
		drawLeg(ray, leg, 1, left)
	end
end

-- Once a frame, `dt` of the enemies' time.
function deepRay.Step(ray: TRay, dt: number)
	if ray.Phase == "Gone" then return end
	if dt <= 0 then
		-- Time stands still, the eye may not.
		if ray.Phase ~= "Fired" then return end
		for index = 1, ray.Used do
			local leg = ray.Legs[index]
			if leg.Laid > 0 then lay(leg, leg.Laid) end
			fadeByLens(leg)
		end
		return
	end
	ray.Since += dt
	ray.Clock += dt
	if ray.Phase == "Drawn" then
		stepDrawn(ray)
	elseif ray.Phase == "Fired" then
		stepFired(ray)
	else
		stepCut(ray)
	end
end

return deepRay
