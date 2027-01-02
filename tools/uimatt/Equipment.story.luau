-- The lobby's classes screen on its EQUIPMENT tab with a fixed state, for rur to render beside the designer's Equipment
-- render (Assets/ui/UIMatt/renders/06_Equipment.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Equipment.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (the page up and settled on the helmet, worn), New (HEAD's pieces, the helmet NEW and a vest not seen:
-- "!" on TORSO's filter), Tab (EQUIPMENT picked 0.2 s in: the page fading in over
-- the classes page), Pick (the shoulders picked 0.2 s in), Equip (the shoulders put on 0.2 s in), Bundle (the Trophy
-- Belt, which only the Minotaur bundle gives: its slab names the bundle), Locked (the hip pack picked and its slab
-- pressed 0.2 s in: refused, where it comes from opened), Filter (TORSO picked 0.2 s in), Close (the screen shutting
-- 0.2 s in), Set (the Spider Legs picked with the whole Brood set worn), Part (the Queen's Fangs picked, the only piece
-- of its set worn), Ghost (the Queen's Fangs put in the head slot 0.2 s in, under the Rex Skull's look: its ghost lands
-- and melts), Tyrant (the Rex Legs picked with the whole Tyrant set worn: the longest trick sentence and the set's text
-- row), Skull (the Rex Skull alone) and Plate (the Fossil Plate with the skull, two of its set), for `rur-native
-- sequence`; HowTo (HOW TO GEAR UP, the ?'s card); Turn (the tabs picked one after another, TURN_EVERY apart from 0.2 s
-- in: EQUIPMENT from CLASSES, COSMETICS, EQUIPMENT, CLASSES: what stands beside the panels comes and goes with each). COSMETICS is the locker's (Locker.story.luau).
-- Owned is what the player has got. The avatar is the classes story's blocky stand-in, with an R6 body's attachments
-- for the pieces. rur reads the project file as plain JSON, so strip its comments into a copy first. The group-owned
-- images 403 offline, so they are swapped for the local PNGs they were made from.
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
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local dressingRoom = require(StarterPlayer.StarterPlayerScripts.Client.Utils.dressingRoom)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local Classes = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Classes)
local EquipmentParts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Parts)
local HowToGear = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.HowToGear)
local EquipmentScreen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentController.Screen)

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
-- Every page of the icons, those above and any added since.
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end
local MOMENT_AT = 0.2
-- Turn's tabs, and how long each is up.
local TURNS = table.freeze({ "Equipment", "Cosmetics", "Equipment", "Classes" })
local TURN_EVERY = 0.9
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

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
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

-- What a save that never dressed itself draws: each look slot the piece it follows holds (EquipmentCore.FOLLOWS), a
-- piece's look Id its own.
local function dressOf(equipped: { [string]: number })
	return {
		Slots = { Head1 = equipped.Head, Torso = equipped.Torso, Legs = equipped.Legs, Extra1 = equipped.Accessory },
		Paints = {},
		Adjusts = {},
	}
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"New",
			"Tab",
			"Pick",
			"Equip",
			"Locked",
			"Sure",
			"SureNext",
			"Bundle",
			"Filter",
			"Close",
			"Set",
			"Part",
			"Ghost",
			"Tyrant",
			"Skull",
			"Plate",
			"HowTo",
			"Turn",
		},
		-- What the player has got besides the helmet everybody has.
		Owned = { "Shoulders", "None", "All" },
		-- The art behind the avatar (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		Showcase.Looks.Equipment = if look == "Game" then Showcase.GAME_LOOKS.Equipment else look
		-- No world here: the avatar stands in its viewport.
		dressingRoom.IsUsed = false
		local ownedPick = props.controls.Owned()
		local at = UiClock.Now() + MOMENT_AT
		local helmet, shoulders, hipPack =
			EEquipmentIds.CommanderHeadset, EEquipmentIds.BravoVest, EEquipmentIds.BravoPack
		local brood = { EEquipmentIds.QueensFangs, EEquipmentIds.SpiderLegs, EEquipmentIds.SilkBoots }
		local tyrant = { EEquipmentIds.RexSkull, EEquipmentIds.FossilPlate, EEquipmentIds.RexLegs }
		local skull = tyrant[1]
		local isSets = moment == "Set"
			or moment == "Part"
			or moment == "Ghost"
			or moment == "Tyrant"
			or moment == "Skull"
			or moment == "Plate"
		local owned = { [helmet] = true }
		if ownedPick ~= "None" then owned[shoulders] = true end
		if ownedPick == "All" or isSets then
			for _, itemId in EEquipmentIds :: { [string]: number } do
				owned[itemId] = true
			end
		end

		local selected = if moment == "Pick"
				or moment == "Equip"
				or moment == "Filter"
			then shoulders
			elseif moment == "Locked" then hipPack
			elseif moment == "Sure" then tyrant[3]
			elseif moment == "SureNext" then brood[2]
			elseif moment == "Bundle" then EEquipmentIds.TrophyBelt
			elseif moment == "Set" then brood[2]
			elseif moment == "Part" or moment == "Ghost" then brood[1]
			elseif moment == "Tyrant" then tyrant[3]
			elseif moment == "Skull" then tyrant[1]
			elseif moment == "Plate" then tyrant[2]
			else helmet
		local equipped: { [string]: number } = if moment == "Set"
			then { Head = brood[1], Torso = brood[2], Legs = brood[3] }
			elseif moment == "Part" then { Head = brood[1] }
			elseif moment == "Tyrant" then { Head = tyrant[1], Torso = tyrant[2], Legs = tyrant[3] }
			elseif moment == "Skull" then { Head = tyrant[1] }
			elseif moment == "Plate" then { Head = tyrant[1], Torso = tyrant[2] }
			else { Head = helmet }
		-- Ghost: the head drawn as the Rex Skull, set by hand, whatever the slot holds.
		local dress = dressOf(equipped)
		if moment == "Ghost" then dress.Slots.Head1 = skull end
		local lobby = {
			Scale = source(1),
			PageScale = source(1),
			Now = source(os.clock()),
			IsClassesOpen = source(moment ~= "Close"),
			ClassesToggledAt = source(if moment == "Close" then at else -math.huge),
			ClassesPage = source("Equipment"),
			ClassesPageAt = source(if moment == "Tab" then at else -math.huge),
			ClassesPageFrom = source("Classes"),
			ClassesTabAt = source(if moment == "Tab" then at else -math.huge),
			ShownClass = source(EClassesIds.Human),
			ClassPickedAt = source(-math.huge),
			OwnedClasses = source({ [EClassesIds.Human] = true }),
			CanUpgradeClasses = source(true),
			HasNewCosmetic = source(true),
			HasNewPiece = source(moment == "New"),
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
			IsShown = source(moment ~= "Close"),
			ShownAt = source(if moment == "Tab" or moment == "Close" then at else -math.huge),
			IsByScreen = source(moment == "Close"),
			Mode = source("Equipment"),
			ModeAt = source(-math.huge),
			Filter = source(if moment == "Filter" then "Torso" elseif moment == "New" then "Head" else "All"),
			FilterAt = source(if moment == "Filter" then at else -math.huge),
			Selected = source(selected),
			SelectedAt = source(
				if moment == "Pick" or moment == "Locked" or moment == "Filter" then at else -math.huge
			),
			Owned = source(owned),
			Equipped = source(equipped),
			SureIn = source({ [EquipmentCore.DROPPERS[1]] = 12, [EquipmentCore.DROPPERS[2]] = 1 }),
			Pending = source(nil),
			ChangedItem = source(0),
			ChangedSlot = source(""),
			Change = source("Equip"),
			ChangedAt = source(-math.huge),
			RefusedAt = source(if moment == "Locked" then at else -math.huge),
			IsHelpOpen = source(false),
			HelpAt = source(-math.huge),
			GuideStage = source(0),
			ExitAway = source(0),
			IsHowToOpen = source(moment == "HowTo"),
			HowToAt = source(if moment == "HowTo" then UiClock.Now() else -math.huge),
			HowToShownAt = source(-math.huge),
			OwnedLooks = source({}),
			Unseen = source(if moment == "New" then { [EEquipmentIds.BravoVest] = true } else {}),
			SeenNow = source(if moment == "New" then { [helmet] = true } else {}),
			Saved = source(dress),
			SavedPaints = source({}),
			SavedAdjusts = source({}),
			Outfits = source({}),
			OutfitsOpen = source({ [1] = true }),
			EmoteLayout = source({ 1, 2, 3, 4 }),
			EmoteSlot = source(0),
			Emote = source(0),
			IsEmoteHeld = source(false),
			EmotePlay = source({ Emote = 0, At = -math.huge }),
			IsEmoteSlotSold = source(false),
			EmoteOpenedAt = source({}),
			IsBuyingEmoteSlot = source(false),
			EmoteCallAt = source(-math.huge),
			OpenedAt = source({}),
			IsBuyingSlot = source(false),
			SlotCallAt = source(-math.huge),
			DeleteArmedAt = source(-math.huge),
			Deleted = source({}),
			Dress = source(dress),
			Changed = source(nil),
			Section = source("Head"),
			SectionAt = source(-math.huge),
			Tab = source("Items"),
			TabAt = source(-math.huge),
			Slot = source("Head1"),
			PlaceAt = source(-math.huge),
			Picked = source(0),
			PickedAt = source(-math.huge),
			ColorSlot = source(1),
			IsBottom = source(false),
			ColorSlotAt = source(-math.huge),
			Outfit = source(1),
			OutfitAt = source(-math.huge),
			RecentColors = source({}),
			CanUndo = source(false),
			CanRedo = source(false),
			RollUntil = source(-math.huge),
			IsTurned = source(false),
			FrontAt = source(-math.huge),
			HasPass = source(false),
			UnlockedAt = source(-math.huge),
			Avatar = source(dummy()),
			BodyClass = source(0),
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
		local isDone = false
		local turned = 0
		if moment == "Turn" then
			lobby.ClassesPage("Classes")
			state.IsShown(false)
		end
		-- A tab picked, as the lobby and EquipmentController write it.
		local function turnTo(page: string, now: number)
			vide.batch(function()
				lobby.ClassesPageFrom(lobby.ClassesPage())
				lobby.ClassesPage(page)
				lobby.ClassesPageAt(now)
				lobby.ClassesTabAt(now)
				local isOurs = page ~= "Classes"
				if isOurs and state.Mode() ~= page then
					state.Mode(page)
					if state.IsShown() then state.ModeAt(now) end
				end
				if state.IsShown() ~= isOurs then
					state.IsShown(isOurs)
					state.ShownAt(now)
				end
			end)
		end
		RunService.Heartbeat:Connect(function()
			local now = UiClock.Now()
			lobby.Now(now)
			state.Now(now)
			if moment == "Turn" and turned < #TURNS and now >= at + turned * TURN_EVERY then
				turned += 1
				turnTo(TURNS[turned], now)
			end
			if isDone or now < at then return end
			isDone = true
			if moment == "Equip" then
				vide.batch(function()
					local worn = { Head = helmet, Torso = shoulders }
					state.Equipped(worn)
					state.Dress(dressOf(worn))
					state.ChangedItem(shoulders)
					state.ChangedSlot("Torso")
					state.Change("Equip")
					state.ChangedAt(now)
				end)
			elseif moment == "Ghost" then
				vide.batch(function()
					state.Equipped({ Head = brood[1] })
					state.ChangedItem(brood[1])
					state.ChangedSlot("Head")
					state.Change("Equip")
					state.ChangedAt(now)
				end)
			elseif moment == "Locked" then
				state.IsHelpOpen(true)
				state.HelpAt(now)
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
			Over = if moment == "HowTo" then HowToGear.Build(state, function() end) else nil,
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
