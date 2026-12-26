-- The new emote's toast's state and actions, shared by EmoteToastController and its view (Toast).
export type Source<T> = (() -> T) & ((value: T) -> T)

export type TToastState = {
	-- Screen px per design px.
	Scale: Source<number>,
	-- UiClock time, written while the toast is up or moving.
	Now: Source<number>,
	-- The emote it tells of (a data Id, 0 before the first).
	Emote: Source<number>,
	-- When it came in and when it last left: it is up while ShownAt is the later. Answer: how it left ("Try" lifts it
	-- away; "Close" and "Aside" slide it out).
	ShownAt: Source<number>,
	GoneAt: Source<number>,
	Answer: Source<string>,
	-- When the light last crossed TRY IT.
	CallAt: Source<number>,
	-- Page px from the screen's right edge to where a card on the right ends (LobbyController's), nil until laid out.
	RightMargin: Source<number?>,
}

export type TToastActions = {
	Try: () -> (),
	Close: () -> (),
}

return nil
