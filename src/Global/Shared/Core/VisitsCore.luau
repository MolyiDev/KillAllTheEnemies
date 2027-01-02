-- A player's visits as their save keeps them (TProfile.Visits, VisitsService): one stay a server, with what they did
-- there and how it ended. Pure: what a stay may hold, how the list is kept small, why somebody left, and the words the
-- console's `visits` and `tools/visits.py` print.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TProfile = require(ReplicatedStorage.Types.TProfile)

type TStay = TProfile.TStay

-- What is known of a player as they leave.
export type TFacts = {
	IsKicked: boolean,
	-- Seconds since a teleport of theirs set off; nil for none on its way.
	SentSeconds: number?,
	-- Their loading screen is off the world.
	IsLoaded: boolean,
	-- Seconds since their client was last heard; nil when it never was.
	SilentSeconds: number?,
	IdleSeconds: number,
	IsDowned: boolean,
	-- Seconds since their squad fell; nil when it has not.
	LostSeconds: number?,
	-- Nil until their client has said.
	Fps: number?,
	PingMs: number?,
	-- The screen they had open (SCREENS).
	Screen: string?,
}

local VisitsCore = {}

-- How often a client says how it is doing, in seconds.
VisitsCore.PULSE_SECONDS = 10

-- A client's device, by the number it sends (0 for none of these).
VisitsCore.DEVICES = table.freeze({ "Phone", "Tablet", "Computer", "Console", "VR" })

-- Every screen by the name its GamepadController.Screen has (Name, else Gui): a client sends its place in this list, so
-- nothing it makes up is ever kept. From the bottom up: of several open, the last here is the one in front. A new screen
-- joins it (`tools/lune/visits.luau` fails on one left out); past 255 the number no longer fits.
VisitsCore.SCREENS = table.freeze({
	"Squad",
	"Results",
	"Extracted",
	"LastRun",
	"SharePhoto",
	"Queue",
	"Party",
	"Weapons",
	"Classes",
	"Index",
	"Orders",
	"AchievementPrize",
	"LevelRewards",
	"LevelPrize",
	"Daily",
	"DailyPrize",
	"Codes",
	"FreeRewards",
	"Mutation",
	"Boxes",
	"BlackMarket",
	"Donate",
	"Comeback",
	"Shop",
	"Settings",
	"SettingsReset",
	"Invite",
	"Invitation",
	"Offer",
	"GiftList",
	"TryTrial",
	"TrialOver",
	"Receipt",
	"Admin",
	"SaveNotice",
	"LessonSkip",
})

-- What the list may grow to. MAX_CHARS is its length as JSON, what a DataStore counts: about 1% of the 4,194,304 a key
-- holds, and the oldest stays go first.
VisitsCore.Limits = table.freeze({
	MAX_VISITS = 10,
	MAX_CHARS = 40_000,
	-- A stay's lines: the first KEPT_FIRST and the newest of the rest.
	MAX_LINES = 60,
	KEPT_FIRST = 15,
	LINE_CHARS = 80,
	-- A stay's frame rates: some 60 waves, the newest.
	FPS_CHARS = 400,
	-- A stay begun within this of the last one's end, by a player sent on, is the same visit.
	GAP_SECONDS = 180,
})

local Causes = table.freeze({
	-- A teleport takes a few seconds to take somebody; still here after STUCK it is hanging, and past OVER it is no
	-- longer why they left.
	SENT_STUCK_SECONDS = 20,
	SENT_OVER_SECONDS = 120,
	-- Two pulses and a half missed.
	SILENT_SECONDS = 25,
	IDLE_SECONDS = 60,
	LOST_SECONDS = 60,
	LAG_FPS = 15,
	LAG_PING_MS = 400,
})

-- Why somebody left, as far as it shows: one word, the first that fits.
--   SentOn          a teleport took them: no drop
--   Kicked          by the game (a restart, a save that would not load) or by Roblox
--   StuckTeleport   waiting on a teleport that never took them
--   StillLoading    before their loading screen lifted
--   WentSilent      their game stopped answering first: a crash, a lost connection, or the app put away
--   Downed          on the floor in a run
--   Idle            nothing pressed for a minute
--   AfterLosing     within a minute of their squad falling
--   Lag             under 15 FPS or over 400 ms
--   InScreen        with a screen open (which one is told beside it)
--   Playing         none of these
function VisitsCore.CauseOf(facts: TFacts): string
	if facts.IsKicked then return "Kicked" end
	local sent = facts.SentSeconds
	if sent and sent < Causes.SENT_STUCK_SECONDS then return "SentOn" end
	if sent and sent < Causes.SENT_OVER_SECONDS then return "StuckTeleport" end
	if not facts.IsLoaded then return "StillLoading" end
	local silent = facts.SilentSeconds
	if silent and silent >= Causes.SILENT_SECONDS then return "WentSilent" end
	-- Before Idle: on the floor there is little to press.
	if facts.IsDowned then return "Downed" end
	if facts.IdleSeconds >= Causes.IDLE_SECONDS then return "Idle" end
	local lost = facts.LostSeconds
	if lost and lost < Causes.LOST_SECONDS then return "AfterLosing" end
	local fps, ping = facts.Fps, facts.PingMs
	if (fps and fps < Causes.LAG_FPS) or (ping and ping > Causes.LAG_PING_MS) then return "Lag" end
	return if facts.Screen then "InScreen" else "Playing"
end

-- Seconds as a stay's lines say them: "0:07", "12:30", "1:02:05".
function VisitsCore.Clock(seconds: number): string
	local whole = math.max(math.floor(seconds), 0)
	local hours, minutes = whole // 3600, whole // 60 % 60
	if hours > 0 then return string.format("%d:%02d:%02d", hours, minutes, whole % 60) end
	return string.format("%d:%02d", minutes, whole % 60)
end

-- `text` as a line of a stay, `seconds` into it. Bytes past LINE_CHARS go; a name cut inside a letter would leave a
-- string no DataStore takes, so what is not plain ASCII is a "?".
function VisitsCore.Line(seconds: number, text: string): string
	local plain = string.gsub(text, "[^\32-\126]+", "?")
	return string.sub(`{VisitsCore.Clock(seconds)} {plain}`, 1, VisitsCore.Limits.LINE_CHARS)
end

-- Adds a line to `stay`, one from its middle let go when it is full. Returns the line's place in Log.
function VisitsCore.Add(stay: TStay, seconds: number, text: string): number
	local log = stay.Log
	if #log >= VisitsCore.Limits.MAX_LINES then
		table.remove(log, VisitsCore.Limits.KEPT_FIRST + 1)
		stay.Skipped = (stay.Skipped or 0) + 1
	end
	table.insert(log, VisitsCore.Line(seconds, text))
	return #log
end

-- `rates` (TStay.Fps) with wave `wave` of a run played at `fps`, the oldest let go once it is full. A wave no later than
-- the last one there is another run's.
function VisitsCore.AddFps(rates: string?, wave: number, fps: number): string
	local one = `{wave}:{math.floor(fps + 0.5)}`
	if not rates then return one end
	local last = tonumber(string.match(rates, "(%d+):%d+$")) or 0
	local text = `{rates}{if wave <= last then " / " else " "}{one}`
	local over = #text - VisitsCore.Limits.FPS_CHARS
	if over <= 0 then return text end
	-- Whole waves go, never half a number.
	return string.sub(text, (string.find(text, " %d", over) or 0) + 1)
end

-- Whether `stay` goes on with the visit `before` was part of.
function VisitsCore.IsSameVisit(before: TStay, stay: TStay): boolean
	return before.End == "SentOn" and stay.At - (before.At + before.Seconds) <= VisitsCore.Limits.GAP_SECONDS
end

-- Seconds played of the visit `stay` is part of, `seconds` into the stay. The AFK world's are none: nobody plays there.
function VisitsCore.PlayedBy(stay: TStay, seconds: number): number
	return (stay.PlayedBefore or 0) + (if stay.Place == "AFK" then 0 else seconds)
end

-- `stay` goes on with the visit `before` was part of. Kept in the stay itself: Trim may let the visit's first ones go.
function VisitsCore.GoOn(before: TStay, stay: TStay)
	stay.VisitAt = before.VisitAt or before.At
	stay.PlayedBefore = VisitsCore.PlayedBy(before, before.Seconds)
end

-- `stays`, oldest first, less the oldest past MAX_VISITS visits or MAX_CHARS characters (`lengthOf`: JSON's length).
-- The newest is always kept: its own lines are capped. A new list.
function VisitsCore.Trim(stays: { TStay }, lengthOf: (value: any) -> number): { TStay }
	local limits = VisitsCore.Limits
	local first = #stays
	local visits = 1
	-- The list's own brackets; each stay brings a comma.
	local length = 2 + (if #stays > 0 then lengthOf(stays[#stays]) + 1 else 0)
	for index = #stays - 1, 1, -1 do
		if not VisitsCore.IsSameVisit(stays[index], stays[index + 1]) then
			visits += 1
		end
		length += lengthOf(stays[index]) + 1
		if visits > limits.MAX_VISITS or length > limits.MAX_CHARS then break end
		first = index
	end

	return table.move(stays, math.max(first, 1), #stays, 1, {})
end

-- The newest `count` visits of `stays` in words, the newest last. `now`: os.time().
function VisitsCore.Describe(stays: { TStay }, count: number, now: number): string
	local from = #stays
	local visits = 1
	while from > 1 do
		if not VisitsCore.IsSameVisit(stays[from - 1], stays[from]) then
			visits += 1
			if visits > count then break end
		end
		from -= 1
	end

	local out = {}
	for index = math.max(from, 1), #stays do
		local stay = stays[index]
		if index == from or not VisitsCore.IsSameVisit(stays[index - 1], stay) then
			local ago = VisitsCore.Clock(now - stay.At)
			table.insert(
				out,
				`== {os.date("!%Y-%m-%d %H:%M", stay.At)} UTC ({ago} ago), {stay.Device or "device unknown"}`
			)
		end
		local load = if stay.LoadSeconds then `, loaded in {stay.LoadSeconds} s` else ", loading never finished"
		table.insert(out, `  {stay.Place}: {VisitsCore.Clock(stay.Seconds)}{load}`)
		for line, text in stay.Log do
			if stay.Skipped and line == VisitsCore.Limits.KEPT_FIRST + 1 then
				table.insert(out, `    ({stay.Skipped} lines left out)`)
			end
			table.insert(out, `    {text}`)
		end
		if stay.Fps then table.insert(out, `    FPS by wave: {stay.Fps}`) end
		table.insert(
			out,
			`    -> {stay.End or "still there, or the server crashed"}{if stay.Last then `: {stay.Last}` else ""}`
		)
	end

	return table.concat(out, "\n")
end

return table.freeze(VisitsCore)
