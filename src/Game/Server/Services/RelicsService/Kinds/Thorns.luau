-- Thorn Collar: a blow that lands on its holder hurts every living body within Radius of them for the relic's number
-- times the blow, on the next step (never inside the enemy's own attack).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The blow each holder took since their last step, waiting to be paid back.
local owed: { [Player]: number } = {}

local Thorns: Types.TKind = {
	GuardOrder = 2,

	-- Notes the blow (the hardest of a step) and returns it whole: thorns never soften a blow.
	Guard = function(player: Player, _: TData.TRelic, _: number, _: jecs.Entity<any>, amount: number): number
		owed[player] = math.max(owed[player] or 0, amount)
		return amount
	end,

	Step = function(player: Player, relic: TData.TRelic, copies: number)
		local blow = owed[player]
		if not blow then return end
		owed[player] = nil
		local _, root = Shared.Standing(player)
		if not root then return end
		local radius = if relic.Numbers then relic.Numbers.Radius or 10 else 10
		local position = root.Position
		local at = vector.create(position.X, position.Y - 2, position.Z)
		Shared.Tell(player, relic.Id, at, radius, true)
		Shared.Burst(player, at, radius, blow * RelicsCore.Number(relic, copies), true)
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then owed[player] = nil end
	end,

	Clear = function()
		table.clear(owed)
	end,
}

return Thorns
