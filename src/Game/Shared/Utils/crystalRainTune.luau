-- How long a meteor, or under a rock roof a crystal of the rain, is seen before it lands: EventsService/Kinds/Meteor times
-- it, EventsController/Kinds/Meteor and Client/Utils/crystalRain draw it.
local crystalRainTune = {}

-- Game seconds the floor warns before a landing (the dodge: a player walks about 28 studs in it, out of any warning).
crystalRainTune.WARN_SECONDS = 1.8

-- Under a roof, from the first tremble of the rock to the landing: growing out of it (meteorPieces.Push, 2.16 s, which its
-- cue is cut to), holding, trembling, a moment, and coming down.
crystalRainTune.LEAD_SECONDS = 3.25
-- A crystal comes down at this many studs a second each second, in FALL_LEAST to FALL_MOST seconds.
crystalRainTune.GRAVITY = 230
crystalRainTune.FALL_LEAST = 0.5
crystalRainTune.FALL_MOST = 0.8

-- How long one takes to fall `drop` studs.
function crystalRainTune.FallSeconds(drop: number): number
	return math.clamp(
		math.sqrt(2 * math.max(drop, 0) / crystalRainTune.GRAVITY),
		crystalRainTune.FALL_LEAST,
		crystalRainTune.FALL_MOST
	)
end

return table.freeze(crystalRainTune)
