-- The Boulder Run's boulder as drawn (boulderRunShow): a copy of the uploaded model at
-- ReplicatedStorage.Models.Events.BoulderRun (Models.md 87: stones round a molten heart under a mask of darker rock,
-- pixel-painted colour and glow maps), moved by boulderRunShape's numbers (generated with the model). Two things, as
-- the model is: the ROCK, which rolls (the Heart and its stones, each stone pushed out along its own line as it
-- cracks, rattles, swells or is knocked loose), and the FACE, which does not (the mask and the maw, the jaw that drops,
-- the brows that tip, the eyes that slide), slid over the front of the rock the way it rolls and ridden forward as its
-- stones open so they never come through it. Each rides one anchored hub (VFX.md "a thing of many parts rides one
-- part"); what moves is a Motor6D's Transform (never C0 or C1, performance/18), written only on a new pixel of the map
-- or a new step of the pose. Its glows are its meshes' appearances (loose parts: a write rebuilds nothing), stepped.
-- Grown with Model:ScaleTo. The mark over the player it hunts is boulderRunMark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local boulderRunShape = require(script.Parent.boulderRunShape)

local boulderRunPieces = {}

-- The radius it is drawn at when its model is as built (BoulderRunCore's at size 0): the rock's furthest corner is
-- boulderRunShape.REACH, its flats a little nearer, so it rolls on its stones.
local RADIUS = 3.5
local WHITE = Color3.new(1, 1, 1)

local Palette = table.freeze({
	-- What its appearance's Color takes the lit paint (the heart, the maw) down to, cold (views.py's COLD).
	Cold = Color3.new(0.26, 0.2, 0.42),
	-- Its light, warm to white-hot.
	Warm = Color3.fromRGB(255, 110, 30),
	White = Color3.fromRGB(255, 240, 200),
	-- Its eyes' gold reddened in a rage (their appearance's Color over the gold).
	Rage = Color3.fromRGB(255, 70, 40),
})

local Tune = table.freeze({
	-- Pixels of its map a stud as built: a stone and the face move a whole one at a time.
	PIXELS = 11,
	-- Each stone's own share of an opening, so they do not open as one shell.
	STONE_REACH = NumberRange.new(0.8, 1.2),
	-- A rattle: each stone on its own wobble this fast (a second).
	RATTLE_RATE = 23,
	-- Glow steps, and its glow strength at its heats (views.py's `heat` sheet: asleep, idle, rolling fast, white-hot).
	HEAT_STEPS = 24,
	GLOW_IDLE = 0.45,
	GLOW_FAST = 1,
	GLOW_WHITE = 1.9,
	-- The heats (boulderRunShow's) those glows are at: idle and full speed.
	HEAT_IDLE = 0.18,
	HEAT_FAST = 0.8,
	-- Its light: brightness at full heat (a glow that stays peaks at 0.35: VFX.md 86), range in radii.
	LIGHT = 0.35,
	LIGHT_RANGE = 6.5,
	-- The eyes: lit this bright, white-hot this much more in a rage; their steps.
	EYE_GLOW = 1.2,
	EYE_RAGE = 1.4,
	EYE_STEPS = 12,
	-- The pose's steps each way: the eyes' slide, the brows' turn and lift, the jaw.
	LOOK_STEPS = 8,
	POSE_STEPS = 16,
})

-- The stones' lines and the face's joints.
local OPEN = boulderRunShape.OPEN
local JOINTS = boulderRunShape.JOINTS

export type TStone = {
	Joint: Motor6D,
	Line: Vector3,
	Reach: number,
	-- Its own wobble's phase, and its opening as last written (pixels).
	Phase: number,
	Pixel: number,
}

export type TBoulder = {
	Rock: Model,
	Hub: Part,
	FaceModel: Model,
	FaceHub: Part,
	Stones: { TStone },
	-- Its parts as templates to throw as it bursts (meteorFx.ThrowPlate copies each).
	Thrown: { BasePart },
	-- What is lit by heat: the heart and the maw (Color and glow), the stones (their seams' glow alone).
	Lit: { SurfaceAppearance },
	Seams: { SurfaceAppearance },
	Eyes: { SurfaceAppearance },
	Light: PointLight?,
	Jaw: Motor6D?,
	-- Left then right.
	Brows: { Motor6D },
	EyeJoints: { Motor6D },
	Scale: number,
	-- The face ridden forward of the rock (pixels), the glows and the pose as last written (their steps).
	Ahead: number,
	HeatStep: number,
	EyeStep: number,
	PoseKey: number,
}

local missingTemplate = false

local function templateOf(): Model?
	if missingTemplate then return nil end
	local models = ReplicatedStorage:FindFirstChild("Models")
	local events = if models then models:FindFirstChild("Events") else nil
	local found = if events then events:FindFirstChild("BoulderRun") else nil
	if found and found:IsA("Model") and found:FindFirstChild("Rock") then return found end
	-- A film mounts the model file as a folder holding it.
	if found then
		local inner = found:FindFirstChild("BoulderRun", true)
		if inner and inner:IsA("Model") and inner:FindFirstChild("Rock") then return inner end
	end
	missingTemplate = true
	warn("boulderRunPieces: no ReplicatedStorage.Models.Events.BoulderRun, the boulder is drawn as nothing")
	return nil
end

local function newPart(name: string, size: Vector3, color: Color3, material: Enum.Material?): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.Color = color
	part.Material = material or Enum.Material.Plastic
	part.TopSurface = Enum.SurfaceType.Smooth
	part.BottomSurface = Enum.SurfaceType.Smooth
	part.Anchored = false
	part.Massless = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	return part
end

local function newHub(name: string): Part
	local hub = newPart(name, Vector3.one * 0.2, WHITE, nil)
	hub.Transparency = 1
	hub.Anchored = true
	return hub
end

-- A copy of one of the model's MeshParts, loose and out of every query.
local function copyOf(source: BasePart): (BasePart, SurfaceAppearance?)
	local part = source:Clone()
	part.Anchored = false
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	return part, part:FindFirstChildOfClass("SurfaceAppearance")
end

-- `part` on a Motor6D off `hub` about `pivot` (the hub's space; both where they stand now): its Transform moves it
-- in that frame. The joint lives on the hub, so a copy of the part (a thrown stone) carries none.
local function hinge(part: BasePart, hub: BasePart, pivot: CFrame): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = part.Name
	motor.Part0 = hub
	motor.Part1 = part
	motor.C0 = pivot
	motor.C1 = part.CFrame:ToObjectSpace(hub.CFrame * pivot)
	motor.Parent = hub
	return motor
end

-- The model's rock and face on the two hubs, each where the model has it about the rock's middle (both hubs at the
-- origin).
local function buildFromTemplate(boulder: TBoulder, template: Model)
	local random = Random.new(20261211)
	local rockFolder, faceFolder = template:FindFirstChild("Rock"), template:FindFirstChild("Face")
	if not rockFolder or not faceFolder then return end

	for _, source in rockFolder:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part, surface = copyOf(source)
		part.CFrame = source.CFrame
		local line = boulderRunShape.STONES[source.Name]
		if line then
			-- A stone moves along its own line: its joint is the hub's own frame.
			local joint = hinge(part, boulder.Hub, CFrame.identity)
			table.insert(boulder.Stones, {
				Joint = joint,
				Line = line,
				Reach = random:NextNumber(Tune.STONE_REACH.Min, Tune.STONE_REACH.Max),
				Phase = random:NextNumber(0, 2 * math.pi),
				Pixel = 0,
			})
			table.insert(boulder.Thrown, part)
			if surface then table.insert(boulder.Seams, surface) end
		elseif source.Name == "Heart" then
			hinge(part, boulder.Hub, CFrame.identity)
			if surface then table.insert(boulder.Lit, surface) end
			local light = Instance.new("PointLight")
			light.Color = Palette.Warm
			light.Range = RADIUS * Tune.LIGHT_RANGE
			light.Brightness = 0
			light.Shadows = false
			light.Parent = part
			boulder.Light = light
		end
		part.Parent = boulder.Rock
	end

	local parts: { [string]: BasePart } = {}
	for _, source in faceFolder:GetChildren() do
		if not source:IsA("BasePart") then continue end
		local part, surface = copyOf(source)
		part.CFrame = source.CFrame
		parts[source.Name] = part
		part.Parent = boulder.FaceModel
		if not surface then continue end
		if source.Name == "Maw" then table.insert(boulder.Lit, surface) end
		if source.Name == "EyeL" or source.Name == "EyeR" then table.insert(boulder.Eyes, surface) end
	end
	for name, part in parts do
		local joint = JOINTS[name]
		local motor = hinge(part, boulder.FaceHub, joint or CFrame.identity)
		if name == "Jaw" then
			boulder.Jaw = motor
		elseif name == "BrowL" then
			boulder.Brows[1] = motor
		elseif name == "BrowR" then
			boulder.Brows[2] = motor
		elseif name == "EyeL" then
			boulder.EyeJoints[1] = motor
		elseif name == "EyeR" then
			boulder.EyeJoints[2] = motor
		end
	end
end

-- A new boulder, unparented, its hubs at the origin, cold and shut.
function boulderRunPieces.New(): TBoulder
	local rock = Instance.new("Model")
	rock.Name = "BoulderRock"
	local hub = newHub("Hub")
	hub.Parent = rock
	rock.PrimaryPart = hub
	local face = Instance.new("Model")
	face.Name = "BoulderFace"
	local faceHub = newHub("FaceHub")
	faceHub.Parent = face
	face.PrimaryPart = faceHub

	local boulder: TBoulder = {
		Rock = rock,
		Hub = hub,
		FaceModel = face,
		FaceHub = faceHub,
		Stones = {},
		Thrown = {},
		Lit = {},
		Seams = {},
		Eyes = {},
		Light = nil,
		Jaw = nil,
		Brows = {},
		EyeJoints = {},
		Scale = 1,
		Ahead = 0,
		HeatStep = -1,
		EyeStep = -1,
		PoseKey = -1,
	}
	local template = templateOf()
	if template then buildFromTemplate(boulder, template) end
	return boulder
end

function boulderRunPieces.Parent(boulder: TBoulder, parent: Instance?)
	boulder.Rock.Parent = parent
	boulder.FaceModel.Parent = parent
end

-- Its rock at `rock` (its middle, turned as it has rolled) and its face at `face` (its middle, -Z the way it looks),
-- ridden forward of the rock as far as its stones stand out (Open, which runs first).
function boulderRunPieces.Place(boulder: TBoulder, rock: CFrame, face: CFrame)
	boulder.Hub.CFrame = rock
	local ahead = boulder.Ahead
	boulder.FaceHub.CFrame = if ahead > 0
		then face * CFrame.new(0, 0, -ahead / Tune.PIXELS * boulderRunShape.FACE_OUT * boulder.Scale)
		else face
end

-- Drawn at `radius` (studs): both of it scaled from RADIUS. Written only when it changes; the caller steps it.
function boulderRunPieces.Size(boulder: TBoulder, radius: number)
	local scale = radius / RADIUS
	if math.abs(scale - boulder.Scale) < 1e-3 then return end
	boulder.Scale = scale
	boulder.Rock:ScaleTo(scale)
	boulder.FaceModel:ScaleTo(scale)
	local light = boulder.Light
	if light then light.Range = radius * Tune.LIGHT_RANGE end
	-- Every joint's Transform was written at the old scale: written again on the next Open and Face.
	for _, stone in boulder.Stones do
		stone.Pixel = -1
	end
	boulder.PoseKey = -1
end

-- Its stones pushed out along their lines (studs as built, each to at most boulderRunShape.OPEN, its point still in
-- the heart): `out` all of them (each its own share of it), `rattle` each on its own wobble at `clock`, and `blow` (a
-- way in the rock's own space, its length in studs) those facing it knocked loose, the nearest the furthest.
function boulderRunPieces.Open(boulder: TBoulder, out: number, rattle: number, blow: Vector3, clock: number)
	local scale = boulder.Scale
	local blowLength = blow.Magnitude
	local blowWay = if blowLength > 1e-3 then blow / blowLength else Vector3.zero
	local most = 0
	for _, stone in boulder.Stones do
		local open = out * stone.Reach
		if rattle > 0 then
			open += rattle * (0.5 + 0.5 * math.sin(clock * Tune.RATTLE_RATE + stone.Phase))
		end
		if blowLength > 0 then
			local facing = math.max(stone.Line:Dot(blowWay), 0)
			open += blowLength * facing * facing
		end
		local pixel = math.round(math.clamp(open, 0, OPEN) * Tune.PIXELS)
		if pixel > most then most = pixel end
		if pixel == stone.Pixel then continue end
		stone.Pixel = pixel
		stone.Joint.Transform = CFrame.new(stone.Line * (pixel / Tune.PIXELS * scale))
	end
	boulder.Ahead = most
end

-- Its heart, maw, seams and light at `heat` (0 cold, 0.18 idle, 0.8 full speed, 1 white-hot: boulderRunShow's),
-- stepped: under its idle glow the lit paint is dimmed toward cold through Color too.
function boulderRunPieces.Heat(boulder: TBoulder, heat: number)
	local step = math.round(math.clamp(heat, 0, 1) * Tune.HEAT_STEPS)
	if step == boulder.HeatStep then return end
	boulder.HeatStep = step
	local share = step / Tune.HEAT_STEPS
	local glow: number
	if share < Tune.HEAT_IDLE then
		glow = Tune.GLOW_IDLE * share / Tune.HEAT_IDLE
	elseif share < Tune.HEAT_FAST then
		glow = Tune.GLOW_IDLE
			+ (Tune.GLOW_FAST - Tune.GLOW_IDLE) * (share - Tune.HEAT_IDLE) / (Tune.HEAT_FAST - Tune.HEAT_IDLE)
	else
		glow = Tune.GLOW_FAST + (Tune.GLOW_WHITE - Tune.GLOW_FAST) * (share - Tune.HEAT_FAST) / (1 - Tune.HEAT_FAST)
	end
	local tint = Palette.Cold:Lerp(WHITE, math.min(glow, 1))
	for _, surface in boulder.Lit do
		surface.Color = tint
		surface.EmissiveStrength = glow
	end
	for _, surface in boulder.Seams do
		surface.EmissiveStrength = glow
	end
	local light = boulder.Light
	if not light then return end
	light.Brightness = share * share * Tune.LIGHT
	light.Color = Palette.Warm:Lerp(Palette.White, math.max(share - Tune.HEAT_FAST, 0) / (1 - Tune.HEAT_FAST))
end

-- Its eyes lit `lit` (0 dark, 1 awake) and reddened `rage` (0 their gold, 1 red-hot), stepped.
function boulderRunPieces.Eyes(boulder: TBoulder, lit: number, rage: number)
	local litStep = math.round(math.clamp(lit, 0, 1) * Tune.EYE_STEPS)
	local rageStep = math.round(math.clamp(rage, 0, 1) * Tune.EYE_STEPS)
	local step = litStep * (Tune.EYE_STEPS + 1) + rageStep
	if step == boulder.EyeStep then return end
	boulder.EyeStep = step
	local litShare, rageShare = litStep / Tune.EYE_STEPS, rageStep / Tune.EYE_STEPS
	local color = Palette.Cold:Lerp(WHITE, litShare):Lerp(Palette.Rage, rageShare)
	local glow = litShare * (Tune.EYE_GLOW + Tune.EYE_RAGE * rageShare)
	for _, surface in boulder.Eyes do
		surface.Color = color
		surface.EmissiveStrength = glow
	end
end

-- Its face's joints, posed at its scale from Face's steps (each a whole number of LOOK_STEPS or POSE_STEPS).
local function pose(boulder: TBoulder, lookX: number, lookY: number, brow: number, lift: number, gape: number)
	local scale = boulder.Scale
	local look = boulderRunShape.LOOK * scale / Tune.LOOK_STEPS
	-- An eye's joint has x toward the boulder's own left (the model's): the face frame's +X is its right.
	local slide = CFrame.new(-lookX * look, lookY * look, 0)
	for _, joint in boulder.EyeJoints do
		joint.Transform = slide
	end
	local turn = brow / Tune.POSE_STEPS
	local degrees = if turn > 0 then boulderRunShape.BROW_FURIOUS else boulderRunShape.BROW_STARTLED
	local up = CFrame.new(0, lift / Tune.POSE_STEPS * boulderRunShape.BROW_LIFT * scale, 0)
	for i, joint in boulder.Brows do
		local side = if i == 1 then 1 else -1
		joint.Transform = up * CFrame.Angles(0, 0, math.rad(side * -turn * degrees))
	end
	local jaw = boulder.Jaw
	if jaw then jaw.Transform = CFrame.Angles(math.rad(boulderRunShape.JAW_OPEN * gape / Tune.POSE_STEPS), 0, 0) end
end

-- Its face: the eyes slid `lookX`, `lookY` (-1 to 1, the face frame's right and up) toward what it looks at, the
-- brows tipped `brow` (-1 startled, their inner ends up, to 1 furious) and lifted `lift` (0 to 1), the jaw dropped
-- `gape` (0 to 1). Posed in whole steps, the joints written only when one moves.
function boulderRunPieces.Face(
	boulder: TBoulder,
	lookX: number,
	lookY: number,
	brow: number,
	lift: number,
	gape: number
)
	local looks, steps = Tune.LOOK_STEPS, Tune.POSE_STEPS
	local x, y = math.round(math.clamp(lookX, -1, 1) * looks), math.round(math.clamp(lookY, -1, 1) * looks)
	local b, l = math.round(math.clamp(brow, -1, 1) * steps), math.round(math.clamp(lift, 0, 1) * steps)
	local g = math.round(math.clamp(gape, 0, 1) * steps)
	-- One whole number for the pose: each step shifted to start at 0, in a place of its own.
	local key = (((x + looks) * (2 * looks + 1) + y + looks) * (2 * steps + 1) + b + steps) * (steps + 1) + l
	key = key * (steps + 1) + g
	if key == boulder.PoseKey then return end
	boulder.PoseKey = key
	pose(boulder, x, y, b, l, g)
end

-- Its stones, as templates to throw as it bursts (meteorFx.ThrowPlate copies each where it stands, glowing as it is).
function boulderRunPieces.Stones(boulder: TBoulder): { BasePart }
	return boulder.Thrown
end

function boulderRunPieces.Free(boulder: TBoulder)
	boulder.Rock:Destroy()
	boulder.FaceModel:Destroy()
end

-- Where its parts live: outside Workspace.Arena (nothing aims at or lands on them).
function boulderRunPieces.Folder(): Folder
	local found = Workspace:FindFirstChild("BoulderRun")
	if found and found:IsA("Folder") then return found end
	local made = Instance.new("Folder")
	made.Name = "BoulderRun"
	made.Parent = Workspace
	return made
end

return boulderRunPieces
