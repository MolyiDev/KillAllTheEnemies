--!strict
-- What the player list's board and rows share: their sizes on the lobby's 1080 page, the beats of every gesture, and
-- how a figure is written.

local Parts = {}

-- Px on the 1080 page (the lobby's page fit, as the invite card's). The board hangs off the screen's top right, its
-- right edge level with the top bar's Settings button's (the user's call, 2026-11-30), or RIGHT in from the page's
-- until that is laid out. Near Roblox's own list in size (318 wide, rows 41 apart at 1080): at 440 with rows 50 apart
-- it was "too large" (the user, 2026-11-30); its words stay at the 20 px floor. Its top stands TOP_GAP under Roblox's
-- top bar, never over TOP_MIN (clear of the Gems counter's row); its bottom stops at BOTTOM (clear of CHARACTER and a
-- phone's jump button), or CARD_CLEAR over a card on the right while one is up.
Parts.Layout = table.freeze({
	RIGHT = 12,
	-- Px past the screen's edge the board slides to, its glow and brackets included.
	OFF_EDGE = 40,
	WIDTH = 360,
	TOP_MIN = 104,
	TOP_GAP = 18,
	BOTTOM = 760,
	CARD_CLEAR = 24,
	-- The header: its height, the glyph's middle, the title's left, the column pictures' longer side, and the rule
	-- under it.
	HEADER = 50,
	HEADER_MIDDLE = 26,
	TITLE_X = 14,
	COLUMN_PICTURE = 26,
	RULE_Y = 50,
	-- The list's window from the panel's top, the canvas's room over the first row and under the last (a row's ring
	-- grows into it), and the room under the window.
	LIST_TOP = 52,
	LIST_ROOM = 6,
	LIST_BOTTOM = 8,
	-- A row: its face's size, the pitch between rows' tops (the separator in the gap), and the actions drawer under a
	-- picked one. Rows stand PAD in from the panel's sides, so a ring has room to grow.
	PAD = 10,
	ROW_HEIGHT = 38,
	ROW_PITCH = 42,
	DRAWER = 54,
	-- From a row's left: the head's left and side, the badge (a mark, VIP's crown or a friend's busts) and the name's left,
	-- the level column's middle and the Gems column's right edge, the words' sizes. No place numbers (the user,
	-- 2026-11-30): the order says it.
	HEAD_X = 8,
	HEAD_SIZE = 30,
	NAME_X = 46,
	BADGE = 20,
	BADGE_GAP = 5,
	-- A donor's bill after it, closer than the name: a little longer, as the notes lie wide.
	DONOR = 24,
	DONOR_GAP = 3,
	-- Between the name's end and the level column.
	NAME_GAP = 6,
	NAME_TEXT = 20,
	LEVEL_X = 224,
	LEVEL_WIDTH = 50,
	GEMS_RIGHT = 330,
	GEMS_WIDTH = 84,
	FIGURE_TEXT = 20,
	-- This player's row wears a line this thick down its left edge, a button's rim light's (Components.RimLight);
	-- every row's corner.
	OWN_BAR = 2,
	ROW_CORNER = 6,
	-- The drawer's buttons: their top in it, height (each is half the row wide, less the gap and its brackets' reach),
	-- gap (past the bracket check's 20 for two 140 px Operate plates), word.
	BUTTON_Y = 8,
	BUTTON_HEIGHT = 38,
	BUTTON_GAP = 22,
	BUTTON_TEXT = 20,
	-- Room round a row inside the group that fades it, for its ring.
	ROW_MARGIN = 10,
	-- While the list overflows, its rows give up BAR_ROOM on their right for the scrollbar, which stands inside the
	-- panel's edge (PANEL_EDGE), its grab clear of the rows (as Ballarc's lists make room only while they scroll).
	BAR_ROOM = 20,
	PANEL_EDGE = 2,
	-- The bar stands this far inside the window at its top and bottom, clear of the header's rule.
	BAR_INSET = 8,
	-- The folded board's chevron: each bar's length and weight.
	CHEVRON = Vector2.new(12, 3),
})

-- Seconds unless said otherwise.
Parts.Timing = table.freeze({
	-- The board slides in this long after the lobby opens, with the level plate (the HUD's Arrive.LEVEL).
	ARRIVE_DELAY = 0.12,
	-- A player's row opens its slot as they join (the rows under it gliding down), and lands in it ARRIVE in, once the
	-- slot is mostly open, fading and dropping in over APPEAR with a white flash and one ring in green; it fades as
	-- they leave, then its slot closes.
	OPEN = 0.36,
	ARRIVE = 0.18,
	APPEAR = 0.25,
	JOIN_DROP = 10,
	FLASH = 0.25,
	FLASH_PEAK = 0.55,
	RING = 0.5,
	RING_GROW = 9,
	LEAVE_FADE = 0.2,
	CLOSE_DELAY = 0.12,
	CLOSE = 0.3,
	-- A row climbing a place or a level: the light crosses it.
	CLIMB = 0.6,
	-- A level risen stamps down from STAMP_FROM, white cooling to gold over LEVEL_GLOW.
	STAMP = 0.18,
	STAMP_FROM = 1.6,
	LEVEL_GLOW = 0.5,
	-- Gems roll to their new count; a gain punches the count and lights it white, cooling to the gem's blue.
	ROLL = 0.7,
	GEMS_PUNCH = 0.25,
	GEMS_PUNCH_SIZE = 0.16,
	GEMS_GLOW = 0.6,
	-- A row picked opens its drawer (the buttons growing in from FROM as it opens), the one before closes.
	PICK = 0.28,
	FROM = 0.6,
	-- Rows glide to a new place on a spring that never carries past it, the one climbing lifted over the rows it
	-- passes; the window's room follows a card on the right faster than the card slides in.
	MOVE_PERIOD = 0.32,
	ROOM_PERIOD = 0.14,
	-- The rows narrow for the scrollbar and widen back as fast as it shows and goes.
	BAR_PERIOD = 0.2,
	-- The rows fold under the header and come back.
	FOLD = 0.32,
	-- A long list's wave of rows is capped, so the last is not kept waiting.
	DEAL_CAP = 0.3,
})
local Timing = Parts.Timing

-- Every gesture a stamp starts is over by then: the controller keeps the clock ticking this long after one.
Parts.SETTLE_SECONDS = math.max(
	Timing.ARRIVE + Timing.RING,
	Timing.CLOSE_DELAY + Timing.CLOSE,
	Timing.CLIMB,
	Timing.ROLL + Timing.GEMS_GLOW,
	Timing.FOLD,
	Timing.PICK
) + 0.05
-- How long a row is kept after its player left: its fade and its slot closing.
Parts.LEAVE_SECONDS = Timing.CLOSE_DELAY + Timing.CLOSE + 0.05

-- A Gems count as it fits its column: as it is under 1,000, then thousands and millions with one decimal while they
-- are under 100 ("53.1K", "387K", "4.2M"; the user, 2026-11-30: "53.1k instead of 53,132"). Rounded down, so a count
-- never reads more than it is.
local function short(value: number, unit: number, letter: string): string
	local tenths = value // (unit / 10)
	if tenths >= 1000 or tenths % 10 == 0 then return `{tenths // 10}{letter}` end
	return `{tenths // 10}.{tenths % 10}{letter}`
end

-- The board's top on the page: TOP_GAP under whichever reaches lower, Roblox's top bar or the lobby's top row
-- (`topReach`, screen px: a tablet's row runs over to the board), never over TOP_MIN.
function Parts.Top(topReach: number, pageScale: number): number
	return math.max(Parts.Layout.TOP_MIN, math.ceil(topReach / math.max(pageScale, 0.01) + Parts.Layout.TOP_GAP))
end

function Parts.Gems(value: number): string
	value = math.max(math.floor(value), 0)
	if value < 1000 then return tostring(value) end
	if value < 1000000 then return short(value, 1000, "K") end
	if value < 1000000000 then return short(value, 1000000, "M") end
	return short(value, 1000000000, "B")
end

return Parts
