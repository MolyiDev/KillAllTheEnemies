--!nonstrict
-- The road: one row a level, top to bottom, in every list's scroll (Scrollbar.Window). Each row is the level's node on
-- the road's line, its free reward and its premium reward (Card). The level never ends, so the road starts a few rows
-- over the first reward waiting (Parts.RoadStart), reaches Parts.LOOKAHEAD levels past the player's, and only the rows
-- in view are built (the controller writes which, state.ShownFrom / ShownTo): a player at level 400 costs what one at
-- level 4 does.
--
-- The line fills down to the player's node, then over the stretch to the next one by the XP into it, its count beside
-- it. As the screen opens the fill runs in from the top of the view, a light riding its end, and each node lights as it
-- passes: the badge grows in over the dark one with a flash and one ring.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local Card = require(script.Parent.Card)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Progress = Motion.Progress
local Layout = Parts.Layout

local Timing = table.freeze({
	-- A row's three pieces (node, free, premium) are a diagonal of the deal's wave; rows far into a long list start no
	-- later than this.
	DEAL_CAP = 0.3,
	-- The fill runs in from the top of the view as the rows land, over FILL, and a node it passes lights.
	FILL_DELAY = 0.3,
	FILL = 0.9,
	-- The XP's words come in over XP_IN, sliding XP_SLIDE px from the line, as the fill nears them.
	XP_IN = 0.3,
	XP_SLIDE = 12,
	-- The light riding the fill's end while it moves, and how long it shows after.
	HEAD = 44,
	HEAD_AFTER = 0.25,
	-- A node lighting: its badge grows in from LIGHT_FROM with a white flash, and one ring leaves it.
	LIGHT = 0.3,
	LIGHT_FROM = 0.6,
	LIGHT_FLASH = 0.7,
	RING = 0.45,
	RING_REACH = 18,
	-- The badges' glow at rest, and on the player's own level.
	GLOW = 0.62,
	GLOW_CURRENT = 0.25,
})

-- The line's track and its fill, lit along its left.
local TRACK = Parts.XP_TRACK
local FILL = Parts.XP_FILL

local Road = {}

-- How long the open's fill and the nodes lighting take, for the controller's clock.
Road.FILL_SECONDS = Timing.FILL_DELAY + Timing.FILL + Timing.LIGHT + Timing.RING

-- Where the line's fill ends in the canvas at rest: the player's level's node and the XP into the next. Reads sources.
-- Where the line's fill ends in the canvas at rest: the XP into the next level as a share of the line seen between the
-- player's node and the next one (the nodes stand over the rest of it), so the stretch between them reads as the bar
-- of what is left to the next level.
local function restingFill(state: Types.TLevelsState): number
	local share = math.clamp(state.Xp() / PrizesCore.XpOf(state.Level()), 0, 1)
	local nodeBottom = Parts.RowMiddle(state, state.Level()) + Layout.NODE / 2
	return math.max(nodeBottom + share * (Layout.ROW_STEP - Layout.NODE), 0)
end

-- The XP into the next level and what it takes, right of the line between the player's node and the next one, coming
-- in once the open's fill has reached it.
local function xpCount(state: Types.TLevelsState): Frame
	local shown = derive(function(): number
		if not state.IsOpen() then return 1 end
		return Motion.Out(Progress(state.Now(), state.OpenedAt() + Timing.FILL_DELAY + Timing.FILL * 0.8, Timing.XP_IN))
	end)
	local faded = function(): number
		return 1 - shown()
	end

	return create("Frame")({
		Name = "Xp",
		AnchorPoint = Vector2.new(0, 0.5),
		Position = function()
			local gapMiddle = Parts.RowMiddle(state, state.Level()) + Layout.ROW_STEP / 2
			return UDim2.fromOffset(Layout.XP_X - math.round(Timing.XP_SLIDE * (1 - shown())), gapMiddle)
		end,
		Size = UDim2.fromOffset(Layout.FREE_X - Layout.XP_X - 8, Layout.XP_TEXT + Lettered.DeepOf(Layout.XP_TEXT)),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, 6),
		}),
		-- Written as the XP changes only.
		Lettered.Words({
			LayoutOrder = 1,
			Size = Layout.XP_TEXT,
			Color = Palette.Pink,
			IsVerbatim = true,
			Text = function(): string
				return tostring(math.floor(state.Xp()))
			end,
			TextTransparency = faded,
			ZIndex = 4,
		}),
		Lettered.Words({
			LayoutOrder = 2,
			Size = Layout.XP_TEXT,
			Color = Palette.Lavender,
			IsVerbatim = true,
			Text = function(): string
				return Translate.F("/ {most} XP", { most = PrizesCore.XpOf(state.Level()) })
			end,
			TextTransparency = faded,
			ZIndex = 4,
		}),
	})
end

-- The fill's end in the canvas, in whole px: run in from the top of the view as the screen opens, then at rest.
local function fillOf(state: Types.TLevelsState): () -> number
	return derive(function(): number
		local target = restingFill(state)
		if not state.IsOpen() then return math.round(target) end
		local from = math.clamp(Parts.RowTop(state, state.DealFrom()) - Layout.ROW_STEP, 0, target)
		local t = Motion.Out(Progress(state.Now(), state.OpenedAt() + Timing.FILL_DELAY, Timing.FILL))
		return math.round(Motion.Lerp(from, target, t))
	end)
end

-- The line down the node column over the rows built (a row past them each way, so its ends are never in view), fading
-- out past the last row of the road (it goes on), and its fill. Never the whole canvas: at level 400 that was a frame
-- 46,000 px tall, past what its glow's texture can hold.
local function line(state: Types.TLevelsState, canvas: () -> number, fill: () -> number): Frame
	local top = derive(function(): number
		return math.max(Parts.RowTop(state, state.ShownFrom()) - Layout.ROW_STEP, 0)
	end)
	local bottom = derive(function(): number
		return math.min(Parts.RowTop(state, state.ShownTo() + 1) + Layout.ROW_STEP, canvas())
	end)
	local height = derive(function(): number
		return math.max(math.ceil(bottom() - top()), 1)
	end)
	local filled = derive(function(): number
		return math.clamp(fill() - top(), 0, height())
	end)
	local isMoving = derive(function(): boolean
		if not state.IsOpen() then return false end
		return state.Now() < state.OpenedAt() + Timing.FILL_DELAY + Timing.FILL + Timing.HEAD_AFTER
	end)

	return create("Frame")({
		Name = "Line",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.fromOffset(Layout.NODE_X, top())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.LINE, height())
		end,
		BackgroundColor3 = TRACK,
		BorderSizePixel = 0,
		ZIndex = 2,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIGradient")({
			Rotation = 90,
			Transparency = function()
				-- Only the road's own end fades: anywhere else the line runs on past the rows built.
				local fadeFrom = canvas() - 1.5 * Layout.ROW_STEP - top()
				local fade = math.clamp(fadeFrom / height(), 0, 0.99)
				return NumberSequence.new({
					NumberSequenceKeypoint.new(0, 0),
					NumberSequenceKeypoint.new(fade, 0),
					NumberSequenceKeypoint.new(1, if bottom() >= canvas() then 1 else 0),
				})
			end,
		}),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromOffset(Layout.LINE, filled())
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			Visible = function()
				return filled() > 0
			end,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIGradient")({ Color = FILL }),
			create("UIShadow")({
				Name = "Glow",
				BlurRadius = UDim.new(0, 12),
				Color = Palette.Pink,
				Spread = UDim2.new(),
				Transparency = 0.6,
				ZIndex = -1,
			}),
			-- The light riding the fill's end while it runs: white at the end, fading back up the fill.
			create("Frame")({
				Name = "Head",
				AnchorPoint = Vector2.new(0, 1),
				Position = UDim2.fromScale(0, 1),
				Size = function()
					return UDim2.fromOffset(Layout.LINE, math.min(Timing.HEAD, filled()))
				end,
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				Visible = isMoving,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("UIGradient")({
					Rotation = 90,
					Transparency = NumberSequence.new(1, 0.05),
				}),
			}),
		}),
	})
end

-- A node's level words, LV over the number, as the HUD's level badge has them, lettered in `color`.
local function nodeWords(level: number, color: Color3): { Instance }
	return {
		Lettered.Words({
			Name = "LV",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.NODE / 2, Layout.NODE_LV),
			Size = Layout.NODE_LV_TEXT,
			Color = color,
			Text = "LV",
			ZIndex = 5,
		}),
		Lettered.Words({
			Name = "Number",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.NODE / 2, Layout.NODE_NUMBER),
			Size = if level >= 1000 then Layout.NODE_NUMBER_TEXT_LONG else Layout.NODE_NUMBER_TEXT,
			Color = color,
			IsVerbatim = true,
			Text = tostring(level),
			ZIndex = 5,
		}),
	}
end

-- The level's node: a dark badge with its number while the fill has not reached it, the HUD's pink badge (gold on a
-- milestone: a spin, a brew or a jackpot) once it has, grown in over the dark one as the fill passes.
local function node(state: Types.TLevelsState, level: number, fill: () -> number, dealt: () -> number): Frame
	local isMilestone = LevelRewardsCore.IsMilestone(level)
	local isLit = derive(function(): boolean
		return level <= state.Level() and fill() >= Parts.RowMiddle(state, level) - Layout.NODE / 2
	end)
	local isCurrent = derive(function(): boolean
		return level == state.Level()
	end)
	-- When it lit while the screen was up; -inf for one lit as it was built (nothing to celebrate).
	local litAt = source(-math.huge)
	local wasLit = isLit()
	vide.effect(function()
		local lit = isLit()
		vide.untrack(function()
			if lit and not wasLit and state.IsOpen() then litAt(UiClock.Now()) end
			wasLit = lit
		end)
	end)
	-- A node lit as it was built reads no clock.
	local grow = derive(function(): number
		local at = litAt()
		if at == -math.huge then return 1 end
		return Motion.Decelerate(Progress(state.Now(), at, Timing.LIGHT))
	end)
	local ring = derive(function(): number
		local at = litAt()
		if at == -math.huge then return 1 end
		return Progress(state.Now(), at, Timing.RING)
	end)
	local side = Layout.NODE

	return create("Frame")({
		Name = "Node",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(Layout.NODE_X, Layout.CARD.Y / 2),
		Size = UDim2.fromOffset(side, side),
		BackgroundTransparency = 1,
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
			end,
		}),
		Components.DarkPlate({}, {
			Name = "Dark",
			Size = UDim2.fromScale(1, 1),
			nodeWords(level, if isMilestone then Palette.Gold else Palette.Lavender),
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local reach = 2 * math.round(Timing.RING_REACH * Motion.Decelerate(ring()))
				return UDim2.new(1, reach, 1, reach)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				local t = ring()
				return t > 0 and t < 1
			end,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
			create("UIStroke")({
				Color = if isMilestone then Palette.Gold else Palette.Pink,
				Thickness = 3,
				Transparency = function()
					local left = 1 - ring()
					return 1 - left * left
				end,
			}),
		}),
		Components.Slab({
			Kind = if isMilestone then "Gold" else "Pink",
			GlowTransparency = function()
				return if isCurrent() then Timing.GLOW_CURRENT else Timing.GLOW
			end,
		}, {
			Name = "Lit",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Visible = isLit,
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(Timing.LIGHT_FROM, 1, grow())
				end,
			}),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 6,
				Visible = function()
					return grow() < 1
				end,
				BackgroundTransparency = function()
					local left = 1 - grow()
					return 1 - Timing.LIGHT_FLASH * left * left
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			}),
			nodeWords(level, if isMilestone then Palette.Gold else Palette.Pink),
		}),
	})
end

-- One level's row: its node and its two rewards, dealt in as one diagonal of the screen's wave.
local function row(state: Types.TLevelsState, actions: Types.TLevelsActions, level: number, fill: () -> number): Frame
	-- Only a row in the window as the screen opened comes in; the one built either side of it stands at rest and reads
	-- no clock.
	local function isComing(): boolean
		return level >= state.DealFrom() and level <= state.DealTo()
	end
	local function startsAt(column: number): number
		local order = level - state.DealFrom() + 1
		return ScreenMotion.Deal(state.OpenedAt(), order, column, nil, Timing.DEAL_CAP)
	end
	local function dealt(column: number): () -> number
		return derive(function(): number
			-- They leave with everything else as the screen shuts (Screen's Content group).
			if not state.IsOpen() or not isComing() then return 1 end
			return Progress(state.Now(), startsAt(column), ScreenMotion.Timing.DEAL)
		end)
	end
	local function landsAt(column: number): () -> number
		return derive(function(): number
			if not isComing() then return -math.huge end
			return startsAt(column) + ScreenMotion.Timing.DEAL
		end)
	end
	local middleY = Layout.CARD.Y / 2

	return create("Frame")({
		Name = `Level{level}`,
		Position = function()
			return UDim2.fromOffset(0, Parts.RowTop(state, level))
		end,
		Size = UDim2.new(1, 0, 0, Layout.CARD.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		-- Its three pieces on turns of their own: a whole row was 57 to 77 ms of a phone's frame.
		Kept.Part(function(): any
			return node(state, level, fill, dealt(1))
		end),
		Kept.Part(function(): any
			return Card.Build(
				state,
				actions,
				"Free",
				level,
				Vector2.new(Layout.FREE_X + Layout.CARD.X / 2, middleY),
				dealt(2),
				landsAt(2)
			)
		end),
		Kept.Part(function(): any
			return Card.Build(
				state,
				actions,
				"Premium",
				level,
				Vector2.new(Layout.PREMIUM_X + Layout.CARD.X / 2, middleY),
				dealt(3),
				landsAt(3)
			)
		end),
	})
end

-- The road's window, under the columns' heads and over CLAIM ALL, in a frame laid out as the panel (its top raised
-- with it). `shown` is the screen's fade: the scrollbar draws out once it is near full.
function Road.Build(state: Types.TLevelsState, actions: Types.TLevelsActions, shown: () -> number): Frame
	local lift = Parts.Lift
	local canvas = derive(function(): number
		return Parts.RowTop(state, Parts.LastLevel(state)) + Layout.CARD.Y + Scrollbar.Room.UNDER
	end)
	local fill = fillOf(state)
	local levels = derive(function(): { number }
		local first = math.max(state.ShownFrom(), state.RoadFrom())
		local last = math.min(state.ShownTo(), Parts.LastLevel(state))
		local list = table.create(math.max(last - first + 1, 0))
		for level = first, last do
			table.insert(list, level)
		end
		return list
	end)

	local holder, window = Scrollbar.Window({
		Name = "Road",
		Width = Layout.PANEL_SIZE.X,
		Top = Layout.WINDOW_TOP,
		Height = function(): number
			return Layout.WINDOW_BOTTOM - Layout.WINDOW_TOP + lift()
		end,
		Canvas = canvas,
		Accent = Palette.Pink,
		Shown = shown,
		ZIndex = 3,
	}, {
		line(state, canvas, fill),
		xpCount(state),
		vide.values(levels, function(level: number)
			return row(state, actions, level, fill)
		end),
	})
	actions.MarkWindow(window)

	return create("Frame")({
		Name = "RoadPanel",
		Position = function()
			return UDim2.fromOffset(Layout.PANEL.X, Layout.PANEL.Y - lift())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.PANEL_SIZE.X, Layout.PANEL_SIZE.Y + lift())
		end,
		BackgroundTransparency = 1,
		ZIndex = 3,
		holder,
	})
end

return Road
