-- The Skull Staff's cast, dealt on SkullStaffCore's numbers: its skulls' hunt is planned as it is cast from the bodies
-- round the aim (SkullStaffCore.Plan), every client is told (Weapons.Skulled) and each bite is dealt on its beat if its
-- body still stands (a boss BOSS_SCALE of it). Every HEAD_EVERY-th cast is the Death's Head (Weapons.DeathsHead): it
-- flies down its line on the cast's clock, chomping each body it closes on once (Weapons.Chomped first, so what it kills
-- is swallowed), and where it stops it bursts into SWARM skulls, planned there and told as a hunt of their own. Bites
-- that come due together are dealt as one figure a caster.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SkullStaffCore = require(ReplicatedStorage.GlobalShared.Core.SkullStaffCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local ServerNetworkWeapons = Network.Server.Weapons

local SkullTune = SkullStaffCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4

-- A bite to come: whose, the gun as they hold it, the body, its blow and when (TimeCore.GameClock).
type TBite = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Body: jecs.Entity<any>,
	Damage: number,
	IsCrit: boolean,
	At: number,
}

-- A Death's Head out: whose, the gun, its cast count, its line, when it was cast, its blow, and every body it has
-- chomped.
type THead = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	Count: number,
	Start: Vector3,
	Way: Vector3,
	Reach: number,
	CastAt: number,
	Damage: number,
	IsCrit: boolean,
	Chomped: { [jecs.Entity<any>]: true },
}

-- Bites dealt together: one figure a caster, its gun and its blow.
type TGroup =
	{ Caster: jecs.Entity<any>, Gun: TData.TGun, Damage: number, IsCrit: boolean, Bodies: { jecs.Entity<any> } }

local Skulls = {}

local bites: { TBite } = {}
local heads: { THead } = {}
-- The damage of the bites on their way to each body, so a hunt leaves a doomed body to them (SkullStaffCore.Plan).
local pending: { [jecs.Entity<any>]: number } = {}
local critRandom = Random.new()

-- Scratch, reused so a cast and a step allocate little: the bodies near a hunt or a head, the hunt as planned and as
-- sent (its beats in thousandths), a frame's bites by figure, a head's chomps, and one body.
local candidates: { jecs.Entity<any> } = {}
local prey: { SkullStaffCore.TPrey } = {}
local preyEntities: { jecs.Entity<any> } = {}
local hunts: { SkullStaffCore.THunt } = {}
local sent: { SkullStaffCore.THunt } = {}
local groups: { TGroup } = {}
local chomped: { jecs.Entity<any> } = {}
local chompedIds: { number } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function wallCast(origin: Vector3, direction: Vector3): number
	local _, distance = sightCast(origin, direction)
	return distance
end

-- Every body that could be reached by a hunt round `centre`, as SkullStaffCore.Plan reads them.
local function gatherPrey(centre: Vector3, gun: TData.TGun, shelter: domes.TDome?)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(centre.X, centre.Z, SkullStaffCore.HuntReach(gun) + MAX_BODY_RADIUS, collect)
	local count = 0
	for _, enemyEntity in candidates do
		if EnemyWorld:has(enemyEntity, Tags.Submerged) or EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if shelter and not domes.Holds(shelter, position) then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		count += 1
		local body = prey[count]
		if not body then
			body = { Id = 0, At = Vector3.zero, IsBoss = false, Left = 0 }
			prey[count] = body
		end
		body.Id = count
		body.At = Vector3.new(position.x, position.y + aim.x, position.z)
		body.IsBoss = EnemyWorld:has(enemyEntity, Tags.Boss)
		body.Left = (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) - (pending[enemyEntity] or 0)
		preyEntities[count] = enemyEntity
	end
	for index = #prey, count + 1, -1 do
		prey[index] = nil
	end
end

-- Plans `skulls` from `from` round `aim` starting at `startAt` (TimeCore.GameClock), lays their bites, and tells every
-- client: `isSwarm` for a Death's Head's burst.
local function hunt(
	caster: jecs.Entity<any>,
	gun: TData.TGun,
	count: number,
	from: Vector3,
	aim: Vector3,
	skulls: number,
	lead: number,
	startAt: number,
	damage: number,
	isCrit: boolean,
	isSwarm: boolean
)
	local shelter = if domes.IsAny() then domes.Around(from) else nil
	gatherPrey(aim, gun, shelter)
	SkullStaffCore.Plan(prey, from, aim, skulls, lead, damage, gun, hunts)

	for index, planned in hunts do
		local out = sent[index]
		if not out then
			out = { Ids = {}, Beats = {} }
			sent[index] = out
		end
		table.clear(out.Ids)
		table.clear(out.Beats)
		for bite, id in planned.Ids do
			local body = prey[id]
			local enemyEntity = preyEntities[id]
			local beat = planned.Beats[bite]
			local blow = damage * (if body.IsBoss then SkullTune.BOSS_SCALE else 1)
			bites[#bites + 1] = {
				Caster = caster,
				Gun = gun,
				Body = enemyEntity,
				Damage = blow,
				IsCrit = isCrit,
				At = startAt + beat,
			}
			pending[enemyEntity] = (pending[enemyEntity] or 0) + blow
			out.Ids[bite] = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0
			out.Beats[bite] = math.clamp(math.round(beat * 1000), 0, 65535)
		end
	end
	for index = #sent, #hunts + 1, -1 do
		sent[index] = nil
	end

	local shooterId = World:get(caster, Components.InstanceId)
	if shooterId then ServerNetworkWeapons.Skulled.FireAll(shooterId, count, from, isSwarm, sent) end
end

-- Cast number `count` of `gun` from the head at `origin` toward `aimPoint`.
function Skulls.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local now = TimeCore.GameClock
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local damage = gun.Damage * (if isCrit then GunsCore.CritMultiplier(gun) else 1)

	if not SkullStaffCore.IsHead(count, gun) then
		hunt(
			casterEntity,
			gun,
			count,
			origin,
			aimPoint,
			SkullTune.SKULLS,
			SkullTune.RELEASE + SkullTune.FAN_SECONDS,
			now,
			damage,
			isCrit,
			false
		)
		return
	end

	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local start, way, reach = SkullStaffCore.HeadLine(origin, aimPoint, fallback, wallCast)
	heads[#heads + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Count = count,
		Start = start,
		Way = way,
		Reach = reach,
		CastAt = now,
		Damage = damage,
		IsCrit = isCrit,
		Chomped = {},
	}
	local shooterId = World:get(casterEntity, Components.InstanceId)
	if shooterId then ServerNetworkWeapons.DeathsHead.FireAll(shooterId, count, start, way, reach) end
end

-- One Death's Head's frame: what it closes its jaws on is chomped; false once it has stopped and burst.
local function stepHead(head: THead, now: number): boolean
	-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to.
	if not World:contains(head.Caster) then return false end
	local age = now - head.CastAt
	local at, along = SkullStaffCore.HeadAt(head.Start, head.Way, head.Reach, age)
	if age >= SkullTune.HEAD_RELEASE then
		local gun = head.Gun
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, SkullStaffCore.HeadRadius(gun) + MAX_BODY_RADIUS, collect)
		table.clear(chomped)
		table.clear(chompedIds)
		for _, enemyEntity in candidates do
			if head.Chomped[enemyEntity] or EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
			if not position or not enemyData then continue end
			local feet = Vector3.new(position.x, position.y, position.z)
			if not SkullStaffCore.InJaws(at, feet, EnemiesCore.AimShape(enemyData).z, gun) then continue end
			head.Chomped[enemyEntity] = true
			chomped[#chomped + 1] = enemyEntity
			chompedIds[#chompedIds + 1] = EnemyWorld:get(enemyEntity, Components.InstanceId) or 0
		end
		if #chomped > 0 then
			local shooterId = World:get(head.Caster, Components.InstanceId)
			if shooterId then ServerNetworkWeapons.Chomped.FireAll(shooterId, head.Count, chompedIds) end
			local chomp = head.Damage * SkullTune.HEAD_SHARE
			for _, enemyEntity in chomped do
				local scale = if EnemyWorld:has(enemyEntity, Tags.Boss) then SkullTune.BOSS_SCALE else 1
				bites[#bites + 1] = {
					Caster = head.Caster,
					Gun = gun,
					Body = enemyEntity,
					Damage = chomp * scale,
					IsCrit = head.IsCrit,
					At = now,
				}
				pending[enemyEntity] = (pending[enemyEntity] or 0) + chomp * scale
			end
		end
	end
	if along < head.Reach then return true end

	-- Stopped: it bursts, its swarm hunting from where it stopped.
	hunt(
		head.Caster,
		head.Gun,
		head.Count,
		at,
		at,
		SkullTune.SWARM,
		SkullTune.FAN_SECONDS,
		now,
		head.Damage,
		head.IsCrit,
		true
	)
	return false
end

-- The bites due now, one figure for each caster, gun and blow.
local function dealBites(now: number)
	local groupCount = 0
	for index = #bites, 1, -1 do
		local bite = bites[index]
		if now < bite.At then continue end
		bites[index] = bites[#bites]
		bites[#bites] = nil
		local left = (pending[bite.Body] or 0) - bite.Damage
		pending[bite.Body] = if left > 1e-3 then left else nil
		-- A caster gone deals nothing; a body already dead is bitten by nothing.
		if not World:contains(bite.Caster) or not EnemyWorld:contains(bite.Body) then continue end
		local found: TGroup? = nil
		for groupIndex = 1, groupCount do
			local group = groups[groupIndex]
			if group.Caster == bite.Caster and group.Damage == bite.Damage and group.IsCrit == bite.IsCrit then
				found = group
				break
			end
		end
		if not found then
			groupCount += 1
			local made = groups[groupCount]
			if not made then
				made = { Caster = bite.Caster, Gun = bite.Gun, Damage = 0, IsCrit = false, Bodies = {} }
				groups[groupCount] = made
			end
			made.Caster, made.Gun, made.Damage, made.IsCrit = bite.Caster, bite.Gun, bite.Damage, bite.IsCrit
			table.clear(made.Bodies)
			found = made
		end
		local group = found :: TGroup
		-- One body bitten twice in one frame (two hunts) takes both blows.
		if table.find(group.Bodies, bite.Body) then
			one[1] = bite.Body
			Hit.Multiple(bite.Caster, bite.Gun, one, bite.Damage, bite.IsCrit)
			continue
		end
		group.Bodies[#group.Bodies + 1] = bite.Body
	end

	for groupIndex = 1, groupCount do
		local group = groups[groupIndex]
		if #group.Bodies > 0 then Hit.Multiple(group.Caster, group.Gun, group.Bodies, group.Damage, group.IsCrit) end
	end
end

function Skulls.Step(now: number, _: number)
	for index = #heads, 1, -1 do
		if stepHead(heads[index], now) then continue end
		heads[index] = heads[#heads]
		heads[#heads] = nil
	end
	if #bites > 0 then dealBites(now) end
end

function Skulls.Clear()
	table.clear(bites)
	table.clear(heads)
	table.clear(pending)
end

return Skulls :: Types.TSpell
