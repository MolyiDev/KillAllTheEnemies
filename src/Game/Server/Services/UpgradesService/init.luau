-- The run upgrades: every wave's worth of kills (RoundService.OnRoundKilled) owes each player a hand of three cards
-- (UpgradesCore.Deal), one of which they keep for the run, and every few waves (UpgradesCore.WAVES_PER_POD) a pod lands
-- among the players with every hand owed (Pod: where, and its landing's blast). As its power comes on it raises a dome
-- (UpgradesCore.POD_DOME_RADIUS, GlobalShared/Utils/domes) that no monster comes into and whose inside is out of the
-- fight both ways, so a pick costs fight time and never health. The game never stops for it: a player walks to a face
-- of it and holds its prompt, a hand at a time; picked within its first seconds (while it is hot) every
-- card is one rarity higher, and whatever is still owed when its time is up is picked for its player, so no upgrade is
-- ever lost to the timer. What the picks add up to is in Utils/upgradeStats, read by the services whose numbers they
-- change.
--
-- No pod comes while a boss is coming or up (RoundService.IsBossTime): one out as it comes takes off with every hand on
-- it still owed (a hand dealt stays as it was), and a pod brings them once the boss's fall has been seen. Every time of
-- the pod is on the game clock, which a stopped match holds.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Network = require(ServerScriptService.GlobalServer.Network)
local CharacterService = require(script.Parent.CharacterService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EquipmentDropsService = require(script.Parent.EquipmentDropsService)
local RoundService = require(script.Parent.RoundService)
local Pod = require(script.Pod)
local navFoot = require(script.Parent.Parent.Utils.navFoot)
local passives = require(script.Parent.Parent.Utils.passives)
local upgradeStats = require(script.Parent.Parent.Utils.upgradeStats)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local domes = require(ReplicatedStorage.GlobalShared.Utils.domes)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkUpgrades = Network.Server.Upgrades
local ClientNetworkUpgrades = Network.Client.Upgrades

local UPGRADES = DataCore.Upgrades.ById
local ALL_UPGRADES = DataCore.Upgrades.All

type THand = {
	Cards: { UpgradesCore.TCard },
	Rerolls: number,
}

type TRun = {
	Levels: { [number]: number },
	-- Hands owed and not yet dealt; the one dealt (Hand) is owed too until it is picked, and stays dealt across pods.
	Owed: number,
	Hand: THand?,
}

type TPod = {
	At: vector,
	Yaw: number,
	-- Game clock it lands at.
	LandsAt: number,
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
	REACH_HEIGHT = 10,
})

-- Its dome's key in `domes`.
local DOME = "UpgradePod"

local UpgradesService = {}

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

-- Owes `player` one more hand (a wave's kills, or the console's), and a pod comes for it.
function UpgradesService.Grant(player: Player, round: number)
	local run = runs[player]
	if not run then return end
	run.Owed += 1
	-- The console's hand calls a pod at once; a wave's waits for the pod's wave.
	if round == 0 then isPodWanted = true end
	-- A pod already open takes it too: the player sees the count go up.
	local current = pod
	if current and current.IsOpen then dealNext(player, run) end
end

-- What `player`'s run adds up to for `upgradeId`, picks and potions together, becomes `amount` (the console's hand on
-- a stat, and each potion drunk), and their client is told: it works its own walk, fire rate and ability numbers from
-- the same sums. The cards' levels stay as they are.
function UpgradesService.SetStat(player: Player, upgradeId: number, amount: number)
	upgradeStats.Set(player, upgradeId, amount)
	ServerNetworkUpgrades.Stat.Fire(player, upgradeId, amount)
end

-- NUKE ALL was set off: no pod is called until it has played out. One already out stays.
function UpgradesService.HoldForNuke()
	resumeAt = math.max(resumeAt, os.clock() + Tune.AFTER_NUKE_SECONDS)
end

-- The pod takes off: every hand dealt and not picked is taken back (it stays owed as it was, for the next pod).
local function sendAway()
	local current = pod
	if not current then return end
	pod = nil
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
	sendAway()
	for player, run in runs do
		table.clear(run.Levels)
		run.Owed = 0
		run.Hand = nil
		ServerNetworkUpgrades.Reset.Fire(player)
	end
end

-- Keeps card `index` of `player`'s hand at the pod, taken at `rarity`, and deals the next one they are owed.
local function pick(player: Player, run: TRun, hand: THand, index: number, rarity: number, isAuto: boolean)
	local card = hand.Cards[index]
	local data: TData.TUpgrade = UPGRADES[card.Id]
	run.Hand = nil
	run.Levels[card.Id] = card.Level
	upgradeStats.Add(player, card.Id, UpgradesCore.Amount(data, rarity))
	ServerNetworkUpgrades.Picked.FireAll(player, index, rarity, isAuto)
	dealNext(player, run)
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
	local isOwed = false
	for _, run in runs do
		if heldOf(run) > 0 then isOwed = true end
	end
	if not isOwed then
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
	pod = {
		At = at,
		Yaw = yaw,
		LandsAt = TimeCore.GameClock + UpgradesCore.POD_FALL_SECONDS,
		IsLanded = false,
		IsDomed = false,
		IsOpen = false,
		Nodes = {},
		DomeNodes = {},
		LeaveAt = nil,
	}
	ServerNetworkUpgrades.PodCalled.FireAll(at :: any, yaw, UpgradesCore.POD_FALL_SECONDS)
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

	if age >= UpgradesCore.POD_SECONDS then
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

-- On the kill count reaching the round, not its clear: which bodies fell does not matter.
RoundService.OnRoundKilled:Connect(function(round: number)
	for _, player in Players:GetPlayers() do
		UpgradesService.Grant(player, round)
	end
	if round % UpgradesCore.WAVES_PER_POD == 0 then isPodWanted = true end
end)

-- Lifesteal: a kill of his own heals the killer.
EnemiesService.OnEnemyDied:Connect(function(_, _, killer: Player?)
	if not killer then return end
	local heal = passives.Get(killer, "Lifesteal")
	if heal <= 0 then return end
	local characterEntity = getCharacterEntityFromPlayer(killer)
	if characterEntity then CharacterService.Heal(characterEntity, heal) end
end)

UpgradesService.OnPlayerConnected = function(player: Player)
	runs[player] = { Levels = {}, Owed = 0, Hand = nil }
	local current = pod
	if current then
		ServerNetworkUpgrades.PodCalled.Fire(
			player,
			current.At :: any,
			current.Yaw,
			current.LandsAt - TimeCore.GameClock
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
	pick(player, run, hand, index, UpgradesCore.RarityAt(hand.Cards[index].Rarity, age), false)
end)

-- The guards are the pod's, the hand's and the purse's: at the pod, a hand up, and the Gold its next redeal costs,
-- taken in the same step.
ClientNetworkUpgrades.Reroll.On(function(player: Player)
	local run = runs[player]
	local hand = if run then run.Hand else nil
	local current = pod
	if not run or not hand or not current then return end
	if not isAtPod(player, current) then return end
	if not EconomyService.TrySpendGold(player, UpgradesCore.RerollPrice(hand.Rerolls)) then return end

	hand.Rerolls += 1
	hand.Cards = UpgradesCore.Deal(ALL_UPGRADES, run.Levels, hand.Cards, random)
	offer(player, run, hand, true)
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	local isBossTime = RoundService.IsBossTime()
	if isBossTime and not wasBossTime then
		resumeAt = 0
		sendAway()
	elseif wasBossTime and not isBossTime then
		resumeAt = now + getAfterBossSeconds(now)
		isPodWanted = true
	end
	wasBossTime = isBossTime
	if resumeAt > 0 and now >= resumeAt then resumeAt = 0 end

	if RoundService.State == RoundService.ERoundState.Idle then
		sendAway()
		return
	end

	local current = pod
	if current then
		stepPod(current, TimeCore.GameClock)
	elseif isPodWanted and not isBossTime and resumeAt == 0 then
		call(now)
	end
end)

return Ignis.Register(UpgradesService)
