--!nonstrict
-- The donate screen, opened from TOP DONATORS (its DONATE, or the prompt at the #1 donor's plinth): a window of the
-- lobby panels' look holding the tiers (DonationsCore.TIERS) as a staircase, one pillar a tier, each taller than the
-- last from 10 Robux on the left to a million on the right, so giving more reads as climbing toward #1: each pillar its
-- tier's bill standing on top, bigger a step up, its name and its price on his green slab at its foot, the rarity
-- ladder's colours from grey to red. Under them, what this player has given and where it puts them.
--
-- The window drops in and the pillars rise out of its floor one after another, left to right, each bill landing big
-- and settling as its pillar catches the light; under the hand a pillar rises and its bill swells and tilts. Pressed,
-- the pillar goes in and holds while Roblox's purchase dialog is up; thanked (the donation granted), it flashes and its
-- bill jumps. Closed by EXIT or a click on the dim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DonationsCore = require(ReplicatedStorage.GlobalShared.Core.DonationsCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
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
}

export type TActions = {
	Close: () -> (),
	Ask: (tier: number) -> (),
}

-- Px at 1080, from the panel's top left unless said otherwise.
local Layout = table.freeze({
	WIDTH = 1240,
	HEIGHT = 594,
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
	FLOOR_Y = 472,
	PILLAR_H = 226,
	STEP = 24,
	-- The floor's line this far under the pillars' feet: their brackets and SPACE.
	FLOOR_GAP = 30,
	-- A pillar's bill: its longest side, BILL_STEP more a step up, centred between BILL_TOP under the pillar's top
	-- and NAME_ROOM over its plate (its name's room), so a tall pillar has no empty band over its name.
	BILL = 92,
	BILL_STEP = 12,
	BILL_TOP = 22,
	NAME_ROOM = 42,
	-- The foot: the name plate's height, the price slab in it, the name just over it.
	BAND = 56,
	PRICE = Vector2.new(156, 44),
	PRICE_TEXT = 22,
	NAME_TEXT = 22,
	NAME_TRACKING = 2,
	-- What you have given, under the floor.
	STAND_Y = 546,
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
})

local Donate = {}

-- How far a Take button grows at a press's peak, as a share of its size (Hand's KINDS: its Lift and Pop past 1).
local PRESS_PEAK = 0.085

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
): CanvasGroup
	local accent = Theme.Rarities[tier.Rarity].Accent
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
			Components.Tracked(tier.Name, Layout.NAME_TEXT, Layout.NAME_TRACKING, Font.Display, {
				Name = "TierName",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 1, -Layout.BAND - 22),
				ZIndex = 7,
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

	local corner = Vector2.new((1920 - Layout.WIDTH) / 2, (1080 - Layout.HEIGHT) / 2 - 20)
	local count = #DonationsCore.TIERS
	local rowWidth = count * Layout.PILLAR + (count - 1) * Layout.GAP
	local left = corner.X + (Layout.WIDTH - rowWidth) / 2

	local pillars = {}
	for index, tier in DonationsCore.TIERS do
		local foot = Vector2.new(
			left + (index - 1) * (Layout.PILLAR + Layout.GAP) + Layout.PILLAR / 2,
			corner.Y + Layout.FLOOR_Y
		)
		local size = Vector2.new(Layout.PILLAR, Layout.PILLAR_H + (index - 1) * Layout.STEP)
		local bill = Layout.BILL + (index - 1) * Layout.BILL_STEP
		local at = ScreenMotion.Deal(0, 1, index, Timing.STAGGER)
		pillars[index] = pillar(state, actions, index, tier, foot, size, bill, at, elapsed)
	end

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
		label({
			Name = "Stand",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, -80, 0, Layout.STAND_TEXT + 6),
			TextSize = Layout.STAND_TEXT,
			RichText = true,
			Text = function()
				local total = math.round(state.Total() * counted())
				if state.Total() <= 0 then return "YOU HAVE NOT DONATED YET" end
				local gold = Palette.Gold:ToHex()
				local given = `YOU HAVE DONATED <font color="#{gold}">{Components.Commas(total)} ROBUX</font>`
				local rank = state.Rank()
				if rank <= 0 then return given end
				return `{given}  ·  <font color="#{gold}">#{rank}</font> ON {LeaderboardsCore.TITLES.Donations}`
			end,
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
				lines,
			}),
			ExitButton.Build(exitGone, actions.Close),
		}),
	}
end

return Donate
