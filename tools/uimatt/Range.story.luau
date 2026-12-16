-- The shooting range's strip of guns and the class's abilities (the shared AbilityColumn) with a fixed state, for rur
-- to render:
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Range.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (walked in, a loadout of four, the Revolver in hand), Enter (walking in 0.2 s in: the strip rising
-- from the middle out), Pick (the third slot, the Starter Smg, the minigun, picked 0.2 s in), Try (brought by TRY:
-- only the Revolver, the cover closing and opening), Abilities (the Human's: the Decoy ready, the Foam Cannon's spray
-- still out, under its full shade, the ultimate ready; the Decoy cast 0.2 s in, the Foam Cannon coming back with a
-- second left). The group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from. The guns' meshes are private, so the pictures
-- come out empty here: judge them in a playtest.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)

-- The ECS world's debugger (jabby) waits on a client for the remotes its server makes, and offline there is no server.
-- The abilities' cards reach it (AbilityPicture, copyCharacter, the World), so they are made before it loads.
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

local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local Strip = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.RangeController.Strip)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)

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
}
local MOMENT_AT = 0.2
-- PlayerListController's sum at page scale 1: the board's top under the top bar (Parts.Top: 58 + 18), its header (50)
-- and brackets (6).
local BOARD_BOTTOM = 58 + 18 + 50 + 6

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

return {
	vide = vide,
	controls = {
		Moment = { "Rest", "Enter", "Pick", "Try", "Abilities" },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local at = os.clock() + MOMENT_AT
		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			IsInside = source(true),
			InsideAt = source(if moment == "Enter" then at else -math.huge),
			-- The strip is up while inside and no screen covers it (RangeController's updateUp).
			IsUp = source(true),
			UpAt = source(if moment == "Enter" then at else -math.huge),
			Shown = source(if moment == "Try"
				then { EWeaponsIds.Revolver }
				else {
					EWeaponsIds.Revolver,
					EWeaponsIds.M16,
					EWeaponsIds.StarterSmg,
					EWeaponsIds.M107,
				}),
			Held = source(EWeaponsIds.Revolver),
			HeldAt = source(-math.huge),
			CoverAt = source(if moment == "Try" then at else -math.huge),
			UncoverAt = source(if moment == "Try" then at + 0.3 else -math.huge),
			-- The folded player board's bottom in a 1080 Studio window, Roblox's top bar 58 px tall (TopInset).
			BoardBottom = source(BOARD_BOTTOM),
			SlotKeys = {
				function()
					return Enum.KeyCode.One
				end,
				function()
					return Enum.KeyCode.Two
				end,
				function()
					return Enum.KeyCode.Three
				end,
				function()
					return Enum.KeyCode.Four
				end,
			},
		}
		local hasPicked = false
		local isAbilities = moment == "Abilities"
		local function key(code: Enum.KeyCode)
			return function()
				return code
			end
		end
		local column = {
			Now = state.Now,
			Breath = source(os.clock()),
			ClassId = source(1),
			Gold = source(0),
			Abilities = {
				{
					Slot = 1,
					Name = "Decoy",
					Kind = "Decoy",
					Icon = EIcons.AbilityDecoy,
					Key = key(Enum.KeyCode.Q),
					PadKey = key(Enum.KeyCode.ButtonX),
					Accent = AbilityColumn.AccentOf("Decoy"),
					Cost = source(0),
					Cooling = source(0),
					Seconds = source(0),
					UsedAt = source(if isAbilities then at else -math.huge),
					DeniedAt = source(-math.huge),
					ReadyAt = source(-math.huge),
				},
				{
					Slot = 2,
					Name = "Foam Cannon",
					Kind = "FoamCannon",
					Icon = EIcons.AbilityFoamCannon,
					Key = key(Enum.KeyCode.E),
					PadKey = key(Enum.KeyCode.ButtonB),
					Accent = AbilityColumn.AccentOf("FoamCannon"),
					Cost = source(0),
					Cooling = source(if isAbilities then 0.5 else 1),
					Seconds = source(if isAbilities then 1 else 0),
					UsedAt = source(-math.huge),
					DeniedAt = source(-math.huge),
					ReadyAt = source(-math.huge),
				},
			},
			Ultimate = {
				Slot = 3,
				Name = "Orbital Cannon",
				Kind = "OrbitalCannon",
				Icon = EIcons.AbilityOrbitalCannon,
				Key = key(Enum.KeyCode.G),
				PadKey = key(Enum.KeyCode.ButtonY),
				Charge = source(1),
				IsReady = source(true),
				Burning = source(0),
				ChargedAt = source(-math.huge),
				UsedAt = source(-math.huge),
				DeniedAt = source(-math.huge),
				CanBuy = false,
				BoughtAt = source(-math.huge),
				LandedAt = source(-math.huge),
			},
		}
		local cards, ultimate = AbilityColumn.Build(column, { CastAbility = noop })

		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			state.Now(now)
			column.Breath(now)
			if moment == "Pick" and not hasPicked and now >= at then
				hasPicked = true
				state.Held(EWeaponsIds.StarterSmg)
				state.HeldAt(now)
			end
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Strip.Build(state, { Pick = noop }),
			create("Frame")({
				Name = "Abilities",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				cards,
				ultimate,
			}),
			Strip.Cover(state),
		})
		swapImages(root)
		return root
	end,
}
