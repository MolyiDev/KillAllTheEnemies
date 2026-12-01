--!nonstrict
-- The quests screen on his 1920 x 1080 (UIMatt.md, Quests - Daily / Weekly): the lobby dimmed as his lobby screens dim
-- it, the board's panel with its DAILY / WEEKLY tabs and reset clock, the board's five quests (Card), CLAIM ALL, and
-- EXIT. The HUD's Gems pill stays up over it as the screen's balance. The panel arrives first, its cards are dealt onto
-- it one under another, then CLAIM ALL; EXIT comes in with the panel. Its header is every tabbed screen's (TabBar).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local Card = require(script.Parent.Card)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label

-- His drawn rects in px at 1080, from the screen's top left.
local Layout = table.freeze({
	-- The Mutation Lab's and the daily screen's left and width, so the three windows stand in one place.
	PANEL = Vector2.new(301, Parts.PANEL_TOP),
	PANEL_SIZE = Vector2.new(1318, 772),
	-- The first card stands under the header's rule as the daily screen's first row stands under its own: 16 px.
	CARDS = Vector2.new(327, Parts.PANEL_TOP + TabBar.Layout.RULE_Y + 16),
	-- Every screen's primary slab: 78 px (a 72 px face in its rim), its word 30 letter-spaced, its glyph 30; the bottom
	-- his 917.
	CLAIM_ALL = Vector2.new(327, 839),
	CLAIM_ALL_SIZE = Vector2.new(1266, 78),
	CLAIM_ALL_TEXT = 30,
	CLAIM_ALL_CHECK = 30,
})

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- The cards grow onto their places one under another as the panel settles, and as a board is picked; the old
	-- board's shrink away first.
	DEAL_DELAY = Shared.DEAL_DELAY,
	DEAL_STAGGER = Shared.DEAL_STAGGER,
	DEAL = Shared.DEAL,
	SWEEP = 0.12,
	-- CLAIM ALL drops in under the last card, top to bottom (ScreenMotion).
	BOTTOM_DELAY = ScreenMotion.Deal(0, QuestsCore.BOARD_SIZE + 1),
	BOTTOM_DROP = Shared.PIECE_DROP,
	-- A press on CLAIM ALL moves it by its width, so it takes this share of a button's reach, and goes in this much
	-- while the server is asked.
	CLAIM_ALL_REACH = 1 / 3,
	CLAIM_ALL_WIND = 0.02,
	-- CLAIM ALL's idle light: one crossing a period, half a period off the cards' own.
	IDLE_PERIOD = 2.6,
	IDLE_OFFSET = 1.3,
	IDLE_CROSS = 0.7,
	-- A count changing punches CLAIM ALL's number.
	COUNT_PERIOD = 0.3,
	COUNT_DAMPING = 0.5,
	COUNT_PUNCH = 0.35,
})

local lift = Parts.Lift

local Screen = {}

-- How long a board's deal and its bars' fill take, for the controller's clock.
Screen.DEAL_SECONDS = Timing.DEAL_DELAY
	+ Timing.SWEEP
	+ Timing.DEAL_STAGGER * (QuestsCore.BOARD_SIZE - 1)
	+ Timing.DEAL
	+ Card.FILL_SECONDS
	+ 0.4

-- The panel: it fades as one picture in a group with room for its shadow.
local function panel(state: Types.TQuestsState, elapsed: () -> number): Frame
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
		Components.Panel({ Brackets = true, Tall = true, Wide = true }, {
			Name = "Panel",
			Position = UDim2.fromOffset(margin, margin),
			Size = function()
				return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
			end,
			Components.Sheen(landed, 3, Layout.PANEL_SIZE.X / Layout.PANEL_SIZE.Y),
		}),
	})
end

-- One board's five cards, for vide.switch: dealt in when the board comes up and shrunk away when another does.
local function page(state: Types.TQuestsState, actions: Types.TQuestsActions, board: number, present: () -> boolean)
	-- When this page's cards start growing in: the later of the open and the pick of the board.
	local builtAt = UiClock.Now()
	actions.Stir(Screen.DEAL_SECONDS)
	-- A column, so the wave runs down it from the top (ScreenMotion.Deal).
	local function startsAt(order: number): number
		return ScreenMotion.Deal(math.max(state.OpenedAt(), builtAt + Timing.SWEEP - Timing.DEAL_DELAY), order)
	end
	local function dealt(order: number): () -> number
		return derive(function(): number
			if not present() then return 1 - Motion.Accelerate(Progress(state.Now(), state.BoardAt(), Timing.SWEEP)) end
			-- They leave with everything else as the screen shuts (Screen.Build's Content).
			if not state.IsOpen() then return 1 end
			return Progress(state.Now(), startsAt(order), Timing.DEAL)
		end)
	end
	local function landsAt(order: number): () -> number
		return derive(function(): number
			return startsAt(order) + Timing.DEAL
		end)
	end

	local cards = table.create(QuestsCore.BOARD_SIZE)
	for slot = 1, QuestsCore.BOARD_SIZE do
		cards[slot] = Card.Build(state, actions, board, slot, dealt(slot), landsAt(slot))
	end

	return create("Frame")({
		Name = QuestsCore.BOARDS[board],
		Position = function()
			return UDim2.fromOffset(Layout.CARDS.X, Layout.CARDS.Y - lift())
		end,
		Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		cards,
	}),
		Timing.SWEEP + 0.02
end

local function claimAll(state: Types.TQuestsState, actions: Types.TQuestsActions, elapsed: () -> number): TextButton
	local away = Parts.Away(state, elapsed, Timing.BOTTOM_DELAY)
	local count = derive(function(): number
		return Parts.ReadyCount(state.Boards()[state.Board()])
	end)
	local isLive = derive(function(): boolean
		return count() > 0
	end)
	local hand = Hand.React("Operate", isLive)
	local punch, strikePunch = Hand.Kick(Timing.COUNT_PERIOD, Timing.COUNT_DAMPING)
	local last = nil
	vide.effect(function()
		local current = count()
		vide.untrack(function()
			if last and current ~= last then strikePunch(Timing.COUNT_PUNCH) end
			last = current
		end)
	end)
	local wind = derive(function(): number
		if state.PendingBoard() == 0 or state.PendingSlot() ~= 0 then return 0 end
		return Motion.Out(Progress(state.Now(), state.PressedAt(), Card.WIND_UP))
	end)
	local idle = derive(function(): number
		if not isLive() or state.PendingBoard() ~= 0 then return 1 end
		local phase = (state.Pulse() + Timing.IDLE_OFFSET) % Timing.IDLE_PERIOD
		return math.min(phase / Timing.IDLE_CROSS, 1)
	end)
	local textColor = function(): Color3
		return if isLive() then Palette.White else Palette.Lavender
	end
	local size = Layout.CLAIM_ALL_SIZE

	return Components.Button({
		Name = "ClaimAll",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(
				Layout.CLAIM_ALL.X + size.X / 2,
				Layout.CLAIM_ALL.Y + size.Y / 2 - math.round(Timing.BOTTOM_DROP * away())
			)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			if isLive() then hand.Commit() end
			actions.ClaimAll()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				local handScale = 1 + (hand.Scale() - 1) * Timing.CLAIM_ALL_REACH
				return (1 - away()) * handScale * (1 - Timing.CLAIM_ALL_WIND * wind())
			end,
		}),
		Components.Slab({
			Kind = function()
				return if isLive() then "Go" else "Off"
			end,
			Marks = true,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(function(): number
				local glint = hand.Glint()
				return if glint < 1 then glint else idle()
			end, 3),
			create("Frame")({
				Name = "Word",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.CLAIM_ALL_TEXT),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, 14),
				}),
				Components.Picture(EIcons.Check, {
					LayoutOrder = 1,
					Size = Components.PictureBox(Layout.CLAIM_ALL_CHECK),
					ImageColor3 = textColor,
				}),
				Components.Tracked("CLAIM ALL", Layout.CLAIM_ALL_TEXT, 2, Font.Display, {
					LayoutOrder = 2,
					Color = textColor,
				}),
				create("Frame")({
					LayoutOrder = 3,
					Size = UDim2.fromOffset(52, Layout.CLAIM_ALL_TEXT),
					BackgroundTransparency = 1,
					Label({
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						TextXAlignment = Enum.TextXAlignment.Center,
						TextYAlignment = Enum.TextYAlignment.Center,
						TextSize = Layout.CLAIM_ALL_TEXT,
						TextColor3 = textColor,
						Text = function()
							return `({count()})`
						end,
						create("UIScale")({
							Scale = function()
								return 1 + punch()
							end,
						}),
					}),
				}),
			}),
		}),
	}) :: TextButton
end

function Screen.Build(state: Types.TQuestsState, actions: Types.TQuestsActions): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	-- What stands on the panel (its header, the cards, CLAIM ALL) comes and goes with it, as on the daily screen: its
	-- drop and its fade both ways.
	local shown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local drop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local pages = {}
	for board in QuestsCore.BOARDS do
		pages[board] = function(present)
			return page(state, actions, board, present)
		end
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
					if index == state.Board() then return `RESETS IN {formatCountdown(state.SecondsLeft())}` end
					local view = state.Boards()[index]
					local seconds = if view then math.max(0, math.ceil(view.EndsAt - os.clock())) else 0
					return `RESETS IN {formatCountdown(seconds)}`
				end,
				HasRule = true,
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
			claimAll(state, actions, elapsed),
		}),
		Components.Exit(
			derive(function(): number
				return ScreenMotion.Gone(state.IsOpen(), elapsed())
			end),
			actions.Close
		),
	}
end

return Screen
