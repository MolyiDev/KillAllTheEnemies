-- The Shark Launcher's shots in every hand, in the match and the lobby's range (PlanWeapons.md, tier 4's Mythic): carried
-- as a cannon (its hold is the guns', so ViewmodelController and BodyPoseController hold it as one; its ram, shark and
-- charge are Client/Utils/sharkAction's), each shot drawn by Client/Utils/sharkFx on SharkCore's beats. The shooter's
-- own shark is drawn as they fire (WeaponController's SpellCasters.Shark), traced over this client's arena as the
-- server traces it; everyone else's from the server's word (Weapons.Sharked). What it hits is the server's
-- (WeaponService's Spells/Shark, RangeService). The view answers: a kick as it leaves, a whoosh as one flies past the
-- camera, a shake on every dive by how near it is (the giant's a big one and the lens punched), the pad's buzz.
-- Its sounds are Client/Utils/sharkSounds, on sharkFx's beats.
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
local sharkAction = require(script.Parent.Parent.Utils.sharkAction)
local sharkFx = require(script.Parent.Parent.Utils.sharkFx)
local sharkSounds = require(script.Parent.Parent.Utils.sharkSounds)
local wornEquipment = require(script.Parent.Parent.Utils.wornEquipment)
local CharacterCore = require(ReplicatedStorage.GlobalShared.Core.CharacterCore)
local SharkCore = require(ReplicatedStorage.GlobalShared.Core.SharkCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkWeapons = Network.Server.Weapons
local LocalPlayer = Players.LocalPlayer

local SharkController = {}

-- A frame's seconds on the place's clock: the lobby's as they are, the match's scaled by its time scale
-- (WeaponRunController sets it).
SharkController.GetDeltaTime = function(dt: number): number
	return dt
end

local Tune = table.freeze({
	-- The shooter's own view as the shark leaves: a jolt and a buzz (the gun's own kick is WeaponController's).
	LAUNCH_SHAKE = 0.7,
	LAUNCH_SECONDS = 0.16,
	LAUNCH_BUZZ = 0.4,
	-- A shark passing within WHOOSH_REACH studs of the camera (the giant's GIANT_WHOOSH times as far), once WHOOSH_CLEAR
	-- out of its launcher: a shake of WHOOSH_SHAKE and the lens punched WHOOSH_PUNCH degrees at its nearest, over
	-- WHOOSH_SECONDS; at most one every WHOOSH_EVERY.
	WHOOSH_REACH = 9,
	GIANT_WHOOSH = 2,
	WHOOSH_CLEAR = 8,
	WHOOSH_SHAKE = 0.9,
	WHOOSH_PUNCH = 3,
	WHOOSH_SECONDS = 0.25,
	WHOOSH_EVERY = 0.2,
	-- A dive shakes the view by how near it is: BITE_SHAKE at its middle (GIANT_SHAKE the giant's), falling off with the
	-- square of the distance to nothing BITE_REACH of its reaches out, BITE_CLOSE as much in first person, over
	-- BITE_SECONDS. The shooter's own buzzes; a giant within its reach punches the lens GIANT_PUNCH degrees.
	BITE_SHAKE = 3.2,
	GIANT_SHAKE = 5.5,
	BITE_REACH = 5,
	BITE_CLOSE = 0.55,
	BITE_SECONDS = 0.45,
	GIANT_SECONDS = 0.8,
	BITE_BUZZ = 0.6,
	GIANT_BUZZ = 1,
	BITE_BUZZ_SECONDS = 0.22,
	GIANT_PUNCH = 5,
	-- A shark built up past PUNCH_GROWTH punches the lens too; a point-blank one shakes BUILD_LOW as hard.
	PUNCH_GROWTH = 0.75,
	BUILD_LOW = 0.45,
	GIANT_PUNCH_SECONDS = 0.35,
	SHAKE_ROUGHNESS = 0.07,
	-- The lobby's dummies are named by their index: this many are looked at.
	RANGE_DUMMIES = 32,
})

-- The match's drawn bodies (and their ids), for the ones near a point.
local DrawnQuery = EnemyWorld:query(Components.CFrame, Components.InstanceId):with(Tags.Enemy):cached()

-- The sharks in flight and where each is (sharkFx's getAt, nil once it has dived), whether each has whooshed past the
-- camera, and when one last did.
local flying: { [sharkFx.TShark]: { GetAt: () -> Vector3?, HasWhooshed: boolean } } = {}
local whooshedAt = -math.huge
-- Whether this place draws the match's enemies (an arena) or the range's dummies, once its world is in.
local isMatch: boolean? = nil

-- The ids of the drawn bodies whose feet are within `radius` (flat) of `at`: the match's from its rows, the range's
-- dummies by index (they have no id of their own on their rows).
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

-- The muzzle the shooter sees their shark leave: first person's copy's while it is drawn, else the tool's.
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

-- The shark lying in the launcher as `gun`'s shot `count` leaves it, as it is drawn: first person's copy's piece while
-- that is drawn (the black twin's for the giant), else the held tool's (sharkAction picks the shown set).
local function lyingOf(tool: Tool?, gun: TData.TGun, count: number, isOwn: boolean): () -> BasePart?
	return function(): BasePart?
		local held = if tool then sharkAction.Shark(tool) else nil
		if isOwn and ViewmodelController.IsActive then
			-- First person's copy of the same piece (the shown set's name: blue or black).
			local name = if held then held.Name elseif SharkCore.IsGiant(count, gun) then "SharkBlack" else "Shark"
			return ViewmodelController.GetPiece(name)
		end
		return held
	end
end

-- A shot (WeaponController's SpellCasters, own or another's: `gun` is the record for the own, already shaped for
-- another's): the launcher's own pieces set going for every shot; the shooter's own shark drawn now, everyone else's
-- from the server's word (Weapons.Sharked).
local function fire(gun: TData.TGun, shooter: Model, target: Vector3, count: number, isOwn: boolean)
	local tool = shooter:FindFirstChildOfClass("Tool")
	local shaped = if isOwn then wornEquipment.Shape(gun, LocalPlayer) else gun
	if tool then sharkAction.Fire(tool, count, shaped) end
	if not isOwn then return end
	local root = shooter:FindFirstChild("HumanoidRootPart")
	if not root or not root:IsA("BasePart") then return end
	sharkFx.Fire({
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

local function launched(shark: sharkFx.TShark, at: Vector3, getAt: () -> Vector3?)
	sharkSounds.Launch(at, shark.IsGiant)
	flying[shark] = { GetAt = getAt, HasWhooshed = false }
	sharkSounds.Fly(shark, getAt, shark.IsGiant)
	if not shark.IsOwn then return end
	CameraController.Shake(Tune.LAUNCH_SHAKE, Tune.SHAKE_ROUGHNESS, Tune.LAUNCH_SECONDS)
	GamepadController.Rumble(Tune.LAUNCH_BUZZ, Tune.LAUNCH_SECONDS)
end

-- Its flight over (dived in, or dropped with its holder).
local function flightEnded(shark: sharkFx.TShark)
	if not flying[shark] then return end
	flying[shark] = nil
	sharkSounds.FlyEnd(shark)
end

local function dived(shark: sharkFx.TShark, at: Vector3, radius: number, power: number)
	flightEnded(shark)
	sharkSounds.Dive(at, shark.IsGiant, power)
	local distance = (Workspace.CurrentCamera.CFrame.Position - at).Magnitude
	local share = 1 - distance / (radius * Tune.BITE_REACH)
	-- A shark that has built up shakes harder (a point-blank one BUILD_LOW of it).
	local build = Tune.BUILD_LOW + (1 - Tune.BUILD_LOW) * shark.FinalGrowth
	if share > 0 then
		local shake = (if shark.IsGiant then Tune.GIANT_SHAKE else Tune.BITE_SHAKE) * share * share * build
		if ViewmodelController.IsActive then
			shake *= Tune.BITE_CLOSE
		end
		CameraController.Shake(
			shake,
			Tune.SHAKE_ROUGHNESS,
			if shark.IsGiant then Tune.GIANT_SECONDS else Tune.BITE_SECONDS
		)
		if distance <= radius * 2 and (shark.IsGiant or shark.FinalGrowth > Tune.PUNCH_GROWTH) then
			fovPunch.Punch(Tune.GIANT_PUNCH * build, Tune.GIANT_PUNCH_SECONDS)
		end
	end
	if shark.IsOwn then
		GamepadController.Rumble(
			(if shark.IsGiant then Tune.GIANT_BUZZ else Tune.BITE_BUZZ) * build,
			Tune.BITE_BUZZ_SECONDS
		)
	end
end

-- A shark passing near the camera in flight (not the shooter's own leaving it): a short shake and the lens pulled,
-- once a shark.
local function whoosh(now: number)
	if not next(flying) or now - whooshedAt < Tune.WHOOSH_EVERY then return end
	local eye = Workspace.CurrentCamera.CFrame.Position
	for shark, fly in flying do
		if fly.HasWhooshed then continue end
		local at = fly.GetAt()
		if not at then continue end
		local reach = Tune.WHOOSH_REACH * (if shark.IsGiant then Tune.GIANT_WHOOSH else 1)
		local distance = (at - eye).Magnitude
		if distance > reach then continue end
		-- The shooter's own, still leaving the launcher beside the camera, is the launch's kick.
		if shark.IsOwn and (at - shark.Start).Magnitude < Tune.WHOOSH_CLEAR then continue end
		fly.HasWhooshed = true
		whooshedAt = now
		local share = 1 - distance / reach
		CameraController.Shake(Tune.WHOOSH_SHAKE * share, Tune.SHAKE_ROUGHNESS, Tune.WHOOSH_SECONDS)
		fovPunch.Punch(Tune.WHOOSH_PUNCH * share, Tune.WHOOSH_SECONDS)
		return
	end
end

local function render(frameDt: number)
	local dt = SharkController.GetDeltaTime(frameDt)
	sharkFx.Step(if frameDt > 0 then dt / frameDt else 1)
	local now = os.clock()
	sharkSounds.Step(now)
	whoosh(now)
end

SharkController.OnCharacterRemoving = function(character: Model)
	sharkFx.Drop(character)
end

SharkController.OnStart = function()
	WeaponController.SpellCasters.Shark = fire
	sharkFx.Bodies = {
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
	sharkFx.OnLaunch = launched
	sharkFx.OnPass = function(shark, at, power)
		sharkSounds.Pass(at, shark.IsGiant, power)
	end
	sharkFx.OnDive = dived
	sharkFx.OnFinish = flightEnded
	-- The launcher's next shark up out of its water: a splash in the channel and its sound.
	sharkAction.OnRise = function(tool: Tool, at: Vector3)
		sharkFx.Rise(at, ViewmodelController.IsActive and tool.Parent == LocalPlayer.Character)
		sharkSounds.Reload(at)
	end

	ServerNetworkWeapons.Sharked.On(function(characterId: number, count: number, origin: Vector3, aim: Vector3)
		local entity = CharacterCore.GetCharacterByInstanceId(characterId)
		local model = if entity then World:get(entity, Components.Model) :: Model? else nil
		-- The shooter's own was drawn as they fired.
		if not model or model == LocalPlayer.Character then return end
		local tool = model:FindFirstChildOfClass("Tool")
		local held = if tool then GunsCore.FromToolName(tool.Name) else nil
		if not held or held.Spell ~= "Shark" then return end
		local shaped = wornEquipment.Shape(held, Players:GetPlayerFromCharacter(model))
		sharkFx.Fire({
			Holder = model,
			Tool = tool,
			Gun = shaped,
			IsOwn = false,
			Muzzle = function()
				return toolMuzzle(tool)
			end,
			NearScale = 1,
			Lying = lyingOf(tool, shaped, count, false),
			Origin = origin,
			Aim = aim,
			Count = count,
		})
	end)

	-- After the camera's and WeaponController's PreRender: the view, the aim and the held gun are this frame's.
	RunService.PreRender:Connect(frameLabel("SharkController", render))
end

return Ignis.Register(SharkController)
