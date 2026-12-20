-- The lobby's index screen with a fixed state, for rur to render beside the designer's Index render
-- (Assets/ui/UIMatt/renders/04_Index.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Index.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (three monsters found, the Basic Zombie picked), Enter (the screen opening 0.2 s in), Reveal (two
-- monsters found in a run revealed one after the other), Unknown (an enemy not found yet picked), Bosses (the boss page
-- picked 0.2 s in), New (the screen opening on three found and not picked yet: their NEW ribbons slap in as their cards
-- land and the page's NEW as its card does), Read (New at rest, the Basic Zombie picked at 1 s and its ribbon pulled
-- off), Potions (the POTIONS page at rest, four recipes brewed, one of them new and wearing NEW, Vampire's Kiss
-- picked), PotionUnknown (the same with a recipe not brewed yet picked), PotionBoss (the same with Archmage brewed
-- and picked: two bosses' souls, four effects), Events (the EVENTS page opening 0.2 s in, three events met, the Gold
-- Zombie picked), EventReveal (the EVENTS page opening on two events met in a run, the Meteor Shower on the stage
-- popping as it comes through), EventUnknown (an event not met yet picked), EventModels (every event met, the one the
-- Event control names on the stage, the page at rest), Relics (the RELICS page opening 0.2 s in,
-- six relics found, the Eel Spine picked), RelicReveal (the RELICS page opening on two relics found in a run, the Blood
-- Moon Idol on the stage popping as it comes through), RelicUnknown (a relic not found yet picked), Passives (the
-- PASSIVES page opening 0.2 s in, five passives taken, Damage picked), PassiveReveal (the PASSIVES page opening on two
-- passives taken in a run, Overcharge on the stage popping as it comes through), PassiveUnknown (a passive not taken
-- yet picked),
-- Leave (shutting 0.2 s in), for
-- `rur-native sequence`. The pieces read the
-- lab's recipes through the index state, as MutationController waits on the network offline. The group-owned images
-- 403 offline, so they are swapped for the local
-- PNGs they were made from. The enemy rigs live in the places, not on disk, so the pictures come out empty here:
-- judge them in a playtest. The relics' models are on disk: map ReplicatedStorage.Models.Relics to
-- Assets/models/Relics/relics_local.rbxmx in the project copy to see them, and the events' each
-- ReplicatedStorage.Models.Events.<Name> to its Assets/models/Events/<Name>/*_local.rbxmx (CrystalSiege a Folder of
-- SiegeCrystal and SiegeTurret).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.IndexController.Parts)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.IndexController.Screen)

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
local REVEAL_DELAY = 0.75
local REVEAL_STAGGER = 0.5

local function swapImages(root: Instance)
	-- An image set after it is built (the event loot's pool) is swapped as it is set.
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

local function noop() end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Enter",
			"Reveal",
			"Unknown",
			"Bosses",
			"New",
			"Read",
			"Potions",
			"PotionUnknown",
			"PotionBoss",
			"Events",
			"EventReveal",
			"EventUnknown",
			"EventModels",
			"Relics",
			"RelicReveal",
			"RelicUnknown",
			"Passives",
			"PassiveReveal",
			"PassiveUnknown",
			"Leave",
		},
		-- The event on the stage in EventModels.
		Event = {
			"MeteorShower",
			"CursedTotem",
			"TreasureHunt",
			"GemDrill",
			"Crusher",
			"BoulderRun",
			"HotPotato",
			"CrystalSiege",
			"GoldZombie",
		},
		-- The art behind the enemy (Showcase.LOOKS); Game is the look the game draws.
		Look = { "Game", table.unpack(Showcase.LOOKS) },
	},
	story = function(props)
		local moment = props.controls.Moment()
		local look = props.controls.Look()
		Showcase.Looks.Index = if look == "Game" then Showcase.GAME_LOOKS.Index else look
		local at = os.clock() + MOMENT_AT
		local isReveal = moment == "Reveal"
		local kills = {
			[EEnemiesIds.Basic] = 1284,
			[EEnemiesIds.Fast] = 342,
			[EEnemiesIds.Exploding] = 97,
		}
		local revealAt = {}
		local unread = {}
		if isReveal then
			kills[EEnemiesIds.Heavy] = 12
			kills[EEnemiesIds.Slammer] = 0
			revealAt[EEnemiesIds.Heavy] = at + REVEAL_DELAY
			revealAt[EEnemiesIds.Slammer] = at + REVEAL_DELAY + REVEAL_STAGGER
			unread[EEnemiesIds.Heavy] = true
			unread[EEnemiesIds.Slammer] = true
		end
		if moment == "New" or moment == "Read" then
			unread[EEnemiesIds.Basic] = true
			unread[EEnemiesIds.Fast] = true
			unread[EEnemiesIds.Exploding] = true
		end
		local selected = EEnemiesIds.Basic
		if isReveal then selected = EEnemiesIds.Heavy end
		if moment == "Unknown" then selected = EEnemiesIds.Slammer end
		if moment == "Bosses" then selected = EEnemiesIds.TRex end
		local isPotions = moment == "Potions" or moment == "PotionUnknown" or moment == "PotionBoss"
		local potions = {
			[EPotionsIds.SecondWind] = { Brewed = 3, IsNew = false },
			[EPotionsIds.IronHide] = { Brewed = 12, IsNew = false },
			[EPotionsIds.GoldRush] = { Brewed = 1, IsNew = isPotions },
			[EPotionsIds.VampiresKiss] = { Brewed = 2, IsNew = false },
			[EPotionsIds.Archmage] = { Brewed = 7, IsNew = false },
		}
		local isEventModels = moment == "EventModels"
		local isEvents = moment == "Events" or moment == "EventReveal" or moment == "EventUnknown" or isEventModels
		local isEventReveal = moment == "EventReveal"
		local eventsMet = {
			[EEventsIds.GoldZombie] = 6,
			[EEventsIds.CursedTotem] = 3,
			[EEventsIds.TreasureHunt] = 2,
		}
		if isEventModels then
			for _, id in EEventsIds :: { [string]: number } do
				eventsMet[id] = eventsMet[id] or 1
			end
		end
		local eventsRevealAt, eventsUnread = {}, {}
		if isEventReveal then
			eventsMet[EEventsIds.MeteorShower] = 1
			eventsMet[EEventsIds.GemZombie] = 1
			-- The game reveals the page's in data Id order, the stage's pick first among them.
			eventsRevealAt[EEventsIds.GemZombie] = at + REVEAL_DELAY
			eventsRevealAt[EEventsIds.MeteorShower] = at + REVEAL_DELAY + REVEAL_STAGGER
			eventsUnread[EEventsIds.GemZombie] = true
			eventsUnread[EEventsIds.MeteorShower] = true
		end

		local isRelics = moment == "Relics" or moment == "RelicReveal" or moment == "RelicUnknown"
		local isRelicReveal = moment == "RelicReveal"
		local relicsFound = {
			[ERelicsIds.TrollTooth] = 5,
			[ERelicsIds.GoblinBoot] = 3,
			[ERelicsIds.FireBeetle] = 2,
			[ERelicsIds.EelSpine] = 2,
			[ERelicsIds.ImpBomb] = 1,
			[ERelicsIds.DragonHoard] = 1,
		}
		local relicsRevealAt, relicsUnread = {}, {}
		if isRelicReveal then
			relicsFound[ERelicsIds.WispLantern] = 1
			relicsFound[ERelicsIds.BloodMoonIdol] = 1
			-- In data Id order, as the game reveals them.
			relicsRevealAt[ERelicsIds.WispLantern] = at + REVEAL_DELAY
			relicsRevealAt[ERelicsIds.BloodMoonIdol] = at + REVEAL_DELAY + REVEAL_STAGGER
			relicsUnread[ERelicsIds.WispLantern] = true
			relicsUnread[ERelicsIds.BloodMoonIdol] = true
		end

		-- The passives share the relics' state, each past Parts.PASSIVE_IDS.
		local isPassives = moment == "Passives" or moment == "PassiveReveal" or moment == "PassiveUnknown"
		local isPassiveReveal = moment == "PassiveReveal"
		local function passive(id: number): number
			return Parts.PASSIVE_IDS + id
		end
		if isPassives then
			table.clear(relicsFound)
			relicsFound[passive(EUpgradesIds.Damage)] = 7
			relicsFound[passive(EUpgradesIds.FireRate)] = 4
			relicsFound[passive(EUpgradesIds.Armor)] = 3
			relicsFound[passive(EUpgradesIds.Greed)] = 2
			relicsFound[passive(EUpgradesIds.Speed)] = 1
		end
		if isPassiveReveal then
			relicsFound[passive(EUpgradesIds.Lifesteal)] = 1
			relicsFound[passive(EUpgradesIds.Overcharge)] = 1
			relicsRevealAt[passive(EUpgradesIds.Lifesteal)] = at + REVEAL_DELAY
			relicsRevealAt[passive(EUpgradesIds.Overcharge)] = at + REVEAL_DELAY + REVEAL_STAGGER
			relicsUnread[passive(EUpgradesIds.Lifesteal)] = true
			relicsUnread[passive(EUpgradesIds.Overcharge)] = true
		end

		local state = {
			Scale = source(1),
			Now = source(os.clock()),
			IsOpen = source(moment ~= "Leave"),
			-- New opens now, as the game builds the screen the moment it opens, so the ribbons land with their cards.
			ToggledAt = source(
				if moment == "New"
					then os.clock()
					elseif isEventModels then -math.huge
					elseif
						moment == "Enter"
						or moment == "Leave"
						or isReveal
						or isEvents
						or isRelics
						or isPassives
					then at
					else -math.huge
			),
			Category = source(
				if moment == "Bosses"
					then 2
					elseif isEvents then 3
					elseif isPotions then 4
					elseif isRelics then 5
					elseif isPassives then 6
					else 1
			),
			CategoryAt = source(if moment == "Bosses" then at else -math.huge),
			Selected = source(selected),
			SelectedAt = source(if moment == "Bosses" then at else -math.huge),
			Kills = source(kills),
			Hidden = source({}),
			RevealAt = source(revealAt),
			Unread = source(unread),
			PokedAt = source(-math.huge),
			SelectedPotion = source(
				if moment == "PotionUnknown"
					then EPotionsIds.KingsFeast
					elseif moment == "PotionBoss" then EPotionsIds.Archmage
					else EPotionsIds.VampiresKiss
			),
			Potions = source(potions),
			-- The game marks a new recipe read as its page comes up; NEW stays on it until it is picked.
			PotionsUnread = source({ [EPotionsIds.GoldRush] = isPotions }),
			PotionsRevealAt = source({}),
			SelectedEvent = source(
				if isEventModels
					then EEventsIds[props.controls.Event()] :: number
					elseif isEventReveal then EEventsIds.MeteorShower
					elseif moment == "EventUnknown" then EEventsIds.GemZombie
					else EEventsIds.GoldZombie
			),
			EventsMet = source(eventsMet),
			EventsCompleted = source({
				[EEventsIds.GoldZombie] = 4,
				[EEventsIds.CursedTotem] = 1,
				[EEventsIds.TreasureHunt] = 2,
				[EEventsIds.MeteorShower] = if isEventReveal then 1 else nil,
			}),
			EventsHidden = source({}),
			EventsRevealAt = source(eventsRevealAt),
			EventsUnread = source(eventsUnread),
			SelectedRelic = source(
				if isPassiveReveal
					then passive(EUpgradesIds.Overcharge)
					elseif moment == "PassiveUnknown" then passive(EUpgradesIds.Haste)
					elseif isPassives then passive(EUpgradesIds.Damage)
					elseif isRelicReveal then ERelicsIds.BloodMoonIdol
					elseif moment == "RelicUnknown" then ERelicsIds.PlagueBloom
					else ERelicsIds.EelSpine
			),
			RelicsFound = source(relicsFound),
			RelicsHidden = source({}),
			RelicsRevealAt = source(relicsRevealAt),
			RelicsUnread = source(relicsUnread),
		}

		local readAt = if moment == "Read" then os.clock() + 1 else math.huge
		RunService.Heartbeat:Connect(function()
			state.Now(os.clock())
			if os.clock() < readAt then return end
			readAt = math.huge
			local left = table.clone(state.Unread())
			left[EEnemiesIds.Basic] = nil
			state.Unread(left)
		end)

		local root = create("Frame")({
			Name = "Root",
			BackgroundTransparency = 1,
			Size = UDim2.fromOffset(1920, 1080),
			Screen.Build(state, {
				Close = noop,
				PickCategory = noop,
				Select = noop,
				SelectPotion = noop,
				SelectEvent = noop,
				SelectRelic = noop,
				Poke = noop,
				Stir = noop,
			}),
		})
		swapImages(root)
		return root
	end,
}
