-- The dragon's movement as the user passed it (Animations.md 90; Assets/models/Abilities/Dragon/anim/steer.py, whose names are
-- in brackets). Studs, seconds, degrees. No number here is changed without a film beside `versions/passed`.
local function degrees(values: { number }): { number }
	for index, value in values do
		values[index] = math.rad(value)
	end
	return table.freeze(values)
end

return table.freeze({
	-- Studs a second: a half pushed stick and while it breathes fire; a stick pushed home; in flight. How quickly it gets there.
	WALK = 8,
	RUN = 18,
	FLY = 48,
	GO = 15,
	STOP = 20,
	-- The fastest it turns, by its pace; from the spot with more than BIG_FROM to go; how hard it pushes into a turn.
	TURN_PACE = table.freeze({ 0, 4, 8, 13, 18 }),
	TURN = degrees({ 56, 48, 38, 38, 36 }),
	BIG = math.rad(84),
	BIG_FROM = math.rad(100),
	TURN_PUSH = math.rad(230),
	TURN_AIR = math.rad(46),
	AIR_PUSH = math.rad(70),
	-- Degrees it banks at the most.
	BANK = 30,
	-- Standing, the neck alone looks this far aside; past it the body comes round. As far as it brings the face, on the ground
	-- and flying; each joint's spring and share.
	LOOK_FREE = 38,
	NECK = 74,
	NECK_AIR = 42,
	NECK_RATE = table.freeze({ 6.5, 7.5, 8.5, 10, 15 }),
	NECK_SHARE = table.freeze({ 0.13, 0.17, 0.21, 0.24, 0.25 }),
	-- What it turns round, studs ahead of its middle, by its pace: its hips on the spot.
	PIVOT_PACE = table.freeze({ 0, 4, 18 }),
	PIVOT = table.freeze({ -2.3, -1.4, -0.8 }),
	-- On the spot the outer hand is set down this far ahead of the inner, which opens out behind it, and goes round it.
	CROSS = 1.2,
	OPEN = -0.6,
	ROUND = 1.1,
	LEAD = 6,
	TRAIL = 6,
	BEND = 8,
	LEAN_WALK = 4.5,
	LEAN_RUN = 13,
	TAIL = 4.6,
	-- The gaits, by pace [GAIT]: seconds a round of the four feet; the share of it a hand and a hind foot stand; how high each is
	-- carried; how far ahead of where they stand they work.
	GAITS = table.freeze({
		PACE = table.freeze({ 0, 3.85, 8, 12, 18 }),
		CYCLE = table.freeze({ 1.02, 1.62, 1, 0.86, 0.76 }),
		HAND = table.freeze({ 0.6, 0.62, 0.52, 0.41, 0.3 }),
		HIND = table.freeze({ 0.62, 0.66, 0.56, 0.43, 0.32 }),
		HAND_UP = table.freeze({ 1.35, 1.4, 1.3, 1.2, 1.15 }),
		HIND_UP = table.freeze({ 0.95, 0.95, 1, 1, 1 }),
		HAND_ON = table.freeze({ 0, 0.45, 0.3, 0.1, 0 }),
		HIND_ON = table.freeze({ 0, -0.3, -0.7, -0.9, -1.1 }),
	}),
	-- When each foot lands, of a round: left hand, right hand, left hind, right hind, walking (a lion's) and running (a gallop;
	-- LEAD_ON: how far the leading side's lands after the other's) [WALK_ON, RUN_ON].
	WALK_ON = table.freeze({ 0.16, 0.66, 0, 0.5 }),
	RUN_ON = table.freeze({ 0.3, 0.3, 0.85, 0.85 }),
	LEAD_ON = 0.05,
	-- Studs two feet keep between their middles: side by side, and one before the other [ROOM].
	ROOM_HANDS = table.freeze({ 3.8, 3.9 }),
	ROOM_HINDS = table.freeze({ 3.1, 3.9 }),
	ROOM_MIXED = table.freeze({ 2.9, 3.6 }),
	-- When Crash's slide is over and its feet are the planner's; when TakeOff is the player's to turn; a wingbeat's seconds; when
	-- its hind feet and its hands hit the floor in Crash; the breath's aim in flight over the clip's.
	DROP = 1.72,
	RISEN = 1.45,
	BEAT = 1.6,
	LAND_HIND = 1.04,
	LAND_FORE = 1.24,
	LIFTED = 36,
	-- When a wingbeat's stroke is at its foot (a share of it), and when TakeOff's and Crash's own are (seconds).
	STROKE = 0.55,
	STROKES_OFF = table.freeze({ 0.96, 1.8 }),
	STROKES_LAND = table.freeze({ 0.2, 0.66 }),
	-- The mouth of the flame from the head's joint, and the way it looks: studs of the rest pose (across, ahead, up).
	MOUTH = table.freeze({ 0, 2.9, -1 }),
	MOUTH_WAY = table.freeze({ 0, 1, -0.4 }),
	-- The real floor (the python's was flat): how quickly the body follows its height and lies along its slope, and the
	-- steepest it lies (degrees); how far ahead of the hind feet the hands stand; how far up and down a foot looks for a floor.
	GROUND_RATE = 12,
	SLOPE_RATE = 7,
	SLOPE_MOST = 24,
	SLOPE_SPAN = 5.6,
	STEP_MOST = 6,
	-- How far behind its middle the floor under its tail is looked for.
	TAIL_BACK = 11,
	-- Held by a wall: the pace it really makes is felt this quickly (a share a second).
	WALL_RATE = 12,
	-- Another player's: drawn toward the sent place and facing by this share a second; farther off than SNAP studs it is set there.
	PULL = 4,
	SNAP = 40,
	-- How far from the camera another player's is still worked out every frame, then 30 times a second, then 20; and 15 when it
	-- is behind the camera (past NEAR studs of it).
	FULL = 150,
	HALF = 300,
	NEAR = 45,
	-- Its meshes grow in steps of this share (each a rebuild), and of FAR_STEP past FULL studs.
	SIZE_STEP = 0.01,
	FAR_STEP = 0.04,
})
