-- What the free rewards screen reads and asks for. FreeRewardsController owns the sources and writes them; the views
-- only read them and call the actions.
export type Source<T> = (() -> T) & ((value: T) -> T)

-- A step's button: Go (not done, nothing asked), Asked (the like, or notifications not seen on, asked for in this
-- visit: its claim opens in the next), Ready (asked for in an earlier visit: claim it), Waiting (Roblox's prompt is up or the claim is out),
-- Done (claimed).
export type TStepStatus = "Go" | "Asked" | "Ready" | "Waiting" | "Done"

export type TStepState = {
	Status: Source<TStepStatus>,
	-- UiClock time it was claimed (its card's flash, ring, stamp and Gems), -math.huge for not this visit.
	DoneAt: Source<number>,
	-- UiClock time a press was turned down or asked again (its card shakes, its line pops).
	NudgedAt: Source<number>,
}

export type TFreeRewardsState = {
	Scale: Source<number>,
	-- UiClock time, written only in frames where a gesture plays (the controller's motion window).
	Now: Source<number>,
	-- UiClock time for the idle loops (the bobs, the waiting dots, the prize's breath and its light running across the
	-- steps), written every frame while the screen is up: what idles never ticks every gesture with it.
	Breath: Source<number>,
	IsOpen: Source<boolean>,
	-- UiClock time the screen was last opened or shut.
	ToggledAt: Source<number>,

	Steps: { TStepState },
	-- The prize: whether it is claimed, out (claim sent), and the UiClock time it was claimed and every step became done.
	IsGrandDone: Source<boolean>,
	IsGrandWaiting: Source<boolean>,
	GrandAt: Source<number>,
	-- The gun is out of the prize's card, being revealed (weaponReveal): GrandAt is the moment it is back.
	IsGunOut: Source<boolean>,
	ReadyAt: Source<number>,
	-- UiClock time a press on the prize before every step is done (its slab shakes, the steps not done call).
	GrandNudgedAt: Source<number>,

	-- The line under the steps: a hint, a refusal or a cheer, popped in on each change.
	Message: Source<string>,
	MessageKind: Source<"Hint" | "Bad" | "Good">,
	MessageAt: Source<number>,
}

export type TFreeRewardsActions = {
	Close: () -> (),
	-- A step's button (FreeRewardsCore.STEPS' index), or the prize's (FreeRewardsCore.GRAND).
	Press: (index: number) -> (),
}

return nil
