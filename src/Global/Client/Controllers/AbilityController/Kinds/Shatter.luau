-- Shatter as every client sees it (Utils/statueFx): its Gargoyle, stone too, clenching as grit is drawn into their
-- chest and throwing their arms open as it bursts, shards and all, then every statue of theirs (on its plinth or in
-- the air) gathering and throwing itself open after them, and the stone shards flying into the bodies round each.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local BodyPoseController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.BodyPoseController)
local EquipmentWearController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EquipmentWearController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local fovPunch = require(script.Parent.Parent.Parent.Parent.Utils.fovPunch)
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
	-- The Gargoyle's own shatter: grit drawn into their chest in GATHER_WAVES waves through the gathering, then their
	-- chest's burst, its light and a shock on the floor round them reaching SELF_SHOCK; the caster's view punched out by
	-- PUNCH degrees over PUNCH_SECONDS and shaken (SHAKE, SHAKE_SECONDS, full within SHAKE_NEAR, none past
	-- SHAKE_REACH).
	GATHER = { Inward = NumberRange.new(9, 12), Grit = NumberRange.new(3, 5), Glow = NumberRange.new(1, 1) },
	GATHER_WAVES = 3,
	SELF_BURST = {
		Core = NumberRange.new(1, 1),
		Chips = NumberRange.new(12, 16),
		Pixels = NumberRange.new(9, 12),
		Shade = NumberRange.new(2, 4),
		Dust = NumberRange.new(2, 3),
	},
	SELF_SHOCK = 6,
	PUNCH = 4,
	PUNCH_SECONDS = 0.35,
	SHAKE = 1.5,
	SHAKE_SECONDS = 0.3,
	SHAKE_NEAR = 8,
	SHAKE_REACH = 50,
	BUZZ = 0.5,
	BUZZ_SECONDS = 0.18,
})

local Shatter = {}

-- Each caster's stance and when it changes (os.clock): thrown open at the first, given back at the second.
local stances: { [Model]: { OpenAt: number, BackAt: number } } = {}

-- Where Gargoyle `casterId`'s chest is now, nil when they are not drawn.
local function chestOf(casterId: number): Vector3?
	local characterChest = statueFx.CharacterChest
	return if characterChest then characterChest(casterId) else nil
end

-- The grit drawn into Gargoyle `casterId`'s chest as they gather, in waves that follow them.
local function drawIn(casterId: number)
	local fire = GargoyleCore.Shatter.FIRE
	for wave = 0, Tune.GATHER_WAVES - 1 do
		gargoyleFx.After(wave / Tune.GATHER_WAVES * fire, function()
			local chest = chestOf(casterId)
			if chest then gargoyleFx.Burst("Gather", Tune.GATHER, chest, Vector3.yAxis) end
		end)
	end
end

-- On the Fire beat Gargoyle `casterId` bursts: their shards come with ShardsThrown.
local function burst(casterId: number)
	gargoyleFx.After(GargoyleCore.Shatter.FIRE, function()
		local chest = chestOf(casterId)
		if not chest then return end
		gargoyleFx.Burst("Burst", Tune.SELF_BURST, chest, Vector3.yAxis, 0.65)
		gargoyleFx.Flash(chest, 0.8)
		gargoyleFx.Shock(gargoyleFx.Floor(chest), Tune.SELF_SHOCK)
		Cues.ShakeBy(chest, Tune.SHAKE, Tune.SHAKE_SECONDS, Tune.SHAKE_NEAR, Tune.SHAKE_REACH)
		if casterId == Local.Id then fovPunch.Punch(Tune.PUNCH, Tune.PUNCH_SECONDS) end
	end)
end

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
	-- On the caster's own clock, with the stance thrown open: the server's word comes a round trip later.
	drawIn(Local.Id)
	burst(Local.Id)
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
		drawIn(casterId)
		burst(casterId)
	end
end)

ServerNetworkAbilities.ShardsThrown.On(function(id: number, ownerId: number, ids: { number }, spots: { Vector3 })
	statueFx.Shards(id, ownerId, ids, spots)
end)

return Shatter :: Types.TKind
