-- What a run did that nothing else in the profile keeps, counted by the Game place's FeatsService into TProfile.Feats
-- for the achievements (AchievementsCore). The values are saved keys: never change one.
return table.freeze({
	-- Waves cleared as the last one of a squad standing: the rest get back up with the clear.
	LastStands = "LastStands",
	-- Bosses beaten with a full squad in the run.
	SquadBosses = "SquadBosses",
	-- The most monsters killed in a row without a blow landing.
	Streak = "Streak",
	-- Times the Hot Potato went off over their head.
	HotPotatoes = "HotPotatoes",
	-- Times a boss's own blow put them down.
	BossDowns = "BossDowns",
	-- Monsters the Boulder flattened while it hunted them.
	Bowled = "Bowled",
	-- The most monsters crushed by one slam of the Crusher they set off.
	Crushed = "Crushed",
	-- The best wave cleared on each difficulty, every map counted (MapsCore.DIFFICULTIES).
	WaveHard = "WaveHard",
	WaveNightmare = "WaveNightmare",
	WaveHell = "WaveHell",
	-- Missions done, and drop pods ridden home.
	Missions = "Missions",
	Extractions = "Extractions",
	-- Guard the Drill done with it never breaking down.
	CleanDrills = "CleanDrills",
	-- The best wave cleared alone with no weapon but the Pistol, nothing bought for the run with Robux.
	WavePistol = "WavePistol",
	-- First bosses killed on Hard or harder within FeatsService's FAST_BOSS_SECONDS of the run, the same.
	FastBosses = "FastBosses",
	-- The hardest, counted only in a run nothing was bought for with Robux (PurchasesService.HasSoldForRun). Alone is a
	-- run nobody else was ever in: the best wave cleared so, the best with no blow landed since the first wave, and the
	-- same on Hell.
	WaveAlone = "WaveAlone",
	WaveUnhit = "WaveUnhit",
	WaveHellUnhit = "WaveHellUnhit",
	-- Bosses beaten alone with no blow landed while they were up.
	CleanBosses = "CleanBosses",
	-- The best wave cleared on Hell, in a squad or not.
	WaveHellUnbought = "WaveHellUnbought",
	-- Times their Decoy did the 67, Gangnam Style, and the Dab.
	DecoySixSeven = "DecoySixSeven",
	DecoyGangnam = "DecoyGangnam",
	DecoyDab = "DecoyDab",
	-- The most waves cleared in a row without a blow landing on them, on Hard or harder.
	CleanWaves = "CleanWaves",
	-- Bosses beaten on Hard or harder with no blow landed on them while it was up, alone or not.
	UnhitBosses = "UnhitBosses",
	-- The best wave cleared by a full squad none of whom had gone down in the run.
	WaveTogether = "WaveTogether",
	-- The best wave cleared with no weapon of their own but melee ones since the run began (GOOBER's loans are forgiven).
	WaveMelee = "WaveMelee",
	-- Monsters killed with one of GOOBER's loans in hand, and mega daps landed in a match.
	LoanKills = "LoanKills",
	MegaDaps = "MegaDaps",
	-- And one a mission and difficulty wave 100's boss was beaten on, by name: MissionsCore.FinalFeat.
})
