-- The Mandrake's effects for a show drawn in a ViewportFrame (the shop's live card), as LichCard and GargoyleCard draw
-- theirs: fresh copies of the game's own modules (podFx and biteFx over bogFx, the Frog Launcher's frogFx, the Toad
-- Ride's toadRide, and the helpers they keep pools and state in), each copy made to draw in the viewport's WorldModel
-- (bogFx.SetWorld, frogFx.SetWorld, toadRide.SetWorld: their parts there, their distances from the card's camera, their
-- floor flat, no light) and to emit nothing (CardBudget stands in for the game's fxBudget: a viewport draws no
-- particles). So the card draws every part the Mandrake's effects have (the pods and the giant on their clips, the
-- seeds, thorns and balls of sap, the roots and the jaws, the toads and the floor they break, the toad it rides and its
-- prints), timed and posed by the game's own code, and the game's own copies are never touched. Made once a card and
-- kept: a show is let go by its moves (BogMoves.Clear).
local CardCopies = require(script.Parent:WaitForChild("CardCopies"))

local BogCard = {}

-- What is copied: the effects the moves draw through, and the helpers whose state must be the copies' own (pools,
-- pending bursts); the leaf helpers with no state are copied too, as the copies require them as siblings.
local COPIED = table.freeze({
	"bogFx",
	"podFx",
	"biteFx",
	"frogFx",
	"sinks",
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
	"blasts",
	"inertialBlend",
	"frameLabel",
	"toadRide",
	"toadHop",
	"toadRideFx",
	"hiddenBodies",
	"wornLooks",
	"bodyFit",
})
-- The modules the moves are handed (BogMoves' show.Fx).
local HANDED = table.freeze({ "bogFx", "podFx", "biteFx", "frogFx", "toadRide" })

-- The Mandrake's effects drawing in `world` (a ViewportFrame's WorldModel) as `camera` sees it, on a flat floor at
-- `floor` in `floorColor`: the modules BogMoves draws through, by name. `from`: the folder the game's modules are
-- copied from (GlobalClient.Utils; an offline film hands its own). Nil when a module is missing from the place.
function BogCard.New(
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
	fx.bogFx.SetWorld(world, camera, floor, floorColor)
	fx.frogFx.SetWorld(world, camera, floor, floorColor)
	fx.toadRide.SetWorld(world, camera, floor)
	return fx
end

return BogCard
