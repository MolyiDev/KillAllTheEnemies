-- The Crystal Siege's own effects (siegeShow draws them; the fall, crater and blaze are meteorFx's and
-- upgradePodFx's): shockwaves of the house look's squares, souls flying into the crystal, glints and chips, prize pillars and the world's tint. Pieces are
-- pooled loose Parts in one folder, written each frame only while they move.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")

local UP = Vector3.yAxis
local HIDDEN = CFrame.new(0, -10000, 0)

local Tune = table.freeze({
	-- A shockwave's squares: this many round it, each SQUARE_SHARE of its share of the ring long, THICK across, lifted
	-- off the floor; it runs out easing to a stop and fades over its last FADE share.
	WAVE_SQUARES = 48,
	SQUARE_SHARE = 0.55,
	WAVE_LIFT = 0.35,
	FADE = 0.55,
	-- A soul: its ball SOUL_SIZE across (own a little bigger), flying an arc SOUL_ARC up plus a share of how far it
	-- goes, SOUL_SECONDS plus SOUL_PER_STUD a stud (to SOUL_MOST), faster as it goes. At most SOUL_LIMIT in the air.
	SOUL_SIZE = 0.6,
	SOUL_ARC = 5,
	SOUL_ARC_SHARE = 0.25,
	SOUL_SECONDS = 0.45,
	SOUL_PER_STUD = 0.008,
	SOUL_MOST = 1.05,
	SOUL_LIMIT = 60,
	-- A prize's pillar: PILLAR_WIDE across, shooting up PILLAR_TALL over PILLAR_UP, fading over PILLAR_SECONDS.
	PILLAR_WIDE = 3.8,
	PILLAR_TALL = 42,
	PILLAR_UP = 0.18,
	PILLAR_SECONDS = 1.8,
	-- A glint: a square GLINT_SIZE across popping out of its spot at GLINT_SPEED, drifting up, turning and shrinking
	-- away over GLINT_SECONDS; a chip: a bigger one thrown out and falling (CHIP_*). At most GLINT_LIMIT at once.
	GLINT_SIZE = NumberRange.new(0.25, 0.6),
	GLINT_SPEED = NumberRange.new(3, 9),
	GLINT_RISE = 4,
	GLINT_SECONDS = NumberRange.new(0.35, 0.7),
	CHIP_SIZE = NumberRange.new(0.4, 0.9),
	CHIP_SPEED = NumberRange.new(10, 22),
	CHIP_UP = NumberRange.new(8, 18),
	CHIP_SECONDS = NumberRange.new(0.6, 1),
	GRAVITY = 60,
	GLINT_LIMIT = 140,
	-- The world's tint at its full: TintColor toward its colour by TINT, a little more contrast.
	TINT = 0.14,
	CONTRAST = 0.06,
})

type TWave = {
	Center: Vector3,
	To: number,
	Seconds: number,
	Age: number,
	Color: Color3,
	Thick: number,
	Squares: { Part },
	IsSteady: boolean,
}

type TSoul = {
	Ball: Part,
	Trail: Trail,
	Top: Attachment,
	Bottom: Attachment,
	From: Vector3,
	Lift: Vector3,
	Target: () -> Vector3,
	Seconds: number,
	Age: number,
	OnArrive: () -> (),
}

type TPillar = { At: Vector3, Age: number, Part: Part, Height: number }

type TGlint = {
	Square: Part,
	From: Vector3,
	Velocity: Vector3,
	Spin: Vector3,
	Size: number,
	Seconds: number,
	Age: number,
}

local siegeFx = {}
siegeFx.Tune = Tune

local folder: Folder? = nil
local random = Random.new()
local freeSquares: { Part } = {}
local freeSouls: { TSoul } = {}
local waves: { TWave } = {}
local souls: { TSoul } = {}
local pillars: { TPillar } = {}
local glints: { TGlint } = {}
local tint: ColorCorrectionEffect? = nil
local tintShown = -1

function siegeFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "SiegeFx"
	made.Parent = Workspace
	folder = made
	return made
end

local function newPart(name: string): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.Neon
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.CFrame = HIDDEN
	part.Parent = siegeFx.Folder()
	return part
end

local function takeSquare(color: Color3): Part
	local square = table.remove(freeSquares) or newPart("Square")
	square.Color = color
	square.Transparency = 0
	return square
end

local function giveSquare(square: Part)
	square.CFrame = HIDDEN
	table.insert(freeSquares, square)
end

local function easeOut(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

-- ============================== Shockwaves

-- A shockwave out from `center` (on the floor) to `radius` over `seconds`, its squares `thick` across, in `color`. It
-- slows as it goes; `isSteady`, it runs at one speed, for a burst that takes each body as it reaches it.
function siegeFx.Wave(
	center: Vector3,
	radius: number,
	seconds: number,
	color: Color3,
	thick: number,
	isSteady: boolean?
)
	local squares = table.create(Tune.WAVE_SQUARES)
	for index = 1, Tune.WAVE_SQUARES do
		squares[index] = takeSquare(color)
	end
	table.insert(waves, {
		Center = center,
		To = radius,
		Seconds = seconds,
		Age = 0,
		Color = color,
		Thick = thick,
		Squares = squares,
		IsSteady = isSteady == true,
	})
end

local function stepWave(wave: TWave, dt: number): boolean
	wave.Age += dt
	local t = wave.Age / wave.Seconds
	if t >= 1 then
		for _, square in wave.Squares do
			giveSquare(square)
		end
		return false
	end
	local radius = math.max(wave.To * (if wave.IsSteady then t else easeOut(t)), 0.5)
	local count = #wave.Squares
	local length = 2 * math.pi * radius / count * Tune.SQUARE_SHARE
	local fade = math.clamp((t - (1 - Tune.FADE)) / Tune.FADE, 0, 1)
	local thick = wave.Thick * (1 - 0.6 * t)
	for index, square in wave.Squares do
		local angle = index / count * 2 * math.pi
		local out = Vector3.new(math.sin(angle), 0, math.cos(angle))
		square.Size = Vector3.new(thick, 0.18, math.max(length, thick))
		square.CFrame = CFrame.lookAt(
			wave.Center + out * radius + UP * Tune.WAVE_LIFT,
			wave.Center + UP * Tune.WAVE_LIFT
		) * CFrame.Angles(0, math.pi / 2, 0)
		square.Transparency = 0.1 + 0.9 * fade * fade
	end
	return true
end

-- ============================== Souls

local function newSoul(): TSoul
	local ball = newPart("Soul")
	ball.Shape = Enum.PartType.Ball
	local top = Instance.new("Attachment")
	top.Position = Vector3.new(0, 0.3, 0)
	top.Parent = ball
	local bottom = Instance.new("Attachment")
	bottom.Position = Vector3.new(0, -0.3, 0)
	bottom.Parent = ball
	local trail = Instance.new("Trail")
	trail.Attachment0 = top
	trail.Attachment1 = bottom
	trail.Lifetime = 0.25
	trail.LightEmission = 1
	trail.FaceCamera = true
	trail.Transparency = NumberSequence.new(0.1, 1)
	trail.WidthScale = NumberSequence.new(1, 0)
	trail.Enabled = false
	trail.Parent = ball
	return {
		Ball = ball,
		Trail = trail,
		Top = top,
		Bottom = bottom,
		From = Vector3.zero,
		Lift = Vector3.zero,
		Target = function()
			return Vector3.zero
		end,
		Seconds = 1,
		Age = 0,
		OnArrive = function() end,
	}
end

-- A soul out of a body at `from` flying into whatever `target` says (the crystal's heart as it moves), `isOwn` (this
-- player's kill) bigger and paler, `scale` times a soul's size (1 with none); `onArrive` as it goes in. Past SOUL_LIMIT
-- in the air it goes in at once.
function siegeFx.Soul(
	from: Vector3,
	target: () -> Vector3,
	color: Color3,
	isOwn: boolean,
	onArrive: () -> (),
	scale: number?
)
	if #souls >= Tune.SOUL_LIMIT then
		onArrive()
		return
	end
	local soul = table.remove(freeSouls) or newSoul()
	local distance = (target() - from).Magnitude
	local side = Vector3.new(random:NextNumber(-3, 3), 0, random:NextNumber(-3, 3))
	soul.From = from
	soul.Lift = UP * (Tune.SOUL_ARC + distance * Tune.SOUL_ARC_SHARE) + side
	soul.Target = target
	soul.Seconds = math.min(Tune.SOUL_SECONDS + distance * Tune.SOUL_PER_STUD, Tune.SOUL_MOST)
	soul.Age = 0
	soul.OnArrive = onArrive
	local size = (if isOwn then Tune.SOUL_SIZE * 1.4 else Tune.SOUL_SIZE) * (scale or 1)
	-- Its trail as wide as it is, for a bigger one.
	local half = if scale then size / 2 else 0.3
	soul.Top.Position = UP * half
	soul.Bottom.Position = -UP * half
	soul.Ball.Size = Vector3.one * size
	soul.Ball.Color = if isOwn then color:Lerp(Color3.new(1, 1, 1), 0.45) else color
	soul.Ball.Transparency = 0
	soul.Ball.CFrame = CFrame.new(from)
	-- A bigger one's trail wide enough to show its colour: white, it would be a white streak.
	soul.Trail.Color = ColorSequence.new(if scale then color else Color3.new(1, 1, 1), color)
	soul.Trail:Clear()
	soul.Trail.Enabled = true
	table.insert(souls, soul)
end

local function stepSoul(soul: TSoul, dt: number): boolean
	soul.Age += dt
	local t = math.clamp(soul.Age / soul.Seconds, 0, 1)
	-- Slow off the body, quick into the crystal.
	local u = t * t * (1.6 - 0.6 * t)
	local target = soul.Target()
	local control = (soul.From + target) / 2 + soul.Lift
	local a = soul.From:Lerp(control, u)
	local b = control:Lerp(target, u)
	soul.Ball.CFrame = CFrame.new(a:Lerp(b, u))
	if t < 1 then return true end
	soul.Trail.Enabled = false
	soul.Ball.CFrame = HIDDEN
	table.insert(freeSouls, soul)
	soul.OnArrive()
	return false
end

-- ============================== A prize

-- A pillar of light in `color` out of `at` (the floor), the bigger the `height` share.
function siegeFx.Pillar(at: Vector3, color: Color3, height: number)
	local part = takeSquare(color)
	table.insert(pillars, { At = at, Age = 0, Part = part, Height = height })
end

local function stepPillar(pillar: TPillar, dt: number): boolean
	pillar.Age += dt
	local height = pillar.Height
	local t = pillar.Age / Tune.PILLAR_SECONDS
	if t >= 1 then
		giveSquare(pillar.Part)
		return false
	end
	local tall = Tune.PILLAR_TALL * height * easeOut(pillar.Age / Tune.PILLAR_UP)
	local wide = Tune.PILLAR_WIDE * (0.6 + 0.4 * height) * (1 - 0.7 * t)
	pillar.Part.Size = Vector3.new(wide, math.max(tall, 0.2), wide)
	pillar.Part.CFrame = CFrame.new(pillar.At + UP * tall / 2) * CFrame.Angles(0, pillar.Age * 3, 0)
	pillar.Part.Transparency = 0.15 + 0.85 * t * t
	return true
end

-- ============================== Glints and chips

local function throwSquare(at: Vector3, color: Color3, velocity: Vector3, size: number, seconds: number)
	if #glints >= Tune.GLINT_LIMIT then return end
	local square = takeSquare(color)
	square.Size = Vector3.one * size
	table.insert(glints, {
		Square = square,
		From = at,
		Velocity = velocity,
		Spin = Vector3.new(random:NextNumber(-8, 8), random:NextNumber(-8, 8), random:NextNumber(-8, 8)),
		Size = size,
		Seconds = seconds,
		Age = 0,
	})
end

local function between(range: NumberRange): number
	return random:NextNumber(range.Min, range.Max)
end

-- `count` glints out of `at` in `color` (and white), drifting up and shrinking away: the crystal's sparkle.
function siegeFx.Glints(at: Vector3, count: number, color: Color3)
	for index = 1, count do
		local way = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.3, 1), random:NextNumber(-1, 1))
		local unit = if way.Magnitude > 1e-3 then way.Unit else UP
		local shade = if index % 3 == 0 then Color3.new(1, 1, 1) else color
		throwSquare(at, shade, unit * between(Tune.GLINT_SPEED), between(Tune.GLINT_SIZE), between(Tune.GLINT_SECONDS))
	end
end

-- `count` chips of the crystal knocked off `at`, thrown out and falling.
function siegeFx.Chips(at: Vector3, count: number, color: Color3)
	for _ = 1, count do
		local out = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1))
		local unit = if out.Magnitude > 1e-3 then out.Unit else Vector3.xAxis
		local velocity = unit * between(Tune.CHIP_SPEED) + UP * between(Tune.CHIP_UP)
		throwSquare(at, color, velocity, between(Tune.CHIP_SIZE), -between(Tune.CHIP_SECONDS))
	end
end

-- A glint rises and shrinks; a chip (its Seconds negative) falls under gravity, shrinking at its end.
local function stepGlint(glint: TGlint, dt: number): boolean
	glint.Age += dt
	local isChip = glint.Seconds < 0
	local seconds = math.abs(glint.Seconds)
	local t = glint.Age / seconds
	if t >= 1 then
		giveSquare(glint.Square)
		return false
	end
	local age = glint.Age
	local at = if isChip
		then glint.From + glint.Velocity * age - UP * 0.5 * Tune.GRAVITY * age * age
		else glint.From + glint.Velocity * (1 - math.exp(-6 * age)) / 6 + UP * Tune.GLINT_RISE * age
	local shrink = if isChip then math.clamp((1 - t) * 3, 0, 1) else 1 - t * t
	local spin = glint.Spin * age
	glint.Square.Size = Vector3.one * math.max(glint.Size * shrink, 0.05)
	glint.Square.CFrame = CFrame.new(at) * CFrame.Angles(spin.X, spin.Y, spin.Z)
	return true
end

-- ============================== The world's tint

-- The world tinted `share` (0 to 1) of its full toward `color`, written in steps, only on a change.
function siegeFx.Tint(share: number, color: Color3)
	local stepped = math.round(math.clamp(share, 0, 1) * 30) / 30
	if stepped == tintShown then return end
	tintShown = stepped
	if stepped <= 0 then
		if tint then tint.Enabled = false end
		return
	end
	local made = tint or Instance.new("ColorCorrectionEffect")
	if not tint then
		made.Name = "SiegeTint"
		made.Parent = Lighting
		tint = made
	end
	made.Enabled = true
	made.TintColor = Color3.new(1, 1, 1):Lerp(color, Tune.TINT * stepped)
	made.Contrast = Tune.CONTRAST * stepped
end

-- ============================== The frame

local function stepAll<T>(list: { T }, step: (T, number) -> boolean, dt: number)
	local index = 1
	while index <= #list do
		if step(list[index], dt) then
			index += 1
		else
			table.remove(list, index)
		end
	end
end

-- Once a frame, with the seconds the match moved (0 while it is stopped).
function siegeFx.Step(dt: number)
	if dt <= 0 then return end
	stepAll(waves, stepWave, dt)
	stepAll(souls, stepSoul, dt)
	stepAll(pillars, stepPillar, dt)
	stepAll(glints, stepGlint, dt)
end

-- Whether anything of it is still moving.
function siegeFx.IsBusy(): boolean
	return #waves + #souls + #pillars + #glints > 0
end

return siegeFx
