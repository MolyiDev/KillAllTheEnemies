-- The lobby's shop with a fixed state, for rur to render beside the designer's Robux Shop render
-- (Assets/ui/UIMatt/renders/03_Robux_Shop.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Shop.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (the top of the scroll), Enter (opening 0.2 s in), Bundles / Gems / Passes (opened on that section, as
-- the game opens it), Granted (the class bundle bought 0.4 s in: the cheer and OWNED), Owned (it
-- held),
-- Gift (the gift list up over the shop), Restricted (Passes with paid random items restricted), Leave (shutting from
-- 0.2 s: render at --time 0.3 for 0.1 s into it), Mega (the biggest Gem pack), Bottom (the end of the scroll), Page1 to
-- Page7 (the hero on that page, scrolled to it), Live (Page1 as players have it: no bundle whose pass is not made), Turn (the hero turning to it 0.2 s in: film it with
-- `rur-native sequence`), Pick (BUNDLES's tab pressed 0.2 s in: the slab's glide, the glyph's hop, the light down its section's rule; the scroll's
-- glide is the controller's and is not played here), Spin (the Extra Daily Spin's and Double Luck's row). The
-- group-owned images 403 offline, so they are swapped for the local PNGs they were made from. The gun models live in the places, so their
-- pictures come out empty here: judge them in a playtest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
-- The shop's stage loads enemyImpacts, which waits for the place's effect templates; Rojo does not serve them, so
-- offline a stand-in folder lets the requires below finish (the effects draw nothing here).
if not ReplicatedStorage:FindFirstChild("Effects") then
	local effects = Instance.new("Folder")
	effects.Name = "Effects"
	effects.Parent = ReplicatedStorage
end
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Screen)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Parts)
local Backdrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Backdrop)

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
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
-- Every rendered picture page by its number (pages listed above by hand went stale as pages were added), and the gloss
-- faces' baked pages, without which every baked card, plate and slab draws as its glow alone.
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
for page, image in require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks).Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
local MOMENT_AT = 0.2
-- The bench's backdrops, not uploaded yet (Assets/ui/shop/backdrops/make.py).
local BACKDROPS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/shop/backdrops/"
local BACKDROP_FILES = {
	Glow = "glow_soft.png",
	Rays = "rays.png",
	Sight = "sight.png",
	Bolted = "tex_bolted.png",
	Bricks = "tex_bricks.png",
	Tread = "tex_tread.png",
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
	SeaCaustics = "sea_caustics.png",
	SeaShafts = "sea_shafts.png",
	SeaWaves = "sea_waves.png",
	SeaSilhouette = "sea_silhouette.png",
	SeaTeeth = "sea_teeth.png",
}
for key, file in BACKDROP_FILES do
	Backdrop.IMAGES[key] = BACKDROPS .. file
end

-- The guns' and the equipment's meshes and maps are the group's, which offline delivery refuses: each MeshPart is
-- swapped for a Part with a SpecialMesh reading the local copies (Assets/models/Guns/meshes, Assets/models/Equipment/
-- meshes, the BlockyPack's exports), so the gun pictures and the hero's 3D scenes draw here. The renderer also needs
-- ROR_ROBLOX_CONTENT set for its 3D viewports, or a plain part fails the whole scene.
local MODELS = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/"
local GUN_MAPS = {
	["100036537405007"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Ak47/color.png",
	["123122571772995"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/AutoShotgun/color.png",
	["118287382277454"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/AutoShotgun/123122571772995.png",
	["79352291224943"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Boombox/color.png",
	["77132177126499"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Boombox/79352291224943.png",
	["82417911516670"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DiceCup/color.png",
	["109722023054069"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/DiceCup/82417911516670.png",
	["77315466553164"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DoubleAxe/color.png",
	["90086182657929"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/DoubleAxe/77315466553164.png",
	["108285453674022"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/DoubleBarrel/color.png",
	["109360408598305"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Dragunov/color.png",
	["88845710480669"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/ElectricGuitar/color.png",
	["104695587031404"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/ElectricGuitar/88845710480669.png",
	["129402492315711"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/EyeBook/color.png",
	["84155453037912"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Fireball/color.png",
	["123713033319783"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Fireball/84155453037912.png",
	["122200788575353"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Glock19/color.png",
	["121005174255654"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/GrenadeLauncher/color.png",
	["138221577822876"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/GrenadeLauncher/121005174255654.png",
	["89575622716420"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/HandCrossbow/color.png",
	["135199187894790"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/HandCrossbow/89575622716420.png",
	["118413824462244"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/LaserCannon/color.png",
	["74764439522671"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/LaserCannon/118413824462244.png",
	["103772031026569"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/LightningStaff/color.png",
	["91238016603514"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/LightningStaff/103772031026569.png",
	["84528452383930"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M107/color.png",
	["97882098715787"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M16/color.png",
	["133912397940449"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/M249/color.png",
	["112341633689368"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/M249/133912397940449.png",
	["72931981318498"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Guns/meshes/72931981318498.png",
	["107605531020006"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/PoisonFlask/color.png",
	["89025857794578"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/PoisonFlask/107605531020006.png",
	["135043427823637"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Revolver/color.png",
	["125342013851444"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/RocketLauncher/color.png",
	["94039838974705"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Scar/color.png",
	["111427357403165"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Spas12/color.png",
	["127440308453564"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Spatula/color.png",
	["90643578004913"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/Spatula/127440308453564.png",
	["123853532110115"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Ump45/color.png",
	["128290269736946"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Uzi/color.png",
	["80436560515607"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/Whip/color.png",
	["138614586414316"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SharkLauncher/color.png",
	["72671176072449"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SharkLauncher/color_black.png",
	["72379037451519"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SwimShark/color.png",
	["76448960973890"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SwimShark/color_black.png",
}

local function swapMeshes(folder: Instance, meshRoot: string, mapOf: (string) -> string)
	for _, handle in folder:GetDescendants() do
		if not handle:IsA("MeshPart") then continue end
		local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
		local stand = Instance.new("Part")
		stand.Name = handle.Name
		stand.Size = handle.Size
		stand.CFrame = handle.CFrame
		stand.CanCollide = false
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.FileMesh
		mesh.MeshId = meshRoot .. string.match(handle.MeshId, "%d+")
		local map = if surface then surface.ColorMapContent.Uri else handle.TextureID
		mesh.TextureId = if map and map ~= "" then mapOf(string.match(map, "%d+")) else ""
		mesh.Parent = stand
		for _, child in handle:GetChildren() do
			if not child:IsA("SurfaceAppearance") then child.Parent = stand end
		end
		stand.Parent = handle.Parent
		local model = handle.Parent
		if model:IsA("Model") and model.PrimaryPart == nil then model.PrimaryPart = stand end
		handle:Destroy()
	end
end
swapMeshes(ReplicatedStorage.Models.Guns, MODELS .. "Guns/meshes/", function(id)
	return GUN_MAPS[id] or ""
end)
swapMeshes(ReplicatedStorage.Models.Equipment, MODELS .. "Equipment/meshes/", function(id)
	return MODELS .. "Equipment/meshes/" .. id .. ".png"
end)
-- The section each moment opens on, and a scroll past it for the moments about the class bundle.
local SECTIONS =
	{ Bundles = "Bundles", Gems = "Gems", Passes = "Passes", Restricted = "Passes", Mega = "Gems", Snacks = "Snacks" }
-- The hero's page each moment opens on.
local PAGES =
	{ Page1 = 1, Page2 = 2, Page3 = 3, Page4 = 4, Page5 = 5, Page6 = 6, Page7 = 7, Live = 1, Turn = 2, Granted = 1 }
-- The hero pages under the Shark Launcher's card.
local SCROLLS = { Mega = 1500, Bottom = 99999, Spin = 3560, Turn = 465 }
for page = 1, 7 do
	SCROLLS[`Page{page}`] = 465
end
SCROLLS.Live = 465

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

local function noop() end

-- Friends of every kind, more than the list's window holds.
local FRIENDS = {}
for index, where in { "Lobby", "Match", "Online", "Offline", "Offline", "Offline", "Offline", "Offline" } do
	FRIENDS[index] = { UserId = 10 + index, Name = `Friend{index}`, DisplayName = `BestFriend{index}`, Where = where }
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Enter",
			"Bundles",
			"Gems",
			"Passes",
			"Granted",
			"Owned",
			"Gift",
			"GiftAnswers",
			"GiftFriends",
			"Restricted",
			"Leave",
			"Mega",
			"Bottom",
			"Page1",
			"Page2",
			"Page3",
			"Page4",
			"Page5",
			"Page6",
			"Page7",
			"Live",
			"Turn",
			"Pick",
			"Spin",
			"Snacks",
		},
		-- The bench (Parts.Looks): the shipped look first in each.
		Art = {
			"Themes",
			"Showcase",
			"Bolted",
			"Rays",
			"BoltedRays",
			"Tread",
			"Bricks",
			"Sparkle",
		},
		Hero = { "Show", "Film", "Picture", "Pose", "Turntable", "Move" },
		-- The Shark Launcher's card (Parts.SHARK).
		Shark = { "Deep", "Surface", "Jaws" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		Parts.Looks.Art = props.controls.Art()
		Parts.Looks.Hero = props.controls.Hero()
		Parts.Looks.Shark = props.controls.Shark()
		-- A bundle not made on Roblox yet is shown on the bench anyway.
		Parts.Looks.Unmade = moment ~= "Live"
		Parts.FillHero()
		local at = os.clock() + MOMENT_AT
		local owned = {}
		if moment == "Owned" then
			owned = { Vip = true, DoubleGems = true, StarterPack = true, MinotaurBundle = true }
		end

		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			IsOpen = source(moment ~= "Leave"),
			-- Long ago, never -math.huge: the screen takes that for no open yet, and skips the scroll to its section.
			ToggledAt = source(if moment == "Enter" or moment == "Leave" then at else at - 60),
			Owned = source(owned),
			StarterEndsAt = source(0),
			IsStarterOver = source(false),
			IsRestricted = source(moment == "Restricted"),
			Page = source(PAGES[moment] or 1),
			PagePrev = source(1),
			PageStep = source(1),
			PageAt = source(if moment == "Turn" then at else -math.huge),
			PageShown = source(if moment == "Turn" then 0 else 2.4),
			IsHeroHeld = source(false),
			Section = source(SECTIONS[moment] or "Featured"),
			SectionAt = source(-math.huge),
			PressedAt = source({}),
			GrantedAt = source({}),
			RefusedAt = source({}),
			GiftOffer = source(
				if string.sub(moment, 1, 4) == "Gift"
					then (if moment == "GiftFriends" then "ExtraSpin" else "GemsLarge")
					else nil
			),
			GiftToggledAt = source(if string.sub(moment, 1, 4) == "Gift" then at else -math.huge),
			GiftPlayers = source(if moment == "GiftFriends"
				then {}
				else {
					{ UserId = 1, Name = "Roblox", DisplayName = "Roblox", Where = "Here" },
					{ UserId = 156, Name = "builderman", DisplayName = "Builderman", Where = "Here" },
					{ UserId = 261, Name = "Shedletsky", DisplayName = "Shedletsky", Where = "Here" },
					-- Enough rows to overflow the list, for its scrollbar.
					{ UserId = 2, Name = "John", DisplayName = "John", Where = "Here" },
					{ UserId = 3, Name = "Jane", DisplayName = "Jane", Where = "Here" },
					{ UserId = 4, Name = "Bob", DisplayName = "Bob", Where = "Here" },
					{ UserId = 5, Name = "Alice", DisplayName = "Alice", Where = "Here" },
				}),
			GiftFriends = source(FRIENDS),
			GiftPick = source(if moment == "GiftAnswers" then 1 else 0),
			GiftAnswers = source(if moment == "GiftAnswers"
				then {
					[156] = { Result = 1, At = -math.huge },
					[261] = { Result = 5, At = -math.huge },
					[11] = { Result = 4, At = -math.huge },
					[12] = { Result = 3, At = -math.huge },
				}
				else {}),
			Message = source(if moment == "Granted" then "GIFT SENT TO BUILDERMAN!" else ""),
			MessageColor = source(Theme.Palette.Green),
			MessageAt = source(if moment == "Granted" then at else -math.huge),
			TitleClock = source(os.clock()),
			IsTitleMoving = source(true),
		}

		local grantAt = if moment == "Granted" then os.clock() + 0.4 else math.huge
		local pickAt = if moment == "Pick" then at else math.huge
		RunService.Heartbeat:Connect(function()
			state.Now(os.clock())
			state.TitleClock(os.clock())
			if os.clock() >= pickAt then
				pickAt = math.huge
				state.SectionAt(os.clock())
				state.Section("Bundles")
			end
			if os.clock() < grantAt then return end
			grantAt = math.huge
			state.Owned({ MinotaurBundle = true })
			state.GrantedAt({ MinotaurBundle = os.clock() })
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Screen.Build(state, {
				Close = noop,
				PickSection = noop,
				TurnPage = noop,
				PickPage = noop,
				Buy = noop,
				OpenGift = noop,
				CloseGift = noop,
				SendGift = noop,
				-- Once the canvas has its size, as the controller holds it there.
				MarkScroll = function(frame: ScrollingFrame, _, startY: number)
					task.delay(0.1, function()
						frame.CanvasPosition = Vector2.new(0, SCROLLS[moment] or startY)
					end)
				end,
				Stir = noop,
			}),
		})
		swapImages(root)
		return root
	end,
}
