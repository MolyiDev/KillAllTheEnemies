--!nonstrict
-- The orders screen on his 1920 x 1080: the lobby dimmed as every lobby screen dims it, the board's panel with its
-- DAILY / WEEKLY / ACHIEVEMENTS tabs and the time until new orders, the board's five orders side by side (Card) or
-- the achievements' page (AchievementsController), and EXIT. The
-- HUD's Gems counter and level plate stay up over it: an order's Gems and XP fly into them. The panel arrives first and
-- its cards grow in along the wave (a board never seen is dealt instead, Card); its header is every tabbed screen's
-- (TabBar).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local Card = require(script.Parent.Card)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Progress = Motion.Progress
local CardLayout = Parts.Card

local CARDS_WIDTH = OrdersCore.BOARD_SIZE * CardLayout.SIZE.X + (OrdersCore.BOARD_SIZE - 1) * CardLayout.GAP
-- In px at 1080 from the screen's top left: a panel wide enough for five tall cards side by side, 26 px of panel round
-- them, its foot clear of EXIT.
local Layout = table.freeze({
	PANEL = Vector2.new((1920 - CARDS_WIDTH) / 2 - 26, Parts.PANEL_TOP),
	PANEL_SIZE = Vector2.new(CARDS_WIDTH + 52, 730),
	-- The cards stand 18 px under the header's rule.
	CARDS = Vector2.new((1920 - CARDS_WIDTH) / 2, Parts.PANEL_TOP + TabBar.Layout.RULE_Y + 18),
})

local Timing = table.freeze({
	DIM = ScreenMotion.Timing.DIM,
	-- The old board's cards shrink away over this as another is picked, then the new one's grow in.
	SWEEP = 0.12,
})

local lift = Parts.Lift

local Screen = {}

-- How long an open's gestures take, for the controller's clock.
Screen.OPEN_SECONDS = ScreenMotion.Timing.SETTLED

-- The panel: it fades as one picture in a group with room for its shadow.
local function panel(state: Types.TOrdersState, elapsed: () -> number): Frame
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local faded = Parts.Faded(state, elapsed, 0)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	local margin = 40
	local origin = Layout.PANEL

	return create("CanvasGroup")({
		Name = "Chrome",
		Position = function()
			return UDim2.fromOffset(origin.X - margin, origin.Y - lift() - margin + math.round(drop()))
		end,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X + 2 * margin, Layout.PANEL_SIZE.Y + lift() + 2 * margin)
		end,
		BackgroundTransparency = 1,
		GroupTransparency = faded,
		ZIndex = 2,
		Components.Panel({ Brackets = true, Tall = true }, {
			Name = "Panel",
			Position = UDim2.fromOffset(margin, margin),
			Size = function()
				return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
			end,
			Components.Sheen(landed, 3, Layout.PANEL_SIZE.X / Layout.PANEL_SIZE.Y),
		}),
	})
end

-- One board's five cards, for vide.switch: grown in along the wave when the board comes up and shrunk away when
-- another does.
local function page(state: Types.TOrdersState, actions: Types.TOrdersActions, board: number, present: () -> boolean)
	-- When this page's cards start growing in: the later of the open and the pick of the board.
	local builtAt = UiClock.Now()
	actions.Stir(Screen.OPEN_SECONDS)
	local base = derive(function(): number
		return math.max(state.OpenedAt(), builtAt + Timing.SWEEP - ScreenMotion.Timing.DEAL_DELAY)
	end)
	local away = derive(function(): number
		if present() then return 0 end
		return Progress(state.Now(), state.BoardAt(), Timing.SWEEP)
	end)

	local cards = table.create(OrdersCore.BOARD_SIZE)
	for slot = 1, OrdersCore.BOARD_SIZE do
		local middle = Vector2.new(
			(slot - 1) * (CardLayout.SIZE.X + CardLayout.GAP) + CardLayout.SIZE.X / 2,
			CardLayout.SIZE.Y / 2
		)
		-- One a turn, in the wave's order: the five in one frame held a phone for 300 to 580 ms at the open and each tab.
		cards[slot] = Kept.Part(function(): { Instance }
			return Card.Build(state, actions, board, slot, middle, {
				Grow = function(): number
					-- They leave with everything else as the screen shuts (Screen.Build's Content).
					if not state.IsOpen() then return 1 end
					return Progress(state.Now(), ScreenMotion.Deal(base(), 1, slot), ScreenMotion.Timing.DEAL)
				end,
				Away = away,
			})
		end)
	end

	return create("Frame")({
		Name = OrdersCore.BOARDS[board],
		Position = function()
			local room = lift()
			return UDim2.fromOffset(Layout.CARDS.X, Layout.CARDS.Y - room + math.round(room / 2))
		end,
		Size = UDim2.fromOffset(CARDS_WIDTH, CardLayout.SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		cards,
	}),
		Timing.SWEEP + 0.02
end

-- The seconds until board `index` is dealt again.
local function secondsLeftOf(state: Types.TOrdersState, index: number): number
	if index == state.Board() then return state.SecondsLeft() end
	local view = state.Boards()[index]
	return if view then math.max(0, math.ceil(view.EndsAt - os.clock())) else 0
end

function Screen.Build(
	state: Types.TOrdersState,
	actions: Types.TOrdersActions,
	achievements: Types.TAchievementsTab
): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	-- What stands on the panel (its header, the cards) comes and goes with it: its drop and its fade both ways.
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local pages = {}
	for board in OrdersCore.BOARDS do
		pages[board] = function(present)
			return page(state, actions, board, present)
		end
	end
	pages[Parts.ACHIEVEMENTS] = function(present)
		return achievements.BuildPage({
			Panel = Layout.PANEL,
			PanelSize = Layout.PANEL_SIZE,
			Lift = lift,
			Cards = Layout.CARDS,
		}, present)
	end

	return {
		-- Past the screen's edges whatever its shape, and it takes the clicks the pieces do not: this is a page, so a
		-- click on nothing shuts nothing.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * (1 - dimFaded())
			end,
		}),
		panel(state, elapsed),
		Components.FadeGroup("Content", shown, {
			Position = function()
				return UDim2.fromOffset(0, math.round(drop()))
			end,
			Size = UDim2.fromScale(1, 1),
			ZIndex = 3,
		}, {
			TabBar.Build({
				Tabs = {
					{ Word = "DAILY", Glyph = EIcons.Scroll, Gesture = "Hop" },
					{ Word = "WEEKLY", Glyph = EIcons.Star, Gesture = "Turn" },
					{ Word = "ACHIEVEMENTS", Glyph = EIcons.Trophy, Gesture = "Hop" },
				},
				Picked = state.Board,
				PickedAt = state.BoardAt,
				Pick = actions.PickBoard,
				IsOpen = state.IsOpen,
				OpenedAt = state.OpenedAt,
				Now = state.Now,
				Elapsed = elapsed,
				Origin = function(): Vector2
					return Vector2.new(Layout.PANEL.X, Layout.PANEL.Y - lift())
				end,
				Width = Layout.PANEL_SIZE.X,
				-- Each board's own clock, so the words going out keep their board's time.
				Info = function(index: number): string
					if index == Parts.ACHIEVEMENTS then
						return Translate.F(
							"{done} / {total} DONE",
							{ done = achievements.DoneCount(), total = AchievementsCore.COUNT }
						)
					end
					local earlier = state.EarlierGot()[index] or 0
					if earlier == 1 then return Translate.T("1 EARLIER ORDER PAID") end
					if earlier > 1 then return Translate.F("{count} EARLIER ORDERS PAID", { count = earlier }) end
					return Translate.F("NEW ORDERS IN {time}", { time = formatCountdown(secondsLeftOf(state, index)) })
				end,
				HasRule = true,
				-- A tab with something to get.
				IsWaiting = function(index: number): boolean
					if index == Parts.ACHIEVEMENTS then return achievements.UnseenCount() > 0 end
					return Parts.UnseenCount(state.Boards()[index]) > 0
				end,
				-- On a pad the tabs stand right of LB's picture, inside the panel.
				Shift = Components.PadTabShift(),
			}),
			create("Frame")({
				Name = "Cards",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				vide.switch(state.Board)(pages),
			}),
		}),
		ExitButton.Build(
			derive(function(): number
				return ScreenMotion.Gone(state.IsOpen(), elapsed())
			end),
			actions.Close
		),
		achievements.BuildStage(),
	}
end

return Screen
