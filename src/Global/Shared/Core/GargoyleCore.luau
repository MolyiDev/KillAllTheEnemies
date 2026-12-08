-- The Gargoyle's numbers, both sides (PlanAbilities.md, Gargoyle): its statue's clips and their beats
-- (Assets/models/Abilities/Gargoyle/anim/clips.json, Animations.md section 44), the perched poses, how many statues a
-- player stands, and the timing of a drop, a Shatter and an Awakening's swoops. A statue is one skinned mesh on 18
-- bones facing its own +Z; its plinth is the Root bone's and stays where it landed, and an awake statue's flight is laid
-- on its Body bone (the "air place": a point on the floor under it, about which every clip in the air is written).
local GargoyleCore = {}

-- The statue's clips (uploaded by Assets/models/Abilities/Gargoyle/upload.py, ids in its fbx/ids.json).
GargoyleCore.CLIPS = table.freeze({
	Land = 125827147559144,
	Hit = 75923730189631,
	HitLeft = 72641029814714,
	HitRight = 138444680543147,
	Shatter = 137212581258894,
	Wake = 96696803918909,
	Hover = 123956404945520,
	Fly = 94318483447799,
	SwoopLeft = 132100005299903,
	SwoopRight = 89252112795419,
	Settle = 101545321761419,
	Crumble = 88120126212613,
	CrumbleAir = 103548495525368,
}) :: { [string]: number }

-- Each clip's length and beats, in its own seconds (clips.json).
GargoyleCore.LENGTHS = table.freeze({
	Land = 1,
	Hit = 0.5,
	Shatter = 1.3333,
	Wake = 2.3,
	Hover = 3,
	Fly = 2.4,
	Swoop = 2.1333,
	Settle = 1.7333,
	Crumble = 1.6667,
	CrumbleAir = 1.4,
})
GargoyleCore.BEATS = table.freeze({
	LandImpact = 0.1,
	ShatterFire = 0.4833,
	WakeCrack = 0.0667,
	WakeShake = 0.4,
	WakeRoar = 1.1,
	WakeLeap = 1.6667,
	WakeChain = 2.0667,
	SwoopDive = 0.4,
	SwoopImpact = 0.6667,
	SwoopClaw = 0.75,
	SwoopRoar = 1.0667,
	SwoopLeap = 1.5667,
	SwoopChain = 1.9333,
	SettleTouch = 0.7333,
	SettleHand = 1.1,
	SettleHand2 = 1.2333,
	SettleStone = 1.6333,
	CrumbleBreak = 0.0833,
	CrumbleDown = 1.3333,
	CrumbleAirImpact = 0.4333,
	CrumbleAirDown = 1,
})

-- Each wingbeat a clip holds, read off the clips' own maths (Assets/models/Abilities/Gargoyle/anim/garg_clips.py
-- `beats`, clips.json's flaps and gusts): FLAPS where its downstroke is fastest, heard as a flap; GUSTS where that
-- downstroke ends, the air it pushed reaching the floor under it (drawn: statueFx). The Wake's leap and the Swoop's
-- impact and leap are their own cues', so they are in neither. The two swoops are mirrors, one beat for beat. The
-- loops are four beats, no two the same size.
local SWOOP_FLAPS = table.freeze({ 0.058, 0.342, 1.942 })
local SWOOP_GUSTS = table.freeze({ 0.133, 0.4, 1.983 })
GargoyleCore.FLAPS = table.freeze({
	Hover = table.freeze({ 0.242, 0.992, 1.742, 2.492 }),
	Fly = table.freeze({ 0.192, 0.792, 1.392, 1.992 }),
	Wake = table.freeze({ 2.075 }),
	SwoopLeft = SWOOP_FLAPS,
	SwoopRight = SWOOP_FLAPS,
	Settle = table.freeze({ 0.158, 0.558 }),
})
GargoyleCore.GUSTS = table.freeze({
	Hover = table.freeze({ 0.333, 1.083, 1.833, 2.583 }),
	Fly = table.freeze({ 0.267, 0.867, 1.467, 2.067 }),
	Wake = table.freeze({ 2.117 }),
	SwoopLeft = SWOOP_GUSTS,
	SwoopRight = SWOOP_GUSTS,
	Settle = table.freeze({ 0.217, 0.617 }),
})

-- A swoop's way across the floor from Dive to Impact: the share of it done each frame at 60 a second (clips.json's
-- travel), gathering speed as the fall does. The feet meet the floor on Impact.
GargoyleCore.TRAVEL = table.freeze({
	0.0,
	0.0215,
	0.0484,
	0.0809,
	0.1187,
	0.1621,
	0.2109,
	0.2652,
	0.325,
	0.3902,
	0.4609,
	0.5371,
	0.6187,
	0.7059,
	0.7984,
	0.8965,
	1.0,
})

-- The rest pose is the first perched pose; these are the other three, as each bone's Transform (its move and turn
-- against its parent about its own pivot: clips.json's poses). A bone left out rests.
GargoyleCore.POSES = table.freeze({
	table.freeze({}),
	table.freeze({ -- PerchedB
		Body = CFrame.new(-0.0103, 0.0137, -0.0021, 0.01779, -0.02594, 0.01354, 0.99941),
		Head = CFrame.new(0.0, 0.0, 0.0, 0.03546, -0.19847, 0.05244, 0.97806),
		Jaw = CFrame.new(0.0, 0.0, 0.0, -0.06021, 0.00316, 0.00955, 0.99813),
		UpperArm_L = CFrame.new(0.0092, 0.0644, -0.0262, 0.02819, 0.01015, 0.0348, 0.99894),
		Forearm_L = CFrame.new(0.0, 0.0, 0.0, -0.04491, 0.01601, -0.04922, 0.99765),
		Thigh_L = CFrame.new(0.0, 0.0, 0.0, -0.00465, 0.04052, -0.01877, 0.99899),
		Shin_L = CFrame.new(-0.0, -0.0, 0.0, -0.01306, -0.01485, 0.00463, 0.99979),
		Wing_L = CFrame.new(0.0, 0.0, 0.0, 0.00558, 0.01319, 0.03838, 0.99916),
		WingHand_L = CFrame.new(0.0, 0.0, 0.0, -0.03863, 0.00971, -0.05727, 0.99756),
		UpperArm_R = CFrame.new(-0.0076, 0.0223, -0.0122, -0.02554, 0.01403, 0.04166, 0.99871),
		Forearm_R = CFrame.new(0.0, 0.0, -0.0, 0.00903, 0.01298, -0.05475, 0.99838),
		Thigh_R = CFrame.new(0.0, -0.0, 0.0, -0.02544, 0.04144, -0.0156, 0.9987),
		Shin_R = CFrame.new(0.0, 0.0, -0.0, 0.00781, -0.01544, 0.00199, 0.99985),
		Wing_R = CFrame.new(0.0, 0.0, 0.0, 0.00558, -0.01319, -0.03838, 0.99916),
		WingHand_R = CFrame.new(0.0, 0.0, 0.0, -0.03863, -0.00971, 0.05727, 0.99756),
		Tail1 = CFrame.new(0.0, 0.0, 0.0, -0.0, 0.06012, 0.0106, 0.99813),
		Tail2 = CFrame.new(0.0, 0.0, 0.0, 0.0, -0.07727, -0.01362, 0.99692),
	}),
	table.freeze({ -- PerchedC
		Body = CFrame.new(0.0143, 0.0128, -0.0375, -0.01714, 0.01775, -0.01714, 0.99955),
		Head = CFrame.new(0.0, 0.0, 0.0, -0.08098, -0.0635, -0.00148, 0.99469),
		Jaw = CFrame.new(-0.0, 0.0, 0.0, 0.09454, -0.00495, -0.01499, 0.9954),
		UpperArm_L = CFrame.new(-0.0253, -0.0854, 0.0464, -0.02484, -0.00658, -0.0257, 0.99934),
		Forearm_L = CFrame.new(0.0, 0.0, 0.0, 0.04253, -0.01115, 0.04227, 0.99814),
		Thigh_L = CFrame.new(-0.0, 0.0, 0.0, 0.01078, -0.03654, 0.01766, 0.99912),
		Shin_L = CFrame.new(0.0, -0.0, 0.0, 0.00666, 0.01867, -0.00096, 0.9998),
		Wing_L = CFrame.new(0.0, 0.0, 0.0, -0.00548, 0.0229, -0.03824, 0.99899),
		WingHand_L = CFrame.new(0.0, 0.0, 0.0, 0.03863, -0.00971, 0.05727, 0.99756),
		UpperArm_R = CFrame.new(0.0132, -0.0923, 0.0406, 0.01464, -0.01296, -0.03421, 0.99922),
		Forearm_R = CFrame.new(-0.0, -0.0, -0.0, 0.00333, -0.00394, 0.05137, 0.99867),
		Thigh_R = CFrame.new(0.0, 0.0, 0.0, 0.03428, -0.02343, 0.02579, 0.9988),
		Shin_R = CFrame.new(0.0, -0.0, 0.0, -0.0172, 0.00584, -0.00845, 0.9998),
		Wing_R = CFrame.new(0.0, 0.0, 0.0, -0.00548, -0.0229, 0.03824, 0.99899),
		WingHand_R = CFrame.new(0.0, 0.0, 0.0, 0.03863, 0.00971, -0.05727, 0.99756),
		Tail1 = CFrame.new(0.0, 0.0, 0.0, 0.0, -0.0687, -0.01211, 0.99756),
		Tail2 = CFrame.new(0.0, 0.0, 0.0, 0.05214, -0.01062, 0.08651, 0.99483),
	}),
	table.freeze({ -- PerchedD
		Body = CFrame.new(-0.0019, 0.0041, 0.0175, 0.01745, 0.02617, -0.00046, 0.99951),
		Head = CFrame.new(0.0, 0.0, 0.0, 0.07109, 0.08147, 0.05386, 0.99268),
		Jaw = CFrame.new(0.0, 0.0, 0.0, -0.02582, 0.00135, 0.00409, 0.99966),
		UpperArm_L = CFrame.new(0.0049, 0.0157, -0.0082, -0.01688, -0.01081, -0.03077, 0.99933),
		Forearm_L = CFrame.new(0.0, 0.0, 0.0, 0.00025, -0.01589, 0.03096, 0.99939),
		Thigh_L = CFrame.new(0.0, 0.0, 0.0, -0.01988, -0.03433, 0.00064, 0.99921),
		Shin_L = CFrame.new(-0.0, -0.0, 0.0, 0.00244, 0.00816, -0.00011, 0.99996),
		Wing_L = CFrame.new(0.0, 0.0, 0.0, 0.02508, 0.02008, 0.03517, 0.99886),
		WingHand_L = CFrame.new(0.0, 0.0, 0.0, -0.03381, 0.0085, -0.05012, 0.99813),
		UpperArm_R = CFrame.new(-0.0182, 0.1071, -0.0436, 0.02813, -0.0048, -0.02354, 0.99932),
		Forearm_R = CFrame.new(0.0, 0.0, 0.0, -0.04493, -0.02175, 0.02481, 0.99844),
		Thigh_R = CFrame.new(0.0, 0.0, 0.0, -0.0148, -0.04139, -0.00025, 0.99903),
		Shin_R = CFrame.new(0.0, 0.0, -0.0, -0.00261, 0.01521, 0.00104, 0.99988),
		Wing_R = CFrame.new(0.0, 0.0, 0.0, 0.02508, -0.02008, -0.03517, 0.99886),
		WingHand_R = CFrame.new(0.0, 0.0, 0.0, -0.03381, -0.0085, 0.05012, 0.99813),
		Tail1 = CFrame.new(0.0, 0.0, 0.0, 0.03488, 0.03456, 0.00486, 0.99878),
		Tail2 = CFrame.new(0.0, 0.0, 0.0, -0.05214, 0.08492, 0.01961, 0.99483),
	}),
}) :: { { [string]: CFrame } }

-- The poses its ability cards draw it in (AbilityPicture), as each bone's Transform, read off the clips' own frames
-- (Animations.md section 44): Shatter thrown open (its frame 36, just past Fire), Awakening flying (Hover's first
-- frame, wings up and claws out). Stone Ward's card is the statue at rest.
GargoyleCore.CARDS = table.freeze({
	Shatter = table.freeze({
		Body = CFrame.new(-0.0, 0.6145, -0.5791, -0.13838, 0.0, 0.0, 0.99038),
		Head = CFrame.new(0.0, 0.0, 0.0, -0.23333, 0.00682, 0.03385, 0.97178),
		Jaw = CFrame.new(0.0, 0.0, -0.0, 0.18252, -0.00957, -0.02895, 0.98273),
		UpperArm_L = CFrame.new(-0.0176, -0.067, 0.0871, -0.09878, 0.05029, -0.05573, 0.99227),
		Forearm_L = CFrame.new(-0.0, 0.0, 0.0, 0.07262, 0.02326, 0.068, 0.99477),
		Thigh_L = CFrame.new(-0.0, 0.0, 0.0, 0.2798, -0.07889, -0.12564, 0.94853),
		Shin_L = CFrame.new(-0.0, -0.0, -0.0, -0.14585, 0.09552, 0.11351, 0.97812),
		Wing_L = CFrame.new(-0.0, 0.0, 0.0, -0.04689, -0.19431, -0.17011, 0.96494),
		WingHand_L = CFrame.new(-0.0, 0.0, 0.0, 0.41674, -0.10474, 0.61785, 0.6585),
		UpperArm_R = CFrame.new(0.0176, -0.067, 0.0871, -0.09878, -0.05029, 0.05573, 0.99227),
		Forearm_R = CFrame.new(-0.0, 0.0, 0.0, 0.07262, -0.02326, -0.068, 0.99477),
		Thigh_R = CFrame.new(-0.0, 0.0, 0.0, 0.2798, 0.07889, 0.12564, 0.94853),
		Shin_R = CFrame.new(0.0, -0.0, 0.0, -0.14585, -0.09552, -0.11351, 0.97812),
		Wing_R = CFrame.new(0.0, 0.0, 0.0, -0.04689, 0.19431, 0.17011, 0.96494),
		WingHand_R = CFrame.new(0.0, 0.0, 0.0, 0.41674, 0.10474, -0.61785, 0.6585),
		Tail1 = CFrame.new(0.0, 0.0, 0.0, 0.28866, 0.0, 0.0, 0.95743),
		Tail2 = CFrame.new(0.0, 0.0, 0.0, 0.20844, 0.00252, 0.07007, 0.97552),
	}),
	Awakening = table.freeze({
		Body = CFrame.new(0.0, 5.8156, 0.6924, -0.0401, 0.00055, 0.01366, 0.9991),
		Head = CFrame.new(0.0, 0.0, 0.0, 0.04302, -0.04106, -0.03049, 0.99776),
		Jaw = CFrame.new(-0.0, 0.0, 0.0, 0.07564, -0.00396, -0.012, 0.99706),
		UpperArm_L = CFrame.new(-0.0, -0.0, -0.0, -0.03258, 0.60333, 0.19808, 0.77182),
		Forearm_L = CFrame.new(-0.0, 0.0, -0.0, 0.15888, -0.28861, -0.5296, 0.78166),
		Thigh_L = CFrame.new(0.0, -0.0, -0.0, 0.65421, -0.35254, -0.02599, 0.66862),
		Shin_L = CFrame.new(-0.0, 0.0, -0.0, -0.24111, 0.46084, 0.19905, 0.83059),
		Wing_L = CFrame.new(0.0, 0.0, 0.0, 0.04888, -0.19795, 0.02592, 0.97865),
		WingHand_L = CFrame.new(-0.0, 0.0, -0.0, 0.3901, -0.09804, 0.57835, 0.70973),
		UpperArm_R = CFrame.new(-0.0, -0.0, 0.0, -0.02312, -0.59989, -0.19849, 0.77472),
		Forearm_R = CFrame.new(-0.0, -0.0, 0.0, 0.15611, 0.28358, 0.52037, 0.79021),
		Thigh_R = CFrame.new(-0.0, 0.0, 0.0, 0.6575, 0.35817, 0.03459, 0.66197),
		Shin_R = CFrame.new(0.0, 0.0, -0.0, -0.25193, -0.48153, -0.20799, 0.81327),
		Wing_R = CFrame.new(0.0, 0.0, 0.0, 0.04888, 0.19795, -0.02592, 0.97865),
		WingHand_R = CFrame.new(0.0, 0.0, -0.0, 0.3901, 0.09804, -0.57835, 0.70973),
		Tail1 = CFrame.new(0.0, 0.0, 0.0, 0.21317, -0.03668, 0.00148, 0.97633),
		Tail2 = CFrame.new(0.0, 0.0, 0.0, 0.09071, -0.04213, 0.08378, 0.99145),
	}),
})

-- The statue as modelled: its plinth's half width (a 4 x 4 pedestal, two nav cells a side), its height, where its
-- Body bone rests over the plinth's foot, and where its chest and head are at rest (what a shard leaves from, what
-- an effect rides). HOVER_BODY is the Body's pivot in the Hover loop's first frame over the air place.
GargoyleCore.HALF = 2
GargoyleCore.HEIGHT = 11.65
GargoyleCore.BODY_REST = Vector3.new(0, 4.35, -1.3)
GargoyleCore.CHEST = Vector3.new(0, 6.6, 0.4)
GargoyleCore.HEAD = Vector3.new(0, 7.4, 1.1)
GargoyleCore.HOVER_BODY = Vector3.new(0, 10.18, -0.62)

-- The statue seen from above in every perched pose, wings and tail and all (its plinth is only HALF each way): the
-- corners round it in its own space (x its left, z its front), wound from +X toward +Z, a tenth of a stud out.
-- Nothing else stands inside it (TField.WardSpot). Measured off the generator's four perched poses
-- (Assets/models/Abilities/Gargoyle/gargoyle.py): measure again after the model changes. The Awake pose's wings
-- (18.6 studs across) are thrown wide only as it rears off its plinth to fly, so they are left out.
GargoyleCore.OUTLINE = table.freeze({
	Vector3.new(-4.75, 0, -4.70),
	Vector3.new(-4.68, 0, -4.82),
	Vector3.new(4.83, 0, -4.87),
	Vector3.new(4.90, 0, -4.74),
	Vector3.new(3.49, 0, 1.38),
	Vector3.new(2.96, 0, 1.89),
	Vector3.new(1.55, 0, 3.10),
	Vector3.new(1.34, 0, 3.25),
	Vector3.new(0.66, 0, 3.51),
	Vector3.new(-0.19, 0, 3.62),
	Vector3.new(-1.33, 0, 3.43),
	Vector3.new(-1.79, 0, 3.04),
	Vector3.new(-3.50, 0, 1.37),
	Vector3.new(-3.89, 0, -0.38),
})

-- How many statues a player stands (PlanAbilities.md: 8, from an estimate of what a match holds): a ninth breaks the
-- oldest.
GargoyleCore.LIMIT = 8

GargoyleCore.Ward = table.freeze({
	-- It falls from this high over its spot.
	DROP_HEIGHT = 46,
	-- Its landing throws what it lands among out to SHOVE_PAST studs past its reach, and up at TOSS studs a second.
	SHOVE_PAST = 3,
	TOSS = 28,
})

GargoyleCore.Shatter = table.freeze({
	-- The shards leave on the clip's Fire beat and are in the bodies FLIGHT seconds later, whatever the distance.
	FIRE = 0.4833,
	FLIGHT = 0.3,
	-- A barrage, never one frame's: the statues fire nearest their Gargoyle first, each STATUE_GAP after the one
	-- before (a ripple out from the caster), and a statue's shards leave SHARD_GAP apart (about two frames), its
	-- nearest body's first. Each is dealt as it arrives.
	STATUE_GAP = 0.06,
	SHARD_GAP = 0.03,
	-- With no statue standing, the Gargoyle's own shards: this many, from the chest.
	SELF_SHARDS = 4,
	-- Shards with no body left to go for land on the floor this far round the statue.
	SPARE_REACH = 9,
})

-- The Stone Heart: a biter loses CHIP of its health's worth (DAMAGE a bite, scaled as its Gargoyle's blows are) and
-- walks at SLOW of its speed for SLOW_SECONDS. A Gargoyle is stone too: a monster's blow on them is a bite when its
-- feet are within REACH of their middle across the floor (past its own half width; the range's biters land from 7.5)
-- and HEIGHT of it up or down, so a blow from afar (a spit, a warned area) breaks no teeth.
GargoyleCore.Heart = table.freeze({
	DAMAGE = 14,
	SLOW = 0.45,
	SLOW_SECONDS = 2.5,
	REACH = 8,
	HEIGHT = 8,
})

GargoyleCore.Awake = table.freeze({
	-- Each statue wakes STAGGER after the one before it, in the order they were dropped.
	STAGGER = 0.12,
	-- It flies at FLY_SPEED studs a second, and goes for a crowd within its Awakening's Range of its own plinth; one
	-- farther than SWOOP_REACH from where it hovers it flies to first, to SWOOP_LEAD studs short of it.
	FLY_SPEED = 55,
	SWOOP_REACH = 26,
	SWOOP_LEAD = 14,
	-- With nothing to swoop on it hovers where it is and looks again IDLE seconds later.
	IDLE = 0.5,
	-- Two awake statues never swoop on spots nearer each other than this share of their reach.
	APART = 1.2,
	-- The bodies its landing hurts are thrown up at TOSS and out SHOVE studs past its reach.
	TOSS = 34,
	SHOVE = 4,
})

-- The share of the way across the floor done `t` seconds into a swoop (0 before Dive, 1 from Impact).
function GargoyleCore.SwoopTravel(t: number): number
	local beats = GargoyleCore.BEATS
	if t <= beats.SwoopDive then return 0 end
	if t >= beats.SwoopImpact then return 1 end
	local travel = GargoyleCore.TRAVEL
	local frame = (t - beats.SwoopDive) * 60
	local index = math.floor(frame)
	local a, b = travel[index + 1] or 1, travel[index + 2] or 1
	return a + (b - a) * (frame - index)
end

-- The flat way a statue faces at `yaw` radians (its model's +Z turned about Y).
function GargoyleCore.Way(yaw: number): Vector3
	return Vector3.new(math.sin(yaw), 0, math.cos(yaw))
end

-- The yaw that faces the flat way `way`.
function GargoyleCore.Yaw(way: Vector3): number
	return math.atan2(way.X, way.Z)
end

return table.freeze(GargoyleCore)
