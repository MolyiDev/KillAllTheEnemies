-- The contract every mission answers (Kinds/*, picked by init.luau by its data's Name). A kind owns its mission's pieces
-- and their state; init.luau owns which mission the run has, when a stage comes, what the rests wait for and the word
-- every client is sent. A stage is apart from the run's events: whatever event, upgrade pod or boss comes while it
-- stands comes on top of it, so a kind keeps its pieces off theirs (mapRoom.Hold) and eases off under a boss and through
-- a rest (one comes after every boss, the mission done or not).

export type TMissionKind = {
	-- The mission's data Name.
	Name: string,
	-- The kind of the run's events (EventsService, by its Name) that never comes while the run has this mission still to
	-- do: one that would be taken for its own pieces.
	Without: string?,
	-- How many of the mission's Count are done.
	Done: () -> number,
	-- Whether the mission is done, for one its last stage does not finish (the T-Rex: he has to fall): done as this turns
	-- true, whatever stages are left. nil: done with its last stage.
	IsWon: (() -> boolean)?,
	-- A stage over with its work not done comes again this many waves later. nil: at once.
	ComesBack: number?,
	-- Lets stage `index` come now. Returns whether it did: false to try again later (nobody standing, no room), and why.
	Start: (index: number) -> (boolean, string?),
	-- Whether a stage is on.
	IsOn: () -> boolean,
	-- The game clock its last stage's end's show plays to, 0 for none: a rest its end brings waits for it.
	Settles: () -> number,
	-- Catches a player who came into the run up on the stage on.
	SendState: (player: Player) -> (),
	-- Once a frame while the run has it, with the match's game clock and the real `dt`.
	Step: (now: number, dt: number) -> (),
	-- The console's `mission next`: the stage on ends as done, paying nobody.
	Sink: () -> (),
	-- The ground is about to change under it (DeepService): what stands leaves as it does when it is done, paying nobody and
	-- counted as nothing, so its stage comes again on ground that lasts. nil: nothing of it can be in the way.
	Leave: (() -> ())?,
	-- Stands what is on the map from the mission's start, once (asked again it does nothing): for its opening scene, before the
	-- run begins, and as it begins, after Reset. nil: nothing is.
	Lay: (() -> ())?,
	-- Nothing done and nothing standing: a run begins with it, or ends, or has it taken off.
	Reset: () -> (),
}

return nil
