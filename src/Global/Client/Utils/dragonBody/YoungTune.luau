-- How the young dragon goes under a rider (Dragon Ride): every number of its gaits and of what its body does about them.
-- Measured first (Animations.md 91): a cheetah's stride filmed at 1,200 a second beside its own clock, a horse's trot. The big
-- one's studs (YoungRest.Unit of the world's), seconds, degrees; a round is once all four feet, 0 as the left hind lands.
return table.freeze({
	-- Slower than STILL (the world's studs a second) it stands. Its pace is taken this quickly, and where it is heading is
	-- felt AHEAD seconds ahead: a stick pushed home is a gallop from its first step.
	STILL = 1.2,
	PACE_RATE = 16,
	COURSE_RATE = 14,
	AHEAD = 0.09,
	-- It turns after its rider's way.
	TURN_RATE = 10,
	TURN_EASE = 16,
	TURN_MOST = 8.5,
	-- Under these paces it walks, trots; past them it gallops. A gait is kept until it is this far out of it.
	WALK_TO = 8.5,
	TROT_TO = 15,
	KEEP = 1,
	-- How quickly one gait's body becomes the next's, and its feet's beat.
	SHAPE_RATE = 9,
	BEAT_RATE = 9,
	-- By pace: seconds a round, the share of it a foot stands. Few and long, a little slower than the Ghost Fox's (0.8 rounds a
	-- second and 0.032 for each stud a second more; the user, of 2.1 at a run: "I think it goes too fast"): 1.45 a second at 22
	-- studs a second, 15 studs each. A foot stands through 3 to 4 of its own studs whatever the pace, which its legs reach:
	-- the rest of a round is air. (Stood longer, it went down on its belly to reach.)
	WALK = table.freeze({
		PACE = table.freeze({ 2, 5, 8 }),
		CYCLE = table.freeze({ 1.24, 1.16, 1.09 }),
		STAND = table.freeze({ 0.66, 0.59, 0.51 }),
	}),
	-- (Sidelong and backward it trots at any pace.)
	TROT = table.freeze({
		PACE = table.freeze({ 8, 13, 20, 28, 36, 53 }),
		CYCLE = table.freeze({ 1.04, 0.95, 0.84, 0.75, 0.68, 0.55 }),
		STAND = table.freeze({ 0.48, 0.35, 0.26, 0.2, 0.16, 0.14 }),
	}),
	GALLOP = table.freeze({
		PACE = table.freeze({ 15, 19, 26, 36, 53, 70 }),
		CYCLE = table.freeze({ 0.93, 0.87, 0.79, 0.69, 0.56, 0.5 }),
		STAND = table.freeze({ 0.26, 0.21, 0.165, 0.135, 0.11, 0.1 }),
	}),
	-- How big its body's own bounds are, by pace.
	BOUND_PACE = table.freeze({ 15, 26, 36, 53 }),
	BOUND = table.freeze({ 0.62, 0.86, 1, 1.04 }),
	-- Galloping, a hind foot stands this many times as long as a hand.
	DRIVE = 1.3,
	-- When each lands: left hand, right hand, left hind, right hind. A walk is hind, hand, hind, hand; a trot the two across
	-- from each other; a gallop hinds, air (stretched), hands, air (gathered), the leading side's this much after the other's.
	WALK_ON = table.freeze({ 0.22, 0.72, 0, 0.5 }),
	TROT_ON = table.freeze({ 0.5, 0, 0, 0.5 }),
	GALLOP_ON = table.freeze({ 0.5, 0.5, 0.05, 0.05 }),
	HAND_LEAD = 0.06,
	HIND_LEAD = 0.05,
	-- Where a foot stands in the middle of its stand, off under its shoulder or hip: walking, trotting, galloping (ahead), and
	-- how far out.
	HAND_ON = table.freeze({ 0.4, 0.5, 0.6 }),
	HIND_ON = table.freeze({ -0.3, -1, -0.5 }),
	HAND_OUT = table.freeze({ 2, 1.95, 1.95 }),
	HIND_OUT = table.freeze({ 3.1, 3.8, 3.3 }),
	-- A hind foot goes by the hand of its side with this much between them across, the hand led in under the chest (no nearer the
	-- middle than IN) and the hind foot round it: from FAR down to NEAR between them ahead (a paw is 3 long and 3 wide).
	APART = 3.5,
	IN = 1.85,
	NEAR = 4.4,
	FAR = 5.6,
	-- Sidelong and backward a foot stands through no more than this, so that no paw comes over another.
	ACROSS = 2.4,
	BACKWARD = 3,
	-- What a paw takes on the floor.
	WIDE = 3.65,
	LONG = 3.6,
	-- A standing foot nearer the middle than this, or this near the other of its side, is taken up early.
	ASTRAY = 1.6,
	PASSED = 3,
	-- And a hand left behind this far back.
	LEFT = 0.7,
	-- How high each is carried.
	HAND_UP = table.freeze({ 1.5, 2.4, 2.8 }),
	HIND_UP = table.freeze({ 0.95, 1.5, 2.8 }),
	-- How much of its claws' and wrist's own roll it does.
	ROLL = table.freeze({ 0.55, 0.8, 1 }),
	-- Of the ground's going by, how much a foot let go of goes on with, and one coming down is already going with (it is drawn
	-- back as it lands: no skid).
	-- (Hands, hind feet: neither goes far toward the other.)
	FOLLOW = table.freeze({ 0.45, 1.75 }),
	RETRACT = table.freeze({ 1.05, 0.4 }),
	SWING_MOST = 18,
	-- And sidelong, of that.
	SIDELONG = 0.12,
	-- The quickest a whole way is ever gone (a foot behind its beat).
	HURRY = 0.19,
	-- Standing: a foot this far off its place (a turned one counts by its turn) steps back to it, and how long that takes.
	OFF = 0.5,
	OFF_LATE = 0.16,
	-- (This far off it goes at once, whoever else is up.)
	HOP = 1.7,
	STEP = 0.27,
	STEP_QUICK = 0.14,
	-- A stop: its paws skid this share of the ground, this long at the most.
	SKID = 0.5,
	SKID_SECONDS = 0.24,
})
