-- What the equipment page's pieces read and what they may ask for. init.luau owns every source and writes them from
-- the network and the hand; the pieces only read them and call the actions.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)

export type Source<T> = vide.Source<T>

-- The grid's filter: every piece, or one slot's (EquipmentCore.SLOTS).
export type TFilter = "All" | "Head" | "Torso" | "Legs" | "Accessory"

-- What a press is waiting on the server for, and what its answer did: a piece put in its slot or taken out, a slot
-- drawn again or drawn bare, a cosmetic put on a slot or taken off it.
export type TRequest = "Equip" | "Unequip" | "Show" | "Hide" | "Cosmetic" | "Uncosmetic"

-- A slot's cosmetic: the piece (an Id) and its look (EquipmentCore.Look).
export type TCosmetic = { Item: number, Look: number }

export type TEquipmentState = {
	-- UiClock time, written only while a timed gesture runs.
	Now: Source<number>,
	-- The page on show (the classes screen up on its EQUIPMENT tab), when it last came or went, and whether that was
	-- the screen opening or shutting rather than a tab: a tab fades the page over the other one in place, the screen
	-- sends it off the way the classes page goes.
	IsShown: Source<boolean>,
	ShownAt: Source<number>,
	IsByScreen: Source<boolean>,
	Filter: Source<TFilter>,
	FilterAt: Source<number>,
	-- The piece in the info panel (a piece Id), and when it was picked.
	Selected: Source<number>,
	SelectedAt: Source<number>,
	-- The look of it on show (EquipmentCore.Look: 0 its own, or the number of one of its skins), owned or not, and
	-- when that look was picked: USE AS COSMETIC puts that look on its slot.
	Look: Source<number>,
	LookAt: Source<number>,
	-- From Equipment.Sync: the pieces owned (Id -> true), the piece each slot holds (slot -> Id, absent for none),
	-- the slots drawn bare (slot -> true), each slot's cosmetic (absent for none: it draws what it holds) and the looks
	-- owned of each piece (Id -> a bit a skin, the first skin's the lowest).
	Owned: Source<{ [number]: boolean }>,
	Equipped: Source<{ [string]: number }>,
	Hidden: Source<{ [string]: boolean }>,
	Cosmetics: Source<{ [string]: TCosmetic }>,
	OwnedLooks: Source<{ [number]: number }>,
	-- The press waiting on the server, nil for none.
	Pending: Source<TRequest?>,
	-- The last answer worth a gesture: the piece and the slot (a slot hidden or shown names no piece: 0), what
	-- happened, and when.
	ChangedItem: Source<number>,
	ChangedSlot: Source<string>,
	Change: Source<TRequest>,
	ChangedAt: Source<number>,
	-- Whether that answer also made the piece its slot's cosmetic (an Equip into a slot with none).
	IsCosmeticFilled: Source<boolean>,
	-- A press the server turned down, or one the page knew it would (a piece not owned).
	RefusedAt: Source<number>,
	-- The ?'s word on where the piece comes from: open or not, and when that last changed.
	IsHelpOpen: Source<boolean>,
	HelpAt: Source<number>,
	-- A copy of the player's avatar for the stage, without its pieces (the stage dresses it), taken each time the page
	-- comes up.
	Avatar: Source<Model?>,
}

export type TEquipmentActions = {
	Filter: (filter: TFilter) -> (),
	Select: (itemId: number) -> (),
	-- Puts look number `look` of the selected piece on show (a swatch); wearing it is the slab's.
	PickLook: (look: number) -> (),
	-- The info panel's slab: puts the selected piece in its slot, takes it out, or for one not owned says where it
	-- comes from.
	Press: () -> (),
	-- USE AS COSMETIC: puts the selected piece in the look on show on its slot as a cosmetic, or takes it off. Refused
	-- while the slot holds nothing.
	ToggleCosmetic: () -> (),
	-- A WEARING slot pressed twice: takes out the piece it holds.
	UnequipSlot: (slot: string) -> (),
	-- A COSMETICS slot pressed: draws it bare on the avatar, or draws it again.
	ToggleSlot: (slot: string) -> (),
	ToggleHelp: () -> (),
	-- Keeps the clock ticking for a gesture a view starts on its own.
	Stir: (seconds: number) -> (),
}

return nil
