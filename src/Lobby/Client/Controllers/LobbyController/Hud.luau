--!nonstrict
-- The lobby's HUD (UIMatt.md, Lobby HUD), on the designer's drawn rects at 1080: the rail of five cards on the right
-- (he drew it on the left, which a touch screen's thumbstick takes: one place on every device) and
-- WEAPONS / PLAY / CHARACTER along the bottom, and the top row (BuildTop, a gui of its own over the lobby's screens): the
-- Gems counter top centre, docked at the right on the classes and weapons pages, and the level plate left of it. The screens not
-- built yet (and the counter's +) are drawn and answer the hand but do nothing; INVITE FRIENDS opens Roblox's invite,
-- and PLAY puts the player on a pad. The daily rewards and spins are on the top bar's Daily button (init).
--
-- The pieces slide in from their nearest edge when the lobby opens, the action row first, each catching the light as
-- it lands; then the XP bar and the Gems roll up to the profile. Every gesture timed from a stamp reads state.Now,
-- which init ticks only while one runs; the hand's reactions are vide springs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local EmoteButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteButton)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Twinkle = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Twinkle)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local Emotes = require(script.Parent.Emotes)
local Types = require(script.Parent.Types)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)

local create = vide.create
local derive = vide.derive
local spring = vide.spring
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- His drawn rects (outer, edge included) in px at 1920 x 1080, each from the edge it hangs on. The HUD stands under
-- Roblox's top bar.
local Layout = table.freeze({
	-- The level plate, laid out at his size and drawn at the top row's height (the + square's), LEVEL_GAP left of the
	-- Gems counter: wide, so the two read as different things (the user's reference: 58 px at 768 tall, ~86 at 1080).
	-- Where that would run under Roblox's buttons on the left, the gap closes to LEVEL_GAP_MIN first, then the whole row
	-- steps right into the top bar's free strip (as far as LEVEL_CLEAR short of our icons on the right), and only then
	-- the plate shrinks, to stop LEVEL_CLEAR short of Roblox's buttons, its Notice counted (PLATE_CLEAR).
	-- Inside it the level badge (a square flush with its left end), LV's top and the level's middle on it, the level
	-- picture's middle and longer side, XP, the count's right edge, the bar, its corner and the ticks along it.
	LEVEL_GAP = 86,
	LEVEL_GAP_MIN = 40,
	LEVEL_CLEAR = 16,
	LEVEL_SIZE = Vector2.new(474, 80),
	BADGE = 80,
	BADGE_LV = 9,
	BADGE_LV_TEXT = 18,
	BADGE_NUMBER = 47,
	BADGE_NUMBER_TEXT = 44,
	-- Three digits at 44 run past the badge's face.
	BADGE_NUMBER_TEXT_LONG = 33,
	RANK = Vector2.new(115, 24),
	RANK_PICTURE = 32,
	XP = Vector2.new(136, 13),
	XP_TEXT = 23,
	COUNT_RIGHT = 456,
	BAR = Vector2.new(100, 45),
	BAR_SIZE = Vector2.new(356, 20),
	BAR_CORNER = 6,
	BAR_TICKS = 4,
	-- The plate opens the level rewards, and its Notice (as a rail card's, 40) has its middle on the badge's bottom left
	-- corner: the plate's top stands 10 px under the screen's, where a chip on its top corner would be cut off.
	LEVEL_NOTICE = Vector2.new(0, 80),
	LEVEL_NOTICE_SIZE = 40,
	-- The Gems counter, in its own gui from the SCREEN's top (it stands up in Roblox's top bar strip): its middle,
	-- centred across the top (docked on the classes and weapons pages, where each page says: Hud's gemsCounter); his
	-- coin pill, its gem's middle and longer side and its number's left; his + square, PLUS_GAP right of the pill, and
	-- its cross.
	-- Grown from his 225 x 62 pill, 28 px count and 67 px +: on a phone his counter was two thirds of Survive a Million
	-- Monkeys' (whose count reads 16,698 at 22 px there).
	COUNTER_MIDDLE = 50,
	PILL_SIZE = Vector2.new(300, 80),
	GEM = Vector2.new(70, 40),
	GEM_PICTURE = 56,
	GEMS_TEXT_LEFT = 118,
	PILL_TEXT_TOP = 20,
	PILL_TEXT = 38,
	PLUS_GAP = 18,
	PLUS_SIZE = 80,
	PLUS_ARM = Vector2.new(28, 9),
	-- The rail, on the left (the invite card and the gift toast have the right): SHOP, ORDERS, INDEX and LAB in two
	-- columns read left to right (the daily ones went to the top bar), and INVITE FRIENDS a line across both under
	-- them. A card is 150 x 156: at his 119 its word drew under 5 pt on a phone, and five that size do not fit one
	-- column over Roblox's thumbstick, whose top stands at about 760 of 1080 on phones. 40 px between pieces: the
	-- Notice over a card's top left corner hangs 20 out, and the neighbour's brackets reach 15 under the hand. The
	-- rail's left from the screen's left; each card's column and row; the line's height; the rail centred on the
	-- screen's middle, or on a touch screen hung from the top of the HUD (under Roblox's top bar).
	CARD_LEFT = 48,
	CARD = Vector2.new(150, 156),
	CARD_GAP = 40,
	CARD_CELLS = { Vector2.new(0, 0), Vector2.new(1, 0), Vector2.new(0, 1), Vector2.new(1, 1), Vector2.new(0, 2) },
	CARD_ROWS = 2,
	WIDE_HEIGHT = 100,
	TOUCH_RAIL_TOP = 40,
	-- A tablet draws the HUD big under the same bar, so the top row reaches lower than the bar: the rail hangs this far
	-- under the row there, the plate's Notice and a card's own (each half of 40) in it.
	TOUCH_RAIL_ROW = 44,
	-- A card's picture's longer side.
	CARD_PICTURE = 80,
	-- The cards' one-word names, bigger than a card's own (ItemCard's 21 read as small: the user, 2026-12-20).
	CARD_TITLE = 28,
	-- The action row: each slab's left from the screen's middle, their bottom from the screen's bottom.
	-- Each slab is laid out at his size inside and drawn at its spec's Scale: PLAY up, WEAPONS and CHARACTER down, so
	-- PLAY is the one the eye lands on. Their middles from the screen's middle and their bottoms on one line. 58 px
	-- between their drawn edges (UI.md's reach check): the worst case is PLAY under the hand while the Notice on
	-- CHARACTER's corner, 19 px out past its edge, is still popping in; the row stays symmetric.
	SLAB_MIDDLES = { -420, 0, 420 },
	SLAB_SCALES = { 0.86, 1.12, 0.86 },
	SLAB_BOTTOM = 22,
	SLAB_SIZE = Vector2.new(366, 101),
	-- The words at 44 and 72, not his 34 and 58: his WEAPONS drew 8 pt on a phone, a third of Survive a Million
	-- Monkeys' on the same screen.
	SLAB_TEXT = 44,
	-- PLAY's word alone, centred, filling the face.
	PLAY_TEXT = 72,
	-- A Notice's middle and side on a rail card and on a slab (laid out at his size, so drawn at the slab's scale): its
	-- middle exactly on the button's top left corner, over the bracket's corner (the user's placement), clear of the
	-- picture.
	CARD_NOTICE = Vector2.new(0, 0),
	CARD_NOTICE_SIZE = 40,
	SLAB_NOTICE = Vector2.new(0, 0),
	SLAB_NOTICE_SIZE = 48,
	-- On a pad, the button that opens it: inside a rail card's top right corner, as the match's cards wear their keys (a
	-- sticker standing out past the card would hang off the screen's edge), and on a slab its middle on the top right
	-- corner (at the slab's scale). The notice has the top left.
	CARD_PAD_KEY = 28,
	CARD_PAD_INSET = 12,
	SLAB_PAD_KEY = 40,
})

-- The rail's width and height, the line under the cards included.
local RAIL_WIDTH = Layout.CARD.X * 2 + Layout.CARD_GAP
local RAIL_HEIGHT = Layout.CARD_ROWS * (Layout.CARD.Y + Layout.CARD_GAP) + Layout.WIDE_HEIGHT

-- His colours that are not in the Palette: the slabs' flat faces and his pill's glow at rest.
local SLAB_GOLD = Color3.fromRGB(217, 160, 56)
local SLAB_GREEN = Color3.fromRGB(15, 157, 99)
local PILL_GLOW = 0.62
-- The XP bar: its fill in the gloss Pink slab's ramp (lit top, the pink a third down, deep bottom), the pale pink of
-- that slab's edge for the light at its head and what a gain has still to fill, and its track sunk into the plate
-- (darkest under its top edge).
local FILL_KEYS = table.freeze({
	{ 0, Color3.fromRGB(255, 122, 184) },
	{ 0.35, Palette.Pink },
	{ 1, Color3.fromRGB(196, 19, 95) },
})
local FILL_LIGHT = Color3.fromRGB(255, 176, 210)
local TRACK_KEYS = table.freeze({
	{ 0, Color3.fromRGB(6, 4, 14) },
	{ 1, Color3.fromRGB(30, 22, 58) },
})
-- The chips a gain throws: the game's gem blue (the colour of the Gems that fly into the pill), a lifted shade of it
-- and white.
local GEM_BLUE = Theme.Color.Gem
local GEM_LIGHT = Color3.fromRGB(190, 238, 255)
-- The INDEX card, a sixth colour after his five: his red slab's face.
local INDEX_RED = Color3.fromRGB(230, 60, 72)
-- How faint the slabs' glow is at rest, as his.
local SLAB_GLOW_TRANSPARENCY = 0.55

-- What waits behind a button, worn as a Notice: the index's discoveries, the finished orders, a brew and the level
-- rewards ("!"), and a gun or a class ability the Gems held can pay for (the up arrow). The button also calls for it in
-- light.
type TNotice = "Index" | "Orders" | "Lab" | "Weapons" | "Classes" | "Levels"

-- A rail card: its word, its picture (Icons.Pictures), its accent (and its glow where his is not the accent), the
-- action's name in TLobbyActions (nil: nothing to open yet), and what waits behind it.
type TCardSpec = {
	Name: string,
	Picture: string,
	Accent: Color3,
	Glow: Color3?,
	Action: string?,
	Notice: TNotice?,
	-- The pad's button for it (Hud.PAD_KEYS).
	PadKey: Enum.KeyCode,
}
-- A slab: its word, its face, its picture (nil: the word alone) with the picture's longer side, its drawn width (the
-- alpha box of Assets/ui/rendered/<name>.png, which the sheet centres in its cell), its middle's height and the gap to
-- the word, the word's size and its letters' tracking (his are spaced out), the action's name in TLobbyActions (nil:
-- nothing to open yet), IsPlay for PLAY's own life (its call, its launch, its refusal), and what waits behind it.
type TSlabSpec = {
	Name: string,
	Face: Color3,
	Picture: string?,
	PictureSize: number?,
	PictureWidth: number?,
	PictureY: number?,
	Gap: number?,
	TextSize: number,
	Tracking: number,
	Action: string?,
	IsPlay: boolean?,
	Notice: TNotice?,
	PadKey: Enum.KeyCode,
}

-- The rail, top to bottom.
local CARDS: { TCardSpec } = table.freeze({
	{
		Name = "SHOP",
		PadKey = Enum.KeyCode.DPadUp,
		Picture = EIcons.ShoppingBag,
		Accent = Palette.Gold,
		Action = "OpenShop",
	},
	{
		Name = "ORDERS",
		PadKey = Enum.KeyCode.DPadRight,
		Picture = EIcons.Scroll,
		Accent = Palette.Steel,
		Action = "OpenOrders",
		Notice = "Orders",
	},
	{
		Name = "INDEX",
		PadKey = Enum.KeyCode.DPadDown,
		Picture = EIcons.MonsterBook,
		Accent = INDEX_RED,
		Action = "OpenIndex",
		Notice = "Index",
	},
	{
		Name = "LAB",
		PadKey = Enum.KeyCode.DPadLeft,
		Picture = EIcons.Flask,
		Accent = Palette.Violet,
		Action = "OpenLab",
		Notice = "Lab",
	},
	{
		Name = "INVITE FRIENDS",
		PadKey = Enum.KeyCode.ButtonX,
		Picture = EIcons.AddFriend,
		Accent = Palette.Green,
		-- His invite card glows pink, not green.
		Glow = Palette.Pink,
		Action = "InviteFriends",
	},
})
-- The row, left to right.
local SLABS: { TSlabSpec } = table.freeze({
	{
		Name = "WEAPONS",
		PadKey = Enum.KeyCode.ButtonL1,
		Face = SLAB_GOLD,
		Picture = EIcons.Rifle,
		PictureSize = 55,
		PictureWidth = 55,
		PictureY = 50,
		Gap = 8,
		TextSize = Layout.SLAB_TEXT,
		Tracking = 1,
		Action = "OpenWeapons",
		Notice = "Weapons",
	},
	-- In his MENU's place and face.
	{
		Name = "PLAY",
		PadKey = Enum.KeyCode.ButtonY,
		Face = Palette.Pink,
		TextSize = Layout.PLAY_TEXT,
		Tracking = 4,
		Action = "Play",
		IsPlay = true,
	},
	{
		Name = "CHARACTER",
		PadKey = Enum.KeyCode.ButtonR1,
		Face = SLAB_GREEN,
		Picture = EIcons.Helmet,
		PictureSize = 50,
		PictureWidth = 39,
		PictureY = 48,
		Gap = 10,
		TextSize = Layout.SLAB_TEXT,
		Tracking = 1,
		Action = "OpenClasses",
		Notice = "Classes",
	},
})

-- Seconds from the lobby opening: each piece's start, how long it slides, and the light crossing it as it lands. The
-- row leads, PLAY first; the plates and the rail follow.
local Arrive = table.freeze({
	SLIDE = 0.5,
	SHEEN = 0.6,
	-- The sheen starts this far before the slide lands, so it is crossing as the piece settles.
	SHEEN_LEAD = 0.12,
	SLABS = { 0.08, 0, 0.08 },
	LEVEL = 0.12,
	-- The counter, and its gem tumbling in after it.
	COUNTER = 0.2,
	GLYPH = 0.3,
	CARDS = { 0.18, 0.25, 0.32, 0.39, 0.46 },
	-- A slab the tutorial shows for the first time lands this long after it sets off, with a pop this big.
	SHOWN_LANDS = 0.2,
	SHOWN_POP = 0.16,
	-- How far each piece starts past its rest, in px: off the screen's edge, glow included.
	FROM_BOTTOM = 220,
	FROM_TOP = 190,
	-- The rail's two columns come in together from past the screen's left edge, the inner one's glow included.
	FROM_RAIL = 460,
	-- A screen opening over the HUD sends the pieces it covers off the way they came, accelerating, LEAVE_STAGGER of
	-- their entrance delays apart. Once it starts to shut they come back decelerating, after its own pieces have cleared
	-- the edges, RETURN_STAGGER apart: the player is waiting on them, so the return is quicker than the entrance.
	LEAVE = 0.24,
	LEAVE_STAGGER = 0.3,
	RETURN_DELAY = 0.08,
	RETURN = 0.3,
	RETURN_STAGGER = 0.4,
})
-- The rolls (XP and Gems): how long they run, and how much of their pace is kept to the landing (0.35t + 0.65t²
-- arrives at 1.65 of its average speed, so the numbers are pulled into the landing rather than crawling onto it).
local Roll = table.freeze({
	SECONDS = 1.1,
	LINEAR = 0.35,
})
-- The level plate's life. A gain lights what it will fill at once (the band, pale) and the fill runs into it with a light
-- riding its head; XP flown in (state.XpHeld) lifts the glows while it lands; a gain that lands punches the count and
-- washes the fill white. Closing on a level the bar charges (the head and the glows grow over the last CHARGE_FROM of
-- it). A level crossed: the bar flashes white, the full fill drains off to the right as the next level's climbs in
-- under it, and the badge pops and flashes white over its number, the new one punched in from big (an old one shrinking
-- away under it read as both at once), sends one ring off its edge and throws chips. Every beat is a critically damped spring: a readout returns without
-- a wobble.
local XpBar = table.freeze({
	HEAD = 22,
	HEAD_CHARGED = 40,
	CHARGE_FROM = 0.75,
	BAND_TRANSPARENCY = 0.62,
	TICK_TRANSPARENCY = 0.84,
	TICK_INSET = 5,
	-- The track sunk into the plate (shaded under its top, a faint light along its bottom) and the fill's own rim lights.
	TRACK_SHADE = 0.35,
	TRACK_LIP = 0.86,
	FILL_LIP = 0.4,
	FILL_UNDER = 0.6,
	-- The gloss slab's corner, which the badge's flash takes.
	BADGE_CORNER = 6,
	FED_PERIOD = 0.12,
	-- The glows at rest and how much a gain (or XP landing) and a charge light them.
	PLATE_GLOW = 0.88,
	BADGE_GLOW = 0.55,
	FILL_GLOW = 0.75,
	GLOW_LIT = 0.35,
	GLOW_CHARGED = 0.25,
	FILL_GLOW_BLUR = 14,
	-- A gain landing: the count grows this share and the fill washes this white.
	LAND_PERIOD = 0.35,
	COUNT_POP = 0.22,
	FILL_FLASH = 0.6,
	-- A level: the bar's and the badge's flash (and the badge's glow surging with it), the full fill's drain, and the
	-- pop that grows the badge and punches the number in from big and faint; the badge swells a little as it charges.
	FLASH_PERIOD = 0.5,
	FLASH = 0.85,
	BADGE_FLASH = 0.75,
	BADGE_SURGE = 0.45,
	DRAIN_PERIOD = 0.45,
	POP_PERIOD = 0.45,
	BADGE_POP = 0.16,
	NUMBER_POP = 0.7,
	NUMBER_FADE = 0.75,
	CHARGE_SWELL = 0.04,
	-- The ring: the badge's own shape growing RING_REACH px, RING_LINE px, its corner the overlays' 8.
	RING_LINE = 3,
	RING_REACH = 26,
	RING_PERIOD = 0.55,
	RING_CORNER = 8,
})
-- A burst of chips (chips()): how many, the fan they are thrown across in degrees clockwise from the right, how far from
-- the middle they are born and the least and most they fly from there, and their colours in turn.
type TChipSpec = {
	Count: number,
	FanFrom: number,
	FanTo: number,
	Born: number,
	ReachMin: number,
	ReachMax: number,
	Colors: { Color3 },
}
-- What a slab and its glyph do under the hand: the glyph grows this share with the rise; a press that goes through
-- pops the glyph and throws it up this far, WEAPONS's rifle kicks back.
local Gesture = table.freeze({
	GLYPH_RISE = 0.12,
	GLOW_LIT = 0.35,
	HOP = 7,
	HOP_PERIOD = 0.32,
	HOP_DAMPING = 0.45,
	KICK = Vector2.new(-9, 2),
	KICK_TURN = 14,
	KICK_PERIOD = 0.3,
	KICK_DAMPING = 0.5,
	-- A button's call while something waits behind it: its glow is lit this much and the light crosses it in CALL_SHEEN
	-- seconds each time init calls, and its Notice calls with it. The buttons call one after another down the rail and
	-- along the row, NOTICE_STAGGER apart, so they read as a wave rather than one blink.
	CALL_GLOW = 0.3,
	CALL_SHEEN = 0.6,
	NOTICE_STAGGER = 0.09,
	-- A Notice pops in once its button has landed and caught the light, this long after.
	NOTICE_AFTER = 0.15,
})
-- Each Notice's place in the wave, and the last place.
local NOTICE_ORDER = table.freeze({ Orders = 0, Index = 1, Lab = 2, Weapons = 3, Classes = 4, Levels = 5 })
local NOTICE_LAST = 5
-- PLAY's life, every beat a curve of the clock from its stamp. Every few seconds (init's call) the light crosses it
-- and its glow swells CALL_GLOW. A press launches it: the face flashes white, its glow surges and one white ring
-- leaves the slab; the HUD then steps aside for the pad. A press the server refused (no pad free) shakes it SHAKE px.
local Play = table.freeze({
	CALL_SHEEN = 0.7,
	CALL_GLOW = 0.3,
	-- Squared as it fades: a hit of white, gone before the face reads as pale.
	FLASH = 0.6,
	FLASH_SECONDS = 0.2,
	-- The glow's surge fades with the ring, over RING_SECONDS.
	SURGE = 0.45,
	RING_REACH = 30,
	RING_LINE = 3,
	RING_SECONDS = 0.5,
	SHAKE = 10,
	SHAKE_SECONDS = 0.4,
})
-- The launch's longest beat: where its clock (playBeats) stops.
local LAUNCH_SECONDS = math.max(Play.FLASH_SECONDS, Play.RING_SECONDS)
-- The Gems counter's life. The pill swells PILL_SWELL while Gems land in it and the gem GLYPH_SWELL, and its glow
-- climbs; a roll that lands punches it (the gem harder, it is what was paid), and a gain also flashes the pill white,
-- rattles the gem, sends one ring off the pill and throws CHIPS chips out of the gem. Gems spent squeeze the gem as the
-- count starts down. Every few seconds the light catches the gem (a twinkle at its top right).
local Counter = table.freeze({
	-- Docked, the counter keeps this far over the pages' panels (their brackets reach 6 out, his glow a little more).
	DOCK_CLEAR = 14,
	FED_PERIOD = 0.12,
	-- The glide between the top centre and the right as the classes or weapons page opens or shuts: critically
	-- damped, so it settles onto the slot with no overshoot.
	DOCK_PERIOD = 0.5,
	PILL_SWELL = 0.06,
	GLYPH_SWELL = 0.2,
	-- The gem falls in from this far above, turned this far back, at this share of its size.
	GLYPH_DROP = 30,
	GLYPH_SPIN = -140,
	GLYPH_FROM = 0.4,
	-- How much brighter the pill's glow is while Gems pour in.
	GLOW_LIT = 0.4,
	FLASH_PERIOD = 0.35,
	FLASH = 0.55,
	RATTLE = 16,
	RATTLE_PERIOD = 0.42,
	RATTLE_DAMPING = 0.3,
	SQUEEZE = 0.22,
	SQUEEZE_PERIOD = 0.28,
	SQUEEZE_DAMPING = 0.5,
	-- The burst's clock: a critically damped spring thrown from 0 toward BURST_END at BURST_SPEED, read until it passes
	-- 1 (0.69 s, half its travel in the first 0.2).
	BURST_PERIOD = 2,
	BURST_END = 1.2,
	BURST_SPEED = 3,
	-- The ring: the pill's own shape growing RING_REACH px, RING_LINE px, gone by RING_LIFE of the burst.
	RING_REACH = 22,
	RING_LIFE = 0.6,
	RING_LINE = 3,
	-- Chips: CHIPS of them across a fan in degrees clockwise from the right (from down and a little right, round the
	-- left, to up), born this far from the gem's middle (past its edge), thrown REACH_MIN to REACH_MAX further, falling
	-- FALL px by the end; CHIP_MIN to CHIP_MAX px, spun up to CHIP_SPIN degrees over the life.
	CHIPS = 9,
	FAN_FROM = 60,
	FAN_TO = 265,
	CHIP_BORN = 24,
	REACH_MIN = 30,
	REACH_MAX = 62,
	FALL = 14,
	CHIP_MIN = 8,
	CHIP_MAX = 13,
	CHIP_SPIN = 240,
	-- The twinkle: where on the gem's box (its top right), its arms' length and width, its spring's period, and the
	-- amount under which it is put out.
	TWINKLE_AT = Vector2.new(0.78, 0.2),
	TWINKLE_ARM = 34,
	TWINKLE_WIDTH = 3,
	TWINKLE_PERIOD = 0.55,
	TWINKLE_FLOOR = 0.12,
})
-- The chips a Gems gain throws out of the gem, and the ones a level throws off the badge: down and to the sides, never
-- up into Roblox's buttons, in the bar's pinks, white and the caption's gold.
local GEM_CHIPS: TChipSpec = table.freeze({
	Count = Counter.CHIPS,
	FanFrom = Counter.FAN_FROM,
	FanTo = Counter.FAN_TO,
	Born = Counter.CHIP_BORN,
	ReachMin = Counter.REACH_MIN,
	ReachMax = Counter.REACH_MAX,
	Colors = table.freeze({ Palette.White, GEM_BLUE, GEM_LIGHT }),
})
local LEVEL_CHIPS: TChipSpec = table.freeze({
	Count = 12,
	FanFrom = 35,
	FanTo = 195,
	-- Flung far apart, or the twelve land on one arc and read as a dotted ring round the badge.
	Born = 44,
	ReachMin = 18,
	ReachMax = 84,
	Colors = table.freeze({ Palette.White, Palette.Pink, FILL_LIGHT, Palette.Gold }),
})

local Hud = {}

-- For LobbyController, whose main chunk has no local left to require them.
Hud.Guide = lobbyGuide
Hud.Emotes = Emotes

-- The pad's buttons that open the lobby's cards and slabs while no screen is up: each one's key and action name.
local padKeys: { { Key: Enum.KeyCode, Action: string } } = {}
for _, spec in CARDS do
	if spec.Action then table.insert(padKeys, table.freeze({ Key = spec.PadKey, Action = spec.Action })) end
end
for _, spec in SLABS do
	if spec.Action then table.insert(padKeys, table.freeze({ Key = spec.PadKey, Action = spec.Action })) end
end
Hud.PAD_KEYS = table.freeze(padKeys)

-- Whether a pad's button does something else where the player stands (LobbyController: the range's guns and abilities).
-- Reads a vide source.
Hud.IsKeyTaken = function(_key: Enum.KeyCode): boolean
	return false
end

-- A button's key for its picture: none while it is taken, or the range showed Y on PLAY and on the ultimate it casts.
local function freeKey(key: Enum.KeyCode): () -> Enum.KeyCode?
	return function(): Enum.KeyCode?
		return if Hud.IsKeyTaken(key) then nil else key
	end
end

-- Design px off the screen's right edge the HUD takes, for the debug readout to stand left of: the rail is on the left.
Hud.RAIL_CLEAR = 0

-- The HUD's scale, its top row's included: his 1080 fitted to the screen's whole height, as the match's HUD is, within
-- Theme's bounds. Fitted to the height under Roblox's top bar it drew everything 15% smaller on a phone, whose bar is
-- 58 of its 394 points.
-- Each system as the player knows it (Hud.ClosedWord).
-- Whole sentences, each translated as one (TopNotice draws its line through T).
local CLOSED_LINES = table.freeze({
	[ESystems.BlackMarket] = Translate.Mark("The Web of Fortune is closed for now."),
	[ESystems.MutationLab] = Translate.Mark("The Mutation Lab is closed for now."),
	[ESystems.LevelRewards] = Translate.Mark("This screen is closed for now."),
	[ESystems.FreeRewards] = Translate.Mark("This screen is closed for now."),
	[ESystems.Codes] = Translate.Mark("Codes are closed for now."),
	[ESystems.Donations] = Translate.Mark("Donating is closed for now."),
} :: { [string]: string })

-- What the lobby says in place of opening a screen whose system is switched off live (SwitchesCore), nil while it is on.
-- Here for LobbyController, whose main chunk has no local left to require either module.
function Hud.ClosedWord(system: string): string?
	if SwitchesCore.IsSystemOn(system) then return nil end
	return CLOSED_LINES[system] or Translate.Mark("This is closed for now.")
end

function Hud.ScaleFor(viewportHeight: number): number
	return Theme.HudScale(viewportHeight)
end

-- Where a roll from `from` to `to` stamped at `at` stands at `now`.
function Hud.Rolled(from: number, to: number, at: number, now: number): number
	local t = Progress(now, at, Roll.SECONDS)
	return from + (to - from) * (Roll.LINEAR * t + (1 - Roll.LINEAR) * t * t)
end

-- How long a roll, the entrance and PLAY's beats take, so init keeps the clock ticking for them.
Hud.ROLL_SECONDS = Roll.SECONDS
Hud.ARRIVE_SECONDS = Arrive.CARDS[#Arrive.CARDS] + Arrive.SLIDE + Arrive.SHEEN
Hud.PLAY_SECONDS = math.max(LAUNCH_SECONDS, Play.SHAKE_SECONDS)
Hud.PLAY_CALL_SHEEN = Play.CALL_SHEEN
-- How long the buttons' call runs, the last Notice's included.
Hud.NOTICE_CALL_SECONDS = Notice.CALL_SECONDS + Gesture.NOTICE_STAGGER * NOTICE_LAST
-- How far down the top row (the Gems counter, the level plate) reaches, in its own 1080 units from the screen's top.
Hud.TOP_ROW_BOTTOM = Layout.COUNTER_MIDDLE + Layout.PLUS_SIZE / 2

-- The Gems counter's half width, and the level plate drawn at the row's height.
local COUNTER_HALF = (Layout.PILL_SIZE.X + Layout.PLUS_GAP + Layout.PLUS_SIZE) / 2
local ROW_SCALE = Layout.PLUS_SIZE / Layout.LEVEL_SIZE.Y
-- Roblox's top bar in the HUD's px. The HUD's page starts at its bottom, the top row at the screen's top.
function Hud.TopBar(state: Types.TLobbyState): number
	return state.TopInset() / math.max(state.Scale(), 0.01)
end

-- The touch rail's top and its hand's, on the HUD's page.
local function touchRailTop(state: Types.TLobbyState): number
	local underRow = Hud.TOP_ROW_BOTTOM + Layout.TOUCH_RAIL_ROW - Hud.TopBar(state)
	return math.round(math.max(Layout.TOUCH_RAIL_TOP, underRow))
end

-- For what stands at the top in the middle (TopNotice): where the rail and, on a touch screen, the emotes' hand beside it
-- end across, and the hand's bottom on the HUD's page.
Hud.RAIL_RIGHT = Layout.CARD_LEFT + RAIL_WIDTH
Hud.HAND_RIGHT = Hud.RAIL_RIGHT + Layout.CARD_GAP + EmoteButton.SIDE
function Hud.HandBottom(state: Types.TLobbyState): number
	return touchRailTop(state) + EmoteButton.SIDE
end

-- What the plate keeps off Roblox's buttons: its Notice hangs half its size past its left edge.
local PLATE_CLEAR = Layout.LEVEL_CLEAR + Layout.LEVEL_NOTICE_SIZE / 2 - Layout.LEVEL_NOTICE.X

-- How far right of the screen's middle the top row stands: none while the plate fits beside the counter at the
-- closest gap, or while the plate is away (a screen up: the counter alone stands in the middle); past that, as far as
-- the room right of the counter allows. On a phone Roblox's buttons take a third of
-- the strip's left half, and the plate shrank to two thirds rather than move.
local function rowShift(state: Types.TLobbyState): number
	if state.IsPlateCovered() then return 0 end
	local need = COUNTER_HALF + Layout.LEVEL_GAP_MIN + Layout.LEVEL_SIZE.X * ROW_SCALE + PLATE_CLEAR
	local short = need - state.TopbarRoom()
	if short <= 0 then return 0 end
	local spare = state.TopbarRoomRight() - COUNTER_HALF - Layout.LEVEL_CLEAR
	return math.clamp(short, 0, math.max(spare, 0))
end

-- How far a piece is off its edge, 1 gone to 0 in place: in starting `delay` after the lobby opens, decelerating.
-- `aside` is what sends it away while it is up: "Covered", any screen over the lobby; "Plate", any but the daily and
-- codes screens (the level plate, which their XP flies into); "Bare", only settings or a screen that takes the whole
-- view. Derived, so it is written only while it moves.
-- `piece` names it for the tutorial (lobbyGuide), which keeps it off its edge until it is shown.
local function awayOf(
	state: Types.TLobbyState,
	delay: number,
	aside: ("Covered" | "Plate" | "Bare")?,
	piece: string?
): () -> number
	local leaveDelay = delay * Arrive.LEAVE_STAGGER
	local returnDelay = Arrive.RETURN_DELAY + delay * Arrive.RETURN_STAGGER

	return derive(function(): number
		local now = state.Now()
		local enteredAt = state.EnteredAt()
		if piece then enteredAt = math.max(enteredAt, lobbyGuide.OpenedAt(piece)) end
		local away = 1 - Motion.Decelerate(Progress(now, enteredAt, Arrive.SLIDE, delay))
		if aside then
			local at, isAside
			if aside == "Bare" then
				at, isAside = state.BareAt(), state.IsBare()
			elseif aside == "Plate" then
				at, isAside = state.PlateCoveredAt(), state.IsPlateCovered()
			else
				at, isAside = state.CoveredAt(), state.IsCovered()
			end
			local share = if isAside
				then Motion.Accelerate(Progress(now, at, Arrive.LEAVE, leaveDelay))
				else 1 - Motion.Decelerate(Progress(now, at, Arrive.RETURN, returnDelay))
			away = math.max(away, share)
		end

		return away
	end)
end

-- A piece's slide in from `from` (px past its rest): an offset to add to its Position, nothing once it has landed.
local function arrival(
	state: Types.TLobbyState,
	delay: number,
	from: Vector2,
	aside: ("Covered" | "Plate" | "Bare")?,
	piece: string?
): () -> UDim2
	local away = awayOf(state, delay, aside, piece)
	return derive(function(): UDim2
		local t = away()
		return UDim2.fromOffset(math.round(from.X * t), math.round(from.Y * t))
	end)
end

-- The light crossing a piece as it lands: 0 to 1, and 1 at rest.
local function landing(state: Types.TLobbyState, delay: number, piece: string?): () -> number
	return derive(function(): number
		local at = state.EnteredAt()
		if piece then at = math.max(at, lobbyGuide.OpenedAt(piece)) end
		return Progress(state.Now(), at, Arrive.SHEEN, delay + Arrive.SLIDE - Arrive.SHEEN_LEAD)
	end)
end

-- For a piece in a gui of its own that comes and goes as the HUD's do (the player list): how far off its edge it is (0
-- in place, 1 gone), coming in `delay` after the lobby opens and sent off by any screen over it; and the light crossing
-- it as it lands. The caller turns the share into its own travel.
function Hud.Away(state: Types.TLobbyState, delay: number): () -> number
	return awayOf(state, delay, "Covered", "Rail")
end

function Hud.Landing(state: Types.TLobbyState, delay: number): () -> number
	return landing(state, delay, "Rail")
end

-- What waits behind a button, as the button shows it: whether it calls (lights its glow), the light crossing it on
-- the lobby's call (1 at rest), and the Notice it wears (nil when nothing can wait behind it).
type TWaiting = {
	IsCalling: () -> boolean,
	Called: () -> number,
	Chip: any,
}

local NOTHING_WAITS: TWaiting = table.freeze({
	IsCalling = function(): boolean
		return false
	end,
	Called = function(): number
		return 1
	end,
})

-- What waits behind the button `name` names, whose entrance starts `delay` after the lobby opens: its Notice, `size`
-- px with its middle at `at`, shows once the button has landed, and the button calls in its place in the wave.
local function waiting(state: Types.TLobbyState, name: TNotice?, delay: number, size: number, at: Vector2): TWaiting
	if not name then return NOTHING_WAITS end

	local function hasNewLook(): boolean
		return state.HasNewCosmetic() or state.HasNewPiece()
	end
	local isCalling = derive(function(): boolean
		if name == "Index" then return state.IndexCount() > 0 end
		if name == "Orders" then return state.OrdersReady() > 0 end
		if name == "Lab" then return state.CanBrew() end
		if name == "Weapons" then return state.CanUpgradeWeapons() end
		if name == "Levels" then return state.LevelsReady() > 0 end
		return state.CanUpgradeClasses() or hasNewLook()
	end)
	local callDelay = Gesture.NOTICE_STAGGER * NOTICE_ORDER[name]
	local landsAt = delay + Arrive.SLIDE + Gesture.NOTICE_AFTER
	local hasLanded = derive(function(): boolean
		return state.Now() >= state.EnteredAt() + landsAt
	end)

	local function chip(kind: "Upgrade" | "New", isShown: () -> boolean): Frame
		return Notice.Build({
			Kind = kind,
			Size = size,
			IsShown = function()
				return hasLanded() and isShown()
			end,
			Now = state.Now,
			CallAt = state.CallAt,
			CallDelay = callDelay,
		}, {
			Position = UDim2.fromOffset(at.X, at.Y),
		})
	end

	return {
		IsCalling = isCalling,
		Called = derive(function(): number
			if not isCalling() then return 1 end
			return Progress(state.Now(), state.CallAt(), Gesture.CALL_SHEEN, callDelay)
		end),
		-- CHARACTER leads to two things that wait, and wears one mark: what is new first, else the arrow.
		Chip = if name == "Classes"
			then {
				chip("New", hasNewLook),
				chip("Upgrade", function(): boolean
					return state.CanUpgradeClasses() and not hasNewLook()
				end),
			}
			else chip(if name == "Weapons" then "Upgrade" else "New", isCalling),
	}
end

-- ============================== Bursts ==============================

-- The same throw for the same chip every time: 0 to 1.
local function scatter(index: number, salt: number): number
	local x = math.sin(index * 12.9898 + salt * 78.233) * 43758.5453
	return x - math.floor(x)
end

-- A burst's chips, thrown off what sits with its middle at `from` as `travel` runs 0 to 1 and drawn only while it
-- does: born past its edge, flying out against drag and falling a little, spinning, shrinking and fading to nothing
-- (never a blink). Thrown across `spec`'s fan on the open side, never over a count as it lands.
local function chips(travel: () -> number, isBursting: () -> boolean, from: Vector2, spec: TChipSpec): { Frame }
	local count = spec.Count
	local colors = spec.Colors
	local pieces = table.create(count)
	for index = 1, count do
		local share = (index - 1 + (scatter(index, 1) - 0.5) * 0.8) / (count - 1)
		local angle = math.rad(Motion.Lerp(spec.FanFrom, spec.FanTo, share))
		local out = Vector2.new(math.cos(angle), math.sin(angle))
		local reach = Motion.Lerp(spec.ReachMin, spec.ReachMax, scatter(index, 2))
		local side = Motion.Lerp(Counter.CHIP_MIN, Counter.CHIP_MAX, scatter(index, 3))
		local spin = Counter.CHIP_SPIN * (2 * scatter(index, 4) - 1)
		local color = colors[index % #colors + 1]
		pieces[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local t = travel()
				local at = from + out * (spec.Born + reach * Motion.Out(t)) + Vector2.new(0, Counter.FALL * t * t)
				return UDim2.fromOffset(at.X, at.Y)
			end,
			Size = function()
				local shown = math.round(side * (1 - 0.5 * travel()))
				return UDim2.fromOffset(shown, shown)
			end,
			Rotation = function()
				return 45 + spin * travel()
			end,
			BackgroundColor3 = color,
			BackgroundTransparency = function()
				local t = travel()
				return t * t
			end,
			BorderSizePixel = 0,
			Visible = isBursting,
			ZIndex = 6,
		})
	end

	return pieces
end

-- ============================== The level plate ==============================

-- White over its whole parent as `amount` falls from 1, `peak` white at most, squared so it is a hit of white and gone,
-- and out of the renderer once it is.
local function flashLayer(name: string, amount: () -> number, peak: number, corner: UICorner, zIndex: number): Frame
	return create("Frame")({
		Name = name,
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = zIndex,
		Visible = function()
			return amount() > 0.01
		end,
		BackgroundTransparency = function()
			local shown = amount()
			return 1 - peak * shown * shown
		end,
		corner,
	})
end

-- The plate's level, its bar's share and its count, rolled toward the profile's (Hud.Rolled): his LV, XP caption, count
-- and bar on a lit dark plate, the level on a pink gloss badge at its left end, the bar sunk into the plate with a gloss
-- fill (XpBar has the beats).
local function levelPlate(state: Types.TLobbyState, actions: Types.TLobbyActions): TextButton
	local arrive = arrival(state, Arrive.LEVEL, Vector2.new(0, -Arrive.FROM_TOP), "Plate", "Top")
	local landed = landing(state, Arrive.LEVEL, "Top")
	local hand = Hand.React("Operate")
	local waits = waiting(state, "Levels", Arrive.LEVEL, Layout.LEVEL_NOTICE_SIZE, Layout.LEVEL_NOTICE)
	-- The light crossing the plate: as it lands, then each time it calls for the rewards waiting behind it.
	local called = function(): number
		local light = landed()
		return if light < 1 then light else waits.Called()
	end
	-- The room from the Gems counter's left (centred at rest, its + PLUS_GAP right of its pill) to Roblox's buttons,
	-- shared by the gap and the plate.
	-- A spring, as the counter's: the row glides to the middle as the plate leaves and back as it returns.
	local shift = Hand.Spring(function(): number
		return rowShift(state)
	end, Counter.DOCK_PERIOD)
	local room = derive(function(): number
		return state.TopbarRoom() + shift() - COUNTER_HALF - PLATE_CLEAR
	end)
	local gap = derive(function(): number
		return math.clamp(room() - Layout.LEVEL_SIZE.X * ROW_SCALE, Layout.LEVEL_GAP_MIN, Layout.LEVEL_GAP)
	end)
	local fit = derive(function(): number
		return math.clamp((room() - gap()) / Layout.LEVEL_SIZE.X, 0, ROW_SCALE)
	end)

	local barWidth = Layout.BAR_SIZE.X
	local shown = derive(function(): number
		return Hud.Rolled(state.XpFrom(), state.XpTo(), state.XpAt(), state.Now())
	end)
	local level = derive(function(): number
		return math.floor(shown() + 1e-6)
	end)
	-- The bar's fill in whole px, and the XP into the level and what it takes (PrizesCore.XpOf), whole: a roll writes
	-- each step once.
	local fillPx = derive(function(): number
		return math.round((shown() - level()) * barWidth)
	end)
	local most = derive(function(): number
		return PrizesCore.XpOf(level())
	end)
	local intoLevel = derive(function(): number
		return math.floor((shown() - level()) * most() + 1e-6)
	end)
	local rolled = derive(function(): number
		return Progress(state.Now(), state.XpAt(), Roll.SECONDS)
	end)
	-- Rolling until the roll's end, the wait before a stamp in the future included: Progress reads 0 there.
	local isRolling = derive(function(): boolean
		return rolled() < 1
	end)
	local isGain = derive(function(): boolean
		return state.XpTo() > state.XpFrom()
	end)
	-- What a gain will fill on this level's bar, drawn under the fill at once: its end in whole px, the whole bar when
	-- the gain runs past the level.
	local bandPx = derive(function(): number
		if not isRolling() or not isGain() then return 0 end
		local to = state.XpTo()
		local current = level()
		return if to >= current + 1 then barWidth else math.round((to - current) * barWidth)
	end)
	-- 0 to 1 over the last CHARGE_FROM of a level the roll is about to cross.
	local charge = derive(function(): number
		if not isRolling() or state.XpTo() < level() + 1 then return 0 end
		return math.clamp((shown() - level() - XpBar.CHARGE_FROM) / (1 - XpBar.CHARGE_FROM), 0, 1)
	end)
	-- A gain's roll lights the glows up and back down as it runs, and XP flying in holds them up while it lands.
	local rollLight = derive(function(): number
		if not isGain() then return 0 end
		return Motion.Bump(rolled())
	end)
	local fed = Hand.Spring(function(): number
		return if state.XpHeld() > 0 then 1 else 0
	end, XpBar.FED_PERIOD)
	local lit = derive(function(): number
		return math.max(fed(), rollLight())
	end)

	-- A gain landing: the count's pop and the fill's wash.
	local land, strikeLand = Hand.Kick(XpBar.LAND_PERIOD, 1)
	-- A level crossed: the plate's sheen, the bar's and the badge's flash, the drain, the badge's and the number's pop.
	local punch = Hand.React("Take")
	local flash, strikeFlash = Hand.Kick(XpBar.FLASH_PERIOD, 1)
	local drain, strikeDrain = Hand.Kick(XpBar.DRAIN_PERIOD, 1)
	local pop, strikePop = Hand.Kick(XpBar.POP_PERIOD, 1)
	local numberFade = derive(function(): number
		local amount = pop()
		return XpBar.NUMBER_FADE * amount * amount
	end)
	local ring, configureRing = spring(function()
		return 1
	end, XpBar.RING_PERIOD, 1)
	local isRinging = derive(function(): boolean
		return ring() < 0.995
	end)
	local burstTravel, throwBurst = spring(function()
		return Counter.BURST_END
	end, Counter.BURST_PERIOD, 1)
	-- Derived, so the spring's slow last stretch toward BURST_END redraws nothing once the burst is over.
	local travel = derive(function(): number
		return math.min(burstTravel(), 1)
	end)
	local isBursting = derive(function(): boolean
		local t = travel()
		return t > 0 and t < 1
	end)

	local lastLevel = nil
	vide.effect(function()
		local current = level()
		vide.untrack(function()
			-- Before the roll starts the plate takes the profile's level as it is: only a crossing is celebrated.
			if lastLevel and current > lastLevel and rolled() > 0 then
				punch.Commit()
				strikeFlash(1)
				strikeDrain(1)
				strikePop(1)
				configureRing({ position = 0, velocity = 0 })
				throwBurst({ position = 0, velocity = Counter.BURST_SPEED })
			end
			lastLevel = current
		end)
	end)
	local wasRolling = false
	vide.effect(function()
		local rolling = isRolling()
		vide.untrack(function()
			if wasRolling and not rolling and isGain() then strikeLand(1) end
			wasRolling = rolling
		end)
	end)

	local ticks = table.create(Layout.BAR_TICKS)
	for index = 1, Layout.BAR_TICKS do
		ticks[index] = Components.Hairline(1, Palette.White, XpBar.TICK_TRANSPARENCY, {
			Name = "Tick",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(index / (Layout.BAR_TICKS + 1), 0, 0, XpBar.TICK_INSET),
			Size = UDim2.new(0, 1, 1, -2 * XpBar.TICK_INSET),
		}, true)
	end

	local badgeSide = Layout.BADGE
	local badgeMiddle = badgeSide / 2
	local corner = UDim.new(0, Layout.BAR_CORNER)
	return Components.Button({
		Name = "Level",
		-- Scaled from its right edge, so it shrinks away from the counter.
		AnchorPoint = Vector2.new(1, 0.5),
		Position = function()
			return UDim2.new(0.5, math.round(shift() - COUNTER_HALF - gap()), 0, Layout.COUNTER_MIDDLE) + arrive()
		end,
		Size = UDim2.fromOffset(Layout.LEVEL_SIZE.X, Layout.LEVEL_SIZE.Y),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			actions.OpenLevels()
		end,
		hand.Events,
		create("UIScale")({ Scale = fit }),
		-- Everything the hand moves, in a frame placed by its middle: the plate grows and presses from its middle, while
		-- the fit above shrinks it from its right edge.
		create("Frame")({
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = hand.Scale }),
			waits.Chip,
			-- The ring and the chips are the badge's, not carried by its pop.
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(badgeMiddle, badgeMiddle),
				Size = function()
					local grow = math.round(XpBar.RING_REACH * Motion.Out(ring()))
					return UDim2.fromOffset(badgeSide + 2 * grow, badgeSide + 2 * grow)
				end,
				BackgroundTransparency = 1,
				Visible = isRinging,
				ZIndex = 2,
				create("UICorner")({ CornerRadius = UDim.new(0, XpBar.RING_CORNER) }),
				-- Fading faster than it grows: its spring's long tail held a faint square round the badge.
				create("UIStroke")({
					Color = FILL_LIGHT,
					Thickness = XpBar.RING_LINE,
					Transparency = function()
						local left = 1 - ring()
						return 1 - left * left
					end,
					LineJoinMode = Enum.LineJoinMode.Miter,
				}),
			}),
			chips(travel, isBursting, Vector2.new(badgeMiddle, badgeMiddle), LEVEL_CHIPS),
			Components.DarkPlate({
				Brackets = true,
				BracketTransparency = 0.45,
				BracketLength = 21,
				Glow = Palette.Pink,
				GlowTransparency = function()
					local call = if waits.IsCalling() then Gesture.CALL_GLOW else 0
					return math.max(XpBar.PLATE_GLOW - XpBar.GLOW_LIT * math.max(lit(), hand.Light()) - call, 0)
				end,
			}, {
				Name = "Plate",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 3, 3),
				Components.Sheen(Hand.Sheen(punch, called), 3),
				Lettered.Picture({
					Name = "Rank",
					Picture = EIcons.Rank,
					Longest = Layout.RANK_PICTURE,
					LetterSize = Layout.XP_TEXT,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = Palette.Gold,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.RANK.X, Layout.RANK.Y),
					ZIndex = 4,
				}),
				Lettered.Words({
					Name = "Caption",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.XP.X, Layout.XP.Y + Layout.XP_TEXT / 2),
					Size = Layout.XP_TEXT,
					Color = Palette.Gold,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = "XP",
					ZIndex = 4,
				}),
				-- Lettered in the XP's gold, the level's share then its whole, faint (no rich text in two labels).
				create("Frame")({
					Name = "Count",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.fromOffset(Layout.COUNT_RIGHT, Layout.XP.Y + Layout.XP_TEXT / 2),
					AutomaticSize = Enum.AutomaticSize.XY,
					BackgroundTransparency = 1,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, math.round(Layout.XP_TEXT * 0.25)),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					create("UIScale")({
						Scale = function()
							return 1 + XpBar.COUNT_POP * land()
						end,
					}),
					Lettered.Words({
						LayoutOrder = 1,
						Text = function()
							return tostring(intoLevel())
						end,
						Size = Layout.XP_TEXT,
						Color = Palette.Gold,
						ZIndex = 4,
					}),
					Lettered.Words({
						LayoutOrder = 2,
						Text = function()
							return `/ {most()}`
						end,
						Size = Layout.XP_TEXT,
						Color = Palette.Gold,
						TextTransparency = 0.45,
						ZIndex = 4,
					}),
				}),
				create("Frame")({
					Name = "Track",
					Position = UDim2.fromOffset(Layout.BAR.X, Layout.BAR.Y),
					Size = UDim2.fromOffset(barWidth, Layout.BAR_SIZE.Y),
					vide.action(function(instance: Instance)
						actions.MarkXpBar(instance :: GuiObject)
					end),
					BorderSizePixel = 0,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = corner }),
					Components.Gradient(TRACK_KEYS),
					-- Sunk into the plate: shaded under its top edge, a faint light along its bottom.
					Components.RimLight(Color3.new(), XpBar.TRACK_SHADE, true),
					Components.RimLight(Palette.White, XpBar.TRACK_LIP, false),
					ticks,
					-- What the gain will fill, at once; the fill runs into it.
					create("Frame")({
						Name = "Band",
						Size = function()
							return UDim2.new(0, bandPx(), 1, 0)
						end,
						BackgroundColor3 = FILL_LIGHT,
						BackgroundTransparency = XpBar.BAND_TRANSPARENCY,
						BorderSizePixel = 0,
						Visible = function()
							return bandPx() > fillPx()
						end,
						ZIndex = 2,
						create("UICorner")({ CornerRadius = corner }),
					}),
					create("Frame")({
						Name = "Fill",
						Size = function()
							return UDim2.new(0, fillPx(), 1, 0)
						end,
						BorderSizePixel = 0,
						Visible = function()
							return fillPx() > 0
						end,
						ZIndex = 3,
						create("UICorner")({ CornerRadius = corner }),
						Components.Gradient(FILL_KEYS),
						create("UIShadow")({
							Name = "Glow",
							BlurRadius = UDim.new(0, XpBar.FILL_GLOW_BLUR),
							Color = Palette.Pink,
							Spread = UDim2.new(),
							Transparency = function()
								return XpBar.FILL_GLOW - XpBar.GLOW_LIT * lit() - XpBar.GLOW_CHARGED * charge()
							end,
							ZIndex = -1,
						}),
						Components.RimLight(Palette.White, XpBar.FILL_LIP, true),
						Components.RimLight(Color3.new(), XpBar.FILL_UNDER, false),
						-- The light riding the fill's head while it rolls, longer as it charges for a level: a white head
						-- fading back down the fill. Never longer than the fill, or it pokes out of the track's start.
						create("Frame")({
							Name = "Head",
							AnchorPoint = Vector2.new(1, 0),
							Position = UDim2.fromScale(1, 0),
							Size = function()
								local head = math.round(Motion.Lerp(XpBar.HEAD, XpBar.HEAD_CHARGED, charge()))
								return UDim2.new(0, math.min(head, fillPx()), 1, 0)
							end,
							BackgroundColor3 = Palette.White,
							BorderSizePixel = 0,
							Visible = isRolling,
							create("UICorner")({ CornerRadius = corner }),
							create("UIGradient")({
								Transparency = NumberSequence.new(1, 0.05),
							}),
						}),
						-- A gain landing washes the fill white.
						flashLayer("Wash", land, XpBar.FILL_FLASH, Components.Corner(Layout.BAR_CORNER), 1),
					}),
					-- A level filled: the full fill drains off to the right, white going pink, over the next level's climbing
					-- in under it.
					create("Frame")({
						Name = "Drain",
						AnchorPoint = Vector2.new(1, 0),
						Position = UDim2.fromScale(1, 0),
						Size = function()
							return UDim2.new(0, math.round(barWidth * drain()), 1, 0)
						end,
						BackgroundColor3 = function()
							return Palette.Pink:Lerp(Palette.White, drain())
						end,
						-- Fading as it goes: a last stub of it at the bar's end read as fill left behind.
						BackgroundTransparency = function()
							return 1 - drain()
						end,
						BorderSizePixel = 0,
						Visible = function()
							return drain() > 0.02
						end,
						ZIndex = 5,
						create("UICorner")({ CornerRadius = corner }),
						create("UIGradient")({
							Transparency = NumberSequence.new(0.6, 0),
						}),
					}),
					-- And the whole track flashes.
					flashLayer("Flash", flash, XpBar.FLASH, Components.Corner(Layout.BAR_CORNER), 6),
				}),
			}),
			Components.Slab({
				Kind = "Pink",
				-- Flush against the plate it heads: a round corner there let the plate's dark in at the joint.
				SquareSide = "Right",
				GlowTransparency = function()
					return math.max(
						XpBar.BADGE_GLOW
							- XpBar.GLOW_LIT * lit()
							- XpBar.GLOW_CHARGED * charge()
							- XpBar.BADGE_SURGE * flash(),
						0
					)
				end,
			}, {
				Name = "Badge",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(badgeMiddle, badgeMiddle),
				Size = UDim2.fromOffset(badgeSide, badgeSide),
				ZIndex = 3,
				create("UIScale")({
					Scale = function()
						return 1 + XpBar.BADGE_POP * pop() + XpBar.CHARGE_SWELL * charge()
					end,
				}),
				Components.Sheen(Hand.Sheen(punch, called), 3),
				flashLayer("Flash", flash, XpBar.BADGE_FLASH, Components.Corner(XpBar.BADGE_CORNER, "Right"), 3),
				Lettered.Words({
					Name = "LV",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(badgeMiddle, Layout.BADGE_LV + Layout.BADGE_LV_TEXT / 2),
					Size = Layout.BADGE_LV_TEXT,
					Color = Palette.Pink,
					Text = "LV",
					ZIndex = 5,
				}),
				-- A new level punched in from big and faint, lettered in gold; three figures drawn smaller to fit.
				Lettered.Words({
					Name = "Number",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(badgeMiddle, Layout.BADGE_NUMBER),
					Text = function()
						return tostring(level())
					end,
					Size = Layout.BADGE_NUMBER_TEXT,
					Color = Palette.Gold,
					TextTransparency = numberFade,
					ZIndex = 5,
					create("UIScale")({
						Scale = function()
							local long = if level() >= 100
								then Layout.BADGE_NUMBER_TEXT_LONG / Layout.BADGE_NUMBER_TEXT
								else 1
							return long * (1 + XpBar.NUMBER_POP * pop())
						end,
					}),
				}),
			}),
		}),
	})
end

-- ============================== The Gems counter ==============================

-- The light catching the gem: a twinkle at its top right (UI/Twinkle, the titles' sparkle too), `amount` 0 to 1.
local function twinkle(amount: () -> number): Frame
	return Twinkle.Build(amount, Counter.TWINKLE_ARM, Counter.TWINKLE_WIDTH, {
		Position = UDim2.fromScale(Counter.TWINKLE_AT.X, Counter.TWINKLE_AT.Y),
		ZIndex = 2,
	})
end

-- +: his violet-edged ink square with a white cross, beside the pill; it opens the shop on its Gems. On a pad it shrinks
-- away while the pill is docked over the classes or weapons screen, whose selection would otherwise wander onto it,
-- and grows back as the screen shuts.
local function plusButton(state: Types.TLobbyState, actions: Types.TLobbyActions): TextButton
	local hand = Hand.React("Operate")
	local isPutAway = derive(function(): boolean
		return Pad.IsActive() and state.IsGemsDocked()
	end)
	local away = Hand.Spring(function(): number
		return if isPutAway() then 1 else 0
	end, Counter.DOCK_PERIOD)
	local arms = table.create(2)
	for index, size in { Layout.PLUS_ARM, Vector2.new(Layout.PLUS_ARM.Y, Layout.PLUS_ARM.X) } do
		arms[index] = create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0, 1) }),
		})
	end

	return Components.Button({
		Name = "Add",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.fromScale(1, 0.5),
		Size = UDim2.fromOffset(Layout.PLUS_SIZE, Layout.PLUS_SIZE),
		BackgroundTransparency = 1,
		-- No stop for the pad the moment it goes, though it takes a beat to shrink.
		Selectable = function()
			return not isPutAway()
		end,
		Visible = derive(function(): boolean
			return away() < 0.99
		end),
		Activated = function()
			hand.Commit()
			actions.OpenShop("Gems")
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(1 - away(), 0)
			end,
		}),
		-- A green gloss slab beside the gold one, in the buttons' own look (the user, 2026-11-30: the counter and its +
		-- did not look like the rest).
		Components.Slab({
			Kind = "Go",
			GlowTransparency = function()
				return 0.6 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Body",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = hand.Scale }),
			Hand.WashLayer(hand, 2, 6),
			Components.Sheen(hand.Glint, 2),
			arms,
		}),
	})
end

-- The Gems counter: a gold gloss slab with our Gems and a green one for the + beside it, alone at the top centre, up in the middle of
-- Roblox's top bar strip (only its left corner and the icons on its right are taken), gliding to the right while
-- the classes or weapons page is up (init puts the top bar's icons away meanwhile). The count rolls up to the profile; Gems flown into it (state.GemsHeld) land a slice at a time while it swells and its glow climbs; a roll or the
-- last slice landing punches it, and a gain also flashes it, rattles the gem, sends one ring off it and throws chips out
-- of the gem. Gems spent squeeze the gem as the count starts down; every few seconds the light catches the gem.
local function gemsCounter(state: Types.TLobbyState, actions: Types.TLobbyActions): Frame
	local pill = Layout.PILL_SIZE
	local width = pill.X + Layout.PLUS_GAP + Layout.PLUS_SIZE
	-- The counter's middle when docked, in the row's units: where the page up asks for it (over its right panel, level
	-- with its top buttons), carried from the page's 1080, fitted whole in the screen's middle at the pages' scale,
	-- to the row's, which has a floor the pages' has not. Where that would reach the panels (a screen with room above
	-- them, where panelTop raises them), it stands in the middle of the room between the screen's top and the panels.
	local docked = function(): Vector2
		local at = state.GemsDockAt()
		local pageScale = state.PageScale()
		local scale = state.Scale()
		local pageTop = state.PageTop()
		local y = pageTop + at.Y * pageScale
		local room = pageTop + (state.PanelTop() - Counter.DOCK_CLEAR) * pageScale
		if y + Layout.PLUS_SIZE / 2 * scale > room then y = room / 2 end
		return Vector2.new((at.X + state.PageSpread() - 960) * pageScale / scale, y / scale)
	end

	local dock = Hand.Spring(function()
		return if state.IsGemsDocked() then 1 else 0
	end, Counter.DOCK_PERIOD)
	local shift = Hand.Spring(function(): number
		return rowShift(state)
	end, Counter.DOCK_PERIOD)
	local arrive = arrival(state, Arrive.COUNTER, Vector2.new(0, -Arrive.FROM_TOP), "Bare", "Top")
	local landed = landing(state, Arrive.COUNTER, "Top")
	local glyphAway = derive(function(): number
		return 1 - Motion.Decelerate(Progress(state.Now(), state.EnteredAt(), Arrive.SLIDE, Arrive.GLYPH))
	end)
	local count = derive(function(): number
		return math.floor(Hud.Rolled(state.GemsFrom(), state.GemsTo(), state.GemsAt(), state.Now()) + 0.5)
	end)
	local rolled = derive(function(): number
		return Progress(state.Now(), state.GemsAt(), Roll.SECONDS)
	end)
	local isRolling = derive(function(): boolean
		return rolled() < 1
	end)
	-- A gain's roll lights the glow up and back down as it runs.
	local rollLight = derive(function(): number
		if state.GemsTo() <= state.GemsFrom() then return 0 end
		return Motion.Bump(rolled())
	end)
	local fed = Hand.Spring(function()
		return if state.IsGemsFed() then 1 else 0
	end, Counter.FED_PERIOD)

	local punch = Hand.React("Take")
	local flash, strikeFlash = Hand.Kick(Counter.FLASH_PERIOD, 1)
	local rattle, strikeRattle = Hand.Kick(Counter.RATTLE_PERIOD, Counter.RATTLE_DAMPING)
	local squeeze, strikeSqueeze = Hand.Kick(Counter.SQUEEZE_PERIOD, Counter.SQUEEZE_DAMPING)
	local glint, strikeGlint = Hand.Kick(Counter.TWINKLE_PERIOD, 1)
	local burstTravel, throwBurst = spring(function()
		return Counter.BURST_END
	end, Counter.BURST_PERIOD, 1)
	-- Derived, so the spring's slow last stretch toward BURST_END redraws nothing once the burst is over.
	local travel = derive(function(): number
		return math.min(burstTravel(), 1)
	end)
	local isBursting = derive(function(): boolean
		local t = travel()
		return t > 0 and t < 1
	end)
	local ringed = derive(function(): number
		return math.min(travel() / Counter.RING_LIFE, 1)
	end)
	-- 0 to 1 and back as the glint spring falls from 1 to rest, cut at TWINKLE_FLOOR: the spring's long tail would
	-- otherwise keep a sliver lit and rewriting for a second.
	local twinkled = derive(function(): number
		local amount = Motion.Bump(1 - glint())
		return if amount < Counter.TWINKLE_FLOOR then 0 else amount
	end)

	local function land(isGain: boolean)
		punch.Commit()
		if not isGain then return end
		strikeFlash(1)
		strikeRattle(if math.random() < 0.5 then 1 else -1)
		strikeGlint(1)
		throwBurst({ position = 0, velocity = Counter.BURST_SPEED })
	end

	local wasRolling = false
	vide.effect(function()
		local rolling = isRolling()
		vide.untrack(function()
			if wasRolling and not rolling then land(state.GemsTo() > state.GemsFrom()) end
			wasRolling = rolling
		end)
	end)
	local wasFed = false
	vide.effect(function()
		local isFed = state.IsGemsFed()
		vide.untrack(function()
			if wasFed and not isFed then land(true) end
			wasFed = isFed
		end)
	end)
	-- Gems spent: the gem gives them up as the count starts down.
	vide.effect(function()
		local at = state.GemsAt()
		vide.untrack(function()
			if at > -math.huge and state.GemsTo() < state.GemsFrom() then strikeSqueeze(1) end
		end)
	end)
	-- The light catches the gem as it lands (before the lobby opens it is still away), and whenever init calls for it.
	local hasGlyphLanded = false
	vide.effect(function()
		local isDown = glyphAway() == 0
		vide.untrack(function()
			if isDown and not hasGlyphLanded then strikeGlint(1) end
			hasGlyphLanded = isDown
		end)
	end)
	vide.effect(function()
		local at = state.GemGlintAt()
		vide.untrack(function()
			if at > -math.huge then strikeGlint(1) end
		end)
	end)

	return create("Frame")({
		Name = "Gems",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- Glides along its row between the top centre and the right.
		Position = function()
			local at = Vector2.new(shift(), Layout.COUNTER_MIDDLE):Lerp(docked(), dock())
			return UDim2.new(0.5, math.round(at.X), 0, math.round(at.Y)) + arrive()
		end,
		Size = UDim2.fromOffset(width, Layout.PLUS_SIZE),
		BackgroundTransparency = 1,
		-- One ring off the pill, its own shape growing by px; not carried by its punch.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, pill.X / 2, 0.5, 0),
			Size = function()
				local grow = math.round(Counter.RING_REACH * Motion.Out(ringed()))
				return UDim2.fromOffset(pill.X + 2 * grow, pill.Y + 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = isBursting,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Color = Palette.Gold,
				Thickness = Counter.RING_LINE,
				Transparency = ringed,
				LineJoinMode = Enum.LineJoinMode.Miter,
			}),
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = true,
			GlowTransparency = function()
				return PILL_GLOW - Counter.GLOW_LIT * math.max(fed(), rollLight())
			end,
		}, {
			Name = "Pill",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, pill.X / 2, 0.5, 0),
			Size = UDim2.fromOffset(pill.X, pill.Y),
			create("UIScale")({
				Scale = function()
					return punch.Scale() * (1 + Counter.PILL_SWELL * fed())
				end,
			}),
			Components.Sheen(Hand.Sheen(punch, landed), 3),
			-- A gain lands white across the pill.
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 3,
				Visible = function()
					return flash() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - Counter.FLASH * flash()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			chips(travel, isBursting, Layout.GEM, GEM_CHIPS),
			Lettered.Picture({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(Layout.GEM.X, Layout.GEM.Y - math.round(Counter.GLYPH_DROP * glyphAway()))
				end,
				Rotation = function()
					return Counter.GLYPH_SPIN * glyphAway() + Counter.RATTLE * rattle()
				end,
				Picture = EIcons.Gem,
				Longest = Layout.GEM_PICTURE,
				LetterSize = Layout.PILL_TEXT,
				Color = GEM_BLUE,
				ZIndex = 5,
				vide.action(function(instance: Instance)
					actions.MarkGemsGlyph(instance :: GuiObject)
				end),
				-- On top of the pill's own: the gem pops harder than the pill it sits on.
				create("UIScale")({
					Scale = function()
						return punch.Scale()
							* (1 + Counter.GLYPH_SWELL * fed())
							* (1 - Counter.SQUEEZE * squeeze())
							* Motion.Lerp(1, Counter.GLYPH_FROM, glyphAway())
					end,
				}),
				twinkle(twinkled),
			}),
			-- Lettered in the Gems' blue; it punches with the pill it sits on.
			Lettered.Words({
				Name = "Count",
				Position = UDim2.fromOffset(Layout.GEMS_TEXT_LEFT, Layout.PILL_TEXT_TOP),
				Text = function()
					return Components.Commas(count())
				end,
				Size = Layout.PILL_TEXT,
				Color = GEM_BLUE,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
		plusButton(state, actions),
	})
end

-- ============================== The rail ==============================

-- One of the rail's cards: the lobby's one card (ItemCard), its picture in its accent and its word on its band.
local function railCard(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	index: number,
	spec: TCardSpec
): TextButton
	local delay = Arrive.CARDS[index]
	local arrive = arrival(state, delay, Vector2.new(-Arrive.FROM_RAIL, 0), "Covered", "Rail")
	local landed = landing(state, delay, "Rail")
	local hand = Hand.React("Operate")
	local action = if spec.Action then (actions :: any)[spec.Action] else nil
	local waits = waiting(state, spec.Notice, delay, Layout.CARD_NOTICE_SIZE, Layout.CARD_NOTICE)
	local cell = Layout.CARD_CELLS[index]
	-- The last is the line across both columns.
	local isWide = index == #Layout.CARD_CELLS
	local size = if isWide then Vector2.new(RAIL_WIDTH, Layout.WIDE_HEIGHT) else Layout.CARD
	local x = Layout.CARD_LEFT + cell.X * (size.X + Layout.CARD_GAP) + size.X / 2
	local y = cell.Y * (Layout.CARD.Y + Layout.CARD_GAP) + size.Y / 2

	return ItemCard.Build({
		Name = spec.Picture,
		Size = size,
		IsWide = isWide,
		Position = function()
			if Pad.IsTouch() then return UDim2.fromOffset(x, touchRailTop(state) + y) + arrive() end
			return UDim2.new(0, x, 0.5, y - RAIL_HEIGHT / 2) + arrive()
		end,
		Hand = hand,
		Accent = spec.Accent,
		Glow = spec.Glow,
		Title = spec.Name,
		TitleSize = if isWide then nil else Layout.CARD_TITLE,
		GlowLift = function()
			return if waits.IsCalling() then Gesture.CALL_GLOW else 0
		end,
		Sheen = function(): number
			local light = landed()
			return if light < 1 then light else waits.Called()
		end,
		Picture = Components.Picture(spec.Picture, {
			Name = "Glyph",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Components.PictureBox(Layout.CARD_PICTURE),
		}),
		Children = {
			waits.Chip,
			Components.PadGlyph(freeKey(spec.PadKey), Layout.CARD_PAD_KEY, {
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.CARD_PAD_INSET, 0, Layout.CARD_PAD_INSET),
				ZIndex = 20,
			}),
		},
		Activated = action,
	})
end

-- ============================== The action row ==============================

-- PLAY's beats, each derived so it is written only while it moves. The launch's beats read one clock held at
-- LAUNCH_SECONDS once the launch is over, so they rest while the lobby's clock ticks for something else.
type TPlayBeats = {
	Flash: () -> number,
	Ring: () -> number,
	Surge: () -> number,
	-- A Components.Sheen's travel: 1 at rest.
	Call: () -> number,
	Shake: () -> number,
}

local function playBeats(state: Types.TLobbyState): TPlayBeats
	-- Seconds since PLAY was pressed.
	local launch = derive(function(): number
		return math.min(state.Now() - state.PlayAt(), LAUNCH_SECONDS)
	end)

	return {
		Flash = derive(function(): number
			local fade = 1 - Progress(launch(), 0, Play.FLASH_SECONDS)
			return Play.FLASH * fade * fade
		end),
		Ring = derive(function(): number
			return Progress(launch(), 0, Play.RING_SECONDS)
		end),
		Surge = derive(function(): number
			return Play.SURGE * (1 - Progress(launch(), 0, Play.RING_SECONDS))
		end),
		Call = derive(function(): number
			return Progress(state.Now(), state.PlayCallAt(), Play.CALL_SHEEN)
		end),
		Shake = derive(function(): number
			local at = state.PlayRefusedAt()
			return math.round(Play.SHAKE * Motion.Shake(Progress(state.Now(), at, Play.SHAKE_SECONDS), at))
		end),
	}
end

-- The launch's white across the face, under the word.
local function launchFlash(beats: TPlayBeats): Frame
	return create("Frame")({
		Name = "Flash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = 3,
		Visible = function()
			return beats.Flash() > 0.01
		end,
		BackgroundTransparency = function()
			return 1 - beats.Flash()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
	})
end

-- The launch's one ring, the slab's own shape growing by px; the slab's, not carried by its punch.
local function launchRing(travel: () -> number): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(Play.RING_REACH * Motion.Out(travel()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local t = travel()
			return t > 0 and t < 1
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		create("UIStroke")({
			Color = Palette.White,
			Thickness = Play.RING_LINE,
			Transparency = travel,
			LineJoinMode = Enum.LineJoinMode.Miter,
		}),
	})
end

-- A slab the tutorial shows for the first time (lobbyGuide) lands with a pop and one ring: how much it is grown, and the
-- ring, which is there only while the tutorial runs.
local function showing(state: Types.TLobbyState, piece: string, delay: number): (() -> number, () -> any)
	local pop, strikePop = Hand.Kick(Gesture.HOP_PERIOD, Gesture.HOP_DAMPING)
	local ring = vide.show(lobbyGuide.IsOn, function()
		local travel = derive(function(): number
			return Progress(state.Now(), lobbyGuide.OpenedAt(piece), Play.RING_SECONDS, delay + Arrive.SHOWN_LANDS)
		end)
		local hasLanded = derive(function(): boolean
			return travel() > 0
		end)
		vide.effect(function()
			if not hasLanded() then return end
			vide.untrack(function()
				strikePop(Arrive.SHOWN_POP)
			end)
		end)
		return launchRing(travel)
	end)

	return pop, ring
end

-- One of the row's slabs: his flat slab in its colour, its glyph and its spaced-out word.
local function slab(state: Types.TLobbyState, actions: Types.TLobbyActions, index: number, spec: TSlabSpec): TextButton
	local delay = Arrive.SLABS[index]
	local arrive = arrival(state, delay, Vector2.new(0, Arrive.FROM_BOTTOM), "Covered", spec.Name)
	local landed = landing(state, delay, spec.Name)
	local shownPop, shownRing = showing(state, spec.Name, delay)
	local hand = Hand.React("Operate")
	local hop, strikeHop = Hand.Kick(Gesture.HOP_PERIOD, Gesture.HOP_DAMPING)
	local recoil, strikeRecoil = Hand.Kick(Gesture.KICK_PERIOD, Gesture.KICK_DAMPING)
	local action = if spec.Action then (actions :: any)[spec.Action] else nil
	local size = Layout.SLAB_SIZE
	local scale = Layout.SLAB_SCALES[index]
	local middleY = -Layout.SLAB_BOTTOM - size.Y * scale / 2
	local beats = if spec.IsPlay then playBeats(state) else nil
	local waits = waiting(state, spec.Notice, delay, Layout.SLAB_NOTICE_SIZE, Layout.SLAB_NOTICE)
	-- The glow PLAY's beats add, or the call's while something waits.
	local function callGlow(): number
		if not beats then return if waits.IsCalling() then Gesture.CALL_GLOW else 0 end
		return Play.CALL_GLOW * Motion.Bump(beats.Call()) + beats.Surge()
	end

	-- The picture in a holder its drawn width wide, so the row below centres what is seen, not the cell's margins.
	local pictureY = spec.PictureY or size.Y / 2
	local glyph = if spec.Picture
		then create("Frame")({
			Name = "GlyphHolder",
			LayoutOrder = 1,
			Size = UDim2.fromOffset(spec.PictureWidth :: number, size.Y),
			BackgroundTransparency = 1,
			Lettered.Picture({
				Picture = spec.Picture,
				Longest = spec.PictureSize :: number,
				LetterSize = spec.TextSize,
				Color = spec.Face,
				Name = "Glyph",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local back = recoil()
					return UDim2.new(
						0.5,
						math.round(Gesture.KICK.X * back),
						0,
						pictureY + math.round(Gesture.KICK.Y * back + hop())
					)
				end,
				Rotation = function()
					return Gesture.KICK_TURN * recoil()
				end,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + Gesture.GLYPH_RISE * hand.Rise()
					end,
				}),
			}),
		})
		else nil

	-- Picture and word centred together on the word's laid-out width: a phone's text and the engine's own letter
	-- widths draw it wider or narrower than here, so no fixed left keeps the pair in the middle.
	local row = create("Frame")({
		Name = "Row",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, spec.Gap or 0),
		}),
		glyph,
		Lettered.Tracked({
			Text = spec.Name,
			Size = spec.TextSize,
			Tracking = spec.Tracking,
			Color = spec.Face,
			LayoutOrder = 2,
			ZIndex = 4,
		}),
	})

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local shake = if beats then beats.Shake() else 0
			return UDim2.new(0.5, Layout.SLAB_MIDDLES[index] + shake, 1, middleY) + arrive()
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		create("UIScale")({
			Scale = function()
				return scale * (1 + shownPop())
			end,
		}),
		shownRing,
		Activated = function()
			hand.Commit()
			if spec.Picture == EIcons.Rifle then
				strikeRecoil(1)
			elseif not spec.IsPlay then
				strikeHop(-Gesture.HOP)
			end
			if action then action() end
		end,
		hand.Events,
		if beats then launchRing(beats.Ring) else nil,
		Components.PadGlyph(freeKey(spec.PadKey), Layout.SLAB_PAD_KEY, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(1, 0),
			ZIndex = 20,
		}),
		Components.FlatSlab({
			Face = spec.Face,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
			GlowTransparency = function()
				return math.max(SLAB_GLOW_TRANSPARENCY - Gesture.GLOW_LIT * hand.Light() - callGlow(), 0)
			end,
		}, {
			Name = "Slab",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = hand.Scale }),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(
				Hand.Sheen(hand, function(): number
					local light = landed()
					if light < 1 then return light end
					return if beats then beats.Call() else waits.Called()
				end),
				3
			),
			if beats then launchFlash(beats) else nil,
			row,
			waits.Chip,
		}),
	})
end

-- The top row (the level plate and the Gems counter), for a gui of its own laid from the screen's top, over the
-- lobby's screens and their dims: the daily screen's spins fly XP into the plate and Gems into the counter.
function Hud.BuildTop(state: Types.TLobbyState, actions: Types.TLobbyActions): { Instance }
	return { levelPlate(state, actions), gemsCounter(state, actions) }
end

-- The emotes' hand on a touch screen, beside the rail's top row: with the rail's cards it comes in and steps aside.
local function emoteHand(state: Types.TLobbyState): TextButton
	local x = Layout.CARD_LEFT + RAIL_WIDTH + Layout.CARD_GAP + EmoteButton.SIDE / 2
	local arrive = arrival(state, Arrive.CARDS[2], Vector2.new(-Arrive.FROM_RAIL - x, 0), "Covered", "Rail")
	return EmoteButton.Build({
		Position = function(): UDim2
			return UDim2.fromOffset(x, touchRailTop(state) + EmoteButton.SIDE / 2) + arrive()
		end,
		IsShown = function(): boolean
			return true
		end,
	})
end

function Hud.Build(state: Types.TLobbyState, actions: Types.TLobbyActions): { Instance }
	local children = table.create(#CARDS + #SLABS)
	local count = 0
	for index, spec in CARDS do
		count += 1
		children[count] = railCard(state, actions, index, spec)
	end
	for index, spec in SLABS do
		count += 1
		children[count] = slab(state, actions, index, spec)
	end
	children[count + 1] = emoteHand(state)

	return children
end

return Hud
