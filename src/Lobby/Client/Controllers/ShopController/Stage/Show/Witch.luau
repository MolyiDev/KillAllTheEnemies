-- The Witch bundle's show (show.luau plays it, render.sh films it): the class's moves across the shop's hero card, all
-- of them thrown out over the picture's side (the card's right, back into the field). The Witch calls her broom, which
-- puffs in beside her and flies in under her, and rides it the whole show, the Potion Flask in her right hand: five
-- flasks into the crowds walking in, each a potion of its own colour breaking and leaving its puddle; a healing potion
-- lobbed out of her left hand, burning the crowd it smashes on; two more flasks and the eighth, the big potion,
-- bursting a thick crowd; the Cauldron called down onto a marching crowd, crashing among it and boiling, every boil
-- spitting what walks into its ring up and out again, while her flasks and a bottle go on into the next crowds;
-- Midnight Ride, the broom climbing over the field and flying a circle round it, banking, bottles raining two at a time
-- onto every crowd below, landing where it took off; and the ending, turned to the lens on her broom, the next flask
-- held up before her, the broom bobbing and swaying under her. The lobby theatre's scene (WitchCase.luau) plays the
-- same beats.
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

-- Where the Witch rides, and the way she throws: across to the picture's side (the card's right), a little back into
-- the field, so the lens sees her three quarters on and every throw crossing the picture.
local HOME = V(-16, 0, -14)
local AHEAD = V(0.92, 0, -0.39).Unit
local function ahead(studs: number, aside: number?): Vector3
	return HOME + AHEAD * studs + V(-AHEAD.Z, 0, AHEAD.X) * (aside or 0)
end
-- The Cauldron: between her and the crowds coming in, so what walks at her walks into its ring.
local POT = ahead(24, 2)
-- The ride's circle: through where she stands, out over the field.
local RIDE = ahead(20, 4)
-- The ending: turned toward the lens and a little past it to her left, so the lens sees her three quarters from her
-- right, the flask in her hand nearest it and the broom's stick reaching out across the picture.
local FACE = V(math.sin(1.05), 0, math.cos(1.05))

return {
	Class = "Witch",
	Seconds = 27.2,
	-- The closing loop (scene seconds): on her broom turned to the lens, the next flask in her hand.
	Loop = { From = 21.2, Seconds = 6 },
	-- When the fight's leftover particles are cleared, the lens close on the Witch.
	Clear = 20.6,
	FocusX = (1000 - 3) / 1770,
	Weapon = "PoisonFlask",
	-- The bundle's hat, as the film's character wears it; the shop's live scene dresses the player's avatar in it.
	Worn = { "WitchHat" },
	-- Turned to the lens as it opens: she calls her broom, sits on it and turns to the field.
	Hero = { At = HOME, Way = V(math.sin(0.7), 0, math.cos(0.7)), Scale = 1 },
	-- An early wave's: a flask's break and a few ticks of its puddle kill a walker, as its potions' marks would.
	Health = { Mummy = 22, Cat = 16, Statue = 30, Croc = 160 },
	Floor = {
		-- Every body climbs out on the opaque middle of the floor's picture (its middle 65% each way).
		Middle = V(24, 0, -18),
		Size = Vector2.new(170, 150),
		Color = Color3.fromRGB(70, 62, 78),
		Tint = Color3.fromRGB(100, 90, 112),
	},
	-- Every body comes at the Witch from where it drops in (none stands waiting): each crowd is put where it is on its
	-- way through the blow meant for it when that blow comes.
	Zombies = {
		-- The flasks' first crowd: a loose line walking in.
		zombie("Mummy", ahead(36, -9), nil, 5, 0.3),
		zombie("Mummy", ahead(38, -6), nil, 5, 0.35),
		zombie("Cat", ahead(44, -3), nil, 6.5, 0.4),
		zombie("Mummy", ahead(37, 0), nil, 5, 0.45),
		zombie("Mummy", ahead(39, 3), nil, 5, 0.5),
		zombie("Statue", ahead(42, 6), nil, 5, 0.55),
		zombie("Mummy", ahead(38, 9), nil, 5, 0.6),
		zombie("Mummy", ahead(41, -12), nil, 5, 0.65),
		zombie("Cat", ahead(46, 11), nil, 6.5, 0.7),
		zombie("Mummy", ahead(40, 13), nil, 5, 0.75),
		-- The bottle's: a thick crowd behind them.
		zombie("Mummy", ahead(46, -2), nil, 4.5, 3.4),
		zombie("Mummy", ahead(47, 1), nil, 4.5, 3.45),
		zombie("Cat", ahead(49, -1), nil, 5.5, 3.5),
		zombie("Mummy", ahead(48, 3), nil, 4.5, 3.55),
		zombie("Croc", ahead(50, 0), nil, 3.8, 3.6),
		zombie("Mummy", ahead(46, 4), nil, 4.5, 3.65),
		zombie("Statue", ahead(49, -4), nil, 4.5, 3.7),
		zombie("Mummy", ahead(51, 2), nil, 4.5, 3.75),
		zombie("Mummy", ahead(52, -3), nil, 4.5, 3.8),
		-- The big potion's: packed tight, coming in from the left once the bottle has been.
		zombie("Mummy", ahead(42, -16), nil, 4.5, 5.4),
		zombie("Mummy", ahead(43, -13), nil, 4.5, 5.45),
		zombie("Cat", ahead(45, -15), nil, 4.8, 5.5),
		zombie("Mummy", ahead(41, -14), nil, 4.5, 5.55),
		zombie("Mummy", ahead(44, -17), nil, 4.5, 5.6),
		zombie("Statue", ahead(43, -15.5), nil, 4.5, 5.65),
		zombie("Mummy", ahead(45, -12.5), nil, 4.5, 5.7),
		zombie("Mummy", ahead(46, -16.5), nil, 4.5, 5.75),
		zombie("Mummy", ahead(42, -18.5), nil, 4.5, 5.8),
		-- The Cauldron's: marching across the field through where it comes down, then at her through its ring.
		zombie("Mummy", ahead(26, -18), ahead(25, 6), 3.4, 6.6, nil, true, 10.6),
		zombie("Mummy", ahead(23, -20), ahead(23, 4), 3.4, 6.65, nil, true, 10.6),
		zombie("Cat", ahead(27, -22), ahead(26, 8), 4, 6.7, nil, true, 10.6),
		zombie("Croc", ahead(24, -21), ahead(24, 5), 2.8, 6.75, nil, true, 10.6),
		zombie("Mummy", ahead(22, -17), ahead(22, 1), 3.4, 6.8, nil, true, 10.6),
		zombie("Mummy", ahead(28, -19), ahead(27, 3), 3.4, 6.85, nil, true, 10.6),
		zombie("Statue", ahead(25, -24), ahead(25, 0), 3.4, 6.9, nil, true, 10.6),
		-- Into the boiling ring from behind it, at her.
		zombie("Mummy", ahead(52, 6), nil, 4.5, 9.4),
		zombie("Cat", ahead(55, 2), nil, 5.5, 9.5),
		zombie("Croc", ahead(54, -2), nil, 3.6, 9.6),
		zombie("Mummy", ahead(53, 9), nil, 4.5, 9.7),
		zombie("Mummy", ahead(56, -6), nil, 4.5, 9.8),
		zombie("Mummy", ahead(58, 4), nil, 4.5, 10.6),
		zombie("Statue", ahead(57, -1), nil, 4.5, 10.7),
		-- The ride's: crowds all over the field under her circle.
		zombie("Mummy", ahead(30, 22), ahead(26, 12), 3, 12.2, nil, true, 19),
		zombie("Mummy", ahead(32, 24), ahead(28, 14), 3, 12.25, nil, true, 19),
		zombie("Cat", ahead(34, 22), ahead(30, 12), 3.5, 12.3, nil, true, 19),
		zombie("Mummy", ahead(29, 26), ahead(25, 16), 3, 12.35, nil, true, 19),
		zombie("Mummy", ahead(44, 18), ahead(38, 10), 3, 12.4, nil, true, 19),
		zombie("Mummy", ahead(46, 20), ahead(40, 12), 3, 12.45, nil, true, 19),
		zombie("Mummy", ahead(42, 22), ahead(36, 14), 3, 12.5, nil, true, 19),
		zombie("Mummy", ahead(47, 16), ahead(41, 8), 3, 12.55, nil, true, 19),
		zombie("Mummy", ahead(40, -14), ahead(36, -6), 3, 12.6, nil, true, 19),
		zombie("Cat", ahead(42, -16), ahead(38, -8), 3.5, 12.65, nil, true, 19),
		zombie("Mummy", ahead(38, -18), ahead(34, -10), 3, 12.7, nil, true, 19),
		zombie("Statue", ahead(44, -12), ahead(40, -4), 3, 12.75, nil, true, 19),
		zombie("Mummy", ahead(14, 22), ahead(12, 14), 3, 12.8, nil, true, 19),
		zombie("Mummy", ahead(16, 24), ahead(14, 16), 3, 12.85, nil, true, 19),
		zombie("Cat", ahead(12, 25), ahead(10, 17), 3.5, 12.9, nil, true, 19),
		zombie("Mummy", ahead(52, 8), ahead(46, 4), 3, 13.0, nil, true, 19),
		zombie("Mummy", ahead(54, 4), ahead(48, 2), 3, 13.05, nil, true, 19),
		zombie("Mummy", ahead(55, 6), ahead(49, 3), 3, 13.1, nil, true, 19),
		-- Still coming in under the ride's far side, so its bottles never fall on an empty field.
		zombie("Mummy", ahead(40, -8), ahead(36, -4), 3, 15.4, nil, true, 19),
		zombie("Mummy", ahead(42, -6), ahead(38, -2), 3, 15.5, nil, true, 19),
		zombie("Cat", ahead(36, 18), ahead(32, 12), 3.5, 15.9, nil, true, 19),
		zombie("Mummy", ahead(38, 20), ahead(34, 14), 3, 16.0, nil, true, 19),
		zombie("Mummy", ahead(48, 2), ahead(44, 0), 3, 16.4, nil, true, 19),
		zombie("Mummy", ahead(50, 4), ahead(46, 2), 3, 16.5, nil, true, 19),
	},
	Beats = {
		{ Move = "Hover", At = 0 },
		{ Move = "Summon", At = 0.25, Face = AHEAD },
		-- The flasks: five potions, one of each colour.
		{ Move = "Flask", At = 1.5, Aim = ahead(30, -4) },
		{ Move = "Flask", At = 2.2, Aim = ahead(29, 6) },
		{ Move = "Flask", At = 2.9, Aim = ahead(27, -9) },
		{ Move = "Flask", At = 3.6, Aim = ahead(26, 2) },
		{ Move = "Flask", At = 4.3, Aim = ahead(26, 10) },
		{ Move = "Toss", At = 5.3, Spot = ahead(36, 0) },
		{ Move = "Flask", At = 6.1, Aim = ahead(34, 0) },
		{ Move = "Flask", At = 6.8, Aim = ahead(32, 1) },
		-- The eighth: the big potion into the thickest of it.
		{ Move = "Flask", At = 7.7, Aim = ahead(31, -12) },
		{ Move = "Cauldron", At = 9.2, Spot = POT, Seconds = 8 },
		-- Never idle while the pot boils: flasks and a bottle into the crowds coming at its ring.
		{ Move = "Flask", At = 10.6, Aim = ahead(38, 4) },
		{ Move = "Flask", At = 11.4, Aim = ahead(36, -3) },
		{ Move = "Toss", At = 12.3, Spot = ahead(34, 2) },
		{ Move = "Flask", At = 13.1, Aim = ahead(30, 6) },
		{ Move = "Ride", At = 14.0, Seconds = 4.2, Center = RIDE, Turns = -1 },
		{ Move = "Stand", At = 19.7, Face = FACE },
	},
	-- The lens (Minotaur.luau's terms): what it looks at, from how far, how high over that, turned how far round it.
	-- What it looks at stands at the card's picture (FocusX): the Witch a little left of it, the crowds to her right.
	Lens = {
		{ At = 0, Look = HOME + V(1, 3.6, 0), Distance = 16, Height = 2, Turn = 0.2 },
		-- Over her left shoulder through the fight, down the line she throws along: seen square on she stood behind the
		-- card's words (framing.py).
		{ At = 1.4, Look = ahead(8) + V(0, 4, 0), Distance = 32, Height = 7, Turn = -0.3 },
		{ At = 3.4, Look = ahead(11) + V(0, 4, 0), Distance = 38, Height = 10, Turn = -0.5 },
		{ At = 6.0, Look = ahead(13, -1) + V(0, 4, 0), Distance = 41, Height = 11, Turn = -0.55 },
		-- The Cauldron: its crash and its fountain.
		{ At = 9.0, Look = ahead(12, -1) + V(0, 5, 0), Distance = 42, Height = 12, Turn = -0.5 },
		{ At = 12.0, Look = ahead(13) + V(0, 5, 0), Distance = 44, Height = 12, Turn = -0.45 },
		-- The ride: wide and high over the field, her circle in it.
		{ At = 14.2, Look = ahead(16, 2) + V(0, 8, 0), Distance = 58, Height = 17, Turn = -0.4 },
		{ At = 17.0, Look = ahead(15, 2) + V(0, 8.5, 0), Distance = 60, Height = 17, Turn = -0.25 },
		{ At = 18.8, Look = ahead(5) + V(0, 5, 0), Distance = 36, Height = 8, Turn = 0.15 },
		-- The ending, close on the Witch three quarters from her right, the whole broom under her, low and tilted a little.
		{ At = 19.8, Look = HOME + V(0.4, 3.6, 0), Distance = 19, Height = 1.4, Turn = 0.32 },
		{ At = 20.6, Look = HOME + V(0.3, 3.8, 0), Distance = 16, Height = 0.6, Turn = 0.34 },
		{ At = 21.2, Look = HOME + V(0.3, 3.9, 0), Distance = 15.5, Height = 0.4, Turn = 0.35, Roll = 0.03 },
	},
}
