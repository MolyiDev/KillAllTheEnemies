-- What the ACHIEVEMENTS tab's pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network, the hand and the screen the tab is on (OrdersController); the pieces only read them and call the
-- actions. Every `index` is an achievement's place in AchievementsCore.LIST, every time is UiClock's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type Source<T> = vide.Source<T>

-- One achievement finished since the last look, as the tab shows it. A staged one has the screen to itself: its medal
-- leaves its place on the wall at StartAt, is struck at StrikeAt, its prizes fly from PaidAt, and it goes home from
-- LeaveAt, landing at LandAt. One struck where it hangs only has StrikeAt (LandAt is the same).
export type TFinish = {
	Index: number,
	IsStaged: boolean,
	StartAt: number,
	StrikeAt: number,
	PaidAt: number,
	LeaveAt: number,
	LandAt: number,
}

-- One look's showing of what happened since the last (Parts.Replay).
export type TReplay = {
	At: number,
	-- The medals that moved fill from where they were last seen, from FillAt.
	FillAt: number,
	From: { number },
	-- In the order they play.
	Finishes: { TFinish },
	-- Its last beat is over: the server is told it was seen.
	EndsAt: number,
}

export type TAchievementsState = {
	Now: Source<number>,
	-- The screen the tab is on: up or leaving, when it last turned, and when it last opened.
	IsOpen: Source<boolean>,
	OpenedAt: Source<number>,
	-- When the tab was last picked, and when another was picked over it.
	ShownAt: Source<number>,
	LeftAt: Source<number>,
	-- By Id: the ones finished. By index: how far each has got.
	Done: Source<{ [number]: boolean }>,
	Progress: Source<{ number }>,
	-- FINAL BOSS's wins, 1 or 0, in MissionsCore.FinalsOf's order.
	Finals: Source<{ number }>,
	-- By Id, when each finished one was (an os.time(); 0 for one the console gave).
	DoneAt: Source<{ [number]: number }>,
	-- By index, how many players have each one's badge, in thousandths; empty until the server knows.
	Shares: Source<{ [number]: number }>,
	-- The one on the card, and when it was last changed.
	Picked: Source<number>,
	PickedAt: Source<number>,
	Replay: Source<TReplay?>,
	-- Where the staged medal's place on the wall is (its middle and width, in px at 1080 of the page), as it leaves and
	-- again as it goes home.
	Place: Source<{ At: Vector2, Size: number }>,
}

export type TAchievementsActions = {
	-- A press on the wall; on the stage it hurries the moment along.
	Pick: (index: number) -> (),
	Skip: () -> (),
	-- The medal drawn at `index` on the wall, and the picture prize `order` of the one on the stage or the card is drawn
	-- with, so what flies knows where from.
	MarkMedal: (index: number, medal: GuiObject) -> (),
	MarkPrize: (place: "Stage" | "Card", order: number, picture: GuiObject) -> (),
	MarkWindow: (window: ScrollingFrame) -> (),
	Stir: (seconds: number) -> (),
}

return nil
