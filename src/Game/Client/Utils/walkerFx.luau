-- What the Nest Walker breaks and spills (its kind in CreaturesController times it): the floor under its hoofs and its
-- belly, and its eggs: hit, burst, opening, and what flies out of them. An egg popped is the loudest thing here: it is
-- the player's right answer. Stepped by its kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
-- Up through PlayerScripts (this module runs there), the copies that run (see HudController).
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local thrownPieces = require(script.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local creatureFx = require(script.Parent.creatureFx)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)

local walkerFx = {}

local C = creatureFx.COLORS
local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local UP = Vector3.yAxis
local LIGHT = creatureFx.LIGHTS.Egg

local Tune = table.freeze({
	-- Each layer is taken from these many copies in turn: two bursts of it in one frame both draw.
	COPIES = 4,
	MAX_PIECES = 44,
	-- Pieces of shell and yolk are never thinner than this share: they are what a popped egg is.
	LEAST_SHARE = 0.5,
})

local layers: { [string]: { ParticleEmitter } } = {}
local anchors: { Attachment } = {}
local turn = 0
local pieces: thrownPieces.TPool? = nil
local random = Random.new()

local function layer(name: string, texture: string, parent: Attachment, set: (ParticleEmitter) -> ())
	local emitter = creatureFx.NewEmitter(name, texture, parent)
	set(emitter)
	local list = layers[name]
	if not list then
		list = {}
		layers[name] = list
	end
	table.insert(list, emitter)
end

local function build()
	for _ = 1, Tune.COPIES do
		local anchor = Instance.new("Attachment")
		anchor.Name = "WalkerBursts"
		anchor.Parent = Workspace.Terrain
		table.insert(anchors, anchor)

		-- Dust pressed out from under a weight, low and out.
		layer("Press", SPRITES.PUFF, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(82, 82)
			it.Lifetime = NumberRange.new(0.55, 0.95)
			it.Speed = NumberRange.new(9, 20)
			it.Drag = 5
			it.Size = numbers({ 0, 1.1, 0.3, 2.6, 1, 3.6 })
			it.Transparency = numbers({ 0, 0.2, 0.5, 0.45, 1, 1 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK, C.ROCK_DEEP)
			it.LightEmission = 0
		end)
		-- The wave of it a blow of hers sends out: big, flat, and slowing hard.
		layer("Billow", SPRITES.PUFF, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(24, 24)
			it.Lifetime = NumberRange.new(0.8, 1.35)
			it.Speed = NumberRange.new(26, 46)
			it.Drag = 5
			it.Acceleration = Vector3.new(0, 2, 0)
			it.Size = numbers({ 0, 2, 0.25, 4.6, 1, 6.6 })
			it.Transparency = numbers({ 0, 0.25, 0.4, 0.6, 1, 1 })
			it.Color = ramp(C.ROCK_PALE, C.ROCK_PALE, C.ROCK)
			it.LightEmission = 0
		end)
		-- An egg's shell in bits, that fly and fall: dry, never what was in it (red bits thrown off her read as blood).
		layer("Shell", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(62, 62)
			it.Lifetime = NumberRange.new(0.5, 0.95)
			it.Speed = NumberRange.new(14, 38)
			it.Drag = 1.2
			it.Acceleration = Vector3.new(0, -62, 0)
			it.Size = numbers({ 0, 0.7, 0.25, 1.15, 0.7, 0.9, 1, 0 })
			it.Color = ramp(C.SILK, C.BONE, C.BONE_DEEP)
			it.LightEmission = 0
		end)
		-- The same, a little of it: an egg hit, or straining.
		layer("Flakes", SPRITES.BLOCK, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(70, 70)
			it.Lifetime = NumberRange.new(0.35, 0.6)
			it.Speed = NumberRange.new(7, 17)
			it.Acceleration = Vector3.new(0, -48, 0)
			it.Size = numbers({ 0, 0.55, 0.3, 0.6, 1, 0 })
			it.Color = ramp(C.BONE, C.BONE_DEEP)
			it.LightEmission = 0
		end)
		-- The light in an egg, through its shell.
		layer("Heart", SPRITES.SOFT, anchor, function(it)
			it.Lifetime = NumberRange.new(0.2, 0.26)
			it.Speed = NumberRange.new(0)
			it.Size = numbers({ 0, 2.8, 0.4, 4.4, 1, 3 })
			it.Transparency = numbers({ 0, 0.9, 0.3, 0.45, 1, 1 })
			it.Color = ramp(LIGHT.Hot, LIGHT.Full, LIGHT.Deep)
			it.LightEmission = 1
			it.ZOffset = 1.5
		end)
		-- Bone dust breathed out of an empty cup: she is enraged. Pale: red, it is a wound smoking.
		layer("Fume", SPRITES.PUFF, anchor, function(it)
			it.EmissionDirection = Enum.NormalId.Top
			it.SpreadAngle = Vector2.new(16, 16)
			it.Lifetime = NumberRange.new(0.6, 1)
			it.Speed = NumberRange.new(7, 13)
			it.Drag = 1.6
			it.Size = numbers({ 0, 0.7, 0.4, 1.7, 1, 2.6 })
			it.Transparency = numbers({ 0, 0.25, 0.5, 0.55, 1, 1 })
			it.Color = ramp(C.SILK, C.SILK_DEEP, C.ROCK_DEEP)
			it.LightEmission = 0
		end)
	end
end

-- `list`: a layer a line, { name, count }, thrown together from one copy at `at`, up or along `direction`.
local function throw(at: Vector3, direction: Vector3?, list: { { any } })
	if #anchors == 0 then build() end
	turn = turn % Tune.COPIES + 1
	local way = if direction and direction.Magnitude > 1e-3 then direction.Unit else UP
	anchors[turn].WorldCFrame = if math.abs(way.Y) > 0.999
		then CFrame.new(at)
		else CFrame.lookAt(at, at + way) * CFrame.Angles(-math.pi / 2, 0, 0)
	for _, entry in list do
		if entry[2] > 0 then fxBudget.Emit(layers[entry[1]][turn], entry[2], at) end
	end
end

local function piecePool(): thrownPieces.TPool
	local pool = pieces or thrownPieces.NewPool("WalkerPieces", Tune.MAX_PIECES)
	pieces = pool
	return pool
end

-- `count` stud pieces in `colors` in turn, thrown out at `out` and up at `up` studs a second from round `at`; over the
-- floor's own colour with none.
local function throwPieces(at: Vector3, count: number, out: number, up: number, colors: { Color3 }?)
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local pool = piecePool()
	local color, floor = creatureFx.FloorAt(at)
	local floorY = if floor then floor.Y else thrownPieces.FloorUnder(at)
	local wanted = math.round(count * math.max(fxBudget.Share(), Tune.LEAST_SHARE))
	local template = creatureFx.Rubble()[1]
	for i = 1, thrownPieces.Allowed(pool, wanted, (camera.Focus.Position - at).Magnitude) do
		local angle = (i + random:NextNumber(-0.35, 0.35)) / count * 2 * math.pi
		local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
		thrownPieces.Throw(
			pool,
			template,
			if colors then colors[(i - 1) % #colors + 1] else color,
			at + around * 0.7,
			around * out * random:NextNumber(0.6, 1.2) + UP * up * random:NextNumber(0.7, 1.15),
			floorY
		)
	end
end

-- A wave of dust out from under what fell at `at`, `count` puffs each of six ways, from `radius` out.
local function billow(at: Vector3, radius: number, count: number)
	-- Three at a time, so no copy is thrown twice in a frame.
	for i = 0, 5 do
		creatureFx.Later(i // 3 * 0.02, function()
			local angle = (i * 2 + i // 3) * math.pi / 3
			local around = Vector3.new(math.sin(angle), 0, math.cos(angle))
			throw(at + around * radius + UP * 0.6, around + UP * 0.22, { { "Billow", count }, { "Press", 3 } })
		end)
	end
end

-- A hoof set down at `at` as it walks.
function walkerFx.Footfall(at: Vector3)
	throw(at + UP * 0.2, nil, { { "Press", 4 } })
	creatureFx.Burst("Gravel", 2, at + UP * 0.2)
	creatureFx.Shake(at, 0.42, 34)
end

-- A fore hoof hauled off the floor at `at` for its Stomp.
function walkerFx.Lift(at: Vector3)
	throw(at + UP * 0.2, nil, { { "Press", 3 } })
end

-- Both fore hoofs come down at `hoofs`, `ahead` (flat unit) of it.
function walkerFx.Stomp(hoofs: { Vector3 }, ahead: Vector3)
	for i, at in hoofs do
		throw(at + UP * 0.3, nil, { { "Press", 9 } })
		creatureFx.Crater(at, 3.4, 1.5, 0.6)
		throw(at + UP * 0.6, ahead + UP * 0.35, { { "Billow", 5 } })
		throwPieces(at + UP, 6, 15, 34)
		-- A shared burst thrown at two places in one frame draws at one: the second hoof is a frame behind.
		creatureFx.Later((i - 1) * 0.02, function()
			creatureFx.Burst("Gravel", 14, at + UP * 0.4)
			creatureFx.Burst("Bars", 6, at + UP * 0.4, nil, "Egg")
			creatureFx.Ring("RingRock", 2, at + UP * 0.4, 0.8)
		end)
		creatureFx.Shake(at, 2, 58)
	end
	-- What it does to the floor runs on ahead between them, nearest first.
	local middle = (hoofs[1] + hoofs[#hoofs]) / 2
	for i = 1, 3 do
		creatureFx.Later(i * 0.045, function()
			throw(middle + ahead * i * 2.4 + UP * 0.4, ahead + UP * 0.35, { { "Press", 5 }, { "Billow", 3 } })
		end)
	end
end

-- Its belly comes down on the floor at `at`, `radius` wide.
function walkerFx.Crush(at: Vector3, radius: number)
	throw(at + UP * 0.4, nil, { { "Press", 14 } })
	creatureFx.Burst("Gravel", 20, at + UP * 0.6)
	creatureFx.Burst("Bars", 12, at + UP * 0.5, nil, "Egg")
	creatureFx.Ring("RingRock", 4, at + UP * 0.5, 1.3)
	creatureFx.Crater(at, radius - 0.6, 1.8, 0.75)
	throwPieces(at + UP, 10, 22, 26)
	creatureFx.Shake(at, 2.8, 64)
	billow(at, radius * 0.7, 5)
end

-- A shot into an egg at `at` from `from`.
function walkerFx.EggHit(at: Vector3, from: Vector3?)
	local back = if from then (from - at).Unit + UP * 0.8 else UP
	throw(at, back, { { "Flakes", 5 }, { "Heart", 1 } })
	creatureFx.Burst("Bone", 2, at, back)
end

-- An egg bursts at `at`: white-hot on its first frame, its shell all over her back, embers after.
function walkerFx.EggPop(at: Vector3)
	creatureFx.Burst("Core", 2, at, nil, "Egg")
	creatureFx.Burst("Glow", 3, at, nil, "Egg")
	creatureFx.Burst("Bars", 14, at, nil, "Egg")
	throw(at, nil, { { "Shell", 26 }, { "Heart", 2 } })
	creatureFx.Burst("Bone", 12, at)
	throwPieces(at, 10, 15, 26, { C.BONE, C.SILK, C.BONE_DEEP, C.BONE })
	creatureFx.Shake(at, 1.5, 70)
	-- A second, smaller burst a beat after, then what is left of its light.
	creatureFx.Later(0.09, function()
		throw(at - UP * 0.6, nil, { { "Shell", 12 }, { "Heart", 1 } })
	end)
	creatureFx.Later(0.2, function()
		creatureFx.Burst("Embers", 12, at, nil, "Egg")
		throw(at - UP * 0.8, nil, { { "Fume", 3 }, { "Flakes", 6 } })
	end)
end

-- An egg about to open at `at`, `u` (0 to 1) of the way: its light beats quicker, its shell gives.
function walkerFx.Strain(at: Vector3, u: number)
	throw(at, nil, { { "Heart", if u > 0.6 then 2 else 1 }, { "Flakes", math.round(1 + 4 * u) } })
	if u > 0.35 then creatureFx.Burst("Bone", 2, at + UP) end
end

-- It opens at `at`: its shell goes up and out.
function walkerFx.Hatch(at: Vector3)
	creatureFx.Burst("Core", 1, at + UP, nil, "Egg")
	creatureFx.Burst("Glow", 2, at + UP, nil, "Egg")
	throw(at + UP * 0.5, nil, { { "Shell", 18 }, { "Fume", 3 } })
	creatureFx.Burst("Bone", 9, at + UP * 0.5)
	throwPieces(at, 5, 11, 20, { C.BONE, C.BONE_DEEP })
	creatureFx.Shake(at, 0.8, 50)
end

-- A hatchling in the air at `at`: shell coming off it.
function walkerFx.Shed(at: Vector3)
	throw(at, nil, { { "Flakes", 2 } })
end

-- And down on the floor at `at`.
function walkerFx.Land(at: Vector3)
	throw(at + UP * 0.2, nil, { { "Press", 4 }, { "Flakes", 5 } })
	creatureFx.Shake(at, 0.35, 26)
end

-- One breath of her rage out of the empty cup at `at`.
function walkerFx.Fume(at: Vector3)
	throw(at, nil, { { "Fume", 2 }, { "Flakes", 1 } })
end

-- Her weight on the floor at `at` as she dies, or as she comes out of it; `strength` 1 her belly.
function walkerFx.Fall(at: Vector3, strength: number)
	throw(at + UP * 0.3, nil, { { "Press", math.round(14 * strength) } })
	creatureFx.Burst("Gravel", math.round(14 * strength), at + UP * 0.4)
	creatureFx.Shake(at, 2.6 * strength, 64)
	if strength < 1 then return end
	creatureFx.Ring("RingRock", 4, at + UP * 0.5, 1.2)
	creatureFx.Crater(at, 7, 2, 0.75)
	billow(at, 4.5, 4)
end

-- Once a frame, on the match's clock.
function walkerFx.Step()
	if pieces then thrownPieces.Step(pieces, TimeCore.TimeScale) end
end

-- What it is made of built ahead, a piece a call: true once it is.
function walkerFx.Warm(): boolean
	if #anchors == 0 then
		build()
		return false
	end
	return thrownPieces.Warm(piecePool(), { creatureFx.Rubble()[1] })
end

return walkerFx
