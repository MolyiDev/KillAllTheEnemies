-- The lobby's console commands. Every one needs the developer permission, which GlobalCommandsService gives by group
-- rank (everybody in Studio and the test places).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BoxesService = require(script.Parent.BoxesService)
local ClassesService = require(script.Parent.ClassesService)
local ComebackService = require(script.Parent.ComebackService)
local LobbyTutorialService = require(script.Parent.LobbyTutorialService)
local LoadoutService = require(script.Parent.LoadoutService)
local LobbyService = require(script.Parent.LobbyService)
local RangeService = require(script.Parent.RangeService)
local ResultsService = require(script.Parent.ResultsService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local SaveCommandsService = require(ServerScriptService.GlobalServer.Services.SaveCommandsService)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local MissionsCore = require(ReplicatedStorage.GlobalShared.Core.MissionsCore)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local DailyRewardsCore = require(ReplicatedStorage.Shared.Core.DailyRewardsCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local LevelRewardsCore = require(ReplicatedStorage.Shared.Core.LevelRewardsCore)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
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

-- `classes give <class|all>` owns classes with every ability at the top level; `classes clear` takes them back to a
-- new player's. Playing one is the shared `playas` (SaveCommandsService).
local function registerClasses()
	Conch.register("classes", {
		permissions = { PERMISSION_DEV },
		description = "Give classes with every ability at the top level, or clear yours back to a new player's.",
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

-- `order <daily|weekly|all>` finishes the current board's orders and pays them, as a match would: the orders
-- screen replays them on its next open.
local function registerOrder()
	Conch.register("order", {
		permissions = { PERMISSION_DEV },
		description = "Complete your daily or weekly orders, or both, paid as in a match.",
		arguments = function()
			return CommandTypes.orderBoardOrAll("board", "Daily, weekly, or all."), CommandTypes.whoOrYou()
		end,
		callback = function(target: string, who: string?)
			-- No sync: OrdersService sends the boards on every profile write.
			local written, completed = commandSaves.Write(who, function(profile, player)
				local count = 0
				for _, kind in OrdersCore.BOARDS do
					if target ~= ALL and string.lower(kind) ~= target then continue end
					count += #savedThings.FinishOrders(profile, player.UserId, kind)
				end
				return count
			end)
			if #written == 0 then return end
			local names = commandTargets.Names(written)
			if completed == 0 then
				commandContext.Log("error", `No orders left to finish for {names}.`)
				return
			end
			commandContext.Log("normal", `Finished {commandContext.Count(completed, "order")} for {names}.`)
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
-- unbeaten. The level stays: it is the whole profile's.
local function lockMaps(profile: TProfile.TProfile, first: number)
	local kills = profile.BossKills or {}
	for index = first, #MapsCore.LIST do
		local map = MapsCore.LIST[index]
		local previous = MapsCore.PreviousOf(map)
		if previous then kills[previous.Name] = nil end
	end
	profile.BossKills = if next(kills) then kills else nil
end

-- `maps unlock <map|all>` meets the requirements up to that map; `maps lock <map|all>` shuts it and every map after it;
-- `maps bosskills <map> <amount>` sets how many times that map's boss has been beaten.
local function registerMaps()
	Conch.register("maps", {
		permissions = { PERMISSION_DEV },
		description = "Test the maps: unlock or lock them, or set boss kills.",
		arguments = function()
			return args.overload({
				{
					description = "Unlock a map and every one before it, or all",
					arguments = { args.literal("unlock"), CommandTypes.mapOrAll("map", "The map, or all.") },
				},
				{
					description = "Lock a map and every one after it, or all, as if their bosses were never beaten",
					arguments = { args.literal("lock"), CommandTypes.mapOrAll("map", "The map, or all.") },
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
			if not index then
				commandContext.Log("error", `Unknown map: {target}`)
				return
			end

			local map = MapsCore.LIST[index]
			if action == "unlock" then
				if
					commit(function(profile)
						unlockMaps(profile, index :: number)
					end, LobbyService.SendMapRecords)
				then
					commandContext.Log("normal", `Unlocked up to {map.DisplayName}.`)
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

-- `difficulty <mission|all> <difficulty>` opens the mission's difficulties up to that one and shuts the rest, with every
-- unlock to play again on the mission map.
local function registerDifficulty()
	Conch.register("difficulty", {
		permissions = { PERMISSION_DEV },
		description = "Open a mission's difficulties up to one, their unlocks to play again on the mission map.",
		arguments = function()
			return CommandTypes.missionOrAll("mission", "The mission, or all."),
				CommandTypes.difficulty("difficulty", "The hardest one open.")
		end,
		callback = function(target: string, name: string)
			local hardest = 0
			for index, difficulty in MapsCore.DIFFICULTIES do
				if string.lower(difficulty) == name then hardest = index end
			end
			local names = {}
			for _, mission in MissionsCore.LIST do
				if target == ALL or string.lower(mission.Name) == target then table.insert(names, mission.Name) end
			end
			if hardest == 0 or #names == 0 then
				commandContext.Log("error", `Unknown mission or difficulty: {target} {name}`)
				return
			end

			local isDone = commit(function(profile)
				local bests, shown = profile.DifficultyBest or {}, profile.DifficultyShown or {}
				for _, mission in names do
					shown[mission] = nil
					for index, difficulty in MapsCore.DIFFICULTIES do
						local opening = if index < hardest then MapsCore.UNLOCK_BOSSES[index + 1] else 0
						local key = MapsCore.DifficultyKey(mission, difficulty)
						bests[key] = if opening > 0 then MapsCore.BossBest(opening) else nil
					end
				end
				profile.DifficultyBest, profile.DifficultyShown = bests, shown
			end, LobbyService.SendMapRecords)
			if isDone then
				commandContext.Log(
					"normal",
					`{table.concat(names, ", ")}: open up to {MapsCore.DIFFICULTIES[hardest]}.`
				)
			end
		end,
	})
end

-- Finishes the story up to its mission number `last`: each one's goal, and its boss killed on Normal.
local function finishStory(profile: TProfile.TProfile, last: number)
	for index = 1, last do
		savedThings.FinishMission(profile, MissionsCore.STORY[index])
	end
end

-- Does to the runner what paying for `mission` does, whether or not its product is made.
local function buyMission(mission: TData.TMission)
	local player = commandContext.Player()
	local profile = if player then DatabaseService.Get(player) else nil
	if not MissionsCore.ROBUX[mission.Name] then
		commandContext.Log("error", `{mission.Name} is not sold.`)
		return
	end
	if profile and MissionsCore.LockOf(mission, MissionsCore.StandingOf(profile)) ~= "Level" then
		commandContext.Log("error", `{mission.Name} is not for sale to you: only the next one short of its level is.`)
		return
	end

	local isDone = commit(function(draft)
		LobbyService.GrantMission(draft, mission)
	end, LobbyService.TellMissionBought)
	if isDone then commandContext.Log("normal", `{mission.Name} opened as if it was bought.`) end
end

-- `story done <mission|all>` finishes that mission and every one before it, `story buy <mission>` opens it as paying for it
-- does, and `story clear` forgets it all. Their unlocks play on the mission map.
local function registerStory()
	Conch.register("story", {
		permissions = { PERMISSION_DEV },
		description = "Test what opens a mission: finish the ones up to it, buy it, or start the story over.",
		arguments = function()
			return CommandTypes.storyAction("action", "done, buy or clear."),
				args.optional(CommandTypes.missionOrAll("mission", "The mission, or all (not for buy or clear)."))
		end,
		callback = function(action: string, target: string?)
			if action == "clear" then
				local isDone = commit(function(profile)
					profile.Missions = nil
				end, LobbyService.SendMapRecords)
				if isDone then
					commandContext.Log("normal", "The story starts over: no mission's goal done, none bought.")
				end
				return
			end

			local last: number? = if target == ALL and action == "done" then #MissionsCore.STORY else nil
			for index, mission in MissionsCore.STORY do
				if string.lower(mission.Name) == target then last = index end
			end
			if not last then
				commandContext.Log("error", `Say which mission: story {action} <mission>`)
				return
			end

			local mission = MissionsCore.STORY[last]
			if action == "buy" then
				buyMission(mission)
				return
			end
			local isDone = commit(function(profile)
				finishStory(profile, last)
			end, LobbyService.SendMapRecords)
			if isDone then commandContext.Log("normal", `Finished up to {mission.Name}.`) end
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

-- Back after any gap on any day of the streak, as though they had just joined: the gift for coming back is owed by the
-- real rules, but for the days since the last one, which are forgotten.
local function registerComeback()
	Conch.register("comeback", {
		permissions = { PERMISSION_DEV },
		description = "Come back as after days away: the welcome back gift and the streak, by the real rules.",
		arguments = function()
			return CommandTypes.count("days", "Days away: 3 or more owe the gift."),
				args.optional(CommandTypes.count("day", "The day of the streak you left on, 1 to 28 (default: yours)."))
		end,
		callback = function(days: number, day: number?)
			local today = DailyRewardsCore.Today(os.time())
			local lastSeen = today - math.clamp(math.floor(days), 0, 3650)
			local isWritten = commit(function(profile)
				if day then
					-- The day left on is the one after the last claim.
					local leftOn = math.clamp(math.floor(day), 1, DailyRewardsCore.DAYS)
					local claimed = (leftOn - 2) % DailyRewardsCore.DAYS + 1
					profile.Daily = if leftOn == 1 then nil else { Day = claimed, LastDay = lastSeen }
				elseif profile.Daily then
					profile.Daily = { Day = profile.Daily.Day, LastDay = lastSeen }
				end
				profile.Comeback = { LastSeen = lastSeen }
			end, ComebackService.Return)
			if isWritten then commandContext.Log("normal", `Back after {today - lastSeen} days.`) end
		end,
	})
end

-- What `player` holds for `box`: how many were opened, where both promises stand, their snacks.
local function tellBox(player: Player, box: TData.TBox)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local save = if profile.Boxes then profile.Boxes[box.Name] else nil
	local counts = save or BoxesCore.Empty()
	local snacks = profile.Snacks or BoxesCore.NoSnacks()
	commandContext.Log(
		"normal",
		`{box.Name}: {counts.Openings} opened, a Legendary in {BoxesCore.LeftToLegendary(counts)} or less, {counts.Stars} of {BoxesCore.MYTHIC_EVERY} to the Mythic. {snacks.Free} free snacks and {snacks.Bought} bought.`
	)
end

-- `box open <count>` opens a cosmetic box by the real rules, kept from players or not, and writes what came out; `box
-- snacks <count>` gives BOX SNACKS as a free prize does; `box show` tells the counts; `box clear` forgets them, with the
-- snacks and everything the box gives, as before its first opening.
local function registerBox()
	Conch.register("box", {
		permissions = { PERMISSION_DEV },
		description = "Open a cosmetic box with no screen, give its snacks, or start it over.",
		arguments = function()
			return CommandTypes.boxAction("action", "open, snacks, show or clear."),
				args.optional(CommandTypes.count("count", "How many boxes (up to 10) or snacks (default: 1).")),
				args.optional(CommandTypes.boxName("box", "The box (default: the first)."))
		end,
		callback = function(action: string, typedCount: number?, name: string?)
			local player = commandContext.Player()
			if not player then return end
			local box = DataCore.Boxes.Every[1]
			for _, other in DataCore.Boxes.Every do
				if other.Name == name then box = other end
			end
			local count = math.max(math.floor(typedCount or 1), 1)

			if action == "open" then
				local opened = BoxesService.Open(player, box, count)
				if not opened then
					commandContext.Log("error", "Nothing opened: not enough snacks or Gems, or the box is complete.")
					return
				end
				for _, result in opened.Results do
					local prize = box.Prizes[result.Prize]
					local what = if #result.Looks > 0
						then table.concat(result.Looks, ", ")
						else `owned, {result.Back} Gems back`
					commandContext.Log("normal", `{prize.Rarity} {prize.Name}: {what}`)
				end
				commandContext.Log("normal", `Paid {opened.Snacks} snacks and {opened.Gems} Gems.`)
			elseif action == "snacks" then
				commit(function(profile)
					prizes.Grant(profile, { PrizesCore.Snacks(count) })
				end)
			elseif action == "clear" then
				commit(function(profile)
					if profile.Boxes then profile.Boxes[box.Name] = nil end
					profile.Snacks = nil
				end)
				for _, prize in box.Prizes do
					for _, look in prize.Looks do
						for _, cosmetic in DataCore.Cosmetics.Every do
							if cosmetic.Name == look then EquipmentService.TakeCosmetic(player, cosmetic) end
						end
					end
				end
			end
			tellBox(player, box)
		end,
	})
end

-- A title by its Name written any way (case and spaces aside: armyofone), nil for none.
local function titleNamed(written: string): TitlesCore.TTitle?
	local wanted = string.gsub(string.lower(written), "%s", "")
	for _, entry in TitlesCore.TITLES do
		if TitlesCore.WordOf(entry) == wanted then return entry end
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
				if
					commit(function(profile)
						if not profile.Titles then return end
						profile.Titles.Seen = nil
						-- Empty, not nil: nil is a first load, which would mark them all seen again.
						profile.Titles.Toasted = {}
					end)
				then
					commandContext.Log("normal", "Every owned title is NEW again, its toast due.")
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
				local titles: TProfile.TTitles = profile.Titles or {}
				local granted = titles.Granted or {}
				for _, each in TitlesCore.TITLES do
					if (isAll or each == entry) and not granted[each.Name] then
						granted[each.Name] = true
						given += 1
					end
				end
				titles.Granted = granted
				-- Not a first load any more, or one given to a player away would be marked seen untold.
				titles.Toasted = titles.Toasted or {}
				profile.Titles = titles
				return given
			end)
			tellGiven(owners, count, if entry then entry.Name else nil, "titles")
		end,
	})
end

-- `tutorial on` puts you back where the tutorial's run leaves a new player, its two gifts and day 1's reward not had yet, and plays the
-- lobby's part of it, a made-up run's results first (LobbyTutorialService, ResultsService); `tutorial off` ends it.
-- `tutorial run` plays all of it as a new player does: sent to its run from here, and back to the gifts. `tutorial
-- results` only shows its results.
local function registerTutorial()
	Conch.register("tutorial", {
		permissions = { PERMISSION_DEV },
		description = "Play the lobby's part of the tutorial again (your Revolver, your Decoy's levels and your daily rewards go back to a new player's), or end it.",
		arguments = function()
			return args.overload({
				{
					description = "Play it, from the first gift",
					arguments = { args.literal("on") },
				},
				{
					description = "End it",
					arguments = { args.literal("off") },
				},
				{
					description = "Play all of it: sent to its run as a new player is, then back here for the gifts",
					arguments = { args.literal("run") },
				},
				{
					description = "Only the results of its run, the squad's photo on them: nothing of yours changes",
					arguments = { args.literal("results") },
				},
			})
		end,
		callback = function(verb: string)
			if verb == "results" then
				local viewer = commandContext.Player()
				if viewer then ResultsService.ShowTutorial(viewer) end
				return
			end
			local isOn = verb ~= "off"
			local isRun = verb == "run"
			local isDone = commit(function(profile)
				profile.Tutorial.Step = if isRun
					then 0
					elseif isOn then LobbyTutorialCore.RUN_DONE
					else LobbyTutorialCore.ALL_DONE
				if not isOn then return end
				profile.Tutorial.HasLanded = nil
				profile.Daily = nil
				local gun, class = LobbyTutorialCore.GUN, LobbyTutorialCore.CLASS
				profile.Loadout.Owned[gun.Name] = nil
				if profile.Loadout.Equipped[tostring(gun.Tier)] == gun.Name then
					profile.Loadout.Equipped[tostring(gun.Tier)] = nil
				end
				local ability = AbilitiesCore.AbilityAt(class, LobbyTutorialCore.SLOT)
				if ability and profile.AbilityLevels then
					profile.AbilityLevels[AbilitiesCore.LevelKey(class, ability)] = nil
				end
			end, function(player)
				syncGuns(player)
				syncClasses(player)
			end)
			if not isDone then return end
			local player = commandContext.Player()
			if isRun and not (player and LobbyTutorialService.Send(player)) then
				commandContext.Log("error", "Nowhere to send you, or you are on your way already.")
				return
			end
			if isOn and not isRun and player then ResultsService.ShowTutorial(player) end
			commandContext.Log(
				"normal",
				if isRun
					then "Off to the tutorial."
					elseif isOn then "The tutorial, from the lobby."
					else "Tutorial over."
			)
		end,
	})
end

-- A weapon or class given or taken from here or from the admin panel: the lobby's screens and the class worn follow.
SaveCommandsService.OnChanged:Connect(syncAll)
SaveCommandsService.OnMissionsChanged:Connect(LobbyService.SendMapRecords)

CommandsService.OnStart = function()
	registerWeapon()
	registerClasses()
	registerUnlock()
	registerOrder()
	registerMaps()
	registerDifficulty()
	registerStory()
	registerLevels()
	registerComeback()
	registerBox()
	registerTitles()
	registerTutorial()
end

return Ignis.Register(CommandsService)
