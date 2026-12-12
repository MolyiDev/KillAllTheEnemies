-- Powder Keg: every Value-th explosion of its holder's (fewer with copies, never under Most) sets off a bigger one where
-- it went off: Radius at least, half again its reach, for Scale - 1 times its damage more. Its own blast is not counted.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

type TBlast = { At: vector, Radius: number, Damage: number }

local counted: { [Player]: number } = {}
local waiting: { [Player]: TBlast } = {}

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

	Step = function(player: Player, relic: TData.TRelic)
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
	end,

	Clear = function()
		table.clear(counted)
		table.clear(waiting)
	end,
}

return Keg
