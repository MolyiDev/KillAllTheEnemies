-- The title toast's state and actions, shared by the controller and its view.
export type Source<T> = (() -> T) & ((value: T) -> T)

export type TToastState = {
	-- Screen px per design px.
	Scale: Source<number>,
	-- UiClock time, written while the toast is up or moving (its title moves on it).
	Now: Source<number>,
	-- The title it shows (an Id), and how many more came with it.
	Title: Source<number>,
	More: Source<number>,
	-- When it came in and when it last left: it is up while ShownAt is the later. Answer: how it left ("Wear" lifts it
	-- away; "Close" and "Aside" slide it out).
	ShownAt: Source<number>,
	GoneAt: Source<number>,
	Answer: Source<string>,
	-- Page px from the screen's right edge to where a card on the right ends (LobbyController's), nil until laid out.
	RightMargin: Source<number?>,
}

export type TToastActions = {
	Wear: () -> (),
	Close: () -> (),
}

return nil
