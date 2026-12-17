-- The Mandrake bundle's show in the lobby's theatre (TheatreController plays it in the SHOP's glass case): the card's
-- scene (BogMonster.luau) on the case's stage, where nothing walks in from off the picture: the Mandrake drops in
-- through the left hatch with the Frog Launcher on its shoulder, and every zombie comes down through the hatches in the
-- case's ceiling. Three seeds tossed across the case sprout into Spitter Pods among the crowds dropping in, the first
-- fed twice; four shots of the launcher, the toads hopping through a crowd packed tight enough that their hops stay in
-- the case, the fourth the bullfrog; Big Bite on the crowd along the back wall; Overgrowth, every pod overgrown and the
-- Giant Pod erupting at the right, drawn at half its size under the case's ceiling; and the card's ending, in the
-- middle of the case turned to the glass, a plant raised out of the floor beside it, the pods behind.
--
-- Data only, as BogMonster.luau. Positions are studs on the stage: its middle at the origin, +Z toward the glass (the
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
-- Where the Mandrake stands for its casts (under the left hatch it drops through), and the way it casts: across
-- the case.
local HOME = HATCHES[2]
local ACROSS = V(1, 0, 0)
-- Its garden, toward the back of the case (the ending stands in front of it).
local POD_1 = V(-6, 0, -1)
local POD_2 = V(-2, 0, -8)
local POD_3 = V(5, 0, -3)
-- The ending: walked to the middle of the case, turned to the glass, the launcher raised out to its right.
local FRONT = V(0, 0, 4)
local GLASS_WAY = V(0, 0, 1)
local SKY = FRONT + V(-6, 7.5, 12)

-- A monster dropped through hatch `hatch` at `delay`, coming at the Mandrake at `speed` (to `goal` first when one is
-- given); `isStill`: it does not go after the Mandrake (one walking off along the back of the case) until `chaseAt`.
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
	Class = "BogMonster",
	-- A world show's caster id is negative (Routes): no player's cast is mistaken for it.
	CasterId = -113,
	Seconds = 29.4,
	Loop = { From = 23.4, Seconds = 6 },
	Clear = 20.4,
	FocusX = 0.5,
	Weapon = "FrogLauncher",
	Worn = { "SpitterShoulders" },
	Hero = { At = HOME, Way = ACROSS, Scale = 1 },
	-- A later wave's: the pods reach the whole case, and the bodies a move is staged for must live until it comes.
	Health = { Mummy = 70, Cat = 45, Statue = 90, Croc = 420 },
	-- The case's own floor (its middle is the stage's origin); the theatre draws no stage of its own.
	Floor = {
		Middle = V(0, 0, 0),
		Size = Vector2.new(45, 22.4),
		Color = Color3.fromRGB(62, 64, 72),
		Tint = Color3.fromRGB(80, 82, 92),
	},
	Hatches = HATCHES,
	Fall = FALL,
	-- Every body comes at the Mandrake from the hatch it drops through (none stands waiting), timed to be on its way
	-- through the blow meant for it when that blow comes; those that pass a pod stop to bite it.
	Zombies = {
		-- The crowds the pods come up among.
		zombie("Mummy", 3, nil, 4, 1.3),
		zombie("Cat", 3, nil, 5, 1.45),
		zombie("Mummy", 1, nil, 4, 1.6),
		zombie("Croc", 1, nil, 3, 1.75),
		zombie("Mummy", 1, nil, 4, 1.9),
		zombie("Statue", 3, nil, 4, 2.05),
		-- The launcher's: packed tight in the right of the case (its toads' hops short, inside the walls).
		zombie("Mummy", 1, V(8, 0, -2), 3, 3.6),
		zombie("Mummy", 1, V(10, 0, 1), 3, 3.75),
		zombie("Cat", 1, V(9, 0, -5), 3.5, 3.9),
		zombie("Mummy", 1, V(12, 0, -1), 3, 4.05),
		zombie("Croc", 1, V(11, 0, 3), 2.5, 4.2),
		zombie("Mummy", 1, V(13, 0, -4), 3, 4.35),
		zombie("Mummy", 3, V(6, 0, -6), 3, 6.0),
		zombie("Statue", 3, V(8, 0, -7), 3, 6.15),
		zombie("Mummy", 1, V(10, 0, -6), 3, 6.3),
		zombie("Mummy", 1, V(12, 0, -8), 3, 6.45),
		-- Big Bite's: along the back wall, never at the Mandrake until the jaws have been.
		zombie("Mummy", 3, V(4, 0, -9), 2.4, 9.2, true, nil, 13),
		zombie("Mummy", 3, V(8, 0, -9.5), 2.4, 9.3, true, nil, 13),
		zombie("Croc", 1, V(10, 0, -8), 2, 9.4, true, nil, 13),
		zombie("Cat", 3, V(6, 0, -8), 3, 9.5, true, nil, 13),
		zombie("Mummy", 1, V(12, 0, -9), 2.4, 9.6, true, nil, 13),
		zombie("Mummy", 1, V(7, 0, -6), 2.4, 9.7, true, nil, 13),
		zombie("Statue", 3, V(3, 0, -7), 2.4, 9.8, true, nil, 13),
		-- The last wave round where the Giant Pod comes up, in once the jaws are gone.
		zombie("Mummy", 1, V(14, 0, 2), 2.4, 13.0, true, nil, 16.5),
		zombie("Mummy", 1, V(17, 0, -6), 2.4, 13.15, true, nil, 16.5),
		zombie("Croc", 1, V(12, 0, -2), 2, 13.3, true, nil, 16.5),
		zombie("Cat", 1, V(18, 0, 3), 3, 13.45, true, nil, 16.5),
		zombie("Mummy", 3, V(9, 0, -6), 2.4, 13.6, true, nil, 16.5),
		zombie("Mummy", 1, V(16, 0, 5), 2.4, 13.75, true, nil, 16.5),
		zombie("Statue", 3, V(6, 0, -3), 2.4, 13.9, true, nil, 16.5),
	},
	Beats = {
		{ Move = "Pods", At = 0 },
		{ Move = "Drop", At = 0.5, Height = FALL, Hold = 0.8 },
		{ Move = "Seed", At = 2.2, Spot = POD_1 },
		{ Move = "Seed", At = 2.8, Spot = POD_2 },
		{ Move = "Seed", At = 3.4, Spot = POD_3 },
		{ Move = "Feed", At = 4.1, Pod = 1 },
		{ Move = "Feed", At = 4.7, Pod = 1 },
		{ Move = "Shoot", At = 5.5, Aim = V(8, 0, -2), Count = 3 },
		{ Move = "Shoot", At = 6.3, Aim = V(10, 0, 0), Count = 4 },
		{ Move = "Shoot", At = 7.1, Aim = V(9, 0, -5), Count = 5 },
		-- The bullfrog toward the back of the case, its hops away from the glass.
		{ Move = "Shoot", At = 8.2, Aim = V(9, 0, -7), Count = 6 },
		{ Move = "Bite", At = 10.9, Spot = V(7, 0, -7) },
		{ Move = "Overgrowth", At = 13.6, Spot = V(15, 0, -4), Seconds = 6.4, Size = 0.47 },
		-- Never idle while the giant fights: toads into its wave, the last leaving the bullfrog in the dish.
		{ Move = "Shoot", At = 15.2, Aim = V(12, 0, -2), Count = 9 },
		{ Move = "Shoot", At = 16.2, Aim = V(9, 0, -6), Count = 10 },
		{ Move = "Shoot", At = 17.4, Aim = V(10, 0, 0), Count = 11 },
		-- To the middle of the case for the ending, as the Minotaur's ends there, turned to the glass.
		{ Move = "Walk", At = 18.2, Seconds = 1.5, To = FRONT, Steps = 4 },
		{ Move = "Stand", At = 19.8, Face = GLASS_WAY, Look = SKY },
		{ Move = "Raise", At = 20.8, Spot = FRONT + V(5.6, 0, -0.6), Face = GLASS_WAY },
	},
	-- From the glass, the stage's width in view: the theatre moves no camera, but the Director's lens needs keys.
	Lens = {
		{ At = 0, Look = V(0, 4, 0), Distance = 30, Height = 3, Turn = 0 },
		{ At = 20, Look = V(0, 4.5, 4), Distance = 16, Height = 0, Turn = 0 },
	},
}
