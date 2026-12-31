-- The Nest Walker, the cave's miniboss. Its blows are its data's. The eggs on its back are its model's: every THROW_EVERY
-- seconds, EGGS times in its life, it throws one toward whoever is nearest, and out of it come Cave Scorpions as strong as
-- its wave and worth nothing (Tags.Cursed). An egg thrown and not open yet goes with it when it dies.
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
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local ECreatureActs = require(ReplicatedStorage.Types.Enums.ECreatureActs)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local TData = require(ReplicatedStorage.Types.TData)

local EnemiesSpatialHash = EnemiesCore.EnemiesSpatialHash
local CRAWLER = DataCore.Enemies.ById[EEnemiesIds.SkullCrawler]

local Tune = table.freeze({
	-- Its eggs, the first thrown this long after it is up and then this often. A press that is not the time (a blow under way,
	-- the cap full, nobody near) is tried again this soon.
	EGGS = 4,
	FIRST_THROW = 4,
	THROW_EVERY = 7,
	THROW_RETRY = 0.5,
	-- Thrown at somebody this near, this share of the way to them, this far from it (least, most).
	SEES = 90,
	SHARE = 0.6,
	THROW_LEAST = 9,
	THROW_MOST = 30,
	-- Cave Scorpions an egg holds, thrown out in a fan this wide (degrees between two), one after another, this far from it.
	LITTER = 3,
	FAN = 75,
	LITTER_GAP = 0.12,
	FLING_LEAST = 5,
	FLING_MOST = 8,
	-- A hatchling is held this long past its landing.
	LANDED_HOLD = 0.25,
	-- It is let go this long before the end of a blow's clip: its last frames settle into its stance.
	CLIP_SETTLES = 0.2,
})

-- An egg thrown: where it lies, the way it was thrown (yaw), when its next young comes out and how many are out.
type TEgg = { At: vector, Yaw: number, OutAt: number, Out: number }
type TWalker = {
	IsUp: boolean,
	Thrown: number,
	NextThrowAt: number,
	Egg: TEgg?,
	-- The attack whose clip it is in and when it began; the wind-up as last read, to know one begins.
	Index: number,
	ClipAt: number,
	Windup: number,
	-- Held facing its way until this (a clip's end, a throw).
	LockedUntil: number,
	IsDown: boolean,
}

type TFlight = { From: vector, To: vector, LeftAt: number }

local walkers: { [any]: TWalker } = {}
-- Hatchlings in the air.
local flights: { [any]: TFlight } = {}
local random = Random.new()

local function holdUntil(entity: any, walker: TWalker, untilAt: number, yaw: number)
	walker.LockedUntil = math.max(walker.LockedUntil, untilAt)
	EnemyMovementService.Lock(entity, yaw)
end

-- Where an egg thrown from `at` toward `feet` lands: as far as the floor goes that way, nil with no room for it.
local function landing(at: vector, feet: vector): (vector?, number)
	local yaw = math.atan2(feet.x - at.x, feet.z - at.z)
	local way = Shared.WayOf(yaw)
	local wanted = math.clamp(Shared.FlatDistance(at, feet) * Tune.SHARE, Tune.THROW_LEAST, Tune.THROW_MOST)
	local far = EnemyMovementService.RunLength(at, way, wanted)
	return if far >= Tune.THROW_LEAST - 1 then Shared.FloorAt(at + way * far) else nil, yaw
end

-- An egg off its back, unless it is busy, nobody is near or what is in it would have no room.
local function throwEgg(entity: any, walker: TWalker, now: number, at: vector, windup: number)
	walker.NextThrowAt = now + Tune.THROW_RETRY
	if windup > 0 or walker.Index > 0 or walker.LockedUntil > now then return end
	if not EnemiesService.HasRoom() or not SwitchesCore.IsEnemyOn(CRAWLER) then return end
	local _, feet = Shared.NearestCharacter(at, Tune.SEES)
	if not feet then return end
	local spot, yaw = landing(at, feet)
	if not spot then return end

	walker.Thrown += 1
	walker.NextThrowAt = now + Tune.THROW_EVERY
	walker.Egg = {
		At = spot,
		Yaw = yaw,
		OutAt = now + walkerTune.EGG_LEAVES_AT + walkerTune.EGG_SECONDS + walkerTune.EGG_LIES,
		Out = 0,
	}
	local from = at + vector.create(0, walkerTune.EGG_UP, 0)
	EnemiesService.Act(entity, ECreatureActs.EggThrown, from, spot, walkerTune.EGG_LEAVES_AT)
	holdUntil(entity, walker, now + walkerTune.BROOD_LENGTH, yaw)
end

-- The next of an opened egg's young thrown out of it, falling in a fan with the others.
local function throwYoung(entity: any, walker: TWalker, egg: TEgg, now: number)
	egg.Out += 1
	egg.OutAt = now + Tune.LITTER_GAP
	if egg.Out >= Tune.LITTER then walker.Egg = nil end

	local angle = egg.Yaw + math.rad((egg.Out - (Tune.LITTER + 1) / 2) * Tune.FAN + random:NextNumber(-6, 6))
	local way = Shared.WayOf(angle)
	local wanted = random:NextNumber(Tune.FLING_LEAST, Tune.FLING_MOST)
	local to = Shared.FloorAt(egg.At + way * EnemyMovementService.RunLength(egg.At, way, wanted)) or egg.At
	local from = egg.At + vector.create(0, walkerTune.YOUNG_UP, 0)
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

-- Which blow's clip it is in, by its wind-up: held to its end, as its legs are the clip's.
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

local function stepWalker(entity: any, walker: TWalker, now: number)
	local at, yaw, windup = EnemyWorld:get(entity, Components.Position, Components.Yaw, Components.AttackWindup)
	if not at or not yaw or not windup then return end
	readClip(entity, walker, now, windup, yaw)
	if walker.LockedUntil > 0 and now >= walker.LockedUntil then
		walker.LockedUntil = 0
		EnemyMovementService.Lock(entity, nil)
	end

	local isDown = walkerTune.Lift(walker.Index, now - walker.ClipAt) < walkerTune.DOWN_FROM
	if isDown ~= walker.IsDown then
		walker.IsDown = isDown
		setAimPieces(entity, if isDown then walkerTune.DOWN else nil)
	end

	local egg = walker.Egg
	if egg and now >= egg.OutAt then throwYoung(entity, walker, egg, now) end
	-- Climbing out of the floor or going back under it: a wind-up of nothing.
	if windup > 0 and walker.Index == 0 then return end
	if not walker.IsUp then
		walker.IsUp = true
		walker.NextThrowAt = now + Tune.FIRST_THROW
	end
	if walker.Thrown < Tune.EGGS and now >= walker.NextThrowAt then throwEgg(entity, walker, now, at, windup) end
end

local NestWalker: Types.TCreatureKind = {
	Spawned = function(entity: any)
		walkers[entity] = {
			IsUp = false,
			Thrown = 0,
			NextThrowAt = math.huge,
			Egg = nil,
			Index = 0,
			ClipAt = 0,
			-- Its rise is a wind-up it comes with, never one that begins.
			Windup = 1,
			LockedUntil = 0,
			IsDown = false,
		}
	end,
	Removing = function(entity: any)
		walkers[entity] = nil
	end,
	Step = function(now: number)
		for entity, walker in walkers do
			stepWalker(entity, walker, now)
		end
		if next(flights) ~= nil then stepFlights(now) end
	end,
}

return NestWalker
