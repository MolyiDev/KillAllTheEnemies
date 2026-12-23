-- The trader robot's stall as it stands in the world (StallController): the robot behind its counter, the two side
-- stands, the Mythic Chest over its hole, the shredder and its ring. Each piece is the model of its name in
-- ReplicatedStorage.Models.Stall (the Stand twice) when there is one, its pivot its foot's middle and its front along
-- its LookVector; until the models are in, a stand-in of its size in the robot's colours. The robot and the chest are
-- rigs their own clips move (Rig): nothing here lifts them. The stands rise out of the floor when the robot conducts
-- them up, each price plate stands up on its hinge as its price comes on, the hole bursts open for the chest, the
-- robot's thruster burns and its signs fly beside its head. Plain functions over the pieces they build: no state of
-- their own.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local fxBudget = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fxBudget)
local houseFire = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.houseFire)
local chestHoleFx = require(script.Parent.Parent.Parent.Utils.chestHoleFx)
local Clips = require(script.Parent.Clips)
local Rig = require(script.Parent.Rig)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Signs = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace.Signs)

local EPieces = StallCore.EPieces
local EStands = StallCore.EStands
local Layout = StallCore.Layout
local UP = Vector3.yAxis
local PARKED = CFrame.new(0, -500, 0)

local Colors = table.freeze({
	Navy = Color3.fromRGB(34, 42, 82),
	Panel = Color3.fromRGB(222, 226, 234),
	Gold = Color3.fromRGB(236, 186, 72),
	Thrust = Color3.fromRGB(70, 140, 255),
	Crimson = Color3.fromRGB(122, 18, 30),
	Ember = Color3.fromRGB(255, 92, 40),
	Screen = Color3.fromRGB(8, 14, 24),
})

-- The robot's thruster: the house fire painted the blue of its flame (a white-hot heart cooling through cyan to a
-- deep blue while still solid), and its dark twin.
local JET_RAMP = ColorSequence.new({
	ColorSequenceKeypoint.new(0, Color3.fromRGB(240, 252, 255)),
	ColorSequenceKeypoint.new(0.08, Color3.fromRGB(150, 236, 255)),
	ColorSequenceKeypoint.new(0.25, Color3.fromRGB(70, 190, 255)),
	ColorSequenceKeypoint.new(0.5, Color3.fromRGB(46, 120, 240)),
	ColorSequenceKeypoint.new(0.8, Color3.fromRGB(34, 64, 190)),
	ColorSequenceKeypoint.new(1, Color3.fromRGB(26, 34, 120)),
})
local JET_SHADE = ColorSequence.new(Color3.fromRGB(28, 40, 120), Color3.fromRGB(16, 18, 60))

-- The robot's rig (Assets/models/TraderRobot/export_robot/manifest.json): each jointed part's parent, the lit parts'
-- bones, and where the Root hangs from its Heart (the waist ring, over the thruster bell's mouth).
local ROBOT_JOINTS = table.freeze({
	Thruster = "Root",
	BowTie = "Root",
	Head = "Root",
	Cap = "Head",
	PauldronL = "Root",
	PauldronR = "Root",
	UpperArmL = "Root",
	ForearmL = "UpperArmL",
	HandL = "ForearmL",
	IndexL = "HandL",
	IndexTipL = "IndexL",
	MiddleL = "HandL",
	MiddleTipL = "MiddleL",
	LittleL = "HandL",
	LittleTipL = "LittleL",
	ThumbL = "HandL",
	ThumbTipL = "ThumbL",
	UpperArmR = "Root",
	ForearmR = "UpperArmR",
	HandR = "ForearmR",
	IndexR = "HandR",
	IndexTipR = "IndexR",
	MiddleR = "HandR",
	MiddleTipR = "MiddleR",
	LittleR = "HandR",
	LittleTipR = "LittleR",
	ThumbR = "HandR",
	ThumbTipR = "ThumbR",
})
local ROBOT_WELDS = table.freeze({
	Windows = "Thruster",
	Thrust = "Thruster",
	StripL = "ForearmL",
	StripR = "ForearmR",
	EarLights = "Head",
	Screen = "Head",
	CapLight = "Cap",
})
local ROBOT_HANG = Vector3.new(0, 2.05, 0)
-- The chest's (Assets/models/Events/MythicChest/rig.json): its Body hung from its Heart at the box's middle.
local CHEST_JOINTS = table.freeze({
	Lid = "Body",
	Lock = "Lid",
	HandleL = "Body",
	HandleR = "Body",
	Loot = "Body",
	WingL = "Body",
	Finger1L = "WingL",
	Finger2L = "WingL",
	Finger3L = "WingL",
	Finger4L = "WingL",
	WingR = "Body",
	Finger1R = "WingR",
	Finger2R = "WingR",
	Finger3R = "WingR",
	Finger4R = "WingR",
})
local CHEST_HANG = Vector3.new(0, 2.9, 0)

local Tune = table.freeze({
	-- The stands rise out of the floor RISE studs over STAND seconds (a taller piece from as far under as it is tall,
	-- DEEPER more: the shredder's hopper rim stood on the floor through the whole rest), overshooting by POP; at the end
	-- they sink back over SINK seconds.
	STAND = 0.5,
	RISE = 4,
	DEEPER = 0.3,
	POP = 0.3,
	SINK = 0.45,
	-- Its light: a soft glow, never a full disc (VFX.md 86).
	CHEST_LIGHT = 0.35,
	CHEST_RANGE = 16,
	THRUST_LIGHT = 0.3,
	THRUST_RANGE = 14,
	-- The thruster's fire: JET pixels a second at rest, JET_HARD more at full power (a climb or a hard brake), its
	-- pixels this big and fast; the light's brightness grows with it to THRUST_LIGHT_HARD.
	JET = 40,
	JET_HARD = 110,
	JET_FIRE = table.freeze({
		Size = 1.1,
		Life = NumberRange.new(0.22, 0.4),
		Speed = NumberRange.new(10, 17),
		Spread = 11,
		Direction = Enum.NormalId.Bottom,
		Rise = 6,
		Drag = 3,
	}),
	THRUST_LIGHT_HARD = 0.6,
	-- The sell ring: its picture's px, and how it breathes (transparency of its edge); its wash is RING_WASH opaque,
	-- both coming up with the shredder.
	RING_PX = 256,
	RING_EDGE = 14,
	RING_BREATH_HZ = 0.8,
	RING_WASH = 0.14,
	-- The hole (ReplicatedStorage.Models.Stall.ChestHole, shown in the map's shaft while its lid is hidden): each slab
	-- bursts up out of the floor from SLAB_SINK studs under it, flat, to its own throw over SLAB_BURST seconds,
	-- overshooting by SLAB_POP, the ring's slabs up to SLAB_STAGGER apart; at the end each falls back flat and sinks
	-- over SLAB_FALL. The lava heaves up from LAVA_DEEP under its place over LAVA_RISE seconds, then breathes LAVA_HEAVE
	-- studs at LAVA_HZ.
	SLAB_SINK = 1.6,
	SLAB_BURST = 0.3,
	SLAB_POP = 0.1,
	SLAB_STAGGER = 0.14,
	SLAB_FALL = 0.3,
	LAVA_DEEP = 2.2,
	LAVA_RISE = 0.7,
	LAVA_HEAVE = 0.08,
	LAVA_HZ = 0.6,
	LAVA_STEP = 0.02,
	-- A rumble with no burst this long after it was due is let go; the floor's colour where a map has no lid.
	RUMBLE_SLACK = 1,
	FLOOR = Color3.fromRGB(196, 172, 128),
	-- The client-only wall round the chest's open hole: HOLE_HALF studs out from its middle (Fossil Dig's shaft is 16
	-- across), WALL_HIGH tall.
	HOLE_HALF = 8.4,
	WALL_HIGH = 6,
	-- The rollers' turn while the shredder grinds (rad a second), and the hopper's shudder (studs) as it bites. Its
	-- kick as its Gold comes out: squatting KICK_SQUAT studs over KICK_DOWN, then up KICK_POP over it and settling,
	-- all over KICK seconds.
	GRIND_SPIN = 18,
	GRIND_SHAKE = 0.09,
	KICK = 0.42,
	KICK_DOWN = 0.07,
	KICK_SQUAT = 0.22,
	KICK_POP = 0.14,
	-- A price plate (the stands' Tag<pad>, hinged at its foot, modelled tipped back TAG_MODEL degrees): flat on the deck
	-- (TAG_FLAT) until its price comes on, then stood up to TAG_SHOWN over TAG_UP seconds with an overshoot, and laid
	-- flat again over TAG_DOWN when its good sells out or goes. Written in steps of TAG_STEP degrees.
	TAG_MODEL = 60,
	TAG_SHOWN = 28,
	TAG_FLAT = 90,
	TAG_UP = 0.34,
	TAG_DOWN = 0.16,
	TAG_STEP = 0.5,
	-- The good's name's board on a plate's face (the stands' price faces, manifest `price_face` 1.69 x 0.45, in its gold
	-- frame): BOARD studs, BOARD_OUT off the face; each plate's face middle on its stand's frame at rest (the stands'
	-- manifest `prices`: x is the pad's).
	BOARD = Vector2.new(2, 0.62),
	BOARD_OUT = 0.03,
	PRICE = Vector3.new(0, 3.21, -1.7979),
	-- The potion table's, on each pad's own side of it.
	TABLE_PRICE = Vector3.new(0, 2.56, -2.9079),
	-- The sign beside the robot's head: its middle on the Head's frame (its right, up, toward its front), each cube
	-- this share of the sign's pitch, its cubes parked out of sight when none is up.
	SIGN_AT = Vector3.new(3.4, 1.6, -1.2),
	CUBE = 0.9,
})
local Pieces = {}

Pieces.Tune = Tune

-- One placed model and its frame on the floor. It rides one part (a thing of many parts is placed by its heart alone,
-- every other part welded to it): Root, Offset from the model's pivot.
export type TPlaced = {
	Model: Model,
	Frame: CFrame,
	Root: BasePart,
	Offset: CFrame,
	-- The frame last written: nothing is written while it stands still.
	Written: CFrame?,
}

-- A good's plate: its hinge Weld (nil on a stand-in), the board its good's name is lettered on (Goods). Its price
-- stands over the good.
export type TTag = {
	Hinge: Weld?,
	Joint: CFrame,
	Board: BasePart,
	IsUp: boolean,
	-- Its angle back from standing (degrees) as it started its last move, when, and as last written.
	From: number,
	MovedAt: number,
	Angle: number,
}

export type TStand = TPlaced & {
	Tags: { TTag },
	-- How far under the floor it stands until it rises (studs).
	Depth: number,
	-- When it began to rise, and to sink (the stall's clock), nil until then.
	RiseAt: number?,
	SinkAt: number?,
}

export type TRobot = {
	Model: Model,
	Frame: CFrame,
	Rig: Rig.TRig?,
	-- What its face (GooberFace) is drawn in, and the part it is on.
	Screen: SurfaceGui,
	Head: BasePart,
	-- Its thruster's fire (nil on a stand-in), the light under it, and the pixels owed to the next frame.
	Flame: Attachment?,
	Jet: ParticleEmitter?,
	JetShade: ParticleEmitter?,
	JetOwed: number,
	Light: PointLight,
	-- The sign's cubes, and whether they were drawn last frame.
	Cubes: { BasePart },
	IsSignUp: boolean,
}

export type TChest = {
	Model: Model,
	Frame: CFrame,
	Rig: Rig.TRig?,
	-- Where its mouth is on its body (for its effects), and its light (its ember's glow: ChestShow breathes it).
	Body: BasePart,
	Light: PointLight,
}

export type TShredder = TStand & {
	-- Each roller's Weld to the heart, turned by its C1.
	Spins: { Weld },
	GrindUntil: number,
	-- When it last kicked (its Gold pouring out): a squat and a pop up.
	KickAt: number,
	-- The rollers' turn (rad): their teeth repeat every third of one.
	Turn: number,
}

-- A slab of the hole: turned about its hinge (its model's Joint) from flat (0) to its own throw (1).
export type TSlab = {
	Part: BasePart,
	Flat: CFrame,
	Throw: number,
	Offset: CFrame,
	Delay: number,
	-- The (throw share, sink) last written: nothing is written while it stands still.
	Written: Vector2?,
}

export type THole = {
	Model: Model,
	Slabs: { TSlab },
	Lava: BasePart?,
	LavaRest: CFrame,
	LavaWritten: number,
	IsShown: boolean,
}

export type TPieces = {
	Folder: Folder,
	Frames: { CFrame },
	Robot: TRobot,
	Counter: TStand,
	Cards: TStand,
	Abilities: TStand,
	Potions: TStand,
	Shredder: TShredder,
	Chest: TChest?,
	Ring: BasePart,
	RingStroke: UIStroke,
	RingEdge: number,
	RingWash: Frame,
	RingWashShown: number,
	-- The map's lid over the chest's hole (Workspace.Arena's StallHole), and the walls kept round it while it is open.
	Lid: BasePart?,
	Walls: { BasePart },
	-- The hole the chest comes up out of, shown in the map's shaft while the lid is hidden; nil on a map with no shaft.
	Hole: THole?,
	-- When the hole last opened and began to close (the stall's clock); open between the two. A rumble before it
	-- bursts is let go if no burst has come by RumbleUntil (the stall packed up first).
	HoleOpenAt: number?,
	HoleCloseAt: number?,
	RumbleUntil: number?,
}

local function part(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local made = Instance.new("Part")
	made.Name = name
	made.Size = size
	made.Color = color
	made.Material = Enum.Material.SmoothPlastic
	made.Anchored = true
	made.CanCollide = false
	made.CanQuery = false
	made.CanTouch = false
	made.CastShadow = false
	made.TopSurface = Enum.SurfaceType.Smooth
	made.BottomSurface = Enum.SurfaceType.Smooth
	made.Parent = parent
	return made
end

-- A part placed `offset` from the model's foot (studs, its frame: x right, y up, z toward its back).
local function piece(model: Model, name: string, size: Vector3, color: Color3, offset: CFrame): Part
	local made = part(name, size, color, model)
	made.CFrame = (model.WorldPivot * offset) :: CFrame
	return made
end

local function newModel(name: string, frame: CFrame, parent: Instance): Model
	local model = Instance.new("Model")
	model.Name = name
	model.WorldPivot = frame
	model.Parent = parent
	return model
end

-- The model named `name` in ReplicatedStorage.Models.Stall, cloned at `frame` into `parent` (none: kept out of the
-- world); nil without one. Each is built standing about the origin at its foot (its build script's), so its parts are
-- carried from there: a stored pivot can come back turned (a PrimaryPart's PivotOffset after the put scripts' round
-- trip laid the hole on its side).
local function template(name: string, frame: CFrame, parent: Instance?): Model?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local stall = if models then models:FindFirstChild("Stall") else nil
	local found = if stall then stall:FindFirstChild(name) else nil
	if not found or not found:IsA("Model") then return nil end
	local copy = found:Clone()
	copy.PrimaryPart = nil
	for _, descendant in copy:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.CFrame = frame * descendant.CFrame
			descendant.Anchored = true
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end
	copy.WorldPivot = frame
	copy.Parent = parent
	return copy
end

-- A stand-in stand of `size` (the counter's or a side stand's), navy with a white front and a gold band.
local function standIn(name: string, size: Vector3, frame: CFrame, parent: Instance): Model
	local model = newModel(name, frame, parent)
	local deck = size.Y
	piece(model, "Body", Vector3.new(size.X, deck - 0.3, size.Z), Colors.Navy, CFrame.new(0, (deck - 0.3) / 2, 0))
	piece(
		model,
		"Front",
		Vector3.new(size.X - 0.6, deck - 0.9, 0.1),
		Colors.Panel,
		CFrame.new(0, deck / 2, -size.Z / 2)
	)
	piece(model, "Band", Vector3.new(size.X + 0.1, 0.3, size.Z + 0.1), Colors.Gold, CFrame.new(0, deck - 0.15, 0))
	return model
end

-- `model` made to ride `root` (its PrimaryPart, or its biggest part): every other part welded to it and let go.
local function placed(model: Model, frame: CFrame, root: BasePart?): TPlaced
	local heart = root or model.PrimaryPart
	if not heart then
		local most = -1
		for _, one in model:GetDescendants() do
			if not one:IsA("BasePart") then continue end
			local volume = one.Size.X * one.Size.Y * one.Size.Z
			if volume > most then
				heart, most = one, volume
			end
		end
	end
	local rootPart = heart :: BasePart
	-- The parts a joint of the model's own already holds (a rig's Motor6Ds, a plate's hinge).
	local jointed: { [Instance]: true } = {}
	for _, joint in model:GetDescendants() do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			local held = (joint :: any).Part1
			if held then jointed[held] = true end
		end
	end
	for _, one in model:GetDescendants() do
		if not one:IsA("BasePart") or one == rootPart then continue end
		if not jointed[one] then
			local weld = Instance.new("WeldConstraint")
			weld.Part0, weld.Part1 = rootPart, one
			weld.Parent = one
		end
		one.Anchored = false
	end
	rootPart.Anchored = true
	return {
		Model = model,
		Frame = frame,
		Root = rootPart,
		Offset = frame:ToObjectSpace(rootPart.CFrame),
		Written = frame,
	}
end

-- How far under the floor at `frame` the stand `model` (standing at `frame` now) hides whole.
local function depthOf(model: Model, frame: CFrame): number
	local box, size = model:GetBoundingBox()
	local top = box.Position.Y + size.Y / 2 - frame.Position.Y
	return math.max(Tune.RISE, top + Tune.DEEPER)
end

-- Out of sight under the floor at once, until it rises: never a frame standing where it was built.
local function sinkNow(one: TStand)
	one.Root.CFrame = (one.Frame - UP * one.Depth) * one.Offset
	one.Written = nil
end

-- A plate's hinge: `tag` turned about its Joint on a Weld to `root` (only its C1 is written), and the board its words
-- go on, lying on its face (`faceAt`), riding it.
local function newTag(root: BasePart, tag: BasePart?, faceAt: CFrame, folder: Instance): TTag
	local board = part("NameBoard", Vector3.new(Tune.BOARD.X, Tune.BOARD.Y, 0.04), Color3.new(), folder)
	board.Transparency = 1
	board.CFrame = faceAt * CFrame.new(0, 0, -Tune.BOARD_OUT)
	local joint = if tag then tag:FindFirstChild("Joint") else nil
	local hinge: Weld? = nil
	local jointFrame = CFrame.identity
	if tag and joint and joint:IsA("Attachment") then
		jointFrame = joint.CFrame
		local made = Instance.new("Weld")
		made.Name = "Hinge"
		made.Part0, made.Part1 = root, tag
		made.C0 = root.CFrame:ToObjectSpace(joint.WorldCFrame)
		made.C1 = jointFrame
		made.Parent = tag
		hinge = made
	end
	local holder = tag or root
	local ride = Instance.new("Weld")
	ride.Part0, ride.Part1 = holder, board
	ride.C0 = holder.CFrame:ToObjectSpace(board.CFrame)
	ride.Parent = board
	board.Anchored = false
	return {
		Hinge = hinge,
		Joint = jointFrame,
		Board = board,
		IsUp = false,
		From = Tune.TAG_MODEL,
		MovedAt = -math.huge,
		Angle = Tune.TAG_MODEL,
	}
end

-- A stand (`kind` Counter or Stand) at `frames[index]`, with a plate a pad, sunk under the floor until it rises.
local function newStand(name: string, kind: string, frame: CFrame, size: Vector3, stand: number, folder: Folder): TStand
	local model = template(kind, frame, folder) or standIn(name, size, frame, folder)
	model.Name = name
	-- Each plate's face at rest: tipped back TAG_MODEL degrees, its front toward the shoppers.
	local tags: { TTag } = {}
	local hearts: { BasePart } = {}
	for _, child in model:GetDescendants() do
		if child:IsA("BasePart") then table.insert(hearts, child) end
	end
	-- The heart first, so each hinge can be made on it before the rest is welded.
	local heart = model.PrimaryPart
	if not heart then
		local most = -1
		for _, one in hearts do
			if string.match(one.Name, "^Tag%d+$") then continue end
			local volume = one.Size.X * one.Size.Y * one.Size.Z
			if volume > most then
				heart, most = one, volume
			end
		end
	end
	local root = heart :: BasePart
	for pad = 1, StallCore.PADS[stand] do
		local isTable = stand == EStands.Potions
		local price = if isTable then Tune.TABLE_PRICE else Tune.PRICE
		local along = if isTable then 0 else StallCore.PadFrame(stand, pad).X
		local faceAt = frame
			* StallCore.PadTurn(stand, pad)
			* CFrame.new(along, price.Y, price.Z)
			* CFrame.Angles(math.rad(Tune.TAG_MODEL), 0, 0)
		local plate = model:FindFirstChild(`Tag{pad}`)
		tags[pad] = newTag(root, if plate and plate:IsA("BasePart") then plate else nil, faceAt, model)
	end
	local made = placed(model, frame, root) :: TStand
	made.Tags = tags
	made.Depth = depthOf(model, frame)
	made.RiseAt = nil
	made.SinkAt = nil
	sinkNow(made)
	return made
end

-- The robot's thruster fire on its Flame attachment: the blue house fire and its dark twin.
local function newJet(flame: Attachment): (ParticleEmitter, ParticleEmitter)
	local jet = Instance.new("ParticleEmitter")
	jet.Name = "Jet"
	jet.Enabled = false
	local fire = table.clone(Tune.JET_FIRE) :: any
	fire.Colors = JET_RAMP
	houseFire.Tongue(jet, fire)
	jet.Parent = flame
	local shade = Instance.new("ParticleEmitter")
	shade.Name = "JetShade"
	shade.Enabled = false
	fire.Shades = JET_SHADE
	houseFire.Shade(shade, fire)
	shade.Color = JET_SHADE
	shade.Parent = flame
	return jet, shade
end

local function newRobot(frame: CFrame, parent: Instance): TRobot
	local copy = template("TraderRobot", frame, parent)
	local rig = if copy then Rig.New(copy, "Root", ROBOT_HANG, ROBOT_JOINTS, ROBOT_WELDS, Clips.Robot) else nil
	local model = copy or newModel("TraderRobot", frame, parent)
	local head: BasePart
	local screenPart: BasePart
	if copy and rig then
		head = rig.Parts.Head
		screenPart = rig.Parts.Screen or head
	else
		local built = model
		piece(built, "Bell", Vector3.new(1.6, 1, 1.6), Colors.Navy, CFrame.new(0, 0.5, 0))
		piece(built, "Jacket", Vector3.new(3.4, 3.4, 2.4), Colors.Navy, CFrame.new(0, 2.9, 0))
		piece(built, "Shirt", Vector3.new(1.3, 2.4, 0.1), Colors.Panel, CFrame.new(0, 3.2, -1.22))
		piece(built, "BowTie", Vector3.new(0.9, 0.35, 0.2), Colors.Gold, CFrame.new(0, 4.25, -1.3))
		head = piece(built, "Head", Vector3.new(2.8, 2.1, 2.3), Colors.Panel, CFrame.new(0, 5.85, 0))
		screenPart = piece(built, "Screen", Vector3.new(2.3, 1.6, 0.06), Colors.Screen, CFrame.new(0, 5.85, -1.16))
		placed(built, frame)
	end

	local screen = Instance.new("SurfaceGui")
	screen.Name = "GooberScreen"
	screen.Face = Enum.NormalId.Front
	screen.Adornee = screenPart
	screen.LightInfluence = 0
	screen.Brightness = 1.6
	screen.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	screen.CanvasSize = Vector2.new(260, 180)
	screen.ResetOnSpawn = false
	screen.Parent = model

	local flameAt = if rig and rig.Parts.Thrust then rig.Parts.Thrust:FindFirstChild("Flame") else nil
	local light = Instance.new("PointLight")
	light.Color = Colors.Thrust
	light.Brightness = Tune.THRUST_LIGHT
	light.Range = Tune.THRUST_RANGE
	light.Shadows = false
	local jet, shade = nil, nil
	if flameAt and flameAt:IsA("Attachment") then
		light.Parent = flameAt
		jet, shade = newJet(flameAt)
	else
		local at = Instance.new("Attachment")
		at.Parent = head
		at.WorldPosition = frame.Position
		light.Parent = at
	end

	local cubes: { BasePart } = table.create(Signs.CUBES)
	for index = 1, Signs.CUBES do
		local cube = part(`SignCube{index}`, Vector3.one * Signs.PITCH * Tune.CUBE, Color3.new(1, 1, 1), parent)
		cube.Material = Enum.Material.Neon
		cube.CFrame = PARKED
		cubes[index] = cube
	end

	return {
		Model = model,
		Frame = frame,
		Rig = rig,
		Screen = screen,
		Head = head,
		Flame = if flameAt and flameAt:IsA("Attachment") then flameAt else nil,
		Jet = jet,
		JetShade = shade,
		JetOwed = 0,
		Light = light,
		Cubes = cubes,
		IsSignUp = false,
	}
end

local function newChest(frame: CFrame, parent: Instance): TChest
	local copy = template("MythicChest", frame, parent)
	local rig = if copy then Rig.New(copy, "Body", CHEST_HANG, CHEST_JOINTS, {}, Clips.Chest) else nil
	local model = copy or newModel("MythicChest", frame, parent)
	local body: BasePart
	if copy and rig then
		body = rig.Parts.Body
	else
		local built = model
		body = piece(built, "Body", Vector3.new(3.4, 1.7, 2.4), Colors.Crimson, CFrame.new(0, 0.85, 0))
		piece(built, "Lid", Vector3.new(3.5, 0.7, 2.5), Color3.fromRGB(70, 10, 20), CFrame.new(0, 2.05, 0))
		piece(built, "Lock", Vector3.new(0.6, 0.7, 0.2), Colors.Gold, CFrame.new(0, 1.5, -1.3))
		placed(built, frame)
	end
	local light = Instance.new("PointLight")
	light.Color = Colors.Ember
	light.Brightness = Tune.CHEST_LIGHT
	light.Range = Tune.CHEST_RANGE
	light.Shadows = false
	light.Parent = body
	-- Kept down the hole until it rises.
	if rig then Rig.Place(rig, frame - UP * 40) end
	return { Model = model, Frame = frame, Rig = rig, Body = body, Light = light }
end

local function newShredder(frame: CFrame, parent: Folder): TShredder
	local copy = template("Shredder", frame, parent)
	local model = copy or newModel("Shredder", frame, parent)
	local rollers: { BasePart } = {}
	if copy then
		for _, name in { "RollerFront", "RollerBack" } do
			local roller = copy:FindFirstChild(name, true)
			if roller and roller:IsA("BasePart") then table.insert(rollers, roller) end
		end
	else
		local built = model
		local size = Layout.SHREDDER_SIZE
		piece(built, "Body", Vector3.new(size.X, 3, size.X), Colors.Navy, CFrame.new(0, 1.5, 0))
		piece(built, "Hopper", Vector3.new(size.X + 0.2, 1.2, size.X + 0.2), Colors.Panel, CFrame.new(0, 3.6, 0))
		piece(built, "Chute", Vector3.new(1.8, 0.8, 0.6), Colors.Gold, CFrame.new(0, 0.6, -size.X / 2 - 0.2))
		for index, z in { 0.6, -0.6 } do
			local roller = piece(
				built,
				if index == 1 then "RollerFront" else "RollerBack",
				Vector3.new(3, 0.9, 0.9),
				Color3.fromRGB(90, 96, 110),
				CFrame.new(0, 3.3, z)
			)
			roller.Shape = Enum.PartType.Cylinder
			table.insert(rollers, roller)
		end
	end
	local depth = depthOf(model, frame)
	local made = placed(model, frame) :: TShredder
	-- Each roller on a Weld of its own to the heart, turned by its C1 (free to write), never moved part by part.
	local spins: { Weld } = {}
	for _, roller in rollers do
		local constraint = roller:FindFirstChildWhichIsA("WeldConstraint")
		if constraint then constraint:Destroy() end
		local spin = Instance.new("Weld")
		spin.Name = "Spin"
		spin.Part0, spin.Part1 = made.Root, roller
		spin.C0 = made.Root.CFrame:ToObjectSpace(roller.CFrame)
		spin.Parent = roller
		table.insert(spins, spin)
	end
	made.Tags = {}
	made.Depth = depth
	made.RiseAt = nil
	made.SinkAt = nil
	made.Spins = spins
	made.GrindUntil = 0
	made.KickAt = -math.huge
	made.Turn = 0
	sinkNow(made)
	return made
end

-- The ring on the floor a seller stands in: one picture, a gold edge round a faint wash, on a flat part.
local function newRing(frame: CFrame, parent: Instance): (BasePart, UIStroke, Frame)
	local across = 2 * StallCore.Tune.SELL_RING
	local ring = part("SellRing", Vector3.new(across, 0.05, across), Colors.Gold, parent)
	ring.Transparency = 1
	ring.CFrame = frame + UP * 0.06
	local gui = Instance.new("SurfaceGui")
	gui.Face = Enum.NormalId.Top
	gui.Adornee = ring
	gui.LightInfluence = 0
	gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
	gui.CanvasSize = Vector2.new(Tune.RING_PX, Tune.RING_PX)
	gui.ResetOnSpawn = false
	gui.Parent = ring
	local disc = Instance.new("Frame")
	disc.Name = "Ring"
	disc.Size = UDim2.new(1, -Tune.RING_EDGE, 1, -Tune.RING_EDGE)
	disc.Position = UDim2.fromScale(0.5, 0.5)
	disc.AnchorPoint = Vector2.new(0.5, 0.5)
	disc.BackgroundColor3 = Colors.Gold
	disc.BackgroundTransparency = 1
	disc.Parent = gui
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.5, 0)
	corner.Parent = disc
	local stroke = Instance.new("UIStroke")
	stroke.Color = Colors.Gold
	stroke.Thickness = Tune.RING_EDGE
	stroke.Transparency = 1
	stroke.Parent = disc
	return ring, stroke, disc
end

-- The map's lid over the chest's hole, nil on a map with none.
local function lidOf(): BasePart?
	local arena = Workspace:FindFirstChild("Arena")
	local hole = if arena then arena:FindFirstChild("StallHole", true) else nil
	local lid = if hole then hole:FindFirstChild("Lid") else nil
	return if lid and lid:IsA("BasePart") then lid else nil
end

-- The hole's model at `frame`, kept out of the world until it opens; nil without the model.
local function newHole(frame: CFrame): THole?
	local model = template("ChestHole", frame, nil)
	if not model then return nil end
	local slabs = {}
	for _, child in model:GetChildren() do
		local joint = child:FindFirstChild("Joint")
		if not child:IsA("BasePart") or child.Name == "Lava" or not joint or not joint:IsA("Attachment") then
			continue
		end
		local hinge = joint.WorldCFrame
		local flat = CFrame.fromMatrix(hinge.Position, hinge.RightVector, UP)
		local up = hinge.UpVector
		local throw = math.atan2(UP:Cross(up):Dot(hinge.RightVector), UP:Dot(up))
		-- round the ring one after another from the slab nearest the hole's front, a little each off its turn
		local out = (hinge.Position - frame.Position) * Vector3.new(1, 0, 1)
		local turn = math.atan2(out:Dot(frame.RightVector), out:Dot(-frame.LookVector)) % (2 * math.pi)
		table.insert(slabs, {
			Part = child,
			Flat = flat,
			Throw = throw,
			Offset = (flat * CFrame.Angles(throw, 0, 0)):ToObjectSpace(child.CFrame),
			Delay = Tune.SLAB_STAGGER * turn / (2 * math.pi),
		})
	end
	local lava = model:FindFirstChild("Lava")
	return {
		Model = model,
		Slabs = slabs,
		Lava = if lava and lava:IsA("BasePart") then lava else nil,
		LavaRest = if lava and lava:IsA("BasePart") then lava.CFrame else CFrame.identity,
		LavaWritten = -1,
		IsShown = false,
	}
end

-- ============================== Public API

-- GOOBER alone at `frame` under `parent`, rigged and lit as at its stall (a scene's: the tutorial's photo). Its sign's
-- cubes are parked under `parent` too.
function Pieces.NewRobot(frame: CFrame, parent: Instance): TRobot
	return newRobot(frame, parent)
end

-- A new Mythic Chest kept down its hole (its Rise brings it up).
function Pieces.NewChest(pieces: TPieces): TChest
	return newChest(pieces.Frames[EPieces.MythicChest], pieces.Folder)
end

-- Every piece at its place in `frames` (StallCore.PIECES' order): the robot (Robot holds it up in the sky until its Arrive
-- brings it down), the stands under the floor (the robot conducts them up), the chest down its hole when it is offered.
function Pieces.New(frames: { CFrame }, hasChest: boolean): TPieces
	local folder = Instance.new("Folder")
	folder.Name = "Stall"
	folder.Parent = Workspace

	local ring, stroke, wash = newRing(frames[EPieces.SellRing], folder)
	local lid = lidOf()
	local robot = newRobot(frames[EPieces.TraderRobot], folder)
	-- Never seen at its stall before its Arrive (Robot) places it: the goods are built over the frames between.
	if robot.Rig then Rig.Place(robot.Rig, PARKED) end
	return {
		Folder = folder,
		Frames = frames,
		Robot = robot,
		Counter = newStand("Counter", "Counter", frames[EPieces.Counter], Layout.COUNTER_SIZE, EStands.Relics, folder),
		Cards = newStand("CardStand", "Stand", frames[EPieces.CardStand], Layout.STAND_SIZE, EStands.Cards, folder),
		Abilities = newStand(
			"AbilityStand",
			"Stand",
			frames[EPieces.AbilityStand],
			Layout.STAND_SIZE,
			EStands.Abilities,
			folder
		),
		Potions = newStand(
			"PotionTable",
			"PotionTable",
			frames[EPieces.PotionTable],
			Layout.TABLE_SIZE,
			EStands.Potions,
			folder
		),
		Shredder = newShredder(frames[EPieces.Shredder], folder),
		Chest = if hasChest then newChest(frames[EPieces.MythicChest], folder) else nil,
		Ring = ring,
		RingStroke = stroke,
		RingEdge = -1,
		RingWash = wash,
		RingWashShown = 1,
		Lid = lid,
		Walls = {},
		-- a map with no shaft (no lid) has nowhere to show the pit
		Hole = if lid then newHole(frames[EPieces.ChestHole]) else nil,
		HoleOpenAt = nil,
		HoleCloseAt = nil,
		RumbleUntil = nil,
	}
end

-- The stand of `stand` (EStands).
function Pieces.StandOf(pieces: TPieces, stand: number): TStand
	if stand == EStands.Relics then return pieces.Counter end
	if stand == EStands.Potions then return pieces.Potions end
	return if stand == EStands.Cards then pieces.Cards else pieces.Abilities
end

-- A stand begins to rise out of the floor at `clock` (once).
function Pieces.Rise(one: TStand, clock: number)
	if one.RiseAt then return end
	one.RiseAt = clock
end

-- Every stand begins to sink at `clock`.
function Pieces.Sink(pieces: TPieces, clock: number)
	for _, one in { pieces.Counter, pieces.Cards, pieces.Abilities, pieces.Potions, pieces.Shredder :: TStand } do
		if one.SinkAt then continue end
		one.SinkAt = clock
		for _, tag in one.Tags do
			if tag.IsUp then
				tag.IsUp, tag.From, tag.MovedAt = false, tag.Angle, clock
			end
		end
	end
end

-- A stand's top middle in the world now (where its rising flash goes).
function Pieces.TopOf(one: TStand): Vector3
	return one.Root.Position + UP * (one.Root.Size.Y / 2)
end

-- Whether every stand is up.
function Pieces.AreUp(pieces: TPieces, clock: number): boolean
	for _, one in { pieces.Counter, pieces.Cards, pieces.Abilities, pieces.Potions } do
		local rise = one.RiseAt
		if not rise or clock - rise < Tune.STAND then return false end
	end
	return true
end

-- Whether the shredder has risen and stands (its ring is lit with it).
function Pieces.IsShredderUp(pieces: TPieces, clock: number): boolean
	local rise = pieces.Shredder.RiseAt
	return rise ~= nil and clock - rise >= Tune.STAND
end

-- Price plate `pad` of `stand` stood up (its price on) or laid flat, from `clock`.
function Pieces.SetTag(pieces: TPieces, stand: number, pad: number, isUp: boolean, clock: number)
	local tag = Pieces.StandOf(pieces, stand).Tags[pad]
	if not tag or tag.IsUp == isUp then return end
	tag.IsUp, tag.From, tag.MovedAt = isUp, tag.Angle, clock
end

-- The board plate `pad` of `stand` letters its good's name on.
function Pieces.BoardOf(pieces: TPieces, stand: number, pad: number): BasePart?
	local tag = Pieces.StandOf(pieces, stand).Tags[pad]
	return if tag then tag.Board else nil
end

-- Where the chest's hole opens (its middle on the floor), and the floor's colour there (the map's lid's).
local function mouthOf(pieces: TPieces): (CFrame, Color3)
	local lid = pieces.Lid
	return pieces.Frames[EPieces.ChestHole], if lid then lid.Color else Tune.FLOOR
end

-- The floor over the chest's hole begins to give at `clock`, `seconds` before it bursts (chestHoleFx's rumble).
function Pieces.RumbleHole(pieces: TPieces, seconds: number, clock: number)
	if pieces.HoleOpenAt then return end
	pieces.RumbleUntil = clock + seconds + Tune.RUMBLE_SLACK
	local mouth, floor = mouthOf(pieces)
	chestHoleFx.Rumble(mouth, floor, seconds)
end

-- The hole bursts open at `clock` (its chest is coming up), or begins to close.
function Pieces.OpenHole(pieces: TPieces, clock: number)
	pieces.HoleOpenAt, pieces.HoleCloseAt, pieces.RumbleUntil = clock, nil, nil
	local mouth, floor = mouthOf(pieces)
	chestHoleFx.Burst(mouth, floor)
end

-- The chest clears the hole's mouth, on its way up or down: fire rushes up after it.
function Pieces.WhooshHole(pieces: TPieces)
	chestHoleFx.Whoosh((mouthOf(pieces)))
end

function Pieces.CloseHole(pieces: TPieces, clock: number)
	if not pieces.HoleOpenAt or pieces.HoleCloseAt then return end
	pieces.HoleCloseAt = clock
	chestHoleFx.Close((mouthOf(pieces)))
end

-- The thruster's fire at `power` (0 hovering, 1 a hard climb or brake) over `dt`; off with 0 and `isOff`. `budgetAt` is
-- where the particle budget takes it to be (nil: at its bell).
function Pieces.Thrust(pieces: TPieces, power: number, dt: number, isOff: boolean?, budgetAt: Vector3?)
	Pieces.ThrustRobot(pieces.Robot, power, dt, isOff, budgetAt)
end

-- The same for a robot of its own (NewRobot).
function Pieces.ThrustRobot(robot: TRobot, power: number, dt: number, isOff: boolean?, budgetAt: Vector3?)
	local light = robot.Light
	local brightness = if isOff
		then 0
		else math.round((Tune.THRUST_LIGHT + (Tune.THRUST_LIGHT_HARD - Tune.THRUST_LIGHT) * power) * 20) / 20
	if light.Brightness ~= brightness then light.Brightness = brightness end
	local jet, shade, flame = robot.Jet, robot.JetShade, robot.Flame
	if isOff or not jet or not shade or not flame then return end
	local due = robot.JetOwed + (Tune.JET + Tune.JET_HARD * power) * dt
	local count = math.floor(due)
	robot.JetOwed = due - count
	if count <= 0 then return end
	local at = budgetAt or flame.WorldPosition
	fxBudget.Emit(jet, count, at)
	if count >= 2 then fxBudget.Emit(shade, count // 2, at) end
end

-- The sign beside the robot's head as `pose` has it (nil: none up), its cubes born from the screen.
function Pieces.DrawSign(pieces: TPieces, pose: Signs.TPose?)
	local robot = pieces.Robot
	local cubes = robot.Cubes
	if not pose then
		if not robot.IsSignUp then return end
		robot.IsSignUp = false
		for _, cube in cubes do
			cube.CFrame = PARKED
		end
		return
	end
	robot.IsSignUp = true
	-- Turned to the shoppers: the sign's right is the robot's left, its depth toward them.
	local frame = robot.Head.CFrame
		* CFrame.new(Tune.SIGN_AT)
		* CFrame.Angles(0, math.pi, 0)
		* CFrame.new(0, pose.Y, 0)
		* CFrame.Angles(0, pose.Yaw, pose.Roll)
	local scale = pose.Scale
	for index, cube in cubes do
		if index > pose.Count then
			cube.CFrame = PARKED
			continue
		end
		local one = pose.Cubes[index]
		local size = Signs.PITCH * Tune.CUBE * one.Scale * scale
		if size < 0.02 then
			cube.CFrame = PARKED
			continue
		end
		local axis = if one.Axis == 1 then Vector3.xAxis elseif one.Axis == 2 then UP else Vector3.zAxis
		cube.Size = Vector3.one * (math.round(size * 50) / 50)
		cube.Color = Color3.fromRGB(one.R, one.G, one.B)
		cube.CFrame = frame
			* CFrame.new(one.X * scale, one.Y * scale, one.Z * scale)
			* CFrame.fromAxisAngle(axis, one.Turn)
	end
end

-- Where the robot's sign is born from: the screen's middle in the sign's own studs.
function Pieces.SignFrom(): { number }
	-- The screen's middle on the Head (the manifest's, 0.025 under it and 1.86 to its front), into the sign's frame
	-- turned half round about up.
	local x, y, z = 0 - Tune.SIGN_AT.X, -0.025 - Tune.SIGN_AT.Y, -1.86 - Tune.SIGN_AT.Z
	return { -x, y, -z }
end

-- A rise out of the floor overshooting by `pop`: 0 under it, 1 in place.
local function popOut(t: number, pop: number): number
	t = math.clamp(t, 0, 1)
	local s = 1.70158 * (1 + pop * 4)
	local u = t - 1
	return 1 + u * u * ((s + 1) * u + s)
end

local function cubicOut(t: number): number
	local u = 1 - math.clamp(t, 0, 1)
	return 1 - u * u * u
end

-- How far a stand has risen (0 under the floor, 1 up) at `clock`.
local function standUp(one: TStand, clock: number): number
	local sink = one.SinkAt
	local rise = one.RiseAt
	if not rise then return 0 end
	local up = popOut((clock - rise) / Tune.STAND, Tune.POP)
	if sink then up = math.min(up, 1 - math.clamp((clock - sink) / Tune.SINK, 0, 1) ^ 2) end
	return up
end

local function write(one: TPlaced, frame: CFrame)
	if one.Written == frame then return end
	one.Written = frame
	one.Root.CFrame = frame * one.Offset
end

-- A plate's angle back from standing (degrees) at `clock`: up with an overshoot, down at speed with a clack.
local function tagAngle(tag: TTag, clock: number): number
	local to = if tag.IsUp then Tune.TAG_SHOWN else Tune.TAG_FLAT
	local t = clock - tag.MovedAt
	if tag.IsUp then
		local u = popOut(t / Tune.TAG_UP, 0.35)
		return tag.From + (to - tag.From) * u
	end
	local u = math.clamp(t / Tune.TAG_DOWN, 0, 1)
	return tag.From + (to - tag.From) * u * u
end

-- The shredder's kick's height (studs) `t` seconds after it began: a quick squat, a pop up past rest, a settle.
local function kickOf(t: number): number
	if t < 0 or t >= Tune.KICK then return 0 end
	if t < Tune.KICK_DOWN then return -Tune.KICK_SQUAT * math.sin(t / Tune.KICK_DOWN * math.pi / 2) end
	local u = (t - Tune.KICK_DOWN) / (Tune.KICK - Tune.KICK_DOWN)
	local swing = math.cos(u * math.pi * 1.5) * (1 - u) * (1 - u)
	return -Tune.KICK_SQUAT * swing + Tune.KICK_POP * math.sin(u * math.pi) * (1 - u)
end

local function stepStand(one: TStand, clock: number, shake: Vector3?)
	local up = standUp(one, clock)
	local frame = one.Frame - UP * (one.Depth * (1 - up))
	write(one, if shake then frame * CFrame.new(shake) else frame)
	for _, tag in one.Tags do
		local hinge = tag.Hinge
		if not hinge then continue end
		-- Flat while its stand is down; written in steps, so a plate at rest is written no more.
		local angle = math.round(tagAngle(tag, clock) / Tune.TAG_STEP) * Tune.TAG_STEP
		if angle == tag.Angle and one.Written then continue end
		tag.Angle = angle
		hinge.C1 = tag.Joint * CFrame.Angles(-math.rad(angle - Tune.TAG_MODEL), 0, 0)
	end
end

-- The walls round the open hole, client-only: nobody walks onto its hidden lid.
local function setWalls(pieces: TPieces, isUp: boolean)
	if isUp == (#pieces.Walls > 0) then return end
	if not isUp then
		for _, wall in pieces.Walls do
			wall:Destroy()
		end
		table.clear(pieces.Walls)
		return
	end
	local at = pieces.Frames[EPieces.ChestHole]
	local half = Tune.HOLE_HALF
	for _, side in
		{ Vector3.new(half, 0, 0), Vector3.new(-half, 0, 0), Vector3.new(0, 0, half), Vector3.new(0, 0, -half) }
	do
		local isAlongX = side.X == 0
		local wall = part(
			"HoleWall",
			if isAlongX then Vector3.new(2 * half, Tune.WALL_HIGH, 0.4) else Vector3.new(0.4, Tune.WALL_HIGH, 2 * half),
			Colors.Navy,
			pieces.Folder
		)
		wall.Transparency = 1
		wall.CanCollide = true
		wall.CFrame = at * CFrame.new(side + UP * Tune.WALL_HIGH / 2)
		table.insert(pieces.Walls, wall)
	end
end

-- The map's lid shown or hidden for this client (LocalTransparencyModifier, as clearView writes map parts).
local function setLid(pieces: TPieces, isOpen: boolean)
	local lid = pieces.Lid
	if not lid then return end
	local wanted = if isOpen then 1 else 0
	if lid.LocalTransparencyModifier ~= wanted then lid.LocalTransparencyModifier = wanted end
	setWalls(pieces, isOpen)
end

-- The hole at `openFor` seconds since it opened (`closeFor`: since its slabs began to fall back), shown while open.
local function stepHole(hole: THole, isOpen: boolean, openFor: number, closeFor: number?, clock: number, folder: Folder)
	if isOpen ~= hole.IsShown then
		hole.IsShown = isOpen
		hole.Model.Parent = if isOpen then folder else nil
	end
	if not isOpen then return end
	for _, slab in hole.Slabs do
		local share, sink
		if closeFor then
			local t = math.clamp(closeFor / Tune.SLAB_FALL, 0, 1)
			share, sink = 1 - t * t, Tune.SLAB_SINK * t * t
		else
			local t = (openFor - slab.Delay) / Tune.SLAB_BURST
			share = popOut(t, Tune.SLAB_POP)
			-- up out of the floor first, thrown on the way
			sink = Tune.SLAB_SINK * (1 - cubicOut(t * 1.6))
		end
		-- a few steps of each, so a slab at rest is never written again
		local key = Vector2.new(math.round(share * 200) / 200, math.round(sink * 200) / 200)
		if slab.Written == key then continue end
		slab.Written = key
		slab.Part.CFrame = (slab.Flat * CFrame.Angles(slab.Throw * key.X, 0, 0) - UP * key.Y) * slab.Offset
	end
	local lava = hole.Lava
	if not lava then return end
	local rise = Tune.LAVA_DEEP * (1 - cubicOut(openFor / Tune.LAVA_RISE))
	local heave = Tune.LAVA_HEAVE * math.sin(clock * 2 * math.pi * Tune.LAVA_HZ)
	local fall = if closeFor then Tune.LAVA_DEEP * math.clamp(closeFor / Tune.SLAB_FALL, 0, 1) else 0
	local under = math.round((rise - heave + fall) / Tune.LAVA_STEP) * Tune.LAVA_STEP
	if under == hole.LavaWritten then return end
	hole.LavaWritten = under
	lava.CFrame = hole.LavaRest - UP * under
end

-- Everything but the rigs (their clips are the controller's) at `clock`.
function Pieces.Step(pieces: TPieces, clock: number, dt: number)
	stepStand(pieces.Counter, clock)
	stepStand(pieces.Cards, clock)
	stepStand(pieces.Abilities, clock)
	stepStand(pieces.Potions, clock)
	local shredder = pieces.Shredder
	local isGrinding = clock < shredder.GrindUntil
	local shake = if isGrinding then Tune.GRIND_SHAKE * math.sin(clock * 97) else 0
	local kick = kickOf(clock - shredder.KickAt)
	local jolt = if isGrinding or kick ~= 0 then Vector3.new(shake, kick, shake * 0.6) else nil
	stepStand(shredder, clock, jolt)
	local ringUp = math.clamp(standUp(shredder, clock), 0, 1)
	local breath = 0.75 + 0.25 * math.sin(clock * 2 * math.pi * Tune.RING_BREATH_HZ)
	local edge = math.round((1 - ringUp * breath) * 20) / 20
	if pieces.RingEdge ~= edge then
		pieces.RingEdge = edge
		pieces.RingStroke.Transparency = edge
	end
	local wash = math.round((1 - Tune.RING_WASH * ringUp) * 50) / 50
	if pieces.RingWashShown ~= wash then
		pieces.RingWashShown = wash
		pieces.RingWash.BackgroundTransparency = wash
	end

	-- The hole is open from its burst until its slabs have fallen back.
	local openAt, closeAt = pieces.HoleOpenAt, pieces.HoleCloseAt
	local isOpen = openAt ~= nil and clock >= openAt and (not closeAt or clock - closeAt < Tune.SLAB_FALL)
	setLid(pieces, isOpen)
	local hole = pieces.Hole
	if hole then
		stepHole(
			hole,
			isOpen,
			if openAt then clock - openAt else 0,
			if closeAt then clock - closeAt else nil,
			clock,
			pieces.Folder
		)
	end
	if openAt and closeAt and not isOpen then
		pieces.HoleOpenAt, pieces.HoleCloseAt = nil, nil
	end
	local rumbleUntil = pieces.RumbleUntil
	if rumbleUntil and clock > rumbleUntil then
		pieces.RumbleUntil = nil
		chestHoleFx.Stop()
	end
	chestHoleFx.Step(dt, TimeCore.TimeScale)

	if isGrinding then
		shredder.Turn = (shredder.Turn + Tune.GRIND_SPIN * dt) % (2 * math.pi / 3)
		-- The two turn toward each other, pulling in from the middle.
		for index, spin in shredder.Spins do
			spin.C1 = CFrame.Angles(if index == 1 then -shredder.Turn else shredder.Turn, 0, 0)
		end
	end
end

function Pieces.Destroy(pieces: TPieces)
	chestHoleFx.Stop()
	setLid(pieces, false)
	if pieces.Hole then pieces.Hole.Model:Destroy() end
	local robot = pieces.Robot
	if robot.Rig then Rig.Destroy(robot.Rig) end
	local chest = pieces.Chest
	if chest and chest.Rig then Rig.Destroy(chest.Rig) end
	pieces.Folder:Destroy()
end

return Pieces
