-- Hunter's Tally: its holder's damage grows by the relic's share for every Every kills of the run (counted from the
-- run's start, held or not), written as a growing passive (relicsHeld.SetLive).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local relicsHeld = require(ServerScriptService.Server.Utils.relicsHeld)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- Each player's kills this run, and the bonus last written.
local kills: { [Player]: number } = {}
local written: { [Player]: number } = {}

local Tally: Types.TKind = {
	Step = function(player: Player, relic: TData.TRelic, copies: number)
		local numbers = relic.Numbers
		local every = if numbers then numbers.Every or 500 else 500
		local bonus = (kills[player] or 0) // every * RelicsCore.Number(relic, copies)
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
		table.clear(kills)
		table.clear(written)
	end,
}

EnemiesService.OnEnemyKilled:Connect(function(killer: Player?, count: number)
	if killer then kills[killer] = (kills[killer] or 0) + count end
end)

return Tally
