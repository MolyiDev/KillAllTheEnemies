-- Who has used a console command this run: their kills and wave never reach the leaderboards, and the run writes no
-- record, trophy or NEW BEST (the lobby posts its all-time boards from the records). Achievements and the analytics ask
-- here too. `imacheater` lets a player through anyway, in all of it, to try them with commands; it lasts until they say so
-- again or leave this server.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)

local runCheats = {}

-- (player) as a command takes them off all of it, once until the next run: GlobalCommandsService tells them.
runCheats.OnMarked = Signal.new()

local marked: { [number]: true } = {}
local allowed: { [number]: true } = {}
-- Who has used a command on this server, until they leave, and who has in this run, gone since or not: what the
-- analytics leave out (AnalyticsEventsService).
local used: { [number]: true } = {}
local touched: { [number]: true } = {}
-- Whose body went where none can this run (bodyWatch): off the boards and the records as `marked`, and nothing else, as
-- no command was used.
local aside: { [number]: true } = {}

-- `player` has used a command: this run no longer counts for them, unless they asked for it to.
function runCheats.Mark(player: Player)
	local userId = player.UserId
	if allowed[userId] then return end
	used[userId] = true
	touched[userId] = true
	if marked[userId] then return end
	marked[userId] = true
	runCheats.OnMarked:Fire(player)
end

-- `player`'s run no longer counts for them, for something other than a command. False when it was so already, or they
-- are let through.
function runCheats.SetAside(player: Player): boolean
	local userId = player.UserId
	if allowed[userId] or aside[userId] then return false end
	aside[userId] = true
	return true
end

-- Whether `player`'s run is kept off the leaderboards and the records.
function runCheats.IsMarked(player: Player): boolean
	return marked[player.UserId] == true or aside[player.UserId] == true
end

-- Whether `player` has used a command on this server without being let through.
function runCheats.HasUsedCommand(player: Player): boolean
	return used[player.UserId] == true
end

-- Whether anybody has used a command in this run: it is not the run the squad would have had.
function runCheats.IsRunTouched(): boolean
	return next(touched) ~= nil
end

-- `imacheater`: on, `player`'s runs count whatever commands they use or have used, this one included; off, this run no
-- longer does (it had commands let through). Returns whether it is now on.
function runCheats.Toggle(player: Player): boolean
	local userId = player.UserId
	if allowed[userId] then
		allowed[userId] = nil
		runCheats.Mark(player)
		return false
	end

	allowed[userId] = true
	marked[userId] = nil
	aside[userId] = nil
	used[userId] = nil
	touched[userId] = nil
	return true
end

-- A new run: nobody has used a command in it yet, nor been set aside.
function runCheats.ClearRun()
	table.clear(marked)
	table.clear(touched)
	table.clear(aside)
end

-- Gone from the server. Set aside, they stay so if they come back into the same run.
function runCheats.Forget(player: Player)
	marked[player.UserId] = nil
	allowed[player.UserId] = nil
	used[player.UserId] = nil
end

return runCheats
