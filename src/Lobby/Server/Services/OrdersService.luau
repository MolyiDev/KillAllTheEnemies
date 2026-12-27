-- The order boards (OrdersCore) in the lobby: each player's daily and weekly board told to their screen
-- (Orders.State), and their look at one (Orders.Seen), which gets them the prizes that wait on it (waitingPrizes) and
-- is recorded, so the next look replays only what happens after. Progress is counted in the Game place
-- (OrderProgressService).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local waitingPrizes = require(ServerScriptService.GlobalServer.Utils.waitingPrizes)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkOrders = NetworkMeta.Server.Orders
local ClientNetworkOrders = NetworkMeta.Client.Orders

-- A second past the reset, so a clock a hair behind the server's still reads the new period.
local ROLLOVER_MARGIN = 1
-- Orders of earlier boards the screen is told of on one: past these their prizes come without being shown.
local MOST_EARLIER = 40

local OrdersService = {}

-- `board` as its screen is told it. A finished order counts as seen once its prizes were got, whatever Seen says (one
-- paid before there was a wait included), so what the screen plays is what this look gets them. Orders of earlier
-- boards whose prizes still wait come after the board's own.
local function wire(profile: TProfile.TProfile, board: TProfile.TOrderBoard, kind: OrdersCore.TBoardKind, now: number)
	local waitingHere = {}
	local earlier = {}
	for _, waiting in waitingPrizes.On(profile, kind) do
		local order = OrdersCore.ByName[waiting.Name]
		if not order then continue end
		local times = waiting.Times or 1
		if waiting.Period == board.Period then
			waitingHere[waiting.Name] = true
			times -= 1
		end
		for _ = 1, math.min(times, MOST_EARLIER - #earlier) do
			table.insert(earlier, order)
		end
	end

	local ids = table.create(#board.Names)
	local progress = table.clone(board.Progress)
	local claimed = table.clone(board.Claimed)
	local seen = if board.Seen then table.clone(board.Seen) else nil
	for index, name in board.Names do
		local order = OrdersCore.ByName[name]
		ids[index] = if order then order.Id else 0
		if not order or not claimed[index] then continue end
		if waitingHere[name] then
			if seen then seen[index] = math.min(seen[index] or 0, order.Goal - 1) end
			continue
		end
		local known = seen or table.create(#board.Names, 0)
		known[index] = order.Goal
		seen = known
	end
	for _, order in earlier do
		table.insert(ids, order.Id)
		table.insert(progress, order.Goal)
		table.insert(claimed, true)
		if seen then table.insert(seen, 0) end
	end

	return {
		Ids = ids,
		Progress = progress,
		Claimed = claimed,
		Seen = seen,
		SecondsLeft = OrdersCore.SecondsLeft(kind, now),
	}
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local daily = OrdersCore.Current(profile.Orders, "Daily", player.UserId, now)
	local weekly = OrdersCore.Current(profile.Orders, "Weekly", player.UserId, now)
	ServerNetworkOrders.State.Fire(player, wire(profile, daily, "Daily", now), wire(profile, weekly, "Weekly", now))
end

-- Tells `player` how their boards stand, with nothing of them changed.
local function sendAgain(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end

-- At every daily reset (a weekly one is always one too) a new board comes up, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		sendAgain(player)
	end

	task.delay(OrdersCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Finishes every order on `player`'s current boards that reached its goal and was not: boards saved while an order
-- waited to be claimed. Returns whether it wrote (the write sends the State).
local function finishReady(player: Player): boolean
	if not SwitchesCore.IsSystemOn(ESystems.Orders) then return false end
	local now = os.time()

	return DatabaseService.Update(player, function(profile)
		local hasFinished = false
		for _, kind in OrdersCore.BOARDS do
			local saved = profile.Orders[kind]
			if not saved or saved.Period ~= OrdersCore.Period(kind, now) then continue end
			if #waitingPrizes.KeepReady(profile, kind, saved) > 0 then hasFinished = true end
		end

		return hasFinished
	end)
end

OrdersService.OnStart = function()
	task.delay(OrdersCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

OrdersService.OnDataLoaded = function(player: Player)
	if not finishReady(player) then sendAgain(player) end
end :: TPlayerEvents.OnDataLoaded

-- What the screen is told is the boards and what waits: a write that left both alone (the same tables: DatabaseService)
-- tells it nothing.
DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	if old and profile.Orders == old.Orders and profile.Waiting == old.Waiting then return end
	send(player, profile)
end)

-- The client says only which board it looks at: what that gets them is what the save says waits on it, once, and Seen
-- only ever becomes the board's own progress. That client takes it all as got from the moment it looks, so a look that
-- wrote nothing (the save took no write, orders are switched off) is told how it stands.
ClientNetworkOrders.Seen.On(function(player: Player, board: number)
	local kind = OrdersCore.BOARDS[board]
	if not kind then return end
	if not SwitchesCore.IsSystemOn(ESystems.Orders) then
		sendAgain(player)
		return
	end
	local isPaid = waitingPrizes.Redeem(player, kind)
	local now = os.time()
	local isSeen = DatabaseService.Update(player, function(profile)
		local current = OrdersCore.Current(profile.Orders, kind, player.UserId, now)
		local seen = current.Seen
		if seen then
			local isSame = true
			for slot, progress in current.Progress do
				if seen[slot] ~= progress then
					isSame = false
					break
				end
			end
			if isSame then return false end
		end
		current.Seen = table.clone(current.Progress)
		profile.Orders[kind] = current

		return true
	end)
	if not isPaid and not isSeen then sendAgain(player) end
end)

return Ignis.Register(OrdersService)
