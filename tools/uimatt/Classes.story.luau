-- The lobby's classes screen with a fixed state, for rur to render beside the designer's Classes render
-- (Assets/ui/UIMatt/renders/05_Classes.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Classes.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (open and settled on the first ability), Open (the screen opening 0.2 s in), Pick (the ultimate
-- picked 0.2 s in), PickClass (Class picked from the list 0.2 s in, the screen open on Human), Close (shutting 0.2 s
-- in), Upgraded (a level paid 0.2 s in: its Gems fly from a stand-in for the HUD's Gems glyph, and the level is shown
-- as they land), Spam (three levels pressed 0.15 s apart, each answered at once), Refused (a press refused 0.2 s in),
-- Equipped (the class on show worn, its EQUIPPED stamped on 0.2 s in), ShardsRest (the Lich at level 4, whose next level
-- asks for shards), Shards (its levels 4, 5 and 6 pressed 0.9 s apart, from level 3), ShardsShort (a press 0.2 s in with
-- too few shards), for `rur-native sequence`. Class is the one on show, Owned whether the player owns it (Human always). Level is
-- every ability's, Gems what the player holds. The avatar is a plain blocky stand-in with
-- no Humanoid: ror's viewport worker draws nothing for a model that holds one. rur reads the project file as plain
-- JSON, so strip its comments into a copy first. The group-owned images 403 offline, so they are swapped for the local
-- PNGs they were made from.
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

-- EquipmentController loads the shop's stage, which waits for the place's effect templates (enemyImpacts): offline a
-- stand-in folder lets the requires below finish.
if not ReplicatedStorage:FindFirstChild("Effects") then
	local effects = Instance.new("Folder")
	effects.Name = "Effects"
	effects.Parent = ReplicatedStorage
end

local vide = require(ReplicatedStorage.Packages.vide)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local dressingRoom = require(StarterPlayer.StarterPlayerScripts.Client.Utils.dressingRoom)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EShardsIds = require(ReplicatedStorage.Types.Enums.Data.EShardsIds)
local Classes = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Classes)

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
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{page}.png`
end
local MOMENT_AT = 0.2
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

-- A blocky R6 body in plain colours, its root at the origin.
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
		if spec[1] == "HumanoidRootPart" then model.PrimaryPart = part end
		-- R6's own attachments for a class's marks (the Minotaur's horns and tail).
		local attachment = if spec[1] == "Head"
			then { "HatAttachment", Vector3.new(0, 0.6, 0) }
			elseif spec[1] == "Torso" then { "WaistCenterAttachment", Vector3.new(0, -1, 0) }
			else nil
		if attachment then
			local made = Instance.new("Attachment")
			made.Name = attachment[1]
			made.Position = attachment[2]
			made.Parent = part
		end
	end
	return model
end

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Open",
			"Pick",
			"PickClass",
			"Close",
			"Upgraded",
			"Spam",
			"Refused",
			"Equipped",
			"Shards",
			"ShardsRest",
			"ShardsShort",
		},
		Class = { "Human", "Minotaur", "Lich", "Witch", "Gargoyle", "BogMonster", "Slime", "Dragon" },
		Owned = false,
		-- The shown ability's level, and the Gems held.
		Level = 2,
		Gems = 1000,
		-- The art behind the avatar (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		Showcase.Looks.Classes = if look == "Game" then Showcase.GAME_LOOKS.Classes else look
		-- No world here: the avatar stands in its viewport.
		dressingRoom.IsUsed = false
		local level = props.controls.Level()
		local at = os.clock() + MOMENT_AT
		local isShards = moment == "Shards" or moment == "ShardsRest" or moment == "ShardsShort"
		if isShards then level = if moment == "Shards" then 3 else 4 end
		local levels = { level, level, level }
		local classId = if isShards and props.controls.Class() == "Human"
			then EClassesIds.Lich
			else EClassesIds[props.controls.Class()]
		local owned = { [EClassesIds.Human] = true }
		if props.controls.Owned() or moment == "Equipped" or isShards then owned[classId] = true end
		-- The moments each level's Gems set off: one for Upgraded, three for Spam.
		local paid = if moment == "Upgraded"
			then { at }
			elseif moment == "Spam" then { at, at + 0.15, at + 0.3 }
			elseif moment == "Shards" then { at, at + 0.9, at + 1.8 }
			else {}
		local raisedId = if isShards then classId else EClassesIds.Human
		local raised = DataCore.Classes.ById[raisedId]
		local key = Classes.UpgradeKey(raisedId, 1)
		-- Where the HUD's Gems glyph stands while this page is up (docked at the right, on the top row).
		local gemsGlyph = create("Frame")({
			Name = "GemsGlyph",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(1627, 44),
			Size = UDim2.fromOffset(40, 40),
			BackgroundTransparency = 1,
		})

		local state = {
			Scale = source(1),
			PageScale = source(1),
			Now = source(os.clock()),
			IsClassesOpen = source(moment ~= "Close"),
			ClassesToggledAt = source(if moment == "Open" or moment == "Close" then at else -math.huge),
			ClassesPage = source("Classes"),
			ClassesPageAt = source(-math.huge),
			ClassesPageFrom = source("Classes"),
			ClassesTabAt = source(-math.huge),
			-- The player's own level: how far a level's prize is (TClass.LevelPrize).
			Level = source(23),
			ShownClass = source(if moment == "PickClass" then EClassesIds.Human else classId),
			ClassPickedAt = source(-math.huge),
			OwnedClasses = source(owned),
			EquippedClass = source(if moment == "Equipped" then classId else EClassesIds.Human),
			ClassEquippedAt = source(if moment == "Equipped" then at else -math.huge),
			ShownAbility = source(if moment == "Pick" then 3 else 1),
			IsAbilityHelpOpen = source(false),
			AbilityPickedAt = source(if moment == "Pick" then at else -math.huge),
			ClassLevels = source({ [EClassesIds.Human] = levels, [classId] = levels }),
			Gems = source(if isShards then 48250 else props.controls.Gems()),
			Energy = source({
				[EShardsIds.Magic] = if moment == "ShardsShort" then 6 else 84,
				[EShardsIds.Explosive] = if moment == "ShardsShort" then 6 else 868,
			}),
			UpgradeAsks = source({}),
			UpgradeFlights = source({}),
			UpgradeRefusedAt = source(if moment == "Refused" or moment == "ShardsShort" then at else -math.huge),
			GemsGlyph = source(gemsGlyph),
			Avatar = source(dummy()),
			WornDress = source(nil),
			WornCopy = source(nil),
		}

		state.CanUpgradeClasses = function(): boolean
			return Classes.HasAnyOffer(state)
		end
		state.HasNewCosmetic = source(false)
		state.HasNewPiece = source(false)

		-- Each press answered as it is made: the first ability's level rises and its Gems set off.
		local answered = 0
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			if answered >= #paid or now < paid[answered + 1] then return end
			answered += 1
			local flights = {}
			for index = 1, answered do
				flights[level + index - 1] = paid[index]
			end
			-- Its shards are gone with the answer, as the server's write takes them.
			local energy = table.clone(state.Energy())
			for _, cost in AbilitiesCore.UpgradeShards(raised, level + answered - 1) or {} do
				energy[cost.Shard.Id] -= cost.Amount
			end
			state.Energy(energy)
			state.Gems(state.Gems() - AbilitiesCore.UpgradeCost(raised, level + answered - 1))
			state.ClassLevels({ [raisedId] = { level + answered, level, level } })
			state.UpgradeFlights({ [key] = flights })
		end)

		local actions = {
			CloseClasses = noop,
			PickAbility = noop,
			UpgradeAbility = noop,
			EquipClass = noop,
			GetClass = noop,
			PickClassesPage = noop,
			Stir = noop,
			PickClass = function(id: number)
				state.ShownClass(id)
				state.ClassPickedAt(os.clock())
			end,
		}
		local gui = Classes.Build(state, actions)
		if moment == "PickClass" then task.delay(MOMENT_AT, actions.PickClass, classId) end
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		for _, child in gui:GetChildren() do
			child.Parent = root
		end
		gemsGlyph.Parent = root
		swapImages(root)
		return root
	end,
}
