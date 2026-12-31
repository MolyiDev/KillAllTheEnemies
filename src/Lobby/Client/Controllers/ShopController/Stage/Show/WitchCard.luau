-- The Witch's effects for a show drawn in a ViewportFrame (the shop's live card), as LichCard, GargoyleCard and BogCard
-- draw theirs: fresh copies of the game's own modules (potionFx, cauldronFx and rideFx over witchFx, the Potion Flask's
-- flaskFx, and the helpers they keep pools and state in), each copy made to draw in the viewport's WorldModel
-- (witchFx.SetWorld, flaskFx.SetWorld: their parts there, their distances from the card's camera, their floor flat, no
-- light or heart) and to emit nothing (CardBudget stands in for the game's fxBudget: a viewport draws no particles). So
-- the card draws every part the Witch's effects have (her broom and its charm, the bottles and their corks, the
-- cauldron falling and boiling and the floor it breaks, the flasks flying and their corks), timed and posed by the
-- game's own code, and the game's own copies are never touched. Made once a card and kept: a show is let go by its
-- moves (WitchMoves.Clear).
local CardCopies = require(script.Parent:WaitForChild("CardCopies"))

local WitchCard = {}

-- What is copied: the effects the moves draw through, and the helpers whose state must be the copies' own (pools,
-- pending bursts); the leaf helpers with no state are copied too, as the copies require them as siblings.
local COPIED = table.freeze({
	"witchFx",
	"potionFx",
	"cauldronFx",
	"rideFx",
	"flaskFx",
	"builtAhead",
	"brokenFloor",
	"floorGaps",
	"floorMap",
	"nearView",
	"thrownPieces",
	"motorParts",
	"burstLayers",
	"kitLayers",
	"heldFx",
	"scaledEmitters",
	"fxLater",
	"fxPaint",
	"frameLabel",
	"heldRide",
})
-- The modules the moves are handed (WitchMoves' show.Fx).
local HANDED = table.freeze({ "witchFx", "potionFx", "cauldronFx", "rideFx", "flaskFx" })

-- The Witch's effects drawing in `world` (a ViewportFrame's WorldModel) as `camera` sees it, on a flat floor at
-- `floor` in `floorColor`: the modules WitchMoves draws through, by name. `from`: the folder the game's modules are
-- copied from (GlobalClient.Utils; an offline film hands its own). Nil when a module is missing from the place.
function WitchCard.New(
	world: WorldRoot,
	camera: Camera,
	floor: number,
	floorColor: Color3,
	from: Instance?
): { [string]: any }?
	local folder = CardCopies.New(COPIED, from)
	if not folder then return nil end

	local fx = {}
	for _, name in HANDED do
		fx[name] = require((folder :: any)[name])
	end
	fx.witchFx.SetWorld(world, camera, floor, floorColor)
	fx.flaskFx.SetWorld(world)
	return fx
end

return WitchCard
