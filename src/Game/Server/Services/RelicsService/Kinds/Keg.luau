-- Boom Barrel: every Value-th explosion of its holder's (fewer with copies, never under Most) sets off a bigger one
-- where it went off: Radius at least, half again its reach, for Scale - 1 times its damage more. Its own blast is not
-- counted. And every Kills-th kill of its holder's explodes for the body's health in KillRadius (a boss's a tenth of
-- that), an explosion like any other, so it does something for a holder with nothing else that bursts.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- What a boss's own blast is cut to (Bomb's).
local BOSS_SHARE = 0.1
-- The most of one player's killed bodies that go off in a step.
local MOST_A_STEP = 3

type TBlast = { At: vector, Radius: number, Damage: number }

local counted: { [Player]: number } = {}
local waiting: { [Player]: TBlast } = {}
-- Each holder's kills since the last that exploded, and the bodies to go off on the next steps.
local kills: { [Player]: number } = {}
local bodies: { [Player]: { TBlast } } = {}

local Keg: Types.TKind = {
	Exploded = function(
		player: Player,
		relic: TData.TRelic,
		copies: number,
		at: vector,
		radius: number,
		damage: number
	)
		local numbers = relic.Numbers
		if not numbers then return end
		local count = (counted[player] or 0) + 1
		if count < math.floor(RelicsCore.Number(relic, copies)) then
			counted[player] = count
			return
		end
		counted[player] = 0
		waiting[player] = {
			At = at,
			Radius = math.max(radius * 1.5, numbers.Radius or 10),
			Damage = damage * ((numbers.Scale or 3) - 1),
		}
	end,

	Killed = function(player: Player, relic: TData.TRelic, _: number, at: vector, enemyData: TData.TEnemy)
		local numbers = relic.Numbers
		if not numbers then return end
		local count = (kills[player] or 0) + 1
		if count < (numbers.Kills or 10) then
			kills[player] = count
			return
		end
		kills[player] = 0
		local own = bodies[player]
		if not own then
			own = {}
			bodies[player] = own
		end
		table.insert(own, {
			At = at,
			Radius = numbers.KillRadius or 8,
			Damage = Shared.MaxHealthOf(enemyData) * (if enemyData.IsBoss then BOSS_SHARE else 1),
		})
	end,

	Step = function(player: Player, relic: TData.TRelic)
		local own = bodies[player]
		if own then
			for _ = 1, math.min(#own, MOST_A_STEP) do
				local body = table.remove(own, 1) :: TBlast
				Shared.Tell(player, relic.Id, body.At, body.Radius, true)
				Shared.Burst(player, body.At, body.Radius, body.Damage)
			end
			if #own == 0 then bodies[player] = nil end
		end

		local blast = waiting[player]
		if not blast then return end
		waiting[player] = nil
		Shared.Tell(player, relic.Id, blast.At, blast.Radius, true)
		Shared.Burst(player, blast.At, blast.Radius, blast.Damage, true)
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies > 0 then return end
		counted[player] = nil
		waiting[player] = nil
		kills[player] = nil
		bodies[player] = nil
	end,

	Clear = function()
		table.clear(counted)
		table.clear(waiting)
		table.clear(kills)
		table.clear(bodies)
	end,
}

return Keg
