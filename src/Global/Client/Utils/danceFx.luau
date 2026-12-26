-- What AURA, HUSS, FLOSS and COPY ME throw (EmotesController/Show), each from where its own dance is (Bodies/Dances says
-- when). The house look (VFX.md 30, 39, 68, 105): square rings, studded cubes, solid stud blocks, ramps that end dark, and
-- the 67's inked words. Told where a dancer is each frame, it plays what has gone by since the last one.
-- AURA: what lies round it is pulled in, then torn up with it and hangs there; a pulse at a time, +1000.
-- HUSS: a breath, its word and a ring off every fist, the air of what it gets out of the way of, and the last in a leap.
-- FLOSS: a studded equalizer behind it that sloshes with the arms, higher every round.
-- COPY ME: the little Decoy itself, thrown, hopping from pose to pose; everybody's own burst as they land in it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local Dances = require(script.Parent.Parent.Controllers.EmotesController.Bodies.Dances)
local dapKit = require(script.Parent.dapKit)
local emoteLayers = require(script.Parent.emoteLayers)
local fxBudget = require(script.Parent.fxBudget)
local motorParts = require(script.Parent.motorParts)
local scaledEmitters = require(script.Parent.scaledEmitters)
local voxels = require(script.Parent.voxels)
local decoyPose = require(ReplicatedStorage.GlobalShared.Utils.decoyPose)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local danceFx = {}

local rgb = Color3.fromRGB
local WHITE, BLACK = Color3.new(1, 1, 1), Color3.new()
local UP = Vector3.yAxis
local BLOCK = voxels.BLOCK
local SOFT = "rbxassetid://131076345923453"
local FRAME = "rbxassetid://95964908646384"
local FAT_FRAME = "rbxassetid://75984748419851"
local ALONG = Enum.ParticleOrientation.VelocityParallel
local numbers = dapKit.Numbers
local random = Random.new()

-- Its words. Changed by the films alone, to the pictures on the disk (Assets/effects/dance/words).
danceFx.Art = {
	Huss = "rbxassetid://79785565226924",
	Aura = "rbxassetid://133036246658719",
	AuraBig = "rbxassetid://140617235798962",
}

type THue = emoteLayers.THue
type TMake = emoteLayers.TMake
local hue, cubes, heart, dust = emoteLayers.Hue, emoteLayers.Cubes, emoteLayers.Heart, emoteLayers.Dust
local GOLD, PINK, BLUE, VIOLET =
	hue(rgb(255, 193, 59)), hue(rgb(255, 84, 160)), hue(rgb(56, 184, 250)), hue(rgb(140, 92, 255))
local AIR = hue(rgb(214, 240, 255))
local MINT, ORANGE = hue(rgb(72, 224, 150)), hue(rgb(255, 128, 48))
local LAMPS = table.freeze({ PINK, ORANGE, GOLD, MINT, BLUE, VIOLET })

local Tune = table.freeze({
	LYING = 0.06,
	STALE = 0.5,
	-- The equalizer: this far behind the feet, a bar this wide, so many of them, each this long under its cap.
	BARS = 7,
	BAR = Vector3.new(1.7, 9, 1.7),
	BAR_GAP = 0.18,
	BAR_BACK = 4.6,
	-- How much of its height each bar has, from the middle out: low behind the dancer, or it hides them from their own
	-- player's camera, which is behind it.
	BAR_SHARES = table.freeze({ 0.3, 0.56, 0.92, 1.15 }),
	CAP = 0.55,
	-- Its heights in the first round and the last, what a cap falls at, and how stiff a bar is.
	LOW = 1.5,
	HIGH = 5.6,
	CAP_FALL = 13,
	BAR_HERTZ = 3.4,
	BAR_DAMPING = 0.42,
	-- The aura's chunks: how many, how far out and high they hang, how they are thrown up there.
	CHUNKS = 12,
	OUT = NumberRange.new(3.7, 5.4),
	UP = NumberRange.new(0.6, 4.4),
	CHUNK_HERTZ = 0.8,
	CHUNK_DAMPING = 0.42,
	TURN = 0.55,
	GRAVITY = 90,
	-- The doll: how big beside an avatar, how far off it lands, how high the throw goes and its hops.
	DOLL = 0.78,
	THROWN = 7.4,
	ASIDE = 2.8,
	ARC = 7,
	HOP = 0.42,
	LEAP = 6.5,
	DOLL_STEPS = 24,
	-- HUSS: how high over the feet what it gets out of the way of goes by.
	PAST_HIGH = 4.9,
	PAST_SECONDS = 0.2,
	-- HUSS: punches nearer to each other than this are the flurry's, and have a shorter breath.
	FLURRY = 0.15,
	-- Farther than this from the lens a dance throws nothing (its body still moves).
	FAR = 150,
	-- So many equalizers at once on this client.
	WALLS = 4,
})

type TDancer = emoteLayers.TDancer
type TPlay = emoteLayers.TPlay
-- Kept by the caller, one a dancer: where in it the last frame was and its limbs were, the rounds it has done, what it
-- stands in the world, and where that is (the doll's throw, the aura's feet).
export type TDance = {
	Was: number?,
	Limbs: { [string]: Vector3 }?,
	Rounds: number?,
	Bars: TWall?,
	Chunks: TField?,
	Air: TAir?,
	Doll: TDoll?,
	At: Vector3?,
}

-- ============================== Layers ==============================

-- Dull, both: on bright sand a glowing ring is a slab of light.
local function ring(make: TMake, name: string, texture: string, points: { number }, seconds: number)
	return emoteLayers.Ring(make, name, texture, points, seconds, 0.12, 1.15)
end
local function word(make: TMake, name: string, texture: string, size: number, seconds: number)
	local one = dapKit.Drawn(
		make,
		name,
		texture,
		{ 0, 0.25 * size, 0.09, 1.28 * size, 0.18, 0.94 * size, 0.26, size, 0.8, size, 1, 0 },
		seconds,
		1.4
	)
	one.Rotation, one.RotSpeed = NumberRange.new(-8, 8), NumberRange.new(-10, 10)
	return one
end

-- (A pool has as many copies as one frame can ask of it: what is in the air does not mind its copy being moved on.)
-- Off a hand or a foot.
local hitPool = dapKit.NewPool(10, function(make)
	heart(make, 1.35)
	cubes(make, "Flecks", {
		Size = 0.85,
		Life = NumberRange.new(0.35, 0.65),
		Speed = NumberRange.new(14, 30),
		Spread = 34,
		Drag = 4.5,
		Lift = -8,
	})
	dust(make, "Dust", 1, NumberRange.new(4, 9), 80, NumberRange.new(0.35, 0.55))
end)
-- A blow on the floor, as big as it is thrown (Slam's two rings, the pool of light, cubes off the edge, dust thrown flat).
local slamPool = dapKit.NewPool(3, function(make)
	local wash = dapKit.Flat(make, "Wash", SOFT, { 0, 9, 1, 13 }, 0.4, 0.1)
	wash.Transparency = numbers({ 0, 0.3, 0.3, 0.55, 1, 1 })
	ring(make, "Fat", FAT_FRAME, { 0, 2.5, 0.25, 7.4, 1, 9 }, 0.3)
	ring(make, "Thin", FRAME, { 0, 1, 0.12, 1, 0.35, 10.5, 1, 14 }, 0.5)
	cubes(make, "Out", {
		Size = 1.15,
		Life = NumberRange.new(0.5, 0.9),
		Speed = NumberRange.new(20, 44),
		Spread = 62,
		Drag = 4.6,
		Lift = 4,
	})
	local deep = cubes(
		make,
		"Deep",
		{ Size = 1, Life = NumberRange.new(0.5, 1), Speed = NumberRange.new(16, 38), Spread = 66, Drag = 4.6, Lift = 2 }
	)
	deep.LightEmission = 0
end)
-- Dust along the floor: eight ways out, each its own copy.
local dustPool = dapKit.NewPool(16, function(make)
	dust(make, "Flat", 1.7, NumberRange.new(16, 28), 12, NumberRange.new(0.5, 0.8))
end)
local floorPool = dapKit.NewPool(6, function(make)
	local wash = dapKit.Flat(make, "Wash", SOFT, { 0, 6.5, 1, 9 }, 0.42, 0.1)
	wash.Transparency = numbers({ 0, 0.4, 0.3, 0.6, 1, 1 })
	ring(make, "Frame", FRAME, { 0, 1.8, 0.25, 6.4, 1, 8.2 }, 0.42)
	cubes(make, "Rise", {
		Size = 0.8,
		Life = NumberRange.new(0.6, 0.95),
		Speed = NumberRange.new(5, 9),
		Spread = 70,
		Drag = 3,
		Lift = 20,
	})
end)
local climbPool = dapKit.NewPool(5, function(make)
	local climb = ring(make, "Climb", FAT_FRAME, { 0, 5.2, 0.5, 4.3, 1, 2.2 }, 0.36)
	climb.Speed, climb.Drag = NumberRange.new(21), 3.6
	climb.Brightness = 1.35
end)
local crownPool = dapKit.NewPool(3, function(make)
	heart(make, 1.1)
	ring(make, "Halo", FAT_FRAME, { 0, 1.2, 0.25, 3.9, 1, 4.8 }, 0.34)
	cubes(make, "Spout", {
		Size = 1,
		Life = NumberRange.new(0.55, 0.9),
		Speed = NumberRange.new(16, 30),
		Spread = 16,
		Drag = 4.5,
		Lift = 1,
	})
	cubes(make, "Sparks", {
		Size = 0.95,
		Life = NumberRange.new(0.45, 0.8),
		Speed = NumberRange.new(12, 27),
		Spread = 180,
		Drag = 4.5,
		Lift = 4,
	})
end)

local function hit(at: Vector3, way: Vector3, color: THue, count: number, isHot: boolean)
	local copy = dapKit.Take(hitPool, at, way)
	copy.Layers.Flecks.Color, copy.Layers.Core.Color = color.Paint, color.Light
	dapKit.Throw(copy, { Flecks = count, Core = if isHot then 1 else 0 }, at)
end
local function dustAt(at: Vector3, count: number, floor: Color3)
	local copy = dapKit.Take(hitPool, at)
	copy.Layers.Dust.Color = dapKit.Dust(floor)
	dapKit.Throw(copy, { Dust = count }, at)
end
local function trail(dance: TDance, limb: string, at: Vector3, color: THue, dt: number)
	local limbs = dance.Limbs or {}
	dance.Limbs = limbs
	emoteLayers.Trail(limbs, limb, at, color, dt)
end
local function climb(feet: Vector3, color: THue)
	local copy = dapKit.Take(climbPool, feet + UP * 0.2)
	copy.Layers.Climb.Color = color.Ring
	fxBudget.Emit(copy.Layers.Climb, 1, feet)
end
local function lit(feet: Vector3, color: THue, risen: number)
	local at = feet + UP * Tune.LYING
	local layers = dapKit.Take(floorPool, at).Layers
	layers.Wash.Color, layers.Frame.Color, layers.Rise.Color = color.Wash, color.Ring, color.Paint
	fxBudget.Emit(layers.Wash, 1, at)
	fxBudget.Emit(layers.Frame, 1, at)
	if risen > 0 then fxBudget.Emit(layers.Rise, risen, at) end
end
-- A whole blow on the floor at `feet`, `share` of the most of it.
local function slam(feet: Vector3, color: THue, floor: Color3, share: number)
	local at = feet + UP * Tune.LYING
	local layers = dapKit.Take(slamPool, at).Layers
	layers.Wash.Color = color.Wash
	layers.Fat.Color, layers.Thin.Color, layers.Out.Color = color.Ring, color.Ring, color.Paint
	layers.Deep.Color = color.Deep
	for name, count in
		{
			Wash = 1,
			Fat = if share >= 0.8 then 1 else 0,
			Thin = 1,
			Out = math.round(16 * share),
			Deep = math.round(8 * share),
		}
	do
		if count > 0 then fxBudget.Emit(layers[name], count, at) end
	end
	for k = 1, 8 do
		local turn = (k + random:NextNumber(-0.3, 0.3)) / 8 * 2 * math.pi
		local way = Vector3.new(math.cos(turn), 0.1, math.sin(turn))
		local copy = dapKit.Take(dustPool, at + way * 1.4 + UP * 0.5, way)
		copy.Layers.Flat.Color = dapKit.Dust(floor)
		fxBudget.Emit(copy.Layers.Flat, math.max(math.round(3 * share), 1), at)
	end
end
local function crown(at: Vector3, color: THue, second: THue, count: number)
	local layers = dapKit.Take(crownPool, at).Layers
	layers.Halo.Color, layers.Core.Color = color.Ring, color.Light
	layers.Spout.Color, layers.Sparks.Color = second.Paint, color.Paint
	fxBudget.Emit(layers.Core, 1, at)
	fxBudget.Emit(layers.Halo, 1, at)
	fxBudget.Emit(layers.Spout, count // 2, at)
	fxBudget.Emit(layers.Sparks, count, at)
end

local function floorOf(at: Vector3): Color3
	local result = sightCast(at + UP * 2, UP * -8, dapKit.FloorParams())
	return if result then result.Instance.Color else rgb(200, 190, 170)
end

-- A blow on the air, square to the lens it is thrown at.
local blowPool = dapKit.NewPool(4, function(make)
	heart(make, 1.2)
	local ringed = dapKit.Drawn(make, "Ring", FAT_FRAME, { 0, 0.8, 0.35, 2.3, 1, 2.9 }, 0.15, 0.6)
	ringed.Transparency = numbers({ 0, 0, 0.4, 0.35, 1, 1 })
	ringed.LightEmission, ringed.Brightness = 0.3, 1.3
	cubes(make, "Flecks", {
		Size = 0.75,
		Life = NumberRange.new(0.25, 0.5),
		Speed = NumberRange.new(12, 26),
		Spread = 46,
		Drag = 4.5,
		Lift = -6,
	})
end)

-- A blow on the air, thrown along `way`.
local function blow(at: Vector3, way: Vector3, color: THue, count: number)
	local copy = dapKit.Take(blowPool, at, way)
	copy.Layers.Core.Color, copy.Layers.Ring.Color, copy.Layers.Flecks.Color = color.Light, color.Ring, color.Paint
	dapKit.Throw(copy, { Core = 1, Ring = 1, Flecks = count }, at)
end

-- Whether `mark` has gone by between `was` and `now`.
local function passed(was: number, now: number, mark: number): boolean
	return was < mark and now >= mark
end

local function studBlock(size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Size = "Block", size
	part.Material = Enum.Material.SmoothPlastic
	part.TopSurface, part.BottomSurface = Enum.SurfaceType.Studs, Enum.SurfaceType.Inlet
	part.CanCollide, part.CanQuery, part.CanTouch, part.Massless = false, false, false, true
	return part
end

-- ============================== Floss: the equalizer ==============================

local barTemplate, capTemplate = studBlock(Tune.BAR), studBlock(Vector3.new(Tune.BAR.X, Tune.CAP, Tune.BAR.Z))
barTemplate.CastShadow = false
capTemplate.CastShadow = false
-- (A bar is a post and its cap.)
local barParts = motorParts.NewPool("FlossBars", Tune.WALLS * Tune.BARS * 2)

type TBar = {
	Post: motorParts.TMover?,
	Cap: motorParts.TMover?,
	X: number,
	Share: number,
	Height: number,
	Speed: number,
	Goal: number,
	Top: number,
	Fall: number,
}
type TWall = { At: CFrame, Bars: { TBar }, Age: number, Left: number? }
local walls: { [TWall]: true } = {}

local function newWall(dancer: TDancer): TWall
	local back = dancer.Feet - dancer.Look * Tune.BAR_BACK
	local wall: TWall = { At = CFrame.lookAt(back, dancer.Feet), Bars = {}, Age = 0 }
	for index = 1, Tune.BARS do
		local post, cap = motorParts.Take(barParts, barTemplate), motorParts.Take(barParts, capTemplate)
		local color = LAMPS[(index - 1) % #LAMPS + 1]
		if post then post.Part.Color = color.Main end
		if cap then cap.Part.Color = color.Main:Lerp(WHITE, 0.55) end
		wall.Bars[index] = {
			Post = post,
			Cap = cap,
			X = (index - (Tune.BARS + 1) / 2) * (Tune.BAR.X + Tune.BAR_GAP),
			Share = Tune.BAR_SHARES[math.abs(index - (Tune.BARS + 1) / 2) + 1],
			Height = -0.2,
			Speed = 0,
			Goal = -0.2,
			Top = 0,
			Fall = 0,
		}
	end
	walls[wall] = true
	return wall
end

local function stepWall(wall: TWall, dt: number)
	wall.Age += dt
	local gone = wall.Left
	if gone then
		wall.Left = gone - dt
		if gone <= 0 then
			walls[wall] = nil
			for _, bar in wall.Bars do
				if bar.Post then motorParts.Release(barParts, bar.Post) end
				if bar.Cap then motorParts.Release(barParts, bar.Cap) end
			end
			return
		end
	end
	local w = 2 * math.pi * Tune.BAR_HERTZ
	local steps = math.max(math.ceil(dt * 120), 1)
	local h = dt / steps
	for index, bar in wall.Bars do
		-- Up one after another from the middle out, and down the same way.
		local far = math.abs(index - (Tune.BARS + 1) / 2)
		local goal = if gone then -Tune.CAP - 0.4 elseif wall.Age < far * 0.05 then -0.2 else bar.Goal
		for _ = 1, steps do
			bar.Speed += ((goal - bar.Height) * w * w - 2 * Tune.BAR_DAMPING * w * bar.Speed) * h
			bar.Height += bar.Speed * h
		end
		-- The cap is thrown up by its bar and comes down on it.
		bar.Fall += Tune.CAP_FALL * dt * 2.4
		bar.Top -= bar.Fall * dt
		if gone then bar.Top = math.min(bar.Top, bar.Height + 4 * gone) end
		if bar.Top <= bar.Height then
			bar.Top, bar.Fall = bar.Height, math.min(-math.max(bar.Speed, 0) * 0.28, 0)
		end
		local at = wall.At * CFrame.new(bar.X, 0, 0)
		if bar.Post then bar.Post.Joint.Transform = at * CFrame.new(0, bar.Height - Tune.BAR.Y / 2, 0) end
		if bar.Cap then bar.Cap.Joint.Transform = at * CFrame.new(0, bar.Top + Tune.CAP / 2 + 0.04, 0) end
	end
end

-- How long before what is seen each cue begins: its file has that much of a rise in it (Review/EmotesFour/shipped.json).
local LEADS: { [string]: number } = table.freeze({
	Huss = 0.05,
	HussFast = 0.03,
	HussDodge = 0.1,
	HussBig = 0.07,
	FlossSwing = 0.08,
	AuraPulse = 0.1,
	DollShown = 0.1,
	DollThrown = 0.1,
})

local function flossed(dance: TDance, dancer: TDancer, was: number, dt: number, play: TPlay)
	local wall: TWall = dance.Bars or newWall(dancer)
	dance.Bars = wall
	local swing = Dances.SWING
	local now, before = dancer.At / swing, was / swing
	local count = math.floor(now + 0.12)
	local round = ((dance.Rounds or 0) + dancer.At / dancer.Round)
	local grown = math.clamp(round / 0.85, 0, 1)
	-- The arms' ends, as they get there.
	if count > math.floor(before + 0.12) then
		local side = if count % 2 == 0 then 1 else -1
		local isBehind = count % 3 == 2
		local far = dancer.Palms[if side == 1 then 1 else 2]
		local color = LAMPS[count % #LAMPS + 1]
		local right = dancer.Look:Cross(UP)
		hit(far, right * side + UP * 0.35, color, if isBehind then 9 else 5, isBehind)
		if count % 3 == 0 then dustAt(dancer.Soles[if side == 1 then 2 else 1], 2, floorOf(dancer.Feet)) end
		for _, bar in wall.Bars do
			local along = -bar.X / (Tune.BARS * 0.95) * side
			local level = math.clamp(0.52 + along * 0.95, 0.06, 1) * random:NextNumber(0.82, 1.12)
			bar.Goal = 0.5
				+ (Tune.LOW + (Tune.HIGH - Tune.LOW) * grown) * level * bar.Share * (if isBehind then 1.22 else 1)
		end
		if isBehind then lit(dancer.Feet, color, 3) end
		-- The end of a round: everything up at once.
		if count % Dances.SWINGS == 0 and count > 0 or count == Dances.SWINGS then
			for _, bar in wall.Bars do
				bar.Goal = Tune.HIGH * 1.3 * bar.Share
				bar.Speed += 26 * bar.Share
			end
			slam(dancer.Feet, GOLD, floorOf(dancer.Feet), 0.8)
			climb(dancer.Feet, GOLD)
			crown(dancer.Head.Position + UP * 1.6, GOLD, PINK, 16)
		end
	end
	-- Heard a little before the arms are there.
	local ahead = 0.12 + LEADS.FlossSwing / swing
	local heard = math.floor(now + ahead)
	if heard > math.floor(before + ahead) then
		local cue = if heard % Dances.SWINGS == 0
			then "FlossRound"
			elseif heard % 3 == 2 then "FlossBehind"
			else "FlossSwing"
		if heard > 0 then play(cue, dancer.Feet) end
	end
	local off = math.abs(now - math.floor(now + 0.5))
	if off > 0.12 then
		local color = LAMPS[math.floor(now + 0.5) % #LAMPS + 1]
		trail(dance, "Right", dancer.Palms[1], color, dt)
		trail(dance, "Left", dancer.Palms[2], color, dt)
	else
		dance.Limbs = nil
	end
end

-- ============================== Huss ==============================

local breathPool = dapKit.NewPool(3, function(make)
	local puffs = dust(make, "Breath", 0.8, NumberRange.new(13, 20), 10, NumberRange.new(0.3, 0.48))
	puffs.Color = ColorSequence.new(WHITE, rgb(206, 238, 255))
	puffs.Transparency = numbers({ 0, 0.05, 0.45, 0.35, 1, 1 })
	puffs.ZOffset = 0.6
end)
local wordPool = dapKit.NewPool(4, function(make)
	word(make, "Huss", danceFx.Art.Huss, 3.1, 0.42)
	word(make, "Loud", danceFx.Art.Huss, 7, 1.05)
end)
-- What it gets out of the way of is never seen (nobody is there: it is shadow boxing), only the air of it, swept across
-- where the head was a moment ago.
local function rushPast(dance: TDance, dancer: TDancer, under: Vector3, since: number, index: number, dt: number)
	local u = since / Tune.PAST_SECONDS
	local side = if index % 2 == 0 then -1 else 1
	local at = under
		+ UP * (Tune.PAST_HIGH + 0.35 * math.sin(math.pi * u)) * dancer.Scale
		+ dancer.Look:Cross(UP) * side * (3.4 - 6.8 * u)
		+ dancer.Look * (0.4 + 1.6 * math.sin(math.pi * u))
	trail(dance, "Past", at, AIR, dt)
end

-- A breath out of the mouth and its word, on the side the fist went, each a little somewhere else than the last.
local function breathe(dancer: TDancer, index: number, side: number)
	local mouth = dancer.Head * Vector3.new(0, -0.25, -0.75)
	local right = dancer.Look:Cross(UP)
	local copy = dapKit.Take(breathPool, mouth, right * side + UP * 0.25)
	fxBudget.Emit(copy.Layers.Breath, 3, mouth)
	local at = dancer.Head.Position
		+ right * side * (3 + 0.5 * (index % 3)) * dancer.Scale
		+ UP * (2.3 + 0.75 * (index * 2 % 3)) * dancer.Scale
	fxBudget.Emit(dapKit.Take(wordPool, at).Layers.Huss, 1, at)
end

-- Whether punch `index` is one of the flurry's.
local function isFast(index: number): boolean
	local punches = Dances.PUNCHES
	local before, after = punches[index - 1], punches[index + 1]
	local at = punches[index][1]
	return (before ~= nil and at - before[1] < Tune.FLURRY) or (after ~= nil and after[1] - at < Tune.FLURRY)
end

local function hussed(dance: TDance, dancer: TDancer, was: number, dt: number, play: TPlay)
	local now, feet, front = dancer.At, dancer.Feet, dancer.Look
	-- The body has come nearer than its root: what is on the floor goes under it.
	local under = Vector3.new(dancer.Torso.X, feet.Y, dancer.Torso.Z)
	for index, punch in Dances.PUNCHES do
		local at, hand = punch[1], punch[2]
		if at == Dances.LAST then continue end
		local name, color = if hand == 1 then "Right" else "Left", if index % 2 == 0 then BLUE else PINK
		local cue = if isFast(index) then "HussFast" else "Huss"
		if passed(was, now, at - LEADS[cue]) then play(cue, dancer.Head.Position, 1, 1 + 0.12 * at / dancer.Round) end
		-- The line the fist goes down, left in the air behind it.
		if now > at - 0.07 and now < at then trail(dance, name, dancer.Palms[hand], color, dt) end
		if not passed(was, now, at) then continue end
		if dance.Limbs then dance.Limbs[name] = nil end
		breathe(dancer, index, if hand == 1 then 1 else -1)
		blow(dancer.Palms[hand] + front * 0.4, front, color, 4)
	end
	for index, at in Dances.DODGES do
		if passed(was, now, at - LEADS.HussDodge) then play("HussDodge", dancer.Head.Position) end
		local since = now - (at - Tune.PAST_SECONDS / 2)
		if since > 0 and since < Tune.PAST_SECONDS then rushPast(dance, dancer, under, since, index, dt) end
		if not passed(was, now, at) then continue end
		if dance.Limbs then dance.Limbs.Past = nil end
		dustAt(dancer.Soles[index % 2 + 1], 3, floorOf(under))
	end
	if passed(was, now, Dances.LAST - 0.4) then
		lit(under, BLUE, 5)
		play("HussLoad", feet)
	end
	if passed(was, now, Dances.LEAPS.Off + 0.03) then
		dustAt(under, 6, floorOf(under))
		lit(under, BLUE, 4)
	end
	if passed(was, now, Dances.LEAPS.Down) then
		slam(under, BLUE, floorOf(under), 0.9)
		play("HussLands", under)
	end
	if passed(was, now, Dances.LAST - LEADS.HussBig) then play("HussBig", dancer.Head.Position) end
	if not passed(was, now, Dances.LAST) then return end
	-- Behind the fist, never before it.
	hit(dancer.Palms[1] - front * 1.6, UP, BLUE, 10, false)
	hit(dancer.Torso.Position, UP, GOLD, 6, false)
	local over = feet + UP * 8.6 * dancer.Scale
	fxBudget.Emit(dapKit.Take(wordPool, over).Layers.Loud, 1, over)
end

-- ============================== Aura ==============================

-- What stands round it, thrown by the engine itself: a part a layer's own shape and a rate, set anew only on a pulse.
-- Round the body long lights go up, their dark twins behind them; off the floor, cubes; and while it gathers, all of it
-- comes in.
type TAir = {
	Flames: BasePart,
	Floor: BasePart,
	Round: BasePart,
	-- { emitter, its rate at rest, what a whole swell adds }
	Rates: { { any } },
	Sucks: { ParticleEmitter },
	Set: scaledEmitters.TSet,
	Swell: number,
	FreeAt: number,
}
local airs: { TAir } = {}

local function volume(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name, part.Size, part.Transparency = name, size, 1
	part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = true, false, false, false, false
	return part
end

local function newAir(): TAir
	-- A box throws straight along its face; a cylinder fans out from its middle, and only what comes in wants that (its own
	-- axis is its X, turned up where it is put).
	local air: TAir = {
		Flames = volume("AuraFlames", Vector3.new(3.5, 5.4, 3.5)),
		Floor = volume("AuraFloor", Vector3.new(5, 0.4, 5)),
		Round = volume("AuraRound", Vector3.new(5, 11.2, 11.2)),
		Rates = {},
		Sucks = {},
		Set = scaledEmitters.New(),
		Swell = -1,
		FreeAt = 0,
	}
	local function put(emitter: ParticleEmitter, part: BasePart)
		emitter.Rate, emitter.LightInfluence, emitter.Enabled = 0, 0, false
		emitter.Rotation = NumberRange.new(0)
		emitter.EmissionDirection = Enum.NormalId.Top
		voxels.Paint(emitter)
		scaledEmitters.Add(air.Set, emitter)
		emitter.Parent = part
	end
	local function make(name: string, texture: string): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name, emitter.Texture = name, texture
		return emitter
	end
	for _, one in { { VIOLET, 36, 50 }, { BLUE, 22, 30 }, { false, 23, 32 } } :: { any } do
		local color = one[1] :: THue
		local flame = make("Flame", BLOCK)
		flame.Orientation = ALONG
		flame.Squash = numbers({ 0, -1.5, 0.6, -2, 1, -1.7 })
		flame.Lifetime, flame.Speed = NumberRange.new(0.4, 0.62), NumberRange.new(9, 17)
		flame.Acceleration = Vector3.new(0, 14, 0)
		flame.Size = numbers({ 0, 0.3, 0.25, 1, 0.7, 0.75, 1, 0 }, if color then 1.6 else 2, 0.35)
		flame.LightEmission, flame.Brightness = if color then 0.7 else 0, if color then 1.5 else 0.9
		flame.Transparency = if color then numbers({ 0, 0.1, 0.7, 0.25, 1, 0.6 }) else numbers({ 0, 0.4, 1, 0.55 })
		-- All of it behind the body: before it, a flame hid who burns.
		flame.ZOffset = if color then -2.4 else -3
		flame.Color = if color then color.Light else ColorSequence.new(rgb(58, 26, 120), rgb(26, 12, 60))
		put(flame, air.Flames)
		table.insert(air.Rates, { flame, one[2], one[3] })
	end
	for _, one in { { VIOLET, 5.5, 10, 0.6 }, { BLUE, 3.5, 6, 0.4 } } :: { any } do
		local color = one[1] :: THue
		local lift = cubes(make, "Lift", {
			Size = 0.72,
			Life = NumberRange.new(0.8, 1.3),
			Speed = NumberRange.new(3, 7),
			Spread = 12,
			Drag = 0.6,
			Lift = 9,
		})
		lift.Color = color.Paint
		put(lift, air.Floor)
		table.insert(air.Rates, { lift, one[2], one[3] })
		local suck = cubes(make, "Suck", {
			Size = 0.62,
			Life = NumberRange.new(0.26, 0.34),
			Speed = NumberRange.new(15, 19),
			Spread = 4,
			Drag = 0,
			Lift = 0,
		})
		suck.Size = numbers({ 0, 0, 0.4, 0.62, 0.9, 0.5, 1, 0 })
		suck.Color = color.Paint
		put(suck, air.Round)
		suck.Shape, suck.EmissionDirection = Enum.ParticleEmitterShape.Cylinder, Enum.NormalId.Right
		suck.ShapeStyle, suck.ShapeInOut = Enum.ParticleEmitterShapeStyle.Surface, Enum.ParticleEmitterShapeInOut.Inward
		suck.Rate = 95 * one[4] * fxBudget.Share()
		table.insert(air.Sucks, suck)
	end
	for _, part in { air.Flames, air.Floor, air.Round } do
		part.Parent = Workspace
	end
	table.insert(airs, air)

	return air
end

-- One nobody has: what the last left in the air is gone.
local function takeAir(feet: Vector3): TAir
	local now = os.clock()
	local free: TAir? = nil
	for _, air in airs do
		if now >= air.FreeAt then free = air end
	end
	local air = free or newAir()
	air.FreeAt, air.Swell = math.huge, -1
	air.Flames.CFrame = CFrame.new(feet + UP * 2.7)
	air.Floor.CFrame = CFrame.new(feet + UP * 0.3)
	air.Round.CFrame = CFrame.new(feet + UP * 2.6) * CFrame.Angles(0, 0, math.pi / 2)
	return air
end

local function suckIn(air: TAir, isOn: boolean)
	for _, suck in air.Sucks do
		suck.Enabled = isOn
	end
end

-- How hard it burns, 0 to 1.6, in steps: a rate written is an engine call.
local function burn(air: TAir, swell: number)
	local step = math.round(swell * 5) / 5
	if step == air.Swell then return end
	local wasOut = air.Swell < 0
	air.Swell = step
	local share = fxBudget.Share()
	for _, rate in air.Rates do
		rate[1].Rate = (rate[2] + rate[3] * step) * share
		if wasOut then rate[1].Enabled = true end
	end
end

local function letAir(air: TAir)
	suckIn(air, false)
	for _, rate in air.Rates do
		rate[1].Enabled = false
	end
	air.FreeAt = os.clock() + 1.5
end

local plusPool = dapKit.NewPool(4, function(make)
	for name, size in { Plus = 5.6, Big = 8.4 } do
		local plus = word(
			make,
			name,
			if name == "Big" then danceFx.Art.AuraBig else danceFx.Art.Aura,
			size,
			if name == "Big" then 1.2 else 0.95
		)
		plus.Speed, plus.Drag = NumberRange.new(5), 3.2
	end
end)

local chunkTemplates = {
	studBlock(Vector3.new(0.8, 0.45, 0.8)),
	studBlock(Vector3.new(0.8, 0.9, 0.8)),
	studBlock(Vector3.new(1.5, 0.5, 0.8)),
}
local chunkParts = motorParts.NewPool("AuraChunks", 48)
type TChunk = {
	Mover: motorParts.TMover,
	Turn: number,
	Out: number,
	High: number,
	Pace: number,
	Age: number,
	Delay: number,
	Axis: Vector3,
	Spin: number,
	Angle: number,
	Bob: number,
	Kick: number,
	KickSpeed: number,
}
-- Fallen: seconds since it was let drop.
type TField = { Feet: Vector3, Chunks: { TChunk }, Fallen: number? }
local fields: { [TField]: true } = {}

local function newField(feet: Vector3, floor: Color3): TField
	local field: TField = { Feet = feet, Chunks = {} }
	local count = math.max(math.round(Tune.CHUNKS * fxBudget.Share()), 4)
	for index = 1, count do
		local template = chunkTemplates[index % #chunkTemplates + 1]
		local mover = motorParts.Take(chunkParts, template)
		if not mover then break end
		mover.Part.Color = floor:Lerp(if index % 3 == 0 then WHITE else BLACK, if index % 3 == 0 then 0.22 else 0.05)
		-- High ones far out and low ones near: a bowl, with it in the middle and nothing before its face.
		local share = (index * 0.618) % 1
		field.Chunks[index] = {
			Mover = mover,
			Turn = index / count * 2 * math.pi + random:NextNumber(-0.2, 0.2),
			Out = Tune.OUT.Min + (Tune.OUT.Max - Tune.OUT.Min) * share + random:NextNumber(-0.2, 0.2),
			High = Tune.UP.Min + (Tune.UP.Max - Tune.UP.Min) * share,
			Pace = random:NextNumber(0.85, 1.15),
			Age = 0,
			Delay = 0.03 * share,
			Axis = random:NextUnitVector(),
			Spin = random:NextNumber(0.5, 1.2),
			Angle = random:NextNumber(0, 6),
			Bob = random:NextNumber(0, 6),
			Kick = 0,
			KickSpeed = 0,
		}
	end
	fields[field] = true
	return field
end

local function stepField(field: TField, dt: number)
	local isAny = false
	local fallen = field.Fallen
	if fallen then field.Fallen = fallen + dt end
	for _, chunk in field.Chunks do
		chunk.Age += dt
		local age = chunk.Age - chunk.Delay
		local up = Dances.Sprung(age, Tune.CHUNK_HERTZ * chunk.Pace, Tune.CHUNK_DAMPING)
		local out = math.min(Dances.Sprung(age, 1.6, 0.8), 1.1)
		chunk.KickSpeed += (-chunk.Kick * 60 - chunk.KickSpeed * 5) * math.min(dt, 1 / 30)
		chunk.Kick += chunk.KickSpeed * math.min(dt, 1 / 30)
		-- Flung round fast, then drifting.
		chunk.Turn += dt * (Tune.TURN * chunk.Pace + 3.2 * math.exp(-age * 2.4))
		chunk.Angle += dt * chunk.Spin * (1 + 7 * math.exp(-age * 2))
		local bob = 0.22 * math.sin(chunk.Age * 2.1 + chunk.Bob) * math.min(age, 1)
		local reach = (1.6 + (chunk.Out - 1.6) * out) + chunk.Kick
		local y = -0.4 + (chunk.High + 0.4) * up + bob
		if fallen then
			local drop = 0.5 * Tune.GRAVITY * fallen * fallen
			local sunk = math.max(fallen - math.sqrt(2 * math.max(y, 0) / Tune.GRAVITY) - 0.35, 0) * 5
			y = math.max(y - drop, 0.25) - sunk
			chunk.Turn -= dt * Tune.TURN * chunk.Pace
			if y <= 0.25 then chunk.Angle = math.round(chunk.Angle / math.pi) * math.pi end
		end
		if y > -1.4 then isAny = true end
		chunk.Mover.Joint.Transform = CFrame.new(
			field.Feet + Vector3.new(math.cos(chunk.Turn) * reach, y, math.sin(chunk.Turn) * reach)
		) * CFrame.fromAxisAngle(if fallen and y <= 0.25 then UP else chunk.Axis, chunk.Angle)
	end
	if fallen and not isAny then
		fields[field] = nil
		for _, chunk in field.Chunks do
			motorParts.Release(chunkParts, chunk.Mover)
		end
	end
end

local function auraed(dance: TDance, dancer: TDancer, was: number, _dt: number, play: TPlay)
	local now, feet = dancer.At, dancer.Feet
	local air: TAir = dance.Air or takeAir(feet)
	if not dance.Air then
		dance.Air = air
		if now < Dances.LIFTS then
			suckIn(air, true)
			play("AuraGather", feet)
		end
	end
	if now < Dances.LIFTS then return end
	-- Come upon half way, it is up there already.
	local field = dance.Chunks
	if not field then
		local floor = floorOf(feet)
		field = newField(feet, floor)
		dance.Chunks = field
		suckIn(air, false)
		if was < Dances.LIFTS then
			slam(feet, VIOLET, floor, 1.4)
			climb(feet, BLUE)
			climb(feet + UP * 1.5, VIOLET)
			play("AuraLift", feet)
		end
	end

	local index, since, isBig = Dances.PulseAt(now)
	burn(
		air,
		if index > 0 then math.exp(-since * 3.2) * (if isBig then 1.6 else 0.7) else math.exp(-(now - Dances.LIFTS) * 2)
	)
	-- What holds it up is seen pressing on the floor under it.
	if math.floor((now - Dances.LIFTS) / 0.5) > math.floor((was - Dances.LIFTS) / 0.5) then lit(feet, VIOLET, 0) end

	local soon, _, isNextBig = Dances.PulseAt(now + LEADS.AuraPulse)
	if soon ~= Dances.PulseAt(was + LEADS.AuraPulse) and not isNextBig then play("AuraPulse", feet) end
	if index == 0 or index == Dances.PulseAt(was) then return end
	local over = dancer.Head.Position + UP * 2.4
	local layers = dapKit.Take(plusPool, over).Layers
	fxBudget.Emit(if isBig then layers.Big else layers.Plus, 1, over)
	climb(feet, GOLD)
	for _, chunk in (field :: TField).Chunks do
		chunk.KickSpeed += if isBig then 17 else 7
	end
	if isBig then
		slam(feet, VIOLET, floorOf(feet), 1.2)
		climb(feet + UP * 2, BLUE)
		crown(dancer.Torso.Position, VIOLET, GOLD, 22)
		play("AuraPulseBig", feet)
	else
		lit(feet, GOLD, 4)
		crown(over - UP * 1.6, GOLD, GOLD, 8)
	end
end

-- ============================== Copy me ==============================

-- The little Decoy: its own six parts, stood in poses as decoyFx stands a doll's. Kept for the next throw.
type TDoll = {
	Model: Model,
	Parts: { BasePart },
	Sizes: { Vector3 },
	Rests: { CFrame },
	Scale: number,
}
local restingDolls: { TDoll } = {}
local dollFrames: { CFrame } = table.create(6)
local dollRows: decoyPose.TRows = {}
for part = 1, 7 do
	dollRows[part] = { 0, 0, 0, 0, 0, 0 }
end

local function takeDoll(): TDoll?
	local kept = table.remove(restingDolls)
	if kept then return kept end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local template = if models then models:FindFirstChild("Decoy") else nil
	if not template then return nil end
	local model = template:Clone() :: Model
	local doll: TDoll = { Model = model, Parts = {}, Sizes = {}, Rests = {}, Scale = 0 }
	for index, name in decoyPose.PARTS do
		local part = model:FindFirstChild(name) :: BasePart
		part.Anchored, part.CanCollide, part.CanQuery, part.CanTouch = true, false, false, false
		doll.Parts[index], doll.Sizes[index] = part, part.Size
		-- Off the torso's middle, as it stands: feet at 0, the torso 3 up.
		doll.Rests[index] = CFrame.new(0, -3, 0) * part.CFrame
	end
	model.Parent = Workspace

	return doll
end

local function restDoll(doll: TDoll)
	for _, part in doll.Parts do
		part.CFrame = motorParts.PARK
	end
	table.insert(restingDolls, doll)
end

local function mixDoll(pose: decoyPose.TRows, share: number)
	for part = 1, 6 do
		local row, goal = dollRows[part], pose[part]
		for channel = 1, 6 do
			row[channel] += (goal[channel] - row[channel]) * share
		end
	end
end

-- The pose it is in at `t` into dollRows, from the one step it is on (0: not landed yet): folded in the air, sprung open as
-- it lands. Returns its somersault and its facing.
local function dollPose(t: number, index: number): (number, number)
	mixDoll(decoyPose.TUCK, 1)
	if index == 0 then return 0, 0 end
	local steps = Dances.COPY
	local since = t - steps[index].At
	local pose = Dances.PoseOf(steps[index].Pose)
	for part = 1, 6 do
		local row, goal, arrives = dollRows[part], pose[part], Dances.Sprung(since - 0.012 * part, 3.6, 0.36)
		for channel = 1, 6 do
			row[channel] += (goal[channel] - row[channel]) * arrives
		end
	end
	local nextStep = steps[index + 1]
	local leaves = if nextStep then nextStep.At - Tune.HOP else math.huge
	if t <= leaves then return 0, pose[7][5] end
	local folded = math.clamp((t - leaves) / 0.12, 0, 1)
	mixDoll(decoyPose.TUCK, folded)
	return (t - leaves) / Tune.HOP * 2 * math.pi, pose[7][5] * (1 - folded)
end

-- Where it is at `now`, how big and how it turns: on the palm, flying, standing, hopping to the next, going off.
local function placeDoll(
	dance: TDance,
	doll: TDoll,
	dancer: TDancer,
	spot: Vector3,
	now: number,
	index: number,
	dt: number
)
	local steps = Dances.COPY
	local first = steps[1].At
	local spin, facing = 0, 0
	local at, size, tumble = spot, Tune.DOLL, 0
	if now < Dances.RELEASE then
		mixDoll(Dances.PoseOf("Victory"), 1)
		at = dancer.Palms[2] + UP * 0.1
		size *= Dances.Sprung(now - 0.12, 3, 0.45)
	else
		spin, facing = dollPose(now, index)
	end
	if now >= Dances.RELEASE and now < first then
		local u = (now - Dances.RELEASE) / (first - Dances.RELEASE)
		local from = dance.At or dancer.Palms[2]
		dance.At = from
		at = from:Lerp(spot, u) + UP * Tune.ARC * 4 * u * (1 - u)
		tumble = -u * 4 * math.pi
		trail(dance, "Doll", at + UP * 1.4, PINK, dt)
	elseif index == #steps then
		-- Straight up with everybody, swelling, and it goes off up there.
		local u = math.clamp((now - steps[index].At) / 0.34, 0, 1)
		at = spot + UP * Tune.LEAP * (1 - (1 - u) ^ 2)
		size *= 1 + 0.5 * u * u
		spin = u * 2 * math.pi
	elseif index > 0 then
		dance.Limbs = nil
		local since = now - steps[index].At
		local u = (now - steps[index + 1].At + Tune.HOP) / Tune.HOP
		if u > 0 then at = spot + UP * (2.2 + 0.35 * index) * 4 * u * (1 - u) end
		size *= 1 + 0.3 * math.exp(-since * 11) * math.cos(since * 30)
	end

	local stood = Dances.Stood(dollRows, dollFrames)
	local lift = if tumble ~= 0 then 3 else stood
	-- A size written is the dearest thing here: in steps, and none once it is still.
	size = math.max(math.round(size / Tune.DOLL * Tune.DOLL_STEPS) / Tune.DOLL_STEPS, 1 / Tune.DOLL_STEPS) * Tune.DOLL
	if doll.Scale ~= size then
		doll.Scale = size
		for part, one in doll.Parts do
			one.Size = doll.Sizes[part] * size
		end
	end
	local base = CFrame.lookAt(at, at + dancer.Look)
		* CFrame.Angles(0, facing, 0)
		* CFrame.new(0, (3 + lift) * size, 0)
		* CFrame.Angles(tumble - spin, 0, 0)
	-- (One by one: for six parts BulkMoveTo costs three times as much.)
	for part, frame in dollFrames do
		local rest = frame * doll.Rests[part]
		doll.Parts[part].CFrame = base * (rest.Rotation + rest.Position * size)
	end
end

local function lampOf(index: number): THue
	return LAMPS[(index * 2) % #LAMPS + 1]
end

local function copied(dance: TDance, dancer: TDancer, was: number, dt: number, play: TPlay)
	local now, feet = dancer.At, dancer.Feet
	local steps = Dances.COPY
	-- A little to the right: straight ahead, the thrower's own body hid it from them.
	local spot = feet + dancer.Look * Tune.THROWN + dancer.Look:Cross(UP) * Tune.ASIDE
	local pops = steps[#steps].At + 0.36
	if now < pops and not dance.Doll then dance.Doll = takeDoll() end
	local index = 0
	for step, one in steps do
		if now >= one.At then index = step end
	end
	local doll: TDoll? = dance.Doll
	if doll then placeDoll(dance, doll, dancer, spot, now, index, dt) end

	if passed(was, now, 0.16 - LEADS.DollShown) then play("DollShown", dancer.Palms[2]) end
	if passed(was, now, Dances.RELEASE - LEADS.DollThrown) then play("DollThrown", dancer.Palms[2]) end
	if passed(was, now, 0.16) then hit(dancer.Palms[2] + UP * 1.4, UP, PINK, 9, true) end
	if passed(was, now, Dances.RELEASE) then
		hit(dancer.Palms[2], dancer.Look + UP, PINK, 8, true)
		dustAt(feet, 3, floorOf(feet))
	end
	if index > 0 and index < #steps and passed(was, now, steps[index].At) then
		slam(spot, lampOf(index), floorOf(spot), 0.34 + 0.05 * index)
		hit(spot + UP * 1.5, UP, lampOf(index), 6, true)
		play("DollLands", spot, 1, 1 + 0.06 * index)
	end
	if now >= pops and doll then
		local at = spot + UP * (Tune.LEAP + 2)
		crown(at, GOLD, PINK, 26)
		crown(at, BLUE, GOLD, 18)
		for _, one in { PINK, GOLD, BLUE, MINT } do
			hit(at, random:NextUnitVector() + UP * 0.6, one, 12, false)
		end
		restDoll(doll)
		dance.Doll = nil
		play("DollPop", at)
	end
end

-- Whoever copies: a burst of their own as they land in each pose, and a big one on the last.
local function copies(dancer: TDancer, was: number)
	local steps, now, feet = Dances.COPY, dancer.At, dancer.Feet
	local isThrower = dancer.Name == "CopyMe"
	local late = if isThrower then Dances.BEHIND.CopyMe else Dances.BEHIND.CopyThem
	for index, step in steps do
		local at = step.At + late
		if index < #steps then
			if passed(was, now, at + 0.2) then
				lit(feet, lampOf(index), 5)
				dustAt(feet, 3, floorOf(feet))
			end
			continue
		end
		if passed(was, now, at) then
			climb(feet, lampOf(index))
			dustAt(feet, 4, floorOf(feet))
		end
		if passed(was, now, at + 0.6) then
			local floor = floorOf(feet)
			lit(feet, lampOf(index), 6)
			dustAt(feet, 5, floor)
			if isThrower then slam(feet, GOLD, floor, 0.7) end
		end
	end
end

-- ============================== What Show calls ==============================

-- The pools a dance throws from, built ahead of it.
local POOLS: { [string]: { dapKit.TPool } } = {
	Floss = { hitPool, emoteLayers.TrailPool, floorPool, climbPool, crownPool, slamPool, dustPool },
	Huss = { hitPool, emoteLayers.TrailPool, floorPool, slamPool, dustPool, blowPool, breathPool, wordPool },
	Aura = { floorPool, climbPool, crownPool, slamPool, dustPool, plusPool },
	CopyMe = { hitPool, emoteLayers.TrailPool, floorPool, climbPool, crownPool, slamPool, dustPool },
	CopyThem = { hitPool, floorPool, climbPool },
}

function danceFx.Has(name: string): boolean
	return POOLS[name] ~= nil
end

function danceFx.Warm(name: string)
	for _, pool in POOLS[name] do
		dapKit.Warm(pool)
	end
end

function danceFx.Step(dance: TDance, dancer: TDancer, dt: number, play: TPlay)
	local before = dance.Was
	dance.Was = dancer.At
	local was = before or dancer.At - dt
	if dancer.At < was then
		dance.Rounds = (dance.Rounds or 0) + 1
		was -= dancer.Round
	end
	if dancer.At - was > Tune.STALE then return end
	if (Workspace.CurrentCamera.CFrame.Position - dancer.Feet).Magnitude > Tune.FAR then return end
	local name = dancer.Name
	if name == "Floss" then
		flossed(dance, dancer, was, dt, play)
	elseif name == "Huss" then
		hussed(dance, dancer, was, dt, play)
	elseif name == "Aura" then
		dance.At = dancer.Feet
		auraed(dance, dancer, was, dt, play)
	elseif name == "CopyMe" then
		copied(dance, dancer, was, dt, play)
		copies(dancer, was)
	else
		copies(dancer, was)
	end
end

type TLanding = { At: Vector3, Left: number }
local landings: { TLanding } = {}

-- What `dance` stood in the world goes, each its own way.
function danceFx.End(dance: TDance)
	if dance.Bars then dance.Bars.Left = 0.6 end
	if dance.Air then letAir(dance.Air) end
	if dance.Chunks then
		dance.Chunks.Fallen = 0
		table.insert(landings, { At = dance.At :: Vector3, Left = 0.2 })
	end
	if dance.Doll then restDoll(dance.Doll) end
	dance.Bars, dance.Air, dance.Chunks, dance.Doll = nil, nil, nil, nil
end

-- Once a frame, dances or none: what they threw outlives them.
function danceFx.Update(dt: number)
	for _, air in airs do
		scaledEmitters.Set(air.Set, TimeCore.TimeScale)
	end
	-- As the bodies do: in a held match they hang where they are.
	if TimeCore.IsPaused then return end
	for wall in walls do
		stepWall(wall, dt)
	end
	for field in fields do
		stepField(field, dt)
	end
	for index = #landings, 1, -1 do
		local landing = landings[index]
		landing.Left -= dt
		if landing.Left > 0 then continue end
		table.remove(landings, index)
		slam(landing.At, VIOLET, floorOf(landing.At), 0.9)
	end
end

return danceFx
