-- How big a good's name is lettered on its tag's board (Goods' newName) and how far up its middle: as big as fits the
-- tag's cream field (Assets/models/TraderRobot/Stands/stands.py: one pixel under the tag's top, two over its foot), in
-- its width and its height, standing in the field's middle. Bench: tools/uimatt/StallPlates.story.luau.
local StarterPlayer = game:GetService("StarterPlayer")
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)

local NameFit = {}

local FONT = Theme.Font.Display

local Tune = table.freeze({
	-- The letters run over at most WIDE of the field's 186 px (at the board's 110 px a stud) and are at most TALL px.
	WIDE = 170,
	TALL = 37,
	-- The field's middle stands FIELD_UP px over the board's (the board sits on the face's middle at rest, the field one
	-- row nearer the top than the foot), and the word's drawn middle LIFT of its size over its box's (its block hangs
	-- under the letters, and the face's capitals sit low in their box).
	FIELD_UP = 3.5,
	LIFT = 0.06,
})

-- The share of the board's width a name may take before it is cut short with dots.
NameFit.ROOM = Tune.WIDE / 220
-- A name's letters at their tallest, px.
NameFit.TALL = Tune.TALL

-- `name`'s letters' size in px, and how far up (px) its words' middle stands from the board's. Measured in the player's
-- language, as the board's words draw it.
function NameFit.Fit(name: string): (number, number)
	local perPx = math.max(TypedLine.Width(Translate.T(name), FONT, 1), 1e-3)
	local size = math.max(math.min(Tune.TALL, math.floor(Tune.WIDE / perPx)), 12)
	return size, math.round(Tune.FIELD_UP + Tune.LIFT * size)
end

return NameFit
