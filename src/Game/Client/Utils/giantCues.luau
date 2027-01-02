-- What each giant of the great pool is heard saying in his clips (giantSounds plays it), one line a moment: the second of the clip its beat is
-- on, and where. The beats are the clips' (coreGiantMarks, moltenMarks) and the picked sounds' own notes: Assets/sounds/Review/CoreGiant
-- and DeepGiants, TABLE.md. A giant with no lines here, and a moment not in the bank, are silent.
local coreGiantMarks = require(script.Parent.coreGiantMarks)
local moltenMarks = require(script.Parent.moltenMarks)

export type TCue = {
	-- Seconds into the clip.
	At: number,
	Name: string,
	-- A bone of his, "Pool", or what the move said (TPlaces).
	Where: string,
	-- So far into its file it begins; or anywhere in a loop so long, that no two of it are one.
	From: number?,
	Loop: number?,
	-- Again each so many seconds, while the clip loops.
	Every: number?,
	-- Heard at that place as it moves.
	IsFollowed: boolean?,
	-- Let go of at this second of the clip, over Out: or as the next clip begins.
	To: number?,
	Out: number?,
	-- Let go of as its lane's next clip begins, but for the clips `Into`, which go on with it.
	IsHeld: boolean?,
	Into: { string }?,
	-- What is heard there as the next clip lets go of it, but for one that breaks the hand.
	Then: string?,
	-- What is heard there as it is let go of, whatever for, but for his end.
	Dies: string?,
	-- Nothing begins here: the held one of this Name is let go of, over Out.
	Stops: boolean?,
	-- Of its own Volume.
	Volume: number?,
	-- Only where its place is in the picture: a small thing beside a hand nobody sees.
	IsSeen: boolean?,
}
-- What the lava does within Reach of the cue's place, from its beat (or just before it) till Seconds after, this cue tells: nothing else is heard of it,
-- or so much of it as it Leaves, no bigger than size Most (giantSplashes: 3 the great ones, 2, 1), and once only (IsOnce). What: only of what goes in, or
-- only of what comes out. Before: from so long before its beat, the breath held before a blow.
export type TTells = {
	Seconds: number,
	Reach: number,
	What: ("In" | "Out")?,
	Leaves: number?,
	Most: number?,
	IsOnce: boolean?,
	Before: number?,
}
export type TGiant = {
	Group: string,
	-- Seconds a cue plays before its beat, as baked; started part way in with less time than that.
	Build: { [string]: number },
	-- The least time between two of one.
	Gap: { [string]: number },
	-- How many of one may sound at once: past it the oldest goes.
	AtOnce: { [string]: number }?,
	Tells: { [string]: TTells },
	-- From when till when of a clip nothing is heard of the lava: a scene's lens is on his face, or the breath before a blow.
	Dry: { [string]: { { number } } }?,
	-- Of its own Volume, for one no clip has.
	Volume: { [string]: number }?,
	-- Another group's, by a cue's name.
	Lent: { [string]: string }?,
	-- Each hand has takes of its own of these, by its side: <Name>L and <Name>R. Every other table here names them without it.
	Sided: { [string]: true }?,
	Clips: { [string]: { TCue } },
	-- His hands' own clips, where they have some: Where a bone of that hand, or "Mark", its clip's root.
	Hands: { [string]: { TCue } }?,
}

local TELLS: { [string]: TTells } = {
	Well = { Seconds = 0.4, Reach = 8 },
	-- (The Crystal Giant's and the Molten's.)
	ComesOut1 = { Seconds = 0.7, Reach = 14, What = "Out" },
	ComesOut2 = { Seconds = 0.7, Reach = 14, What = "Out" },
	BreaksFree = { Seconds = 0.9, Reach = 60, Before = 0.85 },
	GoesUnder = { Seconds = 1.5, Reach = 40, What = "In" },
	BurstsUp = { Seconds = 0.9, Reach = 45, What = "Out" },
	BothHands = { Seconds = 0.8, Reach = 45 },
	Sweep = { Seconds = 1.6, Reach = 60, Leaves = 1, Most = 2 },
	HandsBroken = { Seconds = 0.6, Reach = 45, What = "Out" },
	FallsBack = { Seconds = 0.5, Reach = 45, What = "In", Leaves = 0.6 },
	SinksAway = { Seconds = 3, Reach = 45, What = "In" },
	HammerHit = { Seconds = 0.5, Reach = 45, What = "In" },
	SlamHit = { Seconds = 0.5, Reach = 45, What = "In" },
	-- (The two whose hands are loose.)
	HandDives = { Seconds = 0.5, Reach = 14, What = "In" },
	HandSinks = { Seconds = 0.8, Reach = 20, What = "In" },
	HandUp = { Seconds = 0.5, Reach = 14, What = "Out" },
	-- (These come on their own way as the hand goes in: not above them.)
	RipComes = { Seconds = 0, Reach = 500, What = "In", Leaves = 1, Most = 2, Before = 1.2 },
	FingersGrow = { Seconds = 0.3, Reach = 500, What = "In", Leaves = 1, Most = 2, Before = 0.45 },
	FistBursts = { Seconds = 0.5, Reach = 14 },
	-- (Both hands.)
	ClapOut = { Seconds = 0.6, Reach = 80, What = "Out" },
	CoreOut = { Seconds = 0.6, Reach = 30 },
	HandsOut = { Seconds = 0.9, Reach = 45, What = "Out" },
	PiecesCaught = { Seconds = 0.5, Reach = 45, What = "Out", Leaves = 0.6 },
	RimTorn = { Seconds = 0.6, Reach = 80, Leaves = 0.7, IsOnce = true, Before = 0.55 },
	CoreBursts = { Seconds = 0.9, Reach = 60, Before = 0.7 },
	BurstsApart = { Seconds = 0.4, Reach = 60, Before = 0.7 },
	EndBursts = { Seconds = 0.4, Reach = 60, Before = 0.7 },
	Reforms = { Seconds = 1.4, Reach = 45, What = "Out", Leaves = 0.6, IsOnce = true },
	CoreFalls = { Seconds = 0.5, Reach = 40, Leaves = 0.6 },
	TakenUnder = { Seconds = 2, Reach = 45, What = "In" },
	EndHandsFall = { Seconds = 0.5, Reach = 45, What = "In", Leaves = 0.6 },
	EndPiecesFall = { Seconds = 0.5, Reach = 45, What = "In", Leaves = 0.6 },
	EndSplash = { Seconds = 0.73, Reach = 30 },
	FloodBlow = { Seconds = 0.8, Reach = 45 },
	-- (The breath before the shot.)
	RayShot = { Seconds = 0.2, Reach = 500, Before = 0.8 },
	-- (Its blow is the lava's own LavaClimbs.)
	LastPulls = { Seconds = 1, Reach = 45 },
}

local SLAM: { TCue } = {
	{ At = 1.85, Name = "SlamWind", Where = "HandR", IsFollowed = true },
	{ At = 1.85, Name = "SlamHit", Where = "Blow" },
	{ At = 1.85, Name = "CrackRuns", Where = "Middle" },
	{ At = 2.5, Name = "SlamFree", Where = "HandR" },
	{ At = 3.8, Name = "HandRests", Where = "HandR" },
}
local SWEEP: { TCue } = {
	{ At = 1.217, Name = "SweepWind", Where = "HandL", IsFollowed = true },
	{ At = 1.217, Name = "Sweep", Where = "HandL", IsFollowed = true },
	{ At = 2.55, Name = "ArmBack", Where = "HandL" },
	{ At = 3.35, Name = "HandRests", Where = "HandL" },
}
local SPEAR: { TCue } = {
	{ At = 0.24, Name = "SpearGrab", Where = "Stone" },
	{ At = 1.05, Name = "SpearSnap", Where = "Stone" },
	{ At = 1.867, Name = "SpearThrow", Where = "Spear", IsFollowed = true },
	{ At = 2.56, Name = "CrystalGrows", Where = "Stone" },
}

-- A turn's cues by its own clip's beats, Hand1 on: each step of it, an arm between two.
local function turns(clips: { [string]: { TCue } }, marks: { [string]: { [string]: number } })
	for clip, beats in marks do
		if string.sub(clip, 1, 4) ~= "Turn" then continue end
		local isLeft = string.sub(clip, 5, 5) == "L"
		local cues: { TCue } = {}
		local index = 1
		while beats[`Hand{index}`] do
			local at, next = beats[`Hand{index}`], beats[`Hand{index + 1}`]
			local hand = if isLeft == (index % 2 == 1) then "HandL" else "HandR"
			table.insert(cues, { At = at, Name = "HandRests", Where = hand })
			if next then table.insert(cues, { At = (at + next) / 2, Name = "ArmBack", Where = hand }) end
			index += 1
		end
		clips[clip] = cues
	end
end

local HAMMER: { TCue } = {
	{ At = 1.75, Name = "HammerWind", Where = "HandR", IsFollowed = true },
	{ At = 1.75, Name = "HammerHit", Where = "Blow" },
	{ At = 1.76, Name = "CracksCross", Where = "Cross" },
	{ At = 2, Name = "Well", Where = "Cross" },
	{ At = 2.16, Name = "HammerFree", Where = "HandR" },
	{ At = 3.18, Name = "HandRests", Where = "HandR" },
}
local PRISMS: { TCue } = {
	{ At = 0, Name = "ArmBack", Where = "HandL" },
	{ At = 0.95, Name = "PrismSnap", Where = "FanC" },
	{ At = 1.55, Name = "PrismThrow", Where = "HandL" },
	{ At = 2.2, Name = "FanRegrows", Where = "Chest" },
	-- The first of them lands on this.
	{ At = 2.5, Name = "PrismsFall", Where = "Chest" },
	{ At = 2.84, Name = "HandRests", Where = "HandL" },
}
local RAY: { TCue } = {
	{ At = 0.3, Name = "RibsOpen", Where = "Heart" },
	{ At = 2.95, Name = "RayCharge", Where = "Heart" },
	{ At = 2.95, Name = "RayFire", Where = "Heart" },
	{ At = 4.72, Name = "RibsShut", Where = "Heart" },
}
-- His feet are under the lava: his hands go round the edge, heard at every second step.
local function lighthouse(beats: { [string]: number }): { TCue }
	local cues: { TCue } = {
		{ At = 0.3, Name = "RibsOpen", Where = "Heart" },
		{ At = 2.8, Name = "RayCharge", Where = "Heart" },
		{ At = 2.8, Name = "LightRound", Where = "Heart", To = 11.52, Out = 0.12 },
		{ At = 11.52, Name = "RibsShut", Where = "Heart" },
	}
	local index = 2
	while beats[`Step{index}`] do
		local hand = if index % 4 == 2 then "HandL" else "HandR"
		table.insert(cues, { At = beats[`Step{index}`], Name = "HandRests", Where = hand, Volume = 0.7 })
		index += 2
	end
	return cues
end

-- It climbs for 7.5 s, to Release's blow: over the change of clip, let go of only when he is broken off. What is weak in him beats harder each second.
local OVERLOAD: { TCue } = {
	{ At = 0, Name = "OverloadClimbs", Where = "Heart", IsHeld = true, Into = { "Release" } },
	{ At = 0, Name = "PrismsLight", Where = "Heart", Volume = 0.79 },
}
for beat = 1, 7 do
	table.insert(OVERLOAD, { At = beat - 0.7, Name = `WeakPulse{beat}`, Where = "Weak" })
end

-- ============================== The two whose hands are loose ==============================

local COLLAPSE: { TCue } = {
	{ At = 0.05, Name = "DriftsApart", Where = "Heart" },
	{ At = 4.7, Name = "PullsIn", Where = "Heart" },
	{ At = 4.7, Name = "PiecesSlam", Where = "Heart" },
}
local LOCK: { TCue } = {
	{ At = 0.1, Name = "LockComes", Where = "Heart" },
	{ At = 1.2, Name = "HandsLock", Where = "Heart" },
	{ At = 9.2, Name = "LockPulls", Where = "Heart" },
	{ At = 9.2, Name = "LockBursts", Where = "Pool" },
}
local BARE: { TCue } = {
	{ At = 0.52, Name = "CoreFalls", Where = "Heart" },
	{ At = 1.3, Name = "CoreBare", Where = "Heart", To = 4.75, Out = 0.12 },
	{ At = 2.6, Name = "Slips", Where = "Heart" },
	{ At = 4.75, Name = "Reforms", Where = "Heart" },
	{ At = 5.9, Name = "EyesBack", Where = "HeadL" },
}
-- The strands that held him snap one after another, and home they come the heavier the
-- later (shatteredCore's PIECES and HOMES).
for _, one in
	{
		{ 0.04, "StrandSnaps", "UpperArmR" },
		{ 0.12, "StrandSnaps", "UpperArmL" },
		{ 0.22, "StrandSnaps", "ShoulderL" },
		{ 0.3, "StrandSnaps", "HeadR" },
		-- (These two over the first of CoreFalls.)
		{ 0.39, "StrandSnaps", "Spine", 0.63 },
		{ 0.47, "StrandSnaps", "HeadL", 0.63 },
		{ 5.13, "StoneHome2", "ChestL", 0.7 },
		{ 5.33, "StoneHome3", "ShoulderL", 0.7 },
		{ 5.42, "StoneHome4", "UpperArmR", 0.7 },
		{ 5.5, "StoneHome5", "Jaw", 0.7 },
		{ 5.65, "StoneHome6", "HeadL", 0.7 },
	} :: { { any } }
do
	table.insert(BARE, { At = one[1], Name = one[2], Where = one[3], Volume = one[4] })
end
type TKnock = { At: number, Where: string, Volume: number }
-- BARE as one of the two falls: where his stones meet (the clip's own meetings, by its drawn stones), and when his teeth do.
local function bare(knocks: { TKnock }, teeth: { number }): { TCue }
	local cues = table.clone(BARE)
	for _, one in knocks do
		table.insert(cues, { At = one.At, Name = "StonesKnock", Where = one.Where, Volume = one.Volume })
	end
	for _, at in teeth do
		table.insert(cues, { At = at, Name = "JawClaps", Where = "Jaw" })
	end
	return cues
end
local KNOCKS: { TKnock } = {
	{ At = 0.75, Where = "UpperArmR", Volume = 0.88 },
	{ At = 0.85, Where = "ChestR", Volume = 0.76 },
	{ At = 1.02, Where = "ShoulderR", Volume = 1.26 },
	{ At = 1.1, Where = "Spine", Volume = 0.88 },
	{ At = 1.19, Where = "CrownR", Volume = 1.26 },
	{ At = 1.36, Where = "HeadR", Volume = 1.26 },
	{ At = 1.45, Where = "HeadL", Volume = 1.13 },
}
local CORE_KNOCKS: { TKnock } = {
	{ At = 0.88, Where = "ChestL", Volume = 0.88 },
	{ At = 1.02, Where = "ShoulderR", Volume = 1.26 },
	{ At = 1.1, Where = "Spine", Volume = 0.88 },
	{ At = 1.19, Where = "CrownR", Volume = 1.26 },
	{ At = 1.26, Where = "ChestR", Volume = 0.76 },
	{ At = 1.35, Where = "HeadL", Volume = 1.26 },
	{ At = 1.45, Where = "Jaw", Volume = 1.13 },
}
local FIST: { TCue } = {
	{ At = 1.25, Name = "FistRises", Where = "Mark" },
	{ At = 1.25, Name = "FistBursts", Where = "Mark" },
	{ At = 3.35, Name = "HandSinks", Where = "Mark" },
}
local HANDS: { [string]: { TCue } } = {
	HuntIn = {
		{ At = 0.62, Name = "HandDives", Where = "Palm" },
		{
			At = 0.65,
			Name = "WakeBody",
			Where = "Palm",
			Loop = 7.6,
			IsFollowed = true,
			IsHeld = true,
			Into = { "Wake" },
			Then = "WakeStops",
			Out = 0.12,
		},
	},
	-- One that goes on from under the floor never dived.
	Wake = {
		{
			At = 0,
			Name = "WakeBody",
			Where = "Palm",
			Loop = 7.6,
			IsFollowed = true,
			IsHeld = true,
			Then = "WakeStops",
			Out = 0.12,
		},
	},
	HuntFist = FIST,
	SmallFist = FIST,
	HandUp = { { At = 0.17, Name = "HandUp", Where = "Palm" } },
	-- Both hands are in it: the left one says it.
	Clap = {
		{ At = 0.63, Name = "ClapOut", Where = "Palm" },
		{ At = 1.35, Name = "ClapComes", Where = "Mark" },
		{ At = 1.35, Name = "ClapMeets1", Where = "Mark" },
		{ At = 2.9, Name = "ClapAgain", Where = "Mark" },
		{ At = 2.9, Name = "ClapMeets2", Where = "Mark" },
		{ At = 3.9, Name = "HandSinks", Where = "Mark" },
	},
	Cage = {
		{ At = 0.45, Name = "FingersGrow", Where = "Mark" },
		{ At = 3.2, Name = "CageCloses", Where = "Mark", IsHeld = true, Out = 0.12 },
		{ At = 3.2, Name = "CageShuts", Where = "Mark" },
		{ At = 4.4, Name = "HandSinks", Where = "Mark" },
	},
	CageBreak = {
		{ At = 0.05, Name = "FingerBreaks", Where = "Palm" },
		{ At = 0.4, Name = "HandSinks", Where = "Palm" },
	},
	Rip = {
		{ At = 1.2, Name = "RipComes", Where = "Mark" },
		{ At = 1.2, Name = "FloorTorn", Where = "Torn" },
		-- On platforms nothing is torn: his claws go through one of them.
		{ At = 1.2, Name = "ClawsDrag", Where = "Drag", Volume = 0.71, IsSeen = true },
	},
	-- Let go of as the last of them is thrown (GiantShattered).
	RipHold = {
		{
			At = 0,
			Name = "SlabsHang",
			Where = "Palm",
			IsFollowed = true,
			IsHeld = true,
			Into = { "RipHold", "RipDrop" },
			Out = 0.3,
		},
	},
	HandHurt = { { At = 0, Name = "HandHurt", Where = "Palm" } },
	HandBreak = { { At = 0.05, Name = "HandBreaks", Where = "Palm" } },
	HandMend = { { At = 0.2, Name = "HandMends", Where = "Palm" } },
	RayHold = {
		{ At = 0.47, Name = "HandRears", Where = "Palm", IsFollowed = true },
		{ At = 1.2, Name = "PrismDrawn", Where = "Palm" },
		{ At = 1.23, Name = "CrystalPlanted", Where = "Palm" },
		-- His light is there 0.17 before the clip's own beat: it climbs into that, strikes, and burns for as long as it is there.
		{ At = 2.83, Name = "RayCharge", Where = "Palm", IsHeld = true, Out = 0.08 },
		{ At = 2.83, Name = "RayShot", Where = "Palm" },
		{ At = 2.85, Name = "RayBurns", Where = "Palm", To = 9, Out = 0.08, Dies = "RayDies" },
		-- Only where his light ran out by itself: a hand broken off is in another clip by then.
		{ At = 9.26, Name = "FallsForward", Where = "Middle" },
	},
}
local HANDS_GAP: { [string]: number } = {
	HandSinks = 0.12,
	HandHurt = 0.35,
	SlabFalls = 0.2,
	SlabLands = 0.1,
	Well = 0.12,
	LavaCools = 0.3,
	-- (The takes stand 0.08 apart, a frame less where it is late.)
	StrandSnaps = 0.06,
	StonesKnock = 0.06,
	StonesLand = 0.12,
	EyesBack = 0.3,
	JawClaps = 0.3,
}
local HANDS_SIDED: { [string]: true } = {
	HandDives = true,
	WakeBody = true,
	WakeStops = true,
	FistRises = true,
	FistBursts = true,
	HandSinks = true,
	HandUp = true,
	HandMends = true,
}
local HANDS_AT_ONCE: { [string]: number } = { StrandSnaps = 3, StonesKnock = 4, StonesLand = 3 }
-- Lava in the hole a fist or a slab leaves, and under who stands beside one.
local HANDS_LENT: { [string]: string } = {
	Well = "Bosses.CrystalGiant",
	LavaCools = "Bosses.CrystalGiant",
	BurstTold = "Deep",
	HandRests = "Bosses.CrystalGiant",
}
-- His brother's as well: the hands are the same ones, and the eyes.
local CORE_LENT = table.clone(HANDS_LENT)
for _, name in
	{
		"HandsOut",
		"EyesBack",
		"JawClaps",
		"Strains",
		"StrandSnaps",
		"StonesKnock",
		"StoneHome2",
		"StoneHome3",
		"StoneHome4",
		"StoneHome5",
		"StoneHome6",
		"LockComes",
		"ClawsDrag",
		"SlabsHang",
	}
do
	CORE_LENT[name] = "Bosses.ShatteredGiant"
end

local giantCues: { [string]: TGiant } = {
	Crystal = {
		Group = "Bosses.CrystalGiant",
		Build = {
			SomethingUnder = 0.83,
			Hauls = 1.6,
			BothArmsUp = 0.82,
			SlamWind = 1.62,
			SweepWind = 1.18,
			SpearSnap = 0.24,
			SpearThrow = 0.3,
			CirclesUnder = 1.17,
			Clutch = 0.55,
			LightDrawn = 1.05,
			BreathesIn = 1.16,
			EyeLights1 = 0.08,
			EyeLights2 = 0.08,
			JawClaps = 0.16,
		},
		Gap = { HandRests = 0.12, Well = 0.12, LavaCools = 0.3, JawClaps = 0.3, JawSnaps = 0.3 },
		Tells = TELLS,
		Dry = { Death = { { 1, 6.5 } } },
		Clips = {
			Rise = {
				{ At = 1.22, Name = "SomethingUnder", Where = "Pool" },
				{ At = 1.22, Name = "ComesOut1", Where = "HandL" },
				{ At = 2.36, Name = "HandDown1", Where = "HandL" },
				{ At = 2.68, Name = "ComesOut2", Where = "HandR" },
				{ At = 4.06, Name = "HandDown2", Where = "HandR" },
				{ At = 5.62, Name = "Hauls", Where = "Chest" },
				{ At = 5.62, Name = "BreaksFree", Where = "Chest" },
				{ At = 6.02, Name = "JawWorks", Where = "Head" },
				{ At = 7.16, Name = "EyeLights1", Where = "Head" },
				{ At = 7.39, Name = "EyeLights2", Where = "Head" },
				{ At = 7.82, Name = "HeartLights", Where = "Heart" },
				{ At = 9.2, Name = "BreathesIn", Where = "Head" },
				{ At = 9.35, Name = "BothArmsUp", Where = "Chest" },
				{ At = 9.35, Name = "BothHands", Where = "Chest" },
				{ At = 9.43, Name = "RoarLong", Where = "Head", Volume = 0.71 },
				{ At = 9.43, Name = "RoarShakes", Where = "Chest" },
				{ At = 9.37, Name = "JawRoars", Where = "Head" },
				{ At = 12.36, Name = "BothHandsAgain", Where = "Chest" },
				{ At = 13.28, Name = "BreathesOut", Where = "Head" },
			},
			Slam = SLAM,
			SlamL = SLAM,
			SlamR = SLAM,
			Sweep = SWEEP,
			SweepIn = SWEEP,
			Spear = SPEAR,
			SpearL = SPEAR,
			SpearR = SPEAR,
			Under = {
				{ At = 0, Name = "GoesUnder", Where = "Pool" },
				{ At = 0.83, Name = "JawClaps", Where = "Head" },
			},
			Up = {
				{ At = 0.05, Name = "BurstsUp", Where = "Pool" },
				{ At = 0.95, Name = "JawClaps", Where = "Head" },
				{ At = 1.167, Name = "BothHandsUp", Where = "Chest" },
			},
			DrinkIn = { { At = 0.05, Name = "MouthDown", Where = "Head" } },
			Drink = {
				{ At = 0, Name = "PoolRises", Where = "Pool", Every = 6 },
				{ At = 0.26, Name = "Gulp", Where = "Head", Every = 1.5 },
			},
			Stagger = {
				{ At = 0.05, Name = "HandsBroken", Where = "Chest" },
				{ At = 0.6, Name = "JawClaps", Where = "Head" },
				{ At = 0.86, Name = "FallsBack", Where = "Chest" },
				{ At = 0.95, Name = "HeartBare", Where = "Heart", To = 4.1, Out = 0.1 },
				{ At = 2.35, Name = "Slips", Where = "Chest" },
				{ At = 4.08, Name = "GetsUp", Where = "Chest" },
			},
			-- giantScenes.Fall.Crystal's, by the clip's own clock.
			Death = {
				{ At = 0.42, Name = "Clutch", Where = "Chest" },
				-- His teeth meet at each blow.
				{ At = 0.1, Name = "JawSnaps", Where = "Head" },
				{ At = 1.08, Name = "JawSnaps", Where = "Head" },
				{ At = 1.76, Name = "JawSnaps", Where = "Head" },
				{ At = 2.36, Name = "JawSnaps", Where = "Head" },
				{ At = 2.84, Name = "JawSnaps", Where = "Head" },
				{ At = 1, Name = "DeathBurst1", Where = "Chest" },
				{ At = 1.7, Name = "DeathBurst2", Where = "Chest" },
				{ At = 2.3, Name = "DeathBurst3", Where = "Chest" },
				{ At = 2.8, Name = "DeathBurst4", Where = "Chest" },
				{ At = 1.05, Name = "CaveSheds", Where = "Chest" },
				{ At = 1.42, Name = "RayOut1", Where = "Heart" },
				{ At = 2.02, Name = "RayOut2", Where = "Heart" },
				{ At = 2.56, Name = "RayOut3", Where = "Heart" },
				{ At = 3.06, Name = "RayOut4", Where = "Heart" },
				{ At = 3.18, Name = "RayOut5", Where = "Heart" },
				-- All the light runs to him; then nothing of his is heard till it opens him.
				{ At = 4.25, Name = "LightDrawn", Where = "Heart", Volume = 0.79 },
				{ At = 4.6, Name = "LastBurst", Where = "Heart" },
				{ At = 5.43, Name = "Topples", Where = "Chest", Volume = 0.71 },
				{ At = 6.6, Name = "ComesDown", Where = "Chest" },
				-- The platforms under him, as they go over.
				{ At = 6.8, Name = "PlatformsBreak1", Where = "Chest", Volume = 0.63 },
				{ At = 7.05, Name = "PlatformsBreak2", Where = "Chest", Volume = 0.63 },
				-- From past the hand on the rock it opens with: his breath as he lifts his face, and what goes out in it under his second eye.
				{ At = 7.97, Name = "LastLook", Where = "Head", From = 0.3 },
				{ At = 8.45, Name = "EyeOut1", Where = "Head" },
				{ At = 9.05, Name = "EyeOut2", Where = "Head" },
				{ At = 8.56, Name = "JawLast", Where = "Head" },
				{ At = 9.75, Name = "SinksAway", Where = "Pool" },
				{ At = 11.2, Name = "FingerSlips1", Where = "HandR" },
				{ At = 11.45, Name = "FingerSlips2", Where = "HandR" },
				{ At = 11.7, Name = "FingerSlips3", Where = "HandR" },
				{ At = 15.6, Name = "UnderCrust", Where = "Pool" },
				{ At = 15.88, Name = "Rings", Where = "Pool" },
			},
		},
	},
	Molten = {
		Group = "Bosses.MoltenGiant",
		Build = {
			BreaksFree = 0.4,
			HammerWind = 1.5,
			PrismSnap = 0.4,
			PrismThrow = 0.2,
			RayCharge = 2.6,
			-- A ray runs out this long before it burns (deepRay.RUN), and is heard from there.
			RayFire = 0.2,
			OverloadFires = 0.2,
			LightRound = 0.2,
			FistsUp = 1.9,
			FistsUpAgain = 1.5,
			LightBack = 0.1,
			CirclesUnder = 1.31,
			BothArmsUp = 0.92,
			HammerHauls = 0.8,
			HandGrips = 1.08,
			PrismsFall = 0.62,
			EyeLights1 = 0.08,
			EyeLights2 = 0.08,
			JawClaps = 0.16,
		},
		Gap = {
			PrismLands = 0.1,
			PrismBreaks = 0.1,
			LightOnPrism = 0.1,
			JawClaps = 0.3,
			HandRests = 0.12,
			Well = 0.12,
			LavaCools = 0.3,
		},
		Volume = { LightOnPrism = 0.8 },
		Tells = TELLS,
		Dry = { Rise = { { 3.9, 5.45 }, { 9.6, 10.7 } }, Death = { { 1.25, 1.8 }, { 2, 2.6 }, { 2.95, 3.6 } } },
		Clips = {
			Rise = {
				{ At = 1.75, Name = "CirclesUnder", Where = "Pool" },
				{ At = 1.75, Name = "FanCircles", Where = "FanC", IsFollowed = true },
				{ At = 5.45, Name = "BreaksFree", Where = "Chest" },
				{ At = 5.9, Name = "HandDown2", Where = "HandR" },
				{ At = 7.22, Name = "FanOpens", Where = "FanC" },
				{ At = 8.4, Name = "ClawsDown", Where = "HandL" },
				{ At = 9.68, Name = "HammerHauls", Where = "HandR", IsFollowed = true },
				{ At = 10.6, Name = "BothArmsUp", Where = "Chest" },
				{ At = 10.6, Name = "HammerHit", Where = "HandR" },
				{ At = 6.75, Name = "JawClaps", Where = "Head" },
				{ At = 11.05, Name = "JawWorks", Where = "Head" },
				{ At = 11.98, Name = "EyeLights1", Where = "Head" },
				{ At = 12.15, Name = "EyeLights2", Where = "Head" },
				{ At = 13.85, Name = "RibsOpen", Where = "Heart" },
				{ At = 14, Name = "RoarLong", Where = "Head" },
				{ At = 13.98, Name = "JawRoars", Where = "Head" },
				{ At = 16.8, Name = "RibsShut", Where = "Heart" },
				{ At = 17.3, Name = "BreathesOut", Where = "Head" },
			},
			Hammer = HAMMER,
			HammerL = HAMMER,
			HammerR = HAMMER,
			Prisms = PRISMS,
			Prisms4 = PRISMS,
			Prisms5 = PRISMS,
			Ray = RAY,
			RayL = RAY,
			RayR = RAY,
			LighthouseL = lighthouse(moltenMarks.LighthouseL),
			LighthouseR = lighthouse(moltenMarks.LighthouseR),
			Meltdown = {
				{ At = 2.1, Name = "FistsUp", Where = "Chest" },
				{ At = 2.1, Name = "FistsDown1", Where = "Chest" },
				{ At = 3.9, Name = "FistsUpAgain", Where = "Chest" },
				{ At = 3.9, Name = "FistsDown2", Where = "Chest" },
				{ At = 5.7, Name = "FistsUpAgain", Where = "Chest" },
				{ At = 5.7, Name = "FistsDown3", Where = "Chest" },
				{ At = 6.84, Name = "HandRests", Where = "HandL" },
				{ At = 6.98, Name = "HandRests", Where = "HandR" },
			},
			OverloadIn = { { At = 0, Name = "OverloadTakes", Where = "Heart" } },
			Overload = OVERLOAD,
			Release = {
				-- The breath held as his light goes dark, and the shot.
				{ At = 0.18, Name = "OverloadClimbs", Where = "Heart", Stops = true, Out = 0.05 },
				{ At = 0.5, Name = "OverloadFires", Where = "Heart" },
				{ At = 2.34, Name = "RibsShut", Where = "Heart" },
			},
			Stagger = {
				{ At = 0.25, Name = "LightBack", Where = "Heart" },
				{ At = 0.62, Name = "FallsHanging", Where = "Chest" },
				{ At = 1.05, Name = "HeartBare", Where = "Heart", To = 4.1, Out = 0.12 },
				{ At = 2.3, Name = "Slips", Where = "Chest" },
				{ At = 4.08, Name = "GetsUp", Where = "Chest" },
			},
			Death = {
				{ At = 0.07, Name = "Clutch", Where = "Chest" },
				-- His hand is thrown off his core, comes back and holds the light in till it bursts again.
				{ At = 0.7, Name = "HandSlips", Where = "HandL" },
				{ At = 2.15, Name = "HandGrips", Where = "HandL", IsFollowed = true },
				{ At = 1.65, Name = "JawClaps", Where = "Head", Volume = 0.8 },
				{ At = 2.4, Name = "JawClaps", Where = "Head", Volume = 0.8 },
				{ At = 1.4, Name = "DeathBurst2", Where = "Chest" },
				{ At = 1.42, Name = "BladeFalls", Where = "FanE" },
				{ At = 2.15, Name = "DeathBurst3", Where = "Chest" },
				{ At = 2.18, Name = "BladeFalls", Where = "FanA" },
				{ At = 3.45, Name = "LightColumn", Where = "Heart" },
				{ At = 3.92, Name = "BladeFalls", Where = "FanD" },
				{ At = 4.48, Name = "BladeFalls", Where = "FanB" },
				{ At = 5.25, Name = "LightDies", Where = "Heart" },
				{ At = 5.92, Name = "FallsDead", Where = "Chest" },
				{ At = 7, Name = "LastLook", Where = "Head", To = 8.3 },
				{ At = 8.3, Name = "EyeOut1", Where = "Head" },
				{ At = 9, Name = "EyeOut2", Where = "Head" },
				{ At = 10.3, Name = "SinksAway", Where = "Pool" },
				{ At = 17.4, Name = "UnderCrust", Where = "Pool" },
			},
		},
	},
	Shattered = {
		Group = "Bosses.ShatteredGiant",
		Build = {
			ChestShuts = 0.25,
			Strains = 1.2,
			HandDives = 0.6,
			FistRises = 1.25,
			ClapComes = 1.3,
			ClapAgain = 1.3,
			CageCloses = 2.2,
			RipComes = 1.15,
			SlabFalls = 0.95,
			PullsIn = 3.3,
			HandsLock = 0.55,
			LockPulls = 8,
			BurstTold = 1.3,
			SkullShuts = 0.72,
			ShutsWhole = 0.42,
			EyeLights1 = 0.08,
			EyeLights2 = 0.08,
			EyesBack = 0.08,
			JawClaps = 0.16,
		},
		Dry = { Rise = { { 5.55, 21 } } },
		Gap = HANDS_GAP,
		AtOnce = HANDS_AT_ONCE,
		Sided = HANDS_SIDED,
		Tells = TELLS,
		Lent = HANDS_LENT,
		Clips = {
			Rise = {
				{ At = 1.1, Name = "CoreOut", Where = "Pool" },
				{ At = 3, Name = "HandsOut", Where = "Pool" },
				{ At = 4.2, Name = "PiecesCaught", Where = "Heart" },
				{ At = 6.7, Name = "ChestShuts", Where = "Heart" },
				{ At = 8.6, Name = "EyeLights1", Where = "HeadL" },
				{ At = 8.85, Name = "EyeLights2", Where = "HeadR" },
				{ At = 9.88, Name = "JawBreath", Where = "Jaw" },
				{ At = 4.5, Name = "StonesCircle", Where = "Heart" },
				{ At = 5.5, Name = "StoneHome1", Where = "Waist" },
				{ At = 5.92, Name = "StoneHome2", Where = "Spine" },
				{ At = 7.38, Name = "StoneHome4", Where = "UpperArmR" },
				{ At = 7.58, Name = "StoneHome5", Where = "Jaw" },
				{ At = 7.8, Name = "StoneHome6", Where = "HeadL" },
				-- All of him one body, in a white flash.
				{ At = 8.1, Name = "BodyShuts", Where = "Heart" },
				{ At = 8.2, Name = "SkullSlips", Where = "HeadR" },
				{ At = 9.52, Name = "SkullShuts", Where = "HeadR" },
				{ At = 9.68, Name = "BreathIn", Where = "HeadL", Volume = 0.63, To = 10.1, Out = 0.1 },
				{ At = 11.3, Name = "Strains", Where = "Heart" },
				{ At = 11.4, Name = "BurstsApart", Where = "Heart" },
				{ At = 11.45, Name = "JawRoars", Where = "Jaw" },
				{ At = 11.5, Name = "RoarLong", Where = "HeadL" },
				-- All of him shuts at once, and hangs in the light again.
				{ At = 14.5, Name = "ShutsWhole", Where = "Heart", Volume = 0.79 },
				{ At = 15.15, Name = "DriftsApart", Where = "Heart" },
			},
			SendL = {
				{ At = 0, Name = "HandSent", Where = "PalmL" },
				{ At = 3.21, Name = "JawClaps", Where = "Jaw", Volume = 0.8 },
			},
			SendR = {
				{ At = 0, Name = "HandSent", Where = "PalmR" },
				{ At = 3.21, Name = "JawClaps", Where = "Jaw", Volume = 0.8 },
			},
			Collapse = COLLAPSE,
			Lock = LOCK,
			Bare = bare(KNOCKS, { 4.63 }),
			Death = {
				{ At = 0.1, Name = "LetsGo", Where = "Heart" },
				-- It beats, each knock a stone of him that cracks round it; a hand slapped on it; it goes on under the hand; and the other.
				{ At = 1.02, Name = "HandCracks1", Where = "Heart", Volume = 0.6 },
				{ At = 1.4, Name = "HandCracks2", Where = "Heart", Volume = 0.8 },
				{ At = 1.78, Name = "ClapMeets1", Where = "Heart" },
				{ At = 2.16, Name = "HandHurt", Where = "Heart" },
				{ At = 2.5, Name = "HandCracks1", Where = "Heart" },
				{ At = 2.85, Name = "ClapMeets2", Where = "Heart" },
				-- It does not hold.
				{ At = 3.5, Name = "Strains", Where = "Heart" },
				{ At = 3.5, Name = "HandBreaks", Where = "Heart" },
				{ At = 3.5, Name = "PieceDrops1", Where = "Heart" },
				{ At = 4.18, Name = "PieceDrops2", Where = "Heart" },
				{ At = 4.7, Name = "PieceDrops3", Where = "Heart" },
				{ At = 4.7, Name = "CoreCaught", Where = "Heart" },
				{ At = 5.6, Name = "BurstsApart", Where = "Heart" },
				{ At = 6.05, Name = "DriftsApart", Where = "Heart" },
				-- What is left of him comes down into it.
				{ At = 7.8, Name = "TakenUnder", Where = "Pool" },
				{ At = 7.46, Name = "StonesLand", Where = "Pool", Volume = 0.5 },
				{ At = 7.66, Name = "StonesLand", Where = "Pool", Volume = 0.7 },
				{ At = 6.57, Name = "JawClaps", Where = "Jaw" },
				{ At = 7.84, Name = "SkullLands", Where = "HeadL", Volume = 0.63 },
				{ At = 8, Name = "StonesLand", Where = "Pool", Volume = 0.6 },
				-- His last hand hauls itself up, and its palm, on the floor; then the last eye.
				{ At = 8.81, Name = "HandHauls", Where = "PalmL", IsFollowed = true },
				{ At = 11.38, Name = "HandRests", Where = "PalmL" },
				{ At = 11.95, Name = "EyeOut1", Where = "HeadL" },
			},
		},
		Hands = HANDS,
	},
	Core = {
		Group = "Bosses.TheCore",
		Build = {
			HandDives = 0.63,
			FistRises = 1.31,
			ClapComes = 1.37,
			ClapAgain = 1.37,
			CageCloses = 2.31,
			RipComes = 1.21,
			SlabFalls = 1,
			PullsIn = 3.47,
			HandsLock = 0.58,
			Strains = 1.2,
			LockPulls = 8.4,
			BurstTold = 1.3,
			PoolSucked = 2.2,
			PieceSlips = 0.5,
			PrismDrawn = 0.9,
			RayCharge = 1.95,
			HandRears = 0.47,
			FallsForward = 0.26,
			DomeSwells = 0.85,
			WheelRaces = 1.9,
			JawHome = 0.45,
			FloodPulls = 1.6,
			LastPulls = 2.84,
			EyeLights1 = 0.08,
			EyeLights2 = 0.08,
			EyesLast = 0.08,
			EyesBack = 0.08,
			JawClaps = 0.16,
			JawSeats = 0.6,
			EndHandsFall = 0.5,
			EndGathers = 2.6,
			EndDraws = 2.2,
		},
		Gap = HANDS_GAP,
		AtOnce = HANDS_AT_ONCE,
		Sided = HANDS_SIDED,
		Tells = TELLS,
		Lent = CORE_LENT,
		Volume = { FloodBlow = 0.71 },
		Dry = { Rise = { { 10.05, 13.85 } }, Death = { { 2.4, 3.4 } } },
		Clips = {
			Rise = {
				{ At = 0.3, Name = "LightRunsIn", Where = "Pool" },
				{ At = 0.97, Name = "StonesCircle", Where = "Pool" },
				{ At = 2.6, Name = "DomeSwells", Where = "Pool" },
				{ At = 2.6, Name = "PoolSucked", Where = "Pool" },
				{ At = 2.6, Name = "CoreBursts", Where = "Pool" },
				{ At = 2.75, Name = "WebsTorn", Where = "Pool" },
				{ At = 3.5, Name = "HandsOut", Where = "Pool" },
				{ At = 4.6, Name = "RimTorn", Where = "Pool" },
				{ At = 5.6, Name = "WheelTurns", Where = "Heart" },
				{ At = 7.03, Name = "JawSeats", Where = "Jaw" },
				{ At = 7.74, Name = "EyeLights1", Where = "HeadL" },
				{ At = 7.99, Name = "EyeLights2", Where = "HeadR" },
				{ At = 10, Name = "Strains", Where = "Heart" },
				-- (It ends as he comes down.)
				{ At = 10.15, Name = "RoarLong", Where = "HeadL" },
				{ At = 10.17, Name = "JawRoars", Where = "Jaw" },
				{ At = 13.2, Name = "WheelRaces", Where = "Heart" },
				-- All of him, and both hands, on the floor.
				{ At = 13.22, Name = "Slam", Where = "Pool" },
			},
			SendL = { { At = 0, Name = "HandSent", Where = "PalmL" } },
			SendR = { { At = 0, Name = "HandSent", Where = "PalmR" } },
			CoreCollapse = COLLAPSE,
			Lock = LOCK,
			CoreBare = bare(CORE_KNOCKS, { 4, 5.68 }),
			-- His ending: his lava runs back with it, so the tide's own fall is not heard over this one's.
			Death = {
				{ At = 0.05, Name = "EndStops", Where = "Heart" },
				{ At = 1.13, Name = "EndHandsFall", Where = "Pool" },
				{ At = 2.35, Name = "HeadLeaps", Where = "HeadL" },
				{ At = 4.8, Name = "JawHome", Where = "Jaw" },
				{ At = 5, Name = "EndGathers", Where = "Heart" },
				{ At = 5.55, Name = "EndLooks", Where = "HeadL" },
				{ At = 5.61, Name = "EyesLast", Where = "HeadL" },
				{ At = 8.2, Name = "EndDraws", Where = "Heart" },
				{ At = 8.8, Name = "EndBursts", Where = "Heart" },
				{ At = 9.55, Name = "EndPiecesFall", Where = "Pool", IsHeld = true },
				{ At = 10.55, Name = "EndPiecesFall", Where = "Pool", Stops = true, Out = 0.5 },
				-- (These two, the second with its drop, and LastLight have the scene's own slow time in them.)
				{ At = 9.1, Name = "JawPasses", Where = "Jaw", IsFollowed = true },
				{ At = 10.05, Name = "CoreFails", Where = "Heart", IsFollowed = true },
				{ At = 11, Name = "LavaEbbs", Where = "Pool" },
				{ At = 11.55, Name = "LastLight", Where = "Heart", Volume = 0.56 },
				{ At = 12.6, Name = "EndBeat1", Where = "Heart" },
				{ At = 13.5, Name = "EndBeat2", Where = "Heart" },
				{ At = 14.3, Name = "EndGoesOut", Where = "Heart" },
				-- (As the lava is seen to jump; under the fall before it.)
				{ At = 15.37, Name = "EndSplash", Where = "Pool", Volume = 0.6 },
				{ At = 16.8, Name = "EndNight", Where = "Pool" },
			},
		},
		Hands = HANDS,
	},
}
turns(giantCues.Crystal.Clips, coreGiantMarks :: any)
turns(giantCues.Molten.Clips, moltenMarks :: any)

return giantCues
