-- Zap Bones: a hit arcs lightning from the first living body it struck to the nearest others (Numbers' Value, more
-- with copies) for Share of the hits since the last arc (Shared.Bank), at most once a Cooldown, drawn as a full
-- shock's leap.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local arcedAt: { [Player]: number } = {}
local bank: Shared.TBank = {}
local targets: { jecs.Entity<any> } = {}

local Arc: Types.TKind = {
	Hit = function(
		player: Player,
		relic: TData.TRelic,
		copies: number,
		_: jecs.Entity<any>,
		enemyEntities: { jecs.Entity<any> },
		damage: number
	)
		local numbers = relic.Numbers
		if not numbers then return end
		local now = Shared.Clock()
		local owed = Shared.Bank(bank, player, damage, numbers.Cooldown or 0)
		if now - (arcedAt[player] or -math.huge) < (numbers.Cooldown or 0) then return end
		local from: jecs.Entity<any>? = nil
		for _, enemyEntity in enemyEntities do
			if Shared.IsLiving(enemyEntity) then
				from = enemyEntity
				break
			end
		end
		local at = if from then Shared.PositionOf(from) else nil
		if not from or not at then return end

		Shared.Nearest(at, numbers.Radius or 10, math.floor(RelicsCore.Number(relic, copies)), from, targets)
		if #targets == 0 then return end
		arcedAt[player] = now
		bank[player] = nil
		Shared.Leap(from, targets)
		Shared.Strike(player, targets, owed * (numbers.Share or 0))
		Shared.Tell(player, relic.Id, at, #targets)
		table.clear(targets)
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then bank[player] = nil end
	end,

	Clear = function()
		table.clear(arcedAt)
		table.clear(bank)
	end,
}

return Arc
