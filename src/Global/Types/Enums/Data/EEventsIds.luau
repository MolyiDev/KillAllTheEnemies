-- Data ids for the run's events as the index shows them (Data/Events). Sent on the wire as a u16 (blink/Types/DataId.blink):
-- never reuse one.
return table.freeze({
	GoldZombie = 1,
	GemZombie = 2,
	CursedTotem = 3,
	TreasureHunt = 4,
	MeteorShower = 5,
	GemDrill = 6,
	HotPotato = 7,
	BoulderRun = 8,
	CrystalSiege = 9,
	Crusher = 10,
})
