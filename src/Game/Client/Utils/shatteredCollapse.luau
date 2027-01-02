-- The shattered giant pulling the world in and slamming shut: loose bricks torn off the floor and dragged to his core, where they hang round it
-- like a shell, dust and light running along the ground toward him, the view going dark but for him; one beat of nothing; then the slam, the shell
-- thrown out, and a wave of the floor's own blocks running out as far as it strikes. With gaps (his quarters) nothing of it rises in those, and
-- they lie in coreSafe's ground from the moment they are told. What is drawn of the wave is where it is: its front is the server's.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local coreBlocks = require(script.Parent.coreBlocks)
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantGround = require(script.Parent.coreGiantGround)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreSafe = require(script.Parent.coreSafe)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBurst = require(script.Parent.shatteredBurst)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)

local shatteredCollapse = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis
-- His core's own light.
local GOLD, AMBER = Color3.fromRGB(255, 240, 198), Color3.fromRGB(255, 176, 74)

local Tune = table.freeze({
	-- Bricks torn loose: so many a second at the pull's start and at its end, from this far out, of these sizes.
	LOOSE_FROM = 30,
	LOOSE_TO = 85,
	LOOSE_MOST = 120,
	NEAR = 16,
	FAR = 62,
	SIZES = table.freeze({ Vector3.new(2, 2, 2), Vector3.new(2, 2, 4), Vector3.new(4, 2, 4), Vector3.new(2, 1.6, 2) }),
	-- One is worked loose for WORKS seconds, hops up HOP studs, and is dragged: this fast at once and so much more a second.
	WORKS = 0.22,
	HOP = 2.2,
	DRAG = 9,
	QUICKENS = 46,
	SWIRL = 0.55,
	-- The shell it hangs in round the core: how wide, drawn in to how wide by the end, how fast it turns.
	SHELL = 11.5,
	SHELL_IN = 7,
	TURNS = 2.4,
	-- With his hands shut on it, which are what is shot at, they go round under them: so far down, so wide, so high a band.
	UNDER = 11,
	UNDER_WIDE = 14,
	UNDER_IN = 10.5,
	UNDER_HIGH = 2,
	-- The last HUSH seconds before the slam nothing moves and nothing burns.
	HUSH = 0.3,
	-- Streaks along the ground from this many ways, how far out they are born, and how many a second from each at the end.
	WAYS = 10,
	STREAKS_AT = NumberRange.new(20, 46),
	STREAK_RATE = 7,
	DUST_RATE = 8,
	EMBER_RATE = 7,
	-- The view: how much darker by the hush, and the slam's own.
	DARK = -0.04,
	CONTRAST = 0.06,
	GREY = -0.1,
	-- The wave: cells of this many studs, up by HIGH as its front passes, falling at FALL, its front WIDE deep. Its inner edge is the pool's.
	-- Further out than BIG_FROM they are twice that.
	CELL = 4,
	BIG = 8,
	BIG_FROM = 24,
	HIGH = 5.4,
	-- The big ones go up by this share of that: a wall of them hid who stood behind it.
	BIG_HIGH = 0.6,
	THICK = 6,
	FALL = 58,
	RISES = 0.07,
	FROM = 14,
	-- The ground his wave leaves alone is told from here on: past his pool.
	GAP_FROM = 15.5,
	OWN = 0.3,
	-- Cells read ahead a frame, and the share of them that rise in a wave out to 60 (it is four times the floor).
	A_FRAME = 9,
	WIDE_SHARE = 0.75,
	-- Light and dust thrown on its front, at its own speed.
	FRONT_WAYS = 30,
})

type TLoose = {
	Block: coreBlocks.TBlock,
	-- Worked loose from this clock on; then on its way; then in the shell.
	From: number,
	State: "Works" | "Dragged" | "Hangs",
	At: Vector3,
	Speed: number,
	Turn: CFrame,
	Axis: Vector3,
	Spin: number,
	Angle: number,
	Tilt: number,
	Own: number,
}
type TSpot = {
	Cell: coreBlocks.TCell,
	Size: number,
	Far: number,
	Out: Vector3,
	High: number,
	Block: coreBlocks.TBlock?,
	Lean: number,
	Spin: number,
}
-- A gap in the wave: which way it lies (yaw in the world) and how many degrees of the round it is.
export type TGap = { Yaw: number, Angle: number }
type TPull = {
	Name: string,
	Core: () -> Vector3?,
	Ground: Vector3,
	From: number,
	SlamAt: number,
	Reach: number,
	Gaps: { TGap },
	RingSpeed: number,
	LooseDebt: number,
	Loose: { TLoose },
	Spots: { TSpot },
	-- What of the wave's floor has yet to be read.
	Unread: { { At: Vector3, Size: number } },
	IsHushed: boolean,
	SlammedAt: number?,
	-- When his pool is next drawn up.
	FrontAt: number,
	OnSlam: (() -> ())?,
	-- Only the wave: nothing is pulled in before it.
	IsWave: boolean,
	IsUnder: boolean,
}

local pull: TPull? = nil
local clock = 0
local random = Random.new()
local streaks: { ParticleEmitter } = {}
local dusts: { ParticleEmitter } = {}
local embers: ParticleEmitter? = nil
local hosts: { Attachment } = {}
local fronts: { { Glow: ParticleEmitter, Spark: ParticleEmitter, Lava: ParticleEmitter, Dust: ParticleEmitter, Way: Vector3 } } =
	{}
local frontPart: Part? = nil
local tint: ColorCorrectionEffect? = nil
local tinted, tintWants, tintRate = 0, 0, 4
local rate = -1

-- ============================== What runs along the ground ==============================

local function buildStreams()
	for index = 1, Tune.WAYS do
		local host = burstHost.New("ShatteredPull")
		hosts[index] = host
		-- Light dragged in low over the floor: thick, bright, gone before it slows.
		local streak = creatureFx.NewEmitter("PullStreak", SPRITES.BLOCK, host)
		streak.EmissionDirection = Enum.NormalId.Front
		streak.SpreadAngle = Vector2.new(9, 2)
		streak.Orientation = Enum.ParticleOrientation.VelocityParallel
		streak.Squash = numbers({ 0, -1.4, 0.4, -3, 1, -3.4 })
		streak.Lifetime = NumberRange.new(0.4, 0.62)
		streak.Speed = NumberRange.new(26, 40)
		-- It gains on the way: that is what a pull looks like.
		streak.Drag = -2.4
		streak.Size = numbers({ 0, 0.3, 0.35, 1.7, 1, 0.9 })
		streak.Color = ramp(VIOLET.Cool, VIOLET.Deep, VIOLET.Hue, VIOLET.Pale)
		streak.LightEmission = 0.6
		streak.Brightness = 1.6
		streaks[index] = streak
		local dust = creatureFx.NewEmitter("PullDust", SPRITES.PUFF, host)
		dust.EmissionDirection = Enum.NormalId.Front
		dust.SpreadAngle = Vector2.new(20, 3)
		dust.Lifetime = NumberRange.new(0.8, 1.2)
		dust.Speed = NumberRange.new(14, 22)
		dust.Drag = -1.1
		dust.Size = numbers({ 0, 1.6, 0.4, 4, 1, 2 })
		dust.Transparency = numbers({ 0, 1, 0.2, 0.3, 0.8, 0.45, 1, 1 })
		coreGiantLayers.Dusty(dust)
		dusts[index] = dust
	end
	-- What glows in the air and off the lava goes up into him.
	local part = dinoFx.HiddenPart("ShatteredPullBox", Vector3.new(44, 5, 44))
	part.Parent = Workspace.Terrain
	local ember = creatureFx.NewEmitter("PullEmbers", SPRITES.BLOCK, part)
	ember.EmissionDirection = Enum.NormalId.Top
	ember.Shape = Enum.ParticleEmitterShape.Sphere
	ember.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	ember.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	ember.SpreadAngle = Vector2.zero
	ember.Lifetime = NumberRange.new(0.5, 0.8)
	ember.Speed = NumberRange.new(20, 28)
	ember.Drag = -1.2
	ember.Size = numbers({ 0, 0, 0.3, 0.9, 1, 0.5 })
	ember.Color = coreGiantLayers.Ramps.Lava
	ember.LightEmission = 0.7
	ember.Brightness = 1.5
	embers = ember
end

local function boxOf(emitter: ParticleEmitter): Part
	return emitter.Parent :: Part
end

-- How hard it pulls now, 0 to 1, in a few steps.
local function setRates(hard: number)
	local step = math.round(hard * 8)
	if step == rate then return end
	rate = step
	local share = step / 8 * fxBudget.Share()
	for index, streak in streaks do
		streak.Rate = Tune.STREAK_RATE * share
		dusts[index].Rate = Tune.DUST_RATE * share
		streak.Enabled = share > 0
		dusts[index].Enabled = share > 0
	end
	local ember = embers
	if ember then
		ember.Rate = Tune.EMBER_RATE * 4 * share
		ember.Enabled = share > 0
	end
end

-- Whether `way` (level) lies in one of the gaps, at `far` out, with `slack` studs to spare inside its edge.
local function inGap(running: TPull, way: Vector3, far: number, slack: number): boolean
	for _, gap in running.Gaps do
		local ahead = Vector3.new(math.sin(gap.Yaw), 0, math.cos(gap.Yaw))
		local half = math.rad(gap.Angle) / 2
		if way:Dot(ahead) > 0 and math.acos(math.clamp(way:Dot(ahead), -1, 1)) < half + slack / far then return true end
	end
	return false
end

-- Each way's next place to be born at: another each time, so no two streaks run on one line.
local streamAt = 0
local function moveStreams(running: TPull, center: Vector3)
	if clock < streamAt then return end
	streamAt = clock + 0.12
	for index, host in hosts do
		local turn = (index + random:NextNumber(-0.45, 0.45)) * 2 * math.pi / Tune.WAYS
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local far = random:NextNumber(Tune.STREAKS_AT.Min, Tune.STREAKS_AT.Max)
		local at = running.Ground + way * far
		local _, floor = coreGiantGround.At(at + UP * 3)
		if not floor then continue end
		burstHost.Place(host, CFrame.lookAlong(floor + UP * random:NextNumber(0.7, 2.4), -way + UP * 0.05))
	end
	local ember = embers
	if ember then boxOf(ember).CFrame = CFrame.new(center - UP * 4) end
end

-- ============================== The view ==============================

local function stepLook(dt: number)
	tinted += (tintWants - tinted) * (1 - math.exp(-tintRate * dt))
	local effect = tint
	if math.abs(tinted) < 0.01 and tintWants == 0 then
		tinted = 0
		if effect and effect.Enabled then effect.Enabled = false end
	else
		if not effect then
			effect = Instance.new("ColorCorrectionEffect")
			effect.Name = "ShatteredPull"
			effect.Parent = Lighting
			tint = effect
		end
		if not effect.Enabled then effect.Enabled = true end
		effect.Brightness = Tune.DARK * tinted
		effect.Contrast = Tune.CONTRAST * tinted
		effect.Saturation = Tune.GREY * tinted
	end
end

-- ============================== The bricks ==============================

local function tearLoose(running: TPull)
	local turn = random:NextNumber(0, 2 * math.pi)
	local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
	local far = Tune.NEAR + (Tune.FAR - Tune.NEAR) * math.sqrt(random:NextNumber())
	if #running.Gaps > 0 and inGap(running, way, far, 1) then return end
	local size = Tune.SIZES[random:NextInteger(1, #Tune.SIZES)]
	local at = coreBlocks.Snap(running.Ground + way * far, 2)
	local cell = coreBlocks.Read(at)
	if not cell or math.abs(cell.At.Y - running.Ground.Y) > 8 then return end
	cell.Color = coreBlocks.Toned(cell.Color, 0.26)
	local block = coreBlocks.Take(cell, size)
	if not block then return end
	coreBlocks.Place(block, block.Rest)
	table.insert(running.Loose, {
		Block = block,
		From = clock,
		State = "Works",
		At = block.Rest.Position,
		Speed = Tune.DRAG * random:NextNumber(0.7, 1.3),
		Turn = CFrame.identity,
		Axis = (UP:Cross(-way) + random:NextUnitVector() * 0.5).Unit,
		Spin = random:NextNumber(3, 8),
		Angle = random:NextNumber(0, 6.28),
		Tilt = random:NextNumber(-1, 1),
		Own = random:NextNumber(),
	})
	shatteredBurst.Throw(cell.At + UP * 0.4, UP, { { "Grit", 3 }, { "Dust", 1 } })
end

-- Where a brick hangs round the core: a shell that turns, drawn in as the slam nears.
local function shellAt(running: TPull, loose: TLoose, center: Vector3): Vector3
	local u = math.clamp((clock - running.From) / (running.SlamAt - running.From), 0, 1)
	local angle = loose.Angle + (clock - running.From) * Tune.TURNS * (0.7 + 0.6 * loose.Own)
	if running.IsUnder then
		local ring = Tune.UNDER_WIDE + (Tune.UNDER_IN - Tune.UNDER_WIDE) * u * u + loose.Own * 2.2
		return center
			+ Vector3.new(math.cos(angle) * ring, loose.Tilt * Tune.UNDER_HIGH - Tune.UNDER, math.sin(angle) * ring)
	end
	local wide = Tune.SHELL + (Tune.SHELL_IN - Tune.SHELL) * u * u + loose.Own * 2.2
	local level = math.sqrt(math.max(1 - loose.Tilt * loose.Tilt * 0.7, 0))
	return center + Vector3.new(math.cos(angle) * wide * level, loose.Tilt * wide * 0.8, math.sin(angle) * wide * level)
end

local function stepLoose(running: TPull, dt: number, center: Vector3)
	local isHushed = running.IsHushed
	for index = #running.Loose, 1, -1 do
		local loose = running.Loose[index]
		local block = loose.Block
		local age = clock - loose.From
		if loose.State == "Works" then
			local u = age / Tune.WORKS
			if u < 1 then
				-- Rocked loose where it lies, then out.
				local rock = math.sin(age * 62) * 0.09 * u
				coreBlocks.Place(
					block,
					CFrame.new(loose.At + UP * (0.7 * u * u)) * CFrame.fromAxisAngle(loose.Axis, rock)
				)
				continue
			end
			loose.State = "Dragged"
			loose.At += UP * 0.7
			loose.From = clock
		end
		if isHushed then continue end
		loose.Turn = CFrame.fromAxisAngle(loose.Axis, loose.Spin * dt) * loose.Turn
		if loose.State == "Dragged" then
			loose.Speed += Tune.QUICKENS * dt
			local goal = shellAt(running, loose, center)
			local to = goal - loose.At
			local flat = to * Vector3.new(1, 0, 1)
			local step = loose.Speed * dt
			if to.Magnitude <= math.max(step, 1.5) then
				loose.State = "Hangs"
				loose.At = goal
				loose.Spin *= 0.5
			else
				-- Along the ground at first, hopping, then up to him the nearer it is.
				local lift = math.clamp(1 - (flat.Magnitude - 8) / 24, 0, 1)
				local way = (flat.Unit + UP * (to.Y / math.max(flat.Magnitude, 4)) * lift).Unit
				local side = Vector3.new(-flat.Z, 0, flat.X).Unit * Tune.SWIRL * lift
				loose.At += (way + side).Unit * step
				local low = running.Ground.Y
					+ block.Size.Y / 2
					+ Tune.HOP * math.abs(math.sin(age * 5 + loose.Angle)) * (1 - lift)
				if lift < 1 and loose.At.Y < low then loose.At = Vector3.new(loose.At.X, low, loose.At.Z) end
			end
		else
			local goal = shellAt(running, loose, center)
			loose.At += (goal - loose.At) * (1 - math.exp(-16 * dt))
		end
		coreBlocks.Place(block, CFrame.new(loose.At) * loose.Turn)
	end
end

-- ============================== The wave ==============================

-- The floor's cells the wave will lift, nearest first, to be read a few a frame.
local function planWave(running: TPull)
	local reach = running.Reach
	local share = (if reach > 40 then Tune.WIDE_SHARE else 1) * math.max(fxBudget.Share(), 0.35)
	local list: { { At: Vector3, Size: number } } = {}
	local ground = running.Ground
	for _, cell in { Tune.CELL, Tune.BIG } do
		local from = if cell == Tune.CELL then Tune.FROM else Tune.BIG_FROM + cell / 2
		local to = if cell == Tune.CELL then Tune.BIG_FROM + 1 else reach - cell / 2 + 1
		local count = math.ceil(to / cell)
		for ix = -count, count do
			for iz = -count, count do
				local spot = coreBlocks.Snap(ground + Vector3.new(ix * cell, 0, iz * cell), cell)
				local off = (spot - ground) * Vector3.new(1, 0, 1)
				local far = off.Magnitude
				if far < from or far > to then continue end
				if inGap(running, off.Unit, far, cell / 2 - 0.4) then continue end
				-- All of its last ring: where it ends is what has to be read.
				if far < to - cell and random:NextNumber() > share then continue end
				table.insert(list, { At = spot, Size = cell })
			end
		end
	end
	table.sort(list, function(a, b)
		return (a.At - ground).Magnitude > (b.At - ground).Magnitude
	end)
	running.Unread = list
end

local function readWave(running: TPull)
	for _ = 1, Tune.A_FRAME do
		local ahead = table.remove(running.Unread)
		if not ahead then return end
		local spot = ahead.At
		local cell = coreBlocks.Read(spot)
		if not cell or math.abs(cell.At.Y - running.Ground.Y) > 7 then continue end
		cell.Color = coreBlocks.Toned(cell.Color, 0.09)
		local off = (spot - running.Ground) * Vector3.new(1, 0, 1)
		table.insert(running.Spots, {
			Cell = cell,
			Size = ahead.Size,
			Far = off.Magnitude,
			Out = off.Unit,
			High = Tune.HIGH
				* (if ahead.Size == Tune.BIG then Tune.BIG_HIGH else 1)
				* (1 + Tune.OWN * random:NextNumber(-1, 1)),
			Block = nil,
			Lean = random:NextNumber(0.25, 0.6),
			Spin = random:NextNumber(-0.25, 0.25),
		})
	end
end

local function buildFronts()
	local part = dinoFx.HiddenPart("ShatteredFront", Vector3.one * 0.2)
	frontPart = part
	for index = 1, Tune.FRONT_WAYS do
		local turn = index / Tune.FRONT_WAYS * 2 * math.pi
		local way = Vector3.new(math.sin(turn), 0, math.cos(turn))
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.lookAlong(way * Tune.FROM + UP * 1.2, way + UP * 0.02)
		at.Parent = part
		local function layer(name: string, sprite: string): ParticleEmitter
			local emitter = creatureFx.NewEmitter(name, sprite, at)
			emitter.EmissionDirection = Enum.NormalId.Front
			return emitter
		end
		-- At the wave's own speed with nothing to slow them: they are its front all the way out, a step before the blocks.
		local glow = layer("FrontGlow", SPRITES.SOFT)
		glow.SpreadAngle = Vector2.new(150 / Tune.FRONT_WAYS, 0)
		glow.Size = numbers({ 0, 5, 0.3, 9, 1, 7 })
		glow.Squash = NumberSequence.new(-0.9)
		glow.Transparency = numbers({ 0, 1, 0.1, 0.9, 0.28, 0.68, 0.7, 0.8, 1, 1 })
		glow.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		glow.LightEmission = 1
		glow.Brightness = 1.4
		local spark = layer("FrontSpark", SPRITES.BLOCK)
		spark.SpreadAngle = Vector2.new(240 / Tune.FRONT_WAYS, 5)
		spark.Orientation = Enum.ParticleOrientation.VelocityParallel
		spark.Squash = NumberSequence.new(-1.6)
		spark.Size = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.9, 0.3),
			NumberSequenceKeypoint.new(0.2, 1.5, 0.6),
			NumberSequenceKeypoint.new(0.8, 1.2, 0.5),
			NumberSequenceKeypoint.new(1, 0),
		})
		spark.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
		spark.LightEmission = 0.85
		spark.Brightness = 1.8
		-- His pool's lava, off the crest and down behind it.
		local lava = layer("FrontLava", SPRITES.BLOCK)
		lava.SpreadAngle = Vector2.new(300 / Tune.FRONT_WAYS, 12)
		lava.Acceleration = Vector3.new(0, -46, 0)
		lava.Size = numbers({ 0, 1.5, 0.6, 1.3, 1, 0.5 })
		lava.Color = coreGiantLayers.Ramps.Lava
		lava.LightEmission = 0.6
		lava.Brightness = 1.6
		local dust = layer("FrontDust", SPRITES.PUFF)
		dust.SpreadAngle = Vector2.new(180 / Tune.FRONT_WAYS, 4)
		dust.Size = numbers({ 0, 1.4, 0.3, 3.4, 1, 4.6 })
		dust.Transparency = numbers({ 0, 0.3, 0.6, 0.45, 1, 1 })
		coreGiantLayers.Dusty(dust)
		table.insert(fronts, { Glow = glow, Spark = spark, Lava = lava, Dust = dust, Way = way })
	end
	part.Parent = Workspace.Terrain
end

-- The slam's own light, out between his pieces as they meet: the layers of the Molten Giant's strikes (deepLayers) in the core's gold, grown to him.
local slamLight, warmSlam = dinoFx.NewThrower("ShatteredSlam", 2, function(layer)
	-- The core seen for one instant between his pieces as they shut, and its halo after it.
	for name, look in
		{
			Flare = { 0.16, { 0, 22, 0.35, 32, 1, 24 }, 0.35, ramp(GOLD, AMBER), 6 },
			Halo = { 0.5, { 0, 30, 1, 46 }, 0.62, ramp(AMBER, VIOLET.Hue, VIOLET.Deep), -1 },
		} :: { [string]: { any } }
	do
		layer(name, SPRITES.SOFT, function(emitter)
			emitter.Lifetime = NumberRange.new(look[1])
			emitter.Speed = NumberRange.new(0)
			emitter.Size = numbers(look[2])
			emitter.Transparency = numbers({ 0, look[3], 0.5, look[3] + 0.18, 1, 1 })
			emitter.ZOffset = look[5]
			emitter.Color = look[4]
			emitter.LightEmission = 1
			emitter.Brightness = 1.5
		end)
	end
	for name, isDark in { Bars = false, ShadeBars = true } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
			emitter.Squash = numbers({ 0, -3.7, 1, -3 })
			emitter.Lifetime = NumberRange.new(0.08, 0.13)
			emitter.Speed = NumberRange.new(150, 260)
			emitter.Drag = 9
			emitter.Size = numbers({ 0, 2.6, 1, 0.9 })
			-- He is as wide as the light: it is seen past his plates.
			emitter.ZOffset = if isDark then 7 else 8
			emitter.Color = if isDark then ramp(VIOLET.Deep, VIOLET.Cool) else ramp(GOLD, AMBER)
			emitter.LightEmission = if isDark then 0 else 1
			emitter.Brightness = if isDark then 1 else 1.8
		end)
	end
	layer("Shards", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -2.5, 1, -1.2 })
		emitter.Lifetime = NumberRange.new(0.34, 0.6)
		emitter.Speed = NumberRange.new(80, 150)
		emitter.Drag = 1.8
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 2.1, 0.6, 1.5, 1, 0.2 })
		emitter.ZOffset = 6
		emitter.Color = ramp(GOLD, AMBER, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
		emitter.LightEmission = 0.8
		emitter.Brightness = 1.6
	end)
	-- The body of it, in every size, a third of it dark; and what goes off after it.
	for name, isDark in { Body = false, BodyShade = true } do
		layer(name, SPRITES.BLOCK, function(emitter)
			emitter.SpreadAngle = Vector2.new(180, 180)
			emitter.Lifetime = NumberRange.new(0.6, 1.1)
			emitter.Speed = NumberRange.new(40, 120)
			emitter.Drag = 4.4
			emitter.Acceleration = Vector3.new(0, -22, 0)
			emitter.Size = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 2.2, 1),
				NumberSequenceKeypoint.new(0.7, 1.9, 0.9),
				NumberSequenceKeypoint.new(1, 0),
			})
			emitter.ZOffset = if isDark then 4 else 5
			emitter.Color = if isDark
				then ramp(VIOLET.Deep, VIOLET.Cool)
				else ramp(GOLD, VIOLET.Pale, VIOLET.Hue, VIOLET.Deep, VIOLET.Cool)
			emitter.LightEmission = if isDark then 0 else 0.4
			emitter.Brightness = if isDark then 1 else 1.4
		end)
	end
	layer("Pops", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.6, 0.95)
		emitter.Speed = NumberRange.new(60, 110)
		emitter.Drag = 4
		emitter.Size = numbers({ 0, 0, 0.38, 0, 0.45, 3.6, 0.8, 2.2, 1, 0 })
		emitter.ZOffset = 5
		emitter.Color = ramp(GOLD, GOLD, VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 0.5
	end)
	layer("Dust", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.8, 1.3)
		emitter.Speed = NumberRange.new(26, 60)
		emitter.Drag = 4
		emitter.Size = numbers({ 0, 3, 0.3, 7, 1, 10 })
		emitter.Transparency = numbers({ 0, 0.4, 0.5, 0.65, 1, 1 })
		coreGiantLayers.Dusty(emitter)
	end)
end, 1)

-- The light and the lava that run ahead of the blocks, all round but in the gaps.
local function sendFront(running: TPull)
	if #fronts == 0 then buildFronts() end
	local part = frontPart
	if part then part.CFrame = CFrame.new(running.Ground) end
	local life = (running.Reach - Tune.FROM) / running.RingSpeed
	for _, front in fronts do
		if inGap(running, front.Way, Tune.FROM + 6, 4) then continue end
		local function along(emitter: ParticleEmitter, least: number, most: number, count: number)
			emitter.Speed = NumberRange.new(running.RingSpeed * least, running.RingSpeed * most)
			emitter.Lifetime = NumberRange.new(life / most * 0.97, life / most)
			fxBudget.Emit(emitter, count, running.Ground)
		end
		along(front.Glow, 1.06, 1.06, 1)
		along(front.Spark, 1, 1.07, 4)
		along(front.Lava, 0.7, 1.05, 3)
		along(front.Dust, 0.8, 0.92, 2)
	end
end

-- The core flares between his pieces and all of its light is let go: a slam's, or his coming apart. `ground`: the floor under it.
function shatteredCollapse.Blast(center: Vector3, ground: Vector3)
	local throw = shatteredBurst.Throw
	throw(center, UP, { { "FireCore", 1 } })
	slamLight(center, UP, {
		{ "Flare", 1 },
		{ "Halo", 1 },
		{ "Bars", 10 },
		{ "ShadeBars", 5 },
		{ "Body", 20 },
		{ "BodyShade", 10 },
		{ "Pops", 9 },
	})
	shatteredBinds.Spark("Body")
	creatureFx.Later(0.04, function()
		slamLight(center, UP, { { "Shards", 16 }, { "Dust", 8 } })
		throw(center, UP, { { "FireStreaks", 8 }, { "Violet", 10 }, { "Glints", 16 } })
	end)
	shatteredBurst.Splash(ground, 13, 44)
	coreGiantFx.Flash(center - UP * 6, 0.7, 80, 0.6)
	creatureFx.Shake(ground, 3.4, 150)
end

local function slam(running: TPull, center: Vector3)
	running.SlammedAt = clock
	running.IsHushed = false
	setRates(0)
	-- Over bright for a moment, never white.
	tinted, tintWants, tintRate = -0.7, 0, 6
	-- The shell thrown out, every brick of it.
	for _, loose in running.Loose do
		if loose.State == "Hangs" or (loose.At - center).Magnitude < 20 then
			local out = (loose.At - center) * Vector3.new(1, 0.3, 1)
			-- Lit through by what they hung round.
			loose.Block.Part.Color = loose.Block.Cell.Color:Lerp(AMBER, random:NextNumber(0.1, 0.35))
			local way = if out.Magnitude > 0.1 then out.Unit else random:NextUnitVector()
			coreBlocks.Throw(
				loose.Block,
				way * random:NextNumber(62, 128) + UP * random:NextNumber(2, 38),
				random:NextNumber(6, 14)
			)
		else
			coreBlocks.Throw(loose.Block, UP * random:NextNumber(2, 14), 4)
		end
	end
	table.clear(running.Loose)

	shatteredCollapse.Blast(center, running.Ground)
	sendFront(running)
	if running.OnSlam then running.OnSlam() end
end

-- True once all of it is down again.
local function stepWave(running: TPull): boolean
	local since = clock - (running.SlammedAt or clock)
	local isOver = true
	for index = #running.Spots, 1, -1 do
		local spot = running.Spots[index]
		local age = since - (spot.Far - Tune.FROM) / running.RingSpeed
		if age < 0 then
			isOver = false
			continue
		end
		local block = spot.Block
		if not block then
			block = coreBlocks.Take(spot.Cell, Vector3.new(spot.Size, Tune.THICK, spot.Size))
			if not block then
				table.remove(running.Spots, index)
				continue
			end
			spot.Block = block
		end
		-- Up at once as the front is under it, over, and down with its own weight.
		local high
		local air = math.sqrt(2 * spot.High / Tune.FALL)
		if age < Tune.RISES then
			high = spot.High * (1 - (1 - age / Tune.RISES) ^ 2)
		else
			local fallen = age - Tune.RISES
			high = spot.High - 0.5 * Tune.FALL * fallen * fallen
			if fallen > air then
				local hop = (fallen - air) / (air * 0.7)
				high = if hop < 1 then spot.High * 0.5 * hop * (1 - hop) else 0
				if hop >= 1 then
					coreBlocks.Free(block)
					table.remove(running.Spots, index)
					continue
				end
			end
		end
		isOver = false
		local lean = spot.Lean * high / spot.High
		coreBlocks.Place(
			block,
			CFrame.new(block.Rest.Position + UP * high)
				* CFrame.fromAxisAngle(UP:Cross(spot.Out), lean)
				* CFrame.Angles(0, spot.Spin * high / spot.High, 0)
		)
	end
	return isOver
end

-- ============================== Public ==============================

-- He pulls from now until `seconds`, then slams: a wave out to `reach` at `ringSpeed` studs a second from his pool's edge. `core` says where his core
-- is, `ground` is the floor's height under it. `gaps`: where nobody is struck (yaw in the world, how many degrees). `onSlam` on the frame it lands.
function shatteredCollapse.Begin(
	core: () -> Vector3?,
	ground: Vector3,
	seconds: number,
	reach: number,
	ringSpeed: number,
	gaps: { TGap }?,
	onSlam: (() -> ())?,
	isUnder: boolean?
)
	shatteredCollapse.LetGo()
	if #hosts == 0 then buildStreams() end
	local made: TPull = {
		Name = "Collapse",
		Core = core,
		Ground = ground,
		From = clock,
		SlamAt = clock + seconds,
		Reach = reach,
		Gaps = {},
		RingSpeed = ringSpeed,
		LooseDebt = 0,
		Loose = {},
		Spots = {},
		Unread = {},
		IsHushed = false,
		SlammedAt = nil,
		FrontAt = 0,
		OnSlam = onSlam,
		IsUnder = isUnder == true,
		IsWave = false,
	}
	pull = made
	if gaps then shatteredCollapse.Gaps(gaps) end
	planWave(made)
	if seconds > 2.5 then creatureFx.Shake(ground, 0.8, 120) end
end

-- The wave alone, out of `ground` in `seconds`: the floor it lifts is looked at until then.
function shatteredCollapse.Wave(ground: Vector3, seconds: number, reach: number, ringSpeed: number)
	shatteredCollapse.Begin(function()
		return ground
	end, ground, seconds, reach, ringSpeed)
	if pull then pull.IsWave = true end
end

-- Where the wave will leave the floor alone, told while he pulls: coreSafe's ground from his pool's edge to past its reach, full as he slams.
-- `seconds`: until he slams, as the server has it (nil: as it was begun).
function shatteredCollapse.Gaps(gaps: { TGap }, seconds: number?)
	local running = pull
	if not running or running.SlammedAt then return end
	if seconds then running.SlamAt = clock + seconds end
	running.Gaps = gaps
	-- Of the floor that was looked at already, what lies in one stays down.
	for index = #running.Spots, 1, -1 do
		local spot = running.Spots[index]
		if inGap(running, spot.Out, spot.Far, spot.Size / 2 - 0.4) then table.remove(running.Spots, index) end
	end
	for index = #running.Unread, 1, -1 do
		local off = (running.Unread[index].At - running.Ground) * Vector3.new(1, 0, 1)
		if inGap(running, off.Unit, off.Magnitude, running.Unread[index].Size / 2 - 0.4) then
			table.remove(running.Unread, index)
		end
	end
	for index, gap in gaps do
		local wide = 2 * math.tan(math.rad(gap.Angle) / 2)
		coreSafe.Show(
			`ShatteredGap{index}`,
			{
				Kind = "Wedge",
				Long = running.Reach - Tune.GAP_FROM + 2,
				Near = wide * Tune.GAP_FROM,
				Far = wide * (running.Reach + 2),
			},
			CFrame.new(running.Ground) * CFrame.Angles(0, gap.Yaw, 0) * CFrame.new(0, 0, Tune.GAP_FROM),
			running.SlamAt - clock + (running.Reach - Tune.FROM) / running.RingSpeed,
			running.SlamAt - clock
		)
	end
end

-- How hard loose things are pulled now (0 to 1) and where to, for what others own: coins, shards, bodies that lie.
function shatteredCollapse.Pull(): (number, Vector3?)
	local running = pull
	if not running or running.SlammedAt or running.IsHushed then return 0, nil end
	return math.clamp((clock - running.From) / (running.SlamAt - running.From), 0.25, 1), running.Core()
end

-- He was broken off it: what hangs round him drops.
function shatteredCollapse.LetGo()
	local running = pull
	if not running then return end
	pull = nil
	setRates(0)
	tintWants, tintRate = 0, 5
	for _, loose in running.Loose do
		coreBlocks.Throw(loose.Block, UP * random:NextNumber(0, 6), 3)
	end
	for _, spot in running.Spots do
		if spot.Block then coreBlocks.Free(spot.Block) end
	end
	for index in running.Gaps do
		coreSafe.Hide(`ShatteredGap{index}`)
	end
end

shatteredCollapse.Clear = shatteredCollapse.LetGo

-- What it is made of, built ahead of the fight, a piece a call: true once it is.
function shatteredCollapse.Warm(): boolean
	if #hosts == 0 then
		buildStreams()
		return false
	end
	if #fronts == 0 then
		buildFronts()
		return false
	end
	return (warmSlam :: () -> boolean)() and coreBlocks.Warm(260)
end

-- Once a frame, `dt` of the enemies' time; coreBlocks.Step and coreSafe.Step after it.
function shatteredCollapse.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	local running = pull
	local center = if running then running.Core() else nil
	stepLook(dt)
	if not running then return end
	if running.SlammedAt then
		if stepWave(running) then pull = nil end
		return
	end
	if not center then
		shatteredCollapse.LetGo()
		return
	end
	readWave(running)
	if running.IsWave then
		if clock >= running.SlamAt then
			running.SlammedAt = clock
			sendFront(running)
		end
		return
	end
	local u = math.clamp((clock - running.From) / (running.SlamAt - running.From), 0, 1)
	if clock >= running.SlamAt then
		slam(running, center)
		return
	end
	if running.SlamAt - clock <= Tune.HUSH then
		if not running.IsHushed then
			-- All of it stops where it is.
			running.IsHushed = true
			setRates(0)
			tintWants, tintRate = 1.35, 14
		end
		return
	end
	tintWants, tintRate = 0.25 + 0.75 * u, 3
	setRates(0.35 + 0.65 * u)
	-- His own pool goes up into him with the rest.
	if clock >= running.FrontAt then
		running.FrontAt = clock + 0.16 - 0.08 * u
		coreGiantFx.Gulp(center - UP * 3, running.Ground.Y)
		if random:NextNumber() < 0.35 then shatteredBurst.Splash(running.Ground, 9, 6) end
	end
	moveStreams(running, center)
	running.LooseDebt += (Tune.LOOSE_FROM + (Tune.LOOSE_TO - Tune.LOOSE_FROM) * u) * math.max(fxBudget.Share(), 0.3) * dt
	while running.LooseDebt >= 1 do
		running.LooseDebt -= 1
		if #running.Loose < Tune.LOOSE_MOST then tearLoose(running) end
	end
	stepLoose(running, dt, center)
end

-- Whether he is pulling now.
function shatteredCollapse.IsOn(): boolean
	return pull ~= nil and not pull.SlammedAt
end

return shatteredCollapse
