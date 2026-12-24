-- The drop pod as a client draws it, in a run and in the lobby's drop bay: a copy of the uploaded model at
-- ReplicatedStorage.Models.Events.DropPod (Models.md 100: 24 MeshParts, door toward -Z, the floor under its middle at
-- its pivot). Every piece rides one anchored Heart on a Weld, so only the Heart is placed (VFX.md, "a thing of many
-- parts rides one part"); the ramp, the visor, the legs, the lever and the beacon move on a Motor6D's Transform (never
-- C0 or C1, performance/18). Its glows are loose parts' SurfaceAppearances, written only on a change and in steps.
-- On a map with a rock roof it is `DropPodCave` (Models.md 132): a drill for its bells, its `Bit` and `Cutter` turning
-- against each other under it, its flutes and heat slots alight as it grinds.
-- A plain module: whoever makes a rig steps it and destroys it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)

local dropPodRig = {}

local WHITE = Color3.new(1, 1, 1)

-- The slit's colours: what the pod says of itself on each wall.
dropPodRig.Colors = table.freeze({
	Ready = Color3.fromRGB(70, 226, 255),
	Boarded = Color3.fromRGB(90, 235, 130),
	Leaving = Color3.fromRGB(255, 190, 60),
	Off = Color3.fromRGB(26, 40, 56),
	Hot = Color3.fromRGB(255, 146, 36),
	HotPale = Color3.fromRGB(255, 226, 150),
	HullHeat = Color3.fromRGB(255, 96, 24),
})
local Colors = dropPodRig.Colors

-- The model's moves (Assets/models/DropPod/export_pod/manifest.json), each a turn about its Joint's X.
local Moves = table.freeze({
	RAMP_OPEN = math.rad(-100.866),
	VISOR_OPEN = math.rad(96),
	LEG_FOLD = math.rad(144.496),
	LEVER_PULL = math.rad(-75),
	BEACON_LIFT = 0.7,
})

local Glow = table.freeze({
	LIGHT = 1.6,
	LAMP = 2.1,
	SLIT = 1.4,
	CABIN = 1.2,
	HULL_MAX = 3.5,
	THRUST_MAX = 3,
	-- A dark flute takes far more than a pale bell (Models.md 132).
	DRILL_MAX = 7,
})
local CAVE = "DropPodCave"
-- The drill's turns at full power (radians a second): its bit's, and its cutter's against it.
local BIT_SPIN = math.rad(420)
local CUTTER_SPIN = -math.rad(200)
local DRILL_TINT = Color3.fromRGB(255, 160, 50)

dropPodRig.LIGHTS = 10
-- Points in the pod's frame the scenes and the effects stand things at.
dropPodRig.Points = table.freeze({
	DoorPrompt = Vector3.new(0, 3.6, -4.2),
	LeverPrompt = Vector3.new(-4.184, 4.225, 0),
	NamePlate = Vector3.new(0, 8.735, -3.82),
	RampFoot = Vector3.new(0, 0.2, -5.6),
	Bell = Vector3.new(0, 0.1, 0),
	Window = Vector3.new(0, 5.4, -3.4),
	Top = Vector3.new(0, 10.4, 0),
	Middle = Vector3.new(0, 5, 0),
})
dropPodRig.NAME_PLATE = Vector2.new(3.6, 1)
-- The name's letters in px (the plate drawn at 48 px a stud), and the share of the plate's width a long name is shrunk
-- to fit.
local NameLook = table.freeze({
	PIXELS_PER_STUD = 48,
	SIZE = 30,
	ROOM = 0.88,
})

-- The name on the plate: its words and colour.
type TNamePlate = {
	Words: vide.Source<string>,
	Color: vide.Source<Color3>,
	Unmount: () -> (),
}

export type TRig = {
	Model: Model,
	Heart: Part,
	Frame: CFrame,
	RampJoint: Motor6D?,
	VisorJoint: Motor6D?,
	GlassJoint: Motor6D?,
	LegJoints: { Motor6D },
	LeverJoint: Motor6D?,
	BeaconJoint: Motor6D?,
	LampJoint: Motor6D?,
	Lights: { SurfaceAppearance },
	SlitSurface: SurfaceAppearance?,
	CabinSurface: SurfaceAppearance?,
	LampSurface: SurfaceAppearance?,
	BodySurface: SurfaceAppearance?,
	ThrustSurface: SurfaceAppearance?,
	-- The cave's: its drill's joints, how far round it is, and what glows with it.
	BitJoint: Motor6D?,
	CutterJoint: Motor6D?,
	Turn: number,
	DrillSurfaces: { SurfaceAppearance },
	-- What hangs on the ramp's hinge with it (the ramp's own heat slots).
	RampVents: Motor6D?,
	DrillHeat: number,
	NamePlate: TNamePlate?,
	-- What was last written, so a pod at rest writes nothing.
	Ramp: number,
	Visor: number,
	Legs: number,
	Lever: number,
	Beacon: number,
	Lit: number,
	Slit: Color3?,
	IsSlitSet: boolean,
	Cabin: number,
	Lamp: number,
	Heat: number,
	Thrust: number,
}

local isMissing: { [string]: boolean } = {}

local function templateOf(name: string): Model?
	if isMissing[name] then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild(name) else nil
	if found and found:IsA("Model") and found:FindFirstChild("Body") then return found end
	isMissing[name] = true
	warn(`dropPodRig: no ReplicatedStorage.Models.Events.{name}`)
	-- A cave with no copy of it still gets its pod.
	return if name == CAVE then templateOf("DropPod") else nil
end

-- A copy of `source` to ride the Heart, and its appearance.
local function copyOf(source: BasePart): (BasePart, SurfaceAppearance?)
	local part = source:Clone()
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
end

-- `part` riding `to` at `offset` (in `to`'s space), on a Weld.
local function ride(part: BasePart, to: BasePart, offset: CFrame, model: Model)
	part.CFrame = to.CFrame * offset
	local weld = Instance.new("Weld")
	weld.Part0 = to
	weld.Part1 = part
	weld.C0 = offset
	weld.Parent = part
	part.Parent = model
end

-- `part` on a Motor6D off the Heart, turning about its `Joint` attachment (`placed`: the part in the pod's frame).
local function hinge(part: BasePart, heart: BasePart, placed: CFrame, model: Model): Motor6D
	local attachment = part:FindFirstChild("Joint")
	local inPart = if attachment and attachment:IsA("Attachment") then attachment.CFrame else CFrame.identity
	part.CFrame = heart.CFrame * placed
	local joint = Instance.new("Motor6D")
	joint.Name = part.Name .. "Joint"
	joint.Part0 = heart
	joint.Part1 = part
	joint.C0 = placed * inPart
	joint.C1 = inPart
	joint.Parent = part
	part.Parent = model
	return joint
end

-- The player's name on the plate over the door, lettered on its dark screen (UI/Lettered) in the slit's colour.
local function namePlate(heart: BasePart, model: Model): TNamePlate
	local plate = Instance.new("Part")
	plate.Name = "NamePlate"
	plate.Size = Vector3.new(dropPodRig.NAME_PLATE.X, dropPodRig.NAME_PLATE.Y, 0.05)
	plate.Transparency = 1
	plate.Anchored = false
	plate.CanCollide = false
	plate.CanQuery = false
	plate.CanTouch = false
	plate.CastShadow = false
	plate.Massless = true
	-- A hair proud of the painted plate, facing out of the door.
	ride(plate, heart, CFrame.new(dropPodRig.Points.NamePlate + Vector3.new(0, 0, -0.14)), model)

	local gui = Instance.new("SurfaceGui")
	gui.Name = "Name"
	gui.Face = Enum.NormalId.Front
	gui.SizingMode = Enum.SurfaceGuiSizingMode.PixelsPerStud
	gui.PixelsPerStud = NameLook.PIXELS_PER_STUD
	gui.LightInfluence = 0
	gui.Brightness = 1.4
	gui.Adornee = plate
	local holder = Instance.new("Frame")
	holder.Name = "Holder"
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale(0.5, 0.5)
	holder.Size = UDim2.fromScale(1, 1)
	holder.BackgroundTransparency = 1
	local unmount, words, color = vide.root(function()
		local text = vide.source("")
		local tint = vide.source(Colors.Ready)
		local lettered = Lettered.Words({
			Name = "Words",
			Text = text,
			-- A player's name.
			IsVerbatim = true,
			Size = NameLook.SIZE,
			Color = tint,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			-- A long name shrinks about the plate's middle.
			MaxWidth = dropPodRig.NAME_PLATE.X * NameLook.PIXELS_PER_STUD * NameLook.ROOM,
		})
		lettered.Parent = holder
		return text, tint
	end)
	holder.Parent = gui
	gui.Parent = plate
	return { Words = words, Color = color, Unmount = unmount }
end

-- A new pod: shut, legs braced, dark. Nil when the model is not in the place. Parent its Model where it is drawn and
-- place it (Place). `isCave`: the one with the drill.
function dropPodRig.New(isCave: boolean?): TRig?
	local template = templateOf(if isCave then CAVE else "DropPod")
	if not template then return nil end

	local model = Instance.new("Model")
	model.Name = "DropPod"
	local heart = Instance.new("Part")
	heart.Name = "Heart"
	heart.Size = Vector3.one
	heart.Transparency = 1
	heart.Anchored = true
	heart.CanCollide = false
	heart.CanQuery = false
	heart.CanTouch = false
	heart.CastShadow = false
	heart.Parent = model
	model.PrimaryPart = heart

	local rig: TRig = {
		Model = model,
		Heart = heart,
		Frame = heart.CFrame,
		RampJoint = nil,
		VisorJoint = nil,
		GlassJoint = nil,
		LegJoints = {},
		LeverJoint = nil,
		BeaconJoint = nil,
		LampJoint = nil,
		Lights = {},
		SlitSurface = nil,
		CabinSurface = nil,
		LampSurface = nil,
		BodySurface = nil,
		ThrustSurface = nil,
		BitJoint = nil,
		CutterJoint = nil,
		Turn = 0,
		DrillSurfaces = {},
		RampVents = nil,
		DrillHeat = -1,
		NamePlate = nil,
		Ramp = 0,
		Visor = 0,
		Legs = 1,
		Lever = 0,
		Beacon = 0,
		Lit = -1,
		Slit = nil,
		IsSlitSet = false,
		Cabin = -1,
		Lamp = -1,
		Heat = -1,
		Thrust = -1,
	}

	local toPod = template:GetPivot():Inverse()
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part, surface = copyOf(source)
		local placed = toPod * source.CFrame
		local name = source.Name
		local light = string.match(name, "^Light(%d+)$")
		if name == "Ramp" then
			rig.RampJoint = hinge(part, heart, placed, model)
		elseif name == "Visor" then
			rig.VisorJoint = hinge(part, heart, placed, model)
		elseif name == "Glass" then
			rig.GlassJoint = hinge(part, heart, placed, model)
		elseif name == "Lever" then
			rig.LeverJoint = hinge(part, heart, placed, model)
		elseif name == "Beacon" then
			rig.BeaconJoint = hinge(part, heart, placed, model)
		elseif name == "Lamp" then
			rig.LampJoint = hinge(part, heart, placed, model)
			rig.LampSurface = surface
		elseif name == "Bit" then
			rig.BitJoint = hinge(part, heart, placed, model)
			if surface then table.insert(rig.DrillSurfaces, surface) end
		elseif name == "Cutter" then
			rig.CutterJoint = hinge(part, heart, placed, model)
		elseif name == "VentsRamp" then
			rig.RampVents = hinge(part, heart, placed, model)
			if surface then table.insert(rig.DrillSurfaces, surface) end
		elseif string.match(name, "^Leg%d$") then
			rig.LegJoints[tonumber(string.sub(name, 4)) :: number] = hinge(part, heart, placed, model)
		else
			ride(part, heart, placed, model)
			if light and surface then
				rig.Lights[tonumber(light) :: number] = surface
			elseif name == "Slit" then
				rig.SlitSurface = surface
			elseif name == "Cabin" then
				rig.CabinSurface = surface
			elseif name == "Thrust" then
				rig.ThrustSurface = surface
			elseif name == "Vents" and surface then
				table.insert(rig.DrillSurfaces, surface)
			elseif name == "Body" then
				rig.BodySurface = surface
				if surface then surface.EmissiveTint = Colors.HullHeat end
			end
		end
	end
	rig.NamePlate = namePlate(heart, model)

	dropPodRig.Lights(rig, 0)
	dropPodRig.Slit(rig, nil)
	dropPodRig.Cabin(rig, 0)
	dropPodRig.Lamp(rig, 0)
	dropPodRig.Heat(rig, 0)
	dropPodRig.Thrust(rig, 0)
	for _, surface in rig.DrillSurfaces do
		surface.EmissiveTint = DRILL_TINT
	end
	dropPodRig.DrillHeat(rig, 0)
	return rig
end

function dropPodRig.Destroy(rig: TRig)
	local plate = rig.NamePlate
	if plate then plate.Unmount() end
	rig.Model:Destroy()
end

-- Its Heart at `frame` (the floor under its middle, door toward -Z), written only when it moved.
function dropPodRig.Place(rig: TRig, frame: CFrame)
	if frame == rig.Frame then return end
	rig.Frame = frame
	rig.Heart.CFrame = frame
end

-- The ramp at `share` of its way down (0 shut, 1 lying on the floor; past 1 or under 0 for a bounce).
function dropPodRig.Ramp(rig: TRig, share: number)
	if math.abs(share - rig.Ramp) < 1e-4 then return end
	rig.Ramp = share
	local turn = CFrame.Angles(Moves.RAMP_OPEN * share, 0, 0)
	if rig.RampJoint then rig.RampJoint.Transform = turn end
	if rig.RampVents then rig.RampVents.Transform = turn end
end

-- The visor at `share` of its way up (0 shut over the doorway, 1 lifted clear).
function dropPodRig.Visor(rig: TRig, share: number)
	if math.abs(share - rig.Visor) < 1e-4 then return end
	rig.Visor = share
	local turn = CFrame.Angles(Moves.VISOR_OPEN * share, 0, 0)
	if rig.VisorJoint then rig.VisorJoint.Transform = turn end
	if rig.GlassJoint then rig.GlassJoint.Transform = turn end
end

-- The legs at `share` of their way down (0 folded up the fins, 1 braced on the floor).
function dropPodRig.Legs(rig: TRig, share: number)
	if math.abs(share - rig.Legs) < 1e-4 then return end
	rig.Legs = share
	local turn = CFrame.Angles(Moves.LEG_FOLD * (1 - share), 0, 0)
	for _, joint in rig.LegJoints do
		joint.Transform = turn
	end
end

-- The lever at `share` of its pull.
function dropPodRig.Lever(rig: TRig, share: number)
	if math.abs(share - rig.Lever) < 1e-4 then return end
	rig.Lever = share
	local joint = rig.LeverJoint
	if joint then joint.Transform = CFrame.Angles(Moves.LEVER_PULL * share, 0, 0) end
end

-- The beacon at `share` of its rise (past 1 for its spring), turned `spin` radians.
function dropPodRig.Beacon(rig: TRig, share: number, spin: number?)
	local turn = spin or 0
	local key = share + turn * 10
	if math.abs(key - rig.Beacon) < 1e-4 then return end
	rig.Beacon = key
	local moved = CFrame.new(0, Moves.BEACON_LIFT * share, 0) * CFrame.Angles(0, turn, 0)
	if rig.BeaconJoint then rig.BeaconJoint.Transform = moved end
	if rig.LampJoint then rig.LampJoint.Transform = moved end
end

-- Its timer: the lowest `lit` of its ten lights on (the pairs up each fin), the rest dark.
function dropPodRig.Lights(rig: TRig, lit: number)
	if lit == rig.Lit then return end
	rig.Lit = lit
	for index, surface in rig.Lights do
		local isOn = index <= lit
		surface.EmissiveStrength = if isOn then Glow.LIGHT else 0
		surface.Color = if isOn then WHITE else Colors.Off
	end
end

-- The strip on each wall in `color` (nil: off).
function dropPodRig.Slit(rig: TRig, color: Color3?)
	if rig.IsSlitSet and color == rig.Slit then return end
	rig.IsSlitSet = true
	rig.Slit = color
	local surface = rig.SlitSurface
	if surface then
		surface.Color = color or Colors.Off
		surface.EmissiveTint = color or WHITE
		surface.EmissiveStrength = if color then Glow.SLIT else 0
	end
	local plate = rig.NamePlate
	if plate then plate.Color(color or Colors.Ready) end
end

-- The lamp over the seat at `glow` (0 to 1).
function dropPodRig.Cabin(rig: TRig, glow: number)
	local stepped = math.round(math.clamp(glow, 0, 1) * 10) / 10
	if stepped == rig.Cabin then return end
	rig.Cabin = stepped
	local surface = rig.CabinSurface
	if not surface then return end
	surface.EmissiveStrength = stepped * Glow.CABIN
	surface.Color = Colors.Off:Lerp(WHITE, stepped)
end

-- The beacon's lamp at `glow` (0 to 1).
function dropPodRig.Lamp(rig: TRig, glow: number)
	local stepped = math.round(math.clamp(glow, 0, 1) * 10) / 10
	if stepped == rig.Lamp then return end
	rig.Lamp = stepped
	local surface = rig.LampSurface
	if not surface then return end
	surface.EmissiveStrength = stepped * Glow.LAMP
	surface.Color = Colors.Off:Lerp(WHITE, stepped)
end

-- The hull's heat (its frame's seams and roof vents) at `heat` (1 out of the sky, 0 cooled), in steps.
function dropPodRig.Heat(rig: TRig, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 24) / 24
	if stepped == rig.Heat then return end
	rig.Heat = stepped
	local surface = rig.BodySurface
	if surface then surface.EmissiveStrength = stepped * Glow.HULL_MAX end
end

-- The bells under it at `power` (0 off, 1 blazing), in steps.
function dropPodRig.Thrust(rig: TRig, power: number)
	local stepped = math.round(math.clamp(power, 0, 1) * 16) / 16
	if stepped == rig.Thrust then return end
	rig.Thrust = stepped
	local surface = rig.ThrustSurface
	if not surface then return end
	surface.EmissiveTint = Colors.Hot:Lerp(Colors.HotPale, stepped * 0.45)
	surface.EmissiveStrength = stepped * Glow.THRUST_MAX
end

-- Its drill turning at `power` (0 still, 1 boring) for `dt` seconds.
function dropPodRig.Drill(rig: TRig, power: number, dt: number)
	if power <= 0 or dt <= 0 then return end
	rig.Turn += power * dt
	if rig.BitJoint then rig.BitJoint.Transform = CFrame.Angles(0, BIT_SPIN * rig.Turn, 0) end
	if rig.CutterJoint then rig.CutterJoint.Transform = CFrame.Angles(0, CUTTER_SPIN * rig.Turn, 0) end
end

-- Its flutes and heat slots at `heat` (0 cold, 1 as it grinds), in steps.
function dropPodRig.DrillHeat(rig: TRig, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * 16) / 16
	if stepped == rig.DrillHeat then return end
	rig.DrillHeat = stepped
	for _, surface in rig.DrillSurfaces do
		surface.EmissiveStrength = stepped * Glow.DRILL_MAX
	end
end

-- The name on its plate.
function dropPodRig.Name(rig: TRig, name: string)
	local plate = rig.NamePlate
	local words = string.upper(name)
	if not plate or plate.Words() == words then return end
	plate.Words(words)
end

-- A point of its own frame (dropPodRig.Points) in the world.
function dropPodRig.At(rig: TRig, point: Vector3): Vector3
	return rig.Frame * point
end

return dropPodRig
