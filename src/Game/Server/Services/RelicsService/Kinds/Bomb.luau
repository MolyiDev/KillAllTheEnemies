-- Imp Bomb: a kill has the relic's chance to explode for Share of the body's health (a boss's a tenth of that), in
-- Radius. Each goes off on a later step, never inside the kill that set it off, so a chain of them pops in turn.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- What a boss's own blast is cut to, as a poison is (DebuffsCore's POISON_BOSS_SHARE).
local BOSS_SHARE = 0.1
-- The most of one player's that go off in a step: a chain is a crackle, never a frame's spike.
local MOST_A_STEP = 3

type TBlast = { At: vector, Damage: number }

local random = Random.new()
local waiting: { [Player]: { TBlast } } = {}

local Bomb: Types.TKind = {
	Killed = function(player: Player, relic: TData.TRelic, copies: number, at: vector, enemyData: TData.TEnemy)
		local numbers = relic.Numbers
		if not numbers or random:NextNumber() >= RelicsCore.Number(relic, copies) then return end
		local share = (numbers.Share or 0) * (if enemyData.IsBoss then BOSS_SHARE else 1)
		local own = waiting[player]
		if not own then
			own = {}
			waiting[player] = own
		end
		table.insert(own, { At = at, Damage = Shared.MaxHealthOf(enemyData) * share })
	end,

	Step = function(player: Player, relic: TData.TRelic)
		local own = waiting[player]
		if not own then return end
		local radius = if relic.Numbers then relic.Numbers.Radius or 8 else 8
		for _ = 1, math.min(#own, MOST_A_STEP) do
			local blast = table.remove(own, 1) :: TBlast
			Shared.Tell(player, relic.Id, blast.At, radius, true)
			Shared.Burst(player, blast.At, radius, blast.Damage)
		end
		if #own == 0 then waiting[player] = nil end
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then waiting[player] = nil end
	end,

	Clear = function()
		table.clear(waiting)
	end,
}

return Bomb
