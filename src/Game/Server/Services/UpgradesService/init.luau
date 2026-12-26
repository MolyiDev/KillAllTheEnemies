-- The run upgrades: every few waves' worth of kills (RoundService.OnRoundKilled, UpgradesCore.WAVES_PER_POD), or a while
-- of waves for a squad taking its time (UpgradesCore.POD_EVERY_SECONDS), owes each player a few hands of three cards (UpgradesCore.HANDS_PER_POD, UpgradesCore.Deal), one card of each kept for the run,
-- and a pod lands among the players with every hand owed (Pod: where, and its landing's blast). As its power comes on
-- it raises a dome (UpgradesCore.POD_DOME_RADIUS, GlobalShared/Utils/domes) that no monster comes into and whose inside
-- is out of the fight both ways, so a pick costs fight time and never health. The game never stops for it: a player
-- walks to a face of it and holds its prompt, a hand at a time; picked within its first seconds (while it is hot) every
-- card is one rarity higher, and whatever is still owed when its time is up is picked for its player, so no upgrade is
-- ever lost to the timer. What the picks add up to is in Utils/upgradeStats, read by the services whose numbers they
-- change.
--
-- No pod comes while a boss is coming or up (RoundService.IsBossTime): one out as it comes takes off with every hand on
-- it still owed (a hand dealt stays as it was), and a pod brings them once the boss's fall has been seen and its rest
-- is over (RoundService.IsRestTime: whoever extracts has gone, the rest pick with no pod in the way). Nor while an
-- event runs (EventsService holds it, and starts no event while one is out or due): one thing happens at a time, so a
-- pick is never cut into by an event (the user, 2026-12-11). Every time of the pod is on the game clock, which a
-- stopped match holds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(ServerScriptService.GlobalServer.Network)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local CharacterService = require(script.Parent.CharacterService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EquipmentDropsService = require(script.Parent.EquipmentDropsService)
local RoundService = require(script.Parent.RoundService)
local Pod = require(script.Pod)
local mapRoom = require(script.Parent.Parent.Utils.mapRoom)
local navFoot = require(script.Parent.Parent.Utils.navFoot)
local passives = require(script.Parent.Parent.Utils.passives)
local upgradeStats = require(script.Parent.Parent.Utils.upgradeStats)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkUpgrades = Network.Server.Upgrades
local ServerNetworkHeld = NetworkMeta.Server.Held
local ClientNetworkUpgrades = Network.Client.Upgrades

local UPGRADES = DataCore.Upgrades.ById
local ALL_UPGRADES = DataCore.Upgrades.All
local RARITY_NAMES: { [number]: string } = {}
for name, rarity in ERarities :: { [string]: number } do
	RARITY_NAMES[rarity] = name
end

type THand = {
	Cards: { UpgradesCore.TCard },
	Rerolls: number,
}

type TRun = {
	Levels: { [number]: number },
	-- The upgrades taken, in the order first taken, and the rarest each was taken at (the squad screen's cards).
	Order: { number },
	Rarities: { [number]: number },
	-- Hands owed and not yet dealt; the one dealt (Hand) is owed too until it is picked, and stays dealt across pods.
	Owed: number,
	Hand: THand?,
	-- The kills that may still heal as of the game clock they were last counted at (LIFESTEAL_KILLS).
	HealsLeft: number?,
	HealedAt: number?,
}

type TPod = {
	At: vector,
	Yaw: number,
	-- Game clock it lands at.
	LandsAt: number,
	-- Game seconds from its landing each player's picks are hot: one standing at it (BaseHot: UpgradesCore.HotSeconds
	-- of the most hands any one player had on it as it was called) and their walk to it as it was called
	-- (Pod.WalkSeconds), so whoever runs at once is as hot on arrival wherever it fell.
	Hot: { [Player]: number },
	BaseHot: number,
	-- Game seconds from its landing to the rest being picked: the longest heat and POD_COOL_SECONDS.
	Seconds: number,
	IsLanded: boolean,
	IsDomed: boolean,
	IsOpen: boolean,
	-- Its foot's and its dome's walled nodes while they stand.
	Nodes: { number },
	DomeNodes: { number },
	-- Game clock it takes off at once nothing is left on it (nil while something is).
	LeaveAt: number?,
}

local Tune = table.freeze({
	-- Real seconds after a boss falls before the pod it held back is called, so its whole fall and DEFEATED are seen
	-- first (the T-Rex's Death clip runs 4 s and its soul leaves the pile by 5.1 s of game time, which the fall's slow
	-- motion puts about 0.7 s later in real time, TimeService.SlowMotion); and after the last piece it dropped has left
	-- a player's screen.
	AFTER_BOSS_SECONDS = 6.2,
	AFTER_DROP_SECONDS = 0.4,
	-- Real seconds after NUKE ALL is set off before a pod is called, so the blast, the bodies coming apart and its
	-- banner are seen whole first (the banner is up HudController/Announce.SECONDS from the blast's start).
	AFTER_NUKE_SECONDS = 3.6,
	-- A pod with no floor found is looked for again this often (real seconds).
	RETRY_SECONDS = 0.5,
	-- A pick is taken hot this long past the pod's cooling: the player saw it hot as they pressed.
	HOT_GRACE = 0.3,
	-- A player picks from within POD_REACH flat and this far up or down.
	REACH_HEIGHT = 13,
})

-- Its dome's key in `domes`.
local DOME = "UpgradePod"

local UpgradesService = {}

-- (player, upgrade data Id): `player` took a card of a passive, picked at the pod or bought at the stall: the index's
-- count (IndexService).
UpgradesService.OnFound = Signal.new()

local runs: { [Player]: TRun } = {}
local random = Random.new()
local pod: TPod? = nil
-- A pod is wanted: the waves it brings were killed (or the console gave a hand), and it comes once nothing holds it.
local isPodWanted = false
-- Whether a boss was coming or up last frame, and the os.clock a pod a fallen boss or a nuke held back may come at (0
-- for none), and the os.clock a pod with no floor found is looked for again at.
local wasBossTime = false
local resumeAt = 0
local retryAt = 0
-- An event is running or has just ended (HoldForEvent): a pod wanted waits.
local isEventHolding = false
-- The waves' worth of kills and the game seconds of waves since hands were last owed, and the game clock those seconds
-- were last counted to.
local wavesSincePod = 0
local podSeconds = 0
local podClockAt = 0

-- Everybody told what `player`'s run has taken (Held.Upgrades: their cards on the squad screen), or only `to`.
local function tellHeld(player: Player, to: Player?)
	local run = runs[player]
	if not run then return end
	local list = table.create(#run.Order)
	for _, id in run.Order do
		local level = run.Levels[id] or 0
		if level <= 0 then continue end
		table.insert(list, {
			Id = id,
			Level = math.min(level, 255),
			Rarity = run.Rarities[id] or ERarities.Common,
			Sum = upgradeStats.Get(player, id),
		})
	end
	if to then
		ServerNetworkHeld.Upgrades.Fire(to, player, list)
	else
		ServerNetworkHeld.Upgrades.FireAll(player, list)
	end
end

-- One more card of `upgradeId` in `run`, taken at `rarity`, at `level`.
local function take(run: TRun, upgradeId: number, level: number, rarity: number)
	if not run.Levels[upgradeId] or run.Levels[upgradeId] <= 0 then
		if not table.find(run.Order, upgradeId) then table.insert(run.Order, upgradeId) end
	end
	run.Levels[upgradeId] = level
	run.Rarities[upgradeId] = math.max(run.Rarities[upgradeId] or 0, rarity)
end

-- Every hand `run` still has on the pod: the one dealt and the ones owed.
local function heldOf(run: TRun): number
	return run.Owed + (if run.Hand then 1 else 0)
end

local function offer(player: Player, run: TRun, hand: THand, isReroll: boolean)
	ServerNetworkUpgrades.Offer.Fire(player, {
		Cards = hand.Cards,
		Owed = math.min(heldOf(run), 255),
		RerollPrice = UpgradesCore.RerollPrice(hand.Rerolls),
		IsReroll = isReroll,
	})
end

-- Deals `player` their next hand at the open pod, unless one is up: the one dealt before, else a new one. A player
-- with every upgrade at its last level is owed nothing more.
local function dealNext(player: Player, run: TRun)
	local current = pod
	if not current or not current.IsOpen then return end
	local hand = run.Hand
	if hand then
		offer(player, run, hand, false)
		return
	end
	if run.Owed <= 0 then return end

	local cards = UpgradesCore.Deal(ALL_UPGRADES, run.Levels, nil, random)
	if #cards == 0 then
		run.Owed = 0
		return
	end
	run.Owed -= 1
	local dealt: THand = { Cards = cards, Rerolls = 0 }
	run.Hand = dealt
	offer(player, run, dealt, false)
end

-- Owes `player` `hands` more hands (a pod's waves' kills, or the console's one), and a pod comes for them.
function UpgradesService.Grant(player: Player, hands: number)
	local run = runs[player]
	if not run then return end
	run.Owed += hands
	isPodWanted = true
	-- A pod already open takes it too: the player sees the count go up.
	local current = pod
	if current and current.IsOpen then dealNext(player, run) end
end

-- Whether `player` can take one more card of `upgradeId` this run (under its MaxLevel).
function UpgradesService.CanTake(player: Player, upgradeId: number): boolean
	local run = runs[player]
	local data: TData.TUpgrade? = UPGRADES[upgradeId]
	if not run or not data then return false end
	return (run.Levels[upgradeId] or 0) < data.MaxLevel
end

-- One card of `upgradeId` at `rarity` for `player` outside the pod (bought at the trader robot's stall), as a pick
-- keeps it: its level, its amount on their sum, their client told the new sum. False when it cannot be taken.
function UpgradesService.GrantCard(player: Player, upgradeId: number, rarity: number): boolean
	if not UpgradesService.CanTake(player, upgradeId) then return false end
	local run = runs[player]
	local data: TData.TUpgrade = UPGRADES[upgradeId]
	take(run, upgradeId, (run.Levels[upgradeId] or 0) + 1, rarity)
	upgradeStats.Add(player, upgradeId, UpgradesCore.Amount(data, rarity))
	ServerNetworkUpgrades.Stat.Fire(player, upgradeId, upgradeStats.Get(player, upgradeId))
	tellHeld(player)
	UpgradesService.OnFound:Fire(player, upgradeId)
	return true
end

-- What `player`'s run adds up to for `upgradeId`, picks and potions together, becomes `amount` (the console's hand on
-- a stat, and each potion drunk), and their client is told: it works its own walk, fire rate and ability numbers from
-- the same sums. The cards' levels stay as they are.
function UpgradesService.SetStat(player: Player, upgradeId: number, amount: number)
	upgradeStats.Set(player, upgradeId, amount)
	ServerNetworkUpgrades.Stat.Fire(player, upgradeId, amount)
	local run = runs[player]
	if run and (run.Levels[upgradeId] or 0) > 0 then tellHeld(player) end
end

-- The console's `value` more of passive `name` for `player` (0 takes it off), told to every client: theirs works out its
-- walk, fire rate and ability numbers from it, and everybody's shapes their weapons with it. A standing body's max
-- health follows it.
function UpgradesService.SetPassive(player: Player, name: TData.TPassive, value: number)
	local before = passives.Console(player, name)
	if value == before then return end
	passives.SetConsole(player, name, value)
	ServerNetworkUpgrades.Passive.FireAll(player, name, value)
	if name ~= "MaxHealth" then return end
	local characterEntity = getCharacterEntityFromPlayer(player)
	if characterEntity then CharacterService.AddMaxHealth(characterEntity, value - before) end
end

-- Whether pods come at all: not with the pod switched off (SwitchesCore), or every upgrade it deals. The hands are owed
-- all the same, and a pod brings them once it is back on.
local function canPodCome(): boolean
	if not SwitchesCore.IsSystemOn(ESystems.UpgradePod) then return false end
	for _, data in ALL_UPGRADES do
		if SwitchesCore.IsOn("Upgrades", data.Name) then return true end
	end

	return false
end

-- Whether a pod is out or due (the waves it brings were killed and it waits to come): no event starts.
function UpgradesService.IsPodDue(): boolean
	return pod ~= nil or (isPodWanted and canPodCome())
end

-- Whether a pod is out: called, landing or open.
function UpgradesService.IsPodOut(): boolean
	return pod ~= nil
end

-- An event running, or the quiet after one, holds a pod not yet called (EventsService). One out already stays (no
-- event starts with one out).
function UpgradesService.HoldForEvent(isHeld: boolean)
	isEventHolding = isHeld
end

-- NUKE ALL was set off, or a revived squad's blasts are about to throw the crowd: no pod is called until it has played
-- out. One already out stays.
function UpgradesService.HoldForNuke()
	resumeAt = math.max(resumeAt, os.clock() + Tune.AFTER_NUKE_SECONDS)
end

-- The pod takes off: every hand dealt and not picked is taken back (it stays owed as it was, for the next pod).
local function sendAway()
	local current = pod
	if not current then return end
	pod = nil
	mapRoom.Free(DOME)
	navFoot.Free(current.Nodes)
	if current.IsDomed then
		domes.Clear(DOME)
		navFoot.Free(current.DomeNodes)
		Pod.BurstDome(current.At, UpgradesCore.POD_DOME_RADIUS)
	end
	if current.IsOpen then
		for player, run in runs do
			if run.Hand then ServerNetworkUpgrades.Picked.FireAll(player, 0, 0, false) end
		end
	end
	ServerNetworkUpgrades.PodGone.FireAll()
end

-- A new run: every level, every hand owed and the pod are gone.
function UpgradesService.ResetRun()
	upgradeStats.ClearAll()
	resumeAt = 0
	isPodWanted = false
	wavesSincePod = 0
	podSeconds = 0
	sendAway()
	for player, run in runs do
		table.clear(run.Levels)
		table.clear(run.Order)
		table.clear(run.Rarities)
		run.Owed = 0
		run.Hand = nil
		ServerNetworkUpgrades.Reset.Fire(player)
		tellHeld(player)
	end
end

-- Keeps card `index` of `player`'s hand at the pod, taken at `rarity`, and deals the next one they are owed.
local function pick(player: Player, run: TRun, hand: THand, index: number, rarity: number, isAuto: boolean)
	local card = hand.Cards[index]
	local data: TData.TUpgrade = UPGRADES[card.Id]
	run.Hand = nil
	take(run, card.Id, card.Level, rarity)
	upgradeStats.Add(player, card.Id, UpgradesCore.Amount(data, rarity))
	ServerNetworkUpgrades.Picked.FireAll(player, index, rarity, isAuto)
	tellHeld(player)
	AnalyticsEventsService.LogUpgradePicked(player, data.Name, RARITY_NAMES[rarity] or "Common", isAuto)
	UpgradesService.OnFound:Fire(player, card.Id)
	dealNext(player, run)
end

-- The console's `pod clear`: the pod out ends now as its time running out does (once open, every hand it holds picked
-- for its player at random) and takes off, and a pod due is not called (its hands stay owed
-- for the next). Returns whether there was a pod out or due.
function UpgradesService.PickAll(): boolean
	local current = pod
	local wasDue = isPodWanted
	isPodWanted = false
	if not current then return wasDue end
	if current.IsOpen then
		for player, run in runs do
			local hand = run.Hand
			-- Each hand picked in turn: a pick deals the next.
			while hand do
				local index = random:NextInteger(1, #hand.Cards)
				pick(player, run, hand, index, hand.Cards[index].Rarity, true)
				hand = run.Hand
			end
		end
	end
	sendAway()
	return true
end

-- Whether `player` stands where they can pick at `current`: up, and within its reach.
local function isAtPod(player: Player, current: TPod): boolean
	if not current.IsOpen or not CharacterService.IsStanding(player) then return false end
	local characterEntity = getCharacterEntityFromPlayer(player)
	local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
	if not root then return false end
	local position = root.Position
	local dx, dz = position.X - current.At.x, position.Z - current.At.z
	return dx * dx + dz * dz <= UpgradesCore.POD_REACH * UpgradesCore.POD_REACH
		and math.abs(position.Y - current.At.y) <= Tune.REACH_HEIGHT
end

-- Calls the pod down among the players, if anybody is owed a hand and a floor is found for it.
local function call(now: number)
	local hands = 0
	for _, run in runs do
		hands = math.max(hands, heldOf(run))
	end
	if hands == 0 then
		isPodWanted = false
		return
	end
	if now < retryAt then return end

	local at, yaw = Pod.Spot(random)
	if not at then
		retryAt = now + Tune.RETRY_SECONDS
		return
	end
	isPodWanted = false
	local baseHot = UpgradesCore.HotSeconds(hands)
	local hot: { [Player]: number } = {}
	local longest = baseHot
	for player in runs do
		local characterEntity = getCharacterEntityFromPlayer(player)
		local characterId = if characterEntity then World:get(characterEntity, Components.InstanceId) else nil
		local seconds = baseHot + (if characterId then Pod.WalkSeconds(at, characterId) else 0)
		hot[player] = seconds
		longest = math.max(longest, seconds)
	end
	local current: TPod = {
		At = at,
		Yaw = yaw,
		LandsAt = TimeCore.GameClock + UpgradesCore.POD_FALL_SECONDS,
		Hot = hot,
		BaseHot = baseHot,
		Seconds = longest + UpgradesCore.POD_COOL_SECONDS,
		IsLanded = false,
		IsDomed = false,
		IsOpen = false,
		Nodes = {},
		DomeNodes = {},
		LeaveAt = nil,
	}
	pod = current
	mapRoom.Hold(DOME, at, UpgradesCore.POD_DOME_RADIUS, UpgradesCore.POD_REACH)
	for player, seconds in hot do
		ServerNetworkUpgrades.PodCalled.Fire(
			player,
			at :: any,
			yaw,
			UpgradesCore.POD_FALL_SECONDS,
			seconds,
			current.Seconds
		)
	end
end

-- One frame of the pod out, at `gameNow`: its landing, its dome, its doors opening (the hands dealt), the time running
-- out (the rest picked for their players) and its take-off once nothing is left on it.
local function stepPod(current: TPod, gameNow: number)
	local age = gameNow - current.LandsAt
	if not current.IsLanded then
		if age < 0 then return end
		current.IsLanded = true
		Pod.Blast(current.At, RoundService.Round)
		current.Nodes = navFoot.Wall(current.At, UpgradesCore.POD_RADIUS)
	end
	if not current.IsDomed then
		if age < UpgradesCore.POD_DOME_SECONDS then return end
		current.IsDomed = true
		local radius = UpgradesCore.POD_DOME_RADIUS
		Pod.RaiseDome(current.At, radius)
		domes.Set(DOME, current.At, radius)
		current.DomeNodes = navFoot.Wall(current.At, radius)
	end
	if not current.IsOpen then
		if age < UpgradesCore.POD_OPEN_SECONDS then return end
		current.IsOpen = true
		for player, run in runs do
			dealNext(player, run)
		end
	end

	if age >= current.Seconds then
		for player, run in runs do
			local hand = run.Hand
			-- Each hand picked in turn: a pick deals the next, which is picked on the next pass.
			while hand do
				local index = random:NextInteger(1, #hand.Cards)
				pick(player, run, hand, index, hand.Cards[index].Rarity, true)
				hand = run.Hand
			end
		end
	end

	local isEmpty = true
	for _, run in runs do
		if run.Hand then isEmpty = false end
	end
	if not isEmpty then
		current.LeaveAt = nil
		return
	end
	if not current.LeaveAt then current.LeaveAt = gameNow + UpgradesCore.POD_LEAVE_SECONDS end
	if gameNow >= current.LeaveAt :: number then sendAway() end
end

-- Real seconds from `now` until the pod a fallen boss held back may come.
local function getAfterBossSeconds(now: number): number
	local seconds = Tune.AFTER_BOSS_SECONDS
	for player in runs do
		seconds = math.max(seconds, EquipmentDropsService.ShownUntil(player) + Tune.AFTER_DROP_SECONDS - now)
	end

	return seconds
end

-- Whether `run` has an upgrade left to take. Every one tops out by about the tenth pod (wave 50 on the waves alone,
-- about 33 for a slow squad, whose pods come by time), and hands owed past that called a pod that dealt nothing.
local function hasCardLeft(run: TRun): boolean
	for _, data in ALL_UPGRADES do
		if (run.Levels[data.Id] or 0) < data.MaxLevel and SwitchesCore.IsOn("Upgrades", data.Name) then return true end
	end

	return false
end

-- Every player with an upgrade left is owed the pod's hands, and the count to the next starts again.
local function owePod()
	wavesSincePod = 0
	podSeconds = 0
	for player, run in runs do
		if hasCardLeft(run) then UpgradesService.Grant(player, UpgradesCore.HANDS_PER_POD) end
	end
end

-- On the kill count reaching the round, not its clear: which bodies fell does not matter.
RoundService.OnRoundKilled:Connect(function()
	wavesSincePod += 1
	if wavesSincePod >= UpgradesCore.WAVES_PER_POD then owePod() end
end)

-- Lifesteal: a kill of his own heals the killer, LIFESTEAL_KILLS a second at most.
EnemiesService.OnEnemyDied:Connect(function(_, _, killer: Player?)
	if not killer then return end
	local heal = passives.Get(killer, "Lifesteal")
	if heal <= 0 then return end
	local run = runs[killer]
	local characterEntity = getCharacterEntityFromPlayer(killer)
	if not run or not characterEntity then return end
	local most = UpgradesCore.LIFESTEAL_KILLS
	local now = TimeCore.GameClock
	-- A new run sets the game clock back: math.max keeps what was left from going under.
	local left = math.min((run.HealsLeft or most) + math.max(now - (run.HealedAt or now), 0) * most, most)
	run.HealedAt = now
	run.HealsLeft = left
	-- A kill at full health heals nothing and counts for nothing.
	if left >= 1 and CharacterService.Heal(characterEntity, heal) > 0 then run.HealsLeft = left - 1 end
end)

UpgradesService.OnPlayerConnected = function(player: Player)
	runs[player] = { Levels = {}, Order = {}, Rarities = {}, Owed = 0, Hand = nil }
	-- What everybody here has taken, for their squad rows.
	for holder in runs do
		if holder ~= player then tellHeld(holder, player) end
	end
	for holder, sums in passives.EveryConsole() do
		for name, value in sums do
			ServerNetworkUpgrades.Passive.Fire(player, holder, name, value)
		end
	end

	local current = pod
	if current then
		current.Hot[player] = current.BaseHot
		ServerNetworkUpgrades.PodCalled.Fire(
			player,
			current.At :: any,
			current.Yaw,
			current.LandsAt - TimeCore.GameClock,
			current.BaseHot,
			current.Seconds
		)
	end
end :: TPlayerEvents.OnPlayerConnected

UpgradesService.OnPlayerDisconnected = function(player: Player)
	runs[player] = nil
	upgradeStats.Clear(player)
	passives.Clear(player)
end :: TPlayerEvents.OnPlayerDisconnected

-- The index is only a place in the hand this side dealt, so a client can name nothing it was not offered; the rarity
-- is worked out here from when it came.
ClientNetworkUpgrades.Pick.On(function(player: Player, index: number)
	local run = runs[player]
	local hand = if run then run.Hand else nil
	local current = pod
	if not run or not hand or not hand.Cards[index] or not current then return end
	if not isAtPod(player, current) then return end
	local age = TimeCore.GameClock - current.LandsAt - Tune.HOT_GRACE
	local rarity = UpgradesCore.RarityAt(hand.Cards[index].Rarity, age, current.Hot[player] or current.BaseHot)
	pick(player, run, hand, index, rarity, false)
end)

-- The guards are the pod's, the hand's and the purse's: at the pod, a hand up, and the Gold its next redeal costs,
-- taken in the same step.
ClientNetworkUpgrades.Reroll.On(function(player: Player)
	local run = runs[player]
	local hand = if run then run.Hand else nil
	local current = pod
	if not run or not hand or not current then return end
	if not isAtPod(player, current) then return end
	-- Dealt before it is paid for: with everything else switched off there may be nothing to put in its place.
	local cards = UpgradesCore.Deal(ALL_UPGRADES, run.Levels, hand.Cards, random)
	if #cards == 0 then return end
	local price = UpgradesCore.RerollPrice(hand.Rerolls)
	if not EconomyService.TrySpendGold(player, price, EEconomySources.Reroll) then return end

	hand.Rerolls += 1
	hand.Cards = cards
	offer(player, run, hand, true)
end)

-- A pod out as it is switched off takes off at once: events and waves wait for one, so a broken one must not stay. Its
-- hands are owed again.
SwitchesCore.Observe(function()
	if not canPodCome() then sendAway() end
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local gameNow = TimeCore.GameClock
	local elapsed = math.max(gameNow - podClockAt, 0)
	podClockAt = gameNow
	local isBossTime = RoundService.IsBossTime()
	if isBossTime and not wasBossTime then
		resumeAt = 0
		sendAway()
	elseif wasBossTime and not isBossTime then
		resumeAt = now + getAfterBossSeconds(now)
		-- A scripted run (the tutorial) has no upgrade pod.
		if not RoundService.IsScripted then isPodWanted = true end
	end
	wasBossTime = isBossTime
	if resumeAt > 0 and now >= resumeAt then resumeAt = 0 end

	if RoundService.State == RoundService.ERoundState.Idle then
		sendAway()
		return
	end

	-- The seconds to a pod owed by time run only while waves do and nothing is owed: a boss, a rest or a pod in the
	-- way stops them.
	local state = RoundService.State
	local isWaves = state == RoundService.ERoundState.Preparing or state == RoundService.ERoundState.Fighting
	if
		isWaves
		and not isPodWanted
		and not pod
		and not isBossTime
		and not RoundService.IsRestTime()
		and not RoundService.IsScripted
	then
		podSeconds += elapsed
		if podSeconds >= UpgradesCore.POD_EVERY_SECONDS then owePod() end
	end

	local current = pod
	if current then
		stepPod(current, TimeCore.GameClock)
	elseif
		isPodWanted
		and not isBossTime
		and resumeAt == 0
		and not isEventHolding
		and not RoundService.IsRestTime()
		and canPodCome()
	then
		call(now)
	end
end)

return Ignis.Register(UpgradesService)
