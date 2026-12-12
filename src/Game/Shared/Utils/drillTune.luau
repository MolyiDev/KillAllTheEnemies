-- The Gem Drill's numbers both sides read (EventsService/Kinds/Drill decides, Utils/gemDrillShow draws).
local drillTune = {}

-- The game draws the drill SCALE times its file (gemDrillPieces), and every size of it either side works with (its
-- plinth, its outline, its room, the throw of its landing, its effects) is its file's times this. Its file is painted
-- at 11 pixels a stud (Assets/models/Events/GemDrill), so 11 / 8 draws it at the game's 8 a stud (Models.md 90):
-- another scale is a repaint at 8 x SCALE.
drillTune.SCALE = 11 / 8

return table.freeze(drillTune)
