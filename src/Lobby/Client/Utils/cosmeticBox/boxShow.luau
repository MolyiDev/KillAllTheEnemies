-- The cosmetic box as a body: how it breathes and looks about, and how it opens (PlanCosmeticBoxes.md 7). Fed its Gems
-- it bites them out of the air, gulps, hiccups a brighter light for each rarity, holds the big ones in with its cheeks
-- full, swallows, and spits the prize out. Its beats are boxTimes'. The films play this same file
-- (Assets/effects/cosmeticbox, take.sh).
local Workspace = game:GetService("Workspace")
local StarterPlayer = game:GetService("StarterPlayer")
local boxTimes = require(script.Parent.boxTimes)
local boxSnack = require(script.Parent.boxSnack)
local voxels = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.voxels)

local boxShow = {}
-- How big the box being built is against its model (New's `size`), for its emitters.
boxShow.Grown = 1

-- What there is to hear, as it happens: (the box, what, its rarity or number). Empty until somebody listens.
boxShow.Cue = function(_box: any, _what: string, _which: (string | number)?) end

local SOFT = "rbxassetid://131076345923453"
local BLOCK = "rbxassetid://89149759592651"
local FATFRAME = "rbxassetid://75984748419851"
local PUFF = "rbxassetid://137289777881204"
local WHITE = Color3.new(1, 1, 1)
local UP = Vector3.yAxis

-- Pale, hue, deep: Theme.Rarities' accents as light.
local RAMPS = table.freeze({
	Common = { Color3.fromRGB(255, 255, 255), Color3.fromRGB(196, 206, 226), Color3.fromRGB(96, 104, 132) },
	Rare = { Color3.fromRGB(228, 210, 255), Color3.fromRGB(150, 84, 255), Color3.fromRGB(84, 34, 186) },
	Epic = { Color3.fromRGB(255, 214, 240), Color3.fromRGB(255, 56, 170), Color3.fromRGB(164, 16, 104) },
	Legendary = { Color3.fromRGB(255, 246, 196), Color3.fromRGB(255, 186, 30), Color3.fromRGB(206, 100, 8) },
	Mythic = { Color3.fromRGB(255, 214, 196), Color3.fromRGB(240, 40, 54), Color3.fromRGB(138, 6, 26) },
	Gem = { Color3.fromRGB(220, 250, 255), Color3.fromRGB(70, 190, 255), Color3.fromRGB(22, 86, 200) },
	-- What flies off a BOX SNACK: its glaze, its hide.
	Snack = { Color3.fromRGB(255, 203, 76), Color3.fromRGB(230, 102, 16), Color3.fromRGB(148, 62, 44) },
})

-- Degrees, studs and shares; a spring is {hertz, damping}.
local Tune = table.freeze({
	JAW = { 5.2, 0.52 },
	SQUASH = { 4.6, 0.34 },
	LOOK = { 6, 0.9 },
	TONGUE = { 3.4, 0.42 },
	ROLL = { 4, 0.36 },
	-- The mouth: agape for the Gems, panting at rest, and thrown back as it spits.
	AGAPE = 40,
	REST = 11,
	THROWN = 64,
	AJAR = 11,
	-- The model is made at the size the lobby's big one is drawn (8 pixels a stud); everything here is in a box this
	-- much smaller.
	MODEL = 0.8,
	-- The tongue: how far it stands off the lip, how far out of its bend the lip's front is, how far back it slides as
	-- it goes in (studs), and how far the jaw stays off it (degrees).
	TONGUE_CLEAR = 0.05,
	LIP = 0.25,
	SLID = 1.9,
	TONGUE_BITE = 6,
	-- Its tail: how far it wags (degrees), and how fast at rest and pleased.
	WAG = 13,
	WAG_CALM = 3.2,
	WAG_GLAD = 17,
	-- How long it stays pleased with itself (seconds), and how fast its face changes: opening, pleased, back at rest.
	PLEASED = 2.6,
	FACE_OPEN = 70,
	FACE_PLEASED = 14,
	FACE_REST = 3.6,
	-- A lid shut, and how far an eye turns up, down and round (degrees).
	LID = 95,
	LOOK_UP = 24,
	LOOK_ROUND = 26,
	-- A hiccup: the crouch before it, how high it jumps, how far its mouth is knocked open, each more a rarity.
	CROUCH = 0.12,
	AIR = 0.24,
	JUMP = 0.42,
	JUMP_STEP = 0.2,
	KNOCK = 9,
	KNOCK_STEP = 5,
	-- Cheeks full: how wide, and how hard it trembles.
	CHEEKS = 0.2,
	TREMBLE = 0.07,
	-- One slips half out of its teeth this far into a Legendary's held breath, this long, before it is bitten back.
	SLIP = 0.5,
	SLIP_SECONDS = 0.13,
	-- What it can not hold: how wide it swells (each thump inside it a step), how high off the floor that lifts it
	-- (studs), and how it is thrown as it comes out: how high, how long, once over backward.
	SWELL = 0.7,
	FLOAT = 0.95,
	THROW_HIGH = 2.1,
	THROW_LONG = 0.62,
	-- Many at once: the mouth shut and the crouch this long before each, where there is room for it.
	WIND_UP = 0.13,
	GEMS = 26,
	GEM_FLIGHT = 0.46,
	-- Many snacks: its mouth held wide, how far each one going down nods it (degrees a second: never near shut), and
	-- its belly: how wide they all make it, how it bulges as it shuts its mouth on them, and what is left of that once
	-- it has swallowed. FULL is its spring.
	GAPE = 43,
	NOD = 210,
	STUFFED = 0.42,
	BULGE = 0.52,
	SWALLOWED = 0.3,
	FULL = { 4.4, 0.3 },
})

local function numbers(points: { number }, scale: number?): NumberSequence
	local keys = {}
	for i = 1, #points, 2 do
		table.insert(keys, NumberSequenceKeypoint.new(points[i], points[i + 1] * (scale or 1)))
	end
	return NumberSequence.new(keys)
end
local function colors(...: Color3): ColorSequence
	local list, keys = { ... }, {}
	for i, color in list do
		keys[i] = ColorSequenceKeypoint.new((i - 1) / (#list - 1), color)
	end
	return ColorSequence.new(keys)
end
local function progress(t: number, at: number, seconds: number): number
	return math.clamp((t - at) / seconds, 0, 1)
end
local function smooth(k: number): number
	return k * k * (3 - 2 * k)
end
local function struck(t: number, at: number, seconds: number): number
	if t < at or t >= at + seconds then return 0 end
	local k = 1 - (t - at) / seconds
	return k * k
end

-- ============================== Its light and what it throws

local function newEmitter(parent: Instance, name: string, texture: string, props: { [string]: any }): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Texture = texture
	emitter.LightInfluence = 0
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.SpreadAngle = Vector2.new(180, 180)
	for key, value in props do
		(emitter :: any)[key] = value
	end
	local grown = boxShow.Grown
	if grown ~= 1 then
		local sizes = {}
		for index, key in emitter.Size.Keypoints do
			sizes[index] = NumberSequenceKeypoint.new(key.Time, key.Value * grown, key.Envelope * grown)
		end
		emitter.Size = NumberSequence.new(sizes)
		emitter.Speed = NumberRange.new(emitter.Speed.Min * grown, emitter.Speed.Max * grown)
		emitter.Acceleration *= grown
	end
	emitter.Parent = parent
	if texture == BLOCK then voxels.Dress(emitter) end
	return emitter
end

-- One colour's layers on the mouth and the floor. `size` grows them with the rarity.
local function buildLight(name: string, mouth: Attachment, feet: Attachment, size: number)
	local pale, hue, deep = table.unpack(RAMPS[name])
	local root = math.sqrt(size)
	local out = Enum.NormalId.Front
	return {
		-- Leaking between the teeth: flat bars, gone at once.
		Leak = newEmitter(mouth, `Leak{name}`, BLOCK, {
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			EmissionDirection = out,
			SpreadAngle = Vector2.new(12, 78),
			Squash = numbers({ 0, -3, 1, -3 }),
			Lifetime = NumberRange.new(0.12, 0.2),
			Speed = NumberRange.new(24, 40),
			Drag = 9,
			Size = numbers({ 0, 0.7, 1, 0.25 }, root),
			Color = colors(WHITE, pale, hue),
			LightEmission = 1,
			Brightness = 2,
		}),
		Flash = newEmitter(mouth, `Flash{name}`, SOFT, {
			Lifetime = NumberRange.new(0.2, 0.24),
			Speed = NumberRange.new(0),
			Size = numbers({ 0, 5, 1, 9 }, root),
			Transparency = numbers({ 0, 0.35, 1, 1 }),
			Color = colors(pale, hue),
			LightEmission = 1,
			ZOffset = 1,
		}),
		-- Cubes coughed out, jumping then hanging, a third of them the deep tone.
		Cough = newEmitter(mouth, `Cough{name}`, BLOCK, {
			EmissionDirection = out,
			SpreadAngle = Vector2.new(58, 58),
			Lifetime = NumberRange.new(0.55, 0.95),
			Speed = NumberRange.new(14 * root, 30 * root),
			Drag = 4.5,
			Acceleration = Vector3.new(0, -16, 0),
			Size = numbers({ 0, 0.55, 0.3, 0.8, 0.8, 0.6, 1, 0 }, root),
			Color = colors(pale, hue, deep),
			LightEmission = 0.45,
			Brightness = 1.4,
		}),
		Deep = newEmitter(mouth, `Deep{name}`, BLOCK, {
			EmissionDirection = out,
			SpreadAngle = Vector2.new(64, 64),
			Lifetime = NumberRange.new(0.7, 1.1),
			Speed = NumberRange.new(12 * root, 26 * root),
			Drag = 4.5,
			Acceleration = Vector3.new(0, -18, 0),
			Size = numbers({ 0, 0.5, 0.3, 0.7, 1, 0 }, root),
			Color = colors(hue, deep),
			LightEmission = 0,
		}),
		-- Pulled in through the held breath.
		Gather = newEmitter(mouth, `Gather{name}`, BLOCK, {
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			EmissionDirection = out,
			SpreadAngle = Vector2.new(80, 80),
			Squash = numbers({ 0, -2.4, 1, -2.4 }),
			Lifetime = NumberRange.new(0.3, 0.34),
			Speed = NumberRange.new(-26, -20),
			Size = numbers({ 0, 0, 0.3, 0.4, 1, 0.15 }, root),
			Color = colors(hue, pale),
			LightEmission = 1,
			Brightness = 2,
		}),
		-- The spit: bars on the first frame, then cubes, then what floats after.
		Bars = newEmitter(mouth, `Bars{name}`, BLOCK, {
			Orientation = Enum.ParticleOrientation.VelocityParallel,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(85, 85),
			Squash = numbers({ 0, -3.8, 1, -3.8 }),
			Lifetime = NumberRange.new(0.06, 0.09),
			Speed = NumberRange.new(90 * root, 140 * root),
			Drag = 14,
			Size = numbers({ 0, 1.1, 1, 0.7 }, root),
			Color = colors(WHITE, pale, hue),
			LightEmission = 1,
			Brightness = 2,
		}),
		Fountain = newEmitter(mouth, `Fountain{name}`, BLOCK, {
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(34, 34),
			Lifetime = NumberRange.new(1, 1.6),
			Speed = NumberRange.new(22 * root, 40 * root),
			Drag = 2.4,
			Acceleration = Vector3.new(0, -30, 0),
			Size = numbers({ 0, 0.8, 0.6, 0.7, 1, 0 }, root),
			Color = colors(WHITE, pale, hue),
			LightEmission = 0.5,
			Brightness = 1.5,
		}),
		Motes = newEmitter(mouth, `Motes{name}`, BLOCK, {
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.new(50, 50),
			Lifetime = NumberRange.new(1, 1.8),
			Speed = NumberRange.new(2, 6),
			Drag = 0.6,
			Acceleration = Vector3.new(0, 2.5, 0),
			Size = numbers({ 0, 0, 0.15, 0.4, 0.8, 0.3, 1, 0 }),
			Color = colors(pale, hue),
			LightEmission = 0.45,
			Brightness = 1.5,
		}),
		Wave = newEmitter(feet, `Wave{name}`, FATFRAME, {
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.zero,
			Speed = NumberRange.new(0.01),
			Lifetime = NumberRange.new(0.45, 0.5),
			Size = numbers({ 0, 3, 0.25, 6.5, 1, 8 }, root),
			Transparency = numbers({ 0, 0.45, 0.5, 0.75, 1, 1 }),
			Color = colors(pale, hue, deep),
			LightEmission = 0.5,
			Brightness = 1.3,
		}),
		Wash = newEmitter(feet, `Wash{name}`, SOFT, {
			Orientation = Enum.ParticleOrientation.VelocityPerpendicular,
			EmissionDirection = Enum.NormalId.Top,
			SpreadAngle = Vector2.zero,
			Speed = NumberRange.new(0.01),
			Lifetime = NumberRange.new(0.6, 0.7),
			Size = numbers({ 0, 6, 0.3, 10, 1, 12 }, root),
			Transparency = numbers({ 0, 0.62, 1, 1 }),
			Color = colors(hue, deep),
			LightEmission = 0.8,
		}),
	}
end

-- ============================== Its body

local PARTS = {
	"Body",
	"Head",
	"Brow_L",
	"Brow_R",
	"Eye_L",
	"Eye_R",
	"Pupil_L",
	"Pupil_R",
	"Lid_L",
	"Lid_R",
	"Tongue_1",
	"Tongue_2",
	"Tongue_3",
	"Gem",
	"Tail",
	"Foot_FL",
	"Foot_FR",
	"Foot_BL",
	"Foot_BR",
}
-- What is alight on it, and turns to the colour of what is coming.
local LIT = { "Gem", "Eye_L", "Eye_R" }
local REST_LIGHT = Color3.fromRGB(70, 214, 250)
-- What rides on its head. Side: 1 its left, -1 its right.
local ON_HEAD = {
	{ Name = "Gem", Kind = "Gem", Side = 0 },
	{ Name = "Brow_L", Kind = "Brow", Side = 1 },
	{ Name = "Brow_R", Kind = "Brow", Side = -1 },
	{ Name = "Eye_L", Kind = "Eye", Side = 1 },
	{ Name = "Eye_R", Kind = "Eye", Side = -1 },
	{ Name = "Pupil_L", Kind = "Pupil", Side = 1 },
	{ Name = "Pupil_R", Kind = "Pupil", Side = -1 },
	{ Name = "Lid_L", Kind = "Lid", Side = 1 },
	{ Name = "Lid_R", Kind = "Lid", Side = -1 },
}
local FEET = { "Foot_FL", "Foot_FR", "Foot_BL", "Foot_BR" }

local function newSpring(tune: { number }, at: number)
	return { Hz = tune[1], Damp = tune[2], At = at, Speed = 0 }
end
local function stepSpring(spring, to: number, dt: number)
	local w = spring.Hz * 2 * math.pi
	for _ = 1, 4 do
		local h = dt / 4
		spring.Speed += ((to - spring.At) * w * w - 2 * spring.Damp * w * spring.Speed) * h
		spring.At += spring.Speed * h
	end
end

-- A part of its face, on its way to `to`: twice eased, so it sets off as softly as it arrives, at any frame's length.
local function easeFace(one: { Mid: number, At: number }, to: number, share: number): number
	one.Mid += (to - one.Mid) * share
	one.At += (one.Mid - one.At) * share
	return one.At
end

export type TBox = any

-- `model` (its parts named as PARTS, standing at rest at the origin) on `at`; `pivots` each part's own, in studs at
-- rest.
function boxShow.New(
	model: Model,
	pivots: { [string]: any },
	at: CFrame,
	gem: BasePart,
	folder: Instance,
	size: number?
): TBox
	local grown = size or 1
	boxShow.Grown = grown
	local parts, rests, sizes, turns = {}, {}, {}, {}
	for _, name in PARTS do
		local part = model:FindFirstChild(name, true) :: BasePart
		part.Anchored = true
		part.CanCollide = false
		parts[name] = part
		rests[name] = part.CFrame.Rotation + part.CFrame.Position * Tune.MODEL
		sizes[name] = part.Size * Tune.MODEL
		local turn = pivots[name]
		turns[name] = (if typeof(turn) == "Vector3" then turn else Vector3.new(table.unpack(turn))) * Tune.MODEL
	end
	model.Parent = folder

	local anchor = Instance.new("Part")
	anchor.Name = "Mouth"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.Transparency = 1
	anchor.Size = Vector3.one * 0.2
	anchor.Parent = folder
	local mouth = Instance.new("Attachment")
	mouth.Parent = anchor
	local ground = anchor:Clone()
	ground:ClearAllChildren()
	ground.Name = "Feet"
	ground.CFrame = at * CFrame.new(0, 0.08, 0)
	ground.Parent = folder
	local feet = Instance.new("Attachment")
	feet.Parent = ground

	local lights = {
		Common = buildLight("Common", mouth, feet, 0.8),
		Rare = buildLight("Rare", mouth, feet, 1.1),
		Epic = buildLight("Epic", mouth, feet, 1.45),
		Legendary = buildLight("Legendary", mouth, feet, 1.9),
		Mythic = buildLight("Mythic", mouth, feet, 2.7),
		Gem = buildLight("Gem", mouth, feet, 0.6),
		Snack = buildLight("Snack", mouth, feet, 1),
	}
	-- Food, not light.
	for _, name in { "Cough", "Deep" } do
		local crumbs = lights.Snack[name]
		crumbs.LightEmission, crumbs.Brightness = 0, 1
	end
	local dust = newEmitter(feet, "Dust", PUFF, {
		EmissionDirection = Enum.NormalId.Top,
		SpreadAngle = Vector2.new(88, 88),
		Lifetime = NumberRange.new(0.5, 0.8),
		Speed = NumberRange.new(14, 24),
		Drag = 6,
		Size = numbers({ 0, 0.8, 1, 2 }),
		Transparency = numbers({ 0, 0.65, 1, 1 }),
		Color = colors(Color3.fromRGB(150, 130, 190), Color3.fromRGB(86, 70, 124)),
	})
	-- The light down its throat, and what it lays on the floor and the room.
	local lamp = Instance.new("PointLight")
	lamp.Range = 20
	lamp.Brightness = 0
	lamp.Shadows = false
	lamp.Parent = anchor
	local throat = Instance.new("Part")
	throat.Name = "Throat"
	throat.Anchored = true
	throat.CanCollide = false
	throat.Material = Enum.Material.Neon
	throat.Size = Vector3.new(3.4, 0.2, 2.4)
	throat.Transparency = 1
	throat.Parent = folder

	-- The Gems, thrown from up by the counter; each lands in the mouth just before a bite.
	local random = Random.new(5)
	local gems = table.create(Tune.GEMS)
	for index = 1, Tune.GEMS do
		local copy = gem:Clone()
		copy.Anchored = true
		copy.Transparency = 1
		copy.Parent = folder
		gems[index] = {
			Part = copy,
			Size = copy.Size * random:NextNumber(0.75, 1.1) * grown,
			Early = random:NextNumber(0.02, 0.17),
			Side = random:NextNumber(-3.4, 3.4),
			Lift = random:NextNumber(0.4, 2.4),
			Start = Vector3.new(random:NextNumber(-1, 1), random:NextNumber(-0.4, 0.4), random:NextNumber(-0.6, 0.6)),
			End = Vector3.new(random:NextNumber(-1.2, 1.2), random:NextNumber(-0.3, 0.2), random:NextNumber(-0.4, 0.5)),
			Spin = random:NextUnitVector() * random:NextNumber(5, 11),
		}
	end

	local looks = {}
	for _, name in LIT do
		looks[name] = parts[name]:FindFirstChildOfClass("SurfaceAppearance")
	end

	return {
		Looks = looks,
		Light = REST_LIGHT,
		Wagged = 0,
		Model = model,
		Parts = parts,
		Rests = rests,
		Sizes = sizes,
		Turns = turns,
		At = at,
		Grown = grown,
		Ground = ground,
		Anchor = anchor,
		Lights = lights,
		Dust = dust,
		Lamp = lamp,
		Throat = throat,
		Gems = gems,
		Jaw = newSpring(Tune.JAW, Tune.REST),
		Squash = newSpring(Tune.SQUASH, 0),
		Roll = newSpring(Tune.ROLL, 0),
		LookX = newSpring(Tune.LOOK, 0),
		LookY = newSpring(Tune.LOOK, 0),
		Tongue = newSpring(Tune.TONGUE, 0),
		Lick = newSpring(Tune.TONGUE, 0),
		Full = newSpring(Tune.FULL, 0),
		Face = {
			Pupil = { Mid = 1, At = 1 },
			Lids = { Mid = 0.12, At = 0.12 },
			Brow = { Mid = 0, At = 0 },
			BrowUp = { Mid = 0, At = 0 },
		},
		-- One frame's, filled again each time (TNow, TPose), and the parts to move at its end.
		Now = {},
		Pose = {},
		Count = 0,
		Moved = {},
		MovedTo = {},
		Wrote = {},
		Set = {},
		-- How far a part's size may be from what it should be before it is written (studs).
		Slack = 0.002,
		-- How much of its lamp's light the room gets: less on a floor that shines.
		LampShare = 1,
		Done = {},
		Owed = 0,
		-- How dark its room is made for it (0 as it was, 1 all of it): a Mythic's.
		Dark = 0,
		-- Where the Gems come from, in the world.
		From = at.Position + Vector3.new(0, 9, -3),
	}
end

-- Fed `count` BOX SNACKS at its next opening in place of Gems (`source`: the snack's Model, its Meat and its Bone
-- apart); nil, Gems again.
function boxShow.Feed(box: TBox, source: Model?, count: number, folder: Instance)
	for _, one in if box.Snacks then box.Snacks.List else {} do
		one.Meat.Parent:Destroy()
	end
	box.Snacks = if source and count > 0 then boxSnack.New(source, folder, count, box.Grown) else nil
end

-- What tells one box from another: a pair of ears worn on its head, between the horns (the Animal Box's: the Cat Ears'
-- own meshes, one part a side, its joint where `joints` has it from the part's middle). They have a life of their own:
-- a spring each, so nothing on it moves alone.
local EARS = table.freeze({ At = Vector3.new(1.72, 6.62, 0.55), Grown = 2.25, Lean = 10, Spring = { 5.2, 0.32 } })
function boxShow.Wear(box: TBox, model: Model, joints: { [string]: any }, folder: Instance)
	box.Ears = {}
	for index, name in { "Ear_L", "Ear_R" } do
		local part = model:FindFirstChild(name, true) :: MeshPart
		for _, bone in part:GetDescendants() do
			if bone:IsA("Bone") then bone:Destroy() end
		end
		part.Anchored = true
		part.CanCollide = false
		part.Parent = folder
		box.Ears[index] = {
			Part = part,
			Side = if index == 1 then -1 else 1,
			Mid = Vector3.new(table.unpack(joints[name].Mid or joints[name].mid)) * EARS.Grown * Tune.MODEL,
			Size = part.Size * EARS.Grown * Tune.MODEL,
			Back = newSpring(EARS.Spring, 0),
			Out = newSpring(EARS.Spring, 0),
		}
	end
end

-- Whether the beat called `name` at `when` is due and not done yet.
local function due(box: TBox, name: string, now: number, when: number?): boolean
	if not when or now < when or box.Done[name] then return false end
	box.Done[name] = true
	return true
end

-- `object`'s `key`, written when it is another than the last written.
local function set(box: TBox, object: Instance, key: string, value: any)
	local held = box.Set[object]
	if not held then
		held = {}
		box.Set[object] = held
	end
	if held[key] == value then return end
	held[key] = value;
	(object :: any)[key] = value
end

local function emit(emitter: ParticleEmitter, count: number)
	emitter:Emit(math.round(count))
end

-- Beats: boxTimes'. Rarities: many at once, each one's, in the order they come (Rarity is the last's, the best).
export type TOpening = {
	Rarity: string,
	Rarities: { string }?,
	Beats: boxTimes.TBeats,
	IsOwned: boolean,
	DoneAt: number,
}

-- What it plays at rest: an opening whose every beat is still to come, as nothing past may be done (or heard) as it is
-- first stepped.
local NEVER = 1e6
boxShow.REST = table.freeze({
	Rarity = "Common",
	Rarities = {},
	Beats = {
		Bites = { NEVER },
		Gulp = NEVER,
		StartAt = NEVER,
		Hiccups = {},
		Tiers = {},
		Spits = {},
		SpitAt = NEVER,
		OutAt = NEVER,
	},
	IsOwned = false,
	DoneAt = NEVER,
} :: any) :: TOpening

-- Whether what a Legendary holds in is showing between its teeth.
local function slipped(t: number, beats: boxTimes.TBeats): boolean
	local from, to = beats.HoldAt :: number, beats.HushAt :: number
	local at = from + (to - from) * Tune.SLIP
	return t >= at and t < at + Tune.SLIP_SECONDS
end

-- What a frame is worked out from, read once (readNow). Tier and Rarity: the prize's as they are shown now, and SpitAt
-- when it is out: a Mythic is a Legendary, seen and heard, until the frame that would have come out. Later: its own
-- beats from then on. Punch and Shake: what the beats do to the lens and the camera.
type TNow = {
	T: number,
	Clock: number,
	Dt: number,
	Opening: TOpening,
	Beats: any,
	Tier: number,
	Rarity: string,
	SpitAt: number,
	IsOpen: boolean,
	IsAfter: boolean,
	Later: any,
	Punch: number,
	Shake: number,
}

-- What it wants to look like (wantPose): Jaw and Lick in degrees, Lift in studs, the rest shares of their whole.
type TPose = {
	Jaw: number,
	Squash: number,
	Lift: number,
	Roll: number,
	Flip: number,
	Tremble: number,
	Cheeks: number,
	Full: number,
	Tongue: number,
	Lick: number,
	LookX: number,
	LookY: number,
	Pupil: number,
	Lids: number,
	Brow: number,
	BrowUp: number,
	Blinked: number,
	IsPleased: boolean,
}

local function readNow(box: TBox, t: number, clock: number, dt: number, opening: TOpening): TNow
	local now, beats = box.Now, opening.Beats
	local mythic = beats.Mythic
	local isEarly = mythic ~= nil and t < mythic.PuffAt
	now.T, now.Clock, now.Dt = t, clock, dt
	now.Opening, now.Beats = opening, beats
	now.IsOpen = t >= 0 and t < opening.DoneAt
	now.IsAfter = t >= opening.DoneAt
	now.Rarity = if isEarly then "Legendary" else opening.Rarity
	now.Tier = if isEarly then 4 else table.find(boxTimes.CLIMB, opening.Rarity) :: number
	now.SpitAt = if isEarly then (mythic :: any).PuffAt else beats.SpitAt
	now.Later = if mythic and now.IsOpen and not isEarly then mythic else nil
	now.Punch, now.Shake = 0, 0
	return now
end

-- ============================== What it wants its pose to be
-- One a phase, each writing over `pose` what it wants other than at rest.

-- Many snacks: its mouth is thrown open once, and they drop in.
local function feastPose(pose: TPose, now: TNow, feast: any)
	local t, beats = now.T, now.Beats
	local eaten, count = 0, #feast.Ins
	for _, at in feast.Ins do
		if t >= at then
			eaten += 1
		end
	end
	local share = eaten / count
	pose.Lids, pose.Tongue = 0, 0
	if t < feast.ShutAt then
		-- Down first, then up at them, wider as it cannot believe its luck.
		local ready = beats.Gulp > 0.6 and t < 0.09
		pose.Jaw = if ready then 0 else Tune.GAPE + 8 * share
		pose.Squash = if ready then 0.22 else -0.05 + 0.1 * share
		pose.Tongue = if ready then 0 else 1.15
		pose.LookX, pose.LookY = 0.25 * math.sin(t * 9), 1
		pose.Pupil, pose.BrowUp, pose.Brow = 1.25 + 0.2 * share, 0.24 + 0.12 * share, 4
		pose.Full = Tune.STUFFED * share * math.min(1, 0.45 + count / 18)
		pose.Tremble = 0.4 * math.max(0, share - 0.5)
	elseif t < beats.Gulp then
		-- Shut on all of it. It does not fit.
		local held = progress(t, feast.ShutAt, beats.Gulp - feast.ShutAt)
		pose.Jaw = -3
		pose.Full = Tune.BULGE * math.min(1, 0.45 + count / 18)
		pose.Squash = -0.04 + 0.03 * math.sin(t * 39) * held + 0.24 * progress(t, beats.Gulp - 0.12, 0.1)
		pose.Tremble = 0.35 + 0.75 * held
		pose.LookX, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0, -0.2, 0.5, 0.34, 34
	elseif feast.BonesAt and t >= feast.BonesAt - 0.05 then
		-- And what it has no use for comes back.
		local since = t - feast.BonesAt
		pose.Jaw = if since < 0 then 0 elseif since < 0.17 then Tune.THROWN else 20
		pose.Squash = if since < 0 then 0.2 elseif since < 0.08 then -0.26 else 0
		pose.Tongue = if since < 0.03 then 0 else 0.95
		pose.Lids, pose.LookY = if since > 0 and since < 0.13 then 1 else 0, 0.3
	else
		-- Down in one: eyes shut, a stretch as it goes, and it lands.
		pose.Jaw, pose.Lids, pose.BrowUp = -3, 1, 0.1
		pose.Squash = 0.06
		pose.Full = Tune.SWALLOWED * math.min(1, 0.45 + count / 18)
		pose.LookY = -0.7
	end
end

-- The Gems: up at them, agape, a bite each.
local function fedPose(box: TBox, pose: TPose, now: TNow)
	local t, beats = now.T, now.Beats
	pose.LookX, pose.LookY, pose.Pupil, pose.Brow, pose.BrowUp, pose.Lids = 0, 1, 1.2, 4, 0.2, 0
	pose.Jaw = Tune.AGAPE * math.min(1, t / 0.1)
	pose.Tongue = 1
	for _, bite in beats.Bites do
		if t >= bite - 0.03 and t < bite + 0.075 then pose.Jaw = -2 end
	end
	if box.Snacks and boxSnack.IsHeld(box.Snacks.Count, beats) and t >= beats.Bites[1] - 0.03 then
		-- Something across its teeth: chewed, never let go, less in the way as it goes.
		pose.Tongue, pose.LookY, pose.Pupil, pose.Brow = 0, -0.35, 0.9, 10
		pose.Jaw = 27
		for index, bite in beats.Bites do
			if t >= bite - 0.03 and t < bite + 0.11 then pose.Jaw = math.max(3, 17 - 5 * index) end
		end
		pose.Lids = 0.3
	end
	if t > beats.Bites[#beats.Bites] - 0.03 then
		pose.Jaw, pose.Tongue = -2, 0
	end
end

-- The gulp: eyes shut, pleased; then something is wrong in there.
local function gulpPose(box: TBox, pose: TPose, now: TNow)
	local t, beats = now.T, now.Beats
	local since = t - beats.Gulp
	pose.Jaw, pose.Tongue = -2, 0
	pose.Lids = if since < 0.24 then 1 else 0
	pose.LookY, pose.Pupil = -0.7, 0.85
	pose.BrowUp = 0.12
	-- Ptoo.
	local boneAt = if box.Snacks
			and #beats.Bites >= 5
			and not beats.Feast
		then boxSnack.OutAt(1, box.Snacks.Count, beats)
		else nil
	if boneAt and t >= boneAt - 0.03 and t < boneAt + 0.13 then
		pose.Jaw, pose.Lids, pose.LookY = 30, 0.6, 0
	end
end

-- The Mythic, until it is out: nothing came, it seems; then it can not be held.
local function burstPose(pose: TPose, now: TNow, later: any)
	local t = now.T
	if t < later.TurnAt then
		-- Nothing came but a puff. It is over, then: a breath let go, a lick, a look round.
		local since = t - later.PuffAt
		pose.Jaw, pose.Tongue, pose.Lids = 15, 0.95, if since < 0.1 then 0 else 0.42
		pose.Squash = -0.03 + 0.07 * smooth(math.min(1, since / 0.4))
		pose.Lick = 0.8 * math.sin(since * 9) * math.clamp(since / 0.15, 0, 1)
		pose.LookX, pose.LookY = 0.7 * math.sin(since * 5), 0.1
		pose.BrowUp, pose.Brow = 0.16, 14
	elseif t < later.HoldAt then
		-- The stone on its own brow has gone red. It looks up at it.
		local since = t - later.TurnAt
		pose.Jaw, pose.Tongue, pose.Lids = -1, 0, 0
		pose.LookX, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0, 1, 0.5, 0.32, 30
		pose.Tremble = 0.15 + 0.6 * progress(t, later.TurnAt, later.HicAt - later.TurnAt)
		pose.Squash = 0.05 * math.sin(t * 40) * math.min(1, since * 2)
		if t >= later.HicAt - 0.2 and t < later.HicAt then
			pose.Squash += 0.36
		end
		local up = progress(t, later.HicAt, 0.32)
		if t >= later.HicAt and up < 1 then
			pose.Lift += (Tune.JUMP + Tune.JUMP_STEP * 5) * 4 * up * (1 - up)
			pose.Tremble, pose.Squash = 0, -0.12
		end
		if t >= later.HicAt and t < later.HicAt + 0.12 then pose.Jaw = 52 end
	elseif t < later.HushAt then
		-- What it can not hold: it swells a step with each thump inside it, comes off the floor, and looks at
		-- whoever fed it this.
		local held = progress(t, later.HoldAt, later.HushAt - later.HoldAt)
		local swollen, thump = 0.34 * smooth(math.min(1, held * 3)), 0
		for _, at in later.Thumps do
			if t >= at then
				swollen += 0.165
			end
			thump = math.max(thump, struck(t, at, 0.24))
		end
		pose.Cheeks = Tune.SWELL * swollen * (1 + 0.16 * thump)
		pose.Squash = -0.05 * swollen - 0.1 * thump + 0.03 * math.sin(t * 37) * held
		pose.Tremble = 0.5 + 1.1 * held
		pose.Lift += Tune.FLOAT * smooth(held) * (1 + 0.12 * math.sin(t * 9)) + 0.12 * thump
		pose.Roll = 5 * math.sin(t * 7.3) * held
		pose.Jaw = 2 + 4 * held * math.abs(math.sin(t * 43)) + 13 * thump
		pose.Tongue = 0
		pose.LookX, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0, 0.15, 0.62 - 0.22 * held, 0.34, 36
	else
		-- Not a sound. Down on the floor, small, its eyes on you.
		pose.Tongue = 0
		pose.Squash, pose.Jaw, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0.34, -4, 0.15, 0.34, 0.2, 30
	end
end

-- What is in its belly on the way up: several spat out, the hiccups, the big one held in.
local function bellyPose(box: TBox, pose: TPose, now: TNow)
	local t, beats, spitAt, tier = now.T, now.Beats, now.SpitAt, now.Tier
	local spits = beats.Spits
	pose.Tongue, pose.Jaw, pose.Lids = 0, 0, 0
	local reached = 0
	local glanceX, glanceY = 0, 0
	-- Many at once: it cannot stop, its mouth thrown open again and again.
	for index, at in spits do
		if t < at - 0.05 then
			if t > at - Tune.WIND_UP and at - (spits[index - 1] or 0) > 0.2 then
				pose.Jaw, pose.Squash = 1, 0.14
			end
			break
		end
		reached = 1
		pose.Jaw = if t < at + 0.085 then 46 else 16
		if t < at + 0.05 then pose.Squash = -0.1 end
		pose.LookY, pose.Tongue = 0.9, 0.8
	end
	-- The last of the others out, it thinks it is done: then its belly answers.
	local lastAt = spits[#spits]
	if lastAt and beats.Hiccups[1] and t > lastAt + 0.14 and t < beats.Hiccups[1] - Tune.CROUCH then
		local rumble = progress(t, lastAt + 0.14, beats.Hiccups[1] - lastAt - 0.14 - Tune.CROUCH)
		if due(box, "Rumble", t, lastAt + 0.14) then boxShow.Cue(box, "Rumble", 0) end
		pose.Jaw, pose.Tongue, pose.Tremble = 0, 0, 0.2 + 0.5 * rumble
		pose.Squash = 0.06 * math.sin(t * 34) * rumble
		glanceX, glanceY = 0.6 * math.sin((t - lastAt) * 11), -0.9
	end
	for step, at in beats.Hiccups do
		local index = beats.Tiers[step]
		if t >= at then
			reached = index
			pose.Tongue, pose.Jaw, pose.Squash = 0, 0, 0
		end
		local up = progress(t, at, Tune.AIR)
		if t >= at and up < 1 then
			pose.Lift += (Tune.JUMP + Tune.JUMP_STEP * (index - 1)) * 4 * up * (1 - up)
		end
		if t >= at - Tune.CROUCH and t < at then
			pose.Squash += 0.16 + 0.03 * index
		end
		if t >= at and t < at + 0.1 then
			pose.Jaw += Tune.KNOCK + Tune.KNOCK_STEP * index
		end
		-- Down again, there is more where that came from: its belly rumbles, harder until the next, its eyes going
		-- round.
		local restAt, nextAt = at + Tune.AIR + 0.06, (beats.Hiccups[step + 1] or spitAt) - Tune.CROUCH
		if t >= restAt and t < nextAt and not (beats.HoldAt and t >= beats.HoldAt) then
			if due(box, `Rumble{index}`, t, restAt) then boxShow.Cue(box, "Rumble", index) end
			local rumble = progress(t, restAt, nextAt - restAt)
			pose.Tremble = 0.25 + 0.35 * rumble
			pose.Squash += 0.05 * math.sin(t * 34) * rumble
			glanceX, glanceY = 0.9 * math.sin((t - restAt) * 11), -0.7 * rumble
		end
	end
	-- More awake with each: wider eyes, smaller pupils, brows higher.
	pose.Pupil = 1 - 0.13 * reached
	pose.BrowUp = 0.1 + 0.06 * reached
	pose.Brow = 7 * reached
	if #spits == 0 or glanceY < 0 then pose.LookY = 0.1 + glanceY end
	pose.LookX = glanceX
	if beats.HoldAt and t >= beats.HoldAt then
		local held = progress(t, beats.HoldAt, (beats.HushAt :: number) - beats.HoldAt)
		if t < (beats.HushAt :: number) then
			-- Cheeks full, it looks at its own mouth and shakes.
			pose.Cheeks = Tune.CHEEKS * smooth(math.min(1, held * 1.4)) * (if tier == 4 then 1.2 else 1)
			pose.Tremble = held
			pose.LookX, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0, -1, 0.62, 0.1, 36
			pose.Jaw = 1.5 + 2 * held * math.abs(math.sin(t * 46))
			pose.Squash = -0.04 + 0.05 * math.sin(t * 31) * held
			if tier == 4 and slipped(t, beats) then
				pose.Jaw, pose.BrowUp, pose.Pupil = 30, 0.3, 1.2
			end
		else
			-- Swallowed back: still, small, the light out. The one beat that goes backwards.
			pose.Squash, pose.Jaw, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow = 0.24, -3, 0.2, 1.25, 0.3, 26
		end
	elseif t > spitAt - 0.13 then
		pose.Squash = 0.2
	end
end

-- Spat: the head thrown back, the tongue out after it, then a look at what it was.
local function spatPose(pose: TPose, now: TNow)
	local t, spitAt = now.T, now.SpitAt
	local since = t - spitAt
	pose.Jaw = if since < 0.5 then Tune.THROWN else 24
	pose.Tongue = if since < 0.9 then 1.35 else 0.9
	pose.LookX, pose.LookY, pose.Pupil, pose.BrowUp, pose.Brow, pose.Lids =
		0, 1, 1.15, 0.26, 24, if since < 0.14 then 1 else 0
	if now.Opening.IsOwned and since > 1 then
		pose.Lids, pose.Brow, pose.BrowUp, pose.LookX, pose.LookY = 0.45, 0, 0, 0.8, 0.2
	end
	if since < 0.06 then pose.Squash = -0.28 end
	if now.Later then
		-- It is thrown: over backward once, down hard, and it does not know where it is.
		local k = progress(t, spitAt, Tune.THROW_LONG)
		pose.Jaw = if since < 0.95 then 88 else 30
		pose.Tongue = if since < 1.9 then 1.4 else 0.95
		if k < 1 then
			pose.Lift += Tune.THROW_HIGH * 4 * k * (1 - k)
			pose.Flip = 360 * smooth(k)
		elseif since < 2.6 then
			local dizzy = 1 - progress(t, spitAt + Tune.THROW_LONG, 2)
			pose.LookX, pose.LookY = math.sin(since * 13) * dizzy, 0.4 + math.cos(since * 13) * dizzy
			pose.Roll = 7 * math.sin(since * 6.5) * dizzy
			pose.Lids, pose.Brow, pose.BrowUp = 0.3 * dizzy, 18, 0.2
		end
	end
end

-- Pleased with itself.
local function pleasedPose(box: TBox, pose: TPose, now: TNow)
	local t, doneAt = now.T, now.Opening.DoneAt
	local since = t - doneAt
	if since < 1.4 then
		if due(box, "Lick", t, doneAt) then boxShow.Cue(box, "Lick") end
		pose.Lick = 0.95 * math.sin(since * 7) * (1 - since / 1.4)
		pose.Tongue = 1
	end
	-- The look outlasts the lick, and goes behind a slow blink.
	if since < Tune.PLEASED then
		pose.IsPleased = true
		pose.Lids, pose.BrowUp, pose.Brow = 0.4, 0.14, 16
	end
	pose.Blinked = math.max(pose.Blinked, math.sin(math.pi * progress(since, Tune.PLEASED - 0.1, 0.34)))
end

-- What it wants to look like now: at rest it breathes, looks about, blinks and licks its lips.
local function wantPose(box: TBox, now: TNow): TPose
	local pose, clock = box.Pose, now.Clock
	local isOpen = now.IsOpen
	local blink = clock % 2.9
	pose.Blinked = if blink < 0.16 then math.sin(blink / 0.16 * math.pi) else 0
	pose.Jaw = Tune.REST + 2.2 * math.sin(clock * 2.1)
	pose.Squash = 0.03 * math.sin(clock * 2.1)
	pose.Tongue = 0.86
	pose.Lick = if isOpen or now.IsAfter then 0 else math.sin(clock * 1.3) * 0.28
	pose.LookX, pose.LookY = 0.5 * math.sin(clock * 0.7), 0.1
	pose.Pupil, pose.Brow, pose.BrowUp = 1, 0, 0
	pose.Lids = if isOpen then math.max(0.12, pose.Blinked) else 0.12
	pose.Lift, pose.Roll, pose.Flip = 0, 0, 0
	pose.Tremble, pose.Cheeks, pose.Full = 0, 0, 0
	pose.IsPleased = false
	if now.IsAfter then pleasedPose(box, pose, now) end
	if not isOpen then return pose end

	local t, beats, later = now.T, now.Beats, now.Later
	local feast = beats.Feast
	local isFed = t < beats.StartAt - Tune.CROUCH
	if feast and isFed and t < (feast.BonesAt or beats.Gulp) + 0.3 then
		feastPose(pose, now, feast)
	elseif t < beats.Gulp then
		fedPose(box, pose, now)
	elseif isFed then
		gulpPose(box, pose, now)
	elseif later and t < now.SpitAt then
		burstPose(pose, now, later)
	elseif t < now.SpitAt then
		bellyPose(box, pose, now)
	else
		spatPose(pose, now)
	end

	return pose
end

-- ============================== The beats that kick it
-- Its springs struck, what it throws and what is heard, each once; and what they do to the lens and the camera (TNow's
-- Punch and Shake).

-- How many whole ones `amount` more makes of what is thrown a few a second, the rest kept for the next frame.
local function dripped(box: TBox, amount: number): number
	box.Owed += amount
	local whole = math.floor(box.Owed)
	box.Owed -= whole
	return whole
end

local function kickFeast(box: TBox, now: TNow, feast: any)
	local t, beats = now.T, now.Beats
	local count = #feast.Ins
	for index, at in feast.Ins do
		-- Every other one is heard on its way: more would be one long wind.
		if index % 2 == 1 and due(box, `Tosses{index}`, t, math.max(0, at - 0.4)) then
			boxShow.Cue(box, "Tosses", (index + 1) // 2)
		end
		if not due(box, `In{index}`, t, at) then continue end
		-- In: it drops the whole of it, nods the mouth and is one more in the belly.
		local weight = 1 + 0.5 * index / count
		box.Squash.Speed += 2.6 * weight
		box.Jaw.Speed -= Tune.NOD
		box.Full.Speed += 1.1 * weight
		box.Roll.Speed += (if index % 2 == 0 then -46 else 46) * weight
		boxShow.Cue(box, "Down", index)
		emit(box.Lights.Snack.Cough, 2 + 2 * index / count)
		emit(box.Lights.Snack.Deep, 2)
	end
	if beats.Gulp - feast.ShutAt > 0.1 and due(box, "Shut", t, feast.ShutAt) then
		box.Squash.Speed += 6
		box.Full.Speed += 3
		boxShow.Cue(box, "Shut")
		emit(box.Lights.Snack.Cough, 5)
		emit(box.Lights.Snack.Deep, 6)
		emit(box.Dust, 6)
	end
	if due(box, "Burst", t, feast.BonesAt) then
		box.Squash.Speed -= 8
		box.Jaw.Speed += 900
		box.Full.Speed -= 5
		boxShow.Cue(box, "Burst")
		emit(box.Lights.Snack.Cough, 16)
		emit(box.Lights.Snack.Deep, 12)
		emit(box.Lights.Snack.Wave, 1)
		emit(box.Dust, 10)
	end
	for index, at in feast.Ins do
		now.Punch += (0.35 + 0.45 * index / #feast.Ins) * struck(t, at, 0.2)
	end
	now.Punch += 2 * smooth(progress(t, feast.ShutAt, beats.Gulp - feast.ShutAt)) * (1 - smooth(
		progress(t, beats.Gulp, 0.2)
	))
	now.Shake += 0.05 * struck(t, feast.ShutAt, 0.2) + 0.14 * struck(t, beats.Gulp, 0.35)
	if feast.BonesAt then
		now.Punch -= 3.4 * struck(t, feast.BonesAt, 0.4)
		now.Shake += 0.12 * struck(t, feast.BonesAt, 0.3)
	end
end

-- Fed, until the gulp and the bone after it.
local function kickFed(box: TBox, now: TNow)
	local t, beats, isOpen = now.T, now.Beats, now.IsOpen
	local feast = beats.Feast
	-- What it is fed is heard as what it is: one snack caught, chewed and its bone sucked in; many crunched whole; or
	-- Gems.
	local isOneSnack = box.Snacks ~= nil and boxSnack.IsHeld(box.Snacks.Count, beats)
	if isOpen and due(box, "Feed", t, 0) and beats.Gulp > 0 and (isOneSnack or not box.Snacks) then
		boxShow.Cue(box, if isOneSnack then "Toss" else "Feed")
	end
	if feast then kickFeast(box, now, feast) end
	if isOneSnack and due(box, "Slurp", t, beats.Bites[#beats.Bites] - boxSnack.Tune.SUCK) then
		boxShow.Cue(box, "Slurp")
	end
	for index, bite in if feast then {} else beats.Bites do
		if due(box, `Bite{index}`, t, bite) then
			box.Squash.Speed += 3.4
			if not box.Snacks then
				boxShow.Cue(box, "Bite", index)
			elseif not isOneSnack then
				boxShow.Cue(box, "Down", index)
			elseif index == 1 then
				boxShow.Cue(box, "Catch")
			elseif index < #beats.Bites then
				boxShow.Cue(box, "Chew", index - 1)
			end
			box.Roll.Speed += if index % 2 == 0 then 90 else -90
			if box.Snacks then
				-- Crumbs, not light.
				emit(box.Lights.Snack.Deep, if index == 1 then 7 else 15)
				emit(box.Lights.Snack.Cough, 5)
			else
				emit(box.Lights.Gem.Cough, 9)
				emit(box.Lights.Gem.Leak, 5)
			end
		end
	end
	if due(box, "Gulp", t, beats.Gulp) then
		-- Rushed (the skip pass, SKIP), what comes out covers it.
		if beats.StartAt - beats.Gulp > 0.2 then
			boxShow.Cue(box, if isOneSnack then "GulpSnack" elseif feast then "GulpAll" else "Gulp")
		end
		box.Squash.Speed += if feast then 10 else 7
		emit(box.Dust, if feast then 16 else 8)
		if feast then emit(box.Lights.Snack.Wave, 1) end
	end
	if
		box.Snacks
		and #beats.Bites >= 5
		and not feast
		and isOpen
		and due(box, "Bone", t, boxSnack.OutAt(1, box.Snacks.Count, beats))
	then
		-- Ptoo: the bone.
		box.Jaw.Speed += 620
		box.Squash.Speed -= 5
		if isOneSnack then boxShow.Cue(box, "Ptoo") end
		emit(box.Lights.Snack.Deep, 4)
	end
end

-- Several spat out, the hiccups, the big one held in and swallowed.
local function kickBelly(box: TBox, now: TNow)
	local t, beats, spitAt, tier, rarity = now.T, now.Beats, now.SpitAt, now.Tier, now.Rarity
	local spits, rarities = beats.Spits, now.Opening.Rarities
	for index, at in spits do
		if not due(box, `Spit{index}`, t, at) then continue end
		local light = box.Lights[(rarities :: { string })[index]]
		box.Squash.Speed -= 6
		box.Jaw.Speed += 700
		box.Roll.Speed += if index % 2 == 0 then -70 else 70
		-- With the skip pass they come within a third of a second: one light for all of them.
		local isRush = index > 1 and at - spits[index - 1] < 0.06
		local isFirst = not isRush and (spits[index + 1] or math.huge) - at < 0.06
		if isFirst then
			boxShow.Cue(box, "Rush", (rarities :: { string })[index])
		elseif not isRush then
			boxShow.Cue(box, "Pop", (rarities :: { string })[index])
		end
		if not isRush then emit(light.Flash, 1) end
		emit(light.Bars, if isRush then 2 else 4)
		emit(light.Cough, 7)
		emit(light.Deep, 2)
		if index % 3 == 1 then
			emit(light.Wave, 1)
			emit(box.Dust, 4)
		end
	end
	for _, at in spits do
		now.Punch -= 0.9 * struck(t, at, 0.16)
		now.Shake += 0.04 * struck(t, at, 0.12)
	end
	for step, at in beats.Hiccups do
		local index = beats.Tiers[step]
		local light = box.Lights[boxTimes.CLIMB[index]]
		if due(box, `Hic{index}`, t, at) then
			box.Squash.Speed -= 4 + 1.4 * index
			box.Roll.Speed += (if index % 2 == 0 then -1 else 1) * (50 + 40 * index)
			boxShow.Cue(box, "Hic", boxTimes.CLIMB[index])
			emit(light.Leak, 6 + 4 * index)
			emit(light.Flash, 1)
			emit(light.Cough, 6 + 5 * index)
			emit(light.Deep, 2 + 2 * index)
		end
		if due(box, `Land{index}`, t, at + Tune.AIR) then
			box.Squash.Speed += 3.5 + 1.7 * index
			boxShow.Cue(box, "Land", index)
			emit(light.Wave, 1)
			emit(light.Wash, 1)
			emit(box.Dust, 5 + 3 * index)
		end
		now.Shake += (0.05 + 0.05 * index) * struck(t, at + Tune.AIR, 0.2)
		now.Punch -= (0.5 + 0.5 * index) * struck(t, at, 0.3)
	end
	local top = box.Lights[rarity]
	if due(box, "Hold", t, beats.HoldAt) then boxShow.Cue(box, "Hold", rarity) end
	if due(box, "Hush", t, beats.HushAt) then boxShow.Cue(box, "Swallow") end
	if beats.HoldAt and t >= beats.HoldAt and t < (beats.HushAt :: number) then
		local held = progress(t, beats.HoldAt, (beats.HushAt :: number) - beats.HoldAt)
		local whole = dripped(box, now.Dt * (30 + 90 * held))
		-- The last of them land as it swallows.
		if whole > 0 and t < (beats.HushAt :: number) - 0.12 then emit(top.Gather, whole) end
		if math.random() < now.Dt * 22 * held then emit(top.Leak, 2) end
		if tier == 4 and slipped(t, beats) and due(box, "Slip", t, t) then
			box.Squash.Speed -= 6
			boxShow.Cue(box, "Slip")
			emit(top.Flash, 1)
			emit(top.Cough, 14)
			emit(top.Bars, 4)
		end
		if tier == 4 and slipped(t, beats) then
			now.Shake += 0.06
		end
		-- The view leans in on it.
		now.Punch += 5 * smooth(held)
		now.Shake += 0.05 * held
	elseif beats.HushAt and t >= beats.HushAt and t < spitAt and not now.Later then
		now.Punch += 5
	end
end

-- The Mythic's own, from the puff to the silence.
local function kickBurst(box: TBox, now: TNow, later: any)
	local t, spitAt = now.T, now.SpitAt
	local top = box.Lights[now.Rarity]
	-- The view that had leant in lets go with it, and comes back closer.
	now.Punch += 5 * (1 - smooth(progress(t, later.PuffAt, 0.35)))
	if due(box, "Puff", t, later.PuffAt) then
		boxShow.Cue(box, "Puff")
		box.Squash.Speed -= 2.5
		emit(box.Lights.Common.Cough, 5)
		emit(box.Dust, 3)
	end
	if due(box, "Turn", t, later.TurnAt) then
		boxShow.Cue(box, "Turn")
		box.Squash.Speed += 2
		emit(top.Flash, 1)
	end
	if due(box, "HicMythic", t, later.HicAt) then
		boxShow.Cue(box, "Hic", "Mythic")
		box.Squash.Speed -= 13
		box.Roll.Speed += 230
		emit(top.Leak, 26)
		emit(top.Flash, 1)
		emit(top.Cough, 30)
		emit(top.Deep, 12)
	end
	if due(box, "LandMythic", t, later.HicAt + 0.32) then
		boxShow.Cue(box, "Land", 5)
		box.Squash.Speed += 13
		emit(top.Wave, 1)
		emit(top.Wash, 1)
		emit(box.Dust, 22)
		boxShow.Cue(box, "Hold", "Mythic")
	end
	now.Punch -= 4 * struck(t, later.HicAt, 0.35)
	now.Shake += 0.34 * struck(t, later.HicAt + 0.32, 0.3)
	for index, at in later.Thumps do
		if due(box, `Thump{index}`, t, at) then
			boxShow.Cue(box, "Thump", index)
			-- (Out to its sides: its face is what there is to see.)
			emit(top.Leak, 4 + 2 * index)
			emit(top.Bars, 1 + index)
			emit(top.Cough, 5 * index)
			emit(top.Wave, 1)
		end
		now.Punch -= (1.2 + 0.5 * index) * struck(t, at, 0.2)
		now.Shake += (0.06 + 0.05 * index) * struck(t, at, 0.18)
	end
	if t >= later.HoldAt and t < later.HushAt then
		local held = progress(t, later.HoldAt, later.HushAt - later.HoldAt)
		local whole = dripped(box, now.Dt * (26 + 60 * held))
		if whole > 0 and t < later.HushAt - 0.14 then emit(top.Gather, whole) end
		if math.random() < now.Dt * (8 + 16 * held) then emit(top.Leak, 1) end
		-- (It swells and floats toward the lens by itself: the view backs off, or its brow is cut.)
		now.Punch -= 2.5 * smooth(held)
		now.Shake += 0.03 + 0.1 * held
	elseif t >= later.HushAt and t < spitAt then
		now.Punch += 8
	end
	if due(box, "HushMythic", t, later.HushAt) then
		boxShow.Cue(box, "Hush")
		box.Squash.Speed += 9
	end
end

-- Out it comes.
local function kickSpit(box: TBox, now: TNow)
	local t, spitAt, tier, later = now.T, now.SpitAt, now.Tier, now.Later
	local spits = now.Beats.Spits
	local top = box.Lights[now.Rarity]
	if due(box, "Spit", t, spitAt) then
		box.Squash.Speed -= 9 + 2 * tier
		-- With the skip pass the best is one of the rush.
		if not (#spits > 0 and spitAt - spits[#spits] < 0.06) then boxShow.Cue(box, "Spit", now.Opening.Rarity) end
		if later then
			emit(top.Bars, 26)
			emit(top.Fountain, 60)
			emit(top.Flash, 2)
		end
		box.Jaw.Speed += 1400
		emit(top.Bars, 5 + 3 * tier)
		emit(top.Flash, 1)
		emit(top.Fountain, 10 + 14 * tier)
		emit(top.Cough, 10 + 6 * tier)
		emit(top.Deep, 6 + 4 * tier)
		emit(top.Wave, 1)
		emit(top.Wash, 1)
		emit(box.Dust, 10 + 3 * tier)
	end
	if t >= spitAt and t < spitAt + 1.6 and math.random() < now.Dt * 9 * tier then emit(top.Motes, 1) end
	if later and t >= spitAt then
		-- A burst that goes on: it is still coming as the box goes over.
		if t < spitAt + 1.1 then
			local whole = dripped(box, now.Dt * 80 * (1 - progress(t, spitAt, 1.1)))
			if whole > 0 then emit(top.Fountain, whole) end
		end
		for index = 1, 2 do
			if due(box, `Ring{index}`, t, spitAt + 0.13 * index) then emit(top.Wave, 1) end
		end
		if due(box, "Thrown", t, spitAt + Tune.THROW_LONG) then
			boxShow.Cue(box, "Thrown")
			box.Squash.Speed += 15
			box.Roll.Speed -= 160
			emit(box.Dust, 26)
			emit(top.Wave, 1)
			emit(top.Cough, 16)
		end
		now.Punch -= 5 * struck(t, spitAt, 0.8)
		now.Shake += 0.32 * struck(t, spitAt, 0.7) + 0.3 * struck(t, spitAt + Tune.THROW_LONG, 0.3)
	end
	now.Punch -= (3 + 2 * tier) * struck(t, spitAt, 0.45)
	now.Shake += (0.12 + 0.08 * tier) * struck(t, spitAt, 0.4)
end

-- ============================== What it looks like

-- Its springs on their way to `pose`; its face, eased, and its cheeks are left in `pose` as they are now.
local function settle(box: TBox, pose: TPose, now: TNow)
	local dt = now.Dt
	stepSpring(box.Jaw, pose.Jaw, dt)
	stepSpring(box.Squash, pose.Squash, dt)
	stepSpring(box.Roll, pose.Roll, dt)
	stepSpring(box.LookX, pose.LookX, dt)
	stepSpring(box.LookY, pose.LookY, dt)
	stepSpring(box.Tongue, pose.Tongue, dt)
	stepSpring(box.Lick, pose.Lick, dt)
	stepSpring(box.Full, pose.Full, dt)
	-- What is in its belly swells it too.
	pose.Cheeks += math.max(-0.08, box.Full.At)
	-- At once while it opens, easy when it is pleased, slow back to its everyday scowl.
	local rate = if now.IsOpen then Tune.FACE_OPEN elseif pose.IsPleased then Tune.FACE_PLEASED else Tune.FACE_REST
	local share = 1 - math.exp(-dt * rate)
	local face = box.Face
	pose.Pupil = easeFace(face.Pupil, pose.Pupil, share)
	pose.Lids = easeFace(face.Lids, pose.Lids, share)
	pose.Brow = easeFace(face.Brow, pose.Brow, share)
	pose.BrowUp = easeFace(face.BrowUp, pose.BrowUp, share)
	if not now.IsOpen then pose.Lids = math.max(pose.Lids, pose.Blinked) end
end

-- The stone on its brow and its eyes take the colour of what is coming, step by step: the tell to watch. The swallow
-- puts them out.
local function colour(box: TBox, now: TNow)
	local t, beats, spitAt, later = now.T, now.Beats, now.SpitAt, now.Later
	local spits, rarities, rarity = beats.Spits, now.Opening.Rarities, now.Rarity
	local light, pulse = REST_LIGHT, 0
	if now.IsOpen then
		for index, at in spits do
			if t >= at then
				light, pulse = RAMPS[(rarities :: { string })[index]][2], struck(t, at, 0.2)
			end
		end
		for step, at in beats.Hiccups do
			if t >= at then
				light, pulse = RAMPS[boxTimes.CLIMB[beats.Tiers[step]]][2], struck(t, at, 0.35)
			end
		end
		if beats.HushAt and t >= beats.HushAt and t < spitAt then light = Color3.fromRGB(64, 60, 84) end
		if later and t < spitAt then
			light, pulse = REST_LIGHT, 0
			if t >= later.TurnAt then
				light, pulse = RAMPS.Mythic[2], struck(t, later.TurnAt, 0.5)
				pulse = math.max(pulse, struck(t, later.HicAt, 0.4))
				for _, at in later.Thumps do
					pulse = math.max(pulse, struck(t, at, 0.24))
				end
			end
			if t >= later.HushAt then
				light, pulse = Color3.fromRGB(30, 22, 34), 0
			end
		end
		if t >= spitAt then
			light, pulse = RAMPS[rarity][2], struck(t, spitAt, 0.6)
		end
	end
	box.Pulse = pulse
	light = light:Lerp(WHITE, 0.55 * pulse)
	-- (Snapped once it is there: closing in on it for ever, it would be written every frame.)
	local isLit = math.abs(box.Light.R - light.R) + math.abs(box.Light.G - light.G) + math.abs(box.Light.B - light.B)
		< 0.004
	box.Light = if isLit then light else box.Light:Lerp(light, math.min(1, now.Dt * (if now.IsOpen then 26 else 5)))
	local eyes = box.Light:Lerp(REST_LIGHT, if t >= spitAt or not now.IsOpen then 0 else 0.15)
	for name, look in box.Looks do
		set(box, look, "Color", if name == "Gem" then box.Light else eyes)
	end
end

-- `frame`, laid out at the model's own size, as big as this one is built.
local function sized(box: TBox, frame: CFrame): CFrame
	local origin = box.At.Position
	return frame.Rotation + origin + (frame.Position - origin) * box.Grown
end

-- Every part is moved at once at the frame's end (move). A size is a new mesh to the engine: written only when it can
-- be seen to change.
local function put(box: TBox, part: BasePart, frame: CFrame, size: Vector3?)
	box.Count += 1
	box.Moved[box.Count] = part
	box.MovedTo[box.Count] = frame
	if not size then return end
	local last = box.Wrote[part]
	if last and math.abs(last.X - size.X) + math.abs(last.Y - size.Y) + math.abs(last.Z - size.Z) <= box.Slack then
		return
	end
	box.Wrote[part] = size
	part.Size = size
end

local function move(box: TBox)
	-- (What was laid last frame and not now is not moved again.)
	for index = #box.Moved, box.Count + 1, -1 do
		box.Moved[index] = nil
		box.MovedTo[index] = nil
	end
	box.Count = 0
	Workspace:BulkMoveTo(box.Moved, box.MovedTo, Enum.BulkMoveMode.FireCFrameChanged)
end

local function lay(box: TBox, name: string, frame: CFrame, size: Vector3)
	put(box, box.Parts[name], sized(box, frame), size * box.Grown)
end

-- What is on its head: `head` its frame, turned about the hinge.
local function layFace(box: TBox, pose: TPose, head: CFrame, scale: Vector3)
	local rests, sizes, turns = box.Rests, box.Sizes, box.Turns
	local gaze = CFrame.Angles(math.rad(Tune.LOOK_UP * box.LookY.At), math.rad(-Tune.LOOK_ROUND * box.LookX.At), 0)
	local shut = CFrame.Angles(math.rad(-Tune.LID * math.clamp(pose.Lids, 0, 1)), 0, 0)
	for _, piece in ON_HEAD do
		local name, kind = piece.Name, piece.Kind
		local at, size = (rests[name].Position - turns.Head) * scale, sizes[name] * scale
		if kind == "Brow" then
			-- Never so high or so turned that they hide the stone between them.
			at += UP * math.min(pose.BrowUp * 0.6, 0.12)
			local turn = CFrame.Angles(0, 0, math.rad(math.min(pose.Brow * 0.4, 9) * piece.Side))
			lay(box, name, head * CFrame.new(at) * turn * rests[name].Rotation, size)
			continue
		elseif kind == "Gem" then
			lay(box, name, head * CFrame.new(at) * rests[name].Rotation, size * (1 + 0.3 * box.Pulse))
			continue
		end
		-- Eye, pupil and lid turn about the eyeball's middle.
		local middle = (turns[name] - turns.Head) * scale
		if kind == "Pupil" then
			size *= Vector3.new(pose.Pupil, pose.Pupil, 1)
		end
		local spin = if kind == "Pupil" then gaze elseif kind == "Lid" then shut else CFrame.identity
		lay(box, name, head * CFrame.new(middle) * spin * CFrame.new(at - middle) * rests[name].Rotation, size)
	end
end

local function layEars(box: TBox, pose: TPose, now: TNow, head: CFrame, scale: Vector3)
	local t, clock, beats, spitAt, isOpen = now.T, now.Clock, now.Beats, now.SpitAt, now.IsOpen
	local feast, turns = beats.Feast, box.Turns
	for _, ear in box.Ears or {} do
		-- Back (degrees): flat with what it holds in and in the silence, up and forward for the Gems and for what came
		-- out.
		local back, spread = 4 * math.sin(clock * 1.1 + ear.Side), 0
		if isOpen and feast and t >= feast.ShutAt and t < beats.Gulp + 0.2 then
			back, spread = 48, 14
		elseif isOpen and t < beats.Gulp then
			back, spread = -14, -6
		elseif isOpen and t < spitAt then
			local isHeld = pose.Cheeks > 0 or pose.Jaw <= -3
			back, spread = if isHeld then 62 else 20 + 14 * pose.Tremble, if isHeld then 16 else 4
		elseif isOpen then
			back, spread = if t < spitAt + 0.4 then 50 else -12, -4
		elseif (clock + 1.7 * ear.Side) % 4.6 < 0.09 then
			-- Bored: one of them flicks, never both.
			ear.Out.Speed += 260 * now.Dt * 60 / 5
		end
		-- What throws the body throws them, the other way.
		ear.Back.Speed += box.Squash.Speed * now.Dt * 150
		stepSpring(ear.Back, back, now.Dt)
		stepSpring(ear.Out, spread, now.Dt)
		local rest = Vector3.new(EARS.At.X * ear.Side, EARS.At.Y, EARS.At.Z) * Tune.MODEL
		local seat = head
			* CFrame.new((rest - turns.Head) * scale)
			* CFrame.Angles(
				math.rad(math.clamp(ear.Back.At, -34, 82)),
				0,
				math.rad((-EARS.Lean - math.clamp(ear.Out.At, -20, 40)) * ear.Side)
			)
		put(box, ear.Part, sized(box, seat * CFrame.new(ear.Mid)), ear.Size * box.Grown)
	end
end

-- Its tail, off the middle of its back: slow at rest, stiff while something is in there, wild once it is out.
local function layTail(box: TBox, pose: TPose, now: TNow, root: CFrame, scale: Vector3, flat: number)
	local t, spitAt, isOpen, feast = now.T, now.SpitAt, now.IsOpen, now.Beats.Feast
	local isEating = feast ~= nil and t < feast.ShutAt
	local glad = if (t >= spitAt and t < spitAt + 2.6) or (isOpen and isEating) then 1 else 0
	box.Wagged += now.Dt * (Tune.WAG_CALM + (Tune.WAG_GLAD - Tune.WAG_CALM) * glad)
	local stiff = if isOpen and t < spitAt and not isEating then 1 else 0
	local wag = math.sin(box.Wagged) * Tune.WAG * (1 + 0.9 * glad) * (1 - 0.8 * stiff)
		+ 2.5 * pose.Tremble * math.sin(t * 61)
	local rest, tailAt = box.Rests.Tail, box.Turns.Tail
	lay(
		box,
		"Tail",
		root
			* CFrame.new(tailAt * scale)
			* CFrame.Angles(math.rad(10 * stiff - 26 * flat), math.rad(wag), 0)
			* CFrame.new(rest.Position - tailAt)
			* rest.Rotation,
		box.Sizes.Tail
	)
end

-- A stretch of its tongue turning at `frame`, `share` of its size; or drawn in.
local function layStretch(box: TBox, name: string, frame: CFrame, share: Vector3, isOut: boolean)
	local rest = box.Rests[name]
	lay(
		box,
		name,
		frame * CFrame.new((rest.Position - box.Turns[name]) * share) * rest.Rotation,
		box.Sizes[name] * share
	)
	set(box, box.Parts[name], "Transparency", if isOut then 0 else 1)
end

-- The tongue, `out` of its mouth: laid over the lip and hanging clear in front of it. Slurped in, what hangs is drawn
-- up short first, always in front of the lip, and only then does the rest slide back over it.
local function layTongue(box: TBox, root: CFrame, scale: Vector3, out: number)
	local turns = box.Turns
	local hung = math.clamp((out - 0.22) / 0.6, 0, 1)
	local slid = 1 - math.clamp(out / 0.22, 0, 1)
	local licked = math.rad(box.Lick.At)
	local sway = licked * 7 * hung
	local over = turns.Tongue_2
	-- Swelling, the body pushes its lip out by more than the bend's own place: LIP is the lip's front.
	local lip = Vector3.new(
		over.X * scale.X,
		over.Y * scale.Y + Tune.TONGUE_CLEAR + math.abs(math.sin(sway)) * box.Sizes.Tongue_2.X / 2,
		over.Z * scale.Z + Tune.LIP * Tune.MODEL * (1 - scale.Z) - Tune.TONGUE_CLEAR + Tune.SLID * slid
	)
	local flap = root * CFrame.new(lip) * CFrame.Angles(0, 0, sway)
	local short = Vector3.new(0.5 + 0.5 * hung, hung, 1)
	local drop = turns.Tongue_3 - over
	local tip = flap
		* CFrame.new(drop.X, drop.Y * hung, drop.Z)
		* CFrame.Angles(math.rad(math.max(0, out - 1) * 90), 0, licked * 31)
	local isHanging = out >= 0.03 and hung >= 0.06
	layStretch(box, "Tongue_1", root * CFrame.new(lip - over + turns.Tongue_1), Vector3.one, out >= 0.03)
	layStretch(box, "Tongue_2", flap, short, isHanging)
	layStretch(box, "Tongue_3", tip, short, isHanging)
end

-- All of it but the light in its mouth. Returns its body's frame and how it is squashed, swollen and stretched.
local function layBody(box: TBox, pose: TPose, now: TNow): (CFrame, Vector3)
	local t = now.T
	local rests, sizes = box.Rests, box.Sizes
	local flat = math.clamp(box.Squash.At, -0.3, 0.36)
	local cheeks = pose.Cheeks
	local wide = 1 + 0.55 * flat
	local scale = Vector3.new(wide * (1 + cheeks), 1 - flat, wide * (1 + cheeks * 0.7))
	local jitter = Vector3.new(math.sin(t * 83), 0, math.sin(t * 71 + 1)) * Tune.TREMBLE * pose.Tremble
	local root = box.At
		* CFrame.new(jitter + UP * pose.Lift)
		* CFrame.Angles(0, 0, math.rad(box.Roll.At + 1.6 * pose.Tremble * math.sin(t * 59)))
	if pose.Flip ~= 0 then
		-- About its own middle.
		local middle = CFrame.new(0, rests.Body.Y, 0)
		root = root * middle * CFrame.Angles(math.rad(pose.Flip), 0, 0) * middle:Inverse()
	end
	lay(box, "Body", root * CFrame.new(rests.Body.Position * scale) * rests.Body.Rotation, sizes.Body * scale)

	-- Feet stay under it: on the floor while it stands, hanging a little as it jumps.
	local hang = math.min(pose.Lift, 0.16)
	for index, name in FEET do
		local rest = rests[name]
		local kick = if pose.Lift > 0.02 then math.rad(14) * (if index <= 2 then -1 else 1) else 0
		local foot = CFrame.new(rest.X * scale.X, rest.Y - hang, rest.Z * scale.Z)
		lay(box, name, root * foot * CFrame.Angles(kick, 0, 0) * rest.Rotation, sizes[name])
	end

	-- Its head turns about the hinge, and all on it with it. The model rests a little ajar: AJAR back from there it is
	-- shut. With its tongue out it bites down no further than the tongue is thick.
	local out = math.clamp(box.Tongue.At, 0, 1.5)
	local least = Tune.TONGUE_BITE * math.clamp(out / 0.22, 0, 1)
	local open = math.clamp(box.Jaw.At, least, 96) - Tune.AJAR
	local hinge = box.Turns.Head
	local head = root * CFrame.new(hinge * scale) * CFrame.Angles(math.rad(open), 0, 0)
	local skull = CFrame.new((rests.Head.Position - hinge) * scale) * rests.Head.Rotation
	lay(box, "Head", head * skull, sizes.Head * scale)
	layFace(box, pose, head, scale)
	if box.Ears then layEars(box, pose, now, head, scale) end
	layTail(box, pose, now, root, scale, flat)
	layTongue(box, root, scale, out)

	return root, scale
end

-- The light down its throat. Returns its colours (a ramp) and how strong it is.
local function glowOf(box: TBox, now: TNow): ({ Color3 }, number)
	local t, beats, spitAt, later, tier = now.T, now.Beats, now.SpitAt, now.Later, now.Tier
	local spits, rarities, isOpen = beats.Spits, now.Opening.Rarities, now.IsOpen
	local glow, tone = 0, if box.Snacks then RAMPS.Snack else RAMPS.Gem
	if t >= 0 and t < beats.StartAt then
		for _, bite in beats.Bites do
			glow += (if box.Snacks then 0.12 else 0.5) * struck(t, bite, 0.32)
		end
	elseif isOpen then
		for index, at in spits do
			if t >= at then
				tone = RAMPS[(rarities :: { string })[index]]
				glow = 0.3 + 0.6 * struck(t, at, 0.3)
			end
		end
		for step, at in beats.Hiccups do
			local index = beats.Tiers[step]
			if t >= at then
				tone = RAMPS[boxTimes.CLIMB[index]]
				glow = 0.22 + 0.06 * index + 0.7 * struck(t, at, 0.45)
			end
		end
		if beats.HoldAt and t >= beats.HoldAt then
			glow += 0.5 * progress(t, beats.HoldAt, 0.7)
			if tier == 4 and slipped(t, beats) then
				glow += 0.6
			end
		end
		if beats.HushAt and t >= beats.HushAt then glow = 0.04 end
		if later and t < spitAt then
			tone, glow = RAMPS.Common, 0.25 * struck(t, later.PuffAt, 0.3)
			if t >= later.TurnAt then
				tone = RAMPS.Mythic
				glow = 0.16 * progress(t, later.TurnAt, 0.4) + 0.9 * struck(t, later.HicAt, 0.5)
				if t >= later.HoldAt then
					glow = 0.35 + 0.55 * progress(t, later.HoldAt, later.HushAt - later.HoldAt)
					for _, at in later.Thumps do
						glow += 0.5 * struck(t, at, 0.24)
					end
				end
			end
			if t >= later.HushAt then glow = 0 end
		end
		if later and t >= spitAt then tone = RAMPS.Mythic end
		if t >= spitAt then glow = 1.2 * (1 - progress(t, spitAt, if later then 2.8 else 1.7)) end
	end

	return tone, glow
end

-- The Gems it is fed, on their way into its `mouth`.
local function throwGems(box: TBox, now: TNow, mouth: Vector3)
	local t, beats = now.T, now.Beats
	local flight = math.min(Tune.GEM_FLIGHT, beats.Bites[1] - 0.02)
	for index, one in box.Gems do
		local landAt = beats.Bites[(index - 1) % #beats.Bites + 1] - one.Early
		local k = progress(t, landAt - flight, flight)
		if t < 0 or k <= 0 or k >= 1 then
			if one.Part.Transparency < 1 then one.Part.Transparency = 1 end
			continue
		end
		local pull = 0.3 * k + 0.7 * k * k * k
		local from, to = box.From + one.Start, mouth + one.End * box.Grown
		local bow = math.sin(math.pi * k)
		one.Part.Transparency = 0
		one.Part.Size = one.Size * math.min(1, k * 7) * (1 - 0.45 * pull)
		one.Part.CFrame = CFrame.new(from:Lerp(to, pull) + Vector3.new(one.Side * bow, one.Lift * bow, -1.6 * bow))
			* CFrame.Angles(one.Spin.X * t, one.Spin.Y * t, one.Spin.Z * t)
	end
end

-- The snacks', and what is heard of their bones.
local function throwSnacks(box: TBox, now: TNow, mouth: CFrame, throat: Vector3)
	local snacks = box.Snacks
	local t = if now.IsOpen or now.IsAfter then now.T else -1
	local landed = boxSnack.Step(snacks, t, now.Beats, mouth, box.From, box.At.Position.Y, box.Roll.At / 14, throat)
	if not landed then return end
	-- One bone: each of its bounces. Many: the first of them to land, for all.
	if boxSnack.IsHeld(snacks.Count, now.Beats) then
		boxShow.Cue(box, "BoneLand", landed)
	elseif due(box, "BonesLand", t, 0) then
		boxShow.Cue(box, "BonesLand")
	end
end

-- Its room: the light goes out of it as the stone turns, all of it in the silence, and is back with the burst.
local function darken(box: TBox, now: TNow)
	local t, spitAt, later = now.T, now.SpitAt, now.Later
	local dark = 0
	if later and t >= later.TurnAt then
		dark = if t < later.HushAt
			then 0.75 * smooth(progress(t, later.TurnAt, 0.5))
			elseif t < spitAt then 1
			else 0.6 * (1 - progress(t, spitAt + 0.5, 2))
	end
	box.Dark += (dark - box.Dark) * math.min(1, now.Dt * (if later and t >= spitAt then 40 else 16))
end

-- One frame: `t` seconds since the press (under 0 at rest), `clock` the room's own. Returns the lens's punch in
-- degrees, the camera's shake in studs, and the mouth's light: its colour and how strong.
function boxShow.Step(
	box: TBox,
	t: number,
	clock: number,
	dt: number,
	opening: TOpening
): (number, number, Color3, number)
	local now = readNow(box, t, clock, dt, opening)
	local pose = wantPose(box, now)
	if now.IsOpen or now.IsAfter then
		kickFed(box, now)
		kickBelly(box, now)
		if now.Later then kickBurst(box, now, now.Later) end
		kickSpit(box, now)
	end
	settle(box, pose, now)
	colour(box, now)

	local root, scale = layBody(box, pose, now)
	local turns, sizes = box.Turns, box.Sizes
	put(box, box.Ground, box.At * CFrame.new(0, 0.08, 0))
	local lips = Vector3.new(0, turns.Head.Y + 0.5, -sizes.Body.Z * 0.4)
	local mouth = sized(box, root * CFrame.new(lips * scale))
	-- Aimed a little down: out level, what it throws crosses its eyes from the lens.
	put(box, box.Anchor, mouth * CFrame.Angles(math.rad(-9), 0, 0))
	local tone, glow = glowOf(box, now)
	set(box, box.Lamp, "Brightness", math.min(0.6, 0.55 * glow) * box.LampShare)
	set(box, box.Throat, "Transparency", 1 - math.clamp(glow * 1.4, 0, 0.9))
	if glow > 0 then
		set(box, box.Lamp, "Color", tone[2])
		set(box, box.Throat, "Color", tone[2]:Lerp(tone[1], math.clamp(glow - 0.4, 0, 0.6)))
		put(
			box,
			box.Throat,
			sized(box, root * CFrame.new(0, (turns.Head.Y - 0.55) * scale.Y, 0)),
			Vector3.new(sizes.Body.X * 0.62 * scale.X, 0.2, sizes.Body.Z * 0.58 * scale.Z) * box.Grown
		)
	end
	move(box)

	if box.Snacks then
		-- Its throat: under the teeth and behind them, out of the lens's sight.
		local throat = root * CFrame.new(Vector3.new(0, turns.Head.Y - 0.9, 0.1) * scale)
		throwSnacks(box, now, mouth, sized(box, throat).Position)
	else
		throwGems(box, now, mouth.Position)
	end
	darken(box, now)

	return now.Punch, now.Shake, tone[2], glow
end

return boxShow
