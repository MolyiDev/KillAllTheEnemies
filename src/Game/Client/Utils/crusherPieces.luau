-- The Crusher as drawn (EventsController.Crusher through crusherShow, and `Assets/effects/crusher` films it through
-- this module): a copy of the uploaded press at ReplicatedStorage.Models.Events.Crusher (Models.md 86: 13 MeshParts on
-- 4 bones, pixel-painted colour and glow maps), its frame's origin the floor under its middle (crusherTune's heights are
-- over it). Every piece rides one anchored Heart, so only the Heart is placed (VFX.md "a thing of many parts rides one
-- part"); the plate, the ram's sleeve (half as far) and the button slide on Motor6D.Transform (never C0 or C1,
-- performance/18). Its lights are its meshes' appearances (loose parts: a write rebuilds nothing), each written only
-- when its stepped value changes: the gauge's cells, the plate's corner lamps, the thrusters' mouths, the button's cap,
-- the plate's sole's seams heating; and three lights (the heat shining down from the plate, the button, the
-- thrusters) that light the crowd and the floor under it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local crusherTune = require(ReplicatedStorage.Shared.Utils.crusherTune)

local crusherPieces = {}

local Size = crusherTune.Size
-- It is drawn this many times its file (crusherTune): every length off the model below is the file's times it.
local SCALE = crusherTune.SCALE
local WHITE = Color3.new(1, 1, 1)

-- Its look: the house gold and the button's red (the HUD and its count read these), the charge's colours, its lights.
local Palette = table.freeze({
	Gold = Color3.fromRGB(255, 190, 60),
	Charge = Color3.fromRGB(255, 204, 60),
	Red = Color3.fromRGB(255, 56, 56),
	Thrust = Color3.fromRGB(70, 226, 255),
	Glow = Color3.fromRGB(255, 70, 40),
	WhiteHot = Color3.fromRGB(255, 214, 170),
	-- A cell, a lamp and the button off: their appearance's Color over the painted map (crusher_views.py's CELL_OFF,
	-- LAMP_OFF and its button's 0.4).
	CellOff = Color3.new(0.13, 0.17, 0.26),
	LampOff = Color3.new(0.3, 0.26, 0.24),
	ButtonOff = Color3.new(0.4, 0.4, 0.4),
})
crusherPieces.Palette = Palette

-- The gauge: this many cells across each side (Gauge1 to Gauge6, cell k of all four sides one mesh).
local SEGMENTS = 6
crusherPieces.SEGMENTS = SEGMENTS

-- Its numbers, off the model (Assets/models/Events/Crusher/rig.json), as drawn.
local Rig = table.freeze({
	-- The Heart stands at the hull's middle (the count's BillboardGui hangs off it).
	HEART = (Size.HULL_BOTTOM + Size.HULL_TOP) / 2,
	-- The button's travel as it is struck.
	PRESS = 0.9 * SCALE,
	BUTTON_TOP = 36 * SCALE,
	-- The rod's foot in the plate's collar (raised), the barrel's mouth under the hull (fixed), the plate's sole.
	ROD_FOOT = 15.2 * SCALE,
	BARREL_MOUTH = 17.4 * SCALE,
	SOLE = Size.PLATE_UP,
	-- The thrusters' mouths: out along each diagonal, this high.
	MOUTH_OUT = 6.364 * SCALE,
	MOUTH_Y = 19.7 * SCALE,
})

-- Its glows' EmissiveStrength as crusher_views.py's STATES judged them: a lit cell (and the newest one's flash), a
-- lamp, the button at full (`lit` 1), the thrusters at 1, the plate's seams at full heat.
local Glow = table.freeze({
	CELL = 0.9,
	CELL_DIM = 0.3,
	CELL_FLASH = 2.4,
	LAMP = 1,
	BUTTON = 0.6,
	THRUST = 1,
	HEAT = 6.5,
})
-- Its lights at full: the heat down from the plate, the button, the thrusters.
local Lights = table.freeze({
	-- Each peaks at 0.35 at its top step (heat and button 1.5, thrust 1.6): VFX.md 86.
	HEAT = 0.23,
	HEAT_RANGE = 22 * SCALE,
	BUTTON = 0.23,
	BUTTON_RANGE = 17.5 * SCALE,
	THRUST = 0.218,
	THRUST_RANGE = 18 * SCALE,
})
-- How many steps each is written in.
local Steps = table.freeze({
	BUTTON = 20,
	LAMP = 10,
	THRUST = 10,
	HEAT = 24,
	FLASH = 8,
})

export type TCrusher = {
	Model: Model,
	Heart: Part,
	PlateJoint: Motor6D?,
	SleeveJoint: Motor6D?,
	ButtonJoint: Motor6D?,
	-- Its glows' appearances.
	Button: SurfaceAppearance?,
	Cells: { SurfaceAppearance },
	Lamps: { SurfaceAppearance },
	Thrust: SurfaceAppearance?,
	Plate: SurfaceAppearance?,
	HeatLight: Light,
	ButtonLight: Light,
	ThrustLight: Light,
	-- Its thrusters' mouths: an unturned attachment each on the Heart (its -Y the world's down as it hovers).
	Thrusters: { Attachment },
	-- What was last written: the plate's drop, the button's press and glow, each cell's look (stepped), each lamp's,
	-- the thrust's and the heat's.
	Drop: number,
	Press: number,
	Lit: number,
	CellShown: { number },
	CellColor: Color3,
	LampShown: { number },
	ThrustShown: number,
	HeatShown: number,
}

local missingTemplate = false

local function templateOf(): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("Crusher") else nil
	if found and found:IsA("Model") and found:FindFirstChild("Body") then return found end
	if found then
		local inner = found:FindFirstChild("Crusher", true)
		if inner and inner:IsA("Model") and inner:FindFirstChild("Body") then return inner end
	end
	missingTemplate = true
	warn("crusherPieces: no ReplicatedStorage.Models.Events.Crusher, the press is drawn as nothing")
	return nil
end

-- A copy of one of the model's MeshParts, loose and out of every query, its glow off.
local function copyOf(source: BasePart): (BasePart, SurfaceAppearance?)
	local part = source:Clone()
	for _, child in part:GetChildren() do
		if not child:IsA("SurfaceAppearance") then child:Destroy() end
	end
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	local surface = part:FindFirstChildOfClass("SurfaceAppearance")
	if surface then surface.EmissiveStrength = 0 end
	return part, surface
end

-- `part` welded to `to` where it stands now.
local function weld(part: BasePart, to: BasePart, model: Model)
	local joint = Instance.new("Weld")
	joint.Part0 = to
	joint.Part1 = part
	joint.C0 = to.CFrame:ToObjectSpace(part.CFrame)
	joint.Parent = part
	part.Parent = model
end

-- A frame off the model's own, drawn SCALE times bigger.
local function scaled(frame: CFrame): CFrame
	return frame.Rotation + frame.Position * SCALE
end

-- `part` on a Motor6D off `to` about its source's `Joint` (both where they stand now): its Transform slides it there.
local function slider(part: BasePart, source: BasePart, to: BasePart, model: Model): Motor6D
	local at = source:FindFirstChild("Joint") :: Attachment?
	local pivot = if at then scaled(at.CFrame) else CFrame.identity
	local motor = Instance.new("Motor6D")
	motor.Part0 = to
	motor.Part1 = part
	motor.C0 = to.CFrame:ToObjectSpace(part.CFrame * pivot)
	motor.C1 = pivot
	motor.Parent = part
	part.Parent = model
	return motor
end

-- A light, off. A Light's Range is its class's own: the caller sets it.
local function newLight(light: Light, name: string, color: Color3, parent: Instance): Light
	light.Name = name
	light.Color = color
	light.Brightness = 0
	light.Shadows = false
	light.Enabled = false
	light.Parent = parent
	return light
end

-- The model's pieces on the Heart, each where the model has it (the Heart at the hull's middle): the bones' parts on
-- sliders off the Body, the glows welded to their bone's part. Each is grown SCALE times, once, as it is made (never
-- while it is drawn: a MeshPart's Size write rebuilds its cluster).
local function buildFromTemplate(drawn: TCrusher, template: Model)
	local heart, model = drawn.Heart, drawn.Model
	local origin = heart.CFrame * CFrame.new(0, -Rig.HEART, 0)
	local pivot = template:GetPivot():Inverse()
	local parts: { [string]: BasePart } = {}
	local sources: { [string]: BasePart } = {}
	local surfaces: { [string]: SurfaceAppearance } = {}
	for _, source in template:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part, surface = copyOf(source)
		part.Size = source.Size * SCALE
		part.CFrame = origin * scaled(pivot * source.CFrame)
		parts[source.Name] = part
		sources[source.Name] = source
		if surface then surfaces[source.Name] = surface end
	end

	local body = parts.Body
	if not body then return end
	weld(body, heart, model)
	local plate = parts.Plate
	if plate then
		drawn.PlateJoint = slider(plate, sources.Plate, body, model)
		drawn.Plate = surfaces.Plate
		-- Its heat's light shines down from its sole onto the floor and the crowd it is about to crush.
		local under = Instance.new("Attachment")
		under.Name = "Under"
		under.CFrame = plate.CFrame:ToObjectSpace(origin * CFrame.new(0, Rig.SOLE - 0.2, 0))
		under.Parent = plate
		drawn.HeatLight.Parent = under
	end
	if parts.Sleeve then drawn.SleeveJoint = slider(parts.Sleeve, sources.Sleeve, body, model) end
	local button = parts.Button
	if button then
		drawn.ButtonJoint = slider(button, sources.Button, body, model)
		drawn.Button = surfaces.Button
		drawn.ButtonLight.Parent = button
	end
	for index = 1, SEGMENTS do
		local cell = parts[`Gauge{index}`]
		if not cell then continue end
		weld(cell, body, model)
		drawn.Cells[index] = surfaces[`Gauge{index}`]
	end
	for index = 1, 2 do
		local lamp = parts[`Lamp{index}`]
		if not lamp then continue end
		weld(lamp, plate or body, model)
		drawn.Lamps[index] = surfaces[`Lamp{index}`]
	end
	local thrust = parts.Thrust
	if thrust then
		weld(thrust, body, model)
		drawn.Thrust = surfaces.Thrust
	end
end

-- A new press, unlit, its plate raised, out of the world until placed (its Model unparented: the owner parents it).
function crusherPieces.New(): TCrusher
	local model = Instance.new("Model")
	model.Name = "Crusher"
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

	-- The thrusters' mouths on the Heart, unturned: a flame there blows down out of the bell.
	local thrusters: { Attachment } = table.create(4)
	for index, corner in { Vector2.new(-1, 1), Vector2.new(-1, -1), Vector2.new(1, -1), Vector2.new(1, 1) } do
		local mouth = Instance.new("Attachment")
		mouth.Name = "Mouth"
		mouth.Position = Vector3.new(corner.X * Rig.MOUTH_OUT, Rig.MOUTH_Y - Rig.HEART, corner.Y * Rig.MOUTH_OUT)
		mouth.Parent = heart
		thrusters[index] = mouth
	end
	local under = Instance.new("Attachment")
	under.Name = "Under"
	under.Position = Vector3.new(0, Rig.MOUTH_Y - Rig.HEART - SCALE, 0)
	under.Parent = heart

	-- The heat shines down out of the sole only: a PointLight under it lit the sole itself in a hot spot.
	local heat = Instance.new("SpotLight")
	heat.Face = Enum.NormalId.Bottom
	heat.Angle = 150
	heat.Range = Lights.HEAT_RANGE
	local button = Instance.new("PointLight")
	button.Range = Lights.BUTTON_RANGE
	local thrust = Instance.new("PointLight")
	thrust.Range = Lights.THRUST_RANGE

	local drawn: TCrusher = {
		Model = model,
		Heart = heart,
		PlateJoint = nil,
		SleeveJoint = nil,
		ButtonJoint = nil,
		Button = nil,
		Cells = {},
		Lamps = {},
		Thrust = nil,
		Plate = nil,
		HeatLight = newLight(heat, "Heat", Palette.Glow, heart),
		ButtonLight = newLight(button, "Button", Palette.Red, heart),
		ThrustLight = newLight(thrust, "Thrust", Palette.Thrust, under),
		Thrusters = thrusters,
		Drop = 0,
		Press = 0,
		Lit = -1,
		CellShown = table.create(SEGMENTS, -1),
		CellColor = Palette.CellOff,
		LampShown = { -1, -1 },
		ThrustShown = -1,
		HeatShown = -1,
	}
	local template = templateOf()
	if template then buildFromTemplate(drawn, template) end
	return drawn
end

function crusherPieces.Free(drawn: TCrusher)
	drawn.Model:Destroy()
end

-- Its whole frame: `frame` is the floor under its middle (crusherTune's heights are over it), turned and shaken as it
-- flies.
function crusherPieces.Place(drawn: TCrusher, frame: CFrame)
	drawn.Heart.CFrame = frame * CFrame.new(0, Rig.HEART, 0)
end

-- Its frame now: the floor under its middle as last placed.
function crusherPieces.Frame(drawn: TCrusher): CFrame
	return drawn.Heart.CFrame * CFrame.new(0, -Rig.HEART, 0)
end

-- Its plate `drop` studs down from raised (PLATE_UP on the floor), tipped `tilt` (a shudder), the ram's sleeve with
-- it half as far. Written only when it moved.
function crusherPieces.Plate(drawn: TCrusher, drop: number, tilt: CFrame?)
	local rounded = math.round(drop * 200) / 200
	if rounded == drawn.Drop and not tilt then return end
	drawn.Drop = rounded
	local plate = drawn.PlateJoint
	if plate then plate.Transform = CFrame.new(0, -rounded, 0) * (tilt or CFrame.identity) end
	local sleeve = drawn.SleeveJoint
	if sleeve then sleeve.Transform = CFrame.new(0, -rounded / 2, 0) end
end

-- How far the plate is down now (0 raised, PLATE_UP on the floor).
function crusherPieces.DropOf(drawn: TCrusher): number
	return drawn.Drop
end

-- Its button: `lit` 0 dark to 1 bright, past 1 toward white-hot at 2 (its pulse is the owner's), `press` 0 up to 1
-- struck down.
function crusherPieces.Button(drawn: TCrusher, lit: number, press: number)
	local steppedLit = math.round(math.clamp(lit, 0, 2) * Steps.BUTTON) / Steps.BUTTON
	if steppedLit ~= drawn.Lit then
		-- Its light only once it is worth seeing (armed, or struck): written while it is on or going off.
		local share = math.clamp(steppedLit - 0.5, 0, 1.5)
		local wasShare = math.clamp(drawn.Lit - 0.5, 0, 1.5)
		drawn.Lit = steppedLit
		local surface = drawn.Button
		if surface then
			surface.Color = Palette.ButtonOff:Lerp(WHITE, math.min(steppedLit, 1))
			surface.EmissiveStrength = Glow.BUTTON * steppedLit
		end
		if share > 0 or wasShare > 0 then
			drawn.ButtonLight.Brightness = Lights.BUTTON * share
			drawn.ButtonLight.Enabled = share > 0
		end
	end
	local steppedPress = math.round(press * 20) / 20
	if steppedPress == drawn.Press then return end
	drawn.Press = steppedPress
	local joint = drawn.ButtonJoint
	if joint then joint.Transform = CFrame.new(0, -Rig.PRESS * steppedPress, 0) end
end

-- One cell at `look` (0 off, 1 dim, 2 lit, 2 + k the newest's flash in Steps.FLASH steps) in `color`.
local function paintCell(drawn: TCrusher, index: number, look: number, color: Color3)
	local surface = drawn.Cells[index]
	if not surface then return end
	if look <= 0 then
		surface.Color = Palette.CellOff
		surface.EmissiveStrength = 0
	elseif look == 1 then
		surface.Color = Palette.CellOff:Lerp(color, 0.45)
		surface.EmissiveStrength = Glow.CELL_DIM
	else
		local flash = (look - 2) / Steps.FLASH
		surface.Color = color:Lerp(WHITE, flash * 0.6)
		surface.EmissiveStrength = Glow.CELL + (Glow.CELL_FLASH - Glow.CELL) * flash
	end
end

-- Its gauges: `filled` cells of SEGMENTS lit in `color` (half a cell past a whole one lights it dimly), the rest dark;
-- the newest lit cell flashing white by `flash` (1 just lit, fading to 0).
function crusherPieces.Gauge(drawn: TCrusher, filled: number, color: Color3, flash: number?)
	local stepped = math.floor(filled * 2) / 2
	local newest = math.floor(stepped)
	local flashStep = math.round(math.clamp(flash or 0, 0, 1) * Steps.FLASH)
	local isNewColor = color ~= drawn.CellColor
	drawn.CellColor = color
	for index = 1, SEGMENTS do
		local share = stepped - (index - 1)
		local look = if share >= 1 then 2 + (if index == newest then flashStep else 0) elseif share > 0 then 1 else 0
		if look == drawn.CellShown[index] and not isNewColor then continue end
		drawn.CellShown[index] = look
		paintCell(drawn, index, look, color)
	end
end

local function paintLamp(drawn: TCrusher, index: number, on: number)
	local stepped = math.round(math.clamp(on, 0, 1) * Steps.LAMP) / Steps.LAMP
	if stepped == drawn.LampShown[index] then return end
	drawn.LampShown[index] = stepped
	local surface = drawn.Lamps[index]
	if not surface then return end
	surface.Color = Palette.LampOff:Lerp(WHITE, stepped)
	surface.EmissiveStrength = Glow.LAMP * stepped
end

-- Its corner lamps, each `on` 0 to 1 (1 and 2 blink apart: opposite corners each).
function crusherPieces.Lamps(drawn: TCrusher, first: number, second: number)
	paintLamp(drawn, 1, first)
	paintLamp(drawn, 2, second)
end

-- Its thrusters' glow, 0 to 1 (more as it brakes, slams and lifts off).
function crusherPieces.Thrust(drawn: TCrusher, glow: number)
	local stepped = math.round(math.clamp(glow, 0, 2.5) * Steps.THRUST) / Steps.THRUST
	if stepped == drawn.ThrustShown then return end
	drawn.ThrustShown = stepped
	local surface = drawn.Thrust
	if surface then surface.EmissiveStrength = Glow.THRUST * stepped end
	drawn.ThrustLight.Brightness = Lights.THRUST * math.min(stepped, 1.6)
	drawn.ThrustLight.Enabled = stepped > 0
end

-- Its plate's sole: 0 cold to 1 glowing hot, past 1 toward white-hot at 2 (as it falls, and as it drops onto the
-- crowd). Its light reddens the floor and the crowd under it.
function crusherPieces.Underglow(drawn: TCrusher, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 2) * Steps.HEAT) / Steps.HEAT
	if stepped == drawn.HeatShown then return end
	-- Its colour moves only past 1 (toward white-hot): under it, written once on the way back.
	local isNewColor = stepped > 1 or drawn.HeatShown > 1
	drawn.HeatShown = stepped
	local color = Palette.Glow:Lerp(Palette.WhiteHot, math.clamp(stepped - 1, 0, 1))
	local surface = drawn.Plate
	local light = drawn.HeatLight
	if isNewColor then
		light.Color = color
		if surface then surface.EmissiveTint = color end
	end
	if surface then surface.EmissiveStrength = Glow.HEAT * math.min(stepped, 1.4) end
	light.Brightness = Lights.HEAT * math.min(stepped, 1.5)
	light.Enabled = stepped > 0
end

-- Where its parts are in the world now: its button's top; the rod's foot on the plate (steam vents out of it as the
-- plate rises); the barrel's mouth under the hull (the ram's steam slits).
function crusherPieces.ButtonTop(drawn: TCrusher): Vector3
	return (crusherPieces.Frame(drawn) * CFrame.new(0, Rig.BUTTON_TOP, 0)).Position
end

function crusherPieces.PistonFoot(drawn: TCrusher): Vector3
	return (crusherPieces.Frame(drawn) * CFrame.new(0, Rig.ROD_FOOT - drawn.Drop, 0)).Position
end

function crusherPieces.BarrelMouth(drawn: TCrusher): Vector3
	return (crusherPieces.Frame(drawn) * CFrame.new(0, Rig.BARREL_MOUTH, 0)).Position
end

return crusherPieces
