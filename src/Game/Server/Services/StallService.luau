-- The trader robot's stall at the rest after a boss (PlanMonetization.md section 8, StallCore): set up as the rest
-- opens (RestService) where the map places it (arenaMap.StallPieces), or on open floor by the squad on a map that
-- places none, and packed up as it ends. Its stands hold six relics, four upgrade cards and four one-use abilities for
-- run Gold, and its table four potions for nothing (one a player a stall, drunk there, gone as the next one comes:
-- MutationService.DrinkTreat), every player seeing the same goods and buying their own copies (StallCore.Tune.STOCK each); the dice give one
-- player a new relic counter of their own, the shredder buys their relics back, and the Mythic Chest is its one Robux
-- good (MatchService grants it through GiveChest). The chest is a paid random item: offered only where those are allowed
-- (ShopService.IsRandomRestricted), as its product is. The dice are one only once Gold bought with Robux pays for them:
-- a player who bought a Gold pack this run, where paid random items are restricted for them, has no dice.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local AOIService = require(script.Parent.AOIService)
local CharacterService = require(script.Parent.CharacterService)
local EconomyService = require(script.Parent.EconomyService)
local MutationService = require(script.Parent.MutationService)
local RelicsService = require(script.Parent.RelicsService)
local RoundService = require(script.Parent.RoundService)
local UpgradesService = require(script.Parent.UpgradesService)
local arenaMap = require(script.Parent.Parent.Utils.arenaMap)
local levelFloor = require(script.Parent.Parent.Utils.levelFloor)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkStall = NetworkMeta.Server.Stall
local ClientNetworkStall = NetworkMeta.Client.Stall
local CharactersQuery = World:query(Components.HumanoidRootPart):with(Tags.Character, Tags.Alive):cached()

local EStands = StallCore.EStands
local EPieces = StallCore.EPieces
local StallTune = StallCore.Tune
local RELICS = DataCore.Relics.ById
-- Fewer relics than this and a dice roll may bring back what the counter had: else it never runs out of others.
local FRESH_RELICS = 2 * StallCore.RELICS
local UPGRADES = DataCore.Upgrades.ById

local Tune = table.freeze({
	-- On a map that places no stall: its middle NEAR to FAR studs from the squad's middle (STEP apart), TURNS ways round,
	-- its front toward the squad, on floor level within LEVEL across a FOOTPRINT round each piece.
	NEAR = 24,
	FAR = 48,
	STEP = 6,
	TURNS = 16,
	FOOTPRINT = 2.5,
	LEVEL = 1,
	-- Its box rises this far off the floor (over what the floor may rise across it).
	LIFT = 0.8,
	-- How many tries at a relic counter of different relics.
	RELIC_TRIES = 40,
	-- While a bought chest is with its buyer, where they look is told to everybody FACING_HZ times a second (it hangs
	-- where their camera looks), until FACING_AFTER seconds past its last good.
	FACING_HZ = 10,
	FACING_AFTER = 10,
})

local StallService = {}

-- The floor the stall holds while it stands (mapRoom), so no pod or chest comes down on it or beside it: each piece's
-- round reach (half its longest side, the hole's half width) and HOLD_AIR studs of floor more, the shoppers' floor
-- inside the horseshoe (SHOP_FLOOR round the middle of its three stands), and the chest's prompt's reach.
local HOLD_AIR = 10
-- The stall's opening is this far out from its counter's middle.
local FRONT_OUT = 30
local SHOP_FLOOR = 10
type THold = { Piece: number, Radius: number, Reach: number? }
local HOLDS: { [string]: THold } = table.freeze({
	StallCounter = { Piece = EPieces.Counter, Radius = 11.7 + HOLD_AIR },
	StallCards = { Piece = EPieces.CardStand, Radius = 7.2 + HOLD_AIR },
	StallAbilities = { Piece = EPieces.AbilityStand, Radius = 7.2 + HOLD_AIR },
	StallPotions = { Piece = EPieces.PotionTable, Radius = 3.4 + HOLD_AIR },
	StallRobot = { Piece = EPieces.TraderRobot, Radius = 3 + HOLD_AIR },
	StallShredder = { Piece = EPieces.Shredder, Radius = 3.5 + HOLD_AIR },
	StallCorner = { Piece = EPieces.SellRing, Radius = StallCore.Tune.SELL_RING + HOLD_AIR },
	StallChest = { Piece = EPieces.ChestHole, Radius = 8.4 + HOLD_AIR, Reach = StallCore.Tune.CHEST_REACH },
} :: { [string]: THold })

type TCard = { Id: number, Rarity: number }

-- The stall standing now (nil while packed): its pieces' frames, its wave, its goods.
local pieces: { CFrame }? = nil
local round = 1
local relics: { TData.TRelic } = {}
local cards: { TCard } = {}
local abilities: { TData.TAbility } = {}
local potions: { TData.TPotion } = {}
-- Each player's own relic counter once they roll the dice, their rolls this rest, and how many of each good (relics,
-- cards, abilities, potions, in order: StallCore's 6 + 4 + 4 + 4) they took.
local counters: { [Player]: { TData.TRelic } } = {}
local rolls: { [Player]: number } = {}
local bought: { [Player]: { number } } = {}
-- Who bought Gold with Robux this run (MatchService's Gold packs, GoldBought), by UserId: kept for the match's whole
-- life (a server is one run), so leaving and coming back does not clear it.
local paidGold: { [number]: true } = {}
-- Mythic Chests bought and still opening: each buyer's `Index`th good comes out at the game clock's `At` (Index 0: its
-- pop, paying `Gold`).
local opening: { { Player: Player, At: number, Index: number, Gold: number } } = {}
-- Each buyer whose chest is with them, until when (the game clock), and when their look was last told.
local facing: { [Player]: number } = {}
local facingToldAt = 0
local random = Random.new()

-- Whether the stall comes at a rest (SwitchesCore): RestService lengthens the rest for it.
function StallService.IsOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.Stall)
end

-- Whether the Mythic Chest is offered to `player`: a paid random item, where those are allowed.
local function isChestOffered(player: Player): boolean
	return StallCore.PRODUCT ~= 0
		and SwitchesCore.IsProductOn(StallCore.PRODUCT)
		and not ShopService.IsRandomRestricted(player)
end

-- Whether the dice are offered to `player`: Gold they earned rolls them anywhere; once they have bought Gold with
-- Robux, a roll is a paid random item, so not where those are restricted for them.
local function isDiceOffered(player: Player): boolean
	return not paidGold[player.UserId] or not ShopService.IsRandomRestricted(player)
end

local function counterOf(player: Player): { TData.TRelic }
	return counters[player] or relics
end

local function boughtOf(player: Player): { number }
	local list = bought[player]
	if list then return list end
	local made = table.create(StallCore.POTION_SLOTS + StallCore.POTIONS, 0)
	bought[player] = made
	return made
end

-- A good's place in a player's bought list.
local function slotOf(stand: number, index: number): number
	if stand == EStands.Relics then return index end
	if stand == EStands.Cards then return StallCore.RELICS + index end
	if stand == EStands.Potions then return StallCore.POTION_SLOTS + index end
	return StallCore.RELICS + StallCore.CARDS + index
end

local function idsOf(list: { TData.TRelic | TData.TAbility | TData.TPotion }): { number }
	local ids = table.create(#list)
	for index, item in list do
		ids[index] = item.Id
	end
	return ids
end

local function tell(player: Player)
	local placed = pieces
	if not placed then return end
	ServerNetworkStall.Opened.Fire(
		player,
		placed,
		round,
		idsOf(counterOf(player)),
		cards,
		idsOf(abilities),
		idsOf(potions),
		boughtOf(player),
		rolls[player] or 0,
		isDiceOffered(player),
		isChestOffered(player)
	)
end

-- Six different relics players can have, by the stall's odds, unlike those in `unlike` where it can. `owner`: whose own
-- counter it is (the dice's), never dealt one they hold the most of.
local function rollRelics(unlike: { TData.TRelic }?, owner: Player?): { TData.TRelic }
	local list: { TData.TRelic } = {}
	for _ = 1, Tune.RELIC_TRIES do
		if #list >= StallCore.RELICS then break end
		local relic = RelicsCore.Roll(StallTune.RELIC_ODDS, random)
		if not relic or table.find(list, relic) then continue end
		if owner and RelicsService.CopiesOf(owner, relic) >= RelicsCore.MOST_COPIES then continue end
		if unlike and table.find(unlike, relic) and #DataCore.Relics.All > FRESH_RELICS then continue end
		table.insert(list, relic)
	end
	return list
end

-- Whether everybody here holds the most of upgrade `upgradeId`.
local function isMostForAll(upgradeId: number): boolean
	for _, player in Players:GetPlayers() do
		if UpgradesService.CanTake(player, upgradeId) then return false end
	end
	return true
end

-- Four different upgrades players can take (Enabled, not switched off), each at a rarity rolled as the pod's are. The
-- stand is the whole squad's, so one somebody holds the most of is still dealt (it stands grey for them); one everybody
-- does only fills a pad nothing else can.
local function rollCards(): { TCard }
	local pool: { TData.TUpgrade }, spent: { TData.TUpgrade } = {}, {}
	for _, upgrade in DataCore.Upgrades.All do
		if not SwitchesCore.IsOn("Upgrades", upgrade.Name) then continue end
		table.insert(if isMostForAll(upgrade.Id) then spent else pool, upgrade)
	end
	local list: { TCard } = {}
	for _, from in { pool, spent } do
		while #list < StallCore.CARDS and #from > 0 do
			local upgrade = table.remove(from, random:NextInteger(1, #from)) :: TData.TUpgrade
			table.insert(list, { Id = upgrade.Id, Rarity = UpgradesCore.RollRarity(random:NextNumber()) })
		end
	end
	return list
end

-- Whether `ability` may be sold now: its class is not switched off.
local function isSold(ability: TData.TAbility): boolean
	local owner = AbilitiesCore.OwnerOf(ability)
	return owner ~= nil and SwitchesCore.IsOn("Classes", owner.Name)
end

-- Four different abilities, of other classes than the squad plays where there are enough (a taste of another class is
-- the stall's point, and the best ad for its bundle).
local function rollAbilities(): { TData.TAbility }
	local played: { [TData.TAbility]: true } = {}
	for _, player in Players:GetPlayers() do
		for _, ability in AbilityService.GetClass(player).Abilities do
			played[ability] = true
		end
	end
	local others: { TData.TAbility }, own: { TData.TAbility } = {}, {}
	for _, ability in StallCore.ABILITIES_SOLD do
		if isSold(ability) then table.insert(if played[ability] then own else others, ability) end
	end
	local list: { TData.TAbility } = {}
	for _, pool in { others, own } do
		while #list < StallCore.ABILITIES and #pool > 0 do
			table.insert(list, table.remove(pool, random:NextInteger(1, #pool)) :: TData.TAbility)
		end
	end
	return list
end

-- Four different potions for the table, all worth about the same (StallCore.POTION_POOLS), none switched off; fewer when
-- neither pool has four left on, none with the Mutation Lab off.
local function rollPotions(): { TData.TPotion }
	if not SwitchesCore.IsSystemOn(ESystems.MutationLab) then return {} end
	local first = random:NextInteger(1, #StallCore.POTION_POOLS)
	local best: { TData.TPotion } = {}
	for turn = 0, #StallCore.POTION_POOLS - 1 do
		local pool: { TData.TPotion } = {}
		for _, potion in StallCore.POTION_POOLS[(first + turn - 1) % #StallCore.POTION_POOLS + 1] do
			if SwitchesCore.IsOn("Potions", potion.Name) then table.insert(pool, potion) end
		end
		local list: { TData.TPotion } = {}
		while #list < StallCore.POTIONS and #pool > 0 do
			table.insert(list, table.remove(pool, random:NextInteger(1, #pool)) :: TData.TPotion)
		end
		if #list > #best then best = list end
		if #best >= StallCore.POTIONS then break end
	end
	return best
end

-- The standing bodies' middle, nil with none.
local function squadMiddle(): Vector3?
	local middle, count = Vector3.zero, 0
	for _, root in CharactersQuery do
		middle += root.Position
		count += 1
	end
	return if count > 0 then middle / count else nil
end

-- Whether the stall can stand with its pieces at `placed`: level floor under each, nothing of the map in its boxes,
-- no floor held by another thing (a pod, a pad's point).
local function fits(nav: ArenaCore.TNavGrid, frame: CFrame, placed: { CFrame }, footprint: { vector }): boolean
	for _, index in
		{
			EPieces.Counter,
			EPieces.CardStand,
			EPieces.AbilityStand,
			EPieces.PotionTable,
			EPieces.Shredder,
			EPieces.SellRing,
		}
	do
		local at = placed[index].Position
		local node = ArenaCore.NodeAt(nav, at.X, at.Y, at.Z, ArenaCore.MAX_STEP)
		local floor = if node ~= ArenaCore.NO_NODE then levelFloor.At(nav, node, footprint, Tune.LEVEL) else nil
		if not floor or math.abs(floor.y - frame.Position.Y) > Tune.LEVEL then return false end
	end
	local Layout = StallCore.Layout
	local body = frame:PointToWorldSpace(Layout.BODY_MIDDLE)
	local corner = frame:PointToWorldSpace(Layout.CORNER_MIDDLE)
	local yaw = math.atan2(-frame.LookVector.X, -frame.LookVector.Z)
	return mapRoom.IsClear(vector.create(body.X, body.Y, body.Z), Layout.BODY_SIZE, Tune.LIFT, yaw)
		and mapRoom.IsClear(vector.create(corner.X, corner.Y, corner.Z), Layout.CORNER_SIZE, Tune.LIFT, yaw)
end

-- Open floor by the squad for the whole stall, its front toward them: the nearest that fits, nil with none.
local function searchPieces(): { CFrame }?
	local nav = ArenaCore.Nav
	local middle = squadMiddle()
	if not nav or nav.NodeCount == 0 or not middle then return nil end
	local footprint = levelFloor.Footprint(Tune.FOOTPRINT)
	local start = random:NextNumber(0, 2 * math.pi)
	for out = Tune.NEAR, Tune.FAR, Tune.STEP do
		for turn = 0, Tune.TURNS - 1 do
			local angle = start + turn * 2 * math.pi / Tune.TURNS
			local x, z = middle.X + math.cos(angle) * out, middle.Z + math.sin(angle) * out
			local node = ArenaCore.NodeAt(nav, x, middle.Y, z, ArenaCore.MAX_STEP * 4)
			local floor = if node ~= ArenaCore.NO_NODE then levelFloor.At(nav, node, footprint, Tune.LEVEL) else nil
			if not floor then continue end
			local at = Vector3.new(floor.x, floor.y, floor.z)
			local frame = CFrame.lookAt(at, Vector3.new(middle.X, at.Y, middle.Z))
			local placed = StallCore.PiecesAt(frame)
			if fits(nav, frame, placed, footprint) then return placed end
		end
	end
	return nil
end

-- Where the map places the stall: its pieces, each missing one where the layout puts it round the counter; nil for a
-- map that places none.
local function plannedPieces(): { CFrame }?
	local planned = arenaMap.StallPieces()
	if not planned then return nil end
	local counter = planned.Counter
	if not counter then
		warn("[StallService] the map's Stall has no Counter: the stall is placed on open floor instead")
		return nil
	end
	local Layout = StallCore.Layout
	local defaults = StallCore.PiecesAt(counter * CFrame.new(-Layout.COUNTER))
	local placed = table.create(#StallCore.PIECES)
	for index, name in StallCore.PIECES do
		placed[index] = planned[name] or defaults[index]
	end
	if not planned.SellRing then
		placed[EPieces.SellRing] = placed[EPieces.Shredder] * CFrame.new(0, 0, -Layout.RING_OUT)
	end
	return placed
end

-- The rest opens: the robot sets up its stall, if it is on and there is room for it, where the map places it, or with
-- `canSearch` on open floor by the squad. Returns whether it stands.
function StallService.Open(canSearch: boolean): boolean
	if pieces then return true end
	if not StallService.IsOn() then return false end
	local placed = if canSearch then searchPieces() else plannedPieces()
	if not placed then
		if canSearch then warn("[StallService] no room on this map for the stall: this rest has none") end
		return false
	end

	pieces = placed
	round = math.max(RoundService.Round, 1)
	relics = rollRelics()
	cards = rollCards()
	abilities = rollAbilities()
	potions = rollPotions()
	-- The last visit's potions were good until this one.
	MutationService.EndTreats()
	for key, hold in HOLDS do
		local at = placed[hold.Piece].Position
		mapRoom.Hold(key, vector.create(at.X, at.Y, at.Z), hold.Radius, hold.Reach)
	end
	local shop = (
		placed[EPieces.Counter].Position
		+ placed[EPieces.CardStand].Position
		+ placed[EPieces.AbilityStand].Position
	) / 3
	mapRoom.Hold("StallShop", vector.create(shop.X, shop.Y, shop.Z), SHOP_FLOOR + HOLD_AIR)
	for _, player in Players:GetPlayers() do
		tell(player)
		if isChestOffered(player) then AnalyticsEventsService.LogOffer(player, "MythicChest", "Shown") end
	end
	return true
end

-- The floor of the standing stall's opening, where the squad comes in between its stands; nil with none standing.
function StallService.Front(): Vector3?
	return if pieces then (pieces[EPieces.Counter] * CFrame.new(0, 0, -FRONT_OUT)).Position else nil
end

-- The rest is over: the robot packs up and leaves.
function StallService.Close()
	if not pieces then return end
	pieces = nil
	table.clear(counters)
	table.clear(rolls)
	table.clear(bought)
	for key in HOLDS do
		mapRoom.Free(key)
	end
	mapRoom.Free("StallShop")
	ServerNetworkStall.Closed.FireAll()
end

-- `player`'s root while they stand, nil otherwise.
local function standingRoot(player: Player): BasePart?
	if not CharacterService.IsStanding(player) then return nil end
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

-- Whether `root` stands within `reach` of `at` (plus the slack for a body still moving as it asks).
local function isNear(root: BasePart, at: Vector3, reach: number): boolean
	return (root.Position - at).Magnitude <= reach + StallTune.ASK_SLACK
end

-- What the good on `stand`'s `pad` is for `player`, its index on its stand and its price; nil for none (the dice's pad).
local function goodOf(player: Player, stand: number, pad: number): (any, number?, number?)
	if stand == EStands.Relics then
		local index = StallCore.RelicIndex(pad)
		local relic = if index then counterOf(player)[index] else nil
		if not relic then return nil, nil, nil end
		return relic, index, StallCore.RelicPrice(round, relic)
	elseif stand == EStands.Cards then
		local card = cards[pad]
		if not card then return nil, nil, nil end
		return card, pad, StallCore.CardPrice(round, card.Rarity)
	elseif stand == EStands.Abilities then
		local ability = abilities[pad]
		if not ability then return nil, nil, nil end
		return ability, pad, StallCore.AbilityPrice(round)
	elseif stand == EStands.Potions then
		local potion = potions[pad]
		if not potion then return nil, nil, nil end
		return potion, pad, 0
	end
	return nil, nil, nil
end

-- Whether `player` can hold one more of what is on `stand`.
local function canTake(player: Player, stand: number, good: any): boolean
	if stand == EStands.Relics then return RelicsService.CopiesOf(player, good) < RelicsCore.MOST_COPIES end
	if stand == EStands.Cards then return UpgradesService.CanTake(player, good.Id) end
	if stand == EStands.Potions then return not StallCore.HasDrunk(boughtOf(player)) end
	return AbilityService.CanTakeCharge(player, good)
end

-- A good handed over, flying out of `from`: a relic rises out of its pad in its own light (relicShow), a card's sum is
-- told, an ability's charge flies into the slot.
local function give(player: Player, stand: number, good: any, from: Vector3)
	if stand == EStands.Relics then
		RelicsService.Grant(player, good, RelicsCore.HOW.Found, from)
	elseif stand == EStands.Cards then
		UpgradesService.GrantCard(player, good.Id, good.Rarity)
	elseif stand == EStands.Potions then
		MutationService.DrinkTreat(player, StallCore.PotionEffects(good))
	else
		AbilityService.GiveCharge(player, good, from)
	end
end

local function nameOf(stand: number, good: any): string
	if stand == EStands.Cards then
		local upgrade = UPGRADES[good.Id]
		return if upgrade then upgrade.Name else "Card"
	end
	return good.Name
end

-- The flat way `player` looks: their camera's (CameraSync), their body's before the first.
local function wayOf(player: Player, root: BasePart): Vector3
	local look = AOIService.GetCameraLook(player)
	return StallCore.FlatWay(look or root.CFrame.LookVector, root.CFrame.LookVector)
end

-- One of `player`'s Mythic Chest's goods (`index`, 1 to its GOODS) out of its mouth where it hangs before them
-- (StallCore.ChestHang, where they look): the first a relic of Epic or better, each other a one-use ability now and then
-- (one the hotbar has room for: told to everybody first, so it comes out in its vase) or a relic.
local function spitGood(player: Player, index: number)
	local chest = StallCore.Chest
	local root = standingRoot(player)
	local from = if root
		then StallCore.ChestHang(root.Position, wayOf(player, root)).Position + Vector3.yAxis * chest.MOUTH
		else nil
	local isAbility = index > 1 and random:NextNumber() < chest.ABILITY_SHARE
	local pool: { TData.TAbility } = {}
	if isAbility then
		for _, ability in StallCore.ABILITIES_SOLD do
			if isSold(ability) and AbilityService.CanTakeCharge(player, ability) then table.insert(pool, ability) end
		end
	end
	if #pool > 0 then
		local ability = pool[random:NextInteger(1, #pool)]
		-- Before its charge: both go on the one network, in order, so the buyer's client has its vase out as it hears.
		ServerNetworkStall.ChestAbility.FireAll(player, ability.Id)
		AbilityService.GiveCharge(player, ability, from)
		return
	end
	RelicsService.GrantRolled(
		player,
		if index == 1 then chest.EPIC_ODDS else chest.GOOD_ODDS,
		RelicsCore.HOW.Found,
		from
	)
end

-- The Mythic Chest bought by `player` (MatchService's grant): it flies to them and opens on the game clock, as their
-- client shows it (StallCore.ChestGoodAt), each good coming out of its mouth as it is spat.
function StallService.GiveChest(player: Player)
	ServerNetworkStall.ChestBought.FireAll(player)
	local now = TimeCore.GameClock
	-- Its Gold at this rest's wave, as every client works it out from the round it was told.
	table.insert(
		opening,
		{ Player = player, At = now + StallCore.ChestPayAt(), Index = 0, Gold = StallCore.ChestGold(round) }
	)
	for index = 1, StallCore.Chest.GOODS do
		table.insert(opening, { Player = player, At = now + StallCore.ChestGoodAt(index), Index = index, Gold = 0 })
	end
	facing[player] = now + StallCore.ChestGoodAt(StallCore.Chest.GOODS) + Tune.FACING_AFTER
end

-- Every buyer's look told, while their chest is with them.
local function tellFacing(now: number)
	if not next(facing) or now - facingToldAt < 1 / Tune.FACING_HZ then return end
	facingToldAt = now
	for player, untilAt in facing do
		local root = if player.Parent and now < untilAt then standingRoot(player) else nil
		if not root then
			if now >= untilAt or not player.Parent then facing[player] = nil end
			continue
		end
		local way = wayOf(player, root)
		local yaw = math.atan2(-way.X, -way.Z) % (2 * math.pi)
		ServerNetworkStall.ChestFacing.FireAll(player, math.floor(yaw / (2 * math.pi) * 65535 + 0.5))
	end
end

StallService.OnStart = function()
	RunService.Heartbeat:Connect(function()
		for index = #opening, 1, -1 do
			local due = opening[index]
			if TimeCore.GameClock < due.At then continue end
			table.remove(opening, index)
			if not due.Player.Parent then continue end
			if due.Index == 0 then
				-- Told before the Gold: the buyer's client holds it back from the counter until the coins it pours land.
				ServerNetworkStall.ChestPaid.FireAll(due.Player, due.Gold)
				EconomyService.AddGold(due.Player, due.Gold, EEconomySources.Robux, "MythicChest")
			else
				spitGood(due.Player, due.Index)
			end
		end
		tellFacing(TimeCore.GameClock)
	end)
end

StallService.OnPlayerConnected = function(player: Player)
	if pieces then tell(player) end
end :: TPlayerEvents.OnPlayerConnected

-- `player` bought Gold with Robux (MatchService's Gold packs): where paid random items are restricted for them, their
-- dice go, at once if the stall stands.
function StallService.GoldBought(player: Player)
	local wasOffered = isDiceOffered(player)
	paidGold[player.UserId] = true
	if wasOffered and not isDiceOffered(player) and pieces then ServerNetworkStall.DiceGone.Fire(player) end
end

StallService.OnPlayerDisconnected = function(player: Player)
	counters[player] = nil
	rolls[player] = nil
	bought[player] = nil
	facing[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A good's prompt held. Guards: the stall stands, the sender stands by the good, it is still in stock for them, they
-- can hold one more (a potion: they have had none off this table), and they can pay (a potion is free).
ClientNetworkStall.Buy.On(function(player: Player, stand: number, pad: number)
	local placed = pieces
	local root = standingRoot(player)
	if not placed or not root then return end
	local good, index, price = goodOf(player, stand, pad)
	if not good or not index or not price then return end
	local at = StallCore.GoodAt(placed, stand, pad)
	if not isNear(root, at, StallTune.LOOK_REACH) then return end
	local list = boughtOf(player)
	local slot = slotOf(stand, index)
	if list[slot] >= StallTune.STOCK or not canTake(player, stand, good) then return end
	if price > 0 and not EconomyService.TrySpendGold(player, price, EEconomySources.Stall, nameOf(stand, good)) then
		return
	end

	list[slot] += 1
	give(player, stand, good, at + Vector3.yAxis)
	ServerNetworkStall.Bought.FireAll(player, stand, pad, list[slot])
end)

-- The dice's prompt held: a new counter of relics for this player alone, their stock of each fresh. Guards: the stall
-- stands, the sender stands by the dice, they have rolls left and the dice are offered to them, and they can pay.
ClientNetworkStall.Roll.On(function(player: Player)
	local placed = pieces
	local root = standingRoot(player)
	if not placed or not root or not isDiceOffered(player) then return end
	local done = rolls[player] or 0
	local price = StallCore.DicePrice(round, done)
	if not price then return end
	if not isNear(root, StallCore.GoodAt(placed, EStands.Relics, StallCore.DICE_PAD), StallTune.LOOK_REACH) then
		return
	end
	if not EconomyService.TrySpendGold(player, price, EEconomySources.StallDice) then return end

	done += 1
	rolls[player] = done
	local counter = rollRelics(counterOf(player), player)
	counters[player] = counter
	local list = boughtOf(player)
	for index = 1, StallCore.RELICS do
		list[index] = 0
	end
	ServerNetworkStall.Rolled.Fire(player, idsOf(counter), done)
end)

-- A relic picked in the sell corner's panel: a copy of it into the shredder, half its price back. Guards: the stall
-- stands, the sender stands in the ring and holds a copy of their own.
ClientNetworkStall.Sell.On(function(player: Player, relicId: number)
	local placed = pieces
	local root = standingRoot(player)
	local relic = RELICS[relicId]
	if not placed or not root or not relic then return end
	local ring = placed[EPieces.SellRing].Position
	local flat = Vector3.new(root.Position.X - ring.X, 0, root.Position.Z - ring.Z)
	if flat.Magnitude > StallTune.SELL_RING + StallTune.ASK_SLACK then return end
	if not RelicsService.TakeOne(player, relic, RelicsCore.HOW.Sold) then return end

	-- Told before the Gold: the seller's client holds it back from the counter until the coins it pours land.
	local price = StallCore.SellPrice(round, relic)
	ServerNetworkStall.Sold.FireAll(player, relic.Id, price)
	EconomyService.AddGold(player, price, EEconomySources.StallSale, relic.Name)
end)

-- The Mythic Chest's prompt held: its purchase opens. Guards: the stall stands, the sender stands by the chest, and it
-- is offered to them.
ClientNetworkStall.AskChest.On(function(player: Player)
	local placed = pieces
	local root = standingRoot(player)
	if not placed or not root or not isChestOffered(player) then return end
	-- Flat from the hole's middle, as the client's prompt is: the chest hovers high over it.
	local flat = (root.Position - placed[EPieces.ChestHole].Position) * Vector3.new(1, 0, 1)
	if flat.Magnitude > StallTune.CHEST_REACH + StallTune.ASK_SLACK then return end
	AnalyticsEventsService.LogOffer(player, "MythicChest", "Asked")
	PurchasesService.Prompt(player, StallCore.PRODUCT)
end)

return Ignis.Register(StallService)
