-- The upgrade pod as drawn (UpgradePickController, and `Assets/effects/upgradepod` films it through this module), built
-- from plain Parts in the stud look until its own model is made: a square drop pod on a studded plinth, four dark
-- pillars carrying a light strip on each outer side in four segments (lit from the bottom up as it powers on), a cap
-- with a gold band and a beacon, a stepped heat shield under it that glows as it falls and cools once down, vents on
-- its plinth, and four doors that fold down outward into ramps. Behind each door is a bay: three hold a card (its
-- SurfaceGui is the controller's) over a pad lit in the card's rarity, the fourth a gold die (the reroll).
--
-- Every piece rides one heart on a Weld, so only the heart is placed (VFX.md "a thing of many parts rides one part");
-- the doors and what stands in the bays swing on Motor6Ds moved by their Transform (never C0 or C1, performance/18).
-- Face k looks out along -Z turned (k - 1) quarter turns, as UpgradesService/Pod's yaw counts them. Colours are
-- written only when they change.
local upgradePodPieces = {}

local UP = Vector3.yAxis

-- Its look: a navy frame, white doors with a gold band, the house gold, and the strips' cyan (the reference pod's
-- power light).
local Palette = table.freeze({
	Frame = Color3.fromRGB(34, 40, 62),
	FrameDark = Color3.fromRGB(24, 28, 44),
	Inner = Color3.fromRGB(20, 22, 32),
	Plinth = Color3.fromRGB(46, 52, 74),
	Door = Color3.fromRGB(226, 230, 238),
	DoorInner = Color3.fromRGB(70, 76, 96),
	Gold = Color3.fromRGB(255, 190, 60),
	GoldDeep = Color3.fromRGB(196, 120, 24),
	Pip = Color3.fromRGB(40, 30, 24),
	StripOff = Color3.fromRGB(26, 40, 56),
	StripOn = Color3.fromRGB(70, 226, 255),
	-- The heat shield and vents, hot (the meteor's fire) to cooled.
	Hot = Color3.fromRGB(255, 146, 36),
	HotPale = Color3.fromRGB(255, 226, 150),
	Cooled = Color3.fromRGB(58, 40, 40),
	-- A window or pad with nothing behind it.
	Dark = Color3.fromRGB(30, 34, 48),
})
upgradePodPieces.Palette = Palette

-- Its sizes, studs about its feet (y up from the floor).
local Size = table.freeze({
	PLINTH = Vector3.new(9.6, 1.2, 9.6),
	PILLAR = Vector3.new(1.6, 10, 1.6),
	-- A pillar's middle, off the pod's on both flat axes.
	CORNER = 3.6,
	CORE = Vector3.new(5.4, 8.6, 5.4),
	CAP = Vector3.new(9.6, 0.8, 9.6),
	CAP_Y = 11.4,
	BAND = Vector3.new(9.9, 0.3, 9.9),
	CROWN = Vector3.new(6, 1, 6),
	BEACON = Vector3.new(1.6, 1.2, 1.6),
	-- The strips: four segments up each, this tall from STRIP_FROM, STRIP_GAP apart.
	STRIP_FROM = 1.35,
	STRIP_TALL = 1.9,
	STRIP_GAP = 0.2,
	STRIP_WIDE = 0.5,
	STRIP_THICK = 0.12,
	-- The door: this big, standing on its hinge at HINGE (its bottom outer edge), opened OPEN rad (past a quarter
	-- turn, so its far edge rests on the floor below the plinth's top).
	DOOR = Vector3.new(5.4, 8.6, 0.45),
	HINGE_Y = 1.2,
	HINGE_OUT = 4.45,
	OPEN = -math.rad(97),
	-- The card: its canvas (Card.CANVAS) this many studs a design px.
	CARD_SCALE = 0.0122,
	CARD_THICK = 0.05,
	-- Where the card stands shut in its bay, and out in front of its open door (with its lean back, rad).
	BAY = Vector3.new(0, 5.6, -3.35),
	OUT = Vector3.new(0, 6.2, -6.6),
	OUT_LEAN = math.rad(10),
	DIE = 2.3,
	DIE_OUT = Vector3.new(0, 5.4, -6),
	PAD = Vector3.new(4.4, 0.16, 1.3),
	-- How tall a rare card's light stands.
	BEAM_TALL = 26,
})
-- The house's soft sprite (Assets/effects/pistol/images.json), for its lights.
local SOFT = "rbxassetid://131076345923453"
upgradePodPieces.FACES = 4
upgradePodPieces.DIE_FACE = 4

-- The heat shield's steps under it, widest first: (across, tall).
local SHIELD = table.freeze({
	Vector2.new(8.8, 1),
	Vector2.new(6.6, 1),
	Vector2.new(4.4, 0.9),
	Vector2.new(2.2, 0.7),
})
-- The pillars' corners, as signs on X and Z.
local CORNERS = table.freeze({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) })

-- The middle height of a strip's segment at `level` (1 bottom to 4).
local function stripHeight(level: number): number
	return Size.STRIP_FROM + (level - 0.5) * Size.STRIP_TALL + (level - 1) * Size.STRIP_GAP
end

-- Pips of a die face: each face's spots in [-1, 1].
local PIPS = table.freeze({
	{ Vector2.zero },
	{ Vector2.new(-0.5, -0.5), Vector2.new(0.5, 0.5) },
	{ Vector2.new(-0.55, -0.55), Vector2.zero, Vector2.new(0.55, 0.55) },
	{ Vector2.new(-0.5, -0.5), Vector2.new(0.5, -0.5), Vector2.new(-0.5, 0.5), Vector2.new(0.5, 0.5) },
	{
		Vector2.new(-0.55, -0.55),
		Vector2.new(0.55, -0.55),
		Vector2.zero,
		Vector2.new(-0.55, 0.55),
		Vector2.new(0.55, 0.55),
	},
	{
		Vector2.new(-0.5, -0.6),
		Vector2.new(0.5, -0.6),
		Vector2.new(-0.5, 0),
		Vector2.new(0.5, 0),
		Vector2.new(-0.5, 0.6),
		Vector2.new(0.5, 0.6),
	},
})
local DIE_FACES = table.freeze({
	Enum.NormalId.Front,
	Enum.NormalId.Right,
	Enum.NormalId.Top,
	Enum.NormalId.Bottom,
	Enum.NormalId.Left,
	Enum.NormalId.Back,
})

export type TFace = {
	Index: number,
	-- Its turn about the pod's feet: -Z of it is out.
	Frame: CFrame,
	Door: Part,
	DoorJoint: Motor6D,
	Window: Part,
	-- What stands in its bay (a card's part, or the die) and its joint.
	Item: BasePart,
	ItemJoint: Motor6D,
	Pad: Part,
	-- The back of its bay, lit low in its card's rarity so the card stands out of a glow, not a hole.
	Back: Part,
	-- Where a prompt for it hangs, out in front of it.
	PromptAt: Attachment,
	-- A light standing up out of its pad in its card's rarity (a rare one seen across the map), and its item's own
	-- size (a card flown to its taker shrinks on the way).
	Beam: Beam,
	ItemSize: Vector3,
	-- Last written: the door's angle, the item's way out, turn and bob, the window's and pad's colours.
	DoorAngle: number,
	Out: number,
	Spin: number,
	Bob: number,
	Tint: Color3,
}

export type TPod = {
	Model: Model,
	Heart: Part,
	Faces: { TFace },
	-- Each segment level's parts, bottom first, and the level lit up to last.
	Strips: { { Part } },
	Lit: number,
	Shield: { Part },
	Vents: { Part },
	Beacon: Part,
	Light: PointLight,
	Heat: number,
	-- The heart's frame last written.
	Frame: CFrame,
}

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.SmoothPlastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
end

-- `part` riding `to` at `offset` (in `to`'s space), on a Weld.
local function ride(part: BasePart, to: BasePart, offset: CFrame, model: Model): BasePart
	part.CFrame = to.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = to
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = model
	return part
end

-- `part` on a Motor6D off `to`: its pivot at `pivot` (in `to`'s space), the part `offset` from the pivot.
local function hinge(part: BasePart, to: BasePart, pivot: CFrame, offset: CFrame, model: Model): Motor6D
	part.CFrame = to.CFrame * pivot * offset
	local joint = Instance.new("Motor6D")
	joint.Name = part.Name .. "Joint"
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = pivot
	joint.C1 = offset:Inverse()
	joint.Parent = part
	part.Parent = model
	return joint
end

local function studded(part: Part): Part
	part.TopSurface = Enum.SurfaceType.Studs
	return part
end

-- Pips on each face of the die, drawn on its SurfaceGuis.
local function pip(die: Part)
	for faceIndex, face in DIE_FACES do
		local gui = Instance.new("SurfaceGui")
		gui.Name = `Pips{faceIndex}`
		gui.Face = face
		gui.SizingMode = Enum.SurfaceGuiSizingMode.FixedSize
		gui.CanvasSize = Vector2.new(64, 64)
		gui.LightInfluence = 0.4
		for _, spot in PIPS[faceIndex] do
			local dot = Instance.new("Frame")
			dot.AnchorPoint = Vector2.new(0.5, 0.5)
			dot.Size = UDim2.fromOffset(13, 13)
			dot.Position = UDim2.fromOffset(32 + spot.X * 22, 32 + spot.Y * 22)
			dot.BackgroundColor3 = Palette.Pip
			dot.BorderSizePixel = 0
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0, 3)
			corner.Parent = dot
			dot.Parent = gui
		end
		gui.Parent = die
	end
end

-- A face's door, its bay's item and pad, and its prompt's spot.
-- A die to stand in the reroll's bay: a part to copy (the Dice Cup's own) and its cube's turn in that part's space
-- (diceFx.CUBES: east, up and south as columns).
export type TDie = { Part: BasePart, Cube: CFrame }

-- A copy of `die`'s part, DIE studs a side, and the offset that squares its cube to the bay.
local function dieOf(die: TDie): (BasePart, CFrame)
	local copy = die.Part:Clone()
	for _, child in copy:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then child:Destroy() end
	end
	-- The cube's side from the part's bounds along its X, which the turned cube spans with all three of its edges.
	local cube = die.Cube
	local side = copy.Size.X / (math.abs(cube.XVector.X) + math.abs(cube.YVector.X) + math.abs(cube.ZVector.X))
	local grown = Size.DIE / side
	copy.Size *= grown
	-- A stand-in drawn by a SpecialMesh (a film's, its mesh being private) grows with it.
	local mesh = copy:FindFirstChildOfClass("SpecialMesh")
	if mesh then
		mesh.Scale *= grown
	end
	copy.Name = "Die"
	copy.Anchored = false
	copy.CanCollide = false
	copy.CanQuery = false
	copy.CanTouch = false
	copy.CastShadow = false
	copy.Massless = true
	return copy, cube:Inverse()
end

local function newFace(pod: TPod, index: number, cardSize: Vector2, die: TDie?)
	local heart, model = pod.Heart, pod.Model
	local frame = CFrame.Angles(0, -(index - 1) * math.pi / 2, 0)
	local hingeFrame = frame * CFrame.new(0, Size.HINGE_Y, -Size.HINGE_OUT)

	local door = newPart(`Door{index}`, Size.DOOR, Palette.Door)
	local doorJoint = hinge(door, heart, hingeFrame, CFrame.new(0, Size.DOOR.Y / 2, Size.DOOR.Z / 2), model)
	door.CanCollide = false
	-- Its outer face: a gold band near its foot, a dark frame round a slit window that glows the card's rarity, and
	-- a gold chevron on its inside, which faces up once it lies open.
	ride(newPart("Band", Vector3.new(Size.DOOR.X, 0.55, 0.06), Palette.Gold), door, CFrame.new(0, -2.9, -0.24), model)
	ride(
		newPart("BandDark", Vector3.new(Size.DOOR.X, 0.18, 0.07), Palette.GoldDeep),
		door,
		CFrame.new(0, -2.5, -0.24),
		model
	)
	ride(newPart("Frame", Vector3.new(3.9, 1.3, 0.06), Palette.FrameDark), door, CFrame.new(0, 2.4, -0.24), model)
	local window = newPart("Window", Vector3.new(3.4, 0.7, 0.08), Palette.Dark, Enum.Material.Neon)
	ride(window, door, CFrame.new(0, 2.4, -0.25), model)
	ride(
		newPart("Inside", Vector3.new(Size.DOOR.X - 0.6, Size.DOOR.Y - 0.6, 0.06), Palette.DoorInner),
		door,
		CFrame.new(0, 0, 0.24),
		model
	)
	for k = 0, 2 do
		local wing = newPart("Chevron", Vector3.new(2.2, 0.35, 0.08), Palette.Gold)
		ride(wing, door, CFrame.new(-0.75, -1.2 + k * 1.3, 0.27) * CFrame.Angles(0, 0, math.rad(-30)), model)
		local other = newPart("Chevron", Vector3.new(2.2, 0.35, 0.08), Palette.Gold)
		ride(other, door, CFrame.new(0.75, -1.2 + k * 1.3, 0.27) * CFrame.Angles(0, 0, math.rad(30)), model)
	end

	local item: BasePart
	local seat = CFrame.identity
	if index == upgradePodPieces.DIE_FACE and die then
		item, seat = dieOf(die)
	elseif index == upgradePodPieces.DIE_FACE then
		-- No cup in the place (a film): a gold die of its own.
		local made = newPart("Die", Vector3.one * Size.DIE, Palette.Gold)
		pip(made)
		item = made
	else
		local made = newPart(`Card{index}`, Vector3.new(cardSize.X, cardSize.Y, Size.CARD_THICK), Palette.Dark)
		made.Transparency = 1
		item = made
	end
	local itemJoint = hinge(item, heart, frame * CFrame.new(Size.BAY), seat, model)

	local back = newPart("Back", Vector3.new(4.6, 7.2, 0.1), Palette.Inner, Enum.Material.Neon)
	ride(back, heart, frame * CFrame.new(0, Size.PLINTH.Y + Size.CORE.Y / 2, -Size.CORE.Z / 2 - 0.06), model)

	local pad = newPart("Pad", Size.PAD, Palette.Dark, Enum.Material.Neon)
	ride(pad, heart, frame * CFrame.new(0, Size.PLINTH.Y + Size.PAD.Y / 2, Size.BAY.Z), model)

	local foot, top = Instance.new("Attachment"), Instance.new("Attachment")
	foot.CFrame = frame * CFrame.new(0, Size.PLINTH.Y, Size.OUT.Z)
	top.CFrame = frame * CFrame.new(0, Size.PLINTH.Y + Size.BEAM_TALL, Size.OUT.Z)
	foot.Parent, top.Parent = heart, heart
	local beam = Instance.new("Beam")
	beam.Name = "Light"
	beam.Attachment0, beam.Attachment1 = foot, top
	beam.Texture = SOFT
	beam.TextureMode = Enum.TextureMode.Stretch
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = 3.6, 1.2
	beam.LightEmission = 1
	beam.LightInfluence = 0
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.35),
		NumberSequenceKeypoint.new(0.4, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	beam.Enabled = false
	beam.Parent = heart

	local promptAt = Instance.new("Attachment")
	promptAt.Name = `Prompt{index}`
	promptAt.CFrame = frame * CFrame.new(0, 3.2, -7.5)
	promptAt.Parent = heart

	pod.Faces[index] = {
		Index = index,
		Frame = frame,
		Door = door,
		DoorJoint = doorJoint,
		Window = window,
		Item = item,
		ItemJoint = itemJoint,
		Pad = pad,
		Back = back,
		PromptAt = promptAt,
		Beam = beam,
		ItemSize = item.Size,
		DoorAngle = 0,
		Out = 0,
		Spin = 0,
		Bob = 0,
		Tint = Palette.Dark,
	}
end

-- A new pod, its doors shut and its shield hot, its card parts `cardCanvas` (design px) big at CARD_SCALE, its reroll
-- die a copy of `die` (its own gold die without one). Parent its Model where it is drawn and place it (Place).
function upgradePodPieces.New(cardCanvas: Vector2, die: TDie?): TPod
	local model = Instance.new("Model")
	model.Name = "UpgradePod"
	local heart = newPart("Heart", Vector3.one, Palette.Inner)
	heart.Anchored = true
	heart.Transparency = 1
	heart.Parent = model
	model.PrimaryPart = heart
	local pod: TPod = {
		Model = model,
		Heart = heart,
		Faces = {},
		Strips = {},
		Lit = -1,
		Shield = {},
		Vents = {},
		Beacon = heart,
		Light = Instance.new("PointLight"),
		Heat = -1,
		Frame = CFrame.identity,
	}

	-- The body: plinth, core, cap and crown. Only the body is solid (the doors and ramps are walked over).
	local plinth = studded(newPart("Plinth", Size.PLINTH, Palette.Plinth))
	ride(plinth, heart, CFrame.new(0, Size.PLINTH.Y / 2, 0), model)
	local core = newPart("Core", Size.CORE, Palette.Inner)
	core.CanCollide = true
	ride(core, heart, CFrame.new(0, Size.PLINTH.Y + Size.CORE.Y / 2, 0), model)
	ride(studded(newPart("Cap", Size.CAP, Palette.Frame)), heart, CFrame.new(0, Size.CAP_Y, 0), model)
	ride(newPart("Band", Size.BAND, Palette.Gold), heart, CFrame.new(0, Size.CAP_Y - 0.5, 0), model)
	ride(studded(newPart("Crown", Size.CROWN, Palette.FrameDark)), heart, CFrame.new(0, Size.CAP_Y + 0.9, 0), model)
	ride(newPart("BeaconFoot", Vector3.new(3, 0.6, 3), Palette.Door), heart, CFrame.new(0, Size.CAP_Y + 1.7, 0), model)
	local beacon = newPart("Beacon", Size.BEACON, Palette.Gold, Enum.Material.Neon)
	ride(beacon, heart, CFrame.new(0, Size.CAP_Y + 2.6, 0), model)
	pod.Beacon = beacon
	local light = pod.Light
	light.Name = "Glow"
	light.Range = 18
	light.Brightness = 0
	light.Color = Palette.StripOn
	light.Shadows = false
	light.Parent = beacon

	-- The pillars and their strips, a list of parts a level.
	for level = 1, 4 do
		pod.Strips[level] = {}
	end
	for _, corner in CORNERS do
		local x, z = corner.X * Size.CORNER, corner.Y * Size.CORNER
		local pillar = newPart("Pillar", Size.PILLAR, Palette.Frame)
		pillar.CanCollide = true
		ride(pillar, heart, CFrame.new(x, Size.PLINTH.Y + Size.PILLAR.Y / 2 - 0.2, z), model)
		local skin = Size.PILLAR.X / 2 + Size.STRIP_THICK / 2
		for level = 1, 4 do
			local y = stripHeight(level)
			local alongX = newPart(
				"Strip",
				Vector3.new(Size.STRIP_THICK, Size.STRIP_TALL, Size.STRIP_WIDE),
				Palette.StripOff,
				Enum.Material.Neon
			)
			ride(alongX, heart, CFrame.new(x + corner.X * skin, y, z), model)
			local alongZ = newPart(
				"Strip",
				Vector3.new(Size.STRIP_WIDE, Size.STRIP_TALL, Size.STRIP_THICK),
				Palette.StripOff,
				Enum.Material.Neon
			)
			ride(alongZ, heart, CFrame.new(x, y, z + corner.Y * skin), model)
			table.insert(pod.Strips[level], alongX)
			table.insert(pod.Strips[level], alongZ)
		end
	end

	-- The heat shield, stepped down under the plinth, and two vents a side on the plinth.
	local depth = 0
	for _, step in SHIELD do
		depth += step.Y
		local plate = studded(newPart("Shield", Vector3.new(step.X, step.Y, step.X), Palette.Hot, Enum.Material.Neon))
		ride(plate, heart, CFrame.new(0, step.Y / 2 - depth, 0), model)
		table.insert(pod.Shield, plate)
	end
	for side = 0, 3 do
		local frame = CFrame.Angles(0, side * math.pi / 2, 0)
		for _, x in { -2.6, 2.6 } do
			local vent = newPart("Vent", Vector3.new(1.5, 0.35, 0.1), Palette.Hot, Enum.Material.Neon)
			ride(vent, heart, frame * CFrame.new(x, 0.6, -Size.PLINTH.Z / 2 - 0.04), model)
			table.insert(pod.Vents, vent)
		end
	end

	local cardSize = cardCanvas * Size.CARD_SCALE
	for index = 1, upgradePodPieces.FACES do
		newFace(pod, index, cardSize, die)
	end

	return pod
end

-- Places it with its feet at `at`, its first face looking along `yaw` (rad, the server's), tipped by `tilt` (a frame
-- applied about its feet: its fall's lean and its landing's rock).
function upgradePodPieces.Place(pod: TPod, at: Vector3, yaw: number, tilt: CFrame?)
	local look = Vector3.new(math.cos(yaw), 0, math.sin(yaw))
	local frame = CFrame.lookAt(at, at + look)
	upgradePodPieces.PlaceFrame(pod, if tilt then frame * tilt else frame)
end

-- Its heart at `frame`, written only when it moved (a pod at rest writes nothing).
function upgradePodPieces.PlaceFrame(pod: TPod, frame: CFrame)
	if frame == pod.Frame then return end
	pod.Frame = frame
	pod.Heart.CFrame = frame
end

-- Where each pillar's strip segment at `level` (1 bottom to 4) stands in the world, one a corner: written into
-- `spots`, which is returned.
function upgradePodPieces.StripSpots(pod: TPod, level: number, spots: { Vector3 }): { Vector3 }
	local frame, y = pod.Frame, stripHeight(level)
	local reach = Size.CORNER + Size.PILLAR.X / 2
	for k, corner in CORNERS do
		spots[k] = frame * Vector3.new(corner.X * reach, y, corner.Y * reach)
	end

	return spots
end

-- Where face `index` stands out in the world (for its effects): its foot on the floor out past its door, its middle,
-- and the way out.
function upgradePodPieces.FaceAt(pod: TPod, index: number): (Vector3, Vector3, Vector3)
	local frame = pod.Frame * pod.Faces[index].Frame
	return frame * Vector3.new(0, 0.2, -Size.HINGE_OUT - 2.5), frame * Size.OUT, -frame.LookVector
end

-- Face `index`'s door at `share` of its way open (0 shut, 1 lying as a ramp; past 1 or under 0 for its bounce).
function upgradePodPieces.Door(pod: TPod, index: number, share: number)
	local face = pod.Faces[index]
	local angle = Size.OPEN * share
	if math.abs(angle - face.DoorAngle) < 1e-4 then return end
	face.DoorAngle = angle
	face.DoorJoint.Transform = CFrame.Angles(angle, 0, 0)
end

-- The item in face `index`'s bay `out` of its way out in front of the open door (0 in the bay), turned `spin` rad
-- about its upright, lifted `bob` studs and grown to `scale` (a card's part keeps its size: its SurfaceGui is drawn
-- over it; the die shrinks with it).
function upgradePodPieces.Item(pod: TPod, index: number, out: number, spin: number, bob: number)
	local face = pod.Faces[index]
	-- At rest in its bay it is written once.
	if out == face.Out and spin == face.Spin and bob == face.Bob then return end
	face.Out, face.Spin, face.Bob = out, spin, bob
	local target = if index == upgradePodPieces.DIE_FACE then Size.DIE_OUT else Size.OUT
	local offset = (target - Size.BAY) * out + UP * bob
	if index == upgradePodPieces.DIE_FACE then
		-- The die tumbles over two ways, never round one axis like a sign.
		face.ItemJoint.Transform = CFrame.new(offset) * CFrame.Angles(spin * 0.55, spin, 0)
		return
	end
	local lean = Size.OUT_LEAN * math.clamp(out, 0, 1)
	face.ItemJoint.Transform = CFrame.new(offset) * CFrame.Angles(lean, spin, 0)
end

-- Face `index`'s window and pad in `tint` (the card's rarity, or Palette.Dark for nothing), with its light standing
-- up out of it with `isLit`.
function upgradePodPieces.Tint(pod: TPod, index: number, tint: Color3, isLit: boolean)
	local face = pod.Faces[index]
	if face.Beam.Enabled ~= isLit then face.Beam.Enabled = isLit end
	if face.Tint == tint then return end
	face.Tint = tint
	face.Window.Color = tint
	face.Pad.Color = tint
	face.Back.Color = Palette.Inner:Lerp(tint, if tint == Palette.Dark then 0 else 0.28)
	face.Beam.Color = ColorSequence.new(Color3.new(1, 1, 1):Lerp(tint, 0.25), tint)
end

-- The item in face `index`'s bay taken out to `frame` in the world (a card flying to its taker), grown to `scale` of
-- its own size. Item puts it back.
function upgradePodPieces.ItemWorld(pod: TPod, index: number, frame: CFrame, scale: number)
	local face = pod.Faces[index]
	face.ItemJoint.Transform = (pod.Frame * face.ItemJoint.C0):Inverse() * frame
	-- Off its bay's motion: the next Item writes.
	face.Out = -1
	local size = face.ItemSize * scale
	if face.Item.Size ~= size then face.Item.Size = size end
end

-- Its item back at its own size.
function upgradePodPieces.ItemReset(pod: TPod, index: number)
	local face = pod.Faces[index]
	if face.Item.Size ~= face.ItemSize then face.Item.Size = face.ItemSize end
	upgradePodPieces.Item(pod, index, 0, 0, 0)
end

-- Its strips lit up to `level` (0 none, 4 all), the beacon's light at `glow` (0 to 1).
function upgradePodPieces.Power(pod: TPod, level: number, glow: number)
	if level ~= pod.Lit then
		pod.Lit = level
		for index, parts in pod.Strips do
			local color = if index <= level then Palette.StripOn else Palette.StripOff
			for _, part in parts do
				part.Color = color
			end
		end
	end
	local brightness = math.round(glow * 0.35 * 20) / 20
	if pod.Light.Brightness ~= brightness then pod.Light.Brightness = brightness end
end

-- Its shield and vents at `heat` (1 white-hot from the sky, 0 cooled), in steps so a slow cooling writes little.
function upgradePodPieces.Heat(pod: TPod, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 24) / 24
	if stepped == pod.Heat then return end
	pod.Heat = stepped
	-- Never past a touch of pale: a Neon part that bright blooms white and reads as a light, not hot metal.
	local color = if stepped > 0.75
		then Palette.Hot:Lerp(Palette.HotPale, 0.35 * (stepped - 0.75) / 0.25)
		else Palette.Cooled:Lerp(Palette.Hot, stepped / 0.75)
	for _, part in pod.Shield do
		part.Color = color
	end
	for _, part in pod.Vents do
		part.Color = color
	end
end

-- Its heat shield shown (in the sky) or not (buried in its crater, or left behind on take-off).
function upgradePodPieces.ShowShield(pod: TPod, isShown: boolean)
	local transparency = if isShown then 0 else 1
	for _, part in pod.Shield do
		if part.Transparency ~= transparency then part.Transparency = transparency end
	end
end

return upgradePodPieces
