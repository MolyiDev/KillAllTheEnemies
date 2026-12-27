-- The offer card over another screen (ShopController/Popup) with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Offer.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Plus"}' --dir <out>
-- Moment: Minotaur / Lich / Gargoyle / Mandrake / Witch (a class bundle's card, landed), Starter (the Starter Pack's), Plus (the Flare Gun's Plus
-- card to a player who is no member), Member (to one who is), Joined (no member, becoming one 0.4 s in: the cheer and
-- the button turning), Prompting (GET PLUS pressed: Roblox's prompt up over it), Enter (the Plus card opening 0.2 s in),
-- Leave (shutting 0.2 s in), Gift (the gift list over the Minotaur's card), Colors (the COLORS pass's card, as the
-- painting's unlock opens it), Shark (the Shark Launcher's card, landed) and SharkEnter (it opening 0.2 s in); the free
-- trial's: TryAsk (TRY pressed on COLORS: its question coming forward 0.2 s in) and Trying (COLORS being tried, 23
-- hours left); the lobby's trial question (TrialsController): TrialEnded (once it has ended, coming forward 0.2 s in).
-- The group-owned images and meshes are
-- swapped for the local files they were made from, as the shop's story does.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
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
local Popup = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Popup)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Parts)
local Backdrop = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.ShopController.Backdrop)
local TrialQuestion = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TrialsController.Question)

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
	["89804734248401"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/FlareGun/color.png",
	["120856208201326"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/FlareGun/89804734248401.png",
	["138614586414316"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SharkLauncher/color.png",
	["72671176072449"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SharkLauncher/color_black.png",
	["72379037451519"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SwimShark/color.png",
	["76448960973890"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/SwimShark/color_black.png",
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
	["118799712711918"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/GunSources/BlockyPack/out/MultiPistol/color.png",
	["92998236747442"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/margins/MultiPistol/118799712711918.png",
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

local KEYS = {
	Minotaur = "MinotaurBundle",
	Lich = "LichBundle",
	Gargoyle = "GargoyleBundle",
	Mandrake = "BogMonsterBundle",
	Witch = "WitchBundle",
	Starter = "StarterPack",
	Gift = "MinotaurBundle",
	GiftAnswers = "MinotaurBundle",
	Colors = "Colors",
	Shark = "SharkLauncher",
	SharkEnter = "SharkLauncher",
	TryAsk = "Colors",
	Trying = "Colors",
	TrialEnded = "Colors",
}

-- What each trial moment has taken (Shop.Trials' view), off the server's clock.
local function trialsOf(moment: string): { [string]: any }
	local serverNow = Workspace:GetServerTimeNow()
	if moment == "Trying" then
		return { Colors = { State = 0, EndsAt = serverNow + 23 * 3600 + 12 * 60, IsAsked = false } }
	end
	return {}
end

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
			"Plus",
			"Member",
			"Joined",
			"Prompting",
			"Enter",
			"Leave",
			"Minotaur",
			"Lich",
			"Gargoyle",
			"Mandrake",
			"Witch",
			"Starter",
			"Gift",
			"GiftAnswers",
			"Colors",
			"Shark",
			"SharkEnter",
			"TryAsk",
			"Trying",
			"TrialEnded",
		},
		-- The Shark Launcher's card (Parts.SHARK).
		Shark = { "Deep", "Surface", "Jaws" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		Parts.Looks.Shark = props.controls.Shark()
		Parts.Looks.Unmade = true
		Parts.FillHero()
		local now = os.clock()
		local at = now + MOMENT_AT
		local key = KEYS[moment] or Popup.PlusKey(EWeaponsIds.FlareGun)
		local isLeaving = moment == "Leave"
		local openedAt = if moment == "Enter" or moment == "SharkEnter"
			then at
			elseif isLeaving then now - 3
			else now - 3

		local state = {
			Scale = source(1),
			Now = source(now),
			IsOpen = source(false),
			ToggledAt = source(-math.huge),
			Owned = source({}),
			StarterEndsAt = source(0),
			IsStarterOver = source(false),
			IsRestricted = source(false),
			Page = source(1),
			PagePrev = source(1),
			PageStep = source(1),
			PageAt = source(-math.huge),
			PageShown = source(0),
			IsHeroHeld = source(false),
			Section = source("Featured"),
			SectionAt = source(-math.huge),
			PressedAt = source(if moment == "Prompting" then { [Parts.PLUS] = now - 1 } else {}),
			GrantedAt = source({}),
			RefusedAt = source({}),
			IsPrompting = source(moment == "Prompting"),
			PromptToggledAt = source(-math.huge),
			GiftOffer = source(if moment == "Gift" or moment == "GiftAnswers" then "MinotaurBundle" else nil),
			GiftToggledAt = source(if moment == "Gift" or moment == "GiftAnswers" then at else -math.huge),
			GiftPlayers = source({
				{ UserId = 1, Name = "Roblox", DisplayName = "Roblox", Where = "Here" },
				{ UserId = 156, Name = "builderman", DisplayName = "Builderman", Where = "Here" },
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
			Message = source(""),
			MessageColor = source(Theme.Palette.Green),
			MessageAt = source(-math.huge),
			Popup = source(if moment == "TrialEnded" then nil else key),
			IsPopupUp = source(moment ~= "TrialEnded"),
			PopupAt = source(openedAt),
			PopupOpenedAt = source(openedAt),
			PopupClock = source(now),
			TitleClock = source(now),
			IsTitleMoving = source(true),
			IsPlusMember = source(moment == "Member"),
			Trials = source(trialsOf(moment)),
			TrialsOpen = source({ Colors = true }),
			TrialsDeclined = source({}),
			TryOffer = source(if moment == "TryAsk" then key else nil),
			IsTryUp = source(moment == "TryAsk"),
			TryToggledAt = source(if moment == "TryAsk" then at else -math.huge),
		}

		local joinAt = if moment == "Joined" then now + 0.4 else math.huge
		local leaveAt = if isLeaving then at else math.huge
		RunService.Heartbeat:Connect(function()
			local clock = os.clock()
			state.Now(clock)
			state.PopupClock(clock)
			state.TitleClock(clock)
			if clock >= leaveAt then
				leaveAt = math.huge
				state.IsPopupUp(false)
				state.PopupAt(clock)
			end
			if clock < joinAt then return end
			joinAt = math.huge
			state.IsPlusMember(true)
			state.GrantedAt({ [Parts.PLUS] = clock })
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Popup.Build(state, {
				Close = noop,
				PickSection = noop,
				TurnPage = noop,
				PickPage = noop,
				Buy = noop,
				OpenGift = noop,
				CloseGift = noop,
				SendGift = noop,
				MarkScroll = noop,
				Stir = noop,
				ClosePopup = noop,
				GetPlus = noop,
				ClaimPlus = noop,
				Try = noop,
				ConfirmTry = noop,
				CancelTry = noop,
			}, function()
				return if moment == "Prompting" then 1 else 0
			end, { key }),
			if moment == "TrialEnded"
				then TrialQuestion.Build({
					Offer = function()
						return key
					end,
					IsUp = function()
						return true
					end,
					ToggledAt = function()
						return at
					end,
					Now = state.PopupClock,
					OnBack = noop,
					OnBuy = noop,
					Price = function(name, size, textSize, props, call)
						return Parts.Price(
							state :: any,
							{ Buy = noop } :: any,
							ShopCore.ByName[name],
							size,
							textSize,
							props,
							call
						)
					end,
					Picture = function(name)
						local look = Parts.LOOKS[name]
						return if look then look.Picture else nil
					end,
				})
				else nil,
		})
		swapImages(root)
		return root
	end,
}
