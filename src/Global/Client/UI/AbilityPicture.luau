--!nonstrict
-- An ability as it is drawn on its card, the same everywhere a card shows it (the run's ABILITIES column, the lobby's
-- classes screen): Icon, its card picture rendered (TAbility.Icon, no ViewportFrame). Build draws it live, for that
-- render (Assets/ui/rendered/live): its model from ReplicatedStorage.Models.Abilities (Rojo's, made by
-- Assets/models/Abilities), looked at from its own angle through GunPicture; the Decoy a body in the doll's pose; a
-- scene of several of a class's models posed (the Minotaur's, the Lich's, a passive's: AbilityScenes) the same way.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityScenes = require(script.Parent.AbilityScenes)
local Components = require(script.Parent.Components)
local GunPicture = require(script.Parent.GunPicture)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)

local create = vide.create
local derive = vide.derive

-- By kind, how its model is looked at: the camera's turn round it from its front and its height over it (deg), how
-- far the picture leans, and how much bigger than its box it is drawn (Zoom): a picture is fitted to its box with air
-- round it and its long side, so most leave room on their card. Each Zoom fills the room over the card's band, the
-- tighter of the classes screen's and the match's, with room for a picked card's picture to grow, clear of the card's
-- lit top edge, worked out from the picture itself (Assets/ui/rendered/abilities/zoom.py: run it when one changes); a
-- tall one is a little under 1. The pictures are drawn offline (that folder's pictures.py), so only Zoom reaches a
-- card: the angles are Build's, its live model's.
local VIEWS = table.freeze({
	Decoy = { Yaw = 28, Pitch = 13, Lean = 0, Zoom = 0.89 },
	FoamCannon = { Yaw = 26, Pitch = 14, Lean = 14, Zoom = 1.42 },
	OrbitalCannon = { Yaw = 28, Pitch = 10, Lean = -12, Zoom = 0.95 },
	-- The Witch's, from her own models: the bottle with its heart's point down, the pot, the broom flying tip up.
	PotionToss = { Yaw = 18, Pitch = 8, Lean = -90, Zoom = 1.17 },
	Cauldron = { Yaw = 24, Pitch = 18, Lean = 0, Zoom = 0.89 },
	MidnightRide = { Yaw = 22, Pitch = 10, Lean = -25, Zoom = 0.91 },
	-- The Gargoyle's, its statue in three moments (CARD_POSES): on its plinth from its front three quarters, thrown
	-- open with its shards flying from a little higher, and flying from below and to its side.
	StoneWard = { Yaw = 30, Pitch = 10, Lean = 0, Zoom = 0.89 },
	Shatter = { Yaw = -26, Pitch = 14, Lean = 0, Zoom = 0.93 },
	Awakening = { Yaw = 34, Pitch = -6, Lean = 0, Zoom = 0.89 },
	-- The Mandrake's (the user's, 2026-12-08): the seed, point down; the Giant Pod's head alone filling the card,
	-- looking out of it with its jaws thrown open (BogCore.CARDS); the Giant Pod roaring.
	SpitterPod = { Yaw = 24, Pitch = 10, Lean = -30, Zoom = 0.95 },
	BigBite = { Yaw = 16, Pitch = 6, Lean = 0, Zoom = 0.89 },
	Overgrowth = { Yaw = 30, Pitch = 6, Lean = 0, Zoom = 0.89 },
	-- The Slime's: the ball at us, the pad from over its face, the giant from its front.
	SlimeBall = { Yaw = 18, Pitch = 8, Lean = -8, Zoom = 1 },
	BouncePad = { Yaw = 0, Pitch = 26, Lean = 0, Zoom = 0.89 },
	GiantSlime = { Yaw = -12, Pitch = 10, Lean = 0, Zoom = 1.02 },
	-- The Dragon's, itself in all three.
	FireBreath = { Yaw = -52, Pitch = 6, Lean = 0, Zoom = 0.89 },
	FireTornado = { Yaw = 24, Pitch = 10, Lean = 0, Zoom = 0.89 },
	DragonForm = { Yaw = 34, Pitch = 2, Lean = 0, Zoom = 0.96 },
})

-- A kind whose card is a class's own model (ReplicatedStorage.Models.<folder>.<name>) rather than one of the
-- Abilities folder's.
local CLASS_MODELS = table.freeze({
	PotionToss = { "Witch", "HealingPotion" },
	Cauldron = { "Witch", "Cauldron" },
	MidnightRide = { "Witch", "Broom" },
	StoneWard = { "Gargoyle", "Gargoyle" },
	Shatter = { "Gargoyle", "Gargoyle" },
	Awakening = { "Gargoyle", "Gargoyle" },
	SpitterPod = { "Bog", "Seed" },
	BigBite = { "Bog", "BiteHead" },
	Overgrowth = { "Bog", "Giant" },
	SlimeBall = { "Slime", "SlimeBall" },
	BouncePad = { "Slime", "BouncePad" },
	GiantSlime = { "Slime", "GiantSlime" },
	FireBreath = { "Dragon", "DragonBody" },
	FireTornado = { "Dragon", "DragonBody" },
	DragonForm = { "Dragon", "DragonBody" },
})

-- Stone shards flung out of the statue's chest on Shatter's card: where each sits in the statue's space, its size and
-- its turn (deg), then the amber chips of its glow; and the flying statue's lift (Awakening's card draws it over no
-- plinth: the Hover clip lifts the Body 5.8 studs, this keeps it in the frame the model's box makes).
local SHARDS = table.freeze({
	{ At = Vector3.new(-4.6, 9.2, 2.2), Size = Vector3.new(0.9, 0.8, 1.9), Turn = Vector3.new(25, -40, 35) },
	{ At = Vector3.new(4.9, 8.4, 1.8), Size = Vector3.new(0.8, 0.8, 1.6), Turn = Vector3.new(-30, 50, -20) },
	{ At = Vector3.new(-3.6, 5.6, 4.6), Size = Vector3.new(0.7, 0.6, 1.4), Turn = Vector3.new(60, 20, 10) },
	{ At = Vector3.new(3.4, 5.2, 5), Size = Vector3.new(0.8, 0.7, 1.5), Turn = Vector3.new(-50, -15, 40) },
	{ At = Vector3.new(0.6, 11.4, 3.4), Size = Vector3.new(0.7, 0.7, 1.3), Turn = Vector3.new(80, 10, 0) },
	{ At = Vector3.new(-1.8, 8, 5.6), Size = Vector3.new(0.6, 0.6, 1.2), Turn = Vector3.new(15, 70, 25) },
})
local CHIPS = table.freeze({
	Vector3.new(-2.8, 7.6, 3.6),
	Vector3.new(2.6, 9.6, 3),
	Vector3.new(-5.6, 6.8, 1),
	Vector3.new(1.4, 6.2, 5.4),
	Vector3.new(5.6, 10.2, 0.4),
})
-- An unseen box a card frames along with its statue, where the pose throws something out past the mesh's own box (the
-- framing reads parts' boxes, not a skinned mesh's posed shape): Shatter's a bar from wingtip to wingtip (without it
-- the far wing ran 1.6 studs off the card, garg_lib's skin of the pose seen from the card's camera), Awakening's
-- where its spread wings reach over no plinth.
local REACH = table.freeze({
	Shatter = { At = Vector3.new(0, 11.8, -4.4), Size = Vector3.new(18.5, 0.2, 0.2) },
	Awakening = { At = Vector3.new(0, 8, -0.5), Size = Vector3.new(15, 15, 8) },
})
local STONE = Color3.fromRGB(150, 146, 138)
local AMBER = Color3.fromRGB(255, 168, 56)
local FLY_DROP = 4.5

-- A part of a card's picture only: no collision, no queries.
local function cardPart(name: string, size: Vector3, frame: CFrame, color: Color3, material: Enum.Material): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = frame
	part.Color = color
	part.Material = material
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	return part
end

-- A copy of the statue posed for card `kind` (GargoyleCore.CARDS): each bone's rest frame turned by the pose (a
-- clone keeps a Bone's CFrame, not its Transform). Shatter's carries its shards; Awakening's plinth is sent out of the
-- picture; either frames its REACH too.
local function posedStatue(kind: string, source: Model): Model
	local model = source:Clone()
	local pose = GargoyleCore.CARDS[kind]
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
	if not pose or not mesh then return model end
	for _, bone in mesh:GetDescendants() do
		local turn = if bone:IsA("Bone") then pose[bone.Name] else nil
		if turn then
			(bone :: Bone).CFrame *= turn
		end
	end

	local pivot = model:GetPivot()
	if kind == "Shatter" then
		for _, shard in SHARDS do
			local turn = CFrame.Angles(math.rad(shard.Turn.X), math.rad(shard.Turn.Y), math.rad(shard.Turn.Z))
			cardPart("Shard", shard.Size, pivot * CFrame.new(shard.At) * turn, STONE, Enum.Material.SmoothPlastic).Parent =
				model
		end
		for _, at in CHIPS do
			cardPart("Chip", Vector3.new(0.4, 0.4, 0.4), pivot * CFrame.new(at), AMBER, Enum.Material.Neon).Parent =
				model
		end
	elseif kind == "Awakening" then
		local root = mesh:FindFirstChild("Root")
		local body = if root then root:FindFirstChild("Body") else nil
		if root and root:IsA("Bone") and body and body:IsA("Bone") then
			root.CFrame *= CFrame.new(0, -500, 0)
			body.CFrame = CFrame.new(0, 500 - FLY_DROP, 0) * body.CFrame
		end
	end

	local reach = REACH[kind]
	if reach then
		local box = cardPart("Reach", reach.Size, pivot * CFrame.new(reach.At), STONE, Enum.Material.Plastic)
		box.Transparency = 1
		box.CastShadow = false
		box.Parent = model
	end

	return model
end

-- A copy of the Mandrake's model posed for card `kind` (BogCore.CARDS), framed on the box its pieces fill (its
-- skinned mesh's own box does not follow the bones: GunPicture passes over a part named Unframed).
local function posedPod(kind: string, source: Model): Model
	local model = source:Clone()
	local pose = BogCore.CARDS[kind]
	local mesh = model:FindFirstChildWhichIsA("MeshPart", true)
	if not pose or not mesh then return model end
	for _, bone in mesh:GetDescendants() do
		local turn = if bone:IsA("Bone") then (pose :: any)[bone.Name] else nil
		if turn then
			(bone :: Bone).CFrame *= turn
		end
	end
	mesh.Name = "Unframed"

	local box = pose.Box
	local reach = cardPart("Reach", box.Size, model:GetPivot() * CFrame.new(box.At), STONE, Enum.Material.Plastic)
	reach.Transparency = 1
	reach.CastShadow = false
	reach.Parent = model
	return model
end

local AbilityPicture = {}

local pictures: { [string]: GunPicture.TPicture | false } = {}

-- Whether `kind` (an ability's or a passive's) is drawn as a scene of its class's models (AbilityScenes) rather than
-- one model or its icon, which a box sized for an icon would draw too small.
function AbilityPicture.HasScene(kind: string): boolean
	return AbilityScenes.VIEWS[kind] ~= nil
end

-- How `kind`'s model or scene is looked at, or nil for a kind drawn as its icon.
local function viewOf(kind: string): { [string]: number }?
	return VIEWS[kind] or AbilityScenes.VIEWS[kind]
end

-- How much bigger than its box `kind`'s picture is drawn (its view's Zoom).
function AbilityPicture.Zoom(kind: string): number
	local view = viewOf(kind)
	return if view and view.Zoom then view.Zoom else 1
end

-- The picture of the model of ability `kind`, or nil when the place has none.
local function pictureOf(kind: string): GunPicture.TPicture?
	local cached = pictures[kind]
	if cached ~= nil then return cached or nil end

	local models = ReplicatedStorage:FindFirstChild("Models")
	local owned = CLASS_MODELS[kind]
	local folder = if models then models:FindFirstChild(if owned then owned[1] else "Abilities") else nil
	local model = if AbilityPicture.HasScene(kind)
		then AbilityScenes.Build(kind)
		elseif folder then folder:FindFirstChild(if owned then owned[2] else kind)
		else nil
	local view = viewOf(kind)
	local picture: GunPicture.TPicture | false = false
	if model and model:IsA("Model") and GargoyleCore.CARDS[kind] then model = posedStatue(kind, model) end
	if model and model:IsA("Model") and (BogCore.CARDS :: any)[kind] then model = posedPod(kind, model) end
	if model and model:IsA("Model") and view then picture = GunPicture.FromModel(model, view.Yaw, view.Pitch) end

	pictures[kind] = picture
	return picture or nil
end

-- The picture of `avatar` (a body in the doll's pose), looked at from its front (a character faces down its root's -Z) and from the side
-- of its right arm, the one that waves (AvatarPose), so the head never hides it.
local function avatarPicture(avatar: Model): GunPicture.TPicture?
	local root = avatar:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return nil end

	local view = VIEWS.Decoy
	local frame = root.CFrame.Rotation
		* CFrame.Angles(0, math.pi - math.rad(view.Yaw), 0)
		* CFrame.Angles(-math.rad(view.Pitch), 0, 0)
	return { Model = avatar, Origin = avatar:GetBoundingBox().Position, Barrel = frame.XVector, Up = frame.YVector }
end

-- Ability `kind`'s card picture rendered (`spec.Icon`, TAbility.Icon), drawn where Build draws its model: the
-- render holds what spills past the box at the kind's zoom, so it is drawn that much bigger. `spec` holds sources,
-- each optional: Rotation, Transparency and Scale, as Build's. `props` are the box's own.
function AbilityPicture.Icon(kind: string, spec: { [string]: any }, props: { [any]: any }): ImageLabel
	local zoom = AbilityPicture.Zoom(kind)
	return Components.Picture(spec.Icon, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Rotation = if spec.Rotation then derive(spec.Rotation) else 0,
		ImageTransparency = spec.Transparency,
		create("UIScale")({
			Scale = if spec.Scale
				then derive(function(): number
					return zoom * spec.Scale()
				end)
				else zoom,
		}),
		props,
	})
end

-- Ability `kind`'s picture drawn live. `spec` holds sources, each optional: Rotation (a turn in the card's plane, deg),
-- Transparency, Scale and Turn (the camera swung round a model this many degrees, so a pick shows its depth; nothing
-- on an icon); Drop, how far a model is lowered in its box (a share of it, as drawn: a card has more room under its
-- picture's middle than over it, where its lit edge is); and Icon, the EIcons name drawn when the kind has no model.
-- `doll` is a source of the body drawn for the Decoy (a body in the doll's pose). `props` are the box's own (its place
-- and size: the picture is fitted to it).
function AbilityPicture.Build(
	kind: string,
	spec: { [string]: any },
	doll: (() -> Model?)?,
	props: { [any]: any }
): GuiObject
	local picture = pictureOf(kind)
	local view = viewOf(kind)
	-- Derived, so the frames a gesture is not running write nothing: a screen's clock may tick for other things, and
	-- these hold one value at rest.
	local rotation = if spec.Rotation then derive(spec.Rotation) else 0
	local yaw = if spec.Turn then derive(spec.Turn) else nil
	local zoom = if picture and view and view.Zoom then view.Zoom else 1
	local scale = if spec.Scale
		then derive(function(): number
			return zoom * spec.Scale()
		end)
		else zoom

	if not picture and spec.Icon then return AbilityPicture.Icon(kind, spec, props) end

	return GunPicture.Build(function()
		local copy = if doll and kind == "Decoy" then doll() else nil
		return (if copy then avatarPicture(copy) else nil) or picture
	end, {
		Lean = if view then view.Lean else 0,
		Rotation = rotation,
		Yaw = yaw,
		-- Through the zoom's UIScale, which grows the drop with the picture.
		Drop = if spec.Drop then spec.Drop / zoom else nil,
		Transparency = spec.Transparency,
		Ambient = GunPicture.FLAT_AMBIENT,
		Light = GunPicture.FLAT_LIGHT,
	}, {
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		create("UIScale")({ Scale = scale }),
		props,
	})
end

return table.freeze(AbilityPicture)
