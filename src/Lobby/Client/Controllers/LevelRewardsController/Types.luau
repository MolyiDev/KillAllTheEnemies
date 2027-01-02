-- What the level rewards screen's pieces read and what they may ask for. init.luau owns every source and writes them
-- from the network, the profile and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type Source<T> = vide.Source<T>

export type TRow = "Free" | "Premium"

export type TLevelsState = {
	Scale: Source<number>,
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	-- UiClock time, written every frame while the screen is up and something on it can be claimed: the idle sheens.
	Pulse: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- When it last opened: the rows' deal and the road's fill run from here.
	OpenedAt: Source<number>,
	-- The road's first row, set as the screen opens (Parts.RoadStart), and the first and last levels in view as it
	-- opened: the rows deal in from the first, the road fills in from its row, and those past either stand at rest.
	RoadFrom: Source<number>,
	DealFrom: Source<number>,
	DealTo: Source<number>,
	-- The profile's level and its XP into the next (Profile.Sync, 0 to 100).
	Level: Source<number>,
	Xp: Source<number>,
	-- The XP that waits in ORDERS, in neither of them.
	WaitingXp: Source<number>,
	-- From LevelRewards.State: the last level claimed on each row, whether the premium row's pass is owned, and whether
	-- paid random items are restricted (a premium spin or brew shows as Gems).
	Free: Source<number>,
	Premium: Source<number>,
	HasPremium: Source<boolean>,
	IsRestricted: Source<boolean>,
	-- The classes owned (Classes.Sync, by Id), as they were before a claim under way: a level's class held already is
	-- paid in Gems (Parts.RewardOf).
	OwnedClasses: Source<{ [number]: boolean }>,
	-- The level whose class is out of its card, being revealed: 0 for none.
	RevealedLevel: Source<number>,
	-- The levels whose rows are built: the ones in view and a row either side (the road never ends, so only these
	-- are ever built).
	ShownFrom: Source<number>,
	ShownTo: Source<number>,
	-- A claim waiting on the server: the row pressed (0 CLAIM ALL, 1 free, 2 premium; -1 none), the level pressed, and
	-- when.
	PendingRow: Source<number>,
	PendingLevel: Source<number>,
	PressedAt: Source<number>,
	-- When each claimed card's moment starts, by row then level: the card strikes, turns and throws what it paid. Written
	-- as the answer comes, a moment that may still be to come (a claim-all's cascade).
	Strikes: Source<{ Free: { [number]: number }, Premium: { [number]: number } }>,
	-- When the premium row opened while the screen was up (its locks come off one after another), -inf for none.
	UnlockedAt: Source<number>,
	-- A press the screen turned down: the row (1 free, 2 premium, 3 UNLOCK), the level and when.
	RefusedRow: Source<number>,
	RefusedLevel: Source<number>,
	RefusedAt: Source<number>,
}

export type TLevelsActions = {
	Close: () -> (),
	-- Claims `row`'s rewards up to `level` (every one before it on that row with it).
	Claim: (row: TRow, level: number) -> (),
	ClaimAll: () -> (),
	-- Prompts the premium row's pass.
	Unlock: () -> (),
	-- The picture a card's Gems burst out of, so the payout knows where it is on the screen; nil as the card goes.
	MarkGlyph: (row: TRow, level: number, glyph: GuiObject?) -> (),
	-- The road's window, so a claim's cascade can follow the cards it strikes.
	MarkWindow: (window: ScrollingFrame) -> (),
}

return nil
