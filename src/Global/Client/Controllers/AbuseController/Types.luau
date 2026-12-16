-- What each thing an admin sets loose answers to AbuseController, which owns the network, the clock and the bodies.

-- The admin who did it and what it was asked to do.
export type TStart = {
	Seconds: number,
	Amount: number,
	-- Whose it is, for one that is personal.
	Players: { Player },
}

export type TEffect = {
	-- Begins, or begins over with another start.
	Start: (start: TStart) -> (),
	Stop: () -> (),
	-- Every frame from its start until it answers false: after Stop it may still be leaving.
	Step: (now: number, dt: number) -> boolean,
	-- `player`'s body came in, while it runs.
	BodyAdded: ((player: Player, character: Model) -> ())?,
}

return nil
