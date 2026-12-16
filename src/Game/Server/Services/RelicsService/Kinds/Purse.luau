-- Goblin Purse: each cleared wave, the Gold its holder holds earns the relic's share as interest, up to Cap (CapPerCopy
-- more a copy after the first), paid at once and shown bursting out over them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EconomyService = require(ServerScriptService.Server.Services.EconomyService)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local Purse: Types.TKind = {
	WaveCleared = function(player: Player, relic: TData.TRelic, copies: number)
		local numbers = relic.Numbers
		if not numbers then return end
		local cap = RelicsCore.Amount(numbers.Cap or 0, numbers.CapPerCopy or 0, copies)
		local interest = math.min(math.floor(EconomyService.GetGold(player) * RelicsCore.Number(relic, copies)), cap)
		if interest <= 0 then return end

		EconomyService.AddGold(player, interest, EEconomySources.Relic, relic.Name)
		local _, root = Shared.Standing(player)
		local at = if root then root.Position else Vector3.zero
		Shared.Tell(player, relic.Id, vector.create(at.X, at.Y, at.Z), interest, true)
	end,
}

return Purse
