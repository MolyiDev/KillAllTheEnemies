--!nonstrict
-- The settings screen (UIMatt.md, Settings), in both places: the audio sliders, the camera and interface
-- switches, the controls' key slots (two an action, for the device in hand), each row ending in its own reset, and RESET ALL behind a confirm (Confirm.luau). The world dims, the panel
-- drops into place, the rules draw themselves out and the rows are dealt in from the top one after another, each slider
-- running up to its value as it lands, and EXIT drops in under the panel. The rows scroll between the header and the footer, which
-- stay put; the panel keeps clear of the top of the screen. Closed by EXIT or by a click on the dim.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local ExitButton = require(script.Parent.ExitButton)
local Heading = require(script.Parent.Heading)
local Kept = require(script.Parent.Kept)
local Motion = require(script.Parent.Motion)
local ScreenMotion = require(script.Parent.ScreenMotion)
local Theme = require(script.Parent.Theme)
local Scrollbar = require(script.Parent.Scrollbar)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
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
	-- runs into EXIT, so its bottom stands BOTTOM under the screen's middle, at 940 on 1080, as every lobby screen's panel does. Its
	-- top stays TOP_GAP under the top of the screen's strip (the Gems counter's row, Roblox's top bar), as the lobby's
	-- screens' do, so it is shorter than his and the rows scroll.
	SIZE = Vector2.new(1040, 920),
	BOTTOM = 400,
	TOP_GAP = 32,
	MIN_HEIGHT = 560,
	-- The header, as every window's (Heading's Window title): the title row's left and middle, the rule under it, 31 in
	-- from both sides.
	TITLE_ROW = Vector2.new(32, 48),
	HEADER_RULE = Vector2.new(31, 96),
	HEADER_RULE_WIDTH = 978,
	-- A section header (Heading's Section title), from its own corner: the title row's middle, the rule.
	SECTION_X = 40,
	SECTION_WIDTH = 960,
	SECTION_TITLE_MIDDLE = 12,
	SECTION_RULE_Y = Heading.Look.SECTION_RULE_GAP,
	-- Down the panel, as he spaced them: the first section's header, a section's first row under its header, one row
	-- under the next, and the next header under a section's last row.
	FIRST_SECTION_Y = 119,
	SECTION_ROW = 54,
	ROW_PITCH = 82,
	SECTION_GAP = 92,
	ROW_X = 40,
	-- 5 px shorter than his, so two rows stand 16 apart: a row's brackets open to 8 px out under the hand.
	ROW_SIZE = Vector2.new(959, 66),
	-- From a row's corner. A row with a description carries its label higher, the two lines centred as one: the
	-- label's capitals as far under the row's top as the description's baseline stands over its bottom.
	LABEL_X = 24,
	LABEL_Y = 20.5,
	LABEL_HIGH_Y = 6.5,
	LABEL_SIZE = 27,
	DESCRIPTION_Y = 38,
	DESCRIPTION_SIZE = 20,
	-- How wide a row's label and description may run, to 24 px short of its control: a slider's reach, a switch, a
	-- keybind's first slot (a longer language's words take the room; past it they are drawn smaller).
	SLIDER_ROOM = 440,
	SWITCH_ROOM = 738,
	KEY_ROOM = 544,
	SLIDER_X = 654,
	SWITCH_X = 823,
	-- A keybind row's two slots' middles, side by side before its reset.
	KEY_SLOT_X = table.freeze({ 658, 804 }),
	RESET_X = 912,
	-- The footer, up from the panel's bottom: the rule, the hint's top, RESET ALL's middle.
	FOOTER_RULE_UP = 115,
	HINT_X = 40,
	HINT_UP = 72.5,
	HINT_SIZE = 20,
	RESET_ALL_X = 850,
	RESET_ALL_UP = 64,
	-- Every primary slab's 72 px face (78 with its rim).
	RESET_ALL_SIZE = Vector2.new(320, 78),
	-- The scroll runs from under the header's rule to the footer's. Its canvas ends as far under the last row as his
	-- footer rule stood under his last.
	LIST_TOP = 97,
	LIST_END = 25,
	-- Rows scrolled under an edge fade out over this many px, only on a side with more to see.
	EDGE_FADE = 40,
	-- How far past a row's sides the list's veils reach: over its brackets opened under the hand (8 px out).
	VEIL_SPILL = 12,
	-- The bar's middle, in the panel's right margin (the rows end at 999, their brackets open to 1007), and how far in
	-- from the scroll's ends it runs.
	SCROLLBAR_X = 1020,
	SCROLLBAR_PAD = 10,
	-- The room round the panel inside the group that fades it, for the glow and the brackets (a CanvasGroup clips),
	-- and round a row in its holder.
	MARGIN = 48,
	ROW_MARGIN = 28,
})

-- The sections, top to bottom: the last holds the keybinds, each other the sliders and then the toggles naming it
-- (TSliderRow.Section, TToggleRow.Section). A section with no rows (a place or a device that has none of its toggles,
-- a touch screen's keybinds) is left out.
local SECTIONS = table.freeze({
	table.freeze({ Text = "AUDIO", Icon = EIcons.Music }),
	table.freeze({ Text = "CAMERA", Icon = EIcons.Camera }),
	table.freeze({ Text = "INTERFACE", Icon = EIcons.HudScreen }),
	table.freeze({ Text = "CONTROLS", Icon = EIcons.Gear }),
})
local KEYBINDS_SECTION = #SECTIONS

-- The screen's open and shut is every screen's (ScreenMotion).
local Shared = ScreenMotion.Timing
-- The list's wave stops growing past the rows a screen shows (Timing.WAVE_CAP), and the footer comes after it.
local WAVE_CAP = 0.4
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- The panel's title, and each section's on its row in the wave, come in as every title does (ScreenMotion.Title),
	-- each rule drawing out behind its title.
	TITLE_DELAY = Shared.TITLE_DELAY,
	RULE = Shared.RULE,
	-- The list is dealt as one wave down it from the top (ScreenMotion.Deal), the sections' words and rows alike, a
	-- step a row's pitch: each row grows onto its place from its middle, the light crosses it as it lands, and its slider
	-- runs up from nothing. The wave stops growing past the rows a screen shows, so the ones under them are not kept
	-- waiting.
	WAVE_CAP = WAVE_CAP,
	ROW = Shared.DEAL,
	ROW_SHEEN_DELAY = Shared.DEAL - Shared.SHEEN_LEAD,
	ROW_SHEEN = Shared.SHEEN,
	COUNT_DELAY = 0,
	COUNT = Shared.COUNT,
	-- The footer is the wave's last row, after the list.
	FOOTER_DELAY = Shared.DEAL_DELAY + WAVE_CAP + Shared.DEAL_STAGGER,
	FOOTER = 0.3,
	-- Every gesture of an open or a shut is over by now.
	SETTLED = 1.4,
	-- Under the hand a row's glow comes up and its brackets open.
	ROW_GLOW = 0.75,
	HOVER_GLOW = 0.5,
	-- The hint goes white as a change is sent, and falls back.
	SAVED = 0.7,
})

-- His rows' violet edge and the face under it, sampled off the art.
local ROW_ACCENT = Color3.fromRGB(118, 93, 180)
local ROW_FACE = Color3.fromRGB(26, 17, 48)
-- A staff switch that costs frames (TToggleRow.IsDanger): the same card in red.
local DANGER_ACCENT = Color3.fromRGB(230, 60, 72)
local DANGER_FACE = Color3.fromRGB(48, 12, 20)
local DANGER_WORDS = Color3.fromRGB(255, 150, 158)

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

-- Every screen's rule (Heading.Rule), `width` px long, drawing itself out from its left end as `drawn` runs 0 to 1
-- (already eased).
local function rule(position: UDim2, width: number, drawn: () -> number): Frame
	return Heading.Rule({ Width = width, Drawn = drawn }, { Position = position, ZIndex = 2 })
end

-- Where each section's header and each row stands down the panel, from the rows there are (by section, by slider, by
-- toggle and by keybind), and the height of the scroll's canvas under them.
local function placeRows(
	state: Types.TSettingsState
): ({ [number]: number }, { number }, { number }, { number }, number)
	local sectionYs: { [number]: number } = {}
	local sliderYs = table.create(#state.Sliders)
	local toggleYs = table.create(#state.Toggles)
	local keybindYs = table.create(#state.Keybinds)
	-- The row above the first header, as if there were one.
	local lastY = Layout.FIRST_SECTION_Y - Layout.SECTION_GAP
	local function placeRow(section: number, rowYs: { number }, index: number)
		if sectionYs[section] then
			lastY += Layout.ROW_PITCH
		else
			sectionYs[section] = lastY + Layout.SECTION_GAP
			lastY = sectionYs[section] + Layout.SECTION_ROW
		end
		rowYs[index] = lastY
	end

	for section in SECTIONS do
		for index, slider in state.Sliders do
			if slider.Section == section then placeRow(section, sliderYs, index) end
		end
		for index, toggle in state.Toggles do
			if toggle.Section == section then placeRow(section, toggleYs, index) end
		end
	end
	for index in state.Keybinds do
		placeRow(KEYBINDS_SECTION, keybindYs, index)
	end

	return sectionYs, sliderYs, toggleYs, keybindYs, lastY + Layout.ROW_SIZE.Y + Layout.LIST_END - Layout.LIST_TOP
end

function SettingsUI.Build(state: Types.TSettingsState, actions: Types.TActions): Frame
	-- Seconds since the screen was opened or shut, held once every gesture is over, so that the clock ticking for a
	-- row's own gesture works none of the open out again.
	local elapsed = derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Timing.SETTLED)
	end)
	-- How much of the screen is there, 0 to 1: its fade, on the clock both ways.
	local shown = function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end
	-- Px the panel stands off its place (above it).
	local drop = function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end
	-- The light crossing the panel as it lands.
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	-- 0 to 1 as a piece's own gesture runs after the screen opens; all done while it shuts.
	local function since(delay: number, seconds: number): number
		if not state.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end

	local hasChanges = derive(function(): boolean
		for _, row in state.Sliders do
			if row.Value() ~= row.Default then return true end
		end
		for _, row in state.Toggles do
			if row.IsOn() ~= row.Default then return true end
		end
		for _, row in state.Keybinds do
			if not row.IsDefault() then return true end
		end

		return false
	end)

	local sectionYs, sliderYs, toggleYs, keybindYs, canvasHeight = placeRows(state)
	-- The scroll between the header's rule and the footer's, as tall as the panel leaves it.
	local listHeight = derive(function(): number
		return state.Height() - Layout.LIST_TOP - Layout.FOOTER_RULE_UP
	end)
	-- Whether a piece standing at `y` comes in as the screen opens: the list opens at its top (below), so only what
	-- stands in its height then comes in, and the rest stands as it will end and reads no clock (Scrollbar.Seen).
	local function comesIn(y: number): () -> boolean
		return function(): boolean
			return state.IsOpen() and y - Layout.LIST_TOP < listHeight()
		end
	end

	-- How far down the list is scrolled, in design px.
	local scrolled = source(0)
	-- Whether a row standing at `y` is in the list's window, or a row short of it, while the screen is open.
	local function isNear(y: number): () -> boolean
		return function(): boolean
			if not state.IsOpen() then return false end
			local top = y - Layout.LIST_TOP - scrolled()
			return top > -2 * Layout.ROW_PITCH and top < listHeight() + Layout.ROW_PITCH
		end
	end

	-- Where the wave down the list reaches a piece standing at `y`.
	local function waveAt(y: number): number
		return ScreenMotion.Deal(0, 1 + (y - Layout.FIRST_SECTION_Y) / Layout.ROW_PITCH, 1, nil, Timing.WAVE_CAP)
	end

	local function section(index: number): Frame
		local data = SECTIONS[index]
		local delay = waveAt(sectionYs[index])
		local isComing = comesIn(sectionYs[index])
		-- Out with the panel, so no fade of its own while the screen shuts.
		local titleShown = function(): number
			if not isComing() then return 1 end
			return ScreenMotion.Shown(true, elapsed(), delay)
		end

		return create("Frame")({
			Name = data.Text,
			Position = UDim2.fromOffset(Layout.SECTION_X, sectionYs[index] - Layout.LIST_TOP),
			Size = UDim2.fromOffset(Layout.SECTION_WIDTH, Layout.SECTION_RULE_Y + 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Heading.Title("Section", {
				Text = data.Text,
				Glyph = data.Icon,
				Slide = function()
					return ScreenMotion.Title(isComing(), elapsed(), delay)
				end,
				Shown = titleShown,
			}, {
				Position = UDim2.fromOffset(0, Layout.SECTION_TITLE_MIDDLE),
			}),
			rule(UDim2.fromOffset(0, Layout.SECTION_RULE_Y), Layout.SECTION_WIDTH, function()
				return ScreenMotion.Rule(isComing(), elapsed(), delay)
			end),
		})
	end

	-- Each row's card, by its order: the pad's stops, walked top to bottom (wired once the screen is built).
	local cards: { GuiObject } = table.create(#state.Sliders + #state.Toggles + #state.Keybinds)

	-- One row: his violet card with its words on the left and its controls on the right. `spec` is Order (its place in
	-- the deal), Y, Text, Description (nil for none), Room (how wide they run), ResetAt (the UiClock time its reset last
	-- sent it home) and Build, which is handed the row's count-up and whether the pad's selection is on it, and returns
	-- what stands on the right; IsDanger draws it red. On a pad the whole card is the stop, as the hand's hover is: its
	-- left and right stay on it, where they move its control (SettingsController).
	local function row(spec: { [string]: any }): Frame
		local text: string, description: string? = spec.Text, spec.Description
		local room: number = spec.Room
		local order: number = spec.Order
		local isDanger = spec.IsDanger == true
		local delay = waveAt(spec.Y)
		local isComing = comesIn(spec.Y)
		-- 0 to 1 as the row's own gesture runs after the screen opens; all done for a row out of view.
		local function rowSince(at: number, seconds: number): number
			if not isComing() then return 1 end
			return Progress(elapsed(), at, seconds)
		end
		local isHovered = source(false)
		local isPicked = function(): boolean
			return state.PickedRow() == order
		end
		local hover = Controls.Spring(function()
			return if isHovered() then 1 else 0
		end, 0.2, 0.9)
		local counted = function(): number
			return Motion.Out(rowSince(delay + Timing.COUNT_DELAY, Timing.COUNT))
		end
		-- The light crosses as the row lands, and again as its reset sends it home. Derived, so that once both are
		-- over the clock ticking for another row redraws nothing here.
		local sheen = derive(function(): number
			return math.min(
				rowSince(delay + Timing.ROW_SHEEN_DELAY, Timing.ROW_SHEEN),
				Progress(state.Now(), spec.ResetAt(), Timing.ROW_SHEEN)
			)
		end)

		-- A Frame that grows in, not a CanvasGroup that fades: a group per row inside the list's group drew the card's
		-- glow as a flat block over its margin in Studio, and past the list's clip (the user's "horizontal purple bars",
		-- 2026-11-30). Shutting, the list's group fades it with everything in it.
		return create("Frame")({
			Name = text,
			-- Grown from its middle, as the orders' cards are: from its corner it read as coming out of the top left.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				Layout.ROW_X + Layout.ROW_SIZE.X / 2,
				spec.Y - Layout.LIST_TOP + Layout.ROW_SIZE.Y / 2
			),
			Size = UDim2.fromOffset(
				Layout.ROW_SIZE.X + 2 * Layout.ROW_MARGIN,
				Layout.ROW_SIZE.Y + 2 * Layout.ROW_MARGIN
			),
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(rowSince(delay, Timing.ROW))
				end,
			}),
			Components.Card({
				Accent = if isDanger then DANGER_ACCENT else ROW_ACCENT,
				Face = if isDanger then DANGER_FACE else ROW_FACE,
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
				-- The card is there at once, as the pad's stop; what is on it out of the window comes a moment later.
				Kept.Soon(function(): { any }
					return {
						Components.Brackets(hover, 0.65, 20),
						label({
							Name = "Label",
							Position = UDim2.fromOffset(
								Layout.LABEL_X,
								if description then Layout.LABEL_HIGH_Y else Layout.LABEL_Y
							),
							Size = UDim2.fromOffset(room, Layout.LABEL_SIZE),
							TextSize = TextFit.Fit(text, Layout.LABEL_SIZE, room),
							Text = text,
						}),
						if description
							then label({
								Name = "Description",
								Position = UDim2.fromOffset(Layout.LABEL_X, Layout.DESCRIPTION_Y),
								Size = UDim2.fromOffset(room, Layout.DESCRIPTION_SIZE),
								FontFace = Font.DisplayBold,
								TextSize = TextFit.Fit(description, Layout.DESCRIPTION_SIZE, room),
								TextColor3 = if isDanger then DANGER_WORDS else Palette.Lavender,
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
					}
				end, isNear(spec.Y)),
			}),
		})
	end

	local function middle(x: number): UDim2
		return UDim2.new(0, x, 0.5, 0)
	end

	local sliderCount, toggleCount = #state.Sliders, #state.Toggles
	local rows = table.create(sliderCount + toggleCount + #state.Keybinds)
	for index, slider in state.Sliders do
		rows[index] = row({
			Order = index,
			Y = sliderYs[index],
			Text = slider.Label,
			Description = slider.Description,
			Room = Layout.SLIDER_ROOM,
			ResetAt = slider.ResetAt,
			Build = function(counted: () -> number, isPicked: () -> boolean)
				return {
					Controls.Slider(slider, actions, counted, { Position = middle(Layout.SLIDER_X) }, isPicked),
					Controls.Reset(
						state,
						function()
							return slider.Value() ~= slider.Default
						end,
						slider.ResetAt,
						function()
							actions.ResetSlider(slider)
						end,
						{ Position = middle(Layout.RESET_X) },
						isPicked
					),
				}
			end,
		})
	end

	for index, toggle in state.Toggles do
		rows[sliderCount + index] = row({
			Order = sliderCount + index,
			Y = toggleYs[index],
			Text = toggle.Label,
			Description = toggle.Description,
			IsDanger = toggle.IsDanger,
			Room = Layout.SWITCH_ROOM,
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

	for index, keybind in state.Keybinds do
		rows[sliderCount + toggleCount + index] = row({
			Order = sliderCount + toggleCount + index,
			Y = keybindYs[index],
			Text = keybind.Label,
			Description = keybind.Description,
			Room = Layout.KEY_ROOM,
			ResetAt = keybind.ResetAt,
			Build = function(_, isPicked: () -> boolean)
				local pieces = {}
				for slot, x in Layout.KEY_SLOT_X do
					pieces[slot] =
						Controls.KeySlot(state, keybind, index, slot, actions, { Position = middle(x) }, isPicked)
				end
				table.insert(
					pieces,
					Controls.Reset(
						state,
						function()
							return not keybind.IsDefault()
						end,
						keybind.ResetAt,
						function()
							actions.ResetKeybind(keybind)
						end,
						{ Position = middle(Layout.RESET_X) },
						isPicked
					)
				)
				return pieces
			end,
		})
	end

	local range = derive(function(): number
		return math.max(canvasHeight - listHeight(), 0)
	end)
	-- A slider under the hand holds the scroll, or a finger dragging it sideways scrolls the page as well.
	local isSliding = derive(function(): boolean
		for _, slider in state.Sliders do
			if slider.IsDragging() then return true end
		end

		return false
	end)
	-- Each end fades the rows under it as far as there is more past it, so a page at its top shows its first header
	-- whole and a row half under the footer reads as going on.
	local function veil(isBottom: boolean): Frame
		local hidden = derive(function(): number
			local y = scrolled()
			local past = if isBottom then range() - y else y
			return math.clamp(past / Layout.EDGE_FADE, 0, 1)
		end)
		return create("Frame")({
			Name = if isBottom then "BottomVeil" else "TopVeil",
			-- Across the rows and their brackets only, clear of the panel's edge and the light inside it, which a flat
			-- colour would cut through.
			AnchorPoint = Vector2.new(0, if isBottom then 1 else 0),
			Position = UDim2.new(0, Layout.ROW_X - Layout.VEIL_SPILL, if isBottom then 1 else 0, 0),
			Size = function()
				return UDim2.new(
					0,
					Layout.ROW_SIZE.X + 2 * Layout.VEIL_SPILL,
					0,
					math.min(Layout.EDGE_FADE, math.round(listHeight() * 0.45))
				)
			end,
			BackgroundColor3 = Components.PANEL_FACE,
			BorderSizePixel = 0,
			ZIndex = 3,
			Visible = function()
				return hidden() > 0
			end,
			create("UIGradient")({
				Rotation = if isBottom then -90 else 90,
				Transparency = function()
					return NumberSequence.new(1 - hidden(), 1)
				end,
			}),
		})
	end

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
		Scrollbar.EngineBarHidden,
		ElasticBehavior = Enum.ElasticBehavior.Never,
		-- Nor while a slot waits for a key: a wheel notch is a key it can take.
		ScrollingEnabled = function()
			return not isSliding() and state.ListeningRow() == 0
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

	-- Px the header's words stand left of their place as they arrive.
	local titleSlide = function(): number
		return ScreenMotion.Title(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
	end
	-- Their fade, on the clock rather than on the slide (UI.md 5o).
	local titleFaded = function(): number
		if not state.IsOpen() then return 0 end
		return 1 - ScreenMotion.Shown(true, elapsed(), Timing.TITLE_DELAY)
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
		return ScreenMotion.Gone(state.IsOpen(), elapsed())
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
			-- Through a group only while the screen opens or shuts: a group kept up drew its glows as flat purple bars
			-- over the footer and the rows in Studio (the user, 2026-11-30, twice).
			Components.FadeGroup("Chrome", shown, {
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
			}, {
				Components.Panel({ Brackets = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
					Components.Sheen(landed, 3, Layout.SIZE.X / Layout.SIZE.Y),
					create("Frame")({
						Name = "Header",
						Size = UDim2.new(1, 0, 0, Layout.HEADER_RULE.Y),
						BackgroundTransparency = 1,
						ClipsDescendants = true,
						ZIndex = 2,
						Heading.Title("Window", {
							Text = "SETTINGS",
							Glyph = EIcons.Gear,
							Slide = titleSlide,
							Shown = function()
								return 1 - titleFaded()
							end,
						}, {
							Position = UDim2.fromOffset(Layout.TITLE_ROW.X, Layout.TITLE_ROW.Y),
						}),
					}),
					rule(
						UDim2.fromOffset(Layout.HEADER_RULE.X, Layout.HEADER_RULE.Y),
						Layout.HEADER_RULE_WIDTH,
						function()
							return ScreenMotion.Rule(state.IsOpen(), elapsed(), Timing.TITLE_DELAY)
						end
					),
					rule(UDim2.new(0, Layout.SECTION_X, 1, -Layout.FOOTER_RULE_UP), Layout.SECTION_WIDTH, function()
						return Motion.Decelerate(since(Timing.FOOTER_DELAY - 0.1, Timing.RULE))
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
			-- The same, and the rows fade into the panel at the list's ends under a veil of its face: the scroll's own clip
			-- would cut them off hard.
			Components.FadeGroup("Scroll", shown, {
				Position = UDim2.fromOffset(0, Layout.LIST_TOP),
				Size = function()
					return UDim2.new(1, 0, 0, listHeight())
				end,
				ZIndex = 2,
			}, {
				list,
				veil(false),
				veil(true),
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
			ExitButton.Build(exitGone, actions.Close, {
				vide.action(function(instance: Instance)
					exit = instance :: GuiObject
				end),
			}),
		}),
		Confirm.Build(state, actions),
		-- While a slot waits for a key, a click anywhere is a mouse button for it (SettingsController takes it), not a
		-- press of whatever is under it.
		create("TextButton")({
			Name = "ListenShield",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			ZIndex = 20,
			Visible = function()
				return state.ListeningRow() ~= 0
			end,
		}),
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
