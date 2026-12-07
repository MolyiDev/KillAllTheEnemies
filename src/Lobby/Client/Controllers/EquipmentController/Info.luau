--!nonstrict
-- The equipment page's info panel (his right panel, Item Info Container): the picked thing's slot, its model on his
-- preview card with its rarity tag, its name and ?, and his slab. On EQUIPMENT, a piece: what it adds counting up on
-- his stat rows, what its set adds once a piece of it is in every slot, its words, and EQUIP, EQUIPPED (UNEQUIP? under
-- the hand) or, for a piece not got yet, who drops it. On COSMETICS, a look: its words, and WEAR, WORN (TAKE OFF? under
-- the hand) or the bundle that gives it, and OVERLAP (worn over what its slot holds, both drawn). The ? opens where it
-- comes from over the rows; pressing the slab of one not got opens it too. A pick deals the details in again. A look
-- with colour slots has COLORS beside OVERLAP (TRY | SHOW's halves), or across the row on an aura: painting, its words
-- give way to a row a colour slot (its name, a chip of its colour and the swatch's name), the picked one closed in its
-- brackets, COLORS reads DONE and, without the pass, the slab sells it (UNLOCK COLORS).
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
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local Parts = require(script.Parent.Parts)
local panelTop = require(script.Parent.Parent.Parent.Utils.panelTop)
local pageSpread = require(script.Parent.Parent.Parent.Utils.pageSpread)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local TData = require(ReplicatedStorage.Types.TData)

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
	SIZE = Vector2.new(520, 850),
	BRACKET_LENGTH = 24,
	-- The header (Heading's panel title): the title row's left and middle, the rule.
	HEADER = Vector2.new(24, 39),
	RULE = Vector2.new(24, 64),
	RULE_WIDTH = 472,
	-- His preview card, its picture's box and the rarity tag in its corner.
	PREVIEW = Vector2.new(24, 88),
	PREVIEW_SIZE = Vector2.new(472, 240),
	PREVIEW_PICTURE = 210,
	TAG = Vector2.new(12, 199),
	-- Wide enough for the longest rarity words at TAG_TEXT (UNCOMMON and LEGENDARY, ~117 px) with a margin each side.
	TAG_SIZE = Vector2.new(144, 28),
	TAG_TEXT = 20,
	-- The name (every details panel's: 56, shrinking to fit) and the ?.
	NAME = Vector2.new(24, 344),
	NAME_TEXT = 56,
	HELP = Vector2.new(456, 352),
	HELP_SIZE = DetailParts.Look.HELP_SIZE,
	-- The bonus rows (StatParts.Bonus): the first's top, the step to the next, the size.
	STAT_X = 24,
	STAT_TOP = 414,
	STAT_STEP = 54,
	STAT_SIZE = Vector2.new(472, StatParts.Look.BONUS_HEIGHT),
	STAT_LABEL_TEXT = 20,
	-- The set's row under the piece's own: the set's name and how many of it are worn on its first line (the count
	-- against its right end), what the whole set adds as a bonus row under it.
	SET_HEIGHT = 74,
	SET_NAME_HEIGHT = 24,
	SET_BONUS_Y = 30,
	-- The words under the rows: 20 below the last.
	DESCRIPTION_GAP = 20,
	DESCRIPTION_WIDTH = 472,
	DESCRIPTION_TEXT = 21,
	-- Five lines of it: a trick's sentence (TricksCore.Text) is the longest.
	DESCRIPTION_HEIGHT = 130,
	-- Where the piece comes from, opened by the ?, over the rows.
	WHERE = Vector2.new(24, 404),
	-- A look's OVERLAP and COLORS, on the weapons panel's TRY / SHOW row (their height): one alone there is the slab's
	-- width.
	SWITCH_ROW = Vector2.new(22, 666),
	SWITCH_ROW_SIZE = Vector2.new(474, 64),
	-- Both, as TRY | SHOW (22 apart: an Operate button 225 wide reaches 14 px out at a press): OVERLAP on the left.
	SWITCH_HALF_SIZE = Vector2.new(226, 64),
	SWITCH_RIGHT_HALF = Vector2.new(270, 666),
	-- Painting, a row a colour slot in the words' place: an Operate row 472 wide reaches 10 px up and down at a press,
	-- so 18 apart; its chip, slot word and swatch name.
	PAINT_ROW = Vector2.new(24, 418),
	PAINT_ROW_SIZE = Vector2.new(472, 58),
	PAINT_ROW_STEP = 76,
	PAINT_CHIP = 34,
	PAINT_CHIP_X = 16,
	PAINT_SLOT_X = 66,
	PAINT_SLOT_TEXT = 24,
	PAINT_SWATCH_TEXT = 21,
	PAINT_SWATCH_RIGHT = 18,
	-- UNLOCK COLORS on the slab: Roblox's glyph and the pass's price after the words.
	ROBUX_GLYPH = 28,
	ROBUX_GAP = 10,
	-- His slab.
	SLAB = Vector2.new(22, 749),
	SLAB_SIZE = Vector2.new(474, 78),
	SOURCE_GLYPH = 34,
	SOURCE_TEXT = 30,
	SOURCE_GAP = 12,
})

-- How far a set's bonus is faded while the set is not whole.
local Colors = table.freeze({
	SET_OFF_TRANSPARENCY = 0.5,
	-- OVERLAP's words on a look not got.
	LOCKED_TRANSPARENCY = 0.5,
})
-- A look's stats: none (only a piece has them).
local NO_STATS: { TData.TEquipmentBonus } = table.freeze({})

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
	OVERLAP = 5 + MOST_STATS,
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
	-- The slab's words trade places under the hand (EQUIPPED for UNEQUIP?, WORN for TAKE OFF?).
	SWAP = 0.12,
	-- A colour slot's chip swells this much as its swatch changes (a pick, each step of a roll).
	CHIP_BUMP = 0.22,
	CHIP_BUMP_SECONDS = 0.16,
	-- The slab flashes this much as the pass arrives.
	UNLOCK_FLASH = 0.8,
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
				return Parts.SLOT_GLYPHS[if current then current.Slot else "Head"]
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

-- His preview card: the piece's or look's model swaying on it, swung in on each pick, and its rarity's tag stamped
-- down.
local function preview(state: Types.TEquipmentState, item: () -> any, sway: () -> number): Frame
	local dealt = Parts.Dealt(state, rowAt(Rows.PREVIEW), Timing.DEAL)
	-- The model swings in on each pick.
	local picked = Parts.Dealt(state, rowAt(Rows.PREVIEW), Timing.PICK, state.SelectedAt)
	local tagged = Parts.Dealt(state, rowAt(Rows.NAME), Timing.TAG_IN, state.SelectedAt)
	local rarity = derive(function()
		local current = item()
		return Parts.RARITIES[if current then current.Rarity else "Common"]
	end)
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.IsOwned(state, current.Id, Parts.IsLooks(state))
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
			-- One not owned is shown in its own colours, so it can be judged: the slab says it is locked.
			Tint = function()
				return if isOwned() then Palette.White else Parts.LOCKED_TINT
			end,
			Paint = Parts.PaintOf(function()
				local current = item()
				return if current then current.Id else 0
			end, function(lookId: number): { number }
				return Parts.DrawnPaint(state, lookId)
			end),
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
		}),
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
		return if current then (current.Stats or NO_STATS)[index] else nil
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
		return worn() >= #EquipmentCore.SET_SLOTS
	end)
	local bonus = derive(function()
		local current = set()
		return if current then current.Stats[1] else nil
	end)
	local amount = derive(function(): string
		local current = bonus()
		return if current then (bonusWords(current, Motion.Out(counted()))) else ""
	end)
	-- A set that adds no stat says how it ties its pieces' tricks together instead.
	local words = derive(function(): string
		local current = bonus()
		if not current then
			local whole = set()
			return if whole then whole.Text or "" else ""
		end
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
			local count = if current then #(current.Stats or NO_STATS) else 0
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
					return `{worn()} / {#EquipmentCore.SET_SLOTS}`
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
	-- By piece or look Id: a piece's look comes from where the piece does.
	local texts = {}
	for _, piece in EquipmentCore.All do
		texts[piece.Id] = EquipmentCore.WhereFrom(piece)
	end
	for _, look in EquipmentCore.Looks do
		local cosmetic = look.Cosmetic
		if not cosmetic then continue end
		local offer = ShopCore.CosmeticBundleOf(cosmetic.Name)
		texts[look.Id] = EquipmentCore.CosmeticFrom(cosmetic, if offer then ShopCore.FullTitle(offer) else nil)
	end

	return {
		DetailParts.Help(actions.ToggleHelp, function(): number
			return Motion.Decelerate(dealt())
		end, {
			Position = UDim2.fromOffset(Layout.HELP.X + Layout.HELP_SIZE / 2, Layout.HELP.Y + Layout.HELP_SIZE / 2),
		}),
		DetailParts.Explain({
			Width = Layout.DESCRIPTION_WIDTH,
			Texts = texts,
			Key = function()
				local current = item()
				return if current then current.Id else nil
			end,
			Opened = opened,
		}, {
			Position = UDim2.fromOffset(Layout.WHERE.X + Layout.DESCRIPTION_WIDTH / 2, Layout.WHERE.Y),
		}),
	}
end

-- The piece `subject` (Parts.Subject) is or is the look of; nil for a cosmetic.
local function pieceOf(subject: any): TData.TEquipment?
	if subject.Cosmetic then return nil end
	return subject.Piece or subject
end

-- Whether `subject` is sold: no boss drops it and a bundle gives it.
local function isSold(subject: any): boolean
	local piece = pieceOf(subject)
	return (not piece or not piece.Drop) and Parts.BundleOf(subject) ~= nil
end

-- His slab's words for each state: EQUIP, EQUIPPED (UNEQUIP? under the hand) for a piece, WEAR, WORN (TAKE OFF?) for a
-- look, or for one not got who drops it or the bundle that gives it.
local function slabWords(state: Types.TEquipmentState, item: () -> any, hand: Hand.TReaction): { Instance }
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.IsOwned(state, current.Id, Parts.IsLooks(state))
	end)
	local isWorn = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.IsWorn(state, current.Id, current.Slot, Parts.IsLooks(state))
	end)
	-- 1 while the hand is on an EQUIPPED or WORN slab: its words become what a press does.
	local asking = Hand.Spring(function(): number
		return if isWorn() and hand.IsHovered() then 1 else 0
	end, Timing.SWAP)
	local checked = derive(function(): number
		local current = item()
		local change = state.Change()
		if not current or state.ChangedItem() ~= current.Id or (change ~= "Equip" and change ~= "Cosmetic") then
			return 1
		end
		return Progress(state.Now(), state.ChangedAt(), Timing.CHECK)
	end)
	local function word(piece: string, look: string): () -> string
		return function(): string
			return if Parts.IsLooks(state) then look else piece
		end
	end
	-- Painting without the pass, the slab sells it and says nothing else.
	local isSelling = function(): boolean
		return state.IsPainting() and not state.HasPass()
	end
	local pass = ShopCore.ByName[ColorsCore.PASS]
	-- Every slab's words (DetailParts.SlabWords): EQUIPPED or WORN with its check, struck in from big as it goes on.
	return {
		DetailParts.SlabWords(EIcons.Check, word("EQUIPPED", "WORN"), {
			Name = "Equipped",
			Visible = function()
				return isWorn() and asking() < 0.99 and not isSelling()
			end,
		}, function(): number
			return (Timing.CHECK_FROM - 1) * (1 - Motion.Decelerate(checked()))
		end, asking),
		DetailParts.SlabWords(
			nil,
			word("UNEQUIP?", "TAKE OFF?"),
			{
				Name = "Unequip",
				Visible = function()
					return isWorn() and asking() > 0.01 and not isSelling()
				end,
			},
			nil,
			function(): number
				return 1 - asking()
			end
		),
		DetailParts.SlabWords(nil, word("EQUIP", "WEAR"), {
			Name = "Equip",
			Visible = function()
				return isOwned() and not isWorn() and not isSelling()
			end,
		}),
		-- UNLOCK COLORS and the pass's price in Robux (Roblox's own glyph, the one flat mark left).
		create("Frame")({
			Name = "Unlock",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = isSelling,
			ZIndex = 4,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Layout.ROBUX_GAP),
			}),
			Components.Tracked(
				"UNLOCK COLORS",
				DetailParts.Look.SLAB_TEXT,
				DetailParts.Look.SLAB_TRACKING,
				Font.Display,
				{ LayoutOrder = 1, ZIndex = 4 }
			),
			if pass
				then create("Frame")({
					LayoutOrder = 2,
					Size = Components.GlyphBox(Layout.ROBUX_GLYPH),
					BackgroundTransparency = 1,
					ZIndex = 4,
					Components.Icon("Robux", { Size = UDim2.fromScale(1, 1), ZIndex = 4 }),
				})
				else nil,
			if pass
				then Label({
					LayoutOrder = 3,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, DetailParts.Look.SLAB_TEXT),
					TextSize = DetailParts.Look.SLAB_TEXT,
					TextYAlignment = Enum.TextYAlignment.Center,
					Text = Components.Commas(pass.Robux),
				})
				else nil,
		}),
		-- Who drops one not got: the boss's face and name, the bundle that gives one no boss drops (the shop's bag,
		-- never the gift box: a bundle is bought), or LOCKED for one nothing gives yet.
		create("Frame")({
			Name = "Source",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = function()
				return item() ~= nil and not isOwned() and not isSelling()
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
				if not current then return EIcons.Lock end
				local piece = pieceOf(current)
				local drop = if piece then piece.Drop else nil
				local source = if drop then ENEMIES[drop.Enemy] else nil
				if not source and Parts.BundleOf(current) then return EIcons.ShoppingBag end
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
				-- White on a bundle's green slab, as every slab's words are; a boss's name on the dim one stays quiet.
				TextColor3 = function(): Color3
					local current = item()
					return if current and isSold(current) then Palette.White else Palette.Lavender
				end,
				Text = function()
					local current = item()
					if not current then return "" end
					local piece = pieceOf(current)
					local offer = Parts.BundleOf(current)
					local source = if piece then EquipmentCore.SourceOf(piece) else nil
					return source or (if offer then ShopCore.FullTitle(offer) else "LOCKED")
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
		return current ~= nil and Parts.IsOwned(state, current.Id, Parts.IsLooks(state))
	end)
	-- One only a bundle gives is sold on its slab: green, and a press shows the bundle's card.
	local isOnSale = derive(function(): boolean
		local current = item()
		return current ~= nil and not isOwned() and isSold(current)
	end)
	local isSelling = derive(function(): boolean
		return state.IsPainting() and not state.HasPass()
	end)
	local hand = Hand.React("Operate", function(): boolean
		return isOwned() or isOnSale() or isSelling()
	end)
	local flash = derive(function(): number
		local now = state.Now()
		if now >= state.UnlockedAt() and now - state.UnlockedAt() < Timing.FLASH then
			return Timing.UNLOCK_FLASH * Motion.Fade(now, state.UnlockedAt(), Timing.FLASH)
		end
		local current = item()
		local change = state.Change()
		if not current or state.ChangedItem() ~= current.Id or (change ~= "Equip" and change ~= "Cosmetic") then
			return 0
		end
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
				return if isOwned() or isOnSale() or isSelling() then "Go" else "Off"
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

-- OVERLAP on a look (DetailParts.Show, the weapons panel's SHOW): wears it over what its slot holds, both drawn,
-- and reads REPLACE while it is, which draws the cosmetic alone again. Only the look the answer was for rolls: picking
-- another just reads its word.
-- `isHalf`: the one beside COLORS, on a look that can be repainted; else the whole row's, on one that cannot.
local function overlap(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item: () -> any,
	isHalf: boolean
): TextButton
	local dealt = Parts.Dealt(state, rowAt(Rows.OVERLAP), Timing.DEAL)
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.IsOwned(state, current.Id, true)
	end)
	local size = if isHalf then Layout.SWITCH_HALF_SIZE else Layout.SWITCH_ROW_SIZE
	local at = Layout.SWITCH_ROW

	return DetailParts.Show({
		Name = "Overlap",
		Size = size,
		Words = { Off = "OVERLAP", On = "REPLACE" },
		IsWorn = function(): boolean
			local current = item()
			return current ~= nil and Parts.IsOverlaid(state, current.Id, current.Slot)
		end,
		IsAnswered = function(): boolean
			local change = state.Change()
			return state.ChangedItem() == state.SelectedLook() and (change == "Overlap" or change == "Replace")
		end,
		AnsweredAt = state.ChangedAt,
		Now = state.Now,
		IsLive = function(): boolean
			return isOwned() and state.Pending() == nil
		end,
		Dim = function(): number
			return if isOwned() then 0 else Colors.LOCKED_TRANSPARENCY
		end,
		OnPress = actions.Overlap,
	}, {
		Position = UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y / 2),
		Visible = function(): boolean
			local current = item()
			if not Parts.IsLooks(state) or not current or not EquipmentCore.CanOverlap(current.Slot) then
				return false
			end
			return Parts.CanPaint(current) == isHalf
		end,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
			end,
		}),
	})
end

-- COLORS on a look that can be repainted (DetailParts.Show), DONE while it is being painted. On one not got it shows
-- the bundle that gives it, as the slab does.
-- `isHalf`: the one beside OVERLAP, on a look that can overlap; else the whole row's (an aura: nothing overlaps it).
local function colors(
	state: Types.TEquipmentState,
	actions: Types.TEquipmentActions,
	item: () -> any,
	isHalf: boolean
): TextButton
	local stagger = if isHalf then ScreenMotion.Timing.DEAL_STAGGER else 0
	local dealt = Parts.Dealt(state, rowAt(Rows.OVERLAP) + stagger, Timing.DEAL)
	local isOwned = derive(function(): boolean
		local current = item()
		return current ~= nil and Parts.IsOwned(state, current.Id, true)
	end)
	local size = if isHalf then Layout.SWITCH_HALF_SIZE else Layout.SWITCH_ROW_SIZE
	local at = if isHalf then Layout.SWITCH_RIGHT_HALF else Layout.SWITCH_ROW

	return DetailParts.Show({
		Name = "Colors",
		Size = size,
		Words = { Off = "COLORS", On = "DONE" },
		OnColor = Palette.Violet,
		IsWorn = state.IsPainting,
		IsAnswered = function(): boolean
			return true
		end,
		AnsweredAt = state.PaintingAt,
		Now = state.Now,
		Dim = function(): number
			return if isOwned() then 0 else Colors.LOCKED_TRANSPARENCY
		end,
		OnPress = actions.TogglePaint,
	}, {
		Position = UDim2.fromOffset(at.X + size.X / 2, at.Y + size.Y / 2),
		Visible = function(): boolean
			local current = item()
			if not Parts.IsLooks(state) or not current or not Parts.CanPaint(current) then return false end
			return EquipmentCore.CanOverlap(current.Slot) == isHalf
		end,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt())
			end,
		}),
	})
end

-- A chip of `color` (a source): a gloss sample, made again only when the colour changes.
local function chip(color: () -> Color3, props: { [any]: any }): () -> Instance
	return derive(function()
		local face = color()
		return vide.untrack(function()
			return Components.FlatSlab({ Face = face, Marks = false }, props)
		end)
	end)
end

-- Painting, the colour slot `index`'s row in the words' place: its chip, its name and the swatch's, the slot the
-- swatches paint closed in its brackets. It deals in on the wave as painting starts; its chip swells as its swatch
-- changes (a pick, each step of RANDOM's roll).
local function paintRow(state: Types.TEquipmentState, actions: Types.TEquipmentActions, index: number): TextButton
	local hand = Hand.React("Operate")
	local delay = rowAt(Rows.DESCRIPTION + index - 1)
	local dealt = Parts.Dealt(state, delay, Timing.DEAL, state.PaintingAt)
	local landed = Parts.Landing(state, delay)
	local look = derive(function(): EquipmentCore.TLook?
		local current = Parts.PaintedLook(state)
		return if Parts.CanPaint(current) then current else nil
	end)
	local slotName = derive(function(): string?
		local current = look()
		return if current then EquipmentCore.ColorSlotsOf(current)[index] else nil
	end)
	local swatch = derive(function(): number
		return Parts.ShownPicks(state)[index] or ColorsCore.ORIGINAL
	end)
	-- A row past the look's slots (a look with fewer than the most) is hidden: grey, never asked for a colour.
	local color = derive(function(): Color3
		local current = look()
		return if current and slotName() then Parts.SwatchColor(current, index, swatch()) else Palette.Grey
	end)
	local isPicked = derive(function(): boolean
		return state.PaintSlot() == index
	end)
	-- The swatch's last change, never as the page is built.
	local bumpAt = vide.source(-math.huge)
	local isFirst = true
	vide.effect(function()
		swatch()
		vide.untrack(function()
			if isFirst then
				isFirst = false
				return
			end
			if state.IsPainting() then bumpAt(UiClock.Now()) end
		end)
	end)
	local bump = derive(function(): number
		return Motion.Bump(Progress(state.Now(), bumpAt(), Timing.CHIP_BUMP_SECONDS))
	end)
	local size = Layout.PAINT_ROW_SIZE

	return Components.Button({
		Name = `PaintSlot{index}`,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local drop = math.round(ScreenMotion.Timing.PIECE_DROP * (1 - Motion.Decelerate(dealt())))
			return UDim2.fromOffset(
				Layout.PAINT_ROW.X + size.X / 2,
				Layout.PAINT_ROW.Y + Layout.PAINT_ROW_STEP * (index - 1) + size.Y / 2 - drop
			)
		end,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		Visible = function()
			return state.IsPainting() and slotName() ~= nil
		end,
		ZIndex = 4,
		Activated = function()
			hand.Commit()
			actions.PickPaintSlot(index)
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return Motion.Decelerate(dealt()) * hand.Scale()
			end,
		}),
		Components.DarkPlate({
			Glow = function()
				return color()
			end,
			GlowTransparency = function()
				return (if isPicked() then 0.55 else 0.85) - 0.25 * hand.Light()
			end,
			Brackets = hand.Rise,
			BracketsClosed = isPicked,
		}, {
			Name = "Plate",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, landed), 3),
			create("Frame")({
				Name = "ChipHolder",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Layout.PAINT_CHIP_X + Layout.PAINT_CHIP / 2, size.Y / 2),
				Size = UDim2.fromOffset(Layout.PAINT_CHIP, Layout.PAINT_CHIP),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + Timing.CHIP_BUMP * bump()
					end,
				}),
				chip(color, {
					Name = "Chip",
					Size = UDim2.fromScale(1, 1),
				}),
			}),
			Label({
				Name = "Slot",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Layout.PAINT_SLOT_X, size.Y / 2),
				Size = UDim2.fromOffset(size.X / 2, Layout.PAINT_SLOT_TEXT),
				FontFace = Font.DisplayBold,
				TextSize = Layout.PAINT_SLOT_TEXT,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextColor3 = function()
					return if isPicked() then Palette.White else Palette.Lavender
				end,
				Text = function()
					local name = slotName()
					return if name then string.upper(name) else ""
				end,
			}),
			Label({
				Name = "Swatch",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromOffset(size.X - Layout.PAINT_SWATCH_RIGHT, size.Y / 2),
				Size = UDim2.fromOffset(size.X / 2, Layout.PAINT_SWATCH_TEXT),
				TextSize = Layout.PAINT_SWATCH_TEXT,
				TextXAlignment = Enum.TextXAlignment.Right,
				TextYAlignment = Enum.TextYAlignment.Center,
				TextColor3 = Palette.Gold,
				AutoLocalize = false,
				Text = function()
					return Parts.SwatchName(swatch())
				end,
			}),
		}),
	}) :: TextButton
end

-- What the description says of `piece` on EQUIPMENT: what its trick does, its name and numbers lit gold (rich text), or
-- its own words for a piece with none.
local function describe(piece: any): string
	local trick = piece.Trick
	if not trick then return piece.Description end
	local gold = Palette.Gold:ToHex()
	local name, sentence = TricksCore.Text(trick, function(words: string): string
		return `<font color="#{gold}">{words}</font>`
	end)
	return `<font color="#{gold}">{string.upper(name)}.</font> {sentence}`
end

-- `sway` is seconds the page has been up, read by the preview's model only.
function Info.Build(state: Types.TEquipmentState, actions: Types.TEquipmentActions, sway: () -> number): Frame
	local landed = Parts.Landing(state, rowAt(Rows.HEADER))
	local item = derive(function()
		return Parts.Subject(state)
	end)
	-- A piece's on EQUIPMENT; a look's words on COSMETICS, a piece's own look's its piece's words (a look does no
	-- trick).
	local maxStats = 0
	local descriptions, lookWords = {}, {}
	for _, piece in EquipmentCore.All do
		maxStats = math.max(maxStats, #piece.Stats)
		descriptions[piece.Id] = describe(piece)
	end
	for _, look in EquipmentCore.Looks do
		lookWords[look.Id] = ((look.Cosmetic or look.Piece) :: any).Description
	end
	local nameSlide, nameFaded = titleOf(state, Rows.NAME)
	-- Again as a look is picked or painting is left.
	local described = Parts.Dealt(state, rowAt(Rows.DESCRIPTION), Timing.DEAL, function(): number
		return math.max(state.SelectedAt(), state.PaintingAt())
	end)
	-- 0 to 1 as where the piece comes from opens over the rows.
	local helpOpened = Hand.Spring(function()
		return if state.IsHelpOpen() then 1 else 0
	end, Timing.HELP)
	local rows = table.create(maxStats)
	for index = 1, maxStats do
		rows[index] = statRow(state, item, index)
	end
	-- A row a colour slot, as many as the look with the most has.
	local mostColors = 0
	for _, look in EquipmentCore.Looks do
		mostColors = math.max(mostColors, #EquipmentCore.ColorSlotsOf(look))
	end
	local paintRows = table.create(mostColors)
	for index = 1, mostColors do
		paintRows[index] = paintRow(state, actions, index)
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
			preview(state, item, sway),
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
					local count = if current then #(current.Stats or NO_STATS) else 0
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
				Size = UDim2.fromOffset(Layout.DESCRIPTION_WIDTH, Layout.DESCRIPTION_HEIGHT),
				FontFace = Font.DisplayBold,
				TextSize = Layout.DESCRIPTION_TEXT,
				TextColor3 = Palette.Lavender,
				TextWrapped = true,
				RichText = true,
				TextTransparency = function()
					return 1 - Motion.Out(described())
				end,
				Visible = function()
					return not state.IsPainting()
				end,
				Text = function()
					local current = item()
					if not current then return "" end
					-- On a tab switch `item` lags the mode by one pass, still the other tab's subject (a cosmetic's
					-- look id is no piece's).
					local words = if Parts.IsLooks(state) then lookWords[current.Id] else descriptions[current.Id]
					return words or ""
				end,
			}),
			help(state, actions, item, helpOpened),
			-- The pad walks them while painting (LobbyController's List).
			create("Frame")({
				Name = "PaintSlots",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = state.IsPainting,
				ZIndex = 4,
				paintRows,
			}),
			-- His rect, so the switch and the slab keep their place as the panel grows over them.
			create("Frame")({
				Name = "Bottom",
				Position = function()
					return UDim2.fromOffset(0, lift())
				end,
				Size = UDim2.fromOffset(Layout.SIZE.X, Layout.SIZE.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
				overlap(state, actions, item, false),
				overlap(state, actions, item, true),
				colors(state, actions, item, false),
				colors(state, actions, item, true),
				slab(state, actions, item),
			}),
		}),
	})
end

return Info
