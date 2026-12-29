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
	-- Again each so many seconds, while the clip loops.
	Every: number?,
	-- Heard at that place as it moves.
	IsFollowed: boolean?,
	-- Let go of at this second of the clip, over Out: or as the next clip begins.
	To: number?,
	Out: number?,
	-- Let go of as its lane's next clip begins, but for a clip `Into`, which goes on with it.
	IsHeld: boolean?,
	Into: string?,
	-- What is heard there as the next clip lets go of it, but for one that breaks the hand.
	Then: string?,
	-- Of its own Volume.
	Volume: number?,
}
export type TGiant = {
	Group: string,
	-- Seconds a cue plays before its beat, as baked; started part way in with less time than that.
	Build: { [string]: number },
	-- The least time between two of one.
	Gap: { [string]: number },
	-- Of its own Volume, for one no clip has.
	Volume: { [string]: number }?,
	-- Another group's, by a cue's name.
	Lent: { [string]: string }?,
	Clips: { [string]: { TCue } },
	-- His hands' own clips, where they have some: Where a bone of that hand, or "Mark", its clip's root.
	Hands: { [string]: { TCue } }?,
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

-- ============================== The two whose hands are loose ==============================

local COLLAPSE: { TCue } = {
	{ At = 0.05, Name = "DriftsApart", Where = "Heart" },
	{ At = 4.7, Name = "PullsIn", Where = "Heart" },
	{ At = 4.7, Name = "PiecesSlam", Where = "Heart" },
}
local LOCK: { TCue } = {
	{ At = 1.2, Name = "HandsLock", Where = "Heart" },
	{ At = 9.2, Name = "LockPulls", Where = "Heart" },
	{ At = 9.2, Name = "LockBursts", Where = "Pool" },
}
local BARE: { TCue } = {
	{ At = 0.05, Name = "CoreFalls", Where = "Heart" },
	{ At = 0.75, Name = "CoreBare", Where = "Heart", To = 4.75, Out = 0.12 },
	{ At = 2.6, Name = "Slips", Where = "Heart" },
	{ At = 4.75, Name = "Reforms", Where = "Heart" },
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
			IsFollowed = true,
			IsHeld = true,
			Into = "Wake",
			Then = "WakeStops",
			Out = 0.12,
		},
	},
	-- One that goes on from under the floor never dived.
	Wake = {
		{ At = 0, Name = "WakeBody", Where = "Palm", IsFollowed = true, IsHeld = true, Then = "WakeStops", Out = 0.12 },
	},
	HuntFist = FIST,
	SmallFist = FIST,
	HandUp = { { At = 0.17, Name = "HandUp", Where = "Palm" } },
	-- Both hands are in it: the left one says it.
	Clap = {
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
	},
	HandHurt = { { At = 0, Name = "HandHurt", Where = "Palm" } },
	HandBreak = { { At = 0.05, Name = "HandBreaks", Where = "Palm" } },
	HandMend = { { At = 0.2, Name = "HandMends", Where = "Palm" } },
	RayHold = {
		{ At = 1.2, Name = "PrismDrawn", Where = "Palm" },
		{ At = 3, Name = "TurnCharge", Where = "Palm", IsHeld = true, Out = 0.12 },
		{ At = 3, Name = "LightTurned", Where = "Palm", To = 9, Out = 0.12 },
	},
}
local HANDS_GAP: { [string]: number } = {
	HandSinks = 0.12,
	HandHurt = 0.35,
	SlabFalls = 0.2,
	SlabLands = 0.1,
	Well = 0.12,
	LavaCools = 0.3,
}
-- Lava in the hole a fist or a slab leaves, and under who stands beside one.
local HANDS_LENT: { [string]: string } = {
	Well = "Bosses.CrystalGiant",
	LavaCools = "Bosses.CrystalGiant",
	BurstTold = "Deep",
}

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
		},
		Gap = { HandRests = 0.12, Well = 0.12, LavaCools = 0.3 },
		Clips = {
			Rise = {
				{ At = 1.22, Name = "SomethingUnder", Where = "Pool" },
				{ At = 1.22, Name = "ComesOut1", Where = "HandL" },
				{ At = 2.36, Name = "HandDown1", Where = "HandL" },
				{ At = 2.68, Name = "ComesOut2", Where = "HandR" },
				{ At = 4.06, Name = "HandDown2", Where = "HandR" },
				{ At = 6.02, Name = "Hauls", Where = "Chest" },
				{ At = 6.02, Name = "BreaksFree", Where = "Chest" },
				{ At = 7.46, Name = "Eye1", Where = "Head" },
				{ At = 7.69, Name = "Eye2", Where = "Head" },
				{ At = 8.22, Name = "HeartLights", Where = "Heart" },
				{ At = 9.42, Name = "BothArmsUp", Where = "Chest" },
				{ At = 9.42, Name = "BothHands", Where = "Chest" },
				{ At = 9.5, Name = "Roar", Where = "Head" },
			},
			Slam = SLAM,
			SlamL = SLAM,
			SlamR = SLAM,
			Sweep = SWEEP,
			SweepIn = SWEEP,
			Spear = SPEAR,
			SpearL = SPEAR,
			SpearR = SPEAR,
			Under = { { At = 0, Name = "GoesUnder", Where = "Pool" } },
			Up = {
				{ At = 0.05, Name = "BurstsUp", Where = "Pool" },
				{ At = 1.167, Name = "BothHands", Where = "Chest" },
			},
			DrinkIn = { { At = 0.05, Name = "MouthDown", Where = "Head" } },
			Drink = {
				{ At = 0, Name = "PoolRises", Where = "Pool", Every = 6 },
				{ At = 0.26, Name = "Gulp", Where = "Head", Every = 1.5 },
			},
			Stagger = {
				{ At = 0.05, Name = "HandsBroken", Where = "Chest" },
				{ At = 0.86, Name = "FallsBack", Where = "Chest" },
				{ At = 0.95, Name = "HeartBare", Where = "Heart", To = 4.1, Out = 0.1 },
				{ At = 2.35, Name = "Slips", Where = "Chest" },
				{ At = 4.08, Name = "GetsUp", Where = "Chest" },
			},
			Death = {
				{ At = 0.07, Name = "Clutch", Where = "Chest" },
				{ At = 1.05, Name = "DeathBurst1", Where = "Chest" },
				{ At = 1.8, Name = "DeathBurst2", Where = "Chest" },
				{ At = 2.417, Name = "DeathBurst3", Where = "Chest" },
				{ At = 2.833, Name = "DeathBurst4", Where = "Chest" },
				{ At = 3.4, Name = "LastBurst", Where = "Heart" },
				{ At = 4.58, Name = "ComesDown", Where = "Chest" },
				{ At = 5.85, Name = "LastLook", Where = "Head" },
				{ At = 7.4, Name = "SinksAway", Where = "Pool" },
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
			FistsUp = 1.9,
			FistsUpAgain = 1.5,
			LightBack = 0.1,
			CirclesUnder = 1.31,
			BothArmsUp = 0.92,
		},
		Gap = {
			PrismLands = 0.1,
			PrismBreaks = 0.1,
			LightOnPrism = 0.1,
			HandRests = 0.12,
			Well = 0.12,
			LavaCools = 0.3,
		},
		Volume = { LightOnPrism = 0.8 },
		Clips = {
			Rise = {
				{ At = 1.75, Name = "CirclesUnder", Where = "Pool" },
				{ At = 1.75, Name = "FanCircles", Where = "FanC", IsFollowed = true },
				{ At = 5.45, Name = "BreaksFree", Where = "Chest" },
				{ At = 5.9, Name = "HandDown2", Where = "HandR" },
				{ At = 6.9, Name = "FanOpens", Where = "FanC" },
				{ At = 7.35, Name = "ClawsDown", Where = "HandL" },
				{ At = 8.733, Name = "BothArmsUp", Where = "Chest" },
				{ At = 8.733, Name = "HammerHit", Where = "HandR" },
				{ At = 9.75, Name = "RibsOpen", Where = "Heart" },
				{ At = 9.95, Name = "Roar", Where = "Head" },
				{ At = 11.75, Name = "RibsShut", Where = "Heart" },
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
			-- It climbs for 7.5 s, to Release's blow: over the change of clip, let go of only when he is broken off.
			Overload = {
				{ At = 0, Name = "OverloadClimbs", Where = "Heart" },
				{ At = 0.3, Name = "WeakPulse", Where = "Weak", Every = 1 },
			},
			Release = {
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
				{ At = 1.4, Name = "DeathBurst2", Where = "Chest" },
				{ At = 1.42, Name = "BladeFalls", Where = "FanE" },
				{ At = 2.15, Name = "DeathBurst3", Where = "Chest" },
				{ At = 2.18, Name = "BladeFalls", Where = "FanA" },
				{ At = 2.95, Name = "LightColumn", Where = "Heart" },
				{ At = 3.42, Name = "BladeFalls", Where = "FanD" },
				{ At = 3.98, Name = "BladeFalls", Where = "FanB" },
				{ At = 4.75, Name = "LightDies", Where = "Heart" },
				{ At = 5.417, Name = "FallsDead", Where = "Chest" },
				{ At = 6.35, Name = "LastLook", Where = "Head", To = 7.65 },
				{ At = 7.35, Name = "SinksAway", Where = "Pool" },
				{ At = 9.55, Name = "LastBlade", Where = "Pool" },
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
		},
		Gap = HANDS_GAP,
		Lent = HANDS_LENT,
		Clips = {
			Rise = {
				{ At = 1.1, Name = "CoreOut", Where = "Pool" },
				{ At = 3, Name = "HandsOut", Where = "Pool" },
				{ At = 4.2, Name = "PiecesCaught", Where = "Heart" },
				{ At = 6.7, Name = "ChestShuts", Where = "Heart" },
				{ At = 8.3, Name = "Eye1", Where = "HeadL" },
				{ At = 8.42, Name = "Eye2", Where = "HeadR" },
				{ At = 10, Name = "Strains", Where = "Heart" },
				{ At = 10, Name = "BurstsApart", Where = "Heart" },
				{ At = 10.1, Name = "Roar", Where = "HeadL" },
			},
			SendL = { { At = 0, Name = "HandSent", Where = "PalmL" } },
			SendR = { { At = 0, Name = "HandSent", Where = "PalmR" } },
			Collapse = COLLAPSE,
			Lock = LOCK,
			Bare = BARE,
			Death = {
				{ At = 0.1, Name = "LetsGo", Where = "Heart" },
				{ At = 2.2, Name = "HandsCup", Where = "Heart" },
				{ At = 4.2, Name = "PieceDrops1", Where = "Heart" },
				{ At = 5, Name = "PieceDrops2", Where = "Heart" },
				{ At = 5.7, Name = "PieceDrops3", Where = "Heart" },
				{ At = 6.6, Name = "CoreCaught", Where = "Heart" },
				{ At = 8.2, Name = "TakenUnder", Where = "Pool" },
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
			LockPulls = 8.4,
			BurstTold = 1.3,
			PoolSucked = 2.2,
			PieceSlips = 0.5,
			PrismDrawn = 0.9,
			TurnCharge = 2,
			EndHandsFall = 0.5,
			EndGathers = 2.6,
			EndDraws = 2.2,
		},
		Gap = HANDS_GAP,
		Lent = HANDS_LENT,
		Clips = {
			Rise = {
				{ At = 2.6, Name = "PoolSucked", Where = "Pool" },
				{ At = 2.6, Name = "CoreBursts", Where = "Pool" },
				{ At = 3.4, Name = "RimTorn", Where = "Pool" },
				{ At = 5.6, Name = "WheelTurns", Where = "Heart" },
				{ At = 7.7, Name = "Roar", Where = "HeadL" },
			},
			SendL = { { At = 0, Name = "HandSent", Where = "PalmL" } },
			SendR = { { At = 0, Name = "HandSent", Where = "PalmR" } },
			CoreCollapse = COLLAPSE,
			Lock = LOCK,
			CoreBare = BARE,
			-- His ending: his lava runs back with it, so the tide's own fall is not heard over this one's.
			Death = {
				{ At = 0.05, Name = "EndStops", Where = "Heart" },
				{ At = 1.8, Name = "EndHandsFall", Where = "Pool" },
				{ At = 5, Name = "EndGathers", Where = "Heart" },
				{ At = 5.55, Name = "EndLooks", Where = "HeadL" },
				{ At = 8.2, Name = "EndDraws", Where = "Heart" },
				{ At = 8.8, Name = "EndBursts", Where = "Heart" },
				{ At = 11, Name = "EndPiecesFall", Where = "Pool" },
				{ At = 11, Name = "LavaEbbs", Where = "Pool" },
				{ At = 12.6, Name = "EndBeat1", Where = "Heart" },
				{ At = 13.5, Name = "EndBeat2", Where = "Heart" },
				{ At = 14.3, Name = "EndGoesOut", Where = "Heart" },
				{ At = 15.5, Name = "EndSplash", Where = "Pool" },
				{ At = 16.8, Name = "EndNight", Where = "Pool" },
			},
		},
		Hands = HANDS,
	},
}
turns(giantCues.Crystal.Clips, coreGiantMarks :: any)
turns(giantCues.Molten.Clips, moltenMarks :: any)

return giantCues
