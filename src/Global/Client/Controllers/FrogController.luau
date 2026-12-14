-- The Frog Launcher's shots in every hand, in the match and the lobby's range (PlanWeapons.md, tier 2's Mythic): carried
-- as a cannon (its "Frog" hold is the guns', so ViewmodelController and BodyPoseController hold it as one; its ram, toad
-- and charge are Client/Utils/frogAction's), each shot drawn by Client/Utils/frogFx on FrogCore's beats. Every toad
-- hops where the server planned (Weapons.Frogged); the shooter's own leaves as they fire and takes its plan when it
-- comes. What it hits is the server's (WeaponService's Spells/Frog, RangeService). The view answers: a kick as it
-- leaves, a shake on every landing by how near it is (the bullfrog's a big one and the lens punched), the pad's buzz.
-- Its sounds are Client/Utils/frogSounds, on frogFx's beats.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local CameraController = require(script.Parent.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local ViewmodelController = require(script.Parent.ViewmodelController)
local WeaponController = require(script.Parent.WeaponController)
local Bodies = require(script.Parent.AbilityController.Bodies)
local fovPunch = require(script.Parent.Parent.Utils.fovPunch)
local frogAction = require(script.Parent.Parent.Utils.frogAction)
local frogFx = require(script.Parent.Parent.Utils.frogFx)
local frogSounds = require(script.Parent.Parent.Utils.frogSounds)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons
local LocalPlayer = Players.LocalPlayer

local FrogController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
FrogController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The shooter's own view as the toad leaves: a jolt and a buzz (the gun's own kick is WeaponController's); the
	-- bullfrog's BULL_LAUNCH times.
	LAUNCH_SHAKE = 0.45,
	LAUNCH_SECONDS = 0.14,
	LAUNCH_BUZZ = 0.3,
	BULL_LAUNCH = 2,
	-- A landing shakes the view by how near it is: LAND_SHAKE at its middle (BULL_SHAKE the bullfrog's), falling off with
	-- the square of the distance to nothing LAND_REACH of its splashes out, LAND_CLOSE as much in first person, over
	-- LAND_SECONDS (BULL_SECONDS). The shooter's own buzzes; a bullfrog within BULL_PUNCH_REACH splashes punches the lens
	-- BULL_PUNCH degrees.
	LAND_SHAKE = 1.1,
	BULL_SHAKE = 4.2,
	LAND_REACH = 6,
	LAND_CLOSE = 0.6,
	LAND_SECONDS = 0.22,
	BULL_SECONDS = 0.6,
	LAND_BUZZ = 0.25,
	BULL_BUZZ = 0.9,
	BUZZ_SECONDS = 0.12,
	BULL_PUNCH = 4,
	BULL_PUNCH_REACH = 3,
	BULL_PUNCH_SECONDS = 0.3,
	SHAKE_ROUGHNESS = 0.07,
	-- The lobby's dummies are named by their index: this many are looked at.
	RANGE_DUMMIES = 32,
})

local DrawnQuery = EnemyWorld:query(Components.CFrame, Components.InstanceId):with(Tags.Enemy):cached()

local isMatch: boolean? = nil
-- The server's hops, kept as frogFx reads them (seconds), reused.
local hops: { { Id: number, At: Vector3, Beat: number } } = {}

-- The ids of the drawn bodies whose feet are within `radius` (flat) of `at`: the match's from its rows, the range's
-- dummies by index.
local function near(at: Vector3, radius: number, into: { number }): number
	local count = 0
	local radiusSq = radius * radius
	if isMatch == nil then
		if Workspace:FindFirstChild("Arena") then
			isMatch = true
		elseif Workspace:FindFirstChild("Lobby") then
			isMatch = false
		end
	end
	if isMatch then
		for _, cframe, id in DrawnQuery do
			local position = (cframe :: CFrame).Position
			local dx, dz = position.X - at.X, position.Z - at.Z
			if dx * dx + dz * dz > radiusSq then continue end
			count += 1
			into[count] = id :: number
		end
		return count
	end
	for id = 1, Tune.RANGE_DUMMIES do
		local cframe = Bodies.GetCFrame(id)
		if not cframe then continue end
		local dx, dz = cframe.Position.X - at.X, cframe.Position.Z - at.Z
		if dx * dx + dz * dz > radiusSq then continue end
		count += 1
		into[count] = id
	end
	return count
end

local function toolMuzzle(tool: Tool?): Attachment?
	local handle = if tool then tool:FindFirstChild("Handle") else nil
	local muzzle = if handle then handle:FindFirstChild("Muzzle") else nil
	return if muzzle and muzzle:IsA("Attachment") then muzzle else nil
end

local function ownMuzzle(tool: Tool?): () -> Attachment?
	return function()
		return ViewmodelController.GetMuzzle() or toolMuzzle(tool)
	end
end

-- How big first person's copy is against the held tool, by how far each one's muzzle is from its Handle.
local function nearScale(tool: Tool?): number
	local held = toolMuzzle(tool)
	local close = ViewmodelController.GetMuzzle()
	if not held or not close or held.Position.Magnitude < 1e-3 then return 1 end
	return math.clamp(close.Position.Magnitude / held.Position.Magnitude, 0.1, 1)
end

-- The toad sitting in the launcher as `gun`'s shot `count` leaves it, as it is drawn: first person's copy's piece while
-- that is drawn (the purple twin's for the bullfrog), else the held tool's.
local function lyingOf(tool: Tool?, gun: TData.TGun, count: number, isOwn: boolean): () -> BasePart?
	return function(): BasePart?
		local held = if tool then frogAction.Frog(tool) else nil
		if isOwn and ViewmodelController.IsActive then
			local name = if held then held.Name elseif FrogCore.IsBull(count, gun) then "FrogBull" else "Frog"
			return ViewmodelController.GetPiece(name)
		end
		return held
	end
end

-- A shot (WeaponController's SpellCasters, own or another's): the launcher's own pieces set going for every shot; the
-- shooter's own toad leaves now and takes the server's plan when it comes (Weapons.Frogged).
local function fire(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local tool = shooter:FindFirstChildOfClass("Tool")
	local shaped = if isOwn then wornEquipment.Shape(gun, LocalPlayer) else gun
	if tool then frogAction.Fire(tool, count, shaped) end
	if not isOwn then return end
	local root = shooter:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	frogFx.Fire({
		Holder = shooter,
		Tool = tool,
		Gun = shaped,
		IsOwn = true,
		Muzzle = ownMuzzle(tool),
		NearScale = if ViewmodelController.IsActive then nearScale(tool) else 1,
		Lying = lyingOf(tool, shaped, count, true),
		Origin = root.Position + Vector3.yAxis * GunsCore.Tune.EYE_HEIGHT,
		Aim = target,
		Count = count,
	})
end

local function shake(at: Vector3, radius: number, isBull: boolean)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (radius * Tune.LAND_REACH)
	if share <= 0 then return end
	local amount = (if isBull then Tune.BULL_SHAKE else Tune.LAND_SHAKE) * share * share
	if ViewmodelController.IsActive then
		amount *= Tune.LAND_CLOSE
	end
	CameraController.Shake(amount, Tune.SHAKE_ROUGHNESS, if isBull then Tune.BULL_SECONDS else Tune.LAND_SECONDS)
	if isBull and distance <= radius * Tune.BULL_PUNCH_REACH then
		fovPunch.Punch(Tune.BULL_PUNCH * share, Tune.BULL_PUNCH_SECONDS)
	end
end

local function launched(frog: frogFx.TFrog, at: Vector3)
	frogSounds.Launch(at, frog.IsBull)
	if not frog.IsOwn then return end
	local scale = if frog.IsBull then Tune.BULL_LAUNCH else 1
	CameraController.Shake(Tune.LAUNCH_SHAKE * scale, Tune.SHAKE_ROUGHNESS, Tune.LAUNCH_SECONDS)
	GamepadController.Rumble(math.min(Tune.LAUNCH_BUZZ * scale, 1), Tune.LAUNCH_SECONDS)
end

local function landed(frog: frogFx.TFrog, at: Vector3, radius: number, isOnBody: boolean)
	frogSounds.Land(at, frog.IsBull, isOnBody)
	shake(at, radius, frog.IsBull)
	if frog.IsOwn then
		GamepadController.Rumble(if frog.IsBull then Tune.BULL_BUZZ else Tune.LAND_BUZZ, Tune.BUZZ_SECONDS)
	end
end

local function render(frameDt: number)
	local dt = FrogController.GetDeltaTime(frameDt)
	frogFx.Step(if frameDt > 0 then dt / frameDt else 1)
end

FrogController.OnCharacterRemoving = function(character: Model)
	frogFx.Drop(character)
end

FrogController.OnStart = function()
	WeaponController.SpellCasters.Frog = fire
	frogFx.Bodies = {
		GetCFrame = function(id: number): CFrame?
			return Bodies.GetCFrame(id)
		end,
		Shape = function(id: number): (vector?, boolean)
			return Bodies.Shape(id)
		end,
		Drive = function(id: number, driver: (() -> CFrame?)?)
			Bodies.Drive(id, driver)
		end,
		Near = near,
	}
	frogFx.OnLaunch = launched
	frogFx.OnHop = function(frog, at)
		frogSounds.Hop(at, frog.IsBull)
	end
	frogFx.OnLand = landed
	frogFx.OnPlop = function(frog, at)
		frogSounds.Plop(at, frog.IsBull)
	end
	-- The launcher's next toad up out of its dish: a splash and its sound; and each croak.
	frogAction.OnRise = function(tool: Tool, at: Vector3)
		local isClose = ViewmodelController.IsActive and tool.Parent == LocalPlayer.Character
		-- In first person the held launcher is hidden: the splash is under first person's copy of the toad.
		local held = if isClose then frogAction.Frog(tool) else nil
		local shown = if held then ViewmodelController.GetPiece(held.Name) else nil
		frogFx.Rise(if shown then shown.Position else at, isClose)
		frogSounds.Reload(at)
	end
	frogAction.OnCroak = function(tool: Tool, at: Vector3, isBull: boolean)
		local isClose = ViewmodelController.IsActive and tool.Parent == LocalPlayer.Character
		-- Out of the mouth of the launcher drawn: the Muzzle is on the toad's nose, looking down the barrel.
		local mouth = if isClose then ViewmodelController.GetMuzzle() else toolMuzzle(tool)
		if mouth then frogFx.Croak(mouth.WorldPosition, mouth.WorldCFrame.LookVector, isClose, isBull) end
		frogSounds.Croak(at, isBull, isClose)
	end

	ServerNetworkWeapons.Frogged.On(
		function(
			characterId: number,
			count: number,
			start: Vector3,
			planned: { { Id: number, At: Vector3, Beat: number } },
			plopAt: Vector3,
			plopBeat: number
		)
			local entity = CharacterCore.GetCharacterByInstanceId(characterId)
			local model = if entity then World:get(entity, Components.Model) :: Model? else nil
			if not model then return end
			table.clear(hops)
			for index, hop in planned do
				hops[index] = { Id = hop.Id, At = hop.At, Beat = hop.Beat / 1000 }
			end
			-- The shooter's own left as they fired: it takes its plan.
			if model == LocalPlayer.Character then
				local own = frogFx.Waiting(model, count)
				if own then frogFx.Plan(own, start, hops, plopAt, plopBeat / 1000) end
				return
			end
			local tool = model:FindFirstChildOfClass("Tool")
			local held = if tool then GunsCore.FromToolName(tool.Name) else nil
			if not held or held.Spell ~= "Frog" then return end
			local shaped = wornEquipment.Shape(held, Players:GetPlayerFromCharacter(model))
			local frog = frogFx.Fire({
				Holder = model,
				Tool = tool,
				Gun = shaped,
				IsOwn = false,
				Muzzle = function()
					return toolMuzzle(tool)
				end,
				NearScale = 1,
				Lying = lyingOf(tool, shaped, count, false),
				Origin = start,
				Aim = if hops[1] then hops[1].At else plopAt,
				Count = count,
			})
			frogFx.Plan(frog, start, hops, plopAt, plopBeat / 1000)
		end
	)

	-- After the camera's and WeaponController's PreRender: the view, the aim and the held gun are this frame's.
	RunService.PreRender:Connect(frameLabel("FrogController", render))
end

return Ignis.Register(FrogController)
