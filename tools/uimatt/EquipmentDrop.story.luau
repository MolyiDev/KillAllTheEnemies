-- A boss's piece revealed over a match (EquipmentDropController/DropReveal), for rur to render at moments of it:
--   rur-native render --headless --rojo <game.project.json without its comments> \
--     --story tools/uimatt/EquipmentDrop.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Piece": "RexSkull"}' --dir <out>
-- The piece leaves its card 0.6 s in. rur reads the project file as plain JSON, so strip its comments into a copy first. The
-- group-owned images 403 offline, so they are swapped for the local PNGs they were made from (the piece is its render,
-- on the pictures' pages).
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

local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RevealScreen = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.RevealScreen)
local DropReveal = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.EquipmentDropController.DropReveal)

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

for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{RENDERED}Pictures{page}.png`
end
SWAPS["rbxassetid://131076345923453"] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/effects/pistol/soft.png"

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

return {
	vide = vide,
	controls = {
		Piece = { "RexSkull", "FossilPlate", "RexLegs", "QueensFangs", "SpiderLegs", "SilkBoots" },
	},
	story = function(props)
		-- As over a match on a 1920 x 1080: its card at the boss bar's drops, the body under the middle.
		local root = create("Frame")({
			Name = "Stage",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
		})
		RevealScreen.Host = root
		local piece = DataCore.Equipment.ById[EEquipmentIds[props.controls.Piece()]]
		RevealScreen.Play(
			DropReveal.SpecOf(piece, function(): Vector2?
				return Vector2.new(1210, 238)
			end, function(): Vector2?
				return Vector2.new(960, 760)
			end),
			2,
			function() end
		)
		swapImages(root)
		return root
	end,
}
