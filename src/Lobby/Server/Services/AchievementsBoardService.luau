-- The ACHIEVEMENTS tab's side of the server: where each player stands told to their screen (Achievements.State), once
-- their profile loads and whenever any of it moves, and what the tab has shown recorded as seen (Achievements.Seen), so
-- its next look replays only what happened since. What is finished is AchievementsService's to decide, in either place.
-- And how rare each one is (Achievements.Shares): how many players have its badge, read about once an hour.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local BadgesService = require(ServerScriptService.GlobalServer.Services.BadgesService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkAchievements = NetworkMeta.Server.Achievements
local ClientNetworkAchievements = NetworkMeta.Client.Achievements

-- Between two readings of how many have each badge. A server does not live much longer.
local SHARES_SECONDS = 3600
-- On the wire for one whose share is not known.
local UNKNOWN = 65535
-- Kept in AchievementsSeen for one shown finished: past any target, so one whose target grows later (a page of the
-- index) is not shown finished, and its prizes held back from the counter, a second time.
local SEEN_FINISHED = 1e9

type TSnapshot = { Done: { number }, DoneAt: { number }, Progress: { number }, Seen: { number } }

local AchievementsBoardService = {}

-- What each player's client last heard, so a change that moves none of it sends nothing.
local sent: { [Player]: TSnapshot } = {}
local shares: { number }? = nil

-- Each one's count in LIST's order: a finished one's is its target, whatever became of what was counted since.
local function progressOf(profile: TProfile.TProfile): { number }
	local clean = AchievementsCore.Clean(profile)
	local progress = table.create(AchievementsCore.COUNT)
	for index, entry in AchievementsCore.LIST do
		progress[index] = if profile.Achievements[entry.Name]
			then AchievementsCore.TargetOf(entry)
			else AchievementsCore.ProgressOf(clean, entry)
	end

	return progress
end

local function snapshot(profile: TProfile.TProfile): TSnapshot
	local seenByName = profile.AchievementsSeen
	local done, doneAt = {}, {}
	local seen = table.create(AchievementsCore.COUNT)
	for index, entry in AchievementsCore.LIST do
		local finishedAt = profile.Achievements[entry.Name]
		if finishedAt then
			table.insert(done, entry.Id)
			table.insert(doneAt, finishedAt)
		end
		local count = if seenByName then seenByName[entry.Name] or 0 else 0
		seen[index] = math.min(count, AchievementsCore.TargetOf(entry))
	end

	return { Done = done, DoneAt = doneAt, Progress = progressOf(profile), Seen = seen }
end

local function isSame(a: { number }, b: { number }): boolean
	if #a ~= #b then return false end
	for index, value in a do
		if b[index] ~= value then return false end
	end

	return true
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = snapshot(profile)
	local last = sent[player]
	if last and isSame(last.Done, now.Done) and isSame(last.Progress, now.Progress) and isSame(last.Seen, now.Seen) then
		return
	end

	sent[player] = now
	ServerNetworkAchievements.State.Fire(player, now.Done, now.DoneAt, now.Progress, now.Seen)
end

local function readShares()
	local byName = BadgesService.ReadSharesAsync()
	if byName then
		local list = table.create(AchievementsCore.COUNT, UNKNOWN)
		for index, entry in AchievementsCore.LIST do
			list[index] = byName[entry.Name] or UNKNOWN
		end
		shares = list
		ServerNetworkAchievements.Shares.FireAll(list)
	end

	task.delay(SHARES_SECONDS, readShares)
end

AchievementsBoardService.OnStart = function()
	task.spawn(readShares)
end

AchievementsBoardService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
	if shares then ServerNetworkAchievements.Shares.Fire(player, shares) end
end :: TPlayerEvents.OnDataLoaded

AchievementsBoardService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	-- Not loaded yet (OnDataLoaded sends the first).
	if sent[player] then send(player, profile) end
end)

-- A cosmetic record, so it checks nothing past the profile: whatever the client says, what is written is where the
-- player stands, and only as far as this client has been told (one finished this moment is still to be shown).
ClientNetworkAchievements.Seen.On(function(player: Player)
	local told = sent[player]
	if not told then return end
	DatabaseService.Update(player, function(profile)
		local seen = profile.AchievementsSeen or {}
		local isMoved = false
		for index, entry in AchievementsCore.LIST do
			local count = told.Progress[index]
			-- Finished counts as seen only once this client knew of it.
			if table.find(told.Done, entry.Id) then
				count = SEEN_FINISHED
			elseif count >= AchievementsCore.TargetOf(entry) then
				count = AchievementsCore.TargetOf(entry) - 1
			end
			if (seen[entry.Name] or 0) == count then continue end
			seen[entry.Name] = count
			isMoved = true
		end
		if not isMoved then return false end
		profile.AchievementsSeen = seen

		return true
	end)
end)

return Ignis.Register(AchievementsBoardService)
