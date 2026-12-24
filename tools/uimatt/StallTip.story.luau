-- Where the stall's BUY plate, its good's tip and its price stand while the prompt is up: four arrangements drawn with
-- the game's own pieces (WorldPrompt's plate, the HUD's relic tip, the prices' WorldWords) over a render of the card
-- stand from a shopper's view (Assets/ui/stalltip: scene.luau, camera.json), each placed by the camera's own
-- projection as the game places them. For rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/StallTip.story.luau --viewport 1920x1080 --scale 1 --time 1.5 \
--     --controls '{"Moment": "Over"}' --dir <out>
-- Moments: Over (the tip over the good, its price folded into the tip), Joined (the tip hung under the plate as one
-- piece, the price on the plate's end), Swap (the price drops under the plate, the tip takes the price's place over the
-- good), Column (plate, price and tip one under another below the good, nothing over it), Chosen (the user's pick,
-- 2026-12-18: the tip over the good, the price on the plate's end through the plate's own price slot, as the game
-- draws it).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	folder.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local Relics = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Relics)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local WorldWords = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldWords)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local source = vide.source

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local RENDERED = ROOT .. "rendered/"
local BACKDROP = ROOT .. "stalltip/backdrop/render.png"
local SWAPS: { [string]: string } = {
	["rbxassetid://121967489305929"] = RENDERED .. "Pictures1.png",
	["rbxassetid://103977304531430"] = RENDERED .. "Pictures2.png",
	["rbxassetid://120452785674769"] = RENDERED .. "Pictures3.png",
	["rbxassetid://97937910191948"] = RENDERED .. "Pictures4.png",
	["rbxassetid://91545896495335"] = RENDERED .. "Pictures5.png",
	["rbxassetid://124492245905449"] = RENDERED .. "Pictures7.png",
	["rbxassetid://84093583395783"] = RENDERED .. "Pictures6.png",
	["rbxassetid://110939464584434"] = RENDERED .. "Pictures8.png",
	["rbxassetid://123382832179720"] = RENDERED .. "Pictures9.png",
	["rbxassetid://106001678436389"] = RENDERED .. "Pictures10.png",
	["rbxassetid://94213135048917"] = RENDERED .. "Pictures11.png",
	["rbxassetid://73715466579800"] = RENDERED .. "Pictures12.png",
	["rbxassetid://80030088780804"] = RENDERED .. "Pictures13.png",
	["rbxassetid://72418632004776"] = RENDERED .. "Pictures14.png",
	["rbxassetid://94728833857317"] = RENDERED .. "Pictures15.png",
	["rbxassetid://121447225157294"] = RENDERED .. "Pictures16.png",
	["rbxassetid://122625634773757"] = RENDERED .. "Pictures17.png",
	["rbxassetid://73951815601084"] = RENDERED .. "Pictures18.png",
	["rbxassetid://134861248750456"] = RENDERED .. "Pictures19.png",
	["rbxassetid://87763500382864"] = RENDERED .. "Pictures20.png",
	["rbxassetid://108850650796149"] = RENDERED .. "Pictures21.png",
	["rbxassetid://74542517321175"] = RENDERED .. "Pictures22.png",
	["rbxassetid://70483376711172"] = RENDERED .. "Pictures23.png",
	["rbxassetid://118086943966427"] = RENDERED .. "Pictures24.png",
	["rbxassetid://107276802797029"] = RENDERED .. "Pictures25.png",
	["rbxassetid://118417306332909"] = RENDERED .. "Pictures26.png",
	["rbxassetid://125849709889551"] = RENDERED .. "Pictures27.png",
	["rbxassetid://114120935242675"] = RENDERED .. "Pictures28.png",
	["rbxassetid://134125407778272"] = RENDERED .. "Pictures29.png",
	["rbxassetid://125477601436109"] = RENDERED .. "Pictures30.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{ROOT}baked/BakedPage{page}.png`
end

-- The render's camera (camera.json) and the game's numbers: a price's letters PRICE_STUDS tall at PRICE_TEXT px, its
-- foot over the vase's top; the plate under the good's foot (WorldPrompt: UNDER_GAP, 100 tall).
local EYE = Vector3.new(1.5, 8.2, -11.5)
local TARGET = Vector3.new(1.5, 4.6, 0.25)
local FOV = 70
local VIEW = Vector2.new(1920, 1080)
local PRICE_STUDS = 0.8
local PRICE_TEXT = 36
local VASE_TOP = 3.575
local PRICE_OVER = 0.6
local PLATE_HEIGHT = 100
local UNDER_GAP = 12
local GAP = 10

local GOODS = {
	{ X = 4.5, Name = "ARMOR", Rarity = "Common", Price = 45, Line = "Take 15% less damage" },
	{ X = 1.5, Name = "SPEED", Rarity = "Uncommon", Price = 50, Line = "+6% walk speed" },
	{ X = -1.5, Name = "DAMAGE", Rarity = "Epic", Price = 85, Line = "+12% damage with every weapon" },
	{ X = -4.5, Name = "GREED", Rarity = "Legendary", Price = 140, Line = "+20% Gold from every kill" },
}
local PICKED = 2
local FOOT_Y = 3.1
local FOOT_Z = 0.25

local camera = CFrame.lookAt(EYE, TARGET)
local focal = (VIEW.Y / 2) / math.tan(math.rad(FOV) / 2)

-- A world point on the screen (px) and its depth.
local function project(at: Vector3): (Vector2, number)
	local here = camera:PointToObjectSpace(at)
	local depth = -here.Z
	return Vector2.new(VIEW.X / 2 + here.X / depth * focal, VIEW.Y / 2 - here.Y / depth * focal), depth
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local function apply()
			local path = SWAPS[instance.Image]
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

-- A price in the world's lettering, its foot at `at` (px), drawn at `scale`.
local function price(value: number, at: Vector2, scale: number, parent: Instance)
	local words = WorldWords.new({ Name = "Price", Size = PRICE_TEXT, Lead = EIcons.GoldCoin })
	words.Root.AnchorPoint = Vector2.new(0.5, 1)
	words.Root.Position = UDim2.fromOffset(math.round(at.X), math.round(at.Y))
	local grow = Instance.new("UIScale")
	grow.Scale = scale
	grow.Parent = words.Root
	words.Accent(Theme.Palette.Gold)
	words.Set(tostring(value))
	words.Show()
	words.Root.Parent = parent
end

return {
	vide = vide,
	controls = {
		Moment = { "Chosen", "Over", "Joined", "Swap", "Column" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			create("ImageLabel")({
				Name = "Backdrop",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Image = BACKDROP,
			}),
		})
		swapImages(stage)

		local picked = GOODS[PICKED]
		local look = Theme.Rarities[picked.Rarity]
		local foot = project(Vector3.new(picked.X, FOOT_Y + 0.2, FOOT_Z))
		local priceFoot, priceDepth = project(Vector3.new(picked.X, FOOT_Y + VASE_TOP + PRICE_OVER, FOOT_Z))
		local pickedScale = PRICE_STUDS * focal / priceDepth / PRICE_TEXT

		-- Every other good's price where it stands.
		for index, good in GOODS do
			if index == PICKED then continue end
			local at, depth = project(Vector3.new(good.X, FOOT_Y + VASE_TOP + PRICE_OVER, FOOT_Z))
			price(good.Price, at, PRICE_STUDS * focal / depth / PRICE_TEXT, stage)
		end

		-- The plate under the good, as WorldPrompt places it; Joined carries the price on its far end.
		local priceRoom = if moment == "Joined" then 130 else 0
		local slotRoom = if moment == "Chosen"
			then math.ceil(WorldPrompt.PRICE_TEXT * (1.6 + #tostring(picked.Price) * 0.66))
			else nil
		local wordsWidth = WorldPrompt.Measure("BUY", picked.Name) + priceRoom
		local now = source(os.clock())
		local tl = WorldPrompt.Timeline(now)
		tl.Arrive(os.clock() - 5)
		local plate = WorldPrompt.Plate({
			Title = "BUY",
			Sub = picked.Name,
			Key = Enum.KeyCode.F,
			PadKey = Enum.KeyCode.ButtonL3,
			WordsWidth = wordsWidth,
			Hold = function() end,
			Price = if slotRoom
				then function()
					return { Text = tostring(picked.Price), Accent = Theme.Palette.Gold }
				end
				else nil,
			PriceLead = EIcons.GoldCoin,
			PriceRoom = slotRoom,
		}, tl)
		local plateWidth = 104 + wordsWidth + 28 + (slotRoom or 0)
		local plateMiddle = Vector2.new(foot.X, foot.Y + UNDER_GAP + PLATE_HEIGHT / 2)
		plate.Position = UDim2.fromOffset(math.round(plateMiddle.X), math.round(plateMiddle.Y))
		plate.Parent = stage
		local plateBottom = plateMiddle.Y + PLATE_HEIGHT / 2

		local isPriceInTip = moment == "Over"
		local stock = "2 IN STOCK"
		local tip = Relics.Tip({
			Scale = function()
				return 1
			end,
			Relic = function()
				return nil
			end,
			Info = function()
				return {
					Title = picked.Name,
					Tag = look.Text,
					Accent = look.Accent,
					IsInk = look.IsInk,
					Line = picked.Line,
					Foot = if isPriceInTip then `{picked.Price} GOLD, {stock}` else stock,
				}
			end,
			Copies = function()
				return 1
			end,
			Foot = function()
				return if isPriceInTip then `{picked.Price} GOLD, {stock}` else stock
			end,
			CanDrop = function()
				return false
			end,
			Shown = function()
				return 1
			end,
		}, {})
		local pad = Relics.TIP_PAD

		if moment == "Over" or moment == "Chosen" then
			-- Its panel's foot where its price stood.
			tip.AnchorPoint = Vector2.new(0.5, 1)
			tip.Position = UDim2.fromOffset(math.round(priceFoot.X), math.round(priceFoot.Y + pad))
		elseif moment == "Joined" then
			tip.AnchorPoint = Vector2.new(0.5, 0)
			tip.Position = UDim2.fromOffset(math.round(plateMiddle.X), math.round(plateBottom + 6 - pad))
			price(
				picked.Price,
				Vector2.new(plateMiddle.X + plateWidth / 2 - 28 - priceRoom / 2, plateMiddle.Y + 22),
				1,
				stage
			)
		elseif moment == "Swap" then
			tip.AnchorPoint = Vector2.new(0.5, 1)
			tip.Position = UDim2.fromOffset(math.round(priceFoot.X), math.round(priceFoot.Y + pad))
			price(picked.Price, Vector2.new(plateMiddle.X, plateBottom + GAP + PRICE_TEXT * 1.25), 1.25, stage)
		else
			local priceBottom = plateBottom + GAP + PRICE_TEXT * 1.1
			price(picked.Price, Vector2.new(plateMiddle.X, priceBottom), 1.1, stage)
			tip.AnchorPoint = Vector2.new(0.5, 0)
			tip.Position = UDim2.fromOffset(math.round(plateMiddle.X), math.round(priceBottom + GAP - pad))
		end
		tip.Parent = stage
		local _ = pickedScale
		return stage
	end,
}
