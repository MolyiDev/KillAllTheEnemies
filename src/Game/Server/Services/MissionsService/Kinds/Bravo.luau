-- Rescue Bravo (PlanMissions.md section 2, "Rescue Bravo, decided"): the four stand shut in the meteor's crystal, seen from
-- the landing, and only the breaker opens them. It comes down as the first wave opens. Each stage frees one: three
-- monsters come carrying a piece of its key, each killed sends its piece flying in by itself, and with the three in it
-- opens a crystal (breakerTune's beats), its hammer striking once a piece. The crystals raise the dead all through that
-- (Tags.Cursed: they pay nothing), each more of them than the last (breakerTune.ANGER), and the last two answer the ray's
-- strikes with a Stone Colossus out of the sand. A trooper out goes with the squad for the rest of the run (Troopers).
--
-- A carrier taken off the map with no kill (the console's `wave`, the cap) comes again, so a stage cannot hang; and only
-- kills move it, so one monster kept alive gets nobody further. Nothing here can be lost: the breaker takes no blows.
-- The run's events, upgrade pod and bosses come on top of it as in any run: it holds its floor (mapRoom), and under a boss
-- or a rest no carrier comes, no opening begins and nothing is raised.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local jecs = require(ReplicatedStorage.Packages.jecs)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local Troopers = require(script.Parent.Parent.Troopers)
local BossIntroService = require(script.Parent.Parent.Parent.BossIntroService)
local EconomyService = require(script.Parent.Parent.Parent.EconomyService)
local EnemiesService = require(script.Parent.Parent.Parent.EnemiesService)
local NavService = require(script.Parent.Parent.Parent.NavService)
local RoundService = require(script.Parent.Parent.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local Foot = require(script.Parent.Parent.Parent.Parent.Utils.navFoot)
local arenaMap = require(script.Parent.Parent.Parent.Parent.Utils.arenaMap)
local mapRoom = require(script.Parent.Parent.Parent.Parent.Utils.mapRoom)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local ServerNetworkMissions = NetworkMeta.Server.Missions

-- A trooper freed pays what one of the run's events does: the Gold Zombie's jackpot for the same wave and party
-- (RoundCore.GetTreasurePot, Balance.md section 9), everybody alike.
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local PRIZE = if GOLD_ZOMBIE then GOLD_ZOMBIE.Treasure else nil
local ALL_ENEMIES = DataCore.Enemies.All
-- What a crystal answers a strike with.
local COLOSSUS = DataCore.Enemies.ById[EEnemiesIds.StoneColossus]
local TOTAL = #TutorialCore.BRAVO

local Tune = table.freeze({
	-- The breaker is let fall this long after the first wave opens.
	FALLS_AFTER = 3,
	-- What a crystal walls for the crowd (a share of its foot) and holds off whatever else lands (studs past it).
	WALL_SHARE = 0.9,
	HOLD_PAST = 2,
	-- Off a map with a site of its own (breakerTune.SITES): floors tried for the four, and turns round them for the breaker.
	SITE_TRIES = 60,
	-- His hole's mouth and a body's half past it (boreHoles' Den), and the floor kept with what it threw up round it.
	DEN_FOOT = 9.5,
	DEN_ROOM = 14,
	SITE_TURNS = 16,
	SITE_ROOM = Vector3.new(30, 14, 30),
	BREAKER_ROOM = Vector3.new(22, 14, 22),
	ROOM_LIFT = 1.5,
	-- The carriers: all of a stage's at once, from a floor this far from a player, each this many times the wave's health.
	-- One gone with no kill comes again after AGAIN_SECONDS.
	CARRY_MIN_STUDS = 34,
	CARRY_MAX_STUDS = 62,
	CARRY_HEALTH = 4,
	AGAIN_SECONDS = 1.5,
	-- The dead raised while it opens a crystal (how many: breakerTune.ANGER, this much more of it an extra player, at most
	-- RAISE_MOST at once): round the crystal being opened, RAISE_MIN to RAISE_MAX studs off it, a little tougher than the wave's.
	RAISE_PER_PLAYER = 0.5,
	RAISE_MOST = 24,
	RAISE_MIN_STUDS = 12,
	RAISE_MAX_STUDS = 26,
	RAISE_STEP = 3,
	RAISE_TRIES = 8,
	RAISED_HEALTH = 1.1,
	RAISED_DAMAGE = 1,
	-- The big one a crystal answers a strike with: this far off it, ANSWER_CLEAR studs or more off the ray, on level floor
	-- ANSWER_FOOT each way with nothing between them past the crystal's own foot; of the floors found, the one nearest the
	-- squad that leaves whoever is nearest it ANSWER_OFF studs, so it is seen and nobody stands on it.
	ANSWER_MIN_STUDS = 17,
	ANSWER_MAX_STUDS = 25,
	ANSWER_CLEAR = 10,
	ANSWER_FOOT = 4,
	ANSWER_OFF = 9,
	-- What one nearer than that counts as further: taken only with no other.
	ANSWER_LAST = 1000,
	ANSWER_TRIES = 60,
	-- A crystal's burst runs out this fast and takes what it raised; the last one's every body on the map but a boss.
	BURST_SPEED = 70,
	LAST_SETTLE_SECONDS = 4.5,
	-- How far off its crystal a trooper may come out.
	OUT_MOST = 26,
})

type TOpening = {
	Who: number,
	At: number,
	RaiseAt: number,
	Anger: breakerTune.TAnger,
	-- How many of the strikes it answers are, and the big ones whose crack is running: where and when.
	Answered: number,
	Due: { { At: number, Spot: vector } },
}
-- A body a burst will reach: the game clock it goes at, and whose kill it is.
type TDoomed = { At: number, By: jecs.Entity<any>? }
type TSite = {
	-- Each trooper's crystal, by number: its foot and how it is turned; and the middle of the four.
	Crystals: { vector },
	Yaws: { number },
	Middle: vector,
	Breaker: vector,
	BreakerYaw: number,
	-- What each crystal and the breaker wall.
	Nodes: { [number]: { number } },
	BreakerNodes: { number },
}

local Bravo = {}

Bravo.Name = "Bravo"
Bravo.Without = nil :: string?
Bravo.IsWon = nil :: (() -> boolean)?
Bravo.ComesBack = nil :: number?

local BREAKER_KEY = "Breaker"
local DEN_KEY = "BravoDen"

local site: TSite? = nil
-- The floor walled round the hole he hid in.
local denNodes: { number } = {}
-- The game clock the breaker is let fall at (nil until the first wave opens) and lands at (nil until it falls).
local fallsAt: number? = nil
local landsAt: number? = nil
local isLanded = false
local freed = 0
local stage = 0
local pieces = 0
-- This stage's carriers, their bodies, and the clock the ones missing come at.
local carriers: { [jecs.Entity<any>]: number } = {}
local carriersDue = 0
local comesAt = 0
-- The last piece locks in at this clock, and the opening it begins.
local locksAt: number? = nil
local opening: TOpening? = nil
-- Whose kill brought the last piece: its burst's kills are theirs.
local lastBy: Player? = nil
local brood: { [jecs.Entity<any>]: boolean } = {}
local doomed: { [jecs.Entity<any>]: TDoomed } = {}
local settlesAt = 0
local random = Random.new()
local reusablePool: { TData.TEnemy } = {}
local reusableBodies: { jecs.Entity<any> } = {}
local reusableKilled: { [any]: { jecs.Entity<any> } } = {}
-- reusableKilled's key for a kill that is nobody's.
local NOBODY = {}

local function crystalKey(who: number): string
	return `BravoCrystal{who}`
end

local function footOf(): number
	return TutorialCore.CRYSTAL_FOOT * TutorialCore.BRAVO_SIZE
end

-- Whether trooper `who` is out.
local function isFree(who: number): boolean
	for i = 1, freed do
		if breakerTune.ORDER[i] == who then return true end
	end
	return false
end

local function freeMask(): number
	local mask = 0
	for i = 1, freed do
		mask += bit32.lshift(1, breakerTune.ORDER[i] - 1)
	end
	return mask
end

-- A boss up or a rest owed or open: the mission eases off.
local function isEasedOff(): boolean
	return RoundService.IsBossTime() or RoundService.IsRestTime()
end

local function tellSite(player: Player?)
	local here = site
	if not here then return end
	local left = if isLanded then 0 elseif landsAt then math.max(landsAt - TimeCore.GameClock, 0.01) else -1
	local crystals: any, breaker: any = here.Crystals, here.Breaker
	if player then
		ServerNetworkMissions.BravoSet.Fire(
			player,
			crystals,
			here.Yaws,
			breaker,
			here.BreakerYaw,
			left,
			freeMask(),
			pieces
		)
	else
		ServerNetworkMissions.BravoSet.FireAll(crystals, here.Yaws, breaker, here.BreakerYaw, left, freeMask(), pieces)
	end
end

local function tellCarriers(player: Player?)
	local ids = {}
	for entity in carriers do
		local id = if EnemyWorld:contains(entity) then EnemyWorld:get(entity, Components.InstanceId) else nil
		if id then table.insert(ids, id) end
	end
	if player then
		ServerNetworkMissions.BravoCarriers.Fire(player, ids)
	else
		ServerNetworkMissions.BravoCarriers.FireAll(ids)
	end
end

-- ============================== Where they stand

local function floorAt(x: number, z: number, y: number): vector?
	local floorY = ArenaCore.GetFloorY(x, z, y + 4)
	return if floorY and math.abs(floorY - y) <= Tune.RAISE_STEP then vector.create(x, floorY, z) else nil
end

-- Open floor for the four and the breaker near the squad, on a map with no site of its own: nil with none found.
local function findSite(): (vector?, vector?)
	for _ = 1, Tune.SITE_TRIES do
		local middle = RoundService.PickSpawnPosition(20, 90)
		if not middle then return nil, nil end
		if not mapRoom.IsClear(middle, Tune.SITE_ROOM, Tune.ROOM_LIFT) then continue end
		local from = random:NextNumber(0, 2 * math.pi)
		for turn = 1, Tune.SITE_TURNS do
			local angle = from + turn / Tune.SITE_TURNS * 2 * math.pi
			local at = floorAt(
				middle.x + math.sin(angle) * breakerTune.APART,
				middle.z + math.cos(angle) * breakerTune.APART,
				middle.y
			)
			if at and mapRoom.IsClear(at, Tune.BREAKER_ROOM, Tune.ROOM_LIFT) then return middle, at end
		end
	end
	return nil, nil
end

-- The hole he hid in, open where the opening left it (Client/Utils/storyRemains): nobody of the crowd walks over it and
-- nothing is set down on it, until he comes out of the sand.
local function wallDen()
	local at = StoryScenesCore.HoleOn(EStoryScenes.BrokenOpening, RoundService.MapName)
	if not at or #denNodes > 0 then return end
	local den = vector.create(at.X, at.Y, at.Z)
	denNodes = Foot.Wall(den, Tune.DEN_FOOT)
	mapRoom.Hold(DEN_KEY, den, Tune.DEN_ROOM)
end

local function freeDen()
	Foot.Free(denNodes)
	mapRoom.Free(DEN_KEY)
end

-- Stands the four and holds the breaker's floor. False while there is no floor for them yet.
local function place(): boolean
	if not ArenaCore.Nav then return false end
	local own = breakerTune.SITES[RoundService.MapName]
	local middle: vector?, breaker: vector? = nil, nil
	if own then
		middle = floorAt(own.Bravo.X, own.Bravo.Z, own.Bravo.Y)
		breaker = floorAt(own.Breaker.X, own.Breaker.Z, own.Breaker.Y)
	end
	if not middle or not breaker then
		middle, breaker = findSite()
	end
	if not middle or not breaker then return false end

	-- As the tutorial has them, strung out toward the pit; with no site, toward the breaker.
	local middle3 = Vector3.new(middle.x, middle.y, middle.z)
	local breaker3 = Vector3.new(breaker.x, breaker.y, breaker.z)
	local isOwn = own ~= nil and math.abs(middle.x - own.Bravo.X) < 0.1 and math.abs(middle.z - own.Bravo.Z) < 0.1
	if own and isOwn then arenaMap.MoveStall(StoryScenesCore.ShopBy(RoundService.MapName) or Vector3.zero) end
	local crystals: { vector }, yaws: { number }, nodes = {}, {}, {}
	local foot = footOf()
	for who, crystal in TutorialCore.BravoCrystals(middle3, if own and isOwn then own.Faces else breaker3) do
		local at = vector.create(crystal.At.X, middle.y, crystal.At.Z)
		crystals[who] = at
		yaws[who] = crystal.Yaw
		nodes[who] = Foot.Wall(at, foot * Tune.WALL_SHARE)
		mapRoom.Hold(crystalKey(who), at, foot + Tune.HOLD_PAST)
	end
	mapRoom.Hold(BREAKER_KEY, breaker, breakerTune.HOLD)
	site = {
		Crystals = crystals,
		Yaws = yaws,
		Middle = middle,
		Breaker = breaker,
		BreakerYaw = math.atan2(middle.x - breaker.x, middle.z - breaker.z),
		Nodes = nodes,
		BreakerNodes = {},
	}
	wallDen()
	tellSite()
	return true
end

-- ============================== The key's carriers

-- One more of the stage's carriers comes on. False with no room or floor for it yet.
local function bringCarrier(): boolean
	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local enemyData = EnemiesService.Room(RoundCore.Draw(reusablePool, weight, random:NextNumber()), reusablePool)
	local at = RoundService.PickSpawnPosition(Tune.CARRY_MIN_STUDS, Tune.CARRY_MAX_STUDS)
	if not enemyData or not at or not RoundService.MakeRoom(1) then return false end
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	local instanceId, entity =
		EnemiesService.Spawn(enemyData.Id, at, healthScale * Tune.CARRY_HEALTH, damageScale, speedScale)
	if not instanceId or not entity then return false end
	EnemiesService.ShowBodyToEveryone(instanceId)
	carriers[entity] = instanceId
	return true
end

local function stepCarriers(now: number)
	if carriersDue <= 0 or now < comesAt or isEasedOff() then return end
	local isTold = false
	while carriersDue > 0 and bringCarrier() do
		carriersDue -= 1
		isTold = true
	end
	if carriersDue > 0 then comesAt = now + Tune.AGAIN_SECONDS end
	if isTold then tellCarriers() end
end

-- ============================== The opening

local function pickRaise(at: vector): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	for _ = 1, Tune.RAISE_TRIES do
		local angle = random:NextNumber(0, 2 * math.pi)
		local radius = random:NextNumber(Tune.RAISE_MIN_STUDS, Tune.RAISE_MAX_STUDS)
		local x, z = at.x + math.cos(angle) * radius, at.z + math.sin(angle) * radius
		local node = ArenaCore.NodeAt(nav, x, at.y + Tune.RAISE_STEP, z, 0)
		if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then continue end
		local y = ArenaCore.NodeHeight(nav, node)
		if math.abs(y - at.y) <= Tune.RAISE_STEP then return vector.create(x, y, z) end
	end
	return nil
end

local function raise(one: TOpening, now: number)
	one.RaiseAt = now + breakerTune.RAISE_EVERY
	local here = site
	if not here or isEasedOff() then return end
	local anger = one.Anger
	local more = 1 + Tune.RAISE_PER_PLAYER * math.max(#Players:GetPlayers() - 1, 0)
	local alive = 0
	for _ in brood do
		alive += 1
	end
	local wanted = math.min(math.round(anger.Count * more), math.round(anger.Most * more) - alive, Tune.RAISE_MOST)
	if wanted <= 0 then return end

	local round = math.max(RoundService.Round, 1)
	local weight = RoundCore.GetPool(round, RoundService.MapName, ALL_ENEMIES, reusablePool)
	local healthScale, damageScale, speedScale = RoundCore.GetScales(round)
	RoundService.MakeRoom(wanted)
	local spots: { vector } = {}
	for _ = 1, wanted do
		if not EnemiesService.HasRoom() then break end
		local enemyData = EnemiesService.Room(RoundCore.Draw(reusablePool, weight, random:NextNumber()), reusablePool)
		local at = pickRaise(here.Crystals[one.Who])
		if not enemyData or not at then continue end
		local instanceId, entity = EnemiesService.Spawn(
			enemyData.Id,
			at,
			healthScale * Tune.RAISED_HEALTH,
			damageScale * Tune.RAISED_DAMAGE,
			speedScale
		)
		if not instanceId or not entity then break end
		EnemyWorld:add(entity, Tags.Cursed)
		brood[entity] = true
		table.insert(spots, at)
	end
	if #spots > 0 then ServerNetworkMissions.BravoRaised.FireAll(one.Who, spots :: any, false) end
end

-- How far `at` is from the nearest player standing.
local function awayFromSquad(at: vector): number
	local nearest = math.huge
	for _, player in Players:GetPlayers() do
		local entity = getCharacterEntityFromPlayer(player)
		local root = if entity then World:get(entity, Components.HumanoidRootPart) else nil
		if not root then continue end
		local position = root.Position
		nearest = math.min(nearest, vector.magnitude(vector.create(position.X - at.x, 0, position.Z - at.z)))
	end
	return if nearest == math.huge then 0 else nearest
end

-- The floor's height at `x`, `z`, if it is open and about `y` high.
local function levelAt(nav: ArenaCore.TNavGrid, x: number, y: number, z: number): number?
	local node = ArenaCore.NodeAt(nav, x, y + Tune.RAISE_STEP, z, 0)
	if node == ArenaCore.NO_NODE or buffer.readu8(NavService.Blocked, node) ~= 0 then return nil end
	local height = ArenaCore.NodeHeight(nav, node)
	return if math.abs(height - y) <= 1 then height else nil
end

-- Whether one of the big ones may climb out `radius` studs off the crystal at `at`, that way: room for it, and open floor for
-- the crack that brings it.
local function isOpenTo(nav: ArenaCore.TNavGrid, at: vector, wayX: number, wayZ: number, radius: number): boolean
	local x, z, foot = at.x + wayX * radius, at.z + wayZ * radius, Tune.ANSWER_FOOT
	for step = -1, 1 do
		for across = -1, 1 do
			if not levelAt(nav, x + step * foot, at.y, z + across * foot) then return false end
		end
	end
	for out = footOf() + 2, radius, 2 do
		if not levelAt(nav, at.x + wayX * out, at.y, at.z + wayZ * out) then return false end
	end
	return true
end

-- Where one of the big ones climbs out of the floor round the crystal at `at`: to a side of the ray, nearest the squad.
local function pickAnswer(at: vector, breaker: vector): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local toward = math.atan2(breaker.z - at.z, breaker.x - at.x)
	local best: vector?, bestAway = nil, math.huge
	for _ = 1, Tune.ANSWER_TRIES do
		local off = random:NextNumber(-math.pi, math.pi)
		local radius = random:NextNumber(Tune.ANSWER_MIN_STUDS, Tune.ANSWER_MAX_STUDS)
		if math.cos(off) > 0 and math.abs(math.sin(off)) * radius < Tune.ANSWER_CLEAR then continue end
		local wayX, wayZ = math.cos(toward + off), math.sin(toward + off)
		local x, z = at.x + wayX * radius, at.z + wayZ * radius
		if not isOpenTo(nav, at, wayX, wayZ, radius) then continue end
		local spot = vector.create(x, levelAt(nav, x, at.y, z) or at.y, z)
		local away = awayFromSquad(spot)
		if away < Tune.ANSWER_OFF then
			away += Tune.ANSWER_LAST
		end
		if away < bestAway then
			best, bestAway = spot, away
		end
	end
	return best
end

-- The strikes this crystal answers, as they land; and the big ones whose crack has run its way. They are the wave's own, not
-- its dead: a burst leaves them for the squad and who it freed, but the last one's, which takes everything.
local function stepAnswers(one: TOpening, now: number)
	local strike = one.Anger.Answers[one.Answered + 1]
	local here = site
	if strike and now >= one.At + breakerTune.STRIKES[strike] then
		one.Answered += 1
		local spot = if here
				and COLOSSUS
				and not isEasedOff()
			then pickAnswer(here.Crystals[one.Who], here.Breaker)
			else nil
		if spot then
			table.insert(one.Due, { At = now + breakerTune.ANSWER_SECONDS, Spot = spot })
			ServerNetworkMissions.BravoRaised.FireAll(one.Who, { spot } :: any, true)
		end
	end
	for index = #one.Due, 1, -1 do
		local due = one.Due[index]
		if now < due.At then continue end
		table.remove(one.Due, index)
		RoundService.MakeRoom(1)
		if not COLOSSUS or not EnemiesService.HasRoom() then continue end
		local healthScale, damageScale, speedScale = RoundCore.GetScales(math.max(RoundService.Round, 1))
		EnemiesService.Spawn(COLOSSUS.Id, due.Spot, healthScale, damageScale, speedScale)
	end
end

-- Whether a burst may take `data`'s body: never a boss, nor what an event stood.
local function isTaken(data: TData.TEnemy?): boolean
	return data ~= nil and not data.IsBoss and not data.IsProp and data.Treasure == nil
end

-- Where a trooper comes out of the crystal at `at`, looking out along `yaw`: the first floor that way the others do not wall.
local function outOf(at: vector, yaw: number): vector
	local nav = ArenaCore.Nav
	if not nav then return at end
	for turn = 0, 11 do
		-- The way they look first, then more and more to either side of it.
		local angle = yaw + math.ceil(turn / 2) * (if turn % 2 == 0 then 1 else -1) * math.pi / 6
		for out = 2, Tune.OUT_MOST, 1 do
			local x, z = at.x + math.sin(angle) * out, at.z + math.cos(angle) * out
			local node = ArenaCore.NodeAt(nav, x, at.y + 0.5, z, 1)
			if node == ArenaCore.NO_NODE then break end
			if buffer.readu8(NavService.Blocked, node) == 0 then
				return vector.create(x, ArenaCore.NodeHeight(nav, node), z)
			end
		end
	end
	return at
end

-- Crystal `who` is open (`isPaid` false: the console's end of the stage): its trooper out, paid, its dead gone with it, and
-- the last one's burst takes the crowd.
local function openCrystal(who: number, now: number, isPaid: boolean)
	local here = site
	opening, locksAt = nil, nil
	pieces, carriersDue = 0, 0
	table.clear(carriers)
	freed += 1
	if not here then return end
	local at = here.Crystals[who]
	Foot.Free(here.Nodes[who])
	mapRoom.Free(crystalKey(who))
	-- The floor two of them shared was walled for the one opened alone.
	for other, nodes in here.Nodes do
		if isFree(other) then continue end
		for _, node in Foot.Wall(here.Crystals[other], footOf() * Tune.WALL_SHARE) do
			table.insert(nodes, node)
		end
	end

	local isLast = freed >= TOTAL
	table.clear(reusableBodies)
	if isLast and isPaid then
		for entity, data in EnemyWorld:query(Components.Data) do
			if isTaken(data) then table.insert(reusableBodies, entity) end
		end
	else
		for entity in brood do
			table.insert(reusableBodies, entity)
		end
	end
	local by = if isLast and lastBy then getCharacterEntityFromPlayer(lastBy) else nil
	local longest = 0
	for _, entity in reusableBodies do
		local position = EnemyWorld:get(entity, Components.Position)
		if not position then continue end
		local after = vector.magnitude(position - at) / Tune.BURST_SPEED
		longest = math.max(longest, after)
		doomed[entity] = { At = now + after, By = by }
	end
	table.clear(reusableBodies)
	settlesAt = now + math.max(longest, if isLast then Tune.LAST_SETTLE_SECONDS else breakerTune.SETTLE_SECONDS)

	local takers: { Player }, golds: { number } = {}, {}
	if isPaid and PRIZE then
		local players = Players:GetPlayers()
		local pot = RoundCore.GetTreasurePot(PRIZE, math.max(RoundService.Round, 1), #players)
		local each = math.floor(pot / math.max(#players, 1))
		for _, player in players do
			if each <= 0 then break end
			EconomyService.AddGold(player, each, EEconomySources.Event)
			table.insert(takers, player)
			table.insert(golds, math.min(each, 65535))
		end
	end
	local speed = if isPaid then Tune.BURST_SPEED else 0
	ServerNetworkMissions.BravoFreed.FireAll(who, takers, golds, isLast, speed)
	tellCarriers()
	local way = TutorialCore.BravoCaught(who, Vector3.new(at.x, at.y, at.z), here.Yaws[who]).LookVector
	local out = math.atan2(way.X, way.Z)
	Troopers.Add(who, outOf(at, out), out, now + breakerTune.OUT_SECONDS)
end

local function stepOpening(now: number)
	if locksAt and now >= locksAt and not opening and not isEasedOff() then
		locksAt = nil
		local who = breakerTune.ORDER[stage]
		opening = {
			Who = who,
			At = now,
			RaiseAt = now + breakerTune.FIRST_RAISE,
			Anger = breakerTune.ANGER[stage],
			Answered = 0,
			Due = {},
		}
		ServerNetworkMissions.BravoOpening.FireAll(who, 0)
	end
	local one = opening
	if not one then return end
	if now >= one.At + breakerTune.OPENS_AT then
		openCrystal(one.Who, now, true)
		return
	end
	if now >= one.RaiseAt then raise(one, now) end
	stepAnswers(one, now)
end

-- The bodies a burst has reached, blown apart together: one volley for each player whose burst it is.
local function stepDoomed(now: number)
	if next(doomed) == nil then return end
	table.clear(reusableKilled)
	for entity, fate in doomed do
		if now < fate.At then continue end
		doomed[entity] = nil
		if not EnemyWorld:contains(entity) then continue end
		local by: any = fate.By
		if not by or not World:contains(by) then by = NOBODY end
		local list = reusableKilled[by]
		if not list then
			list = {}
			reusableKilled[by] = list
		end
		table.insert(list, entity)
	end

	for by, list in reusableKilled do
		local toughest = 1
		for _, entity in list do
			toughest = math.max(toughest, EnemyWorld:get(entity, Components.MaxHealth) or 1)
		end
		EnemiesService.KillMultiple(
			if by == NOBODY then nil else by,
			list,
			toughest * EnemiesService.OVERKILL_DAMAGE_RATIO
		)
	end
	table.clear(reusableKilled)
end

-- ============================== The breaker comes down

local function stepBreaker(now: number)
	local here = site
	if isLanded or not here then return end
	if not fallsAt then
		local isOpen = RoundService.Round > 1 or RoundService.State == RoundService.ERoundState.Fighting
		if not isOpen then return end
		fallsAt = now + Tune.FALLS_AFTER
	end
	if not landsAt then
		if now < (fallsAt :: number) then return end
		landsAt = now + breakerTune.FALL_SECONDS
		tellSite()
	elseif now >= landsAt then
		isLanded = true
		here.BreakerNodes = Foot.Wall(here.Breaker, breakerTune.FOOT)
	end
end

-- ============================== A stage (MissionsService/Types)

function Bravo.Done(): number
	return freed
end

-- The carriers of piece one to three of trooper `index`'s key come on.
function Bravo.Start(index: number): (boolean, string?)
	if stage ~= 0 then return false, "a crystal is being opened." end
	if not site then return false, "no room was found for Bravo's crystals." end
	if not isLanded or TimeCore.GameClock < (landsAt or 0) + breakerTune.BOOT_SECONDS then
		return false, "the breaker is not down yet."
	end
	stage = index
	-- One cleared under its players (the console's `wave`) comes again from nothing.
	pieces = 0
	carriersDue = breakerTune.PIECES
	comesAt = 0
	return true
end

function Bravo.IsOn(): boolean
	return stage ~= 0
end

function Bravo.Settles(): number
	return settlesAt
end

function Bravo.SendState(player: Player)
	tellSite(player)
	tellCarriers(player)
	local one = opening
	if one then ServerNetworkMissions.BravoOpening.Fire(player, one.Who, TimeCore.GameClock - one.At) end
end

-- The four in their crystals, before the first wave and in the opening.
function Bravo.Lay()
	if not site then place() end
end

function Bravo.Step(now: number, dt: number)
	stepDoomed(now)
	if not site and not place() then return end
	stepBreaker(now)
	if stage ~= 0 then
		stepCarriers(now)
		stepOpening(now)
		if freed >= stage then stage = 0 end
	end
	Troopers.Step(now, dt, RoundService.IsRestTime())
end

-- The console's end of it: the stage's trooper is out, and pays nobody.
function Bravo.Sink()
	if stage ~= 0 then openCrystal(breakerTune.ORDER[stage], TimeCore.GameClock, false) end
end

function Bravo.Reset()
	local here = site
	site = nil
	if here then
		for who = 1, TOTAL do
			Foot.Free(here.Nodes[who])
			if not isFree(who) then mapRoom.Free(crystalKey(who)) end
		end
		Foot.Free(here.BreakerNodes)
		mapRoom.Free(BREAKER_KEY)
		arenaMap.MoveStall(Vector3.zero)
	end
	freeDen()
	Troopers.Clear()
	table.clear(carriers)
	table.clear(brood)
	table.clear(doomed)
	fallsAt, landsAt, locksAt, opening, lastBy = nil, nil, nil, nil, nil
	isLanded = false
	freed, stage, pieces, carriersDue, comesAt, settlesAt = 0, 0, 0, 0, 0, 0
end

-- The console's `mission fuel`: a carrier's piece flies in by itself. Returns whether there was one to.
function Bravo.AddPiece(): boolean
	local entity = next(carriers)
	if not entity then return false end
	EnemiesService.Kill(nil, entity, 1)
	return true
end

-- Every kill is heard, the cursed ones too, and none is taken: a carrier's pays as any body's.
EnemiesService.AddKillTaker(function(enemyEntity, _data: TData.TEnemy?, position: vector?, killer: Player?): boolean
	Troopers.HeardKill(enemyEntity, killer)
	if not carriers[enemyEntity] then return false end
	carriers[enemyEntity] = nil
	pieces += 1
	if killer then lastBy = killer end
	local here = site
	local from = position or (if here then here.Breaker else vector.zero)
	ServerNetworkMissions.BravoPiece.FireAll(pieces, from :: any, killer)
	if pieces >= breakerTune.PIECES then locksAt = TimeCore.GameClock + breakerTune.FLY_SECONDS end
	return false
end)

-- He comes out of the sand: the floor has fallen back into his hole.
BossIntroService.OnArriving:Connect(freeDen)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>)
	doomed[enemyEntity] = nil
	brood[enemyEntity] = nil
	-- Taken off the map with no kill: another comes.
	if not carriers[enemyEntity] then return end
	carriers[enemyEntity] = nil
	carriersDue += 1
	comesAt = TimeCore.GameClock + Tune.AGAIN_SECONDS
end)

return Bravo
