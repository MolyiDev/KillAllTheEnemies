-- The Gargoyle bundle's show (show.luau plays it, render.sh films it): the class's moves across the shop's hero card,
-- all of them thrown out over the picture's side (the card's right, back into the field). The Gargoyle flies in on its
-- stone wings, a rock forming over its open palm out of the floor's stones; three Stone Wards crash down among the
-- crowds walking in, and those that walk past them stop to bite the stone and break their teeth; three throws of the
-- Boulder, each rock bigger than the last, the third pressed in its window and snapped whole; Shatter, the Gargoyle and
-- every statue bursting open with shards into the crowds round them; Awakening, the roar, a fourth statue crashing down
-- and all four tearing free of their plinths and swooping onto the crowds; and the ending, turned to the lens: hovering
-- on its beating wings with the eighth rock, the boulder, floating over its palm, snapped whole with a burst of light
-- as the statues sit back down behind it. The lobby theatre's scene (GargoyleCase.luau) plays the same beats.
--
-- Everything here is data: change a beat's time or place, a zombie, a lens key, and render again. Positions are
-- studs on the floor (the lens looks from +Z toward -Z, so +X is the card's right); times are seconds of the scene.
local V = Vector3.new

local KINDS = {
	Mummy = "Basic",
	Cat = "Fast",
	Croc = "Slammer",
	Statue = "Exploding",
}
-- A monster of the match climbing out of the floor at `at` at `delay` and coming at the hero at `speed` (to `goal`
-- first, when given), walking to `near` short of it before it creeps into reach; `isStill`: it keeps off the hero
-- (marching to its goal) until `chaseAt`.
local function zombie(
	kind: string,
	at: Vector3,
	goal: Vector3?,
	speed: number?,
	delay: number?,
	near: number?,
	isStill: boolean?,
	chaseAt: number?
)
	return {
		Kind = kind,
		Data = KINDS[kind],
		At = at,
		Goal = goal,
		Speed = speed,
		Delay = delay,
		Chase = not isStill,
		Near = near,
		ChaseAt = chaseAt,
	}
end

-- What the field is laid out from, and the way the Gargoyle casts over it: across to the picture's side (the card's
-- right), a little back into the field, so the lens sees it three quarters on and every throw crossing the picture.
local HOME = V(0, 0, 0)
local AHEAD = V(0.92, 0, -0.39).Unit
local function ahead(studs: number, aside: number?): Vector3
	return HOME + AHEAD * studs + V(-AHEAD.Z, 0, AHEAD.X) * (aside or 0)
end
-- Where it hovers for its casts: up the line from HOME, so it and its throws' bursts fit the picture's side together,
-- clear of the card's words (Assets/ui/shop/show/framing.py).
local PERCH = ahead(6)
-- The statues' spots: across the field in front of it, the crowds walking in past them.
local WARD_1 = ahead(22, -5)
local WARD_2 = ahead(31, 6)
local WARD_3 = ahead(20, -16)
-- Where each rock is thrown: lanes between the statues (a rock goes through no statue), each burst far enough from the
-- statues' biters (the timed one reaches 23 studs).
local THROW_1 = ahead(40, -1) + V(0, 3, 0)
local THROW_2 = V(50, 3, -4)
local THROW_3 = V(45, 3, 7)
-- The ending: flown forward to the field's front, clear of the statues settling behind it, facing the lens (its last
-- keys' turn).
local FRONT = V(-4, 0, 4)
local LENS_WAY = V(math.sin(0.3), 0, math.cos(0.3))

return {
	Class = "Gargoyle",
	Seconds = 27.5,
	-- The closing loop (scene seconds): hovering on its wings with the boulder over its palm.
	Loop = { From = 21.8, Seconds = 6 },
	-- When the fight's leftover particles are cleared, the lens close on the Gargoyle.
	Clear = 21.0,
	FocusX = (1000 - 3) / 1770,
	Weapon = "Boulder",
	-- The class's wings, as the film's character wears them; the shop's live scene dresses the player's avatar in them.
	Worn = { "GargoyleWings" },
	Hero = { At = V(-18, 0, -16), Way = V(0.75, 0, 0.66).Unit, Scale = 1, Glide = true },
	Floor = {
		-- Every body climbs out on the opaque middle of the floor's picture (its middle 65% each way).
		Middle = V(24, 0, -18),
		Size = Vector2.new(170, 150),
		Color = Color3.fromRGB(70, 72, 82),
		Tint = Color3.fromRGB(96, 98, 110),
	},
	-- The Croc Brute stands the blows the Heavy it replaced did.
	Health = { Croc = 198 },
	-- Every body comes at the Gargoyle from where it drops in (none stands waiting): each crowd is put where it is on
	-- its way through the blow meant for it when that blow comes; those walking past a statue stop to bite it.
	Zombies = {
		-- The crowds the three statues land among.
		zombie("Mummy", ahead(36, -6), nil, 6, 0.3),
		zombie("Mummy", ahead(38, -3), nil, 6, 0.35),
		zombie("Cat", ahead(42, -7), nil, 8, 0.4),
		zombie("Mummy", ahead(37, -9), nil, 6, 0.45),
		zombie("Croc", ahead(39, -5), nil, 4.4, 0.3),
		zombie("Mummy", ahead(46, 7), nil, 6, 0.6),
		zombie("Statue", ahead(48, 4), nil, 6, 0.65),
		zombie("Mummy", ahead(47, 10), nil, 6, 0.7),
		zombie("Cat", ahead(52, 6), nil, 8, 0.75),
		zombie("Mummy", ahead(34, -18), nil, 5, 1.2),
		zombie("Mummy", ahead(36, -14), nil, 5, 1.25),
		zombie("Cat", ahead(38, -20), nil, 7, 1.3),
		-- The lanes the Boulder's three throws go down, each crowd in once the throw before it has burst.
		zombie("Mummy", ahead(44, -2), nil, 5, 2.6),
		zombie("Mummy", ahead(48, -1), nil, 5, 2.7),
		zombie("Croc", ahead(52, -3), nil, 4, 2.8),
		zombie("Mummy", ahead(56, 0), nil, 5, 2.9),
		zombie("Cat", ahead(55, -6), nil, 7, 3.0),
		zombie("Mummy", V(57, 0, -4), nil, 5, 5.3),
		zombie("Cat", V(58, 0, -1), nil, 7, 5.4),
		zombie("Mummy", V(56, 0, -8), nil, 5, 5.5),
		zombie("Statue", V(58, 0, -6), nil, 5, 5.6),
		zombie("Mummy", V(49, 0, 8), nil, 5, 7.15),
		zombie("Mummy", V(51, 0, 10), nil, 5, 7.0),
		zombie("Croc", V(50, 0, 5), nil, 4, 7.05),
		zombie("Cat", V(52, 0, 7), nil, 7, 7.1),
		-- The bodies that walk up to the statues and bite them, Shatter's shards' as it bursts: each in once the rocks'
		-- bursts near it are spent.
		zombie("Mummy", ahead(31, -9), nil, 5, 6.6),
		zombie("Mummy", ahead(32, -3), nil, 5, 6.7),
		zombie("Cat", ahead(34, -7), nil, 6, 6.8),
		zombie("Mummy", ahead(30, -21), nil, 5, 6.65),
		zombie("Croc", ahead(32, -18), nil, 4, 6.75),
		zombie("Mummy", ahead(29, -25), nil, 5, 6.85),
		zombie("Mummy", ahead(40, 1), nil, 5, 7.2),
		zombie("Statue", ahead(41, -3), nil, 5, 7.05),
		zombie("Mummy", ahead(39, 4), nil, 5, 7.15),
		zombie("Mummy", ahead(42, -1), nil, 5, 7.25),
		-- The crowds the awake statues swoop on, in once the shards are spent, back in the field and marching across it
		-- or in toward the Gargoyle (never off away from it: that read as lost), held short of it until the statues are
		-- home.
		zombie("Mummy", ahead(40, -16), ahead(40, 6), 2.6, 11, nil, true, 18),
		zombie("Mummy", ahead(42, -18), ahead(42, 4), 2.6, 11.05, nil, true, 18),
		zombie("Cat", ahead(38, -19), ahead(38, 3), 3, 11.1, nil, true, 18),
		zombie("Mummy", ahead(49, 14), ahead(49, -8), 2.6, 11.15, nil, true, 18),
		zombie("Croc", ahead(51, 16), ahead(51, -6), 2.2, 11.2, nil, true, 18),
		zombie("Mummy", ahead(47, 17), ahead(47, -5), 2.6, 11.25, nil, true, 18),
		zombie("Mummy", ahead(42, -26), ahead(30, -28), 2.6, 11.3, nil, true, 18),
		zombie("Statue", ahead(44, -28), ahead(32, -30), 2.6, 11.35, nil, true, 18),
		zombie("Mummy", ahead(40, -29), ahead(28, -31), 2.6, 11.4, nil, true, 18),
		zombie("Mummy", ahead(59, 18), ahead(57, 0), 2.6, 11.45, nil, true, 18),
		zombie("Cat", ahead(61, 15), ahead(59, -3), 3, 11.5, nil, true, 18),
		-- A crowd for each statue (four of them, the one that lands behind the Gargoyle too): with three, two statues
		-- came down on one spot (the user's, 2026-12-09).
		zombie("Mummy", ahead(28, 2), ahead(18, 12), 2.6, 11.2, nil, true, 18),
		zombie("Mummy", ahead(30, 4), ahead(20, 14), 2.6, 11.3, nil, true, 18),
		zombie("Cat", ahead(26, 5), ahead(16, 15), 3, 11.35, nil, true, 18),
		zombie("Mummy", ahead(31, 1), ahead(21, 11), 2.6, 11.45, nil, true, 18),
		-- The second wave they swoop on.
		zombie("Mummy", ahead(44, -6), ahead(36, 6), 2.6, 15, nil, true, 18),
		zombie("Mummy", ahead(46, -4), ahead(38, 8), 2.6, 15.05, nil, true, 18),
		zombie("Cat", ahead(42, -3), ahead(34, 9), 3, 15.1, nil, true, 18),
		zombie("Mummy", ahead(24, -30), ahead(14, -24), 2.6, 15.15, nil, true, 18),
		zombie("Croc", ahead(26, -32), ahead(16, -26), 2.2, 15.2, nil, true, 18),
		zombie("Mummy", ahead(22, -33), ahead(12, -27), 2.6, 15.25, nil, true, 18),
		zombie("Mummy", ahead(50, -8), ahead(54, 10), 2.6, 15.3, nil, true, 18),
		zombie("Mummy", ahead(52, -10), ahead(56, 8), 2.6, 15.35, nil, true, 18),
		zombie("Statue", ahead(48, -11), ahead(52, 7), 2.6, 15.4, nil, true, 18),
		zombie("Mummy", ahead(30, 6), ahead(24, 16), 2.6, 15.2, nil, true, 18),
		zombie("Croc", ahead(32, 8), ahead(26, 18), 2.2, 15.3, nil, true, 18),
		zombie("Mummy", ahead(28, 9), ahead(22, 19), 2.6, 15.45, nil, true, 18),
	},
	Beats = {
		{ Move = "Statues", At = 0 },
		{ Move = "Fly", At = 0.2, Seconds = 1.6, To = PERCH, Face = AHEAD, Rise = 3.8 },
		-- The rock forms over the palm as it flares in, not before: its fire hid the flight. Count: the throws before the
		-- first, so the first thrown is the fifth.
		{ Move = "Rock", At = 1.3, Count = 4 },
		{ Move = "Ward", At = 1.9, Spot = WARD_1, Pose = 1 },
		{ Move = "Ward", At = 2.7, Spot = WARD_2, Pose = 3 },
		{ Move = "Ward", At = 3.5, Spot = WARD_3, Pose = 2 },
		{ Move = "Throw", At = 4.6, Aim = THROW_1 },
		{ Move = "Throw", At = 6.2, Aim = THROW_2 },
		-- The third pressed in its window: the ring drawn on its rock as it forms.
		{ Move = "Ring", At = 6.4 },
		{ Move = "Throw", At = 7.5, Aim = THROW_3, Timed = true },
		{ Move = "Shatter", At = 9.9 },
		-- A fourth statue crashes down behind the Gargoyle (the lens's far side), and all four wake.
		{ Move = "Awaken", At = 11.9, Seconds = 6.2, Spots = { ahead(9, -14) } },
		-- Up off its hover and round onto the front on an arc bowed back into the field, turning to the lens as it
		-- goes and flaring in toward it (a straight slide turned in place read as a robot's).
		{
			Move = "Fly",
			At = 18.3,
			Seconds = 1.5,
			To = FRONT,
			Face = LENS_WAY,
			Rise = 2.2,
			Bow = V(-1.2, 0, -2),
			TurnFrom = 0,
		},
		{ Move = "Reign", At = 19.8, Face = LENS_WAY, Snap = 1.6, Lift = 2.6 },
	},
	-- The lens (Minotaur.luau's terms): what it looks at, from how far, how high over that, turned how far round it.
	-- What it looks at stands at the card's picture (FocusX): the Gargoyle a little left of it, the crowds to its right,
	-- seen from a little behind its shoulder through the fight so the far crowds stand nearer it in the picture.
	Lens = {
		-- The Gargoyle held right of the words, wings and all, as it flies in.
		{ At = 0, Look = V(-15.5, 5.6, -9), Distance = 31, Height = 4.5, Turn = 0.1 },
		{ At = 0.9, Look = V(-9, 5.8, -6), Distance = 33, Height = 5.5, Turn = 0.04 },
		{ At = 1.8, Look = ahead(11.5) + V(0, 4, 0), Distance = 34, Height = 7, Turn = -0.05 },
		{ At = 3.6, Look = ahead(16, -1) + V(0, 4.5, 0), Distance = 42, Height = 10, Turn = -0.2 },
		-- The throws: their bursts on the picture, the third's out on the right.
		{ At = 5.6, Look = ahead(18.5) + V(0, 5, 0), Distance = 47, Height = 12, Turn = -0.26 },
		{ At = 8.2, Look = ahead(22.5, 3) + V(0, 5, 0), Distance = 57, Height = 14, Turn = -0.17 },
		-- Shatter: the statues and their biters.
		{ At = 9.8, Look = ahead(17, -2) + V(0, 6, 0), Distance = 44, Height = 11, Turn = -0.24 },
		-- The Awakening: the roar and the wake, then wide over the swoops.
		{ At = 11.9, Look = ahead(17, -2) + V(0, 7.5, 0), Distance = 48, Height = 13, Turn = -0.2 },
		{ At = 14.0, Look = ahead(21, -2) + V(0, 7.5, 0), Distance = 58, Height = 15, Turn = -0.2 },
		{ At = 16.8, Look = ahead(19, -1) + V(0, 7, 0), Distance = 54, Height = 14, Turn = -0.1 },
		{ At = 18.6, Look = V(4, 5.5, -2), Distance = 34, Height = 7, Turn = 0.14 },
		-- The ending, on the Gargoyle from its front, low and tilted a little, the boulder over its palm in view: its
		-- feet and the floor well under them in the picture, or a hover reads as standing.
		{ At = 19.8, Look = FRONT + V(0.2, 5.4, 0), Distance = 23, Height = 1.6, Turn = 0.28 },
		{ At = 21.0, Look = FRONT + V(0.3, 6.7, 0), Distance = 23, Height = 0.2, Turn = 0.3 },
		{ At = 21.8, Look = FRONT + V(0.3, 6.9, 0), Distance = 22.5, Height = -0.2, Turn = 0.32, Roll = 0.03 },
	},
}
