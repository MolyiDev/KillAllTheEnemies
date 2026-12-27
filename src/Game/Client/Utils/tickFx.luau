-- The Burst Tick's effects (CreaturesController/Kinds/BurstTick times them): a mine dug into the floor (a ring of slabs
-- round it, a fire's light swelling out of its cracks, and its blast's reach drawn dim on the floor, a wave rolling out
-- to it on each beat), the heaves that force it up, and its burst (the house fire, bars, shrapnel, its shell thrown as
-- real pieces). In the family's colours and pools (creatureFx, VFX.md 30, 51, 69); stepped on the enemies' clock.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local blasts = require(script.Parent.Parent.Parent.GlobalClient.Utils.blasts)
local brokenFloor = require(script.Parent.Parent.Parent.GlobalClient.Utils.brokenFloor)
local creatureFx = require(script.Parent.creatureFx)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local tickFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

local Tune = table.freeze({
	-- Mines drawn whole at once (their light, reach and slabs); past them, and past SEEN studs, a mine is its body alone.
	MINES = 8,
	SEEN = 130,
	-- The Buried clip's own beat, and how far into it its shell opens. A mine beats twice as fast with this camera's player
	-- within NEAR, four times within CLOSE.
	BEAT = 2.4,
	NEAR = 32,
	CLOSE = 17,
	-- Only the nearest mine's pulse is heard: a field of them was louder than a gun. It passes to another once that one is
	-- VOICE_LEAD studs nearer, over VOICE_FADE.
	VOICE_LEAD = 4,
	VOICE_FADE = 0.4,
	-- The wave out to its blast's edge takes this long, and its reach stays lit this long after it lands there.
	WAVE_SECONDS = 0.5,
	FLARE_SECONDS = 0.55,
	-- Its reach on the floor, at rest and as the wave lands on it.
	REACH_CLEAR = 0.58,
	REACH_LIT = 0.05,
	-- How see-through its light and wave step (a write a step, not a frame).
	CLEAR_STEP = 0.05,
	-- The slabs it heaves up round itself going in, standing till it leaves.
	SLABS = 7,
	SLAB_RING = 2.7,
	SLAB_HOLD = 60,
	SLAB_POOL = 64,
	-- Its shell's pieces, thrown by its burst.
	PIECES = 12,
	PIECE_POOL = 48,
	BLAST_COPIES = 3,
	-- Bodies its burst kills are thrown from it (Utils/blasts), higher than any other blast throws them.
	THROW_LIFT = 1.35,
})

-- Above 1 brightens a Texture, the way a Decal's Color3 does. The mine's reach is the Queen's red, darker than a
-- warning's own: it says how far, not now.
-- selene: allow(roblox_incorrect_color3_new_bounds)
local REACH_COLOR = Color3.new(1.15, 0.16, 0.14)
-- selene: allow(roblox_incorrect_color3_new_bounds)
local REACH_HOT = Color3.new(2, 0.34, 0.28)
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

export type TMine = {
	At: Vector3,
	Radius: number,
	Host: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Reach: floorWarning.TPiece,
	Wave: floorWarning.TPiece,
	-- Its own clock, when its next beat comes, and how long since the last.
	Clock: number,
	NextBeat: number,
	SinceBeat: number,
	-- Its pulse as heard, a loop of its clip's length (nil with no such sound), its Volume in the bank, and the share of it
	-- it is at: 0 but on the nearest mine (voiced).
	Sound: Sound?,
	Volume: number,
	Voice: number,
	IsUsed: boolean,
}

type TBlast = { Host: Attachment, Emitters: { [string]: ParticleEmitter } }

local mines: { TMine } = {}
local voiced: TMine? = nil
local blastCopies: { TBlast } = {}
local nextBlast = 1
local slabs: brokenFloor.TPool? = nil
local pieces: thrownPieces.TPool? = nil
-- Where every warning lies (TelegraphController).
local folder = Workspace:WaitForChild("Telegraphs")
local slabTemplates: { BasePart } = {}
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

-- ============================== The mine

local function newMine(): TMine
	local host = creatureFx.NewHost("TickMine")
	-- One a beat: a light that swells out of its cracks and goes, whole in the particle's own life, so it costs nothing a
	-- frame.
	local swell = creatureFx.NewEmitter("Swell", SPRITES.SOFT, host)
	swell.Lifetime = NumberRange.new(1.1)
	swell.Speed = NumberRange.new(0)
	swell.Size = numbers({ 0, 3, 0.3, 10, 0.5, 9, 1, 5 })
	swell.Transparency = numbers({ 0, 1, 0.25, 0.42, 0.45, 0.55, 1, 1 })
	swell.Color = ramp(Flame.Yellow, Flame.Orange, Flame.Orange, LIGHT.Dark)
	swell.LightEmission = 1
	-- Over whoever walks across it: a crowd on it must not hide it.
	swell.ZOffset = 3

	-- Fire let out of the cracks at the top of a beat.
	local vent = creatureFx.NewEmitter("Vent", SPRITES.BLOCK, host)
	vent.EmissionDirection = Enum.NormalId.Top
	vent.SpreadAngle = Vector2.new(48, 48)
	vent.Lifetime = NumberRange.new(0.55, 0.95)
	vent.Speed = NumberRange.new(9, 17)
	vent.Drag = 2.5
	vent.Acceleration = Vector3.new(0, 4, 0)
	vent.Size = numbers({ 0, 0.3, 0.25, 0.8, 0.75, 0.6, 1, 0 })
	vent.Color = FIRE
	vent.LightEmission = 0.5
	vent.Brightness = 1.6

	local source = SoundsCore.FindNamed("Enemies.BurstTick", "Buried")
	local sound = if source then source:Clone() else nil
	if sound then
		sound.Looped = true
		sound.Volume = 0
		sound.Parent = host
	end

	local mine: TMine = {
		At = Vector3.zero,
		Radius = 1,
		Host = host,
		Emitters = { Swell = swell, Vent = vent },
		Reach = floorWarning.NewPiece(floorWarning.IMAGES.CircleSmall, "TickReach"),
		Wave = floorWarning.NewPiece(floorWarning.IMAGES.Ring, "TickWave"),
		Clock = 0,
		NextBeat = 0,
		SinceBeat = math.huge,
		Sound = sound,
		Volume = if source then source.Volume else 0,
		Voice = 0,
		IsUsed = false,
	}
	mines[#mines + 1] = mine
	return mine
end

local function focus(): Vector3?
	local camera = Workspace.CurrentCamera
	return if camera then camera.Focus.Position else nil
end

local function lay(piece: floorWarning.TPiece, at: Vector3, radius: number)
	local x0, x1, z0, z1 = floorWarning.ImageRect(ETelegraphs.Circle, radius, 0, 1)
	if floorWarning.PlacePiece(piece, CFrame.new(at), x0, x1, z0, z1, floorWarning.Look.LIFT) then
		floorWarning.MapTexture(piece.Texture, x1, z1, x0, x1, z0, z1)
	end
end

local function stepped(value: number): number
	return math.round(value / Tune.CLEAR_STEP) * Tune.CLEAR_STEP
end

-- A mine at `at` (on the floor) whose blast reaches `radius`: lit from now, its first beat `delay` seconds on. nil when
-- too far to be drawn or as many as may be are.
function tickFx.Plant(at: Vector3, radius: number, delay: number): TMine?
	local seen = focus()
	if not seen or (seen - at).Magnitude > Tune.SEEN then return nil end
	local mine: TMine? = nil
	for _, each in mines do
		if not each.IsUsed then
			mine = each
			break
		end
	end
	if not mine then
		if #mines >= Tune.MINES then return nil end
		mine = newMine()
	end
	local planted = mine :: TMine
	planted.IsUsed = true
	planted.At = at
	planted.Radius = radius
	planted.Clock = 0
	planted.NextBeat = delay
	planted.SinceBeat = math.huge
	planted.Host.WorldPosition = at + Vector3.new(0, 1.7, 0)
	return planted
end

-- Whether a mine at `at` is near enough to be drawn whole.
function tickFx.IsSeen(at: Vector3): boolean
	return creatureFx.IsNear(at, Tune.SEEN)
end

-- Its light goes: it bursts, climbs out or is out of view.
function tickFx.Lift(mine: TMine)
	mine.IsUsed = false
	mine.Voice = 0
	if voiced == mine then voiced = nil end
	if mine.Sound then mine.Sound:Stop() end
	floorWarning.ShowPiece(mine.Reach, false, folder)
	floorWarning.ShowPiece(mine.Wave, false, folder)
end

-- The mine whose pulse is heard: the nearest to `seen`, the one heard so far kept until another is clearly nearer.
local function pickVoiced(seen: Vector3)
	local best: TMine? = nil
	local nearest = math.huge
	for _, mine in mines do
		if not mine.IsUsed then continue end
		local distance = (seen - mine.At).Magnitude - (if mine == voiced then Tune.VOICE_LEAD else 0)
		if distance < nearest then
			best, nearest = mine, distance
		end
	end
	voiced = best
end

-- Its pulse, coming up while it is the one heard and dying away once it is not; held with the match.
local function stepVoice(mine: TMine, dt: number)
	local sound = mine.Sound
	if not sound then return end
	local step = dt / Tune.VOICE_FADE
	local last = mine.Voice
	local voice = math.clamp(last + (if mine == voiced then step else -step), 0, 1)
	if voice ~= last then
		mine.Voice = voice
		sound.Volume = mine.Volume * voice
	end
	local isOn = dt > 0 and voice > 0
	if sound.Playing ~= isOn then sound.Playing = isOn end
	if last > 0 or voice == 0 then return end
	-- Come in where its light is: the loop breathes on the clip's own beat.
	local length = sound.TimeLength
	sound.TimePosition = if length > 0 then mine.Clock % length else 0
end

local function stepMine(mine: TMine, dt: number, seen: Vector3)
	stepVoice(mine, dt)
	mine.Clock += dt
	mine.SinceBeat += dt
	if mine.Clock >= mine.NextBeat then
		-- Always on the clip's own beat or a whole share of it, so its light stays with its shell.
		local distance = (seen - mine.At).Magnitude
		local share = if distance <= Tune.CLOSE then 0.25 elseif distance <= Tune.NEAR then 0.5 else 1
		mine.NextBeat += Tune.BEAT * share
		mine.SinceBeat = 0
		local at = mine.Host.WorldPosition
		fxBudget.Emit(mine.Emitters.Swell, 1, at)
		fxBudget.Emit(mine.Emitters.Vent, if share == 1 then 9 else 6, at)
		-- The loop breathes on the clip's own beat: those squeezed in between as someone comes near are heard apart.
		if share < 1 then SoundsCore.PlayWorldNamed("Enemies.BurstTick", "Beat", at) end
	end

	local since = mine.SinceBeat
	local flare = if since < Tune.WAVE_SECONDS
		then 0
		else math.max(1 - (since - Tune.WAVE_SECONDS) / Tune.FLARE_SECONDS, 0)
	lay(mine.Reach, mine.At, mine.Radius)
	local clear = stepped(Tune.REACH_CLEAR + (Tune.REACH_LIT - Tune.REACH_CLEAR) * flare * flare)
	floorWarning.PaintPiece(mine.Reach, REACH_COLOR:Lerp(REACH_HOT, stepped(flare * flare)), clear)
	floorWarning.ShowPiece(mine.Reach, true, folder)

	local isRolling = since < Tune.WAVE_SECONDS
	if isRolling then
		local along = since / Tune.WAVE_SECONDS
		lay(mine.Wave, mine.At + Vector3.new(0, 0.03, 0), math.max(mine.Radius * along, 1.5))
		floorWarning.PaintPiece(mine.Wave, REACH_HOT, stepped(0.1 + 0.25 * along))
	end
	floorWarning.ShowPiece(mine.Wave, isRolling, folder)
end

-- ============================== The floor

local function slabPool(): brokenFloor.TPool
	local pool = slabs or brokenFloor.NewPool("TickSlabs", Tune.SLAB_POOL)
	slabs = pool
	if #slabTemplates == 0 then
		slabTemplates[1] = studPart(Vector3.new(1.8, 0.9, 1.7))
		slabTemplates[2] = studPart(Vector3.new(1.3, 0.8, 1.3))
		slabTemplates[3] = studPart(Vector3.new(2.2, 1, 1.4))
	end
	return pool
end

-- The floor heaved up in a ring round where it went in, in its own colour, till Sink. Thinned below High.
function tickFx.Heap(at: Vector3)
	local seen = focus()
	if not seen or (seen - at).Magnitude > Tune.SEEN then return end
	local color, floor = creatureFx.FloorAt(at)
	if not floor then return end
	local pool = slabPool()
	local count = math.max(math.round(Tune.SLABS * fxBudget.Share()), 3)
	local offset = random:NextNumber(0, math.pi * 2)
	for i = 1, count do
		local turn = offset + i / count * math.pi * 2 + random:NextNumber(-0.18, 0.18)
		local spot = floor
			+ Vector3.new(math.cos(turn), 0, math.sin(turn)) * (Tune.SLAB_RING * random:NextNumber(0.95, 1.12))
		local shade = color:Lerp(Color3.new(), random:NextNumber(0, 0.16))
		local template = slabTemplates[i % #slabTemplates + 1]
		brokenFloor.Push(pool, template, shade, spot, floor + Vector3.yAxis * 1.6, i % 3 * 0.05, Tune.SLAB_HOLD)
	end
end

function tickFx.Sink(at: Vector3)
	if slabs then brokenFloor.SinkNear(slabs, at, Tune.SLAB_RING * 1.6, 0) end
end

-- ============================== The burst

local function newBlast(): TBlast
	local host = creatureFx.NewHost("TickBlast")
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
	if not seen or (seen - at).Magnitude > Tune.SEEN * 1.6 then return end
	local copy = blastCopies[nextBlast]
	if not copy then
		copy = newBlast()
		blastCopies[nextBlast] = copy
	end
	nextBlast = nextBlast % Tune.BLAST_COPIES + 1

	local middle = at + Vector3.new(0, 2.4, 0)
	copy.Host.WorldPosition = middle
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

function tickFx.Step(dt: number)
	local seen = focus()
	if seen then
		pickVoiced(seen)
		for _, mine in mines do
			if mine.IsUsed then stepMine(mine, dt, seen) end
		end
	end
	if slabs then brokenFloor.Step(slabs, TimeCore.TimeScale) end
	if pieces then thrownPieces.Step(pieces, TimeCore.TimeScale) end
end

-- The floor and shell it breaks into built ahead, a piece a call: true once they are.
function tickFx.Warm(): boolean
	if not brokenFloor.Warm(slabPool(), slabTemplates, Tune.SLAB_POOL, 1) then return false end
	local pool = piecePool()
	return thrownPieces.Warm(pool, { shell[1].Part, shell[2].Part, shell[3].Part })
end

return tickFx
