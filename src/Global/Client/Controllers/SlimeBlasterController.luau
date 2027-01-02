-- The Slime Blaster in every hand, in the match and the lobby's range (PlanWeapons.md, tier 1's Mythic): held as a pistol
-- (so ViewmodelController and BodyPoseController hold it as one), the slime in it Client/Utils/slimeBlasterAction's, its
-- blobs and pops Client/Utils/slimeBlasterFx's, on the server's words (NetworkClasses' SlimeBlaster). The shooter's own blob
-- leaves as they fire and takes the server's word when it comes. The next shot goes for the body being fed (AimAt). The
-- view answers each blob a little and each pop by how near it is. What it hits is the server's (WeaponService's
-- Spells/Blob, Lobby's rangeBlaster).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkClasses = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkClasses)
local CameraController = require(script.Parent.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Bodies = require(script.Parent.AbilityController.Bodies)
local fovPunch = require(script.Parent.Parent.Utils.fovPunch)
local slimeBlasterAction = require(script.Parent.Parent.Utils.slimeBlasterAction)
local slimeBlasterFx = require(script.Parent.Parent.Utils.slimeBlasterFx)
local slimeBlasterSounds = require(script.Parent.Parent.Utils.slimeBlasterSounds)
local slimeFx = require(script.Parent.Parent.Utils.slimeFx)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local SlimeBlasterCore = require(ReplicatedStorage.GlobalShared.Core.SlimeBlasterCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkBlaster = NetworkClasses.Server.SlimeBlaster
local LocalPlayer = Players.LocalPlayer
local BlasterTune = SlimeBlasterCore.Tune
local UP = Vector3.yAxis

local SlimeBlasterController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
SlimeBlasterController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- Another's shot is told of about this long after its press.
	LATE = 0.05,
	-- A blob slapping on, felt by its shooter alone.
	STICK_SHAKE = 0.16,
	STICK_BUZZ = 0.14,
	STICK_SECONDS = 0.1,
	-- A pop shakes the view by how near it is: POP_SHAKE at its middle, falling off with the square of the distance to
	-- nothing POP_REACH of its radii out, the ones after the first of a chain CHAIN of that (they come many a second and
	-- must not add up to a blur), a boss's BOSS_SHAKE; another's OTHERS of it, and CLOSE of it in first person.
	POP_SHAKE = 1.5,
	CHAIN = 0.55,
	BOSS_SHAKE = 3.6,
	LITTLE = 0.3,
	POP_REACH = 10,
	POP_SECONDS = 0.2,
	BOSS_SECONDS = 0.45,
	OTHERS = 0.4,
	CLOSE = 0.6,
	ROUGHNESS = 0.07,
	POP_BUZZ = 0.45,
	BOSS_BUZZ = 0.9,
	BUZZ_SECONDS = 0.1,
	POP_PUNCH = 1.6,
	CHAIN_PUNCH = 0.6,
	BOSS_PUNCH = 4,
	PUNCH_SECONDS = 0.18,
	-- A wall this near a body's chest is what it leans on, not one in the way.
	SIGHT_SLACK = 1.5,
})

local function toolMuzzle(tool: Tool?): Attachment?
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

local function modelOf(characterId: number): Model?
	local entity = CharacterCore.GetCharacterByInstanceId(characterId)
	return if entity then World:get(entity, Components.Model) :: Model? else nil
end

local function ownId(): number
	local entity = getCharacterEntityFromPlayer(LocalPlayer)
	return if entity then World:get(entity, Components.InstanceId) or 0 else 0
end

local function chestOf(id: number): Vector3?
	local frame = Bodies.GetCFrame(id)
	if not frame then return nil end
	local shape = Bodies.Shape(id)
	return frame.Position + UP * (if shape then shape.x else 2.5)
end

local targets: { SlimeBlasterCore.TTarget } = {}
local targetIds: { number } = {}

-- The body the next shot is for (SlimeBlasterCore.Pick): its chest, or nil for the aim itself.
local function aimAt(_: TData.TGun, head: Vector3, aim: Vector3, aimed: unknown): Vector3?
	-- A boss is hit where it is aimed at, wherever its feet are.
	if aimed and EnemyWorld:contains(aimed :: any) then
		local data = EnemyWorld:get(aimed :: any, Components.Data)
		if data and data.Boss then return nil end
	end

	table.clear(targets)
	table.clear(targetIds)
	for _, id in Bodies.IdsNear(aim, BlasterTune.FULL_REACH + 2) do
		local frame = Bodies.GetCFrame(id)
		local shape, isBoss = Bodies.Shape(id)
		if not frame or not shape or math.abs(frame.Position.Y - aim.Y) > BlasterTune.AIM_HEIGHT then continue end
		table.insert(
			targets,
			{ At = frame.Position, Radius = shape.z, IsBoss = isBoss, Load = slimeBlasterFx.LoadOf(id) }
		)
		table.insert(targetIds, id)
	end
	local index = SlimeBlasterCore.Pick(targets, aim)
	local chest = if index then chestOf(targetIds[index]) else nil
	if not chest then return nil end
	local way = chest - head
	local wall, distance = sightCast(head, way, WeaponController.SightParams)
	return if wall and distance < way.Magnitude - Tune.SIGHT_SLACK then nil else chest
end

-- The body drawn nearest where a shot was sent, as the server will find it: 0 for none.
local function bodyAt(aim: Vector3): number
	local best, bestWay = 0, BlasterTune.AIM_REACH
	for _, id in Bodies.IdsNear(aim, BlasterTune.AIM_REACH + 4) do
		local frame = Bodies.GetCFrame(id)
		local shape = Bodies.Shape(id)
		if not frame or not shape then continue end
		local way = ((frame.Position - aim) * Vector3.new(1, 0, 1)).Magnitude - shape.z
		if way < bestWay then
			best, bestWay = id, way
		end
	end
	return best
end

local function spit(
	shooter: Model,
	shooterId: number,
	count: number,
	body: number,
	at: Vector3,
	seconds: number,
	isOwn: boolean
)
	local tool = shooter:FindFirstChildOfClass("Tool")
	if tool then slimeBlasterAction.Fire(tool, count) end
	slimeBlasterFx.Spit({
		Shooter = shooterId,
		Count = count,
		IsOwn = isOwn,
		IsNear = isOwn and ViewmodelController.IsActive,
		Mouth = function(): Vector3?
			local muzzle = (if isOwn then ViewmodelController.GetMuzzle() else nil) or toolMuzzle(tool)
			return if muzzle then muzzle.WorldPosition else nil
		end,
		Body = body,
		Spot = at,
		Seconds = seconds,
		Late = if isOwn then 0 else Tune.LATE,
	})
end

-- The local player's shot (WeaponController's SpellCasters), drawn as it is fired; another's is drawn as the server tells
-- whom it is for.
local function fire(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	if not isOwn then return end
	local root = shooter:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	local body = bodyAt(target)
	local at = (if body > 0 and not select(2, Bodies.Shape(body)) then chestOf(body) else nil) or target
	local seconds = SlimeBlasterCore.LandsIn(gun, (at - root.Position - UP * 1.5).Magnitude)
	spit(shooter, ownId(), count, body, at, seconds, true)
end

local function shake(at: Vector3, radius: number, most: number, seconds: number): number
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (radius * Tune.POP_REACH)
	if share <= 0 then return 0 end
	local amount = most * share * share
	if ViewmodelController.IsActive then
		amount *= Tune.CLOSE
	end
	CameraController.Shake(amount, Tune.ROUGHNESS, seconds)
	return share
end

local function stuck(at: Vector3, load: number, isHop: boolean, isOwn: boolean)
	slimeBlasterSounds.Stick(at, load, isHop)
	if isHop or not isOwn then return end
	CameraController.Shake(Tune.STICK_SHAKE * load, Tune.ROUGHNESS, Tune.STICK_SECONDS)
	GamepadController.Rumble(Tune.STICK_BUZZ * load, Tune.STICK_SECONDS)
end

local function popped(at: Vector3, radius: number, count: number, isBoss: boolean, isLittle: boolean, isOwn: boolean)
	slimeBlasterSounds.Pop(at, count, isBoss, isLittle)
	if isLittle then
		shake(at, Tune.POP_REACH, Tune.POP_SHAKE * Tune.LITTLE, Tune.POP_SECONDS)
		return
	end
	local isFirst = count == 1
	local most = if isBoss then Tune.BOSS_SHAKE elseif isFirst then Tune.POP_SHAKE else Tune.POP_SHAKE * Tune.CHAIN
	local near = shake(
		at,
		radius,
		most * (if isOwn then 1 else Tune.OTHERS),
		if isBoss then Tune.BOSS_SECONDS else Tune.POP_SECONDS
	)
	if not isOwn or near <= 0 then return end
	local punch = if isBoss then Tune.BOSS_PUNCH elseif isFirst then Tune.POP_PUNCH else Tune.CHAIN_PUNCH
	fovPunch.Punch(punch, Tune.PUNCH_SECONDS)
	local buzz = if isBoss then Tune.BOSS_BUZZ elseif isFirst then Tune.POP_BUZZ else Tune.POP_BUZZ * Tune.CHAIN
	GamepadController.Rumble(buzz, Tune.BUZZ_SECONDS)
end

local function isClose(tool: Tool): boolean
	return ViewmodelController.IsActive and tool.Parent == LocalPlayer.Character
end

local function render(frameDt: number)
	local dt = SlimeBlasterController.GetDeltaTime(frameDt)
	slimeFx.Begin(dt)
	slimeBlasterAction.Step(os.clock(), frameDt)
	slimeBlasterFx.Step(dt)
	slimeFx.End()
end

SlimeBlasterController.OnStart = function()
	WeaponController.SpellCasters.Blob = fire
	WeaponController.SpellAims.Blob = aimAt
	slimeFx.Join()
	slimeBlasterFx.Bodies = {
		GetCFrame = function(id: number): CFrame?
			return Bodies.GetCFrame(id)
		end,
		Shape = function(id: number): (vector?, boolean)
			return Bodies.Shape(id)
		end,
		Fly = function(id: number, driver: (() -> (CFrame?, CFrame?))?)
			Bodies.Fly(id, driver)
		end,
		IdsNear = function(at: Vector3, radius: number): { number }
			return Bodies.IdsNear(at, radius)
		end,
	}
	slimeBlasterFx.OnSpit = function(at: Vector3, isOwn: boolean)
		slimeBlasterSounds.Spit(at, isOwn)
	end
	slimeBlasterFx.OnStick = stuck
	slimeBlasterFx.OnFull = function(at: Vector3, isBoss: boolean)
		slimeBlasterSounds.Full(at, isBoss)
	end
	slimeBlasterFx.OnPop = popped
	slimeBlasterFx.OnSplat = slimeBlasterSounds.Splat
	slimeBlasterFx.OnChain = function(shooterId: number)
		local model = modelOf(shooterId)
		local tool = if model then model:FindFirstChildOfClass("Tool") else nil
		if tool then slimeBlasterAction.Delight(tool) end
	end
	slimeBlasterAction.OnPeek = function(tool: Tool, at: Vector3)
		slimeBlasterSounds.Peek(at, isClose(tool))
	end
	slimeBlasterAction.OnJoy = function(tool: Tool, at: Vector3)
		slimeBlasterSounds.Joy(at, isClose(tool))
	end
	Bodies.Killed:Connect(slimeBlasterFx.Killed)

	ServerNetworkBlaster.Spat.On(
		function(shooterId: number, count: number, body: number, at: Vector3, thousandths: number)
			local model = modelOf(shooterId)
			if not model then return end
			if model == LocalPlayer.Character then
				slimeBlasterFx.Confirm(shooterId, count, body, at)
				return
			end
			spit(model, shooterId, count, body, at, thousandths / 1000, false)
		end
	)
	ServerNetworkBlaster.Stuck.On(slimeBlasterFx.Stick)
	ServerNetworkBlaster.Popped.On(
		function(
			shooterId: number,
			body: number,
			feet: Vector3,
			radius: number,
			load: number,
			link: number,
			fed: { { Body: number, Load: number, After: number } }
		)
			for _, each in fed do
				each.After /= 1000
			end
			local model = modelOf(shooterId)
			slimeBlasterFx.Pop(
				shooterId,
				body,
				feet,
				radius,
				load,
				link,
				fed,
				model ~= nil and model == LocalPlayer.Character
			)
		end
	)
	ServerNetworkBlaster.Dried.On(slimeBlasterFx.Dry)

	-- After the camera's and WeaponController's PreRender: the view, the aim and the held gun are this frame's.
	RunService.PreRender:Connect(frameLabel("SlimeBlasterController", render))
end

return Ignis.Register(SlimeBlasterController)
