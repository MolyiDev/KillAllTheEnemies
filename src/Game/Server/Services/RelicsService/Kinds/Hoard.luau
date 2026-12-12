-- Dragon Hoard: its holder's damage grows by the relic's share for every Every Gold they hold now, up to Cap, written
-- as a growing passive (relicsHeld.SetLive) a few times a second.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EconomyService = require(ServerScriptService.Server.Services.EconomyService)
local relicsHeld = require(ServerScriptService.Server.Utils.relicsHeld)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local written: { [Player]: number } = {}

local Hoard: Types.TKind = {
	Step = function(player: Player, relic: TData.TRelic, copies: number)
		local numbers = relic.Numbers
		if not numbers then return end
		local steps = EconomyService.GetGold(player) // (numbers.Every or 1000)
		local bonus = math.min(steps * RelicsCore.Number(relic, copies), numbers.Cap or math.huge)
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

return Hoard
