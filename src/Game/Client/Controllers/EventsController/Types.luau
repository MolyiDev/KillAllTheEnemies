-- The contract every kind of the run's events answers on this client (Kinds/*, one for each of EventsService's kinds,
-- picked by init.luau from its KINDS table). A kind owns its event's drawing and state and listens to its own network
-- events and the signals only it needs (targetHits); init.luau owns the Ignis lifecycles and the frame step and hands
-- the step on. What the HUD reads of one (its Bar, OnStarted, OnEnded, EOutcome) is its own: each event's panel
-- differs.

export type TEventKind = {
	-- Once a frame (PreRender).
	Step: () -> (),
}

return nil
