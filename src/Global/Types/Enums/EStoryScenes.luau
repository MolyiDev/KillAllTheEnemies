-- A mission's story scenes (PlanMissions.md, "The scenes"), sent as a u8 with Missions.StoryScene. Append only.
return table.freeze({
	BrokenOpening = 1,
	BrokenEntrance = 2,
	BrokenEnding = 3,
	CrystalOpening = 4,
	CrystalEntrance = 5,
	CrystalDeath = 6,
	QueenOpening = 7,
	QueenEntrance = 8,
	QueenEnding = 9,
	RedOpening = 10,
	RedEntrance = 11,
	RedEnding = 12,
	-- The giants of the great pool fall (PlanDeep.md): no mission's.
	CrystalGiantFall = 13,
	MoltenGiantFall = 14,
	ShatteredGiantFall = 15,
	TheCoreFall = 16,
})
