-- Who has used a console command this run: their kills and wave never reach the leaderboards, and the run writes no
-- record, trophy or NEW BEST (the lobby posts its all-time boards from the records). `imacheater` lets a player through
-- anyway, to try the boards with a big score; it lasts until they say so again or leave this server.
local runCheats = {}

local marked: { [number]: true } = {}
local allowed: { [number]: true } = {}

-- `player` has used a command: this run no longer counts for them, unless they asked for it to.
function runCheats.Mark(player: Player)
	if allowed[player.UserId] then return end
	marked[player.UserId] = true
end

-- Whether `player`'s run is kept off the leaderboards and the records.
function runCheats.IsMarked(player: Player): boolean
	return marked[player.UserId] == true
end

-- `imacheater`: on, `player`'s runs count whatever commands they use, this one included; off, this run no longer does
-- (it had commands let through). Returns whether it is now on.
function runCheats.Toggle(player: Player): boolean
	local userId = player.UserId
	if allowed[userId] then
		allowed[userId] = nil
		marked[userId] = true
		return false
	end

	allowed[userId] = true
	marked[userId] = nil
	return true
end

-- A new run: nobody has used a command in it yet.
function runCheats.ClearRun()
	table.clear(marked)
end

function runCheats.Forget(player: Player)
	marked[player.UserId] = nil
	allowed[player.UserId] = nil
end

return runCheats
