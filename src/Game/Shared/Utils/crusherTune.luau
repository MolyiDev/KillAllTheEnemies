-- The Crusher's numbers both sides read (EventsService/Kinds/Crusher decides, Utils/crusherShow draws): the press's
-- size and heights over its floor, the beats of a slam, and what a slam pays by the bodies under its plate. Studs and
-- game seconds. The button's aim (Data/Enemies/CrusherButton's AimPieces) is BUTTON_* here: change them together.
local crusherTune = {}

-- The game draws the press SCALE times its file (crusherPieces), and every size below is its file's times this. Its
-- file is painted at 22 pixels a stud (Assets/models/Events/Crusher), so it is drawn at the game's 8 a stud (Models.md
-- 90): another scale is a repaint at 8 x SCALE. Twice the 11 / 8 it was since the crowd stands spaced (2026-12-14): a
-- plate half that wide caught a quarter of the bodies it was made to (tools/lune/swarm.luau PLATE=), and the user
-- wants a slam to take a big piece of the crowd.
local SCALE = 11 / 8 * 2
crusherTune.SCALE = SCALE

crusherTune.Size = table.freeze({
	-- Its plate: PLATE_HALF out each way (square to the world), PLATE_THICK thick, its bottom PLATE_UP over the floor
	-- while it hovers (a crowd walks under it). What it crushes is its square, PLATE_PAD wider, from the floor to
	-- PLATE_UP over it (and CRUSH_BELOW under: a step down still under it).
	PLATE_HALF = 10 * SCALE,
	PLATE_THICK = 2.4 * SCALE,
	PLATE_UP = 12 * SCALE,
	PLATE_PAD = 1 * SCALE,
	CRUSH_BELOW = 3 * SCALE,
	-- Its hull hovers from HULL_BOTTOM to HULL_TOP over the floor, HULL_HALF out each way.
	HULL_BOTTOM = 21 * SCALE,
	HULL_TOP = 26 * SCALE,
	HULL_HALF = 5.5 * SCALE,
	-- The button on a mast over its top, the thing shot (CrusherButton's one aim piece): from BUTTON_BOTTOM,
	-- BUTTON_TALL tall, BUTTON_RADIUS round. On the mast it showed over the hull's edge from about 17 studs off (an eye
	-- 5 over the floor, at SCALE 1); on the hull's top it hid behind it until 56.
	BUTTON_BOTTOM = 32.5 * SCALE,
	BUTTON_TALL = 4 * SCALE,
	BUTTON_RADIUS = 2.8 * SCALE,
	-- The room it needs over its floor: its plate's square and all of its height.
	ROOM_TALL = 38 * SCALE,
})

crusherTune.Timing = table.freeze({
	-- From its warning to its landing (its plate hits the floor first: a crush of its own, paying nothing).
	FALL = 2.8,
	-- After a crush the plate holds HOLD on the floor, then rises over RISE; then it charges CHARGE, its gauge filling,
	-- and is armed: shot, it winds up WINDUP and slams; left ARMED unshot, it slams on its own.
	HOLD = 0.55,
	RISE = 1.5,
	CHARGE = 5,
	ARMED = 6,
	WINDUP = 0.3,
	-- How many slams it makes before it lifts off (its landing not counted).
	SLAMS = 4,
})

crusherTune.Pay = table.freeze({
	-- A slam's share of the whole event's pay, with FULL bodies under it: each slam is 1 / SLAMS of it; fewer pay less
	-- by (count / FULL) ^ CURVE (5 pay about a twentieth, 15 a third, on the plate of SCALE 1), more pay more up to MOST
	-- times it. FULL grows with the plate's area, so a crowd as thick pays as it did under the plate of SCALE 1, and
	-- with how thick the crowd stands: spaced (2026-12-14), a plate as wide covers a quarter of the bodies it did
	-- (tools/lune/swarm.luau PLATE=: 24 to 30 under the plate of 11 / 8, 115 to 125 before), so FULL is that share.
	-- At SCALE now its plate covers about 100 at most, as before: a full slam is about half of that, as it was.
	FULL = 30 * SCALE * SCALE * 0.23,
	CURVE = 1.6,
	MOST = 1.6,
})

-- What a slam with `count` bodies under it pays, as a share of a slam's full pay (0 for none).
function crusherTune.Share(count: number): number
	if count <= 0 then return 0 end
	local pay = crusherTune.Pay
	return math.min((count / pay.FULL) ^ pay.CURVE, pay.MOST)
end

-- How good a slam of `count` bodies was, by how much it paid: 0 a few (or none), 1 about a sixth of a full slam, 2
-- nearly half, 3 a full one or more.
function crusherTune.Tier(count: number): number
	local share = crusherTune.Share(count)
	if share >= 1 then return 3 end
	if share >= 0.45 then return 2 end
	if share >= 0.15 then return 1 end
	return 0
end

local WORDS = table.freeze({ [0] = "SQUISH", "CRUSH!", "BIG CRUSH!", "MEGA CRUSH!" })

-- The word a slam of `count` bodies earns, by its tier: MISS! for none.
function crusherTune.Word(count: number): string
	if count <= 0 then return "MISS!" end
	return WORDS[crusherTune.Tier(count)]
end

return table.freeze(crusherTune)
