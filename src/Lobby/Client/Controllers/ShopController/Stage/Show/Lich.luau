-- The Lich bundle's show (show.luau plays it, render.sh films it): the class's moves across the shop's hero card, all
-- of them thrown out over the picture's side (the card's right, back into the field). The Lich glides in out of the
-- back of the field and the Doom's crystal skull lands on the brute in the crowd walking in; the Skull Staff's two
-- casts hunt that crowd and its Death's Head chomps down a line and bursts into a swarm; the Grasp of the Grave claws
-- out, ploughs through the stragglers and comes down palm first on the crowd behind them, pulling it under into piles
-- of bones; Corpse Lance turns every pile into spikes that dive through the next crowd and the Doomed brute; Doomsday's
-- storm, its two guards rising either side and hunting, and the charged ray swept across the last crowd; and the
-- ending, turned to the lens: the staff twirled and planted, the Lich hovering over it, laughing now and then. The
-- lobby theatre's scene (LichCase.luau) plays the same beats.
--
-- Everything here is data: change a beat's time or place, a zombie, a lens key, and render again. Positions are
-- studs on the floor (the lens looks from +Z toward -Z, so +X is the card's right); times are seconds of the scene.
local V = Vector3.new

local KINDS = {
	Walker = "Basic",
	Runner = "Fast",
	Brute = "Heavy",
	Bomber = "Exploding",
}
-- A zombie of the match dropping in at `at` at `delay` and coming at the hero at `speed` (to `goal` first, when given),
-- walking to `near` short of it before it creeps into reach; `isStill`: it keeps off the hero (marching to its goal)
-- until `chaseAt`.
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

-- Where the Lich stands for its casts, and the way it casts: across to the picture's side (the card's right), a little
-- back into the field, so the lens sees the Lich three quarters on and every throw crossing the picture.
local HOME = V(0, 0, 0)
local AHEAD = V(0.92, 0, -0.39).Unit
local function ahead(studs: number, aside: number?): Vector3
	return HOME + AHEAD * studs + V(-AHEAD.Z, 0, AHEAD.X) * (aside or 0)
end
-- Where the Grasp comes down: across to the right, nearer the lens than the Death's Head's line, so the swarm it
-- bursts into never reaches the crowd waiting there.
local PALM = HOME + V(0.97, 0, -0.08).Unit * 25
-- The Death's Head's line, back into the field, and where along it it bursts.
local LINE = V(0.42, 0, -0.91).Unit
local function line(studs: number, aside: number?): Vector3
	return HOME + LINE * studs + V(-LINE.Z, 0, LINE.X) * (aside or 0)
end
-- Doomsday is cast back into the field, so its guards rise either side of the Lich as the lens sees it, and the ray
-- is swept a little to the left as it burns: swept toward the guards' crowd on the right, the game's guards keep clear
-- of it and the right one was shoved out at the lens.
local DEEP = V(0.18, 0, -1).Unit
local SWEEP_TO = V(-0.22, 0, -0.98).Unit
local function deep(studs: number, right: number): Vector3
	return HOME + DEEP * studs + V(-DEEP.Z, 0, DEEP.X) * right
end
-- The ending faces the lens (its last keys' turn).
local LENS_WAY = V(math.sin(0.3), 0, math.cos(0.3))

return {
	Class = "Lich",
	Seconds = 25,
	-- The closing loop (scene seconds): the Lich hovering over the planted staff, a laugh every Reign.Laugh.
	Loop = { From = 19.6, Seconds = 6 },
	-- When the fight's leftover particles are cleared, the lens close on the Lich.
	Clear = 18.8,
	FocusX = (1000 - 3) / 1770,
	Weapon = "SkullStaff",
	-- The class's looks (its crown) and the bundle's accessory (the soul jar), as the film's character wears them; the
	-- shop's live scene dresses the player's avatar in them. The Lich Aura is doomFx's, on the hero (LichMoves.Begin).
	Worn = { "LichCrown", "Phylactery" },
	-- ArmsIn: its arms slid in against the torso's sides when opened (Hero's armIn).
	Hero = { At = V(-16, 0, -14), Way = V(0.75, 0, 0.66).Unit, Scale = 1, Glide = true, ArmsIn = true },
	-- The brute the Doom marks stands a few spikes.
	Health = { Brute = 700 },
	Floor = {
		-- Every body drops in on the opaque middle of the floor's picture (its middle 40% each way): walking in past its
		-- fade, they read as floating.
		Middle = V(14, 0, -26),
		Size = Vector2.new(170, 150),
		Color = Color3.fromRGB(52, 40, 70),
		Tint = Color3.fromRGB(70, 56, 92),
	},
	-- Every body comes at the Lich from where it drops in (none stands waiting), at its own pace: each crowd is put
	-- where it is on its way through the blow meant for it when that blow comes.
	Zombies = {
		-- The crowd the staff hunts, the brute among them (the Doom's), slow and off to the back, so the hand's path
		-- misses it and it lives for the spikes.
		zombie("Brute", ahead(40, -8), nil, 3.2, 0.1),
		zombie("Walker", ahead(36, -4), nil, 6, 0.2),
		zombie("Runner", ahead(42, 6), nil, 9, 0.25),
		zombie("Walker", ahead(38, 1), nil, 6, 0.3),
		zombie("Walker", ahead(40, 8), nil, 6, 0.35),
		zombie("Bomber", ahead(44, 3), nil, 6, 0.4),
		zombie("Walker", ahead(44, -6), nil, 6, 0.45),
		-- The line the Death's Head chomps down, coming up it.
		zombie("Walker", line(40, 0.5), nil, 6, 0.9),
		zombie("Runner", line(46, -0.8), nil, 8, 1.0),
		zombie("Walker", line(48, 1), nil, 6, 1.1),
		zombie("Brute", line(52, -1.2), nil, 4.5, 1.2),
		zombie("Walker", line(54, 0.4), nil, 6, 1.3),
		-- Round where it bursts, one for each of its swarm's skulls (with fewer, they reached the Grasp's crowd).
		zombie("Walker", line(52, 7), nil, 5, 2.6),
		zombie("Runner", line(56, -8), nil, 7, 2.7),
		zombie("Walker", line(56, 3), nil, 5, 2.8),
		zombie("Walker", line(55, -3), nil, 5, 2.85),
		zombie("Bomber", line(58, 9), nil, 5, 2.9),
		zombie("Walker", line(60, -6), nil, 5, 2.95),
		zombie("Walker", line(53, 12), nil, 5, 3.0),
		zombie("Runner", line(59, 1), nil, 7, 3.05),
		-- The crowd the Grasp comes down on, in once the swarm is spent, and stragglers ahead of it its forearm ploughs.
		zombie("Walker", PALM * (40 / 25) + V(1, 0, 1), nil, 5, 5.1),
		zombie("Brute", PALM * (41 / 25) + V(-2, 0, -1.5), nil, 4, 5.15),
		zombie("Walker", PALM * (42 / 25) + V(2.5, 0, -2), nil, 5, 5.2),
		zombie("Runner", PALM * (45 / 25) + V(-1, 0, 2.5), nil, 7, 5.25),
		zombie("Bomber", PALM * (41 / 25) + V(3, 0, 2), nil, 5, 5.3),
		zombie("Walker", PALM * (40 / 25) + V(-3, 0, 1), nil, 5, 5.35),
		zombie("Walker", PALM * (43 / 25) + V(0.5, 0, -3.5), nil, 5, 5.4),
		zombie("Walker", PALM * (24 / 25), nil, 7, 5.2),
		zombie("Runner", PALM * (27 / 25) + V(0, 0, 1.5), nil, 8, 5.3),
		-- The crowd the spikes dive through, in as the hand goes down.
		zombie("Walker", ahead(38, 6), nil, 6, 6.4),
		zombie("Runner", ahead(44, 10), nil, 8, 6.5),
		zombie("Walker", ahead(40, 2), nil, 6, 6.6),
		zombie("Bomber", ahead(42, 11), nil, 6, 6.7),
		zombie("Walker", ahead(39, -7), nil, 6, 6.8),
		zombie("Walker", ahead(43, -11), nil, 6, 6.9),
		-- The last crowd, back in the field and coming the Lich's way (marching off along the back read as lost, the
		-- user's, 2026-12-09), so the fight and the guards' deaths stay out of the ending's close shot: a file marching
		-- across the ray's line from the right (burned as it crosses), and a group on each side coming in at the Lich
		-- slowly, stopping well short of it (Near), each the hunt of the guard on its side.
		zombie("Walker", deep(32, 12), deep(28, -28), 3.4, 7.60, nil, true, 16.4),
		zombie("Bomber", deep(36, 16), deep(32, -24), 3.4, 7.65, nil, true, 16.4),
		zombie("Walker", deep(30, 20), deep(26, -20), 3.4, 7.70, nil, true, 16.4),
		zombie("Runner", deep(38, 24), deep(34, -16), 4.2, 7.75, nil, true, 16.4),
		zombie("Walker", deep(30, 22), nil, 2.2, 7.80, 20),
		zombie("Brute", deep(34, 26), nil, 2.2, 7.85, 20),
		zombie("Walker", deep(28, 30), nil, 2.2, 7.90, 20),
		zombie("Runner", deep(36, 32), nil, 2.8, 7.95, 20),
		zombie("Walker", deep(32, 36), nil, 2.2, 8.00, 20),
		zombie("Walker", deep(38, -30), nil, 2.2, 8.05, 20),
		zombie("Brute", deep(42, -34), nil, 2.2, 8.10, 20),
		zombie("Walker", deep(36, -38), nil, 2.2, 8.15, 20),
		zombie("Walker", deep(44, -30), nil, 2.2, 8.20, 20),
	},
	Beats = {
		{ Move = "Glide", At = 0.2, Seconds = 1.6, To = HOME, Face = AHEAD },
		{ Move = "Doom", At = 1.2 },
		{
			Move = "Staff",
			Casts = { { At = 2.0, Aim = ahead(28, 0) + V(0, 3, 0) }, { At = 2.85, Aim = ahead(24, -2) + V(0, 3, 0) } },
			Hold = 0.4,
		},
		{ Move = "DeathsHead", At = 3.9, Aim = line(30, 0) + V(0, 3, 0), Reach = 29 },
		{ Move = "Grasp", At = 6.6, Way = (PALM - HOME).Unit, Target = PALM, After = 0.6 },
		{ Move = "Lance", At = 8.6, Way = AHEAD, Doomed = 4, Strength = 3 },
		{ Move = "Doomsday", At = 10.6, Way = DEEP, SweepTo = SWEEP_TO, Guard = 3.4, After = 0.2 },
		{ Move = "Reign", At = 17.0, Face = LENS_WAY, Twirl = 0.5, Plant = 1.45, Laugh = 3 },
	},
	-- The lens (Minotaur.luau's terms): what it looks at, from how far, how high over that, turned how far round it.
	-- What it looks at stands at the card's picture (FocusX): the Lich a little left of it, the crowds to its right.
	Lens = {
		{ At = 0, Look = V(-8, 4, -6), Distance = 28, Height = 5, Turn = 0.1 },
		{ At = 1.8, Look = V(4, 4, -2), Distance = 32, Height = 6, Turn = 0.04 },
		{ At = 3.4, Look = V(7, 4.5, -6), Distance = 40, Height = 10, Turn = 0 },
		{ At = 5.4, Look = V(9, 5, -9), Distance = 44, Height = 12, Turn = -0.03 },
		{ At = 7.2, Look = V(10, 5.5, -3), Distance = 40, Height = 10, Turn = -0.02 },
		{ At = 9.2, Look = V(8, 5, -4), Distance = 40, Height = 10, Turn = 0 },
		-- Doomsday: the two guards either side of the Lich, then up over the ray as it is swept.
		{ At = 11.0, Look = V(2, 10, -6), Distance = 66, Height = 10, Turn = 0.04 },
		{ At = 13.2, Look = V(8, 9, -16), Distance = 70, Height = 20, Turn = 0.1 },
		{ At = 15.6, Look = V(8, 8, -14), Distance = 62, Height = 16, Turn = 0.12 },
		-- The ending, close on the Lich from its front, low and tilted a little.
		{ At = 17.2, Look = V(0.2, 4.2, 0), Distance = 19, Height = 1.5, Turn = 0.28 },
		{ At = 18.5, Look = V(0.3, 4.4, 0), Distance = 15, Height = 0.2, Turn = 0.3 },
		{ At = 19.6, Look = V(0.3, 4.5, 0), Distance = 14.5, Height = -0.4, Turn = 0.32, Roll = 0.03 },
	},
}
