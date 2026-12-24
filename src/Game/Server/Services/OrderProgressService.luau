-- Counts what a run does toward each player's orders (OrdersCore) and writes it into their boards. A kill comes
-- dozens of times a second and a profile write clones the whole profile, so the counts gather in memory and are
-- written every FLUSH_SECONDS, and once more as the player leaves. A count that finishes a order is written at once,
-- its Prizes paid in the same write (prizes.Grant: there is no claim), and the player told (Orders.Completed), so the
-- notice lands on the kill that did it.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EnemiesService = require(script.Parent.EnemiesService)
local RoundService = require(script.Parent.RoundService)
local unsavedRun = require(script.Parent.Parent.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local savedThings = require(ServerScriptService.GlobalServer.Utils.savedThings)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkOrders = NetworkMeta.Server.Orders

local FLUSH_SECONDS = 3

-- Per player: metric -> enemy data Id (0 for an event about no body) -> amount (a BestWave's is its high mark).
type TPending = { [OrdersCore.TMetric]: { [number]: number } }
-- A order still short of its goal, and how much more it needs since the last write (a BestWave's, the mark to reach).
type TWatch = { Order: OrdersCore.TOrder, Left: number }

local OrderProgressService = {}

local pending: { [Player]: TPending } = {}
-- Per player: the orders a count could finish, from the last write. Only a hint to write early: the write itself
-- decides what finished.
local watched: { [Player]: { TWatch } } = {}
local nextFlushAt = 0

-- The orders on both boards of `profile` that are short of their goal and not paid.
local function watchList(player: Player, profile: TProfile.TProfile): { TWatch }
	local now = os.time()
	local list = {}
	local count = 0
	for _, kind in OrdersCore.BOARDS do
		local board = OrdersCore.Current(profile.Orders, kind, player.UserId, now)
		for slot, name in board.Names do
			local order = OrdersCore.ByName[name]
			if not order or board.Claimed[slot] then continue end
			local progress = board.Progress[slot] or 0
			if progress >= order.Goal then continue end
			count += 1
			list[count] =
				{ Order = order, Left = if order.Metric == "BestWave" then order.Goal else order.Goal - progress }
		end
	end

	return list
end

-- Counts `amount` of `metric` for `player`; `enemyId` is the body it was about, for the orders that name one.
function OrderProgressService.Add(player: Player, metric: OrdersCore.TMetric, amount: number, enemyId: number?)
	if amount <= 0 or not player.Parent or unsavedRun.IsOn then return end
	if not SwitchesCore.IsSystemOn(ESystems.Orders) then return end
	local counts = pending[player]
	if not counts then
		counts = {}
		pending[player] = counts
	end
	local byEnemy = counts[metric]
	if not byEnemy then
		byEnemy = {}
		counts[metric] = byEnemy
	end

	local key = enemyId or 0
	local before = byEnemy[key] or 0
	byEnemy[key] = if metric == "BestWave" then math.max(before, amount) else before + amount

	local list = watched[player]
	if not list then
		local profile = DatabaseService.Get(player)
		if not profile then return end
		list = watchList(player, profile)
		watched[player] = list
	end
	-- Hoisted: this runs on every kill, and a call into another module costs a lookup each time.
	local isCounted = OrdersCore.Counts

	for _, watch in list do
		if watch.Left <= 0 or not isCounted(watch.Order, metric, key) then continue end
		if metric ~= "BestWave" then
			watch.Left -= amount
		elseif amount >= watch.Left then
			watch.Left = 0
		end
		-- Finished: written on the next frame instead of at the next flush.
		if watch.Left <= 0 then nextFlushAt = 0 end
	end
end

-- The same for everybody in the match: what the squad does together (a wave, a boss) counts for each of them.
function OrderProgressService.AddForAll(metric: OrdersCore.TMetric, amount: number, enemyId: number?)
	for _, player in Players:GetPlayers() do
		OrderProgressService.Add(player, metric, amount, enemyId)
	end
end

-- After a write: the watch list again from the profile as written, and the player told of every order the write
-- finished (`finished`: board index and order Id pairs, empty unless it was written).
local function announce(player: Player, finished: { { number } })
	local profile = DatabaseService.Get(player)
	if profile then watched[player] = watchList(player, profile) end
	for _, pair in finished do
		ServerNetworkOrders.Completed.Fire(player, pair[1], pair[2])
		AnalyticsEventsService.LogOrder(player, OrdersCore.BOARDS[pair[1]], OrdersCore.ById[pair[2]].Name)
	end
end

-- Pays every order on `board` (of `kind`) that is done and not paid yet, inside the caller's write: its Prizes are
-- gathered into `paying` (one Grant a write) and it is listed in `finished` as a (board index, order Id) pair.
local function takeReady(
	board: TProfile.TOrderBoard,
	kind: OrdersCore.TBoardKind,
	paying: { { PrizesCore.TPrize } },
	finished: { { number } }
)
	for _, order in OrdersCore.TakeReady(board) do
		table.insert(paying, order.Prizes)
		table.insert(finished, { OrdersCore.BoardIndex[kind], order.Id })
	end
end

-- Finishes `player`'s unpaid orders on `boards` (the one in `slot`, or every one) and pays them, their notices shown as if
-- played. Returns them.
function OrderProgressService.Complete(
	player: Player,
	boards: { OrdersCore.TBoardKind },
	slot: number?
): { OrdersCore.TOrder }
	local done = {}
	-- As (board index, order Id) pairs.
	local finished = {}
	local isWritten = DatabaseService.Update(player, function(profile)
		for _, kind in boards do
			for _, order in savedThings.FinishOrders(profile, player.UserId, kind, slot) do
				table.insert(done, order)
				table.insert(finished, { OrdersCore.BoardIndex[kind], order.Id })
			end
		end
		if #done == 0 then return false end
		AnalyticsEventsService.SetSource(profile, EEconomySources.Console)

		return true
	end)
	if not isWritten then return {} end

	announce(player, finished)

	return done
end

-- Writes what `player` has gathered into their boards, dealing a board for the new period first when one has turned,
-- and pays what it finishes in the same write. Kept when the profile is not open, so it goes in with the next flush.
local function flush(player: Player)
	local counts = pending[player]
	if not counts or not SwitchesCore.IsSystemOn(ESystems.Orders) then return end
	local now = os.time()
	-- The orders the write finishes, as (board index, order Id) pairs.
	local finished = {}
	local isWritten = DatabaseService.Update(player, function(profile)
		local hasMoved = false
		local paying = {}
		for _, kind in OrdersCore.BOARDS do
			local board = OrdersCore.Current(profile.Orders, kind, player.UserId, now)
			local isMoved = false
			for metric, byEnemy in counts do
				for enemyId, amount in byEnemy do
					if OrdersCore.Apply(board, metric, enemyId, amount) then isMoved = true end
				end
			end
			if not isMoved then continue end
			profile.Orders[kind] = board
			hasMoved = true
			takeReady(board, kind, paying, finished)
		end
		if #paying > 0 then
			prizes.Grant(profile, PrizesCore.Merge(paying))
			AnalyticsEventsService.SetSource(profile, EEconomySources.Order)
		end

		return hasMoved
	end)

	-- Written, or nothing it counted moves a order (every one it counts for is paid or full): either way it is spent.
	if isWritten or DatabaseService.Get(player) then pending[player] = nil end
	announce(player, finished)
end

OrderProgressService.OnPlayerDisconnected = function(player: Player)
	flush(player)
	pending[player] = nil
	watched[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextFlushAt or next(pending) == nil then return end
	nextFlushAt = now + FLUSH_SECONDS
	for player in pending do
		flush(player)
	end
end)

EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy, killer: Player?)
	local kindId = DataCore.KindOf(enemyData.Id)
	if killer then OrderProgressService.Add(killer, "Kills", 1, kindId) end
	if enemyData.IsBoss then OrderProgressService.AddForAll("Bosses", 1, kindId) end
end)

RoundService.OnRoundCleared:Connect(function(round: number)
	OrderProgressService.AddForAll("Waves", 1)
	OrderProgressService.AddForAll("BestWave", round)
end)

-- A run starts on wave 1, PLAY AGAIN included; a revive picks the run up where it was and starts no wave 1.
RoundService.OnRoundStarted:Connect(function(round: number)
	if round == 1 then OrderProgressService.AddForAll("Runs", 1) end
end)

return Ignis.Register(OrderProgressService)
