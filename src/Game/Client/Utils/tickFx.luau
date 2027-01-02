-- The Burst Tick's effects (CreaturesController/Kinds/BurstTick times them): the heaves that force a mine up out of the
-- floor, and its burst (the house fire, bars, shrapnel, its shell thrown as real pieces). Dug in it has none: it is a trap,
-- told by its shell alone until somebody is near it (the user, 2026-12-31), and its lights and rings were most of what it
-- cost. In the family's colours and pools (creatureFx, VFX.md 30, 51, 69); stepped on the enemies' clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local creatureFx = require(script.Parent.creatureFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local tickFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

local Tune = table.freeze({
	-- A burst is drawn this near the camera.
	SEEN = 208,
	-- Its shell's pieces, thrown by its burst.
	PIECES = 12,
	PIECE_POOL = 48,
	BLAST_COPIES = 3,
	-- Bodies its burst kills are thrown from it (Utils/blasts), higher than any other blast throws them.
	THROW_LIFT = 1.35,
})

local Flame = houseFire.Flame
local LIGHT = creatureFx.LIGHTS.Fire
-- Out of the yellow at once and dark at the last (a ball this dense left pale is one yellow blob), and never the house
-- fire's own deep red: a red burst off a body reads as a splash.
local FIRE = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Hot),
	ColorSequenceKeypoint.new(0.05, Flame.Yellow),
	ColorSequenceKeypoint.new(0.16, Flame.Amber),
	ColorSequenceKeypoint.new(0.36, Flame.Orange),
	ColorSequenceKeypoint.new(0.66, Color3.fromRGB(198, 82, 20)),
	ColorSequenceKeypoint.new(0.86, Color3.fromRGB(126, 56, 26)),
	ColorSequenceKeypoint.new(1, LIGHT.Dark),
})
local FIRE_DARK = ramp(Color3.fromRGB(138, 66, 28), LIGHT.Dark)
-- Its spines come out of the fire black.
local CHARRED = Color3.fromRGB(70, 56, 52)

type TBlast = { Host: Attachment, Emitters: { [string]: ParticleEmitter } }

local blastCopies: { TBlast } = {}
local nextBlast = 1
local pieces: thrownPieces.TPool? = nil
local shell: { { Part: BasePart, Color: Color3 } } = {}
local random = Random.new()

local function studPart(size: Vector3): BasePart
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Size = size
	part.TopSurface = Enum.SurfaceType.Studs
	part.BottomSurface = Enum.SurfaceType.Inlet
	return part
end

local function focus(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.Focus.Position else nil
end

-- ============================== The burst

local function newBlast(): TBlast
	local host = burstHost.New("TickBlast")
	local made: { [string]: ParticleEmitter } = {}
	local function add(name: string, texture: string): ParticleEmitter
		local emitter = creatureFx.NewEmitter(name, texture, host)
		made[name] = emitter
		return emitter
	end

	-- The whole of it in light on its first frame.
	local flash = add("Flash", SPRITES.SOFT)
	flash.Lifetime = NumberRange.new(0.13)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 27, 1, 15 })
	flash.Transparency = numbers({ 0, 0.2, 0.4, 0.4, 1, 1 })
	flash.Color = ramp(Flame.Hot, Flame.Amber)
	flash.LightEmission = 1
	flash.ZOffset = 3

	local heart = add("Core", SPRITES.BLOCK)
	heart.Lifetime = NumberRange.new(0.09)
	heart.Speed = NumberRange.new(0)
	heart.Size = numbers({ 0, 11, 1, 3 })
	heart.Color = ramp(Color3.new(1, 1, 1), Flame.Hot)
	heart.LightEmission = 1
	heart.Brightness = 2
	heart.ZOffset = 4

	-- The bloom is gone with the flash: this keeps the fire standing in light (VFX.md 51).
	local afterglow = add("Afterglow", SPRITES.SOFT)
	afterglow.Lifetime = NumberRange.new(0.5)
	afterglow.Speed = NumberRange.new(0)
	afterglow.Size = numbers({ 0, 14, 1, 21 })
	afterglow.Transparency = numbers({ 0, 0.4, 0.5, 0.6, 1, 1 })
	afterglow.Color = ramp(Flame.Yellow, Flame.Orange, LIGHT.Dark)
	afterglow.LightEmission = 1
	afterglow.ZOffset = -0.5

	local rays = add("Rays", SPRITES.BLOCK)
	rays.EmissionDirection = Enum.NormalId.Top
	rays.SpreadAngle = Vector2.new(95, 95)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = numbers({ 0, -2.9, 1, -1.6 })
	rays.Lifetime = NumberRange.new(0.13, 0.22)
	rays.Speed = NumberRange.new(62, 105)
	rays.Drag = 7
	rays.Size = numbers({ 0, 1.5, 1, 0.5 })
	rays.Color = ramp(Flame.Hot, Flame.Yellow, Flame.Orange)
	rays.LightEmission = 1
	rays.Brightness = 2
	rays.ZOffset = 1.5

	houseFire.Body(add("Ball", SPRITES.BLOCK), 8.4).Color = FIRE
	houseFire.BodyShade(add("BallShade", SPRITES.BLOCK), 8.4).Color = FIRE_DARK

	-- Shrapnel on arcs, out before they turn down.
	local streaks = add("Streaks", SPRITES.BLOCK)
	streaks.EmissionDirection = Enum.NormalId.Top
	streaks.SpreadAngle = Vector2.new(78, 78)
	streaks.Orientation = Enum.ParticleOrientation.VelocityParallel
	streaks.Squash = numbers({ 0, -2.4, 0.6, -1.7, 1, -0.6 })
	streaks.Lifetime = NumberRange.new(0.28, 0.42)
	streaks.Speed = NumberRange.new(48, 84)
	streaks.Drag = 2.5
	streaks.Acceleration = Vector3.new(0, -34, 0)
	streaks.Size = numbers({ 0, 0.85, 1, 0.3 })
	streaks.Color = ramp(Flame.Hot, Flame.Amber, Flame.Orange)
	streaks.LightEmission = 0.8
	streaks.Brightness = 2

	-- Thrown past the fire, unseen till they stop, then going off round its edge.
	local pops = add("Pops", SPRITES.BLOCK)
	pops.EmissionDirection = Enum.NormalId.Top
	pops.SpreadAngle = Vector2.new(74, 74)
	pops.Lifetime = NumberRange.new(0.5, 0.75)
	pops.Speed = NumberRange.new(38, 56)
	pops.Drag = 5
	pops.Size = numbers({ 0, 0, 0.36, 0, 0.42, 2.7, 0.75, 1.7, 1, 0 })
	pops.Color = ramp(Flame.Hot, Flame.Hot, Flame.Amber, Flame.Orange, LIGHT.Dark)
	pops.LightEmission = 0.5
	pops.Brightness = 1.5

	-- What is left twinkling after it.
	local glints = add("Glints", SPRITES.BLOCK)
	glints.Lifetime = NumberRange.new(0.9, 1.6)
	glints.Speed = NumberRange.new(13, 30)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 2.5, 0)
	glints.Size = numbers({ 0, 0.8, 0.7, 0.62, 1, 0 })
	glints.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.62, 0.75, 0.75, 0.05, 1, 0.8 })
	glints.Color = ramp(Flame.Hot, Flame.Yellow, Flame.Orange)
	glints.LightEmission = 0.8

	-- A column of it straight up: only for one set off by a shot.
	local geyser = add("Geyser", SPRITES.BLOCK)
	geyser.EmissionDirection = Enum.NormalId.Top
	geyser.SpreadAngle = Vector2.new(11, 11)
	geyser.Lifetime = NumberRange.new(0.4, 0.75)
	geyser.Speed = NumberRange.new(28, 78)
	geyser.Drag = 4
	geyser.Size = numbers({ 0, 1.2, 0.25, 2.7, 0.7, 1.7, 1, 0 })
	geyser.Color = FIRE
	geyser.LightEmission = 0.45
	geyser.Brightness = 1.5
	geyser.ZOffset = 0.5

	local soot = houseFire.Soot(add("Soot", SPRITES.PUFF), 6.5)
	soot.SpreadAngle = Vector2.new(48, 48)
	soot.Speed = NumberRange.new(8, 15)
	soot.Color = ramp(Color3.fromRGB(78, 56, 46), Color3.fromRGB(52, 48, 62))

	return { Host = host, Emitters = made }
end

local BLAST: { [string]: number } = table.freeze({
	Flash = 1,
	Core = 1,
	Afterglow = 1,
	Rays = 15,
	Ball = 24,
	BallShade = 13,
	Streaks = 18,
	Pops = 7,
	Glints = 14,
	Soot = 7,
})
-- What a shot adds: the player's own blast is the bigger one.
local BLAST_SHOT: { [string]: number } = table.freeze({
	Rays = 9,
	Ball = 6,
	Streaks = 10,
	Pops = 5,
	Glints = 8,
	Geyser = 20,
})

local function piecePool(): thrownPieces.TPool
	if pieces then return pieces end
	local pool = thrownPieces.NewPool("TickShell", Tune.PIECE_POOL)
	pool.Landed = thrownPieces.BrickLanded
	pieces = pool
	shell[1] = { Part = studPart(Vector3.new(1.7, 0.5, 1.4)), Color = C.BONE }
	shell[2] = { Part = studPart(Vector3.new(1.2, 0.5, 1)), Color = C.BONE:Lerp(C.BONE_DEEP, 0.4) }
	shell[3] = { Part = studPart(Vector3.new(0.6, 1.5, 0.6)), Color = CHARRED }
	return pool
end

-- It bursts at `at` (its feet), its blast reaching `radius`. `isShot`: a player's shot set it off.
function tickFx.Burst(at: Vector3, radius: number, isShot: boolean)
	local seen = focus()
	if not seen or (seen - at).Magnitude > Tune.SEEN then return end
	local copy = blastCopies[nextBlast]
	if not copy then
		copy = newBlast()
		blastCopies[nextBlast] = copy
	end
	nextBlast = nextBlast % Tune.BLAST_COPIES + 1

	local middle = at + Vector3.new(0, 2.4, 0)
	burstHost.PlaceAt(copy.Host, middle)
	for name, count in BLAST do
		fxBudget.Emit(copy.Emitters[name], count + (if isShot then BLAST_SHOT[name] or 0 else 0), middle)
	end
	if isShot then fxBudget.Emit(copy.Emitters.Geyser, BLAST_SHOT.Geyser, middle) end
	creatureFx.Burst("Gravel", 14, at + Vector3.new(0, 0.5, 0))
	creatureFx.Ring("RingRock", 3, at + Vector3.new(0, 0.6, 0), radius / 12)
	-- The soot's ring a beat behind the grey one, so each is seen.
	creatureFx.Later(0.05, function()
		creatureFx.Ring("RingSoot", 2, at + Vector3.new(0, 1, 0), radius / 12)
	end)
	creatureFx.Crater(at, radius * 0.42, 1.7, 0.42)
	creatureFx.Shake(at, if isShot then 2.6 else 2, 55)

	local pool = piecePool()
	local wanted = math.round(Tune.PIECES * fxBudget.Share())
	local count = thrownPieces.Allowed(pool, wanted, (seen - at).Magnitude)
	for i = 1, count do
		local turn = i / count * math.pi * 2 + random:NextNumber(-0.3, 0.3)
		local out = Vector3.new(math.cos(turn), 0, math.sin(turn))
		local piece = shell[if i % 4 == 0 then 3 elseif i % 2 == 0 then 2 else 1]
		local velocity = out * random:NextNumber(12, 28) + Vector3.yAxis * random:NextNumber(26, 50)
		thrownPieces.Throw(pool, piece.Part, piece.Color, middle + out * 1.2, velocity, at.Y)
	end
end

-- Whoever the burst about to come kills is thrown from it: said a moment before it, as their deaths may be told first.
function tickFx.Throws(at: Vector3, radius: number)
	blasts.Add(at + Vector3.new(0, 1, 0), radius * 1.15, nil, Tune.THROW_LIFT)
end

-- One heave of the fire forcing its way out, `strength` 0 to 1: light through its cracks, bars, the floor shaken.
function tickFx.Heave(at: Vector3, strength: number)
	local middle = at + Vector3.new(0, 1.6 + strength, 0)
	creatureFx.Burst("Glow", 1, middle, nil, "Fire")
	creatureFx.Burst("Bars", math.round(3 + 7 * strength), middle, nil, "Fire")
	creatureFx.Burst("Bone", math.round(3 + 6 * strength), middle)
	creatureFx.Burst("Gravel", math.round(3 + 5 * strength), at + Vector3.new(0, 0.4, 0))
	creatureFx.Shake(at, 0.35 + 0.6 * strength, 32)
end

function tickFx.Step()
	if pieces then thrownPieces.Step(pieces, TimeCore.TimeScale) end
end

-- Its shell's pieces built ahead, a piece a call: true once they are.
function tickFx.Warm(): boolean
	local pool = piecePool()
	return thrownPieces.Warm(pool, { shell[1].Part, shell[2].Part, shell[3].Part })
end

return tickFx
