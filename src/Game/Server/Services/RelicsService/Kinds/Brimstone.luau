-- Toxic Crystal: a fire its holder lays poisons the same bodies too; with 2 copies a poison they lay sets them on fire
-- too. Never answers its own laying (one deep).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Shared = require(script.Parent.Shared)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

-- The poison a fire brings (Toad Poison's) and the fire a poison brings, as a share of the blow a second.
local POISON_STRENGTH = 0.01
local BURN_STRENGTH = 0.5

local isLaying = false
local bodies: { jecs.Entity<any> } = {}

local Brimstone: Types.TKind = {
	Laid = function(
		player: Player,
		relic: TData.TRelic,
		copies: number,
		caster: jecs.Entity<any>,
		debuff: TData.TDebuff,
		enemyEntities: { jecs.Entity<any> },
		blow: number
	)
		if isLaying then return end
		local isFire = debuff == "Burn"
		if not isFire and not (debuff == "Poison" and copies >= 2) then return end
		table.clear(bodies)
		table.move(enemyEntities, 1, #enemyEntities, 1, bodies)

		isLaying = true
		if isFire then
			Shared.Lay(caster, "Poison", POISON_STRENGTH, bodies, blow)
		else
			Shared.Lay(caster, "Burn", BURN_STRENGTH, bodies, blow)
		end
		isLaying = false
		local at = Shared.PositionOf(bodies[1])
		if at then Shared.Tell(player, relic.Id, at, #bodies) end
		table.clear(bodies)
	end,
}

return Brimstone
