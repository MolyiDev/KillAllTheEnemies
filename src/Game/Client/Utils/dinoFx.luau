-- What the dig's dinosaurs' effects share (CreaturesController's Pterodactyl and LongNeck), so the two read as one family
-- with the T-Rex they come from: the dig's sand, chips of bone, linen, and his green light. In the house look (VFX.md 30,
-- 51, 69), on creatureFx's own parts (its emitters run on the match's clock through it, its shake, its broken floor and
-- its calls owed a beat later). What only one of them throws is its own kind's.
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copy that runs (see HudController).
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local creatureFx = require(script.Parent.creatureFx)

local dinoFx = {}

-- The tomb's sand (mummyFx's), bone and linen off the models' own ramps, and the T-Rex's crystal: white-hot at birth,
-- ending dark.
dinoFx.COLORS = table.freeze({
	SAND_PALE = Color3.fromRGB(238, 216, 168),
	SAND = Color3.fromRGB(206, 172, 116),
	SAND_DEEP = Color3.fromRGB(122, 92, 58),
	BONE = Color3.fromRGB(240, 226, 194),
	BONE_DEEP = Color3.fromRGB(158, 128, 98),
	LINEN = Color3.fromRGB(220, 202, 166),
	LINEN_DEEP = Color3.fromRGB(145, 123, 100),
	GREEN_HOT = Color3.fromRGB(246, 255, 216),
	GREEN = Color3.fromRGB(120, 236, 94),
	GREEN_DEEP = Color3.fromRGB(36, 174, 76),
	GREEN_DARK = Color3.fromRGB(14, 66, 58),
})

local C = dinoFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp

local UP = Vector3.yAxis
-- The flat ring's throws: this many emitters round a holder, each a narrow spread outward (a spread is a cone).
local RING_WAYS = 8
-- Solid pieces are the blow itself: never thinner than this on any device.
local LEAST_SOLID = 0.5
-- The world lit by a blow: lights taken in turn, for how long, and how near the camera's focus.
local LIGHTS = 3
local LIGHT_SECONDS = 0.09
local LIGHT_NEAR = 90

-- Layers thrown together from one place at `at`, up or along `direction`: { name, count } a line.
type TDescribe = (layer: (name: string, texture: string, set: (ParticleEmitter) -> ()) -> ()) -> ()
export type TThrow = (at: Vector3, direction: Vector3?, list: { { any } }) -> ()
export type TRocks = {
	Count: number,
	-- How far from the middle and how high over it they start, and how fast they go out and up.
	Reach: number,
	Lift: number,
	Out: number,
	Up: number,
	Way: Vector3?,
}
type TFlash = { Light: PointLight, Lit: number }

local bursts: { [string]: ParticleEmitter } = {}
local ringThrows: { [string]: { ParticleEmitter } } = {}
local ringScales: { [string]: number } = {}
local anchor: Attachment? = nil
local ringHolder: Part? = nil
local flashes: { TFlash } = {}
local flashNext = 1
local random = Random.new()

-- An unseen part of `size` that nothing touches, for its caller to parent: what an emitter or a light rides.
function dinoFx.HiddenPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Transparency = 1
	part.Size = size
	return part
end

local function newBurst(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = creatureFx.NewEmitter(name, texture, parent)
	emitter.EmissionDirection = Enum.NormalId.Top
	bursts[name] = emitter
	return emitter
end

local function build(): Attachment
	local made = burstHost.New("DinoBursts")

	-- Sand heaved up: soft, heavy, no light of its own.
	local sand = newBurst("Sand", SPRITES.PUFF, made)
	sand.SpreadAngle = Vector2.new(75, 75)
	sand.Lifetime = NumberRange.new(0.55, 0.95)
	sand.Speed = NumberRange.new(6, 13)
	sand.Drag = 4
	sand.Acceleration = Vector3.new(0, -6, 0)
	sand.Size = numbers({ 0, 1.2, 0.3, 2.5, 1, 3.3 })
	sand.Transparency = numbers({ 0, 0.15, 0.6, 0.45, 1, 1 })
	sand.Color = ramp(C.SAND_PALE, C.SAND, C.SAND_DEEP)
	sand.LightEmission = 0

	-- Grains and clods thrown up out of it that fall back.
	local grains = newBurst("Grains", SPRITES.BLOCK, made)
	grains.SpreadAngle = Vector2.new(42, 42)
	grains.Lifetime = NumberRange.new(0.5, 0.85)
	grains.Speed = NumberRange.new(12, 24)
	grains.Acceleration = Vector3.new(0, -62, 0)
	grains.Size = numbers({ 0, 0.45, 1, 0.26 })
	grains.Color = ramp(C.SAND, C.SAND_DEEP)
	grains.LightEmission = 0

	-- Chips of bone.
	local chips = newBurst("Bone", SPRITES.BLOCK, made)
	chips.SpreadAngle = Vector2.new(60, 60)
	chips.Lifetime = NumberRange.new(0.5, 0.85)
	chips.Speed = NumberRange.new(14, 28)
	chips.Acceleration = Vector3.new(0, -58, 0)
	chips.Size = numbers({ 0, 0.5, 1, 0.3 })
	chips.Color = ramp(C.BONE, C.BONE_DEEP)
	chips.LightEmission = 0

	-- Scraps of linen shaken loose, drifting down.
	local linen = newBurst("Linen", SPRITES.BLOCK, made)
	linen.SpreadAngle = Vector2.new(80, 80)
	linen.Lifetime = NumberRange.new(0.9, 1.5)
	linen.Speed = NumberRange.new(8, 16)
	linen.Drag = 3.5
	linen.Acceleration = Vector3.new(0, -5, 0)
	linen.Size = numbers({ 0, 0.7, 0.8, 0.55, 1, 0 })
	linen.Color = ramp(C.LINEN, C.LINEN_DEEP)
	linen.LightEmission = 0

	-- A soft green light, biggest on its first frame, and its white-hot heart, gone in a blink.
	local glow = newBurst("Glow", SPRITES.SOFT, made)
	glow.Lifetime = NumberRange.new(0.22, 0.3)
	glow.Speed = NumberRange.new(0)
	glow.Size = numbers({ 0, 7, 0.3, 5.2, 1, 1.5 })
	glow.Transparency = numbers({ 0, 0.45, 1, 1 })
	glow.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
	glow.LightEmission = 1
	glow.ZOffset = 0.5
	local core = newBurst("Core", SPRITES.BLOCK, made)
	core.Lifetime = NumberRange.new(0.07, 0.1)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 2.6, 1, 0.3 })
	core.Color = ramp(C.GREEN_HOT, C.GREEN)
	core.LightEmission = 1
	core.Brightness = 1.6
	core.ZOffset = 1

	-- Long bars on a blow's first frame, gone before they slow (VFX.md 69).
	local bars = newBurst("Bars", SPRITES.BLOCK, made)
	bars.SpreadAngle = Vector2.new(75, 75)
	bars.Orientation = Enum.ParticleOrientation.VelocityParallel
	bars.Squash = numbers({ 0, -3.2, 1, -1.6 })
	bars.Lifetime = NumberRange.new(0.1, 0.17)
	bars.Speed = NumberRange.new(55, 90)
	bars.Drag = 6
	bars.Size = numbers({ 0, 0.8, 1, 0.3 })
	bars.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
	bars.LightEmission = 1
	bars.Brightness = 1.8

	-- Green pixels that swell as they fly, hang and pop, and embers left drifting up after them.
	local pixels = newBurst("Pixels", SPRITES.BLOCK, made)
	pixels.SpreadAngle = Vector2.new(80, 80)
	pixels.Lifetime = NumberRange.new(0.28, 0.5)
	pixels.Speed = NumberRange.new(14, 34)
	pixels.Drag = 5
	pixels.Acceleration = Vector3.new(0, 4, 0)
	pixels.Size = numbers({ 0, 0.5, 0.25, 0.95, 0.7, 0.8, 1, 0 })
	pixels.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP, C.GREEN_DARK)
	pixels.LightEmission = 0.5
	pixels.Brightness = 1.4
	local embers = newBurst("Embers", SPRITES.BLOCK, made)
	embers.SpreadAngle = Vector2.new(60, 60)
	embers.Lifetime = NumberRange.new(0.8, 1.3)
	embers.Speed = NumberRange.new(4, 10)
	embers.Drag = 2.5
	embers.Acceleration = Vector3.new(0, 5, 0)
	embers.Size = numbers({ 0, 0.36, 0.7, 0.3, 1, 0 })
	embers.Transparency = numbers({ 0, 0, 0.3, 0.6, 0.45, 0, 0.65, 0.7, 0.8, 0.1, 1, 1 })
	embers.Color = ramp(C.GREEN_HOT, C.GREEN, C.GREEN_DEEP)
	embers.LightEmission = 0.7

	return made
end

local function newThrow(name: string, color: Color3, deep: Color3, light: number, opacity: number, parent: Attachment)
	local throw = creatureFx.NewEmitter(name, SPRITES.PUFF, parent)
	throw.EmissionDirection = Enum.NormalId.Front
	throw.SpreadAngle = Vector2.new(22, 7)
	throw.Lifetime = NumberRange.new(0.7, 1.1)
	throw.Speed = NumberRange.new(40, 70)
	throw.Drag = 8
	throw.Acceleration = Vector3.new(0, 1.5, 0)
	throw.RotSpeed = NumberRange.new(-40, 40)
	throw.Size = numbers({ 0, 1.2, 0.25, 2.6, 1, 3.6 })
	throw.Transparency = numbers({ 0, 1 - opacity, 0.4, 1 - opacity * 0.8, 1, 1 })
	throw.Color = ramp(color, deep)
	throw.LightEmission = light
	local list = ringThrows[name] or {}
	ringThrows[name] = list
	table.insert(list, throw)
end

local function buildRing(): Part
	local holder = dinoFx.HiddenPart("DinoRing", Vector3.one * 0.2)
	for way = 1, RING_WAYS do
		local attachment = Instance.new("Attachment")
		attachment.CFrame = CFrame.Angles(0, (way - 1) / RING_WAYS * 2 * math.pi, 0)
		attachment.Parent = holder
		newThrow("RingSand", C.SAND_PALE, C.SAND_DEEP, 0, 0.65, attachment)
		newThrow("RingGreen", C.GREEN, C.GREEN_DEEP, 0.5, 0.5, attachment)
	end
	holder.Parent = Workspace.Terrain
	return holder
end

-- `count` of the shared burst `name` (Sand, Grains, Bone, Linen, Glow, Core, Bars, Pixels, Embers) at `at`, thrown up or
-- along `direction`. An emitter fired at two places in one frame draws only one of them: a kind that throws the same
-- burst twice a frame staggers them (creatureFx.Later) or makes its own (creatureFx.NewEmitter).
function dinoFx.Burst(name: string, count: number, at: Vector3, direction: Vector3?)
	if count <= 0 then return end
	local made = anchor or build()
	anchor = made
	burstHost.Place(
		made,
		if direction and direction.Magnitude > 1e-3
			then CFrame.lookAt(at, at + direction) * CFrame.Angles(-math.pi / 2, 0, 0)
			else CFrame.new(at)
	)
	fxBudget.Emit(bursts[name], count, at)
end

-- A flat ring thrown out over the floor round `at`: "RingSand" or "RingGreen", `count` from each of its eight throws,
-- `scale` its reach (1 is about 12 studs). A new scale is a write an emitter: keep to a few.
function dinoFx.Ring(name: string, count: number, at: Vector3, scale: number)
	if count <= 0 then return end
	local holder = ringHolder or buildRing()
	ringHolder = holder
	holder.CFrame = CFrame.new(at)
	local throws = ringThrows[name]
	if ringScales[name] ~= scale then
		ringScales[name] = scale
		for _, throw in throws do
			throw.Speed = NumberRange.new(40 * scale, 70 * scale)
		end
	end
	for _, throw in throws do
		fxBudget.Emit(throw, count, at)
	end
end

-- Whether the camera has `at` out of its picture.
local function isUnseen(at: Vector3): boolean
	local camera = Workspace.CurrentCamera
	if not camera then return false end
	local _, isIn = camera:WorldToViewportPoint(at)
	return not isIn
end

-- NewThrower's with `unseen` copies more, for what is thrown out of the camera's view alone; and what builds one of them all a call, ahead of
-- the fight: true once all are there.
local function newApart(name: string, copies: number, describe: TDescribe, unseen: number): (TThrow, () -> boolean)
	local anchors: { Attachment } = {}
	local layers: { [string]: { ParticleEmitter } } = {}
	local turn, aside = 0, 0
	-- What each unseen copy threw last.
	local thrown: { [number]: { ParticleEmitter } } = {}

	local function warm(): boolean
		local copy = #anchors + 1
		if copy > copies + unseen then return true end
		local host = burstHost.New(name)
		anchors[copy] = host
		describe(function(layerName, texture, set)
			local emitter = creatureFx.NewEmitter(layerName, texture, host)
			emitter.EmissionDirection = Enum.NormalId.Top
			set(emitter)
			local list = layers[layerName] or {}
			layers[layerName] = list
			list[copy] = emitter
		end)
		return copy == copies + unseen
	end

	return function(at, direction, list)
		for _ = #anchors + 1, copies + unseen do
			warm()
		end
		local copy: number
		if isUnseen(at) then
			aside = aside % unseen + 1
			copy = copies + aside
			-- What it left out of view has not aged: gone before it moves, or a camera that turns there finds it hanging.
			local left = thrown[copy]
			if left then
				for _, emitter in left do
					emitter:Clear()
				end
				table.clear(left)
			else
				thrown[copy] = {}
			end
		else
			turn = turn % copies + 1
			copy = turn
		end
		local way = if direction and direction.Magnitude > 1e-3 then direction.Unit else UP
		-- Straight up or down there is no side to look along.
		burstHost.Place(
			anchors[copy],
			if math.abs(way.Y) > 0.999
				then CFrame.new(at) * (if way.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0))
				else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
		)
		for _, entry in list do
			if entry[2] <= 0 then continue end
			local emitter = layers[entry[1]][copy]
			fxBudget.Emit(emitter, entry[2], at)
			if copy > copies then table.insert(thrown[copy], emitter) end
		end
	end,
		warm
end

-- A thrower of layers of its owner's own, `describe` telling each one ({ its name, its sprite, its look }) the first time
-- one is thrown. Each is made `copies` times and taken in turn, so throws at several places in one frame all draw.
-- With `unseen` so many copies more are kept for throws out of the camera's view: there an emitter stops ageing its particles, so one moved from
-- a throw in view to one behind the player leaves the first hanging in the air (kitLayers.KeepApart).
function dinoFx.NewThrower(
	name: string,
	copies: number,
	describe: TDescribe,
	unseen: number?
): (TThrow, (() -> boolean)?)
	if unseen then return newApart(name, copies, describe, unseen) end
	local anchors: { Attachment } = {}
	local layers: { [string]: { ParticleEmitter } } = {}
	local turn = 0

	local function buildLayers()
		for copy = 1, copies do
			local host = burstHost.New(name)
			anchors[copy] = host
			describe(function(layerName, texture, set)
				local emitter = creatureFx.NewEmitter(layerName, texture, host)
				emitter.EmissionDirection = Enum.NormalId.Top
				set(emitter)
				local list = layers[layerName] or {}
				layers[layerName] = list
				list[copy] = emitter
			end)
		end
	end

	return function(at, direction, list)
		if #anchors == 0 then buildLayers() end
		turn = turn % copies + 1
		local way = if direction and direction.Magnitude > 1e-3 then direction.Unit else UP
		-- Straight up or down there is no side to look along.
		burstHost.Place(
			anchors[turn],
			if math.abs(way.Y) > 0.999
				then CFrame.new(at) * (if way.Y > 0 then CFrame.identity else CFrame.Angles(math.pi, 0, 0))
				else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
		)
		for _, entry in list do
			if entry[2] > 0 then fxBudget.Emit(layers[entry[1]][turn], entry[2], at) end
		end
	end
end

-- What share of its solid pieces a blow stands on this device.
function dinoFx.SolidShare(): number
	return math.max(fxBudget.Share(), LEAST_SOLID)
end

-- Templates of the floor's stud bricks at `sizes`, for ThrowRocks: small beside the slabs, or they hide the body that
-- threw them.
function dinoFx.Chunks(name: string, sizes: { Vector3 }): { BasePart }
	local made = table.create(#sizes)
	for i, size in sizes do
		local chunk = creatureFx.Rubble()[1]:Clone()
		chunk.Name = `{name}{i}`
		chunk.Size = size
		made[i] = chunk
	end
	return made
end

-- `chunks` (Chunks) in turn thrown out of the floor round `at` in its `color`, all ways or most of them along Way.
function dinoFx.ThrowRocks(pool: thrownPieces.TPool, chunks: { BasePart }, at: Vector3, color: Color3, throw: TRocks)
	local count = throw.Count
	local wanted = math.round(count * dinoFx.SolidShare())
	for i = 1, thrownPieces.Allowed(pool, wanted, creatureFx.DistanceTo(at)) do
		local angle = (i + random:NextNumber(-0.3, 0.3)) / count * 2 * math.pi
		local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
		local flat = if throw.Way then (throw.Way + around * 0.6).Unit else around
		thrownPieces.Throw(
			pool,
			chunks[i % #chunks + 1],
			color,
			at + around * throw.Reach + UP * throw.Lift,
			flat * throw.Out * random:NextNumber(0.6, 1.15) + UP * throw.Up * random:NextNumber(0.65, 1.1),
			at.Y
		)
	end
end

local function newFlash(): TFlash
	local host = dinoFx.HiddenPart("DinoFlash", Vector3.one * 0.2)
	local light = Instance.new("PointLight")
	light.Color = C.GREEN_HOT
	light.Range = 22
	light.Brightness = 0.45
	light.Enabled = false
	light.Parent = host
	host.Parent = Workspace.Terrain
	return { Light = light, Lit = 0 }
end

-- The world lit green for a blink by a blow at `at`.
function dinoFx.Flash(at: Vector3)
	if not creatureFx.IsNear(at, LIGHT_NEAR) then return end
	local flash = flashes[flashNext] or newFlash()
	flashes[flashNext] = flash
	flashNext = flashNext % LIGHTS + 1
	local host = flash.Light.Parent :: Part
	host.Position = at
	flash.Light.Enabled = true
	flash.Lit += 1
	local lit = flash.Lit
	creatureFx.Later(LIGHT_SECONDS, function()
		-- Taken again meanwhile, it is that blow's to put out.
		if flash.Lit == lit then flash.Light.Enabled = false end
	end)
end

return dinoFx
