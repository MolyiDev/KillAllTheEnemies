-- The lobby's console commands. Every one needs the developer permission, which GlobalCommandsService gives by group
-- rank (everybody in Studio and the test places).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local ClassesService = require(script.Parent.ClassesService)
local LoadoutService = require(script.Parent.LoadoutService)
local LobbyService = require(script.Parent.LobbyService)
local RangeService = require(script.Parent.RangeService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local SaveCommandsService = require(ServerScriptService.GlobalServer.Services.SaveCommandsService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local savedThings = require(ServerScriptService.GlobalServer.Utils.savedThings)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local args = Conch.args

local CommandsService = {}

local PERMISSION_DEV = "command.dev"
local ALL = "all"

-- The gives and clears below change the profile's draft only: `commit` writes and saves them, so a command that does
-- several is still one write and one save.

-- The name of what `target` (an ids enum's key, lowercased) is in its data; nil for "all" or none of them.
local function nameOf(ids: any, collection: any, target: string?): string?
	for key, id in ids :: { [string]: number } do
		local data = collection.ById[id]
		if data and string.lower(key) == target then return data.Name end
	end

	return nil
end

-- Back to a new player's loadout: the starters, nothing upgraded, nothing on the back.
local function clearGuns(profile: TProfile.TProfile)
	profile.Loadout = { Owned = {}, Equipped = {} }
end

-- Owns the skin named `look`, whatever its case, of the gun named `target` (a lowercased EWeaponsIds key) and holds the
-- gun in it; for nil, holds it in its own look again.
local function skinGun(target: string, look: string?)
	local player = commandContext.Player()
	local gun: TData.TGun? = nil
	for name, gunId in EWeaponsIds :: { [string]: number } do
		if string.lower(name) == target then gun = DataCore.Weapons.ById[gunId] end
	end
	if not player or not gun then return end

	local number = 0
	for index, skin in gun.Skins or {} do
		if look and string.lower(skin.Name) == string.lower(look) then number = index end
	end
	if look and number == 0 then
		commandContext.Log("error", `{gun.Name} has no skin named {look}.`)
		return
	end

	local hasChanged = LoadoutService.GiveLook(player, gun, number)
	if hasChanged then LoadoutService.Sync(player) end
	commandContext.Log("normal", if hasChanged then `{gun.Name}: {look or "its own look"}.` else "Nothing changed.")
end

-- Back to a new player's classes (DatabaseService's default): Human only, picked, nothing upgraded.
local function clearClasses(profile: TProfile.TProfile)
	profile.OwnedClasses = { EClassesIds.Human }
	profile.SelectedClass = EClassesIds.Human
	profile.AbilityLevels = nil
end

-- Every piece, without the boss drop's reveal that `gear give` plays. Returns how many were new.
local function giveEquipment(profile: TProfile.TProfile): number
	local save = profile.Equipment or DatabaseService.DeepClone(EquipmentCore.EMPTY)
	local given = 0
	for _, item in DataCore.Equipment.Every do
		if EquipmentCore.IsOwned(save, item) then continue end
		save.Owned[item.Name] = true
		given += 1
	end
	profile.Equipment = save

	return given
end

local function clearEquipment(profile: TProfile.TProfile)
	profile.Equipment = nil
end

local function syncGuns(player: Player)
	RangeService.LoadoutChanged(player)
	LoadoutService.Sync(player)
end

-- The classes screen's levels and owned classes, and the class worn.
local function syncClasses(player: Player)
	ClassesService.Sync(player)
	ClassesService.SyncEquipped(player)
end

local function syncAll(player: Player)
	syncGuns(player)
	syncClasses(player)
	EquipmentService.Reload(player)
end

-- Runs `mutate` on the runner's own profile as one write and one save, then `sync` (when the change needs one) sends
-- their screens what changed. False, with the error logged, when their profile is not loaded. A gift, which may be for
-- others, goes through commandSaves.
local function commit(
	mutate: (profile: TProfile.TProfile, player: Player) -> (),
	sync: ((player: Player) -> ())?
): boolean
	local player = commandContext.Player()
	if
		not player
		or not DatabaseService.Update(player, function(profile)
			AnalyticsEventsService.SetSource(profile, EEconomySources.Console)
			mutate(profile, player)
		end)
	then
		commandContext.Log("error", "Your profile is not loaded.")
		return false
	end

	if sync then sync(player) end
	return true
end

-- What a give of `what` (its name, or nil for several things) came to, in the console.
local function tellGiven(written: { Player }, given: number, what: string?, plural: string)
	if #written == 0 then return end
	local names = commandTargets.Names(written)
	if given == 0 then
		commandContext.Log("error", `Nothing new for {names}: owned already.`)
		return
	end
	local said = what or tostring(given) .. " " .. plural
	commandContext.Log("normal", `Gave {said} to {names}.`)
end

local function clearAll(profile: TProfile.TProfile)
	clearGuns(profile)
	clearClasses(profile)
	clearEquipment(profile)
end

-- `weapon give <weapon|all>` owns weapons at the top level; `weapon clear` takes the loadout back to a new player's;
-- `weapon skin <weapon> [look]` owns one of a weapon's skins (TData.TGunSkin) and holds the weapon in it, or holds it in its
-- own look without one.
local function registerWeapon()
	Conch.register("weapon", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself weapons at the top level, clear the loadout, or wear a skin (the match holds them).",
		arguments = function()
			return args.overload({
				{
					description = "Give a weapon, or all",
					arguments = {
						args.literal("give"),
						CommandTypes.weaponOrAll("weapon", "The weapon, or all."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Clear your weapons",
					arguments = { args.literal("clear") },
				},
				{
					description = "Own one of a weapon's skins and hold it in it, or hold it in its own look",
					arguments = {
						args.literal("skin"),
						CommandTypes.weaponName("weapon", "The weapon."),
						args.optional(
							CommandTypes.weaponLook("look", "The skin's name (the weapon's own look without one).")
						),
					},
				},
			})
		end,
		-- The last argument is the skin's name, or who a weapon is given to.
		callback = function(verb: string, target: string?, lookOrWho: string?)
			if verb == "clear" then
				if commit(clearGuns, syncGuns) then commandContext.Log("normal", "Weapons cleared.") end
				return
			end

			if verb == "skin" then
				skinGun(target or "", lookOrWho)
				return
			end

			local guns = savedThings.GunsNamed(target or ALL)
			local written, given = commandSaves.Write(lookOrWho, function(profile)
				return savedThings.GiveGuns(profile, guns)
			end, syncGuns)
			tellGiven(written, given, nameOf(EWeaponsIds, DataCore.Weapons, target), "weapons")
		end,
	})
end

-- `classes give <class|all>` owns classes with every ability at the top level; `classes pick <class>` owns one and
-- plays as it (the classes screen cannot pick one yet); `classes clear` takes them back to a new player's.
local function registerClasses()
	Conch.register("classes", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself classes with every ability at the top level, play as one, or clear them back to a new player's.",
		arguments = function()
			return args.overload({
				{
					description = "Give a class, or all",
					arguments = {
						args.literal("give"),
						CommandTypes.classOrAll("class", "The class, or all."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Play as a class (given first)",
					arguments = { args.literal("pick"), CommandTypes.className("class", "The class.") },
				},
				{
					description = "Clear your classes",
					arguments = { args.literal("clear") },
				},
			})
		end,
		callback = function(verb: string, target: string?, who: string?)
			if verb == "clear" then
				if commit(clearClasses, syncClasses) then commandContext.Log("normal", "Classes cleared.") end
				return
			end
			if verb == "pick" then
				local picked: number? = nil
				for name, classId in EClassesIds :: { [string]: number } do
					if string.lower(name) == target then picked = classId end
				end
				if not picked or not DataCore.Classes.ById[picked] then
					commandContext.Log("error", `No class {target}.`)
					return
				end
				local classId: number = picked
				local isDone = commit(function(profile)
					savedThings.GiveClasses(profile, savedThings.ClassesNamed(target :: string))
					profile.SelectedClass = classId
				end, syncClasses)
				if isDone then commandContext.Log("normal", `Playing as {target}.`) end
				return
			end

			local classes = savedThings.ClassesNamed(target or ALL)
			local written, given = commandSaves.Write(who, function(profile)
				return savedThings.GiveClasses(profile, classes)
			end, ClassesService.Sync)
			tellGiven(written, given, nameOf(EClassesIds, DataCore.Classes, target), "classes")
		end,
	})
end

-- `unlock all` gives every weapon, class and piece of equipment; `unlock clear` takes all three back to a new player's.
local function registerUnlock()
	Conch.register("unlock", {
		permissions = { PERMISSION_DEV },
		description = "Unlock every weapon, class and piece of equipment, or clear them back to a new player's.",
		arguments = function()
			return args.overload({
				{
					description = "Unlock everything",
					arguments = { args.literal("all"), CommandTypes.whoOrYou() },
				},
				{
					description = "Clear every unlock",
					arguments = { args.literal("clear") },
				},
			})
		end,
		callback = function(verb: string, who: string?)
			if verb == "clear" then
				if commit(clearAll, syncAll) then
					commandContext.Log("normal", "Weapons, classes and equipment cleared.")
				end
				return
			end

			local written, given = commandSaves.Write(who, function(profile)
				return savedThings.GiveGuns(profile, savedThings.GunsNamed(ALL))
					+ savedThings.GiveClasses(profile, savedThings.ClassesNamed(ALL))
					+ giveEquipment(profile)
			end, syncAll)
			tellGiven(written, given, nil, "weapons, classes and pieces of equipment")
		end,
	})
end

-- `quest <daily|weekly|all>` finishes the current board's missions and pays them, as a match would: the missions
-- screen replays them on its next open.
local function registerQuest()
	Conch.register("quest", {
		permissions = { PERMISSION_DEV },
		description = "Complete your daily or weekly missions, or both, paid as in a match.",
		arguments = function()
			return CommandTypes.questBoardOrAll("board", "Daily, weekly, or all."), CommandTypes.whoOrYou()
		end,
		callback = function(target: string, who: string?)
			-- No sync: QuestsService sends the boards on every profile write.
			local written, completed = commandSaves.Write(who, function(profile, player)
				local count = 0
				for _, kind in QuestsCore.BOARDS do
					if target ~= ALL and string.lower(kind) ~= target then continue end
					count += #savedThings.FinishQuests(profile, player.UserId, kind)
				end
				return count
			end)
			if #written == 0 then return end
			local names = commandTargets.Names(written)
			if completed == 0 then
				commandContext.Log("error", `No missions left to finish for {names}.`)
				return
			end
			commandContext.Log("normal", `Finished {commandContext.Count(completed, "mission")} for {names}.`)
		end,
	})
end

-- The place along the path of the map `target` names (a lowercased Name), the last for "all"; nil for none.
local function mapIndexOf(target: string): number?
	if target == ALL then return #MapsCore.LIST end
	for index, map in MapsCore.LIST do
		if string.lower(map.Name) == target then return index end
	end

	return nil
end

-- Meets the requirement of every map up to `last` (the path is linear): the level the furthest one needs (kept if
-- already past it), and each boss beaten as often as the map after it asks. Their unlocks are left to play on the
-- party screen.
local function unlockMaps(profile: TProfile.TProfile, last: number)
	local kills = profile.BossKills or {}
	for index = 1, last do
		local map = MapsCore.LIST[index]
		profile.Level = math.max(profile.Level, map.UnlockLevel)
		local previous = MapsCore.PreviousOf(map)
		if previous then kills[previous.Name] = math.max(kills[previous.Name] or 0, map.UnlockBossKills) end
	end
	profile.BossKills = kills
end

-- Shuts every map from `first` on (the path is linear, so the ones after it go too): the bosses that open them
-- unbeaten and their unlocks unplayed. The level stays: it is the whole profile's.
local function lockMaps(profile: TProfile.TProfile, first: number)
	local kills = profile.BossKills or {}
	local shown = profile.MapsShown or {}
	for index = first, #MapsCore.LIST do
		local map = MapsCore.LIST[index]
		shown[map.Name] = nil
		local previous = MapsCore.PreviousOf(map)
		if previous then kills[previous.Name] = nil end
	end
	profile.BossKills = if next(kills) then kills else nil
	profile.MapsShown = if next(shown) then shown else nil
end

-- `maps unlock <map|all>` meets the requirements up to that map, so each unlock plays on the party screen; `maps lock
-- <map|all>` shuts it and every map after it; `maps replay` plays every open map's unlock again; `maps bosskills <map>
-- <amount>` sets how many times that map's boss has been beaten.
local function registerMaps()
	Conch.register("maps", {
		permissions = { PERMISSION_DEV },
		description = "Test the maps: unlock or lock them, replay their unlocks, or set boss kills.",
		arguments = function()
			return args.overload({
				{
					description = "Unlock a map and every one before it, or all: each unlock plays on the party screen",
					arguments = { args.literal("unlock"), CommandTypes.mapOrAll("map", "The map, or all.") },
				},
				{
					description = "Lock a map and every one after it, or all, as if their bosses were never beaten",
					arguments = { args.literal("lock"), CommandTypes.mapOrAll("map", "The map, or all.") },
				},
				{
					description = "Show every open map as just unlocked, so each unlock plays again",
					arguments = { args.literal("replay") },
				},
				{
					description = "Set how many times a map's boss has been beaten",
					arguments = {
						args.literal("bosskills"),
						CommandTypes.mapName("map", "The map."),
						CommandTypes.count("amount", "How many times beaten."),
					},
				},
			})
		end,
		callback = function(action: string, target: string?, amount: number?)
			local index = mapIndexOf(target or ALL)
			if action ~= "replay" and not index then
				commandContext.Log("error", `Unknown map: {target}`)
				return
			end

			local map = MapsCore.LIST[index or 1]
			if action == "unlock" then
				if
					commit(function(profile)
						unlockMaps(profile, index :: number)
					end, LobbyService.SendMapRecords)
				then
					commandContext.Log("normal", `Unlocked up to {map.DisplayName}: create a party to see each unlock.`)
				end
			elseif action == "lock" then
				-- The first map is open from the start; "all" locks everything after it.
				local first = if target == ALL then 2 else index :: number
				if not MapsCore.HasRequirement(MapsCore.LIST[first]) then
					commandContext.Log("error", `{map.DisplayName} is always open.`)
					return
				end
				if commit(function(profile)
					lockMaps(profile, first)
				end, LobbyService.SendMapRecords) then
					commandContext.Log("normal", `Locked {MapsCore.LIST[first].DisplayName} and every map after it.`)
				end
			elseif action == "replay" then
				if commit(function(profile)
					profile.MapsShown = nil
				end, LobbyService.SendMapRecords) then
					commandContext.Log("normal", "Every open map's unlock plays again: create a party.")
				end
			elseif action == "bosskills" then
				local kills = math.clamp(math.floor(amount or 0), 0, 65535)
				if
					commit(function(profile)
						local all = profile.BossKills or {}
						all[map.Name] = if kills > 0 then kills else nil
						profile.BossKills = if next(all) then all else nil
					end, LobbyService.SendMapRecords)
				then
					commandContext.Log("normal", `{map.DisplayName}'s boss beaten: {kills}.`)
				end
			end
		end,
	})
end

-- `levels set <level>` puts the player at that level with no XP into it; `levels pass` gives the premium row's pass or
-- takes it back, whether or not it is made on Roblox yet; `levels reset` unclaims every level reward.
local function registerLevels()
	Conch.register("levels", {
		permissions = { PERMISSION_DEV },
		description = "Test the level rewards: set your level, give or take the premium pass, or unclaim every reward.",
		arguments = function()
			return args.overload({
				{
					description = "Set your level, with no XP into it",
					arguments = { args.literal("set"), CommandTypes.level("level", "The level (1 or more).") },
				},
				{
					description = "Give the premium rewards' pass, or take it back",
					arguments = { args.literal("pass") },
				},
				{
					description = "Unclaim every level reward on both rows",
					arguments = { args.literal("reset") },
				},
			})
		end,
		callback = function(action: string, level: number?)
			if action == "set" then
				-- Profile.Sync sends the level as a u16.
				local target = math.clamp(math.floor(level or 1), 1, 65535)
				if commit(function(profile)
					profile.Level = target
					profile.Xp = 0
				end) then
					commandContext.Log("normal", `Level {target}.`)
				end
			elseif action == "pass" then
				local hasIt = false
				if
					commit(function(profile)
						-- Taken back, it is gone from the list rather than kept as false.
						local entitlements: { [string]: boolean? } = profile.Entitlements
						hasIt = not entitlements[LevelRewardsCore.PASS]
						entitlements[LevelRewardsCore.PASS] = if hasIt then true else nil
					end)
				then
					commandContext.Log(
						"normal",
						if hasIt then "Premium rewards: yours." else "Premium rewards: taken back."
					)
				end
			elseif action == "reset" then
				if commit(function(profile)
					profile.LevelRewards = nil
				end) then
					commandContext.Log("normal", "Every level reward is unclaimed.")
				end
			end
		end,
	})
end

-- A title by its Name written any way (case and spaces aside: armyofone), nil for none.
local function titleNamed(written: string): TitlesCore.TTitle?
	local wanted = string.gsub(string.lower(written), "%s", "")
	for _, entry in TitlesCore.TITLES do
		if string.gsub(string.lower(entry.Name), "%s", "") == wanted then return entry end
	end

	return nil
end

-- `titles give <title|all>` owns a title without its goal (TProfile.Titles.Granted), `titles new` makes every owned one
-- NEW again (its toast plays on the next visit), `titles clear` takes back what was given, seen and worn.
local function registerTitles()
	Conch.register("titles", {
		permissions = { PERMISSION_DEV },
		description = "Test the titles: give one or all, make the owned ones NEW again, or clear them back.",
		arguments = function()
			return args.overload({
				{
					description = "Own a title, or all",
					arguments = {
						args.literal("give"),
						CommandTypes.titleOrAll("title", "The title, or all."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Make every owned title NEW again",
					arguments = { args.literal("new") },
				},
				{
					description = "Take back every title given, seen and worn",
					arguments = { args.literal("clear") },
				},
			})
		end,
		callback = function(action: string, written: string?, who: string?)
			if action == "clear" then
				if commit(function(profile)
					profile.Titles = nil
				end) then
					commandContext.Log("normal", "Titles cleared.")
				end
				return
			end
			if action == "new" then
				if commit(function(profile)
					if profile.Titles then profile.Titles.Seen = nil end
				end) then
					commandContext.Log("normal", "Every owned title is NEW again.")
				end
				return
			end

			local isAll = written ~= nil and string.lower(written) == ALL
			local entry = if written and not isAll then titleNamed(written) else nil
			if not isAll and not entry then
				commandContext.Log("error", `No title {written}.`)
				return
			end
			local owners, count = commandSaves.Write(who, function(profile)
				local given = 0
				local titles: { Worn: string?, Seen: { [string]: boolean }?, Granted: { [string]: boolean }? } = profile.Titles
					or {}
				local granted = titles.Granted or {}
				for _, each in TitlesCore.TITLES do
					if (isAll or each == entry) and not granted[each.Name] then
						granted[each.Name] = true
						given += 1
					end
				end
				titles.Granted = granted
				profile.Titles = titles
				return given
			end)
			tellGiven(owners, count, if entry then entry.Name else nil, "titles")
		end,
	})
end

-- A weapon or class given or taken from here or from the admin panel: the lobby's screens and the class worn follow.
SaveCommandsService.OnChanged:Connect(syncAll)

CommandsService.OnStart = function()
	registerWeapon()
	registerClasses()
	registerUnlock()
	registerQuest()
	registerMaps()
	registerLevels()
	registerTitles()
end

return Ignis.Register(CommandsService)
