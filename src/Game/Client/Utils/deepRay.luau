-- The ray the deep giants (the Molten and the Shattered) let out of their Heart: along a way of points, from crystal to crystal. Its way is drawn first (a
-- thread of light run from point to point, with pixels racing down it, faster at each of the charge's steps), then all of it goes dark but a hair for
-- a breath, and it is there: leg after leg, white-gold in violet, a wall of light standing up from the floor on both sides of it, and the light
-- turning in every crystal. When it ends it runs out by its far end. Its points may be moved every frame (a hand that carries a crystal turns it).
--
-- One picture a layer, all of a leg's Beams on carriers of its own, written only when the leg or its look moved. What burns is told by the server's own
-- lines on the floor (TelegraphController), as wide as WIDE.
local Workspace = game:GetService("Workspace")
local coreGiantGround = require(script.Parent.coreGiantGround)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local nearView = require(script.Parent.Parent.Parent.GlobalClient.Utils.nearView)
local rayShape = require(script.Parent.Parent.Parent.GlobalClient.Utils.rayShape)

local deepRay = {}

local UP = Vector3.yAxis
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local SPRITES = creatureFx.SPRITES

-- Assets/effects/core/moltenfx/textures: the ray whole, the pixels racing over it, and what stands along its foot.
deepRay.IMAGES = {
	Body = "rbxassetid://79970222728433",
	Rain = "rbxassetid://86311130848380",
	Wall = "rbxassetid://94393019293838",
	Glow = "rbxassetid://126223702934642",
}

local Tune = table.freeze({
	-- How wide it burns, and how wide each layer is drawn.
	WIDE = 6,
	BODY = 5.2,
	GLOW = 10,
	RAIN = 6,
	HEART = 0.5,
	-- The light runs the whole of its way in this long, and burns from then on: its owner fires it so much before the server's Fire, and no leg burns
	-- before it is seen. This share of a leg's part of it is spent standing in the crystal.
	RUN = 0.2,
	TURN = 0.35,
	-- Out wider by this share, settled at this rate, and how it throbs.
	OVER = 0.55,
	SETTLES = 9,
	THROB = 0.05,
	THROB_HZ = 9,
	-- The wall at its foot: how high, how far out of its middle, up in RISES seconds.
	TALL = 6.4,
	-- How high the light itself is over the floor where that is not known.
	HIGH = 5,
	OUT = 3,
	RISES = 0.14,
	-- Its way before it: a leg drawn every DRAWN seconds; the thread's widths by the charge's step; and the breath it holds at the end.
	DRAWN = 0.12,
	BREATH = 0.2,
	HAIR = 0.09,
	-- Over in THINS seconds a leg and out by its far end.
	THINS = 0.12,
	OUT_IN = 0.06,
	-- Written in steps of this.
	STEP = 0.06,
	-- Pixels thrown up along it: a stud's a second, and a stud's at once as it comes.
	SPARKS = 1.1,
	FIRST = 0.3,
	-- Where it ends it breaks: how often.
	END_EVERY = 0.07,
	SEEN = 260,
	-- By the lens it would be all there is to see: from so far off its middle it is drawn see-through, the most of it (CLEAR) at so near.
	NEAR = 11,
	NEAREST = 4,
	CLEAR = 0.88,
	CLEAR_STEPS = 6,
	-- Its light and the walls at its foot, away from the lens.
	GLOW_CLEAR = 0.68,
	WALL_CLEAR = 0.08,
})
deepRay.WIDE, deepRay.RUN = Tune.WIDE, Tune.RUN
-- The thread's width, how fast its pixels run and how wide they lie, at each step of the charge.
local STEPS = table.freeze({
	table.freeze({ Wide = 0.14, Rain = 1, Speed = 1.6 }),
	table.freeze({ Wide = 0.3, Rain = 2, Speed = 3 }),
	-- The last of it runs back: all the light on its way is drawn into him.
	table.freeze({ Wide = 0.55, Rain = 3.2, Speed = -6 }),
})
local GOLD, PALE = Color3.fromRGB(255, 250, 230), Color3.fromRGB(255, 222, 150)
local ROSE, HUE, DEEP = Color3.fromRGB(242, 170, 255), Color3.fromRGB(160, 78, 255), Color3.fromRGB(98, 34, 206)
deepRay.COLORS = table.freeze({ Gold = GOLD, Pale = PALE, Rose = ROSE, Hue = HUE, Deep = DEEP })
-- The light's own way down in colour: white-gold, then violet. Never red.
deepRay.LIGHT = ramp(GOLD, PALE, ROSE, HUE, DEEP)

type TLayer = { Beam: Beam, Width: number }
type TLeg = {
	-- The carrier lies level under the leg's middle, looking along it.
	Part: BasePart,
	A: Attachment,
	B: Attachment,
	Body: TLayer,
	Glow: TLayer?,
	-- What of it lies on the floor, as wide as it burns.
	Bed: Beam,
	Rain: TLayer,
	Heart: TLayer,
	Walls: { { Beam: Beam, A: Attachment, B: Attachment, Side: number } },
	Tall: number,
	Sparks: ParticleEmitter,
	From: Vector3,
	To: Vector3,
	Length: number,
	-- How much higher the floor is at its end than at its beginning.
	Rise: number,
	-- What of it is there (shares of its length), as last written.
	Begin: number,
	Reach: number,
	IsOut: boolean,
	Step: number,
	-- How see-through it was last drawn for being by the lens.
	Faded: number,
}
type TPhase = "Gone" | "Drawn" | "Fired" | "Cut"
export type TRay = {
	Legs: { TLeg },
	Used: number,
	Points: { Vector3 },
	Phase: TPhase,
	Since: number,
	Seconds: number,
	-- The point the light has come to (its number, where, which way it came), and the end of the last leg while it burns.
	OnPoint: ((index: number, at: Vector3, way: Vector3) -> ())?,
	OnEnd: ((at: Vector3, way: Vector3) -> ())?,
	EndsAt: number,
	-- Its first legs that burn nobody (over their heads): no wall at their foot.
	Bare: number,
	-- One that leaves another at its end: how many legs that has before it, and how many they are together.
	Before: number,
	Of: number,
}
export type TLook = { Bare: number?, Before: number? }

local function newBeam(name: string, texture: string, a: Attachment, b: Attachment, isFlat: boolean?): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = a, b
	beam.FaceCamera = not isFlat
	beam.Segments = 1
	beam.LightInfluence = 0
	beam.Texture = texture
	beam.TextureMode = Enum.TextureMode.Static
	beam.Transparency = NumberSequence.new(0)
	beam.Enabled = false
	return beam
end

local function layer(beam: Beam): TLayer
	return { Beam = beam, Width = -1 }
end

local function widen(it: TLayer, width: number)
	width = math.round(width / Tune.STEP) * Tune.STEP
	if width == it.Width then return end
	it.Width = width
	it.Beam.Width0, it.Beam.Width1 = width, width
end

local function buildLeg(): TLeg
	local part = dinoFx.HiddenPart("DeepRayLeg", Vector3.new(Tune.WIDE, 0.6, 1))
	local function spot(): Attachment
		local at = Instance.new("Attachment")
		at.Parent = part
		return at
	end
	local a, b = spot(), spot()
	local images = deepRay.IMAGES
	local body = newBeam("Body", images.Body, a, b)
	body.TextureLength = 18
	body.TextureSpeed = 7
	body.LightEmission = 0
	body.Brightness = 0.85
	body.ZOffset = 0.3
	local rain = newBeam("Rain", images.Rain, a, b)
	rain.TextureLength = 20
	rain.LightEmission = 0.1
	rain.Brightness = 1
	rain.ZOffset = 0.9
	local heart = newBeam("Heart", "", a, b)
	rayShape.Dress(heart, false)
	heart.TextureMode = Enum.TextureMode.Stretch
	heart.LightEmission = 1
	heart.Brightness = 1.2
	heart.ZOffset = 1.2
	heart.Color = ColorSequence.new(GOLD)
	local low, far = spot(), spot()
	local bed = newBeam("Bed", images.Body, low, far, true)
	bed.TextureLength = 21
	bed.TextureSpeed = 4
	bed.Brightness = 0.9
	bed.Width0, bed.Width1 = Tune.WIDE, Tune.WIDE
	bed.Parent = part
	local glow: Beam? = nil
	if fxBudget.Share() > 0.4 then
		glow = newBeam("Glow", images.Glow, a, b)
		glow.TextureLength = 8
		glow.LightEmission = 1
		glow.Color = ColorSequence.new(HUE)
		glow.Transparency = NumberSequence.new(Tune.GLOW_CLEAR)
		glow.ZOffset = -0.6
		glow.Parent = part
	end
	local walls = {}
	for side = -1, 1, 2 do
		local from, to = spot(), spot()
		local wall = newBeam("Wall", images.Wall, from, to, true)
		wall.TextureLength = 21
		wall.TextureSpeed = 1.9 + 0.5 * side
		wall.LightEmission = 0
		wall.Brightness = 1.1
		wall.Transparency = NumberSequence.new(Tune.WALL_CLEAR)
		wall.Parent = part
		table.insert(walls, { Beam = wall, A = from, B = to, Side = side })
	end
	-- Voxels thrown off the floor along the whole of it, and off its light.
	local sparks = creatureFx.NewEmitter("Sparks", SPRITES.BLOCK, part)
	sparks.Shape = Enum.ParticleEmitterShape.Box
	sparks.ShapeStyle = Enum.ParticleEmitterShapeStyle.Volume
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(26, 26)
	sparks.Lifetime = NumberRange.new(0.45, 0.85)
	sparks.Speed = NumberRange.new(16, 40)
	sparks.Acceleration = Vector3.new(0, -46, 0)
	sparks.Size = numbers({ 0, 0.7, 0.2, 1.5, 0.75, 1, 1, 0 })
	sparks.Color = deepRay.LIGHT
	sparks.LightEmission = 0.4
	sparks.Brightness = 1.5
	sparks.Enabled = false
	body.Parent, rain.Parent, heart.Parent = part, part, part
	part.Parent = Workspace.Terrain
	return {
		Part = part,
		A = a,
		B = b,
		Body = layer(body),
		Glow = if glow then layer(glow) else nil,
		Bed = bed,
		Rain = layer(rain),
		Heart = layer(heart),
		Walls = walls,
		Tall = -1,
		Sparks = sparks,
		From = Vector3.zero,
		To = Vector3.zero,
		Length = 1,
		Rise = 0,
		Begin = 0,
		Reach = 0,
		IsOut = false,
		Step = 0,
		Faded = 0,
	}
end

function deepRay.New(): TRay
	return {
		Legs = {},
		Used = 0,
		Points = {},
		Phase = "Gone" :: TPhase,
		Since = 0,
		Seconds = 1,
		OnPoint = nil,
		OnEnd = nil,
		EndsAt = 0,
		Bare = 0,
		Before = 0,
		Of = 1,
	}
end

-- The carrier along `from` to `to`, level at the floor's height.
local function layLeg(leg: TLeg, from: Vector3, to: Vector3)
	if leg.From == from and leg.To == to then return end
	leg.From, leg.To = from, to
	local flat = (to - from) * Vector3.new(1, 0, 1)
	local long = math.max(flat.Magnitude, 0.1)
	local middle = from:Lerp(to, 0.5)
	local _, near = coreGiantGround.At(Vector3.new(from.X, to.Y, from.Z):Lerp(to, 0.15), true)
	local _, far = coreGiantGround.At(to - UP, true)
	-- Its foot goes from the one floor to the other: a leg may end up on a ledge.
	local high = if far then far.Y else to.Y - Tune.HIGH
	local low = if near then near.Y else high
	leg.Rise = high - low
	leg.Length = long
	leg.Part.Size = Vector3.new(Tune.WIDE, 0.6, long)
	leg.Part.CFrame = CFrame.lookAlong(Vector3.new(middle.X, (low + high) / 2 + 0.3, middle.Z), flat.Unit)
	leg.Reach, leg.Begin, leg.Tall = -1, -1, -1
end

-- What of it is there, from `begin` to `reach` of its length.
local function reachLeg(leg: TLeg, begin: number, reach: number)
	if begin == leg.Begin and reach == leg.Reach then return end
	leg.Begin, leg.Reach = begin, reach
	local frame = leg.Part.CFrame
	leg.A.CFrame = frame:ToObjectSpace(CFrame.new(leg.From:Lerp(leg.To, begin)))
	leg.B.CFrame = frame:ToObjectSpace(CFrame.new(leg.From:Lerp(leg.To, reach)))
end

-- Its walls `tall` studs up, over what of it is there: a Beam that does not face the eye is as wide as its Attachment's Y.
local function raise(leg: TLeg, tall: number)
	leg.Tall = tall
	local isUp = tall > 0.1
	local first, last = leg.Rise * (leg.Begin - 0.5), leg.Rise * (leg.Reach - 0.5)
	local bed = leg.Bed
	if bed.Enabled ~= isUp then bed.Enabled = isUp end
	if isUp and bed.Attachment0 and bed.Attachment1 then
		local turn = CFrame.fromMatrix(Vector3.zero, -Vector3.zAxis, Vector3.xAxis)
		bed.Attachment0.CFrame = CFrame.new(0, first - 0.1, leg.Length * (0.5 - leg.Begin)) * turn
		bed.Attachment1.CFrame = CFrame.new(0, last - 0.1, leg.Length * (0.5 - leg.Reach)) * turn
	end
	for _, wall in leg.Walls do
		if wall.Beam.Enabled ~= isUp then wall.Beam.Enabled = isUp end
		if not isUp then continue end
		local x, y = wall.Side * Tune.OUT, tall / 2 - 0.3
		-- Its picture's foot on the floor.
		local turn = CFrame.fromMatrix(Vector3.zero, -Vector3.zAxis, -UP)
		wall.A.CFrame = CFrame.new(x, y + first, leg.Length * (0.5 - leg.Begin)) * turn
		wall.B.CFrame = CFrame.new(x, y + last, leg.Length * (0.5 - leg.Reach)) * turn
		wall.Beam.Width0, wall.Beam.Width1 = tall, tall
	end
end

local function show(it: TLayer?, isOn: boolean)
	if it and it.Beam.Enabled ~= isOn then it.Beam.Enabled = isOn end
end

local function fade(leg: TLeg, share: number)
	if share == leg.Faded then return end
	leg.Faded = share
	local function clear(of: number): NumberSequence
		return NumberSequence.new(of + (1 - of) * share)
	end
	leg.Body.Beam.Transparency, leg.Rain.Beam.Transparency, leg.Heart.Beam.Transparency = clear(0), clear(0), clear(0)
	leg.Bed.Transparency = clear(0)
	if leg.Glow then leg.Glow.Beam.Transparency = clear(Tune.GLOW_CLEAR) end
	for _, wall in leg.Walls do
		wall.Beam.Transparency = clear(Tune.WALL_CLEAR)
	end
end

-- Whoever stands in it sees through it: how near the eye its middle runs.
local function fadeByLens(leg: TLeg)
	local eye, way = nearView.Eye() - leg.From, leg.To - leg.From
	local along = math.clamp(eye:Dot(way) / math.max(way:Dot(way), 0.01), 0, leg.Reach)
	local away = (eye - way * along).Magnitude
	local share = math.clamp((Tune.NEAR - away) / (Tune.NEAR - Tune.NEAREST), 0, 1)
	fade(leg, math.round(share * Tune.CLEAR_STEPS) / Tune.CLEAR_STEPS * Tune.CLEAR)
end

local function hideLeg(leg: TLeg)
	fade(leg, 0)
	show(leg.Body, false)
	show(leg.Glow, false)
	show(leg.Rain, false)
	show(leg.Heart, false)
	raise(leg, 0)
	leg.Sparks.Enabled = false
	leg.IsOut, leg.Step = false, 0
end

-- Its points now: his Heart first. The same number of them until it is over.
function deepRay.Move(ray: TRay, points: { Vector3 })
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		layLeg(leg, points[index], points[index + 1])
	end
	ray.Points = points
end

-- Its way is drawn, to run out in `seconds`: the owner fires it then. Look: Bare, its first legs that burn nobody; Before, for one that
-- leaves another at its end, the legs that has.
function deepRay.Draw(ray: TRay, points: { Vector3 }, seconds: number, look: TLook?)
	deepRay.Clear(ray)
	if #points < 2 or not creatureFx.IsNear(points[1], Tune.SEEN) then return end
	ray.Used = #points - 1
	for index = 1, ray.Used do
		ray.Legs[index] = ray.Legs[index] or buildLeg()
	end
	ray.Phase, ray.Since, ray.Seconds = "Drawn", 0, seconds
	ray.Bare, ray.Before = if look and look.Bare then look.Bare else 0, if look and look.Before then look.Before else 0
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

-- When the light comes to the end of leg `index`, seconds after Fire.
function deepRay.ReachesAt(ray: TRay, index: number): number
	return (ray.Before + index - Tune.TURN) * Tune.RUN / ray.Of
end

function deepRay.Cut(ray: TRay)
	if ray.Phase ~= "Fired" then return end
	ray.Phase, ray.Since = "Cut", 0
	for index = 1, ray.Used do
		ray.Legs[index].Sparks.Enabled = false
	end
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

local function stepDrawn(ray: TRay)
	local left = ray.Seconds - ray.Since
	local isBreath = left < Tune.BREATH
	local step = math.clamp(math.floor(ray.Since / math.max(ray.Seconds - Tune.BREATH, 0.1) * #STEPS) + 1, 1, #STEPS)
	local look = STEPS[step]
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		local reach = math.clamp((ray.Since - (ray.Before + index - 1) * Tune.DRAWN) / Tune.DRAWN, 0, 1)
		if reach <= 0 then continue end
		reachLeg(leg, 0, reach)
		show(leg.Heart, true)
		show(leg.Rain, not isBreath)
		if isBreath then
			widen(leg.Heart, Tune.HAIR)
			continue
		end
		-- Each step comes in with a throb of the thread.
		local since = ray.Since - (step - 1) / #STEPS * (ray.Seconds - Tune.BREATH)
		widen(leg.Heart, look.Wide * (1 + 1.6 * math.exp(-12 * since)))
		if leg.Step == step then continue end
		leg.Step = step
		widen(leg.Rain, look.Rain)
		leg.Rain.Beam.TextureSpeed = look.Speed
	end
end

local function stepFired(ray: TRay)
	local throb = 1 + Tune.THROB * math.sin(ray.Since * Tune.THROB_HZ * 2 * math.pi)
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		local part = Tune.RUN / ray.Of
		local since = ray.Since - (ray.Before + index - 1) * part
		if since < 0 then return end
		local reach = math.min(since / (part * (1 - Tune.TURN)), 1)
		reachLeg(leg, 0, reach)
		local wide = (1 + Tune.OVER * math.exp(-Tune.SETTLES * since)) * throb
		widen(leg.Body, Tune.BODY * wide)
		widen(leg.Heart, Tune.HEART * wide)
		widen(leg.Rain, Tune.RAIN * wide)
		if leg.Glow then widen(leg.Glow, Tune.GLOW * wide) end
		if not leg.IsOut then
			leg.IsOut = true
			show(leg.Body, true)
			show(leg.Glow, true)
			show(leg.Heart, true)
			show(leg.Rain, true)
			leg.Rain.Beam.TextureSpeed = 7.5
			leg.Sparks.Rate = Tune.SPARKS * leg.Length * fxBudget.Share()
			leg.Sparks.Enabled = index > ray.Bare
			if index > ray.Bare then fxBudget.Emit(leg.Sparks, math.round(Tune.FIRST * leg.Length), leg.To) end
		end
		local up = math.min(since / Tune.RISES, 1)
		-- Up past its height and back.
		local tall = math.round(Tune.TALL * (up + 0.45 * math.sin(math.pi * up)) * 4) / 4
		if tall ~= leg.Tall and index > ray.Bare then raise(leg, tall) end
		local arrives = deepRay.ReachesAt(ray, index)
		if ray.Since >= arrives and ray.Since - arrives < 1 and leg.Step >= 0 then
			leg.Step = -1
			if ray.OnPoint then ray.OnPoint(index + 1, leg.To, (leg.To - leg.From).Unit) end
		end
	end
	local last = ray.Legs[ray.Used]
	if ray.OnEnd and last.Step == -1 and ray.Since >= ray.EndsAt then
		ray.EndsAt = ray.Since + Tune.END_EVERY
		ray.OnEnd(last.To, (last.To - last.From).Unit)
	end
end

local function stepCut(ray: TRay)
	-- All of it thins at once, its light first; then it runs out by its far end.
	local thin = math.clamp(1 - ray.Since / Tune.THINS, 0, 1)
	for index = 1, ray.Used do
		local leg = ray.Legs[index]
		show(leg.Glow, false)
		show(leg.Rain, thin > 0.5)
		widen(leg.Body, Tune.BODY * thin * 0.8)
		show(leg.Body, thin > 0)
		widen(leg.Heart, Tune.HEART * (0.35 + 0.65 * thin))
		local tall = math.round(Tune.TALL * thin * 4) / 4
		if tall ~= leg.Tall and index > ray.Bare then raise(leg, tall) end
		local begin = math.clamp((ray.Since - Tune.THINS - (ray.Before + index - 1) * Tune.OUT_IN) / Tune.OUT_IN, 0, 1)
		reachLeg(leg, begin, 1)
		show(leg.Heart, begin < 1)
	end
	if ray.Since > Tune.THINS + ray.Of * Tune.OUT_IN then deepRay.Clear(ray) end
end

-- Once a frame, `dt` of the enemies' time.
function deepRay.Step(ray: TRay, dt: number)
	if ray.Phase == "Gone" then return end
	if ray.Phase == "Fired" then
		for index = 1, ray.Used do
			fadeByLens(ray.Legs[index])
		end
	end
	if dt <= 0 then return end
	ray.Since += dt
	if ray.Phase == "Drawn" then
		stepDrawn(ray)
	elseif ray.Phase == "Fired" then
		stepFired(ray)
	else
		stepCut(ray)
	end
end

return deepRay
