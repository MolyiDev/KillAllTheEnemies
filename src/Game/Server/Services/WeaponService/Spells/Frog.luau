-- The Frog Launcher's shot, dealt on FrogCore's numbers: its hops are planned as it is fired from the bodies round the
-- aim (FrogCore.Plan), every client is told (Weapons.Frogged) and each landing is dealt on its beat round where its body
-- is then (where it was planned, once that body has died): a squash on the body landed on, a splash on the rest, the
-- survivors shoved out of it. A boss takes BOSS_SCALE of each blow and is never shoved.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local Network = require(ServerScriptService.GlobalServer.Network)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local FrogCore = require(ReplicatedStorage.GlobalShared.Core.FrogCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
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

local FrogTune = FrogCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
local UP = Vector3.yAxis
local aimShape = EnemiesCore.AimShape

-- A landing to come: its body (nil: the floor), where it was planned, its beat (TimeCore.GameClock), the way the toad
-- goes on from it (the body landed on is shoved that way), and the blows it was planned to deal by body, given back to
-- `pending` as it lands whether or not they reach (a body that walked out of a splash is not doomed for good).
type TLanding = {
	Body: jecs.Entity<any>?,
	At: Vector3,
	DueAt: number,
	Way: Vector3,
	Planned: { [jecs.Entity<any>]: number },
}

-- A toad out: whose, the gun as they hold it, whether it is the bullfrog, its landings still to come and its blows.
type TFrog = {
	Caster: jecs.Entity<any>,
	Gun: TData.TGun,
	IsBull: boolean,
	Landings: { TLanding },
	Next: number,
	IsCrit: boolean,
	CritScale: number,
}

local Frog = {}

local frogs: { TFrog } = {}
-- The damage of the landings on their way to each body, so a plan leaves a doomed body to them.
local pending: { [jecs.Entity<any>]: number } = {}
local critRandom = Random.new()

-- Scratch, reused so a shot and a step allocate little.
local candidates: { jecs.Entity<any> } = {}
local prey: { FrogCore.TPrey } = {}
local preyEntities: { jecs.Entity<any> } = {}
local plan: FrogCore.TPlan = {
	Start = Vector3.zero,
	Landings = {},
	PlopAt = Vector3.zero,
	PlopBeat = 0,
	IsBull = false,
}
local sent: { { Id: number, At: Vector3, Beat: number } } = {}
local squashed: { jecs.Entity<any> } = table.create(1)
local splashed: { jecs.Entity<any> } = {}
local bosses: { jecs.Entity<any> } = {}
local one: { jecs.Entity<any> } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- The floor under (x, z) near `nearY`.
local function floorAt(x: number, z: number, nearY: number): number?
	local from = Vector3.new(x, nearY + FrogTune.FLOOR_SEARCH * 0.5, z)
	local result = sightCast(from, -UP * FrogTune.FLOOR_SEARCH * 1.5)
	return if result then result.Position.Y else nil
end

-- Every body a plan round `aim` could land on, as FrogCore.Plan reads them.
local function gatherPrey(aim: Vector3, gun: TData.TGun, shelter: domes.TDome?)
	table.clear(candidates)
	-- As far as its hops can take it from the aim.
	local reach = (FrogTune.FIRST_REACH + FrogTune.HOP_REACH * (FrogTune.HOPS - 1)) * (gun.AreaScale or 1)
	EnemiesSpatialHash:QueryRadiusAsPoints(aim.X, aim.Z, reach + MAX_BODY_RADIUS, collect)
	local count = 0
	for _, enemyEntity in candidates do
		if EnemyWorld:has(enemyEntity, Tags.Submerged) or EnemyWorld:has(enemyEntity, Tags.Scenery) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if shelter and not domes.Holds(shelter, position) then continue end
		local aimed = aimShape(enemyData)
		count += 1
		local body = prey[count]
		if not body then
			body = { Id = 0, At = Vector3.zero, Height = 0, Radius = 0, IsBoss = false, Left = 0 }
			prey[count] = body
		end
		body.Id = count
		body.At = Vector3.new(position.x, position.y, position.z)
		body.Height = aimed.y
		body.Radius = aimed.z
		body.IsBoss = EnemyWorld:has(enemyEntity, Tags.Boss)
		body.Left = (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) - (pending[enemyEntity] or 0)
		preyEntities[count] = enemyEntity
	end
	for index = #prey, count + 1, -1 do
		prey[index] = nil
		preyEntities[index] = nil
	end
end

-- Shot number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Frog.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local now = TimeCore.GameClock
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local critScale = if isCrit then GunsCore.CritMultiplier(gun) else 1

	-- Never further than the gun reaches.
	local flat = Vector3.new(aimPoint.X - origin.X, 0, aimPoint.Z - origin.Z)
	if flat.Magnitude > gun.Range then
		aimPoint = Vector3.new(origin.X, aimPoint.Y, origin.Z) + flat.Unit * gun.Range
	end

	local shelter = if domes.IsAny() then domes.Around(origin) else nil
	gatherPrey(aimPoint, gun, shelter)
	-- Planned with the crit's blows, so a doomed body is not landed on twice.
	FrogCore.Plan(prey, origin, aimPoint, count, gun, floorAt, plan, critScale)
	if shelter then
		for _, landing in plan.Landings do
			landing.At = domes.ClipTo(shelter, origin, landing.At, 0.5) :: any
		end
	end

	local radius, squash, splash = FrogCore.Splash(gun, plan.IsBull)
	local landings: { TLanding } = table.create(#plan.Landings)
	local last = plan.Start
	for index, landing in plan.Landings do
		local body = if landing.Id > 0 then preyEntities[landing.Id] else nil
		local way = Vector3.new(landing.At.X - last.X, 0, landing.At.Z - last.Z)
		last = landing.At
		-- What it is planned to deal, so the next shot's plan leaves a doomed body to it (the prey as gathered).
		local planned: { [jecs.Entity<any>]: number } = {}
		for preyIndex, preyBody in prey do
			local blow = if preyBody.Id == landing.Id
				then squash
				elseif FrogCore.Within(landing.At, radius, preyBody.At, preyBody.Radius) then splash
				else 0
			if blow == 0 then continue end
			local entity = preyEntities[preyIndex]
			local amount = blow * critScale * (if preyBody.IsBoss then FrogTune.BOSS_SCALE else 1)
			planned[entity] = amount
			pending[entity] = (pending[entity] or 0) + amount
		end
		landings[index] = {
			Body = body,
			At = landing.At,
			DueAt = now + landing.Beat,
			Way = if way.Magnitude > 1e-3 then way.Unit else Vector3.new(0, 0, -1),
			Planned = planned,
		}

		local out = sent[index]
		if not out then
			out = { Id = 0, At = Vector3.zero, Beat = 0 }
			sent[index] = out
		end
		out.Id = if body then EnemyWorld:get(body, Components.InstanceId) or 0 else 0
		out.At = landing.At
		out.Beat = math.clamp(math.round(landing.Beat * 1000), 0, 65535)
	end
	for index = #sent, #plan.Landings + 1, -1 do
		sent[index] = nil
	end

	frogs[#frogs + 1] = {
		Caster = casterEntity,
		Gun = gun,
		IsBull = plan.IsBull,
		Landings = landings,
		Next = 1,
		IsCrit = isCrit,
		CritScale = critScale,
	}

	local shooterId = World:get(casterEntity, Components.InstanceId)
	if not shooterId then return end
	ServerNetworkWeapons.Frogged.FireAll(
		shooterId,
		count,
		plan.Start,
		sent,
		plan.PlopAt,
		math.clamp(math.round(plan.PlopBeat * 1000), 0, 65535)
	)
end

local function isLiving(enemyEntity: jecs.Entity<any>): boolean
	return EnemyWorld:contains(enemyEntity) and (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) > 0
end

-- Deals `damage` to the bodies in `list`, a boss BOSS_SCALE of it.
local function deal(frog: TFrog, list: { jecs.Entity<any> }, damage: number)
	if #list == 0 then return end
	table.clear(bosses)
	local kept = 0
	for _, enemyEntity in list do
		if EnemyWorld:has(enemyEntity, Tags.Boss) then
			bosses[#bosses + 1] = enemyEntity
		else
			kept += 1
			list[kept] = enemyEntity
		end
	end
	for index = kept + 1, #list do
		list[index] = nil
	end
	if #list > 0 then Hit.Multiple(frog.Caster, frog.Gun, list, damage, frog.IsCrit) end
	if #bosses > 0 then Hit.Multiple(frog.Caster, frog.Gun, bosses, damage * FrogTune.BOSS_SCALE, frog.IsCrit) end
end

-- The blows `landing` was planned to deal, no longer on their way.
local function release(landing: TLanding)
	for enemyEntity, amount in landing.Planned do
		local left = (pending[enemyEntity] or 0) - amount
		pending[enemyEntity] = if left > 1e-3 then left else nil
	end
end

-- One landing: its body squashed, every body round it splashed, the survivors shoved out.
local function land(frog: TFrog, landing: TLanding)
	local gun = frog.Gun
	local body = landing.Body
	local at = landing.At
	-- Where its body is now: the toad followed it.
	if body and isLiving(body) then
		local position = EnemyWorld:get(body, Components.Position)
		local enemyData = EnemyWorld:get(body, Components.Data)
		if position and enemyData then at = Vector3.new(position.x, position.y + aimShape(enemyData).y, position.z) end
	end
	local radius, squash, splash = FrogCore.Splash(gun, frog.IsBull)

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, radius + FrogTune.GRACE + MAX_BODY_RADIUS, collect)
	table.clear(splashed)
	table.clear(squashed)
	for _, enemyEntity in candidates do
		if EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		if enemyEntity == body then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		local feet = Vector3.new(position.x, position.y, position.z)
		if not FrogCore.Within(at, radius, feet, aimShape(enemyData).z) then continue end
		splashed[#splashed + 1] = enemyEntity
	end
	if body and isLiving(body) then squashed[1] = body end
	release(landing)

	deal(frog, squashed, squash * frog.CritScale)
	deal(frog, splashed, splash * frog.CritScale)

	-- The survivors out of the splash; the body landed on down the way the toad goes on.
	if not gun.Knockback then return end
	for _, enemyEntity in splashed do
		if not isLiving(enemyEntity) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position then continue end
		local out = Vector3.new(position.x - at.X, 0, position.z - at.Z)
		local distance = out.Magnitude
		local direction = if distance > 0.3 then out / distance else landing.Way
		one[1] = enemyEntity
		EnemyMovementService.Push(one, direction, FrogCore.Shove(gun, frog.IsBull, distance, radius))
	end
	if body and isLiving(body) and not EnemyWorld:has(body, Tags.Boss) then
		one[1] = body
		EnemyMovementService.Push(one, landing.Way, FrogCore.Shove(gun, frog.IsBull, radius, radius))
	end
end

function Frog.Step(now: number, _: number)
	if #frogs == 0 then return end
	for index = #frogs, 1, -1 do
		local frog = frogs[index]
		-- A caster gone deals nothing: its kills have nobody to go to.
		if not World:contains(frog.Caster) then
			for landingIndex = frog.Next, #frog.Landings do
				release(frog.Landings[landingIndex])
			end
			frogs[index] = frogs[#frogs]
			frogs[#frogs] = nil
			continue
		end
		while frog.Next <= #frog.Landings and now >= frog.Landings[frog.Next].DueAt do
			land(frog, frog.Landings[frog.Next])
			frog.Next += 1
		end
		if frog.Next <= #frog.Landings then continue end
		frogs[index] = frogs[#frogs]
		frogs[#frogs] = nil
	end
end

function Frog.Clear()
	table.clear(frogs)
	table.clear(pending)
end

return Frog :: Types.TSpell
