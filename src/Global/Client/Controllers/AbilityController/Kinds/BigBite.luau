-- Big Bite as every client sees it (Utils/biteFx, stepped by the Spitter Pod kind): its Mandrake slamming a hand
-- down, the floor cracking round the knot, roots hooking and dragging the crowd in and the giant jaws coming up and
-- snapping on it. The press goes where the ring catches the most, the body under the crosshair kept in it (AreaAimCore).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local biteFx = require(script.Parent.Parent.Parent.Parent.Utils.biteFx)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local BogCore = require(ReplicatedStorage.GlobalShared.Core.BogCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: the chest thrown down and the head with it, a hand slammed at the floor, given back later.
	CALL_CHEST = -0.32,
	CALL_NOD = -0.26,
	STANCE_SECONDS = 0.55,
	KICK = 3,
	-- The caster's pad on the snap.
	SNAP_BUZZ = 0.8,
	SNAP_BUZZ_SECONDS = 0.25,
})

local BigBite = {}

local backsAt: { [Model]: number } = {}
local buzzAt = math.huge

local function call(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

-- Where the ring catches the most near the crosshair (its reach the ability's), or the crosshair's point.
function BigBite.AimAt(ability: TData.TAbility, aim: Vector3): Vector3
	return WeaponController.AreaAim(ability.Radius, ability.Range, false) or aim
end

function BigBite.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("BiteCall", root)
	call(Local.Character)
end

function BigBite.Step(_: number, _: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	if now >= buzzAt then
		buzzAt = math.huge
		GamepadController.Rumble(Tune.SNAP_BUZZ, Tune.SNAP_BUZZ_SECONDS)
	end
end

ServerNetworkAbilities.BiteCast.On(
	function(
		casterId: number,
		center: Vector3,
		radius: number,
		poolSeconds: number,
		ids: { number },
		bossIds: { number }
	)
		local caster = Cues.ModelOf(casterId)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		local casterAt = if root and root:IsA("BasePart") then root.Position else nil
		biteFx.Cast(casterId, center, radius, poolSeconds, ids, bossIds, casterAt)
		-- Its shoulders' pods play the giant jaws' beats (BogCore.Bite), timed from here as the mouth is.
		EquipmentWearController.SpittersCue(caster, "Bite")
		if casterId == Local.Id then
			buzzAt = os.clock() + BogCore.Bite.SNAP
			return
		end
		call(caster)
	end
)

return BigBite :: Types.TKind
