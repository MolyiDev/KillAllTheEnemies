-- The daily spins (SpinsCore): how many each player has left, told to their screen (Spins.State), spinning up to
-- MAX_COUNT at once, and the extra spins sold for Robux. Each prize is drawn here and paid in the same write that uses
-- its spin.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local PurchasesService = require(ServerScriptService.GlobalServer.Services.PurchasesService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local SpinsCore = require(ReplicatedStorage.Shared.Core.SpinsCore)
local grantPrizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkSpins = NetworkMeta.Server.Spins
local ClientNetworkSpins = NetworkMeta.Client.Spins

-- A second past midnight, so a clock a hair behind the server's still reads the new day.
local ROLLOVER_MARGIN = 1

local SpinsService = {}

local random = Random.new()

-- The free spins a day this player gets: the passes add theirs where random prizes may be sold.
local function perDay(player: Player, profile: TProfile.TProfile): number
	return SpinsCore.FREE_PER_DAY + ShopCore.ExtraFreeSpins(profile, ShopService.IsRandomRestricted(player))
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local spins = profile.Spins
	local daily = perDay(player, profile)
	ServerNetworkSpins.State.Fire(
		player,
		SpinsCore.FreeLeft(spins, DailyRewardsCore.Today(now), daily),
		if spins then spins.Bought else 0,
		DailyRewardsCore.SecondsLeft(now),
		daily
	)
end

-- At every UTC midnight the free spins come back, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end

	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Uses up a free spin if one is left today, else a bought one. False when there is neither.
local function useSpin(profile: TProfile.TProfile, today: number, free: number): boolean
	local spins = profile.Spins or { Day = today, Used = 0, Bought = 0 }
	if spins.Day ~= today then
		spins.Day = today
		spins.Used = 0
	end

	if spins.Used < free then
		spins.Used += 1
	elseif spins.Bought > 0 then
		spins.Bought -= 1
	else
		return false
	end

	profile.Spins = spins
	return true
end

local function pay(profile: TProfile.TProfile, prize: SpinsCore.TPrize)
	grantPrizes.Grant(profile, { { Kind = prize.Kind, Amount = prize.Amount } })
	AnalyticsEventsService.SetSource(profile, EEconomySources.Spin)
end

SpinsService.OnStart = function()
	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)

	for count, productId in SpinsCore.PRODUCTS do
		PurchasesService.Register(productId, function(player: Player, profile: TProfile.TProfile)
			-- As Gems where paid random items are restricted, where none is offered.
			local isRestricted = ShopService.IsRandomRestricted(player)
			grantPrizes.Grant(profile, { { Kind = "Spins", Amount = count } }, { IsRandomRestricted = isRestricted })
			AnalyticsEventsService.SetSource(profile, EEconomySources.Robux, "Spins")
			return true
		end)
	end
end

SpinsService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- A spin used, a purchase or a prize paid changes what the screen shows.
DatabaseService.OnProfileChanged:Connect(send)

-- Needs no character: the spins are the player's own, spun from a menu whatever their body is doing. Every Spin is
-- answered with a Landed, a refused one too, so the reels waiting on it always stop. It spins one at a time and stops at
-- the first spin there is not. It is fired in the same frame as the profile it changed, so the client hears both
-- together and the HUD's hold puts its numbers back before drawing.
ClientNetworkSpins.Spin.On(function(player: Player, count: number)
	local today = DailyRewardsCore.Today(os.time())
	local prizes: { number } = {}
	-- Switched off (SwitchesCore): no spin is used, and none bought is lost.
	local isOn = SwitchesCore.IsSystemOn(ESystems.DailySpins)
	DatabaseService.Update(player, function(profile)
		if not isOn then return false end
		local luck = ShopCore.Luck(profile, ShopService.IsRandomRestricted(player))
		local free = perDay(player, profile)
		for _ = 1, math.clamp(count, 0, SpinsCore.MAX_COUNT) do
			if not useSpin(profile, today, free) then break end
			local index = SpinsCore.Draw(random, luck)
			pay(profile, SpinsCore.PRIZES[index])
			table.insert(prizes, index)
		end
		return #prizes > 0
	end)

	ServerNetworkSpins.Landed.Fire(player, prizes)
end)

return Ignis.Register(SpinsService)
