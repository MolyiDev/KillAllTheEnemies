-- What the index screen's pieces read and what they may ask for. init.luau owns every source and writes them from the
-- network and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local TData = require(ReplicatedStorage.Types.TData)

export type Source<T> = vide.Source<T>

-- A page of the index: its key, its word, its card's picture (an EIcons name), its accent and its enemies in
-- the order they come in a run, or (the EVENTS page) the run's events, (the POTIONS page) its recipes and (the RELICS
-- page) the run's relics, each in its own order, and no enemies.
export type TCategory = {
	Key: number,
	Word: string,
	Picture: string,
	Accent: Color3,
	Enemies: { TData.TEnemy },
	Events: { TData.TEvent }?,
	Potions: { TData.TPotion }?,
	Relics: { TData.TRelic }?,
}

-- A recipe brewed at least once: how many times, and whether the index has not shown it found yet.
export type TFoundPotion = {
	Brewed: number,
	IsNew: boolean,
}

export type TIndexState = {
	Scale: Source<number>,
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- The page on show (a TCategory.Key), and when it was last switched to.
	Category: Source<number>,
	CategoryAt: Source<number>,
	-- The enemy on the stage and in the info panel (an enemy Id), and when it changed.
	Selected: Source<number>,
	SelectedAt: Source<number>,
	-- From Index.Sync: each discovered enemy's Id -> this player's kills of it.
	Kills: Source<{ [number]: number }>,
	-- Discoveries whose reveal has not played yet: drawn as unknown until their page is on show.
	Hidden: Source<{ [number]: boolean }>,
	-- The UiClock time each reveal plays at, stamped as its page comes up (it may be still to come).
	RevealAt: Source<{ [number]: number }>,
	-- Revealed this session and not picked since: their cards carry NEW.
	Unread: Source<{ [number]: boolean }>,
	-- When the thing on the stage was last clicked.
	PokedAt: Source<number>,
	-- The recipe on the stage and in the info panel while the POTIONS page is on show (a potion data Id). A pick of
	-- one stamps SelectedAt too.
	SelectedPotion: Source<number>,
	-- The Mutation Lab's word on the recipes found: data Id -> TFoundPotion.
	Potions: Source<{ [number]: TFoundPotion }>,
	-- The UiClock time each recipe's reveal plays at, as RevealAt. One the lab calls new with none is drawn unknown.
	PotionsRevealAt: Source<{ [number]: number }>,
	-- Recipes shown found this session and not picked since: their cards carry NEW.
	PotionsUnread: Source<{ [number]: boolean }>,
	-- The event on the stage and in the info panel while the EVENTS page is on show (an event data Id). A pick of one
	-- stamps SelectedAt too.
	SelectedEvent: Source<number>,
	-- From Index.EventsSync: each event met's Id -> how many times it was met, and completed (it paid this player as it
	-- ended). Hidden, RevealAt and Unread as an enemy's.
	EventsMet: Source<{ [number]: number }>,
	EventsCompleted: Source<{ [number]: number }>,
	EventsHidden: Source<{ [number]: boolean }>,
	EventsRevealAt: Source<{ [number]: number }>,
	EventsUnread: Source<{ [number]: boolean }>,
	-- The relic on the stage and in the info panel while the RELICS page is on show (a relic data Id). A pick of one
	-- stamps SelectedAt too.
	SelectedRelic: Source<number>,
	-- From Index.RelicsSync: each relic found's Id -> how many times it was found. Hidden, RevealAt and Unread as an
	-- enemy's.
	RelicsFound: Source<{ [number]: number }>,
	RelicsHidden: Source<{ [number]: boolean }>,
	RelicsRevealAt: Source<{ [number]: number }>,
	RelicsUnread: Source<{ [number]: boolean }>,
	-- Whether the index pays now (its live switch).
	IsPaying: () -> boolean,
	-- From Index.ClaimedSync: the prizes paid, by Parts.PrizeKey; nil until it comes.
	Claimed: Source<{ [number]: boolean }?>,
	-- The UiClock time each paid card strikes at, by Parts.PrizeKey (math.huge while its page still settles), and each
	-- page's card, by its key.
	Strikes: Source<{ [number]: number }>,
	-- Whether a CLAIM ALL waits on the server.
	IsAskingAll: Source<boolean>,
	-- The Gems of a CLAIM ALL whose pages' cards have not struck yet: it counts down by them.
	Unstruck: Source<number>,
	-- The clock of the light that calls to CLAIM ALL: it runs only while the screen is up and something waits.
	Pulse: Source<number>,
	-- Whether an achievement (its Name) is finished: a whole page's prize is its own (IndexCore).
	IsFinished: (name: string) -> boolean,
}

export type TIndexActions = {
	Close: () -> (),
	PickCategory: (key: number) -> (),
	Select: (enemyId: number) -> (),
	SelectPotion: (recipeId: number) -> (),
	SelectEvent: (eventId: number) -> (),
	SelectRelic: (relicId: number) -> (),
	-- The thing on the stage was clicked: an enemy attacks, an event spills its loot, or a locked one shakes its head.
	Poke: () -> (),
	-- Pays what waits on every page.
	ClaimAll: () -> (),
	-- The piece the Gems of a card (Parts.PrizeKey) or of a page's card (its key) fly out of; told again as it goes.
	MarkGlyph: (key: number, glyph: GuiObject, isGone: boolean?) -> (),
	MarkWindow: (window: ScrollingFrame) -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
