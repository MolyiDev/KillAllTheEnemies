-- The Foam Cannon as every client sees it (Utils/foamFx): the spray, the blocks a foamed body wears while it is held,
-- and their crumbling off it or shattering with it. The caster's own spray is drawn ahead of the server's word.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local EnemiesController = require(script.Parent.Parent.Parent.EnemiesController)
local foamFx = require(script.Parent.Parent.Parent.Parent.Utils.foamFx)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorldRef = require(ReplicatedStorage.GlobalShared.ECS.References.EnemyWorldRef)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- A foamed body's tint (its own Highlight: EnemiesController.SetStiff).
	COLOR = Color3.fromRGB(247, 236, 206),
	-- What a spray does to the caster's view and arms: the camera's kick (studs a second, on the weapon's spring) and
	-- shake, and the arms' jolt (in shots).
	RECOIL = 16,
	POSE_KICK = 2.2,
	SHAKE = 1.4,
	SHAKE_SECONDS = 0.4,
})

local FoamCannon = {}

-- Foamed bodies this client was shown: the GameClock each is let go.
local foamedUntil: { [number]: number } = {}

function FoamCannon.CastAhead(_: TData.TAbility, root: BasePart, aim: Vector3)
	local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
	if flat.Magnitude > 0.5 then foamFx.Spray(root, flat.Unit) end
	CameraController.AddRecoil(Tune.RECOIL, 0)
	CameraController.Shake(Tune.SHAKE, Cues.SHAKE_ROUGHNESS, Tune.SHAKE_SECONDS)
	BodyPoseController.Kick(Local.Character, Tune.POSE_KICK)
	Cues.PlayOnPart("FoamSpray", root)
end

-- The foamed bodies: each one's blocks follow it while it is in view, and fall off it when the foam lets go. A volley
-- lets go on one frame and is heard once, where its first body was.
function FoamCannon.Step(now: number, _: number)
	local heardAt: Vector3? = nil
	for instanceId, untilAt in foamedUntil do
		local ground = EnemiesController.GetCFrame(instanceId)
		if now < untilAt then
			if ground then foamFx.Follow(instanceId, ground) end
			continue
		end

		foamedUntil[instanceId] = nil
		EnemiesController.SetStiff(instanceId, nil)
		foamFx.Crumble(instanceId)
		if ground then heardAt = heardAt or ground.Position end
	end

	if heardAt then Cues.Play("FoamCrumble", heardAt) end
	foamFx.Step()
end

ServerNetworkAbilities.FoamSprayed.On(function(casterId: number, aim: Vector3)
	local model = Cues.ModelOf(casterId)
	local root = if model then model:FindFirstChild("HumanoidRootPart") else nil
	if not root or not root:IsA("BasePart") then return end
	local flat = Vector3.new(aim.X - root.Position.X, 0, aim.Z - root.Position.Z)
	if flat.Magnitude < 0.5 then return end
	foamFx.Spray(root, flat.Unit)
	Cues.PlayOnPart("FoamSpray", root)
end)

-- Only the bodies this client holds a row for; the rest it was never shown. A boss is only slowed, never held
-- (Bosses.Move's Pace), so it wears the foam without going stiff.
ServerNetworkAbilities.Foamed.On(function(instanceIds: { number }, seconds: number)
	local untilAt = TimeCore.GameClock + seconds
	local heardAt: Vector3? = nil
	for _, instanceId in instanceIds do
		local entity = EnemyWorldRef:Search(instanceId)
		local enemyData = if entity then EnemyWorld:get(entity, Components.Data) else nil
		if not enemyData then continue end
		foamedUntil[instanceId] = untilAt
		if not enemyData.Boss then EnemiesController.SetStiff(instanceId, Tune.COLOR) end
		local ground = EnemiesController.GetCFrame(instanceId)
		if not ground then continue end
		foamFx.Encase(instanceId, ground, EnemiesCore.AimShape(enemyData))
		heardAt = heardAt or ground.Position
	end

	if heardAt then Cues.Play("FoamSet", heardAt) end
end)

-- A body that dies in its foam throws its blocks (its own burst is EnemiesController's, which breaks it apart).
EnemiesController.OnEnemyKilled:Connect(function(instanceId: number, _, _, _, at: Vector3)
	if not foamedUntil[instanceId] then return end
	foamedUntil[instanceId] = nil
	foamFx.Shatter(instanceId)
	Cues.Play("FoamShatter", at)
end)

return FoamCannon :: Types.TKind
