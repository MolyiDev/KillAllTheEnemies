-- The extraction aircraft on this client (ReplicatedStorage.Models.Heli): a copy placed in the landing frame (HeliCore),
-- posed each frame from a few numbers (where it is, how far its nacelles have tilted, its rotors' turn, its ramp's swing
-- and extension), and made alive by one power value: rotor wash off the ground under it, its rotors' sound and the
-- wind. Scenery only: nothing of it collides or is queried.
--
-- One assembly: every part is welded to the FlightRoot, the only anchored part, and each piece that moves (a nacelle,
-- a rotor on it, a wing cover, the ramp, its extension) hangs on one Motor6D. A frame writes the root and those few
-- joints: moving its thousands of parts one by one cost five times as much (a playtest bench, 2026-12-01).
--
-- It is a tiltrotor authored in forward flight: each nacelle (its engine and its three blades) turns up about a line
-- along its wing into VTOL, and each wing's inner cover slides out as it does, both by the kit's own two poses
-- (Assets/models/Heli/export.luau prints them). It lands on its treads in VTOL, rotors clear above the wings. Its ramp
-- is authored lowered: open swings it down until its end rests on the pad with the extension part way out, shut swings
-- it up over the rear. Each rotor is three blade models of one name, spun about the circle their middles lie on.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Workspace = game:GetService("Workspace")
-- Through the running PlayerScripts copy: the StarterPlayer one loads a second GraphicsQualityController.
local fxBudget = require(script.Parent.Parent.Parent.GlobalClient.Utils.fxBudget)
local HeliCore = require(ReplicatedStorage.Shared.Core.HeliCore)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)

-- Its sounds are made here, not cloned from the bank, so they take their buses themselves: a Sound with none plays
-- straight to the output, past the volume settings and the duck. Looked up here rather than through SoundsCore, which
-- waits for the bank the offline films do not mount.
local effectsBus = SoundService:FindFirstChild(ESoundGroups.Effects)
local focusBus = if effectsBus then effectsBus:FindFirstChild(ESoundGroups.Focus) else nil

local Tune = table.freeze({
	-- Each nacelle: its engine model, its blade models and the way they turn, and the line it tilts about (a point on
	-- it and its direction, in the root's frame) through TILT_DEGREES from forward flight to VTOL.
	NACELLES = table.freeze({
		table.freeze({
			Engine = " right vtol engine",
			Blades = "vtol propeller right",
			Turn = -1,
			Hinge = Vector3.new(0.215, 0.6094, -5.4231),
			Axis = Vector3.new(0.99913, 0.00921, 0.0407),
		}),
		table.freeze({
			Engine = "left vtol engine",
			Blades = "vtol propeller left",
			Turn = 1,
			Hinge = Vector3.new(0.0064, 0.6376, -5.2727),
			Axis = Vector3.new(1, -0.00285, 0.00088),
		}),
	}),
	TILT_DEGREES = 85,
	-- Each wing's inner cover, authored in its VTOL place, and how far it slides from its forward-flight one.
	COVERS = table.freeze({
		["actual wing retract cover right"] = Vector3.new(5.936, 0.125, 1.786),
		["actual wing retract cover left"] = Vector3.new(-5.945, 0.057, 1.525),
	}),
	-- Radians a second at full power.
	ROTOR_SPEED = 30,
	RAMP = "cargo bay door",
	RAMP_MAIN = "NH_cargo_bay_door_Part_0001",
	RAMP_EXTENSION = "extendable cargo bay door in and out after the first cargo bay door extends",
	-- Degrees up from the authored pose that seal the rear, and the gap left between the open end and the pad.
	RAMP_SHUT_DEGREES = 62,
	RAMP_CLEARANCE = 0.2,
	-- The extension slides this share of its length into the ramp, and opened comes out this share of the way: a short
	-- ramp, its end on the pad (HeliCore's walk is laid on it).
	RAMP_RETRACT = 0.92,
	RAMP_SLIDE_OUT = 0.4,
	DUST = "rbxasset://textures/particles/smoke_main.dds",
	DUST_COLOR = Color3.fromRGB(196, 190, 176),
	-- Rotor wash a second at full power on the ground, none from WASH_HEIGHT up.
	WASH_RATE = 50,
	WASH_HEIGHT = 45,
	-- The delivered scenes' sounds. The rotor is the scene's bed: -16 in game near it (Sounds.md section 3), under the
	-- scene's cues; at 1.3 and on no bus it was -3.9, as loud as the nuke the whole scene (2026-12-11).
	ROTOR_SOUND = "rbxassetid://9073648220",
	WIND_SOUND = "rbxassetid://5113213873",
	HYDRAULIC_SOUND = "rbxassetid://99638529575397",
	ROTOR_VOLUME = 0.32,
	WIND_VOLUME = 0.35,
	HYDRAULIC_VOLUME = 0.9,
	-- The rotors' note sags while the nacelles swing (the blades bite the air sideways): this much at a full tilt a
	-- second, eased back over SAG_RATE.
	TILT_SAG = 0.12,
	SAG_RATE = 4,
	-- A fade is drawn in this many steps: each one rewrites every part.
	FADE_STEPS = 16,
})

export type TRig = {
	Model: Model,
	-- The FlightRoot: what moves it all, and where the sounds come from.
	Root: BasePart,
	-- Where the FlightRoot is (the landing frame when parked), how far the nacelles have tilted (0 forward flight, 1
	-- VTOL), its rotors' turn (radians), the ramp's swing (0 shut, 1 open on the pad) and extension (0 in, 1 out as far
	-- as it goes), and the power (0 to 1) the wash and sound follow.
	Pivot: CFrame,
	Landing: CFrame,
	Tilt: number,
	RotorAngle: number,
	Ramp: number,
	Slide: number,
	Power: number,
	-- How much of it is seen and heard (0 to 1).
	Fade: number,
	FadeStep: number,

	All: { BasePart },
	-- The joints, each written as its piece moves.
	Engines: { Motor6D },
	Rotors: { { Motor: Motor6D, Hub: CFrame, Turn: number, Nacelle: number } },
	Covers: { { Motor: Motor6D, Move: Vector3 } },
	RampMotor: Motor6D?,
	ExtensionMotor: Motor6D?,
	ShutAngle: number,
	OpenAngle: number,
	Retract: number,
	MovedPivot: CFrame?,
	MovedTilt: number,
	MovedRamp: number,
	MovedSlide: number,
	Sag: number,
	Folder: Folder,
	Wash: { ParticleEmitter },
	Burst: ParticleEmitter,
	RotorSound: Sound,
	WindSound: Sound,
}

local heliRig = {}

local function holder(parent: Instance, at: Vector3, size: Vector3): Part
	local part = Instance.new("Part")
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Transparency = 1
	part.Size = size
	part.Position = at
	part.Parent = parent
	return part
end

local function dust(parent: Instance, at: Vector3, size: Vector3, speed: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Texture = Tune.DUST
	emitter.Color = ColorSequence.new(Tune.DUST_COLOR)
	emitter.LightInfluence = 0.7
	emitter.Size = NumberSequence.new({ NumberSequenceKeypoint.new(0, 2), NumberSequenceKeypoint.new(1, 11) })
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.15, 0.55),
		NumberSequenceKeypoint.new(1, 1),
	})
	emitter.Lifetime = NumberRange.new(1.4, 2.6)
	emitter.Speed = NumberRange.new(speed * 0.6, speed)
	emitter.Drag = 2.4
	emitter.Acceleration = Vector3.new(0, 3, 0)
	emitter.Rotation = NumberRange.new(0, 360)
	emitter.RotSpeed = NumberRange.new(-50, 50)
	emitter.Shape = Enum.ParticleEmitterShape.Disc
	emitter.ShapeInOut = Enum.ParticleEmitterShapeInOut.Outward
	emitter.ShapeStyle = Enum.ParticleEmitterShapeStyle.Surface
	emitter.SpreadAngle = Vector2.new(8, 8)
	emitter.Rate = 0
	emitter.Parent = holder(parent, at, size)
	return emitter
end

-- A loop is a bed on Effects; a one-shot is a moment, on Focus (Sounds.md section 8, "What is heard first").
local function sound(id: string, parent: Instance, isLooped: boolean): Sound
	local made = Instance.new("Sound")
	made.SoundId = id
	made.Looped = isLooped
	local bus = if isLooped then effectsBus else focusBus
	if bus and bus:IsA("SoundGroup") then made.SoundGroup = bus end
	made.Volume = 0
	made.RollOffMode = Enum.RollOffMode.InverseTapered
	made.RollOffMinDistance = 40
	made.RollOffMaxDistance = 600
	made.Parent = parent
	return made
end

-- The circle through three points: its centre and the normal of their plane.
local function circumcentre(a: Vector3, b: Vector3, c: Vector3): (Vector3, Vector3)
	local u, v = a - c, b - c
	local normal = u:Cross(v)
	return c + ((u:Dot(u) * v - v:Dot(v) * u):Cross(normal)) / (2 * normal:Dot(normal)), normal.Unit
end

-- A frame at `at` whose X is `axis`: a joint's Transform turns about it with CFrame.Angles(angle, 0, 0).
local function along(at: Vector3, axis: Vector3): CFrame
	local x = axis.Unit
	local up = Vector3.yAxis - x * x.Y
	return CFrame.fromMatrix(at, x, up.Unit)
end

-- Nacelle `index` turned `tilt` of the way into VTOL, in the root's frame.
local function tiltOf(index: number, tilt: number): CFrame
	local nacelle = Tune.NACELLES[index]
	return along(nacelle.Hinge, nacelle.Axis)
		* CFrame.Angles(math.rad(Tune.TILT_DEGREES) * tilt, 0, 0)
		* along(nacelle.Hinge, nacelle.Axis):Inverse()
end

-- Every part of `parts` not yet taken, welded to `anchor` (the first of them when none is given); the anchor.
local function weld(parts: { Instance }, taken: { [BasePart]: boolean }, anchor: BasePart?): BasePart?
	for _, part in parts do
		if not part:IsA("BasePart") or taken[part] then continue end
		taken[part] = true
		if not anchor then
			anchor = part
			continue
		end
		local constraint = Instance.new("WeldConstraint")
		constraint.Part0 = anchor
		constraint.Part1 = part
		constraint.Parent = part
	end
	return anchor
end

-- `part1` hung on `part0` by a joint at `frame` (the world, as authored): its Transform moves it in that frame.
local function joint(part0: BasePart, part1: BasePart, frame: CFrame): Motor6D
	local motor = Instance.new("Motor6D")
	motor.Name = "HeliJoint"
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = part0.CFrame:ToObjectSpace(frame)
	motor.C1 = part1.CFrame:ToObjectSpace(frame)
	motor.Parent = part0
	return motor
end

-- A copy of the aircraft parked on `landing` in forward flight, ramp shut and rotors still; nil when the place has no
-- model.
function heliRig.new(landing: CFrame): TRig?
	local models = ReplicatedStorage:FindFirstChild("Models")
	local source = if models then models:FindFirstChild("Heli") else nil
	if not source or not source:IsA("Model") then return nil end
	local model = source:Clone()
	-- By name too: Rojo's live sync can drop a model's PrimaryPart when its file changes.
	local found = model.PrimaryPart or model:FindFirstChild("FlightRoot", true)
	if not found or not found:IsA("BasePart") then
		model:Destroy()
		return nil
	end
	local root = found
	local rootFrame = root.CFrame

	-- Joined as authored, before anything moves: the rotors on their engines, the engines, the covers and the ramp on
	-- the root, and the rest welded to it. A part is taken by the first group that has it.
	local taken: { [BasePart]: boolean } = { [root] = true }
	local all = {}
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then
			table.insert(all, part)
			part.Anchored = part == root
			part.Massless = true
		end
	end

	local engines: { Motor6D } = {}
	local rotors = {}
	for index, nacelle in Tune.NACELLES do
		-- Its blades first, so the engine's weld does not take them.
		local blades = {}
		for _, child in model:GetChildren() do
			if child:IsA("Model") and child.Name == nacelle.Blades then table.insert(blades, child) end
		end
		local bladeParts = {}
		for _, blade in blades do
			for _, part in blade:GetDescendants() do
				if part:IsA("BasePart") and not taken[part] then
					taken[part] = true
					table.insert(bladeParts, part)
				end
			end
		end

		local engineModel = model:FindFirstChild(nacelle.Engine)
		local engineAnchor = if engineModel then weld(engineModel:GetDescendants(), taken, nil) else nil
		-- Blades that are not a rotor on an engine go with the hull.
		for _, part in bladeParts do
			taken[part] = nil
		end
		if not engineAnchor then continue end
		engines[index] = joint(root, engineAnchor, rootFrame * along(nacelle.Hinge, nacelle.Axis))

		if #blades == 3 and #bladeParts > 0 then
			local centres = table.create(3)
			for i, blade in blades do
				centres[i] = rootFrame:PointToObjectSpace((blade:GetBoundingBox()).Position)
			end
			local centre, axis = circumcentre(centres[1], centres[2], centres[3])
			local hub = CFrame.lookAt(centre, centre + axis)
			local bladeAnchor = weld(bladeParts, taken, nil) :: BasePart
			table.insert(rotors, {
				Motor = joint(engineAnchor, bladeAnchor, rootFrame * hub),
				Hub = hub,
				Turn = nacelle.Turn,
				Nacelle = index,
			})
		end
	end

	local covers = {}
	for name, move in Tune.COVERS do
		local cover = model:FindFirstChild(name, true)
		local anchor = if cover then weld(cover:GetDescendants(), taken, nil) else nil
		if anchor then table.insert(covers, { Motor = joint(root, anchor, rootFrame), Move = move }) end
	end

	-- The ramp, in the root's frame: its hinge at the main panel's top end, its end at the extension's as far out as
	-- it comes.
	local door = model:FindFirstChild(Tune.RAMP)
	local main = if door then door:FindFirstChild(Tune.RAMP_MAIN) else nil
	local extension = if door then door:FindFirstChild(Tune.RAMP_EXTENSION) else nil
	local rampMotor, extensionMotor = nil, nil
	local shutAngle, openAngle, retract = 0, 0, 0
	if door and main and main:IsA("BasePart") and extension and extension:IsA("BasePart") then
		local mainLocal = rootFrame:ToObjectSpace(main.CFrame)
		local extensionLocal = rootFrame:ToObjectSpace(extension.CFrame)
		retract = extension.Size.Z * Tune.RAMP_RETRACT
		local hinge = (mainLocal * CFrame.new(0, 0, -main.Size.Z / 2)).Position
		local outAt = -(1 - Tune.RAMP_SLIDE_OUT) * retract
		local tip = (extensionLocal * CFrame.new(0, 0, outAt + extension.Size.Z / 2)).Position
		local axis = mainLocal.UpVector
		local function swing(angle: number): CFrame
			return CFrame.new(hinge) * CFrame.fromAxisAngle(axis, angle) * CFrame.new(-hinge)
		end
		-- A positive swing lowers the end.
		if (swing(0.05) * tip).Y > tip.Y then axis = -axis end
		local length = (tip - hinge).Magnitude
		local authored = math.asin(math.clamp((hinge.Y - tip.Y) / length, -1, 1))
		local grounded = math.asin(math.clamp((hinge.Y - HeliCore.GROUND_Y - Tune.RAMP_CLEARANCE) / length, -1, 1))
		openAngle = grounded - authored
		shutAngle = -math.rad(Tune.RAMP_SHUT_DEGREES)

		taken[extension] = true
		taken[main] = true
		weld(door:GetDescendants(), taken, main)
		rampMotor = joint(root, main, rootFrame * along(hinge, axis))
		extensionMotor = joint(main, extension, extension.CFrame)
	end

	weld(model:GetDescendants(), taken, root)

	-- Wash under each rotor as it stands in VTOL, the only way it blows down.
	local folder = Instance.new("Folder")
	folder.Name = "Heli"
	local ground = landing:PointToWorldSpace(Vector3.new(0, HeliCore.GROUND_Y + 0.3, 0))
	local wash = {}
	for _, rotor in rotors do
		local under = landing:PointToWorldSpace(tiltOf(rotor.Nacelle, 1) * rotor.Hub.Position)
		table.insert(wash, dust(folder, Vector3.new(under.X, ground.Y, under.Z), Vector3.new(18, 0.2, 18), 34))
	end
	table.insert(wash, dust(folder, ground, Vector3.new(30, 0.2, 30), 40))
	local burst = dust(folder, ground, Vector3.new(40, 0.2, 40), 55)
	local rotorSound = sound(Tune.ROTOR_SOUND, root, true)
	local windSound = sound(Tune.WIND_SOUND, folder, true)

	local rig: TRig = {
		Model = model,
		Root = root,
		Pivot = landing,
		Landing = landing,
		Tilt = 0,
		RotorAngle = 0,
		Ramp = 0,
		Slide = 0,
		Power = 0,
		Fade = 1,
		FadeStep = Tune.FADE_STEPS,
		All = all,
		Engines = engines,
		Rotors = rotors,
		Covers = covers,
		RampMotor = rampMotor,
		ExtensionMotor = extensionMotor,
		ShutAngle = shutAngle,
		OpenAngle = openAngle,
		Retract = retract,
		MovedPivot = nil,
		MovedTilt = -1,
		MovedRamp = -1,
		MovedSlide = -1,
		Sag = 0,
		Folder = folder,
		Wash = wash,
		Burst = burst,
		RotorSound = rotorSound,
		WindSound = windSound,
	}
	model.Parent = folder
	folder.Parent = Workspace
	heliRig.Pose(rig, 0)
	rotorSound:Play()
	windSound:Play()
	return rig
end

-- Lays the aircraft where the rig's numbers put it, turns its rotors `dt` on at its power, and drives its wash and
-- sound. Each joint is written only when what it shows has changed, the rotors every frame.
function heliRig.Pose(rig: TRig, dt: number)
	local pivot = rig.Pivot
	local tilt = rig.Tilt
	if rig.MovedPivot ~= pivot then
		rig.MovedPivot = pivot
		rig.Root.CFrame = pivot
	end

	local tiltStep = tilt - rig.MovedTilt
	if tiltStep ~= 0 then
		if dt > 0 and rig.MovedTilt >= 0 then rig.Sag = math.max(rig.Sag, math.abs(tiltStep) / dt * Tune.TILT_SAG) end
		rig.MovedTilt = tilt
		local turned = CFrame.Angles(math.rad(Tune.TILT_DEGREES) * tilt, 0, 0)
		for _, motor in rig.Engines do
			motor.Transform = turned
		end
		-- Authored slid out: forward flight draws them in.
		for _, cover in rig.Covers do
			cover.Motor.Transform = CFrame.new(cover.Move * (tilt - 1))
		end
	end

	rig.RotorAngle = (rig.RotorAngle + Tune.ROTOR_SPEED * rig.Power * dt) % (2 * math.pi)
	for _, rotor in rig.Rotors do
		rotor.Motor.Transform = CFrame.Angles(0, 0, rig.RotorAngle * rotor.Turn)
	end

	local rampMotor, extensionMotor = rig.RampMotor, rig.ExtensionMotor
	if rampMotor and extensionMotor and (rig.Ramp ~= rig.MovedRamp or rig.Slide ~= rig.MovedSlide) then
		rig.MovedRamp, rig.MovedSlide = rig.Ramp, rig.Slide
		rampMotor.Transform = CFrame.Angles(rig.ShutAngle + (rig.OpenAngle - rig.ShutAngle) * rig.Ramp, 0, 0)
		extensionMotor.Transform = CFrame.new(0, 0, -(1 - rig.Slide * Tune.RAMP_SLIDE_OUT) * rig.Retract)
	end

	local fade = math.clamp(rig.Fade, 0, 1)
	local fadeStep = math.round(fade * Tune.FADE_STEPS)
	if fadeStep ~= rig.FadeStep then
		rig.FadeStep = fadeStep
		local hidden = 1 - fadeStep / Tune.FADE_STEPS
		for _, part in rig.All do
			part.LocalTransparencyModifier = hidden
		end
	end

	-- Only a rotor turned up blows the ground, and ticking over on the pad it barely stirs it.
	local power = rig.Power
	local height = pivot.Position.Y - rig.Landing.Position.Y
	local wash = Tune.WASH_RATE * power * power * tilt * math.clamp(1 - height / Tune.WASH_HEIGHT, 0, 1)
	for _, emitter in rig.Wash do
		emitter.Rate = wash * fade
	end
	rig.Sag *= math.exp(-Tune.SAG_RATE * dt)
	rig.RotorSound.Volume = Tune.ROTOR_VOLUME * math.min(power * 1.4, 1) * fade
	rig.RotorSound.PlaybackSpeed = (0.55 + 0.5 * power) * (1 - math.min(rig.Sag, 0.2))
	rig.WindSound.Volume = Tune.WIND_VOLUME * power * math.clamp(1 - height / (Tune.WASH_HEIGHT * 2), 0, 1) * fade
end

-- A puff of dust off the pad: a landing, the ramp's end coming down.
function heliRig.Puff(rig: TRig, count: number, at: Vector3?)
	fxBudget.Emit(rig.Burst, count, at)
end

-- The ramp's hydraulics, heard from its hinge.
function heliRig.Hydraulics(rig: TRig)
	local hydraulic = sound(Tune.HYDRAULIC_SOUND, rig.Root, false)
	hydraulic.Volume = Tune.HYDRAULIC_VOLUME
	hydraulic.Ended:Once(function()
		hydraulic:Destroy()
	end)
	hydraulic:Play()
end

-- The ramp's end in the world, where its puff comes off.
function heliRig.RampEnd(rig: TRig): Vector3
	return rig.Landing:PointToWorldSpace(HeliCore.RAMP_END)
end

-- Rotor `index`'s hub in the world, as tilted and carried now (a close-up's subject).
function heliRig.RotorHub(rig: TRig, index: number): Vector3?
	local rotor = rig.Rotors[index]
	if not rotor then return nil end
	return rig.Pivot:PointToWorldSpace(tiltOf(rotor.Nacelle, rig.Tilt) * rotor.Hub.Position)
end

function heliRig.Destroy(rig: TRig)
	rig.Folder:Destroy()
end

return heliRig
