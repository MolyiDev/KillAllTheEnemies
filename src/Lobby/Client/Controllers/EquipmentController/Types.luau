-- What the equipment pages' pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network and the hand; the pieces only read them and call the actions. EQUIPMENT (Grid, Stage, Info) puts pieces
-- in their slots; COSMETICS is the locker (Locker/: a rail of body places, one panel, the stage's buttons) over the same
-- stage.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)

export type Source<T> = vide.Source<T>

-- EQUIPMENT's grid filter: every piece, or one slot's (EquipmentCore.SLOTS).
export type TFilter = "All" | "Head" | "Torso" | "Legs" | "Accessory"

-- Which tab the page is on: EQUIPMENT (pieces, what each slot holds, which counts) or COSMETICS (the locker: what is
-- drawn).
export type TMode = "Equipment" | "Cosmetics"

-- What a press on EQUIPMENT is waiting on the server for: a piece put in its slot or taken out.
export type TRequest = "Equip" | "Unequip"

-- The locker's rail, by place on the body: each section's look places (EquipmentCore.PLACES); TITLES (the words over
-- the name, Locker/Titles), EMOTES (the wheel's slots, Locker/Emotes) and OUTFITS none.
export type TSection = "Head" | "Body" | "Extras" | "Aura" | "Movement" | "Emotes" | "Titles" | "Outfits"

-- The locker panel's tabs under the slot row: what is worn in the picked slot, how it is painted, where it sits.
export type TTab = "Items" | "Colors" | "Adjust"

-- A change to what is worn, for the gestures it plays: a look put on in a slot or taken off it, a look repainted or
-- moved, a whole look changed at once (UNDO, REDO, RANDOM, RESET, an outfit), and when. IsDone is false on a drag's
-- steps (the picker, a slider): its gestures wait for the drag to be let go.
export type TChange = {
	Kind: "On" | "Off" | "Paint" | "Adjust" | "Whole",
	Slot: string,
	Look: number,
	At: number,
	IsDone: boolean,
}

-- An emote being played on the stage: which (a data Id, 0 for none yet) and when it was asked for.
export type TEmotePlay = { Emote: number, At: number }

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
	-- EQUIPMENT: the grid's filter, the piece in the info panel, and when each was last picked.
	Filter: Source<TFilter>,
	FilterAt: Source<number>,
	Selected: Source<number>,
	SelectedAt: Source<number>,
	-- From Equipment.Sync: the pieces owned (Id -> true) and the piece each slot holds (slot -> Id, absent for none).
	Owned: Source<{ [number]: boolean }>,
	Equipped: Source<{ [string]: number }>,
	-- The kills until each boss's next new piece is sure, by its data Id (EquipmentCore.SureIn): 0 for none left.
	SureIn: Source<{ [number]: number }>,
	-- The EQUIPMENT press waiting on the server, nil for none.
	Pending: Source<TRequest?>,
	-- The last EQUIPMENT answer worth a gesture: the piece and its slot, what happened, and when.
	ChangedItem: Source<number>,
	ChangedSlot: Source<string>,
	Change: Source<TRequest>,
	ChangedAt: Source<number>,
	-- A press the server turned down, or one the page knew it would (a piece not owned).
	RefusedAt: Source<number>,
	-- The ?'s word on where the piece comes from: open or not, and when that last changed.
	IsHelpOpen: Source<boolean>,
	HelpAt: Source<number>,

	-- GOOBER's lesson on a boss's piece (Guide): where they are with it (Equipment.Sync, EquipmentCore.EGuide) and how far EXIT
	-- is out of his way (0 to 1). HOW TO GEAR UP (HowToGear): up or not, when that last changed, and when its ? landed.
	GuideStage: Source<number>,
	ExitAway: Source<number>,
	IsHowToOpen: Source<boolean>,
	HowToAt: Source<number>,
	HowToShownAt: Source<number>,

	-- From Equipment.Looks: the cosmetics owned (look Id -> true; a piece's look is owned with the piece), what the
	-- save wears, how every owned look is saved painted and moved (by look Id), the outfit slots open and
	-- the outfits, by slot (nil for a closed or an empty one).
	OwnedLooks: Source<{ [number]: boolean }>,
	-- From Equipment.Unseen: the looks owned that no page has shown yet (look Id -> true; a piece's on EQUIPMENT, a
	-- cosmetic's in the locker), and those shown since the classes screen came up, whose NEW stays until it shuts.
	Unseen: Source<{ [number]: boolean }>,
	SeenNow: Source<{ [number]: boolean }>,
	Saved: Source<EquipmentCore.TDress>,
	SavedPaints: Source<{ [number]: { ColorsCore.TPaint } }>,
	SavedAdjusts: Source<{ [number]: { number } }>,
	Outfits: Source<{ [number]: EquipmentCore.TDress }>,
	OutfitsOpen: Source<{ [number]: boolean }>,
	-- OUTFITS' slots for sale: when each slot opened while the page was up (its padlock breaks then; a slot open
	-- before is not in it), whether Roblox's purchase dialog is up for one, and the call the slot for sale makes now
	-- and then (its padlock rattles, a light crosses it).
	OpenedAt: Source<{ [number]: number }>,
	IsBuyingSlot: Source<boolean>,
	SlotCallAt: Source<number>,
	-- DELETE pressed once on the picked outfit (a second press within Outfits' ARM empties it), and the outfits
	-- emptied while the page was up: the look each held and when, for its picture to go.
	DeleteArmedAt: Source<number>,
	Deleted: Source<{ [number]: { Dress: EquipmentCore.TDress, At: number } }>,
	-- EMOTES: the Id in each slot of the wheel as the locker draws it (EmotesController.Layout with what was just asked for
	-- already in it; 0 for an empty one, EmotesCore.CLOSED for one not bought), the slot picked (0 for none), the emote the hand is on (0 for none
	-- yet), whether that one waits for a slot to be picked for it, the one the avatar plays, and the slots for sale
	-- (whether they are sold now, as OUTFITS' OpenedAt, IsBuyingSlot and SlotCallAt, and the closed one last pressed).
	EmoteLayout: Source<{ number }>,
	EmoteSlot: Source<number>,
	Emote: Source<number>,
	IsEmoteHeld: Source<boolean>,
	EmotePlay: Source<TEmotePlay>,
	IsEmoteSlotSold: () -> boolean,
	EmoteOpenedAt: Source<{ [number]: number }>,
	IsBuyingEmoteSlot: Source<boolean>,
	EmoteCallAt: Source<number>,
	EmoteSlotAsked: Source<number>,
	-- What the avatar wears on every page: the save's, or the locker's look being made (sent as it changes; a paint
	-- tried on without the COLORS pass is shown and never sent). The last change made to it, for its gestures.
	Dress: Source<EquipmentCore.TDress>,
	Changed: Source<TChange?>,
	-- The locker: the rail's section and the panel's tab, the slot picked in the slot row, the look the hand is on in
	-- the grid (a look Id, 0 for NONE / WALK), the colour slot COLORS paints and which stop of a gradient its picker
	-- sets, the outfit picked, and when each last changed.
	Section: Source<TSection>,
	SectionAt: Source<number>,
	Tab: Source<TTab>,
	TabAt: Source<number>,
	Slot: Source<string>,
	PlaceAt: Source<number>,
	Picked: Source<number>,
	PickedAt: Source<number>,
	ColorSlot: Source<number>,
	IsBottom: Source<boolean>,
	ColorSlotAt: Source<number>,
	Outfit: Source<number>,
	OutfitAt: Source<number>,
	-- UNDO and REDO have something to go back or forward to.
	CanUndo: Source<boolean>,
	CanRedo: Source<boolean>,
	-- RANDOM's roll while it turns (the stage's button and the slots flicker), nil at rest.
	RollUntil: Source<number>,
	-- On COSMETICS the avatar stays turned as the player left it: whether it is off the front now (FRONT lights), and
	-- when FRONT last sent it home.
	IsTurned: Source<boolean>,
	FrontAt: Source<number>,
	-- The COLORS pass held (ShopController.Owns), and when it arrived while the page was up.
	HasPass: Source<boolean>,
	-- COLORS' RECENT: the colours picked last this visit to the game, newest first, begun with the colours saved on the
	-- looks owned.
	RecentColors: Source<{ Color3 }>,
	UnlockedAt: Source<number>,

	-- A copy of the player's avatar for the stage, bare (the stage dresses it), taken each time the classes screen comes
	-- up.
	Avatar: Source<Model?>,
	-- The class the stage draws the avatar as (the one worn; 0 before it is known).
	BodyClass: Source<number>,
	-- Whether the classes screen is up, whatever its page, and when that last changed: the stage's avatar lives as
	-- long as the screen does, the one avatar every tab stands (the CLASSES page's too, on the class worn).
	IsScreenUp: Source<boolean>,
	ScreenAt: Source<number>,
	-- That avatar dressed as the class worn, nil while the screen is not drawn (Stage).
	StageCopy: Source<Model?>,
}

export type TEquipmentActions = {
	-- EQUIPMENT.
	Filter: (filter: TFilter) -> (),
	-- Picks a piece for the info panel.
	Select: (id: number) -> (),
	-- The info panel's slab: puts the piece in its slot or takes it out; for one not owned shows the bundle that gives
	-- it, or says where it comes from.
	Press: () -> (),
	-- A WEARING slot pressed: picks what it holds, its slot's cards on the grid unless every slot's are.
	PickSlot: (slot: string) -> (),
	-- A WEARING slot pressed twice: takes out the piece it holds.
	TakeOffSlot: (slot: string) -> (),
	ToggleHelp: () -> (),
	-- HOW TO GEAR UP, on both pages.
	SetHowTo: (isOpen: boolean) -> (),

	-- COSMETICS, the locker.
	Section: (section: TSection) -> (),
	Tab: (tab: TTab) -> (),
	-- A slot of the slot row picked: the grid shows its place's looks.
	PickLookSlot: (slot: string) -> (),
	-- A card of the grid pressed (a look Id, 0 for NONE / WALK): worn at once in the picked slot, taken off if it was
	-- the one there; a look not owned is picked only, the foot saying how it is got.
	PressLook: (lookId: number) -> (),
	-- The foot's slab on ITEMS: WEAR, WORN (takes it off), or the way to get it (its offer card).
	PressFoot: () -> (),
	-- COLORS: the colour slot painted, the gradient on or off, which stop the picker sets, a colour for it (from the
	-- picker, `isDone` false while it is dragged), the fade's MIDDLE and BLEND (0 to 100), every colour slot rolled
	-- into a set that goes together, every slot back to its own colour, and the pass's offer card.
	PickColorSlot: (slot: number) -> (),
	SetGradient: (isOn: boolean) -> (),
	PickStop: (isBottom: boolean) -> (),
	SetColor: (color: Color3?, isDone: boolean) -> (),
	SetFade: (key: "Middle" | "Blend", value: number, isDone: boolean) -> (),
	RandomColors: () -> (),
	ResetColors: () -> (),
	BuyPass: () -> (),
	-- TITLES: a bundle's title not owned shows the bundle's offer card.
	ShowOffer: (name: string) -> (),
	-- ADJUST: one value (an index of EquipmentCore.ADJUSTS, 0 to 100) as a slider moves it (`isDone` false while
	-- dragged), and every value back at rest.
	SetAdjust: (index: number, value: number, isDone: boolean) -> (),
	ResetAdjust: () -> (),
	-- OUTFITS: an outfit picked, worn, saved over with what is worn, or emptied (DELETE twice); a slot not open
	-- bought (Roblox's purchase dialog for the next one).
	PickOutfit: (index: number) -> (),
	WearOutfit: () -> (),
	SaveOutfit: () -> (),
	DeleteOutfit: () -> (),
	BuyOutfitSlot: () -> (),
	-- A press turned down (a slot only a level's reward opens).
	Refuse: () -> (),
	-- EMOTES: an emote's card pressed (on the wheel or off it: into the slot picked, else the first empty one, else it
	-- waits for a slot; one already on the wheel is taken off, or changes places with the slot picked's), a slot of the
	-- wheel pressed (`isDouble`: twice, which empties it; a closed one is bought), and the emote under the hand played again.
	PressEmote: (id: number) -> (),
	PressEmoteSlot: (slot: number, isDouble: boolean) -> (),
	PlayEmote: () -> (),
	-- The stage's buttons.
	Undo: () -> (),
	Redo: () -> (),
	RandomLook: () -> (),
	ResetLook: () -> (),
	-- Turns the avatar back to face the front.
	FaceFront: () -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
