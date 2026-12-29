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
# A list of keys does not say when each was written, so every save is read to find who played lately: fine for hundreds
# of players, slow for thousands (name them instead).
CODE = """
if game.GameId ~= %(universe)d then error("this Studio is not in the game asked for") end
local Players = game:GetService("Players")
local HttpService = game:GetService("HttpService")
local VisitsCore = require(game:GetService("ReplicatedStorage").GlobalShared.Core.VisitsCore)
local store = game:GetService("DataStoreService"):GetDataStore("KillAllTheMonsters_Live")
local asked = HttpService:JSONDecode(%(names)s)
local since = (os.time() - %(seconds)d) * 1000
local now = os.time()
local found, problems = {}, {}
local PAUSE = 0.1

local function read(userId, name, isAsked)
	local ok, value, info = pcall(store.GetAsync, store, `User_{userId}`)
	if not ok then
		table.insert(problems, `{name or userId}: {value}`)
		return
	end
	if not value or not info then
		if isAsked then table.insert(problems, `{name} has no save`) end
		return
	end
	if not isAsked and info.UpdatedTime < since then return end
	if not name then
		local isNamed, answer = pcall(Players.GetNameFromUserIdAsync, Players, userId)
		name = if isNamed then answer else `user {userId}`
	end
	local stays = value.data and value.data.Visits
	table.insert(found, {
		Name = name,
		At = info.UpdatedTime,
		IsNew = info.CreatedTime >= since,
		Text = if stays and #stays > 0
			then VisitsCore.Describe(stays, %(count)d, now)
			else "  no visits kept (they last played before the game kept any)",
	})
end

_G.VisitsText = nil
task.spawn(function()
if #asked > 0 then
	for _, name in asked do
		local ok, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
		if ok then read(userId, name, true) else table.insert(problems, `nobody on Roblox is called {name}`) end
	end
else
	local ids = {}
	local pages = store:ListKeysAsync("User_", 100)
	while true do
		for _, key in pages:GetCurrentPage() do
			local userId = tonumber(string.match(key.KeyName, "^User_(%%d+)$"))
			if userId then table.insert(ids, userId) end
		end
		if pages.IsFinished then break end
		pages:AdvanceToNextPageAsync()
	end
	-- The live servers' loads and saves come out of the same allowance: twelve reads at once had 80 a second, and Roblox
	-- refused some (2026-12-28).
	for _, userId in ids do
		read(userId, nil, false)
		task.wait(PAUSE)
	end
end
table.sort(found, function(a, b)
	return a.At > b.At
end)
local out = {}
for _, one in found do
	local new = if one.IsNew and #asked == 0 then ", first time" else ""
	table.insert(out, `{one.Name} (saved {VisitsCore.Clock(now - one.At / 1000)} ago{new})\\n{one.Text}`)
end
if #found == 0 then table.insert(out, "Nobody.") end
for _, problem in problems do
	table.insert(out, `! {problem}`)
end
_G.VisitsText = table.concat(out, "\\n\\n")
end)
"""
# An answer of Studio's is cut past some 100 KB: a busy day is longer.
PIECE = 40000


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("names", nargs="*", help="usernames; none for everybody lately")
    parser.add_argument("--hours", type=float, default=24)
    parser.add_argument("--count", type=int, default=3, help="visits of each, the newest")
    parser.add_argument("--test", action="store_true")
    options = parser.parse_args()
    game = "test" if options.test else "live"

    studio = Studio(LOBBY[game])
    try:
        studio.luau(CODE % {
            "universe": UNIVERSE[game],
            "names": lua_string(json.dumps(options.names)),
            "seconds": round(options.hours * 3600),
            "count": max(options.count, 1),
        }, "Edit")
        # It reads on in Studio by itself: a thousand saves outlast one call.
        while (size := int(studio.luau("return tostring(if _G.VisitsText then #_G.VisitsText else -1)", "Edit"))) < 0:
            time.sleep(2)
        text = b"".join(
            bytes.fromhex(studio.luau(
                f'return (string.gsub(string.sub(_G.VisitsText, {at + 1}, {at + PIECE}), ".", '
                f'function(c) return string.format("%02x", string.byte(c)) end))', "Edit"))
            for at in range(0, size, PIECE))
        print(text.decode(errors="replace"))
    finally:
        studio.close()


if __name__ == "__main__":
    main()
