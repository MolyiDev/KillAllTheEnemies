-- The Mandrake bundle's show (show.luau plays it, render.sh films it): the class's moves across the shop's hero card,
-- all of them thrown out over the picture's side (the card's right, back into the field). The Mandrake stands with the
-- Frog Launcher on its shoulder and tosses three seeds among the crowds walking in: three Spitter Pods burst out of the
-- floor and spit thorns at them, and those that walk up to a pod stop to bite it; one is fed twice and grows; four
-- shots of the launcher, each toad leaping onto the crowd and hopping body to body, the fourth the giant bullfrog
-- slamming the floor; Big Bite, roots dragging a marching crowd into a knot, the giant jaws bursting up round it and
-- the pods spitting into it as they snap, the brutes that live spat out over the swamp; Overgrowth, every pod mended
-- and overgrown and the Giant Pod erupting behind the last wave, slamming it away and raining thorns and balls of sap
-- on the rest; and the ending, turned to the lens: a seed lobbed down beside it and the plant raised out of the floor
-- by its hand, then sitting its toad in its garden, the launcher raised over its shoulder with the bullfrog sitting in
-- the dish, croaking, the pods on its shoulders breathing. It rides the bundle's toad all the while. The lobby
-- theatre's scene (BogMonsterCase.luau) plays the same beats.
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

-- Where the Mandrake stands, and the way it casts: across to the picture's side (the card's right), a little back
-- into the field, so the lens sees it three quarters on and every throw and leap crossing the picture.
local HOME = V(-16, 0, -14)
local AHEAD = V(0.92, 0, -0.39).Unit
local function ahead(studs: number, aside: number?): Vector3
	return HOME + AHEAD * studs + V(-AHEAD.Z, 0, AHEAD.X) * (aside or 0)
end
-- Its garden: three pods across the field in front of it, the crowds walking in past them.
local POD_1 = ahead(15, -6)
local POD_2 = ahead(17, 6)
local POD_3 = ahead(26, 0)
-- Big Bite's knot: the crowd marching across the back of the field, out of the pods' first volleys.
local KNOT = ahead(34, -17)
-- The Giant Pod: back in the field behind the last wave, clear of the ending's close shot.
local GIANT = ahead(48, 5)
-- The ending: facing the lens (its last keys' turn), the launcher on its right shoulder aimed a little up and out to
-- its right (the picture's left), the log's side and the toad in its dish seen beside its head.
local LENS_WAY = V(math.sin(0.3), 0, math.cos(0.3))
local LENS_RIGHT = V(-math.cos(0.3), 0, math.sin(0.3))
local SKY = HOME + LENS_WAY * 12 + LENS_RIGHT * 6 + V(0, 7.5, 0)

return {
	Class = "BogMonster",
	Seconds = 28.8,
	-- The closing loop (scene seconds): standing in its garden, the bullfrog croaking in the launcher.
	Loop = { From = 22.8, Seconds = 6 },
	-- When the fight's leftover particles are cleared, the lens close on the Mandrake.
	Clear = 19.8,
	FocusX = (1000 - 3) / 1770,
	Weapon = "FrogLauncher",
	-- The class's spitter shoulders, as the film's character wears them; the shop's live scene dresses the player's
	-- avatar in them.
	Worn = { "SpitterShoulders" },
	Hero = { At = HOME, Way = AHEAD, Scale = 1 },
	-- The brutes live through the jaws (a late wave's), to be spat out over the swamp.
	Health = { Croc = 420 },
	Floor = {
		-- Every body climbs out on the opaque middle of the floor's picture (its middle 65% each way).
		Middle = V(24, 0, -18),
		Size = Vector2.new(170, 150),
		Color = Color3.fromRGB(64, 74, 66),
		Tint = Color3.fromRGB(92, 106, 94),
	},
	-- Every body comes at the Mandrake from where it drops in (none stands waiting): each crowd is put where it is on
	-- its way through the blow meant for it when that blow comes; those walking past a pod stop to bite it.
	Zombies = {
		-- The crowd the pods come up among: walking in at the Mandrake past the garden.
		zombie("Mummy", ahead(40, -5), nil, 6, 0.3),
		zombie("Mummy", ahead(42, 2), nil, 6, 0.35),
		zombie("Cat", ahead(46, -1), nil, 8, 0.4),
		zombie("Mummy", ahead(41, 7), nil, 6, 0.45),
		zombie("Croc", ahead(44, -8), nil, 4.4, 0.3),
		zombie("Mummy", ahead(48, 4), nil, 6, 0.6),
		zombie("Statue", ahead(47, -4), nil, 6, 0.65),
		-- The launcher's: a loose crowd down the middle of the field, its bodies a hop apart.
		zombie("Mummy", ahead(48, -2), nil, 5, 3.2),
		zombie("Mummy", ahead(54, 3), nil, 5, 3.25),
		zombie("Cat", ahead(58, -4), nil, 6, 3.3),
		zombie("Mummy", ahead(52, 8), nil, 5, 3.35),
		zombie("Croc", ahead(60, 1), nil, 4, 3.4),
		zombie("Mummy", ahead(63, 6), nil, 5, 3.45),
		zombie("Mummy", ahead(57, -9), nil, 5, 3.5),
		zombie("Statue", ahead(64, -3), nil, 5, 3.55),
		-- The bullfrog's: a thick knot coming in behind them.
		zombie("Mummy", ahead(52, 10), nil, 5, 5.2),
		zombie("Mummy", ahead(54, 12), nil, 5, 5.25),
		zombie("Cat", ahead(55, 8), nil, 6, 5.3),
		zombie("Mummy", ahead(57, 11), nil, 5, 5.35),
		zombie("Croc", ahead(56, 14), nil, 4, 5.4),
		-- Big Bite's: marching across the back of the field (never at the Mandrake) through the knot.
		zombie("Mummy", ahead(36, -30), ahead(33, -4), 2.6, 6.4, nil, true, 13),
		zombie("Mummy", ahead(34, -31), ahead(31, -5), 2.6, 6.45, nil, true, 13),
		zombie("Cat", ahead(37, -33), ahead(34, -7), 3, 6.5, nil, true, 13),
		zombie("Mummy", ahead(32, -29), ahead(29, -3), 2.6, 6.55, nil, true, 13),
		zombie("Croc", ahead(35, -34), ahead(32, -8), 2.2, 6.6, nil, true, 13),
		zombie("Mummy", ahead(38, -29), ahead(35, -3), 2.6, 6.65, nil, true, 13),
		zombie("Mummy", ahead(33, -33), ahead(30, -7), 2.6, 6.7, nil, true, 13),
		zombie("Statue", ahead(36, -27), ahead(33, -1), 2.6, 6.75, nil, true, 13),
		zombie("Croc", ahead(39, -32), ahead(36, -6), 2.2, 6.8, nil, true, 13),
		zombie("Mummy", ahead(31, -32), ahead(28, -6), 2.6, 6.85, nil, true, 13),
		-- The last wave, round where the Giant Pod comes up: marching across the field until it has erupted.
		zombie("Mummy", ahead(44, 18), ahead(46, -6), 2.6, 11.2, nil, true, 16),
		zombie("Mummy", ahead(47, 19), ahead(49, -5), 2.6, 11.25, nil, true, 16),
		zombie("Cat", ahead(45, 21), ahead(47, -3), 3, 11.3, nil, true, 16),
		zombie("Croc", ahead(50, 20), ahead(52, -4), 2.2, 11.35, nil, true, 16),
		zombie("Mummy", ahead(42, 20), ahead(44, -4), 2.6, 11.4, nil, true, 16),
		zombie("Mummy", ahead(49, 23), ahead(51, -1), 2.6, 11.45, nil, true, 16),
		zombie("Statue", ahead(46, 24), ahead(48, 0), 2.6, 11.5, nil, true, 16),
		zombie("Mummy", ahead(52, 17), ahead(54, -7), 2.6, 11.55, nil, true, 16),
		zombie("Mummy", ahead(56, -14), ahead(56, 14), 2.6, 13.2, nil, true, 16),
		zombie("Cat", ahead(58, -12), ahead(58, 16), 3, 13.25, nil, true, 16),
		zombie("Mummy", ahead(54, -16), ahead(54, 12), 2.6, 13.3, nil, true, 16),
		zombie("Croc", ahead(60, -15), ahead(60, 13), 2.2, 13.35, nil, true, 16),
		zombie("Mummy", ahead(62, -11), ahead(62, 17), 2.6, 13.4, nil, true, 16),
	},
	Beats = {
		{ Move = "Pods", At = 0 },
		{ Move = "Seed", At = 0.6, Spot = POD_1 },
		{ Move = "Seed", At = 1.35, Spot = POD_2 },
		{ Move = "Seed", At = 2.1, Spot = POD_3 },
		-- The first pod fed twice: level 2, then 3.
		{ Move = "Feed", At = 2.95, Pod = 1 },
		{ Move = "Feed", At = 3.7, Pod = 1 },
		-- The launcher's shots: the third leaves the bullfrog in the dish, the fourth is it.
		{ Move = "Shoot", At = 4.7, Aim = ahead(46, -1), Count = 3 },
		{ Move = "Shoot", At = 5.55, Aim = ahead(50, 5), Count = 4 },
		{ Move = "Shoot", At = 6.4, Aim = ahead(52, -4), Count = 5 },
		{ Move = "Shoot", At = 7.6, Aim = ahead(45, 10), Count = 6 },
		{ Move = "Bite", At = 9.4, Spot = KNOT },
		-- Never idle while its plants fight: toads into the brutes biting the pods and the ones the jaws spat out.
		{ Move = "Shoot", At = 10.9, Aim = V(9, 0, -26), Count = 7 },
		{ Move = "Shoot", At = 11.75, Aim = V(14, 0, -37), Count = 8 },
		-- Over before the ending: the giant collapses back into the floor as the Mandrake turns to the lens.
		{ Move = "Overgrowth", At = 12.6, Spot = GIANT, Seconds = 6.6, Size = 0.93 },
		-- Toads into the wave the giant rains on; the last leaves the bullfrog in the dish for the ending.
		{ Move = "Shoot", At = 14.3, Aim = V(34, 0, -42), Count = 9 },
		{ Move = "Shoot", At = 15.2, Aim = V(37, 0, -41), Count = 10 },
		{ Move = "Shoot", At = 16.6, Aim = V(38, 0, -43), Count = 11 },
		{ Move = "Stand", At = 18.8, Face = LENS_WAY, Look = SKY },
		{ Move = "Raise", At = 19.9, Spot = HOME - LENS_RIGHT * 5.2 - LENS_WAY * 1, Face = LENS_WAY },
	},
	-- The lens (Minotaur.luau's terms): what it looks at, from how far, how high over that, turned how far round it.
	-- Over the Mandrake's left shoulder through the fight, down the line it casts along: seen square on, what it casts at
	-- is half the card away, and held in the picture it left the Mandrake behind the card's words (framing.py).
	Lens = {
		{ At = 0, Look = ahead(5) + V(0, 4, 0), Distance = 30, Height = 6, Turn = -0.25 },
		{ At = 1.8, Look = ahead(9) + V(0, 4, 0), Distance = 36, Height = 9, Turn = -0.45 },
		{ At = 3.6, Look = ahead(12) + V(0, 4, 0), Distance = 40, Height = 11, Turn = -0.55 },
		-- The launcher's toads out over the crowd, the bullfrog's slam down on the right.
		{ At = 5.4, Look = ahead(14) + V(0, 4, 0), Distance = 42, Height = 12, Turn = -0.6 },
		{ At = 7.8, Look = ahead(14) + V(0, 4, 0), Distance = 43, Height = 12, Turn = -0.6 },
		-- Big Bite: the jaws round the knot, past the Mandrake's shoulder.
		{ At = 9.4, Look = ahead(13, -4) + V(0, 6.5, 0), Distance = 46, Height = 10, Turn = -0.5 },
		{ At = 11.0, Look = ahead(13, -4) + V(0, 6.5, 0), Distance = 46, Height = 10, Turn = -0.45 },
		-- Overgrowth: back and low, the giant towering over its Mandrake.
		{ At = 13.0, Look = ahead(17) + V(0, 11, 0), Distance = 62, Height = 9, Turn = -0.5 },
		{ At = 15.2, Look = ahead(18) + V(0, 11.4, 0), Distance = 66, Height = 9, Turn = -0.5 },
		{ At = 17.2, Look = ahead(10) + V(0, 7, 0), Distance = 46, Height = 7, Turn = -0.3 },
		-- The ending, close on the Mandrake from its front, on its toad from the toad's head up, low and tilted a
		-- little, the launcher raised over its shoulder.
		{ At = 18.8, Look = HOME + V(0.2, 4.3, 0), Distance = 24, Height = 1.4, Turn = 0.28 },
		{ At = 19.8, Look = HOME + V(0.1, 4.4, 0), Distance = 20.5, Height = 0.5, Turn = 0.3 },
		{ At = 20.5, Look = HOME + V(0.1, 4.5, 0), Distance = 20, Height = 0.2, Turn = 0.31, Roll = 0.03 },
	},
}
