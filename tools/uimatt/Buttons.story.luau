-- The bench for the gloss look (UI.md, "Buttons and cards, the gloss look"): every slab kind in each state, the cards
-- (Components.Card, under every ItemCard and HUD card) in each accent, picked and not, and the lobby's flat slab, the
-- Gems counter and the ink plaque, at the sizes the screens draw them.
--   rur-native render --headless --offline --rojo .lobby.plain.project.json --story tools/uimatt/Buttons.story.luau \
--     --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1 --dir <out>
-- Moment: Rest (the board), Sheen (the light half way across every slab and card that carries one).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font

local KINDS = { "Go", "Gold", "Pink", "Violet", "Red", "Steel", "Off" }
local WORDS = { "CREATE", "BUY", "EXIT", "SPIN", "HELL", "EQUIP", "LOCKED" }
local COLUMNS = { "REST", "HOVER", "PICKED", "SHEEN" }
local SLAB = Vector2.new(220, 70)
local GAP = Vector2.new(34, 24)
local LEFT = 150
local TOP = 80
local CARD = Vector2.new(170, 214)
local CARD_LEFT = 1170
local CARD_ACCENTS = {
	{ "UNCOMMON", Palette.Green, EIcons.Rifle },
	{ "RARE", Palette.Violet, EIcons.UpgradeDamage },
	{ "EPIC", Palette.Pink, EIcons.Potion },
	{ "LEGENDARY", Palette.Gold, EIcons.Crown },
}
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
	[Icons.IMAGE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/Icons.png",
	[Icons.PANEL_TEXTURE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/PanelTexture.png",
}

local function word(text: string, size: number, props: { [any]: any }?): TextLabel
	return create("TextLabel")({
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = size,
		TextColor3 = Palette.White,
		Text = text,
		ZIndex = 6,
		create("UIStroke")({ Color = Color3.new(), Transparency = 0.6, Thickness = 1.5 }),
		props,
	})
end

local function caption(text: string, position: Vector2, width: number, alignment: Enum.TextXAlignment): TextLabel
	return create("TextLabel")({
		Position = UDim2.fromOffset(position.X, position.Y),
		Size = UDim2.fromOffset(width, 24),
		BackgroundTransparency = 1,
		FontFace = Font.DisplayBold,
		TextSize = 22,
		TextColor3 = Palette.Lavender,
		TextXAlignment = alignment,
		Text = text,
	})
end

local function wash(): Frame
	return create("Frame")({
		Name = "Wash",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Palette.White,
		BackgroundTransparency = 0.88,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
	})
end

-- One slab in `column`'s state.
local function slab(kind: string, text: string, column: number, at: Vector2, sheen: number): Frame
	local isHover = column == 2
	return Components.Slab({
		Kind = kind,
		Brackets = true,
		BracketsClosed = function()
			return column == 3
		end,
		GlowTransparency = if isHover then 0.2 else nil,
	}, {
		Name = `{kind}{column}`,
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(SLAB.X, SLAB.Y),
		word(text, 28),
		if isHover then wash() else nil,
		if column == 4
			then Components.Sheen(function()
				return sheen
			end, 5, SLAB.X / SLAB.Y)
			else nil,
		if isHover then create("UIScale")({ Scale = 1.04 }) else nil,
	})
end

-- A card as ItemCard draws one: its band, its picture, its name; picked closes its brackets and lifts its glow.
local function card(name: string, accent: Color3, picture: string, at: Vector2, isPicked: boolean, sheen: number)
	return Components.Card({
		Accent = accent,
		Tint = 0.35,
		Band = 44,
		Brackets = true,
		BracketsClosed = function()
			return isPicked
		end,
		GlowTransparency = if isPicked then 0.35 else 0.7,
	}, {
		Name = name,
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(CARD.X, CARD.Y),
		Components.Picture(picture, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(CARD.X / 2, (CARD.Y - 44) / 2),
			Size = Components.PictureBox(104),
			ZIndex = 4,
		}),
		word(name, 18, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(CARD.X / 2, CARD.Y - 25),
			Size = UDim2.fromOffset(CARD.X - 12, 30),
		}),
		if isPicked
			then Components.Sheen(function()
				return sheen
			end, 5)
			else nil,
	})
end

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Sheen" },
	},
	story = function(props)
		local sheen = if props.controls.Moment() == "Sheen" then 0.45 else 1
		local pieces = {}
		for column, title in COLUMNS do
			local x = LEFT + (column - 1) * (SLAB.X + GAP.X)
			pieces[#pieces + 1] = caption(title, Vector2.new(x, TOP - 46), SLAB.X, Enum.TextXAlignment.Center)
		end
		for row, kind in KINDS do
			local y = TOP + (row - 1) * (SLAB.Y + GAP.Y)
			pieces[#pieces + 1] =
				caption(string.upper(kind), Vector2.new(10, y + SLAB.Y / 2 - 12), 120, Enum.TextXAlignment.Right)
			for column in COLUMNS do
				local x = LEFT + (column - 1) * (SLAB.X + GAP.X)
				pieces[#pieces + 1] = slab(kind, WORDS[row], column, Vector2.new(x, y), sheen)
			end
		end

		-- The cards: each accent at rest, then picked.
		pieces[#pieces + 1] = caption("CARDS", Vector2.new(CARD_LEFT, TOP - 46), 400, Enum.TextXAlignment.Left)
		for index, entry in CARD_ACCENTS do
			local column = (index - 1) % 2
			local row = (index - 1) // 2
			local at = Vector2.new(CARD_LEFT + column * 2 * (CARD.X + 24), TOP + row * (CARD.Y + 40))
			pieces[#pieces + 1] = card(entry[1], entry[2], entry[3], at, false, sheen)
			pieces[#pieces + 1] = card(entry[1], entry[2], entry[3], at + Vector2.new(CARD.X + 24, 0), true, sheen)
		end

		-- The lobby's flat slab, the Gems counter and the ink plaque.
		local y = TOP + 2 * (CARD.Y + 40) + 10
		pieces[#pieces + 1] = Components.FlatSlab({ Face = Palette.Pink, Brackets = true }, {
			Position = UDim2.fromOffset(CARD_LEFT, y),
			Size = UDim2.fromOffset(300, 96),
			word("PLAY", 44),
		})
		pieces[#pieces + 1] = Components.Slab({ Kind = "Gold" }, {
			Position = UDim2.fromOffset(CARD_LEFT + 330, y + 18),
			Size = UDim2.fromOffset(220, 60),
			word("48,250", 30),
		})
		pieces[#pieces + 1] = Components.Plaque({
			Position = UDim2.fromOffset(CARD_LEFT + 580, y + 18),
			Size = UDim2.fromOffset(60, 60),
			word("Q", 30),
		})

		-- CREATE at its size on the party screen, and the screens' one EXIT.
		local bottom = TOP + #KINDS * (SLAB.Y + GAP.Y) + 10
		pieces[#pieces + 1] = Components.Slab({ Kind = "Go", Brackets = true }, {
			Position = UDim2.fromOffset(LEFT, bottom),
			Size = UDim2.fromOffset(600, 108),
			create("Frame")({
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 44),
				BackgroundTransparency = 1,
				ZIndex = 6,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 16),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Components.Tracked(
					"CREATE",
					42,
					4,
					Font.Display,
					{ LayoutOrder = 1, Color = Palette.White, ZIndex = 6 }
				),
				Components.Picture(EIcons.Arrow, { LayoutOrder = 2, Size = Components.PictureBox(34), ZIndex = 6 }),
			}),
		})
		pieces[#pieces + 1] = ExitButton.Build(function()
			return 0
		end, function() end, {})

		local root = create("Frame")({
			Name = "Bench",
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundColor3 = Color3.fromRGB(20, 15, 38),
			pieces,
		})
		for _, instance in root:GetDescendants() do
			if instance:IsA("ImageLabel") and SWAPS[instance.Image] then instance.Image = SWAPS[instance.Image] end
		end
		return root
	end,
}
