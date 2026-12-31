-- The BLACK MARKET screen with a scripted state, for rur to render:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/BlackMarket.story.luau --viewport 1920x1080 --scale 1 --background 26,24,34 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (open and settled: the third cocoon owned, the fourth picked, shards for some), Poor (no shards), Own
-- (the six are this player's restock, no RESTOCK slab), Refused (a BUY refused at 0.4 s: the shake), Sale (the first
-- cocoon sold at 0.4 s: the cards stand aside, OWNED falls), Restock (six new at 0.4 s, dealt again), Last (the last
-- minute's red clock), All (the ALL page in the cave), Away (the same from a weapon's slab, no tabs, the fourth picked), AwayLast (from a weapon's in the last row: the page opens scrolled to it),
-- Switch (ALL picked at 0.4 s), Robux (the second bought for Robux at 0.4 s: OWNED falls), Rares (every Rare owned: its
-- row in the odds says so), Open (opened at 0.2 s), Close (shut at 0.6 s), for `rur-native sequence`. It writes the
-- controller's sources on BlackMarketController's timings. The lair behind the screen is the game's world, not drawn
-- here. The group-owned images 403 offline, so they are swapped for the local PNGs they were made from.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BlackMarketCore = require(ReplicatedStorage.GlobalShared.Core.BlackMarketCore)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.BlackMarketController.Screen)
local ShowTiming = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.BlackMarketController.Timing)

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
	[Icons.Pictures.WeaponBoomboxEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures20.png",
	[Icons.Pictures.WeaponFireballEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures21.png",
	[Icons.Pictures.WeaponLaserCannonEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures22.png",
	[Icons.Pictures.WeaponRocketLauncherEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures23.png",
	[Icons.Pictures.WeaponUziEven.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.Pictures.WeaponEyeBookEvenWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures26.png",
	[Icons.Pictures.WeaponRevolverEvenWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures27.png",
	["rbxassetid://125570642499933"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/spider/web.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
-- The gloss faces' atlas pages are group-owned and 403 offline: without their files every baked card, plate and slab
-- drew nothing but its glow.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
-- Every rendered picture page by its number (each shard type's picture is on a late one).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
-- A half hour whose six hold a spread of rarities.
local WINDOW = 985003
local EVENT_AT = 0.4

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then return end
		local image = instance :: ImageLabel
		local path = SWAPS[image.Image]
		if path then image.Image = path end
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Poor",
			"Own",
			"Refused",
			"Sale",
			"Restock",
			"Last",
			"Open",
			"Close",
			"All",
			"Away",
			"AwayLast",
			"Switch",
			"Robux",
			"Rares",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		local isAway = moment == "Away" or moment == "AwayLast"
		local isAll = moment == "All" or isAway or moment == "Robux"
		local stock = BlackMarketCore.Stock(WINDOW)
		local levels = { [stock[3].Id] = 1 }
		-- One of the weapons sold only here owned, on the ALL page.
		if isAll then levels[BlackMarketCore.Exclusive[2].Id] = 1 end
		if moment == "Rares" then
			for _, gun in BlackMarketCore.Pool do
				if gun.Rarity == "Rare" then levels[gun.Id] = 1 end
			end
		end
		-- Shards for the first, second and fourth cocoons; the rest fall short.
		local energy = {}
		if moment ~= "Poor" then
			for index, gun in stock do
				for _, cost in BlackMarketCore.PriceOf(gun) or {} do
					local share = if index == 5 or index == 6 then 0.4 else 1.3
					energy[cost.Shard.Id] = math.max(energy[cost.Shard.Id] or 0, math.floor(cost.Amount * share))
				end
			end
		end
		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			IsOpen = source(moment ~= "Open"),
			ToggledAt = source(-math.huge),
			Stock = source(stock),
			DealtAt = source(-math.huge),
			LeftAt = source(-math.huge),
			Levels = source(levels),
			Energy = source(energy),
			Picked = source(4),
			Pending = source(0),
			SoldGun = source(0),
			SoldAt = source(-math.huge),
			Refused = source(0),
			RefusedAt = source(-math.huge),
			SecondsLeft = source(if moment == "Last" then 41 else 754),
			MythicIn = source(6),
			LegendaryIn = source(1),
			CanRestock = source(moment ~= "Own"),
			IsOwnStock = source(moment == "Own"),
			Tab = source(if isAll then 2 else 1),
			TabAt = source(-math.huge),
			IsAway = source(isAway),
			Focus = source(
				if moment == "Away"
					then BlackMarketCore.Exclusive[4].Id
					elseif moment == "AwayLast" then BlackMarketCore.Exclusive[#BlackMarketCore.Exclusive - 2].Id
					else 0
			),
			RobuxGun = source(0),
			RobuxAt = source(-math.huge),
		}

		if moment == "Open" or moment == "Close" then
			local isOpening = moment == "Open"
			task.delay(if isOpening then 0.2 else 0.6, function()
				vide.batch(function()
					state.IsOpen(isOpening)
					state.ToggledAt(os.clock())
				end)
			end)
		elseif moment == "Refused" then
			task.delay(EVENT_AT, function()
				state.Refused(5)
				state.RefusedAt(os.clock())
			end)
		elseif moment == "Sale" then
			task.delay(EVENT_AT, function()
				-- As the server's answer writes it: the shards gone, the weapon held, the sale's show started.
				local gun = stock[1]
				local left = table.clone(state.Energy())
				for _, cost in BlackMarketCore.PriceOf(gun) or {} do
					left[cost.Shard.Id] = (left[cost.Shard.Id] or 0) - cost.Amount
				end
				local held = table.clone(state.Levels())
				held[gun.Id] = 1
				vide.batch(function()
					state.Energy(left)
					state.Levels(held)
					state.SoldGun(gun.Id)
					state.SoldAt(os.clock())
				end)
			end)
		elseif moment == "Switch" then
			task.delay(EVENT_AT, function()
				vide.batch(function()
					state.Tab(2)
					state.TabAt(os.clock())
				end)
			end)
		elseif moment == "Robux" then
			task.delay(EVENT_AT, function()
				local gun = BlackMarketCore.Exclusive[2]
				local held = table.clone(state.Levels())
				held[gun.Id] = 1
				vide.batch(function()
					state.Levels(held)
					state.RobuxGun(gun.Id)
					state.RobuxAt(os.clock())
				end)
			end)
		elseif moment == "Restock" then
			-- As the game has it: the old cards leave as her cocoons go up, the new are dealt as hers come down.
			task.delay(EVENT_AT, function()
				state.LeftAt(os.clock() + ShowTiming.REEL_AT)
			end)
			task.delay(EVENT_AT + ShowTiming.DEALT, function()
				vide.batch(function()
					state.Stock(BlackMarketCore.Stock(WINDOW + 1))
					state.DealtAt(os.clock())
					state.IsOwnStock(true)
					state.CanRestock(false)
				end)
			end)
		end

		local connection = RunService.Heartbeat:Connect(function()
			state.Now(os.clock())
		end)
		vide.cleanup(function()
			connection:Disconnect()
		end)

		local children = Screen.Build(state, {
			Close = function() end,
			Pick = function(index: number)
				state.Picked(index)
			end,
			Buy = function() end,
			Leave = function(index: number)
				if state.Picked() == index then state.Picked(0) end
			end,
			Restock = function() end,
			PickTab = function(index: number)
				vide.batch(function()
					state.Tab(index)
					state.TabAt(os.clock())
				end)
			end,
			BuyRobux = function() end,
			GiftRobux = function() end,
		})
		local root = create("Frame")({
			Name = "BlackMarket",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			children,
		})
		swapImages(root)
		return root
	end,
}
