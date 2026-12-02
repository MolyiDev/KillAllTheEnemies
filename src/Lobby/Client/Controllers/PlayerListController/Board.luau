--!nonstrict
-- The player list's board, in a gui of its own on the lobby's 1080 page (as the party invite card): his dark panel at
-- the screen's top right, PLAYERS over a rule with the level's and the Gems' pictures over their
-- columns, and the rows under it in a window that scrolls (Row). It slides in from past the screen's right edge with the
-- lobby's HUD and off it while a screen covers the lobby, as the HUD's pieces do (on the lobby's clock), and its window
-- stops short of a card on the right (a party's invite, the surprise gift), gliding up as one comes in. The header folds
-- the rows away and back. Every other gesture is a curve of the controller's clock; the rows' glides and the window's
-- room are springs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Parts = require(script.Parent.Parts)
local Row = require(script.Parent.Row)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Layout = Parts.Layout
local Timing = Parts.Timing

-- The page the board stands on, the lobby's: his 1920 x 1080 fitted inside the screen and held to its top right
-- corner, not its middle, so a window taller than 16:9 does not carry the board down with the page.
local PAGE = Vector2.new(1920, 1080)
-- The Gems picture's middle over its column: the column's numbers are right-aligned, so over their last digits.
local GEMS_PICTURE_X = Layout.PAD + Layout.GEMS_RIGHT - 18
local LEVEL_PICTURE_X = Layout.PAD + Layout.LEVEL_X
local ROW_WIDTH = Layout.WIDTH - 2 * Layout.PAD

local Board = {}

type TLayout = {
	Ys: { [Types.TEntry]: number },
	Slots: { [Types.TEntry]: number },
	-- How far each open or closing drawer is open, 0 to 1 (none for a row whose drawer is shut).
	Drawers: { [Types.TEntry]: number },
	Height: number,
}

-- Each entry's top in the list, its slot and its drawer, and the list's height, with every slot opening, closing and
-- drawer as they stand now. One derive for all of them, worked out once a frame for every row, so a row never reads a
-- slot from one order and a top from another.
local function layoutOf(state: Types.TPlayerListState): () -> TLayout
	return derive(function()
		local now = state.Now()
		local picked, unpicked, pickedAt = state.Picked(), state.Unpicked(), state.PickedAt()
		local opening = Motion.Decelerate(Progress(now, pickedAt, Timing.PICK))

		local ys = {}
		local slots = {}
		local drawers = {}
		local y = 0
		for slot, entry in state.Entries() do
			ys[entry] = y
			slots[entry] = slot
			local open = Motion.Decelerate(Progress(now, entry.JoinedAt(), Timing.OPEN))
			local closed = Motion.Decelerate(Progress(now, entry.LeftAt(), Timing.CLOSE, Timing.CLOSE_DELAY))
			local drawer = if entry.UserId == picked then opening elseif entry.UserId == unpicked then 1 - opening else 0
			if drawer > 0 then drawers[entry] = drawer end
			y += (Layout.ROW_PITCH * open + Layout.DRAWER * drawer) * (1 - closed)
		end

		return { Ys = ys, Slots = slots, Drawers = drawers, Height = y }
	end)
end

-- The header: PLAYERS over the rule, the columns' pictures (a chevron instead while folded), and the
-- whole of it a button that folds the rows.
local function header(
	state: Types.TPlayerListState,
	actions: Types.TPlayerListActions,
	isEntered,
	elapsed,
	unfolded,
	barRoom: () -> number
)
	local hand = Hand.React("Operate")
	local slide = function(): number
		return ScreenMotion.Title(isEntered(), elapsed(), ScreenMotion.Timing.TITLE_DELAY)
	end
	local titleShown = function(): number
		return ScreenMotion.Shown(isEntered(), elapsed(), ScreenMotion.Timing.TITLE_DELAY)
	end
	local drawn = function(): number
		return ScreenMotion.Rule(isEntered(), elapsed(), ScreenMotion.Timing.TITLE_DELAY)
	end
	local columns = function(): number
		return unfolded() * titleShown()
	end

	local function chevronBar(side: number): Frame
		return create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(side * Layout.CHEVRON.X * 0.33, 0),
			Size = UDim2.fromOffset(Layout.CHEVRON.X, Layout.CHEVRON.Y),
			Rotation = side * -40,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - (1 - unfolded()) * titleShown() * (0.55 + 0.45 * hand.Light())
			end,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		})
	end

	return Components.Button({
		Name = "Header",
		Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEADER),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			hand.Commit()
			actions.Fold()
		end,
		hand.Events,
		Hand.WashLayer(hand, 3, 5),
		Heading.Title("Section", {
			Text = "PLAYERS",
			Glyph = EIcons.Squad,
			Slide = slide,
			Shown = titleShown,
		}, {
			Position = UDim2.fromOffset(Layout.TITLE_X, Layout.HEADER_MIDDLE),
		}),
		Components.Picture(EIcons.Rank, {
			Name = "LevelColumn",
			AnchorPoint = Vector2.new(0.5, 0.5),
			-- Over their columns, which move left as the scrollbar takes its room.
			Position = function()
				return UDim2.fromOffset(math.round(LEVEL_PICTURE_X - barRoom()), Layout.HEADER_MIDDLE)
			end,
			Size = Components.PictureBox(Layout.COLUMN_PICTURE),
			ImageTransparency = function()
				return 1 - columns()
			end,
			Visible = function()
				return columns() > 0
			end,
			ZIndex = 4,
		}),
		Components.Picture(EIcons.Gem, {
			Name = "GemsColumn",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(math.round(GEMS_PICTURE_X - barRoom()), Layout.HEADER_MIDDLE)
			end,
			Size = Components.PictureBox(Layout.COLUMN_PICTURE),
			ImageTransparency = function()
				return 1 - columns()
			end,
			Visible = function()
				return columns() > 0
			end,
			ZIndex = 4,
		}),
		create("Frame")({
			Name = "Chevron",
			Position = function()
				return UDim2.fromOffset(GEMS_PICTURE_X, Layout.HEADER_MIDDLE + math.round(2 * hand.Rise()))
			end,
			Size = UDim2.new(),
			BackgroundTransparency = 1,
			Visible = function()
				return unfolded() < 1
			end,
			ZIndex = 5,
			chevronBar(-1),
			chevronBar(1),
		}),
		Heading.Rule({ Width = Layout.WIDTH - 2 * Layout.PAD, Drawn = drawn }, {
			Position = UDim2.fromOffset(Layout.PAD, Layout.RULE_Y),
			BackgroundTransparency = function()
				return 1 - (1 - Heading.RULE_TRANSPARENCY) * unfolded()
			end,
		}),
	})
end

function Board.Build(state: Types.TPlayerListState, actions: Types.TPlayerListActions): ScreenGui
	local now = state.Now
	-- 0 in place to 1 past the screen's right edge, and the light crossing it as it lands: the HUD's own slide. Its
	-- title, rows and numbers come in once, as the lobby opens, timed off that.
	local away = state.Away(Timing.ARRIVE_DELAY)
	local landed = state.Landing(Timing.ARRIVE_DELAY)
	local isEntered = derive(function(): boolean
		return now() >= state.EnteredAt()
	end)
	local elapsed = function(): number
		return now() - state.EnteredAt()
	end
	local unfolded = derive(function(): number
		local t = Motion.Decelerate(Progress(now(), state.FoldedAt(), Timing.FOLD))
		return if state.IsFolded() then 1 - t else t
	end)

	-- The board's top under Roblox's top bar, and the window's room down to the bottom it may reach. The cards on the
	-- right stand on the page held to the screen's middle, so their top is carried down by the page's.
	local top = derive(function(): number
		local scale = math.max(state.PageScale(), 0.01)
		return math.max(Layout.TOP_MIN, math.ceil(state.TopInset() / scale + Layout.TOP_GAP))
	end)
	local room = Hand.Spring(function(): number
		local cardTop = state.RightCardTop()
		local pageDrop = state.PageTop() / math.max(state.PageScale(), 0.01)
		local bottom = if cardTop then cardTop + pageDrop - Layout.CARD_CLEAR else Layout.BOTTOM
		return math.max(bottom - top() - Layout.LIST_TOP - Layout.LIST_BOTTOM, Layout.ROW_PITCH)
	end, Timing.ROOM_PERIOD)
	-- The board's right edge off the page's: level with the Settings button's panel once the lobby has it.
	local right = function(): number
		return state.RightMargin() or Layout.RIGHT
	end
	local layout = layoutOf(state)
	local content = derive(function(): number
		return layout().Height + 2 * Layout.LIST_ROOM
	end)
	local window = derive(function(): number
		return math.round(math.min(content(), room()) * unfolded())
	end)
	-- While the rows overflow the window, they give up room on their right for the scrollbar.
	local isOverflowing = derive(function(): boolean
		return content() > room() + 0.5
	end)
	local barRoom = Hand.Spring(function(): number
		return if isOverflowing() then Layout.BAR_ROOM else 0
	end, Timing.BAR_PERIOD)
	local rowWidth = derive(function(): number
		return math.round(ROW_WIDTH - barRoom())
	end)
	local height = derive(function(): number
		local below = (Layout.LIST_TOP - Layout.HEADER + Layout.LIST_BOTTOM) * unfolded()
		return Layout.HEADER + math.round(below) + window()
	end)

	local list = create("ScrollingFrame")({
		Name = "List",
		Position = UDim2.fromOffset(0, Layout.LIST_TOP),
		Size = function()
			return UDim2.fromOffset(Layout.WIDTH, window())
		end,
		CanvasSize = function()
			return UDim2.fromOffset(0, math.ceil(content()))
		end,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		ScrollBarThickness = 0,
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		Visible = function()
			return window() > 0
		end,
		ZIndex = 3,
		vide.values(state.Entries, function(entry: Types.TEntry)
			-- The row follows its slot's top exactly as slots open and close; only a change of order glides, as an
			-- offset from where it stood that rings back to nothing.
			local offset, strike = Hand.Kick(Timing.MOVE_PERIOD, 1)
			local first = vide.untrack(layout)
			local lastSlot, lastY = first.Slots[entry] or 0, first.Ys[entry] or 0
			vide.effect(function()
				local current = layout()
				local slot, y = current.Slots[entry] or lastSlot, current.Ys[entry] or lastY
				vide.untrack(function()
					if slot ~= lastSlot then strike(offset() + lastY - y) end
					lastSlot, lastY = slot, y
				end)
			end)
			local y = function(): number
				return (layout().Ys[entry] or lastY) + offset()
			end
			-- 0 to 1: how far a row climbing is lifted over the rows it passes.
			local lift = derive(function(): number
				return math.clamp(offset() / (Layout.ROW_PITCH * 0.5), 0, 1)
			end)
			local drawer = function(): number
				return layout().Drawers[entry] or 0
			end
			return Row.Build(state, actions, entry, {
				IsEntered = isEntered,
				Elapsed = elapsed,
				Y = y,
				Width = rowWidth,
				Lift = lift,
				Drawer = drawer,
			})
		end),
	})

	local panel = Components.Panel({ Tall = true, Brackets = true, HasInsetLine = false }, {
		Name = "Panel",
		Size = function()
			return UDim2.fromOffset(Layout.WIDTH, height())
		end,
		ZIndex = 2,
		Components.Sheen(landed, 6, Layout.WIDTH / Layout.HEADER),
		header(state, actions, isEntered, elapsed, unfolded, barRoom),
		list,
		-- Inside the panel's right edge, in the room the rows give up while they overflow.
		Scrollbar.Build(list, {
			Length = function(): number
				return math.max(window() - 2 * Layout.BAR_INSET, 0)
			end,
			Accent = Palette.Pink,
			-- Off the rows' overflow at full room: a fold shrinks the window under the canvas, which the bar's own test
			-- reads as an overflow.
			Shown = function(): number
				return unfolded() * barRoom() / Layout.BAR_ROOM
			end,
		}, {
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromOffset(Layout.WIDTH - Layout.PANEL_EDGE, Layout.LIST_TOP + Layout.BAR_INSET),
			ZIndex = 4,
		}),
	})

	return create("ScreenGui")({
		Name = "PlayerList",
		ResetOnSpawn = false,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		-- Under every lobby screen (5) and the cards on the right (8): it steps aside for the screens anyway.
		DisplayOrder = 4,
		Enabled = function()
			return away() < 1
		end,
		create("Frame")({
			Name = "Root",
			-- Held to the screen's right edge, as the invite card is, so on a wide screen the board keeps its place off it;
			-- to its top, unlike the card (PAGE).
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.fromOffset(PAGE.X, PAGE.Y),
			BackgroundTransparency = 1,
			create("UIScale")({ Scale = state.PageScale }),
			create("Frame")({
				Name = "Holder",
				Position = function()
					local travel = right() + Layout.WIDTH + Layout.OFF_EDGE
					return UDim2.fromOffset(math.round(PAGE.X - right() - Layout.WIDTH + travel * away()), top())
				end,
				Size = function()
					return UDim2.fromOffset(Layout.WIDTH, height())
				end,
				BackgroundTransparency = 1,
				Interactable = function()
					return isEntered() and not state.IsCovered()
				end,
				panel,
			}),
		}),
	})
end

return Board
