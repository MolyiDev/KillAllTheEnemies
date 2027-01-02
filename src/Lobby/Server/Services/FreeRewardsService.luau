-- The free rewards (FreeRewardsCore), in the lobby: each step and the prize for all of them claimed once, paid and
-- recorded in the same write. The community and the notifications are checked here; the like, and notifications not
-- seen on, pay in a later visit than the one they were asked for in. The favorite is the client's word, which Roblox
-- gives a server no way to check.
local GroupService = game:GetService("GroupService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local LoadoutService = require(script.Parent.LoadoutService)
local RangeService = require(script.Parent.RangeService)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local FreeRewardsCore = require(ReplicatedStorage.Shared.Core.FreeRewardsCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkFreeRewards = NetworkMeta.Server.FreeRewards
local ClientNetworkFreeRewards = NetworkMeta.Client.FreeRewards
local Status = FreeRewardsCore.Status

-- Roblox's own answer to whether a player has this experience's notifications on. Its key is an experience secret of
-- this name, with `user.user-notification:read` and nothing else.
local OPT_IN_URL = "https://apis.roblox.com/cloud/v2/notification-opt-in?user=%s&universe=%s"
local OPT_IN_SECRET = "NOTIFY_READ_KEY"
-- Turned on a moment ago it may not read as on yet: asked this many times, this far apart, on the first press.
local OPT_IN_TRIES = 3
local OPT_IN_WAIT = 1
-- Requests one player can cause in a visit: the limit (1,000 a minute) is shared by every server.
local OPT_IN_BUDGET = 10

local FreeRewardsService = {}

-- A claim in flight, by player: the checks yield, and two presses must not both pass the check before either is
-- written down.
local isClaiming: { [Player]: boolean } = {}
-- The steps each player asked for in this visit (FreeRewardsCore.ASKED_KEYS): their claims wait for the next.
local freshAsks: { [Player]: { [number]: boolean } } = {}
-- The opt-in requests each player has caused in this visit.
local optInsRead: { [Player]: number } = {}
local hasWarnedOptIn = false

local function sendState(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	ServerNetworkFreeRewards.State.Fire(player, FreeRewardsCore.Mask(profile.FreeRewards, freshAsks[player]))
end

-- Whether the player is in the game's group, and whether Roblox answered. Player:IsInGroupAsync keeps its first answer
-- on the server for the whole visit, so a player who joined from the prompt a moment ago would read as outside it:
-- the list of their groups is asked for fresh.
local function isInGroup(player: Player): (boolean, boolean)
	local isAnswered, groups = pcall(GroupService.GetGroupsAsync, GroupService, player.UserId)
	if not isAnswered or type(groups) ~= "table" then return false, false end
	for _, group in groups do
		if group.Id == FreeRewardsCore.GROUP_ID then return true, true end
	end
	return false, true
end

-- One question to Roblox: whether the player has the notifications on, nil when it gives no answer (no key, HTTP
-- requests off, an outage).
local function readOptIn(player: Player): boolean?
	local isAnswered, result = pcall(function(): boolean
		local response = HttpService:RequestAsync({
			Url = string.format(
				OPT_IN_URL,
				HttpService:UrlEncode(`users/{player.UserId}`),
				HttpService:UrlEncode(`universes/{game.GameId}`)
			),
			Method = "GET",
			Headers = { ["x-api-key"] = HttpService:GetSecret(OPT_IN_SECRET) },
		})
		if not response.Success then error(`HTTP {response.StatusCode}`, 0) end
		return HttpService:JSONDecode(response.Body).isOptedIn == true
	end)
	if isAnswered then return result end
	if not hasWarnedOptIn then
		hasWarnedOptIn = true
		warn("[FreeRewardsService] notifications not checked, claims wait for a later visit:", result)
	end
	return nil
end

-- Whether Roblox says the notifications are on. No answer counts as off (the claim then waits for a later visit, so
-- nobody is shut out of the prize by it) and is not asked for again: only an "off" can be a moment behind.
local function isOptedIn(player: Player, tries: number): boolean
	for try = 1, tries do
		if try > 1 then task.wait(OPT_IN_WAIT) end
		if not player.Parent then return false end
		local count = optInsRead[player] or 0
		if count >= OPT_IN_BUDGET then return false end
		optInsRead[player] = count + 1
		local isOn = readOptIn(player)
		if isOn ~= false then return isOn == true end
	end
	return false
end

-- Writes down that step `index` was asked for in this visit (it pays nothing): its claim opens in a later one.
local function ask(player: Player, index: number, askedKey: string): number
	local isAsked = DatabaseService.Update(player, function(draft)
		local claimed = draft.FreeRewards or {}
		claimed[askedKey] = true
		draft.FreeRewards = claimed
		return true
	end)
	if not isAsked then return Status.Failed end
	local fresh = freshAsks[player] or {}
	fresh[index] = true
	freshAsks[player] = fresh
	return Status.Asked
end

-- Whether every step is done in `claimed`.
local function isEveryStepDone(claimed: { [string]: boolean }): boolean
	for _, step in FreeRewardsCore.STEPS do
		if not claimed[step.Key] then return false end
	end
	return true
end

-- Pays claim `index` into `profile`, or says why not. Run inside the write, on the profile as it is then.
local function pay(profile: TProfile.TProfile, index: number, key: string): number
	local claimed = profile.FreeRewards or {}
	if claimed[key] then return Status.Already end
	if index == FreeRewardsCore.GRAND and not isEveryStepDone(claimed) then return Status.NotReady end

	claimed[key] = true
	profile.FreeRewards = claimed
	prizes.Grant(profile, FreeRewardsCore.PrizesOf(index))
	AnalyticsEventsService.SetSource(profile, EEconomySources.FreeReward, key)
	return Status.Paid
end

local function claim(player: Player, index: number): number
	local key = FreeRewardsCore.KeyOf(index)
	if not key or not SwitchesCore.IsSystemOn(ESystems.FreeRewards) then return Status.Failed end
	local profile = DatabaseService.Get(player)
	if not profile then return Status.Failed end
	if profile.FreeRewards and profile.FreeRewards[key] then return Status.Already end

	-- Asked for in an earlier visit it is paid as it is. Before that, the notifications pay at once when Roblox says they
	-- are on (asked again on every press, so turning them on later in the visit counts); the like never can.
	local askedKey = FreeRewardsCore.ASKED_KEYS[index]
	local mask = FreeRewardsCore.Mask(profile.FreeRewards, freshAsks[player])
	if askedKey and not FreeRewardsCore.Has(mask, FreeRewardsCore.READY_BITS[index]) then
		local isAsked = FreeRewardsCore.Has(mask, FreeRewardsCore.ASKED_BITS[index])
		local isDone = index == FreeRewardsCore.NOTIFY and isOptedIn(player, if isAsked then 1 else OPT_IN_TRIES)
		if not isDone then
			-- They left while Roblox was asked: nothing to write, and no entry kept for them.
			if not player.Parent then return Status.Failed end
			return if isAsked then Status.Rejoin else ask(player, index, askedKey)
		end
	end

	if key == "Group" then
		local isMember, isAnswered = isInGroup(player)
		if not isAnswered then return Status.Failed end
		if not isMember then return Status.NotInGroup end
	end

	-- The checks yielded: the document may have closed, and the write checks everything again.
	local status = Status.Failed
	DatabaseService.Update(player, function(draft)
		status = pay(draft, index, key)
		return status == Status.Paid
	end)
	return status
end

FreeRewardsService.OnDataLoaded = function(player: Player)
	sendState(player)
end :: TPlayerEvents.OnDataLoaded

FreeRewardsService.OnPlayerDisconnected = function(player: Player)
	isClaiming[player] = nil
	freshAsks[player] = nil
	optInsRead[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- Needs no character: the rewards are the player's own, claimed from a menu whatever his body is doing. Every claim is
-- answered, a refused one too, so the screen waiting on it always settles; a press while one is in flight is dropped
-- (the screen sends one at a time).
ClientNetworkFreeRewards.Claim.On(function(player: Player, index: number)
	if not FreeRewardsCore.KeyOf(index) then return end
	if isClaiming[player] then return end

	isClaiming[player] = true
	local isRun, status = pcall(claim, player, index)
	isClaiming[player] = nil
	if not isRun then
		warn("[FreeRewardsService] claim failed:", status)
		status = Status.Failed
	end
	if not player.Parent then return end

	if status == Status.Paid and index == FreeRewardsCore.GRAND then
		LoadoutService.Sync(player)
		RangeService.LoadoutChanged(player)
	end
	sendState(player)
	ServerNetworkFreeRewards.Claimed.Fire(
		player,
		index,
		status,
		if status == Status.Paid then FreeRewardsCore.GemsOf(index) else 0
	)
end)

return Ignis.Register(FreeRewardsService)
