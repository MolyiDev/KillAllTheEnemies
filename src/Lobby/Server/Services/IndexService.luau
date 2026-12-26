-- The index in the lobby: each player's discoveries, the run's events they have met, the relics they have found and the
-- passives they have taken told to their screen (Index.Sync, Index.EventsSync, Index.RelicsSync, Index.PassivesSync),
-- their reveals marked as played, each discovery's prize paid once, a page or the whole index at a time (IndexCore),
-- and the `index` console command that edits them and the lab's found recipes (the POTIONS page) for a test.
-- Discoveries, kills and finds are counted in the Game place (its IndexService); here they are only read.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local IndexCore = require(ReplicatedStorage.GlobalShared.Core.IndexCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkIndex = NetworkMeta.Server.Index
local ClientNetworkIndex = NetworkMeta.Client.Index
local args = Conch.args

local PERMISSION_DEV = "command.dev"

local IndexService = {}

local function send(player: Player, profile: TProfile.TProfile)
	local ids, kills, isNew = {}, {}, {}
	local count = 0
	local index = profile.Index or {}
	-- By the data rather than the saved keys: a type taken out of the game is not on the wire.
	for _, enemy in DataCore.Enemies.All do
		local entry = index[enemy.Name]
		if not entry then continue end
		count += 1
		ids[count] = enemy.Id
		kills[count] = entry.Kills
		isNew[count] = entry.IsNew == true
	end

	ServerNetworkIndex.Sync.Fire(player, ids, kills, isNew)
end

local function sendEvents(player: Player, profile: TProfile.TProfile)
	local ids, met, completed, isNew = {}, {}, {}, {}
	local count = 0
	local events = profile.Events or {}
	for _, event in DataCore.Events.All do
		local entry = events[event.Name]
		if not entry then continue end
		count += 1
		ids[count] = event.Id
		met[count] = entry.Met
		completed[count] = entry.Completed or 0
		isNew[count] = entry.IsNew == true
	end

	ServerNetworkIndex.EventsSync.Fire(player, ids, met, completed, isNew)
end

type TFoundEntries = { [string]: { Found: number, IsNew: boolean? } }

-- What a RelicsSync or PassivesSync carries: each of `all` found (by Name in `entries`), its Id, how many times, and
-- whether it is still to be shown found. By the data rather than the saved keys, as send's.
local function foundOf(
	all: { { Id: number, Name: string } },
	entries: TFoundEntries?
): ({ number }, { number }, { boolean })
	local ids, found, isNew = {}, {}, {}
	local count = 0
	for _, data in all do
		local entry = if entries then entries[data.Name] else nil
		if not entry then continue end
		count += 1
		ids[count] = data.Id
		found[count] = entry.Found
		isNew[count] = entry.IsNew == true
	end

	return ids, found, isNew
end

local function sendRelics(player: Player, profile: TProfile.TProfile)
	ServerNetworkIndex.RelicsSync.Fire(player, foundOf(DataCore.Relics.All, profile.Relics))
end

local function sendPassives(player: Player, profile: TProfile.TProfile)
	ServerNetworkIndex.PassivesSync.Fire(player, foundOf(DataCore.Upgrades.All, profile.Passives))
end

-- `entries` as the wire carries them: the page and the data Id of each.
local function onWire(entries: { IndexCore.TEntry }): ({ number }, { number })
	local pages, ids = table.create(#entries), table.create(#entries)
	for index, entry in entries do
		pages[index], ids[index] = entry.Page, entry.Id
	end

	return pages, ids
end

local function sendClaimed(player: Player, profile: TProfile.TProfile)
	local claimed = profile.IndexClaimed or {}
	local entries = {}
	for _, page in IndexCore.PAGES do
		for _, entry in page.Entries do
			if claimed[entry.Key] then table.insert(entries, entry) end
		end
	end

	ServerNetworkIndex.ClaimedSync.Fire(player, onWire(entries))
end

-- Clears the reveal flag off each of `dataIds`'s entries (`entriesOf` the profile's Relics or Passives), as Seen does
-- off the enemies'.
local function markSeen(
	player: Player,
	entriesOf: (profile: TProfile.TProfile) -> TFoundEntries?,
	byId: { [number]: { Name: string } },
	dataIds: { number }
)
	DatabaseService.Update(player, function(profile)
		local entries = entriesOf(profile)
		if not entries then return false end
		local hasChanged = false
		for _, dataId in dataIds do
			local data = byId[dataId]
			local entry = if data then entries[data.Name] else nil
			if not entry or not entry.IsNew then continue end
			entry.IsNew = nil
			hasChanged = true
		end
		return hasChanged
	end)
end

-- What a command names, by kind.
type TTargets = {
	Enemies: { TData.TEnemy },
	Potions: { TData.TPotion },
	Events: { TData.TEvent },
	Relics: { TData.TRelic },
	Passives: { TData.TUpgrade },
}

-- Every enemy but the bosses the index does not list (IndexCore: the plain T-Rex, whom no mission brings).
local function allEnemies(): { TData.TEnemy }
	local list = {}
	for _, enemy in DataCore.Enemies.All do
		if not enemy.IsBoss or IndexCore.ByName.Bosses.ById[enemy.Id] then table.insert(list, enemy) end
	end

	return list
end

-- What a command names: everything for "all", a whole page for "enemies", "potions", "events", "relics" or "passives",
-- else each whose EEnemiesIds, EPotionsIds, EEventsIds, ERelicsIds or EUpgradesIds key it is in lower case (the Gold
-- Zombie is an enemy and an event).
local function named(target: string): TTargets
	local all = DataCore
	if target == "all" then
		return {
			Enemies = allEnemies(),
			Potions = all.Potions.All,
			Events = all.Events.All,
			Relics = all.Relics.All,
			Passives = all.Upgrades.All,
		}
	end
	local pages: { [string]: TTargets } = {
		enemies = { Enemies = allEnemies(), Potions = {}, Events = {}, Relics = {}, Passives = {} },
		potions = { Enemies = {}, Potions = all.Potions.All, Events = {}, Relics = {}, Passives = {} },
		events = { Enemies = {}, Potions = {}, Events = all.Events.All, Relics = {}, Passives = {} },
		relics = { Enemies = {}, Potions = {}, Events = {}, Relics = all.Relics.All, Passives = {} },
		passives = { Enemies = {}, Potions = {}, Events = {}, Relics = {}, Passives = all.Upgrades.All },
	}
	if pages[target] then return pages[target] end
	local function find<T>(ids: { [string]: number }, byId: { [number]: T }): { T }
		for key, id in ids do
			if string.lower(key) == target and byId[id] then return { byId[id] } end
		end
		return {}
	end

	return {
		Enemies = find(EEnemiesIds :: any, all.Enemies.ById),
		Potions = find(EPotionsIds :: any, all.Potions.ById),
		Events = find(EEventsIds :: any, all.Events.ById),
		Relics = find(ERelicsIds :: any, all.Relics.ById),
		Passives = find(EUpgradesIds :: any, all.Upgrades.ById),
	}
end

local function none(): nil
	return nil
end

-- Changes `player`'s entry (by Name, nil when not found, to the new one or nil) of each enemy `target` names with
-- `changeEnemy`, of each recipe with `changePotion`, of each event with `changeEvent`, of each relic with `changeRelic`
-- and of each passive with `changePassive`. The enemies, the events, the relics and the passives are sent here, so an
-- open screen plays what changed; the recipes are the lab's (Mutation.Found), which MutationService sends on any write.
-- Returns how many it touched.
local function edit(
	player: Player,
	target: string,
	changeEnemy: (entry: TProfile.TIndexEntry?) -> TProfile.TIndexEntry?,
	changePotion: ((found: TProfile.TPotionFound?) -> TProfile.TPotionFound?)?,
	changeEvent: ((entry: TProfile.TEventEntry?) -> TProfile.TEventEntry?)?,
	changeRelic: ((entry: TProfile.TRelicEntry?) -> TProfile.TRelicEntry?)?,
	changePassive: ((entry: TProfile.TPassiveEntry?) -> TProfile.TPassiveEntry?)?
): number
	local targets = named(target)
	local enemies = targets.Enemies
	local potions: { TData.TPotion } = if changePotion then targets.Potions else {}
	local events: { TData.TEvent } = if changeEvent then targets.Events else {}
	local relics: { TData.TRelic } = if changeRelic then targets.Relics else {}
	local passives: { TData.TUpgrade } = if changePassive then targets.Passives else {}
	local count = #enemies + #potions + #events + #relics + #passives
	if count == 0 or not DatabaseService.Get(player) then return 0 end
	DatabaseService.Update(player, function(profile)
		local index = profile.Index or {}
		for _, enemy in enemies do
			index[enemy.Name] = changeEnemy(index[enemy.Name])
		end
		profile.Index = if next(index) then index else nil
		if changeEvent and #events > 0 then
			local met = profile.Events or {}
			for _, event in events do
				met[event.Name] = changeEvent(met[event.Name])
			end
			profile.Events = if next(met) then met else nil
		end
		if changeRelic and #relics > 0 then
			local found = profile.Relics or {}
			for _, relic in relics do
				found[relic.Name] = changeRelic(found[relic.Name])
			end
			profile.Relics = if next(found) then found else nil
		end
		if changePassive and #passives > 0 then
			local taken = profile.Passives or {}
			for _, upgrade in passives do
				taken[upgrade.Name] = changePassive(taken[upgrade.Name])
			end
			profile.Passives = if next(taken) then taken else nil
		end
		if not changePotion or #potions == 0 then return true end
		local mutation = profile.Mutation or PotionsCore.Empty()
		local found: { [string]: TProfile.TPotionFound? } = mutation.Found
		for _, potion in potions do
			found[potion.Name] = changePotion(found[potion.Name])
		end
		profile.Mutation = mutation
		return true
	end)

	local profile = DatabaseService.Get(player)
	if profile and #enemies > 0 then send(player, profile) end
	if profile and #events > 0 then sendEvents(player, profile) end
	if profile and #relics > 0 then sendRelics(player, profile) end
	if profile and #passives > 0 then sendPassives(player, profile) end
	return count
end

-- What `index discover`, `forget` and `replay` do to one player's: how many it touched.
local function discover(player: Player, target: string): number
	return edit(player, target, function(entry)
		return entry or { Kills = 0, IsNew = true }
	end, function(found)
		return found or { Brewed = 1, IsNew = true }
	end, function(entry)
		return entry or { Met = 1, IsNew = true }
	end, function(entry)
		return entry or { Found = 1, IsNew = true }
	end, function(entry)
		return entry or { Found = 1, IsNew = true }
	end)
end

local function forget(player: Player, target: string): number
	return edit(player, target, none, none, none, none, none)
end

local function replay(player: Player): number
	return edit(player, "all", function(entry)
		return if entry then { Kills = entry.Kills, IsNew = true } else nil
	end, function(found)
		return if found then { Brewed = found.Brewed, IsNew = true } else nil
	end, function(entry)
		return if entry then { Met = entry.Met, Completed = entry.Completed, IsNew = true } else nil
	end, function(entry)
		return if entry then { Found = entry.Found, IsNew = true } else nil
	end, function(entry)
		return if entry then { Found = entry.Found, IsNew = true } else nil
	end)
end

local function unclaim(player: Player): number
	local isDone = DatabaseService.Update(player, function(profile)
		profile.IndexClaimed = nil
		return true
	end)
	local profile = DatabaseService.Get(player)
	if isDone and profile then sendClaimed(player, profile) end

	return if isDone then 1 else 0
end

local function registerIndex()
	Conch.register("index", {
		permissions = { PERMISSION_DEV },
		description = "Test the index: discover or forget what it shows, replay the reveals, or set kills.",
		arguments = function()
			return args.overload({
				{
					description = "Discover everything, a page, or one enemy, potion, event, relic or passive: each one new is revealed",
					arguments = {
						args.literal("discover"),
						CommandTypes.indexTarget(
							"name",
							"The enemy, potion, event, relic or passive, enemies, potions, events, relics, passives or all."
						),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Forget everything, a page, or one enemy, potion, event, relic or passive, as if never met",
					arguments = {
						args.literal("forget"),
						CommandTypes.indexTarget(
							"name",
							"The enemy, potion, event, relic or passive, enemies, potions, events, relics, passives or all."
						),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Show every found enemy, potion, event, relic and passive as just found, so each reveal plays again",
					arguments = { args.literal("replay"), CommandTypes.whoOrYou() },
				},
				{
					description = "Forget every prize paid, so each page pays again as it is looked at",
					arguments = { args.literal("unclaim"), CommandTypes.whoOrYou() },
				},
				{
					description = "Set how many of an enemy you have defeated (it is discovered if it was not)",
					arguments = {
						args.literal("kills"),
						CommandTypes.enemyName("name", "The enemy."),
						CommandTypes.amount("amount", "How many defeated."),
						CommandTypes.whoOrYou(),
					},
				},
			})
		end,
		-- Who it is for comes last: after what is named, and the kills' number.
		callback = function(action: string, ...: any)
			local values = { ... }
			local takesName = action ~= "replay" and action ~= "unclaim"
			local target: string = if takesName then values[1] else "all"
			local who: string? = values[if action == "kills" then 3 elseif takesName then 2 else 1]
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end

			local kills = if action == "kills" then math.max(math.floor(values[2]), 0) else 0
			local count = 0
			local changed = {}
			for _, player in targets do
				local touched = if action == "discover"
					then discover(player, target)
					elseif action == "forget" then forget(player, target)
					elseif action == "replay" then replay(player)
					elseif action == "unclaim" then unclaim(player)
					else edit(player, target, function(entry)
						return { Kills = kills, IsNew = if entry then entry.IsNew else true }
					end)
				if touched == 0 then continue end
				count = math.max(count, touched)
				table.insert(changed, player)
			end
			if #changed == 0 then
				commandContext.Log("error", `Nothing called {target} is in the index, or their profile is loading.`)
				return
			end

			local names = commandTargets.Names(changed)
			commandContext.Log(
				"normal",
				if action == "discover"
					then `Discovered {count} for {names}: the index reveals them.`
					elseif action == "forget" then `Forgot {count} for {names}.`
					elseif action == "replay" then `Everything found is new again for {names}: open the index.`
					elseif action == "unclaim" then `Every prize found waits again for {names}: open the index.`
					else `{target} defeated by {names}: {kills}.`
			)
		end,
	})
end

IndexService.OnStart = function()
	registerIndex()
end

IndexService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	send(player, profile)
	sendEvents(player, profile)
	sendRelics(player, profile)
	sendPassives(player, profile)
	sendClaimed(player, profile)
end :: TPlayerEvents.OnDataLoaded

-- It needs no character: the prizes are the player's own, paid in the menu. What waits is worked out from the profile
-- alone, once before the write (a page with nothing on it costs no copy of the profile) and again inside it.
ClientNetworkIndex.Claim.On(function(player: Player, page: number)
	local paid: { IndexCore.TEntry } = {}
	local current = DatabaseService.Get(player)
	if current and SwitchesCore.IsSystemOn(ESystems.IndexPrizes) and #IndexCore.ReadyOf(current, page) > 0 then
		DatabaseService.Update(player, function(profile)
			local ready = IndexCore.ReadyOf(profile, page)
			if #ready == 0 then return false end
			local claimed = profile.IndexClaimed or {}
			local lists = table.create(#ready)
			for index, entry in ready do
				claimed[entry.Key] = true
				lists[index] = entry.Prizes
			end
			profile.IndexClaimed = claimed
			prizes.Grant(profile, PrizesCore.Merge(lists))
			AnalyticsEventsService.SetSource(profile, EEconomySources.Index)
			paid = ready
			return true
		end)
	end

	-- Refused, the screen is told what was paid as it stands, so one that asked for nothing is put right.
	if #paid == 0 and current then sendClaimed(player, current) end
	ServerNetworkIndex.Claimed.Fire(player, onWire(paid))
end)

-- Only flags the profile already holds are cleared, so a made-up id changes nothing. The screen has already shown the
-- reveal, so nothing is sent back.
ClientNetworkIndex.Seen.On(function(player: Player, enemyIds: { number })
	DatabaseService.Update(player, function(profile)
		local index = profile.Index
		if not index then return false end
		local hasChanged = false
		for _, enemyId in enemyIds do
			local enemy = DataCore.Enemies.ById[enemyId]
			local entry = if enemy then index[enemy.Name] else nil
			if not entry or not entry.IsNew then continue end
			entry.IsNew = nil
			hasChanged = true
		end
		return hasChanged
	end)
end)

-- As Seen, for the events met.
ClientNetworkIndex.EventsSeen.On(function(player: Player, eventIds: { number })
	DatabaseService.Update(player, function(profile)
		local events = profile.Events
		if not events then return false end
		local hasChanged = false
		for _, eventId in eventIds do
			local event = DataCore.Events.ById[eventId]
			local entry = if event then events[event.Name] else nil
			if not entry or not entry.IsNew then continue end
			entry.IsNew = nil
			hasChanged = true
		end
		return hasChanged
	end)
end)

-- As Seen, for the relics found.
ClientNetworkIndex.RelicsSeen.On(function(player: Player, relicIds: { number })
	markSeen(player, function(profile)
		return profile.Relics
	end, DataCore.Relics.ById, relicIds)
end)

-- As Seen, for the passives taken.
ClientNetworkIndex.PassivesSeen.On(function(player: Player, upgradeIds: { number })
	markSeen(player, function(profile)
		return profile.Passives
	end, DataCore.Upgrades.ById, upgradeIds)
end)

return Ignis.Register(IndexService)
