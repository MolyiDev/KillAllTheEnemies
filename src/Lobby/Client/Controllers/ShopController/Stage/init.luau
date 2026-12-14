--!nonstrict
-- The hero's 3D scenes (the bench's Hero looks, Parts.Looks.Hero): a class bundle's page shows the player dressed as its
-- class, its weapon in hand and its accessory on. Each is a ViewportFrame posed by code every frame while its page is on
-- show: the copy is never in the Workspace, so no joint or weld moves it (AvatarPose's way); every body part is set from
-- its rest place, and everything worn rides the part it hangs on.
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
local Rig = require(script.Rig)
local Show = require(script.Show)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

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
		Weapon = "Skull Staff",
		Hand = "Right Arm",
		-- Carried upright on its grip as the axe is, but turned the other way round: its skull's face to the lens (the
		-- axe's turn showed its back, the cracked side its holder sees). The grip 2.11 studs from its middle toward its
		-- foot (BlockyPack's GRIP_AT on a 9 stud staff).
		Base = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, -Vector3.xAxis, Vector3.zAxis),
		Point = Vector3.new(-2.11, 0, 0),
		UseAxes = true,
		Light = Color3.fromRGB(220, 255, 232),
		Ambient = Color3.fromRGB(86, 96, 120),
		-- The height framed: the staff's horns stand 3.75 studs over the head.
		Frame = 13.5,
		LookAt = Vector3.new(0, 1.9, 0),
	},
	GargoyleBundle = {
		Worn = { "GargoyleWings" },
		Weapon = "Boulder",
		Hand = "Right Arm",
		-- The rock in the fist as a weapon's model would be held (the Pose looks only: the show floats it over the palm).
		Base = CFrame.fromMatrix(Vector3.zero, Vector3.yAxis, Vector3.xAxis, -Vector3.zAxis),
		Point = Vector3.zero,
		UseAxes = true,
		Light = Color3.fromRGB(255, 226, 190),
		Ambient = Color3.fromRGB(96, 92, 104),
		-- The height framed: the wings stand over the shoulders.
		Frame = 12,
		LookAt = Vector3.new(0, 1.2, 0),
	},
	BogMonsterBundle = {
		Worn = { "SpitterShoulders" },
		Weapon = "Frog Launcher",
		Hand = "Right Arm",
		-- The launcher hanging from the fist by its grip, its barrel ahead (the bench's still looks only: the show carries
		-- it on the shoulder as a character does).
		Base = CFrame.identity,
		Point = Vector3.zero,
		UseAxes = true,
		Light = Color3.fromRGB(226, 255, 200),
		Ambient = Color3.fromRGB(86, 100, 90),
		-- The height framed: the pods stand on the shoulders.
		Frame = 12,
		LookAt = Vector3.new(0, 1.2, 0),
	},
	WitchBundle = {
		Worn = { "WitchHat" },
		Weapon = "Potion Flask",
		Hand = "Right Arm",
		-- The flask stood up in the fist by its belly, its stopper on top (its model lies along X, the stopper at -X;
		-- the bench's still looks only: the show holds it as FlaskController does, on her broom).
		Base = CFrame.fromMatrix(Vector3.zero, -Vector3.yAxis, Vector3.xAxis, Vector3.zAxis),
		Point = Vector3.zero,
		UseAxes = true,
		Light = Color3.fromRGB(255, 220, 228),
		Ambient = Color3.fromRGB(100, 84, 110),
		-- The height framed: the hat stands tall over the head.
		Frame = 12,
		LookAt = Vector3.new(0, 1.4, 0),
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
			-- The staff lunged at the lens as its skulls burst out of the jaws, the free hand thrown out after them.
			local cast = Motion.Out(math.clamp((p - 0.9) / 0.3, 0, 1)) * (1 - smooth(math.clamp((p - 2.4) / 0.6, 0, 1)))
			limbs["Right Arm"] = { Vector3.new(22 + 40 * cast, 0, 12 - 6 * cast), nil }
			limbs["Left Arm"] = { Vector3.new(20 + 52 * cast, 0, -26 + 12 * cast), nil }
			limbs["Left Leg"] = { Vector3.new(4, 0, -6), nil }
			limbs["Right Leg"] = { Vector3.new(-6, 0, 6), nil }
			limbs.Head = { Vector3.new(-4 + 6 * cast, 0, 0), nil }
			body = body * CFrame.new(0, float + 0.2 * cast, 0)
			tilt = Vector3.new(-4 - 26 * cast, 0, -4)
			impact = if p >= 1.0 then p - 1.0 else -1
		else
			-- The staff planted upright at the side, its skull over the head, the free hand raised out to the side,
			-- floating a little off the floor.
			limbs["Right Arm"] = { Vector3.new(22 + 2 * breath, 0, 12), nil }
			limbs["Left Arm"] = { Vector3.new(26, 0, -34 - 3 * breath), nil }
			limbs["Left Leg"] = { Vector3.new(4, 0, -6), nil }
			limbs["Right Leg"] = { Vector3.new(-6, 0, 6), nil }
			limbs.Head = { Vector3.new(4, -8, 0), nil }
			body = body * CFrame.new(0, float, 0)
			tilt = Vector3.new(-4, 0, -5 + 1.2 * breath)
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

-- Whether `bundle` has a show (the Show look's live scene).
function Stage.HasShow(bundle: string): boolean
	return Show.Has(bundle)
end

-- A class bundle's scene, sized and placed by `props`.
function Stage.Bundle(spec: TBundleSpec, props: { [any]: any }): GuiObject
	if spec.Look == "Show" and Show.Has(spec.Bundle) then
		return Show.Bundle(spec, props, function(): Model?
			return (Stage.Avatar and Stage.Avatar()) or Rig.StandIn()
		end)
	end
	local info = BUNDLES[spec.Bundle]
	local world = create("WorldModel")({})
	local camera = Instance.new("Camera")
	camera.FieldOfView = Lens.FOV

	local avatar = (Stage.Avatar and Stage.Avatar()) or Rig.StandIn()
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
		Rig.Wear(avatar, modelName, world, riders)
	end
	local weaponData = LoadoutCore.ByName[info.Weapon]
	local weapon = if weaponData then GunsCore.GetModel(weaponData) else nil
	local hand = avatar:FindFirstChild(info.Hand) :: BasePart
	local held =
		{ Parts = if weapon and hand then Rig.WeaponParts(weapon, weaponData, info.UseAxes, world) else {}, At = nil }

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

	-- The Move look's burst: bricks thrown off the floor where the axe's head lands, or the staff's skulls flying out of
	-- its jaws (bone blocks, a violet ember for their eyes).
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
				part.Size = Vector3.new(0.5, 0.44, 0.48)
				part.Color = Color3.fromRGB(222, 206, 172)
				iris = Instance.new("Part")
				iris.Size = Vector3.new(0.34, 0.1, 0.08)
				iris.Material = Enum.Material.Neon
				iris.Color = Color3.fromRGB(196, 150, 255)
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
				else weaponAt * Vector3.new(1.67, 0, 0.6)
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
			connection = RunService.Heartbeat:Connect(frameLabel("ShopController.Stage", function()
				step(UiClock.Now() - started)
			end))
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
