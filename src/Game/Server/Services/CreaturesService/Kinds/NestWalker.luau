-- The Nest Walker, the cave's miniboss, and the four eggs on its back. Its blows are its data's. Each egg is a body of its
-- own (NestEgg) this carries where the walker's back is, so whatever hits a body hits it by itself; one left whole
-- hatches, every HATCH_EVERY seconds, throwing out Skull Crawlers as strong as its wave and worth nothing (Tags.Cursed).
-- Each egg gone bares the mother a little more; with none left she is enraged.
-- What an egg's end or hers does is done in Step, never inside it: telling or removing a body in the middle of another's
-- removal refills the lists EnemiesService is still telling the clients from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local EnemyMovementService = require(ServerScriptService.Server.Services.EnemyMovementService)
local Shared = require(script.Parent.Parent.Shared)
local Types = require(script.Parent.Parent.Types)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local setAimPieces = require(ReplicatedStorage.Shared.Utils.setAimPieces)
local walkerTune = require(ReplicatedStorage.Shared.Utils.walkerTune)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CRAWLER = DataCore.Enemies.ById[EEnemiesIds.SkullCrawler]

local Tune = table.freeze({
	-- An egg hatches this long after it is up, then this often. A press that is not the time (a blow under way, the cap
	-- full) is tried again this soon.
	FIRST_HATCH = 4,
	HATCH_EVERY = 7,
	HATCH_RETRY = 0.5,
	-- Skull Crawlers an egg holds, thrown out in a fan this wide (degrees between two), one after another, this far from
	-- her.
	LITTER = 3,
	FAN = 34,
	LITTER_GAP = 0.12,
	FLING_LEAST = 11,
	FLING_MOST = 15,
	-- A hatchling is held this long past its landing.
	LANDED_HOLD = 0.25,
	-- What she takes of a blow with 0 to 4 eggs gone: they are the way through her.
	HIT_SHARES = table.freeze({ 0.7, 0.8, 0.9, 1, 1.25 }),
	HIT_SOURCE = "Nest",
	-- Enraged, she gets over a blow this many times as fast.
	RAGE_RECOVERY = 1.5,
	-- An egg going under the floor with her, or not out of it yet, cannot be hurt.
	SHIELDED = 1e9,
	-- She is let go this long before the end of a blow's clip: its last frames settle into her stance.
	CLIP_SETTLES = 0.2,
})

type TWalker = {
	-- Her eggs' bodies by their number, those gone nil; the bits of the gone (her state).
	Eggs: { [number]: any },
	Gone: number,
	HasLaid: boolean,
	IsShielded: boolean,
	-- What her eggs were last put by, so a walker standing still writes nothing.
	At: vector,
	Yaw: number,
	Lift: number,
	-- The attack whose clip she is in and when it began; the wind-up as last read, to know one begins.
	Index: number,
	ClipAt: number,
	Windup: number,
	-- Held facing her way until this (a clip's end, a grief, a brooding).
	LockedUntil: number,
	IsDown: boolean,
	NextHatchAt: number,
	-- The egg opening and when its young come out.
	Hatching: number?,
	OutAt: number,
	-- The young still to leave an opened egg: how many are out, where from, and the way it faces.
	Litter: { Out: number, From: vector, Side: number }?,
}

type TFlight = { From: vector, To: vector, LeftAt: number }

local walkers: { [any]: TWalker } = {}
-- Each egg's walker and number, and the eggs whose walker is gone, to be let go.
local eggs: { [any]: { Walker: any, Number: number } } = {}
local orphans: { any } = {}
-- The eggs shot since the last step: whose, which, and where they were.
local popped: { { Walker: any, Number: number, At: vector } } = {}
-- Hatchlings in the air.
local flights: { [any]: TFlight } = {}
-- The number of the egg being spawned, for its Spawned.
local layingNumber = 0
local random = Random.new()

local function countGone(gone: number): number
	local count = 0
	for number = 1, walkerTune.EGGS do
		if walkerTune.IsGone(gone, number) then
			count += 1
		end
	end

	return count
end

local function eggSpot(at: vector, yaw: number, lift: number, number: number): vector
	local spot = walkerTune.EGG_SPOTS[number]
	local s, c = math.sin(yaw), math.cos(yaw)
	return vector.create(at.x + c * spot.x + s * spot.z, at.y + spot.y + lift, at.z - s * spot.x + c * spot.z)
end

-- Her eggs put where her back is, once she has moved.
local function carryEggs(walker: TWalker, at: vector, yaw: number, lift: number)
	if walker.At == at and walker.Yaw == yaw and walker.Lift == lift then return end
	walker.At, walker.Yaw, walker.Lift = at, yaw, lift
	for number, egg in walker.Eggs do
		if not EnemyWorld:contains(egg) then continue end
		local spot = eggSpot(at, yaw, lift, number)
		EnemyWorld:set(egg, Components.Position, spot)
		EnemyWorld:set(egg, Components.Yaw, yaw)
		EnemiesSpatialHash:Update(egg, spot)
	end
end

local function shieldEggs(walker: TWalker, isShielded: boolean)
	if walker.IsShielded == isShielded then return end
	walker.IsShielded = isShielded
	for _, egg in walker.Eggs do
		if not EnemyWorld:contains(egg) then continue end
		if isShielded then
			EnemyWorld:set(egg, Components.Immunity, Tune.SHIELDED)
		else
			EnemyWorld:remove(egg, Components.Immunity)
		end
	end
end

local function lay(entity: any, walker: TWalker, at: vector, yaw: number)
	walker.HasLaid = true
	local healthScale = Shared.ScalesOf(entity)
	for number = 1, walkerTune.EGGS do
		layingNumber = number
		local _, egg = EnemiesService.Spawn(EEnemiesIds.NestEgg, eggSpot(at, yaw, 0, number), healthScale)
		if not egg then continue end
		EnemyWorld:add(egg, Tags.Cursed)
		EnemyWorld:add(egg, Tags.Rooted)
		walker.Eggs[number] = egg
		eggs[egg] = { Walker = entity, Number = number }
	end
end

local function holdUntil(entity: any, walker: TWalker, untilAt: number, yaw: number)
	walker.LockedUntil = math.max(walker.LockedUntil, untilAt)
	EnemyMovementService.Lock(entity, yaw)
end

-- Her egg `number` is gone, shot or hatched: how it leaves her.
local function loseEgg(entity: any, walker: TWalker, number: number)
	walker.Eggs[number] = nil
	walker.Gone = bit32.bor(walker.Gone, walkerTune.BitOf(number))
	EnemiesService.SetState(entity, walker.Gone)
	Shared.SetHitShare(entity, Tune.HIT_SOURCE, Tune.HIT_SHARES[countGone(walker.Gone) + 1])
	if walker.Gone ~= walkerTune.ALL_GONE then return end
	local speed = EnemyWorld:get(entity, Components.MovementSpeed) or 0
	EnemyWorld:set(entity, Components.MovementSpeed, speed * walkerTune.RAGE_PACE)
end

-- Her egg `number` was shot at `at`: nothing comes out of it, and unless she is in the middle of a blow she stops and
-- grieves.
local function pop(entity: any, walker: TWalker, number: number, at: vector)
	local now = TimeCore.EnemyClock
	if walker.Hatching == number then
		walker.Hatching = nil
		walker.NextHatchAt = now + Tune.HATCH_EVERY
	end
	loseEgg(entity, walker, number)

	local windup = EnemyWorld:get(entity, Components.AttackWindup) or 0
	local isBusy = windup > 0 or walker.Index > 0
	local grief = if isBusy then 0 else walkerTune.GRIEVE_LENGTH
	EnemiesService.Act(entity, ECreatureActs.EggPopped, at, nil, grief, number)
	if isBusy then return end
	EnemyWorld:set(entity, Components.AttackWindup, math.min(windup, -grief))
	holdUntil(entity, walker, now + grief, EnemyWorld:get(entity, Components.Yaw) or walker.Yaw)
end

-- An egg left whole, any of them.
local function pickEgg(walker: TWalker): number?
	local count = 0
	local pick: number? = nil
	for number in walker.Eggs do
		count += 1
		if random:NextInteger(1, count) == 1 then pick = number end
	end

	return pick
end

-- An egg starts to open, its mother kneeling to it; tried again soon when she is busy or its young would have no room.
local function startHatching(entity: any, walker: TWalker, now: number, at: vector, yaw: number, windup: number)
	walker.NextHatchAt = now + Tune.HATCH_RETRY
	if windup > 0 or walker.Index > 0 or walker.LockedUntil > now then return end
	if not EnemiesService.HasRoom() or not SwitchesCore.IsEnemyOn(CRAWLER) then return end
	local number = pickEgg(walker)
	if not number then return end

	walker.NextHatchAt = now + Tune.HATCH_EVERY
	walker.Hatching = number
	walker.OutAt = now + walkerTune.HATCH_OUT
	EnemiesService.Act(
		entity,
		ECreatureActs.EggHatching,
		eggSpot(at, yaw, 0, number),
		nil,
		walkerTune.HATCH_OUT,
		number
	)
	holdUntil(entity, walker, now + walkerTune.BROOD_LENGTH, yaw)
end

-- Where a hatchling thrown the way `angle` from her feet at `at` lands: as far as the floor goes that way.
local function landing(at: vector, angle: number): vector
	local way = Shared.WayOf(angle)
	local wanted = random:NextNumber(Tune.FLING_LEAST, Tune.FLING_MOST)
	return Shared.FloorAt(at + way * EnemyMovementService.RunLength(at, way, wanted)) or at
end

-- The egg opening lets its young out, off its side of her back.
local function hatch(entity: any, walker: TWalker, number: number, now: number, at: vector, yaw: number)
	walker.Hatching = nil
	local egg = walker.Eggs[number]
	local spot = walkerTune.EGG_SPOTS[number]
	local from = eggSpot(at, yaw, 0, number) + vector.create(0, walkerTune.EGG_FOOT, 0)
	walker.Litter = { Out = 0, From = from, Side = yaw + math.atan2(spot.x, spot.z) }
	walker.OutAt = now
	loseEgg(entity, walker, number)
	if not egg then return end
	eggs[egg] = nil
	EnemiesService.Remove(egg, true)
end

-- The next of an opened egg's young thrown out, falling in a fan with the others.
local function throwYoung(entity: any, walker: TWalker, now: number, at: vector)
	local litter = walker.Litter
	if not litter then return end
	litter.Out += 1
	walker.OutAt = now + Tune.LITTER_GAP
	if litter.Out >= Tune.LITTER then walker.Litter = nil end

	local angle = litter.Side + math.rad((litter.Out - (Tune.LITTER + 1) / 2) * Tune.FAN + random:NextNumber(-6, 6))
	local from, to = litter.From, landing(at, angle)
	local healthScale, damageScale = Shared.ScalesOf(entity)
	local instanceId, young = EnemiesService.Spawn(EEnemiesIds.SkullCrawler, from, healthScale, damageScale)
	if not instanceId or not young then return end
	EnemyWorld:add(young, Tags.Cursed)
	-- Held as a body climbing out of the floor is: it bites nobody from the air.
	EnemyWorld:set(young, Components.AttackWindup, walkerTune.FLIGHT_SECONDS + Tune.LANDED_HOLD)
	EnemyWorld:set(young, Components.AttackIndex, 0)
	EnemyWorld:set(young, Components.Yaw, angle)
	flights[young] = { From = from, To = to, LeftAt = now }
	EnemiesService.Act(entity, ECreatureActs.EggFlung, from, to, walkerTune.FLIGHT_SECONDS, instanceId)
end

-- Its way through the air each frame, so a shot finds it there. Over the crowd's own fall, which is taken off it.
local function stepFlights(now: number)
	for young, flight in flights do
		if not EnemyWorld:contains(young) then
			flights[young] = nil
			continue
		end
		local share = math.min((now - flight.LeftAt) / walkerTune.FLIGHT_SECONDS, 1)
		local at = walkerTune.FlightPoint(flight.From, flight.To, share)
		EnemyWorld:set(young, Components.Position, at)
		EnemyWorld:set(young, Components.Velocity, vector.zero)
		EnemiesSpatialHash:Update(young, at)
		if share >= 1 then flights[young] = nil end
	end
end

-- Which blow's clip she is in, by her wind-up: held to its end, as its legs are the clip's.
local function readClip(entity: any, walker: TWalker, now: number, windup: number, yaw: number)
	local index = walker.Index
	if windup > 0 and walker.Windup <= 0 then
		index = EnemyWorld:get(entity, Components.AttackIndex) or 0
		walker.Index = index
		if index > 0 then
			local attack = (EnemyWorld:get(entity, Components.Data) :: TData.TEnemy).Attacks[index]
			walker.ClipAt = now - (attack.Delay - windup)
			holdUntil(entity, walker, walker.ClipAt + walkerTune.CLIP_LENGTHS[index] - Tune.CLIP_SETTLES, yaw)
		end
	end
	walker.Windup = windup
	if index > 0 and now - walker.ClipAt >= walkerTune.CLIP_LENGTHS[index] then walker.Index = 0 end
end

local function stepWalker(entity: any, walker: TWalker, now: number, dt: number)
	local at, yaw, windup = EnemyWorld:get(entity, Components.Position, Components.Yaw, Components.AttackWindup)
	if not at or not yaw or not windup then return end
	readClip(entity, walker, now, windup, yaw)
	if walker.LockedUntil > 0 and now >= walker.LockedUntil then
		walker.LockedUntil = 0
		EnemyMovementService.Lock(entity, nil)
	end

	-- Climbing out of the floor or going back under it: a wind-up of nothing.
	local isInFloor = windup > 0 and walker.Index == 0
	if not walker.HasLaid then
		if isInFloor then return end
		lay(entity, walker, at, yaw)
		walker.NextHatchAt = now + Tune.FIRST_HATCH
	end
	shieldEggs(walker, isInFloor)

	local lift = walkerTune.Lift(walker.Index, now - walker.ClipAt)
	carryEggs(walker, at, yaw, lift)
	local isDown = lift < walkerTune.DOWN_FROM
	if isDown ~= walker.IsDown then
		walker.IsDown = isDown
		setAimPieces(entity, if isDown then walkerTune.DOWN else nil)
	end

	local hatching = walker.Hatching
	if hatching then
		if now >= walker.OutAt then hatch(entity, walker, hatching, now, at, yaw) end
	elseif walker.Litter then
		if now >= walker.OutAt then throwYoung(entity, walker, now, at) end
	elseif now >= walker.NextHatchAt and next(walker.Eggs) ~= nil then
		startHatching(entity, walker, now, at, yaw, windup)
	end
	if walker.Gone == walkerTune.ALL_GONE and windup < 0 then
		EnemyWorld:set(entity, Components.AttackWindup, math.min(windup + dt * (Tune.RAGE_RECOVERY - 1), 0))
	end
end

local NestWalker: Types.TCreatureKind = {
	Spawned = function(entity: any, enemyData: TData.TEnemy)
		if enemyData.Id == EEnemiesIds.NestEgg then
			-- Its number, told with it: whose egg it is, the client sees by where it rides.
			EnemiesService.SetState(entity, layingNumber)
			return
		end

		walkers[entity] = {
			Eggs = {},
			Gone = 0,
			HasLaid = false,
			IsShielded = false,
			At = vector.zero,
			Yaw = 0,
			Lift = 0,
			Index = 0,
			ClipAt = 0,
			-- Its rise is a wind-up it comes with, never one that begins.
			Windup = 1,
			LockedUntil = 0,
			IsDown = false,
			NextHatchAt = math.huge,
			Hatching = nil,
			OutAt = 0,
			Litter = nil,
		}
		Shared.SetHitShare(entity, Tune.HIT_SOURCE, Tune.HIT_SHARES[1])
	end,
	Removing = function(entity: any, isKilled: boolean)
		local egg = eggs[entity]
		if egg then
			eggs[entity] = nil
			local walker = walkers[egg.Walker]
			if not walker then return end
			walker.Eggs[egg.Number] = nil
			local at = EnemyWorld:get(entity, Components.Position)
			if isKilled and at then table.insert(popped, { Walker = egg.Walker, Number = egg.Number, At = at }) end
			return
		end

		local walker = walkers[entity]
		if not walker then return end
		walkers[entity] = nil
		Shared.SetHitShare(entity, Tune.HIT_SOURCE, nil)
		for _, left in walker.Eggs do
			table.insert(orphans, left)
		end
	end,
	Step = function(now: number, dt: number)
		for index = #orphans, 1, -1 do
			local egg = orphans[index]
			orphans[index] = nil
			if EnemyWorld:contains(egg) then EnemiesService.Remove(egg, true) end
		end

		for index, shot in popped do
			popped[index] = nil
			local walker = walkers[shot.Walker]
			if walker then pop(shot.Walker, walker, shot.Number, shot.At) end
		end
		for entity, walker in walkers do
			stepWalker(entity, walker, now, dt)
		end
		if next(flights) ~= nil then stepFlights(now) end
	end,
}

return NestWalker
