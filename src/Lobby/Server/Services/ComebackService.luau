-- The gift for coming back after days away (ComebackCore): notes each player's day in the lobby, owes them the gift
-- when they were away long enough, tells their screen what it pays (Comeback.State) and pays it once (Take).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local ComebackCore = require(ReplicatedStorage.Shared.Core.ComebackCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkComeback = NetworkMeta.Server.Comeback
local ClientNetworkComeback = NetworkMeta.Client.Comeback

-- A second past midnight, so a clock a hair behind the server's still reads the new day.
local ROLLOVER_MARGIN = 1
-- The AFK world is the lobby's code: a day spent there counts as here, but its gift is shown and taken in the lobby.
local isAfkWorld = AfkCore.IsAfkWorld()

local ComebackService = {}

-- The players told their gift is owed, so it is taken back from their screen once it is not.
local isTold: { [Player]: boolean } = {}

local function amountsOf(paid: { PrizesCore.TPrize }): (number, number, number)
	return PrizesCore.AmountOf(paid, "Gems"), PrizesCore.AmountOf(paid, "Spins"), PrizesCore.AmountOf(paid, "Brews")
end

local function send(player: Player, profile: TProfile.TProfile)
	if isAfkWorld then return end
	local isOwed = ComebackCore.IsOwed(profile) and SwitchesCore.IsSystemOn(ESystems.Comeback)
	if not isOwed then
		if isTold[player] then ServerNetworkComeback.State.Fire(player, 0, 0, 0, 0, 0, 0) end
		isTold[player] = nil
		return
	end

	isTold[player] = true
	local gems, spins, brews = amountsOf(ComebackCore.PrizesOf(ShopService.IsRandomRestricted(player)))
	local today = DailyRewardsCore.Today(os.time())
	local slippedFrom = DailyRewardsCore.SlippedFrom(profile.Daily, today)
	local day = if slippedFrom then (DailyRewardsCore.Current(profile.Daily, today)) else 0
	local gun = ComebackCore.NextGun(profile, gems)
	ServerNetworkComeback.State.Fire(player, gems, spins, brews, slippedFrom or 0, day, if gun then gun.Id else 0)
end

-- Notes that `player` is here today, in one write with what it owes them.
local function see(player: Player)
	local today = DailyRewardsCore.Today(os.time())
	local days, isOwed = 0, false
	local hasChanged = DatabaseService.Update(player, function(profile)
		local lastSeen = if profile.Comeback then profile.Comeback.LastSeen else today
		if not ComebackCore.See(profile, today) then return false end
		days, isOwed = today - lastSeen, ComebackCore.IsOwed(profile)
		return true
	end)
	if hasChanged and days >= ComebackCore.AWAY_DAYS then
		AnalyticsEventsService.LogComeback(player, "Back", days, isOwed)
	end
end

-- `player` was seen today: their gift, if one is owed, goes to their screen once Roblox has said whether they may be
-- given random items. Yields.
local function tell(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile or not ComebackCore.IsOwed(profile) then return end
	ShopService.AwaitPolicy(player)
	local current = DatabaseService.Get(player)
	if current then send(player, current) end
end

-- As though `player` had just joined: the console's `comeback`, once it has changed their days.
function ComebackService.Return(player: Player)
	see(player)
	task.spawn(tell, player)
end

-- At every UTC midnight whoever is here is seen on the new day.
local function rollOver()
	for _, player in Players:GetPlayers() do
		see(player)
	end

	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

ComebackService.OnStart = function()
	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

ComebackService.OnDataLoaded = function(player: Player)
	ComebackService.Return(player)
end :: TPlayerEvents.OnDataLoaded

ComebackService.OnPlayerDisconnected = function(player: Player)
	isTold[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- What it shows changes with their Gems, weapons and streak. `old` is nil when what Roblox says of them changed.
DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	if not isTold[player] then return end
	if
		old
		and old.Comeback == profile.Comeback
		and old.Daily == profile.Daily
		and old.Gems == profile.Gems
		and old.Loadout == profile.Loadout
	then
		return
	end
	send(player, profile)
end)

SwitchesCore.Observe(function()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end
end)

-- Needs no character: the gift is the player's own, taken from a menu whatever their body is doing. Whether it is owed
-- is asked again inside the write, and a refused one is answered too, so the screen waiting on it always settles.
ClientNetworkComeback.Take.On(function(player: Player)
	local today = DailyRewardsCore.Today(os.time())
	local isRestricted = ShopService.IsRandomRestricted(player)
	local gems, spins, brews = 0, 0, 0
	local isOn = SwitchesCore.IsSystemOn(ESystems.Comeback) and not isAfkWorld
	local hasTaken = isOn
		and DatabaseService.Update(player, function(profile)
			if not ComebackCore.Take(profile, today) then return false end
			local paid = prizes.Grant(profile, ComebackCore.GIFT, { IsRandomRestricted = isRestricted })
			AnalyticsEventsService.SetSource(profile, EEconomySources.Comeback)
			gems, spins, brews = amountsOf(paid.Prizes)
			return true
		end)

	if hasTaken then AnalyticsEventsService.LogComeback(player, "Taken", 1, true) end
	ServerNetworkComeback.Taken.Fire(player, gems, spins, brews)
end)

return Ignis.Register(ComebackService)
