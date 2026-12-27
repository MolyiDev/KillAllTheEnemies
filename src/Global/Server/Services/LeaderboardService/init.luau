-- The leaderboards (LeaderboardsCore): what each player posts to them and, in a place that stands the boards, reading
-- them out to its players.
--
-- Posting: the Game place hands over a run's kills and the wave it reached as they come (AddKills, ReachWave); they
-- gather in memory and are written every FLUSH_SECONDS, as the player leaves and as the server closes. Every board
-- keeps each player's most (the kills boards the most own kills in one run: NewRun ends one and starts the next), so
-- a post read twice or a server lost between writes never counts a kill twice or lowers a best. What is owed is never
-- dropped: a write that fails, or that the budget puts off, is tried again at the next flush, and a player gone keeps
-- their post here until it is written. The lobby posts the all-time
-- figures from the profile as it loads (the best run's kills and the best wave of its records), so a player is on
-- those boards from their first visit, whatever they did before the boards existed.
--
-- Donating (DonationsCore): each tier's receipt adds its Robux to the profile's Donations in the grant's one write, and
-- TOP DONATORS is posted from those figures as the others are (each board keeping the most), so a receipt Roblox sends
-- again counts once. A lobby that grants one puts the donor's rows right on its own boards at once and tells everybody
-- (Leaderboards.Donated), keeping the figure over a read that comes before the write lands.
--
-- Reading: a board every READ_SECONDS (GetSortedAsync is the tightest budget there is: 5 a minute and 2 a player for a
-- server), a period's kills and wave in one turn (TURNS), sent to everybody only when it changed, each player told where they stand on it. Each all-time
-- board's #1 stands as a statue on its plinth (the #1 donor's in the room's middle); clients dress the two side statues
-- in the grand look when one player is #1 on both.
--
-- Crowns: a player in this lobby who is #1 on any of a stat's crowned boards (LeaderboardsCore.CROWNED_PERIODS) is
-- given that stat's crown and aura (TCosmetic.Leaderboard) to wear, and the grand ones while they are #1 on a kills
-- board and a wave board, told by Leaderboards.Crowned (the crown's, or the aura's for a stat with no crown: the #1
-- donor's Money Aura); they keep them while they are and for LeaderboardsCore.CROWN_HOLD_SECONDS after
-- the last time a lobby saw them there. Once its boards are read and say otherwise, a prize whose hold has run out is
-- taken back.
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local PurchasesService = require(script.Parent.PurchasesService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local runCheats = require(script.Parent.Parent.Utils.runCheats)
local userKey = require(script.Parent.Parent.Utils.userKey)
local Names = require(script.Names)
local Rows = require(script.Rows)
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
	-- The most the server's close waits for the writes under way: Roblox gives BindToClose 30 s, and the profiles'
	-- documents close beside them in that time.
	CLOSE_SECONDS = 20,
	-- One warning a store in this long, with the failures since the last one counted. Studio without API access
	-- fails every call: there, one warning a store.
	REPORT_SECONDS = if RunService:IsStudio() then math.huge else 60,
	-- How long a removal waits for the player's own write under way, which could land after it.
	FORGET_WAIT_SECONDS = 10,
	-- Removed again this long after (`ForgetUser`): a ban kicks them from every server, and the run of another server
	-- they were in is written as they leave, a flush put off by the budget an interval or two later.
	FORGET_AGAIN_SECONDS = 150,
	-- A donor's figure put on the boards here before the store has it is kept over the reads for this long, enough for
	-- a flush put off by the budget an interval or two.
	DONATION_HOLD_SECONDS = 300,
})

-- Floor: that of the period it was read in (LeaderboardsCore.Floor), taken off every value.
type TBoard = {
	Store: string,
	Floor: number,
	UserIds: { number },
	Names: { string },
	Values: { number },
}

-- What a player has to post (the run's own kills, the most of the runs ended here not written yet, and the wave
-- reached since the last write), what they stand at on the all-time boards, and what of that is posted already. Run
-- counts the runs NewRun started: a write of an ended run's kills never counts as posted for the next. IsAgain: a
-- flush was asked for while one ran, which goes round again with what came since.
type TPost = {
	UserId: number,
	Run: number,
	RunKills: number,
	OwedRunKills: number,
	Wave: number,
	BestKills: number,
	BestWave: number,
	PostedRunKills: number,
	PostedBestKills: number,
	PostedBestWave: number,
	-- What they have donated (the profile's), and the figure last posted to each period's board (its Floor added).
	Donations: TProfile.TDonations?,
	PostedDonations: { [string]: number },
	IsFlushing: boolean,
	IsAgain: boolean,
}

export type THealth = {
	Writes: number,
	WriteFailures: number,
	Reads: number,
	ReadFailures: number,
	LastError: string?,
}

local LeaderboardService = {}

local posts: { [Player]: TPost } = {}
-- The posts of players gone with something still to write, until it is.
local gone: { [TPost]: true } = {}
-- Who was taken off the boards: nothing of theirs is written from here or shown here (until they load in again).
local forgotten: { [number]: true } = {}
-- The flushes under way, in all and by user id, and the writes they have counted on in this minute's budget.
local inFlight = 0
local flushing: { [number]: number } = {}
local reserved = 0
local isClosing = false
-- Every call to the boards' stores since the server started (writes and removals, reads and sorted pages).
local health: THealth = { Writes = 0, WriteFailures = 0, Reads = 0, ReadFailures = 0, LastError = nil }
local boards: { [number]: TBoard } = {}
-- Per player and board, the rank and value last sent, packed as rank * 2^32 + value.
local sentOwn: { [Player]: { [number]: number } } = {}
local stores: { [string]: OrderedDataStore } = {}
-- Each board's #1 of all time standing as a statue (by stat; 0 for nobody), and the stand asked last, so a slow build
-- overtaken by a newer #1 is let go.
local champions: { [string]: number } = {}
local standings: { [string]: number } = {}
-- By store, when it was last warned about and the failures since.
local reported: { [string]: { At: number, Count: number } } = {}
-- Donors' figures put on this server's boards before a read showed them, by user id then board (LeaderboardsCore's
-- Index), and until when each is kept over the reads.
local donated: { [number]: { Values: { [number]: number }, Until: number } } = {}
-- Each stat's prizes: its crown and its aura (TCosmetic.Leaderboard), and the stats that have a crown.
local prizes: { [LeaderboardsCore.TCrown]: { TData.TCosmetic } } = {}
-- Each donor in this server and the tier they have reached (DonationsCore.TIERS' index), for the bill they wear.
local donors: { [Player]: number } = {}
local hasCrown: { [LeaderboardsCore.TCrown]: boolean } = {}
for _, cosmetic in DataCore.Cosmetics.All do
	local board = cosmetic.Leaderboard
	if not board then continue end
	prizes[board] = prizes[board] or {}
	table.insert(prizes[board], cosmetic)
	if not cosmetic.Aura then hasCrown[board] = true end
end

-- Whether the boards are read and posted to at all (SwitchesCore). Off, what a player gathers is kept (the posts of
-- players gone too) and posted once they are back on, while this server lives.
local function isOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.Leaderboards)
end

-- The run's own kills of `player`, as they land. None once they have used a console command (runCheats), nor once
-- something was bought in the run with Robux: from then on the run counts on no board.
function LeaderboardService.AddKills(player: Player, count: number)
	local post = posts[player]
	if not post or count <= 0 or runCheats.IsMarked(player) or PurchasesService.HasSoldForRun() then return end
	post.RunKills += count
end

-- `player` has reached `wave` in a run they played from its start.
function LeaderboardService.ReachWave(player: Player, wave: number)
	local post = posts[player]
	if not post or runCheats.IsMarked(player) or PurchasesService.HasSoldForRun() then return end
	post.Wave = math.max(post.Wave, wave)
	post.BestWave = math.max(post.BestWave, wave)
end

-- How the boards' stores have answered since the server started: Writes and Reads count every call made, the
-- failures those of them that failed.
function LeaderboardService.Health(): THealth
	return table.clone(health)
end

local function storeOf(name: string): OrderedDataStore
	local store = stores[name]
	if store then return store end
	store = DataStoreService:GetOrderedDataStore(name)
	stores[name] = store
	return store
end

-- A call to store `name` failed: warned about at most once in REPORT_SECONDS a store, so an outage stays heard.
local function report(name: string, err: any)
	local text = `{name}: {err}`
	health.LastError = text
	local now = os.clock()
	local last = reported[name]
	if last and now - last.At < Tune.REPORT_SECONDS then
		last.Count += 1
		return
	end

	local missed = if last then last.Count else 0
	reported[name] = { At = now, Count = 0 }
	warn(`[LeaderboardService] {text}{if missed > 0 then ` ({missed} more failed since the last warning)` else ""}`)
end

local function clampValue(value: number): number
	return math.clamp(math.floor(value), 0, Tune.MAX_VALUE)
end

-- Keeps the most of what is stored and `value` posted past `floor` (LeaderboardsCore.Floor). False when the write
-- failed. Nothing is written for a player taken off the boards meanwhile.
local function keepMost(name: string, key: string, value: number, floor: number): boolean
	if value <= 0 then return true end
	local stored = floor + value
	local userIds = userKey.IdsOf(key)
	local userId = userKey.IdOf(key) or 0
	health.Writes += 1
	local ok, err = pcall(function()
		storeOf(name):UpdateAsync(key, function(old: number?): (number?, { number }?)
			if forgotten[userId] or (old and old >= stored) then return nil end
			return stored, userIds
		end)
	end)
	if ok then return true end

	health.WriteFailures += 1
	report(name, err)
	return false
end

-- Keeps the most of what is stored and `value` on every board of `stat` this period. False when a write failed.
local function keepMostEverywhere(stat: LeaderboardsCore.TStat, key: string, value: number, now: number): boolean
	local isWritten = true
	for _, period in LeaderboardsCore.PERIODS do
		local name = LeaderboardsCore.StoreName(stat, period)
		isWritten = keepMost(name, key, value, LeaderboardsCore.Floor(period, now)) and isWritten
	end

	return isWritten
end

-- What `post`'s donations are stored as on `period`'s board at `time` (its Floor added), or 0 when that is posted
-- already or there is nothing to post.
local function donationOwed(post: TPost, period: LeaderboardsCore.TPeriod, time: number): number
	local value = clampValue(DonationsCore.Of(post.Donations, period, time))
	if value <= 0 then return 0 end
	local stored = LeaderboardsCore.Floor(period, time) + value
	return if stored > (post.PostedDonations[period] or 0) then stored else 0
end

-- How many donations boards `post` owes a write at `time`.
local function donationsOwed(post: TPost, time: number): number
	if not post.Donations then return 0 end
	local count = 0
	for _, period in LeaderboardsCore.PERIODS do
		if donationOwed(post, period, time) > 0 then
			count += 1
		end
	end

	return count
end

-- Whether `post` has a run's kills, a wave or a donation to write: what only this server holds. A donation is in the
-- profile too, and posted again as its owner next loads in, but a player who never comes back would never be on.
local function owes(post: TPost): boolean
	return post.OwedRunKills > 0
		or clampValue(post.RunKills) > post.PostedRunKills
		or post.Wave > 0
		or donationsOwed(post, os.time()) > 0
end

-- The writes a flush of `post` makes now.
local function writesOf(post: TPost): number
	local periods = #LeaderboardsCore.PERIODS
	local count = donationsOwed(post, os.time())
	if post.OwedRunKills > 0 or clampValue(post.RunKills) > post.PostedRunKills then
		count += periods
	end
	if clampValue(post.BestKills) > post.PostedBestKills then
		count += 1
	end
	if post.Wave > 0 then
		count += periods
	end
	if clampValue(post.BestWave) > post.PostedBestWave then
		count += 1
	end

	return count
end

-- Whether `count` more ordered UpdateAsyncs fit what is left of this minute's budget past those the flushes under
-- way counted on: each reads and writes (OrderedRead, OrderedWrite). Always as the server closes: there is no next
-- flush, and a request past the budget is queued and may still land.
local function hasBudget(count: number): boolean
	if isClosing then return true end
	local ok, budget = pcall(function()
		local reads = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedRead)
		local writes = DataStoreService:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.OrderedWrite)
		return math.min(reads, writes)
	end)

	return not ok or budget - reserved >= count
end

-- One pass of `post`'s writes, or none when the budget is short: all of it stays owed for the next flush.
local function writeOnce(post: TPost)
	local count = writesOf(post)
	if count == 0 or not hasBudget(count) then return end
	reserved += count

	local key = userKey.Of(post.UserId)
	local now = os.time()
	local run = post.Run
	local wave = post.Wave
	post.Wave = 0

	-- The run going on and the runs ended here are each one run: the boards keep the most, so the most of them is all
	-- that is written.
	local live = clampValue(post.RunKills)
	if live <= post.PostedRunKills then live = 0 end
	local owed = post.OwedRunKills
	local kills = math.max(live, owed)
	if kills > 0 and keepMostEverywhere("Kills", key, kills, now) then
		-- A run started while it was written posted none of it.
		if post.Run == run and live > post.PostedRunKills then post.PostedRunKills = live end
		if post.OwedRunKills <= kills then post.OwedRunKills = 0 end
	end
	local bestKills = clampValue(post.BestKills)
	if
		bestKills > post.PostedBestKills
		and keepMost(LeaderboardsCore.StoreName("Kills", "AllTime"), key, bestKills, 0)
	then
		post.PostedBestKills = bestKills
	end

	if wave > 0 and not keepMostEverywhere("Wave", key, wave, now) then post.Wave = math.max(post.Wave, wave) end
	local bestWave = clampValue(post.BestWave)
	if bestWave > post.PostedBestWave and keepMost(LeaderboardsCore.StoreName("Wave", "AllTime"), key, bestWave, 0) then
		post.PostedBestWave = bestWave
	end

	for _, period in LeaderboardsCore.PERIODS do
		local stored = donationOwed(post, period, now)
		if stored == 0 then continue end
		local floor = LeaderboardsCore.Floor(period, now)
		local name = LeaderboardsCore.StoreName("Donations", period)
		if keepMost(name, key, stored - floor, floor) then post.PostedDonations[period] = stored end
	end

	reserved -= count
end

-- Writes what `post` has gathered. Yields; a write that fails keeps its figure for the next flush. Asked while one
-- runs, the running one goes round again once it is done, with whatever came since it read the post.
local function flush(post: TPost)
	local userId = post.UserId
	if userId <= 0 or not isOn() then return end
	if post.IsFlushing then
		post.IsAgain = true
		return
	end
	post.IsFlushing = true
	inFlight += 1
	flushing[userId] = (flushing[userId] or 0) + 1

	repeat
		post.IsAgain = false
		if forgotten[userId] or not isOn() then break end
		writeOnce(post)
	until not post.IsAgain

	post.IsFlushing = false
	inFlight -= 1
	local left = (flushing[userId] or 1) - 1
	if left > 0 then
		flushing[userId] = left
	else
		flushing[userId] = nil
	end
	if gone[post] and (forgotten[userId] or not owes(post)) then gone[post] = nil end
end

-- The most own kills in one run and the best wave reached, on any map.
local function standingOf(profile: TProfile.TProfile): (number, number)
	local bestKills, bestWave = 0, 0
	for _, record in profile.Records do
		local kills, wave = LeaderboardsCore.BoardBests(record)
		bestKills = math.max(bestKills, kills)
		bestWave = math.max(bestWave, wave)
	end

	return bestKills, bestWave
end

-- Gives `player` board `name`'s prizes for a hold from `now`, telling them when its crown is new to them (its receipt
-- says the aura comes with it), or its aura for a board with no crown.
local function giveCrown(player: Player, name: LeaderboardsCore.TCrown, now: number)
	local heldUntil = now + LeaderboardsCore.CROWN_HOLD_SECONDS
	for _, cosmetic in prizes[name] or {} do
		local isNew = EquipmentService.HoldCosmetic(player, cosmetic, heldUntil, Tune.CROWN_SLACK_SECONDS)
		local isTold = not cosmetic.Aura or not hasCrown[name]
		if isNew and isTold then ServerNetworkLeaderboards.Crowned.Fire(player, cosmetic.Id) end
	end
end

-- Takes board `name`'s prizes back from `player` once their hold has run out by `now` (math.huge: whatever is left).
local function takeCrown(player: Player, name: LeaderboardsCore.TCrown, now: number)
	for _, cosmetic in prizes[name] or {} do
		EquipmentService.ReleaseCosmetic(player, cosmetic, now)
	end
end

-- Whether `userId` is #1 on any of `stat`'s crowned boards: nil while one they are not #1 on is still unread here.
local function isFirstOn(userId: number, stat: LeaderboardsCore.TStat): boolean?
	local isKnown = true
	for _, period in LeaderboardsCore.CROWNED_PERIODS[stat] do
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
	elseif userId > 0 and not forgotten[userId] then
		health.Reads += 1
		local ok, stored = pcall(function()
			return storeOf(board.Store):GetAsync(userKey.Of(userId))
		end)
		if not ok then
			health.ReadFailures += 1
			report(board.Store, stored)
		end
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

-- Stands `userId` on `stat`'s plinth if they are not there already. Yields.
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

-- Board `index` is `board` from now: every player told where they stand on it, their crowns brought in line.
local function showBoard(index: number, board: TBoard)
	for _, player in Players:GetPlayers() do
		if not sentOwn[player] then continue end
		task.spawn(sendOwn, player, index, board)
		checkCrowns(player)
	end
	local stat, period = LeaderboardsCore.Board(index)
	-- Each all-time board's #1 stands on its plinth.
	if stat and period == "AllTime" then task.spawn(standChampion, stat, board.UserIds[1] or 0) end
end

-- A donations board's rows as read, with every donor whose figure this server put on it and the store does not show
-- yet kept at that figure. A figure the store has caught up with, or held past its time, is let go.
local function keepDonated(
	index: number,
	userIds: { number },
	names: { string },
	values: { number }
): ({ number }, { string }, { number })
	local now = os.clock()
	local rows: Rows.TRows = { UserIds = userIds, Names = names, Values = values }
	for userId, held in donated do
		local value = held.Values[index]
		if not value then continue end
		local found = table.find(rows.UserIds, userId)
		if now > held.Until or (found and rows.Values[found] >= value) then
			held.Values[index] = nil
			if next(held.Values) == nil then donated[userId] = nil end
			continue
		end
		local player = Players:GetPlayerByUserId(userId)
		local name = if player then player.Name else Names.Of({ userId })[1]
		rows = Rows.With(rows, userId, name, value, LeaderboardsCore.FETCH) or rows
	end

	return rows.UserIds, rows.Names, rows.Values
end

-- Reads board `index` and sends it on if it changed. Returns whether it was read. Yields.
local function read(index: number): boolean
	local stat, period = LeaderboardsCore.Board(index)
	if not stat or not period or not isOn() then return false end
	local name = LeaderboardsCore.StoreName(stat, period)
	local floor = LeaderboardsCore.Floor(period, os.time())
	health.Reads += 1
	local ok, page = pcall(function()
		return storeOf(name)
			:GetSortedAsync(false, LeaderboardsCore.FETCH, floor + 1, floor + Tune.MAX_VALUE)
			:GetCurrentPage()
	end)
	if not ok then
		health.ReadFailures += 1
		report(name, page)
		return false
	end

	-- A player just taken off may still be on a sorted page read soon after.
	local userIds = table.create(#page)
	local values = table.create(#page)
	local rows = 0
	for _, entry in page do
		local userId = userKey.IdOf(entry.key) or 0
		if forgotten[userId] then continue end
		rows += 1
		userIds[rows] = userId
		values[rows] = clampValue(entry.value - floor)
	end
	local names = Names.Of(userIds)
	if stat == "Donations" then
		userIds, names, values = keepDonated(index, userIds, names, values)
	end

	local board = boards[index]
	local isChanged = not board or board.Floor ~= floor or not isSame(board, userIds, values)
	if isChanged then
		board = { Store = name, Floor = floor, UserIds = userIds, Names = names, Values = values }
		boards[index] = board
		sendBoard(nil, index, board)
	end

	return true
end

-- The boards read in one turn: a period's MOST KILLS and HIGHEST WAVE together, so whoever a run made #1 on both is given
-- both crowns, and the grand one, in the same moment (one board a turn, the wave's came 45 s after the kills'); each
-- donations board alone.
local TURNS: { { number } } = {}
for _, period in LeaderboardsCore.PERIODS do
	table.insert(TURNS, { LeaderboardsCore.Index("Kills", period), LeaderboardsCore.Index("Wave", period) })
	table.insert(TURNS, { LeaderboardsCore.Index("Donations", period) })
end

-- Every board of `turn` read, then shown once all are in. Yields.
local function readTurn(turn: { number })
	local fresh: { number } = {}
	for _, index in turn do
		if read(index) then table.insert(fresh, index) end
	end
	for _, index in fresh do
		local board = boards[index]
		if board then showBoard(index, board) end
	end
end

local function readForever()
	for _, turn in TURNS do
		readTurn(turn)
	end
	while true do
		for _, turn in TURNS do
			-- As many reads a minute however many a turn takes.
			task.wait(Tune.READ_SECONDS * #turn)
			readTurn(turn)
		end
	end
end

-- Takes `userId` off the boards this server holds: the rows drawn, the statues, their crowns if they are here.
local function hideShown(userId: number)
	for index, board in boards do
		local row = table.find(board.UserIds, userId)
		if not row then continue end
		local userIds, names, values = table.clone(board.UserIds), table.clone(board.Names), table.clone(board.Values)
		table.remove(userIds, row)
		table.remove(names, row)
		table.remove(values, row)
		local shown = { Store = board.Store, Floor = board.Floor, UserIds = userIds, Names = names, Values = values }
		boards[index] = shown
		sendBoard(nil, index, shown)
		showBoard(index, shown)
	end

	local here = Players:GetPlayerByUserId(userId)
	if not here or not DatabaseService.Get(here) then return end
	for _, name in LeaderboardsCore.CROWNS do
		takeCrown(here, name, math.huge)
	end
end

-- Takes `userId`'s entries out of every board's store, past periods' too. False when a board kept them. Yields.
local function removeEverywhere(userId: number): boolean
	local key = userKey.Of(userId)
	local isGone = true
	for _, stat in LeaderboardsCore.STATS do
		for _, period in LeaderboardsCore.PERIODS do
			local name = LeaderboardsCore.StoreName(stat, period)
			health.Writes += 1
			local isOk, err = pcall(function()
				storeOf(name):RemoveAsync(key)
			end)
			if isOk then continue end
			health.WriteFailures += 1
			report(name, err)
			isGone = false
		end
	end

	return isGone
end

-- Takes `userId` off every board, and posts and shows nothing more of theirs from this server until they load in
-- again. Yields. False when a board kept them.
local function forget(userId: number): boolean
	forgotten[userId] = true
	for player, post in posts do
		if post.UserId == userId then posts[player] = nil end
	end
	for post in gone do
		if post.UserId == userId then gone[post] = nil end
	end
	hideShown(userId)

	-- A write of theirs under way could land after the removal.
	local deadline = os.clock() + Tune.FORGET_WAIT_SECONDS
	while flushing[userId] and os.clock() < deadline do
		task.wait(0.1)
	end

	return removeEverywhere(userId)
end

-- Takes `player` off every board (their data is being reset). Yields. False when a board kept them.
function LeaderboardService.Forget(player: Player): boolean
	return forget(player.UserId)
end

-- Takes `userId` off every board, here or gone (a ban, the console's `unboard`): what this server shows at once,
-- another lobby's at its next read of each board. Taken off again FORGET_AGAIN_SECONDS later. Yields. False when a
-- board kept them.
function LeaderboardService.ForgetUser(userId: number): boolean
	local isGone = forget(userId)
	task.delay(Tune.FORGET_AGAIN_SECONDS, removeEverywhere, userId)
	return isGone
end

-- Keeps `userId` off every board for good (`unboard`), here or gone, or lets them back on from their next join
-- (`reboard`): the flag in their save (IsOffBoards), and off, what the boards hold of them now. Yields. False and why
-- when it could not all be done: their save open on another server (where their next run may post again until they
-- leave it) or a board that kept them.
function LeaderboardService.SetOffBoards(userId: number, isOff: boolean): (boolean, string?)
	local isWritten, why = DatabaseService.UpdateUser(userId, function(profile)
		if (profile.IsOffBoards == true) == isOff then return false end
		profile.IsOffBoards = if isOff then true else nil
		return true
	end)
	-- Already so is as good as written.
	if why == "Nothing to change." then
		isWritten, why = true, nil
	end
	if not isOff then
		if isWritten then forgotten[userId] = nil end
		return isWritten, why
	end
	if not LeaderboardService.ForgetUser(userId) then return false, "A leaderboard kept them. Try again." end

	return isWritten, why
end

-- Puts `player`'s donations as they now stand on this server's donations boards at once (a read takes minutes to come
-- round to them), and keeps them there over the reads until the store has them.
local function showDonated(player: Player, donations: TProfile.TDonations)
	local userId = player.UserId
	if forgotten[userId] then return end
	local now = os.time()
	local held = donated[userId] or { Values = {}, Until = 0 }
	held.Until = os.clock() + Tune.DONATION_HOLD_SECONDS
	donated[userId] = held
	for _, period in LeaderboardsCore.PERIODS do
		local index = LeaderboardsCore.Index("Donations", period)
		local value = clampValue(DonationsCore.Of(donations, period, now))
		if value <= 0 then continue end
		held.Values[index] = value
		-- A board read in a period now over is put right by its next read.
		local board = boards[index]
		if not board or board.Floor ~= LeaderboardsCore.Floor(period, now) then continue end
		local rows = Rows.With(board, userId, player.Name, value, LeaderboardsCore.FETCH)
		if not rows then continue end
		local shown = {
			Store = board.Store,
			Floor = board.Floor,
			UserIds = rows.UserIds,
			Names = rows.Names,
			Values = rows.Values,
		}
		boards[index] = shown
		sendBoard(nil, index, shown)
		showBoard(index, shown)
	end
end

-- The tier `donations` have reached, 0 for none: what is under the smallest tier wears no bill.
local function donorTierOf(donations: TProfile.TDonations?): number
	return DonationsCore.ReachedOf(DonationsCore.Of(donations, "AllTime", os.time()))
end

local function donorLists(): ({ number }, { number })
	local userIds, tiers = {}, {}
	local count = 0
	for player, tier in donors do
		count += 1
		userIds[count] = player.UserId
		tiers[count] = tier
	end

	return userIds, tiers
end

-- `player`'s bill as `donations` now stand, told to everybody when it changed (true then).
local function setDonor(player: Player, donations: TProfile.TDonations?): boolean
	local tier = donorTierOf(donations)
	if (donors[player] or 0) == tier then return false end
	if tier > 0 then
		donors[player] = tier
	else
		donors[player] = nil
	end
	ServerNetworkLeaderboards.Donors.FireAll(donorLists())

	return true
end

-- `player` has donated `robux` more (a tier's receipt, granted into their profile as `donations`): posted, put on this
-- lobby's boards and told to everybody in it, the donor's own receipt among them.
local function donate(player: Player, robux: number, donations: TProfile.TDonations)
	if player.Parent then setDonor(player, donations) end
	local post = posts[player]
	if post then
		post.Donations = donations
		task.spawn(flush, post)
	end
	if not boardsFolder() or not player.Parent then return end
	showDonated(player, donations)
	local total = clampValue(donations.Robux)
	if forgotten[player.UserId] then
		ServerNetworkLeaderboards.Donated.Fire(player, player.UserId, player.Name, robux, total)
	else
		ServerNetworkLeaderboards.Donated.FireAll(player.UserId, player.Name, robux, total)
	end
end

-- Whether `profile` is owed the Donor Shades: a donor without them. Switched off (SwitchesCore), they wait for the next
-- load after the switch is back on.
local function isOwedShades(profile: TProfile.TProfile): boolean
	if not DonationsCore.IsDonor(profile.Donations) then return false end
	if not SwitchesCore.IsOn("Cosmetics", DonationsCore.SHADES) then return false end
	local owned = if profile.Equipment then profile.Equipment.CosmeticsOwned else nil
	return not (owned and owned[DonationsCore.SHADES])
end

-- Puts the Donor Shades into `profile` (a draft) when it is owed them, owned for good. Returns whether it gave them.
local function giveShades(profile: TProfile.TProfile): boolean
	if not isOwedShades(profile) then return false end
	EquipmentService.GiveCosmetic(profile, DonationsCore.SHADES)

	return true
end

-- Whether `profile` is owed the gold guns: DonationsCore.GOLD_ROBUX given in all, and not theirs yet.
local function isOwedGold(profile: TProfile.TProfile): boolean
	local donations = profile.Donations
	return donations ~= nil and donations.Robux >= DonationsCore.GOLD_ROBUX and not profile.Loadout.HasGold
end

-- Everything `profile` (a draft) is owed for what it has given. Returns whether it gave anything.
local function giveRewards(profile: TProfile.TProfile): boolean
	local hasGiven = giveShades(profile)
	if not isOwedGold(profile) then return hasGiven end
	profile.Loadout.HasGold = true

	return true
end

-- Gives `player` a donation of `robux` as a receipt would (the console's `donate`, to try the board and its show):
-- written to their save as a real one, in Studio's stores there. False when their profile is not open.
function LeaderboardService.Donate(player: Player, robux: number): boolean
	local donations
	local isWritten = DatabaseService.Update(player, function(profile)
		donations = DonationsCore.Added(profile.Donations, robux, os.time())
		profile.Donations = donations
		giveRewards(profile)
		return true
	end)
	if not isWritten or not donations then return false end
	donate(player, robux, donations)

	return true
end

-- A run ends here and the next starts (MatchService's resetRun): what each player's ended run owes is written, and
-- their kills count from 0 again.
function LeaderboardService.NewRun()
	for _, post in posts do
		local kills = clampValue(post.RunKills)
		if kills > post.PostedRunKills then post.OwedRunKills = math.max(post.OwedRunKills, kills) end
		post.Run += 1
		post.RunKills = 0
		post.PostedRunKills = 0
		if writesOf(post) > 0 then task.spawn(flush, post) end
	end
end

local function flushAll()
	for _, post in posts do
		if writesOf(post) > 0 then task.spawn(flush, post) end
	end
	for post in gone do
		task.spawn(flush, post)
	end
end

LeaderboardService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	-- Everybody hears of a new donor, the joiner among them; a joiner who brings none is told who is here.
	if not setDonor(player, profile.Donations) then ServerNetworkLeaderboards.Donors.Fire(player, donorLists()) end
	-- A donor from before a reward existed (or after a reset) gets it now. Asked of the cached profile first: a write
	-- copies the whole profile, and every donor's load asks.
	if isOwedShades(profile) or isOwedGold(profile) then DatabaseService.Update(player, giveRewards) end
	-- Kept off the boards (`unboard`): they read them, and post nothing.
	local isOff = profile.IsOffBoards == true
	forgotten[player.UserId] = if isOff then true else nil
	if isOff then
		if not boardsFolder() then return end
		sentOwn[player] = {}
		for index, board in boards do
			sendBoard(player, index, board)
		end
		return
	end
	local bestKills, bestWave = standingOf(profile)
	local post: TPost = {
		UserId = player.UserId,
		Run = 1,
		RunKills = 0,
		OwedRunKills = 0,
		Wave = 0,
		BestKills = bestKills,
		BestWave = bestWave,
		PostedRunKills = 0,
		PostedBestKills = 0,
		PostedBestWave = 0,
		Donations = profile.Donations,
		PostedDonations = {},
		IsFlushing = false,
		IsAgain = false,
	}
	posts[player] = post

	if boardsFolder() then
		-- The all-time figures as the profile has them, then the boards as they stand.
		task.spawn(flush, post)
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
	if donors[player] then
		donors[player] = nil
		ServerNetworkLeaderboards.Donors.FireAll(donorLists())
	end
	if not post or not owes(post) then return end
	gone[post] = true
	task.spawn(flush, post)
end :: TPlayerEvents.OnPlayerDisconnected

-- Each tier's receipt: its Robux added to the donor's figures in the grant's write, the rest once it is in.
for _, tier in DonationsCore.TIERS do
	PurchasesService.Register(
		tier.ProductId,
		function(player: Player, profile: TProfile.TProfile, _receiptId: string, isAd: boolean)
			-- Nobody paid for an ad's prize: nothing was given.
			if isAd then return true end
			local donations = DonationsCore.Added(profile.Donations, tier.Robux, os.time())
			profile.Donations = donations
			giveRewards(profile)
			return true, function()
				donate(player, tier.Robux, donations)
			end
		end,
		true
	)
end

LeaderboardService.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.FLUSH_SECONDS)
			flushAll()
		end
	end)
	if boardsFolder() then task.spawn(readForever) end

	game:BindToClose(function()
		isClosing = true
		flushAll()
		local deadline = os.clock() + Tune.CLOSE_SECONDS
		while inFlight > 0 and os.clock() < deadline do
			task.wait(0.1)
		end
	end)
end

return Ignis.Register(LeaderboardService)
