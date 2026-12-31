-- The Lich's effects for a show drawn in a ViewportFrame (the shop's live card): fresh copies of the game's own modules
-- (lichFx and everything over it, the Skull Staff's skullFx, and the helpers they keep pools and state in), each copy
-- made to draw in the viewport's WorldModel (lichFx.SetWorld: its parts there, its distances from the card's camera,
-- its floor flat, no light and no sky's tint) and to emit nothing (CardBudget stands in for the game's fxBudget:
-- a viewport draws no particles). So the card draws every part the Lich's effects have (the hand, the spikes, the
-- piles, the guards, the skulls, the Death's Head, the broken floor and its bricks), timed and posed by the game's own
-- code, and the game's own copies (the range's casts, the theatre's show) are never touched. The copies are made once
-- a card and kept: a show is let go by its moves (LichMoves.Clear), never by dropping the copies.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LichCore = require(ReplicatedStorage.GlobalShared.Core.LichCore)
local CardCopies = require(script.Parent:WaitForChild("CardCopies"))

local LichCard = {}

-- What is copied: the effects the moves draw through, and the helpers whose state must be the copies' own (pools,
-- pending bursts, open mouths); the leaf helpers with no state are copied too, as the copies require them as siblings.
local COPIED = table.freeze({
	"lichFx",
	"lichRigs",
	"doomFx",
	"skullFx",
	"graspFx",
	"corpseLanceFx",
	"bonePileFx",
	"doomsdayFx",
	"doomRayFx",
	"rayShape",
	"keptPictures",
	"builtAhead",
	"brokenFloor",
	"floorGaps",
	"floorMap",
	"nearView",
	"thrownPieces",
	"motorParts",
	"paintedShapes",
	"burstLayers",
	"kitLayers",
	"floorWarning",
	"fxLater",
	"fxPaint",
	"blasts",
	"frameLabel",
	"swallows",
})
-- The modules the moves are handed (LichMoves' show.Fx).
local HANDED = table.freeze({
	"lichFx",
	"doomFx",
	"skullFx",
	"graspFx",
	"corpseLanceFx",
	"bonePileFx",
	"doomsdayFx",
	"doomRayFx",
})

-- The guard's clips, as the Doomsday kind makes them (LichCore.GUARD_CLIPS), shared by every card.
local clips: { [string]: Animation }? = nil
local function guardClips(): { [string]: Animation }
	if clips then return clips end
	local made = {}
	for name, id in LichCore.GUARD_CLIPS do
		if id == 0 then continue end
		local clip = Instance.new("Animation")
		clip.Name = name
		clip.AnimationId = `rbxassetid://{id}`
		made[name] = clip
	end
	clips = made
	return made
end

-- The Lich's effects drawing in `world` (a ViewportFrame's WorldModel) as `camera` sees it, on a flat floor at `floor`
-- in `floorColor`: the modules LichMoves draws through, by name. `from`: the folder the game's modules are copied from
-- (GlobalClient.Utils; an offline film hands its own). Nil when a module is missing from the place.
function LichCard.New(
	world: WorldRoot,
	camera: Camera,
	floor: number,
	floorColor: Color3,
	from: Instance?
): { [string]: any }?
	local folder = CardCopies.New(COPIED, from)
	if not folder then return nil end

	local lichFx = require((folder :: any).lichFx) :: any
	lichFx.SetWorld(world, camera, floor, floorColor)
	local fx = {}
	for _, name in HANDED do
		fx[name] = require((folder :: any)[name])
	end
	for name, clip in guardClips() do
		fx.doomsdayFx.Clips[name] = clip
	end
	-- The skulls find the bodies through LichMoves' routes; the piles spent by the spikes break as the game's do.
	fx.corpseLanceFx.OnPileSpent = fx.bonePileFx.Spend
	return fx
end

return LichCard
