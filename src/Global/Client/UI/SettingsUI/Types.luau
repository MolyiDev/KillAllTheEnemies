-- What the settings screen reads and asks for. SettingsController owns the sources and writes them; the views only
-- read them and call the actions.
export type Source<T> = (() -> T) & ((value: T) -> T)

export type TSliderRow = {
	Id: number,
	Label: string,
	Description: string?,
	-- Its section on the screen, by its place down the list. The rows' order is the screen's: a section's sliders stand
	-- over its switches, so only the first section with switches may have both.
	Section: number,
	Default: number,
	-- The value at each end of its track.
	Min: number,
	Max: number,
	-- A whole percent, or whole degrees (the field of view).
	Value: Source<number>,
	IsDragging: Source<boolean>,
	-- The UiClock time its reset button last sent it home.
	ResetAt: Source<number>,
}

export type TToggleRow = {
	Id: number,
	Label: string,
	Description: string,
	Default: boolean,
	-- Its section on the screen, by its place down the list.
	Section: number,
	-- Drawn red: a staff switch that costs frames.
	IsDanger: boolean?,
	IsOn: Source<boolean>,
	-- The UiClock time it was last flipped by hand, and last sent home by its reset button.
	ChangedAt: Source<number>,
	ResetAt: Source<number>,
}

-- One action's keys (KeybindsCore), in the list on show: its two slots and their reset.
export type TKeybindRow = {
	Action: string,
	Label: string,
	Description: string?,
	-- The binding in each slot (KeybindsCore: a KeyCode's Value, a wheel notch, or NONE), by slot (1, 2).
	Keys: { Source<number> },
	IsDefault: Source<boolean>,
	-- The UiClock time a key last landed in each slot, by slot; and when its reset last sent it home.
	LandedAt: { Source<number> },
	ResetAt: Source<number>,
}

export type TSettingsState = {
	Scale: Source<number>,
	-- The panel's height in design px: as tall as the screen leaves it under the top of the screen (SettingsUI.HeightFor).
	Height: Source<number>,
	-- UiClock time, written only in frames where something on the screen is moving.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	-- The UiClock time the screen was last opened or shut.
	ToggledAt: Source<number>,
	IsConfirmOpen: Source<boolean>,
	ConfirmToggledAt: Source<number>,

	Sliders: { TSliderRow },
	Toggles: { TToggleRow },
	-- Empty on a device with only a touch screen, which has no keys to bind.
	Keybinds: { TKeybindRow },
	-- Which list of bindings the rows show (EKeybindsPlatform): the pad's while the player is on one.
	Platform: Source<number>,
	-- The slot waiting for a key: its row's place in Keybinds and the slot (1, 2); 0 and 0 while none is. And the
	-- UiClock time it began.
	ListeningRow: Source<number>,
	ListeningSlot: Source<number>,
	ListeningAt: Source<number>,
	-- The row the pad's selection is on, by its place down the screen (the sliders, the toggles, then the keybinds); 0
	-- for none. On a keybind row, the slot its left and right have picked (1, 2).
	PickedRow: Source<number>,
	PickedSlot: Source<number>,
	-- The UiClock time a change was last sent to be saved.
	SavedAt: Source<number>,
}

export type TActions = {
	Close: () -> (),
	-- A slider under the hand: heard at once, saved when it is let go.
	DragSlider: (row: TSliderRow, value: number) -> (),
	ReleaseSlider: (row: TSliderRow) -> (),
	ResetSlider: (row: TSliderRow) -> (),
	SetToggle: (row: TToggleRow, isOn: boolean) -> (),
	ResetToggle: (row: TToggleRow) -> (),
	AskResetAll: () -> (),
	CancelResetAll: () -> (),
	ConfirmResetAll: () -> (),
	-- A slot begins waiting for a key.
	Listen: (row: TKeybindRow, slot: number) -> (),
	ClearKey: (row: TKeybindRow, slot: number) -> (),
	ResetKeybind: (row: TKeybindRow) -> (),
}

return nil
