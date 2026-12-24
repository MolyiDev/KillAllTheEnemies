--!nonstrict
-- One upgrade card as the designer drew it (UIMatt.md, Upgrade Selection), built into the SurfaceGui of the part that
-- carries it (a face of the upgrade pod, upgradePodShow): his rects in px at 1080 from the card's corner, on a canvas
-- MARGIN bigger on every side for the glow and the brackets. The canvas never moves or scales: every bit of the card's
-- motion is the part's. Front and back are two SurfaceGuis, one on each side of the part, so the card really turns
-- over. The back is ours (he drew no face-down card): his frame with nothing told, so the rarity is news as it turns
-- over. While its pod is hot (its rarity one higher) it says so: a HOT +1 tag, a fuse burning down along its foot and
-- its glow in the heat's orange, flickering, all punched on each of the heat's last seconds.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Ribbon = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Ribbon)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local upgradePodPieces = require(script.Parent.upgradePodPieces)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font
local UPGRADES = DataCore.Upgrades.ById
local RARITIES = Theme.RaritiesByNumber
-- The pad's brackets on a card, px on its canvas: the hand's own made thick.
local PAD_BRACKET_STROKE = 3.5

local Card = {}

-- His card's drawn rect, and the room round it on the canvas.
Card.SIZE = Vector2.new(373, 452)
Card.MARGIN = 60
Card.CANVAS = Card.SIZE + Vector2.new(2 * Card.MARGIN, 2 * Card.MARGIN)

local Layout = table.freeze({
	-- NEW or the level, on a ribbon across the top right corner where he drew its tag.
	RIBBON_ALONG = 100,
	RIBBON_THICKNESS = 28,
	TAG_TEXT = 20,
	-- The picture's frame and the picture's longer side.
	ICON = Vector2.new(113, 92),
	ICON_SIZE = 148,
	PICTURE = 108,
	NAME_Y = 271,
	NAME_TEXT = 29,
	DESCRIPTION = Vector2.new(30, 312),
	DESCRIPTION_SIZE = Vector2.new(313, 46),
	DESCRIPTION_TEXT = 21,
	RARITY_Y = 390,
	RARITY_HEIGHT = 30,
	RARITY_PAD = 15,
	-- How far the bottom of the face warms toward the rarity, measured off his three.
	TINT = 0.45,
	-- The light that follows the hand across the face: how wide a share of the card its band is, and its strength.
	GLARE_BAND = 0.22,
	GLARE_PEAK = 0.16,
})

local BACK_ACCENT = Color3.fromRGB(120, 108, 150)
-- The heat's look on a card: the pod's own hot orange, its fuse ramped from deep to pale at its burning end.
local HOT = upgradePodPieces.Palette.Hot
local HOT_PALE = upgradePodPieces.Palette.HotPale
local HOT_DEEP = Color3.fromRGB(196, 58, 16)
local HotLook = table.freeze({
	TAG = Vector2.new(18, 18),
	TAG_HEIGHT = 30,
	TAG_TEXT = 24,
	TAG_GAP = 3,
	-- The fuse: its track's rect on the card, px.
	FUSE = Vector2.new(40, 430),
	FUSE_SIZE = Vector2.new(293, 10),
	-- The last seconds it punches on, and how much its glow grows and flickers while hot.
	LAST_SECONDS = 3,
	GLOW = 0.3,
	FLICKER = 0.12,
})

-- What a card is told (UpgradePickController writes them). Hover, Shade and Flash are 0 to 1; GlareAt is where the
-- hand is across the card, -1 at its left edge to 1 at its right.
export type TCardState = {
	Id: vide.Source<number>,
	Level: vide.Source<number>,
	Rarity: vide.Source<number>,
	-- Turned up for this hand: its ribbon slaps in as it is first turned up and goes as it is turned down to be redealt.
	IsRevealed: vide.Source<boolean>,
	Hover: vide.Source<number>,
	GlareAt: vide.Source<number>,
	Shade: vide.Source<number>,
	Flash: vide.Source<number>,
	-- The pad's hand is on it: its brackets are the pad's, thick.
	IsPadHeld: vide.Source<boolean>,
	-- The share of its pod's heat left (1 just landed, 0 cooled or never hot): while over 0 it shows one rarity up.
	Heat: vide.Source<number>,
	-- Its pod's whole heat in seconds (UpgradesCore.HotSeconds), so Heat reads as seconds left.
	HotSeconds: vide.Source<number>,
}

function Card.RarityColor(rarity: number): Color3
	return RARITIES[rarity].Accent
end

local function text(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 3,
		props,
	})
end

-- A small tag in the rarity's colour (Components.Tag), the rarity's name: as wide as its word.
local function tag(state: TCardState, label: () -> string, props: { [any]: any }): Frame
	return Components.Tag({
		Accent = function()
			return Card.RarityColor(state.Rarity())
		end,
		Text = label,
		IsInk = function()
			return RARITIES[state.Rarity()].IsInk
		end,
		Height = Layout.RARITY_HEIGHT,
		TextSize = Layout.TAG_TEXT,
		Pad = Layout.RARITY_PAD,
	}, { ZIndex = 3, props })
end

-- A white light across the face, standing where the hand is. One gradient on one frame: only its Offset moves.
local function glare(state: TCardState): Frame
	local half = Layout.GLARE_BAND / 2
	return create("Frame")({
		Name = "Glare",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BorderSizePixel = 0,
		ZIndex = 5,
		BackgroundTransparency = function()
			return 1 - state.Hover()
		end,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIGradient")({
			Rotation = 24,
			Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 1),
				NumberSequenceKeypoint.new(0.5 - half, 1),
				NumberSequenceKeypoint.new(0.5, 1 - Layout.GLARE_PEAK),
				NumberSequenceKeypoint.new(0.5 + half, 1),
				NumberSequenceKeypoint.new(1, 1),
			}),
			Offset = function()
				return Vector2.new(state.GlareAt() * 0.5, 0)
			end,
		}),
	})
end

-- The punch of the heat's last seconds: 1 as each whole second goes, falling to 0 by the next; 0 before them.
local function heatPunch(heat: number, hotSeconds: number): number
	local left = heat * hotSeconds
	if heat <= 0 or left >= HotLook.LAST_SECONDS then return 0 end
	return (left % 1) ^ 3
end

-- HOT +1 lettered at its top left corner while its pod is hot, slamming in as it lands hot and again on each of the
-- heat's last seconds. Its clock is the heat's own: the seconds since its pod landed.
local function hotTag(state: TCardState, isHot: () -> boolean): Frame
	local clock = function(): number
		return (1 - state.Heat()) * state.HotSeconds()
	end
	local slamAt = vide.derive(function(): number
		local heat = state.Heat()
		local hotSeconds = state.HotSeconds()
		local left = heat * hotSeconds
		if heat <= 0 or left >= HotLook.LAST_SECONDS then return 0 end
		return hotSeconds - math.ceil(left)
	end)
	return create("Frame")({
		Name = "Hot",
		Position = UDim2.fromOffset(HotLook.TAG.X, HotLook.TAG.Y),
		Size = UDim2.fromOffset(0, HotLook.TAG_HEIGHT),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = 4,
		Visible = isHot,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, HotLook.TAG_GAP),
		}),
		Lettered.Picture({
			Picture = EIcons.Hot,
			Longest = HotLook.TAG_HEIGHT,
			LetterSize = HotLook.TAG_TEXT,
			Color = HOT,
			IsLeaning = true,
			IsLetter = true,
			LayoutOrder = 1,
			ZIndex = 4,
		}),
		Lettered.Words({
			Text = Translate.Mark("HOT +1"),
			Size = HotLook.TAG_TEXT,
			Color = HOT,
			IsLeaning = true,
			Clock = clock,
			SlamAt = slamAt,
			LayoutOrder = 2,
			ZIndex = 4,
		}),
	})
end

-- The fuse along its foot: the heat left, burning down from the right, its end pale.
local function fuse(state: TCardState, isHot: () -> boolean, punch: () -> number): Frame
	return create("Frame")({
		Name = "Fuse",
		Position = UDim2.fromOffset(HotLook.FUSE.X, HotLook.FUSE.Y),
		Size = UDim2.fromOffset(HotLook.FUSE_SIZE.X, HotLook.FUSE_SIZE.Y),
		BackgroundColor3 = Palette.Ink,
		BackgroundTransparency = 0.35,
		BorderSizePixel = 0,
		ZIndex = 3,
		Visible = isHot,
		create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
		create("Frame")({
			Name = "Burn",
			Size = function()
				return UDim2.fromOffset(math.round(state.Heat() * HotLook.FUSE_SIZE.X), HotLook.FUSE_SIZE.Y)
			end,
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0.5, 0) }),
			-- Rebuilt only while the punch moves (the last seconds), not on every step of the heat.
			create("UIGradient")({
				Color = function()
					local punched = punch()
					return ColorSequence.new({
						ColorSequenceKeypoint.new(0, HOT_DEEP:Lerp(HOT_PALE, punched)),
						ColorSequenceKeypoint.new(0.75, HOT:Lerp(HOT_PALE, punched)),
						ColorSequenceKeypoint.new(1, HOT_PALE),
					})
				end,
			}),
		}),
	})
end

-- The card's face, for the root of the SurfaceGui on its front (a frame Card.CANVAS big).
function Card.Front(state: TCardState): Frame
	local accent = function(): Color3
		return Card.RarityColor(state.Rarity())
	end
	local data = function()
		return UPGRADES[state.Id()]
	end
	-- Derived once, so what reads them is rewritten only when they change, not on each step of the heat.
	local isHot = vide.derive(function(): boolean
		return state.Heat() > 0
	end)
	local punch = vide.derive(function(): number
		return heatPunch(state.Heat(), state.HotSeconds())
	end)

	return Components.Card({
		Accent = accent,
		Tint = Layout.TINT,
		Tall = true,
		Brackets = true,
		-- His chosen card wears a white frame where the brackets stand: they close into it.
		BracketsClosed = function()
			return state.Hover() > 0.5
		end,
		-- Hot, it glows the heat's orange, stronger and flickering as a fire does (the heat's own steps drive it).
		Glow = function()
			return if isHot() then HOT else accent()
		end,
		GlowTransparency = function()
			local heat = state.Heat()
			local hot = if heat > 0
				then HotLook.GLOW * math.sqrt(heat) + HotLook.FLICKER * math.noise(heat * 97.3, 0.5) + 0.2 * punch()
				else 0
			return math.clamp(0.7 - 0.35 * state.Hover() - 0.3 * state.Flash() - hot, 0, 1)
		end,
	}, {
		Name = "Front",
		Position = UDim2.fromOffset(Card.MARGIN, Card.MARGIN),
		Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y),
		-- The pad's marker on a card in the world: the hand's own brackets drawn thick, standing as corners over his white
		-- frame (the held card's own set closes into it): closed too, they read as that frame and the pad showed none.
		create("Frame")({
			Name = "PadHeld",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Visible = state.IsPadHeld,
			ZIndex = 6,
			Components.Brackets(nil, 0.02, nil, nil, PAD_BRACKET_STROKE),
		}),
		Ribbon.Build({
			Corner = "TopRight",
			Text = function()
				local level = state.Level()
				return if level > 1 then Translate.F("LV {level}", { level = level }) else Translate.T("NEW")
			end,
			Color = accent,
			IsInk = function()
				return RARITIES[state.Rarity()].IsInk
			end,
			IsShown = state.IsRevealed,
			Along = Layout.RIBBON_ALONG,
			Thickness = Layout.RIBBON_THICKNESS,
			TextSize = Layout.TAG_TEXT,
			ZIndex = 4,
		}),
		Components.Card({
			Accent = accent,
			Tint = 0.3,
			Brackets = true,
			BracketLength = 18,
		}, {
			Name = "Picture",
			Position = UDim2.fromOffset(Layout.ICON.X, Layout.ICON.Y),
			Size = UDim2.fromOffset(Layout.ICON_SIZE, Layout.ICON_SIZE),
			ZIndex = 3,
			Components.Picture(function()
				local upgrade = data()
				return if upgrade then upgrade.Icon else EIcons.GoldCoin
			end, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.PICTURE),
				ZIndex = 3,
			}),
		}),
		text({
			Name = "Name",
			Position = UDim2.fromOffset(0, Layout.NAME_Y),
			Size = UDim2.new(1, 0, 0, Layout.NAME_TEXT),
			TextSize = Layout.NAME_TEXT,
			Text = function()
				local upgrade = data()
				return if upgrade then string.upper(upgrade.Name) else ""
			end,
		}),
		text({
			Name = "Description",
			Position = UDim2.fromOffset(Layout.DESCRIPTION.X, Layout.DESCRIPTION.Y),
			Size = UDim2.fromOffset(Layout.DESCRIPTION_SIZE.X, Layout.DESCRIPTION_SIZE.Y),
			FontFace = Font.DisplayBold,
			TextSize = Layout.DESCRIPTION_TEXT,
			TextColor3 = Sentence.Color,
			RichText = true,
			TextWrapped = true,
			TextYAlignment = Enum.TextYAlignment.Top,
			-- Translated before its number goes in.
			AutoLocalize = false,
			Text = function()
				local upgrade = data()
				if not upgrade then return "" end
				return Sentence.Rich(UpgradesCore.Describe(upgrade, state.Rarity(), Translate.T))
			end,
		}),
		tag(state, function()
			return RARITIES[state.Rarity()].Text
		end, {
			Name = "Rarity",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.new(0.5, 0, 0, Layout.RARITY_Y),
		}),
		hotTag(state, isHot),
		fuse(state, isHot, punch),
		glare(state),
		create("Frame")({
			Name = "Shade",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.Ink,
			BorderSizePixel = 0,
			ZIndex = 6,
			BackgroundTransparency = function()
				return 1 - 0.62 * state.Shade()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 7,
			BackgroundTransparency = function()
				return 1 - 0.85 * state.Flash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
	})
end

-- The card's back, for the root of the SurfaceGui on the part's other side: the same for every card.
function Card.Back(): Frame
	return Components.Card({
		Accent = BACK_ACCENT,
		Tint = 0.3,
		Tall = true,
		Brackets = true,
	}, {
		Name = "Back",
		Position = UDim2.fromOffset(Card.MARGIN, Card.MARGIN),
		Size = UDim2.fromOffset(Card.SIZE.X, Card.SIZE.Y),
		Components.Card({
			Accent = BACK_ACCENT,
			Tint = 0.3,
			Brackets = true,
			BracketLength = 18,
		}, {
			Name = "Picture",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromOffset(Layout.ICON_SIZE, Layout.ICON_SIZE),
			ZIndex = 3,
			text({
				Size = UDim2.fromScale(1, 1),
				TextSize = 96,
				TextColor3 = Palette.Lavender,
				Text = "?",
			}),
		}),
	})
end

return Card
