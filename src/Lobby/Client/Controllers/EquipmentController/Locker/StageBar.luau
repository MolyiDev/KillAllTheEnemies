--!nonstrict
-- The bar under the avatar (PlanCosmetics.md section 4): dark plates centred on the locker's stage in three groups,
-- UNDO REDO (marks only) | RANDOM RESET (worded) | FRONT (a mark only). UNDO and REDO dim while there is nothing to go
-- back or forward to, and their arrow swings the way they go as they are pressed; RANDOM's dice tumble while its roll
-- turns; RESET's arrows spin round once. FRONT turns the avatar, which stays turned as the player leaves it here, back
-- to face the front, and dims while it faces it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Bits = require(script.Parent.Bits)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source
local Layout = Bits.Layout
local Progress = Motion.Progress

local Timing = table.freeze({
	-- After the panel's first rows, one after another.
	DELAY = 0.12,
	STAGGER = 0.05,
	-- A press spins or swings the plate's mark this long; RANDOM's dice turn this fast while the roll does.
	SPIN = 0.45,
	DICE_TURNS = 3,
	IDLE = 0.55,
})

type TTool = {
	-- Its name, and the word on its plate unless it is a mark only.
	Word: string,
	IsMark: boolean?,
	Glyph: string,
	-- A white glyph, lettered as a letter is (the words' face).
	IsLetter: boolean?,
	-- Its plate's width (nil: a square), and whether it opens a group (a wider gap before it).
	Width: number?,
	OpensGroup: boolean?,
	-- How its mark answers a press (degrees): a whole turn this way (Spin), or out this way and back (Swing). And
	-- whether it can be pressed now (nil: always).
	Spin: number?,
	Swing: number?,
	Press: (actions: Types.TEquipmentActions) -> (),
	IsLive: ((state: Types.TEquipmentState) -> boolean)?,
}

local TOOLS: { TTool } = {
	{
		Word = "UNDO",
		IsMark = true,
		Glyph = EIcons.Undo,
		IsLetter = true,
		Swing = -30,
		Press = function(actions)
			actions.Undo()
		end,
		IsLive = function(state)
			return state.CanUndo()
		end,
	},
	{
		Word = "REDO",
		IsMark = true,
		Glyph = EIcons.Redo,
		IsLetter = true,
		Swing = 30,
		Press = function(actions)
			actions.Redo()
		end,
		IsLive = function(state)
			return state.CanRedo()
		end,
	},
	{
		Word = "RANDOM",
		Glyph = EIcons.Dice,
		Width = 190,
		OpensGroup = true,
		Spin = 360,
		Press = function(actions)
			actions.RandomLook()
		end,
	},
	{
		Word = "RESET",
		Glyph = EIcons.Reset,
		IsLetter = true,
		Width = 170,
		Spin = 360,
		Press = function(actions)
			actions.ResetLook()
		end,
	},
	{
		Word = "FRONT",
		IsMark = true,
		Glyph = EIcons.Player,
		OpensGroup = true,
		Press = function(actions)
			actions.FaceFront()
		end,
		IsLive = function(state)
			return state.IsTurned()
		end,
	},
}

-- How far past the buttons their fade reaches: their brackets at a press.
local MARGIN = 24

local StageBar = {}

local function widthOf(spec: TTool): number
	return spec.Width or Layout.TOOL_SQUARE
end

-- `left` is the plate's from the bar's.
local function tool(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	index: number,
	left: number
): TextButton
	local spec = TOOLS[index]
	local isLive = function(): boolean
		return if spec.IsLive then spec.IsLive(state) else true
	end
	local idle = function(): number
		return if isLive() then 0 else Timing.IDLE
	end
	local hand = Hand.React("Operate", isLive)
	local pressedAt = source(-math.huge)
	local dealt = Bits.Dealt(state, Timing.DELAY + Timing.STAGGER * (index - 1))
	local isRandom = spec.Word == "RANDOM"
	local width = widthOf(spec)
	local turn = function(): number
		local now = state.Now()
		if isRandom and state.RollUntil() > now then return (now * 360 * Timing.DICE_TURNS) % 360 end
		local progress = Motion.Decelerate(Progress(now, pressedAt(), Timing.SPIN))
		if spec.Swing then return spec.Swing * math.sin(math.pi * progress) end
		return (spec.Spin or 0) * progress
	end

	return Bits.Pressable({
		Name = spec.Word,
		Face = Components.DarkPlate,
		FaceSpec = { Brackets = true },
		Hand = hand,
		Dealt = dealt,
		Activated = function()
			if not isLive() then return end
			pressedAt(UiClock.Now())
			actions.Stir(Timing.SPIN)
			spec.Press(actions)
		end,
		Position = UDim2.fromOffset(MARGIN + left + width / 2, MARGIN + Layout.TOOL_HEIGHT / 2),
		Size = Vector2.new(width, Layout.TOOL_HEIGHT),
		Children = {
			Bits.GlyphWord(
				spec.Glyph,
				if spec.IsMark then nil else spec.Word,
				Layout.TOOL_TEXT,
				if spec.IsMark then Layout.TOOL_MARK else Layout.TOOL_GLYPH,
				{
					Glyph = { Rotation = turn, ImageTransparency = idle, IsLetter = spec.IsLetter },
					Word = { TextTransparency = idle },
				}
			),
		},
	})
end

function StageBar.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions): Frame
	local buttons = table.create(#TOOLS)
	local width = 0
	for index, spec in TOOLS do
		if index > 1 then
			width += if spec.OpensGroup then Layout.TOOL_GROUP_GAP else Layout.TOOL_GAP
		end
		buttons[index] = tool(state, actions, index, width)
		width += widthOf(spec)
	end

	local arePanelsUp = Parts.ArePanelsUp(state)
	local fade, drop = Parts.ModeShown(state, "Cosmetics")

	return create("Frame")({
		Name = "StageBar",
		BackgroundTransparency = 1,
		Visible = function()
			return arePanelsUp() and fade() > 0
		end,
		Position = function()
			return UDim2.fromOffset(Layout.STAGE_X - width / 2 - MARGIN, Layout.TOOLS_Y - MARGIN + drop())
		end,
		Size = UDim2.fromOffset(width + 2 * MARGIN, Layout.TOOL_HEIGHT + 2 * MARGIN),
		ZIndex = 4,
		create("CanvasGroup")({
			Name = "Fade",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			GroupTransparency = function()
				return 1 - fade()
			end,
			-- The pad walks its buttons by this name (LobbyController's List).
			create("Frame")({
				Name = "StageButtons",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				buttons,
			}),
		}),
	})
end

return StageBar
