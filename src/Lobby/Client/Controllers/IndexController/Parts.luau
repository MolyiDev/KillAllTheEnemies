--!nonstrict
-- What the index screen's pieces share: its six pages and their enemies, events, recipes, relics or passives, each
-- enemy's accent, threat and tags, each event's rarity and pay, each relic's rarity, a discovery's reveal, and the clock
-- every piece's entrance reads.
--
-- The PASSIVES page (the run's upgrades, Data/Upgrades) is drawn by the relics' pieces: each passive is a record of a
-- relic's shape (PASSIVES below) whose Id is PASSIVE_IDS past its upgrade's, so the two pages share the relics' state
-- (RelicsFound, RelicsHidden, ...) without their ids meeting. Only init.luau turns them back into upgrade Ids, for the
-- network.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local WaveHealthCore = require(ReplicatedStorage.GlobalShared.Core.WaveHealthCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TData = require(ReplicatedStorage.Types.TData)
local padlock = require(script.Parent.Parent.Parent.Utils.padlock)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local Parts = {}

-- The open and shut are every screen's (ScreenMotion); these are the index's own moments.
Parts.Timing = table.freeze({
	-- Every gesture of an open is over by now; past it the clock's ticks redraw none of them.
	SETTLED = ScreenMotion.Timing.SETTLED,
	-- A count going up is punched: its spring.
	COUNT_PERIOD = 0.3,
	COUNT_DAMPING = 0.5,
	-- A discovery's reveal: its card's padlock springs open over UNLOCK seconds, then the silhouette burns white for
	-- WHITE seconds, then the enemy comes through it over CROSS.
	REVEAL_UNLOCK = padlock.OPEN_SECONDS,
	-- When in it the shackle clicks up out of its sockets, and the unlock sound plays.
	REVEAL_CLICK = padlock.CLICK_SECONDS,
	REVEAL_WHITE = 0.22,
	REVEAL_CROSS = 0.38,
	-- Every gesture of a claim's strike is over by now.
	STRIKE = 1,
})
Parts.REVEAL_SECONDS = Parts.Timing.REVEAL_UNLOCK + Parts.Timing.REVEAL_WHITE + Parts.Timing.REVEAL_CROSS
-- How far into a reveal the enemy starts coming through: what it throws off (a flash, a ring, its sound) goes then.
Parts.REVEAL_LIT = Parts.Timing.REVEAL_UNLOCK + Parts.Timing.REVEAL_WHITE

Parts.EDGE_SHARE = 0.85
-- An unknown enemy's card and silhouette: his locked cards' grey violet, and the dark the silhouette is filled with.
Parts.LOCKED = Color3.fromRGB(104, 84, 168)
Parts.SILHOUETTE = Color3.fromRGB(44, 34, 78)
-- What a page with nothing found yet is drawn as on its card.
Parts.UNKNOWN = "???"

-- How dangerous a type reads, by the first wave it comes in (a boss is always the top): its word and its accent, the
-- colour of its card, its stage and its THREAT.
-- How dangerous an enemy reads, each with its step on the threat bar (of THREAT_STEPS).
local THREATS = table.freeze({
	table.freeze({ UpTo = 2, Word = "LOW", Accent = Palette.Steel, Step = 1 }),
	table.freeze({ UpTo = 9, Word = "MEDIUM", Accent = Palette.Green, Step = 2 }),
	table.freeze({ UpTo = math.huge, Word = "HIGH", Accent = Palette.Gold, Step = 3 }),
})
local BOSS_THREAT = table.freeze({ Word = "EXTREME", Accent = Palette.Pink, Step = 4 })
-- Each attack's word on the info panel's tags.
local ATTACK_WORDS = table.freeze({
	Melee = "MELEE",
	Explode = "EXPLODES",
	Slam = "SLAM",
	Shockwave = "SHOCKWAVE",
})

-- The records on page `name` of the index, in its order (IndexCore: only what can be met today).
local function recordsOf(name: IndexCore.TPageName): { any }
	local entries = IndexCore.ByName[name].Entries
	local records = table.create(#entries)
	for index, entry in entries do
		records[index] = entry.Data
	end
	return table.freeze(records)
end

-- The relics in the order the plan numbers them (their data Ids): Common to Legendary.
local RELICS: { TData.TRelic } = recordsOf("Relics")

-- How far past its upgrade's Id a passive's record's Id is: past every relic's.
Parts.PASSIVE_IDS = 1000

-- Each passive's card and stage accent: the main colour of its picture. One missing here (a new passive) wears the
-- page's.
local PASSIVE_ACCENTS: { [string]: Color3 } = {
	Damage = Palette.Pink,
	["Fire Rate"] = Palette.Gold,
	Regeneration = Palette.Green,
	Armor = Palette.Steel,
	Greed = Palette.Gold,
	Lifesteal = Palette.Pink,
	Haste = Palette.Violet,
	Discount = Palette.Pink,
	Speed = Palette.Green,
	Overcharge = Palette.Steel,
}
local PASSIVES_ACCENT = Palette.Steel

-- The passives as the relics' pieces draw them, in data Id order: a relic's shape (Id, Name, Icon, a Rarity for its
-- reveal's sound), the upgrade itself (Passive) and its look in a relic's rarity's place (Look: its accent).
local PASSIVES = (function()
	local upgrades: { TData.TUpgrade } = recordsOf("Passives")
	local records = table.create(#upgrades)
	for index, upgrade in upgrades do
		records[index] = table.freeze({
			Id = Parts.PASSIVE_IDS + upgrade.Id,
			Name = upgrade.Name,
			Icon = upgrade.Icon,
			Rarity = ERarities.Rare,
			Passive = upgrade,
			Look = table.freeze({
				Word = "PASSIVE",
				Accent = PASSIVE_ACCENTS[upgrade.Name] or PASSIVES_ACCENT,
				Step = 0,
			}),
		})
	end
	return table.freeze(records)
end)()

-- Every relic and passive record by its Id (a passive's past PASSIVE_IDS).
Parts.RELICS_BY_ID = (function()
	local byId = {}
	for _, relic in RELICS do
		byId[relic.Id] = relic
	end
	for _, record in PASSIVES do
		byId[record.Id] = record
	end
	return table.freeze(byId)
end)()

-- The enemies the index shows (IndexCore): an event's prop and a treasure body are events, and a boss no map has yet
-- waits for one.
local MONSTERS: { TData.TEnemy } = recordsOf("Monsters")
local BOSSES: { TData.TEnemy } = recordsOf("Bosses")

-- The pages: MONSTERS (everything a wave is drawn from) and BOSSES, each in the order the game brings its enemies, then
-- EVENTS, the run's events, POTIONS, the Mutation Lab's recipes, RELICS, the run's relics, and PASSIVES, the run's
-- upgrades. Their keys are IndexCore.PAGES' places.
local function categories(): { Types.TCategory }
	return table.freeze({
		table.freeze({
			Key = 1,
			Word = "MONSTERS",
			Picture = EIcons.MonsterHorde,
			Accent = Palette.Green,
			Enemies = MONSTERS,
		}),
		table.freeze({
			Key = 2,
			Word = "BOSSES",
			Picture = EIcons.BossSigil,
			Accent = Palette.Pink,
			Enemies = BOSSES,
		}),
		table.freeze({
			Key = 3,
			Word = "EVENTS",
			Picture = EIcons.MeteorShower,
			Accent = Palette.Gold,
			Enemies = table.freeze({}),
			Events = recordsOf("Events"),
		}),
		table.freeze({
			Key = 4,
			Word = "POTIONS",
			Picture = EIcons.Flask,
			Accent = Palette.Violet,
			Enemies = table.freeze({}),
			Potions = recordsOf("Potions"),
		}),
		table.freeze({
			Key = 5,
			Word = "RELICS",
			Picture = EIcons.RelicBloodMoonIdol,
			Accent = Palette.Pink,
			Enemies = table.freeze({}),
			Relics = RELICS,
		}),
		table.freeze({
			Key = 6,
			Word = "PASSIVES",
			Picture = EIcons.UpgradeDamage,
			Accent = PASSIVES_ACCENT,
			Enemies = table.freeze({}),
			Relics = PASSIVES,
		}),
	})
end

Parts.CATEGORIES = categories()
-- The EVENTS, POTIONS, RELICS and PASSIVES pages' keys: the stage, the info and the grid draw an event, a recipe or a
-- relic (a passive drawn as one) on them instead of an enemy.
Parts.EVENTS = 3
Parts.POTIONS = 4
Parts.RELICS = 5
Parts.PASSIVES = 6
-- Everything the index can show found: every enemy, event, recipe, relic and passive.
Parts.TOTAL = IndexCore.TOTAL

-- Whether page `key` draws relics' pieces: the RELICS page, or the PASSIVES page's records.
function Parts.IsRelicPage(key: number): boolean
	return key == Parts.RELICS or key == Parts.PASSIVES
end

-- Whether the index shows `enemyId`: a found one it does not is never held hidden for a reveal.
function Parts.IsShown(enemyId: number): boolean
	return IndexCore.PAGES[1].ById[enemyId] ~= nil or IndexCore.PAGES[2].ById[enemyId] ~= nil
end

-- How many things `category` holds.
function Parts.Size(category: Types.TCategory): number
	if category.Potions then return #category.Potions end
	if category.Relics then return #category.Relics end
	if category.Events then return #category.Events end
	return #category.Enemies
end

-- An event's rarity on its three-cell bar: its word and accent are the rarities' own (Theme.Rarities), its step how
-- far the bar fills.
Parts.RARITY_STEPS = 3
local RARITIES = (function()
	local looks = {}
	for step, name in { "Common", "Uncommon", "Rare" } do
		local look = Theme.Rarities[name]
		looks[name] = table.freeze({ Word = look.Text, Accent = look.Accent, Step = step })
	end
	return table.freeze(looks)
end)()

-- How often `event` comes, for its bar: { Word, Accent, Step }.
function Parts.Rarity(event: TData.TEvent)
	return RARITIES[event.Rarity] or RARITIES.Rare
end

-- What `event` pays, in words: GOLD, GEMS or GOLD + GEMS.
function Parts.PaysText(event: TData.TEvent): string
	return string.upper(table.concat(event.Pays, " + "))
end

-- A relic's rarity on its four-cell bar, by ERarities number: the rarities' own word and accent
-- (Theme.RaritiesByNumber), and its step, how far the bar fills.
Parts.RELIC_RARITY_STEPS = 4
local RELIC_RARITIES = (function()
	local looks = {}
	for step, rarity in { ERarities.Common, ERarities.Rare, ERarities.Epic, ERarities.Legendary } do
		local look = Theme.RaritiesByNumber[rarity]
		looks[rarity] = table.freeze({ Word = look.Text, Accent = look.Accent, Step = step })
	end
	return table.freeze(looks)
end)()

-- How rare `relic` is, for its bar and its accent: { Word, Accent, Step }. A passive's record has no rarity: its Look.
function Parts.RelicRarity(relic: TData.TRelic)
	local look = (relic :: any).Look
	if look then return look end
	return RELIC_RARITIES[relic.Rarity] or RELIC_RARITIES[ERarities.Common]
end

-- A recipe's colour: its first type of shards', as a recipe has no rarity of its own.
function Parts.PotionColor(recipe: TData.TPotion): Color3
	local shard = DataCore.Shards.ById[recipe.Shards[1]]
	return if shard then shard.Color else Palette.Violet
end

-- Whether `recipeId` wears NEW: found and not shown yet, or shown this session and not read since.
function Parts.IsPotionNew(state: Types.TIndexState, recipeId: number): boolean
	if state.PotionsUnread()[recipeId] then return true end
	local found = state.Potions()[recipeId]
	return found ~= nil and found.IsNew
end

-- The page `enemy` is on.
function Parts.CategoryOf(enemy: TData.TEnemy): number
	return if enemy.IsBoss then 2 else 1
end

Parts.THREAT_STEPS = 4

-- How dangerous `enemy` reads: { Word, Accent, Step }.
function Parts.Threat(enemy: TData.TEnemy)
	if enemy.IsBoss then return BOSS_THREAT end
	for _, threat in THREATS do
		if enemy.IntroRound <= threat.UpTo then return threat end
	end

	return THREATS[#THREATS]
end

-- Its health, for HEALTH: as its data says, on the first wave. A boss is only ever met on its own wave, and by its data alone each reads
-- weaker than the one before: what one player meets there (a run's first boss on wave BOSS_EVERY), to three figures.
function Parts.HealthOf(enemy: TData.TEnemy): number
	if not enemy.IsBoss or IndexCore.IsTutorialOnly(enemy) then return enemy.BaseMaxHealth end
	local health = enemy.BaseMaxHealth * WaveHealthCore.Boss(math.max(enemy.IntroRound, MapsCore.BOSS_EVERY), 1)
	local step = 10 ^ (math.floor(math.log10(health)) - 2)
	return math.round(health / step) * step
end

-- Where it is met, for FOUND IN: its maps' names (IndexCore.MapsOf), ALL MAPS for one the waves bring on any, or
-- TUTORIAL for the boss met nowhere else.
function Parts.MapsText(enemy: TData.TEnemy): string
	if IndexCore.IsTutorialOnly(enemy) then return "TUTORIAL" end
	if not enemy.Maps and not enemy.IsBoss and not enemy.ComesWith then return "ALL MAPS" end
	local maps = IndexCore.MapsOf(enemy)
	local names = table.create(#maps)
	for index, name in maps do
		local map = MapsCore.MAPS[name]
		names[index] = string.upper(if map then map.DisplayName else name)
	end

	return table.concat(names, ", ")
end

-- Its attacks' words, each once, in its pattern's order.
function Parts.AttackWords(enemy: TData.TEnemy): { string }
	if enemy.IndexTags then return enemy.IndexTags end
	local words, seen = {}, {}
	for _, attack in enemy.Attacks do
		local word = ATTACK_WORDS[attack.Kind]
		if not word or seen[word] then continue end
		seen[word] = true
		table.insert(words, word)
	end

	return words
end

function Parts.EdgeOf(accent: Color3): Color3
	local share = Parts.EDGE_SHARE
	return Color3.new(accent.R * share, accent.G * share, accent.B * share)
end

function Parts.Label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- Seconds since the screen opened or shut, held once every gesture is over, so the clock ticking for a later
-- gesture works none of the open out again.
function Parts.Elapsed(state: Types.TIndexState): () -> number
	return derive(function(): number
		return math.min(state.Now() - state.ToggledAt(), Parts.Timing.SETTLED)
	end)
end

-- How far from its place a piece on a panel is, as a share of its travel, decelerating in after `delay`; 0 while the
-- screen shuts, when it leaves with its panel.
function Parts.Away(state: Types.TIndexState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Arrived(state.IsOpen(), elapsed(), delay)
	end)
end

-- How transparent a piece is: its fade in after `delay` (away at once, gentle onto the mark), an even fade out.
function Parts.Faded(state: Types.TIndexState, elapsed: () -> number, delay: number): () -> number
	return derive(function(): number
		return 1 - ScreenMotion.Shown(state.IsOpen(), elapsed(), delay)
	end)
end

-- Px off its place panel `order` is (ScreenMotion.Drop): dropping in after the panels before it, lifted out with
-- every panel at once.
function Parts.Drop(state: Types.TIndexState, elapsed: () -> number, order: number): () -> number
	return derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(order))
	end)
end

-- The light's travel across panel `order` as it lands.
function Parts.Landed(state: Types.TIndexState, elapsed: () -> number, order: number): () -> number
	return derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed(), ScreenMotion.PanelDelay(order))
	end)
end

-- Whether `eventId` shows as met (its reveal may still be running): met, and not held unknown for a reveal.
function Parts.IsEventShown(state: Types.TIndexState, eventId: number): boolean
	return state.EventsMet()[eventId] ~= nil and not state.EventsHidden()[eventId]
end

-- Whether `relicId` shows as found (its reveal may still be running): found, and not held unknown for a reveal.
function Parts.IsRelicShown(state: Types.TIndexState, relicId: number): boolean
	return state.RelicsFound()[relicId] ~= nil and not state.RelicsHidden()[relicId]
end

-- Whether `recipeId` shows as found (its reveal may still be running): brewed, and not held unknown for a reveal the
-- lab's NEW calls for.
function Parts.IsPotionShown(state: Types.TIndexState, recipeId: number): boolean
	local found = state.Potions()[recipeId]
	return found ~= nil and (not found.IsNew or state.PotionsRevealAt()[recipeId] ~= nil)
end

-- How far into its reveal a thing shown found is, `at` its reveal's moment (nil: none, so known). Reads the clock only
-- while the reveal is due or running: one over is told by UiClock.Now(), so a card revealed long ago is not worked out
-- again on every tick of the screen's clock.
local function revealed(state: Types.TIndexState, at: number?): number
	if not at or UiClock.Now() >= at + Parts.REVEAL_SECONDS then return 1 end
	return Progress(state.Now(), at, Parts.REVEAL_SECONDS)
end

-- How far into being known `enemyId` is: 0 unknown (never killed, or found but its reveal not played yet), 1 known,
-- and between them the reveal running.
function Parts.Known(state: Types.TIndexState, enemyId: () -> number): () -> number
	return derive(function(): number
		local id = enemyId()
		if state.Kills()[id] == nil or state.Hidden()[id] then return 0 end
		return revealed(state, state.RevealAt()[id])
	end)
end

-- The same for `eventId`: 0 until it shows as met (IsEventShown).
function Parts.EventKnown(state: Types.TIndexState, eventId: () -> number): () -> number
	return derive(function(): number
		local id = eventId()
		if not Parts.IsEventShown(state, id) then return 0 end
		return revealed(state, state.EventsRevealAt()[id])
	end)
end

-- The same for `relicId`: 0 until it shows as found (IsRelicShown).
function Parts.RelicKnown(state: Types.TIndexState, relicId: () -> number): () -> number
	return derive(function(): number
		local id = relicId()
		if not Parts.IsRelicShown(state, id) then return 0 end
		return revealed(state, state.RelicsRevealAt()[id])
	end)
end

-- The same for `recipeId`: 0 until it shows as found (IsPotionShown).
function Parts.PotionKnown(state: Types.TIndexState, recipeId: () -> number): () -> number
	return derive(function(): number
		local id = recipeId()
		if not Parts.IsPotionShown(state, id) then return 0 end
		return revealed(state, state.PotionsRevealAt()[id])
	end)
end

-- Whether a thing shown found counts yet, `at` as in revealed: once it starts coming through. A reveal over is told
-- by UiClock.Now(), as there.
local function isCounted(state: Types.TIndexState, at: number?): boolean
	return not at or UiClock.Now() >= at + Parts.REVEAL_LIT or state.Now() >= at + Parts.REVEAL_LIT
end

-- How many of `enemies` show as found now: a reveal counts once its enemy starts coming through.
function Parts.ShownCount(state: Types.TIndexState, enemies: { TData.TEnemy }): number
	local kills, hidden, revealAt = state.Kills(), state.Hidden(), state.RevealAt()
	local count = 0
	for _, enemy in enemies do
		local id = enemy.Id
		if kills[id] == nil or hidden[id] or not isCounted(state, revealAt[id]) then continue end
		count += 1
	end

	return count
end

-- How many of `category`'s things show as found now: its enemies as ShownCount counts them, or its events, recipes or
-- relics the same way.
function Parts.FoundCount(state: Types.TIndexState, category: Types.TCategory): number
	local events = category.Events
	if events then
		local met, hidden, revealAt = state.EventsMet(), state.EventsHidden(), state.EventsRevealAt()
		local count = 0
		for _, event in events do
			local id = event.Id
			if met[id] == nil or hidden[id] or not isCounted(state, revealAt[id]) then continue end
			count += 1
		end
		return count
	end
	local relics = category.Relics
	if relics then
		local found, hidden, revealAt = state.RelicsFound(), state.RelicsHidden(), state.RelicsRevealAt()
		local count = 0
		for _, relic in relics do
			local id = relic.Id
			if found[id] == nil or hidden[id] or not isCounted(state, revealAt[id]) then continue end
			count += 1
		end
		return count
	end
	local potions = category.Potions
	if not potions then return Parts.ShownCount(state, category.Enemies) end
	local revealAt = state.PotionsRevealAt()
	local count = 0
	for _, recipe in potions do
		local id = recipe.Id
		if not Parts.IsPotionShown(state, id) or not isCounted(state, revealAt[id]) then continue end
		count += 1
	end

	return count
end

local function sinceLit(state: Types.TIndexState, revealAt: () -> { [number]: number }, id: () -> number)
	return derive(function(): number?
		local at = revealAt()[id()]
		-- A reveal over is told by UiClock.Now(), as in Known.
		if not at or UiClock.Now() >= at + Parts.REVEAL_LIT + 1 then return nil end
		local since = state.Now() - at - Parts.REVEAL_LIT
		return if since >= 0 and since < 1 then since else nil
	end)
end

-- Seconds since `enemyId` started coming through its silhouette, for what its reveal throws off (a flash, a ring);
-- nil before that and once it is a second old.
function Parts.SinceLit(state: Types.TIndexState, enemyId: () -> number): () -> number?
	return sinceLit(state, state.RevealAt, enemyId)
end

-- The same for `eventId`'s mark.
function Parts.EventSinceLit(state: Types.TIndexState, eventId: () -> number): () -> number?
	return sinceLit(state, state.EventsRevealAt, eventId)
end

-- The same for `relicId`'s model.
function Parts.RelicSinceLit(state: Types.TIndexState, relicId: () -> number): () -> number?
	return sinceLit(state, state.RelicsRevealAt, relicId)
end

-- The same for `recipeId`'s bottle.
function Parts.PotionSinceLit(state: Types.TIndexState, recipeId: () -> number): () -> number?
	return sinceLit(state, state.PotionsRevealAt, recipeId)
end

-- ============================== The prizes

-- A discovery's own number on this screen, for its prize: `key` its page, `id` its record's Id there.
function Parts.PrizeKey(key: number, id: number): number
	return key * 10000 + id
end

-- `id`, a record's Id on page `key`, as the data and the network know it.
function Parts.DataId(key: number, id: number): number
	return if key == Parts.PASSIVES then id - Parts.PASSIVE_IDS else id
end

-- The other way: the record's Id on page `key` of the data's.
function Parts.RecordId(key: number, dataId: number): number
	return if key == Parts.PASSIVES then dataId + Parts.PASSIVE_IDS else dataId
end

-- What discovering `id` of page `key` pays.
function Parts.PrizesOf(key: number, id: number): { PrizesCore.TPrize }
	return IndexCore.PAGES[key].ById[Parts.DataId(key, id)].Prizes
end

function Parts.GemsOf(key: number, id: number): number
	return PrizesCore.AmountOf(Parts.PrizesOf(key, id), "Gems")
end

-- Each record of `category`, whichever kind it holds.
function Parts.RecordsOf(category: Types.TCategory): { any }
	return category.Events or category.Potions or category.Relics or category.Enemies
end

-- Whether `id` of page `key` is discovered, its reveal played or not.
local function isDiscovered(state: Types.TIndexState, key: number, id: number): boolean
	if key == Parts.EVENTS then return state.EventsMet()[id] ~= nil end
	if key == Parts.POTIONS then return state.Potions()[id] ~= nil end
	if Parts.IsRelicPage(key) then return state.RelicsFound()[id] ~= nil end
	return state.Kills()[id] ~= nil
end

-- Whether what `id` of page `key` pays is still to be claimed or still to be earned: never once claimed, nor while the
-- server has not said what is.
function Parts.IsOwed(state: Types.TIndexState, key: number, id: number): boolean
	local claimed = state.Claimed()
	return claimed ~= nil and state.IsPaying() and not claimed[Parts.PrizeKey(key, id)]
end

-- Whether it waits to be paid: discovered, and not paid yet.
function Parts.IsReady(state: Types.TIndexState, key: number, id: number): boolean
	return Parts.IsOwed(state, key, id) and isDiscovered(state, key, id)
end

-- How many prizes of page `key` wait to be paid, and their Gems.
function Parts.ReadyOf(state: Types.TIndexState, key: number): (number, number)
	local count, gems = 0, 0
	for _, record in Parts.RecordsOf(Parts.CATEGORIES[key]) do
		if not Parts.IsReady(state, key, record.Id) then continue end
		count += 1
		gems += Parts.GemsOf(key, record.Id)
	end

	return count, gems
end

-- The Gems waiting on every page but the one on show, which pays its own: what CLAIM ALL is for.
function Parts.ElsewhereGems(state: Types.TIndexState): number
	local open = state.Category()
	local total = 0
	for key in Parts.CATEGORIES do
		if key == open then continue end
		local _, gems = Parts.ReadyOf(state, key)
		total += gems
	end

	return total
end

-- The Id of the record on the stage on the page on show.
function Parts.SelectedId(state: Types.TIndexState): number
	local key = state.Category()
	if key == Parts.EVENTS then return state.SelectedEvent() end
	if key == Parts.POTIONS then return state.SelectedPotion() end
	if Parts.IsRelicPage(key) then return state.SelectedRelic() end
	return state.Selected()
end

-- The Gems of page `key`'s own prize still to be earned: its achievements' not finished yet.
function Parts.PageGems(state: Types.TIndexState, key: number): number
	local gems = 0
	for _, name in IndexCore.PAGES[key].Achievements do
		if not state.IsFinished(name) then
			gems += PrizesCore.AmountOf(AchievementsCore.ByName[name].Prizes, "Gems")
		end
	end

	return gems
end

-- Seconds since the claim of `prizeKey` struck (under 0 while it is still to), nil with none or one long over, told by
-- UiClock.Now() as a reveal is.
function Parts.SinceStrike(state: Types.TIndexState, prizeKey: number | () -> number): () -> number?
	return derive(function(): number?
		local at = state.Strikes()[if type(prizeKey) == "function" then prizeKey() else prizeKey]
		if not at or UiClock.Now() >= at + Parts.Timing.STRIKE then return nil end
		return state.Now() - at
	end)
end

-- 0 to 1 over `seconds` of `since` (SinceLit), and `rest` while there is none.
function Parts.Over(since: () -> number?, seconds: number, rest: number): () -> number
	return derive(function(): number
		local at = since()
		return if at and at >= 0 then math.clamp(at / seconds, 0, 1) else rest
	end)
end

-- 1 falling to 0 over `seconds` of `since` (SinceLit), and 0 while there is none: a flash.
function Parts.Fading(since: () -> number?, seconds: number): () -> number
	return derive(function(): number
		local at = since()
		return if at and at >= 0 then 1 - math.clamp(at / seconds, 0, 1) else 0
	end)
end

-- A pop (for a UIScale), struck by `size` as what `since` tells of starts (SinceLit, SinceStrike).
function Parts.Popped(since: () -> number?, size: number, period: number, damping: number): () -> number
	local pop, strike = Hand.Kick(period, damping)
	local hasStarted = derive(function(): boolean
		local at = since()
		return at ~= nil and at >= 0
	end)
	vide.effect(function()
		if not hasStarted() then return end
		vide.untrack(function()
			strike(size)
		end)
	end)

	return pop
end

-- A number's punch (for a UIScale), struck by `size` each time `count` goes up. `key`, when given, is what the number
-- counts (a page): a change of it is a new number, not a rise.
function Parts.Punched(count: () -> number, size: number, key: (() -> any)?): () -> number
	local punch, strike = Hand.Kick(Parts.Timing.COUNT_PERIOD, Parts.Timing.COUNT_DAMPING)
	local last, lastKey = nil, nil
	vide.effect(function()
		local current = count()
		local currentKey = if key then key() else nil
		vide.untrack(function()
			if last and currentKey == lastKey and current > last then strike(size) end
			last, lastKey = current, currentKey
		end)
	end)

	return punch
end

-- A reveal's halves out of Known: how white the silhouette has burned, and how far the enemy has come through. The
-- padlock opening before them is the card's own (Grid).
function Parts.Burned(known: () -> number): () -> number
	return function(): number
		local seconds = known() * Parts.REVEAL_SECONDS - Parts.Timing.REVEAL_UNLOCK
		return math.clamp(seconds / Parts.Timing.REVEAL_WHITE, 0, 1)
	end
end

function Parts.Lit(known: () -> number): () -> number
	return function(): number
		local seconds = known() * Parts.REVEAL_SECONDS - Parts.REVEAL_LIT
		return math.clamp(seconds / Parts.Timing.REVEAL_CROSS, 0, 1)
	end
end

-- One ring thrown out of a piece: its own outline grown `reach` px off it and fading as `t` runs 0 to 1. Out of the
-- renderer at rest. `props` are its own; size it to the piece.
function Parts.Burst(t: () -> number, reach: number, color: any, corner: UDim, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Burst",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = function()
			local grow = math.round(reach * Motion.Out(t()))
			return UDim2.new(1, 2 * grow, 1, 2 * grow)
		end,
		BackgroundTransparency = 1,
		Visible = function()
			local at = t()
			return at > 0 and at < 1
		end,
		create("UICorner")({ CornerRadius = corner }),
		create("UIStroke")({ Color = color, Thickness = 3, Transparency = t }),
		props,
	})
end

return Parts
