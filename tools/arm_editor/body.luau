-- Third person run offline for the arm editor: the real BodyPoseController (and, for a tool that poses itself, its real
-- controller) on a stand-in R6 body holding the real tool, standing still and aiming ahead at each pitch of Context.Pitches
-- (degrees) in turn; as each has settled, where every part is, in the root's space. body.py runs it and reads what it prints.
-- Context: Gun (a gun's Name), Model (the absolute path of its model file), Pitches.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- Seconds at each pitch: the aim follows at 16 a second and the body turns at 10.
local HOLD = 2
local ROOT = Vector3.new(0, 3, 0)

-- The controller of each tool that poses itself, its list of holders, and its motion.
local OWN = {
	Melee = { "SpatulaController", "spatulaMotion" },
	Staff = { "StaffController", "staffMotion" },
	Skull = { "SkullStaffController", "skullStaffMotion" },
	Throw = { "FlaskController", "flaskMotion" },
	Cast = { "FireballController", "fireballMotion" },
	Cup = { "DiceController", "diceMotion" },
	Shoulder = { "BoomboxController", "boomboxMotion" },
	Guitar = { "GuitarController", "guitarMotion" },
	Axe = { "AxeController", "axeMotion" },
	Book = { "EyeBookController", "eyeBookMotion" },
}

-- A module that does nothing: whatever is asked of it can be called, and gives nil (an effect, a sound), or can be asked
-- again and again (a signal, a query).
local QUIET = [[
local own = { %s }
return setmetatable(own, { __index = function() return function() return nil end end })
]]
local ENDLESS = [[
local one = {}
return setmetatable(one, {
	__index = function() return one end,
	__call = function() return one end,
	__iter = function() return function() return nil end end,
})
]]
-- What a quiet one still has to answer with, for the sums its controller does with it.
local ANSWERS = {
	eyeBookFx = "Idle = function() return 0 end, ChargeColor = function() return Color3.new(1, 1, 1) end",
	axeFx = "EmberGap = function() return math.huge end",
	guitarSounds = "Tune = { JET_LEAD = 0 }",
	spatulaFx = "SparkGap = function() return 1 end",
	boomboxFx = "Lamp = function() return 1 end",
}

local function block(name: string, size: Vector3, cframe: CFrame, parent: Instance): Part
	local part = Instance.new("Part")
	part.Name = name
	part.Size = size
	part.CFrame = cframe
	part.CanCollide = false
	part.Parent = parent
	return part
end

local function joint(name: string, part0: BasePart, part1: BasePart, c0: CFrame, c1: CFrame)
	local motor = Instance.new("Motor6D")
	motor.Name = name
	motor.Part0 = part0
	motor.Part1 = part1
	motor.C0 = c0
	motor.C1 = c1
	motor.Parent = part0
end

local function grip(name: string, arm: BasePart)
	local attachment = Instance.new("Attachment")
	attachment.Name = name
	attachment.CFrame = CFrame.new(0, -1, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	attachment.Parent = arm
end

-- tools/ree/BodyPose.luau's stand-in: an R6 body with the C0s and C1s every avatar's joints have.
local function buildBody(): Model
	local character = Instance.new("Model")
	character.Name = "Character"
	local root = block("HumanoidRootPart", Vector3.new(2, 2, 1), CFrame.new(ROOT), character)
	root.Anchored = true
	local torso = block("Torso", Vector3.new(2, 2, 1), CFrame.new(ROOT), character)
	local head = block("Head", Vector3.one * 1.25, CFrame.new(ROOT + Vector3.new(0, 1.6, 0)), character)
	local limb = Vector3.new(1, 2, 1)
	local rightArm = block("Right Arm", limb, CFrame.new(ROOT + Vector3.new(1.5, 0, 0)), character)
	local leftArm = block("Left Arm", limb, CFrame.new(ROOT + Vector3.new(-1.5, 0, 0)), character)
	local rightLeg = block("Right Leg", limb, CFrame.new(ROOT + Vector3.new(0.5, -2, 0)), character)
	local leftLeg = block("Left Leg", limb, CFrame.new(ROOT + Vector3.new(-0.5, -2, 0)), character)
	local turned = CFrame.fromMatrix(Vector3.zero, Vector3.new(-1, 0, 0), Vector3.new(0, 0, 1), Vector3.new(0, 1, 0))
	local right = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, -1), Vector3.yAxis, Vector3.new(1, 0, 0))
	local left = CFrame.fromMatrix(Vector3.zero, Vector3.new(0, 0, 1), Vector3.yAxis, Vector3.new(-1, 0, 0))
	joint("RootJoint", root, torso, turned, turned)
	joint("Neck", torso, head, CFrame.new(0, 1, 0) * turned, CFrame.new(0, -0.5, 0) * turned)
	joint("Right Shoulder", torso, rightArm, CFrame.new(1, 0.5, 0) * right, CFrame.new(-0.5, 0.5, 0) * right)
	joint("Left Shoulder", torso, leftArm, CFrame.new(-1, 0.5, 0) * left, CFrame.new(0.5, 0.5, 0) * left)
	joint("Right Hip", torso, rightLeg, CFrame.new(1, -1, 0) * right, CFrame.new(0.5, 1, 0) * right)
	joint("Left Hip", torso, leftLeg, CFrame.new(-1, -1, 0) * left, CFrame.new(-0.5, 1, 0) * left)
	grip("RightGripAttachment", rightArm)
	grip("LeftGripAttachment", leftArm)
	character.Parent = Workspace
	return character
end

local function say(name: string, value: any)
	if typeof(value) == "Vector3" then
		print(`{name} {value.X},{value.Y},{value.Z}`)
	elseif typeof(value) == "Vector2" then
		print(`{name} {value.X},{value.Y}`)
	elseif typeof(value) == "CFrame" then
		print(`{name} {table.concat({ value:GetComponents() }, ",")}`)
	elseif type(value) == "number" then
		print(`{name} {value}`)
	end
end

return function(Context)
	local core = ReplicatedStorage.GlobalShared.Core
	local ecs = ReplicatedStorage.GlobalShared.ECS
	Context.StandIn(ReplicatedStorage.Packages.Ignis, "return { Register = function(module) return module end }")
	Context.StandIn(StarterPlayer.StarterPlayerScripts.GlobalClient.Network, ENDLESS)
	Context.StandIn(core.CharacterCore, string.format(QUIET, ""))
	Context.StandIn(core.SoundsCore, string.format(QUIET, ""))
	Context.StandIn(ecs.Components, ENDLESS)
	Context.StandIn(ecs.Tags, ENDLESS)
	Context.StandIn(ecs.Worlds.World, ENDLESS)
	Context.StandIn(ecs.Worlds.EnemyWorld, ENDLESS)
	Context.StandIn(
		ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer,
		"return function() return nil end"
	)
	-- ree gives the player a PlayerScripts of its own since 0.22, and its Parent is locked: make one only if there is none
	local playerScripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	if not playerScripts then
		playerScripts = Instance.new("Folder")
		playerScripts.Name = "PlayerScripts"
		playerScripts.Parent = Players.LocalPlayer
	end
	local running = StarterPlayer.StarterPlayerScripts.GlobalClient:Clone()
	running.Parent = playerScripts

	local GunsCore = require(core.GunsCore)
	local gun = GunsCore.FromToolName(Context.Gun)
	assert(gun, "no such gun")
	local own = OWN[gun.Hold]
	if own then
		for _, module in running.Utils:GetChildren() do
			local name = module.Name
			-- A folder of kits (meleeFx) is no script: those who use it are left out of the editor.
			if not module:IsA("ModuleScript") then continue end
			if not name:match("Fx$") and not name:match("Sounds$") then continue end
			Context.StandIn(module, string.format(QUIET, ANSWERS[name] or ""))
		end
		for _, name in { "launches", "blasts", "fovPunch", "kitLayers", "heldRide" } do
			Context.StandIn(running.Utils[name], string.format(QUIET, ""))
		end
		Context.StandIn(running.Utils.targetHits, ENDLESS)
		Context.StandIn(running.Controllers.CameraController, string.format(QUIET, ""))
		Context.StandIn(running.Controllers.GamepadController, string.format(QUIET, ""))
		Context.StandIn(running.Controllers.WeaponController, string.format(QUIET, "SpellCasters = {}, ShotKicks = {}"))
		Context.StandIn(
			running.Controllers.ViewmodelController,
			string.format(QUIET, "IsActive = false, Posers = {}, Benders = {}")
		)
		Context.StandIn(running.Controllers.AbilityController.Bodies, string.format(QUIET, ""))
	end

	-- The model where GunsCore.GetModel looks for it.
	local models = Instance.new("Folder")
	models.Name = "Models"
	models.Parent = ReplicatedStorage
	local guns = Instance.new("Folder")
	guns.Name = "Guns"
	guns.Parent = models
	local rarity = Instance.new("Folder")
	rarity.Name = gun.Rarity
	rarity.Parent = guns
	local mounted = Context.Mount("ReplicatedStorage/GunSource", Context.Model)
	local model = if mounted:IsA("Model") then mounted else mounted:FindFirstChildWhichIsA("Model", true)
	model.Name = gun.ModelName
	model.Parent = rarity

	local character = buildBody()
	local humanoid = Instance.new("Humanoid")
	humanoid.Parent = character
	Players.LocalPlayer.Character = character
	local root = character.HumanoidRootPart
	local head = character.Head

	local tool = require(ReplicatedStorage.ServerUtils.buildGunTool)(gun)
	assert(tool, "no tool")
	-- Before it is in the hand: every part's place on it, and its hand points.
	local handle = tool.Handle
	local grips = require(running.Utils.gunGrips)(gun, handle, tool)
	say("GRIP Right", grips.Right)
	say("GRIP Left", grips.Left)
	say("GRIP Barrel", grips.Barrel)

	local BodyPose = require(running.Controllers.BodyPoseController)
	local controller, motion = nil, nil
	if own then
		controller = require(running.Controllers[own[1]])
		motion = require(running.Utils[own[2]])
	end
	BodyPose.OnCharacterAdded(character)
	-- Connections run last first: the tool's own code after the body's, as the game has it, is not what the pose needs (each
	-- writes joints of its own), so only the order within one is kept.
	if controller then controller.OnStart() end
	BodyPose.OnStart()

	local Tune = require(running.Controllers.BodyPoseController.Tune)
	for name, value in Tune do
		say(`TUNE {name}`, value)
	end
	local hold = if Tune.OWN_HOLDS and Tune.OWN_HOLDS[gun.Name] then Tune.OWN_HOLDS[gun.Name] else Tune.HOLDS[gun.Hold]
	for name, value in hold or {} do
		say(`HOLD {name}`, value)
	end
	for name, value in if motion then motion.Tune or {} else {} do
		say(`MOTION {name}`, value)
	end

	tool.Parent = character
	local weld = Instance.new("Weld")
	weld.Name = "RightGrip"
	weld.Part0 = character["Right Arm"]
	weld.Part1 = handle
	weld.C0 = character["Right Arm"].RightGripAttachment.CFrame
	weld.C1 = tool.Grip
	weld.Parent = character["Right Arm"]

	-- What the tool's own motion says of its frame and hands this frame, in the space it is written in.
	local function sayOwn()
		local held = (controller :: any).EditorHelds()[character]
		assert(held, "its controller holds nothing")
		local state = held.State
		if gun.Hold == "Book" then return end
		local frame = motion.Held(state)
		say("OWN Held", frame)
		say("OWN Palm", held.Palm)
		if gun.Hold == "Guitar" then
			say("OWN Right", motion.StrumHand(state, frame))
			say("OWN Left", motion.FretHand(state, frame, held.Fret))
			say("OWN Nod", motion.Nod(state))
		elseif gun.Hold == "Axe" then
			say("OWN Right", state.Hand)
			say("OWN Left", frame * motion.LeftFist(state, held.LeftPalm - held.Palm))
			local twist, chest, drop = motion.Body(state)
			say("OWN Twist", twist)
			say("OWN Chest", chest)
			say("OWN Drop", drop)
		elseif gun.Hold == "Shoulder" then
			say("OWN Nod", motion.Nod(state))
		elseif gun.Hold == "Cast" then
			say("OWN Float", motion.Float(state))
		end
	end

	local camera = Workspace.CurrentCamera
	camera.CameraType = Enum.CameraType.Scriptable
	camera.CFrame = CFrame.new(3, 7, 15)
	local clock, said = 0, 0
	RunService:BindToRenderStep("Bench", Enum.RenderPriority.Camera.Value, function(dt: number)
		clock += dt
		local degrees = Context.Pitches[math.min(math.floor(clock / HOLD) + 1, #Context.Pitches)]
		BodyPose.Target = head.Position + CFrame.Angles(math.rad(degrees), 0, 0).LookVector * 60
	end)
	RunService.Heartbeat:Connect(function()
		if said >= #Context.Pitches or clock < (said + 1) * HOLD - 0.1 then return end
		said += 1
		say("PITCH", Context.Pitches[said])
		local to = root.CFrame:Inverse()
		for _, name in { "Torso", "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" } do
			say(`BODY {name:gsub(" ", "_")}`, to * character[name].CFrame)
		end
		say("HANDLE", to * handle.CFrame)
		for _, part in tool:GetDescendants() do
			if not part:IsA("BasePart") or part == handle then continue end
			if part.Transparency >= 1 then continue end
			local mesh = if part:IsA("MeshPart")
				then (part.MeshId:match("^file://(.+)") or part.MeshId:match("%d+"))
				else "box"
			local size, color = part.Size, part.Color
			print(
				`PART {part.Name:gsub(" ", "_")} {mesh} {size.X},{size.Y},{size.Z} {table.concat(
					{ (to * part.CFrame):GetComponents() },
					","
				)} {color.R},{color.G},{color.B} {part.Transparency} {part.Material.Name}`
			)
		end
		if own then sayOwn() end
	end)
end
