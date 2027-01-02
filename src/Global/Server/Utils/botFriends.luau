-- Who a party's next bot is (BotsCore): the friend its host plays with the most, then the next one, or a recruit once none is
-- left; for a host with no friends at all, a recruit or, once they freed them, one of Bravo's four.
-- Who they play with the most is what their save counts, the waves cleared together here (TProfile.PlayedWith); friends
-- it says nothing of come in the order Roblox lists them, which is neither by name nor by id: its own guess at the closest,
-- though it does not say so (measured 2026-12-31, the same on both sides). Nothing else in the engine tells.
-- The friends are read once a player as they begin to pick a party, so the press waits for nothing; before they are in, or
-- if Roblox does not answer, it is a recruit's turn.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)

-- Friends come 50 a page. The first PAGES are plenty to draw three from; more, up to MOST_PAGES, only while one the save
-- counts waves with is still to be found.
local PAGES = 2
local MOST_PAGES = 10

type TFriend = { UserId: number, Name: string }

local botFriends = {}

-- In Roblox's order.
local friendsOf: { [Player]: { TFriend } } = {}
local isFetching: { [Player]: true } = {}
-- How many times each friend was sent away by their host this visit: somebody else is wanted, so they come last.
local sentAway: { [Player]: { [number]: number } } = {}
local random = Random.new()

local function wavesWith(player: Player): { [string]: number }
	local profile = DatabaseService.Get(player)
	return if profile and profile.PlayedWith then profile.PlayedWith else {}
end

-- Reads `player`'s friends unless they are in or on their way. Yields.
function botFriends.FetchAsync(player: Player)
	if friendsOf[player] or isFetching[player] then return end
	isFetching[player] = true
	local found: { TFriend } = {}
	local missing, missingCount = {}, 0
	for key in wavesWith(player) do
		missing[key] = true
		missingCount += 1
	end
	local isRead, problem = pcall(function()
		local pages = Players:GetFriendsAsync(player.UserId)
		for page = 1, MOST_PAGES do
			for _, friend in pages:GetCurrentPage() do
				table.insert(found, { UserId = friend.Id, Name = friend.DisplayName })
				local key = tostring(friend.Id)
				if missing[key] then
					missing[key] = nil
					missingCount -= 1
				end
			end
			if pages.IsFinished or page == MOST_PAGES or page >= PAGES and missingCount == 0 then break end
			pages:AdvanceToNextPageAsync()
		end
	end)
	isFetching[player] = nil
	if not isRead then warn(`[botFriends] {player.Name}'s friends: {problem}`) end
	-- One that failed with nothing read is asked for again the next time they pick a party.
	if player.Parent and (isRead or #found > 0) then friendsOf[player] = found end
end

function botFriends.Fetch(player: Player)
	task.spawn(botFriends.FetchAsync, player)
end

function botFriends.Forget(player: Player)
	friendsOf[player] = nil
	isFetching[player] = nil
	sentAway[player] = nil
end

-- `host` sent `bot` away: the next one is somebody else while there is anybody.
function botFriends.SendAway(host: Player, bot: BotsCore.TBot)
	if bot.UserId == 0 then return end
	local times = sentAway[host] or {}
	times[bot.UserId] = (times[bot.UserId] or 0) + 1
	sentAway[host] = times
end

-- One of ours, by number, as a bot. The four are soldiers with their own gun: a class's hat would hide who they are.
local function ownBot(index: number, class: number): BotsCore.TBot
	local own = BotsCore.OURS[index]
	local gun = own.Gun
	return {
		UserId = 0,
		Recruit = index,
		Name = own.Name,
		Class = if gun then EClassesIds.Human else class,
		Guns = if gun then { gun } else BotsCore.DrawGuns(random),
	}
end

-- The friend `host` plays with the most of those not in `usedIds` nor in this server themselves.
local function closest(host: Player, usedIds: { [number]: true }): TFriend?
	local waves, away = wavesWith(host), sentAway[host] or {}
	local best: TFriend?, bestAway, bestWaves = nil, math.huge, -1
	for _, friend in friendsOf[host] or {} do
		if usedIds[friend.UserId] or Players:GetPlayerByUserId(friend.UserId) then continue end
		local times, cleared = away[friend.UserId] or 0, waves[tostring(friend.UserId)] or 0
		-- As good a one is left where Roblox has it: the first stays.
		if times < bestAway or times == bestAway and cleared > bestWaves then
			best, bestAway, bestWaves = friend, times, cleared
		end
	end
	return best
end

-- The next bot of `host`'s party on `mission`, beside those in `bots` (by place): nobody twice, and nobody who is here
-- themselves. Friends first, the closest first; with none left the recruits, each as likely, and Bravo's four among them
-- only for a host known to have no friends (BotsCore.HasBravo). `isBravoOnly` (the console's) brings one of the four, freed or not.
-- Nil when all are in.
function botFriends.Draw(
	host: Player,
	bots: { [number]: BotsCore.TBot },
	mission: string?,
	isBravoOnly: boolean?
): BotsCore.TBot?
	local usedIds: { [number]: true }, usedOurs: { [number]: true } = {}, {}
	local classes: { number } = {}
	for _, bot in bots do
		usedIds[bot.UserId] = true
		usedOurs[bot.Recruit] = true
		table.insert(classes, bot.Class)
	end
	local class = BotsCore.DrawClass(random, classes)

	local friend = if isBravoOnly then nil else closest(host, usedIds)
	if friend then
		return {
			UserId = friend.UserId,
			Recruit = 0,
			Name = friend.Name,
			Class = class,
			Guns = BotsCore.DrawGuns(random),
		}
	end

	local profile, friends = DatabaseService.Get(host), friendsOf[host]
	-- Not yet read, or no answer, is not none.
	local hasNoFriends = friends ~= nil and #friends == 0
	local hasBravo = isBravoOnly or hasNoFriends and profile ~= nil and BotsCore.HasBravo(profile, mission)
	local free: { number } = {}
	for index, own in BotsCore.OURS do
		if usedOurs[index] or own.Gun and not hasBravo or isBravoOnly and not own.Gun then continue end
		table.insert(free, index)
	end
	return if #free > 0 then ownBot(free[random:NextInteger(1, #free)], class) else nil
end

return botFriends
