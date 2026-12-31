-- The special melee weapons in the match (TGun.Spell "Special": the Yo-Yo, the Boxing Gloves, the Frying Pan, the Katana,
-- the Vacuum, the Lawn Mower, the Jackhammer, the Scythe). Each one's rule (Core/MeleeRules/<ModelName>) says who is hit,
-- when and how hard; this is the field it is dealt on (MeleeField.TField): the match's bodies, none on another storey nor
-- through a wall, the holder where they stand and face now (strikeStand, as the plain swings), each blow through Hit (a
-- crit rolled once a blow), shoves and hops through EnemyMovementService. The lobby's range hands the same rules its
-- dummies (Lobby's rangeSpecials) and the balance tools their crowds (tools/lune/crowd.luau).
-- A rule's state is one a holder, new each time a weapon is handed over (its first shot), and kept while they hold it: a
-- blade half full of souls waits for its next kill.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local MeleeCore = require(ReplicatedStorage.GlobalShared.Core.MeleeCore)
local MeleeField = require(ReplicatedStorage.GlobalShared.Core.MeleeRules.MeleeField)
local MeleeRules = require(ReplicatedStorage.GlobalShared.Core.MeleeRules)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local strikeStand = require(ServerScriptService.GlobalServer.Utils.strikeStand)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkMelee = NetworkMeta.Server.SpecialMelee
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash

-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
-- A rule is stepped this long after its holder's last shot: past every rule's own business on its way.
local LIVE_SECONDS = 6
-- A shot is taken this much before the last one is home (TRule.Wait), for the jitter between the two clocks.
local WAIT_EARLY = 0.15

type TEntity = jecs.Entity<any>

type THolder = {
	Caster: TEntity,
	Gun: TData.TGun,
	Rule: MeleeRules.TRule,
	State: any,
	Way: Vector3,
	CastAt: number,
	-- The last number its rule told its holder.
	Told: number,
}

local Special = {}

local holders: { [TEntity]: THolder } = {}
local critRandom = Random.new()

-- The holder whose rule runs now, and their head: the field's functions are one set for all.
local current: THolder = nil :: any
local head = Vector3.zero

-- ================================================================ The field

local seen: { MeleeField.TSeen } = {}
local pool: { MeleeField.TSeen } = {}
local candidates: { TEntity } = {}
local one: { TEntity } = table.create(1)
local alive: { TEntity } = {}
local listed: { [TEntity]: true } = {}
local before: { MeleeField.TSeen } = {}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- `into` filled with body `enemyEntity` as it stands now; false when it is dead, gone or no body to hit.
local function look(enemyEntity: TEntity, into: MeleeField.TSeen): boolean
	if not EnemyWorld:contains(enemyEntity) then return false end
	local position, data, health =
		EnemyWorld:get(enemyEntity, Components.Position, Components.Data, Components.CurrentHealth)
	if not position or not data or not health or health <= 0 then return false end
	local aim = EnemiesCore.AimShape(data)
	into.Id = enemyEntity
	into.Feet = Vector3.new(position.x, position.y, position.z)
	into.Chest = Vector3.new(position.x, position.y + aim.x, position.z)
	into.Radius = aim.z
	into.Health = health
	into.MaxHealth = EnemyWorld:get(enemyEntity, Components.MaxHealth) or health
	into.IsBoss = data.IsBoss == true
	return true
end

local function record(index: number): MeleeField.TSeen
	local own = pool[index]
	if not own then
		own = {} :: any
		pool[index] = own
	end
	return own
end

-- Named first: its own functions read it.
local field: MeleeField.TField = nil :: any
field = {
	Now = 0,
	Dt = 0,
	Feet = Vector3.zero,
	Way = -Vector3.zAxis,
	Speed = 0,
	Near = function(at: Vector3, radius: number, isThrough: boolean?): { MeleeField.TSeen }
		table.clear(seen)
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius + MAX_BODY_RADIUS, collect)
		for _, enemyEntity in candidates do
			local own = record(#seen + 1)
			if EnemyWorld:has(enemyEntity, Tags.Submerged) or not look(enemyEntity, own) then continue end
			local dx, dz = own.Feet.X - at.X, own.Feet.Z - at.Z
			local far = radius + own.Radius
			if dx * dx + dz * dz > far * far then continue end
			if math.abs(own.Feet.Y - field.Feet.Y) > MeleeCore.Tune.HEIGHT then continue end
			if not isThrough then
				local toChest = own.Chest - head
				local wall, distance = sightCast(head, toChest)
				if wall and distance < toChest.Magnitude - own.Radius - 0.5 then continue end
			end
			seen[#seen + 1] = own
		end
		return seen
	end,
	Find = function(id: any): MeleeField.TSeen?
		local own = {} :: any
		return if look(id, own) then own else nil
	end,
	Deal = function(ids: { any }, damage: number, died: { MeleeField.TSeen }?)
		table.clear(alive)
		table.clear(listed)
		-- One struck twice in one blow (two sprays of a pan) is dealt twice, never listed twice: it would die, and pay, twice.
		local again: { any }? = nil
		for _, id in ids do
			if listed[id] then
				again = again or {}
				table.insert(again :: { any }, id)
				continue
			end
			listed[id] = true
			local own = before[#alive + 1]
			if not own then
				own = {} :: any
				before[#alive + 1] = own
			end
			if look(id, own) then alive[#alive + 1] = id end
		end
		if #alive == 0 or damage <= 0 then return end
		local gun = current.Gun
		local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
		-- Hit.Multiple may be handed the list to keep: never the scratch.
		local struck = table.clone(alive)
		Hit.Multiple(current.Caster, gun, struck, damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1), isCrit)
		if died then
			for index, enemyEntity in struck do
				if
					EnemyWorld:contains(enemyEntity)
					and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
				then
					continue
				end
				died[#died + 1] = table.clone(before[index])
			end
		end
		if again then field.Deal(again, damage, died) end
	end,
	Push = function(id: any, way: Vector3, studs: number)
		if not EnemyWorld:contains(id) then return end
		one[1] = id
		EnemyMovementService.Push(one, way, studs)
	end,
	Hop = function(id: any, speed: number)
		if not EnemyWorld:contains(id) then return end
		one[1] = id
		EnemyMovementService.Toss(one, speed)
	end,
	Tell = function(code: number, value: number, spot: Vector3?)
		current.Told = value
		local instanceId = World:get(current.Caster, Components.InstanceId)
		if instanceId then ServerNetworkMelee.Told.FireAll(instanceId, code, value, spot) end
	end,
}

-- The field set on `holder` as they stand now; false when they are gone.
local function stand(holder: THolder, now: number, dt: number): boolean
	if not World:contains(holder.Caster) then return false end
	local root = World:get(holder.Caster, Components.HumanoidRootPart)
	if not root then return false end
	current = holder
	field.Now, field.Dt = now, dt
	field.Feet, field.Way, head = strikeStand(root, holder.Way)
	holder.Way = field.Way
	local velocity = root.AssemblyLinearVelocity
	local speed = Vector3.new(velocity.X, 0, velocity.Z).Magnitude
	field.Speed = if speed == speed then speed else 0
	return true
end

-- ================================================================ The spell

function Special.Cast(
	casterEntity: TEntity,
	gun: TData.TGun,
	_origin: Vector3,
	aimPoint: Vector3,
	count: number,
	isAsked: boolean?
)
	local rule = MeleeRules.Of(gun)
	if not rule then return end
	local now = TimeCore.GameClock
	local holder = holders[casterEntity]
	if not holder or holder.Gun.Id ~= gun.Id or count == 1 then
		holder = {
			Caster = casterEntity,
			Gun = gun,
			Rule = rule,
			State = rule.New(gun),
			Way = -Vector3.zAxis,
			CastAt = -math.huge,
			Told = 0,
		}
		holders[casterEntity] = holder
	end
	local wait = if rule.Wait then rule.Wait(gun) else 0
	if now < holder.CastAt + wait - WAIT_EARLY then return end
	-- As its holder has it now: a card taken since the last shot is on it.
	holder.Gun = gun
	if not stand(holder, now, 0) then return end
	holder.CastAt = now
	-- The big move is granted by what the rule itself last told, never on the client's word alone.
	local asked = isAsked == true and rule.Asks ~= nil and rule.Asks(gun, holder.Told)
	rule.Cast(holder.State, field, gun, {
		Count = count,
		Kind = rule.Pick(gun, count, asked),
		Aim = aimPoint,
		IsAsked = asked,
	})
end

function Special.Step(now: number, dt: number)
	for caster, holder in holders do
		if not World:contains(caster) then
			holders[caster] = nil
			continue
		end
		if now - holder.CastAt > LIVE_SECONDS then continue end
		if stand(holder, now, dt) then holder.Rule.Step(holder.State, field, holder.Gun) end
	end
end

function Special.Clear()
	table.clear(holders)
end

return Special :: Types.TSpell
