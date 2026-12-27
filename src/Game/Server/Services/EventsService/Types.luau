-- The contract every kind of the run's events answers (Kinds/*, picked by init.luau from its KINDS table). A kind owns
-- its event's state and listens to its own EnemiesService signals; init.luau owns when one comes, the one-at-a-time and
-- boss rules, the upgrade pod's hold and the index's signals, and steps every kind once a frame.

export type TEventKind = {
	-- The kind's name: the console's `event` word picks it by this.
	Name: string,
	-- Never a kind of the last event's group twice in a row (the hunt and the shower share "Dig").
	Group: string,
	-- The first wave it can come on (the events themselves begin at init.luau's FIRST_ROUND).
	FirstRound: number,
	-- The events (Data/Events ids) it can run: with every one of them switched off (SwitchesCore) the kind never comes.
	Events: { number },
	-- Starts it now, for wave `round`; `choice` is the console's pick among its variants (Treasure: an enemy's data
	-- id). Returns whether it is done with: false to try again later (nobody standing, no floor, no room), and then
	-- why, for the console (nil: no word of its own). `complete` is told of each player it paid as it ends, unless the
	-- run ended with it: they completed it (the index's count).
	Start: (complete: (player: Player) -> (), round: number, choice: number?) -> (boolean, string?),
	-- The event (Data/Events id) it is running, nil when none.
	Running: () -> number?,
	-- The game clock its last end's show plays to (a prize paid out and its chest sunk, a wreck smoking and sunk), 0 for
	-- none: init.luau holds the boss, the upgrade pod and the next event until then, as while it runs.
	Settles: () -> number,
	-- Catches a player who came into the run up on it (no-op when it is not running).
	SendState: (player: Player) -> (),
	-- Once a frame while the match runs, with the match's game clock and the real `dt`.
	Step: (now: number, dt: number) -> (),
	-- Every frame while the wave is fought out and only this event holds it open (init.luau's hurry): it ends as if waited
	-- out, paying in full. Nil for one that still asks something of the player or hunts them (a treasure to catch, a
	-- totem to break, mounds to dig, the potato to pass, the boulder to dodge, the siege's rush): its prize is never
	-- handed over.
	Hurry: (() -> ())?,
	-- The console's `event clear`: it ends now (no-op when it is not running).
	Sink: () -> (),
	-- The run ended: everything of it is gone at once.
	Stop: () -> (),
}

return nil
