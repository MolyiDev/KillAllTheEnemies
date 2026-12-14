--!nonstrict
-- An event drawn as its own models (TEvent.Picture): its pieces copied from ReplicatedStorage.Models.Events
-- (Studio-owned in the Game, Lobby and AFK places), posed and lit as a run shows them, in GunPicture's two
-- ViewportFrames (the models and their shadow). Every picture of one turns about its up (a card's turntable, the
-- stage's drag), so it is framed level inside an unseen room as wide as its widest turn and as tall as its pitched
-- view, then seen over by its view's pitch. An event with no picture, or in a place without its models, has none: the
-- index draws its mark.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local meteorLayouts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.meteorLayouts)
local meteorShapes = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.meteorShapes)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local source = vide.source

type TEvent = TData.TEvent

-- The models face -Z, and GunPicture.FromModel looks at a model's +Z from yaw 0: half a turn more brings a front round.
local FRONT_YAW_DEG = 180
local WHITE = Color3.new(1, 1, 1)

-- The chest as it pays, settled (huntPieces' pop): the lid thrown open past upright, the hasp hanging off it across
-- the mouth, the loot lifted (studs: huntPieces' 0.12 of the chest's units, 1.25 studs a unit).
local Chest = table.freeze({ LID_DEG = 106, LOCK_DEG = -88, LOOT_UP = 0.15 * 1.25 })
-- A meteor's crystal: the cluster of this layout in this colourway's colours (meteorLayouts).
local Crystal = table.freeze({ LAYOUT = "Spire", PALETTE = "Rose" })
-- A falling meteor: this plain layout in this colourway, its plates opened this share of meteorShapes.OPEN so the
-- burning heart shows between them, as it does on its way down (meteorPieces).
local Meteor = table.freeze({ LAYOUT = "Ember", WAY = "fire", OPEN = 0.5 })

-- A card's turntable: under the hand it winds up to SPEED (degrees a second) at RAMP a second; let go, it springs to
-- the nearest whole turn, facing you again. A whirl (a reveal) flicks it WHIRL degrees a second: past half a turn on
-- the spring (about 180 * 2 pi / HOME_PERIOD / 0.55 at this damping), so it is carried on round to the next.
local Turntable = table.freeze({
	SPEED = 80,
	RAMP = 5,
	WHIRL = 3000,
	HOME_PERIOD = 0.8,
	HOME_DAMPING = 0.5,
	-- Settled once this close (degrees) and this slow (degrees a second).
	REST = 0.05,
	REST_SPEED = 1,
	-- A frame longer than this is stepped as this long, so a hitch does not fling the spring.
	MAX_STEP = 1 / 30,
})
local HOME_STIFFNESS = (2 * math.pi / Turntable.HOME_PERIOD) ^ 2
local HOME_FRICTION = 2 * Turntable.HOME_DAMPING * 2 * math.pi / Turntable.HOME_PERIOD

local EventPicture = {}

-- By event Id: its picture, or false when it has none here.
local cache: { [number]: GunPicture.TPicture | false } = {}

-- ReplicatedStorage.Models.Events' instance at `path` ("CrystalSiege/SiegeTurret"), or nil.
local function eventModel(path: string): Instance?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local node = if models then models:FindFirstChild("Events") else nil
	for _, name in string.split(path, "/") do
		node = if node then node:FindFirstChild(name) else nil
	end
	return node
end

-- The entry of `list` called `name`, or nil.
local function named<T>(list: { T }, name: string): T?
	for _, each in list do
		if (each :: any).Name == name then return each end
	end
	return nil
end

-- A copy of `folder`'s colourway `way`'s mesh `name`, or nil.
local function meshOf(folder: Instance, way: string, name: string): BasePart?
	local colours = folder:FindFirstChild(way)
	local template = if colours then colours:FindFirstChild(name) else nil
	return if template and template:IsA("BasePart") then template:Clone() else nil
end

-- `part` turned `degrees` about its Joint attachment's X (the bones' hinges), after `frame` moved what it hangs off.
local function hinged(part: BasePart?, degrees: number, frame: CFrame): CFrame?
	if not part then return nil end
	local joint = part:FindFirstChild("Joint")
	if not joint or not joint:IsA("Attachment") then return nil end
	local hinge = frame * joint.WorldCFrame
	return hinge * CFrame.Angles(math.rad(degrees), 0, 0) * joint.WorldCFrame:Inverse() * part.CFrame
end

-- The poses a piece may name (TEventPiece.Pose): each takes the model at its path and returns a new Model of it posed.
local POSES: { [string]: (Instance) -> Model? } = {
	ChestOpen = function(chest: Instance): Model?
		if not chest:IsA("Model") then return nil end
		local copy = chest:Clone()
		local lid = copy:FindFirstChild("Lid") :: BasePart?
		local lock = copy:FindFirstChild("Lock") :: BasePart?
		local loot = copy:FindFirstChild("Loot") :: BasePart?
		local lidFrame = hinged(lid, Chest.LID_DEG, CFrame.identity)
		local lockFrame = if lid and lidFrame
			then hinged(lock, Chest.LOCK_DEG, lidFrame * lid.CFrame:Inverse())
			else nil
		if lid and lidFrame then lid.CFrame = lidFrame end
		if lock and lockFrame then lock.CFrame = lockFrame end
		if loot then
			loot.CFrame += Vector3.yAxis * Chest.LOOT_UP
		end
		return copy
	end,
	-- The crystal as it stands out of its crater, on its rock.
	MeteorCrystal = function(folder: Instance): Model?
		local layout = named(meteorLayouts.LAYOUTS, Crystal.LAYOUT)
		local palette = meteorLayouts.PALETTES[Crystal.PALETTE]
		if not layout or not palette then return nil end
		local model = Instance.new("Model")
		local rock = meshOf(folder, palette[1], layout.Rock)
		if rock then
			rock.CFrame = CFrame.new(meteorLayouts.MIDDLES[layout.Rock] or Vector3.yAxis)
			rock.Parent = model
		end
		for _, prism in layout.Prisms do
			local part = meshOf(folder, palette[prism.Colour], prism.Kind)
			if not part then continue end
			local middle = meteorLayouts.MIDDLES[prism.Kind] or Vector3.new(0, part.Size.Y / 2, 0)
			part.CFrame = prism.Foot * CFrame.new(middle)
			part.Parent = model
		end
		return model
	end,
	-- A meteor on its way down, its plates standing out from its heart.
	Meteor = function(folder: Instance): Model?
		local layout = named(meteorShapes.LAYOUTS, Meteor.LAYOUT)
		if not layout then return nil end
		local model = Instance.new("Model")
		local heart = meshOf(folder, Meteor.WAY, "Heart")
		if heart then
			heart.CFrame = CFrame.new(meteorShapes.HEART)
			heart.Parent = model
		end
		for _, index in layout.Plates do
			local plate = meteorShapes.PLATES[index]
			local part = meshOf(folder, Meteor.WAY, plate.Name)
			if not part then continue end
			part.CFrame = CFrame.new(plate.Middle + plate.Line * meteorShapes.OPEN * Meteor.OPEN)
			part.Parent = model
		end
		return model
	end,
}

-- Lights `root`'s glows as `glows` says (TEventPiece.Glows).
local function light(root: Instance, glows: { [string]: number })
	for _, surface in root:GetDescendants() do
		if not surface:IsA("SurfaceAppearance") then continue end
		local parent = surface.Parent
		local name = if parent then parent.Name else ""
		for pattern, strength in glows do
			if not string.match(name, `^{pattern}$`) then continue end
			surface.EmissiveStrength = strength
			surface.Color = WHITE
			break
		end
	end
end

-- The unseen room a picture is framed in: as wide as its widest turn about the up through its middle, and as tall as
-- it is seen from `pitchDeg` over.
local function room(model: Model, pitchDeg: number): Part?
	local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
	for _, part in model:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		local cframe, half = part.CFrame, part.Size / 2
		local reach = Vector3.new(
			math.abs(cframe.XVector.X) * half.X
				+ math.abs(cframe.YVector.X) * half.Y
				+ math.abs(cframe.ZVector.X) * half.Z,
			math.abs(cframe.XVector.Y) * half.X
				+ math.abs(cframe.YVector.Y) * half.Y
				+ math.abs(cframe.ZVector.Y) * half.Z,
			math.abs(cframe.XVector.Z) * half.X
				+ math.abs(cframe.YVector.Z) * half.Y
				+ math.abs(cframe.ZVector.Z) * half.Z
		)
		low = low:Min(cframe.Position - reach)
		high = high:Max(cframe.Position + reach)
	end
	if low.X > high.X then return nil end

	local size = high - low
	local wide = math.sqrt(size.X * size.X + size.Z * size.Z)
	local pitch = math.rad(pitchDeg)
	local tall = math.max(size.Y, size.Y * math.cos(pitch) + wide * math.sin(pitch))
	local box = Instance.new("Part")
	box.Name = "Room"
	box.Transparency = 1
	box.Size = Vector3.new(wide, tall, wide)
	box.CFrame = CFrame.new((low + high) / 2)
	return box
end

-- `spec`'s pieces posed, lit and placed in one Model with its room, or nil when the place lacks one of them.
local function build(spec: TData.TEventPicture): Model?
	local model = Instance.new("Model")
	for _, piece in spec.Pieces do
		local found = eventModel(piece.Model)
		local pose = if piece.Pose then POSES[piece.Pose] else nil
		local copy = if found and pose then pose(found) elseif found then found:Clone() else nil
		if not copy then
			model:Destroy()
			return nil
		end
		local at = piece.At
		if at then
			for _, part in copy:GetDescendants() do
				if part:IsA("BasePart") then part.CFrame = at * part.CFrame end
			end
		end
		if piece.Glows then light(copy, piece.Glows) end
		copy.Parent = model
	end

	local box = room(model, spec.PitchDeg)
	if not box then
		model:Destroy()
		return nil
	end
	box.Parent = model
	return model
end

-- `event`'s picture, or nil when it has none or the place lacks a model of it.
local function pictureOf(event: TEvent): GunPicture.TPicture?
	local cached = cache[event.Id]
	if cached ~= nil then return cached or nil end

	local spec = event.Picture
	local model = if spec then build(spec) else nil
	local picture: GunPicture.TPicture | false = if model then GunPicture.FromModel(model, FRONT_YAW_DEG, 0) else false
	cache[event.Id] = picture
	return picture or nil
end

-- Whether `event` is drawn as its models here (else by its mark).
function EventPicture.Has(event: TEvent?): boolean
	return event ~= nil and pictureOf(event) ~= nil
end

-- A box drawing the models of the event `event` returns (nil, or one without a picture, draws nothing), redrawn when
-- it changes. `spec` is GunPicture.Build's (Transparency, Tint, Rotation, Fit), and Turn: a source of degrees it is
-- turned round its up from its own view. `props` are the box's own.
function EventPicture.Build(event: () -> TEvent?, spec: { [any]: any }?, props: { [any]: any }?): Frame
	local options = table.clone(spec or {})
	local turn = options.Turn
	options.Turn = nil
	options.Ambient = GunPicture.FLAT_AMBIENT
	options.Light = GunPicture.FLAT_LIGHT
	-- Seen level from its front, the camera swung round its up by its view and the turn, then over it by its view's
	-- pitch: GunPicture's Pitch swings the camera UNDER a picture for a positive number.
	options.Yaw = function(): number
		local current = event()
		local view = if current then current.Picture else nil
		return (if view then view.YawDeg else 0) + (if turn then turn() else 0)
	end
	options.Pitch = function(): number
		local current = event()
		local view = if current then current.Picture else nil
		return if view then -view.PitchDeg else 0
	end

	return GunPicture.Build(function()
		local current = event()
		return if current then pictureOf(current) else nil
	end, options, props or {})
end

-- A card's turn (degrees), for Build's Turn: winding round while `isSpinning` says so, and springing home to face you
-- after; each time `isWhirling` turns true (a reveal coming through) it goes one whole turn round. Stepped only while
-- it moves.
function EventPicture.Turntable(isSpinning: () -> boolean, isWhirling: () -> boolean): () -> number
	local yaw = source(0)
	local yawDeg, velocity = 0, 0
	local stepper: RBXScriptConnection? = nil
	local spinning = false

	local function step(dt: number)
		local seconds = math.min(dt, Turntable.MAX_STEP)
		if spinning then
			velocity += (Turntable.SPEED - velocity) * math.min(1, Turntable.RAMP * seconds)
		else
			local home = math.round(yawDeg / 360) * 360
			velocity += (HOME_STIFFNESS * (home - yawDeg) - HOME_FRICTION * velocity) * seconds
			if math.abs(home - yawDeg) < Turntable.REST and math.abs(velocity) < Turntable.REST_SPEED then
				yawDeg, velocity = home, 0
				yaw(yawDeg)
				if stepper then stepper:Disconnect() end
				stepper = nil
				return
			end
		end
		yawDeg += velocity * seconds
		yaw(yawDeg)
	end
	local function stir()
		if not stepper then
			stepper = RunService.RenderStepped:Connect(frameLabel("IndexController.EventPicture", step))
		end
	end

	vide.effect(function()
		local now = isSpinning()
		vide.untrack(function()
			spinning = now
			if now or velocity ~= 0 or yawDeg % 360 ~= 0 then stir() end
		end)
	end)
	vide.effect(function()
		if not isWhirling() then return end
		vide.untrack(function()
			velocity += Turntable.WHIRL
			stir()
		end)
	end)
	vide.cleanup(function()
		if stepper then stepper:Disconnect() end
		stepper = nil
	end)

	return yaw
end

return EventPicture
