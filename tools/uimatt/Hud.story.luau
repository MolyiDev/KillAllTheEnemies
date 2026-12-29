-- The arena HUD with a fixed state, for rur to render beside the designer's In-Game HUD render
-- (Assets/ui/UIMatt/renders/15_In_Game_HUD.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/Hud.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 1.5 \
--     --controls '{"Phase": "Fighting"}' --dir <out>
-- The weapon card's moments (Moment: Ready, Denied, Buy, Maxed), the bought abilities' under the Gold (Bought: three at
-- rest, the second a stack of three, BoughtFirst: the first flying in, the Gold stepping up slim over it, BoughtGot: a
-- third flying in, BoughtStack: a copy of the second flying onto it, BoughtUsed: the first of three cast and the row
-- closing up, BoughtStackUsed: a copy cast off the stack, BoughtLast: the only one cast and the Gold back down,
-- BoughtDenied) and the squad's
-- announcements (Nuke, Heal, Revive, Joined, two players' lucky daps DapSuper and DapMega, and BossNuke under a boss's bar with a long name), a bought Gold pack (GoldPack, GoldPackBig), the Gold counter fed by kills (Coins, and
-- CoinsBig for a big streak), a wave's pay (WavePay), Gold spent (Spend) and a purchase refused for want of it (Broke),
-- CHARGE NOW bought (UltBought from 62%,
-- UltBoughtEmpty from nothing), CHARGE NOW coming in as wave 11 starts (ChargeArrive) and going as the meter fills
-- (ChargeLeave), a order finished (Order, OrderWeekly,
-- OrderLong), an achievement finished (Achievement, Rare; AchievementMythic; AchievementLong, the longest name, Rare;
-- AchievementTitle, the longest rarity with a title; AchievementAura, the longest prizes: an aura and a title),
-- a difficulty opened (DifficultyHard, DifficultyNightmare, DifficultyHell; DifficultyAfter, behind EXTINCT),
-- the countdown's last beats (Go: 1, GO, then the wave starts) and the squad screen's (Squad opens it,
-- SquadKill opens it and scores on the second row a second later, SquadClose shuts it, SquadJoin opens it with two and
-- a third comes in a second later, SquadInvite presses INVITE, SquadLeave holds RETURN TO LOBBY until it sends, and
-- SquadTap lets go of it too soon; SquadScroll scrolls the first row's relics along; SquadTip pins a relic card's tip on one of the local player's, SquadTipMate on a
-- teammate's, SquadDrop throws a copy out of it, SquadTipUpgrade and SquadTipCharge pin it on one of the local player's
-- upgrades and one-use abilities, carded after the relics) start 0.2 s in, for
-- `rur-native sequence`. The squad's four are his render's numbers; their faces cannot be fetched offline. The boss's
-- bar: Boss (up mid-fight, still), BossArrive, BossFight (a stream of hits that empties a segment, then a big one),
-- BossShare (the damage share from nobody: a squadmate comes onto it, then the local player, who streams hits past
-- them, then lands a big one, 0.2 s in),
-- BossFall (the Bravo Vest won half a second after it, the Bravo Pack missed), BossOwned (still, its second
-- drop owned already), BossShield (its guards' shield up, one of four down), Way (kills streaming onto the way to the next boss,
-- completing its second segment), WayFull (the last kills fill it, it charges, and the boss comes on); the player's:
-- Hurt, Heal; the squadmates' over their heads (Teammates): Mates (one whole, one hit twice, one with bought levels
-- nearly down, then down). They run through BossBar.Update and BarJuice.Step as the HUD does, off a scripted
-- server. A treasure body on the same bar (EventsController.Treasure.Bar): Treasure (the Gold Zombie's banner, flying
-- into its bar as it comes on, and two players start on it), TreasureRace (mid-run: the local player passes the leader
-- as its last seconds tick red), TreasureGems (the same, a Gem Zombie), TreasureDig (digging, a few last hits),
-- TreasureJackpot (the last blows, JACKPOT! and the bar flying down into its banner) and TreasureAway (it digs out: GOT
-- AWAY with the spills kept). The Cursed Totem on it (EventsController.Totem.Bar): Totem (its banner flies into its bar
-- as it lands, two players breaking it), TotemBroken (the last blows, BROKEN! and the bar flying down into its banner),
-- TotemPrep (the wave cleared with it standing: its bar steps down under the countdown) and TotemGo (the countdown's GO
-- with it standing: its bar follows the square up). The treasure hunt's own panel (HuntPanel, no bar): Hunt (it lands,
-- a pile is dug out, then a chest is found), HuntHurry (its last seconds tick red as a pile goes) and HuntFound (the
-- last chest found: ALL FOUND!, it leaves and the closing banner lands where it stood, its Gold counted up). The meteor
-- shower's own panel (MeteorPanel): Meteor (it streaks in, meteors thump it down, a crystal comes up and is chipped for
-- Gold; Rain, RainFuse and RainMined are the three under a rock roof), MeteorFuse (crystals beating over their fuses, one running red bursts, another comes up) and MeteorMined (the
-- last crystals mined out: ALL MINED!, it leaves and the closing banner lands where it stood). The Gem Drill's own
-- panel (DrillPanel): Drill (it lands, digs, is bitten and jams, strikes a vein for Gems and Gold) and DrillJackpot
-- (its last vein struck: JACKPOT!, it leaves and the closing banner lands where it stood). The Hot Potato's own panel
-- (PotatoPanel): Potato (it falls on a teammate, beeps, and is passed to the local player: YOU HAVE IT!) and PotatoBoom
-- (its last beeps quickening as it heats, then BOOM!, its kills counted up and the SACRIFICE banner where it stood).
-- The Boulder Run's own panel (BoulderPanel): Boulder (it chases a teammate, flattens and grows, turns to the local
-- player: IT'S AFTER YOU! RUN!, then is slammed into a wall: IT'S STUNNED!) and BoulderBurst (its last second, IT BURST! and the closing banner where it stood).
-- The Crystal Siege's own panel (SiegePanel): Siege (it lands, GET ON A TURRET! until a turret is manned, bites, souls
-- rolling up past 12 into WOODEN) and SiegeDone (RARE punched in, CRYSTAL HELD! and the closing banner where it stood).
-- The run's mission (MissionPanel): Mission (its plate lands with its banner, then opens on a pair of crystals as they
-- fall), MissionBroken (the pair shot down, one broken and then the other: its count punched, and it closes) and
-- MissionDone (the last one: DONE! and the pods' banner); RexAmbush, RexCracked and RexGone (the T-Rex's: he comes for his
-- back's armor and is shot, it cracks, or he goes under with it whole), and on the boss's bar BossArmor, BossArmorArrive,
-- BossArmorCrack, BossArmorBreak and BossHeart (two of his pieces cracked, still, and as he comes on; his head cracking at
-- half; his back breaking off; only his heart left); DrillFuel (the drill's plate: this player walks into its ring
-- and its fuel climbs, bitten the while) and DrillDown (bitten down, then repaired from inside its ring).
-- The Crusher's own panel (CrusherPanel): Crusher (it lands, charges as the crowd under it climbs, is armed: SHOOT IT!,
-- and slams, a pip lit and its Gold rolled up), CrusherDone (its last slam: ALL CRUSHED!, the banner where it stood) and
-- CrusherRecalled (called off as a boss comes: CRUSHER RECALLED, its columns gone so the word has the row).
-- The wave's last few under the middle (EnemiesLeft): EnemiesLeft (five left, then three: it lands, and each kill to
-- the last pops it away; with Phase Preparing it stands under the countdown's square), EnemiesLeftBanner (two left, a
-- banner lands over it and it steps down under it, then a kill) and EnemiesLeftBoss (two left, the boss's way fills and
-- it goes).
-- GOOBER's loaners (Loaner), off a scripted loan, his lines said over it, the weapon by the control LoanerGun (any gun's
-- icon name): LoanerRest (the mystery weapon two waves off), LoanerNear (its wave is the next), LoanerDue (its wave is on
-- and something holds it back), LoanerSent (sent down: the shape goes up), LoanerHeld (the card slams in and stands whole),
-- LoanerRun (running, a third gone), LoanerLow (its last seconds), LoanerDry (runs dry and breaks), LoanerBack (the next
-- shape comes in), LoanerDown (its player falls with it), LoanerNuke (a squadmate's banner under it), LoanerHunt (it slams in under a treasure hunt's panel), LoanerCount (a countdown
-- under way) and Loaner, the whole cycle in 27 s, for a film.
-- rur reads the project file as plain JSON, so strip its comments into a copy first. The HUD's group-owned images 403
-- offline, so they are swapped for the local PNGs they were made from.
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

local vide = require(ReplicatedStorage.Packages.vide)
local escapeWords = require(StarterPlayer.StarterPlayerScripts.Client.Utils.escapeWords)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local DebugInfoUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.DebugInfoUI)

local hud = StarterPlayer.StarterPlayerScripts.Client.Controllers.HudController
local Wave = require(hud.Wave)
local Items = require(hud.Items)
local Down = require(hud.Down)
local Announce = require(hud.Announce)
local HuntPanel = require(hud.HuntPanel)
local MeteorPanel = require(hud.MeteorPanel)
local DrillPanel = require(hud.DrillPanel)
local SiegePanel = require(hud.SiegePanel)
local MissionPanel = require(hud.MissionPanel)
local PotatoPanel = require(hud.PotatoPanel)
local BoulderPanel = require(hud.BoulderPanel)
local CrusherPanel = require(hud.CrusherPanel)
local EnemiesLeft = require(hud.EnemiesLeft)
local Loaner = require(hud.Loaner)
local GunPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GunPicture)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local Upgrades = require(hud.Upgrades)
local WeaponUpgrade = require(hud.WeaponUpgrade)
local HealthUpgrade = require(hud.HealthUpgrade)
local Shop = require(hud.Shop)
local Hotbar = require(hud.Hotbar)
local Gold = require(hud.Gold)
local Overhead = require(hud.Overhead)
local PlayerBar = require(hud.PlayerBar)
local Squad = require(hud.Squad)
local Teammates = require(hud.Teammates)
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local OrderToast = require(hud.OrderToast)
local Toast = require(hud.Toast)
local BarJuice = require(hud.BarJuice)
local BossBar = require(hud.BossBar)
local BossArmorArt = require(hud.BossArmorArt)
-- GOOBER's line over the HUD (Goober): the dialogue's radio, GOOBER's face and the room the toast makes for it.
local GooberBench = {
	Radio = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio),
	Face = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober),
	Line = require(StarterPlayer.StarterPlayerScripts.Client.Utils.hudLine),
	Typed = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine),
	-- The face's sheets as local files: rur cannot fetch the group's images.
	Sheets = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/models/TraderRobot/face/",
	Text = "Commander, I'm getting something from the crystals. <font color='#FFC13B'>Scanning.</font>",
	At = 0.5,
}
-- GOOBER telling of a gun not bought, in a player's first run (TeachWeapon): the card, what is said, and when both come and
-- go, for as long as its voice (teach/voices.py) and a moment to read.
local hudLocks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.hudLocks)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local LESSONS = {
	TeachWeapon = {
		Card = "Weapon",
		Side = "Right",
		Mood = "Glad",
		Text = "You can buy a <font color='#FFC13B'>better weapon</font> now!",
	},
	-- The line and the arrow, and both gone, in seconds.
	SaysAt = 1.6,
	GoesAt = 4.9,
}

-- GOOBER's loaners: what each moment's scripted loan is, in seconds from the story's start: the run's wave and when the
-- next begins, the wave the next weapon comes on, when the loan is told of, its weapon in hand, its charge begun and over
-- (and why), and what comes after it.
type TLoanScript = {
	Round: number,
	RoundAt: { [number]: number }?,
	Wave: number,
	Drop: number?,
	Held: number?,
	Start: number?,
	End: number?,
	Why: number?,
}
local LOANS: { [string]: TLoanScript } = {
	Loaner = {
		Round = 6,
		RoundAt = { [7] = 1.5, [8] = 4.5 },
		Wave = 8,
		Drop = 6.5,
		Held = 8.9,
		Start = 10.6,
		End = 21.6,
		Why = 1,
	},
	LoanerRest = { Round = 6, Wave = 8 },
	LoanerNear = { Round = 6, RoundAt = { [7] = 0.5 }, Wave = 8 },
	LoanerDue = { Round = 7, RoundAt = { [8] = 0.5 }, Wave = 8 },
	LoanerSent = { Round = 8, Wave = 8, Drop = 0.6, Held = 3 },
	LoanerHeld = { Round = 8, Wave = 8, Drop = 0, Held = 0.4 },
	LoanerRun = { Round = 8, Wave = 8, Drop = -5, Held = -4, Start = -3.5, End = 11.5 },
	LoanerLow = { Round = 8, Wave = 8, Drop = -12, Held = -11, Start = -10, End = 4.7, Why = 1 },
	LoanerDry = { Round = 8, Wave = 8, Drop = -14, Held = -13, Start = -12, End = 1.8, Why = 1 },
	LoanerBack = { Round = 8, Wave = 8, Drop = -14, Held = -13, Start = -12, End = 0.4, Why = 1 },
	LoanerDown = { Round = 8, Wave = 8, Drop = -5, Held = -4, Start = -3.5, End = 1.6, Why = 2 },
	LoanerNuke = { Round = 8, Wave = 8, Drop = -5, Held = -4, Start = -3.5, End = 11.5 },
	LoanerHunt = { Round = 8, Wave = 8, Drop = 0, Held = 0.4 },
	LoanerCount = { Round = 8, Wave = 8, Drop = -5, Held = -4, Start = -3.5, End = 11.5 },
}
-- Each gun's scale in the standard box (Assets/ui/rendered/guns/scales.json): its model, which the game measures, cannot be
-- fetched offline, so a box stands in whose framing comes out the same.
local GUN_SCALES = { LaserCannon = 1.4417, EyeBook = 0.893, DoubleAxe = 0.9707, Spatula = 1.0931, M107 = 1.8524 }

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
	[Icons.Pictures.CrystalTRex.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures57.png",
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
	[Icons.Pictures.MegaDrill.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures28.png",
	[Icons.Pictures.CritDamage.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures29.png",
	[Icons.Pictures.Horseshoe.Image] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures30.png",
	[Icons.IMAGE] = ROOT .. "Icons.png",
	[BossArmorArt.IMAGE] = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/boss_armor/Armor.png",
	[Icons.PANEL_TEXTURE] = ROOT .. "PanelTexture.png",
	[Icons.SHOWCASE] = ROOT .. "Showcase.png",
	[Icons.MEDAL] = ROOT .. "Medal.png",
}
-- Every rendered picture page by its number (the lettered pictures' baked under-layers are on the late ones).
for index, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/rendered/Pictures{index}.png`
end
-- The gloss faces' atlas pages are group-owned and 403 offline: without their files every baked face drew only its glow.
for page, image in BakedLooks.Pages do
	SWAPS[image] = `file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/baked/BakedPage{page}.png`
end
-- The pad's buttons' pictures, from the art they were uploaded from (a keyboard's key is drawn as a cap, no picture).
local PAD_ART = "file:///home/molyi/Projects/KillAllTheMonsters/Assets/ui/keys/art/"
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	local pad = KeyImages.GetForPad(keyCode)
	if pad ~= "" and not SWAPS[pad] then SWAPS[pad] = PAD_ART .. keyCode.Name .. ".png" end
end

local function swapImages(root: Instance)
	local function swapNow(instance: ImageLabel | ImageButton)
		local path = SWAPS[instance.Image]
		if path then instance.Image = path end
	end
	-- Swapped again as it changes: a picture from a source (a boss's drops) is named after it is added.
	local function swap(instance: Instance)
		if not (instance:IsA("ImageLabel") or instance:IsA("ImageButton")) then return end
		swapNow(instance)
		instance:GetPropertyChangedSignal("Image"):Connect(function()
			swapNow(instance)
		end)
	end

	for _, instance in root:GetDescendants() do
		swap(instance)
	end
	root.DescendantAdded:Connect(swap)
end

local LADDER = table.clone(GunsCore.STARTER_LADDER)
-- Past its top, the run weapon levels (Offer 5 the first).
for level = 1, 12 do
	table.insert(LADDER, GunsCore.RunLevelStep(LADDER[#GunsCore.LADDER_PRICES].Gun, level))
end
local MOMENT_AT = 0.2
-- The achievement each Achievement moment tells of (AchievementsCore's Ids).
local ACHIEVEMENT_IDS = { AchievementMythic = 30, AchievementLong = 15, AchievementTitle = 27, AchievementAura = 25 }
-- An event's banner is read this long before its bar comes on (HudController's EVENT_READ); the totem's comes on as it
-- lands, sooner here than in a match so a film holds the flight and the fill.
local EVENT_READ = 1.25
local TOTEM_LANDS = 1.4
-- The squad's announcements of what somebody did, BossNuke with a boss up over it, the
-- longest name and the most kills.
local DEEDS = {
	Nuke = { Kind = "Nuke", Name = "Molyi", Count = 137 },
	LoanerNuke = { Kind = "Nuke", Name = "Dragonslayer99", Count = 137 },
	BossNuke = { Kind = "Nuke", Name = "Dragonslayer_99_XxX", Count = 740 },
	Heal = { Kind = "Heal", Name = "Molyi", Count = 0 },
	Revive = { Kind = "Revive", Name = "Molyi", Count = 0 },
	FreeRevive = { Kind = "FreeRevive", Name = "Molyi", Count = 0 },
	DapSuper = { Kind = "DapSuper", Name = "MOLYI + TEX", Count = 0 },
	DapMega = { Kind = "DapMega", Name = "MOLYI + TEX", Count = 0 },
	Joined = { Kind = "Joined", Name = "Dragonslayer99", Count = 0 },
}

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

-- The weapon named `icon` (a key of GUN_SCALES), its model a box framed as the gun's own is.
local function lentGun(icon: string): any
	local found = nil
	for _, gun in DataCore.Weapons.All do
		if gun.Icon == "Weapon" .. icon then found = gun end
	end

	-- GunPicture's still size of a box 4 long and `height` tall, level in a square against leaned in the standard box.
	local function scaleOf(height: number): number
		local lean, room = math.rad(GunPicture.FIT_LEAN), 1 - GunPicture.SHADOW_DROP * 1.2
		local across = (4 * math.cos(lean) + height * math.sin(lean)) / (GunPicture.FIT.X / GunPicture.FIT.Y)
		local up = (4 * math.sin(lean) + height * math.cos(lean)) / room
		return math.max(4, height / room) / math.max(across, up)
	end
	local low, high = 0.01, 4
	for _ = 1, 40 do
		local height = (low + high) / 2
		if scaleOf(height) > GUN_SCALES[icon] then
			low = height
		else
			high = height
		end
	end
	local model = Instance.new("Model")
	local box = Instance.new("Part")
	box.Size = Vector3.new(4, low, 0.2)
	box.Parent = model
	local picture = { Model = model, Origin = Vector3.zero, Barrel = Vector3.xAxis, Up = Vector3.yAxis }
	local ofGun = GunPicture.OfGun
	GunPicture.OfGun = function(gun: any): any
		return if gun == found then picture else ofGun(gun)
	end
	return found
end

-- Steps the loaners' HUD off a scripted loan, as HudController does off LoanerController's.
local function playLoan(controls: any, hudState: any, loan: TLoanScript, radio: any, face: any, startedAt: number)
	local held = lentGun(if controls.LoanerGun then controls.LoanerGun() else "LaserCannon")
	local after = lentGun(if controls.LoanerNext then controls.LoanerNext() else "DoubleAxe")
	local nextOne = { Gun = held, Wave = loan.Wave }
	local lent: any = nil
	local line = 0
	local isSpeaking = false
	local function clock(): number
		return UiClock.Now()
	end
	local loaner = Loaner.New(hudState, {
		Loan = function()
			return lent
		end,
		Next = function()
			return nextOne
		end,
		Charge = function(): number
			if not lent or lent.EndedAt then return 0 end
			if not lent.EndsAt then return 1 end
			return math.clamp((lent.EndsAt - clock()) / (lent.EndsAt - lent.StartedAt), 0, 1)
		end,
		GameNow = clock,
		Stir = function() end,
		Say = function(text: string, mood: string, hold: number): number
			line += 1
			isSpeaking = true
			radio.Say(text, GooberBench.Face.NAME, GooberBench.Face.COLOR, hold, face, mood)
			return line
		end,
		Hush = function()
			radio.Leave()
		end,
		IsSpeaking = function(): boolean
			return isSpeaking
		end,
		IsHidden = function(): boolean
			return hudState.IsDown()
		end,
	})
	hudState.Round(loan.Round)
	local function step()
		local now = clock()
		local t = now - startedAt
		for round, at in loan.RoundAt or {} do
			if t >= at and hudState.Round() < round then hudState.Round(round) end
		end
		if loan.Drop and t >= loan.Drop and not lent then lent = { Gun = held, HeldAt = startedAt + loan.Held } end
		if lent and loan.Start and t >= loan.Start and not lent.StartedAt then
			lent.StartedAt = startedAt + loan.Start
			lent.EndsAt = startedAt + loan.End
		end
		if lent and loan.Why and t >= loan.End and not lent.EndedAt then
			lent.EndedAt = now
			lent.Why = loan.Why
			nextOne = { Gun = after, Wave = loan.Wave + 5 }
		end
		isSpeaking = radio.Step(os.clock())
		loaner.Step(now)
	end
	step()
	RunService.Heartbeat:Connect(step)
end

-- His render's four rows, the first the local player's, and how many relics each holds (the first more than two lines
-- of cards: its strip scrolls; the third two lines; the second one).
local SQUAD_ROWS = { { 42, 3, 1250 }, { 35, 5, 980 }, { 61, 2, 2400 }, { 18, 7, 420 } }
local SQUAD_RELICS = { 20, 4, 9, 0 }

-- When the cards land: never yet in SquadKindsLand, which lands them in turn.
local cardsLandAt = -math.huge

-- A relic card as HudController's relicCards makes one.
local function relicSlot(relic: any, copies: number): any
	return {
		Relic = relic,
		Copies = source(copies),
		LandedAt = source(cardsLandAt),
		AddedAt = source(-math.huge),
		FiredAt = source(-math.huge),
		DroppedAt = source(-math.huge),
		RechargeAt = source(0),
		Recharge = source(0),
	}
end

-- What else a row holds after its relics (HudController's Held): its upgrades and its one-use abilities, as the game
-- makes their cards.
local SQUAD_UPGRADES = { 3, 1, 0, 2 }
local SQUAD_CHARGES = { 1, 0, 2, 1 }

local function goodSlot(kind: string, look: any, info: any, copies: number): any
	local slot = relicSlot(look, copies)
	slot.Info = info
	slot.Kind = kind
	return slot
end

-- SquadKinds keeps every kind of card in view (no row scrolls): fewer relics a row.
local KIND_RELICS = { 6, 4, 5, 2 }
local relicCounts = SQUAD_RELICS

local function relicSlots(index: number): { any }
	local all = DataCore.Relics.All
	local slots = {}
	for card = 1, relicCounts[index] or 0 do
		local relic = all[((card * 7 + index * 3) % #all) + 1]
		slots[card] = relicSlot(relic, if card % 4 == 2 then 2 else 1)
	end
	local upgrades = DataCore.Upgrades.All
	for card = 1, SQUAD_UPGRADES[index] or 0 do
		local data = upgrades[((card * 3 + index) % #upgrades) + 1]
		local rarity = (card + index) % 4 + 2
		local look = Theme.RaritiesByNumber[rarity]
		local level = math.min(card % 3 + 1, data.MaxLevel)
		table.insert(
			slots,
			goodSlot("Upgrade", { Name = data.Name, Icon = data.Icon, Rarity = rarity }, {
				Title = string.upper(data.Name),
				Tag = look.Text,
				Accent = look.Accent,
				IsInk = look.IsInk,
				Line = (string.gsub(
					Translate.T(data.Description),
					"{n}",
					tostring(math.floor(data.Value * 2.5 * level * data.PercentScale + 0.5))
				)),
				Foot = Translate.F("LEVEL {level} OF {most}", { level = level, most = data.MaxLevel }),
			}, level)
		)
	end
	local abilities = DataCore.Abilities.All
	for card = 1, SQUAD_CHARGES[index] or 0 do
		local ability = abilities[((card * 5 + index * 2) % #abilities) + 1]
		local look = Theme.Rarities.Epic
		table.insert(
			slots,
			goodSlot("Ability", { Name = ability.Name, Icon = ability.Icon, Rarity = 4 }, {
				Title = string.upper(ability.Name),
				Tag = "ONE USE",
				Accent = look.Accent,
				IsInk = look.IsInk,
				Line = Translate.T(ability.Description or ""),
				Foot = Translate.F("STACK x{copies}", { copies = card }),
			}, card)
		)
	end
	return slots
end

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
		Relics = source(relicSlots(index)),
		BoostUntil = source(0),
	}
end

local function squad()
	local members = {}
	for index in SQUAD_ROWS do
		members[index] = member(index)
	end

	return members
end

-- The bought abilities' slots' keys, 2 to 0 as KeybindsCore's defaults, and abilities to fill them with (any class's,
-- never an ultimate).
local CHARGE_KEYS = {}
for _, key in { "One", "Two", "Three" } do
	table.insert(CHARGE_KEYS, function()
		return (Enum.KeyCode :: any)[key]
	end)
end
local BOUGHT: { any } = {}
for _, class in DataCore.Classes.All do
	for _, ability in class.Abilities do
		if ability.Cooldown then table.insert(BOUGHT, ability) end
	end
end

local function state(phase: string, moment: string)
	return {
		Scale = source(1),
		TopbarRight = source(0),
		TopbarLeft = source(0),
		ScreenWidth = source(0),
		Now = source(os.clock()),
		Breath = source(os.clock()),
		Phase = source(phase),
		PhaseAt = source(-math.huge),
		PreviousPhase = source(if phase == "Preparing" then "Fighting" else "Preparing"),
		Round = source(2),
		Countdown = source(3),
		CountdownAt = source(-math.huge),
		IsRestOpen = source(false),
		IsGiantDown = source(false),
		IsRestPaused = source(false),
		RestClosedAt = source(-math.huge),
		Votes = source(0),
		VotesNeeded = source(1),
		CanSkip = source(phase == "Fighting"),
		SkipProgress = source(if phase == "Fighting" then 1 else 0.3),
		SkipOpenedAt = source(-math.huge),
		ViewSwappedAt = source(-math.huge),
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
			Armor = source(nil),
			CrackedAt = { source(math.huge), source(math.huge), source(math.huge), source(math.huge) },
			Standing = source(0),
			Escaped = source(false),
			Seconds = source(-1),
			IsDigging = source(false),
			Cut = source(0),
			CutAt = source(-math.huge),
			SecondAt = source(-math.huge),
		},
		NextBossName = source("The Cove King"),
		NextBossIcon = source(EIcons.SkeletonTRex),
		NextBossNumber = source(1),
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
		Mates = Teammates.NewState(),
		Vignette = source(0),
		VignetteColor = source(Color3.new()),
		Squad = source(squad()),
		IsSquadOpen = source(false),
		Sell = {
			Round = source(0),
			Press = function(_: number) end,
			HasOpened = false,
		},
		Charges = {
			Abilities = source({}),
			Counts = source({}),
			GotAt = source(-math.huge),
			GotIndex = source(1),
			From = source(nil),
			FromSize = source(nil),
			UsedAt = source(-math.huge),
			UsedIndex = source(1),
			Used = source(nil),
			DeniedAt = source(-math.huge),
			DeniedIndex = source(1),
		},
		SquadToggledAt = source(-math.huge),
		CanInvite = source(false),
		InvitedAt = source(-math.huge),
		Relics = {
			Dropped = source(nil),
			DroppedAt = source(-math.huge),
			Near = source(nil),
			NearGood = source(nil),
			Clock = source(os.clock()),
		},
		Leave = {
			Fill = source(0),
			TappedAt = source(-math.huge),
			SentAt = source(-math.huge),
			Word = source("Rest"),
		},
		RunSeconds = source(0),
		Downed = source(table.freeze({})),
		CanQuickRevive = true,
		Down = {
			Clock = source(0),
			At = source(-math.huge),
			SwitchedAt = source(-math.huge),
			RebuildAt = source(-math.huge),
			StoodAt = source(-math.huge),
			IsRebuilding = source(false),
			Watched = source(""),
			WatchedHealth = source(0),
			WatchedMax = source(0),
			Mates = source(0),
		},
		AskedItem = source(""),
		Announce = {
			Kind = source(""),
			Name = source(""),
			Count = source(0),
			Second = source(0),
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
		Drill = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			Depth = source(0),
			Bar = BarJuice.NewTrack(),
			Heart = source(nil :: BasePart?),
			HealthShownAt = source(-math.huge),
			HealthHiddenAt = source(-math.huge),
			IsJammed = source(false),
			IsRushed = source(false),
			Struck = source(0),
			StruckAt = source(-math.huge),
			Gems = source(0),
			GemsFrom = source(0),
			GemsAt = source(-math.huge),
			Gold = source(0),
			GoldFrom = source(0),
			GoldAt = source(-math.huge),
		},
		Boulder = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			Target = source(""),
			IsHunted = source(false),
			HuntedAt = source(-math.huge),
			IsStunned = source(false),
			StunnedAt = source(-math.huge),
			Left = source(0),
			Steps = source(0),
			GrewAt = source(-math.huge),
			Kills = source(0),
			KillsFrom = source(0),
			KillsAt = source(-math.huge),
		},
		Mission = MissionPanel.NewState(),
		EnemiesLeft = EnemiesLeft.NewState(),
		Loaner = Loaner.NewState(),
		Siege = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			Bar = BarJuice.NewTrack(),
			Time = source(1),
			IsStanding = source(false),
			IsMounted = source(false),
			ShieldLeft = source(0),
			Souls = source(0),
			SoulsFrom = source(0),
			SoulsAt = source(-math.huge),
			Step = source(1),
			StepAt = source(-math.huge),
		},
		Crusher = CrusherPanel.NewState(),
		Potato = {
			At = source(-math.huge),
			EndedAt = source(-math.huge),
			Outcome = source(-1),
			IsFalling = source(false),
			Holder = source(""),
			IsSelfHolder = source(false),
			Passes = source(0),
			PassedAt = source(-math.huge),
			BeepAt = source(-math.huge),
			Heat = source(0),
			Bomb = source(nil :: BasePart?),
			Kills = source(0),
			KillsFrom = source(0),
			KillsAt = source(-math.huge),
		},
		Meteor = {
			IsRain = source(false),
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
		Order = {
			Id = source(0),
			Board = source(1),
			At = source(-math.huge),
			Hold = source(OrderToast.HOLD),
			Clock = source(os.clock()),
		},
		Toast = {
			Kind = source("New"),
			Relic = source(nil),
			Gun = source(0),
			Copies = source(1),
			At = source(-math.huge),
			Hold = source(Toast.HOLD),
			Out = source(Toast.OUT),
			Clock = source(os.clock()),
		},
		IsReviveOffered = source(false),
		CanRevive = false,
		Weapon = {
			Offer = source(LADDER[2]),
			Held = source(LADDER[1]),
			Step = source(1),
			CanAfford = source(false),
			Clock = source(math.huge),
			BoughtAt = source(-math.huge),
			HandAt = source(UDim2.fromScale(0.55, 0.75)),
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
				Icon = EIcons.AbilityDecoy,
				Key = Enum.KeyCode.Q,
				PadKey = Enum.KeyCode.ButtonX,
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
				Icon = EIcons.AbilityFoamCannon,
				Key = Enum.KeyCode.E,
				PadKey = Enum.KeyCode.ButtonB,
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
			Icon = EIcons.AbilityOrbitalCannon,
			Key = Enum.KeyCode.G,
			PadKey = Enum.KeyCode.ButtonY,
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
		Keys = {
			Skip = Enum.KeyCode.N,
			Upgrade = Enum.KeyCode.V,
			Health = Enum.KeyCode.C,
			Charges = CHARGE_KEYS,
		},
		PadKeys = {
			Skip = Enum.KeyCode.DPadRight,
			AutoSkip = Enum.KeyCode.DPadLeft,
			Upgrade = Enum.KeyCode.DPadDown,
			Health = Enum.KeyCode.DPadUp,
			Charges = {
				function()
					return Enum.KeyCode.ButtonR1
				end,
			},
		},
	}
end

local function noop() end

local ACTIONS = {
	VoteStart = noop,
	ToggleAutoSkip = noop,
	ToggleView = noop,
	UpgradeWeapon = noop,
	UpgradeHealth = noop,
	CastAbility = noop,
	CastCharge = noop,
	Revive = noop,
	BuyProduct = noop,
	CloseSquad = noop,
	InviteFriend = noop,
	HoldLeave = noop,
	DropRelic = noop,
}

return {
	vide = vide,
	controls = {
		Phase = { "Preparing", "Fighting" },
		-- Drawn as on a touch screen (Pad.IsTouch): no key badges, the Gold packs beside the UPGRADES column.
		Touch = false,
		-- Drawn as with a pad in hand (Pad.IsActive): its buttons' pictures instead of the keys.
		Pad = false,
		-- The camera in first person: the view button's eye (with Touch), the health bar in the bottom left corner.
		FirstPerson = false,
		-- The debug readout up in the corner, as the settings' DEBUG INFO draws it in a match.
		Debug = false,
		-- GOOBER says a line over the HUD (DialogueController's out of a scene) half a second in: it stands over the
		-- Gold counter, and the toast (Market) rises out of its way.
		Goober = false,
		-- The ladder's step the weapon card sells (2 to 4; the one before it in hand): the black guns on their dark card.
		-- 5 to 16: the run weapon levels past its top.
		Offer = 2,
		-- Three squadmates down: their chips by the boss strip, and HEAL ALL asking to be bought as REVIVE ALL.
		Downed = false,
		-- How far the top bar's left icons reach in, in design px, drawn as plain squares (0: none): 781 on a phone,
		-- with `--topbar-inset 159`. At 1920 wide (16:9) they reach over the boss's bar, which goes under them.
		Icons = 0,
		-- The weapon GOOBER lends, and after it (Loaner's moments): a key of GUN_SCALES.
		LoanerGun = { "LaserCannon", "EyeBook", "DoubleAxe", "Spatula", "M107" },
		LoanerNext = { "DoubleAxe", "LaserCannon", "EyeBook", "Spatula", "M107" },
		-- Escape and EscapeFar: a run that goes on past wave 20, its plate counting to the wave its next pods come after.
		Moment = {
			"Rest",
			"Escape",
			"EscapeFar",
			"Ready",
			"GunReady",
			"UltReady",
			"Denied",
			"Buy",
			"Maxed",
			"Market",
			"Nuke",
			"TeachWeapon",
			"AskNuke",
			"AskSwap",
			"BossNuke",
			"Heal",
			"Revive",
			"FreeRevive",
			"Joined",
			"DapSuper",
			"DapMega",
			"HealthBuy",
			"HealthMaxed",
			"Boss",
			"BossArrive",
			"BossFight",
			"BossShare",
			"BossFall",
			"BossOwned",
			"BossShield",
			"BossArmor",
			"BossArmorArrive",
			"BossArmorCrack",
			"BossArmorBreak",
			"BossHeart",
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
			"Rain",
			"RainFuse",
			"RainMined",
			"Drill",
			"DrillJackpot",
			"Potato",
			"PotatoBoom",
			"Boulder",
			"BoulderBurst",
			"Crusher",
			"CrusherDone",
			"CrusherRecalled",
			"Siege",
			"SiegeDone",
			"Mission",
			"MissionBroken",
			"MissionDone",
			"MissionBossNext",
			"DrillFuel",
			"DrillDown",
			"RexAmbush",
			"RexCracked",
			"RexGone",
			"EnemiesLeft",
			"EnemiesLeftBanner",
			"EnemiesLeftBoss",
			"LoanerRest",
			"LoanerNear",
			"LoanerDue",
			"LoanerSent",
			"LoanerHeld",
			"LoanerRun",
			"LoanerLow",
			"LoanerDry",
			"LoanerBack",
			"LoanerDown",
			"LoanerNuke",
			"LoanerHunt",
			"LoanerCount",
			"Loaner",
			"Hurt",
			"Heal",
			"Mates",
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
			"Bought",
			"BoughtFirst",
			"BoughtGot",
			"BoughtHanded",
			"BoughtUsed",
			"BoughtLast",
			"BoughtDenied",
			"BoughtStack",
			"BoughtStackUsed",
			"Squad",
			"SquadKill",
			"SquadClose",
			"SquadJoin",
			"SquadInvite",
			"SquadLeave",
			"SquadTap",
			"SquadScroll",
			"SquadTip",
			"SquadTipMate",
			"SquadDrop",
			"SquadTipUpgrade",
			"SquadKinds",
			"SquadKindsLand",
			"SquadTipCharge",
			"Order",
			"OrderWeekly",
			"OrderLong",
			"Achievement",
			"AchievementMythic",
			"AchievementLong",
			"AchievementTitle",
			"AchievementAura",
			"DifficultyAfter",
			"DifficultyHard",
			"DifficultyNightmare",
			"DifficultyHell",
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
		relicCounts = if moment == "SquadKinds" or moment == "SquadKindsLand" then KIND_RELICS else SQUAD_RELICS
		cardsLandAt = if moment == "SquadKindsLand" then math.huge else -math.huge
		local hudState = state(props.controls.Phase(), moment)
		-- A story that mounts this one (TutorialCalls) has controls of its own.
		local offer = if props.controls.Offer then props.controls.Offer() else 2
		if offer ~= 2 then
			hudState.Weapon.Offer(LADDER[offer])
			hudState.Weapon.Held(LADDER[offer - 1])
			hudState.Weapon.Step(offer - 1)
		end
		local lesson = LESSONS[moment]
		if lesson then
			-- What sells Gold is not there yet (Lessons' KEPT).
			hudLocks.LockAll({
				"Health",
				"Weapon",
				"Items",
				"ChargeNow",
				"Ability1",
				"Ability2",
				"Ultimate",
				"Skip",
				"AutoSkip",
			})
			hudState.Round(3)
			hudState.GoldShown(180)
		end
		hudState.IsFirstPerson(props.controls.FirstPerson())
		if props.controls.FirstPerson() then hudState.Vital.BarAt(Hotbar.HEALTH) end
		if props.controls.Downed() then
			hudState.Downed(table.freeze({
				{ DisplayName = "Player2" },
				{ DisplayName = "ChapexEZ" },
				{ DisplayName = "xXDragonSlayerXx99" },
			}))
			hudState.AskedItem("Revive")
		end
		-- The squad screen, once built (SquadScroll scrolls a row of it).
		local squadFrame: Frame? = nil
		-- Built with the column below; the moments that throw it run later.
		local chargeFlight = nil
		local weapon = hudState.Weapon
		local startedAt = os.clock()
		-- The Gem Drill's health as the server sends it, chased each frame as HudController's syncDrill does.
		local drillHealth = 1
		local drillChase = BarJuice.NewChase(drillHealth)
		-- The mission's word (MissionsController.State and its Stage), synced each frame as HudController does.
		local missionSeen = {
			Goal = { Id = 0, Done = 0, NextRound = 0, IsDone = false },
			Pair = { IsUp = false, Places = { { State = 0, Health = 1 }, { State = 0, Health = 1 } } },
		}
		-- The Crystal Siege's Bar (siegeShow.Bar) as the server's word leaves it, synced each frame as HudController does.
		local siegeSeen = {
			IsUp = false,
			IsStanding = true,
			Health = 1,
			EndsAt = 27,
			StartsAt = -18,
			Seconds = 45,
			OwnSouls = 0,
			Step = 1,
			IsMounted = false,
			Outcome = -1,
			OwnStep = 1,
		}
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
		if moment == "GunReady" or moment == "UltReady" then
			-- What can be used now, by the crosshair (ReadyTag): the Gold covers the next gun, or the meter fills.
			local toast = hudState.Toast
			local isUlt = moment == "UltReady"
			if isUlt then
				local ult = hudState.Ultimate
				ult.Charge(0.97)
				task.delay(MOMENT_AT, function()
					ult.Charge(1)
					ult.IsReady(true)
					ult.ChargedAt(os.clock())
				end)
				task.delay(MOMENT_AT + Toast.IN + Toast.Ready.HOLD + Toast.Ready.OUT, function()
					ult.ChargedAt(os.clock())
				end)
			else
				wallet.Gold = 160
				weapon.CanAfford(true)
				weapon.ReadyAt(at + Toast.IN + Toast.Ready.HOLD + Toast.Ready.OUT)
			end
			toast.Kind(moment)
			toast.Gun(LADDER[2].Gun)
			toast.Hold(Toast.Ready.HOLD)
			toast.Out(Toast.Ready.OUT)
			toast.At(at)
		elseif moment == "Ready" then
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
			-- Told by the toast, as HudController's queue tells a buy.
			hudState.Toast.Kind("Weapon")
			hudState.Toast.Hold(Toast.WEAPON_HOLD)
			hudState.Toast.At(at)
		elseif moment == "Market" then
			-- The black market's new stock, as HudController's queue tells it: the Eye Book, a Mythic.
			hudState.Toast.Kind("Market")
			hudState.Toast.Gun(34)
			hudState.Toast.Hold(Toast.HOLD)
			hudState.Toast.At(at)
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
		elseif string.sub(moment, 1, 6) == "Bought" then
			-- The hotbar's bought abilities (Charges), set as HudController's updateAbilities mirrors them (the second
			-- slot a stack of three); a cast's word from the server comes 0.1 s after the press.
			local charges = hudState.Charges
			local held = if moment == "BoughtFirst"
				then 0
				elseif moment == "BoughtLast" then 1
				elseif moment == "BoughtGot" or moment == "BoughtHanded" then 2
				else 3
			local list = table.move(BOUGHT, 1, held, 1, {})
			local counts = table.create(held, 1)
			if held > 1 then counts[2] = 3 end
			charges.Abilities(list)
			charges.Counts(counts)
			if
				moment == "BoughtFirst"
				or moment == "BoughtGot"
				or moment == "BoughtHanded"
				or moment == "BoughtStack"
			then
				task.delay(MOMENT_AT, function()
					local more, moreCounts = table.clone(list), table.clone(counts)
					local index = if moment == "BoughtStack" then 2 else #list + 1
					more[index] = BOUGHT[index]
					moreCounts[index] = (counts[index] or 0) + 1
					charges.Abilities(more)
					charges.Counts(moreCounts)
					charges.GotIndex(index)
					charges.From(UDim2.fromOffset(1500, 520))
					charges.FromSize(if moment == "BoughtHanded" then 180 else nil)
					charges.GotAt(os.clock())
				end)
			elseif moment == "BoughtUsed" or moment == "BoughtLast" or moment == "BoughtStackUsed" then
				local index = if moment == "BoughtUsed" then 1 elseif moment == "BoughtStackUsed" then 2 else 1
				task.delay(MOMENT_AT, function()
					charges.UsedIndex(index)
					charges.Used(list[index])
					charges.UsedAt(os.clock())
					task.wait(0.1)
					local left, leftCounts = table.clone(list), table.clone(counts)
					leftCounts[index] -= 1
					if leftCounts[index] <= 0 then
						table.remove(left, index)
						table.remove(leftCounts, index)
					end
					charges.Abilities(left)
					charges.Counts(leftCounts)
				end)
			elseif moment == "BoughtDenied" then
				charges.DeniedIndex(3)
				charges.DeniedAt(at)
			end
		elseif DEEDS[moment] then
			hudState.Announce.Kind(DEEDS[moment].Kind)
			hudState.Announce.Name(DEEDS[moment].Name)
			hudState.Announce.Count(DEEDS[moment].Count)
			hudState.Announce.At(at)
		elseif moment == "Hunt" or moment == "HuntHurry" or moment == "HuntFound" or moment == "LoanerHunt" then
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
					hudState.Announce.Second(24)
					hudState.Announce.At(os.clock() + HuntPanel.LEAVE_SECONDS)
				end)
			end
		elseif
			moment == "Meteor"
			or moment == "MeteorFuse"
			or moment == "MeteorMined"
			or string.match(moment, "^Rain")
		then
			-- Under a rock roof: the same three as a rain of crystals.
			local isRain = string.match(moment, "^Rain") ~= nil
			hudState.Meteor.IsRain(isRain)
			moment = string.gsub(moment, "^Rain", "Meteor")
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
						hudState.Announce.Kind(if isRain then "RainDone" else "MeteorDone")
						hudState.Announce.Name(if isRain then "CRYSTAL RAIN" else "METEOR SHOWER")
						hudState.Announce.Count(shower.Gold())
						hudState.Announce.Second(12)
						hudState.Announce.At(os.clock() + MeteorPanel.LEAVE_SECONDS)
					end)
				end
			end
		elseif moment == "Crusher" or moment == "CrusherDone" or moment == "CrusherRecalled" then
			-- As CrusherPanel.Sync and the controller's signals stamp it: two players, slams of 4.
			local crusher = hudState.Crusher
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			local function count(under: number)
				if under > crusher.Count() then crusher.CountAt(os.clock()) end
				crusher.Count(under)
			end
			local function slam(index: number, under: number, gold: number, gems: number)
				local now = os.clock()
				crusher.IsArmed(false)
				crusher.Charge(0)
				crusher.Slams(index)
				crusher.SlamAt(now)
				crusher.LastCount(under)
				local rolled = Motion.Out(Motion.Progress(now, crusher.GoldAt(), CrusherPanel.ROLL_SECONDS))
				crusher.GoldFrom(math.round(Motion.Lerp(crusher.GoldFrom(), crusher.Gold(), rolled)))
				crusher.GoldAt(now)
				crusher.Gold(crusher.Gold() + gold)
				crusher.GemsFrom(crusher.Gems())
				crusher.GemsAt(now)
				crusher.Gems(crusher.Gems() + gems)
				count(0)
			end
			-- Its charge and its time armed, in the panel's steps.
			local function charge(from: number, to: number, seconds: number, isArmed: boolean)
				task.spawn(function()
					crusher.IsArmed(isArmed)
					for k = 1, 24 do
						task.wait(seconds / 24)
						local share = from + (to - from) * k / 24
						if isArmed then
							crusher.ArmedLeft(math.ceil(share * 48) / 48)
						else
							crusher.Charge(math.floor(share * 48) / 48)
						end
					end
				end)
			end
			if moment == "Crusher" then
				crusher.At(at)
				charge(0, 1, 2, false)
				later(0.4, function()
					count(4)
				end)
				later(1, function()
					count(11)
				end)
				later(1.6, function()
					count(19)
				end)
				later(2.05, function()
					crusher.ArmedLeft(1)
					charge(1, 0.75, 0.8, true)
					count(26)
				end)
				later(2.9, function()
					slam(1, 26, 31, 3)
				end)
			else
				crusher.At(startedAt - 30)
				crusher.Slams(3)
				crusher.LastCount(14)
				crusher.Gold(64)
				crusher.GoldFrom(64)
				crusher.Gems(5)
				crusher.GemsFrom(5)
				crusher.Charge(1)
				crusher.ArmedLeft(0.4)
				crusher.IsArmed(true)
				crusher.Count(33)
				charge(0.4, 0.1, 0.8, true)
				local isRecalled = moment == "CrusherRecalled"
				later(0.9, function()
					if isRecalled then return end
					slam(4, 38, 56, 6)
				end)
				later(1.1, function()
					crusher.Outcome(if isRecalled then 1 else 0)
					crusher.IsArmed(false)
					crusher.EndedAt(os.clock())
					hudState.Announce.Kind(if isRecalled then "CrusherGone" else "CrusherDone")
					hudState.Announce.Name("CRUSHER")
					hudState.Announce.Count(if isRecalled then 0 else crusher.Gold())
					hudState.Announce.Second(if isRecalled then 0 else crusher.Gems())
					hudState.Announce.At(os.clock() + CrusherPanel.LEAVE_SECONDS)
				end)
			end
		elseif moment == "Drill" or moment == "DrillJackpot" then
			-- As HudController's syncDrill and the controller's signals stamp it: three players, a dig of 42 s.
			local drill = hudState.Drill
			local isLanding = moment == "Drill"
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			local function pay(gems: number, gold: number)
				local now = os.clock()
				local rolled = Motion.Out(Motion.Progress(now, drill.GemsAt(), DrillPanel.ROLL_SECONDS))
				drill.GemsFrom(math.round(Motion.Lerp(drill.GemsFrom(), drill.Gems(), rolled)))
				drill.GemsAt(now)
				drill.Gems(drill.Gems() + gems)
				drill.GoldFrom(math.round(Motion.Lerp(drill.GoldFrom(), drill.Gold(), rolled)))
				drill.GoldAt(now)
				drill.Gold(drill.Gold() + gold)
			end
			local function strike(vein: number, gems: number, gold: number)
				drill.Struck(vein)
				drill.StruckAt(os.clock())
				pay(gems, gold)
			end
			local function bite(health: number)
				drillHealth = health
			end
			-- Its depth, as syncDrill writes it (whole px of its bar).
			local function dig(from: number, to: number, seconds: number)
				task.spawn(function()
					local steps = math.max(math.round((to - from) * DrillPanel.DEPTH_STEPS), 1)
					for k = 1, steps do
						task.wait(seconds / steps)
						drill.Depth(
							math.floor((from + (to - from) * k / steps) * DrillPanel.DEPTH_STEPS)
								/ DrillPanel.DEPTH_STEPS
						)
					end
				end)
			end
			if isLanding then
				drill.At(at)
				dig(0, 0.3, 3.2)
				later(1.1, function()
					drill.IsJammed(true)
					bite(0.92)
				end)
				later(1.3, function()
					bite(0.85)
				end)
				later(1.55, function()
					bite(0.79)
				end)
				later(2, function()
					drill.IsJammed(false)
				end)
				later(2.6, function()
					strike(1, 4, 28)
				end)
			else
				drill.At(startedAt - 30)
				drill.Struck(3)
				drill.Depth(0.7)
				drillHealth = 0.31
				BarJuice.Step(drillChase, drillHealth, 1, 0, startedAt, true)
				drill.Gems(12)
				drill.GemsFrom(12)
				drill.Gold(84)
				drill.GoldFrom(84)
				dig(0.7, 1, 1.4)
				later(0.6, function()
					bite(0.27)
				end)
				later(1.5, function()
					strike(4, 11, 75)
				end)
				later(1.6, function()
					drill.Outcome(0)
					drill.EndedAt(os.clock())
					hudState.Announce.Kind("DrillDone")
					hudState.Announce.Name("GEM DRILL")
					hudState.Announce.Count(drill.Gold())
					hudState.Announce.Second(drill.Gems())
					hudState.Announce.At(os.clock() + DrillPanel.LEAVE_SECONDS)
				end)
			end
		elseif
			moment == "Mission"
			or moment == "MissionBroken"
			or moment == "MissionDone"
			or moment == "MissionBossNext"
		then
			-- As MissionPanel.Sync and the controller's signals stamp it.
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			local function say(kind: string, name: string, after: number)
				hudState.Announce.Kind(kind)
				hudState.Announce.Name(name)
				hudState.Announce.Count(0)
				hudState.Announce.At(os.clock() + after)
			end
			local places = missionSeen.Pair.Places
			if moment == "Mission" then
				later(0, function()
					missionSeen.Goal.Id = 1
					say("MissionOn", "MISSION", 0)
				end)
				later(3.2, function()
					missionSeen.Pair.IsUp = true
					MissionPanel.Started(hudState, missionSeen.Pair, os.clock())
					say(MissionPanel.GoalKind(missionSeen.Pair) :: string, "GOAL", 0)
				end)
				later(3.9, function()
					places[1].State = 1
				end)
				later(4.4, function()
					places[2].State = 1
					places[1].Health = 0.72
				end)
			else
				local isLast = moment == "MissionDone" or moment == "MissionBossNext"
				missionSeen.Goal.Id = 1
				missionSeen.Goal.Done = if isLast then 4 else 2
				missionSeen.Pair.IsUp = true
				places[1].State, places[2].State = 1, 1
				places[1].Health, places[2].Health = 0.3, 0.62
				MissionPanel.Started(hudState, missionSeen.Pair, startedAt - 20)
				later(0.3, function()
					places[1].State, places[1].Health = 2, 0
					missionSeen.Goal.Done += 1
				end)
				later(0.9, function()
					places[2].Health = 0.2
				end)
				later(1.5, function()
					places[2].State, places[2].Health = 2, 0
					missionSeen.Goal.Done += 1
					MissionPanel.Sync(
						hudState,
						missionSeen.Goal,
						missionSeen.Pair,
						os.clock(),
						0,
						true,
						function(source, now)
							source(now)
						end,
						function() end
					)
					MissionPanel.Ended(hudState, true, os.clock())
					missionSeen.Pair.IsUp = false
				end)
				if isLast then
					later(2.2, function()
						missionSeen.Goal.IsDone = true
						say(moment, "MISSION DONE", 1)
					end)
				end
			end
		elseif moment == "RexAmbush" or moment == "RexCracked" or moment == "RexGone" then
			-- As MissionsController's Kinds/TRex writes its bar: he comes for the piece after the ones cracked, is shot, and
			-- cracks or goes under with it whole.
			local seen: any = missionSeen.Pair
			seen.Places = { { State = 0, Health = 1 } }
			seen.Piece = 2
			seen.Stand = 0
			missionSeen.Goal.Id = 3
			missionSeen.Goal.Done = 1
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			if moment == "RexAmbush" then
				later(0.2, function()
					seen.IsUp = true
					MissionPanel.Started(hudState, seen, os.clock())
				end)
				for step = 1, 14 do
					later(0.8 + step * 0.12, function()
						seen.Places[1].Health = 1 - step * 0.045
					end)
				end
			else
				seen.IsUp = true
				seen.Places[1].Health = 0.24
				MissionPanel.Started(hudState, seen, startedAt - 20)
				later(0.4, function()
					local isCracked = moment == "RexCracked"
					seen.Stand = if isCracked then 1 else 2
					if isCracked then
						seen.Places[1].Health = 0
						missionSeen.Goal.Done = 2
						hudState.Announce.Kind("TRexCracked")
						hudState.Announce.Name("BACK CRACKED")
						hudState.Announce.Count(0)
						hudState.Announce.At(os.clock())
					end
					MissionPanel.Sync(hudState, missionSeen.Goal, seen, os.clock(), 0, true, function(source, now)
						source(now)
					end, function() end)
					MissionPanel.Ended(hudState, true, os.clock())
					seen.IsUp = false
				end)
			end
		elseif moment == "DrillFuel" or moment == "DrillDown" then
			-- As MissionsController's stage comes on and megaDrillShow.Bar is written.
			local seen = missionSeen.Pair
			local places = seen.Places
			missionSeen.Goal.Id = 2
			missionSeen.Goal.Done = 1
			seen.IsUp = true
			seen.IsInRing = moment == "DrillDown"
			places[1].Health = if moment == "DrillDown" then 0.5 else 0
			places[2].Health = if moment == "DrillDown" then 0.2 else 1
			MissionPanel.Started(hudState, seen, startedAt - 20)
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			if moment == "DrillFuel" then
				later(0.4, function()
					seen.IsInRing = true
				end)
				for step = 1, 12 do
					later(0.5 + step * 0.2, function()
						places[1].Health = step / 16
						places[2].Health = 1 - step * 0.03
					end)
				end
			else
				later(0.2, function()
					places[2].Health = 0
					seen.IsDown = true
					seen.IsInRing = false
				end)
				later(1.2, function()
					seen.IsInRing = true
				end)
				for step = 1, 15 do
					later(1.2 + step * 0.1, function()
						places[2].Health = step / 15
						seen.IsDown = step < 15
					end)
				end
			end
		elseif moment == "Siege" or moment == "SiegeDone" then
			-- As SiegePanel.Sync and the controller's signals stamp it: three players, its siege 45 s.
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			siegeSeen.IsUp = true
			if moment == "Siege" then
				SiegePanel.Started(hudState, siegeSeen, at)
				later(0.8, function()
					siegeSeen.Health = 0.9
				end)
				later(1, function()
					siegeSeen.IsMounted = true
					siegeSeen.Health = 0.84
				end)
				for k = 1, 6 do
					later(1.1 + k * 0.22, function()
						siegeSeen.OwnSouls = 7 + k
						siegeSeen.Step = if siegeSeen.OwnSouls >= 12 then 2 else 1
					end)
				end
			else
				siegeSeen.OwnSouls = 27
				siegeSeen.Step = 2
				siegeSeen.IsMounted = true
				siegeSeen.Health = 0.46
				SiegePanel.Started(hudState, siegeSeen, startedAt - 30)
				later(0.5, function()
					siegeSeen.OwnSouls = 29
					siegeSeen.Step = 3
				end)
				later(1.3, function()
					siegeSeen.Outcome = 0
					siegeSeen.OwnStep = 3
					SiegePanel.Sync(hudState, siegeSeen, os.clock(), 0, true, function(source, now)
						source(now)
					end, function() end)
					local kind, count = SiegePanel.Ended(hudState, 0, 140, os.clock())
					hudState.Announce.Kind(kind or "SiegeDone")
					hudState.Announce.Name("CRYSTAL SIEGE")
					hudState.Announce.Count(count)
					hudState.Announce.Second(9)
					hudState.Announce.At(os.clock() + SiegePanel.LEAVE_SECONDS)
				end)
			end
		elseif moment == "Potato" or moment == "PotatoBoom" then
			-- As PotatoPanel.Sync and the controller's signals stamp it: its beeps every 0.11 of the seconds it has left
			-- (potatoShow's), its heat over its last 6.
			local potato = hudState.Potato
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			local function beeps(from: number, to: number, left: number)
				local t = from
				while t < to and left > 0 do
					local heat = math.clamp((6 - left) / 4.5, 0, 1) + math.clamp(1 - left / 1.5, 0, 1)
					later(t, function()
						potato.BeepAt(os.clock())
						potato.Heat(math.floor(heat * PotatoPanel.HEAT_STEPS) / PotatoPanel.HEAT_STEPS)
					end)
					local every = math.clamp(left * 0.11, 0.075, 0.9)
					t += every
					left -= every
				end
			end
			if moment == "Potato" then
				potato.At(at)
				potato.IsFalling(true)
				potato.Holder("Wolfie")
				later(1.2, function()
					potato.IsFalling(false)
				end)
				beeps(1.2, 2.4, 14)
				later(2.4, function()
					potato.Holder("You")
					potato.IsSelfHolder(true)
					potato.Passes(1)
					potato.PassedAt(os.clock())
				end)
				beeps(2.5, 6, 12.6)
			else
				potato.At(startedAt - 20)
				potato.Holder("You")
				potato.IsSelfHolder(true)
				potato.Passes(4)
				beeps(0, 2.4, 2.4)
				later(2.4, function()
					potato.KillsFrom(0)
					potato.KillsAt(os.clock())
					potato.Kills(23)
					potato.Outcome(0)
					potato.EndedAt(os.clock())
					hudState.Announce.Kind("PotatoSacrifice")
					hudState.Announce.Name("HOT POTATO")
					hudState.Announce.Count(120)
					hudState.Announce.Second(18)
					hudState.Announce.At(os.clock() + PotatoPanel.LEAVE_SECONDS)
				end)
			end
		elseif moment == "Boulder" or moment == "BoulderBurst" then
			-- As BoulderPanel.Sync and the controller's signals stamp it: it chases a teammate, grows, turns to the local
			-- player (IT'S AFTER YOU! RUN!); or its last seconds, its burst and the closing banner.
			local boulder = hudState.Boulder
			local function later(seconds: number, change: () -> ())
				task.delay(MOMENT_AT + seconds, change)
			end
			local function flatten(seconds: number, kills: number, steps: number)
				later(seconds, function()
					boulder.KillsFrom(boulder.Kills())
					boulder.KillsAt(os.clock())
					boulder.Kills(kills)
					if steps > boulder.Steps() then boulder.GrewAt(os.clock()) end
					boulder.Steps(steps)
				end)
			end
			if moment == "Boulder" then
				boulder.At(at)
				boulder.Target("Wolfie")
				boulder.Left(24)
				flatten(0.8, 4, 0)
				flatten(1.4, 7, 1)
				later(2.2, function()
					boulder.Target("You")
					boulder.IsHunted(true)
					boulder.HuntedAt(os.clock())
					boulder.Left(21)
				end)
				flatten(3, 13, 2)
				-- Slammed into a wall: stunned a while, then after you again.
				later(3.6, function()
					boulder.IsStunned(true)
					boulder.StunnedAt(os.clock())
				end)
				later(6.2, function()
					boulder.IsStunned(false)
				end)
			else
				boulder.At(startedAt - 20)
				boulder.Target("You")
				boulder.IsHunted(true)
				boulder.Kills(41)
				boulder.KillsFrom(41)
				boulder.Steps(6)
				boulder.Left(1)
				later(0.8, function()
					boulder.IsHunted(false)
					boulder.Target("")
					boulder.Left(0)
				end)
				later(2.2, function()
					boulder.Outcome(0)
					boulder.EndedAt(os.clock())
					hudState.Announce.Kind("BoulderBurst")
					hudState.Announce.Name("BOULDER RUN")
					hudState.Announce.Count(340)
					hudState.Announce.Second(26)
					hudState.Announce.At(os.clock() + BoulderPanel.LEAVE_SECONDS)
				end)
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
		elseif moment == "AskNuke" then
			-- The nuke asks to be bought, and its moment passes two and a half seconds later.
			task.delay(MOMENT_AT, hudState.AskedItem, "Nuke")
			task.delay(MOMENT_AT + 2.5, hudState.AskedItem, "")
		elseif moment == "AskSwap" then
			-- One asks in the place of the other.
			hudState.AskedItem("Nuke")
			task.delay(MOMENT_AT, hudState.AskedItem, "Heal")
		elseif moment == "Treasure" then
			hudState.Announce.Kind("GoldOn")
			hudState.Announce.Name("GOLD ENEMY")
			hudState.Announce.Count(0)
			hudState.Announce.At(at)
		elseif moment == "TreasureJackpot" then
			task.delay(MOMENT_AT + 0.6, function()
				Announce.FromBar(hudState, "GoldDown", "GOLD ZOMBIE", 486, os.clock())
			end)
		elseif string.sub(moment, 1, 5) == "Order" then
			-- A daily order, a weekly one, and the longest title on either board.
			local id = if moment == "OrderWeekly" then 110 elseif moment == "OrderLong" then 10 else 1
			hudState.Order.Board(if moment == "OrderWeekly" then 2 else 1)
			hudState.Order.Id(id)
			hudState.Order.At(at)
		elseif string.sub(moment, 1, 11) == "Achievement" then
			local id = ACHIEVEMENT_IDS[moment] or 13
			hudState.Order.Board(OrderToast.ACHIEVEMENT)
			hudState.Order.Hold(OrderToast.HoldOf(OrderToast.ACHIEVEMENT, false))
			hudState.Order.Id(id)
			hudState.Order.At(at)
		elseif moment == "DifficultyAfter" then
			-- A first T-Rex: EXTINCT, gone sooner with the unlock behind it, then HARD (init's updateOrder).
			local hold = OrderToast.HoldOf(OrderToast.ACHIEVEMENT, true)
			hudState.Order.Board(OrderToast.ACHIEVEMENT)
			hudState.Order.Hold(hold)
			hudState.Order.Id(AchievementsCore.ByName.Extinct.Id)
			hudState.Order.At(at)
			task.delay(MOMENT_AT + OrderToast.Seconds(hold, OrderToast.ACHIEVEMENT), function()
				hudState.Order.Id(0)
				hudState.Order.Board(OrderToast.DIFFICULTY)
				hudState.Order.Hold(OrderToast.HoldOf(OrderToast.DIFFICULTY, false))
				hudState.Order.At(os.clock())
				hudState.Order.Clock(os.clock())
				hudState.Order.Id(2)
			end)
		elseif string.sub(moment, 1, 10) == "Difficulty" then
			-- The run's mission, which the card names: Break the Crystals.
			missionSeen.Goal.Id = 1
			hudState.Order.Board(OrderToast.DIFFICULTY)
			hudState.Order.Hold(OrderToast.HoldOf(OrderToast.DIFFICULTY, false))
			hudState.Order.Id(table.find(MapsCore.DIFFICULTIES, string.sub(moment, 11)) or 2)
			hudState.Order.At(at)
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
		elseif moment == "Escape" or moment == "EscapeFar" then
			escapeWords.IsOn = true
			hudState.Round(if moment == "Escape" then 27 else 119)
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
		elseif moment == "Squad" or moment == "SquadKill" or moment == "SquadKinds" or moment == "SquadKindsLand" then
			hudState.Round(2)
			hudState.RunSeconds(19)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(true)
				hudState.SquadToggledAt(os.clock())
			end)
			-- Every card lands one after another once the screen is open, then one gains a copy.
			if moment == "SquadKindsLand" then
				task.delay(MOMENT_AT + 0.9, function()
					local count = 0
					for _, row in hudState.Squad() do
						for _, slot in row.Relics() do
							count += 1
							task.delay(count * 0.12, function()
								slot.LandedAt(os.clock())
							end)
						end
					end
					task.delay(count * 0.12 + 0.9, function()
						local slot = hudState.Squad()[1].Relics()[#hudState.Squad()[1].Relics()]
						slot.Copies(slot.Copies() + 1)
						slot.AddedAt(os.clock())
					end)
				end)
			end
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
		elseif moment == "SquadScroll" then
			-- The first row's relics, more than its two lines hold, scrolled part way along a second after it opens: each
			-- model rides its card and none shows past the strip's ends.
			hudState.Round(21)
			hudState.RunSeconds(198)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(true)
				hudState.SquadToggledAt(os.clock())
			end)
			task.delay(MOMENT_AT + 1.2, function()
				local row = squadFrame and squadFrame:FindFirstChild("Row1", true)
				local strip = row and row:FindFirstChild("Relics", true)
				if not strip or not strip:IsA("ScrollingFrame") then return end
				-- CanvasPosition is in screen px: 150 design px along.
				local units = strip.AbsoluteWindowSize.X / strip.Size.X.Offset
				local from = os.clock()
				while os.clock() - from < 0.4 do
					strip.CanvasPosition = Vector2.new(150 * units * (os.clock() - from) / 0.4, 0)
					task.wait()
				end
				strip.CanvasPosition = Vector2.new(150 * units, 0)
			end)
		elseif
			moment == "SquadTip"
			or moment == "SquadTipMate"
			or moment == "SquadDrop"
			or moment == "SquadTipUpgrade"
			or moment == "SquadTipCharge"
		then
			-- A relic card's tip pinned from the start (a tap): on one of the local player's, with DROP, or on a
			-- teammate's. SquadDrop throws a copy out of the card a second after the screen opens, as the server's answer
			-- lands: the card sinks and flashes pink and its count goes down.
			hudState.Round(21)
			hudState.RunSeconds(198)
			task.delay(MOMENT_AT, function()
				hudState.IsSquadOpen(true)
				hudState.SquadToggledAt(os.clock())
			end)
			if moment == "SquadDrop" then
				task.delay(MOMENT_AT + 1.2, function()
					local slot = hudState.Squad()[1].Relics()[2]
					slot.Copies(slot.Copies() - 1)
					slot.DroppedAt(os.clock())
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
			+ (
				if moment == "BossArrive" or moment == "BossArmorArrive"
					then MOMENT_AT
					elseif moment == "WayFull" then wayFullAt
					else -5
			)
		-- The way: 400 bodies, kills coming in batches ten times a second, as the server sends them.
		local function wayKills(t: number): number
			local batches = math.max(math.floor((t - MOMENT_AT) * 10), 0)
			if moment == "Way" then return math.min(185 + 2 * batches, 230) end
			if moment == "WayFull" then return math.min(380 + 2 * batches, 400) end
			return 120
		end
		local isBossMoment = string.sub(moment, 1, 4) == "Boss"
		local function bossShare(t: number): (number, number)
			if
				moment == "Boss"
				or moment == "BossShield"
				or moment == "BossOwned"
				or moment == "BossShare"
				or moment == "BossNuke"
			then
				return 0.62, 0.18
			end
			if moment == "BossArmor" then return 0.93, 0.05 end
			if moment == "BossHeart" then return 0.17, 0.5 end
			if moment == "BossArmorArrive" then return 1, 0 end
			-- His head cracks at half: a stream of hits past it.
			if moment == "BossArmorCrack" then
				return 0.4 - 0.006 * math.clamp(math.floor((t - MOMENT_AT) * 10), 0, 14), 0.4
			end
			-- His back breaks off: a stream of hits past its line.
			if moment == "BossArmorBreak" then
				local share = 0.53 - 0.006 * math.clamp(math.floor((t - MOMENT_AT) * 10), 0, 12)
				return share, 0.4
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
			hudState.NextBossNumber(1)
		end
		if moment == "Heal" then
			hudState.Health(40)
			hudState.BarHealth(40)
		end

		local memory = BossBar.NewMemory()
		local healthChase = BarJuice.NewChase(hudState.BarHealth())
		-- The squadmates of the Mates moment, each a stand-in holding the health Step is told of it.
		local mateBars = {}
		if moment == "Mates" then
			local function mate(index: number, max: number, healthAt: (t: number) -> number)
				local player: any = { Max = max, HealthAt = healthAt }
				local row = Teammates.Add(hudState.Mates, player, Instance.new("Model"), Instance.new("Part"))
				mateBars[index] = Teammates.Bar(hudState, row, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(460 + 250 * index, 420),
					Size = UDim2.fromOffset(Teammates.WIDTH, Teammates.HEIGHT),
				})
			end
			mate(1, 100, function()
				return 100
			end)
			mate(2, 100, function(t)
				return 82 - (if t >= MOMENT_AT then 18 else 0) - (if t >= MOMENT_AT + 0.5 then 25 else 0)
			end)
			mate(3, 180, function(t)
				return if t >= MOMENT_AT + 1 then 0 else 30
			end)
		end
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
		-- The T-Rex's real drops; the second owned in BossOwned, and the shoulders won half a second after the fall in
		-- BossFall.
		for index, item in EquipmentCore.DropsOf(EEnemiesIds.TRex) do
			local drop = item.Drop :: any
			seen.Drops[index] = {
				Id = item.Id,
				Chance = drop.Chance,
				IsOwned = moment == "BossOwned" and index == 2,
			}
		end
		-- A stand-in third piece, so the bench shows a list as long as the reference's.
		table.insert(seen.Drops, { Id = EEquipmentIds.CommanderHeadset, Chance = 0.3, IsOwned = false })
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
				seen.WonAt[EEquipmentIds.BravoVest] = os.clock()
			end)
		end
		-- The bodies still to kill (Rounds.Remaining) the wave's last few read, by the story's seconds: none outside their
		-- moments.
		local function remainingAt(t: number): number
			local since = t - MOMENT_AT
			if moment == "EnemiesLeft" then
				if since < 0.3 then return 5 end
				if since < 1.5 then return 3 end
				if since < 2.4 then return 2 end
				if since < 3.4 then return 1 end
				return 0
			end
			if moment == "EnemiesLeftBanner" then return if since < 2.6 then 2 else 1 end
			if moment == "EnemiesLeftBoss" then return if since < 1.4 then 2 else 3 end
			return 0
		end
		if moment == "EnemiesLeftBanner" then
			task.delay(MOMENT_AT + 1, function()
				hudState.Announce.Kind("Nuke")
				hudState.Announce.Name("Molyi")
				hudState.Announce.Count(137)
				hudState.Announce.At(os.clock())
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
			local isRex = string.sub(moment, 1, 9) == "BossArmor" or moment == "BossHeart"
			seen.Name = if not isUp then "" elseif isRex then "Crystal T-Rex" else "The Cove King"
			seen.Cracked = if isRex then 2 else nil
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
				for _, crackedAt in hudState.Boss.CrackedAt do
					if crackedAt() < math.huge then crackedAt(bossAt) end
				end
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
			local bite, given = BarJuice.Step(healthChase, hudState.BarHealth(), hudState.BarMax(), dt, now, isGrowing)
			local share = hudState.BarHealth() / hudState.BarMax()
			BarJuice.Write(hudState.HealthTrack, healthChase, bite, share, now, given)
			local drillBite = BarJuice.Step(drillChase, drillHealth, 1, dt, now, false)
			BarJuice.Write(hudState.Drill.Bar, drillChase, drillBite, drillHealth, now)
			MissionPanel.Sync(hudState, missionSeen.Goal, missionSeen.Pair, now, dt, false, function(source, at)
				source(at)
			end, function() end)
			EnemiesLeft.Sync(
				hudState,
				remainingAt(t),
				moment == "EnemiesLeftBoss" and t >= MOMENT_AT + 1.4,
				now,
				function(source, at)
					source(at)
				end
			)
			if siegeSeen.IsUp then
				SiegePanel.Sync(hudState, siegeSeen, now, dt, false, function(source, at)
					source(at)
				end, function() end)
			end
			if chargeFlight then chargeFlight.Step(now) end
			Teammates.Step(hudState.Mates, function(player: any)
				return player.HealthAt(t), player.Max
			end, now, dt)
			hudState.Now(os.clock())
			hudState.Breath(os.clock())
			hudState.Relics.Clock(os.clock())
			weapon.Clock(os.clock())
			hudState.Vital.Clock(os.clock())
			hudState.Order.Clock(os.clock())
			hudState.Toast.Clock(os.clock())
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
		local wave, eventBarDrop, barBottom, clearOfSquare, barReach = Wave.Build(hudState, ACTIONS)
		local down = Down.Build(hudState, ACTIONS, barReach)
		local huntPanel, huntBottom = HuntPanel.Build(hudState, barBottom, clearOfSquare)
		local meteorPanel, meteorBottom = MeteorPanel.Build(hudState, barBottom, clearOfSquare)
		local drillPanel, drillBottom = DrillPanel.Build(hudState, barBottom, clearOfSquare)
		local potatoPanel, potatoBottom = PotatoPanel.Build(hudState, barBottom, clearOfSquare)
		local boulderPanel, boulderBottom = BoulderPanel.Build(hudState, barBottom, clearOfSquare)
		local crusherPanel, crusherBottom = CrusherPanel.Build(hudState, barBottom, clearOfSquare)
		local siegePanel, siegeBottom = SiegePanel.Build(hudState, barBottom, clearOfSquare)
		local missionPanel = MissionPanel.Build(hudState)
		local function eventBottom(): number
			return math.max(
				huntBottom(),
				meteorBottom(),
				drillBottom(),
				potatoBottom(),
				boulderBottom(),
				crusherBottom(),
				siegeBottom()
			)
		end
		local loaner, loanerBottom = Loaner.Build(hudState, function(): number
			return math.max(barBottom(), eventBottom())
		end, clearOfSquare)
		local function middleBottom(): number
			return math.max(eventBottom(), loanerBottom())
		end
		local items = Items.Build(hudState, ACTIONS, barReach, middleBottom)
		local announce, bannerBottom = Announce.Build(hudState, eventBarDrop, middleBottom, clearOfSquare)
		local enemiesLeft = EnemiesLeft.Build(hudState, middleBottom, clearOfSquare, bannerBottom)
		local upgrades, weaponPicture = Upgrades.Build(hudState, ACTIONS)
		local abilities, ultimate, flight, ultPicture = Shop.Abilities(hudState, ACTIONS)
		chargeFlight = flight
		local hotbar = Hotbar.Build(hudState)
		local bought = Hotbar.Charges.Build(hudState, ACTIONS)
		local weaponUpgrade = WeaponUpgrade.Build(hudState, weaponPicture, Upgrades.PICTURE_SIZE, Upgrades.PICTURE_TILT)
		local healthUpgrade = HealthUpgrade.Build(hudState, Upgrades.HEALTH_PICTURE, Upgrades.HEALTH_PICTURE_SIZE)
		-- Where a match draws it: over the character, in the middle of the screen (the designer's stood right of it).
		local healthBar = PlayerBar.Own(hudState, Overhead.WIDTH, Overhead.HEIGHT, function()
			return not props.controls.FirstPerson()
		end, {
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 0, 465),
			Visible = not props.controls.FirstPerson(),
		})
		local squad = Squad.Build(
			hudState,
			ACTIONS,
			if moment == "SquadTip" or moment == "SquadDrop"
				then { Row = 1, Card = 2 }
				elseif moment == "SquadTipMate" then { Row = 2, Card = 3 }
				elseif moment == "SquadTipUpgrade" then { Row = 1, Card = SQUAD_RELICS[1] + 2 }
				elseif moment == "SquadTipCharge" then { Row = 1, Card = SQUAD_RELICS[1] + SQUAD_UPGRADES[1] + 1 }
				else nil
		)
		squadFrame = squad
		local orderToast = OrderToast.Build(hudState)
		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(1, 1),
			layer(1, { upgrades, hotbar, healthBar, table.unpack(mateBars) }),
			layer(2, {
				wave,
				items,
				enemiesLeft,
				loaner[1],
				loaner[2],
				abilities,
				ultimate,
				Gold.Build(hudState),
				table.unpack(bought),
			}),
			create("Frame")({
				Name = "Down",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 2,
				down,
			}),
			layer(3, {
				huntPanel,
				meteorPanel,
				drillPanel,
				potatoPanel,
				boulderPanel,
				crusherPanel,
				siegePanel,
				missionPanel,
				announce,
				weaponUpgrade,
				healthUpgrade,
				orderToast,
				Toast.Build(hudState),
				Toast.Ready.Build(
					hudState,
					Toast.IN,
					weaponPicture,
					Upgrades.PICTURE_SIZE,
					ultPicture,
					AbilityColumn.PICTURE_SIZE
				),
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
		local loan = LOANS[moment]
		if props.controls.Goober() or lesson or loan then
			-- Measured as DialogueController measures it as it starts, so the line is laid out from its letters' widths.
			GooberBench.Typed.Warm(Theme.Font.Display)
			local area = create("Frame")({
				Name = "Dialogue",
				BackgroundTransparency = 1,
				Size = UDim2.fromScale(1, 1),
				ZIndex = 50,
			})
			area.Parent = root
			local radio = GooberBench.Radio.New(area, os.clock, function(top: number?)
				GooberBench.Line.Set(top or 0, os.clock())
			end)
			radio.SetBar(function(): number
				return 0.1
			end, function(): number
				return Gold.Top() + GooberBench.Line.OVER_GOLD
			end)
			local sheets = GooberBench.Sheets
			local face = GooberBench.Face.New(os.clock, {
				Sheet = `{sheets}echo_face.png`,
				Glow = `{sheets}echo_face_glow.png`,
				Bezel = `{sheets}echo_bezel.png`,
				Voxel = `{sheets}echo_voxel.png`,
				Clock = os.clock,
			})
			local saidAt = startedAt + (if lesson then LESSONS.SaysAt else GooberBench.At)
			local light = if lesson then Spotlight.New(52) else nil
			if light then
				-- The renderer draws the story's own tree only: the light's pieces are laid over it.
				local gui = Players.LocalPlayer.PlayerGui:FindFirstChild("Spotlight") :: ScreenGui
				local over = create("Frame")({
					Name = "Spotlight",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 40,
				})
				over.Parent = root
				for _, piece in gui:GetChildren() do
					piece.Parent = over
				end
				gui.ChildAdded:Connect(function(piece)
					piece.Parent = over
				end)
			end
			local isGone = false
			local isSaid = false
			RunService.Heartbeat:Connect(function()
				local now = os.clock()
				if not isSaid and not loan and now >= saidAt then
					isSaid = true
					local text = if lesson then lesson.Text else GooberBench.Text
					local mood = if lesson then lesson.Mood else "Scanning"
					radio.Say(text, GooberBench.Face.NAME, GooberBench.Face.COLOR, 30, face, mood)
					if light then
						for _, piece in root:GetDescendants() do
							if piece.Name == lesson.Card and piece:IsA("GuiButton") then
								light.Point(piece, Theme.Palette.Gold, lesson.Side)
							end
						end
						light.SetLineFrom(face.Frame)
					end
				end
				if light and not isGone and now >= startedAt + LESSONS.GoesAt then
					isGone = true
					light.Leave()
					radio.Leave()
				end
				radio.Step(now)
			end)
			if loan then playLoan(props.controls, hudState, loan, radio, face, startedAt) end
		end
		swapImages(root)
		RunService.Heartbeat:Connect(function()
			local width = math.round(root.AbsoluteSize.X)
			if hudState.ScreenWidth() ~= width then hudState.ScreenWidth(width) end
		end)
		-- A story played through this one (TutorialCalls) hands no such control.
		local iconsEnd = if props.controls.Icons then props.controls.Icons() else 0
		if iconsEnd > 0 then
			hudState.TopbarLeft(iconsEnd)
			for index = 1, 7 do
				local icon = Instance.new("Frame")
				icon.Name = "TopbarIcon"
				icon.Size = UDim2.fromOffset(96, 96)
				icon.Position = UDim2.fromOffset(iconsEnd - 96 - (index - 1) * 107, 51)
				icon.BackgroundColor3 = Color3.fromRGB(28, 26, 32)
				icon.ZIndex = 50
				icon.Parent = root
			end
		end
		return root
	end,
}
