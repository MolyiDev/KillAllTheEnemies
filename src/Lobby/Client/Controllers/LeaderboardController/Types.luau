-- What the leaderboards' pieces share: one board's sources, written by the controller and drawn by Board, Sign and
-- Statue.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)

type Source<T> = vide.Source<T>

-- What a statue stands for: a board's #1 of all time, or one player #1 on both (the side statues' look then).
export type TKind = "Kills" | "Wave" | "Both" | "Donations"

export type TRow = {
	UserId: number,
	Name: string,
	Value: number,
}

-- Where this player stands on one period's board: Rank 0 past the rows read, Value 0 for none yet. Nil until told.
export type TOwn = {
	Rank: number,
	Value: number,
}

-- One row slot as drawn: who is in it, and when it last changed (a flash, and its number counting from From).
export type TSlot = {
	Row: Source<TRow?>,
	ChangedAt: Source<number>,
	From: Source<number>,
}

export type TBoard = {
	Stat: LeaderboardsCore.TStat,
	Accent: Color3,
	-- The UI clock, written while a gesture runs (UiClock.Motion).
	Now: Source<number>,
	-- The period on show (1 AllTime, 2 Weekly, 3 Daily) and when it was picked.
	Period: Source<number>,
	PickedAt: Source<number>,
	-- When the rows on show were dealt in.
	DealtAt: Source<number>,
	-- Each period's rows (nil until read) and where this player stands on it.
	Rows: { Source<{ TRow }?> },
	Own: { Source<TOwn?> },
	Slots: { TSlot },
	-- The pinned row pressed: the list glides to their row, which is struck.
	FoundAt: Source<number>,
	-- Seconds left on each period's clock, as of the last second's write.
	SecondsLeft: Source<number>,
	-- The donations board's heartbeat on DONATE, 0 at rest to 1 at a thump: written only while it beats, and only while
	-- a player is near.
	Beat: Source<number>,
}

export type TActions = {
	Pick: (board: TBoard, period: number) -> (),
	FindMe: (board: TBoard) -> (),
	-- The donations board's DONATE: the donate screen.
	Donate: () -> (),
}

return {}
