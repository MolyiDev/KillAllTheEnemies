-- Flea Jar: a body that dies with its holder's fire or poison on it passes it to the nearest living bodies (Numbers'
-- Value, more with copies) within Radius, on a later step: the same fire (its damage a second), the same poison share.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The most passes of one player's dealt a step.
local MOST_A_STEP = 4

type TPass = { At: vector, Debuff: TData.TDebuff, Strength: number }

local waiting: { [Player]: { TPass } } = {}
local targets: { jecs.Entity<any> } = {}

local Fleas: Types.TKind = {
	Afflicted = function(
		player: Player,
		_: TData.TRelic,
		_: number,
		at: vector,
		debuff: TData.TDebuff,
		strength: number
	)
		local own = waiting[player]
		if not own then
			own = {}
			waiting[player] = own
		end
		table.insert(own, { At = at, Debuff = debuff, Strength = strength })
	end,

	Step = function(player: Player, relic: TData.TRelic, copies: number)
		local own = waiting[player]
		if not own then return end
		local caster = Shared.CasterOf(player)
		local numbers = relic.Numbers
		local radius = if numbers then numbers.Radius or 10 else 10
		local most = math.floor(RelicsCore.Number(relic, copies))
		for _ = 1, math.min(#own, MOST_A_STEP) do
			local pass = table.remove(own, 1) :: TPass
			if not caster then continue end
			Shared.Nearest(pass.At, radius, most, nil, targets)
			if #targets == 0 then continue end
			-- A fire is laid as its damage a second (a blow of it at strength 1); a poison as its share.
			if pass.Debuff == "Burn" then
				Shared.Lay(caster, "Burn", 1, targets, pass.Strength)
			else
				Shared.Lay(caster, "Poison", pass.Strength, targets, 0)
			end
			Shared.Tell(player, relic.Id, pass.At, #targets)
		end
		table.clear(targets)
		if #own == 0 then waiting[player] = nil end
	end,

	Changed = function(player: Player, _: TData.TRelic, copies: number)
		if copies == 0 then waiting[player] = nil end
	end,

	Clear = function()
		table.clear(waiting)
	end,
}

return Fleas
