-- The Gem Drill's numbers both sides read (EventsService/Kinds/Drill decides, Utils/gemDrillShow draws).
local drillTune = {}

-- The game draws the drill SCALE times its file (gemDrillPieces), and every size of it either side works with (its
-- plinth, its outline, its room, the throw of its landing, its effects) is its file's times this. Its file is painted
-- at 11 pixels a stud (Assets/models/Events/GemDrill), so 11 / 8 draws it at the game's 8 a stud (Models.md 90):
-- another scale is a repaint at 8 x SCALE.
drillTune.SCALE = 11 / 8

-- Game seconds it is warned before it lands, out of an open sky or in through a rock roof (Client/Utils/drillBore), how
-- long it holds once done, and when its leaving is over.
drillTune.FALL_SECONDS = 2.6
drillTune.BORE_FALL_SECONDS = 3.9
drillTune.LEAVE_HOLD = 1.6
drillTune.BORE_SETTLE_SECONDS = 5.4
drillTune.BORE_OPEN_SECONDS = 6.4
-- Hurried (EventsService's hurry), its whole dig takes this long: about a second a vein, each seen and heard.
drillTune.RUSH_SECONDS = 4
-- Its hole's shaft, half across (boreHoles' Gem).
drillTune.SHAFT = 8

-- How it drills in and out (drillBore's TSpec), off its file as the mission's drill's.
drillTune.Bore = table.freeze({
	Kind = "Gem",
	Radius = 4.55,
	Bit = 1.9,
	Tip = 3.84 * drillTune.SCALE,
	Hull = 6.8 * drillTune.SCALE,
	Top = 14.4 * drillTune.SCALE,
	Warn = 1,
	Point = 0.5,
	Grind = 1.05,
	Bite = 0.36,
	SpinUp = 0.6,
	Sink = 2.1,
	Out = 18,
	Pull = 165,
	Shudder = 0.22,
	Rumble = 0.45,
	Feels = table.freeze({
		Point = Vector3.new(0.7, 0.3, 0),
		Skid = Vector3.new(1.4, 0.5, 2),
		Bite = Vector3.new(1.1, 0.3, 2),
		Land = Vector3.new(2.2, 0.65, 4.5),
		Dive = Vector3.new(1.3, 0.5, 2),
		Under = Vector3.new(0.9, 0.35, 0),
	}) :: { [string]: Vector3 },
	Cues = table.freeze({ In = "DrillBoreIn", Lead = 1, Free = nil, Land = "DrillBoreLand", Out = "DrillBoreOut" }),
})

return table.freeze(drillTune)
