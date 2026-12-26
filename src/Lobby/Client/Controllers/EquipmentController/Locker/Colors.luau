--!nonstrict
-- COLORS (PlanCosmetics.md sections 3 and 4): the picked slot's look's colour slots as chips two across (a gradient's
-- chip shows both its colours), its GRADIENT switch, TOP | BOTTOM, the fade's MIDDLE and BLEND on the left, each a
-- slider, its value as a field it can be typed into (Bits.NumberField) and a reset; the picker on the right (a square
-- of the hue, white across and black down, the hue bar, then the slot's own colour and a curated row of quick colours,
-- and under them the colours picked last, so one colour goes on every bone of a look exactly). Everything paints the
-- avatar as it moves (a drag is sent as it ends); without the STYLE pass a colour is tried on and the foot sells the
-- pass, else the foot is RANDOM | RESET. A chip painted pops, the picker's ring and the knobs follow the hand, and a
-- quick colour picked rings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Controls = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI.Controls)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Bits = require(script.Parent.Bits)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Layout = Bits.Layout
local Timing = Bits.Timing
local Progress = Motion.Progress
local LOOKS = EquipmentCore.LookById

-- From the panel's top left. The left column: the colour slots' chips two across (an Operate plate reaches 10 px at a
-- press: rows 18 apart, columns 24), GRADIENT, TOP | BOTTOM 24 apart, MIDDLE and BLEND. The picker right of it, 30 off.
local Look = table.freeze({
	LEFT = Layout.HEADER.X,
	COLUMN = 300,
	CHIP_ROW = Vector2.new(138, 44),
	CHIP_GAP = Vector2.new(24, 18),
	CHIP = 26,
	CHIP_TEXT = 18,
	SWITCH_GAP = 26,
	STOP = Vector2.new(138, 44),
	STOP_GAP = 24,
	SLIDER_GAP = 40,
	SLIDER_PITCH = 50,
	SLIDER_TEXT = 20,
	SLIDER_LABEL = 84,
	TRACK = 12,
	KNOB = Vector2.new(20, 34),
	-- A fade row's value field and its reset (the settings' one at RESET_SCALE), from the column's right end.
	FIELD = Vector2.new(52, 36),
	FIELD_TEXT = 20,
	FIELD_GAP = 8,
	RESET_SCALE = 0.8,
	PICKER_X = Layout.HEADER.X + 300 + 30,
	-- Short enough for three rows of chips over the foot: the quick colours' two and RECENT.
	SQUARE_HEIGHT = 176,
	HUE_GAP = 18,
	HUE = 26,
	HUE_KNOB = Vector2.new(14, 38),
	RING = 26,
	QUICK_GAP = 22,
	QUICK = 38,
	QUICK_STEP = 56,
	QUICK_ACROSS = 6,
	-- RECENT's mark, in the row's first place.
	RECENT_GLYPH = 28,
	EMPTY_TEXT = 24,
})

-- Where the pieces stand, px at 1080 in the frame they are built in: the locker's below (LOCKER), and a subject's own (TSubject).
export type TPlaces = {
	Slots: Vector2,
	SlotSize: Vector2,
	SlotGap: Vector2,
	Square: Vector2,
	SquareSize: Vector2,
	-- What the square is taller by, and what is under it lower (nil: nothing).
	Grow: (() -> number)?,
	-- What the square starts higher by, its bottom staying put, over a look with one line of slots (nil: nothing).
	SlotLine: number?,
	HueY: number,
	QuickY: number,
	Quick: number,
	QuickStep: Vector2,
	QuickAcross: number,
	-- GRADIENT's left and middle, its switch's right end, and the first stop's top left.
	Gradient: Vector2,
	SwitchRight: number,
	Stops: Vector2,
	StopSize: Vector2,
	StopGap: number,
	-- MIDDLE's and BLEND's row: its left, its middle and its width. A bare one is the word and the slider alone.
	Middle: Vector2,
	Blend: Vector2,
	FadeWidth: number,
	IsBare: boolean,
}
-- The quick colours, after the slot's own: a curated few that go with everything (RANDOM keeps drawing from
-- ColorsCore's own list).
local QUICK =
	table.freeze({ "Red", "Orange", "Gold", "Green", "Cyan", "Blue", "Violet", "Pink", "White", "Grey", "Black" })
-- RECENT: the colours picked last, after its mark (EquipmentController keeps them).
local RECENT = 5
local RESET_SIZE = Controls.Layout.RESET * Look.RESET_SCALE

local LOCKER: TPlaces
do
	-- Under the chips' two lines (a look has four colour slots at most): GRADIENT, then while it is on TOP | BOTTOM and
	-- the fade's rows.
	local top = Layout.CONTENT_TOP
	local gradientTop = top + 2 * (Look.CHIP_ROW.Y + Look.CHIP_GAP.Y) - Look.CHIP_GAP.Y + Look.SWITCH_GAP
	local stopsTop = gradientTop + Controls.Layout.SWITCH.Y + Look.STOP_GAP
	local middleY = stopsTop + Look.STOP.Y + Look.SLIDER_GAP
	local hueTop = top + Look.SQUARE_HEIGHT + Look.HUE_GAP
	LOCKER = table.freeze({
		Slots = Vector2.new(Look.LEFT, top),
		SlotSize = Look.CHIP_ROW,
		SlotGap = Look.CHIP_GAP,
		Square = Vector2.new(Look.PICKER_X, top),
		SquareSize = Vector2.new(Layout.PANEL_SIZE.X - Layout.HEADER.X - Look.PICKER_X, Look.SQUARE_HEIGHT),
		HueY = hueTop,
		QuickY = hueTop + Look.HUE + Look.QUICK_GAP,
		Quick = Look.QUICK,
		QuickStep = Vector2.new(Look.QUICK_STEP, Look.QUICK_STEP),
		QuickAcross = Look.QUICK_ACROSS,
		Gradient = Vector2.new(Look.LEFT, gradientTop + Controls.Layout.SWITCH.Y / 2),
		SwitchRight = Look.LEFT + Look.COLUMN,
		Stops = Vector2.new(Look.LEFT, stopsTop),
		StopSize = Look.STOP,
		StopGap = Look.STOP_GAP,
		Middle = Vector2.new(Look.LEFT, middleY),
		Blend = Vector2.new(Look.LEFT, middleY + Look.SLIDER_PITCH),
		FadeWidth = Look.COLUMN,
		IsBare = false,
	})
end

local Colors = {}

-- Follows a press on `frame` (a mouse button or a touch) wherever the hand goes while it is held: `move` with where
-- it is across and down the frame (0 to 1 each), `release` as it lets go. Heard everywhere only while held.
local function dragOn(move: (across: number, down: number) -> (), release: () -> ()): (InputObject) -> ()
	local frame: GuiObject? = nil
	local held: (InputObject | boolean)? = nil
	local moved: RBXScriptConnection? = nil
	local ended: RBXScriptConnection? = nil
	local function follow(position: Vector3)
		local box = frame
		if not box then return end
		local size = box.AbsoluteSize
		move(
			math.clamp((position.X - box.AbsolutePosition.X) / math.max(size.X, 1), 0, 1),
			math.clamp((position.Y - box.AbsolutePosition.Y) / math.max(size.Y, 1), 0, 1)
		)
	end
	local function stop()
		if not held then return end
		held = nil
		if moved then moved:Disconnect() end
		if ended then ended:Disconnect() end
		moved, ended = nil, nil
		release()
	end
	vide.cleanup(stop)

	return function(input: InputObject)
		local isMouse = input.UserInputType == Enum.UserInputType.MouseButton1
		if held or (not isMouse and input.UserInputType ~= Enum.UserInputType.Touch) then return end
		-- Not a finger sliding in from another control, which fires InputBegan too: the square's drag moved the hue.
		if input.UserInputState ~= Enum.UserInputState.Begin then return end
		held = if isMouse then true else input
		moved = UserInputService.InputChanged:Connect(function(changed: InputObject)
			local isHeld = if isMouse
				then changed.UserInputType == Enum.UserInputType.MouseMovement
				else changed == input
			if isHeld then follow(changed.Position) end
		end)
		ended = UserInputService.InputEnded:Connect(function(finished: InputObject)
			local isHeld = if isMouse
				then finished.UserInputType == Enum.UserInputType.MouseButton1
				else finished == input
			if isHeld then stop() end
		end)
		follow(input.Position)
	end, function(instance: Instance)
		frame = instance :: GuiObject
	end
end

-- A chip of `top` fading to `bottom` (a source of both), corners rounded.
local function chip(colors: () -> (Color3, Color3?), size: number, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Chip",
		Size = UDim2.fromOffset(size, size),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = 5,
		props,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
		create("UIStroke")({ Color = Palette.Ink, Thickness = 2, Transparency = 0.4 }),
		create("UIGradient")({
			Rotation = 90,
			Color = function()
				local top, bottom = colors()
				return ColorSequence.new(top, bottom or top)
			end,
		}),
	})
end

-- One colour slot's chip row: its colours and its name, picked by a press. Pops as it is painted.
local function slotRow(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	look: () -> EquipmentCore.TLook?,
	paints: () -> { ColorsCore.TPaint },
	index: number,
	places: TPlaces
): TextButton
	local size, gap = places.SlotSize, places.SlotGap
	local names = function(): { string }
		local current = look()
		return if current then EquipmentCore.ColorSlotsOf(current) else {}
	end
	local isPicked = derive(function(): boolean
		return state.ColorSlot() == index
	end)
	local hand = Hand.React("Operate")
	local pop, strike = Hand.Kick(Timing.POP_PERIOD, Timing.POP_DAMPING)
	vide.effect(function()
		local change = state.Changed()
		vide.untrack(function()
			if change and change.Kind == "Paint" and change.IsDone and isPicked() and state.Now() - change.At < 0.1 then
				strike(Timing.POP * 0.6)
			end
		end)
	end)
	local column = (index - 1) % 2
	local row = (index - 1) // 2

	return Components.Button({
		Name = `Color{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			places.Slots.X + column * (size.X + gap.X) + size.X / 2,
			places.Slots.Y + row * (size.Y + gap.Y) + size.Y / 2
		),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return names()[index] ~= nil
		end,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			actions.PickColorSlot(index)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return hand.Scale() + pop()
			end,
		}),
		Components.DarkPlate({ Brackets = true, BracketsClosed = isPicked }, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			chip(
				function()
					local current = look()
					if not current then return Palette.Grey, nil end
					return Parts.SlotColors(current, index, paints())
				end,
				Look.CHIP,
				{
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
				}
			),
			Bits.Label({
				Name = "Word",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 10 + Look.CHIP + 10, 0.5, 0),
				Size = UDim2.fromOffset(size.X - Look.CHIP - 30, Look.CHIP_TEXT),
				TextSize = Look.CHIP_TEXT,
				TextScaled = true,
				Text = function()
					return string.upper(names()[index] or "")
				end,
				create("UITextSizeConstraint")({ MaxTextSize = Look.CHIP_TEXT }),
			}),
		}),
	}) :: TextButton
end

-- A fade row (MIDDLE, BLEND): the settings slider's look in what a half column leaves, `value` 0 to 100 (a source),
-- `set` called as it is dragged or stepped (isDone false) and let go; the value's field, and the reset to `default`,
-- gold while the value is elsewhere.
local function fadeRow(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	word: string,
	at: Vector2,
	places: TPlaces,
	value: () -> number,
	set: (number, boolean) -> (),
	default: number
): { Instance }
	local left, top = at.X, at.Y
	local right = left + places.FadeWidth
	local resetX = right - RESET_SIZE / 2
	local fieldX = right - RESET_SIZE - Look.FIELD_GAP - Look.FIELD.X / 2
	local trackX = left + Look.SLIDER_LABEL + Look.KNOB.X / 2
	local trackEnd = if places.IsBare then right else fieldX - Look.FIELD.X / 2 - Look.FIELD_GAP
	local track = trackEnd - Look.KNOB.X / 2 - trackX
	local last = 0
	local grab, bind = dragOn(function(across: number)
		last = math.round(across * 100)
		set(last, false)
	end, function()
		set(last, true)
	end)
	local resetAt = source(-math.huge)
	local function resetRow()
		resetAt(state.Now())
		actions.Stir(0.5)
		set(default, true)
	end
	local field, isPicked
	if not places.IsBare then
		field, isPicked = Bits.NumberField(value, set, resetRow, Look.FIELD_TEXT, {
			Position = UDim2.fromOffset(fieldX, top),
			Size = UDim2.fromOffset(Look.FIELD.X, Look.FIELD.Y),
		})
	end

	return {
		Bits.Label({
			Name = word,
			Position = UDim2.fromOffset(left, top - Look.SLIDER_TEXT / 2),
			Size = UDim2.fromOffset(Look.SLIDER_LABEL, Look.SLIDER_TEXT),
			-- Fitted to its column in the player's language.
			TextSize = TextFit.Fit(word, Look.SLIDER_TEXT, Look.SLIDER_LABEL),
			FontFace = Font.DisplayBold,
			Text = word,
		}),
		create("TextButton")({
			Name = word .. "Track",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.fromOffset(trackX, top),
			Size = UDim2.fromOffset(track, Look.KNOB.Y),
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Selectable = false,
			Text = "",
			ZIndex = 4,
			InputBegan = grab,
			vide.action(bind),
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				Size = UDim2.new(1, 0, 0, Look.TRACK),
				BackgroundColor3 = Palette.Lavender,
				BackgroundTransparency = 0.7,
				BorderSizePixel = 0,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				create("Frame")({
					Name = "Fill",
					Size = function()
						return UDim2.fromScale(value() / 100, 1)
					end,
					BackgroundColor3 = Palette.Pink,
					BorderSizePixel = 0,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
				}),
			}),
			create("Frame")({
				Name = "Knob",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromScale(value() / 100, 0.5)
				end,
				Size = UDim2.fromOffset(Look.KNOB.X, Look.KNOB.Y),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			}),
		}),
		-- Last: a bare row has neither.
		field,
		if field
			then Controls.Reset(
				{ Now = state.Now } :: any,
				function(): boolean
					return math.round(value()) ~= default
				end,
				resetAt,
				resetRow,
				{
					Name = word .. "Reset",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(resetX, top),
					create("UIScale")({ Scale = Look.RESET_SCALE }),
				},
				isPicked
			)
			else nil,
	}
end

-- TOP or BOTTOM (1 or 2 on a bare row: a gun's fade runs along it): which stop the picker sets, its chip that stop's colour.
local function stopPlate(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	isBottom: boolean,
	places: TPlaces,
	color: () -> Color3
): TextButton
	local isPicked = derive(function(): boolean
		return state.IsBottom() == isBottom
	end)
	local hand = Hand.React("Operate", function(): boolean
		return not isPicked()
	end)
	local size = places.StopSize
	local x = places.Stops.X + (if isBottom then size.X + places.StopGap else 0)
	local word = if isBottom then "BOTTOM" else "TOP"
	if places.IsBare then word = if isBottom then "2" else "1" end

	return Bits.Pressable({
		Name = if isBottom then "Bottom" else "Top",
		Face = Components.DarkPlate,
		FaceSpec = { Brackets = true, BracketsClosed = isPicked },
		Hand = hand,
		Dealt = function()
			return 1
		end,
		Activated = function()
			actions.PickStop(isBottom)
		end,
		Position = UDim2.fromOffset(x + size.X / 2, places.Stops.Y + size.Y / 2),
		Size = size,
		Children = {
			chip(
				function()
					return color(), nil
				end,
				24,
				{
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 12, 0.5, 0),
				}
			),
			Bits.Label({
				Name = "Word",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 46, 0.5, 0),
				AutomaticSize = Enum.AutomaticSize.XY,
				TextSize = 20,
				Text = word,
			}),
		},
	})
end

-- A colour chip under the picker: `swatch` painted on the slot (the slot's own colour back for nil), ringed as it is
-- picked; its brackets close while the stop is that colour (`color`). `position` places its middle.
local function swatchChip(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	name: string,
	swatch: Color3?,
	color: () -> Color3,
	isOwn: () -> boolean,
	size: number,
	position: UDim2 | () -> UDim2
): TextButton
	local isPicked = derive(function(): boolean
		if not swatch then return isOwn() end
		-- Colours, not paints: two Flat paints a chip every step of a picker drag were seventeen pairs of tables a frame.
		return not isOwn() and ColorsCore.SameColor(color(), swatch)
	end)
	local hand = Hand.React("Take", function(): boolean
		return not isPicked()
	end)
	local pickedAt = source(-math.huge)
	local ring = derive(function(): number
		return Progress(state.Now(), pickedAt(), Timing.RING)
	end)

	return Components.Button({
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			pickedAt(state.Now())
			actions.Stir(Timing.RING)
			actions.SetColor(swatch, true)
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		create("Frame")({
			Name = "Burst",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = math.round(16 * Motion.Out(ring()))
				return UDim2.new(1, 2 * grow, 1, 2 * grow)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ring() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
			create("UIStroke")({ Color = swatch or Palette.Lavender, Thickness = 3, Transparency = ring }),
		}),
		if swatch
			then Components.FlatSlab({
				Face = swatch,
				Marks = false,
				Brackets = true,
				BracketsClosed = isPicked,
			}, { Name = "Face", Size = UDim2.fromScale(1, 1) })
			else Components.DarkPlate({ Brackets = true, BracketsClosed = isPicked }, {
				Name = "Face",
				Size = UDim2.fromScale(1, 1),
				Components.Picture(EIcons.Reset, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = UDim2.fromOffset(22, 22),
					ZIndex = 5,
				}),
			}),
	}) :: TextButton
end

-- The picker: the square (saturation across, value down) of the stop's hue with its ring, the hue bar, the quick
-- colours and RECENT: returned in those three. `color` is the stop's colour now and `recent` the colours picked last (sources).
local function picker(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	color: () -> Color3,
	isOwn: () -> boolean,
	recent: () -> { Color3 },
	places: TPlaces,
	grow: () -> number,
	raise: () -> number
): (Instance, Instance, { any })
	-- Hue, saturation and value held apart from the colour, which is saved in whole bytes: read back from it, a pale or
	-- dark pick jumped in the square as the hue moved. They follow the colour only when it becomes one they do not make
	-- (another stop or slot, a quick colour, RANDOM).
	local hue = source(0)
	local saturation = source(0)
	local value = source(1)
	local held = function(): Color3
		return Color3.fromHSV(hue(), saturation(), value())
	end
	vide.effect(function()
		local current = color()
		vide.untrack(function()
			if ColorsCore.SameColor(current, held()) then return end
			local h, s, v = current:ToHSV()
			if s > 0.02 and v > 0.02 then hue(h) end
			saturation(s)
			value(v)
		end)
	end)
	local release = function()
		actions.SetColor(held(), true)
	end
	local grabSquare, bindSquare = dragOn(function(across: number, down: number)
		saturation(across)
		value(1 - down)
		actions.SetColor(held(), false)
	end, release)
	-- A slot still its own colour (often a grey) is lifted to one the hue shows on; a picked one keeps its place.
	local grabHue, bindHue = dragOn(function(across: number)
		hue(math.min(across, 0.999))
		if isOwn() then
			saturation(math.max(saturation(), 0.6))
			value(math.max(value(), 0.5))
		end
		actions.SetColor(held(), false)
	end, release)
	local x, width = places.Square.X, places.SquareSize.X
	local hueKeys = table.create(7)
	for index = 0, 6 do
		hueKeys[index + 1] = ColorSequenceKeypoint.new(index / 6, Color3.fromHSV((index / 6) % 1, 1, 1))
	end

	local square = create("TextButton")({
		Name = "Square",
		Position = function()
			return UDim2.fromOffset(x, places.Square.Y - raise())
		end,
		Size = function()
			return UDim2.fromOffset(width, places.SquareSize.Y + grow() + raise())
		end,
		BackgroundColor3 = function()
			return Color3.fromHSV(hue(), 1, 1)
		end,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 4,
		InputBegan = grabSquare,
		vide.action(bindSquare),
		create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
		create("UIStroke")({ Color = Palette.Lavender, Transparency = 0.6, Thickness = 2 }),
		create("Frame")({
			Name = "White",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
			create("UIGradient")({ Transparency = NumberSequence.new(0, 1) }),
		}),
		create("Frame")({
			Name = "Black",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
			create("UIGradient")({ Rotation = 90, Transparency = NumberSequence.new(1, 0) }),
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromScale(saturation(), 1 - value())
			end,
			Size = UDim2.fromOffset(Look.RING, Look.RING),
			BackgroundColor3 = color,
			Visible = function()
				return not isOwn()
			end,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			create("UIStroke")({ Color = Palette.White, Thickness = 4 }),
		}),
	})
	local bar = create("TextButton")({
		Name = "Hue",
		Position = UDim2.fromOffset(x, places.HueY),
		Size = UDim2.fromOffset(width, Look.HUE),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		AutoButtonColor = false,
		Selectable = false,
		Text = "",
		ZIndex = 4,
		InputBegan = grabHue,
		vide.action(bindHue),
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIGradient")({ Color = ColorSequence.new(hueKeys) }),
		create("Frame")({
			Name = "Knob",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromScale(hue(), 0.5)
			end,
			Size = UDim2.fromOffset(Look.HUE_KNOB.X, Look.HUE_KNOB.Y),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 5,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
		}),
	})

	-- The quick colours: the slot's own first (its colour back), then the curated few; under them RECENT's mark and
	-- the colours picked last, newest first, over the places still empty.
	local size = places.Quick
	local pieces: { any } = {}
	local function placeAt(place: number): UDim2
		local column = place % places.QuickAcross
		local row = place // places.QuickAcross
		return UDim2.fromOffset(
			x + column * places.QuickStep.X + size / 2,
			places.QuickY + row * places.QuickStep.Y + size / 2
		)
	end
	for place = 0, #QUICK do
		local name = QUICK[place]
		local swatch = if name then ColorsCore.SWATCHES[ColorsCore.ByName[name]].Color else nil
		table.insert(
			pieces,
			Kept.Part(function()
				return swatchChip(state, actions, name or "Own", swatch, color, isOwn, size, placeAt(place))
			end)
		)
	end

	local recentRow = #QUICK + 1
	table.insert(
		pieces,
		Components.Picture(EIcons.Stopwatch, {
			Name = "RecentMark",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = placeAt(recentRow),
			Size = UDim2.fromOffset(Look.RECENT_GLYPH, Look.RECENT_GLYPH),
			ImageColor3 = Palette.Lavender,
			ZIndex = 4,
		})
	)
	for slot = 1, RECENT do
		table.insert(
			pieces,
			create("Frame")({
				Name = `RecentEmpty{slot}`,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = placeAt(recentRow + slot),
				Size = UDim2.fromOffset(size - 8, size - 8),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				create("UIStroke")({ Color = Palette.Lavender, Thickness = 2, Transparency = 0.75 }),
			})
		)
	end
	-- A chip a colour: one that stays among the last keeps its chip and moves along.
	table.insert(
		pieces,
		vide.values(recent, function(swatch: Color3, index: () -> number): Instance
			return swatchChip(state, actions, "Recent", swatch, color, isOwn, size, function(): UDim2
				return placeAt(recentRow + index())
			end)
		end)
	)

	return square, bar, pieces
end

-- The foot: RANDOM | RESET, or, painting past the look's own colours without the pass, the pass's gold slab.
local function foot(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	isOn: () -> boolean,
	needsPass: () -> boolean
): { Instance }
	local isSelling = derive(function(): boolean
		return not state.HasPass() and needsPass()
	end)
	local half = (Layout.FOOT.X - 22) / 2
	local y = -Layout.FOOT_FROM_BOTTOM + Layout.FOOT.Y / 2
	local function plate(index: number, word: string, glyph: string, press: () -> ()): TextButton
		local pressedAt = source(-math.huge)
		return Bits.Pressable({
			Name = word,
			Face = Components.DarkPlate,
			FaceSpec = { Brackets = true },
			Hand = Hand.React("Operate"),
			Dealt = Bits.Dealt(state, 0.1, state.TabAt),
			Activated = function()
				pressedAt(state.Now())
				actions.Stir(0.45)
				press()
			end,
			Visible = function()
				return isOn() and not isSelling()
			end,
			Position = UDim2.new(0, Layout.HEADER.X + (index - 1) * (half + 22) + half / 2, 1, y),
			Size = Vector2.new(half, Layout.FOOT.Y),
			Children = {
				Bits.GlyphWord(glyph, word, 25, 30, {
					Glyph = {
						Rotation = function()
							return (if index == 1 then 360 else -360)
								* Motion.Decelerate(Progress(state.Now(), pressedAt(), 0.45))
						end,
					},
				}),
			},
		})
	end

	return {
		plate(1, "RANDOM", EIcons.Dice, actions.RandomColors),
		plate(2, "RESET", EIcons.Reset, actions.ResetColors),
		Bits.UnlockPass(state, actions, function()
			return isOn() and isSelling()
		end),
	}
end

-- Something else painted on this panel in place of the locker's worn look (the weapons screen's gun): it as a look (Id, ModelName its
-- paint map's, Cosmetic.Colors its slots), its paints now, whether the colours are up and where their pieces stand. It draws its own
-- RANDOM, RESET and way to the pass, and lays each of the four rows (the slots, the picker, the quick colours, the gradient) in a
-- layer of its own (`Row`), for its way in.
export type TSubject = {
	Look: () -> EquipmentCore.TLook?,
	Paints: () -> { ColorsCore.TPaint },
	IsOn: () -> boolean,
	Places: TPlaces,
	Row: (order: number, content: { any }) -> any,
}

function Colors.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, subject: TSubject?): Frame
	local look = if subject
		then subject.Look
		else derive(function(): EquipmentCore.TLook?
			local current = LOOKS[state.Dress().Slots[state.Slot()] or 0]
			return if current and Parts.CanPaint(current) then current else nil
		end)
	local paints = if subject
		then subject.Paints
		else derive(function(): { ColorsCore.TPaint }
			local current = look()
			if not current then return {} end
			return state.Dress().Paints[current.Id]
				or state.SavedPaints()[current.Id]
				or table.create(#EquipmentCore.ColorSlotsOf(current), ColorsCore.OWN)
		end)
	local paint = function(): ColorsCore.TPaint
		return paints()[state.ColorSlot()] or ColorsCore.OWN
	end
	local isGradient = function(): boolean
		return paint().Bottom ~= nil and paint().Top ~= nil
	end
	-- The colour the picker sets: the stop picked, else the top, else the slot's own.
	local stopColor = function(isBottom: boolean): Color3
		local current = look()
		local picked = paint()
		local stop = if isBottom then picked.Bottom else picked.Top
		if stop then return stop end
		return if current then Parts.OwnColor(current, state.ColorSlot()) else Palette.Grey
	end
	local pickerColor = function(): Color3
		return stopColor(state.IsBottom() and isGradient())
	end
	local isOwn = function(): boolean
		return ColorsCore.IsOwn(paint())
	end
	local isOn = if subject
		then subject.IsOn
		else function(): boolean
			return state.Tab() == "Colors" and state.Section() ~= "Movement" and state.Section() ~= "Outfits"
		end
	local places = if subject then subject.Places else LOCKER
	local function row(order: number, content: { any }): any
		return if subject then subject.Row(order, content) else content
	end
	local grow = places.Grow or function(): number
		return 0
	end
	local raise = derive(function(): number
		local current = look()
		return if current and #EquipmentCore.ColorSlotsOf(current) <= 2 then places.SlotLine or 0 else 0
	end)
	local underSquare = function(): UDim2
		return UDim2.fromOffset(0, grow())
	end
	-- Its gestures run only while it is drawn (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)

	local rows = {}
	for index = 1, 4 do
		-- Each on its turn, and the gradient's: the page in one frame held a phone 0.2 s.
		table.insert(
			rows,
			Kept.Part(function()
				return slotRow(state, actions, look, paints, index, places)
			end)
		)
	end
	local switchRow = {
		IsOn = isGradient,
		ChangedAt = state.ColorSlotAt,
	}
	local fadeOf = function(key: "Middle" | "Blend"): () -> number
		return function(): number
			return paint()[key]
		end
	end
	local setFade = function(key: "Middle" | "Blend"): (number, boolean) -> ()
		return function(value: number, isDone: boolean)
			actions.SetFade(key, value, isDone)
		end
	end
	local square, bar, quick = picker(state, actions, pickerColor, isOwn, state.RecentColors, places, grow, raise)

	return create("Frame")({
		Name = "Colors",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		create("Frame")({
			Name = "Painting",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return look() ~= nil
			end,
			ZIndex = 3,
			row(1, {
				create("Frame")({
					Name = "ColorRows",
					BackgroundTransparency = 1,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 4,
					rows,
				}),
			}),
			-- The switch and the stops, where the pad walks (LobbyController's List).
			row(4, {
				create("Frame")({
					Name = "GradientRows",
					BackgroundTransparency = 1,
					Position = underSquare,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 4,
					Bits.Label({
						Name = "Gradient",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromOffset(places.Gradient.X, places.Gradient.Y),
						AutomaticSize = Enum.AutomaticSize.XY,
						TextSize = 22,
						FontFace = Font.DisplayBold,
						Text = "GRADIENT",
					}),
					Controls.Switch(
						{ Now = state.Now } :: any,
						switchRow :: any,
						{
							SetToggle = function(_, isWanted: boolean)
								actions.SetGradient(isWanted)
							end,
						} :: any,
						{
							AnchorPoint = Vector2.new(0.5, 0.5),
							Position = UDim2.fromOffset(
								places.SwitchRight - Controls.Layout.SWITCH.X / 2,
								places.Gradient.Y
							),
						}
					),
					create("Frame")({
						Name = "Stops",
						BackgroundTransparency = 1,
						Size = UDim2.fromScale(1, 1),
						Visible = isGradient,
						ZIndex = 4,
						Kept.Part(function()
							return stopPlate(state, actions, false, places, function()
								return stopColor(false)
							end)
						end),
						Kept.Part(function()
							return stopPlate(state, actions, true, places, function()
								return stopColor(true)
							end)
						end),
						Kept.Part(function()
							return fadeRow(
								state,
								actions,
								"MIDDLE",
								places.Middle,
								places,
								fadeOf("Middle"),
								setFade("Middle"),
								ColorsCore.DEFAULT_MIDDLE
							)
						end),
						Kept.Part(function()
							return fadeRow(
								state,
								actions,
								"BLEND",
								places.Blend,
								places,
								fadeOf("Blend"),
								setFade("Blend"),
								ColorsCore.DEFAULT_BLEND
							)
						end),
					}),
				}),
			}),
			row(2, {
				square,
				create("Frame")({
					Name = "HueRow",
					BackgroundTransparency = 1,
					Position = underSquare,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 4,
					bar,
				}),
			}),
			row(3, {
				create("Frame")({
					Name = "QuickColors",
					BackgroundTransparency = 1,
					Position = underSquare,
					Size = UDim2.fromScale(1, 1),
					ZIndex = 4,
					quick,
				}),
			}),
		}),
		if subject
			then nil
			else Bits.Label({
				Name = "Nothing",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.PANEL_SIZE.X / 2, Layout.CONTENT_TOP + 60),
				AutomaticSize = Enum.AutomaticSize.XY,
				TextSize = Look.EMPTY_TEXT,
				TextColor3 = Palette.Lavender,
				TextXAlignment = Enum.TextXAlignment.Center,
				Text = function()
					return if LOOKS[state.Dress().Slots[state.Slot()] or 0]
						then "THIS LOOK KEEPS ITS OWN COLORS"
						else "PUT SOMETHING ON TO PAINT IT"
				end,
				Visible = function()
					return look() == nil
				end,
			}),
		if subject
			then nil
			else foot(state, actions, function()
				return isOn() and look() ~= nil
			end, function(): boolean
				return Parts.NeedsPass(state.Dress())
			end),
	})
end

return Colors
