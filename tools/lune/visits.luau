-- Headless check of what a save keeps of a player's visits (VisitsCore): why somebody left, that no amount of playing
-- takes the list past its limit, and that every screen the pad knows has a name in it. How the service fills it is
-- tools/lune/analytics.luau's.
-- Run from the repo root:
--   lune run tools/lune/visits.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local serde = require("@lune/serde")

local ROOT = process.args[1]
local H = require("./harness")(ROOT)
local VisitsCore = H.require("ReplicatedStorage/GlobalShared/Core/VisitsCore")
local Limits = VisitsCore.Limits
-- What a DataStore key holds (create.roblox.com, data store limits, read 2026-12-25).
local KEY_CHARS = 4_194_304

local failures = 0
local function check(isRight: boolean, what: string)
	print(if isRight then "  ok    " else "  WRONG ", what)
	if not isRight then
		failures += 1
	end
end

local function lengthOf(value: any): number
	return #serde.encode("json", value)
end

print("\nWhy somebody left")
local function causeOf(changes: { [string]: any }): string
	local facts: { [string]: any } = { IsKicked = false, IsLoaded = true, SilentSeconds = 4, IdleSeconds = 2 }
	facts.IsDowned, facts.Fps, facts.PingMs = false, 60, 80
	for key, value in changes do
		facts[key] = value
	end
	return VisitsCore.CauseOf(facts)
end
for _, case in
	{
		{ "Playing", {} },
		{ "InScreen", { Screen = "Shop" } },
		{ "Lag", { Fps = 9, Screen = "Shop" } },
		{ "Lag", { PingMs = 900 } },
		{ "AfterLosing", { LostSeconds = 10, Screen = "Results" } },
		{ "InScreen", { LostSeconds = 300, Screen = "Results" } },
		{ "Downed", { IsDowned = true, Fps = 9 } },
		{ "Idle", { IdleSeconds = 90, LostSeconds = 10 } },
		{ "Downed", { IdleSeconds = 90, IsDowned = true } },
		{ "WentSilent", { SilentSeconds = 40 } },
		{ "StillLoading", { IsLoaded = false, SilentSeconds = 40 } },
		{ "SentOn", { SentSeconds = 6, IsLoaded = false } },
		{ "StuckTeleport", { SentSeconds = 25, IsLoaded = false } },
		{ "Playing", { SentSeconds = 500 } },
		{ "Kicked", { IsKicked = true, SentSeconds = 6 } },
	} :: { any }
do
	local cause = causeOf(case[2])
	check(cause == case[1], `{serde.encode("json", case[2])}: {cause}`)
end

print("\nThe longest visits there can be")
-- Every stay full, every line as long as one may be, sent on from each to the next for ever.
local stays = {}
local at = 1_800_000_000
local longest, longestStay, most = 0, 0, 0
for round = 1, 400 do
	local stay = { At = at, Place = "Tutorial", Seconds = 1200, Log = {}, Device = "Computer 65535x65535" }
	for line = 1, 300 do
		VisitsCore.Add(stay, line * 60, string.rep("W", 200))
	end
	stay.LoadSeconds = 99999
	stay.VisitAt, stay.PlayedBefore = at, 9_999_999
	for wave = 1, 300 do
		stay.Fps = VisitsCore.AddFps(stay.Fps, wave, 999)
	end
	stay.End = if round % 4 == 0 then "StuckTeleport" else "SentOn"
	stay.Last = string.rep("last words, ", 14)
	at += 1215
	table.insert(stays, stay)
	stays = VisitsCore.Trim(stays, lengthOf)
	longest = math.max(longest, lengthOf(stays))
	longestStay = math.max(longestStay, lengthOf(stay))
	most = math.max(most, #stays)
end
check(longest <= Limits.MAX_CHARS, `400 full stays: never over {longest} characters of {Limits.MAX_CHARS}`)
check(
	longestStay * 3 < Limits.MAX_CHARS,
	`one full stay is {longestStay}: at least {Limits.MAX_CHARS // longestStay} always fit`
)
check(longest / KEY_CHARS < 0.01, string.format("%.2f%% of what a save may be", longest / KEY_CHARS * 100))
check(stays[#stays].At == at - 1215, "the newest is the one kept")
check(
	#stays[1].Log == Limits.MAX_LINES and stays[1].Skipped == 300 - Limits.MAX_LINES,
	"and says how many lines it let go"
)

print("\nShort visits")
stays, at = {}, 1_800_000_000
for _ = 1, 50 do
	for part = 1, 3 do
		table.insert(
			stays,
			{ At = at, Place = "Lobby", Seconds = 60, Log = {}, End = if part < 3 then "SentOn" else "Playing" }
		)
		at += 75
	end
	stays = VisitsCore.Trim(stays, lengthOf)
	at += 9000
end
check(#stays == Limits.MAX_VISITS * 3, `the last {Limits.MAX_VISITS} visits whole: {#stays} stays`)
check(#VisitsCore.Trim({}, lengthOf) == 0, "none from none")

print("\nThe frame rate by wave")
local rates: string? = nil
for wave = 1, 400 do
	rates = VisitsCore.AddFps(rates, wave, 57.6)
	if #(rates :: string) > Limits.FPS_CHARS or not string.match(rates :: string, "^%d+:58") then
		check(false, `wave {wave}: {rates}`)
		break
	end
end
check(string.sub(rates :: string, -7) == " 400:58", `400 waves are {#(rates :: string)} characters, the newest kept`)
check(VisitsCore.AddFps("1:60 2:58", 1, 30) == "1:60 2:58 / 1:30", "a run after another is told apart")

print("\nWords no DataStore takes")
local line = VisitsCore.Line(3725, `Opened \u{1F480} {string.rep("é", 90)}`)
check(utf8.len(line) ~= nil and #line <= Limits.LINE_CHARS, line)

print("\nEvery screen has a name")
local named: { [string]: boolean } = {}
for _, name in VisitsCore.SCREENS do
	check(not named[name], name)
	named[name] = true
end
check(#VisitsCore.SCREENS <= 255, `{#VisitsCore.SCREENS} of the 255 a byte tells apart`)
local seen: { [string]: boolean } = {}
local function scan(dir: string)
	for _, entry in fs.readDir(dir) do
		local path = `{dir}/{entry}`
		if fs.isDir(path) then
			scan(path)
			continue
		end
		if string.sub(entry, -5) ~= ".luau" then continue end
		local source = fs.readFile(path)
		local from = 1
		while true do
			local _, start = string.find(source, "\n\tGamepadController%.Screen%(%{", from)
			if not start then break end
			local stop = string.find(source, "\n\t}%)", start) :: number
			local spec = string.sub(source, start, stop)
			from = stop
			-- The spec's own fields sit two tabs in; Bench's Name is one deeper.
			local name = string.match(spec, '\n\t\tName = "(%w+)"') or string.match(spec, '\n\t\tGui = "(%w+)"')
			if name then seen[name] = true end
			check(name ~= nil and named[name] == true, `{string.sub(path, #ROOT + 2)}: {name or "no Name and no Gui"}`)
		end
	end
end
for _, dir in { "Game", "Lobby", "Global" } do
	scan(`{ROOT}/src/{dir}/Client`)
end
for name in named do
	if not seen[name] then check(false, `{name} is no screen's name`) end
end

print("\nHow it reads")
print(VisitsCore.Describe({
	{
		At = at,
		Place = "Lobby",
		Seconds = 41,
		Log = { "0:12 LobbyLoaded", "0:15 Sent to the tutorial" },
		Device = "Phone 844x390",
		End = "StuckTeleport",
		Last = "26 s after a teleport set off",
	},
}, 3, at + 600))

print(if failures == 0 then "\nAll right." else `\n{failures} WRONG.`)
process.exit(if failures == 0 then 0 else 1)
