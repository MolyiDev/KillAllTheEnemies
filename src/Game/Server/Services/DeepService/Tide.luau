-- The tide of a giant's fight, for the server (Shared/Utils/coreTide): from the word that he is coming, with the platforms standing
-- up and whoever is far thrown to one, through his entrance, in which the lava takes the rest of the map, to his death, when it
-- falls back. It follows the giant himself: his way full (RoundService.BossDue), his arrival, his removal, whoever brought or
-- took him, so a console's giant, a skipped entrance and a run that stops under him all end where they should.
--
-- Everybody is on a platform by the time the match is let go. Nobody burns from his last hit on.
--
-- Where his death is a scene (StoryScenesCore.GiantFall) it falls back inside it, on real time as in his entrance, so that its front
-- leaves the pool as he comes down; the platforms he comes down on go under with him, and whoever is left over the ground's own lava is stood on
-- dry floor before anybody has their view again. His kill comes after it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local BossIntroService = require(script.Parent.Parent.BossIntroService)
local CharacterService = require(script.Parent.Parent.CharacterService)
local CutsceneService = require(script.Parent.Parent.CutsceneService)
local EnemiesService = require(script.Parent.Parent.EnemiesService)
local RoundService = require(script.Parent.Parent.RoundService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local coreTide = require(ReplicatedStorage.Shared.Utils.coreTide)
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EDeepActs = require(ReplicatedStorage.Types.Enums.EDeepActs)

local EPhases = coreTide.EPhases
local Shared = coreTide.Tune
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

-- Whose hold on the boss's arrival it is (RoundService.HoldBossArrival).
local HOLDER = "Tide"

local Tune = table.freeze({
	ROOT_HEIGHT = 3,
	-- Thrown at this speed, never quicker or slower than these.
	THROW_SPEED = 70,
	THROW_SECONDS = NumberRange.new(0.9, 2),
	-- Down this long before he comes.
	THROW_SPARE = 0.3,
	-- Two bodies stand this far apart on a platform, and this far in from its edge.
	APART = 3.5,
	EDGE = 1.5,
	-- A place with this much of its platform round it is taken before any nearer the edge: a knock is no fall into the lava.
	IN_FROM = 3.5,
	-- ...unless it is this much further away.
	IN_WORTH = 20,
	-- Places looked at on each solid of one: this many from its middle each way.
	PLACES = 2,
	-- Feet up to this far over a platform's top are on it, for the time it is stood on.
	ON = 4,
	LOOK_SECONDS = 0.1,
	-- The crowd over what the platforms bear is gone within this of his being told of, the last of them under before he comes.
	THINS = 3.6,
	-- This far past a platform's edge is on it yet.
	OUT_PAST = 1,
	-- The great plates are up again this long after the front has run back past them (coreLava/Engine/Tide, SINKS_IN).
	PLATE_BACK = 0.7,
	-- What is left of a downed body lies this long before it is thrown to a platform, and flies.
	PILE_LIES = 1.2,
	PILE_SECONDS = NumberRange.new(0.7, 1.6),
	-- Feet this far under its top are on it for the burn.
	IN = 0.6,
	-- Not stood on, it forgets this many times as fast.
	FORGETS = 2,
	-- Whoever is on a platform over lava that stays is sent off it this long before it goes, and their flight.
	CLEARS = 1,
	CLEAR_SECONDS = 0.9,
	-- As a scene of his death ends, whoever is on one that goes within this is stood on dry floor under the black.
	GOES_SOON = 2.5,
	-- Feet this far under a platform's top are in it.
	BURIED = 0.3,
	-- What is set down keeps this far in from a platform's edge.
	SET_IN = 1,
})

export type TLent = {
	Tell: (act: number, number: number, at: Vector3, seconds: number) -> (),
	TellOne: (player: Player, act: number, number: number, at: Vector3, seconds: number) -> (),
	-- A platform's solid parts: up, and let through.
	Stand: (slabs: { coreTide.TSlab }) -> (),
	Drop: (slabs: { coreTide.TSlab }) -> (),
	-- The stage's clock, and when a level of The Core's flood goes under on it (nil: not told of).
	Clock: () -> number,
	LevelAt: (level: number) -> number?,
	Stage: () -> number,
	-- Those of `roots` over lava that stays are thrown to dry floor, down in `seconds`.
	ThrowDry: (roots: { [BasePart]: Player }, seconds: number) -> (),
	-- The same, stood there at once.
	StandDry: (roots: { [BasePart]: Player }) -> (),
	-- The Core's flood runs back.
	EndFlood: () -> (),
	-- The floor nearest `feet` that is dry with no tide on.
	DryAt: (feet: Vector3) -> Vector3?,
	-- The ground's great plates: let through with nil, up again as far as the front of the fall has run.
	MovePlates: (far: number?) -> (),
	IsPlateDown: (x: number, z: number) -> boolean,
	-- A warned burst of lava on the floor at `at`, for who is off the platforms.
	Burst: (at: Vector3) -> (),
}
type TSinking = { Since: number }
type TPlace = { At: Vector3, Slab: coreTide.TSlab, IsIn: boolean }

local Tide = {}

local lent: TLent = nil :: any
local phase: number = EPhases.Gone
local since = 0
-- The giant's number in the run, his body once he is here, and the platforms of the ground he is fought on.
local boss = 0
local body: any? = nil
local course: { coreTide.TSlab } = {}
-- Those that stand now (Platforms), and whether they stand yet.
local standing: { coreTide.TSlab } = {}
local isStanding = false
local isHolding = false
local lifted: coreTide.TLifted = {}
-- The crowd's grid the lifted nodes are of: a new bake has no use for them.
local liftedOn: ArenaCore.TNavGrid? = nil
-- Who has been thrown this time, and every body stood here since he came: any other is new.
local thrown: { [Player]: true } = {}
local settled: { [any]: true } = {}
-- By a platform's number: how long it has been stood on, and since when it sinks.
local stoodFor: { [number]: number } = {}
local sinking: { [number]: TSinking } = {}
local holdSinks = 0
-- The stones that stand between two tides (coreTide's IsAfter), the nodes under them, and whose tide last fell back on this
-- ground (0: none yet).
local stones: { coreTide.TSlab } = {}
local liftedStones: coreTide.TLifted = {}
local fallen = 0
-- As it falls: the platforms they have been sent off, and the second of it the stones stand at.
local cleared: { [coreTide.TSlab]: true } = {}
local stonesAt = math.huge
-- What a level of The Core's flood took: it stays down as the flood runs back.
local drowned: { [coreTide.TSlab]: true } = {}
local lookLeft = 0
-- His death plays as a scene now, the match held under it; it has, this time; and by their numbers the platforms he comes down on, with the
-- second of the fall each goes under at.
local isScene, hadScene = false, false
local crushed: { [number]: number } = {}
-- Every place to stand on the platforms of `course`, those well in on one first asked for.
local places: { TPlace } = {}
-- Where each downed player was last seen to have fallen and when (this tide's seconds are not kept by a phase: TimeCore's), and
-- who has been moved onto a platform.
local fellSince: { [Player]: { At: Vector3, Since: number } } = {}
local moved: { [Player]: true } = {}
-- How long each body has stood dry off the platforms, how much of it since its last burst, and whether it does now.
local outFor: { [any]: number } = {}
local outSince: { [any]: number } = {}
local isDryOut: { [any]: true } = {}

function Tide.Bind(given: TLent)
	lent = given
end

function Tide.IsOn(): boolean
	return phase ~= EPhases.Gone
end

local function tell(player: Player?)
	local at = Vector3.new(phase, 0, 0)
	if player then
		lent.TellOne(player, EDeepActs.Tide, boss, at, since)
	else
		lent.Tell(EDeepActs.Tide, boss, at, since)
	end
end

-- ============================== The platforms

-- Seconds until platform `slab` is no floor any more: 0 for one that is under, math.huge for one that stays.
local function leftOf(slab: coreTide.TSlab): number
	local left = math.huge
	if phase == EPhases.Fall then
		left = math.max(math.min(coreTide.GoesAt(slab, boss), crushed[slab.Number] or math.huge) - since, 0)
	end
	local level = if slab.Level then lent.LevelAt(slab.Level) else nil
	if level then left = math.min(left, math.max(level - lent.Clock(), 0)) end
	if level and left <= 0 then drowned[slab] = true end
	if drowned[slab] then return 0 end
	local all = lent.LevelAt(DeepCore.FLOODS + 1)
	if all then left = math.min(left, math.max(all - lent.Clock(), 0)) end
	local sinks = sinking[slab.Number]
	if sinks then left = math.min(left, math.max(Shared.SINKS_WARNS - sinks.Since, 0)) end
	return left
end

-- Those that should stand do, on the map and on the crowd's grid, and no other.
local function restand()
	local now: { coreTide.TSlab }, gone: { coreTide.TSlab } = {}, {}
	for _, slab in course do
		-- The stones have a word of their own (StandStones).
		if slab.IsAfter then continue end
		table.insert(if isStanding and leftOf(slab) > 0 then now else gone, slab)
	end
	local isSame = #now == #standing
	for i, slab in now do
		if standing[i] ~= slab then isSame = false end
	end
	if isSame then return end
	local was = standing
	standing = now
	lent.Drop(gone)
	lent.Stand(now)
	local nav = ArenaCore.Nav
	if nav ~= liftedOn then
		table.clear(lifted)
		table.clear(liftedStones)
		liftedOn = nav
		was = {}
	end
	if nav then coreTide.Restand(nav, was, now, lifted) end
end

-- The list that stands now: another table whenever it changes.
function Tide.Platforms(): { coreTide.TSlab }
	return standing
end

-- The places to stand on `slab`, its middle first.
local function placesOn(slab: coreTide.TSlab): { Vector3 }
	local list = { slab.Frame:PointToWorldSpace(Vector3.yAxis * (slab.Size.Y / 2)) }
	local reachX, reachZ = slab.Size.X / 2 - Tune.EDGE, slab.Size.Z / 2 - Tune.EDGE
	if reachX <= 0 or reachZ <= 0 then return list end
	for ix = -Tune.PLACES, Tune.PLACES do
		for iz = -Tune.PLACES, Tune.PLACES do
			if ix == 0 and iz == 0 then continue end
			local off = Vector3.new(ix / Tune.PLACES * reachX, slab.Size.Y / 2, iz / Tune.PLACES * reachZ)
			table.insert(list, slab.Frame:PointToWorldSpace(off))
		end
	end
	return list
end

-- Whether the platform goes on IN_FROM every way from `at` on its slab `slab`.
local function isWellIn(all: { coreTide.TSlab }, slab: coreTide.TSlab, at: Vector3): boolean
	for turn = 0, 7 do
		local angle = turn * math.pi / 4
		local x, z = at.X + math.cos(angle) * Tune.IN_FROM, at.Z + math.sin(angle) * Tune.IN_FROM
		local isOn = false
		for _, other in all do
			if other.Number == slab.Number and coreTide.TopAt(other, x, z) then
				isOn = true
				break
			end
		end
		if not isOn then return false end
	end
	return true
end

-- Read once for a ground's platforms: every body thrown or stood asks for them.
local function readPlaces(all: { coreTide.TSlab })
	table.clear(places)
	for _, slab in all do
		if slab.IsAfter then continue end
		for _, at in placesOn(slab) do
			table.insert(places, { At = at, Slab = slab, IsIn = isWellIn(all, slab, at) })
		end
	end
end

local function isFreeOf(taken: { Vector3 }, at: Vector3): boolean
	for _, other in taken do
		if (other - at).Magnitude < Tune.APART then return false end
	end
	return true
end

-- The nearest place on a platform to `at`, off every one in `taken`: well in on one if any such is free, else anywhere on one, and
-- with all of them full the nearest whoever is there. `isLasting`: only on one that neither sinks nor goes with the flood.
local function placeFor(at: Vector3, taken: { Vector3 }, isLasting: boolean?): Vector3?
	local inside: Vector3?, insideFar = nil, math.huge
	local free: Vector3?, freeFar = nil, math.huge
	local full: Vector3?, fullFar = nil, math.huge
	for _, place in places do
		local slab = place.Slab
		if isLasting and (slab.Sinks or slab.Level) then continue end
		if crushed[slab.Number] then continue end
		if leftOf(slab) <= Shared.SINKS_UNDER then continue end
		local far = (place.At - at).Magnitude
		if far < fullFar then
			full, fullFar = place.At, far
		end
		local isNearer = far < freeFar or (place.IsIn and far < insideFar)
		if not isNearer or not isFreeOf(taken, place.At) then continue end
		if far < freeFar then
			free, freeFar = place.At, far
		end
		if place.IsIn and far < insideFar then
			inside, insideFar = place.At, far
		end
	end
	if inside and insideFar <= freeFar + Tune.IN_WORTH then return inside end
	return free or full
end

-- The platform whoever is at `root` is on (or in, as it comes up).
local function slabUnder(root: Vector3): coreTide.TSlab?
	local best: coreTide.TSlab?, bestTop = nil, -math.huge
	for _, slab in course do
		if slab.IsAfter then continue end
		local top = coreTide.TopAt(slab, root.X, root.Z)
		if top and top > bestTop then
			best, bestTop = slab, top
		end
	end
	local over = root.Y - Tune.ROOT_HEIGHT - bestTop
	return if over >= -Shared.DEPTH and over <= Tune.ON then best else nil
end

-- ============================== The bodies

local function standAt(root: BasePart, place: Vector3)
	root.AssemblyLinearVelocity = Vector3.zero
	root.CFrame = root.CFrame.Rotation + place + Vector3.yAxis * (Tune.ROOT_HEIGHT + 0.1)
end

-- Whoever is in one of `slabs`, which have come up at once, is stood on it.
local function standBuried(slabs: { coreTide.TSlab })
	for _, root in CharactersQuery do
		local at = root.Position
		local on, top = coreTide.SlabAt(slabs, at.X, at.Z)
		local feet = at.Y - Tune.ROOT_HEIGHT
		if on and not root.Anchored and feet < top - Tune.BURIED and feet > top - Shared.DEPTH then
			standAt(root, Vector3.new(at.X, top, at.Z))
		end
	end
end

-- Where everybody stands who is on a platform already. Never asked for inside a loop over the same query: it would end there.
local function takenNow(): { Vector3 }
	local taken: { Vector3 } = {}
	for _, root in CharactersQuery do
		if slabUnder(root.Position) then table.insert(taken, root.Position - Vector3.yAxis * Tune.ROOT_HEIGHT) end
	end
	return taken
end

-- Whoever is off the platforms is stood on the nearest, and whoever is in one (it stood up at once, or their client did not
-- carry them) on its top.
local function standEverybody()
	local taken = takenNow()
	for entity, root in CharactersQuery do
		settled[entity] = true
		local at = root.Position
		local on = slabUnder(at)
		if on then
			local top = coreTide.TopAt(on, at.X, at.Z) or at.Y
			if at.Y - Tune.ROOT_HEIGHT < top - Tune.BURIED then standAt(root, Vector3.new(at.X, top, at.Z)) end
			continue
		end
		local place = placeFor(root.Position, taken)
		if not place then continue end
		table.insert(taken, place)
		standAt(root, place)
	end
end

-- `player` (nil: everybody) is told where what is left of `downed` is thrown.
local function tellPile(player: Player?, downed: Player, floor: Vector3, seconds: number)
	local entity = getCharacterEntityFromPlayer(downed)
	local id = if entity then World:get(entity, Components.InstanceId) else nil
	if not id then return end
	if player then
		lent.TellOne(player, EDeepActs.Pile, id, floor, seconds)
	else
		lent.Tell(EDeepActs.Pile, id, floor, seconds)
	end
end

-- What is left of a downed player goes to `floor`, thrown there on every client, and that is where they are stood up.
local function movePile(player: Player, fell: CFrame, floor: Vector3)
	CharacterService.SetFell(player, fell.Rotation + floor + Vector3.yAxis * Tune.ROOT_HEIGHT)
	local seconds =
		math.clamp((floor - fell.Position).Magnitude / Tune.THROW_SPEED, Tune.PILE_SECONDS.Min, Tune.PILE_SECONDS.Max)
	tellPile(nil, player, floor, seconds)
end

-- The downed too, once they have lain a moment (`isNow`: at once, he is here): onto a platform that lasts, and off one that has gone.
local function drawDowned(isNow: boolean?)
	for _, player in Players:GetPlayers() do
		local fell = CharacterService.FellAt(player)
		if not fell then
			fellSince[player], moved[player] = nil, nil
			continue
		end
		local seen = fellSince[player]
		if not seen or seen.At ~= fell.Position then
			seen = { At = fell.Position, Since = TimeCore.GameClock }
			fellSince[player] = seen
		end
		if coreTide.SlabAt(if #standing > 0 then standing else course, fell.X, fell.Z) then continue end
		if not isNow and TimeCore.GameClock - seen.Since < Tune.PILE_LIES then continue end
		local place = placeFor(fell.Position, {}, true) or placeFor(fell.Position, {})
		if not place then continue end
		moved[player] = true
		movePile(player, fell, place)
	end
end

-- Those moved onto a platform that has gone, as his lava runs back: to dry floor.
local function settleDowned()
	for player in moved do
		local fell = CharacterService.FellAt(player)
		if fell and coreTide.SlabAt(standing, fell.X, fell.Z) then continue end
		moved[player] = nil
		local floor = if fell then lent.DryAt(fell.Position - Vector3.yAxis * Tune.ROOT_HEIGHT) else nil
		if fell and floor then movePile(player, fell, floor) end
	end
end

-- Whoever is still far as he comes is thrown to a platform, down just before he is here.
local function throwLate()
	local left = Shared.TOLD - Tune.THROW_SPARE - since
	if left > Tune.THROW_SECONDS.Max or left < 0 then return end
	drawDowned()
	local taken = takenNow()
	for entity, root in CharactersQuery do
		local player = getPlayerFromCharacterEntity(entity)
		if not player or thrown[player] or root.Anchored or slabUnder(root.Position) then continue end
		local place = placeFor(root.Position, taken)
		if not place then continue end
		local seconds = math.clamp(
			(place - root.Position).Magnitude / Tune.THROW_SPEED,
			Tune.THROW_SECONDS.Min,
			Tune.THROW_SECONDS.Max
		)
		if left > seconds then continue end
		thrown[player] = true
		table.insert(taken, place)
		CharacterService.Shield(entity, seconds + 0.5)
		lent.TellOne(player, EDeepActs.Throw, 0, place, seconds)
	end
end

-- Somebody come in, or stood up again, since he came: onto a platform.
local function standNew()
	local new: { BasePart } = {}
	for entity, root in CharactersQuery do
		if settled[entity] then continue end
		settled[entity] = true
		if not slabUnder(root.Position) then table.insert(new, root) end
	end
	if #new == 0 then return end
	local taken = takenNow()
	for _, root in new do
		local place = placeFor(root.Position, taken)
		if not place then continue end
		table.insert(taken, place)
		standAt(root, place)
	end
end

local DOWN = Vector3.yAxis * -60
local floorParams: RaycastParams? = nil
local floorArena: Instance? = nil
local function paramsFor(arena: Instance): RaycastParams
	local known = floorParams
	if known and floorArena == arena then return known end
	local made = RaycastParams.new()
	made.FilterType = Enum.RaycastFilterType.Include
	made.FilterDescendantsInstances = { arena }
	floorParams, floorArena = made, arena
	return made
end

-- ============================== Who keeps off them

-- He is up, and his lava lies.
function Tide.IsUp(): boolean
	return phase == EPhases.Up
end

-- Whether a body at `at` is off every platform, over one or not.
function Tide.IsOut(at: Vector3): boolean
	return coreTide.SlabAt(standing, at.X, at.Z, Tune.OUT_PAST) == nil
end

-- How long a body has stood dry off the platforms: 0 on one, in the lava or over it (on its way back, and burning), and with him
-- not up.
function Tide.OutFor(entity: any): number
	return if phase == EPhases.Up and isDryOut[entity] then outFor[entity] or 0 else 0
end

-- Seconds since the last of The Core's flood went under, nil before.
local function sinceAll(): number?
	local all = lent.LevelAt(DeepCore.FLOODS + 1)
	local gone = if all then lent.Clock() - all else -1
	return if gone >= 0 then gone else nil
end

-- Whoever stands off the platforms where the lava does not reach is not left there. By the floor under them, so a hop on a rock is
-- the rock and one through the lava is the lava, in which the time runs back.
local function stepOuts(dt: number)
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end
	for entity in outFor do
		if not World:contains(entity) then
			outFor[entity], outSince[entity], isDryOut[entity] = nil, nil, nil
		end
	end
	local due: { Vector3 } = {}
	-- With the last of the flood over everything, the next is told of as soon as the one before has landed.
	local waits = if sinceAll() then DeepCore.Burst.WARNING else DeepCore.Burst.OUT_SECONDS
	for entity, root in CharactersQuery do
		local at = root.Position
		if root.Anchored or not Tide.IsOut(at) then
			outFor[entity], outSince[entity], isDryOut[entity] = nil, nil, nil
			continue
		end
		local under =
			Workspace:Raycast(at, Vector3.yAxis * -(Tune.ROOT_HEIGHT + DeepCore.Burst.HEIGHT), paramsFor(arena))
		local floor = if under then under.Position else nil
		if not floor or Tide.IsHot(floor.X, floor.Y, floor.Z) then
			isDryOut[entity] = nil
			outFor[entity] = math.max((outFor[entity] or 0) - dt, 0)
			outSince[entity] = math.max((outSince[entity] or 0) - dt, 0)
			continue
		end
		isDryOut[entity] = true
		outFor[entity] = (outFor[entity] or 0) + dt
		local dry = (outSince[entity] or 0) + dt
		if dry >= waits then
			dry = 0
			table.insert(due, floor)
		end
		outSince[entity] = dry
	end
	for _, at in due do
		lent.Burst(at)
	end
end

-- A burst has come up under `bodies`: thrown to the nearest platform.
function Tide.ThrowBack(bodies: { any })
	local taken = takenNow()
	for _, entity in bodies do
		local player = getPlayerFromCharacterEntity(entity)
		local root = World:get(entity, Components.HumanoidRootPart)
		if not player or not root or not World:has(entity, Tags.Alive) then continue end
		local place = placeFor(root.Position, taken)
		if not place then continue end
		table.insert(taken, place)
		local seconds = math.clamp(
			(place - root.Position).Magnitude / Tune.THROW_SPEED,
			Tune.THROW_SECONDS.Min,
			Tune.THROW_SECONDS.Max
		)
		CharacterService.Shield(entity, seconds + 0.5)
		lent.TellOne(player, EDeepActs.Throw, 0, place, seconds)
	end
end

-- ============================== What sinks

-- Whether whoever is on `slab`'s platform has another to go to, and none beside it is going.
local function canSink(slab: coreTide.TSlab): boolean
	local hasOther = false
	for _, other in course do
		if other.IsAfter or not table.find(slab.Near, other.Number) then continue end
		if sinking[other.Number] then return false end
		if leftOf(other) == math.huge then hasOther = true end
	end
	return hasOther
end

-- `looked`: the seconds since the last look at who stands where, nil with none due.
local function stepSinks(dt: number, looked: number?)
	local hasChanged = false
	for number, one in sinking do
		local was = one.Since
		one.Since += dt
		if was < Shared.SINKS_WARNS and one.Since >= Shared.SINKS_WARNS then hasChanged = true end
		if one.Since >= Shared.SINKS_WARNS + Shared.SINKS_UNDER then
			sinking[number] = nil
			hasChanged = true
		end
	end
	if hasChanged then restand() end
	holdSinks = math.max(holdSinks - dt, 0)
	if not looked then return end

	local isOn: { [number]: coreTide.TSlab } = {}
	for _, root in CharactersQuery do
		local slab = slabUnder(root.Position)
		if slab and slab.Sinks then isOn[slab.Number] = slab end
	end
	for number, stood in stoodFor do
		if isOn[number] then continue end
		local left = stood - looked * Tune.FORGETS
		stoodFor[number] = if left > 0 then left else nil
	end
	for number, slab in isOn do
		if sinking[number] then continue end
		local stood = (stoodFor[number] or 0) + looked
		stoodFor[number] = stood
		if stood < Shared.SINKS_AFTER or holdSinks > 0 or not canSink(slab) then continue end
		stoodFor[number] = nil
		sinking[number] = { Since = 0 }
		lent.Tell(EDeepActs.Sink, number, slab.Frame.Position, 0)
	end
end

-- Nothing begins to sink for `seconds` (a giant's pull is on).
function Tide.Hold(seconds: number)
	holdSinks = math.max(holdSinks, seconds)
end

-- ============================== What it is at a point

-- Whether feet at (x, y, z) are in the tide's lava (true) or surely out of any (false): nil where it says neither.
function Tide.IsHot(x: number, y: number, z: number): boolean?
	if phase == EPhases.Gone then return nil end
	-- He is beaten: nothing of the map hurts until it is over.
	if phase == EPhases.Fall then return false end
	local slab, top = coreTide.SlabAt(standing, x, z)
	if slab and y >= top - Tune.IN then return false end
	if not coreTide.IsWet(RoundService.MapName, phase, since, boss, x, z) then return nil end
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local node = ArenaCore.NodeAt(nav, x, y + DeepCore.Burn.OVER, z, ArenaCore.MAX_STEP)
	-- Over a low rock, which the crowd has no floor on: by the floor beside it.
	if node == ArenaCore.NO_NODE then node = ArenaCore.NodeBeside(nav, x, y, z) end
	local floor = if node ~= ArenaCore.NO_NODE then lifted[node] or ArenaCore.NodeHeight(nav, node) else nil
	-- A great plate is under the lava, let through, and the floor is what it lay on, also past the grid's edge.
	if (not floor or y <= floor + DeepCore.Burn.OVER) and lent.IsPlateDown(x, z) then
		local arena = Workspace:FindFirstChild("Arena")
		local hit = if arena then Workspace:Raycast(Vector3.new(x, y + 1, z), DOWN, paramsFor(arena)) else nil
		if hit then floor = hit.Position.Y end
	end
	if not floor then return nil end
	local gone = sinceAll()
	local climb = if gone then coreTide.FloodClimb(RoundService.MapName, gone) else 0
	return y <= floor + DeepCore.Burn.OVER + climb
end

-- How long (x, z) stays floor by the tide alone, and a platform's or a stone's top there: nil where the tide does not say (there is none, or its
-- lava has gone back from there).
function Tide.DryFor(x: number, z: number): (number?, number?)
	local stone, over = coreTide.SlabAt(stones, x, z)
	if stone then return math.huge, over end
	if phase == EPhases.Gone then return nil, nil end
	local slab, top = coreTide.SlabAt(standing, x, z)
	if slab then return leftOf(slab), top end
	if phase == EPhases.Told then return Shared.TOLD - since + (Shared.RISES_AT[boss] or 0), nil end
	if phase == EPhases.Fall and not coreTide.IsWet(RoundService.MapName, phase, since, boss, x, z) then
		return nil, nil
	end
	return 0, nil
end

-- Whether nothing should be set down within `radius` of (x, z): while there is a tide, off its platforms.
function Tide.IsTaken(x: number, z: number, radius: number): boolean
	if phase == EPhases.Gone then return false end
	if phase == EPhases.Fall and not coreTide.IsWet(RoundService.MapName, phase, since, boss, x, z) then
		return false
	end
	return coreTide.SlabAt(standing, x, z, -(radius + Tune.SET_IN)) == nil
end

-- ============================== Its phases

local function letCome()
	if not isHolding then return end
	isHolding = false
	RoundService.HoldBossArrival(false, HOLDER)
end

local function dropStones()
	if #stones == 0 then return end
	lent.Drop(stones)
	local nav = ArenaCore.Nav
	if nav and nav == liftedOn then coreTide.Lower(nav, liftedStones) end
	stones = {}
	table.clear(liftedStones)
end

-- The stones of the ground as it lies stand, whoever is where one comes on its top: its grid is new (DeepService), or a tide has
-- fallen back.
function Tide.StandStones()
	dropStones()
	local nav = ArenaCore.Nav
	if nav ~= liftedOn then
		table.clear(lifted)
		liftedOn = nav
	end
	for _, slab in coreTide.Course(RoundService.MapName, lent.Stage()) do
		if not slab.IsAfter or not (slab.IsWaves or fallen > 0) then continue end
		table.insert(stones, slab)
		if nav then coreTide.Lift(nav, slab, liftedStones) end
	end
	if #stones == 0 then return end
	lent.Stand(stones)
	standBuried(stones)
end

-- The crowd is kept as small as the platforms bear, by how many stand on them.
local function capCrowd(thinSeconds: number?)
	local count = 0
	for _ in CharactersQuery do
		count += 1
	end
	local most, every = DeepCore.TideAlive(boss, count)
	RoundService.CapPour(most, every, if DeepCore.TIDE_TAKES_BACK then thinSeconds else nil)
end

-- The platforms of the ground as it is, for giant `number`: false where there is none.
local function ready(number: number): boolean
	local all = coreTide.Course(RoundService.MapName, lent.Stage())
	if #all == 0 then return false end
	boss = number
	course = all
	readPlaces(all)
	table.clear(fellSince)
	table.clear(moved)
	table.clear(outFor)
	table.clear(outSince)
	table.clear(isDryOut)
	table.clear(thrown)
	table.clear(settled)
	table.clear(stoodFor)
	table.clear(sinking)
	holdSinks = 0
	table.clear(cleared)
	table.clear(drowned)
	table.clear(crushed)
	isScene, hadScene = false, false
	return true
end

local function go(to: number, seconds: number)
	phase, since = to, seconds
	tell(nil)
end

-- None of it is left: at once, whatever it was at. `isFallen`: it ran back to its end, and what comes after him stands.
function Tide.Drop(isFallen: boolean?)
	if phase == EPhases.Gone then return end
	letCome()
	RoundService.CapPour(nil)
	isStanding = false
	body = nil
	table.clear(sinking)
	table.clear(stoodFor)
	restand()
	lent.MovePlates(math.huge)
	settleDowned()
	table.clear(crushed)
	if isFallen and fallen ~= boss then
		fallen = boss
		Tide.StandStones()
	end
	-- Its seconds say how it ended: a whole fall's, or none.
	phase, since = EPhases.Gone, if isFallen then coreTide.Length(EPhases.Fall, boss) else 0
	tell(nil)
	since, boss, course = 0, 0, {}
end

-- The ground goes: nothing of any tide on it is left.
function Tide.Clear()
	isScene, hadScene = false, false
	Tide.Drop()
	dropStones()
	fallen = 0
end

local function tellOfHim(number: number)
	if not ready(number) then return end
	isHolding = true
	RoundService.HoldBossArrival(true, HOLDER)
	capCrowd(Tune.THINS)
	go(EPhases.Told, 0)
end

-- A giant is here, told of or not: the lava comes in his entrance.
local function arrive(entity: any, number: number)
	if phase ~= EPhases.Told and not ready(number) then return end
	letCome()
	dropStones()
	fallen = 0
	boss, body = number, entity
	isStanding = true
	restand()
	standEverybody()
	drawDowned(true)
	lent.MovePlates(nil)
	-- Told of, they have been going since: the last of them now.
	capCrowd(Tune.THINS)
	go(EPhases.Rise, 0)
end

local function fall(isKilled: boolean)
	body = nil
	-- Nothing comes until the floor is whole again (Drop).
	RoundService.CapPour(0)
	stonesAt = coreTide.StonesAt(course, boss)
	-- Taken off, there is no death to wait for.
	go(EPhases.Fall, if isKilled then 0 else Shared.FALLS_AT[boss] or 0)
end

-- His death plays as scene `sceneId` from now: it falls back in it. Before any client begins it, whoever stands where he comes down is
-- stood elsewhere.
local function beginScene(death: giantScenes.TScene)
	local falls = Shared.FALLS_AT[boss] or 0
	isScene, hadScene = true, true
	stonesAt = coreTide.StonesAt(course, boss)
	RoundService.CapPour(0)
	for index, number in if death.Under then death.Under[RoundService.MapName] or {} else {} do
		crushed[number] = falls + giantScenes.BREAKS[math.min(index, #giantScenes.BREAKS)]
	end
	-- Whoever is down lies on until his kill: off a platform that goes meanwhile.
	for _, player in Players:GetPlayers() do
		if CharacterService.FellAt(player) then moved[player] = true end
	end
	go(EPhases.Fall, falls - giantScenes.RealAt(death, death.Falls or 0))

	local off: { BasePart } = {}
	for _, root in CharactersQuery do
		local slab = slabUnder(root.Position)
		if slab and crushed[slab.Number] and not root.Anchored then table.insert(off, root) end
	end
	if #off == 0 then return end
	local taken = takenNow()
	for _, root in off do
		local place = placeFor(root.Position, taken)
		if not place then continue end
		table.insert(taken, place)
		standAt(root, place)
	end
end

-- The second of the fall the match has it at once the scene is over: skipped before he came down, he is down.
local function secondNow(): number
	return if isScene then math.max(since, Shared.FALLS_AT[boss] or 0) else since
end

-- The scene is over, run out or skipped, and the match goes on: what is left of the fall runs in its time.
local function endScene()
	isScene = false
	if phase == EPhases.Fall then
		-- He never came down on them.
		if since < (Shared.FALLS_AT[boss] or 0) then table.clear(crushed) end
		since = math.max(since, Shared.FALLS_AT[boss] or 0)
		restand()
		-- Every client's own ran beside it: the same second for all, and for whoever came in under the scene.
		tell(nil)
	end
	lent.EndFlood()
	local left: { [BasePart]: Player } = {}
	for entity, root in CharactersQuery do
		local player = getPlayerFromCharacterEntity(entity)
		local slab = if #standing > 0 then slabUnder(root.Position) else nil
		local isOnStone = coreTide.SlabAt(stones, root.Position.X, root.Position.Z) ~= nil
		if player and not isOnStone and not (slab and leftOf(slab) > Tune.GOES_SOON) then left[root] = player end
	end
	lent.StandDry(left)
end

-- The Core's flood runs back, and it with that.
function Tide.Ebb()
	local from = Shared.FALLS_AT[boss] or 0
	if phase == EPhases.Fall and since < from - 0.5 then go(EPhases.Fall, from) end
end

BossIntroService.OnArriving:Connect(function(entity: any, enemyData: any)
	local number = DeepCore.NumberOf(enemyData.Id)
	if number and lent.Stage() > 0 then arrive(entity, number) end
end)

BossIntroService.OnScene:Connect(function(sceneId: number, instanceId: number)
	local _, death = StoryScenesCore.GiantFall(sceneId)
	local giant = body
	if not death or phase == EPhases.Gone or giant == nil or not EnemyWorld:contains(giant) then return end
	if EnemyWorld:get(giant, Components.InstanceId) == instanceId then beginScene(death) end
end)

EnemiesService.OnEnemyRemoving:Connect(function(entity: any, isKilled: boolean?)
	if body == nil or entity ~= body then return end
	-- It fell in his scene.
	if hadScene then
		body = nil
		return
	end
	fall(isKilled == true and RoundService.State == RoundService.ERoundState.Fighting)
end)

local function stepTold()
	throwLate()
	if isHolding and since >= Shared.TOLD - RoundCore.BOSS_ARRIVE_SECONDS then letCome() end
	-- The run was stopped, jumped elsewhere or is in a rest: nobody comes, or not now.
	if not RoundService.BossDue() or RoundService.State ~= RoundService.ERoundState.Fighting then Tide.Drop() end
end

-- It runs back: each platform goes a while after, with nobody left on one that stands over the ground's own lava, and the stones
-- stand.
local function stepFall(dt: number)
	if since >= coreTide.Length(phase, boss) then
		Tide.Drop(true)
		return
	end
	if fallen ~= boss and since >= stonesAt then
		fallen = boss
		Tide.StandStones()
	end
	if isScene and since >= (Shared.FALLS_AT[boss] or 0) then lent.EndFlood() end
	lookLeft -= dt
	if lookLeft > 0 then return end
	lookLeft = Tune.LOOK_SECONDS
	local isDue = false
	for _, slab in standing do
		-- Nobody moves under a scene: they are seen to as it ends.
		if isScene or cleared[slab] or since < coreTide.GoesAt(slab, boss) - Tune.CLEARS then continue end
		cleared[slab] = true
		isDue = true
	end
	if isDue then
		local sent: { [BasePart]: Player } = {}
		for entity, root in CharactersQuery do
			local player = getPlayerFromCharacterEntity(entity)
			local slab = slabUnder(root.Position)
			-- The Core's ending may have stood somebody beside a full platform.
			local isDone = if slab then cleared[slab] else Shared.GOES_FROM[boss] ~= nil
			if player and isDone then sent[root] = player end
		end
		lent.ThrowDry(sent, Tune.CLEAR_SECONDS)
	end
	local count = #standing
	restand()
	-- The last flood runs back, and those it took come up again.
	if #standing > count then standBuried(standing) end
	lent.MovePlates(coreTide.Front(RoundService.MapName, phase, math.max(since - Tune.PLATE_BACK, 0), boss))
	settleDowned()
end

local function stepUp(dt: number)
	lookLeft -= dt
	local looked = if lookLeft <= 0 then Tune.LOOK_SECONDS - lookLeft else nil
	if looked then
		lookLeft = Tune.LOOK_SECONDS
		restand()
		capCrowd()
		standNew()
		drawDowned()
		stepOuts(looked)
	end
	stepSinks(dt, looked)
end

-- His platforms wait for The Core's ending (GOES_FROM): with that skipped there is nothing to wait for once the floor is whole.
local function skipWait()
	local goes = Shared.GOES_FROM[boss]
	if not hadScene or isScene or not goes then return end
	local whole = math.max((Shared.FALLS_AT[boss] or 0) + Shared.FALLS, stonesAt)
	if since >= whole and since < goes - Tune.CLEARS then go(EPhases.Fall, goes - Tune.CLEARS) end
end

-- Game seconds until it has run back, 0 with none on: as a giant's kill goes through, whichever of its listeners asks.
function Tide.FallLeft(): number
	if phase == EPhases.Gone then return 0 end
	local at = if phase == EPhases.Fall then secondNow() else 0
	local goes = Shared.GOES_FROM[boss]
	local whole = math.max((Shared.FALLS_AT[boss] or 0) + Shared.FALLS, stonesAt)
	-- What of the wait for a scene is left out (skipWait).
	local skips = if hadScene and goes then math.max(goes - Tune.CLEARS - math.max(at, whole), 0) else 0
	return math.max(coreTide.Length(EPhases.Fall, boss) - at - skips, 0)
end

-- Once a frame, `dt` of real time: his entrance and the scene of his death hold the match's clocks and not this.
function Tide.Step(dt: number)
	if isScene and not CutsceneService.IsPlaying() then endScene() end
	if phase == EPhases.Gone then
		if TimeCore.IsPaused or lent.Stage() == 0 then return end
		if RoundService.State ~= RoundService.ERoundState.Fighting then return end
		local number, isHeld = RoundService.BossDue()
		if number and not isHeld and DeepCore.BossOf(number) then tellOfHim(number) end
		return
	end
	local isEntrance = phase == EPhases.Rise and CutsceneService.IsPlaying()
	local passed = if isEntrance or isScene then dt elseif TimeCore.IsPaused then 0 else TimeCore.GetDeltaTime(dt)
	since += passed
	-- He may be a moment late (a blast still rolling, no room for him): the word stands as it is.
	if phase == EPhases.Told then since = math.min(since, Shared.TOLD) end
	if not isStanding and since >= Shared.STANDS then
		isStanding = true
		restand()
	end
	if phase == EPhases.Rise then
		-- Run out or skipped, the match is let go of: it lies.
		if isEntrance then return end
		standEverybody()
		capCrowd()
		go(EPhases.Up, 0)
	elseif passed <= 0 then
		return
	elseif phase == EPhases.Told then
		stepTold()
	elseif phase == EPhases.Fall then
		stepFall(passed)
		skipWait()
	else
		stepUp(passed)
	end
end

-- Who comes in later.
function Tide.Tell(player: Player)
	if phase == EPhases.Gone then
		if fallen == 0 then return end
		-- The stones that came up as it fell: it has fallen, and is over.
		local length = coreTide.Length(EPhases.Fall, fallen)
		lent.TellOne(player, EDeepActs.Tide, fallen, Vector3.new(EPhases.Fall, 0, 0), length)
		lent.TellOne(player, EDeepActs.Tide, fallen, Vector3.new(EPhases.Gone, 0, 0), length)
		return
	end
	tell(player)
	for number, one in sinking do
		lent.TellOne(player, EDeepActs.Sink, number, Vector3.zero, one.Since)
	end
	-- Their bodies still lie where they went down.
	for downed in moved do
		local fell = CharacterService.FellAt(downed)
		if not fell then continue end
		tellPile(player, downed, fell.Position - Vector3.yAxis * Tune.ROOT_HEIGHT, Tune.PILE_SECONDS.Min)
	end
end

return Tide
