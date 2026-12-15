-- The black market in the lobby (BlackMarketCore, PlanBlackMarket.md): a weapon bought out of a cocoon with shards,
-- the weapons sold only here for Robux at any time, the restock sold for Robux (six new cocoons for the buyer alone
-- until the half hour ends) and the `market` console command. A body walks into the cave: nothing here moves one. The
-- stock itself is never sent: every side works it out from the clock, and each player is told only what the clock
-- cannot say (BlackMarket.Sync).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local LoadoutService = require(script.Parent.LoadoutService)
local RangeService = require(script.Parent.RangeService)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkBlackMarket = NetworkMeta.Server.BlackMarket
local ClientNetworkBlackMarket = NetworkMeta.Client.BlackMarket
local args = Conch.args

local PERMISSION_DEV = "command.dev"

local BlackMarketService = {}

local random = Random.new()
-- The half hours this server's stock is ahead of the clock's: the console's `market window`.
local windowOffset = 0
-- What each player was last told, as one string: a profile changes for many reasons that change nothing here.
local sent: { [Player]: string } = {}

-- The half hour this server sells now.
function BlackMarketService.Window(): number
	return BlackMarketCore.WindowAt(Workspace:GetServerTimeNow()) + windowOffset
end

-- A player's own restock while it lasts: its half hour and its weapons' Ids, or 0 and none.
local function ownStock(profile: TProfile.TProfile, window: number): (number, { number })
	local own = profile.BlackMarket
	if not own or own.Window ~= window then return 0, {} end
	local ids = table.create(#own.Stock)
	for _, gun in BlackMarketCore.StockOf(profile, window) do
		ids[#ids + 1] = gun.Id
	end

	return own.Window, ids
end

local function send(player: Player, profile: TProfile.TProfile)
	local ownWindow, ids = ownStock(profile, BlackMarketService.Window())
	local isOffered = BlackMarketCore.RESTOCK_PRODUCT ~= 0
		and not ShopService.IsRandomRestricted(player)
		and BlackMarketCore.CanRestock(profile.Loadout.Owned)
	local told = `{windowOffset}|{ownWindow}|{table.concat(ids, ",")}|{isOffered}`
	if sent[player] == told then return end
	sent[player] = told

	ServerNetworkBlackMarket.Sync.Fire(player, windowOffset, ownWindow, ids, isOffered)
end

local function sendAll()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end
end

-- Whether `gun` hangs in a cocoon of `profile`'s now, or did until a moment ago (a press as the half hour turns).
local function isInStock(profile: TProfile.TProfile, gun: TData.TGun): boolean
	local window = BlackMarketService.Window()
	if table.find(BlackMarketCore.StockOf(profile, window), gun) then return true end
	local sinceTurn = BlackMarketCore.WINDOW_SECONDS - BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow())
	if sinceTurn > BlackMarketCore.BUY_GRACE_SECONDS then return false end
	return table.find(BlackMarketCore.StockOf(profile, window - 1), gun) ~= nil
end

-- Puts `gun` in its tier of `profile`, held from now on.
local function own(profile: TProfile.TProfile, gun: TData.TGun)
	profile.Loadout.Owned[gun.Name] = 1
	profile.Loadout.Equipped[tostring(gun.Tier)] = gun.Name
end

-- Takes `gun`'s shards out of `profile` and puts the gun in its tier. False when it cannot be bought now.
local function buy(profile: TProfile.TProfile, gun: TData.TGun): boolean
	local costs = BlackMarketCore.PriceOf(gun)
	local mutation = profile.Mutation
	if not costs or not mutation then return false end
	if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then return false end
	if not isInStock(profile, gun) then return false end
	if not BlackMarketCore.CanPay(mutation.Energy, gun) then return false end

	local held: { [string]: number? } = mutation.Energy
	for _, cost in costs do
		local left = mutation.Energy[cost.Shard.Name] - cost.Amount
		held[cost.Shard.Name] = if left > 0 then left else nil
	end
	own(profile, gun)

	return true
end

-- Everybody else hears of `player`'s new `gun`, and their own screens hold it.
local function tellBought(player: Player, gunId: number)
	RangeService.LoadoutChanged(player)
	ServerNetworkBlackMarket.Sold.FireAll(player, gunId)
	LoadoutService.Sync(player)
	ServerNetworkBlackMarket.Bought.Fire(player, gunId)
end

-- Rolls `profile` a restock of its own for this half hour. False when it owns the whole pool: nothing to roll.
local function restock(profile: TProfile.TProfile): boolean
	if not BlackMarketCore.CanRestock(profile.Loadout.Owned) then return false end
	profile.BlackMarket = {
		Window = BlackMarketService.Window(),
		Stock = BlackMarketCore.RestockNames(random:NextInteger(1, 2 ^ 31 - 1), profile.Loadout.Owned),
	}

	return true
end

local function registerMarket()
	Conch.register("market", {
		permissions = { PERMISSION_DEV },
		description = "Test the black market: print the stock, roll yourself a restock, sell another half hour's stock, or drop your restock.",
		arguments = function()
			return args.overload({
				{ description = "Print the half hour and its six", arguments = {} },
				{ description = "Roll yourself a restock, free", arguments = { args.literal("restock") } },
				{
					description = "Sell the stock of another half hour, for everybody in this server",
					arguments = {
						args.literal("window"),
						args.number("offset", "Half hours ahead of the clock (0: back to now)."),
					},
				},
				{ description = "Drop your restock", arguments = { args.literal("clear") } },
			})
		end,
		callback = function(action: string?, offset: number?)
			local player = (Conch.get_command_context() :: any).executor.player :: Player?
			if not player then return end
			if action == "window" then
				windowOffset = math.clamp(math.round(offset or 0), -30000, 30000)
				sendAll()
			elseif action == "restock" or action == "clear" then
				local isDone = DatabaseService.Update(player, function(profile)
					if action == "restock" then return restock(profile) end
					profile.BlackMarket = nil
					return true
				end)
				if not isDone then
					Conch.log("error", "Nothing to roll: your profile is not loaded, or you own the whole pool.")
					return
				end
			end

			local profile = DatabaseService.Get(player)
			if not profile then return end
			local window = BlackMarketService.Window()
			local names = {}
			for _, gun in BlackMarketCore.StockOf(profile, window) do
				local owned = if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then " (owned)" else ""
				table.insert(names, `{gun.Name} [{gun.Rarity}]{owned}`)
			end
			local whose = if profile.BlackMarket and profile.BlackMarket.Window == window
				then "your restock"
				else "everybody's"
			local left = BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()) // 1
			Conch.log("normal", `Market window {window} ({whose}, {left} s left): {table.concat(names, ", ")}.`)
		end,
	})
end

BlackMarketService.OnStart = function()
	registerMarket()

	-- The half hour turns for everybody at once: a restock that ran out is no longer theirs, and each is told so.
	task.spawn(function()
		while true do
			task.wait(BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()) + 1)
			sendAll()
		end
	end)

	PurchasesService.Register(BlackMarketCore.RESTOCK_PRODUCT, function(_player: Player, profile: TProfile.TProfile)
		return restock(profile)
	end)

	-- A weapon sold only here, bought for Robux, in stock or not. One the buyer got some other way while the dialog was
	-- up is paid back as Gems: a receipt is never declined for it, or it would come back for days.
	for name, robux in BlackMarketCore.ROBUX do
		local gun = LoadoutCore.ByName[name]
		PurchasesService.Register(robux.Product, function(player: Player, profile: TProfile.TProfile)
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then
				profile.Gems += ShopCore.RobuxToGems(robux.Price)
				return true
			end
			own(profile, gun)
			return true, function()
				tellBought(player, gun.Id)
			end
		end, true)
	end
end

BlackMarketService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

BlackMarketService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A restock bought, a weapon got some other way (the pool it rolls from) or the policy's answer changes what is told.
DatabaseService.OnProfileChanged:Connect(send)

-- Needs no character and no place: the screen is a menu the weapons screen's slab can stand in for. Every Buy is
-- answered with a Bought, a refused one too, after the syncs of the same write.
ClientNetworkBlackMarket.Buy.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	local hasBought = gun ~= nil
		and gun.Enabled
		and DatabaseService.Update(player, function(profile)
			return buy(profile, gun)
		end)

	if hasBought then
		tellBought(player, gunId)
		return
	end
	LoadoutService.Sync(player)
	ServerNetworkBlackMarket.Bought.Fire(player, 0)
end)

return Ignis.Register(BlackMarketService)
