-- The War Horn's call, the same on both sides (GlobalShared/Core): how far its front is, how hard it shoves there and how many of its marks are
-- lit. Its numbers are TricksCore.TRICKS.WarCall's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)

local CALL = TricksCore.TRICKS.WarCall

local HornCore = {}

-- The marks cut in the horn: they fill it, and count its rally down.
HornCore.MARKS = 5

-- How far a body of Mass 1 `away` studs from the wearer is shoved.
function HornCore.ShoveAt(away: number): number
	return CALL.SHOVE + (CALL.SHOVE_EDGE - CALL.SHOVE) * math.clamp(away / CALL.RADIUS, 0, 1)
end

-- How far out the front is `since` seconds after the blow, as drawn (it reaches TricksCore.GRACE past that).
function HornCore.FrontAt(since: number): number
	return math.clamp(since * CALL.SPEED, 0, CALL.RADIUS)
end

-- How many marks are still lit `since` seconds after the blow, and the share left of the one going out next.
function HornCore.MarksAt(since: number): (number, number)
	local left = math.clamp(1 - since / CALL.SECONDS, 0, 1) * HornCore.MARKS
	return math.ceil(left - 1e-6), left % 1
end

return table.freeze(HornCore)
