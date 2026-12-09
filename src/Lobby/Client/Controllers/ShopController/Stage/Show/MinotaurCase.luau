-- The Minotaur bundle's show in the lobby's theatre (TheatreController plays it in the SHOP's glass case): the card's
-- scene (Minotaur.luau) on the case's stage, where nothing walks in from off the picture: the hero and every zombie
-- come down through the three hatches in the case's ceiling. The hero drops in and charges a line of zombies across
-- the case, dumps the heap with a roar; the Double Axe's combo into a group from the right; the Ghost Axe (shorter, to
-- stand under the ceiling) over a crowd on the left; Frenzy's hop (low, under the ceiling) into the crowd come round
-- the middle, turned to the glass in the air as the card turns him to its lens; and the giant he stays tosses the axe,
-- plants it and leans on it, facing the glass, to the end: the card's ending (Minotaur.luau), never a walk or a turn of
-- its own.
--
-- Data only, as Minotaur.luau. Positions are studs on the stage: its middle at the origin, +Z toward the glass (the
-- audience, as the card's lens looks from +Z), +X the audience's right; Show.Placed lays it in the world. The stage runs
-- 22.5 either side and from -11.2 (the back wall) to 11.2 (the glass); the hatches stand at HATCHES.
local V = Vector3.new

local KINDS = {
	Walker = "Basic",
	Runner = "Fast",
	Brute = "Heavy",
	Bomber = "Exploding",
}
-- The case's hatches on the stage (tools/lobby/theatre.py's HATCHES, turned into the stage's frame).
local HATCHES = { V(15, 0, -3), V(-15, 0, -3), V(0, 0, -5.5) }
-- How far over its floor a body is held out of sight in the ceiling before it drops (feet over the ceiling's plane).
local FALL = 16.2

-- A zombie dropped through hatch `hatch` at `delay`, walking to `goal` at `speed`; once there it goes after the hero
-- `near` studs short of it, unless `isStill` (a line waiting for the charge, facing `face`).
local function zombie(
	kind: string,
	hatch: number,
	goal: Vector3,
	speed: number,
	delay: number,
	isStill: boolean?,
	near: number?,
	face: Vector3?
)
	local at = HATCHES[hatch]
	return {
		Kind = kind,
		Data = KINDS[kind],
		At = at,
		Goal = goal,
		Speed = speed,
		Delay = delay,
		Face = face or (goal - at),
		Chase = not isStill,
		Near = near,
	}
end

-- The fight is kept in the stage's back half: the floor its blows break is thrown up in slabs, which stood over the
-- sill and through the glass from the front half (the offline film, 2026-12-08).
local RUSH_FROM, RUSH_TO = V(-15, 0, -4), V(5, 0, -4.5)
-- The giant lands toward the back, already facing the glass (turned in the leap): his blow lands about 13 studs ahead
-- of a giant, and his axe, held out where it landed, reached the glass from 15 back (the offline films, 2026-12-08), so
-- the case is as deep as the room. Landed half aside and squared up in the settle, the turn read as a robot's (round
-- three).
local LANDING = V(2, 0, -7.5)
local GLASS_WAY = V(0, 0, 1)
-- The line the charge runs through, along its path, facing the hero.
local AT_HERO = RUSH_FROM - RUSH_TO

return {
	Seconds = 23,
	Loop = { From = 16.9, Seconds = 5.712 },
	Clear = 12.7,
	FocusX = 0.5,
	Weapon = "DoubleAxe",
	Worn = { "Horns", "BullTail", "TrophyBelt" },
	Hero = { At = RUSH_FROM, Way = RUSH_TO - RUSH_FROM, Scale = 1.12 },
	-- The case's own floor (its middle is the stage's origin); the theatre draws no stage of its own.
	Floor = {
		Middle = V(0, 0, 0),
		Size = Vector2.new(45, 22.4),
		Color = Color3.fromRGB(62, 64, 72),
		Tint = Color3.fromRGB(80, 82, 92),
	},
	Hatches = HATCHES,
	Fall = FALL,
	Zombies = {
		-- The line, from the back hatch, coming at him along the charge's path.
		zombie("Walker", 3, V(-3, 0, -4.15), 6, 0.1, nil, nil, AT_HERO),
		zombie("Runner", 3, V(0, 0, -4.23), 8, 0.3, nil, nil, AT_HERO),
		zombie("Brute", 3, V(3, 0, -4.3), 5, 0.5, nil, nil, AT_HERO),
		zombie("Walker", 3, V(6, 0, -4.38), 6, 0.7, nil, nil, AT_HERO),
		-- Out of the right hatch once the heap has landed (earlier, the charge's catch and the roar took them), into
		-- the axe's combo.
		zombie("Runner", 1, V(9, 0, -6), 10, 4.05),
		zombie("Walker", 1, V(11, 0, -3), 9, 4.15),
		zombie("Bomber", 1, V(12, 0, -7.5), 9, 4.25),
		zombie("Brute", 1, V(10, 0, -1.5), 8, 4.35),
		zombie("Walker", 1, V(13, 0, -4.5), 9, 4.45),
		-- Out of the left hatch as the combo ends, waiting 9 studs off the hero inside the ghost axe's rectangle.
		zombie("Walker", 2, V(-6, 0, -4.5), 8, 5.8, nil, 9),
		zombie("Runner", 2, V(-8, 0, -1.5), 9, 5.92, nil, 9),
		zombie("Walker", 2, V(-10, 0, -6), 8, 6.04, nil, 9),
		zombie("Bomber", 2, V(-7, 0, 0), 8, 6.16, nil, 9),
		zombie("Brute", 2, V(-11, 0, -3), 7, 6.28, nil, 9),
		zombie("Walker", 2, V(-12, 0, -0.5), 8, 6.4, nil, 9),
		-- Round the middle for the giant's landing, once the ghost axe is down, landed and closing before it comes.
		-- None in front of it: its blast throws what it kills away from it, and a body thrown at the glass from
		-- there flew through it.
		zombie("Walker", 3, V(-6, 0, -4.5), 9, 8.2),
		zombie("Runner", 3, V(4, 0, -6), 11, 8.3),
		zombie("Brute", 3, V(4.5, 0, -2.5), 8, 8.4),
		zombie("Walker", 2, V(-5, 0, -2), 9, 8.35),
		zombie("Walker", 1, V(6.5, 0, -4), 9, 8.45),
		zombie("Runner", 3, V(-1.5, 0, -7.5), 10, 8.5),
	},
	Beats = {
		{ Move = "Drop", Id = -101, At = 0.5, Height = FALL, Hold = 0.8 },
		{ Move = "Rush", Id = -102, At = 2.5, Seconds = 1.1, From = RUSH_FROM, To = RUSH_TO, Roar = 0.85 },
		{
			Move = "Combo",
			At = 5.4,
			-- Toward the back right: a sweep's slash fans 70 degrees either side of it at the weapon's reach, and faced
			-- straight across the stage its near end ran out past the glass (the offline film, 2026-12-08).
			Way = V(1, 0, -0.45),
			Kills = 0.8,
			Hold = 0.6,
			Swings = { { Kind = "Left", At = 5.4 }, { Kind = "Right", At = 5.9 }, { Kind = "Slam", At = 6.4 } },
		},
		{
			Move = "GhostAxe",
			Id = -103,
			At = 7.2,
			Way = V(-1, 0, -0.12),
			Speed = 1.4,
			After = 0.35,
			Length = 11.5,
			Half = 4.5,
		},
		{
			Move = "Frenzy",
			Id = -104,
			At = 9.4,
			To = LANDING,
			Flight = 0.75,
			-- Turned toward the glass in the air, as the card turns him to its lens.
			Face = GLASS_WAY,
			Hold = 1.4,
			-- A little smaller than the card's giant (2), to stand and swing under the case's ceiling.
			Grown = 1.8,
			Radius = 9,
			Apex = 3.2,
		},
		{
			Move = "Flourish",
			At = 11.8,
			Settle = 0.9,
			Round = { Throw = 0.7, Flight = 0.7, Seconds = 3.35 },
			Loop = 5.712,
		},
	},
	-- From the glass, the stage's width in view: the theatre moves no camera, but the Director's lens needs keys.
	Lens = {
		{ At = 0, Look = V(0, 4, 0), Distance = 30, Height = 3, Turn = 0 },
		{ At = 16, Look = V(-3, 4.5, 2), Distance = 18, Height = 0, Turn = 0.2 },
	},
}
