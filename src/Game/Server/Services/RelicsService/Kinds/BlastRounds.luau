-- Blast Rounds (Ammo): a hit bursts round the first body it struck for the relic's share of the hits since the
-- last burst (Shared.Bank), in Radius, at most once a Cooldown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local burstAt: { [Player]: number } = {}
local bank: Shared.TBank = {}

local BlastRounds: Types.TKind = {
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
		if now - (burstAt[player] or -math.huge) < (numbers.Cooldown or 0) then return end
		-- Where the first body it struck stood: a body the hit killed is gone, so the first one still standing.
		local at: vector? = nil
		for _, enemyEntity in enemyEntities do
			at = Shared.PositionOf(enemyEntity)
			if at then break end
		end
		if not at then return end

		burstAt[player] = now
		bank[player] = nil
		local radius = numbers.Radius or 6
		Shared.Tell(player, relic.Id, at, radius)
		Shared.Burst(player, at, radius, owed * RelicsCore.Number(relic, copies))
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then bank[player] = nil end
	end,

	Clear = function()
		table.clear(burstAt)
		table.clear(bank)
	end,
}

return BlastRounds
