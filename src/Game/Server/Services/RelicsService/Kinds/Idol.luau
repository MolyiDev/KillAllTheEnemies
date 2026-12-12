-- Blood Moon Idol: its holder's ultimate makes every other relic of theirs count one more copy for the relic's number of
-- seconds (RelicsService sets and ends it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local Idol: Types.TKind = {
	Cast = function(player: Player, relic: TData.TRelic, copies: number, isUltimate: boolean, root: BasePart): number?
		if not isUltimate then return nil end
		local seconds = RelicsCore.Number(relic, copies)
		local position = root.Position
		Shared.Tell(player, relic.Id, vector.create(position.X, position.Y, position.Z), seconds, true)
		return seconds
	end,
}

return Idol
