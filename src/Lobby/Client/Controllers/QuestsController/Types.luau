-- What the missions screen's pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type Source<T> = vide.Source<T>

-- One board as the server last told it (Quests.State), in its order: mission Ids, progress, paid, each one's progress
-- at the last look (nil: never looked at). EndsAt is the os.clock it is dealt again at.
export type TBoardView = {
	Ids: { number },
	Progress: { number },
	Claimed: { boolean },
	Seen: { number }?,
	EndsAt: number,
}

-- One board's showing of what happened since it was last seen, worked out as the board comes up (UiClock times).
export type TReplay = {
	-- The missions it was worked out for: a board dealt again meanwhile is worked out again.
	Ids: { number },
	-- Never looked at: its cards are dealt in (the new day's Deal) instead of growing in with the screen.
	IsNew: boolean,
	-- When its cards start coming in, and when its bars start filling.
	DealAt: number,
	FillAt: number,
	-- Each slot's progress as the replay starts.
	From: { number },
	-- When each mission finished since the last look is stamped (its prizes flash and fly after it), by slot.
	StampAt: { [number]: number },
	-- When its last prize has flashed: the board is told seen then.
	EndsAt: number,
}

export type TQuestsState = {
	Scale: Source<number>,
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- When it last opened.
	OpenedAt: Source<number>,
	-- The tab on show (1 Daily, 2 Weekly, Parts.ACHIEVEMENTS), and when it was last switched to.
	Board: Source<number>,
	BoardAt: Source<number>,
	-- Both boards, by board number.
	Boards: Source<{ TBoardView }>,
	-- Whole seconds until the board on show is dealt again.
	SecondsLeft: Source<number>,
	-- This open's replay of each board shown, by board number.
	Replays: Source<{ [number]: TReplay }>,
}

-- The achievements' tab, whose state and pieces are AchievementsController's (its Page's TPlace). The story hands in
-- its own.
export type TAchievementsTab = {
	BuildPage: (place: any, present: () -> boolean) -> (Frame, number),
	BuildStage: () -> { any },
	DoneCount: () -> number,
	UnseenCount: () -> number,
}

export type TQuestsActions = {
	Close: () -> (),
	PickBoard: (board: number) -> (),
	-- The picture a card's prize `order` is drawn with, so its payout flies out of it.
	MarkPrize: (board: number, slot: number, order: number, picture: GuiObject) -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
