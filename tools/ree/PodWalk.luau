-- Getting into a rest's pod, frame by frame (tools/ree/podwalk.sh): the real WalkIn, Riders, BodyPoseController and the
-- clips over a walking body, from several starts, as its own player sees it and as a teammate does. Whichever body is
-- drawn may never step, turn or throw a limb further in a frame than a walk does, and one of the two is
-- always there, never both.
local KeyframeSequenceProvider = game:GetService("KeyframeSequenceProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")

-- The most a drawn body may do in one frame of 1/60 s: its torso's place (a walk's 16 studs a second, and its sway) and
-- turn, and a limb's end off its torso.
local STEP, TURN, LIMB = 0.4, 14, 0.7
-- Frames the word for its body takes to reach a teammate.
local LATE = 6

-- Out of the door and across it (studs, in the pod's frame), the way it faces and the speed it has (out, across).
local STARTS = {
	{ Name = "straight ahead", Out = 14, Side = 0, Face = Vector2.new(-1, 0) },
	{ Name = "from the side", Out = 8, Side = 7, Face = Vector2.new(-0.5, -1) },
	{ Name = "beside the pod", Out = 3.5, Side = -8, Face = Vector2.new(0, 1) },
	{ Name = "facing away", Out = 11, Side = 2, Face = Vector2.new(1, 0) },
	{ Name = "at the ramp, back to it", Out = 6.2, Side = 0, Face = Vector2.new(1, 0) },
	{ Name = "running in", Out = 13, Side = -3, Face = Vector2.new(-1, 0.2), Speed = 16 },
	{ Name = "running past", Out = 7, Side = 3, Face = Vector2.new(-0.7, 1), Speed = 16 },
	{ Name = "gliding", Out = 12, Side = 4, Face = Vector2.new(-1, 0), Look = "Glide" },
	{ Name = "on wings", Out = 12, Side = -4, Face = Vector2.new(-1, 0), Look = "Wings" },
	{ Name = "the Stampede, running", Out = 14, Side = 2, Face = Vector2.new(-1, 0), Look = "Stampede", Speed = 16 },
	{ Name = "stuck where it stands", Out = 12, Side = 5, Face = Vector2.new(-1, 0), IsStuck = true },
	{ Name = "called off on the way", Out = 14, Side = 3, Face = Vector2.new(-1, 0), Cancel = 20 },
}

local R6 = {
	{
		"RootJoint",
		"HumanoidRootPart",
		"Torso",
		CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, 0, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	},
	{
		"Neck",
		"Torso",
		"Head",
		CFrame.new(0, 1, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
		CFrame.new(0, -0.5, 0, -1, 0, 0, 0, 0, 1, 0, 1, 0),
	},
	{
		"Right Shoulder",
		"Torso",
		"Right Arm",
		CFrame.new(1, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(-0.5, 0.5, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	},
	{
		"Left Shoulder",
		"Torso",
		"Left Arm",
		CFrame.new(-1, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(0.5, 0.5, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	},
	{
		"Right Hip",
		"Torso",
		"Right Leg",
		CFrame.new(1, -1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
		CFrame.new(0.5, 1, 0, 0, 0, 1, 0, 1, 0, -1, 0, 0),
	},
	{
		"Left Hip",
		"Torso",
		"Left Leg",
		CFrame.new(-1, -1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
		CFrame.new(-0.5, 1, 0, 0, 0, -1, 0, 1, 0, 1, 0, 0),
	},
}
local LIMBS = { "Head", "Right Arm", "Left Arm", "Right Leg", "Left Leg" }

local function body(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local function part(called: string, size: Vector3)
		local made = Instance.new("Part")
		made.Name = called
		made.Size = size
		made.CanCollide = called == "HumanoidRootPart" or called == "Torso"
		made.Transparency = if called == "HumanoidRootPart" then 1 else 0
		made.Parent = model
	end
	part("HumanoidRootPart", Vector3.new(2, 2, 1))
	part("Torso", Vector3.new(2, 2, 1))
	part("Head", Vector3.new(2, 1, 1))
	for _, limb in { "Right Arm", "Left Arm", "Right Leg", "Left Leg" } do
		part(limb, Vector3.new(1, 2, 1))
	end
	for _, row in R6 do
		local joint = Instance.new("Motor6D")
		joint.Name = row[1]
		joint.Part0 = (model :: any)[row[2]]
		joint.Part1 = (model :: any)[row[3]]
		joint.C0 = row[4]
		joint.C1 = row[5]
		joint.Parent = (model :: any)[row[2]]
	end
	model.PrimaryPart = (model :: any).HumanoidRootPart
	local humanoid = Instance.new("Humanoid")
	humanoid.RigType = Enum.HumanoidRigType.R6
	local animator = Instance.new("Animator")
	animator.Parent = humanoid
	humanoid.Parent = model
	return model
end

return function(Context)
	local scripts = StarterPlayer.StarterPlayerScripts
	local shared = ReplicatedStorage.GlobalShared
	Context.StandIn(ReplicatedStorage.Packages.Ignis, "return { Register = function(module) return module end }")
	Context.StandIn(
		scripts.GlobalClient.Network,
		"return { Server = { Weapons = { Aims = { On = function() end } } } }"
	)
	Context.StandIn(shared.Core.CharacterCore, "return {}")
	Context.StandIn(shared.Core.SoundsCore, "return { FindNamed = function() return nil end }")
	Context.StandIn(shared.ECS.Components, "return {}")
	Context.StandIn(shared.ECS.Worlds.World, "return {}")
	local playerScripts = Players.LocalPlayer:FindFirstChild("PlayerScripts")
	if not playerScripts then
		playerScripts = Instance.new("Folder")
		playerScripts.Name = "PlayerScripts"
		playerScripts.Parent = Players.LocalPlayer
	end
	local running = scripts.GlobalClient:Clone()
	running.Parent = playerScripts
	local controllers = running.Controllers
	Context.StandIn(
		controllers.CameraController,
		"return { PullOut = function() end, IsArmed = false, IsShoulderLocked = function() return false end }"
	)
	Context.StandIn(controllers.WeaponController, "return { SetMounted = function() end }")
	Context.StandIn(controllers.FootstepsController, "return { StepOn = function() end, Forget = function() end }")
	Context.StandIn(controllers.EquipmentWearController, "return { StandIn = function() return {} end }")
	Context.StandIn(controllers.EmotesController, "return { Stop = function() end }")

	-- The clips from their sources, in the place of the ids the game plays them by.
	local source = Context.ReadSource(shared.Utils.podClips)
	for _, name in { "GetIn", "Seat" } do
		local clip = Context.Mount(`ReplicatedStorage/Clip{name}`, `{Context.Clips}/{name}.rbxm`)
		local sequence = if clip:IsA("KeyframeSequence")
			then clip
			else clip:FindFirstChildWhichIsA("KeyframeSequence", true)
		local id = KeyframeSequenceProvider:RegisterKeyframeSequence(sequence)
		local count
		local before = "(\t" .. name .. ' = table%.freeze%({%s*Id = )"[^"]+"'
		source, count = string.gsub(source, before, `%1"{id}"`)
		assert(count == 1, `no {name} in podClips`)
	end
	Context.StandIn(shared.Utils.podClips, source)

	local BodyPose = require(controllers.BodyPoseController)
	local Steer = require(controllers.AbilityController.Steer)
	local hiddenBodies = require(running.Utils.hiddenBodies)
	local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
	local WalkIn = require(scripts.Client.Controllers.PodController.WalkIn)
	local Riders = require(scripts.Client.Controllers.PodController.Riders)
	BodyPose.OnStart()

	local floor = Instance.new("Part")
	floor.Anchored = true
	floor.Size = Vector3.new(400, 1, 400)
	floor.CFrame = CFrame.new(0, -0.5, 0)
	floor.Parent = Workspace
	-- Nothing falls: the walk below is flat.
	Workspace.Gravity = 0
	local mate = Context.Join({ identity = { name = "Mate" } })

	local pod = CFrame.new(0, 0, 0) * CFrame.Angles(0, 0.6, 0)
	local seat = PodCore.SeatRoot(pod)
	local failed, checks = 0, 0

	-- Its body's walk, and what AbilityController, TimeController and CameraController do with Steer.
	local own: Model? = nil
	local pressed: Vector3? = nil
	local isStuck = false
	RunService:BindToRenderStep("PodWalkKeys", Enum.RenderPriority.Input.Value + 1, function()
		local humanoid = if own then own:FindFirstChildOfClass("Humanoid") else nil
		if not humanoid then return end
		humanoid.AutoRotate = false
		-- The walk itself is not emulated: its speed comes up to the asked one as a Humanoid's does.
		local face, root = Steer.Face, (own :: any).HumanoidRootPart
		local wanted = if isStuck then Vector3.zero else (Steer.Way or pressed or Vector3.zero) * 16 * Steer.Pace
		if root.Anchored then return end
		root.AssemblyLinearVelocity = root.AssemblyLinearVelocity:Lerp(wanted, 1 - math.exp(-20 / 60))
		if not face then return end
		local current = math.atan2(-root.CFrame.LookVector.X, -root.CFrame.LookVector.Z)
		local off = (math.atan2(-face.X, -face.Z) - current + math.pi) % (2 * math.pi) - math.pi
		root.CFrame = CFrame.new(root.Position) * CFrame.Angles(0, current + off * (1 - math.exp(-18 / 60)), 0)
	end)

	local function play(start: any, isMate: boolean)
		local model = body(start.Name)
		local player = if isMate then mate else Players.LocalPlayer
		local driver = if isMate then body("Driver") else model
		for _, who in if isMate then { driver, model } else { model } do
			local at = pod * Vector3.new(start.Side, 3, -start.Out)
			local face = pod:VectorToWorldSpace(Vector3.new(start.Face.Y, 0, -start.Face.X))
			who:PivotTo(CFrame.lookAt(at, at + face))
			who.Parent = Workspace
		end
		-- A teammate's screen: the body runs on another client (the driver, off to the side of the world), drawn here LATE.
		local offset = Vector3.new(0, 0, 0)
		if isMate then
			offset = Vector3.new(120, 0, 0)
			driver:PivotTo(driver:GetPivot() + offset)
		end
		player.Character = model
		BodyPose.OnCharacterAdded(model)
		if start.Look == "Glide" then BodyPose.Glide(model, true, false) end
		if start.Look == "Wings" then BodyPose.Glide(model, true, true) end
		if start.Look == "Stampede" then BodyPose.Stampede(model, true) end
		own = driver
		isStuck = start.IsStuck == true
		local root = (model :: any).HumanoidRootPart
		local driven = (driver :: any).HumanoidRootPart
		local track: { CFrame } = {}
		local serverHolds = math.huge
		local frame, walk, taken, began = 0, nil, nil, nil
		local before: any = nil
		local worst = { Step = 0, Turn = 0, Limb = 0, StepAt = 0, TurnAt = 0, LimbAt = 0 }
		local gone, double = 0, 0
		local driving = nil

		local function stepMate()
			if not isMate then return end
			table.insert(track, driven.CFrame - offset)
			local at = track[#track - LATE]
			if not at or root.Anchored then return end
			local last = track[#track - LATE - 1] or at
			root.CFrame = last
			root.AssemblyLinearVelocity = (at.Position - last.Position) * 60
			root.AssemblyAngularVelocity = Vector3.zero
		end
		local stepping = RunService.PreSimulation:Connect(stepMate)
		pressed = if start.Speed then (driven.CFrame.LookVector * Vector3.new(1, 0, 1)).Unit else nil
		local settle = if start.Speed then 14 else 40
		if start.Speed then driver:PivotTo(driver:GetPivot() - driven.CFrame.LookVector * 16 * settle / 60) end

		while frame < settle + 300 do
			RunService.PostSimulation:Wait()
			frame += 1
			-- What the physics would have done with its speed.
			if not driven.Anchored then
				driven.CFrame += driven.AssemblyLinearVelocity / 60
			end
			if frame == settle then
				if isMate then
					-- The mover's own client, whose copy nobody looks at here.
					local mover = WalkIn.Start(Players.LocalPlayer, driver, pod + offset, function() end)
					driving = mover
				end
				if not isMate then
					walk = WalkIn.Start(player, model, pod, function()
						taken = frame
					end)
					began = frame
				end
				pressed = nil
			end
			if isMate and frame == settle + LATE then
				walk = WalkIn.Start(player, model, pod, function()
					taken = frame
				end)
				began = frame
			end
			if start.Cancel and began and frame == began + start.Cancel and walk then
				WalkIn.Drop(walk)
				walk = nil
				if driving then WalkIn.Drop(driving) end
			end
			-- The server: it holds the body where it has it, once at the ramp, and every client hears that LATE.
			if not start.Cancel and serverHolds == math.huge and frame > settle + 30 then
				local seen = if isMate then driven.Position - offset else root.Position
				if PodCore.IsAtRamp(pod, seen, 0.4) or frame > settle + 120 then serverHolds = frame + LATE end
			end
			if frame == serverHolds then
				root.AssemblyLinearVelocity = Vector3.zero
				root.Anchored = true
			end
			local rider = if walk then walk.Rider else nil
			-- What is drawn after this frame's physics; the body is hidden as the copy is up (PodController, PreRender).
			local isCopy = rider ~= nil and rider.IsUp
			if rider and rider.IsUp then Riders.Step(rider, seat) end
			if rider then Riders.Hide(rider, rider.IsUp) end
			-- As the PlayerModule's TransparencyController does whenever something is added to the body.
			if isCopy then
				for _, part in model:GetChildren() do
					if part:IsA("BasePart") then part.LocalTransparencyModifier = 0 end
				end
			end
			Riders.KeepHidden()
			if isCopy and (model :: any).Head.LocalTransparencyModifier < 1 then
				double += 1
			end
			local shown = if isCopy then (rider :: any).Puppet else model
			if hiddenBodies.Is(shown) then
				gone += 1
			end
			local torso = shown.Torso.CFrame
			local limbs = {}
			for index, limb in LIMBS do
				local part = shown[limb]
				limbs[index] = torso:PointToObjectSpace(part.CFrame * Vector3.new(0, -part.Size.Y / 2, 0))
			end
			-- From the frame it asks: a run's own start is the harness's.
			if before and began then
				local step = (torso.Position - before.Torso.Position).Magnitude
				local a, b = torso.LookVector, before.Torso.LookVector
				local turn = math.deg(math.acos(math.clamp(a:Dot(b), -1, 1)))
				if step > worst.Step then
					worst.Step, worst.StepAt = step, frame - began
				end
				if turn > worst.Turn then
					worst.Turn, worst.TurnAt = turn, frame - began
				end
				for index, at in limbs do
					local moved = (at - before.Limbs[index]).Magnitude
					if moved > worst.Limb then
						worst.Limb, worst.LimbAt = moved, frame - began
					end
				end
			end
			before = { Torso = torso, Limbs = limbs }
		end

		checks += 1
		-- On its legs all the way, unless it could not.
		local hasSat = start.Cancel ~= nil or (taken ~= nil and (start.IsStuck or taken - began < 80))
		local isRight = hasSat
			and gone == 0
			and double == 0
			and worst.Step <= STEP
			and worst.Turn <= TURN
			and worst.Limb <= LIMB
		if not isRight then
			failed += 1
		end
		print(
			string.format(
				"%s %s, %s: step %.2f at %d, turn %.0f at %d, limb %.2f at %d, the clip has it at %s%s%s",
				if isRight then "ok    " else "FAILED",
				start.Name,
				if isMate then "a teammate's screen" else "their own",
				worst.Step,
				worst.StepAt,
				worst.Turn,
				worst.TurnAt,
				worst.Limb,
				worst.LimbAt,
				if taken and began then string.format("%.2f s", (taken - began) / 60) else "never",
				if gone > 0 then `, nobody drawn for {gone} frames` else "",
				if double > 0 then `, the body drawn beside its copy for {double} frames` else ""
			)
		)
		stepping:Disconnect()
		if walk then Riders.Destroy(walk.Rider) end
		if driving and driving.Rider.Puppet.Parent then Riders.Destroy(driving.Rider) end
		WalkIn.Hold(nil)
		own = nil
		BodyPose.OnCharacterRemoving(model)
		model:Destroy()
		if driver ~= model then driver:Destroy() end
	end

	task.spawn(function()
		for _, start in STARTS do
			play(start, false)
			play(start, true)
		end
		print(if failed == 0 then `podwalk: all {checks} right` else `podwalk: {failed} of {checks} FAILED`)
		print("PODWALK DONE")
	end)
end
