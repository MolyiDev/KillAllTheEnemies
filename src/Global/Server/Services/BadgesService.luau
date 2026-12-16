-- The achievements' Roblox badges (EBadges): given the moment one is finished (AchievementsService, which never
-- finishes one with console commands in the run), and, as a player comes into the lobby, every one their profile says
-- they earned and Roblox does not: a badge made after the achievement was, or one that failed to be given. An
-- achievement with no badge yet (0) is passed over in silence, and one the console gave never has one.
--
-- Roblox's limits, a minute a server: 50 + 35 a player badges given, 10 + 5 a player lists asked for. A list holds up
-- to 100 badges, so a player coming in costs one. Every wait has a share of chance in it, so a server's worth of players
-- arriving together, or every server an hour after an update, never ask at once. Creator Hub's Monitoring > Badge
-- Service shows what is refused (AlreadyAwarded and TooManyRequests are ours to keep near none).
local BadgeService = game:GetService("BadgeService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EBadges = require(ReplicatedStorage.Types.Enums.EBadges)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local Tune = table.freeze({
	-- The most badges one list may ask about.
	BATCH = 100,
	-- Between two badges given to a player who comes in owed many.
	GAP_SECONDS = 1,
	-- A badge Roblox would not give is asked for again after each of these, then left for their next time in the lobby.
	RETRY_SECONDS = table.freeze({ 5, 30, 120 }),
	-- A player coming in is asked about after up to this long.
	JOIN_SPREAD = 8,
	-- Each wait is up to this much longer, as a share of it.
	CHANCE = 0.4,
	-- Between two badges asked how many have them, and the fewest that must have the one most have for shares of it to
	-- say anything.
	INFO_GAP_SECONDS = 2,
	SHARES_FROM = 100,
})

-- The badges belong to the live universe: anywhere else Roblox refuses them.
local IS_LIVE = not RunService:IsStudio() and not EPlaceIds.IsTest

local random = Random.new()

local BadgesService = {}

-- Per player: the badge ids given, or being given, on this server.
local settled: { [Player]: { [number]: true } } = {}

local function badgeOf(name: string): number?
	local id = (EBadges :: { [string]: number })[name]
	return if id and id > 0 then id else nil
end

local function waitAbout(seconds: number)
	task.wait(seconds * (1 + Tune.CHANCE * random:NextNumber()))
end

-- Asks for `badgeId` until Roblox gives it or the tries run out. Yields.
local function giveAsync(player: Player, badgeId: number)
	local mine = settled[player]
	if not mine or mine[badgeId] then return end
	mine[badgeId] = true

	for try = 0, #Tune.RETRY_SECONDS do
		if try > 0 then waitAbout(Tune.RETRY_SECONDS[try]) end
		if not player.Parent then return end
		local isAsked, isGiven = pcall(BadgeService.AwardBadgeAsync, BadgeService, player.UserId, badgeId)
		if isAsked and isGiven then return end
		-- Refused for having it already is as good as given.
		local isRead, hasIt = pcall(BadgeService.UserHasBadgeAsync, BadgeService, player.UserId, badgeId)
		if isRead and hasIt then return end
	end
	mine[badgeId] = nil
end

-- Gives achievement `name`'s badge to `player`, who has just finished it.
function BadgesService.Award(player: Player, name: string)
	local badgeId = badgeOf(name)
	if not IS_LIVE or not badgeId then return end
	if not settled[player] then settled[player] = {} end
	task.spawn(giveAsync, player, badgeId)
end

-- Which of `badgeIds` `userId` has, nil when Roblox would not say. Yields.
local function ownedAsync(userId: number, badgeIds: { number }): { [number]: true }?
	local owned = {}
	for first = 1, #badgeIds, Tune.BATCH do
		local batch = table.move(badgeIds, first, math.min(first + Tune.BATCH - 1, #badgeIds), 1, {})
		local isRead, list = pcall(BadgeService.GetUserBadgesAsync, BadgeService, userId, batch)
		if not isRead then return nil end
		for _, badge in list do
			owned[badge.BadgeId] = true
		end
	end

	return owned
end

-- How many players have each achievement's badge, by Name, in thousandths of how many have the one most have (a badge
-- nobody has had to work for, so near enough everybody who has played a run). Nil while none has been given to
-- SHARES_FROM. Roblox's own Rarity is no use here: it is the share of one day's visitors who were given the badge that
-- day, so it falls to nothing as the players who come back have it. Yields for a minute.
function BadgesService.ReadSharesAsync(): { [string]: number }?
	if not IS_LIVE then return nil end
	local counts = {}
	local most = 0
	for name, badgeId in EBadges :: { [string]: number } do
		if badgeId <= 0 then continue end
		local isRead, info = pcall(BadgeService.GetBadgeInfoAsync, BadgeService, badgeId)
		if isRead then
			counts[name] = info.AwardCount
			most = math.max(most, info.AwardCount)
		end
		waitAbout(Tune.INFO_GAP_SECONDS)
	end
	if most < Tune.SHARES_FROM then return nil end

	local shares = {}
	for name, count in counts do
		shares[name] = math.ceil(count / most * 1000)
	end

	return shares
end

-- The lobby alone makes up for what is missing: a match gives each as it is finished, and asking on every teleport
-- into one would be asking twice a run.
BadgesService.OnDataLoaded = function(player: Player)
	if not IS_LIVE or game.PlaceId ~= EPlaceIds.Lobby then return end
	local profile = DatabaseService.Get(player)
	if not profile then return end
	if not settled[player] then settled[player] = {} end
	local earned = {}
	for name, finishedAt in profile.Achievements do
		local badgeId = badgeOf(name)
		if badgeId and finishedAt > 0 then table.insert(earned, badgeId) end
	end
	if #earned == 0 then return end

	task.wait(Tune.JOIN_SPREAD * random:NextNumber())
	local owned = ownedAsync(player.UserId, earned)
	if not owned then
		waitAbout(Tune.RETRY_SECONDS[2])
		owned = ownedAsync(player.UserId, earned)
	end
	if not owned then return end
	for _, badgeId in earned do
		-- Roblox counts every award of one already held as a mistake of ours.
		if owned[badgeId] then
			if settled[player] then settled[player][badgeId] = true end
			continue
		end
		if not player.Parent then return end
		giveAsync(player, badgeId)
		waitAbout(Tune.GAP_SECONDS)
	end
end :: TPlayerEvents.OnDataLoaded

BadgesService.OnPlayerDisconnected = function(player: Player)
	settled[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(BadgesService)
