-- How many px Roblox's Text Size setting adds to a size TextService measures (GetTextSize, GetTextBoundsAsync): the
-- same at every size (4 at Large, measured in Studio). The labels themselves no longer get it (TextSizeController
-- caps them), so a measure that sizes a box for a label asks for this much less, or the box comes out too big.
local TextService = game:GetService("TextService")

local PROBE_SIZE = 20

return function(): number
	local height = TextService:GetTextSize("", PROBE_SIZE, Enum.Font.BuilderSans, Vector2.new(1e4, 1e4)).Y
	return math.max(0, height - PROBE_SIZE)
end
