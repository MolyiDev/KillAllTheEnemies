-- What the creatures' kinds share: who stands near, a blow and a shove on a player, a wall between two points, open floor
-- to come up on, and how strong a body's wave made it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(ServerScriptService.Server.Services.CharacterService)
local NavService = require(ServerScriptService.Server.Services.NavService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterFeet = require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterFeet)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)

local ServerNetworkBosses = Network.Server.Bosses

local CharactersQuery = World:query(Components.HumanoidRootPart, Components.Humanoid, Components.InstanceId)
	:with(Tags.Character, Tags.Alive)
	:cached()

local Shared = {}

-- The way a yaw faces, flat.
function Shared.WayOf(yaw: number): vector
	return vector.create(math.sin(yaw), 0, math.cos(yaw))
end

function Shared.FlatDistance(a: vector, b: vector): number
	local dx, dz = a.x - b.x, a.z - b.z
	return math.sqrt(dx * dx + dz * dz)
end

-- `visit` for every standing character: its entity, its feet and its id (what an attack's target is named by).
function Shared.EachCharacter(visit: (characterEntity: any, feet: vector, characterId: number) -> ())
	for characterEntity, rootPart, humanoid, characterId in CharactersQuery do
		visit(characterEntity, getCharacterFeet(rootPart, humanoid, 0), characterId)
	end
end

-- The standing character named `characterId`: its entity and feet, nil when it is down or gone.
function Shared.CharacterOf(characterId: number): (any?, vector?)
	for characterEntity, rootPart, humanoid, id in CharactersQuery do
		if id == characterId then return characterEntity, getCharacterFeet(rootPart, humanoid, 0) end
	end

	return nil, nil
end

-- The nearest standing character to `at` within `reach` flat studs: its entity, feet and id.
function Shared.NearestCharacter(at: vector, reach: number): (any?, vector?, number?)
	local bestEntity, bestFeet, bestId = nil, nil, nil
	local bestSq = reach * reach
	for characterEntity, rootPart, humanoid, id in CharactersQuery do
		local feet = getCharacterFeet(rootPart, humanoid, 0)
		local dx, dz = feet.x - at.x, feet.z - at.z
		local sq = dx * dx + dz * dz
		if sq > bestSq then continue end
		bestEntity, bestFeet, bestId, bestSq = characterEntity, feet, id, sq
	end

	return bestEntity, bestFeet, bestId
end

-- `share` of `entity`'s damage on a character, its death that body's.
function Shared.Hurt(characterEntity: any, entity: any, share: number)
	local damage = (EnemyWorld:get(entity, Components.Damage) or 0) * share
	CharacterService.Damage(characterEntity, damage, entity)
end

-- Shoves a character at `velocity` (studs a second): its own client lays it on, the body being its.
function Shared.Knock(characterEntity: any, velocity: vector)
	local player = getPlayerFromCharacterEntity(characterEntity)
	if player then ServerNetworkBosses.Knocked.Fire(player, velocity :: any) end
end

-- How far a straight look from `from` toward `to` gets before a wall, at most their distance.
function Shared.Sight(from: vector, to: vector): number
	local _, distance = sightCast(from :: any, (to - from) :: any)
	return distance
end

-- Whether nothing stands between `from` and `to`, give or take `slack` studs at its end.
function Shared.CanSee(from: vector, to: vector, slack: number): boolean
	return Shared.Sight(from, to) >= vector.magnitude(to - from) - slack
end

-- The floor at `at` (x and z; its y about the floor's) a body can stand on and walk off, or nil.
function Shared.FloorAt(at: vector): vector?
	local nav = ArenaCore.Nav
	if not nav then return vector.create(at.x, ArenaCore.FlatY, at.z) end
	local node = ArenaCore.NodeAt(nav, at.x, at.y, at.z, ArenaCore.MAX_STEP)
	if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return nil end
	return vector.create(at.x, ArenaCore.NodeHeight(nav, node), at.z)
end

-- How strong `entity`'s wave made it (health, damage), for a body it brings on to be as strong.
function Shared.ScalesOf(entity: any): (number, number)
	local maxHealth, damage, data = EnemyWorld:get(entity, Components.MaxHealth, Components.Damage, Components.Data)
	if not data then return 1, 1 end
	return (maxHealth or data.BaseMaxHealth) / math.max(data.BaseMaxHealth, 1),
		(damage or data.BaseDamage) / math.max(data.BaseDamage, 1)
end

-- Whether the crowd walks over `entity` as if it were not there (a mine dug in).
function Shared.SetPassable(entity: any, isPassable: boolean)
	local record: any = EnemiesCore.EnemiesSpatialHash.Records[entity]
	if record then record.isPassable = if isPassable then true else nil end
end

-- The shares of a blow each body takes now, by who set them, and what it took before any did (an event's own).
type THitShares = { Base: number?, By: { [string]: number } }
local hitShares: { [any]: THitShares } = {}

-- What `entity` takes of every blow (Components.HitShare) by `source`'s word, nil to take it back: the shares of
-- several (a shell of its own, a Spinner's threads) multiply, whoever lets go first. A kind takes its own back as the
-- body goes (Removing), or its entry would stay.
function Shared.SetHitShare(entity: any, source: string, share: number?)
	local shares = hitShares[entity]
	if not shares then
		if not share then return end
		shares = { Base = EnemyWorld:get(entity, Components.HitShare), By = {} }
		hitShares[entity] = shares
	end
	shares.By[source] = share :: number

	local product = shares.Base or 1
	for _, each in shares.By do
		product *= each
	end
	local isLast = next(shares.By) == nil
	if isLast then hitShares[entity] = nil end
	if not EnemyWorld:contains(entity) then return end
	if isLast and not shares.Base then
		EnemyWorld:remove(entity, Components.HitShare)
	else
		EnemyWorld:set(entity, Components.HitShare, product)
	end
end

-- Every body of the crowd within `radius` flat studs of `at` into `out` (cleared first).
function Shared.CrowdNear(at: vector, radius: number, out: { any })
	table.clear(out)
	EnemiesCore.EnemiesSpatialHash:QueryRadius(at.x, at.z, radius, function(entity: any)
		out[#out + 1] = entity
	end)
end

return Shared
