-- The free rewards (FreeRewardsCore), in the lobby: each step and the prize for all of them claimed once, paid and
-- recorded in the same write. The community is checked here; the like pays in a later visit than the one it was asked
-- for in, and the favorite and the notifications are the client's word, which Roblox gives a game no way to check.
local GroupService = game:GetService("GroupService")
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

local FreeRewardsService = {}

-- A claim in flight, by player: the group check yields, and two presses must not both pass the check before either is
-- written down.
local isClaiming: { [Player]: boolean } = {}
-- The players who asked for the like in this visit: its claim waits for their next.
local isLikeFresh: { [Player]: boolean } = {}

local function sendState(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	ServerNetworkFreeRewards.State.Fire(player, FreeRewardsCore.Mask(profile.FreeRewards, isLikeFresh[player] == true))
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

	-- The like: its first press is written down (and pays nothing), its claim waits for a later visit.
	if index == FreeRewardsCore.LIKE then
		local claimed = profile.FreeRewards
		if not (claimed and claimed[FreeRewardsCore.LIKE_ASKED_KEY]) then
			local isAsked = DatabaseService.Update(player, function(draft)
				local draftClaimed = draft.FreeRewards or {}
				draftClaimed[FreeRewardsCore.LIKE_ASKED_KEY] = true
				draft.FreeRewards = draftClaimed
				return true
			end)
			if not isAsked then return Status.Failed end
			isLikeFresh[player] = true
			return Status.Asked
		end
		if isLikeFresh[player] then return Status.Rejoin end
	end

	if key == "Group" then
		local isMember, isAnswered = isInGroup(player)
		if not isAnswered then return Status.Failed end
		if not isMember then return Status.NotInGroup end
	end

	-- The group check yielded: the document may have closed, and the write checks everything again.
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
	isLikeFresh[player] = nil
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
