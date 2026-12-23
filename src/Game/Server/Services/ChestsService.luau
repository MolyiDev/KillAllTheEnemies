-- The run's chests that are no event's (PlanEvents.md section 12; ChestsCore): one turns up somewhere on the map every
-- so often and stands a while for anyone to buy with their run Gold (each player's price climbing with every chest they
-- open), and a boss leaves a chest for each player by their share of its damage, only theirs to open, opening itself
-- for them if they never come. Opening one is a held prompt; it rattles and pops, the server granting its relic out of
-- its mouth as it does (RelicsService) and a boss's Gold and Gems with it. Never an event: the one-at-a-time rule of
-- events and the upgrade pod leaves it alone. Every chest's opening, an event's too, stands a ward round it until its
-- find has landed (Ward).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local RelicsService = require(script.Parent.RelicsService)
local RoundService = require(script.Parent.RoundService)
local WeaponPadService = require(script.Parent.WeaponPadService)
local Shockwave = require(script.Parent.EventsService.Shockwave)
local levelFloor = require(script.Parent.Parent.Utils.levelFloor)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local navFoot = require(script.Parent.Parent.Utils.navFoot)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local ChestsCore = require(ReplicatedStorage.Shared.Core.ChestsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local chestShapes = require(ReplicatedStorage.Shared.Utils.chestShapes)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkChests = Network.Server.Chests
local ClientNetworkChests = Network.Client.Chests

local Layout = ChestsCore.Tune
local GOLD_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
local GEM_ZOMBIE = DataCore.Enemies.ById[EEnemiesIds.GemZombie]
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- Where a chest on the map turns up: of up to CANDIDATES floors a player can walk to (drawn from NODE_TRIES at
	-- random), the one farthest from the chests standing, at least SPACING from each and CLEAR from every player, its
	-- floor level (within LEVEL) out to FOOTPRINT every way, the map clear of a ROOM box over it (mapRoom) and no part
	-- rising WALL_LIFT over its floor (within WALL_HEIGHT) nearer than WALL_GAP, flat to its footprint. With none that far
	-- from the walls, the roomiest of them.
	CANDIDATES = 10,
	NODE_TRIES = 60,
	SPACING = 40,
	CLEAR = 24,
	FOOTPRINT = 3.5,
	LEVEL = 0.6,
	ROOM = Vector3.new(8, 5, 8),
	ROOM_LIFT = 0.4,
	WALL_GAP = 12,
	WALL_LIFT = 1.5,
	WALL_HEIGHT = 10,
	-- A map chest looks out over the most open floor round it (FACE_RAYS rays FACE_HEIGHT up, out to FACE_REACH: away
	-- from the nearer walls), a way at random with nothing that near.
	FACE_REACH = 30,
	FACE_HEIGHT = 2.5,
	FACE_RAYS = 24,
	-- A boss's chest stands BOSS_RING out (ChestsCore) or, with no floor there, at one of these distances instead.
	RING_TRIES = table.freeze({ 0, -5, 6, -9, 11 }),
	-- Its prompt's reach is measured flat from its feet, with this much slack for a press in flight.
	REACH_SLACK = 2,
	-- A chest starting to open throws the monsters round it out past its ward and lets them go dazed (the treasure
	-- hunt's): the user, 2026-12-19, "the moment it is bought, not when it opens".
	THROW = table.freeze({
		Reach = 15,
		Past = 4,
		Step = 3,
		Tries = 3,
		Up = 22,
		Seconds = 0.45,
		Daze = 0.35,
		DazeSeconds = 2.5,
	}),
	-- A ward falling shoves the crowd pressed on it off its edge (WARD_SHOVE past its radius, out Past more), so nobody
	-- inside is bitten the frame it is gone.
	WARD_SHOVE = 4,
	WARD_FALL = table.freeze({
		Past = 3,
		Step = 3,
		Tries = 2,
		Up = 10,
		Seconds = 0.3,
		Daze = 0.5,
		DazeSeconds = 0.8,
	}),
})

local ChestsService = {}

type TChest = {
	Id: number,
	Grade: number,
	-- The wave it came on (its price) and, for a boss's, the only player who may open it.
	Round: number,
	Owner: Player?,
	Feet: vector,
	Yaw: number,
	-- Game clock it sinks (a map chest) or opens itself for its owner (a boss's) at.
	EndsAt: number,
	-- Once opened: by whom, the game clock it pops at, and what it throws them then (credited as it opened).
	Opener: Player?,
	PopsAt: number,
	Gold: number,
	Gems: number,
	-- A boss's: the grade its Gold is paid by, its owner's damage alone.
	GoldGrade: number,
}

local chests: { [number]: TChest } = {}
local nextId = 0
-- Each player's chests opened this run: their price climbs with them.
local opened: { [Player]: number } = {}
-- Game clock the next map chest turns up at (math.huge until the run's first is timed).
local nextChestAt = math.huge
-- A boss's chests due to come up: where it fell, the game clock, and each player's grade, the one its Gold goes by too.
type TBossDue = {
	At: vector,
	Due: number,
	Round: number,
	Grades: { [Player]: number },
	GoldGrades: { [Player]: number },
}
local bossDue: { TBossDue } = {}
-- The monsters a chest's opening is throwing out, and since when (game clock).
local flung: { Shockwave.TFlung } = {}
local flungAt = 0
-- The wards standing (Ward): each its dome's key, its walled floor and the game clock it falls at.
type TWard = { Key: string, At: vector, Radius: number, EndsAt: number, Nodes: { number } }
local wards: { TWard } = {}
local nextWard = 0
-- The monsters a ward's fall is shoving off its edge, how, and since when.
local shoved: { Shockwave.TFlung } = {}
local shovedBy: Shockwave.TThrow? = nil
local shovedAt = 0
local random = Random.new()
-- Round a chest's middle, where its floor must be level (FOOTPRINT out, eight ways).
local FOOTPRINT = levelFloor.Footprint(Tune.FOOTPRINT)
local SPACING_SQUARED = Tune.SPACING * Tune.SPACING
local CLEAR_SQUARED = Tune.CLEAR * Tune.CLEAR

local function newId(): number
	nextId = nextId % 65535 + 1
	while chests[nextId] do
		nextId = nextId % 65535 + 1
	end
	return nextId
end

-- A chest holds its floor and its prompt's reach while it stands (mapRoom), so nothing with a prompt of its own (the
-- upgrade pod, a rest's pod) is set down where one key would press both; it stands off the weapon pads' reach itself.
local function holdKey(id: number): string
	return `Chest{id}`
end

-- `id` is gone from the map.
local function forget(id: number)
	chests[id] = nil
	mapRoom.Free(holdKey(id))
end

local function tellPlaced(chest: TChest, player: Player?, isNew: boolean)
	local left = math.max(chest.EndsAt - TimeCore.GameClock, 0)
	local feet = Vector3.new(chest.Feet.x, chest.Feet.y, chest.Feet.z)
	local round = math.clamp(chest.Round, 0, 65535)
	if player then
		ServerNetworkChests.ChestPlaced.Fire(
			player,
			chest.Id,
			chest.Grade,
			round,
			chest.Owner,
			feet,
			chest.Yaw,
			left,
			isNew
		)
		return
	end
	ServerNetworkChests.ChestPlaced.FireAll(chest.Id, chest.Grade, round, chest.Owner, feet, chest.Yaw, left, isNew)
end

-- Sets chest `grade` of wave `round` down at `feet` facing `toward` (flat; nil a way at random), `owner`'s alone or for
-- sale, standing `life` game seconds. Returns it.
local function place(grade: number, round: number, feet: vector, toward: vector?, owner: Player?, life: number): TChest
	local yaw = random:NextNumber(0, 2 * math.pi)
	if toward then
		local dx, dz = toward.x - feet.x, toward.z - feet.z
		-- Its front is -Z: CFrame.Angles(0, yaw, 0) turns -Z toward (-sin yaw, -cos yaw).
		if dx * dx + dz * dz > 1e-4 then yaw = math.atan2(-dx, -dz) end
	end
	local chest: TChest = {
		Id = newId(),
		Grade = grade,
		Round = round,
		Owner = owner,
		Feet = feet,
		Yaw = yaw,
		EndsAt = TimeCore.GameClock + life,
		Opener = nil,
		PopsAt = math.huge,
		Gold = 0,
		Gems = 0,
		GoldGrade = grade,
	}
	chests[chest.Id] = chest
	mapRoom.Hold(holdKey(chest.Id), feet, Tune.ROOM.X / 2, Layout.REACH)
	tellPlaced(chest, nil, true)
	return chest
end

-- How close `at` comes to the chests standing and to the players, flat and squared: math.huge with none.
local function nearestTo(at: vector): (number, number)
	local nearestChest = math.huge
	for _, chest in chests do
		local dx, dz = chest.Feet.x - at.x, chest.Feet.z - at.z
		nearestChest = math.min(nearestChest, dx * dx + dz * dz)
	end
	local nearestPlayer = math.huge
	for _, root in CharactersQuery do
		local feet = root.Position
		local dx, dz = feet.X - at.x, feet.Z - at.z
		nearestPlayer = math.min(nearestPlayer, dx * dx + dz * dz)
	end

	return nearestChest, nearestPlayer
end

-- The floor of `node` if a chest may stand on it. Its room is asked apart (mapRoom: a query of the map).
local function floorOf(nav: ArenaCore.TNavGrid, node: number): vector?
	return levelFloor.At(nav, node, FOOTPRINT, Tune.LEVEL)
end

-- How far the nearest part of the map standing over the floor at `at` is (flat), math.huge past WALL_GAP.
local function wallGap(at: vector): number
	return mapRoom.NearestWall(at, Tune.WALL_GAP, Tune.WALL_LIFT, Tune.WALL_HEIGHT, 0)
end

-- A floor somewhere on the map for a chest to buy: of up to CANDIDATES good floors drawn at random, the one farthest
-- from the chests standing (an even scatter), clear of the players and off the walls (with none off them, the roomiest
-- seen). Only one that would be the best is asked for room and walls (map queries).
local function scatterSpot(): vector?
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return RoundService.PickSpawnPosition(Tune.CLEAR, Tune.CLEAR * 3) end
	local best: vector? = nil
	local bestGap = -1
	local roomiest: vector? = nil
	local roomiestWall = -1
	local seen = 0
	for _ = 1, Tune.NODE_TRIES do
		local at = floorOf(nav, random:NextInteger(0, nav.NodeCount - 1))
		if not at then continue end
		local gap, toPlayer = nearestTo(at)
		if gap < SPACING_SQUARED or toPlayer < CLEAR_SQUARED then continue end
		if gap > bestGap then
			if not WeaponPadService.IsReachClear(at, Layout.REACH) then continue end
			if not mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT, nil, Layout.REACH) then continue end
			local wall = wallGap(at)
			if wall < Tune.WALL_GAP then
				if wall > roomiestWall then
					roomiest, roomiestWall = at, wall
				end
				continue
			end
			best, bestGap = at, gap
		end
		seen += 1
		if seen >= Tune.CANDIDATES then break end
	end

	return best or roomiest
end

-- A floor near `at` along `angle` (rad, flat) for a boss's chest: BOSS_RING out, or nearer or farther with none there
-- or with a wall too near (the roomiest when every one has).
local function ringSpot(at: vector, angle: number): vector?
	local nav = ArenaCore.Nav
	if not nav then return at end
	local way = vector.create(math.sin(angle), 0, math.cos(angle))
	local roomiest: vector? = nil
	local roomiestWall = -1
	for _, off in Tune.RING_TRIES do
		local reach = Layout.BOSS_RING + off
		local spot = at + way * reach
		local node = ArenaCore.NodeAt(nav, spot.x, spot.y + ArenaCore.MAX_STEP, spot.z, ArenaCore.MAX_STEP * 2)
		if node == ArenaCore.NO_NODE then continue end
		local floor = floorOf(nav, node)
		if not floor or not WeaponPadService.IsReachClear(floor, Layout.REACH) then continue end
		if not mapRoom.IsClear(floor, Tune.ROOM, Tune.ROOM_LIFT, nil, Layout.REACH) then continue end
		local wall = wallGap(floor)
		if wall >= Tune.WALL_GAP then return floor end
		if wall > roomiestWall then
			roomiest, roomiestWall = floor, wall
		end
	end

	return roomiest
end

-- `player`'s root, nil while they load or are down.
local function rootOf(player: Player): BasePart?
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return nil end
	return World:get(characterEntity, Components.HumanoidRootPart)
end

-- A map chest now (the console's `chest`; nil `grade` rolls it, nil `feet` picks a floor). Returns it, nil with no
-- floor.
local function placeForSale(grade: number?, feet: vector?): TChest?
	local spot = feet or scatterSpot()
	if not spot then return nil end
	local rolled = grade or (if random:NextNumber() < Layout.RARE_CHANCE then 2 else 1)
	local openWay = mapRoom.OpenWay(spot, Tune.FACE_REACH, Tune.FACE_HEIGHT, Tune.FACE_RAYS)
	return place(rolled, RoundService.Round, spot, if openWay then spot + openWay else nil, nil, Layout.LIFE)
end

-- A chest's ward up at `at` (its feet) for `seconds`, `radius` studs round (an open dome, domes): no monster walks in
-- (its floor walled on every field, as a dome's) and nothing hurts a player inside, while shots and blows cross it
-- both ways, so its opener watches their find come out without leaving the fight. Drawn in `look` (ChestWarded),
-- `isPushed` when whoever raised it threw the crowd out as it rose. Every chest's opening raises one, an event's too.
function ChestsService.Ward(at: vector, radius: number, seconds: number, look: number, isPushed: boolean)
	if seconds <= 0 then return end
	nextWard = nextWard % 65535 + 1
	local key = `ChestWard{nextWard}`
	domes.Set(key, at, radius, nil, true)
	table.insert(wards, {
		Key = key,
		At = at,
		Radius = radius,
		EndsAt = TimeCore.GameClock + seconds,
		Nodes = navFoot.Wall(at, radius),
	})
	ServerNetworkChests.ChestWarded.FireAll(Vector3.new(at.x, at.y, at.z), radius, seconds, look, isPushed)
end

-- Puts a chest for sale on the map now, `grade` (1 to 4; nil rolls it) in front of `player` (nil: somewhere on the
-- map): the console's `chest`. Returns whether there was floor for it.
function ChestsService.Place(grade: number?, player: Player?): boolean
	local feet: vector? = nil
	if player then
		local root = rootOf(player)
		if not root then return false end
		local ahead = root.Position + root.CFrame.LookVector * 9
		local nav = ArenaCore.Nav
		local node = if nav
			then ArenaCore.NodeAt(nav, ahead.X, ahead.Y, ahead.Z, ArenaCore.MAX_STEP * 2)
			else ArenaCore.NO_NODE
		feet = if nav and node ~= ArenaCore.NO_NODE
			then vector.create(ahead.X, ArenaCore.NodeHeight(nav, node), ahead.Z)
			else vector.create(ahead.X, ahead.Y - 3, ahead.Z)
	end
	return placeForSale(grade, feet) ~= nil
end

-- A boss that fell at `at` on wave `round`: each player's chest comes up round it by their share of its damage and the
-- teammates they healed under it, after its slow motion.
local function owedBy(at: vector, round: number)
	local players = Players:GetPlayers()
	local damage, healing = EnemiesService.BossDamage(), EnemiesService.BossHealing()
	local total = 0
	for _, player in players do
		total += damage[player] or 0
	end
	local grades: { [Player]: number } = {}
	local goldGrades: { [Player]: number } = {}
	for _, player in players do
		local share = if total > 0 then (damage[player] or 0) / total else 1 / #players
		grades[player] = ChestsCore.BossGrade(share, #players, healing[player])
		goldGrades[player] = ChestsCore.BossGrade(share, #players)
	end
	table.insert(bossDue, {
		At = at,
		Due = TimeCore.GameClock + Layout.BOSS_DELAY,
		Round = round,
		Grades = grades,
		GoldGrades = goldGrades,
	})
end

-- A boss's chests up now round where it fell, one for each player still here, each facing them, spread round evenly
-- from the first player's side. Every floor is found before any is held: each prompt is its owner's alone, so the
-- squad's own chests may stand within each other's reach.
local function raiseBossChests(due: TBossDue)
	local owners: { Player } = {}
	for player in due.Grades do
		if player.Parent then table.insert(owners, player) end
	end
	if #owners == 0 then return end
	table.sort(owners, function(a, b)
		return a.UserId < b.UserId
	end)
	local firstRoot = rootOf(owners[1])
	local start = if firstRoot
		then math.atan2(firstRoot.Position.X - due.At.x, firstRoot.Position.Z - due.At.z)
		else random:NextNumber(0, 2 * math.pi)
	local spots: { [Player]: vector } = {}
	for index, owner in owners do
		local angle = start + (index - 1) * 2 * math.pi / #owners
		local root = rootOf(owner)
		local spot = ringSpot(due.At, angle)
		if not spot and root then spot = vector.create(root.Position.X, root.Position.Y - 3, root.Position.Z) end
		if spot then spots[owner] = spot end
	end

	for _, owner in owners do
		local spot = spots[owner]
		if not spot then continue end
		local root = rootOf(owner)
		local toward = if root then vector.create(root.Position.X, 0, root.Position.Z) else due.At
		local chest = place(due.Grades[owner], due.Round, spot, toward, owner, Layout.BOSS_LIFE)
		chest.GoldGrade = due.GoldGrades[owner]
	end
end

-- Opens `chest` for `player` now: their opening counted, a boss's Gold and Gems credited, told to everybody; it pops
-- (its relic granted) once its time comes.
local function open(chest: TChest, player: Player, isBought: boolean)
	local now = TimeCore.GameClock
	chest.Opener = player
	chest.PopsAt = now + ChestsCore.OpensIn(chest.Grade, isBought)
	local count = (opened[player] or 0) + 1
	opened[player] = count
	if chest.Owner then
		local players = math.max(#Players:GetPlayers(), 1)
		local pay = Layout.BOSS_PAY[chest.Grade] or 1
		local gold = if GOLD_ZOMBIE and GOLD_ZOMBIE.Treasure
			then RoundCore.GetTreasurePot(GOLD_ZOMBIE.Treasure, chest.Round, players) / players
			else 0
		local gems = if GEM_ZOMBIE and GEM_ZOMBIE.Treasure
			then RoundCore.GetTreasurePot(GEM_ZOMBIE.Treasure, chest.Round, players) / players * Layout.BOSS_GEMS
			else 0
		chest.Gold = math.floor(gold * (Layout.BOSS_PAY[chest.GoldGrade] or 1))
		chest.Gems = math.floor(gems * pay)
		if chest.Gold > 0 then EconomyService.AddGold(player, chest.Gold, EEconomySources.Chest) end
		chest.Gems = if chest.Gems > 0
			then EconomyService.AddGameplayGems(player, chest.Gems, EEconomySources.Chest)
			else 0
	end
	ServerNetworkChests.ChestOpened.FireAll(
		chest.Id,
		player,
		chest.PopsAt - now,
		math.min(count, 255),
		math.min(chest.Gold, 65535),
		math.min(chest.Gems, 65535)
	)
end

-- It pops: its relic out of its mouth to its opener (the crowd was thrown off as it started: raiseWard).
local function pop(chest: TChest)
	forget(chest.Id)
	local feet = chest.Feet
	local mouth = Vector3.new(feet.x, feet.y + chestShapes(ChestsCore.NAMES[chest.Grade] or "").Mouth, feet.z)
	local opener = chest.Opener
	local odds = RelicsCore.CHEST_ODDS[chest.Grade]
	if opener and opener.Parent and odds then RelicsService.GrantRolled(opener, odds, RelicsCore.HOW.Found, mouth) end
end

-- `chest`, just opened at its prompt: the crowd round it thrown out now, as its opening starts, and its ward up until
-- its find has landed. One opening itself for a player away from it raises none.
local function raiseWard(chest: TChest)
	local now = TimeCore.GameClock
	flungAt = now
	Shockwave.Throw(chest.Feet, Tune.THROW, flung)
	local odds = RelicsCore.CHEST_ODDS[chest.Grade] or RelicsCore.HUNT_ODDS
	local seconds = ChestsCore.WardSeconds(chest.PopsAt - now, odds)
	ChestsService.Ward(chest.Feet, Layout.WARD_RADIUS, seconds, chest.Grade, true)
end

-- `ward` falls: its floor let go and the crowd pressed on it shoved off its edge (with `isQuiet`, the run over: none).
local function fall(ward: TWard, isQuiet: boolean)
	domes.Clear(ward.Key)
	navFoot.Free(ward.Nodes)
	if isQuiet then return end
	local by = table.clone(Tune.WARD_FALL) :: any
	by.Reach = ward.Radius + Tune.WARD_SHOVE
	shovedBy = by :: Shockwave.TThrow
	shovedAt = TimeCore.GameClock
	Shockwave.Throw(ward.At, by, shoved)
end

-- Every chest gone at once, silently on no client (a sink each), and the run's counts over.
local function clearAll()
	for id in chests do
		mapRoom.Free(holdKey(id))
		ServerNetworkChests.ChestGone.FireAll(id)
	end
	table.clear(chests)
	table.clear(bossDue)
	table.clear(opened)
	Shockwave.Step(flung, Tune.THROW, 0, true)
	for _, ward in wards do
		fall(ward, true)
	end
	table.clear(wards)
	local by = shovedBy
	if by then Shockwave.Step(shoved, by, 0, true) end
	nextChestAt = math.huge
end

-- How many chests for sale may stand on the map at once.
local function mostOnMap(): number
	return Layout.MOST_BASE + #Players:GetPlayers() // Layout.MOST_PLAYERS
end

-- Whether chests are for sale: not with them switched off (SwitchesCore), or every relic one could hold.
local function canSell(): boolean
	return SwitchesCore.IsSystemOn(ESystems.Chests) and RelicsCore.HasAny()
end

-- A map chest when one is due, the fight on and no boss about; tried again a moment later with no floor or no room.
local function stepMapChests(now: number)
	if nextChestAt == math.huge then
		if RoundService.Round < Layout.FIRST_ROUND then return end
		nextChestAt = now + Layout.FIRST_WAIT
	end
	if now < nextChestAt then return end
	nextChestAt = now + random:NextNumber(Layout.EVERY_MIN, Layout.EVERY_MAX)
	if not canSell() then return end
	if RoundService.IsBossTime() or RoundService.IsBossRound(RoundService.Round) then return end
	local forSale = 0
	for _, chest in chests do
		if not chest.Owner and not chest.Opener then
			forSale += 1
		end
	end
	if forSale >= mostOnMap() then return end
	placeForSale(nil, nil)
end

local function step(now: number)
	stepMapChests(now)

	for index = #bossDue, 1, -1 do
		local due = bossDue[index]
		if now < due.Due then continue end
		table.remove(bossDue, index)
		raiseBossChests(due)
	end

	for id, chest in chests do
		if chest.Opener then
			if now >= chest.PopsAt then pop(chest) end
			continue
		end
		if now < chest.EndsAt then continue end
		-- A boss's opens itself for its player wherever they are; a map chest sinks unbought.
		local owner = chest.Owner
		if owner and owner.Parent then
			open(chest, owner, false)
			continue
		end
		forget(id)
		ServerNetworkChests.ChestGone.FireAll(id)
	end

	Shockwave.Step(flung, Tune.THROW, now - flungAt, false)

	for index = #wards, 1, -1 do
		local ward = wards[index]
		if now < ward.EndsAt then continue end
		table.remove(wards, index)
		fall(ward, false)
	end
	local by = shovedBy
	if by then Shockwave.Step(shoved, by, now - shovedAt, false) end
end

-- A boss put down: its chests owed.
EnemiesService.OnEnemyDied:Connect(function(position: vector, enemyData: TData.TEnemy)
	if not enemyData.IsBoss or RoundService.State == RoundService.ERoundState.Idle then return end
	-- A scripted run (the tutorial) gives what its story gives.
	if RoundService.IsScripted or not SwitchesCore.IsSystemOn(ESystems.Chests) then return end
	owedBy(position, RoundService.Round)
end)

RoundService.OnRoundStarted:Connect(function(round: number)
	if round <= 1 then clearAll() end
end)

-- Switched off, the chests for sale sink; one already bought pops, and a boss's stays its player's to open.
SwitchesCore.Observe(function()
	if canSell() then return end
	for id, chest in chests do
		if chest.Owner or chest.Opener then continue end
		forget(id)
		ServerNetworkChests.ChestGone.FireAll(id)
	end
end)

RunService.Heartbeat:Connect(function()
	if TimeCore.IsPaused then return end
	if RoundService.State == RoundService.ERoundState.Idle then
		if next(chests) or #bossDue > 0 or #wards > 0 or nextChestAt ~= math.huge then clearAll() end
		return
	end
	step(TimeCore.GameClock)
end)

-- A player who came in is shown the chests still shut.
ChestsService.OnDataLoaded = function(player: Player)
	for _, chest in chests do
		if not chest.Opener then tellPlaced(chest, player, false) end
	end
end :: TPlayerEvents.OnDataLoaded

ChestsService.OnPlayerDisconnected = function(player: Player)
	opened[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A held prompt on chest `id`: a standing player within its reach opens it, a boss's only its own player, one for sale
-- only paid for (its price for them now).
ClientNetworkChests.OpenChest.On(function(player: Player, id: number)
	local chest = chests[id]
	if not chest or chest.Opener then return end
	if chest.Owner and chest.Owner ~= player then return end
	local root = rootOf(player)
	if not root then return end
	local dx, dz = root.Position.X - chest.Feet.x, root.Position.Z - chest.Feet.z
	local reach = Layout.REACH + Tune.REACH_SLACK
	if dx * dx + dz * dz > reach * reach then return end
	if math.abs(root.Position.Y - chest.Feet.y) > Layout.REACH then return end
	local isBought = chest.Owner == nil
	if isBought then
		if not canSell() then return end
		local price = ChestsCore.Price(chest.Round, chest.Grade, opened[player] or 0)
		local name = ChestsCore.NAMES[chest.Grade]
		if not EconomyService.TrySpendGold(player, price, EEconomySources.Chest, name) then return end
	end
	open(chest, player, isBought)
	raiseWard(chest)
end)

return Ignis.Register(ChestsService)
