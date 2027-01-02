-- The lobby's classes screen on its COSMETICS tab, the locker (PlanCosmetics.md section 4), with a fixed state, for rur
-- to render beside the approved mock (Locker.story.luau, Assets/ui/equipment/preview/locker/renders):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Cosmetics.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Head"}' --dir <out>
-- Moment: Head (HEAD, the Witch Hat and the horns worn, ITEMS, the horns NEW, an emote and an aura not seen: "!" on the rail), Wear (the Lich Crown put on the third head slot 0.2 s
-- in: it falls into its slot and its card rings), Extras (EXTRAS, the Bull Tail worn), Body, Aura (the Lich Aura
-- worn), Movement (MOVEMENT on Glide, Broom Ride picked and locked: the Witch is not owned), Walk (MOVEMENT on WALK), WalkOn
-- (Glide taken off 0.2 s in: it is flicked up and WALK's mark falls in), Colors (the Witch Hat's
-- COLORS, its HAT slot a gradient Violet to Pink, BOTTOM picked, four colours in RECENT), Tryon (the same without the COLORS pass: the foot
-- sells it), Adjust (the horns' ADJUST, moved up and forward), AdjustTryon (the same without the STYLE pass: the foot
-- sells it), Outfits (three slots open and saved, the second picked,
-- the fourth for sale, the rest dim), Unlock (the fourth slot bought 0.2 s in: its padlock breaks), Arm (DELETE pressed
-- once on the second 0.2 s in), Delete (the second deleted 0.2 s in: its picture blows away), Random (RANDOM pressed 0.2 s in:
-- the slots flicker), Turned (the avatar turned off the front 0.2 s in: FRONT lights), Titles (TITLES: eleven owned,
-- Legend worn, two of them NEW), TitleWear (Titles, then Riptide worn 0.2 s in: its row punches; the title over the
-- head stands in the dressing room only, so it is not drawn here), Emotes (EMOTES: the four slots, three owned with
-- ROCK, PAPER, SCISSORS NEW, the DAP locked), EmotePicked (a slot picked), EmoteLocked (the DAP's card pressed 0.2 s in:
-- refused), EmoteEquip (ROCK, PAPER, SCISSORS off the wheel, put in its empty slot 0.2 s in), EmoteOff (WAVE taken off
-- 0.2 s in), EmoteSwap (WAVE and 67 change places 0.2 s in), EmoteHeld (a full wheel, every slot asking for
-- the emote held), EmoteSale (the four diagonals for sale, calling 0.2 s in; the other moments are with their sale switched off), EmoteBuy (the lower right one bought 0.2 s in), EmoteFull (all eight slots open, five of them empty), EmoteMore (HUSS, FLOSS and the others, COPY ME locked and pressed). The stage is the viewport's (no dressing room offline), the avatar the
-- equipment story's blocky stand-in.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")

-- The ECS world's debugger (jabby) waits on a client for the remotes its server makes, and offline there is no server.
-- The page reaches it (AbilityPicture, copyCharacter, BodyPoseController, the World), so they are made before it loads.
-- The names are jabby 0.2.3's (its modules/remotes.luau).
if not ReplicatedStorage:FindFirstChild("JABBY_REMOTES") then
	local folder = Instance.new("Folder")
	folder.Name = "JABBY_REMOTES"
	for _, name in
		{
			"server_registered",
			"ping",
			"client_registered",
			"update_server_data",
			"send_mouse_pointer",
			"send_mouse_entity",
			"validate_query",
			"validate_result",
			"replicate_query",
			"disconnect_query",
			"advance_query_page",
			"pause_query",
			"refresh_query",
			"update_query_result",
			"count_total_entities",
			"initiate_replicate_scheduler",
			"disconnect_replicate_scheduler",
			"scheduler_system_update_static",
			"append_frame_system",
			"scheduler_pause",
			"validate_entity_component",
			"validate_entity_component_result",
			"inspect_entity",
			"delete_entity",
			"stop_inspect_entity",
			"update_entity",
			"inspect_entity_settings_update",
			"inspect_entity_update",
			"create_watch",
			"remove_watch",
			"request_watch_data",
			"update_watch_data",
			"start_record_watch",
			"stop_watch",
			"clear_watch",
			"connect_to_watch",
			"disconnect_watch",
			"update_watch_overview",
		}
	do
		local remote = Instance.new("RemoteEvent")
		remote.Name = name
		local actor = Instance.new("BindableEvent")
		actor.Name = "actor"
		actor.Parent = remote
		local peer = Instance.new("RemoteEvent")
		peer.Name = "peer"
		peer.Parent = remote
		remote.Parent = folder
	end
	folder.Parent = ReplicatedStorage
end

-- The shop's stage loads enemyImpacts, which waits for the place's effect templates; Rojo does not serve them, so
-- offline a stand-in folder lets the requires below finish (the effects draw nothing here).
if not ReplicatedStorage:FindFirstChild("Effects") then
	local effects = Instance.new("Folder")
	effects.Name = "Effects"
	effects.Parent = ReplicatedStorage
end

local vide = require(ReplicatedStorage.Packages.vide)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local EmoteWheelArt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteWheelArt)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local dressingRoom = require(StarterPlayer.StarterPlayerScripts.Client.Utils.dressingRoom)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local Classes = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Classes)
local EquipmentParts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Parts)
local EquipmentScreen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Screen)
local TitlesController = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.TitlesController)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)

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
	[Icons.Pictures.StyleHat.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures44.png",
	[Icons.Pictures.StyleHatUnder90.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures45.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.SHOWCASE_FLOOR] = ROOT .. "ShowcaseFloor.png",
}
-- A wheel with none of its diagonals bought: what its four open slots hold, clockwise from the top.
local function wheelOf(up: number, right: number, down: number, left: number): { number }
	local shut = EmotesCore.CLOSED
	return { up, shut, right, shut, down, shut, left, shut }
end

-- The emote wheel's sheets, by the number of slices.
for count, art in EmoteWheelArt do
	for page in art.Pages do
		art.Pages[page] =
			`file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/emotes/sheets/EmoteWheel{count}_{page}.png`
	end
end
-- Every page of the icons, those above and any added since.
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end
-- The gloss faces' baked atlas pages: without them every baked card, plate and slab draws as its glow alone.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
local MOMENT_AT = 0.2
-- The equipment's meshes and textures are the group's, which offline asset delivery refuses, and a MeshPart's MeshId
-- cannot be written: each handle is swapped for a Part with a SpecialMesh reading the local copies, each named by its
-- id (Assets/models/Equipment/fetch_meshes.py). The mesh is drawn at its own size, as the MeshPart draws it.
local EQUIPMENT_FILES = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/Equipment/meshes/"
for _, handle in ReplicatedStorage.Models.Equipment:GetDescendants() do
	if not handle:IsA("MeshPart") then continue end
	local surface = handle:FindFirstChildOfClass("SurfaceAppearance")
	local stand = Instance.new("Part")
	stand.Name = handle.Name
	stand.Size = handle.Size
	stand.CanCollide = false
	local mesh = Instance.new("SpecialMesh")
	mesh.MeshType = Enum.MeshType.FileMesh
	mesh.MeshId = EQUIPMENT_FILES .. string.match(handle.MeshId, "%d+")
	-- The renderer knows the map by its Content property only.
	local map = if surface then surface.ColorMapContent.Uri else nil
	mesh.TextureId = if map then EQUIPMENT_FILES .. string.match(map, "%d+") .. ".png" else ""
	mesh.Parent = stand
	for _, child in handle:GetChildren() do
		if child:IsA("Attachment") then child.Parent = stand end
	end
	stand.Parent = handle.Parent
	handle:Destroy()
end

local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
	end

	-- A picture that changes on its label (an emote landing in a slot) is swapped again.
	local function follow(instance: Instance)
		swap(instance)
		if not instance:IsA("ImageLabel") then return end
		instance:GetPropertyChangedSignal("Image"):Connect(function()
			swap(instance)
		end)
	end
	for _, instance in root:GetDescendants() do
		follow(instance)
	end
	root.DescendantAdded:Connect(follow)
end

-- A blocky R6 body in plain colours, its root at the origin, with the attachments an R6 body carries for accessories.
local function dummy(): Model
	local model = Instance.new("Model")
	model.Name = "Avatar"
	local parts = {
		{ "HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), Color3.fromRGB(255, 255, 255), 1 },
		{ "Torso", Vector3.new(2, 2, 1), Vector3.new(0, 0, 0), Color3.fromRGB(52, 142, 64), 0 },
		{ "Head", Vector3.new(2, 1, 1), Vector3.new(0, 1.5, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Left Arm", Vector3.new(1, 2, 1), Vector3.new(-1.5, 0, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Right Arm", Vector3.new(1, 2, 1), Vector3.new(1.5, 0, 0), Color3.fromRGB(245, 205, 48), 0 },
		{ "Left Leg", Vector3.new(1, 2, 1), Vector3.new(-0.5, -2, 0), Color3.fromRGB(13, 105, 172), 0 },
		{ "Right Leg", Vector3.new(1, 2, 1), Vector3.new(0.5, -2, 0), Color3.fromRGB(13, 105, 172), 0 },
	}
	local attachments = {
		Head = { HatAttachment = Vector3.new(0, 0.6, 0) },
		Torso = { WaistCenterAttachment = Vector3.new(0, -1, 0) },
		["Left Arm"] = { LeftShoulderAttachment = Vector3.new(0, 1, 0) },
		["Right Arm"] = { RightShoulderAttachment = Vector3.new(0, 1, 0) },
		["Left Leg"] = { LeftFootAttachment = Vector3.new(0, -1, 0) },
		["Right Leg"] = { RightFootAttachment = Vector3.new(0, -1, 0) },
	}
	for _, spec in parts do
		local part = Instance.new("Part")
		part.Name = spec[1]
		part.Size = spec[2]
		part.CFrame = CFrame.new(spec[3])
		part.Color = spec[4]
		part.Transparency = spec[5]
		part.Anchored = true
		part.TopSurface = Enum.SurfaceType.Smooth
		part.BottomSurface = Enum.SurfaceType.Smooth
		part.Parent = model
		for name, at in attachments[spec[1]] or {} do
			local attachment = Instance.new("Attachment")
			attachment.Name = name
			attachment.Position = at
			attachment.Parent = part
		end
		if spec[1] == "HumanoidRootPart" then model.PrimaryPart = part end
	end
	return model
end

local function noop() end

local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)

local LOOK = EquipmentCore.LOOK_IDS

local function swatch(name: string): Color3
	return ColorsCore.SWATCHES[ColorsCore.ByName[name]].Color
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Head",
			"Wear",
			"Extras",
			"Body",
			"Aura",
			"Movement",
			"Walk",
			"WalkOn",
			"Colors",
			"Tryon",
			"Adjust",
			"AdjustTryon",
			"Outfits",
			"Unlock",
			"Arm",
			"Delete",
			"Random",
			"Turned",
			"Titles",
			"TitleWear",
			"Emotes",
			"EmotePicked",
			"EmoteLocked",
			"EmoteEquip",
			"EmoteOff",
			"EmoteSwap",
			"EmoteHeld",
			"EmoteSale",
			"EmoteBuy",
			"EmoteFull",
			"EmoteMore",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		Showcase.Looks.Equipment = Showcase.GAME_LOOKS.Equipment
		-- No world here: the avatar stands in its viewport.
		dressingRoom.IsUsed = false
		local at = UiClock.Now() + MOMENT_AT

		local hat = LOOK + ECosmeticsIds.WitchHat
		local horns = LOOK + ECosmeticsIds.Horns
		local tail = LOOK + ECosmeticsIds.BullTail
		local crown = LOOK + ECosmeticsIds.LichCrown
		local glide = LOOK + ECosmeticsIds.Glide
		local aura = LOOK + ECosmeticsIds.LichAura
		local owned = { [EEquipmentIds.CommanderHeadset] = true, [EEquipmentIds.BravoVest] = true }
		local ownedLooks = {}
		for _, id in
			{ hat, horns, tail, crown, glide, aura, LOOK + ECosmeticsIds.StoneWings, LOOK + ECosmeticsIds.WingFlight }
		do
			ownedLooks[id] = true
		end
		local paints = {
			[hat] = {
				{ Top = swatch("Violet"), Bottom = swatch("Pink"), Middle = 55, Blend = 80 },
				ColorsCore.OWN,
				ColorsCore.OWN,
			},
		}
		local adjusts = { [horns] = { 62, 64, 50, 50, 50 } }
		local dress = {
			Slots = {
				Head1 = hat,
				Head2 = horns,
				Torso = EEquipmentIds.BravoVest,
				Extra1 = tail,
				Aura = aura,
				Movement = glide,
			},
			Paints = paints,
			Adjusts = adjusts,
		}
		if moment == "Walk" then dress.Slots.Movement = nil end
		local section = if moment == "Extras"
			then "Extras"
			elseif moment == "Body" then "Body"
			elseif moment == "Aura" then "Aura"
			elseif moment == "Movement" or moment == "Walk" or moment == "WalkOn" then "Movement"
			elseif moment == "Outfits" or moment == "Unlock" or moment == "Arm" or moment == "Delete" then "Outfits"
			elseif moment == "Titles" or moment == "TitleWear" then "Titles"
			elseif string.sub(moment, 1, 5) == "Emote" then "Emotes"
			else "Head"
		local slot = if moment == "Adjust" or moment == "AdjustTryon"
			then "Head2"
			elseif moment == "Wear" then "Head3"
			elseif section == "Extras" then "Extra1"
			elseif section == "Body" then "Torso"
			elseif section == "Aura" then "Aura"
			elseif section == "Movement" then "Movement"
			else "Head1"
		local tab = if moment == "Colors" or moment == "Tryon"
			then "Colors"
			elseif moment == "Adjust" or moment == "AdjustTryon" then "Adjust"
			else "Items"
		local picked = if moment == "Movement" then LOOK + ECosmeticsIds.BroomRide else dress.Slots[slot] or 0
		local outfits = {}
		if section == "Outfits" then
			outfits[1] = dress
			outfits[2] = { Slots = { Head1 = crown, Aura = aura, Movement = glide }, Paints = {}, Adjusts = {} }
			outfits[3] = {
				Slots = { Head1 = EEquipmentIds.CommanderHeadset, Torso = EEquipmentIds.BravoVest },
				Paints = {},
				Adjusts = {},
			}
		end

		local dap, seven = EEmotesIds.Dap, EEmotesIds.SixSeven
		local wave, throws = EEmotesIds.Wave, EEmotesIds.RockPaperScissors
		local emoteLayout = if moment == "EmoteEquip"
			then wheelOf(0, seven, wave, 0)
			elseif moment == "EmoteHeld" then wheelOf(dap, seven, wave, EEmotesIds.Gangnam)
			elseif moment == "EmoteFull" then { 0, seven, wave, 0, 0, 0, 0, 0 }
			elseif moment == "EmoteMore" then wheelOf(EEmotesIds.Huss, EEmotesIds.Aura, EEmotesIds.Floss, wave)
			else wheelOf(0, seven, wave, throws)
		vide.batch(function()
			local owned = { [seven] = true, [wave] = true, [throws] = true }
			local new = { [throws] = true }
			if moment == "EmoteHeld" then
				owned[dap], owned[EEmotesIds.Gangnam] = true, true
			end
			if moment == "EmoteMore" then
				owned = { [wave] = true, [EEmotesIds.Huss] = true, [EEmotesIds.Aura] = true, [EEmotesIds.Floss] = true }
				new = { [EEmotesIds.Floss] = true }
			end
			EmotesController.Owned(owned)
			EmotesController.New(new)
			EmotesController.IsLoaded(true)
		end)

		local lobby = {
			Scale = source(1),
			PageScale = source(1),
			Now = source(os.clock()),
			IsClassesOpen = source(true),
			ClassesToggledAt = source(-math.huge),
			ClassesPage = source("Cosmetics"),
			ClassesPageAt = source(-math.huge),
			ClassesPageFrom = source("Classes"),
			ClassesTabAt = source(-math.huge),
			ShownClass = source(EClassesIds.Human),
			ClassPickedAt = source(-math.huge),
			OwnedClasses = source({ [EClassesIds.Human] = true }),
			CanUpgradeClasses = source(true),
			HasNewCosmetic = source(moment == "Head"),
			HasNewPiece = source(moment == "Head"),
			EquippedClass = source(EClassesIds.Human),
			ClassEquippedAt = source(-math.huge),
			ShownAbility = source(1),
			IsAbilityHelpOpen = source(false),
			AbilityPickedAt = source(-math.huge),
			ClassLevels = source({ [EClassesIds.Human] = { 1, 1, 1 } }),
			Gems = source(0),
			UpgradeAsks = source({}),
			UpgradeFlights = source({}),
			UpgradeRefusedAt = source(-math.huge),
			GemsGlyph = source(nil),
			Avatar = source(dummy()),
			Doll = source(dummy()),
			WornDress = source(nil),
			WornCopy = source(nil),
		}
		local state = {
			Now = source(os.clock()),
			IsShown = source(true),
			ShownAt = source(-math.huge),
			IsByScreen = source(false),
			Mode = source("Cosmetics"),
			ModeAt = source(-math.huge),
			Filter = source("All"),
			FilterAt = source(-math.huge),
			Selected = source(EEquipmentIds.CommanderHeadset),
			SelectedAt = source(-math.huge),
			Owned = source(owned),
			Equipped = source({ Head = EEquipmentIds.CommanderHeadset, Torso = EEquipmentIds.BravoVest }),
			Pending = source(nil),
			ChangedItem = source(0),
			ChangedSlot = source(""),
			Change = source("Equip"),
			ChangedAt = source(-math.huge),
			RefusedAt = source(-math.huge),
			IsHelpOpen = source(false),
			HelpAt = source(-math.huge),
			GuideStage = source(0),
			ExitAway = source(0),
			IsHowToOpen = source(false),
			HowToAt = source(-math.huge),
			HowToShownAt = source(-math.huge),
			OwnedLooks = source(ownedLooks),
			-- A crown's aura won and not looked at: "!" on AURA; the horns, NEW on HEAD's grid.
			Unseen = source(if moment == "Head" then { [aura] = true } else {}),
			SeenNow = source(if moment == "Head" then { [horns] = true } else {}),
			Saved = source(dress),
			SavedPaints = source(paints),
			SavedAdjusts = source(adjusts),
			Outfits = source(outfits),
			-- Level 10's reached, level 50's not, and one bought.
			OutfitsOpen = source({ [1] = true, [2] = true, [4] = true } :: { [number]: boolean }),
			OpenedAt = source({}),
			IsBuyingSlot = source(false),
			SlotCallAt = source(-math.huge),
			DeleteArmedAt = source(-math.huge),
			Deleted = source({}),
			EmoteLayout = source(emoteLayout),
			EmoteSlot = source(if moment == "EmotePicked" then 3 else 0),
			Emote = source(
				if moment == "EmotePicked" or moment == "EmoteSwap"
					then seven
					elseif moment == "EmoteLocked" then dap
					elseif moment == "EmoteMore" then EEmotesIds.CopyMe
					elseif moment == "EmoteOff" then wave
					else throws
			),
			IsEmoteHeld = source(moment == "EmoteHeld"),
			EmotePlay = source({ Emote = 0, At = -math.huge }),
			IsEmoteSlotSold = source(moment == "EmoteSale" or moment == "EmoteBuy"),
			EmoteOpenedAt = source({}),
			IsBuyingEmoteSlot = source(false),
			EmoteCallAt = source(-math.huge),
			EmoteSlotAsked = source(0),
			Dress = source(dress),
			Changed = source(nil),
			Section = source(section),
			SectionAt = source(-math.huge),
			Tab = source(tab),
			TabAt = source(-math.huge),
			Slot = source(slot),
			PlaceAt = source(-math.huge),
			Picked = source(picked),
			PickedAt = source(-math.huge),
			ColorSlot = source(1),
			IsBottom = source(moment == "Colors"),
			ColorSlotAt = source(-math.huge),
			Outfit = source(2),
			OutfitAt = source(-math.huge),
			CanUndo = source(true),
			CanRedo = source(false),
			RollUntil = source(-math.huge),
			IsTurned = source(false),
			FrontAt = source(-math.huge),
			HasPass = source(moment ~= "Tryon" and moment ~= "AdjustTryon"),
			UnlockedAt = source(-math.huge),
			RecentColors = source({ swatch("Violet"), swatch("Pink"), swatch("Tan"), swatch("Teal") }),
			Avatar = source(dummy()),
			BodyClass = source(EClassesIds.Human),
			IsScreenUp = source(true),
			ScreenAt = source(-math.huge),
			StageCopy = source(nil),
		}
		local actions = setmetatable({}, {
			-- Every action does nothing here.
			__index = function()
				return noop
			end,
		})
		-- The titles: eleven owned (two of them NEW), Legend worn, the rest part of the way.
		local titleOwned, titleSeen, titleProgress = {}, {}, {}
		for index, entry in TitlesCore.TITLES do
			local target = TitlesCore.TargetOf(entry)
			local isOwned = table.find({ 1, 2, 3, 4, 5, 6, 11, 16, 25, 32, 37 }, entry.Id) ~= nil
			titleProgress[index] = if isOwned then target else math.floor(target * ((index * 37) % 90) / 100)
			if isOwned then
				titleOwned[entry.Id] = true
				if entry.Id ~= 32 and entry.Id ~= 37 then titleSeen[entry.Id] = true end
			end
		end
		vide.batch(function()
			TitlesController.State.Owned(titleOwned)
			TitlesController.State.Seen(titleSeen)
			TitlesController.State.Progress(titleProgress)
			TitlesController.State.Worn(25)
			TitlesController.State.IsLoaded(true)
		end)

		local isDone = false
		RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			lobby.Now(now)
			state.Now(now)
			if isDone or now < at then return end
			isDone = true
			if moment == "Wear" then
				vide.batch(function()
					local worn = EquipmentCore.CloneDress(dress)
					worn.Slots.Head3 = crown
					state.Dress(worn)
					state.Picked(crown)
					state.Changed({ Kind = "On", Slot = "Head3", Look = crown, At = now, IsDone = true })
				end)
			elseif moment == "WalkOn" then
				vide.batch(function()
					local worn = EquipmentCore.CloneDress(dress)
					worn.Slots.Movement = nil
					state.Dress(worn)
					state.Picked(0)
					state.Changed({ Kind = "Off", Slot = "Movement", Look = glide, At = now, IsDone = true })
				end)
			elseif moment == "Random" then
				state.RollUntil(now + 0.55)
			elseif moment == "Turned" then
				state.IsTurned(true)
			elseif moment == "Unlock" then
				vide.batch(function()
					state.OutfitsOpen({ [1] = true, [2] = true, [4] = true, [5] = true })
					state.OpenedAt({ [5] = now })
					state.Outfit(5)
				end)
			elseif moment == "EmoteLocked" then
				state.RefusedAt(now)
			elseif moment == "EmoteEquip" then
				state.EmoteLayout(wheelOf(dap, seven, wave, throws))
			elseif moment == "EmoteOff" then
				state.EmoteLayout(wheelOf(dap, seven, 0, throws))
			elseif moment == "EmoteSwap" then
				state.EmoteLayout(wheelOf(dap, wave, seven, throws))
			elseif moment == "EmoteSale" then
				state.EmoteCallAt(now)
			elseif moment == "EmoteBuy" then
				vide.batch(function()
					local layout = wheelOf(dap, seven, wave, throws)
					layout[4] = 0
					state.EmoteLayout(layout)
					state.EmoteOpenedAt({ [4] = now })
				end)
			elseif moment == "Arm" then
				state.DeleteArmedAt(now)
			elseif moment == "TitleWear" then
				vide.batch(function()
					TitlesController.State.Worn(37)
					TitlesController.State.WornAt(now)
				end)
			elseif moment == "Delete" then
				vide.batch(function()
					local kept = table.clone(state.Outfits())
					local gone = kept[2]
					kept[2] = nil
					state.Outfits(kept)
					state.Deleted({ [2] = { Dress = gone, At = now } })
				end)
			end
		end)

		local gui = Classes.Build(lobby, {
			CloseClasses = noop,
			PickClass = noop,
			PickAbility = noop,
			UpgradeAbility = noop,
			EquipClass = noop,
			GetClass = noop,
			PickClassesPage = noop,
		}, {
			Pieces = EquipmentScreen.Build(state, actions),
			FadeSeconds = EquipmentParts.Timing.FADE,
		})
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		for _, child in gui:GetChildren() do
			child.Parent = root
		end
		swapImages(root)
		return root
	end,
}
