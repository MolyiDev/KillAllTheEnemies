-- Wisp Lantern: every ability its holder casts (the ultimate too) sets off a burst round them taking the relic's share
-- of each living body's health within Radius (a boss BossShare of its).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local Lantern: Types.TKind = {
	Cast = function(player: Player, relic: TData.TRelic, copies: number, _: boolean, root: BasePart): number?
		local numbers = relic.Numbers
		if not numbers then return nil end
		local position = root.Position
		local at = vector.create(position.X, position.Y - 2, position.Z)
		local radius = numbers.Radius or 14
		Shared.Tell(player, relic.Id, at, radius, true)
		Shared.BurstShare(player, at, radius, RelicsCore.Number(relic, copies), numbers.BossShare or 0)
		return nil
	end,
}

return Lantern
