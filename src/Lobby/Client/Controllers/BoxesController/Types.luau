-- The box screen's state and what its parts hand each other.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local boxTimes = require(script.Parent.Parent.Parent.Utils.cosmeticBox.boxTimes)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

export type Source<T> = (() -> T) & ((value: T) -> T)

-- One prize as it is drawn: its Name and Line in capitals, what a new one is called (LOOK, MOVEMENT, AURA, SET; for a
-- set's piece the place it is worn in) and its picture (EIcons).
export type TItem = {
	Name: string,
	Kind: string,
	Rarity: string,
	Picture: string,
	Line: string,
}

-- One of an opening's prizes, in the order it comes out of the box (the best last). Place: the prize's in the box.
export type TDraw = {
	Place: number,
	Item: TItem,
	IsNew: boolean,
	Back: number,
	-- The looks it gave (EquipmentCore's TLook.Id), for WEAR IT.
	Looks: { number },
}

-- One press: what came out of it and when everything it plays falls (Plan), in seconds from PressedAt.
export type TOpening = {
	PressedAt: number,
	Draws: { TDraw },
	Snacks: number,
	Gems: number,
	-- What the counters and the bar said before it.
	GemsBefore: number,
	SnacksBefore: number,
	Before: TProfile.TBoxSave,
	After: TProfile.TBoxSave,
	-- Everything out at once (AUTO SKIP). SKIP: when it was pressed on what was still inside, and on the prize being
	-- shown.
	IsSkipped: boolean,
	CutAt: number?,
	ReadAt: number?,

	Best: TDraw,
	Beats: boxTimes.TBeats,
	-- Cards dealt to the box's sides: several, or one with AUTO SKIP on. Else the one is shown by itself.
	IsDealt: boolean,
	-- The Mythic, new: its three pieces shown. A single one already owned: broken into Gems.
	IsSet: boolean,
	IsBroken: boolean,
	-- The best one out of the box, home, all of it over, the panels back, and the last Gem paid back landed.
	HomeAt: number,
	DoneAt: number,
	BackAt: number,
	PaidAt: number,
	-- The reveal's clock runs on by Skip past SkipFrom.
	Skip: number,
	SkipFrom: number,
}

export type TBoxesState = {
	Scale: Source<number>,
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- The page is drawn: the camera is on the box.
	IsIn: Source<boolean>,
	InAt: Source<number>,
	Gems: Source<number>,
	Snacks: Source<number>,
	-- The box's prizes owned whole, by place; its counts; each prize's chance in the next opening (0 to 1).
	Owned: Source<{ [number]: boolean }>,
	Save: Source<TProfile.TBoxSave>,
	Chances: Source<{ number }>,
	IsComplete: Source<boolean>,
	IsRestricted: Source<boolean>,
	Count: Source<number>,
	IsMenuOpen: Source<boolean>,
	MenuAt: Source<number>,
	Opening: Source<TOpening?>,
	-- Asked and not answered yet.
	IsAsking: Source<boolean>,
	RefusedAt: Source<number>,
	-- AUTO SKIP: held, what it costs, whether it is there for this player to buy, and switched on.
	HasSkip: Source<boolean>,
	SkipPrice: () -> number,
	IsSkipSold: () -> boolean,
	IsSkipOn: Source<boolean>,
	-- The shop's SNACKS are there for them.
	IsSnackSold: () -> boolean,
	WornAt: Source<number>,
}

export type TBoxesActions = {
	Feed: () -> (),
	Skip: () -> (),
	TurnSkip: () -> (),
	SetMenu: (isOpen: boolean) -> (),
	Pick: (count: number) -> (),
	Wear: () -> (),
	Shop: (isSnacks: boolean) -> (),
	Close: () -> (),
}

export type TBoxView = {
	Box: TData.TBox,
	Items: { TItem },
	-- The Mythic's pieces, one a look.
	Pieces: { TItem },
}

return nil
