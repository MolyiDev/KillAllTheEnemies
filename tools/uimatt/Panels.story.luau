-- The bench for a new panel look (Components.Panel, every window and surface): the candidates in PanelLooks, swapped
-- in for Components.Panel before a real screen's story builds, so the screen draws exactly as it would with it. Needs
-- this folder mounted beside the project:
--   rur-native render --headless --offline --rojo .lobby.plain.project.json --mount ReplicatedStorage/UiStories=tools/uimatt \
--     --story tools/uimatt/Panels.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Look": "Glass", "Screen": "Settings"}' --dir <out>
-- Look: Current (the panel today) or one of PanelLooks.ORDER. Screen: Board (every look side by side on a small
-- window), or the name of a story here (Settings, Shop, Quests, Codes, ...), drawn at its Moment (Rest by default).
-- Sweep: true to catch the light half way across every face. Cards: with Glass, every Components.Card in Glass too
-- (PanelLooks.GlassCard), on by default. Streaks: false for every new look's face without the streak texture.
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
local PanelLooks = require(Stories.PanelLooks)

local CURRENT = Components.Panel
local CURRENT_FACE = Components.PANEL_FACE
local CURRENT_CARD = Components.Card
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
local BOARD = Vector2.new(400, 430)
local BOARD_GAP = Vector2.new(60, 80)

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

local function word(text: string, size: number, props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextSize = size,
		TextColor3 = Palette.White,
		Text = text,
		ZIndex = 6,
		props,
	})
end

-- A small window in `look`: a title and its rule, two unpicked rows, a picked one, a button.
local function window(name: string, look: any, at: Vector2): Frame
	local row = function(y: number, text: string, isPicked: boolean)
		local plate = if isPicked then Components.Slab else Components.DarkPlate
		return plate(if isPicked then { Kind = "Violet" } else {}, {
			Position = UDim2.fromOffset(24, y),
			Size = UDim2.new(1, -48, 0, 52),
			word(text, 20, {
				Position = UDim2.fromOffset(18, 0),
				Size = UDim2.new(1, -18, 1, 0),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
		})
	end
	return create("Frame")({
		Name = name,
		Position = UDim2.fromOffset(at.X, at.Y),
		Size = UDim2.fromOffset(BOARD.X, BOARD.Y + 50),
		BackgroundTransparency = 1,
		word(string.upper(name), 22, {
			Size = UDim2.new(1, 0, 0, 30),
			TextColor3 = Palette.Gold,
		}),
		look({ Brackets = true }, {
			Position = UDim2.fromOffset(0, 50),
			Size = UDim2.fromOffset(BOARD.X, BOARD.Y),
			Components.Picture(EIcons.Gear, {
				Position = UDim2.fromOffset(24, 22),
				Size = UDim2.fromOffset(34, 34),
				ZIndex = 6,
			}),
			word("SETTINGS", 30, {
				Position = UDim2.fromOffset(68, 20),
				Size = UDim2.fromOffset(200, 38),
				TextXAlignment = Enum.TextXAlignment.Left,
			}),
			Components.Hairline(1, Palette.Lavender, 0.75, {
				Position = UDim2.fromOffset(24, 76),
				Size = UDim2.new(1, -48, 0, 1),
			}),
			row(98, "MUSIC", false),
			row(162, "SOUND EFFECTS", true),
			row(226, "MENU SOUNDS", false),
			Components.Slab({ Kind = "Pink", Brackets = true }, {
				AnchorPoint = Vector2.new(0.5, 1),
				Position = UDim2.new(0.5, 0, 1, -26),
				Size = UDim2.fromOffset(220, 64),
				word("RESET", 30, { Size = UDim2.fromScale(1, 1) }),
			}),
		}),
	})
end

local function board(): Frame
	local root = create("Frame")({
		Name = "Board",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
	})
	local names = { "Current", table.unpack(PanelLooks.ORDER) }
	local columns = 4
	local width = columns * BOARD.X + (columns - 1) * BOARD_GAP.X
	local left = (1920 - width) / 2
	for index, name in names do
		local column = (index - 1) % columns
		local line = (index - 1) // columns
		local look = if name == "Current" then CURRENT else PanelLooks[name]
		window(name, look, Vector2.new(left + column * (BOARD.X + BOARD_GAP.X), 30 + line * (BOARD.Y + BOARD_GAP.Y))).Parent =
			root
	end

	return root
end

return {
	vide = vide,
	controls = {
		Look = { "Current", "Glass", "Neon", "Bezel", "Crown", "Holo", "Gold", "Spotlight" },
		Screen = "Board",
		Moment = "Rest",
		Sweep = false,
		Cards = true,
		Streaks = true,
	},
	story = function(props)
		local look = props.controls.Look()
		local screen = props.controls.Screen()
		PanelLooks.Travel(if props.controls.Sweep() then 0.5 else 0)
		PanelLooks.HasStreaks = props.controls.Streaks()
		Components.Panel = if look == "Current" then CURRENT else PanelLooks[look]
		Components.PANEL_FACE = if look == "Current" then CURRENT_FACE else PanelLooks.FACE[look]
		Components.Card = if look == "Glass" and props.controls.Cards() then PanelLooks.GlassCard else CURRENT_CARD

		if screen == "Board" then
			local root = board()
			swapImages(root)
			return root
		end

		local target = require(Stories:FindFirstChild(screen .. ".story"))
		local moment = props.controls.Moment()
		local controls = setmetatable({}, {
			__index = function(_, key)
				if key == "Moment" then
					return function()
						return moment
					end
				end
				local value = target.controls[key]
				local default = if type(value) == "table" then value[1] else value
				return function()
					return default
				end
			end,
		})
		return target.story({ controls = controls })
	end,
}
