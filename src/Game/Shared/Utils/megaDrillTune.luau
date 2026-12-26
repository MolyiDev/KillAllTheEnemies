-- The mission's drill's numbers both sides read (MissionsService/Kinds/Drill decides, Utils/megaDrillShow draws).
local megaDrillTune = {}

-- The game draws it SCALE times its file (Assets/models/Missions/MegaDrill, painted at 28 pixels a stud, so 3.5 draws it
-- at the game's 8: Models.md 90; another scale is a repaint at 8 x SCALE): 50 studs tall and 35 across its feet, two
-- and a half times the Gem Drill each way.
megaDrillTune.SCALE = 3.5

-- Its ring, studs out from its middle: one ring for the whole mission. A player standing in it fills the drill, and
-- repairs it when it is broken down (no prompt, nothing held); a kill inside it is FUEL on top.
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

-- Game seconds it is warned before it lands: falling out of an open sky, and drilling in through a rock roof
-- (Client/Utils/drillBore), whose first breath is the roof giving.
megaDrillTune.FALL_SECONDS = 3
megaDrillTune.BORE_FALL_SECONDS = 5.2
-- Once it has burst it holds this long, then goes; its leaving is over this long after the burst, lifted off or down through
-- the floor. The hole it leaves stands open BORE_OPEN_SECONDS more, and the crowd walks round it until it has filled.
megaDrillTune.LEAVE_HOLD = 1.5
megaDrillTune.SETTLE_SECONDS = 4.5
megaDrillTune.BORE_SETTLE_SECONDS = 6.6
megaDrillTune.BORE_OPEN_SECONDS = 5.2

-- Under a rock roof it asks for one this high over its floor at least: its hull must come free of the rock with a fall
-- left under its bit. Its mast may stand up into its own hole.
megaDrillTune.ROOF_LEAST = 45
-- Its hole's shaft, half across (boreHoles' Mega).
megaDrillTune.SHAFT = 15

-- How it drills in and out (drillBore's TSpec): its string and hull off its file (rig.json, export_mega/manifest.json).
megaDrillTune.Bore = table.freeze({
	Kind = "Mega",
	Radius = 11.5,
	Bit = 4.8,
	Tip = 3.84 * megaDrillTune.SCALE,
	Hull = 6.8 * megaDrillTune.SCALE,
	Top = 14.4 * megaDrillTune.SCALE,
	Warn = 1.3,
	Point = 0.85,
	Grind = 1.75,
	Bite = 0.52,
	SpinUp = 0.9,
	Sink = 3.1,
	Out = 13,
	Pull = 150,
	Shudder = 0.5,
	Rumble = 1.5,
	Feels = table.freeze({
		Point = Vector3.new(1.8, 0.45, 2),
		Skid = Vector3.new(3.4, 0.9, 5),
		Bite = Vector3.new(2.6, 0.5, 4),
		Land = Vector3.new(5, 1.3, 9),
		Dive = Vector3.new(3, 0.9, 5),
		Under = Vector3.new(2, 0.6, 2),
	}) :: { [string]: Vector3 },
	Cues = table.freeze({ In = "MegaBoreIn", Lead = 1.3, Free = nil, Land = "MegaBoreLand", Out = "MegaBoreOut" }),
})

return table.freeze(megaDrillTune)
