-- The index in the lobby: each player's discoveries, the run's events they have met and the relics they have found told
-- to their screen (Index.Sync, Index.EventsSync, Index.RelicsSync), their reveals marked as played, and the `index`
-- console command that edits them and the lab's found recipes (the POTIONS page) for a test.
-- Discoveries, kills and finds are counted in the Game place (its IndexService); here they are only read.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EEventsIds = require(ReplicatedStorage.Types.Enums.Data.EEventsIds)
local EPotionsIds = require(ReplicatedStorage.Types.Enums.Data.EPotionsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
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

local function sendRelics(player: Player, profile: TProfile.TProfile)
	local ids, found, isNew = {}, {}, {}
	local count = 0
	local relics = profile.Relics or {}
	for _, relic in DataCore.Relics.All do
		local entry = relics[relic.Name]
		if not entry then continue end
		count += 1
		ids[count] = relic.Id
		found[count] = entry.Found
		isNew[count] = entry.IsNew == true
	end

	ServerNetworkIndex.RelicsSync.Fire(player, ids, found, isNew)
end

-- What a command names, by kind.
type TTargets = {
	Enemies: { TData.TEnemy },
	Potions: { TData.TPotion },
	Events: { TData.TEvent },
	Relics: { TData.TRelic },
}

-- What a command names: everything for "all", a whole page for "enemies", "potions", "events" or "relics", else each
-- whose EEnemiesIds, EPotionsIds, EEventsIds or ERelicsIds key it is in lower case (the Gold Zombie is an enemy and an
-- event).
local function named(target: string): TTargets
	local all = DataCore
	if target == "all" then
		return { Enemies = all.Enemies.All, Potions = all.Potions.All, Events = all.Events.All, Relics = all.Relics.All }
	end
	if target == "enemies" then return { Enemies = all.Enemies.All, Potions = {}, Events = {}, Relics = {} } end
	if target == "potions" then return { Enemies = {}, Potions = all.Potions.All, Events = {}, Relics = {} } end
	if target == "events" then return { Enemies = {}, Potions = {}, Events = all.Events.All, Relics = {} } end
	if target == "relics" then return { Enemies = {}, Potions = {}, Events = {}, Relics = all.Relics.All } end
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
	}
end

local function none(): nil
	return nil
end

-- Changes the executor's entry (by Name, nil when not found, to the new one or nil) of each enemy `target` names with
-- `changeEnemy`, of each recipe with `changePotion`, of each event with `changeEvent` and of each relic with
-- `changeRelic`. The enemies, the events and the relics are sent here, so an open screen plays what changed; the
-- recipes are the lab's (Mutation.Found), which MutationService sends on any write. Returns how many it touched.
local function edit(
	target: string,
	changeEnemy: (entry: TProfile.TIndexEntry?) -> TProfile.TIndexEntry?,
	changePotion: ((found: TProfile.TPotionFound?) -> TProfile.TPotionFound?)?,
	changeEvent: ((entry: TProfile.TEventEntry?) -> TProfile.TEventEntry?)?,
	changeRelic: ((entry: TProfile.TRelicEntry?) -> TProfile.TRelicEntry?)?
): number
	local player = commandContext.Player()
	local targets = named(target)
	local enemies = targets.Enemies
	local potions: { TData.TPotion } = if changePotion then targets.Potions else {}
	local events: { TData.TEvent } = if changeEvent then targets.Events else {}
	local relics: { TData.TRelic } = if changeRelic then targets.Relics else {}
	local count = #enemies + #potions + #events + #relics
	if not player or count == 0 then return 0 end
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
	return count
end

local function registerIndex()
	Conch.register("index", {
		permissions = { PERMISSION_DEV },
		description = "Test the index: discover or forget what it shows, replay the reveals, or set kills.",
		arguments = function()
			return args.overload({
				{
					description = "Discover everything, a page, or one enemy, potion, event or relic: each one new is revealed",
					arguments = {
						args.literal("discover"),
						CommandTypes.indexTarget(
							"name",
							"The enemy, potion, event or relic, enemies, potions, events, relics or all."
						),
					},
				},
				{
					description = "Forget everything, a page, or one enemy, potion, event or relic, as if never met",
					arguments = {
						args.literal("forget"),
						CommandTypes.indexTarget(
							"name",
							"The enemy, potion, event or relic, enemies, potions, events, relics or all."
						),
					},
				},
				{
					description = "Show every found enemy, potion, event and relic as just found, so each reveal plays again",
					arguments = { args.literal("replay") },
				},
				{
					description = "Set how many of an enemy you have defeated (it is discovered if it was not)",
					arguments = {
						args.literal("kills"),
						CommandTypes.enemyName("name", "The enemy."),
						CommandTypes.amount("amount", "How many defeated."),
					},
				},
			})
		end,
		callback = function(action: string, target: string?, amount: number?)
			if action == "discover" then
				local count = edit(target or "all", function(entry)
					return entry or { Kills = 0, IsNew = true }
				end, function(found)
					return found or { Brewed = 1, IsNew = true }
				end, function(entry)
					return entry or { Met = 1, IsNew = true }
				end, function(entry)
					return entry or { Found = 1, IsNew = true }
				end)
				commandContext.Log("normal", `Discovered {count}: open the index to see them revealed.`)
			elseif action == "forget" then
				local count = edit(target or "all", none, none, none, none)
				commandContext.Log("normal", `Forgot {count}.`)
			elseif action == "replay" then
				local count = edit("all", function(entry)
					return if entry then { Kills = entry.Kills, IsNew = true } else nil
				end, function(found)
					return if found then { Brewed = found.Brewed, IsNew = true } else nil
				end, function(entry)
					return if entry then { Met = entry.Met, Completed = entry.Completed, IsNew = true } else nil
				end, function(entry)
					return if entry then { Found = entry.Found, IsNew = true } else nil
				end)
				commandContext.Log("normal", `Everything found is new again ({count} checked): open the index.`)
			elseif action == "kills" then
				local kills = math.max(math.floor(amount or 0), 0)
				local count = edit(target or "", function(entry)
					return { Kills = kills, IsNew = if entry then entry.IsNew else true }
				end)
				if count == 0 then
					commandContext.Log("error", `Unknown enemy: {target}`)
				else
					commandContext.Log("normal", `{target} defeated: {kills}.`)
				end
			end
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
end :: TPlayerEvents.OnDataLoaded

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
	DatabaseService.Update(player, function(profile)
		local relics = profile.Relics
		if not relics then return false end
		local hasChanged = false
		for _, relicId in relicIds do
			local relic = DataCore.Relics.ById[relicId]
			local entry = if relic then relics[relic.Name] else nil
			if not entry or not entry.IsNew then continue end
			entry.IsNew = nil
			hasChanged = true
		end
		return hasChanged
	end)
end)

return Ignis.Register(IndexService)
