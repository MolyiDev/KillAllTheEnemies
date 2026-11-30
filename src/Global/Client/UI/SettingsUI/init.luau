--!nonstrict
-- The settings screen (UIMatt.md, Settings), in both places: the audio sliders, the camera and interface
-- switches, each row ending in its own reset, and RESET ALL behind a confirm (Confirm.luau). The world dims, the panel
-- rises into place, the rules draw themselves out and the rows are dealt in one after another, each slider running up
-- to its value as it lands, and EXIT rises in under the panel. The rows scroll between the header and the footer, which
-- stay put; the panel keeps clear of the top of the screen. Closed by EXIT or by a click on the dim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Scrollbar = require(script.Parent.Scrollbar)
local Confirm = require(script.Confirm)
local Controls = require(script.Controls)
local Types = require(script.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- His drawn rects in px at 1080, from the panel's top left corner unless said otherwise. The rows and section headers
-- are placed as he drew them down the panel; in the scroll they stand LIST_TOP higher.
local Layout = table.freeze({
	-- His panel, INTERFACE standing where he drew PROFILE, at its tallest. He drew it with a close button; centred, it
	-- runs into EXIT, so its bottom stands BOTTOM under the screen's middle, at 944 on 1080, where his shop ends. Its
	-- top stays TOP_GAP under the top of the screen's strip (the Gems counter's row, Roblox's top bar), as the lobby's
	-- screens' do, so it is shorter than his and the rows scroll.
	SIZE = Vector2.new(1040, 920),
	BOTTOM = 404,
	TOP_GAP = 32,
	MIN_HEIGHT = 560,
	-- The header: the glyph's middle and longer side, the title's corner and letter height, the rule under it.
	HEADER_ICON = Vector2.new(49, 48),
	HEADER_ICON_SIZE = 30,
	TITLE = Vector2.new(82, 26),
	TITLE_SIZE = 43,
	HEADER_RULE = Vector2.new(32, 96),
	HEADER_RULE_WIDTH = 984,
	-- A section header, from its own corner: the glyph's middle, the title, the rule.
	SECTION_X = 40,
	SECTION_WIDTH = 960,
	SECTION_ICON = Vector2.new(11, 12.5),
	SECTION_TITLE_X = 32,
	SECTION_TITLE_SIZE = 24,
	SECTION_RULE_Y = 37,
	-- Down the panel, as he spaced them: the first section's header, a section's first row under its header, one row
	-- under the next, and the next header under a section's last row.
	FIRST_SECTION_Y = 119,
	SECTION_ROW = 54,
	ROW_PITCH = 82,
	SECTION_GAP = 92,
	ROW_X = 40,
	-- 2 px shorter than his, so two rows stand 13 apart: a row's brackets open to 6 px out under the hand.
	ROW_SIZE = Vector2.new(959, 69),
	-- From a row's corner. A row with a description carries its label higher.
	LABEL_X = 24,
	LABEL_Y = 22,
	LABEL_HIGH_Y = 12,
	LABEL_SIZE = 27,
	DESCRIPTION_Y = 43.5,
	DESCRIPTION_SIZE = 15,
	SLIDER_X = 654,
	SWITCH_X = 823,
	RESET_X = 912,
	-- The footer, up from the panel's bottom: the rule, the hint's top, RESET ALL's middle.
	FOOTER_RULE_UP = 115,
	HINT_X = 40,
	HINT_UP = 72.5,
	HINT_SIZE = 16,
	RESET_ALL_X = 850,
	RESET_ALL_UP = 64,
	RESET_ALL_SIZE = Vector2.new(302, 66),
	-- The scroll runs from under the header's rule to the footer's. Its canvas ends as far under the last row as his
	-- footer rule stood under his last.
	LIST_TOP = 97,
	LIST_END = 25,
	-- Rows scrolled under an edge fade out over this many px, only on a side with more to see.
	EDGE_FADE = 40,
	-- The bar's middle, in the panel's right margin (the rows end at 999, their brackets open to 1005), and how far in
	-- from the scroll's ends it runs.
	SCROLLBAR_X = 1020,
	SCROLLBAR_PAD = 10,
	-- The room round the panel and round a row inside the group that fades it, for the glow and the brackets (a
	-- CanvasGroup clips).
	MARGIN = 48,
	ROW_MARGIN = 28,
})

-- The sections, top to bottom: the first holds the volumes, each other the toggles naming it (TToggleRow.Section). A
-- section with no rows (a place or a device that has none of its toggles) is left out.
local SECTIONS = table.freeze({
	table.freeze({ Text = "AUDIO", Icon = EIcons.Music, IconSize = 18 }),
	table.freeze({ Text = "CAMERA", Icon = EIcons.Camera, IconSize = 18 }),
	table.freeze({ Text = "INTERFACE", Icon = EIcons.HudScreen, IconSize = 18 }),
})

local Timing = table.freeze({
	-- The panel decelerates up into place and accelerates down out of it, the exit the faster. Its fade runs on the
	-- clock, not on the move: a decelerate is nearly done in a quarter of its time, and a fade tied to it reads as
	-- a pop.
	OPEN = 0.34,
	FADE = 0.27,
	RISE = 26,
	CLOSE = 0.2,
	SINK = 14,
	DIM = 0.3,
	TITLE_DELAY = 0.06,
	TITLE = 0.32,
	TITLE_SLIDE = 22,
	-- Each rule draws itself out from its left end; a section's words fade in as its rule sets off.
	RULE_DELAY = 0.1,
	RULE = 0.45,
	SECTION_DELAY = 0.14,
	SECTION_STAGGER = 0.1,
	SECTION = 0.25,
	-- Each row is dealt in from the right a beat after the one above it, the light crosses it as it lands, and its
	-- slider runs up from nothing.
	ROW_DELAY = 0.16,
	ROW_STAGGER = 0.055,
	ROW = 0.4,
	ROW_FADE = 0.3,
	ROW_SLIDE = 44,
	ROW_SHEEN_DELAY = 0.2,
	ROW_SHEEN = 0.6,
	COUNT_DELAY = 0.1,
	COUNT = 0.5,
	FOOTER_DELAY = 0.5,
	FOOTER = 0.3,
	EXIT_DELAY = 0.28,
	EXIT = 0.4,
	-- Every gesture of an open or a shut is over by now.
	SETTLED = 1.4,
	-- Under the hand a row's glow comes up and its brackets open.
	ROW_GLOW = 0.75,
	HOVER_GLOW = 0.5,
	-- The hint goes white as a change is sent, and falls back.
	SAVED = 0.7,
})

-- His rows' violet edge and the face under it, and the rules' lavender, sampled off the art.
local ROW_ACCENT = Color3.fromRGB(118, 93, 180)
local ROW_FACE = Color3.fromRGB(26, 17, 48)
local RULE_COLOR = Color3.fromRGB(140, 111, 210)
local RULE_TRANSPARENCY = 0.55

local SettingsUI = {}

-- The panel's height in design px on a root `rootHeight` tall whose top `clear` px are kept free: from TOP_GAP under
-- them down to its bottom over EXIT, never taller than his.
function SettingsUI.HeightFor(rootHeight: number, clear: number): number
	local room = rootHeight / 2 + Layout.BOTTOM - clear - Layout.TOP_GAP
	return math.clamp(math.floor(room), Layout.MIN_HEIGHT, Layout.SIZE.Y)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 2,
		props,
	})
end

-- A thin rule `width` px long that draws itself out from its left end as `drawn` runs 0 to 1.
local function rule(position: UDim2, width: number, drawn: () -> number): Frame
	return create("Frame")({
		Name = "Rule",
		Position = position,
		Size = function()
			return UDim2.fromOffset(math.round(width * Motion.Decelerate(drawn())), 1)
		end,
		BackgroundColor3 = RULE_COLOR,
		BackgroundTransparency = RULE_TRANSPARENCY,
		BorderSizePixel = 0,
		ZIndex = 2,
	})
end

-- Where each section's header and each row stands down the panel, from the rows there are (by section, by volume and
-- by toggle), and the height of the scroll's canvas under them.
local function placeRows(state: Types.TSettingsState): ({ [number]: number }, { number }, { number }, number)
	local sectionYs: { [number]: number } = {}
	local volumeYs = table.create(#state.Volumes)
	local toggleYs = table.create(#state.Toggles)
	-- The row above the first header, as if there were one.
	local lastY = Layout.FIRST_SECTION_Y - Layout.SECTION_GAP
	for index in SECTIONS do
		local isVolumes = index == 1
		local members: { any } = if isVolumes then state.Volumes else state.Toggles
		local rowYs = if isVolumes then volumeYs else toggleYs
		for rowIndex, member in members do
			if not isVolumes and member.Section ~= index then continue end
			if sectionYs[index] then
				lastY += Layout.ROW_PITCH
			else
				sectionYs[index] = lastY + Layout.SECTION_GAP
				lastY = sectionYs[index] + Layout.SECTION_ROW
			end
			rowYs[rowIndex] = lastY
		end
	end

	return sectionYs, volumeYs, toggleYs, lastY + Layout.ROW_SIZE.Y + Layout.LIST_END - Layout.LIST_TOP
end

function SettingsUI.Build(state: Types.TSettingsState, actions: Types.TActions): Frame
	-- Seconds since the screen was opened or shut, held once every gesture is over, so that the clock ticking for a
	-- row's own gesture works none of the open out again.
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = function(): number
		if state.IsOpen() then return Motion.Out(Progress(elapsed(), 0, Timing.FADE)) end
		return 1 - Progress(elapsed(), 0, Timing.CLOSE)
	end
	-- How far under its place the panel is, in px.
	local drop = function(): number
		if state.IsOpen() then return Timing.RISE * (1 - Motion.Decelerate(Progress(elapsed(), 0, Timing.OPEN))) end
		return Timing.SINK * Motion.Accelerate(Progress(elapsed(), 0, Timing.CLOSE))
	end
	-- 0 to 1 as a piece's own gesture runs after the screen opens; all done while it shuts.
	local function since(delay: number, seconds: number): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end

	local hasChanges = derive(function(): boolean
		for _, row in state.Volumes do
			if row.Value() ~= row.Default then return true end
		end
		for _, row in state.Toggles do
			if row.IsOn() ~= row.Default then return true end
		end

		return false
	end)

	local sectionYs, volumeYs, toggleYs, canvasHeight = placeRows(state)

	local function section(index: number): Frame
		local data = SECTIONS[index]
		local delay = Timing.SECTION_DELAY + Timing.SECTION_STAGGER * (index - 1)
		local faded = function(): number
			return 1 - Motion.Out(since(delay, Timing.SECTION))
		end

		return create("Frame")({
			Name = data.Text,
			Position = UDim2.fromOffset(Layout.SECTION_X, sectionYs[index] - Layout.LIST_TOP),
			Size = UDim2.fromOffset(Layout.SECTION_WIDTH, Layout.SECTION_RULE_Y + 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Components.Picture(data.Icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.SECTION_ICON.X, Layout.SECTION_ICON.Y),
				Size = Components.PictureBox(data.IconSize),
				ImageTransparency = faded,
				ZIndex = 2,
			}),
			label({
				Position = UDim2.fromOffset(Layout.SECTION_TITLE_X, 0),
				Size = UDim2.fromOffset(300, Layout.SECTION_TITLE_SIZE),
				TextSize = Layout.SECTION_TITLE_SIZE,
				TextTransparency = faded,
				Text = data.Text,
			}),
			rule(UDim2.fromOffset(0, Layout.SECTION_RULE_Y), Layout.SECTION_WIDTH, function()
				return since(delay, Timing.RULE)
			end),
		})
	end

	-- Each row's card, by its order: the pad's stops, walked top to bottom (wired once the screen is built).
	local cards: { GuiObject } = table.create(#state.Volumes + #state.Toggles)

	-- One row: his violet card with its words on the left and its controls on the right. `spec` is Order (its place in
	-- the deal), Y, Text, Description (nil for none), ResetAt (the UiClock time its reset last sent it home) and Build,
	-- which is handed the row's count-up and whether the pad's selection is on it, and returns what stands on the
	-- right. On a pad the whole card is the stop, as the hand's hover is: its left and right stay on it, where they move
	-- its control (SettingsController).
	local function row(spec: { [string]: any }): CanvasGroup
		local text: string, description: string? = spec.Text, spec.Description
		local order: number = spec.Order
		local delay = Timing.ROW_DELAY + Timing.ROW_STAGGER * (order - 1)
		local isHovered = source(false)
		local isPicked = function(): boolean
			return state.PickedRow() == order
		end
		local hover = Controls.Spring(function()
			return if isHovered() then 1 else 0
		end, 0.2, 0.9)
		local counted = function(): number
			return Motion.Out(since(delay + Timing.COUNT_DELAY, Timing.COUNT))
		end
		-- The light crosses as the row lands, and again as its reset sends it home. Derived, so that once both are
		-- over the clock ticking for another row redraws nothing here.
		local sheen = derive(function(): number
			return math.min(
				since(delay + Timing.ROW_SHEEN_DELAY, Timing.ROW_SHEEN),
				Progress(state.Now(), spec.ResetAt(), Timing.ROW_SHEEN)
			)
		end)

		return create("CanvasGroup")({
			Name = text,
			Position = function()
				local slide = Timing.ROW_SLIDE * (1 - Motion.Decelerate(since(delay, Timing.ROW)))
				return UDim2.fromOffset(
					Layout.ROW_X + math.round(slide) - Layout.ROW_MARGIN,
					spec.Y - Layout.LIST_TOP - Layout.ROW_MARGIN
				)
			end,
			Size = UDim2.fromOffset(
				Layout.ROW_SIZE.X + 2 * Layout.ROW_MARGIN,
				Layout.ROW_SIZE.Y + 2 * Layout.ROW_MARGIN
			),
			BackgroundTransparency = 1,
			ZIndex = 2,
			-- Shutting, the scroll fades it with everything in it.
			GroupTransparency = function()
				return 1 - Motion.Out(since(delay, Timing.ROW_FADE))
			end,
			Components.Card({
				Accent = ROW_ACCENT,
				Face = ROW_FACE,
				Tint = 0.1,
				Edge = 2,
				Wide = true,
				GlowTransparency = function()
					return Lerp(Timing.ROW_GLOW, Timing.HOVER_GLOW, hover())
				end,
			}, {
				Name = "Row",
				Position = UDim2.fromOffset(Layout.ROW_MARGIN, Layout.ROW_MARGIN),
				Size = UDim2.fromOffset(Layout.ROW_SIZE.X, Layout.ROW_SIZE.Y),
				Selectable = true,
				vide.action(function(instance: Instance)
					local card = instance :: GuiObject
					cards[order] = card
					card.NextSelectionLeft = card
					card.NextSelectionRight = card
				end),
				MouseEnter = function()
					isHovered(true)
				end,
				MouseLeave = function()
					isHovered(false)
				end,
				SelectionGained = function()
					isHovered(true)
					state.PickedRow(order)
				end,
				SelectionLost = function()
					isHovered(false)
					if state.PickedRow() == order then state.PickedRow(0) end
				end,
				Components.Brackets(hover, 0.65, 20),
				label({
					Name = "Label",
					Position = UDim2.fromOffset(
						Layout.LABEL_X,
						if description then Layout.LABEL_HIGH_Y else Layout.LABEL_Y
					),
					Size = UDim2.fromOffset(440, Layout.LABEL_SIZE),
					TextSize = Layout.LABEL_SIZE,
					Text = text,
				}),
				if description
					then label({
						Name = "Description",
						Position = UDim2.fromOffset(Layout.LABEL_X, Layout.DESCRIPTION_Y),
						Size = UDim2.fromOffset(440, Layout.DESCRIPTION_SIZE),
						FontFace = Font.DisplayBold,
						TextSize = Layout.DESCRIPTION_SIZE,
						TextColor3 = Palette.Lavender,
						Text = description,
					})
					else nil,
				spec.Build(counted, isPicked),
				create("Frame")({
					Name = "SheenWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 5,
					Components.Sheen(sheen, 5),
				}),
			}),
		})
	end

	local function middle(x: number): UDim2
		return UDim2.new(0, x, 0.5, 0)
	end

	local volumeCount, toggleCount = #state.Volumes, #state.Toggles
	local rows = table.create(volumeCount + toggleCount)
	for index, volume in state.Volumes do
		rows[index] = row({
			Order = index,
			Y = volumeYs[index],
			Text = volume.Label,
			ResetAt = volume.ResetAt,
			Build = function(counted: () -> number, isPicked: () -> boolean)
				return {
					Controls.Slider(volume, actions, counted, { Position = middle(Layout.SLIDER_X) }, isPicked),
					Controls.Reset(
						state,
						function()
							return volume.Value() ~= volume.Default
						end,
						volume.ResetAt,
						function()
							actions.ResetVolume(volume)
						end,
						{ Position = middle(Layout.RESET_X) },
						isPicked
					),
				}
			end,
		})
	end

	for index, toggle in state.Toggles do
		rows[volumeCount + index] = row({
			Order = volumeCount + index,
			Y = toggleYs[index],
			Text = toggle.Label,
			Description = toggle.Description,
			ResetAt = toggle.ResetAt,
			Build = function(_, isPicked: () -> boolean)
				return {
					Controls.Switch(state, toggle, actions, { Position = middle(Layout.SWITCH_X) }, isPicked),
					Controls.Reset(
						state,
						function()
							return toggle.IsOn() ~= toggle.Default
						end,
						toggle.ResetAt,
						function()
							actions.ResetToggle(toggle)
						end,
						{ Position = middle(Layout.RESET_X) },
						isPicked
					),
				}
			end,
		})
	end

	-- The scroll between the header's rule and the footer's, as tall as the panel leaves it.
	local listHeight = derive(function(): number
		return state.Height() - Layout.LIST_TOP - Layout.FOOTER_RULE_UP
	end)
	local scrolled = source(0)
	local range = derive(function(): number
		return math.max(canvasHeight - listHeight(), 0)
	end)
	-- A slider under the hand holds the scroll, or a finger dragging it sideways scrolls the page as well.
	local isSliding = derive(function(): boolean
		for _, volume in state.Volumes do
			if volume.IsDragging() then return true end
		end

		return false
	end)
	-- Each end fades the rows under it as far as there is more past it, so a page at its top shows its first header
	-- whole and a row half under the footer reads as going on.
	local edges = derive(function(): NumberSequence
		local fade = math.min(Layout.EDGE_FADE / math.max(listHeight(), 1), 0.45)
		local y = scrolled()
		return NumberSequence.new({
			NumberSequenceKeypoint.new(0, math.clamp(y / Layout.EDGE_FADE, 0, 1)),
			NumberSequenceKeypoint.new(fade, 0),
			NumberSequenceKeypoint.new(1 - fade, 0),
			NumberSequenceKeypoint.new(1, math.clamp((range() - y) / Layout.EDGE_FADE, 0, 1)),
		})
	end)
	local sections = {}
	for index in SECTIONS do
		if sectionYs[index] then table.insert(sections, section(index)) end
	end
	-- CanvasPosition is in screen px, the rows in design px (Scrollbar.Units).
	local list: ScrollingFrame
	list = create("ScrollingFrame")({
		Name = "List",
		Size = function()
			return UDim2.new(1, 0, 0, listHeight())
		end,
		BackgroundTransparency = 1,
		BorderSizePixel = 0,
		CanvasSize = UDim2.fromOffset(0, canvasHeight),
		ScrollingDirection = Enum.ScrollingDirection.Y,
		ScrollBarThickness = 0,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		ScrollingEnabled = function()
			return not isSliding()
		end,
		vide.changed("CanvasPosition", function(position: Vector2)
			-- Also heard once as the list is made, before it is `list`: at 0 then, in any units.
			scrolled(if list then position.Y / Scrollbar.Units(list) else position.Y)
		end),
		sections,
		rows,
	}) :: ScrollingFrame
	-- Every open starts at the top, dealt in from there; set as it opens, so it never draws a frame where it was left.
	vide.effect(function()
		if not state.IsOpen() then return end
		vide.untrack(function()
			list.CanvasPosition = Vector2.zero
		end)
	end)

	-- 1 to 0 as the header's words arrive; 0 while the screen shuts.
	local away = function(): number
		return 1 - Motion.Decelerate(since(Timing.TITLE_DELAY, Timing.TITLE))
	end
	-- 1 falling to 0 after a change is sent. Derived: at 0 the clock's ticks redraw nothing.
	local saved = derive(function(): number
		return Motion.Fade(state.Now(), state.SavedAt(), Timing.SAVED)
	end)
	local footer = function(): number
		return 1 - Motion.Out(since(Timing.FOOTER_DELAY, Timing.FOOTER))
	end
	-- How far EXIT still has to come, 1 to 0. Derived: at rest the clock's ticks redraw nothing.
	local exitGone = derive(function(): number
		if state.IsOpen() then return 1 - Motion.Decelerate(Progress(elapsed(), Timing.EXIT_DELAY, Timing.EXIT)) end
		return Motion.Accelerate(Progress(elapsed(), 0, Timing.CLOSE))
	end)

	-- The footer's two buttons, for the pad's walk.
	local resetAll: GuiObject = nil :: any
	local exit: GuiObject = nil :: any

	local screen = create("Frame")({
		Name = "Settings",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		Visible = function()
			return shown() > 0.001
		end,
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
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 1),
			Position = function()
				return UDim2.new(0.5, 0, 0.5, Layout.BOTTOM + math.round(drop()))
			end,
			Size = function()
				return UDim2.fromOffset(Layout.SIZE.X, state.Height())
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			-- A press on the panel stops here. A Frame lets it through to the dim, which would shut the screen.
			create("TextButton")({
				Name = "Sink",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
			}),
			create("CanvasGroup")({
				Name = "Chrome",
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - shown()
				end,
				-- Longer than the streak texture: its window starts at the corner and it is tiled across.
				Components.Panel({ Brackets = true, TexturePhase = Vector2.zero, Wide = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
					create("Frame")({
						Name = "Header",
						Size = UDim2.new(1, 0, 0, Layout.HEADER_RULE.Y),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 2,
						create("Frame")({
							Name = "Title",
							Position = function()
								return UDim2.fromOffset(-math.round(Timing.TITLE_SLIDE * away()), 0)
							end,
							Size = UDim2.fromScale(1, 1),
							BackgroundTransparency = 1,
							Components.Picture(EIcons.Gear, {
								AnchorPoint = Vector2.new(0.5, 0.5),
								Position = UDim2.fromOffset(Layout.HEADER_ICON.X, Layout.HEADER_ICON.Y),
								Size = Components.PictureBox(Layout.HEADER_ICON_SIZE),
								ImageTransparency = away,
								ZIndex = 2,
							}),
							label({
								Position = UDim2.fromOffset(Layout.TITLE.X, Layout.TITLE.Y),
								Size = UDim2.fromOffset(400, Layout.TITLE_SIZE),
								TextSize = Layout.TITLE_SIZE,
								TextTransparency = away,
								Text = "SETTINGS",
							}),
						}),
					}),
					rule(
						UDim2.fromOffset(Layout.HEADER_RULE.X, Layout.HEADER_RULE.Y),
						Layout.HEADER_RULE_WIDTH,
						function()
							return since(Timing.RULE_DELAY, Timing.RULE)
						end
					),
					rule(UDim2.new(0, Layout.SECTION_X, 1, -Layout.FOOTER_RULE_UP), Layout.SECTION_WIDTH, function()
						return since(Timing.FOOTER_DELAY - 0.1, Timing.RULE)
					end),
					label({
						Name = "Hint",
						Position = UDim2.new(0, Layout.HINT_X, 1, -Layout.HINT_UP),
						Size = UDim2.fromOffset(400, Layout.HINT_SIZE),
						FontFace = Font.DisplayBold,
						TextSize = Layout.HINT_SIZE,
						TextTransparency = footer,
						Text = "CHANGES SAVE AUTOMATICALLY",
						TextColor3 = function()
							local flash = saved()
							return Palette.Lavender:Lerp(Palette.White, flash * flash)
						end,
					}),
					Controls.ResetSlab("RESET ALL", hasChanges, actions.AskResetAll, {
						Position = UDim2.new(0, Layout.RESET_ALL_X, 1, -Layout.RESET_ALL_UP),
						Size = UDim2.fromOffset(Layout.RESET_ALL_SIZE.X, Layout.RESET_ALL_SIZE.Y),
						ZIndex = 3,
						vide.action(function(instance: Instance)
							resetAll = instance :: GuiObject
						end),
					}),
				}),
			}),
			-- A group, so the rows fade at its ends: the scroll's own clip would cut them off hard.
			create("CanvasGroup")({
				Name = "Scroll",
				Position = UDim2.fromOffset(0, Layout.LIST_TOP),
				Size = function()
					return UDim2.new(1, 0, 0, listHeight())
				end,
				BackgroundTransparency = 1,
				ZIndex = 2,
				GroupTransparency = function()
					return 1 - shown()
				end,
				create("UIGradient")({
					Rotation = 90,
					Transparency = edges,
				}),
				list,
			}),
			Scrollbar.Build(list, {
				Length = function(): number
					return listHeight() - 2 * Layout.SCROLLBAR_PAD
				end,
				Shown = shown,
			}, {
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.SCROLLBAR_X, Layout.LIST_TOP + Layout.SCROLLBAR_PAD),
				ZIndex = 4,
			}),
		}),
		-- His 1920 x 1080 round the screen's middle, where EXIT has its place.
		create("Frame")({
			Name = "Bottom",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Components.Exit(exitGone, actions.Close, {
				vide.action(function(instance: Instance)
					exit = instance :: GuiObject
				end),
			}),
		}),
		Confirm.Build(state, actions),
	})

	-- The pad walks down the rows, then RESET ALL while there is anything to reset, then EXIT, and round to the first
	-- row; up the other way.
	vide.effect(function()
		local canReset = hasChanges()
		local first, last = cards[1], cards[#cards]
		if not first or not last or not resetAll or not exit then return end
		local belowRows = if canReset then resetAll else exit
		for index, card in cards do
			card.NextSelectionUp = cards[index - 1] or exit
			card.NextSelectionDown = cards[index + 1] or belowRows
		end
		resetAll.NextSelectionUp = last
		resetAll.NextSelectionDown = exit
		exit.NextSelectionUp = belowRows
		exit.NextSelectionDown = first
	end)

	return screen
end

return SettingsUI
