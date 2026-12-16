-- Mock-up of the run upgrade's hand drawn on the HUD instead of a screen that stops the match: a row beside the
-- UPGRADES column. Moment: Open (the three cards up with REROLL and AUTO under them), Folded (the hand put away as one
-- stacked card, waiting for a press) and, on a pad, Arrived (the hand up but the d-pad still the run's: L3 takes it)
-- and Open (the d-pad taken: Left, Up and Right pick, Down rerolls). The cards are the HUD's own card in the rarity's
-- colour. Rendered over the HUD story (same Touch and Pad) with a transparent background:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/UpgradeStrip.story.luau --viewport 1920x1080 --scale 1 --background transparent \
--     --time 1.5 --controls '{"Moment": "Open", "Pad": true}' --dir <out>
-- Look only: nothing here is wired to the game.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font
-- AbilityColumn.Card's numbers, copied: requiring it reaches the ECS debugger, which waits for a server offline.
local Card = table.freeze({
	TITLE_TOP = 176,
	TITLE_TEXT = 22,
	TOP = 214,
	SIZE = 172,
	STEP = 196,
	KEY = Vector2.new(172 - 34 - 12, 12),
	KEY_SIZE = 34,
	PRICE = Vector2.new(14, 82),
	PRICE_TEXT = 32,
	BAND = 44,
	NAME = Vector2.new(14, 172 - 3 - 44 + (44 - 22) / 2),
	NAME_TEXT = 22,
})
local UPGRADES = DataCore.Upgrades.ById
local RARITIES = Theme.RaritiesByNumber

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local RENDERED = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = RENDERED .. "Pictures1.png",
	[Icons.Pictures.Potion.Image] = RENDERED .. "Pictures2.png",
	[Icons.Pictures.Pointer.Image] = RENDERED .. "Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = RENDERED .. "Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = RENDERED .. "Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = RENDERED .. "Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = RENDERED .. "Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = RENDERED .. "Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = RENDERED .. "Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = RENDERED .. "Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = RENDERED .. "Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = RENDERED .. "Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = RENDERED .. "Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = RENDERED .. "Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = RENDERED .. "Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = RENDERED .. "Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = RENDERED .. "Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = RENDERED .. "Pictures18.png",
	[Icons.Pictures.Shard.Image] = RENDERED .. "Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- The pad's buttons' pictures, from the art they were uploaded from.
local PAD_ART = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	local pad = KeyImages.GetForPad(keyCode)
	if pad ~= "" and not SWAPS[pad] then SWAPS[pad] = PAD_ART .. keyCode.Name .. ".png" end
end

local CARD = Card.SIZE
local STEP = Card.STEP
local TOP = Card.TOP
-- The row starts a card's gap right of the UPGRADES column (its left edge 40, Upgrades.LEFT).
local LEFT = 40 + CARD + (STEP - CARD)
local ROW_WIDTH = 3 * CARD + 2 * (STEP - CARD)
-- The line under the row: REROLL and AUTO.
local UNDER_GAP = 20
local UNDER_HEIGHT = 46
local UNDER_TEXT = 22
local UNDER_KEY = 30
local TITLE_KEY = 30
local KEYS = { Enum.KeyCode.Z, Enum.KeyCode.X, Enum.KeyCode.B }
local PAD_KEYS = { Enum.KeyCode.DPadLeft, Enum.KeyCode.DPadUp, Enum.KeyCode.DPadRight }
local PAD_OPEN = Enum.KeyCode.ButtonL3
local PAD_REROLL = Enum.KeyCode.DPadDown
local HAND = {
	{ Id = 1, Level = 2, Rarity = ERarities.Rare },
	{ Id = 8, Level = 1, Rarity = ERarities.Epic },
	{ Id = 2, Level = 3, Rarity = ERarities.Common },
}
local OWED = 2
local PICTURE = Vector2.new(104, 56)
local PICTURE_SIZE = 84

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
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

local function amountOf(id: number, rarity: number): string
	local data = UPGRADES[id]
	return string.format("+%d%%", math.floor(UpgradesCore.Amount(data, rarity) * data.PercentScale + 0.5))
end

-- A key in a card's corner: the keyboard's, or the pad's when one is in hand (nothing until the hand takes the d-pad).
local function cornerKey(key: Enum.KeyCode, padKey: Enum.KeyCode?): Frame?
	if Pad.IsActive() and not padKey then return nil end
	return Components.KeyBadge(key, Card.KEY_SIZE, {
		Position = UDim2.fromOffset(Card.KEY.X, Card.KEY.Y),
		ZIndex = 4,
	}, padKey)
end

-- One card of the hand: the upgrade's picture, what it adds where a price stands on the HUD's cards, its name on the
-- band in its rarity's colour, its key in the corner and its level over the picture.
local function handCard(
	card: { Id: number, Level: number, Rarity: number },
	key: Enum.KeyCode,
	padKey: Enum.KeyCode?,
	left: number
)
	local data = UPGRADES[card.Id]
	local accent = RARITIES[card.Rarity].Accent
	return create("Frame")({
		Name = data.Name,
		Position = UDim2.fromOffset(left, TOP),
		Size = UDim2.fromOffset(CARD, CARD),
		BackgroundTransparency = 1,
		Components.Card({
			Accent = accent,
			Band = Card.BAND,
			GlowTransparency = 0.55,
			Brackets = 0,
			BracketTransparency = 0.65,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			Components.Picture(data.Icon, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(PICTURE.X, PICTURE.Y),
				Size = Components.PictureBox(PICTURE_SIZE),
				ZIndex = 2,
			}),
			text({
				Name = "Amount",
				Position = UDim2.fromOffset(Card.PRICE.X, Card.PRICE.Y),
				Size = UDim2.new(1, -Card.PRICE.X, 0, Card.PRICE_TEXT),
				TextSize = Card.PRICE_TEXT,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = amountOf(card.Id, card.Rarity),
			}),
			text({
				Name = "Level",
				Position = UDim2.fromOffset(Card.PRICE.X, Card.KEY.Y),
				Size = UDim2.fromOffset(60, 22),
				TextSize = 20,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Palette.Lavender,
				Text = `LV {card.Level}`,
			}),
			create("TextLabel")({
				Name = "Name",
				Position = UDim2.fromOffset(Card.NAME.X, Card.NAME.Y),
				Size = UDim2.new(1, -Card.NAME.X * 2, 0, Card.NAME_TEXT),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextColor3 = if RARITIES[card.Rarity].IsInk then Palette.Ink else Palette.White,
				TextXAlignment = Enum.TextXAlignment.Center,
				TextYAlignment = Enum.TextYAlignment.Center,
				ZIndex = 3,
				TextScaled = true,
				Text = string.upper(data.Name),
				create("UITextSizeConstraint")({ MaxTextSize = Card.NAME_TEXT }),
			}),
			cornerKey(key, padKey),
		}),
	})
end

-- The hand put away as one card in the UPGRADES column's look: a stack of backs, the count owed, its key.
local function deck()
	local backs = {}
	for index = 2, 1, -1 do
		backs[#backs + 1] = Components.Card({
			Accent = Palette.Violet,
			Band = Card.BAND,
			GlowTransparency = 0.8,
		}, {
			Name = `Back{index}`,
			Position = UDim2.fromOffset(8 * index, -8 * index),
			Size = UDim2.fromScale(1, 1),
			ZIndex = 0,
		})
	end

	return create("Frame")({
		Name = "Deck",
		Position = UDim2.fromOffset(LEFT, TOP),
		Size = UDim2.fromOffset(CARD, CARD),
		BackgroundTransparency = 1,
		backs,
		Components.Card({
			Accent = Palette.Violet,
			Band = Card.BAND,
			GlowTransparency = 0.45,
			Brackets = 0,
			BracketTransparency = 0.65,
		}, {
			Name = "Card",
			Size = UDim2.fromScale(1, 1),
			ZIndex = 1,
			Components.Picture("UpArrow", {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(PICTURE.X, PICTURE.Y),
				Size = Components.PictureBox(PICTURE_SIZE),
				ZIndex = 2,
			}),
			text({
				Name = "Count",
				Position = UDim2.fromOffset(Card.PRICE.X, Card.PRICE.Y),
				Size = UDim2.new(1, -Card.PRICE.X, 0, Card.PRICE_TEXT),
				TextSize = Card.PRICE_TEXT,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextYAlignment = Enum.TextYAlignment.Top,
				TextColor3 = Palette.Gold,
				Text = `x{OWED}`,
			}),
			text({
				Name = "Name",
				Position = UDim2.fromOffset(Card.NAME.X, Card.NAME.Y),
				Size = UDim2.new(1, -Card.NAME.X * 2, 0, Card.NAME_TEXT),
				TextSize = Card.NAME_TEXT,
				Text = "PICK UPGRADE",
				TextScaled = true,
				create("UITextSizeConstraint")({ MaxTextSize = Card.NAME_TEXT }),
			}),
			cornerKey(KEYS[1], PAD_OPEN),
		}),
	})
end

-- REROLL and AUTO under the row; on a pad that has taken the d-pad, REROLL carries Down.
local function under(isPadTaken: boolean)
	local rerollWidth = math.floor(ROW_WIDTH * 0.55)
	local autoWidth = ROW_WIDTH - rerollWidth - 16
	return create("Frame")({
		Name = "Under",
		Position = UDim2.fromOffset(LEFT, TOP + CARD + UNDER_GAP),
		Size = UDim2.fromOffset(ROW_WIDTH, UNDER_HEIGHT),
		BackgroundTransparency = 1,
		Components.DarkPlate({}, {
			Name = "Reroll",
			Size = UDim2.fromOffset(rerollWidth, UNDER_HEIGHT),
			if isPadTaken
				then Components.PadGlyph(PAD_REROLL, UNDER_KEY, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, 10, 0.5, 0),
					ZIndex = 4,
				})
				else nil,
			text({
				Size = UDim2.fromScale(1, 1),
				TextSize = UNDER_TEXT,
				RichText = true,
				TextColor3 = Palette.Lavender,
				Text = `REROLL  <font color="#FFC13B">$50</font>`,
			}),
		}),
		Components.DarkPlate({}, {
			Name = "Auto",
			Position = UDim2.fromOffset(rerollWidth + 16, 0),
			Size = UDim2.fromOffset(autoWidth, UNDER_HEIGHT),
			text({
				Position = UDim2.fromOffset(16, 0),
				Size = UDim2.new(1, -16, 1, 0),
				TextSize = UNDER_TEXT,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextColor3 = Palette.Lavender,
				Text = "AUTO",
			}),
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -12, 0.5, 0),
				Size = UDim2.fromOffset(60, 28),
				BackgroundColor3 = Color3.fromRGB(34, 28, 58),
				BorderSizePixel = 0,
				ZIndex = 3,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				create("UIStroke")({ Color = Color3.fromRGB(90, 80, 130), Thickness = 1.5 }),
				create("Frame")({
					Position = UDim2.fromOffset(4, 4),
					Size = UDim2.fromOffset(22, 20),
					BackgroundColor3 = Color3.fromRGB(150, 145, 175),
					BorderSizePixel = 0,
					ZIndex = 3,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
			}),
		}),
	})
end

-- PICK ONE over the row, level with UPGRADES; on a pad whose d-pad is still the run's, L3 before it.
local function title(hasOpenKey: boolean)
	local shift = if hasOpenKey then TITLE_KEY + 8 else 0
	return create("Frame")({
		Name = "Title",
		Position = UDim2.fromOffset(LEFT, Card.TITLE_TOP),
		Size = UDim2.fromOffset(ROW_WIDTH, Card.TITLE_TEXT),
		BackgroundTransparency = 1,
		if hasOpenKey
			then Components.PadGlyph(PAD_OPEN, TITLE_KEY, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				ZIndex = 4,
			})
			else nil,
		text({
			Position = UDim2.fromOffset(shift, 0),
			Size = UDim2.new(1, -shift, 1, 0),
			TextSize = Card.TITLE_TEXT,
			TextXAlignment = Enum.TextXAlignment.Left,
			RichText = true,
			TextColor3 = Palette.Lavender,
			Text = `PICK ONE  <font color="#FFC13B">x{OWED}</font>`,
		}),
	})
end

return {
	vide = vide,
	controls = {
		Moment = { "Open", "Arrived", "Folded" },
		Touch = false,
		Pad = false,
	},
	story = function(props)
		Pad.IsTouch(props.controls.Touch())
		Pad.IsActive(props.controls.Pad())
		local moment = props.controls.Moment()
		local isPad = props.controls.Pad()
		-- On a pad the hand has the d-pad only once L3 gave it; anywhere else Arrived is Open.
		local isPadTaken = isPad and moment == "Open"

		local pieces = {}
		if moment == "Folded" then
			pieces[1] = deck()
		else
			pieces[1] = title(isPad and not isPadTaken)
			for index, card in HAND do
				local padKey = if isPadTaken then PAD_KEYS[index] else nil
				pieces[#pieces + 1] = handCard(card, KEYS[index], padKey, LEFT + (index - 1) * STEP)
			end
			pieces[#pieces + 1] = under(isPadTaken)
		end

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			pieces,
		})
		swapImages(root)
		return root
	end,
}
