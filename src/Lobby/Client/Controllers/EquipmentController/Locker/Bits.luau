--!nonstrict
-- What the locker's pieces share: his mock's layout (tools/uimatt/Locker.story.luau's, approved by the user after three
-- rounds: PlanCosmetics.md section 4), a look's picture on a card or a slot (a movement's its prop or its mark, NONE's
-- a ring struck through), the clock its contents deal in on (a section, a tab or a slot picked deals them again), and
-- a pressable plate or slab in the gloss look that flashes on its gesture and shakes its head at a refusal.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
-- By the PlayerScripts path: a second copy of a controller would register twice.
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parent.Parts)
local Types = require(script.Parent.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local LOOKS = EquipmentCore.LookById
-- The STYLE pass's slab, which its words take their colour from.
local UNLOCK_KIND = "Gold"
-- Between a button's glyph and its word.
local WORD_GAP = 10

local Bits = {}

-- His mock's rects in px at 1080: the rail from the page's left, the panel's contents from its top left (its foot from
-- its bottom: the panel grows up under the top bar, panelTop), the stage's buttons across the page.
Bits.Layout = table.freeze({
	-- The rail: eight lines (ItemCard's wide card: the mark at the left, the word beside it) 30 apart, centred on the
	-- span from under Roblox's top-left buttons down to the panels' bottom. Seven cards with their words under their
	-- marks, 104 tall and 22 apart, read as crammed (the user, 2026-12-13).
	RAIL_X = 40,
	RAIL_TOP = 180,
	RAIL_SPAN = 860,
	RAIL_CARD = Vector2.new(240, 74),
	RAIL_STEP = 104,
	RAIL_GLYPH = 46,
	RAIL_NOTICE = 36,
	-- The stage's bar, centred under the avatar (its stage's middle: EquipmentController's LOCKER_CENTER) in three
	-- groups: UNDO REDO, RANDOM RESET, FRONT. A plate with a word is its own width; one with only a mark is square.
	-- Plates in a group stand 22 apart (their brackets at a press), groups farther, and the whole bar clear of the
	-- rail's and the panel's brackets.
	TOOLS_Y = 852,
	TOOL_HEIGHT = 56,
	TOOL_SQUARE = 64,
	TOOL_GAP = 22,
	TOOL_GROUP_GAP = 64,
	TOOL_GLYPH = 28,
	TOOL_MARK = 34,
	TOOL_TEXT = 24,
	STAGE_X = 682,
	-- The panel: from right of EXIT (EXIT's brackets reach 18 at a press, the panel's stand 6 out) down to 1040.
	PANEL = Vector2.new(1180, 165),
	PANEL_SIZE = Vector2.new(700, 875),
	BRACKET_LENGTH = 24,
	HEADER = Vector2.new(24, 38),
	RULE_Y = 64,
	RULE_WIDTH = 652,
	-- The slots, centred.
	SLOT_TOP = 84,
	SLOT = Vector2.new(124, 140),
	SLOT_STEP = 146,
	SLOT_PICTURE = 92,
	-- ITEMS | COLORS | ADJUST 40 under the slots; a section with none has its rule right under them.
	PILLS_TOP = 264,
	PLAIN_RULE_Y = 248,
	-- The first row under the rule stands as far under it as the slots stand over it (24).
	CONTENT_TOP = 358,
	PLAIN_CONTENT_TOP = 272,
	-- The foot, its top this far over the panel's bottom.
	FOOT = Vector2.new(652, 60),
	FOOT_FROM_BOTTOM = 84,
	-- The grid: four cards across, 24 apart, clear of the scrollbar's room.
	CARD = Vector2.new(140, 182),
	CARD_STEP = Vector2.new(164, 207),
	CARD_TOP = 18,
	PICTURE_BOX = 112,
	COLUMNS = 4,
})

Bits.Timing = table.freeze({
	-- A slot or a card a look goes on: its picture falls in from this far over and this much bigger, the tile flashes
	-- and throws one ring; taken off, its picture is flicked up and fades.
	DROP_FROM = 34,
	DROP_SCALE = 0.5,
	DROP = 0.32,
	FLASH = 0.4,
	RING = 0.5,
	LIFT = 0.24,
	LIFT_TO = 26,
	-- A pressed card's pop.
	POP_PERIOD = 0.26,
	POP_DAMPING = 0.58,
	POP = 0.12,
	-- A refusal shakes this many px for this long.
	SHAKE = 6,
	SHAKE_SECONDS = 0.3,
	-- RANDOM's roll: a slot's picture flips to another this often.
	FLICKER = 0.07,
	-- The contents' deal: a piece's lead in the wave, and each one's grow.
	STAGGER = 0.035,
	DEAL = 0.3,
})

-- A number field (NumberField). Held on a pad it steps at once, again after STEP_DELAY, then every STEP_EVERY: real
-- time, as input repeat is. It holds 0 to 100, so three digits. Its pink edge, faint at rest and lit under the hand,
-- the pad or the keyboard, and its glow while it is typed in.
local Field = table.freeze({
	STEP_DELAY = 0.35,
	STEP_EVERY = 0.05,
	DIGITS = 3,
	EDGE_LIT = 0.1,
	EDGE_REST = 0.7,
	GLOW_TYPING = 0.55,
})

-- What the pad's Y sends home on the field it is on (Bits.ResetPicked), by the field's box.
local fieldResets: { [Instance]: () -> () } = setmetatable({}, { __mode = "k" }) :: any

function Bits.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		ZIndex = 5,
		props,
	})
end

-- A look's rarity colour, grey for none.
function Bits.AccentOf(lookId: number): Color3
	local look = LOOKS[lookId]
	return if look then Parts.RARITIES[look.Rarity].Accent else Palette.Grey
end

-- When the locker's pieces last started coming in: its section or tab picked, or `again` (a stamp).
function Bits.DealtAgain(state: Types.TEquipmentState, again: (() -> number)?): number
	local at = math.max(state.SectionAt(), state.ModeAt())
	return if again then math.max(at, again()) else at
end

-- 0 to 1: a piece of the locker dealt in `delay` after the page comes up, or after its section, tab or slot is picked
-- (`again`, a stamp), over Timing.DEAL. `isComing` as Parts.Dealt's.
function Bits.Dealt(
	state: Types.TEquipmentState,
	delay: number,
	again: (() -> number)?,
	isComing: (() -> boolean)?
): () -> number
	return Parts.Dealt(state, delay, Bits.Timing.DEAL, function(): number
		return Bits.DealtAgain(state, again)
	end, isComing)
end

-- NONE's picture: a ring struck through (WALK's is the player's mark).
local function nonePicture(box: number, transparency: () -> number): Frame
	local size = math.round(box * 0.56)
	return create("Frame")({
		Name = "None",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("UIStroke")({
			Color = Palette.Lavender,
			Thickness = math.max(3, math.round(box / 16)),
			Transparency = function()
				return 0.15 + 0.85 * transparency()
			end,
		}),
		create("Frame")({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.new(1, 0, 0, math.max(3, math.round(box / 16))),
			Rotation = -45,
			BackgroundColor3 = Palette.Lavender,
			BackgroundTransparency = function()
				return 0.15 + 0.85 * transparency()
			end,
			BorderSizePixel = 0,
			ZIndex = 5,
		}),
	})
end

-- The look whose picture draws `look` on a card: a movement's brought look for one with no picture of its own, else
-- itself.
local function shownLook(look: EquipmentCore.TLook): EquipmentCore.TLook
	local brings = if look.Cosmetic then look.Cosmetic.Brings else nil
	return if brings and not look.Icon then EquipmentCore.LookByName[brings] or look else look
end

-- The picture of look `lookId` (a source; 0 is NONE, or `noneWord` WALK's mark), `box` px, in `paints` (a source of
-- its paints, nil for its own colours), dimmed while `isLocked`. A look is its render, or painted its model
-- (Parts.Picture); a movement its prop's render (the broom), its brought look's or its mark.
function Bits.Picture(
	lookId: () -> number,
	box: number,
	paints: ((number) -> any)?,
	isLocked: (() -> boolean)?,
	transparency: (() -> number)?,
	noneWord: string?
): Frame
	-- Only MOVEMENT (whose NONE is WALK) draws marks.
	local isMovement = noneWord == "WALK"
	local locked = isLocked or function()
		return false
	end
	local faded = transparency or function()
		return 0
	end
	local function alpha(): number
		local base = if locked() then Parts.LOCKED_TRANSPARENCY else 0
		return 1 - (1 - base) * (1 - faded())
	end
	local tint = function(): Color3
		return if locked() then Parts.LOCKED_TINT else Palette.White
	end
	local look = derive(function()
		return LOOKS[lookId()]
	end)
	local movement = derive(function(): string?
		local current = look()
		return if current and current.Cosmetic then current.Cosmetic.Movement else nil
	end)
	local modelId = function(): number
		local current = look()
		if not current then return 0 end
		local shown = shownLook(current)
		-- A movement with no prop or look to show (the glide) is its mark.
		if movement() and not shown.Icon then return 0 end
		return shown.Id
	end

	return create("Frame")({
		Name = "Picture",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(box, box),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Parts.Picture(modelId, {
			Paint = if paints
				then Parts.PaintOf(modelId, function(id: number)
					return paints(id)
				end)
				else nil,
			Tint = tint,
			Transparency = alpha,
		}, {
			Name = "Look",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			Visible = function()
				return modelId() ~= 0
			end,
		}),
		-- A movement's mark (MOVEMENT's cards and slot only), or NONE's ring.
		if isMovement
			then Components.Picture(function()
				local current = look()
				local cosmetic = if current then current.Cosmetic else nil
				return if cosmetic and cosmetic.Picture then cosmetic.Picture else EIcons.Player
			end, {
				Name = "Mark",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				-- A look's picture as big as every other card's; WALK's mark with air round it.
				Size = function()
					return if look() then UDim2.fromScale(1, 1) else UDim2.fromScale(0.8, 0.8)
				end,
				ImageColor3 = tint,
				ImageTransparency = alpha,
				Visible = function()
					local current = look()
					-- WALK, the movement with no look: the player's mark.
					if not current then return true end
					return movement() ~= nil and not shownLook(current).Icon
				end,
				ZIndex = 5,
			})
			else create("Frame")({
				Name = "NoneBox",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return look() == nil
				end,
				nonePicture(box, faded),
			}),
	})
end

-- A pressable piece in the gloss look: `face` builds its plate or slab around `children` (Components.DarkPlate,
-- Slab, FlatSlab), the hand's scale and wash on it, its brackets with it. `flash` (1 at a gesture, fading) whitens it,
-- `jolt` shakes it in px, `dealt` grows it in. `props` places and sizes it (its middle).
function Bits.Pressable(spec: {
	Name: string,
	Face: (spec: { [any]: any }, props: { [any]: any }) -> Instance,
	FaceSpec: { [any]: any },
	Hand: any,
	Dealt: () -> number,
	Flash: (() -> number)?,
	Jolt: (() -> number)?,
	Activated: () -> (),
	Children: { any },
	Position: any,
	Size: Vector2,
	Visible: any?,
}): TextButton
	local hand = spec.Hand
	local flash = spec.Flash
	local jolt = spec.Jolt
	local size = spec.Size
	local position = spec.Position

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local at = if type(position) == "function" then position() else position
			local shake = if jolt then jolt() else 0
			return at + UDim2.fromOffset(shake, 0)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = spec.Visible,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(spec.Dealt()) * hand.Scale()
			end,
		}),
		spec.Face(spec.FaceSpec, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			spec.Children,
			if flash
				then create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 7,
					Visible = function()
						return flash() > 0.01
					end,
					BackgroundTransparency = function()
						local lit = flash()
						return 1 - 0.75 * lit * lit
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				})
				else nil,
		}),
	}) :: TextButton
end

-- A value from 0 to 100 written exactly: its number on a small plate that is a text field. A press (a click, a tap: the
-- phone's keyboard comes up; the pad's A: a console's) types it, Enter or leaving it sets it (held to 0-100; anything
-- but digits is refused as it is typed, and an empty field keeps the value). On a pad the field is a stop: its left
-- and right step it by one (a beat, then steadily while held), sent once let go, and Y sends it to `reset`. `set` is
-- called with `isDone` false for a step that more will follow. `props` places and sizes it (its middle). Returns the
-- field and whether the pad's selection is on it (a reset wears Y then).
function Bits.NumberField(
	value: () -> number,
	set: (value: number, isDone: boolean) -> (),
	reset: (() -> ())?,
	textSize: number,
	props: { [any]: any }
): (Frame, () -> boolean)
	local isFocused = source(false)
	local isSelected = source(false)
	local isHovered = source(false)
	local box: TextBox? = nil
	local whole = function(): number
		return math.clamp(math.round(value()), 0, 100)
	end

	-- The pad's steps while the selection is on the field.
	local stepping: RBXScriptConnection? = nil
	local heldDirection = 0
	local nextAt = 0
	local hasStepped = false
	local function letGo()
		heldDirection = 0
		if not hasStepped then return end
		hasStepped = false
		set(whole(), true)
	end
	local function step()
		local direction = if GamepadController.IsGamepad() and not isFocused()
			then GamepadController.HeldDirection()
			else 0
		if direction == 0 then
			letGo()
			return
		end
		local now = os.clock()
		if direction == heldDirection and now < nextAt then return end

		nextAt = now + (if direction == heldDirection then Field.STEP_EVERY else Field.STEP_DELAY)
		heldDirection = direction
		local was = whole()
		local wanted = math.clamp(was + direction, 0, 100)
		if wanted == was then return end
		hasStepped = true
		set(wanted, false)
	end
	local function stopStepping()
		if stepping then stepping:Disconnect() end
		stepping = nil
		letGo()
	end
	vide.cleanup(stopStepping)

	-- What was typed set, when it is a number other than the value.
	local function commit()
		local current = box
		if not current then return end
		local typed = tonumber(current.Text)
		if not typed then return end
		local wanted = math.clamp(math.round(typed), 0, 100)
		if wanted ~= whole() then set(wanted, true) end
	end

	local field = create("Frame")({
		Name = "NumberField",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		ZIndex = 4,
		-- No brackets: in a row of its own height they stood over the row's edges. Its pink edge says it can be typed in.
		Components.DarkPlate({
			Brackets = false,
			Glow = Palette.Pink,
			GlowTransparency = function()
				return if isFocused() then Field.GLOW_TYPING else 1
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			create("UIStroke")({
				Name = "Edge",
				Color = Palette.Pink,
				Thickness = 2,
				Transparency = function()
					return if isFocused() or isSelected() or isHovered() then Field.EDGE_LIT else Field.EDGE_REST
				end,
			}),
		}),
		-- Over the face, the text itself: a TextBox is no GuiButton, so the pad's list never takes it out of reach.
		create("TextBox")({
			Name = "Box",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ClearTextOnFocus = false,
			MultiLine = false,
			FontFace = Font.Display,
			TextSize = textSize,
			TextColor3 = Palette.White,
			PlaceholderText = "",
			TextXAlignment = Enum.TextXAlignment.Center,
			ZIndex = 6,
			-- A number, typed or shown.
			AutoLocalize = false,
			-- Typing, it is the hand's; otherwise the value.
			Text = function()
				local current = box
				if isFocused() and current then return current.Text end
				return tostring(whole())
			end,
			MouseEnter = function()
				isHovered(true)
			end,
			MouseLeave = function()
				isHovered(false)
			end,
			-- Left and right are the field's steps, never a walk off it.
			SelectionGained = function()
				isSelected(true)
				if not stepping then
					stepping = RunService.Heartbeat:Connect(frameLabel("EquipmentController.Locker.Bits", step))
				end
			end,
			SelectionLost = function()
				isSelected(false)
				stopStepping()
			end,
			vide.action(function(instance: Instance)
				local current = instance :: TextBox
				box = current
				current.NextSelectionLeft = current
				current.NextSelectionRight = current
				if reset then fieldResets[current] = reset end
				current:GetPropertyChangedSignal("Text"):Connect(function()
					if not current:IsFocused() then return end
					local digits = string.sub(string.gsub(current.Text, "%D", ""), 1, Field.DIGITS)
					if digits ~= current.Text then current.Text = digits end
				end)
				current.Focused:Connect(function()
					isFocused(true)
					-- Typed over whole: the number is picked as the field opens.
					current.CursorPosition = #current.Text + 1
					current.SelectionStart = 1
				end)
				current.FocusLost:Connect(function()
					commit()
					isFocused(false)
				end)
			end),
		}),
		props,
	}) :: Frame

	return field, isSelected
end

-- The pad's Y on a number field: its value sent home. Whether there was a field under the selection to reset.
function Bits.ResetPicked(): boolean
	local selected = GuiService.SelectedObject
	local reset = if selected then fieldResets[selected] else nil
	if not reset then return false end
	reset()
	return true
end

-- The shake of a refusal on what `isAbout` says it was about, in whole px (written only while it shakes).
function Bits.Jolt(state: Types.TEquipmentState, isAbout: () -> boolean): () -> number
	return derive(function(): number
		if not isAbout() then return 0 end
		local at = state.RefusedAt()
		local shake = Motion.Shake(Progress(state.Now(), at, Bits.Timing.SHAKE_SECONDS), at)
		return math.round(Bits.Timing.SHAKE * shake)
	end)
end

-- A row of a glyph and a word, centred, for a plate's face, lettered in `props.Word.Color` (lavender unless given). Either
-- may be nil: a lone one is centred alone. `props.Glyph.IsLetter`: a white glyph, given the words' face. `props.Room`: the
-- width both have, drawn smaller for a long word.
function Bits.GlyphWord(glyph: any, word: any, textSize: number, glyphSize: number, props: { [any]: any }?): Frame
	local glyphProps = if props and props.Glyph then props.Glyph else {}
	local wordProps = if props and props.Word then props.Word else {}
	local color = wordProps.Color or Palette.Lavender
	local room = if props then props.Room else nil

	return create("Frame")({
		Name = "Words",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
		ZIndex = 5,
		if room
			then create("UIScale")({
				Scale = function(): number
					local text = if type(word) == "function" then word() else word
					return TextFit.Size(text, textSize, room - glyphSize - WORD_GAP) / textSize
				end,
			})
			else nil,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, WORD_GAP),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		if glyph
			then Lettered.Picture({
				Name = "Glyph",
				Picture = glyph,
				Longest = glyphSize,
				LetterSize = textSize,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = color,
				IsLetter = glyphProps.IsLetter,
				Rotation = glyphProps.Rotation,
				ImageTransparency = glyphProps.ImageTransparency,
				Visible = glyphProps.Visible,
				LayoutOrder = 1,
				ZIndex = 6,
			})
			else nil,
		if word ~= nil
			then Lettered.Words({
				Name = "Word",
				LayoutOrder = 2,
				Size = textSize,
				Text = word,
				Color = color,
				TextTransparency = wordProps.TextTransparency,
				ZIndex = 6,
			})
			else nil,
	})
end

-- The STYLE pass's gold slab across the foot (COLORS and ADJUST, while a look is tried on without it): opens the pass's
-- offer, and flashes as the pass comes in. Shown while `isShown`.
function Bits.UnlockPass(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	isShown: () -> boolean
): TextButton
	return Bits.Pressable({
		Name = "UnlockPass",
		Face = Components.Slab,
		FaceSpec = { Kind = UNLOCK_KIND, Marks = true, Brackets = true },
		Hand = Hand.React("Operate"),
		Dealt = Bits.Dealt(state, 0.1, state.TabAt),
		Flash = function()
			return Motion.Fade(state.Now(), state.UnlockedAt(), Bits.Timing.FLASH)
		end,
		Activated = actions.BuyPass,
		Visible = isShown,
		Position = UDim2.new(0.5, 0, 1, -Bits.Layout.FOOT_FROM_BOTTOM + Bits.Layout.FOOT.Y / 2),
		Size = Bits.Layout.FOOT,
		Children = {
			Bits.GlyphWord(EIcons.StyleHat, "UNLOCK STYLE", 30, 32, {
				Word = { Color = Components.SlabColor(UNLOCK_KIND) },
			}),
		},
	})
end

return Bits
