-- The Lich bundle's show in the lobby's theatre (TheatreController plays it in the SHOP's glass case): the card's scene
-- (Lich.luau) on the case's stage, where nothing walks in from off the picture: the Lich floats down through the left
-- hatch and every zombie drops through the three hatches in the case's ceiling. The Doom marks the brute; the Skull
-- Staff's two casts and its Death's Head across the case; the Grasp of the Grave (a smaller hand, to stand under the
-- ceiling) down on the crowd dropped in on the right, pulling it under into piles of bones; Corpse Lance out of them;
-- Doomsday's guards (drawn small enough to float under the ceiling, rising either side of the Lich toward the glass
-- and the back wall) and its ray run across the case to the right wall, which it burns; and the card's ending, turned
-- to the glass: the staff twirled and planted, the Lich hovering over it, laughing now and then.
--
-- Data only, as Lich.luau. Positions are studs on the stage: its middle at the origin, +Z toward the glass (the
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
-- Where the Lich stands for its casts (the case's left, half way back), and the way it casts: across the case.
local HOME = V(-14, 0, -2)

-- A zombie dropped through hatch `hatch` at `delay`, coming at the Lich at `speed` (to `goal` first when one is given);
-- `isStill`: it does not go after the Lich (one walking off along the back of the case) until `chaseAt`.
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

-- The way the Lich casts: across the case, from the left.
local ACROSS = V(1, 0, 0)
-- Where the Grasp comes down, and the ray: across toward the right, swept toward the back as it burns.
local PALM = V(8, 0, -3.5)
-- Across the case, swept a little toward the back (aimed into the back corner it read as off: the user's,
-- 2026-12-09); narrower than the card's (Half), so the front of the case stays clear for the guards' crowd.
local RAY = V(1, 0, -0.12).Unit
local SWEEP_TO = V(1, 0, -0.3).Unit
local GLASS_WAY = V(0, 0, 1)

return {
	Class = "Lich",
	-- A world show's caster id is negative (Routes): no player's cast is mistaken for it.
	CasterId = -111,
	Seconds = 30,
	Loop = { From = 23.3, Seconds = 6 },
	Clear = 22.4,
	FocusX = 0.5,
	Weapon = "SkullStaff",
	Worn = { "LichCrown", "Phylactery" },
	-- ArmsIn: its arms slid in against the torso's sides when opened (Hero's armIn).
	Hero = { At = HATCHES[2], Way = ACROSS, Scale = 1, Glide = true, ArmsIn = true },
	Health = { Brute = 700 },
	-- The case's own floor (its middle is the stage's origin); the theatre draws no stage of its own.
	Floor = {
		Middle = V(0, 0, 0),
		Size = Vector2.new(45, 22.4),
		Color = Color3.fromRGB(62, 64, 72),
		Tint = Color3.fromRGB(80, 82, 92),
	},
	Hatches = HATCHES,
	Fall = FALL,
	-- Every body comes at the Lich from the hatch it drops through (none stands waiting), timed to be on its way
	-- through the blow meant for it when that blow comes.
	Zombies = {
		-- The crowd the staff hunts, the brute among them (the Doom's), slow, along the back so the hand's path misses it.
		-- All through the far hatch: one through the middle one reached the Lich before the skulls, and swung at it.
		zombie("Brute", 1, V(4, 0, -8), 2.6, 0.3),
		zombie("Walker", 1, nil, 5, 0.5),
		zombie("Runner", 1, nil, 6.5, 0.6),
		zombie("Walker", 1, nil, 5, 0.7),
		zombie("Bomber", 1, nil, 5, 0.85),
		zombie("Walker", 1, nil, 5, 1.0),
		-- The line the Death's Head chomps down, coming across the case.
		zombie("Walker", 1, V(10, 0, -1.4), 5, 2.4),
		zombie("Runner", 1, V(12, 0, -0.8), 6, 2.55),
		zombie("Walker", 1, V(14, 0, -1.2), 5, 2.7),
		zombie("Walker", 1, nil, 5, 2.85),
		-- Round where it bursts, one for most of its swarm's skulls.
		zombie("Walker", 1, V(13, 0, -5), 4, 3.2),
		zombie("Runner", 1, V(13, 0, 2), 5, 3.35),
		zombie("Walker", 1, V(14, 0, -0.5), 4, 3.5),
		zombie("Walker", 3, V(4, 0, -7.5), 4, 3.65),
		zombie("Bomber", 1, V(14, 0, -6.5), 4, 3.8),
		-- The crowd the Grasp comes down on, in once the swarm is spent, and a straggler its forearm ploughs through.
		zombie("Walker", 1, nil, 4, 7.0),
		zombie("Brute", 1, nil, 3.2, 7.1),
		zombie("Walker", 1, nil, 4, 7.15),
		zombie("Runner", 1, nil, 5, 7.25),
		zombie("Bomber", 1, nil, 4, 7.3),
		zombie("Walker", 1, nil, 4, 7.4),
		zombie("Walker", 3, nil, 5, 7.6),
		-- The crowd the spikes dive through, in as the hand goes down.
		zombie("Walker", 3, nil, 4.5, 9.3),
		zombie("Runner", 1, nil, 5.5, 9.4),
		zombie("Walker", 3, nil, 4.5, 9.5),
		zombie("Bomber", 1, nil, 4.5, 9.6),
		zombie("Walker", 1, nil, 4.5, 9.7),
		-- The last crowd, all coming the Lich's way (one walking off read as lost, the user's, 2026-12-09): a file
		-- crossing the ray's line right of the case's middle (burned as it goes), and a group in at the front for the
		-- guards to hunt, walking along the glass toward the Lich's side, out of the ray's way (it fires along the
		-- middle and is swept toward the back: a group by the right wall's back corner was burned with the file and
		-- left the guards nothing).
		zombie("Walker", 1, V(7, 0, -6), 3, 11.0, true, nil, 14.0),
		zombie("Bomber", 3, V(-3, 0, -7), 3, 11.1, true, nil, 14.0),
		zombie("Walker", 1, V(9, 0, -3), 3, 11.2, true, nil, 14.0),
		zombie("Runner", 3, V(-1, 0, -4), 3.6, 11.3, true, nil, 14.0),
		-- In once the Lance's spikes are down (they took two that came in sooner), and out of the ray's line, toward the
		-- glass, before it fires (it reaches z 2.5 or so on the right).
		zombie("Walker", 1, V(11, 0, 7.5), 3.4, 12.3, true, nil, 20.5),
		zombie("Walker", 1, V(13, 0, 8.5), 3.4, 12.4, true, nil, 20.5),
		zombie("Walker", 1, V(9, 0, 8), 3.4, 12.5, true, nil, 20.5),
		zombie("Walker", 1, V(15, 0, 7), 3.4, 12.6, true, nil, 20.5),
		-- More of it as the first are struck, in at the right hatch once the ray has swept past it toward the back
		-- (about 17.2: landing in its beam they burned, and the guard had nothing left). One: the guard's slam took a
		-- whole column of them while they walked bunched, and kept apart they lived to the end, the guard dying as it
		-- chased the last in front of the Lich.
		zombie("Runner", 1, V(12, 0, 7), 3.8, 17.35, true, nil, 21),
		-- The back guard's (each guard hunts its own side of the ray's line): in through the middle hatch once the Lance's
		-- spikes are down and walking to the back left, behind the ray's line; then more through the left hatch once the
		-- ray is out and the Lich has glided off it (the guard waits at its post between: a group through the middle
		-- hatch as the ray went out drew it beside where the Lich ends).
		zombie("Walker", 3, V(-10.5, 0, -10.5), 3.4, 12.2, true, nil, 21.5),
		zombie("Runner", 3, V(-7.5, 0, -10.3), 3.8, 12.35, true, nil, 21.5),
		zombie("Walker", 3, V(-9, 0, -9.8), 2.6, 12.5, true, nil, 21.5),
		zombie("Walker", 3, V(-6, 0, -10.6), 2.2, 12.65, true, nil, 21.5),
		zombie("Walker", 2, V(-16, 0, -9.5), 3, 19.45, true, nil, 22),
		zombie("Runner", 2, V(-12.5, 0, -10.5), 3.4, 19.55, true, nil, 22),
		zombie("Walker", 2, V(-13.5, 0, -7.5), 3, 19.65, true, nil, 22),
	},
	Beats = {
		{ Move = "Descend", At = 0.5, Height = FALL, Seconds = 1.1, Hold = 0.3 },
		{ Move = "Glide", At = 1.9, Seconds = 0.9, To = HOME, Face = ACROSS },
		{ Move = "Doom", At = 2.6, Reach = 1 },
		{
			Move = "Staff",
			Casts = { { At = 3.1, Aim = V(5, 3, -1) }, { At = 3.95, Aim = V(9, 3, -1) } },
			Hold = 0.4,
		},
		{ Move = "DeathsHead", At = 4.7, Aim = V(10, 3, -1), Reach = 20 },
		{ Move = "Grasp", At = 8.6, Way = ACROSS, Target = PALM, Radius = 5, After = 0.6 },
		{ Move = "Lance", At = 10.8, Way = ACROSS, Doomed = 4, Strength = 3, Gather = 1.4 },
		{
			Move = "Doomsday",
			At = 12.6,
			Way = RAY,
			SweepTo = SWEEP_TO,
			-- Hunting a while past the ray's end (18.3), so the guard risen behind it gets across to the crowd too.
			Guard = 7.4,
			GuardSize = 0.45,
			Half = 4,
			OwnSide = true,
			After = 0.2,
			-- The guards float in the case's back half (two corners, laid in the world with the scene): hunting at the
			-- front, the one rising by the glass stood in front of the ray and its bones fell out past the glass.
			Room = { A = V(-20, 0, -9.5), B = V(20, 0, 6) },
			-- What is within this of where the Lich cast it is left to the ending's plant: the Lich has glided off that
			-- spot by the time the back guard's last crowd comes in through the hatch beside it.
			Keep = 2,
		},
		-- To the middle of the case for the ending, as the Minotaur's ends there, turned to the glass: floated up off
		-- the floor on an arc bowed toward the glass, clear of the back guard's crowd coming in behind it, turning as
		-- it comes (a straight slide turned at its end read as a robot's).
		{
			Move = "Glide",
			At = 18.8,
			Seconds = 1.8,
			To = V(0, 0, -4),
			Face = GLASS_WAY,
			Rise = 1.2,
			Bow = V(0, 0, 2.5),
			TurnFrom = 0.35,
		},
		{ Move = "Reign", At = 20.7, Face = GLASS_WAY, Twirl = 0.5, Plant = 1.45, Laugh = 3 },
	},
	-- From the glass, the stage's width in view: the theatre moves no camera, but the Director's lens needs keys.
	Lens = {
		{ At = 0, Look = V(0, 4, 0), Distance = 30, Height = 3, Turn = 0 },
		{ At = 20, Look = V(0, 4.5, -4), Distance = 18, Height = 0, Turn = 0 },
	},
}
