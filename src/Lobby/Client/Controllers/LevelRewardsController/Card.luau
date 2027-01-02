--!nonstrict
-- One reward on the road: the order card's look in its row's colour (steel free, gold premium), the reward's picture
-- (CardIcon), what it is, and CLAIM, CLAIMED, LOCKED or the level it comes at.
--
-- A card grows onto its place as its row is dealt, and a reward that waits grows its CLAIM in as it lands, the light
-- crossing CLAIM every few seconds. A claim winds the card up while the server is asked; on the answer the card
-- flashes, thumps its picture and throws one ring, the light crosses it, CLAIM shrinks away as CLAIMED comes up with
-- its tick, and the card goes grey (its Gems are thrown by the controller's payout from the picture). The premium row
-- opening while the screen is up takes the locks off one card after another, and each card's CLAIM grows in after.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local CardIcon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.CardIcon)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local PrizeParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PrizeParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In px at 1080, from the card's top left (Parts.Layout.CARD: 516 x 96), the order card's pieces where they fit.
local Layout = table.freeze({
	-- The small padlock over a locked picture's top right corner.
	LOCK = 28,
	LOCK_AT = Vector2.new(84, 12),
	TITLE_X = 100,
	TITLE_TEXT = 30,
	-- The lines under it: what comes on top (a snack, a spin, shards, a slot), and the emote.
	NOTE_TEXT = 20,
	NOTE_STEP = 24,
	BUTTON = Vector2.new(330, 18),
	BUTTON_SIZE = Vector2.new(174, 59),
	BUTTON_TEXT = 22,
	PLAQUE = Vector2.new(332, 20),
	PLAQUE_SIZE = Vector2.new(170, 56),
	PLAQUE_TEXT = 21,
	PLAQUE_GLYPH = 17,
	-- A class breaks out of its card: how much bigger its picture is than another reward's, and how far its words make
	-- way for it.
	CLASS_PICTURE = 1.3,
	CLASS_SHIFT = 18,
})

local Timing = table.freeze({
	-- A waiting reward's CLAIM grows in as its card lands, or as it comes to wait.
	CLAIM_IN = 0.3,
	-- The idle light across a CLAIM waiting to be pressed: one crossing every PERIOD, each row a beat after the one
	-- above, the premium card a beat after the free one.
	IDLE_PERIOD = 2.6,
	IDLE_CROSS = 0.55,
	IDLE_STAGGER = 0.09,
	-- The press: the card and CLAIM go in while the server is asked.
	WIND_UP = 0.14,
	WIND_CARD = 0.012,
	WIND_BUTTON = 0.07,
	-- The answer: a flash, a thump (the picture punched up), one ring, the light across, CLAIM away and CLAIMED in, and
	-- the grey coming in.
	FLASH = 0.4,
	THUMP = 0.3,
	THUMP_SIZE = 0.03,
	PICTURE_THUMP = 0.45,
	RING = 0.5,
	RING_REACH = 26,
	SWEEP = 0.5,
	SWAP_OUT = 0.18,
	SWAP_IN_DELAY = 0.1,
	SWAP_IN = 0.3,
	CHECK_PERIOD = 0.3,
	CHECK_DAMPING = 0.45,
	CHECK_POP = 0.45,
	TURN_DELAY = 0.35,
	TURN = 0.45,
	-- The premium row opening: each card's padlock swells and fades off this long, a row after the one above, and its
	-- CLAIM grows in as the padlock is half gone.
	LOCK_OFF = 0.35,
	LOCK_STAGGER = 0.07,
	LOCK_STAGGER_MOST = 0.6,
	LOCK_SWELL = 0.35,
	-- A press on a reward not reached yet: the card shakes this many px and goes back.
	SHAKE = 0.42,
	SHAKE_REACH = 9,
	-- The glow at rest, under the hand, while a reward waits, and on one not reached yet.
	GLOW = 0.7,
	GLOW_LIT = 0.3,
	GLOW_WAITING = 0.25,
	GLOW_FAR = 0.88,
	-- How much of the light behind a picture out of reach shows.
	LIGHT_FAR = 0.5,
})

-- Everything a card's pieces read, derived once a card: what it pays and where it stands, and where each of its
-- gestures stands (each 0 to 1 unless it says otherwise). A gesture reads the clock only while it can be under way (a
-- claim, the row opening, CLAIM growing in), so a card at rest is not worked out again on every tick.
type TCardMotion = {
	Reward: () -> LevelRewardsCore.TReward,
	-- The class it is, nil for any other.
	Class: () -> TData.TClass?,
	IsReached: () -> boolean,
	IsLocked: () -> boolean,
	IsReady: () -> boolean,
	IsClaimed: () -> boolean,
	-- Claimed and struck: before its moment a claimed card still shows CLAIM.
	IsShownClaimed: () -> boolean,
	StrikeAt: () -> number,
	ClaimIn: () -> number,
	-- The padlock's way off as the premium row opens, 0 while it is on; and whether it is drawn (shut, or still going).
	LockOff: () -> number,
	IsLockShown: () -> boolean,
	-- The idle light's travel across CLAIM (1 at rest).
	Idle: () -> number,
	Wind: () -> number,
	Struck: () -> number,
	Flash: () -> number,
	Thump: () -> number,
	SwapOut: () -> number,
	SwapIn: () -> number,
	-- The card going grey.
	Turn: () -> number,
	-- A Motion.Shake, -1 to 1.
	Shake: () -> number,
	Accent: () -> Color3,
}

-- The plaque's words, glyph and colour for a reward claimed or behind the pass (a level's own is the card's).
type TPlaqueLook = { Text: string, Glyph: string, Color: Color3 }
local PLAQUE_LOOKS: { [string]: TPlaqueLook } = table.freeze({
	Claimed = table.freeze({ Text = Translate.Mark("CLAIMED"), Glyph = EIcons.Check, Color = Palette.Green }),
	Locked = table.freeze({ Text = Translate.Mark("LOCKED"), Glyph = EIcons.Lock, Color = Palette.Gold }),
})

local Card = {}

Card.SIZE = Parts.Layout.CARD
-- The wind-up's length: the controller holds a fast answer's strike until it is over.
Card.WIND_UP = Timing.WIND_UP
-- How long a strike's gestures run, and the premium row's locks coming off, for the controller's clock.
Card.STRIKE_SECONDS = Timing.TURN_DELAY + Timing.TURN
Card.UNLOCK_SECONDS = Timing.LOCK_STAGGER_MOST + Timing.LOCK_OFF + Timing.CLAIM_IN

local function motionOf(state: Types.TLevelsState, row: Types.TRow, level: number, landsAt: () -> number): TCardMotion
	local rowNumber = Parts.ROW_NUMBERS[row]
	local isPremiumRow = row == "Premium"
	local reward = derive(function(): LevelRewardsCore.TReward
		return Parts.RewardOf(state, level, row)
	end)
	local class = derive(function(): TData.TClass?
		return Parts.ClassOf(reward())
	end)
	local isReached = derive(function(): boolean
		return level <= state.Level()
	end)
	local isClaimed = derive(function(): boolean
		return level <= (if isPremiumRow then state.Premium() else state.Free())
	end)
	local isLocked = derive(function(): boolean
		return isPremiumRow and not state.HasPremium()
	end)
	local isReady = derive(function(): boolean
		return isReached() and not isClaimed() and not isLocked()
	end)
	-- -inf for one claimed before the screen saw it.
	local strikeAt = derive(function(): number
		local strikes = state.Strikes()[row]
		return if strikes and strikes[level] then strikes[level] else -math.huge
	end)
	-- One claimed before the screen saw it reads no clock: only a claim under way does.
	local isShownClaimed = derive(function(): boolean
		if not isClaimed() then return false end
		local at = strikeAt()
		return at == -math.huge or state.Now() >= at
	end)
	-- When this card's padlock comes off: the row's opening, a row after the one above in view.
	local unlockAt = derive(function(): number
		local at = state.UnlockedAt()
		if at == -math.huge then return at end
		local order = math.max(level - state.ShownFrom(), 0)
		return at + math.min(Timing.LOCK_STAGGER * order, Timing.LOCK_STAGGER_MOST)
	end)
	local lockOff = derive(function(): number
		if not isPremiumRow or not state.HasPremium() then return 0 end
		local at = unlockAt()
		-- Opened before the screen saw it: long off, and no clock read.
		if at == -math.huge then return 1 end
		return Progress(state.Now(), at, Timing.LOCK_OFF)
	end)
	-- When its CLAIM grows in: as the card lands if the reward waits already, else the moment it comes to wait.
	local readyAt = source(if isReady() then landsAt() else math.huge)
	local wasReady = isReady()
	vide.effect(function()
		local ready = isReady()
		vide.untrack(function()
			if ready and not wasReady then
				local opening = unlockAt()
				readyAt(if opening > -math.huge then opening + Timing.LOCK_OFF / 2 else UiClock.Now())
			end
			wasReady = ready
		end)
	end)
	-- 0 before the strike, then `curve` over `seconds` after `delay`; for a claimed card only, and over (`curve(1)`, no
	-- clock read) for one claimed before the screen saw it.
	local function afterStrike(seconds: number, curve: (number) -> number, delay: number?): () -> number
		return derive(function(): number
			if not isClaimed() then return 0 end
			local at = strikeAt()
			if at == -math.huge then return curve(1) end
			local now = state.Now()
			-- A cascade's later cards are stamped ahead: nothing of theirs shows before their moment.
			if now < at then return 0 end
			return curve(Progress(now, at, seconds, delay))
		end)
	end
	local function linear(t: number): number
		return t
	end
	local turn = afterStrike(Timing.TURN, Motion.Out, Timing.TURN_DELAY)
	-- A class in its own rarity's colour, on whichever row.
	local accent = derive(function(): Color3
		local current = class()
		return if current then Theme.Rarities[current.Rarity].Accent else Parts.ACCENTS[row]
	end)

	return {
		Reward = reward,
		Class = class,
		IsReached = isReached,
		IsLocked = isLocked,
		IsReady = isReady,
		IsClaimed = isClaimed,
		IsShownClaimed = isShownClaimed,
		StrikeAt = strikeAt,
		ClaimIn = derive(function(): number
			if not isReady() and not isClaimed() then return 0 end
			local at = readyAt()
			if at == math.huge then return 0 end
			return Motion.Decelerate(Progress(state.Now(), at, Timing.CLAIM_IN))
		end),
		LockOff = lockOff,
		IsLockShown = derive(function(): boolean
			if not isPremiumRow then return false end
			-- Opened before the screen saw it, its moment reads as long over (1).
			return isLocked() or lockOff() < 1
		end),
		Idle = derive(function(): number
			if not isReady() or state.PendingRow() >= 0 then return 1 end
			local stagger = Timing.IDLE_STAGGER * ((level - state.ShownFrom()) + if isPremiumRow then 0.5 else 0)
			local phase = (state.Pulse() - stagger) % Timing.IDLE_PERIOD
			return math.min(phase / Timing.IDLE_CROSS, 1)
		end),
		Wind = derive(function(): number
			local pending = state.PendingRow()
			if pending < 0 or not isReady() then return 0 end
			-- CLAIM ALL (0) winds up every card it will claim; a card's CLAIM every one up to it on its row.
			if pending ~= 0 and (pending ~= rowNumber or level > state.PendingLevel()) then return 0 end
			return Motion.Out(Progress(state.Now(), state.PressedAt(), Timing.WIND_UP))
		end),
		Struck = afterStrike(Timing.RING, linear),
		Flash = afterStrike(Timing.FLASH, function(t: number): number
			return if t < 1 then 1 - t else 0
		end),
		Thump = afterStrike(Timing.THUMP, Motion.Bump),
		SwapOut = afterStrike(Timing.SWAP_OUT, Motion.Accelerate),
		SwapIn = afterStrike(Timing.SWAP_IN, Motion.Decelerate, Timing.SWAP_IN_DELAY),
		Turn = turn,
		Shake = derive(function(): number
			if state.RefusedRow() ~= rowNumber or state.RefusedLevel() ~= level then return 0 end
			local at = state.RefusedAt()
			return Motion.Shake(Progress(state.Now(), at, Timing.SHAKE), at)
		end),
		Accent = derive(function(): Color3
			return accent():Lerp(Parts.CLAIMED, turn())
		end),
	}
end

-- CLAIM: grows in as a waiting reward's card lands, goes in and white while the server is asked, shrinks away on the
-- strike.
local function claimButton(motion: TCardMotion, press: () -> ()): TextButton
	local hand = Hand.React("Operate")

	return Components.Button({
		Name = "Claim",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Layout.BUTTON.X + Layout.BUTTON_SIZE.X / 2,
			Layout.BUTTON.Y + Layout.BUTTON_SIZE.Y / 2
		),
		Size = UDim2.fromOffset(Layout.BUTTON_SIZE.X, Layout.BUTTON_SIZE.Y),
		BackgroundTransparency = 1,
		-- A pad's stop is the card, whose press is the same: with both, right of CLAIM was the card round it.
		Selectable = false,
		Visible = function()
			return motion.ClaimIn() > 0 and motion.SwapOut() < 1
		end,
		ZIndex = 7,
		Activated = function()
			hand.Commit()
			press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return motion.ClaimIn()
					* (1 - motion.SwapOut())
					* hand.Scale()
					* (1 - Timing.WIND_BUTTON * motion.Wind())
			end,
		}),
		Components.Slab({
			Kind = "Go",
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			create("Frame")({
				Name = "Wind",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 3,
				Visible = function()
					return motion.Wind() > 0
				end,
				BackgroundTransparency = function()
					return 1 - 0.35 * motion.Wind()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			Components.Sheen(function(): number
				local glint = hand.Glint()
				return if glint < 1 then glint else motion.Idle()
			end, 3),
			Lettered.Tracked({
				Text = "CLAIM",
				Size = Layout.BUTTON_TEXT,
				Tracking = 2,
				Color = Components.SlabColor("Go"),
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				ZIndex = 4,
			}),
		}),
	}) :: TextButton
end

-- What stands in CLAIM's place while there is no CLAIM: the level it comes at, LOCKED behind the pass, or CLAIMED as
-- the claim comes up. One plaque that changes its word.
local function plaque(motion: TCardMotion, level: number): Frame
	local checkPop, strikeCheck = Hand.Kick(Timing.CHECK_PERIOD, Timing.CHECK_DAMPING)
	-- The tick pops as a claim comes up, not as a row claimed long ago scrolls back into view and is built again.
	local wasIn = motion.SwapIn() > 0
	vide.effect(function()
		local isIn = motion.SwapIn() > 0
		vide.untrack(function()
			if isIn and not wasIn then strikeCheck(Timing.CHECK_POP) end
			wasIn = isIn
		end)
	end)
	-- "Claimed", "Locked" (reached, behind the pass) or "Level" (not reached yet); "" while CLAIM stands there.
	local word = derive(function(): string
		if motion.IsShownClaimed() then return "Claimed" end
		if not motion.IsReached() then return "Level" end
		if motion.IsLockShown() then return "Locked" end
		return ""
	end)
	local levelLook: TPlaqueLook =
		table.freeze({ Text = `LEVEL {level}`, Glyph = EIcons.Rank, Color = Palette.Lavender })
	local look = derive(function(): TPlaqueLook
		local current = word()
		return if current == "Level" then levelLook else PLAQUE_LOOKS[current] or levelLook
	end)
	local plaqueText = derive(function(): string
		local current = look()
		if current == levelLook then return Translate.F("LEVEL {level}", { level = level }) end
		return Translate.T(current.Text)
	end)

	return Parts.Plaque({
		Name = "Plaque",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Layout.PLAQUE.X + Layout.PLAQUE_SIZE.X / 2,
			Layout.PLAQUE.Y + Layout.PLAQUE_SIZE.Y / 2
		),
		Size = UDim2.fromOffset(Layout.PLAQUE_SIZE.X, Layout.PLAQUE_SIZE.Y),
		Visible = function()
			return word() ~= ""
		end,
		ZIndex = 6,
		create("UIScale")({
			Scale = function()
				if motion.IsShownClaimed() then return Motion.Lerp(0.5, 1, motion.SwapIn()) + checkPop() end
				-- LOCKED swells off with the padlock as the row opens; a level's plaque stays.
				local off = motion.LockOff()
				if word() ~= "Locked" or off <= 0 then return 1 end
				return (1 + Timing.LOCK_SWELL * off) * (1 - Motion.Accelerate(off))
			end,
		}),
		create("Frame")({
			Name = "Word",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.PLAQUE_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			-- The white-plastic tick is lettered as a letter is; the padlock and the rank are pictures of their own.
			Lettered.Picture({
				Picture = EIcons.Check,
				Longest = Layout.PLAQUE_GLYPH,
				LetterSize = Layout.PLAQUE_TEXT,
				Color = Palette.Green,
				IsLetter = true,
				LayoutOrder = 1,
				ZIndex = 4,
				Visible = function()
					return word() == "Claimed"
				end,
			}),
			Lettered.Picture({
				Picture = function(): string
					return look().Glyph
				end,
				Longest = Layout.PLAQUE_GLYPH,
				LetterSize = Layout.PLAQUE_TEXT,
				Color = function(): Color3
					return look().Color
				end,
				LayoutOrder = 1,
				ZIndex = 4,
				Visible = function()
					return word() ~= "Claimed"
				end,
			}),
			-- Fitted beside its glyph on the plaque, in the player's language.
			Lettered.Words({
				LayoutOrder = 2,
				Size = Layout.PLAQUE_TEXT,
				MaxWidth = Layout.PLAQUE_SIZE.X - Layout.PLAQUE_GLYPH - 28,
				Color = function(): Color3
					return look().Color
				end,
				IsVerbatim = true,
				Text = plaqueText,
				ZIndex = 4,
			}),
		}),
	})
end

-- The reward's picture and the light behind it, in the card's colour; a padlock on its corner while the premium
-- row is shut. The picture is what the Gems burst out of.
local function icon(
	state: Types.TLevelsState,
	motion: TCardMotion,
	hand: Hand.TReaction,
	actions: Types.TLevelsActions,
	row: Types.TRow,
	level: number
): { Instance }
	local isDim = derive(function(): boolean
		return not motion.IsReached() or motion.IsLocked()
	end)

	return {
		CardIcon.Light({
			Accent = motion.Accent,
			Height = Card.SIZE.Y,
			Share = function(): number
				return if isDim() then Timing.LIGHT_FAR else 1
			end,
		}),
		-- Lettered with the reward's words, in the card's colour.
		Lettered.Picture({
			Name = "Picture",
			Picture = function(): string
				return Parts.PictureOf(motion.Reward()[1])
			end,
			Longest = CardIcon.Longest(Card.SIZE.Y),
			LetterSize = Layout.TITLE_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = motion.Accent,
			Tint = function(): Color3
				return if isDim() then Parts.DIM_PICTURE else Palette.White
			end,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = CardIcon.Place(Card.SIZE.Y),
			ZIndex = 4,
			-- Out of its card while it is revealed.
			Visible = function()
				return state.RevealedLevel() ~= level or not motion.Class()
			end,
			vide.action(function(instance: Instance)
				actions.MarkGlyph(row, level, instance :: GuiObject)
			end),
			create("UIScale")({
				Scale = function()
					local own = if motion.Class() then Layout.CLASS_PICTURE else 1
					return own * (1 + 0.12 * hand.Rise() + Timing.PICTURE_THUMP * motion.Thump())
				end,
			}),
		}),
		Lettered.Picture({
			Name = "Lock",
			Picture = EIcons.Lock,
			Longest = Layout.LOCK,
			LetterSize = Layout.TITLE_TEXT,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.LOCK_AT.X, Layout.LOCK_AT.Y),
			Visible = motion.IsLockShown,
			ImageTransparency = function()
				return Motion.Accelerate(motion.LockOff())
			end,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return 1 + Timing.LOCK_SWELL * motion.LockOff()
				end,
			}),
		}),
	}
end

-- One ring off the card as the claim lands.
local function ring(motion: TCardMotion): Frame
	return create("Frame")({
		Name = "Ring",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local reach = 2 * math.round(Timing.RING_REACH * Motion.Decelerate(motion.Struck()))
			return UDim2.new(1, reach, 1, reach)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local t = motion.Struck()
			return t > 0 and t < 1
		end,
		ZIndex = 8,
		create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		create("UIStroke")({
			Color = Palette.White,
			Thickness = 3,
			Transparency = function()
				return 0.15 + 0.85 * motion.Struck()
			end,
		}),
	})
end

-- `row`'s reward at `level`, its middle at `at` in the row. `dealt` is its growth as it is dealt in (0 to 1) and
-- `landsAt` the moment it has landed (a waiting reward's CLAIM grows in from then).
function Card.Build(
	state: Types.TLevelsState,
	actions: Types.TLevelsActions,
	row: Types.TRow,
	level: number,
	at: Vector2,
	dealt: () -> number,
	landsAt: () -> number
): TextButton
	local motion = motionOf(state, row, level, landsAt)
	local hand = Hand.React("Operate", function(): boolean
		return not motion.IsShownClaimed()
	end)
	local hasEmote = row == "Free" and Parts.HasEmote(level)
	-- What comes on top of the first prize, nil for nothing.
	local extra = derive(function(): PrizesCore.TPrize?
		return motion.Reward()[2]
	end)
	-- The title and its lines stand as one block about the card's middle.
	local lines = derive(function(): number
		return (if extra() or motion.Class() then 1 else 0) + (if hasEmote then 1 else 0)
	end)
	local function titleX(): number
		return Layout.TITLE_X + if motion.Class() then Layout.CLASS_SHIFT else 0
	end
	local function noteAt(order: number): UDim2
		local first = Card.SIZE.Y / 2 + Layout.TITLE_TEXT / 2 + 2 - (lines() - 1) * Layout.NOTE_STEP / 2
		return UDim2.fromOffset(titleX(), first + (order - 1) * Layout.NOTE_STEP)
	end
	local isWithin = derive(function(): boolean
		return motion.IsReached() and not motion.IsLocked()
	end)
	local edge = derive(function(): Color3
		return motion.Accent():Lerp(Color3.new(), 0.15)
	end)
	vide.cleanup(function()
		actions.MarkGlyph(row, level, nil)
	end)

	-- A waiting reward's CLAIM arriving as the screen opens ticks, so an open counts out loud what waits. A card built
	-- with its CLAIM already up (a row scrolled into view) is silent.
	local isClaimUp = derive(function(): boolean
		return motion.ClaimIn() > 0
	end)
	local wasUp = isClaimUp()
	vide.effect(function()
		local isUp = isClaimUp()
		vide.untrack(function()
			if isUp and not wasUp and state.IsOpen() and motion.IsReady() then uiSounds.Count(0) end
			wasUp = isUp
		end)
	end)

	local function press()
		if motion.IsShownClaimed() then return end
		if motion.IsLocked() then
			actions.Unlock()
			return
		end
		actions.Claim(row, level)
	end

	return Components.Button({
		Name = `{row}{level}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(at.X + math.round(Timing.SHAKE_REACH * motion.Shake()), at.Y)
		end,
		Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			if not motion.IsShownClaimed() then hand.Commit() end
			press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
					* (1 + Timing.THUMP_SIZE * motion.Thump() - Timing.WIND_CARD * motion.Wind())
			end,
		}),
		Components.Card({
			Accent = edge,
			Glow = motion.Accent,
			GlowTransparency = function()
				local rest = if motion.IsReady() and not motion.IsShownClaimed()
					then Timing.GLOW - Timing.GLOW_WAITING
					elseif motion.IsReached() then Timing.GLOW
					else Timing.GLOW_FAR
				return rest - Timing.GLOW_LIT * hand.Light() - 0.3 * motion.Flash()
			end,
			Tint = function(): number
				return if motion.IsReached() then 0.3 else 0.12
			end,
			Wide = true,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 3,
				Visible = function()
					return motion.Flash() > 0
				end,
				BackgroundTransparency = function()
					local flash = motion.Flash()
					return 1 - 0.45 * flash * flash
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
			Components.Sheen(function(): number
				if not motion.IsClaimed() then return 1 end
				return Progress(state.Now(), motion.StrikeAt(), Timing.SWEEP)
			end, 3),
			icon(state, motion, hand, actions, row, level),
			Lettered.Words({
				Name = "Title",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = function(): UDim2
					return UDim2.fromOffset(titleX(), Card.SIZE.Y / 2 - lines() * Layout.NOTE_STEP / 2)
				end,
				Size = Layout.TITLE_TEXT,
				MaxWidth = function(): number
					return Layout.BUTTON.X - titleX() - 12
				end,
				TextXAlignment = Enum.TextXAlignment.Left,
				Color = function(): Color3
					return if isWithin() then motion.Accent() else Palette.Lavender
				end,
				IsVerbatim = true,
				Text = function(): string
					local title = PrizeParts.TitleOf(motion.Reward()[1], true)
					-- A gain: beside a padlock a bare amount reads as a price.
					return if motion.Class() then title else `+{title}`
				end,
				ZIndex = 4,
			}),
			-- What a class is, under its name.
			vide.show(motion.Class, function()
				return Lettered.Words({
					Name = "ClassNote",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function(): UDim2
						return noteAt(1)
					end,
					Size = Layout.NOTE_TEXT,
					MaxWidth = Layout.BUTTON.X - Layout.TITLE_X - Layout.CLASS_SHIFT - 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					Color = function(): Color3
						return if isWithin() then Palette.Gold:Lerp(Parts.CLAIMED, motion.Turn()) else Palette.Lavender
					end,
					Text = "NEW CLASS",
					ZIndex = 4,
				})
			end),
			-- What comes on top, under it.
			vide.show(extra, function()
				return Lettered.Amount({
					Name = "Extra",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function(): UDim2
						return noteAt(1)
					end,
					Lead = function(): string
						local prize = extra()
						return if prize then Parts.PictureOf(prize) else EIcons.BoxSnack
					end,
					Size = Layout.NOTE_TEXT,
					MaxWidth = Layout.BUTTON.X - Layout.TITLE_X - 40,
					Color = function(): Color3
						return if isWithin() then Palette.Gold:Lerp(Parts.CLAIMED, motion.Turn()) else Palette.Lavender
					end,
					Text = function(): string
						local prize = extra()
						return if prize then `+{PrizeParts.TitleOf(prize, true)}` else ""
					end,
					ZIndex = 4,
				})
			end),
			-- The emote that level brings, under what the row pays.
			if hasEmote
				then Lettered.Words({
					Name = "Emote",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function(): UDim2
						return noteAt(lines())
					end,
					Size = Layout.NOTE_TEXT,
					MaxWidth = Layout.BUTTON.X - Layout.TITLE_X - 12,
					TextXAlignment = Enum.TextXAlignment.Left,
					Color = Palette.Gold,
					IsVerbatim = true,
					Text = Translate.T("+ NEW EMOTE"),
					ZIndex = 4,
				})
				else nil,
			claimButton(motion, press),
			plaque(motion, level),
		}),
		ring(motion),
	}) :: TextButton
end

return Card
