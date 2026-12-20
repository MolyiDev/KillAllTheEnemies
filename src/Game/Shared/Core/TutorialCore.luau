-- The tutorial's story after the landing (PlanTutorial.md section 3), as both sides read it: the beats a client tells
-- (EBeats), the steps the server tells (ESteps) and the numbers both draw and check by.
local TutorialCore = {}

-- What a client tells the server (Cutscenes.TutorialBeat): the intro's, in order (the pod coming down, hitting, its door
-- open), then what the player did.
TutorialCore.EBeats = table.freeze({
	Coming = 1,
	Hit = 2,
	Open = 3,
	-- The Decoy pressed in the dark pod (or fired for them): thrown out of its door.
	Decoy = 4,
	-- The Cannon's prompt ran out unpressed: it is called for them.
	Cannon = 5,
	-- The pod home held at its door.
	Extract = 6,
	-- The escape's lift-off: the ring of the dead round the pod flattened by its blast.
	Lift = 7,
	-- The escape's cut inside the pod: the dig emptied for its last look (nobody there but the wind).
	Clear = 8,
})

-- What the server tells its player (Cutscenes.TutorialStep: the step, a place, a second place), each once, in order.
TutorialCore.ESteps = table.freeze({
	-- The first wave is down: Bravo is looked for through a stretch of killing (at: nothing).
	Find = 1,
	-- The caller's scan rings out over the field (at: Bravo's middle; to: Reyes's crystal).
	Scan = 2,
	-- The commander's hand is on Reyes's crystal, and Reyes knocks (at: the crystal).
	Alive = 3,
	-- The stand in Bravo's place with the minigun while the Cannon comes round (at: Bravo's middle).
	Stand = 4,
	-- The T-Rex's charge in slow motion: the Cannon's prompt (at: where the T-Rex is).
	Charge = 5,
	-- The Cannon called: its scene (at: where it was called).
	Cannon = 6,
	-- The T-Rex down under the beam, the shard thrown out of his armor (at: his chest; to: where it lands).
	Down = 7,
	-- The shard taken (at: the commander).
	Shard = 8,
	-- One pod home (at: where it lands; to: a point its door faces).
	OnePod = 9,
	-- In the pod: the escape's scene, then the results.
	Escape = 10,
	-- The Decoy popped out of the pod's door and took every monster on the dig with it (at: where it stood).
	Cleared = 11,
	-- Out of the pod: the first weapon is bought from its card (at: nothing).
	Buy = 12,
	-- The first wave comes at the commander (at: nothing): TutorialCount counts it down.
	Wave = 13,
})

-- The tutorial's run, both sides: walking this near the shard takes it; standing this near the pod's ramp foot holds
-- EXTRACT; the pod falls this long (game seconds) once told.
TutorialCore.SHARD_REACH = 5
-- The first wave's bodies (TutorialService raises them, the goal counts them).
TutorialCore.WAVE = 24
TutorialCore.SHARD_FLIGHT = 1.3
TutorialCore.POD_REACH = 10
TutorialCore.POD_FALL = 4.2
-- The four in Bravo's crystals, in the field's first four: Reyes, who knocks, is the first.
TutorialCore.BRAVO = table.freeze({ "REYES", "KANE", "MIRA", "DOC" })
-- How much bigger than the meteor shower's Bravo's four crystals stand, a trooper's body inside each.
TutorialCore.BRAVO_SIZE = 2.3
-- The violet of the dig's crystals and the green of the T-Rex's (his stones, his guards' light: TRex's paint).
TutorialCore.VIOLET = Color3.fromRGB(176, 104, 255)
TutorialCore.GREEN = Color3.fromRGB(96, 255, 140)
-- The Cannon's scene (real seconds from the press: StationController/Cannon's): the slow motion lets go as its salute
-- ends, and the beam lands (its TargetSeconds of game time after the call, most of it run out at SLOW_SCALE) as it
-- does. Change it with Cannon's beats.
TutorialCore.CANNON_SECONDS = 9.35
TutorialCore.CANNON_OUT = 0.5
-- The slow motion under the T-Rex's charge: this share of the speed, held until the Cannon is called.
TutorialCore.SLOW_SCALE = 0.11
-- The escape's scene (real seconds), held as a cutscene: the lift-off, the climb, the window, the dig, the results.
TutorialCore.ESCAPE_SECONDS = 34

return table.freeze(TutorialCore)
