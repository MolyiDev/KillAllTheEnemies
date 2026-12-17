-- The panel an event with no bar of its own keeps up for its whole run (HuntPanel, MeteorPanel), in the banners' place
-- under the wave plate: it lands as a banner does (Announce: a little large and settling, born white, one ring, the
-- glyph punched in, a light across it once settled), holds the event's own pieces, and at the end stamps its word in
-- over them, holds, and leaves, the closing banner landing where it stood. Every event panel is built here, so they
-- keep one look. No word leaves its space: a text that can be long is drawn smaller to fit (`Fit`), and a punch or swell
-- grows it at most to its room (`MostScale`).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

local EventPanel = {}

-- In px at 1080: how far under the strip it stands (Announce's), its size, and its pieces from its left edge.
EventPanel.Layout = table.freeze({
	GAP = 24,
	BRACKETS = 6,
	WIDTH = 620,
	HEIGHT = 96,
	-- Room round it inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
	GLYPH = Vector2.new(50, 48),
	PICTURE_SIZE = 62,
	TEXT_LEFT = 96,
	NAME_TOP = 13,
	NAME_SIZE = 20,
	-- The middle of the row of the event's own pieces under its name, and the word stamped over it at the end (the
	-- columns gone by then, so it has the row to the panel's right edge, less WORD_PAD).
	ROW_MIDDLE = 62,
	WORD_SIZE = 32,
	WORD_PAD = 18,
	-- Two columns at the right end, each behind a divider: a count over its label.
	COLUMN = 132,
	COUNT_TOP = 12,
	COUNT_SIZE = 38,
	COUNT_ICON = 34,
	LABEL_TOP = 58,
	LABEL_SIZE = 18,
	-- A column's text keeps this far off each of its edges; a count's picture stands COUNT_GAP before its number, the
	-- two kept COUNT_EDGE off the column's edges (the second's right edge is the panel's stroke).
	COLUMN_PAD = 6,
	COUNT_GAP = 4,
	COUNT_EDGE = 12,
	-- No text is fitted smaller than this (a name is cut short instead: Named).
	FIT_LEAST = 18,
})

local Layout = EventPanel.Layout

-- The room the row has between the name's left edge and the columns.
EventPanel.ROW_WIDTH = Layout.WIDTH - Layout.TEXT_LEFT - Layout.COLUMN * 2 - 8
-- The room the word stamped at the end has, and a column's text.
EventPanel.WORD_WIDTH = Layout.WIDTH - Layout.TEXT_LEFT - Layout.WORD_PAD
EventPanel.COLUMN_ROOM = Layout.COLUMN - Layout.COLUMN_PAD * 2
-- The room a count's number has beside its picture.
EventPanel.COUNT_ROOM = Layout.COLUMN - Layout.COUNT_EDGE * 2 - Layout.COUNT_ICON - Layout.COUNT_GAP

EventPanel.Timing = table.freeze({
	IN = 0.22,
	IN_SCALE = 1.2,
	FLASH = 0.32,
	RING = 0.5,
	RING_GROWTH = 44,
	GLYPH = 0.38,
	GLYPH_SCALE = 1.7,
	SHEEN_DELAY = 0.3,
	SHEEN = 0.7,
	-- Over: its face flashed and its columns leaving (lifting a touch, then shrinking to nothing), its word stamped in
	-- over the row once they are gone (from STAMP_SCALE, or as big as the row holds) and held, then it leaves a little
	-- small.
	COLUMNS_OUT = 0.2,
	OVER_FLASH = 0.4,
	STAMP = 0.3,
	STAMP_SCALE = 1.6,
	HOLD = 1.4,
	OUT = 0.28,
	OUT_SCALE = 0.94,
})

local Timing = EventPanel.Timing

-- How long it stays after the event's end: the closing banner lands as it goes.
EventPanel.LEAVE_SECONDS = Timing.HOLD + Timing.OUT
-- How long its landing's gestures run.
EventPanel.LANDING_SECONDS = Timing.SHEEN_DELAY + Timing.SHEEN

-- Each text's width at a size, measured once (names and words repeat all match).
local widths: { [string]: number } = {}

-- How wide `text` is drawn at `size` px. Measured in GothamBlack, a little wider than the Heavy drawn, so a fitted text
-- is never short of room; asked at the player's Text Size boost less (TextSizeBoost). A measure that fails is guessed
-- wide.
function EventPanel.Width(text: string, size: number): number
	local key = size .. "|" .. text
	local known = widths[key]
	if known then return known end

	local isMeasured, bounds = pcall(
		TextService.GetTextSize,
		TextService,
		text,
		math.max(1, size - TextSizeBoost()),
		Enum.Font.GothamBlack,
		Vector2.new(1e4, 1e4)
	)
	local width = if isMeasured then bounds.X else #text * size * 0.8
	widths[key] = width

	return width
end

-- The size `text` is drawn at to fit `room` px: `size`, or smaller for a long one.
function EventPanel.FitSize(text: string, size: number, room: number): number
	local width = EventPanel.Width(text, size)
	if width <= room then return size end
	return math.max(math.floor(size * room / width), Layout.FIT_LEAST)
end

-- A label's TextSize that keeps `text` (it may change) inside `room` px.
function EventPanel.Fit(text: () -> string, size: number, room: number): () -> number
	return derive(function(): number
		return EventPanel.FitSize(text(), size, room)
	end)
end

-- `format(name)`, the name cut short with "..." until the whole fits `room` px at FIT_LEAST: the words round a long
-- player name always show.
function EventPanel.Named(format: (name: string) -> string, name: string, room: number): string
	local text = format(name)
	local length = utf8.len(name) or #name
	while length > 1 and EventPanel.Width(text, Layout.FIT_LEAST) > room do
		length -= 1
		text = format(string.sub(name, 1, (utf8.offset(name, length + 1) or #name + 1) - 1) .. "...")
	end

	return text
end

-- How far a punch or swell may grow `text` drawn at `size` before it leaves `room` px (never under 1).
function EventPanel.MostScale(text: string, size: number, room: number): number
	return math.max(room / EventPanel.Width(text, size), 1)
end

-- Its clocks off the HUD's: seconds since it landed (held once its landing is done, so nothing reading it is worked out
-- again each frame), seconds since it ended (negative while it runs, held once it has left), whether it is up (off over
-- the results, as the wave plate is: the run has ended under it) and whether it is over.
export type TClocks = {
	Elapsed: () -> number,
	Ended: () -> number,
	IsShown: () -> boolean,
	IsOver: () -> boolean,
}

-- What one event puts in it. Its own gestures ride the landing's: the glyph's scale (times the landing's) and offset in
-- px, the whole panel's drop in px, and a flash of its face (0 to 1, in FlashColor or the accent).
export type TSpec = {
	Name: string,
	BarBottom: () -> number,
	ClearOfSquare: () -> number,
	Picture: string,
	Title: string,
	Accent: () -> Color3,
	Word: () -> string,
	WordColor: () -> Color3,
	GlyphScale: (() -> number)?,
	GlyphOffset: (() -> Vector2)?,
	Drop: (() -> number)?,
	Flash: (() -> number)?,
	FlashColor: (() -> Color3)?,
	Children: { any },
	-- Its two columns (Column), gone as its word comes in: the word takes the row.
	Columns: { any },
}

-- Whether a panel that landed at `at` and ended at `endedAt` (UiClock times, `endedAt` before `at` while it runs) is
-- up: landed, not yet gone, and not over the results, as the wave plate is not (the run has ended under it).
function EventPanel.IsUp(state: Types.THudState, at: number, endedAt: number): boolean
	if state.Phase() == "Ended" or at == -math.huge then return false end
	local now = state.Now()
	return now >= at and (endedAt < at or now - endedAt < EventPanel.LEAVE_SECONDS)
end

-- `at` and `endedAt` are the UiClock times it landed and ended (`endedAt` before `at` while it runs).
function EventPanel.Clocks(state: Types.THudState, at: () -> number, endedAt: () -> number): TClocks
	local elapsed = derive(function(): number
		return math.min(state.Now() - at(), EventPanel.LANDING_SECONDS)
	end)
	local ended = derive(function(): number
		local endedTime = endedAt()
		if endedTime < at() then return -1 end
		return math.min(state.Now() - endedTime, EventPanel.LEAVE_SECONDS)
	end)
	local isShown = derive(function(): boolean
		return EventPanel.IsUp(state, at(), endedAt())
	end)

	return {
		Elapsed = elapsed,
		Ended = ended,
		IsShown = isShown,
		-- Derived: what reads it is not worked out again each frame as it leaves.
		IsOver = derive(function(): boolean
			return ended() >= 0
		end),
	}
end

-- Column `index` (1 or 2) at the right end, behind its divider.
function EventPanel.Column(index: number, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Column" .. index,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Layout.COLUMN * (2 - index), 0, 0),
		Size = UDim2.new(0, Layout.COLUMN, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("Frame")({
			Name = "Divider",
			Position = UDim2.fromOffset(0, 16),
			Size = UDim2.new(0, 2, 1, -32),
			BackgroundColor3 = Palette.Gold,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
		}),
		props,
	})
end

-- A column's label, under its count.
function EventPanel.Label(text: string): TextLabel
	return create("TextLabel")({
		Name = "Label",
		Position = UDim2.fromOffset(2, Layout.LABEL_TOP),
		Size = UDim2.new(1, -2, 0, Layout.LABEL_SIZE),
		BackgroundTransparency = 1,
		FontFace = Font.DisplayBold,
		TextSize = EventPanel.FitSize(text, Layout.LABEL_SIZE, EventPanel.COLUMN_ROOM),
		TextColor3 = Palette.Lavender,
		Text = text,
	})
end

-- A column's count: a number rewritten as it changes (its colour, text and punch in `props`), COUNT_SIZE unless
-- `textSize` says (a long number drawn smaller to stay inside its column).
function EventPanel.Number(props: { [any]: any }, textSize: (() -> number)?): TextLabel
	return create("TextLabel")({
		Name = "Number",
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = textSize or Layout.COUNT_SIZE,
		AutoLocalize = false,
		props,
	})
end

-- A column's count with its picture before it, the two centred together.
function EventPanel.Count(picture: Instance, number: TextLabel): Frame
	return create("Frame")({
		Name = "Count",
		Position = UDim2.fromOffset(2, Layout.COUNT_TOP),
		Size = UDim2.new(1, -2, 0, Layout.COUNT_SIZE),
		BackgroundTransparency = 1,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, Layout.COUNT_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		picture,
		number,
	})
end

-- Returns the panel, and the bottom edge the banners stand under (its own while it is up, the strip's otherwise).
function EventPanel.Build(spec: TSpec, clocks: TClocks): (Frame, () -> number)
	local elapsed, ended, isShown, isOver = clocks.Elapsed, clocks.Ended, clocks.IsShown, clocks.IsOver
	-- Derived: it is read by every edge and glow, which change only when it does.
	local accent = derive(spec.Accent)
	local glyphScale, glyphOffset, drop = spec.GlyphScale, spec.GlyphOffset, spec.Drop
	local flash, flashColor = spec.Flash, spec.FlashColor
	local top = function(): number
		return math.round(math.max(spec.BarBottom() + Layout.GAP, spec.ClearOfSquare() + Layout.BRACKETS))
	end
	local below = function(): number
		return if isShown() then top() + Layout.HEIGHT + Layout.BRACKETS else spec.BarBottom()
	end

	local word = derive(spec.Word)
	local wordSize = EventPanel.Fit(word, Layout.WORD_SIZE, EventPanel.WORD_WIDTH)
	local wordStamp = derive(function(): number
		return math.min(Timing.STAMP_SCALE, EventPanel.MostScale(word(), wordSize(), EventPanel.WORD_WIDTH))
	end)

	local panel = create("Frame")({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local y = top() + Layout.HEIGHT / 2
			if drop then
				y += drop()
			end
			return UDim2.new(0.5, 0, 0, y)
		end,
		Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = isShown,
		create("UIScale")({
			Scale = function()
				local arriving = Lerp(Timing.IN_SCALE, 1, Motion.Decelerate(Progress(elapsed(), 0, Timing.IN)))
				local leaving = Lerp(1, Timing.OUT_SCALE, Motion.Accelerate(Progress(ended(), Timing.HOLD, Timing.OUT)))
				return arriving * leaving
			end,
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = function()
				local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(elapsed(), 0, Timing.RING)))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({
				Thickness = 2,
				Color = accent,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(elapsed(), 0, Timing.RING)
				end,
			}),
		}),
		create("CanvasGroup")({
			Name = "Banner",
			Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
			Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
			BackgroundTransparency = 1,
			GroupTransparency = function()
				return Motion.Accelerate(Progress(ended(), Timing.HOLD, Timing.OUT))
			end,
			Components.Panel({
				Stroke = accent,
				Glow = accent,
				GlowTransparency = 0.45,
				Brackets = true,
				HasInsetLine = false,
			}, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(spec.Picture, {
					Name = "Glyph",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = if glyphOffset
						then function()
							local offset = glyphOffset()
							return UDim2.fromOffset(Layout.GLYPH.X + offset.X, Layout.GLYPH.Y + offset.Y)
						end
						else UDim2.fromOffset(Layout.GLYPH.X, Layout.GLYPH.Y),
					Size = Components.PictureBox(Layout.PICTURE_SIZE),
					ZIndex = 2,
					create("UIScale")({
						Scale = function()
							local landing =
								Lerp(Timing.GLYPH_SCALE, 1, Motion.OutBack(Progress(elapsed(), 0, Timing.GLYPH)))
							return if glyphScale then landing * glyphScale() else landing
						end,
					}),
				}),
				create("TextLabel")({
					Name = "Title",
					Position = UDim2.fromOffset(Layout.TEXT_LEFT, Layout.NAME_TOP),
					Size = UDim2.fromOffset(EventPanel.ROW_WIDTH, Layout.NAME_SIZE),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = EventPanel.FitSize(spec.Title, Layout.NAME_SIZE, EventPanel.ROW_WIDTH),
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = accent,
					Text = spec.Title,
					ZIndex = 2,
				}),
				spec.Children,
				-- Shrinking about their middle, so they go as one piece.
				create("Frame")({
					Name = "Columns",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(1, -Layout.COLUMN, 0.5, 0),
					Size = UDim2.new(0, Layout.COLUMN * 2, 1, 0),
					BackgroundTransparency = 1,
					ZIndex = 2,
					Visible = function()
						return ended() < Timing.COLUMNS_OUT
					end,
					create("UIScale")({
						Scale = function()
							return 1 - Motion.InBack(Progress(ended(), 0, Timing.COLUMNS_OUT))
						end,
					}),
					spec.Columns,
				}),
				create("TextLabel")({
					Name = "Word",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TEXT_LEFT, Layout.ROW_MIDDLE),
					Size = UDim2.fromOffset(EventPanel.WORD_WIDTH, Layout.WORD_SIZE),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = wordSize,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = spec.WordColor,
					Text = word,
					ZIndex = 3,
					Visible = function()
						return ended() >= Timing.COLUMNS_OUT
					end,
					create("UIScale")({
						Scale = function()
							local stamped = Motion.Decelerate(Progress(ended(), Timing.COLUMNS_OUT, Timing.STAMP))
							return Lerp(wordStamp(), 1, stamped)
						end,
					}),
				}),
				-- Born white, flashed by the event's own gestures and again as it ends.
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = function()
						if elapsed() < Timing.FLASH then return Palette.White end
						return if flashColor then flashColor() else accent()
					end,
					BorderSizePixel = 0,
					ZIndex = 4,
					BackgroundTransparency = function()
						local landing = Motion.Fade(elapsed(), 0, Timing.FLASH)
						local own = if flash then flash() else 0
						local over = if isOver() then Motion.Fade(ended(), 0, Timing.OVER_FLASH) else 0
						return 1 - math.max(0.95 * landing * landing, own, 0.5 * over * over)
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
				create("Frame")({
					Name = "SheenWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					Components.Sheen(function()
						return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
					end, 3),
				}),
			}),
		}),
	})

	return panel, below
end

return EventPanel
