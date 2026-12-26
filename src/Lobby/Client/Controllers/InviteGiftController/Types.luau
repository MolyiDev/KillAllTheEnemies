-- The surprise gift's toast: its state and actions, shared by the controller and its view.

export type Source<T> = (() -> T) & ((value: T) -> T)

-- The friend the toast names, or nil for any friend (none could be picked): Roblox's invite screen then lists them.
export type TFriend = {
	UserId: number,
	Username: string,
	IsOnline: boolean,
}

export type TToastState = {
	-- Screen px per design px.
	Scale: Source<number>,
	-- UiClock time, written only while something moves.
	Now: Source<number>,
	Friend: Source<TFriend?>,
	-- What the friend's first join pays (Invites.Gift).
	Gems: Source<number>,
	-- When it came in and when it last left (UiClock time): it is up while ShownAt is the later. Answer: how it left
	-- ("Invite" lifts it away; "Close", and "Aside" for its time running out or a screen covering it, slide it out).
	ShownAt: Source<number>,
	GoneAt: Source<number>,
	Answer: Source<string>,
	-- The light crossing INVITE while it waits.
	CallAt: Source<number>,
	-- Page px from the screen's right edge to where the card ends (level with the top bar's Settings button), nil
	-- until the lobby has it.
	RightMargin: Source<number?>,
}

export type TToastActions = {
	Invite: () -> (),
	Close: () -> (),
}

return nil
