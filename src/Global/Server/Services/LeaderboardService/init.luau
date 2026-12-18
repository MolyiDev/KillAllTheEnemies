-- The leaderboards (LeaderboardsCore): what each player posts to them and, in a place that stands the boards, reading
-- them out to its players.
--
-- Posting: the Game place hands over a run's kills and the wave it reached as they come (AddKills, ReachWave); they
-- gather in memory and are written every FLUSH_SECONDS, as the player leaves and as the server closes. Every board
-- keeps each player's most (the kills boards the most own kills in one run: a Game server plays one run), so a post
-- read twice or a server lost between writes never counts a kill twice or lowers a best. The lobby posts the all-time
-- figures from the profile as it loads (the best run's kills and the best wave of its records), so a player is on
-- those boards from their first visit, whatever they did before the boards existed.
--
-- Reading: one board every READ_SECONDS in turn (GetSortedAsync is the tightest budget there is: 5 a minute and 2 a
-- player for a server), sent to everybody only when it changed, each player told where they stand on it. Each all-time
-- board's #1 stands as a statue on its plinth, and a player #1 on both stands a third time in the room's middle.
--
-- Crowns: a player in this lobby who is #1 on any board of a stat is given that stat's crown and aura
-- (TCosmetic.Leaderboard) to wear, and the grand ones while they are #1 on a board of each, told by
-- Leaderboards.Crowned (the crown's); they keep them while they are and for LeaderboardsCore.CROWN_HOLD_SECONDS after
-- the last time a lobby saw them there. Once its boards are read and say otherwise, a prize whose hold has run out is
-- taken back.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local runCheats = require(script.Parent.Parent.Utils.runCheats)
local userKey = require(script.Parent.Parent.Utils.userKey)
local Names = require(script.Names)
local Statues = require(script.Statues)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLeaderboards = NetworkMeta.Server.Leaderboards

local Tune = table.freeze({
	FLUSH_SECONDS = 60,
	READ_SECONDS = 15,
	MAX_VALUE = LeaderboardsCore.SPAN - 1,
	-- A crown's hold is written on only once this much of it has run, so a #1 in the lobby is not a profile write at
	-- every read.
	CROWN_SLACK_SECONDS = 15 * 60,
})

-- Floor: that of the period it was read in (LeaderboardsCore.Floor), taken off every value.
type TBoard = {
	Store: string,
	Floor: number,
	UserIds: { number },
	Names: { string },
	Values: { number },
}

-- What a player has to post (this server's run's own kills, and the wave reached since the last write), what they
-- stand at on the all-time boards, and what of that is posted already.
type TPost = {
	RunKills: number,
	Wave: number,
	BestKills: number,
	BestWave: number,
	PostedRunKills: number,
	PostedBestKills: number,
	PostedBestWave: number,
	IsFlushing: boolean,
}

local LeaderboardService = {}

local posts: { [Player]: TPost } = {}
local boards: { [number]: TBoard } = {}
-- Per player and board, the rank and value last sent, packed as rank * 2^32 + value.
local sentOwn: { [Player]: { [number]: number } } = {}
local stores: { [string]: OrderedDataStore } = {}
-- Each board's #1 of all time standing as a statue (by stat, and "Both" for one #1 on both; 0 for nobody), and the
-- stand asked last, so a slow build overtaken by a newer #1 is let go.
local champions: { [string]: number } = {}
-- Each all-time board's #1 as last read, whether or not it stands yet.
local firsts: { [string]: number } = {}
local standings: { [string]: number } = {}
-- Stores already warned about: Studio without API access fails every call.
local warned: { [string]: true } = {}
-- Each stat's prizes: its crown and its aura (TCosmetic.Leaderboard).
local prizes: { [LeaderboardsCore.TCrown]: { TData.TCosmetic } } = {}
for _, cosmetic in DataCore.Cosmetics.All do
	local board = cosmetic.Leaderboard
	if not board then continue end
	prizes[board] = prizes[board] or {}
	table.insert(prizes[board], cosmetic)
end

-- Whether the boards are read and posted to at all (SwitchesCore). Off, what a player gathers is kept and posted once
-- they are back on.
local function isOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.Leaderboards)
end

-- The run's own kills of `player`, as they land. None once they have used a console command (runCheats).
function LeaderboardService.AddKills(player: Player, count: number)
	local post = posts[player]
	if not post or count <= 0 or runCheats.IsMarked(player) then return end
	post.RunKills += count
end

-- `player` has reached `wave` in a run they played from its start.
function LeaderboardService.ReachWave(player: Player, wave: number)
	local post = posts[player]
	if not post or runCheats.IsMarked(player) then return end
	post.Wave = math.max(post.Wave, wave)
	post.BestWave = math.max(post.BestWave, wave)
end

local function storeOf(name: string): OrderedDataStore
	local store = stores[name]
	if store then return store end
	store = DataStoreService:GetOrderedDataStore(name)
	stores[name] = store
	return store
end

local function report(name: string, err: any)
	if warned[name] then return end
	warned[name] = true
	warn(`[LeaderboardService] {name}: {err}`)
end

local function clampValue(value: number): number
	return math.clamp(math.floor(value), 0, Tune.MAX_VALUE)
end

-- Keeps the most of what is stored and `value` posted past `floor` (LeaderboardsCore.Floor). False when the write
-- failed.
local function keepMost(name: string, key: string, value: number, floor: number): boolean
	if value <= 0 then return true end
	local stored = floor + value
	local userIds = userKey.IdsOf(key)
	local ok, err = pcall(function()
		storeOf(name):UpdateAsync(key, function(old: number?): (number?, { number }?)
			if old and old >= stored then return nil end
			return stored, userIds
		end)
	end)
	if not ok then report(name, err) end
	return ok
end

-- Takes `player` off every board, past periods' entries too (their data is being reset), and posts nothing more of
-- theirs from this server. Yields. False when a board kept them.
function LeaderboardService.Forget(player: Player): boolean
	posts[player] = nil
	local key = userKey.Of(player.UserId)
	local isGone = true
	for _, stat in LeaderboardsCore.STATS do
		for _, period in LeaderboardsCore.PERIODS do
			local name = LeaderboardsCore.StoreName(stat, period)
			local isOk, err = pcall(function()
				storeOf(name):RemoveAsync(key)
			end)
			if isOk then continue end
			report(name, err)
			isGone = false
		end
	end

	return isGone
end

-- Writes what `player` has gathered. Yields; a write that fails keeps its figure for the next flush.
local function flush(player: Player, post: TPost)
	if post.IsFlushing or player.UserId <= 0 or not isOn() then return end
	post.IsFlushing = true

	local key = userKey.Of(player.UserId)
	local now = os.time()
	local wave = post.Wave
	post.Wave = 0

	local runKills = clampValue(post.RunKills)
	if runKills > post.PostedRunKills then
		local isWritten = true
		for _, period in LeaderboardsCore.PERIODS do
			local name = LeaderboardsCore.StoreName("Kills", period)
			isWritten = keepMost(name, key, runKills, LeaderboardsCore.Floor(period, now)) and isWritten
		end
		if isWritten then post.PostedRunKills = runKills end
	end
	local bestKills = clampValue(post.BestKills)
	if
		bestKills > post.PostedBestKills
		and keepMost(LeaderboardsCore.StoreName("Kills", "AllTime"), key, bestKills, 0)
	then
		post.PostedBestKills = bestKills
	end

	if wave > 0 then
		local isWritten = true
		for _, period in LeaderboardsCore.PERIODS do
			local name = LeaderboardsCore.StoreName("Wave", period)
			isWritten = keepMost(name, key, wave, LeaderboardsCore.Floor(period, now)) and isWritten
		end
		if not isWritten then post.Wave = math.max(post.Wave, wave) end
	end
	local bestWave = clampValue(post.BestWave)
	if bestWave > post.PostedBestWave and keepMost(LeaderboardsCore.StoreName("Wave", "AllTime"), key, bestWave, 0) then
		post.PostedBestWave = bestWave
	end

	post.IsFlushing = false
end

-- The most own kills in one run and the best wave reached, on any map.
local function standingOf(profile: TProfile.TProfile): (number, number)
	local bestKills, bestWave = 0, 0
	for _, record in profile.Records do
		bestKills = math.max(bestKills, record.BestKills or 0)
		bestWave = math.max(bestWave, record.HighestReached)
	end

	return bestKills, bestWave
end

-- Gives `player` board `name`'s prizes for a hold from `now`, telling them when its crown is new to them (its receipt
-- says the aura comes with it).
local function giveCrown(player: Player, name: LeaderboardsCore.TCrown, now: number)
	local heldUntil = now + LeaderboardsCore.CROWN_HOLD_SECONDS
	for _, cosmetic in prizes[name] or {} do
		local isNew = EquipmentService.HoldCosmetic(player, cosmetic, heldUntil, Tune.CROWN_SLACK_SECONDS)
		if isNew and not cosmetic.Aura then ServerNetworkLeaderboards.Crowned.Fire(player, cosmetic.Id) end
	end
end

-- Takes board `name`'s prizes back from `player` once their hold has run out by `now` (math.huge: whatever is left).
local function takeCrown(player: Player, name: LeaderboardsCore.TCrown, now: number)
	for _, cosmetic in prizes[name] or {} do
		EquipmentService.ReleaseCosmetic(player, cosmetic, now)
	end
end

-- Whether `userId` is #1 on any of `stat`'s boards: nil while one they are not #1 on is still unread here.
local function isFirstOn(userId: number, stat: LeaderboardsCore.TStat): boolean?
	local isKnown = true
	for _, period in LeaderboardsCore.PERIODS do
		local board = boards[LeaderboardsCore.Index(stat, period)]
		if not board then
			isKnown = false
		elseif board.UserIds[1] == userId then
			return true
		end
	end

	return if isKnown then false else nil
end

-- Whether `userId` has earned the crown `name` on the boards as read here: nil while that is not known yet.
local function isFirstFor(userId: number, name: LeaderboardsCore.TCrown): boolean?
	if name ~= "Both" then return isFirstOn(userId, name) end
	local kills, wave = isFirstOn(userId, "Kills"), isFirstOn(userId, "Wave")
	if kills == false or wave == false then return false end

	return if kills and wave then true else nil
end

-- Brings `player`'s crowns in line with the boards as this server last read them.
local function checkCrowns(player: Player)
	if player.UserId <= 0 or not isOn() or not DatabaseService.Get(player) then return end
	local now = os.time()
	for _, name in LeaderboardsCore.CROWNS do
		local isFirst = isFirstFor(player.UserId, name)
		if isFirst then
			giveCrown(player, name, now)
		elseif isFirst == false then
			takeCrown(player, name, now)
		end
	end
end

-- Crowns `player` with `name`'s crown and aura as a #1 would be, held from now (the console's `crown`).
function LeaderboardService.Crown(player: Player, name: LeaderboardsCore.TCrown)
	giveCrown(player, name, os.time())
end

-- Takes `name`'s crown and aura back from `player` whatever is left of their hold (the console's `crown clear`); a
-- lobby that reads them #1 gives them back.
function LeaderboardService.Uncrown(player: Player, name: LeaderboardsCore.TCrown)
	takeCrown(player, name, math.huge)
end

-- The boards' pieces in this place (Maps.md section 11): the lobby's, not the AFK world's or a match's.
local function boardsFolder(): Instance?
	local lobby = Workspace:FindFirstChild("Lobby")
	local map = lobby and lobby:FindFirstChild("Map")
	local buildings = map and map:FindFirstChild("Buildings")
	local building = buildings and buildings:FindFirstChild("LEADERBOARDS")
	return building and building:FindFirstChild("Boards")
end

local function sendBoard(player: Player?, index: number, board: TBoard)
	if player then
		ServerNetworkLeaderboards.Board.Fire(player, index, board.UserIds, board.Names, board.Values)
	else
		ServerNetworkLeaderboards.Board.FireAll(index, board.UserIds, board.Names, board.Values)
	end
end

-- Tells `player` where they stand on board `index`, reading their own entry when they are past its rows. Yields.
local function sendOwn(player: Player, index: number, board: TBoard)
	local userId = player.UserId
	local rank, value = 0, 0
	local found = table.find(board.UserIds, userId)
	if found then
		rank, value = found, board.Values[found]
	elseif userId > 0 then
		local ok, stored = pcall(function()
			return storeOf(board.Store):GetAsync(userKey.Of(userId))
		end)
		-- Below the floor: posted in an earlier period, nothing in this one.
		if ok and type(stored) == "number" and stored > board.Floor then value = clampValue(stored - board.Floor) end
	end
	if not player.Parent then return end

	local sent = sentOwn[player]
	if not sent then return end
	local packed = rank * 2 ^ 32 + value
	if sent[index] == packed then return end
	sent[index] = packed
	ServerNetworkLeaderboards.Own.Fire(player, index, rank, value)
end

-- Stands `userId` on `stat`'s plinth (a board's, or "Both" in the room's middle) if they are not there already. Yields.
local function standChampion(stat: string, userId: number)
	if champions[stat] == userId then return end
	local building = boardsFolder()
	local holder = if building then building:FindFirstChild(stat) else nil
	if not holder then return end
	champions[stat] = userId
	local asked = (standings[stat] or 0) + 1
	standings[stat] = asked
	Statues.Stand(holder, userId, function(): boolean
		return standings[stat] == asked
	end)
end

local function isSame(board: TBoard, userIds: { number }, values: { number }): boolean
	if #board.UserIds ~= #userIds then return false end
	for index, userId in userIds do
		if board.UserIds[index] ~= userId or board.Values[index] ~= values[index] then return false end
	end
	return true
end

-- Reads board `index` and sends it on if it changed. Yields.
local function read(index: number)
	local stat, period = LeaderboardsCore.Board(index)
	if not stat or not period or not isOn() then return end
	local name = LeaderboardsCore.StoreName(stat, period)
	local floor = LeaderboardsCore.Floor(period, os.time())
	local ok, page = pcall(function()
		return storeOf(name)
			:GetSortedAsync(false, LeaderboardsCore.FETCH, floor + 1, floor + Tune.MAX_VALUE)
			:GetCurrentPage()
	end)
	if not ok then
		report(name, page)
		return
	end

	local userIds = table.create(#page)
	local values = table.create(#page)
	for row, entry in page do
		userIds[row] = userKey.IdOf(entry.key) or 0
		values[row] = clampValue(entry.value - floor)
	end

	local board = boards[index]
	local isChanged = not board or board.Floor ~= floor or not isSame(board, userIds, values)
	if isChanged then
		board = { Store = name, Floor = floor, UserIds = userIds, Names = Names.Of(userIds), Values = values }
		boards[index] = board
		sendBoard(nil, index, board)
	end

	for _, player in Players:GetPlayers() do
		if not sentOwn[player] then continue end
		task.spawn(sendOwn, player, index, board :: TBoard)
		checkCrowns(player)
	end
	if period == "AllTime" then
		local first = userIds[1] or 0
		firsts[stat] = first
		task.spawn(standChampion, stat, first)
		local kills, wave = firsts.Kills, firsts.Wave
		-- Only once both boards are read: one board's #1 alone says nothing about the other.
		if kills and wave then task.spawn(standChampion, "Both", if kills == wave then kills else 0) end
	end
end

local function readForever()
	for index = 1, LeaderboardsCore.COUNT do
		read(index)
	end
	local index = 0
	while true do
		task.wait(Tune.READ_SECONDS)
		index = index % LeaderboardsCore.COUNT + 1
		read(index)
	end
end

local function flushAll()
	for player, post in posts do
		if post.RunKills > post.PostedRunKills or post.Wave > 0 then task.spawn(flush, player, post) end
	end
end

LeaderboardService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local bestKills, bestWave = standingOf(profile)
	local post: TPost = {
		RunKills = 0,
		Wave = 0,
		BestKills = bestKills,
		BestWave = bestWave,
		PostedRunKills = 0,
		PostedBestKills = 0,
		PostedBestWave = 0,
		IsFlushing = false,
	}
	posts[player] = post

	if boardsFolder() then
		-- The all-time figures as the profile has them, then the boards as they stand.
		task.spawn(flush, player, post)
		sentOwn[player] = {}
		for index, board in boards do
			sendBoard(player, index, board)
			task.spawn(sendOwn, player, index, board)
		end
		checkCrowns(player)
	end
end :: TPlayerEvents.OnDataLoaded

LeaderboardService.OnPlayerDisconnected = function(player: Player)
	local post = posts[player]
	posts[player] = nil
	sentOwn[player] = nil
	if post and (post.RunKills > post.PostedRunKills or post.Wave > 0) then task.spawn(flush, player, post) end
end :: TPlayerEvents.OnPlayerDisconnected

LeaderboardService.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.FLUSH_SECONDS)
			flushAll()
		end
	end)
	if boardsFolder() then task.spawn(readForever) end

	game:BindToClose(function()
		flushAll()
		-- Each flush is a few writes in flight: a short wait lets them land before the server goes.
		task.wait(3)
	end)
end

return Ignis.Register(LeaderboardService)
