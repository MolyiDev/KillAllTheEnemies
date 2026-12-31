-- The daily rewards (DailyRewardsCore): where each player's streak stands, told to his screen (DailyRewards.State), and
-- claiming today's reward. A gun day gives its gun, or its Gems when the gun is owned already.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local LoadoutService = require(script.Parent.LoadoutService)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkDailyRewards = NetworkMeta.Server.DailyRewards
local ClientNetworkDailyRewards = NetworkMeta.Client.DailyRewards

-- A second past midnight, so a clock a hair behind the server's still reads the new day.
local ROLLOVER_MARGIN = 1

local DailyRewardsService = {}

local function send(player: Player, profile: TProfile.TProfile)
	local now = os.time()
	local today = DailyRewardsCore.Today(now)
	local day, isClaimable = DailyRewardsCore.Current(profile.Daily, today)

	local owned = {}
	local count = 0
	for prizeDay in DailyRewardsCore.REWARDS do
		if not DailyRewardsCore.HasTop(profile, prizeDay) then continue end
		count += 1
		owned[count] = prizeDay
	end

	local slippedFrom = DailyRewardsCore.SlippedFrom(profile.Daily, today) or 0
	ServerNetworkDailyRewards.State.Fire(
		player,
		day,
		isClaimable,
		DailyRewardsCore.SecondsLeft(now),
		owned,
		slippedFrom
	)
end

-- At every UTC midnight each player's next day comes up, so everybody is told.
local function rollOver()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	end

	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

DailyRewardsService.OnStart = function()
	task.delay(DailyRewardsCore.SecondsLeft(os.time()) + ROLLOVER_MARGIN, rollOver)
end

-- Gives the top prizes of days claimed before those days had one: the streak and what was paid then stay as they are.
local function giveOwed(profile: TProfile.TProfile): boolean
	local owed = DailyRewardsCore.Owed(profile)
	if #owed == 0 then return false end
	prizes.Grant(profile, owed)
	AnalyticsEventsService.SetSource(profile, EEconomySources.DailyReward)
	return true
end

DailyRewardsService.OnDataLoaded = function(player: Player)
	if DatabaseService.Update(player, giveOwed) then LoadoutService.Sync(player) end
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

-- A gun bought or a claim made changes what the screen shows.
DatabaseService.OnProfileChanged:Connect(send)

-- The claim needs no character: the streak is the player's own, claimed from the menu whatever his body is doing.
-- The day is worked out again inside the write, on the profile as it is then.
ClientNetworkDailyRewards.Claim.On(function(player: Player)
	local today = DailyRewardsCore.Today(os.time())
	local claimedDay, gems, topId = 0, 0, 0
	local isGun = false
	local isOn = SwitchesCore.IsSystemOn(ESystems.DailyRewards)
	local hasClaimed = isOn
		and DatabaseService.Update(player, function(profile)
			local day, isClaimable = DailyRewardsCore.Current(profile.Daily, today)
			if not isClaimable then return false end
			local top = DailyRewardsCore.TopOf(day)
			if top and not DailyRewardsCore.HasTop(profile, day) then
				topId = top.Id
				isGun = top.Kind == "Gun"
			end
			local paid = prizes.Grant(profile, DailyRewardsCore.REWARDS[day])
			AnalyticsEventsService.SetSource(profile, EEconomySources.DailyReward)
			gems = paid.Gems
			profile.Daily = { Day = day, LastDay = today }
			claimedDay = day
			return true
		end)

	-- The write sent the new State (OnProfileChanged); a refused one sends the State as it stands, so the screen
	-- waiting on an answer is put right.
	if not hasClaimed then
		local profile = DatabaseService.Get(player)
		if profile then send(player, profile) end
	elseif isGun then
		LoadoutService.Sync(player)
	end
	ServerNetworkDailyRewards.Claimed.Fire(player, claimedDay, gems, topId)
end)

return Ignis.Register(DailyRewardsService)
