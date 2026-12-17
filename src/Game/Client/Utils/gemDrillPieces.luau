-- The Gem Drill as drawn (gemDrillShow): a copy of the uploaded rig at ReplicatedStorage.Models.Events.GemDrill
-- (Models.md 84: 13 MeshParts on 8 bones, pixel-painted colour and glow maps), its front +Z (EventsService/Kinds/Drill's
-- yaw), its foot the floor under its hole. Every piece rides one anchored Heart, so only the Heart is placed (VFX.md "a
-- thing of many parts rides one part"); the legs, the head's ride down its columns, the string's spin and the flywheels'
-- turn are Motor6D.Transform (never C0 or C1, performance/18). Its lights are its meshes' appearances (loose parts: a
-- write rebuilds nothing), each written only when its stepped value changes: the vein cells of every tank, the beacon's
-- glass, the bit's flutes hot as it grinds, the yellow paint's half glow as the white flash of a bite. The mission's
-- drill (megaDrillShow) is the same rig built as a giant of its own (Assets/models/Missions/MegaDrill), drawn through
-- here too: New's TSpec says which model, how many times its file it is drawn and where its tanks' cells are.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local drillTune = require(ReplicatedStorage.Shared.Utils.drillTune)

local gemDrillPieces = {}

local WHITE = Color3.new(1, 1, 1)

local Palette = table.freeze({
	-- A vein cell not struck and the beacon off: their appearance's Color over grey glass.
	GemOff = Color3.fromRGB(41, 61, 92),
	-- The beacon's states.
	Lamp = Color3.fromRGB(255, 170, 40),
	Alarm = Color3.fromRGB(255, 56, 56),
	Jackpot = Color3.fromRGB(255, 214, 90),
	-- A wreck's paint (its appearance's Color darkens the map).
	Charred = Color3.fromRGB(92, 84, 84),
})
gemDrillPieces.Palette = Palette

-- Its numbers, off the model (Assets/models/Events/GemDrill/rig.json, export_drill/manifest.json), in its file's studs:
-- each drill is drawn its spec's Scale times them.
local Size = table.freeze({
	-- A leg turns this far about its pin's x to stand folded up its corner (0 braced).
	FOLD = math.rad(-143.106),
	-- The head's ride down its columns at the foot of the dig.
	DROP = 4,
	-- Its crown's middle, the beacon's glass, the housing's middle, the stacks' mouths (left; the right is its
	-- mirror).
	CROWN = Vector3.new(0, 12.9, 0),
	BEACON = Vector3.new(0, 13.78, 0),
	HOUSING = Vector3.new(0, 4.9, 0),
	STACK_TOP = Vector3.new(1.25, 9.2, -1.4),
	-- Its body's collider (the skid and the housing; the legs stay walkable), how far over the crown its health bar
	-- stands.
	COLLIDER = Vector3.new(6.4, 13.4, 6.4),
	BAR_UP = 2.2,
})
-- Where its health bar's middle stands off the Heart (the HUD draws it there: HudController/DrillPanel.Overhead).
gemDrillPieces.BAR_AT = (Size.CROWN + Vector3.new(0, Size.BAR_UP, 0)) * drillTune.SCALE

-- Where each leg's ankle stands braced (rig.json's), Leg1 to Leg4: Front Right, Back Right, Back Left, Front Left.
local ANKLES = table.freeze({
	Vector3.new(-4.066, 0.42, 4.066),
	Vector3.new(-4.066, 0.42, -4.066),
	Vector3.new(4.066, 0.42, -4.066),
	Vector3.new(4.066, 0.42, 4.066),
})
-- The order its legs let go in, corner to opposite corner, so the body is braced evenly as each stomps.
local LEG_ORDER = table.freeze({ 1, 3, 2, 4 })

-- Which drill: its model (`Name` under ReplicatedStorage.Models.<Folder>), how many times its file it is drawn, its
-- tanks' cells from the bottom up (how many, the first's middle on the front tank and the step to the next), an unlit
-- cell's colour over its glass, and how far its beacon lights.
export type TSpec = {
	Folder: string,
	Name: string,
	Scale: number,
	Cells: number,
	CellFirst: Vector3,
	CellStep: number,
	CellOff: Color3,
	LightRange: number,
}
local GEM_DRILL: TSpec = table.freeze({
	Folder = "Events",
	Name = "GemDrill",
	Scale = drillTune.SCALE,
	Cells = 4,
	CellFirst = Vector3.new(0, 4.23, 2.8),
	CellStep = 0.46,
	CellOff = Palette.GemOff,
	LightRange = 17.5 * drillTune.SCALE,
})

-- Its glows' EmissiveStrength (the glow map is the colour map's twin: Models.md 84), as drill_views.py's STATES judged
-- them: a struck cell, a flash on the newest, the next cell as it fills (its glass clearing FILL_CLEAR of the way to
-- white); the beacon; the bite's flash on the yellow paint (its half glow); the bit's flutes at full heat.
local Glow = table.freeze({
	VEIN_ON = 0.8,
	VEIN_FLASH = 2.4,
	VEIN_FILL = 0.45,
	FILL_CLEAR = 0.6,
	LAMP_ON = 0.9,
	FLASH = 3,
	HEAT = 9,
})
-- Its beacon's PointLight at full: a glow that stays peaks at 0.35 (VFX.md 86).
local BEACON_LIGHT = 0.35
-- How many steps each is written in.
local Steps = table.freeze({
	VEIN = 12,
	LAMP = 10,
	FLASH = 6,
	HEAT = 24,
})

export type TLeg = { Joint: Motor6D, Ankle: Vector3, Share: number }

export type TDrill = {
	Spec: TSpec,
	Model: Model,
	Heart: Part,
	Body: BasePart?,
	Collider: Part,
	-- In the order they let go (LEG_ORDER).
	Legs: { TLeg },
	Head: Motor6D?,
	Drill: Motor6D?,
	Wheel: Motor6D?,
	Drop: number,
	Spin: number,
	WheelAngle: number,
	-- Each vein's cells, and what was last written of them: lit or not, and its flash or filling, stepped.
	Cells: { SurfaceAppearance },
	CellLit: { boolean },
	CellShown: { number },
	Lamp: SurfaceAppearance?,
	Light: PointLight,
	BeaconColor: Color3,
	BeaconGlow: number,
	-- The yellow-painted parts' appearances, flashed by a bite, and the flash last written.
	Flashing: { SurfaceAppearance },
	Flash: number,
	Bit: SurfaceAppearance?,
	Heat: number,
	-- What a wreck throws: its legs, head, string, flywheels and beacon.
	Thrown: { BasePart },
}

-- The models asked for and not in the place, each warned of once.
local missing: { [string]: boolean } = {}

-- The model of the drill `spec` names, nil (warned of once) where the place does not hold it.
function gemDrillPieces.Template(spec: TSpec): Model?
	if missing[spec.Name] then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local folder = if models then models:FindFirstChild(spec.Folder) else nil
	local found = if folder then folder:FindFirstChild(spec.Name) else nil
	if found and found:IsA("Model") and found:FindFirstChild("Body") then return found end
	if found then
		local inner = found:FindFirstChild(spec.Name, true)
		if inner and inner:IsA("Model") and inner:FindFirstChild("Body") then return inner end
	end
	missing[spec.Name] = true
	warn(`gemDrillPieces: no ReplicatedStorage.Models.{spec.Folder}.{spec.Name}, the drill is drawn as nothing`)
	return nil
end

local function newPart(name: string, size: Vector3): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = WHITE
	part.Transparency = 1
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Massless = true
	return part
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
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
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

-- A frame off the model's own, drawn `scale` times bigger.
local function scaled(frame: CFrame, scale: number): CFrame
	return frame.Rotation + frame.Position * scale
end

-- `part` on a Motor6D off `to` about its source's `Joint` (both where they stand now): its Transform turns it there.
local function hinge(part: BasePart, source: BasePart, to: BasePart, model: Model, scale: number): Motor6D
	local at = source:FindFirstChild("Joint") :: Attachment?
	local pivot = if at then scaled(at.CFrame, scale) else CFrame.identity
	local motor = Instance.new("Motor6D")
	motor.Part0 = to
	motor.Part1 = part
	motor.C0 = to.CFrame:ToObjectSpace(part.CFrame * pivot)
	motor.C1 = pivot
	motor.Parent = part
	part.Parent = model
	return motor
end

-- The model's pieces on the Heart: each placed where the model has it (the Heart at the floor under its hole), the
-- parts on a bone jointed to their parent bone's part, the glows welded to the Root's. Each is grown to the spec's Scale, once,
-- as it is made (never while it is drawn: a MeshPart's Size write rebuilds its cluster).
local function buildFromTemplate(drill: TDrill, template: Model)
	local heart, model, scale = drill.Heart, drill.Model, drill.Spec.Scale
	local pivot = template:GetPivot():Inverse()
	local parts: { [string]: BasePart } = {}
	local sources: { [string]: BasePart } = {}
	for _, source in template:GetChildren() do
		-- The ring's lamp post stands beside the mission's drill in its file: its show takes it from there.
		if not source:IsA("BasePart") or string.sub(source.Name, 1, 5) == "Pylon" then continue end
		local part, surface = copyOf(source)
		part.Size = source.Size * scale
		part.CFrame = heart.CFrame * scaled(pivot * source.CFrame, scale)
		parts[source.Name] = part
		sources[source.Name] = source
		if surface then surface.EmissiveStrength = 0 end
	end

	local body = parts.Body
	if not body then return end
	weld(body, heart, model)
	drill.Body = body
	for name, part in parts do
		local surface = part:FindFirstChildOfClass("SurfaceAppearance")
		if string.sub(name, 1, 4) == "Vein" then
			weld(part, body, model)
			if surface then drill.Cells[tonumber(string.sub(name, 5)) or 1] = surface end
		elseif name == "Lamp" then
			weld(part, body, model)
			drill.Lamp = surface
			drill.Light.Parent = part
		end
	end

	for index, which in LEG_ORDER do
		local leg = parts[`Leg{which}`]
		if not leg then continue end
		local joint = hinge(leg, sources[`Leg{which}`], body, model, scale)
		drill.Legs[index] = { Joint = joint, Ankle = ANKLES[which] * scale, Share = -1 }
	end
	local head = parts.Head
	if head then
		drill.Head = hinge(head, sources.Head, body, model, scale)
		if parts.Drill then drill.Drill = hinge(parts.Drill, sources.Drill, head, model, scale) end
		if parts.Wheel then drill.Wheel = hinge(parts.Wheel, sources.Wheel, head, model, scale) end
	end

	for _, name in { "Body", "Head", "Leg1", "Leg2", "Leg3", "Leg4" } do
		local part = parts[name]
		local surface = if part then part:FindFirstChildOfClass("SurfaceAppearance") else nil
		if surface then table.insert(drill.Flashing, surface) end
	end
	local bit = parts.Drill
	drill.Bit = if bit then bit:FindFirstChildOfClass("SurfaceAppearance") else nil

	for _, name in { "Leg1", "Leg2", "Leg3", "Leg4", "Head", "Wheel", "Drill", "Lamp" } do
		local part = parts[name]
		if part then table.insert(drill.Thrown, part) end
	end
end

-- A new drill, folded for its fall, unlit, parented to nothing (the caller parents its Model). `wanted`: which drill, the
-- Gem Drill with none.
function gemDrillPieces.New(wanted: TSpec?): TDrill
	local spec = wanted or GEM_DRILL
	local model = Instance.new("Model")
	model.Name = spec.Name
	local heart = newPart("Heart", Vector3.one)
	heart.Anchored = true
	heart.Parent = model
	model.PrimaryPart = heart

	-- Players walk round it, never into it; shots and the camera pass it (CanQuery off).
	local collider = newPart("Collider", Size.COLLIDER * spec.Scale)
	collider.CFrame = CFrame.new(0, Size.COLLIDER.Y * spec.Scale / 2, 0)
	weld(collider, heart, model)

	local light = Instance.new("PointLight")
	light.Name = "Beacon"
	light.Range = spec.LightRange
	light.Brightness = 0
	light.Color = Palette.Lamp
	light.Shadows = false
	light.Parent = heart

	local drill: TDrill = {
		Spec = spec,
		Model = model,
		Heart = heart,
		Body = nil,
		Collider = collider,
		Legs = {},
		Head = nil,
		Drill = nil,
		Wheel = nil,
		Drop = 0,
		Spin = 0,
		WheelAngle = 0,
		Cells = {},
		CellLit = {},
		CellShown = {},
		Lamp = nil,
		Light = light,
		BeaconColor = Palette.Lamp,
		BeaconGlow = 0,
		Flashing = {},
		Flash = 0,
		Bit = nil,
		Heat = 0,
		Thrown = {},
	}
	local template = gemDrillPieces.Template(spec)
	if template then buildFromTemplate(drill, template) end
	for index = 1, #drill.Legs do
		gemDrillPieces.Leg(drill, index, 0)
	end

	return drill
end

-- Its heart at `frame` (its foot on the floor under its hole, turned its way).
function gemDrillPieces.Place(drill: TDrill, frame: CFrame)
	drill.Heart.CFrame = frame
end

-- Players bump into it once it stands.
function gemDrillPieces.Solid(drill: TDrill, isSolid: boolean)
	if drill.Collider.CanCollide ~= isSolid then drill.Collider.CanCollide = isSolid end
end

-- The `index`th leg to let go from folded (0) to braced on the floor (1), past 1 driving its foot in.
function gemDrillPieces.Leg(drill: TDrill, index: number, share: number)
	local leg = drill.Legs[index]
	if not leg or math.abs(share - leg.Share) < 1e-4 then return end
	leg.Share = share
	leg.Joint.Transform = CFrame.Angles(Size.FOLD * (1 - share), 0, 0)
end

-- How many legs it has.
function gemDrillPieces.LegCount(drill: TDrill): number
	return #drill.Legs
end

-- Where the `index`th leg's foot stands once braced, in the world.
function gemDrillPieces.ClawAt(drill: TDrill, index: number): Vector3
	local leg = drill.Legs[index]
	local ankle = if leg then leg.Ankle else ANKLES[1] * drill.Spec.Scale
	return (drill.Heart.CFrame * CFrame.new(ankle.X, 0.1, ankle.Z)).Position
end

-- The head ridden `drop` (0 to 1 of its whole ride) down its columns, the string turned `spin` rad and the flywheels
-- `wheel` rad.
function gemDrillPieces.Turn(drill: TDrill, drop: number, spin: number, wheel: number)
	local head, shaft, flywheel = drill.Head, drill.Drill, drill.Wheel
	if head and drop ~= drill.Drop then
		drill.Drop = drop
		head.Transform = CFrame.new(0, -Size.DROP * drill.Spec.Scale * drop, 0)
	end
	if shaft and spin ~= drill.Spin then
		drill.Spin = spin
		shaft.Transform = CFrame.Angles(0, spin, 0)
	end
	if flywheel and wheel ~= drill.WheelAngle then
		drill.WheelAngle = wheel
		flywheel.Transform = CFrame.Angles(0, 0, wheel)
	end
end

-- `lit` of its veins' cells alight on every tank, the newest flashed by `flash` (0 to 1) and the next filling by
-- `filling` (0 to 1: how far it has dug toward it).
function gemDrillPieces.Lamps(drill: TDrill, lit: number, flash: number, filling: number)
	for k, surface in drill.Cells do
		local isLit = k <= lit
		local glow = if isLit then (if k == lit then flash else 0) elseif k == lit + 1 then filling else 0
		local stepped = math.round(math.clamp(glow, 0, 1) * Steps.VEIN) / Steps.VEIN
		if isLit == drill.CellLit[k] and stepped == drill.CellShown[k] then continue end
		drill.CellLit[k] = isLit
		drill.CellShown[k] = stepped
		if isLit then
			surface.Color = WHITE
			surface.EmissiveStrength = Glow.VEIN_ON + stepped * Glow.VEIN_FLASH
		else
			surface.Color = drill.Spec.CellOff:Lerp(WHITE, stepped * Glow.FILL_CLEAR)
			surface.EmissiveStrength = stepped * Glow.VEIN_FILL
		end
	end
end

-- Its beacon in `color`, its glow `glow` (0 off to 1 full).
function gemDrillPieces.Beacon(drill: TDrill, color: Color3, glow: number)
	local stepped = math.round(math.clamp(glow, 0, 1) * Steps.LAMP) / Steps.LAMP
	if color == drill.BeaconColor and stepped == drill.BeaconGlow then return end
	drill.BeaconColor = color
	drill.BeaconGlow = stepped
	local lamp = drill.Lamp
	if lamp then
		lamp.Color = Palette.GemOff:Lerp(color, math.min(stepped * 1.4, 1))
		lamp.EmissiveStrength = Glow.LAMP_ON * stepped
	end
	drill.Light.Color = color
	drill.Light.Brightness = BEACON_LIGHT * stepped
end

-- Its body flashed white by `share` (0 to 1), as a bite lands: the yellow paint's glow.
function gemDrillPieces.Flash(drill: TDrill, share: number)
	local stepped = math.round(math.clamp(share, 0, 1) * Steps.FLASH) / Steps.FLASH
	if stepped == drill.Flash then return end
	drill.Flash = stepped
	for _, surface in drill.Flashing do
		surface.EmissiveStrength = Glow.FLASH * stepped
	end
end

-- Its bit's flutes alight by `heat` (0 cool to 1 white hot).
function gemDrillPieces.Heat(drill: TDrill, heat: number)
	local stepped = math.round(math.clamp(heat, 0, 1) * Steps.HEAT) / Steps.HEAT
	if stepped == drill.Heat then return end
	drill.Heat = stepped
	local bit = drill.Bit
	if bit then bit.EmissiveStrength = Glow.HEAT * stepped * stepped end
end

-- Broken: returns loose copies of what the wreck throws (a thrown copy of a jointed part would come jointed), gone from
-- the drill; the rest charred and dark, its collider and light off. The husk stays where the caller places it
-- until Free.
function gemDrillPieces.Wreck(drill: TDrill): { BasePart }
	local debris = table.create(#drill.Thrown)
	for index, part in drill.Thrown do
		debris[index] = (copyOf(part))
		part:Destroy()
	end
	table.clear(drill.Thrown)
	drill.Legs = {}
	drill.Head, drill.Drill, drill.Wheel, drill.Lamp, drill.Bit = nil, nil, nil, nil, nil
	gemDrillPieces.Lamps(drill, 0, 0, 0)
	gemDrillPieces.Flash(drill, 0)
	local body = drill.Body
	local surface = if body then body:FindFirstChildOfClass("SurfaceAppearance") else nil
	if surface then surface.Color = Palette.Charred end
	drill.Light.Brightness = 0
	gemDrillPieces.Solid(drill, false)

	return debris
end

-- Points on it, in the world: a stack's mouth (`side` 1 its left, -1 its right), its crown's middle, its beacon, its
-- housing's middle, vein `k`'s cell on tank `side` (0 to 3: front, right, back, left) and the hole the bit goes into.
function gemDrillPieces.StackTop(drill: TDrill, side: number): Vector3
	local top = Size.STACK_TOP * drill.Spec.Scale
	return (drill.Heart.CFrame * CFrame.new(top.X * side, top.Y, top.Z)).Position
end

function gemDrillPieces.Crown(drill: TDrill): Vector3
	return (drill.Heart.CFrame * CFrame.new(Size.CROWN * drill.Spec.Scale)).Position
end

function gemDrillPieces.BeaconAt(drill: TDrill): Vector3
	return (drill.Heart.CFrame * CFrame.new(Size.BEACON * drill.Spec.Scale)).Position
end

function gemDrillPieces.Middle(drill: TDrill): Vector3
	return (drill.Heart.CFrame * CFrame.new(Size.HOUSING * drill.Spec.Scale)).Position
end

function gemDrillPieces.LampAt(drill: TDrill, k: number, side: number): Vector3
	local spec = drill.Spec
	local cell = (spec.CellFirst + Vector3.new(0, (math.clamp(k, 1, spec.Cells) - 1) * spec.CellStep, 0)) * spec.Scale
	return (drill.Heart.CFrame * CFrame.Angles(0, -side * math.pi / 2, 0) * CFrame.new(cell)).Position
end

function gemDrillPieces.Hole(drill: TDrill): Vector3
	return drill.Heart.Position
end

-- Its pieces, gone.
function gemDrillPieces.Free(drill: TDrill)
	drill.Model:Destroy()
end

return gemDrillPieces
