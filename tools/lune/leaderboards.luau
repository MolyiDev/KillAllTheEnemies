-- Headless check of what the leaderboards are written and shown: the real LeaderboardService against a stand-in for
-- the ordered DataStores (latency, outages, a request budget), on a clock of its own. Cases: two runs with PLAY AGAIN
-- between them (never added together, a write of the first still under way as the second starts), a player leaving
-- while a flush runs, a day ending under a run, a ban taking a #1 off every board (statue and crown too, and the kills
-- of another server's run written as they were kicked), a budget too low, an outage, the boards switched off and the
-- server closing. Run after changing LeaderboardService or how a run ends (MatchService's resetRun).
--   lune run tools/lune/leaderboards.luau "$PWD" [another copy of LeaderboardService/init.luau to run]
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")

local ROOT = process.args[1]
local OTHER = process.args[2]
local H = require("./harness")(ROOT)
local LeaderboardsCore = H.require("ReplicatedStorage/GlobalShared/Core/LeaderboardsCore")

local SERVICE = "ServerScriptService/GlobalServer/Services/LeaderboardService"
local FRAME = 1 / 20
local DAY = 86400

local failures = 0
-- The look every donor owns (DonationsCore.SHADES).
local SHADES = "Donor Shades"

local function check(ok: any, what: string)
	if ok then
		print(`    ok: {what}`)
		return
	end
	failures += 1
	print(`    FAIL: {what}`)
end

-- ============================== The world ==============================

local World = {}
World.__index = World

function World.new()
	return setmetatable({
		Now = 0,
		-- os.time() is TimeBase + Now: moved on to put a day's end near.
		TimeBase = 1_760_000_000,
		Seq = 0,
		Events = {},
		Data = {},
		-- Every write that changed a stored value: { Store, Key, Value, At }.
		Writes = {},
		IsDown = false,
		-- Seconds each call takes, there and back.
		Latency = 0.2,
		Budget = 100,
		IsOn = true,
		-- What each player's save keeps between servers, by user id (IsOffBoards).
		Saves = {},
	}, World)
end

function World:Time(): number
	return self.TimeBase + math.floor(self.Now)
end

function World:At(seconds: number, server: any, fn: () -> ())
	self.Seq += 1
	local event = { Time = self.Now + seconds, Seq = self.Seq, Server = server, Fn = fn }
	local events = self.Events
	local low, high = 1, #events + 1
	while low < high do
		local mid = (low + high) // 2
		local other = events[mid]
		-- Soonest last, so the next one is popped off the end.
		if other.Time < event.Time or (other.Time == event.Time and other.Seq < event.Seq) then
			high = mid
		else
			low = mid + 1
		end
	end
	table.insert(events, low, event)
end

function World:Run(seconds: number)
	local untilTime = self.Now + seconds
	while #self.Events > 0 and self.Events[#self.Events].Time <= untilTime do
		local event = table.remove(self.Events)
		self.Now = event.Time
		if not event.Server or not event.Server.IsDead then event.Fn() end
	end
	self.Now = untilTime
end

-- What store `stat`/`period` holds for `userId`, past the period's floor now (nil: nothing this period).
function World:Value(stat: string, period: string, userId: number): number?
	local stored = self.Data[`{LeaderboardsCore.StoreName(stat, period)}/User_{userId}`]
	if not stored then return nil end
	local floor = LeaderboardsCore.Floor(period, self:Time())
	return if stored > floor then stored - floor else nil
end

-- ============================== A server ==============================

local function taskOf(world: any, server: any)
	local cancelled = setmetatable({}, { __mode = "k" })
	local function resume(thread, ...)
		if cancelled[thread] or server.IsDead then return end
		local ok, err = coroutine.resume(thread, ...)
		if not ok then table.insert(server.Errors, tostring(err)) end
	end
	local function threadOf(fn)
		return if type(fn) == "thread" then fn else coroutine.create(fn)
	end

	local task = {}
	function task.spawn(fn, ...)
		local thread = threadOf(fn)
		resume(thread, ...)
		return thread
	end
	function task.delay(seconds, fn, ...)
		local thread = threadOf(fn)
		local args = table.pack(...)
		world:At(seconds, server, function()
			resume(thread, table.unpack(args, 1, args.n))
		end)
		return thread
	end
	function task.defer(fn, ...)
		return task.delay(0, fn, ...)
	end
	function task.wait(seconds)
		local from = world.Now
		local thread = coroutine.running()
		world:At(math.max(seconds or 0, FRAME), server, function()
			resume(thread)
		end)
		coroutine.yield()
		return world.Now - from
	end
	function task.cancel(thread)
		cancelled[thread] = true
	end
	return task
end

local function orderedStoreOf(world: any, task: any, name: string)
	local store = {}
	local function reach()
		task.wait(world.Latency / 2)
		if world.IsDown then error("502: the DataStore is down", 0) end
	end
	local function back()
		task.wait(world.Latency / 2)
	end
	function store:GetAsync(key)
		reach()
		local value = world.Data[`{name}/{key}`]
		back()
		return value
	end
	function store:UpdateAsync(key, transform)
		reach()
		local path = `{name}/{key}`
		local value = transform(world.Data[path], {})
		if value ~= nil then
			world.Data[path] = value
			table.insert(world.Writes, { Store = name, Key = key, Value = value, At = world.Now })
		end
		back()
		return value
	end
	function store:RemoveAsync(key)
		reach()
		local path = `{name}/{key}`
		local value = world.Data[path]
		world.Data[path] = nil
		back()
		return value
	end
	function store:GetSortedAsync(isAscending, size, min, max)
		reach()
		local rows = {}
		local prefix = `{name}/`
		for path, value in world.Data do
			if string.sub(path, 1, #prefix) ~= prefix then continue end
			if (min and value < min) or (max and value > max) then continue end
			table.insert(rows, { key = string.sub(path, #prefix + 1), value = value })
		end
		table.sort(rows, function(a, b)
			return if isAscending then a.value < b.value else a.value > b.value
		end)
		while #rows > size do
			table.remove(rows)
		end
		back()
		return {
			GetCurrentPage = function()
				return rows
			end,
		}
	end
	return store
end

local Enum = setmetatable({}, {
	__index = function()
		return setmetatable({}, {
			__index = function(_, item)
				return item
			end,
		})
	end,
})

local sources: { [string]: any } = {}
local function compiled(path: string)
	sources[path] = sources[path] or luau.compile(fs.readFile(path))
	return sources[path]
end

-- A server: a lobby (`isLobby`, standing the boards) or a match.
function World:Start(isLobby: boolean?)
	local server: any = {
		Errors = {},
		Players = {},
		Closers = {},
		Logs = {},
		Profiles = {},
		-- What it sent: boards by index, statues by stat, crowns taken back by user id.
		Boards = {},
		Statues = {},
		Uncrowned = {},
		-- When each crown was first given, by the crown then by user id.
		Crowned = {},
		-- Each Donated told to everybody: { UserId, Robux, Total }.
		Donated = {},
		-- The last donors' list told to everybody: tier by user id.
		Donors = {},
	}
	local task = taskOf(self, server)
	server.Task = task

	local stores = {}
	local holders = {}
	local function holderOf(stat: string)
		holders[stat] = holders[stat] or { Stat = stat }
		return holders[stat]
	end
	local boardsFolder = {
		FindFirstChild = function(_, stat)
			return holderOf(stat)
		end,
	}
	local function chain(child)
		return {
			FindFirstChild = function()
				return child
			end,
		}
	end
	local lobby = chain(chain(chain(chain(boardsFolder))))

	local services = {
		DataStoreService = {
			GetOrderedDataStore = function(_, name)
				stores[name] = stores[name] or orderedStoreOf(self, task, name)
				return stores[name]
			end,
			GetRequestBudgetForRequestType = function()
				return self.Budget
			end,
		},
		RunService = {
			IsStudio = function()
				return false
			end,
		},
		Players = {
			GetPlayerByUserId = function(_, userId)
				return server.Players[userId]
			end,
			GetPlayers = function()
				local list = {}
				for _, player in server.Players do
					table.insert(list, player)
				end
				return list
			end,
		},
		Workspace = {
			FindFirstChild = function(_, name)
				return if isLobby and name == "Lobby" then lobby else nil
			end,
		},
	}

	local cosmetics = {}
	for index, board in { "Kills", "Wave", "Both" } do
		table.insert(cosmetics, { Id = index, Leaderboard = board })
	end
	local function event(record: (...any) -> ())
		return { Fire = record, FireAll = record }
	end
	local stubs = {
		["ReplicatedStorage/Packages/Ignis"] = {
			Register = function(module)
				return module
			end,
		},
		["ServerScriptService/GlobalServer/NetworkMeta"] = {
			Server = {
				Leaderboards = {
					Board = {
						Fire = function() end,
						FireAll = function(index, userIds, _, values)
							server.Boards[index] = { UserIds = table.clone(userIds), Values = table.clone(values) }
						end,
					},
					Own = event(function() end),
					Crowned = event(function() end),
					Donated = event(function(...)
						local args = { ... }
						-- Fire(player, ...) to one; FireAll(...) to everybody.
						if type(args[1]) == "table" then table.remove(args, 1) end
						table.insert(server.Donated, { UserId = args[1], Robux = args[3], Total = args[4] })
					end),
					Donors = {
						Fire = function() end,
						FireAll = function(userIds, tiers)
							table.clear(server.Donors)
							for index, userId in userIds do
								server.Donors[userId] = tiers[index]
							end
						end,
					},
				},
			},
		},
		["ServerScriptService/GlobalServer/Services/DatabaseService"] = {
			Get = function(player)
				return server.Profiles[player.UserId]
			end,
			Update = function(player, mutate)
				local profile = server.Profiles[player.UserId]
				if not profile then return false end
				local draft = table.clone(profile)
				if mutate(draft) == false then return false end
				server.Profiles[player.UserId] = draft
				return true
			end,
			-- As DatabaseService's: here or gone, into the save every server reads.
			UpdateUser = function(userId, mutate)
				local draft = table.clone(self.Saves[userId] or {})
				if mutate(draft) == false then return false, "Nothing to change." end
				self.Saves[userId] = draft
				local here = server.Profiles[userId]
				if here then here.IsOffBoards = draft.IsOffBoards end
				return true, nil
			end,
		},
		-- Whether something was bought for this server's run with Robux: a case sets server.IsBought.
		["ServerScriptService/GlobalServer/Services/PurchasesService"] = {
			HasSoldForRun = function()
				return server.IsBought == true
			end,
			-- Products the boards' service sells (the donations), registered as it loads: no receipt comes here.
			Register = function() end,
		},
		["ServerScriptService/GlobalServer/Services/EquipmentService"] = {
			HoldCosmetic = function(player, cosmetic)
				local at = server.Crowned[cosmetic.Leaderboard] or {}
				server.Crowned[cosmetic.Leaderboard] = at
				at[player.UserId] = at[player.UserId] or self.Now
				return false
			end,
			ReleaseCosmetic = function(player, _, now)
				if now == math.huge then server.Uncrowned[player.UserId] = true end
			end,
			-- Into the draft, as EquipmentService's: owned, and counted so a grant given twice shows.
			GiveCosmetic = function(profile, name)
				local save = profile.Equipment or { Owned = {}, Equipped = {} }
				save.CosmeticsOwned = table.clone(save.CosmeticsOwned or {})
				save.CosmeticsOwned[name] = true
				save.Given = (save.Given or 0) + 1
				profile.Equipment = save
			end,
		},
		["ReplicatedStorage/GlobalShared/Core/DataCore"] = { Cosmetics = { All = cosmetics } },
		["ReplicatedStorage/GlobalShared/Core/SwitchesCore"] = {
			IsSystemOn = function()
				return self.IsOn
			end,
			IsOn = function()
				return true
			end,
		},
		["ServerScriptService/GlobalServer/Utils/runCheats"] = {
			IsMarked = function()
				return false
			end,
		},
		[SERVICE .. "/Names"] = {
			Of = function(userIds)
				local names = {}
				for index, userId in userIds do
					names[index] = `Player{userId}`
				end
				return names
			end,
		},
		[SERVICE .. "/Statues"] = {
			Stand = function(holder, userId, isCurrent)
				task.wait(0.5)
				if isCurrent() then server.Statues[holder.Stat] = userId end
				return true
			end,
		},
	}

	local cache = {}
	local proxyOf
	local env
	local function fileOf(path: string): string?
		if path == SERVICE then return OTHER or `{ROOT}/src/Global/Server/Services/LeaderboardService/init.luau` end
		if path == "ServerScriptService/GlobalServer/Utils/userKey" then
			return `{ROOT}/src/Global/Server/Utils/userKey.luau`
		end
		return nil
	end
	local function load(proxy)
		local path = rawget(proxy, "Path")
		if stubs[path] then return stubs[path] end
		if cache[path] then return cache[path] end
		local file = fileOf(path)
		if not file then return H.require(path) end
		local own = setmetatable(table.clone(env), { __index = _G })
		own.script = proxyOf(path)
		cache[path] = luau.load(compiled(file), { debugName = path, environment = own })()
		return cache[path]
	end
	function proxyOf(path: string)
		return setmetatable({ Path = path }, {
			__index = function(_, key)
				if key == "Parent" then return proxyOf(string.match(path, "^(.*)/[^/]+$") :: string) end
				if key == "FindFirstChild" or key == "WaitForChild" then
					return function(_, child)
						return proxyOf(`{path}/{child}`)
					end
				end
				return proxyOf(`{path}/{key}`)
			end,
		})
	end
	env = {
		task = task,
		require = load,
		Enum = Enum,
		warn = function(...)
			table.insert(server.Logs, table.concat({ ... }, " "))
		end,
		print = function() end,
		os = {
			clock = function()
				return self.Now
			end,
			time = function()
				return self:Time()
			end,
		},
		game = {
			GetService = function(_, name)
				return services[name] or proxyOf(name)
			end,
			BindToClose = function(_, fn)
				table.insert(server.Closers, fn)
			end,
		},
	}

	server.Service = load(proxyOf(SERVICE))
	task.spawn(server.Service.OnStart)
	return server
end

-- `userId` joins `server` and their profile loads, with `bestKills` and `bestWave` in its records.
function World:Join(server: any, userId: number, bestKills: number?, bestWave: number?)
	local player = { UserId = userId, Name = `Player{userId}`, Parent = true }
	server.Players[userId] = player
	local saved = self.Saves[userId] or {}
	server.Profiles[userId] = {
		Records = { { BestKills = bestKills or 0, HighestReached = bestWave or 0 } },
		IsOffBoards = saved.IsOffBoards,
	}
	server.Task.spawn(server.Service.OnDataLoaded, player)
	return player
end

function World:Leave(server: any, userId: number)
	local player = server.Players[userId]
	server.Players[userId] = nil
	player.Parent = nil
	server.Task.spawn(server.Service.OnPlayerDisconnected, player)
end

-- The server closes: its closers run and it is gone once they return, 30 s at most. Returns how long they took.
function World:Shutdown(server: any): number
	local from = self.Now
	local took = nil
	server.Task.spawn(function()
		for _, fn in server.Closers do
			fn()
		end
		took = self.Now - from
		server.IsDead = true
	end)
	for userId in table.clone(server.Players) do
		self:Leave(server, userId)
	end
	self:Run(30)
	server.IsDead = true
	return took or math.huge
end

local function errorsOf(server: any): string
	return if #server.Errors == 0 then "none" else table.concat(server.Errors, " | ")
end

-- Seconds from the world's time to its next UTC midnight.
local function toMidnight(world: any): number
	return DAY - world:Time() % DAY
end

-- ============================== The cases ==============================

local ANN, BOB, CAT = 101, 102, 103

print("Two runs with PLAY AGAIN between them")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local ann = world:Join(match, ANN)
	world:Run(1)

	service.AddKills(ann, 40)
	world:Run(61)
	check(
		world:Value("Kills", "Daily", ANN) == 40,
		`the first flush wrote 40 (read {world:Value("Kills", "Daily", ANN)})`
	)
	service.AddKills(ann, 30)
	-- PLAY AGAIN before the next flush: the first run ended at 70.
	service.NewRun()
	world:Run(2)
	check(
		world:Value("Kills", "AllTime", ANN) == 70,
		`the ended run's 70 written at once (read {world:Value("Kills", "AllTime", ANN)})`
	)
	service.AddKills(ann, 50)
	world:Run(61)
	check(
		world:Value("Kills", "Weekly", ANN) == 70,
		`the second run's 50 never added to the first's (read {world:Value("Kills", "Weekly", ANN)})`
	)
	service.AddKills(ann, 40)
	world:Run(61)
	check(
		world:Value("Kills", "Daily", ANN) == 90,
		`the second run's 90 beats the first (read {world:Value("Kills", "Daily", ANN)})`
	)
	check(#match.Errors == 0, `no errors ({errorsOf(match)})`)
end

print("PLAY AGAIN while the first run's write is still under way, then the day ends")
do
	local world = World.new()
	world.TimeBase += toMidnight(world) - 120
	local match = world:Start(false)
	local service = match.Service
	local ann = world:Join(match, ANN)
	world:Run(1)

	world.Latency = 6
	service.AddKills(ann, 70)
	-- The interval's flush starts at 60 and writes for half a minute.
	world:Run(62)
	service.NewRun()
	service.AddKills(ann, 5)
	world:Run(40)
	world.Latency = 0.2
	check(
		world:Value("Kills", "AllTime", ANN) == 70,
		`the first run's 70 written (read {world:Value("Kills", "AllTime", ANN)})`
	)
	-- Past midnight now: the new day's board is empty, and the second run's own kills go on it.
	world:Run(60)
	service.AddKills(ann, 55)
	world:Run(61)
	check(
		world:Value("Kills", "Daily", ANN) == 60,
		`the second run's 60 is on the new day's board, not held back by the first run's 70 (read {world:Value(
			"Kills",
			"Daily",
			ANN
		)})`
	)
	check(world:Value("Kills", "AllTime", ANN) == 70, "the all-time board still holds the first run's 70")
	check(#match.Errors == 0, `no errors ({errorsOf(match)})`)
end

print("A player leaves while their flush is under way")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local bob = world:Join(match, BOB)
	world:Run(1)

	world.Latency = 4
	service.AddKills(bob, 10)
	service.ReachWave(bob, 3)
	world:Run(61)
	-- The flush read 10 kills a moment ago; five more land and Bob leaves.
	service.AddKills(bob, 5)
	service.ReachWave(bob, 4)
	world:Leave(match, BOB)
	-- The running flush is done by 90 and goes round again: before the next interval's at 120.
	world:Run(54)
	check(
		world:Value("Kills", "Daily", BOB) == 15,
		`all 15 kills written before the next interval (read {world:Value("Kills", "Daily", BOB)})`
	)
	check(world:Value("Wave", "Weekly", BOB) == 4, `wave 4 written (read {world:Value("Wave", "Weekly", BOB)})`)
	check(#match.Errors == 0, `no errors ({errorsOf(match)})`)
end

print("A day ends: the daily boards start again, all time's keeps the most")
do
	local world = World.new()
	world.TimeBase += toMidnight(world) - 300
	local lobby = world:Start(true)
	local match = world:Start(false)
	local cat = world:Join(match, CAT)
	world:Run(1)
	local daily = LeaderboardsCore.Index("Kills", "Daily")
	local dailyWaves = LeaderboardsCore.Index("Wave", "Daily")
	local allTime = LeaderboardsCore.Index("Kills", "AllTime")

	match.Service.AddKills(cat, 50)
	match.Service.ReachWave(cat, 7)
	world:Run(61 + LeaderboardsCore.COUNT * 15)
	local board = lobby.Boards[daily]
	check(board and board.UserIds[1] == CAT and board.Values[1] == 50, "Cat's 50 on the day's kills board")
	check(toMidnight(world) < 200, `still before midnight ({toMidnight(world)} s to go)`)

	world:Run(toMidnight(world) + 5)
	local bob = world:Join(match, BOB)
	world:Run(1)
	match.Service.AddKills(bob, 20)
	match.Service.ReachWave(bob, 5)
	world:Run(61 + LeaderboardsCore.COUNT * 15)
	board = lobby.Boards[daily]
	check(
		board and #board.UserIds == 1 and board.UserIds[1] == BOB and board.Values[1] == 20,
		"the new day's kills board holds only Bob's 20"
	)
	local waves = lobby.Boards[dailyWaves]
	check(waves and #waves.UserIds == 1 and waves.Values[1] == 5, "the new day's wave board holds only Bob's 5")
	local best = lobby.Boards[allTime]
	check(best and best.UserIds[1] == CAT and best.UserIds[2] == BOB, "all time's holds Cat's 50 over Bob's 20")
	check(#lobby.Errors == 0 and #match.Errors == 0, `no errors ({errorsOf(lobby)}; {errorsOf(match)})`)
end

print("A ban takes the #1 off every board, statue and crown, and what another server writes as they are kicked")
do
	local world = World.new()
	local lobby = world:Start(true)
	world:Join(lobby, ANN, 500, 40)
	world:Join(lobby, BOB, 200, 20)
	world:Run(LeaderboardsCore.COUNT * 15 + 5)
	local allTime = LeaderboardsCore.Index("Kills", "AllTime")
	check(lobby.Boards[allTime].UserIds[1] == ANN, "Ann is #1 of all time")
	-- #1 on both is drawn on the two side statues by each client: the server stands her on each board's plinth.
	check(lobby.Statues.Kills == ANN and lobby.Statues.Wave == ANN, "Ann stands on both side plinths")

	-- Ann is also in a match on another server (the lobby's copy of her is a stand-in for the console's side), which
	-- writes her run as the ban kicks her from it.
	local match = world:Start(false)
	local annInMatch = world:Join(match, ANN)
	world:Run(1)
	match.Service.AddKills(annInMatch, 900)

	local isGone
	lobby.Task.spawn(function()
		isGone = lobby.Service.ForgetUser(ANN)
	end)
	world:Leave(match, ANN)
	world:Run(5)
	check(isGone == true, "every board let her go")
	check(lobby.Boards[allTime].UserIds[1] == BOB, "Bob is #1 on what the lobby shows at once")
	world:Run(2)
	check(lobby.Statues.Kills == BOB and lobby.Statues.Wave == BOB, "Bob stands on the plinths at once")
	check(lobby.Uncrowned[ANN] == true, "Ann's crowns taken back")
	world:Run(200)
	local left = 0
	for _, stat in LeaderboardsCore.STATS do
		for _, period in LeaderboardsCore.PERIODS do
			if world.Data[`{LeaderboardsCore.StoreName(stat, period)}/User_{ANN}`] then
				left += 1
			end
		end
	end
	check(left == 0, `no board store holds Ann once the second pass ran, the match's write included ({left} left)`)
	world:Run(LeaderboardsCore.COUNT * 15 + 5)
	for index = 1, LeaderboardsCore.COUNT do
		local board = lobby.Boards[index]
		if board and table.find(board.UserIds, ANN) then check(false, `board {index} shows Ann again`) end
	end
	local health = lobby.Service.Health()
	check(
		health.Writes > 0 and health.WriteFailures == 0 and health.Reads > 0,
		`Health counts ({health.Writes} writes, {health.Reads} reads)`
	)
	check(#lobby.Errors == 0 and #match.Errors == 0, `no errors ({errorsOf(lobby)}; {errorsOf(match)})`)
end

print("Unboarded for good: their next joins, runs and records post nothing, until reboard")
do
	local world = World.new()
	local lobby = world:Start(true)
	world:Join(lobby, ANN, 500, 40)
	world:Join(lobby, BOB, 200, 20)
	world:Run(LeaderboardsCore.COUNT * 15 + 5)
	local allTime = LeaderboardsCore.Index("Kills", "AllTime")
	check(lobby.Boards[allTime].UserIds[1] == ANN, "Ann is #1 of all time")

	local isOff, why
	lobby.Task.spawn(function()
		isOff, why = lobby.Service.SetOffBoards(ANN, true)
	end)
	world:Run(5)
	check(isOff == true, `unboarded ({why})`)
	check(world.Saves[ANN] and world.Saves[ANN].IsOffBoards == true, "the flag is in her save")
	world:Leave(lobby, ANN)
	world:Run(200)

	-- She plays a run on another server, then comes back to a lobby with her records: nothing of hers is posted.
	local match = world:Start(false)
	local annInMatch = world:Join(match, ANN)
	world:Run(1)
	match.Service.AddKills(annInMatch, 900)
	world:Run(61)
	world:Leave(match, ANN)
	world:Run(5)
	world:Join(lobby, ANN, 900, 60)
	world:Run(LeaderboardsCore.COUNT * 15 + 65)
	local left = 0
	for _, stat in LeaderboardsCore.STATS do
		for _, period in LeaderboardsCore.PERIODS do
			if world.Data[`{LeaderboardsCore.StoreName(stat, period)}/User_{ANN}`] then
				left += 1
			end
		end
	end
	check(left == 0, `no board store holds Ann after a run and a load ({left} hold her)`)
	check(lobby.Boards[allTime].UserIds[1] == BOB, "Bob stays #1")

	local isOn
	lobby.Task.spawn(function()
		isOn = lobby.Service.SetOffBoards(ANN, false)
	end)
	world:Run(2)
	check(isOn == true and not world.Saves[ANN].IsOffBoards, "reboard cleared the flag")
	world:Leave(lobby, ANN)
	world:Run(5)
	world:Join(lobby, ANN, 900, 60)
	world:Run(LeaderboardsCore.COUNT * 15 + 65)
	check(
		world:Value("Kills", "AllTime", ANN) == 900,
		`back on from her next join (read {world:Value("Kills", "AllTime", ANN)})`
	)
	check(#lobby.Errors == 0 and #match.Errors == 0, `no errors ({errorsOf(lobby)}; {errorsOf(match)})`)
end

print("Something bought in the run: from then on it posts nothing, what came before stays")
do
	local world = World.new()
	local match = world:Start(false)
	local ann = world:Join(match, ANN)
	world:Run(1)
	match.Service.AddKills(ann, 60)
	match.Service.ReachWave(ann, 12)
	world:Run(61)
	check(
		world:Value("Kills", "AllTime", ANN) == 60,
		`the 60 before it posted (read {world:Value("Kills", "AllTime", ANN)})`
	)
	match.IsBought = true
	match.Service.AddKills(ann, 500)
	match.Service.ReachWave(ann, 30)
	world:Run(61)
	check(
		world:Value("Kills", "AllTime", ANN) == 60,
		`none of the 500 after it (read {world:Value("Kills", "AllTime", ANN)})`
	)
	check(world:Value("Wave", "AllTime", ANN) == 12, `the wave stays 12 (read {world:Value("Wave", "AllTime", ANN)})`)
	check(#match.Errors == 0, `no errors ({errorsOf(match)})`)
end

print("A budget too low puts the flush off, never drops it")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local cat = world:Join(match, CAT)
	world:Run(1)

	-- A run's kills are one write a period.
	world.Budget = #LeaderboardsCore.PERIODS - 1
	service.AddKills(cat, 25)
	world:Run(61)
	check(#world.Writes == 0, `nothing written past the budget ({#world.Writes} writes)`)
	world.Budget = 100
	world:Run(61)
	check(world:Value("Kills", "Daily", CAT) == 25, "the next flush wrote the 25")
end

print("An outage: one warning a minute a store, its failures counted, and what is owed written once it ends")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local cat = world:Join(match, CAT)
	world:Run(1)

	world.IsDown = true
	service.AddKills(cat, 12)
	world:Run(5 * 60 + 2)
	local store = LeaderboardsCore.StoreName("Kills", "Daily")
	local warned, counted = 0, false
	for _, line in match.Logs do
		if string.find(line, store, 1, true) then
			warned += 1
			if string.find(line, "more failed since the last warning") then counted = true end
		end
	end
	check(warned >= 4 and warned <= 6, `the day's kills store warned {warned} times in five minutes`)
	check(counted, "a warning counts the failures since the last")
	local health = service.Health()
	check(
		health.WriteFailures > 0 and health.LastError ~= nil,
		`Health saw it ({health.WriteFailures} failed: {health.LastError})`
	)
	world.IsDown = false
	world:Run(61)
	check(world:Value("Kills", "Daily", CAT) == 12, "the 12 written once it was back")
end

print("The boards switched off: a player who leaves keeps what they gathered until they are back on")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local cat = world:Join(match, CAT)
	world:Run(1)

	world.IsOn = false
	service.AddKills(cat, 8)
	world:Leave(match, CAT)
	world:Run(130)
	check(world:Value("Kills", "Daily", CAT) == nil, "nothing written while they are off")
	world.IsOn = true
	world:Run(61)
	check(world:Value("Kills", "Daily", CAT) == 8, "the 8 written once they are on")
end

print("The server closes with slow writes under way")
do
	local world = World.new()
	local match = world:Start(false)
	local service = match.Service
	local ann, bob = world:Join(match, ANN), world:Join(match, BOB)
	world:Run(1)

	world.Latency = 2
	service.AddKills(ann, 33)
	service.AddKills(bob, 44)
	service.ReachWave(bob, 9)
	local took = world:Shutdown(match)
	check(took > 6 and took < 19, `the close waited for the writes, {took} s`)
	check(world:Value("Kills", "Weekly", ANN) == 33 and world:Value("Kills", "Weekly", BOB) == 44, "both runs written")
	check(world:Value("Wave", "Daily", BOB) == 9, "Bob's wave written")

	world.Latency = 0.2
	local stuck = world:Start(false)
	local cat = world:Join(stuck, CAT)
	world:Run(1)
	world.Latency = 90
	stuck.Service.AddKills(cat, 1)
	local waited = world:Shutdown(stuck)
	check(waited >= 19 and waited <= 21, `a close whose writes hang waits {waited} s, the cap`)
end

print("A donation: on this lobby's boards at once, posted to every period, a second one adding to it, its #1 stood")
do
	local world = World.new()
	local lobby = world:Start(true)
	local ann = world:Join(lobby, ANN)
	local bob = world:Join(lobby, BOB)
	world:Run(LeaderboardsCore.COUNT * 15 + 5)
	local allTime = LeaderboardsCore.Index("Donations", "AllTime")
	local daily = LeaderboardsCore.Index("Donations", "Daily")
	check(lobby.Service.Donate(ann, 100) == true, "Ann's 100 granted")
	local shown = lobby.Boards[allTime]
	check(shown and shown.UserIds[1] == ANN and shown.Values[1] == 100, "on the all-time board at once, before a read")
	check(lobby.Boards[daily] and lobby.Boards[daily].Values[1] == 100, "and on the day's")
	local told = lobby.Donated[1]
	check(told and told.UserId == ANN and told.Robux == 100 and told.Total == 100, "everybody told who gave what")
	check(lobby.Donors[ANN] == 2 and lobby.Donors[BOB] == nil, "everybody told Ann wears the second tier's bill")
	world:Run(5)
	check(
		world:Value("Donations", "AllTime", ANN) == 100,
		`posted all time (read {world:Value("Donations", "AllTime", ANN)})`
	)
	check(world:Value("Donations", "Weekly", ANN) == 100, "posted the week's")
	check(world:Value("Donations", "Daily", ANN) == 100, "posted the day's")
	lobby.Service.Donate(bob, 50)
	lobby.Service.Donate(ann, 10)
	world:Run(5)
	check(
		world:Value("Donations", "AllTime", ANN) == 110,
		`a second adds to the first (read {world:Value("Donations", "AllTime", ANN)})`
	)
	local board = lobby.Boards[allTime]
	check(board.UserIds[1] == ANN and board.UserIds[2] == BOB, "Ann's 110 over Bob's 50")
	check(lobby.Donors[ANN] == 2 and lobby.Donors[BOB] == 1, "Bob's 50 wears the first tier's bill")
	-- A read comes round and the store agrees: nothing moves back.
	world:Run(LeaderboardsCore.COUNT * 15 + 5)
	board = lobby.Boards[allTime]
	check(board.Values[1] == 110 and board.Values[2] == 50, "the reads keep them")
	check(lobby.Statues.Donations == ANN, "Ann stands on the donor's plinth")
	local function shadesOf(userId: number): number
		local save = lobby.Profiles[userId].Equipment
		return if save and save.CosmeticsOwned and save.CosmeticsOwned[SHADES] then save.Given else 0
	end
	check(shadesOf(ANN) == 1, `Ann got the Donor Shades once over two donations (given {shadesOf(ANN)} times)`)
	check(shadesOf(BOB) == 1, "Bob's first donation gave them too")
	check(#lobby.Errors == 0, `no errors ({errorsOf(lobby)})`)
end

print("A donor from before the Donor Shades gets them as they load; somebody who never gave does not")
do
	local world = World.new()
	local lobby = world:Start(true)
	world:Join(lobby, BOB)
	local ann = { UserId = ANN, Name = "Ann", Parent = true }
	lobby.Players[ANN] = ann
	lobby.Profiles[ANN] = { Records = {}, Donations = { Robux = 1000, Week = 0, WeekRobux = 0, Day = 0, DayRobux = 0 } }
	lobby.Task.spawn(lobby.Service.OnDataLoaded, ann)
	world:Run(1)
	local save = lobby.Profiles[ANN].Equipment
	check(
		save and save.CosmeticsOwned and save.CosmeticsOwned[SHADES] and save.Given == 1,
		"Ann, who gave before, has them"
	)
	lobby.Task.spawn(lobby.Service.OnDataLoaded, ann)
	world:Run(1)
	check(lobby.Profiles[ANN].Equipment.Given == 1, "and is not given them again on her next load")
	check(lobby.Profiles[BOB].Equipment == nil, "Bob, who never gave, has none")
	check(#lobby.Errors == 0, `no errors ({errorsOf(lobby)})`)
end

print("Home from a run that made them #1 on both: the kills' crown, the wave's and the grand one come together")
do
	local worst = 0
	for turn = 0, 8 do
		local world = World.new()
		local lobby = world:Start(true)
		world:Join(lobby, BOB)
		-- Wherever the lobby's reading has got to as they come home.
		world:Run(20 + turn * 15)
		local match = world:Start()
		local ann = world:Join(match, ANN)
		world:Run(5)
		match.Service.AddKills(ann, 500)
		match.Service.ReachWave(ann, 12)
		world:Leave(match, ANN)
		world:Run(8)
		world:Join(lobby, ANN)
		world:Run(LeaderboardsCore.COUNT * 15 + 5)
		local kills, wave = (lobby.Crowned.Kills or {})[ANN], (lobby.Crowned.Wave or {})[ANN]
		local both = (lobby.Crowned.Both or {})[ANN]
		if not kills or not wave or not both then
			check(false, `a crown never came (kills {kills}, wave {wave}, both {both})`)
			continue
		end
		worst = math.max(worst, math.abs(kills - wave), both - math.min(kills, wave))
	end
	check(worst < 2, `{worst} s apart at most`)
end

if failures > 0 then
	print(`{failures} FAILED`)
	process.exit(1)
end
print("all passed")
