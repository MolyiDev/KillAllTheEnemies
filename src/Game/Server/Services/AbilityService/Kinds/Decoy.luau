-- The Decoy: a doll thrown to a spot that every enemy within its Radius goes for until it pops, its pop blasting what
-- is round it. One doll a thrower.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.Shared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkAbilities = Network.Server.Abilities

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- Lures take ids from here up (EnemyMovementService.SetLure): characters' stop at 1000.
	LURE_ID_BASE = 2000,
	-- A decoy is on a u8 on the wire.
	DECOY_IDS = 255,
	-- A blow on a decoy counts once in this long, so a crowd pressed against it costs it a blow a window, not one a
	-- body (CharacterService's hurt window, for the same reason).
	HURT_SECONDS = 0.3,
	-- Where a decoy lands is looked for on the nav grid at the aim, then this many steps back toward the thrower: it
	-- must stand where enemies can reach it. A floor counts when it is no higher than this over the point tried.
	LANDING_STEPS = 8,
	FLOOR_TOLERANCE = 3,
	-- The pop's blast reaches no body whose feet are further than this above or below the doll's.
	BLAST_HEIGHT = 10,
})

type TDecoy = {
	Id: number,
	Owner: Player,
	Ability: TData.TAbility,
	Feet: vector,
	-- GameClock it comes down (and starts to draw the crowd) and goes whatever is left of it.
	LandsAt: number,
	EndsAt: number,
	IsOut: boolean,
	Blows: number,
	HurtUntil: number,
}

local Decoy = {}

local decoys: { [number]: TDecoy } = {}
local nextDecoyId = 0

-- Scratch, reused so a blast allocates nothing.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- One blow on every body round a standing doll, credited to its thrower, and on the boss that crushed it (`crusher`)
-- however far its feet are: its jaws were on it.
local function blast(decoy: TDecoy, crusher: jecs.Entity<any>?)
	local ability = decoy.Ability
	local damage = ability.Damage
	local radius = ability.BlastRadius
	if not damage or not radius then return end
	local feet = decoy.Feet
	local count = 0

	table.clear(candidates)
	table.clear(struck)
	EnemiesSpatialHash:QueryRadiusAsPoints(feet.x, feet.z, radius, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - feet.y) > Tune.BLAST_HEIGHT then continue end
		count += 1
		struck[count] = enemyEntity
	end

	if crusher and EnemyWorld:contains(crusher) and not table.find(struck, crusher) then
		count += 1
		struck[count] = crusher
	end

	if count == 0 then return end
	EnemiesService.DamageMultiple(getCharacterEntityFromPlayer(decoy.Owner), struck, damage)
end

-- `isBlast`: it pops in the arena (worn out, timed out, replaced, crushed by `crusher`) rather than being cleared away
-- with the run or its thrower.
local function pop(decoy: TDecoy, isBlast: boolean, crusher: jecs.Entity<any>?)
	decoys[decoy.Id] = nil
	if decoy.IsOut then EnemyMovementService.ClearLure(Tune.LURE_ID_BASE + decoy.Id) end
	ServerNetworkAbilities.DecoyPopped.FireAll(decoy.Id)
	if isBlast and decoy.IsOut then blast(decoy, crusher) end
end

-- The floor a decoy thrown at `target` comes down on: the nav grid's under the aim, or the nearest one found walking
-- back toward the thrower, or the thrower's own feet. Never a blocked node (a barricade stands there) and never a
-- point off the grid, where no enemy could get to it.
local function landingFor(feet: vector, target: Vector3): vector
	local nav = ArenaCore.Nav
	if not nav then return vector.create(target.X, ArenaCore.FlatY, target.Z) end

	local from = Vector3.new(feet.x, feet.y, feet.z)
	local to = Vector3.new(target.X, math.max(target.Y, feet.y), target.Z)
	for step = 0, Tune.LANDING_STEPS - 1 do
		local point = to:Lerp(from, step / Tune.LANDING_STEPS)
		local node = ArenaCore.NodeAt(nav, point.X, point.Y, point.Z, Tune.FLOOR_TOLERANCE)
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
		return vector.create(point.X, ArenaCore.NodeHeight(nav, node), point.Z)
	end

	return feet
end

-- A crushing blow (`crusher`, a boss's) pops it whatever it has left.
local function strike(decoy: TDecoy, crusher: jecs.Entity<any>?)
	if decoys[decoy.Id] ~= decoy then return end
	if crusher then
		pop(decoy, true, crusher)
		return
	end

	local now = TimeCore.GameClock
	if now < decoy.HurtUntil then return end
	decoy.HurtUntil = now + Tune.HURT_SECONDS
	decoy.Blows -= 1
	if decoy.Blows <= 0 then
		pop(decoy, true)
		return
	end

	ServerNetworkAbilities.DecoyHit.FireAll(decoy.Id)
end

function Decoy.Cast(caster: Types.TCaster, ability: TData.TAbility, aimPoint: Vector3)
	local player = caster.Player
	-- One doll a thrower: the last one goes as the next leaves the hand.
	for _, decoy in decoys do
		if decoy.Owner == player then pop(decoy, true) end
	end

	local humanoid = World:get(caster.CharacterEntity, Components.Humanoid)
	if not humanoid then return end
	local root = caster.Root
	local feet =
		landingFor(getCharacterFeet(root, humanoid, 0), AbilitiesCore.ClampAim(root.Position, aimPoint, ability.Range))

	repeat
		nextDecoyId = nextDecoyId % Tune.DECOY_IDS + 1
	until not decoys[nextDecoyId]

	local now = TimeCore.GameClock
	local flight = ability.FlightSeconds or 0
	decoys[nextDecoyId] = {
		Id = nextDecoyId,
		Owner = player,
		Ability = ability,
		Feet = feet,
		LandsAt = now + flight,
		EndsAt = now + flight + ability.Duration,
		IsOut = false,
		Blows = ability.Blows or 1,
		HurtUntil = 0,
	}
	ServerNetworkAbilities.DecoyThrown.FireAll(nextDecoyId, caster.InstanceId, feet :: any, flight, ability.Duration)
end

function Decoy.Step(now: number, _: number, _: number)
	for _, decoy in decoys do
		if now >= decoy.EndsAt then
			pop(decoy, true)
		elseif not decoy.IsOut and now >= decoy.LandsAt then
			decoy.IsOut = true
			EnemyMovementService.SetLure(
				Tune.LURE_ID_BASE + decoy.Id,
				decoy.Feet,
				decoy.Ability.Radius,
				function(crusher)
					strike(decoy, crusher)
				end
			)
		end
	end
end

function Decoy.Clear()
	for _, decoy in decoys do
		pop(decoy, false)
	end
end

function Decoy.PlayerLeft(player: Player)
	for _, decoy in decoys do
		if decoy.Owner == player then pop(decoy, false) end
	end
end

return Decoy :: Types.TKind
