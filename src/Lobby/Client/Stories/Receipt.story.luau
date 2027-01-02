-- The shop's Robux receipt (ShopController/Receipt) on its own, over a stand-in for the blurred lobby. Offer picks
-- what was bought (a bought offer, a gift received, a gift sent, a bundle with a gun already owned) or a friend's
-- join by an invite (InvitesService), the surprise gift's included, or purchases that could not be given and paid Gems
-- (UndeliveredService), or a free trial begun (its own lines and ribbon); Moment: Play
-- (the whole reveal from MOMENT_AT), Hurry (a press 0.8 s in lands it all), Done (it is over, waiting for CONTINUE),
-- Leave (CONTINUE pressed once it is over). Every change plays it again. The Gems' flight and the sounds are the
-- controller's, so neither is here.
--
-- Offline with rur, where the group-owned images 403, Offline swaps them for the local PNGs they were made from:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story src/Lobby/Client/Stories/Receipt.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 \
--     --time 5 --controls '{"Offer": "Minotaur bundle", "Moment": "Play", "Offline": true}' --dir <out>
-- and `rur-native sequence` the same way for the motion. The gun models live in the places, so their pictures come out
-- empty offline: judge them in a playtest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local UILabs = require(ReplicatedStorage.Packages.UILabs)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local RunProductsCore = require(ReplicatedStorage.GlobalShared.Core.RunProductsCore)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local Backdrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Backdrop)
local Receipt = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipt)
local Receipts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Receipts)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Parts)

local source = vide.source
local create = vide.create

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/hud/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.Pictures.AuraMoney.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.DonateHeart.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures30.png",
	[Icons.Pictures.DonateHeartCrown.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures31.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
-- Every rendered picture page by its number: a page listed above by hand went stale as pages were added (the donors'
-- bills and the Donor Shades drew blank).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
-- The card faces' pictures, local (Assets/ui/shop/backdrops), for Offline.
local BACKDROPS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/shop/backdrops/"
local BACKDROP_FILES = {
	Glow = "glow_soft.png",
	Rays = "rays.png",
	Sight = "sight.png",
	Bolted = "tex_bolted.png",
	Dots = "dots.png",
	Glint = "glint.png",
	BrewSmoke = "brew_smoke.png",
	BrewSwirl = "brew_swirl.png",
	Quilt = "pass_quilt.png",
	QuiltShine = "pass_quilt_shine.png",
	Chevrons = "pass_chevrons.png",
	Clovers = "pass_clovers.png",
	Wedges = "pass_wedges.png",
	Shafts = "pass_shafts.png",
}
for key: string, file: string in BACKDROP_FILES do
	SWAPS[Backdrop.IMAGES[key]] = BACKDROPS .. file
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
-- The Shark Launcher's, not uploaded: pointed at their files straight away (an empty id cannot be swapped).
for key: string, file: string in
	{
		SeaCaustics = "sea_caustics.png",
		SeaShafts = "sea_shafts.png",
		SeaWaves = "sea_waves.png",
		SeaSilhouette = "sea_silhouette.png",
		SeaTeeth = "sea_teeth.png",
	}
do
	if Backdrop.IMAGES[key] == "" then Backdrop.IMAGES[key] = BACKDROPS .. file end
end
-- The Shark Launcher's model, for Offline: its MeshParts swapped for Parts reading the local meshes and maps (the
-- shop's story does every gun's).
local MODELS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/"
local SHARK_MAPS = {
	["138614586414316"] = MODELS .. "GunSources/BlockyPack/out/SharkLauncher/color.png",
	["72671176072449"] = MODELS .. "GunSources/BlockyPack/out/SharkLauncher/color_black.png",
}
local function swapShark()
	local launcher = ReplicatedStorage.Models.Guns.Mythic:FindFirstChild("SharkLauncher")
	if not launcher then return end
	for _, handle in launcher:GetDescendants() do
		if not handle:IsA("MeshPart") then continue end
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		local stand = Instance.new("Part")
		stand.Name = handle.Name
		stand.Size = handle.Size
		stand.CFrame = handle.CFrame
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = MODELS .. "Guns/meshes/" .. string.match(handle.MeshId, "%d+")
		local map = if surface then surface.ColorMapContent.Uri else handle.TextureID
		mesh.TextureId = SHARK_MAPS[string.match(map or "", "%d+") or ""] or ""
		mesh.Parent = stand
		for _, child in handle:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child.Parent = stand end
		end
		stand.Parent = handle.Parent
		local model = handle.Parent
		if model and model:IsA("Model") and model.PrimaryPart == nil then model.PrimaryPart = stand end
		handle:Destroy()
	end
end
local DESIGN = Vector2.new(1920, 1080)
local MOMENT_AT = 0.3
local HURRY_AFTER = 0.8
-- The lobby behind it, blurred: a few soft blocks of its colours.
local BACKGROUND = Color3.fromRGB(40, 40, 60)

-- Each pick: the offer, and who it was from or for, and the Gems paid in place of what was held; or the friend who
-- joined by an invite and how many have paid of the most.
-- The ids of purchases that could not be given (Shop.Undelivered), each paid its price in Gems: the widest words, and as
-- many as one card tells of.
local UNDELIVERED_FOUR =
	{ EProducts.NukeAll, EProducts.ChargeUltimate, EProducts.GoldPackLarge, EProducts.DoubleGemsLarge }
local OFFERS: { any } = {
	{ Label = "Gem pack", Offer = "GemsHuge", Giver = "", Refund = 0 },
	{ Label = "Mega Gem pack", Offer = "GemsMega", Giver = "", Refund = 0 },
	{ Label = "Minotaur bundle", Offer = "MinotaurBundle", Giver = "", Refund = 0 },
	{ Label = "Minotaur bundle", Offer = "MinotaurBundle", Giver = "", Refund = 0 },
	{ Label = "Arsenal bundle", Offer = "ArsenalBundle", Giver = "", Refund = 0 },
	{ Label = "Starter pack, gun owned", Offer = "StarterPack", Giver = "", Refund = 900 },
	{ Label = "Lich bundle", Offer = "LichBundle", Giver = "", Refund = 0 },
	-- Five lines: the tallest receipt, shrunk to fit under the Gems counter.
	{ Label = "Lich bundle, guns owned", Offer = "LichBundle", Giver = "", Refund = 26000 },
	{ Label = "Gargoyle bundle", Offer = "GargoyleBundle", Giver = "", Refund = 0 },
	{ Label = "Mandrake bundle", Offer = "BogMonsterBundle", Giver = "", Refund = 0 },
	{ Label = "Witch bundle", Offer = "WitchBundle", Giver = "", Refund = 0 },
	{ Label = "Slime bundle", Offer = "SlimeBundle", Giver = "", Refund = 0 },
	{ Label = "Dragon bundle", Offer = "DragonBundle", Giver = "", Refund = 0 },
	{ Label = "Shark Launcher", Offer = "SharkLauncher", Giver = "", Refund = 0 },
	{ Label = "VIP", Offer = "Vip", Giver = "", Refund = 0 },
	{ Label = "Double Gems, gift received", Offer = "DoubleGems", Giver = "Builderman", Refund = 0 },
	{ Label = "Double Luck", Offer = "Luck", Giver = "", Refund = 0 },
	{ Label = "Double XP", Offer = "DoubleXp", Giver = "", Refund = 0 },
	{ Label = "Double Shards", Offer = "DoubleShards", Giver = "", Refund = 0 },
	{ Label = "Premium rewards", Offer = "LevelPass", Giver = "", Refund = 0 },
	{ Label = "Extra spin", Offer = "ExtraSpin", Giver = "", Refund = 0 },
	{ Label = "Potion slot", Offer = "PotionSlot", Giver = "", Refund = 0 },
	{ Label = "Colors", Offer = "Colors", Giver = "", Refund = 0 },
	{ Label = "Gift sent", Offer = "GemsLarge", Giver = "", Receiver = "Builderman", Refund = 0 },
	{
		Label = "Friend invited",
		Offer = "",
		Giver = "",
		Refund = 0,
		Invite = { Name = "Builderman", Friends = 3, Most = 10 },
	},
	{
		Label = "Surprise gift paid",
		Offer = "",
		Giver = "",
		Refund = 0,
		Invite = { Name = "Builderman", Friends = 1, Most = 20, Gems = 5000, IsGift = true },
	},
	{ Label = "Donation", Donation = { Robux = 500, Total = 1750 } },
	-- A first donation (the Donor Shades and its first title on its lines), and one that reaches a new tier.
	{ Label = "Donation first", Donation = { Robux = 100, Total = 100 } },
	{ Label = "Donation new tier", Donation = { Robux = 10000, Total = 11750 } },
	{ Label = "Money Aura", Crown = ECosmeticsIds.MoneyAura },
	{ Label = "Undelivered nuke", Undelivered = { EProducts.NukeAll } },
	{ Label = "Undelivered weapon", Undelivered = { EProducts.RunWeapon } },
	{ Label = "Undelivered four", Undelivered = UNDELIVERED_FOUR },
	{ Label = "Outfit slot past the last", Undelivered = { EProducts.OutfitSlot } },
	-- A free trial begun (Shop.TrialStarted): its perks, how long on the ribbon.
	{ Label = "Colors trial", Offer = "Colors", Trial = true },
}
local OFFER_LABELS = {}
for index, pick in OFFERS do
	OFFER_LABELS[index] = pick.Label
end
local MOMENTS = { "Play", "Hurry", "Done", "Leave" }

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

local function pickOf(label: string)
	for _, pick in OFFERS do
		if pick.Label == label then return pick end
	end

	return OFFERS[1]
end

local function undelivered(productIds: { number }): { any }
	local purchases = {}
	for index, productId in productIds do
		local product = RunProductsCore.ById[productId]
		local robux = if product then product.Robux else EquipmentCore.OUTFIT_SLOT_ROBUX
		purchases[index] = { ProductId = productId, Gems = ShopCore.RobuxToGems(robux) }
	end

	return purchases
end

local function bench(target: Frame, label: string, moment: string, isOffline: boolean, shark: string): Frame
	local pick = pickOf(label)
	Parts.Looks.Shark = shark
	local invite = pick.Invite
	local receipt = if pick.Undelivered
		then Receipts.Undelivered(undelivered(pick.Undelivered))
		elseif pick.Trial then Receipts.Trial(ShopCore.ByName[pick.Offer], false)
		elseif pick.Donation then Receipts.Donation(pick.Donation.Robux, pick.Donation.Total)
		elseif pick.Crown then Receipts.Crown(pick.Crown)
		elseif invite then Receipts.Invite(
			invite.Name,
			invite.Gems or 1000,
			invite.Friends,
			invite.Most,
			invite.IsGift == true
		)
		else Receipts.Build(ShopCore.ByName[pick.Offer], {
			Giver = pick.Giver,
			Receiver = pick.Receiver,
			Refund = pick.Refund,
			IsRestricted = false,
		})

	-- The game's clock (UiClock), which the receipt's particles run on too.
	local start = UiClock.Now() + MOMENT_AT
	local plan = Receipts.Plan(receipt, start)
	-- Done and Leave start where the reveal is already over.
	if moment == "Done" or moment == "Leave" then plan = Receipts.Plan(receipt, start - plan.ButtonAt + start - 0.5) end
	local scale = math.min(target.AbsoluteSize.X / DESIGN.X, target.AbsoluteSize.Y / DESIGN.Y)
	local state = {
		Scale = source(if scale > 0 then scale else 1),
		ReceiptNow = source(UiClock.Now()),
		Receipt = source(receipt),
		ReceiptPlan = source(plan),
		ReceiptLeftAt = source(if moment == "Leave" then start + 0.4 else math.huge),
		ReceiptCalledAt = source(-math.huge),
	}

	local hurryAt = if moment == "Hurry" then start + HURRY_AFTER else math.huge
	local connection = RunService.Heartbeat:Connect(function()
		local now = UiClock.Now()
		state.ReceiptNow(now)
		if now < hurryAt then return end
		hurryAt = math.huge
		state.ReceiptPlan(Receipts.Hurry(state.ReceiptPlan(), now))
	end)
	vide.cleanup(function()
		connection:Disconnect()
	end)

	local root = create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromOffset(DESIGN.X, DESIGN.Y),
		BackgroundTransparency = 1,
		create("UIScale")({ Scale = if scale > 0 then scale else 1 }),
		Receipt.Build(state :: any, receipt, {
			Press = function() end,
			Continue = function() end,
			Equip = function() end,
		}),
	})
	if isOffline then swapImages(root) end

	return root
end

local CONTROLS = {
	Offer = UILabs.Ordered(UILabs.Choose(OFFER_LABELS, 3), 1),
	Moment = UILabs.Ordered(UILabs.Choose(MOMENTS, 1), 2),
	Offline = UILabs.Ordered(UILabs.Boolean(false), 3),
	-- The Shark Launcher's look (Parts.SHARK).
	Shark = UILabs.Ordered(UILabs.Choose({ "Deep", "Surface", "Jaws" }, 1), 4),
}

return {
	summary = "The shop's Robux receipt: the card drops, its lines print, AWESOME! comes in.",
	controls = CONTROLS,

	render = function(props)
		local values: { [string]: any } = table.clone(props.controls)
		local unmount: (() -> ())? = nil

		local frame = Instance.new("Frame")
		frame.Name = "ReceiptBench"
		frame.BackgroundColor3 = BACKGROUND
		frame.ClipsDescendants = true
		frame.Size = UDim2.fromScale(1, 1)
		frame.Parent = props.target

		local function build()
			if unmount then unmount() end
			-- The mount frees the state, not the instances.
			frame:ClearAllChildren()
			unmount = vide.mount(function()
				if values.Offline then swapShark() end
				return bench(frame, values.Offer, values.Moment, values.Offline, values.Shark)
			end, frame)
		end
		build()

		local unsubscribe = props.subscribe(function(nextValues)
			values = table.clone(nextValues)
			build()
		end)

		return function()
			unsubscribe()
			if unmount then unmount() end
			frame:Destroy()
		end
	end,
}
