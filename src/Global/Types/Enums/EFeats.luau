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
})
