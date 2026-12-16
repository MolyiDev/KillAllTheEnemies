--!strict
-- How every screen comes up and goes: one gesture and one set of numbers for every lobby screen and every modal in a
-- match (UI.md, "One look, one gesture"). A screen reads its pieces off these with its own clock: `elapsed` is the
-- seconds since it opened or shut, `isOpen` which of the two.
--
-- In, top to bottom: the panels drop in staged, the light crossing each as it lands; titles slide in from the left;
-- what a panel holds comes in one wave of rows down it (`Deal`, diagonal across a grid), each row a `Piece`, its
-- numbers a `Count`; EXIT drops in with the first panel. Out: everything lifts and fades together, faster than it
-- came. Nothing passes its mark either way.
local Motion = require(script.Parent.Motion)

local ScreenMotion = {}

local Timing = table.freeze({
	-- His lobby screens dim the world this much (UIMatt.md section 2: 0.7 transparent).
	DIM = 0.3,
	IN = 0.42,
	FADE = 0.3,
	-- Px above its place a panel starts.
	DROP = 30,
	PANEL_STAGGER = 0.07,
	-- The light starts across a panel this long before its drop is over, so it is seen landing with it.
	SHEEN_LEAD = 0.12,
	SHEEN = 0.6,
	TABS_DELAY = 0.1,
	TABS_STAGGER = 0.05,
	TABS_DROP = 20,
	-- Every title (a panel's, a section's, a picked item's name) slides in from the left this far over TITLE and fades on
	-- its own clock, its rule drawing out from the left RULE_LAG behind it over RULE. A panel's own title starts
	-- TITLE_DELAY after the panel; a section's on its row in the wave. Titles never drop: a word that falls reads as
	-- something loose (the user, 2026-11-30).
	TITLE_DELAY = 0.06,
	TITLE_SLIDE = 22,
	TITLE = 0.32,
	RULE_LAG = 0.04,
	RULE = 0.45,
	-- Cards grow onto their places after their panel, a step of the wave apart (a row in a column, a diagonal in a grid).
	DEAL_DELAY = 0.12,
	-- A step of 30 ms: a wave of 40 ms steps read as one card after another rather than one sweep (Material keeps
	-- an item's start within 20 ms of the last).
	DEAL_STAGGER = 0.03,
	DEAL = 0.36,
	-- Px above its place a piece that travels by itself (a button row, a plate, a line of words) starts.
	PIECE_DROP = 16,
	-- A number counts up from nothing over this, from its row's start.
	COUNT = 0.45,
	-- Stars light one after another this far apart, from their row's start.
	STAR_STEP = 0.05,
	-- What a screen shows off on its stage (an avatar, a gun, an enemy) drops onto it after its panel.
	SUBJECT_DELAY = 0.12,
	SUBJECT_DROP = 30,
	-- EXIT is the way out, so it never waits for what the screen shows: it drops in with the first panel, at one moment
	-- on every screen, and lands quickly (the user, 2026-11-30: landing last at 0.84 s it came "so slow and late").
	EXIT_DELAY = 0.06,
	EXIT_IN = 0.3,
	OUT = 0.22,
	-- Px everything is lifted as it goes.
	LIFT = 14,
	-- Every gesture of an open is over by now.
	SETTLED = 1.6,
})
ScreenMotion.Timing = Timing
-- How long a screen is still drawn after it is shut, for its way out.
ScreenMotion.LEAVE_SECONDS = Timing.OUT + 0.05
-- A piece dealt or leaving is out of the renderer (`Visible` false) under this share of its size: its strokes and
-- baked edges still draw a speck at a UIScale of 0.001 (UI.md, "Out of the renderer under 6% of its size").
ScreenMotion.SHOWN_FROM = 0.06

local Progress = Motion.Progress
local Decelerate = Motion.Decelerate
local Accelerate = Motion.Accelerate
local Out = Motion.Out

-- 0 to 1: how much of a piece shows. In, its fade on the clock after `delay` (UI.md 5o: a fade never rides its move);
-- out, one even fade for everything from the shut's first frame.
function ScreenMotion.Shown(isOpen: boolean, elapsed: number, delay: number?): number
	if isOpen then return Out(Progress(elapsed, delay or 0, Timing.FADE)) end
	return 1 - Progress(elapsed, 0, Timing.OUT)
end

-- 0 to 1: how far along its way in a piece is, decelerating after `delay`; held at 1 while the screen shuts, so a
-- piece on a panel leaves with it.
function ScreenMotion.Arrived(isOpen: boolean, elapsed: number, delay: number?, seconds: number?): number
	if not isOpen then return 1 end
	return Decelerate(Progress(elapsed, delay or 0, seconds or Timing.IN))
end

-- Px to add to a panel's (or a piece's) Y: above its place by `travel` (Timing.DROP by default) coming in, lifted by
-- the one shared LIFT going out. Always 0 or less.
function ScreenMotion.Drop(isOpen: boolean, elapsed: number, delay: number?, travel: number?): number
	if isOpen then return -(travel or Timing.DROP) * (1 - Decelerate(Progress(elapsed, delay or 0, Timing.IN))) end
	return -Timing.LIFT * Accelerate(Progress(elapsed, 0, Timing.OUT))
end

-- 1 to 0: how far EXIT (Components.Exit) still has to come. It shrinks away on the shut's own clock.
function ScreenMotion.Gone(isOpen: boolean, elapsed: number, delay: number?): number
	if isOpen then return 1 - Decelerate(Progress(elapsed, delay or Timing.EXIT_DELAY, Timing.EXIT_IN)) end
	return Accelerate(Progress(elapsed, 0, Timing.OUT))
end

-- 0 to 1: the light's travel across a panel that started rising at `delay` (Components.Sheen); none while shutting.
function ScreenMotion.Landed(isOpen: boolean, elapsed: number, delay: number?): number
	if not isOpen then return 0 end
	return Progress(elapsed, (delay or 0) + Timing.IN - Timing.SHEEN_LEAD, Timing.SHEEN)
end

-- 0 to 1: a piece of a panel's content (a row of a details panel, a card) arriving from `at` over DEAL, decelerating;
-- held at 1 while the screen shuts. Drawn as a drop of PIECE_DROP and a fade, or a grow for a card or a button.
function ScreenMotion.Piece(isOpen: boolean, elapsed: number, at: number): number
	if not isOpen then return 1 end
	return Decelerate(Progress(elapsed, at, Timing.DEAL))
end

-- 0 to 1: a number counting up from nothing from `at` (ease out: fast off nothing, slow onto its value); held at 1
-- while the screen shuts.
function ScreenMotion.Count(isOpen: boolean, elapsed: number, at: number): number
	if not isOpen then return 1 end
	return Out(Progress(elapsed, at, Timing.COUNT))
end

-- Px to add to a title's X: TITLE_SLIDE left of its place from `at`, decelerating onto it over TITLE; 0 while the
-- screen shuts (it leaves with its panel). Its fade is `Shown(isOpen, elapsed, at)`.
function ScreenMotion.Title(isOpen: boolean, elapsed: number, at: number): number
	if not isOpen then return 0 end
	return -Timing.TITLE_SLIDE * (1 - Decelerate(Progress(elapsed, at, Timing.TITLE)))
end

-- 0 to 1: how much of a title's rule is drawn, from its left end, RULE_LAG after the title at `at`; whole while the
-- screen shuts.
function ScreenMotion.Rule(isOpen: boolean, elapsed: number, at: number): number
	if not isOpen then return 1 end
	return Decelerate(Progress(elapsed, at + Timing.RULE_LAG, Timing.RULE))
end

-- Where panel `order` (1 the first) starts.
function ScreenMotion.PanelDelay(order: number): number
	return Timing.PANEL_STAGGER * (order - 1)
end

-- Where the card at `row`, `column` (1 the first of each) starts after its panel's `delay`: one wave from the top left
-- corner, so a grid fills along its diagonals and a column from its top. `step` (DEAL_STAGGER by default) is the wave's
-- pace; a long list caps where it starts with `cap` so the last card is not kept waiting.
function ScreenMotion.Deal(delay: number, row: number, column: number?, step: number?, cap: number?): number
	local wave = (step or Timing.DEAL_STAGGER) * ((row - 1) + ((column or 1) - 1))
	return delay + Timing.DEAL_DELAY + (if cap then math.min(wave, cap) else wave)
end

return ScreenMotion
