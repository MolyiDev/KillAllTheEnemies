-- The mission's drill's numbers both sides read (MissionsService/Kinds/Drill decides, Utils/megaDrillShow draws).
local megaDrillTune = {}

-- The game draws it SCALE times its file (Assets/models/Missions/MegaDrill, painted at 28 pixels a stud, so 3.5 draws it
-- at the game's 8: Models.md 90; another scale is a repaint at 8 x SCALE): 50 studs tall and 35 across its feet, two
-- and a half times the Gem Drill each way.
megaDrillTune.SCALE = 3.5

-- Its ring, studs out from its middle: one ring for the whole mission. A kill inside it is FUEL, and a player standing in
-- it repairs the drill (no prompt, nothing held).
megaDrillTune.RING = 40

-- The cells of its tanks, which its FUEL lights from the bottom up.
megaDrillTune.CELLS = 8

-- Game seconds from its landing until it digs.
megaDrillTune.BOOT_SECONDS = 3.2

-- How a drill leaves (Missions.DrillDone): full, or sent off by the console, which pays nobody.
megaDrillTune.EOutcome = table.freeze({
	Full = 0,
	Last = 1,
	Recalled = 2,
})

-- Full, game seconds from its last cell lighting to its eruption: the crowd is taken as the burst reaches it.
megaDrillTune.ERUPT_SECONDS = 1.5

return table.freeze(megaDrillTune)
