-- A weapon pad as this client draws it (WeaponPadController; PlanMonetization.md section 6): the pods' make, its model
-- at ReplicatedStorage.Models.Events.WeaponPad (Assets/models/Events/WeaponPad), lit in the weapon's rarity. The
-- weapon floats over its emitter in the house fire, the size it is held at, its side to the camera, held up by pixels
-- streaming in off the four claws, OP! and an arrow over it. Every few seconds its lights run in to the middle and the
-- weapon jumps. Its prompt held, its three levels light one by one, then the deck drops; a better weapon taking its
-- place burns the last one up and pops out; bought, the weapon bursts and streaks into its buyer. One pad moves about
-- the map: it sinks and comes up elsewhere. Its effects are built in code (VFX.md 30, 101, 102), no Highlight (the
-- crowd has them all). Moves on the clock it is stepped with, so a stopped match holds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local glowView = require(script.Parent.glowView)
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local houseFire = require(script.Parent.Parent.Parent.GlobalClient.Utils.houseFire)
local heldSize = require(script.Parent.Parent.Parent.GlobalClient.Utils.heldSize)
local scaledEmitters = require(script.Parent.Parent.Parent.GlobalClient.Utils.scaledEmitters)
local shownBooks = require(script.Parent.Parent.Parent.GlobalClient.Utils.shownBooks)
local voxels = require(script.Parent.Parent.Parent.GlobalClient.Utils.voxels)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local TData = require(ReplicatedStorage.Types.TData)

type TGun = TData.TGun

local create = vide.create
local source = vide.source

local weaponPadShow = {}

-- The house sprites (Assets/effects/pistol/images.json, VFX.md 30).
local Sprites = table.freeze({
	SOFT = "rbxassetid://131076345923453",
	BLOCK = "rbxassetid://89149759592651",
	FATFRAME = "rbxassetid://75984748419851",
})

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)
local INK = Color3.fromRGB(14, 12, 18)
local CORNERS = table.freeze({
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
})

local Tune = table.freeze({
	-- The model (weapon_pad.py's numbers): how far its deck drops as the prompt is held through, its claws' points. The
	-- block this client's body steps onto, as high as the deck, and how high the bed of its fire lies.
	DROP = 0.07,
	DROP_SECONDS = 0.09,
	CLAW = Vector3.new(1.35, 1.2, 1.35),
	STEP = Vector3.new(3.2, 0.34, 3.2),
	BED = 0.44,
	-- It comes up out of the floor over RISE, past its place and back; the weapon pops out POP_AT later over POP.
	-- Leaving, it sinks over SINK, UNDER studs down.
	RISE = 0.55,
	POP_AT = 0.35,
	POP = 0.4,
	SINK = 0.4,
	UNDER = 1.6,
	-- The weapon, the size it is held at (heldSize): its lowest point floats CLEAR studs over the floor; its barrel's
	-- climb (degrees), its sway either side of square to the camera and how fast, its bob.
	CLEAR = 1.5,
	ROLL = 20,
	SWAY = 16,
	SWAY_RATE = 0.9,
	BOB = 0.14,
	BOB_RATE = 1.9,
	-- With nobody in its prompt's reach it stands still, without its fire (the user, 2026-12-31), this long after the last thing
	-- it did: what flashed has died away by then.
	REST_AFTER = 1.5,
	-- How fast the weapon turns to where it is due: at once to the eye, but no jump as it stirs again.
	TURN_RATE = 12,
	-- Its fire is hotter within NEAR studs; its prompt held, the weapon shakes SHAKE studs by the end.
	NEAR = 16,
	SHAKE = 0.07,
	SIZE_STEP = 0.02,
	-- Its levels: the light of one waiting (its Color as a share of the rarity) and lit, flashed as it lights and
	-- easing back at LEVEL_DECAY a second; its edges, claws and emitter waiting, and the emitter's more a level.
	LEVELS = 3,
	LEVEL_OFF = 0.3,
	LEVEL_ON = 2,
	LEVEL_FLASH = 3.2,
	LEVEL_DECAY = 7,
	TRIM_ON = 1.1,
	CORE_ON = 1.2,
	CORE_LEVEL = 0.6,
	GLOW_STEP = 0.1,
	-- Left alone, every BECKON seconds its levels run in to the middle BECKON_STEP apart, and as they meet the weapon
	-- jumps HOP studs, back at HOP_DECAY on a spring of HOP_SPRING.
	BECKON = 7,
	BECKON_STEP = 0.11,
	HOP = 0.3,
	HOP_DECAY = 5,
	HOP_SPRING = 11,
	-- A weapon giving its place: burnt up over SWAP_OUT, spinning SWAP_SPIN degrees, the next popping out after it.
	SWAP_OUT = 0.28,
	SWAP_SPIN = 200,
	-- A bought weapon's place stays empty this long.
	BOUGHT_REST = 1.1,
	-- A second: its fire (its pixels this big), the fire's dark twin, its sparks; HOT more of each near, HELD more as
	-- its prompt is held.
	FIRE = 0.55,
	FIRE_RATE = 16,
	SHADE_RATE = 7,
	SPARK_RATE = 3,
	-- The pixels each claw streams into the weapon, a second.
	STREAM_RATE = 6,
	HOT = 0.5,
	HELD = 1.4,
	LIGHT = 0.2,
	LIGHT_FLASH = 0.5,
	LIGHT_RANGE = 12,
	LIGHT_DECAY = 3,
	-- Its burst as a weapon lands on it or is bought, the kick off its deck as it drops, and the streak of fire pixels
	-- into its buyer over STREAK.
	BURST = table.freeze({ Flash = 1, Ring = 1, Pixels = 18, Glints = 10 }),
	DROP_PIXELS = 10,
	STREAK = 0.42,
	STREAK_HIGH = 2,
	STREAK_PIXELS = 3,
	-- Its sign is a small thing in the world, never on the screen: SIGN px on a board of SIGN_PX px a stud over the
	-- weapon's highest point by SIGN_GAP studs, turned to the camera, hidden by what stands before it and gone past
	-- OP_FAR studs. In pixels of the screen it grew beside the pad as the camera went back, and was in the way (the
	-- user's, 2026-12-15). OP! and the arrow under it in the world's lettering (WorldWords), OP_TEXT and ARROW px; the
	-- arrow hops ARROW_HOP px, HOP_RATE times a second. Faded at FADE a second in steps.
	OP_FAR = 36,
	FADE = 5,
	FADE_STEP = 0.1,
	SIGN = Vector2.new(260, 150),
	SIGN_PX = 125,
	SIGN_GAP = 0.3,
	OP_TEXT = 84,
	ARROW = 40,
	ARROW_HOP = 8,
	HOP_RATE = 0.9,
})

type TWeapon = {
	Model: Model,
	-- Its middle and pivot in the frame of its picture's axes, at scale Own (the size it is held at), and how far it
	-- reaches over and under its middle as it floats.
	Middle: Vector3,
	PivotIn: CFrame,
	Own: number,
	-- The scale it was last drawn at: asked of the model, it is an engine call every frame.
	Scale: number,
	Over: number,
	Under: number,
	BornAt: number,
	LeftAt: number?,
	-- The way its right side was last drawn facing.
	Right: Vector3?,
}

-- Its OP! (Words) and the arrow under it (Arrow), both the world's lettering: how far the sign is faded in (Op, and
-- OpLevel unstepped), the arrow's hop, whether they are shown and whether the sign is drawn at all (still dropping
-- out), and the pad's hop they last hopped with.
type TSign = {
	Words: WorldWords.TWords,
	Arrow: WorldWords.TWords,
	Op: vide.Source<number>,
	Hop: vide.Source<number>,
	IsDrawn: vide.Source<boolean>,
	OpLevel: number,
	IsShown: boolean,
	HoppedAt: number,
	Unmount: () -> (),
}

-- A lit mesh's appearance and the strength it was last written.
type TGlow = { Surface: SurfaceAppearance, Strength: number }

export type TPad = {
	Spot: Vector3,
	Folder: Folder,
	-- The model's parts by where each stands over the spot: the plate's, and the deck's, which drops; how
	-- far both are down, and how far (0 to 1) the deck is dropped, now and as last drawn.
	Plate: { [BasePart]: CFrame },
	Deck: { [BasePart]: CFrame },
	Lift: number,
	Drop: number,
	DropDrawn: number,
	-- The block stepped on, and the bed its fire, its points and its effects ride.
	Step: BasePart,
	Bed: BasePart,
	-- The size of this player's body (bodyFit.Of), which the weapon is held at; how high its middle floats; its sign's
	-- board and where it stands.
	BodySize: number,
	Float: number,
	Board: BasePart,
	SignAt: Vector3,
	Claws: { Attachment },
	-- What glows: the edges and claws, the emitter, the three levels (and when each lit), and the rarity they wear.
	Trim: { TGlow },
	Core: { TGlow },
	Levels: { TGlow },
	LitAt: { number },
	Level: number,
	Accent: Color3,
	BeckonAt: number,
	HopAt: number,
	Fire: ParticleEmitter,
	Shade: ParticleEmitter,
	Sparks: ParticleEmitter,
	Halo: ParticleEmitter,
	Streams: { ParticleEmitter },
	Anchor: Attachment,
	Bursts: { [string]: ParticleEmitter },
	Light: PointLight,
	-- Its Brightness as last written.
	Bright: number,
	FlashAt: number,
	SignHost: Attachment,
	Sign: TSign,
	Weapon: TWeapon?,
	-- The weapon taking its place once the last has burnt up.
	Next: TGun?,
	-- Nothing pops out before this: a bought weapon has the moment to itself.
	NextAt: number,
	BornAt: number,
	-- When it last did anything (Tune.REST_AFTER).
	StirredAt: number,
	-- How long its weapon has swayed: it goes on from where it rested.
	Swayed: number,
	GoneAt: number?,
	-- Where it comes up once it has sunk (nil: it is gone for good).
	MoveTo: Vector3?,
	-- Its streak into a buyer: when it began, and whose body it flies to.
	StreakAt: number,
	StreakTo: BasePart?,
}

-- How many levels a hold of its prompt lights.
weaponPadShow.LEVELS = Tune.LEVELS

local particles = scaledEmitters.New()
local random = Random.new()
-- Each emitter's Rate as last written, so a frame asks no property (weak: an emitter goes with its pad).
local rates: { [ParticleEmitter]: number } = setmetatable({}, { __mode = "k" }) :: any

local function numbers(points: { number }): NumberSequence
	local keys = table.create(#points // 2)
	for i = 1, #points, 2 do
		keys[(i + 1) // 2] = NumberSequenceKeypoint.new(points[i], points[i + 1])
	end
	return NumberSequence.new(keys)
end

local function accentOf(gun: TGun): Color3
	return Theme.Rarities[gun.Rarity].Accent
end

-- Out past 1 and back onto it.
local function outBack(t: number): number
	local u = math.clamp(t, 0, 1) - 1
	return 1 + 2.70158 * u * u * u + 1.70158 * u * u
end

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Parent = parent
	return part
end

local function newEmitter(name: string, parent: Instance): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Rate = 0
	emitter.Enabled = false
	emitter.LightInfluence = 0
	emitter.Rotation = NumberRange.new(0)
	scaledEmitters.Add(particles, emitter)
	emitter.Parent = parent
	return emitter
end

-- ============================== The sign over it

local function newSign(board: BasePart, gui: Instance): TSign
	local op, hop = source(0), source(0)
	local isDrawn = source(false)
	local words = WorldWords.new({ Name = "Op", Size = Tune.OP_TEXT })
	words.Set("OP!")
	words.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	words.Root.Position = UDim2.fromOffset(Tune.SIGN.X / 2, Tune.OP_TEXT * 0.6)
	-- The lettering's arrow points right: turned down, at the weapon.
	local arrow = WorldWords.new({ Name = "Arrow", Size = Tune.ARROW, Lead = "ArrowBold", LeadRotation = 90 })
	arrow.Set("")
	arrow.Root.AnchorPoint = Vector2.new(0.5, 0.5)
	arrow.Root.Position = UDim2.fromScale(0.5, 0.5)
	local unmount = vide.mount(function()
		return create("SurfaceGui")({
			Name = "WeaponPadSign",
			Adornee = board,
			Face = Enum.NormalId.Front,
			ResetOnSpawn = false,
			LightInfluence = 0,
			SizingMode = Enum.SurfaceGuiSizingMode.FixedSize,
			CanvasSize = Tune.SIGN,
			ClipsDescendants = false,
			Enabled = isDrawn,
			create("Frame")({
				Name = "Holder",
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.fromScale(0.5, 1),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				create("UIScale")({
					Scale = function()
						return 0.7 + 0.3 * op()
					end,
				}),
				words.Root,
				create("Frame")({
					Name = "ArrowHop",
					AnchorPoint = Vector2.new(0.5, 1),
					Position = function()
						return UDim2.new(0.5, 0, 1, -math.round((1 - hop()) * Tune.ARROW_HOP))
					end,
					Size = UDim2.fromOffset(Tune.ARROW, Tune.ARROW),
					BackgroundTransparency = 1,
					arrow.Root,
				}),
			}),
		})
	end, gui)

	return {
		Words = words,
		Arrow = arrow,
		Op = op,
		Hop = hop,
		IsDrawn = isDrawn,
		OpLevel = 0,
		IsShown = false,
		HoppedAt = -math.huge,
		Unmount = function()
			unmount()
			words.Destroy()
			arrow.Destroy()
		end,
	}
end

-- Writes `to` once it changes.
local function put(to: vide.Source<number>, value: number)
	if to() ~= value then to(value) end
end

-- ============================== The weapon over it

-- A copy of `gun`'s own model at the size a body `size` times an avatar's holds it; nil when the place has no model
-- for it.
local function newWeapon(gun: TGun, folder: Folder, clock: number, size: number): TWeapon?
	local picture = GunPicture.FromGun(gun.Id)
	if not picture then return nil end
	local model = picture.Model:Clone()
	GunPicture.HideTwins(model)
	heldSize(model, gun)
	model:ScaleTo(model:GetScale() * size)
	local axes = CFrame.fromMatrix(model:GetBoundingBox().Position, picture.Barrel, picture.Up)
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	-- Its lowest and highest as it floats, tipped by ROLL.
	local sin, cos = math.sin(math.rad(Tune.ROLL)), math.cos(math.rad(Tune.ROLL))
	local bottom, top = math.huge, -math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		if part.Transparency >= 1 then continue end
		local frame = axes:ToObjectSpace(part.CFrame)
		for _, corner in CORNERS do
			local point = frame * (part.Size / 2 * corner)
			low = low:Min(point)
			high = high:Max(point)
			local tipped = point.X * sin + point.Y * cos
			bottom, top = math.min(bottom, tipped), math.max(top, tipped)
		end
	end
	if low.X > high.X then
		model:Destroy()
		return nil
	end
	local middle = (low + high) / 2
	local height = middle.X * sin + middle.Y * cos
	local weapon: TWeapon = {
		Model = model,
		Middle = middle,
		PivotIn = axes:ToObjectSpace(model:GetPivot()),
		Own = model:GetScale(),
		Scale = model:GetScale(),
		Over = top - height,
		Under = height - bottom,
		BornAt = clock,
		LeftAt = nil,
		Right = nil,
	}
	model.Parent = folder
	if gun.Hold == "Book" then shownBooks.Track(model) end
	return weapon
end

-- `weapon` drawn `share` of its whole size with its middle at `at`, its barrel across `right` (flat unit).
local function placeWeapon(weapon: TWeapon, at: Vector3, right: Vector3, rollDeg: number, share: number)
	local drawn = math.max(math.round(share / Tune.SIZE_STEP) * Tune.SIZE_STEP, Tune.SIZE_STEP)
	local scale = weapon.Own * drawn
	if math.abs(weapon.Scale - scale) > 1e-4 then
		weapon.Model:ScaleTo(scale)
		weapon.Scale = scale
	end
	local frame = CFrame.fromMatrix(at, right, UP) * CFrame.Angles(0, 0, math.rad(rollDeg))
	local pivotIn = weapon.PivotIn
	weapon.Model:PivotTo(frame * CFrame.new((pivotIn.Position - weapon.Middle) * drawn) * pivotIn.Rotation)
end

-- ============================== The pad

local missingTemplate = false

local function templateOf(): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("WeaponPad") else nil
	if found and not found:FindFirstChild("Body") then found = found:FindFirstChild("WeaponPad", true) end
	if found and found:IsA("Model") then return found end
	missingTemplate = true
	warn("weaponPadShow: no ReplicatedStorage.Models.Events.WeaponPad, the pads are drawn with no plate")
	return nil
end

-- Its levels' meshes, 1 by the corners.
local LEVEL_PARTS: { [string]: number } = table.freeze({ Charge1 = 1, Charge2 = 2, Charge3 = 3 })

-- A copy of the model's parts, each with its place over the spot (the model's pivot is its foot), its lit meshes by what
-- they are.
local function buildPlate(pad: TPad)
	local template = templateOf()
	if not template then return end
	local foot = template:GetPivot()
	for _, original in template:GetChildren() do
		if not original:IsA("BasePart") then continue end
		local part = original:Clone()
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		local name = part.Name
		local at = foot:ToObjectSpace(original.CFrame)
		if name == "Deck" or name == "Core" then
			pad.Deck[part] = at
		else
			pad.Plate[part] = at
		end
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if surface then
			local glow: TGlow = { Surface = surface, Strength = -1 }
			local level = LEVEL_PARTS[name]
			if level then
				pad.Levels[level] = glow
			elseif name == "Core" then
				table.insert(pad.Core, glow)
			elseif name == "Line" or name == "Edge" then
				table.insert(pad.Trim, glow)
			end
		end
		part.Parent = pad.Folder
	end
end

-- `glow` alight at `strength`, in steps.
local function setGlow(glow: TGlow, strength: number)
	local stepped = math.round(strength / Tune.GLOW_STEP) * Tune.GLOW_STEP
	if stepped == glow.Strength then return end
	glow.Strength = stepped
	glow.Surface.EmissiveStrength = stepped
end

local function buildFire(pad: TPad)
	local bed = pad.Bed
	local fire = {
		Size = Tune.FIRE,
		Life = NumberRange.new(0.35, 0.6),
		Speed = NumberRange.new(1, 2.6),
		Spread = 10,
		Rise = 2.5,
		Drag = 1.5,
	}
	pad.Fire = houseFire.Tongue(newEmitter("Fire", bed), fire)
	pad.Shade = houseFire.Shade(newEmitter("Shade", bed), fire)

	local sparks = newEmitter("Sparks", bed)
	sparks.Texture = Sprites.BLOCK
	voxels.Dress(sparks)
	sparks.EmissionDirection = Enum.NormalId.Top
	sparks.SpreadAngle = Vector2.new(14, 14)
	sparks.Lifetime = NumberRange.new(0.8, 1.5)
	sparks.Speed = NumberRange.new(2.5, 5)
	sparks.Drag = 1
	sparks.Acceleration = Vector3.new(0, 2, 0)
	sparks.Size = numbers({ 0, 0.2, 0.6, 0.15, 1, 0 })
	sparks.Color = houseFire.LATE_RAMP
	sparks.LightEmission = 1
	sparks.Brightness = 1.6
	pad.Sparks = sparks

	-- The weapon's rarity behind it, so it stands off whatever is past it.
	local halo = newEmitter("Halo", pad.SignHost)
	halo.Texture = Sprites.SOFT
	halo.LockedToPart = true
	halo.Lifetime = NumberRange.new(1.2)
	halo.Speed = NumberRange.new(0)
	halo.Size = numbers({ 0, 3.4, 0.5, 4.2, 1, 3.4 })
	halo.Transparency = numbers({ 0, 1, 0.5, 0.8, 1, 1 })
	halo.LightEmission = 0.6
	halo.ZOffset = -3
	pad.Halo = halo

	-- What holds it up: pixels of its rarity off each claw's point into its middle, gone as they reach it.
	for x = -1, 1, 2 do
		for z = -1, 1, 2 do
			local claw = Instance.new("Attachment")
			claw.Name = "Claw"
			claw.Position = Tune.CLAW * Vector3.new(x, 1, z) - UP * Tune.BED
			claw.Parent = bed
			table.insert(pad.Claws, claw)
			local stream = newEmitter("Stream", claw)
			stream.Texture = Sprites.BLOCK
			voxels.Dress(stream)
			stream.EmissionDirection = Enum.NormalId.Top
			stream.SpreadAngle = Vector2.new(5, 5)
			stream.Lifetime = NumberRange.new(0.42, 0.5)
			stream.Size = numbers({ 0, 0.22, 0.6, 0.16, 1, 0.05 })
			stream.Transparency = numbers({ 0, 0, 0.75, 0.1, 1, 1 })
			stream.LightEmission = 0.8
			stream.Brightness = 1.6
			table.insert(pad.Streams, stream)
		end
	end
end

local function buildBursts(pad: TPad)
	local flash = newEmitter("Flash", pad.Anchor)
	flash.Texture = Sprites.SOFT
	flash.Lifetime = NumberRange.new(0.14)
	flash.Speed = NumberRange.new(0)
	flash.Size = numbers({ 0, 2, 0.3, 4.5, 1, 1 })
	flash.Transparency = numbers({ 0, 0.1, 1, 1 })
	flash.LightEmission = 1
	flash.ZOffset = 1

	-- On a spot of its own: an attachment moved between two bursts of one frame throws both from where it ended.
	local ground = Instance.new("Attachment")
	ground.Name = "Ground"
	ground.Position = UP * (0.12 - Tune.BED)
	ground.Parent = pad.Bed
	local ring = newEmitter("Ring", ground)
	ring.Texture = Sprites.FATFRAME
	ring.Orientation = Enum.ParticleOrientation.VelocityPerpendicular
	ring.EmissionDirection = Enum.NormalId.Top
	ring.SpreadAngle = Vector2.zero
	ring.Speed = NumberRange.new(0.01)
	ring.Lifetime = NumberRange.new(0.45)
	ring.Size = numbers({ 0, 3, 0.35, 4.4, 1, 5 })
	ring.Transparency = numbers({ 0, 0.35, 0.5, 0.65, 1, 1 })
	ring.LightEmission = 0.7

	local pixels = newEmitter("Pixels", pad.Anchor)
	pixels.Texture = Sprites.BLOCK
	voxels.Dress(pixels)
	pixels.EmissionDirection = Enum.NormalId.Top
	pixels.SpreadAngle = Vector2.new(75, 75)
	pixels.Lifetime = NumberRange.new(0.45, 0.9)
	pixels.Speed = NumberRange.new(8, 18)
	pixels.Drag = 4
	pixels.Acceleration = Vector3.new(0, -14, 0)
	pixels.Size = numbers({ 0, 0.45, 0.5, 0.3, 1, 0 })
	pixels.LightEmission = 0.6
	pixels.Brightness = 1.4

	local glints = newEmitter("Glints", pad.Anchor)
	glints.Texture = Sprites.BLOCK
	voxels.Dress(glints)
	glints.SpreadAngle = Vector2.new(180, 180)
	glints.Lifetime = NumberRange.new(0.6, 1.1)
	glints.Speed = NumberRange.new(4, 10)
	glints.Drag = 3
	glints.Acceleration = Vector3.new(0, 4, 0)
	glints.Size = numbers({ 0, 0.25, 1, 0 })
	glints.Color = ColorSequence.new(WHITE, houseFire.Flame.Yellow)
	glints.LightEmission = 1
	glints.Brightness = 1.6

	pad.Bursts = { Flash = flash, Ring = ring, Pixels = pixels, Glints = glints }
end

-- The weapon floats with its middle `height` over the floor, reaching `reach` over it: its claws' pixels run to it, its
-- glow and its burst stand there, and the sign stands clear of its top.
local function floatAt(pad: TPad, height: number, reach: number)
	pad.Float = height
	pad.SignHost.Position = UP * (height - Tune.BED)
	pad.SignAt = pad.Spot + UP * (height + reach + Tune.SIGN_GAP + Tune.SIGN.Y / Tune.SIGN_PX / 2)
	for index, claw in pad.Claws do
		local way = pad.SignHost.Position - claw.Position
		claw.CFrame = CFrame.fromMatrix(claw.Position, UP:Cross(way).Unit, way.Unit)
		pad.Streams[index].Speed = NumberRange.new(way.Magnitude * 1.7, way.Magnitude * 2)
	end
end

-- Lights the pad in `gun`'s rarity: its lit meshes are painted in greys, which their appearance's Color tints.
local function dress(pad: TPad, gun: TGun)
	local accent = accentOf(gun)
	pad.Accent = accent
	for _, glows in { pad.Trim, pad.Core } do
		for _, glow in glows do
			glow.Surface.Color = accent
			glow.Surface.EmissiveTint = accent
		end
	end
	for level, glow in pad.Levels do
		glow.Surface.EmissiveTint = accent
		glow.Surface.Color = if level <= pad.Level then accent else accent:Lerp(INK, 1 - Tune.LEVEL_OFF)
	end
	local ramp = ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.15, accent),
		ColorSequenceKeypoint.new(1, accent:Lerp(INK, 0.6)),
	})
	for _, stream in pad.Streams do
		stream.Color = ramp
	end
	pad.Halo.Color = ColorSequence.new(accent)
	pad.Light.Color = accent:Lerp(houseFire.Flame.Amber, 0.6)
	pad.Bursts.Flash.Color = ColorSequence.new(WHITE, accent)
	-- Its rarity from the start: a wide white square on the floor reads as a blow's warning.
	pad.Bursts.Ring.Color = ColorSequence.new(accent:Lerp(WHITE, 0.25), accent)
	pad.Bursts.Pixels.Color = ramp
	pad.Sign.Words.Accent(accent)
	pad.Sign.Arrow.Accent(accent)
end

-- `pad` stands at `spot`, on the floor.
local function stand(pad: TPad, spot: Vector3)
	pad.Spot = spot
	pad.Lift = math.huge
	pad.Bed.CFrame = CFrame.new(spot + UP * Tune.BED)
	pad.Step.CFrame = CFrame.new(spot + UP * (Tune.STEP.Y / 2))
	pad.Step.CanCollide = true
end

-- A pad at `spot` (on the floor) offering `gun`, its sign in `gui` (PlayerGui), for a body `bodySize` times an
-- avatar's.
function weaponPadShow.New(spot: Vector3, gun: TGun, gui: Instance, clock: number, bodySize: number): TPad
	local folder = Instance.new("Folder")
	folder.Name = "WeaponPad"
	folder.Parent = Workspace
	local bed = newPart("Bed", Vector3.new(1.3, 0.2, 1.3), WHITE, Enum.Material.Plastic, folder)
	bed.Transparency = 1
	local anchor = Instance.new("Attachment")
	anchor.Name = "Burst"
	anchor.Parent = bed
	local signHost = Instance.new("Attachment")
	signHost.Name = "Middle"
	signHost.Parent = bed
	local board = newPart(
		"Board",
		Vector3.new(Tune.SIGN.X / Tune.SIGN_PX, Tune.SIGN.Y / Tune.SIGN_PX, 0.05),
		WHITE,
		Enum.Material.Plastic,
		folder
	)
	board.Transparency = 1
	local light = Instance.new("PointLight")
	light.Range = Tune.LIGHT_RANGE
	light.Brightness = 0
	light.Shadows = false
	light.Parent = signHost
	-- What this player's body stands on (its own client moves it).
	local step = newPart("Step", Tune.STEP, WHITE, Enum.Material.Plastic, folder)
	step.Transparency = 1

	local pad: TPad = {
		Spot = spot,
		Folder = folder,
		Plate = {},
		Deck = {},
		Lift = math.huge,
		Drop = 0,
		DropDrawn = 0,
		Step = step,
		Bed = bed,
		Trim = {},
		Core = {},
		Levels = {},
		LitAt = table.create(Tune.LEVELS, -math.huge),
		Level = 0,
		Accent = WHITE,
		BeckonAt = clock + Tune.BECKON,
		HopAt = -math.huge,
		Fire = nil :: any,
		Shade = nil :: any,
		Sparks = nil :: any,
		Halo = nil :: any,
		Streams = {},
		Anchor = anchor,
		Bursts = {},
		Light = light,
		Bright = 0,
		FlashAt = -math.huge,
		SignHost = signHost,
		Sign = newSign(board, gui),
		BodySize = bodySize,
		Float = 3,
		Board = board,
		SignAt = spot,
		Claws = {},
		Weapon = nil,
		Next = gun,
		NextAt = -math.huge,
		BornAt = clock,
		StirredAt = clock,
		Swayed = random:NextNumber(0, 10),
		GoneAt = nil,
		MoveTo = nil,
		StreakAt = -math.huge,
		StreakTo = nil,
	}
	buildPlate(pad)
	buildFire(pad)
	buildBursts(pad)
	dress(pad, gun)
	stand(pad, spot)
	return pad
end

-- A point `height` studs over `pad`'s middle, for its prompt: gone with it.
function weaponPadShow.PointOver(pad: TPad, height: number): Attachment
	local point = Instance.new("Attachment")
	point.Name = "Prompt"
	point.Position = UP * (height - Tune.BED)
	point.Parent = pad.Bed
	return point
end

-- `pad` out of the world, its sign and its prompt with it, or back in it as it was.
function weaponPadShow.SetHidden(pad: TPad, isHidden: boolean)
	local parent = if isHidden then nil else Workspace
	if pad.Folder.Parent ~= parent then pad.Folder.Parent = parent end
end

-- Everything of `pad` gone at once.
function weaponPadShow.Free(pad: TPad)
	pad.Sign.Unmount()
	scaledEmitters.Destroy(particles, pad.Folder)
end

-- A burst in the weapon's rarity at its middle (`isBig`: thicker), its ring on the plate.
local function burst(pad: TPad, clock: number, isBig: boolean)
	pad.FlashAt = clock
	local times = if isBig then 1.7 else 1
	pad.Anchor.Position = pad.SignHost.Position
	for name, count in Tune.BURST :: { [string]: number } do
		fxBudget.Emit(pad.Bursts[name], math.round(count * (if count > 1 then times else 1)), pad.Spot)
	end
end

-- `gun` takes the place of the weapon on `pad`, which burns up.
function weaponPadShow.Swap(pad: TPad, gun: TGun, clock: number)
	pad.Next = gun
	local weapon = pad.Weapon
	if weapon and not weapon.LeftAt then weapon.LeftAt = clock end
end

-- The weapon on `pad` is bought: it bursts and streaks into `buyer` (their root; nil: it only bursts).
function weaponPadShow.Buy(pad: TPad, buyer: BasePart?, clock: number)
	burst(pad, clock, true)
	pad.StreakAt = clock
	pad.StreakTo = buyer
	pad.NextAt = clock + Tune.BOUGHT_REST
	local weapon = pad.Weapon
	-- Gone into the burst, not burnt up.
	if weapon then weapon.LeftAt = clock - Tune.SWAP_OUT end
end

-- `pad` sinks away, its weapon burning up: for good, or to come up at `moveTo` with `gun` on it.
function weaponPadShow.Sink(pad: TPad, clock: number, moveTo: Vector3?, gun: TGun?)
	pad.MoveTo, pad.Next = moveTo, gun
	if pad.GoneAt then return end
	pad.GoneAt = clock
	pad.Step.CanCollide = false
	local weapon = pad.Weapon
	if weapon and not weapon.LeftAt then weapon.LeftAt = clock end
end

local function setRate(emitter: ParticleEmitter, rate: number)
	local rounded = math.round(rate)
	if rates[emitter] == rounded then return end
	rates[emitter] = rounded
	emitter.Rate = rounded
	emitter.Enabled = rounded > 0
end

-- The plate at `lift` studs off its place, its deck going to `drop` (0 to 1) of the way down: fast, and slower back up.
local function stepPlate(pad: TPad, lift: number, drop: number, dt: number)
	local most = dt / Tune.DROP_SECONDS
	pad.Drop += math.clamp(drop - pad.Drop, -most / 3, most)
	-- Drawn in steps, but moved whole: a move rounded as it is kept is nothing at all on a fast frame.
	lift = math.round(lift * 100) / 100
	local dropDrawn = math.round(pad.Drop * 10) / 10
	if lift == pad.Lift and dropDrawn == pad.DropDrawn then return end
	local isLifted = lift ~= pad.Lift
	pad.Lift, pad.DropDrawn = lift, dropDrawn
	local base = CFrame.new(pad.Spot + UP * lift)
	if isLifted then
		for part, at in pad.Plate do
			part.CFrame = base * at
		end
	end
	local deck = base * CFrame.new(0, -Tune.DROP * dropDrawn, 0)
	for part, at in pad.Deck do
		part.CFrame = deck * at
	end
end

-- Whether `pad` stands: neither sinking nor between two places.
function weaponPadShow.IsUp(pad: TPad): boolean
	return pad.GoneAt == nil
end

-- `count` pixels kicked off the deck.
local function kick(pad: TPad, count: number)
	pad.Anchor.Position = UP * 0.2
	fxBudget.Emit(pad.Bursts.Pixels, count, pad.Spot)
end

-- Its lights: the levels its prompt's hold has lit (the last of them dropping the deck), or, left alone, running in to
-- the middle every few seconds as the weapon jumps.
local function stepLights(pad: TPad, clock: number, held: number, hasWeapon: boolean)
	local level = math.floor(held * Tune.LEVELS + 1e-3)
	if level ~= pad.Level then
		if level > pad.Level then
			for lit = pad.Level + 1, level do
				pad.LitAt[lit] = clock
			end
			pad.HopAt = clock
			if level == Tune.LEVELS then kick(pad, Tune.DROP_PIXELS) end
		end
		pad.Level = level
		for index, glow in pad.Levels do
			glow.Surface.Color = if index <= level then pad.Accent else pad.Accent:Lerp(INK, 1 - Tune.LEVEL_OFF)
		end
	end
	if held > 0 or not hasWeapon then
		pad.BeckonAt = clock + Tune.BECKON
	elseif clock >= pad.BeckonAt then
		pad.BeckonAt = clock + Tune.BECKON
		for index = 1, Tune.LEVELS do
			pad.LitAt[index] = clock + (index - 1) * Tune.BECKON_STEP
		end
		pad.HopAt = clock + Tune.LEVELS * Tune.BECKON_STEP
	end

	for index, glow in pad.Levels do
		local since = clock - pad.LitAt[index]
		local flash = if since >= 0 then Tune.LEVEL_FLASH * math.exp(-Tune.LEVEL_DECAY * since) else 0
		setGlow(glow, (if index <= level then Tune.LEVEL_ON else 0) + flash)
	end
	local flash = 1.5 * math.exp(-Tune.LIGHT_DECAY * 2 * math.max(clock - pad.FlashAt, 0))
	for _, glow in pad.Trim do
		setGlow(glow, if hasWeapon then Tune.TRIM_ON + flash else 0.3)
	end
	for _, glow in pad.Core do
		setGlow(glow, if hasWeapon then Tune.CORE_ON + Tune.CORE_LEVEL * level + flash else 0.3)
	end
end

-- The weapon's jump now, 1 as it leaves and springing back through nothing.
local function hopOf(pad: TPad, clock: number): number
	local since = clock - pad.HopAt
	if since < 0 or since > 1.4 then return 0 end
	return math.exp(-Tune.HOP_DECAY * since) * math.sin(Tune.HOP_SPRING * since)
end

-- OP! slamming in and dropping out by how far this player is (hopping as the weapon jumps), the sign fading, its board
-- turned to the camera, the arrow hopping.
local function stepSign(pad: TPad, clock: number, dt: number, distance: number, isOut: boolean)
	local sign = pad.Sign
	local words, arrow = sign.Words, sign.Arrow
	local isShown = isOut and distance < Tune.OP_FAR
	if isShown ~= sign.IsShown then
		sign.IsShown = isShown
		if isShown then
			words.Show()
			arrow.Show()
		else
			words.Hide()
			arrow.Hide()
		end
	end
	if clock >= pad.HopAt and sign.HoppedAt ~= pad.HopAt then
		sign.HoppedAt = pad.HopAt
		words.Hop()
		arrow.Hop()
	end
	sign.OpLevel = math.clamp(sign.OpLevel + (if isShown then 1 else -1) * Tune.FADE * dt, 0, 1)
	put(sign.Op, math.round(sign.OpLevel / Tune.FADE_STEP) * Tune.FADE_STEP)
	local isDrawn = sign.OpLevel > 0 or words.IsDrawn() or arrow.IsDrawn()
	if sign.IsDrawn() ~= isDrawn then sign.IsDrawn(isDrawn) end
	if not isDrawn then return end
	put(sign.Hop, math.round(math.abs(math.sin(clock * Tune.HOP_RATE * math.pi)) * 8) / 8)
	local camera = Workspace.CurrentCamera
	if camera then pad.Board.CFrame = CFrame.lookAt(pad.SignAt, camera.CFrame.Position) end
end

-- The fire pixels streaking into a buyer.
local function stepStreak(pad: TPad, clock: number)
	local to = pad.StreakTo
	if not to then return end
	local t = (clock - pad.StreakAt) / Tune.STREAK
	if t >= 1 or not to.Parent then
		pad.StreakTo = nil
		return
	end
	local u = t * t * (3 - 2 * t)
	local from = pad.Spot + UP * pad.Float
	pad.Anchor.WorldPosition = from:Lerp(to.Position, u) + UP * (4 * Tune.STREAK_HIGH * t * (1 - t))
	fxBudget.Emit(pad.Bursts.Glints, Tune.STREAK_PIXELS, pad.Anchor.WorldPosition)
end

-- The weapon on it, or the next popping out. Returns whether one stands there.
local function stepWeapon(pad: TPad, clock: number, dt: number, held: number, lift: number): boolean
	local weapon = pad.Weapon
	if weapon and weapon.LeftAt and clock - weapon.LeftAt >= Tune.SWAP_OUT then
		weapon.Model:Destroy()
		pad.Weapon = nil
		weapon = nil
	end
	local next = pad.Next
	if not weapon and next and not pad.GoneAt and clock >= math.max(pad.BornAt + Tune.POP_AT, pad.NextAt) then
		pad.Next = nil
		weapon = newWeapon(next, pad.Folder, clock, pad.BodySize)
		pad.Weapon = weapon
		if weapon then floatAt(pad, Tune.CLEAR + weapon.Under, weapon.Over) end
		dress(pad, next)
		burst(pad, clock, false)
	end
	if not weapon then return false end

	local share = outBack((clock - weapon.BornAt) / Tune.POP)
	local spin = 0
	local leftAt = weapon.LeftAt
	if leftAt then
		local left = math.clamp((clock - leftAt) / Tune.SWAP_OUT, 0, 1)
		share *= 1 - left * left
		spin = Tune.SWAP_SPIN * left * left
	end

	-- Its side to the camera, swaying, so it is never seen end on.
	local camera = Workspace.CurrentCamera
	local away = if camera then camera.CFrame.Position - pad.Spot else Vector3.zAxis
	local flat = Vector3.new(away.X, 0, away.Z)
	local right = if flat.Magnitude > 1e-3 then UP:Cross(flat.Unit) else Vector3.xAxis
	pad.Swayed += dt
	local t = pad.Swayed
	local turn = math.sin(t * Tune.SWAY_RATE) * Tune.SWAY + spin
	right = CFrame.fromAxisAngle(UP, math.rad(turn)):VectorToWorldSpace(right)
	local last = weapon.Right
	if last and not leftAt then
		local eased = last:Lerp(right, 1 - math.exp(-Tune.TURN_RATE * dt))
		if eased.Magnitude > 1e-3 then right = eased.Unit end
	end
	weapon.Right = right
	local shake = Vector3.new(math.noise(t * 25, 1.3), math.noise(t * 25, 4.1), math.noise(t * 25, 7.7))
	local at = pad.Spot
		+ UP * (pad.Float + math.min(lift, 0) + math.sin(t * Tune.BOB_RATE) * Tune.BOB + hopOf(pad, clock) * Tune.HOP)
		+ shake * Tune.SHAKE * 2 * held * held
	placeWeapon(weapon, at, right, Tune.ROLL, share)
	return true
end

-- One frame of `pad` at `clock`, `dt` on, seen in `view`, this player `distance` studs from it and its prompt
-- held `held` of the way (0 to 1), `isInReach` of it. Returns false once it has sunk away (its owner frees it).
function weaponPadShow.Step(
	pad: TPad,
	clock: number,
	dt: number,
	view: glowView.TView,
	distance: number,
	held: number,
	isInReach: boolean
): boolean
	local goneAt = pad.GoneAt
	if goneAt and clock - goneAt >= math.max(Tune.SINK, Tune.SWAP_OUT) then
		local moveTo = pad.MoveTo
		if not moveTo then return false end
		stand(pad, moveTo)
		pad.GoneAt, pad.MoveTo, goneAt = nil, nil, nil
		pad.BornAt = clock
	end
	local lift = -(1 - outBack((clock - pad.BornAt) / Tune.RISE)) * Tune.UNDER
	if goneAt then
		lift -= Tune.UNDER * math.clamp((clock - goneAt) / Tune.SINK, 0, 1) ^ 2
	end
	stepStreak(pad, clock)
	stepSign(pad, clock, dt, distance, pad.Weapon ~= nil and goneAt == nil)

	-- Left alone or not seen: its fire rests, and nothing of it is moved (a weapon still comes and goes).
	local weapon = pad.Weapon
	local isMoving = goneAt ~= nil or pad.Next ~= nil or weapon == nil or weapon.LeftAt ~= nil
	if isInReach or held > 0 or isMoving then pad.StirredAt = clock end
	local rests = clock - math.max(pad.StirredAt, pad.FlashAt, pad.BornAt) > Tune.REST_AFTER
	if rests or (not isMoving and not glowView.IsSeen(view, pad.Spot)) then
		setRate(pad.Fire, 0)
		setRate(pad.Shade, 0)
		setRate(pad.Sparks, 0)
		setRate(pad.Halo, 0)
		for _, stream in pad.Streams do
			setRate(stream, 0)
		end
		return true
	end

	-- The deck gives a little as the hold nears its end, and drops on the last level.
	stepPlate(pad, lift, if held >= 1 then 1 else math.clamp(held * 2 - 1, 0, 1) * 0.3, dt)
	local near = math.clamp(1 - distance / Tune.NEAR, 0, 1)
	local hasWeapon = stepWeapon(pad, clock, dt, held, lift)
	stepLights(pad, clock, held, hasWeapon and goneAt == nil)
	local burning = if hasWeapon and goneAt == nil
		then (1 + Tune.HOT * near + Tune.HELD * held) * fxBudget.Scale()
		else 0
	setRate(pad.Fire, Tune.FIRE_RATE * burning)
	setRate(pad.Shade, Tune.SHADE_RATE * burning)
	setRate(pad.Sparks, Tune.SPARK_RATE * burning)
	setRate(pad.Halo, if burning > 0 then 2 else 0)
	for _, stream in pad.Streams do
		setRate(stream, Tune.STREAM_RATE * burning)
	end

	local glow = if hasWeapon then Tune.LIGHT else 0
	local flash = Tune.LIGHT_FLASH * math.exp(-Tune.LIGHT_DECAY * (clock - pad.FlashAt))
	local bright = math.round((glow + flash) * 20) / 20
	if pad.Bright ~= bright then
		pad.Bright = bright
		pad.Light.Brightness = bright
	end
	return true
end

-- Once a frame while any pad stands: its particles at the match's `scale`.
function weaponPadShow.StepFrame(scale: number)
	scaledEmitters.Set(particles, scale)
end

return weaponPadShow
