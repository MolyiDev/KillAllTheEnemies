-- The black market in the lobby (BlackMarketCore, PlanBlackMarket.md): a weapon bought out of a cocoon with shards,
-- the weapons sold only here for Robux at any time, the restock sold for Robux (six new cocoons for the buyer alone
-- until the half hour ends), who she holds (a body that walks into her mist, or is called in from the weapons screen,
-- is kept behind the mist while its player chooses and set down on the plaza again: PlanBlackMarket.md section 12) and
-- the `market` console command. The
-- stock itself is never sent: every side works it out from the clock, and each player is told only what the clock
-- cannot say (BlackMarket.Sync).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local LoadoutService = require(script.Parent.LoadoutService)
local RangeService = require(script.Parent.RangeService)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local LairCore = require(ReplicatedStorage.Shared.Core.LairCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkBlackMarket = NetworkMeta.Server.BlackMarket
local ClientNetworkBlackMarket = NetworkMeta.Client.BlackMarket
local args = Conch.args

local PERMISSION_DEV = "command.dev"

local BlackMarketService = {}

local Tune = table.freeze({
	-- How often the cave is looked at for a body its client never said it took in, in seconds.
	POLL = 0.1,
	-- A held body found this far from where it was put was taken elsewhere (a party's pod, a console command).
	MOVED = 5,
	-- A player may ask to leave from this long after they are taken: her grab is over before.
	LEAVE_AFTER = 1.5,
	-- The two ways out, in seconds from the Let: when the body is put down on the plaza, as its copy lands, and when it
	-- is free to walk, as the copy gets up (the client's Timing.FLING and SLIDE: (Land - From) / Speed).
	FLING = table.freeze({ Land = 1.45, Free = 1.75 }),
	SLIDE = table.freeze({ Land = 1.85, Free = 2.15 }),
	-- Called in from the weapons screen: the cave is streamed in round the body first, waited for this long at most.
	STREAM_WAIT = 1.5,
})
-- How a body came to her (BlackMarket.Grab).
local WAYS = table.freeze({ Walk = 0, Called = 1 })

type TVisit = {
	Root: BasePart,
	TakenAt: number,
	-- How it came (a key of WAYS), for the analytics.
	Way: string,
	-- Where its body was last put, to tell when something else has moved it.
	PutAt: CFrame,
	HasBought: boolean,
	-- When she let them go, nil while she holds them.
	LetAt: number?,
	IsDown: boolean,
}
-- Who she holds or is sending out.
local visits: { [Player]: TVisit } = {}

local random = Random.new()
-- The half hours this server's stock is ahead of the clock's: the console's `market window`.
local windowOffset = 0
-- What each player was last told, as one string: a profile changes for many reasons that change nothing here.
local sent: { [Player]: string } = {}

-- Whether the whole market is switched off (SwitchesCore): she takes nobody in and sells nothing.
local function isClosed(): boolean
	return not SwitchesCore.IsSystemOn(ESystems.BlackMarket)
end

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
		and not isClosed()
		and SwitchesCore.IsProductOn(BlackMarketCore.RESTOCK_PRODUCT)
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
	AnalyticsEventsService.SetSource(profile, EEconomySources.MarketWeapon, gun.Name)

	return true
end

-- Everybody else hears of `player`'s new `gun`, and their own screens hold it. Bought in her legs, they leave with it.
local function tellBought(player: Player, gunId: number)
	local visit = visits[player]
	if visit then visit.HasBought = true end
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

-- ============================== Who she holds ==============================

local function put(visit: TVisit, at: CFrame)
	visit.PutAt = at
	visit.Root.CFrame = at
end

-- Takes `player` (`way`: WAYS), their body put behind the mist at once: their client has it hidden already (it walked
-- in, or the mist covers their screen) and everybody else's hides it as told.
local function take(player: Player, root: BasePart, way: number)
	DatabaseService.Update(player, function(profile)
		if profile.HasMetQueen then return false end
		profile.HasMetQueen = true
		return true
	end)

	root.AssemblyLinearVelocity = Vector3.zero
	root.Anchored = true
	local visit: TVisit = {
		Root = root,
		TakenAt = os.clock(),
		Way = if way == WAYS.Called then "Called" else "Walk",
		PutAt = root.CFrame,
		HasBought = false,
		LetAt = nil,
		IsDown = false,
	}
	visits[player] = visit
	-- Told before it is moved: a client watching a called body bursts its silk where the body stood.
	ServerNetworkBlackMarket.Grab.FireAll(player, way)
	put(visit, LairCore.PARK)
end

-- `player`'s body if she may take it now: alive, standing free (anchored, it is in a party's pod or another show's),
-- loaded, and not hers already.
local function takeable(player: Player): BasePart?
	if visits[player] or isClosed() or not LairCore.IS_BUILT or not DatabaseService.Get(player) then return nil end
	local entity = getCharacterEntityFromPlayer(player)
	if not entity then return nil end
	local root = World:get(entity, Components.HumanoidRootPart)
	-- The lobby keeps no health of its own: the Humanoid's is it.
	local humanoid = World:get(entity, Components.Humanoid)
	if not root or root.Anchored or not humanoid or humanoid.Health <= 0 then return nil end
	return root
end

-- She will not have them: their client gives back what it began.
local function refuse(player: Player)
	ServerNetworkBlackMarket.Let.Fire(player, player, 0)
end

-- One look at a player she has: down on the plaza and free to walk, each in its time.
local function stepVisit(player: Player, visit: TVisit, now: number)
	local root = visit.Root
	-- Whatever moved it has it now, and holds or frees it itself.
	if (root.Position - visit.PutAt.Position).Magnitude > Tune.MOVED then
		visits[player] = nil
		ServerNetworkBlackMarket.Let.FireAll(player, 0)
		return
	end

	local letAt = visit.LetAt
	if not letAt then return end
	local timing = if visit.HasBought then Tune.SLIDE else Tune.FLING
	if not visit.IsDown and now - letAt >= timing.Land then
		visit.IsDown = true
		put(visit, if visit.HasBought then LairCore.SLID else LairCore.FLUNG)
	end
	if now - letAt < timing.Free then return end
	visits[player] = nil
	AnalyticsEventsService.LogMarketVisit(player, visit.Way, visit.HasBought)
	root.Anchored = false
end

-- Looks at the cave: who she is letting go, and a body in it that its client never said had walked in (it teleported
-- or respawned there, or its word was lost).
local function watchCave()
	local now = os.clock()
	for _, player in Players:GetPlayers() do
		local visit = visits[player]
		if visit then
			stepVisit(player, visit, now)
			continue
		end
		local root = takeable(player)
		if root and LairCore.IsInside(root.Position) then take(player, root, WAYS.Walk) end
	end
end

local function registerMarket()
	Conch.register("market", {
		permissions = { PERMISSION_DEV },
		description = "Test the black market: print the stock, roll yourself a restock, sell another half hour's stock, or drop your restock.",
		-- One signature, never overloads of different lengths: Conch 0.3.1 indexes an overload's missing argument when
		-- given more words than it has ("attempt to index nil with 'kind'"), so `market restock` threw.
		arguments = function()
			return args.optional(
				CommandTypes.marketAction(
					"action",
					"show (default), restock (yours, free), window (another half hour's, for everybody) or clear."
				)
			),
				args.optional(
					CommandTypes.halfHours("offset", "For window: half hours ahead of the clock (0: back to now).")
				)
		end,
		callback = function(action: string?, offset: number?)
			local player = commandContext.Player()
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
					commandContext.Log(
						"error",
						"Nothing to roll: your profile is not loaded, or you own the whole pool."
					)
					return
				end
			end

			local profile = DatabaseService.Get(player)
			if not profile then return end
			send(player, profile)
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
			commandContext.Log(
				"normal",
				`Market window {window} ({whose}, {left} s left): {table.concat(names, ", ")}.`
			)
		end,
	})
end

BlackMarketService.OnStart = function()
	registerMarket()

	if LairCore.IS_BUILT then
		task.spawn(function()
			while true do
				task.wait(Tune.POLL)
				watchCave()
			end
		end)
	end

	-- The half hour turns for everybody at once: a restock that ran out is no longer theirs, and each is told so.
	task.spawn(function()
		while true do
			task.wait(BlackMarketCore.SecondsLeft(Workspace:GetServerTimeNow()) + 1)
			sendAll()
		end
	end)

	-- Granted once the dialog has closed, so she spins the new six in front of the buyer and never under it. The write
	-- tells them of it (OnProfileChanged).
	PurchasesService.Register(BlackMarketCore.RESTOCK_PRODUCT, function(_player: Player, profile: TProfile.TProfile)
		-- Nothing left to roll (every weapon owned or switched off since the dialog opened): paid back as Gems, as a weapon
		-- already owned is. A receipt is never declined, or it would come back for days.
		if not restock(profile) then
			profile.Gems += ShopCore.RobuxToGems(BlackMarketCore.RESTOCK_PRICE)
			AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "Restock")
		end
		return true
	end, true)

	-- A weapon sold only here, bought for Robux, in stock or not. One the buyer got some other way while the dialog was
	-- up is paid back as Gems: a receipt is never declined for it, or it would come back for days.
	for name, robux in BlackMarketCore.ROBUX do
		local gun = LoadoutCore.ByName[name]
		PurchasesService.Register(robux.Product, function(player: Player, profile: TProfile.TProfile)
			if LoadoutCore.LevelOf(profile.Loadout.Owned, gun) then
				profile.Gems += ShopCore.RobuxToGems(robux.Price)
				AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, gun.Name)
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
	visits[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

BlackMarketService.OnCharacterRemoving = function(_character, characterEntity)
	local player = getPlayerFromCharacterEntity(characterEntity)
	if not player then return end
	if not visits[player] then return end
	visits[player] = nil
	ServerNetworkBlackMarket.Let.FireAll(player, 0)
end :: TCharacterEvents.OnCharacterRemoving

-- The market closed: whoever she holds is let go as they asked to leave, and no restock is offered. A weapon switched
-- off changes what a restock of theirs still holds.
SwitchesCore.Observe(function()
	sendAll()
	if not isClosed() then return end
	for player, visit in visits do
		if visit.LetAt then continue end
		visit.LetAt = os.clock()
		ServerNetworkBlackMarket.Let.FireAll(player, if visit.HasBought then 2 else 1)
	end
end)

-- A restock bought, a weapon got some other way (the pool it rolls from) or the policy's answer changes what is told.
DatabaseService.OnProfileChanged:Connect(send)

-- Needs no character and no place: the screen is a menu the weapons screen's slab can stand in for. Every Buy is
-- answered with a Bought, a refused one too, after the syncs of the same write.
ClientNetworkBlackMarket.Buy.On(function(player: Player, gunId: number)
	local gun = DataCore.Weapons.ById[gunId]
	local hasBought = gun ~= nil
		and gun.Enabled
		and not isClosed()
		and SwitchesCore.IsOn("Weapons", gun.Name)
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

-- Its body walked into her mist: its client has it on her thread already. Believed for a body the server's copy of which
-- (behind where its client has it) is in the door or past it.
ClientNetworkBlackMarket.Enter.On(function(player: Player)
	local root = takeable(player)
	if not root or not LairCore.IsAtDoor(root.Position) then
		if not visits[player] then refuse(player) end
		return
	end
	take(player, root, WAYS.Walk)
end)

-- A weapon's slab on the weapons screen calls them in from wherever they stand: the mist covers their screen meanwhile.
ClientNetworkBlackMarket.Visit.On(function(player: Player)
	local root = takeable(player)
	if not root then
		if not visits[player] then refuse(player) end
		return
	end
	-- The lobby streams: the cave is sent round where the body goes before it is put there.
	pcall(player.RequestStreamAroundAsync, player, LairCore.PARK.Position, Tune.STREAM_WAIT)
	if takeable(player) ~= root then
		if not visits[player] then refuse(player) end
		return
	end
	take(player, root, WAYS.Called)
end)

-- Only for somebody she has, once her grab is over; they leave with something when they bought anything there.
ClientNetworkBlackMarket.Leave.On(function(player: Player)
	local visit = visits[player]
	local now = os.clock()
	if not visit or visit.LetAt or now - visit.TakenAt < Tune.LEAVE_AFTER then return end
	visit.LetAt = now
	ServerNetworkBlackMarket.Let.FireAll(player, if visit.HasBought then 2 else 1)
end)

return Ignis.Register(BlackMarketService)
