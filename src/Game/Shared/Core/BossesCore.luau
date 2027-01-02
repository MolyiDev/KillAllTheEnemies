-- What both sides agree on about a boss's fight: where a target stands round its body, how its runs move, and its
-- intro's clock and camera, so the server times and the client draws the same things.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")
local giantScenes = require(ReplicatedStorage.Shared.Utils.giantScenes)
local TData = require(ReplicatedStorage.Types.TData)

local BossesCore = {}

-- A guard's glow (TEnemy.Glow): its own Highlight's fill, this transparent between hits.
BossesCore.GLOW_TRANSPARENCY = 0.55

-- The Crystal T-Rex's armor (TEnemyBoss.Armor): a piece's place here is its number everywhere (EBossMoves, the marks of
-- its ambushes), and the order they break in.
BossesCore.ARMOR = table.freeze({ "Tail", "Back", "Head" })
-- Its armor as one number (EnemiesService.SetState, so whoever is shown it late wears it right): two bits a piece, 0
-- whole, 1 cracked, 2 a stump, and HEART_OPEN added once its heart is bare.
BossesCore.ARMOR_WHOLE = 0
BossesCore.ARMOR_CRACKED = 1
BossesCore.ARMOR_STUMP = 2
BossesCore.HEART_OPEN = 64

function BossesCore.ArmorOf(state: number, piece: number): number
	return bit32.extract(state, (piece - 1) * 2, 2)
end

function BossesCore.WithArmor(state: number, piece: number, look: number): number
	return bit32.replace(state, look, (piece - 1) * 2, 2)
end

-- The intro's roar plays in slow motion: at ROAR_SPEED for ROAR_SLOW seconds of real time, then back up to full speed
-- over ROAR_RAMP. The camera, the effects and the server's hold all run off IntroClock, so they agree.
BossesCore.ROAR_SPEED = 0.3
BossesCore.ROAR_SLOW = 0.7
BossesCore.ROAR_RAMP = 0.6

-- A pounce's arc over the straight line from where it leaves to where it lands: this many studs plus this share of
-- its length, at its middle.
BossesCore.POUNCE_ARC_MIN = 5
BossesCore.POUNCE_ARC_SHARE = 0.22
-- A brood's drop leaves it dazed this long after its BroodDrop clip ends: the party's window.
BossesCore.BROOD_DAZE = 1.5

-- The Web Storm's clip seconds (spider_clips.py). STORM_REARS: up on its hind legs, too far to simply step down. STORM_FALL:
-- its front blades start to fall back to the floor. A spray given up goes on from STORM_OVER, its last heave: the end of the
-- sweep swings home, the spray runs dry, and it falls under its own weight. STORM_DOWN: it has landed and taken the weight,
-- so another move can start out of the crouch.
BossesCore.STORM_REARS = 0.8
BossesCore.STORM_OVER = 5.1
BossesCore.STORM_FALL = 5.55
BossesCore.STORM_DOWN = 6.25

-- An arena part with a face over this many studs both ways is a wall to a scene's camera (an intro's, an execution's):
-- too big to take out of a shot, so the camera comes in front of it. Anything smaller in a shot is faded out for the
-- client watching (Client/Utils/clearView), so to the server's picks it costs VIEW_PROP_COST of a wall.
BossesCore.VIEW_WALL = 24
local VIEW_PROP_COST = 0.25

-- ShotsBlocked's ray, which only the arena stops: made when the arena is first seen, not here, since this module is
-- also loaded where there is no engine to make one (tools/lune).
local sightParams: RaycastParams? = nil
local sightArena: Instance? = nil

-- The intro's camera keys, as delivered with the scene (its BossCutscene script): authored at the delivered body's
-- scale 1, in the ground frame of the delivered RootPart (where the walk-in ends, a little ahead of the hips), x to
-- the body's right, -z ahead of it. IntroFrame turns them into world space. Each shot is a run of keys (time on the intro's clock, eye, look, field of view, roll in degrees,
-- the ease INTO the key); a shot starts where the last one ends, with a cut.
export type TShotKey = {
	Time: number,
	Eye: Vector3,
	Look: Vector3,
	Fov: number,
	Roll: number,
	Ease: string?,
}
export type TSlowBeat = { At: number, Scale: number, In: number, Hold: number, Out: number }

local function key(time: number, eye: Vector3, look: Vector3, fov: number, roll: number?, ease: string?): TShotKey
	return { Time = time, Eye = eye, Look = look, Fov = fov, Roll = roll or 0, Ease = ease }
end

local V = Vector3.new
-- A beat of an execution's slow motion (EXECUTION_SLOW).
local function slowBeat(at: number, scale: number, easeIn: number, hold: number, easeOut: number): TSlowBeat
	return table.freeze({ At = at, Scale = scale, In = easeIn, Hold = hold, Out = easeOut })
end

-- `bySet` with the T-Rex's for his Crystal self too: the same skeleton, clips and scenes.
local function likeTRex<T>(bySet: { [string]: T }): { [string]: T }
	bySet.CrystalTRex = bySet.TRex
	return table.freeze(bySet)
end

local introShots: { [string]: { { TShotKey } } } = {
	TRex = table.freeze({
		-- Ground level, feet stomping out of the fog.
		{
			key(0.0, V(3.8, 0.7, 2.5), V(1.0, 1.2, 8.0), 55, 4),
			key(1.75, V(3.4, 0.9, 1.0), V(0.8, 1.7, 5.0), 52, 1, "Linear"),
		},
		-- A low dolly backwards as it walks at the camera, the skull looming.
		{
			key(1.75, V(-2.5, 2.0, -9.0), V(0, 5.5, -1.0), 60, -3),
			key(3.6, V(-2.0, 2.4, -14.5), V(0, 6.2, -5.0), 55, 0, "Out"),
		},
		-- Round the head while it hunts, ending eye to eye.
		{
			key(3.6, V(8.0, 6.0, -3.0), V(0, 6.3, -5.5), 50, 0),
			key(4.6, V(6.0, 5.5, -11.0), V(0, 6.3, -5.5), 48, 0, "Linear"),
			key(5.6, V(0.8, 6.0, -12.0), V(0, 6.5, -5.5), 40, 0, "Out"),
		},
		-- A dutch low angle for the stomp.
		{
			key(5.6, V(9.0, 0.6, 4.0), V(0.5, 2.5, -3.0), 72, -9),
			key(6.7, V(8.2, 0.7, 2.5), V(0.5, 3.0, -3.0), 70, -7, "Linear"),
		},
		-- A tight creep on the skull as it coils up.
		{
			key(6.7, V(1.5, 4.2, -11.0), V(0, 4.2, -5.0), 40, 2),
			key(7.35, V(1.1, 4.1, -9.5), V(0, 4.3, -5.0), 38, 0, "In"),
		},
		-- The roar: a low three-quarter profile arcing round to the front.
		{
			key(7.35, V(7.5, 2.0, -10.5), V(0, 8.5, -4.0), 80, -4),
			key(8.3, V(4.5, 3.0, -13.0), V(0, 9.0, -4.0), 76, 3, "Out"),
			key(9.45, V(-2.0, 4.0, -13.5), V(0, 8.5, -3.0), 70, 4, "Linear"),
		},
		-- A snap in on the chomp.
		{
			key(9.45, V(1.5, 4.8, -10.0), V(0, 4.8, -4.0), 38, 0),
			key(9.75, V(1.3, 4.7, -9.2), V(0, 4.7, -4.0), 36, 0, "Out"),
		},
		-- The hero pull back, craning up for the title.
		{
			key(9.75, V(1.5, 3.5, -10.0), V(0, 4.5, -3.0), 55, 0),
			key(12.9, V(4.0, 9.0, -24.0), V(0, 4.0, -2.0), 60, 0, "InOut"),
		},
	}),
	-- The Spider Queen's, authored on its rig at the size it is played (its Intro clip: lowered on its thread to the
	-- floor by 3.0 s, its study of the players, the sharpening 4.7-7.3, the coil, reared up and screeching 7.95-9.9,
	-- its blades into the floor at 10.15 and its jaws' snap at 10.55).
	Spider = table.freeze({
		-- From the floor, looking up the thread as it comes down out of the sky, spinning on it.
		{
			key(0.0, V(10, 1.5, -30), V(0, 34, -8), 62, -4),
			key(1.3, V(8.5, 2, -27), V(0, 12, -3), 58, 2, "Out"),
		},
		-- Down at its feet as they reach the floor, one pair after the other.
		{
			key(1.3, V(-15, 1, -9), V(0, 5, -3), 52, 3),
			key(3.3, V(-13, 1.3, -8), V(0, 3.5, -2), 50, 0, "Out"),
		},
		-- Eye to eye with it as it studies the players, creeping in.
		{
			key(3.3, V(2, 6.5, -24), V(0, 6, 0), 45, 0),
			key(4.8, V(1.5, 6.2, -20), V(0, 5.8, 0), 42, 0, "InOut"),
		},
		-- Close on the blades in front of its jaws while it sharpens them.
		{
			key(4.8, V(-7, 7, -34), V(0, 4.5, -12.5), 30, 0),
			key(7.3, V(-5, 6, -30), V(0, 4.5, -12.5), 27, -2, "InOut"),
		},
		-- Beside it and low as it coils: its blades planted, its back sinking.
		{
			key(7.3, V(-25, 2.2, -21), V(0, 4.5, -4), 46, 4),
			key(7.95, V(-23, 1.9, -20), V(0, 4, -4), 43, 2, "In"),
		},
		-- Under it as it rears, round to the front as it screeches, then on in one move with no cut: wide through the
		-- slam and the jaws' snap, in to its head late, and back and up for the title.
		{
			key(7.95, V(9, 1.2, -19), V(0, 9, -1), 66, -6),
			key(8.7, V(6, 1.6, -22), V(0, 11.5, -1), 60, -2, "Out"),
			key(9.9, V(-3, 2.2, -24), V(0, 11.5, -1), 57, 4, "Linear"),
			key(10.6, V(0.5, 3, -27), V(0, 4.6, -7), 50, 0, "Linear"),
			key(11.5, V(0.5, 4.5, -21.5), V(0, 4.2, -5), 44, 0, "Out"),
			key(12.6, V(6, 10, -34), V(0, 5, 0), 55, 0, "InOut"),
		},
	}),
}
-- The Crystal T-Rex comes in the T-Rex's Intro, seen from further back and lower where a shot is close on his skull (its
-- place among the shots): his crown would fill it.
do
	local crownShots: { [number]: { Back: number, Drop: number } } = {
		[3] = { Back = 1.45, Drop = 0.5 },
		[5] = { Back = 1.8, Drop = 2 },
		[7] = { Back = 2, Drop = 2.4 },
		[8] = { Back = 1.6, Drop = 0 },
	}
	local shots = table.clone(introShots.TRex)
	for i, far in crownShots do
		local moved = {}
		for j, k in shots[i] do
			-- The title's pull back ends where it does for the T-Rex.
			local isTitle = i == #shots and j == #shots[i]
			local eye = if isTitle then k.Eye else k.Look + (k.Eye - k.Look) * far.Back - Vector3.yAxis * far.Drop
			moved[j] = key(k.Time, eye, k.Look, k.Fov, k.Roll, k.Ease)
		end
		shots[i] = moved
	end
	introShots.CrystalTRex = table.freeze(shots)
end
-- The Crystal Giant up out of the pool (his Rise clip), in one move with no cut: from a player's eye in front of him, on each hand
-- as it comes down on the edge, up with him as he breaks out, in as his eyes and his Heart light, and back from his roar.
do
	-- A point of his own frame (ahead +Z, his left +X) in the keys'.
	local function his(x: number, y: number, z: number): Vector3
		return Vector3.new(-x, y, -z)
	end
	introShots.CrystalGiant = table.freeze({
		{
			key(0, his(16, 5, 44), his(0, 1, 6), 62),
			key(2.3, his(14, 6, 42), his(9, 4, 13), 58, 1),
			key(4.4, his(10, 7, 42), his(0, 6, 12), 60, -1),
			key(6, his(11, 6, 44), his(0, 9, 4), 64),
			key(7, his(12, 7, 46), his(0, 15, 3), 68, 1),
			key(8.3, his(9, 12, 38), his(0, 18, 6), 50),
			key(9.4, his(7, 11, 42), his(0, 18, 5), 58),
			key(11, his(3, 9, 45), his(0, 18, 4), 66, -2),
			key(12, his(14, 16, 56), his(0, 12, 2), 62),
		},
	})
	-- The Molten Giant, in one move: low over the crust as his fan cuts round through it, still as it sinks, thrown back as he comes
	-- out, by his claw and his hammer as each comes down, in on his Heart as it opens, and back from his roar.
	introShots.MoltenGiant = table.freeze({
		{
			key(0, his(-14, 4.5, 42), his(0, 0, 4), 60),
			key(1.7, his(-12, 4.5, 39), his(0, 1, 2), 55),
			key(4.4, his(-6, 5, 38), his(0, 1, 2), 53, 1),
			key(5.05, his(-5, 5, 39), his(0, 1, 3), 52),
			key(5.5, his(-5, 6, 45), his(0, 4, 3), 62),
			key(6.4, his(-6, 7, 57), his(0, 17, 4), 69, 2),
			key(7.4, his(-4, 8, 57), his(4, 14, 7), 67, -1),
			key(8.2, his(0, 9, 57), his(-5, 19, 6), 67),
			key(8.8, his(2, 9, 59), his(-4, 13, 7), 67, -1),
			key(9.7, his(1, 10, 45), his(0, 14, 9), 53),
			key(10.15, his(2, 10, 59), his(0, 18, 4), 67, 2),
			key(11.35, his(5, 10, 61), his(0, 17, 4), 66, -1),
			key(12.6, his(14, 16, 61), his(0, 14, 3), 63),
		},
	})
	-- The Shattered Giant: his core alone, small; cut to both his hands out of the floor, near, and in on him as he comes
	-- together, whole for a moment, close as he strains to stay so, and thrown back as he bursts.
	introShots.ShatteredGiant = table.freeze({
		{
			key(0, his(9, 6, 46), his(0, 1, 3), 56, 0, "Linear"),
			key(1.7, his(7, 6.5, 43), his(0, 4, 2), 52, 0, "Linear"),
			key(2.9, his(5, 7, 41), his(0, 11, 2), 52, 0, "Linear"),
		},
		{
			key(2.9, his(2, 9, 76), his(0, 11, 10), 70, 0, "Linear"),
			key(4.1, his(4, 8.5, 72), his(0, 11, 8), 68, 1, "Linear"),
			key(5.5, his(9, 7.5, 60), his(0, 13, 4), 64, 0, "Linear"),
			key(7, his(10, 7, 53), his(0, 18, 3), 63, -1, "Linear"),
			key(8.1, his(7, 7.5, 50), his(0, 23, 3), 61, 0, "Linear"),
			key(8.9, his(5, 8, 47), his(0, 26, 3), 57, 0, "Linear"),
			key(9.95, his(3, 9, 42), his(0, 26, 4), 50, 0, "Linear"),
			key(10.5, his(2, 9, 60), his(0, 24, 3), 66, 2, "Linear"),
			key(11.6, his(5, 10, 62), his(0, 23, 3), 65, -1, "Linear"),
			key(13, his(14, 16, 62), his(0, 17, 2), 61, 0, "Linear"),
		},
	})
	-- The Core, in one move: down on the pool as it goes out, thrown back by what comes up out of it, up his height as he turns, in
	-- on the fire between the two halves of his skull, and back from his roar.
	introShots.TheCore = table.freeze({
		{
			key(0, his(-11, 7, 48), his(0, 1, 4), 60, 0, "Linear"),
			key(1.2, his(-9, 6.5, 45), his(0, 0, 3), 56, 0, "Linear"),
			key(2.5, his(-7, 7, 43), his(0, 1, 2), 52, 0, "Linear"),
			key(3, his(-7, 6, 54), his(0, 21, 2), 70, 2, "Linear"),
			key(3.8, his(-9, 6, 58), his(0, 16, 5), 70, 0, "Linear"),
			key(4.7, his(-8, 7, 60), his(0, 17, 4), 69, -1, "Linear"),
			key(5.8, his(-4, 9, 62), his(0, 25, 2), 66, 0, "Linear"),
			key(7.05, his(-1, 13, 46), his(0, 24, 4), 50, 0, "Linear"),
			key(7.6, his(0, 13, 43), his(0, 24, 4), 48, 0, "Linear"),
			key(8.1, his(1, 10, 60), his(0, 24, 3), 66, 2, "Linear"),
			key(9.2, his(4, 11, 60), his(0, 23, 2), 65, 0, "Linear"),
			key(10, his(12, 16, 60), his(0, 18, 2), 61, 0, "Linear"),
		},
	})
end
BossesCore.INTRO_SHOTS = table.freeze(introShots)
-- A key's studs at the size the boss is played: the T-Rex's are the delivered body's scale times the rig's (built at
-- 0.7, ScaleTo'd 1.25 in the place); the spider's were authored on its rig.
BossesCore.INTRO_KEY_SCALES = likeTRex({
	TRex = 2.2859 * 0.875,
	Spider = 1,
	CrystalGiant = 1,
	MoltenGiant = 1,
	ShatteredGiant = 1,
	TheCore = 1,
})

-- The T-Rex's fossil heap (Assets/models/Bosses/TRex/pixel/upload_heap.py; tools/maps/dress/FossilDig.luau lays it):
-- a Model of that name in the arena, its PrimaryPart `Bone`. His Rebuild clip starts on the heap's pose, so his Root
-- stands at HEAP_ROOT in its Bone part's frame, turned as it is (measured in Studio on the uploaded clip: the skull,
-- the chest, the tail and a toe within 0.003 studs of the heap's). The heap is HEAP_SIZE across in that frame (its
-- footprint centred over the Bone part, which stands HEAP_ROOT.Y over its floor).
BossesCore.HEAP_NAME = "TRexFossil"
BossesCore.HEAP_ROOT = CFrame.new(3.429, -3.6821787, -1.5075)
BossesCore.HEAP_SIZE = Vector3.new(31.21, 7.99, 52.01)

-- The Rebuild's camera keys, authored in the frame of the stage he rises on (x to his left, y up, z ahead, studs at
-- the size he is played) and kept in the Intro's frame and scale (IntroFrame, INTRO_KEY_SCALES.TRex), so the Intro's
-- own shots from its coil on are his as they are, 1.75 seconds earlier (REBUILD_SHIFT: the clip plays the Intro from
-- 6.65 at 4.9). Clear of the Fossil Dig pit's steps where he lies (each eye at least 2 studs over the floor under it).
BossesCore.REBUILD_SHIFT = 4.9 - 6.65
-- A point on his stage (studs) in the Intro's key frame: turned round, ShotsAhead back, at its key scale.
local function intoIntroKeys(at: Vector3): Vector3
	return Vector3.new(-at.X, at.Y, 2.39 - at.Z) / BossesCore.INTRO_KEY_SCALES.TRex
end
local function stageKey(time: number, eye: Vector3, look: Vector3, fov: number, roll: number?, ease: string?): TShotKey
	return key(time, intoIntroKeys(eye), intoIntroKeys(look), fov, roll, ease)
end
do
	local shots = {
		-- High over his left shoulder, the whole heap: the crystal beats, the heap trembles, the failed lift.
		{
			stageKey(-0.9, V(22, 18, 30), V(-3, 1.5, 4), 50, 0),
			stageKey(1.3, V(19, 15.5, 26), V(-3, 2.5, 4), 47, 0, "Linear"),
		},
		-- Low at his left as the ribcage is hauled up over the camera, the legs clack on, it hangs and drops onto them.
		{
			stageKey(1.3, V(17, 3, 2), V(0, 5.5, 1), 60, 3),
			stageKey(2.66, V(15, 3.5, 6), V(0, 6.5, 2), 57, 0, "Out"),
		},
		-- Ahead of him on the floor: the skull dragged across from the left by the forming neck, the jaw snapping on.
		{
			stageKey(2.66, V(-5, 4, 31), V(-11, 3, 20), 55, -2),
			stageKey(3.46, V(-2.5, 4.5, 29), V(-2, 6, 14), 52, 0, "InOut"),
		},
		-- Up at the head as it is hauled onto the neck and cracks on, and the shake.
		{
			stageKey(3.46, V(3, 6, 34), V(0, 10, 14), 50, 0),
			stageKey(4.95, V(2, 6.5, 31), V(0, 11.5, 14), 44, 0, "Out"),
		},
	}
	local shift = BossesCore.REBUILD_SHIFT
	for i = 5, #BossesCore.INTRO_SHOTS.TRex do
		local moved = {}
		for _, k in BossesCore.INTRO_SHOTS.TRex[i] do
			moved[#moved + 1] = key(k.Time + shift, k.Eye, k.Look, k.Fov, k.Roll, k.Ease)
		end
		shots[#shots + 1] = moved
	end
	BossesCore.REBUILD_SHOTS = table.freeze(shots)
end

-- Turns on the spot (TurnL45 / 90 / 180, R the mirrors; Assets/models/Bosses/TRex/anim/trex_clips.py, `turns`
-- prints these): each clip's length, its steps (the foot, when it lifts and when it lands, for the left-hand clip: the
-- right-hand one swaps the feet) and its yaw curve, the share of the turn made every TURN_SAMPLE seconds. The game
-- yaws Root along the curve; its planted feet are fixed in the world at the clip's own angle, so a turn warped off it
-- slides them by the difference. A turn under TURN_CLIP_MIN is left to the walk.
BossesCore.TURN_SAMPLE = 0.05
BossesCore.TURN_CLIP_MIN = math.rad(30)
export type TTurnClip = { Length: number, Steps: { { Side: string, Lift: number, At: number } }, Yaw: { number } }
BossesCore.TURNS = table.freeze({
	TRex = table.freeze({
		[45] = table.freeze({
			Length = 1.3,
			Steps = { { Side = "L", Lift = 0.140, At = 0.500 }, { Side = "R", Lift = 0.540, At = 0.900 } },
			Yaw = {
				0.0000,
				0.0000,
				0.0016,
				0.0129,
				0.0399,
				0.0870,
				0.1546,
				0.2388,
				0.3317,
				0.4241,
				0.5077,
				0.5847,
				0.6675,
				0.7543,
				0.8365,
				0.9056,
				0.9559,
				0.9859,
				0.9984,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
		[90] = table.freeze({
			Length = 1.6,
			Steps = { { Side = "L", Lift = 0.150, At = 0.610 }, { Side = "R", Lift = 0.650, At = 1.110 } },
			Yaw = {
				0.0000,
				0.0000,
				0.0004,
				0.0060,
				0.0205,
				0.0470,
				0.0868,
				0.1400,
				0.2045,
				0.2767,
				0.3521,
				0.4258,
				0.4938,
				0.5562,
				0.6213,
				0.6913,
				0.7619,
				0.8287,
				0.8872,
				0.9341,
				0.9678,
				0.9886,
				0.9981,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
		[180] = table.freeze({
			Length = 2.35,
			Steps = {
				{ Side = "L", Lift = 0.140, At = 0.550 },
				{ Side = "R", Lift = 0.590, At = 1.000 },
				{ Side = "L", Lift = 1.040, At = 1.450 },
				{ Side = "R", Lift = 1.490, At = 1.900 },
			},
			Yaw = {
				0.0000,
				0.0000,
				0.0003,
				0.0024,
				0.0074,
				0.0163,
				0.0297,
				0.0475,
				0.0692,
				0.0934,
				0.1188,
				0.1437,
				0.1693,
				0.2001,
				0.2373,
				0.2800,
				0.3265,
				0.3744,
				0.4213,
				0.4649,
				0.5035,
				0.5395,
				0.5789,
				0.6226,
				0.6689,
				0.7154,
				0.7596,
				0.7995,
				0.8335,
				0.8611,
				0.8843,
				0.9072,
				0.9298,
				0.9507,
				0.9685,
				0.9823,
				0.9919,
				0.9974,
				0.9997,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
	}) :: { [number]: TTurnClip },
	-- The Crystal T-Rex's in his armor (Assets/models/Bosses/TRex/story/moves/turns.py, its yaw.json): the club hauled
	-- round after him.
	CrystalTRex = table.freeze({
		[45] = table.freeze({
			Length = 1.7,
			Steps = {
				{ Side = "L", Lift = 0.220, At = 0.600 },
				{ Side = "R", Lift = 0.660, At = 1.040 },
			},
			Yaw = {
				0.0000,
				0.0000,
				0.0000,
				0.0009,
				0.0054,
				0.0181,
				0.0438,
				0.0853,
				0.1422,
				0.2112,
				0.2861,
				0.3597,
				0.4282,
				0.4938,
				0.5629,
				0.6394,
				0.7205,
				0.7992,
				0.8683,
				0.9227,
				0.9606,
				0.9835,
				0.9949,
				0.9991,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
		[90] = table.freeze({
			Length = 2.1,
			Steps = {
				{ Side = "L", Lift = 0.240, At = 0.700 },
				{ Side = "R", Lift = 0.760, At = 1.240 },
			},
			Yaw = {
				0.0000,
				0.0000,
				0.0000,
				0.0002,
				0.0020,
				0.0080,
				0.0215,
				0.0451,
				0.0803,
				0.1266,
				0.1823,
				0.2440,
				0.3075,
				0.3684,
				0.4250,
				0.4794,
				0.5365,
				0.5994,
				0.6674,
				0.7366,
				0.8027,
				0.8616,
				0.9105,
				0.9476,
				0.9731,
				0.9887,
				0.9964,
				0.9994,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
		[180] = table.freeze({
			Length = 3.2,
			Steps = {
				{ Side = "L", Lift = 0.240, At = 0.700 },
				{ Side = "R", Lift = 0.760, At = 1.240 },
				{ Side = "L", Lift = 1.300, At = 1.760 },
				{ Side = "R", Lift = 1.820, At = 2.300 },
			},
			Yaw = {
				0.0000,
				0.0000,
				0.0000,
				0.0001,
				0.0005,
				0.0020,
				0.0054,
				0.0115,
				0.0207,
				0.0331,
				0.0485,
				0.0661,
				0.0849,
				0.1038,
				0.1223,
				0.1415,
				0.1633,
				0.1895,
				0.2206,
				0.2560,
				0.2944,
				0.3341,
				0.3733,
				0.4103,
				0.4438,
				0.4740,
				0.5030,
				0.5340,
				0.5689,
				0.6073,
				0.6478,
				0.6884,
				0.7271,
				0.7622,
				0.7925,
				0.8179,
				0.8397,
				0.8602,
				0.8812,
				0.9027,
				0.9239,
				0.9434,
				0.9605,
				0.9744,
				0.9849,
				0.9921,
				0.9965,
				0.9989,
				0.9998,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
				1.0000,
			},
		}),
	}) :: { [number]: TTurnClip },
}) :: { [string]: { [number]: TTurnClip } }

-- What a turn clip is called before its side and angle, for the sets that do not say "Turn".
local TURN_NAMES: { [string]: string } = { CrystalTRex = "HeavyTurn" }

-- The set (TURNS) a boss turns on the spot with: its own, but the light T-Rex's with its armor all off (`state`, the
-- one EnemiesService.SetState says).
function BossesCore.TurnSet(data: TData.TEnemy, state: number): string
	local set = data.AnimationSet
	if set == "CrystalTRex" and state >= BossesCore.HEART_OPEN then return "TRex" end
	return set
end

-- The Crystal T-Rex's ClubSwing turns him one whole turn to his left, which the game gives Root as it does a turn's:
-- shares of the turn every TURN_SAMPLE seconds of the clip (moves/yaw.json).
local SWING_YAW = table.freeze({
	0.0000,
	-0.0044,
	-0.0119,
	-0.0159,
	-0.0186,
	-0.0192,
	-0.0107,
	0.0070,
	0.0301,
	0.0549,
	0.0778,
	0.0996,
	0.1232,
	0.1477,
	0.1721,
	0.1954,
	0.2167,
	0.2369,
	0.2572,
	0.2766,
	0.2945,
	0.3100,
	0.3222,
	0.3329,
	0.3425,
	0.3488,
	0.3496,
	0.3466,
	0.3430,
	0.3422,
	0.3555,
	0.3767,
	0.4069,
	0.4449,
	0.4833,
	0.5233,
	0.5583,
	0.5811,
	0.5994,
	0.6167,
	0.6339,
	0.6502,
	0.6664,
	0.6833,
	0.7015,
	0.7205,
	0.7401,
	0.7598,
	0.7793,
	0.7984,
	0.8167,
	0.8347,
	0.8530,
	0.8710,
	0.8885,
	0.9050,
	0.9201,
	0.9333,
	0.9455,
	0.9574,
	0.9685,
	0.9783,
	0.9861,
	0.9917,
	0.9957,
	0.9993,
	1.0018,
	1.0028,
	1.0027,
	1.0024,
	1.0021,
	1.0016,
	1.0012,
	1.0007,
	1.0003,
	1.0001,
	1.0000,
})

-- How far round (radians, + to his left) a ClubSwing has turned him `seconds` into its clip.
function BossesCore.SwingYaw(seconds: number): number
	local at = math.clamp(seconds / BossesCore.TURN_SAMPLE, 0, #SWING_YAW - 1)
	local i = math.min(math.floor(at), #SWING_YAW - 2)
	return (SWING_YAW[i + 1] + (SWING_YAW[i + 2] - SWING_YAW[i + 1]) * (at - i)) * 2 * math.pi
end

-- Where his CrystalBreath's stream meets the floor, degrees off the way he faces (+ to his left) every TURN_SAMPLE
-- seconds of the clip from BREATH_FROM on (moves/stones.py's path): it hurts from then until BREATH_TO, and only there.
BossesCore.BREATH_FROM = 1.7
BossesCore.BREATH_TO = 3.25
local BREATH_ANGLES = table.freeze({
	-45,
	-45,
	-44.5,
	-43.5,
	-42,
	-40,
	-34.2,
	-28.3,
	-24.9,
	-21.2,
	-18,
	-15.1,
	-11.4,
	-8.2,
	-5,
	-1.2,
	1.9,
	5.2,
	9.2,
	12.1,
	15.4,
	19.3,
	22,
	25.3,
	28.3,
	30.9,
	33.6,
	36.5,
	38.3,
	40.3,
	42.2,
	45,
})

function BossesCore.BreathAngle(seconds: number): number
	local at = math.clamp((seconds - BossesCore.BREATH_FROM) / BossesCore.TURN_SAMPLE, 0, #BREATH_ANGLES - 1)
	local i = math.min(math.floor(at), #BREATH_ANGLES - 2)
	return math.rad(BREATH_ANGLES[i + 1] + (BREATH_ANGLES[i + 2] - BREATH_ANGLES[i + 1]) * (at - i))
end

-- The Crystal T-Rex's bare heart beats every HeartBeat seconds, quicker as his health goes from the last armor line to
-- nothing, and every BEATS_PER_RING-th beat throws a ring (EBossMoves.Beat).
BossesCore.BEATS_PER_RING = 6
local HEART_SLOW, HEART_FAST = 0.8, 0.45

function BossesCore.HeartBeat(kit: TData.TEnemyBoss, share: number): number
	local armor = kit.Armor
	local opensAt = if armor then armor.Lines[#armor.Lines] else 1
	return HEART_FAST + (HEART_SLOW - HEART_FAST) * math.clamp(share / opensAt, 0, 1)
end

-- A claimed body awake (BossService's executions; Assets/animations/Executions/crawl.py, which its `Crawl` clip is cut
-- from): on its front FALL seconds after the blow, crawling from FROM, a pull of each arm every LOOP. It starts at
-- SPEED studs a second and tires to a third of that every TIRE seconds, surging by SURGE with each pull. Its middle
-- comes down REACH ahead of where its feet stood. Thrown clear first (the boss's own blow, at arm's length), it is in
-- the air for its distance at THROW_SPEED, within THROW_SECONDS, on an arc THROW_ARC high a stud, skids SKID studs
-- over SKID_SECONDS and lies DAZE before it moves.
BossesCore.CRAWL = table.freeze({
	FALL = 0.5,
	FROM = 0.62,
	LOOP = 1.1,
	SPEED = 3.4,
	TIRE = 7,
	SURGE = 0.55,
	PULL = 0.55,
	REACH = 3,
	THROW_SPEED = 30,
	THROW_SECONDS = table.freeze({ 0.55, 0.95 }),
	THROW_ARC = 0.22,
	SKID = 3,
	SKID_SECONDS = 0.45,
	DAZE = 0.3,
})
-- How far a crawl has gone by each CRAWL_STEP of a second, built on first use (CrawlDistance).
local CRAWL_STEP = 0.05
local CRAWL_SECONDS = 30
local crawled: { number }? = nil

-- A boss's execution as the player it finishes sees it (TEnemyExecution; BossController's Execution), in the boss's
-- own frame as it stands for the scene: +X its left, +Z ahead, studs. Each ending is the whole scene, and both open
-- on the same keys (to the trigger), since the ending is not known until just before it. These are followed through
-- Client/Utils/cameraPath, not eased key to key: a key is somewhere the camera passes, so they carry no ease. An
-- escape's last key is where the player's own camera takes the view back (CameraController.ReturnPose at the default
-- zoom), so it hands back without a cut.

-- The Spider Queen's (the body lying 13.4 ahead, her trigger at 2.75): from before the body, as the haul leaves it, round to
-- her right, low, and up with it, so it and her jaws stand side by side with the web she charges between them. All one
-- slow turn of three seconds, no quicker than any after it: half of it in the first second read as a jump.
local function profile(): { TShotKey }
	return {
		key(0, V(-2.8, 2.1, 27.1), V(0, 3.6, 8), 58),
		key(0.4, V(-3.1, 2.1, 25.1), V(0, 3.4, 8), 57.4),
		key(0.85, V(-4.8, 2.2, 24), V(0, 3.2, 8.5), 56),
		key(1.3, V(-7.2, 2.5, 22.8), V(0, 3.4, 9), 54.5),
		key(1.8, V(-10, 3.7, 21.1), V(0, 4.9, 9.4), 53),
		key(2.3, V(-12.2, 5.2, 19.1), V(0, 6.8, 9.6), 51.5),
		key(2.75, V(-13.3, 6.2, 17.6), V(0, 7.8, 9.8), 50),
	}
end

-- `keys` after `first`, as one shot.
local function extended(first: { TShotKey }, keys: { TShotKey }): { TShotKey }
	return table.move(keys, 1, #keys, #first + 1, first)
end

-- The T-Rex's, at the size it is played (the body lies at (-4.25, 0.5, 16.25), to its right; its trigger at 3.8):
-- up with the body each time it is thrown, beside it as the jaws snatch it out of the air, in front as it is shaken,
-- then over it as it is tossed, looking down into the open jaws. The key before the stamp keeps the rise from dipping
-- the path under the floor.
local function ride(): { TShotKey }
	return {
		key(0, V(-7.5, 2.4, 28.5), V(-2, 6, 16), 60),
		key(0.6, V(-9.5, 2.8, 29.5), V(-2, 6.5, 17), 60),
		key(0.9, V(-11, 3.6, 30), V(-2, 7.5, 17), 60),
		key(1.2, V(-12.5, 11, 30), V(-2, 14, 18), 62),
		key(1.5, V(-12.5, 17, 31.5), V(-1.2, 17.5, 19), 60),
		key(2, V(-8, 7, 38), V(0, 6.5, 21), 56),
		key(3.06, V(-7.5, 6.5, 38.5), V(-1, 6.5, 21), 56),
		key(3.45, V(-8.5, 13, 35), V(0, 12, 20), 60),
		key(3.8, V(-7, 33, 32.5), V(0, 19, 17), 64),
	}
end

BossesCore.EXECUTION_SHOTS = likeTRex({
	TRex = table.freeze({
		-- Over the jaws as they shut on the body, the bites and the swallow from above, then down in front of him for
		-- the bricks hacked out, and back. It outlasts his clip (7.75 s).
		Kill = table.freeze({
			extended(ride(), {
				key(4.1, V(-7, 33.5, 32), V(0, 18, 17), 62),
				key(4.42, V(-7.5, 32, 33), V(0, 16.5, 18), 58),
				key(5.03, V(-8.5, 29.5, 35), V(0, 15.5, 18), 54),
				key(5.5, V(-9, 29, 36), V(0, 17.5, 15.5), 56),
				key(6.6, V(-9, 8, 40), V(0, 7.5, 22), 56),
				key(7.4, V(-9.5, 6.5, 42), V(0, 5, 24), 58),
				key(8.6, V(-11, 8, 46), V(0, 8, 20), 60),
			}),
		}),
		-- Over the player's shoulder as they land in the jaws and throw the charge down his throat, blown back with
		-- them, and round behind them as they stand.
		Escape = table.freeze({
			extended(ride(), {
				key(4.42, V(-4.5, 24, 34), V(0, 15, 19), 60),
				key(5.12, V(-7, 15.5, 34), V(0.2, 13.5, 16), 58),
				key(5.9, V(-6.8, 15.3, 33.5), V(0.2, 13.2, 16), 58),
				key(6.3, V(-7, 15.5, 34.2), V(0.2, 13, 16), 60),
				key(6.8, V(-5, 9.5, 43), V(0, 5, 27), 64),
				key(7.45, V(0, 6.5, 42.62), V(0, 4.5, 30.62), 70),
			}),
		}),
	}),
	Spider = table.freeze({
		-- In profile as the silk is wound and drunk through; backing off as the cocoon comes round at the lens, looking up as
		-- it goes over her back, and low before her as it comes down across her front with all of her behind it. One way
		-- round, no cut. It outlasts her clip (9 s).
		Kill = table.freeze({
			extended(profile(), {
				key(3.25, V(-13.4, 6.4, 17.1), V(0, 7.9, 10), 48),
				key(3.8, V(-13.2, 5.7, 17.7), V(0, 7, 10.2), 48),
				key(4.4, V(-13.1, 4.8, 18.7), V(0, 6.6, 10.2), 50),
				key(4.95, V(-14.6, 4, 20.6), V(0.4, 6.8, 10.4), 54),
				key(5.3, V(-16.8, 4.6, 23), V(0.8, 7.6, 11), 57),
				key(5.7, V(-17.8, 5.4, 26), V(0, 10.6, 11), 60),
				key(6.05, V(-16.6, 5.2, 28.4), V(0, 12.6, 9.6), 61),
				key(6.4, V(-14.6, 3.6, 30), V(0, 8.4, 12.6), 60),
				key(6.62, V(-13.6, 3, 30.6), V(0, 5, 13.8), 57),
				key(7.2, V(-12.6, 3.9, 31), V(0, 4.4, 13), 53),
				key(8.2, V(-12, 5, 31.6), V(0, 4.6, 11.4), 52),
				key(9.6, V(-12.8, 6, 33), V(0, 4.6, 10.8), 53),
			}),
		}),
		-- In profile for the shots into her mouth, back as she rears, and round behind the player as they land.
		Escape = table.freeze({
			extended(profile(), {
				key(3.25, V(-13.2, 6.4, 17.6), V(0, 7.9, 10), 49),
				key(3.7, V(-12.1, 6.5, 18.7), V(0, 7.9, 9.8), 50),
				key(4.1, V(-10.6, 6.6, 20.4), V(0, 7.8, 9.8), 52),
				key(4.5, V(-8.5, 6.6, 22.6), V(0, 7.4, 10.2), 56),
				key(4.9, V(-5.4, 6.5, 24.8), V(0, 6.4, 11.4), 61),
				key(5.3, V(-2.2, 6.4, 26.3), V(0, 5.1, 13.3), 66),
				key(5.75, V(0, 6.28, 27), V(0, 4.28, 15), 70),
			}),
		}),
	}),
})

-- An execution's beats of slow motion for the whole match (TimeService.SlowMotion), on the scene's clock: asked at
-- At, the match eased to Scale over In, held Hold and let go over Out (real seconds). Open's are asked as the scene
-- starts, the ending's once it is settled (the kit's Trigger less its Lock), so a beat in both endings after that is
-- written in both. The same beats in every player's view, first person or third.
BossesCore.EXECUTION_SLOW = likeTRex({
	TRex = table.freeze({
		-- the stamp that throws the body up
		Open = table.freeze({ slowBeat(0.88, 0.35, 0.05, 0.2, 0.3) }),
		-- the body hanging over the open jaws; the jaws shutting on it
		Kill = table.freeze({ slowBeat(3.72, 0.3, 0.1, 0.45, 0.35), slowBeat(4.4, 0.25, 0.05, 0.3, 0.4) }),
		-- falling into the jaws; the blast
		Escape = table.freeze({ slowBeat(3.72, 0.3, 0.1, 0.45, 0.35), slowBeat(6.27, 0.2, 0.05, 0.6, 0.6) }),
	}),
	Spider = table.freeze({
		Open = table.freeze({}),
		-- the cocoon tipping over her back and falling, let go to full speed as it nears the floor; bursting on it
		Kill = table.freeze({ slowBeat(6.14, 0.42, 0.1, 0.34, 0.16), slowBeat(6.5, 0.2, 0.04, 0.55, 0.5) }),
		-- the third shot breaking her fang as she lets go and rears
		Escape = table.freeze({ slowBeat(4.47, 0.25, 0.06, 0.5, 0.5) }),
	}),
})

function BossesCore.IsViewWall(part: BasePart): boolean
	local size = part.Size
	local x, y, z = size.X, size.Y, size.Z
	-- Its middle extent: the shorter side of its biggest face.
	return x + y + z - math.min(x, y, z) - math.max(x, y, z) > BossesCore.VIEW_WALL
end

-- How much of the arena stands in `shots` for a camera whose keys are in `frame` at `scale`: 0 for nothing, 1 for a
-- wall in every key. Each key is one line, from what it looks at back to its eye. For the server's picks (a stage, a
-- side to stand on); the client clears what is left.
function BossesCore.ShotsBlocked(shots: { { TShotKey } }, frame: CFrame, scale: number): number
	local arena, params = sightArena, sightParams
	if not arena or not arena.Parent or not params then
		arena = Workspace:FindFirstChild("Arena")
		if not arena then return 0 end
		params = RaycastParams.new()
		params.FilterType = Enum.RaycastFilterType.Include
		params.FilterDescendantsInstances = { arena }
		sightArena, sightParams = arena, params
	end

	local blocked, count = 0, 0
	for _, shot in shots do
		for _, shotKey in shot do
			local look = frame:PointToWorldSpace(shotKey.Look * scale)
			local hit = Workspace:Raycast(look, frame:PointToWorldSpace(shotKey.Eye * scale) - look, params)
			count += 1
			if not hit then continue end
			local part = hit.Instance
			-- An invisible wall (a blocker round the play area) hides nothing.
			if BossesCore.IsViewWall(part) then
				blocked += if part.Transparency >= 1 then 0 else 1
			else
				blocked += VIEW_PROP_COST
			end
		end
	end

	return if count > 0 then blocked / count else 0
end

-- When the view of a kill by a boss of animation set `set` ends for the player it finishes, on the scene's clock: its
-- last shot's last key, which is past the clip's end (it is still pulling back), or the clip's end for a boss with
-- no shots. The server keeps that player from counting as down for good until then.
function BossesCore.KillViewEnd(set: string, kit: TData.TEnemyExecution): number
	local shots = BossesCore.EXECUTION_SHOTS[set]
	if not shots then return kit.KillLength end
	local last = shots.Kill[#shots.Kill]
	return math.max(kit.KillLength, last[#last].Time)
end

-- A claimed body's pace `seconds` into its crawl's clock, studs a second (crawl.py's `pace`).
function BossesCore.CrawlPace(seconds: number): number
	local crawl = BossesCore.CRAWL
	local since = seconds - crawl.FROM
	if since <= 0 then return 0 end
	local tired = crawl.SPEED * (1 / 3) ^ (since / crawl.TIRE)
	local surge = 1 + crawl.SURGE * math.cos(4 * math.pi * (since / crawl.LOOP - 0.5 * crawl.PULL))
	return tired * math.min(since / 0.3, 1) * surge
end

-- How far a claimed body has crawled `seconds` into its crawl's clock, with all the room it wants. Both sides read
-- the body's place off this, so neither adds up frames.
function BossesCore.CrawlDistance(seconds: number): number
	local distances = crawled
	if not distances then
		local count = math.round(CRAWL_SECONDS / CRAWL_STEP)
		local made = table.create(count + 1, 0)
		local gone = 0
		for index = 1, count do
			-- Four steps a sample: a pull's surge is over in a quarter of a second.
			for part = 1, 4 do
				gone += BossesCore.CrawlPace((index - 1 + (part - 0.5) / 4) * CRAWL_STEP) * CRAWL_STEP / 4
			end
			made[index + 1] = gone
		end
		crawled = made
		distances = made
	end

	local at = math.clamp(seconds, 0, CRAWL_SECONDS) / CRAWL_STEP
	local index = math.min(math.floor(at), #distances - 2)
	local from = distances[index + 1]
	return from + (distances[index + 2] - from) * (at - index)
end

-- How long a body thrown clear `distance` studs is in the air.
function BossesCore.ThrowSeconds(distance: number): number
	local crawl = BossesCore.CRAWL
	return math.clamp(distance / crawl.THROW_SPEED, crawl.THROW_SECONDS[1], crawl.THROW_SECONDS[2])
end

-- "Front", "Behind" or "Beside": where `target` stands round a body at `at` facing `yaw` (TEnemyBoss's arcs).
function BossesCore.Facing(kit: TData.TEnemyBoss, at: vector, yaw: number, target: vector): TData.TEnemyAttackFacing
	local dx, dz = target.x - at.x, target.z - at.z
	local distance = math.sqrt(dx * dx + dz * dz)
	if distance <= kit.UnderRadius then return "Beside" end
	local off = math.deg(math.acos(math.clamp((dx * math.sin(yaw) + dz * math.cos(yaw)) / distance, -1, 1)))
	if off <= kit.FrontArc then return "Front" end
	if off >= 180 - kit.RearArc then return "Behind" end
	return "Beside"
end

-- How many times as long as authored its moves take at health share `share`: TempoStart at full health, TempoEnd at
-- none. Its clips play at 1 / this, so their blows still land on the warnings.
function BossesCore.Tempo(kit: TData.TEnemyBoss, share: number): number
	local u = math.clamp(share, 0, 1)
	return kit.TempoEnd + (kit.TempoStart - kit.TempoEnd) * u
end

-- Tempo for its wind-ups and clips: never under WindupTempoMin.
function BossesCore.WindupTempo(kit: TData.TEnemyBoss, share: number): number
	return math.max(BossesCore.Tempo(kit, share), kit.WindupTempoMin)
end

-- Where a pounce from `from` to `to` is `u` of the way through its flight (0 to 1): the straight line, arced.
function BossesCore.LeapPoint(from: vector, to: vector, u: number): vector
	local flat = from + (to - from) * u
	local distance = vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
	local arc = BossesCore.POUNCE_ARC_MIN + distance * BossesCore.POUNCE_ARC_SHARE
	return vector.create(flat.x, flat.y + arc * 4 * u * (1 - u), flat.z)
end

-- How far (radians) the body's facing must turn to bring `spot`, in its frame, onto the line to its target.
local function turnOnto(spot: Vector3): number
	return -math.atan2(spot.X, spot.Z)
end

-- A strike's spot (the body's frame) for a target `distance` from Root: itself, or with TEnemyAttack.Reach moved
-- along its own bearing by how far the target stands from the distance it was authored round.
-- How long a Brood's web thrown at a target `distance` studs off over the floor is in the air, which is how long its
-- warning shows.
function BossesCore.WebDelay(web: TData.TEnemyWeb, distance: number): number
	local speed = web.Speed
	if not speed then return web.Delay end
	return math.clamp(distance / speed, web.MinDelay or web.Delay, web.Delay)
end

-- How long a snare's net (TEnemySnare) is in the air onto a body `distance` studs off over the floor: its Brood's
-- web's time, thrown from another place.
function BossesCore.NetFlight(data: TData.TEnemy, distance: number): number
	for _, attack in data.Attacks do
		local web = attack.Web
		if web then return BossesCore.WebDelay(web, distance) end
	end

	return math.clamp(distance / 36, 0.5, 1.1)
end

function BossesCore.ReachedSpot(attack: TData.TEnemyAttack, spot: Vector3, distance: number): Vector3
	local reach = attack.Reach
	if not reach then return spot end
	local flat = Vector3.new(spot.X, 0, spot.Z)
	if flat.Magnitude < 1e-3 then return spot end
	return spot + flat.Unit * (math.clamp(distance, reach.Min, reach.Max) - reach.At)
end

-- The turn off facing a target `distance` away that lays the middle of `strike` on them: a blade's line where it
-- passes that far out (the crossing that turns least), else its end nearest that; a circle's centre. A blade laid
-- only by its edge is stepped off in a frame.
function BossesCore.StrikeTurn(strike: TData.TEnemyStrike, distance: number): number
	local from, to = strike.From, strike.To
	if not to then return turnOnto(from) end

	-- |from + along * t| = distance, t from 0 at From to 1 at To.
	local along = to - from
	local a = along.X * along.X + along.Z * along.Z
	local b = 2 * (from.X * along.X + from.Z * along.Z)
	local c = from.X * from.X + from.Z * from.Z - distance * distance
	local disc = b * b - 4 * a * c
	local nearEnd = if math.abs(to.Magnitude - distance) < math.abs(from.Magnitude - distance) then to else from
	if disc < 0 or a < 1e-6 then return turnOnto(nearEnd) end

	local root = math.sqrt(disc)
	local first, second = (-b - root) / (2 * a), (-b + root) / (2 * a)
	local firstTurn = if first >= 0 and first <= 1 then turnOnto(from + along * first) else math.huge
	local secondTurn = if second >= 0 and second <= 1 then turnOnto(from + along * second) else math.huge
	if firstTurn == math.huge and secondTurn == math.huge then return turnOnto(nearEnd) end
	return if math.abs(firstTurn) <= math.abs(secondTurn) then firstTurn else secondTurn
end

-- The Red Queen's swing (Server/Utils/redQueen): her Root is this high over the floor at either end of a lane, where one
-- pass ends and the next begins in the same instant, and this high at its lowest point, half way, where her blades are in
-- the floor.
BossesCore.SWING_HIGH = 20
BossesCore.SWING_LOW = 3
-- How far her nose is down as she leaves one end and up as she reaches the other: square to her thread on a lane 80 studs
-- long, and the same on every other, since a shorter one's own angle put her blades and her fangs under the floor.
BossesCore.SWING_PITCH = math.rad(46.05)
-- What pulls her down, by the quarter: gravity, then a little over it. Never a longer hang.
BossesCore.SWING_PULL = table.freeze({ 196.2, 1.08 * 196.2, 1.18 * 196.2 })
-- Two lanes' floors may be of two heights: she is over the new one's by this share of its length, before her blades are in
-- it.
local SWING_LEVEL_BY = 0.2

-- Half a swing's lane, the length of the thread she hangs by for a pendulum that long to rise from low to high, and how
-- far to either side of straight down it swings (radians).
local function swingThread(from: vector, to: vector): (number, number, number)
	local half = math.max(vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z)) / 2, 1)
	local rise = BossesCore.SWING_HIGH - BossesCore.SWING_LOW
	local thread = (half * half + rise * rise) / (2 * rise)
	-- Past a quarter turn the thread would be held under her: a lane shorter than twice the rise is not swung.
	return half, thread, math.asin(math.min(half / thread, 1))
end

-- Where her thread is held, over the middle of the lane between the floor points `from` and `to` under its high ends:
-- the same distance from every point of SwingPoint.
function BossesCore.SwingAnchor(from: vector, to: vector): vector
	local _, thread = swingThread(from, to)
	return vector.create((from.x + to.x) / 2, to.y + BossesCore.SWING_LOW + thread, (from.z + to.z) / 2)
end

-- The seconds a pass down that lane takes in her `quarter`th show (1 to 3): a real pendulum's, from rest to rest. Exact
-- at any angle (the small swing's over the arithmetic-geometric mean of 1 and the half angle's cosine).
function BossesCore.SwingSeconds(from: vector, to: vector, quarter: number): number
	local _, thread, widest = swingThread(from, to)
	local a, b = 1, math.cos(widest / 2)
	for _ = 1, 3 do
		a, b = (a + b) / 2, math.sqrt(a * b)
	end
	return math.pi * math.sqrt(thread / BossesCore.SWING_PULL[quarter]) / a
end

-- Her Root `share` of the way through a pass's time (0 to 1), and how far her nose is up (radians, down when under 0): a
-- pendulum let go at one end, at rest there and at the other for an instant, fastest half way. In her frame (+Z ahead down
-- the lane, yaw math.atan2(way.x, way.z)) that is CFrame.Angles(-pitch, 0, 0); over a high end she is held as SwingTurn has
-- it.
function BossesCore.SwingPoint(from: vector, to: vector, share: number): (vector, number)
	local half, thread, widest = swingThread(from, to)
	local swung = -math.cos(math.pi * math.clamp(share, 0, 1))
	local angle = widest * swung
	local along = 0.5 + 0.5 * math.sin(angle) * thread / half
	local level = math.clamp(along / SWING_LEVEL_BY, 0, 1)
	local floorY = from.y + (to.y - from.y) * level * level * (3 - 2 * level)
	local y = floorY + BossesCore.SWING_LOW + thread * (1 - math.cos(angle))
	local at = vector.create(from.x + (to.x - from.x) * along, y, from.z + (to.z - from.z) * along)
	return at, BossesCore.SWING_PITCH * swung
end

-- How far ahead of Root the tips of her two front blades are at each share of a pass's time while they are in the floor
-- (measured off her SwingPass clip on the rig), and in between.
local SWING_TIPS = table.freeze({
	table.freeze({ 0.24, 7.5 }),
	table.freeze({ 0.3, 12.3 }),
	table.freeze({ 0.36, 15.8 }),
	table.freeze({ 0.42, 16.6 }),
	table.freeze({ 0.5, 13.4 }),
	table.freeze({ 0.6, 8.3 }),
	table.freeze({ 0.65, 5.9 }),
})
function BossesCore.SwingTips(share: number): number
	local from = SWING_TIPS[1]
	if share <= from[1] then return from[2] end
	for _, to in SWING_TIPS do
		if share <= to[1] then return from[2] + (to[2] - from[2]) * (share - from[1]) / (to[1] - from[1]) end
		from = to
	end

	return from[2]
end

-- She turns onto her next lane over the top of the last: from this share of a pass's time before its high end to the same
-- share of the next one's after it.
BossesCore.SWING_TOP = 0.225

-- Which way her back faces, pitched so on a lane down `yaw`.
local function upOf(yaw: number, pitch: number): vector
	local lean = -math.sin(pitch)
	return vector.create(lean * math.sin(yaw), math.cos(pitch), lean * math.cos(yaw))
end

-- Her whole frame `seconds` from the high end over `high` (under 0: still on the lane from `lastFrom`; over it: on the next
-- one, to `nextTo`), in her `quarter`th show: where her Root is, which way is ahead, which way is up, her yaw, how far
-- through the turn its clip is (0 to 1), and how far round it goes in all (radians, + to her left). A twist round her
-- thread, whichever way is shorter: straight back the thread is one line and it is nothing else. Outside the turn it is
-- SwingPoint's own frame, and the clip's speed there is the passes'.
function BossesCore.SwingTurn(
	lastFrom: vector,
	high: vector,
	nextTo: vector,
	quarter: number,
	seconds: number
): (vector, vector, vector, number, number, number)
	local lastSeconds = BossesCore.SwingSeconds(lastFrom, high, quarter)
	local nextSeconds = BossesCore.SwingSeconds(high, nextTo, quarter)
	local before, after = BossesCore.SWING_TOP * lastSeconds, BossesCore.SWING_TOP * nextSeconds
	local u = math.clamp((seconds + before) / (before + after), 0, 1)
	local uu, uuu = u * u, u * u * u
	local clock = (uuu - 2 * uu + u) * (before + after) * 0.5 / before
		+ (3 * uu - 2 * uuu)
		+ (uuu - uu) * (before + after) * 0.5 / after
	local turned = clock * clock * clock * (clock * (clock * 6 - 15) + 10)

	local fromYaw = math.atan2(high.x - lastFrom.x, high.z - lastFrom.z)
	local toYaw = math.atan2(nextTo.x - high.x, nextTo.z - high.z)
	local round = math.atan2(math.sin(toYaw - fromYaw), math.cos(toYaw - fromYaw))
	local yaw = fromYaw + round * turned
	-- The lane she is not on yet, or no more, holds her as it does at that end of it.
	local lastAt, lastPitch = BossesCore.SwingPoint(lastFrom, high, 1 + seconds / lastSeconds)
	local nextAt, nextPitch = BossesCore.SwingPoint(high, nextTo, seconds / nextSeconds)
	local lastUp, nextUp = upOf(fromYaw, lastPitch), upOf(toYaw, nextPitch)
	local up = vector.normalize(lastUp + (nextUp - lastUp) * turned)
	local way = vector.create(math.sin(yaw), 0, math.cos(yaw))
	local ahead = vector.normalize(way - up * vector.dot(way, up))
	return if seconds < 0 then lastAt else nextAt, ahead, up, yaw, clock, round
end

-- Her way up her thread, `u` of the way (0 to 1) through it once her feet have left the floor: snatched off `from`,
-- slowing into the high end over `to`.
function BossesCore.ThreadPoint(from: vector, to: vector, u: number): vector
	local flat = u * u * (3 - 2 * u)
	return from + (to - from) * flat + vector.create(0, BossesCore.SWING_HIGH * (1 - (1 - u) * (1 - u)), 0)
end

-- Her thread gives on the way up, FALL_GIVES of a pass's time through it: she flies on, is on the floor FALL_CRASH
-- seconds later on any lane, skids, and is at rest at FALL_REST, dragged round FALL_TURN to her left by the shoulder she
-- came down on (she lies so, and gets up so). FALL_SLIDES is how far she goes in all, in seconds of the speed she had along
-- the lane. The numbers are her SwingFall clip's, by how her body's own middle goes as the line parts.
BossesCore.FALL_GIVES = 0.7
BossesCore.FALL_CRASH = 0.68
BossesCore.FALL_REST = 1.45
BossesCore.FALL_TURN = math.rad(34)
-- How fast she is going up as it gives (studs a second): 30 to 36 by the lane.
local FALL_RISE = 33
local FALL_BRAKE = 2.5
local FALL_KEPT = 0.55

-- How far on she is `seconds` after it gave, in seconds of the speed she had: Root, whipped round by the swing, eases to
-- the slower way her body goes, then skids it off.
local function fallGone(seconds: number): number
	local crash = BossesCore.FALL_CRASH
	local air = math.min(seconds, crash)
	local gone = 0.75 * air + 0.04 * (1 - math.exp(-air / 0.16))
	if seconds <= crash then return gone end
	local slides = BossesCore.FALL_REST - crash
	local q = math.min((seconds - crash) / slides, 1)
	return gone + FALL_KEPT * slides / FALL_BRAKE * (1 - (1 - q) ^ FALL_BRAKE)
end
BossesCore.FALL_SLIDES = fallGone(BossesCore.FALL_REST)

-- Where her Root is `seconds` after it gave at `from` (as she hung there, off the floor), come to rest on `to`; its pitch
-- (as SwingPoint's); and how far round to her left she is by then (radians).
function BossesCore.SwingFallPoint(from: vector, to: vector, seconds: number): (vector, number, number)
	local crash = BossesCore.FALL_CRASH
	local flat = from + (to - from) * (fallGone(seconds) / BossesCore.FALL_SLIDES)
	if seconds >= crash then
		local q = math.min((seconds - crash) / (BossesCore.FALL_REST - crash), 1)
		local u = 1 - (1 - q) * (1 - q)
		return vector.create(flat.x, to.y, flat.z), 0, BossesCore.FALL_TURN * u * u * (3 - 2 * u)
	end

	-- What she falls by is what has her on the floor at the crash.
	local pull = (from.y - to.y + FALL_RISE * crash) / (crash * crash)
	local y = from.y + FALL_RISE * seconds - pull * seconds * seconds
	-- Off with the pitch and the turn the swing gave her, flat by the crash.
	local f = seconds / crash
	local pitch = 27.07 * (2 * f ^ 3 - 3 * f ^ 2 + 1) + 73 * crash * (f ^ 3 - 2 * f ^ 2 + f)
	return vector.create(flat.x, y, flat.z), math.rad(pitch), 0
end

-- The eggs she bursts at each quarter of her health gone, in the order they go: their numbers as Models.QueenStory.RedParts
-- has them (0 to 9), all ten over a fight. EggBurst1, 2 and 3 are the clips.
BossesCore.RED_EGGS = table.freeze({
	table.freeze({ 7, 8, 9 }),
	table.freeze({ 4, 5, 6 }),
	table.freeze({ 1, 0, 2, 3 }),
})
-- One of her young thrown out of its egg is in the air this long, however far it goes.
BossesCore.EGG_FLIGHT = 0.95

-- Where it is `share` of the way through that, from its egg to its spot.
function BossesCore.EggPoint(from: vector, to: vector, share: number): vector
	local flat = vector.magnitude(vector.create(to.x - from.x, 0, to.z - from.z))
	return from + (to - from) * share + vector.create(0, (7 + 0.12 * flat) * 4 * share * (1 - share), 0)
end

-- The Haul's drag: how far in a web, or whoever stands on it, has come (0 to 1), `share` of the way through it (from the
-- first heave to her threads letting go). It comes on her two heaves, not evenly: the knots are its clip's (clips.json).
local DRAG = table.freeze({
	table.freeze({ 0, 0 }),
	table.freeze({ 0.286, 0.36 }),
	table.freeze({ 0.524, 0.4 }),
	table.freeze({ 1, 1 }),
})
function BossesCore.DragShare(share: number): number
	for i = 2, #DRAG do
		local from, to = DRAG[i - 1], DRAG[i]
		if share > to[1] then continue end
		local u = math.clamp((share - from[1]) / (to[1] - from[1]), 0, 1)
		return from[2] + (to[2] - from[2]) * u * u * (3 - 2 * u)
	end

	return 1
end

-- How far a skid has slid `seconds` in: `speed` bled off evenly over `stop` seconds.
function BossesCore.SkidDistance(speed: number, stop: number, seconds: number): number
	local t = math.clamp(seconds, 0, stop)
	return speed * t - speed * t * t / (2 * stop)
end

-- The clip a turn of `delta` radians on the spot plays (TURNS): its authored angle and name, or nil for one too small
-- for a clip (under TURN_CLIP_MIN) or a body with none. The nearest by ratio: with 45, 90 and 180 a turn is at most 1.41
-- times its clip either way.
function BossesCore.TurnClip(animationSet: string, delta: number): (number?, string?)
	local turns = BossesCore.TURNS[animationSet]
	local size = math.abs(delta)
	if not turns or size < BossesCore.TURN_CLIP_MIN then return nil, nil end
	local best, bestOff = nil, math.huge
	for angle in turns do
		local off = math.abs(math.log(size / math.rad(angle)))
		if off < bestOff then
			best, bestOff = angle, off
		end
	end
	return best, `{TURN_NAMES[animationSet] or "Turn"}{if delta > 0 then "L" else "R"}{best}`
end

-- How much of its turn (0 to 1) a turn on clip `angle` has made `seconds` in: the clip's own curve, fast while a foot
-- swings and never stopped between steps.
function BossesCore.TurnShare(animationSet: string, angle: number, seconds: number): number
	local yaw = BossesCore.TURNS[animationSet][angle].Yaw
	local at = math.clamp(seconds / BossesCore.TURN_SAMPLE, 0, #yaw - 1)
	local i = math.floor(at)
	if i >= #yaw - 1 then return yaw[#yaw] end
	return yaw[i + 1] + (yaw[i + 2] - yaw[i + 1]) * (at - i)
end

-- The scene a giant comes in, nil for an intro with shots of its own.
function BossesCore.SceneOf(intro: TData.TEnemyBossIntro): giantScenes.TScene?
	return if intro.Scene then giantScenes.Rise[intro.Scene] else nil
end

-- The intro's clock after `seconds` of real time: (the cutscene's clock, the clip's time, the clip's speed now). The
-- clip runs at full speed, slows for a roar (TEnemyBossIntro.Roar) and ramps back, and stops at its end (speed 0, the
-- cue to hand over to the idle) while the clock runs on to End.
function BossesCore.IntroClock(intro: TData.TEnemyBossIntro, seconds: number): (number, number, number)
	local scene = BossesCore.SceneOf(intro)
	if scene then
		local clock, pace = giantScenes.Clock(scene, seconds)
		if clock <= intro.Length then return clock, clock, pace end
		return clock, intro.Length, 0
	end
	-- Held on its first frame for Still: the clock runs up to 0 meanwhile.
	local still = intro.Still or 0
	if seconds < still then return seconds - still, 0, 0 end
	seconds -= still
	local roar = intro.Roar
	if not roar or seconds <= roar then
		if seconds <= intro.Length then return seconds, seconds, 1 end
		return seconds, intro.Length, 0
	end

	local slow, ramp, speed = BossesCore.ROAR_SLOW, BossesCore.ROAR_RAMP, BossesCore.ROAR_SPEED
	local clip: number
	local clipSpeed = 1
	local after = seconds - roar
	if after <= slow then
		clip = roar + after * speed
		clipSpeed = speed
	elseif after <= slow + ramp then
		local u = (after - slow) / ramp
		clip = roar + slow * speed + (after - slow) * (speed + (1 - speed) * u / 2)
		clipSpeed = speed + (1 - speed) * u
	else
		clip = roar + slow * speed + ramp * (1 + speed) / 2 + (after - slow - ramp)
	end

	if clip <= intro.Length then return clip, clip, clipSpeed end
	return clip, intro.Length, 0
end

-- The intro's length in real seconds: until its clock reaches End.
function BossesCore.IntroSeconds(intro: TData.TEnemyBossIntro): number
	local scene = BossesCore.SceneOf(intro)
	if scene then return giantScenes.RealAt(scene, scene.Seconds) end
	local still = intro.Still or 0
	if not intro.Roar then return intro.End + still end
	local slow, ramp, speed = BossesCore.ROAR_SLOW, BossesCore.ROAR_RAMP, BossesCore.ROAR_SPEED
	local covered = slow * speed + ramp * (1 + speed) / 2
	return intro.End + (slow + ramp) - covered + still
end

-- The frame the intro's camera keys are in, for a boss standing at `stage`: ShotsAhead in front of it, turned round,
-- since the delivered T-Rex faced -Z and ours face +Z (the spider's keys keep that frame: x to its right, -z ahead).
function BossesCore.IntroFrame(stage: CFrame, intro: TData.TEnemyBossIntro): CFrame
	return stage * CFrame.new(0, 0, intro.ShotsAhead) * CFrame.Angles(0, math.pi, 0)
end

-- The map's fossil heap, if this arena has one.
function BossesCore.FindHeap(): Model?
	local arena = Workspace:FindFirstChild("Arena")
	local heap = if arena then arena:FindFirstChild(BossesCore.HEAP_NAME, true) else nil
	return if heap and heap:IsA("Model") and heap.PrimaryPart then heap else nil
end

-- Where the T-Rex stands to rise out of `heap` (his Root, turned as it lies), and its yaw as a stage's.
function BossesCore.HeapStage(heap: Model): (CFrame, number)
	local stage = (heap.PrimaryPart :: BasePart).CFrame * BossesCore.HEAP_ROOT
	local ahead = stage.ZVector
	return stage, math.atan2(ahead.X, ahead.Z)
end

return BossesCore
