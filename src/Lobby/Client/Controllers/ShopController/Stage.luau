--!nonstrict
-- The hero's 3D scenes (the bench's Hero looks, Parts.Looks.Hero): a class bundle's page shows the player dressed as its
-- class, its weapon in hand and its accessory on, and the featured gun's page shows the gun turning on its own. Each is
-- a ViewportFrame posed by code every frame while its page is on show: the copy is never in the Workspace, so no joint
-- or weld moves it (AvatarPose's way); every body part is set from its rest place, and everything worn rides the part
-- it hangs on.
--
-- Looks: Pose (a hero's stance, breathing, the camera drifting round it), Turntable (turning on a brick podium), Move
-- (the weapon's own move on a loop: the axe's overhead slam, the book's cast).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)

local create = vide.create
local cleanup = vide.cleanup
local effect = vide.effect

local Stage = {}

-- Where the copy of the player's avatar comes from; the shop's controller (and the bench's story) sets it. Nil: a
-- blocky stand-in.
Stage.Avatar = nil :: (() -> Model?)?

-- What each class bundle puts on the body: its class's marks and accessory (Models.Equipment), its weapon
-- (Models.Guns) and the hand it is held in with its grip (the weapon's place in the hand's frame, the hand at the arm's
-- foot), the scene's key light, and how its body is posed in each look.
local BUNDLES = table.freeze({
	MinotaurBundle = {
		Worn = { "Horns", "BullTail", "TrophyBelt" },
		Weapon = "Double Axe",
		Hand = "Right Arm",
		-- How it is held: its own frame (the gun's axes, X out to the head) turned to the body's (the shaft up the body,
		-- the blades' flat to the lens), and the point of it in the fist (studs along X from its middle).
		Base = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis),
		Point = Vector3.new(-1.5, 0, 0),
		UseAxes = true,
		Light = Color3.fromRGB(255, 214, 190),
		Ambient = Color3.fromRGB(110, 80, 86),
		-- The height framed (studs) and its middle: the axe's head stands over the horns.
		Frame = 11,
		LookAt = Vector3.new(0, 0.9, 0),
	},
	LichBundle = {
		Worn = { "Phylactery" },
		Weapon = "Eye Book",
		Hand = "Left Arm",
		-- Open on the palm, its cover to the lens.
		Base = CFrame.identity,
		Point = Vector3.new(0, -0.6, 0.35),
		UseAxes = false,
		Light = Color3.fromRGB(220, 255, 232),
		Ambient = Color3.fromRGB(86, 96, 120),
		Frame = 9.4,
		LookAt = Vector3.new(0, 0, 0),
	},
})

-- The lens: its FOV (deg).
local Lens = table.freeze({
	FOV = 28,
	-- The Pose look's drift round the body (deg either way) and its period (s).
	DRIFT_DEG = 16,
	DRIFT_PERIOD = 9,
	TURN_DEG_PER_SECOND = 32,
	-- The featured gun: its turn (deg a second) on the Turntable, its sway (deg either way) in Pose.
	GUN_SPIN = 50,
	GUN_SWAY = 28,
	-- The Move loop's length (s) and the slam's moment in it.
	MOVE_PERIOD = 3.4,
	SLAM_AT = 1.62,
})

-- The R6 attachments an avatar carries, for a stand-in (Roblox's own places on each part).
local ATTACHMENTS = {
	Head = {
		HatAttachment = Vector3.new(0, 0.6, 0),
		HairAttachment = Vector3.new(0, 0.6, 0),
		FaceFrontAttachment = Vector3.new(0, 0, -0.6),
	},
	Torso = {
		NeckAttachment = Vector3.new(0, 1, 0),
		BodyFrontAttachment = Vector3.new(0, 0, -0.5),
		BodyBackAttachment = Vector3.new(0, 0, 0.5),
		WaistCenterAttachment = Vector3.new(0, -1, 0),
		WaistFrontAttachment = Vector3.new(0, -1, -0.5),
		WaistBackAttachment = Vector3.new(0, -1, 0.5),
		LeftCollarAttachment = Vector3.new(-1, 1, 0),
		RightCollarAttachment = Vector3.new(1, 1, 0),
	},
	["Left Arm"] = { LeftShoulderAttachment = Vector3.new(0, 1, 0), LeftGripAttachment = Vector3.new(0, -1, 0) },
	["Right Arm"] = { RightShoulderAttachment = Vector3.new(0, 1, 0), RightGripAttachment = Vector3.new(0, -1, 0) },
	["Left Leg"] = { LeftFootAttachment = Vector3.new(0, -1, 0) },
	["Right Leg"] = { RightFootAttachment = Vector3.new(0, -1, 0) },
}

-- A blocky R6 body in a default avatar's colours, standing with its feet at y -3 and facing -Z.
local function standIn(): Model
	local model = Instance.new("Model")
	model.Name = "Avatar"
	local skin = Color3.fromRGB(234, 184, 146)
	local parts = {
		{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), Color3.fromRGB(52, 58, 78) },
		{ "Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), skin },
		{ "Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), skin },
		{ "Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), skin },
		{ "Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), Color3.fromRGB(34, 38, 52) },
		{ "Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), Color3.fromRGB(34, 38, 52) },
	}
	for _, spec in parts do
		local part = Instance.new("Part")
		part.Name = spec[1]
		part.Size = spec[2]
		part.CFrame = CFrame.new(spec[3])
		part.Color = spec[4]
		part.Material = Enum.Material.SmoothPlastic
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		if spec[1] == "Head" then
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Head
			mesh.Scale = Vector3.new(1.25, 1.25, 1.25)
			mesh.Parent = part
			local face = Instance.new("Decal")
			face.Texture = "rbxasset://textures/face.png"
			face.Face = Enum.NormalId.Front
			face.Parent = part
		end
		for name, at in ATTACHMENTS[spec[1]] do
			local attachment = Instance.new("Attachment")
			attachment.Name = name
			attachment.Position = at
			attachment.Parent = part
		end
		part.Parent = model
	end
	local root = Instance.new("Part")
	root.Name = "HumanoidRootPart"
	root.Size = Vector3.new(2, 2, 1)
	root.Transparency = 1
	root.Parent = model

	return model
end

-- The body's attachment named `name`, on whichever part carries it.
local function bodyAttachment(body: Model, name: string): Attachment?
	for _, part in body:GetChildren() do
		if not part:IsA("BasePart") then continue end
		local found = part:FindFirstChild(name)
		if found and found:IsA("Attachment") then return found end
	end

	return nil
end

-- Every accessory of an equipment model put on `body` by its handle's attachment: each handle, its part and its rest
-- place on it.
local function wear(body: Model, modelName: string, parent: Instance, riders: { any })
	local folder = ReplicatedStorage.Models.Equipment:FindFirstChild(modelName)
	if not folder then return end

	for _, accessory in folder:GetChildren() do
		local handle = accessory:FindFirstChild("Handle")
		if not handle then continue end
		local own
		for _, child in handle:GetChildren() do
			if child:IsA("Attachment") and child.Name ~= "Pivot" then
				own = child
				break
			end
		end
		local on = if own then bodyAttachment(body, own.Name) else nil
		if not on then continue end
		local copy = handle:Clone()
		copy.Anchored = true
		copy.CFrame = on.WorldCFrame * own.CFrame:Inverse()
		copy.Parent = parent
		table.insert(
			riders,
			{ Part = copy, On = on.Parent, Rest = (on.Parent :: BasePart).CFrame:ToObjectSpace(copy.CFrame) }
		)
	end
end

-- A weapon's model as loose parts, each with its place in the weapon's own frame (the gun's axes where `useAxes`, its
-- pivot's otherwise): they are placed every frame from the hand (Stage.Bundle's step).
local function weaponParts(model: Model, data, useAxes: boolean, parent: Instance): { [BasePart]: CFrame }
	local copy = model:Clone()
	local frame = if useAxes then GunsCore.FindAxes(copy, data) else copy:GetPivot()
	local rests = {}
	for _, part in copy:GetDescendants() do
		if not part:IsA("BasePart") then continue end
		part.Anchored = true
		rests[part] = frame:ToObjectSpace(part.CFrame)
	end
	copy.Parent = parent

	return rests
end

local function easeIn(t: number): number
	return t * t
end

local function smooth(t: number): number
	return t * t * (3 - 2 * t)
end

-- Keys through a loop: (time, value) pairs, eased between.
local function keyed(keys: { { number } }, t: number): number
	if t <= keys[1][1] then return keys[1][2] end
	for index = 2, #keys do
		local key = keys[index]
		if t <= key[1] then
			local last = keys[index - 1]
			local u = (t - last[1]) / (key[1] - last[1])
			local eased = if key[3] == 1 then easeIn(u) else smooth(u)
			return last[2] + (key[2] - last[2]) * eased
		end
	end

	return keys[#keys][2]
end

-- The Minotaur's Move: the axe at rest, wound up over the head and behind, slammed down ahead (eased in: it falls),
-- held, and lifted back. Times in s, values in deg (the arm's X, the axe's tilt), the third field 1 for eased in.
local SLAM = table.freeze({
	Arm = { { 0, 40 }, { 0.5, 40 }, { 1.4, 172 }, { 1.48, 176 }, { 1.62, 62, 1 }, { 2.5, 62 }, { 3.2, 40 } },
	Tilt = { { 0, -6 }, { 0.5, -6 }, { 1.4, 128 }, { 1.48, 134 }, { 1.62, -104, 1 }, { 2.5, -104 }, { 3.2, -6 } },
	Lean = { { 0, 0 }, { 0.5, 0 }, { 1.4, -12 }, { 1.48, -13 }, { 1.62, 20, 1 }, { 2.5, 18 }, { 3.2, 0 } },
	Dip = { { 0, 0 }, { 1.48, 0 }, { 1.62, 0.45, 1 }, { 2.5, 0.4 }, { 3.2, 0 } },
	-- The arm swings in across the body as it comes down, so the head lands ahead of the middle.
	Across = { { 0, 6 }, { 1.4, 6 }, { 1.62, -16, 1 }, { 2.5, -16 }, { 3.2, 6 } },
})

-- The pose at `t` seconds: each limb's turn (deg, AvatarPose's axes) and shift, the body's own place, how long since the
-- Move's burst (negative before it) and the weapon's tilt in the body's frame (deg).
local function poseAt(look: string, bundle: string, t: number): ({ [string]: { any } }, CFrame, number, Vector3)
	local breath = math.sin(t * 2.1)
	local limbs = {}
	local body = CFrame.new(0, 0.04 * breath, 0)
	local impact = -1
	local tilt = Vector3.zero

	if bundle == "MinotaurBundle" then
		if look == "Move" then
			local p = t % Lens.MOVE_PERIOD
			local arm = keyed(SLAM.Arm, p)
			local lean = keyed(SLAM.Lean, p)
			local dip = keyed(SLAM.Dip, p)
			limbs["Right Arm"] = { Vector3.new(arm, 0, keyed(SLAM.Across, p)), nil }
			limbs["Left Arm"] = { Vector3.new(arm * 0.92, 0, -6), Vector3.new(0.55, 0, 0) }
			limbs["Left Leg"] = { Vector3.new(-14 * dip / 0.45, 0, -10), nil }
			limbs["Right Leg"] = { Vector3.new(20 * dip / 0.45, 0, 10), nil }
			limbs.Head = { Vector3.new(-lean * 0.5, 0, 0), nil }
			body = body * CFrame.new(0, -dip, 0) * CFrame.Angles(math.rad(-lean), 0, 0)
			tilt = Vector3.new(keyed(SLAM.Tilt, p), 0, 0)
			impact = if p >= Lens.SLAM_AT then p - Lens.SLAM_AT else -1
		else
			-- The axe stood upright at the side, its head over the horns, the fist on the shaft at the hip; the other fist
			-- clenched out from the side, feet planted wide, chin up.
			limbs["Right Arm"] = { Vector3.new(38 + 2 * breath, 0, 20), nil }
			limbs["Left Arm"] = { Vector3.new(10, 0, -24 - 2 * breath), nil }
			limbs["Left Leg"] = { Vector3.new(0, 0, -11), nil }
			limbs["Right Leg"] = { Vector3.new(0, 0, 11), nil }
			limbs.Head = { Vector3.new(-8, 10, 0), nil }
			tilt = Vector3.new(-6, 0, -8 + 1.5 * breath)
		end
	else
		local float = 0.3 + 0.15 * math.sin(t * 1.4)
		if look == "Move" then
			local p = t % Lens.MOVE_PERIOD
			-- The free hand thrown forward as the eyes go, the book lifted toward it.
			local cast = Motion.Out(math.clamp((p - 0.9) / 0.35, 0, 1))
				* (1 - smooth(math.clamp((p - 2.4) / 0.6, 0, 1)))
			limbs["Left Arm"] = { Vector3.new(68 + 14 * cast, 0, -8), Vector3.new(0.25, 0, 0) }
			limbs["Right Arm"] = { Vector3.new(30 + 68 * cast, 0, 26 - 20 * cast), nil }
			limbs["Left Leg"] = { Vector3.new(4, 0, -6), nil }
			limbs["Right Leg"] = { Vector3.new(-6, 0, 6), nil }
			limbs.Head = { Vector3.new(-4 + 6 * cast, 0, 0), nil }
			body = body * CFrame.new(0, float + 0.25 * cast, 0)
			tilt = Vector3.new(-24 - 30 * cast, 0, 0)
			impact = if p >= 1.05 then p - 1.05 else -1
		else
			-- The book open on the left palm, the right hand lifted out to the side, floating a little off the floor.
			limbs["Left Arm"] = { Vector3.new(68 + 2 * breath, 0, -8), Vector3.new(0.25, 0, 0) }
			limbs["Right Arm"] = { Vector3.new(24, 0, 38 + 4 * breath), nil }
			limbs["Left Leg"] = { Vector3.new(4, 0, -6), nil }
			limbs["Right Leg"] = { Vector3.new(-6, 0, 6), nil }
			limbs.Head = { Vector3.new(4, -8, 0), nil }
			body = body * CFrame.new(0, float, 0)
			tilt = Vector3.new(-24, 0, 0)
		end
	end

	return limbs, body, impact, tilt
end

-- What a class bundle's scene is handed: its offer's name, its look, whether its page is on show and the screen up,
-- and its way in (0 to 1).
export type TBundleSpec = {
	Bundle: string,
	Look: string,
	IsActive: () -> boolean,
	Shown: () -> number,
}

-- A class bundle's scene, sized and placed by `props`.
function Stage.Bundle(spec: TBundleSpec, props: { [any]: any }): ViewportFrame
	local info = BUNDLES[spec.Bundle]
	local world = create("WorldModel")({})
	local camera = Instance.new("Camera")
	camera.FieldOfView = Lens.FOV

	local avatar = (Stage.Avatar and Stage.Avatar()) or standIn()
	avatar.Parent = world
	local rest = {}
	for _, part in avatar:GetDescendants() do
		if part:IsA("BasePart") then
			part.Anchored = true
			rest[part] = part.CFrame
		end
	end
	local riders = {}
	for _, modelName in info.Worn do
		wear(avatar, modelName, world, riders)
	end
	local weaponData = LoadoutCore.ByName[info.Weapon]
	local weapon = if weaponData then GunsCore.GetModel(weaponData) else nil
	local hand = avatar:FindFirstChild(info.Hand) :: BasePart
	local held =
		{ Parts = if weapon and hand then weaponParts(weapon, weaponData, info.UseAxes, world) else {}, At = nil }

	-- The Turntable's podium: a round plate of studs under the feet.
	local podium = nil
	if spec.Look == "Turntable" then
		podium = Instance.new("Part")
		podium.Shape = Enum.PartType.Cylinder
		podium.Size = Vector3.new(0.6, 6.4, 6.4)
		podium.CFrame = CFrame.new(0, -3.3, 0) * CFrame.Angles(0, 0, math.rad(90))
		podium.Color = Color3.fromRGB(40, 36, 58)
		podium.Material = Enum.Material.SmoothPlastic
		podium.Anchored = true
		podium.Parent = world
		for ring = 1, 2 do
			local count = ring * 8
			for index = 1, count do
				local a = 2 * math.pi * index / count
				local stud = Instance.new("Part")
				stud.Shape = Enum.PartType.Cylinder
				stud.Size = Vector3.new(0.2, 0.62, 0.62)
				local at = Vector3.new(math.cos(a), 0, math.sin(a)) * (ring * 1.35)
				stud.CFrame = CFrame.new(at + Vector3.new(0, -2.9, 0)) * CFrame.Angles(0, 0, math.rad(90))
				stud.Color = Color3.fromRGB(58, 52, 84)
				stud.Material = Enum.Material.SmoothPlastic
				stud.Anchored = true
				stud.Parent = podium
			end
		end
	end

	-- The Move look's burst: bricks thrown off the floor where the axe's head lands, or the book's eyes flying out of it.
	local bursts = {}
	local isAxe = spec.Bundle == "MinotaurBundle"
	if spec.Look == "Move" then
		local count = if isAxe then 14 else 7
		for index = 1, count do
			local part = Instance.new("Part")
			part.Anchored = true
			part.Transparency = 1
			part.Material = Enum.Material.SmoothPlastic
			local iris = nil
			if isAxe then
				part.Size = Vector3.new(0.9, 0.36, 0.45) * (0.7 + (index % 3) * 0.2)
				part.Color = if index % 2 == 0 then Color3.fromRGB(150, 58, 44) else Color3.fromRGB(96, 34, 30)
			else
				part.Shape = Enum.PartType.Ball
				part.Size = Vector3.one * 0.62
				part.Color = Color3.fromRGB(240, 240, 230)
				iris = Instance.new("Part")
				iris.Shape = Enum.PartType.Ball
				iris.Size = Vector3.one * 0.34
				iris.Material = Enum.Material.Neon
				iris.Color = Color3.fromRGB(90, 255, 140)
				iris.Anchored = true
				iris.Transparency = 1
				iris.Parent = world
			end
			part.Parent = world
			local a = (index / count) * math.pi * 2 + 0.4
			table.insert(bursts, {
				Part = part,
				Iris = iris,
				Velocity = if isAxe
					then Vector3.new(math.cos(a) * 6, 8 + (index % 4) * 2.4, math.sin(a) * 4 - 2)
					else Vector3.new(math.cos(a) * 5, math.sin(a) * 3.5 + 1.5, -5 - (index % 3) * 1.5),
				Spin = Vector3.new(index * 1.7, index * 2.3, index * 0.9),
			})
		end
	end
	local burstFrom: Vector3? = nil

	local function step(t: number)
		local limbs, body, impact, tilt = poseAt(spec.Look, spec.Bundle, t)
		local yaw = if spec.Look == "Turntable" then math.rad(Lens.TURN_DEG_PER_SECOND * t) else math.rad(-14)
		local place = CFrame.Angles(0, yaw, 0) * body

		for part, at in rest do
			part.CFrame = place * at
		end
		local turned = place.Rotation
		for name, limb in limbs do
			local part = avatar:FindFirstChild(name)
			if not part then continue end
			local pivot = part.CFrame * Vector3.new(0, part.Size.Y / 2 - 0.5, 0)
			local turn = limb[1]
			local swing = CFrame.new(pivot)
				* turned
				* CFrame.Angles(math.rad(turn.X), math.rad(turn.Y), math.rad(turn.Z))
				* turned:Inverse()
				* CFrame.new(-pivot)
			if limb[2] then swing = CFrame.new(turned * limb[2]) * swing end
			part.CFrame = swing * part.CFrame
		end
		for _, rider in riders do
			rider.Part.CFrame = rider.On.CFrame * rider.Rest
		end
		-- The weapon at the fist (the arm's foot), turned in the body's frame by the pose's tilt.
		if hand then
			local fist = hand.CFrame * Vector3.new(0, -0.85, 0)
			local weaponAt = CFrame.new(fist)
				* turned
				* CFrame.Angles(math.rad(tilt.X), math.rad(tilt.Y), math.rad(tilt.Z))
				* info.Base
				* CFrame.new(-info.Point)
			for part, own in held.Parts do
				part.CFrame = weaponAt * own
			end
			held.At = weaponAt
		end
		if podium then
			podium.CFrame = CFrame.Angles(0, yaw, 0) * CFrame.new(0, -3.3, 0) * CFrame.Angles(0, 0, math.rad(90))
		end

		-- The burst after its moment from where it went off (the axe's head on the floor, the book), the bricks falling
		-- under gravity, the eyes flying on; gone by 0.9 s.
		if impact < 0 then
			burstFrom = nil
		elseif not burstFrom and hand then
			local weaponAt = held.At or CFrame.identity
			burstFrom = if isAxe
				then (weaponAt * Vector3.new(2.6, 0, 0)) * Vector3.new(1, 0, 1) + Vector3.new(0, -3, 0)
				else weaponAt.Position
		end
		for _, burst in bursts do
			local alive = burstFrom ~= nil and impact < 0.9
			local fade = if alive then math.clamp((impact - 0.6) / 0.3, 0, 1) else 1
			burst.Part.Transparency = fade
			if burst.Iris then burst.Iris.Transparency = fade end
			if not alive then continue end
			local gravity = if isAxe then Vector3.new(0, -32, 0) else Vector3.zero
			local at = burstFrom + burst.Velocity * impact + gravity * (impact * impact / 2)
			burst.Part.CFrame = CFrame.new(at)
				* CFrame.Angles(burst.Spin.X * impact, burst.Spin.Y * impact, burst.Spin.Z * impact)
			if burst.Iris then burst.Iris.CFrame = CFrame.new(at + (camera.CFrame.Position - at).Unit * 0.2) end
		end

		-- The lens: drifting round the body in Pose, shaken by the slam in Move.
		local drift = if spec.Look == "Pose"
			then math.rad(Lens.DRIFT_DEG) * math.sin(2 * math.pi * t / Lens.DRIFT_PERIOD)
			else 0
		local shake = if impact >= 0 and impact < 0.3 and spec.Bundle == "MinotaurBundle" then (1 - impact / 0.3) else 0
		local distance = (info.Frame / 2) / math.tan(math.rad(Lens.FOV / 2))
		local eye = info.LookAt + Vector3.new(math.sin(drift) * distance, 0.9, -math.cos(drift) * distance)
		local jolt = Vector3.new(math.sin(t * 91) * 0.12, math.sin(t * 77) * 0.16, 0) * shake
		camera.CFrame = CFrame.lookAt(eye + jolt, info.LookAt + jolt)
	end
	step(0)

	local frame = create("ViewportFrame")({
		Name = "Stage",
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = info.Ambient,
		LightColor = info.Light,
		LightDirection = Vector3.new(-0.6, -0.8, 0.5),
		ImageTransparency = function()
			return 1 - spec.Shown()
		end,
		camera,
		world,
		props,
	}) :: ViewportFrame

	local connection: RBXScriptConnection? = nil
	effect(function()
		if spec.IsActive() then
			if connection then return end
			local started = UiClock.Now()
			connection = RunService.Heartbeat:Connect(function()
				step(UiClock.Now() - started)
			end)
		elseif connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	cleanup(function()
		if connection then connection:Disconnect() end
	end)

	return frame
end

-- What the featured gun's scene is handed: the gun's name, the look, whether it moves, its way in.
export type TGunSpec = {
	Model: () -> string?,
	Look: string,
	IsActive: () -> boolean,
	Shown: () -> number,
	Light: () -> number,
}

-- The featured gun on its own, turning (Turntable), swaying (Pose) or kicking as it fires (Move), sized and placed by
-- `props`. It is framed by its longest side, so it keeps its size whichever way it faces.
function Stage.Gun(spec: TGunSpec, props: { [any]: any }): ViewportFrame
	local camera = Instance.new("Camera")
	camera.FieldOfView = 24
	local world = create("WorldModel")({})
	local parts, rests, span = {}, {}, 1
	local muzzle: Vector3? = nil
	local flash = Instance.new("Part")
	flash.Shape = Enum.PartType.Ball
	flash.Material = Enum.Material.Neon
	flash.Color = Color3.fromRGB(255, 220, 120)
	flash.Anchored = true
	flash.Transparency = 1
	flash.Parent = world

	effect(function()
		local name = spec.Model()
		for _, part in parts do
			part:Destroy()
		end
		table.clear(parts)
		table.clear(rests)
		local data = if name then LoadoutCore.ByName[name] else nil
		local model = if data then GunsCore.GetModel(data) else nil
		if not model then return end
		local copy = model:Clone()
		local _, size = copy:GetBoundingBox()
		span = math.max(size.X, size.Y, size.Z)
		-- Its own frame (the barrel along X), turned so the barrel points to the screen's right (-X from a lens on -Z).
		local axes = CFrame.Angles(0, math.pi, 0) * GunsCore.FindAxes(copy, data):Inverse()
		local low, high = Vector3.one * math.huge, -Vector3.one * math.huge
		for _, part in copy:GetDescendants() do
			if part:IsA("BasePart") then
				part.Anchored = true
				rests[part] = axes * part.CFrame
				local at = rests[part].Position
				low = low:Min(at - part.Size / 2)
				high = high:Max(at + part.Size / 2)
			elseif part:IsA("Attachment") and part.Name == "Muzzle" then
				muzzle = axes * part.WorldPosition
			end
		end
		-- Its middle on the turn's axis, so it turns in place.
		local middle = CFrame.new(-(low + high) / 2)
		for part, rest in rests do
			rests[part] = middle * rest
		end
		if muzzle then muzzle = middle * muzzle end
		copy.Parent = world
		table.insert(parts, copy)
	end)

	local function step(t: number)
		local yaw, pitch, kick = 0, 0, 0
		if spec.Look == "Turntable" then
			yaw = math.rad(Lens.GUN_SPIN * t)
		elseif spec.Look == "Pose" then
			yaw = math.rad(Lens.GUN_SWAY * math.sin(2 * math.pi * t / 6))
			pitch = math.rad(4 * math.sin(2 * math.pi * t / 4))
		else
			yaw = math.rad(Lens.GUN_SWAY * 0.5 * math.sin(2 * math.pi * t / 6))
			local p = t % 2.2
			kick = if p < 0.35 then 1 - p / 0.35 else 0
			flash.Transparency = if p < 0.08 then 0.1 + p * 6 else 1
		end
		local bob = 0.04 * span * math.sin(t * 2.2)
		local place = CFrame.new(0, bob, 0)
			* CFrame.Angles(0, yaw, 0)
			* CFrame.Angles(0, 0, pitch + math.rad(14) * kick * kick)
		place = place * CFrame.new(0.08 * span * kick, 0, 0)
		for part, rest in rests do
			part.CFrame = place * rest
		end
		if muzzle then
			flash.Size = Vector3.one * span * 0.14
			flash.CFrame = place * CFrame.new(muzzle)
		end
		local distance = (span * 0.46) / math.tan(math.rad(camera.FieldOfView / 2))
		camera.CFrame = CFrame.lookAt(Vector3.new(0, span * 0.08, -distance), Vector3.zero)
	end
	step(0)

	local frame = create("ViewportFrame")({
		Name = "GunStage",
		BackgroundTransparency = 1,
		CurrentCamera = camera,
		Ambient = Color3.fromRGB(150, 150, 170),
		LightColor = Color3.fromRGB(255, 245, 230),
		LightDirection = Vector3.new(-0.5, -1, 0.6),
		ImageTransparency = function()
			return 1 - spec.Shown()
		end,
		camera,
		world,
		props,
	}) :: ViewportFrame

	local connection: RBXScriptConnection? = nil
	effect(function()
		if spec.IsActive() then
			if connection then return end
			local started = UiClock.Now()
			connection = RunService.Heartbeat:Connect(function()
				step(UiClock.Now() - started)
			end)
		elseif connection then
			connection:Disconnect()
			connection = nil
		end
	end)
	cleanup(function()
		if connection then connection:Disconnect() end
	end)

	return frame
end

return Stage
