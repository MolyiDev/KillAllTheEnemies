-- The Decoy as every client sees it (Utils/decoyFx): thrown from its thrower's hand, squeaking under blows, bursting.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local decoyFx = require(script.Parent.Parent.Parent.Parent.Utils.decoyFx)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- What a throw does to the caster's view and arms: the camera's kick (studs a second, on the weapon's spring) and
	-- the arms' jolt (in shots).
	RECOIL = 9,
	POSE_KICK = 1.6,
	-- A doll bursting shakes every view within POP_REACH of it, hardest at POP_NEAR or closer.
	POP_SHAKE = 2.6,
	POP_SHAKE_SECONDS = 0.35,
	POP_NEAR = 14,
	POP_REACH = 90,
})

local Decoy = {}

function Decoy.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	CameraController.AddRecoil(Tune.RECOIL, 0)
	BodyPoseController.Kick(Local.Character, Tune.POSE_KICK)
	Cues.PlayOnPart("DecoyThrow", root)
end

function Decoy.Step(_: number, dt: number)
	decoyFx.Step(dt)
end

ServerNetworkAbilities.DecoyThrown.On(
	function(decoyId: number, throwerId: number, feet: Vector3, flightSeconds: number, lifeSeconds: number)
		local model = Cues.ModelOf(throwerId)
		local arm = if model then model:FindFirstChild("Right Arm") else nil
		local hand = if arm and arm:IsA("BasePart") then arm else nil
		local from = if hand
			then hand.Position
			elseif model then model:GetPivot().Position
			else feet + Vector3.new(0, 3, 0)
		decoyFx.Throw(decoyId, model, from, feet, flightSeconds, lifeSeconds)
		if throwerId == Local.Id then return end
		if hand then
			Cues.PlayOnPart("DecoyThrow", hand)
		else
			Cues.Play("DecoyThrow", from)
		end
	end
)

ServerNetworkAbilities.DecoyHit.On(function(decoyId: number)
	decoyFx.Squeak(decoyId)
end)

ServerNetworkAbilities.DecoyPopped.On(function(decoyId: number)
	local blastAt = decoyFx.Pop(decoyId)
	if blastAt then Cues.ShakeBy(blastAt, Tune.POP_SHAKE, Tune.POP_SHAKE_SECONDS, Tune.POP_NEAR, Tune.POP_REACH) end
end)

return Decoy :: Types.TKind
