-- Spiky Collar: a blow that lands on its holder takes the relic's share of the health of every living body within Radius
-- of them (a boss BossShare of its), on the next step (never inside the enemy's own attack), at most once a Cooldown: a
-- harder blow in the same hurt window lands too, and a mixed crowd's few would each take the share. A share, not times
-- the blow: the monsters' health grows far faster than their blows.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The holders hit since their last step, waiting to pay it back.
local owed: { [Player]: true } = {}
local paidAt: { [Player]: number } = {}

local Thorns: Types.TKind = {
	GuardOrder = 2,

	-- Notes the blow and returns it whole: thorns never soften a blow.
	Guard = function(player: Player, _: TData.TRelic, _: number, _: jecs.Entity<any>, amount: number): number
		owed[player] = true
		return amount
	end,

	Step = function(player: Player, relic: TData.TRelic, copies: number)
		if not owed[player] then return end
		owed[player] = nil
		local _, root = Shared.Standing(player)
		if not root then return end
		local numbers = relic.Numbers
		if not numbers then return end
		local now = Shared.Clock()
		if now - (paidAt[player] or -math.huge) < (numbers.Cooldown or 0) then return end
		paidAt[player] = now
		local radius = numbers.Radius or 10
		local position = root.Position
		local at = vector.create(position.X, position.Y - 2, position.Z)
		Shared.Tell(player, relic.Id, at, radius, true)
		Shared.BurstShare(player, at, radius, RelicsCore.Number(relic, copies), numbers.BossShare or 0, true)
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies > 0 then return end
		owed[player] = nil
		paidAt[player] = nil
	end,

	Clear = function()
		table.clear(owed)
		table.clear(paidAt)
	end,
}

return Thorns
