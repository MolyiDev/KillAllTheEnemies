--!nonstrict
-- The equipment page's info panel (his right panel, Item Info Container): the picked piece's slot, its own model on his
-- preview card with its rarity tag and a swatch for each of its looks, its name and ?, what it adds counting up on his
-- stat rows, what its set adds once a piece of it is in every slot, its words, SHOW ON CHARACTER (Settings' switch),
-- and his slab: EQUIP, EQUIPPED (UNEQUIP? under the hand), LOCKED for a look not owned or, for a piece not got yet,
-- who drops it. The ? opens where the piece comes from over the rows; pressing the slab of a piece not got opens it too.
-- A pick deals the details in again.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local DetailParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DetailParts)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Heading = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Heading)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local StatParts = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.StatParts)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Label = Parts.Label
local PIECES = DataCore.Equipment.ById
local ENEMIES = DataCore.Enemies.ById

-- His drawn rects in px at 1080, from the panel's top left (his panel is the classes info panel's; its right edge is
-- RIGHT from the screen's).
local Layout = table.freeze({
	RIGHT = 40,
	TOP = 190,
	SIZE = Vector2.new(440, 850),
	BRACKET_LENGTH = 24,
	-- The header (Heading's panel title): the title row's left and middle, the rule.
	HEADER = Vector2.new(24, 39),
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 392,
	-- His preview card, its picture's box and the rarity tag in its corner.
	PREVIEW = Vector2.new(24, 88),
	PREVIEW_SIZE = Vector2.new(392, 240),
	PREVIEW_PICTURE = 210,
	TAG = Vector2.new(12, 199),
	TAG_SIZE = Vector2.new(104, 28),
	TAG_TEXT = 20,
	-- The looks' swatches, down the preview card's right edge from its top, one a look: the first's corner, their
	-- size and the gap between two, the piece's picture in one, and the badge in its corner.
	SWATCH = Vector2.new(332, 12),
	SWATCH_SIZE = 48,
	SWATCH_GAP = 8,
	SWATCH_PICTURE = 40,
	SWATCH_BADGE = Vector2.new(29, 3),
	SWATCH_BADGE_SIZE = 16,
	-- The name (every details panel's: 56, shrinking to fit) and the ?.
	NAME = Vector2.new(24, 344),
	NAME_TEXT = 56,
	HELP = Vector2.new(376, 352),
	HELP_SIZE = DetailParts.Look.HELP_SIZE,
	-- The bonus rows (StatParts.Bonus): the first's top, the step to the next, the size.
	STAT_X = 24,
	STAT_TOP = 414,
	STAT_STEP = 54,
	STAT_SIZE = Vector2.new(392, StatParts.Look.BONUS_HEIGHT),
	STAT_LABEL_TEXT = 20,
	-- The set's row under the piece's own: the set's name and how many of it are worn on its first line (the count
	-- against its right end), what the whole set adds as a bonus row under it.
	SET_HEIGHT = 74,
	SET_NAME_HEIGHT = 24,
	SET_BONUS_Y = 30,
	-- The words under the rows: 20 below the last.
	DESCRIPTION_GAP = 20,
	DESCRIPTION_WIDTH = 392,
	DESCRIPTION_TEXT = 21,
	-- Where the piece comes from, opened by the ?, over the rows.
	WHERE = Vector2.new(24, 404),
	WHERE_TEXT = 26,
	WHERE_PAD = 22,
	-- SHOW / HIDE (every details panel's, DetailParts.Show) across the panel over the slab.
	TOGGLE = Vector2.new(24, 660),
	TOGGLE_SIZE = Vector2.new(392, DetailParts.Look.SMALL_HEIGHT),
	-- His slab.
	SLAB = Vector2.new(22, 749),
	SLAB_SIZE = Vector2.new(394, 78),
	SOURCE_GLYPH = 34,
	SOURCE_TEXT = 30,
	SOURCE_GAP = 12,
})

-- SHOW's dim while its piece is not got, and how far a set's bonus is faded while the set is not whole.
local Colors = table.freeze({
	OFF_TRANSPARENCY = 0.55,
	SET_OFF_TRANSPARENCY = 0.5,
})

-- The header's glyph for each slot.
local SLOT_GLYPHS = table.freeze({
	Head = EIcons.Helmet,
	Torso = EIcons.SurvivorVest,
	Legs = EIcons.UpgradeSpeed,
})

-- The most stats a piece has: the description stands under that many rows' moments, so the rows under it keep one
-- moment whichever piece is up.
local MOST_STATS = 0
for _, piece in EquipmentCore.All do
	MOST_STATS = math.max(MOST_STATS, #piece.Stats)
end

-- The panel is a details panel (ScreenMotion): its content comes in as one wave of rows down it as the page comes up,
-- and from a piece picked on the same wave. Its rows, top to bottom (the stats from STATS, one a row).
local Rows = table.freeze({
	HEADER = 1,
	PREVIEW = 2,
	NAME = 3,
	STATS = 4,
	DESCRIPTION = 4 + MOST_STATS,
	TOGGLE = 5 + MOST_STATS,
	SLAB = 6 + MOST_STATS,
})

-- Seconds a detail takes, and the pick's and the tag's own gestures.
local Timing = table.freeze({
	DEAL = ScreenMotion.Timing.DEAL,
	DROP = ScreenMotion.Timing.PIECE_DROP,
	-- The header's slot and the piece's name are titles: they slide in from the left and fade (ScreenMotion.Title).
	TITLE = ScreenMotion.Timing.TITLE,
	TITLE_SLIDE = ScreenMotion.Timing.TITLE_SLIDE,
	FADE = ScreenMotion.Timing.FADE,
	-- The rarity's tag is stamped down on the name's row.
	TAG_IN = 0.3,
	TAG_STAMP = 0.6,
	-- A pick swings the preview's model and pops it.
	PICK_SWING = 22,
	PICK_POP = 0.16,
	PICK = 0.55,
	-- The preview's model sways this far each way (deg) every SWAY seconds while the page is up.
	SWAY_DEG = 22,
	SWAY = 6,
	-- The ?'s word comes and goes this fast.
	HELP = 0.14,
	-- A piece put on: the slab flashes and its check is struck in from big; a refusal shakes the slab this far.
	FLASH = 0.35,
	CHECK_FROM = 1.8,
	CHECK = 0.32,
	JOLT = 8,
	JOLT_SECONDS = 0.3,
	-- The slab's words trade places under the hand (EQUIPPED for UNEQUIP?).
	SWAP = 0.12,
})

local Info = {}

-- Where row `row` starts after the page comes up (Parts.Dealt adds the tab's wait), or after a pick.
local function rowAt(row: number): number
	return ScreenMotion.Timing.DEAL_STAGGER * (row - 1)
end

-- A title on row `row` (ScreenMotion.Title): px to add to its X and its transparency, as the page comes up and on a
-- pick.
local function titleOf(state: Types.TEquipmentState, row: number): (() -> number, () -> number)
	local slid = Parts.Dealt(state, rowAt(row), Timing.TITLE, state.SelectedAt)
	local shown = Parts.Dealt(state, rowAt(row), Timing.FADE, state.SelectedAt)
	return function(): number
		return -math.round(Timing.TITLE_SLIDE * (1 - Motion.Decelerate(slid())))
	end, function(): number
		return 1 - Motion.Out(shown())
	end
end

-- The header: the picked piece's slot, a panel's title (Heading), with its slot's glyph.
local function header(state: Types.TEquipmentState, item: () -> any): { Instance }
	local slide, faded = titleOf(state, Rows.HEADER)
	-- The rule draws out behind the title as the page comes up, not again on each pick.
	local ruleDrawn = Parts.Dealt(state, rowAt(Rows.HEADER) + ScreenMotion.Timing.RULE_LAG, ScreenMotion.Timing.RULE)
	return {
		Heading.Title("Panel", {
			Text = function()
				local current = item()
				return if current then string.upper(current.Slot) else ""
			end,
			Glyph = function()
				local current = item()
				return SLOT_GLYPHS[if current then current.Slot else "Head"] or EIcons.Helmet
			end,
			Slide = slide,
			Shown = function()
				return 1 - faded()
			end,
		}, {
			Position = UDim2.fromOffset(Layout.HEADER.X, Layout.HEADER.Y),
		}),
		Heading.Rule({
			Width = Layout.RULE_WIDTH,
			Drawn = function()
				return Motion.Decelerate(ruleDrawn())
			end,
			Scale = panelTop.Scale,
		}, {
			Position = UDim2.fromOffset(Layout.RULE.X, Layout.RULE.Y),
			ZIndex = 4,
		}),
	}
end

-- The looks of the piece on show, a swatch each down the preview card's right edge: the piece in that look, ringed
-- while it is the one on show, ticked on the one the piece is worn in, locked on one not owned. A piece with only
-- its own look shows none.
local function swatches(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item: () -> any,
	rarity: () -> any,
	dealt: () -> number
): { Instance }
	local looks = derive(function(): number
		local current = item()
		return 1 + #(if current then current.Skins or {} else {})
	end)
	local size = Layout.SWATCH_SIZE
	local buttons = table.create(Parts.MAX_LOOKS)
	for index = 1, Parts.MAX_LOOKS do
		local shownLook = index - 1
		local hand = Hand.React("Take")
		local isShown = derive(function(): boolean
			return looks() > 1 and index <= looks()
		end)
		local isOwned = derive(function(): boolean
			local current = item()
			return current ~= nil and state.Owned()[current.Id] == true and Parts.OwnsLook(state, current.Id, shownLook)
		end)
		buttons[index] = Components.Button({
			Name = `Look{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(
				Layout.SWATCH.X + size / 2,
				Layout.SWATCH.Y + (index - 1) * (size + Layout.SWATCH_GAP) + size / 2
			),
			Size = UDim2.fromOffset(size, size),
			BackgroundTransparency = 1,
			ZIndex = 5,
			Visible = isShown,
			Activated = function()
				hand.Commit()
				actions.PickLook(shownLook)
			end,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(dealt()) * hand.Scale()
				end,
			}),
			Parts.Ring(4, {
				Size = UDim2.fromScale(1, 1),
				Visible = function()
					return state.Look() == shownLook
				end,
			}),
			Components.Card({
				Accent = function()
					return Parts.EdgeOf(rarity().Accent)
				end,
				Glow = function()
					return rarity().Accent
				end,
				Tint = 0.4,
				Edge = 3,
			}, {
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				Hand.WashLayer(hand, 3, 2),
				-- A swatch the piece on show has no look for draws no piece (0): hidden, it would still copy a model
				-- into its picture each time another piece is picked.
				Parts.Picture(function(): number
					local current = item()
					return if current and isShown() then current.Id else 0
				end, {
					Tint = function(): Color3
						return if isOwned() then Palette.White else Parts.LOCKED_TINT
					end,
					Transparency = function(): number
						return if isOwned() then 0 else Parts.LOCKED_TRANSPARENCY
					end,
				}, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.52),
					Size = UDim2.fromOffset(Layout.SWATCH_PICTURE, Layout.SWATCH_PICTURE),
					ZIndex = 4,
				}, function(): number
					return shownLook
				end),
				Parts.Badge("Check", Layout.SWATCH_BADGE_SIZE, {
					Name = "Worn",
					Position = UDim2.fromOffset(Layout.SWATCH_BADGE.X, Layout.SWATCH_BADGE.Y),
					ZIndex = 5,
					Visible = function()
						local current = item()
						return isOwned() and current ~= nil and Parts.HeldLook(state, current.Id) == shownLook
					end,
				}),
				Parts.Badge("Lock", Layout.SWATCH_BADGE_SIZE, {
					Name = "Locked",
					Position = UDim2.fromOffset(Layout.SWATCH_BADGE.X, Layout.SWATCH_BADGE.Y),
					ZIndex = 5,
					Visible = function()
						return not isOwned()
					end,
				}),
			}),
		})
	end

	return buttons
end

-- His preview card: the piece's model swaying on it in the look on show, swung in on each pick, its rarity's tag
-- stamped down and its looks' swatches down its right edge.
local function preview(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item: () -> any,
	sway: () -> number
): Frame
	local dealt = Parts.Dealt(state, rowAt(Rows.PREVIEW), Timing.DEAL)
	-- The model swings in on a pick of a piece, and of another look of it.
	local picked = Parts.Dealt(state, rowAt(Rows.PREVIEW), Timing.PICK, function(): number
		return math.max(state.SelectedAt(), state.LookAt())
	end)
	local tagged = Parts.Dealt(state, rowAt(Rows.NAME), Timing.TAG_IN, state.SelectedAt)
	local rarity = derive(function()
		local current = item()
		return Parts.RARITIES[if current then current.Rarity else "Common"]
	end)
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and state.Owned()[current.Id] == true
	end)

	return Components.Card({
		Accent = function()
			return Parts.EdgeOf(rarity().Accent)
		end,
		Glow = function()
			return rarity().Accent
		end,
		GlowTransparency = 0.75,
		Tint = 0.3,
		Marks = true,
		Brackets = true,
		BracketLength = 22,
	}, {
		Name = "Preview",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromOffset(
			Layout.PREVIEW.X + Layout.PREVIEW_SIZE.X / 2,
			Layout.PREVIEW.Y + Layout.PREVIEW_SIZE.Y / 2
		),
		Size = UDim2.fromOffset(Layout.PREVIEW_SIZE.X, Layout.PREVIEW_SIZE.Y),
		ZIndex = 3,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
			end,
		}),
		Parts.Picture(function()
			local current = item()
			return if current then current.Id else 0
		end, {
			-- A look not owned is shown in its own colours, so it can be judged: the slab says it is locked.
			Tint = function()
				return if isOwned() then Palette.White else Parts.LOCKED_TINT
			end,
			Yaw = function()
				return Timing.SWAY_DEG * math.sin(2 * math.pi * sway() / Timing.SWAY)
					+ Timing.PICK_SWING * Motion.Swing(picked())
			end,
		}, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.48),
			Size = UDim2.fromOffset(Layout.PREVIEW_PICTURE, Layout.PREVIEW_PICTURE),
			ZIndex = 4,
			create("UIScale")({
				Scale = function()
					return Motion.Decelerate(picked()) * (1 + Timing.PICK_POP * Motion.Bump(picked()))
				end,
			}),
		}, state.Look),
		swatches(state, actions, item, rarity, dealt),
		Components.Tag({
			Accent = function()
				return rarity().Accent
			end,
			Text = function()
				return rarity().Text
			end,
			IsInk = function()
				return rarity().IsInk
			end,
			Transparency = function()
				return 1 - Motion.Out(tagged())
			end,
			Height = Layout.TAG_SIZE.Y,
			Width = Layout.TAG_SIZE.X,
			TextSize = Layout.TAG_TEXT,
			-- The word centred in his fixed width, as before.
			Pad = 0,
		}, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Layout.TAG.X + Layout.TAG_SIZE.X / 2, Layout.TAG.Y + Layout.TAG_SIZE.Y / 2),
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return 1 + Timing.TAG_STAMP * (1 - Motion.Decelerate(tagged()))
				end,
			}),
		}),
	})
end

-- Each bonus's picture.
local STAT_ICONS = table.freeze({
	MaxHealth = EIcons.Revive,
	Armor = EIcons.UpgradeArmor,
	KillGold = EIcons.UpgradeGreed,
	Damage = EIcons.UpgradeDamage,
	Haste = EIcons.UpgradeHaste,
})

-- A bonus's amount counted `share` of the way up, and its words.
local function bonusWords(bonus: any, share: number): (string, string)
	return EquipmentCore.StatText({ Stat = bonus.Stat, Value = bonus.Value * share })
end

-- One of the piece's bonus rows (StatParts.Bonus): it drops in, its band drawing out from the left and its amount
-- counting up.
local function statRow(state: Types.TEquipmentState, item: () -> any, index: number): { Instance }
	local delay = rowAt(Rows.STATS + index - 1)
	local unrolled = Parts.Dealt(state, delay, Timing.DEAL, state.SelectedAt)
	local counted = Parts.Dealt(state, delay, ScreenMotion.Timing.COUNT, state.SelectedAt)
	local bonus = derive(function()
		local current = item()
		return if current then current.Stats[index] else nil
	end)
	-- Derived, so the count writes its text only when the number it shows moves on.
	local amount = derive(function(): string
		local current = bonus()
		return if current then (bonusWords(current, Motion.Out(counted()))) else ""
	end)
	local words = derive(function(): string
		local current = bonus()
		if not current then return "" end
		local _, text = EquipmentCore.StatText(current)
		return text
	end)

	return Components.FadeGroup(`Stat{index}`, function(): number
		return Motion.Out(unrolled())
	end, {
		Position = function()
			return UDim2.fromOffset(
				Layout.STAT_X,
				Layout.STAT_TOP
					+ Layout.STAT_STEP * (index - 1)
					- math.round(ScreenMotion.Timing.PIECE_DROP * (1 - Motion.Decelerate(unrolled())))
			)
		end,
		Size = UDim2.fromOffset(Layout.STAT_SIZE.X, Layout.STAT_SIZE.Y),
		ZIndex = 4,
	}, {
		StatParts.Bonus({
			Icon = function()
				local current = bonus()
				return if current then STAT_ICONS[current.Stat] or EIcons.Star else EIcons.Star
			end,
			Amount = amount,
			Words = words,
			Drawn = function()
				return Motion.Out(counted())
			end,
		}, {
			Visible = function()
				return bonus() ~= nil
			end,
		}),
	})
end

-- The set's row under the piece's own bonuses: the set's name and how many of it are worn, and what the whole set
-- adds as a bonus row, dimmed until a piece of it is in every slot and its name lit gold once it is. Only on a piece
-- that belongs to a set.
local function setRow(state: Types.TEquipmentState, item: () -> any): { Instance }
	local set = derive(function()
		local current = item()
		return if current and current.Set then EquipmentCore.SETS[current.Set] else nil
	end)
	-- The row the description would deal on: the set's row takes its place in the wave and the words follow.
	local delay = rowAt(Rows.DESCRIPTION)
	local unrolled = Parts.Dealt(state, delay, Timing.DEAL, state.SelectedAt)
	local counted = Parts.Dealt(state, delay, ScreenMotion.Timing.COUNT, state.SelectedAt)
	local worn = derive(function(): number
		local current = item()
		if not current or not current.Set then return 0 end
		local count = 0
		for _, itemId in state.Equipped() do
			local piece = PIECES[itemId]
			if piece and piece.Set == current.Set then
				count += 1
			end
		end
		return count
	end)
	local isWhole = derive(function(): boolean
		return worn() >= #EquipmentCore.SLOTS
	end)
	local bonus = derive(function()
		local current = set()
		return if current then current.Stats[1] else nil
	end)
	local amount = derive(function(): string
		local current = bonus()
		return if current then (bonusWords(current, Motion.Out(counted()))) else ""
	end)
	local words = derive(function(): string
		local current = bonus()
		if not current then return "" end
		local _, text = EquipmentCore.StatText(current)
		return text
	end)
	local nameColor = function(): Color3
		return if isWhole() then Palette.Gold else Palette.Lavender
	end

	return Components.FadeGroup("Set", function(): number
		return Motion.Out(unrolled())
	end, {
		Position = function()
			local current = item()
			local count = if current then #current.Stats else 0
			return UDim2.fromOffset(
				Layout.STAT_X,
				Layout.STAT_TOP
					+ Layout.STAT_STEP * count
					- math.round(ScreenMotion.Timing.PIECE_DROP * (1 - Motion.Decelerate(unrolled())))
			)
		end,
		Size = UDim2.fromOffset(Layout.STAT_SIZE.X, Layout.SET_HEIGHT),
		ZIndex = 4,
	}, {
		create("Frame")({
			Name = "Set",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return set() ~= nil
			end,
			ZIndex = 4,
			Label({
				Name = "Name",
				Size = UDim2.new(1, 0, 0, Layout.SET_NAME_HEIGHT),
				FontFace = Font.DisplayBold,
				TextSize = Layout.STAT_LABEL_TEXT,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextColor3 = nameColor,
				Text = function()
					local current = set()
					return if current then `{string.upper(current.Name)} SET` else ""
				end,
				ZIndex = 5,
			}),
			Label({
				Name = "Count",
				Size = UDim2.new(1, 0, 0, Layout.SET_NAME_HEIGHT),
				TextXAlignment = Enum.TextXAlignment.Right,
				TextYAlignment = Enum.TextYAlignment.Center,
				FontFace = Font.DisplayBold,
				TextSize = Layout.STAT_LABEL_TEXT,
				TextColor3 = nameColor,
				Text = function()
					return `{worn()} / {#EquipmentCore.SLOTS}`
				end,
				ZIndex = 5,
			}),
			StatParts.Bonus({
				Icon = function()
					local current = bonus()
					return if current then STAT_ICONS[current.Stat] or EIcons.Star else EIcons.Star
				end,
				Amount = amount,
				Words = words,
				Accent = function()
					return if isWhole() then Palette.Gold else Palette.Green
				end,
				Drawn = function()
					return Motion.Out(counted())
				end,
				Transparency = function()
					return if isWhole() then 0 else Colors.SET_OFF_TRANSPARENCY
				end,
			}, {
				Position = UDim2.fromOffset(0, Layout.SET_BONUS_Y),
			}),
		}),
	})
end

-- The ? and where the piece comes from, which it opens over the rows: grown down from the middle of its top edge.
local function help(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item: () -> any,
	opened: () -> number
): { Instance }
	local dealt = Parts.Dealt(state, rowAt(Rows.NAME), Timing.DEAL)
	local isOpenShown = derive(function(): boolean
		return opened() > 0.01
	end)
	local texts = {}
	for _, piece in EquipmentCore.All do
		texts[piece.Id] = EquipmentCore.WhereFrom(piece)
	end
	local textBounds =
		Parts.TextBounds(texts, Font.DisplayBold, Layout.WHERE_TEXT, Layout.DESCRIPTION_WIDTH - 2 * Layout.WHERE_PAD)

	return {
		DetailParts.Help(actions.ToggleHelp, function(): number
			return Motion.Decelerate(dealt())
		end, {
			Position = UDim2.fromOffset(Layout.HELP.X + Layout.HELP_SIZE / 2, Layout.HELP.Y + Layout.HELP_SIZE / 2),
		}),
		Components.Panel(
			{ Glow = Palette.Green, GlowTransparency = 0.6, Stroke = Palette.Green, HasInsetLine = false },
			{
				Name = "Where",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(Layout.WHERE.X + Layout.DESCRIPTION_WIDTH / 2, Layout.WHERE.Y),
				Size = function()
					local current = item()
					local bounds = if current then textBounds()[current.Id] else nil
					local textHeight = if bounds then bounds.Y else Layout.WHERE_TEXT
					return UDim2.fromOffset(Layout.DESCRIPTION_WIDTH, textHeight + 2 * Layout.WHERE_PAD)
				end,
				Visible = isOpenShown,
				ZIndex = 6,
				create("UIScale")({ Scale = opened }),
				Label({
					Position = UDim2.fromOffset(Layout.WHERE_PAD, Layout.WHERE_PAD),
					Size = UDim2.new(1, -2 * Layout.WHERE_PAD, 1, -2 * Layout.WHERE_PAD),
					TextXAlignment = Enum.TextXAlignment.Center,
					FontFace = Font.DisplayBold,
					TextSize = Layout.WHERE_TEXT,
					TextWrapped = true,
					TextTransparency = function()
						return 1 - opened()
					end,
					Text = function()
						local current = item()
						return if current then EquipmentCore.WhereFrom(current) else ""
					end,
					ZIndex = 2,
				}),
			}
		),
	}
end

-- SHOW, or HIDE on a piece shown on the avatar: every details panel's (DetailParts.Show), across the panel, dim for a
-- piece not got. It grows onto its place on its row.
local function toggle(state: Types.TEquipmentState, actions: Types.TEquipmentActions, item: () -> any): TextButton
	local dealt = Parts.Dealt(state, rowAt(Rows.TOGGLE), Timing.DEAL)
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and state.Owned()[current.Id] == true
	end)

	return DetailParts.Show({
		Size = Layout.TOGGLE_SIZE,
		IsWorn = function(): boolean
			local current = item()
			return current ~= nil and not state.Hidden()[current.Id]
		end,
		IsAnswered = function(): boolean
			local current = item()
			return state.Change() == "Show" and current ~= nil and state.ChangedItem() == current.Id
		end,
		AnsweredAt = state.ChangedAt,
		Now = state.Now,
		IsLive = isOwned,
		Dim = function(): number
			return if isOwned() then 0 else Colors.OFF_TRANSPARENCY
		end,
		OnPress = function()
			actions.ToggleShown()
		end,
	}, {
		Position = UDim2.fromOffset(
			Layout.TOGGLE.X + Layout.TOGGLE_SIZE.X / 2,
			Layout.TOGGLE.Y + Layout.TOGGLE_SIZE.Y / 2
		),
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
			end,
		}),
	})
end

-- His slab's words for each state: EQUIP, EQUIPPED (UNEQUIP? under the hand), LOCKED for a look not owned, or who
-- drops a piece not got. EQUIPPED is the piece worn in the look on show: worn in another, the slab says EQUIP.
local function slabWords(state: Types.TEquipmentState, item: () -> any, hand: Hand.TReaction): { Instance }
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and state.Owned()[current.Id] == true
	end)
	local isLookOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.OwnsLook(state, current.Id, state.Look())
	end)
	local isWorn = derive(function(): boolean
		local current = item()
		return current ~= nil
			and state.Equipped()[current.Slot] == current.Id
			and Parts.HeldLook(state, current.Id) == state.Look()
	end)
	-- 1 while the hand is on an EQUIPPED slab: its words become UNEQUIP?.
	local asking = Hand.Spring(function(): number
		return if isWorn() and hand.IsHovered() then 1 else 0
	end, Timing.SWAP)
	local checked = derive(function(): number
		local current = item()
		if not current or state.ChangedItem() ~= current.Id or state.Change() ~= "Equip" then return 1 end
		return Progress(state.Now(), state.ChangedAt(), Timing.CHECK)
	end)
	-- Every slab's words (DetailParts.SlabWords): EQUIPPED with its check, struck in from big as the piece goes on.
	return {
		DetailParts.SlabWords(EIcons.Check, "EQUIPPED", {
			Name = "Equipped",
			Visible = function()
				return isWorn() and asking() < 0.99
			end,
		}, function(): number
			return (Timing.CHECK_FROM - 1) * (1 - Motion.Decelerate(checked()))
		end, asking),
		DetailParts.SlabWords(
			nil,
			"UNEQUIP?",
			{
				Name = "Unequip",
				Visible = function()
					return isWorn() and asking() > 0.01
				end,
			},
			nil,
			function(): number
				return 1 - asking()
			end
		),
		DetailParts.SlabWords(nil, "EQUIP", {
			Name = "Equip",
			Visible = function()
				return isOwned() and isLookOwned() and not isWorn()
			end,
		}),
		DetailParts.SlabWords(EIcons.Lock, "LOCKED", {
			Name = "Locked",
			Visible = function()
				return isOwned() and not isLookOwned()
			end,
		}),
		-- Who drops a piece not got: the boss's face and name, or LOCKED for one nothing drops yet.
		create("Frame")({
			Name = "Source",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return item() ~= nil and not isOwned()
			end,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Layout.SOURCE_GAP),
			}),
			Components.Picture(function()
				local current = item()
				local drop = if current then current.Drop else nil
				local source = if drop then ENEMIES[drop.Enemy] else nil
				if not source then return EIcons.Lock end
				return if source.Boss then source.Boss.Icon else EIcons.MonsterHorde
			end, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Layout.SOURCE_GLYPH),
				ZIndex = 4,
			}),
			Label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Layout.SOURCE_TEXT),
				TextSize = Layout.SOURCE_TEXT,
				TextColor3 = Palette.Lavender,
				Text = function()
					local current = item()
					return if current then EquipmentCore.SourceOf(current) or "LOCKED" else ""
				end,
			}),
		}),
	}
end

-- His slab at the panel's foot: green for EQUIP and EQUIPPED, his dim slab for a piece not got. It flashes as a piece
-- goes on and shakes its head at a refusal.
local function slab(state: Types.TEquipmentState, actions: Types.TEquipmentActions, item: () -> any): TextButton
	local dealt = Parts.Dealt(state, rowAt(Rows.SLAB), Timing.DEAL)
	local landed = Parts.Landing(state, rowAt(Rows.SLAB))
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and state.Owned()[current.Id] == true
	end)
	-- A look not owned dims the slab as a piece not got does.
	local isLive = derive(function(): boolean
		local current = item()
		return isOwned() and current ~= nil and Parts.OwnsLook(state, current.Id, state.Look())
	end)
	local hand = Hand.React("Operate", isOwned)
	local flash = derive(function(): number
		local current = item()
		if not current or state.ChangedItem() ~= current.Id or state.Change() ~= "Equip" then return 0 end
		return Motion.Fade(state.Now(), state.ChangedAt(), Timing.FLASH)
	end)
	-- In whole px, so it is written only while it shakes.
	local jolt = derive(function(): number
		local at = state.RefusedAt()
		return math.round(Timing.JOLT * Motion.Shake(Progress(state.Now(), at, Timing.JOLT_SECONDS), at))
	end)
	local size = Layout.SLAB_SIZE

	return Components.Button({
		Name = "Slab",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.SLAB.X + size.X / 2 + jolt(), Layout.SLAB.Y + size.Y / 2)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			actions.Press()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt()) * hand.Scale()
			end,
		}),
		Components.Slab({
			Kind = function()
				return if isLive() then "Go" else "Off"
			end,
			Marks = true,
			Brackets = true,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			slabWords(state, item, hand),
			create("Frame")({
				Name = "Flash",
				Size = UDim2.fromScale(1, 1),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				ZIndex = 7,
				Visible = function()
					return flash() > 0.01
				end,
				BackgroundTransparency = function()
					return 1 - 0.8 * flash() * flash()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			}),
		}),
	}) :: TextButton
end

-- `sway` is seconds the page has been up, read by the preview's model only.
function Info.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, sway: () -> number): Frame
	local landed = Parts.Landing(state, rowAt(Rows.HEADER))
	local item = derive(function()
		return PIECES[state.Selected()]
	end)
	local maxStats = 0
	local descriptions = {}
	for _, piece in EquipmentCore.All do
		maxStats = math.max(maxStats, #piece.Stats)
		descriptions[piece.Id] = piece.Description
	end
	local nameSlide, nameFaded = titleOf(state, Rows.NAME)
	local described = Parts.Dealt(state, rowAt(Rows.DESCRIPTION), Timing.DEAL, state.SelectedAt)
	-- 0 to 1 as where the piece comes from opens over the rows.
	local helpOpened = Hand.Spring(function()
		return if state.IsHelpOpen() then 1 else 0
	end, Timing.HELP)
	local rows = table.create(maxStats)
	for index = 1, maxStats do
		rows[index] = statRow(state, item, index)
	end
	-- Raised to just under the top bar, its bottom staying put: what is written on it rides up with the top, and the
	-- show switch and the slab keep their place.
	local lift = panelTop.Lift(Layout.TOP)

	return create("Frame")({
		Name = "Info",
		BackgroundTransparency = 1,
		Visible = Parts.ArePanelsUp(state),
		AnchorPoint = Vector2.new(1, 0),
		Position = function()
			return UDim2.new(1, -Layout.RIGHT + pageSpread.Spread(), 0, Layout.TOP - lift())
		end,
		Size = function()
			return UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y + lift())
		end,
		ZIndex = 4,
		Components.Panel({
			Tall = true,
			Brackets = true,
			BracketLength = Layout.BRACKET_LENGTH,
		}, {
			Name = "Panel",
			Size = UDim2.fromScale(1, 1),
			create("ImageButton")({
				Name = "Sink",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ImageTransparency = 1,
				Selectable = false,
				ZIndex = 0,
			}),
			Components.Sheen(landed, 3),
			header(state, item),
			preview(state, actions, item, sway),
			Label({
				Name = "ItemName",
				Position = function()
					return UDim2.fromOffset(Layout.NAME.X + nameSlide(), Layout.NAME.Y)
				end,
				Size = UDim2.fromOffset(Layout.HELP.X - Layout.NAME.X - 16, Layout.NAME_TEXT),
				TextSize = Layout.NAME_TEXT,
				TextScaled = true,
				TextTransparency = nameFaded,
				Text = function()
					local current = item()
					return if current then string.upper(current.Name) else ""
				end,
				create("UITextSizeConstraint")({ MaxTextSize = Layout.NAME_TEXT }),
			}),
			rows,
			setRow(state, item),
			Label({
				Name = "Description",
				Position = function()
					local current = item()
					local count = if current then #current.Stats else 0
					-- A piece of a set has the set's row under its own.
					local setRise = if current and current.Set
						then Layout.SET_HEIGHT + Layout.STAT_STEP - Layout.STAT_SIZE.Y
						else 0
					return UDim2.fromOffset(
						Layout.STAT_X,
						Layout.STAT_TOP
							+ Layout.STAT_STEP * count
							+ setRise
							- (Layout.STAT_STEP - Layout.STAT_SIZE.Y)
							+ Layout.DESCRIPTION_GAP
							- math.round(Timing.DROP * (1 - Motion.Decelerate(described())))
					)
				end,
				Size = UDim2.fromOffset(Layout.DESCRIPTION_WIDTH, 120),
				FontFace = Font.DisplayBold,
				TextSize = Layout.DESCRIPTION_TEXT,
				TextColor3 = Palette.Lavender,
				TextWrapped = true,
				TextTransparency = function()
					return 1 - Motion.Out(described())
				end,
				Text = function()
					local current = item()
					return if current then descriptions[current.Id] else ""
				end,
			}),
			help(state, actions, item, helpOpened),
			-- His rect, so the switch and the slab keep their place as the panel grows over them.
			create("Frame")({
				Name = "Bottom",
				Position = function()
					return UDim2.fromOffset(0, lift())
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
				toggle(state, actions, item),
				slab(state, actions, item),
			}),
		}),
	})
end

return Info
