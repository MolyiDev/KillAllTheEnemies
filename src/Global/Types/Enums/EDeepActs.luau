-- What the map after wave 20 does (Deep.Told, a u8: the game network's last event): DeepService says it, DeepController
-- draws it. In brackets what the event's number, place and seconds are.
return table.freeze({
	-- The run's stage is this from now on (number: the stage, 0 the map as it was; seconds: how long ago it began to come,
	-- for who comes in later).
	Stage = 0,
	-- The ground lies still and is baked again: each client bakes its own grid.
	Bake = 1,
	-- To one player: their body is thrown clear of ground about to break (place: the floor they land on; seconds: the flight).
	Throw = 2,
	-- A burst of lava comes up (number: its id; place: its middle on the floor; seconds: its warning).
	Burst = 3,
	-- The ground of a level of the Core's flood goes under (number: the level; seconds: its warning, under 0 how long ago it
	-- went).
	Flood = 4,
	-- The flood runs back, all of it.
	Ebb = 5,
	-- A strip of floor is torn out, lava where it was for DeepCore.TEAR_SECONDS (number: the ground's Tear row; place: its
	-- middle; seconds: until it goes).
	Tear = 6,
	-- The tide of a giant's fight (coreTide) is at a phase from now on (number: the giant's in the run; place: the phase in X,
	-- coreTide.EPhases; seconds: how long ago it began).
	Tide = 7,
	-- A platform of it sinks (number: the platform; place: where it is; seconds: how long ago it was told, its warning included).
	Sink = 8,
	-- What is left of a downed body is thrown elsewhere, where a revive will stand them (number: the body's InstanceId; place: the
	-- floor it comes down on; seconds: its flight).
	Pile = 9,
})
