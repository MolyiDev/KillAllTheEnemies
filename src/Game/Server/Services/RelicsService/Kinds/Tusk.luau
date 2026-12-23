-- Angry Tusk: its holder's damage grows to the relic's share as their health falls (by the share of it missing, in
-- tenths), written as a growing passive (relicsHeld.SetLive).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local relicsHeld = require(ServerScriptService.Server.Utils.relicsHeld)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local written: { [Player]: number } = {}

local Tusk: Types.TKind = {
	Step = function(player: Player, relic: TData.TRelic, copies: number)
		local characterEntity = Shared.Standing(player)
		local missing = 0
		if characterEntity then
			local current = World:get(characterEntity, Components.CurrentHealth) or 0
			local max = World:get(characterEntity, Components.MaxHealth) or 0
			if max > 0 then missing = math.floor((1 - current / max) * 10) / 10 end
		end
		local bonus = math.clamp(missing, 0, 1) * RelicsCore.Number(relic, copies)
		if bonus == written[player] then return end
		written[player] = bonus
		relicsHeld.SetLive(player, relic.Id, "Damage", bonus)
	end,

	Changed = function(player: Player, relic: TData.TRelic, copies: number)
		if copies > 0 then return end
		written[player] = nil
		relicsHeld.SetLive(player, relic.Id, "Damage", 0)
	end,

	Clear = function()
		table.clear(written)
	end,
}

return Tusk
