-- Fire Beetle, Toad Venom, Frost Feather: each body a hit lands on has the relic's chance to take its Debuff
-- (Numbers.Strength), as a weapon's mark lays it (DebuffsService), so it is drawn as one.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The most bodies of one volley a chance is rolled for: a blast into 200 costs what one into 6 does.
local MOST_ROLLS = 6

local random = Random.new()
local caught: { jecs.Entity<any> } = {}

local Proc: Types.TKind = {
	Hit = function(
		player: Player,
		relic: TData.TRelic,
		copies: number,
		caster: jecs.Entity<any>,
		enemyEntities: { jecs.Entity<any> },
		damage: number
	)
		local debuff = relic.Debuff :: TData.TDebuff?
		local numbers = relic.Numbers
		if not debuff or not numbers then return end
		local chance = RelicsCore.Number(relic, copies)
		table.clear(caught)
		local rolls = 0
		for _, enemyEntity in enemyEntities do
			if rolls >= MOST_ROLLS then break end
			if not Shared.IsLiving(enemyEntity) then continue end
			rolls += 1
			if random:NextNumber() < chance then caught[#caught + 1] = enemyEntity end
		end
		if #caught == 0 then return end

		Shared.Lay(caster, debuff, numbers.Strength or 0, caught, damage)
		local at = Shared.PositionOf(caught[1])
		if at then Shared.Tell(player, relic.Id, at, #caught) end
		table.clear(caught)
	end,
}

return Proc
