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
	-- A throw the server tells of within this long of the local player's own press is that press's, heard already.
	AHEAD_HEARD = 1.5,
})

local Decoy = {}

-- os.clock the local player's own press threw one (CastAhead): its throw was heard then.
local aheadAt = -math.huge

function Decoy.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	aheadAt = os.clock()
	CameraController.AddRecoil(Tune.RECOIL, 0)
	BodyPoseController.Kick(Local.Character, Tune.POSE_KICK)
	-- Thrown from where a story draws it (the pod's door) by a body it hides, which mutes what plays on it.
	if Local.ThrowFrom then
		Cues.PlayFlat("DecoyThrow")
	else
		Cues.PlayOnPart("DecoyThrow", root)
	end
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
		local isMine = throwerId == Local.Id
		local throwFrom = if isMine and Local.ThrowFrom then Local.ThrowFrom() else nil
		decoyFx.Throw(
			decoyId,
			throwFrom or from,
			feet,
			flightSeconds,
			lifeSeconds,
			if isMine then Local.Dances else nil
		)
		-- Heard already on the local player's own press; a throw cast for them (a story's) is heard now.
		if isMine and os.clock() - aheadAt < Tune.AHEAD_HEARD then return end
		if throwFrom then
			Cues.Play("DecoyThrow", throwFrom)
		elseif hand then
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
