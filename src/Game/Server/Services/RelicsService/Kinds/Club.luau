-- Giant's Club: each living body a hit lands on has the relic's chance to be clubbed for Scale times the hit (what the
-- hit dealt and Scale - 1 times more), one more volley for every body clubbed.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The most bodies of one volley a chance is rolled for.
local MOST_ROLLS = 6

local random = Random.new()
local clubbed: { jecs.Entity<any> } = {}

local Club: Types.TKind = {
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
		local chance = RelicsCore.Number(relic, copies)
		table.clear(clubbed)
		local rolls = 0
		for _, enemyEntity in enemyEntities do
			if rolls >= MOST_ROLLS then break end
			if not Shared.IsLiving(enemyEntity) then continue end
			rolls += 1
			if random:NextNumber() < chance then clubbed[#clubbed + 1] = enemyEntity end
		end
		if #clubbed == 0 then return end

		local at = Shared.PositionOf(clubbed[1])
		if at then Shared.Tell(player, relic.Id, at, #clubbed, true) end
		Shared.Strike(player, clubbed, damage * ((numbers.Scale or 10) - 1))
		table.clear(clubbed)
	end,
}

return Club
