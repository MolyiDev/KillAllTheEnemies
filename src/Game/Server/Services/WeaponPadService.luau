-- The run's weapon pads (PlanMonetization.md section 6): points round the map, the first in front of where the squad
-- lands, at the nearest of which each player has one pad of their own (WeaponPadController moves it with them, so the
-- map is never full of pads), showing a last-tier weapon better than theirs that they do not own (WeaponPadCore), for
-- this run alone, for Robux. The server picks the points and what each player is offered, opens the purchase for one
-- who held their pad's prompt and keeps which weapon it was for; MatchService grants it through Give. A weapon left
-- unbought climbs to the next better one every few waves. Nothing better to offer: that player has no pad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local RoundService = require(script.Parent.RoundService)
local WeaponService = require(script.Parent.WeaponService)
local levelFloor = require(script.Parent.Parent.Utils.levelFloor)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local WeaponPadCore = require(ReplicatedStorage.Shared.Core.WeaponPadCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkPads = NetworkMeta.Server.WeaponPads
local ClientNetworkPads = NetworkMeta.Client.WeaponPads
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local Tune = table.freeze({
	-- How many points a map has: the first NEAR_LEAST to NEAR_MOST studs in front of the squad (or beside or behind
	-- it, with no room there), the rest anywhere a player walks to, each the farthest from the others of CANDIDATES good
	-- floors (drawn from NODE_TRIES at random), never nearer than SPACING.
	COUNT = 12,
	NEAR_LEAST = 12,
	NEAR_MOST = 24,
	NEAR_STEP = 4,
	TURNS = 16,
	CANDIDATES = 12,
	NODE_TRIES = 80,
	SPACING = 45,
	-- A pad's floor is level (within LEVEL) out to FOOTPRINT every way, with room over it for the weapon and no wall
	-- nearer than WALL_GAP.
	FOOTPRINT = 3,
	LEVEL = 0.5,
	ROOM = Vector3.new(8, 9, 8),
	ROOM_LIFT = 0.4,
	-- The floor a point holds all run (mapRoom): the pad and a rest pod's ramp round it, so no pod comes down on it.
	HOLD = 8,
	WALL_GAP = 5,
	WALL_LIFT = 1.5,
	WALL_HEIGHT = 9,
	-- The floors players reach are known a moment after they stand: looked again this often until there is a spot.
	PLACE_SECONDS = 0.5,
	-- The rest are found one every this often: each is a search with queries of the map.
	MORE_SECONDS = 0.1,
	-- Asked to buy from this much past the prompt's reach, for a press in flight.
	ASK_SLACK = 6,
})

local WeaponPadService = {}

local FOOTPRINT = levelFloor.Footprint(Tune.FOOTPRINT)
local spots: { Vector3 } = {}
-- Whether this run's points are still to be found, all of them or (the first down) the rest.
local isOwed = false
local isMoreOwed = false
local placeAccumulator = 0
-- The wave each player's offer began to climb on (by UserId: a purchase starts it over), and the weapon each was last
-- told (0 for none).
local climbSince: { [number]: number } = {}
local told: { [Player]: number } = {}
-- The wave the offers were last told for: the climb follows RoundService.Round, which moves as a countdown opens.
local toldRound = 0
-- The weapon each player's open purchase is for (by UserId): the pad may have climbed on by the time it is paid.
local picks: { [number]: TData.TGun } = {}
local random = Random.new()

-- Whether the pads are switched off (SwitchesCore), or the one product they sell: nobody has a pad.
local function isOff(): boolean
	return not SwitchesCore.IsSystemOn(ESystems.WeaponPads) or not SwitchesCore.IsProductOn(WeaponPadCore.PRODUCT)
end

-- What `player`'s pads offer `waves` waves from now, placed or not, switched off or not; nil for none.
local function offerIn(player: Player, waves: number): TData.TGun?
	local profile = DatabaseService.Get(player)
	if not profile then return nil end
	local offers = WeaponPadCore.Offers(WeaponService.TopGun(player), profile.Loadout.Owned)
	return WeaponPadCore.OfferAt(offers, math.max(RoundService.Round, 1) + waves, climbSince[player.UserId] or 1)
end

-- What the pads offer `player` now, nil for none.
local function offerOf(player: Player): TData.TGun?
	if #spots == 0 or isOff() then return nil end
	return offerIn(player, 0)
end

-- The weapons `player`'s pad will show, for their client to fetch ahead (gun ids): the one on it now, or once it is
-- placed, the one it climbs to next, and the one it moves on to if this one is bought (Give).
local function aheadOf(player: Player): { number }
	local now = offerIn(player, 0)
	if not now then return {} end

	local ahead = { now.Id }
	local after = offerIn(player, WeaponPadCore.CLIMB_WAVES)
	if after and after ~= now then table.insert(ahead, after.Id) end
	local profile = DatabaseService.Get(player)
	local bought = if profile then WeaponPadCore.Offers(now, profile.Loadout.Owned)[1] else nil
	if bought and not table.find(ahead, bought.Id) then table.insert(ahead, bought.Id) end

	return ahead
end

-- Tells `player` their offer when it is not what they were last told, or whatever it is with `isForced`.
local function tell(player: Player, isForced: boolean?)
	local gun = offerOf(player)
	local gunId = if gun then gun.Id else 0
	if told[player] == gunId and not isForced then return end
	told[player] = gunId
	ServerNetworkPads.Offer.Fire(player, gunId, spots :: any, aheadOf(player))
end

-- `node`'s floor for a pad, nil when it is no good for one.
local function padFloor(nav: ArenaCore.TNavGrid, node: number): vector?
	if node == ArenaCore.NO_NODE then return nil end
	local floor = levelFloor.At(nav, node, FOOTPRINT, Tune.LEVEL)
	if not floor or not mapRoom.CanStay(floor, Tune.HOLD) or not mapRoom.IsClear(floor, Tune.ROOM, Tune.ROOM_LIFT) then
		return nil
	end
	local wall = mapRoom.NearestWall(floor, Tune.WALL_GAP, Tune.WALL_LIFT, Tune.WALL_HEIGHT, 0)
	return if wall < Tune.WALL_GAP then nil else floor
end

-- A floor by the squad: as near straight ahead of where it looks as there is room, so it is seen as the run opens.
local function nearSpot(nav: ArenaCore.TNavGrid): vector?
	local middle, look, count = Vector3.zero, Vector3.zero, 0
	for _, root in CharactersQuery do
		middle += root.Position
		look += root.CFrame.LookVector
		count += 1
	end
	if count == 0 then return nil end
	middle /= count
	local ahead = math.atan2(look.Z, look.X)
	for turn = 0, Tune.TURNS - 1 do
		-- Ahead, then a little to either side in turn, and so round to behind.
		local side = if turn % 2 == 0 then 1 else -1
		local angle = ahead + side * ((turn + 1) // 2) * 2 * math.pi / Tune.TURNS
		for out = Tune.NEAR_LEAST, Tune.NEAR_MOST, Tune.NEAR_STEP do
			local node = ArenaCore.NodeAt(
				nav,
				middle.X + math.cos(angle) * out,
				middle.Y,
				middle.Z + math.sin(angle) * out,
				ArenaCore.MAX_STEP * 2
			)
			local floor = padFloor(nav, node)
			if floor then return floor end
		end
	end
	return nil
end

-- A floor anywhere on the map, the farthest from the pads placed of the good ones drawn.
local function farSpot(nav: ArenaCore.TNavGrid): vector?
	local best: vector? = nil
	local bestGap = Tune.SPACING
	local seen = 0
	for _ = 1, Tune.NODE_TRIES do
		local floor = padFloor(nav, random:NextInteger(0, nav.NodeCount - 1))
		if not floor then continue end
		local gap = math.huge
		for _, spot in spots do
			gap = math.min(gap, Vector3.new(spot.X - floor.x, 0, spot.Z - floor.z).Magnitude)
		end
		if gap >= bestGap then
			best, bestGap = floor, gap
		end
		seen += 1
		if seen >= Tune.CANDIDATES then break end
	end
	return best
end

local function tellAll()
	for _, player in Players:GetPlayers() do
		tell(player, true)
	end
end

local function holdKey(index: number): string
	return `WeaponPad{index}`
end

-- `at` becomes a point. Any of them may show a pad (whoever stands nearest it), so each holds its floor all run. Its
-- prompt's reach is not held: a pod may come down in it (padPrompt shrinks the pad's prompt and puts it first).
local function addSpot(at: vector)
	table.insert(spots, Vector3.new(at.x, at.y, at.z))
	mapRoom.Hold(holdKey(#spots), at, Tune.HOLD)
end

-- The first point, once the floors players reach are known: the pads come up at it.
local function placeFirst()
	local nav = ArenaCore.Nav
	if not nav or nav.NodeCount == 0 then return end
	local first = nearSpot(nav)
	if not first then return end
	isOwed, isMoreOwed = false, true
	addSpot(first)
	tellAll()
end

-- One more point, or the last of them told.
local function placeMore()
	local nav = ArenaCore.Nav
	local far = if nav and #spots < Tune.COUNT then farSpot(nav) else nil
	if far then
		addSpot(far)
		return
	end
	isMoreOwed = false
	tellAll()
end

-- Whether a prompt reaching `reach` (flat) from `at` stays off every point's whole reach: a chest's. Only beside a pod
-- does the pad's prompt shrink and come first (the client's padPrompt).
function WeaponPadService.IsReachClear(at: vector, reach: number): boolean
	local away = reach + WeaponPadCore.REACH + mapRoom.PROMPT_GAP
	for _, spot in spots do
		local dx, dz = spot.X - at.x, spot.Z - at.z
		if dx * dx + dz * dz < away * away then return false end
	end
	return true
end

-- A new run: the last one's pads are gone, and new ones come down as its first countdown starts.
function WeaponPadService.ResetRun()
	for index in spots do
		mapRoom.Free(holdKey(index))
	end
	table.clear(spots)
	table.clear(climbSince)
	table.clear(picks)
	isOwed, isMoreOwed = true, false
	for _, player in Players:GetPlayers() do
		tell(player)
	end
end

-- The ground has changed (DeepService): a point whose floor moved or that lava comes to is given up, and another found
-- for it as at a run's start.
function WeaponPadService.Resettle()
	local nav = ArenaCore.Nav
	if #spots == 0 or not nav then return end
	local kept: { Vector3 } = {}
	for index, spot in spots do
		mapRoom.Free(holdKey(index))
		local at = vector.create(spot.X, spot.Y, spot.Z)
		local node = ArenaCore.NodeAt(nav, spot.X, spot.Y, spot.Z, ArenaCore.MAX_STEP)
		local isThere = node ~= ArenaCore.NO_NODE and math.abs(ArenaCore.NodeHeight(nav, node) - spot.Y) < Tune.LEVEL
		if isThere and mapRoom.CanStay(at, Tune.HOLD) and mapRoom.IsClear(at, Tune.ROOM, Tune.ROOM_LIFT) then
			table.insert(kept, spot)
		end
	end
	if #kept == #spots then
		for index, spot in spots do
			mapRoom.Hold(holdKey(index), spot :: any, Tune.HOLD)
		end
		return
	end
	table.clear(spots)
	for _, spot in kept do
		addSpot(spot :: any)
	end
	-- With none left the first is by the squad again.
	isOwed, isMoreOwed = #spots == 0, #spots > 0
	tellAll()
end

-- The weapon `player`'s purchase is for: the one the pad showed as it was opened, or what it offers now (a receipt left
-- from another server); nil with nothing better to give.
function WeaponPadService.PickOf(player: Player): TData.TGun?
	-- A receipt is granted with the pads off too: what was paid for is theirs.
	return picks[player.UserId] or offerOf(player) or offerIn(player, 0)
end

-- `gun` was paid for: theirs until the run ends, and the pads climb on from it.
function WeaponPadService.Give(player: Player, gun: TData.TGun)
	WeaponService.GiveForRun(player, gun)
	climbSince[player.UserId] = math.max(RoundService.Round, 1)
	picks[player.UserId] = nil
	ServerNetworkPads.Bought.Fire(player, gun.Id)
	tell(player)
end

-- Gives `player` what the pads offer them, as if bought (the console's `pad buy`). Returns it, nil with no offer.
function WeaponPadService.GiveOffer(player: Player): TData.TGun?
	local gun = offerOf(player)
	if gun then WeaponPadService.Give(player, gun) end
	return gun
end

-- Moves `player`'s offer on to the next better weapon now (the console's `pad climb`). Returns what the pads offer.
function WeaponPadService.Climb(player: Player): TData.TGun?
	climbSince[player.UserId] = (climbSince[player.UserId] or 1) - WeaponPadCore.CLIMB_WAVES
	tell(player)
	return offerOf(player)
end

WeaponPadService.OnDataLoaded = function(player: Player)
	-- After every listener: the offer reads the ladder WeaponService makes on this same event.
	task.defer(tell, player, true)
end :: TPlayerEvents.OnDataLoaded

WeaponPadService.OnPlayerDisconnected = function(player: Player)
	told[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

WeaponPadService.OnStart = function()
	SwitchesCore.Observe(function()
		for _, player in Players:GetPlayers() do
			tell(player)
		end
	end)
	RunService.Heartbeat:Connect(function(dt: number)
		-- Every way the wave number moves (a countdown, a rest, the console's `wave`), before the wave starts.
		if RoundService.Round ~= toldRound then
			toldRound = RoundService.Round
			for _, player in Players:GetPlayers() do
				tell(player)
			end
		end
		if not isOwed and not isMoreOwed then return end
		placeAccumulator += dt
		if placeAccumulator < (if isOwed then Tune.PLACE_SECONDS else Tune.MORE_SECONDS) then return end
		placeAccumulator = 0
		if isMoreOwed then
			placeMore()
		elseif RoundService.State ~= RoundService.ERoundState.Idle and not RoundService.IsScripted then
			-- Not before the pods have let the squad out (Begin follows them): it is placed by where they stand.
			placeFirst()
		end
	end)
end

-- The player held their pad's prompt: the weapon it shows them is what they are asked to buy, even if the offer has
-- climbed since. Every change to an offer is told at once, so what they were told is 0 with nothing to buy. Guards:
-- standing, by one of the points, with something to buy.
ClientNetworkPads.Ask.On(function(player: Player)
	local characterEntity = getCharacterEntityFromPlayer(player)
	if not characterEntity or not World:has(characterEntity, Tags.Alive) then return end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	local gun = DataCore.Weapons.ById[told[player] or 0]
	if not root or not gun then return end
	for _, spot in spots do
		if (root.Position - spot).Magnitude > WeaponPadCore.REACH + Tune.ASK_SLACK then continue end
		picks[player.UserId] = gun
		AnalyticsEventsService.LogOffer(player, "RunWeapon", "Asked")
		PurchasesService.Prompt(player, WeaponPadCore.PRODUCT)
		return
	end
end)

return Ignis.Register(WeaponPadService)
