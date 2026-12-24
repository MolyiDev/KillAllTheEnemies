-- A mission's story scenes (PlanMissions.md, "The scenes"), sent as a u8 with Missions.StoryScene. Append only.
return table.freeze({
	BrokenOpening = 1,
	BrokenEntrance = 2,
	BrokenEnding = 3,
	CrystalOpening = 4,
	CrystalEntrance = 5,
	CrystalDeath = 6,
})
