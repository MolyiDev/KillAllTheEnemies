-- A champion's crown receipt (Receipts.Crown: Leaderboards.Crowned), the shop's receipt card over the lobby, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/CrownReceipt.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 4 \
--     --controls '{"Crown": "KillsCrown"}' --dir <out>
-- Offer, when not "None", draws that shop offer's receipt instead (a bundle's lines, a cosmetic's on its own model).
-- The group's images, which offline delivery refuses, are swapped for the local pages they were made from (the crown
-- is its render). --time picks the moment: the card lands at 0.46 s, its lines are all out past 2 s and CONTINUE is
-- in past 3 s.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Receipt = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipt)
local Receipts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipts)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)

local source = vide.source
local create = vide.create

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
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end

local function swapImages(root: Instance)
	local function swapNow(instance: ImageLabel | ImageButton)
		local path = SWAPS[instance.Image]
		if path then instance.Image = path end
	end
	-- Swapped again as it changes: a picture from a source is named after it is added.
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		swapNow(instance)
		instance:GetPropertyChangedSignal("Image"):Connect(function()
			swapNow(instance)
		end)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function noop() end

return {
	vide = vide,
	controls = {
		Crown = { "KillsCrown", "WaveCrown", "GrandCrown" },
		Offer = { "None", "StarterPack", "LichBundle" },
	},
	story = function(props)
		local offer = ShopCore.ByName[props.controls.Offer()]
		local receipt = if offer
			then Receipts.Build(offer, { Giver = "", Refund = 0, IsRestricted = false })
			else Receipts.Crown(ECosmeticsIds[props.controls.Crown()]) :: any
		local at = os.clock()
		local state = {
			Scale = source(1),
			ReceiptNow = source(at),
			ReceiptPlan = source(Receipts.Plan(receipt, at)),
			ReceiptLeftAt = source(math.huge),
			ReceiptCalledAt = source(-math.huge),
		}
		local connection = RunService.Heartbeat:Connect(function()
			state.ReceiptNow(os.clock())
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Receipt.Build(state :: any, receipt, { Press = noop, Continue = noop, Equip = noop }),
		})
		swapImages(root)
		return root
	end,
}
