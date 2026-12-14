-- The titles' client state: TitlesController owns and writes it, from Titles.Sync and the hand.
export type Source<T> = (() -> T) & ((value: T) -> T)

export type TTitlesState = {
	-- From Titles.Sync: the title worn (0 for none; a wear pressed shows at once, before the answer), the owned ones
	-- and those of them already shown in the locker's list (Id -> true), and how far each goal has got, in
	-- TitlesCore.TITLES' order. IsLoaded: the first answer has come.
	Worn: Source<number>,
	Owned: Source<{ [number]: boolean }>,
	Seen: Source<{ [number]: boolean }>,
	Progress: Source<{ number }>,
	IsLoaded: Source<boolean>,
	-- When the title worn last changed by a press (UiClock time): the locker's row and preview play it.
	WornAt: Source<number>,
}

return nil
