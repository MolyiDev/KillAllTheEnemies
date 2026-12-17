-- The lobby's weapons screen with a fixed state, for rur to render beside the designer's Weapons Shop render
-- (Assets/ui/UIMatt/renders/02_Weapons_Shop.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Weapons.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (everything landed: tier 1, the Revolver picked and held, 48,250 Gems), Enter (the screen opening
-- 0.2 s in), Buy (the Freeze Pistol bought 0.2 s in: the Gems fly into the stage, then it unlocks and crosses into
-- OWNED), Upgrade (the Revolver raised to level 2), Spam (raised to 2, 3 and 4, pressed 0.15 s apart), Tier (tier 3 picked 0.2 s in), Refused (a purchase he cannot
-- pay for), Show / Hide (the Revolver put on the back / taken off 0.2 s in), Close (the screen shut 1.7 s in, once
-- everything has landed), Skin / SkinOwned (tier 4, the Minigun with its Stylized skin on show, not owned /
-- owned and not yet held), Help (the ? open on the gun picked, the Lightning Staff by Default),
-- ShardsRest (the Eye Book at level 4, whose next level asks for shards), Shards (its levels 4, 5 and 6 pressed 0.9 s
-- apart, from level 3), ShardsShort / GemsShort (a press 0.2 s in with too few of one shard / too few Gems), Max (the
-- top level), for `rur-native sequence`. The group-owned images 403 offline, so they are swapped for the local PNGs
-- they were made from. The guns' meshes are private and rur cannot be pointed at local copies of them, so the gun
-- pictures come out empty here: judge them in a playtest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local armoury = require(StarterPlayer.StarterPlayerScripts.Client.Utils.armoury)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.WeaponsController.Screen)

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
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
local MOMENT_AT = 0.2
local GEMS = 48250
local FLIGHT = Screen.FLIGHT_SECONDS
local CLOSE_AT = 1.7

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not instance:IsA("ImageLabel") and not instance:IsA("ImageButton") then return end
		local function change()
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
		change()
		-- A picture that changes while the story runs (the crown at the top level).
		instance:GetPropertyChangedSignal("Image"):Connect(change)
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
		Moment = {
			"Rest",
			"Enter",
			"Buy",
			"Upgrade",
			"Spam",
			"Tier",
			"Refused",
			"Show",
			"Hide",
			"Close",
			"Skin",
			"SkinOwned",
			"Help",
			"ShardsRest",
			"Shards",
			"ShardsShort",
			"GemsShort",
			"Max",
		},
		-- The art behind the gun (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
		-- On Rest and the shards' moments: the gun picked (EWeaponsIds's key), on its own tier; Moment's own gun when Default.
		Gun = {
			"Default",
			"Glock19",
			"Uzi",
			"Ump45",
			"Spas12",
			"DoubleBarrel",
			"Ak47",
			"Dragunov",
			"M107",
			"M249",
			"Spatula",
			"EyeBook",
			"PoisonFlask",
			"LightningStaff",
			"RocketLauncher",
			"Fireball",
			"FlareGun",
			"DoubleAxe",
		},
		-- Whether the player is a Roblox Plus member: the Flare Gun's slab reads CLAIM FREE, else GET ROBLOX PLUS.
		Plus = { "No", "Member" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		local isHelp = moment == "Help"
		local gunId = if (moment == "Rest" or isHelp) and props.controls.Gun() ~= "Default"
			then EWeaponsIds[props.controls.Gun()]
			elseif isHelp then EWeaponsIds.LightningStaff
			else nil
		Showcase.Looks.Weapons = if look == "Game" then Showcase.GAME_LOOKS.Weapons else look
		-- No world here: the gun stands in its viewport on the stage.
		armoury.IsUsed = false
		local at = os.clock() + MOMENT_AT
		local levels = {
			[EWeaponsIds.Glock19] = 2,
			[EWeaponsIds.Revolver] = 1,
			[EWeaponsIds.M16] = 1,
			[EWeaponsIds.DoubleBarrel] = 1,
			[EWeaponsIds.StarterSmg] = 1,
		}
		local equipped = { EWeaponsIds.Revolver, EWeaponsIds.DoubleBarrel, EWeaponsIds.M16, EWeaponsIds.StarterSmg }
		-- The Minigun's skin on show: locked (Skin), or owned with the gun held in its own look (SkinOwned).
		local isSkin = moment == "Skin" or moment == "SkinOwned"
		local isBuy = moment == "Buy"
		local isShards = table.find({ "ShardsRest", "Shards", "ShardsShort", "GemsShort", "Max" }, moment) ~= nil
		local isUpgrade = moment == "Upgrade" or moment == "Spam" or moment == "Shards"
		-- The gun raised, and the level it starts at.
		local raisedId = if not isShards
			then EWeaponsIds.Revolver
			elseif props.controls.Gun() ~= "Default" then EWeaponsIds[props.controls.Gun()]
			else EWeaponsIds.EyeBook
		local from = if moment == "Max" then 6 elseif moment == "Shards" then 3 elseif isShards then 4 else 1
		levels[raisedId] = from
		-- The moments each level's answer comes and its Gems set off.
		local paid = if moment == "Spam"
			then { at, at + 0.15, at + 0.3 }
			elseif moment == "Shards" then { at, at + 0.9, at + 1.8 }
			elseif isUpgrade then { at }
			else {}
		local isShow = moment == "Show"
		local isHide = moment == "Hide"
		local isClosing = moment == "Close"
		local closeAt = at - MOMENT_AT + CLOSE_AT

		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			StageClock = source(os.clock()),
			IsOpen = source(true),
			ToggledAt = source(if moment == "Enter" then at else -math.huge),
			Tier = source(
				if gunId
					then DataCore.Weapons.ById[gunId].Tier
					elseif moment == "Tier" then 3
					elseif isShards then DataCore.Weapons.ById[raisedId].Tier
					elseif isSkin then 4
					else 1
			),
			TierAt = source(if moment == "Tier" then at else -math.huge),
			Selected = source(
				if gunId
					then gunId
					elseif isBuy or moment == "Refused" then EWeaponsIds.Uzi
					elseif isSkin then EWeaponsIds.StarterSmg
					elseif isShards then raisedId
					else EWeaponsIds.Revolver
			),
			-- A tier picked picks its gun, as the game's PickTier does.
			SelectedAt = source(if moment == "Tier" then at else -math.huge),
			Look = source(if isSkin then 1 else 0),
			LookAt = source(-math.huge),
			Looks = source({}),
			OwnedLooks = source(if moment == "SkinOwned" then { [EWeaponsIds.StarterSmg] = 1 } else {}),
			Levels = source(levels),
			Equipped = source(equipped),
			Shown = source(if isHide then EWeaponsIds.Revolver else 0),
			ShownAt = source(-math.huge),
			ShownFor = source(0),
			Gems = source(if moment == "GemsShort" then 8230 else GEMS),
			Energy = source({
				[EShardsIds.Basic] = 1246,
				[EShardsIds.Fast] = 21,
				[EShardsIds.Explosive] = 888,
				[EShardsIds.Heavy] = 48,
				[EShardsIds.Armored] = 148,
				[EShardsIds.Magic] = if moment == "ShardsShort" then 23 else 162,
			}),
			IsPlusMember = source(props.controls.Plus() == "Member"),
			Pending = source(nil),
			BoughtGun = source(if isBuy then EWeaponsIds.Uzi else 0),
			BoughtAt = source(if isBuy then at + FLIGHT else -math.huge),
			UpgradeAsks = source({}),
			UpgradeFlights = source({}),
			UpgradedGun = source(if isUpgrade then raisedId else 0),
			UpgradedAt = source(if isUpgrade then paid[#paid] + FLIGHT else -math.huge),
			PaidAt = source(if isBuy then at else -math.huge),
			PaidFor = source("Buy"),
			-- Where the HUD's Gems glyph docks on a 1080 screen.
			GemsFrom = source(Vector2.new(1627, 44)),
			EquippedAt = source(if isBuy then at + FLIGHT else -math.huge),
			RefusedAt = source(
				if moment == "Refused" or moment == "ShardsShort" or moment == "GemsShort" then at else -math.huge
			),
			LockedAt = source(-math.huge),
			IsHelpOpen = source(isHelp),
		}

		-- What the controller does as the Gems land: the purchase or the level shows.
		local held = nil
		if isBuy then
			held = table.clone(levels)
			held[EWeaponsIds.Uzi] = 1
		end
		local heldEquipped = table.clone(equipped)
		if isBuy then heldEquipped[1] = EWeaponsIds.Uzi end

		-- The answer to SHOW or HIDE, written on the frame it comes, as the controller writes it.
		local isAnswerDue = isShow or isHide
		local answered = 0
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			state.StageClock(now)
			if isAnswerDue and now >= at then
				isAnswerDue = false
				vide.batch(function()
					state.Shown(if isShow then EWeaponsIds.Revolver else 0)
					state.ShownFor(EWeaponsIds.Revolver)
					state.ShownAt(now)
				end)
			end
			if isClosing and now >= closeAt then
				isClosing = false
				vide.batch(function()
					state.IsOpen(false)
					state.ToggledAt(now)
				end)
			end
			-- Each level's answer, taken at once as the controller takes it: its star lights as its Gems land.
			if answered < #paid and now >= paid[answered + 1] then
				answered += 1
				local raised = table.clone(state.Levels())
				raised[raisedId] = from + answered
				local flights = {}
				for index = 1, answered do
					flights[from + index - 1] = paid[index]
				end
				-- Its shards are gone with the answer, as the server's write takes them.
				local gun = DataCore.Weapons.ById[raisedId]
				local energy = table.clone(state.Energy())
				for _, cost in LoadoutCore.UpgradeShards(gun, from + answered - 1) or {} do
					energy[cost.Shard.Id] -= cost.Amount
				end
				vide.batch(function()
					state.Levels(raised)
					state.Energy(energy)
					state.Gems(state.Gems() - LoadoutCore.UpgradeCost(gun, from + answered - 1))
					state.UpgradeFlights({ [raisedId] = flights })
				end)
			end
			if held and now >= at + FLIGHT then
				state.Levels(held)
				state.Equipped(heldEquipped)
				held = nil
			end
		end)

		-- Centred, as WeaponsController mounts it, so a wider render shows the side panels spread (pageSpread).
		local root = create("Frame")({
			Name = "Root",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Screen.Build(state, {
				Close = noop,
				PickTier = noop,
				Select = noop,
				PickLook = noop,
				Get = noop,
				Upgrade = noop,
				Equip = noop,
				Show = noop,
				ToggleHelp = noop,
				Try = noop,
				Stir = noop,
			}),
		})
		swapImages(root)
		return root
	end,
}
