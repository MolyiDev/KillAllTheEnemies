-- The Gargoyle bundle's show in the lobby's theatre (TheatreController plays it in the SHOP's glass case): the card's
-- scene (Gargoyle.luau) on the case's stage, where nothing walks in from off the picture: the Gargoyle flies down
-- through the left hatch, its rock forming over its palm, and every zombie and both statues come down through the
-- hatches in the case's ceiling. Two Stone Wards crash down through the middle and right hatches among the crowds
-- dropping in, and the bodies coming in after them bite the stone; three throws of the Boulder across the case (the
-- first three rocks: the later ones' bursts are wider than the case), the third pressed in its window; Shatter, the Gargoyle and both statues bursting open into their biters; Awakening, the
-- roar and both statues tearing free and swooping on the crowds under the ceiling; and the card's ending, in the middle
-- of the case turned to the glass: hovering on its beating wings with the boulder floating over its palm, snapped
-- whole with a burst of light.
--
-- Data only, as Gargoyle.luau. Positions are studs on the stage: its middle at the origin, +Z toward the glass (the
-- audience, as the card's lens looks from +Z), +X the audience's right; Show.Placed lays it in the world. The stage
-- runs 22.5 either side and from -11.2 (the back wall) to 11.2 (the glass); the hatches stand at HATCHES.
local V = Vector3.new

local KINDS = {
	Mummy = "Basic",
	Cat = "Fast",
	Croc = "Slammer",
	Statue = "Exploding",
}
-- The case's hatches on the stage (tools/lobby/theatre.py's HATCHES, turned into the stage's frame).
local HATCHES = { V(15, 0, -3), V(-15, 0, -3), V(0, 0, -5.5) }
-- How far over its floor a body is held out of sight in the ceiling before it drops (feet over the ceiling's plane).
local FALL = 16.2
-- Where the Gargoyle hovers for its casts (the case's left, half way back), and the way it casts: across the case.
local HOME = V(-14, 0, -1)
local ACROSS = V(1, 0, 0)
local GLASS_WAY = V(0, 0, 1)

-- A monster dropped through hatch `hatch` at `delay`, coming at the Gargoyle at `speed` (to `goal` first when one is
-- given); `isStill`: it does not go after the Gargoyle (one walking off along the back of the case) until `chaseAt`.
local function zombie(
	kind: string,
	hatch: number,
	goal: Vector3?,
	speed: number,
	delay: number,
	isStill: boolean?,
	near: number?,
	chaseAt: number?
)
	local at = HATCHES[hatch]
	return {
		Kind = kind,
		Data = KINDS[kind],
		At = at,
		Goal = goal,
		Speed = speed,
		Delay = delay,
		Face = (goal or HOME) - at,
		Chase = not isStill,
		Near = near,
		ChaseAt = chaseAt,
	}
end

return {
	Class = "Gargoyle",
	-- A world show's caster id is negative (Routes): no player's cast is mistaken for it.
	CasterId = -112,
	Seconds = 28,
	Loop = { From = 21.8, Seconds = 6 },
	Clear = 21.0,
	FocusX = 0.5,
	Weapon = "Boulder",
	Worn = { "GargoyleWings" },
	Hero = { At = HATCHES[2], Way = ACROSS, Scale = 1, Glide = true },
	-- The case's own floor (its middle is the stage's origin); the theatre draws no stage of its own.
	Floor = {
		Middle = V(0, 0, 0),
		Size = Vector2.new(45, 22.4),
		Color = Color3.fromRGB(62, 64, 72),
		Tint = Color3.fromRGB(80, 82, 92),
	},
	Hatches = HATCHES,
	Fall = FALL,
	-- The Croc Brute stands the blows the Heavy it replaced did.
	Health = { Croc = 198 },
	-- Every body comes at the Gargoyle from the hatch it drops through (none stands waiting), timed to be on its way
	-- through the blow meant for it when that blow comes; those that pass a statue stop to bite it.
	Zombies = {
		-- The crowds the two statues land among.
		zombie("Mummy", 3, nil, 4, 1.2),
		zombie("Cat", 3, nil, 5, 1.35),
		zombie("Mummy", 3, nil, 4, 1.5),
		zombie("Mummy", 1, nil, 4, 1.7),
		zombie("Croc", 1, nil, 3, 1.85),
		zombie("Mummy", 1, nil, 4, 2.0),
		zombie("Statue", 1, nil, 4, 2.15),
		-- The Boulder's three lines, each in once the throw before it has burst.
		zombie("Mummy", 1, V(10, 0, 1), 4, 3.2),
		zombie("Cat", 1, V(12, 0, 3), 5, 3.35),
		zombie("Mummy", 1, V(13, 0, -1), 4, 3.5),
		zombie("Mummy", 1, V(17, 0, 4), 4, 4.9),
		zombie("Statue", 1, V(18, 0, -6), 4, 5.05),
		zombie("Mummy", 1, V(16, 0, -8), 4, 5.2),
		zombie("Croc", 1, V(19, 0, 2), 3, 6.2),
		zombie("Mummy", 1, V(20, 0, -4), 4, 6.35),
		zombie("Cat", 1, V(18, 0, 6), 5, 6.5),
		-- The biters on both statues, Shatter's shards' as it bursts.
		zombie("Mummy", 3, nil, 3.5, 7.4),
		zombie("Mummy", 3, nil, 3.5, 7.55),
		zombie("Cat", 3, nil, 4, 7.7),
		zombie("Mummy", 1, nil, 3.5, 8.4),
		zombie("Statue", 1, nil, 3.5, 8.55),
		zombie("Mummy", 1, nil, 3.5, 8.7),
		-- Through the middle hatch: the left one is over the Gargoyle, and its body walked into it and swung.
		zombie("Mummy", 3, nil, 3.5, 8.0),
		-- The crowds the awake statues swoop on, never at the Gargoyle until they are home: along the back of the case.
		zombie("Mummy", 1, V(8, 0, -8), 2.4, 11.0, true, nil, 17.6),
		zombie("Mummy", 1, V(11, 0, -10), 2.4, 11.15, true, nil, 17.6),
		zombie("Croc", 1, V(13, 0, -9), 2, 11.3, true, nil, 17.6),
		zombie("Mummy", 3, V(-3, 0, -9), 2.4, 11.2, true, nil, 17.6),
		zombie("Cat", 3, V(-1, 0, -9.5), 3, 11.35, true, nil, 17.6),
		zombie("Mummy", 3, V(-7, 0, -6), 2.4, 11.5, true, nil, 17.6),
		zombie("Mummy", 1, V(18, 0, 5), 2.4, 14.0, true, nil, 17.6),
		zombie("Statue", 1, V(14, 0, 6), 2.4, 14.15, true, nil, 17.6),
		zombie("Mummy", 3, V(4, 0, 2), 2.4, 14.3, true, nil, 17.6),
		zombie("Mummy", 3, V(-2, 0, 4), 2.4, 14.45, true, nil, 17.6),
		-- A third wave for the statues' second swoops: with none left they went home early (the user's, 2026-12-09).
		zombie("Mummy", 1, V(11, 0, -7), 2.4, 15.0, true, nil, 17.6),
		zombie("Cat", 1, V(16, 0, -8), 3, 15.1, true, nil, 17.6),
		zombie("Mummy", 3, V(-5, 0, -8), 2.4, 15.2, true, nil, 17.6),
		zombie("Mummy", 3, V(-8, 0, -6), 2.4, 15.3, true, nil, 17.6),
		zombie("Statue", 1, V(13, 0, 3), 2.4, 15.4, true, nil, 17.6),
	},
	Beats = {
		{ Move = "Statues", At = 0 },
		{ Move = "Descend", At = 0.5, Height = FALL, Seconds = 1.1, Hold = 0.3 },
		{ Move = "Fly", At = 1.9, Seconds = 0.9, To = HOME, Face = ACROSS },
		-- The case is small: its rocks are the first three throws' (bursts of 10 to 15 studs), the fourth held at the end.
		{ Move = "Rock", At = 0.5, Count = 0 },
		-- Through the middle and the right hatches.
		{ Move = "Ward", At = 2.4, Spot = HATCHES[3], Pose = 1 },
		{ Move = "Ward", At = 3.1, Spot = HATCHES[1], Pose = 3 },
		{ Move = "Throw", At = 4.4, Aim = V(10, 3, -1) },
		{ Move = "Throw", At = 6.0, Aim = V(16, 3, -5) },
		{ Move = "Ring", At = 6.2 },
		{ Move = "Throw", At = 7.3, Aim = V(17, 3, -2), Timed = true },
		{ Move = "Shatter", At = 9.6 },
		-- Its drift out over the field halved: the case is small.
		{ Move = "Awaken", At = 11.6, Seconds = 5.6, TopUp = 2, Drift = 0.5 },
		-- To the middle of the case for the ending, as the Minotaur's ends there, turned to the glass: up off its hover
		-- on an arc bowed toward the back wall, flaring in.
		{
			Move = "Fly",
			At = 17.6,
			Seconds = 2.2,
			To = V(0, 0, 3),
			Face = GLASS_WAY,
			Rise = 2,
			Bow = V(0, 0, -1.5),
			TurnFrom = 0.4,
		},
		{ Move = "Reign", At = 19.8, Face = GLASS_WAY, Snap = 1.6, Lift = 1 },
	},
	-- From the glass, the stage's width in view: the theatre moves no camera, but the Director's lens needs keys.
	Lens = {
		{ At = 0, Look = V(0, 4, 0), Distance = 30, Height = 3, Turn = 0 },
		{ At = 20, Look = V(0, 4.5, 3), Distance = 18, Height = 0, Turn = 0 },
	},
}
