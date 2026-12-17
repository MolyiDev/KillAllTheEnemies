-- The Mandrake's numbers, both sides (PlanAbilities.md, Mandrake): the clips and their beats (Animations.md
-- sections 49 and 50), what a pod does at each of its four levels, the ultimate's Giant Pod, and the timing of Big
-- Bite's drag, snap, chews and spit. A pod is one skinned mesh facing its own +Z, its bulb the Root bone's; a level is a
-- mesh of its own (ReplicatedStorage.Models.Bog.Pod<n>) on the same 7 bones, and from level 2 a bone for each mouth it
-- has grown beside its head (Side_L, then Side_R): a thorn a spit more is a mouth more. The giant is a model of its own on
-- 23 bones (Models.Bog.Giant; its fourth mouth is the grin across its bulb, Maw_U and Maw_D) and Big Bite's mouth is its
-- head alone on 10 (Models.Bog.BiteHead).
local BogCore = {}

-- The clips (uploaded by Assets/models/Abilities/SpitterPod/upload.py, ids in its fbx/ids.json): the pod's
-- (SpitterPod/pixel/anim/spitter_clips.py; Sprout and Wither slide the stalk, which is studs, so each level has its own;
-- the rest only turn bones and play on any level), the giant's and the head's (GiantPod/pixel/anim/giant_motion.py). GiantLobL and
-- GiantLobR key their vine's bones only, so they play over the rest: Roblox's importer gives an FBX clip a pose for every
-- bone, so they went up as KeyframeSequences cut down to the vine (GiantPod/anim/vine_only.luau).
BogCore.CLIPS = table.freeze({
	Sprout1 = 122951714971665,
	Sprout2 = 119611542598553,
	Sprout3 = 83252277766517,
	Sprout4 = 121661407651735,
	Wither1 = 81616996487104,
	Wither2 = 116854126798773,
	Wither3 = 93023547536579,
	Wither4 = 111113772073717,
	Idle = 105830569270817,
	Spit = 72701183043304,
	Hurt = 117226699117227,
	GiantErupt = 123804408863458,
	GiantIdle = 135972041011819,
	GiantSpit = 112964235912518,
	GiantHurt = 85564320643507,
	GiantCollapse = 121142485809265,
	GiantLobL = 122852987321420,
	GiantLobR = 98794270130459,
	HeadBite = 129988066946913,
}) :: { [string]: number }

-- The lengths the game times by and each clip's beats, in its own seconds (the clips.json beside each generator).
BogCore.LENGTHS = table.freeze({
	Sprout = 1.05,
	Idle = 4,
	Spit = 0.45,
	GiantErupt = 2.2,
})
-- (HeadBite's beats are BogCore.Bite's: its clip starts at the cast.)
BogCore.BEATS = table.freeze({
	SproutSnap = 0.7,
	-- A side mouth is at the top of its whip as the pod bursts open: the left's, the right's.
	SproutPopL = 0.56,
	SproutPopR = 0.64,
	-- The head's thorn leaves at SpitFire, and each side mouth's SpitGap after the one before it (left, right).
	SpitFire = 0.15,
	SpitGap = 0.045,
	GiantSpitFire = 0.11,
	EruptRoar = 0.8,
	EruptSlam = 1.5,
	-- A lob's ball fills from its clip's start and is let go here.
	LobThrow = 1.2,
})

-- How tall a level's bud stands over its bulb's floor (the whole pod under the floor before it pushes up), how tall
-- it stands grown, and where on its head the thorns leave from (its own space, grown, facing +Z) (clips.json).
BogCore.BUD_TOP = table.freeze({ 2.56, 3.63, 4.65, 6.08 })
BogCore.GROWN_TOP = table.freeze({ 4.57, 6.05, 7.56, 9.74 })
BogCore.MOUTH = table.freeze({
	Vector3.new(0, 3.18, 1.13),
	Vector3.new(0, 3.79, 1.46),
	Vector3.new(0, 4.4, 1.83),
	Vector3.new(0, 5.02, 2.31),
})

-- What a pod is at each of its levels (fed Gold: Pod.UPGRADES): thorns a spit (each at its own body while there are
-- that many in reach), seconds between spits, its health and its thorns' damage times its ability's, and the studs
-- its reach grows by.
export type TPodLevel = { Thorns: number, Interval: number, Health: number, Damage: number, Reach: number }
BogCore.LEVELS = table.freeze({
	table.freeze({ Thorns = 1, Interval = 0.9, Health = 1, Damage = 1, Reach = 0 }),
	table.freeze({ Thorns = 2, Interval = 0.8, Health = 1.5, Damage = 1.15, Reach = 3 }),
	table.freeze({ Thorns = 3, Interval = 0.72, Health = 2.1, Damage = 1.3, Reach = 6 }),
	table.freeze({ Thorns = 4, Interval = 0.62, Health = 2.8, Damage = 1.5, Reach = 9 }),
}) :: { TPodLevel }

BogCore.Pod = table.freeze({
	-- Pods a player stands at once: the next withers the oldest.
	LIMIT = 8,
	-- Run Gold each level past the first costs (feeding level 1 to 2, 2 to 3, 3 to 4).
	UPGRADES = table.freeze({ 300, 700, 1500 }),
	-- Its footprint: a ward's plinth this many studs each way from its middle (whole nav cells), and how tall it
	-- stands for blasts and heals.
	HALF = 1,
	HEIGHT = 6,
	-- The bulb pushes up out of the floor over RISE seconds once the seed has landed; it spits from READY after the
	-- landing (the Sprout's snap at the air is over by then).
	RISE = 0.16,
	READY = 0.95,
	-- A thorn flies this fast (studs a second): the server deals it where it lands, the Spit clip's Fire after the
	-- spit is told.
	THORN_SPEED = 150,
	-- Overgrown (the ultimate), a pod spits twice as often and its thorns hit a quarter harder; it is drawn this much
	-- bigger in its overgrown colours.
	OVERGROWN_RATE = 2,
	OVERGROWN_DAMAGE = 1.25,
	OVERGROWN_SIZE = 1.2,
	-- A pod spits only along the way its stalk faces: one that must turn to a body turns first, at TURN_RATE radians a
	-- second (the server's thorns wait for it, as every client's stalk does), at least TURN_LEAST seconds a turn past
	-- TURN_FREE radians; it prefers a body it need not turn far for (TURN_COST studs of distance a radian), and a
	-- volley's other thorns go only at bodies within CONE radians of the first's way.
	TURN_RATE = 9,
	TURN_LEAST = 0.06,
	TURN_FREE = 0.12,
	TURN_COST = 7,
	CONE = 0.6,
	-- Every client is told its health in this many steps.
	WORN_STEPS = 16,
	-- A seed arcs this share of its way over the straight way at its middle.
	ARC = 0.22,
})

-- Its outline from above (its own space): a square of HALF each way.
BogCore.OUTLINE = table.freeze({
	Vector3.new(1, 0, 1),
	Vector3.new(-1, 0, 1),
	Vector3.new(-1, 0, -1),
	Vector3.new(1, 0, -1),
})

BogCore.Bite = table.freeze({
	-- Seconds from the cast: the floor cracks, the roots burst up under every body (HOOK) and drag it into the knot
	-- until DRAG_END; the mouth comes up round the knot (its clip starts at the cast, so its beats are these) and SNAPs
	-- on it, chews twice and spits what lives; it is under the floor again by OVER.
	HOOK = 0.22,
	DRAG_END = 0.8,
	SNAP = 0.88,
	CHEW1 = 1.1,
	CHEW2 = 1.38,
	SPIT = 1.66,
	OVER = 2.4,
	-- The mouth rises out of the floor between these (seconds from the cast) and sinks back between the others.
	RISE_FROM = 0.3,
	RISE_TO = 0.82,
	SINK_FROM = 1.95,
	SINK_TO = 2.4,
	-- How many bodies the roots take at most (the nearest), how far apart they are packed into the knot (a sunflower
	-- spiral, studs), a chew's share of the bite, and how high a body's feet may be off the aimed floor.
	MAX_HOOKED = 24,
	KNOT_SPACING = 0.85,
	CHEW_SHARE = 0.2,
	HEIGHT = 8,
	-- The Giant Pod's head drawn this many times its size (its shut head about 15 studs out of the floor, round the
	-- knot); its jaws' hinge (its own space, HeadBite's pose at Open, nose up: GiantPod/pixel/anim/clips.json) stood on the
	-- knot's middle HINGE_HIGH over its floor, so the jaws open as a V up out of the floor round it; it starts and ends
	-- SUNK studs under that; the knot's middle is KNOT_HIGH up.
	SCALE = 1.3,
	HINGE = Vector3.new(0, 1.017, -3.564),
	HINGE_HIGH = 0,
	SUNK = 17,
	KNOT_HIGH = 2.6,
	-- How high its shut head stands over the floor (its beak).
	TOP = 15,
	-- What lives is spat out: shoved out of the knot by SPIT_PUSH plus as far again as it was from the middle, thrown
	-- up at SPIT_TOSS, and slowed to SLOW for SLOW_SECONDS.
	SPIT_PUSH = 9,
	SPIT_TOSS = 42,
	SLOW = 0.5,
	SLOW_SECONDS = 2.5,
	-- The swamp left behind: its reach, how slow it makes what walks in it, how often it is laid again.
	POOL_RADIUS = 8,
	POOL_SLOW = 0.55,
	POOL_TICK = 0.4,
	-- A pod of the caster's within POD_REACH of the knot turns and spits a whole volley into it on the snap.
	POD_REACH = 30,
})

-- The ultimate's Giant Pod (Overgrowth), a ward of HALF studs each way: the floor rumbles under it for RUMBLE seconds
-- before it erupts (raised out of the floor over RISE as its GiantErupt clip plays) and SLAMs its head down on the
-- clip's beat, a blow of SLAM_SHARE of its thorn's damage on every body within the ability's BlastRadius, shoved out
-- SLAM_SHOVE. It spits THORNS big thorns every INTERVAL from its mouth, turning at TURN_RATE, and its buds take turns
-- to fill a ball of sap and throw it at the thickest crowd in its reach every GLOB_EVERY (the first READY plus half of
-- that after it erupts): it lands GLOB_FLIGHT after the throw, a blow of GLOB_SHARE of a thorn on every body within
-- the ability's Radius, slowing them to GLOB_SLOW for GLOB_SLOW_SECONDS. Every client fills the next bud's ball on
-- that same timing (BEATS.LobThrow before the throw is due) and throws it when the server's word comes.
BogCore.Giant = table.freeze({
	LEVEL = 5,
	HALF = 5,
	HEIGHT = 29,
	RUMBLE = 0.55,
	RISE = 0.35,
	READY = 1.8,
	SLAM_SHARE = 5,
	SLAM_SHOVE = 10,
	SLAM_TOSS = 36,
	THORNS = 6,
	INTERVAL = 0.42,
	REACH = 46,
	TURN_RATE = 4.5,
	GLOB_EVERY = 1.7,
	GLOB_FLIGHT = 0.75,
	GLOB_SHARE = 4,
	GLOB_SLOW = 0.55,
	GLOB_SLOW_SECONDS = 2,
	GLOB_ARC = 9,
	-- Its own model's points (GiantPod/pixel/anim/clips.json): how tall it stands, and as it comes up out of the floor (nose
	-- up, straight); its mouth (its own space, grown); the same in its Head bone's rest frame, and a bud's drop of sap in
	-- its Vine_<side>2 bone's (the bones are unturned at rest, so these turn with them); where its slammed beak lands.
	TOP = 31.2,
	BURIED_TOP = 32.1,
	MOUTH = Vector3.new(0, 17.7, 9.28),
	MOUTH_IN_HEAD = Vector3.new(0, -0.09, 7.67),
	BUD_IN_VINE = Vector3.new(0.85, 6.2, 4.32),
	SLAM_AT = Vector3.new(0, 0, 4),
})
BogCore.GIANT_OUTLINE = table.freeze({
	Vector3.new(5, 0, 5),
	Vector3.new(-5, 0, 5),
	Vector3.new(-5, 0, -5),
	Vector3.new(5, 0, -5),
})

-- The ability cards' poses (Assets/models/Abilities/GiantPod/pixel/anim/cards.py): each bone's turn laid on its rest frame,
-- and the box the card frames (the model's own space: a skinned mesh's own box does not follow its bones). Big Bite's
-- is the head alone (Models.Bog.BiteHead) on a thin box across its front, so it fills the card; the Overgrowth's the
-- giant (Models.Bog.Giant) on its whole box.
BogCore.CARDS = table.freeze({
	BigBite = table.freeze({
		Head = CFrame.new(0.0000, 0.0000, 0.0000, -0.30071, 0.00000, 0.00000, 0.95372),
		Jaw = CFrame.new(0.0000, 0.0000, 0.0000, 0.46947, 0.00000, 0.00000, 0.88295),
		Tongue1 = CFrame.new(0.0000, -0.0000, 0.0000, -0.09585, 0.00000, 0.00000, 0.99540),
		Tongue2 = CFrame.new(0.0000, 0.0000, 0.0000, -0.10453, 0.00000, 0.00000, 0.99452),
		Mandible_L = CFrame.new(0.0000, 0.0000, 0.0000, 0.00000, 0.30902, -0.00000, 0.95106),
		Frill_L = CFrame.new(0.0000, 0.0000, 0.0000, -0.00000, -0.24192, 0.00000, 0.97030),
		Mandible_R = CFrame.new(0.0000, 0.0000, 0.0000, 0.00000, -0.30902, 0.00000, 0.95106),
		Frill_R = CFrame.new(0.0000, 0.0000, 0.0000, -0.00000, 0.24192, -0.00000, 0.97030),
		Frill_T = CFrame.new(0.0000, 0.0000, 0.0000, 0.22495, 0.00000, 0.00000, 0.97437),
		Box = { At = Vector3.new(0.000, 4.916, 1.329), Size = Vector3.new(15.438, 15.040, 2.000) },
	}),
	Overgrowth = table.freeze({
		Stalk1 = CFrame.new(0.0000, 0.0000, 0.0000, -0.13325, 0.00000, 0.00000, 0.99108),
		Stalk2 = CFrame.new(0.0000, 0.0000, 0.0000, -0.03490, 0.00000, 0.00000, 0.99939),
		Stalk3 = CFrame.new(0.0000, 0.0000, 0.0000, -0.15426, 0.00000, 0.00000, 0.98803),
		Head = CFrame.new(-0.0000, 0.0000, -0.0000, -0.18329, 0.05325, 0.00104, 0.98161),
		Jaw = CFrame.new(0.0000, 0.0000, -0.0000, 0.40894, -0.00000, 0.00000, 0.91256),
		Tongue1 = CFrame.new(-0.0000, 0.0000, 0.0000, -0.10960, -0.00000, 0.00000, 0.99398),
		Tongue2 = CFrame.new(-0.0000, -0.0000, 0.0000, -0.08031, -0.00000, 0.00000, 0.99677),
		Mandible_L = CFrame.new(-0.0000, 0.0000, 0.0000, -0.00000, 0.29480, 0.07350, 0.95273),
		Frill_L = CFrame.new(-0.0000, 0.0000, -0.0000, -0.00000, -0.22960, -0.05725, 0.97160),
		Mandible_R = CFrame.new(0.0000, -0.0000, 0.0000, -0.00000, -0.29480, -0.07350, 0.95273),
		Frill_R = CFrame.new(0.0000, 0.0000, 0.0000, 0.00000, 0.22960, 0.05725, 0.97160),
		Frill_T = CFrame.new(-0.0000, 0.0000, 0.0000, 0.23663, -0.00000, 0.00000, 0.97160),
		Leaf_L = CFrame.new(0.0000, 0.0000, 0.0000, 0.05471, 0.00000, -0.08755, 0.99466),
		Leaf_R = CFrame.new(0.0000, 0.0000, 0.0000, 0.05508, 0.00000, 0.08814, 0.99458),
		Leaf_BL = CFrame.new(0.0000, 0.0000, 0.0000, -0.06778, 0.00000, -0.03913, 0.99693),
		Leaf_BR = CFrame.new(0.0000, 0.0000, 0.0000, -0.06793, 0.00000, 0.03922, 0.99692),
		Vine_L1 = CFrame.new(0.0000, 0.0000, 0.0000, -0.03488, -0.00122, 0.03482, 0.99878),
		Vine_L2 = CFrame.new(0.0000, 0.0000, 0.0000, -0.00000, 0.00000, 0.03714, 0.99931),
		Vine_R1 = CFrame.new(0.0000, 0.0000, 0.0000, -0.02599, 0.00085, -0.03249, 0.99913),
		Vine_R2 = CFrame.new(0.0000, 0.0000, 0.0000, -0.00000, -0.00000, 0.00009, 1.00000),
		Maw_U = CFrame.new(0.0000, 0.0000, 0.0000, -0.08666, 0.00000, 0.00000, 0.99624),
		Maw_D = CFrame.new(0.0000, 0.0000, 0.0000, 0.07879, 0.00000, 0.00000, 0.99689),
		Box = { At = Vector3.new(-0.234, 15.203, -3.074), Size = Vector3.new(23.533, 32.936, 20.780) },
	}),
})

-- Where `level`'s thorns leave from, its own space.
function BogCore.MouthOf(level: number): Vector3
	if level == BogCore.Giant.LEVEL then return BogCore.Giant.MOUTH end
	return BogCore.MOUTH[level]
end

-- How long a stalk turning `angle` radians takes (BogCore.Pod's turning), at `rate` radians a second.
function BogCore.TurnSeconds(angle: number, rate: number?): number
	local size = math.abs(angle)
	if size <= BogCore.Pod.TURN_FREE then return 0 end
	return math.max(size / (rate or BogCore.Pod.TURN_RATE), BogCore.Pod.TURN_LEAST)
end

-- `angle` brought into -pi..pi.
function BogCore.Wrap(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- The way a pod or the mouth faces `way` (flat), as a turn about Y: its own +Z turned onto it.
function BogCore.Yaw(way: Vector3): number
	return math.atan2(way.X, way.Z)
end

-- Where the `index`th body of a knot round `center` stands (a sunflower spiral, so any count packs round).
function BogCore.KnotSpot(center: Vector3, index: number): Vector3
	if index <= 1 then return center end
	local r = BogCore.Bite.KNOT_SPACING * math.sqrt(index - 1)
	local turn = (index - 1) * 2.39996
	return center + Vector3.new(math.cos(turn) * r, 0, math.sin(turn) * r)
end

-- How far along its drag a hooked body is `t` seconds after the cast: 0 until HOOK, eased in hard (the roots yank)
-- and in by DRAG_END.
function BogCore.DragShare(t: number): number
	local bite = BogCore.Bite
	local u = math.clamp((t - bite.HOOK) / (bite.DRAG_END - bite.HOOK), 0, 1)
	-- a yank: slow to start as the roots take hold, fastest past halfway, landing in the knot at speed
	return u * u * (1.6 - 0.6 * u)
end

-- How far the mouth is up out of the floor `t` seconds after the cast: 0 sunk, 1 up round the knot (a little over 1
-- as it bursts up).
function BogCore.MouthRise(t: number): number
	local bite = BogCore.Bite
	if t < bite.RISE_FROM then return 0 end
	if t < bite.RISE_TO then
		local u = (t - bite.RISE_FROM) / (bite.RISE_TO - bite.RISE_FROM)
		return 1 + 2.4 * (u - 1) ^ 3 + 1.4 * (u - 1) ^ 2
	end
	if t < bite.SINK_FROM then return 1 end
	local u = math.clamp((t - bite.SINK_FROM) / (bite.SINK_TO - bite.SINK_FROM), 0, 1)
	return 1 - u * u
end

-- The run Gold feeding a pod of level `level` costs, or nil at the top.
function BogCore.UpgradeCost(level: number): number?
	return BogCore.Pod.UPGRADES[level]
end

return BogCore
