--!nonstrict
-- The week's seven day cards (UIMatt.md, Daily Rewards): six of Gems in his grid and the big day 7 card on the right,
-- each claimed (the CLAIMED slab over a dimmed gem), today's (green, ringed in white, CLAIM NOW) or still to come. The
-- day is on a plate across the card's top, in the card's own colour, as every card's name is on its plate (ItemCard).
--
-- A claim plays on today's card in beats: it winds up while the server is asked (squeezed in, the gem rattling), lets
-- go on the answer (a flash of its own shape, one ring, the gem bursting into the Gems that fly to the pill, GemPayout),
-- then the CLAIMED slab slams down (its own flash and ring) and the card settles into claimed: the colour drains back to
-- the day's own, the ring goes, CLAIM NOW's slab gives way to GEMS. A day with a top prize (a gun, a piece, a ride:
-- DailyRewardsCore.TopOf) keeps its pack, the prize revealed out of it first.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Stamp = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Stamp)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local WeaponParts = require(script.Parent.Parent.WeaponsController.Parts)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local WEEK = DailyRewardsCore.WEEK

-- His drawn rects in px at 1080: the cards' corners on the screen, then each piece from its card's top left.
local Layout = table.freeze({
	-- 7 px narrower and 38 shorter than his, 23 apart across (27 before day 7) and 22 down: a card under the hand grows
	-- its brackets 15 px out (day 7's 19), and at his 18 they crossed the next card's. Shorter so the page starts under
	-- Roblox's top bar on a phone (DailyController's Shell) and still ends over EXIT.
	CARD = Vector2.new(249, 210),
	CARD_XS = { 350, 622, 894 },
	CARD_YS = { 370, 602 },
	PRIZE = Vector2.new(1170, 370),
	PRIZE_SIZE = Vector2.new(400, 442),
	-- The room round a card inside the group that fades it, for its glow, brackets and pop (a CanvasGroup clips): the
	-- glow reaches about 34 px, and a pop grows a card up to 21 more.
	MARGIN = 56,
	-- The day's plate across the top of the face, which stands inside the card's rim and edge.
	CARD_EDGE = 4,
	BAND = 43,
	PRIZE_BAND = 52,
	BRACKET_LENGTH = 20,
	DAY_TEXT = 24,
	PRIZE_DAY_TEXT = 31,
	-- The day's picture's middle, and each picture's longer side by its place in the week (PICTURES): the climb in
	-- Gems is a climb in size, each kept inside 76 px of height between the plate and the value.
	GEM = Vector2.new(124.5, 88),
	GEM_GLYPHS = { 72, 92, 76, 100, 96, 78 },
	-- What comes with a day's Gems stands beside them, by how many things it is: where the Gems' middle and each
	-- thing's stand from the card's, and its longer side by kind.
	BESIDE = table.freeze({
		table.freeze({ Vector2.new(-50, 0), Vector2.new(50, 0) }),
		table.freeze({ Vector2.new(-62, 0), Vector2.new(20, 0), Vector2.new(76, 6) }),
	}),
	EXTRA_GLYPHS = table.freeze({ Snacks = 76, Spins = 74, Brews = 74, Shards = 56 } :: { [string]: number }),
	-- A small card's gun: its pack (PACKS) and its name, day 7's ribbon a little smaller across its corner.
	SMALL_PACK = Vector2.new(124.5, 88),
	SMALL_PACK_SIDE = 156,
	SMALL_NAME_TOP = 126,
	SMALL_NAME = 28,
	SMALL_PERMANENT_ALONG = 91,
	SMALL_PERMANENT_THICKNESS = 22,
	SMALL_PERMANENT_TEXT = 17,
	-- The still sunburst and the soft light behind it, centred on the picture, inside the face under the plate.
	RAYS = 300,
	RAYS_GLOW = 150,
	-- The number's comma hangs under its digits, and ends over CLAIM NOW.
	VALUE_TOP = 122,
	VALUE_TEXT = 36,
	-- Both tags are centred on this line, 16 px over the card's foot as his were.
	TAG_MIDDLE = 182,
	-- Where the CLAIMED stamp (UI/Stamp) lands.
	STAMP = Vector2.new(124.5, 112),
	-- The day 7 card: the disc and the gun on it, the PERMANENT ribbon across its corner, the name and the rarity tag
	-- under it, the slab.
	DISC = Vector2.new(200, 232),
	DISC_RADIUS = 150,
	DISC_LINE = 2,
	-- The art behind the prize when it is not his disc, where its floor is below the disc's middle, and the card's
	-- edge it is clipped inside.
	PRIZE_SHOWCASE = 600,
	PRIZE_FLOOR = 110,
	PRIZE_EDGE = 3,
	-- Day 7's pack (PACKS): its middle and side. The rocket's tip stays clear of PERMANENT.
	PACK = Vector2.new(190, 189),
	PACK_SIDE = 268,
	PRIZE_GEM_GLYPH = 210,
	-- What comes with a day 7's Gems, in front of them.
	PRIZE_EXTRA = Vector2.new(292, 248),
	PRIZE_EXTRA_GLYPH = 116,
	-- What comes with day 7's gun, told under its name.
	EXTRAS_MIDDLE = 374,
	EXTRAS_TEXT = 22,
	-- How far a day 7's Gems and a gun's name are lifted for what stands under them.
	EXTRAS_LIFT = 14,
	-- A day 7's number of Gems: its comma hangs under the digits, and must end over CLAIM NOW.
	PRIZE_NUMBER = 64,
	PRIZE_NUMBER_TOP = 310,
	-- As far into the corner as its word lets it, the band ending just past the word: off the picture, and DAY n in the
	-- plate's middle (the user, 2026-12-29).
	PERMANENT_ALONG = 112,
	PERMANENT_THICKNESS = 32,
	PERMANENT_TEXT = 20,
	NAME_TOP = 316,
	-- A long name is held by the width; a short one (SCYTHE) by this height, clear of what comes with it under it.
	NAME_SIZE = Vector2.new(340, 48),
	RARITY_TOP = 398,
	RARITY_HEIGHT = 32,
	RARITY_TEXT = 20,
	RARITY_PAD = 14,
	PRIZE_TAG_MIDDLE = 414,
	PRIZE_STAMP = Vector2.new(200, 256),
	PRIZE_STAMP_SCALE = 1.35,
	PRIZE_GEMS_TEXT = 24,
	PRIZE_STAMP_ROOM = 160,
})

-- The day's own colour (his: the small days gold, the big two pink, the gun violet), by its place in the week.
local ACCENTS = table.freeze({
	Palette.Gold,
	Palette.Gold,
	Palette.Gold,
	Palette.Gold,
	Palette.Pink,
	Palette.Pink,
	Palette.Violet,
})
-- What a day pays, drawn: one gem on day 1 to a chest on day 6, and the vault on a day 7 of Gems. Every week climbs the
-- same (DailyRewardsCore), so the picture goes by the day's place in the week.
local PICTURES = table.freeze({
	EIcons.Gem,
	EIcons.GemTrio,
	EIcons.GemPouch,
	EIcons.GemPile,
	EIcons.GemHeap,
	EIcons.GemChest,
	EIcons.GemVault,
})
-- A top prize's day in one picture, all it gives in one heap, by the prize's Name, and the same heap without it, on show
-- while it is out being revealed (Assets/ui/rendered/bundles/daily.py, which prints the rest). As shares of the
-- picture's side, from its middle: where the prize lies, how big its own Icon lies over it and how far it climbs
-- (degrees; a piece's and a ride's own pictures are worn, so they stand level), and where the Gems are heaped.
type TPack = { Whole: string, Open: string, PrizeAt: Vector2, PrizeSide: number, PrizeClimb: number, GemsAt: Vector2 }
local PACKS: { [string]: TPack } = table.freeze({
	["Pump Shotgun"] = {
		Whole = EIcons.DailyPack2,
		Open = EIcons.DailyPack2Open,
		PrizeAt = Vector2.new(-0.105, 0.03),
		PrizeSide = 0.835,
		PrizeClimb = 10.4,
		GemsAt = Vector2.new(0.12, 0.19),
	},
	["Rocket Launcher"] = {
		Whole = EIcons.DailyPack,
		Open = EIcons.DailyPackOpen,
		PrizeAt = Vector2.new(-0.003, -0.108),
		PrizeSide = 1.123,
		PrizeClimb = 35.6,
		GemsAt = Vector2.new(-0.16, 0.24),
	},
	["War Horn"] = {
		Whole = EIcons.DailyPack14,
		Open = EIcons.DailyPack14Open,
		PrizeAt = Vector2.new(0.031, -0.014),
		PrizeSide = 0.93,
		PrizeClimb = 0,
		GemsAt = Vector2.new(-0.18, 0.27),
	},
	["Mine Cart"] = {
		Whole = EIcons.DailyPack21,
		Open = EIcons.DailyPack21Open,
		PrizeAt = Vector2.new(0.06, 0.026),
		PrizeSide = 0.87,
		PrizeClimb = 0,
		GemsAt = Vector2.new(-0.16, 0.27),
	},
	Scythe = {
		Whole = EIcons.DailyPack28,
		Open = EIcons.DailyPack28Open,
		PrizeAt = Vector2.new(0.127, -0.006),
		PrizeSide = 1.224,
		PrizeClimb = 12.5,
		GemsAt = Vector2.new(-0.12, 0.2),
	},
})
for day in DailyRewardsCore.REWARDS do
	local top = DailyRewardsCore.TopOf(day)
	if top and not PACKS[top.Name] then warn(`[DailyRewards] day {day}'s {top.Name} has no picture (PACKS)`) end
end
-- What a top prize's rarity tag calls it, by its Kind.
local KIND_TAGS: { [string]: string } = table.freeze({
	Gun = Translate.Mark("{rarity} WEAPON"),
	Equipment = Translate.Mark("{rarity} EQUIPMENT"),
	Cosmetic = Translate.Mark("{rarity} COSMETIC"),
})
-- The sunburst's and its light's strength, in the card's colour; a claimed day keeps CLAIMED_ART's share less.
local RAYS_ALPHA = 0.3
local RAYS_GLOW_ALPHA = 0.45
-- His claimed gem: the glyph, dimmed into the face.
local CLAIMED_GEM = 0.72
local CLAIMED_VALUE = 0.7
local DISC_FILL = 0.9
local DISC_LINE = 0.45
-- How much of the art behind the prize goes once the day is claimed.
local CLAIMED_ART = 0.65

local Timing = table.freeze({
	-- The cards are dealt as one diagonal wave from the grid's top left (`cardState`); each grows onto its place as every
	-- screen's cards do (ScreenMotion), the light crosses it as it lands and its number runs up.
	DEAL = ScreenMotion.Timing.DEAL,
	SHEEN_DELAY = ScreenMotion.Timing.DEAL - ScreenMotion.Timing.SHEEN_LEAD,
	SHEEN = ScreenMotion.Timing.SHEEN,
	COUNT_DELAY = 0,
	COUNT = ScreenMotion.Timing.COUNT,
	-- A week switched: each card leaves the way the week went and the new one comes in from the other side.
	WEEK = 0.4,
	WEEK_STAGGER = 0.035,
	WEEK_SLIDE = 70,
	-- The claim, from the moment it lets go (the controller's ClaimedAt). The wind-up squeezes the card this much.
	WIND_UP = 0.14,
	SQUASH = 0.05,
	RELEASE = 0.1,
	POP = 0.12,
	-- Day 7 is the week's big one, so its thump is harder.
	PRIZE_POP = 0.17,
	POP_SECONDS = 0.5,
	FLASH = 0.24,
	-- In px each side, not a share: on day 7's big card a share runs out past the panel.
	FLASH_GROW = 36,
	FLASH_PEAK = 0.7,
	RING = 0.5,
	RING_REACH = 70,
	RING_LINE = 3,
	BURST = 0.14,
	BURST_GROW = 0.6,
	RATTLE = 2,
	STAMP_DELAY = 0.3,
	STAMP = Stamp.Timing.FALL,
	SETTLE = 0.32,
	JOLT = 6,
	JOLT_SECONDS = 0.18,
	-- Held after its last beat, to be taken in.
	HOLD = 1,
	REFUSE = 0.42,
	REFUSE_SHAKE = 10,
	-- CLAIM NOW's slab gives way to GEMS as the card settles: it shrinks away over the first share of the settle, the
	-- word comes up over the rest.
	CLAIM_GONE = 0.55,
	GEMS_FROM = 0.4,
	-- PERMANENT slaps in once its card is this far faded in.
	RIBBON_SHOWN = 0.35,
	-- Today's card calls while it waits, in light only (nothing on a control moves at rest): its glow is lit, and the
	-- light crosses it each time the controller calls (CallAt).
	CALL_GLOW = 0.28,
	CALL_SHEEN = 0.65,
	-- Today's card pings once it is in place (the screen opening, or midnight while it is up): a light flash, a small
	-- thump and a green ring.
	PING_POP = 0.04,
	PING_POP_SECONDS = 0.25,
	PING_FLASH = 0.22,
	PING_FLASH_PEAK = 0.35,
	PING_RING = 0.45,
	-- A focused card's second ping, after its first.
	FOCUS_AGAIN = 1.1,
	PING_REACH = 40,
	-- Tomorrow's card winks once a claim has settled (after the week has turned, when the claim ended one): the light
	-- crosses it and it nods.
	WINK_DELAY = 0.9,
	WINK_AFTER_TURN = 0.75,
	WINK = 0.6,
	WINK_POP = 0.03,
	GLOW = 0.7,
	GLOW_LIT = 0.35,
})

local Cards = {}

-- What a day is drawn as and in, by its place in the week, for whoever shows the streak elsewhere (WELCOME BACK).
Cards.PICTURES = PICTURES
Cards.ACCENTS = ACCENTS

-- The controller times these: the least the wind-up shows, however fast the answer comes (a release with no wind-up
-- is a pop), and how long a call's light takes to cross today's card.
Cards.WIND_UP_SECONDS = Timing.WIND_UP
Cards.CALL_SECONDS = Timing.CALL_SHEEN
-- When a claim's stamp lands, from its let-go: what the controller times the stamp's sound on.
Cards.IMPACT_SECONDS = Timing.STAMP_DELAY + Timing.STAMP
-- How long every beat of a claim takes, so the controller keeps the clock ticking for it.
Cards.CLAIM_SECONDS = Timing.STAMP_DELAY + Timing.STAMP + Timing.SETTLE + Timing.HOLD
-- When a week's last day claimed turns the screen to the next week, from its let-go: once the card has settled.
Cards.TURN_SECONDS = Timing.STAMP_DELAY + Timing.STAMP + Timing.SETTLE + 0.5
-- Tomorrow's card has winked this long after a week has turned.
Cards.WINK_AFTER_TURN_SECONDS = Timing.WINK_AFTER_TURN + Timing.WINK

-- ============================== A card's state ==============================

-- What one card shows and where each of its gestures stands, as sources. Every builder below reads from this.
type TCard = {
	Slot: number,
	IsPrize: boolean,
	Size: Vector2,
	Corner: Vector2,
	DealDelay: number,
	Hand: Hand.TReaction,
	-- The day it shows (the old week's until the card is out of sight in a week switch), and that day's reward.
	Day: () -> number,
	Reward: () -> DailyRewardsCore.TReward,
	-- "Claimed", "Claimable" or "Future".
	Status: () -> string,
	IsClaimable: () -> boolean,
	-- The claim being shown is this card's; today's card waiting, untouched.
	IsOwnClaim: () -> boolean,
	IsCalling: () -> boolean,
	-- 0 to 1 of a beat `delay` after the claim let go, `seconds` long: 1 on every card but the one claiming.
	ClaimShare: (delay: number, seconds: number) -> number,
	SinceRelease: () -> number,
	Charge: () -> number,
	-- 0 to 1 as the card settles into claimed after its stamp; 1 for any card claimed before.
	Settled: () -> number,
	-- How green it is (today's, until its stamp has landed), and its colour then.
	Greenness: () -> number,
	Accent: () -> Color3,
	-- 0: CLAIM NOW, 1: his GEMS tag.
	ToGems: () -> number,
	-- 0 to 1 of today's ping, `seconds` long.
	Pinged: (seconds: number) -> number,
	-- The top prize it gives (nil when it pays Gems instead), and whether it pays Gems.
	Top: () -> DailyRewardsCore.TTop?,
	IsGems: () -> boolean,
	Offset: () -> Vector2,
	Fade: () -> number,
	-- Its fade as the day it shows comes in, leaving out the card going (the old week's in a switch, the screen shutting).
	Coming: () -> number,
	Scale: () -> number,
	Sheen: () -> number,
	Counted: () -> number,
}

-- How long after the page comes in the card at `slot` is dealt.
local function dealDelayOf(slot: number): number
	-- One wave down the grid from its top left (ScreenMotion.Deal): three days a row, the week's prize a column of its
	-- own at the right.
	return if slot == WEEK
		then ScreenMotion.Deal(0, 1, 4)
		else ScreenMotion.Deal(0, (slot - 1) // 3 + 1, (slot - 1) % 3 + 1)
end

-- How long after the page comes in the card at `slot` pings, when it is today's.
function Cards.PingAfter(slot: number): number
	return dealDelayOf(slot) + Timing.DEAL
end

local function cardState(state: Types.TDailyState, elapsed: () -> number, shown: () -> number, slot: number): TCard
	local isPrize = slot == WEEK
	local dealDelay = dealDelayOf(slot)
	local restAccent = ACCENTS[slot]

	local stagger = Timing.WEEK_STAGGER * (slot - 1)
	-- Plain, not a derive: vide updates a batch's derives in the order its sources were written, so a week picked (Week,
	-- then WeekAt) had `day` read a cached switch not yet updated, show the new week for one pass and rebuild day 7's
	-- ribbon, which slapped in again on the old card.
	local function switched(): number
		return Progress(state.Now(), state.WeekAt(), Timing.WEEK, stagger)
	end
	local day = derive(function(): number
		local week = if switched() < 0.5 then state.WeekFrom() else state.Week()
		return (week - 1) * WEEK + slot
	end)
	local status = derive(function(): string
		local current, shownDay = state.Day(), day()
		if shownDay < current then return "Claimed" end
		if shownDay > current then return "Future" end
		return if state.IsClaimable() then "Claimable" else "Claimed"
	end)
	local isClaimable = derive(function(): boolean
		return status() == "Claimable"
	end)
	local isOwnClaim = derive(function(): boolean
		return state.ClaimedDay() == day() and status() == "Claimed"
	end)
	-- Held at the claim's end, so the clock ticking for a later gesture works none of it out again.
	local sinceRelease = derive(function(): number
		if not isOwnClaim() then return math.huge end
		return math.min(state.Now() - state.ClaimedAt(), Cards.CLAIM_SECONDS)
	end)
	local function claimShare(delay: number, seconds: number): number
		return math.clamp((sinceRelease() - delay) / seconds, 0, 1)
	end

	-- The wind-up while the server is asked, held until the reward lets go.
	local charge = derive(function(): number
		local isWinding = (isClaimable() and state.IsPending()) or (isOwnClaim() and sinceRelease() < 0)
		if not isWinding then return 0 end
		return Motion.Out(Progress(state.Now(), state.PressedAt(), Timing.WIND_UP))
	end)
	local settled = derive(function(): number
		if status() ~= "Claimed" then return 0 end
		return Motion.Out(claimShare(Cards.IMPACT_SECONDS, Timing.SETTLE))
	end)
	local greenness = derive(function(): number
		if isClaimable() then return 1 end
		if isOwnClaim() then return 1 - settled() end
		return 0
	end)
	local toGems = derive(function(): number
		if isClaimable() then return 0 end
		if isOwnClaim() then return settled() end
		return 1
	end)

	-- Today's ping, once its card is in place: only today's card reads the clock for it, and only until it is over. A
	-- card the page was sent to (FocusDay: a gun's day, from the weapons screen) pings too, and again FOCUS_AGAIN later,
	-- so the eye finds it.
	local sincePing = derive(function(): number
		local isFocus = state.FocusDay() == day()
		if not isClaimable() and not isFocus then return math.huge end
		local at = math.max(state.ReadyAt(), state.ToggledAt() + dealDelay + Timing.DEAL)
		local since = state.Now() - at
		if isFocus and since >= Timing.FOCUS_AGAIN then
			since -= Timing.FOCUS_AGAIN
		end
		return math.min(since, Timing.PING_RING)
	end)
	local function pinged(seconds: number): number
		return math.clamp(sincePing() / seconds, 0, 1)
	end
	-- Tomorrow's wink, once a claim has settled (after the week has turned, when the claim ended one).
	local wink = derive(function(): number
		local claimed = state.ClaimedDay()
		if claimed == 0 or day() ~= claimed + 1 or status() ~= "Future" then return 1 end
		local delay = if claimed % WEEK == 0 then Cards.TURN_SECONDS + Timing.WINK_AFTER_TURN else Timing.WINK_DELAY
		return Progress(state.Now(), state.ClaimedAt() + delay, Timing.WINK)
	end)

	local squash = derive(function(): number
		local wound = charge()
		if wound > 0 then return Timing.SQUASH * wound end
		return Timing.SQUASH * (1 - Motion.Out(claimShare(0, Timing.RELEASE)))
	end)
	local pop = derive(function(): number
		local thump = if isPrize then Timing.PRIZE_POP else Timing.POP
		return thump * Motion.Swing(claimShare(0, Timing.POP_SECONDS))
			+ Timing.PING_POP * Motion.Bump(pinged(Timing.PING_POP_SECONDS))
			+ Timing.WINK_POP * Motion.Bump(wink())
	end)
	-- Operate, though a card is taken: a Take card this big grew 8 px a side under the hand (12 on day 7) and crossed the
	-- next card's brackets 18 px off.
	local hand = Hand.React("Operate", isClaimable)

	-- Its growth onto its place as the screen opens; whole while it shuts, when it leaves with the panel.
	local grown = derive(function(): number
		return ScreenMotion.Arrived(state.IsOpen(), elapsed(), dealDelay, Timing.DEAL)
	end)
	-- The week switch, a refusal and the stamp's jolt, as one offset.
	local offset = derive(function(): Vector2
		local x, y = 0, 0
		local w = switched()
		if w > 0 and w < 1 then
			local direction = if state.Week() > state.WeekFrom() then 1 else -1
			x -= if w < 0.5
				then direction * Timing.WEEK_SLIDE * Motion.Accelerate(w * 2)
				else -direction * Timing.WEEK_SLIDE * (1 - Motion.Decelerate(w * 2 - 1))
		end
		if state.Refused() == day() then
			local at = state.RefusedAt()
			x += Timing.REFUSE_SHAKE * Motion.Shake(Progress(state.Now(), at, Timing.REFUSE), at)
		end
		y += Timing.JOLT * Motion.Bump(claimShare(Cards.IMPACT_SECONDS, Timing.JOLT_SECONDS))
		return Vector2.new(math.round(x), math.round(y))
	end)
	-- It fades in on the clock as it grows, `since` the screen opened, so nothing on it shows as specks before it has a
	-- size.
	local function dealt(since: number): number
		return 1 - Motion.Out(Progress(since, dealDelay, Parts.Timing.PIECE_FADE))
	end
	-- Out and back in as the week switches.
	local function switching(w: number): number
		return if w > 0 and w < 1 then 1 - math.abs(2 * w - 1) else 0
	end
	local fade = derive(function(): number
		if not state.IsOpen() then return 1 - shown() end
		return math.max(dealt(elapsed()), switching(switched()))
	end)
	-- A gun day's ribbon waits on it: shut, 0 until the screen is out of sight, so the ribbon goes with the card. Off the
	-- sources, as `switched` is: opening writes IsOpen before ToggledAt, and a cached `elapsed` read in between
	-- flipped the ribbon on and off.
	local function coming(): number
		local since = state.Now() - state.ToggledAt()
		if not state.IsOpen() then return if since < ScreenMotion.Timing.OUT then 0 else 1 end
		local opened = dealt(since)
		local w = switched()
		return if w < 0.5 then opened else math.max(opened, switching(w))
	end

	local isCalling = derive(function(): boolean
		return isClaimable() and not state.IsPending()
	end)
	local landed = Parts.Since(state, elapsed, dealDelay + Timing.SHEEN_DELAY, Timing.SHEEN)
	-- The light crossing it: as it is dealt in, as tomorrow's wink, and each time today's card is called.
	local sheen = Hand.Sheen(hand, function(): number
		local light = landed()
		if light < 1 then return light end
		local winked = wink()
		if winked > 0 and winked < 1 then return winked end
		if not isCalling() then return 1 end
		return Progress(state.Now(), state.CallAt(), Timing.CALL_SHEEN)
	end)

	-- What it pays is Gems: no top prize that day, or one owned already.
	local isGems = derive(function(): boolean
		if not DailyRewardsCore.TopOf(day()) then return true end
		if isOwnClaim() then return state.ClaimedTop() == 0 end
		return status() ~= "Claimed" and state.OwnedPrizes()[day()] == true
	end)
	local top = derive(function(): DailyRewardsCore.TTop?
		return if isGems() then nil else DailyRewardsCore.TopOf(day())
	end)

	return {
		Slot = slot,
		IsPrize = isPrize,
		Size = if isPrize then Layout.PRIZE_SIZE else Layout.CARD,
		Corner = if isPrize
			then Layout.PRIZE
			else Vector2.new(Layout.CARD_XS[(slot - 1) % 3 + 1], Layout.CARD_YS[(slot - 1) // 3 + 1]),
		DealDelay = dealDelay,
		Hand = hand,
		Day = day,
		Reward = derive(function(): DailyRewardsCore.TReward
			return DailyRewardsCore.REWARDS[day()]
		end),
		Status = status,
		IsClaimable = isClaimable,
		IsOwnClaim = isOwnClaim,
		IsCalling = isCalling,
		ClaimShare = claimShare,
		SinceRelease = sinceRelease,
		Charge = charge,
		Settled = settled,
		Greenness = greenness,
		Accent = derive(function(): Color3
			-- A top prize's day is day 7's violet, wherever it stands in the week.
			return (if top() then Palette.Violet else restAccent):Lerp(Palette.Green, greenness())
		end),
		ToGems = toGems,
		Pinged = pinged,
		Top = top,
		IsGems = isGems,
		Offset = offset,
		Fade = fade,
		Coming = coming,
		Scale = function(): number
			return grown() * hand.Scale() * (1 - squash() + pop())
		end,
		Sheen = sheen,
		Counted = Parts.Since(state, elapsed, dealDelay + Timing.COUNT_DELAY, Timing.COUNT),
	}
end

-- ============================== The pieces ==============================

-- How many things come on top of a small card's Gems, drawn beside them: by its place in the week, as every week gives
-- the same kinds; and the picture of one of them. The second reads a source.
local function extraCount(card: TCard): number
	return #DailyRewardsCore.ExtrasOf(card.Slot)
end
local function extraPicture(card: TCard, order: number): string
	local prize = DailyRewardsCore.ExtrasOf(card.Day())[order]
	return if prize then PrizeParts.PictureOf(prize) else EIcons.BoxSnack
end

-- What comes with a day's top prize, told in a line under its name: its Gems and all on top (they are in its picture). Reads
-- a source.
local function extrasLine(card: TCard): string
	local told = {}
	for index, prize in DailyRewardsCore.REWARDS[card.Day()] do
		-- The first is the prize itself.
		if index > 1 then table.insert(told, `+{PrizeParts.TitleOf(prize)}`) end
	end
	return table.concat(told, "   ")
end

-- The word under what a day gives: what comes with its top prize or on top of its Gems, else GEMS; and its colour.
-- Each reads a source.
local function underWord(card: TCard): string
	if card.Top() then return extrasLine(card) end
	local told = {}
	for _, prize in DailyRewardsCore.ExtrasOf(card.Day()) do
		table.insert(told, `+{PrizeParts.TitleOf(prize, not card.IsPrize)}`)
	end
	return if #told > 0 then table.concat(told, "  ") else Translate.T("GEMS")
end
local function underColor(card: TCard): Color3
	return if #DailyRewardsCore.ExtrasOf(card.Day()) > 0 then Palette.Gold else Parts.GEM_BLUE
end

-- `Longest`: px, its longer side. `IsShown`: always, unless given.
type TPicture =
	{ Name: string, Picture: string | () -> string, At: Vector2, Longest: number, IsShown: (() -> boolean)? }

-- A picture of what the day gives: it rattles in the wind-up, bursts (the gem into the flying Gems) as the claim lets
-- go, and comes back dimmed once the stamp has landed.
local function prizePicture(state: Types.TDailyState, card: TCard, spec: TPicture): ImageLabel
	local at = spec.At
	local claimShare = card.ClaimShare

	return Components.Picture(spec.Picture, {
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local wound = card.Charge()
			if wound == 0 then return UDim2.fromOffset(at.X, at.Y) end
			local now = state.Now()
			return UDim2.fromOffset(
				at.X + Timing.RATTLE * wound * math.sin(now * 85),
				at.Y + Timing.RATTLE * wound * math.cos(now * 97)
			)
		end,
		Size = Components.PictureBox(spec.Longest),
		Visible = spec.IsShown,
		ImageTransparency = function()
			if card.Status() ~= "Claimed" then return 0 end
			if not card.IsOwnClaim() then return CLAIMED_GEM end
			local burst = claimShare(0, Timing.BURST)
			if burst < 1 or card.SinceRelease() < Cards.IMPACT_SECONDS then return burst end
			return 1 - (1 - CLAIMED_GEM) * card.Settled()
		end,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				-- Only while it bursts: once it is gone it comes back at its own size.
				local burst = claimShare(0, Timing.BURST)
				return if burst < 1 then 1 + Timing.BURST_GROW * Motion.Out(burst) else 1
			end,
		}),
	})
end

-- The day's gem, which its Gems fly out of.
local function gem(state: Types.TDailyState, card: TCard): ImageLabel
	local beside = Layout.BESIDE[extraCount(card)]
	local at = if beside then Layout.GEM + beside[1] else Layout.GEM
	return prizePicture(state, card, {
		Name = "Gem",
		Picture = PICTURES[card.Slot],
		At = if card.IsPrize then Layout.DISC - Vector2.new(0, Layout.EXTRAS_LIFT) else at,
		Longest = if card.IsPrize then Layout.PRIZE_GEM_GLYPH else Layout.GEM_GLYPHS[card.Slot],
		IsShown = card.IsGems,
	})
end

-- How far a claimed day's words are dimmed into its face (none until its slab has landed). Reads sources.
local function claimedDim(card: TCard): number
	return if card.Status() == "Claimed" then CLAIMED_VALUE * card.Settled() else 0
end

-- CLAIM NOW, a green slab centred on `middleY`, giving way as the claim settles: on a small card to the GEMS word under
-- the value (to the snack's where one comes with them: the number is in the gem's blue, by its picture), on day 7
-- (`isPrize`) to the rarity tag under it.
local function claimTag(card: TCard, middleY: number, isPrize: boolean): { Instance }
	local toGems = card.ToGems
	local gone = derive(function(): number
		return Motion.Accelerate(math.clamp(toGems() / Timing.CLAIM_GONE, 0, 1))
	end)

	local slab = Components.Slab({ Kind = "Go" }, {
		Name = "Claim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(card.Size.X / 2, middleY),
		Size = UDim2.fromOffset(Parts.CLAIM_SLAB.X, Parts.CLAIM_SLAB.Y),
		Visible = function()
			return gone() < 1
		end,
		ZIndex = 5,
		create("UIScale")({
			Scale = function()
				return 1 - gone()
			end,
		}),
		Lettered.Words({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = Parts.CLAIM_TEXT,
			Color = Components.SlabColor("Go"),
			Text = "CLAIM NOW",
			MaxWidth = Parts.CLAIM_SLAB.X - 12,
			ZIndex = 4,
		}),
	})
	if isPrize then return { slab } end

	-- The word comes up as the slab goes: faded in, growing onto its size.
	local shown = derive(function(): number
		return Motion.Out(math.clamp((toGems() - Timing.GEMS_FROM) / (1 - Timing.GEMS_FROM), 0, 1))
	end)
	return {
		slab,
		Parts.GemsWord({
			IsVerbatim = true,
			Text = function(): string
				return underWord(card)
			end,
			Color = function(): Color3
				return underColor(card)
			end,
			MaxWidth = card.Size.X - 20,
			Position = UDim2.fromOffset(card.Size.X / 2, middleY),
			-- Dimmed with the value once the day is claimed.
			TextTransparency = function()
				return 1 - shown() * (1 - claimedDim(card))
			end,
			Visible = function()
				return shown() > 0
			end,
			create("UIScale")({
				Scale = function()
					return 0.7 + 0.3 * shown()
				end,
			}),
		}),
	}
end

-- The CLAIMED slab on a claimed card: it slams down onto the card, shrinking into place, as the claim lands, flashes
-- white in its own shape and throws one ring. Day 7's stands over its gun among the effects, which stands over the
-- card's whole group, so it fades in a group of its own with the card.
local function claimedStamp(card: TCard): Instance
	local fall = derive(function(): number
		if card.Status() ~= "Claimed" then return 0 end
		return card.ClaimShare(Timing.STAMP_DELAY, Timing.STAMP)
	end)
	-- 0 to 1 from the slab landing, for its strike: 1 on every card but the one just claimed.
	local struck = function(seconds: number): number
		return card.ClaimShare(Cards.IMPACT_SECONDS, seconds)
	end
	local at = if card.IsPrize then Layout.PRIZE_STAMP else Layout.STAMP
	local size = if card.IsPrize then Layout.PRIZE_STAMP_SCALE else 1
	-- Day 7's group reaches past the card by this much each side, for the slab's fall from twice its size.
	local room = if card.IsPrize then Layout.PRIZE_STAMP_ROOM else 0

	local slab = Stamp.Build({
		Text = "CLAIMED",
		Fall = fall,
		Struck = struck,
		Scale = size,
	}, {
		Position = UDim2.fromOffset(at.X + room, at.Y + room),
	})
	if not card.IsPrize then return slab end

	return create("CanvasGroup")({
		Name = "StampGroup",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.new(1, 2 * room, 1, 2 * room),
		BackgroundTransparency = 1,
		GroupTransparency = card.Fade,
		ZIndex = 8,
		slab,
	})
end

-- The still sunburst behind a Gems day's picture, in the card's colour (green while it is today's), with a soft light
-- under the picture; dimmed once the day is claimed. Still, so a waiting screen redraws nothing for it. Clipped to the
-- face under the plate.
local function rays(card: TCard): Frame
	local inset = Vector2.new(Layout.CARD_EDGE, Layout.BAND + Layout.CARD_EDGE)
	local middle = UDim2.fromOffset(Layout.GEM.X - inset.X, Layout.GEM.Y - inset.Y)
	local shown = derive(function(): number
		return if card.Status() == "Claimed" then 1 - CLAIMED_ART * card.Settled() else 1
	end)
	local function cell(name: string, size: number, alpha: number): ImageLabel
		local at = Icons.ShowcaseCells[name]
		return create("ImageLabel")({
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			Image = Icons.SHOWCASE,
			ImageRectOffset = at.Offset,
			ImageRectSize = at.Size,
			ImageColor3 = card.Accent,
			ImageTransparency = function()
				return 1 - alpha * shown()
			end,
		})
	end

	return create("Frame")({
		Name = "Rays",
		Position = UDim2.fromOffset(inset.X, inset.Y),
		Size = UDim2.fromOffset(Layout.CARD.X - 2 * inset.X, Layout.CARD.Y - inset.Y - Layout.CARD_EDGE),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 1,
		cell("Rays", Layout.RAYS, RAYS_ALPHA),
		cell("Glow", Layout.RAYS_GLOW, RAYS_GLOW_ALPHA),
	})
end

-- PERMANENT across a top prize's corner (Ribbon, the shop's and the index's look), once the card is dealt in: it slaps
-- in, and catches the light now and then. One a week: the old week's stays on its card as it fades out of a week switch
-- and goes with it, and the new week's slaps in as its card comes back.
local function permanent(card: TCard): any
	local ribbons: { [number]: () -> Frame } = {}
	for week = 1, DailyRewardsCore.WEEKS do
		local day = (week - 1) * WEEK + card.Slot
		if not DailyRewardsCore.TopOf(day) then continue end
		ribbons[day] = function()
			return Ribbon.Build({
				Corner = "TopRight",
				Text = "PERMANENT",
				Color = Palette.Pink,
				-- Reading `day` keeps each week's builder its own closure: one closure for every week (the same
				-- upvalues) is one component to vide.switch, which then keeps the old week's ribbon.
				IsShown = function()
					return card.Day() == day and card.Top() ~= nil and card.Coming() < Timing.RIBBON_SHOWN
				end,
				Along = if card.IsPrize then Layout.PERMANENT_ALONG else Layout.SMALL_PERMANENT_ALONG,
				Thickness = if card.IsPrize then Layout.PERMANENT_THICKNESS else Layout.SMALL_PERMANENT_THICKNESS,
				TextSize = if card.IsPrize then Layout.PERMANENT_TEXT else Layout.SMALL_PERMANENT_TEXT,
				CallOrder = 1,
				ZIndex = 6,
			})
		end
	end
	return vide.switch(card.Day)(ribbons)
end

-- A small card's top prize: its pack in the Gems' place (`pack`), its name in its rarity where the number stands, PERMANENT
-- across its corner.
local function topPieces(card: TCard, pack: Frame): { any }
	return {
		pack,
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(card.Size.X / 2, Layout.SMALL_NAME_TOP),
			Size = Layout.SMALL_NAME,
			MaxWidth = card.Size.X - 20,
			Color = function(): Color3
				local top = card.Top()
				return if top then WeaponParts.RARITIES[top.Rarity].Accent else Palette.White
			end,
			Text = function(): string
				local top = card.Top()
				return if top then string.upper(top.Name) else ""
			end,
			TextTransparency = function()
				return claimedDim(card)
			end,
			ZIndex = 4,
		}),
		permanent(card),
	}
end

-- A Gems day's number (run up as the card is dealt in, dimmed once claimed), its tag and its stamp; with `pack`, the
-- gun it gives in some week in their place.
local function gemsPieces(state: Types.TDailyState, card: TCard, pack: Frame?): { any }
	local beside = Layout.BESIDE[extraCount(card)]
	local extras = {}
	for order = 1, extraCount(card) do
		-- The kinds are the same every week, only the shards' type is not.
		local kind = DailyRewardsCore.ExtrasOf(card.Slot)[order].Kind
		extras[order] = prizePicture(state, card, {
			Name = `Extra{order}`,
			Picture = function(): string
				return extraPicture(card, order)
			end,
			At = Layout.GEM + beside[order + 1],
			Longest = Layout.EXTRA_GLYPHS[kind],
			IsShown = card.IsGems,
		})
	end
	return {
		rays(card),
		Lettered.Words({
			Name = "Value",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(card.Size.X / 2, Layout.VALUE_TOP),
			Size = Layout.VALUE_TEXT,
			Color = Parts.GEM_BLUE,
			IsVerbatim = true,
			MaxWidth = card.Size.X - 20,
			ZIndex = 4,
			Text = function()
				local gems = DailyRewardsCore.GemsOf(card.Day(), true)
				local counted = math.round(gems * Motion.Out(card.Counted()) / 5) * 5
				return Components.Commas(math.min(counted, gems))
			end,
			TextTransparency = function()
				return claimedDim(card)
			end,
			Visible = card.IsGems,
		}),
		claimTag(card, Layout.TAG_MIDDLE, false),
		claimedStamp(card),
		extras,
		if pack then topPieces(card, pack) else nil,
	}
end

-- Day 7's art when it is not his disc, in two layers: behind the prize (in the card's group) and its particles (over
-- the gun, among the effects). Each is inside the face under the band, so it is clipped to it, and dimmed once the
-- day is claimed.
local function prizeArt(state: Types.TDailyState, card: TCard): (Frame?, Frame?)
	local inset = Vector2.new(Layout.PRIZE_EDGE, Layout.PRIZE_BAND + Layout.PRIZE_EDGE)
	local at = UDim2.fromOffset(Layout.DISC.X - inset.X, Layout.DISC.Y - inset.Y)
	local showcase, showcaseFront = Showcase.Build({
		Look = Showcase.Looks.Prize,
		Diameter = Layout.PRIZE_SHOWCASE,
		Floor = Layout.PRIZE_FLOOR,
		Accent = card.Accent,
		Shown = function(): number
			local dim = if card.Status() == "Claimed" then CLAIMED_ART * card.Settled() else 0
			return (1 - card.Fade()) * (1 - dim)
		end,
		CheeredAt = function(): number
			return if card.IsOwnClaim() then state.ClaimedAt() else -math.huge
		end,
		IsActive = state.IsOpen,
	}, { Position = at }, { Position = at })
	if not showcase then return nil, nil end

	local function clipped(name: string, child: Frame?, zIndex: number): Frame
		return create("Frame")({
			Name = name,
			Position = UDim2.fromOffset(inset.X, inset.Y),
			Size = UDim2.fromOffset(
				Layout.PRIZE_SIZE.X - 2 * inset.X,
				Layout.PRIZE_SIZE.Y - inset.Y - Layout.PRIZE_EDGE
			),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = zIndex,
			child,
		})
	end

	-- The particles go over the gun, which stands over the card's group (ZIndex 2 among the effects).
	return clipped("Art", showcase, 2), clipped("ArtFront", showcaseFront, 3)
end

-- Day 7's disc, PERMANENT, the top prize's name, what comes with it and its rarity; for one owned already, the Gems
-- it pays, its snack in front of them and the word under them. `art` is the art behind the prize when it is not his
-- disc.
local function prizePieces(state: Types.TDailyState, card: TCard, art: Frame?): { Instance }
	local top = card.Top
	local rarity = derive(function()
		local current = top()
		return if current then WeaponParts.RARITIES[current.Rarity] else nil
	end)

	return {
		art,
		if Showcase.Looks.Prize ~= "Rings"
			then nil
			else create("Frame")({
				Name = "Disc",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.DISC.X, Layout.DISC.Y),
				Size = UDim2.fromOffset(2 * Layout.DISC_RADIUS, 2 * Layout.DISC_RADIUS),
				BackgroundColor3 = card.Accent,
				BackgroundTransparency = DISC_FILL,
				BorderSizePixel = 0,
				ZIndex = 3,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIStroke")({
					Color = card.Accent,
					Thickness = Layout.DISC_LINE,
					Transparency = DISC_LINE,
				}),
			}),
		permanent(card),
		Lettered.Words({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.NAME_TOP - Layout.EXTRAS_LIFT),
			Size = Layout.NAME_SIZE.Y,
			MaxWidth = Layout.NAME_SIZE.X,
			Color = function(): Color3
				local tier = rarity()
				return if tier then tier.Accent else Parts.GEM_BLUE
			end,
			Text = function()
				local current = top()
				return if current then string.upper(current.Name) else ""
			end,
			ZIndex = 6,
		}),
		Lettered.Words({
			Name = "Number",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.PRIZE_NUMBER_TOP),
			Size = Layout.PRIZE_NUMBER,
			MaxWidth = Layout.NAME_SIZE.X,
			Color = Parts.GEM_BLUE,
			IsVerbatim = true,
			Text = function()
				return Components.Commas(DailyRewardsCore.GemsOf(card.Day(), true))
			end,
			TextTransparency = function()
				return claimedDim(card)
			end,
			Visible = card.IsGems,
			ZIndex = 6,
		}),
		-- His gold tag, in the gun's own rarity.
		Components.Tag({
			Accent = function()
				local tier = rarity()
				return if tier then tier.Accent else Palette.Gold
			end,
			Text = function()
				local tier = rarity()
				local current = top()
				return Translate.F(
					KIND_TAGS[if current then current.Kind else "Gun"],
					{ rarity = Translate.T(if tier then tier.Text else "LEGENDARY") }
				)
			end,
			AutoLocalize = false,
			IsInk = function()
				local tier = rarity()
				return not tier or tier.IsInk
			end,
			Transparency = function()
				return 1 - card.ToGems()
			end,
			Height = Layout.RARITY_HEIGHT,
			TextSize = Layout.RARITY_TEXT,
			Pad = Layout.RARITY_PAD,
		}, {
			Name = "Rarity",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.RARITY_TOP),
			Visible = function()
				return top() ~= nil and card.ToGems() > 0
			end,
			ZIndex = 5,
		}),
		Parts.GemsWord({
			IsVerbatim = true,
			Text = function(): string
				return underWord(card)
			end,
			Color = function(): Color3
				return underColor(card)
			end,
			MaxWidth = Layout.NAME_SIZE.X,
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.RARITY_TOP + Layout.RARITY_HEIGHT / 2),
			TextTransparency = function()
				return 1 - card.ToGems() * (1 - claimedDim(card))
			end,
			Visible = function()
				return card.IsGems() and card.ToGems() > 0
			end,
		}, Layout.PRIZE_GEMS_TEXT),
		claimTag(card, Layout.PRIZE_TAG_MIDDLE, true),
		prizePicture(state, card, {
			Name = "Extra",
			Picture = function(): string
				return extraPicture(card, 1)
			end,
			At = Layout.PRIZE_EXTRA,
			Longest = Layout.PRIZE_EXTRA_GLYPH,
			IsShown = function(): boolean
				return card.IsGems() and #DailyRewardsCore.ExtrasOf(card.Day()) > 0
			end,
		}),
		Lettered.Words({
			Name = "Extras",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.EXTRAS_MIDDLE),
			Size = Layout.EXTRAS_TEXT,
			MaxWidth = Layout.NAME_SIZE.X,
			Color = Palette.Gold,
			IsVerbatim = true,
			Text = function(): string
				return extrasLine(card)
			end,
			Visible = function()
				return top() ~= nil
			end,
			ZIndex = 5,
		}),
	}
end

-- A top prize's pack, and where in it its Gems fly out of; the prize is gone from it while it is revealed. Day 7's stands
-- over the card's group, a small card's in it, dimmed once claimed as its Gems would be. `Render` lies over the gun as
-- its own Icon would: what weaponReveal lifts it out by, and brings it back to.
local function packPicture(state: Types.TDailyState, card: TCard): (Frame, Frame)
	local function pack(): TPack?
		local top = card.Top()
		return if top then PACKS[top.Name] else nil
	end
	local function placed(at: Vector2): UDim2
		return UDim2.fromScale(0.5 + at.X, 0.5 + at.Y)
	end
	local middle = if card.IsPrize then Layout.PACK else Layout.SMALL_PACK
	local side = if card.IsPrize then Layout.PACK_SIDE else Layout.SMALL_PACK_SIDE
	local gemsAt = create("Frame")({
		Name = "GemsAt",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function(): UDim2
			local current = pack()
			return placed(if current then current.GemsAt else Vector2.zero)
		end,
		BackgroundTransparency = 1,
	})

	return create("Frame")({
		Name = "Pack",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, middle.X - card.Size.X / 2, 0.5, middle.Y - card.Size.Y / 2),
		Size = UDim2.fromOffset(side, side),
		BackgroundTransparency = 1,
		Visible = function()
			return card.Top() ~= nil
		end,
		ZIndex = if card.IsPrize then 2 else 5,
		Components.Picture(function(): string?
			local current = pack()
			if not current then return nil end
			return if state.IsTopOut() and card.IsOwnClaim() then current.Open else current.Whole
		end, {
			Name = "Picture",
			Size = UDim2.fromScale(1, 1),
			ImageTransparency = if card.IsPrize
				then card.Fade
				else function(): number
					return if card.Status() == "Claimed" then CLAIMED_GEM * card.Settled() else 0
				end,
			ZIndex = if card.IsPrize then 1 else 5,
		}),
		create("Frame")({
			Name = "Render",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function(): UDim2
				local current = pack()
				return placed(if current then current.PrizeAt else Vector2.zero)
			end,
			Size = function(): UDim2
				local current = pack()
				local share = if current then current.PrizeSide else 1
				return UDim2.fromScale(share, share)
			end,
			Rotation = function(): number
				local current = pack()
				return if current then -current.PrizeClimb else 0
			end,
			BackgroundTransparency = 1,
		}),
		gemsAt,
	}),
		gemsAt
end

-- A light of the card's own shape: white over it, growing `grow` px each side as `share` runs 0 to 1, from
-- `peak` opaque to nothing.
local function flash(name: string, share: () -> number, grow: number, peak: number): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local px = 2 * math.round(grow * Motion.Out(share()))
			return UDim2.new(1, px, 1, px)
		end,
		BackgroundColor3 = Palette.White,
		BackgroundTransparency = function()
			return 1 - peak * (1 - share())
		end,
		BorderSizePixel = 0,
		Visible = function()
			local t = share()
			return t > 0 and t < 1
		end,
		ZIndex = 3,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
	})
end

-- One ring of the card's own shape leaving it, `reach` px as `share` runs 0 to 1, from `from` transparent.
local function ring(name: string, share: () -> number, reach: number, color: any, from: number): Frame
	return create("Frame")({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local px = 2 * math.round(reach * Motion.Out(share()))
			return UDim2.new(1, px, 1, px)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local t = share()
			return t > 0 and t < 1
		end,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
		create("UIStroke")({
			Color = color,
			Thickness = Timing.RING_LINE,
			Transparency = function()
				return from + (1 - from) * share()
			end,
			ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
		}),
	})
end

-- What is drawn over the card's group, riding it: the claim's flash and ring (in the top prize's rarity), today's
-- ping, and day 7's prize with its art's particles (`artFront`) and its CLAIMED stamp over it.
local function effects(state: Types.TDailyState, card: TCard, artFront: Frame?, packPiece: Frame?): { Instance }
	local claimShare = card.ClaimShare
	local pieces = {
		flash("Flash", function()
			return claimShare(0, Timing.FLASH)
		end, Timing.FLASH_GROW, Timing.FLASH_PEAK),
		ring(
			"Shockwave",
			function()
				return claimShare(0, Timing.RING)
			end,
			Timing.RING_REACH,
			function()
				local top = if card.IsOwnClaim() and state.ClaimedTop() ~= 0 then card.Top() else nil
				local look = if top then WeaponParts.RARITIES[top.Rarity] else nil
				return if look then look.Accent else Palette.Green
			end,
			0.15
		),
		flash("PingFlash", function()
			return card.Pinged(Timing.PING_FLASH)
		end, 0, Timing.PING_FLASH_PEAK),
		ring("PingRing", function()
			return card.Pinged(Timing.PING_RING)
		end, Timing.PING_REACH, Palette.Green, 0.2),
	}
	if card.IsPrize then
		table.insert(pieces, packPiece)
		table.insert(pieces, claimedStamp(card))
	end
	if artFront then table.insert(pieces, artFront) end

	return pieces
end

-- The card itself: his card in the day's colour with the dark band at its top, his white ring round today's (its brackets closed),
-- and what the day pays. Pressing today's claims it; pressing one still to come is turned down.
local function face(
	state: Types.TDailyState,
	actions: Types.TDailyActions,
	card: TCard,
	gemGlyph: ImageLabel,
	art: Frame?,
	pack: Frame?
)
	local hand = card.Hand
	local size = card.Size
	local greenness = card.Greenness

	return Components.Button({
		Name = "Card",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Activated = function()
			local status = card.Status()
			if status == "Claimable" then
				actions.Claim()
			elseif status == "Future" then
				actions.Refuse(card.Day())
			end
		end,
		hand.Events,
		Components.Card({
			Accent = function()
				return Parts.EdgeOf(card.Accent())
			end,
			Glow = card.Accent,
			GlowTransparency = function()
				return Timing.GLOW - Timing.GLOW_LIT * hand.Light() - (if card.IsCalling() then Timing.CALL_GLOW else 0)
			end,
			Tint = 0.27,
			Header = if card.IsPrize then Layout.PRIZE_BAND else Layout.BAND,
			Tall = card.IsPrize,
			Brackets = hand.Rise,
			BracketLength = Layout.BRACKET_LENGTH,
			BracketTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
			-- His white ring round today's card: its brackets close into it, and part again as the claim settles.
			BracketsClosed = function()
				return greenness() > 0.5
			end,
		}, {
			Name = "Face",
			-- Anchored in the middle: its UIScale (the press, the pop, the squeeze) scales about the anchor.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = card.Scale }),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(card.Sheen, 7),
			Lettered.Words({
				Name = "Day",
				AnchorPoint = Vector2.new(0.5, 0.5),
				-- In the middle of the plate, which is inside the card's rim and edge.
				Position = UDim2.fromOffset(
					size.X / 2,
					Layout.CARD_EDGE + (if card.IsPrize then Layout.PRIZE_BAND else Layout.BAND) / 2
				),
				Size = if card.IsPrize then Layout.PRIZE_DAY_TEXT else Layout.DAY_TEXT,
				Color = card.Accent,
				IsVerbatim = true,
				MaxWidth = size.X - 20,
				ZIndex = 4,
				Text = function()
					return Translate.F("DAY {day}", { day = card.Day() })
				end,
			}),
			gemGlyph,
			if card.IsPrize then prizePieces(state, card, art) else gemsPieces(state, card, pack),
		}),
	})
end

-- ============================== The week ==============================

-- The week's cards, the effects over each, each card's gem glyph by its place in the week, and a top prize's pack by
-- its place (nil until its card is built).
function Cards.Build(
	state: Types.TDailyState,
	actions: Types.TDailyActions,
	elapsed: () -> number,
	shown: () -> number
): ({ any }, { GuiObject }, (slot: number) -> Frame?)
	local packs: { [number]: Frame } = {}
	local children = table.create(WEEK)
	local glyphs = table.create(WEEK)
	local function build(slot: number): { Instance }
		local card = cardState(state, elapsed, shown, slot)
		local size = card.Size
		local gemGlyph = gem(state, card)
		glyphs[slot] = gemGlyph
		local art, artFront = nil, nil
		local hasTop = false
		for week = 1, DailyRewardsCore.WEEKS do
			hasTop = hasTop or DailyRewardsCore.TopOf((week - 1) * WEEK + slot) ~= nil
		end
		if hasTop then
			local pack, packGems = packPicture(state, card)
			packs[slot] = pack
			-- With a top prize its Gems fly out of the pack.
			vide.effect(function()
				glyphs[slot] = if card.IsGems() then gemGlyph else packGems
			end)
		end
		if card.IsPrize then
			art, artFront = prizeArt(state, card)
		end
		local topLeft = function(): UDim2
			local at = card.Corner + card.Offset()
			return UDim2.fromOffset(at.X, at.Y)
		end

		local group = create("CanvasGroup")({
			Name = `Day{slot}`,
			Position = function()
				return topLeft() - UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN)
			end,
			Size = UDim2.fromOffset(size.X + 2 * Layout.MARGIN, size.Y + 2 * Layout.MARGIN),
			BackgroundTransparency = 1,
			GroupTransparency = card.Fade,
			ZIndex = 3,
			face(state, actions, card, gemGlyph, art, packs[slot]),
		})
		-- The same rect, offset and scale as the card, anchored in its middle so the scale grows it about the same point.
		local over = create("Frame")({
			Name = `Day{slot}Effects`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return topLeft() + UDim2.fromOffset(size.X / 2, size.Y / 2)
			end,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIScale")({ Scale = card.Scale }),
			effects(state, card, artFront, if card.IsPrize then packs[slot] else nil),
		})

		return { group, over }
	end
	for slot = 1, WEEK do
		-- Each on a turn of its own.
		children[slot] = Kept.Part(function(): { Instance }
			return build(slot)
		end)
	end

	return children, glyphs, function(slot: number): Frame?
		return packs[slot]
	end
end

return Cards
