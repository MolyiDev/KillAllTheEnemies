-- The Minotaur bundle's show (show.luau plays it, render.sh films it): the class's moves across the shop's hero card.
-- Bull Rush in from the right through a line of zombies, the heap dumped with a roar; the Double Axe's combo (two
-- sweeps and the slam) into a group coming from the right; the Ghost Axe rising over the crowd on the right in its
-- jumps and brought down on it; Frenzy's leap into a giant landing in the crowd come round the middle, turned to the
-- lens in the air; and the giant he stays (the user's: tiny does not sell) swings the axe onto his shoulder, tosses,
-- flips and plants it, close up to the end. The lobby theatre's scene (MinotaurCase.luau) plays the same beats.
--
-- Everything here is data: change a beat's time or place, a zombie, a lens key, and render again. Positions are
-- studs on the floor (the lens looks from +Z toward -Z, so +X is the card's right); times are seconds of the scene.
local V = Vector3.new

-- A monster of the match: its kind in the scene and its enemy data's file (which names its model and clips).
local KINDS = {
	Mummy = "Basic",
	Cat = "Fast",
	Croc = "Slammer",
	Statue = "Exploding",
}
-- Once at its goal it goes after the hero, as a match's zombie goes after its player, unless `isStill`; `near` is how
-- far short of the hero it walks before it creeps on into reach (a crowd a blow is to come down on).
local function zombie(
	kind: string,
	at: Vector3,
	goal: Vector3?,
	speed: number?,
	delay: number?,
	face: Vector3?,
	isStill: boolean?,
	near: number?
)
	return {
		Kind = kind,
		Data = KINDS[kind],
		At = at,
		Goal = goal,
		Speed = speed,
		Delay = delay,
		Face = face,
		Chase = not isStill,
		Near = near,
	}
end

local RUSH_FROM, RUSH_TO = V(22, 0, -10), V(2, 0, -3)
local LANDING = V(0, 0, 2)
-- The giant's size against his own (Frenzy's default Grown), and a lens look `x` across and `y` up from his feet, as
-- the shots framed him at his own size, grown with him.
local GIANT = 2
local function giant(x: number, y: number): Vector3
	return LANDING + V(x * GIANT, y * GIANT, 0)
end

return {
	-- Seconds the film runs (wall time: each blow's hit-stop holds the scene's clock, which the beats and lens keys
	-- run on, so the film runs about a second past the last key).
	-- Seconds the scene is measured for (the film itself ends with its closing loop, below).
	Seconds = 21,
	-- The film closes on a loop the shop repeats until its page turns: from From (the scene's seconds, the lens still
	-- and the last burst gone) for Seconds, two of the tail's swings (Hero.TAIL_RATE) and the flourish's breaths.
	-- render.sh finds where it falls in the film (probe.py) and films to its end.
	Loop = { From = 14.0, Seconds = 5.712 },
	-- When the fight's leftover particles are cleared, the lens close on the hero and nothing of the fight in view: an
	-- emitter whose part has gone out of view stops ageing what it left (Roblox's, and ror's), so the Frenzy landing's
	-- prints hung by the lens through the closing loop.
	Clear = 9.8,
	-- Where across the film the scene's middle stands: the card's picture (Cards' HERO_X over its width).
	FocusX = (1000 - 3) / 1770,
	Weapon = "DoubleAxe",
	-- What the class puts on the body (Models.Equipment's sets: its marks and the bundle's accessory), as the film's
	-- character wears them; the shop's live scene dresses the player's avatar in them.
	Worn = { "Horns", "BullTail", "TrophyBelt" },
	-- The class's body is 1.12 an avatar's (TClass.BodySize).
	Hero = { At = RUSH_FROM, Way = RUSH_TO - RUSH_FROM, Scale = 1.12 },
	Floor = {
		-- Every body climbs out on the opaque middle of the floor's picture (its middle 65% each way): under its fade
		-- they are seen below the floor.
		Middle = V(-4, 0, -4),
		Size = Vector2.new(170, 150),
		Color = Color3.fromRGB(70, 46, 74),
		Tint = Color3.fromRGB(86, 58, 92),
	},
	Zombies = {
		-- The line the charge runs through, coming at him along its path.
		zombie("Mummy", V(15, 0, -7.6), nil, 5, nil, V(1, 0, -0.35)),
		zombie("Cat", V(12, 0, -6.7), nil, 7, nil, V(1, 0, -0.35)),
		zombie("Mummy", V(9.5, 0, -5.8), nil, 5, nil, V(1, 0, -0.35)),
		zombie("Croc", V(7, 0, -4.9), nil, 4, nil, V(1, 0, -0.35)),
		-- In from the right behind the charge, walking into the axe's combo.
		zombie("Cat", V(34, 0, -6), V(13, 0, -4), 10, 1.0),
		zombie("Mummy", V(36, 0, -1), V(15, 0, 0), 9, 1.1),
		zombie("Statue", V(38, 0, -10), V(17, 0, -8), 9, 1.2),
		zombie("Mummy", V(40, 0, 3), V(18, 0, 4), 9, 1.3),
		zombie("Croc", V(40, 0, -4), V(20, 0, -3), 8, 1.4),
		zombie("Mummy", V(42, 0, -14), V(21, 0, -12), 9, 1.5),
		-- The crowd back on the right where the ghost axe comes down (its blades face the lens as it falls away from
		-- it), dropping in once the combo's blows are over and waiting 9 studs off the hero, inside its rectangle; on
		-- the right so the card's picture holds them with the hero (on the left they stood under the card's words).
		zombie("Mummy", V(20, 0, -16), V(8, 0, -10), 8, 4.6, nil, nil, 9),
		zombie("Cat", V(23, 0, -21), V(11, 0, -15), 9, 4.65, nil, nil, 9),
		zombie("Mummy", V(26, 0, -25), V(14, 0, -19), 8, 4.7, nil, nil, 9),
		zombie("Statue", V(29, 0, -30), V(17, 0, -24), 8, 4.75, nil, nil, 9),
		zombie("Mummy", V(24, 0, -29), V(16, 0, -25), 8, 4.8, nil, nil, 9),
		zombie("Croc", V(18, 0, -22), V(6, 0, -16), 7, 4.85, nil, nil, 9),
		zombie("Mummy", V(27, 0, -18), V(15, 0, -12), 8, 4.9, nil, nil, 9),
		-- Round the middle for the giant's landing, dropping in once the ghost axe has come down (so it does not take
		-- them on their way), from the right and the front.
		zombie("Mummy", V(14, 0, -12), V(-3, 0, -3), 9, 6.5),
		zombie("Cat", V(18, 0, -6), V(5, 0, -2), 11, 6.5),
		zombie("Mummy", V(20, 0, 2), V(8, 0, 3), 9, 6.55),
		zombie("Croc", V(-14, 0, 10), V(-6, 0, 4), 8, 6.55),
		zombie("Mummy", V(16, 0, -16), V(10, 0, -4), 9, 6.6),
		zombie("Mummy", V(-12, 0, 6), V(-4, 0, 0), 9, 6.6),
	},
	Beats = {
		{ Move = "Rush", At = 0.8, Seconds = 1.1, From = RUSH_FROM, To = RUSH_TO, Roar = 0.85 },
		{
			Move = "Combo",
			At = 2.85,
			Way = V(1, 0, 0.25),
			Kills = 0.8,
			Hold = 0.6,
			-- Half a second apart, the game's pace for the axe (axeMotion's keys are laid out for it; faster, a swing
			-- caught by the next drew the haft through the chest).
			Swings = { { Kind = "Left", At = 2.85 }, { Kind = "Right", At = 3.35 }, { Kind = "Slam", At = 3.85 } },
		},
		{ Move = "GhostAxe", At = 4.55, Way = V(0.55, 0, -0.84), Speed = 1.4, After = 0.35 },
		{
			Move = "Frenzy",
			At = 6.45,
			To = LANDING,
			Flight = 0.85,
			Face = V(0, 0, 1),
			Hold = 1.4,
		},
		-- The end: the axe onto the shoulder, tossed, planted head first in the floor by his right foot and leant on
		-- (Moves.Flourish: seconds into its round).
		{
			Move = "Flourish",
			At = 8.9,
			Settle = 0.9,
			Round = { Throw = 0.7, Flight = 0.7, Seconds = 3.35 },
			-- The closing loop's seconds (scene.Loop's): its breaths and weight shift come round in it.
			Loop = 5.712,
		},
	},
	-- The lens: at each moment what it looks at, from how far, how high over that, turned how far (radians) round it
	-- from straight on. The camera passes through the keys on a smooth path (it never stops on one): fewer keys, wider
	-- apart, make a calmer move.
	Lens = {
		{ At = 0, Look = V(17, 3, -8), Distance = 24, Height = 5, Turn = -0.2 },
		{ At = 1, Look = V(14, 3, -7), Distance = 25, Height = 5.5, Turn = -0.17 },
		{ At = 1.9, Look = V(5, 3, -4), Distance = 27, Height = 6, Turn = -0.08 },
		{ At = 2.9, Look = V(8, 3.5, -3), Distance = 31, Height = 7, Turn = 0.05 },
		{ At = 3.8, Look = V(8, 4, -5), Distance = 30, Height = 7, Turn = 0.05 },
		-- The ghost axe close on the crowd it comes down on, both on the picture's side: it towers out of the top
		-- rather than the lens pulling back (wide, the card's words left an empty floor beside a small crowd).
		{ At = 4.8, Look = V(8, 4, -12), Distance = 34, Height = 8, Turn = -0.12 },
		{ At = 6.2, Look = V(10, 3.5, -15), Distance = 36, Height = 9, Turn = -0.12 },
		{ At = 6.9, Look = V(2, 10, -2), Distance = 44, Height = 6, Turn = 0 },
		{ At = 7.7, Look = V(0, 9, 1), Distance = 40, Height = 5, Turn = 0.06 },
		{ At = 8.6, Look = V(0, 10, 1.5), Distance = 36, Height = 5, Turn = 0.08 },
		-- Close from mid-thigh up, as the shop's bundle cards show their character, from his front left (the axe is
		-- planted on his right, clear of him), tipped up after the tossed axe and down with it; then low, looking up at
		-- him leant on it, the frame tilted a little (a hero shot). Framed for the giant: GIANT times his own size.
		{ At = 9.5, Look = giant(-0.4, 4.6), Distance = 16 * GIANT, Height = 0.5 * GIANT, Turn = 0.3 },
		{ At = 10.3, Look = giant(-0.6, 4.8), Distance = 16 * GIANT, Height = 0.3 * GIANT, Turn = 0.3 },
		{ At = 10.8, Look = giant(-1.4, 8), Distance = 20 * GIANT, Height = -0.5 * GIANT, Turn = 0.32 },
		{ At = 11.15, Look = giant(-1.2, 5.6), Distance = 17.5 * GIANT, Height = 0, Turn = 0.32 },
		{ At = 11.65, Look = giant(-0.9, 4), Distance = 16.5 * GIANT, Height = -1 * GIANT, Turn = 0.34, Roll = 0.03 },
		{ At = 13.4, Look = giant(-0.8, 4), Distance = 15.5 * GIANT, Height = -1.2 * GIANT, Turn = 0.38, Roll = 0.04 },
	},
}
