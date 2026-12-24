-- The run's relics on the arena HUD outside the squad screen (HudController/Relics and Toast, PlanRelics.md), drawn
-- on their own with a fixed state, for rur:
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Relics.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Moment": "Find"}' --dir <out>
-- Moments: Find (a new one's toast, as it flies into the player in the world), Copy (a second copy's), Dropped (one
-- thrown on the floor), Queue (three finds in a row, told in turn), Weapon (a weapon upgrade told by the same toast),
-- Cut (a weapon upgrade bought 1 s into a find's toast: the find leaves at once), Tip (what a relic does, with DROP, as the squad screen shows one of the local player's) and
-- Floor (the same over a relic lying on the floor: who dropped it, no DROP). The cards on the squad screen are
-- Hud.story's Squad, SquadTip, SquadTipMate and SquadDrop. Each moment starts 0.2 s in, for `rur-native sequence`. Each
-- relic is its rendered picture (TRelic.Icon). The group-owned pictures 403 offline, so each atlas page is swapped for
-- its file.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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
local Relics = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Relics)
local Toast = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController.Toast)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local UpgradesCore = require(ReplicatedStorage.GlobalShared.Core.UpgradesCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local source = vide.source
local create = vide.create

local MOMENT_AT = 0.2

local ROOT = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/"
local SWAPS = {
	[Icons.Pictures.Gem.Image] = ROOT .. "rendered/Pictures1.png",
	[Icons.Pictures.Potion.Image] = ROOT .. "rendered/Pictures2.png",
	[Icons.Pictures.Pointer.Image] = ROOT .. "rendered/Pictures3.png",
	[Icons.Pictures.UpArrow.Image] = ROOT .. "rendered/Pictures4.png",
	[Icons.Pictures.SurvivorVest.Image] = ROOT .. "rendered/Pictures5.png",
	[Icons.Pictures.BossSigil.Image] = ROOT .. "rendered/Pictures6.png",
	[Icons.Pictures.PassiveDoom.Image] = ROOT .. "rendered/Pictures7.png",
	[Icons.Pictures.AuraLichWhite.Image] = ROOT .. "rendered/Pictures8.png",
	[Icons.Pictures.WaveTally.Image] = ROOT .. "rendered/Pictures9.png",
	[Icons.Pictures.MeteorCrystal.Image] = ROOT .. "rendered/Pictures10.png",
	[Icons.Pictures.RelicGolemPebble.Image] = ROOT .. "rendered/Pictures11.png",
	[Icons.Pictures.RelicHuntersTally.Image] = ROOT .. "rendered/Pictures12.png",
	[Icons.Pictures.WeaponBoombox.Image] = ROOT .. "rendered/Pictures13.png",
	[Icons.Pictures.WeaponLaserCannon.Image] = ROOT .. "rendered/Pictures14.png",
	[Icons.Pictures.WeaponUmp45.Image] = ROOT .. "rendered/Pictures15.png",
	[Icons.Pictures.PassiveSceneStoneHeart.Image] = ROOT .. "rendered/Pictures16.png",
	[Icons.Pictures.EnemySlammerSilhouette.Image] = ROOT .. "rendered/Pictures17.png",
	[Icons.Pictures.LookWitchHat.Image] = ROOT .. "rendered/Pictures18.png",
	[Icons.Pictures.Shard.Image] = ROOT .. "rendered/Pictures19.png",
	[Icons.Pictures.ShoppingBagWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures24.png",
	[Icons.Pictures.GearWhite.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures25.png",
	[Icons.SHOWCASE] = ROOT .. "hud/Showcase.png",
	[Icons.IMAGE] = ROOT .. "hud/Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "hud/PanelTexture.png",
}

-- Every picture under root on its local page, now and whenever one is made or changes its page (the toast's follows
-- the newest find).
local function swapImages(root: Instance)
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		local function apply()
			local path = SWAPS[instance.Image]
			if path then instance.Image = path end
		end
		apply()
		instance:GetPropertyChangedSignal("Image"):Connect(apply)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local function slotOf(relic: any, copies: number): any
	return {
		Relic = relic,
		Copies = source(copies),
		LandedAt = source(-math.huge),
		AddedAt = source(-math.huge),
		FiredAt = source(-math.huge),
		DroppedAt = source(-math.huge),
		RechargeAt = source(0),
		Recharge = source(0),
	}
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Find",
			"Copy",
			"Dropped",
			"Queue",
			"Weapon",
			"Cut",
			"Tip",
			"Floor",
			"Common",
			"Epic",
			"Legendary",
			"Market",
			"Passive",
			"Ability",
			"Long",
		},
	},
	story = function(props)
		local moment = props.controls.Moment()
		local relics = {
			Dropped = source(nil),
			DroppedAt = source(-math.huge),
			Near = source(nil),
			Clock = source(0),
		}
		local toast = {
			Kind = source("New"),
			Relic = source(nil),
			Gun = source(0),
			Copies = source(1),
			At = source(-math.huge),
			Hold = source(Toast.HOLD),
			Out = source(Toast.OUT),
			Clock = relics.Clock,
		}
		local weapon = {
			Step = source(3),
			Held = source(GunsCore.STARTER_LADDER[3]),
			BoughtAt = source(-math.huge),
		}
		local state: any = { Scale = source(1), Relics = relics, Toast = toast, Weapon = weapon }
		local stir = UiClock.Motion(relics.Clock)
		local now = UiClock.Now()
		local at = now + MOMENT_AT
		stir(now + 8)

		local stage = create("Frame")({
			Name = "Stage",
			Size = UDim2.fromOffset(1920, 1080),
			BackgroundTransparency = 1,
			-- Over a bright map, where an announcement is hardest to read.
			create("ImageLabel")({
				Name = "Backdrop",
				Size = UDim2.fromScale(1, 1),
				Image = ROOT .. "stalltip/backdrop/render.png",
				ZIndex = 0,
			}),
		})
		if moment == "Tip" or moment == "Floor" then
			-- The Turtle Shell, two copies; grown in on its spring as the hand comes onto its card.
			local shown = source(0)
			task.delay(MOMENT_AT, function()
				shown(1)
			end)
			local relic = DataCore.Relics.ById[13]
			local isFloor = moment == "Floor"
			local tip = Relics.Tip({
				Scale = function()
					return 1
				end,
				Relic = function()
					return relic
				end,
				Copies = function()
					return if isFloor then 1 else 2
				end,
				Foot = function()
					if isFloor then return Translate.F("DROPPED BY {name}", { name = "MOLYI" }) end
					return Translate.F("STACK x{copies}", { copies = 2 })
				end,
				CanDrop = function()
					return not isFloor
				end,
				Shown = vide.spring(shown, 0.12, 1),
			}, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(960, 540),
			})
			tip.Parent = stage
		elseif moment == "Queue" then
			-- Three finds in a row, told in turn as HudController's queue tells them: each stays the queued while, the
			-- last its whole time.
			local ids = { 14, 18, 13 }
			local gap = Toast.IN + Toast.HOLD_QUEUED + Toast.OUT + Toast.NEXT
			for index, id in ids do
				task.delay(MOMENT_AT + (index - 1) * gap, function()
					toast.Kind("New")
					toast.Copies(1)
					toast.Hold(if index < #ids then Toast.HOLD_QUEUED else Toast.HOLD)
					toast.At(UiClock.Now())
					toast.Relic(slotOf(DataCore.Relics.ById[id], 1))
				end)
			end
			stir(now + 12)
			Toast.Build(state).Parent = stage
		elseif moment == "Weapon" or moment == "Cut" then
			-- A weapon upgrade told alone, or bought while a find is up: the find leaves at once, quickly, and the
			-- upgrade comes in its place (HudController's toasts.Weapon).
			local cutAt = MOMENT_AT + (if moment == "Cut" then 1 else 0)
			if moment == "Cut" then
				toast.Kind("New")
				toast.Hold(Toast.HOLD)
				toast.At(at)
				toast.Relic(slotOf(DataCore.Relics.ById[14], 1))
				task.delay(cutAt, function()
					local t = UiClock.Now() - toast.At()
					toast.Hold(t - Toast.IN)
					toast.Out(Toast.CUT)
				end)
			end
			task.delay(cutAt + (if moment == "Cut" then Toast.CUT + Toast.NEXT else 0), function()
				local stamp = UiClock.Now()
				weapon.BoughtAt(stamp)
				toast.Kind("Weapon")
				toast.Relic(nil)
				toast.Hold(Toast.WEAPON_HOLD)
				toast.Out(Toast.OUT)
				toast.At(stamp)
			end)
			Toast.Build(state).Parent = stage
		else
			local relic = DataCore.Relics.ById[if moment == "Dropped" then 13 else 14]
			local rarity = ERarities[moment]
			for _, other in DataCore.Relics.All do
				if rarity and other.Rarity == rarity then relic = other end
				if moment == "Long" and #other.Description > #relic.Description then relic = other end
			end
			local card = slotOf(relic, if moment == "Copy" then 2 else 1)
			if moment == "Passive" or moment == "Ability" then
				-- As the stall tells of what was bought (StallController's toastBought).
				local isAbility = moment == "Ability"
				local data: any = if isAbility then DataCore.Classes.All[1].Abilities[1] else DataCore.Upgrades.All[3]
				local good: any = slotOf({ Name = data.Name, Icon = data.Icon, Rarity = if isAbility then 4 else 3 }, 1)
				good.Kind = if isAbility then "Ability" else "Upgrade"
				good.Info = {
					Title = string.upper(data.Name),
					Line = if isAbility then data.Description else UpgradesCore.Describe(data, 3, Translate.T),
				}
				toast.Relic(good)
			elseif moment == "Market" then
				toast.Gun(DataCore.Weapons.All[1].Id)
				for _, gun in DataCore.Weapons.All do
					if gun.Rarity == "Legendary" then toast.Gun(gun.Id) end
				end
			else
				toast.Relic(card)
			end
			toast.Kind(
				if moment == "Copy"
						or moment == "Dropped"
						or moment == "Market"
					then moment
					elseif moment == "Passive" or moment == "Ability" then "Good"
					else "New"
			)
			toast.Copies(if moment == "Copy" or moment == "Passive" then 2 else 1)
			toast.At(at)
			Toast.Build(state).Parent = stage
		end
		swapImages(stage)
		return stage
	end,
}
