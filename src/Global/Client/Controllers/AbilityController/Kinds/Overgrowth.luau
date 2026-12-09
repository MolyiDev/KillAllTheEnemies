-- Overgrowth as every client sees it: its Mandrake throws their arms up, the floor rumbles where they aimed and the
-- giant pod erupts there, roaring and slamming its head down (Utils/podFx, from its PodSprouted at level 5); every pod
-- of theirs is mended and bursts up overgrown (fiery, bigger, gold thorns) while it lasts, new ones too, and back as it
-- ends.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local podFx = require(script.Parent.Parent.Parent.Parent.Utils.podFx)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: the chest thrown back and the head up, given back later.
	CALL_CHEST = 0.28,
	CALL_NOD = 0.3,
	STANCE_SECONDS = 0.6,
	KICK = 2.6,
})

local Overgrowth = {}

local backsAt: { [Model]: number } = {}
local mine: { number } = {}

local function call(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.CALL_CHEST, 0, Tune.CALL_NOD)
	BodyPoseController.Kick(model, Tune.KICK)
	backsAt[model] = os.clock() + Tune.STANCE_SECONDS
end

function Overgrowth.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("OvergrowthCall", root)
	call(Local.Character)
	GamepadController.Rumble(0.6, 0.3)
end

function Overgrowth.Step(_: number, _: number)
	local now = os.clock()
	for model, at in backsAt do
		if now < at then continue end
		backsAt[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
end

ServerNetworkAbilities.OvergrowthStarted.On(function(casterId: number, seconds: number, podIds: { number })
	if casterId ~= Local.Id then call(Cues.ModelOf(casterId)) end
	EquipmentWearController.SpittersCue(Cues.ModelOf(casterId), "Overgrow", seconds)
	for _, id in podIds do
		podFx.Mend(id)
	end
	for _, id in podFx.Of(casterId, mine) do
		podFx.Overgrow(id, seconds)
	end
	podFx.OvergrowOwner(casterId, seconds)
end)

ServerNetworkAbilities.OvergrowthEnded.On(function(casterId: number)
	EquipmentWearController.SpittersCue(Cues.ModelOf(casterId), "Wilt")
	for _, id in podFx.Of(casterId, mine) do
		podFx.Overgrow(id, 0)
	end
	podFx.OvergrowOwner(casterId, 0)
end)

return Overgrowth :: Types.TKind
