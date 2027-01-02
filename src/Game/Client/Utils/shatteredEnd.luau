-- The end of The Core, and of the game's last boss: everything of his stops at once in the air; his hands fall, dead stone; he calls every piece home and
-- is whole once more; and he drinks the light of every crystal on the map, the near ones first, out to the last one at the edge, and each goes
-- dark as its light leaves it. A breath of nothing. All of it is let go in one white ring; his pieces hang, and fall. The core is alone. It beats twice,
-- goes out, and drops into the pool, which goes dark round it. One long quiet; and what he took goes up again, by itself, a spark from every dead
-- crystal, higher and higher, until it is the sky.
-- Its beats are the clip's (shatteredBeats.End); the crystals, the sky and the lava are other owners': SetMap and OnSky tell them.
local Lighting = game:GetService("Lighting")
local Workspace = game:GetService("Workspace")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local coreLava = require(script.Parent.coreLava)
local creatureFx = require(script.Parent.creatureFx)
local dinoFx = require(script.Parent.dinoFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local giantLens = require(script.Parent.giantLens)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredCollapse = require(script.Parent.shatteredCollapse)
local shatteredCore = require(script.Parent.shatteredCore)
local silkLine = require(script.Parent.silkLine)
local EnemiesCore = require(game:GetService("ReplicatedStorage").Shared.Core.EnemiesCore)

local shatteredEnd = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis
local WHITE, GOLD = Color3.fromRGB(255, 252, 246), Color3.fromRGB(255, 236, 190)

local Tune = table.freeze({
	-- The view's own look at each step (brightness, contrast, saturation) and how fast it goes over (a second).
	STOPPED = table.freeze({ -0.02, 0.08, -0.55, 9 }),
	DRAWN = table.freeze({ -0.09, 0.16, -0.35, 1.6 }),
	-- Black but for the slit in his chest: only what is nearly white is left of it.
	DARK = table.freeze({ -1, 2, -1, 14 }),
	BURST = table.freeze({ 0.1, -0.04, -0.68, 90 }),
	AFTER = table.freeze({ -0.04, 0.05, -0.45, 2.2 }),
	SKY = table.freeze({ 0, 0, 0, 0.5 }),
	-- And his burst lights the whole map: so many stops over its own light, held so long, and gone in so long.
	GLARE = 2.1,
	GLARE_HOLDS = 0.15,
	GLARE_GOES = 0.45,
	-- Light on its way to him: how many are in the air at once at most, how long one takes, how high it bows, how long its tail is.
	FLIERS = 34,
	-- So many threads of it in all, from one crystal at most, and how long it takes one to give them.
	THREADS = 96,
	THREADS_EACH = 9,
	DRAINS = 0.4,
	FLIES = NumberRange.new(0.5, 0.75),
	BOWS = 0.24,
	TAIL = 0.3,
	THICK = 1.1,
	-- What hangs in the air when all of it stops.
	HANGS = 90,
	HANGS_BOX = Vector3.new(74, 34, 74),
	-- The white ring: how far, how fast (the server breaks the crowd as it passes); and the floor it lifts.
	RING = 130,
	RING_SPEED = EnemiesCore.NUKE_SPEED,
	RING_WAYS = 36,
	-- (The cosine of what is kept clear to either side of a lens.)
	RING_LENS = 0.72,
	WAVE = 58,
	-- The sparks that go up at the end: a second of them, for so long, over this much of the map; and the first stars.
	MOTES = 60,
	MOTES_FOR = 7,
	MOTES_BOX = Vector3.new(150, 1, 150),
	STARS = 130,
	STARS_BOX = Vector3.new(420, 40, 420),
	STARS_HIGH = 190,
	-- Under a roof they slow down below it, gather from so far round its hole, and go out through it.
	ROOF_UNDER = 34,
	ROOF_ROUND = 70,
	GATHERS = 26,
	LEAVES = 20,
	-- The first of them comes up no nearer than this to the lens, nor one from a dead crystal: it would fill it.
	LENS = 24,
	SPARKS_FROM = 45,
	-- A column of them from the floor under it, all the way up and out: a second, and how wide at the foot.
	RISES = 26,
	RISES_WIDE = 15,
	-- The night that falls in through it: how high over it the light begins, how wide it is there and on the floor, how clear, and how long it takes
	-- to come. (The night itself and what lies over the hole are coreLava's.)
	MOON_HIGH = 18,
	MOON_WIDE = 22,
	MOON_BROAD = 34,
	MOON_CLEAR = 0.68,
	MOON_COMES = 2.4,
	-- The lava dies with the core, from the pool outward, in so many seconds.
	DIES = 1.2,
	-- How fast all of him falls (moves/v9/stones.py's, giantChunks').
	FALL = 62,
	-- A piece this near the ground, that was over it, has landed.
	LANDS = 4,
	POOL = 16,
})

-- A crystal of the map: its light's middle, and what puts it out for good (its owner's).
-- At: the middle of a roof's hole, at the roof's underside.
export type TRoof = { At: Vector3, Radius: number }
type TCrystal = { At: Vector3, Dark: () -> () }
type TFlier = {
	Host: Attachment,
	Side: Attachment,
	Trail: Trail,
	Glow: ParticleEmitter,
	From: Vector3,
	Bow: Vector3,
	Since: number,
	Seconds: number,
	Grown: number,
	IsOn: boolean,
}
type TLook = { number }

local crystals: { TCrystal } = {}
-- How much his burst has on the map's exposure now (coreLava's lightning writes it too: added and taken back, never set), and when it burst.
local glare, glaredAt = 0, math.huge
local boneOf: ((name: string) -> CFrame?)? = nil
local ground = Vector3.zero

local clock = 0
local random = Random.new()
local fliers: { TFlier } = {}
-- Light still to leave a crystal; its last thread is the one it goes dark with.
local owed: { { At: number, From: Vector3, Crystal: TCrystal? } } = {}
local dead: { Vector3 } = {}
local falling: { [string]: boolean } = {}
local tint: ColorCorrectionEffect? = nil
local now: { number } = { 0, 0, 0 }
local wants: TLook? = nil
local ring: { { Glow: ParticleEmitter, Streak: ParticleEmitter } } = {}
local ringPart: Part? = nil
local motes: ParticleEmitter? = nil
local motesPart: Part? = nil
local stars: ParticleEmitter? = nil
local motesUntil = 0
-- The hole in the map's roof, where it has one, and what goes out through it.
local roof: TRoof? = nil
local leaving: { { Part: Part, Emitter: ParticleEmitter, Rate: number } } = {}
local arrived = 0

local throwEnd, warmEnd = dinoFx.NewThrower("ShatteredEnd", 3, function(layer)
	-- Bits of him and of the light, stopped where they were.
	layer("Hangs", SPRITES.BLOCK, function(emitter)
		emitter.Lifetime = NumberRange.new(1.4, 2.6)
		emitter.Speed = NumberRange.new(0, 0.25)
		emitter.Size = numbers({ 0, 0, 0.04, 0.55, 0.8, 0.45, 1, 0 })
		emitter.Color = ramp(VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 0.5
		emitter.Brightness = 1.3
	end)
	-- The light come home, one crystal's.
	layer("Takes", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(0.18, 0.3)
		emitter.Speed = NumberRange.new(18, 40)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 1.4, 1, 0 })
		emitter.ZOffset = 5
		emitter.Color = ramp(WHITE, VIOLET.Pale, VIOLET.Hue)
		emitter.LightEmission = 1
		emitter.Brightness = 1.8
	end)
	-- All of it let go.
	layer("Bars", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.8, 1, -2.2 })
		emitter.Lifetime = NumberRange.new(0.2, 0.34)
		emitter.Speed = NumberRange.new(170, 290)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 5.5, 1, 1 })
		emitter.ZOffset = 8
		emitter.Color = ramp(WHITE, GOLD, VIOLET.Pale)
		emitter.LightEmission = 1
		emitter.Brightness = 1.9
	end)
	layer("Flare", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.3)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 34, 0.3, 62, 1, 40 })
		emitter.Transparency = numbers({ 0, 0.25, 0.3, 0.42, 1, 1 })
		emitter.ZOffset = 7
		emitter.Color = ramp(WHITE, GOLD, VIOLET.Pale)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
	end)
	-- Splinters that fly as his stones do: nothing in the air stops them, the time alone goes slow, and they come down.
	layer("Slow", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(1.1, 1.9)
		emitter.Speed = NumberRange.new(24, 72)
		emitter.Acceleration = Vector3.new(0, -Tune.FALL, 0)
		emitter.Size = numbers({ 0, 1.7, 0.2, 1.1, 0.85, 0.8, 1, 0 })
		emitter.Color = ramp(WHITE, VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 0.7
		emitter.Brightness = 1.6
	end)
	-- A beat of the core alone, a ring of its last heat.
	layer("Beat", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.7)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 9, 0.3, 21, 1, 25 })
		emitter.Transparency = numbers({ 0, 0.4, 0.3, 0.6, 1, 1 })
		emitter.Color = ramp(GOLD, Color3.fromRGB(255, 168, 78), Color3.fromRGB(150, 60, 40))
		emitter.LightEmission = 1
		emitter.Brightness = 1.2
	end)
	layer("Ash", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Lifetime = NumberRange.new(1.4, 2.4)
		emitter.Speed = NumberRange.new(1, 5)
		emitter.Drag = 1
		emitter.Acceleration = Vector3.new(0, -3, 0)
		emitter.Size = numbers({ 0, 0.6, 0.8, 0.5, 1, 0 })
		emitter.Color = ramp(Color3.fromRGB(150, 146, 156), Color3.fromRGB(84, 82, 94))
	end)
end, 1)

-- ============================== The view ==============================

local function look(to: TLook)
	-- A scene's own: its lens has the view and the map's exposure.
	if giantLens.IsOn() then return end
	wants = to
end

local function setGlare(to: number)
	if giantLens.IsOn() then to = 0 end
	if to == glare then return end
	Lighting.ExposureCompensation += to - glare
	glare = to
end

local function stepGlare()
	if glaredAt > clock then return end
	local left = 1 - math.clamp((clock - glaredAt - Tune.GLARE_HOLDS) / Tune.GLARE_GOES, 0, 1)
	setGlare(Tune.GLARE * left * left)
	if left <= 0 then glaredAt = math.huge end
end

local function stepLook(dt: number)
	local to = wants
	if not to then return end
	local effect = tint
	if not effect then
		effect = Instance.new("ColorCorrectionEffect")
		effect.Name = "ShatteredEnd"
		effect.Parent = Lighting
		tint = effect
	end
	local share = 1 - math.exp(-to[4] * dt)
	local left = 0
	for index = 1, 3 do
		now[index] += (to[index] - now[index]) * share
		left = math.max(left, math.abs(to[index] - now[index]))
	end
	effect.Brightness, effect.Contrast, effect.Saturation = now[1], now[2], now[3]
	effect.Enabled = true
	if left > 0.002 then return end
	if to == Tune.SKY then effect.Enabled = false end
	wants = nil
end

-- ============================== The light that runs to him ==============================

local function tail(...: Color3): ColorSequence
	local colors = { ... }
	local keys = {}
	for index, color in colors do
		keys[index] = ColorSequenceKeypoint.new(({ 0, 0.22, 0.55, 1 })[index], color)
	end
	return ColorSequence.new(keys)
end
-- It leaves its crystal thin and violet and comes to him thick and white, in so many steps of its way: how wide, and head to tail.
local GROWS = table.freeze({
	{ Wide = NumberSequence.new(0.8, 0), Color = tail(VIOLET.Pale, VIOLET.Hue, VIOLET.Hue, VIOLET.Deep) },
	{ Wide = NumberSequence.new(1.5, 0), Color = tail(WHITE, VIOLET.Pale, VIOLET.Hue, VIOLET.Deep) },
	{ Wide = NumberSequence.new(2.5, 0), Color = tail(WHITE, WHITE, VIOLET.Pale, VIOLET.Hue) },
	{ Wide = NumberSequence.new(3.7, 0), Color = tail(WHITE, WHITE, VIOLET.Pale, VIOLET.Hue) },
})

local function newFlier(): TFlier
	local host = burstHost.New("ShatteredLight")
	-- (Both on the one part: they move as it does.)
	local side = Instance.new("Attachment")
	side.Name = "Side"
	side.Parent = host.Parent
	local trail = Instance.new("Trail")
	trail.Attachment0, trail.Attachment1 = host, side
	trail.FaceCamera = true
	trail.Lifetime = Tune.TAIL
	trail.LightInfluence = 0
	trail.LightEmission = 1
	trail.Brightness = 2
	trail.Transparency = NumberSequence.new(0, 0.5)
	trail.Enabled = false
	trail.Parent = host.Parent
	local glow = creatureFx.NewEmitter("LightHead", SPRITES.BLOCK, host)
	glow.Lifetime = NumberRange.new(0.18, 0.34)
	glow.Speed = NumberRange.new(0, 3)
	glow.SpreadAngle = Vector2.new(180, 180)
	glow.Size = numbers({ 0, 1.6, 0.3, 1, 1, 0 })
	glow.Color = ramp(WHITE, VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
	glow.LightEmission = 0.9
	glow.Brightness = 1.7
	return {
		Host = host,
		Side = side,
		Trail = trail,
		Glow = glow,
		From = Vector3.zero,
		Bow = Vector3.zero,
		Since = 0,
		Seconds = 1,
		Grown = 0,
		IsOn = false,
	}
end

local function heartAt(): Vector3
	local bone = if boneOf then boneOf("Heart") else nil
	return if bone then bone.Position else ground + UP * 21
end

local function flyFrom(at: Vector3)
	for _, flier in fliers do
		if flier.IsOn then continue end
		flier.From = at
		flier.Since = clock
		flier.Seconds = random:NextNumber(Tune.FLIES.Min, Tune.FLIES.Max)
		local far = (heartAt() - at).Magnitude
		flier.Bow = UP * far * Tune.BOWS * random:NextNumber(0.5, 1.3) + random:NextUnitVector() * far * 0.1
		flier.Grown = 0
		burstHost.PlaceAt(flier.Host, at)
		flier.Side.Position = UP
		flier.Trail:Clear()
		flier.Trail.Enabled = true
		flier.Glow.Rate = 34 * fxBudget.Share()
		flier.Glow.Enabled = true
		flier.IsOn = true
		return
	end
end

local function stepFliers()
	local heart = heartAt()
	for _, flier in fliers do
		if not flier.IsOn then continue end
		local u = (clock - flier.Since) / flier.Seconds
		if u >= 1 then
			flier.IsOn = false
			flier.Trail.Enabled = false
			flier.Glow.Enabled = false
			arrived += 1
			if arrived % 2 == 0 then throwEnd(heart, UP, { { "Takes", 6 } }) end
			continue
		end
		-- It leaves unwillingly, and is torn the rest of the way.
		local eased = u * u * u * 0.6 + u * u * 0.4
		local at = flier.From:Lerp(heart, eased) + flier.Bow * 4 * eased * (1 - eased)
		local grown = math.clamp(math.floor(eased * #GROWS) + 1, 1, #GROWS)
		if grown ~= flier.Grown then
			flier.Grown = grown
			flier.Trail.WidthScale, flier.Trail.Color = GROWS[grown].Wide, GROWS[grown].Color
		end
		burstHost.PlaceAt(flier.Host, at)
		flier.Side.Position = UP * Tune.THICK
	end
end

-- ============================== Its beats ==============================

-- Whose end it is, where his pool's middle is on the floor, the map's crystals, and who changes the sky (told how long it may take).
function shatteredEnd.SetMap(bone: (name: string) -> CFrame?, at: Vector3, hole: TRoof?)
	boneOf, ground, roof = bone, at, hole
end

-- Everything of his stops at once, wherever it is.
function shatteredEnd.Stop()
	look(Tune.STOPPED)
	shatteredCollapse.LetGo()
	shatteredCore.Lightning(0)
	shatteredCore.Heat(0.55)
	shatteredBinds.Light("Body", 0.45)
	shatteredBinds.Strain("Body", 0)
	local heart = heartAt()
	local box = Tune.HANGS_BOX
	-- Three a frame: a layer's copies are taken in turn.
	for index = 1, math.round(Tune.HANGS / 9) do
		creatureFx.Later((index - 1) * 0.017, function()
			for _ = 1, 3 do
				local off = Vector3.new(
					random:NextNumber(-0.5, 0.5),
					random:NextNumber(-0.4, 0.5),
					random:NextNumber(-0.5, 0.5)
				)
				throwEnd(heart + off * box, UP, { { "Hangs", 3 } })
			end
		end)
	end
	creatureFx.Shake(ground, 1.6, 200)
end

-- The light lets go of him: his hands fall (HandsDown as they are on the floor, `spots`).
function shatteredEnd.LetGo()
	shatteredBinds.Light("Body", 0)
	shatteredBinds.Snap("Body")
end

-- (What each does to what it lands on is lavaTouch's.)
function shatteredEnd.HandsDown(spots: { Vector3 })
	for index, spot in spots do
		creatureFx.Later((index - 1) * 0.12, function()
			creatureFx.Shake(spot, 2.6, 130)
		end)
	end
end

-- He calls every piece home.
function shatteredEnd.Gather()
	shatteredBinds.Light("Body", 1)
	shatteredBinds.Join("Body", nil, 1)
	shatteredBinds.Strain("Body", 0.6)
	shatteredCore.Heat(0.9)
	look(Tune.AFTER)
end

-- One more giant, for as long as it takes to look at him.
function shatteredEnd.Whole()
	shatteredBinds.Hide("Body")
	local heart = heartAt()
	coreGiantLayers.Throw(heart, UP, { { "VioletBars", 14 }, { "Dust", 9 }, { "RockChips", 16 }, { "VioletGlow", 1 } })
	coreGiantFx.Splash(ground, 13, 9, 30)
	coreGiantFx.Flash(heart, 0.45, 60, 0.6, true)
	creatureFx.Shake(ground, 2.8, 160)
end

-- The light of every crystal of the map, the nearest first, in `seconds`; the last of it is with him as they are over.
function shatteredEnd.Draw(seconds: number)
	look(Tune.DRAWN)
	while #fliers < math.max(math.round(Tune.FLIERS * fxBudget.Share()), 8) do
		table.insert(fliers, newFlier())
	end
	arrived = 0
	table.clear(owed)
	table.clear(dead)
	crystals = coreLava.Living()
	table.sort(crystals, function(a, b)
		return (a.At - ground).Magnitude < (b.At - ground).Magnitude
	end)
	local span = math.max(seconds - Tune.FLIES.Max - Tune.DRAINS, 0.2)
	-- Few crystals give a lot each, many a little.
	local each = math.clamp(math.round(Tune.THREADS / math.max(#crystals, 1)), 1, Tune.THREADS_EACH)
	for index, crystal in crystals do
		local at = clock + span * ((index - 1) / math.max(#crystals - 1, 1)) ^ 0.8
		for thread = 1, each do
			table.insert(owed, {
				At = at + Tune.DRAINS * thread / each,
				From = crystal.At + random:NextUnitVector() * 2.4,
				Crystal = if thread == each then crystal else nil,
			})
		end
	end
	table.sort(owed, function(a, b)
		return a.At < b.At
	end)
	-- What the ring will lift is looked at meanwhile.
	shatteredCollapse.Wave(ground, seconds + 0.6, Tune.WAVE, Tune.RING_SPEED)
end

-- Gone. Nothing is lit, and nothing sounds.
function shatteredEnd.Dark()
	look(Tune.DARK)
	coreLava.Dim(0, 0.15)
	-- The crowd's threads glow by themselves: they would hang there bright. The burst cuts them.
	silkLine.SetOut(true)
	shatteredCore.Heat(0)
	coreGiantFx.PoolLight(0)
end

local function buildRing()
	local part = dinoFx.HiddenPart("ShatteredEndRing", Vector3.one * 0.2)
	ringPart = part
	for index = 1, Tune.RING_WAYS do
		local turn = index / Tune.RING_WAYS * 2 * math.pi
		local way = Vector3.new(math.sin(turn), 0, math.cos(turn))
		local at = Instance.new("Attachment")
		at.CFrame = CFrame.lookAlong(way * 6 + UP * 2, way)
		at.Parent = part
		local life = Tune.RING / Tune.RING_SPEED
		local glow = creatureFx.NewEmitter("EndGlow", SPRITES.SOFT, at)
		glow.EmissionDirection = Enum.NormalId.Front
		glow.SpreadAngle = Vector2.new(180 / Tune.RING_WAYS, 0)
		glow.Speed = NumberRange.new(Tune.RING_SPEED)
		glow.Lifetime = NumberRange.new(life)
		glow.Size = numbers({ 0, 6, 0.4, 13, 1, 17 })
		glow.Squash = NumberSequence.new(-0.5)
		glow.Transparency = numbers({ 0, 1, 0.08, 0.9, 0.2, 0.45, 0.6, 0.55, 0.85, 0.75, 1, 1 })
		glow.Color = ramp(WHITE, GOLD, VIOLET.Pale)
		glow.LightEmission = 1
		glow.Brightness = 1.4
		local streak = creatureFx.NewEmitter("EndStreak", SPRITES.BLOCK, at)
		streak.EmissionDirection = Enum.NormalId.Front
		streak.SpreadAngle = Vector2.new(260 / Tune.RING_WAYS, 9)
		streak.Orientation = Enum.ParticleOrientation.VelocityParallel
		streak.Squash = NumberSequence.new(-2)
		streak.Speed = NumberRange.new(Tune.RING_SPEED * 0.97, Tune.RING_SPEED * 1.05)
		streak.Lifetime = NumberRange.new(life * 0.8, life)
		streak.Size = numbers({ 0, 1, 0.2, 2.2, 0.85, 2, 1, 0 })
		streak.Color = ramp(WHITE, GOLD, VIOLET.Pale, VIOLET.Hue)
		streak.LightEmission = 1
		streak.Brightness = 1.8
		ring[index] = { Glow = glow, Streak = streak }
	end
	part.Parent = Workspace.Terrain
end

-- All of it let go in one white ring over the whole map.
function shatteredEnd.Burst()
	-- The whole map lit for an instant, out of the dark.
	look(Tune.BURST)
	glaredAt = clock
	coreLava.Dim(1, 0.05)
	silkLine.SetOut(false)
	creatureFx.Later(0.12, function()
		look(Tune.AFTER)
	end)
	local heart = heartAt()
	throwEnd(heart, UP, { { "Flare", 2 }, { "Bars", 44 }, { "Slow", 40 } })
	creatureFx.Later(0.04, function()
		throwEnd(heart + UP * 5, UP, { { "Slow", 40 }, { "Bars", 14 } })
		coreGiantLayers.Throw(heart, UP, { { "Chunks", 10 }, { "Splinters", 16 }, { "Glints", 16 } })
	end)
	if #ring == 0 then buildRing() end
	if ringPart then ringPart.CFrame = CFrame.new(ground) end
	-- In his scene none of it goes over the lens: a glow as big as he is there is a white sheet.
	local to = if giantLens.IsOn()
		then (Workspace.CurrentCamera.CFrame.Position - ground) * Vector3.new(1, 0, 1)
		else nil
	for index, way in ring do
		local turn = index / Tune.RING_WAYS * 2 * math.pi
		if to and Vector3.new(math.sin(turn), 0, math.cos(turn)):Dot(to.Unit) > Tune.RING_LENS then continue end
		fxBudget.Emit(way.Glow, 1, ground)
		fxBudget.Emit(way.Streak, 4, ground)
	end
	coreGiantFx.Flash(heart, 0.8, 120, 1.1)
	creatureFx.Shake(ground, 5, 260)
end

-- They are let go of: `pieces`, his bones, are told as each comes down.
function shatteredEnd.Falls(pieces: { string })
	table.clear(falling)
	for _, name in pieces do
		falling[name] = true
	end
end

-- What holds it up gives out: it goes dim, and drops.
function shatteredEnd.Slip()
	shatteredCore.Heat(0.12)
end

-- And has it again, with all it has left.
function shatteredEnd.Catch()
	shatteredEnd.Flick(1)
	local heart = heartAt()
	throwEnd(heart, UP, { { "Bars", 10 }, { "Slow", 14 } })
	creatureFx.Shake(heart, 1.6, 120)
end

-- The core, alone: one beat of it, `strength` 0 to 1.
function shatteredEnd.Flick(strength: number)
	shatteredCore.Heat(strength)
	throwEnd(heartAt(), UP, { { "Beat", 1 } })
	coreGiantFx.Flash(heartAt(), 0.3 * strength + 0.12, 50, 0.9)
end

-- It goes out: nothing but a little ash off it.
function shatteredEnd.Out()
	shatteredCore.Heat(0)
	throwEnd(heartAt(), UP, { { "Ash", 12 } })
	-- And with it all that burns, from here outward.
	coreLava.Die(ground, Tune.DIES)
end

-- A stone into a pool. That is all.
function shatteredEnd.Splash()
	coreGiantFx.Splash(ground, 4, 5, 17)
	coreGiantFx.Quench(ground, 13)
	creatureFx.Shake(ground, 0.7, 90)
end

local MOON = Color3.fromRGB(150, 182, 255)
local MOON_STEPS = 24
local moon: { Beam: Beam, From: number, Shown: number }? = nil

local function buildMoon(hole: TRoof)
	local part = dinoFx.HiddenPart("EndMoon", Vector3.one * 0.2)
	part.CFrame = CFrame.new(hole.At + UP * Tune.MOON_HIGH)
	part.Parent = Workspace.Terrain
	local top, foot = Instance.new("Attachment"), Instance.new("Attachment")
	foot.Position = Vector3.new(0, ground.Y - part.Position.Y, 0)
	top.Parent, foot.Parent = part, part
	local beam = Instance.new("Beam")
	beam.Name = "EndMoonlight"
	beam.Attachment0, beam.Attachment1 = top, foot
	beam.Texture, beam.TextureMode, beam.TextureSpeed = SPRITES.SOFT, Enum.TextureMode.Stretch, 0
	beam.FaceCamera, beam.Segments = true, 10
	beam.LightEmission, beam.LightInfluence = 0.8, 0
	beam.Color = ColorSequence.new(MOON)
	beam.Width0, beam.Width1 = Tune.MOON_WIDE, Tune.MOON_BROAD
	beam.Enabled = false
	beam.Parent = part
	moon = { Beam = beam, From = math.huge, Shown = 0 }
end

local function showMoon(step: number)
	local light = moon
	if not light or light.Shown == step then return end
	light.Shown = step
	local share = step / MOON_STEPS
	local clear = 1 - (1 - Tune.MOON_CLEAR) * share
	light.Beam.Enabled = step > 0
	light.Beam.Transparency = numbers({ 0, clear, 0.5, 1 - (1 - clear) * 0.6, 1, 1 })
end

-- Under a roof: in from all round to its hole, and up out of it.
local function buildLeaving(hole: TRoof)
	local function add(name: string, size: Vector3, at: Vector3, rate: number): ParticleEmitter
		local part = dinoFx.HiddenPart(name, size)
		part.CFrame = CFrame.new(at)
		part.Parent = Workspace.Terrain
		local made = creatureFx.NewEmitter(name, SPRITES.BLOCK, part)
		made.EmissionDirection = Enum.NormalId.Top
		made.Size = numbers({ 0, 0, 0.12, 0.6, 0.85, 0.5, 1, 0 })
		made.Color = ramp(VIOLET.Pale, WHITE)
		made.LightEmission = 1
		made.Brightness = 2
		table.insert(leaving, { Part = part, Emitter = made, Rate = rate })
		return made
	end
	local round = hole.Radius + Tune.ROOF_ROUND
	local gathers = add("EndGathers", Vector3.new(round, 12, round), hole.At - UP * 5, Tune.GATHERS)
	gathers.Shape = Enum.ParticleEmitterShape.Sphere
	gathers.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	gathers.ShapeInOut = Enum.ParticleEmitterShapeInOut.Inward
	gathers.Lifetime = NumberRange.new(3, 4)
	gathers.Speed = NumberRange.new(round / 9, round / 7)
	local through =
		add("EndLeaves", Vector3.new(hole.Radius * 1.4, 2, hole.Radius * 1.4), hole.At - UP * 3, Tune.LEAVES)
	through.SpreadAngle = Vector2.new(5, 5)
	through.Lifetime = NumberRange.new(5, 8)
	through.Speed = NumberRange.new(8, 15)
	through.Acceleration = Vector3.new(0, 2, 0)
	local rises = add(
		"EndRises",
		Vector3.new(Tune.RISES_WIDE, 2, Tune.RISES_WIDE),
		Vector3.new(hole.At.X, ground.Y + 2, hole.At.Z),
		Tune.RISES
	)
	rises.SpreadAngle = Vector2.new(3, 3)
	rises.Lifetime = NumberRange.new(5, 7)
	rises.Speed = NumberRange.new(13, 24)
	rises.Acceleration = Vector3.new(0, 2.5, 0)
end

local function setLeaving(share: number)
	for _, row in leaving do
		row.Emitter.Rate = row.Rate * share
		row.Emitter.Enabled = share > 0
	end
end

local function buildMotes()
	local part = dinoFx.HiddenPart("ShatteredMotes", Tune.MOTES_BOX)
	part.Parent = Workspace.Terrain
	motesPart = part
	local made = creatureFx.NewEmitter("EndMotes", SPRITES.BLOCK, part)
	made.EmissionDirection = Enum.NormalId.Top
	made.SpreadAngle = Vector2.new(7, 7)
	made.Lifetime = NumberRange.new(7, 11)
	made.Speed = NumberRange.new(6, 16)
	made.Acceleration = Vector3.new(0, 1.5, 0)
	made.Size = numbers({ 0, 0, 0.06, 0.62, 0.8, 0.55, 1, 0.3 })
	made.Transparency = numbers({ 0, 0, 0.85, 0.1, 1, 1 })
	-- His violet as they leave the floor, and white by the time they are the sky's.
	made.Color = ramp(VIOLET.Hue, VIOLET.Pale, WHITE)
	made.LightEmission = 1
	made.Brightness = 2
	local hole = roof
	if hole then
		-- Slowed until it hangs under the roof.
		made.Drag = 0.5
		made.Acceleration = Vector3.zero
		made.Speed = NumberRange.new(Tune.ROOF_UNDER * 0.3, Tune.ROOF_UNDER * 0.5)
		buildLeaving(hole)
		buildMoon(hole)
	end
	motes = made
	local high = dinoFx.HiddenPart("ShatteredStars", Tune.STARS_BOX)
	-- Only what its hole shows of the sky.
	high.CFrame = CFrame.new((if hole then hole.At else ground) + UP * Tune.STARS_HIGH)
	high.Parent = Workspace.Terrain
	local first = creatureFx.NewEmitter("EndStars", SPRITES.BLOCK, high)
	first.Lifetime = NumberRange.new(12, 20)
	first.Speed = NumberRange.new(0)
	first.Size = numbers({ 0, 0, 0.1, 2, 0.5, 1.5, 0.9, 2, 1, 0 })
	first.Color = ramp(WHITE, Color3.fromRGB(222, 226, 255))
	first.LightEmission = 1
	first.Brightness = 2
	stars = first
end

-- Long after the splash: one spark out of the pool, then one from every dead crystal, then the whole floor's, up into the dark, and the sky comes.
function shatteredEnd.Sky(seconds: number)
	if not motes then buildMotes() end
	if motesPart then
		-- All of them beyond him as the view looks (under a roof it goes in close to him): none comes up before the lens.
		local eye = Workspace.CurrentCamera.CFrame.Position
		local way = Vector3.new(ground.X - eye.X, 0, ground.Z - eye.Z)
		way = if way.Magnitude > 1 then way.Unit else Vector3.zAxis
		local from = if roof then ground else eye + way * Tune.LENS
		local middle = from + way * Tune.MOTES_BOX.Z / 2
		motesPart.CFrame = CFrame.lookAlong(Vector3.new(middle.X, ground.Y + 1, middle.Z), way)
	end
	throwEnd(ground + UP * 2, UP, { { "Hangs", 1 } })
	local rate = Tune.MOTES * math.max(fxBudget.Share(), 0.3)
	creatureFx.Later(0.9, function()
		look(Tune.SKY)
		if motes then
			motes.Rate = rate
			motes.Enabled = true
			motesUntil = clock + Tune.MOTES_FOR
			creatureFx.Later(if roof then 0.3 else 2.2, function()
				if motesUntil > 0 then setLeaving(math.max(fxBudget.Share(), 0.3)) end
			end)
		end
		if moon then moon.From = clock end
		coreLava.Night(seconds)
	end)
	creatureFx.Later(2.4, function()
		if stars then fxBudget.Emit(stars, Tune.STARS) end
	end)
end

function shatteredEnd.Clear()
	silkLine.SetOut(false)
	table.clear(owed)
	table.clear(falling)
	table.clear(dead)
	for _, flier in fliers do
		flier.IsOn = false
		flier.Trail.Enabled = false
		flier.Glow.Enabled = false
	end
	motesUntil = 0
	if motes then motes.Enabled = false end
	setLeaving(0)
	if moon then moon.From = math.huge end
	showMoon(0)
	if tint then tint.Enabled = false end
	setGlare(0)
	glaredAt = math.huge
	wants = nil
	now = { 0, 0, 0 }
end

-- Built ahead of the fight, a piece a call: true once it is.
function shatteredEnd.Warm(): boolean
	if #ring == 0 then
		buildRing()
		return false
	end
	if #fliers < math.max(math.round(Tune.FLIERS * fxBudget.Share()), 8) then
		table.insert(fliers, newFlier())
		return false
	end
	return (warmEnd :: () -> boolean)()
end

local landsAt = 0
local function stepFalling()
	if clock < landsAt then return end
	for name in falling do
		local bone = if boneOf then boneOf(name) else nil
		if not bone then continue end
		local off = (bone.Position - ground) * Vector3.new(1, 0, 1)
		local isPool = off.Magnitude < Tune.POOL
		if bone.Position.Y - ground.Y > (if isPool then 1 else Tune.LANDS) then continue end
		falling[name] = nil
		creatureFx.Shake(bone.Position, 1.8, 140)
		landsAt = clock + 0.05
		return
	end
end

-- Once a frame after his bones are posed, `dt` of the enemies' time; shatteredCollapse, shatteredCore and shatteredBinds too.
function shatteredEnd.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	stepLook(dt)
	stepGlare()
	for _ = 1, 4 do
		local first = owed[1]
		if not first or clock < first.At then break end
		table.remove(owed, 1)
		flyFrom(first.From)
		local crystal = first.Crystal
		if crystal then
			crystal.Dark()
			table.insert(dead, crystal.At)
		end
	end
	stepFliers()
	if moon and moon.From < clock then
		showMoon(math.floor(math.min((clock - moon.From) / Tune.MOON_COMES, 1) * MOON_STEPS))
	end
	if next(falling) then stepFalling() end
	if motesUntil > 0 and clock >= motesUntil then
		motesUntil = 0
		if motes then motes.Enabled = false end
		creatureFx.Later(4, function()
			setLeaving(0)
		end)
	end
	if motesUntil > 0 and #dead > 0 then
		-- One from each crystal that gave its light.
		local at = table.remove(dead, random:NextInteger(1, #dead)) :: Vector3
		if (Workspace.CurrentCamera.CFrame.Position - at).Magnitude > Tune.SPARKS_FROM then
			throwEnd(at + UP * 2, UP, { { "Hangs", 1 } })
		end
	end
end

return shatteredEnd
