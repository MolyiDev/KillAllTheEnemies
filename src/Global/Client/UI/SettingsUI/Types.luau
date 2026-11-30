-- What the settings screen reads and asks for. SettingsController owns the sources and writes them; the views only
-- read them and call the actions.
export type Source<T> = (() -> T) & ((value: T) -> T)

export type TVolumeRow = {
	Id: number,
	Label: string,
	Default: number,
	-- A whole percent.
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
	-- Its section on the screen, by its place down the list (1 is the volumes').
	Section: number,
	IsOn: Source<boolean>,
	-- The UiClock time it was last flipped by hand, and last sent home by its reset button.
	ChangedAt: Source<number>,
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

	Volumes: { TVolumeRow },
	Toggles: { TToggleRow },
	-- The row the pad's selection is on, by its place down the screen (the volumes, then the toggles); 0 for none.
	PickedRow: Source<number>,
	-- The UiClock time a change was last sent to be saved.
	SavedAt: Source<number>,
}

export type TActions = {
	Close: () -> (),
	-- A slider under the hand: heard at once, saved when it is let go.
	DragVolume: (row: TVolumeRow, percent: number) -> (),
	ReleaseVolume: (row: TVolumeRow) -> (),
	ResetVolume: (row: TVolumeRow) -> (),
	SetToggle: (row: TToggleRow, isOn: boolean) -> (),
	ResetToggle: (row: TToggleRow) -> (),
	AskResetAll: () -> (),
	CancelResetAll: () -> (),
	ConfirmResetAll: () -> (),
}

return nil
