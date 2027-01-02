-- The core the shattered giant hangs round, laid bare, and what The Core is made of: its heat (a soft glow, embers off it, a light that beats), the
-- lightning that jumps between his pieces and finds the pool, and its fall onto the lava when both his hands are down.
local Workspace = game:GetService("Workspace")
local coreGiantFx = require(script.Parent.coreGiantFx)
local coreGiantLayers = require(script.Parent.coreGiantLayers)
local creatureFx = require(script.Parent.creatureFx)
local deepLamps = require(script.Parent.deepLamps)
local dinoFx = require(script.Parent.dinoFx)
local burstHost = require(script.Parent.Parent.Parent.GlobalClient.Utils.burstHost)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local shatteredBinds = require(script.Parent.shatteredBinds)
local shatteredBolts = require(script.Parent.shatteredBolts)
local shatteredBurst = require(script.Parent.shatteredBurst)
local shatteredLinks = require(script.Parent.shatteredLinks)

local shatteredCore = {}

local SPRITES = creatureFx.SPRITES
local numbers, ramp = creatureFx.Numbers, creatureFx.Ramp
local VIOLET = coreGiantLayers.VIOLET
local UP = Vector3.yAxis
local GOLD, AMBER, EMBER = Color3.fromRGB(255, 242, 206), Color3.fromRGB(255, 178, 78), Color3.fromRGB(226, 70, 24)

local Tune = table.freeze({
	-- Its glow as it hangs and bare, and its light's (a light that stays: 0.35 at most with every beat in it).
	GLOW = 11,
	GLOW_BARE = 19,
	LIGHT = 0.2,
	-- It is in the lava once its middle is this near its top, or this long after it was let go.
	TOUCHES = 5,
	FALLS = 1.4,
	LIGHT_BARE = 0.3,
	RANGE = 34,
	STEP = 0.05,
	-- Beats a second as it hangs, and how fast one goes out, hanging and bare.
	BEATS = 0.7,
	FADES = 5,
	FADES_BARE = 3,
	-- Embers a second off it.
	EMBERS = 7,
	EMBERS_BARE = 26,
	-- Lightning (The Core's): bolts at once, how long one stands, how long between, how wide.
	BOLTS = 4,
	STANDS = NumberRange.new(0.2, 0.36),
	RESTS = NumberRange.new(0.05, 0.5),
	WIDE = NumberRange.new(1.7, 2.8),
	-- One in so many goes down into the pool.
	DOWN = 0.3,
	SEEN = 260,
})

-- The clips Bare and CoreBare (moves/v9/bare), seconds from the break and from Mend: when each piece is let go, and when it is pulled at.
local PIECES = table.freeze({
	{ Name = "UpperArmR", LetsGo = 0.04, Pulled = 0.28 },
	{ Name = "Waist", LetsGo = 0.08, Pulled = 0.12 },
	{ Name = "UpperArmL", LetsGo = 0.12, Pulled = 0.24 },
	{ Name = "ShoulderR", LetsGo = 0.16, Pulled = 0.18 },
	{ Name = "CrownL", LetsGo = 0.18, Pulled = 0.34 },
	{ Name = "ShoulderL", LetsGo = 0.22, Pulled = 0.14 },
	{ Name = "ChestR", LetsGo = 0.25, Pulled = 0.02 },
	{ Name = "CrownR", LetsGo = 0.27, Pulled = 0.3 },
	{ Name = "HeadR", LetsGo = 0.3, Pulled = 0.46 },
	{ Name = "ChestL", LetsGo = 0.34, Pulled = 0 },
	{ Name = "Jaw", LetsGo = 0.36, Pulled = 0.4 },
	{ Name = "Spine", LetsGo = 0.39, Pulled = 0.06 },
	{ Name = "HeadL", LetsGo = 0.45, Pulled = 0.52 },
})
local LAST = 0.5
-- Bare, seconds from its landing: the great beats of CoreBare's sound, and of the clips, whose core lifts and sends a swell through his stones.
local THROBS = table.freeze({ 1.08, 1.98, 2.78 })
-- How the core burns meanwhile, a share of what it did.
local GUTTERS = table.freeze({
	{ At = 0, Heat = 0.7 },
	{ At = 0.08, Heat = 1.3 },
	{ At = 0.26, Heat = 0.6 },
	{ At = 0.33, Heat = 1.1 },
	{ At = 0.42, Heat = 0.5 },
	{ At = 0.5, Heat = 0.8 },
	{ At = 1.24, Heat = 1 },
})
-- Which of them shut, how long after Mend.
local HOMES = table.freeze({
	{ At = 0.37, Shake = 1.4, Of = { "ChestL", "ChestR" } },
	{ At = 0.57, Shake = 1.6, Of = { "ShoulderL", "ShoulderR" } },
	{ At = 0.72, Shake = 1, Of = { "Jaw" } },
	{ At = 0.86, Shake = 2, Of = { "HeadL", "HeadR" } },
})
local HOLDS = 1.05

type TBolt = {
	A: Attachment,
	B: Attachment,
	Look: shatteredBolts.TBolt,
	From: number,
	EndsAt: number,
	NextAt: number,
	Of: shatteredBinds.TPair?,
	Foot: Vector3?,
}

local host: Attachment? = nil
local glow: ParticleEmitter? = nil
local ember: ParticleEmitter? = nil
local lamp: PointLight? = nil
local lit = 0
local bolts: { TBolt } = {}
local boneOf: ((name: string) -> CFrame?)? = nil
local lavaTop = 0
-- How hot it burns, 0 out to 1 his own; whether it lies bare; how wild his lightning is (0 none).
local heat, isBare, wild = 0, false, 0
-- It is on its way down (Lie): until when at most, and how high it was last looked at.
local falls: { Until: number, OnDown: (() -> ())? }? = nil
local beat, beatAt = 0, 0
-- When it landed, and the next of THROBS.
local landedAt, throb = 0, 1
local shown = -1
local clock = 0
-- Counts what has him at something: what waits for an older one does not come.
local turn = 0
local random = Random.new()

local throwBare, warmBare = dinoFx.NewThrower("ShatteredCore", 3, function(layer)
	-- One beat of it, bare: heat let go all round, low.
	layer("Beat", SPRITES.SOFT, function(emitter)
		emitter.Lifetime = NumberRange.new(0.34)
		emitter.Speed = NumberRange.new(0)
		emitter.Size = numbers({ 0, 14, 0.4, 24, 1, 27 })
		emitter.Transparency = numbers({ 0, 0.45, 0.5, 0.72, 1, 1 })
		emitter.Color = ramp(GOLD, AMBER, EMBER)
		emitter.LightEmission = 1
		emitter.Brightness = 1.3
	end)
	layer("Rays", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(180, 180)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.6, 1, -2.8 })
		emitter.Lifetime = NumberRange.new(0.08, 0.13)
		emitter.Speed = NumberRange.new(80, 150)
		emitter.Drag = 9
		emitter.Size = numbers({ 0, 1.6, 1, 0.5 })
		emitter.Color = ramp(GOLD, AMBER, EMBER)
		emitter.LightEmission = 1
		emitter.Brightness = 1.6
	end)
	-- Out of a seam he can hardly keep shut.
	layer("Leak", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(13, 13)
		emitter.Orientation = Enum.ParticleOrientation.VelocityParallel
		emitter.Squash = numbers({ 0, -3.4, 1, -2.4 })
		emitter.Lifetime = NumberRange.new(0.14, 0.24)
		emitter.Speed = NumberRange.new(70, 130)
		emitter.Drag = 5
		emitter.Size = numbers({ 0, 1.7, 1, 0.4 })
		emitter.ZOffset = 6
		emitter.Color = ramp(GOLD, AMBER, VIOLET.Hue)
		emitter.LightEmission = 1
		emitter.Brightness = 1.7
	end)
	-- The lava boiling off where it lies.
	layer("Steam", SPRITES.PUFF, function(emitter)
		emitter.SpreadAngle = Vector2.new(34, 34)
		emitter.Lifetime = NumberRange.new(0.9, 1.5)
		emitter.Speed = NumberRange.new(9, 20)
		emitter.Drag = 1.4
		emitter.Size = numbers({ 0, 2, 0.4, 5, 1, 7.5 })
		emitter.Transparency = numbers({ 0, 0.5, 0.4, 0.65, 1, 1 })
		emitter.Color = ramp(Color3.fromRGB(150, 108, 88), Color3.fromRGB(70, 46, 48))
	end)
	-- What a bolt throws where it ends.
	layer("Bite", SPRITES.BLOCK, function(emitter)
		emitter.SpreadAngle = Vector2.new(70, 70)
		emitter.Lifetime = NumberRange.new(0.2, 0.42)
		emitter.Speed = NumberRange.new(16, 40)
		emitter.Drag = 3
		emitter.Acceleration = Vector3.new(0, -40, 0)
		emitter.Size = numbers({ 0, 0.9, 0.6, 0.6, 1, 0 })
		emitter.Color = ramp(Color3.new(1, 1, 1), VIOLET.Pale, VIOLET.Hue, VIOLET.Deep)
		emitter.LightEmission = 0.9
		emitter.Brightness = 1.8
	end)
end, 1)

local function build(): Attachment
	local made = burstHost.New("ShatteredCoreHeat")
	local soft = creatureFx.NewEmitter("CoreGlow", SPRITES.SOFT, made)
	soft.LockedToPart = true
	soft.Lifetime = NumberRange.new(0.5)
	soft.Speed = NumberRange.new(0)
	soft.Transparency = numbers({ 0, 1, 0.3, 0.66, 0.7, 0.66, 1, 1 })
	soft.Color = ramp(GOLD, AMBER)
	soft.LightEmission = 1
	-- Behind the core itself: a halo, never a disc over it.
	soft.ZOffset = -4
	glow = soft
	local up = creatureFx.NewEmitter("CoreEmbers", SPRITES.BLOCK, made)
	up.EmissionDirection = Enum.NormalId.Top
	up.SpreadAngle = Vector2.new(60, 60)
	up.Lifetime = NumberRange.new(0.8, 1.5)
	up.Speed = NumberRange.new(6, 13)
	up.Drag = 0.8
	up.Acceleration = Vector3.new(0, 7, 0)
	up.Size = numbers({ 0, 0, 0.15, 0.75, 0.7, 0.5, 1, 0 })
	up.Color = ramp(GOLD, AMBER, EMBER, Color3.fromRGB(70, 20, 24))
	up.LightEmission = 0.7
	up.Brightness = 1.5
	ember = up
	local light = Instance.new("PointLight")
	light.Color = AMBER
	light.Range = Tune.RANGE
	light.Shadows = false
	light.Brightness = 0
	light.Enabled = false
	light.Parent = made
	lamp = light
	host = made
	return made
end

local function buildBolts()
	local part = dinoFx.HiddenPart("ShatteredBolts", Vector3.one * 0.2)
	part.CFrame = CFrame.new()
	for index = 1, Tune.BOLTS do
		local a, b = Instance.new("Attachment"), Instance.new("Attachment")
		a.Parent, b.Parent = part, part
		bolts[index] = {
			A = a,
			B = b,
			Look = shatteredBolts.New(a, b, part, 1.4),
			From = 0,
			EndsAt = 0,
			NextAt = 0,
			Of = nil,
			Foot = nil,
		}
	end
	part.Parent = Workspace.Terrain
end

-- Whose core it is, and how high his pool's lava stands.
function shatteredCore.SetHost(bone: (name: string) -> CFrame?, top: number)
	lavaTop = top
	-- One that is no number for a frame (never equal to itself) is not there: what is laid by it would stay broken.
	boneOf = function(name)
		local at = bone(name)
		return if at and at.Position == at.Position and at.LookVector == at.LookVector then at else nil
	end
end

-- How hot it burns: 0 out, 1 as it hangs, more in a move.
function shatteredCore.Heat(share: number)
	heat = share
end

-- How wild his lightning is: 0 none (the shattered giant), 1 The Core's.
function shatteredCore.Lightning(share: number)
	wild = share
	if share > 0 and #bolts == 0 then buildBolts() end
end

-- `run` unless something else of his has begun by then.
local function later(seconds: number, run: () -> ())
	local mine = turn
	creatureFx.Later(seconds, function()
		if turn == mine then run() end
	end)
end

-- Both hands are down: the light cannot hold him. It gutters, and lets go of one piece after another; the core falls last.
function shatteredCore.Break()
	turn += 1
	local bone = if boneOf then boneOf("Heart") else nil
	if not bone then return end
	coreGiantFx.HeartLit(bone.Position, UP)
	creatureFx.Shake(bone.Position, 2, 130)
	local was = heat
	for _, gutter in GUTTERS do
		later(gutter.At, function()
			heat = was * gutter.Heat
		end)
	end
	for _, piece in PIECES do
		later(piece.LetsGo, function()
			shatteredBinds.Snap("Body", piece.Name)
		end)
	end
	later(LAST, function()
		shatteredBinds.Snap("Body")
	end)
end

-- It lets go of him: down on the lava any moment, and `onDown` is called as it is. By its own bone, not by a mark: it falls from wherever it hung, and
-- out of his wheel that is later.
function shatteredCore.Lie(onDown: (() -> ())?)
	isBare = true
	throb = #THROBS + 1
	falls = { Until = clock + Tune.FALLS, OnDown = onDown }
end

-- Open from Lie until it is shut.
function shatteredCore.IsBare(): boolean
	return isBare
end

-- (The lava's own answer is lavaTouch's.)
local function land(bone: CFrame)
	local at = Vector3.new(bone.Position.X, lavaTop, bone.Position.Z)
	coreGiantFx.Flash(at + UP * 7, 0.75, 70, 0.6)
	throwBare(at + UP * 2, UP, { { "Beat", 1 }, { "Rays", 11 }, { "Steam", 12 } })
	shatteredBurst.Throw(at + UP * 3, UP, { { "FireStreaks", 18 }, { "Lava", 12 }, { "Embers", 14 } })
	creatureFx.Shake(at, 3.2, 140)
end

-- It tries to rise and falls back.
function shatteredCore.Try()
	shatteredBinds.Join("Body", nil, 0.3)
	creatureFx.Later(0.55, function()
		if isBare then shatteredBinds.Snap("Body") end
	end)
	local bone = if boneOf then boneOf("Heart") else nil
	if bone then throwBare(bone.Position, UP, { { "Beat", 1 }, { "Rays", 6 } }) end
end

-- It flares, reaches out to each of his pieces where it lies and wrenches it up: they come home from the chest out.
function shatteredCore.Mend()
	turn += 1
	isBare, falls = false, nil
	shatteredBinds.Bears("Body", math.huge)
	local heart = if boneOf then boneOf("Heart") else nil
	if heart then
		throwBare(heart.Position, UP, { { "Beat", 1 }, { "Rays", 11 } })
		coreGiantFx.Flash(heart.Position, 0.7, 60, 0.5)
	end
	for _, piece in PIECES do
		later(piece.Pulled, function()
			shatteredBinds.Join("Body", piece.Name, 0.05)
		end)
	end
	for _, home in HOMES do
		later(home.At, function()
			creatureFx.Shake(if heart then heart.Position else Vector3.zero, home.Shake, 120)
			for _, name in home.Of do
				local bone = if boneOf then boneOf(name) else nil
				local core = if boneOf then boneOf("Heart") else nil
				if not bone or not core then continue end
				shatteredBurst.Throw(bone.Position:Lerp(core.Position, 0.3), bone.Position - core.Position, {
					{ "VioletHit", 1 },
					{ "RockChips", 6 },
					{ "Glints", 3 },
				})
			end
		end)
	end
	later(HOLDS, function()
		shatteredBinds.Join("Body", nil, 0.1)
		shatteredBinds.Bears("Body", nil)
	end)
end

-- What it was at is broken off: nothing of it is still to come.
function shatteredCore.LetGo()
	turn += 1
	shatteredBinds.Bears("Body", nil)
end

-- His pieces have it again, all at once.
function shatteredCore.Shut()
	turn += 1
	isBare, falls = false, nil
	shatteredBinds.Bears("Body", nil)
	shatteredBinds.Join("Body", nil, 0.4)
	local bone = if boneOf then boneOf("Heart") else nil
	if not bone then return end
	throwBare(bone.Position, UP, { { "Beat", 1 }, { "Rays", 8 } })
	coreGiantFx.Flash(bone.Position, 0.5, 46, 0.4)
	creatureFx.Shake(bone.Position, 2, 110)
end

-- His light out through a seam at `at`, along `out`: `hard` 0 to 1.
function shatteredCore.Leak(at: Vector3, out: Vector3, hard: number)
	throwBare(at, out, { { "Leak", 3 + math.round(6 * hard) } })
end

function shatteredCore.Clear()
	heat, isBare, wild, shown, falls = 0, false, 0, -1, nil
	turn += 1
	if glow then glow.Enabled = false end
	if ember then ember.Enabled = false end
	if lamp then deepLamps.Turn(lamp, false) end
	lit = 0
	for _, bolt in bolts do
		shatteredBolts.Hide(bolt.Look)
	end
end

local function stepBolt(index: number, bolt: TBolt)
	local bones = boneOf
	if not bones then return end
	local pair, foot = bolt.Of, bolt.Foot
	if pair then
		-- Its ends stay on what it struck.
		local a, b = bones(pair.A.Bone), bones(pair.B.Bone)
		if clock >= bolt.EndsAt or not a then
			bolt.Of = nil
			shatteredBolts.Hide(bolt.Look)
			bolt.NextAt = clock + random:NextNumber(Tune.RESTS.Min, Tune.RESTS.Max) / wild
			return
		end
		shatteredBolts.Step(bolt.Look, (clock - bolt.From) / (bolt.EndsAt - bolt.From))
		bolt.A.WorldPosition = a * pair.A.Offset
		bolt.B.WorldPosition = foot or (if b then b * pair.B.Offset else a.Position)
		return
	end
	if clock < bolt.NextAt or wild <= 0 or heat <= 0 then return end
	pair = shatteredLinks[random:NextInteger(1, #shatteredLinks)]
	local a, b = bones(pair.A.Bone), bones(pair.B.Bone)
	if not a or not b then return end
	local from, to = a * pair.A.Offset, b * pair.B.Offset
	if index == 1 and random:NextNumber() < Tune.DOWN then
		local way = random:NextNumber(0, 6.28)
		to = Vector3.new(from.X + math.cos(way) * 9, lavaTop, from.Z + math.sin(way) * 9)
		bolt.Foot = to
	else
		bolt.Foot = nil
	end
	bolt.Of = pair
	bolt.From = clock
	bolt.EndsAt = clock + random:NextNumber(Tune.STANDS.Min, Tune.STANDS.Max)
	local wide = random:NextNumber(Tune.WIDE.Min, Tune.WIDE.Max)
	shatteredBolts.Wide(bolt.Look, shatteredBolts.Fit(from, wide * 1.2), shatteredBolts.Fit(to, wide * 0.7))
	local long = (to - from).Magnitude
	local way = (to - from) / math.max(long, 0.1)
	shatteredBolts.Strike(bolt.Look, long, wide)
	shatteredBolts.Step(bolt.Look, 0)
	bolt.A.WorldCFrame = CFrame.lookAlong(from, (way + random:NextUnitVector() * 0.7).Unit)
		* CFrame.Angles(0, math.pi / 2, 0)
	bolt.B.WorldCFrame = CFrame.lookAlong(to, (way + random:NextUnitVector() * 0.7).Unit)
		* CFrame.Angles(0, math.pi / 2, 0)
	shatteredBolts.Curve(bolt.Look, long * 0.3, long * 0.3)
	throwBare(to, if bolt.Foot then UP else -way, { { "Bite", if bolt.Foot then 7 else 4 } })
end

-- Once a frame after his bones are posed, `dt` of the enemies' time.
function shatteredCore.Step(dt: number)
	clock += dt
	if dt <= 0 then return end
	local bone = if boneOf then boneOf("Heart") else nil
	if heat <= 0 or not bone or not creatureFx.IsNear(bone.Position, Tune.SEEN) then
		falls = nil
		if shown ~= 0 and host then
			shown = 0
			if glow then glow.Enabled = false end
			if ember then ember.Enabled = false end
			if lamp then deepLamps.Turn(lamp, false) end
			lit = 0
		end
		return
	end
	local falling = falls
	if falling then
		if clock >= falling.Until or bone.Position.Y - lavaTop < Tune.TOUCHES then
			falls = nil
			landedAt, throb, beat = clock, 1, 1
			land(bone)
			if falling.OnDown then falling.OnDown() end
		end
	end
	local at = host or build()
	burstHost.PlaceAt(at, bone.Position)
	beat = math.max(beat - (if isBare then Tune.FADES_BARE else Tune.FADES) * dt * beat, 0)
	local due = if isBare then THROBS[throb] else nil
	if due and clock >= landedAt + due then
		throb += 1
		beat = 1
		throwBare(bone.Position, UP, { { "Beat", 1 }, { "Rays", 7 }, { "Steam", 6 } })
	elseif not isBare and clock >= beatAt then
		beatAt = clock + 1 / (Tune.BEATS * math.max(heat, 0.4))
		beat = 1
	end
	local look = (if isBare then 100 else 0) + math.round(heat * 10)
	if look ~= shown then
		shown = look
		local size = (if isBare then Tune.GLOW_BARE else Tune.GLOW) * math.min(heat, 1.5)
		local share = fxBudget.Share()
		if glow then
			glow.Size = NumberSequence.new(size)
			glow.Rate = 5
			glow.Enabled = true
		end
		if ember then
			ember.Rate = (if isBare then Tune.EMBERS_BARE else Tune.EMBERS) * heat * share
			ember.Enabled = true
		end
	end
	local light = lamp
	if light then
		local peak = (if isBare then Tune.LIGHT_BARE else Tune.LIGHT) * math.min(heat, 1.15)
		local now = if fxBudget.Share() <= 0.4
			then 0
			else math.round(peak * (if isBare then 0.5 + 0.5 * beat else 0.75 + 0.25 * beat) / Tune.STEP) * Tune.STEP
		if now ~= lit then
			lit = now
			light.Brightness = now
			deepLamps.Turn(light, now > 0)
		end
	end
	for index, bolt in bolts do
		stepBolt(index, bolt)
	end
end

-- One of its bursts' copies built a call, ahead of the fight: true once all are there.
shatteredCore.Warm = warmBare :: () -> boolean

return shatteredCore
