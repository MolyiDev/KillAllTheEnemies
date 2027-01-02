-- All that is thrown, lit and breathing round the lava: the blows from under and the roof's dust, the burst it breaks out
-- in, what each front throws as it runs, a fall's foot; and what stays, calm, near the view alone: a few lamps that
-- breathe, a few embers, slow bubbles that swell and pop. House sprites and thrown bricks (VFX.md 30), through fxBudget.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local bore = require(script.Parent.Parent.Parent.bore)
local deepLamps = require(script.Parent.Parent.Parent.deepLamps)
local coreField = require(ReplicatedStorage.Shared.Utils.coreField)
local Bin = require(script.Parent.Bin)
local Pour = require(script.Parent.Pour)
local pieces = require(script.Parent.Parent.Pieces)
local Shade = require(script.Parent.Shade)
local Pace = require(script.Parent.Pace)
local Tune = require(script.Parent.Tune)
local burstHost = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local scaledEmitters = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local thrownPieces = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)
local voxels = require(script.Parent.Parent.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local Air = {}

local UP = Vector3.yAxis
local BLACK = Color3.new()
local Flame = houseFire.Flame
local SPRITES = Tune.SPRITES
-- Paler than the lava: an orange lamp turned yellow and skin-coloured heads orange.
local LIGHT = Color3.fromRGB(255, 204, 158)
local DUST = Color3.fromRGB(118, 134, 156)

-- Lamps: this many in range at once by the graphics' share, over places of the lava at least APART from each other.
local LAMPS = 6
local APART = 34
local LAMP_RANGE = 32
local LAMP_UP = 5
local LAMP = 0.26
local LAMP_BREATH = 0.04
local LAMP_FADE = 1.6
-- The burst's own flash, on the first of them.
local FLASH, FLASH_RANGE, FLASH_SECONDS = 0.8, 60, 1.1
-- Embers off this many places near the view, so many a second each at rest, and as the lava runs.
local EMBERS = 4
local EMBER_RATE, EMBER_RUN = 3.2, 11
-- Bubbles at once, how long one swells, in how many steps, how wide it gets.
local BUBBLES = 5
local BUBBLE_SECONDS = 1.5
local BUBBLE_STEPS = 7
local BUBBLE_WIDE = NumberRange.new(1.6, 3.4)
local BUBBLE_REACH = 75
local LAKE_WIDE = 45
-- The roof sheds at spots this far apart, out to REACH.
local SHED_STEP, SHED_REACH = 20, 95
-- An emitter fired twice in a frame draws one of the two: as many as a landmark's landing asks for at once.
local JETS = 26
-- Dark crystals coming to pieces at once, and their colour.
local SHARDS = 6
local SHARD = Color3.fromRGB(58, 92, 156)

type TLampSpot = { At: Vector3, From: number, Weight: number, Wide: Vector3? }
type TLamp = { Part: Part, Light: PointLight, Spot: TLampSpot?, Shown: number, Written: number, Phase: number }
type TBubble = { Low: Part, High: Part, From: number, At: Vector3, Wide: number, Step: number, Seconds: number }
type TJet = { At: Attachment, Fire: ParticleEmitter, Dust: ParticleEmitter, Cloud: ParticleEmitter }
type TShed = { At: Attachment, Dust: ParticleEmitter, Grit: ParticleEmitter }

-- What is left of the lamps, the embers and the bubbles as the core dies (Dead).
Air.Life = 1
-- The core dies: nothing new of the lava's comes up from here on, and what is lit only goes out.
Air.IsOver = false
-- So many of the six lamps are somebody else's of this stage (Glow).
Air.Given = 0
-- A warning is up: it has a lamp of its own (TelegraphController), and six are the most there may be, so one of these goes out for it.
Air.IsWarned = false
-- While a giant's tide lies over the stage's own lava: how high at a place, nil where nothing can come up (Tide).
Air.Lake = nil :: ((x: number, z: number) -> number?)?
-- (shake, seconds, lens punch?), at a point: its owner's to do.
Air.OnFeel = function(_at: Vector3, _shake: number, _seconds: number, _punch: number?) end

local folder: Instance? = nil
local field: coreField.TField? = nil
local particles = scaledEmitters.New()
local random = Random.new()
local spots: { TLampSpot } = {}
local lamps: { TLamp } = {}
local bubbles: { TBubble } = {}
local freeBubbles: { TBubble } = {}
-- Circles nothing of the lava's rises in (Quiet).
local quiets: { { X: number, Z: number, Radius: number } } = {}
local hotBoxes: { coreField.TBox } = {}
local nextBubbleAt = 0
local embers: { { Part: Part, Emitter: ParticleEmitter, Spot: TLampSpot?, Rate: number } } = {}
local jets: { TJet } = {}
local nextJet = 1
local sheds: { TShed } = {}
local nextShed = 1
local shards: { { Part: Part, Shards: ParticleEmitter, Dust: ParticleEmitter } } = {}
local nextShard = 1
local shedding: { { From: Vector3, At: number } } = {}
local burst: { [string]: ParticleEmitter } = {}
local burstAt: Attachment? = nil
local knocked, hasBurst = 0, false
local nextBox = 1
local lookedAt = -1
local rumbleAt = 0
local splashes: { { Emitter: ParticleEmitter, At: Vector3, From: number, Rate: number } } = {}
local floorBlock: Part? = nil
local crumb: Part? = nil
local hotChunk: Part? = nil
local floorColor = DUST

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function varied(points: { number }, loose: number): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[#keys + 1] = NumberSequenceKeypoint.new(points[i], points[i + 1], points[i + 1] * loose)
	end
	return NumberSequence.new(keys)
end

local function newEmitter(name: string, texture: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	if texture == SPRITES.BLOCK then voxels.Dress(emitter) end
	if texture == SPRITES.PUFF then houseFire.Sheet(emitter) end
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0)
	emitter.EmissionDirection = Enum.NormalId.Top
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- Drops of it thrown up, white-hot to deep red, falling back.
local function dropsOf(
	name: string,
	parent: Instance,
	size: number,
	speed: NumberRange,
	spread: number
): ParticleEmitter
	local drops = newEmitter(name, SPRITES.BLOCK, parent)
	drops.SpreadAngle = Vector2.new(spread, spread)
	drops.Lifetime = NumberRange.new(0.7, 1.5)
	drops.Speed = speed
	drops.Drag = 0.6
	drops.Acceleration = -UP * 78
	drops.Size = varied({ 0, size, 0.3, size * 0.95, 0.75, size * 0.6, 1, 0 }, 0.35)
	drops.Color = houseFire.RAMP
	drops.LightEmission = 0.5
	drops.Brightness = 1.3
	return drops
end

-- A column of lava out of the floor: studded cubes, great slow ones across all of its foot, its wall over them, small quick ones out of its middle, and
-- its dark skin among them. It stands for as long as it is pumped (Pump), and what is up then falls back by itself.
export type TFountain = {
	Part: Part,
	Foot: ParticleEmitter,
	Wall: ParticleEmitter,
	Tips: ParticleEmitter,
	Skin: ParticleEmitter,
	Heat: ParticleEmitter,
}
local FOUNTAIN_FALL = 78
local SKIN = ColorSequence.new(Flame.Burnt, Flame.BurntDark)
-- Past white already: so much of it at once, white-hot, is one yellow ball.
local THROWN = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Flame.Amber),
	ColorSequenceKeypoint.new(0.2, Flame.Orange),
	ColorSequenceKeypoint.new(0.6, Flame.Red),
	ColorSequenceKeypoint.new(1, Flame.BurntDark),
})

local function sizesOf(size: number): NumberSequence
	return varied({ 0, size * 0.3, 0.1, size * 0.85, 0.3, size, 1, size * 0.5 }, 0.42)
end

-- One `wide` across its foot, of cubes `cube` big.
function Air.NewFountain(name: string, home: Instance, wide: number, cube: number): TFountain
	local part = Instance.new("Part")
	part.Name = name
	part.Anchored = true
	part.CanCollide, part.CanQuery, part.CanTouch, part.CastShadow = false, false, false, false
	part.Transparency = 1
	part.Size = Vector3.new(wide, 0.2, wide)
	local middle = Instance.new("Attachment")
	middle.Parent = part
	local function layer(own: string, parent: Instance, size: number, spread: number): ParticleEmitter
		local emitter = newEmitter(own, SPRITES.BLOCK, parent)
		emitter.SpreadAngle = Vector2.new(spread, spread)
		emitter.Acceleration = -UP * FOUNTAIN_FALL
		emitter.Size = sizesOf(size)
		emitter.Color = THROWN
		emitter.LightEmission = 0.4
		emitter.Brightness = 1.5
		return emitter
	end
	local skin = layer("Skin", part, cube * 0.8, 13)
	skin.Color, skin.LightEmission, skin.Brightness = SKIN, 0, 1
	local heat = newEmitter("Heat", SPRITES.SOFT, middle)
	heat.SpreadAngle = Vector2.new(20, 20)
	heat.Lifetime = NumberRange.new(0.3, 0.5)
	heat.Speed = NumberRange.new(6, 16)
	heat.Size = numbers({ 0, wide * 0.9, 0.4, wide * 1.5, 1, wide * 1.7 })
	heat.Transparency = numbers({ 0, 1, 0.2, 0.74, 0.6, 0.82, 1, 1 })
	heat.Color = ColorSequence.new(Flame.Amber, Flame.Red)
	heat.LightEmission = 0.25
	heat.ZOffset = -3
	part.Parent = home
	return {
		Part = part,
		Foot = layer("Foot", part, cube * 1.5, 4),
		Wall = layer("Wall", middle, cube, 9),
		Tips = layer("Tips", middle, cube * 0.62, 7),
		Skin = skin,
		Heat = heat,
	}
end

local function pumpLayer(emitter: ParticleEmitter, count: number, slow: number, fast: number, at: Vector3)
	emitter.Speed = NumberRange.new(slow, fast)
	-- Under the lava or the floor again by the end of it.
	local lasts = 2 * fast / FOUNTAIN_FALL
	emitter.Lifetime = NumberRange.new(lasts * 0.85, lasts * 1.1)
	fxBudget.Emit(emitter, count, at)
end

-- One throb of it, `high` at its tips, `count` cubes of its wall. (Each layer goes at many speeds: that fills it from the floor up.)
function Air.Pump(fountain: TFountain, high: number, count: number)
	local at = fountain.Part.Position
	local speed = math.sqrt(2 * FOUNTAIN_FALL * math.max(high, 0.5))
	pumpLayer(fountain.Foot, count * 0.5, speed * 0.25, speed * 0.6, at)
	pumpLayer(fountain.Wall, count, speed * 0.5, speed * 0.95, at)
	pumpLayer(fountain.Tips, count * 0.7, speed * 0.78, speed * 1.06, at)
	pumpLayer(fountain.Skin, count * 0.45, speed * 0.3, speed * 0.9, at)
	fxBudget.Emit(fountain.Heat, 1, at)
end

local function dustOf(name: string, parent: Instance, grown: number, fall: number): ParticleEmitter
	local dust = newEmitter(name, SPRITES.PUFF, parent)
	dust.SpreadAngle = Vector2.new(80, 80)
	dust.Lifetime = NumberRange.new(0.9, 1.7)
	dust.Speed = NumberRange.new(4, 12)
	dust.Drag = 2.6
	dust.Acceleration = UP * fall
	dust.Size = numbers({ 0, 1.6 * grown, 0.35, 3.6 * grown, 1, 5.4 * grown })
	dust.Transparency = numbers({ 0, 0.4, 0.4, 0.62, 1, 1 })
	dust.Rotation = NumberRange.new(0, 360)
	dust.RotSpeed = NumberRange.new(-30, 30)
	dust.Color = ColorSequence.new(floorColor:Lerp(Color3.new(1, 1, 1), 0.2), floorColor:Lerp(BLACK, 0.15))
	dust.LightInfluence = 0.7
	return dust
end

-- What a burst's host is thrown away by.
local function partOf(host: Attachment): BasePart
	return host.Parent :: BasePart
end

local function buildBurst()
	local at = burstHost.New("CoreBurst")
	burstAt = at
	burst.Spout = dropsOf("Spout", at, 2.4, NumberRange.new(44, 98), 13)
	burst.Spray = dropsOf("Spray", at, 1.7, NumberRange.new(22, 52), 52)
	burst.Dust = dustOf("Dust", at, 2, 3)
	burst.Dust.Speed = NumberRange.new(14, 34)
	-- Rolled out low along the floor all round.
	burst.Ring = dustOf("Ring", at, 1.7, 5)
	burst.Ring.SpreadAngle = Vector2.new(88, 88)
	burst.Ring.Speed = NumberRange.new(34, 62)
	burst.Ring.Drag = 2.2
	local soot = houseFire.Soot(newEmitter("Soot", SPRITES.PUFF, at), 11)
	soot.Speed = NumberRange.new(14, 30)
	soot.Lifetime = NumberRange.new(1.4, 2.4)
	burst.Soot = soot
	local core = newEmitter("Core", SPRITES.SOFT, at)
	core.Lifetime = NumberRange.new(0.2)
	core.Speed = NumberRange.new(0)
	core.Size = numbers({ 0, 32, 0.3, 40, 1, 14 })
	core.Transparency = numbers({ 0, 0.15, 0.4, 0.45, 1, 1 })
	core.Color = ColorSequence.new(Flame.Hot, Flame.Orange)
	core.LightEmission = 1
	core.Brightness = 1.6
	core.ZOffset = 3
	burst.Core = core
	-- Light standing in the hole for as long as it spouts.
	local well = newEmitter("Well", SPRITES.SOFT, at)
	well.SpreadAngle = Vector2.new(30, 30)
	well.Lifetime = NumberRange.new(0.5, 0.9)
	well.Speed = NumberRange.new(8, 22)
	well.Drag = 3
	well.Size = numbers({ 0, 9, 0.5, 14, 1, 16 })
	well.Transparency = numbers({ 0, 0.6, 0.4, 0.74, 1, 1 })
	well.Color = ColorSequence.new(Flame.Amber, Flame.Red)
	well.LightEmission = 1
	burst.Well = well
end

local function buildJets()
	for index = 1, JETS do
		local at = burstHost.New("CoreJet")
		local cloud = dustOf("Cloud", at, 2.1, 3)
		-- Seen in a dark cave too.
		cloud.LightInfluence = 0.45
		jets[index] = {
			At = at,
			Fire = dropsOf("Fire", at, 1.1, NumberRange.new(10, 30), 38),
			Dust = dustOf("Dust", at, 0.75, 3),
			Cloud = cloud,
		}
	end
end

local function buildSheds()
	for index = 1, 8 do
		local at = burstHost.New("CoreRoof")
		local dust = dustOf("Dust", at, 1.7, -20)
		dust.EmissionDirection = Enum.NormalId.Bottom
		dust.Lifetime = NumberRange.new(1.4, 2.3)
		local grit = newEmitter("Grit", SPRITES.BLOCK, at)
		grit.EmissionDirection = Enum.NormalId.Bottom
		grit.SpreadAngle = Vector2.new(30, 30)
		grit.Lifetime = NumberRange.new(1, 1.4)
		grit.Speed = NumberRange.new(1, 12)
		grit.Acceleration = -UP * 62
		grit.Size = varied({ 0, 1.2, 0.85, 1, 1, 0 }, 0.4)
		grit.Color = ColorSequence.new(floorColor, floorColor:Lerp(BLACK, 0.35))
		grit.LightInfluence = 1
		sheds[index] = { At = at, Dust = dust, Grit = grit }
	end
end

local function buildShards()
	for index = 1, SHARDS do
		local part = Pour.NewPart("CoreShards", Vector3.one)
		part.Transparency = 1
		part.Parent = folder
		local emitter = newEmitter("Shards", SPRITES.BLOCK, part)
		emitter.EmissionDirection = Enum.NormalId.Bottom
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Lifetime = NumberRange.new(0.5, 0.95)
		emitter.Speed = NumberRange.new(2, 11)
		emitter.Acceleration = -UP * 48
		emitter.Size = varied({ 0, 2.6, 0.3, 2.1, 0.75, 1.2, 1, 0 }, 0.45)
		emitter.Color = ColorSequence.new(SHARD, SHARD:Lerp(BLACK, 0.45))
		emitter.LightInfluence = 0.3
		local dust = dustOf("Dust", part, 0.8, -6)
		dust.Speed = NumberRange.new(1, 5)
		shards[index] = { Part = part, Shards = emitter, Dust = dust }
	end
end

local function buildEmbers()
	for index = 1, EMBERS do
		local part = Pour.NewPart("CoreEmbers", Vector3.new(26, 1, 26))
		part.Transparency = 1
		part.Parent = folder
		local emitter = newEmitter("Embers", SPRITES.BLOCK, part)
		emitter.SpreadAngle = Vector2.new(24, 24)
		emitter.Lifetime = NumberRange.new(2.6, 4.4)
		emitter.Speed = NumberRange.new(2.5, 6)
		emitter.Acceleration = Vector3.new(0.7, 0.9, 0.4)
		emitter.Size = varied({ 0, 0, 0.08, 0.62, 0.7, 0.46, 1, 0 }, 0.35)
		emitter.Color = houseFire.LATE_RAMP
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.4
		embers[index] = { Part = part, Emitter = emitter, Spot = nil, Rate = 0 }
	end
end

local function buildLamps()
	for index = 1, math.max(math.ceil(LAMPS * fxBudget.Share()), 2) do
		local part = Pour.NewPart("CoreLamp", Vector3.one)
		part.Transparency = 1
		part.Parent = folder
		local light = Instance.new("PointLight")
		light.Color, light.Range, light.Brightness, light.Shadows = LIGHT, LAMP_RANGE, 0, false
		light.Enabled = false
		light.Parent = part
		lamps[index] = { Part = part, Light = light, Spot = nil, Shown = 0, Written = 0, Phase = index * 1.7 }
	end
end

local function buildBubbles()
	for index = 1, math.ceil(BUBBLES * fxBudget.Share()) do
		local low, high = Pour.NewPart("BubbleLow", Vector3.one), Pour.NewPart("BubbleHigh", Vector3.one)
		low.Material, high.Material = Enum.Material.Neon, Enum.Material.Neon
		freeBubbles[index] = { Low = low, High = high, From = 0, At = Vector3.zero, Wide = 1, Step = -1, Seconds = 1 }
	end
end

-- Places for the lamps and the embers: the biggest stretches of hot lava, none near another.
local function findSpots(of: coreField.TField)
	local ranked = table.clone(of.Lava)
	local function weigh(box: coreField.TBox): number
		return (box.X1 - box.X0) * (box.Z1 - box.Z0) * (0.3 + box.Heat)
	end
	table.sort(ranked, function(a, b)
		return weigh(a) > weigh(b)
	end)
	local origin = of.Origin
	table.insert(spots, { At = origin + UP * LAMP_UP, From = Tune.BURST, Weight = math.huge })
	for _, box in ranked do
		local at = Vector3.new((box.X0 + box.X1) / 2, box.Y + LAMP_UP, (box.Z0 + box.Z1) / 2)
		local isTaken = false
		for _, spot in spots do
			if (spot.At - at).Magnitude < APART then
				isTaken = true
				break
			end
		end
		if not isTaken then
			table.insert(spots, {
				At = at,
				From = box.At + box.Fill * 0.5,
				Weight = weigh(box),
				Wide = Vector3.new(box.X1 - box.X0, 1, box.Z1 - box.Z0),
			})
		end
	end
	-- A fall lights its wall.
	for _, row in of.Falls do
		local out = CFrame.Angles(0, math.rad(row.yaw), 0).ZVector * 5
		local at = Vector3.new(row.x, row.foot + math.min((row.top - row.foot) * 0.4, 9), row.z) + out
		table.insert(spots, { At = at, From = row.at + 0.6, Weight = 0 })
	end
	for _, box in of.Lava do
		if box.Heat >= 0.55 and math.min(box.X1 - box.X0, box.Z1 - box.Z0) >= 4 then table.insert(hotBoxes, box) end
	end
end

local function readFloor(origin: Vector3)
	-- A pit's floor is far under what its lava comes up to.
	local result = sightCast(origin + UP * 3, -UP * 14)
	local like = if result then result.Instance :: BasePart else nil
	floorColor = if like then like.Color else DUST
	local block = Pour.NewPart("Block", Vector3.new(2, 1.3, 2))
	block.Material = if like then like.Material else Enum.Material.Plastic
	block.MaterialVariant = if like then like.MaterialVariant else ""
	floorBlock = block
	local small = block:Clone()
	small.Size = Vector3.new(0.8, 0.6, 0.7)
	crumb = small
	local hot = Pour.NewPart("Hot", Vector3.new(0.9, 0.9, 0.9))
	hot.Material, hot.Color = Enum.Material.Neon, Tune.HOT
	hotChunk = hot
end

local function distanceTo(at: Vector3): number
	local camera = Workspace.CurrentCamera
	return if camera then (camera.CFrame.Position - at).Magnitude else 0
end

local function throw(
	template: Part?,
	color: Color3?,
	at: Vector3,
	count: number,
	out: NumberRange,
	up: NumberRange,
	floor: number
)
	if not template then return end
	for _ = 1, thrownPieces.Allowed(pieces, count, distanceTo(at)) do
		local turn = random:NextNumber(0, 2 * math.pi)
		local way = Vector3.new(math.cos(turn), 0, math.sin(turn))
		thrownPieces.Throw(
			pieces,
			template,
			if color then color:Lerp(BLACK, random:NextNumber(0, 0.3)) else nil,
			at + way * random:NextNumber(0, 3),
			way * random:NextNumber(out.Min, out.Max) + UP * random:NextNumber(up.Min, up.Max),
			floor
		)
	end
end

-- The roof lets go of its dust all over, out from `from` at `speed`, thinned to `share` of the spots.
local function shedAll(from: Vector3, clock: number, speed: number, share: number)
	if not bore.HasRoof() then return end
	local steps = math.floor(SHED_REACH / SHED_STEP)
	local camera = Workspace.CurrentCamera
	local middle = if camera then camera.CFrame.Position + camera.CFrame.LookVector * 40 else from
	for x = -steps, steps do
		for z = -steps, steps do
			if random:NextNumber() > share then continue end
			local at = Vector3.new(
				middle.X + (x + random:NextNumber(-0.4, 0.4)) * SHED_STEP,
				from.Y,
				middle.Z + (z + random:NextNumber(-0.4, 0.4)) * SHED_STEP
			)
			table.insert(shedding, { From = at, At = clock + (at - from).Magnitude / speed })
		end
	end
end

local function shedOne(from: Vector3)
	local height = bore.RoofOver(from)
	if not height then return end
	local at = from + UP * (height - 0.5)
	local shed = sheds[nextShed]
	nextShed = nextShed % #sheds + 1
	burstHost.PlaceAt(shed.At, at)
	fxBudget.Emit(shed.Dust, 2, from)
	fxBudget.Emit(shed.Grit, 4, from)
	throw(crumb, floorColor, at, 1, NumberRange.new(0, 4), NumberRange.new(-12, 0), from.Y)
end

local function jetAt(at: Vector3, fire: number, dust: number)
	local jet = jets[nextJet]
	nextJet = nextJet % #jets + 1
	burstHost.PlaceAt(jet.At, at)
	if fire > 0 then fxBudget.Emit(jet.Fire, fire, at) end
	if dust > 0 then fxBudget.Emit(jet.Dust, dust, at) end
end

-- The floor's colour where it broke out.
function Air.FloorColor(): Color3
	return floorColor
end

-- A brick of what broke at `at`, in its colour.
function Air.Brick(color: Color3, at: Vector3, floor: number)
	throw(floorBlock, color, at, 1, NumberRange.new(4, 15), NumberRange.new(10, 28), floor)
end

-- A dark crystal of the map's going to pieces where it hangs: splinters of it all through its body, that fall a little way and
-- are gone.
function Air.Splinter(at: CFrame, size: Vector3)
	if #shards == 0 then return end
	local row = shards[nextShard]
	nextShard = nextShard % #shards + 1
	row.Part.Size, row.Part.CFrame = size, at
	fxBudget.Emit(row.Shards, 26, at.Position)
	fxBudget.Emit(row.Dust, 4, at.Position)
end

-- A clot of lava thrown up.
function Air.Hot(at: Vector3, floor: number)
	throw(hotChunk, nil, at, 1, NumberRange.new(5, 17), NumberRange.new(16, 40), floor)
end

-- A crumb of it, let fall.
function Air.Crumb(color: Color3, at: Vector3, floor: number)
	throw(crumb, color, at, 1, NumberRange.new(0, 4), NumberRange.new(-8, 2), floor)
end

-- One that leaps off the edge of what shakes.
function Air.Chip(color: Color3, at: Vector3, floor: number)
	throw(crumb, color, at, 1, NumberRange.new(4, 10), NumberRange.new(12, 24), floor)
end

function Air.Dust(at: Vector3, count: number)
	jetAt(at, 0, count)
end

-- Something great has come down at `at`: a cloud of dust, and lava with it.
function Air.Splash(at: Vector3, fire: number, dust: number)
	local jet = jets[nextJet]
	jetAt(at, fire, 0)
	fxBudget.Emit(jet.Cloud, dust, at)
end

function Air.Flame(at: Vector3, count: number)
	jetAt(at, count, 1)
end

local function stepShedding(clock: number)
	local most = 2
	for index = #shedding, 1, -1 do
		if clock < shedding[index].At then continue end
		shedOne(shedding[index].From)
		shedding[index] = shedding[#shedding]
		shedding[#shedding] = nil
		most -= 1
		if most == 0 then return end
	end
end

local function stepKnocks(clock: number, origin: Vector3)
	local knock = Tune.Beats.Knocks[knocked + 1]
	if not knock or clock < knock[1] then return end
	knocked += 1
	if clock > knock[1] + 0.15 then return end
	local hard = knock[2]
	Air.OnFeel(origin, 0.5 + 1.1 * hard, 0.35)
	shedAll(origin, clock, 220, 0.1 + 0.2 * hard)
	throw(crumb, floorColor, origin, math.round(9 * hard), NumberRange.new(2, 9), NumberRange.new(12, 26), origin.Y)
	jetAt(origin, 0, math.round(9 * hard))
end

local function breakOut(clock: number, origin: Vector3)
	local at = burstAt
	if not at then return end
	burstHost.PlaceAt(at, origin)
	fxBudget.Emit(burst.Core, 1, origin)
	fxBudget.Emit(burst.Spout, 30, origin)
	fxBudget.Emit(burst.Spray, 28, origin)
	fxBudget.Emit(burst.Dust, 20, origin)
	fxBudget.Emit(burst.Ring, 24, origin)
	fxBudget.Emit(burst.Soot, 8, origin)
	throw(floorBlock, floorColor, origin, 22, NumberRange.new(10, 34), NumberRange.new(34, 66), origin.Y)
	throw(hotChunk, nil, origin, 12, NumberRange.new(8, 26), NumberRange.new(30, 62), origin.Y)
	shedAll(origin, clock, 110, 0.48)
	Air.OnFeel(origin, 3.2, 0.9, 7)
end

-- It goes on spouting, lower and lower, for a while after the burst.
local function stepSpout(clock: number, dt: number, origin: Vector3)
	local age = clock - Tune.BURST
	if age < 0 or age > 2.4 then return end
	local power = (1 - age / 2.4) ^ 1.4 * (0.72 + 0.28 * math.sin(age * 9))
	local count = 40 * power * dt
	if random:NextNumber() < count % 1 then
		count += 1
	end
	if count >= 1 then fxBudget.Emit(burst.Spout, math.floor(count), origin) end
	if random:NextNumber() < 9 * power * dt then fxBudget.Emit(burst.Well, 1, origin) end
end

local function stepFronts(clock: number, of: coreField.TField)
	local thrown = 0
	while of.Lava[nextBox] and clock >= of.Lava[nextBox].At do
		local box = of.Lava[nextBox]
		nextBox += 1
		if clock > box.At + 0.2 or thrown >= 5 then continue end
		thrown += 1
		local at = Vector3.new((box.X0 + box.X1) / 2, box.Y + 0.3, (box.Z0 + box.Z1) / 2)
		jetAt(at, math.round(2 + 4 * box.Heat), 2)
		if random:NextNumber() < 0.4 then
			throw(crumb, floorColor, at, 2, NumberRange.new(3, 10), NumberRange.new(12, 26), box.Y)
		end
	end
	if nextBox <= #of.Lava and nextBox > 1 and clock >= rumbleAt then
		rumbleAt = clock + 0.25
		local box = of.Lava[nextBox]
		Air.OnFeel(Vector3.new(box.X0, box.Y, box.Z0), 0.55, 0.4)
	end
	for _, pool in of.Pools do
		if pool.HasBurst or not pool.at or clock < pool.at then continue end
		pool.HasBurst = true
		if clock > pool.at + 0.3 or not burstAt then continue end
		-- A pool that opens is a smaller breaking out of its own.
		local at = Vector3.new(pool.x, pool.y, pool.z)
		if (at - of.Origin).Magnitude < 16 then continue end
		jetAt(at, 26, 10)
		throw(floorBlock, floorColor, at, 8, NumberRange.new(8, 22), NumberRange.new(26, 48), at.Y)
		Air.OnFeel(at, 1.7, 0.5, 2)
	end
end

local function lampWants(lamp: TLamp, clock: number): number
	local spot = lamp.Spot
	if not spot or clock < spot.From then return 0 end
	local rise = math.min((clock - spot.From) / 1.2, 1)
	return rise * (LAMP + LAMP_BREATH * math.sin(clock * 1.3 + lamp.Phase))
end

local function isQuiet(at: Vector3): boolean
	for _, quiet in quiets do
		if (at.X - quiet.X) ^ 2 + (at.Z - quiet.Z) ^ 2 < quiet.Radius ^ 2 then return true end
	end
	return false
end

-- The spots nearest what is looked at, each lamp and emitter let go of its own only once that is no more among them.
local function chooseSpots(clock: number, focus: Vector3, count: number): { TLampSpot }
	local near = {}
	for _, spot in spots do
		if clock < spot.From - 0.1 or isQuiet(spot.At) then continue end
		local far = (spot.At - focus).Magnitude
		if far < 150 then table.insert(near, { Spot = spot, Far = far }) end
	end
	table.sort(near, function(a, b)
		return a.Far < b.Far
	end)
	local chosen = {}
	for index = 1, math.min(count, #near) do
		chosen[index] = near[index].Spot
	end
	return chosen
end

local function hand(
	holders: { any },
	chosen: { TLampSpot },
	canTake: (holder: any) -> boolean,
	take: (holder: any, spot: TLampSpot) -> ()
)
	local held: { [TLampSpot]: boolean } = {}
	for _, holder in holders do
		if holder.Spot and table.find(chosen, holder.Spot) then
			held[holder.Spot] = true
		else
			holder.Leaving = true
		end
	end
	for _, spot in chosen do
		if held[spot] then continue end
		for _, holder in holders do
			if (not holder.Spot or holder.Leaving) and canTake(holder) then
				holder.Spot, holder.Leaving = spot, false
				take(holder, spot)
				break
			end
		end
	end
end

-- How many of them may be lit: the rest are somebody else's of this stage, a warning's, a giant's.
local function lampsLeft(): number
	return math.max(#lamps - Air.Given - math.max(deepLamps.Held(), if Air.IsWarned then 1 else 0), 0)
end

local function countLit(): number
	local lit = 0
	for _, lamp in lamps do
		if lamp.Written > 0 then
			lit += 1
		end
	end
	return lit
end

-- A giant's has lit: the farthest go out for it, in this very frame.
local function giveLamps()
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local focus = camera.CFrame.Position + camera.CFrame.LookVector * 30
	for _ = 1, countLit() - lampsLeft() do
		local farthest: TLamp?, far = nil, -1
		for _, lamp in lamps do
			local away = (lamp.Part.Position - focus).Magnitude
			if lamp.Written > 0 and away > far then
				farthest, far = lamp, away
			end
		end
		if not farthest then return end
		farthest.Shown, farthest.Written = 0, 0
		farthest.Light.Enabled, farthest.Light.Brightness = false, 0
		-- It keeps no place: the ones left choose again at once.
		farthest.Spot = nil
		lookedAt = -1
	end
end

local function stepLamps(clock: number, dt: number)
	local room, lit = lampsLeft(), countLit()
	for index, lamp in lamps do
		local wants = if (lamp :: any).Leaving then 0 else lampWants(lamp, clock) * Air.Life
		local most = LAMP_FADE * dt * (LAMP + LAMP_BREATH)
		lamp.Shown += math.clamp(wants - lamp.Shown, -most, most)
		local bright = lamp.Shown
		-- The burst's flash is the first lamp's, over the place it broke out.
		if index == 1 then
			local age = clock - Tune.BURST
			if age >= 0 and age < FLASH_SECONDS then
				bright = math.max(bright, FLASH * (1 - age / FLASH_SECONDS) ^ 1.5)
			end
		end
		local written = math.round(bright * 60) / 60
		if written == lamp.Written then continue end
		if lamp.Written == 0 then
			-- One that is going has to be out first.
			if lit >= room then
				lamp.Shown = 0
				continue
			end
			lit += 1
		elseif written == 0 then
			lit -= 1
		end
		lamp.Written = written
		lamp.Light.Brightness = written
		lamp.Light.Enabled = written > 0
		Pour.Writes += 1
	end
end

local function look(clock: number)
	if clock - lookedAt < 0.5 then return end
	lookedAt = clock
	local camera = Workspace.CurrentCamera
	if not camera then return end
	local focus = camera.CFrame.Position + camera.CFrame.LookVector * 30
	if Air.IsOver then return end
	hand(lamps, chooseSpots(clock, focus, lampsLeft()), function(lamp)
		return lamp.Shown < 0.02
	end, function(lamp, spot)
		lamp.Part.CFrame = CFrame.new(spot.At)
		lamp.Light.Range = if spot == spots[1] and clock < Tune.BURST + 2 then FLASH_RANGE else LAMP_RANGE
	end)
	hand(embers, chooseSpots(clock, focus, #embers), function()
		return true
	end, function(ember, spot)
		-- As wide as the lava there: none is born over plain floor.
		ember.Part.Size = spot.Wide or Vector3.new(8, 1, 8)
		ember.Part.CFrame = CFrame.new(spot.At - UP * (LAMP_UP - 0.6))
	end)
	local from = if Tune.Stage > 1 then Tune.LATER else Tune.BURST
	local runs = math.clamp((clock - from) / 1.5, 0, 1) * (1 - math.clamp((clock - Tune.Beats.Over + 4) / 4, 0, 1))
	for _, ember in embers do
		local rate = if ember.Spot and not (ember :: any).Leaving
			then math.round(
				(EMBER_RATE + (EMBER_RUN - EMBER_RATE) * runs) * math.min(fxBudget.Scale(), 1) * Air.Life * 4
			) / 4
			else 0
		if rate == ember.Rate then continue end
		ember.Rate = rate
		ember.Emitter.Rate = rate
		ember.Emitter.Enabled = rate > 0
	end
	for _, splash in splashes do
		local isNear = clock >= splash.From and (splash.At - focus).Magnitude < 130
		local rate = if isNear then math.round(14 * math.min(fxBudget.Scale(), 1)) else 0
		if rate == splash.Rate then continue end
		splash.Rate = rate
		splash.Emitter.Rate = rate
		splash.Emitter.Enabled = rate > 0
	end
end

-- A bubble at `step` of its swelling: two squares of it, the top one coming up out of the other.
local function shapeBubble(bubble: TBubble)
	local u = bubble.Step / BUBBLE_STEPS
	local wide = math.floor(bubble.Wide * (0.35 + 0.65 * u) * 4 + 0.5) / 4
	local high = 0.12 + 0.5 * u * u * bubble.Wide / 2.4
	local cap = math.floor(wide * 0.62 * 4 + 0.5) / 4
	bubble.Low.Size = Vector3.new(wide, high + 0.4, wide)
	bubble.Low.CFrame = CFrame.new(bubble.At + UP * (high - 0.4) / 2)
	bubble.High.Size = Vector3.new(cap, high * 1.7 + 0.4, cap)
	bubble.High.CFrame = CFrame.new(bubble.At + UP * (high * 1.7 - 0.4) / 2)
	local color = Tune.EMBER:Lerp(Tune.HOT, math.min(u * 1.6, 1)):Lerp(Tune.FRESH, math.max(u - 0.6, 0) * 2)
	bubble.Low.Color = color:Lerp(Tune.EMBER, 0.25)
	bubble.High.Color = color
	Pour.Writes += 6
end

local function stepBubbles(clock: number)
	for index = #bubbles, 1, -1 do
		local bubble = bubbles[index]
		local u = (clock - bubble.From) / bubble.Seconds
		if u >= 1 then
			jetAt(bubble.At + UP * 0.6, 5, 0)
			bubble.Low.Parent, bubble.High.Parent = nil, nil
			bubbles[index] = bubbles[#bubbles]
			bubbles[#bubbles] = nil
			table.insert(freeBubbles, bubble)
			continue
		end
		-- Slow to come up, then all at once: it gives.
		local step = math.floor((0.55 * u + 0.45 * u ^ 4) * (BUBBLE_STEPS + 1))
		if step == bubble.Step then continue end
		bubble.Step = step
		shapeBubble(bubble)
	end
	if clock < nextBubbleAt or #freeBubbles == 0 or #hotBoxes == 0 then return end
	nextBubbleAt = clock + random:NextNumber(0.12, 0.4) / Air.Life
	local camera = Workspace.CurrentCamera
	local box = hotBoxes[random:NextInteger(1, #hotBoxes)]
	if not camera or clock < box.At + 2.5 then return end
	local at = Vector3.new(
		math.floor(random:NextNumber(box.X0 + 1.5, box.X1 - 1.5) * 4) / 4,
		box.Y,
		math.floor(random:NextNumber(box.Z0 + 1.5, box.Z1 - 1.5) * 4) / 4
	)
	local view = camera.CFrame
	local lake = Air.Lake
	if lake then
		-- Anywhere of it before the eye.
		local x = math.floor((view.X + view.LookVector.X * 35 + random:NextNumber(-LAKE_WIDE, LAKE_WIDE)) * 4) / 4
		local z = math.floor((view.Z + view.LookVector.Z * 35 + random:NextNumber(-LAKE_WIDE, LAKE_WIDE)) * 4) / 4
		local y = lake(x, z)
		if not y then return end
		at = Vector3.new(x, y, z)
	end
	local off = at - view.Position
	if off.Magnitude > BUBBLE_REACH or off:Dot(view.LookVector) < 0 then return end
	if isQuiet(at) or Shade.Covers(at.X, at.Z) then return end
	local bubble = table.remove(freeBubbles) :: TBubble
	bubble.At, bubble.From, bubble.Step = at, clock, 0
	bubble.Wide = random:NextNumber(BUBBLE_WIDE.Min, BUBBLE_WIDE.Max)
	bubble.Seconds = BUBBLE_SECONDS * random:NextNumber(0.8, 1.35)
	shapeBubble(bubble)
	bubble.Low.Parent, bubble.High.Parent = folder, folder
	table.insert(bubbles, bubble)
end

function Air.Quiet(x: number, z: number, radius: number, isOn: boolean)
	for index = #quiets, 1, -1 do
		local quiet = quiets[index]
		if quiet.X == x and quiet.Z == z then table.remove(quiets, index) end
	end
	if isOn then table.insert(quiets, { X = x, Z = z, Radius = radius }) end
	-- The lamps and embers choose again at once.
	lookedAt = -1
	for index = #bubbles, 1, -1 do
		local bubble = bubbles[index]
		if not isQuiet(bubble.At) then continue end
		bubble.Low.Parent, bubble.High.Parent = nil, nil
		table.remove(bubbles, index)
		table.insert(freeBubbles, bubble)
	end
end

function Air.Start(of: coreField.TField, home: Instance, clock: number)
	folder, field = home, of
	readFloor(of.Origin)
	findSpots(of)
	Pace.Wait()
	buildLamps()
	deepLamps.SetGiver(Air, giveLamps)
	buildEmbers()
	Pace.Wait()
	buildJets()
	buildBubbles()
	Pace.Wait()
	if clock < Tune.BURST + 1 then
		buildBurst()
		buildShards()
	end
	if clock < Tune.Beats.Over - 6 then buildSheds() end
	for _, row in of.Falls do
		Pace.Wait()
		local at = Vector3.new(row.x, row.foot + 0.4, row.z)
		local part = Pour.NewPart("CoreSplash", Vector3.new(row.w, 0.4, 1.5))
		part.Transparency = 1
		part.CFrame = CFrame.new(at) * CFrame.Angles(0, math.rad(row.yaw), 0)
		part.Parent = home
		local emitter = dropsOf("Splash", part, 0.9, NumberRange.new(5, 13), 40)
		emitter.Lifetime = NumberRange.new(0.35, 0.7)
		emitter.Acceleration = -UP * 46
		table.insert(splashes, { Emitter = emitter, At = at, From = row.at + 1.2, Rate = 0 })
	end
	knocked, hasBurst, nextBox = 0, clock > Tune.BURST + 0.3, 1
	while of.Lava[nextBox] and of.Lava[nextBox].At < clock - 0.3 do
		nextBox += 1
	end
	lookedAt, rumbleAt, nextBubbleAt = -1, 0, 0
end

function Air.Step(clock: number, dt: number, scale: number)
	local of = field
	if not of then return end
	scaledEmitters.Set(particles, scale)
	look(clock)
	stepLamps(clock, dt)
	if not Air.IsOver then stepBubbles(clock) end
	if clock > Tune.Beats.Over then return end
	stepKnocks(clock, of.Origin)
	if not hasBurst and clock >= Tune.BURST then
		hasBurst = true
		breakOut(clock, of.Origin)
	end
	if burstAt then stepSpout(clock, dt, of.Origin) end
	stepFronts(clock, of)
	stepShedding(clock)
end

-- What only the eruption needed, let go of.
function Air.Rest()
	for _, shed in sheds do
		partOf(shed.At):Destroy()
	end
	table.clear(sheds)
	for _, row in shards do
		row.Part:Destroy()
	end
	table.clear(shards)
	if burstAt then partOf(burstAt):Destroy() end
	burstAt = nil
	table.clear(burst)
	table.clear(shedding)
	for emitter in particles.Authored do
		if not emitter:IsDescendantOf(game) then particles.Authored[emitter] = nil end
	end
end

-- The bubbles go as they stand, unburst, and nothing rises or splashes any more; what flies already flies out.
function Air.Stop()
	if Air.IsOver then return end
	Air.IsOver = true
	for _, bubble in bubbles do
		bubble.Low.Parent, bubble.High.Parent = nil, nil
	end
	table.clear(bubbles)
	for _, list in { embers, splashes } :: { { any } } do
		for _, row in list do
			row.Emitter.Enabled = false
		end
	end
end

-- What is still in the air of the embers goes.
function Air.Hush()
	for _, ember in embers do
		ember.Emitter:Clear()
	end
end

function Air.Clear()
	Air.Lake = nil
	deepLamps.SetGiver(Air, nil)
	Air.IsWarned, Air.IsOver = false, false
	for _, jet in jets do
		Bin.Throw(partOf(jet.At))
	end
	for _, shed in sheds do
		Bin.Throw(partOf(shed.At))
	end
	if burstAt then Bin.Throw(partOf(burstAt)) end
	for _, row in shards do
		Bin.Throw(row.Part)
	end
	table.clear(particles.Authored)
	for _, list in
		{ quiets, spots, lamps, bubbles, freeBubbles, hotBoxes, embers, jets, sheds, shards, shedding, splashes } :: { { any } }
	do
		table.clear(list)
	end
	table.clear(burst)
	burstAt, folder, field = nil, nil, nil
	nextJet, nextShed, nextShard = 1, 1, 1
end

return Air
