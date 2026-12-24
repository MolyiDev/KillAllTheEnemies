-- The upgrade pod as drawn (UpgradePickController, and `Assets/effects/upgradepod` films it through this module):
-- clones the uploaded drop pod model at ReplicatedStorage.Models.Events.UpgradePod (Models.md 81: 25 MeshParts, 7
-- bones, pixelated colour and emissive maps) with a plain Parts fallback if the template is absent. Every piece rides
-- one anchored Heart on a Weld, so only Heart is placed (VFX.md "a thing of many parts rides one part"); doors, the
-- rising beacon and bay items move on Motor6D.Transform (never C0 or C1, performance/18). Face k looks out along -Z
-- turned (k - 1) quarter turns, matching UpgradesService/Pod's yaw. On a map with a rock roof it is `UpgradePodCave`
-- (Models.md 132): a drill for its heat shield and nozzle, its Bit and Cutter turning against each other under it. Glows and colours are written only on a change.
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local upgradePodPieces = {}

local UP = Vector3.yAxis
local WHITE = Color3.new(1, 1, 1)

-- Its look: the house gold, the power's cyan, hot orange-gold heat and fallback colours.
local Palette = table.freeze({
	Frame = Color3.fromRGB(34, 40, 62),
	FrameDark = Color3.fromRGB(24, 28, 44),
	Inner = Color3.fromRGB(20, 22, 32),
	Plinth = Color3.fromRGB(46, 52, 74),
	Door = Color3.fromRGB(226, 230, 238),
	Gold = Color3.fromRGB(255, 190, 60),
	Pip = Color3.fromRGB(40, 30, 24),
	StripOff = Color3.fromRGB(26, 40, 56),
	StripOn = Color3.fromRGB(70, 226, 255),
	Hot = Color3.fromRGB(255, 146, 36),
	HotPale = Color3.fromRGB(255, 226, 150),
	Cooled = Color3.fromRGB(58, 40, 40),
	Dark = Color3.fromRGB(30, 34, 48),
	-- Its hull's heat (the Body's EmissiveTint): redder than the shield's, as the engine multiplies it by the frame's
	-- navy (Models.md 81).
	HullHeat = Color3.fromRGB(255, 96, 24),
})
upgradePodPieces.Palette = Palette

-- Its dimensions (from Assets/models/Events/UpgradePod/rig.json and export_pod/manifest.json).
local Size = table.freeze({
	-- Invisible body collider so players cannot walk inside the pod while ramps stay freely walkable.
	CORE_COLLIDER = Vector3.new(7.4, 11.5, 7.4),
	-- Doors open 98.847 deg outward about their Joint's X axis so each lies flat on the floor.
	OPEN = -math.rad(98.847),
	BEACON_LIFT = 0.85,
	-- A vase's middle in its bay (shut) and out over the ramp, leaning back so its lid hides less of what is in it from
	-- a camera looking down.
	BAY = Vector3.new(0, 5.0, -2.9),
	OUT = Vector3.new(0, 5.4, -6.8),
	OUT_LEAN = math.rad(15),
	DIE = 2.3,
	DIE_OUT = Vector3.new(0, 5.2, -6.2),
	HINGE_OUT = 4.0,
	FLOOR_Y = 1.2,
	BEAM_TALL = 26,
	-- A rare one's light starts BEAM_IN inside its jewel, a point there: begun wider than the jewel at its tip, it stood
	-- on it cut off flat.
	BEAM_IN = 0.35,
	BEAM_WIDE = NumberRange.new(0.1, 3.6),
	-- The light that holds a vase up: out of its ramp, this wide there and under the vase.
	HOLD_FOOT = Vector3.new(0, 0.35, -7),
	HOLD_WIDE = NumberRange.new(1.5, 3.1),
	-- Each prompt's point: under its vase, over the ramp.
	PROMPT = Vector3.new(0, 2.7, -7.5),
})
-- Strip spark spots on the four tapered corner fins (from export_pod/manifest.json Strip1..4 bounds).
local STRIP_LEVELS = table.freeze({
	{ Y = 2.89, Reach = 4.48 },
	{ Y = 5.63, Reach = 4.29 },
	{ Y = 8.37, Reach = 4.11 },
	{ Y = 11.35, Reach = 3.55 },
})
local CORNERS = table.freeze({ Vector2.new(1, 1), Vector2.new(-1, 1), Vector2.new(1, -1), Vector2.new(-1, -1) })

-- Emissive strength levels on SurfaceAppearance (loose parts, cheap writes, still stepped).
local Glow = table.freeze({
	STRIP_ON = 1.65,
	LAMP_ON = 2.1,
	WINDOW_ON = 1.55,
	BAY_ON = 0.5,
	-- Its bay is this much of its rarity's colour: brighter, it swallowed the vase in front of it.
	BAY_TINT = 0.45,
	BAY_OFF = 0.08,
	HEAT_MAX = 2.5,
	-- The Body's glow at full heat: its frame's seams from the floor up and its roof vents (pod.py's HULL_HEAT).
	HULL_MAX = 3.5,
	NOZZLE_MAX = 3.0,
	-- The cave's drill and every slot that glows with it: a dark flute takes far more than a pale vent (Models.md 132).
	DRILL_MAX = 7,
})
local CAVE = "UpgradePodCave"
-- The drill's turns at full power (radians a second): its bit's, and its cutter's against it.
local BIT_SPIN = math.rad(330)
local CUTTER_SPIN = -math.rad(150)

-- Soft across a light and even along it (the chests' column, chestBeam): the round soft sprite stretched along a beam is
-- a blob on it, and the rays' own fades along it with hard sides.
local HALO = "rbxassetid://73630841936567"
upgradePodPieces.FACES = 4
upgradePodPieces.DIE_FACE = 4
upgradePodPieces.BEACON_LIFT = Size.BEACON_LIFT

-- Pips for the fallback gold die (when the Dice Cup model is not in the place).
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

export type TDie = { Part: BasePart, Cube: CFrame }

-- What a bay holds out: its size, and how far its top stands over its middle and its foot under it.
export type TBox = { Size: Vector3, Top: number, Under: number }

export type TFace = {
	Index: number,
	Frame: CFrame,
	DoorJoint: Motor6D,
	WindowSurface: SurfaceAppearance?,
	BaySurface: SurfaceAppearance?,
	Item: BasePart,
	ItemJoint: Motor6D,
	PromptAt: Attachment,
	Beam: Beam,
	-- The light holding its vase up (none on the die's).
	Hold: Beam?,
	DoorAngle: number,
	Out: number,
	Spin: number,
	Bob: number,
	Turn: number,
	Shift: Vector3,
	Tip: number,
	Tint: Color3,
	IsLit: boolean,
}

export type TPod = {
	Model: Model,
	Heart: Part,
	Faces: { TFace },
	StripSurfaces: { SurfaceAppearance? },
	Lit: number,
	Shield: BasePart?,
	ShieldSurface: SurfaceAppearance?,
	VentSurfaces: { SurfaceAppearance? },
	NozzleSurface: SurfaceAppearance?,
	Beacon: BasePart,
	BeaconJoint: Motor6D?,
	BeaconY: number,
	LampSurface: SurfaceAppearance?,
	LampGlow: number,
	Light: PointLight,
	Heat: number,
	BodySurface: SurfaceAppearance?,
	NozzleHeat: number,
	-- The cave's: its drill's joints, how far round it is, and what glows with its heat.
	BitJoint: Motor6D?,
	CutterJoint: Motor6D?,
	Turn: number,
	DrillSurfaces: { SurfaceAppearance },
	DrillHeat: number,
	Frame: CFrame,
}

local isMissing: { [string]: boolean } = {}

local function templateOf(name: string): Model?
	if isMissing[name] then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild(name) else nil
	if found and found:IsA("Model") and found:FindFirstChild("Body") then return found end
	if found then
		local inner = found:FindFirstChild(name, true)
		if inner and inner:IsA("Model") and inner:FindFirstChild("Body") then return inner end
	end
	isMissing[name] = true
	warn(`upgradePodPieces: no ReplicatedStorage.Models.Events.{name}`)
	-- A cave with no copy of it gets the sky's; without that one, plain parts.
	return if name == CAVE then templateOf("UpgradePod") else nil
end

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

-- Clones a MeshPart from the uploaded model, prepped to ride Heart or a bone part.
local function cloneMesh(source: BasePart): (BasePart, SurfaceAppearance?)
	local part = source:Clone()
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
end

-- Pips on each face of the fallback die.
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

-- A copy of the Dice Cup's die, DIE studs a side, and the offset that squares its cube to the bay.
local function dieOf(die: TDie): (BasePart, CFrame)
	local copy = die.Part:Clone()
	for _, child in copy:GetChildren() do
		if not child:IsA("SurfaceAppearance") and not child:IsA("SpecialMesh") then child:Destroy() end
	end
	local cube = die.Cube
	local side = copy.Size.X / (math.abs(cube.XVector.X) + math.abs(cube.YVector.X) + math.abs(cube.ZVector.X))
	local grown = Size.DIE / side
	copy.Size *= grown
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

-- A soft light from `from` to `to`, off.
local function lightBeam(name: string, from: Attachment, to: Attachment, wide: NumberRange, parent: Instance): Beam
	local beam = Instance.new("Beam")
	beam.Name = name
	beam.Attachment0, beam.Attachment1 = from, to
	beam.Texture = HALO
	beam.TextureMode = Enum.TextureMode.Stretch
	-- A Beam scrolls its texture unless told not to.
	beam.TextureSpeed = 0
	beam.FaceCamera = true
	beam.Width0, beam.Width1 = wide.Min, wide.Max
	beam.LightEmission = 0.6
	beam.Brightness = 1.6
	beam.LightInfluence = 0
	beam.Enabled = false
	beam.Parent = parent
	return beam
end

-- Builds the item of face `index` (a vase's unseen carrier, or the die), its rarity's light, the light that holds it up
-- and its prompt's point.
local function buildFaceExtras(
	heart: Part,
	model: Model,
	index: number,
	frame: CFrame,
	box: TBox,
	die: TDie?
): (BasePart, Motor6D, Beam, Beam?, Attachment)
	local item: BasePart
	local seat = CFrame.identity
	if index == upgradePodPieces.DIE_FACE and die then
		item, seat = dieOf(die)
	elseif index == upgradePodPieces.DIE_FACE then
		local made = newPart("Die", Vector3.one * Size.DIE, Palette.Gold)
		pip(made)
		item = made
	else
		local made = newPart(`Vase{index}`, box.Size, Palette.Dark)
		made.Transparency = 1
		item = made
	end
	local itemJoint = hinge(item, heart, frame * CFrame.new(Size.BAY), seat, model)

	-- A light out of its jewel, up into the sky.
	local top = Instance.new("Attachment")
	top.Name = `LightTop{index}`
	top.CFrame = frame * CFrame.new(0, Size.OUT.Y + Size.BEAM_TALL, Size.OUT.Z)
	top.Parent = heart
	local jewel = Instance.new("Attachment")
	jewel.Name = "Jewel"
	jewel.Position = Vector3.new(0, box.Top - Size.BEAM_IN, 0)
	jewel.Parent = item
	local beam = lightBeam("Light", jewel, top, Size.BEAM_WIDE, heart)
	beam.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.03, 0.3),
		NumberSequenceKeypoint.new(0.4, 0.65),
		NumberSequenceKeypoint.new(1, 1),
	})

	local hold: Beam? = nil
	if index ~= upgradePodPieces.DIE_FACE then
		local foot, under = Instance.new("Attachment"), Instance.new("Attachment")
		foot.Name = `Hold{index}`
		foot.CFrame = frame * CFrame.new(Size.HOLD_FOOT)
		foot.Parent = heart
		under.Name = "Under"
		under.Position = Vector3.new(0, -box.Under, 0)
		under.Parent = item
		local held = lightBeam("Hold", foot, under, Size.HOLD_WIDE, heart)
		held.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 1),
			NumberSequenceKeypoint.new(0.2, 0.35),
			NumberSequenceKeypoint.new(0.7, 0.6),
			NumberSequenceKeypoint.new(1, 1),
		})
		held.Color = ColorSequence.new(Palette.StripOn)
		hold = held
	end

	local promptAt = Instance.new("Attachment")
	promptAt.Name = `Prompt{index}`
	promptAt.CFrame = frame * CFrame.new(Size.PROMPT)
	promptAt.Parent = heart

	return item, itemJoint, beam, hold, promptAt
end

-- Wires the uploaded 25-MeshPart UpgradePod model onto `pod.Heart` (root at floor center, Door1 looking -Z).
local function buildFromTemplate(pod: TPod, template: Model, box: TBox, die: TDie?)
	local heart, model = pod.Heart, pod.Model
	local pivot = template:GetPivot()
	local pivotInv = pivot:Inverse()

	local function rel(source: BasePart): CFrame
		return pivotInv * source.CFrame
	end

	local bodySrc = template:FindFirstChild("Body") :: BasePart
	local body, bodySurface = cloneMesh(bodySrc)
	ride(body, heart, rel(bodySrc), model)
	pod.BodySurface = bodySurface
	if bodySurface then bodySurface.EmissiveTint = Palette.HullHeat end

	-- Invisible solid core so players cannot walk inside the pod's hull.
	local core = newPart("CoreCollider", Size.CORE_COLLIDER, Palette.Inner)
	core.Transparency = 1
	core.CanCollide = true
	ride(core, heart, CFrame.new(0, Size.CORE_COLLIDER.Y * 0.5, 0), model)

	-- Heat shield (hidden after landing) and underside nozzle (lit on lift-off).
	local shieldSrc = template:FindFirstChild("Shield") :: BasePart?
	if shieldSrc then
		local shield, surface = cloneMesh(shieldSrc)
		ride(shield, heart, rel(shieldSrc), model)
		pod.Shield = shield
		pod.ShieldSurface = surface
	end
	local nozzleSrc = template:FindFirstChild("Nozzle") :: BasePart?
	if nozzleSrc then
		local nozzle, surface = cloneMesh(nozzleSrc)
		ride(nozzle, heart, rel(nozzleSrc), model)
		pod.NozzleSurface = surface
	end

	-- The cave's: its drill, and the slots its heat shows in.
	local bitSrc = template:FindFirstChild("Bit") :: BasePart?
	local isCave = bitSrc ~= nil
	local function glows(surface: SurfaceAppearance?)
		if not surface then return end
		surface.EmissiveTint = Palette.Hot
		table.insert(pod.DrillSurfaces, surface)
	end
	for _, name in { "Bit", "Cutter" } do
		local source = template:FindFirstChild(name) :: BasePart?
		if not source then continue end
		local part, surface = cloneMesh(source)
		local jointAtt = part:FindFirstChild("Joint") :: Attachment?
		local jointLocal = if jointAtt then jointAtt.CFrame else CFrame.identity
		local joint = hinge(part, heart, rel(source) * jointLocal, jointLocal:Inverse(), model)
		if name == "Bit" then
			pod.BitJoint = joint
			glows(surface)
		else
			pod.CutterJoint = joint
		end
	end
	local platesSrc = template:FindFirstChild("HeatPlates") :: BasePart?
	if platesSrc then
		local plates, surface = cloneMesh(platesSrc)
		ride(plates, heart, rel(platesSrc), model)
		glows(surface)
	end

	-- Four levels of corner power strips and four plinth vents.
	for level = 1, 4 do
		local stripSrc = template:FindFirstChild(`Strip{level}`) :: BasePart?
		if stripSrc then
			local strip, surface = cloneMesh(stripSrc)
			ride(strip, heart, rel(stripSrc), model)
			pod.StripSurfaces[level] = surface
		end
		local ventSrc = template:FindFirstChild(`Vent{level}`) :: BasePart?
		if ventSrc then
			local vent, surface = cloneMesh(ventSrc)
			ride(vent, heart, rel(ventSrc), model)
			if isCave then
				glows(surface)
			else
				pod.VentSurfaces[level] = surface
			end
		end
	end

	-- Beacon + Lamp: Beacon rises +0.85 on a Motor6D when power comes on, Lamp rides Beacon.
	local beaconSrc = template:FindFirstChild("Beacon") :: BasePart?
	if beaconSrc then
		local beacon = cloneMesh(beaconSrc)
		local jointAtt = beacon:FindFirstChild("Joint") :: Attachment?
		local jointLocal = if jointAtt then jointAtt.CFrame else CFrame.identity
		local beaconRel = rel(beaconSrc)
		local beaconJoint = hinge(beacon, heart, beaconRel * jointLocal, jointLocal:Inverse(), model)
		pod.Beacon = beacon
		pod.BeaconJoint = beaconJoint

		local lampSrc = template:FindFirstChild("Lamp") :: BasePart?
		if lampSrc then
			local lamp, lampSurface = cloneMesh(lampSrc)
			ride(lamp, beacon, beaconSrc.CFrame:Inverse() * lampSrc.CFrame, model)
			pod.LampSurface = lampSurface
			pod.Light.Parent = lamp
		else
			pod.Light.Parent = beacon
		end
	end

	-- Four doors (Motor6D at their Joint attachment), their windows (welded to each door) and bays (welded to Heart).
	for index = 1, upgradePodPieces.FACES do
		local frame = CFrame.Angles(0, -(index - 1) * math.pi / 2, 0)
		local doorSrc = template:FindFirstChild(`Door{index}`) :: BasePart
		local door, doorSurface = cloneMesh(doorSrc)
		if isCave then glows(doorSurface) end
		local jointAtt = door:FindFirstChild("Joint") :: Attachment?
		local jointLocal = if jointAtt then jointAtt.CFrame else CFrame.identity
		local doorRel = rel(doorSrc)
		local doorJoint = hinge(door, heart, doorRel * jointLocal, jointLocal:Inverse(), model)

		local windowSurface: SurfaceAppearance? = nil
		local winSrc = template:FindFirstChild(`Window{index}`) :: BasePart?
		if winSrc then
			local win, surf = cloneMesh(winSrc)
			ride(win, door, doorSrc.CFrame:Inverse() * winSrc.CFrame, model)
			windowSurface = surf
		end

		local baySurface: SurfaceAppearance? = nil
		local baySrc = template:FindFirstChild(`Bay{index}`) :: BasePart?
		if baySrc then
			local part, surf = cloneMesh(baySrc)
			ride(part, heart, rel(baySrc), model)
			baySurface = surf
		end

		local item, itemJoint, beam, hold, promptAt = buildFaceExtras(heart, model, index, frame, box, die)
		pod.Faces[index] = {
			Index = index,
			Frame = frame,
			DoorJoint = doorJoint,
			WindowSurface = windowSurface,
			BaySurface = baySurface,
			Item = item,
			ItemJoint = itemJoint,
			PromptAt = promptAt,
			Beam = beam,
			Hold = hold,
			DoorAngle = 0,
			Out = 0,
			Spin = 0,
			Bob = 0,
			Turn = 0,
			Shift = Vector3.zero,
			Tip = 0,
			Tint = Palette.Dark,
			IsLit = false,
		}
	end
end

-- Fallback plain-Parts pod if ReplicatedStorage.Models.Events.UpgradePod is missing (bare test place).
local function buildFallback(pod: TPod, box: TBox, die: TDie?)
	local heart, model = pod.Heart, pod.Model
	local core = newPart("Core", Size.CORE_COLLIDER, Palette.Frame)
	core.CanCollide = true
	ride(core, heart, CFrame.new(0, Size.CORE_COLLIDER.Y * 0.5, 0), model)
	local beacon = newPart("Beacon", Vector3.new(2, 1.5, 2), Palette.Gold, Enum.Material.Neon)
	pod.BeaconJoint = hinge(beacon, heart, CFrame.new(0, 12.7, 0), CFrame.new(0, 0.75, 0), model)
	pod.Beacon = beacon
	pod.Light.Parent = beacon
	local shield = newPart("Shield", Vector3.new(9, 2, 9), Palette.Hot, Enum.Material.Neon)
	ride(shield, heart, CFrame.new(0, -1, 0), model)
	pod.Shield = shield
	for index = 1, upgradePodPieces.FACES do
		local frame = CFrame.Angles(0, -(index - 1) * math.pi / 2, 0)
		local door = newPart(`Door{index}`, Vector3.new(5.5, 8.6, 0.5), Palette.Door)
		local doorJoint =
			hinge(door, heart, frame * CFrame.new(0, Size.FLOOR_Y, -Size.HINGE_OUT), CFrame.new(0, 4.3, 0), model)
		local item, itemJoint, beam, hold, promptAt = buildFaceExtras(heart, model, index, frame, box, die)
		pod.Faces[index] = {
			Index = index,
			Frame = frame,
			DoorJoint = doorJoint,
			WindowSurface = nil,
			BaySurface = nil,
			Item = item,
			ItemJoint = itemJoint,
			PromptAt = promptAt,
			Beam = beam,
			Hold = hold,
			DoorAngle = 0,
			Out = 0,
			Spin = 0,
			Bob = 0,
			Turn = 0,
			Shift = Vector3.zero,
			Tip = 0,
			Tint = Palette.Dark,
			IsLit = false,
		}
	end
end

-- A new pod, its doors shut and its shield hot, its three items unseen carriers of `box` (what rides each is its owner's:
-- upgradeVase), its reroll die a copy of `die` (its own gold die without one). Parent its Model where it is
-- drawn and place it (Place). `isCave`: the one with the drill.
function upgradePodPieces.New(box: TBox, die: TDie?, isCave: boolean?): TPod
	local model = Instance.new("Model")
	model.Name = "UpgradePod"
	local heart = newPart("Heart", Vector3.one, Palette.Inner)
	heart.Anchored = true
	heart.Transparency = 1
	heart.Parent = model
	model.PrimaryPart = heart

	local light = Instance.new("PointLight")
	light.Name = "Glow"
	light.Range = 20
	light.Brightness = 0
	light.Color = Palette.StripOn
	light.Shadows = false

	local pod: TPod = {
		Model = model,
		Heart = heart,
		Faces = {},
		StripSurfaces = {},
		Lit = -1,
		Shield = nil,
		ShieldSurface = nil,
		VentSurfaces = {},
		NozzleSurface = nil,
		Beacon = heart,
		BeaconJoint = nil,
		BeaconY = -1,
		LampSurface = nil,
		LampGlow = -1,
		Light = light,
		Heat = -1,
		BodySurface = nil,
		NozzleHeat = -1,
		BitJoint = nil,
		CutterJoint = nil,
		Turn = 0,
		DrillSurfaces = {},
		DrillHeat = -1,
		Frame = CFrame.identity,
	}

	local template = templateOf(if isCave then CAVE else "UpgradePod")
	if template then
		buildFromTemplate(pod, template, box, die)
	else
		buildFallback(pod, box, die)
	end

	return pod
end

-- Its heart's frame with its feet at `at`, its first face looking along `yaw` (rad, the server's), tipped by `tilt`.
function upgradePodPieces.FrameOf(at: Vector3, yaw: number, tilt: CFrame?): CFrame
	local frame = CFrame.lookAt(at, at + Vector3.new(math.cos(yaw), 0, math.sin(yaw)))
	return if tilt then frame * tilt else frame
end

-- Places it with its feet at `at`, its first face looking along `yaw`, tipped by `tilt` (FrameOf).
function upgradePodPieces.Place(pod: TPod, at: Vector3, yaw: number, tilt: CFrame?)
	upgradePodPieces.PlaceFrame(pod, upgradePodPieces.FrameOf(at, yaw, tilt))
end

-- Its heart at `frame`, written only when it moved (a pod at rest writes nothing).
function upgradePodPieces.PlaceFrame(pod: TPod, frame: CFrame)
	if frame == pod.Frame then return end
	pod.Frame = frame
	pod.Heart.CFrame = frame
end

-- Where each corner fin's strip arrows at `level` (1 bottom to 4) stand in the world: written into `spots`.
function upgradePodPieces.StripSpots(pod: TPod, level: number, spots: { Vector3 }): { Vector3 }
	local spec = STRIP_LEVELS[math.clamp(level, 1, 4)]
	local frame, y, reach = pod.Frame, spec.Y, spec.Reach
	for k, corner in CORNERS do
		spots[k] = frame * Vector3.new(corner.X * reach, y, corner.Y * reach)
	end

	return spots
end

-- Where face `index` stands out in the world (for its effects): its foot on the floor out past its door, its middle,
-- and the way out.
function upgradePodPieces.FaceAt(pod: TPod, index: number): (Vector3, Vector3, Vector3)
	local frame = pod.Frame * pod.Faces[index].Frame
	return frame * Vector3.new(0, 0.2, -Size.HINGE_OUT - 3.2), frame * Size.OUT, -frame.LookVector
end

-- Face `index`'s door at `share` of its way open (0 shut, 1 lying flat as a ramp; past 1 or under 0 for its bounce).
function upgradePodPieces.Door(pod: TPod, index: number, share: number)
	local face = pod.Faces[index]
	local angle = Size.OPEN * share
	if math.abs(angle - face.DoorAngle) < 1e-4 then return end
	face.DoorAngle = angle
	face.DoorJoint.Transform = CFrame.Angles(angle, 0, 0)
end

-- Lifts the beacon `lift` studs along +Y (0 seated, BEACON_LIFT popped up with spring overshoot).
function upgradePodPieces.BeaconLift(pod: TPod, lift: number)
	local joint = pod.BeaconJoint
	if not joint then return end
	if math.abs(lift - pod.BeaconY) < 1e-4 then return end
	pod.BeaconY = lift
	joint.Transform = CFrame.new(0, lift, 0)
end

-- The yaw (rad) that turns face `index`'s vase, out in front of its door, square to `at`: 0 straight out, positive
-- turning its face toward the face's own -X side. Behind the vase it is near a half turn either way.
function upgradePodPieces.Bearing(pod: TPod, index: number, at: Vector3): number
	local toward = (pod.Frame * pod.Faces[index].Frame * CFrame.new(Size.OUT)):PointToObjectSpace(at)
	return math.atan2(-toward.X, -toward.Z)
end

-- The item in face `index`'s bay `out` of its way out in front of the open door (0 in the bay), turned `spin` rad
-- about its upright and lifted `bob` studs; a vase also turned `turn` rad about the world's up (toward its player),
-- moved `shift` studs in its face's frame and tipped `tip` rad back (negative: drooping forward).
function upgradePodPieces.Item(
	pod: TPod,
	index: number,
	out: number,
	spin: number,
	bob: number,
	turn: number?,
	shift: Vector3?,
	tip: number?
)
	local face = pod.Faces[index]
	local turned, moved, tipped = turn or 0, shift or Vector3.zero, tip or 0
	if
		out == face.Out
		and spin == face.Spin
		and bob == face.Bob
		and turned == face.Turn
		and moved == face.Shift
		and tipped == face.Tip
	then
		return
	end
	face.Out, face.Spin, face.Bob, face.Turn, face.Shift, face.Tip = out, spin, bob, turned, moved, tipped
	local target = if index == upgradePodPieces.DIE_FACE then Size.DIE_OUT else Size.OUT
	local offset = (target - Size.BAY) * out + UP * bob + moved
	if index == upgradePodPieces.DIE_FACE then
		face.ItemJoint.Transform = CFrame.new(offset) * CFrame.Angles(spin * 0.55, spin, 0)
		return
	end
	local lean = Size.OUT_LEAN * math.clamp(out, 0, 1) + tipped
	face.ItemJoint.Transform = CFrame.new(offset) * CFrame.Angles(0, turned, 0) * CFrame.Angles(lean, spin, 0)
end

-- Face `index`'s window and bay in `tint` (the upgrade's rarity, or Palette.Dark for nothing), with its light beam up
-- when `isLit` and the light under it with `isHeld`.
function upgradePodPieces.Tint(pod: TPod, index: number, tint: Color3, isLit: boolean, isHeld: boolean)
	local face = pod.Faces[index]
	local hold = face.Hold
	if hold and hold.Enabled ~= isHeld then hold.Enabled = isHeld end
	if face.IsLit ~= isLit then
		face.IsLit = isLit
		face.Beam.Enabled = isLit
	end
	if face.Tint == tint then return end
	face.Tint = tint
	local isOn = tint ~= Palette.Dark
	local winSurf = face.WindowSurface
	if winSurf then
		winSurf.Color = if isOn then tint else Palette.Dark
		winSurf.EmissiveTint = if isOn then tint else WHITE
		winSurf.EmissiveStrength = if isOn then Glow.WINDOW_ON else 0
	end
	local baySurf = face.BaySurface
	if baySurf then
		baySurf.Color = if isOn then Color3.new():Lerp(tint, Glow.BAY_TINT) else Palette.Dark
		baySurf.EmissiveTint = if isOn then tint else WHITE
		baySurf.EmissiveStrength = if isOn then Glow.BAY_ON else Glow.BAY_OFF
	end
	face.Beam.Color = ColorSequence.new(tint)
	-- Unlit it is the pod's own power that holds it.
	if hold then hold.Color = ColorSequence.new(if isOn then tint else Palette.StripOn) end
end

-- Where face `index`'s item stands in the world as last placed (its part's own CFrame is a frame behind).
function upgradePodPieces.ItemFrame(pod: TPod, index: number): CFrame
	local joint = pod.Faces[index].ItemJoint
	return pod.Frame * joint.C0 * joint.Transform * joint.C1:Inverse()
end

-- Its item back in its bay, still.
function upgradePodPieces.ItemReset(pod: TPod, index: number)
	upgradePodPieces.Item(pod, index, 0, 0, 0)
end

-- Its corner light strips lit up to `level` (0 none, 4 all), and the beacon's lamp at `glow` (0 to 1).
function upgradePodPieces.Power(pod: TPod, level: number, glow: number)
	if level ~= pod.Lit then
		pod.Lit = level
		for index = 1, 4 do
			local surface = pod.StripSurfaces[index]
			if not surface then continue end
			local isOn = index <= level
			surface.EmissiveStrength = if isOn then Glow.STRIP_ON else 0
			surface.Color = if isOn then WHITE else Palette.StripOff
		end
	end
	local lampGlow = math.round(math.clamp(glow, 0, 1) * 10) / 10
	if lampGlow ~= pod.LampGlow then
		pod.LampGlow = lampGlow
		local lampSurface = pod.LampSurface
		if lampSurface then lampSurface.EmissiveStrength = lampGlow * Glow.LAMP_ON end
		pod.Light.Brightness = math.round(lampGlow * 0.35 * 20) / 20
	end
end

-- Its heat shield and vents at `heat` (1 white-hot from orbit, 0 cooled), in steps so cooling writes little.
function upgradePodPieces.Heat(pod: TPod, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 24) / 24
	if stepped == pod.Heat then return end
	pod.Heat = stepped
	local tint = if stepped > 0.75
		then Palette.Hot:Lerp(Palette.HotPale, 0.4 * (stepped - 0.75) / 0.25)
		else Palette.Hot
	local strength = stepped * Glow.HEAT_MAX
	local shieldSurface = pod.ShieldSurface
	if shieldSurface then
		shieldSurface.EmissiveTint = tint
		shieldSurface.EmissiveStrength = strength
	elseif pod.Shield then
		pod.Shield.Color = Palette.Cooled:Lerp(tint, stepped)
	end
	for _, surface in pod.VentSurfaces do
		if not surface then continue end
		surface.EmissiveTint = tint
		surface.EmissiveStrength = strength
	end
	-- The hull's own heat: its glow map's seams, dark once cooled.
	local bodySurface = pod.BodySurface
	if bodySurface then bodySurface.EmissiveStrength = stepped * Glow.HULL_MAX end
end

-- Its underside thrust nozzle at `heat` (0 off, 1 blazing on lift-off).
function upgradePodPieces.NozzleHeat(pod: TPod, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 16) / 16
	if stepped == pod.NozzleHeat then return end
	pod.NozzleHeat = stepped
	local surface = pod.NozzleSurface
	if not surface then return end
	surface.EmissiveTint = Palette.Hot:Lerp(Palette.HotPale, stepped * 0.45)
	surface.EmissiveStrength = stepped * Glow.NOZZLE_MAX
end

-- Its drill turning at `power` (0 still, 1 boring) for `dt` seconds.
function upgradePodPieces.Drill(pod: TPod, power: number, dt: number)
	if power <= 0 or dt <= 0 then return end
	pod.Turn += power * dt
	if pod.BitJoint then pod.BitJoint.Transform = CFrame.Angles(0, BIT_SPIN * pod.Turn, 0) end
	if pod.CutterJoint then pod.CutterJoint.Transform = CFrame.Angles(0, CUTTER_SPIN * pod.Turn, 0) end
end

-- Its flutes and heat slots at `heat` (0 cold, 1 as it grinds), in steps.
function upgradePodPieces.DrillHeat(pod: TPod, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 16) / 16
	if stepped == pod.DrillHeat then return end
	pod.DrillHeat = stepped
	for _, surface in pod.DrillSurfaces do
		surface.EmissiveStrength = stepped * Glow.DRILL_MAX
	end
end

-- Its heat shield shown (in the sky) or hidden (buried under the floor / left behind on lift-off).
function upgradePodPieces.ShowShield(pod: TPod, isShown: boolean)
	local shield = pod.Shield
	if not shield then return end
	local transparency = if isShown then 0 else 1
	if shield.Transparency ~= transparency then
		shield.Transparency = transparency
		shield.CastShadow = isShown
	end
end

return upgradePodPieces
