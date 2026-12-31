--!nonstrict
-- ADJUST (PlanCosmetics.md sections 3 and 4): where the picked slot's look sits, to take it out of another it goes
-- through. A settings row a value (EquipmentCore.ADJUSTS: HEIGHT, FORWARD, SIDEWAYS, TURN, SIZE), the settings
-- slider, the value as a field it can be typed into (Bits.NumberField: on a pad the row's stop, stepped by left and
-- right) and its own reset, lit gold only while the value has moved; the foot RESET ALL, or, moving a look without the
-- STYLE pass, the pass's gold slab (a try-on, as COLORS'). The avatar moves with the knob as it is dragged; the look is
-- sent as it is let go.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Controls = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI.Controls)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parent.Parts)
local Bits = require(script.Parent.Bits)
local Types = require(script.Parent.Parent.Types)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Layout = Bits.Layout
local LOOKS = EquipmentCore.LookById

-- The settings rows' plate (his card in the settings screen's colours), 652 across: six of them fit over the foot
-- 56 tall and 14 apart (the settings' 62 and 16 took the sixth into it).
local Look = table.freeze({
	ROW = Vector2.new(652, 56),
	PITCH = 70,
	ACCENT = Color3.fromRGB(118, 93, 180),
	FACE = Color3.fromRGB(26, 17, 48),
	WORD_X = 20,
	WORD_TEXT = 24,
	-- The track's left end, and the value's field between the knob's right end and the reset.
	TRACK_LEFT = 170,
	FIELD_X = 520,
	FIELD = Vector2.new(64, 40),
	FIELD_TEXT = 24,
	RESET_FROM_RIGHT = 36,
	RESET_ALL = 360,
	EMPTY_TEXT = 24,
})

-- The rows top to bottom, by EquipmentCore.ADJUSTS' index (saved in another order): where it sits, then how it turns and
-- how big it is.
local ORDER = table.freeze({ 1, 2, 3, 6, 4, 5 })

local Adjust = {}

local function row(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	look: () -> EquipmentCore.TLook?,
	index: number,
	order: number
): Frame
	local name = EquipmentCore.ADJUSTS[index]
	local value = derive(function(): number
		local current = look()
		if not current then return EquipmentCore.ADJUST_REST end
		local values = state.Dress().Adjusts[current.Id] or state.SavedAdjusts()[current.Id]
		return if values then values[index] or EquipmentCore.ADJUST_REST else EquipmentCore.ADJUST_REST
	end)
	local resetAt = source(-math.huge)
	local slider = {
		Min = 0,
		Max = 100,
		Value = value,
		IsDragging = source(false),
	}
	local sliderActions = {
		DragSlider = function(_, dragged: number)
			slider.IsDragging(true)
			actions.SetAdjust(index, dragged, false)
		end,
		ReleaseSlider = function()
			slider.IsDragging(false)
			actions.SetAdjust(index, value(), true)
		end,
	}
	local dealt = Bits.Dealt(state, Bits.Timing.STAGGER * order, state.TabAt)
	local width, height = Look.ROW.X, Look.ROW.Y
	local function resetRow()
		resetAt(state.Now())
		actions.Stir(0.5)
		actions.SetAdjust(index, EquipmentCore.ADJUST_REST, true)
	end
	local field, isPicked = Bits.NumberField(
		value,
		function(typed: number, isDone: boolean)
			actions.SetAdjust(index, typed, isDone)
		end,
		resetRow,
		Look.FIELD_TEXT,
		{
			Position = UDim2.fromOffset(Look.FIELD_X, height / 2),
			Size = UDim2.fromOffset(Look.FIELD.X, Look.FIELD.Y),
		}
	)

	return Components.Card({ Accent = Look.ACCENT, Face = Look.FACE, Tint = 0.1, Edge = 2, Wide = true }, {
		Name = name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Layout.HEADER.X + width / 2,
			Layout.CONTENT_TOP + (order - 1) * Look.PITCH + height / 2
		),
		Size = UDim2.fromOffset(width, height),
		create("UIScale")({
			Scale = function()
				return 0.9 + 0.1 * dealt()
			end,
		}),
		Bits.Label({
			Name = "Word",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = UDim2.new(0, Look.WORD_X, 0.5, 0),
			AutomaticSize = Enum.AutomaticSize.XY,
			TextSize = Look.WORD_TEXT,
			Text = string.upper(name),
		}),
		Controls.Slider(slider :: any, sliderActions :: any, dealt, {
			Position = UDim2.fromOffset(Look.TRACK_LEFT + Controls.Layout.TRACK.X / 2, height / 2),
		}, isPicked, false),
		field,
		Controls.Reset(
			{ Now = state.Now } :: any,
			function(): boolean
				return value() ~= EquipmentCore.ADJUST_REST
			end,
			resetAt,
			resetRow,
			{
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(width - Look.RESET_FROM_RIGHT, height / 2),
			},
			isPicked
		),
	})
end

function Adjust.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	local look = derive(function(): EquipmentCore.TLook?
		local current = LOOKS[state.Dress().Slots[state.Slot()] or 0]
		return if current and EquipmentCore.CanAdjust(current) then current else nil
	end)
	local isOn = function(): boolean
		return state.Tab() == "Adjust" and (state.Section() == "Head" or state.Section() == "Extras")
	end
	-- Its gestures run only while it is drawn (Parts.WhileOn).
	state = Parts.WhileOn(state, isOn)
	local isMoved = derive(function(): boolean
		local current = look()
		local values = if current then state.Dress().Adjusts[current.Id] else nil
		return values ~= nil and not EquipmentCore.IsAtRest(values)
	end)
	local isSelling = derive(function(): boolean
		return not state.HasPass() and Parts.NeedsPassToMove(state.Dress())
	end)
	local rows = table.create(#ORDER)
	for order, index in ORDER do
		-- Each on its turn, as Colors' rows are: the page in one frame held a phone 0.15 s.
		rows[order] = Kept.Part(function()
			return row(state, actions, look, index, order)
		end)
	end

	return create("Frame")({
		Name = "Adjust",
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		Visible = isOn,
		ZIndex = 3,
		create("Frame")({
			Name = "Rows",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return look() ~= nil
			end,
			ZIndex = 4,
			rows,
		}),
		Bits.Label({
			Name = "Nothing",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromOffset(Layout.PANEL_SIZE.X / 2, Layout.CONTENT_TOP + 60),
			AutomaticSize = Enum.AutomaticSize.XY,
			TextSize = Look.EMPTY_TEXT,
			TextColor3 = Palette.Lavender,
			TextXAlignment = Enum.TextXAlignment.Center,
			Text = "PUT SOMETHING ON TO MOVE IT",
			Visible = function()
				return look() == nil
			end,
		}),
		Controls.ResetSlab(
			"RESET ALL",
			function(): boolean
				return isMoved()
			end,
			actions.ResetAdjust,
			{
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 1, -Layout.FOOT_FROM_BOTTOM + Layout.FOOT.Y / 2),
				Size = UDim2.fromOffset(Look.RESET_ALL, Layout.FOOT.Y),
				Visible = function()
					return look() ~= nil and not isSelling()
				end,
			}
		),
		Bits.UnlockPass(state, actions, function()
			return isOn() and look() ~= nil and isSelling()
		end),
	})
end

return Adjust
