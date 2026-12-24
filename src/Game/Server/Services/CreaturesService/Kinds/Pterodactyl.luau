-- The Pterodactyl hanging from its beak: its flight, its dive and how long it is stuck are the movement update's
-- (enemiesUpdate's flightLift, off its Pounce); this only gives a gun its body where it hangs while it is.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local pteroTune = require(ReplicatedStorage.Shared.Utils.pteroTune)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local Types = require(script.Parent.Parent.Types)
local TData = require(ReplicatedStorage.Types.TData)

local Pterodactyl: Types.TCreatureKind = {}

-- Each body, and whether it hangs from its beak.
local bodies: { [any]: boolean } = {}

function Pterodactyl.Spawned(entity: any)
	bodies[entity] = false
end

function Pterodactyl.Removing(entity: any)
	bodies[entity] = nil
end

function Pterodactyl.Step()
	for entity, wasStuck in bodies do
		local windup, index, data =
			EnemyWorld:get(entity, Components.AttackWindup, Components.AttackIndex, Components.Data)
		-- Its dive over and its cooldown not yet past its stun: as flightLift has it on the floor.
		local attack: TData.TEnemyAttack? = if data and windup and windup < 0 then data.Attacks[index] else nil
		local isStuck = attack ~= nil and attack.Cooldown + windup < pteroTune.LOOSE
		if isStuck == wasStuck then continue end
		bodies[entity] = isStuck
		setAimPieces(entity, if isStuck then pteroTune.STUCK else nil)
	end
end

return Pterodactyl
