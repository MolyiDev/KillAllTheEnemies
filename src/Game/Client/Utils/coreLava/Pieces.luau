-- The bricks, crumbs and clots of lava in the air: one pool for all the stages.
local thrownPieces = require(script.Parent.Parent.Parent.Parent.GlobalClient.Utils.thrownPieces)

local PIECES = 70

local pieces = thrownPieces.NewPool("CorePieces", PIECES)
pieces.Landed = thrownPieces.BrickLanded

return pieces
