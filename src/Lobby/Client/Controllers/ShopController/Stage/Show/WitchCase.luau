-- The Witch bundle's show in the lobby's theatre (TheatreController plays it in the SHOP's glass case): the card's
-- scene (Witch.luau) on the case's stage, where nothing walks in from off the picture: the Witch calls her broom up in
-- the ceiling and drops in on it through the left hatch, the flask in her hand, and every zombie comes down through the
-- hatches in the case's ceiling. Five flasks into the crowds dropping in, a bottle, two more and the big potion; the
-- Cauldron called down in the right of the case, boiling and spitting what walks into its ring; Midnight Ride, the
-- broom climbing under the ceiling and flying a circle round the case, bottles raining onto the crowds; and the card's
-- ending, in the middle of the case turned to the glass.
--
-- Data only, as Witch.luau. Positions are studs on the stage: its middle at the origin, +Z toward the glass (the
-- audience, as the card's lens looks from +Z), +X the audience's right; Show.Placed lays it in the world. The stage
-- runs 22.5 either side and from -11.2 (the back wall) to 11.2 (the glass); the hatches stand at HATCHES.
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
-- Where the Witch rides for her casts (under the left hatch she drops through), and the way she throws: across the
-- case.
local HOME = HATCHES[2] + V(1, 0, 2)
local ACROSS = V(1, 0, 0)
-- The Cauldron, in the right of the case where the crowds drop in.
local POT = V(9, 0, -3)
-- The ride's circle, under the ceiling round the left of the case, through where she rides, and how high it flies
-- (the ceiling stands about 16 over the floor).
local RIDE = V(-6, 0, -1)
local RIDE_HEIGHT = 7
-- The ending: the middle of the case, turned to the glass.
local FRONT = V(0, 0, 3)
local GLASS_WAY = V(0, 0, 1)

-- A zombie dropped through hatch `hatch` at `delay`, coming at the Witch at `speed` (to `goal` first when one is
-- given); `isStill`: it does not go after the Witch until `chaseAt`.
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
	Class = "Witch",
	-- A world show's caster id is negative (Routes): no player's cast is mistaken for it.
	CasterId = -114,
	Seconds = 26.8,
	Loop = { From = 20.8, Seconds = 6 },
	Clear = 20.2,
	FocusX = 0.5,
	Weapon = "PoisonFlask",
	Worn = { "WitchHat" },
	Hero = { At = HOME, Way = ACROSS, Scale = 1 },
	Health = { Walker = 22, Runner = 16, Bomber = 30, Brute = 160 },
	-- The case's own floor (its middle is the stage's origin); the theatre draws no stage of its own.
	Floor = {
		Middle = V(0, 0, 0),
		Size = Vector2.new(45, 22.4),
		Color = Color3.fromRGB(62, 64, 72),
		Tint = Color3.fromRGB(80, 82, 92),
	},
	Hatches = HATCHES,
	Fall = FALL,
	-- Every body comes at the Witch from the hatch it drops through (none stands waiting), timed to be on its way
	-- through the blow meant for it when that blow comes.
	Zombies = {
		-- The flasks' crowds.
		zombie("Walker", 3, nil, 2.4, 1.4),
		zombie("Walker", 1, V(8, 0, 1), 3, 1.55),
		zombie("Runner", 3, nil, 3, 1.7),
		zombie("Walker", 1, V(6, 0, -4), 3, 1.85),
		zombie("Bomber", 3, nil, 2.4, 2.0),
		zombie("Walker", 1, V(9, 0, -1), 3, 2.15),
		-- The bottle's and the big potion's: packed in the right of the case.
		zombie("Walker", 1, V(8, 0, -2), 3, 4.4),
		zombie("Walker", 1, V(10, 0, 1), 3, 4.55),
		zombie("Runner", 1, V(9, 0, -5), 3.5, 4.7),
		zombie("Brute", 1, V(11, 0, -1), 2.5, 4.85),
		zombie("Walker", 3, V(-3, 0, -3), 3, 5.0),
		zombie("Walker", 1, V(12, 0, -3), 3, 5.15),
		-- Into the Cauldron's ring.
		zombie("Walker", 1, V(10, 0, -4), 3, 8.4),
		zombie("Walker", 1, V(8, 0, -1), 3, 8.55),
		zombie("Brute", 1, V(11, 0, -2), 2.4, 8.7),
		zombie("Runner", 3, V(-2, 0, -4), 3.5, 8.85),
		zombie("Walker", 1, nil, 3, 10.2),
		zombie("Walker", 1, nil, 3, 10.9),
		zombie("Bomber", 1, nil, 3, 11.6),
		-- The ride's: all over the case under her circle.
		zombie("Walker", 3, V(-2, 0, -7), 2.4, 12.4, true, nil, 18.5),
		zombie("Walker", 3, V(-3, 0, -7), 2.4, 12.55, true, nil, 18.5),
		zombie("Runner", 1, V(10, 0, 4), 3, 12.7, true, nil, 18.5),
		zombie("Walker", 1, V(12, 0, -5), 2.4, 12.85, true, nil, 18.5),
		zombie("Walker", 3, V(-7, 0, -8), 2.4, 13.0, true, nil, 18.5),
		zombie("Walker", 1, V(9, 0, 0), 2.4, 13.15, true, nil, 18.5),
		zombie("Walker", 3, V(1, 0, -3), 2.4, 13.3, true, nil, 18.5),
		zombie("Walker", 3, V(-4, 0, 4), 2.4, 13.45, true, nil, 18.5),
		zombie("Bomber", 3, V(6, 0, -9), 2.4, 13.6, true, nil, 18.5),
		-- Still dropping in under the ride, so its bottles never fall on an empty case.
		zombie("Walker", 1, V(8, 0, -6), 2.4, 14.8, true, nil, 18.5),
		zombie("Walker", 3, V(-5, 0, -6), 2.4, 15.1, true, nil, 18.5),
		zombie("Runner", 1, V(11, 0, 2), 3, 15.4, true, nil, 18.5),
		zombie("Walker", 3, V(2, 0, -8), 2.4, 15.7, true, nil, 18.5),
		zombie("Walker", 1, V(6, 0, 1), 2.4, 16.0, true, nil, 18.5),
		zombie("Walker", 3, V(-8, 0, -7), 2.4, 16.3, true, nil, 18.5),
	},
	Beats = {
		{ Move = "Hover", At = 0 },
		{ Move = "Summon", At = 0 },
		{ Move = "Fall", At = 0.9, Height = FALL },
		{ Move = "Flask", At = 2.6, Aim = V(6, 0, -3) },
		{ Move = "Flask", At = 3.2, Aim = V(9, 0, 0) },
		{ Move = "Flask", At = 3.8, Aim = V(3, 0, -4) },
		{ Move = "Flask", At = 4.4, Aim = V(7, 0, -1) },
		{ Move = "Flask", At = 5.0, Aim = V(2, 0, 0) },
		{ Move = "Toss", At = 5.9, Spot = V(8, 0, -2) },
		{ Move = "Flask", At = 6.6, Aim = V(7, 0, -3) },
		-- At the Walker come through the middle hatch alone (its goal): aimed at the crowd, a pick that went the crowd's way
		-- once the bodies kept apart left it to walk up to her and swing at her for two seconds.
		{ Move = "Flask", At = 7.2, Aim = V(-3, 0, -3) },
		{ Move = "Flask", At = 8.0, Aim = V(6, 0, -2) },
		-- Its ring reaches most of the case: boiled dry before the ride's crowd drops in.
		{ Move = "Cauldron", At = 9.0, Spot = POT, Seconds = 3.4 },
		{ Move = "Flask", At = 10.6, Aim = V(4, 0, -2) },
		{ Move = "Toss", At = 11.6, Spot = V(5, 0, -3) },
		{ Move = "Ride", At = 13.6, Seconds = 3.6, Center = RIDE, Turns = -1, Height = RIDE_HEIGHT },
		-- To the middle of the case for the ending, turned to the glass.
		{ Move = "Glide", At = 18.5, Seconds = 1.1, To = FRONT, Face = GLASS_WAY },
		{ Move = "Stand", At = 19.7, Face = GLASS_WAY, Look = 0 },
	},
	-- From the glass, the stage's width in view: the theatre moves no camera, but the Director's lens needs keys.
	Lens = {
		{ At = 0, Look = V(0, 4, 0), Distance = 30, Height = 3, Turn = 0 },
		{ At = 20, Look = V(0, 4.5, 4), Distance = 16, Height = 0, Turn = 0 },
	},
}
