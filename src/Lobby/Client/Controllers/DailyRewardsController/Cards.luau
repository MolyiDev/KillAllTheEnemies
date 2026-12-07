--!nonstrict
-- The week's seven day cards (UIMatt.md, Daily Rewards): six of Gems in his grid and the big day 7 card on the right,
-- each claimed (the CLAIMED slab over a dimmed gem), today's (green, ringed in white, CLAIM NOW) or still to come. The
-- day is on a plate across the card's top, in the card's own colour, as every card's name is on its plate (ItemCard).
--
-- A claim plays on today's card in beats: it winds up while the server is asked (squeezed in, the gem rattling), lets
-- go on the answer (a flash of its own shape, one ring, the gem bursting into the Gems that fly to the pill, GemPayout),
-- then the CLAIMED slab slams down (its own flash and ring) and the card settles into claimed: the colour drains back to
-- the day's own, the ring goes, CLAIM NOW's slab gives way to GEMS. A gun day spins its gun round instead of bursting.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local WeaponParts = require(script.Parent.Parent.WeaponsController.Parts)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Label = Parts.Label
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
	GEM = Vector2.new(124.5, 90),
	GEM_GLYPHS = { 72, 92, 76, 100, 108, 78 },
	-- The still sunburst and the soft light behind it, centred on the picture, inside the face under the plate.
	RAYS = 300,
	RAYS_GLOW = 150,
	VALUE_TOP = 128,
	VALUE_TEXT = 39,
	-- Both tags are centred on this line, 16 px over the card's foot as his were.
	TAG_MIDDLE = 182,
	-- The CLAIMED slab: a green one as tall as his stamp and as wide as its words, level (nothing tilts in this look).
	STAMP = Vector2.new(124.5, 112),
	STAMP_WIDTH = 190,
	STAMP_HEIGHT = 46,
	STAMP_TEXT = 24,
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
	GUN_BOX = 280,
	GUN_LEAN = 38,
	PRIZE_GEM_GLYPH = 210,
	-- The ribbon's word fits its short side (Ribbon.MinAlong) and clears DAY 7 on the plate.
	PERMANENT_ALONG = 150,
	PERMANENT_THICKNESS = 32,
	PERMANENT_TEXT = 20,
	NAME_TOP = 316,
	NAME_SIZE = Vector2.new(340, 80),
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
-- The sunburst's and its light's strength, in the card's colour; a claimed day keeps CLAIMED_ART's share less.
local RAYS_ALPHA = 0.3
local RAYS_GLOW_ALPHA = 0.45
-- His claimed gem: the glyph, dimmed into the face.
local CLAIMED_GEM = 0.72
local CLAIMED_VALUE = 0.7
-- How see-through the edge round white words on a plate or a slab is (ItemCard's plate).
local WORD_STROKE = 0.6
-- The ring the CLAIMED slab throws as it lands: its green lifted toward white.
local STRIKE_RING = Palette.Green:Lerp(Palette.White, 0.4)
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
	STAMP = 0.14,
	STAMP_FROM = 1.9,
	-- The slab's own strike as it lands: a white flash of its shape and one ring off it.
	STAMP_FLASH = 0.22,
	STAMP_FLASH_PEAK = 0.85,
	STAMP_RING = 0.42,
	STAMP_RING_REACH = 16,
	SETTLE = 0.32,
	JOLT = 6,
	JOLT_SECONDS = 0.18,
	GUN_SPIN = 1,
	REFUSE = 0.42,
	REFUSE_SHAKE = 10,
	-- CLAIM NOW's slab gives way to GEMS as the card settles: it shrinks away over the first share of the settle, the
	-- word comes up over the rest.
	CLAIM_GONE = 0.55,
	GEMS_FROM = 0.4,
	-- PERMANENT slaps in once day 7's card is this far faded in.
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

-- The controller times these: the least the wind-up shows, however fast the answer comes (a release with no wind-up
-- is a pop), and how long a call's light takes to cross today's card.
Cards.WIND_UP_SECONDS = Timing.WIND_UP
Cards.CALL_SECONDS = Timing.CALL_SHEEN
-- When a claim's stamp lands, from its let-go: what the controller times the stamp's sound on.
Cards.IMPACT_SECONDS = Timing.STAMP_DELAY + Timing.STAMP
-- How long every beat of a claim takes, so the controller keeps the clock ticking for it.
Cards.CLAIM_SECONDS = Timing.STAMP_DELAY + Timing.STAMP + Timing.SETTLE + Timing.GUN_SPIN
-- When a week's last day claimed turns the screen to the next week, from its let-go: once the card has settled.
Cards.TURN_SECONDS = Timing.STAMP_DELAY + Timing.STAMP + Timing.SETTLE + 0.5
-- Tomorrow's card has winked this long after a week has turned.
Cards.WINK_AFTER_TURN_SECONDS = Timing.WINK_AFTER_TURN + Timing.WINK

-- White words edged dark, on a plate or a slab (ItemCard's plate title).
local function plateWords(props: { [any]: any }): TextLabel
	return Label({
		TextYAlignment = Enum.TextYAlignment.Center,
		create("UIStroke")({ Color = Color3.new(), Transparency = WORD_STROKE, Thickness = 1.5 }),
		props,
	})
end

-- The CLAIMED stamp: a green word tag (Components.Tag) with the tick, at his slab's size. `props` places it (by its
-- middle) and may scale it.
local function stamp(props: { [any]: any }): Frame
	return Components.Tag({
		Accent = Palette.Green,
		Text = "CLAIMED",
		Icon = EIcons.Check,
		Height = Layout.STAMP_HEIGHT,
		Width = Layout.STAMP_WIDTH,
		TextSize = Layout.STAMP_TEXT,
		Pad = 0,
	}, {
		Name = "Stamp",
		AnchorPoint = Vector2.new(0.5, 0.5),
		ZIndex = 8,
		props,
	})
end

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
	-- Day 7: the gun on offer (nil when it pays Gems instead), and whether it pays Gems.
	Gun: () -> any,
	IsGemsPrize: () -> boolean,
	Offset: () -> Vector2,
	Fade: () -> number,
	-- Its fade as the day it shows comes in, leaving out the card going (the old week's in a switch, the screen shutting).
	Coming: () -> number,
	Scale: () -> number,
	Sheen: () -> number,
	Counted: () -> number,
}

local function cardState(state: Types.TDailyState, elapsed: () -> number, shown: () -> number, slot: number): TCard
	local isPrize = slot == WEEK
	-- One wave down the grid from its top left (ScreenMotion.Deal): three days a row, the week's prize a column of its
	-- own at the right.
	local dealDelay = if isPrize
		then ScreenMotion.Deal(0, 1, 4)
		else ScreenMotion.Deal(0, (slot - 1) // 3 + 1, (slot - 1) % 3 + 1)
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
	-- Day 7's ribbon waits on it: shut, 0 until the screen is out of sight, so the ribbon goes with the card. Off the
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

	local isGemsPrize = derive(function(): boolean
		if not isPrize then return false end
		if not DailyRewardsCore.REWARDS[day()].Gun then return true end
		if isOwnClaim() then return state.ClaimedGun() == 0 end
		return status() ~= "Claimed" and state.OwnedPrizes()[day()] == true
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
			return restAccent:Lerp(Palette.Green, greenness())
		end),
		ToGems = toGems,
		Pinged = pinged,
		Gun = derive(function()
			if not isPrize or isGemsPrize() then return nil end
			return DailyRewardsCore.GunOf(day())
		end),
		IsGemsPrize = isGemsPrize,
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

-- The day's gem: it rattles in the wind-up, bursts into the flying Gems as the claim lets go, and comes back dimmed
-- once the stamp has landed.
local function gem(state: Types.TDailyState, card: TCard): ImageLabel
	local at = if card.IsPrize then Layout.DISC else Layout.GEM
	local claimShare = card.ClaimShare

	return Components.Picture(PICTURES[card.Slot], {
		Name = "Gem",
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
		Size = Components.PictureBox(if card.IsPrize then Layout.PRIZE_GEM_GLYPH else Layout.GEM_GLYPHS[card.Slot]),
		Visible = function()
			return not card.IsPrize or card.IsGemsPrize()
		end,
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

-- How far a claimed day's words are dimmed into its face (none until its slab has landed). Reads sources.
local function claimedDim(card: TCard): number
	return if card.Status() == "Claimed" then CLAIMED_VALUE * card.Settled() else 0
end

-- CLAIM NOW, a green slab centred on `middleY`, giving way as the claim settles: on a small card to the GEMS word under
-- the value, on day 7 (`isPrize`) to the rarity tag under it.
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
		plateWords({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, Parts.CLAIM_TEXT),
			TextSize = Parts.CLAIM_TEXT,
			Text = "CLAIM NOW",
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
-- white in its own shape and throws one ring. Day 7's stands over its gun among the effects, since a ViewportFrame
-- draws over the card's whole group, so it fades in a group of its own with the card.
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

	local slab = stamp({
		Position = UDim2.fromOffset(at.X + room, at.Y + room),
		Visible = function()
			return fall() > 0
		end,
		create("UIScale")({
			Scale = function()
				return size * (Timing.STAMP_FROM - (Timing.STAMP_FROM - 1) * Motion.Accelerate(fall()))
			end,
		}),
		create("Frame")({
			Name = "Strike",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 9,
			Visible = function()
				local t = struck(Timing.STAMP_FLASH)
				return t > 0 and t < 1
			end,
			BackgroundTransparency = function()
				local left = 1 - struck(Timing.STAMP_FLASH)
				return 1 - Timing.STAMP_FLASH_PEAK * left * left
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
		create("Frame")({
			Name = "StrikeRing",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local px = 2 * math.round(Timing.STAMP_RING_REACH * Motion.Out(struck(Timing.STAMP_RING)))
				return UDim2.new(1, px, 1, px)
			end,
			BackgroundTransparency = 1,
			ZIndex = 9,
			Visible = function()
				local t = struck(Timing.STAMP_RING)
				return t > 0 and t < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({
				Color = STRIKE_RING,
				Thickness = Timing.RING_LINE,
				Transparency = function()
					return 0.1 + 0.9 * struck(Timing.STAMP_RING)
				end,
			}),
		}),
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

-- A Gems day's number (run up as the card is dealt in, dimmed once claimed), its tag and its stamp.
local function gemsPieces(card: TCard): { Instance }
	return {
		rays(card),
		Label({
			Name = "Value",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(card.Size.X / 2, Layout.VALUE_TOP),
			Size = UDim2.fromOffset(card.Size.X - 20, Layout.VALUE_TEXT),
			TextSize = Layout.VALUE_TEXT,
			Text = function()
				local gems = card.Reward().Gems
				local counted = math.round(gems * Motion.Out(card.Counted()) / 5) * 5
				return Components.Commas(math.min(counted, gems))
			end,
			TextTransparency = function()
				return claimedDim(card)
			end,
		}),
		claimTag(card, Layout.TAG_MIDDLE, false),
		claimedStamp(card),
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

-- Day 7's disc, PERMANENT, the gun's name and its rarity; for a gun owned already, the Gems it pays and the GEMS word.
-- `art` is the art behind the prize when it is not his disc.
local function prizePieces(card: TCard, art: Frame?): { Instance }
	local gun = card.Gun
	local rarity = derive(function()
		local current = gun()
		return if current then WeaponParts.RARITIES[current.Rarity] else nil
	end)

	-- PERMANENT across the card's corner (Ribbon, the shop's and the index's look), once the card is dealt in: it
	-- slaps in, and catches the light now and then. One a week: the old week's stays on its card as it fades out of a
	-- week switch and goes with it, and the new week's slaps in as its card comes back.
	local ribbons: { [number]: () -> Frame } = {}
	for week = 1, DailyRewardsCore.WEEKS do
		local day = week * WEEK
		ribbons[day] = function()
			return Ribbon.Build({
				Corner = "TopRight",
				Text = "PERMANENT",
				Color = Palette.Pink,
				-- Reading `day` keeps each week's builder its own closure: one closure for every week (the same
				-- upvalues) is one component to vide.switch, which then keeps the old week's ribbon.
				IsShown = function()
					return card.Day() == day and gun() ~= nil and card.Coming() < Timing.RIBBON_SHOWN
				end,
				Along = Layout.PERMANENT_ALONG,
				Thickness = Layout.PERMANENT_THICKNESS,
				TextSize = Layout.PERMANENT_TEXT,
				CallOrder = 1,
				ZIndex = 6,
			})
		end
	end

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
		vide.switch(card.Day)(ribbons),
		Label({
			Name = "Name",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.NAME_TOP),
			Size = UDim2.fromOffset(Layout.NAME_SIZE.X, Layout.NAME_SIZE.Y),
			TextScaled = true,
			TextYAlignment = Enum.TextYAlignment.Center,
			Text = function()
				local current = gun()
				if current then return string.upper(current.Name) end
				return Components.Commas(card.Reward().Gems)
			end,
			TextTransparency = function()
				return if card.IsGemsPrize() then claimedDim(card) else 0
			end,
			ZIndex = 6,
			create("UITextSizeConstraint")({ MaxTextSize = Layout.NAME_SIZE.Y }),
		}),
		-- His gold tag, in the gun's own rarity.
		Components.Tag({
			Accent = function()
				local tier = rarity()
				return if tier then tier.Accent else Palette.Gold
			end,
			Text = function()
				local tier = rarity()
				return `{if tier then tier.Text else "LEGENDARY"} WEAPON`
			end,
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
				return gun() ~= nil and card.ToGems() > 0
			end,
			ZIndex = 5,
		}),
		Parts.GemsWord({
			Position = UDim2.fromOffset(Layout.DISC.X, Layout.RARITY_TOP + Layout.RARITY_HEIGHT / 2),
			TextTransparency = function()
				return 1 - card.ToGems() * (1 - claimedDim(card))
			end,
			Visible = function()
				return card.IsGemsPrize() and card.ToGems() > 0
			end,
		}, Layout.PRIZE_GEMS_TEXT),
		claimTag(card, Layout.PRIZE_TAG_MIDDLE, true),
	}
end

-- Day 7's gun on its disc, spinning round once as it is claimed. It stands over the card's group, since a
-- ViewportFrame is not drawn inside a CanvasGroup's texture.
local function gunPicture(state: Types.TDailyState, card: TCard): Frame
	local gun = card.Gun

	return GunPicture.Build(function()
		local current = gun()
		return if current then GunPicture.FromGun(current.Id) else nil
	end, {
		Lean = Layout.GUN_LEAN,
		Yaw = function()
			if state.ClaimedGun() == 0 then return 0 end
			return 360 * Motion.Decelerate(card.ClaimShare(0, Timing.GUN_SPIN))
		end,
		Transparency = card.Fade,
	}, {
		Name = "Gun",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.new(0.5, Layout.DISC.X - card.Size.X / 2, 0.5, Layout.DISC.Y - card.Size.Y / 2),
		Size = UDim2.fromOffset(Layout.GUN_BOX, Layout.GUN_BOX),
		Visible = function()
			return gun() ~= nil
		end,
		ZIndex = 2,
	})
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

-- What is drawn over the card's group, riding it: the claim's flash and ring (in the gun's rarity on day 7), today's
-- ping, and day 7's gun with its art's particles (`artFront`) and its CLAIMED stamp over it.
local function effects(state: Types.TDailyState, card: TCard, artFront: Frame?): { Instance }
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
				local gun = if card.IsPrize and state.ClaimedGun() ~= 0 then card.Gun() else nil
				local look = if gun then WeaponParts.RARITIES[gun.Rarity] else nil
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
		table.insert(pieces, gunPicture(state, card))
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
	art: Frame?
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
			plateWords({
				Name = "Day",
				AnchorPoint = Vector2.new(0.5, 0.5),
				-- In the middle of the plate, which is inside the card's rim and edge.
				Position = UDim2.fromOffset(
					size.X / 2,
					Layout.CARD_EDGE + (if card.IsPrize then Layout.PRIZE_BAND else Layout.BAND) / 2
				),
				Size = UDim2.fromOffset(size.X - 20, if card.IsPrize then Layout.PRIZE_DAY_TEXT else Layout.DAY_TEXT),
				TextSize = if card.IsPrize then Layout.PRIZE_DAY_TEXT else Layout.DAY_TEXT,
				Text = function()
					return `DAY {card.Day()}`
				end,
			}),
			gemGlyph,
			if card.IsPrize then prizePieces(card, art) else gemsPieces(card),
		}),
	})
end

-- ============================== The week ==============================

-- The week's cards, the effects over each, and each card's gem glyph by its place in the week.
function Cards.Build(
	state: Types.TDailyState,
	actions: Types.TDailyActions,
	elapsed: () -> number,
	shown: () -> number
): ({ Instance }, { ImageLabel })
	local children = table.create(2 * WEEK)
	local glyphs = table.create(WEEK)
	for slot = 1, WEEK do
		local card = cardState(state, elapsed, shown, slot)
		local size = card.Size
		local gemGlyph = gem(state, card)
		local art, artFront = nil, nil
		if card.IsPrize then
			art, artFront = prizeArt(state, card)
		end
		local topLeft = function(): UDim2
			local at = card.Corner + card.Offset()
			return UDim2.fromOffset(at.X, at.Y)
		end
		glyphs[slot] = gemGlyph

		children[2 * slot - 1] = create("CanvasGroup")({
			Name = `Day{slot}`,
			Position = function()
				return topLeft() - UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN)
			end,
			Size = UDim2.fromOffset(size.X + 2 * Layout.MARGIN, size.Y + 2 * Layout.MARGIN),
			BackgroundTransparency = 1,
			GroupTransparency = card.Fade,
			ZIndex = 3,
			face(state, actions, card, gemGlyph, art),
		})
		-- The same rect, offset and scale as the card, anchored in its middle so the scale grows it about the same point.
		children[2 * slot] = create("Frame")({
			Name = `Day{slot}Effects`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return topLeft() + UDim2.fromOffset(size.X / 2, size.Y / 2)
			end,
			Size = UDim2.fromOffset(size.X, size.Y),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIScale")({ Scale = card.Scale }),
			effects(state, card, artFront),
		})
	end

	return children, glyphs
end

return Cards
