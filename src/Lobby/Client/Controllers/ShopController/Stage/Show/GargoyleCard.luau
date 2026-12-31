-- The Gargoyle's effects for a show drawn in a ViewportFrame (the shop's live card), as LichCard draws the Lich's:
-- fresh copies of the game's own modules (gargoyleFx and statueFx over it, the Boulder's boulderFx, the wings' wingsFx,
-- and the helpers they keep pools and state in), each copy made to draw in the viewport's WorldModel
-- (gargoyleFx.SetWorld: its parts there, its distances from the card's camera, its floor flat, no light) and to emit
-- nothing (CardBudget stands in for the game's fxBudget: a viewport draws no particles). So the card draws every part
-- the Gargoyle's effects have (the statues on their clips, the rocks and their stones, the shards, the broken floor and
-- its bricks), timed and posed by the game's own code, and the game's own copies are never touched. Made once a card
-- and kept: a show is let go by its moves (GargoyleMoves.Clear).
local CardCopies = require(script.Parent:WaitForChild("CardCopies"))

local GargoyleCard = {}

-- What is copied: the effects the moves draw through, and the helpers whose state must be the copies' own (pools,
-- pending bursts); the leaf helpers with no state are copied too, as the copies require them as siblings.
local COPIED = table.freeze({
	"gargoyleFx",
	"statueFx",
	"boulderFx",
	"wingsFx",
	"builtAhead",
	"brokenFloor",
	"floorGaps",
	"floorMap",
	"nearView",
	"thrownPieces",
	"motorParts",
	"burstLayers",
	"kitLayers",
	"fxLater",
	"fxPaint",
	"blasts",
	"inertialBlend",
	"frameLabel",
	"heldRide",
})
-- The modules the moves are handed (GargoyleMoves' show.Fx).
local HANDED = table.freeze({ "gargoyleFx", "statueFx", "boulderFx", "wingsFx" })

-- The Gargoyle's effects drawing in `world` (a ViewportFrame's WorldModel) as `camera` sees it, on a flat floor at
-- `floor` in `floorColor`: the modules GargoyleMoves draws through, by name. `from`: the folder the game's modules are
-- copied from (GlobalClient.Utils; an offline film hands its own). Nil when a module is missing from the place.
function GargoyleCard.New(
	world: WorldRoot,
	camera: Camera,
	floor: number,
	floorColor: Color3,
	from: Instance?
): { [string]: any }?
	local folder = CardCopies.New(COPIED, from)
	if not folder then return nil end

	local gargoyleFx = require((folder :: any).gargoyleFx) :: any
	gargoyleFx.SetWorld(world, camera, floor, floorColor)
	local fx = {}
	for _, name in HANDED do
		fx[name] = require((folder :: any)[name])
	end
	return fx
end

return GargoyleCard
