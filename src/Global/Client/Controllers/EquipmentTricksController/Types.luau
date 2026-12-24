-- What EquipmentTricksController hands a trick (Tricks/), and what a trick answers to: the code that draws one
-- TEquipmentTrick going off, on anybody's body, and keeps the local player's own state of it.
export type TTrick = {
	-- Something it does went off (TricksCore.FIRED) on `character`, at `at` (what Tricks.Fired says the point is), to
	-- `body` (its id on the wire) when it is about one.
	Fired: (what: number, character: Model, root: BasePart, at: Vector3, isSelf: boolean, body: number?) -> (),
	-- The local player's: ready in `seconds` (0 now, TricksCore.NOT_WORN no longer worn).
	Charged: ((seconds: number) -> ())?,
	-- Once a frame, after the bodies have moved.
	Step: ((dt: number, now: number) -> ())?,
	-- The local player's body came (or went, nil).
	SelfCharacter: ((character: Model?) -> ())?,
}

return nil
