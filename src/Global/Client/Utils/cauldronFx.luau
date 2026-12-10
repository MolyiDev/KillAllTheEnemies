-- The Cauldron as it is drawn (over witchFx): it appears in a puff high over its spot, falls (its shadow growing under
-- it) and crashes down (the house look's blow in rose and brew, the floor broken, the brew thrown up), rocks and
-- settles; then it boils: its fire lit under it, steam and bubbles off the brew, its ladle stirring, its bubbles
-- swelling and popping, a ring of glowing squares where its heal reaches, and every boil the brew spat up and a square
-- ring pulsed out to the ring. A monster it boils is splashed; a teammate it heals glows. Boiled dry, it sinks away.
-- Its numbers are WitchCore.Cauldron's; said when by the Cauldron kind.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local witchFx = require(script.Parent.witchFx)
local WitchCore = require(ReplicatedStorage.GlobalShared.Core.WitchCore)

local cauldronFx = {}

local CauldronTune = WitchCore.Cauldron
local UP = Vector3.yAxis
-- The model's pieces that move on their own once it is down (stir).
local MOVING = table.freeze({ "Ladle", "Bubble1", "Bubble2", "Bubble3", "Brew" })

local Tune = table.freeze({
	POOF = {
		Core = NumberRange.new(1, 1),
		Smoke = NumberRange.new(7, 9),
		Glints = NumberRange.new(12, 16),
		Frame = NumberRange.new(1, 1),
	},
	SHADOW = { Shadow = NumberRange.new(1, 1) },
	-- The falling pot turns over TUMBLE radians at most, righting itself as it lands, and spins about its height.
	TUMBLE = 0.55,
	FALL_SPIN = 2.2,
	FALL_SMOKE = 18,
	FALL_GLINTS = 40,
	-- Its landing: the blow's reach (the floor broken that far round it), its bricks; it pops PULSE past its size and
	-- settles in POP_SECONDS, rocking ROCK radians every way and back over ROCK_SECONDS.
	LAND_REACH = 7,
	LAND_CRATER = 6.5,
	LAND_BRICKS = 16,
	POP = 0.16,
	POP_SECONDS = 0.28,
	ROCK = 0.12,
	ROCK_SECONDS = 0.9,
	-- Its fire (a box over the logs, at FIRE_UP of the model) and its steam (a box at the rim), fed a second.
	FIRE_UP = 0.18,
	FLAMES = 22,
	EMBERS = 7,
	SMOKE = 2.5,
	STEAM = 3.5,
	BUBBLES = 5,
	SPARKLE = 4,
	-- The ladle goes round once in STIR seconds; a bubble swells over BUBBLE seconds from a third of its size to its
	-- size and pops, the three out of step; the brew bobs BOB studs.
	STIR = 2.6,
	BUBBLE = 1.3,
	BOB = 0.06,
	-- A boil: the brew spat up at the rim, and a square ring out to the ring's reach.
	GUSH = {
		Core = NumberRange.new(1, 1),
		Brew = NumberRange.new(14, 18),
		Shade = NumberRange.new(5, 7),
		Steam = NumberRange.new(3, 4),
	},
	BOIL = {
		Core = NumberRange.new(1, 1),
		Splash = NumberRange.new(8, 11),
		Shade = NumberRange.new(3, 4),
		Steam = NumberRange.new(2, 3),
	},
	-- The ring: a glowing square every RING_GAP studs round it (RING_FEWEST to RING_MOST), each fed RING_GLOW squares
	-- and RING_MOTES motes a second.
	RING_GAP = 3.2,
	RING_FEWEST = 14,
	RING_MOST = 36,
	RING_GLOW = 1.1,
	RING_MOTES = 0.9,
	-- A teammate it heals, and how often their heart pops at the most.
	HEALED = {
		Ring = NumberRange.new(1, 1),
		Rise = NumberRange.new(5, 7),
		Shade = NumberRange.new(2, 3),
		Glints = NumberRange.new(3, 5),
	},
	HEART = 0.75,
	HEART_EVERY = 1.4,
	SINK_BURST = {
		Steam = NumberRange.new(8, 10),
		Smoke = NumberRange.new(6, 8),
		Pixels = NumberRange.new(10, 14),
		Puffs = NumberRange.new(5, 7),
	},
	LIGHT = 1.6,
})

-- A cauldron as drawn: its model and the parts that move on their own with each one's rest in the model's frame (at
-- its scale), where it lands, its ring's reach, and its clock (os.clock): it lands at LandsAt and sinks from SinkAt.
type TCauldron = {
	Model: Model?,
	-- How many times its model it is drawn now (written only when it changes: every part is written).
	Size: number,
	Moving: { BasePart },
	Rests: { CFrame },
	Frames: { CFrame },
	Names: { string },
	At: Vector3,
	Radius: number,
	Height: number,
	StartAt: number,
	LandsAt: number,
	SinkAt: number,
	PulseAt: number,
	IsDown: boolean,
	Yaw: number,
	TumbleAxis: Vector3,
	Fall: witchFx.TRider?,
	Fire: witchFx.TRider?,
	Steam: witchFx.TRider?,
	Ring: { witchFx.TRider },
	Light: PointLight?,
}

local cauldrons: { [number]: TCauldron } = {}
-- When each healed body last had a heart over it (os.clock).
local heartAt: { [BasePart]: number } = setmetatable({}, { __mode = "k" }) :: any
-- The same for healed structures, by their top (which never moves while one stands).
local mendHeartAt: { [Vector3]: number } = {}
local random = Random.new()

-- Called as a cauldron lands, as a boil spits, and as it sinks: where.
cauldronFx.OnLanded = nil :: ((at: Vector3) -> ())?
cauldronFx.OnPulse = nil :: ((at: Vector3) -> ())?

local function dropRiders(cauldron: TCauldron, linger: number)
	-- One at a time: a list holding a nil (the fall's rider, gone once it lands) stops a loop over it short.
	if cauldron.Fall then witchFx.Unride(cauldron.Fall, linger) end
	if cauldron.Fire then witchFx.Unride(cauldron.Fire, linger) end
	if cauldron.Steam then witchFx.Unride(cauldron.Steam, linger) end
	for _, rider in cauldron.Ring do
		witchFx.Unride(rider, linger)
	end
	cauldron.Fall, cauldron.Fire, cauldron.Steam = nil, nil, nil
	table.clear(cauldron.Ring)
end

-- Cauldron `id` called down onto `at` (on the floor), its ring `radius` out, boiling `seconds` once down, falling for
-- `drop` seconds from now.
function cauldronFx.Plant(id: number, at: Vector3, radius: number, seconds: number, drop: number)
	local old = cauldrons[id]
	if old then cauldronFx.Gone(id) end

	local now = os.clock()
	local high = at + UP * CauldronTune.DROP_HEIGHT
	witchFx.Burst("Poof", Tune.POOF, high, UP, 1)
	witchFx.Burst("Shadow", Tune.SHADOW, at, UP, 1)
	witchFx.Flash(high, 0.8)

	local model = witchFx.Model("Cauldron")
	local moving, rests, names = {}, {}, {}
	local height = 5.8 * CauldronTune.SCALE
	if model then
		model:ScaleTo(CauldronTune.SCALE)
		local pivot = model:GetPivot()
		for _, name in MOVING do
			local part = witchFx.Piece(model, name)
			if not part then continue end
			moving[#moving + 1] = part
			rests[#rests + 1] = pivot:ToObjectSpace(part.CFrame)
			names[#names + 1] = name
		end
		local _, size = model:GetBoundingBox()
		height = size.Y
		model:PivotTo(CFrame.new(high))
		model.Parent = witchFx.Folder()
	end
	local body = if model then witchFx.Piece(model, "Body") else nil
	local fall = if body then witchFx.Ride("FallTrail", body, Vector3.new(2, 2, 2), CFrame.identity) else nil

	cauldrons[id] = {
		Model = model,
		Size = CauldronTune.SCALE,
		Moving = moving,
		Rests = rests,
		Frames = table.create(#moving, CFrame.identity),
		Names = names,
		At = at,
		Radius = radius,
		Height = height,
		StartAt = now,
		LandsAt = now + drop,
		SinkAt = now + drop + seconds,
		PulseAt = now + drop + CauldronTune.BOIL_TICK,
		IsDown = false,
		Yaw = random:NextNumber(0, 2 * math.pi),
		TumbleAxis = Vector3.new(random:NextNumber(-1, 1), 0, random:NextNumber(-1, 1)).Unit,
		Fall = fall,
		Fire = nil,
		Steam = nil,
		Ring = {},
		Light = nil,
	}
end

-- The ring of glowing squares where its heal reaches, each on the floor under its point.
local function layRing(cauldron: TCauldron)
	local radius = cauldron.Radius
	local count = math.clamp(math.round(2 * math.pi * radius / Tune.RING_GAP), Tune.RING_FEWEST, Tune.RING_MOST)
	for index = 1, count do
		local angle = (index - 0.5) / count * 2 * math.pi
		local point = cauldron.At + Vector3.new(math.cos(angle), 0, math.sin(angle)) * radius
		local floor = witchFx.Floor(point + UP * 2)
		local rider = witchFx.Stand("RingGlow", Vector3.new(1, 0.2, 1), CFrame.new(floor))
		if rider then table.insert(cauldron.Ring, rider) end
	end
end

local function land(cauldron: TCauldron)
	cauldron.IsDown = true
	local at = cauldron.At
	witchFx.Blow(at, Tune.LAND_REACH, Tune.LAND_CRATER, Tune.LAND_BRICKS)
	if cauldron.Fall then witchFx.Unride(cauldron.Fall :: witchFx.TRider, 1) end
	cauldron.Fall = nil
	local model = cauldron.Model
	local body = if model then witchFx.Piece(model, "Body") else nil
	if body then
		local scale = CauldronTune.SCALE
		cauldron.Fire =
			witchFx.Ride("Fire", body, Vector3.new(2.4, 0.6, 2.4) * scale, CFrame.new(0, Tune.FIRE_UP * scale, 0))
		local rim = witchFx.Point(body, "Rim")
		cauldron.Steam = witchFx.Ride(
			"Steam",
			body,
			Vector3.new(2.6, 0.3, 2.6) * scale,
			if rim then CFrame.new(rim.Position) else CFrame.new(0, 3.6 * scale, 0)
		)
		local light = Instance.new("PointLight")
		light.Color = witchFx.FLAME
		light.Range = 22
		light.Brightness = 0.27
		light.Shadows = false
		light.Parent = body
		cauldron.Light = light
	end
	layRing(cauldron)
	local onLanded = cauldronFx.OnLanded
	if onLanded then onLanded(at) end
end

-- One boil's beat: the brew spat up at the rim and a square ring out to where it heals.
local function pulse(cauldron: TCauldron)
	local rim = cauldron.At + UP * (3.7 * CauldronTune.SCALE)
	witchFx.Burst("Gush", Tune.GUSH, rim, UP, 1)
	witchFx.Shock(cauldron.At, cauldron.Radius)
	witchFx.Flash(rim, 0.5)
	local onPulse = cauldronFx.OnPulse
	if onPulse then onPulse(rim) end
end

-- The pot's frame `age` seconds after it was called (os.clock seconds), and how big it is drawn (a pop on landing).
local function frameOf(cauldron: TCauldron, now: number): (CFrame, number)
	local at = cauldron.At
	local yaw = CFrame.Angles(0, cauldron.Yaw, 0)
	if now < cauldron.LandsAt then
		local share = (now - cauldron.StartAt) / math.max(cauldron.LandsAt - cauldron.StartAt, 1e-3)
		-- Falling as a thing falls: slow at the top, fastest as it lands.
		local y = CauldronTune.DROP_HEIGHT * (1 - share * share)
		local tumble = Tune.TUMBLE * (1 - share)
		local spin = Tune.FALL_SPIN * (1 - share) * (1 - share)
		return CFrame.new(at + UP * y) * CFrame.fromAxisAngle(cauldron.TumbleAxis, tumble) * CFrame.Angles(
			0,
			cauldron.Yaw + spin,
			0
		),
			1
	end

	local since = now - cauldron.LandsAt
	local pop = if since < Tune.POP_SECONDS
		then 1 + Tune.POP * math.sin(since / Tune.POP_SECONDS * math.pi) * (1 - since / Tune.POP_SECONDS)
		else 1
	local rockShare = math.clamp(since / Tune.ROCK_SECONDS, 0, 1)
	local rock = Tune.ROCK * math.sin(rockShare * math.pi * 3) * (1 - rockShare) * (1 - rockShare)
	local sink = 0
	if now > cauldron.SinkAt then
		local share = math.clamp((now - cauldron.SinkAt) / CauldronTune.SINK, 0, 1)
		sink = cauldron.Height * share * share
	end
	return CFrame.new(at - UP * sink) * yaw * CFrame.Angles(rock, 0, rock * 0.6), pop
end

-- Its own moving parts: the ladle stirring, the bubbles swelling and popping, the brew bobbing.
local function stir(cauldron: TCauldron, root: CFrame, now: number)
	local model = cauldron.Model
	if not model then return end
	local since = now - cauldron.LandsAt
	for index, part in cauldron.Moving do
		local rest = cauldron.Rests[index]
		local name = cauldron.Names[index]
		if name == "Ladle" then
			-- About the pot's middle line, which the ladle's pivot is on.
			local turn = since / Tune.STIR * 2 * math.pi
			cauldron.Frames[index] = root * CFrame.Angles(0, turn, 0) * rest
		elseif name == "Brew" then
			cauldron.Frames[index] = root * CFrame.new(0, math.sin(since * 4.5) * Tune.BOB, 0) * rest
		else
			-- A bubble swells from a third of its size, pops (hidden a beat) and starts again, each out of step.
			local phase = (since / Tune.BUBBLE + index * 0.37) % 1
			local grow = if phase < 0.85 then 0.35 + 0.75 * phase / 0.85 else 0
			cauldron.Frames[index] = root * rest * CFrame.new(0, (grow - 1) * 0.15, 0)
			local clear = if grow <= 0 then 1 else 0
			if part.LocalTransparencyModifier ~= clear then part.LocalTransparencyModifier = clear end
		end
	end
	-- On the world its parts are in (a show's viewport: witchFx.SetWorld).
	witchFx.Root():BulkMoveTo(cauldron.Moving, cauldron.Frames, Enum.BulkMoveMode.FireCFrameChanged)
end

local function stepCauldron(id: number, cauldron: TCauldron, now: number, dt: number)
	local model = cauldron.Model
	if not cauldron.IsDown and now >= cauldron.LandsAt then land(cauldron) end
	if now > cauldron.SinkAt + CauldronTune.SINK then
		cauldrons[id] = nil
		dropRiders(cauldron, 1.5)
		if model then model:Destroy() end
		return
	end

	local root, size = frameOf(cauldron, now)
	if model then
		local scale = CauldronTune.SCALE * size
		if math.abs(scale - cauldron.Size) > 0.005 then
			cauldron.Size = scale
			model:ScaleTo(scale)
		end
		model:PivotTo(root)
		-- Its own pieces move once its landing's pop is over (their rests are at its own size).
		if cauldron.IsDown and size == 1 then stir(cauldron, root, now) end
	end
	local fall = cauldron.Fall
	if fall then
		witchFx.Feed(fall, "Smoke", Tune.FALL_SMOKE, dt)
		witchFx.Feed(fall, "Glints", Tune.FALL_GLINTS, dt)
	end
	if not cauldron.IsDown or now > cauldron.SinkAt then return end

	local fire, steam = cauldron.Fire, cauldron.Steam
	if fire then
		witchFx.Feed(fire, "Flames", Tune.FLAMES, dt)
		witchFx.Feed(fire, "Embers", Tune.EMBERS, dt)
		witchFx.Feed(fire, "Smoke", Tune.SMOKE, dt)
	end
	if steam then
		witchFx.Feed(steam, "Steam", Tune.STEAM, dt)
		witchFx.Feed(steam, "Bubbles", Tune.BUBBLES, dt)
		witchFx.Feed(steam, "Sparkle", Tune.SPARKLE, dt)
	end
	for _, rider in cauldron.Ring do
		witchFx.Feed(rider, "Glow", Tune.RING_GLOW, dt)
		witchFx.Feed(rider, "Motes", Tune.RING_MOTES, dt)
	end
	local light = cauldron.Light
	if light then light.Brightness = 0.25 + 0.08 * math.sin(now * 17) * math.sin(now * 5.3) end
	if now >= cauldron.PulseAt then
		cauldron.PulseAt += CauldronTune.BOIL_TICK
		pulse(cauldron)
	end
end

-- Monsters boiled out of cauldron `id`'s ring: a splash over each chest in `chests`.
function cauldronFx.Boiled(chests: { Vector3 })
	for _, chest in chests do
		witchFx.Burst("Boil", Tune.BOIL, chest, UP, 1)
	end
end

-- Teammates healed in a ring (each body's root): a glow on each, and now and then the potion's heart.
function cauldronFx.Healed(roots: { BasePart })
	local now = os.clock()
	for _, root in roots do
		witchFx.OnBody("HealSmall", root, CFrame.new(0, -2.8, 0), Tune.HEALED, 1)
		if now - (heartAt[root] or -math.huge) < Tune.HEART_EVERY then continue end
		heartAt[root] = now
		local model = root.Parent
		local head = if model then model:FindFirstChild("Head") else nil
		witchFx.Heart(if head and head:IsA("BasePart") then head else root, Tune.HEART)
	end
end

-- Structures healed in a ring (the top of each): a glow on the floor under each, and now and then the potion's heart.
function cauldronFx.Mended(tops: { Vector3 })
	local now = os.clock()
	for _, top in tops do
		local isHeart = now - (mendHeartAt[top] or -math.huge) >= Tune.HEART_EVERY
		if isHeart then mendHeartAt[top] = now end
		witchFx.Mend("HealSmall", Tune.HEALED, top, if isHeart then Tune.HEART else nil)
	end
end

-- Cauldron `id` is boiled dry (or gone): it sinks away from now, steaming.
function cauldronFx.Gone(id: number)
	local cauldron = cauldrons[id]
	if not cauldron then return end
	local now = os.clock()
	if not cauldron.IsDown then
		-- Gone before it landed: it vanishes in a puff where it was.
		cauldrons[id] = nil
		dropRiders(cauldron, 1)
		if cauldron.Model then
			witchFx.Burst("Poof", Tune.POOF, cauldron.Model:GetPivot().Position, UP, 1)
			cauldron.Model:Destroy()
		end
		return
	end
	if now < cauldron.SinkAt then cauldron.SinkAt = now end
	witchFx.Burst("Sink", Tune.SINK_BURST, cauldron.At + UP * 2, UP, 1)
	for _, rider in cauldron.Ring do
		witchFx.Unride(rider, 1.5)
	end
	table.clear(cauldron.Ring)
	if cauldron.Light then cauldron.Light:Destroy() end
	cauldron.Light = nil
end

function cauldronFx.Step(dt: number, timeScale: number)
	witchFx.Step(timeScale)
	local now = os.clock()
	for id, cauldron in cauldrons do
		stepCauldron(id, cauldron, now, dt * timeScale)
	end
end

return cauldronFx
