-- Where the box's screen stands, on 1920 x 1080.
local Snacks = require(script.Parent.Snacks)

local Layout = table.freeze({
	PANEL_Y = 196,
	PANEL_HEIGHT = 744,
	-- The odds under it take a line more for a Mythic, and so does the promise in it.
	STAR_HEIGHT = 474,
	ODDS_GAP = 30,
	LEFT = 48,
	RIGHT = 1432,
	WIDTH = 440,
	-- The Mythic's card is as wide as the row; the rest stand under it, three a row.
	CARD = Vector2.new(126, 114),
	CARD_TOP = Vector2.new(404, 130),
	-- A box with no Mythic: four taller rows.
	CARD_TALL = Vector2.new(126, 144),
	CARD_GAP = 13,
	CARD_GAP_Y = 9,
	CARDS_X = 18,
	CARDS_Y = 58,
	BAND = 28,
	OPEN = Vector2.new(960, 890),
	OPEN_SIZE = Vector2.new(420, 98),
	-- Where snacks come from, for whoever can feed it nothing else: over the button.
	EARNED_Y = 796,
	-- How many at once at its right as SPIN's is, the skip pass at its left, both one gap off it.
	COUNT = Rect.new(1190, 844, 1404, 936),
	SKIP = Vector2.new(684, 890),
	SKIP_SIZE = 92,
	SKIP_ICON = 50,
	SKIP_TEXT = 24,
	-- SKIP while it opens: EXIT's own middle, height and width.
	SKIP_NOW = Vector2.new(960, 1005),
	SKIP_NOW_SIZE = Vector2.new(380, 84),
	SKIP_NOW_TEXT = 40,
	-- WEAR IT hangs under the best of the ten's card, or stands at the foot of the box's panel.
	WEAR_CARD = Vector2.new(184, 60),
	WEAR_PANEL = Vector2.new(300, 44),
	-- The box's mouth as its camera draws it.
	MOUTH = Vector2.new(937, 420),
	-- Where a prize stands to be read, and the Gems' counter's own middle, where those paid back land.
	MIDDLE = Vector2.new(960, 470),
	GEMS = Vector2.new(960 + Snacks.GEMS_SHIFT - 81, 50),
})

return Layout
