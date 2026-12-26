-- Rescue Bravo's group hug and GOOBER's photo of it (Client/Utils/bravoHome/Hug), for both sides: where it plays and
-- how long its match is held. It comes at the first rest with all four out, before the pods come down (RestService).
local bravoHug = {}

-- Open sand west of the dig's pit, where the film was made: the ring's middle, by map (MapsCore's Name). None, no hug.
bravoHug.PLACES = table.freeze({
	FossilDig = Vector3.new(-114, 22, 0),
}) :: { [string]: Vector3 }
-- The way the ring opens there, on the lens (+Z turned so much): the low sun and the crane behind them.
bravoHug.YAW = math.rad(-47)

-- Its name to the console's `mission scene`.
bravoHug.NAME = "BravoHug"

-- The rest is due this long (match seconds) before it begins: the view of a boss's ending has come back by then, his
-- Gold is in, and it does not start on the blow.
bravoHug.AFTER = 1.5

-- Real seconds: to black over IN, its bodies built under it (BUILD, more on a slow client, which then ends as much
-- later than the match), itself, and to black again over OUT.
bravoHug.IN = 0.25
bravoHug.BUILD = 0.5
bravoHug.LENGTH = 10.65
bravoHug.OUT = 0.25
bravoHug.SECONDS = bravoHug.IN + bravoHug.BUILD + bravoHug.LENGTH + bravoHug.OUT

return table.freeze(bravoHug)
