-- What the relics' kinds share (the leaf beside them): their blows, each in its holder's name and never a weapon's, so
-- none sets a relic off through RelicsService.Hit; the bodies they pick; and their tells to every client (throttled).
-- A relic's explosion is told on `Boom`.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Signal = require(ReplicatedStorage.Packages.Signal)
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local AOIService = require(script.Parent.Parent.Parent.AOIService)
local DebuffsService = require(script.Parent.Parent.Parent.DebuffsService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DebuffsCore = require(ReplicatedStorage.GlobalShared.Core.DebuffsCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)

type TEntity = jecs.Entity<any>

local ServerNetworkRelics = Network.Server.Relics
local ServerNetworkEnemies = Network.Server.Enemies

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just outside the reach is still looked at.
	MAX_BODY_RADIUS = 4,
	-- A body this far above or below the blow's floor is on another floor: it is not reached.
	RISE = 7,
	-- A relic's tell goes out at most this often for one player (Relics.Proc), so a minigun is a flicker, not a flood.
	TELL_SECONDS = 0.12,
})

local Shared = {}

-- (player, at, radius, damage) A relic's explosion went off (a Boom Barrel counts them; its own never does).
Shared.Boom = Signal.new()

local candidates: { TEntity } = {}
local struck: { TEntity } = {}
local distances: { [TEntity]: number } = {}
local byFigure: { [number]: { TEntity } } = {}
local listPool: { { TEntity } } = {}
local ids: { number } = {}
local perPlayer: { [Player]: { number } } = {}
-- Each player's last tell of each relic, by relic id (game clock).
local toldAt: { [Player]: { [number]: number } } = {}
-- A mark a debuff and strength, made once.
local marks: { [TData.TDebuff]: { [number]: TData.TDebuffMark } } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- `player`'s character entity and root while they stand, else nil.
function Shared.Standing(player: Player): (TEntity?, BasePart?)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return nil, nil end
	if (World:get(characterEntity, Components.CurrentHealth) or 0) <= 0 then return nil, nil end
	return characterEntity, World:get(characterEntity, Components.HumanoidRootPart)
end

-- `player`'s character entity, standing or not (a blow in the name of a downed player still counts as theirs).
function Shared.CasterOf(player: Player): TEntity?
	return getCharacterEntityFromPlayer(player)
end

function Shared.Clock(): number
	return TimeCore.GameClock
end

-- Where `enemyEntity` stands, nil once it is gone.
function Shared.PositionOf(enemyEntity: TEntity): vector?
	if not EnemyWorld:contains(enemyEntity) then return nil end
	return EnemyWorld:get(enemyEntity, Components.Position)
end

-- Whether `enemyEntity` is a living body.
function Shared.IsLiving(enemyEntity: TEntity): boolean
	return EnemyWorld:contains(enemyEntity) and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
end

-- The living bodies within `radius` of `at` across its floor, into `out` (cleared), which is returned.
function Shared.Within(at: vector, radius: number, out: { TEntity }): { TEntity }
	table.clear(out)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.x, at.z, radius + Tune.MAX_BODY_RADIUS, collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - at.y) > Tune.RISE then continue end
		if (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0 then continue end
		local dx, dz = position.x - at.x, position.z - at.z
		if dx * dx + dz * dz <= radius * radius then out[#out + 1] = enemyEntity end
	end

	return out
end

-- The `most` living bodies nearest `at` within `radius` (never `except`), nearest first, into `out` (cleared).
function Shared.Nearest(at: vector, radius: number, most: number, except: TEntity?, out: { TEntity }): { TEntity }
	Shared.Within(at, radius, out)
	for index = #out, 1, -1 do
		local enemyEntity = out[index]
		if enemyEntity == except or EnemyWorld:has(enemyEntity, Tags.Scenery) then
			table.remove(out, index)
			continue
		end
		local position = EnemyWorld:get(enemyEntity, Components.Position) :: vector
		local dx, dz = position.x - at.x, position.z - at.z
		distances[enemyEntity] = dx * dx + dz * dz
	end
	table.sort(out, function(a: TEntity, b: TEntity): boolean
		return distances[a] < distances[b]
	end)
	for index = #out, most + 1, -1 do
		out[index] = nil
	end
	table.clear(distances)

	return out
end

-- `damage` on every living body within `radius` of `at`, in `player`'s name. Told on Boom unless `isQuiet`. Returns
-- how many it struck.
function Shared.Burst(player: Player, at: vector, radius: number, damage: number, isQuiet: boolean?): number
	local caster = getCharacterEntityFromPlayer(player)
	if not caster or damage <= 0 then return 0 end
	Shared.Within(at, radius, struck)
	local count = #struck
	if count > 0 then EnemiesService.DamageMultiple(caster, struck, damage) end
	table.clear(struck)
	if not isQuiet then Shared.Boom:Fire(player, at, radius, damage) end

	return count
end

-- `share` of each living body's max health within `radius` of `at` (a boss `bossShare` of its), in `player`'s name:
-- one volley a max health. Told on Boom with what its first body took, unless `isQuiet`.
function Shared.BurstShare(
	player: Player,
	at: vector,
	radius: number,
	share: number,
	bossShare: number,
	isQuiet: boolean?
): number
	local caster = getCharacterEntityFromPlayer(player)
	if not caster or share <= 0 then return 0 end
	Shared.Within(at, radius, struck)
	local count = #struck
	local shown = 0
	for _, enemyEntity in struck do
		local maxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth) or 0
		local isBoss = EnemyWorld:has(enemyEntity, Tags.Boss)
		local figure = maxHealth * (if isBoss then bossShare else share)
		if figure <= 0 then continue end
		if shown == 0 then shown = figure end
		local list = byFigure[figure]
		if not list then
			list = table.remove(listPool) or {}
			byFigure[figure] = list
		end
		list[#list + 1] = enemyEntity
	end
	table.clear(struck)
	for figure, list in byFigure do
		EnemiesService.DamageMultiple(caster, list, figure)
		table.clear(list)
		table.insert(listPool, list)
	end
	table.clear(byFigure)
	if not isQuiet then Shared.Boom:Fire(player, at, radius, shown) end

	return count
end

-- `damage` on `enemyEntities` in `player`'s name.
function Shared.Strike(player: Player, enemyEntities: { TEntity }, damage: number)
	local caster = getCharacterEntityFromPlayer(player)
	if not caster or damage <= 0 or #enemyEntities == 0 then return end
	EnemiesService.DamageMultiple(caster, enemyEntities, damage)
end

-- `debuff` at `strength` laid by `caster` on `enemyEntities`, as a blow of `blow` would (DebuffsService).
function Shared.Lay(caster: TEntity, debuff: TData.TDebuff, strength: number, enemyEntities: { TEntity }, blow: number)
	if #enemyEntities == 0 then return end
	local byStrength = marks[debuff]
	if not byStrength then
		byStrength = {}
		marks[debuff] = byStrength
	end
	local mark = byStrength[strength]
	if not mark then
		mark = table.freeze({ Debuff = debuff, Strength = strength })
		byStrength[strength] = mark
	end
	DebuffsService.Lay(caster, mark, enemyEntities, blow)
end

-- The shock's leap drawn from `fromEntity` to `targets` (Enemies.DebuffBurst), for whoever holds them: told before
-- their damage, so a body it kills is still known to the clients drawing it.
function Shared.Leap(fromEntity: TEntity, targets: { TEntity })
	table.clear(ids)
	for _, enemyEntity in targets do
		local id = EnemyWorld:get(enemyEntity, Components.InstanceId)
		if id then ids[#ids + 1] = id end
	end
	if #ids == 0 then return end

	local fromId = EnemyWorld:get(fromEntity, Components.InstanceId) or 0
	AOIService.BuildSubscribedPerPlayerLists(ids, perPlayer)
	for player in perPlayer do
		ServerNetworkEnemies.DebuffBurst.Fire(player, DebuffsCore.IDS.Shock, fromId, ids)
	end
	AOIService.ReleasePerPlayerLists(perPlayer)
end

-- What a holder's hits add up to between two procs of a relic that may only go off once a `cooldown`, kept in the
-- relic's own `bank`: told each hit's `damage`, it returns the sum, which the relic takes a share of and clears as it
-- goes off (bank[player] = nil). By the hit that set it off alone, a fast gun's light bullets made such a relic worth a
-- fifth of what a slow gun's did.
export type TBank = { [Player]: { Damage: number, HitAt: number } }
function Shared.Bank(bank: TBank, player: Player, damage: number, cooldown: number): number
	local now = TimeCore.GameClock
	local own = bank[player]
	if not own then
		own = { Damage = 0, HitAt = now }
		bank[player] = own
	elseif now - own.HitAt > cooldown then
		own.Damage = 0
	end
	own.Damage += damage
	own.HitAt = now
	return own.Damage
end

-- What a holder's hits deal a second, read off the last whole second of them in the relic's own `pace` (at least this
-- hit's `damage`): a fire's heat, so it burns as hot off a stream of bullets as off a rocket.
export type TPace = { [Player]: { Since: number, Damage: number, Rate: number } }
function Shared.Pace(pace: TPace, player: Player, damage: number): number
	local now = TimeCore.GameClock
	local own = pace[player]
	if not own then
		own = { Since = now, Damage = 0, Rate = 0 }
		pace[player] = own
	end
	local ran = now - own.Since
	if ran >= 1 then
		own.Rate = own.Damage / ran
		own.Since, own.Damage = now, 0
	end
	own.Damage += damage
	return math.max(own.Rate, damage)
end

-- A dead body's max health as it was spawned in this wave (its row is gone by the time its kill is heard).
function Shared.MaxHealthOf(enemyData: TData.TEnemy): number
	local healthScale = RoundCore.GetScales(math.max(RoundService.Round, 1))
	return enemyData.BaseMaxHealth * healthScale
end

-- `player`'s `relicId` did something at `at` (`size`: a reach, or a count): every client flashes its slot and draws it,
-- at most once a TELL_SECONDS for the player and relic unless `isAlways` (a once-off: a save, a wave's interest).
function Shared.Tell(player: Player, relicId: number, at: vector, size: number, isAlways: boolean?)
	local now = TimeCore.GameClock
	local own = toldAt[player]
	if not own then
		own = {}
		toldAt[player] = own
	end
	if not isAlways and now - (own[relicId] or -math.huge) < Tune.TELL_SECONDS then return end
	own[relicId] = now
	ServerNetworkRelics.Proc.FireAll(player, relicId, Vector3.new(at.x, at.y, at.z), size)
end

-- The run is over, or the player left: their tells start over.
function Shared.Forget(player: Player?)
	if player then
		toldAt[player] = nil
	else
		table.clear(toldAt)
	end
end

return Shared
