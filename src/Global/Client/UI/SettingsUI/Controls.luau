--!nonstrict
-- The settings rows' controls (UIMatt.md, Settings), drawn to his art's measured rects: the slider, the switch, the
-- name field, a keybind's key slots and the reset button every row ends in. At rest each is his render; what moves is the hand's doing.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Components = require(script.Parent.Parent.Components)
local Hand = require(script.Parent.Parent.Hand)
local Lettered = require(script.Parent.Parent.Lettered)
local Motion = require(script.Parent.Parent.Motion)
local Pad = require(script.Parent.Parent.Pad)
local Theme = require(script.Parent.Parent.Theme)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Lerp = Motion.Lerp

-- His drawn rects in px at 1080. A control is placed by its middle, so that it grows from there under the hand.
local Layout = table.freeze({
	-- The slider: the knob's middle rides the track's whole length, so it overhangs both ends by half itself.
	TRACK = Vector2.new(300, 14),
	KNOB = Vector2.new(26, 40),
	-- The hit box reaches this far past the track's ends and over the row's whole height.
	SLIDER_REACH = 16,
	SLIDER_HEIGHT = 71,
	-- The value's right end from the slider's left end, and its letter height.
	VALUE_RIGHT = 372,
	VALUE_SIZE = 24,
	SWITCH = Vector2.new(74, 36),
	SWITCH_EDGE = 1.5,
	SWITCH_KNOB = Vector2.new(30, 28),
	-- The knob's middle from the switch's left end, off and on.
	SWITCH_OFF_X = 19.5,
	SWITCH_ON_X = 54,
	-- A keybind's slot: the key's picture, or its words where it has none (the wheel), on a dark plate.
	KEY_SLOT = Vector2.new(132, 48),
	-- A pad button's picture's height.
	KEY_PICTURE = 40,
	-- A key's cap: its height (and a letter's width), a word's width as its padding and a share a letter, a letter.
	KEY_CAP = 36,
	KEY_CAP_PAD = 20,
	KEY_CAP_LETTER = 13,
	KEY_CAP_TEXT = 22,
	KEY_WORDS = 18,
	-- The + of an empty slot.
	KEY_EMPTY = 30,
	-- PRESS A BUTTON across the slot.
	KEY_ASK = 14,
	RESET = 48,
	RESET_GLYPH = 21,
	-- On a pad, the reset's button on its corner while its row is picked and has something to reset.
	RESET_PAD_KEY = 30,
	-- Room round the reset button inside its holder.
	RESET_MARGIN = 26,
	-- The red slabs' arrow, the gap to their word, and the word: every primary slab's (a 72 px face, its word letter
	-- spaced, its glyph).
	SLAB_GLYPH = 30,
	SLAB_GAP = 14,
	SLAB_TEXT_SIZE = 30,
	SLAB_TRACKING = 3,
})

local Timing = table.freeze({
	-- A slider's fill glides to where a reset or the server put it; under the hand it is the hand.
	GLIDE_PERIOD = 0.3,
	KNOB_PERIOD = 0.14,
	KNOB_HOVER = 1.1,
	KNOB_HELD = 1.22,
	KNOB_GLOW = 0.45,
	-- The switch's knob slides over, lengthening on the way; turned on it throws one ring.
	SWITCH_PERIOD = 0.2,
	SWITCH_DAMPING = 0.8,
	SWITCH_STRETCH = 8,
	RING = 0.45,
	RING_GROW = 14,
	-- A reset button comes alight when its row has left its default, and its arrow turns once back as it is pressed.
	LIT_PERIOD = 0.2,
	SPIN = 0.55,
	PRESS_PERIOD = 0.14,
	HOVER_PERIOD = 0.18,
	-- A slot waiting for a key breathes once in this long; a key landing in it pops it.
	LISTEN_BREATH = 1.1,
	KEY_POP = 0.3,
	KEY_POP_SWELL = 0.08,
})

-- His colours, sampled off the art.
local Look = table.freeze({
	TRACK_TRANSPARENCY = 0.88,
	SWITCH_EDGE_OFF = Color3.fromRGB(119, 97, 181),
	SWITCH_EDGE_ON = Color3.fromRGB(47, 188, 116),
	SWITCH_FACE_OFF = Color3.fromRGB(47, 39, 72),
	SWITCH_FACE_ON = Color3.fromRGB(34, 70, 74),
	SWITCH_KNOB_OFF = Color3.fromRGB(153, 153, 173),
	-- A reset button with nothing to reset, as he dimmed it.
	RESET_IDLE_TRANSPARENCY = 0.56,
})

local Controls = {}

Controls.Layout = Layout

Controls.Spring = Hand.Spring
Controls.Hand = Hand.Track

-- His slider: a pale track, the pink fill, a white knob and the value at its right end. `counted` is 0 to 1 as the
-- row is dealt in, so the fill and the number run up to the value; `props` places the track's middle. `isPicked` is
-- whether the pad's selection is on its row: the knob grows as under the hand. The pad never stands on the slider
-- itself: its row is the stop, and the pad's left and right move it (SettingsController). `hasValue` false leaves the
-- value out, for a row that writes it in a field of its own (the locker's ADJUST).
function Controls.Slider(
	row: Types.TVolumeRow,
	actions: Types.TActions,
	counted: () -> number,
	props: { [any]: any },
	isPicked: () -> boolean,
	hasValue: boolean?
): TextButton
	local isHovered = source(false)
	local track: Frame? = nil
	-- The touch that holds the knob, or true for the mouse; and what follows it while it is held.
	local held: (InputObject | boolean)? = nil
	local moved: RBXScriptConnection? = nil
	local ended: RBXScriptConnection? = nil

	-- Under the hand the fill is the hand; let go, it glides to where a reset or the server put it.
	local glided = Controls.Spring(function()
		return row.Value()
	end, Timing.GLIDE_PERIOD)
	-- Put at rest on the hand while it drags: left to follow, it trailed a fast drag and coasted on after the release.
	vide.effect(function()
		if row.IsDragging() then glided(row.Value()) end
	end)
	local percent = function(): number
		local value = if row.IsDragging() then row.Value() else glided()
		return math.clamp(value, 0, SettingsCore.MAX_VOLUME) * counted()
	end
	-- Both in the steps they are drawn in, so a glide rewrites the fill once a pixel and the number once a percent.
	local filled = vide.derive(function(): number
		return math.round(Layout.TRACK.X * percent() / SettingsCore.MAX_VOLUME)
	end)
	local shown = vide.derive(function(): number
		return math.round(percent())
	end)
	local grip = Controls.Spring(function()
		if row.IsDragging() then return Timing.KNOB_HELD end
		return if isHovered() or isPicked() then Timing.KNOB_HOVER else 1
	end, Timing.KNOB_PERIOD, 0.8)
	local glow = Controls.Spring(function()
		return if row.IsDragging() then 1 else 0
	end, Timing.KNOB_PERIOD)

	local function follow(x: number)
		local bar = track
		if not bar then return end
		local along = math.clamp((x - bar.AbsolutePosition.X) / bar.AbsoluteSize.X, 0, 1)
		actions.DragVolume(row, math.round(along * SettingsCore.MAX_VOLUME))
	end

	local function release()
		if not held then return end
		held = nil
		if moved then moved:Disconnect() end
		if ended then ended:Disconnect() end
		moved, ended = nil, nil
		actions.ReleaseVolume(row)
	end

	-- The hand may leave the slider while it holds the knob, so the move and the release are heard everywhere, and
	-- only while it holds it.
	local function grab(input: InputObject)
		local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
		if held or (not isMouse and input.UserInputType ~= Enum.UserInputType.Touch) then return end
		-- A finger already down fires InputBegan on every slider it slides onto (its state then is Change): only the one
		-- it landed on is held, or a drag that strays up or down moves them all.
		if input.UserInputState ~= Enum.UserInputState.Begin then return end
		held = if isMouse then true else input
		moved = UserInputService.InputChanged:Connect(function(changed: InputObject)
			local isHeld = if isMouse
				then changed.UserInputType == Enum.UserInputType.MouseMovement
				else changed == input
			if isHeld then follow(changed.Position.X) end
		end)
		ended = UserInputService.InputEnded:Connect(function(finished: InputObject)
			local isHeld = if isMouse
				then finished.UserInputType == Enum.UserInputType.MouseButton1
				else finished == input
			if isHeld then release() end
		end)
		follow(input.Position.X)
	end

	vide.cleanup(release)

	return create("TextButton")({
		Name = "Slider",
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.TRACK.X + 2 * Layout.SLIDER_REACH, Layout.SLIDER_HEIGHT),
		BackgroundTransparency = 1,
		AutoButtonColor = false,
		Text = "",
		ZIndex = 3,
		-- The hover only: dragging the menu volume plays its own clicks (SettingsController), and a click on release
		-- would double them.
		MouseEnter = function()
			isHovered(true)
			SoundsCore.PlayHover()
		end,
		MouseLeave = function()
			isHovered(false)
		end,
		InputBegan = grab,
		create("Frame")({
			Name = "Track",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.TRACK.X, Layout.TRACK.Y),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = Look.TRACK_TRANSPARENCY,
			BorderSizePixel = 0,
			vide.action(function(instance: Instance)
				track = instance :: Frame
			end),
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		}),
		create("Frame")({
			Name = "Fill",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Layout.SLIDER_REACH, 0.5, 0),
			Size = function()
				return UDim2.fromOffset(filled(), Layout.TRACK.Y)
			end,
			BackgroundColor3 = Palette.Pink,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		}),
		create("Frame")({
			Name = "Knob",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0, Layout.SLIDER_REACH + filled(), 0.5, 0)
			end,
			Size = UDim2.fromOffset(Layout.KNOB.X, Layout.KNOB.Y),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			create("UIScale")({ Scale = grip }),
			create("UIShadow")({
				Name = "Glow",
				BlurRadius = UDim.new(0, 16),
				Color = Palette.Pink,
				Spread = UDim2.new(),
				Transparency = function()
					return 1 - Timing.KNOB_GLOW * glow()
				end,
				ZIndex = -1,
			}),
		}),
		create("TextLabel")({
			Name = "Value",
			AnchorPoint = Vector2.new(1, 0.5),
			Position = UDim2.new(0, Layout.VALUE_RIGHT, 0.5, 0),
			Size = UDim2.fromOffset(60, Layout.VALUE_SIZE),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = Layout.VALUE_SIZE,
			TextColor3 = Palette.White,
			TextXAlignment = Enum.TextXAlignment.Right,
			Visible = hasValue ~= false,
			AutoLocalize = false,
			Text = function()
				return tostring(shown())
			end,
		}),
		props,
	}) :: TextButton
end

-- One of a keybind row's two slots (`slot`, 1 or 2; the row is `index` down state.Keybinds): a dark plate with the key's
-- picture (a pad's in its brand), the wheel's words, or a faint + while it is empty. Pressed, it waits for a key: its
-- brackets close, it breathes pink and asks for one (SettingsController takes it: any key, a click, a wheel notch;
-- Escape stops the wait). A right click empties it. `props` places its middle. On a pad its row is the stop, its left and right pick the slot
-- (`isPicked` and state.PickedSlot), and A, X and Y are the row's (SettingsController).
function Controls.KeySlot(
	state: Types.TSettingsState,
	row: Types.TKeybindRow,
	index: number,
	slot: number,
	actions: Types.TActions,
	props: { [any]: any },
	isPicked: () -> boolean
): TextButton
	local events, isHovered, isPressed = Controls.Hand()
	local isListening = vide.derive(function(): boolean
		return state.ListeningRow() == index and state.ListeningSlot() == slot
	end)
	local isFocused = function(): boolean
		return isHovered() or (isPicked() and state.PickedSlot() == slot)
	end
	local rise = Controls.Spring(function()
		return if isListening() or isFocused() then 1 else 0
	end, Timing.HOVER_PERIOD)
	local scale = Controls.Spring(function()
		return if isPressed() then 0.95 elseif isFocused() then 1.04 else 1
	end, Timing.PRESS_PERIOD, 0.85)
	-- 0 to 1 and back while it waits for a key, held at 0 otherwise. Derived: at rest the clock redraws nothing.
	local breath = vide.derive(function(): number
		if not isListening() then return 0 end
		local turns = (state.Now() - state.ListeningAt()) / Timing.LISTEN_BREATH
		return (1 - math.cos(turns * 2 * math.pi)) / 2
	end)
	local pop = vide.derive(function(): number
		return Motion.Bump(Motion.Progress(state.Now(), row.LandedAt[slot](), Timing.KEY_POP))
	end)
	local value = row.Keys[slot]
	-- A pad's button as its picture. The keyboard's pictures are another owner's uploads, which this game may not load,
	-- so a key or a mouse button is a keycap with its letter or word, as the HUD's badges are.
	local picture = function(): string
		if isListening() then return "" end
		local keyCode = KeybindsCore.KeyCodeOf(value())
		if not keyCode or KeybindsCore.PlatformOf(value()) ~= EKeybindsPlatform.Gamepad then return "" end
		-- Looked up again when the pad turns out to be another brand.
		Pad.Brand()
		return KeyImages.GetForPad(keyCode)
	end
	local cap = vide.derive(function(): string
		if isListening() or KeybindsCore.PlatformOf(value()) ~= EKeybindsPlatform.PC then return "" end
		local keyCode = KeybindsCore.KeyCodeOf(value())
		return KeybindsCore.WordsOf(value()) or if keyCode then Components.KeyLabel(keyCode) else ""
	end)
	local words = function(): string
		if isListening() then
			return if state.Platform() == EKeybindsPlatform.Gamepad then "PRESS A BUTTON" else "PRESS A KEY"
		end
		return if value() == KeybindsCore.NONE then "+" else ""
	end

	return Components.Button({
		Name = `KeySlot{slot}`,
		Selectable = false,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.KEY_SLOT.X, Layout.KEY_SLOT.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			actions.Listen(row, slot)
		end,
		MouseButton2Click = function()
			if value() ~= KeybindsCore.NONE then
				SoundsCore.PlayClick()
				actions.ClearKey(row, slot)
			end
		end,
		events,
		create("UIScale")({
			Scale = function()
				return scale() + Timing.KEY_POP_SWELL * pop()
			end,
		}),
		Components.DarkPlate({
			-- Only under the hand or while it waits: at rest two slots' brackets crowd the row's own.
			Brackets = rise,
			BracketTransparency = function()
				return 1 - math.clamp(rise(), 0, 1)
			end,
			BracketsClosed = isListening,
			Glow = Palette.Pink,
			GlowTransparency = function()
				return Lerp(0.85, 0.4, math.max(breath(), 0.5 * math.clamp(rise(), 0, 1), pop()))
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			create("ImageLabel")({
				Name = "Key",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -16, 0, Layout.KEY_PICTURE),
				BackgroundTransparency = 1,
				ScaleType = Enum.ScaleType.Fit,
				Image = picture,
				ZIndex = 3,
			}),
			Components.Plaque({
				Name = "Cap",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				-- A letter's cap is square; a word's runs as wide as it needs, inside the slot.
				Size = function()
					local length = utf8.len(cap()) or 1
					local width = if length <= 1
						then Layout.KEY_CAP
						else math.min(Layout.KEY_CAP_PAD + length * Layout.KEY_CAP_LETTER, Layout.KEY_SLOT.X - 16)
					return UDim2.fromOffset(width, Layout.KEY_CAP)
				end,
				Visible = function()
					return cap() ~= ""
				end,
				ZIndex = 3,
				create("TextLabel")({
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = function()
						return if (utf8.len(cap()) or 1) <= 1 then Layout.KEY_CAP_TEXT else Layout.KEY_WORDS
					end,
					TextColor3 = Palette.White,
					-- A key's name stays as it is; the wheel's words are words.
					AutoLocalize = function()
						return KeybindsCore.WordsOf(value()) ~= nil
					end,
					Text = cap,
					ZIndex = 2,
				}),
			}),
			create("TextLabel")({
				Name = "Words",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.new(1, -12, 0, Layout.KEY_EMPTY),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				-- A longer language's PRESS A BUTTON takes a second line (the box holds two of KEY_ASK).
				TextWrapped = true,
				TextSize = function()
					if isListening() then return Layout.KEY_ASK end
					return if value() == KeybindsCore.NONE then Layout.KEY_EMPTY else Layout.KEY_WORDS
				end,
				TextColor3 = function()
					if isListening() then return Palette.White:Lerp(Palette.Pink, breath()) end
					return if value() == KeybindsCore.NONE then Palette.Lavender else Palette.White
				end,
				TextTransparency = function()
					return if value() == KeybindsCore.NONE and not isListening() then 0.5 else 0
				end,
				Text = words,
				ZIndex = 3,
			}),
		}),
		props,
	}) :: TextButton
end

-- His switch: a thin edge round a dim face and a square knob, grey and to the left when off, green and to the right
-- when on. `props` places its middle. In a settings row `isPicked` is whether the pad's selection is on the row, which
-- it answers as it does the hand: the row is the pad's stop then, and its A and left and right flip it
-- (SettingsController). Without it (a switch of its own, the equipment's) the pad selects the switch itself.
function Controls.Switch(
	state: Types.TSettingsState,
	row: Types.TToggleRow,
	actions: Types.TActions,
	props: { [any]: any },
	isPicked: (() -> boolean)?
): TextButton
	local events, isHovered, isPressed = Controls.Hand()
	local on = Controls.Spring(function()
		return if row.IsOn() then 1 else 0
	end, Timing.SWITCH_PERIOD, Timing.SWITCH_DAMPING)
	local scale = Controls.Spring(function()
		return if isPressed() then 0.94 elseif isHovered() or (isPicked and isPicked()) then 1.05 else 1
	end, Timing.PRESS_PERIOD, 0.85)
	-- 0 to 1 after it is turned ON by hand; 1 otherwise, where the ring is not there.
	local ring = vide.derive(function(): number
		if not row.IsOn() then return 1 end
		return Motion.Progress(state.Now(), row.ChangedAt(), Timing.RING)
	end)
	local edge = Layout.SWITCH_EDGE
	local lit = function(): number
		return math.clamp(on(), 0, 1)
	end

	return Components.Button({
		Name = "Switch",
		Selectable = isPicked == nil,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.SWITCH.X, Layout.SWITCH.Y),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Activated = function()
			actions.SetToggle(row, not row.IsOn())
		end,
		events,
		create("UIScale")({ Scale = scale }),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = 2 * Timing.RING_GROW * Motion.Out(ring())
				return UDim2.new(1, grow, 1, grow)
			end,
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Color = Palette.Green,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = function()
					return Lerp(0.2, 1, Motion.Out(ring()))
				end,
			}),
		}),
		-- The edge is a stroke round a face inset by it: at 1.5 px it is not a whole pixel to inset a second frame by.
		create("Frame")({
			Name = "Face",
			Position = UDim2.fromOffset(edge, edge),
			Size = UDim2.new(1, -2 * edge, 1, -2 * edge),
			BorderSizePixel = 0,
			BackgroundColor3 = function()
				return Look.SWITCH_FACE_OFF:Lerp(Look.SWITCH_FACE_ON, lit())
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			create("UIStroke")({
				Thickness = edge,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Color = function()
					return Look.SWITCH_EDGE_OFF:Lerp(Look.SWITCH_EDGE_ON, lit())
				end,
			}),
		}),
		create("Frame")({
			Name = "Knob",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.new(0, Lerp(Layout.SWITCH_OFF_X, Layout.SWITCH_ON_X, on()), 0.5, 0)
			end,
			Size = function()
				local stretch = Timing.SWITCH_STRETCH * Motion.Bump(lit())
				return UDim2.fromOffset(Layout.SWITCH_KNOB.X + stretch, Layout.SWITCH_KNOB.Y)
			end,
			BorderSizePixel = 0,
			ZIndex = 2,
			BackgroundColor3 = function()
				return Look.SWITCH_KNOB_OFF:Lerp(Palette.Green, lit())
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		}),
		props,
	}) :: TextButton
end

-- The reset button a row ends in: his small dark panel with the turning arrow, dim while the row is at its default
-- and gold once it has left it. `isChanged` is whether there is anything to reset, `resetAt` the UiClock time it last
-- was. `props` places its middle. On a pad it is pressed by Y while its row is picked (`isPicked`), and wears Y then.
function Controls.Reset(
	state: Types.TSettingsState,
	isChanged: () -> boolean,
	resetAt: () -> number,
	onReset: () -> (),
	props: { [any]: any },
	isPicked: () -> boolean
): Frame
	local events, isHovered, isPressed = Controls.Hand()
	local lit = Controls.Spring(function()
		return if isChanged() then 1 else 0
	end, Timing.LIT_PERIOD)
	local hover = Controls.Spring(function()
		return if isHovered() and isChanged() then 1 else 0
	end, Timing.HOVER_PERIOD)
	local scale = Controls.Spring(function()
		if not isChanged() then return 1 end
		return if isPressed() then 0.9 elseif isHovered() then 1.08 else 1
	end, Timing.PRESS_PERIOD, 0.85)
	-- Derived, like every gesture read off the clock here: once it is over, the clock ticking for another row
	-- redraws nothing. The arrow points back round to the left, so that is the way it turns.
	local spin = vide.derive(function(): number
		return -360 * Motion.Decelerate(Motion.Progress(state.Now(), resetAt(), Timing.SPIN))
	end)
	local margin = Layout.RESET_MARGIN
	-- Dim at the default: its edge and arrow, not a CanvasGroup over it. A group inside the list's own group drew its
	-- panel's shade as a flat block in Studio (the user's "horizontal purple bars", 2026-11-30).
	local idle = function(): number
		return Lerp(Look.RESET_IDLE_TRANSPARENCY, 0, math.clamp(lit(), 0, 1))
	end

	return create("Frame")({
		Name = "Reset",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Layout.RESET + 2 * margin, Layout.RESET + 2 * margin),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Components.Button({
			Name = "Button",
			Selectable = false,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.RESET, Layout.RESET),
			BackgroundTransparency = 1,
			Interactable = isChanged,
			Components.PadGlyph(
				function(): Enum.KeyCode?
					return if isPicked() and isChanged() then Enum.KeyCode.ButtonY else nil
				end,
				Layout.RESET_PAD_KEY,
				{
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(1, 0),
					ZIndex = 5,
				}
			),
			Activated = function()
				if isChanged() then onReset() end
			end,
			events,
			create("UIScale")({ Scale = scale }),
			Components.Panel({
				HasInsetLine = false,
				Stroke = function()
					return Palette.EdgePink:Lerp(Palette.Pink, hover()):Lerp(Color3.new(), idle())
				end,
			}, {
				Name = "Face",
				Size = UDim2.fromScale(1, 1),
				-- The white arrow lettered as a letter, lavender warming to gold under the hand.
				Lettered.Picture({
					Name = "Arrow",
					Picture = EIcons.Reset,
					Longest = Layout.RESET_GLYPH,
					LetterSize = Layout.RESET_GLYPH,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = function()
						return Palette.Lavender:Lerp(Palette.Gold, math.clamp(lit(), 0, 1))
					end,
					IsLetter = true,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					ZIndex = 2,
					ImageTransparency = idle,
					Rotation = spin,
				}),
			}),
		}),
		props,
	})
end

-- A glossy red slab with the turning arrow and a word (RESET ALL, the confirm's RESET). `isEnabled` false is the grey
-- slab that cannot be pressed. `props` places its middle and sizes it.
function Controls.ResetSlab(
	text: string,
	isEnabled: () -> boolean,
	onActivated: () -> (),
	props: { [any]: any }
): TextButton
	local events, isHovered, isPressed = Controls.Hand()
	local hover = Controls.Spring(function()
		return if isHovered() and isEnabled() then 1 else 0
	end, Timing.HOVER_PERIOD)
	local scale = Controls.Spring(function()
		if not isEnabled() then return 1 end
		return if isPressed() then 0.96 elseif isHovered() then 1.03 else 1
	end, Timing.PRESS_PERIOD, 0.85)
	local ink = function(): number
		return if isEnabled() then 0 else 0.5
	end
	local kind = function(): string
		return if isEnabled() then "Red" else "Off"
	end
	local color = function(): Color3
		return Components.SlabColor(kind())
	end

	return Components.Button({
		Name = "ResetSlab",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Interactable = isEnabled,
		Activated = function()
			if isEnabled() then onActivated() end
		end,
		events,
		create("UIScale")({ Scale = scale }),
		Components.Slab({
			Kind = kind,
			Brackets = true,
			GlowTransparency = function()
				return Lerp(0.6, 0.35, hover())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Words",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 3,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, Layout.SLAB_GAP),
				}),
				Lettered.Picture({
					Picture = EIcons.Reset,
					Longest = Layout.SLAB_GLYPH,
					LetterSize = Layout.SLAB_TEXT_SIZE,
					Color = color,
					IsLetter = true,
					ImageTransparency = ink,
					LayoutOrder = 1,
					ZIndex = 4,
				}),
				Lettered.Tracked({
					Text = text,
					Size = Layout.SLAB_TEXT_SIZE,
					Tracking = Layout.SLAB_TRACKING,
					Color = color,
					TextTransparency = ink,
					LayoutOrder = 2,
					ZIndex = 4,
				}),
			}),
		}),
		props,
	}) :: TextButton
end

return Controls
