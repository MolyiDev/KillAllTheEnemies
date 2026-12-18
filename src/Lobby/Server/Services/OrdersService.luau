-- The order boards (OrdersCore) in the lobby: each player's daily and weekly board told to their screen
-- (Orders.State), and what the screen has shown recorded as seen (Orders.Seen), so its next look replays only what
-- happens after. Progress is counted and paid in the Game place (OrderProgressService); a board saved before orders
-- paid there is paid here as the profile loads.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkOrders = NetworkMeta.Server.Orders
local ClientNetworkOrders = NetworkMeta.Client.Orders

-- A second past the reset, so a clock a hair behind the server's still reads the new period.
local ROLLOVER_MARGIN = 1

local OrdersService = {}

local function wire(board: TProfile.TOrderBoard, kind: OrdersCore.TBoardKind, now: number)
	local ids = table.create(#board.Names)
	for index, name in board.Names do
		local order = OrdersCore.ByName[name]
		ids[index] = if order then order.Id else 0
	end

	return {
		Ids = ids,
		Progress = board.Progress,
		Claimed = board.Claimed,
		Seen = board.Seen,
		SecondsLeft = OrdersCore.SecondsLeft(kind, now),
	}
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local daily = OrdersCore.Current(profile.Orders, "Daily", player.UserId, now)
	local weekly = OrdersCore.Current(profile.Orders, "Weekly", player.UserId, now)
	ServerNetworkOrders.State.Fire(player, wire(daily, "Daily", now), wire(weekly, "Weekly", now))
end

-- At every daily reset (a weekly one is always one too) a new board comes up, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end

	task.delay(OrdersCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Pays every order on `player`'s current boards that reached its goal and was never paid: boards saved while a
-- order waited to be claimed. Returns whether it wrote (the write sends the State).
local function payWaiting(player: Player): boolean
	if not SwitchesCore.IsSystemOn(ESystems.Orders) then return false end
	local now = os.time()

	return DatabaseService.Update(player, function(profile)
		local paying = {}
		for _, kind in OrdersCore.BOARDS do
			local saved = profile.Orders[kind]
			if not saved or saved.Period ~= OrdersCore.Period(kind, now) then continue end
			for _, order in OrdersCore.TakeReady(saved) do
				table.insert(paying, order.Prizes)
			end
		end
		if #paying == 0 then return false end
		prizes.Grant(profile, PrizesCore.Merge(paying))
		AnalyticsEventsService.SetSource(profile, EEconomySources.Order)

		return true
	end)
end

OrdersService.OnStart = function()
	task.delay(OrdersCore.SecondsLeft("Daily", os.time()) + ROLLOVER_MARGIN, rollOver)
end

OrdersService.OnDataLoaded = function(player: Player)
	if payWaiting(player) then return end
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- Gems spent anywhere, or a board seen, changes what the screen is told.
DatabaseService.OnProfileChanged:Connect(send)

-- A cosmetic record, so it checks only that the board exists: whatever the client says, Seen only ever becomes the
-- board's own progress, which pays and unlocks nothing.
ClientNetworkOrders.Seen.On(function(player: Player, board: number)
	local kind = OrdersCore.BOARDS[board]
	if not kind then return end
	local now = os.time()
	DatabaseService.Update(player, function(profile)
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
end)

return Ignis.Register(OrdersService)
