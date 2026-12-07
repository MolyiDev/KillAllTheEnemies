-- The lobby's two leaderboards, MOST KILLS (the most own kills in one run) and HIGHEST WAVE, each over three periods:
-- all time, the UTC week from Monday and the UTC day (QuestsCore's periods, so a board resets with the quests). One OrderedDataStore a board and
-- period, the week's and the day's named by their period so a new one starts empty. Boards are numbered 1 to 6 on the
-- wire: Kills then Wave, each AllTime, Weekly, Daily.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)

export type TStat = "Kills" | "Wave"
export type TPeriod = "AllTime" | "Weekly" | "Daily"
-- A champion's crown (TCosmetic.Leaderboard): a stat's, or "Both" for #1 on a board of each at once.
export type TCrown = TStat | "Both"

local LeaderboardsCore = {}

LeaderboardsCore.STATS = table.freeze({ "Kills", "Wave" } :: { TStat })
LeaderboardsCore.PERIODS = table.freeze({ "AllTime", "Weekly", "Daily" } :: { TPeriod })
LeaderboardsCore.COUNT = #LeaderboardsCore.STATS * #LeaderboardsCore.PERIODS
-- The crowns in the order they are given, so a #1 on both given all three at once wears the grand one.
LeaderboardsCore.CROWNS = table.freeze({ "Kills", "Wave", "Both" } :: { TCrown })

-- One GetSortedAsync page (its most): the ranks a player past the rows drawn can still be told.
LeaderboardsCore.FETCH = 100
-- The rows a board draws.
LeaderboardsCore.ROWS = 50

-- What each board says, in the house's capitals.
LeaderboardsCore.TITLES = table.freeze({
	Kills = "MOST KILLS",
	Wave = "HIGHEST WAVE",
})
LeaderboardsCore.PERIOD_WORDS = table.freeze({
	AllTime = "ALL TIME",
	Weekly = "WEEKLY",
	Daily = "DAILY",
})
-- Each board's colour: its crown's, its aura's, its rows'.
LeaderboardsCore.ACCENTS = table.freeze({
	Kills = Color3.fromRGB(255, 59, 85),
	Wave = Color3.fromRGB(56, 216, 255),
	Both = Color3.fromRGB(163, 92, 255),
})

-- How long a champion's crown and aura (TCosmetic.Leaderboard) are kept after a lobby last saw its wearer #1 on any of
-- its stat's boards: a #1 overtaken does not lose it that minute.
LeaderboardsCore.CROWN_HOLD_SECONDS = 24 * 60 * 60

-- Each stat's stores' name. The kills boards were each player's kills added up until they became the best run's, so
-- they start again under a name of their own.
local STORE_KEYS = table.freeze({
	Kills = "RunKills",
	Wave = "Wave",
})

-- Where head tags make way for the boards: over the lobby's Workspace.Lobby.Map.Floor.GrayLine (the grey floor band in
-- front of the LEADERBOARDS room, which runs on under it: the user's pick and name, 2026-12-06) where it is in front
-- of the room, between its side walls' outer faces (on the band's sides the tags show), floor to ceiling. As numbers:
-- the lobby streams, so the part may not be on a client. The AFK world has no such room.
local AREA_MIN = Vector3.new(-92.9, 0, -92)
local AREA_MAX = Vector3.new(-43.1, 18, -51)

-- Whether `position` is in the leaderboards room or on the GrayLine in front of it.
function LeaderboardsCore.IsAtBoards(position: Vector3): boolean
	return position.X >= AREA_MIN.X
		and position.X <= AREA_MAX.X
		and position.Y >= AREA_MIN.Y
		and position.Y <= AREA_MAX.Y
		and position.Z >= AREA_MIN.Z
		and position.Z <= AREA_MAX.Z
end

-- The board's number on the wire, 1 to COUNT.
function LeaderboardsCore.Index(stat: TStat, period: TPeriod): number
	local statIndex = table.find(LeaderboardsCore.STATS, stat) :: number
	local periodIndex = table.find(LeaderboardsCore.PERIODS, period) :: number
	return (statIndex - 1) * #LeaderboardsCore.PERIODS + periodIndex
end

-- The board a wire number names.
function LeaderboardsCore.Board(index: number): (TStat?, TPeriod?)
	local periods = #LeaderboardsCore.PERIODS
	local stat = LeaderboardsCore.STATS[(index - 1) // periods + 1]
	local period = LeaderboardsCore.PERIODS[(index - 1) % periods + 1]
	return stat, period
end

-- The OrderedDataStore of a board at `time` (os.time()). Studio writes its own, so a test never reaches the game's.
function LeaderboardsCore.StoreName(stat: TStat, period: TPeriod, time: number): string
	local place = if RunService:IsStudio() then "Studio" else "Live"
	local key = STORE_KEYS[stat]
	if period == "AllTime" then return `KATM_{place}_{key}_AllTime` end

	return `KATM_{place}_{key}_{period}_{QuestsCore.Period(period, time)}`
end

-- Seconds from `time` until a board of `period` starts over (math.huge for all time).
function LeaderboardsCore.SecondsLeft(period: TPeriod, time: number): number
	if period == "AllTime" then return math.huge end

	return QuestsCore.SecondsLeft(period, time)
end

return table.freeze(LeaderboardsCore)
