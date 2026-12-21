-- The free trial's toast's state and actions, shared by TrialsController and its view (Toast).
export type Source<T> = (() -> T) & ((value: T) -> T)

-- The offer it tells of, as its card draws it: its title, picture (an EIcons name) and colour, and how long its trial
-- lasts in hours.
export type TOfferLook = {
	Title: string,
	Picture: string,
	Accent: Color3,
	Hours: number,
}

export type TToastState = {
	-- Screen px per design px.
	Scale: Source<number>,
	-- UiClock time, written while the toast is up or moving.
	Now: Source<number>,
	Look: Source<TOfferLook?>,
	-- When it came in and when it last left: it is up while ShownAt is the later. Answer: how it left ("Try" lifts it
	-- away; "Close" and "Aside" slide it out).
	ShownAt: Source<number>,
	GoneAt: Source<number>,
	Answer: Source<string>,
	-- When the light last crossed TRY.
	CallAt: Source<number>,
	-- Page px from the screen's right edge to where a card on the right ends (LobbyController's), nil until laid out.
	RightMargin: Source<number?>,
}

export type TToastActions = {
	Try: () -> (),
	Close: () -> (),
}

return nil
