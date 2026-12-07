-- Shatter as every client sees it (Utils/statueFx): its Gargoyle clenching and throwing their arms open, every statue
-- of theirs gathering and throwing itself open, and the stone shards flying into the bodies round each. With no
-- statue standing, the Gargoyle throws a few shards out of their own chest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local gargoyleFx = require(script.Parent.Parent.Parent.Parent.Utils.gargoyleFx)
local statueFx = require(script.Parent.Parent.Parent.Parent.Utils.statueFx)
local GargoyleCore = require(ReplicatedStorage.GlobalShared.Core.GargoyleCore)
local Cues = require(script.Parent.Parent.Cues)
local Local = require(script.Parent.Parent.Local)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local Tune = table.freeze({
	-- The call: hunched over its gathering, then thrown open on the Fire beat, given back STANCE_SECONDS after it.
	GATHER_CHEST = -0.18,
	GATHER_DROP = 0.35,
	OPEN_CHEST = 0.3,
	OPEN_NOD = 0.25,
	KICK = 3,
	STANCE_SECONDS = 0.45,
	-- A Gargoyle's own shards (no statue standing): their chest's burst.
	SELF_BURST = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(8, 12),
		Pixels = NumberRange.new(6, 9),
		Dust = NumberRange.new(2, 3),
	},
	BUZZ = 0.5,
	BUZZ_SECONDS = 0.18,
})

local Shatter = {}

-- Each caster's stance and when it changes (os.clock): thrown open at the first, given back at the second.
local stances: { [Model]: { OpenAt: number, BackAt: number } } = {}

local function gather(model: Model?)
	if not model then return end
	BodyPoseController.Stance(model, Tune.GATHER_CHEST, Tune.GATHER_DROP, 0)
	EquipmentWearController.WingsCue(model, "Shatter", GargoyleCore.Shatter.FIRE)
	local now = os.clock()
	stances[model] =
		{ OpenAt = now + GargoyleCore.Shatter.FIRE, BackAt = now + GargoyleCore.Shatter.FIRE + Tune.STANCE_SECONDS }
end

function Shatter.CastAhead(_: TData.TAbility, root: BasePart, _: Vector3)
	Cues.PlayOnPart("ShatterCall", root)
	gather(Local.Character)
end

function Shatter.Step(_: number, dt: number)
	local now = os.clock()
	for model, stance in stances do
		if stance.OpenAt > 0 and now >= stance.OpenAt then
			stance.OpenAt = 0
			BodyPoseController.Stance(model, Tune.OPEN_CHEST, 0, Tune.OPEN_NOD)
			BodyPoseController.Kick(model, Tune.KICK)
			if model == Local.Character then GamepadController.Rumble(Tune.BUZZ, Tune.BUZZ_SECONDS) end
		end
		if now < stance.BackAt then continue end
		stances[model] = nil
		BodyPoseController.Stance(model, 0, 0, 0)
	end
	statueFx.Step(dt)
end

ServerNetworkAbilities.StatuesShatter.On(function(casterId: number, ids: { number })
	statueFx.Shatter(ids)
	if casterId ~= Local.Id then
		local caster = Cues.ModelOf(casterId)
		gather(caster)
		local root = if caster then caster:FindFirstChild("HumanoidRootPart") else nil
		if root and root:IsA("BasePart") then Cues.PlayOnPart("ShatterCall", root) end
	end
	if #ids > 0 then return end
	-- None standing: the Gargoyle's own chest throws them, on the same beat.
	gargoyleFx.After(GargoyleCore.Shatter.FIRE, function()
		local chest = statueFx.CharacterChest and statueFx.CharacterChest(casterId)
		if not chest then return end
		gargoyleFx.Burst("Burst", Tune.SELF_BURST, chest, Vector3.yAxis, 0.5)
		gargoyleFx.Flash(chest, 0.6)
	end)
end)

ServerNetworkAbilities.ShardsThrown.On(function(id: number, ownerId: number, ids: { number }, spots: { Vector3 })
	statueFx.Shards(id, ownerId, ids, spots)
end)

return Shatter :: Types.TKind
