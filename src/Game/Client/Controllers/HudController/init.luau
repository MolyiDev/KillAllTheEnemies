-- The arena HUD, the designer's In-Game HUD (UIMatt.md). This file owns every vide source and writes them once a frame
-- inside one batch; a source ignores a write of the value it already holds, so a quiet frame touches no Instance. The
-- pieces (Wave, Items, Upgrades, Shop, Hotbar, Overhead, Squad, Overlays) only read sources and call actions, which
-- are requests to the controllers: the HUD decides nothing. Squad and Settings are icons on Roblox's top bar
-- (TopbarPlus).
local GuiService = game:GetService("GuiService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SocialService = game:GetService("SocialService")
local StarterGui = game:GetService("StarterGui")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local AbilityController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AbilityController)
local BossController = require(script.Parent.BossController)
local CoinsController = require(script.Parent.CoinsController)
local DownedController = require(script.Parent.DownedController)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local EnemiesController = require(script.Parent.EnemiesController)
local EquipmentDropController = require(script.Parent.EquipmentDropController)
local HealthController = require(script.Parent.HealthController)
local MissionsController = require(script.Parent.MissionsController)
local MatchController = require(script.Parent.MatchController)
local RelicsController = require(script.Parent.RelicsController)
local RestController = require(script.Parent.RestController)
local EventsController = require(script.Parent.EventsController)
local WeaponRunController = require(script.Parent.WeaponRunController)
local copyCharacter = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.copyCharacter)
local equipmentPieces = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.equipmentPieces)
local gemDrillPieces = require(script.Parent.Parent.Utils.gemDrillPieces)
local nearTip = require(script.Parent.Parent.Utils.nearTip)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one loads a second ProfileController, which
-- Ignis refuses as already registered (the first playtest of the HUD).
local ProfileController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.ProfileController)
local DebugInfoController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DebugInfoController)
local AdminController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.AdminController)
local SettingsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.SettingsController)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local WeaponController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.WeaponController)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local GunsCore = require(ReplicatedStorage.GlobalShared.Core.GunsCore)
local InvitesCore = require(ReplicatedStorage.GlobalShared.Core.InvitesCore)
local nextBoss = require(script.Parent.Parent.Utils.nextBoss)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local doubleGems = require(ReplicatedStorage.Shared.Utils.doubleGems)
local healthUpgrades = require(ReplicatedStorage.Shared.Utils.healthUpgrades)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local TopbarPlus = require(ReplicatedStorage.GlobalShared.TopbarPlus)
local Announce = require(script.Announce)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local AvatarPose = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AvatarPose)
local BarJuice = require(script.BarJuice)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local BossBar = require(script.BossBar)
local Down = require(script.Down)
local HealthUpgrade = require(script.HealthUpgrade)
local Gold = require(script.Gold)
local Hotbar = require(script.Hotbar)
local EventKinds = require(script.EventKinds)
local EventPanels = require(script.EventPanels)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Items = require(script.Items)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Topbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Topbar)
local Overhead = require(script.Overhead)
local Overlays = require(script.Overlays)
local OrderToast = require(script.OrderToast)
local Relics = require(script.Relics)
local Results = require(script.Results)
local Shop = require(script.Shop)
local Squad = require(script.Squad)
local Teammates = require(script.Teammates)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local Upgrades = require(script.Upgrades)
local Wave = require(script.Wave)
local Toast = require(script.Toast)
local WeaponUpgrade = require(script.WeaponUpgrade)
local Types = require(script.Types)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local TCharacter = require(ReplicatedStorage.Types.TCharacter)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- Exponential rate a squad row's Gold rolls toward the real amount at (GDD 17: a counter animation).
	GOLD_ROLL_RATE = 10,
	-- The edge, measured off the reference (Survive a Million Monkeys). Every flash is full on its first frame and gone
	-- in a straight line. A kill of the player's own washes it white at KILL_EDGE, gone over KILL_SECONDS and back at
	-- full on the next kill, so a crowd mown down keeps the edge flickering white. Never more for a volley: in a crowd
	-- most kills come in volleys, and the edge would sit bright for the whole wave. Brighter bothers the player, so its
	-- corners, where two strips overlap, match the reference's (0.27 of white) and the sides land a little under its
	-- 0.25.
	KILL_EDGE = 0.24,
	KILL_SECONDS = 0.7,
	-- A hit flashes it red, from HURT_LIGHT for a scratch to HURT_HEAVY at HURT_HEAVY_SHARE of max health or more (the
	-- view's jolt's scale), gone inside one hurt window (0.35 s, GDD 9: fade quickly), so each blow is its own pulse
	-- and the kills' white shows between them.
	HURT_LIGHT = 0.38,
	HURT_HEAVY = 0.65,
	HURT_HEAVY_SHARE = 0.4,
	HURT_SECONDS = 0.35,
	-- A heal flashes it HEAL_COLOR, the health bar's green lit (the bar's own darkens a bright floor to olive), from
	-- HEAL_LIGHT for a sip to HEAL_FULL at HEAL_FULL_SHARE of max health or more: it swells in over HEAL_RISE, a breath
	-- rather than a blow, and lingers over HEAL_SECONDS, a reward.
	HEAL_COLOR = Color3.fromRGB(96, 255, 140),
	HEAL_LIGHT = 0.24,
	HEAL_FULL = 0.5,
	HEAL_FULL_SHARE = 0.5,
	HEAL_RISE = 0.1,
	HEAL_SECONDS = 0.9,
	-- Under this share of health the edge holds a little red, breathing.
	LOW_HEALTH_SHARE = 0.3,
	LOW_HEALTH_EDGE = 0.16,
	-- Holding the Hot Potato, the edge throbs red on each of its beeps (POTATO_EDGE, POTATO_EDGE_HOT more as hot as it
	-- gets), fading over POTATO_BEEP_SECONDS: felt as much as heard.
	POTATO_EDGE = 0.22,
	POTATO_EDGE_HOT = 0.33,
	POTATO_BEEP_SECONDS = 0.24,
	-- The same edge in green when a clear leaves no body anywhere (MatchController.WaveDoneAt): a reward, so it lingers
	-- longer than a hit.
	WAVE_DONE_PEAK = 0.5,
	WAVE_DONE_SECONDS = 1.2,
	-- Down: the edge holds the blow's red at DOWN_PEAK and cools over DOWN_COOL into a dark frame at DOWN_HOLD for as
	-- long as the player is down, gone as the rebuild starts; the lower HUD steps aside over LOWER_PERIOD, and the
	-- fight's HUD at the top lifts FIGHT_LIFT px off as it fades; the down's clock runs this long past the body showing,
	-- for the plate's way out.
	DOWN_PEAK = 0.75,
	DOWN_COOL = 1.4,
	DOWN_HOLD = 0.45,
	DOWN_OUT = 0.6,
	DOWN_EDGE = Color3.fromRGB(20, 8, 24),
	LOWER_PERIOD = 0.35,
	FIGHT_LIFT = 24,
	DOWN_CLOCK_AFTER = 1,
	-- The camera this close to the head is first person (Roblox's own zoom-in puts it at the head).
	FIRST_PERSON_STUDS = 1.5,
	-- How often the top bar is measured again, in seconds (updateTopbarRoom).
	TOPBAR_LOOK = 1,
	-- More enemies than this and NUKE ALL asks to be bought; under this share of health, HEAL ALL does. Each is only on
	-- the screen while it asks, so it leaves a little past where it came: at the edge itself it would blink in and out.
	NUKE_PROMPT_ENEMIES = 30,
	NUKE_LEAVE_ENEMIES = 24,
	HEAL_PROMPT_SHARE = 0.4,
	HEAL_LEAVE_SHARE = 0.5,
	-- The results' way out takes this long; their countdown's bar moves in this many steps, one a pixel.
	RESULTS_CLOSE_SECONDS = 0.5,
	RETURN_BAR_STEPS = 193,
	-- How long Now keeps ticking after anything starts a timed gesture: the longest one is shorter.
	MOTION_SECONDS = 1.6,
	-- Where first person holds its gun on the screen, for the bought one that flies there.
	HAND_IN_VIEW = UDim2.fromScale(0.55, 0.75),
	-- SKIP WAVE's cooldown fill moves in this many steps, about one a pixel across the button.
	SKIP_FILL_STEPS = 300,
	-- The most time one HUD update takes in: it runs at the UI's rate (8 a second at the slowest), and a hitch past
	-- this is not caught up.
	MAX_UPDATE_STEP = 0.25,
	-- RETURN TO LOBBY: held this long it sends the player off, with a tick at each of LEAVE_TICKS steps on the way; let
	-- go early it drains in LEAVE_DRAIN and says HOLD TO LEAVE for LEAVE_HINT (a tap does nothing else, so a stray one
	-- never ends a run); once sent it reads LEAVING for LEAVE_WAIT and can be held again after that (a return that
	-- failed, or Studio, which cannot teleport). Its fill moves in LEAVE_FILL_STEPS, about one a pixel.
	LEAVE_HOLD_SECONDS = 0.9,
	LEAVE_TICKS = 4,
	LEAVE_DRAIN_SECONDS = 0.35,
	LEAVE_WAIT_SECONDS = 10,
	LEAVE_HINT_SECONDS = 1.6,
	LEAVE_FILL_STEPS = 400,
	-- Full, it thumps in the hands.
	LEAVE_RUMBLE = 0.4,
	LEAVE_RUMBLE_SECONDS = 0.12,
	-- An event's opening banner is read this long before its bar comes on and the banner flies into it.
	EVENT_READ = 1.25,
	-- The HUD's roots (hudRoot): over the floating numbers (-3), under the mutation and drop cards (2). The squad
	-- screen opens over the upgrade cards (10) too, under the settings screen (15). The edge's wash is under them all
	-- (Overlays). In Tune,
	-- not a local of its own: this chunk is at Luau's 200 locals.
	DISPLAY_ORDERS = table.freeze({ Base = -2, Live = -1, Top = 0, Squad = 12 }),
})

local HudController = {}

-- The class is the run's, known before the HUD is built (AbilityController starts on the default until the server
-- says otherwise).
local abilities = table.create(#AbilityController.Class.Abilities)
for slot, ability in AbilityController.Class.Abilities do
	abilities[slot] = {
		Slot = slot,
		Name = ability.Name,
		Kind = ability.Kind,
		Icon = ability.Icon,
		Key = KeybindsController.Key(AbilityController.ACTIONS[slot], EKeybindsPlatform.PC),
		PadKey = KeybindsController.Key(AbilityController.ACTIONS[slot], EKeybindsPlatform.Gamepad),
		Accent = AbilityColumn.AccentOf(ability.Kind),
		Cost = source(ability.Cost or 0),
		Cooling = source(0),
		Seconds = source(0),
		UsedAt = source(-math.huge),
		DeniedAt = source(-math.huge),
		ReadyAt = source(-math.huge),
	}
end

-- The meteor shower panel's crystal places.
local meteorSlots = table.create(EventPanels.Meteor.SLOTS)
for index = 1, EventPanels.Meteor.SLOTS do
	meteorSlots[index] = {
		State = source(EventsController.Meteor.ESlot.Sky),
		At = source(-math.huge),
		Stage = source(0),
		StepAt = source(-math.huge),
		Fuse = source(1),
	}
end

local state: Types.THudState = {
	Scale = source(1),
	TopbarRight = source(0),
	TopbarLeft = source(0),
	ScreenWidth = source(0),
	Now = source(UiClock.Now()),
	Breath = source(UiClock.Now()),
	Phase = source("Waiting" :: Types.TPhase),
	PhaseAt = source(-math.huge),
	PreviousPhase = source("Waiting" :: Types.TPhase),
	Round = source(0),
	Countdown = source(0),
	CountdownAt = source(-math.huge),
	IsRestOpen = source(false),
	IsGiantDown = source(false),
	IsRestPaused = source(false),
	RestClosedAt = source(-math.huge),
	Votes = source(0),
	VotesNeeded = source(0),
	CanSkip = source(false),
	SkipProgress = source(0),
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
		DropWonAt = table.create(BossBar.MOST_DROPS),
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
	NextBossName = source(""),
	NextBossIcon = source(EIcons.BossSigil),
	NextBossNumber = source(0),
	Gold = source(0),
	GoldShown = source(0),
	GoldDeniedAt = source(-math.huge),
	Wallet = Gold.NewWallet(),
	Health = source(0),
	MaxHealth = source(0),
	BarHealth = source(0),
	BarMax = source(0),
	HealthTrack = BarJuice.NewTrack(),
	IsDown = source(false),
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
	Downed = source(table.freeze({}) :: { Player }),
	Head = source(nil :: BasePart?),
	IsFirstPerson = source(false),
	Mates = Teammates.NewState(),
	Vignette = source(0),
	VignetteColor = source(Theme.Color.Hurt),
	Shock = source(0),
	Squad = source(table.freeze({}) :: { Types.TSquadMember }),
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
		Slots = meteorSlots,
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
	Crusher = EventPanels.Crusher.NewState(),
	Siege = EventPanels.Siege.NewState(),
	Mission = EventPanels.Mission.NewState(),
	EnemiesLeft = EventPanels.EnemiesLeft.NewState(),
	Loaner = EventPanels.Loaner.NewState(),
	GoldPack = {
		Amount = source(0),
		At = source(-math.huge),
	},
	Relics = {
		Dropped = source(nil :: TData.TRelic?),
		DroppedAt = source(-math.huge),
		Near = source(nil :: Types.TRelicNear?),
		NearGood = nearTip.Shown,
		Clock = source(0),
	},
	Toast = {
		Kind = source("New"),
		Relic = source(nil :: Types.TRelicSlot?),
		Gun = source(0),
		Copies = source(1),
		At = source(-math.huge),
		Hold = source(Toast.HOLD),
		Out = source(Toast.OUT),
		Clock = source(0),
	},
	Order = {
		Id = source(0),
		Board = source(1),
		At = source(-math.huge),
		Hold = source(OrderToast.HOLD),
		Clock = source(0),
	},
	Weapon = {
		Offer = source(GunsCore.STARTER_LADDER[2] :: GunsCore.TLadderStep?),
		Held = source(GunsCore.STARTER_LADDER[1] :: GunsCore.TLadderStep?),
		Step = source(1),
		CanAfford = source(false),
		Clock = source(math.huge),
		BoughtAt = source(-math.huge),
		HandAt = source(Tune.HAND_IN_VIEW),
		AskedAt = source(-math.huge),
		DeniedAt = source(-math.huge),
		ReadyAt = source(-math.huge),
	},
	Vital = {
		Level = source(0),
		Price = source(healthUpgrades.PRICES[1] :: number?),
		Paid = source(0),
		CanAfford = source(false),
		Clock = source(math.huge),
		BoughtAt = source(-math.huge),
		LandAt = source(-math.huge),
		AskedAt = source(-math.huge),
		DeniedAt = source(-math.huge),
		ReadyAt = source(-math.huge),
		BarAt = source(Hotbar.HEALTH),
	},
	Abilities = abilities,
	-- The trader robot's sell corner (SetSellCorner): the rest's wave while this player stands in its ring (0 out of it),
	-- what pricing a sale reads, and what a SELL press does.
	Sell = {
		Round = source(0),
		Press = function(_: number) end,
		-- The corner opened the squad screen (stepping into the ring): leaving it shuts it.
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
	ClassId = source(AbilityController.Class.Id),
	Ultimate = {
		Slot = #abilities + 1,
		Name = AbilityController.Class.Ultimate.Name,
		Kind = AbilityController.Class.Ultimate.Kind,
		Icon = AbilityController.Class.Ultimate.Icon,
		Key = KeybindsController.Key(AbilityController.ULTIMATE_ACTION, EKeybindsPlatform.PC),
		PadKey = KeybindsController.Key(AbilityController.ULTIMATE_ACTION, EKeybindsPlatform.Gamepad),
		Charge = source(0),
		IsReady = source(false),
		Burning = source(0),
		ChargedAt = source(-math.huge),
		UsedAt = source(-math.huge),
		DeniedAt = source(-math.huge),
		CanBuy = EProducts.ChargeUltimate ~= 0,
		BoughtAt = source(-math.huge),
		LandedAt = source(-math.huge),
	},
	CanRevive = EProducts.Revive ~= 0,
	CanQuickRevive = EProducts.QuickRevive ~= 0,
	Keys = table.freeze({
		Skip = KeybindsController.Key(MatchController.SKIP_ACTION, EKeybindsPlatform.PC),
		Upgrade = KeybindsController.Key(WeaponRunController.UPGRADE_ACTION, EKeybindsPlatform.PC),
		Health = KeybindsController.Key(HealthController.UPGRADE_ACTION, EKeybindsPlatform.PC),
		Charges = KeybindsController.Keys(AbilityController.CHARGE_ACTIONS, EKeybindsPlatform.PC),
	}),
	PadKeys = table.freeze({
		Skip = KeybindsController.Key(MatchController.SKIP_ACTION, EKeybindsPlatform.Gamepad),
		AutoSkip = KeybindsController.Key(EKeybinds.AutoSkip, EKeybindsPlatform.Gamepad),
		Upgrade = KeybindsController.Key(WeaponRunController.UPGRADE_ACTION, EKeybindsPlatform.Gamepad),
		Health = KeybindsController.Key(HealthController.UPGRADE_ACTION, EKeybindsPlatform.Gamepad),
		Charges = KeybindsController.Keys(AbilityController.CHARGE_ACTIONS, EKeybindsPlatform.Gamepad),
	}),
	Results = {
		IsOpen = source(false),
		ToggledAt = source(-math.huge),
		Clock = source(math.huge),
		Beat = source(0),
		Wave = source(0),
		IsNewBest = source(false),
		SquadKills = source(0),
		Seconds = source(0),
		Gems = source(0),
		TotalGems = source(0),
		MissionLost = source(0),
		FriendGems = source(0),
		DoubleRobux = source(0),
		CanWatchAd = source(false),
		Avatar = source(nil :: Model?),
		Doubled = source(0),
		DoubledAt = source(-math.huge),
		CanRevive = source(false),
		ReturnIn = source(0),
		ReturnShare = source(1),
		ReturnTickAt = source(-math.huge),
		IsReturnHeld = source(false),
		Votes = source(0),
		VotesNeeded = source(0),
		HasVoted = source(false),
		VotesAt = source(-math.huge),
	},
}
for index = 1, BossBar.MOST_DROPS do
	state.Boss.DropWonAt[index] = source(-math.huge)
end

local squadMembers: { [Player]: Types.TSquadMember } = {}
-- The Gold each squad row shows, before it is floored: it rolls toward the real amount.
local squadCash: { [Player]: number } = {}
-- Whether Roblox lets this player send invites (asked once, as the HUD starts), and the players already here when it
-- did: anyone else is news.
local canSendInvites = false
local presentAtStart: { [Player]: boolean } = {}
for _, player in Players:GetPlayers() do
	presentAtStart[player] = true
end
-- RETURN TO LOBBY's hold: when it went down (nil while not held), how full it is, and the ticks played on the way.
local leaveHeldAt: number? = nil
local leaveFill = 0
local leaveTicks = 0
local squadIcon: any = nil
local settingsIcon: any = nil
-- The HudLive root's gui, the space the top bar's icons are measured against (updateTopbarRoom).
local liveGui: ScreenGui? = nil
-- Whether SQUAD wears its word, and where its right edge stood when it last did (screen px).
-- Whether SQUAD shows its word, and where its worded button ends (updateTopbarRoom); when they are measured again, and the
-- screen they were measured on.
local topbarRoom = { IsLabelled = true, LabelRight = 0, NextAt = 0, Viewport = Vector2.zero }
-- Now runs while a gesture moves (Tune.MOTION_SECONDS past the last one that started) or the squad's announcement is
-- up.
local stir = UiClock.Motion(state.Now)
-- The Gold counter's own clock (TWallet), run while one of its gestures moves.
local walletStir = UiClock.Motion(state.Wallet.Clock)
-- CHARGE NOW's bolts (Shop), the last bought fill seen, the share of the meter still flying into the bar, and the last
-- time the meter filled that the ULT card has answered: a bought fill's answer waits for its last bolt.
local chargeFlight: Shop.TChargeFlight? = nil
local lastBoughtAt = -math.huge
local owedShare = 0
local chargedSeen = -math.huge
-- Orders finished and not shown yet, as (board, order Id), oldest first; orderClock until which the card on show runs.
local orderQueue: { { number } } = {}
local orderUntil = -math.huge
-- Seconds the HUD has been drawn: a card on show stands still while the HUD is hidden (the upgrade cards over it), so
-- it is never missed.
local orderClock = 0
-- The UiClock time until which the results' clock runs (the last of their one-off gestures to end).
local resultsUntil = -math.huge
local runStartedAt = 0
local lastCountdown = 0
-- A rest has opened and no countdown has followed it yet: the plate reads REST through an extraction too.
local isRestHeld = false
-- The wave on the client as the rest was last open.
local restRound = 0
local lastVotes = 0
local wasSkipOpen = false
-- WeaponRunController's stamps as last seen, and whether the offer was affordable last frame.
local lastUpgradedAt = -math.huge
local lastAskedAt = -math.huge
local lastDeniedAt = -math.huge
local wasAffordable = false
-- The UiClock time until which the weapon card or its show is moving (state.Weapon.Clock runs till then).
local weaponUntil = -math.huge
-- The same for the HEALTH card: HealthController's stamps as last seen, whether the next level was affordable last
-- frame, and until when the card or its show is moving.
local lastHealthUpgradedAt = -math.huge
local lastHealthAskedAt = -math.huge
local lastHealthDeniedAt = -math.huge
local wasHealthAffordable = false
local vitalUntil = -math.huge
-- The health bar's own max and health (state.BarMax, BarHealth), and the max it drew when the last level was bought:
-- the bar grows from that to the truth once the level lands.
local barMax = 0
local barGrowsFrom = 0
-- The Tool the local character holds, kept by ChildAdded / ChildRemoved: a bought gun's picture flies to it.
local heldTool: Tool? = nil
local selfHumanoid: Humanoid? = nil
-- The health bar's chase, in health, and the Gem Drill's, in a share of its whole.
local healthChase = BarJuice.NewChase(0)
local drillChase = BarJuice.NewChase(1)
-- The Gold counter's memory between frames (Gold.Step).
local goldMemory = Gold.NewMemory()
local goldDeniedAt = -math.huge
-- The boss bar's memory between frames, and what is seen of the boss each frame (one table, refilled).
local bossMemory = BossBar.NewMemory()
local bossSeen: BossBar.TBossSeen = {
	DataId = 0,
	Name = "",
	Share = 0,
	Top = { { UserId = 0, Name = "", Share = 0 }, { UserId = 0, Name = "", Share = 0 } },
	SelfId = LocalPlayer.UserId,
	IsRunning = false,
	WayKills = 0,
	WayNeeded = 0,
	Drops = {},
	WonAt = EquipmentDropController.WonAt,
}
-- The boss whose drops bossSeen holds (0 for none), so they are read once as it comes on.
local dropsBossId = 0
-- How the boss bar draws a treasure body, by its loot (BossBar's TTreasureLook).
local TREASURE_LOOKS: { [string]: Types.TTreasureLook } = table.freeze({
	Gold = table.freeze({ Accent = Theme.Palette.Gold, Icon = EIcons.GoldCoin, Currency = "Gold" }),
	Gems = table.freeze({ Accent = Theme.Color.Gem, Icon = EIcons.Gem, Currency = "Gems" }),
})
-- How the boss bar draws the Cursed Totem (BossBar's TEventLook), and which event the bar last showed: the treasure's
-- and the totem's bars each keep their last one's fall, so the newer one is the one drawn.
local TOTEM_LOOK: Types.TEventLook =
	table.freeze({ Accent = Theme.Color.Curse, Tag = "CURSE", Fallen = "BROKEN!", Escaped = "SANK" })
local isTotemNewest = false
-- An event's bar is held off until its banner has been read (UiClock), and the banner to fly into it as it comes on
-- ("" for none).
local eventBarAt = -math.huge
local eventBanner = ""
-- Display names by UserId for the boss bar's damage share, looked up once each.
local namesById: { [number]: string } = {}
-- The time since updateFrame last ran, so the per-frame batch passes a function that captures nothing.
local frameDt = 0

local function fade(since: number, seconds: number, now: number): number
	return math.clamp(1 - (now - since) / seconds, 0, 1)
end

-- Stamps a gesture's start and keeps Now ticking for it.
local function stamp(at: vide.Source<number>, now: number)
	at(now)
	stir(now + Tune.MOTION_SECONDS)
end

local function updateRound(now: number, gameNow: number)
	local isRestOpen = RestController.IsUp()
	if isRestOpen then
		isRestHeld = true
		restRound = MatchController.Round
	end
	-- A wave that opens with its boss due has no countdown: its own number ends the title.
	local hasNextOpened = not isRestOpen and MatchController.Round ~= restRound
	if hasNextOpened or MatchController.IsPreparing or MatchController.IsEnded or not MatchController.IsRunning then
		isRestHeld = false
	end
	local phase: Types.TPhase = if MatchController.IsEnded
		then "Ended"
		elseif MatchController.IsPreparing then "Preparing"
		elseif isRestHeld then "Resting"
		elseif MatchController.IsRunning and MatchController.Round > 0 then "Fighting"
		else "Waiting"
	if not isRestOpen and state.IsRestOpen() then stamp(state.RestClosedAt, now) end
	state.IsRestOpen(isRestOpen)
	state.IsRestPaused(RestController.IsPaused())
	local previous = state.Phase()
	if phase ~= previous then
		state.PreviousPhase(previous)
		stamp(state.PhaseAt, now)
		if previous == "Waiting" then runStartedAt = now end
	end

	local round = MatchController.Round
	state.Phase(phase)
	state.Round(round)
	state.RunSeconds(if phase == "Waiting" then 0 else math.floor(now - runStartedAt))
	if MatchController.Votes ~= lastVotes then
		lastVotes = MatchController.Votes
		stamp(state.VotesAt, now)
	end

	state.Votes(MatchController.Votes)
	state.VotesNeeded(MatchController.VotesNeeded)
	-- Never past a boss on its way (its way full) or up, nor past one fallen until its rest, nor while the Crystal Siege
	-- stands (it holds the waves): the server refuses the vote (RoundService).
	local wayNeeded = MatchController.BossWayNeeded
	local siegeBar = EventsController.Siege.Bar
	local isBossHeld = MatchController.BossDataId ~= 0
		or (wayNeeded > 0 and MatchController.BossWayKills >= wayNeeded)
		or MatchController.IsRestOwed
		or RestController.IsWaiting
		or RestController.IsFalling
		or (siegeBar.IsStanding and siegeBar.Outcome < 0)
	-- Nor while the wave still has bodies to come (RoundService waits for it to finish spawning).
	local canSkip = phase == "Fighting"
		and gameNow >= MatchController.SkipOpensAt
		and not isBossHeld
		and MatchController.Owed == 0
	if canSkip and not wasSkipOpen then stamp(state.SkipOpenedAt, now) end
	wasSkipOpen = canSkip
	state.CanSkip(canSkip)
	MatchController.IsSkipOpen = canSkip
	-- One cooldown across the countdown and the wave's opening seconds: SKIP WAVE fills from the moment a countdown
	-- starts. Rounded to the fill's own pixels, so a frame that would not move it writes nothing.
	local skipCooldownSeconds = RoundCore.PREPARE_SECONDS + RoundCore.GetSkipAfterSeconds(MatchController.Round)
	local waited = if phase == "Preparing"
		then RoundCore.PREPARE_SECONDS - (MatchController.PrepareEndsAt - gameNow)
		else skipCooldownSeconds - (MatchController.SkipOpensAt - gameNow)
	local cooldown = math.clamp(waited / skipCooldownSeconds, 0, 1)
	local isSkipShut = (phase ~= "Preparing" and phase ~= "Fighting") or isBossHeld
	state.SkipProgress(if isSkipShut then 0 else math.round(cooldown * Tune.SKIP_FILL_STEPS) / Tune.SKIP_FILL_STEPS)
	state.IsAutoSkip(ProfileController.IsAutoSkip)

	-- Resting, the square counts the rest down (RestController ticks its own last seconds).
	local countdown = if phase == "Resting"
		then RestController.SecondsShown()
		else math.ceil(math.max(MatchController.PrepareEndsAt - gameNow, 0))
	if countdown ~= lastCountdown then
		lastCountdown = countdown
		if phase == "Resting" then stamp(state.CountdownAt, now) end
		if phase == "Preparing" then
			stamp(state.CountdownAt, now)
			-- The upgrade screen's tick takes, quieter, so the game counts down in one voice. Silent on GO, and while
			-- down: the square has stepped aside; only its own last seconds when an event held it longer. A tick is a
			-- second gone: none for a count set while the match is held (the arrival begins the first one under its
			-- scene, as the loading screen lifts).
			local isCounting = countdown > 0 and countdown <= RoundCore.PREPARE_SECONDS and not TimeCore.IsPaused
			if isCounting and not state.IsDown() then SoundsCore.PlayUINamed("UI", "CountdownTick") end
		end
	end

	state.Countdown(countdown)

	-- The boss the way leads to, which moves on as it falls; before the server has said, the first one.
	local coming = nextBoss.Of()
	state.NextBossNumber(math.max(MatchController.BossWayNumber, 1))
	state.NextBossName(if coming then coming.Name else "")
	state.NextBossIcon(nextBoss.Icon())
end

-- One line of the boss's damage share: `damage` taken off a boss of `maxHealth` by `userId` (0 for nobody).
local function fillShare(line: BossBar.TShareSeen, userId: number, damage: number, maxHealth: number)
	local name = namesById[userId]
	if userId ~= 0 and not name then
		local player = Players:GetPlayerByUserId(userId)
		name = if player then player.DisplayName else nil
		namesById[userId] = name
	end

	line.UserId = if name then userId else 0
	line.Name = name or ""
	line.Share = if name and maxHealth > 0 then math.clamp(damage / maxHealth, 0, 1) else 0
end

-- A treasure body on the boss's bar in the boss's place (EventsController.Treasure.Bar; EventsService never runs one
-- with a boss): running, or, once over, its fall with this player's whole cut.
local function seeTreasure(data: TData.TEnemy, treasure: TData.TEnemyTreasure)
	local loot = EventsController.Treasure.Bar
	local isOver = loot.Outcome >= 0
	bossSeen.DataId = if isOver then 0 else data.Id
	bossSeen.Name = if isOver then "" else treasure.Title
	bossSeen.Share = math.clamp(loot.Health, 0, 1)
	fillShare(bossSeen.Top[1], loot.FirstId, loot.FirstShare, 1)
	fillShare(bossSeen.Top[2], loot.SecondId, loot.SecondShare, 1)
	bossSeen.Top[1].Cut = loot.FirstCut
	bossSeen.Top[2].Cut = loot.SecondCut
	bossSeen.Treasure = TREASURE_LOOKS[treasure.Currency]
	bossSeen.IsDigging = loot.IsDigging
	-- The 0 first: a time just past rounds up to -0, which the other way round is kept and written "-0s".
	bossSeen.Seconds = if loot.IsDigging then -1 else math.max(0, math.ceil(loot.DigAt - TimeCore.GameClock))
	bossSeen.Cut = if isOver then loot.Paid else loot.OwnCut
	bossSeen.IsEscaped = loot.Outcome == EventsController.Treasure.EOutcome.DugOut
	-- A run ending takes it away with nothing to show.
	bossSeen.IsRunning = MatchController.IsRunning
		and not MatchController.IsEnded
		and loot.Outcome ~= EventsController.Treasure.EOutcome.Gone
end

-- The Cursed Totem on the boss's bar in the boss's place (EventsController.Totem.Bar; EventsService never runs it with
-- a boss): standing, or, once over, its fall. In its own look, with a treasure's seconds and YOUR LOOT for its prize.
local function seeTotem()
	local totem = EventsController.Totem.Bar
	local isUp = totem.InstanceId ~= 0 and totem.Outcome < 0
	bossSeen.DataId = if isUp then EEnemiesIds.CursedTotem else 0
	bossSeen.Name = if isUp then Translate.Mark("CURSED TOTEM") else ""
	bossSeen.Share = math.clamp(totem.Health, 0, 1)
	fillShare(bossSeen.Top[1], totem.FirstId, totem.FirstShare, 1)
	fillShare(bossSeen.Top[2], totem.SecondId, totem.SecondShare, 1)
	bossSeen.Top[1].Cut = totem.FirstCut
	bossSeen.Top[2].Cut = totem.SecondCut
	bossSeen.Event = TOTEM_LOOK
	bossSeen.Treasure = TREASURE_LOOKS.Gold
	bossSeen.IsDigging = false
	bossSeen.Seconds = if isUp then math.max(0, math.ceil(totem.SinksAt - TimeCore.GameClock)) else -1
	bossSeen.Cut = if isUp then totem.OwnCut else totem.Paid
	bossSeen.IsEscaped = totem.Outcome == EventsController.Totem.EOutcome.Sank
	-- A run ending takes it away with nothing to show.
	bossSeen.IsRunning = MatchController.IsRunning
		and not MatchController.IsEnded
		and totem.Outcome ~= EventsController.Totem.EOutcome.Gone
end

-- The treasure hunt's panel (HuntPanel), from EventsController.Hunt.Bar: each change stamped for its gesture. Its
-- landing and end are stamped by the controller's signals.
local function updateHunt(now: number)
	local hunt = EventsController.Hunt.Bar
	local panel = state.Hunt
	if not hunt.IsUp or hunt.Outcome >= 0 then return end
	if hunt.Chests ~= panel.Chests() then panel.Chests(hunt.Chests) end
	if hunt.Found ~= panel.Found() then
		if hunt.Found > panel.Found() then stamp(panel.FoundAt, now) end
		panel.Found(hunt.Found)
	end
	local left = math.max(hunt.Mounds - hunt.Dug, 0)
	if left ~= panel.Left() then
		if left < panel.Left() then stamp(panel.DugAt, now) end
		panel.Left(left)
	end
	local seconds = math.max(0, math.ceil(hunt.EndsAt - TimeCore.GameClock))
	if seconds ~= panel.Seconds() then
		stamp(panel.TickAt, now)
		panel.Seconds(seconds)
	end
end

-- The meteor shower's panel (MeteorPanel), from EventsController.Meteor.Bar: each change stamped for its gesture.
-- Returns whether a crystal of it stands (its beat breathes).
local function syncMeteor(now: number): boolean
	local shower = EventsController.Meteor.Bar
	local panel = state.Meteor
	local ESlot = EventsController.Meteor.ESlot
	if shower.Meteors ~= panel.Meteors() then panel.Meteors(shower.Meteors) end
	if shower.Landed ~= panel.Landed() then
		if shower.Landed > panel.Landed() then stamp(panel.LandedAt, now) end
		panel.Landed(shower.Landed)
	end
	local count = math.min(#shower.Slots, EventPanels.Meteor.SLOTS)
	if count ~= panel.Crystals() then panel.Crystals(count) end

	local isStanding = false
	for index, place in panel.Slots do
		local seen = shower.Slots[index]
		if not seen then continue end
		local slotState = seen.State
		if slotState ~= place.State() then
			stamp(place.At, now)
			if slotState == ESlot.Mined then
				stamp(panel.MinedAt, now)
			elseif slotState == ESlot.Burst then
				stamp(panel.LostAt, now)
			end
			place.State(slotState)
		end
		if seen.Stage ~= place.Stage() then
			if seen.Stage > place.Stage() and slotState == ESlot.Standing then stamp(place.StepAt, now) end
			place.Stage(seen.Stage)
		end
		local fuse = math.ceil(seen.Fuse * EventPanels.Meteor.FUSE_STEPS) / EventPanels.Meteor.FUSE_STEPS
		if fuse ~= place.Fuse() then place.Fuse(fuse) end
		if slotState == ESlot.Standing then isStanding = true end
	end

	-- A new pay rolls on from the number showing, even mid-roll.
	local gold = shower.OwnGold
	if gold ~= panel.Gold() then
		local rolled = Motion.Out(Motion.Progress(now, panel.GoldAt(), EventPanels.Meteor.ROLL_SECONDS))
		panel.GoldFrom(math.round(Motion.Lerp(panel.GoldFrom(), panel.Gold(), rolled)))
		stamp(panel.GoldAt, now)
		panel.Gold(gold)
	end

	return isStanding
end

-- Its landing and end are stamped by the controller's signals.
local function updateMeteor(now: number): boolean
	local shower = EventsController.Meteor.Bar
	if not shower.IsUp or shower.Outcome >= 0 then return false end
	return syncMeteor(now)
end

-- The Gem Drill's panel (DrillPanel), from EventsController.Drill.Bar: each change stamped for its gesture, its depth
-- in whole px, its health chased as the player's is (BarJuice). Its landing and end are stamped by the controller's
-- signals, so it is read only while it runs (or with `isEnding`, as it ends). Returns whether it is jammed (its word
-- blinks).
local function syncDrill(now: number, dt: number, isEnding: boolean?): boolean
	local seen = EventsController.Drill.Bar
	if not isEnding and (not seen.IsUp or seen.Outcome >= 0) then return false end
	local panel = state.Drill
	-- A pay (its Gems or Gold) rolled on from the number showing, even mid-roll.
	local function roll(amount: number, shown: any, from: any, at: any)
		if amount == shown() then return end
		local rolled = Motion.Out(Motion.Progress(now, at(), EventPanels.Drill.ROLL_SECONDS))
		from(math.round(Motion.Lerp(from(), shown(), rolled)))
		stamp(at, now)
		shown(amount)
	end

	local depth = math.floor(seen.Depth * EventPanels.Drill.DEPTH_STEPS) / EventPanels.Drill.DEPTH_STEPS
	if depth ~= panel.Depth() then panel.Depth(depth) end
	local bite = BarJuice.Step(drillChase, seen.Health, 1, dt, now, false)
	if bite > 0 then stir(now + Tune.MOTION_SECONDS) end
	BarJuice.Write(panel.Bar, drillChase, bite, seen.Health, now)
	panel.Heart(seen.Heart)
	if seen.IsHealthShown ~= (panel.HealthShownAt() > panel.HealthHiddenAt()) then
		stamp(if seen.IsHealthShown then panel.HealthShownAt else panel.HealthHiddenAt, now)
	end
	if seen.Struck ~= panel.Struck() then
		if seen.Struck > panel.Struck() then stamp(panel.StruckAt, now) end
		panel.Struck(seen.Struck)
	end
	if seen.IsJammed ~= panel.IsJammed() then panel.IsJammed(seen.IsJammed) end
	if seen.IsRushed ~= panel.IsRushed() then panel.IsRushed(seen.IsRushed) end
	roll(seen.OwnGems, panel.Gems, panel.GemsFrom, panel.GemsAt)
	roll(seen.OwnGold, panel.Gold, panel.GoldFrom, panel.GoldAt)

	return seen.IsJammed
end

-- The boss's bar, from what the server last said about the boss up, or the event body running (a treasure, the
-- totem; the hunt has its own panel).
local function updateBoss(now: number, dt: number)
	local data = DataCore.Enemies.ById[MatchController.BossDataId]
	local maxHealth = MatchController.BossMaxHealth
	local treasureData = if data then nil else DataCore.Enemies.ById[EventsController.Treasure.Bar.DataId]
	local treasure = if treasureData then treasureData.Treasure else nil
	bossSeen.DataId = if data then data.Id else 0
	bossSeen.Name = if data then data.Name else ""
	bossSeen.Share = if data and maxHealth > 0 then math.clamp(MatchController.BossHealth / maxHealth, 0, 1) else 0
	fillShare(bossSeen.Top[1], MatchController.BossFirstId, MatchController.BossFirstDamage, maxHealth)
	fillShare(bossSeen.Top[2], MatchController.BossSecondId, MatchController.BossSecondDamage, maxHealth)
	bossSeen.IsRunning = MatchController.IsRunning and not MatchController.IsEnded
	bossSeen.Treasure = nil
	bossSeen.Event = nil
	bossSeen.Cracked = if not data
			or not data.Boss
			or not data.Boss.Armor
		then nil
		elseif MissionsController.Stage().Piece then MissionsController.State.Done
		else 0
	if not data and isTotemNewest then
		seeTotem()
	elseif treasureData and treasure then
		seeTreasure(treasureData, treasure)
	end
	-- An event's bar waits while its banner is read, then comes on as the banner flies into it.
	if not data and bossMemory.DataId == 0 and now < eventBarAt then
		bossSeen.DataId = 0
		bossSeen.Name = ""
	end
	bossSeen.WayKills = MatchController.BossWayKills
	bossSeen.WayNeeded = MatchController.BossWayNeeded
	if bossSeen.DataId ~= dropsBossId then
		dropsBossId = bossSeen.DataId
		local drops = {}
		for index, item in EquipmentCore.DropsOf(dropsBossId) do
			if index > BossBar.MOST_DROPS then break end
			local drop = item.Drop :: TData.TEquipmentDrop
			drops[index] =
				{ Id = item.Id, Chance = drop.Chance, IsOwned = EquipmentDropController.Owned[item.Id] == true }
		end
		bossSeen.Drops = drops
		EquipmentDropController.Warm(EquipmentCore.DropsOf(dropsBossId))
	end
	local wasId = bossMemory.DataId
	stir(BossBar.Update(state.Boss, bossMemory, bossSeen, now, dt))
	if bossMemory.DataId == 0 or bossMemory.DataId == wasId or eventBanner == "" then return end
	if not data and Announce.FlyIntoBar(state, eventBanner, now) then stir(now + Announce.INTO_BAR_SECONDS) end
	eventBanner = ""
end

local function updateWallet(now: number, dt: number)
	-- Gold still flying in as coins is held back. A kill's Gold and its coins are fired together and arrive in one
	-- flush, so the counter never sees one without the other.
	local gold = MatchController.Gold
	state.Gold(gold)
	state.GoldDeniedAt(goldDeniedAt)
	walletStir(Gold.Step(state, goldMemory, gold, CoinsController.PendingGold, now, dt))
end

local function updateHealth(now: number, dt: number)
	local health, maxHealth = HealthController.Health, HealthController.MaxHealth
	-- Until the server's first Health arrives, the Humanoid's mirror of it.
	if maxHealth <= 0 then
		local humanoid = selfHumanoid
		if humanoid then
			health, maxHealth = humanoid.Health, humanoid.MaxHealth
		end
	end

	-- A bought level is on its way to the bar until it lands, then the bar's max rises into it. The max and the health
	-- are held back by the same amount, so the fill never slides backwards on the one event that made it bigger, and a
	-- hit taken meanwhile still shows at once.
	local grown = Motion.Decelerate(Motion.Progress(now, state.Vital.LandAt(), HealthUpgrade.Timing.GROW))
	barMax = if maxHealth > barGrowsFrom and barGrowsFrom > 0
		then barGrowsFrom + (maxHealth - barGrowsFrom) * grown
		else maxHealth
	local barHealth = math.max(health - (maxHealth - barMax), 0)
	-- While the bar grows into a bought level its health rises with its max, which is not a heal, its last step included.
	local bite, given = BarJuice.Step(healthChase, barHealth, barMax, dt, now, barMax ~= state.BarMax())
	if bite > 0 or given > 0 then stir(now + Tune.MOTION_SECONDS) end
	BarJuice.Write(state.HealthTrack, healthChase, bite, if barMax > 0 then barHealth / barMax else 0, now, given)

	local isDown = MatchController.IsRunning and DownedController.IsDown
	state.Health(health)
	state.MaxHealth(maxHealth)
	state.BarHealth(barHealth)
	state.BarMax(barMax)
	state.IsDown(isDown)
	local head = state.Head()
	local isFirstPerson = head ~= nil
		and (Workspace.CurrentCamera.CFrame.Position - head.Position).Magnitude < Tune.FIRST_PERSON_STUDS
	if isFirstPerson ~= state.IsFirstPerson() then stamp(state.ViewSwappedAt, now) end
	state.IsFirstPerson(isFirstPerson)

	local hurtWeight = math.min(HealthController.HurtShare / Tune.HURT_HEAVY_SHARE, 1)
	local hurt = (Tune.HURT_LIGHT + (Tune.HURT_HEAVY - Tune.HURT_LIGHT) * hurtWeight)
		* fade(UiClock.FromOs(HealthController.HurtAt), Tune.HURT_SECONDS, now)
	local kill = if isDown
		then 0
		else Tune.KILL_EDGE * fade(UiClock.FromOs(EnemiesController.OwnKillAt), Tune.KILL_SECONDS, now)
	local healedAt = UiClock.FromOs(HealthController.HealedAt)
	local healWeight = math.min(HealthController.HealedShare / Tune.HEAL_FULL_SHARE, 1)
	local heal = (Tune.HEAL_LIGHT + (Tune.HEAL_FULL - Tune.HEAL_LIGHT) * healWeight)
		* Motion.Out(Motion.Progress(now, healedAt, Tune.HEAL_RISE))
		* fade(healedAt + Tune.HEAL_RISE, Tune.HEAL_SECONDS, now)
	local share = if maxHealth > 0 then health / maxHealth else 1
	local low = if not isDown and share < Tune.LOW_HEALTH_SHARE
		then Tune.LOW_HEALTH_EDGE * (0.75 + 0.25 * math.sin(now * 4))
		else 0
	local potato = EventsController.Potato.Bar
	local isHoldingPotato = potato.IsSelfHolder and potato.Outcome < 0 and not potato.IsFalling and not isDown
	local beeped = fade(UiClock.FromOs(potato.BeepAt), Tune.POTATO_BEEP_SECONDS, now)
	local fuse = if isHoldingPotato
		then (Tune.POTATO_EDGE + Tune.POTATO_EDGE_HOT * math.min(potato.Heat, 1)) * beeped
		else 0
	local red = math.max(hurt, low, fuse)
	local waveDone = Tune.WAVE_DONE_PEAK * fade(UiClock.FromOs(MatchController.WaveDoneAt), Tune.WAVE_DONE_SECONDS, now)
	-- Down: the blow's red held, cooling into the dark frame that stays until the rebuild starts.
	local downEdge, downColor = 0, Theme.Color.Hurt
	if isDown then
		local cooled = Motion.Out(Motion.Progress(now, UiClock.FromOs(DownedController.DownAt), Tune.DOWN_COOL))
		local gone = Motion.Decelerate(Motion.Progress(now, UiClock.FromOs(DownedController.RebuildAt), Tune.DOWN_OUT))
		local isGoing = DownedController.RebuildAt > DownedController.DownAt
		downEdge = (Tune.DOWN_PEAK + (Tune.DOWN_HOLD - Tune.DOWN_PEAK) * cooled) * (if isGoing then 1 - gone else 1)
		downColor = Theme.Color.Hurt:Lerp(Tune.DOWN_EDGE, cooled)
	end
	local edge, edgeColor = Overlays.EdgeMix(
		kill,
		Theme.Palette.White,
		heal,
		Tune.HEAL_COLOR,
		waveDone,
		Theme.Palette.Green,
		red,
		Theme.Color.Hurt,
		downEdge,
		downColor
	)
	state.Vignette(edge)
	state.VignetteColor(edgeColor)
	local shock = DownedController.Shock(os.clock())
	if shock ~= state.Shock() then state.Shock(shock) end

	-- A squadmate down asks first (HEAL ALL as REVIVE ALL), then the player's own low health, then the nuke: a late
	-- wave's crowd is over the nuke's line nearly all along, and would keep the heal off the screen for good.
	local last = state.AskedItem()
	local crowd = if last == "Nuke" then Tune.NUKE_LEAVE_ENEMIES else Tune.NUKE_PROMPT_ENEMIES
	local hurtShare = if last == "Heal" then Tune.HEAL_LEAVE_SHARE else Tune.HEAL_PROMPT_SHARE
	local asked = if not MatchController.IsRunning or isDown
		then ""
		elseif #state.Downed() > 0 then "Revive"
		elseif maxHealth > 0 and share < hurtShare then "Heal"
		elseif EnemiesController.Count > crowd then "Nuke"
		else ""
	if asked ~= last then state.AskedItem(asked) end
end

-- The announcements waiting for the toast (Toast), oldest first, when the one up has gone (UiClock), and what runs its
-- clock. One at a time, a relic's in turn; a weapon upgrade goes first and cuts a relic's short. One table: this
-- file's main chunk is at Luau's 200 locals.
local toasts = {
	-- `From`: the UiClock time it may come at the soonest (a stall's good, once it has flown to its buyer); `Count`: its
	-- copies, read as it comes.
	Queue = {} :: {
		{
			Kind: string,
			Slot: Types.TRelicSlot?,
			Copies: number,
			Gun: number?,
			From: number?,
			Count: (() -> number)?,
		}
	},
	GoneAt = -math.huge,
	-- A black market weapon to tell of once no boss or execution is up (a gun data Id), 0 for none.
	MarketHeld = 0,
	-- A difficulty just opened (its place in MapsCore.DIFFICULTIES, 0 for none), and the os.clock() its card joins the
	-- queue at: behind any achievement the same kill finished.
	DifficultyHeld = 0,
	DifficultyAt = 0,
	Stir = UiClock.Motion(state.Toast.Clock),
	-- What can be used now (ReadyTag). The gun last told of, how many times, and the UiClock time it may be told again.
	ReadyGun = 0,
	ReadyTold = 0,
	ReadyFrom = 0,
	-- The filling of the ultimate last told of (AbilityController.ChargedAt).
	UltTold = -math.huge,
	-- One is on its way to its card, which answers as it lands.
	IsLanding = false,
	-- When a free revive was last told of.
	FreeReviveAt = -math.huge,
	-- GOOBER is telling of the next gun (Lessons).
	IsLessonUp = false,
}
-- A gun not bought is told of once more, this long after the first time, and then no more.
toasts.READY_AGAIN = 15
toasts.READY_TIMES = 2

-- When the one up has gone, off its own stamps: a ready tag's once its card has answered too.
function toasts.Settle()
	local toast = state.Toast
	local echo = if Toast.Ready.IsKind(toast.Kind()) then Toast.Ready.ECHO else 0
	toasts.GoneAt = toast.At() + Toast.IN + toast.Hold() + toast.Out() + echo
	EventPanels.HudLine.ToastUntil = toasts.GoneAt
end

-- The next waiting, once the one up has gone: a weapon upgrade's short stay, a relic's whole one alone or less with
-- more behind it.
function toasts.Next(now: number)
	local queue = toasts.Queue
	if #queue == 0 or now < toasts.GoneAt + Toast.NEXT then return end
	local index = toasts.Pick()
	if not index or now < (queue[index].From or 0) then return end
	-- A loaner on its way into the hands is the one thing to look at; a weapon just bought is told as it lands.
	if toasts.Loaner.IsArriving(now) and queue[index].Kind ~= "Weapon" then return end
	-- The potions banner stands in the same place: one after the other, a weapon just bought sending it away.
	if EventPanels.HudLine.IsBannerUp then
		if queue[index].Kind == "Weapon" then EventPanels.HudLine.IsBannerCut = true end
		return
	end
	local entry = table.remove(queue, index)
	local isReady = Toast.Ready.IsKind(entry.Kind)
	local hold = if entry.Kind == "Weapon"
		then Toast.WEAPON_HOLD
		elseif #queue > 0 then Toast.HOLD_QUEUED
		elseif isReady then Toast.Ready.HOLD
		else Toast.HOLD
	local toast = state.Toast
	toast.Kind(entry.Kind)
	toast.Copies(if entry.Count then entry.Count() else entry.Copies)
	toast.Hold(hold)
	toast.Out(if isReady then Toast.Ready.OUT else Toast.OUT)
	toast.At(now)
	toast.Relic(entry.Slot)
	toast.Gun(entry.Gun or 0)
	toasts.IsLanding = isReady
	if entry.Kind == "GunReady" then toasts.ReadyFrom = now + toasts.READY_AGAIN end
	toasts.Settle()
	toasts.Stir(toasts.GoneAt)
end

-- The place in the queue of the next to come: the first, but for a ready tag nobody would see now (the body down, a
-- screen or a scene up), which waits while those behind it go by. One whose thing was bought or cast while it waited is
-- dropped.
function toasts.Pick(): number?
	local queue = toasts.Queue
	local index = 1
	while index <= #queue do
		local entry = queue[index]
		if not Toast.Ready.IsKind(entry.Kind) then return index end
		if not toasts.IsReady(entry.Kind, entry.Gun) then
			table.remove(queue, index)
			-- Not told after all: it may be, once the Gold covers it again.
			if entry.Kind == "GunReady" and entry.Gun == toasts.ReadyGun then
				toasts.ReadyTold -= 1
				toasts.ReadyFrom = 0
			end
			continue
		end
		if toasts.CanTell(entry.Kind) then return index end
		index += 1
	end
	return nil
end

-- A find or drop of the local player's, told in turn (a run of finds one after another, never one over another): the
-- one up stays less long while others wait, leaving from where it is, never cut short.
function toasts.Relic(slot: Types.TRelicSlot, kind: string, copies: number, now: number)
	toasts.Add({ Kind = kind, Slot = slot, Copies = copies }, now)
end

function toasts.Add(entry: any, now: number)
	table.insert(toasts.Queue, entry)
	local toast = state.Toast
	if now < toasts.GoneAt then
		local current = toast.Hold()
		local hold = math.min(current, math.max(Toast.HOLD_QUEUED, now - toast.At() - Toast.IN))
		if hold < current then
			toast.Hold(hold)
			toasts.Settle()
		end
	end
	toasts.Next(now)
end

-- A weapon in the black market's new stock (BlackMarket.Stocked), told in turn like a find, once no boss and no
-- execution is up: an offer nobody asked for never comes over a fight for the run.
function toasts.Market(now: number)
	if toasts.MarketHeld == 0 or MatchController.BossDataId ~= 0 or BossController.IsExecutionOn() then return end
	table.insert(toasts.Queue, { Kind = "Market", Copies = 0, Gun = toasts.MarketHeld })
	toasts.MarketHeld = 0
	toasts.Next(now)
end

-- The one up leaves at once, quickly.
function toasts.Cut(now: number)
	local toast = state.Toast
	toast.Hold(now - toast.At() - Toast.IN)
	toast.Out(Toast.CUT)
	toasts.GoneAt = now + Toast.CUT
	toasts.IsLanding = false
end

-- A weapon upgrade bought: told before anything waiting. One already up stays, telling the new gun for a whole stay
-- from now; a relic's still up leaves at once, quickly, and is not told again.
function toasts.Weapon(now: number)
	local toast = state.Toast
	local t = now - toast.At()
	local leaveAt = Toast.IN + toast.Hold()
	local isStaying = now < toasts.GoneAt and t < leaveAt
	if isStaying and toast.Kind() == "Weapon" then
		local hold = t + Toast.WEAPON_HOLD
		toast.Hold(hold)
		toasts.Settle()
		toasts.Stir(toasts.GoneAt)
		return
	end

	if isStaying then toasts.Cut(now) end
	local first = toasts.Queue[1]
	if not first or first.Kind ~= "Weapon" then table.insert(toasts.Queue, 1, { Kind = "Weapon", Copies = 0 }) end
	toasts.Next(now)
end

-- Stamps one of the weapon card's gestures. Every one is over within Timing.TOTAL, and stamp keeps Now ticking at
-- least that long too.
local function stampWeapon(at: vide.Source<number>, now: number)
	stamp(at, now)
	weaponUntil = now + WeaponUpgrade.Timing.TOTAL
end

local function updateWeapon(now: number)
	local weapon = state.Weapon
	local offer = WeaponRunController.Offer()
	weapon.Step(math.max(WeaponController.Step, 1))
	weapon.Held(WeaponRunController.Held())
	weapon.Offer(offer)

	-- A step up the ladder or, past its top, a run weapon level.
	if WeaponRunController.BoughtAt ~= lastUpgradedAt then
		lastUpgradedAt = WeaponRunController.BoughtAt
		stampWeapon(weapon.BoughtAt, now)
		toasts.Weapon(now)
	end

	if WeaponRunController.UpgradeAskedAt ~= lastAskedAt then
		lastAskedAt = WeaponRunController.UpgradeAskedAt
		stampWeapon(weapon.AskedAt, now)
	end

	if WeaponRunController.UpgradeDeniedAt ~= lastDeniedAt then
		lastDeniedAt = WeaponRunController.UpgradeDeniedAt
		stampWeapon(weapon.DeniedAt, now)
		-- Short of Gold, the counter says so too.
		if offer and MatchController.Gold < offer.Price then goldDeniedAt = now end
	end

	-- The sweep waits for the card to finish dealing the next step in, so it lands on a card at rest.
	local canAfford = offer ~= nil and goldMemory.Shown >= offer.Price
	weapon.CanAfford(canAfford)
	if not canAfford then
		wasAffordable = false
	elseif not wasAffordable and now >= weapon.BoughtAt() + WeaponUpgrade.Timing.TOTAL then
		wasAffordable = true
		stampWeapon(weapon.ReadyAt, now)
	end

	weapon.Clock(if now < weaponUntil then now else math.huge)
end

-- Stamps one of the HEALTH card's gestures, as stampWeapon does the weapon card's.
local function stampVital(at: vide.Source<number>, now: number)
	stamp(at, now)
	vitalUntil = now + HealthUpgrade.Timing.TOTAL
end

-- A world point on the screen, in the HUD's design px.
local function onScreen(at: Vector3): UDim2
	local point = Workspace.CurrentCamera:WorldToViewportPoint(at)
	local scale = state.Scale()
	return UDim2.fromOffset(math.round(point.X / scale), math.round(point.Y / scale))
end

-- Where the gun in hand is on the screen: its handle, or where first person holds it.
local function handPoint(): UDim2
	local handle = if heldTool then heldTool:FindFirstChild("Handle") else nil
	if state.IsFirstPerson() or not handle then return Tune.HAND_IN_VIEW end
	return onScreen((handle :: BasePart).Position)
end

-- Where the middle of the health bar is on the screen, in the HUD's design px: over the head, or in the corner in first
-- person.
local function healthBarPoint(): UDim2
	local head = state.Head()
	if not head or state.IsFirstPerson() then return Hotbar.HEALTH end

	-- Raised along the camera's up, as the bars' billboards are (Overhead.OFFSET).
	return onScreen(head.Position + Workspace.CurrentCamera.CFrame.UpVector * Overhead.OFFSET.Y)
end

local function updateVital(now: number)
	local vital = state.Vital
	local level = HealthController.Level
	local price = healthUpgrades.PRICES[level + 1]
	vital.Level(level)
	vital.Price(price)

	if HealthController.UpgradedAt ~= lastHealthUpgradedAt then
		lastHealthUpgradedAt = HealthController.UpgradedAt
		barGrowsFrom = barMax
		vital.Paid(healthUpgrades.PRICES[level] or 0)
		stampVital(vital.BoughtAt, now)
		vital.LandAt(now + HealthUpgrade.Timing.LAND)
	end

	if HealthController.UpgradeAskedAt ~= lastHealthAskedAt then
		lastHealthAskedAt = HealthController.UpgradeAskedAt
		stampVital(vital.AskedAt, now)
	end

	if HealthController.UpgradeDeniedAt ~= lastHealthDeniedAt then
		lastHealthDeniedAt = HealthController.UpgradeDeniedAt
		stampVital(vital.DeniedAt, now)
		-- Short of Gold, the counter says so too.
		if price and MatchController.Gold < price then goldDeniedAt = now end
	end

	-- The sweep waits for the card to finish dealing the next level in, so it lands on a card at rest.
	local canAfford = price ~= nil and goldMemory.Shown >= price
	vital.CanAfford(canAfford)
	if not canAfford then
		wasHealthAffordable = false
	elseif not wasHealthAffordable and now >= vital.BoughtAt() + HealthUpgrade.Timing.TOTAL then
		wasHealthAffordable = true
		stampVital(vital.ReadyAt, now)
	end

	vital.Clock(if now < vitalUntil then now else math.huge)
end

-- Mirrors one of AbilityController's stamps, and keeps Now ticking for the gesture it starts; true when it is new.
-- `value` is AbilityController's (os.clock()).
local function mirrorStamp(at: vide.Source<number>, value: number, now: number): boolean
	local stamped = UiClock.FromOs(value)
	if at() == stamped then return false end
	at(stamped)
	stir(now + Tune.MOTION_SECONDS)
	return true
end

-- Each bolt of a bought fill landing in the bar: a tick, and on the last the ULT card's moment of filling (stamped by
-- updateAbilities once nothing is owed).
local function landCharge(owed: number)
	owedShare = owed
	stamp(state.Ultimate.LandedAt, UiClock.Now())
	if owed > 0 then
		uiSounds.Count(0)
	else
		uiSounds.Reward("Legendary")
	end
end

-- `gameNow` for what runs on the match's clock (cooldowns, the beam), `now` for the HUD's own gestures.
local function updateAbilities(now: number, gameNow: number)
	-- The server names the class after the HUD is up.
	AbilityColumn.FollowClass(state, AbilityController.Class)

	-- The bought abilities' slots: one come in flies from where it was set down, on the screen as it is now.
	local charges, shown = AbilityController.Charges, state.Charges
	if shown.Abilities() ~= charges.Abilities then shown.Abilities(charges.Abilities) end
	if shown.Counts() ~= charges.Counts then shown.Counts(charges.Counts) end
	if shown.GotIndex() ~= charges.GotIndex then shown.GotIndex(charges.GotIndex) end
	if shown.GotAt() ~= UiClock.FromOs(charges.GotAt) then
		local from, size = charges.From, charges.FromSize
		local camera = Workspace.CurrentCamera
		local point = if from then camera:WorldToViewportPoint(from) else nil
		local isSeen = point ~= nil and point.Z > 0
		local scale = state.Scale()
		if point and isSeen then
			shown.From(UDim2.fromOffset(point.X / scale, point.Y / scale))
		else
			-- A model let go of behind the camera: its picture flies in all the same, from the middle.
			local middle = camera.ViewportSize / 2 / scale
			shown.From(if size then UDim2.fromOffset(middle.X, middle.Y) else nil)
		end
		-- Its model's size on the screen there: its picture takes over from it as big as it stood.
		local tall = if point then 2 * point.Z * math.tan(math.rad(camera.FieldOfView) / 2) else 0
		shown.FromSize(if size and isSeen then size * camera.ViewportSize.Y / tall / scale else nil)
	end
	mirrorStamp(shown.GotAt, charges.GotAt, now)
	if shown.Used() ~= charges.Used then shown.Used(charges.Used) end
	if shown.UsedIndex() ~= charges.UsedIndex then shown.UsedIndex(charges.UsedIndex) end
	if shown.DeniedIndex() ~= charges.DeniedIndex then shown.DeniedIndex(charges.DeniedIndex) end
	mirrorStamp(shown.UsedAt, charges.UsedAt, now)
	mirrorStamp(shown.DeniedAt, charges.DeniedAt, now)

	local slots = AbilityController.Slots
	for _, card in state.Abilities do
		local slot = slots[card.Slot]
		if not slot then continue end
		local left = math.max(slot.ReadyAt - gameNow, 0)
		local cooldown = if slot.Ability.Cooldown then AbilityController.CooldownOf(slot.Ability) else 1
		local cooling = AbilityColumn.Cooling(left, cooldown)
		card.Cost(AbilityController.CostOf(slot))
		if cooling == 0 and card.Cooling() > 0 then stamp(card.ReadyAt, now) end
		card.Cooling(cooling)
		card.Seconds(math.ceil(left))
		mirrorStamp(card.UsedAt, slot.UsedAt, now)
		-- Short of Gold, the counter says so too.
		local isDenied = mirrorStamp(card.DeniedAt, slot.DeniedAt, now)
		if isDenied and cooling == 0 and MatchController.Gold < card.Cost() then goldDeniedAt = now end
	end

	local ultimate = state.Ultimate
	local slot = slots[ultimate.Slot]
	if not slot then return end
	local needed = if slot.Ability.ChargeKills then AbilityController.ChargeKillsOf(slot.Ability) else 1
	if AbilityController.BoughtAt ~= lastBoughtAt then
		lastBoughtAt = AbilityController.BoughtAt
		local from = AbilityController.BoughtFrom
		if from < needed and chargeFlight then
			owedShare = 1 - from / needed
			stamp(ultimate.BoughtAt, now)
			chargeFlight.Throw(from / needed, now, landCharge)
		end
	end

	local share = math.clamp(AbilityController.Charge / needed - owedShare, 0, 1)
	local beamLeft = AbilityController.BeamUntil - gameNow
	ultimate.Charge(AbilityColumn.Charge(share))
	ultimate.IsReady(share >= 1)
	ultimate.Burning(AbilityColumn.Burning(beamLeft, AbilityController.BeamSeconds))
	if AbilityController.ChargedAt ~= chargedSeen and owedShare == 0 then
		chargedSeen = AbilityController.ChargedAt
		stamp(ultimate.ChargedAt, now)
	end
	mirrorStamp(ultimate.UsedAt, slot.UsedAt, now)
	mirrorStamp(ultimate.DeniedAt, slot.DeniedAt, now)
end

-- The squad screen's rows, from the lines the server sends. A number that goes up while the screen is up is stamped,
-- for the row's answer to it; with the screen shut nothing rolls and nothing is stamped.
local function updateSquad(now: number, dt: number)
	local isOpen = state.IsSquadOpen()
	state.CanInvite(
		canSendInvites and MatchController.Results == nil and #state.Squad() < InvitesCore.MATCH_MAX_PLAYERS
	)
	local scores = MatchController.Scores
	for player, member in squadMembers do
		local score = scores[player]
		if not score then continue end
		member.ClassName(AbilitiesCore.ClassOf(score.ClassId).Name)
		if isOpen and score.Kills > member.Kills() then stamp(member.KilledAt, now) end
		if isOpen and score.Deaths > member.Deaths() then stamp(member.DiedAt, now) end
		member.Kills(score.Kills)
		member.Deaths(score.Deaths)

		-- The local player's is the Gold counter's own number, which already rolls and holds back coins in flight.
		local shown = squadCash[player] or 0
		if member.IsSelf then
			shown = state.GoldShown()
		elseif not isOpen or score.Gold < shown then
			shown = score.Gold
		else
			shown += (score.Gold - shown) * math.min(dt * Tune.GOLD_ROLL_RATE, 1)
			if score.Gold - shown < 0.5 then shown = score.Gold end
		end

		squadCash[player] = shown
		member.Cash(math.floor(shown))
	end
end

-- RETURN TO LOBBY's hold: it fills while held, ticking up on the way, and sends the player off when full. Shut, the
-- squad screen lets go of it.
local function updateLeave(now: number, dt: number)
	local leave = state.Leave
	if leaveHeldAt and not state.IsSquadOpen() then leaveHeldAt = nil end

	local isSent = now - leave.SentAt() < Tune.LEAVE_WAIT_SECONDS
	if leaveHeldAt then
		leaveFill = math.clamp((now - leaveHeldAt) / Tune.LEAVE_HOLD_SECONDS, 0, 1)
		local ticks = math.floor(leaveFill * Tune.LEAVE_TICKS)
		if ticks > leaveTicks then
			leaveTicks = ticks
			if ticks < Tune.LEAVE_TICKS then uiSounds.Count(ticks - 1, Tune.LEAVE_TICKS, 2) end
		end
		if leaveFill >= 1 then
			leaveHeldAt = nil
			isSent = true
			stamp(leave.SentAt, now)
			SoundsCore.PlayClick()
			GamepadController.Rumble(Tune.LEAVE_RUMBLE, Tune.LEAVE_RUMBLE_SECONDS)
			MatchController.LeaveToLobby()
		end
	elseif not isSent and leaveFill > 0 then
		leaveFill = math.max(leaveFill - dt / Tune.LEAVE_DRAIN_SECONDS, 0)
	end

	leave.Fill(math.ceil(leaveFill * Tune.LEAVE_FILL_STEPS) / Tune.LEAVE_FILL_STEPS)
	local isHinting = leaveHeldAt ~= nil or now - leave.TappedAt() < Tune.LEAVE_HINT_SECONDS
	leave.Word(if isSent then "Sent" elseif isHinting then "Hold" else "Rest")
end

local function updateResults(now: number)
	local results = state.Results
	local run = MatchController.Results
	if (run ~= nil) ~= results.IsOpen() then
		results.IsOpen(run ~= nil)
		CameraController.SetMouseFreed("Results", run ~= nil)
		results.ToggledAt(now)
		resultsUntil = now + (if run then Results.Seconds.OPEN else Tune.RESULTS_CLOSE_SECONDS)
		-- The total as the run ended, which already holds its Gems: what a doubling adds is counted onto it as its
		-- Gems land, whenever the profile's own number arrives.
		if run then
			results.TotalGems(ProfileController.Gems)
			local mission = MissionsController.State
			results.MissionLost(if mission.IsDone then mission.Gems else 0)
		end
	end

	results.Beat(if run then now else 0)
	if not run then
		results.Clock(if now < resultsUntil then now else math.huge)
		return
	end

	-- Each one-off gesture keeps the clock running for as long as it lasts.
	local left = if run.IsReturnHeld then run.ReturnSeconds else math.max(run.ReturnAt - now, 0)
	local whole = math.ceil(left)
	if whole ~= results.ReturnIn() then
		results.ReturnTickAt(now)
		resultsUntil = math.max(resultsUntil, now + Results.Seconds.GESTURE)
	end

	if run.Votes ~= results.Votes() or run.VotesNeeded ~= results.VotesNeeded() then
		results.VotesAt(now)
		resultsUntil = math.max(resultsUntil, now + Results.Seconds.GESTURE)
	end

	if run.DoubledAt ~= results.DoubledAt() then
		resultsUntil = math.max(resultsUntil, run.DoubledAt + Results.Seconds.DOUBLED)
	end

	results.Clock(if now < resultsUntil then now else math.huge)
	results.Wave(run.Wave)
	results.IsNewBest(run.IsNewBest)
	results.SquadKills(run.SquadKills)
	results.Seconds(run.SecondsSurvived)
	results.Gems(run.Gems)
	results.FriendGems(MatchController.FriendGems)
	results.DoubleRobux(doubleGems.GetRobux(run.DoubleProductId) or 0)
	results.CanWatchAd(run.CanWatchAd and run.DoubleProductId ~= 0)
	results.Doubled(run.Doubled)
	results.DoubledAt(run.DoubledAt)
	results.CanRevive(MatchController.ReviveProductId ~= 0)
	results.ReturnIn(whole)
	results.ReturnShare(
		math.ceil(math.clamp(left / run.ReturnTotal, 0, 1) * Tune.RETURN_BAR_STEPS) / Tune.RETURN_BAR_STEPS
	)
	results.IsReturnHeld(run.IsReturnHeld)
	results.Votes(run.Votes)
	results.VotesNeeded(run.VotesNeeded)
	results.HasVoted(run.HasVoted)
end

-- Whether the HUD is drawn. The settings screen and the admin panel stand over the items, the wave and the hotbar, so
-- the HUD gives way to them. A boss's intro fades it out (UiFade).
local function isHudUp(): boolean
	return not SettingsController.IsOpen() and not AdminController.IsOpen() and UiFade.IsUp()
end

-- GOOBER's loaners, off LoanerController alone: the next one's shape, the charge and what he says of both.
do
	local DialogueController = require(script.Parent.DialogueController)
	local LoanerController = require(script.Parent.LoanerController)
	local function noBar(): number
		return 0
	end

	toasts.Loaner = EventPanels.Loaner.New(state, {
		Loan = function(): Types.TLoan?
			return LoanerController.Loans[LocalPlayer]
		end,
		Next = function()
			return LoanerController.Next
		end,
		Charge = function(): number
			return LoanerController.Charge(LocalPlayer)
		end,
		GameNow = function(): number
			return TimeCore.GameClock
		end,
		Stir = stir,
		Say = function(text: string, mood: any, hold: number, voice: string): number
			DialogueController.Begin(noBar, true)
			DialogueController.Goober(text, mood, hold, voice)
			return DialogueController.LineId
		end,
		Hush = function(id: number)
			if DialogueController.LineId == id then DialogueController.End() end
		end,
		IsSpeaking = DialogueController.IsSpeaking,
		IsHidden = function(): boolean
			return not isHudUp() or state.IsDown() or state.IsSquadOpen() or state.Phase() == "Ended"
		end,
	})
end

-- The first run's one line of GOOBER's, on a gun they could buy and have not. One thing told of at a time: it waits for the
-- toasts, the banners, any line spoken and a boss, and a ready tag waits for it (toasts.CanTell).
local lessons = require(script.Lessons).New(state, {
	IsBusy = function(now: number): boolean
		local phase = state.Phase()
		return (phase ~= "Preparing" and phase ~= "Fighting")
			or now < state.Announce.At() + Announce.SECONDS
			or now < toasts.GoneAt
			or toasts.Pick() ~= nil
			or toasts.Loaner.IsBusy(now)
			or MatchController.BossDataId ~= 0
			or TimeCore.IsPaused
	end,
	IsHidden = function(): boolean
		return not isHudUp() or state.IsDown() or state.IsSquadOpen() or state.Phase() == "Ended"
	end,
	GunToBuy = function(): number
		return toasts.GunToBuy()
	end,
})

NetworkMeta.Server.Squad.FirstRun.On(function(isFirst: boolean)
	if isFirst then
		lessons.Begin(UiClock.Now())
	else
		lessons.End()
	end
end)

-- The squad screen can be opened over the upgrade cards (its own root, over theirs), so only the settings screen and a
-- boss's intro take it away.
local function isSquadUp(): boolean
	return not SettingsController.IsOpen() and not AdminController.IsOpen() and UiFade.IsUp()
end

-- Runs the order card on show, and brings up the next one waiting once it has gone, only while the HUD is drawn (a
-- order finished as a wave clears lands under the upgrade pick, and waits for it).
local function updateOrder(dt: number)
	if toasts.DifficultyHeld ~= 0 and os.clock() >= toasts.DifficultyAt then
		table.insert(orderQueue, { OrderToast.DIFFICULTY, toasts.DifficultyHeld })
		toasts.DifficultyHeld = 0
	end
	if not isHudUp() then return end
	orderClock += dt
	local now = orderClock
	local notice = state.Order
	if now < orderUntil then
		notice.Clock(now)
		return
	end
	if notice.Id() ~= 0 then
		notice.Clock(now)
		notice.Id(0)
	end

	local nextOrder = orderQueue[1]
	if not nextOrder then return end
	table.remove(orderQueue, 1)
	local hold = OrderToast.HoldOf(nextOrder[1], orderQueue[1] ~= nil or toasts.DifficultyHeld ~= 0)
	orderUntil = now + OrderToast.Seconds(hold, nextOrder[1])
	notice.Board(nextOrder[1])
	notice.Hold(hold)
	notice.At(now)
	notice.Clock(now)
	notice.Id(nextOrder[2])
end

-- The down's fields (DownedController), each written only as it changes, and the squadmates down for the chips and
-- REVIVE ALL.
local downedList: { Player } = {}
local function updateDown(now: number)
	local down = state.Down
	local isDown = state.IsDown()
	local downAt, switchedAt = UiClock.FromOs(DownedController.DownAt), UiClock.FromOs(DownedController.SwitchedAt)
	local rebuildAt, stoodAt = UiClock.FromOs(DownedController.RebuildAt), UiClock.FromOs(DownedController.StoodAt)
	if down.At() ~= downAt then down.At(downAt) end
	if down.SwitchedAt() ~= switchedAt then down.SwitchedAt(switchedAt) end
	if down.RebuildAt() ~= rebuildAt then down.RebuildAt(rebuildAt) end
	if down.StoodAt() ~= stoodAt then down.StoodAt(stoodAt) end
	local isRebuilding = isDown and DownedController.RebuildAt > DownedController.DownAt
	if down.IsRebuilding() ~= isRebuilding then down.IsRebuilding(isRebuilding) end
	local watched = DownedController.Watched
	local name = if isDown and watched then watched.DisplayName else ""
	if down.Watched() ~= name then down.Watched(name) end
	if watched then
		local health, max = HealthController.HealthOf(watched)
		if down.WatchedHealth() ~= health then down.WatchedHealth(health) end
		if down.WatchedMax() ~= max then down.WatchedMax(max) end
	end
	local mates = if isDown then DownedController.MateCount() else 0
	if down.Mates() ~= mates then down.Mates(mates) end
	if isDown or now - stoodAt < Tune.DOWN_CLOCK_AFTER then down.Clock(now) end

	local count = 0
	local isChanged = false
	if MatchController.IsRunning then
		for _, player in Players:GetPlayers() do
			if player == LocalPlayer or not HealthController.IsPlayerDown(player) then continue end
			count += 1
			if downedList[count] ~= player then
				downedList[count] = player
				isChanged = true
			end
		end
	end
	for index = #downedList, count + 1, -1 do
		downedList[index] = nil
		isChanged = true
	end
	if isChanged then state.Downed(table.freeze(table.clone(downedList))) end
end

-- The top bar's icons keep their own size while the HUD scales with the screen: on a phone SQUAD (after Roblox's own
-- buttons) ran into the wave plate, and Settings into SKIP WAVE's vote count. SQUAD drops its word while its worded
-- width, with the admin panel's button after it for who has one, would reach the widest middle piece (the boss's bar),
-- and the skip block steps left (state.TopbarRight); an icon that reaches it all the same (a phone no wider than 16:9)
-- sends the bar down under it (state.TopbarLeft). The screen's design width (state.ScreenWidth) is measured with it.
-- Once every TOPBAR_LOOK and as the screen changes: a read of where a thing stands lays the whole UI out there and then,
-- 4 ms on a phone.
local function updateTopbarRoom(now: number, viewport: Vector2)
	local gui = liveGui
	if not gui or not squadIcon or not settingsIcon then return end
	if now < topbarRoom.NextAt and viewport == topbarRoom.Viewport then return end
	topbarRoom.NextAt, topbarRoom.Viewport = now + Tune.TOPBAR_LOOK, viewport
	local scale = state.Scale()
	local left, width = gui.AbsolutePosition.X, gui.AbsoluteSize.X
	local designWidth = math.round(width / scale)
	if state.ScreenWidth() ~= designWidth then state.ScreenWidth(designWidth) end

	local right = math.max(0, math.round((left + width - settingsIcon.widget.AbsolutePosition.X) / scale))
	if state.TopbarRight() ~= right then state.TopbarRight(right) end

	local squad = squadIcon.widget
	if topbarRoom.IsLabelled then topbarRoom.LabelRight = squad.AbsolutePosition.X + squad.AbsoluteSize.X end
	local middleLeft = left + width / 2 - (BossBar.WIDTH / 2 + Theme.EDGE) * scale
	local shouldLabel = topbarRoom.LabelRight + AdminController.IconWidth() <= middleLeft
	if shouldLabel ~= topbarRoom.IsLabelled then
		topbarRoom.IsLabelled = shouldLabel
		squadIcon:setLabel(if shouldLabel then "SQUAD" else "")
	end

	local iconsRight = math.max(squad.AbsolutePosition.X + squad.AbsoluteSize.X, AdminController.IconRight())
	local leftEnd = math.max(0, math.round((iconsRight - left) / scale))
	if state.TopbarLeft() ~= leftEnd then state.TopbarLeft(leftEnd) end
end

-- Every player's relics as cards on their squad row (Relics), by player then relic id, the clock their gestures run
-- off, and what writes them. One table: this file's main chunk is at Luau's 200 locals.
local relicCards = {
	ByPlayer = {} :: { [Player]: { [number]: Types.TRelicSlot } },
	Stir = UiClock.Motion(state.Relics.Clock),
	-- How long the clock runs on after each kind of gesture: a card's landing, punch or bump; a copy thrown out.
	SETTLE = 0.7,
}

-- What else each player holds, as cards after their relics (Held.Upgrades, Held.Charges): by player, their upgrades'
-- cards and their one-use abilities' cards, each in its order.
relicCards.Upgrades = {} :: { [Player]: { Types.TRelicSlot } }
-- This player's own cards of each upgrade, by its id (UpgradeLevel).
relicCards.Levels = {} :: { [number]: number }
relicCards.Charges = {} :: { [Player]: { Types.TRelicSlot } }

-- `player`'s cards on their squad row: their relics in the order found, then their upgrades, then their abilities.
function relicCards.Order(player: Player)
	local member = squadMembers[player]
	if not member then return end
	local byId = relicCards.ByPlayer[player] or {}
	local list = {}
	for _, id in RelicsController.Order(player) do
		local slot = byId[id]
		if slot then list[#list + 1] = slot end
	end
	for _, slot in relicCards.Upgrades[player] or {} do
		list[#list + 1] = slot
	end
	for _, slot in relicCards.Charges[player] or {} do
		list[#list + 1] = slot
	end
	member.Relics(table.freeze(list))
end

-- `player`'s cards of `kind` (Upgrades or Charges) are now `wanted` ({ Look, Info, Copies } each, in order): a card
-- kept for each look still there (its copies counted, punched when they grew), a new one landing, a gone one leaving.
function relicCards.Held(player: Player, kind: "Upgrades" | "Charges", wanted: { any })
	local now = UiClock.Now()
	local before = relicCards[kind][player] or {}
	local list = {}
	for _, entry in wanted do
		local slot: Types.TRelicSlot? = nil
		for _, old in before do
			if old.Relic.Name == entry.Look.Name then
				slot = old
				break
			end
		end
		if not slot then
			slot = {
				Relic = entry.Look,
				Info = entry.Info,
				Kind = if kind == "Upgrades" then "Upgrade" else "Ability",
				Copies = source(entry.Copies),
				LandedAt = source(now),
				AddedAt = source(-math.huge),
				FiredAt = source(-math.huge),
				DroppedAt = source(-math.huge),
				RechargeAt = source(0),
				Recharge = source(0),
			}
		end
		local card = slot :: Types.TRelicSlot
		card.Info = entry.Info
		if entry.Copies > card.Copies() then card.AddedAt(now) end
		card.Copies(entry.Copies)
		list[#list + 1] = card
	end
	relicCards[kind][player] = list
	relicCards.Order(player)
	if state.IsSquadOpen() then relicCards.Stir(now + relicCards.SETTLE) end
end

-- A relic of `player`'s held now (`how`: RelicsController.HOW): its card made or its copies counted. Unless it is a
-- sync it lands, punches or sinks; the local player's own find or drop brings the toast (a find out of a chest has
-- just flown into the player in the world: RelicsController).
function relicCards.Found(player: Player, relic: TData.TRelic, how: number)
	local now = UiClock.Now()
	local byId = relicCards.ByPlayer[player]
	if not byId then
		byId = {}
		relicCards.ByPlayer[player] = byId
	end
	local slot = byId[relic.Id]
	local isNew = slot == nil
	if not slot then
		slot = {
			Relic = relic,
			Copies = source(0),
			LandedAt = source(-math.huge),
			AddedAt = source(-math.huge),
			FiredAt = source(-math.huge),
			DroppedAt = source(-math.huge),
			RechargeAt = source(0),
			Recharge = source(0),
		}
		byId[relic.Id] = slot
	end
	local card = slot :: Types.TRelicSlot
	card.Copies(RelicsController.Copies(player, relic.Id))
	relicCards.Order(player)
	if how == RelicsController.HOW.Synced then return end

	local isDropped = how == RelicsController.HOW.Dropped
	if isDropped then
		card.DroppedAt(now)
	elseif isNew then
		card.LandedAt(now)
	else
		card.AddedAt(now)
	end
	-- Shut, the squad screen draws none of it: its clock runs again as it opens (Wake).
	if state.IsSquadOpen() then relicCards.Stir(now + relicCards.SETTLE) end
	if player ~= LocalPlayer then return end

	if isDropped then relicCards.Dropped(relic, now) end
	toasts.Relic(card, if isDropped then "Dropped" elseif isNew then "New" else "Copy", card.Copies(), now)
end

-- The local player bought `look` (its Name, Icon and Rarity) at the stall, an upgrade or a one-use ability: told by the
-- toast `delay` seconds from now, as it reaches them, with how many they hold by then (the server's Held comes first).
function relicCards.Bought(kind: "Upgrade" | "Ability", look: any, info: Types.TTipInfo, delay: number)
	local now = UiClock.Now()
	local slot: any = { Relic = look, Info = info, Kind = kind, Copies = source(1) }
	toasts.Add({
		Kind = "Good",
		Slot = slot,
		Copies = 1,
		From = now + delay,
		Count = function(): number
			for _, held in relicCards[if kind == "Upgrade" then "Upgrades" else "Charges"][LocalPlayer] or {} do
				if held.Relic.Name == look.Name then return held.Copies() end
			end
			return 1
		end,
	}, now)
end

-- The local player threw a copy of `relic` on the floor: its ghost falls out of its card on the squad screen.
function relicCards.Dropped(relic: TData.TRelic, now: number)
	state.Relics.Dropped(relic)
	state.Relics.DroppedAt(now)
	relicCards.Stir(now + Relics.GHOST_SECONDS)
end

-- Every card of `player`'s copies as they count now (a boost begun or ended changes them all).
function relicCards.Recount(player: Player)
	for id, slot in relicCards.ByPlayer[player] or {} do
		slot.Copies(RelicsController.Copies(player, id))
	end
end

-- The squad screen opens: the clock runs for the cards' recharges and boosts still under way.
function relicCards.Wake(now: number)
	local untilAt = now + relicCards.SETTLE
	for player, byId in relicCards.ByPlayer do
		local member = squadMembers[player]
		if member then untilAt = math.max(untilAt, member.BoostUntil()) end
		for _, slot in byId do
			untilAt = math.max(untilAt, slot.RechargeAt() + slot.Recharge())
		end
	end
	relicCards.Stir(untilAt)
end

-- The next gun on the ladder while the Gold covers it, 0 for none: the levels past its top are not told of, as they
-- never end.
function toasts.GunToBuy(): number
	local offer = state.Weapon.Offer()
	if not offer or not state.Weapon.CanAfford() then return 0 end
	return if state.Weapon.Step() < #WeaponRunController.Ladder then offer.Gun else 0
end

-- Whether what a ready tag of `kind` tells is still so.
function toasts.IsReady(kind: string, gunId: number?): boolean
	if kind == "UltReady" then return state.Ultimate.IsReady() end
	return gunId ~= nil and gunId ~= 0 and toasts.GunToBuy() == gunId
end

-- Whether a ready tag of `kind` would be seen now, and its card.
function toasts.CanTell(kind: string): boolean
	return MatchController.IsRunning
		and Toast.Ready.HasCard(kind)
		and state.Phase() ~= "Ended"
		and not state.IsDown()
		and not state.IsSquadOpen()
		and isHudUp()
		and not BossController.IsExecutionOn()
		and not toasts.IsLessonUp
		-- With a loaner in hand nobody is buying: the tag comes once their own is back.
		and not (kind == "GunReady" and toasts.Loaner.IsBusy(UiClock.Now()))
end

-- The ready tag up: its card answers as it lands. Until it sets off it is cut short once it is no longer so, or not seen.
function toasts.StepLanding(now: number)
	if not toasts.IsLanding then return end
	local toast = state.Toast
	local kind = toast.Kind()
	local landsAt = toasts.GoneAt - Toast.Ready.ECHO
	if now < landsAt then
		local isLeaving = now >= landsAt - Toast.Ready.OUT
		if isLeaving or (toasts.IsReady(kind, toast.Gun()) and toasts.CanTell(kind)) then return end
		toasts.Cut(now)
		return
	end

	toasts.IsLanding = false
	if kind == "UltReady" then
		stamp(state.Ultimate.ChargedAt, now)
	else
		stampWeapon(state.Weapon.ReadyAt, now)
	end
end

-- Tells of the next gun as the Gold comes to cover it, and of the ultimate as it fills. The tutorial teaches both itself.
function toasts.StepReady(now: number)
	toasts.StepLanding(now)

	local isTaught = Toast.Ready.IsTaught()
	if chargedSeen ~= toasts.UltTold then
		toasts.UltTold = chargedSeen
		if not isTaught and state.Ultimate.IsReady() then toasts.Add({ Kind = "UltReady", Copies = 0 }, now) end
	end

	local gunId = if isTaught then 0 else toasts.GunToBuy()
	if gunId == 0 then return end
	if gunId ~= toasts.ReadyGun then
		toasts.ReadyGun = gunId
		toasts.ReadyTold = 0
		toasts.ReadyFrom = 0
	end
	-- The card deals the next gun in first.
	local isDealt = now >= state.Weapon.BoughtAt() + WeaponUpgrade.Timing.TOTAL
	if toasts.ReadyTold >= toasts.READY_TIMES or now < toasts.ReadyFrom or not isDealt then return end
	toasts.ReadyTold += 1
	-- Not again while it waits: its turn says when (Next).
	toasts.ReadyFrom = math.huge
	toasts.Add({ Kind = "GunReady", Copies = 0, Gun = gunId }, now)
end

local function update(dt: number)
	local now = UiClock.Now()
	local gameNow = TimeCore.GameClock
	local viewport = Workspace.CurrentCamera.ViewportSize
	state.Scale(Theme.HudScale(viewport.Y))
	updateTopbarRoom(now, viewport)
	if toasts.MarketHeld ~= 0 then toasts.Market(now) end
	if #toasts.Queue > 0 then toasts.Next(now) end
	-- Each group under its own MicroProfiler label (performance/phone).
	debug.profilebegin("Hud.round")
	updateRound(now, gameNow)
	updateBoss(now, dt)
	-- After the bar has its fall: it tucks by that.
	if RestController.IsFalling then
		state.IsGiantDown(true)
	elseif state.IsGiantDown() then
		state.IsGiantDown(
			state.Phase() == "Resting" or (state.Phase() == "Fighting" and MatchController.BossDataId == 0)
		)
	end
	debug.profileend()
	debug.profilebegin("Hud.events")
	updateHunt(now)
	local isMeteorBeating = updateMeteor(now)
	local isDrillJammed = syncDrill(now, dt)
	local isCrusherArmed = EventPanels.Crusher.Sync(state, EventsController.Crusher.Bar, now, false, stamp)
	EventPanels.Potato.Sync(state, EventsController.Potato.Bar, now, false, stamp, stir)
	EventPanels.Siege.Sync(state, EventsController.Siege.Bar, now, dt, false, stamp, stir)
	EventPanels.Mission.Sync(state, MissionsController.Goal(), MissionsController.Stage(), now, dt, false, stamp, stir)
	local isBoulderHunting = EventPanels.Boulder.Sync(state, EventsController.Boulder.Bar, now, false, stamp, stir)
	toasts.Loaner.Step(now)
	-- A boss up or on its way is in the count (RoundService's countRemaining): the label waits for it to fall.
	local wayNeeded = MatchController.BossWayNeeded
	EventPanels.EnemiesLeft.Sync(
		state,
		MatchController.Remaining,
		MatchController.BossDataId ~= 0 or (wayNeeded > 0 and MatchController.BossWayKills >= wayNeeded),
		now,
		stamp
	)
	debug.profileend()
	debug.profilebegin("Hud.wallet")
	updateWallet(now, dt)
	debug.profileend()
	debug.profilebegin("Hud.health")
	updateVital(now)
	updateHealth(now, dt)
	local isAnyLow = Teammates.Step(state.Mates, HealthController.HealthOf, now, dt)
		or (not state.IsDown() and Teammates.IsLow(state.BarHealth(), state.BarMax()))
	debug.profileend()
	debug.profilebegin("Hud.gun")
	updateWeapon(now)
	if chargeFlight then chargeFlight.Step(now) end
	debug.profileend()
	debug.profilebegin("Hud.abilities")
	updateAbilities(now, gameNow)
	toasts.IsLessonUp = lessons.Step(now)
	toasts.StepReady(now)
	debug.profileend()
	debug.profilebegin("Hud.squad")
	updateSquad(now, dt)
	debug.profileend()
	debug.profilebegin("Hud.rest")
	updateLeave(now, dt)
	updateResults(now)
	updateOrder(dt)
	updateDown(now)
	debug.profileend()
	-- A prompted item breathes for as long as it asks, a full ultimate for as long as it waits, a paused rest's number
	-- for as long as it is held, a meteor crystal's beat for as long as one stands, a treasure's tag while it digs,
	-- and a player's bar while they are low.
	local isRestPaused = state.Phase() == "Resting" and state.IsRestPaused()
	if
		state.AskedItem() ~= ""
		or state.Ultimate.IsReady()
		or isRestPaused
		or isMeteorBeating
		or isDrillJammed
		or isCrusherArmed
		or isBoulderHunting
		or bossMemory.IsDigging
		or isAnyLow
	then
		state.Breath(now)
	end
end

local function rebuildSquad()
	local list = {}
	local own = squadMembers[LocalPlayer]
	if own then list[1] = own end
	for _, player in Players:GetPlayers() do
		local member = squadMembers[player]
		if member and player ~= LocalPlayer then list[#list + 1] = member end
	end

	state.Squad(table.freeze(list))
end

-- At the UI's rate (UiClock.HasStepped), with the time between its steps: every source the update writes lays out
-- its ScreenGui again, and the Gold slab's light, the boss bar and the event panels were written every frame of a
-- fight (performance/phone, round 13). Nothing it draws follows the world.
local function updateFrame()
	if not UiClock.HasStepped() then return end
	update(frameDt)
	frameDt = 0
end

-- Opens the purchase prompt for `productId`. Opened from the results, the server is told for as long as it is up: the
-- countdown to the lobby waits, so nobody is sent away in the middle of paying.
local function prompt(productId: number)
	if productId == 0 then return end
	if MatchController.Results then MatchController.SetBuying(true) end

	-- Told before the dialog opens: the server gives this run only what was asked for in it.
	NetworkMeta.Client.Shop.Asked.Fire(productId)
	MarketplaceService:PromptProductPurchase(LocalPlayer, productId)
end

local actions: Types.TActions = {
	VoteStart = MatchController.VoteStart,
	ToggleAutoSkip = function()
		MatchController.SetAutoSkip(not ProfileController.IsAutoSkip)
	end,
	ToggleView = CameraController.ToggleFirstPerson,
	UpgradeWeapon = WeaponRunController.Upgrade,
	UpgradeHealth = HealthController.Upgrade,
	CastAbility = AbilityController.Cast,
	CastCharge = AbilityController.CastCharge,
	Revive = function()
		-- The one the run is at: each revive it has had makes the next dearer (RunProductsCore.REVIVES).
		prompt(MatchController.ReviveProductId)
	end,
	Spectate = DownedController.Spectate,
	QuickRevive = function()
		-- Read here, not kept in a local: the main chunk is at Luau's 200-local limit.
		Network.Client.Characters.Revive.Fire()
	end,
	BuyProduct = prompt,
	CloseSquad = function()
		if squadIcon then squadIcon:deselect() end
	end,
	InviteFriend = function()
		stamp(state.InvitedAt, UiClock.Now())
		local options = Instance.new("ExperienceInviteOptions")
		options.LaunchData = InvitesCore.MatchLaunchData(game.JobId)
		options.PromptMessage = "Bring a friend into this run"
		local ok, err = pcall(SocialService.PromptGameInvite, SocialService, LocalPlayer, options)
		if not ok then warn("[HudController] PromptGameInvite failed:", err) end
	end,
	HoldLeave = function(isHeld: boolean)
		local now = UiClock.Now()
		if now - state.Leave.SentAt() < Tune.LEAVE_WAIT_SECONDS then return end
		if isHeld then
			leaveHeldAt = now
			leaveTicks = 0
			return
		end
		if not leaveHeldAt then return end
		leaveHeldAt = nil
		stamp(state.Leave.TappedAt, now)
	end,
	DropRelic = RelicsController.Drop,
	PlayAgain = MatchController.VotePlayAgain,
	LeaveToLobby = MatchController.LeaveToLobby,
	WatchAd = MatchController.WatchAd,
	DoubleGems = function()
		local run = MatchController.Results
		if run then prompt(run.DoubleProductId) end
	end,
}

-- Open, the squad screen hands the mouse back, as the settings screen does: the plain pointer, to click with.
local function setSquadOpen(isOpen: boolean)
	state.IsSquadOpen(isOpen)
	stamp(state.SquadToggledAt, UiClock.Now())
	if isOpen then relicCards.Wake(UiClock.Now()) end
	CameraController.SetMouseFreed("Squad", isOpen)
	EventPanels.HudLine.IsSquadUp = isOpen
end

-- A top bar press keeps Now ticking until it has come back.
local function holdMotion(settledAt: number)
	stir(settledAt)
end

-- The icons step aside while a cutscene hides every screen's UI.
local function isUiShown(): boolean
	return not UiFade.IsHidden()
end

-- The top bar's icons: SQUAD on the left with Roblox's own buttons, Settings in the right corner. Codes are the lobby's
-- alone.
local function createTopbarIcons()
	squadIcon = TopbarPlus.new()
	squadIcon
		:setName("Squad")
		:setImage(Icons.Pictures[EIcons.Squad].Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", Icons.Pictures[EIcons.Squad].Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setLabel("SQUAD")
		:setTextFont(Theme.Font.Display.Family, Enum.FontWeight.Heavy)
		:bindEvent("selected", function()
			setSquadOpen(true)
		end)
		:bindEvent("deselected", function()
			setSquadOpen(false)
		end)

	Topbar.Dress(squadIcon, {
		IsSelected = state.IsSquadOpen,
		Now = state.Now,
		OnPress = holdMotion,
		IsShown = isUiShown,
	})

	settingsIcon = TopbarPlus.new()
	settingsIcon
		:setName("Settings")
		:setImage(Icons.Pictures[EIcons.Gear].Image)
		:modifyTheme({ "IconImage", "ImageRectOffset", Icons.Pictures[EIcons.Gear].Offset })
		:modifyTheme({ "IconImage", "ImageRectSize", Icons.PICTURE_CELL_SIZE })
		:setCaption("Settings")
		:align("Right")
		:bindEvent("selected", SettingsController.Open)
		:bindEvent("deselected", SettingsController.Close)

	Topbar.Dress(settingsIcon, {
		IsSelected = SettingsController.IsOpen,
		Now = state.Now,
		OnPress = holdMotion,
		IsShown = isUiShown,
	})
end

-- The pad's cursor Select brought onto the HUD: whether it is still up, and what lets it go (B does too).
local padCursor = {
	IsUp = function(): boolean
		return false
	end,
	Release = function() end,
}

function padCursor.Push(target: any)
	padCursor.Release, padCursor.IsUp = GamepadController.PushCursor(target)
end

-- Select. With nothing up, the pad's selection comes onto SQUAD on the top bar, from where the d-pad reaches every
-- button on the HUD, a second Select hops to Settings and B lets go; while an item asks to be bought (HEAL ALL or
-- NUKE ALL, up only then) it goes straight to that, and a second Select on from it to the top bar. With the
-- squad screen up it swaps to the settings screen, and back.
local function onSelect()
	local squad, settings = squadIcon, settingsIcon
	if not squad or not settings then return end
	if state.IsSquadOpen() then
		squad:deselect()
		settings:select()
		return
	end
	if SettingsController.IsOpen() then
		settings:deselect()
		squad:select()
		return
	end

	local asked = state.AskedItem()
	local card = if asked == "Nuke" then "NukeAll" else "HealAll"
	local item = if asked ~= "" then GamepadController.FirstIn("HudItems", { card })() else nil
	if item and not padCursor.IsUp() then
		padCursor.Push(item)
		return
	end
	if item and GuiService.SelectedObject ~= item and GuiService.SelectedObject ~= squad:getInstance("ClickRegion") then
		GamepadController.SetFocus(item)
		return
	end

	local squadButton = squad:getInstance("ClickRegion")
	if padCursor.IsUp() then
		local settingsButton = settings:getInstance("ClickRegion")
		GamepadController.SetFocus(if GuiService.SelectedObject == squadButton then settingsButton else squadButton)
		return
	end
	padCursor.Push(squadButton)
end

-- A HUD window, by name, under its layer: what the pad's selection is kept inside while it is up.
local function padWindow(layer: string, name: string): () -> GuiObject?
	return function(): GuiObject?
		local gui = LocalPlayer.PlayerGui:FindFirstChild(layer)
		local window = if gui then gui:FindFirstChild(name, true) else nil
		return if window and window:IsA("GuiObject") then window else nil
	end
end

-- Puts the banner up: `name` used the item `kind` ("Nuke" or "Heal") or came in ("Joined"), or a treasure body's
-- moment ("GoldOn", "GemDown", ...: `name` is the body's); `count` is the bodies a nuke kills or the loot paid. It lands
-- `after` seconds from now (none: at once).
local function announce(kind: string, name: string, count: number, after: number?, second: number?)
	local now = UiClock.Now()
	local at = now + (after or 0)
	stir(at + Announce.SECONDS)
	vide.batch(function()
		state.Announce.Kind(kind)
		state.Announce.Name(name)
		state.Announce.Count(count)
		state.Announce.Second(second or 0)
		state.Announce.At(at)
		state.Announce.LeftAt(-math.huge)
		state.Announce.FromBar(false)
		state.Now(now)
	end)
end

-- An event's opening banner: read for Tune.EVENT_READ, then it flies into the event's bar as the bar comes on (updateBoss).
local function announceEvent(kind: string, name: string)
	eventBarAt = UiClock.Now() + Tune.EVENT_READ
	eventBanner = kind
	announce(kind, name, 0)
end

-- An event's closing banner: born out of its bar when the bar is up (the bar holds its fall's word, then flies down
-- into it), else put up at once.
local function announceEventEnd(kind: string, name: string, count: number)
	eventBanner = ""
	if bossMemory.DataId == 0 then
		announce(kind, name, count)
		return
	end
	local now = UiClock.Now()
	vide.batch(function()
		stir(Announce.FromBar(state, kind, name, count, now) + Announce.SECONDS)
		state.Now(now)
	end)
end

-- The Tool the character holds, for where a bought gun flies.
local function watchHeldTool(character: Model)
	local function refresh()
		if LocalPlayer.Character ~= character then return end
		heldTool = character:FindFirstChildOfClass("Tool")
	end
	local function onChild(child: Instance)
		if child:IsA("Tool") then refresh() end
	end

	refresh()
	character.ChildAdded:Connect(onChild)
	character.ChildRemoved:Connect(onChild)
end

MatchController.OnNukedAll:Connect(function(buyer: Player, _, bodies: number)
	announce("Nuke", buyer.DisplayName, bodies)
end)

MarketplaceService.PromptProductPurchaseFinished:Connect(function()
	MatchController.SetBuying(false)
end)

-- A order finished: its card waits its turn (updateOrder).
-- What everybody has taken this run (the pod's picks, the stall's cards), as cards after their relics: each upgrade's
-- rarest card's colour, its cards' count, and its tip what they add up to now.
NetworkMeta.Server.Held.Upgrades.On(function(player: Player, list: { any })
	local wanted = {}
	if player == LocalPlayer then table.clear(relicCards.Levels) end
	for _, held in list do
		if player == LocalPlayer then relicCards.Levels[held.Id] = held.Level end
		local data = DataCore.Upgrades.ById[held.Id] :: TData.TUpgrade?
		if not data then continue end
		local look = Theme.RaritiesByNumber[held.Rarity] or Theme.Rarities.Common
		table.insert(wanted, {
			Look = { Name = data.Name, Icon = data.Icon, Rarity = held.Rarity },
			Info = {
				Title = string.upper(data.Name),
				Tag = look.Text,
				Accent = look.Accent,
				IsInk = look.IsInk,
				Line = (string.gsub(
					Translate.T(data.Description),
					"{n}",
					tostring(math.floor(held.Sum * data.PercentScale + 0.5))
				)),
				Foot = Translate.F("LEVEL {level} OF {most}", { level = held.Level, most = data.MaxLevel }),
			},
			Copies = held.Level,
		})
	end
	relicCards.Held(player, "Upgrades", wanted)
end)

-- Everybody's one-use abilities on their hotbars, as cards after their upgrades, in their class's colour.
NetworkMeta.Server.Held.Charges.On(function(player: Player, list: { any })
	local wanted = {}
	for _, held in list do
		local ability = DataCore.Abilities.ById[held.Id] :: TData.TAbility?
		if not ability then continue end
		local owner = AbilitiesCore.OwnerOf(ability)
		local look = if owner then Theme.Rarities[owner.Rarity] else nil
		-- Its class's rarity as a number (the card's colour), Rare without one.
		local rarity = 3
		for number, entry in Theme.RaritiesByNumber do
			if entry == look then rarity = number :: number end
		end
		table.insert(wanted, {
			Look = { Name = ability.Name, Icon = ability.Icon, Rarity = rarity },
			Info = {
				Title = string.upper(ability.Name),
				Tag = "ONE USE",
				Accent = if look then look.Accent else Theme.Palette.Violet,
				IsInk = if look then look.IsInk else false,
				Line = Translate.T(ability.Description or ""),
				Foot = Translate.F("STACK x{copies}", { copies = held.Count }),
			},
			Copies = held.Count,
		})
	end
	relicCards.Held(player, "Charges", wanted)
end)

NetworkMeta.Server.BlackMarket.Stocked.On(function(gunId: number)
	toasts.MarketHeld = gunId
end)

NetworkMeta.Server.Orders.Completed.On(function(board: number, orderId: number)
	table.insert(orderQueue, { board, orderId })
end)

-- An achievement finished: its card waits its turn among the orders'.
NetworkMeta.Server.Achievements.Completed.On(function(achievementId: number)
	table.insert(orderQueue, { OrderToast.ACHIEVEMENT, achievementId })
end)

-- A difficulty opened: its card comes after the achievements of the same kill, which the server tells a little later.
NetworkMeta.Server.Achievements.DifficultyOpened.On(function(difficultyIndex: number)
	toasts.DifficultyHeld = difficultyIndex
	toasts.DifficultyAt = os.clock() + OrderToast.DIFFICULTY_WAIT
end)

-- A treasure body: on, down with this player's share counted up (none if they never hit it), or gone into the floor (a run ending says nothing).
EventsController.Treasure.OnStarted:Connect(function(enemyData: TData.TEnemy)
	isTotemNewest = false
	local treasure = enemyData.Treasure
	if not treasure then return end
	announceEvent(if treasure.Currency == "Gems" then "GemOn" else "GoldOn", treasure.Title)
end)

EventsController.Treasure.OnEnded:Connect(function(enemyData: TData.TEnemy, outcome: number, amount: number)
	local treasure = enemyData.Treasure
	if not treasure then return end
	local prefix = if treasure.Currency == "Gems" then "Gem" else "Gold"
	if outcome == EventsController.Treasure.EOutcome.Killed then
		announceEventEnd(if amount > 0 then prefix .. "Down" else prefix .. "None", treasure.Title, amount)
	elseif outcome == EventsController.Treasure.EOutcome.DugOut then
		announceEventEnd(prefix .. "Away", treasure.Title, 0)
	end
end)

-- The Cursed Totem: falling (its banner under the bar it will take), broken, or sunk (a run ending says nothing).
EventsController.Totem.OnFalling:Connect(function()
	isTotemNewest = true
	announceEvent("TotemOn", Translate.Mark("CURSED TOTEM!"))
end)

EventsController.Totem.OnEnded:Connect(function(outcome: number, paid: number)
	if outcome == EventsController.Totem.EOutcome.Broken then
		announceEventEnd(if paid > 0 then "TotemDown" else "TotemNone", Translate.Mark("CURSED TOTEM"), paid)
	elseif outcome == EventsController.Totem.EOutcome.Sank then
		announceEventEnd("TotemGone", "CURSED TOTEM", 0)
	end
end)

-- The treasure hunt: its panel lands (it is its own announcement) and stays; over, it stamps how it went and leaves,
-- and the closing banner lands in its place (this player's Gold and Gems from its chests counted up, or nothing for a
-- player who dug none). A run ending takes it away at once.
EventsController.Hunt.OnStarted:Connect(function()
	local now = UiClock.Now()
	local hunt = EventsController.Hunt.Bar
	local panel = state.Hunt
	stir(now + EventPanels.Hunt.MOTION_SECONDS)
	vide.batch(function()
		panel.At(now)
		panel.EndedAt(-math.huge)
		panel.Outcome(-1)
		panel.Chests(hunt.Chests)
		panel.Found(hunt.Found)
		panel.FoundAt(-math.huge)
		panel.Left(math.max(hunt.Mounds - hunt.Dug, 0))
		panel.DugAt(-math.huge)
		panel.Seconds(math.max(0, math.ceil(hunt.EndsAt - TimeCore.GameClock)))
		panel.TickAt(-math.huge)
		state.Now(now)
	end)
end)

EventsController.Hunt.OnEnded:Connect(function(outcome: number, gold: number, gems: number)
	local now = UiClock.Now()
	local panel = state.Hunt
	local isGone = outcome == EventsController.Hunt.EOutcome.Gone
	stir(now + EventPanels.Hunt.LEAVE_SECONDS)
	vide.batch(function()
		panel.Outcome(outcome)
		panel.EndedAt(if isGone then now - EventPanels.Hunt.LEAVE_SECONDS else now)
		state.Now(now)
	end)
	if isGone then return end
	local kind = if gold + gems > 0
		then "HuntDone"
		elseif outcome == EventsController.Hunt.EOutcome.AllFound then "HuntNone"
		else "HuntGone"
	announce(kind, Translate.Mark("TREASURE HUNT"), gold, EventPanels.Hunt.LEAVE_SECONDS, gems)
end)

-- The meteor shower: its panel lands (it is its own announcement) and stays; over, it stamps how it went and leaves,
-- and the closing banner lands in its place (this player's Gold and Gems from its crystals counted up, or nothing for
-- a player who mined none). A run ending takes it away at once.
EventsController.Meteor.OnStarted:Connect(function()
	local now = UiClock.Now()
	local shower = EventsController.Meteor.Bar
	local panel = state.Meteor
	stir(now + EventPanels.Meteor.MOTION_SECONDS)
	vide.batch(function()
		panel.At(now)
		panel.EndedAt(-math.huge)
		panel.Outcome(-1)
		panel.IsRain(shower.IsRain)
		panel.Meteors(shower.Meteors)
		panel.Landed(shower.Landed)
		panel.LandedAt(-math.huge)
		panel.MinedAt(-math.huge)
		panel.LostAt(-math.huge)
		panel.Gold(shower.OwnGold)
		panel.GoldFrom(shower.OwnGold)
		panel.GoldAt(-math.huge)
		panel.Crystals(math.min(#shower.Slots, EventPanels.Meteor.SLOTS))
		-- What a player who came in on it missed is shown as it stands, with no gesture.
		for index, place in panel.Slots do
			local seen = shower.Slots[index]
			place.State(if seen then seen.State else EventsController.Meteor.ESlot.Sky)
			place.At(-math.huge)
			place.Stage(if seen then seen.Stage else 0)
			place.StepAt(-math.huge)
			place.Fuse(if seen then seen.Fuse else 1)
		end
		state.Now(now)
	end)
end)

EventsController.Meteor.OnEnded:Connect(function(outcome: number, gold: number, gems: number)
	local now = UiClock.Now()
	local panel = state.Meteor
	local isGone = outcome == EventsController.Meteor.EOutcome.Gone
	stir(now + EventPanels.Meteor.LEAVE_SECONDS)
	-- Its last crystal mined out comes in the same frame as its end: shown before the panel stamps how it went.
	if not isGone then syncMeteor(now) end
	vide.batch(function()
		panel.Outcome(outcome)
		panel.EndedAt(if isGone then now - EventPanels.Meteor.LEAVE_SECONDS else now)
		state.Now(now)
	end)
	if isGone then return end
	local isRain = panel.IsRain()
	local isPaid = gold + gems > 0
	announce(
		if isRain then if isPaid then "RainDone" else "RainNone" else if isPaid then "MeteorDone" else "MeteorNone",
		if isRain then Translate.Mark("CRYSTAL RAIN") else Translate.Mark("METEOR SHOWER"),
		gold,
		EventPanels.Meteor.LEAVE_SECONDS,
		gems
	)
end)

-- The Gem Drill: its panel lands as it falls (it is its own announcement) and stays; over, it stamps how it went and
-- leaves, and the closing banner lands in its place (this player's Gold and Gems from its veins counted up). A run ending takes
-- it away at once.
EventsController.Drill.OnStarted:Connect(function()
	local now = UiClock.Now()
	local seen = EventsController.Drill.Bar
	local panel = state.Drill
	stir(now + EventPanels.Drill.MOTION_SECONDS)
	vide.batch(function()
		panel.At(now)
		panel.EndedAt(-math.huge)
		panel.Outcome(-1)
		panel.Depth(0)
		BarJuice.Step(drillChase, seen.Health, 1, 0, now, true)
		BarJuice.Write(panel.Bar, drillChase, 0, seen.Health, now)
		panel.IsJammed(false)
		panel.IsRushed(false)
		panel.Struck(seen.Struck)
		panel.StruckAt(-math.huge)
		panel.Gems(seen.OwnGems)
		panel.GemsFrom(seen.OwnGems)
		panel.GemsAt(-math.huge)
		panel.Gold(seen.OwnGold)
		panel.GoldFrom(seen.OwnGold)
		panel.GoldAt(-math.huge)
		state.Now(now)
	end)
end)

EventsController.Drill.OnEnded:Connect(function(outcome: number, gold: number, gems: number)
	local now = UiClock.Now()
	local panel = state.Drill
	local EOutcome = EventsController.Drill.EOutcome
	local isGone = outcome == EOutcome.Gone
	stir(now + EventPanels.Drill.LEAVE_SECONDS)
	-- Its jackpot comes in the same frame as its end: shown before the panel stamps how it went.
	if not isGone then syncDrill(now, 0, true) end
	vide.batch(function()
		panel.Outcome(outcome)
		panel.IsJammed(false)
		panel.IsRushed(false)
		panel.EndedAt(if isGone then now - EventPanels.Drill.LEAVE_SECONDS else now)
		-- Its bar over it goes, its last blow seen first; at once if the run ended under it.
		if panel.HealthShownAt() > panel.HealthHiddenAt() then
			panel.HealthHiddenAt(if isGone then now - Overhead.LEAVE_SECONDS else now)
		end
		state.Now(now)
	end)
	if isGone then return end
	local kind = if outcome == EOutcome.Done
		then "DrillDone"
		elseif outcome == EOutcome.Recalled then "DrillGone"
		elseif gold + gems > 0 then "DrillBroken"
		else "DrillNone"
	announce(kind, Translate.Mark("GEM DRILL"), gold, EventPanels.Drill.LEAVE_SECONDS, gems)
end)

-- The Boulder Run: its panel lands as it starts heaving up (it is its own announcement) and stays; over, it stamps how
-- it went and leaves, and the closing banner lands in its place (this player's Gold and Gems from its burst counted
-- up). A run
-- ending takes it away at once.
EventsController.Boulder.OnStarted:Connect(function()
	local now = UiClock.Now()
	local seen = EventsController.Boulder.Bar
	local panel = state.Boulder
	stir(now + EventPanels.Boulder.MOTION_SECONDS)
	vide.batch(function()
		panel.At(now)
		panel.EndedAt(-math.huge)
		panel.Outcome(-1)
		panel.IsHunted(false)
		panel.Steps(seen.Steps)
		panel.GrewAt(-math.huge)
		panel.Kills(seen.Kills)
		panel.KillsFrom(seen.Kills)
		panel.KillsAt(-math.huge)
		EventPanels.Boulder.Sync(state, seen, now, false, stamp, stir)
		state.Now(now)
	end)
end)

EventsController.Boulder.OnEnded:Connect(function(outcome: number, gold: number, gems: number)
	local now = UiClock.Now()
	local panel = state.Boulder
	local EOutcome = EventsController.Boulder.EOutcome
	local isGone = outcome == EOutcome.Gone
	stir(now + EventPanels.Boulder.LEAVE_SECONDS)
	if not isGone then EventPanels.Boulder.Sync(state, EventsController.Boulder.Bar, now, true, stamp, stir) end
	vide.batch(function()
		panel.Outcome(outcome)
		panel.IsHunted(false)
		panel.EndedAt(if isGone then now - EventPanels.Boulder.LEAVE_SECONDS else now)
		state.Now(now)
	end)
	if isGone then return end
	local kind = if outcome == EOutcome.Burst then "BoulderBurst" else "BoulderCrumbled"
	announce(kind, Translate.Mark("BOULDER RUN"), gold, EventPanels.Boulder.LEAVE_SECONDS, gems)
end)

-- The Hot Potato: its panel lands as the bomb is let go (it is its own announcement) and stays; over, it stamps how it
-- went and leaves, and the closing banner lands in its place (its holder's SACRIFICE with their Gold and Gems counted
-- up, the blast's kills and Gold for the rest). A run ending takes it away at once.
EventsController.Potato.OnStarted:Connect(function()
	local now = UiClock.Now()
	local seen = EventsController.Potato.Bar
	local panel = state.Potato
	stir(now + EventPanels.Potato.MOTION_SECONDS)
	vide.batch(function()
		panel.At(now)
		panel.EndedAt(-math.huge)
		panel.Outcome(-1)
		panel.Passes(seen.Passes)
		panel.PassedAt(-math.huge)
		panel.BeepAt(-math.huge)
		panel.Kills(0)
		panel.KillsFrom(0)
		panel.KillsAt(-math.huge)
		EventPanels.Potato.Sync(state, seen, now, false, stamp, stir)
		state.Now(now)
	end)
end)

EventsController.Potato.OnEnded:Connect(function(outcome: number)
	local now = UiClock.Now()
	local panel = state.Potato
	local seen = EventsController.Potato.Bar
	local EOutcome = EventsController.Potato.EOutcome
	local isGone = outcome == EOutcome.Gone
	stir(now + EventPanels.Potato.LEAVE_SECONDS)
	-- Its blast's kills come in the same frame as its end: shown before the panel stamps how it went.
	if not isGone then EventPanels.Potato.Sync(state, seen, now, true, stamp, stir) end
	vide.batch(function()
		panel.Outcome(outcome)
		panel.EndedAt(if isGone then now - EventPanels.Potato.LEAVE_SECONDS else now)
		panel.Bomb(nil)
		state.Now(now)
	end)
	if isGone then return end
	local isSacrifice = outcome == EOutcome.Blew and seen.IsSelfHolder
	local kind = if outcome == EOutcome.Defused
		then "PotatoDefused"
		elseif isSacrifice then "PotatoSacrifice"
		elseif outcome == EOutcome.Spared then "PotatoSpared"
		else "PotatoBoom"
	local count, second = 0, 0
	if isSacrifice then
		count, second = seen.OwnGold, seen.OwnGems
	elseif outcome ~= EOutcome.Defused then
		count, second = seen.Kills, seen.OwnGold
	end
	announce(kind, Translate.Mark("HOT POTATO"), count, EventPanels.Potato.LEAVE_SECONDS, second)
end)

-- The Crusher: its panel lands as it falls (it is its own announcement) and stays; over, it stamps how it went and
-- leaves, and the closing banner lands in its place (this player's Gold and Gems from its slams counted up). A run ending
-- takes it away at once.
EventsController.Crusher.OnStarted:Connect(function()
	local now = UiClock.Now()
	stir(now + EventPanels.Crusher.MOTION_SECONDS)
	vide.batch(function()
		EventPanels.Crusher.Started(state, EventsController.Crusher.Bar, now)
		EventPanels.Crusher.Sync(state, EventsController.Crusher.Bar, now, false, stamp)
		state.Now(now)
	end)
end)

EventsController.Crusher.OnEnded:Connect(function(outcome: number, gold: number, gems: number)
	local now = UiClock.Now()
	stir(now + EventPanels.Crusher.LEAVE_SECONDS)
	local kind, count
	vide.batch(function()
		-- Its last slam's pay comes in the same frame as its end: shown before the panel stamps how it went.
		EventPanels.Crusher.Sync(state, EventsController.Crusher.Bar, now, true, stamp)
		kind, count = EventPanels.Crusher.Ended(state, outcome, gold, gems, now)
		state.Now(now)
	end)
	if kind then announce(kind, Translate.Mark("CRUSHER"), count, EventPanels.Crusher.LEAVE_SECONDS, gems) end
end)

-- The run's mission: said as it starts and as it is done; its plate opens on a stage's two bars as it comes (a pair of
-- crystals, the drill), under a banner that says what it asks, and closes once it is done.
MissionsController.OnBegun:Connect(function()
	local data = MissionsController.DataOf()
	-- One with no words of its own yet says the crystals'.
	local own = if data then `Mission{data.Name}On` else "MissionOn"
	announce(if EventKinds[own] then own else "MissionOn", Translate.Mark("MISSION"), 0)
end)

MissionsController.OnDone:Connect(function()
	local data = MissionsController.DataOf()
	-- The pods come after a boss alone (MissionsService): now when his fall is what did it (the T-Rex) or has just come, else
	-- with the next one's.
	local ending = if MatchController.IsRestOwed then "Done" else "BossNext"
	local own = if data then `Mission{data.Name}{ending}` else `Mission{ending}`
	announce(
		if EventKinds[own] then own else `Mission{ending}`,
		Translate.Mark("MISSION DONE"),
		0,
		EventPanels.Mission.LEAVE_SECONDS
	)
end)

-- Rescue Bravo's four are whole again: slammed down on the blast of Kane and Doc's palms.
MissionsController.OnReunited:Connect(function()
	announce("Bravo", "SQUAD BRAVO", 0)
end)

MissionsController.OnStageStarted:Connect(function(stage)
	local now = UiClock.Now()
	stir(now + EventPanels.Mission.MOTION_SECONDS)
	vide.batch(function()
		EventPanels.Mission.Started(state, stage, now)
		state.Now(now)
	end)
	local goal = EventPanels.Mission.GoalKind(stage)
	if goal then announce(goal, Translate.Mark("GOAL"), 0) end
end)

MissionsController.OnStageEnded:Connect(function(stage, isDone: boolean)
	local now = UiClock.Now()
	stir(now + EventPanels.Mission.CLOSE_SECONDS)
	vide.batch(function()
		EventPanels.Mission.Sync(state, MissionsController.Goal(), stage, now, 0, true, stamp, stir)
		EventPanels.Mission.Ended(state, isDone, now)
		state.Now(now)
	end)
	local cracked = EventPanels.Mission.CrackedName(stage)
	if isDone and cracked then announce("TRexCracked", cracked, 0) end
end)

-- The Crystal Siege: its panel lands as it falls (it is its own announcement) and stays; over, it stamps how it went
-- and leaves, and the closing banner lands in its place (this player's Gold and Gems from their prize counted up). A
-- run ending
-- takes it away at once.
EventsController.Siege.OnStarted:Connect(function()
	local now = UiClock.Now()
	stir(now + EventPanels.Siege.MOTION_SECONDS)
	vide.batch(function()
		EventPanels.Siege.Started(state, EventsController.Siege.Bar, now)
		state.Now(now)
	end)
end)

EventsController.Siege.OnEnded:Connect(function(outcome: number, _, gold: number, gems: number)
	local now = UiClock.Now()
	stir(now + EventPanels.Siege.LEAVE_SECONDS)
	local kind, count
	vide.batch(function()
		EventPanels.Siege.Sync(state, EventsController.Siege.Bar, now, 0, true, stamp, stir)
		kind, count = EventPanels.Siege.Ended(state, outcome, gold, now)
		state.Now(now)
	end)
	if kind then announce(kind, Translate.Mark("CRYSTAL SIEGE"), count, EventPanels.Siege.LEAVE_SECONDS, gems) end
end)

MatchController.OnHealedAll:Connect(function(buyer: Player)
	announce("Heal", buyer.DisplayName, 0)
end)

-- Once a revive, as the first body's blast lets the match go.
MatchController.OnReviveBlast:Connect(function(player: Player, _, isFirst: boolean)
	local buyer = MatchController.ReviveBuyer
	if isFirst and buyer then
		announce("Revive", buyer.DisplayName, 0)
	elseif not isFirst and not MatchController.IsReviveBuild() then
		-- Nobody bought it: new players' free one (NewcomerCore), told of once for all the squad's blasts.
		local now = UiClock.Now()
		if now < toasts.FreeReviveAt + Announce.SECONDS then return end
		toasts.FreeReviveAt = now
		local isAlone = #Players:GetPlayers() == 1
		announce("FreeRevive", if isAlone then player.DisplayName else Translate.Mark("YOUR SQUAD"), 0)
	end
end)

-- The local player's own pack: its stamp goes up over the money plate, in the handler so it is on the frame the
-- coins leave him.
MatchController.OnGoldBought:Connect(function(buyer: Player, amount: number)
	if buyer ~= LocalPlayer then return end
	local now = UiClock.Now()
	walletStir(now + Gold.PACK_SECONDS)
	vide.batch(function()
		state.GoldPack.Amount(amount)
		state.GoldPack.At(now)
		state.Wallet.Clock(now)
	end)
end)

-- The local player is in the trader robot's sell corner at the rest of wave `round` (nil: out of it): the squad
-- screen's relic tips read SELL and their price, and a press calls `press` with the relic. With `isOpening`, the squad
-- screen opens (stepping into the shredder's ring with relics); leaving the corner shuts it again if the corner
-- opened it.
function HudController.SetSellCorner(round: number?, press: ((relicId: number) -> ())?, isOpening: boolean?)
	state.Sell.Round(round or 0)
	if press then state.Sell.Press = press end
	if isOpening and squadIcon and not state.IsSquadOpen() then
		squadIcon:select()
		state.Sell.HasOpened = true
	elseif not round then
		if state.Sell.HasOpened and squadIcon and state.IsSquadOpen() then squadIcon:deselect() end
		state.Sell.HasOpened = false
	end
end

-- How many cards of upgrade `upgradeId` this player has taken this run (its level, of its MaxLevel).
function HudController.UpgradeLevel(upgradeId: number): number
	return relicCards.Levels[upgradeId] or 0
end

-- A buy refused for want of Gold outside the HUD's own cards (the trader robot's stall): the counter shakes and the
-- Gold packs beckon, as for the HUD's own.
function HudController.DenyGold()
	goldDeniedAt = UiClock.Now()
end

-- An upgrade or a one-use ability bought at the stall, on its way to this player: the toast tells of it as it lands,
-- `delay` seconds from now. `info` is what its tip said, `look` its Name, Icon and Rarity (an ERarities number).
function HudController.ToastBought(
	kind: "Upgrade" | "Ability",
	look: { Name: string, Icon: string, Rarity: number },
	info: Types.TTipInfo,
	delay: number
)
	relicCards.Bought(kind, look, info, delay)
end

HudController.OnPlayerConnected = function(player: Player)
	squadMembers[player] = {
		Name = player.DisplayName,
		UserId = player.UserId,
		IsSelf = player == LocalPlayer,
		-- Everybody's class until the server says otherwise (a local of its own would pass the chunk's 200).
		ClassName = source(AbilitiesCore.ClassOf(nil).Name),
		Kills = source(0),
		Deaths = source(0),
		Cash = source(0),
		KilledAt = source(-math.huge),
		DiedAt = source(-math.huge),
		JoinedAt = source(-math.huge),
		Relics = source(table.freeze({}) :: { Types.TRelicSlot }),
		BoostUntil = source(0),
	}
	relicCards.Order(player)
	rebuildSquad()

	-- Somebody new in a run already going: their row deals in, and the squad hears it.
	if presentAtStart[player] or not MatchController.IsRunning then return end
	local now = UiClock.Now()
	stamp(squadMembers[player].JoinedAt, now)
	announce("Joined", player.DisplayName, 0)
end :: TPlayerEvents.OnPlayerConnected

HudController.OnPlayerDisconnected = function(player: Player)
	if not squadMembers[player] then return end
	Teammates.Drop(state.Mates, player)
	squadMembers[player] = nil
	squadCash[player] = nil
	relicCards.ByPlayer[player] = nil
	relicCards.Upgrades[player] = nil
	relicCards.Charges[player] = nil
	presentAtStart[player] = nil
	rebuildSquad()
end :: TPlayerEvents.OnPlayerDisconnected

-- The results draw the avatar, arms folded, alone: the equipment may not have arrived yet. Copied once its clothes and
-- hats are on, from the first body only: the avatar never changes in a match, and a revived body comes in hidden on
-- this client until it is built out of its bricks (reviveFx), so a copy of it would draw nothing. Yields.
local function copyAvatar(character: Model)
	if state.Results.Avatar() then return end
	if not LocalPlayer:HasAppearanceLoaded() then LocalPlayer.CharacterAppearanceLoaded:Wait() end
	if LocalPlayer.Character ~= character then return end
	local folded = copyCharacter(character)
	if not folded then return end
	equipmentPieces.Strip(folded)
	AvatarPose.Apply(folded, AvatarPose.CROSSED)
	state.Results.Avatar(folded)
end

-- A squadmate's body takes a bar over its head, in the place of Roblox's own name and health over it.
HudController.OnCharacterAdded = function(character: TCharacter.TCharacter)
	local player = Players:GetPlayerFromCharacter(character)
	if not player or player == LocalPlayer then return end
	character.Humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	character.Humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff

	Teammates.Add(state.Mates, player, character, character.Head)
end :: TCharacterEvents.OnCharacterAdded

HudController.OnCharacterRemoving = function(character: TCharacter.TCharacter)
	Teammates.Drop(state.Mates, character)
end :: TCharacterEvents.OnCharacterRemoving

HudController.OnSelfCharacterAdded = function(character: TCharacter.TCharacter)
	state.Head(character.Head)
	selfHumanoid = character.Humanoid
	watchHeldTool(character)
	task.spawn(copyAvatar, character)
end :: TCharacterEvents.OnCharacterAdded

HudController.OnSelfCharacterRemoving = function()
	state.Head(nil)
	selfHumanoid = nil
	heldTool = nil
end :: TCharacterEvents.OnCharacterRemoving

-- One of the HUD's ScreenGuis, drawn while `isUp` says (isHudUp unless given). Any write in a ScreenGui lays out every
-- visible element in it again (performance/runui-2026-11-09), so the HUD is split by how often each piece is written
-- (OnStart). DisplayOrder paints the calm pieces, then the live ones (ZIndex 1 among themselves but a prompted item's
-- 3, Down over the wave), then the flights, banners and screens over everything. The wave and the items now paint over
-- the calm pieces instead of under them; they do not overlap them (rur diffs of Hud.story, 62 of 62 identical).
local function hudRoot(
	name: string,
	displayOrder: number,
	pieces: { any },
	unscaled: { any }?,
	isUp: (() -> boolean)?,
	isKept: boolean?
): ScreenGui
	return create("ScreenGui")({
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = displayOrder,
		Enabled = isUp or isHudUp,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		(if isKept then UiFade.GroupKept else UiFade.Group)({
			-- Scaled from a 1080-tall design: the root is sized 1 / scale so that after its UIScale it fills the screen.
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					local scale = state.Scale()
					return UDim2.fromScale(1 / scale, 1 / scale)
				end,
				create("UIScale")({ Scale = state.Scale }),
				pieces,
			}),
			-- Pieces measured in screen px (GemPayout's layers), beside the scaled root.
			unscaled,
		}),
	})
end

HudController.OnStart = function()
	EquipmentDropController.CardAt = function(itemId: number): Vector2?
		return BossBar.CardAt(state.Boss, itemId)
	end
	-- Required here: the main chunk is at Luau's 200 locals.
	require(script.Parent.Parent.Utils.hudAhead).Start()
	local Conch = require(ReplicatedStorage.Packages.conch)
	Conch.register("lessons", {
		permissions = {},
		description = "The HUD of a player's first run, from now: GOOBER tells of a gun not bought; `lessons off` ends it",
		arguments = function()
			return Conch.args.optional(Conch.args.literal("off"))
		end,
		callback = function(off: string?)
			if off then
				lessons.End()
			else
				lessons.Begin(UiClock.Now())
			end
		end,
	})
	-- The HUD's own bar replaces the platform's, which would show the same number twice.
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	DebugInfoController.Track("ENEMIES", function(): number
		return EnemiesController.Count
	end)
	DebugInfoController.Track("COINS", CoinsController.InAir)
	DebugInfoController.SetClear(Shop.CORNER)

	-- Required here: the main chunk is at Luau's 200 locals.
	local GraphicsQualityController =
		require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
	local function tellGold()
		Gold.SetLow(GraphicsQualityController.Tier() == GraphicsQualityController.LOW)
	end
	GraphicsQualityController.OnChanged:Connect(tellGold)
	tellGold()

	createTopbarIcons()
	update(0)
	-- Studio says no, but draws the squad screen's INVITE as a live server does.
	task.spawn(function()
		local ok, canInvite = pcall(SocialService.CanSendGameInviteAsync, SocialService, LocalPlayer)
		canSendInvites = RunService:IsStudio() or (ok and canInvite == true)
	end)

	-- The pad (GamepadController): Select's cursor, and the windows that take the selection.
	-- Required here: the main chunk is at Luau's 200 locals.
	local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
	local luckyDap = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.luckyDap)
	local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
	KeybindsController.Bind(EKeybinds.AutoSkip, function(isDown: boolean, input: InputObject)
		-- Never under a scene: with its switch out of sight, a press meant for the wheel turned it on unseen.
		if isUiShown() and EmotesController.Wheel.Acts(isDown, input) then actions.ToggleAutoSkip() end
	end)
	-- A super or a mega dap, for the whole squad, slammed down on its blast.
	luckyDap.OnBlast(EmotesController, function(pair, names: string)
		announce(if pair.Luck == EDapLuck.Mega then "DapMega" else "DapSuper", names, 0)
	end)
	-- Pressed through the icon, as a click is: its select / deselect open the screen, so the two never disagree.
	KeybindsController.Bind(EKeybinds.Squad, function(isDown: boolean)
		if not isDown or not squadIcon or not isUiShown() then return end
		if state.IsSquadOpen() then
			squadIcon:deselect()
		else
			squadIcon:select()
		end
	end)
	GamepadController.PushButton(Enum.KeyCode.ButtonSelect, onSelect)
	GamepadController.Screen({
		Name = "Squad",
		IsOpen = state.IsSquadOpen,
		Close = actions.CloseSquad,
		Bench = {
			Name = "HudSquad",
			Open = function()
				if squadIcon then squadIcon:select() end
			end,
		},
		First = GamepadController.FirstIn("HudSquad", { "Close" }),
		Root = padWindow("HudSquad", "Squad"),
	})
	GamepadController.Screen({
		Name = "Results",
		IsOpen = state.Results.IsOpen,
		First = GamepadController.FirstIn("HudTop", { "PlayAgain", "Revive", "Lobby" }),
		Root = padWindow("HudTop", "Results"),
	})
	-- The down plate takes no selection: while the pad has one the engine moves it with the left stick and A, and a
	-- downed body crawls with them. Its REVIVE is reached through Select.
	vide.mount(function()
		-- The settings screen shuts by its own X too: the icon is let go with it.
		vide.effect(function()
			if not SettingsController.IsOpen() and settingsIcon then settingsIcon:deselect() end
		end)
		-- An item leaves as its moment passes: the pad's cursor on it is let go, never left on a card that is gone with
		-- the body standing still.
		vide.effect(function()
			state.AskedItem()
			local selected = GuiService.SelectedObject
			local layer = LocalPlayer.PlayerGui:FindFirstChild("HudItems")
			if selected and layer and selected:IsDescendantOf(layer) then padCursor.Release() end
		end)

		-- Built in this order (each card's marks are drawn at random as it is built), then split by how often they are
		-- written (hudRoot).
		local wave, eventBarDrop, barBottom, clearOfSquare, barReach = Wave.Build(state, actions)
		local huntPanel, huntBottom = EventPanels.Hunt.Build(state, barBottom, clearOfSquare)
		local meteorPanel, meteorBottom = EventPanels.Meteor.Build(state, barBottom, clearOfSquare)
		local drillPanel, drillBottom = EventPanels.Drill.Build(state, barBottom, clearOfSquare)
		local crusherPanel, crusherBottom = EventPanels.Crusher.Build(state, barBottom, clearOfSquare)
		local potatoPanel, potatoBottom = EventPanels.Potato.Build(state, barBottom, clearOfSquare)
		local boulderPanel, boulderBottom = EventPanels.Boulder.Build(state, barBottom, clearOfSquare)
		local siegePanel, siegeBottom = EventPanels.Siege.Build(state, barBottom, clearOfSquare)
		local missionPanel = EventPanels.Mission.Build(state)
		-- One event at a time, and a loaner's charge under whichever panel is up; the banners stand under both.
		local function eventBottom(): number
			return math.max(
				huntBottom(),
				meteorBottom(),
				drillBottom(),
				potatoBottom(),
				crusherBottom(),
				boulderBottom(),
				siegeBottom()
			)
		end
		local loaner, loanerBottom = EventPanels.Loaner.Build(state, function(): number
			return math.max(barBottom(), eventBottom())
		end, clearOfSquare)
		local function middleBottom(): number
			return math.max(eventBottom(), loanerBottom())
		end
		local items = Items.Build(state, actions, barReach, middleBottom)
		local announceBanner, bannerBottom = Announce.Build(state, eventBarDrop, middleBottom, clearOfSquare)
		local enemiesLeft, leftBottom = EventPanels.EnemiesLeft.Build(state, middleBottom, clearOfSquare, bannerBottom)
		EventPanels.ScreenTop.Follow(function(): number
			return state.Scale() * math.max(middleBottom(), clearOfSquare(), bannerBottom(), leftBottom())
		end, function(): number
			return state.Scale() * barReach()
		end)
		local upgrades, weaponPicture = Upgrades.Build(state, actions)
		local abilitySlots, ultimateSlot, flight, ultPicture = Shop.Abilities(state, actions)
		chargeFlight = flight
		local hotbar = Hotbar.Build(state)
		local goldCounter = Gold.Build(state)
		local weaponUpgrade = WeaponUpgrade.Build(state, weaponPicture, Upgrades.PICTURE_SIZE, Upgrades.PICTURE_TILT)
		local healthUpgrade = HealthUpgrade.Build(state, Upgrades.HEALTH_PICTURE, Upgrades.HEALTH_PICTURE_SIZE)
		local squad = Squad.Build(state, actions)
		local down = Down.Build(state, actions, barReach)
		-- The gold, the hotbar and the upgrade and ability columns step aside while down; so does everything about the
		-- fight (the wave plate, the boss bar, SKIP WAVE, HEAL ALL and NUKE ALL, the squad's banners), lifting off the
		-- top, and YOU DIED takes the wave plate's place. The top comes back as the body shows, so the wave plate drops
		-- back in as YOU DIED lifts out of its place. Out of the renderer once gone.
		local lowerShown = Hand.Spring(function()
			return if state.IsDown() then 0 else 1
		end, Tune.LOWER_PERIOD, 1)
		-- The Gold and the bought abilities' row step aside for the emote wheel too (UiFade.Middle).
		local middleShown = vide.derive(function(): number
			return lowerShown() * UiFade.Middle()
		end)
		local fightShown = Hand.Spring(function()
			local downState = state.Down
			return if state.IsDown() and downState.StoodAt() < downState.At() then 0 else 1
		end, Tune.LOWER_PERIOD, 1)
		local function stepsAside(name: string, content: { any }): Frame
			return create("Frame")({
				Name = name,
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				Visible = function()
					return fightShown() > 0.005
				end,
				Components.FadeGroup(name, fightShown, {
					Size = UDim2.fromScale(1, 1),
					Position = function()
						return UDim2.fromOffset(0, -math.round(Tune.FIGHT_LIFT * (1 - fightShown())))
					end,
				}, content),
			})
		end
		local results = Results.Build(state, actions)
		local orderToast = OrderToast.Build(state)

		-- The live pieces, each in a root of its own, since a write lays out its whole root again (~4 us an element on a
		-- PC) and each animates on its own condition: the wave's countdown and boss bar, the event panels, the
		-- items' breathing while prompted, the ultimate while it is ready or its charge bar pulses, the Gold
		-- counter while Gold pours in. In one root, any of them laid out all ~230 (performance/ingame-2026-12-12).
		-- Kept up through a scene as the abilities' cards are (the tutorial's wave count, which its landing brings in).
		local live = hudRoot(
			"HudLive",
			Tune.DISPLAY_ORDERS.Live,
			{ stepsAside("Fight", { wave }), down },
			nil,
			function()
				return not SettingsController.IsOpen() and not AdminController.IsOpen() and UiFade.IsKeptUp()
			end,
			true
		)
		liveGui = live
		-- The event panels beat, blink and roll on their own: beside the wave plate (~62 elements), every such step laid
		-- it out too. Under HudLive's order, so Down paints over them; on only while a panel is up.
		local isEventUp = vide.derive(function(): boolean
			return EventPanels.Mission.IsUp(state)
				or EventPanels.Meteor.IsUp(state)
				or EventPanels.Drill.IsUp(state)
				or EventPanels.Potato.IsUp(state)
				or EventPanels.Crusher.IsUp(state)
				or EventPanels.Boulder.IsUp(state)
				or EventPanels.Siege.IsUp(state)
		end)
		local events = hudRoot(
			"HudEvents",
			Tune.DISPLAY_ORDERS.Base,
			{
				stepsAside(
					"Fight",
					{ meteorPanel, drillPanel, potatoPanel, crusherPanel, boulderPanel, siegePanel, missionPanel }
				),
			},
			nil,
			function()
				return isHudUp() and isEventUp()
			end
		)

		-- A list: mount keeps only the first value a component returns.
		return {
			hudRoot("Hud", Tune.DISPLAY_ORDERS.Base, {
				Components.FadeGroup("Lower", lowerShown, { Size = UDim2.fromScale(1, 1) }, {
					upgrades,
				}),
			}),
			-- First person's health bar, written all through a fight.
			hudRoot(
				"HudHealth",
				Tune.DISPLAY_ORDERS.Base,
				{
					Components.FadeGroup("Lower", lowerShown, { Size = UDim2.fromScale(1, 1) }, { hotbar }),
				},
				nil,
				function()
					return isHudUp() and state.IsFirstPerson()
				end
			),
			live,
			events,
			hudRoot("HudItems", Tune.DISPLAY_ORDERS.Live, { stepsAside("Fight", { items }) }),
			-- The wave's last few slam and ring on their own kills.
			hudRoot(
				"HudEnemiesLeft",
				Tune.DISPLAY_ORDERS.Live,
				{ stepsAside("Fight", { enemiesLeft }) },
				nil,
				function()
					return isHudUp() and EventPanels.EnemiesLeft.IsUp(state)
				end
			),
			-- The charge runs down every step while a loaner is in hand; the next one's shape knocks now and then.
			hudRoot("HudLoaner", Tune.DISPLAY_ORDERS.Live, { stepsAside("Fight", { loaner }) }, nil, function()
				return isHudUp() and EventPanels.Loaner.IsUp(state)
			end),
			-- Kept up through a scene that teaches a card in its place (UiFade.SetKept: the tutorial's Decoy in the pod).
			hudRoot(
				"HudAbilities",
				Tune.DISPLAY_ORDERS.Live,
				{
					Components.FadeGroup("LowerLive", lowerShown, { Size = UDim2.fromScale(1, 1) }, { abilitySlots }),
				},
				nil,
				function()
					return not SettingsController.IsOpen() and not AdminController.IsOpen() and UiFade.IsKeptUp()
				end,
				true
			),
			-- Kept up as the abilities' cards are (the tutorial's ULT card lit in the Cannon's scene).
			hudRoot(
				"HudUltimate",
				Tune.DISPLAY_ORDERS.Live,
				{
					Components.FadeGroup("LowerLive", lowerShown, { Size = UDim2.fromScale(1, 1) }, { ultimateSlot }),
				},
				nil,
				function()
					return not SettingsController.IsOpen() and not AdminController.IsOpen() and UiFade.IsKeptUp()
				end,
				true
			),
			-- The bought abilities' slots move on their own: one flying in, one cast, a refusal, the row closing up.
			hudRoot("HudCharges", Tune.DISPLAY_ORDERS.Live, {
				Components.FadeGroup(
					"LowerLive",
					middleShown,
					{ Size = UDim2.fromScale(1, 1) },
					Hotbar.Charges.Build(state, actions)
				),
			}),
			hudRoot("HudGold", Tune.DISPLAY_ORDERS.Live, {
				Components.FadeGroup("LowerLive", middleShown, { Size = UDim2.fromScale(1, 1) }, { goldCounter }),
			}),
			hudRoot("HudTop", Tune.DISPLAY_ORDERS.Top, {
				stepsAside("Banners", { huntPanel, announceBanner }),
				weaponUpgrade,
				healthUpgrade,
				orderToast,
				Toast.Later(state),
				Toast.Ready.Later(
					state,
					Toast.IN,
					weaponPicture,
					Upgrades.PICTURE_SIZE,
					ultPicture,
					AbilityColumn.PICTURE_SIZE
				),
				results,
			}, { if flight then flight.Layer else nil }),
			hudRoot("HudSquad", Tune.DISPLAY_ORDERS.Squad, { squad }, nil, isSquadUp),
			Overlays.Vignette(state),
			Overlays.Shock(state),
			Overhead.Build(state),
			Teammates.Build(state),
			EventPanels.Drill.Overhead(state, gemDrillPieces.BAR_AT),
			EventPanels.Potato.Marker(state),
			Relics.NearTip(state),
		}
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- The health bar and the hands follow the camera, so what flies to them (HealthUpgrade, WeaponUpgrade) is told
	-- where they are, only while something does and at the UI's rate. Projected after the camera's step, through the
	-- camera this frame is drawn with: at PreRender it was a frame behind the head as the view turned.
	RunService:BindToRenderStep("HudHealthBar", Enum.RenderPriority.Camera.Value + 2, function()
		local now = UiClock.Now()
		if now >= math.max(vitalUntil, weaponUntil) or not UiClock.HasStepped() then return end
		debug.profilebegin("HudHealthBar")
		if now < vitalUntil then state.Vital.BarAt(healthBarPoint()) end
		if now < weaponUntil then state.Weapon.HandAt(handPoint()) end
		debug.profileend()
	end)
	RunService.PreRender:Connect(function(dt: number)
		frameDt = math.min(frameDt + dt, Tune.MAX_UPDATE_STEP)
		-- Its own MicroProfiler label (Utils/frameLabel's reason; this chunk has no local left for it).
		debug.profilebegin("HudController")
		vide.batch(updateFrame)
		debug.profileend()
	end)
end

RelicsController.OnFound:Connect(function(player: Player, relic: TData.TRelic, _: number, how: number)
	relicCards.Found(player, relic, how)
end)

-- A relic gone from `player`: its card leaves their row; their last copy thrown on the floor brings the drop's toast.
RelicsController.OnLost:Connect(function(player: Player, relic: TData.TRelic, how: number)
	local byId = relicCards.ByPlayer[player]
	local slot = if byId then byId[relic.Id] else nil
	if byId then byId[relic.Id] = nil end
	relicCards.Order(player)
	if player ~= LocalPlayer or how ~= RelicsController.HOW.Dropped or not slot then return end

	local now = UiClock.Now()
	slot.Copies(0)
	relicCards.Dropped(relic, now)
	toasts.Relic(slot, "Dropped", 0, now)
end)

-- A relic's deed: its card bumps and lights, and a recharge (a Turtle Shell's, `size` its seconds) darkens it.
RelicsController.OnProc:Connect(function(player: Player, relic: TData.TRelic, _: Vector3, size: number)
	local byId = relicCards.ByPlayer[player]
	local slot = if byId then byId[relic.Id] else nil
	if not slot then return end
	local now = UiClock.Now()
	slot.FiredAt(now)
	local seconds = if relic.Recharges then size else 0
	if seconds > 0 then
		slot.RechargeAt(now)
		slot.Recharge(seconds)
	end
	-- Shut, the squad screen draws none of it: its clock runs again as it opens (Wake).
	if state.IsSquadOpen() then relicCards.Stir(now + math.max(seconds, 0.5)) end
end)

RelicsController.OnBoost:Connect(function(player: Player, seconds: number)
	local member = squadMembers[player]
	local now = UiClock.Now()
	if member then member.BoostUntil(if seconds > 0 then now + seconds else 0) end
	relicCards.Recount(player)
	if state.IsSquadOpen() then relicCards.Stir(now + math.max(seconds, 0.1)) end
end)

RelicsController.OnReset:Connect(function()
	table.clear(relicCards.ByPlayer)
	for player, member in squadMembers do
		member.BoostUntil(0)
		relicCards.Order(player)
	end
	state.Toast.At(-math.huge)
	table.clear(toasts.Queue)
	toasts.GoneAt = -math.huge
	toasts.IsLanding = false
	toasts.ReadyGun = 0
	state.Relics.Near(nil)
end)

-- The relic lying on the floor whose GRAB prompt is up: its tip stands over the prompt.
RelicsController.OnNear:Connect(function(drop: Types.TRelicNear?)
	state.Relics.Near(drop)
end)

-- The boss bar's marks for the guards holding its shield up.
BossController.OnShield:Connect(function(_, standing: number, total: number)
	state.Boss.Guards(standing)
	state.Boss.GuardsTotal(if standing > 0 then total else 0)
end)

return Ignis.Register(HudController)
