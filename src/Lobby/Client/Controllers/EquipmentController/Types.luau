-- What the equipment page's pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type Source<T> = vide.Source<T>

-- The grid's filter: every piece, or one slot's (EquipmentCore.SLOTS; on COSMETICS the Aura too, LOOK_SLOTS).
export type TFilter = "All" | "Head" | "Torso" | "Legs" | "Accessory" | "Aura"

-- Which tab the page is on: EQUIPMENT (pieces, what each slot holds, which counts) or COSMETICS (looks, what each slot
-- is drawn as).
export type TMode = "Equipment" | "Cosmetics"

-- What a press is waiting on the server for, and what its answer did: a piece put in its slot or taken out, a slot
-- drawn again or drawn bare, a look put on a slot or taken off it, a cosmetic worn over the piece or replacing it. A
-- slot drawn again answers as a look put on (Cosmetic).
export type TRequest = "Equip" | "Unequip" | "Show" | "Hide" | "Cosmetic" | "Uncosmetic" | "Overlap" | "Replace"

-- A press that paints the avatar's look (COLORS): a swatch card picked, RANDOM's roll landing, or RESET; the look is
-- painted at once, and the card or button pressed plays its own gesture off it.
export type TStroke = {
	Kind: "Pick" | "Random" | "Reset",
	-- The swatch picked (a Pick's).
	Swatch: number,
	At: number,
}

-- RANDOM's roll: what each colour slot shows at each step (UiClock times, closing up like a reel slowing down), the
-- last its landing.
export type TRoll = {
	At: number,
	Steps: { { At: number, Picks: { number } } },
}

export type TEquipmentState = {
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	-- The page on show (the classes screen up on its EQUIPMENT or COSMETICS tab), when it last came or went, and
	-- whether that was the screen opening or shutting rather than a tab: a tab fades the page over the other one in
	-- place, the screen sends it off the way the classes page goes.
	IsShown: Source<boolean>,
	ShownAt: Source<number>,
	IsByScreen: Source<boolean>,
	-- The tab, and when it last turned from one of the page's two to the other: the contents deal in again, the stage
	-- stays.
	Mode: Source<TMode>,
	ModeAt: Source<number>,
	Filter: Source<TFilter>,
	FilterAt: Source<number>,
	-- The piece in the info panel on EQUIPMENT (a piece Id) and the look on COSMETICS (a look Id, EquipmentCore.TLook),
	-- and when either was last picked.
	Selected: Source<number>,
	SelectedLook: Source<number>,
	SelectedAt: Source<number>,
	-- From Equipment.Sync: the pieces owned (Id -> true), the cosmetics owned (look Id -> true), the piece each slot
	-- holds (slot -> Id, absent for none), the slots drawn bare (slot -> true), each slot's look (slot -> look Id,
	-- absent for none: it draws what it holds) and the slots whose cosmetic is drawn over what they hold (slot ->
	-- true: both drawn, EquipmentCore.IsOverlaid).
	Owned: Source<{ [number]: boolean }>,
	OwnedLooks: Source<{ [number]: boolean }>,
	Equipped: Source<{ [string]: number }>,
	Hidden: Source<{ [string]: boolean }>,
	Looks: Source<{ [string]: number }>,
	Overlaid: Source<{ [string]: boolean }>,
	-- The press waiting on the server, nil for none.
	Pending: Source<TRequest?>,
	-- The last answer worth a gesture: the piece or look (a piece's Id is its own look's; a slot drawn bare names the
	-- look it was drawn as) and the slot, what happened, and when.
	ChangedItem: Source<number>,
	ChangedSlot: Source<string>,
	Change: Source<TRequest>,
	ChangedAt: Source<number>,
	-- A press the server turned down, or one the page knew it would (a piece not owned).
	RefusedAt: Source<number>,
	-- The ?'s word on where the piece or look comes from: open or not, and when that last changed.
	IsHelpOpen: Source<boolean>,
	HelpAt: Source<number>,
	-- COLORS on a cosmetic with colour slots (the COSMETICS tab's third state): on or not, and when that last changed
	-- (the panels' contents swap); the colour slot the swatches paint (an index of EquipmentCore.ColorSlotsOf) and when
	-- it was picked.
	IsPainting: Source<boolean>,
	PaintingAt: Source<number>,
	PaintSlot: Source<number>,
	PaintSlotAt: Source<number>,
	-- From Equipment.Sync: every repaintable look's saved swatches (look Id -> a swatch a colour slot).
	Paints: Source<{ [number]: { number } }>,
	-- The painted look's swatches as the screen shows them: sent (with the pass), or tried on (without it). Brushed is
	-- what the stage and the preview draw of it, painted at BrushedAt: Picks at once, but RANDOM's only as its roll
	-- stops.
	Picks: Source<{ number }>,
	Brushed: Source<{ number }>,
	BrushedAt: Source<number>,
	-- The last press that painted the look, and RANDOM's roll while it turns.
	Stroke: Source<TStroke?>,
	Roll: Source<TRoll?>,
	-- The COLORS pass held (ShopController.Owns), and when it arrived while the page was up.
	HasPass: Source<boolean>,
	UnlockedAt: Source<number>,
	-- A copy of the player's avatar for the stage, bare (the stage dresses it), taken each time the page comes up.
	Avatar: Source<Model?>,
	-- The class the stage draws the avatar as (the one worn; 0 before it is known), and whether its marks are drawn off.
	BodyClass: Source<number>,
	AreMarksHidden: Source<boolean>,
}

export type TEquipmentActions = {
	Filter: (filter: TFilter) -> (),
	-- Picks a piece (EQUIPMENT) or a look (COSMETICS) for the info panel.
	Select: (id: number) -> (),
	-- The info panel's slab: on EQUIPMENT puts the piece in its slot or takes it out, on COSMETICS draws its slot as the
	-- look or takes it off (a look set leaves, so the slot draws what it holds; the piece's own is drawn bare); for one
	-- not owned shows the bundle that gives it, or says where it comes from.
	Press: () -> (),
	-- OVERLAP on a cosmetic: wears it over what its slot holds, both drawn, or (REPLACE) as the slot's look alone.
	Overlap: () -> (),
	-- A WEARING or COSMETICS slot pressed: picks what it shows (on COSMETICS, what a slot drawn bare would draw), its
	-- slot's cards on the grid unless every slot's are; a slot with nothing shows its slot's cards.
	PickSlot: (slot: string) -> (),
	-- A slot pressed twice: on WEARING takes out the piece it holds; on COSMETICS takes off the look it is drawn as, as
	-- the slab's TAKE OFF does.
	TakeOffSlot: (slot: string) -> (),
	ToggleHelp: () -> (),
	-- COLORS (DONE while painting): paints the picked cosmetic, or leaves painting; on one not got, its bundle.
	TogglePaint: () -> (),
	-- While painting: the colour slot the swatches paint, a swatch for it (ColorsCore's wire id), a harmonious roll of
	-- every slot, every slot back to its own colour, and the pass's offer card (UNLOCK COLORS).
	PickPaintSlot: (slot: number) -> (),
	PickSwatch: (swatch: number) -> (),
	Randomize: () -> (),
	ResetPaint: () -> (),
	BuyPass: () -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
