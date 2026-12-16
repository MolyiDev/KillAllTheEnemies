-- The bench for the small word tags: one look of TagLooks over every place they are met, at those screens' sizes: the
-- rarity ladder and the weapons screen's tag and traits, a bundle's tags and its pairs, the shop's chips (4 GUNS, +11%
-- MORE, BEST VALUE), the index's move tags, the Mutation Lab's rarity, the daily cards' prize line and CLAIMED, an
-- equipment card. Needs this folder mounted beside the project:
--   rur-native render --headless --offline --rojo .lobby.plain.project.json --mount ReplicatedStorage/UiStories=tools/uimatt \
--     --story tools/uimatt/Tags.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1 \
--     --controls '{"Look": "Plate"}' --dir <out>
-- Look: one of TagLooks.ORDER (Current is today's).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local Palette = Theme.Palette
local Font = Theme.Font
local Stories = ReplicatedStorage:WaitForChild("UiStories")
local TagLooks = require(Stories.TagLooks)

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
}
local LADDER = { "Common", "Uncommon", "Rare", "Epic", "Legendary", "Mythic" }
local GEMS = Theme.Color.Gem

local function text(words: string, size: number, color: Color3, props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = size,
		TextColor3 = color,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = words,
		ZIndex = 6,
		props,
	})
end

-- Pieces side by side from `at`, `gap` apart, middles on one line.
local function row(at: Vector2, tall: number, gap: number, pieces: { Instance }): Frame
	for index, piece in pieces do
		(piece :: any).LayoutOrder = index
	end
	return create("Frame")({
		Name = "Row",
		Position = UDim2.fromOffset(at.X, at.Y),
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, tall),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, gap),
		}),
		pieces,
	})
end

local function sheet(look: string): Frame
	local function tag(words: string, accent: Color3, isInk: boolean, tall: number, isQuiet: boolean?, icon: string?)
		return TagLooks.Tag(look, {
			Accent = accent,
			Text = words,
			IsInk = isInk,
			IsQuiet = isQuiet,
			Height = tall,
			Icon = icon,
		})
	end
	local function rarity(key: string, tall: number, isQuiet: boolean?): Frame
		local entry = Theme.Rarities[key]
		return tag(entry.Text, entry.Accent, entry.IsInk, tall, isQuiet)
	end
	local function pair(words: string, kind: string, accent: Color3, isInk: boolean, y: number): Frame
		return TagLooks.Pair(look, { Accent = accent, Text = words, Kind = kind, IsInk = isInk, Height = 36 }, {
			Position = UDim2.fromOffset(36, y),
		})
	end

	local ladder = {}
	for index, key in LADDER do
		ladder[index] = row(Vector2.new(24, 24 + (index - 1) * 44), 30, 0, { rarity(key, 30) })
	end

	local quietLadder = {}
	for index, key in LADDER do
		quietLadder[index] = rarity(key, 28, true)
	end

	return create("Frame")({
		Name = look,
		Size = UDim2.fromOffset(1920, 1080),
		BackgroundColor3 = Color3.fromRGB(20, 15, 38),
		text(TagLooks.NOTES[look], 26, Palette.Gold, {
			Position = UDim2.fromOffset(40, 16),
			Size = UDim2.fromOffset(1400, 34),
		}),

		-- The rarity ladder, and the weapons screen's tag over a gun's name with its trait tags.
		Components.Panel({}, {
			Name = "Rarities",
			Position = UDim2.fromOffset(40, 70),
			Size = UDim2.fromOffset(470, 470),
			ladder,
			row(Vector2.new(24, 300), 31, 0, { rarity("Uncommon", 31) }),
			text("UZI", 56, Palette.White, { Position = UDim2.fromOffset(22, 338), Size = UDim2.fromOffset(200, 54) }),
			row(Vector2.new(24, 410), 28, 10, {
				tag("8 PELLETS", Palette.Green, true, 28, true),
				tag("KNOCKBACK", Palette.Green, true, 28, true),
			}),
		}),

		-- A bundle: its tags and what it gives, each a pair.
		Components.Card({ Accent = Palette.Gold, Tint = 0.3, Wide = true }, {
			Name = "Bundle",
			Position = UDim2.fromOffset(540, 70),
			Size = UDim2.fromOffset(620, 470),
			row(Vector2.new(36, 30), 36, 0, { tag("LIMITED BUNDLE", Palette.Gold, true, 36) }),
			text(
				"SURVIVOR",
				64,
				Palette.White,
				{ Position = UDim2.fromOffset(34, 76), Size = UDim2.fromOffset(500, 62) }
			),
			text(
				"BUNDLE",
				64,
				Palette.Gold,
				{ Position = UDim2.fromOffset(34, 138), Size = UDim2.fromOffset(500, 62) }
			),
			row(Vector2.new(36, 216), 36, 10, {
				tag("CLASS", Palette.Pink, false, 36),
				tag("3 ITEMS", Palette.Gold, true, 36, true),
			}),
			pair("+ HUMAN", "CLASS", Palette.Pink, false, 270),
			pair("+ HEAVY SNIPER", "UNCOMMON", Palette.Green, true, 318),
			pair("+15,000", "GEMS", GEMS, true, 366),
		}),

		-- The shop's chips.
		Components.Card({ Accent = Palette.Pink, Tint = 0.3, Wide = true }, {
			Name = "Shop",
			Position = UDim2.fromOffset(1190, 70),
			Size = UDim2.fromOffset(690, 470),
			row(Vector2.new(32, 30), 36, 0, { tag("4 GUNS, ONE EVERY TIER", Palette.Violet, false, 36, true) }),
			text("7,000", 64, Palette.White, { Position = UDim2.fromOffset(30, 92), Size = UDim2.fromOffset(300, 62) }),
			row(Vector2.new(32, 162), 34, 14, {
				text(
					"GEMS",
					32,
					Palette.Green,
					{ AutomaticSize = Enum.AutomaticSize.X, Size = UDim2.fromOffset(0, 34) }
				),
				tag("+11% MORE", Palette.Gold, true, 32),
			}),
			row(Vector2.new(32, 240), 36, 10, {
				tag("BEST VALUE", Palette.Gold, true, 36),
				tag("+50% MORE GEMS", Palette.Pink, false, 36, true),
			}),
			row(Vector2.new(32, 300), 36, 10, {
				tag("ONE TIME OFFER", Palette.Green, true, 36),
				tag("TIER 4 WEAPON", Palette.Gold, true, 36, true),
			}),
			row(Vector2.new(32, 360), 36, 0, { pair("+250,000", "GEMS", GEMS, true, 0) }),
		}),

		-- The index's move tags: the category filled, the moves quiet.
		Components.Panel({}, {
			Name = "Index",
			Position = UDim2.fromOffset(40, 570),
			Size = UDim2.fromOffset(700, 220),
			row(Vector2.new(28, 30), 31, 10, {
				tag("BOSS", Palette.Pink, false, 31),
				tag("BITES", Palette.Pink, false, 31, true),
				tag("CHARGES", Palette.Pink, false, 31, true),
				tag("DIVES", Palette.Pink, false, 31, true),
			}),
			row(Vector2.new(28, 90), 31, 10, {
				tag("ZOMBIE", Palette.Green, true, 31),
				tag("SWARMS", Palette.Green, true, 31, true),
				tag("EXPLODES", Palette.Green, true, 31, true),
			}),
			row(Vector2.new(28, 150), 28, 8, quietLadder),
		}),

		-- The Mutation Lab's potion: its rarity and how long it lasts.
		Components.Panel({}, {
			Name = "Lab",
			Position = UDim2.fromOffset(40, 820),
			Size = UDim2.fromOffset(700, 220),
			text(
				"STEEL RUSH",
				36,
				Palette.White,
				{ Position = UDim2.fromOffset(28, 22), Size = UDim2.fromOffset(400, 36) }
			),
			text("Move 8% faster", 24, Palette.White, {
				Position = UDim2.fromOffset(28, 70),
				Size = UDim2.fromOffset(400, 26),
				FontFace = Font.DisplayBold,
			}),
			text("Take 9% less damage", 24, Palette.White, {
				Position = UDim2.fromOffset(28, 102),
				Size = UDim2.fromOffset(400, 26),
				FontFace = Font.DisplayBold,
			}),
			row(Vector2.new(28, 152), 28, 14, {
				rarity("Epic", 28),
				text("LASTS 1 MATCH", 22, Palette.Lavender, {
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, 28),
				}),
			}),
		}),

		-- The daily cards: a claimed day under its stamp, a gun's prize line.
		Components.Card({ Accent = Palette.Gold, Tint = 0.3, Header = 46 }, {
			Name = "Claimed",
			Position = UDim2.fromOffset(780, 570),
			Size = UDim2.fromOffset(270, 340),
			text("DAY 8", 26, Palette.White, {
				Position = UDim2.fromOffset(0, 6),
				Size = UDim2.new(1, 0, 0, 36),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			Components.Picture(EIcons.Gem, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(135, 170),
				Size = Components.PictureBox(120),
				ImageTransparency = 0.72,
				ZIndex = 4,
			}),
			text("75", 40, Palette.White, {
				Position = UDim2.fromOffset(0, 232),
				Size = UDim2.new(1, 0, 0, 40),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTransparency = 0.7,
			}),
			text("GEMS", 22, Palette.Green, {
				Position = UDim2.fromOffset(0, 276),
				Size = UDim2.new(1, 0, 0, 24),
				TextXAlignment = Enum.TextXAlignment.Center,
				TextTransparency = 0.7,
			}),
			create("Frame")({
				Name = "Stamp",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(135, 152),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 46),
				BackgroundTransparency = 1,
				ZIndex = 8,
				create("UIListLayout")({ HorizontalAlignment = Enum.HorizontalAlignment.Center }),
				tag("CLAIMED", Palette.Green, false, 46, false, EIcons.Check),
			}),
		}),
		Components.Card({ Accent = Palette.Violet, Tint = 0.35, Header = 46 }, {
			Name = "Prize",
			Position = UDim2.fromOffset(1080, 570),
			Size = UDim2.fromOffset(270, 340),
			text("DAY 14", 26, Palette.White, {
				Position = UDim2.fromOffset(0, 6),
				Size = UDim2.new(1, 0, 0, 36),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			Components.Picture(EIcons.Rifle, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(135, 150),
				Size = Components.PictureBox(140),
				ZIndex = 4,
			}),
			text("SCAR", 44, Palette.White, {
				Position = UDim2.fromOffset(0, 230),
				Size = UDim2.new(1, 0, 0, 44),
				TextXAlignment = Enum.TextXAlignment.Center,
			}),
			create("Frame")({
				Name = "Line",
				AnchorPoint = Vector2.new(0.5, 0),
				Position = UDim2.fromOffset(135, 288),
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, 32),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({ HorizontalAlignment = Enum.HorizontalAlignment.Center }),
				tag("UNCOMMON WEAPON", Palette.Green, true, 32),
			}),
		}),

		-- An equipment piece's card, its rarity low on its left.
		Components.Card({ Accent = Palette.Pink, Tint = 0.35 }, {
			Name = "Equipment",
			Position = UDim2.fromOffset(1380, 570),
			Size = UDim2.fromOffset(300, 260),
			Components.Picture(EIcons.Helmet, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(150, 110),
				Size = Components.PictureBox(150),
				ZIndex = 4,
			}),
			row(Vector2.new(14, 216), 28, 0, { rarity("Epic", 28) }),
		}),
	})
end

return {
	vide = vide,
	controls = {
		Look = "Plate",
	},
	story = function(props: any)
		local look = props.controls.Look()
		local root = sheet(if TagLooks.NOTES[look] then look else "Plate")
		for _, instance in root:GetDescendants() do
			if instance:IsA("ImageLabel") and SWAPS[instance.Image] then instance.Image = SWAPS[instance.Image] end
		end
		return root
	end,
}
