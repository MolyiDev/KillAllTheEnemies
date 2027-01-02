-- The Giant Hands' shot in the match, dealt on GiantHandsCore's plan: the ground it comes out of is found as it is fired
-- (Ground, on the arena), every client is told it (NetworkClasses' GiantHands), and each blow of the plan is dealt on its
-- second on everything that stands in it then, once a body a second (one Hit a blow, a crit as a gun's; a boss BOSS_SCALE of
-- it). What a blow leaves standing is hopped and shoved out of it or in, the Clap's two hands sweep what is between them in
-- just before they meet, and its ring runs out over the rest and throws them back. A body under the floor is in no blow.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkClasses = require(ServerScriptService.GlobalServer.NetworkClasses)
local EnemyMovementService = require(script.Parent.Parent.Parent.EnemyMovementService)
local GiantHandsCore = require(ReplicatedStorage.GlobalShared.Core.GiantHandsCore)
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

local ServerNetworkHands = NetworkClasses.Server.GiantHands
local HandsTune = GiantHandsCore.Tune
local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local aimShape = EnemiesCore.AimShape
local inBlow = GiantHandsCore.InBlow
local inRing = GiantHandsCore.InRing
-- The widest body's half width: the spatial hash keeps a body by its middle.
local MAX_BODY_RADIUS = 4
-- A long body is hit by its pieces, wherever its feet are.
local PiecedQuery =
	EnemyWorld:query(Components.Position, Components.Yaw, Components.AimPieces):without(Tags.Submerged):cached()

type TEntity = jecs.Entity<any>

-- A shot out: `Next` is the first of its plan's blows still to come. `Shelter`: the sealed dome its caster stood in.
type THand = {
	Caster: TEntity,
	Gun: TData.TGun,
	Plan: GiantHandsCore.TPlan,
	CastAt: number,
	Next: number,
	HasSwept: boolean,
	-- Whom its two hands met on, and the ring has come to since.
	Met: { [TEntity]: true }?,
	IsCrit: boolean,
	CritScale: number,
	Shelter: domes.TDome?,
}

local Hands = {}

local hands: { THand } = {}
local critRandom = Random.new()

-- Scratch for one blow: the bodies near it, those it takes and the bosses among them.
local candidates: { TEntity } = {}
local takenNow: { [TEntity]: true } = {}
local struck: { TEntity } = {}
local bosses: { TEntity } = {}
local one: { TEntity } = table.create(1)

local function collect(enemyEntity: any)
	candidates[#candidates + 1] = enemyEntity
end

-- Shot number `count` of `gun`, from the head at `origin` toward `aimPoint`.
function Hands.Cast(casterEntity: TEntity, gun: TData.TGun, origin: Vector3, aimPoint: Vector3, count: number)
	local floor, way, spots = GiantHandsCore.Ground(gun, count, origin, aimPoint, sightCast)
	local isCrit = critRandom:NextNumber() < GunsCore.CritChance(gun)
	hands[#hands + 1] = {
		Caster = casterEntity,
		Gun = gun,
		Plan = GiantHandsCore.Plan(gun, count, floor, way, spots),
		CastAt = TimeCore.GameClock,
		Next = 1,
		HasSwept = false,
		IsCrit = isCrit,
		CritScale = if isCrit then GunsCore.CritMultiplier(gun) else 1,
		Shelter = if domes.IsAny() then domes.Around(origin) else nil,
	}

	local shooterId = World:get(casterEntity, Components.InstanceId)
	if shooterId then ServerNetworkHands.Raised.FireAll(shooterId, count, floor, way, spots) end
end

-- One blow takes `enemyEntity`.
local function take(enemyEntity: TEntity, taken: { [TEntity]: true })
	taken[enemyEntity] = true
	local list = if EnemyWorld:has(enemyEntity, Tags.Boss) then bosses else struck
	list[#list + 1] = enemyEntity
end

-- Adds to `struck` and `bosses` every body standing in `blow`, or that the front of `ring` has come to `front` studs out,
-- but those in `taken`, and to `taken` too.
local function gather(
	blow: GiantHandsCore.TBlow?,
	ring: GiantHandsCore.TRing?,
	front: number,
	taken: { [TEntity]: true }
)
	local center = if blow then blow.Center else (ring :: GiantHandsCore.TRing).Center
	local reach = if blow then GiantHandsCore.Reach(blow) else front + HandsTune.GRACE

	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(center.X, center.Z, reach + MAX_BODY_RADIUS, collect)
	for _, enemyEntity in candidates do
		if taken[enemyEntity] or EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		local position = EnemyWorld:get(enemyEntity, Components.Position)
		local enemyData = EnemyWorld:get(enemyEntity, Components.Data)
		if not position or not enemyData or enemyData.AimPieces then continue end
		local shape = aimShape(enemyData)
		local isIn = if blow
			then inBlow(blow, position.x, position.y, position.z, shape.z, shape.y)
			else inRing(ring :: GiantHandsCore.TRing, front, position.x, position.y, position.z, shape.z, shape.y)
		if isIn then take(enemyEntity, taken) end
	end

	for enemyEntity, position, yaw, pieces in PiecedQuery do
		if taken[enemyEntity] then continue end
		local aheadX, aheadZ = math.sin(yaw), math.cos(yaw)
		for _, piece in pieces do
			local left = piece.Left or 0
			local x = position.x + aheadX * piece.Ahead + aheadZ * left
			local z = position.z + aheadZ * piece.Ahead - aheadX * left
			local y = position.y + piece.Bottom
			local isIn = if blow
				then inBlow(blow, x, y, z, piece.Radius, piece.Height)
				else inRing(ring :: GiantHandsCore.TRing, front, x, y, z, piece.Radius, piece.Height)
			if not isIn then continue end
			take(enemyEntity, taken)
			break
		end
	end
end

-- Where a body still standing is, nil for one dead or gone, or out of the dome its caster stood in.
local function standingAt(hand: THand, enemyEntity: TEntity): vector?
	local position = if EnemyWorld:contains(enemyEntity) then EnemyWorld:get(enemyEntity, Components.Position) else nil
	if not position then return nil end
	local shelter = hand.Shelter
	return if shelter and not domes.Holds(shelter, position) then nil else position
end

-- What `blow` left standing of `struck`: hopped, and shoved straight out of its middle, or in to it and no further.
local function throwBack(hand: THand, blow: GiantHandsCore.TBlow)
	local studs = (hand.Gun.Knockback or 0) * blow.Shove
	if studs == 0 and blow.Toss <= 0 then return end
	for _, enemyEntity in struck do
		local position = standingAt(hand, enemyEntity)
		if not position then continue end
		one[1] = enemyEntity
		if blow.Toss > 0 then EnemyMovementService.Toss(one, blow.Toss) end
		local out = Vector3.new(position.x - blow.Center.X, 0, position.z - blow.Center.Z)
		local distance = out.Magnitude
		if studs > 0 then
			EnemyMovementService.Push(one, if distance > 0.3 then out else hand.Plan.Way, studs)
		elseif studs < 0 and distance > 0.3 then
			EnemyMovementService.Push(one, -out, math.min(-studs, distance))
		end
	end
end

-- Everything between the two hands goes in with them.
local function sweep(hand: THand)
	local meet = hand.Plan.Blows[#hand.Plan.Blows]
	table.clear(candidates)
	EnemiesSpatialHash:QueryRadiusAsPoints(meet.Center.X, meet.Center.Z, GiantHandsCore.Reach(meet), collect)
	for _, enemyEntity in candidates do
		local position = standingAt(hand, enemyEntity)
		if not position or EnemyWorld:has(enemyEntity, Tags.Submerged) then continue end
		local way, studs = GiantHandsCore.Swept(hand.Plan, position.x, position.y, position.z, 0)
		if not way then continue end
		one[1] = enemyEntity
		EnemyMovementService.Push(one, way, studs)
	end
end

-- `struck` and `bosses` take `share` of the gun's damage.
local function deal(hand: THand, share: number)
	local damage = hand.Gun.Damage * share * hand.CritScale
	if #bosses > 0 then Hit.Multiple(hand.Caster, hand.Gun, bosses, damage * HandsTune.BOSS_SCALE, hand.IsCrit) end
	if #struck > 0 then Hit.Multiple(hand.Caster, hand.Gun, struck, damage, hand.IsCrit) end
end

-- The blows of `hand`'s next second: a body in two of them takes one.
local function strike(hand: THand)
	local blows = hand.Plan.Blows
	local first = blows[hand.Next]
	local taken = takenNow
	table.clear(taken)
	-- The ring after it passes over whom it takes: a list of its own.
	if first.Beat == "Meet" then
		taken = {}
		hand.Met = taken
	end
	table.clear(struck)
	table.clear(bosses)
	while hand.Next <= #blows and blows[hand.Next].At == first.At do
		gather(blows[hand.Next], nil, 0, taken)
		hand.Next += 1
	end
	deal(hand, first.Share)
	throwBack(hand, first)
end

-- The ring's front runs on over the bodies it comes to; false once it is all out.
local function run(hand: THand, ring: GiantHandsCore.TRing, age: number): boolean
	local front = GiantHandsCore.RingFront(ring, age)
	table.clear(struck)
	table.clear(bosses)
	gather(nil, ring, math.max(front, 0), hand.Met or {})
	if #struck + #bosses > 0 then
		deal(hand, ring.Share)
		for _, enemyEntity in struck do
			local position = standingAt(hand, enemyEntity)
			if not position then continue end
			local out = Vector3.new(position.x - ring.Center.X, 0, position.z - ring.Center.Z)
			local studs = GiantHandsCore.RingShove(ring, hand.Gun, out.Magnitude)
			one[1] = enemyEntity
			EnemyMovementService.Push(one, if out.Magnitude > 0.3 then out else hand.Plan.Way, studs)
		end
	end
	return front < ring.Radius
end

-- One shot's frame; false once all of it is dealt.
local function step(hand: THand, now: number): boolean
	local plan = hand.Plan
	local age = now - hand.CastAt
	while true do
		-- A caster gone (left, or its character removed) deals nothing: its kills have nobody to go to. Asked again after each
		-- blow, whose kills may have ended more than bodies.
		if not World:contains(hand.Caster) then return false end
		if plan.Ring and not hand.HasSwept and hand.Next == #plan.Blows and age >= HandsTune.SWEEP then
			hand.HasSwept = true
			sweep(hand)
		end
		if hand.Next > #plan.Blows then break end
		if age < plan.Blows[hand.Next].At then return true end
		strike(hand)
	end
	local ring = plan.Ring
	return ring ~= nil and run(hand, ring, age)
end

function Hands.Step(now: number, _: number)
	for index = #hands, 1, -1 do
		local hand = hands[index]
		if step(hand, now) then continue end
		-- A kill may have ended the run and cleared the list.
		if hands[index] ~= hand then continue end
		hands[index] = hands[#hands]
		hands[#hands] = nil
	end
end

function Hands.Clear()
	table.clear(hands)
end

return Hands :: Types.TSpell
