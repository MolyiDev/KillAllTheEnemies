"""Who played the live game, and what each did: read from their saves (TProfile.Visits, VisitsCore), written to nothing.

    python3 tools/visits.py                    # everybody whose save was written in the last 24 hours, newest first
    python3 tools/visits.py --hours 3          # ... in the last 3
    python3 tools/visits.py azi1rx viet4one    # these, whenever they last played
    python3 tools/visits.py --count 5 azi1rx   # their last 5 visits (3 if left out)
    python3 tools/visits.py --test             # the test game's players

Needs the Lobby place open in Studio (the test copy's for --test), in edit: a data store answers only in its own game.
Somebody playing now is read too, as they stood at their save's last write (up to about 4 minutes ago)."""
import argparse
import json
import os
import sys
import time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from studio_mcp import Studio, lua_string

LOBBY = {"live": 105859632802526, "test": 98738088429658}
UNIVERSE = {"live": 10768635421, "test": 10793605229}
# A list of keys does not say when each was written, so every save is read to find who played lately: 2,400 of them are
# about 7 minutes (name the players instead). Each call to Roblox is tried again when it is refused, and what stops the
# read is told: one refused list once left this waiting for ever (2026-12-30).
CODE = """
if game.GameId ~= %(universe)d then error("this Studio is not in the game asked for") end
local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VisitsCore = require(game:GetService("ReplicatedStorage").GlobalShared.Core.VisitsCore)
local store = DataStoreService:GetDataStore("KillAllTheMonsters_Live")
local asked = HttpService:JSONDecode(%(names)s)
local now = os.time()
local since = (now - %(seconds)d) * 1000
-- The live servers' loads and saves come out of the same allowance: twelve reads at once had 80 a second, and Roblox
-- refused some (2026-12-28). Three are about 9 a second.
local READERS = 3
local PAUSE = 0.1
local TRIES = 5
-- Requests left to this Studio under which it waits, a moment only: the count can stand still for good (at 49, two saves
-- from the end, 2026-12-30), and one asked for too soon is refused and tried again.
local LEAST_READS, LEAST_LISTS = 20, 5
local MOST_WAIT = 5
-- One read at a time: a newer one stops this at its next save.
local job = { Stage = "listing", Keys = 0, Read = 0, Found = {}, Problems = {} }
_G.VisitsJob = job

local function try(request, least, ask)
	local answer
	for attempt = 1, TRIES do
		local from = os.clock()
		while DataStoreService:GetRequestBudgetForRequestType(request) < least and os.clock() - from < MOST_WAIT do
			task.wait(1)
		end
		answer = table.pack(pcall(ask))
		if answer[1] then break end
		task.wait(attempt * 2)
	end
	return table.unpack(answer, 1, answer.n)
end

local function read(userId, name, isAsked)
	local ok, value, info = try(Enum.DataStoreRequestType.GetAsync, LEAST_READS, function()
		return store:GetAsync(`User_{userId}`)
	end)
	if not ok then
		table.insert(job.Problems, `{name or userId}: {value}`)
		return
	end
	if not value or not info then
		if isAsked then table.insert(job.Problems, `{name} has no save`) end
		return
	end
	if not isAsked and info.UpdatedTime < since then return end
	if not name then
		local isNamed, answer = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		name = if isNamed then answer else `user {userId}`
	end
	local stays = value.data and value.data.Visits
	table.insert(job.Found, {
		Name = name,
		At = info.UpdatedTime,
		Ago = VisitsCore.Clock(now - info.UpdatedTime / 1000),
		IsNew = info.CreatedTime >= since and #asked == 0,
		Text = if stays and #stays > 0
			then VisitsCore.Describe(stays, %(count)d, now)
			else "  no visits kept (they last played before the game kept any)",
	})
end

local function listed()
	local ids = {}
	local lists = Enum.DataStoreRequestType.StandardList
	local ok, pages = try(lists, LEAST_LISTS, function()
		return store:ListKeysAsync("User_", 100)
	end)
	if not ok then error(pages, 0) end
	while true do
		for _, key in pages:GetCurrentPage() do
			local userId = tonumber(string.match(key.KeyName, "^User_(%%d+)$"))
			if userId then table.insert(ids, userId) end
		end
		job.Keys = #ids
		if pages.IsFinished then return ids end
		local isNext, why = try(lists, LEAST_LISTS, function()
			pages:AdvanceToNextPageAsync()
		end)
		if not isNext then error(why, 0) end
	end
end

local function run()
	local todo = {}
	if #asked > 0 then
		for _, name in asked do
			local ok, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
			if ok then
				table.insert(todo, { userId, name })
			else
				table.insert(job.Problems, `nobody on Roblox is called {name}`)
			end
		end
	else
		for _, userId in listed() do
			table.insert(todo, { userId })
		end
	end
	job.Keys = #todo
	job.Stage = "reading"

	local at, going = 0, READERS
	for _ = 1, READERS do
		task.spawn(function()
			while at < #todo and _G.VisitsJob == job do
				at += 1
				local one = todo[at]
				local ok, why = pcall(read, one[1], one[2], #asked > 0)
				if not ok then table.insert(job.Problems, `{one[2] or one[1]}: {why}`) end
				job.Read += 1
				task.wait(PAUSE)
			end
			going -= 1
		end)
	end
	while going > 0 do
		task.wait(0.2)
	end
end

task.spawn(function()
	local ok, why = pcall(run)
	if not ok then table.insert(job.Problems, `the read stopped: {why}`) end
	job.Stage = "done"
end)
"""
# What was found from the `at`-th player on, as many as fit: an answer of Studio's is cut past some 100 KB.
TAKE = """
local job = _G.VisitsJob
local found, size = {}, 0
for index = %d, #job.Found do
	if size > 40000 then break end
	table.insert(found, job.Found[index])
	size += #job.Found[index].Text
end
return { Stage = job.Stage, Keys = job.Keys, Read = job.Read, All = #job.Found, Found = found, Problems = job.Problems }
"""
# With nothing read for this long, it is not coming.
STUCK_SECONDS = 120


def gather(studio, found, problems):
    """Every player found so far goes into `found` as it comes, so a Studio that closes loses nothing already read."""
    moved, before, told = time.time(), None, 0
    while True:
        job = studio.luau(TAKE % (len(found) + 1), "Edit")
        found += job["Found"]
        problems[:] = job["Problems"]
        if job["Stage"] == "done" and len(found) >= job["All"]:
            return
        now = time.time()
        state = (job["Stage"], job["Keys"], job["Read"], len(found))
        if state != before:
            moved, before = now, state
        elif now - moved > STUCK_SECONDS:
            raise SystemExit(f"nothing read for {STUCK_SECONDS} s")
        if now - told > 15:
            told = now
            print(f"{job['Stage']}: {job['Read']} of {job['Keys']} saves, {job['All']} players found", file=sys.stderr, flush=True)
        if not job["Found"]:
            time.sleep(1)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="usernames; none for everybody lately")
    parser.add_argument("--hours", type=float, default=24)
    parser.add_argument("--count", type=int, default=3, help="visits of each, the newest")
    parser.add_argument("--test", action="store_true")
    options = parser.parse_args()
    game = "test" if options.test else "live"

    found, problems, cut = [], [], None
    studio = Studio(LOBBY[game])
    try:
        studio.luau(CODE % {
            "universe": UNIVERSE[game],
            "names": lua_string(json.dumps(options.names)),
            "seconds": round(options.hours * 3600),
            "count": max(options.count, 1),
        }, "Edit")
        gather(studio, found, problems)
        studio.close()
    except (SystemExit, KeyboardInterrupt, OSError, ValueError) as reason:
        cut = str(reason) or type(reason).__name__

    blocks = [
        f"{one['Name']} (saved {one['Ago']} ago{', first time' if one['IsNew'] else ''})\n{one['Text']}"
        for one in sorted(found, key=lambda one: -one["At"])
    ]
    print("\n\n".join((blocks or ["Nobody."]) + [f"! {problem}" for problem in problems]))
    if cut:
        sys.exit(f"CUT SHORT, not everybody is above: {cut}")


if __name__ == "__main__":
    main()
