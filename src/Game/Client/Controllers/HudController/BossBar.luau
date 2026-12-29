--!nonstrict
-- The boss strip under the wave plate (UIMatt.md, In-Game HUD, Boss Container) and the boss's bar it grows into. With
-- no boss up it is his strip, a little bigger: NEXT BOSS, the name, and the way to that boss in four segments, which
-- the kills fill (the boss comes once the run's kills reach the bodies of every wave up to its own, RoundService). When
-- a boss comes on the same pieces grow into the boss's bar (one object, its states told apart by size, colour and
-- light): the panel and the portrait go, so the bar stands on the world with its letters inked (Boss); the tag reads
-- BOSS, the segments become the boss's health with its share inside the bar, and under it the two who have taken the
-- most off it unfold on the left and what it drops on the right. Every rect is in px at 1080.
--
-- The way rises on BarJuice's given-back chase, its head lit by the kills pressing in; each segment it completes is
-- struck with one ring and a light run, and the last one rings the whole strip, reads INCOMING and charges white until
-- the boss comes on (its intro is the release).
--
-- A boss in armor (the Crystal T-Rex, TEnemyBoss.Armor) breaks a piece at the end of each segment, so its segments are
-- named for what they are, the pieces plates of its crystal that crack and fly apart (BossArmor) and the last one its heart
-- in the boss's own pink; a name goes dark with its segment.
--
-- What it does is BarJuice's chase on the boss's health, plus its own moments, each with its cue: the bar fills on
-- arrival a segment at a time, a segment emptied bursts, and a fall punches the strip, rings the bar and stamps it
-- DEFEATED, rolls for its drops, and turns back into the way to the next one. Everything timed off the HUD's clock is derived, so a bar at
-- rest works nothing out while the clock runs for the rest of the HUD.
--
-- A treasure body (EventsController.Treasure.Bar, never with a boss: EventsService) grows the strip into the same bar
-- in its loot's colour: LOOT, the seconds before it digs, the damage share with each line's cut of the loot, and this
-- player's own cut on the right in the drops' place, counted up; its fall is JACKPOT! or GOT AWAY. It is silent: the
-- boss's cues are the boss's. Another event's body (the Cursed Totem, EventsController.Totem.Bar) grows it the same way
-- in its look's colour (Types.TEventLook: its tag, and its fall's words, ahead of a treasure's), with the damage share
-- and no drops, silent too; given a treasure's look as well, its prize is drawn as a treasure's loot (its seconds, the
-- cuts, YOUR LOOT).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local HudScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HudScreen)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local storyRun = require(script.Parent.Parent.Parent.Utils.storyRun)
local BarJuice = require(script.Parent.BarJuice)
local BossArmor = require(script.Parent.BossArmor)
local EventPanel = require(script.Parent.EventPanel)
local EventPanels = require(script.Parent.EventPanels)
local Types = require(script.Parent.Types)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local PIECES = DataCore.Equipment.ById

-- Each piece of the strip (his, a little bigger and with no brackets on the portrait), and what the boss's bar (Boss
-- below) draws the same way. Px at 1080, x from the strip's left.
local Layout = table.freeze({
	-- The wave plate's top and height (Wave.luau), which the strip hangs under and comes out from behind.
	PLATE_TOP = 16,
	PLATE_HEIGHT = 88,
	-- 20 px under the plate: 12 was too tight (the user, 2026-12-10).
	TOP = 124,
	STRIP = Vector2.new(500, 84),
	-- The portrait has no brackets of its own, so it fills the strip's height. The picture leaves room for its rise as
	-- a boss comes (up to 1.18x): at 60 it reached the portrait's edge.
	PORTRAIT = Vector2.new(8, 8),
	PORTRAIT_SIZE = 68,
	CROWN = 54,
	-- The row of the tag, sized to its word, and the name after it.
	TAG = Vector2.new(90, 13),
	TAG_HEIGHT = 26,
	TAG_TEXT = 20,
	TAG_PAD = 10,
	TAG_GAP = 7,
	NAME_SIZE = 28,
	-- The row ends this far in from the strip's right.
	ROW_RIGHT = 12,
	BAR = Vector2.new(90, 56),
	BAR_SIZE = Vector2.new(398, 12),
	SEGMENTS = 4,
	BAR_GAP = 7,
	-- The room the name leaves the boss's share, and how far in from the bar's end it stands inside the bar.
	PERCENT_ROOM = 104,
	PERCENT_IN_BAR = 10,
	-- The shield's marks, one a guard, in the share's place while it is up: this big, this far apart.
	GUARD_MARK = 16,
	GUARD_GAP = 6,
	-- The damage share: a line each for the two who have taken the most, one under the other, under the bar. Each is
	-- its rank, the name, a bar for the part, and the part as a number. Its corner and widths are the look's.
	SHARE_HEIGHT = 16,
	SHARE_STEP = 20,
	SHARE_TEXT = 20,
	SHARE_GAP = 10,
	SHARE_RANK = 12,
	SHARE_BAR = 8,
	SHARE_PERCENT = 64,
	-- A treasure's line also shows its cut: its loot's picture and the number.
	SHARE_CUT = 64,
	SHARE_CUT_ICON = 18,
	-- How far from the left a line slides in from as its player comes onto it.
	SHARE_ENTER = 14,
	-- The cut at the fill's end.
	CUT = 3,
	-- What the boss drops, under the bar: its caption (the die over DROPS) in a column this wide, then a card a piece,
	-- this far apart.
	DROPS_CAPTION = 20,
	DROPS_CAPTION_WIDTH = 52,
	DROPS_DIE = 22,
	DROP_CARD_GAP = 14,
	-- A card: an edge in the piece's rarity round its picture's face, and under the face, the card's own width, a band
	-- with its chance.
	DROP_CARD = Vector2.new(44, 60),
	DROP_CARD_EDGE = 2,
	DROP_BAND = 16,
	DROP_CHIP_TEXT = 20,
	-- An owned piece's check, in the band's place of its chance: OWNED at the chip's size is wider than the card.
	DROP_CHECK = 14,
	-- The share's caption over its lines, and the chance's.
	CAPTION_TEXT = 20,
})

-- The most pieces the drops show; a boss dropping more shows its rarest.
local MOST_DROPS = 4

-- The boss's bar the strip grows into, px at 1080 from the strip's left. It stands on the world with no panel and no
-- portrait, its letters inked: the tag and the name, the bar with the share inside its right end, and
-- under it DAMAGE SHARE on the left and DROPS on the right, a card a piece.
local Boss = table.freeze({
	SIZE = Vector2.new(760, 150),
	-- The strip's portrait shrinks to nothing here.
	PORTRAIT = Vector2.zero,
	PORTRAIT_SIZE = 0,
	CROWN = 0,
	TAG = Vector2.new(0, 0),
	TAG_HEIGHT = 28,
	TAG_TEXT = 20,
	NAME_SIZE = 30,
	ROW_RIGHT = 0,
	BAR = Vector2.new(0, 40),
	BAR_SIZE = Vector2.new(760, 28),
	PERCENT_TEXT = 22,
	-- DAMAGE SHARE: its caption's top, its first line's corner (8 px under the caption's 20), the column's width and the
	-- name's. At 98 the first line touched the caption (the user, 2026-12-10).
	CAPTION = 80,
	SHARES = Vector2.new(0, 108),
	SHARES_WIDTH = 360,
	SHARE_NAME = 160,
	-- DROPS: the row's right end (the bar's) and its top. The row stands against that end and reaches toward the middle
	-- as the boss drops more: the caption, then the cards.
	DROPS = Vector2.new(760, 82),
	-- A treasure's: the share's column, wider for each line's cut; the seconds before it digs at the name row's right
	-- end; and YOUR LOOT in the drops' place, its caption over its picture and number.
	TREASURE_SHARES_WIDTH = 470,
	CLOCK_ICON = 24,
	CLOCK_TEXT = 26,
	LOOT_WIDTH = 250,
	LOOT_ICON = 38,
	LOOT_TEXT = 44,
	-- Its number's ink is a 20 px letter's (2 px): a tenth of its own 44 choked it (the user, 2026-12-10).
	LOOT_INK = 2,
	LOOT_ROW = 50,
})

-- Under the top bar's icons, for the piece that makes way for them.
local ICONS_GAP = 4

-- The room round the strip's panel for its shade (about 34 px under it), inside the group it fades out as.
local SHADE_ROOM = 40

-- A boss in armor: a segment name's size and place in it.
local Armor = table.freeze({
	TEXT = 20,
	LEFT = 10,
})
local SEGMENT = Color3.fromRGB(49, 44, 66)
-- What was just taken, behind the fill, and what is being given back; on the way to a boss, the kills just made.
local GHOST = Palette.White
local GIVEN = Palette.Green:Lerp(Palette.White, 0.55)
local GAINED = Palette.Pink:Lerp(Palette.White, 0.5)
local DEFEATED_NAME = Color3.fromRGB(150, 140, 175)

-- Seconds, each gesture timed from the stamp that starts it.
local Timing = table.freeze({
	-- The strip under the plate: tucked up behind it as a wave is cleared, dropped back as one starts.
	OUT = 0.24,
	IN = 0.46,
	IN_DELAY = 0.22,
	-- The strip growing into the boss's bar, and back.
	GROW = 0.45,
	SHRINK = 0.4,
	-- The bar filling on arrival, once it has mostly grown, then the light run across it.
	FILL = 1.1,
	FILL_DELAY = 0.3,
	SHEEN = 0.7,
	-- A segment lit as the arrival's fill passes it, and one emptied.
	TICK = 0.3,
	BREAK = 0.5,
	PUNCH = 0.35,
	RING = 0.45,
	-- The fall: its flash, how long DEFEATED holds before the strip turns back, and how long after the fall a cleared
	-- wave may tuck it away.
	FLASH = 0.55,
	HOLD = 2,
	TUCK_AFTER = 1.5,
	-- A line coming in as its player comes onto it, and the two lines trading places.
	ENTER = 0.35,
	SWAP = 0.4,
	-- What the boss drops, dealt once the arrival's fill is most of the way (FILL_DELAY plus 0.7 of FILL), each after
	-- the one before it, its chance counting up as it lands.
	DEAL_FROM = 1.07,
	DEAL = 0.32,
	DEAL_STEP = 0.09,
	COUNT = 0.45,
	-- A segment emptied runs a light down the chances, each a step after the one above.
	GLINT_DELAY = 0.08,
	GLINT = 0.45,
	GLINT_STEP = 0.07,
	-- The fall's rolls: a light runs over the pieces still open, ROLL_PASSES times round them and slowing, until the
	-- rolls are settled (before the strip may be tucked away, TUCK_AFTER); a piece not won by then greys out.
	ROLL_DELAY = 0.15,
	SETTLE = 1.15,
	DIM = 0.3,
	-- A piece won: its strike and its punch.
	WON = 0.6,
	WON_PUNCH = 0.4,
	-- A treasure: its cut's punch as it rises (at most one a CUT_EVERY, so a stream of hits beats instead of shaking), the
	-- jackpot's, and each of the last seconds' tick, from LAST_SECONDS.
	CUT_PUNCH = 0.25,
	CUT_EVERY = 0.22,
	JACKPOT_PUNCH = 0.6,
	SECOND_PUNCH = 0.3,
	LAST_SECONDS = 5,
	-- How fast the digging tag blinks, a second.
	DIG_BLINK = 4,
	-- An event's bar (a treasure, the totem) and its banner are one thing (Announce): the banner flies into the bar as
	-- the bar comes on, landing as the strip has grown, and the bar fills from that landing; at its fall the bar holds its
	-- word this long, then flies back down into the banner as the strip shrinks.
	EVENT_FLIGHT_IN = 0.42,
	EVENT_LIFT = 0.75,
	EVENT_FLIGHT_OUT = 0.4,
	-- Its tag and the strip punched by the landing.
	EVENT_LAND_PUNCH = 0.4,
})

local ROLL_PASSES = 2

-- How far a ring grows past what throws it, in px.
local BREAK_REACH = 14
local FALL_REACH = 24
local WON_REACH = 12

-- The kills coming in on the way: each batch the server sends adds to a pressure that drains, eased onto what is shown,
-- so a crowd going down is a surge and not a shiver (UI.md 5j, "A reaction that fires per piece must survive the
-- rate"). A batch counts at most MOST_PER_BATCH kills: a nuke is a surge, not a white-out.
local Surge = table.freeze({
	PER_KILL = 0.18,
	MOST_PER_BATCH = 4,
	DRAIN = 0.35,
	EASE = 0.08,
	-- Shown at this resolution, so a settling surge stops writing.
	STEPS = 50,
})

-- A line's part. Its fill springs onto what the server last said, slow enough to carry through the tenth of a second
-- between two sends (EnemiesService's BOSS_BAR_SECONDS) instead of stepping on each, and the lead ahead of it, quicker,
-- shows at once how far a big blow is taking it. Periods in seconds, both critically damped.
local ShareRoll = table.freeze({
	FILL_PERIOD = 0.6,
	LEAD_PERIOD = 0.15,
	-- Each send that grows a line adds to its pressure, more for a bigger part, which drains and is eased onto its
	-- light: a stream of hits holds it lit near half, a big blow lights it whole, a lull lets it go out (UI.md 5j, "A
	-- reaction that fires per piece must survive the rate").
	PER_SEND = 0.15,
	PER_SHARE = 8,
	DRAIN = 0.35,
	EASE = 0.08,
	-- The light and the part are written at these resolutions (the part's is its number's tenth of a percent, under a
	-- pixel of its bar), so a line between two visible steps writes nothing; closer than SETTLE a spring is home.
	GLOW_STEPS = 50,
	PART_STEPS = 1000,
	SETTLE = 1e-4,
	-- A treasure's YOUR LOOT counts up onto its cut this fast.
	CUT_PERIOD = 0.35,
})
-- How long a blow, a segment emptied or a line moving keeps the HUD's clock running: its longest gesture is the shards
-- a segment throws.
local GESTURE_SECONDS = 0.8
-- Where the cues are, under ReplicatedStorage.Sounds (Sounds.md, section 8).
local SOUNDS = "UI.BossBar"
-- The local player's line wears green; another player's, steel.
local SELF_INK = Palette.Green
local OTHER_INK = Palette.Steel

local BossBar = {}

-- The drops' cards as built, in the drops' order (CardAt).
local cardFrames: { Frame } = table.create(MOST_DROPS)

BossBar.MOST_DROPS = MOST_DROPS
BossBar.EVENT_FLIGHT_IN = Timing.EVENT_FLIGHT_IN
BossBar.EVENT_LIFT = Timing.EVENT_LIFT
BossBar.EVENT_FLIGHT_OUT = Timing.EVENT_FLIGHT_OUT
-- The grown bar's place, px at 1080: its top from the screen's (the strip's, under the wave plate), its fill bar's
-- corner from the bar's top and its middle (x from the screen's centre), its size, and the tag's middle the same way.
BossBar.TOP = Layout.TOP
-- How long a banner is up, start to gone (Announce's): an event panel's closing banner keeps the strip's place that long.
BossBar.BANNER_SECONDS = 3.6
-- The most an event's bar is lowered under the countdown's square (Wave), for the window it is drawn in.
BossBar.MOST_DROP = 120
BossBar.FILL_CORNER = Vector2.new(Boss.BAR.X - Boss.SIZE.X / 2, Boss.BAR.Y)
BossBar.FILL_SIZE = Boss.BAR_SIZE
-- The tag is sized to its word: CURSE or LOOT at 20 px with its padding is about 76 wide.
BossBar.TAG_MIDDLE = Vector2.new(Boss.TAG.X - Boss.SIZE.X / 2 + 38, Boss.TAG.Y + Boss.TAG_HEIGHT / 2)
-- The boss's bar, the widest piece at the top of the screen's middle, in px at 1080.
BossBar.WIDTH = Boss.SIZE.X

-- One of the two who have taken the most off the boss: their UserId (0 for nobody), name, and the health they took
-- as a share of its max.
export type TShareSeen = {
	UserId: number,
	Name: string,
	Share: number,
	-- A treasure's line: the loot they have of it so far.
	Cut: number?,
}

-- What the HUD sees of the boss each frame: the boss up (0 and "" for none), its health as a share of its max, the two
-- biggest parts in it (first, second), the local player's UserId, and whether the run is still on (a boss gone at its
-- end did not fall).
export type TBossSeen = {
	DataId: number,
	Name: string,
	Share: number,
	Top: { TShareSeen },
	SelfId: number,
	IsRunning: boolean,
	-- The way to the next boss: bodies killed on it, and how many it takes.
	WayKills: number,
	WayNeeded: number,
	-- What the boss up drops, read as it comes on; and the os.clock() each piece was last won by the local player, by
	-- equipment Id.
	Drops: { Types.TDropRow },
	WonAt: { [number]: number },
	-- A treasure body in the boss's place (nil for a boss): its look; once it is over, whether it got away; the whole
	-- seconds before it digs (-1 while it digs) and whether it is digging; this player's cut of it (on its fall, the
	-- whole of what they were paid).
	Treasure: Types.TTreasureLook?,
	-- Another event's body in the boss's place (nil for a boss and a treasure): its look, its tag and colour ahead of
	-- Treasure's (which it sets too for its prize: the Cursed Totem's seconds before it sinks and its loot).
	Event: Types.TEventLook?,
	IsEscaped: boolean?,
	Seconds: number?,
	IsDigging: boolean?,
	Cut: number?,
	-- A boss in armor: how many pieces it came with cracked (nil: no armor).
	Cracked: number?,
}

-- A damage share line between frames: whose it is, its part as last sent, its fill's and lead's springs, and the
-- pressure of the hits coming in and how much of it is shown.
type TShareMemory = {
	UserId: number,
	Sent: number,
	Shown: number,
	Velocity: number,
	Lead: number,
	LeadVelocity: number,
	Pressure: number,
	Glow: number,
}

-- What the bar remembers between frames: the boss it is about, its chase, the segments still holding health, the two
-- lines, and when a fallen boss's bar is done with it.
export type TBossMemory = {
	DataId: number,
	Chase: BarJuice.TChase,
	Segments: number,
	Rows: { TShareMemory },
	FallEndsAt: number,
	-- The way: its chase, the kills and the size last seen, the segments it has completed, and the kills' pressure and
	-- how much of it is shown.
	Way: BarJuice.TChase,
	WayKills: number,
	WayNeeded: number,
	WaySegments: number,
	Pressure: number,
	Surge: number,
	-- A treasure's YOUR LOOT: its spring, and the cut last said.
	Cut: number,
	CutVelocity: number,
	CutTarget: number,
	-- A treasure digging this frame: its tag blinks on the HUD's breath, so the HUD breathes while it is true.
	IsDigging: boolean,
}

local function newShareMemory(userId: number): TShareMemory
	return { UserId = userId, Sent = 0, Shown = 0, Velocity = 0, Lead = 0, LeadVelocity = 0, Pressure = 0, Glow = 0 }
end

function BossBar.NewMemory(): TBossMemory
	return {
		DataId = 0,
		Chase = BarJuice.NewChase(0),
		Segments = 0,
		Rows = { newShareMemory(0), newShareMemory(0) },
		FallEndsAt = -math.huge,
		Way = BarJuice.NewChase(0),
		WayKills = 0,
		WayNeeded = 0,
		WaySegments = 0,
		Pressure = 0,
		Surge = 0,
		Cut = 0,
		CutVelocity = 0,
		CutTarget = 0,
		IsDigging = false,
	}
end

-- One of a line's springs, one frame: put home once it is there, and left alone at rest.
local function roll(x: number, v: number, goal: number, period: number, dt: number): (number, number)
	if x == goal and v == 0 then return x, v end
	x, v = BarJuice.Spring(x, v, goal, period, 1, dt)
	if math.abs(goal - x) < ShareRoll.SETTLE and math.abs(v) < ShareRoll.SETTLE then return goal, 0 end
	return x, v
end

-- The two lines from what the server last said. Two who trade places keep what their lines show, and slide past each
-- other; someone new on a line comes in and counts up from nothing. Returns whether anything moved that the HUD's
-- clock must run for.
local function updateShares(bar: Types.TBossBar, memory: TBossMemory, seen: TBossSeen, now: number, dt: number): boolean
	local rows, top = memory.Rows, seen.Top
	local isMoving = false
	if top[1].UserId ~= 0 and top[1].UserId == rows[2].UserId and top[2].UserId == rows[1].UserId then
		rows[1], rows[2] = rows[2], rows[1]
		bar.SwappedAt(now)
		isMoving = true
	end

	for rank, line in bar.Shares do
		local said, row = top[rank], rows[rank]
		local target = said.Share
		if said.UserId ~= row.UserId then
			row = newShareMemory(said.UserId)
			rows[rank] = row
			if said.UserId ~= 0 then line.EnteredAt(now) end
		end
		if target > row.Sent then
			row.Pressure = math.min(row.Pressure + ShareRoll.PER_SEND + (target - row.Sent) * ShareRoll.PER_SHARE, 1)
		end
		row.Sent = target

		row.Shown, row.Velocity = roll(row.Shown, row.Velocity, target, ShareRoll.FILL_PERIOD, dt)
		row.Lead, row.LeadVelocity = roll(row.Lead, row.LeadVelocity, target, ShareRoll.LEAD_PERIOD, dt)
		if row.Pressure > 0 then
			row.Pressure *= math.exp(-dt / ShareRoll.DRAIN)
			row.Glow += (row.Pressure - row.Glow) * (1 - math.exp(-dt / ShareRoll.EASE))
			if row.Pressure < 1e-3 and row.Glow < 1e-3 then
				row.Pressure, row.Glow = 0, 0
			end
		end

		line.Name(said.Name)
		line.IsSelf(said.UserId ~= 0 and said.UserId == seen.SelfId)
		line.Cut(said.Cut or 0)
		line.Share(math.round(row.Shown * ShareRoll.PART_STEPS) / ShareRoll.PART_STEPS)
		line.Lead(math.round(math.max(row.Lead, row.Shown) * ShareRoll.PART_STEPS) / ShareRoll.PART_STEPS)
		line.Glow(math.round(row.Glow * ShareRoll.GLOW_STEPS) / ShareRoll.GLOW_STEPS)
		if row.Shown ~= target or row.Lead ~= target or row.Pressure > 0 then isMoving = true end
	end

	return isMoving
end

-- The way to the next boss, one frame: its chase, what its kills complete, and their pressure. Returns the UiClock time
-- the HUD's clock must run until (-math.huge for nothing).
local function updateWay(bar: Types.TBossBar, memory: TBossMemory, seen: TBossSeen, now: number, dt: number): number
	local kills, needed = seen.WayKills, seen.WayNeeded
	local share = if needed > 0 then math.clamp(kills / needed, 0, 1) else 0
	local segments = math.floor(share * Layout.SEGMENTS + 1e-6)
	local isSnap = needed ~= memory.WayNeeded or kills < memory.WayKills
	if isSnap then
		-- A new way (a boss fell, a run began, a late join) or the party's size changed what it takes: put there, with
		-- nothing to celebrate.
		memory.WaySegments = segments
		if share < 1 then
			bar.FullAt(-math.huge)
		elseif bar.FullAt() == -math.huge then
			bar.FullAt(now)
		end
	elseif kills > memory.WayKills then
		local batch = math.min(kills - memory.WayKills, Surge.MOST_PER_BATCH)
		memory.Pressure = math.min(memory.Pressure + Surge.PER_KILL * batch, 1)
		-- The last segment is the whole strip's moment, with its own ring: one ring a moment.
		if segments >= Layout.SEGMENTS and memory.WaySegments < Layout.SEGMENTS then
			bar.FullAt(now)
		elseif segments > memory.WaySegments then
			bar.Filled(segments)
			bar.FilledAt(now)
		end
		memory.WaySegments = segments
	end
	memory.WayKills, memory.WayNeeded = kills, needed

	BarJuice.Step(memory.Way, share, 1, dt, now, isSnap)
	BarJuice.Write(bar.Way, memory.Way, 0, share, now)
	if memory.Pressure > 0 then
		memory.Pressure *= math.exp(-dt / Surge.DRAIN)
		memory.Surge += (memory.Pressure - memory.Surge) * (1 - math.exp(-dt / Surge.EASE))
		if memory.Pressure < 1e-3 and memory.Surge < 1e-3 then
			memory.Pressure, memory.Surge = 0, 0
		end
		bar.Surge(math.round(memory.Surge * Surge.STEPS) / Surge.STEPS)
	end

	-- The HUD's clock runs for what is timed on it alone: a segment struck, and the charge for a boss on its way. The fill
	-- and the surge are written from here, so the way creeping up with time (RoundCore.GetWayShare) wakes nothing else:
	-- the clock kept running for it cost a phone over 1 ms a frame (2026-12-25).
	local isLit = now < bar.FilledAt() + GESTURE_SECONDS or now < bar.FullAt() + RoundCore.BOSS_ARRIVE_SECONDS
	if seen.DataId == 0 and isLit then return now + GESTURE_SECONDS end
	return -math.huge
end

-- Stamps each piece on the bar the local player has won since the boss came on. Returns whether one was.
local function updateDrops(bar: Types.TBossBar, seen: TBossSeen, now: number): boolean
	local isWon = false
	for index, row in bar.Drops() do
		local wonAt = bar.DropWonAt[index]
		if not wonAt or row.IsOwned or wonAt() ~= -math.huge then continue end
		local at = seen.WonAt[row.Id]
		if not at or UiClock.FromOs(at) < bar.AppearedAt() then continue end
		wonAt(now)
		isWon = true
	end

	return isWon
end

-- A treasure's own pieces, one frame: its seconds and dig, and YOUR LOOT counting onto the cut last said, punched as it
-- rises. Returns whether anything moved that the HUD's clock must run for.
local function updateTreasure(
	bar: Types.TBossBar,
	memory: TBossMemory,
	seen: TBossSeen,
	now: number,
	dt: number
): boolean
	local seconds = seen.Seconds or -1
	if bar.Seconds() ~= seconds then
		bar.Seconds(seconds)
		bar.SecondAt(now)
	end
	local isDigging = seen.IsDigging == true
	bar.IsDigging(isDigging)
	memory.IsDigging = isDigging

	local target = seen.Cut or 0
	if target > memory.CutTarget and now - bar.CutAt() >= Timing.CUT_EVERY then bar.CutAt(now) end
	memory.CutTarget = target
	memory.Cut, memory.CutVelocity = roll(memory.Cut, memory.CutVelocity, target, ShareRoll.CUT_PERIOD, dt)
	bar.Cut(math.floor(memory.Cut + 0.5))
	return memory.Cut ~= target or (seconds >= 0 and seconds <= Timing.LAST_SECONDS)
end

-- Where the card of the boss's drop `itemId` stands (its middle, an AbsolutePosition), nil with none up: what a won
-- piece bursts out of (EquipmentDropController).
function BossBar.CardAt(bar: Types.TBossBar, itemId: number): Vector2?
	for index, row in bar.Drops() do
		local frame = cardFrames[index]
		if row.Id ~= itemId or not frame then continue end
		return if frame.Visible then frame.AbsolutePosition + frame.AbsoluteSize / 2 else nil
	end

	return nil
end

-- How long into the arrival's fill it passes the end of segment `index`: its curve run backwards.
local function filledBy(index: number): number
	return Timing.FILL * (1 - (1 - index / Layout.SEGMENTS) ^ (1 / 3))
end

-- One frame of the bar: writes `bar` from `seen`. Returns the UiClock time the HUD's clock must run until for what this
-- frame started (-math.huge for nothing).
function BossBar.Update(bar: Types.TBossBar, memory: TBossMemory, seen: TBossSeen, now: number, dt: number): number
	memory.IsDigging = false
	-- A story run (the tutorial) has no boss bar, so none of its cues either: its arrival was heard after the T-Rex's
	-- intro as if it were his title's (the user's, 2026-12-21).
	if storyRun.IsOn() then seen.DataId = 0 end
	local runUntil = updateWay(bar, memory, seen, now, dt)
	local share = seen.Share
	if seen.DataId ~= 0 and seen.DataId ~= memory.DataId then
		memory.DataId = seen.DataId
		memory.Chase = BarJuice.NewChase(share)
		memory.Segments = math.ceil(share * Layout.SEGMENTS - 1e-6)
		memory.Rows = { newShareMemory(0), newShareMemory(0) }
		memory.Cut, memory.CutVelocity, memory.CutTarget = 0, 0, 0
		bar.Name(seen.Name)
		bar.Treasure(seen.Treasure)
		bar.Event(seen.Event)
		bar.Escaped(false)
		bar.Cut(0)
		-- A treasure drops nothing: YOUR LOOT stands in the drops' place.
		bar.Drops(if seen.Treasure or seen.Event then {} else seen.Drops)
		for _, wonAt in bar.DropWonAt do
			wonAt(-math.huge)
		end
		bar.DefeatedAt(-math.huge)
		bar.AppearedAt(now)
		BossArmor.Arrive(bar, seen.Cracked, share, function(index: number): number
			return now + Timing.FILL_DELAY + filledBy(index)
		end)
		if not seen.Treasure and not seen.Event then SoundsCore.PlayUINamed(SOUNDS, "Arrive") end
		runUntil = now + Timing.FILL_DELAY + Timing.FILL + Timing.SHEEN
	elseif seen.DataId == 0 and memory.DataId ~= 0 then
		memory.DataId = 0
		if seen.IsRunning then
			bar.DefeatedAt(now)
			bar.Escaped(seen.IsEscaped == true)
			if not bar.Treasure() and not bar.Event() then SoundsCore.PlayUINamed(SOUNDS, "Defeated") end
			local hold = if bar.Treasure() or bar.Event() then Timing.EVENT_LIFT else Timing.HOLD
			memory.FallEndsAt = now + hold + Timing.SHRINK
			runUntil = memory.FallEndsAt
		else
			memory.FallEndsAt = now
		end
	end

	if memory.DataId == 0 and now >= memory.FallEndsAt then bar.Name("") end
	if bar.Name() == "" then return runUntil end
	if updateDrops(bar, seen, now) then runUntil = math.max(runUntil, now + Timing.WON) end
	if bar.Treasure() and updateTreasure(bar, memory, seen, now, dt) then
		runUntil = math.max(runUntil, now + GESTURE_SECONDS)
	end

	local bite = BarJuice.Step(memory.Chase, share, 1, dt, now, false)
	if bite > 0 then runUntil = math.max(runUntil, now + GESTURE_SECONDS) end
	BarJuice.Write(bar.Bar, memory.Chase, bite, share, now)

	-- Each segment emptied throws itself; the flash and the ring go to the last one.
	local segments = math.ceil(share * Layout.SEGMENTS - 1e-6)
	if segments < memory.Segments then
		for index = segments + 1, memory.Segments do
			BarJuice.Throw(bar.Breaks, (index - 0.5) / Layout.SEGMENTS, 1, now)
		end
		bar.Broken(segments + 1)
		bar.BrokeAt(now)
		-- The last one goes with the fall, which has its own cue.
		if segments > 0 and not bar.Treasure() and not bar.Event() then SoundsCore.PlayUINamed(SOUNDS, "Break") end
		local isArmor = BossArmor.Break(bar, segments + 1, segments, now)
		runUntil = math.max(runUntil, now + (if isArmor then BossArmor.BREAK_SECONDS else GESTURE_SECONDS))
	end
	memory.Segments = segments
	if BossArmor.Step(bar, share, now) then runUntil = math.max(runUntil, now + BossArmor.CRACK_SECONDS) end

	-- A fallen boss's feed is emptied with it, so its lines hold; a treasure's last split comes with its fall.
	if memory.DataId == 0 and not bar.Treasure() then return runUntil end
	if updateShares(bar, memory, seen, now, dt) then runUntil = math.max(runUntil, now + GESTURE_SECONDS) end
	return runUntil
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		props,
	})
end

-- Ink round letters of `size`, which stand on the world once the panel has gone: it comes in as `mix` (the strip grown
-- into the boss's bar) runs 0 to 1. A tenth of the letter, so a caption is not choked and a name holds on sand.
-- `shown` is the letters' own fade, which the ink follows.
local function inked(mix: () -> number, size: number, shown: (() -> number)?): UIStroke
	return create("UIStroke")({
		Color = Palette.Ink,
		Thickness = math.max(1, size * 0.1),
		LineJoinMode = Enum.LineJoinMode.Round,
		Transparency = function()
			return 1 - mix() * (if shown then shown() else 1)
		end,
	})
end

-- A rect's corner or size in design px, rounded to whole ones.
local function offset(px: Vector2): UDim2
	return UDim2.fromOffset(math.round(px.X), math.round(px.Y))
end

-- One outline leaving `parent`'s rect as `lifeOf` runs 0 to 1, grown by `reach` px at one weight. It stays Visible and
-- is faded: an element turned Visible is drawn at its last layout for a frame, which was the ring at full reach.
local function ring(lifeOf: () -> number, reach: number, color: any, zIndex: number): Frame
	local life = derive(lifeOf)
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(reach * Motion.Out(life()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		ZIndex = zIndex,
		create("UIStroke")({
			Color = color,
			Thickness = 3,
			LineJoinMode = Enum.LineJoinMode.Miter,
			Transparency = function()
				local t = life()
				return if t <= 0 or t >= 1 then 1 else Lerp(0.15, 1, t)
			end,
		}),
	})
end

-- ============================== The bar ==============================

type TBarLook = {
	-- 0 his strip, 1 the boss's bar.
	Mix: () -> number,
	-- What the segments show, as shares of the bar: the fill and the ghost behind it.
	Fill: () -> number,
	Ghost: () -> number,
	GhostColor: () -> Color3,
	-- 0 to 1 per segment: the white it is struck, lit as the arrival's fill passes it or emptied.
	Strike: (index: number) -> number,
	-- The newest blow's wash over the fill, and its light on the cut.
	Flash: () -> number,
	Flare: () -> number,
	-- The light run across the bar once it has filled.
	Sheen: () -> number,
	-- The fill's colour: the boss's pink, a treasure's loot; and a segment's own (a piece of armor's).
	Accent: () -> Color3,
	SegmentAccent: (index: number) -> Color3,
}

-- How much of a boss in armor's own parts show: in as the strip has mostly grown.
local function armorShown(state: Types.THudState, look: TBarLook): () -> number
	return derive(function(): number
		return if state.Boss.Armor() then math.clamp((look.Mix() - 0.6) / 0.4, 0, 1) else 0
	end)
end

-- The name of what segment `index` is to a boss in armor.
local function armorName(look: TBarLook, index: number, shown: () -> number, part: () -> number): TextLabel
	return label({
		Name = "Piece",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.new(0, Armor.LEFT, 0.5, 0),
		Size = UDim2.new(1, -Armor.LEFT, 0, Armor.TEXT),
		FontFace = Font.DisplayBold,
		TextSize = Armor.TEXT,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
		Text = BossArmor.NAMES[index],
		-- Dark once it is off him.
		TextColor3 = function()
			return if part() > 0 then Palette.White else DEFEATED_NAME
		end,
		TextTransparency = function()
			return 1 - shown() * (if part() > 0 then 1 else 0.6)
		end,
		inked(look.Mix, Armor.TEXT, shown),
	})
end

-- `extras` are drawn on the bar too: what the boss's bar hangs on it in its panel's place.
local function bar(state: Types.THudState, look: TBarLook, extras: { Instance }?): Frame
	local boss = state.Boss
	local count = Layout.SEGMENTS
	local segments = table.create(count)
	local armored = armorShown(state, look)
	for index = 1, count do
		-- How much of this segment the fill and the ghost cover, 0 to 1: read by several pieces each, worked out once.
		local fillPart = derive(function(): number
			return math.clamp(look.Fill() * count - (index - 1), 0, 1)
		end)
		local ghostPart = derive(function(): number
			return math.clamp(look.Ghost() * count - (index - 1), 0, 1)
		end)
		local strike = derive(function(): number
			return look.Strike(index)
		end)
		local armorOnSegment, armorOnFill =
			BossArmor.Segment(state, { Shown = armored, Part = fillPart, Flare = look.Flare }, index)

		segments[index] = create("Frame")({
			Name = "Segment",
			LayoutOrder = index,
			Size = UDim2.new(1 / count, -math.round(Layout.BAR_GAP * (count - 1) / count), 1, 0),
			BackgroundColor3 = SEGMENT,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			armorOnSegment,
			create("Frame")({
				Name = "Ghost",
				Size = function()
					return UDim2.fromScale(ghostPart(), 1)
				end,
				BackgroundColor3 = look.GhostColor,
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return if ghostPart() > 0 then 0 else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			create("Frame")({
				Name = "Fill",
				Size = function()
					return UDim2.fromScale(fillPart(), 1)
				end,
				BackgroundColor3 = function()
					return look.SegmentAccent(index)
				end,
				BorderSizePixel = 0,
				ZIndex = 2,
				BackgroundTransparency = function()
					return if fillPart() > 0 then 0 else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				-- The boss's bar is lit along its top, as his slabs are; his strip's thin bar is flat.
				create("Frame")({
					Name = "Gloss",
					Size = UDim2.fromScale(1, 0.38),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					BackgroundTransparency = function()
						return 1 - 0.22 * look.Mix()
					end,
				}),
				armorOnFill,
				-- The blow's white over what is left.
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 3,
					BackgroundTransparency = function()
						return 1 - 0.85 * look.Flash()
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				}),
			}),
			-- The cut: a lit edge where the fill ends, flaring on a blow.
			create("Frame")({
				Name = "Cut",
				AnchorPoint = Vector2.new(1, 0),
				Position = function()
					return UDim2.fromScale(fillPart(), 0)
				end,
				Size = UDim2.new(0, Layout.CUT, 1, 0),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 3,
				BackgroundTransparency = function()
					local share = fillPart()
					if share <= 0 or share >= 1 then return 1 end
					return 1 - math.min(0.45 * look.Mix() + look.Flare(), 1)
				end,
			}),
			-- Struck white as it lights on arrival or is emptied.
			create("Frame")({
				Name = "Strike",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 4,
				BackgroundTransparency = function()
					return 1 - strike()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			-- Off a segment emptied, or one the way completed.
			ring(
				function()
					local now = state.Now()
					local life = if boss.Broken() == index then Progress(now, boss.BrokeAt(), Timing.RING) else 1
					if boss.Filled() == index then
						life = math.min(life, Progress(now, boss.FilledAt(), Timing.RING))
					end
					return life
				end,
				BREAK_REACH,
				function()
					return look.SegmentAccent(index)
				end,
				0
			),
			armorName(look, index, armored, fillPart),
		})
	end

	-- A blow's chips are the colour of what it lands on, a segment's of what went.
	local function chipColor(): Color3
		return look.SegmentAccent(math.clamp(math.ceil(look.Fill() * count - 1e-6), 1, count))
	end
	local function breakColor(): Color3
		return look.SegmentAccent(math.clamp(boss.Broken(), 1, count))
	end

	-- What a blow throws off the cut, and a segment emptied off its whole width.
	local function chips(pictures: any?): { Instance }
		return {
			BarJuice.Chips(state, boss.Bar, {
				PerBlow = 5,
				SharePerChip = 0.004,
				Size = if pictures then 9 else 6,
				SpeedMin = 140,
				SpeedMax = 260,
				Gravity = 260,
				Life = 0.55,
				Color = chipColor,
				Pictures = pictures,
			}),
			BarJuice.Chips(state, boss.Breaks, {
				PerBlow = 12,
				SharePerChip = 0.001,
				Size = if pictures then 11 else 8,
				SpeedMin = 150,
				SpeedMax = 240,
				Gravity = 260,
				Life = 0.7,
				Spread = 1 / Layout.SEGMENTS,
				Color = breakColor,
				Pictures = pictures,
			}),
		}
	end

	return create("Frame")({
		Name = "Bar",
		Position = function()
			return offset(Layout.BAR:Lerp(Boss.BAR, look.Mix()))
		end,
		Size = function()
			return offset(Layout.BAR_SIZE:Lerp(Boss.BAR_SIZE, look.Mix()))
		end,
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("Frame")({
			Name = "Segments",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				Padding = UDim.new(0, Layout.BAR_GAP),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			segments,
		}),
		Components.Sheen(look.Sheen, 6),
		-- Squares of the bar, or bits of a boss in armor's crystal.
		BossArmor.While(boss, function()
			return chips(BossArmor.CHIPS)
		end, function()
			return chips()
		end),
		BossArmor.Pieces(state, math.round((Boss.BAR_SIZE.X + Layout.BAR_GAP) / count)),
		extras,
	})
end

-- ============================== The damage share ==============================

-- The line for `rank` (1 the most damage) and its rank's number: the name ("YOU" for the local player, in green), a
-- bar for the part and the part as a number. A player coming onto it slides in from the left, number and all, as their
-- part counts up from nothing. Hits coming in light it and its fill's head, and a big one runs a pale lead ahead of the
-- fill. Two who trade places slide past each other while the numbers stay: the one going up is lit, the one going down
-- fades through the crossing so the two never print over each other. A treasure's line ends in its cut of the loot.
local function shareLine(
	state: Types.THudState,
	rank: number,
	shown: () -> number,
	swapping: () -> number,
	mix: () -> number,
	treasure: () -> Types.TTreasureLook?
): (Frame, TextLabel)
	local line = state.Boss.Shares[rank]
	-- 0 as its player comes onto it, 1 once they are in.
	local entered = derive(function(): number
		return Motion.Out(Progress(state.Now(), line.EnteredAt(), Timing.ENTER))
	end)

	-- How much of the line shows: none for nobody, and the one going down fades through the crossing.
	local arrived = derive(function(): number
		return if line.Name() == "" then 0 else shown() * entered()
	end)
	local seen = derive(function(): number
		return if rank == 2 then arrived() * (1 - Motion.Bump(1 - swapping())) else arrived()
	end)

	-- Its colour, lit by the hits coming in and, going up, as it passes the other.
	local ink = derive(function(): Color3
		return if line.IsSelf() then SELF_INK else OTHER_INK
	end)
	local lit = derive(function(): Color3
		return ink():Lerp(Palette.White, math.max(0.7 * line.Glow(), if rank == 1 then swapping() else 0))
	end)

	-- A treasure's cut and its coin: the loot's colour, lit by the hits as the line is.
	local cutColor = function(): Color3
		local look = treasure()
		return (if look then look.Accent else Palette.Gold):Lerp(Palette.White, 0.7 * line.Glow())
	end

	local text = function(props: { [any]: any }): TextLabel
		return label({
			Size = UDim2.fromScale(0, 1),
			TextSize = Layout.SHARE_TEXT,
			TextTransparency = function()
				return 1 - seen()
			end,
			inked(mix, Layout.SHARE_TEXT, seen),
			props,
		})
	end

	local top = Boss.SHARES.Y + (rank - 1) * Layout.SHARE_STEP
	-- Where it came from: the other line's place.
	local from = Boss.SHARES.Y + (2 - rank) * Layout.SHARE_STEP
	local left = Boss.SHARES.X + Layout.SHARE_RANK + Layout.SHARE_GAP
	local number = label({
		Name = "Rank",
		Position = function()
			return UDim2.fromOffset(math.round(Boss.SHARES.X - Layout.SHARE_ENTER * (1 - entered())), top)
		end,
		Size = UDim2.fromOffset(Layout.SHARE_RANK, Layout.SHARE_HEIGHT),
		FontFace = Font.DisplayBold,
		TextSize = Layout.SHARE_TEXT,
		TextColor3 = Palette.Lavender,
		ZIndex = 3,
		AutoLocalize = false,
		Text = tostring(rank),
		TextTransparency = function()
			return 1 - arrived()
		end,
		inked(mix, Layout.SHARE_TEXT, arrived),
	})

	return create("Frame")({
		Name = "Share",
		Position = function()
			local x = left - Layout.SHARE_ENTER * (1 - entered())
			return UDim2.fromOffset(math.round(x), math.round(Lerp(top, from, swapping())))
		end,
		Size = function()
			local width = if treasure() then Boss.TREASURE_SHARES_WIDTH else Boss.SHARES_WIDTH
			return UDim2.fromOffset(Boss.SHARES.X + width - left, Layout.SHARE_HEIGHT)
		end,
		BackgroundTransparency = 1,
		ZIndex = if rank == 1 then 4 else 3,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Layout.SHARE_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		text({
			Name = "Who",
			LayoutOrder = 2,
			Size = UDim2.new(0, Boss.SHARE_NAME, 1, 0),
			TextXAlignment = Enum.TextXAlignment.Left,
			TextTruncate = Enum.TextTruncate.AtEnd,
			TextColor3 = function()
				return if line.IsSelf() then SELF_INK else Palette.White
			end,
			-- A player's name is never translated.
			AutoLocalize = false,
			Text = function()
				return if line.IsSelf() then Translate.T("YOU") else string.upper(line.Name())
			end,
		}),
		create("Frame")({
			Name = "Track",
			LayoutOrder = 3,
			Size = UDim2.fromOffset(0, Layout.SHARE_BAR),
			BackgroundColor3 = SEGMENT,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - seen()
			end,
			create("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			-- Where the fill is going, ahead of it while it climbs.
			create("Frame")({
				Name = "Lead",
				ZIndex = 1,
				Size = function()
					return UDim2.fromScale(math.clamp(line.Lead(), 0, 1), 1)
				end,
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return ink():Lerp(Palette.White, 0.55)
				end,
				BackgroundTransparency = function()
					return if line.Lead() > line.Share() then 1 - 0.8 * seen() else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			}),
			create("Frame")({
				Name = "Fill",
				ZIndex = 2,
				Size = function()
					return UDim2.fromScale(math.clamp(line.Share(), 0, 1), 1)
				end,
				BorderSizePixel = 0,
				BackgroundColor3 = lit,
				BackgroundTransparency = function()
					return if line.Share() > 0 then 1 - seen() else 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				-- Its head, white while the hits come in.
				create("Frame")({
					Name = "Head",
					AnchorPoint = Vector2.new(1, 0),
					Position = UDim2.fromScale(1, 0),
					Size = UDim2.new(0, Layout.CUT, 1, 0),
					BorderSizePixel = 0,
					BackgroundColor3 = Palette.White,
					BackgroundTransparency = function()
						return if line.Share() > 0 then 1 - line.Glow() * seen() else 1
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				}),
			}),
		}),
		-- Lettered in its line's colour, right in a room of its own width so the row holds.
		create("Frame")({
			Name = "Part",
			LayoutOrder = 4,
			Size = UDim2.new(0, Layout.SHARE_PERCENT, 1, 0),
			BackgroundTransparency = 1,
			Lettered.Words({
				Text = function()
					return string.format("%.1f%%", 100 * line.Share())
				end,
				Size = Layout.SHARE_TEXT,
				Color = lit,
				TextTransparency = function()
					return 1 - seen()
				end,
				TextXAlignment = Enum.TextXAlignment.Right,
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
			}),
		}),
		Lettered.Picture({
			Name = "CutIcon",
			LayoutOrder = 5,
			Picture = function()
				local look = treasure()
				return if look then look.Icon else EIcons.GoldCoin
			end,
			Longest = Layout.SHARE_CUT_ICON,
			LetterSize = Layout.SHARE_TEXT,
			Color = cutColor,
			IsLeaning = true,
			Visible = function()
				return treasure() ~= nil
			end,
			ImageTransparency = function()
				return 1 - seen()
			end,
		}),
		-- In a room of its own width so the row holds.
		create("Frame")({
			Name = "Cut",
			LayoutOrder = 6,
			Size = UDim2.new(0, Layout.SHARE_CUT, 1, 0),
			BackgroundTransparency = 1,
			Visible = function()
				return treasure() ~= nil
			end,
			Lettered.Words({
				Text = function()
					return `+{line.Cut()}`
				end,
				Size = Layout.SHARE_TEXT,
				Color = cutColor,
				IsLeaning = true,
				TextTransparency = function()
					return 1 - seen()
				end,
				TextXAlignment = Enum.TextXAlignment.Left,
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
			}),
		}),
	}),
		number
end

-- The two lines and their ranks' numbers, and the caption over them.
local function shares(state: Types.THudState, mix: () -> number, treasure: () -> Types.TTreasureLook?): { Frame }
	local boss = state.Boss
	-- In once the strip has mostly grown, and first out as it shrinks. Under the emote wheel it and the drops step aside.
	local shown = derive(function(): number
		return math.clamp((mix() - 0.6) / 0.4, 0, 1) * UiFade.Middle()
	end)

	-- 1 as the two trade places, gone as they land.
	local swapping = derive(function(): number
		return 1 - Motion.Out(Progress(state.Now(), boss.SwappedAt(), Timing.SWAP))
	end)

	local frames = table.create(5)
	for rank in boss.Shares do
		frames[rank], frames[rank + 2] = shareLine(state, rank, shown, swapping, mix, treasure)
	end

	-- DAMAGE SHARE over the lines.
	local caption = Boss.CAPTION
	if caption then
		frames[5] = label({
			Name = "Caption",
			Position = UDim2.fromOffset(Boss.SHARES.X, caption),
			Size = UDim2.fromOffset(Boss.SHARES_WIDTH, Layout.DROPS_CAPTION),
			FontFace = Font.DisplayBold,
			TextSize = Layout.CAPTION_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			TextColor3 = Palette.Lavender,
			ZIndex = 3,
			Text = "DAMAGE SHARE",
			TextTransparency = function()
				return 1 - shown()
			end,
			inked(mix, Layout.CAPTION_TEXT, shown),
		})
	end

	return frames
end

-- The shield's marks at the right end of the name's row: one a guard raised, lit green while it stands.
local function guardMarks(boss: Types.TBossBar, isShielded: () -> boolean): Frame
	local marks = {}
	for i = 1, 8 do
		marks[i] = create("Frame")({
			Name = `Guard{i}`,
			LayoutOrder = i,
			Size = UDim2.fromOffset(Layout.GUARD_MARK, Layout.GUARD_MARK),
			Visible = function()
				return i <= boss.GuardsTotal()
			end,
			BackgroundColor3 = function()
				return if i <= boss.Guards() then Palette.Green else SEGMENT
			end,
			BorderSizePixel = 0,
			Rotation = 45,
			create("UIStroke")({
				Color = function()
					return if i <= boss.Guards() then Palette.White else Palette.Lavender
				end,
				Thickness = 1,
				Transparency = 0.3,
			}),
		})
	end

	return create("Frame")({
		Name = "Guards",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -Boss.ROW_RIGHT, 0, Boss.TAG.Y + Boss.NAME_SIZE / 2),
		Size = UDim2.fromOffset(Layout.PERCENT_ROOM, Boss.NAME_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = isShielded,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Layout.GUARD_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		marks,
	})
end

-- ============================== The drops ==============================

-- A chance as its card's band writes it: whole percents plain, a smaller one to a tenth.
local function chanceText(chance: number): string
	local percent = 100 * chance
	if math.abs(percent - math.round(percent)) < 1e-6 then return `{math.round(percent)}%` end
	return string.format("%.1f%%", percent)
end

-- What the drops are told by the strip: how far it has grown into the boss's bar, and whether the boss has fallen.
type TDropsLook = {
	Mix: () -> number,
	IsFallen: () -> boolean,
}

-- One piece the boss drops, as its card shows it: dealt in once the arrival's fill is most of the way, its chance
-- counting up as it lands; lit by a segment emptied (the loot is nearer); at the fall, swept by the roll's light until it
-- is won (struck, punched, and lit in its rarity for good) or the rolls settle without it (it greys). A piece owned as
-- the boss came on cannot drop, so its band holds a check.
type TDrop = {
	Row: () -> Types.TDropRow?,
	Accent: () -> Color3,
	IsOwned: () -> boolean,
	IsWon: () -> boolean,
	WonAt: () -> number,
	-- 0 to 1: dealt in (and out with the strip), counted up, greyed once missed, the roll's light on it, the win's
	-- strike and punch, and a segment's glint (a sheen's travel).
	Dealt: () -> number,
	Counted: () -> number,
	Missed: () -> number,
	Rolling: () -> number,
	Strike: () -> number,
	Punch: () -> number,
	Glint: () -> number,
	-- The band under the picture: its words (none when owned: its check's plate covers it), their colour, and its face.
	BandText: () -> string,
	BandInk: () -> Color3,
	BandFace: () -> Color3,
}

-- Piece `index`, of `count` shown.
local function drop(state: Types.THudState, look: TDropsLook, index: number, count: () -> number): TDrop
	local boss = state.Boss
	local wonAt = boss.DropWonAt[index]
	local row = derive(function(): Types.TDropRow?
		return if index <= count() then boss.Drops()[index] else nil
	end)

	local item = derive(function()
		local current = row()
		return if current then PIECES[current.Id] else nil
	end)

	local rarity = derive(function()
		local piece = item()
		return Theme.Rarities[if piece then piece.Rarity else "Common"]
	end)

	local isOwned = function(): boolean
		local current = row()
		return current ~= nil and current.IsOwned
	end

	local isWon = derive(function(): boolean
		return wonAt() ~= -math.huge
	end)

	local dealAt = function(): number
		return boss.AppearedAt() + Timing.DEAL_FROM + Timing.DEAL_STEP * (index - 1)
	end

	-- In from the arrival, out with the strip as it shrinks after the fall.
	local dealt = derive(function(): number
		if not row() then return 0 end
		local grown = math.clamp((look.Mix() - 0.6) / 0.4, 0, 1)
		return grown * Motion.Decelerate(Progress(state.Now(), dealAt(), Timing.DEAL))
	end)

	local counted = derive(function(): number
		if not row() then return 0 end
		return Motion.Out(Progress(state.Now(), dealAt(), Timing.COUNT))
	end)

	local isOpen = function(): boolean
		return look.IsFallen() and not isWon() and not isOwned()
	end

	local missed = derive(function(): number
		if not isOpen() then return 0 end
		return Motion.Out(Progress(state.Now(), boss.DefeatedAt(), Timing.DIM, Timing.SETTLE))
	end)

	-- The roll's light: a spot running over the pieces ROLL_PASSES times, slowing, swelling in and dying away by the
	-- time the rolls settle; each piece lit as it passes.
	local rolling = derive(function(): number
		if not isOpen() then return 0 end
		local u = (state.Now() - boss.DefeatedAt() - Timing.ROLL_DELAY) / (Timing.SETTLE - Timing.ROLL_DELAY)
		if u <= 0 or u >= 1 then return 0 end
		local n = count()
		local at = (Motion.Out(u) * ROLL_PASSES * n - (index - 1)) % n
		local away = math.min(at, n - at)
		return math.max(1 - away, 0) * Motion.Bump(u)
	end)

	local strike = derive(function(): number
		if not isWon() then return 0 end
		local k = Motion.Fade(state.Now(), wonAt(), Timing.WON)
		return k * k
	end)

	local punch = derive(function(): number
		if not isWon() then return 0 end
		local k = Motion.Fade(state.Now(), wonAt(), Timing.WON_PUNCH)
		return k * k
	end)

	return {
		Row = row,
		Accent = function(): Color3
			return rarity().Accent
		end,
		IsOwned = isOwned,
		IsWon = isWon,
		WonAt = wonAt,
		Dealt = dealt,
		Counted = counted,
		Missed = missed,
		Rolling = rolling,
		Strike = strike,
		Punch = punch,
		Glint = function(): number
			if look.IsFallen() then return 1 end
			local at = boss.BrokeAt() + Timing.GLINT_DELAY + Timing.GLINT_STEP * (index - 1)
			return Progress(state.Now(), at, Timing.GLINT)
		end,
		BandText = function(): string
			if isOwned() then return "" end
			if isWon() then return Translate.T("WON") end
			local current = row()
			if not current then return "" end
			local k = counted()
			if k >= 1 then return chanceText(current.Chance) end
			return `{math.floor(100 * current.Chance * k)}%`
		end,
		BandInk = function(): Color3
			local ink = if rarity().IsInk then Palette.Ink else Palette.White
			return ink:Lerp(Palette.Lavender, missed())
		end,
		BandFace = function(): Color3
			return rarity().Accent:Lerp(SEGMENT, missed())
		end,
	}
end

-- The drops' caption: the die over DROPS, lit while the fall's rolls are open. The word fades in with the strip's
-- growth; the die, a picture, grows in.
local function dropsCaption(state: Types.THudState, look: TDropsLook, shown: () -> number, props): Frame
	local boss = state.Boss
	return create("Frame")({
		Name = "DropsCaption",
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Vertical,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 4),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Components.Picture(EIcons.Dice, {
			Name = "Die",
			LayoutOrder = 1,
			Size = function()
				return Components.PictureBox(math.round(Layout.DROPS_DIE * shown()))
			end,
		}),
		label({
			Name = "Word",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, Layout.DROPS_CAPTION),
			AutomaticSize = Enum.AutomaticSize.X,
			FontFace = Font.DisplayBold,
			TextSize = Layout.CAPTION_TEXT,
			TextColor3 = function()
				local isRolling = look.IsFallen() and state.Now() < boss.DefeatedAt() + Timing.SETTLE
				return if isRolling then Palette.White else Palette.Lavender
			end,
			Text = "DROPS",
			TextTransparency = function()
				return 1 - shown()
			end,
			inked(look.Mix, Layout.CAPTION_TEXT, shown),
		}),
		props,
	})
end

-- The drops as cards in a row after the caption, the row against the bar's right end. A card is an edge in the piece's
-- rarity round its picture's face, and under the face, as wide as the card, a band with its chance (OWNED on ink in
-- green for a piece owned, which also wears a check on its corner). Nothing on a card is ever see-through: it grows in
-- from nothing one after another and shrinks away with the strip, and a piece missed darkens. The roll's light runs
-- along the row; a piece won punches, is struck white and closes its brackets round itself as a pick does.
local function dropCards(state: Types.THudState, look: TDropsLook): { Instance }
	-- A treasure drops nothing: YOUR LOOT stands in the row's place.
	local captionShown = derive(function(): number
		if state.Boss.Treasure() or state.Boss.Event() then return 0 end
		return math.clamp((look.Mix() - 0.6) / 0.4, 0, 1) * UiFade.Middle()
	end)

	-- How many the boss drops, as many as there is room for: read by every card, worked out once.
	local count = derive(function(): number
		return math.min(#state.Boss.Drops(), MOST_DROPS)
	end)

	local card = Layout.DROP_CARD
	local edge = Layout.DROP_CARD_EDGE
	local face = card.X - 2 * edge
	local pitch = card.X + Layout.DROP_CARD_GAP
	-- The first card's left edge: the row is as long as the boss drops pieces, its right end the bar's.
	local firstLeft = function(): number
		return Boss.DROPS.X - count() * pitch + Layout.DROP_CARD_GAP
	end

	local frames: { Instance } = table.create(MOST_DROPS + 1)
	frames[1] = dropsCaption(state, look, captionShown, {
		Position = function()
			return UDim2.fromOffset(firstLeft() - Layout.DROP_CARD_GAP - Layout.DROPS_CAPTION_WIDTH, Boss.DROPS.Y)
		end,
		Size = UDim2.fromOffset(Layout.DROPS_CAPTION_WIDTH, card.Y),
	})

	for index = 1, MOST_DROPS do
		local piece = drop(state, look, index, count)
		-- The roll's light and the win's strike, white over the face and the band.
		local lit = derive(function(): number
			return math.max(0.6 * piece.Rolling(), piece.Strike())
		end)

		frames[index + 1] = create("Frame")({
			Name = "Drop",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(firstLeft() + (index - 1) * pitch + card.X / 2, Boss.DROPS.Y + card.Y / 2)
			end,
			Size = UDim2.fromOffset(card.X, card.Y),
			BackgroundColor3 = function()
				return piece.Accent():Lerp(SEGMENT, 0.7 * piece.Missed())
			end,
			BorderSizePixel = 0,
			ZIndex = 3,
			Visible = function()
				return piece.Row() ~= nil and piece.Dealt() > 0
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			create("UIScale")({
				Scale = function()
					return piece.Dealt() * UiFade.Middle() * (1 + 0.3 * piece.Punch())
				end,
			}),
			create("Frame")({
				Name = "Face",
				Position = UDim2.fromOffset(edge, edge),
				Size = UDim2.fromOffset(face, face),
				BorderSizePixel = 0,
				BackgroundColor3 = function()
					return Palette.Ink:Lerp(piece.Accent(), 0.3 * (1 - piece.Missed())):Lerp(Palette.White, lit())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 1) }),
			}),
			GunPicture.Look(function()
				local current = piece.Row()
				return if current then current.Id else 0
			end, {
				Tint = function()
					return Palette.White:Lerp(Color3.fromRGB(90, 86, 110), piece.Missed())
				end,
			}, {
				Name = "Picture",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(card.X / 2, edge + face / 2),
				Size = UDim2.fromOffset(face, face),
				ZIndex = 2,
			}),
			label({
				Name = "Band",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = UDim2.new(1, 0, 0, Layout.DROP_BAND),
				BackgroundTransparency = 0,
				BackgroundColor3 = piece.BandFace,
				BorderSizePixel = 0,
				TextSize = Layout.DROP_CHIP_TEXT,
				TextColor3 = piece.BandInk,
				-- A chance rewritten as it counts up: never the engine's (BandText translates its one word).
				AutoLocalize = false,
				Text = piece.BandText,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				create("Frame")({
					Name = "Lit",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 2,
					BackgroundTransparency = function()
						return 1 - 0.85 * lit()
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				}),
				-- Owned: the check on a plate inside the card's edge, as the picture's face is.
				create("Frame")({
					Name = "Owned",
					Position = UDim2.fromOffset(edge, 0),
					Size = UDim2.new(1, -2 * edge, 1, -edge),
					BackgroundColor3 = Palette.Ink,
					BorderSizePixel = 0,
					ZIndex = 3,
					Visible = piece.IsOwned,
					create("UICorner")({ CornerRadius = UDim.new(0, 1) }),
					Components.Picture(EIcons.Check, {
						Name = "Check",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Components.PictureBox(Layout.DROP_CHECK),
						ImageColor3 = Palette.Green,
					}),
				}),
			}),
			-- A segment emptied runs a light across the cards.
			Components.Sheen(piece.Glint, 5, card.X / card.Y),
			Components.Brackets(nil, function()
				return if piece.IsWon() then 0.2 else 1
			end, 12, piece.IsWon),
			ring(function()
				return if piece.IsWon() then Progress(state.Now(), piece.WonAt(), Timing.RING) else 1
			end, WON_REACH, piece.Accent, 1),
		})
		cardFrames[index] = frames[index + 1] :: Frame
	end

	return frames
end

-- ============================== A treasure ==============================

-- What a treasure's own pieces are told by the strip.
type TTreasureParts = {
	Mix: () -> number,
	IsFallen: () -> boolean,
	Treasure: () -> Types.TTreasureLook?,
}

-- The seconds before it digs, at the name row's right end (the shield's marks' place): a stopwatch and the count,
-- turning red and ticking with a punch over the last LAST_SECONDS. Gone while it digs and at its fall.
local function digClock(state: Types.THudState, parts: TTreasureParts): Frame
	local boss = state.Boss
	local isLast = derive(function(): boolean
		local seconds = boss.Seconds()
		return seconds >= 0 and seconds <= Timing.LAST_SECONDS
	end)

	local tick = derive(function(): number
		if not isLast() then return 0 end
		local k = Motion.Fade(state.Now(), boss.SecondAt(), Timing.SECOND_PUNCH)
		return k * k
	end)

	local ink = derive(function(): Color3
		return if isLast() then Theme.Color.HealthLow:Lerp(Palette.White, 0.6 * tick()) else Palette.White
	end)

	local shown = derive(function(): number
		return math.clamp((parts.Mix() - 0.6) / 0.4, 0, 1)
	end)

	return create("Frame")({
		Name = "DigClock",
		AnchorPoint = Vector2.new(1, 0.5),
		Position = UDim2.new(1, -Boss.ROW_RIGHT, 0, Boss.TAG.Y + Boss.NAME_SIZE / 2),
		Size = UDim2.fromOffset(Layout.PERCENT_ROOM, Boss.NAME_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return parts.Treasure() ~= nil and not parts.IsFallen() and boss.Seconds() >= 0 and shown() > 0
		end,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Right,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		create("UIScale")({
			Scale = function()
				return 1 + 0.25 * tick()
			end,
		}),
		Components.Picture(EIcons.Stopwatch, {
			Name = "Watch",
			LayoutOrder = 1,
			Size = Components.PictureBox(Boss.CLOCK_ICON),
			ImageColor3 = ink,
		}),
		label({
			Name = "Seconds",
			LayoutOrder = 2,
			Size = UDim2.fromOffset(0, Boss.NAME_SIZE),
			AutomaticSize = Enum.AutomaticSize.X,
			FontFace = Font.DisplayBold,
			TextSize = Boss.CLOCK_TEXT,
			TextColor3 = ink,
			AutoLocalize = false,
			Text = function()
				return `{boss.Seconds()}s`
			end,
			TextTransparency = function()
				return 1 - shown()
			end,
			inked(parts.Mix, Boss.CLOCK_TEXT, shown),
		}),
	})
end

-- YOUR LOOT in the drops' place: the caption over its loot's picture and this player's cut, counted up, punched and lit
-- white as it rises. Its fall: JACKPOT! counts it to the whole of what was paid with a bigger punch and a ring; GOT
-- AWAY greys it to the spills kept.
local function lootCut(state: Types.THudState, parts: TTreasureParts): Frame
	local boss = state.Boss
	local shown = derive(function(): number
		if not parts.Treasure() then return 0 end
		return math.clamp((parts.Mix() - 0.6) / 0.4, 0, 1)
	end)

	local isJackpot = derive(function(): boolean
		return parts.IsFallen() and not boss.Escaped()
	end)

	local rise = derive(function(): number
		local k = Motion.Fade(state.Now(), boss.CutAt(), Timing.CUT_PUNCH)
		return k * k
	end)

	local jackpot = derive(function(): number
		if not isJackpot() then return 0 end
		local k = Motion.Fade(state.Now(), boss.DefeatedAt(), Timing.JACKPOT_PUNCH)
		return k * k
	end)

	local accent = derive(function(): Color3
		local look = parts.Treasure()
		if not look then return Palette.Gold end
		if parts.IsFallen() and boss.Escaped() then return Palette.Grey end
		return look.Accent
	end)

	local function slamAt(): number
		return if isJackpot() then math.max(boss.CutAt(), boss.DefeatedAt()) else boss.CutAt()
	end
	local function grown(): number
		return 1 + 0.14 * rise() + 0.35 * jackpot()
	end
	-- How far the number's middle goes down as it slams: its top stays where it rests, or it would cover the caption at
	-- every hit.
	local sunk = derive(function(): number
		if shown() == 0 then return 0 end
		return Boss.LOOT_TEXT / 2 * (grown() * Lettered.Slam(state.Now(), slamAt()) - 1)
	end)

	local width, row = Boss.LOOT_WIDTH, Boss.LOOT_ROW
	return create("Frame")({
		Name = "Loot",
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.fromOffset(Boss.DROPS.X, Boss.CAPTION),
		Size = UDim2.fromOffset(width, Layout.DROPS_CAPTION + row),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return shown() > 0
		end,
		label({
			Name = "Caption",
			Size = UDim2.new(1, 0, 0, Layout.DROPS_CAPTION),
			FontFace = Font.DisplayBold,
			TextSize = Layout.CAPTION_TEXT,
			TextXAlignment = Enum.TextXAlignment.Right,
			TextColor3 = function()
				return Palette.Lavender:Lerp(Palette.White, math.max(rise(), jackpot()))
			end,
			Text = "YOUR LOOT",
			TextTransparency = function()
				return 1 - shown()
			end,
			inked(parts.Mix, Layout.CAPTION_TEXT, shown),
		}),
		create("Frame")({
			Name = "Row",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = function()
				return UDim2.new(1, 0, 0, Layout.DROPS_CAPTION + row / 2 + sunk())
			end,
			Size = UDim2.fromOffset(width, row),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			-- Grows from its right end, the number's: what changes is read where it is.
			create("UIScale")({
				Scale = function()
					return shown() * grown()
				end,
			}),
			Lettered.Picture({
				Name = "Icon",
				LayoutOrder = 1,
				Picture = function()
					local look = parts.Treasure()
					return if look then look.Icon else EIcons.GoldCoin
				end,
				Longest = Boss.LOOT_ICON,
				LetterSize = Boss.LOOT_TEXT,
				Ink = Boss.LOOT_INK,
				Color = accent,
				IsLeaning = true,
				Rotation = function()
					return 12 * rise() - 18 * jackpot()
				end,
			}),
			-- Lettered: slams in and cools from white as it rises, and again on its jackpot.
			Lettered.Words({
				Name = "Amount",
				LayoutOrder = 2,
				Text = function()
					return `+{boss.Cut()}`
				end,
				Size = Boss.LOOT_TEXT,
				Ink = Boss.LOOT_INK,
				Color = accent,
				IsLeaning = true,
				Clock = state.Now,
				SlamAt = slamAt,
				TextXAlignment = Enum.TextXAlignment.Right,
			}),
		}),
		ring(function(): number
			return if isJackpot() then Progress(state.Now(), boss.DefeatedAt(), Timing.RING) else 1
		end, FALL_REACH, accent, 0),
	})
end

-- ============================== The strip ==============================

-- The strip's body: his panel, drawn as a group with room for its shade so the whole panel fades out as `mix` (the
-- strip grown into the boss's bar) runs 0 to 1 while the pieces in `props` stay.
local function body(mix: () -> number, props: { [any]: any }): Frame
	return create("Frame")({
		BackgroundTransparency = 1,
		create("CanvasGroup")({
			Name = "PanelFade",
			Position = UDim2.fromOffset(-SHADE_ROOM, -SHADE_ROOM),
			Size = UDim2.new(1, 2 * SHADE_ROOM, 1, 2 * SHADE_ROOM),
			BackgroundTransparency = 1,
			ZIndex = 1,
			GroupTransparency = mix,
			Visible = function()
				return mix() < 0.999
			end,
			Components.Panel({ HasInsetLine = false }, {
				Position = UDim2.fromOffset(SHADE_ROOM, SHADE_ROOM),
				Size = UDim2.new(1, -2 * SHADE_ROOM, 1, -2 * SHADE_ROOM),
			}),
		}),
		props,
	})
end

-- `countingDrop` is how far an event's bar stands lower while the countdown's square is out under the wave plate (Wave).
-- Returns the window, how far an event's bar now stands lower than its place (its flights go to and from it), its
-- bottom edge now, px at 1080 from the screen's top (Announce's banners stand under it), and how far from the screen's
-- middle the piece up reaches to each side: the strip, the bar it grows into, or an event's panel (Down's chips).
function BossBar.Build(
	state: Types.THudState,
	countingDrop: () -> number
): (Frame, () -> number, () -> number, () -> number)
	local phase = state.Phase
	local boss = state.Boss
	local isBossUp = derive(function()
		return boss.Name() ~= ""
	end)

	local isFallen = derive(function(): boolean
		return boss.DefeatedAt() > boss.AppearedAt()
	end)

	local name = function(): string
		return if isBossUp() then boss.Name() else state.NextBossName()
	end

	-- A treasure body on the bar in the boss's place, and the colour its bar is drawn in (the boss's pink otherwise).
	local treasure = derive(function(): Types.TTreasureLook?
		return if isBossUp() then boss.Treasure() else nil
	end)

	-- Another event's body on the bar (the Cursed Totem), in its look.
	local event = derive(function(): Types.TEventLook?
		return if isBossUp() then boss.Event() else nil
	end)

	-- An event's bar: its banner flies into it and out of it again (Announce).
	local isEventBar = derive(function(): boolean
		return treasure() ~= nil or event() ~= nil
	end)

	-- An event's bar fills from the banner's landing, and turns back into the banner soon after its fall.
	local fillDelay = function(): number
		return if isEventBar() then Timing.EVENT_FLIGHT_IN else Timing.FILL_DELAY
	end
	local hold = function(): number
		return if isEventBar() then Timing.EVENT_LIFT else Timing.HOLD
	end

	-- An event's own look comes first: the Cursed Totem draws its prize as a treasure does, in its curse's colour.
	local accent = derive(function(): Color3
		local look = event() or treasure()
		if not look then return Palette.Pink end
		return if isFallen() and boss.Escaped() then Palette.Grey else look.Accent
	end)

	-- 0 his strip, 1 the boss's bar: grown as a boss comes on, shrunk back once its fall has been seen.
	-- Every piece reads it, so it is derived: at rest it does not change, and nothing that reads it is worked out again.
	local mix = derive(function(): number
		if not isBossUp() then return 0 end
		local now = state.Now()
		if isFallen() then return 1 - Motion.Out(Progress(now, boss.DefeatedAt(), Timing.SHRINK, hold())) end
		return Motion.Decelerate(Progress(now, boss.AppearedAt(), Timing.GROW))
	end)

	-- The arrival's fill, 0 to 1.
	local arrival = derive(function(): number
		if not isBossUp() then return 0 end
		return Motion.Decelerate(Progress(state.Now(), boss.AppearedAt(), Timing.FILL, fillDelay()))
	end)

	-- When the arrival's fill passes the end of segment `index`.
	local tickAt = function(index: number): number
		return boss.AppearedAt() + fillDelay() + filledBy(index)
	end

	-- With no boss up, the bar is the way to the next one, filled by the kills; a boss coming on drains it as the strip
	-- grows, and fills it again with the boss's health.
	local fill = derive(function(): number
		if not isBossUp() then return boss.Way.Fill() end
		local intro = arrival()
		if intro <= 0 then return boss.Way.Fill() * (1 - mix()) end
		return math.min(boss.Bar.Fill(), intro)
	end)

	local ghost = derive(function(): number
		if not isBossUp() then return boss.Way.Ghost() end
		return math.min(math.max(boss.Bar.Ghost(), boss.Bar.Fill()), arrival())
	end)

	-- The way is full and its boss is on its way.
	local isComing = derive(function(): boolean
		return not isBossUp() and boss.FullAt() ~= -math.huge
	end)

	-- The anticipation: from the way filling to the boss's arrival, 0 to 1, slow at first. Its release is the intro.
	local charge = derive(function(): number
		if not isComing() then return 0 end
		return Motion.Accelerate(Progress(state.Now(), boss.FullAt(), RoundCore.BOSS_ARRIVE_SECONDS))
	end)

	-- 1 as the way fills, and as it completes a segment, falling away.
	local full = derive(function(): number
		if not isComing() then return 0 end
		local k = Motion.Fade(state.Now(), boss.FullAt(), Timing.FLASH)
		return k * k
	end)

	local filled = derive(function(): number
		if isBossUp() then return 0 end
		local k = Motion.Fade(state.Now(), boss.FilledAt(), Timing.PUNCH)
		return k * k
	end)

	-- 1 on the fall's frame, falling away.
	local struck = derive(function(): number
		if not isFallen() then return 0 end
		local k = Motion.Fade(state.Now(), boss.DefeatedAt(), Timing.FLASH)
		return k * k
	end)

	-- 1 as a segment is emptied, falling away.
	local broke = derive(function(): number
		local k = Motion.Fade(state.Now(), boss.BrokeAt(), Timing.PUNCH)
		return k * k
	end)

	-- 1 as an event's banner lands in its bar, falling away.
	local landed = derive(function(): number
		if not isEventBar() or isFallen() then return 0 end
		local now, at = state.Now(), boss.AppearedAt() + Timing.EVENT_FLIGHT_IN
		if now < at then return 0 end
		local k = Motion.Fade(now, at, Timing.EVENT_LAND_PUNCH)
		return k * k
	end)

	local flash, flare = BarJuice.Lights(state, boss.Bar)
	local look: TBarLook = {
		Mix = mix,
		Fill = fill,
		Ghost = ghost,
		GhostColor = function(): Color3
			if not isBossUp() then return GAINED end
			return if boss.Bar.IsHealing() then GIVEN else GHOST
		end,
		Strike = function(index: number): number
			local now = state.Now()
			local lit = 0
			if isBossUp() and now >= tickAt(index) then
				local k = Motion.Fade(now, tickAt(index), Timing.TICK)
				lit = 0.7 * k * k
			end
			if not isBossUp() and boss.Filled() == index then
				local k = Motion.Fade(now, boss.FilledAt(), Timing.BREAK)
				lit = math.max(lit, 0.9 * k * k)
			end
			if boss.Broken() ~= index then return lit end
			if isBossUp() and BossArmor.IsPiece(boss, index) then return math.max(lit, BossArmor.Strike(boss, now)) end
			local k = Motion.Fade(now, boss.BrokeAt(), Timing.BREAK)
			return math.max(lit, 0.9 * k * k)
		end,
		Flash = flash,
		-- On the way, the head is lit by the kills pressing in.
		Flare = function(): number
			return if isBossUp() then flare() else boss.Surge()
		end,
		Sheen = derive(function(): number
			local now = state.Now()
			if not isBossUp() then return Progress(now, math.max(boss.FilledAt(), boss.FullAt()), Timing.SHEEN) end
			if isFallen() then return 0 end
			return Progress(now, boss.AppearedAt() + fillDelay() + Timing.FILL, Timing.SHEEN)
		end),
		Accent = accent,
		SegmentAccent = function(index: number): Color3
			return if isBossUp() then BossArmor.Accent(boss, index) or accent() else accent()
		end,
	}

	-- An event still standing: it runs on through the countdown, so its bar stays out, lowered under the square.
	local isStaying = derive(function(): boolean
		return isEventBar() and not isFallen()
	end)

	-- An event with a panel of its own (EventPanels, each under its name in the state) needs no strip: the strip tucks up
	-- behind the plate as the panel lands in its place, and drops back in once the panel and its closing banner have
	-- gone. Timed by the panel, never the phase, so a countdown ending under the panel does not bring the strip in again.
	-- The mission's plate stands beside the HEALTH card, never in the strip's place: a boss or an event body coming during
	-- a stage keeps its bar. The wave's last few is a label under them all, no panel.
	local panels: { { At: () -> number, EndedAt: () -> number } } = {}
	for key in EventPanels do
		if key == "Mission" or key == "EnemiesLeft" then continue end
		table.insert(panels, (state :: any)[key])
	end
	-- The panel that landed last (one event at a time), worked out again only when a panel lands, not every frame.
	local latest = derive(function()
		local found, foundAt = nil, -math.huge
		for _, panel in panels do
			local at = panel.At()
			if at > foundAt then
				found, foundAt = panel, at
			end
		end
		return found
	end)
	-- When it gives the strip its place back: never while its event runs, after its closing banner once it is over.
	local backAt = derive(function(): number
		local panel = latest()
		if not panel then return -math.huge end
		local endedAt = panel.EndedAt()
		if endedAt < panel.At() then return math.huge end
		local back, bannerAt = endedAt + EventPanel.LEAVE_SECONDS, state.Announce.At()
		return if bannerAt >= endedAt then math.max(back, bannerAt + BossBar.BANNER_SECONDS) else back
	end)
	-- 0 out, 1 tucked away for a panel.
	local away = derive(function(): number
		local panel = latest()
		if not panel then return 0 end
		local now, back = state.Now(), backAt()
		if now < back then return Motion.InBack(Progress(now, panel.At(), Timing.OUT)) end
		return 1 - Motion.OutBack(Progress(now, back, Timing.IN))
	end)
	local isHeld = derive(function(): boolean
		return state.Now() < backAt()
	end)

	-- 1 hanging under the plate, 0 tucked up behind it. A cleared wave waits for a fall to be seen; an event's bar stays
	-- through the countdown and tucks once it has turned back into its banner.
	local byPhase = derive(function(): number
		local now, at = state.Now(), state.PhaseAt()
		local current = phase()
		-- A giant's death plays on after DEFEATED: the strip stays away until the wave after his rest.
		if state.IsGiantDown() and (current == "Fighting" or current == "Resting") then
			return 1 - Motion.InBack(Progress(now, boss.DefeatedAt() + Timing.TUCK_AFTER, Timing.OUT))
		end
		if current == "Fighting" then
			if state.PreviousPhase() == "Fighting" or isStaying() then return 1 end
			return Motion.OutBack(Progress(now, at, Timing.IN, Timing.IN_DELAY))
		end
		if current ~= "Preparing" and current ~= "Resting" then return 0 end
		if isStaying() then return 1 end
		if isEventBar() then
			return 1 - Motion.InBack(Progress(now, boss.DefeatedAt() + Timing.EVENT_LIFT, Timing.OUT))
		end
		if state.PreviousPhase() == "Fighting" then
			local leaves = if isBossUp() then math.max(at, boss.DefeatedAt() + Timing.TUCK_AFTER) else at
			return 1 - Motion.InBack(Progress(now, leaves, Timing.OUT))
		end
		return 0
	end)
	local shown = derive(function(): number
		return byPhase() * (1 - away())
	end)

	-- How far a piece `width` wide in the strip's place stands under it: below the top bar's left icons where they reach
	-- over it (a phone no wider than 16:9).
	local function underIcons(width: number): number
		if (state.ScreenWidth() - width) / 2 - Theme.EDGE >= state.TopbarLeft() then return 0 end
		return math.clamp(HudScreen.Bar().Y + ICONS_GAP - Layout.TOP, 0, BossBar.MOST_DROP)
	end

	-- How far the piece up stands lower than its place now: under those icons, and an event's bar out of the
	-- countdown's way.
	local lowered = derive(function(): number
		local under = Lerp(underIcons(Layout.STRIP.X), underIcons(Boss.SIZE.X), mix())
		return math.round(if isEventBar() then math.max(under, countingDrop()) else under)
	end)

	local size = derive(function(): Vector2
		return Layout.STRIP:Lerp(Boss.SIZE, mix())
	end)
	local reach = derive(function(): number
		local width = size().X
		local panel = math.max(width, EventPanel.Layout.WIDTH)
		return math.round(Lerp(width, panel, math.clamp(away(), 0, 1)) / 2)
	end)

	-- The fall, an emptied segment, a segment the way completed and the way full punch the strip: a reward moves. A boss on
	-- its way pulls it in before the release. The kills coming in never scale it, only light its head and swell its
	-- portrait: a scale over the strip shapes all its lettering again, at every kill (the user's yes, 2026-12-25).
	local armorPunch = derive(function(): number
		return BossArmor.Punch(state)
	end)
	local punch = function(): number
		return 0.06 * struck()
			+ 0.035 * landed()
			+ 0.025 * broke()
			+ armorPunch()
			+ 0.025 * filled()
			+ 0.05 * full()
			- 0.035 * charge()
	end

	-- Its guards' shield is up: the share gives way to a mark a guard, lit while it stands.
	local isShielded = function(): boolean
		return isBossUp() and not isFallen() and boss.Guards() > 0
	end

	-- Digging, the tag blinks between its loot's colour and white. On the breath, which memory.IsDigging keeps running:
	-- on the HUD's main clock, a dig re-ran every reader of it in every root each step.
	local blink = derive(function(): number
		if not treasure() or isFallen() or not boss.IsDigging() then return 0 end
		return 0.5 + 0.5 * math.cos(2 * math.pi * Timing.DIG_BLINK * state.Breath())
	end)

	local tagText = function(): string
		if isComing() then return "INCOMING" end
		-- Past a run's last boss the way leads to its next pods alone (Utils/nextBoss).
		if not isBossUp() then return if state.NextBossNumber() > DeepCore.STAGES then "NEXT PODS" else "NEXT BOSS" end
		local eventLook = event()
		if eventLook then
			if isFallen() then return if boss.Escaped() then eventLook.Escaped else eventLook.Fallen end
			return eventLook.Tag
		end
		if treasure() then
			if isFallen() then return if boss.Escaped() then "GOT AWAY" else "JACKPOT!" end
			return if boss.IsDigging() then "DIGGING!" else "LOOT"
		end
		if isFallen() then return "DEFEATED" end
		return if isShielded() then "SHIELDED" else "BOSS"
	end

	local tagHeight = function(): number
		return math.round(Lerp(Layout.TAG_HEIGHT, Boss.TAG_HEIGHT, mix()))
	end

	local tagSize = function(): number
		return math.round(Lerp(Layout.TAG_TEXT, Boss.TAG_TEXT, mix()))
	end

	local tagPop = derive(function(): number
		if isComing() then return 1 + 0.35 * full() end
		if not isFallen() then return 1 + 0.4 * landed() end
		local k = Motion.Fade(state.Now(), boss.DefeatedAt(), Timing.PUNCH)
		return 1 + 0.35 * k * k
	end)

	local nameSize = function(): number
		return math.round(Lerp(Layout.NAME_SIZE, Boss.NAME_SIZE, mix()))
	end

	-- With no panel to ring or strike at the fall, the bar takes its ring.
	local barExtras = {
		ring(
			function(): number
				return if isFallen() then Progress(state.Now(), boss.DefeatedAt(), Timing.RING) else 1
			end,
			FALL_REACH,
			function(): Color3
				return if treasure() or event() then accent() else Palette.Green
			end,
			0
		),
	}

	local drops = dropCards(state, { Mix = mix, IsFallen = isFallen })
	local treasureParts: TTreasureParts = { Mix = mix, IsFallen = isFallen, Treasure = treasure }

	-- A window from the plate's bottom down, so the strip comes out from behind the plate; deep enough for an event's
	-- bar lowered under the countdown. Under the countdown's square, which an event's bar makes way for.
	local windowTop = Layout.PLATE_TOP + Layout.PLATE_HEIGHT - 4
	local resting = Layout.TOP - windowTop
	-- Its bottom edge on the screen: the strip's, the grown bar's, or the window's top once tucked behind the plate.
	-- A panel in its place stands where the strip's top is (its gap under the strip is EventPanel's and Announce's).
	local bottom = derive(function(): number
		if isHeld() then return Layout.TOP - EventPanel.Layout.GAP + underIcons(EventPanel.Layout.WIDTH) end
		local height = size().Y
		return math.max(windowTop + Lerp(-(height + 10), resting + lowered(), shown()) + height, windowTop)
	end)
	local window = create("Frame")({
		Name = "BossWindow",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = UDim2.new(0.5, 0, 0, windowTop),
		Size = UDim2.fromOffset(Boss.SIZE.X + 80, resting + BossBar.MOST_DROP + Boss.SIZE.Y + 50),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 1,
		Visible = function()
			return shown() > 0.001 and name() ~= ""
		end,
		body(mix, {
			Name = "Boss",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local height = size().Y
				local top = Lerp(-(height + 10), resting + lowered(), shown())
				return UDim2.new(0.5, 0, 0, math.round(top + height / 2))
			end,
			Size = function()
				return offset(size())
			end,
			create("UIScale")({
				Scale = function()
					return 1 + punch()
				end,
			}),

			Components.Card({ Accent = Palette.Pink, Tint = 0.3, GlowTransparency = 0.7 }, {
				Name = "Portrait",
				Position = function()
					return offset(Layout.PORTRAIT:Lerp(Boss.PORTRAIT, mix()))
				end,
				Size = function()
					local side = math.round(Lerp(Layout.PORTRAIT_SIZE, Boss.PORTRAIT_SIZE, mix()))
					return UDim2.fromOffset(side, side)
				end,
				-- The boss's bar shrinks it to nothing.
				Visible = function()
					return Lerp(Layout.PORTRAIT_SIZE, Boss.PORTRAIT_SIZE, mix()) >= 2
				end,
				ZIndex = 2,
				Components.Picture(state.NextBossIcon, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					-- The boss feeds on the kills, and rises as it comes.
					Size = function()
						local grow = 1 + 0.1 * boss.Surge() + 0.18 * charge()
						return Components.PictureBox(math.round(Lerp(Layout.CROWN, Boss.CROWN, mix()) * grow))
					end,
					ZIndex = 2,
				}),
			}),
			create("Frame")({
				Name = "Title",
				Position = function()
					return offset(Layout.TAG:Lerp(Boss.TAG, mix()))
				end,
				Size = function()
					local m = mix()
					local left = Lerp(Layout.TAG.X, Boss.TAG.X, m)
					local right = Lerp(Layout.ROW_RIGHT, Boss.ROW_RIGHT, m)
					local height = Lerp(Layout.NAME_SIZE, Boss.NAME_SIZE, m)
					return UDim2.new(1, -math.round(left + right), 0, math.round(height))
				end,
				BackgroundTransparency = 1,
				ZIndex = 3,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Layout.TAG_GAP),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				create("UIPadding")({
					PaddingRight = function()
						return UDim.new(0, math.round(Layout.PERCENT_ROOM * mix()))
					end,
				}),
				-- The tag's room in the row, sized to its word by an unseen copy of it; the tag drawn over that pops from its
				-- centre (a list item cannot be anchored there).
				create("Frame")({
					Name = "Tag",
					LayoutOrder = 1,
					Size = function()
						return UDim2.fromOffset(0, tagHeight())
					end,
					AutomaticSize = Enum.AutomaticSize.X,
					BackgroundTransparency = 1,
					label({
						Name = "Measure",
						Size = UDim2.fromScale(0, 1),
						AutomaticSize = Enum.AutomaticSize.X,
						TextTransparency = 1,
						TextSize = tagSize,
						Text = tagText,
						create("UIPadding")({
							PaddingLeft = UDim.new(0, Layout.TAG_PAD),
							PaddingRight = UDim.new(0, Layout.TAG_PAD),
						}),
					}),
					-- The word tag every screen wears (Components.Tag), as wide as the room the copy above measured.
					Components.Tag({
						Accent = function(): Color3
							if treasure() then return accent():Lerp(Palette.White, 0.8 * blink()) end
							if event() then return accent() end
							if isFallen() then return Palette.GoBottom:Lerp(Palette.Green, 0.6) end
							return if isShielded() then Palette.GoBottom else Palette.Pink
						end,
						-- Baked in the pink it wears nearly always; its short moments in another colour are drawn live.
						IsStepped = function(): boolean
							return treasure() == nil and not event() and not isFallen() and not isShielded()
						end,
						-- A loot's colour is light: its word is ink.
						IsInk = function(): boolean
							return treasure() ~= nil and not (isFallen() and boss.Escaped())
						end,
						Text = tagText,
						Height = Boss.TAG_HEIGHT,
						TextSize = Boss.TAG_TEXT,
						Pad = Layout.TAG_PAD,
					}, {
						Name = "Face",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						create("UIScale")({ Scale = tagPop }),
					}),
				}),
				-- Takes what the tag leaves, so a long name truncates at the strip's edge.
				-- Plain on his strip's panel; lettered in the bar's colour once it is the boss's bar, standing on the world.
				create("Frame")({
					Name = "Name",
					LayoutOrder = 2,
					Size = function()
						return UDim2.fromOffset(0, nameSize())
					end,
					BackgroundTransparency = 1,
					create("UIFlexItem")({ FlexMode = Enum.UIFlexMode.Fill }),
					label({
						Name = "Plain",
						Size = UDim2.fromScale(1, 1),
						TextXAlignment = Enum.TextXAlignment.Left,
						TextYAlignment = Enum.TextYAlignment.Top,
						TextSize = nameSize,
						TextTruncate = Enum.TextTruncate.AtEnd,
						Text = function()
							return string.upper(name())
						end,
						TextTransparency = mix,
						Visible = function()
							return mix() < 1
						end,
					}),
					Lettered.Words({
						Text = function()
							return string.upper(name())
						end,
						Size = Boss.NAME_SIZE,
						Color = function()
							if treasure() and not boss.Escaped() then return accent() end
							return if isFallen() then DEFEATED_NAME else accent()
						end,
						TextTransparency = function()
							return 1 - mix()
						end,
						TextXAlignment = Enum.TextXAlignment.Left,
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromScale(0, 0.5),
						Visible = function()
							return mix() > 0
						end,
					}),
				}),
			}),
			-- The boss's share, at the right end of the name's row or inside the bar's, its right edge held: counts up with
			-- the arrival, lettered in the bar's colour, and slams in white as a segment goes.
			Lettered.Words({
				Name = "Percent",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = function()
					local m = mix()
					local stripX = size().X - Layout.ROW_RIGHT
					local stripY = Layout.TAG.Y + Layout.NAME_SIZE / 2
					local x = Boss.BAR.X + Boss.BAR_SIZE.X - Layout.PERCENT_IN_BAR
					local y = Boss.BAR.Y + Boss.BAR_SIZE.Y / 2
					return UDim2.fromOffset(math.round(Lerp(stripX, x, m)), math.round(Lerp(stripY, y, m)))
				end,
				TextXAlignment = Enum.TextXAlignment.Right,
				Size = Boss.PERCENT_TEXT,
				ZIndex = 5,
				TextTransparency = function()
					if isShielded() then return 1 end
					return 1 - math.clamp((mix() - 0.5) * 2, 0, 1)
				end,
				Color = accent,
				Clock = state.Now,
				SlamAt = boss.BrokeAt,
				Text = function()
					-- The chase can dip a hair under nothing as the last blow lands.
					return string.format("%.1f%%", 100 * math.max(fill(), 0))
				end,
			}),
			guardMarks(boss, isShielded),
			digClock(state, treasureParts),
			bar(state, look, barExtras),
			shares(state, mix, treasure),
			drops,
			lootCut(state, treasureParts),
			-- The way full: the whole strip struck white, and a ring off it. A boss on its way charges it white. (A fall
			-- comes with no panel to strike: the bar takes its ring.)
			create("Frame")({
				Name = "Struck",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 9,
				BackgroundTransparency = function()
					return 1 - math.max(0.6 * full(), 0.5 * charge())
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			ring(function()
				return if isComing() then Progress(state.Now(), boss.FullAt(), Timing.RING) else 1
			end, FALL_REACH, Palette.Pink, 0),
		}),
	})
	return window, lowered, bottom, reach
end

return BossBar
