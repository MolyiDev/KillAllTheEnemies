-- The lobby's three leaderboards, MOST KILLS (the most own kills in one run), HIGHEST WAVE and TOP DONATORS (the
-- Robux given, DonationsCore), each over three periods: all time, the UTC week from Monday and the UTC day
-- (OrdersCore's periods, so a board resets with the orders). One OrderedDataStore a board, of a fixed name (the
-- right-to-be-forgotten templates match it), keyed by `userKey`: a week's or a day's entry is stored past its period's
-- Floor, so a new period's board reads only what was posted in it. Boards are numbered 1 to 9 on the wire: Kills, Wave
-- then Donations, each AllTime, Weekly, Daily.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type TStat = "Kills" | "Wave" | "Donations"
export type TPeriod = "AllTime" | "Weekly" | "Daily"
-- A champion's crown (TCosmetic.Leaderboard): a stat's, or "Both" for #1 on a board of each at once.
export type TCrown = TStat | "Both"

local LeaderboardsCore = {}

LeaderboardsCore.STATS = table.freeze({ "Kills", "Wave", "Donations" } :: { TStat })
LeaderboardsCore.PERIODS = table.freeze({ "AllTime", "Weekly", "Daily" } :: { TPeriod })
LeaderboardsCore.COUNT = #LeaderboardsCore.STATS * #LeaderboardsCore.PERIODS
-- The crowns in the order they are given, so a #1 on both given all three at once wears the grand one, and the #1
-- donor the Money Aura over any.
LeaderboardsCore.CROWNS = table.freeze({ "Kills", "Wave", "Both", "Donations" } :: { TCrown })
-- The periods whose #1 is given a stat's crown: every board's, all time, the week's and the day's (the Money Aura too,
-- since 2026-12-20: "the same as the kills and waves leaderboard").
LeaderboardsCore.CROWNED_PERIODS = table.freeze({
	Kills = LeaderboardsCore.PERIODS,
	Wave = LeaderboardsCore.PERIODS,
	Donations = LeaderboardsCore.PERIODS,
})

-- Every figure on a board is under this (a u32 on the wire): each period's posts have a span of their own (Floor).
LeaderboardsCore.SPAN = 2 ^ 32
-- One GetSortedAsync page (its most): the ranks a player past the rows drawn can still be told.
LeaderboardsCore.FETCH = 100
-- The rows a board draws.
LeaderboardsCore.ROWS = 50

-- What each board says, in the house's capitals.
LeaderboardsCore.TITLES = table.freeze({
	Kills = "MOST KILLS",
	Wave = "HIGHEST WAVE",
	Donations = "TOP DONATORS",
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
	Donations = Color3.fromRGB(255, 201, 60),
})

-- How long a champion's crown and aura (TCosmetic.Leaderboard) are kept after a lobby last saw its wearer #1 on any of
-- its stat's boards: a #1 overtaken does not lose it that minute.
LeaderboardsCore.CROWN_HOLD_SECONDS = 24 * 60 * 60

-- Each stat's stores' name. The kills boards were each player's kills added up until they became the best run's, so
-- they start again under a name of their own.
local STORE_KEYS = table.freeze({
	Kills = "RunKills",
	Wave = "Wave",
	Donations = "Donations",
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

-- The OrderedDataStore of a board. Studio writes its own, so a test never reaches the game's.
function LeaderboardsCore.StoreName(stat: TStat, period: TPeriod): string
	local place = if RunService:IsStudio() then "Studio" else "Live"
	return `KATM_{place}_Board_{STORE_KEYS[stat]}_{period}`
end

-- What a board's entries of the period at `time` are stored past: a figure is posted as Floor + figure, so a later
-- period's posts outrank and overwrite an earlier one's. 0 all time; a day's stays under 2^53 (a double's whole
-- numbers) for a thousand years.
function LeaderboardsCore.Floor(period: TPeriod, time: number): number
	if period == "AllTime" then return 0 end

	return OrdersCore.Period(period, time) * LeaderboardsCore.SPAN
end

-- Seconds from `time` until a board of `period` starts over (math.huge for all time).
function LeaderboardsCore.SecondsLeft(period: TPeriod, time: number): number
	if period == "AllTime" then return math.huge end

	return OrdersCore.SecondsLeft(period, time)
end

-- A record's kills and wave as the leaderboards count them: the best of runs nothing was bought in with Robux.
function LeaderboardsCore.BoardBests(record: TProfile.TRecord): (number, number)
	return record.BoardKills or record.BestKills or 0, record.BoardWave or record.HighestReached
end

-- Before a record's bests are raised: what the boards count is written down as it stands, so a run with something
-- bought in it raises only the record, never the boards' figures read off it.
function LeaderboardsCore.HoldBoard(record: TProfile.TRecord)
	local kills, wave = LeaderboardsCore.BoardBests(record)
	record.BoardKills = kills
	record.BoardWave = wave
end

return table.freeze(LeaderboardsCore)
