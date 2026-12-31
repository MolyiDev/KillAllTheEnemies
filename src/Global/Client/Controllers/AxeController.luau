-- The Double Axe in every hand, in the match and the lobby's range (PlanEquipment.md section 6, the Minotaur bundle's
-- tier 4 Mythic): carried in both hands and swung through its combo (Client/Utils/axeMotion, AxeCore.Kind), the body
-- turning through each sweep and squared for the slam (BodyPoseController.AddSwing), every swing drawn
-- (Client/Utils/axeFx), its edges lit by its holder's rage and the combo's heat, the bodies it kills thrown away
-- (blasts); a blow that bites holds the swing a moment and jolts the view and the pad. The swings come from
-- WeaponController (SpellCasters.Chop), own and others'; what they hit is the server's (WeaponService's Spells/Chop,
-- RangeService, on AxeCore's numbers). In first person ViewmodelController draws it, posed from here (Posers.Axe).
-- Both arms and the grip are written after the Animator, on each client, for every axe it sees. Its sounds
-- (Sounds.Guns.DoubleAxe, picked in Assets/sounds/Review/DoubleAxe) are played here: a sweep's swing by the combo's
-- heat, the bite, the slam's raise, its blow and the crack it runs, and each soul reaching its holder.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BodyPoseController = require(script.Parent.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local axeFx = require(script.Parent.Parent.Utils.axeFx)
local axeMotion = require(script.Parent.Parent.Utils.axeMotion)
local blasts = require(script.Parent.Parent.Utils.blasts)
local bodyFit = require(script.Parent.Parent.Utils.bodyFit)
local floorMap = require(script.Parent.Parent.Utils.floorMap)
local jointWrites = require(script.Parent.Parent.Utils.jointWrites)
local gunGrips = require(script.Parent.Parent.Utils.gunGrips)
local viewPunch = require(script.Parent.Parent.Utils.viewPunch)
local wholeTool = require(script.Parent.Parent.Utils.wholeTool)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local wornLooks = require(script.Parent.Parent.Utils.wornLooks)
local targetHits = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.targetHits)
local AxeCore = require(ReplicatedStorage.GlobalShared.Core.AxeCore)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer
local MotionTune = axeMotion.Tune
local AxeTune = AxeCore.Tune
-- Every body drawn here, the match's and the range's dummies alike: a killed one leaves it as it dies.
local DrawnBodiesQuery = EnemyWorld:query(Components.CFrame):with(Tags.Enemy):cached()

local AxeController = {}

local SOUND_GROUP = "Guns.DoubleAxe"
-- A sweep's swing bag by the combo's heat, a quarter a sweep: louder and deeper toward the slam.
local SWING_BAGS = table.freeze({ "Swing1", "Swing2", "Swing3", "Swing4" })

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
AxeController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The edges' light is written when it moves this much.
	GLOW_STEP = 0.04,
	-- Each blade's ribbon runs from BLADE_ROOT across the haft from the socket's middle out to BLADE_EDGE, at the
	-- socket's middle along it.
	BLADE_ROOT = 0.9,
	BLADE_EDGE = 1.9,
	-- The ember box round the head: this deep, this wide across both blades, this long along the haft.
	EMBER_BOX = Vector3.new(0.5, 3.6, 3.2),
	-- The view's answer to its own swing biting: a jolt, more deep in the rage; the slam's much bigger, and felt by
	-- everybody near it (fading to nothing SLAM_SHAKE_REACH studs off).
	SWEEP_SHAKE = 0.55,
	RAGE_SHAKE = 0.6,
	SLAM_SHAKE = 2.2,
	SLAM_SHAKE_REACH = 45,
	SHAKE_ROUGHNESS = 0.07,
	SHAKE_SECONDS = 0.24,
	SLAM_SHAKE_SECONDS = 0.4,
	-- The pad's (and a phone's) buzz for its own holder: a sweep that bites, and the slam.
	BITE_RUMBLE = 0.4,
	BITE_RUMBLE_SECONDS = 0.08,
	SLAM_RUMBLE = 1,
	SLAM_RUMBLE_SECONDS = 0.3,
	-- The hit-stop: a swing that meets a body holds at HIT_STOP_PACE of its speed for HIT_STOP seconds (the slam's
	-- SLAM_STOP), as a blade biting in (the motion only: what it hits is the server's).
	HIT_STOP = 0.06,
	SLAM_STOP = 0.12,
	HIT_STOP_PACE = 0.12,
	-- A body's own width in the arc's test of whether a sweep will meet one, as AxeCore's server side takes a body.
	BODY_RADIUS = 1,
	-- A blow or a kill by a holder this long after their swing's blow landed is that swing's: it gashes, it sends a
	-- soul home (a sweep's slash and the slam's crack reach far after the blade).
	CHOP_WINDOW = 0.8,
	-- The slam's fissure is traced over the floor in stretches of FISSURE_STEP studs, each point jittered up to
	-- FISSURE_JITTER across, found by a cast down from FLOOR_PROBE over the holder's feet (FLOOR_DROP under them).
	FISSURE_STEP = 3.2,
	FISSURE_JITTER = 0.9,
	FLOOR_PROBE = 4,
	FLOOR_DROP = 12,
	-- What the broken floor is drawn in over no part to take a colour from.
	FLOOR_COLOR = Color3.fromRGB(140, 132, 120),
	-- The sounds: voices a take in each pool. A soul home this soon after the holder's last one played is not played
	-- (5 frames): six can land in a burst, and a small cue repeated that fast reads as one smear.
	SOUND_VOICES = 3,
	MEND_GAP = 5 / 60,
})

-- The holder's feet under the head a chop leaves from (WeaponService's origin, Chop's FEET_UNDER_EYE), and under the
-- root.
local FEET_UNDER_EYE = 3 + GunsCore.Tune.EYE_HEIGHT
local FEET_UNDER_ROOT = 3
-- How far a body's size (bodyFit.Of) moves before a held axe is measured again.
local SCALE_STEP = 0.01

-- A swing's blow to draw: when (os.clock), its kind, its flat way and the holder's feet at the press (the slam's are read
-- again as it lands, as the server deals it: MeleeCore.Stand), whether a body stood in its reach at the press (it bites),
-- and the combo's heat once it has landed (0 after the slam to 1 with the slam next).
type TImpact = {
	At: number,
	Kind: AxeCore.TSwingKind,
	Way: Vector3,
	Feet: Vector3,
	HasBody: boolean,
	Heat: number,
}

type THeld = {
	Character: Model,
	Tool: Tool,
	-- The axe as its holder has it (their passives on it): its reaches and its slam's count.
	Gun: TData.TGun,
	State: axeMotion.TState,
	Torso: BasePart?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	RightShoulder: Motor6D?,
	LeftShoulder: Motor6D?,
	Grip: Weld?,
	-- The axe's surfaces, whose edges this lights, and how lit they were last written.
	Surfaces: { SurfaceAppearance },
	Glow: number,
	-- How many times an avatar's own size the holder's body is (a class's, an ultimate's: the axe grows with it), and
	-- where the right palm closes at rest, and the left, in the Handle's space at an avatar's own size (the motion's:
	-- axeMotion poses a body of that size, and its frames are grown as they are written); each blade's root and edge
	-- in the Handle as it is (what the ribbons ride) and the head's frame (where the embers and flames are born).
	Scale: number,
	Palm: Vector3,
	LeftPalm: Vector3,
	Blades: { Vector3 },
	Head: CFrame,
	-- The blow waiting to be drawn, when the last one landed (os.clock), the hit-stop's end, the next ember, the
	-- swing's flat way (what its gashes are drawn across), and the combo's heat as the last blow left it.
	Impact: TImpact?,
	StruckAt: number,
	StopUntil: number,
	NextEmberAt: number,
	Way: Vector3,
	Heat: number,
	-- When a soul home last played its sound (os.clock).
	MendAt: number,
	-- Whether it is posed in third person this frame (not first person's own).
	IsPosed: boolean,
}

local helds: { [Model]: THeld } = {}
-- Tools seen that are not an axe (weak: a tool is forgotten with it), so a body holding one is not looked up by name
-- every frame.
local otherTools: { [Tool]: true } = setmetatable({}, { __mode = "k" }) :: any
-- Sound pools by bag. The holder's own chops have pools of their own: SoundsCore merges a cue's repeats, and an ally's
-- chop must never swallow one of theirs.
local soundPools: { [string]: { SoundsCore.TSoundPool } } = {}
local ownSoundPools: { [string]: { SoundsCore.TSoundPool } } = {}

-- ================================================================ Building

local function surfacesOf(tool: Tool): { SurfaceAppearance }
	local surfaces = {}
	for _, descendant in wornLooks.ToolDescendants(tool) do
		if descendant:IsA("SurfaceAppearance") then surfaces[#surfaces + 1] = descendant end
	end
	return surfaces
end

-- What of `held` follows its body's size, measured off the axe as it is now (a body that grows or shrinks grows its
-- axe with it); its swing, blow and heat are left as they are.
local function measure(held: THeld, handle: BasePart)
	local grips = gunGrips(held.Gun, handle, held.Tool)
	local scale = bodyFit.Of(held.Root)
	local palm = grips.Right
	local head = MotionTune.HEAD * scale

	held.Scale = scale
	held.Palm = palm / scale
	held.LeftPalm = grips.Left / scale
	local blades = held.Blades
	blades[1] = palm + Vector3.new(0, Tune.BLADE_ROOT * scale, -head)
	blades[2] = palm + Vector3.new(0, Tune.BLADE_EDGE * scale, -head)
	blades[3] = palm + Vector3.new(0, -Tune.BLADE_ROOT * scale, -head)
	blades[4] = palm + Vector3.new(0, -Tune.BLADE_EDGE * scale, -head)
	held.Head = CFrame.new(palm + Vector3.new(0, 0, -head))
end

local function newHeld(character: Model, tool: Tool, gun: TData.TGun): THeld?
	local handle = wholeTool(tool)
	if not handle then return nil end
	local torso = character:FindFirstChild("Torso") :: BasePart?
	local made: THeld = {
		Character = character,
		Tool = tool,
		Gun = gun,
		State = axeMotion.New(),
		Torso = torso,
		Root = character:FindFirstChild("HumanoidRootPart") :: BasePart?,
		Humanoid = character:FindFirstChildOfClass("Humanoid"),
		RightShoulder = if torso then torso:FindFirstChild("Right Shoulder") :: Motor6D? else nil,
		LeftShoulder = if torso then torso:FindFirstChild("Left Shoulder") :: Motor6D? else nil,
		Grip = nil,
		Surfaces = surfacesOf(tool),
		Glow = -1,
		Scale = 1,
		Palm = Vector3.zero,
		LeftPalm = Vector3.zero,
		Blades = table.create(4),
		Head = CFrame.identity,
		Impact = nil,
		StruckAt = -math.huge,
		StopUntil = 0,
		NextEmberAt = 0,
		Way = -Vector3.zAxis,
		Heat = 0,
		MendAt = -math.huge,
		IsPosed = false,
	}
	measure(made, handle)
	return made
end

local function drop(character: Model)
	if not helds[character] then return end
	helds[character] = nil
	axeFx.Drop(character)
end

-- ================================================================ Reading

local function isOwnView(held: THeld): boolean
	return held.Character == LocalPlayer.Character and ViewmodelController.IsActive
end

-- The Handle's frame where the axe is drawn this frame and its part: first person's copy, else the held tool's own.
local function drawnHandle(held: THeld): (CFrame?, BasePart?)
	if isOwnView(held) then return ViewmodelController.GetHandle(), ViewmodelController.GetHandlePart() end
	local handle = held.Tool:FindFirstChild("Handle")
	if not handle or not handle:IsA("BasePart") then return nil, nil end
	return handle.CFrame, handle
end

-- How deep into its rage the holder is (AxeCore.Fury of their health): the match mirrors health on the Humanoid.
local function furyOf(held: THeld): number
	local humanoid = held.Humanoid
	if not humanoid or humanoid.MaxHealth <= 0 then return 0 end
	return AxeCore.Fury(humanoid.Health / humanoid.MaxHealth)
end

local function setGlow(held: THeld)
	local glow = axeMotion.Glow(held.State)
	if math.abs(glow - held.Glow) < Tune.GLOW_STEP then return end
	held.Glow = glow
	for _, surface in held.Surfaces do
		surface.EmissiveStrength = glow
	end
end

-- ================================================================ Sounds

local function playPooled(node: string, at: Vector3, isOwn: boolean)
	local cache = if isOwn then ownSoundPools else soundPools
	local pools = cache[node] or {}
	-- Asked again while empty: the bag may not be in the tree yet.
	if #pools == 0 then
		pools = SoundsCore.CreateVariantPools(SOUND_GROUP, node, Tune.SOUND_VOICES)
		cache[node] = pools
	end
	SoundsCore.PlayPooledRandom(pools, at)
end

-- Whether a drawn body stands where swing `kind` of `gun` from the holder's `feet` along `way` lands: the blade bites
-- as it lands. What it hits is still the server's; this only times the bite to the blade instead of a round trip after.
local function hasBodyInReach(feet: Vector3, way: Vector3, kind: AxeCore.TSwingKind, gun: TData.TGun): boolean
	local reach = AxeCore.Reach(gun) + AxeTune.GRACE
	for _, cframe in DrawnBodiesQuery do
		local position = (cframe :: CFrame).Position
		if math.abs(position.Y - feet.Y) > AxeTune.HEIGHT + 3 then continue end
		local dx, dz = position.X - feet.X, position.Z - feet.Z
		local isIn = if kind == "Slam"
			then AxeCore.SlamAt(dx, dz, Tune.BODY_RADIUS, way.X, way.Z, gun) ~= nil
			else AxeCore.Bearing(dx, dz, Tune.BODY_RADIUS, way.X, way.Z, reach) ~= nil
		if isIn then return true end
	end
	return false
end

-- The arena in a match (sightCast's own), the lobby's world in the lobby (its range's floor and walls).
local lobbyParams: RaycastParams? = nil
local function castParams(): RaycastParams?
	if Workspace:FindFirstChild("Arena") then return nil end
	if lobbyParams then return lobbyParams end
	local lobby = Workspace:FindFirstChild("Lobby")
	if not lobby then return nil end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { lobby }
	lobbyParams = params
	return params
end

-- The floor under `at` (cast down from FLOOR_PROBE over it) and its colour, or `at` itself and a stone grey when
-- there is none in reach.
local function floorUnder(at: Vector3): (Vector3, Color3)
	local floor, _, part = floorMap.Under(at + Vector3.yAxis * Tune.FLOOR_PROBE, Tune.FLOOR_DROP, castParams())
	return floor or at, if part and not part:IsA("Terrain") then part.Color else Tune.FLOOR_COLOR
end

-- The slam's fissure over the floor from the holder's `feet` along `way` for `gun`: the impact first, then a point
-- every FISSURE_STEP to its end, each jittered across and dropped onto the floor under it.
local function fissurePoints(feet: Vector3, way: Vector3, gun: TData.TGun): { Vector3 }
	local _, length = AxeCore.SlamReach(gun)
	local side = Vector3.new(-way.Z, 0, way.X)
	local count = math.max(math.ceil((length - AxeTune.SLAM_AHEAD) / Tune.FISSURE_STEP), 1)
	local points = table.create(count + 1)
	points[1] = (floorUnder(feet + way * AxeTune.SLAM_AHEAD))
	local turn = if math.random() < 0.5 then -1 else 1
	for index = 1, count do
		local along = AxeTune.SLAM_AHEAD + (length - AxeTune.SLAM_AHEAD) * index / count
		turn = -turn
		local jitter = if index == count then 0 else turn * Tune.FISSURE_JITTER * (0.4 + 0.6 * math.random())
		points[index + 1] = (floorUnder(feet + way * along + side * jitter))
	end
	return points
end

local function shakeOwn(held: THeld, magnitude: number)
	if held.Character ~= LocalPlayer.Character then return end
	CameraController.Shake(magnitude, Tune.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
end

-- ================================================================ Stepping

-- A swing's blow lands: a sweep's blade crosses the aim (its flash), the slam's head hits the floor (its burst,
-- crater, shockwave and fissure); the edges flare, the kills are thrown away from it, and on a bite the swing holds a
-- moment and the view jolts.
local function strike(held: THeld, impact: TImpact, handle: CFrame, now: number)
	local root = held.Root
	if not root then return end
	local isClose = isOwnView(held)
	local fury = held.State.Fury
	local isOwn = held.Character == LocalPlayer.Character
	local isSlam = impact.Kind == "Slam"
	held.StruckAt = now
	held.Heat = impact.Heat
	axeMotion.SetHeat(held.State, impact.Heat)
	axeMotion.Struck(held.State, isSlam)
	if isOwn and isClose then viewPunch.Blow(axeMotion.KICKS[impact.Kind]) end

	if isSlam then
		impact.Feet, impact.Way = MeleeCore.Stand(root.CFrame, impact.Way)
		local points = fissurePoints(impact.Feet, impact.Way, held.Gun)
		local radius, length, halfWidth = AxeCore.SlamReach(held.Gun)
		local _, color = floorUnder(impact.Feet)
		axeFx.Slam({
			Points = points,
			Radius = radius,
			Length = length,
			HalfWidth = halfWidth,
			Feet = impact.Feet,
			Way = impact.Way,
			Fury = fury,
			Color = color,
			Params = castParams(),
			IsClose = isClose,
			IsOwn = isOwn,
		})
		blasts.Add(points[1], radius)
		held.StopUntil = now + Tune.SLAM_STOP
		playPooled("Slam", points[1], isOwn)
		playPooled("Crack", points[1], isOwn)
		if isOwn then GamepadController.Rumble(Tune.SLAM_RUMBLE, Tune.SLAM_RUMBLE_SECONDS) end
		-- Everybody near feels it, its holder most.
		local distance = (Workspace.CurrentCamera.CFrame.Position - points[1]).Magnitude
		local share = if isOwn then 1 else 1 - distance / Tune.SLAM_SHAKE_REACH
		if share > 0 then
			CameraController.Shake(
				Tune.SLAM_SHAKE * share * share * (1 + fury * 0.4),
				Tune.SHAKE_ROUGHNESS,
				Tune.SLAM_SHAKE_SECONDS
			)
		end
		return
	end

	local at = handle * held.Head.Position
	axeFx.Blow(at, impact.Way, isClose)
	axeFx.Rage(root.Position - Vector3.yAxis * FEET_UNDER_ROOT, fury)
	blasts.Add(root.Position, AxeCore.Reach(held.Gun) + AxeTune.GRACE)
	if not impact.HasBody then return end

	held.StopUntil = now + Tune.HIT_STOP
	shakeOwn(held, Tune.SWEEP_SHAKE + Tune.RAGE_SHAKE * fury)
	playPooled("Chop", at, isOwn)
	if isOwn then GamepadController.Rumble(Tune.BITE_RUMBLE, Tune.BITE_RUMBLE_SECONDS) end
end

local function stepHeld(held: THeld, frameDt: number, now: number)
	local state = held.State
	local fury = furyOf(held)
	axeMotion.SetFury(state, fury)
	local dt = if now < held.StopUntil then frameDt * Tune.HIT_STOP_PACE else frameDt
	axeMotion.Step(state, dt)
	setGlow(held)
	held.IsPosed = not isOwnView(held)

	local handle, host = drawnHandle(held)
	if not handle or not host then return end
	axeFx.Edges(held.Character, host, held.Blades, axeMotion.IsCutting(state))

	-- Embers off the edges, more the deeper the rage.
	axeFx.Head(held.Character, host, held.Head, Tune.EMBER_BOX, not held.IsPosed)
	if now >= held.NextEmberAt then
		local gap = axeFx.EmberGap(fury)
		held.NextEmberAt = now + math.min(gap, 1)
		if gap < math.huge then axeFx.Ember(held.Character) end
	end
	-- Flames off the head by the combo's heat: the nearer the slam, the more.
	axeFx.Blaze(held.Character, held.Heat, frameDt)

	local impact = held.Impact
	if impact and now >= impact.At then
		held.Impact = nil
		strike(held, impact, handle, now)
	end
end

-- Every character holding an axe gets one; one whose tool is gone, or whose holder is down, is dropped.
local function track()
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if not character then continue end
		local tool = character:FindFirstChildOfClass("Tool")
		local held = helds[character]
		if held and held.Tool == tool then
			-- A body that has grown or shrunk holds an axe that did too: it is measured again in place, never made
			-- anew, which would cut the swing under way on every step of a frenzy's shrink.
			if math.abs(bodyFit.Of(held.Root) - held.Scale) < SCALE_STEP then continue end
			local handle = tool:FindFirstChild("Handle")
			if not handle or not handle:IsA("BasePart") then continue end
			measure(held, handle)
			axeFx.Resize(character, held.Blades)
			continue
		end
		if held then drop(character) end
		if not tool or otherTools[tool] then continue end
		local gun = GunsCore.FromToolName(tool.Name)
		if not gun or gun.Hold ~= "Axe" then
			otherTools[tool] = true
			continue
		end
		-- A body down with the axe still in its hands is dropped below: not made again every frame it lies there.
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid and humanoid.Health <= 0 then continue end
		local made = newHeld(character, tool, wornEquipment.Shape(gun, player))
		if made then helds[character] = made end
	end

	for character, held in helds do
		local humanoid = held.Humanoid
		if not character.Parent or not held.Tool.Parent or (humanoid and humanoid.Health <= 0) then drop(character) end
	end
end

local function render(frameDt: number)
	track()
	local dt = AxeController.GetDeltaTime(frameDt)
	local now = os.clock()
	for _, held in helds do
		stepHeld(held, dt, now)
	end
	axeFx.Step(if frameDt > 0 then dt / frameDt else 1)
end

-- The arm `shoulder` (its Motor6D) posed as `arm` (the arm part's frame in torso space) over the Animator.
local function setArm(shoulder: Motor6D?, torsoFrame: CFrame, arm: CFrame)
	if not shoulder then return end
	shoulder.Transform = (torsoFrame * shoulder.C0):Inverse() * torsoFrame * arm * shoulder.C1
end

-- After the Animator: both arms on the haft and the axe in the right hand through the tool's grip weld, as the motion
-- has it. The torso has already taken the swing's twist (BodyPoseController), so torso space turns with it.
local function animate()
	for character, held in helds do
		local torso = held.Torso
		if not held.IsPosed or not torso then continue end
		local state = held.State
		local torsoFrame = torso.CFrame
		local axeFrame = axeMotion.Held(state)
		local scale = held.Scale
		local right = state.Hand
		local left = axeFrame * axeMotion.LeftFist(state, held.LeftPalm - held.Palm)
		local rightArm = bodyFit.Sized(axeMotion.ArmFrame(1, right), scale)
		setArm(held.RightShoulder, torsoFrame, rightArm)
		setArm(held.LeftShoulder, torsoFrame, bodyFit.Sized(axeMotion.ArmFrame(-1, left), scale))

		local grip = held.Grip
		if not grip or not grip.Parent then
			local arm = character:FindFirstChild("Right Arm")
			local found = if arm then arm:FindFirstChild("RightGrip") else nil
			grip = if found and found:IsA("Weld") then found else nil
			held.Grip = grip
		end
		if not grip then continue end
		-- In the torso's space, as the arm is.
		jointWrites.Grip(grip, rightArm, bodyFit.Sized(axeFrame, scale) * CFrame.new(-held.Palm * scale))
	end
end

-- BodyPoseController's swing: the torso's twist, the chest's lean and the torso's drop of a body chopping.
local function swingOf(model: Model): (number?, number?, number?)
	local held = helds[model]
	if not held then return nil end
	return axeMotion.Body(held.State)
end

-- ViewmodelController's Poser for "Axe": the held axe's Handle, both hands and both shoulders as first person draws
-- them, in the view's space.
local function pose(tool: Tool): (CFrame?, Vector3?, Vector3?, Vector3?, Vector3?)
	local character = tool.Parent
	local held = if character and character:IsA("Model") then helds[character] else nil
	if not held or held.Tool ~= tool then return nil end
	local axeFrame = axeMotion.HeldFirstPerson(held.State)
	local right, left, rightShoulder, leftShoulder =
		axeMotion.FirstPersonArms(held.State, axeFrame, held.LeftPalm - held.Palm)
	return axeFrame * CFrame.new(-held.Palm), axeFrame * right, axeFrame * left, rightShoulder, leftShoulder
end

-- Swing number `count` of `gun` by `shooter` toward `target`: its motion begins, a sweep's slash is thrown on
-- AxeCore's beats, and its blow is drawn when it lands, as the server deals it.
local function chop(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local held = helds[shooter]
	if not held then
		local tool = shooter:FindFirstChildOfClass("Tool")
		local made = if tool then newHeld(shooter, tool, gun) else nil
		if not made then return end
		held = made
		helds[shooter] = made
	end
	local root = held.Root
	if not root then return end

	-- A swing caught before the last one's blow landed lands that one now.
	local waiting = held.Impact
	if waiting then
		local handle = drawnHandle(held)
		held.Impact = nil
		if handle then strike(held, waiting, handle, os.clock()) end
	end
	held.Gun = gun
	local kind = AxeCore.Kind(count, gun)
	local rate = if isOwn then 1 + WeaponController.GetFireRateBonus() else 1
	axeMotion.Swing(held.State, kind, gun.FireInterval / rate)
	local head = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT
	local way = AxeCore.Way(head, target, root.CFrame.LookVector)
	local feet = head - Vector3.yAxis * FEET_UNDER_EYE
	held.Way = way
	-- The combo's heat once this swing has landed: a sweep nearer the slam is hotter, the slam spends it.
	local every = AxeCore.SlamEvery(gun)
	local heat = if kind == "Slam" then 0 else (count % every) / math.max(every - 1, 1)
	if kind == "Slam" then
		local _, host = drawnHandle(held)
		if host then axeFx.Raise(host, held.Head, isOwnView(held)) end
	else
		axeFx.Sweep({
			Feet = feet,
			Way = way,
			Kind = kind,
			Reach = AxeCore.Reach(gun),
			Fury = held.State.Fury,
			Heat = heat,
			IsClose = isOwnView(held),
		})
	end
	-- Asked at the press: by the time the blow lands, the server's kill may have taken the body it meets.
	held.Impact = {
		At = os.clock() + axeMotion.ImpactAfter(kind),
		Kind = kind,
		Way = way,
		Feet = feet,
		HasBody = hasBodyInReach(feet, way, kind, gun),
		Heat = heat,
	}
	local swingBag = SWING_BAGS[math.clamp(math.round(heat * #SWING_BAGS), 1, #SWING_BAGS)]
	playPooled(if kind == "Slam" then "Raise" else swingBag, head, isOwn)
end

-- The holder of character id `attackerId` while their chop is fresh: their held axe, else nil.
local function chopperOf(attackerId: number): THeld?
	local entity = CharacterCore.GetCharacterByInstanceId(attackerId)
	local character = if entity then World:get(entity, Components.Model) :: Model? else nil
	local held = if character then helds[character] else nil
	if not held or os.clock() - held.StruckAt > Tune.CHOP_WINDOW then return nil end
	return held
end

-- A blow by `attackerId` on a body whose chest is at `chest`: a holder's swing gashes it; a kill sends a soul home.
local function cut(attackerId: number, chest: Vector3, isKill: boolean)
	local held = chopperOf(attackerId)
	if not held then return end
	axeFx.Gash(chest, held.Way, isOwnView(held))
	local root = held.Root
	if isKill and root then axeFx.Soul(chest, held.Character, root, isOwnView(held)) end
end

-- A soul reached its holder: their edges flare with it, and it sounds unless one just did.
local function mended(holder: Model)
	local held = helds[holder]
	if not held then return end
	axeMotion.Struck(held.State)
	local root = held.Root
	local now = os.clock()
	if not root or now - held.MendAt < Tune.MEND_GAP then return end
	held.MendAt = now
	playPooled("Mend", root.Position, holder == LocalPlayer.Character)
end

AxeController.OnCharacterRemoving = function(character: Model)
	drop(character)
end

AxeController.OnStart = function()
	WeaponController.SpellCasters.Chop = chop
	ViewmodelController.Posers.Axe = pose
	BodyPoseController.AddSwing(swingOf)
	axeFx.OnMended = mended
	targetHits.Damaged:Connect(function(_, attackerId: number, _, chest: Vector3)
		cut(attackerId, chest, false)
	end)
	targetHits.Killed:Connect(function(bodyId: number, killerId: number, _, _, chest: Vector3)
		-- A kill that pays nothing heals nothing (the server's Chop counts only kills that pay): no soul flies.
		cut(killerId, chest, not targetHits.Barren[bodyId])
	end)
	-- After the camera's and WeaponController's PreRender: the view and the aim are this frame's.
	RunService.PreRender:Connect(frameLabel("AxeController1", render))
	RunService.PreSimulation:Connect(frameLabel("AxeController2", animate))
end

return Ignis.Register(AxeController)
