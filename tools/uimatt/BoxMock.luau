--!nonstrict
-- What the cosmetic boxes' two mock-ups share (BoxStage and BoxWall .story.luau; PlanCosmeticBoxes.md): the 48 items,
-- a made-up player's box, the odds, the box drawn in its parts, the promise, the button that opens it. NOTHING HERE IS IN
-- THE GAME: every item's picture is one the game already has, standing in for a piece not made yet, and the boxes are
-- Assets/ui/cosmetic_boxes/boxes/make.py's.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UI = StarterPlayer.StarterPlayerScripts.GlobalClient.UI
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(UI.BakedLooks)
local Components = require(UI.Components)
local Hand = require(UI.Hand)
local Icons = require(UI.Icons)
local Lettered = require(UI.Lettered)
local Motion = require(UI.Motion)
local OddsPanel = require(UI.OddsPanel)
local Reveal = require(UI.Reveal)
local Theme = require(UI.Theme)
local Translate = require(UI.Translate)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

local CENTRE = Vector2.new(0.5, 0.5)
local ASSETS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/"
local GEM_BLUE = Color3.fromRGB(89, 191, 255)
local SOFT = "rbxassetid://131076345923453"

local Mock = {}

-- File: a picture of its own not packed yet (Assets/ui/cosmetic_boxes/pictures), drawn in place of Picture's.
export type TItem = { Name: string, Kind: string, Rarity: string, Picture: string, Line: string, File: string? }

local function item(name: string, kind: string, rarity: string, picture: string, line: string): TItem
	return { Name = name, Kind = kind, Rarity = rarity, Picture = EIcons[picture], Line = line }
end

local function fileOf(name: string): string
	return `{ASSETS}ui/cosmetic_boxes/pictures/{name}.png`
end

-- `one`'s white twin.
function Mock.White(one: any, props: { [any]: any }): ImageLabel
	return create("ImageLabel")({
		Name = "White",
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = fileOf(`white_{one.File}`),
		props,
	})
end

-- `one`'s picture (an item, or a source of one).
function Mock.Picture(one: any, props: { [any]: any }): ImageLabel
	local shown = if type(one) == "function" then one else nil
	if not shown and not one.File then return Components.Picture(one.Picture, props) end
	local now = shown or function()
		return one
	end
	return create("ImageLabel")({
		BackgroundTransparency = 1,
		ScaleType = Enum.ScaleType.Fit,
		Image = function()
			local file = now().File
			return if file then fileOf(file) else Icons.Pictures[now().Picture].Image
		end,
		ImageRectOffset = function()
			return if now().File then Vector2.zero else Icons.Pictures[now().Picture].Offset
		end,
		ImageRectSize = function()
			return if now().File then Vector2.zero else Icons.PICTURE_CELL_SIZE
		end,
		props,
	})
end

-- Best first, as both screens lay them.
Mock.BOXES = {
	Monster = {
		item("HUNGRY CHEST", "BACK", "Legendary", "TreasureChest", "A LIVING CHEST THAT SNAPS AT EVERY COIN"),
		item(
			"BABY QUEEN",
			"BUDDY",
			"Legendary",
			"SpiderQueen",
			"HANGS OVER YOU ON A THREAD AND DROPS WHEN A BOSS FALLS"
		),
		item("EYEBALL HAT", "HAT", "Epic", "RelicGhoulEye", "ITS EYES FOLLOW WHOEVER IS NEAR"),
		item("EGG BACKPACK", "BACK", "Epic", "EnemyEggSac", "SOMETHING IS MOVING IN THERE"),
		item("POCKET FALCON", "BUDDY", "Epic", "EnemyPterodactyl", "FLIES CIRCLES OVER YOUR HEAD"),
		item("BAT SWARM", "AURA", "Epic", "RelicBatWing", "BATS POUR UP ROUND YOU"),
		item("MUMMY MASK", "HAT", "Rare", "EnemyBasic", "ONE BANDAGE NEVER STAYS ON"),
		item("TOMB CAT MASK", "HAT", "Rare", "EnemyFast", "ITS EARS TURN TO A NOISE"),
		item("CROC HAT", "HAT", "Rare", "EnemySlammer", "YOUR FACE LOOKS OUT OF ITS JAWS"),
		item("COFFIN BACKPACK", "BACK", "Rare", "EnemySarcophagusGuard", "A HAND TRIES THE LID"),
		item("BEETLE BACKPACK", "BACK", "Rare", "RelicFireBeetle", "ITS SHELL OPENS AS YOU JUMP"),
		item("POCKET MUMMY", "BUDDY", "Rare", "EnemyExploding", "SITS ON YOUR SHOULDER, LEGS SWINGING"),
		item("POCKET SPIDER", "BUDDY", "Rare", "EnemySpiderling", "WALKS FROM SHOULDER TO SHOULDER"),
		item("ROCK MASK", "HAT", "Common", "RelicGolemPebble", "A GOLEM'S FACE"),
		item("BOOT HAT", "HAT", "Common", "RelicGoblinBoot", "SOMEBODY LOST IT"),
		item("TOAD HAT", "HAT", "Common", "ToadRide", "FAT, ASLEEP AND ON YOUR HEAD"),
		item("BONE BOW", "HAT", "Common", "RelicTrollTooth", "TIED WITH TWO BONES"),
		item("LAMP POLE", "BACK", "Common", "RelicWispLantern", "A GHOST LAMP SWINGING OVER YOU"),
		item("BARREL BACKPACK", "BACK", "Common", "RelicPowderKeg", "NOT LIT. PROBABLY"),
		item("SHELL BACKPACK", "BACK", "Common", "RelicTurtleShell", "A TURTLE'S SHELL"),
		item("BUG JAR", "BACK", "Common", "RelicFleaJar", "HANGS OFF YOUR BELT"),
		item("TOOTH NECKLACE", "BACK", "Common", "RelicBoarTusk", "ONE FROM EACH KIND"),
		item("BONE FRAME", "NAME TAG", "Common", "Skull", "BONES ROUND YOUR NAME TAG"),
		item("WEB FRAME", "NAME TAG", "Common", "WebOfFortune", "A WEB ROUND YOUR NAME TAG"),
	} :: { TItem },
	Toy = {
		item("POD JETPACK", "BACK", "Legendary", "DropPod", "DROP POD ENGINES ON YOUR BACK, LIT WHEN YOU JUMP"),
		item("TINY PLANET", "BUDDY", "Legendary", "MeteorCrystal", "TINY PODS KEEP LANDING ON IT"),
		item("METEOR HAT", "HAT", "Epic", "Meteor", "IT NEVER QUITE LANDS"),
		item("WIND-UP KEY", "BACK", "Epic", "Stopwatch", "TURNS IN YOUR BACK AS YOU RUN"),
		item("WALKING BOMB", "BUDDY", "Epic", "HotPotato", "RUNS AFTER YOU ON TWO LEGS"),
		item("BRICK STORM", "AURA", "Epic", "PaintPalette", "BRICKS SNAP TOGETHER ROUND YOU AND BURST"),
		item("SPACE HELMET", "HAT", "Rare", "SpaceHelmet", "FOR THE TRIP DOWN"),
		item("DISCO HAT", "HAT", "Rare", "DiscoBall", "SPINS WHEN YOU DO WELL"),
		item("ROCKET BACKPACK", "BACK", "Rare", "Rocket", "POINTS UP, STAYS DOWN"),
		item("KANE'S TROPHY", "BACK", "Rare", "Zombie", "THE HEAD FROM THE PHOTO, ON A POLE"),
		item("DOC'S UMBRELLA", "BACK", "Rare", "HealthKit", "FOR WHEN THE SKY FALLS"),
		item("POCKET DRILL", "BUDDY", "Rare", "MegaDrill", "DIGS WHEREVER YOU STOP"),
		item("BALLOON BRUTE", "BUDDY", "Rare", "ZombieHeavy", "A BRUTE ON A STRING"),
		item("BRICK HAT", "HAT", "Common", "GiftBox", "ONE BRICK, TWO BY FOUR"),
		item("MUSHROOM HAT", "HAT", "Common", "GiantMushroom", "DOES NOT MAKE YOU BIGGER"),
		item("CONE HAT", "HAT", "Common", "RoadBlock", "ROAD CLOSED"),
		item("PLANE HAT", "HAT", "Common", "PaperPlane", "IT LANDED THERE"),
		item("CLOVER HAT", "HAT", "Common", "Clover", "FOUR LEAVES, NO LUCK"),
		item("MEDIC BAG", "BACK", "Common", "HealthKit", "DOC'S SPARE ONE"),
		item("SQUAD CAMERA", "BACK", "Common", "Camera", "THE ONE FROM THE PHOTO"),
		item("BIG DICE", "BACK", "Common", "Dice", "TWO, SOFT, ON A STRING"),
		item("MEGAPHONE", "BACK", "Common", "Megaphone", "HANGS AT YOUR SIDE"),
		item("BRICK FRAME", "NAME TAG", "Common", "TitleBanner", "BRICKS ROUND YOUR NAME TAG"),
		item("RADAR FRAME", "NAME TAG", "Common", "HudScreen", "A RADAR SWEEP ROUND YOUR NAME TAG"),
	} :: { TItem },
}

-- The made-up player: what they own of the Monster Box, seven openings since they started, no Legendary yet.
Mock.OWNED = { [5] = true, [8] = true, [11] = true, [14] = true, [17] = true, [19] = true, [22] = true }
Mock.PRICE = 4000
Mock.GEMS = 31450
Mock.EVERY = 12

local TIERS = { "Legendary", "Epic", "Rare", "Common" }
Mock.TIERS = TIERS
local WEIGHTS = { Legendary = 4, Epic = 12, Rare = 28, Common = 56 }

-- Each tier's share and each item's, in tenths of a percent adding up to 1000, for what `owned` leaves: a tier with
-- nothing left gives its share up to the others.
function Mock.Chances(items: { TItem }, owned: { [number]: boolean }): ({ [string]: number }, { number })
	local left = { Legendary = 0, Epic = 0, Rare = 0, Common = 0 }
	for index, one in items do
		if not owned[index] then
			left[one.Rarity] += 1
		end
	end
	local shares = {}
	for tier, count in left do
		shares[tier] = if count > 0 then WEIGHTS[tier] else 0
	end
	local each = table.create(#items)
	for index, one in items do
		each[index] = if owned[index] then 0 else shares[one.Rarity] / left[one.Rarity]
	end
	return shares, OddsPanel.Tenths(each)
end

function Mock.Percent(tenths: number): string
	return string.format("%.1f%%", tenths / 10)
end

-- A chance as it is, so that all of them still add up to 100: two places only where one would not say it (4.45%).
function Mock.Chance(percent: number): string
	return if math.abs(percent * 10 - math.round(percent * 10)) < 1e-6
		then string.format("%.1f%%", percent)
		else string.format("%.2f%%", percent)
end

-- Seconds of a jump from `at`: how high it is (0 to 1) and how squashed (under 0 stretched).
local HOP = table.freeze({ CROUCH = 0.13, AIR = 0.27, LAND = 0.2 })
Mock.HOP_LANDS = HOP.CROUCH + HOP.AIR
function Mock.Hop(t: number, at: number): (number, number)
	local since = t - at
	if since <= 0 or since >= HOP.CROUCH + HOP.AIR + HOP.LAND then return 0, 0 end
	if since < HOP.CROUCH then return 0, math.sin(math.pi / 2 * since / HOP.CROUCH) end
	local air = since - HOP.CROUCH
	if air < HOP.AIR then
		local k = air / HOP.AIR
		return 4 * k * (1 - k), Motion.Lerp(1, -0.5, math.min(k * 4, 1)) * (if k < 0.9 then 1 else 0)
	end
	local land = (air - HOP.AIR) / HOP.LAND
	return 0, math.cos(land * math.pi * 1.5) * (1 - land) * 1.25
end

export type TBoxSpec = {
	Name: string,
	Size: number,
	-- Its feet's middle.
	At: () -> Vector2,
	-- Px off the floor, how squashed (0 none), and its lean (degrees).
	Rise: () -> number,
	Squash: () -> number,
	Lean: (() -> number)?,
	-- The light in the seam: how strong and its colour.
	Light: () -> number,
	Color: () -> Color3,
	-- The lid: 0 on, over 0 px up off it, turned.
	Lid: () -> (Vector2, number, number),
	ZIndex: number,
}

-- The picture's own room under the box's feet, as a share of it (make.py's camera).
local FEET = 0.865
local SEAM = 0.47

function Mock.Box(spec: TBoxSpec): Frame
	local folder = `{ASSETS}ui/cosmetic_boxes/boxes/{string.lower(spec.Name)}`
	local size = spec.Size
	local place = derive(function(): { any }
		local squash = spec.Squash()
		local wide, tall = 1 + 0.1 * squash, 1 - 0.13 * squash
		return { math.round(size * wide), math.round(size * tall) }
	end)
	local function layer(name: string, image: string, zIndex: number, props: any): ImageLabel
		return create("ImageLabel")({
			Name = name,
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			Image = image,
			ZIndex = zIndex,
			props,
		})
	end
	return create("Frame")({
		Name = "Box",
		AnchorPoint = Vector2.new(0.5, FEET),
		Position = function()
			local at = spec.At()
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y - spec.Rise()))
		end,
		Size = function()
			local now = place()
			return UDim2.fromOffset(now[1], now[2])
		end,
		BackgroundTransparency = 1,
		Rotation = spec.Lean or 0,
		ZIndex = spec.ZIndex,
		layer("Body", `{folder}_body.png`, 2, {}),
		-- The light out of the seam, over the body and under the lid.
		layer("Seam", SOFT, 3, {
			Position = UDim2.fromScale(0.5, SEAM),
			Size = function()
				local k = spec.Light()
				return UDim2.fromScale(0.9 + 0.5 * k, 0.2 + 0.4 * k)
			end,
			ImageColor3 = function()
				return spec.Color():Lerp(Palette.White, 0.25)
			end,
			ImageTransparency = function()
				return 1 - math.min(1, spec.Light())
			end,
			Visible = function()
				return spec.Light() > 0.01
			end,
		}),
		layer("Lid", `{folder}_lid.png`, 4, {
			Position = function()
				local off = spec.Lid()
				return UDim2.new(0.5, math.round(off.X), 0.5, math.round(off.Y))
			end,
			Rotation = function()
				local _, turn = spec.Lid()
				return turn
			end,
			ImageTransparency = function()
				local _, _, gone = spec.Lid()
				return gone
			end,
		}),
		-- What the light throws round the box, over all of it.
		layer("Bloom", SOFT, 5, {
			Position = UDim2.fromScale(0.5, SEAM),
			Size = UDim2.fromScale(1.7, 1.1),
			ImageColor3 = spec.Color,
			ImageTransparency = function()
				return 1 - 0.55 * math.clamp(spec.Light() - 0.15, 0, 1)
			end,
			Visible = function()
				return spec.Light() > 0.15
			end,
		}),
	})
end

-- "LEGENDARY IN 5 BOXES OR LESS" over a pip a box, `width` wide, about its middle.
function Mock.Promise(opened: () -> number, width: number, props: { [any]: any }): Frame
	local count = Mock.EVERY
	local gap = 5
	local side = math.floor((width - gap * (count - 1)) / count)
	local gold = Theme.Rarities.Legendary.Accent
	local pips = table.create(count)
	for index = 1, count do
		local isLast = index == count
		pips[index] = create("Frame")({
			Name = `Pip{index}`,
			Position = UDim2.fromOffset((index - 1) * (side + gap), 74),
			Size = UDim2.fromOffset(side, 18),
			BorderSizePixel = 0,
			BackgroundColor3 = function()
				return if index <= opened()
					then gold
					elseif isLast then gold:Lerp(Palette.Ink, 0.55)
					else Color3.fromRGB(40, 32, 66)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		})
	end
	return create("Frame")({
		Name = "Promise",
		AnchorPoint = Vector2.new(0.5, 0),
		Size = UDim2.fromOffset(width, 92),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Lettered.Words({
			Name = "What",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 16),
			Text = "LEGENDARY",
			Size = 32,
			Color = gold,
			MaxWidth = width,
			ZIndex = 5,
		}),
		Lettered.Words({
			Name = "When",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 50),
			Text = function()
				return Translate.F("IN {count} BOXES OR LESS", { count = count - opened() })
			end,
			IsVerbatim = true,
			Size = 26,
			Color = Palette.Lavender,
			MaxWidth = width,
			ZIndex = 5,
		}),
		pips,
		props,
	})
end

-- The rarities' chances (UI/OddsPanel), as the black market's; `tiers`: the four, or a box's own.
function Mock.Odds(shares: () -> { [string]: number }, width: number, props: { [any]: any }, tiers: { string }?): Frame
	local rows = tiers or TIERS
	local outcomes = table.create(#rows)
	for index, tier in rows do
		local look = Theme.Rarities[tier]
		outcomes[index] = {
			Text = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Gone = "ALL YOURS",
			Share = function()
				return shares()[tier]
			end,
		}
	end
	return OddsPanel.Build({
		Title = "ODDS",
		Outcomes = outcomes,
		Width = width,
		Shown = function()
			return 1
		end,
	}, props)
end

-- A slab with a word and a price in Gems (nil for none), grown about its middle by `Grown`.
function Mock.Button(
	spec: {
		Word: string,
		Kind: string,
		Price: (number | () -> number)?,
		-- In the price's place (BoxSnacks.Price).
		After: { Instance }?,
		Center: Vector2,
		Size: Vector2,
		TextSize: number,
		Grown: () -> number,
		Pop: () -> number,
		ZIndex: number,
	}
): TextButton
	local hand = Hand.React("Take")
	local color = Components.SlabColor(spec.Kind)
	return Components.Button({
		Name = spec.Word,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
		Size = UDim2.fromOffset(spec.Size.X, spec.Size.Y),
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex,
		Visible = function()
			return spec.Grown() > 0.06
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(0.01, spec.Grown() * hand.Scale() * (1 + spec.Pop()))
			end,
		}),
		Components.Slab({ Kind = spec.Kind, Brackets = hand.Rise, GlowTransparency = 0.5 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Row",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 14),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Words({
					Name = "Word",
					LayoutOrder = 1,
					Text = spec.Word,
					Size = spec.TextSize,
					Color = color,
					ZIndex = 4,
				}),
				if spec.Price
					then Lettered.Picture({
						Picture = EIcons.Gem,
						LayoutOrder = 2,
						Longest = math.round(spec.TextSize * 1.05),
						LetterSize = spec.TextSize,
						Weight = Lettered.GLYPH_WEIGHT,
						Color = Theme.Color.Gem,
						ZIndex = 4,
					})
					else nil,
				if spec.Price
					then Lettered.Words({
						Name = "Price",
						LayoutOrder = 3,
						Text = function(): string
							local price = spec.Price
							return Components.Commas(if type(price) == "function" then price() else price)
						end,
						IsVerbatim = true,
						Size = spec.TextSize,
						Color = Theme.Color.Gem,
						ZIndex = 4,
					})
					else nil,
				spec.After,
			}),
		}),
	}) :: TextButton
end

-- What a mock-up has to say about itself, in the corner.
function Mock.Caption(words: string?): TextLabel
	return create("TextLabel")({
		Name = "StandIns",
		AnchorPoint = Vector2.new(0, 1),
		Position = UDim2.fromOffset(48, 1052),
		Size = UDim2.fromOffset(560, 26),
		BackgroundTransparency = 1,
		FontFace = Theme.Font.DisplayBold,
		TextSize = 20,
		TextColor3 = Palette.Lavender,
		TextXAlignment = Enum.TextXAlignment.Left,
		Text = words or "MOCK-UP: STAND-IN PICTURES AND BOX",
		ZIndex = 3,
	})
end

-- The game's one reveal (UI/Reveal) of `one`, out of `from` and home to `to`, on the clock `since` (seconds from the
-- press at `pressedAt`).
function Mock.Reveal(
	spec: {
		Item: TItem,
		Since: () -> number,
		PressedAt: number,
		LeaveAt: number,
		From: Vector2,
		FromSize: number,
		To: Vector2,
		-- Over a set's, whose own dark, rays and words are BoxMythic's: nothing behind it and no caption.
		IsBare: boolean?,
		ToSize: number,
		Dark: number,
		-- What it says over the name and under it, in place of a new piece's.
		Caption: string?,
		Lines: { { Text: string, Color: Color3 } }?,
	}
): Frame
	local one = spec.Item
	local size = 600
	local shown = Reveal.Build({
		Clock = spec.Since,
		OpenedAt = spec.PressedAt,
		LeaveAt = spec.LeaveAt,
		Rarity = one.Rarity,
		Picture = one.Picture,
		White = one.Picture,
		Caption = spec.Caption
			or if spec.IsBare then "" elseif one.Kind == "BACK" then "NEW LOOK" else `NEW {one.Kind}`,
		Name = one.Name,
		Lines = spec.Lines or { { Text = one.Line, Color = Palette.White } },
		From = function()
			return spec.From
		end,
		To = function()
			return spec.To
		end,
		FromScale = spec.FromSize / size,
		ToScale = spec.ToSize / size,
		Middle = function()
			return Vector2.new(960, 470)
		end,
		Size = size,
		CaptionY = -308,
		CaptionSize = 40,
		NameY = if spec.IsBare then 322 else 300,
		NameSize = 92,
		LineY = if spec.IsBare then 400 else 380,
		LineSize = 34,
		LineGap = 52,
		MaxWidth = 1500,
		Dark = "Room",
		DarkAlpha = spec.Dark,
	})
	-- The white twin, whitened from the stand-in's own picture: the game's come from rendered/build.py. A piece with a picture
	-- of its own wears it here, over the one that held its place.
	local placed = Icons.Pictures[one.Picture]
	for _, instance in shown:GetDescendants() do
		if not instance:IsA("ImageLabel") then continue end
		local file = nil
		if instance.Name == "White" then
			file = if one.File
				then fileOf(`white_{one.File}`)
				else `{ASSETS}ui/cosmetic_boxes/boxes/white_{one.Picture}.png`
		elseif one.File and instance.Image == placed.Image and instance.ImageRectOffset == placed.Offset then
			file = fileOf(one.File)
		end
		if not file then continue end
		instance.Image = file
		instance.ImageRectOffset = Vector2.zero
		instance.ImageRectSize = Vector2.zero
	end
	shown.ZIndex = 40
	return shown
end

-- The HUD's Gems pill at 1080 (LobbyController's Hud); SHIFT: how much further right on a phone, whose top bar is wider.
-- In the middle of the screen at every shape: here it stands alone, over the box and its buttons (the HUD's own makes room for the level beside it).
local PILL = table.freeze({ SHIFT = 0, X = 811, Y = 11, WIDTH = 298, HEIGHT = 78, GEM = Vector2.new(68, 39) })

-- 1 at `at` falling to 0 over `seconds` on the clock `since`; 0 before it.
function Mock.Struck(since: number, at: number, seconds: number): number
	local t = since - at
	if t < 0 or t >= seconds then return 0 end
	local k = 1 - t / seconds
	return k * k
end

local function swapImages(root: Instance)
	local swaps = {
		[Icons.IMAGE] = ASSETS .. "ui/hud/Icons.png",
		[Icons.PANEL_TEXTURE] = ASSETS .. "ui/hud/PanelTexture.png",
		[Icons.SHOWCASE] = ASSETS .. "ui/hud/Showcase.png",
		[Icons.SHOWCASE_FLOOR] = ASSETS .. "ui/hud/ShowcaseFloor.png",
		[SOFT] = ASSETS .. "effects/pistol/soft.png",
	}
	for page, image in BakedLooks.Pages do
		swaps[image] = `{ASSETS}ui/baked/BakedPage{page}.png`
	end
	for page, image in Icons.PICTURE_PAGES do
		swaps[image] = `{ASSETS}ui/rendered/Pictures{page}.png`
	end
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		-- Again as a picture changes its name.
		local function apply()
			local path = swaps[instance.Image]
			if path then instance.Image = path end
		end
		apply()
		instance:GetPropertyChangedSignal("Image"):Connect(apply)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

-- The Gems pill as the HUD draws it, swelling as Gems land in it.
local function pill(state: any, shift: () -> number): Frame
	-- It knocks as Gems leave it.
	local fed = function(): number
		return Mock.Struck(state.Now(), state.PressedAt, 0.3)
	end
	return create("Frame")({
		Name = "Pill",
		AnchorPoint = CENTRE,
		Position = function()
			return UDim2.fromOffset(PILL.X + PILL.WIDTH / 2 + shift(), PILL.Y + PILL.HEIGHT / 2)
		end,
		Size = UDim2.fromOffset(PILL.WIDTH, PILL.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 20,
		create("UIScale")({
			Scale = function()
				return 1 - 0.06 * fed()
			end,
		}),
		Components.Slab({
			Kind = "Gold",
			Brackets = true,
			GlowTransparency = function()
				return 0.6 - 0.4 * fed()
			end,
		}, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			Lettered.Picture({
				AnchorPoint = CENTRE,
				Position = UDim2.fromOffset(PILL.GEM.X, PILL.GEM.Y),
				Picture = EIcons.Gem,
				Longest = 60,
				LetterSize = 40,
				Color = GEM_BLUE,
				ZIndex = 5,
			}),
			Lettered.Words({
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, 116, 0.5, 0),
				Text = function()
					return Components.Commas(state.Gems())
				end,
				IsVerbatim = true,
				Size = 40,
				Color = GEM_BLUE,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 4,
			}),
		}),
	})
end

-- The page over the blurred lobby on a 1920 x 1080 layout fitted to the screen, the Gems pill over it, all on one
-- Heartbeat. `Step` runs each frame; `Jolt` is the page's knock (px down).
-- IsBare: over a film of the box in its own room (BoxFeed), so nothing of its own behind the page.
function Mock.Mount(
	state: any,
	page: {
		Content: { any },
		Step: () -> (),
		Jolt: () -> number,
		IsBare: boolean?,
		HasNoPill: boolean?,
		PillShift: number?,
	}
): Frame
	local scale, screen = vide.source(1), vide.source(Vector2.new(1920, 1080))
	local root: Frame
	root = create("Frame")({
		Name = "Root",
		Size = UDim2.fromScale(1, 1),
		BackgroundColor3 = Color3.new(),
		BackgroundTransparency = if page.IsBare then 1 else 0,
		BorderSizePixel = 0,
		ClipsDescendants = true,
		create("ImageLabel")({
			Name = "Lobby",
			Visible = not page.IsBare,
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ScaleType = Enum.ScaleType.Crop,
			Image = ASSETS .. "ui/missions/mockup/lobby_blur.png",
			ImageColor3 = Color3.fromRGB(230, 230, 240),
		}),
		create("Frame")({
			Name = "Dark",
			Visible = not page.IsBare,
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.fromRGB(6, 3, 16),
			BorderSizePixel = 0,
			BackgroundTransparency = 0.4,
		}),
		create("Frame")({
			Name = "Page",
			AnchorPoint = CENTRE,
			Position = function()
				return UDim2.new(0.5, 0, 0.5, math.round(page.Jolt()))
			end,
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIScale")({ Scale = scale }),
			page.Content,
			if page.HasNoPill
				then nil
				else pill(state, function(): number
					return (page.PillShift or 0) + (if screen().X / screen().Y > 2 then PILL.SHIFT else 0)
				end),
		}),
	})
	RunService.Heartbeat:Connect(function()
		local size = root.AbsoluteSize
		if size.X > 0 then
			scale(math.min(size.X / 1920, size.Y / 1080))
			screen(size / vide.untrack(scale))
		end
		state.Now(os.clock())
		page.Step()
	end)
	swapImages(root)
	return root
end

-- The bench's clock and Gems; pressed at `pressedAt` (os.clock; math.huge for never).
function Mock.State(pressedAt: number): any
	return { Now = vide.source(os.clock()), Gems = vide.source(Mock.GEMS), PressedAt = pressedAt }
end

-- What something landing throws: a soft light, `Rings` rings in a card's shape, `Chips` square chips against drag then
-- falling (Reveal's throw), all of it once at `At` on the clock `Since`.
function Mock.Burst(spec: {
	Since: () -> number,
	At: number,
	Center: Vector2,
	Size: number,
	Color: Color3,
	Chips: number,
	Rings: number,
	Glow: number,
	ZIndex: number,
	Seed: number?,
}): { Instance }
	local random = Random.new(spec.Seed or 11)
	local center = UDim2.fromOffset(spec.Center.X, spec.Center.Y)
	local pieces: { Instance } = {
		create("ImageLabel")({
			Name = "Glow",
			AnchorPoint = CENTRE,
			Position = center,
			Size = UDim2.fromOffset(spec.Size * 3, spec.Size * 3),
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = spec.Color,
			ImageTransparency = function()
				return 1 - spec.Glow * Mock.Struck(spec.Since(), spec.At, 0.7)
			end,
			ZIndex = spec.ZIndex,
		}),
	}
	for index = 1, spec.Rings do
		local at = spec.At + 0.13 * (index - 1)
		local grown = function(): number
			return Progress(spec.Since(), at, 0.6)
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "Ring",
				AnchorPoint = CENTRE,
				Position = center,
				Size = function()
					local side = math.round(spec.Size * (0.6 + 1.05 * Motion.Decelerate(grown())))
					return UDim2.fromOffset(side, side)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					local t = grown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				create("UIStroke")({
					Color = spec.Color:Lerp(Palette.White, 0.4),
					Thickness = 6,
					Transparency = grown,
				}),
			})
		)
	end
	for index = 1, spec.Chips do
		local angle = index * 2.39996 + random:NextNumber(-0.2, 0.2)
		local reach = random:NextNumber(0.5, 0.98)
		local side = random:NextInteger(3, 7) * 0.007 * spec.Size
		local late = random:NextNumber(0, 0.1)
		local pick = random:NextNumber()
		local flown = function(): number
			return Progress(spec.Since(), spec.At + late, 0.95)
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "Chip",
				AnchorPoint = CENTRE,
				Position = function()
					local t = flown()
					local out = spec.Size * (1 - math.exp(-5 * t))
					return UDim2.fromOffset(
						math.round(spec.Center.X + math.cos(angle) * reach * out),
						math.round(spec.Center.Y + math.sin(angle) * reach * 0.82 * out + 0.44 * spec.Size * t * t)
					)
				end,
				Size = function()
					local px = math.round(side * (1 - flown() ^ 3))
					return UDim2.fromOffset(px, px)
				end,
				BackgroundColor3 = if pick < 0.5 then spec.Color elseif pick < 0.8 then Palette.White else Palette.Gold,
				BorderSizePixel = 0,
				Visible = function()
					local t = flown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex + 1,
			})
		)
	end
	return pieces
end

-- The light thrown up out of an open box from `at`: a column off its mouth, wide as it goes and thin as it dies.
function Mock.Beam(t: () -> number, at: number, foot: Vector2, width: number, color: Color3, zIndex: number): Frame
	local beams = {}
	for index, share in { 1, 0.4 } do
		beams[index] = create("ImageLabel")({
			Name = "Beam",
			AnchorPoint = CENTRE,
			Position = UDim2.fromScale(0.5, 1),
			Size = function()
				local open = Motion.Decelerate(Progress(t(), at, 0.12))
				local close = 1 - Motion.Accelerate(Progress(t(), at + 0.18, 0.5))
				return UDim2.fromOffset(math.round(width * share * open * close), 2400)
			end,
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = if index == 1 then color else Palette.White,
			Visible = function()
				return t() >= at and t() < at + 0.68
			end,
			ZIndex = zIndex,
		})
	end
	-- Cut off at the mouth: light goes up.
	return create("Frame")({
		Name = "Beams",
		Position = UDim2.fromOffset(foot.X - 960, foot.Y - 1200),
		Size = UDim2.fromOffset(1920, 1200),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = zIndex,
		beams,
	})
end

-- 0 to 1 as something steps back over `seconds` from `at`, and comes again at `back`.
function Mock.Away(t: number, at: number, back: number, seconds: number): number
	return Motion.Out(Progress(t, at, seconds)) * (1 - Motion.Out(Progress(t, back, seconds)))
end

return Mock
