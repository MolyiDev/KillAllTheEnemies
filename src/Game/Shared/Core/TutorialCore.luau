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
	-- The intro's dig (shots 1 and 2, before the station): the first hand out of the sand by Mira's boot, the dead
	-- climbing out all round Bravo, the T-Rex bursting out of his heap, his run at them, and the cut to the station.
	DigHand = 9,
	DigRise = 10,
	DigRex = 11,
	DigOver = 12,
	-- The T-Rex's run from the pit at Bravo: the dead in his way thrown down.
	DigCharge = 13,
})

-- Where the dig's first hand comes up: this far out from the third of Bravo's crystals (Mira's), away from their middle.
TutorialCore.DIG_HAND_OUT = 6
-- Where it comes up, from Bravo's middle and Mira's crystal (both sides work it out the same).
function TutorialCore.DigHand(bravo: Vector3, mira: Vector3): Vector3
	local out = (mira - bravo) * Vector3.new(1, 0, 1)
	out = if out.Magnitude > 1e-3 then out.Unit else Vector3.zAxis
	return mira + out * TutorialCore.DIG_HAND_OUT
end

-- What the server tells its player (Cutscenes.TutorialStep: the step, a place, a second place), each once, in order.
TutorialCore.ESteps = table.freeze({
	-- The caller's scan rings out over the field (at: Bravo's middle; to: Reyes's crystal).
	Scan = 2,
	-- The scan has found them: Reyes knocks from inside his crystal (at: the crystal), wherever the commander stands.
	Alive = 3,
	-- The stand in Bravo's place with the minigun while the Cannon comes round (at: Bravo's middle).
	Stand = 4,
	-- The T-Rex's charge in slow motion: the Cannon's prompt (at: where the T-Rex is).
	Charge = 5,
	-- The Cannon called: its scene (at: where it was called).
	Cannon = 6,
	-- The T-Rex down under the beam, the shard thrown out of his armor (at: his chest) straight to the commander.
	Down = 7,
	-- The shard in their hand (at: the commander).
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
	-- The first wave down: its Gold buys the Double Barrel from the same card (at: nothing).
	Upgrade = 14,
	-- The Double Barrel bought: a bigger wave to try it on (at: nothing), counted as the first.
	More = 15,
})

-- The tutorial's run, both sides: standing this near the pod's ramp foot holds EXTRACT; the pod falls this long (game
-- seconds) once told.
-- The Decoy out of the pod's door: where it lands in the pod's frame (out in front and off to the side the walk out's
-- camera looks down), and how long it stands, whatever bites it (the commander is out and watching for the last of it).
TutorialCore.DECOY_AT = Vector3.new(14, 0, -20)
TutorialCore.DECOY_LIFE = 10
-- The stand over Bravo while the Orbital Cannon charges (game seconds): the goal counts it down.
TutorialCore.STAND = 30
-- The first wave's bodies (TutorialService raises them, the goal counts them), and the second's, after the Double Barrel
-- (the user's, 2026-12-20: a few with the pistol, enough Gold for the next gun, then more to try it on).
TutorialCore.WAVE = 6
TutorialCore.MORE = 16
-- The shard's flight from the T-Rex's chest to the commander's hand (game seconds).
TutorialCore.SHARD_FLIGHT = 1.6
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
