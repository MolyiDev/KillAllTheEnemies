-- A drill's own look over what it borrows from the meteor shower and the upgrade pod (their fall, landing zone, crater
-- and lift-off: meteorFx, upgradePodFx), in the house look (VFX.md 30, 51, 68): dirt and grit thrown up out of its hole
-- as it digs and dust rolling off it, a dark puff out of a stack on each chug of its motor, a ring of dirt as it breaks
-- the ground, dust under a claw as a leg stomps down, sparks flying where a monster bites it, black smoke off it as it
-- is hurt, a geyser of what it digs for out of its hole, and its spoil thrown off its sides as stud bricks. Built in
-- code from the house sprites, no place instance. One kit a drill (New), in its size and its ore's colours: the Gem
-- Drill's is gemDrillFx, the mission's megaDrillShow's.
local Workspace = game:GetService("Workspace")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)

local drillFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis
local EARTH = table.freeze({
	Light = Color3.fromRGB(176, 140, 98),
	Hue = Color3.fromRGB(122, 88, 56),
	Deep = Color3.fromRGB(64, 44, 30),
})
local EARTH_DUST = Color3.fromRGB(176, 166, 150)
local Gold = table.freeze({
	Pale = Color3.fromRGB(255, 244, 196),
	Hue = Color3.fromRGB(255, 196, 60),
	Deep = Color3.fromRGB(176, 96, 20),
})
local Spark = table.freeze({
	Hue = Color3.fromRGB(255, 176, 60),
	Deep = Color3.fromRGB(196, 66, 16),
})
local Smoke = table.freeze({
	Soot = Color3.fromRGB(28, 26, 30),
	Grey = Color3.fromRGB(84, 82, 86),
})

type TKit = { Anchor: Attachment, Bursts: { [string]: ParticleEmitter } }

-- What runs on it: a flat part as wide as its skid at its foot (dirt fanned out round it and dust: out of the middle
-- they would fly up inside its housing) and one at its middle (smoke), each placed when it moves.
export type TRunner = {
	Hole: Part,
	Body: Part,
	Dirt: ParticleEmitter,
	Dust: ParticleEmitter,
	Smoke: ParticleEmitter,
}

-- One drill's kit: the name its parts go by, how many times its file it is drawn, what it digs for (pale to dark), and
-- how many times a spoil brick's size.
export type TSpec = {
	Name: string,
	Scale: number,
	Ore: { Pale: Color3, Hue: Color3, Deep: Color3, Dark: Color3 },
	Bricks: number,
	-- How far its blasts reach (Blast, Flare, NewFire, NewGeyser, Weld), and its weld's colour: none for a drill with no
	-- blasts of its own.
	Blast: number?,
	Weld: Color3?,
}

-- A fire burning on it, and its geyser.
export type TFire = { Part: Part, Tongue: ParticleEmitter, Shade: ParticleEmitter, Soot: ParticleEmitter }
export type TGeyser = { Part: Part, Spout: ParticleEmitter, Deep: ParticleEmitter }

function drillFx.New(spec: TSpec)
	-- The drill is drawn this many times its file: what it throws off its own size (dust, smoke, dirt, its geyser, its
	-- spoil) grows with it; sparks and grit are a bite's size and stay.
	local SCALE = spec.Scale
	local Gem = spec.Ore
	local kitFx = {}
	-- What it digs in, the dig's earth until SetRock says otherwise.
	local Dirt = table.clone(EARTH)
	local DUST = EARTH_DUST
	local isRock = false

	local Tune = table.freeze({
		-- Out round its skid (this wide) as it digs, at most this many a second (times how hard it digs).
		SKID = 8 * SCALE,
		DIRT_RATE = 30,
		DUST_RATE = 7,
		-- Black smoke off it at most this many a second (times how hurt it is).
		SMOKE_RATE = 20,
		CHUG = table.freeze({ Exhaust = 3 }),
		STOMP = table.freeze({ Dust = 7, Grit = 6 }),
		BREAK = table.freeze({ Dust = 16, Grit = 22, DirtRing = 1, Chunks = 14 }),
		BITE = table.freeze({ Sparks = 7, SparkFlash = 1 }),
		VEIN = table.freeze({ Flash = 1, GemSpout = 34, Glints = 14, VeinRing = 1, Rays = 10, Chunks = 10 }),
		JACKPOT = table.freeze({
			Flash = 1,
			GemSpout = 46,
			GoldSpout = 30,
			Glints = 30,
			VeinRing = 1,
			Rays = 18,
			Chunks = 16,
		}),
		WRECK = table.freeze({ Sparks = 30, SparkFlash = 1, Smoke = 14 }),
		-- Its spoil: stud bricks of dirt thrown off its skid's edge (SPOIL_EDGE out from its middle, SPOIL_UP over its
		-- foot) out at SPOIL_OUT and up at SPOIL_LIFT studs a second, arcing over the crowd round it and landing about 11 to
		-- 21 studs off; at most SPOIL_PIECES out at once, a landing heard at most every SPOIL_HEARD seconds (it throws all
		-- the time). A heave throws them out HEAVE_SPEED times as fast, with grit.
		SPOIL_PIECES = 32,
		SPOIL_EDGE = 3.2 * SCALE,
		SPOIL_UP = 1.2 * SCALE,
		SPOIL_OUT = NumberRange.new(8 * SCALE, 15 * SCALE),
		SPOIL_LIFT = NumberRange.new(22, 34),
		SPOIL_HEARD = 0.3,
		HEAVE_SPEED = 1.35,
		HEAVE = table.freeze({ Grit = 5, Dust = 2 }),
		ROOF = table.freeze({ RoofGrit = 7, RoofPuff = 1 }),
		ROLL = table.freeze({ Roll = 30, Grit = 16 }),
		-- The most places its bursts are thrown from in one frame.
		COPIES = 9,
		-- A blast (spec.Blast's): the house fire's ball and its dark twin, and the explosion's glow round it (VFX.md 51).
		BLAST = table.freeze({
			FireBall = 16,
			FireShade = 8,
			BlastGlow = 1,
			BlastRays = 10,
			Streaks = 14,
			Pops = 6,
			BlastGlints = 10,
			Soot = 5,
		}),
		-- A fire burning on it, its fire and its soot a second.
		FIRE_RATE = 26,
		SOOT_RATE = 6,
		-- Its geyser, a second.
		GEYSER_RATE = 130,
	})

	local kits: { TKit } = {}
	-- Where each copy was thrown from this frame.
	local takenAt: { [number]: Vector3 } = {}
	local folder: Folder? = nil
	local particles = scaledEmitters.New()
	local spoil = thrownPieces.NewPool(`{spec.Name}Spoil`, Tune.SPOIL_PIECES)
	local spoilTemplates: { BasePart } = {}
	local spoilHeardAt = -math.huge
	local random = Random.new()
	-- Light more than dark: on a dark floor and among the crater's rocks a deep brick is lost.
	local SPOIL_DIRT = { Dirt.Light, Dirt.Light, Dirt.Hue, Dirt.Hue, Dirt.Deep }
	local SPOIL_GEM = { Gem.Pale, Gem.Hue, Gem.Deep }

	-- Each brick is heard where it first comes down, but not one after another: it throws all the time.
	spoil.Landed = function(position: Vector3, bounces: number)
		if bounces ~= 1 then return end
		local now = os.clock()
		if now - spoilHeardAt < Tune.SPOIL_HEARD then return end
		spoilHeardAt = now
		thrownPieces.BrickLanded(position, bounces)
	end

	local function numbers(points: { number }): NumberSequence
		local keys = table.create(#points // 2)
		for i = 1, #points, 2 do
			keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
		end
		return NumberSequence.new(keys)
	end

	-- A size over a particle's life (`numbers`'), grown with the drill.
	local function sized(points: { number }): NumberSequence
		local grown = table.clone(points)
		for i = 2, #grown, 2 do
			grown[i] *= SCALE
		end
		return numbers(grown)
	end

	local function colors(...: Color3): ColorSequence
		local list = { ... }
		local keys = table.create(#list)
		for i, color in list do
			keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
		end
		return ColorSequence.new(keys)
	end

	local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
		local emitter = Instance.new("ParticleEmitter")
		emitter.Name = name
		emitter.Texture = texture
		if texture == Sprites.BLOCK then voxels.Dress(emitter) end
		if texture == Sprites.PUFF then houseFire.Sheet(emitter) end
		emitter.LightInfluence = 0
		emitter.Rate = 0
		emitter.Enabled = false
		emitter.Rotation = NumberRange.new(0)
		emitter.SpreadAngle = Vector2.new(180, 180)
		scaledEmitters.Add(particles, emitter)
		emitter.Parent = parent
		return emitter
	end

	local function newPart(name: string): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = Vector3.one
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		return part
	end

	-- It digs in `rock` (a cave's floor): what it throws is that rock. Before anything of it is thrown.
	function kitFx.SetRock(rock: Color3)
		isRock = true
		Dirt.Light = rock:Lerp(WHITE, 0.1)
		Dirt.Hue = rock
		Dirt.Deep = rock:Lerp(Color3.new(), 0.45)
		DUST = rock:Lerp(WHITE, 0.2)
		SPOIL_DIRT = { Dirt.Light, Dirt.Light, Dirt.Hue, Dirt.Hue, Dirt.Deep }
	end

	-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
	function kitFx.Folder(): Folder
		local found = folder
		if found and found.Parent then return found end
		local made = Instance.new("Folder")
		made.Name = `{spec.Name}Fx`
		made.Parent = Workspace
		folder = made
		return made
	end

	-- Dirt thrown up out of a hole: blocks of earth flung high and falling back, dark ones among them (VFX.md 68).
	local function dirtEmitter(name: string, parent: Instance): ParticleEmitter
		local dirt = newEmitter(name, Sprites.BLOCK, parent)
		dirt.EmissionDirection = Enum.NormalId.Top
		dirt.SpreadAngle = Vector2.new(35, 35)
		dirt.Lifetime = NumberRange.new(0.6, 1)
		dirt.Speed = NumberRange.new(14 * SCALE, 26 * SCALE)
		dirt.Drag = 0.6
		dirt.Acceleration = Vector3.new(0, -70, 0)
		dirt.Size = sized({ 0, 0.55, 1, 0.4 })
		dirt.Color = colors(Dirt.Light, Dirt.Hue, Dirt.Deep)
		dirt.LightInfluence = 1
		dirt.RotSpeed = NumberRange.new(0)
		return dirt
	end

	-- Dust off the floor: thrown flat and fast into drag, neutral, half solid at most.
	local function dustEmitter(name: string, parent: Instance): ParticleEmitter
		local dust = newEmitter(name, Sprites.PUFF, parent)
		dust.EmissionDirection = Enum.NormalId.Top
		dust.SpreadAngle = Vector2.new(80, 80)
		dust.Lifetime = NumberRange.new(0.6, 1.1)
		dust.Speed = NumberRange.new(6 * SCALE, 16 * SCALE)
		dust.Drag = 4
		dust.Acceleration = Vector3.new(0, 1, 0)
		dust.Size = sized({ 0, 1.6, 0.4, 3.6, 1, 4.8 })
		dust.Transparency = numbers({ 0, 0.35, 0.5, 0.55, 1, 1 })
		dust.Rotation = NumberRange.new(0, 360)
		dust.RotSpeed = NumberRange.new(-50, 50)
		dust.Color = ColorSequence.new(DUST)
		dust.LightInfluence = 1
		return dust
	end

	local function smokeEmitter(name: string, parent: Instance): ParticleEmitter
		local smoke = newEmitter(name, Sprites.PUFF, parent)
		smoke.EmissionDirection = Enum.NormalId.Top
		smoke.SpreadAngle = Vector2.new(25, 25)
		smoke.Lifetime = NumberRange.new(1.2, 2)
		smoke.Speed = NumberRange.new(3, 7)
		smoke.Drag = 1
		smoke.Acceleration = Vector3.new(0, 3, 0)
		smoke.Size = sized({ 0, 1.4, 0.3, 3, 1, 5.5 })
		smoke.Transparency = numbers({ 0, 0.15, 0.5, 0.4, 1, 1 })
		smoke.Rotation = NumberRange.new(0, 360)
		smoke.RotSpeed = NumberRange.new(-30, 30)
		smoke.Color = colors(Smoke.Soot, Smoke.Grey)
		smoke.LightInfluence = 0.6
		return smoke
	end

	-- A square frame laid along the floor, thrown open and gone.
	local function ringEmitter(name: string, parent: Instance, color: ColorSequence, across: number): ParticleEmitter
		local ring = newEmitter(name, Sprites.FATFRAME, parent)
		ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
		ring.EmissionDirection = Enum.NormalId.Top
		ring.SpreadAngle = Vector2.zero
		ring.Speed = NumberRange.new(0.01)
		ring.Lifetime = NumberRange.new(0.4, 0.45)
		ring.Size = numbers({ 0, across * 0.3, 0.3, across, 1, across * 1.25 })
		ring.Transparency = numbers({ 0, 0.3, 0.6, 0.65, 1, 1 })
		ring.Color = color
		return ring
	end

	local function spout(name: string, parent: Instance, color: ColorSequence): ParticleEmitter
		local made = newEmitter(name, Sprites.BLOCK, parent)
		made.EmissionDirection = Enum.NormalId.Top
		made.SpreadAngle = Vector2.new(22, 22)
		made.Lifetime = NumberRange.new(0.9, 1.4)
		made.Speed = NumberRange.new(30 * SCALE, 52 * SCALE)
		made.Drag = 1.2
		made.Acceleration = Vector3.new(0, -60, 0)
		made.Size = sized({ 0, 0.9, 0.6, 0.7, 1, 0.35 })
		made.Color = color
		made.LightEmission = 0.6
		made.Brightness = 1.4
		made.RotSpeed = NumberRange.new(0)
		return made
	end

	-- Its bursts, each built the first time a copy of the kit throws it. Five whole kits made in the
	-- frame of a landing were 140 emitters, and each drill has bursts it never throws (one no gems, the other no welds).
	local build: { [string]: (anchor: Attachment) -> ParticleEmitter } = {}

	function build.Dust(anchor: Attachment): ParticleEmitter
		return dustEmitter("Dust", anchor)
	end

	function build.Grit(anchor: Attachment): ParticleEmitter
		local grit = newEmitter("Grit", Sprites.BLOCK, anchor)
		grit.EmissionDirection = Enum.NormalId.Top
		grit.SpreadAngle = Vector2.new(60, 60)
		grit.Lifetime = NumberRange.new(0.4, 0.7)
		grit.Speed = NumberRange.new(10, 22)
		grit.Acceleration = Vector3.new(0, -50, 0)
		grit.Size = numbers({ 0, 0.4, 1, 0.3 })
		grit.Color = ColorSequence.new(DUST:Lerp(Color3.new(), 0.45))
		grit.LightInfluence = 1
		return grit
	end

	function build.Chunks(anchor: Attachment): ParticleEmitter
		local chunks = dirtEmitter("Chunks", anchor)
		chunks.SpreadAngle = Vector2.new(55, 55)
		chunks.Speed = NumberRange.new(18 * SCALE, 34 * SCALE)
		chunks.Size = sized({ 0, 0.9, 1, 0.6 })
		return chunks
	end

	function build.DirtRing(anchor: Attachment): ParticleEmitter
		local made = ringEmitter("DirtRing", anchor, colors(Dirt.Light, Dirt.Hue, Dirt.Deep), 14 * SCALE)
		made.Transparency = numbers({ 0, 0.45, 0.6, 0.75, 1, 1 })
		made.LightInfluence = 1
		return made
	end

	-- Shaken off a roof far from it: grit let go in a little fall of its own, and the breath of dust it leaves hanging.
	function build.RoofGrit(anchor: Attachment): ParticleEmitter
		local grit = newEmitter("RoofGrit", Sprites.BLOCK, anchor)
		grit.EmissionDirection = Enum.NormalId.Bottom
		grit.SpreadAngle = Vector2.new(9, 9)
		grit.Lifetime = NumberRange.new(0.9, 1.35)
		grit.Speed = NumberRange.new(1, 9)
		grit.Acceleration = Vector3.new(0, -58, 0)
		grit.Size = numbers({ 0, 0.75, 0.85, 0.6, 1, 0 })
		grit.Color = colors(Dirt.Light, Dirt.Hue)
		grit.LightInfluence = 1
		return grit
	end

	function build.RoofPuff(anchor: Attachment): ParticleEmitter
		local puff = dustEmitter("RoofPuff", anchor)
		puff.EmissionDirection = Enum.NormalId.Bottom
		puff.SpreadAngle = Vector2.new(30, 30)
		puff.Lifetime = NumberRange.new(1.4, 2.2)
		puff.Speed = NumberRange.new(5, 15)
		puff.Drag = 1.4
		puff.Acceleration = Vector3.new(0, -5, 0)
		puff.Size = numbers({ 0, 1.6, 0.4, 4.2, 1, 7 })
		puff.Transparency = numbers({ 0, 0.6, 0.4, 0.78, 1, 1 })
		return puff
	end

	-- The floor's dust driven out along it by something this heavy coming down: fast, then caught, hanging as it thins.
	function build.Roll(anchor: Attachment): ParticleEmitter
		local roll = dustEmitter("Roll", anchor)
		roll.SpreadAngle = Vector2.new(86, 86)
		roll.Lifetime = NumberRange.new(1.1, 1.9)
		roll.Speed = NumberRange.new(24 * SCALE, 48 * SCALE)
		roll.Drag = 3.2
		roll.Acceleration = Vector3.new(0, 1.5, 0)
		roll.Size = sized({ 0, 1.4, 0.3, 4, 1, 6.5 })
		roll.Transparency = numbers({ 0, 0.4, 0.3, 0.66, 1, 1 })
		return roll
	end

	-- A dark puff out of a stack: quick out, slow to rise and swell, ending dark.
	function build.Exhaust(anchor: Attachment): ParticleEmitter
		local exhaust = smokeEmitter("Exhaust", anchor)
		exhaust.Lifetime = NumberRange.new(0.7, 1.1)
		exhaust.Speed = NumberRange.new(6, 9)
		exhaust.Drag = 3
		exhaust.Size = sized({ 0, 0.7, 0.3, 1.6, 1, 2.6 })
		return exhaust
	end

	-- Sparks where a bite lands: out fast into drag, hanging, falling; a small hot flash at their root.
	function build.Sparks(anchor: Attachment): ParticleEmitter
		local sparks = newEmitter("Sparks", Sprites.BLOCK, anchor)
		sparks.Lifetime = NumberRange.new(0.25, 0.5)
		sparks.Speed = NumberRange.new(16, 30)
		sparks.Drag = 8
		sparks.Acceleration = Vector3.new(0, -30, 0)
		sparks.Size = numbers({ 0, 0.45, 1, 0.12 })
		sparks.Color = colors(WHITE, Spark.Hue, Spark.Deep)
		sparks.LightEmission = 1
		sparks.Brightness = 1.6
		return sparks
	end

	function build.SparkFlash(anchor: Attachment): ParticleEmitter
		local sparkFlash = newEmitter("SparkFlash", Sprites.BLOCK, anchor)
		sparkFlash.Lifetime = NumberRange.new(0.06, 0.08)
		sparkFlash.Speed = NumberRange.new(0)
		sparkFlash.Size = numbers({ 0, 1.6, 1, 0.4 })
		sparkFlash.Color = colors(WHITE, Spark.Hue)
		sparkFlash.LightEmission = 1
		sparkFlash.Brightness = 1.6
		return sparkFlash
	end

	function build.Smoke(anchor: Attachment): ParticleEmitter
		return smokeEmitter("Smoke", anchor)
	end

	-- A vein struck: a flash out of the hole, gems spouting high and falling back, glints, a ring and rays.
	function build.Flash(anchor: Attachment): ParticleEmitter
		local flash = newEmitter("Flash", Sprites.BLOCK, anchor)
		flash.Lifetime = NumberRange.new(0.1, 0.12)
		flash.Speed = NumberRange.new(0)
		flash.Size = sized({ 0, 9, 1, 0 })
		flash.Color = colors(WHITE, Gem.Pale, Gem.Hue)
		flash.LightEmission = 1
		flash.Brightness = 2
		return flash
	end

	function build.GemSpout(anchor: Attachment): ParticleEmitter
		local made = spout("GemSpout", anchor, colors(Gem.Pale, Gem.Hue, Gem.Deep, Gem.Dark))
		made.Size = sized({ 0, 1.6, 0.6, 1.2, 1, 0.5 })
		return made
	end

	function build.GoldSpout(anchor: Attachment): ParticleEmitter
		return spout("GoldSpout", anchor, colors(Gold.Pale, Gold.Hue, Gold.Deep))
	end

	function build.Glints(anchor: Attachment): ParticleEmitter
		local glints = newEmitter("Glints", Sprites.SOFT, anchor)
		glints.Lifetime = NumberRange.new(0.6, 1.1)
		glints.Speed = NumberRange.new(8, 20)
		glints.Drag = 3
		glints.Acceleration = Vector3.new(0, 3, 0)
		glints.Size = numbers({ 0, 1.3, 0.5, 0.9, 1, 0 })
		glints.Color = colors(WHITE, Gem.Pale, Gem.Hue)
		glints.LightEmission = 1
		glints.Brightness = 1.4
		return glints
	end

	-- In the gem's own colours from its first frame and ending deep: a white square that wide reads as a sign.
	function build.VeinRing(anchor: Attachment): ParticleEmitter
		local made = ringEmitter("VeinRing", anchor, colors(Gem.Hue, Gem.Deep, Gem.Dark), 15 * SCALE)
		made.Transparency = numbers({ 0, 0.35, 0.6, 0.6, 1, 1 })
		made.LightEmission = 0.6
		return made
	end

	function build.Rays(anchor: Attachment): ParticleEmitter
		local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
		rays.Orientation = Enum.ParticleOrientation.VelocityParallel
		rays.EmissionDirection = Enum.NormalId.Top
		rays.SpreadAngle = Vector2.new(50, 50)
		rays.Squash = numbers({ 0, -3, 1, -3 })
		rays.Lifetime = NumberRange.new(0.14, 0.22)
		rays.Speed = NumberRange.new(50, 80)
		rays.Drag = 10
		rays.Size = numbers({ 0, 1.3, 1, 0.4 })
		rays.Color = colors(WHITE, Gem.Pale, Gem.Hue, Gem.Deep)
		rays.LightEmission = 1
		rays.Brightness = 2
		return rays
	end

	-- A blast's (spec.Blast its reach in studs), in the house fire.
	local BLAST_REACH = spec.Blast or 0
	local BLAST_SHARE = BLAST_REACH / 17.5
	local WELD = spec.Weld or WHITE

	function build.FireBall(anchor: Attachment): ParticleEmitter
		return houseFire.Body(newEmitter("FireBall", Sprites.BLOCK, anchor), BLAST_REACH)
	end

	function build.FireShade(anchor: Attachment): ParticleEmitter
		return houseFire.BodyShade(newEmitter("FireShade", Sprites.BLOCK, anchor), BLAST_REACH)
	end

	function build.Soot(anchor: Attachment): ParticleEmitter
		return houseFire.Soot(newEmitter("Soot", Sprites.PUFF, anchor), BLAST_REACH)
	end

	function build.BlastGlow(anchor: Attachment): ParticleEmitter
		local glow = newEmitter("BlastGlow", Sprites.SOFT, anchor)
		glow.Speed = NumberRange.new(0)
		glow.Lifetime = NumberRange.new(0.45, 0.5)
		glow.Size = numbers({ 0, 24 * BLAST_SHARE, 1, 38 * BLAST_SHARE })
		glow.Transparency = numbers({ 0, 0.4, 0.6, 0.6, 1, 1 })
		glow.Color = colors(WHITE, Gem.Pale, Gem.Hue, Gem.Deep)
		glow.LightEmission = 1
		glow.ZOffset = -0.5
		return glow
	end

	function build.BlastRays(anchor: Attachment): ParticleEmitter
		local rays = newEmitter("BlastRays", Sprites.BLOCK, anchor)
		rays.Orientation = Enum.ParticleOrientation.VelocityParallel
		rays.Squash = numbers({ 0, -2.8, 1, -2 })
		rays.Lifetime = NumberRange.new(0.16, 0.26)
		rays.Speed = NumberRange.new(60 * BLAST_SHARE, 100 * BLAST_SHARE)
		rays.Drag = 9
		rays.Size = numbers({ 0, 3 * BLAST_SHARE, 1, 1.2 * BLAST_SHARE })
		rays.Transparency = numbers({ 0, 0.3, 0.7, 0.45, 1, 1 })
		rays.Color = colors(WHITE, Gem.Pale, Gem.Hue)
		rays.LightEmission = 1
		rays.Brightness = 2
		return rays
	end

	-- Shrapnel: gone while it still travels (VFX.md 69).
	function build.Streaks(anchor: Attachment): ParticleEmitter
		local streaks = newEmitter("Streaks", Sprites.BLOCK, anchor)
		streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
		streaks.EmissionDirection = Enum.NormalId.Top
		streaks.SpreadAngle = Vector2.new(75, 75)
		streaks.Squash = numbers({ 0, -2.4, 1, -1.2 })
		streaks.Lifetime = NumberRange.new(0.3, 0.5)
		streaks.Speed = NumberRange.new(90 * BLAST_SHARE, 150 * BLAST_SHARE)
		streaks.Drag = 1.5
		streaks.Acceleration = Vector3.new(0, -30, 0)
		streaks.Size = numbers({ 0, 1.7 * BLAST_SHARE, 1, 0.8 * BLAST_SHARE })
		streaks.Color = colors(WHITE, Gem.Pale, Gem.Hue, Gem.Deep)
		streaks.LightEmission = 1
		streaks.Brightness = 2
		return streaks
	end

	-- The blast rolling on round its edge once its heart is gone.
	function build.Pops(anchor: Attachment): ParticleEmitter
		local pops = newEmitter("Pops", Sprites.BLOCK, anchor)
		pops.Lifetime = NumberRange.new(0.55, 0.8)
		pops.Speed = NumberRange.new(80 * BLAST_SHARE, 120 * BLAST_SHARE)
		pops.Drag = 5
		pops.Size = numbers({ 0, 0, 0.39, 0, 0.42, 4.6 * BLAST_SHARE, 0.7, 3.2 * BLAST_SHARE, 1, 0 })
		pops.Color = houseFire.RAMP
		pops.LightEmission = houseFire.SHAPE_EMISSION
		pops.Brightness = 1.5
		return pops
	end

	function build.BlastGlints(anchor: Attachment): ParticleEmitter
		local glints = newEmitter("BlastGlints", Sprites.BLOCK, anchor)
		glints.Lifetime = NumberRange.new(0.7, 1.2)
		glints.Speed = NumberRange.new(26 * BLAST_SHARE, 60 * BLAST_SHARE)
		glints.Drag = 2
		glints.Size = numbers({ 0, 1, 1, 0.5 })
		glints.Transparency = numbers({ 0, 0, 0.25, 0.7, 0.4, 0, 0.6, 0.8, 0.8, 0.1, 1, 1 })
		glints.Color = colors(Gem.Pale, Gem.Hue, Gem.Deep)
		glints.LightEmission = 1
		glints.Brightness = 1.6
		return glints
	end

	function build.Flare(anchor: Attachment): ParticleEmitter
		return houseFire.Tongue(newEmitter("Flare", Sprites.BLOCK, anchor), {
			Size = 2.4,
			Life = NumberRange.new(0.35, 0.6),
			Speed = NumberRange.new(14, 30),
			Spread = 24,
			Rise = 8,
			Drag = 2,
		})
	end

	function build.WeldSparks(anchor: Attachment): ParticleEmitter
		local sparks = newEmitter("WeldSparks", Sprites.BLOCK, anchor)
		sparks.Lifetime = NumberRange.new(0.35, 0.6)
		sparks.Speed = NumberRange.new(14, 30)
		sparks.Drag = 3
		sparks.Acceleration = Vector3.new(0, -46, 0)
		sparks.Size = numbers({ 0, 0.8, 1, 0.3 })
		sparks.Color = colors(WHITE, WELD, WELD:Lerp(Color3.new(), 0.45))
		sparks.LightEmission = 1
		sparks.Brightness = 1.8
		return sparks
	end

	function build.WeldFlash(anchor: Attachment): ParticleEmitter
		local flash = newEmitter("WeldFlash", Sprites.SOFT, anchor)
		flash.Speed = NumberRange.new(0)
		flash.Lifetime = NumberRange.new(0.12, 0.16)
		flash.Size = numbers({ 0, 5, 1, 2 })
		flash.Color = colors(WHITE, WELD)
		flash.LightEmission = 1
		flash.Brightness = 1.6
		return flash
	end

	local function newKit(): TKit
		local anchor = burstHost.New(`{spec.Name}Bursts`)
		return { Anchor = anchor, Bursts = {} }
	end

	-- The copy to throw from at `at`: the engine draws an emitter moved and fired twice in a frame at one of its places
	-- only (ror draws both), so each place of a frame has a copy of its own.
	local function kitAt(at: Vector3): TKit
		for index, made in kits do
			local taken = takenAt[index]
			if taken and taken ~= at then continue end
			takenAt[index] = at
			return made
		end
		if #kits >= Tune.COPIES then return kits[1] end
		local made = newKit()
		table.insert(kits, made)
		takenAt[#kits] = at
		return made
	end

	local function emit(name: string, count: number, at: Vector3)
		if count <= 0 then return end
		local made = kitAt(at)
		local emitter = made.Bursts[name]
		if not emitter then
			emitter = build[name](made.Anchor)
			made.Bursts[name] = emitter
		end
		burstHost.Place(made.Anchor, CFrame.new(at))
		fxBudget.Emit(emitter, math.max(math.round(count), 1), at)
	end

	local function emitAll(layers: { [string]: number }, at: Vector3)
		for name, count in layers do
			emit(name, count, at)
		end
	end

	-- ============================== What runs on it

	function kitFx.NewRunner(): TRunner
		local hole = newPart("DrillHole")
		hole.Size = Vector3.new(Tune.SKID, 0.2, Tune.SKID)
		local body = newPart("DrillBody")
		local dirt = dirtEmitter("Dirt", hole)
		dirt.SpreadAngle = Vector2.new(55, 55)
		dirt.Speed = NumberRange.new(10 * SCALE, 20 * SCALE)
		local runner = {
			Hole = hole,
			Body = body,
			Dirt = dirt,
			Dust = dustEmitter("Dust", hole),
			Smoke = smokeEmitter("Smoke", body),
		}
		hole.Parent = kitFx.Folder()
		body.Parent = kitFx.Folder()
		return runner
	end

	local function setRate(emitter: ParticleEmitter, rate: number)
		local rounded = math.round(rate)
		if emitter.Rate == rounded then return end
		emitter.Rate = rounded
		emitter.Enabled = rounded > 0
	end

	-- Its runner at its hole `hole` and its middle `body`: dirt and dust at `dig` (0 to 1, how hard it digs), smoke at
	-- `hurt` (0 to 1). Each Rate written only when it changes, each part placed only while it gives anything off and moved.
	function kitFx.Run(runner: TRunner, hole: Vector3, body: Vector3, dig: number, hurt: number)
		if dig > 0 and runner.Hole.Position ~= hole then runner.Hole.CFrame = CFrame.new(hole) end
		if hurt > 0 and runner.Body.Position ~= body then runner.Body.CFrame = CFrame.new(body) end
		local scale = fxBudget.Scale()
		setRate(runner.Dirt, Tune.DIRT_RATE * dig * scale)
		setRate(runner.Dust, Tune.DUST_RATE * dig * scale)
		setRate(runner.Smoke, Tune.SMOKE_RATE * hurt * scale)
	end

	function kitFx.FreeRunner(runner: TRunner)
		scaledEmitters.Destroy(particles, runner.Hole)
		scaledEmitters.Destroy(particles, runner.Body)
	end

	-- ============================== Its spoil

	-- Stud bricks of dirt, built once, narrowest first (thrownPieces' templates).
	local function spoilBricks(): { BasePart }
		if #spoilTemplates > 0 then return spoilTemplates end
		for i, size in { Vector3.new(1.2, 0.8, 1.2), Vector3.new(1.8, 1, 1.4), Vector3.new(2.4, 1.2, 1.8) } do
			local brick = Instance.new("Part")
			brick.Name = `Spoil{i}`
			brick.Size = size * spec.Bricks
			brick.Material = Enum.Material.SmoothPlastic
			if isRock then
				-- The map's own (boreFx's chunks are).
				brick.Material = Enum.Material.Plastic
				brick.MaterialVariant = "Studs"
			end
			brick.TopSurface = Enum.SurfaceType.Studs
			brick.BottomSurface = Enum.SurfaceType.Inlet
			brick.Anchored = true
			brick.CanCollide = false
			brick.CanQuery = false
			brick.CanTouch = false
			brick.CastShadow = false
			spoilTemplates[i] = brick
		end
		return spoilTemplates
	end

	-- `count` bricks of its spoil thrown off its skid at `feet`, each a random way round, out `speed` times as fast as
	-- usual; `gemShare` of them gem-coloured.
	local function throwSpoil(feet: Vector3, count: number, speed: number, gemShare: number)
		local camera = Workspace.CurrentCamera
		local distance = if camera then (camera.CFrame.Position - feet).Magnitude else 0
		local templates = spoilBricks()
		for _ = 1, thrownPieces.Allowed(spoil, count, distance) do
			local turn = random:NextNumber(-math.pi, math.pi)
			local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
			local palette = if random:NextNumber() < gemShare then SPOIL_GEM else SPOIL_DIRT
			thrownPieces.Throw(
				spoil,
				templates[random:NextInteger(1, #templates)],
				palette[random:NextInteger(1, #palette)],
				feet + way * Tune.SPOIL_EDGE + UP * Tune.SPOIL_UP,
				way * random:NextNumber(Tune.SPOIL_OUT.Min, Tune.SPOIL_OUT.Max) * speed
					+ UP * random:NextNumber(Tune.SPOIL_LIFT.Min, Tune.SPOIL_LIFT.Max),
				feet.Y
			)
		end
	end

	-- `count` bricks of its spoil thrown off its skid at `feet` as it digs, `gemShare` of them gem-coloured (deeper, nearer
	-- a vein).
	function kitFx.Spoil(feet: Vector3, count: number, gemShare: number)
		throwSpoil(feet, count, 1, gemShare)
	end

	-- A heave of its spoil at `feet`: `count` bricks thrown further, grit and dust off its edge.
	function kitFx.Heave(feet: Vector3, count: number, gemShare: number)
		throwSpoil(feet, count, Tune.HEAVE_SPEED, gemShare)
		emitAll(Tune.HEAVE, feet + UP * 0.6)
	end

	-- ============================== Its moments

	-- A puff out of a stack's top at `at`, `strength` (about 1) of its size.
	function kitFx.Chug(at: Vector3, strength: number)
		emit("Exhaust", Tune.CHUG.Exhaust * strength, at)
	end

	-- A leg's claw stomping down at `at`.
	function kitFx.Stomp(at: Vector3)
		emitAll(Tune.STOMP, at)
	end

	-- It breaks the ground at `feet`: a ring of dirt, chunks and dust.
	function kitFx.BreakGround(feet: Vector3)
		emitAll(Tune.BREAK, feet + UP * 0.3)
	end

	-- It is down at `feet`, all its weight: the floor's dust rolls out from under it.
	function kitFx.Slam(feet: Vector3)
		emitAll(Tune.ROLL, feet + UP)
	end

	-- A patch of the roof at `at` letting its dust go, shaken by it.
	function kitFx.RoofDust(at: Vector3)
		emitAll(Tune.ROOF, at)
	end

	-- A bite landing at `at`: sparks and a hot flash.
	function kitFx.Bite(at: Vector3)
		emitAll(Tune.BITE, at)
	end

	-- A vein struck at `feet` (the jackpot with `isJackpot`): its geyser out of the hole.
	function kitFx.Vein(feet: Vector3, isJackpot: boolean)
		local layers = if isJackpot then Tune.JACKPOT else Tune.VEIN
		emitAll(layers, feet + UP * 0.5)
	end

	-- It is broken at `middle`: sparks, a flash and smoke out of it.
	function kitFx.Wreck(middle: Vector3)
		emitAll(Tune.WRECK, middle)
	end

	-- A blast at `at`, `share` (about 1) of its counts.
	function kitFx.Blast(at: Vector3, share: number)
		for name, count in Tune.BLAST :: { [string]: number } do
			emit(name, if count == 1 then 1 else count * share, at)
		end
	end

	-- Fire spat up out of a hopper's mouth at `at`.
	function kitFx.Flare(at: Vector3, count: number)
		emit("Flare", count, at)
	end

	-- A repair landing at `at`.
	function kitFx.Weld(at: Vector3)
		emit("WeldFlash", 1, at)
		emit("WeldSparks", 6, at)
	end

	-- A fire to burn on it, out until SetFire.
	function kitFx.NewFire(): TFire
		local part = newPart("DrillFire")
		local fire: houseFire.TFire = {
			Size = 2.6,
			Life = NumberRange.new(0.5, 0.9),
			Speed = NumberRange.new(8, 16),
			Spread = 14,
			Rise = 10,
			Drag = 1,
		}
		local made: TFire = {
			Part = part,
			Tongue = houseFire.Tongue(newEmitter("Tongue", Sprites.BLOCK, part), fire),
			Shade = houseFire.Shade(newEmitter("Shade", Sprites.BLOCK, part), fire),
			Soot = houseFire.Soot(newEmitter("Soot", Sprites.PUFF, part), 8),
		}
		part.Parent = kitFx.Folder()
		return made
	end

	-- A fire at `at`, burning at `share` (0 out, and left where it was; 1 full).
	function kitFx.SetFire(fire: TFire, at: Vector3, share: number)
		if share > 0 and fire.Part.Position ~= at then fire.Part.CFrame = CFrame.new(at) end
		local scale = fxBudget.Scale()
		setRate(fire.Tongue, Tune.FIRE_RATE * share * scale)
		setRate(fire.Shade, Tune.FIRE_RATE * 0.5 * share * scale)
		setRate(fire.Soot, Tune.SOOT_RATE * share * scale)
	end

	function kitFx.FreeFire(fire: TFire)
		scaledEmitters.Destroy(particles, fire.Part)
	end

	-- What it has dug to, roaring up out of it: a column of it in blocks, the deep among the bright, falling back as rain.
	function kitFx.NewGeyser(): TGeyser
		local part = newPart("DrillGeyser")
		part.Size = Vector3.new(3, 0.2, 3)
		local function column(name: string, color: ColorSequence): ParticleEmitter
			local made = newEmitter(name, Sprites.BLOCK, part)
			made.EmissionDirection = Enum.NormalId.Top
			made.SpreadAngle = Vector2.new(7, 7)
			made.Lifetime = NumberRange.new(1.5, 2.3)
			made.Speed = NumberRange.new(85, 125)
			made.Drag = 0.5
			made.Acceleration = Vector3.new(0, -85, 0)
			made.Size = numbers({ 0, 3.4, 0.3, 2.8, 1, 1.1 })
			made.Color = color
			made.LightEmission = houseFire.SHAPE_EMISSION
			made.Brightness = 1.15
			return made
		end
		local made: TGeyser = {
			Part = part,
			Spout = column("Spout", colors(Gem.Pale, Gem.Hue, Gem.Hue, Gem.Deep, Gem.Dark)),
			Deep = column("Deep", colors(Gem.Deep, Gem.Deep, Gem.Dark)),
		}
		made.Deep.LightEmission = 0
		made.Deep.Brightness = 1
		part.Parent = kitFx.Folder()
		return made
	end

	function kitFx.SetGeyser(geyser: TGeyser, at: Vector3, share: number)
		if share > 0 and geyser.Part.Position ~= at then geyser.Part.CFrame = CFrame.new(at) end
		local scale = fxBudget.Scale()
		setRate(geyser.Spout, Tune.GEYSER_RATE * share * scale)
		setRate(geyser.Deep, Tune.GEYSER_RATE * 0.4 * share * scale)
	end

	function kitFx.FreeGeyser(geyser: TGeyser)
		scaledEmitters.Destroy(particles, geyser.Part)
	end

	-- Once a frame, at `scale` (the match's clock).
	function kitFx.Step(scale: number)
		table.clear(takenAt)
		scaledEmitters.Set(particles, scale)
		thrownPieces.Step(spoil, scale)
	end

	return kitFx
end

return drillFx
