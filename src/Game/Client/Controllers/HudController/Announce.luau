--!nonstrict
-- The squad's announcement: who used NUKE ALL or HEAL ALL, or came into the run, a treasure body's event (on, down
-- with its loot counted up, or gone) and the Cursed Totem's (falling, broken, sunk), on a banner under the wave plate, in the item's colour with its glyph. It lands hard (a white face, one ring thrown off it, the glyph punched in), holds while the light runs
-- across it, and leaves by fading and shrinking. The nuke's counts its kills up as the blast rolls out
-- (EnemiesCore.NUKE_SECONDS). Not in the designer's set: built from his panel, his fonts and his two item colours.
-- An event's banner and its bar are one thing (the user, 2026-12-10): the banner that announces an event flies up into
-- its bar as the bar comes on (FlyIntoBar), and at the event's end the bar flies back down into the banner that says
-- how it ended (FromBar); both flights are drawn here, over the bar (BossBar's EVENT_* times).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local BossBar = require(script.Parent.BossBar)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- In px at 1080: how far under the boss strip (or the bar it grew into) the banner stands, its size and its pieces
-- from its left edge. Its width is its words' and counts' own, between WIDTH_LEAST and WIDTH_MOST.
local Layout = table.freeze({
	-- Straight under it (the user, 2026-12-10: the banner and the bar are one thing, so the space between went): the
	-- two sets of brackets (6 px out each) 12 px apart.
	GAP = 24,
	-- Its brackets' 6 px out, kept clear of the countdown's square as the bar's edge is (clearOfSquare).
	BRACKETS = 6,
	HEIGHT = 84,
	-- The least keeps a short banner from looking stubby under its bar; the most keeps its brackets clear of the
	-- ability column on a 4:3 screen, the narrowest (a longer line is cut short). Five digits of Gold and three of Gems
	-- under the longest words come to about 686.
	WIDTH_LEAST = 420,
	WIDTH_MOST = 700,
	-- Room round the banner inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
	GLYPH = Vector2.new(50, 42),
	PICTURE_SIZE = 56,
	TEXT_LEFT = 96,
	-- Between the longer line and the counts, or the right edge.
	TEXT_RIGHT = 28,
	NAME_TOP = 15,
	NAME_SIZE = 20,
	WORDS_TOP = 39,
	WORDS_SIZE = 30,
	-- Each count: a column at the right end, behind a divider, this much either side of its number at its swell or
	-- its word, whichever is wider.
	COUNT_PAD = 18,
	COUNT_TOP = 14,
	COUNT_SIZE = 36,
	COUNT_LABEL_TOP = 53,
	COUNT_LABEL_SIZE = 20,
})

local Timing = table.freeze({
	-- It arrives a little large and settles, with no overshoot; it leaves a little small. It is never faded in: its
	-- first frame is its white one, and at any less than solid that is a grey one.
	IN = 0.22,
	IN_SCALE = 1.2,
	OUT = 0.28,
	OUT_SCALE = 0.94,
	-- The white the face is born at, and the one ring thrown off the banner: how far it grows, in px.
	FLASH = 0.32,
	RING = 0.5,
	RING_GROWTH = 44,
	-- The glyph is punched in: this large, back to its size a little past it.
	GLYPH = 0.38,
	GLYPH_SCALE = 1.7,
	-- The light across the face, once the banner has settled.
	SHEEN_DELAY = 0.3,
	SHEEN = 0.7,
	-- The count's last number lands with a swell.
	COUNT_PUNCH = 0.28,
	COUNT_PUNCH_SCALE = 0.16,
})

-- The flights between the banner and an event's bar, px at 1080 and seconds (their lengths are BossBar's).
local Morph = table.freeze({
	-- Into the bar: a short dip away from it, squeezed and whitening (the wind-up), then away faster and faster into
	-- the bar (a slam, not a glide). The dip takes this share of the flight, this far.
	DIP = 0.15,
	DIP_PX = 12,
	DIP_SQUEEZE = 0.05,
	-- Its words are gone by this share of the flight.
	WORDS = 0.25,
	-- At its fastest it is this much taller and this much narrower, along its travel.
	STRETCH = 0.5,
	NARROW = 0.14,
	-- Echoes trailing it, each this many seconds behind the one before, this solid.
	ECHO_STEP = 0.028,
	ECHO_SOLID = { 0.4, 0.2 },
	-- Its glyph flies apart on a bow to the bar's tag, out by this share of its trip, landing this big.
	BOW = 0.3,
	GLYPH_LANDED = 30,
	-- The landing on the bar: a white strike that squashes, a ring thrown off it, and chips thrown out of its edges.
	STRIKE = 0.32,
	SQUASH = 0.35,
	RING = 0.5,
	RING_REACH = 30,
	CHIPS = 16,
	CHIP_LIFE = 0.65,
	CHIP_DRAG = 7,
	CHIP_GRAVITY = 260,
})

-- What counted kinds count up over (seconds) and the word under the count; a kind leaves them out for the nuke's.
local COUNT_SECONDS = EnemiesCore.NUKE_SECONDS
local COUNT_LABEL = Translate.Mark("KILLED")
-- A treasure's loot counts up over the fountain's landings (CoinsController's Treasure).
local LOOT_SECONDS = 1.6
local GEM_ACCENT = Theme.Color.Gem
-- The Hot Potato's bomb: its hot orange (PotatoPanel's).
local POTATO_ACCENT = Color3.fromRGB(255, 92, 48)
-- The Boulder Run's molten core (BoulderPanel's).
local BOULDER_ACCENT = Color3.fromRGB(255, 150, 54)

-- A banner's look: its glyph, colour and words, and for a counted one how long its count runs and the word under it
-- (nil: the nuke's).
type TKind = {
	Icon: string,
	Accent: Color3,
	Words: string,
	IsCounted: boolean,
	CountSeconds: number?,
	CountLabel: string?,
	-- A second count beside the first (an event that pays Gold and Gems both): the word under it. Either count at 0
	-- is left out while the other is not.
	SecondLabel: string?,
	-- The name is a player's (who used the item, who came in): drawn as it is, never translated.
	IsName: boolean?,
	-- The sentence the name stands in (a body's: "{name} DOWN"), translated whole.
	Named: string?,
}

local KINDS: { [string]: TKind } = table.freeze({
	Nuke = table.freeze({
		Icon = EIcons.Bomb,
		Accent = Palette.Gold,
		Words = Translate.Mark("NUKED ALL ENEMIES"),
		IsCounted = true,
		IsName = true,
	}),
	-- The run's mission (MissionsController): what it is for as it starts, and the way home once it is done.
	MissionOn = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Color3.fromRGB(226, 110, 255),
		Words = Translate.Mark("BREAK THE CRYSTALS"),
		IsCounted = false,
	}),
	MissionDone = table.freeze({
		Icon = EIcons.MeteorCrystal,
		Accent = Palette.Green,
		Words = Translate.Mark("PODS ARE COMING!"),
		IsCounted = false,
	}),
	-- A treasure body (EventsController.Treasure): it came on, it fell with this player's loot, or it got away.
	GoldOn = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Gold,
		Words = Translate.Mark("KILL IT BEFORE IT DIGS AWAY"),
		IsCounted = false,
		Named = Translate.Mark("{name}!"),
	}),
	GemOn = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("KILL IT BEFORE IT DIGS AWAY"),
		IsCounted = false,
		Named = Translate.Mark("{name}!"),
	}),
	GoldDown = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Gold,
		Words = Translate.Mark("JACKPOT!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		Named = Translate.Mark("{name} DOWN"),
	}),
	GemDown = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("JACKPOT!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GEMS"),
		Named = Translate.Mark("{name} DOWN"),
	}),
	-- It fell, but this player never hit it: the loot is split by damage.
	GoldNone = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		IsCounted = false,
		Named = Translate.Mark("{name} DOWN"),
	}),
	GemNone = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		IsCounted = false,
		Named = Translate.Mark("{name} DOWN"),
	}),
	GoldAway = table.freeze({
		Icon = EIcons.GoldZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("GOT AWAY"),
		IsCounted = false,
	}),
	GemAway = table.freeze({
		Icon = EIcons.GemZombie,
		Accent = Palette.Grey,
		Words = Translate.Mark("GOT AWAY"),
		IsCounted = false,
	}),
	-- The Cursed Totem (EventsController.Totem): falling, broken (its prize counted up, or nothing for a player who
	-- never hit it), or sunk with its time.
	TotemOn = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Theme.Color.Curse,
		Words = Translate.Mark("BREAK IT FOR ITS LOOT"),
		IsCounted = false,
	}),
	TotemDown = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Theme.Color.Curse,
		Words = Translate.Mark("CURSE BROKEN"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
	}),
	TotemNone = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO HITS, NO LOOT"),
		IsCounted = false,
	}),
	TotemGone = table.freeze({
		Icon = EIcons.CursedTotem,
		Accent = Palette.Grey,
		Words = Translate.Mark("THE CURSE FADED"),
		IsCounted = false,
	}),
	-- The treasure hunt (EventsController.Hunt), landing where its panel (HuntPanel) stood: over with this player's
	-- Gold and Gems from its chests counted up, over with none for them, or its time up with nothing dug for them.
	HuntDone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Gold,
		Words = Translate.Mark("TREASURE FOUND!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	HuntNone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO DIGGING, NO LOOT"),
		IsCounted = false,
	}),
	HuntGone = table.freeze({
		Icon = EIcons.TreasureHunt,
		Accent = Palette.Grey,
		Words = Translate.Mark("TIME UP"),
		IsCounted = false,
	}),
	-- The meteor shower (EventsController.Meteor), landing where its panel (MeteorPanel) stood: over with this player's
	-- Gold and Gems from its crystals counted up, or over with none mined by them.
	MeteorDone = table.freeze({
		Icon = EIcons.MeteorShower,
		Accent = Palette.Violet,
		Words = Translate.Mark("CRYSTALS MINED!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	MeteorNone = table.freeze({
		Icon = EIcons.MeteorShower,
		Accent = Palette.Grey,
		Words = Translate.Mark("NO MINING, NO LOOT"),
		IsCounted = false,
	}),
	-- The Gem Drill (EventsController.Drill), landing where its panel (DrillPanel) stood: dug to its jackpot with this
	-- player's Gold and Gems counted up, broken with what it paid before or with nothing, or recalled as a boss came.
	DrillDone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = GEM_ACCENT,
		Words = Translate.Mark("JACKPOT STRUCK!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	DrillBroken = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Theme.Color.HealthLow,
		Words = Translate.Mark("DRILL DESTROYED"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	DrillNone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Palette.Grey,
		Words = Translate.Mark("DRILL DESTROYED"),
		IsCounted = false,
	}),
	DrillGone = table.freeze({
		Icon = EIcons.GemDrill,
		Accent = Palette.Grey,
		Words = Translate.Mark("DRILL RECALLED"),
		IsCounted = false,
	}),
	-- The Crystal Siege (EventsController.Siege), landing where its panel (SiegePanel) stood: held to the end with this
	-- player's prize Gold and Gems counted up, shattered by the crowd (every player the first step), or called off as a boss came.
	SiegeDone = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Color3.fromRGB(60, 255, 205),
		Words = Translate.Mark("CRYSTAL HELD!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	SiegeBroken = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Theme.Color.HealthLow,
		Words = Translate.Mark("CRYSTAL SHATTERED"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	SiegeGone = table.freeze({
		Icon = EIcons.SiegeCrystal,
		Accent = Palette.Grey,
		Words = Translate.Mark("SIEGE CALLED OFF"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	-- The Crusher (EventsController.Crusher), landing where its panel (CrusherPanel) stood: its slams done with this
	-- player's Gold and Gems from them counted up, done with nothing crushed, or recalled as a boss came.
	CrusherDone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Gold,
		Words = Translate.Mark("CRUSHED IT!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	CrusherNone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Grey,
		Words = Translate.Mark("NOTHING CRUSHED"),
		IsCounted = false,
	}),
	CrusherGone = table.freeze({
		Icon = EIcons.Crusher,
		Accent = Palette.Grey,
		Words = Translate.Mark("CRUSHER RECALLED"),
		IsCounted = false,
	}),
	-- The Hot Potato (EventsController.Potato), landing where its panel (PotatoPanel) stood: its holder's SACRIFICE with
	-- their Gold and Gems counted up, the blast's kills and Gold counted up for the rest (or for a holder it spared), or defused as a
	-- boss came.
	PotatoSacrifice = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = POTATO_ACCENT,
		Words = Translate.Mark("SACRIFICE!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	PotatoBoom = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = POTATO_ACCENT,
		Words = Translate.Mark("BOOM!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("KILLED"),
		SecondLabel = Translate.Mark("GOLD"),
	}),
	PotatoSpared = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = Palette.Gold,
		Words = Translate.Mark("SPARED!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("KILLED"),
		SecondLabel = Translate.Mark("GOLD"),
	}),
	PotatoDefused = table.freeze({
		Icon = EIcons.HotPotato,
		Accent = Palette.Grey,
		Words = Translate.Mark("BOMB DEFUSED"),
		IsCounted = false,
	}),
	-- The Boulder Run (EventsController.Boulder), landing where its panel (BoulderPanel) stood: burst with this player's
	-- Gold and Gems counted up, or crumbled as a boss came.
	BoulderBurst = table.freeze({
		Icon = EIcons.Boulder,
		Accent = BOULDER_ACCENT,
		Words = Translate.Mark("THE BOULDER BURST!"),
		IsCounted = true,
		CountSeconds = LOOT_SECONDS,
		CountLabel = Translate.Mark("GOLD"),
		SecondLabel = Translate.Mark("GEMS"),
	}),
	BoulderCrumbled = table.freeze({
		Icon = EIcons.Boulder,
		Accent = Palette.Grey,
		Words = Translate.Mark("THE BOULDER CRUMBLED"),
		IsCounted = false,
	}),
	Heal = table.freeze({
		Icon = EIcons.Potion,
		Accent = Palette.Green,
		Words = Translate.Mark("HEALED ALL PLAYERS"),
		IsCounted = false,
		IsName = true,
	}),
	-- The results' REVIVE: the squad back up and the crowd thrown away.
	Revive = table.freeze({
		Icon = EIcons.Revive,
		Accent = Palette.Pink,
		Words = Translate.Mark("REVIVED THE SQUAD"),
		IsCounted = false,
		IsName = true,
	}),
	-- A friend came into the run.
	Joined = table.freeze({
		Icon = EIcons.AddFriend,
		Accent = Palette.Green,
		Words = Translate.Mark("JOINED THE SQUAD"),
		IsCounted = false,
		IsName = true,
	}),
})

local Announce = {}

-- How long a banner is up, start to gone: the HUD's clock runs that long for it.
Announce.SECONDS = BossBar.BANNER_SECONDS
-- How long the flight into an event's bar and its landing run: the HUD's clock runs that long for it.
Announce.INTO_BAR_SECONDS = BossBar.EVENT_FLIGHT_IN + Morph.CHIP_LIFE

-- An event's bar has just come on (BossBar stamped it): the banner `kind` announcing it, if it is still up and not yet
-- leaving, flies into it now instead of fading. Returns whether it did.
function Announce.FlyIntoBar(state: Types.THudState, kind: string, now: number): boolean
	local announce = state.Announce
	if announce.Kind() ~= kind or announce.FromBar() then return false end
	local age = now - announce.At()
	if age < 0 or age >= Announce.SECONDS - Timing.OUT then return false end
	announce.LeftAt(now)
	return true
end

-- Puts up the banner `kind` born out of an event's fallen bar: the bar holds its word, flies down and opens into it.
-- Returns when the banner lands (its own arrival).
function Announce.FromBar(state: Types.THudState, kind: string, name: string, count: number, now: number): number
	local at = now + BossBar.EVENT_LIFT + BossBar.EVENT_FLIGHT_OUT
	local announce = state.Announce
	announce.Kind(kind)
	announce.Name(name)
	announce.Count(count)
	announce.Second(0)
	announce.At(at)
	announce.LeftAt(-math.huge)
	announce.FromBar(true)
	return at
end

-- One line of words, `right()` px short of the banner's right edge.
local function line(top: number, size: number, right: () -> number, props: { [any]: any }): TextLabel
	return create("TextLabel")({
		Position = UDim2.fromOffset(Layout.TEXT_LEFT, top),
		Size = function()
			return UDim2.new(1, -Layout.TEXT_LEFT - right(), 0, size)
		end,
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = size,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextTruncate = Enum.TextTruncate.AtEnd,
		ZIndex = 2,
		-- Translated by the caller, as the banner measured it.
		AutoLocalize = false,
		props,
	})
end

-- ============================== The flights ==============================

-- One chip thrown out of the bar by the banner's landing: where on the bar it leaves from (x a share of its half
-- width, which edge), its speed in px a second, its size and spin, and how far toward white it is lifted.
type TChip = {
	Along: number,
	IsTop: boolean,
	Velocity: Vector2,
	Size: number,
	Spin: number,
	Lift: number,
}

-- A rect drawn this frame: its middle (x from the screen's centre) and size, in px at 1080.
type TRect = { Centre: Vector2, Size: Vector2 }

-- Where a flight is this frame: its panel, how white it is and how much of its colour covers its face, its words'
-- solidity, its glyph and its echoes. nil while nothing flies.
type TFlight = {
	Rect: TRect,
	White: number,
	Tint: number,
	Words: number,
	Glyph: TRect,
	GlyphShown: number,
	Echoes: { TRect? },
	Accent: Color3,
}

-- The banner's panel `t` (0 to 1) of the way into the bar: a dip away from it, then faster and faster into it,
-- stretched along its way as it speeds up. Also returns how far it has gone (0 to 1) and the dip (0 to 1 and back).
local function intoBar(from: TRect, to: TRect, t: number): (TRect, number, number)
	local dip = Motion.Bump(math.clamp(t / Morph.DIP, 0, 1))
	local u = math.clamp((t - Morph.DIP) / (1 - Morph.DIP), 0, 1)
	local k = u ^ 1.5
	local away = (from.Centre - to.Centre).Unit
	local size = from.Size:Lerp(to.Size, k)
	return {
		Centre = from.Centre:Lerp(to.Centre, k) + away * (Morph.DIP_PX * dip),
		Size = Vector2.new(
			size.X * (1 - Morph.NARROW * u) * (1 + 0.6 * Morph.DIP_SQUEEZE * dip),
			size.Y * (1 + Morph.STRETCH * u) * (1 - Morph.DIP_SQUEEZE * dip)
		),
	},
		k,
		dip
end

-- The bar's panel `t` (0 to 1) of the way out to the banner: away at once, gentle onto it, stretched while fast.
local function outOfBar(from: TRect, to: TRect, t: number): (TRect, number)
	local k = Motion.Decelerate(t)
	local speed = (1 - t) * (1 - t)
	local size = from.Size:Lerp(to.Size, k)
	return {
		Centre = from.Centre:Lerp(to.Centre, k),
		Size = Vector2.new(size.X * (1 - Morph.NARROW * speed), size.Y * (1 + Morph.STRETCH * speed)),
	},
		k
end

-- A point `k` of the way along a bow from `from` to `to`, out to the left by BOW of the trip.
local function bowed(from: Vector2, to: Vector2, k: number): Vector2
	local trip = to - from
	local side = Vector2.new(-trip.Y, trip.X).Unit
	if side.X > 0 then side = -side end
	local control = (from + to) / 2 + side * (trip.Magnitude * Morph.BOW)
	local a = from:Lerp(control, k)
	return a:Lerp(control:Lerp(to, k), k)
end

local function place(rect: TRect?): UDim2
	if not rect then return UDim2.new() end
	return UDim2.new(0.5, math.round(rect.Centre.X), 0, math.round(rect.Centre.Y))
end

local function sizeOf(rect: TRect?): UDim2
	if not rect then return UDim2.new() end
	return UDim2.fromOffset(math.round(rect.Size.X), math.round(rect.Size.Y))
end

-- The name line in the player's language: a player's name as it is, a body's or an event's translated, in its kind's
-- sentence when it has one.
local function nameText(look: TKind, name: string): string
	local upper = string.upper(name)
	if look.IsName then return upper end
	local words = Translate.T(upper)
	return if look.Named then Translate.F(look.Named, { name = words }) else words
end

-- The two flights between the banner and an event's bar, over both. `bannerRect` is where the banner stands (its
-- middle and size), `barDrop` how far the event's bar stands lowered.
local function flights(state: Types.THudState, kind: () -> TKind, bannerRect: () -> TRect, barDrop: () -> number): Frame
	local announce = state.Announce
	-- Derived, so the chips' many bindings share one rect a frame.
	local barRect = derive(function(): TRect
		local corner = BossBar.FILL_CORNER
		local size = BossBar.FILL_SIZE
		return {
			Centre = Vector2.new(corner.X + size.X / 2, BossBar.TOP + barDrop() + corner.Y + size.Y / 2),
			Size = size,
		}
	end)
	local tagMiddle = function(): Vector2
		return BossBar.TAG_MIDDLE + Vector2.new(0, BossBar.TOP + barDrop())
	end
	local glyphOf = function(rect: TRect, scale: number): Vector2
		return rect.Centre + (Layout.GLYPH - rect.Size / scale / 2) * scale
	end

	-- Seconds since the banner landed in the bar (its stamps read before the clock, so a banner at rest reads none).
	local landedAge = derive(function(): number?
		local leftAt = announce.LeftAt()
		if leftAt < announce.At() then return nil end
		local age = state.Now() - leftAt - BossBar.EVENT_FLIGHT_IN
		return if age >= 0 and age < Morph.CHIP_LIFE then age else nil
	end)

	local flight = derive(function(): TFlight?
		local leftAt, at, isFromBar = announce.LeftAt(), announce.At(), announce.FromBar()
		local isInto = leftAt >= at
		if not isInto and not isFromBar then return nil end
		local now = state.Now()
		local seconds = if isInto then BossBar.EVENT_FLIGHT_IN else BossBar.EVENT_FLIGHT_OUT
		local startedAt = if isInto then leftAt else at - seconds
		local t = (now - startedAt) / seconds
		if t < 0 or t >= 1 then return nil end

		local look = kind()
		local banner = bannerRect()
		local bar = barRect()
		local echoes = table.create(#Morph.ECHO_SOLID)
		for index in Morph.ECHO_SOLID do
			local behind = t - index * Morph.ECHO_STEP / seconds
			if behind <= 0 then continue end
			echoes[index] = if isInto then (intoBar(banner, bar, behind)) else (outOfBar(bar, banner, behind))
		end
		if isInto then
			local rect, k, dip = intoBar(banner, bar, t)
			local glyphSize = Lerp(Layout.PICTURE_SIZE, Morph.GLYPH_LANDED, k) * (1 + 0.25 * dip)
			return {
				Rect = rect,
				White = 0.5 * dip + 0.6 * k * k,
				Tint = 0.9 * k ^ 0.6,
				Words = 1 - math.clamp(t / Morph.WORDS, 0, 1),
				Glyph = {
					Centre = bowed(glyphOf(banner, 1), tagMiddle(), k),
					Size = Vector2.new(glyphSize, glyphSize),
				},
				GlyphShown = 1 - math.clamp((k - 0.8) / 0.2, 0, 1),
				Echoes = echoes,
				Accent = look.Accent,
			}
		end
		-- Out: the banner it lands as is born at its arrival's scale and white (Build), so the swap is unseen.
		local landing = { Centre = banner.Centre, Size = banner.Size * Timing.IN_SCALE }
		local rect, k = outOfBar(bar, landing, t)
		local glyphSize = Lerp(Morph.GLYPH_LANDED, Layout.PICTURE_SIZE * Timing.GLYPH_SCALE * Timing.IN_SCALE, k)
		return {
			Rect = rect,
			White = math.max(0.5 * (1 - math.clamp(t / 0.3, 0, 1)), 0.95 * t * t * t),
			Tint = 0.9 * (1 - k),
			Words = 0,
			Glyph = {
				Centre = bowed(tagMiddle(), glyphOf(landing, Timing.IN_SCALE), k),
				Size = Vector2.new(glyphSize, glyphSize),
			},
			GlyphShown = 1 - math.clamp((t - 0.75) / 0.25, 0, 1),
			Echoes = echoes,
			Accent = look.Accent,
		}
	end)

	-- Derived: the flight changes every frame, its colour never mid-flight.
	local accent = derive(function(): Color3
		local now = flight()
		return if now then now.Accent else kind().Accent
	end)

	local echoes = {}
	for index, solid in Morph.ECHO_SOLID do
		echoes[index] = create("Frame")({
			Name = "Echo" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 2,
			BackgroundColor3 = accent,
			BackgroundTransparency = 1 - solid,
			Visible = function()
				local now = flight()
				return now ~= nil and now.Echoes[index] ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Echoes[index] else nil)
			end,
			Size = function()
				local now = flight()
				return sizeOf(if now then now.Echoes[index] else nil)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		})
	end

	local function words(top: number, size: number, color: () -> Color3, text: () -> string): TextLabel
		return create("TextLabel")({
			Position = UDim2.fromOffset(Layout.TEXT_LEFT, top),
			Size = function()
				return UDim2.fromOffset(bannerRect().Size.X - Layout.TEXT_LEFT - Layout.TEXT_RIGHT, size)
			end,
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = size,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			ZIndex = 7,
			TextColor3 = color,
			-- Translated by the caller, as the banner measured it.
			AutoLocalize = false,
			Text = text,
			TextTransparency = function()
				local now = flight()
				return if now then 1 - now.Words else 1
			end,
		})
	end

	-- Chips thrown out of the bar's edges by the landing: the same throw every landing, evenly along the bar and
	-- jittered so it has no gaps and no pattern (UI.md 5j, Bursts).
	local random = Random.new(41)
	local chips = table.create(Morph.CHIPS)
	for index = 1, Morph.CHIPS do
		local isTop = index % 2 == 1
		local spread = math.rad(random:NextNumber(-38, 38))
		local speed = random:NextNumber(320, 700)
		local chip: TChip = {
			Along = ((index - 0.5) / Morph.CHIPS * 2 - 1) * 0.92 + random:NextNumber(-0.04, 0.04),
			IsTop = isTop,
			Velocity = Vector2.new(math.sin(spread), if isTop then -math.cos(spread) else math.cos(spread)) * speed,
			Size = random:NextNumber(6, 11),
			Spin = random:NextNumber(-900, 900),
			Lift = random:NextNumber(0.15, 0.7),
		}
		chips[index] = create("Frame")({
			Name = "Chip",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 5,
			BackgroundColor3 = function()
				return accent():Lerp(Palette.White, chip.Lift)
			end,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				local age = landedAge()
				if not age then return UDim2.new() end
				local bar = barRect()
				local origin = bar.Centre
					+ Vector2.new(chip.Along * bar.Size.X / 2, (if chip.IsTop then -1 else 1) * bar.Size.Y / 2)
				local flown = chip.Velocity * ((1 - math.exp(-Morph.CHIP_DRAG * age)) / Morph.CHIP_DRAG)
				local at = origin + flown + Vector2.new(0, 0.5 * Morph.CHIP_GRAVITY * age * age)
				return UDim2.new(0.5, math.round(at.X), 0, math.round(at.Y))
			end,
			Size = function()
				local age = landedAge() or 0
				local born = Motion.OutBack(math.clamp(age / 0.08, 0, 1))
				local side = math.max(math.round(chip.Size * born * (1 - 0.5 * age / Morph.CHIP_LIFE)), 1)
				return UDim2.fromOffset(side, side)
			end,
			Rotation = function()
				local age = landedAge() or 0
				return chip.Spin * (1 - math.exp(-2 * age)) / 2
			end,
			BackgroundTransparency = function()
				local age = landedAge() or 0
				return math.clamp((age / Morph.CHIP_LIFE - 0.6) / 0.4, 0, 1)
			end,
		})
	end

	return create("Frame")({
		Name = "Flights",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 7,
		echoes,
		Components.Panel({ Stroke = accent, Glow = accent, GlowTransparency = 0.45, HasInsetLine = false }, {
			Name = "Flying",
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 3,
			ClipsDescendants = true,
			Visible = function()
				return flight() ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Rect else nil)
			end,
			Size = function()
				local now = flight()
				return sizeOf(if now then now.Rect else nil)
			end,
			words(Layout.NAME_TOP, Layout.NAME_SIZE, accent, function()
				return nameText(kind(), announce.Name())
			end),
			words(Layout.WORDS_TOP, Layout.WORDS_SIZE, function()
				return Palette.White
			end, function()
				return Translate.T(kind().Words)
			end),
			create("Frame")({
				Name = "Tint",
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				ZIndex = 8,
				BackgroundColor3 = accent,
				BackgroundTransparency = function()
					local now = flight()
					return if now then 1 - now.Tint else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			create("Frame")({
				Name = "White",
				Size = UDim2.fromScale(1, 1),
				BorderSizePixel = 0,
				ZIndex = 9,
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = function()
					local now = flight()
					return if now then 1 - now.White else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
		}),
		-- The landing: the bar struck white past its edges, and a ring thrown off it.
		create("Frame")({
			Name = "Strike",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BorderSizePixel = 0,
			ZIndex = 4,
			BackgroundColor3 = Palette.White,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				return place(barRect())
			end,
			Size = function()
				local age = landedAge() or Morph.STRIKE
				local k = Motion.Fade(age, 0, Morph.STRIKE)
				local size = barRect().Size
				return UDim2.fromOffset(math.round(size.X + 16 * k), math.round(size.Y * (1 + Morph.SQUASH * k)))
			end,
			BackgroundTransparency = function()
				local k = Motion.Fade(landedAge() or Morph.STRIKE, 0, Morph.STRIKE)
				return 1 - 0.9 * k * k
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		create("Frame")({
			Name = "LandRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			BackgroundTransparency = 1,
			ZIndex = 1,
			Visible = function()
				return landedAge() ~= nil
			end,
			Position = function()
				return place(barRect())
			end,
			Size = function()
				local p = Progress(landedAge() or Morph.RING, 0, Morph.RING)
				local grown = math.round(Morph.RING_REACH * Motion.Out(p))
				local size = barRect().Size
				return UDim2.fromOffset(size.X + 2 * grown, size.Y + 2 * grown)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Thickness = 2,
				Color = accent,
				Transparency = function()
					return 1 - 0.85 * Motion.Fade(landedAge() or Morph.RING, 0, Morph.RING)
				end,
			}),
		}),
		chips,
		Components.Picture(function()
			return kind().Icon
		end, {
			Name = "Glyph",
			AnchorPoint = Vector2.new(0.5, 0.5),
			ZIndex = 6,
			Visible = function()
				return flight() ~= nil
			end,
			Position = function()
				local now = flight()
				return place(if now then now.Glyph else nil)
			end,
			Size = function()
				local now = flight()
				return Components.PictureBox(if now then math.round(now.Glyph.Size.X) else 0)
			end,
			ImageTransparency = function()
				local now = flight()
				return if now then 1 - now.GlyphShown else 1
			end,
		}),
	})
end

-- How wide a count's column is for `total` under `label`. Every number it counts up through has at most its digits.
local function countWidth(total: number, label: string): number
	local number = EventPanel.Width(string.rep("0", #tostring(total)), Layout.COUNT_SIZE)
	local widest =
		math.max(number * (1 + Timing.COUNT_PUNCH_SCALE), EventPanel.Width(Translate.T(label), Layout.COUNT_LABEL_SIZE))
	return math.ceil(widest) + Layout.COUNT_PAD * 2
end

-- From Wave.Build: `barDrop` is how far an event's bar stands lowered (the flights go to and from it), `barBottom` the
-- boss strip's or bar's bottom edge now and `clearOfSquare` the highest the countdown's square leaves free, so the
-- banner stands straight under the strip and steps down with it, or out of the square's way while a countdown runs.
-- Returns the banner, and its bottom edge (its brackets') while it stands, 0 otherwise.
function Announce.Build(
	state: Types.THudState,
	barDrop: () -> number,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local announce = state.Announce
	-- The last kind shown stays drawn while nothing is up, so the banner never changes under its own fade.
	local kind = function()
		return KINDS[announce.Kind()] or KINDS.Nuke
	end
	local accent = function(): Color3
		return kind().Accent
	end
	-- Seconds since it went up, held at SECONDS once it is gone: the HUD's clock also runs for other pieces (a
	-- prompted item breathes every frame), and held, nothing below is worked out again for them. Below 0 for one still
	-- to be born out of a bar.
	local elapsed = derive(function(): number
		return math.min(state.Now() - announce.At(), Announce.SECONDS)
	end)
	-- It flew into an event's bar: gone at once, the flight carrying its look.
	local hasLeft = derive(function(): boolean
		local leftAt = announce.LeftAt()
		return leftAt >= announce.At() and state.Now() >= leftAt
	end)
	-- 0 gone, 1 up.
	local shown = function(): number
		return 1 - Motion.Accelerate(Progress(elapsed(), Announce.SECONDS - Timing.OUT, Timing.OUT))
	end
	-- A kind with a second count shows each that is not 0, and the first alone when both are. Its sizes are worked out
	-- once a banner, not each frame it moves.
	local secondShown = derive(function(): boolean
		local look = kind()
		return look.IsCounted and look.SecondLabel ~= nil and announce.Second() > 0
	end)
	local countShown = derive(function(): boolean
		return kind().IsCounted and (announce.Count() > 0 or not secondShown())
	end)
	local firstLabel = function(): string
		return kind().CountLabel or COUNT_LABEL
	end
	local secondLabel = function(): string
		return kind().SecondLabel or ""
	end
	-- 0 for a count not shown.
	local firstWidth = derive(function(): number
		return if countShown() then countWidth(announce.Count(), firstLabel()) else 0
	end)
	local secondWidth = derive(function(): number
		return if secondShown() then countWidth(announce.Second(), secondLabel()) else 0
	end)
	local textRight = derive(function(): number
		return Layout.TEXT_RIGHT + firstWidth() + secondWidth()
	end)
	local width = derive(function(): number
		local name = EventPanel.Width(nameText(kind(), announce.Name()), Layout.NAME_SIZE)
		local words = EventPanel.Width(Translate.T(kind().Words), Layout.WORDS_SIZE)
		local fitted = Layout.TEXT_LEFT + math.ceil(math.max(name, words)) + textRight()
		return math.clamp(fitted, Layout.WIDTH_LEAST, Layout.WIDTH_MOST)
	end)
	local countSeconds = function(): number
		return kind().CountSeconds or COUNT_SECONDS
	end
	-- Its middle: straight under the strip or the bar, and under the countdown's square while one runs.
	local centreY = function(): number
		return math.round(math.max(barBottom() + Layout.GAP, clearOfSquare() + Layout.BRACKETS) + Layout.HEIGHT / 2)
	end
	-- Where it stands, for its flights. One that flew into the bar flies from where it last stood: the bar grows down
	-- over that place as it flies.
	local leftFromY = centreY()
	local bannerRect = function(): TRect
		local y = if announce.LeftAt() >= announce.At() then leftFromY else centreY()
		return { Centre = Vector2.new(0, y), Size = Vector2.new(width(), Layout.HEIGHT) }
	end

	-- One count's column, behind a divider: its number counted up and landing with a swell, the word under it.
	local function countColumn(
		order: number,
		columnWidth: () -> number,
		total: () -> number,
		label: () -> string
	): Frame
		return create("Frame")({
			Name = "Count",
			LayoutOrder = order,
			Size = function()
				return UDim2.new(0, columnWidth(), 1, 0)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return columnWidth() > 0
			end,
			create("Frame")({
				Name = "Divider",
				Position = UDim2.fromOffset(0, 14),
				Size = UDim2.new(0, 2, 1, -28),
				BackgroundColor3 = accent,
				BackgroundTransparency = 0.6,
				BorderSizePixel = 0,
			}),
			create("TextLabel")({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0, Layout.COUNT_TOP + Layout.COUNT_SIZE / 2),
				Size = UDim2.new(1, -8, 0, Layout.COUNT_SIZE),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.COUNT_SIZE,
				TextColor3 = accent,
				AutoLocalize = false,
				Text = function()
					return tostring(math.round(total() * Motion.Out(Progress(elapsed(), 0, countSeconds()))))
				end,
				create("UIScale")({
					Scale = function()
						local landed = Progress(elapsed(), countSeconds(), Timing.COUNT_PUNCH)
						return 1 + Timing.COUNT_PUNCH_SCALE * Motion.Bump(landed)
					end,
				}),
			}),
			create("TextLabel")({
				Position = UDim2.fromOffset(0, Layout.COUNT_LABEL_TOP),
				Size = UDim2.new(1, 0, 0, Layout.COUNT_LABEL_SIZE),
				BackgroundTransparency = 1,
				FontFace = Font.DisplayBold,
				TextSize = Layout.COUNT_LABEL_SIZE,
				TextColor3 = Palette.Lavender,
				-- Measured by countWidth.
				AutoLocalize = false,
				Text = function()
					return Translate.T(label())
				end,
			}),
		})
	end

	local function isStanding(): boolean
		local t = elapsed()
		return announce.Kind() ~= "" and t >= 0 and t < Announce.SECONDS and not hasLeft()
	end
	local function bottom(): number
		return if isStanding() then centreY() + Layout.HEIGHT / 2 + Layout.BRACKETS else 0
	end

	local banner = create("Frame")({
		Name = "Announce",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local y = centreY()
			if not hasLeft() then leftFromY = y end
			return UDim2.new(0.5, 0, 0, y)
		end,
		Size = function()
			return UDim2.fromOffset(width(), Layout.HEIGHT)
		end,
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = isStanding,
		create("UIScale")({
			Scale = function()
				local t = elapsed()
				local arriving = Lerp(Timing.IN_SCALE, 1, Motion.Decelerate(Progress(t, 0, Timing.IN)))
				local leaving =
					Lerp(1, Timing.OUT_SCALE, Motion.Accelerate(Progress(t, Announce.SECONDS - Timing.OUT, Timing.OUT)))
				return arriving * leaving
			end,
		}),
		-- One ring: the banner's outline thrown off it as it lands, growing by pixels and thinning out.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = function()
				local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(elapsed(), 0, Timing.RING)))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({
				Thickness = 2,
				Color = accent,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(elapsed(), 0, Timing.RING)
				end,
			}),
		}),
		create("CanvasGroup")({
			Name = "Banner",
			Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
			Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
			BackgroundTransparency = 1,
			GroupTransparency = function()
				return 1 - shown()
			end,
			Components.Panel({
				Stroke = accent,
				Glow = accent,
				GlowTransparency = 0.45,
				Brackets = true,
				-- No banner draws the line inset round the face (the user's, 2026-12-10 and 2026-12-16).
				HasInsetLine = false,
			}, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(function()
					return kind().Icon
				end, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GLYPH.X, Layout.GLYPH.Y),
					Size = Components.PictureBox(Layout.PICTURE_SIZE),
					ZIndex = 2,
					create("UIScale")({
						Scale = function()
							return Lerp(Timing.GLYPH_SCALE, 1, Motion.OutBack(Progress(elapsed(), 0, Timing.GLYPH)))
						end,
					}),
				}),
				line(Layout.NAME_TOP, Layout.NAME_SIZE, textRight, {
					TextColor3 = accent,
					Text = function()
						return nameText(kind(), announce.Name())
					end,
				}),
				line(Layout.WORDS_TOP, Layout.WORDS_SIZE, textRight, {
					TextColor3 = Palette.White,
					Text = function()
						return Translate.T(kind().Words)
					end,
				}),
				-- The counts at its right end, a hidden one taking no room.
				create("Frame")({
					Name = "Counts",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 2,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					countColumn(1, firstWidth, announce.Count, firstLabel),
					countColumn(2, secondWidth, announce.Second, secondLabel),
				}),
				-- Born white: the banner's own first frame is its brightest.
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 4,
					BackgroundTransparency = function()
						local left = Motion.Fade(elapsed(), 0, Timing.FLASH)
						return 1 - 0.95 * left * left
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
				create("Frame")({
					Name = "SheenWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					Components.Sheen(function()
						return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
					end, 3),
				}),
			}),
		}),
	})

	return create("Frame")({
		Name = "Announcements",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 6,
		banner,
		flights(state, kind, bannerRect, barDrop),
	}),
		bottom
end

return Announce
