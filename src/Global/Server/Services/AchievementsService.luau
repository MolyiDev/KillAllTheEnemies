-- Decides which achievements (AchievementsCore) a player has finished, in the lobby and in a match alike: after every
-- change to their profile their counts are read again, and one whose goal is met is written down and paid in one write
-- (prizes.Grant: there is no claim), the player told (Achievements.Completed) and its badge given (BadgesService).
-- Nothing here counts anything: the goals read what the profile keeps, and what only a run knows is FeatsService's.
--
-- A console command never finishes one by what it moved: while a player is marked, or in a match anybody has used one
-- in the run (runCheats), nothing of theirs is judged, and what their counts gain meanwhile is kept aside
-- (TProfile.Cheated) and taken off for good. Only `gift achievement` (`Give`, the admin panel's) finishes one outright.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local BadgesService = require(ServerScriptService.GlobalServer.Services.BadgesService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkAchievements = NetworkMeta.Server.Achievements

-- A profile changes many times a second in a fight: the players whose did are judged together, this far apart. Never
-- inside the change itself: a command is marked only once its callback, and its writes, are done.
local JUDGE_SECONDS = 0.5
-- `Finish`'s mark in TProfile.Achievements: the console gave it, so it has no badge and the real thing still counts.
local GIVEN = 0

local IS_MATCH = game.PlaceId == EPlaceIds.Game

local AchievementsService = {}

local changed: { [Player]: true } = {}
local nextJudgeAt = 0
-- Per player: their counts as last judged, and whether a command had marked them then.
local lastCounts: { [Player]: { [string]: number } } = {}
local wasMarked: { [Player]: true } = {}

-- Writes `finished` down at `stamp`, pays them in the same write and tells the player. `isEarned`: played for, not
-- given by a command. Returns whether it did.
local function finish(
	player: Player,
	finished: { AchievementsCore.TAchievement },
	stamp: number,
	isEarned: boolean
): boolean
	local isWritten = DatabaseService.Update(player, function(profile)
		local paying = table.create(#finished)
		for index, entry in finished do
			profile.Achievements[entry.Name] = stamp
			paying[index] = entry.Prizes
		end
		prizes.Grant(profile, PrizesCore.Merge(paying))
		local source = if isEarned then EEconomySources.Achievement else EEconomySources.Console
		AnalyticsEventsService.SetSource(profile, source)

		return true
	end)
	if not isWritten then return false end
	for _, entry in finished do
		ServerNetworkAchievements.Completed.Fire(player, entry.Id)
		if isEarned then AnalyticsEventsService.LogAchievement(player, entry.Name) end
	end

	return true
end

-- Keeps what `player`'s counts gained or lost since `before` apart from what they earned: a command was behind it.
local function setAside(player: Player, before: { [string]: number }, after: { [string]: number })
	DatabaseService.Update(player, function(profile)
		local cheated = profile.Cheated or {}
		if not AchievementsCore.SetAside(cheated, before, after) then return false end
		profile.Cheated = if next(cheated) then cheated else nil

		return true
	end)
end

local function judge(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local isMarked = runCheats.IsMarked(player) or (IS_MATCH and runCheats.IsRunTouched())
	-- The change that marked them, and the last one of a run that has just been let go, are the command's too.
	local isTainted = isMarked or wasMarked[player] == true
	wasMarked[player] = if isMarked then true else nil
	local counts = AchievementsCore.CountsOf(profile)
	local before = lastCounts[player]
	lastCounts[player] = counts
	if isTainted then
		if before then setAside(player, before, counts) end
		return
	end
	if not SwitchesCore.IsSystemOn(ESystems.Missions) then return end

	local ready = AchievementsCore.ReadyOf(profile)
	if #ready == 0 or not finish(player, ready, os.time(), true) then return end
	for _, entry in ready do
		BadgesService.Award(player, entry.Name)
	end
end

-- The console's way to see one finish: `entry`, or every one not finished yet for nil, written down as given and paid.
-- Returns how many.
function AchievementsService.Finish(player: Player, entry: AchievementsCore.TAchievement?): number
	local profile = DatabaseService.Get(player)
	if not profile then return 0 end
	local finishing = {}
	for _, each in AchievementsCore.LIST do
		if (entry == nil or each == entry) and not profile.Achievements[each.Name] then
			table.insert(finishing, each)
		end
	end
	if #finishing == 0 or not finish(player, finishing, GIVEN, false) then return 0 end

	return #finishing
end

-- The admin panel's gift: `entries` finished for good, as if earned, with their Roblox badges. One the console gave
-- (`Finish`) is stamped and badged but not paid again. Returns how many.
function AchievementsService.Give(player: Player, entries: { AchievementsCore.TAchievement }): number
	local profile = DatabaseService.Get(player)
	if not profile then return 0 end
	local paying, stamping = {}, {}
	for _, entry in entries do
		local finishedAt = profile.Achievements[entry.Name]
		if finishedAt == nil then
			table.insert(paying, entry)
		elseif finishedAt == GIVEN then
			table.insert(stamping, entry)
		end
	end
	if #paying == 0 and #stamping == 0 then return 0 end

	local stamp = os.time()
	if #paying > 0 and not finish(player, paying, stamp, false) then return 0 end
	if #stamping > 0 then
		DatabaseService.Update(player, function(draft)
			for _, entry in stamping do
				draft.Achievements[entry.Name] = stamp
			end
			return true
		end)
	end
	for _, list in { paying, stamping } do
		for _, entry in list do
			BadgesService.Award(player, entry.Name)
		end
	end

	return #paying + #stamping
end

-- The admin panel's taking: `entries` off the save, to be finished again. What they paid is kept, and so is a Roblox
-- badge: Roblox lets no game take one back. One whose goal is met stays, or it would be finished and paid again at
-- once. Returns how many were taken and how many stayed for that.
function AchievementsService.Take(player: Player, entries: { AchievementsCore.TAchievement }): (number, number)
	local profile = DatabaseService.Get(player)
	if not profile then return 0, 0 end
	local clean = AchievementsCore.Clean(profile)
	local taking, kept = {}, 0
	for _, entry in entries do
		if profile.Achievements[entry.Name] == nil then continue end
		if AchievementsCore.ProgressOf(clean, entry) >= AchievementsCore.TargetOf(entry) then
			kept += 1
			continue
		end
		table.insert(taking, entry)
	end
	if #taking == 0 then return 0, kept end

	local isWritten = DatabaseService.Update(player, function(draft)
		local seen = draft.AchievementsSeen
		for _, entry in taking do
			draft.Achievements[entry.Name] = nil
			-- Finished again, it plays its moment again.
			if seen then seen[entry.Name] = nil end
		end
		return true
	end)

	return if isWritten then #taking else 0, kept
end

AchievementsService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	lastCounts[player] = AchievementsCore.CountsOf(profile)
	-- One added since their last visit is met already: judged with the first changes.
	changed[player] = true
end :: TPlayerEvents.OnDataLoaded

AchievementsService.OnPlayerDisconnected = function(player: Player)
	changed[player] = nil
	lastCounts[player] = nil
	wasMarked[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, _: TProfile.TProfile)
	-- Not loaded yet, or leaving: OnDataLoaded asks for the first, and the next place judges what this one could not.
	if lastCounts[player] then changed[player] = true end
end)

RunService.Heartbeat:Connect(function()
	local now = os.clock()
	if now < nextJudgeAt or next(changed) == nil then return end
	nextJudgeAt = now + JUDGE_SECONDS
	for _, player in Players:GetPlayers() do
		if not changed[player] then continue end
		changed[player] = nil
		judge(player)
	end
end)

return Ignis.Register(AchievementsService)
