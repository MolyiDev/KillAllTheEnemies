--!nonstrict
-- The donate screen, opened from TOP DONATORS (its DONATE, or the prompt at the #1 donor's plinth): a window of the
-- lobby panels' look holding the tiers (DonationsCore.TIERS) as a staircase, one pillar a tier, each taller than the
-- last from 10 Robux on the left to a million on the right, so giving more reads as climbing toward #1: each pillar its
-- tier's bill standing on top, bigger a step up, the title it gives drawn in that title's own look, its price on his
-- green slab at its foot, a check on every tier already reached, the rarity ladder's colours from grey to red. Under
-- them what a donor gets, so every pillar says what it is for: the player's own head tag wearing the title and the bill
-- of the tier under the hand (or the next one up), the Donor Shades every donor wears, and the Money Aura of the #1.
-- Under those, what this player has given and where it puts them.
--
-- The window drops in and the pillars rise out of its floor one after another, left to right, each bill landing big
-- and settling as its pillar catches the light; under the hand a pillar rises and its bill swells and tilts. Pressed,
-- the pillar goes in and holds while Roblox's purchase dialog is up; thanked (the donation granted), it flashes and its
-- bill jumps. Closed by EXIT or a click on the dim. A pillar under the hand puts its title and bill on the tag, which
-- stamps the title down and punches the bill in as the real tag does; the shades drop onto their card as it opens.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TitleText = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TitleText)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local NameMarksCore = require(ReplicatedStorage.GlobalShared.Core.NameMarksCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Tag = require(script.Parent.Parent.HeadTagController.Tag)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

type Source<T> = vide.Source<T>

export type TState = {
	-- The screen's scale on the window (1920 x 1080 fitted whole).
	Scale: Source<number>,
	-- UiClock time, written every step while the screen is up or leaving.
	Now: Source<number>,
	IsOpen: Source<boolean>,
	ToggledAt: Source<number>,
	-- The tier whose purchase dialog is up (its index in DonationsCore.TIERS, 0 for none), and when it was pressed.
	Asking: Source<number>,
	AskedAt: Source<number>,
	-- The tier last thanked for (0 for none) and when.
	Thanked: Source<number>,
	ThankedAt: Source<number>,
	-- What this player has given in all and where it puts them on TOP DONATORS of all time (0 past the rows read).
	Total: Source<number>,
	Rank: Source<number>,
	-- This player, for their own head tag drawn as each tier would dress it: their name, what their tag shows
	-- (HeadTagController.Public; nil until the server has said) and whether they wear VIP.
	Name: string,
	Public: () -> Tag.TPublic?,
	IsVip: () -> boolean,
	Mark: () -> NameMarksCore.TMark?,
}

export type TActions = {
	Close: () -> (),
	Ask: (tier: number) -> (),
}

-- Px at 1080, from the panel's top left unless said otherwise.
local Layout = table.freeze({
	WIDTH = 1240,
	HEIGHT = 770,
	-- Its top: under Roblox's top bar on the user's phone (159 px tall at 1080), with room for its brackets.
	TOP = 172,
	-- The header, as every window's (Heading's Window title), and the rule under it.
	TITLE_ROW = Vector2.new(32, 48),
	RULE = Vector2.new(31, 96),
	-- The gold words on the header's right.
	INFO_RIGHT = 32,
	-- The pillars: PILLAR wide, GAP apart, standing on the floor at FLOOR_Y, the first PILLAR_H tall and each STEP
	-- taller than the last.
	PILLAR = 172,
	-- Wide enough that a pillar grown under the hand keeps its brackets off its neighbour's.
	GAP = 26,
	-- The staircase sits between the header's rule and the floor's line with SPACE to each from its brackets (8 px out
	-- once opened): the tallest pillar's top under the rule as the feet over the line. A hand grows a pillar only
	-- HOVER_PX from its foot (a share of the tallest's height carried its brackets onto the rule).
	SPACE = 22,
	HOVER_PX = 8,
	FLOOR_Y = 428,
	PILLAR_H = 200,
	STEP = 20,
	-- The floor's line this far under the pillars' feet: their brackets and SPACE.
	FLOOR_GAP = 30,
	-- A pillar's bill: its longest side, BILL_STEP more a step up, centred between BILL_TOP under the pillar's top
	-- and NAME_ROOM over its plate (its name's room), so a tall pillar has no empty band over its name.
	BILL = 84,
	BILL_STEP = 12,
	BILL_TOP = 22,
	NAME_ROOM = 42,
	-- The foot: the name plate's height, the price slab in it, the tracking of a card's name over it.
	BAND = 56,
	PRICE = Vector2.new(156, 44),
	PRICE_TEXT = 22,
	NAME_TRACKING = 2,
	-- What a donor gets, under the floor: a band REWARDS_H tall from REWARDS_Y, between the panel's sides less SIDE: the
	-- tag's plate TAG_W wide, then the three cards, REWARDS_GAP apart.
	REWARDS_Y = 480,
	REWARDS_H = 216,
	SIDE = 32,
	TAG_W = 480,
	REWARDS_GAP = 20,
	-- The words over the tag (its plate's top row), and the tag in it at TAG_SCALE of its own size (Tag.BOX).
	CAPTION_TEXT = 20,
	CAPTION_Y = 26,
	TAG_SCALE = 0.52,
	TAG_Y = 128,
	-- A reward card: its picture over its name (each its own longest side: the gun is wide and thin), its name over
	-- the band holding its tag.
	SHADES_PICTURE = 118,
	GOLD_PICTURE = 180,
	AURA_PICTURE = 118,
	REWARD_BAND = 52,
	REWARD_NAME_TEXT = 20,
	REWARD_TAG = 34,
	REWARD_TAG_TEXT = 20,
	-- A pillar's title: drawn at TITLE_TEXT, shrunk to TITLE_WIDTH where it is wider.
	TITLE_TEXT = 26,
	TITLE_WIDTH = 150,
	-- The check on a tier already reached, in its card's top right.
	CHECK = 34,
	CHECK_IN = 14,
	-- What you have given, under the rewards.
	STAND_Y = 732,
	STAND_TEXT = 28,
	-- The room round a piece inside the group that fades it, for glows and brackets (a CanvasGroup clips).
	MARGIN = 40,
})

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	SETTLED = 1.8,
	TITLE_DELAY = Shared.TITLE_DELAY,
	-- A bill lands POP bigger as its card does and settles over POP_SECONDS.
	POP = 0.28,
	POP_SECONDS = 0.5,
	-- Under the hand a bill swells by SWELL and tilts TILT degrees.
	SWELL = 0.12,
	TILT = 8,
	-- Every bill breathes, BREATH of its size over BREATH_SECONDS, each a little after the last.
	BREATH = 0.04,
	BREATH_SECONDS = 2.4,
	-- A thanked card's flash, and its bill's jump of JUMP px over JUMP_SECONDS.
	FLASH = 0.6,
	JUMP = 36,
	JUMP_SECONDS = 0.55,
	-- A card pressed goes in by PRESSED while its dialog is up.
	PRESSED = 0.94,
	-- A pillar rises RISE px out of the floor over its deal, a step of STAGGER after the one left of it.
	RISE = 60,
	STAGGER = 0.06,
	-- The line under the pillars comes in this long after the last pillar starts.
	LINES_LEAD = 0.08,
	-- The rewards rise in after the pillars, a step of STAGGER apart, from the floor's line's.
	REWARDS_LEAD = 0.04,
	-- The shades drop onto their card from SHADES_DROP px over it, decelerating over SHADES_DROP_SECONDS (as the meme's
	-- come down), and settle SHADES_SETTLE px past their rest; a light crosses the card every SHEEN_EVERY seconds.
	-- (inside the card and the room round it: the group that fades it clips anything further out)
	SHADES_DROP = 70,
	SHADES_DROP_SECONDS = 0.9,
	SHADES_SETTLE = 6,
	SHADES_SETTLE_SECONDS = 0.3,
	SHEEN_EVERY = 4.5,
	SHEEN_SECONDS = 0.9,
	-- The aura floats FLOAT px over FLOAT_SECONDS.
	FLOAT = 5,
	FLOAT_SECONDS = 2.8,
})

local Donate = {}

-- How far a Take button grows at a press's peak, as a share of its size (Hand's KINDS: its Lift and Pop past 1).
local PRESS_PEAK = 0.085
-- The donor title each tier gives (TitlesCore's, goal Donated at the tier's Robux), by the tier's index.
local TIER_TITLES = {} :: { TitlesCore.TTitle }
for index, tier in DonationsCore.TIERS do
	for _, entry in TitlesCore.TITLES do
		if entry.Goal.Kind == "Donated" and entry.Goal.Target == tier.Robux then TIER_TITLES[index] = entry end
	end
end

Donate.LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS
Donate.SETTLED = Timing.SETTLED

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		AutoLocalize = false,
		ZIndex = 3,
		props,
	})
end

-- His R$ price: Roblox's own glyph beside the amount.
local function price(robux: number): Frame
	return create("Frame")({
		Name = "Robux",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, Layout.PRICE_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 8,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 8),
		}),
		Components.Icon("Robux", {
			LayoutOrder = 1,
			Size = Components.GlyphBox(math.round(Layout.PRICE_TEXT * 0.95)),
			ZIndex = 8,
		}),
		label({
			LayoutOrder = 2,
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.PRICE_TEXT),
			TextSize = Layout.PRICE_TEXT,
			Text = Components.Commas(robux),
			ZIndex = 8,
		}),
	})
end

-- Tier `index`'s title as its look draws it, on the screen's clock, shrunk to TITLE_WIDTH where it is wider.
local function titleOf(state: TState, index: number, props: { [any]: any }): Frame
	local entry = TIER_TITLES[index]
	if not entry then return create("Frame")({ BackgroundTransparency = 1, props }) end
	local width = TitleText.Width(entry, Layout.TITLE_TEXT)

	return create("Frame")({
		Size = UDim2.fromOffset(Layout.TITLE_WIDTH, Layout.TITLE_TEXT * 2),
		BackgroundTransparency = 1,
		props,
		create("UIScale")({
			Scale = function()
				return math.min(1, Layout.TITLE_WIDTH / math.max(width(), 1))
			end,
		}),
		TitleText.Build(
			{ Title = entry, TextSize = Layout.TITLE_TEXT, Clock = state.Now, IsAnimated = state.IsOpen },
			{ AnchorPoint = Vector2.new(0.5, 0.5), Position = UDim2.fromScale(0.5, 0.5), ZIndex = 7 }
		),
	})
end

-- One tier's pillar, `size` big, its foot's middle at `foot` (px on the panel), rising in at `at` (seconds into the
-- open), its bill `bill` px.
local function pillar(
	state: TState,
	actions: TActions,
	index: number,
	tier: DonationsCore.TTier,
	foot: Vector2,
	size: Vector2,
	bill: number,
	at: number,
	elapsed: () -> number
): (CanvasGroup, Hand.TReaction)
	local accent = Theme.Rarities[tier.Rarity].Accent
	local isReached = derive(function(): boolean
		return state.Total() >= tier.Robux
	end)
	local isLive = derive(function(): boolean
		return tier.ProductId ~= 0 and state.Asking() == 0
	end)
	local hand = Hand.React("Take", isLive)
	-- Its growth from the foot is HOVER_PX at a press's peak, whatever its height.
	local share = Layout.HOVER_PX / (size.Y * PRESS_PEAK)
	local risen = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
	end)
	local faded = derive(function(): number
		if not state.IsOpen() then return 1 - ScreenMotion.Shown(false, elapsed()) end
		return 1 - Motion.Out(Progress(elapsed(), at, Shared.FADE))
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed(), at - Shared.IN + Shared.DEAL)
	end)
	local isAsking = derive(function(): boolean
		return state.Asking() == index
	end)
	local thanked = derive(function(): number
		if state.Thanked() ~= index then return 0 end
		return Motion.Fade(state.Now(), state.ThankedAt(), Timing.FLASH)
	end)
	local billScale = derive(function(): number
		local now = state.Now()
		local pop = if state.IsOpen()
			then Timing.POP * Motion.Bump(Progress(elapsed(), at + Shared.DEAL * 0.5, Timing.POP_SECONDS))
			else 0
		local phase = (now / Timing.BREATH_SECONDS + index * 0.13) % 1
		local breath = Timing.BREATH * math.sin(phase * 2 * math.pi)
		return 1 + pop + breath + Timing.SWELL * hand.Light()
	end)
	local billLift = derive(function(): number
		if state.Thanked() ~= index then return 0 end
		return Timing.JUMP * Motion.Bump(Progress(state.Now(), state.ThankedAt(), Timing.JUMP_SECONDS))
	end)

	local button = create("TextButton")({
		Name = "Button",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = UDim2.new(0.5, 0, 1, -Layout.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 4,
		Components.ButtonSounds,
		Activated = function()
			if not isLive() then return end
			hand.Commit()
			actions.Ask(index)
		end,
		hand.Events,
		-- A pillar grows from its foot, standing on the floor, by HOVER_PX at a press's peak whatever its height.
		create("UIScale")({
			Scale = function()
				local grown = 1 + (hand.Scale() - 1) * share
				return grown * (if isAsking() then Timing.PRESSED else 1)
			end,
		}),
		Components.Card({
			Accent = accent,
			Band = Layout.BAND,
			Brackets = hand.Rise,
			Tint = 0.4,
			Tall = true,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 4,
			Hand.WashLayer(hand, 6, 10),
			Components.Sheen(Hand.Sheen(hand, landed), 7, size.X / size.Y),
			-- The bill in a box of its own: it swells, tilts and jumps from its middle and moves nothing round it.
			create("Frame")({
				Name = "BillBox",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local middle = (Layout.BILL_TOP + size.Y - Layout.BAND - Layout.NAME_ROOM) / 2
					return UDim2.fromOffset(size.X / 2, math.round(middle - billLift()))
				end,
				Size = UDim2.fromOffset(bill, bill),
				BackgroundTransparency = 1,
				ZIndex = 6,
				Components.Picture(tier.Picture, {
					Name = "Bill",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = Components.PictureBox(bill),
					Rotation = function()
						return -Timing.TILT * hand.Light()
					end,
					ZIndex = 6,
					create("UIScale")({ Scale = billScale }),
				}),
			}),
			titleOf(state, index, {
				Name = "TierTitle",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 1, -Layout.BAND - 22),
				ZIndex = 7,
			}),
			-- Reached already: a check in the card's corner.
			Components.Picture(EIcons.Check, {
				Name = "Reached",
				AnchorPoint = Vector2.new(1, 0),
				Position = UDim2.new(1, -Layout.CHECK_IN, 0, Layout.CHECK_IN),
				Size = Components.PictureBox(Layout.CHECK),
				ImageColor3 = accent,
				Visible = isReached,
				ZIndex = 8,
			}),
			Components.Slab({ Kind = if tier.ProductId ~= 0 then "Go" else "Off" }, {
				Name = "Price",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 1, -Layout.BAND / 2),
				Size = UDim2.fromOffset(Layout.PRICE.X, Layout.PRICE.Y),
				ZIndex = 7,
				price(tier.Robux),
			}),
			-- The thanks: white over the pillar, gone in FLASH.
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BackgroundTransparency = function()
					return 1 - 0.6 * thanked()
				end,
				Visible = function()
					return thanked() > 0
				end,
				ZIndex = 9,
				create("UICorner")({ CornerRadius = UDim.new(0, 14) }),
			}),
		}),
	})

	-- Its group stands on the floor: it rises out of it as it comes in.
	return create("CanvasGroup")({
		Name = `Tier{index}`,
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.fromOffset(foot.X, foot.Y + Layout.MARGIN + math.round(Timing.RISE * (1 - risen())))
		end,
		Size = UDim2.fromOffset(size.X + 2 * Layout.MARGIN, size.Y + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = faded,
		Visible = function()
			return faded() < 1
		end,
		ZIndex = 4,
		button,
	}),
		hand
end

-- What a tag shows before the server has said (the preview still wears the tier's title and bill).
local NO_PUBLIC = table.freeze({ Level = 1, ClassId = 1, Kills = 0, BestWave = 0, Gems = 0, Title = 0 })

-- A piece of the rewards band in `rect` (px on the screen), rising out of the band and fading in as the pillars do from
-- `at` seconds into the open: a group with MARGIN round it for glows and brackets (a CanvasGroup clips).
local function rising(state: TState, elapsed: () -> number, at: number, rect: Rect, child: Instance): CanvasGroup
	local risen = derive(function(): number
		return ScreenMotion.Piece(state.IsOpen(), elapsed(), at)
	end)
	local faded = derive(function(): number
		if not state.IsOpen() then return 1 - ScreenMotion.Shown(false, elapsed()) end
		return 1 - Motion.Out(Progress(elapsed(), at, Shared.FADE))
	end)
	return create("CanvasGroup")({
		Name = child.Name,
		Position = function()
			local rise = math.round(Timing.RISE * (1 - risen()))
			return UDim2.fromOffset(rect.Min.X - Layout.MARGIN, rect.Min.Y - Layout.MARGIN + rise)
		end,
		Size = UDim2.fromOffset(rect.Width + 2 * Layout.MARGIN, rect.Height + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = faded,
		Visible = function()
			return faded() < 1
		end,
		ZIndex = 4,
		child,
	})
end

-- The player's own head tag dressed as tier `preview()` would dress it: its title on top, its bill after the name.
-- A change of tier stamps the title down and punches the bill in, as the real tag does when either changes.
local function tagPlate(state: TState, preview: () -> number, size: Vector2): Frame
	local public = derive(function(): Tag.TPublic?
		local shown = table.clone(state.Public() or NO_PUBLIC)
		local entry = TIER_TITLES[preview()]
		shown.Title = if entry then entry.Id else 0
		return shown
	end)
	local tag = Tag.Build(state.Name, public, state.IsVip, state.Mark, preview, state.Now, state.IsOpen)
	-- Dealt in each time the screen opens.
	vide.effect(function()
		if not state.IsOpen() then return end
		vide.untrack(function()
			tag.Arrive(false)
		end)
	end)

	return Components.DarkPlate({}, {
		Name = "TagPlate",
		Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		Lettered.Words({
			Name = "Caption",
			Text = "ON YOUR HEAD TAG",
			Size = Layout.CAPTION_TEXT,
			Color = Palette.White,
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(20, Layout.CAPTION_Y),
			ZIndex = 5,
		}),
		Lettered.Amount({
			Name = "From",
			Before = "FROM",
			Lead = "Robux",
			Text = function()
				return Components.Commas(DonationsCore.TIERS[preview()].Robux)
			end,
			Size = Layout.CAPTION_TEXT,
			Color = Palette.Gold,
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.fromOffset(size.X - 20, Layout.CAPTION_Y),
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "Tag",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(size.X / 2, Layout.TAG_Y),
			Size = UDim2.fromOffset(Tag.BOX.X, Tag.BOX.Y),
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIScale")({ Scale = Layout.TAG_SCALE }),
			tag.Frame,
		}),
	})
end

export type TReward = {
	Name: string,
	Picture: string,
	-- The picture's longest side, px.
	PictureSize: number,
	Accent: Color3,
	-- Its tag's words: who it is for, or YOURS once it is.
	For: string,
	-- A currency's mark before them, when they are an amount.
	ForLead: string?,
	IsOwned: () -> boolean,
	-- How far the picture is over its rest (px, down positive) and its size against its rest (nil: as it is), by the
	-- screen's clock.
	Lift: () -> number,
	Swell: (() -> number)?,
	-- A Components.Sheen's travel across the card.
	Sheen: () -> number,
}

-- A reward's card: its picture over its name, its tag on the band.
local function rewardCard(spec: TReward, size: Vector2): Frame
	local pictureY = (size.Y - Layout.REWARD_BAND - Layout.NAME_ROOM) / 2 + 6

	return Components.Card({
		Accent = spec.Accent,
		Band = Layout.REWARD_BAND,
		Tint = 0.4,
		Tall = true,
	}, {
		Name = spec.Name,
		Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
		Size = UDim2.fromOffset(size.X, size.Y),
		ZIndex = 4,
		Components.Sheen(spec.Sheen, 7, size.X / size.Y),
		Components.Picture(spec.Picture, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(size.X / 2, math.round(pictureY + spec.Lift()))
			end,
			Size = Components.PictureBox(spec.PictureSize),
			ZIndex = 6,
			create("UIScale")({ Scale = spec.Swell or 1 }),
		}),
		Lettered.Tracked({
			Text = string.upper(spec.Name),
			Size = Layout.REWARD_NAME_TEXT,
			Tracking = Layout.NAME_TRACKING,
			Color = spec.Accent,
			Name = "RewardName",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -Layout.REWARD_BAND - 22),
			ZIndex = 7,
		}),
		Components.Tag({
			Text = function()
				return if spec.IsOwned() then "YOURS" else spec.For
			end,
			Icon = spec.ForLead,
			HasIcon = function(): boolean
				return not spec.IsOwned()
			end,
			Accent = function()
				return if spec.IsOwned() then Palette.Green else spec.Accent
			end,
			IsInk = true,
			Height = Layout.REWARD_TAG,
			TextSize = Layout.REWARD_TAG_TEXT,
		}, {
			Name = "For",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -Layout.REWARD_BAND / 2),
			ZIndex = 8,
		}),
	})
end

-- The screen, built once.
function Donate.Build(state: TState, actions: TActions): { Instance }
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	local titleSlide = derive(function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
	end)
	local titleShown = derive(function(): number
		if not state.IsOpen() then return 1 end
		return ScreenMotion.Shown(true, elapsed(), Timing.TITLE_DELAY)
	end)
	local ruleDrawn = derive(function(): number
		return ScreenMotion.Rule(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
	end)
	local exitGone = derive(function(): number
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
	end)
	local linesAt = ScreenMotion.Deal(0, 1, #DonationsCore.TIERS, Timing.STAGGER) + Timing.LINES_LEAD
	local linesFaded = derive(function(): number
		if not state.IsOpen() then return 1 - shown() end
		return 1 - Motion.Out(Progress(elapsed(), linesAt, Shared.FADE))
	end)
	-- The total counts up as the lines come in.
	local counted = derive(function(): number
		return ScreenMotion.Count(state.IsOpen(), elapsed(), linesAt)
	end)

	local corner = Vector2.new((1920 - Layout.WIDTH) / 2, Layout.TOP)
	local count = #DonationsCore.TIERS
	local rowWidth = count * Layout.PILLAR + (count - 1) * Layout.GAP
	local left = corner.X + (Layout.WIDTH - rowWidth) / 2

	-- The pillars and the rewards are built each on a turn of its own.
	local pillars = {}
	local hands = {}
	local handCount = vide.source(0)
	for index, tier in DonationsCore.TIERS do
		local foot = Vector2.new(
			left + (index - 1) * (Layout.PILLAR + Layout.GAP) + Layout.PILLAR / 2,
			corner.Y + Layout.FLOOR_Y
		)
		local size = Vector2.new(Layout.PILLAR, Layout.PILLAR_H + (index - 1) * Layout.STEP)
		local bill = Layout.BILL + (index - 1) * Layout.BILL_STEP
		local at = ScreenMotion.Deal(0, 1, index, Timing.STAGGER)
		pillars[index] = Kept.Part(function(): Instance
			local piece
			piece, hands[index] = pillar(state, actions, index, tier, foot, size, bill, at, elapsed)
			handCount(vide.untrack(handCount) + 1)
			return piece
		end)
	end

	-- The tier the rewards show: the pillar under the hand, else the next one up from what this player has given (the
	-- top one once every tier is reached).
	local preview = derive(function(): number
		handCount()
		for index, hand in hands do
			if hand.IsHovered() then return index end
		end
		return math.min(DonationsCore.ReachedOf(state.Total()) + 1, #DonationsCore.TIERS)
	end)
	local rewards = {}
	local top = corner.Y + Layout.REWARDS_Y
	local cardWidth = (Layout.WIDTH - 2 * Layout.SIDE - Layout.TAG_W - 3 * Layout.REWARDS_GAP) / 3
	local tagSize = Vector2.new(Layout.TAG_W, Layout.REWARDS_H)
	local cardSize = Vector2.new(cardWidth, Layout.REWARDS_H)
	local function rect(x: number, size: Vector2): Rect
		return Rect.new(corner.X + x, top, corner.X + x + size.X, top + size.Y)
	end
	local function rewardAt(order: number): number
		return linesAt + Timing.REWARDS_LEAD + order * Timing.STAGGER
	end
	rewards[1] = Kept.Part(function(): Instance
		return rising(state, elapsed, rewardAt(0), rect(Layout.SIDE, tagSize), tagPlate(state, preview, tagSize))
	end)
	-- The shades come down onto their card as the meme's do, settle a hair past their rest, and catch a light now and then.
	local shadesAt = rewardAt(1)
	local shadesX = Layout.SIDE + Layout.TAG_W + Layout.REWARDS_GAP
	rewards[2] = Kept.Part(function(): Instance
		return rising(
			state,
			elapsed,
			shadesAt,
			rect(shadesX, cardSize),
			rewardCard({
				Name = "Donor Shades",
				Picture = EIcons.LookDonorShades,
				PictureSize = Layout.SHADES_PICTURE,
				Accent = Theme.Rarities.Legendary.Accent,
				For = "EVERY DONOR",
				IsOwned = function(): boolean
					return DonationsCore.ReachedOf(state.Total()) > 0
				end,
				Lift = function(): number
					local into = elapsed() - shadesAt - Shared.DEAL * 0.5
					if not state.IsOpen() or into >= Timing.SHADES_DROP_SECONDS + Timing.SHADES_SETTLE_SECONDS then
						return 0
					end
					if into < 0 then return -Timing.SHADES_DROP end
					if into < Timing.SHADES_DROP_SECONDS then
						return -Timing.SHADES_DROP * (1 - Motion.Decelerate(into / Timing.SHADES_DROP_SECONDS))
					end
					local settle = (into - Timing.SHADES_DROP_SECONDS) / Timing.SHADES_SETTLE_SECONDS
					return Timing.SHADES_SETTLE * math.sin(math.pi * settle)
				end,
				Sheen = function(): number
					local since = (state.Now() - state.ToggledAt()) % Timing.SHEEN_EVERY
					return math.clamp(since / Timing.SHEEN_SECONDS, 0, 1)
				end,
			}, cardSize)
		)
	end)

	rewards[3] = Kept.Part(function(): Instance
		return rising(
			state,
			elapsed,
			rewardAt(2),
			rect(shadesX + cardWidth + Layout.REWARDS_GAP, cardSize),
			rewardCard({
				Name = "Gold Weapons",
				Picture = EIcons.WeaponAk47Gold,
				PictureSize = Layout.GOLD_PICTURE,
				Accent = Palette.Gold,
				For = Components.Commas(DonationsCore.GOLD_ROBUX),
				ForLead = "Robux",
				IsOwned = function(): boolean
					return state.Total() >= DonationsCore.GOLD_ROBUX
				end,
				Lift = function(): number
					return Timing.FLOAT * math.sin(state.Now() * 2 * math.pi / Timing.FLOAT_SECONDS + 2)
				end,
				Sheen = function(): number
					local since = (state.Now() - state.ToggledAt() + Timing.SHEEN_EVERY / 4) % Timing.SHEEN_EVERY
					return math.clamp(since / Timing.SHEEN_SECONDS, 0, 1)
				end,
			}, cardSize)
		)
	end)

	rewards[4] = Kept.Part(function(): Instance
		return rising(
			state,
			elapsed,
			rewardAt(3),
			rect(shadesX + 2 * (cardWidth + Layout.REWARDS_GAP), cardSize),
			rewardCard({
				Name = "Money Aura",
				Picture = EIcons.AuraMoney,
				PictureSize = Layout.AURA_PICTURE,
				Accent = Theme.Rarities.Mythic.Accent,
				For = "#1 DONOR ONLY",
				IsOwned = function(): boolean
					return state.Rank() == 1
				end,
				Lift = function(): number
					return Timing.FLOAT * math.sin(state.Now() * 2 * math.pi / Timing.FLOAT_SECONDS)
				end,
				-- Breathing a beat after its float.
				Swell = function(): number
					return 1 + Timing.BREATH * math.sin(state.Now() * 2 * math.pi / Timing.FLOAT_SECONDS + 1.3)
				end,
				Sheen = function(): number
					local since = (state.Now() - state.ToggledAt() + Timing.SHEEN_EVERY / 2) % Timing.SHEEN_EVERY
					return math.clamp(since / Timing.SHEEN_SECONDS, 0, 1)
				end,
			}, cardSize)
		)
	end)

	local chrome = create("CanvasGroup")({
		Name = "Chrome",
		Position = UDim2.fromOffset(corner.X - Layout.MARGIN, corner.Y - Layout.MARGIN),
		Size = UDim2.fromOffset(Layout.WIDTH + 2 * Layout.MARGIN, Layout.HEIGHT + 2 * Layout.MARGIN),
		BackgroundTransparency = 1,
		GroupTransparency = function()
			return 1 - shown()
		end,
		Components.Panel({ Brackets = true, Tall = true, Glow = Palette.Pink, Stroke = Palette.Pink }, {
			Name = "Panel",
			Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
			Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
			Components.Sheen(landed, 3, Layout.WIDTH / Layout.HEIGHT),
			create("Frame")({
				Name = "Header",
				Size = UDim2.new(1, 0, 0, Layout.RULE.Y),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 2,
				Heading.Title("Window", {
					Text = "DONATE",
					Glyph = EIcons.DonateBill,
					Slide = titleSlide,
					Shown = titleShown,
				}, {
					Position = UDim2.fromOffset(Layout.TITLE_ROW.X, Layout.TITLE_ROW.Y),
				}),
				Heading.Info({
					Text = "SUPPORT THE GAME AND CLIMB TOP DONATORS",
					Glyph = EIcons.Trophy,
					Slide = titleSlide,
					Shown = titleShown,
				}, {
					Position = UDim2.fromOffset(Layout.WIDTH - Layout.INFO_RIGHT, Layout.TITLE_ROW.Y),
				}),
			}),
			Heading.Rule({ Width = Layout.WIDTH - 2 * Layout.RULE.X, Drawn = ruleDrawn }, {
				Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
				ZIndex = 2,
			}),
		}),
	})

	local lines = create("CanvasGroup")({
		Name = "Lines",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = UDim2.fromOffset(corner.X, corner.Y + Layout.STAND_Y),
		Size = UDim2.fromOffset(Layout.WIDTH, Layout.STAND_TEXT + 16),
		BackgroundTransparency = 1,
		GroupTransparency = linesFaded,
		ZIndex = 3,
		-- Nothing given yet, a sentence; else what was given after Roblox's mark, and their place on the board.
		create("Frame")({
			Name = "Stand",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, Layout.STAND_TEXT + 6),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 8),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			label({
				LayoutOrder = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STAND_TEXT + 6),
				TextSize = Layout.STAND_TEXT,
				Text = function()
					return Translate.T(if state.Total() <= 0 then "YOU HAVE NOT DONATED YET" else "YOU HAVE DONATED")
				end,
			}),
			Components.Icon("Robux", {
				LayoutOrder = 2,
				Size = Components.GlyphBox(Layout.STAND_TEXT),
				ImageColor3 = Palette.Gold,
				Visible = function(): boolean
					return state.Total() > 0
				end,
				ZIndex = 3,
			}),
			label({
				LayoutOrder = 3,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.STAND_TEXT + 6),
				TextSize = Layout.STAND_TEXT,
				RichText = true,
				Visible = function(): boolean
					return state.Total() > 0
				end,
				Text = function()
					local gold = Palette.Gold:ToHex()
					local robux = Components.Commas(math.round(state.Total() * counted()))
					local given = `<font color='#{gold}'>{robux}</font>`
					local rank = state.Rank()
					if rank <= 0 then return given end
					local place = Translate.F(
						"<font color='#{gold}'>#{rank}</font> ON {board}",
						{ gold = gold, rank = rank, board = Translate.T(LeaderboardsCore.TITLES.Donations) }
					)
					return `{given}  ·  {place}`
				end,
			}),
		}),
	})

	-- The floor the pillars stand on, drawn out with the header's rule.
	local floor = Heading.Rule({ Width = rowWidth + 40, Drawn = ruleDrawn }, {
		Position = UDim2.fromOffset(left - 20, corner.Y + Layout.FLOOR_Y + Layout.FLOOR_GAP),
		ZIndex = 3,
	})

	return {
		-- Modal: in first person the engine holds the mouse at the centre unless a visible button says otherwise.
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Modal = true,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
			Activated = actions.Close,
		}),
		create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({ Scale = state.Scale }),
			create("Frame")({
				Name = "Window",
				Position = function()
					return UDim2.fromOffset(0, math.round(drop()))
				end,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				-- A press on the panel stops here. A Frame lets it through to the dim, which would shut the screen.
				create("TextButton")({
					Name = "Sink",
					Position = UDim2.fromOffset(corner.X, corner.Y),
					Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
					BackgroundTransparency = 1,
					AutoButtonColor = false,
					Text = "",
				}),
				chrome,
				floor,
				pillars,
				rewards,
				lines,
			}),
			ExitButton.Build(exitGone, actions.Close),
		}),
	}
end

return Donate
