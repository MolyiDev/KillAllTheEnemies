-- The Hot Potato's own look (potatoShow), in the house look (VFX.md 30, 51, 68): glowing pixels off its fuse all the
-- time (more and hotter as its end nears), smoke behind it as it falls and a streak of pixels behind it as it is
-- passed, a square ring thrown off it on every beep (red, hotter near its end), a white bonk and a ring as it lands on
-- a head, a puff as it leaves one, a fizzle of smoke when it is defused; its blast's floor warning under its holder over
-- its last moment (the enemies' warning, one flat piece moving with them, in its own hot orange); its blast the meteor's
-- landing (fire, smoke, flung rock and a crater: meteorFx) with its own white flash, rays and embers, and the slam's
-- square shockwave out to its reach (gargoyleFx). Built in code from the house sprites, no place instance.
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local floorWarning = require(script.Parent.Parent.Parent.GlobalClient.Utils.floorWarning)
local gargoyleFx = require(script.Parent.Parent.Parent.GlobalClient.Utils.gargoyleFx)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local meteorFx = require(script.Parent.meteorFx)
local ETelegraphs = require(ReplicatedStorage.Types.Enums.ETelegraphs)

local potatoFx = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
	PUFF = "rbxassetid://137289777881204",
})

local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

local Fire = table.freeze({
	Pale = Color3.fromRGB(255, 240, 196),
	Hue = Color3.fromRGB(255, 150, 50),
	Deep = Color3.fromRGB(214, 54, 24),
	Dark = Color3.fromRGB(110, 20, 16),
})
local Beep = table.freeze({
	Hue = Color3.fromRGB(255, 60, 44),
	Deep = Color3.fromRGB(150, 14, 20),
})
local Smoke = table.freeze({
	Soot = Color3.fromRGB(30, 28, 32),
	Grey = Color3.fromRGB(96, 92, 96),
})
-- Its warning: past 1 brightens a Texture, as the enemies' warning's colour does (floorWarning.WHITE_HOT).
-- selene: allow(roblox_incorrect_color3_new_bounds)
local WARNING = Color3.new(1.7, 0.42, 0.1)

local Tune = table.freeze({
	-- Pixels off its fuse at most this many a second (times its heat), smoke behind its fall and a streak behind a
	-- pass at most this many.
	FUSE_RATE = 26,
	SMOKE_RATE = 40,
	STREAK_RATE = 70,
	BEEP = table.freeze({ BeepRing = 1, BeepPixels = 4 }),
	BEEP_HOT = table.freeze({ BeepRing = 1, BeepPixels = 9, Flash = 1 }),
	CATCH = table.freeze({ Flash = 1, CatchRing = 1, CatchPixels = 14 }),
	LEAVE = table.freeze({ LeavePuff = 2, CatchPixels = 6 }),
	FIZZLE = table.freeze({ FizzleSmoke = 10, FizzleSparks = 8 }),
	BLAST = table.freeze({ BigFlash = 1, Rays = 22, Embers = 40, BlastPixels = 34 }),
	-- Its blast's fire and crater are the meteor's at this radius (its own reach is drawn by the shockwave), the crater
	-- standing this long; its light this strong.
	LAND_RADIUS = 11,
	CRATER_HOLD = 9,
	LIGHT = 1.6,
})

type TKit = { Anchor: Attachment, Bursts: { [string]: ParticleEmitter } }

-- What runs on the bomb: its fuse's pixels at its spark, its smoke and its streak at its heart, and the Rate last
-- written to each (kept here: reading an emitter's own is an engine call every frame).
export type TRunner = {
	Fuse: ParticleEmitter,
	Smoke: ParticleEmitter,
	Streak: ParticleEmitter,
	FuseRate: number,
	SmokeRate: number,
	StreakRate: number,
}

-- Its blast's warning under its holder: one flat piece, how long it has been up, and when it went off (nil while not).
export type TWarning = {
	Flat: floorWarning.TFlat,
	Age: number,
	BlownAt: number?,
}

local kit: TKit? = nil
local folder: Folder? = nil
local particles = scaledEmitters.New()
local clock = 0

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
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

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
function potatoFx.Folder(): Folder
	local found = folder
	if found and found.Parent then return found end
	local made = Instance.new("Folder")
	made.Name = "HotPotatoFx"
	made.Parent = Workspace
	folder = made
	return made
end

-- Glowing pixels out fast into drag, hanging and falling (VFX.md 68's sparks).
local function pixels(name: string, parent: Instance, color: ColorSequence, speed: NumberRange): ParticleEmitter
	local made = newEmitter(name, Sprites.BLOCK, parent)
	made.Lifetime = NumberRange.new(0.3, 0.6)
	made.Speed = speed
	made.Drag = 7
	made.Acceleration = Vector3.new(0, -28, 0)
	made.Size = numbers({ 0, 0.42, 1, 0.1 })
	made.Color = color
	made.LightEmission = 1
	made.Brightness = 1.6
	return made
end

-- A square frame facing the camera, thrown open and gone (`across` studs at its widest).
local function frame(
	name: string,
	parent: Instance,
	color: ColorSequence,
	across: number,
	life: number
): ParticleEmitter
	local ring = newEmitter(name, Sprites.FATFRAME, parent)
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0)
	ring.Lifetime = NumberRange.new(life)
	ring.Size = numbers({ 0, across * 0.35, 0.35, across * 0.85, 1, across })
	ring.Transparency = numbers({ 0, 0.1, 0.6, 0.5, 1, 1 })
	ring.Color = color
	ring.LightEmission = 1
	ring.Brightness = 1.5
	return ring
end

local function puff(name: string, parent: Instance): ParticleEmitter
	local smoke = newEmitter(name, Sprites.PUFF, parent)
	smoke.Lifetime = NumberRange.new(0.7, 1.2)
	smoke.Speed = NumberRange.new(3, 7)
	smoke.Drag = 3
	smoke.Acceleration = Vector3.new(0, 4, 0)
	smoke.Size = numbers({ 0, 0.9, 0.3, 2.2, 1, 3.4 })
	smoke.Transparency = numbers({ 0, 0.2, 0.5, 0.45, 1, 1 })
	smoke.Rotation = NumberRange.new(0, 360)
	smoke.RotSpeed = NumberRange.new(-40, 40)
	smoke.Color = colors(Smoke.Soot, Smoke.Grey)
	smoke.LightInfluence = 0.6
	return smoke
end

local function buildBursts(anchor: Attachment, bursts: { [string]: ParticleEmitter })
	-- In its own red from its first frame, see-through: a white square that size round a head reads as a sign.
	bursts.BeepRing = frame("BeepRing", anchor, colors(Beep.Hue, Beep.Deep), 4.4, 0.26)
	bursts.BeepRing.Transparency = numbers({ 0, 0.35, 0.5, 0.6, 1, 1 })
	bursts.BeepPixels = pixels("BeepPixels", anchor, colors(WHITE, Beep.Hue, Beep.Deep), NumberRange.new(8, 16))

	local flash = newEmitter("Flash", Sprites.BLOCK, anchor)
	flash.Lifetime = NumberRange.new(0.07, 0.09)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 3.4, 1, 0.6 })
	flash.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	flash.LightEmission = 1
	flash.Brightness = 2
	bursts.Flash = flash

	bursts.CatchRing = frame("CatchRing", anchor, colors(Fire.Pale, Fire.Hue, Fire.Deep), 6, 0.34)
	bursts.CatchRing.Transparency = numbers({ 0, 0.2, 0.5, 0.5, 1, 1 })
	bursts.CatchPixels = pixels("CatchPixels", anchor, colors(WHITE, Fire.Pale, Fire.Hue), NumberRange.new(12, 24))
	bursts.LeavePuff = puff("LeavePuff", anchor)
	bursts.FizzleSmoke = puff("FizzleSmoke", anchor)
	bursts.FizzleSmoke.Speed = NumberRange.new(4, 10)
	bursts.FizzleSmoke.Size = numbers({ 0, 1.2, 0.3, 3, 1, 4.6 })
	bursts.FizzleSparks = pixels("FizzleSparks", anchor, colors(Fire.Pale, Smoke.Grey), NumberRange.new(6, 12))

	-- Its blast: a white flash as big as a house, rays out of it, pixels flung far and embers hanging over it.
	local big = newEmitter("BigFlash", Sprites.SOFT, anchor)
	big.Lifetime = NumberRange.new(0.16, 0.2)
	big.Speed = NumberRange.new(0)
	big.Size = numbers({ 0, 16, 0.3, 22, 1, 6 })
	big.Transparency = numbers({ 0, 0, 1, 1 })
	big.Color = colors(WHITE, Fire.Pale, Fire.Hue)
	big.LightEmission = 1
	big.Brightness = 3
	bursts.BigFlash = big

	local rays = newEmitter("Rays", Sprites.BLOCK, anchor)
	rays.Orientation = Enum.ParticleOrientation.VelocityParallel
	rays.Squash = numbers({ 0, -3, 1, -3 })
	rays.Lifetime = NumberRange.new(0.16, 0.26)
	rays.Speed = NumberRange.new(70, 110)
	rays.Drag = 9
	rays.Size = numbers({ 0, 1.8, 1, 0.5 })
	rays.Color = colors(WHITE, Fire.Pale, Fire.Hue, Fire.Deep)
	rays.LightEmission = 1
	rays.Brightness = 2
	bursts.Rays = rays

	local blastPixels = pixels("BlastPixels", anchor, colors(WHITE, Fire.Hue, Fire.Deep), NumberRange.new(30, 60))
	blastPixels.Lifetime = NumberRange.new(0.5, 1)
	blastPixels.Size = numbers({ 0, 0.8, 1, 0.2 })
	bursts.BlastPixels = blastPixels

	local embers = pixels("Embers", anchor, colors(Fire.Pale, Fire.Hue, Fire.Dark), NumberRange.new(10, 26))
	embers.Lifetime = NumberRange.new(1.2, 2.2)
	embers.Drag = 3
	embers.Acceleration = Vector3.new(0, 3, 0)
	embers.Size = numbers({ 0, 0.5, 0.7, 0.35, 1, 0 })
	bursts.Embers = embers
end

local function kitOf(): TKit
	local found = kit
	if found then return found end
	local anchor = burstHost.New("HotPotatoBursts")
	local bursts: { [string]: ParticleEmitter } = {}
	buildBursts(anchor, bursts)
	local made = { Anchor = anchor, Bursts = bursts }
	kit = made
	return made
end

local function emit(name: string, count: number, at: Vector3)
	local made = kitOf()
	local emitter = made.Bursts[name]
	if not emitter or count <= 0 then return end
	burstHost.Place(made.Anchor, CFrame.new(at))
	fxBudget.Emit(emitter, math.max(math.round(count), 1), at)
end

local function emitAll(layers: { [string]: number }, at: Vector3)
	for name, count in layers do
		emit(name, count, at)
	end
end

-- ============================== What runs on the bomb

-- Its runner: the fuse's pixels at `tip` (the spark's attachment), its smoke and its streak at `heart`.
function potatoFx.NewRunner(tip: Attachment, heart: BasePart): TRunner
	local fuse = pixels("FusePixels", tip, colors(WHITE, Fire.Pale, Fire.Hue, Fire.Deep), NumberRange.new(3, 9))
	fuse.EmissionDirection = Enum.NormalId.Top
	fuse.SpreadAngle = Vector2.new(70, 70)
	fuse.Lifetime = NumberRange.new(0.25, 0.5)
	fuse.Size = numbers({ 0, 0.3, 1, 0.08 })

	local smoke = puff("FallSmoke", heart)
	smoke.Speed = NumberRange.new(0.5, 2)
	smoke.Lifetime = NumberRange.new(0.6, 1)

	local streak = newEmitter("Streak", Sprites.BLOCK, heart)
	streak.Lifetime = NumberRange.new(0.16, 0.26)
	streak.Speed = NumberRange.new(0)
	streak.Size = numbers({ 0, 0.7, 1, 0 })
	streak.Color = colors(WHITE, Fire.Hue, Fire.Deep)
	streak.LightEmission = 1
	streak.Brightness = 1.6

	return { Fuse = fuse, Smoke = smoke, Streak = streak, FuseRate = 0, SmokeRate = 0, StreakRate = 0 }
end

-- `emitter` at `rate` (rounded), written only when it differs from `written`, the last written; returns what it is now.
local function setRate(emitter: ParticleEmitter, written: number, rate: number): number
	local rounded = math.round(rate)
	if rounded == written then return written end
	emitter.Rate = rounded
	emitter.Enabled = rounded > 0
	return rounded
end

-- Its runner: its fuse at `fuse` (0 out, 1 at its end's heat), its smoke at `smoke` and its streak at `streak` (0 to
-- 1).
function potatoFx.Run(runner: TRunner, fuse: number, smoke: number, streak: number)
	local scale = fxBudget.Scale()
	runner.FuseRate = setRate(runner.Fuse, runner.FuseRate, Tune.FUSE_RATE * fuse * scale)
	runner.SmokeRate = setRate(runner.Smoke, runner.SmokeRate, Tune.SMOKE_RATE * smoke * scale)
	runner.StreakRate = setRate(runner.Streak, runner.StreakRate, Tune.STREAK_RATE * streak * scale)
end

-- ============================== Its moments

-- A beep at the bomb `at`: its square ring and pixels, hotter (with a flash) once `isHot`.
function potatoFx.Beep(at: Vector3, isHot: boolean)
	emitAll(if isHot then Tune.BEEP_HOT else Tune.BEEP, at)
end

-- It lands on a head at `at`.
function potatoFx.Catch(at: Vector3)
	emitAll(Tune.CATCH, at)
end

-- It leaves a head at `at`.
function potatoFx.Leave(at: Vector3)
	emitAll(Tune.LEAVE, at)
end

-- Defused at `at`: its fuse snuffed in a puff of smoke.
function potatoFx.Fizzle(at: Vector3)
	emitAll(Tune.FIZZLE, at)
end

-- It goes off over `feet`, killing out to `radius`; `heart` is where the bomb was.
function potatoFx.Blast(feet: Vector3, heart: Vector3, radius: number)
	meteorFx.Land(feet, Tune.LAND_RADIUS, false, Tune.CRATER_HOLD)
	gargoyleFx.Shock(feet + UP * 0.2, radius)
	gargoyleFx.Flash(heart, Tune.LIGHT, Fire.Hue)
	emitAll(Tune.BLAST, heart)
end

-- ============================== Its warning

-- Its blast's reach, `radius` out, warned under its holder.
function potatoFx.NewWarning(radius: number): TWarning
	return {
		Flat = floorWarning.NewFlat("HotPotatoWarning", ETelegraphs.Circle, radius, potatoFx.Folder()),
		Age = 0,
		BlownAt = nil,
	}
end

-- One frame of it under `feet`: `share` of its time gone, `left` seconds to go. Its outline pulses faster as it nears,
-- its fill grows to full as it goes off and it heats over its last moment; once blown it flashes white-hot and fades.
-- False once it is done (FreeWarning it).
function potatoFx.DrawWarning(warning: TWarning, feet: Vector3, radius: number, share: number, left: number, dt: number)
	local at = CFrame.new(feet)
	local blownAt = warning.BlownAt
	if blownAt then
		local t = math.clamp((clock - blownAt) / floorWarning.Look.IMPACT_SECONDS, 0, 1)
		local swell, tint, clear = floorWarning.Impact(WARNING, t)
		floorWarning.DrawFlat(warning.Flat, at, radius, 0, swell, tint, clear, 0, tint, 1)
		return t < 1
	end

	warning.Age += dt
	local heat = floorWarning.Heat(left)
	floorWarning.DrawFlat(
		warning.Flat,
		at,
		radius,
		0,
		floorWarning.PopScale(warning.Age),
		floorWarning.Pulse(warning.Flat, WARNING, dt, floorWarning.PulseHz(share), heat),
		floorWarning.PopClear(warning.Age),
		share,
		floorWarning.FillTint(WARNING, heat),
		0
	)
	return true
end

function potatoFx.WarningBlown(warning: TWarning)
	warning.BlownAt = clock
end

function potatoFx.FreeWarning(warning: TWarning)
	floorWarning.FreeFlat(warning.Flat)
end

-- Once a frame, `dt` seconds on at `scale` (the match's clock). The meteor's kit its blast borrows (and the slam's,
-- under it) is stepped every frame by EventsController's meteor shower, whatever runs.
function potatoFx.Step(dt: number, scale: number)
	clock += dt
	scaledEmitters.Set(particles, scale)
end

return potatoFx
