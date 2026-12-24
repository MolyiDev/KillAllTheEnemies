-- Rescue Bravo's numbers both sides read (MissionsService/Kinds/Bravo decides, Utils/breakerShow and
-- MissionsController/Kinds/Bravo draw).
local breakerTune = {}

export type TAnger = { Count: number, Most: number, Answers: { number } }

-- Where the four crystals' middle and the breaker stand, by the map's name, and what the four are strung out toward
-- (TutorialCore.BravoCrystals). On the Fossil Dig they stand where the tutorial left them, to the stud (TutorialService/Field:
-- 70 west of the bones in the pit), the breaker south-west of them, by where the squad lands. The trader's stall comes
-- down on that same sand: in this mission it is set up elsewhere (StoryScenesCore.ShopBy). A map with none here takes open
-- floor near the squad.
breakerTune.SITES = table.freeze({
	FossilDig = table.freeze({
		Bravo = Vector3.new(-73.5, 22, 1.5),
		Faces = Vector3.new(-3.5, 22, 1.5),
		Breaker = Vector3.new(-92, 22, 62),
	}),
}) :: { [string]: { Bravo: Vector3, Faces: Vector3, Breaker: Vector3 } }
-- Studs between the two where a map has no site.
breakerTune.APART = 64

-- The order they are freed in (TutorialCore.BRAVO's numbers): Reyes first, then each opened clears the ray's way to the
-- next (Mira stands before Doc from the breaker, and Doc before Kane).
breakerTune.ORDER = table.freeze({ 1, 3, 4, 2 })
-- The pieces of its key, one a strike of its hammer.
breakerTune.PIECES = 3

-- Its body on the floor: what it walls and holds, and its pose's points in its own frame (rig.json): the trunnion the
-- fork tips about, how far its mouth is from it, and its base for a player to walk round.
breakerTune.FOOT = 7
breakerTune.HOLD = 13
breakerTune.PIVOT = 11.3
breakerTune.REACH = 17.3
-- A crystal's height the ray is aimed at, over its trooper's head.
breakerTune.AIM_UP = 11.5

-- Game seconds it falls for, and from its landing until its legs are in and it takes pieces.
breakerTune.FALL_SECONDS = 2.8
breakerTune.BOOT_SECONDS = 2.2
-- A piece's flight from its carrier into the fork.
breakerTune.FLY_SECONDS = 1.1

-- An opening's beats, game seconds from the last piece's locking in (Missions.BravoOpening): it tips and turns onto the
-- crystal, then charges and strikes once a piece (CHARGES: the seconds of each charge, its hammer wound back through it),
-- each strike's ray wider than the last and held until the next charge draws it down to a thread. The last charge is the
-- long one, and after its strike the ray swells until the crystal bursts. Then the fork stands up again.
breakerTune.AIM_AT = 0.4
breakerTune.AIM_SECONDS = 1.5
breakerTune.STRIKES = table.freeze({ 4, 7, 11.2 })
breakerTune.CHARGES = table.freeze({ 2, 1.8, 3.1 })
breakerTune.OPENS_AT = 14.4
breakerTune.RISE_SECONDS = 1.9
-- The game seconds its end's show plays: the burst, the trooper out and on their feet.
breakerTune.SETTLE_SECONDS = 3.2

-- The crystal's anger while it is opened, by which of the four openings it is (MissionsService/Kinds/Bravo): it raises Count
-- of the dead every RAISE_EVERY from FIRST_RAISE on, while fewer than Most of them stand, each half as many again an extra
-- player; and it answers the strikes in Answers, a crack out of its foot at whose end, ANSWER_SECONDS on, one of the big ones
-- climbs out.
breakerTune.FIRST_RAISE = 0.6
breakerTune.RAISE_EVERY = 1.9
breakerTune.ANSWER_SECONDS = 0.5
breakerTune.ANGER = table.freeze({
	table.freeze({ Count = 4, Most = 16, Answers = {} }),
	table.freeze({ Count = 6, Most = 24, Answers = {} }),
	table.freeze({ Count = 8, Most = 34, Answers = { 2 } }),
	table.freeze({ Count = 10, Most = 45, Answers = { 2, 3 } }),
}) :: { TAnger }

-- A trooper freed: how long they stand where they were before they go with the squad, and the walk's speed.
breakerTune.OUT_SECONDS = 2.4
breakerTune.WALK_SPEED = 20

return table.freeze(breakerTune)
