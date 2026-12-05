-- The Spatula's swing, dealt on SpatulaCore's numbers: a smack on the nearest bodies in the sector in front of its
-- holder, the survivors shoved away, and every body it kills batted away to bowl over what it flies through (each one
-- it bowls over that dies batted on in turn, a pin at a time); every FLIP_EVERY-th swing the flip, wider and harder,
-- its kills thrown high to land in a burst. Damage is DamageMultiple; a shove is EnemyMovementService.Push. A boss takes the
-- blows and is never batted (it falls on its own clip). The clients draw the same flights (spatulaFx, launches): a
-- flight is worked out from the body's feet and its way, which both sides know.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local jecs = require(ReplicatedStorage.Packages.jecs)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local SpatulaCore = require(ReplicatedStorage.GlobalShared.Core.SpatulaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local sightCast = require(ReplicatedStorage.GlobalShared.Utils.sightCast)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local TData = require(ReplicatedStorage.Types.TData)
local Hit = require(script.Parent.Parent.Hit)
local Types = require(script.Parent.Parent.Types)

local SpatulaTune = SpatulaCore.Tune
local GunsTune = GunsCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
-- How a struck body goes on (deal): away from a point (the holder, a landing), or bent off a flying body's way.
local AWAY, DEFLECT = 1, 2

local Tune = table.freeze({
	-- The widest body's half width, so a body whose middle is just outside the reach is still looked at.
	MAX_BODY_RADIUS = 4,
	-- A body this far above or below the holder's feet is on another floor: no swing reaches it.
	SWING_RISE = 7,
	-- A body this far above or below where a flying one left is not in its way.
	BOWL_RISE = 6,
	-- A flight is swept in steps of at most this many studs, so a slow frame does not jump it past a body.
	SWEEP_STEP = 1.5,
	-- The holder's feet under the head the shot leaves from (WeaponService's origin).
	FEET_UNDER_EYE = 3 + GunsTune.EYE_HEIGHT,
})

-- A body in flight (SpatulaCore.TFlight) on the game clock: who batted it, its swing's damage figure and gun (whose
-- reaches and shoves the whole chain keeps), which generation of the chain it is (1 batted by the swing), and the
-- bodies it has bowled over.
type TFlying = {
	Caster: jecs.Entity<any>,
	Damage: number,
	Swing: TData.TGun,
	Flight: SpatulaCore.TFlight,
	LeftAt: number,
	-- Seconds into the flight it was swept to.
	SweptTo: number,
	Generation: number,
	IsFlip: boolean,
	Struck: { [jecs.Entity<any>]: true },
}

-- One blow as deal hands it out, a scratch record each caller fills (no table and no closure a blow: a sweep deals
-- every frame of a flight): who strikes, the damage it lands and the swing's figure (what a batted body's own bowling
-- is a share of) and gun (Swing: what its batted bodies' reaches follow), whether it is a crit, how far a survivor is
-- shoved, which way the struck go (Kind: AWAY from From, along Way when on top of it, or DEFLECTed off Way by a body
-- flying at From), the chain's generation of what it bats, and whether it is a flip's.
type TBlow = {
	Caster: jecs.Entity<any>,
	Swing: TData.TGun,
	Damage: number,
	Figure: number,
	IsCrit: boolean,
	Shove: number,
	Kind: number,
	From: Vector3,
	Way: Vector3,
	Generation: number,
	IsFlip: boolean,
}

local Smack = {}

local flying: { TFlying } = {}
local critRandom = Random.new()

-- Scratch for one swing, one sweep or one burst: the bodies near it, those it strikes, and their feet before the blow.
local candidates: { jecs.Entity<any> } = {}
local struck: { jecs.Entity<any> } = {}
local feetOf: { [jecs.Entity<any>]: Vector3 } = {}
local one: { jecs.Entity<any> } = table.create(1)
-- Each swung-at body's flat distance squared from the holder, to keep the nearest.
local distanceOf: { [jecs.Entity<any>]: number } = {}
local blow: TBlow = {
	Caster = nil :: any,
	Swing = nil :: any,
	Damage = 0,
	Figure = 0,
	IsCrit = false,
	Shove = 0,
	Kind = AWAY,
	From = Vector3.zero,
	Way = Vector3.zAxis,
	Generation = 1,
	IsFlip = false,
}

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

local function nearer(a: jecs.Entity<any>, b: jecs.Entity<any>): boolean
	return distanceOf[a] < distanceOf[b]
end

local function isDead(enemyEntity: jecs.Entity<any>): boolean
	if not EnemyWorld:contains(enemyEntity) then return true end
	return (EnemyWorld:get(enemyEntity, Components.CurrentHealth) or 0) <= 0
end

local function isBoss(enemyEntity: jecs.Entity<any>): boolean
	local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
	return enemyData ~= nil and enemyData.IsBoss == true
end

-- A body `blow` killed with its feet at `feet`, batted off along `way`.
local function bat(feet: Vector3, way: Vector3)
	flying[#flying + 1] = {
		Caster = blow.Caster,
		Damage = blow.Figure,
		Swing = blow.Swing,
		Flight = SpatulaCore.Bat(feet, way, blow.IsFlip),
		LeftAt = TimeCore.GameClock,
		SweptTo = 0,
		Generation = blow.Generation,
		IsFlip = blow.IsFlip,
		Struck = {},
	}
end

-- `struck`'s bodies take `blow` (their feet in `feetOf`, read before it): each dead one is batted on, each living one
-- shoved, the way the blow's Kind gives it.
local function deal()
	if #struck == 0 then return end
	-- The swing's own blow lays its gun's marks; what a batted body deals after it lays none.
	if blow.Generation == 1 then
		Hit.Multiple(blow.Caster, blow.Swing, struck, blow.Damage, blow.IsCrit)
	else
		EnemiesService.DamageMultiple(blow.Caster, struck, blow.Damage, blow.IsCrit)
	end
	local from, way = blow.From, blow.Way
	local isAway = blow.Kind == AWAY
	for _, enemyEntity in struck do
		local feet = feetOf[enemyEntity]
		if not feet then continue end
		local away = if isAway then SpatulaCore.Away(from, feet, way) else SpatulaCore.Deflect(way, from, feet)
		if isDead(enemyEntity) then
			-- Only a flight that bowls is the server's: the clients throw every body the chain kills.
			if not isBoss(enemyEntity) and blow.Generation <= SpatulaTune.BOWL_GENERATIONS then bat(feet, away) end
		elseif blow.Shove > 0 then
			one[1] = enemyEntity
			EnemyMovementService.Push(one, away, blow.Shove)
		end
	end
	table.clear(struck)
	table.clear(feetOf)
end

-- `blow` filled for what a flying body `spell` deals (a bowl or a landing): `share` of its swing's figure, shoved
-- along the chain, `kind` of way from `from`.
local function setChainBlow(spell: TFlying, share: number, kind: number, from: Vector3)
	local _, shove = SpatulaCore.Bowl(spell.Swing)
	blow.Caster = spell.Caster
	blow.Swing = spell.Swing
	blow.Damage = spell.Damage * share
	blow.Figure = spell.Damage
	blow.IsCrit = false
	blow.Shove = shove
	blow.Kind = kind
	blow.From = from
	blow.Way = spell.Flight.Way
	blow.Generation = spell.Generation + 1
	blow.IsFlip = false
end

-- Swing number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Smack.Cast(casterEntity: jecs.Entity<any>, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local root = World:get(casterEntity, Components.HumanoidRootPart)
	local fallback = if root then root.CFrame.LookVector else Vector3.new(0, 0, -1)
	local holder = origin - Vector3.yAxis * Tune.FEET_UNDER_EYE
	local way = SpatulaCore.Away(origin, aimPoint, fallback)
	local isFlip = SpatulaCore.IsFlip(count, gun)
	local reach, cosHalf, most = SpatulaCore.Sector(count, gun)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	local figure = gun.Damage * (if isFlip then SpatulaTune.FLIP_SCALE else 1)
	local damage = figure * (if isCrit then GunsCore.CritMultiplier(gun) else 1)

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(origin.X, origin.Z, reach + Tune.MAX_BODY_RADIUS, collect)
	table.clear(struck)
	table.clear(feetOf)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData then continue end
		if math.abs(position.y - holder.Y) > Tune.SWING_RISE then continue end
		local aim = EnemiesCore.AimShape(enemyData)
		local dx, dz = position.x - origin.X, position.z - origin.Z
		if not SpatulaCore.InSector(dx, dz, aim.z, way.X, way.Z, reach, cosHalf) then continue end
		-- No smack through a wall: the body's chest is in sight of the head.
		local chest = Vector3.new(position.x, position.y + aim.x, position.z)
		local toChest = chest - origin
		local wall, distance = sightCast(origin, toChest)
		if wall and distance < toChest.Magnitude - aim.z - 0.5 then continue end
		struck[#struck + 1] = enemyEntity
		feetOf[enemyEntity] = Vector3.new(position.x, position.y, position.z)
		distanceOf[enemyEntity] = dx * dx + dz * dz
	end

	-- The nearest `most` of them: the blade meets those, the crowd behind is the batted bodies' to bowl over.
	if #struck > most then
		table.sort(struck, nearer)
		for index = #struck, most + 1, -1 do
			feetOf[struck[index]] = nil
			struck[index] = nil
		end
	end
	table.clear(distanceOf)

	blow.Caster = casterEntity
	blow.Swing = gun
	blow.Damage = damage
	blow.Figure = figure
	blow.IsCrit = isCrit
	blow.Shove = if isFlip then SpatulaCore.FlipShove(gun) else gun.Knockback or 0
	blow.Kind = AWAY
	blow.From = holder
	blow.Way = way
	blow.Generation = 1
	blow.IsFlip = isFlip
	deal()
end

-- A flip's body coming down: everything within its LAND_RADIUS of where it lands takes its share, and what dies is
-- batted away from it.
local function landBurst(spell: TFlying)
	local flight = spell.Flight
	local at = SpatulaCore.At(flight, flight.Seconds)
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(at.X, at.Z, SpatulaCore.LandRadius(spell.Swing), collect)
	for _, enemyEntity in candidates do
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		if not position or math.abs(position.y - (at.Y - SpatulaTune.BAT_HEIGHT)) > Tune.BOWL_RISE then continue end
		struck[#struck + 1] = enemyEntity
		feetOf[enemyEntity] = Vector3.new(position.x, position.y, position.z)
	end

	if #struck == 0 then return end
	setChainBlow(spell, SpatulaTune.LAND_SHARE, AWAY, at)
	deal()
end

-- A low flight swept from where it was last frame to `t` seconds in: every body near its line, under it, not yet
-- struck by it.
local function sweep(spell: TFlying, t: number)
	local flight = spell.Flight
	local from = spell.SweptTo
	local steps = math.max(1, math.ceil((t - from) * flight.Speed / Tune.SWEEP_STEP))
	local floorY = flight.From.Y - SpatulaTune.BAT_HEIGHT
	local bowlRadius = SpatulaCore.Bowl(spell.Swing)
	for index = 1, steps do
		local at = from + (t - from) * index / steps
		if SpatulaCore.Height(flight, at) > SpatulaTune.BOWL_HEIGHT then continue end
		local point = SpatulaCore.At(flight, at)
		table.clear(candidates)
		EnemiesSpatialHash:QueryRadiusAsPoints(point.X, point.Z, bowlRadius, collect)
		for _, enemyEntity in candidates do
			if spell.Struck[enemyEntity] then continue end
			local position = EnemyWorld:get(enemyEntity, Components.Position)
			if not position or math.abs(position.y - floorY) > Tune.BOWL_RISE then continue end
			spell.Struck[enemyEntity] = true
			struck[#struck + 1] = enemyEntity
			feetOf[enemyEntity] = Vector3.new(position.x, position.y, position.z)
		end
	end
	spell.SweptTo = t
	if #struck == 0 then return end

	setChainBlow(spell, SpatulaTune.BOWL_SHARE, DEFLECT, SpatulaCore.At(flight, t))
	deal()
end

-- One flight's frame; false once it has landed.
local function stepFlight(spell: TFlying, now: number): boolean
	if not World:contains(spell.Caster) then return false end
	local flight = spell.Flight
	local t = math.min(now - spell.LeftAt, flight.Seconds)
	if spell.IsFlip then
		if t < flight.Seconds then return true end
		landBurst(spell)
		return false
	end
	if spell.Generation <= SpatulaTune.BOWL_GENERATIONS then sweep(spell, t) end
	return t < flight.Seconds
end

function Smack.Step(now: number, _: number)
	if #flying == 0 then return end
	-- Backwards: a flight's kills add flights at the end, which start next frame.
	for index = #flying, 1, -1 do
		if stepFlight(flying[index], now) then continue end
		flying[index] = flying[#flying]
		flying[#flying] = nil
	end
end

function Smack.Clear()
	table.clear(flying)
end

return Smack :: Types.TSpell
