-- The Silk Boots drawn: every web their wearer's run lays (Tricks.Fired, where the server laid it) is her web on the
-- floor, drawn exactly as wide as it slows (TricksCore.TRICKS.SilkTrail.WEB_RADIUS) for as long as it lasts, and the
-- abdomen flicks as it lays one.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local spiderFx = require(script.Parent.Parent.Parent.Parent.Utils.spiderFx)
local trexFx = require(script.Parent.Parent.Parent.Parent.Utils.trexFx)
local wornEquipment = require(script.Parent.Parent.Parent.Parent.Utils.wornEquipment)
local Local = require(script.Parent.Parent.Local)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local SILK = TricksCore.TRICKS.SilkTrail

local Tune = table.freeze({
	-- The floor is looked for from this far over the point.
	FLOOR_LOOK = 1.5,
})

local SilkTrail = {}

function SilkTrail.Fired(_what: number, character: Model, _root: BasePart, at: Vector3, _isSelf: boolean)
	local floor, normal = trexFx.FloorUnder(at + Vector3.yAxis * Tune.FLOOR_LOOK)
	local player = Players:GetPlayerFromCharacter(character)
	local longer = 1 + (if player then wornEquipment.StatOfPlayer(player, "Duration") else 0)
	-- In the colour the boots' neon is painted.
	spiderFx.Painted(Local.GlowOf(character, "SilkTrail"), function()
		spiderFx.WornWeb(floor or at, normal, SILK.WEB_RADIUS, SILK.SECONDS * longer)
	end)
	Local.Spin(character)
	Local.PlayBrood("Web", floor or at)
end

return SilkTrail
