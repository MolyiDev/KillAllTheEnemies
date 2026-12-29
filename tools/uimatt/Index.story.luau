-- The lobby's index screen with a fixed state, for rur to render beside the designer's Index render
-- (Assets/ui/UIMatt/renders/04_Index.png, the same renderer and background):
--   rur-native render --headless --offline --rojo <lobby.project.json without its comments> \
--     --story tools/uimatt/Index.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time 2 \
--     --controls '{"Moment": "Rest"}' --dir <out>
-- Moment: Rest (three monsters found, the Basic Zombie picked), Enter (the screen opening 0.2 s in), Reveal (two
-- monsters found in a run revealed one after the other), Unknown (an enemy not found yet picked), Bosses (the boss page
-- picked 0.2 s in), Giants (the same with every other boss and the first two giants past wave 20 found, the second of
-- them picked), GiantUnknown (the last of them picked, not met yet), New (the screen opening on three found and not picked yet: their NEW ribbons slap in as their cards
-- land and the page's NEW as its card does), Read (New at rest, the Basic Zombie picked at 1 s and its ribbon pulled
-- off), Potions (the POTIONS page at rest, four recipes brewed, one of them new and wearing NEW, Vampire Bite
-- picked), PotionUnknown (the same with a recipe not brewed yet picked), PotionBoss (the same with Archmage brewed
-- and picked: two bosses' souls, four effects), Events (the EVENTS page opening 0.2 s in, three events met, the Gold
-- Zombie picked), EventReveal (the EVENTS page opening on two events met in a run, the Meteor Shower on the stage
-- popping as it comes through), EventUnknown (an event not met yet picked), EventModels (every event met, the one the
-- Event control names on the stage, the page at rest), Relics (the RELICS page opening 0.2 s in,
-- six relics found, EelSpine picked), RelicReveal (the RELICS page opening on two relics found in a run, BloodMoonIdol
-- on the stage popping as it comes through), RelicUnknown (a relic not found yet picked), Passives (the
-- PASSIVES page opening 0.2 s in, five passives taken, Damage picked), PassiveReveal (the PASSIVES page opening on two
-- passives taken in a run, Overcharge on the stage popping as it comes through), PassiveUnknown (a passive not taken
-- yet picked),
-- Leave (shutting 0.2 s in), and the prizes, on the game's own Claims with its server stood in for, the HUD's top row over
-- the screen: ClaimPage (MONSTERS opening, which pays itself as it settles), ClaimFar (RELICS the same, cards out of the
-- window among them), ClaimReveal (two of it still being revealed), ClaimAll (CLAIM ALL pressed at 2.6 s, once the page has
-- paid), ClaimTogether (pressed as the page settles), ClaimLeave (RELICS picked between two strikes), ClaimShut (the screen
-- shut there), ClaimEvents (EVENTS opening on six met in runs, each revealed, paid and read), ClaimMany (MONSTERS with every
-- one of them found), PagesDone (two pages finished: their prizes gone), for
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
local BakedLooks = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BakedLooks)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Showcase = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Showcase)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
-- The page as Studio and the test places have it, with the giants past wave 20 (MapsCore.DEEP): read as the index loads.
MapsCore.HasDeep = function()
	return true
end
local Claims = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.IndexController.Claims)
local Hud = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.LobbyController.Hud)
local Parts = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.IndexController.Parts)
local Screen = require(StarterPlayer.StarterPlayerScripts.Client.Controllers.IndexController.Screen)

local source = vide.source
local create = vide.create

local REPO = "file:///home/molyi/Projects/KillAllTheMonsters/"
local SWAPS = {
	[Icons.IMAGE] = REPO .. "Assets/ui/hud/Icons.png",
	[Icons.PANEL_TEXTURE] = REPO .. "Assets/ui/hud/PanelTexture.png",
	[Icons.SHOWCASE] = REPO .. "Assets/ui/hud/Showcase.png",
	[Icons.SHOWCASE_FLOOR] = REPO .. "Assets/ui/hud/ShowcaseFloor.png",
}
for page, image in Icons.PICTURE_PAGES do
	SWAPS[image] = `{REPO}Assets/ui/rendered/Pictures{page}.png`
end
for page, image in BakedLooks.Pages do
	SWAPS[image] = `{REPO}Assets/ui/baked/BakedPage{page}.png`
end
local MOMENT_AT = 0.2
local REVEAL_DELAY = 0.75
local REVEAL_STAGGER = 0.5
-- When CLAIM ALL is pressed and the page left or shut, by moment; how long the server takes, and what the player had.
local ACTS_AT = { ClaimAll = 2.6, ClaimTogether = 0.6, ClaimLeave = 1.15, ClaimShut = 1.15 }
local ANSWER_AFTER = 0.09
local TOP_BAR = 58
local GEMS = 1240
local LEVEL = 12
local XP = 38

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

-- The HUD's top row (the Gems counter and the level plate) over the screen, fed what is shown of them; `marks` takes the
-- pieces the Gems and the XP fly to.
local function hudTop(gems: () -> number, xp: () -> number, isFed: () -> boolean, marks)
	local values = {
		EnteredAt = -math.huge,
		XpFrom = xp(),
		XpTo = xp(),
		XpAt = -math.huge,
		GemsFrom = gems(),
		GemsTo = gems(),
		GemsAt = -math.huge,
		GemGlintAt = -math.huge,
		GemsDockAt = Vector2.new(1640, 85),
		CallAt = -math.huge,
		PlayAt = -math.huge,
		PlayRefusedAt = -math.huge,
		PlayCallAt = -math.huge,
		IsCovered = true,
		CoveredAt = -100,
		PlateCoveredAt = -100,
		BareAt = -math.huge,
		TopInset = TOP_BAR,
		TopbarRoom = 960 - 208,
		TopbarRoomRight = 960,
		PanelTop = 122,
		Scale = 1,
		PageScale = 1,
		Now = os.clock(),
	}
	for _, name in { "XpHeld", "GemsHeld", "OrdersReady", "IndexCount", "LevelsReady", "PageTop", "PageSpread" } do
		values[name] = 0
	end
	for _, name in
		{
			"IsGemsFed",
			"IsGemsDocked",
			"IsDailyReady",
			"IsDailyWaiting",
			"CanUpgradeWeapons",
			"CanUpgradeClasses",
			"HasNewCosmetic",
			"HasNewPiece",
			"CanBrew",
			"IsPlateCovered",
			"IsBare",
		}
	do
		values[name] = false
	end
	local state = {}
	for name, value in values do
		state[name] = source(value)
	end
	RunService.Heartbeat:Connect(function()
		local now = os.clock()
		state.Now(now)
		local count, level = gems(), xp()
		if state.GemsTo() ~= count then
			state.GemsFrom(count)
			state.GemsTo(count)
		end
		if state.XpTo() ~= level then
			state.XpFrom(Hud.Rolled(state.XpFrom(), state.XpTo(), state.XpAt(), now))
			state.XpTo(level)
			state.XpAt(now)
		end
		if state.IsGemsFed() ~= isFed() then state.IsGemsFed(isFed()) end
	end)

	return Hud.BuildTop(state, {
		InviteFriends = noop,
		OpenLevels = noop,
		MarkGemsGlyph = function(glyph: GuiObject)
			marks.SetGemsTarget(glyph)
		end,
		MarkXpBar = function(bar: GuiObject)
			marks.SetXpTarget(bar)
		end,
	})
end

return {
	vide = vide,
	controls = {
		Moment = {
			"Rest",
			"Enter",
			"Reveal",
			"Unknown",
			"Bosses",
			"Giants",
			"GiantUnknown",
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
			"ClaimPage",
			"ClaimFar",
			"ClaimReveal",
			"ClaimAll",
			"ClaimTogether",
			"ClaimLeave",
			"ClaimShut",
			"ClaimEvents",
			"ClaimMany",
			"PagesDone",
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
		local isReveal = moment == "Reveal" or moment == "ClaimReveal"
		local isClaim = string.sub(moment, 1, 5) == "Claim"
		local kills = {
			[EEnemiesIds.Basic] = 1284,
			[EEnemiesIds.Fast] = 342,
			[EEnemiesIds.Exploding] = 97,
		}
		local revealAt = {}
		local unread = {}
		if isClaim then
			for _, id in
				{
					EEnemiesIds.CursedPriest,
					EEnemiesIds.Pterodactyl,
					EEnemiesIds.Embalmer,
					EEnemiesIds.SarcophagusGuard,
				}
			do
				kills[id] = 8
			end
		end
		if moment == "ClaimMany" then
			for _, record in Parts.RecordsOf(Parts.CATEGORIES[1]) do
				kills[record.Id] = 8
				unread[record.Id] = true
			end
		end
		if isReveal then
			kills[EEnemiesIds.SarcophagusGuard] = 12
			kills[EEnemiesIds.Slammer] = 0
			revealAt[EEnemiesIds.SarcophagusGuard] = at + REVEAL_DELAY
			revealAt[EEnemiesIds.Slammer] = at + REVEAL_DELAY + REVEAL_STAGGER
			unread[EEnemiesIds.SarcophagusGuard] = true
			unread[EEnemiesIds.Slammer] = true
		end
		if moment == "New" or moment == "Read" then
			unread[EEnemiesIds.Basic] = true
			unread[EEnemiesIds.Fast] = true
			unread[EEnemiesIds.Exploding] = true
		end
		local selected = EEnemiesIds.Basic
		if isReveal then selected = EEnemiesIds.SarcophagusGuard end
		if moment == "Unknown" then selected = EEnemiesIds.Slammer end
		if moment == "Bosses" then selected = EEnemiesIds.TRex end
		local isGiants = moment == "Giants" or moment == "GiantUnknown"
		local isBosses = moment == "Bosses" or isGiants
		if isGiants then
			selected = if moment == "Giants" then EEnemiesIds.MoltenGiant else EEnemiesIds.TheCore
			for _, record in Parts.RecordsOf(Parts.CATEGORIES[2]) do
				if record.IntroRound <= 60 then kills[record.Id] = 3 end
			end
		end
		-- The page as it opens on three of its five found, the T-Rex's; the Queen's two are still silhouettes.
		if moment == "Bosses" then
			kills[EEnemiesIds.TRex] = 1
			kills[EEnemiesIds.BrokenTRex] = 5
			kills[EEnemiesIds.CrystalTRex] = 2
		end
		local isPotions = moment == "Potions" or moment == "PotionUnknown" or moment == "PotionBoss"
		local potions = {
			[EPotionsIds.SecondWind] = { Brewed = 3, IsNew = false },
			[EPotionsIds.IronHide] = { Brewed = 12, IsNew = false },
			[EPotionsIds.GoldRush] = { Brewed = 1, IsNew = isPotions },
			[EPotionsIds.VampiresKiss] = { Brewed = 2, IsNew = false },
			[EPotionsIds.Archmage] = { Brewed = 7, IsNew = false },
		}
		local isEventModels = moment == "EventModels"
		local isClaimEvents = moment == "ClaimEvents"
		local isEvents = moment == "Events"
			or moment == "EventReveal"
			or moment == "EventUnknown"
			or isEventModels
			or isClaimEvents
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
		if isClaimEvents then
			local order = 0
			for _, event in Parts.RecordsOf(Parts.CATEGORIES[Parts.EVENTS]) do
				if order == 6 then break end
				eventsMet[event.Id] = 1
				eventsRevealAt[event.Id] = at + REVEAL_DELAY + REVEAL_STAGGER * order
				eventsUnread[event.Id] = true
				order += 1
			end
		end
		if isEventReveal then
			eventsMet[EEventsIds.MeteorShower] = 1
			eventsMet[EEventsIds.GemZombie] = 1
			-- The game reveals the page's in data Id order, the stage's pick first among them.
			eventsRevealAt[EEventsIds.GemZombie] = at + REVEAL_DELAY
			eventsRevealAt[EEventsIds.MeteorShower] = at + REVEAL_DELAY + REVEAL_STAGGER
			eventsUnread[EEventsIds.GemZombie] = true
			eventsUnread[EEventsIds.MeteorShower] = true
		end

		local isRelics = moment == "ClaimFar"
			or moment == "Relics"
			or moment == "RelicReveal"
			or moment == "RelicUnknown"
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
						or isClaim
						or isReveal
						or isEvents
						or isRelics
						or isPassives
						or isGiants
					then at
					else -math.huge
			),
			Category = source(
				if isBosses
					then 2
					elseif isEvents then 3
					elseif isPotions then 4
					elseif isRelics then 5
					elseif isPassives then 6
					else 1
			),
			CategoryAt = source(if isBosses then at else -math.huge),
			Selected = source(selected),
			SelectedAt = source(if isBosses then at else -math.huge),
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
			IsPaying = function(): boolean
				return true
			end,
			Claimed = source({} :: { [number]: boolean }?),
			Strikes = source({}),
			IsAskingAll = source(false),
			Unstruck = source(0),
			Pulse = source(os.clock()),
			IsFinished = function(name: string): boolean
				return moment == "PagesDone" and (name == "MonsterExpert" or name == "PoweredUp")
			end,
		}
		-- What was claimed: all that is found but in the Claim moments.
		if not isClaim then
			local claimed = {}
			for key, category in Parts.CATEGORIES do
				for _, record in Parts.RecordsOf(category) do
					if Parts.IsReady(state, key, record.Id) then claimed[Parts.PrizeKey(key, record.Id)] = true end
				end
			end
			state.Claimed(claimed)
		end

		local readAt = if moment == "Read" then os.clock() + 1 else math.huge
		RunService.Heartbeat:Connect(function()
			state.Now(os.clock())
			state.Pulse(os.clock())
			if os.clock() < readAt then return end
			readAt = math.huge
			local left = table.clone(state.Unread())
			left[EEnemiesIds.Basic] = nil
			state.Unread(left)
		end)

		-- Claims' own code, its server stood in for: everything asked for is paid ANSWER_AFTER later.
		local gems, xp = GEMS, XP
		local claims
		local answers = {}
		local function ask(page: number)
			local pages, ids, paidGems, paidXp = {}, {}, 0, 0
			for key, category in Parts.CATEGORIES do
				if page ~= 0 and page ~= key then continue end
				for _, record in Parts.RecordsOf(category) do
					if not Parts.IsReady(state, key, record.Id) then continue end
					table.insert(pages, key)
					table.insert(ids, Parts.DataId(key, record.Id))
					paidGems += Parts.GemsOf(key, record.Id)
					paidXp += PrizesCore.AmountOf(Parts.PrizesOf(key, record.Id), "Xp")
				end
			end
			table.insert(answers, {
				At = os.clock() + ANSWER_AFTER,
				Tell = function()
					gems += paidGems
					xp += paidXp
					claims.Answer(pages, ids)
				end,
			})
		end
		claims = Claims.New(state, {
			Ask = ask,
			LevelAndXp = function(): (number, number)
				return LEVEL, xp
			end,
			Stir = noop,
			UnreadOf = function(key: number): { [number]: boolean }
				local marks = if key == Parts.EVENTS
					then state.EventsUnread
					elseif key == Parts.POTIONS then state.PotionsUnread
					elseif Parts.IsRelicPage(key) then state.RelicsUnread
					else state.Unread
				return marks()
			end,
			Read = function(key: number, id: number)
				local marks = if key == Parts.EVENTS
					then state.EventsUnread
					elseif key == Parts.POTIONS then state.PotionsUnread
					elseif Parts.IsRelicPage(key) then state.RelicsUnread
					else state.Unread
				local left = table.clone(marks())
				left[id] = nil
				marks(left)
			end,
		})
		local actAt = os.clock() + (ACTS_AT[moment] or math.huge)
		RunService.Heartbeat:Connect(function()
			if not isClaim then return end
			local now = os.clock()
			if now >= actAt then
				actAt = math.huge
				if moment == "ClaimLeave" then
					state.Category(Parts.RELICS)
					state.CategoryAt(now)
					state.SelectedAt(now)
				elseif moment == "ClaimShut" then
					state.IsOpen(false)
					state.ToggledAt(now)
				else
					claims.ClaimAll()
				end
			end
			while answers[1] and now >= answers[1].At do
				table.remove(answers, 1).Tell()
			end
			claims.Step(now)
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
				ClaimAll = claims.ClaimAll,
				MarkGlyph = claims.MarkGlyph,
				MarkWindow = claims.MarkWindow,
			}),
			if isClaim
				then hudTop(function(): number
					return gems - claims.HeldGems()
				end, function(): number
					return PrizesCore.LevelPoint(LEVEL, xp - claims.HeldXp())
				end, claims.IsLandingGems, claims)
				else nil,
			claims.Layers(),
		})
		swapImages(root)
		return root
	end,
}
