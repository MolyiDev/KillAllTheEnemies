-- The arena HUD with a fixed state, for rur to render beside the designer's In-Game HUD render
-- (Assets/ui/UIMatt/renders/15_In_Game_HUD.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Hud.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Phase": "Fighting"}' --dir <out>
-- The weapon card's moments (Moment: Ready, Denied, Buy, Maxed), the gun slot's (Arrive, Swap) and the squad's
-- announcements (Nuke, Heal), a bought Gold pack (GoldPack, GoldPackBig), the Gold counter fed by kills (Coins, and
-- CoinsBig for a big streak), a wave's pay (WavePay), Gold spent (Spend) and a purchase refused for want of it (Broke),
-- CHARGE NOW bought (UltBought from 62%,
-- UltBoughtEmpty from nothing), CHARGE NOW coming in as wave 11 starts (ChargeArrive) and going as the meter fills
-- (ChargeLeave), a quest finished (Quest, QuestWeekly,
-- QuestLong), the countdown's last beats (Go: 1, GO, then the wave starts) and the squad screen's (Squad opens it,
-- SquadKill opens it and scores on the second row a second later, SquadClose shuts it, SquadJoin opens it with two and
-- a third comes in a second later, SquadInvite presses INVITE, SquadLeave holds RETURN TO LOBBY until it sends, and
-- SquadTap lets go of it too soon) start 0.2 s in, for
-- `rur-native sequence`. The squad's four are his render's numbers; their faces cannot be fetched offline. The boss's
-- bar: Boss (up mid-fight, still), BossArrive, BossFight (a stream of hits that empties a segment, then a big one),
-- BossShare (the damage share from nobody: a squadmate comes onto it, then the local player, who streams hits past
-- them, then lands a big one, 0.2 s in),
-- BossFall (the Knight Shoulders won half a second after it, the Hip Pack missed), BossOwned (still, the shoulders
-- owned already), BossShield (its guards' shield up, one of four down), Way (kills streaming onto the way to the next boss,
-- completing its second segment), WayFull (the last kills fill it, it charges, and the boss comes on); the player's:
-- Hurt, Heal. They run through BossBar.Update and BarJuice.Step as the HUD does, off a scripted
-- server. A treasure body on the same bar (TreasureController.Bar): Treasure (the Gold Zombie's banner, flying into its
-- bar as it comes on, and two players start on it), TreasureRace (mid-run: the local player passes the leader as its
-- last seconds tick red), TreasureGems (the same, a Gem Zombie), TreasureDig (digging, a few last hits), TreasureJackpot
-- (the last blows, JACKPOT! and the bar flying down into its banner) and TreasureAway (it digs out: GOT AWAY with the
-- spills kept). The Cursed Totem on it (TotemController.Bar): Totem (its banner flies into its bar as it lands, two
-- players breaking it), TotemBroken (the last blows, BROKEN! and the bar flying down into its banner), TotemPrep (the
-- wave cleared with it standing: its bar steps down under the countdown) and TotemGo (the countdown's GO with it
-- standing: its bar follows the square up). The treasure hunt's own panel (HuntPanel, no bar): Hunt (it lands, a pile
-- is dug out, then a chest is found), HuntHurry (its last seconds tick red as a pile goes) and HuntFound (the last chest
-- found: ALL FOUND!, it leaves and the closing banner lands where it stood, its Gold counted up). The meteor shower's
-- own panel (MeteorPanel): Meteor (it streaks in, meteors thump it down, a crystal comes up and is chipped for Gold),
-- MeteorFuse (crystals beating over their fuses, one running red bursts, another comes up) and MeteorMined (the last
-- crystals mined out: ALL MINED!, it leaves and the closing banner lands where it stood).
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The HUD's group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from, and the Hip Pack's mesh (not public) is read from
-- its downloaded source.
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
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local AvatarPose = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AvatarPose)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local DebugInfoUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DebugInfoUI)

local hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController
local Wave = require(hud.Wave)
local Items = require(hud.Items)
local Announce = require(hud.Announce)
local HuntPanel = require(hud.HuntPanel)
local MeteorPanel = require(hud.MeteorPanel)
local Upgrades = require(hud.Upgrades)
local WeaponUpgrade = require(hud.WeaponUpgrade)
local HealthUpgrade = require(hud.HealthUpgrade)
local Shop = require(hud.Shop)
local Hotbar = require(hud.Hotbar)
local Gold = require(hud.Gold)
local HealthBar = require(hud.HealthBar)
local Squad = require(hud.Squad)
local QuestToast = require(hud.QuestToast)
local BarJuice = require(hud.BarJuice)
local BossBar = require(hud.BossBar)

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
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
}
-- The pad's buttons' pictures, from the art they were uploaded from (a keyboard's key is drawn as a cap, no picture).
local PAD_ART = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	local pad = KeyImages.GetForPad(keyCode)
	if pad ~= "" and not SWAPS[pad] then SWAPS[pad] = PAD_ART .. keyCode.Name .. ".png" end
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

local LADDER = GunsCore.STARTER_LADDER
local MOMENT_AT = 0.2
-- An event's banner is read this long before its bar comes on (HudController's EVENT_READ); the totem's comes on as it
-- lands, sooner here than in a match so a film holds the flight and the fill.
local EVENT_READ = 1.25
local TOTEM_LANDS = 1.4

-- The gun models' meshes cannot be fetched offline, so the starter guns are swapped for silhouettes of plain parts
-- (barrel, body, grip, stock), each a different length so the swap reads. SmoothPlastic, since the viewport worker
-- cannot find the Plastic atlas offline and draws nothing.
local function standIns()
	local guns = ReplicatedStorage.Models.Guns
	local function block(model: Model, size: Vector3, position: Vector3, color: Color3)
		local part = Instance.new("Part")
		part.Size = size
		part.Position = position
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.Parent = model
	end

	local starters = guns.Common
	for name, barrel in { ["1"] = 0.9, ["2"] = 2.4, ["4"] = 1.6, TerminatorGun = 1.4 } do
		local old = starters:FindFirstChild(name)
		if old then old:Destroy() end
		local model = Instance.new("Model")
		model.Name = name
		block(model, Vector3.new(1.6, 0.6, 0.35), Vector3.new(0, 0, 0), Color3.fromRGB(92, 100, 118))
		block(
			model,
			Vector3.new(barrel, 0.22, 0.2),
			Vector3.new(0.8 + barrel / 2, 0.12, 0),
			Color3.fromRGB(176, 184, 198)
		)
		block(model, Vector3.new(0.35, 0.8, 0.3), Vector3.new(-0.35, -0.6, 0), Color3.fromRGB(150, 98, 58))
		if name ~= "1" then
			block(model, Vector3.new(1.2, 0.45, 0.3), Vector3.new(-1.4, -0.15, 0), Color3.fromRGB(150, 98, 58))
		end
		model.Parent = starters
	end
end

-- A stand-in for the player's avatar on the Decoy's card: an R15 body's upper limbs as blocks, each with its rig
-- attachment, facing down -Z as a character does, with a visor worn on the head so its front shows, posed as the HUD
-- poses the real one.
local function avatar(): Model
	local model = Instance.new("Model")
	local function limb(
		name: string,
		size: Vector3,
		at: Vector3,
		color: Color3,
		joint: string?,
		jointAt: Vector3?
	): Part
		local part = Instance.new("Part")
		part.Name = name
		part.Size = size
		part.Position = at
		part.Color = color
		part.Material = Enum.Material.SmoothPlastic
		part.Anchored = true
		part.Parent = model
		if joint and jointAt then
			local attachment = Instance.new("Attachment")
			attachment.Name = joint
			attachment.Position = jointAt
			attachment.Parent = part
		end
		return part
	end

	local skin, shirt, trousers =
		Color3.fromRGB(255, 214, 120), Color3.fromRGB(60, 200, 110), Color3.fromRGB(60, 110, 255)
	limb("HumanoidRootPart", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt).Transparency = 1
	limb("UpperTorso", Vector3.new(2, 2, 1), Vector3.new(0, 3, 0), shirt)
	limb(
		"RightUpperArm",
		Vector3.new(1, 2, 1),
		Vector3.new(1.5, 3, 0),
		skin,
		"RightShoulderRigAttachment",
		Vector3.new(-0.5, 0.75, 0)
	)
	limb(
		"LeftUpperArm",
		Vector3.new(1, 2, 1),
		Vector3.new(-1.5, 3, 0),
		skin,
		"LeftShoulderRigAttachment",
		Vector3.new(0.5, 0.75, 0)
	)
	limb(
		"RightUpperLeg",
		Vector3.new(1, 2, 1),
		Vector3.new(0.5, 1, 0),
		trousers,
		"RightHipRigAttachment",
		Vector3.new(0, 1, 0)
	)
	limb(
		"LeftUpperLeg",
		Vector3.new(1, 2, 1),
		Vector3.new(-0.5, 1, 0),
		trousers,
		"LeftHipRigAttachment",
		Vector3.new(0, 1, 0)
	)
	local head = limb(
		"Head",
		Vector3.new(1.2, 1.2, 1.2),
		Vector3.new(0, 4.6, 0),
		skin,
		"NeckRigAttachment",
		Vector3.new(0, -0.6, 0)
	)

	local visor = Instance.new("Accessory")
	local handle = limb("Handle", Vector3.new(0.9, 0.3, 0.2), Vector3.new(0, 4.75, -0.6), Color3.fromRGB(30, 30, 50))
	local weld = Instance.new("Weld")
	weld.Part0 = handle
	weld.Part1 = head
	weld.Parent = handle
	handle.Parent = visor
	visor.Parent = model

	AvatarPose.Apply(model, AvatarPose.DOLL)
	return model
end

-- His render's four rows, the first the local player's.
local SQUAD_ROWS = { { 42, 3, 1250 }, { 35, 5, 980 }, { 61, 2, 2400 }, { 18, 7, 420 } }

local function member(index: number)
	local row = SQUAD_ROWS[index]
	return {
		Name = "Username",
		UserId = 0,
		IsSelf = index == 1,
		ClassName = source("Human"),
		Kills = source(row[1]),
		Deaths = source(row[2]),
		Cash = source(row[3]),
		KilledAt = source(-math.huge),
		DiedAt = source(-math.huge),
		JoinedAt = source(-math.huge),
	}
end

local function squad()
	local members = {}
	for index in SQUAD_ROWS do
		members[index] = member(index)
	end

	return members
end

local function state(phase: string, moment: string)
	return {
		Scale = source(1),
		TopbarRight = source(0),
		Now = source(os.clock()),
		Breath = source(os.clock()),
		Phase = source(phase),
		PhaseAt = source(-math.huge),
		PreviousPhase = source(if phase == "Preparing" then "Fighting" else "Preparing"),
		Round = source(2),
		Countdown = source(3),
		CountdownAt = source(-math.huge),
		IsRestOpen = source(false),
		IsRestPaused = source(false),
		RestClosedAt = source(-math.huge),
		IsBossRound = source(false),
		Votes = source(0),
		VotesNeeded = source(1),
		CanSkip = source(phase == "Fighting"),
		SkipProgress = source(if phase == "Fighting" then 1 else 0.3),
		SkipOpenedAt = source(-math.huge),
		VotesAt = source(-math.huge),
		IsAutoSkip = source(false),
		Boss = {
			Name = source(""),
			Bar = BarJuice.NewTrack(),
			Breaks = BarJuice.NewTrack(),
			Shares = {
				{
					Name = source(""),
					IsSelf = source(false),
					Share = source(0),
					Lead = source(0),
					Glow = source(0),
					EnteredAt = source(-math.huge),
					Cut = source(0),
				},
				{
					Name = source(""),
					IsSelf = source(false),
					Share = source(0),
					Lead = source(0),
					Glow = source(0),
					EnteredAt = source(-math.huge),
					Cut = source(0),
				},
			},
			SwappedAt = source(-math.huge),
			AppearedAt = source(-math.huge),
			Broken = source(0),
			BrokeAt = source(-math.huge),
			DefeatedAt = source(-math.huge),
			Guards = source(0),
			GuardsTotal = source(0),
			Way = BarJuice.NewTrack(),
			Filled = source(0),
			FilledAt = source(-math.huge),
			FullAt = source(-math.huge),
			Surge = source(0),
			Drops = source({}),
			DropWonAt = { source(-math.huge), source(-math.huge), source(-math.huge), source(-math.huge) },
			Treasure = source(nil),
			Event = source(nil),
			Escaped = source(false),
			Seconds = source(-1),
			IsDigging = source(false),
			Cut = source(0),
			CutAt = source(-math.huge),
			SecondAt = source(-math.huge),
		},
		NextBossName = source("The Cove King"),
		NextBossIcon = source(EIcons.SkeletonTRex),
		NextBossRound = source(15),
		Gold = source(60),
		GoldShown = source(60),
		GoldDeniedAt = source(-math.huge),
		Wallet = Gold.NewWallet(),
		Health = source(82),
		MaxHealth = source(100),
		BarHealth = source(82),
		BarMax = source(100),
		HealthTrack = BarJuice.NewTrack(),
		IsDown = source(false),
		Head = source(nil),
		IsFirstPerson = source(false),
		Vignette = source(0),
		VignetteColor = source(Color3.new()),
		Squad = source(squad()),
		IsSquadOpen = source(false),
		SquadToggledAt = source(-math.huge),
		CanInvite = source(false),
		InvitedAt = source(-math.huge),
		Leave = {
			Fill = source(0),
			TappedAt = source(-math.huge),
			SentAt = source(-math.huge),
			Word = source("Rest"),
		},
		RunSeconds = source(0),
		EnemyCount = source(0),
		IsNukePrompted = source(false),
		IsHealPrompted = source(false),
		Announce = {
			Kind = source(""),
			Name = source(""),
			Count = source(0),
			At = source(-math.huge),
			LeftAt = source(-math.huge),
			FromBar = source(false),
		},
		Hunt = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			Chests = source(0),
			Found = source(0),
			FoundAt = source(-math.huge),
			Left = source(0),
			DugAt = source(-math.huge),
			Seconds = source(0),
			TickAt = source(-math.huge),
		},
		Meteor = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			Meteors = source(0),
			Landed = source(0),
			LandedAt = source(-math.huge),
			MinedAt = source(-math.huge),
			LostAt = source(-math.huge),
			Gold = source(0),
			GoldFrom = source(0),
			GoldAt = source(-math.huge),
			Crystals = source(0),
			Slots = (function()
				local slots = {}
				for index = 1, MeteorPanel.SLOTS do
					slots[index] = {
						State = source(0),
						At = source(-math.huge),
						Stage = source(0),
						StepAt = source(-math.huge),
						Fuse = source(1),
					}
				end
				return slots
			end)(),
		},
		GoldPack = {
			Amount = source(0),
			At = source(-math.huge),
		},
		Quest = {
			Id = source(0),
			Board = source(1),
			At = source(-math.huge),
			Hold = source(QuestToast.HOLD),
			Clock = source(os.clock()),
		},
		Gun = source(DataCore.Weapons.ById[LADDER[1].Gun]),
		GunAt = source(-math.huge),
		IsReviveOffered = source(false),
		CanRevive = false,
		Weapon = {
			Offer = source(LADDER[2]),
			Held = source(LADDER[1]),
			Step = source(1),
			CanAfford = source(false),
			Clock = source(math.huge),
			BoughtAt = source(-math.huge),
			LandAt = source(-math.huge),
			AskedAt = source(-math.huge),
			DeniedAt = source(-math.huge),
			ReadyAt = source(-math.huge),
		},
		Vital = {
			Level = source(0),
			Price = source(40),
			Paid = source(0),
			CanAfford = source(true),
			Clock = source(math.huge),
			BoughtAt = source(-math.huge),
			LandAt = source(-math.huge),
			AskedAt = source(-math.huge),
			DeniedAt = source(-math.huge),
			ReadyAt = source(-math.huge),
			-- The middle of the bar drawn below, where the designer drew it over his character.
			BarAt = source(UDim2.fromOffset(1241, 505)),
		},
		-- The Human class: the Decoy ready, the Foam Cannon part way through its cooldown, the ultimate at 62%.
		ClassId = source(1),
		Abilities = {
			{
				Slot = 1,
				Name = "Decoy",
				Kind = "Decoy",
				Key = Enum.KeyCode.Q,
				Accent = Color3.fromRGB(255, 46, 139),
				Cost = source(40),
				Cooling = source(0),
				Seconds = source(0),
				UsedAt = source(-math.huge),
				DeniedAt = source(-math.huge),
				ReadyAt = source(-math.huge),
			},
			{
				Slot = 2,
				Name = "Foam Cannon",
				Kind = "FoamCannon",
				Key = Enum.KeyCode.E,
				Accent = Color3.fromRGB(158, 186, 217),
				Cost = source(50),
				Cooling = source(0.6),
				Seconds = source(7),
				UsedAt = source(-math.huge),
				DeniedAt = source(-math.huge),
				ReadyAt = source(-math.huge),
			},
		},
		Ultimate = {
			Slot = 3,
			Name = "Orbital Cannon",
			Kind = "OrbitalCannon",
			Key = Enum.KeyCode.G,
			Charge = source(0.62),
			IsReady = source(false),
			Burning = source(0),
			ChargedAt = source(-math.huge),
			UsedAt = source(-math.huge),
			DeniedAt = source(-math.huge),
			CanBuy = true,
			BoughtAt = source(-math.huge),
			LandedAt = source(-math.huge),
		},
		Avatar = source(avatar()),
		Keys = {
			Skip = Enum.KeyCode.N,
			Upgrade = Enum.KeyCode.V,
			Health = Enum.KeyCode.C,
			Gun = function()
				return Enum.KeyCode.One
			end,
		},
		PadKeys = {
			Skip = Enum.KeyCode.DPadRight,
			AutoSkip = Enum.KeyCode.DPadLeft,
			Upgrade = Enum.KeyCode.DPadDown,
			Health = Enum.KeyCode.DPadUp,
			Previous = Enum.KeyCode.ButtonL1,
			Next = Enum.KeyCode.ButtonR1,
		},
	}
end

local function noop() end

local ACTIONS = {
	VoteStart = noop,
	ToggleAutoSkip = noop,
	UpgradeWeapon = noop,
	UpgradeHealth = noop,
	CastAbility = noop,
	Revive = noop,
	BuyProduct = noop,
	CloseSquad = noop,
	InviteFriend = noop,
	HoldLeave = noop,
}

return {
	vide = vide,
	controls = {
		Phase = { "Preparing", "Fighting" },
		-- Drawn as on a touch screen (Pad.IsTouch): no key badges, the Gold packs beside the UPGRADES column.
		Touch = false,
		-- Drawn as with a pad in hand (Pad.IsActive): its buttons' pictures instead of the keys.
		Pad = false,
		-- The debug readout up in the corner, as the settings' DEBUG INFO draws it in a match.
		Debug = false,
		Moment = {
			"Rest",
			"Ready",
			"Denied",
			"Buy",
			"Maxed",
			"Arrive",
			"Swap",
			"Nuke",
			"Heal",
			"HealthBuy",
			"HealthMaxed",
			"Boss",
			"BossArrive",
			"BossFight",
			"BossShare",
			"BossFall",
			"BossOwned",
			"BossShield",
			"Way",
			"WayFull",
			"Treasure",
			"TreasureRace",
			"TreasureGems",
			"TreasureDig",
			"TreasureJackpot",
			"TreasureAway",
			"Totem",
			"TotemBroken",
			"TotemPrep",
			"TotemGo",
			"Hunt",
			"HuntHurry",
			"HuntFound",
			"Meteor",
			"MeteorFuse",
			"MeteorMined",
			"Hurt",
			"Heal",
			"GoldPack",
			"GoldPackBig",
			"Coins",
			"CoinsBig",
			"WavePay",
			"Spend",
			"Broke",
			"UltBought",
			"UltBoughtEmpty",
			"ChargeArrive",
			"ChargeLeave",
			"Squad",
			"SquadKill",
			"SquadClose",
			"SquadJoin",
			"SquadInvite",
			"SquadLeave",
			"SquadTap",
			"Quest",
			"QuestWeekly",
			"QuestLong",
			"Go",
			"RestIn",
			"Resting",
			"RestPaused",
			"RestHot",
			"RestOut",
			"RestAway",
		},
	},
	story = function(props)
		standIns()
		Pad.IsTouch(props.controls.Touch())
		Pad.IsActive(props.controls.Pad())
		local moment = props.controls.Moment()
		local hudState = state(props.controls.Phase(), moment)
		-- Built with the column below; the moments that throw it run later.
		local chargeFlight = nil
		local weapon = hudState.Weapon
		local startedAt = os.clock()
		local at = startedAt + MOMENT_AT
		-- The Gold the server has credited and what of it is still flying in as coins, and what changes them (seconds
		-- from the story's start, the change to Gold, the change to what flies), stepped through Gold.Step as
		-- HudController does.
		local wallet = { Gold = 60, Pending = 0, Events = {} :: { { number } } }
		local function event(seconds: number, gold: number, pending: number)
			table.insert(wallet.Events, { seconds, gold, pending })
		end
		-- A kill's Gold credited with its four coins, which land on CoinsController's hangs: gaps closing over 0.22 s
		-- from 0.3 s after the kill.
		local function kill(seconds: number, amount: number)
			event(seconds, amount, amount)
			for coin = 1, 4 do
				event(seconds + 0.3 + 0.22 * ((coin - 1) / 3) ^ 0.8, 0, -amount / 4)
			end
		end
		if moment == "Ready" then
			wallet.Gold = 160
			weapon.CanAfford(true)
			weapon.ReadyAt(at)
		elseif moment == "Denied" then
			weapon.DeniedAt(at)
		elseif moment == "Buy" or moment == "Maxed" then
			local step = if moment == "Buy" then 2 else #LADDER
			weapon.Step(step)
			weapon.Held(LADDER[step])
			weapon.Offer(LADDER[step + 1])
			weapon.BoughtAt(at)
			weapon.LandAt(at + WeaponUpgrade.Timing.FLIGHT)
			hudState.Gun(DataCore.Weapons.ById[LADDER[step].Gun])
		elseif moment == "HealthBuy" then
			-- 82 of 100 becomes 102 of 120: the bar holds the old numbers until the kit lands, then grows.
			local vital = hudState.Vital
			vital.Level(1)
			vital.Paid(40)
			vital.Price(80)
			vital.CanAfford(false)
			vital.BoughtAt(at)
			vital.LandAt(at + HealthUpgrade.Timing.LAND)
			hudState.Health(102)
			hudState.MaxHealth(120)
		elseif moment == "HealthMaxed" then
			hudState.Vital.Level(5)
			hudState.Vital.Price(nil)
			hudState.MaxHealth(200)
			hudState.BarMax(200)
			hudState.Health(200)
			hudState.BarHealth(200)
		elseif moment == "Arrive" then
			local gun = hudState.Gun()
			hudState.Gun(nil)
			task.delay(MOMENT_AT, hudState.Gun, gun)
		elseif moment == "Swap" then
			hudState.Gun(DataCore.Weapons.ById[LADDER[2].Gun])
			hudState.GunAt(at)
		elseif moment == "Nuke" or moment == "Heal" then
			hudState.Announce.Kind(moment)
			hudState.Announce.Name("Molyi")
			hudState.Announce.Count(137)
			hudState.Announce.At(at)
		elseif moment == "Hunt" or moment == "HuntHurry" or moment == "HuntFound" then
			-- As HudController's updateHunt and the controller's signals stamp it: three players, 15 piles.
			local hunt = hudState.Hunt
			local isLanding = moment == "Hunt"
			hunt.At(if isLanding then at else startedAt - 5)
			hunt.Chests(3)
			hunt.Found(if isLanding then 0 else 2)
			hunt.Left(if isLanding then 15 else 4)
			hunt.Seconds(if isLanding then 88 elseif moment == "HuntHurry" then 9 else 31)
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			if isLanding then
				later(1.1, function()
					hunt.Left(14)
					hunt.DugAt(os.clock())
				end)
				later(1.9, function()
					hunt.Left(13)
					hunt.DugAt(os.clock())
					hunt.Found(1)
					hunt.FoundAt(os.clock())
				end)
			elseif moment == "HuntHurry" then
				for tick = 1, 3 do
					later(tick - 0.6, function()
						hunt.Seconds(9 - tick)
						hunt.TickAt(os.clock())
					end)
				end
				later(1.2, function()
					hunt.Left(3)
					hunt.DugAt(os.clock())
				end)
			else
				later(0.3, function()
					hunt.Left(3)
					hunt.DugAt(os.clock())
					hunt.Found(3)
					hunt.FoundAt(os.clock())
				end)
				later(1, function()
					hunt.Outcome(0)
					hunt.EndedAt(os.clock())
					hudState.Announce.Kind("HuntDone")
					hudState.Announce.Name("TREASURE HUNT")
					hudState.Announce.Count(486)
					hudState.Announce.At(os.clock() + HuntPanel.LEAVE_SECONDS)
				end)
			end
		elseif moment == "Meteor" or moment == "MeteorFuse" or moment == "MeteorMined" then
			-- As HudController's syncMeteor and the controller's signals stamp it: three players, 18 meteors, 5
			-- crystals.
			local shower = hudState.Meteor
			local slots = shower.Slots
			local isLanding = moment == "Meteor"
			shower.At(if isLanding then at else startedAt - 8)
			shower.Meteors(18)
			shower.Crystals(5)
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			-- Place `index` turned to `slotState` now, with its gesture.
			local function turn(index: number, slotState: number, fuse: number?)
				local now = os.clock()
				slots[index].State(slotState)
				slots[index].At(now)
				if fuse then slots[index].Fuse(fuse) end
				if slotState == 2 then shower.MinedAt(now) end
				if slotState == 3 then shower.LostAt(now) end
			end
			local function land()
				shower.Landed(shower.Landed() + 1)
				shower.LandedAt(os.clock())
			end
			local function pay(gold: number)
				local now = os.clock()
				local rolled = Motion.Out(Motion.Progress(now, shower.GoldAt(), MeteorPanel.ROLL_SECONDS))
				shower.GoldFrom(math.round(Motion.Lerp(shower.GoldFrom(), shower.Gold(), rolled)))
				shower.GoldAt(now)
				shower.Gold(shower.Gold() + gold)
			end
			local function chip(index: number)
				slots[index].Stage(slots[index].Stage() + 1)
				slots[index].StepAt(os.clock())
			end
			if isLanding then
				later(0.7, land)
				later(1.2, land)
				later(1.6, function()
					land()
					turn(1, 1, 1)
				end)
				later(2.3, function()
					chip(1)
					pay(24)
				end)
				later(2.8, function()
					chip(1)
					pay(24)
				end)
			else
				shower.Landed(11)
				shower.Gold(132)
				shower.GoldFrom(132)
				slots[1].State(2)
				slots[2].State(3)
				slots[3].State(1)
				slots[3].At(startedAt - 9)
				slots[3].Fuse(0.3)
				slots[4].State(1)
				slots[4].At(startedAt - 3)
				slots[4].Fuse(0.75)
				-- Its fuse, as syncMeteor writes it (whole steps of the bar).
				task.spawn(function()
					while slots[3].State() == 1 and slots[3].Fuse() > 0 do
						task.wait(13 / MeteorPanel.FUSE_STEPS)
						slots[3].Fuse(math.max(slots[3].Fuse() - 1 / MeteorPanel.FUSE_STEPS, 0))
						slots[4].Fuse(math.max(slots[4].Fuse() - 1 / MeteorPanel.FUSE_STEPS, 0))
					end
				end)
				later(0.5, land)
				if moment == "MeteorMined" then
					-- Late in a long run, crossing into five digits (drawn smaller).
					shower.Gold(9860)
					shower.GoldFrom(9860)
					slots[2].State(2)
					later(0.3, function()
						turn(5, 1, 0.9)
					end)
				end
				if moment == "MeteorFuse" then
					later(1.1, function()
						chip(4)
						pay(18)
					end)
					later(2.2, function()
						turn(3, 3)
					end)
					later(2.8, function()
						land()
						turn(5, 1, 1)
					end)
				else
					later(0.9, function()
						turn(3, 2)
						pay(60)
					end)
					later(1.6, function()
						turn(4, 2)
						pay(60)
					end)
					later(2.2, function()
						turn(5, 2)
						pay(80)
					end)
					later(2.6, function()
						shower.Outcome(0)
						shower.EndedAt(os.clock())
						hudState.Announce.Kind("MeteorDone")
						hudState.Announce.Name("METEOR SHOWER")
						hudState.Announce.Count(shower.Gold())
						hudState.Announce.At(os.clock() + MeteorPanel.LEAVE_SECONDS)
					end)
				end
			end
		elseif moment == "Totem" then
			hudState.Announce.Kind("TotemOn")
			hudState.Announce.Name("CURSED TOTEM!")
			hudState.Announce.Count(0)
			hudState.Announce.At(at)
		elseif moment == "TotemBroken" then
			-- Born out of the bar as it falls (HudController's announceEventEnd).
			task.delay(MOMENT_AT + 0.6, function()
				Announce.FromBar(hudState, "TotemDown", "CURSED TOTEM", 420, os.clock())
			end)
		elseif moment == "Treasure" then
			hudState.Announce.Kind("GoldOn")
			hudState.Announce.Name("GOLD ZOMBIE!")
			hudState.Announce.Count(0)
			hudState.Announce.At(at)
		elseif moment == "TreasureJackpot" then
			task.delay(MOMENT_AT + 0.6, function()
				Announce.FromBar(hudState, "GoldDown", "GOLD ZOMBIE DOWN", 486, os.clock())
			end)
		elseif string.sub(moment, 1, 5) == "Quest" then
			-- A daily quest, a weekly one, and the longest title on either board.
			local id = if moment == "QuestWeekly" then 110 elseif moment == "QuestLong" then 10 else 1
			hudState.Quest.Board(if moment == "QuestWeekly" then 2 else 1)
			hudState.Quest.Id(id)
			hudState.Quest.At(at)
		elseif moment == "GoldPack" or moment == "GoldPackBig" then
			-- The counter lands on the new amount as the last coin does (CoinsController holds it back until then).
			local amount = if moment == "GoldPack" then 1000 else 99999
			hudState.GoldPack.Amount(amount)
			hudState.GoldPack.At(at)
			-- Its 24 coins land on gaps that close, from FIRST to LAST (CoinFlight.Shower).
			event(MOMENT_AT, amount, amount)
			local each = amount // 24
			for coin = 1, 24 do
				local share = ((coin - 1) / 23) ^ 0.8
				event(MOMENT_AT + 0.62 + (1.5 - 0.62) * share, 0, -(if coin == 24 then amount - each * 23 else each))
			end
		elseif moment == "Coins" then
			-- Three kills a second for two seconds, 8 Gold each: a streak that banks small.
			for index = 0, 5 do
				kill(MOMENT_AT + index / 3, 8)
			end
		elseif moment == "CoinsBig" then
			-- A crowd mown down: seven kills a second for three seconds, the feed full, banked big.
			for index = 0, 20 do
				kill(MOMENT_AT + index / 7, 8)
			end
		elseif moment == "WavePay" then
			-- A wave's pay: Gold with no coins, rolled in.
			event(MOMENT_AT, 250, 0)
		elseif moment == "Spend" then
			wallet.Gold = 160
			event(MOMENT_AT, -100, 0)
		elseif moment == "Broke" then
			hudState.GoldDeniedAt(at)
		elseif moment == "UltBought" or moment == "UltBoughtEmpty" then
			-- CHARGE NOW bought with the meter at 62% or empty, as HudController plays it: the bar climbs with each
			-- landing, and the card fills on the last.
			local ult = hudState.Ultimate
			local from = if moment == "UltBought" then 0.62 else 0
			hudState.Round(12)
			ult.Charge(from)
			task.delay(MOMENT_AT, function()
				local now = os.clock()
				ult.BoughtAt(now)
				chargeFlight.Throw(from, now, function(owed: number)
					ult.LandedAt(os.clock())
					ult.Charge(1 - owed)
					if owed == 0 then
						ult.IsReady(true)
						ult.ChargedAt(os.clock())
					end
				end)
			end)
		elseif moment == "ChargeArrive" then
			hudState.Round(10)
			task.delay(MOMENT_AT, hudState.Round, 11)
		elseif moment == "ChargeLeave" then
			-- The meter fills by kills: the card answers, the slab goes.
			local ult = hudState.Ultimate
			hudState.Round(12)
			ult.Charge(0.97)
			task.delay(MOMENT_AT, function()
				ult.Charge(1)
				ult.IsReady(true)
				ult.ChargedAt(os.clock())
			end)
		elseif moment == "Squad" or moment == "SquadKill" then
			hudState.Round(2)
			hudState.RunSeconds(19)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(true)
				hudState.SquadToggledAt(os.clock())
			end)
			if moment == "SquadKill" then
				task.delay(MOMENT_AT + 1.2, function()
					local member = hudState.Squad()[2]
					member.Kills(member.Kills() + 3)
					member.Cash(member.Cash() + 45)
					member.KilledAt(os.clock())
					local downed = hudState.Squad()[4]
					downed.Deaths(downed.Deaths() + 1)
					downed.DiedAt(os.clock())
				end)
			end
		elseif moment == "TotemPrep" then
			-- The wave is cleared with the totem standing: its bar steps down out of the countdown's way.
			hudState.Phase("Fighting")
			hudState.PreviousPhase("Fighting")
			hudState.Countdown(10)
			task.delay(MOMENT_AT, function()
				hudState.PreviousPhase("Fighting")
				hudState.Phase("Preparing")
				hudState.PhaseAt(os.clock())
				hudState.CountdownAt(os.clock())
			end)
		elseif moment == "Go" or moment == "TotemGo" then
			-- The countdown's last beats in the Preparing phase: 1, then GO, then the wave starts and the square is
			-- swallowed, as the server's phase lands a beat after the count runs out.
			hudState.Phase("Preparing")
			hudState.PreviousPhase("Fighting")
			hudState.Countdown(1)
			hudState.CountdownAt(startedAt)
			task.delay(MOMENT_AT, function()
				hudState.Countdown(0)
				hudState.CountdownAt(os.clock())
			end)
			task.delay(MOMENT_AT + 0.6, function()
				hudState.PreviousPhase("Preparing")
				hudState.Phase("Fighting")
				hudState.PhaseAt(os.clock())
			end)
		elseif string.sub(moment, 1, 4) == "Rest" and moment ~= "Rest" then
			-- The rest after a boss on the wave plate. RestIn: the boss wave cleared, REST rises in; Resting, RestPaused,
			-- RestHot: settled, held by the host, its last seconds; RestOut: the rest runs out into the countdown;
			-- RestAway: the rest closed while the aircraft takes others home.
			hudState.Round(15)
			hudState.IsBossRound(true)
			hudState.IsRestOpen(moment ~= "RestAway")
			hudState.IsRestPaused(moment == "RestPaused")
			hudState.Countdown(if moment == "RestHot" then 3 elseif moment == "RestOut" then 1 else 38)
			hudState.CountdownAt(if moment == "RestHot" then startedAt - 0.1 else -math.huge)
			if moment == "RestIn" then
				hudState.Phase("Fighting")
				hudState.PreviousPhase("Preparing")
				task.delay(MOMENT_AT, function()
					hudState.PreviousPhase("Fighting")
					hudState.Phase("Resting")
					hudState.PhaseAt(os.clock())
				end)
			else
				hudState.Phase("Resting")
				hudState.PreviousPhase("Fighting")
			end
			if moment == "RestOut" then
				task.delay(MOMENT_AT, function()
					hudState.Countdown(0)
					hudState.CountdownAt(os.clock())
				end)
				task.delay(MOMENT_AT + 0.5, function()
					hudState.IsRestOpen(false)
					hudState.RestClosedAt(os.clock())
					hudState.PreviousPhase("Resting")
					hudState.Phase("Preparing")
					hudState.PhaseAt(os.clock())
					hudState.Round(16)
					hudState.IsBossRound(false)
					hudState.Countdown(10)
					hudState.CountdownAt(os.clock())
				end)
			elseif moment == "RestAway" then
				hudState.RestClosedAt(startedAt + MOMENT_AT)
			end
		elseif moment == "SquadJoin" or moment == "SquadInvite" or moment == "SquadLeave" or moment == "SquadTap" then
			-- Two in the run and room for more: the open place under them.
			hudState.Round(7)
			hudState.RunSeconds(312)
			hudState.Squad({ member(1), member(2) })
			hudState.CanInvite(true)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(true)
				hudState.SquadToggledAt(os.clock())
			end)
			local leave = hudState.Leave
			if moment == "SquadJoin" then
				task.delay(MOMENT_AT + 1.2, function()
					local joined = member(3)
					joined.JoinedAt(os.clock())
					hudState.Squad({ member(1), member(2), joined })
				end)
			elseif moment == "SquadInvite" then
				task.delay(MOMENT_AT + 1.2, function()
					hudState.InvitedAt(os.clock())
				end)
			elseif moment == "SquadLeave" or moment == "SquadTap" then
				-- The hold as HudController steps it: a fill on the clock, then sent (or let go at a third).
				local holdSeconds = if moment == "SquadLeave" then 0.9 else 0.3
				task.delay(MOMENT_AT + 1.2, function()
					local heldAt = os.clock()
					leave.Word("Hold")
					while os.clock() - heldAt < holdSeconds do
						leave.Fill(math.clamp((os.clock() - heldAt) / 0.9, 0, 1))
						task.wait()
					end
					if moment == "SquadLeave" then
						leave.Fill(1)
						leave.SentAt(os.clock())
						leave.Word("Sent")
						return
					end
					leave.TappedAt(os.clock())
					local from, at = leave.Fill(), os.clock()
					while leave.Fill() > 0 do
						leave.Fill(math.max(from - (os.clock() - at) / 0.35, 0))
						task.wait()
					end
					task.wait(1.2)
					leave.Word("Rest")
				end)
			end
		elseif moment == "SquadClose" then
			hudState.RunSeconds(19)
			hudState.IsSquadOpen(true)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(false)
				hudState.SquadToggledAt(os.clock())
			end)
		end

		-- The scripted server: the boss's health and the local player's part in it, by seconds since the story began, and
		-- the local player's health.
		-- In WayFull the way fills a second in, and the boss comes on as RoundService brings it.
		local wayFullAt = MOMENT_AT + 1 + RoundCore.BOSS_ARRIVE_SECONDS
		local bossAt = startedAt
			+ (if moment == "BossArrive" then MOMENT_AT elseif moment == "WayFull" then wayFullAt else -5)
		-- The way: 400 bodies, kills coming in batches ten times a second, as the server sends them.
		local function wayKills(t: number): number
			local batches = math.max(math.floor((t - MOMENT_AT) * 10), 0)
			if moment == "Way" then return math.min(185 + 2 * batches, 230) end
			if moment == "WayFull" then return math.min(380 + 2 * batches, 400) end
			return 120
		end
		local isBossMoment = string.sub(moment, 1, 4) == "Boss"
		local function bossShare(t: number): (number, number)
			if moment == "Boss" or moment == "BossShield" or moment == "BossOwned" or moment == "BossShare" then
				return 0.62, 0.18
			end
			if moment == "BossArrive" or moment == "WayFull" then return 1, 0 end
			if moment == "BossFight" then
				-- Ten blows a second from 0.79 down past the first segment's end, then a heavy one.
				local blows = math.clamp(math.floor((t - MOMENT_AT) * 10), 0, 14)
				local share = 0.79 - 0.006 * blows - (if t >= MOMENT_AT + 2 then 0.09 else 0)
				return share, (0.79 - share) * 0.9 + 0.1
			end
			-- BossFall: one blow, then the last.
			return if t >= MOMENT_AT then 0.02 else 0.06, 0.31
		end

		local function health(t: number): number
			if moment == "Hurt" then
				return 82 - (if t >= MOMENT_AT then 18 else 0) - (if t >= MOMENT_AT + 0.5 then 9 else 0)
			end
			if moment == "Heal" then return if t >= MOMENT_AT then 90 else 40 end
			return hudState.Health()
		end

		-- Its guards' shield up, one of four down.
		if moment == "BossShield" then
			hudState.Boss.Guards(3)
			hudState.Boss.GuardsTotal(4)
		end
		if moment == "Boss" or isBossMoment or moment == "WayFull" then
			hudState.Round(15)
			hudState.IsBossRound(true)
			hudState.NextBossRound(15)
		end
		if moment == "Heal" then
			hudState.Health(40)
			hudState.BarHealth(40)
		end

		local memory = BossBar.NewMemory()
		local healthChase = BarJuice.NewChase(hudState.BarHealth())
		local seen = {
			DataId = 0,
			Name = "",
			Share = 0,
			Top = { { UserId = 0, Name = "", Share = 0 }, { UserId = 0, Name = "", Share = 0 } },
			SelfId = 1,
			IsRunning = true,
			WayKills = 0,
			WayNeeded = 400,
			Drops = {},
			WonAt = {},
		}
		-- The T-Rex's real drops; the shoulders owned in BossOwned, and won half a second after the fall in BossFall.
		for index, item in EquipmentCore.DropsOf(EEnemiesIds.TRex) do
			local drop = item.Drop :: any
			seen.Drops[index] = {
				Id = item.Id,
				Chance = drop.Chance,
				IsOwned = moment == "BossOwned" and item.Id == EEquipmentIds.KnightShoulders,
			}
		end
		-- A stand-in third piece, so the bench shows a list as long as the reference's.
		table.insert(seen.Drops, { Id = EEquipmentIds.KnightHelmet, Chance = 0.3, IsOwned = false })
		-- A treasure body, by seconds since the story began (u, from the moment): up from the start but in Treasure,
		-- where it comes on; its health and the two lines' shares and cuts as EventsService sends them, ten times a second.
		local isTreasureMoment = string.sub(moment, 1, 8) == "Treasure"
		local treasureLook = if moment == "TreasureGems"
			then { Accent = Theme.Color.Gem, Icon = EIcons.Gem, Currency = "Gems" }
			else { Accent = Theme.Palette.Gold, Icon = EIcons.GoldCoin, Currency = "Gold" }
		local function seeTreasure(t: number)
			local u = math.floor(math.max(t - MOMENT_AT, 0) * 10) / 10
			local isGems = moment == "TreasureGems"
			-- Its pot for two: the jackpot part, and what one spill pays.
			local jackpot = if isGems then 24 else 360
			local isRace = moment == "TreasureRace" or isGems
			local mine, theirs, health, seconds = 0, 0, 1, 14 - math.floor(u)
			if moment == "Treasure" then
				mine = if u >= 0.9 then 0.03 * (u - 0.9) else 0
				theirs = if u >= 0.5 then 0.05 * (u - 0.5) else 0
			elseif isRace then
				-- They lead; the local player streams faster and passes them at about 1.6 s, as the last seconds run.
				theirs = 0.3 + 0.03 * u
				mine = 0.22 + 0.08 * u
				seconds = math.max(7 - math.floor(u), 0)
			elseif moment == "TreasureDig" then
				theirs, mine = 0.31, 0.38 + 0.04 * u
				seconds = -1
			else
				theirs, mine = 0.34, 0.5 + (if u >= 0.3 then 0.08 else 0) + (if u >= 0.6 then 0.08 else 0)
				seconds = if moment == "TreasureAway" then -1 else 3
			end
			health = math.max(1 - mine - theirs, 0)
			local isOver = (moment == "TreasureJackpot" or moment == "TreasureAway") and u >= 0.6
			local spills = math.floor(mine * 10)
			local myCut = spills * (if isGems then 1 else 12) + math.floor(jackpot * mine)
			local theirCut = math.floor(theirs * 10) * (if isGems then 1 else 12) + math.floor(jackpot * theirs)
			seen.DataId = if isOver then 0 else EEnemiesIds.GoldZombie
			seen.Name = if isOver then "" elseif isGems then "GEM ZOMBIE" else "GOLD ZOMBIE"
			seen.Share = if isOver and moment == "TreasureJackpot" then 0 else health
			seen.Treasure = treasureLook
			seen.IsDigging = moment == "TreasureDig" or moment == "TreasureAway"
			seen.Seconds = seconds
			seen.IsEscaped = moment == "TreasureAway"
			seen.Cut = if isOver and moment == "TreasureJackpot" then 486 elseif isOver then spills * 12 else myCut
			local me = { 1, "Molyi", mine, myCut }
			local them = { 2, "Dragonslayer99", theirs, theirCut }
			for rank, who in (if mine > theirs then { me, them } else { them, me }) do
				local line = seen.Top[rank]
				local isOn = who[3] > 0
				line.UserId = if isOn then who[1] else 0
				line.Name = if isOn then who[2] else ""
				line.Share = if isOn then who[3] else 0
				line.Cut = if isOn then who[4] else 0
			end
		end
		-- The Cursed Totem, the same way: up from the start but in Totem, where it lands; its health, the two lines'
		-- shares and cuts of its prize (a Gold Zombie's pot for two) ten times a second, and the seconds before it sinks.
		local isTotemMoment = string.sub(moment, 1, 5) == "Totem"
		local function seeTotem(t: number)
			local from = if moment == "Totem" then MOMENT_AT + TOTEM_LANDS else MOMENT_AT
			local u = math.floor(math.max(t - from, 0) * 10) / 10
			local mine, theirs
			if moment == "Totem" then
				mine = if u >= 0.9 then 0.04 * (u - 0.9) else 0
				theirs = if u >= 0.5 then 0.06 * (u - 0.5) else 0
			else
				theirs, mine = 0.3, 0.52 + (if u >= 0.3 then 0.09 else 0) + (if u >= 0.6 then 0.09 else 0)
			end
			local isOver = moment == "TotemBroken" and u >= 0.6
			local pot = 690
			local myCut, theirCut = math.floor(pot * mine), math.floor(pot * theirs)
			seen.DataId = if isOver then 0 else EEnemiesIds.CursedTotem
			seen.Name = if isOver then "" else "CURSED TOTEM"
			seen.Share = if isOver then 0 else math.max(1 - mine - theirs, 0)
			seen.Event = { Accent = Theme.Color.Curse, Tag = "CURSE", Fallen = "BROKEN!", Escaped = "SANK" }
			seen.Treasure = { Accent = Theme.Palette.Gold, Icon = EIcons.GoldCoin, Currency = "Gold" }
			seen.IsDigging = false
			seen.Seconds = if moment == "Totem" then 52 - math.floor(u) else 4
			seen.Cut = if isOver then 420 else myCut
			seen.IsEscaped = false
			local me = { 1, "Molyi", mine, myCut }
			local them = { 2, "Dragonslayer99", theirs, theirCut }
			for rank, who in (if mine > theirs then { me, them } else { them, me }) do
				local line = seen.Top[rank]
				local isOn = who[3] > 0
				line.UserId = if isOn then who[1] else 0
				line.Name = if isOn then who[2] else ""
				line.Share = if isOn then who[3] else 0
				line.Cut = if isOn then who[4] else 0
			end
		end
		if moment == "BossFall" then
			task.delay(MOMENT_AT + 1.1, function()
				seen.WonAt[EEquipmentIds.KnightShoulders] = os.clock()
			end)
		end
		local goldMemory = Gold.NewMemory()
		goldMemory.Shown = wallet.Gold
		goldMemory.Target = wallet.Gold
		local last = os.clock()
		RunService.Heartbeat:Connect(function()
			local now = os.clock()
			local dt = now - last
			last = now
			local t = now - startedAt
			for index = #wallet.Events, 1, -1 do
				local change = wallet.Events[index]
				if change[1] > t then continue end
				wallet.Gold += change[2]
				wallet.Pending += change[3]
				table.remove(wallet.Events, index)
			end
			Gold.Step(hudState, goldMemory, wallet.Gold, wallet.Pending, now, dt)
			hudState.Wallet.Clock(now)
			seen.WayKills = wayKills(t)
			local isUp = (moment == "Boss" or isBossMoment or moment == "WayFull")
				and now >= bossAt
				and not (moment == "BossFall" and t >= MOMENT_AT + 0.6)
			local share, mine = bossShare(t)
			seen.DataId = if isUp then 1 else 0
			seen.Name = if isUp then "The Cove King" else ""
			seen.Share = if isUp then share else 0
			-- A squadmate leads until the local player's part passes theirs. The parts come ten times a second, as the
			-- server sends them.
			local sent = math.floor(math.max(t - MOMENT_AT, 0) * 10) / 10
			local theirs = if moment == "BossFight" then 0.15 + 0.05 * math.min(sent, 1) else 0.2
			if moment == "BossShare" then
				-- They come on first, the local player 0.6 s later streaming faster, passing them at 2.3 s, and a big blow
				-- at 3 s.
				theirs = if t >= MOMENT_AT then 0.04 + 0.006 * sent else 0
				mine = if sent >= 0.6 then 0.02 + 0.02 * (sent - 0.6) + (if sent >= 3 then 0.1 else 0) else 0
			end
			local isAhead = mine > theirs
			local me = { 1, "Molyi", mine }
			local them = { 2, "Dragonslayer99", theirs }
			for rank, who in (if isAhead then { me, them } else { them, me }) do
				local line = seen.Top[rank]
				local isOn = isUp and who[3] > 0
				line.UserId = if isOn then who[1] else 0
				line.Name = if isOn then who[2] else ""
				line.Share = if isOn then who[3] else 0
			end
			if isTreasureMoment then seeTreasure(t) end
			if isTotemMoment then seeTotem(t) end
			-- An event coming on waits for its banner to be read, then the banner flies into it (HudController's
			-- updateBoss); the totem's waits for its landing.
			local intoBar = if moment == "Totem" then "TotemOn" elseif moment == "Treasure" then "GoldOn" else nil
			if intoBar and t < MOMENT_AT + (if moment == "Totem" then TOTEM_LANDS else EVENT_READ) then
				seen.DataId = 0
				seen.Name = ""
			end
			local wasId = memory.DataId
			BossBar.Update(hudState.Boss, memory, seen, now, dt)
			if intoBar and memory.DataId ~= 0 and memory.DataId ~= wasId then
				Announce.FlyIntoBar(hudState, intoBar, now)
			end
			-- Up before the story began: its arrival is long over.
			if isUp and bossAt < startedAt and hudState.Boss.AppearedAt() > bossAt then
				hudState.Boss.AppearedAt(bossAt)
			end
			local isLongUp = (isTreasureMoment and moment ~= "Treasure")
				or moment == "TotemBroken"
				or moment == "TotemGo"
				or moment == "TotemPrep"
			if isLongUp and hudState.Boss.AppearedAt() > startedAt - 5 then hudState.Boss.AppearedAt(startedAt - 5) end
			if moment == "Hurt" or moment == "Heal" then
				hudState.Health(health(t))
				hudState.BarHealth(health(t))
			end
			local isGrowing = hudState.BarMax() ~= hudState.MaxHealth()
			local bite = BarJuice.Step(healthChase, hudState.BarHealth(), hudState.BarMax(), dt, now, isGrowing)
			BarJuice.Write(hudState.HealthTrack, healthChase, bite, hudState.BarHealth() / hudState.BarMax(), now)
			if chargeFlight then chargeFlight.Step(now) end
			hudState.Now(os.clock())
			hudState.Breath(os.clock())
			weapon.Clock(os.clock())
			hudState.Vital.Clock(os.clock())
			hudState.Quest.Clock(os.clock())
			-- The bar's growth, as HudController walks it.
			local landAt = hudState.Vital.LandAt()
			local grown = 1 - (1 - math.clamp((os.clock() - landAt) / HealthUpgrade.Timing.GROW, 0, 1)) ^ 3
			local max = hudState.MaxHealth()
			local barMax = if moment == "HealthBuy" then 100 + (max - 100) * grown else max
			hudState.BarMax(barMax)
			hudState.BarHealth(hudState.Health() - (max - barMax))
		end)
		-- The HUD's three ScreenGuis (HudController's hudRoot) as three layers, which paint in the same order.
		local function layer(z: number, children: { Instance }): Frame
			local frame = create("Frame")({
				Name = "Layer" .. z,
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = z,
			})
			for _, child in children do
				child.Parent = frame
			end
			return frame
		end
		-- Built in the HUD's own order (each card's marks are drawn at random in build order), then layered.
		local wave, eventBarDrop, barBottom, clearOfSquare = Wave.Build(hudState, ACTIONS)
		local items = Items.Build(hudState, ACTIONS)
		local huntPanel, huntBottom = HuntPanel.Build(hudState, barBottom, clearOfSquare)
		local meteorPanel, meteorBottom = MeteorPanel.Build(hudState, barBottom, clearOfSquare)
		local announce = Announce.Build(hudState, eventBarDrop, function()
			return math.max(huntBottom(), meteorBottom())
		end, clearOfSquare)
		local upgrades = Upgrades.Build(hudState, ACTIONS)
		local abilities, flight = Shop.Abilities(hudState, ACTIONS)
		chargeFlight = flight
		local hotbar = Hotbar.Build(hudState)
		local weaponUpgrade =
			WeaponUpgrade.Build(hudState, Upgrades.WEAPON_PICTURE, Upgrades.PICTURE_SIZE, Upgrades.PICTURE_TILT)
		local healthUpgrade = HealthUpgrade.Build(hudState, Upgrades.HEALTH_PICTURE, Upgrades.HEALTH_PICTURE_SIZE)
		-- Where the designer drew the bar over his character.
		local healthBar = HealthBar.Build(hudState, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(1241, 505),
			Size = UDim2.fromOffset(200, 22),
		})
		local squad = Squad.Build(hudState, ACTIONS)
		local questToast = QuestToast.Build(hudState)
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			layer(1, { upgrades, abilities, hotbar, healthBar }),
			layer(2, { wave, items, Gold.Build(hudState) }),
			layer(3, {
				huntPanel,
				meteorPanel,
				announce,
				weaponUpgrade,
				healthUpgrade,
				questToast,
				squad,
				if flight then flight.Layer else nil,
			}),
		})
		if props.controls.Debug() then
			-- The lines a match draws, shown long ago; kept clear of the ability column as HudController asks.
			local lines = {}
			for _, name in { "FPS", "PING", "SPEED", "PROJECTILES", "PARTICLES", "ENEMIES", "COINS" } do
				table.insert(lines, {
					Name = name,
					Value = source("60"),
					Color = source(Color3.fromRGB(51, 217, 128)),
					IsUsed = source(true),
				})
			end
			local debugUi = DebugInfoUI.Build({
				Scale = source(1),
				Now = source(os.clock()),
				IsShown = source(true),
				ToggledAt = source(-math.huge),
				Lift = source(0),
				Clear = source(Shop.CORNER),
				Lines = lines,
			})
			layer(4, { debugUi }).Parent = root
		end
		swapImages(root)
		return root
	end,
}
