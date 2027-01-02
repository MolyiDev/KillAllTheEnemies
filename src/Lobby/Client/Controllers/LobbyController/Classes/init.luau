--!nonstrict
-- The lobby's classes screen (UIMatt.md, Classes), on the designer's drawn rects at 1080: the CLASSES / EQUIPMENT /
-- COSMETICS tabs
-- along the top, ALL CLASSES on the left, the class on its stage in the middle, ABILITIES on the right, EXIT at the
-- bottom. The HUD's currency stays where it is and the rest of the HUD steps aside (Hud).
-- Our content in his style: a class picked in the list goes up on the stage, which holds the player's own avatar
-- (Stage) and the class's passive (Passive), and its abilities are drawn as the run's cards draw them (AbilityPicture).
-- An owned class's ability levels are bought here with Gems (ClassesService decides); a class not owned shows where it
-- comes from. An owned class is put on here too (ClassesService decides), and the screen opens on the one worn.
--
-- Two pages, one screen: the tabs and EXIT are the screen's; the rest is the CLASSES page, and EQUIPMENT and COSMETICS
-- are EquipmentController's page on either of its tabs (handed to Build), laid over it on the same panels' rects. It fades in and out over this one, so a tab
-- swaps what is in the panels and the panels stay; under it, this page's pieces deal in again as it comes back.
--
-- Every gesture timed from a stamp reads state.Now, which init ticks only while one runs, through a derive, so it is
-- written only while it moves; the hand's reactions are vide springs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local CardIcon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.CardIcon)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DetailParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DetailParts)
local AbilityPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityPicture)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local ItemCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ItemCard)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Notice = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Notice)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local PriceStrike = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PriceStrike)
local ShardParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ShardParts)
local SegmentBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SegmentBar)
local StatParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.StatParts)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local drawnHeight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.drawnHeight)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TData = require(ReplicatedStorage.Types.TData)
local Flight = require(script.Flight)
local Passive = require(script.Passive)
local Stage = require(script.Stage)
local avatarTurntable = require(script.Parent.Parent.Parent.Utils.avatarTurntable)
local dressingRoom = require(script.Parent.Parent.Parent.Utils.dressingRoom)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- His drawn rects (outer, edge included) in px at 1920 x 1080. The list from the frame's top left, the tabs from its
-- top middle, the info panel's right edge from the frame's right.
local Layout = table.freeze({
	-- The tabs' top edge (TabBar draws them, centred), and their size: alone over the page, at every other bar's size
	-- they read as tiny (the user, 2026-11-30). They stand between the side panels (raised under the top bar, so level
	-- with the tabs), TAB_CLEAR off each (a pressed tab's brackets reach 17 px out): at 1.3 three tabs ran into both
	-- panels (2026-12-06), so the bar takes the biggest size up to TAB_SCALE that fits (tabScale).
	TAB_TOP = 52,
	TAB_SCALE = 1.3,
	TAB_SCALE_LEAST = 0.9,
	TAB_CLEAR = 24,
	-- The two side panels; the info panel's right edge is INFO_RIGHT from the screen's.
	LIST = Vector2.new(40, 190),
	INFO_RIGHT = 40,
	PANEL_SIZE = Vector2.new(520, 850),
	PANEL_BRACKET_LENGTH = 24,
	-- A panel's header (Heading's panel title), from its corner: the title row's left and middle, the count's right and
	-- middle, the rule.
	HEADER = Vector2.new(24, 39),
	HEADER_INFO = Vector2.new(498, 40),
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 472,
	-- The classes scroll in a window under the rule (Scrollbar.Window).
	LIST_WINDOW_Y = 70,
	-- A class card in the list (its top in the window's canvas, 84 in the panel), and inside it, after its
	-- picture (CardIcon), the rarity, the name and the EQUIPPED tag. Scrollbar.Room.CONTENT_FROM_RIGHT in
	-- from the panel's right, room for the bar, which it takes back while the list fits (Scrollbar.Widen).
	CLASS_CARD = Vector2.new(24, 14),
	CLASS_CARD_SIZE = Vector2.new(455, 88),
	-- 19 apart rather than his 10: an Operate card's brackets reach 10.6 px at a press (UI.md, "Brackets, picked and side
	-- by side"), and two cards' corners crossed at his.
	CLASS_CARD_STEP = 107,
	RARITY = Vector2.new(92, 20),
	RARITY_TEXT = 20,
	CLASS_NAME = Vector2.new(92, 45),
	CLASS_NAME_TEXT = 26,
	TAG = Vector2.new(317, 8),
	TAG_SIZE = Vector2.new(126, 28),
	TAG_TEXT = 20,
	-- A class not owned: its Gems price, right of its name.
	PRICE_RIGHT = 16,
	PRICE_Y = 45,
	PRICE_TEXT = 22,
	GEM = 26,
	-- The up arrow takes the price's place, which then stands this far left of it.
	OFFER_GAP = 10,
	-- The ability cards, from the info panel's corner, and inside one its picture's box.
	-- 22 apart rather than his 12, over the panel's span: two cards' brackets crossed at his.
	ABILITY_LEFTS = { 23, 188, 353 },
	ABILITY_TOP = 88,
	ABILITY_SIZE = Vector2.new(143, 162),
	PICTURE_SIZE = 92,
	-- The picture stands this far under the middle of the room over the band, clear of the price in the corner.
	PICTURE_DROP = 9,
	-- The picked ability's name, ?, stars, stat rows and the two slabs, from the info panel's corner.
	ABILITY_NAME = Vector2.new(24, 274),
	-- Every details panel's name: 56, shrinking to fit its width.
	ABILITY_NAME_TEXT = 56,
	HELP = Vector2.new(456, 278),
	HELP_SIZE = DetailParts.Look.HELP_SIZE,
	STARS = Vector2.new(35, 344),
	-- Every details panel's stars (the weapons screen's).
	STAR_STEP = 32,
	STAR_GLYPH = 23,
	-- The stat rows (StatParts.Meter), their width and tops: as close under the stars and as far apart as the weapons
	-- panel's.
	STAT_X = 24,
	STAT_TOPS = { 370, 432 },
	STAT_WIDTH = 472,
	-- The next level's price over UPGRADE, every details panel's cost block (DetailParts.Cost), 14 over the slab: clear
	-- of its brackets at a press.
	COST = Vector2.new(24, 542),
	COST_WIDTH = 472,
	-- Where a prize's level stands (TClass.LevelPrize), over the slab of a class not got yet: its plate, and in it the
	-- words' middle and the bar's top.
	PRIZE = Vector2.new(24, 634),
	PRIZE_SIZE = Vector2.new(472, 92),
	PRIZE_PAD = 22,
	PRIZE_WORDS_Y = 32,
	PRIZE_WORDS = 30,
	PRIZE_BAR_Y = 56,
	DESCRIPTION = Vector2.new(24, 330),
	DESCRIPTION_WIDTH = 472,
	DESCRIPTION_TEXT = 21,
	DESCRIPTION_PAD = 16,
	-- UPGRADE 19 over EQUIP: an Operate slab's brackets reach 11 px out at a press.
	UPGRADE = Vector2.new(22, 652),
	EQUIP = Vector2.new(22, 749),
	SLAB_SIZE = Vector2.new(474, 78),
	-- Room round the page in a fade group for the panels' glow and brackets.
	GROUP_MARGIN = 48,
})

-- The ability cards' row, its middle and half its width, unsqueezed.
local ABILITY_ROW_MIDDLE = (
	Layout.ABILITY_LEFTS[1]
	+ Layout.ABILITY_LEFTS[#Layout.ABILITY_LEFTS]
	+ Layout.ABILITY_SIZE.X
) / 2
local ABILITY_ROW_HALF = ABILITY_ROW_MIDDLE - Layout.ABILITY_LEFTS[1]

-- The side panels are raised to just under the top bar, their bottoms staying put: what is written on them rides up
-- with the top, and ABILITIES' price and its two slabs keep their place.
local lift = panelTop.Lift(Layout.LIST.Y)

-- His colours that are not in the Palette, sampled off his art: the rules, a stat row's edge and face, an unlit
-- star, the price tag's edge, the ULT tag.
local Colors = table.freeze({
	-- An unlit star, the same on every details panel (the weapons screen's).
	STAR_OFF = Color3.fromRGB(61, 57, 76),
	ULT = Color3.fromRGB(232, 176, 56),
	-- His cards' edge is their accent this much darker; how far a card's face warms toward its accent at the bottom.
	CARD_EDGE = 0.77,
	CLASS_TINT = 0.12,
	DIM_TRANSPARENCY = 0.7,
})

-- What each ability's card wears, by kind (the HUD's colours for the same abilities, his gold for every ultimate).
local ACCENTS = table.freeze({
	Decoy = Palette.Pink,
	FoamCannon = Palette.Steel,
	OrbitalCannon = Palette.Gold,
	BullRush = Palette.Pink,
	GhostAxe = Palette.Steel,
	Frenzy = Palette.Gold,
	CorpseLance = Palette.Steel,
	GraveGrasp = Palette.Violet,
	Doomsday = Palette.Gold,
	SlimeBall = Palette.Steel,
	BouncePad = Palette.Violet,
	GiantSlime = Palette.Gold,
	FireBreath = Palette.Pink,
	FireTornado = Palette.Steel,
	DragonForm = Palette.Gold,
})
local MAX_LEVEL = AbilitiesCore.MAX_LEVEL
local STARS = LevelStars.Count(MAX_LEVEL)
-- How many types of shards an ability's last levels ask for (ShardsCore.CLASS_KINDS).
local SHARD_TYPES = 1

-- Seconds after the screen opens (or an ability is picked): when each piece starts in, how long it takes, how far it
-- comes from. The open and shut are every screen's (ScreenMotion): the panels drop in the order the screen is read,
-- ALL CLASSES first, then the stage, then ABILITIES, their cards growing in after them; the way out is quicker and
-- all at once.
local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	IN = Shared.IN,
	OUT = Shared.OUT,
	SHEEN = Shared.SHEEN,
	SHEEN_LEAD = Shared.SHEEN_LEAD,
	-- The stage's art and floor, then from its top down: its name, its tag, its avatar and its passive.
	STAGE = ScreenMotion.PanelDelay(2),
	STAGE_NAME = ScreenMotion.PanelDelay(2) + Shared.TITLE_DELAY,
	STAGE_TAG = ScreenMotion.PanelDelay(2) + 0.08,
	AVATAR = ScreenMotion.PanelDelay(2) + Shared.SUBJECT_DELAY,
	PASSIVE = ScreenMotion.PanelDelay(2) + Shared.SUBJECT_DELAY + 0.15,
	-- From a class picked in the list: its name slides in at once, its tag and passive after it.
	PICK_TAG = 0.06,
	PICK_PASSIVE = 0.12,
	LIST = ScreenMotion.PanelDelay(1),
	INFO = ScreenMotion.PanelDelay(3),
	-- EQUIPPED is stamped on this long after its card starts in.
	TAG_DELAY = 0.25,
	TAG = 0.3,
	DEAL = Shared.DEAL,
	-- The ABILITIES panel is a details panel (ScreenMotion): its content comes in as one wave of rows down it after
	-- the panel, and from an ability picked (or a level landing) on the same wave without the deal's wait, on the rows
	-- that change. The rows, top to bottom; the cards' row runs along it from the left.
	ROW_CARDS = 1,
	ROW_NAME = 2,
	ROW_STARS = 3,
	ROW_STATS = { 4, 5 },
	ROW_COST = 6,
	ROW_SLABS = { 7, 8 },
	-- Each star grows in this long, STAR_STEP after the one before.
	STAR = 0.3,
	-- How fast the ?'s description comes and goes.
	HELP = 0.14,
	-- A price making room for the up arrow, or taking it back.
	OFFER_PERIOD = 0.3,
	-- A press refused: the price flashes and shakes this long, this many px.
	REFUSED = 0.5,
	JOLT = 7,
	JOLT_SECONDS = 0.16,
	-- Every gesture of an open, a shut or a pick is over by now.
	SETTLE = Shared.SETTLED,
})

-- What a card and a picture do under the hand: the picture grows this share with the rise, and a pick swings it (deg),
-- turns the camera round its model (deg) and pops it.
local Gesture = table.freeze({
	-- A class card's glow at rest (the ?'s description's as the ability cards' was), and how much the hand lights it.
	CARD_GLOW = 0.85,
	ABILITY_GLOW = 0.8,
	GLOW_LIT = 0.35,
	-- EQUIPPED stamps down from this much bigger.
	STAMP = 0.6,
	PICTURE_RISE = 0.1,
	PICK_SWING = 18,
	PICK_POP = 0.18,
	PICK_SECONDS = 0.5,
})

local Classes = {}

-- The tabs, in their pages' order.
local TABS = table.freeze({
	{ Word = "CLASSES", Glyph = EIcons.Helmet },
	{ Word = "EQUIPMENT", Glyph = EIcons.UpgradeArmor },
	{ Word = "COSMETICS", Glyph = EIcons.Hanger },
})
local fittedTabScale: number? = nil

-- The biggest size up to TAB_SCALE at which the tabs fit between the side panels, measured from their words once.
local function tabScale(): number
	if fittedTabScale then return fittedTabScale end
	local panelsLeft = Layout.LIST.X + Layout.PANEL_SIZE.X
	local panelsRight = 1920 - Layout.INFO_RIGHT - Layout.PANEL_SIZE.X
	local room = panelsRight - panelsLeft - 2 * Layout.TAB_CLEAR

	local scale = Layout.TAB_SCALE
	while scale > Layout.TAB_SCALE_LEAST do
		local metrics = TabBar.Metrics(TABS, scale)
		if metrics.Step * (#TABS - 1) + metrics.Size.X <= room then break end
		scale -= 0.01
	end

	fittedTabScale = scale
	return scale
end

-- Where the lobby's Gems counter docks on this page (its middle, in the page's 1920 x 1080): over the info panel's
-- middle, level with the tabs' middle.
Classes.GEMS_DOCK = Vector2.new(
	1920 - Layout.INFO_RIGHT - Layout.PANEL_SIZE.X / 2,
	Layout.TAB_TOP + math.round(TabBar.Layout.TAB_SIZE.Y * tabScale()) / 2
)

-- How long Now must keep ticking after the screen opens or shuts, or an ability is picked.
Classes.SETTLE_SECONDS = Timing.SETTLE
-- The class worn until the server says which (Classes.Equipped): everybody's own.
Classes.STARTING_CLASS = EClassesIds.Human
-- How long a level's Gems fly before it is shown.
Classes.FLIGHT_SECONDS = Flight.SECONDS

-- The class on the stage.
function Classes.Shown(state: Types.TLobbyState): TData.TClass
	return DataCore.Classes.ById[state.ShownClass()] or DataCore.Classes.All[1]
end

-- Whether `class` is switched off live: not sold, raised nor worn. Reads a vide source.
function Classes.IsOff(class: TData.TClass): boolean
	return not Switched.IsOn("Classes", class.Name)
end

-- The key of an ability's level in state.UpgradeFlights and state.UpgradeAsks.
function Classes.UpgradeKey(classId: number, slot: number): string
	return `{classId}.{slot}`
end

-- Whether the shards held cover the next of `class`'s ability levels after `level`, past those `asks` still owe. Reads
-- vide sources.
function Classes.HasShards(
	state: Types.TLobbyState,
	class: TData.TClass,
	level: number,
	asks: { Types.TUpgradeAsk }?
): boolean
	return ShardsCore.Covers(state.Energy(), AbilitiesCore.UpgradeShards(class, level), asks)
end

-- What the up arrow (Notice) says, from the ability's card up to the button that opens the screen: each asks the one
-- under it, so a lit button always leads to a lit card. All read vide sources.
--
-- Whether the Gems held (with the shards, for a last level) raise the ability in `slot` of an owned class a level.
function Classes.CanRaise(state: Types.TLobbyState, class: TData.TClass, slot: number): boolean
	if not state.OwnedClasses()[class.Id] or Classes.IsOff(class) then return false end
	local levels = state.ClassLevels()[class.Id]
	local level = if levels then levels[slot] or 1 else 1
	local cost = AbilitiesCore.UpgradeCost(class, level)
	if not cost or cost > state.Gems() then return false end
	return Classes.HasShards(state, class, level)
end

-- Whether they buy `class`, not owned yet, or raise any of its abilities.
function Classes.HasOffer(state: Types.TLobbyState, class: TData.TClass): boolean
	if Classes.IsOff(class) then return false end
	if not state.OwnedClasses()[class.Id] then
		local price = AbilitiesCore.GemsPrice(class)
		return price ~= nil and price <= state.Gems()
	end
	for slot = 1, AbilitiesCore.UltimateSlot(class) do
		if Classes.CanRaise(state, class, slot) then return true end
	end

	return false
end

function Classes.HasAnyOffer(state: Types.TLobbyState): boolean
	for _, class in DataCore.Classes.All do
		if Classes.HasOffer(state, class) then return true end
	end

	return false
end

-- ============================== Pieces ==============================

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

-- Whether the CLASSES page is on show: the screen up, on its tab.
local function isPageShown(state: Types.TLobbyState): boolean
	return state.IsClassesOpen() and state.ClassesPage() == "Classes"
end

-- When the CLASSES page last came or went: the screen opening or shutting, or a tab picked since.
local function pageAt(state: Types.TLobbyState): number
	return math.max(state.ClassesToggledAt(), state.ClassesPageAt())
end

-- When the class on show came up, and whether it was picked from the list (rather than the page coming up with it).
local function classAt(state: Types.TLobbyState): (number, boolean)
	local page, picked = pageAt(state), state.ClassPickedAt()
	if picked > page then return picked, true end
	return page, false
end

-- Whether this page's pieces are drawn: on show, or still under EQUIPMENT while it fades in over them (`coverSeconds`).
-- Covered, they are hidden, so nothing under EQUIPMENT's panels takes the hand.
local function isPageDrawn(state: Types.TLobbyState, coverSeconds: number): boolean
	if state.ClassesPage() == "Classes" then return true end
	return state.Now() - state.ClassesPageAt() < coverSeconds
end

-- Seconds since the screen opened or shut, held once every gesture is over.
local function elapsedOf(state: Types.TLobbyState): number
	return math.min(state.Now() - state.ClassesToggledAt(), Timing.SETTLE)
end

-- `content`, laid on his 1920 x 1080, in a FadeGroup as wide as the page reaches past it (pageSpread) with room for the
-- glows: a CanvasGroup clips to its own box, and one his 1920 wide cut the side panels off on a wide screen while they
-- faded.
local function pageGroup(name: string, shown: () -> number, content: { any }): { Instance }
	local margin = Layout.GROUP_MARGIN
	local side = function(): number
		return pageSpread.Spread() + margin
	end

	return Components.FadeGroup(name, shown, {
		Position = function()
			return UDim2.fromOffset(-side(), -margin)
		end,
		Size = function()
			return UDim2.new(1, 2 * side(), 1, 2 * margin)
		end,
		-- Over the stage, whose avatar is drawn across the whole page.
		ZIndex = 2,
	}, {
		create("Frame")({
			Name = "Page",
			Position = function()
				return UDim2.fromOffset(side(), margin)
			end,
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			content,
		}),
	})
end

-- Whether CLASSES came up from COSMETICS (since the screen opened): its panels come in again then, as the locker's are
-- not these to the px (EQUIPMENT's are, and cover them at once).
local function isBackFromLocker(state: Types.TLobbyState): boolean
	return state.ClassesPage() == "Classes"
		and state.ClassesPageFrom() == "Cosmetics"
		and state.ClassesPageAt() > state.ClassesToggledAt()
end

-- A panel's way in (ScreenMotion), `delay` after the screen opens or it comes back from COSMETICS: how much of it shows
-- and how far under its place it is; left for COSMETICS, it lifts off and fades under the locker coming in. Both hold
-- still while the screen shuts, when the whole screen lifts and fades as one (`Classes.Build`). Derived, so they are
-- written only while they move.
local function panelShown(state: Types.TLobbyState, delay: number): () -> number
	return derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		local sincePage = state.Now() - state.ClassesPageAt()
		if state.ClassesPage() == "Cosmetics" then return ScreenMotion.Shown(false, sincePage) end
		if isBackFromLocker(state) then return ScreenMotion.Shown(true, sincePage, delay) end
		return ScreenMotion.Shown(true, elapsedOf(state), delay)
	end)
end

local function panelDrop(state: Types.TLobbyState, delay: number): () -> number
	return derive(function(): number
		if not state.IsClassesOpen() then return 0 end
		local sincePage = state.Now() - state.ClassesPageAt()
		if state.ClassesPage() == "Cosmetics" then return ScreenMotion.Drop(false, sincePage) end
		if isBackFromLocker(state) then return ScreenMotion.Drop(true, sincePage, delay) end
		return ScreenMotion.Drop(true, elapsedOf(state), delay)
	end)
end

-- The same for a piece of the CLASSES page that is not under a panel (the stage): it comes and goes with the page, and
-- holds while the screen shuts.
local function pagePresence(state: Types.TLobbyState, delay: number): () -> number
	return derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		local now, at = state.Now(), pageAt(state)
		if isPageShown(state) then return Motion.Decelerate(Progress(now, at, Timing.IN, delay)) end
		return 1 - Motion.Accelerate(Progress(now, at, Timing.OUT))
	end)
end

-- The stage's title (the class's name) as the page comes and goes: its slide (TITLE, decelerated) and its fade on its
-- own clock (ScreenMotion.Shown's), `delay` after the page comes up, at once when a class is picked. Both hold while
-- the screen shuts.
local function pageTitle(state: Types.TLobbyState, delay: number): (() -> number, () -> number)
	local slid = derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		if not isPageShown(state) then
			return 1 - Motion.Accelerate(Progress(state.Now(), pageAt(state), Timing.OUT))
		end
		local at, isPick = classAt(state)
		return Motion.Decelerate(Progress(state.Now(), at, Shared.TITLE, if isPick then 0 else delay))
	end)
	local shown = derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		if not isPageShown(state) then return 1 - Progress(state.Now(), pageAt(state), Timing.OUT) end
		local at, isPick = classAt(state)
		return Motion.Out(Progress(state.Now(), at, Shared.FADE, if isPick then 0 else delay))
	end)
	return slid, shown
end

-- A piece of the stage that comes in again with each class picked (its tag): `delay` after the page comes up, or
-- `pickDelay` after a pick. It holds while the screen shuts and leaves with the page.
local function classPresence(state: Types.TLobbyState, delay: number, pickDelay: number): () -> number
	return derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		if not isPageShown(state) then
			return 1 - Motion.Accelerate(Progress(state.Now(), pageAt(state), Timing.OUT))
		end
		local at, isPick = classAt(state)
		return Motion.Decelerate(Progress(state.Now(), at, Timing.IN, if isPick then pickDelay else delay))
	end)
end

-- 0 to 1: a piece inside a panel coming in, `delay` after its page comes up, over `seconds`. 1 while it goes: it
-- leaves with its panel, or stays under EQUIPMENT.
local function arrival(state: Types.TLobbyState, delay: number, seconds: number): () -> number
	return derive(function(): number
		if not isPageShown(state) then return 1 end
		return Motion.Decelerate(Progress(state.Now(), pageAt(state), seconds, delay))
	end)
end

-- Where row `row` of the ABILITIES panel starts: after the panel as the page comes up, or from a pick (`isPick`) with
-- the first row that changes (the name) starting at once.
local function rowAt(row: number, isPick: boolean?): number
	if isPick then return Shared.DEAL_STAGGER * (row - Timing.ROW_NAME) end
	return ScreenMotion.Deal(Timing.INFO, row)
end

-- Where row `row` of the ABILITIES panel starts after a class is picked (`column` along it): the cards first, at once,
-- the rest on the same wave.
local function classRowAt(row: number, column: number?): number
	return Shared.DEAL_STAGGER * ((row - Timing.ROW_CARDS) + ((column or 1) - 1))
end

-- 0 to 1: a piece of the ABILITIES panel coming in over `seconds`, `openDelay` after its page comes up or `pickDelay`
-- after a class is picked. 1 while it goes: it leaves with its panel, or stays under EQUIPMENT.
local function infoArrival(
	state: Types.TLobbyState,
	openDelay: number,
	pickDelay: number,
	seconds: number
): () -> number
	return derive(function(): number
		if not isPageShown(state) then return 1 end
		local at, isPick = classAt(state)
		return Motion.Decelerate(Progress(state.Now(), at, seconds, if isPick then pickDelay else openDelay))
	end)
end

-- 0 to 1, linear: a detail of the picked ability on row `row` coming in over `seconds` (`extra` past its row's start),
-- both when the page comes up and when another ability is picked, and from the moment `again` stamps if it is given.
-- 1 while the page goes: the details leave with their panel.
local function dealt(
	state: Types.TLobbyState,
	row: number,
	seconds: number,
	again: (() -> number)?,
	extra: number?
): () -> number
	local openAt = rowAt(row) + (extra or 0)
	local pickAt = rowAt(row, true) + (extra or 0)
	local classPickAt = classRowAt(row) + (extra or 0)

	return derive(function(): number
		if not isPageShown(state) then return 1 end
		local now = state.Now()
		local opened = Progress(now, pageAt(state), seconds, openAt)
		local picked = Progress(now, state.AbilityPickedAt(), seconds, pickAt)
		local classPicked = Progress(now, state.ClassPickedAt(), seconds, classPickAt)
		-- A stamp still to come (a level whose Gems are flying) leaves the details as they stand until it arrives.
		local stamp = if again then again() else -math.huge
		local redealt = if now >= stamp then Progress(now, stamp, seconds, pickAt) else 1
		return math.min(opened, picked, classPicked, redealt)
	end)
end

-- The light crossing a piece as it lands: 0 to 1, and 1 at rest. A piece of the screen's lands as it opens, one inside
-- the CLASSES page (`isPage`) each time the page comes up.
local function landing(state: Types.TLobbyState, delay: number, isPage: boolean?): () -> number
	return derive(function(): number
		local isUp = if isPage then isPageShown(state) else state.IsClassesOpen()
		if not isUp then return 1 end
		local at = if isPage then pageAt(state) else state.ClassesToggledAt()
		return Progress(state.Now(), at, Timing.SHEEN, delay + Timing.IN - Timing.SHEEN_LEAD)
	end)
end

-- The light crossing a piece of the ABILITIES panel as it lands, from the page coming up or a class picked.
local function infoLanding(state: Types.TLobbyState, openDelay: number, pickDelay: number): () -> number
	return derive(function(): number
		if not isPageShown(state) then return 1 end
		local at, isPick = classAt(state)
		local delay = if isPick
			then pickDelay + Timing.DEAL - Timing.SHEEN_LEAD
			else openDelay + Timing.IN - Timing.SHEEN_LEAD
		return Progress(state.Now(), at, Timing.SHEEN, math.max(0, delay))
	end)
end

-- A title's way in, `at` after the screen opens (ScreenMotion.Title): px to add to its X, how much of it shows and how
-- much of its rule is drawn. Held while the screen shuts, when the title leaves with its panel.
local function titleMotion(state: Types.TLobbyState, at: number): (() -> number, () -> number, () -> number)
	local x = derive(function(): number
		return ScreenMotion.Title(state.IsClassesOpen(), elapsedOf(state), at)
	end)
	local shown = derive(function(): number
		if not state.IsClassesOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsedOf(state), at)
	end)
	local drawn = derive(function(): number
		return ScreenMotion.Rule(state.IsClassesOpen(), elapsedOf(state), at)
	end)
	return x, shown, drawn
end

-- A dark side panel with its header: the glyph, the title, the count on the right (if any) and the rule under them.
-- The header is the panel's title: it slides in from the left and fades `titleAt` after the screen opens, its rule
-- drawing out behind it.
local function panel(
	state: Types.TLobbyState,
	titleAt: number,
	name: string,
	glyph: number,
	title: string,
	info: (string | () -> string)?,
	props: { [any]: any }
)
	local titleX, titleShown, ruleDrawn = titleMotion(state, titleAt)

	return Components.Panel({
		Tall = true,
		Brackets = true,
		BracketLength = Layout.PANEL_BRACKET_LENGTH,
	}, {
		Name = name,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
		end,
		Heading.Title("Panel", { Text = title, Glyph = glyph, Slide = titleX, Shown = titleShown }, {
			Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
		}),
		if info
			then Heading.Info({ Text = info, Slide = titleX, Shown = titleShown }, {
				Position = UDim2.fromOffset(Layout.HEADER_INFO.X, Layout.HEADER_INFO.Y),
			})
			else nil,
		Heading.Rule({ Width = Layout.RULE_WIDTH, Drawn = ruleDrawn }, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
			ZIndex = 4,
		}),
		props,
	})
end

-- ============================== The top ==============================

-- The three tabs, every tab bar's (TabBar), centred over the page under the top band, between the side panels.
local TAB_PAGES = table.freeze({ "Classes", "Equipment", "Cosmetics" } :: { Types.TClassesPage })

local function tabs(state: Types.TLobbyState, actions: Types.TLobbyActions): { Instance }
	return TabBar.Build({
		Tabs = TABS,
		Picked = function(): number
			return table.find(TAB_PAGES, state.ClassesPage()) or 1
		end,
		PickedAt = state.ClassesTabAt,
		Pick = function(index: number)
			actions.PickClassesPage(TAB_PAGES[index])
		end,
		IsOpen = state.IsClassesOpen,
		OpenedAt = state.ClassesToggledAt,
		Now = state.Now,
		Elapsed = function(): number
			return elapsedOf(state)
		end,
		Origin = function(): Vector2
			return Vector2.new(0, Layout.TAB_TOP - TabBar.Layout.TAB_Y)
		end,
		Width = 1920,
		Centered = true,
		Scale = tabScale(),
		IsWaiting = function(index: number): boolean
			local page = TAB_PAGES[index]
			if page == "Cosmetics" then return state.HasNewCosmetic() end
			if page == "Equipment" then return state.HasNewPiece() end
			return page == "Classes" and state.CanUpgradeClasses()
		end,
		WaitingKind = function(index: number): "Upgrade" | "New"
			return if TAB_PAGES[index] == "Classes" then "Upgrade" else "New"
		end,
	})
end

-- ============================== ALL CLASSES ==============================

-- A class's card in the list: his tinted card in the rarity's colour, the class's glyph in its box, the rarity, the
-- name, and EQUIPPED on the one worn; one not owned has its name in his lavender and a lock with where it comes from.
-- A press (or the pad walking onto it) puts it on the stage, and its brackets close round it.
-- `room` is the list's room for its bar (Scrollbar.Window): the card reaches into it while the list fits.
local function classCard(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	index: number,
	class: TData.TClass,
	celebrate: () -> (),
	room: () -> number
): TextButton
	-- The list deals from its top down (ScreenMotion.Deal).
	local delay = ScreenMotion.Deal(Timing.LIST, index)
	-- Operate: a Take card this wide grew 12 px a side under the hand and its ring reached the panel's edge.
	local hand = Hand.React("Operate")
	-- A double press puts the class on, as the EQUIP slab does.
	local isDoubled = Hand.Doubled()
	local dealIn = arrival(state, delay, Timing.DEAL)
	local landed = landing(state, delay, true)
	local tag = arrival(state, delay + Timing.TAG_DELAY, Timing.TAG)
	local isEquipped = derive(function(): boolean
		return state.EquippedClass() == class.Id
	end)
	-- EQUIPPED: dealt with the card, or stamped on from the moment the class is put on while the page is up.
	local stamp = derive(function(): number
		if not isEquipped() then return 0 end
		local at = state.ClassEquippedAt()
		if isPageShown(state) and at > pageAt(state) then
			return Motion.Decelerate(Progress(state.Now(), at, Timing.TAG))
		end
		return tag()
	end)
	local isOwned = derive(function(): boolean
		return state.OwnedClasses()[class.Id] == true
	end)
	local isShown = derive(function(): boolean
		return state.ShownClass() == class.Id
	end)
	local hasOffer = derive(function(): boolean
		return Classes.HasOffer(state, class)
	end)
	-- Eased, or a price jumps onto the arrow while it still fades.
	local offerRoom = Hand.Spring(function(): number
		return if hasOffer() then ItemCard.BADGE + Layout.OFFER_GAP else 0
	end, Timing.OFFER_PERIOD)
	local priceY = Layout.PRICE_Y + Layout.CLASS_NAME_TEXT / 2
	local rarityLook = Stage.RARITIES[class.Rarity]
	local rarity = rarityLook.Accent
	local price, prizeLevel = AbilitiesCore.GemsPrice(class), class.LevelPrize
	local size = Layout.CLASS_CARD_SIZE
	local wider = function(): number
		return Scrollbar.Widen(room())
	end

	return Components.Button({
		Name = class.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.CLASS_CARD.X + (size.X + wider()) / 2,
				Layout.CLASS_CARD.Y + Layout.CLASS_CARD_STEP * (index - 1) + size.Y / 2
			)
		end,
		Size = function()
			return UDim2.fromOffset(size.X + wider(), size.Y)
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		Activated = function()
			hand.Commit()
			actions.PickClass(class.Id)
			celebrate()
			if isDoubled() then actions.EquipClass(class.Id) end
		end,
		-- The pad picks what it walks onto, as the equipment grid does.
		SelectionGained = function()
			actions.PickClass(class.Id)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return dealIn() * hand.Scale()
			end,
		}),
		Components.Brackets(hand.Rise, nil, nil, isShown),
		Components.Card({
			Accent = shade(rarity, Colors.CARD_EDGE),
			Glow = rarity,
			GlowTransparency = function()
				return Gesture.CARD_GLOW - Gesture.GLOW_LIT * hand.Light()
			end,
			Tint = Colors.CLASS_TINT,
			Edge = 3,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			CardIcon.Light({ Accent = rarity, Height = Layout.CLASS_CARD_SIZE.Y }),
			Components.Picture(class.Icon, {
				Name = "Glyph",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = CardIcon.Place(Layout.CLASS_CARD_SIZE.Y),
				Size = Components.PictureBox(CardIcon.Longest(Layout.CLASS_CARD_SIZE.Y)),
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + Gesture.PICTURE_RISE * hand.Rise()
					end,
				}),
			}),
			-- The rarity and the name lettered in the rarity's colour.
			Lettered.Words({
				Name = "Rarity",
				Position = UDim2.fromOffset(Layout.RARITY.X, Layout.RARITY.Y),
				Text = rarityLook.Text,
				Size = Layout.RARITY_TEXT,
				Color = rarity,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
			Lettered.Words({
				Name = "ClassName",
				Position = UDim2.fromOffset(Layout.CLASS_NAME.X, Layout.CLASS_NAME.Y),
				Text = string.upper(class.Name),
				Size = Layout.CLASS_NAME_TEXT,
				Color = rarity,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
			-- What a class not owned costs, on his price's line, or the level whose reward it is.
			if price or prizeLevel
				then create("Frame")({
					Name = "Price",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = function()
						return UDim2.fromOffset(size.X + wider() - Layout.PRICE_RIGHT - math.round(offerRoom()), priceY)
					end,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Layout.GEM),
					BackgroundTransparency = 1,
					Visible = function()
						return not isOwned()
					end,
					ZIndex = 4,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						SortOrder = Enum.SortOrder.LayoutOrder,
						Padding = UDim.new(0, 6),
					}),
					Lettered.Picture({
						Picture = if price then EIcons.Gem else EIcons.Rank,
						Longest = Layout.GEM,
						LetterSize = Layout.PRICE_TEXT,
						Color = if price then Theme.Color.Gem else Palette.Pink,
						Name = "Gem",
						LayoutOrder = 1,
						ZIndex = 4,
					}),
					Lettered.Words({
						Name = "Amount",
						LayoutOrder = 2,
						Text = if price
							then Components.Commas(price)
							else Translate.F("LEVEL {level}", { level = prizeLevel }),
						Size = Layout.PRICE_TEXT,
						Color = if price then Theme.Color.Gem else Palette.Pink,
						IsVerbatim = true,
						ZIndex = 4,
					}),
				})
				else nil,
			Notice.Build({ Kind = "Upgrade", Size = ItemCard.BADGE, IsShown = hasOffer }, {
				Name = "HasOffer",
				Position = function()
					return UDim2.fromOffset(size.X + wider() - Layout.PRICE_RIGHT - ItemCard.BADGE / 2, priceY)
				end,
				ZIndex = 5,
			}),
			Components.Tag({
				Accent = Palette.Green,
				Text = "EQUIPPED",
				IsInk = true,
				Height = Layout.TAG_SIZE.Y,
				Width = Layout.TAG_SIZE.X,
				TextSize = TextFit.Fit("EQUIPPED", Layout.TAG_TEXT, Layout.TAG_SIZE.X - 12),
				Pad = 0,
			}, {
				Name = "Equipped",
				-- Scaled to 0 its stroke still draws a speck.
				Visible = function()
					return stamp() > 0
				end,
				AnchorPoint = Vector2.new(0.5, 0.5),
				-- On the card's right, which reaches into the bar's room.
				Position = function()
					return UDim2.fromOffset(
						Layout.TAG.X + Layout.TAG_SIZE.X / 2 + wider(),
						Layout.TAG.Y + Layout.TAG_SIZE.Y / 2
					)
				end,
				ZIndex = 5,
				-- Stamped on once the card has landed: it comes down from a little bigger.
				create("UIScale")({
					Scale = function()
						local t = stamp()
						return if t <= 0 then 0 else 1 + Gesture.STAMP * (1 - t)
					end,
				}),
			}),
		}),
	})
end

local function classList(state: Types.TLobbyState, actions: Types.TLobbyActions, celebrate: () -> ()): { Instance }
	local shown = panelShown(state, Timing.LIST)
	local drop = panelDrop(state, Timing.LIST)
	local landed = landing(state, Timing.LIST)
	-- One switched off live only for a player who owns it (its slab then says it is unavailable).
	local all = vide.untrack(function()
		local owned = state.OwnedClasses()
		local listed = {}
		for _, class in AbilitiesCore.ClassesByRarity do
			if owned[class.Id] or not Classes.IsOff(class) then table.insert(listed, class) end
		end
		return listed
	end)
	-- The first card's way in, for the bar: back from EQUIPMENT the panel never fades, only what is in it comes in again.
	local firstDealt = arrival(state, ScreenMotion.Deal(Timing.LIST, 1), Timing.DEAL)
	local room = source(1)
	local cards = table.create(#all)
	for index, class in all do
		cards[index] = classCard(state, actions, index, class, celebrate, room)
	end
	local canvas = Layout.CLASS_CARD.Y
		+ Layout.CLASS_CARD_STEP * (math.max(#all, 1) - 1)
		+ Layout.CLASS_CARD_SIZE.Y
		+ Scrollbar.Room.UNDER
	local list = Scrollbar.Window({
		Name = "Classes",
		Width = Layout.PANEL_SIZE.X,
		Top = Layout.LIST_WINDOW_Y,
		Height = function(): number
			return Layout.PANEL_SIZE.Y + lift() - Layout.LIST_WINDOW_Y - Scrollbar.Room.BOTTOM
		end,
		Canvas = canvas,
		-- Drawn out once the page's first card has landed, as every list's.
		Shown = function(): number
			return shown() * firstDealt()
		end,
		Room = room,
	}, cards)

	return pageGroup("ClassListGroup", shown, {
		panel(state, Timing.LIST + Shared.TITLE_DELAY, "ClassList", EIcons.Helmet, "ALL CLASSES", function(): string
			local owned, count = state.OwnedClasses(), 0
			for _, class in all do
				if owned[class.Id] then
					count += 1
				end
			end
			return Translate.F("{owned} / {total} OWNED", { owned = count, total = #all })
		end, {
			Position = function()
				return UDim2.fromOffset(
					Layout.LIST.X - pageSpread.Spread(),
					Layout.LIST.Y - lift() + math.round(drop())
				)
			end,
			Components.Sheen(landed, 3),
			list,
		}),
	})
end

-- ============================== ABILITIES ==============================

-- An ability's card: his card in the ability's colour, its price (or ULT) in the corner, its model and its name. A
-- pick swings the model and pops it.
local function abilityCard(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	index: number,
	ability: TData.TAbility,
	isUltimate: boolean,
	squeeze: () -> number,
	titleMax: () -> number
): TextButton
	-- A row: the wave runs along it from the left.
	local delay = ScreenMotion.Deal(Timing.INFO, Timing.ROW_CARDS, index)
	local hand = Hand.React("Take")
	local accent = ACCENTS[ability.Kind] or Palette.Steel
	local pickDelay = classRowAt(Timing.ROW_CARDS, index)
	local dealIn = infoArrival(state, delay, pickDelay, Timing.DEAL)
	local landed = infoLanding(state, delay, pickDelay)
	local isPicked = derive(function(): boolean
		return state.ShownAbility() == index
	end)
	local picked = derive(function(): number
		if not isPicked() then return 1 end
		return Progress(state.Now(), state.AbilityPickedAt(), Gesture.PICK_SECONDS)
	end)
	local size = Layout.ABILITY_SIZE
	local middle = Layout.ABILITY_LEFTS[index] + size.X / 2
	local offerAt = ItemCard.TopRight(size.X)

	return ItemCard.Build({
		Name = ability.Kind,
		Size = size,
		-- On a pad the row draws in, for L2 / R2 beside it.
		Position = function()
			local x = Components.Squeezed(middle, ABILITY_ROW_MIDDLE, squeeze())
			return UDim2.fromOffset(math.round(x), Layout.ABILITY_TOP + size.Y / 2)
		end,
		ZIndex = 2,
		Hand = hand,
		Accent = accent,
		Title = string.upper(ability.Name),
		-- One size for the row's names, whichever is longest.
		TitleMax = titleMax,
		IsSelected = isPicked,
		Grown = function(): number
			local _, scale = Components.Squeezed(0, 0, squeeze())
			return dealIn() * scale
		end,
		Sheen = landed,
		-- Its card picture rendered (no ViewportFrame), as the match's ability column draws it.
		Picture = AbilityPicture.Icon(ability.Kind, {
			Rotation = function(): number
				return Gesture.PICK_SWING * Motion.Swing(picked())
			end,
			Scale = function(): number
				return 1 + Gesture.PICK_POP * Motion.Bump(picked())
			end,
			Icon = ability.Icon,
		}, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0.5, Layout.PICTURE_DROP),
			Size = UDim2.fromOffset(Layout.PICTURE_SIZE, Layout.PICTURE_SIZE),
		}),
		Children = {
			if isUltimate
				then ItemCard.Chip("ULT", Colors.ULT, true)
				else ItemCard.Chip(`${ability.Cost or 0}`, Palette.Green),
			-- In the right corner: the price or ULT has the left.
			Notice.Build({
				Kind = "Upgrade",
				Size = ItemCard.BADGE,
				IsShown = function(): boolean
					return Classes.CanRaise(state, Classes.Shown(state), index)
				end,
			}, {
				Name = "CanRaise",
				Position = UDim2.fromOffset(offerAt.X, offerAt.Y),
				ZIndex = 5,
			}),
		},
		Activated = function()
			actions.PickAbility(index)
		end,
	})
end

local function seconds(number: string): string
	return `{number}s`
end

-- A stat as the rows write it: the number shown (a share as a percentage; the value itself when absent), and the
-- words round it.
local SHOWN: { [TData.TAbilityStat]: (value: number) -> number } = table.freeze({
	DamageTaken = function(value: number): number
		return (value - 1) * 100
	end,
	BossShare = function(value: number): number
		return value * 100
	end,
})
local WORDS: { [TData.TAbilityStat]: (number: string) -> string } = table.freeze({
	Cooldown = seconds,
	Duration = seconds,
	AngleDeg = function(number: string): string
		return `{number}°`
	end,
	DamageTaken = function(number: string): string
		return `+{number}%`
	end,
	BossShare = function(number: string): string
		return `{number}%`
	end,
})

type TStatLine = { Label: string, Stat: TData.TAbilityStat, Current: number, Next: number? }

-- `ability`'s rows at `level`: what the next level raises, from what to what. At the top, what the last level raised,
-- as it stands.
local function statsOf(ability: TData.TAbility, level: number): { TStatLine }
	local isMax = level >= MAX_LEVEL
	local step = ability.Levels[if isMax then #ability.Levels else level]
	if not step then return {} end
	local leveled = AbilitiesCore.AtLevel(ability, level) :: any

	local lines = table.create(#step)
	for index, change in step do
		lines[index] = {
			Label = change.Label,
			Stat = change.Stat,
			Current = leveled[change.Stat] or 0,
			Next = if isMax then nil else change.Value,
		}
	end

	return lines
end

-- `value` of `stat` written `share` of the way up its count, in the steps its whole value (`target`'s, where it rolls
-- toward another) is written in: whole numbers, or tenths for one that has them.
local function statText(stat: TData.TAbilityStat, value: number, share: number, target: number?): string
	local toShown = SHOWN[stat]
	local shown = if toShown then toShown(value) else value
	local whole = if toShown then toShown(target or value) else (target or value)
	local isWhole = math.abs(whole - math.round(whole)) < 1e-6
	local counted = shown * share
	local number = if isWhole then tostring(math.round(counted)) else string.format("%.1f", counted)
	local words = WORDS[stat]
	return if words then words(number) else number
end

-- The shown ability's level as the screen draws it: `Landed` once its Gems are in its star, `Asked` with the presses
-- still waiting on the server (what the next press buys), and each star's moment its Gems set off.
type TLevels = {
	Landed: () -> number,
	Asked: () -> number,
	PaidAt: () -> { [number]: number }?,
	-- Each star's moment, for the star and its flight (LevelStars.PaidAt).
	StarPaidAt: { () -> number },
	-- What each star's level asks for in shards, none for one Gems alone buy.
	Shards: { [number]: { ShardsCore.TCost } },
}

-- Each ability stat's picture.
local STAT_ICONS: { [TData.TAbilityStat]: string } = table.freeze({
	Cooldown = EIcons.Stopwatch,
	Duration = EIcons.Stopwatch,
	ChargeKills = EIcons.Skull,
	Range = EIcons.Magnifier,
	AngleDeg = EIcons.Magnifier,
	Radius = EIcons.Magnifier,
	BlastRadius = EIcons.Bomb,
	Blows = EIcons.UpgradeArmor,
	Damage = EIcons.UpgradeDamage,
	DamageTaken = EIcons.UpgradeDamage,
	BossShare = EIcons.BossSigil,
	Heal = EIcons.UpgradeRegeneration,
})
-- Where a stat's label says more than its kind: the Decoy's pop is a blast, the cannon's beam its charge.
local LABEL_ICONS: { [string]: string } = table.freeze({
	["POP DAMAGE"] = EIcons.Bomb,
	["BEAM SIZE"] = EIcons.UpgradeOvercharge,
})
-- A stat's level bar: a cell a level bought.
local STAT_CELLS = MAX_LEVEL - 1

-- A stat row (StatParts.LevelRow, every screen's): its picture, caption and number, the next level's in green, and the
-- level bar filling to the levels bought with the next one's reach a green ghost. Its numbers run up from nothing as the
-- page opens or an ability is picked; as a level lands the row stays where it is and rolls on.
local function statRow(
	state: Types.TLobbyState,
	actions: Types.TLobbyActions,
	abilities: { TData.TAbility },
	levels: TLevels,
	index: number
): { Instance }
	local row = Timing.ROW_STATS[index]
	local shown = dealt(state, row, Timing.DEAL)
	local ability = function(): TData.TAbility?
		return abilities[state.ShownAbility()]
	end
	local stat = derive(function(): TStatLine?
		local current = ability()
		return if current then statsOf(current, levels.Landed())[index] else nil
	end)
	-- A number of the row's stat in its own words, written in the steps its `field`'s value is.
	local function written(field: "Current" | "Next"): (number) -> string
		return function(value: number): string
			local current = stat()
			if not current then return "" end
			return statText(current.Stat, value, 1, current[field])
		end
	end
	local writtenNext = written("Next")

	return Components.FadeGroup(`Stat{index}`, function(): number
		return Motion.Out(shown())
	end, {
		Position = function()
			return UDim2.fromOffset(
				Layout.STAT_X,
				Layout.STAT_TOPS[index] - math.round(Shared.PIECE_DROP * (1 - Motion.Decelerate(shown())))
			)
		end,
		Size = UDim2.fromOffset(Layout.STAT_WIDTH, StatParts.Look.ROW_HEIGHT),
		ZIndex = 4,
	}, {
		StatParts.LevelRow({
			Icon = function()
				local current = stat()
				if not current then return EIcons.Star end
				return LABEL_ICONS[current.Label] or STAT_ICONS[current.Stat] or EIcons.Star
			end,
			Caption = function()
				local current = stat()
				return if current then current.Label else ""
			end,
			Accent = function()
				local current = ability()
				return if current then ACCENTS[current.Kind] or Palette.Gold else Palette.Gold
			end,
			Value = function(): number
				local current = stat()
				return if current then current.Current else 0
			end,
			Format = written("Current"),
			-- A level can raise another stat than the row showed: it rolls on from that stat's own value a level before.
			ValueFrom = function(): number?
				local current, shownAbility = stat(), ability()
				local level = levels.Landed()
				if not current or not shownAbility or level <= 1 then return nil end
				return (AbilitiesCore.AtLevel(shownAbility, level - 1) :: any)[current.Stat]
			end,
			Next = function(): number?
				local current = stat()
				return if current then current.Next else nil
			end,
			NextFormat = function(value: number): string
				return `→ {writtenNext(value)}`
			end,
			NextFrom = function(): number?
				local current = stat()
				return if current then current.Current else nil
			end,
			Level = function(): number
				return levels.Landed() - 1
			end,
			Cells = STAT_CELLS,
			Identity = state.ShownAbility,
			Start = function(): number?
				if not isPageShown(state) then return nil end
				local page, picked, classPicked = pageAt(state), state.AbilityPickedAt(), state.ClassPickedAt()
				if classPicked > page and classPicked >= picked then return classPicked + classRowAt(row) end
				return if picked > page then picked + rowAt(row, true) else page + rowAt(row)
			end,
			Now = state.Now,
			Stir = actions.Stir,
		}, {
			-- A level that raises one stat has one row.
			Visible = function()
				return stat() ~= nil
			end,
		}),
	})
end

-- Each ability's description wrapped to its box, in px high, by index: empty until measured. Not the label's TextBounds:
-- that comes back under the screen's UIScale.
local function descriptionHeights(abilities: { TData.TAbility }, scale: () -> number): () -> { number }
	local heights = vide.source({})
	-- Measured as it is drawn, in the player's language and at the page's scale, again as either changes (deferred: a
	-- source is never set inside the effect).
	local asked = 0
	vide.effect(function()
		Translate.Version()
		local drawnAt = scale()
		asked += 1
		local mine = asked
		task.defer(function()
			local width = Layout.DESCRIPTION_WIDTH - 2 * Layout.DESCRIPTION_PAD
			local measured: { [number]: number } = {}
			for index, ability in abilities do
				local words = Translate.T(ability.Description or "")
				measured[index] = drawnHeight(words, Font.DisplayBold, Layout.DESCRIPTION_TEXT, width, drawnAt)
					or Layout.DESCRIPTION_TEXT
			end

			-- A measure yields: a newer one may be in already.
			if mine == asked then heights(measured) end
		end)
	end)
	return heights
end

-- The picked ability's details: its name and ?, its stars, its two stat rows, and the description the ? opens.
-- The stars are built into `marks`, where the Gems a level is paid with find the one they land on: one per level
-- bought, the first not lit outlined.
local function details(
	state: Types.TLobbyState,
	abilities: { TData.TAbility },
	levels: TLevels,
	marks: { GuiObject }
): { Instance }
	-- The name is the panel's title for the picked ability: it slides in from the left and fades (ScreenMotion.Title).
	local named = dealt(state, Timing.ROW_NAME, Shared.TITLE)
	local namedFade = dealt(state, Timing.ROW_NAME, Shared.FADE)
	-- The ? grows in on the name's row with the page and goes with it (or as EQUIPMENT is picked), not again at each
	-- ability picked.
	local helpIn = arrival(state, rowAt(Timing.ROW_NAME), Timing.DEAL)
	local isHelpOpen = state.IsAbilityHelpOpen
	local helpShown = Hand.Spring(function()
		return if isHelpOpen() then 1 else 0
	end, Timing.HELP)
	-- Derived so Visible is written when it flips, not every frame of the spring.
	local isHelpVisible = derive(function(): boolean
		return helpShown() > 0.01
	end)
	local textHeights = descriptionHeights(abilities, state.PageScale)
	local shownAbility = derive(function()
		return abilities[state.ShownAbility()]
	end)

	for index = 1, STARS do
		local popped = dealt(state, Timing.ROW_STARS, Timing.STAR, nil, Shared.STAR_STEP * (index - 1))
		local lit = derive(function(): number
			return if index < levels.Landed() then 1 else 0
		end)
		marks[index] = LevelStars.Star({
			Glyph = Layout.STAR_GLYPH,
			ZIndex = 4,
			Off = Colors.STAR_OFF,
			Now = state.Now,
			Lit = lit,
			IsOutlined = function(): boolean
				return LevelStars.IsOutlined(index, levels.Landed(), MAX_LEVEL)
			end,
			PaidAt = levels.StarPaidAt[index],
			IsGrand = function(): boolean
				return levels.Shards[index] ~= nil
			end,
		}, {
			Name = `Star{index}`,
			Position = UDim2.fromOffset(Layout.STARS.X + Layout.STAR_STEP * (index - 1), Layout.STARS.Y),
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(popped())
				end,
			}),
		})
	end

	return {
		-- Lettered in its kind's colour, fitted short of the ?.
		Lettered.Words({
			Name = "AbilityName",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.fromOffset(
					Layout.ABILITY_NAME.X - math.round(Shared.TITLE_SLIDE * (1 - Motion.Decelerate(named()))),
					Layout.ABILITY_NAME.Y + Layout.ABILITY_NAME_TEXT / 2
				)
			end,
			Text = function()
				local ability = shownAbility()
				return if ability then string.upper(ability.Name) else ""
			end,
			Size = Layout.ABILITY_NAME_TEXT,
			Color = function(): Color3
				local ability = shownAbility()
				return if ability then ACCENTS[ability.Kind] or Palette.Steel else Palette.Steel
			end,
			MaxWidth = Layout.HELP.X - Layout.ABILITY_NAME.X - 16,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTransparency = function()
				return 1 - Motion.Out(namedFade())
			end,
			ZIndex = 4,
		}),
		DetailParts.Help(
			function()
				isHelpOpen(not isHelpOpen())
			end,
			helpIn,
			{
				Position = UDim2.fromOffset(Layout.HELP.X + Layout.HELP_SIZE / 2, Layout.HELP.Y + Layout.HELP_SIZE / 2),
			}
		),
		create("Frame")({
			Name = "Stars",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
			marks,
		}),
		Components.Panel({ Glow = Palette.Green, GlowTransparency = Gesture.ABILITY_GLOW, HasInsetLine = false }, {
			Name = "Description",
			-- It grows down from the middle of its top edge and shrinks back there: the panel has no transparency to fade.
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.DESCRIPTION.X + Layout.DESCRIPTION_WIDTH / 2, Layout.DESCRIPTION.Y),
			Size = function()
				local textHeight = textHeights()[state.ShownAbility()] or Layout.DESCRIPTION_TEXT
				return UDim2.fromOffset(Layout.DESCRIPTION_WIDTH, textHeight + 2 * Layout.DESCRIPTION_PAD)
			end,
			Visible = isHelpVisible,
			ZIndex = 6,
			create("UIScale")({ Scale = helpShown }),
			label({
				Position = UDim2.fromOffset(Layout.DESCRIPTION_PAD, Layout.DESCRIPTION_PAD),
				Size = UDim2.new(1, -2 * Layout.DESCRIPTION_PAD, 1, -2 * Layout.DESCRIPTION_PAD),
				FontFace = Font.DisplayBold,
				TextSize = Layout.DESCRIPTION_TEXT,
				TextWrapped = true,
				TextTransparency = function()
					return 1 - helpShown()
				end,
				AutoLocalize = false,
				Text = function()
					local ability = shownAbility()
					return if ability then Translate.T(ability.Description or "") else ""
				end,
			}),
		}),
	}
end

type TInfoSlab = {
	-- Its place in the foot's order of arrival, and its top left corner.
	Index: number,
	At: Vector2,
	-- Components.Slab's Kind, or a source of one.
	Kind: any,
	Content: { Instance },
	-- Whether the hand lights it; without OnPress it answers the hand and does nothing.
	IsLive: () -> boolean,
	OnPress: (() -> ())?,
	-- Whether it is drawn at all (UPGRADE, for a class owned only).
	IsShown: (() -> boolean)?,
}

-- A slab of the info panel's foot.
local function infoSlab(state: Types.TLobbyState, spec: TInfoSlab): TextButton
	local at = spec.At
	local row = Timing.ROW_SLABS[spec.Index]
	local delay = rowAt(row)
	local hand = Hand.React("Operate", spec.IsLive)
	-- A button grows onto its place on its row, as a card does.
	local shown = infoArrival(state, delay, classRowAt(row), Timing.DEAL)
	local landed = infoLanding(state, delay, classRowAt(row))
	local size = Layout.SLAB_SIZE
	local onPress = spec.OnPress

	return Components.Button({
		Name = `Slab{spec.Index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y / 2)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Visible = spec.IsShown,
		Activated = function()
			hand.Commit()
			if onPress then onPress() end
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return shown() * hand.Scale()
			end,
		}),
		Components.Slab({ Kind = spec.Kind, Brackets = true }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(landed, 3),
			spec.Content,
		}),
	})
end

-- The next level's price over UPGRADE, every details panel's cost block: it flashes pink and shakes its head when a
-- press is refused, and reads the top level once there is nothing left to buy.
-- `shards` is what the same level asks for besides, nil for none; `isGift`, whether GOOBER pays this one.
local function costLine(
	state: Types.TLobbyState,
	cost: () -> number?,
	shards: () -> { ShardsCore.TCost }?,
	lastPaidAt: () -> number,
	isGift: () -> boolean
): { Instance }
	local struck = PriceStrike.Since(state.Now, lobbyGuide.StruckAt)
	local shown = dealt(state, Timing.ROW_COST, Timing.DEAL)
	local refused = derive(function(): number
		return Motion.Fade(state.Now(), state.UpgradeRefusedAt(), Timing.REFUSED)
	end)
	-- In whole px, so it is written only while it shakes.
	local jolt = derive(function(): number
		local at = state.UpgradeRefusedAt()
		return math.round(Timing.JOLT * Motion.Shake(Progress(state.Now(), at, Timing.JOLT_SECONDS), at))
	end)
	local width = Layout.COST_WIDTH

	return Components.FadeGroup("Cost", function(): number
		return Motion.Out(shown())
	end, {
		Position = function()
			return UDim2.fromOffset(
				Layout.COST.X + jolt(),
				Layout.COST.Y - math.round(Shared.PIECE_DROP * (1 - Motion.Decelerate(shown())))
			)
		end,
		Size = UDim2.fromOffset(width, DetailParts.Look.COST_HEIGHT),
		ZIndex = 4,
	}, {
		DetailParts.Cost({
			Width = width,
			Cost = cost,
			Gems = state.Gems,
			-- The tutorial's gift: its price struck out, then nobody's but GOOBER's.
			Gift = function(): string?
				return if isGift() and PriceStrike.IsFree(struck()) then "GOOBER PAYS" else nil
			end,
			GiftTitle = "FREE",
			Strike = { IsOn = isGift, Since = struck },
			Maxed = function(): string
				return Translate.F("LEVEL {level} OF {most}", { level = MAX_LEVEL, most = MAX_LEVEL })
			end,
			Refused = refused,
			Shards = {
				Types = SHARD_TYPES,
				Costs = shards,
				Held = function(shardId: number): number
					return ShardsCore.Left(state.Energy(), shardId, state.UpgradeAsks())
				end,
			},
			Now = state.Now,
			CrownedAt = function(): number
				return lastPaidAt() + Flight.SECONDS
			end,
		}, {}),
	})
end

-- How far the player is on the way to the level whose reward a class is, where another's price stands: its bar runs up as
-- the row comes in.
local function prizeLine(state: Types.TLobbyState, prizeLevel: number): { Instance }
	local shown = dealt(state, Timing.ROW_COST, Timing.DEAL)
	local size = Layout.PRIZE_SIZE
	local width = size.X - 2 * Layout.PRIZE_PAD
	local function never(): number?
		return nil
	end

	return Components.FadeGroup("Prize", function(): number
		return Motion.Out(shown())
	end, {
		Position = function()
			local drop = math.round(Shared.PIECE_DROP * (1 - Motion.Decelerate(shown())))
			return UDim2.fromOffset(Layout.PRIZE.X, Layout.PRIZE.Y - drop)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 4,
	}, {
		Components.DarkPlate({}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Lettered.Words({
				Name = "Level",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Layout.PRIZE_WORDS_Y),
				Text = function()
					return Translate.F("LEVEL {level} / {goal}", { level = state.Level(), goal = prizeLevel })
				end,
				IsVerbatim = true,
				Size = Layout.PRIZE_WORDS,
				MaxWidth = width,
				Color = Palette.Gold,
				ZIndex = 5,
			}),
			SegmentBar.Build({
				Width = width,
				Now = state.Now,
				Of = function(): number
					return prizeLevel
				end,
				Count = derive(function(): number
					return state.Level() * Motion.Out(shown())
				end),
				Goal = state.Level,
				TimeOf = never,
				FullAt = never,
				ZIndex = 5,
			}, { Position = UDim2.fromOffset(Layout.PRIZE_PAD, Layout.PRIZE_BAR_Y) }),
		}),
	})
end

-- The middle of `guiObject` on the screen, nil when it is not on it.
local function centreOf(guiObject: GuiObject?): Vector2?
	if not guiObject or not guiObject.Parent then return nil end
	return guiObject.AbsolutePosition + guiObject.AbsoluteSize / 2
end

-- What the ABILITIES panel holds for `class`: its cards, the picked one's details, its price and the two slabs. Built
-- again for each class picked (infoPanel), so it deals in as the page does.
local function classInfo(state: Types.TLobbyState, actions: Types.TLobbyActions, class: TData.TClass): Frame
	local abilities = table.clone(class.Abilities)
	table.insert(abilities, class.Ultimate)

	-- On a pad the cards draw in, and L2 / R2 (LobbyController) stand in the slots beside them.
	local squeeze = Components.PadSqueeze()
	local names = table.create(#abilities)
	for index, ability in abilities do
		names[index] = string.upper(ability.Name)
	end
	local titleMax = ItemCard.TitleFit(names, Layout.ABILITY_SIZE)
	local cards = table.create(#abilities + 2)
	for index, ability in abilities do
		cards[index] = Kept.Part(function(): TextButton
			return abilityCard(state, actions, index, ability, ability == class.Ultimate, squeeze, titleMax)
		end)
	end
	local rowY = Layout.ABILITY_TOP + Layout.ABILITY_SIZE.Y / 2
	table.insert(
		cards,
		Components.PadSlot({
			Name = "AbilityPrev",
			Middle = ABILITY_ROW_MIDDLE,
			Half = ABILITY_ROW_HALF,
			Y = rowY,
			Side = -1,
			Squeeze = squeeze,
		})
	)
	table.insert(
		cards,
		Components.PadSlot({
			Name = "AbilityNext",
			Middle = ABILITY_ROW_MIDDLE,
			Half = ABILITY_ROW_HALF,
			Y = rowY,
			Side = 1,
			Squeeze = squeeze,
		})
	)

	local key = derive(function(): string
		return Classes.UpgradeKey(class.Id, state.ShownAbility())
	end)
	-- The server's level; the screen shows a level once its Gems have landed, and prices the one a press buys now.
	local level = derive(function(): number
		local levels = state.ClassLevels()[class.Id]
		return if levels then levels[state.ShownAbility()] or 1 else 1
	end)
	local isOwned = derive(function(): boolean
		return state.OwnedClasses()[class.Id] == true
	end)
	local paidAt = derive(function(): { [number]: number }?
		return state.UpgradeFlights()[key()]
	end)
	local levels: TLevels = {
		Landed = derive(function(): number
			return LevelStars.Landed(level(), paidAt(), state.Now())
		end),
		Asked = derive(function(): number
			local asked, abilityKey = level(), key()
			for _, ask in state.UpgradeAsks() do
				if ask.Key == abilityKey then
					asked += 1
				end
			end
			return asked
		end),
		PaidAt = paidAt,
		StarPaidAt = table.create(STARS),
		Shards = {},
	}
	for star = 1, STARS do
		levels.Shards[star] = AbilitiesCore.UpgradeShards(class, star)
	end
	local cost = derive(function(): number?
		return AbilitiesCore.UpgradeCost(class, levels.Asked())
	end)
	local shards = derive(function(): { ShardsCore.TCost }?
		return AbilitiesCore.UpgradeShards(class, levels.Asked())
	end)
	-- The tutorial's gift: this ability's first level, until it is pressed for.
	local isGift = derive(function(): boolean
		return lobbyGuide.IsGift("Level")
			and class == LobbyTutorialCore.CLASS
			and state.ShownAbility() == LobbyTutorialCore.SLOT
			and levels.Asked() == 1
	end)
	-- The Gems still owed for the presses waiting on the server, which the profile has not taken yet.
	local canPay = derive(function(): boolean
		local price = cost()
		if not price or not isOwned() or Classes.IsOff(class) then return false end
		if isGift() then return true end
		local owed = 0
		for _, ask in state.UpgradeAsks() do
			owed += ask.Cost
		end
		if state.Gems() - owed < price then return false end
		return Classes.HasShards(state, class, levels.Asked(), state.UpgradeAsks())
	end)
	-- His gold while it can be bought; past what the Gems reach, or at the top, the slab no press can use.
	local upgradeKind = derive(function(): string
		return if canPay() then "Gold" else "Off"
	end)
	local word = derive(function(): string
		local asked = levels.Asked()
		if asked >= MAX_LEVEL then return "MAX LEVEL" end
		return if isOwned() then Translate.F("UPGRADE TO LV {level}", { level = asked + 1 }) else "LOCKED"
	end)
	-- The foot's second slab: EQUIPPED on the one worn, EQUIP on one owned (the weapons screen's violet), and where a
	-- class not owned comes from.
	local isEquipped = derive(function(): boolean
		return state.EquippedClass() == class.Id
	end)
	local canWear = derive(function(): boolean
		return isOwned() and not isEquipped() and not Classes.IsOff(class)
	end)
	-- A class not owned is sold on its slab as a gun is (the weapons screen's): its Gems price, gold while the Gems held
	-- reach it. A level's prize says its level as a day's says its day, and leads to LEVEL REWARDS.
	local price, prizeLevel = AbilitiesCore.GemsPrice(class), class.LevelPrize
	local priceWord = if price
		then Components.Commas(price)
		elseif prizeLevel then Translate.F("LEVEL {level}", { level = prizeLevel })
		else "LOCKED"
	local priceGlyph = if price then EIcons.Gem elseif prizeLevel then EIcons.Rank else EIcons.Lock
	local canBuy = derive(function(): boolean
		return price ~= nil and state.Gems() >= price and not Classes.IsOff(class)
	end)
	local wearKind = derive(function(): string
		if Classes.IsOff(class) then return "Off" end
		if isEquipped() then return "Go" end
		if isOwned() then return "Violet" end
		if prizeLevel then return "Pink" end
		return if canBuy() then "Gold" else "Off"
	end)
	local wearWord = derive(function(): string
		if Classes.IsOff(class) then return "UNAVAILABLE" end
		if isEquipped() then return "EQUIPPED" end
		if isOwned() then return "EQUIP" end
		return priceWord
	end)
	local wearGlyph = derive(function(): string?
		if Classes.IsOff(class) then return EIcons.Lock end
		if isEquipped() then return EIcons.Check end
		if isOwned() then return nil end
		return priceGlyph
	end)
	-- Each level's Gems fly from the counter into the star it lights, on that star's own stamp, so levels pressed one
	-- after another fly at once.
	local marks: { GuiObject } = {}
	local flights = table.create(STARS)
	for index = 1, STARS do
		levels.StarPaidAt[index] = LevelStars.PaidAt(paidAt, index)
		local function build(): Frame
			return Flight.Build(state, {
				From = function(): Vector2?
					return centreOf(lobbyGuide.Payer() or state.GemsGlyph())
				end,
				To = function(): Vector2?
					return centreOf(marks[index])
				end,
				PaidAt = levels.StarPaidAt[index],
				Shards = levels.Shards[index],
				-- The cost block rides the panel's foot (Bottom), which keeps its place as the panel grows over it.
				ShardFrom = function(type: number): Vector2
					return Layout.COST
						+ Vector2.new(0, lift())
						+ ShardParts.ShardAt(Layout.COST_WIDTH, SHARD_TYPES, type)
				end,
				IsTop = index == STARS,
			})
		end
		-- Seen only as a level is bought: the last of the panel.
		flights[index] = Kept.Part(build)
	end

	return create("Frame")({
		Name = "Content",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		cards,
		Kept.Part(function(): { Instance }
			return details(state, abilities, levels, marks)
		end),
		Kept.Part(function(): Instance
			return statRow(state, actions, abilities, levels, 1)
		end),
		Kept.Part(function(): Instance
			return statRow(state, actions, abilities, levels, 2)
		end),
		-- His rect, so the price and the slabs keep their place as the panel grows over them.
		create("Frame")({
			Name = "Bottom",
			Position = function()
				return UDim2.fromOffset(0, lift())
			end,
			Size = UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y),
			BackgroundTransparency = 1,
			ZIndex = 4,
			-- The upgrade's price and slab, for a class owned only: one not got has nothing to raise, and the slab under
			-- them is how it is got.
			create("Frame")({
				Name = "UpgradeCost",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				Visible = isOwned,
				Kept.Part(function()
					return costLine(state, cost, shards, levels.StarPaidAt[STARS], isGift)
				end),
			}),
			if prizeLevel
				then create("Frame")({
					Name = "PrizeLevel",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Visible = function()
						return not isOwned()
					end,
					Kept.Part(function()
						return prizeLine(state, prizeLevel)
					end),
				})
				else nil,
			Kept.Part(function(): TextButton
				return infoSlab(state, {
					Index = 1,
					At = Layout.UPGRADE,
					IsShown = isOwned,
					Kind = upgradeKind,
					Content = {
						DetailParts.SlabWords({
							Glyph = function()
								return if isOwned() then EIcons.Rank else EIcons.Lock
							end,
							Word = word,
							Kind = upgradeKind,
						}),
					},
					IsLive = canPay,
					OnPress = function()
						actions.UpgradeAbility(class.Id, state.ShownAbility())
					end,
				})
			end),
			Kept.Part(function(): TextButton
				return infoSlab(state, {
					Index = 2,
					At = Layout.EQUIP,
					Kind = wearKind,
					Content = { DetailParts.SlabWords({ Glyph = wearGlyph, Word = wearWord, Kind = wearKind }) },
					IsLive = function(): boolean
						return canWear() or (not isOwned() and (price or prizeLevel) ~= nil)
					end,
					OnPress = function()
						actions.GetClass(class.Id)
					end,
				})
			end),
		}),
		flights,
	})
end

-- The ABILITIES panel: its frame stays, and what it holds is the class on show's (classInfo), built again as each is
-- picked.
local function infoPanel(state: Types.TLobbyState, actions: Types.TLobbyActions): { Instance }
	local shown = panelShown(state, Timing.INFO)
	local drop = panelDrop(state, Timing.INFO)
	local landed = landing(state, Timing.INFO)
	local contents = {}
	for _, class in DataCore.Classes.All do
		contents[class.Id] = function()
			return classInfo(state, actions, class)
		end
	end

	return pageGroup("ClassInfoGroup", shown, {
		panel(state, Timing.INFO + Shared.TITLE_DELAY, "ClassInfo", EIcons.Star, "ABILITIES", nil, {
			AnchorPoint = Vector2.new(1, 0),
			Position = function()
				return UDim2.new(
					1,
					-Layout.INFO_RIGHT + pageSpread.Spread(),
					0,
					Layout.LIST.Y - lift() + math.round(drop())
				)
			end,
			Components.Sheen(landed, 3),
			vide.switch(state.ShownClass)(contents),
		}),
	})
end

-- ============================== EXIT and the dim ==============================

-- `away`: how far it is out of the way of whoever speaks on another page (0 to 1).
local function exitButton(state: Types.TLobbyState, actions: Types.TLobbyActions, away: (() -> number)?): TextButton
	return ExitButton.Build(function(): number
		-- No way out but the tutorial's own while it runs: GOOBER's line stands here.
		if lobbyGuide.IsOn() then return 1 end
		return math.max(ScreenMotion.Gone(state.IsClassesOpen(), elapsedOf(state)), if away then away() else 0)
	end, actions.CloseClasses, { ZIndex = 5 })
end

-- The world behind the screen, darkened as his lobby screens darken it; the dressing room behind it is the stage and
-- stays as lit as it is (dressingRoom). The dim takes every click, so nothing behind the screen is pressed through it.
local function backdrop(state: Types.TLobbyState): Frame
	local isInRoom = dressingRoom.IsAvailable()
	local shown = derive(function(): number
		if isInRoom then return 0 end
		return ScreenMotion.Shown(state.IsClassesOpen(), elapsedOf(state))
	end)

	return create("Frame")({
		Name = "Dim",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = function()
			return 1 - (1 - Colors.DIM_TRANSPARENCY) * shown()
		end,
		BorderSizePixel = 0,
		Active = true,
		ZIndex = 0,
	})
end

-- Whether this place has the dressing room the screen stands the avatar in (a story has none).
function Classes.HasRoom(): boolean
	return dressingRoom.IsAvailable()
end

-- Takes the camera into the dressing room as the screen opens, framing the avatar where its stages stand it, and out
-- as it shuts. Whether it went in: false where there is none, and the world behind is blurred instead.
function Classes.SetInRoom(state: Types.TLobbyState, isIn: boolean): boolean
	if not isIn then
		dressingRoom.Leave()
		return false
	end
	local stand = avatarTurntable.STAND
	return dressingRoom.Enter(state.PageScale, stand.VIEW_TOP + stand.FEET, stand.BODY)
end

-- The EQUIPMENT page as the screen holds it: its pieces, and how long it takes to fade in over this page.
export type TOtherPage = {
	Pieces: { Instance },
	FadeSeconds: number,
	-- What it lays over the whole screen, the tabs and EXIT too, and how far it needs EXIT out of its way.
	Over: any?,
	ExitAway: (() -> number)?,
}

-- The screen, built once; it is drawn only while it is up or leaving. `equipment` is the EQUIPMENT tab's page, nil
-- where there is none (a story of this page alone).
function Classes.Build(state: Types.TLobbyState, actions: Types.TLobbyActions, equipment: TOtherPage?): ScreenGui
	local coverSeconds = if equipment then equipment.FadeSeconds else 0
	local shownClass = derive(function(): TData.TClass
		return Classes.Shown(state)
	end)
	-- The class's passive on its stage, built again for each class picked (a class with none has none). It leaves with
	-- the stage.
	local passiveLeaving = pagePresence(state, 0)
	local passives = {}
	for _, class in DataCore.Classes.All do
		if not class.Passive then continue end
		passives[class.Id] = function()
			return Passive.Build({
				Class = class,
				Now = state.Now,
				At = function(): number
					local at, isPick = classAt(state)
					return at + if isPick then Timing.PICK_PASSIVE else Timing.PASSIVE
				end,
				IsShown = function(): boolean
					return isPageShown(state)
				end,
				Leaving = passiveLeaving,
				Scale = state.PageScale,
			})
		end
	end
	local isDrawn = derive(function(): boolean
		if state.IsClassesOpen() then return true end
		return state.Now() - state.ClassesToggledAt() < ScreenMotion.LEAVE_SECONDS
	end)
	-- Everything but EXIT leaves as one (ScreenMotion): one lift and one fade. Still while the screen is open, where each
	-- panel fades in by itself, so no two groups fade at once.
	local closeShown = derive(function(): number
		if state.IsClassesOpen() then return 1 end
		return ScreenMotion.Shown(false, elapsedOf(state))
	end)
	local function closeShownOn(isClasses: boolean): () -> number
		return derive(function(): number
			return if (state.ClassesPage() == "Classes") == isClasses then closeShown() else 1
		end)
	end
	local closeDrop = derive(function(): number
		if state.IsClassesOpen() then return 0 end
		return ScreenMotion.Drop(false, elapsedOf(state))
	end)
	local nameSlid, nameShown = pageTitle(state, Timing.STAGE_NAME)
	local function buildPage(): { any }
		local stageFrame, celebrate = Stage.Build(state, shownClass, {
			Rings = pagePresence(state, Timing.STAGE),
			Name = nameSlid,
			NameShown = nameShown,
			Tag = classPresence(state, Timing.STAGE_TAG, Timing.PICK_TAG),
			Body = pagePresence(state, Timing.AVATAR),
			Drawn = isDrawn,
		}, function(): boolean
			return isPageShown(state)
		end, {
			vide.switch(state.ShownClass)(passives),
		})

		-- The two panels on turns of their own.
		return {
			stageFrame,
			Kept.Later(function(): { Instance }
				return classList(state, actions, celebrate)
			end, isDrawn),
			Kept.Later(function(): { Instance }
				return infoPanel(state, actions)
			end, isDrawn),
		}
	end

	return create("ScreenGui")({
		Name = "Classes",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Over the lobby's screen, under the settings.
		DisplayOrder = 5,
		Enabled = isDrawn,
		backdrop(state),
		-- His 1920 x 1080 fitted to the window and centred, as the weapons page is, so the two pages' panels and EXIT
		-- stand in one place.
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = state.PageScale }),
			create("Frame")({
				Name = "Screen",
				Position = function()
					return UDim2.fromOffset(0, math.round(closeDrop()))
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 2,
				-- A group a page, and only the one on show fades: a fade moves the whole group in the tree (FadeGroup), and the
				-- equipment pages hold 16,000 objects (the locker's cards and rows) that would go with the classes' 1,300.
				pageGroup("Classes", closeShownOn(true), {
					create("Frame")({
						Name = "ClassesPage",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						Visible = function()
							return isPageDrawn(state, coverSeconds)
						end,
						Kept.Later(buildPage, isDrawn),
					}),
				}),
				pageGroup("Equipment", closeShownOn(false), {
					create("Frame")({
						Name = "EquipmentPage",
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						if equipment then equipment.Pieces else nil,
					}),
				}),
				pageGroup("Tabs", closeShown, { tabs(state, actions) }),
			}),
			exitButton(state, actions, if equipment then equipment.ExitAway else nil),
			if equipment then equipment.Over else nil,
		}),
	})
end

return Classes
