-- The achievements through the real modules (AchievementsCore, AchievementsService, AchievementsBoardService,
-- BadgesService, FeatsService), with the profile store, the network and Roblox's badges faked. Run from the repo root,
-- after changing an achievement, a goal (TitlesCore) or what decides one:
--   lune run tools/lune/achievements.luau "$PWD"          the checks
--   lune run tools/lune/achievements.luau "$PWD" list     and the whole list, as a table, with what it pays
--   lune run tools/lune/achievements.luau "$PWD" json     the list alone, for tools/badges/catalog.py
local fs = require("@lune/fs")
local process = require("@lune/process")
local task = require("@lune/task")
local H = require("./harness")(process.args[1])
-- Every wait inside the modules a twentieth as long.
H.Task = setmetatable({
	wait = function(seconds: number?)
		return task.wait((seconds or 0) / 20)
	end,
	-- The next hour's reading of the shares: left waiting, it would hold this open.
	delay = function() end,
}, { __index = task })

local failures = 0
local function check(isTrue: boolean, what: string)
	if isTrue then return end
	failures += 1
	print(`FAILED: {what}`)
end

local function signal()
	local listeners = {}
	return {
		Connect = function(_, fn)
			table.insert(listeners, fn)
		end,
		Fire = function(_, ...)
			for _, fn in listeners do
				fn(...)
			end
		end,
	}
end

-- ============================== The fakes

local function deepClone(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end
	return copy
end

local profiles = {}
local writes = 0
local DatabaseService = { OnProfileChanged = signal(), DeepClone = deepClone }
function DatabaseService.Get(player)
	return profiles[player]
end
function DatabaseService.Update(player, mutate)
	local draft = deepClone(profiles[player])
	if mutate(draft) == false then return false end
	profiles[player] = draft
	writes += 1
	DatabaseService.OnProfileChanged:Fire(player, draft)
	return true
end

local players = {}
H.StubService("Players", {
	GetPlayers = function()
		return players
	end,
	LocalPlayer = {
		PlayerScripts = { GlobalClient = { Controllers = { ProfileController = { __path = "ProfileController" } } } },
	},
})
H.StubService("RunService", {
	Heartbeat = {
		Connect = function(_, fn)
			table.insert(H.Heartbeats, fn)
		end,
	},
	IsStudio = function()
		return false
	end,
})

local completed, states = {}, {}
local sharesTold: { number }? = nil
local onSeen
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", {
	Server = {
		Achievements = {
			Completed = {
				Fire = function(player, id)
					table.insert(completed, { player, id })
				end,
			},
			State = {
				Fire = function(player, done, doneAt, progress, seen, finals)
					states[player] = { Done = done, DoneAt = doneAt, Progress = progress, Seen = seen, Finals = finals }
				end,
			},
			Shares = {
				Fire = function() end,
				FireAll = function(list)
					sharesTold = list
				end,
			},
		},
	},
	Client = { Achievements = { Seen = {
		On = function(fn)
			onSeen = fn
		end,
	} } },
})
H.Stub("ServerScriptService/GlobalServer/Services/DatabaseService", DatabaseService)
local logged = 0
H.Stub("ServerScriptService/GlobalServer/Services/AnalyticsEventsService", {
	SetSource = function() end,
	LogAchievement = function()
		logged += 1
	end,
})

local PrizesCore = H.require("ReplicatedStorage/GlobalShared/Core/PrizesCore")
H.Stub("ServerScriptService/GlobalServer/Utils/prizes", {
	Grant = function(profile, list)
		profile.Gems += PrizesCore.AmountOf(list, "Gems")
		local gunIds = {}
		for _, prize in list do
			if prize.Kind ~= "Gun" then continue end
			if profile.Loadout.Owned[prize.Name] then
				profile.Gems += H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore").ByName[prize.Name].Price
				continue
			end
			profile.Loadout.Owned[prize.Name] = 1
			table.insert(gunIds, prize.Name)
		end
		return { GunIds = gunIds }
	end,
})

local awarded, listed = {}, 0
local ownedBadges = {}
local isRobloxDown = false
-- The badge nearly nobody has (the one that stands 30th).
local rarestBadge = 1030
H.StubService("BadgeService", {
	AwardBadgeAsync = function(_, _, badgeId)
		if isRobloxDown then error("down") end
		awarded[badgeId] = (awarded[badgeId] or 0) + 1
		ownedBadges[badgeId] = true
		return true
	end,
	UserHasBadgeAsync = function(_, _, badgeId)
		if isRobloxDown then error("down") end
		return ownedBadges[badgeId] == true
	end,
	GetBadgeInfoAsync = function(_, badgeId)
		return { AwardCount = if badgeId == 1001 then 2000 elseif badgeId == rarestBadge then 1 else 500 }
	end,
	GetUserBadgesAsync = function(_, _, ids)
		listed += 1
		check(#ids <= 100, "a badge list over Roblox's 100")
		local list = {}
		for _, id in ids do
			if ownedBadges[id] then table.insert(list, { BadgeId = id }) end
		end
		return list
	end,
})

-- DEEP=1: the game with the waves past 20 (MapsCore.DEEP), which the live one does not have yet, and FINAL BOSS with them.
local IS_DEEP = process.env.DEEP == "1"
local MapsCore = H.require("ReplicatedStorage/GlobalShared/Core/MapsCore")
MapsCore.HasDeep = function()
	return IS_DEEP
end
local Core = H.require("ReplicatedStorage/GlobalShared/Core/AchievementsCore")
local TitlesCore = H.require("ReplicatedStorage/GlobalShared/Core/TitlesCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local IndexCore = H.require("ReplicatedStorage/GlobalShared/Core/IndexCore")
local EPlaceIds = H.require("ReplicatedStorage/Types/Enums/EPlaceIds")
local EFeats = H.require("ReplicatedStorage/Types/Enums/EFeats")
local EBadges = H.require("ReplicatedStorage/Types/Enums/EBadges")
local EIcons = H.require("ReplicatedStorage/Types/Enums/EIcons")
for name in EBadges do
	check(
		Core.ByName[name] ~= nil or TitlesCore.DEEP_ONLY[name] == true,
		`EBadges names {name}, which is no achievement`
	)
end
-- Every one has a badge here but BabySteps, so "not made yet" is tried too.
local badges = {}
for index, entry in Core.LIST do
	check(EBadges[entry.Name] ~= nil, `{entry.Name} is not in EBadges`)
	badges[entry.Name] = if entry.Name == "BabySteps" then 0 else 1000 + index
end
H.Stub("ReplicatedStorage/Types/Enums/EBadges", badges)
H.PlaceId = EPlaceIds.Lobby

local runCheats = H.require("ServerScriptService/GlobalServer/Utils/runCheats")
local BadgesService = H.require("ServerScriptService/GlobalServer/Services/BadgesService")
local AchievementsService = H.require("ServerScriptService/GlobalServer/Services/AchievementsService")
local loadoutTold = {}
H.Stub("ServerScriptService/Server/Services/LoadoutService", {
	Sync = function(player)
		loadoutTold[player] = (loadoutTold[player] or 0) + 1
	end,
})
H.Replace(
	"ServerScriptService/Server/Services/AchievementsBoardService",
	process.args[1] .. "/src/Lobby/Server/Services/AchievementsBoardService.luau"
)
local Board = H.require("ServerScriptService/Server/Services/AchievementsBoardService")

local function newProfile(): any
	return {
		Gems = 0,
		Xp = 0,
		Level = 1,
		OwnedClasses = { H.require("ReplicatedStorage/Types/Enums/Data/EClassesIds").Human },
		Loadout = { Owned = {}, Equipped = {} },
		Achievements = {},
		Records = {},
		Entitlements = {},
		Settings = {},
	}
end

local nextUserId = 0
local function join(profile: any): any
	nextUserId += 1
	local player = { UserId = nextUserId, Parent = {}, Name = `P{nextUserId}` }
	profiles[player] = profile
	table.insert(players, player)
	AchievementsService.OnDataLoaded(player)
	Board.OnDataLoaded(player)
	task.spawn(BadgesService.OnDataLoaded, player)
	return player
end

local function leave(player: any)
	player.Parent = nil
	table.remove(players, table.find(players, player))
	for _, service in { AchievementsService, Board, BadgesService } do
		service.OnPlayerDisconnected(player)
	end
	runCheats.Forget(player)
end

-- Past the judge's half second.
local function judge()
	task.wait(0.52)
	H.step(0)
end

local function has(player: any, name: string): boolean
	return profiles[player].Achievements[name] ~= nil
end

-- ============================== The list

local pictures, rarities = {}, {}
for index, entry in Core.LIST do
	check(EIcons[entry.Picture] ~= nil, `{entry.Name}'s picture {entry.Picture}`)
	check(Core.TargetOf(entry) > 0, `{entry.Name} has no target`)
	check(#entry.Title <= 20, `{entry.Name}'s title is long`)
	check(not pictures[entry.Picture], `{entry.Name} shares its picture with {pictures[entry.Picture]}`)
	check(entry.Goal.Kind ~= "Level", `{entry.Name}: the AFK world pays levels`)
	check(entry.Goal.Kind ~= "Bundle", `{entry.Name} needs a purchase`)
	local order = Core.RARITY_ORDER[entry.Rarity]
	check(index == 1 or order >= rarities[index - 1], `{entry.Name} is out of its rarity's place`)
	rarities[index] = order
	pictures[entry.Picture] = entry.Name
	-- Two that ask for the same thing.
	for other = 1, index - 1 do
		local goal, its = entry.Goal, Core.LIST[other].Goal
		check(
			goal.Kind ~= its.Kind or goal.Of ~= its.Of or Core.TargetOf(entry) ~= Core.TargetOf(Core.LIST[other]),
			`{entry.Name} and {Core.LIST[other].Name} ask for the same`
		)
	end
	-- One a title asks for too, and does not say so.
	for _, title in TitlesCore.TITLES do
		if entry.GivesTitle then continue end
		local goal = entry.Goal
		check(
			goal.Kind ~= title.Goal.Kind
				or goal.Of ~= title.Goal.Of
				or Core.TargetOf(entry) ~= TitlesCore.TargetOf(title),
			`{entry.Name} has {title.Name}'s goal`
		)
	end
end

if process.args[2] == "list" then
	print("| # | Achievement | Rarity | Goal | Count | Gems | XP | Title | Secret |")
	print("| --- | --- | --- | --- | --- | --- | --- | --- | --- |")
	for index, entry in Core.LIST do
		print(
			`| {index} | {entry.Title} | {entry.Rarity} | {entry.Description} | {Core.TargetOf(entry)} | `
				.. `{PrizesCore.AmountOf(entry.Prizes, "Gems")} | {PrizesCore.AmountOf(entry.Prizes, "Xp")} | `
				.. `{entry.GivesTitle or ""} | {entry.Hint or ""} |`
		)
	end
end
print(`{Core.COUNT} achievements, {Core.TotalGems()} Gems in all`)
if process.args[2] == "json" then
	-- For tools/badges/catalog.py: what each badge is called, says and shows.
	local entries = {}
	for index, entry in Core.LIST do
		entries[index] = {
			Name = entry.Name,
			Title = entry.Title,
			Description = entry.Description,
			Note = entry.Note,
			Hint = entry.Hint,
			Picture = entry.Picture,
			Rarity = entry.Rarity,
		}
	end
	print("JSON " .. require("@lune/serde").encode("json", entries))
	process.exit(if failures == 0 then 0 else 1)
end

-- ============================== Finishing

-- A new player finishes nothing, and a met goal pays once, is told once and gives its badge.
local one = join(newProfile())
judge()
check(next(profiles[one].Achievements) == nil, "a new profile finished something")
check(#states[one].Done == 0 and #states[one].Progress == Core.COUNT, "the first State")
DatabaseService.Update(one, function(profile)
	profile.Index = { Mummy = { Kills = 60 }, ["Tomb Cat"] = { Kills = 39 } }
	return true
end)
judge()
check(not has(one, "PestControl"), "99 kills finished PEST CONTROL")
check(states[one].Progress[1] == 99, "the tab's count at 99 kills")
DatabaseService.Update(one, function(profile)
	profile.Index.Mummy.Kills = 61
	return true
end)
judge()
judge()
check(has(one, "PestControl"), "100 kills did not finish PEST CONTROL")
check(profiles[one].Gems == 0 and #profiles[one].Waiting.Achievements == 1, "PEST CONTROL waits for a look")
check(states[one].Seen[1] < Core.TargetOf(Core.LIST[1]), "the tab is told it waits")
check(#completed == 1 and completed[1][2] == 1, "told once")
check(awarded[1001] == 1, "its badge")
check(logged == 1, "logged once for the analytics")
local before = writes
judge()
check(writes == before, "a profile at rest is written")

-- The tab's look is recorded only as far as the client was told.
onSeen(one)
check(profiles[one].AchievementsSeen.PestControl >= 100, "seen at its target")
check(profiles[one].Gems == 100 and profiles[one].Waiting == nil, `the look paid {profiles[one].Gems}`)
onSeen(one)
check(profiles[one].Gems == 100, "a second look paid again")
judge()

-- Whoever met a goal before it was an achievement has it at once, all of them in one write.
local veteran = newProfile()
veteran.Records["Baseplate:Solo"] = { HighestReached = 104, HighestCompleted = 103 }
veteran.BossFights = { ["Skeleton T-Rex"] = 9, ["Crystal T-Rex"] = 2, ["Broken T-Rex"] = 7, ["Spider Queen"] = 4 }
veteran.Index = { Mummy = { Kills = 12000 } }
veteran.HasMetQueen = true
completed = {}
before = writes
local two = join(veteran)
judge()
for _, name in
	{
		"PestControl",
		"BabySteps",
		"SpidersGuest",
		"BoneToPick",
		"Extinct",
		"Diehard",
		"HordeBreaker",
		"BugSpray",
		"Unbreakable",
		"Exterminator",
		"CrowdControl",
		"HeavyHitter",
	}
do
	check(has(two, name), `a veteran has no {name}`)
end
check(#completed == 12, `a veteran was told of {#completed}`)
-- He gets away from every fight but the Crystal one's, and a version's fights are in no total twice.
local hunter = newProfile()
hunter.BossFights = { ["Skeleton T-Rex"] = 3, ["Broken T-Rex"] = 3 }
check(TitlesCore.ProgressOf(hunter, Core.ByName.Extinct) == 0, "EXTINCT for the one who got away")
check(TitlesCore.ProgressOf(hunter, Core.ByName.BoneToPick) == 1, "no BONE TO PICK for the one who got away")
hunter.BossFights = { ["Skeleton T-Rex"] = 4, ["Broken T-Rex"] = 3, ["Crystal T-Rex"] = 1, ["Spider Queen"] = 2 }
check(TitlesCore.ProgressOf(hunter, Core.ByName.Extinct) == 1, "no EXTINCT for his death")
check(TitlesCore.ProgressOf(hunter, TitlesCore.ByName["Big Game Hunter"]) == 6, "a boss counted twice")
check(TitlesCore.ProgressOf(hunter, TitlesCore.ByName["Fossil Hunter"]) == 4, "Fossil Hunter misses a version")
check(writes == before + 1, "a veteran's took more than one write")
check(awarded[0] == nil, "a badge not made yet was asked for")

-- ============================== The weapons they give

do
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	-- Whether whoever met `later` has met `first`, however they played.
	local function holds(later: any, first: any): boolean
		local a, b = later.Goal, first.Goal
		if a.Kind == "Kills" and b.Kind == "Kills" then return a.Target >= b.Target end
		if a.Kind == "Boss" and b.Kind == "Bosses" then return b.Target <= a.Target end
		-- It asks for the weapon itself; and FINAL BOSS is months past any other.
		return a.Kind == "Armory" or a.Kind == "FinalBoss"
	end
	local ShopCore = H.require("ReplicatedStorage/GlobalShared/Core/ShopCore")
	local given = 0
	for tier, guns in LoadoutCore.ByTier do
		local before: any = nil
		-- Cheapest first, which is the weakest first (Balance.md section 3).
		for _, gun in guns do
			if not gun.Achievement then continue end
			-- The giants' waits with them: in no list, and nobody is shown its weapon.
			if gun.Achievement == TitlesCore.FINAL then
				check(ShopCore.IsGunHeldBack(gun.Name) ~= MapsCore.HasDeep(), `the {gun.Name} shows without the giants`)
				if not MapsCore.HasDeep() then
					check(Core.ByName[gun.Achievement] == nil, "FINAL BOSS is listed without the giants")
					continue
				end
			else
				given += 1
			end
			local entry = Core.ByName[gun.Achievement]
			check(Core.GunOf(entry) == gun, `{entry.Name} does not give the {gun.Name}`)
			check(not LoadoutCore.IsForGems(gun), `the {gun.Name} is won and sold for Gems`)
			if before then
				check(holds(entry, before), `tier {tier}: the {gun.Name} can be won before {before.Title}'s`)
			end
			before = entry
		end
	end
	check(given == 9, `{given} weapons are won beside FINAL BOSS's, not 9`)

	-- The whole armory, but for one; ARMED TO THE TEETH's own and FINAL BOSS's are not asked for.
	local owner = newProfile()
	local armed = Core.ByName.ArmedToTheTeeth
	local missing = nil
	for _, guns in LoadoutCore.ByTier do
		for _, gun in guns do
			if gun.Achievement == TitlesCore.FINAL then continue end
			if LoadoutCore.IsForGems(gun) or (gun.Achievement and gun.Achievement ~= armed.Name) then
				owner.Loadout.Owned[gun.Name] = 1
				missing = gun.Name
			end
		end
	end
	check(TitlesCore.ProgressOf(owner, armed) == TitlesCore.TargetOf(armed), "the whole armory does not finish it")
	owner.Loadout.Owned[missing] = nil
	check(TitlesCore.ProgressOf(owner, armed) == TitlesCore.TargetOf(armed) - 1, "one short finishes it")

	-- Given at the look and not before, once, the loadout told; whoever bought it is paid its price.
	local fighter = join(newProfile())
	judge()
	DatabaseService.Update(fighter, function(profile)
		profile.BossFights = { ["Spider Queen"] = 1 }
		return true
	end)
	judge()
	check(profiles[fighter].Loadout.Owned.Mace == nil, "the Mace is theirs before the look")
	onSeen(fighter)
	check(profiles[fighter].Loadout.Owned.Mace == 1 and loadoutTold[fighter] == 1, "the look did not give the Mace")
	onSeen(fighter)
	check(loadoutTold[fighter] == 1, "a second look gave it again")
	check(has(fighter, "HeavyHitter") and not has(fighter, "Checkmate"), "the Spider Queen passes for the Red one")
	local buyer = newProfile()
	buyer.Loadout.Owned.Mace = 3
	local owned = join(buyer)
	judge()
	DatabaseService.Update(owned, function(profile)
		profile.BossFights = { ["Broken T-Rex"] = 1, ["Skeleton T-Rex"] = 1 }
		return true
	end)
	judge()
	onSeen(owned)
	local worth = LoadoutCore.ByName.Mace.Price
		+ PrizesCore.AmountOf(Core.ByName.HeavyHitter.Prizes, "Gems")
		+ PrizesCore.AmountOf(Core.ByName.BoneToPick.Prizes, "Gems")
	check(profiles[owned].Gems == worth and profiles[owned].Loadout.Owned.Mace == 3, "one owned was not paid for")
	leave(fighter)
	leave(owned)
end

-- ============================== Console commands

local three = join(newProfile())
judge()
-- As conch does: the command's writes, then the mark.
DatabaseService.Update(three, function(profile)
	profile.Index = { Mummy = { Kills = 5000 } }
	profile.Loadout.Owned = { UZI = 1, Revolver = 1, SMG = 1, ["AK-47"] = 1, Sniper = 6 }
	return true
end)
runCheats.Mark(three)
judge()
check(next(profiles[three].Achievements) == nil, "a command finished an achievement")
leave(three)
table.insert(players, three)
three.Parent = {}
AchievementsService.OnDataLoaded(three)
judge()
check(next(profiles[three].Achievements) == nil, "a command's kills finished one on the next visit")
DatabaseService.Update(three, function(profile)
	profile.Index.Mummy.Kills += 100
	profile.Loadout.Owned["Pump Shotgun"] = 1
	return true
end)
judge()
check(has(three, "PestControl"), "100 real kills after a command's")
check(not has(three, "GunShow"), "a command's weapons counted")
-- Cleared by a command: nothing is left to hold against what is earned after.
runCheats.Mark(three)
DatabaseService.Update(three, function(profile)
	profile.Loadout.Owned = {}
	return true
end)
judge()
runCheats.Forget(three)
judge()
DatabaseService.Update(three, function(profile)
	profile.Loadout.Owned = { UZI = 1, Revolver = 1, SMG = 1, ["AK-47"] = 1, Sniper = 1 }
	return true
end)
judge()
check(has(three, "GunShow"), "5 real weapons after a command cleared them")
check(not has(three, "FullyLoaded"), "a command's level 6 counted")

local DIEHARD = Core.IndexOf[Core.ByName.Diehard.Id]
-- A best wave a command's run reached counts for nothing until a wave past it is.
local six = newProfile()
six.Records["Baseplate:Squad"] = { HighestReached = 11, HighestCompleted = 10 }
local walker = join(six)
judge()
runCheats.Mark(walker)
DatabaseService.Update(walker, function(profile)
	profile.Records["Baseplate:Squad"].HighestReached = 60
	return true
end)
judge()
runCheats.Forget(walker)
judge()
check(has(walker, "BabySteps") and not has(walker, "Diehard"), "a command's wave counted")
check(states[walker].Progress[DIEHARD] == 11, `its own best wave reads {states[walker].Progress[DIEHARD]}`)
DatabaseService.Update(walker, function(profile)
	profile.Records["Baseplate:Squad"].HighestReached = 61
	return true
end)
judge()
check(has(walker, "Diehard"), "a wave past a command's does not count")
leave(walker)

-- The console's own finish pays, has no badge, and the real thing still comes.
local four = join(newProfile())
judge()
local badgesBefore = awarded[1001] or 0
check(AchievementsService.Finish(four, Core.ByName.PestControl) == 1, "the console's finish")
judge()
check(profiles[four].Achievements.PestControl == 0, "the console's is marked given")
check((awarded[1001] or 0) == badgesBefore, "the console gave a badge")
check(states[four].Progress[1] == 100, "a given one reads whole")

-- ============================== Badges missed

ownedBadges = {}
awarded = {}
listed = 0
leave(two)
two.Parent = {}
table.insert(players, two)
task.spawn(BadgesService.OnDataLoaded, two)
task.wait(2)
check(listed == 1, `a visit asked for {listed} lists`)
local made = 0
for _ in awarded do
	made += 1
end
check(made == 11, `a visit made up {made} badges of 11`)

local NEW_ME = 1000 + Core.IndexOf[Core.ByName.NewMe.Id]
isRobloxDown = true
BadgesService.Award(one, "NewMe")
task.wait(0.1)
isRobloxDown = false
check(awarded[NEW_ME] == nil, "given while down")
task.wait(0.6)
check(awarded[NEW_ME] == 1, "a failed badge is asked for again")

-- How many have each: thousandths of the one most have, one not made yet unknown, and never 0 for one somebody has.
Board.OnStart()
-- One badge at a time with a gap after each, so it takes as long as the list does.
local asked = os.clock()
while sharesTold == nil and os.clock() - asked < 30 do
	task.wait(0.1)
end
print(string.format("the shares took %.1f s", os.clock() - asked))
check(sharesTold ~= nil, "no shares told")
if sharesTold then
	local unmade = Core.IndexOf[Core.ByName.BabySteps.Id]
	check(sharesTold[1] == 1000 and sharesTold[unmade + 1] == 250, "the shares")
	check(sharesTold[unmade] == 65535, "a badge not made yet has a share")
	check(sharesTold[30] == 1, "the rarest reads as nobody")
end
check(states[one].DoneAt[1] >= os.time() - 60, "the day it was earned")

-- ============================== The feats, in a match

local World = {}
H.Stub("ReplicatedStorage/GlobalShared/ECS/Worlds/EnemyWorld", {
	contains = function(_, entity)
		return World[entity] ~= nil
	end,
	get = function(_, entity)
		return World[entity]
	end,
	-- The bosses up, the one thing FeatsService asks for.
	query = function()
		local bosses = {}
		for entity, data in World do
			if data.IsBoss then bosses[entity] = data end
		end
		-- None of them in an ambush.
		return setmetatable(bosses, {
			__index = {
				without = function(self)
					return self
				end,
			},
		})
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Components", {})
H.Stub("ReplicatedStorage/GlobalShared/ECS/Tags", {})
local hasSoldForRun = false
H.Stub("ServerScriptService/GlobalServer/Services/PurchasesService", {
	HasSoldForRun = function()
		return hasSoldForRun
	end,
})
local CharacterService = { OnHurt = signal(), OnCharacterDied = signal(), OnCharacterReady = signal() }
local alive = {}
function CharacterService.IsAlive(player)
	return alive[player] == true
end
local EnemiesService = { OnEnemyKilled = signal(), OnEnemyDied = signal() }
local RoundService = { OnRoundCleared = signal(), OnRoundStarted = signal(), Difficulty = "Normal" }
local lateJoiner: any = nil
function RoundService.IsLateJoiner(player)
	return player == lateJoiner
end
-- No bots in this party.
H.Stub("ServerScriptService/Server/Services/BotsService", {
	Count = function()
		return 0
	end,
	Party = function()
		return {}
	end,
	SetParty = function() end,
	ResetRun = function() end,
})
H.Stub("ServerScriptService/Server/Services/CharacterService", CharacterService)
H.Stub("ServerScriptService/Server/Services/EnemiesService", EnemiesService)
H.Stub("ServerScriptService/Server/Services/RoundService", RoundService)
-- The gun each has had since the run began, and the match's clock.
local firstGuns: { [any]: any } = {}
-- What each holds of their own, and who has a loan in hand.
local ownGuns: { [any]: any } = {}
local lentTo: { [any]: true } = {}
H.Stub("ServerScriptService/Server/Services/WeaponService", {
	FirstGun = function(player)
		return firstGuns[player]
	end,
	OwnGun = function(player)
		return ownGuns[player], 1
	end,
	IsLent = function(player)
		return lentTo[player] == true
	end,
})
local TimeCore = { GameClock = 0 }
H.Stub("ReplicatedStorage/GlobalShared/Core/TimeCore", TimeCore)
local AbilityService = { OnDecoyStood = signal() }
H.Stub("ServerScriptService/GlobalServer/Services/AbilityService", AbilityService)
local FeatsService = H.require("ServerScriptService/Server/Services/FeatsService")

for _, player in table.clone(players) do
	leave(player)
end
-- A match of its own: nobody has used a command in it.
runCheats.ClearRun()
local squad = {}
for index = 1, 4 do
	squad[index] = join(newProfile())
	alive[squad[index]] = true
	CharacterService.OnCharacterReady:Fire(1, squad[index])
end
local function feat(player: any, name: string): number
	local feats = profiles[player].Feats
	return if feats then feats[name] or 0 else 0
end
local function settle()
	task.wait(1.05)
	H.step(0)
end

-- What their own Decoy dances gives them the emote; any other pose nothing.
AbilityService.OnDecoyStood:Fire(squad[1], "Handstand")
settle()
check(feat(squad[1], EFeats.DecoySixSeven) == 0, "a handstand counts as a dance")
for pose, name in { SixSeven = "SixSeven", Gangnam = "GangnamStyle", Dab = "Dab" } do
	AbilityService.OnDecoyStood:Fire(squad[1], pose)
	settle()
	settle()
	check(profiles[squad[1]].Achievements[name] ~= nil, `the Decoy's {pose} finished nothing`)
	local emote = ({ SixSeven = "67", Gangnam = "Gangnam Style", Dab = "Dab" })[pose]
	local isGiven = false
	for _, prize in Core.ByName[name].Prizes do
		if prize.Kind == "Emote" and prize.Name == emote then isGiven = true end
	end
	check(isGiven, `{name} does not pay {emote}`)
	check(profiles[squad[2]].Achievements[name] == nil, "a friend's Decoy gives it")
end
do
	local bravo = newProfile()
	bravo.Missions = { Bravo = { IsDone = true } }
	check(TitlesCore.ProgressOf(bravo, Core.ByName.RescueBravo) == 1, "Rescue Bravo done is not RESCUE BRAVO")
	bravo.Cheated = { ["Mission:Bravo"] = 1 }
	local clean = Core.Clean(bravo)
	check(TitlesCore.ProgressOf(clean, Core.ByName.RescueBravo) == 0, "one a command finished counts")
	check(bravo.Missions.Bravo.IsDone, "the save itself was changed")
end

-- A streak broken by a blow starts over; a nuke is no streak.
for _ = 1, 149 do
	EnemiesService.OnEnemyKilled:Fire(squad[1], 1)
end
CharacterService.OnHurt:Fire(1, squad[1])
EnemiesService.OnEnemyKilled:Fire(squad[1], 250)
settle()
check(feat(squad[1], EFeats.Streak) == 149, `the streak reads {feat(squad[1], EFeats.Streak)}`)
EnemiesService.OnEnemyKilled:Fire(squad[2], 250)
settle()
check(feat(squad[2], EFeats.Streak) == 20, "a nuke made a streak")

-- The last one standing, not while two are, nor with a friend still loading in.
RoundService.OnRoundCleared:Fire(3)
settle()
check(feat(squad[1], EFeats.LastStands) == 0, "a last stand with everybody up")
World.Rex = { IsBoss = true }
World.Mummy = {}
for index = 2, 4 do
	alive[squad[index]] = nil
	CharacterService.OnCharacterDied:Fire(1, squad[index], if index == 2 then "Rex" else "Mummy")
end
RoundService.Difficulty = "Hard"
RoundService.OnRoundCleared:Fire(20)
settle()
check(feat(squad[1], EFeats.LastStands) == 1, "the last one standing")
check(feat(squad[2], EFeats.LastStands) == 0, "one who was down")
check(feat(squad[2], EFeats.BossDowns) == 1 and feat(squad[3], EFeats.BossDowns) == 0, "down to a boss")
check(feat(squad[4], EFeats.WaveHard) == 20, "wave 20 on Hard")
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
settle()
check(feat(squad[3], EFeats.SquadBosses) == 1, "a boss with four")

-- A command's are dropped, though it is marked only after.
FeatsService.Count(squad[4], EFeats.Bowled, 500)
runCheats.Mark(squad[4])
settle()
check(feat(squad[4], EFeats.Bowled) == 0, "a marked run's feat was written")
judge()
check(has(squad[1], "NobodyLeftBehind") and has(squad[2], "SnackTime"), "the feats finish theirs")

-- ============================== The hardest: alone, unhit, nothing bought

local function emptyRun()
	for _, player in table.clone(players) do
		FeatsService.OnPlayerDisconnected(player)
		leave(player)
	end
	World = {}
	runCheats.ClearRun()
	hasSoldForRun = false
end
local function comeIn(): any
	local player = join(newProfile())
	FeatsService.OnPlayerConnected(player)
	alive[player] = true
	CharacterService.OnCharacterReady:Fire(1, player)
	return player
end
local function clear(first: number, last: number)
	for round = first, last do
		RoundService.OnRoundStarted:Fire(round)
		RoundService.OnRoundCleared:Fire(round)
	end
end
local HARDEST = { "WaveAlone", "WaveUnhit", "WaveHellUnhit", "CleanBosses", "WaveHellUnbought" }
-- `want` in HARDEST's order.
local function reads(player: any, what: string, want: { number })
	settle()
	for index, name in HARDEST do
		check(feat(player, EFeats[name]) == want[index], `{what}: {name} reads {feat(player, EFeats[name])}`)
	end
end

emptyRun()
RoundService.Difficulty = "Hell"
local lone = comeIn()
clear(1, 19)
World.Rex = { IsBoss = true }
RoundService.OnRoundStarted:Fire(20)
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
World.Rex = nil
RoundService.OnRoundCleared:Fire(20)
reads(lone, "alone on Hell, unhit", { 20, 20, 20, 1, 20 })
judge()
for _, name in { "NotAScratch", "Flawless", "Impossible", "HellAndBack" } do
	check(has(lone, name), `unhit on Hell did not finish {name}`)
end
check(not has(lone, "LoneWolf") and not has(lone, "KingOfHell"), "finished by wave 20")

-- A blow between bosses ends the waves' and not the next boss's; one while it is up ends both.
CharacterService.OnHurt:Fire(1, lone)
clear(21, 39)
World.Queen = { IsBoss = true }
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
reads(lone, "hit after wave 20", { 39, 20, 20, 2, 39 })
CharacterService.OnHurt:Fire(1, lone)
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
reads(lone, "hit by a boss", { 39, 20, 20, 2, 39 })

-- Something bought: none of them from here on.
hasSoldForRun = true
clear(40, 50)
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
reads(lone, "after a purchase", { 39, 20, 20, 2, 39 })
check(feat(lone, EFeats.WaveHell) == 50, "a purchase took the plain wave's")

-- A friend who came and went; and a run begun after they had gone.
emptyRun()
local host = comeIn()
clear(1, 5)
local friend = comeIn()
FeatsService.OnPlayerDisconnected(friend)
leave(friend)
clear(6, 10)
reads(host, "a friend came and went", { 5, 5, 5, 0, 10 })
RoundService.Difficulty = "Normal"
clear(1, 12)
reads(host, "the next run, alone", { 12, 12, 5, 0, 10 })

-- OLD SCHOOL: alone with the Pistol from the first wave; any other gun and the count stops, and so does a purchase.
local GunsById = H.require("ReplicatedStorage/GlobalShared/Core/DataCore").Weapons.ById
local EWeaponsIds = H.require("ReplicatedStorage/Types/Enums/Data/EWeaponsIds")
emptyRun()
local purist = comeIn()
firstGuns[purist] = GunsById[EWeaponsIds.Uzi]
clear(1, 3)
settle()
check(feat(purist, EFeats.WavePistol) == 0, "the UZI passes for the Pistol")
firstGuns[purist] = GunsById[EWeaponsIds.Glock19]
clear(1, 6)
firstGuns[purist] = nil
clear(7, 12)
settle()
check(feat(purist, EFeats.WavePistol) == 6, "a step of the ladder did not stop the Pistol's waves")
firstGuns[purist] = GunsById[EWeaponsIds.Glock19]
clear(1, 8)
hasSoldForRun = true
clear(9, 10)
settle()
check(feat(purist, EFeats.WavePistol) == 8, "a purchase did not stop the Pistol's waves")
hasSoldForRun = false
clear(1, 10)
settle()
judge()
check(has(purist, "OldSchool"), "wave 10 with the Pistol did not finish OLD SCHOOL")

-- IN A HURRY: the run's first boss alone, in time, on Hard or harder, nothing bought, and not for who came in late.
local function bossAt(difficulty: string, seconds: number)
	RoundService.Difficulty = difficulty
	RoundService.OnRoundStarted:Fire(1)
	TimeCore.GameClock += seconds
	EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
end
emptyRun()
local runner, tagalong = comeIn(), comeIn()
lateJoiner = tagalong
bossAt("Normal", 100)
bossAt("Hard", 361)
EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
hasSoldForRun = true
bossAt("Hard", 300)
hasSoldForRun = false
settle()
check(feat(runner, EFeats.FastBosses) == 0, "a boss on Normal, late, second or bought is a fast one")
bossAt("Nightmare", 360)
settle()
check(feat(runner, EFeats.FastBosses) == 1 and feat(tagalong, EFeats.FastBosses) == 0, "a fast boss on Nightmare")
judge()
check(has(runner, "InAHurry"), "a fast boss did not finish IN A HURRY")
lateJoiner = nil

-- The emotes' three: waves in a row unhit on Hard, a boss unhit on Hard in a squad, wave 20 with four and nobody down.
emptyRun()
do
	local four = {}
	for index = 1, 4 do
		four[index] = comeIn()
	end
	RoundService.Difficulty = "Normal"
	clear(1, 6)
	settle()
	check(feat(four[1], EFeats.CleanWaves) == 0, "waves on Normal count as on Hard")
	RoundService.Difficulty = "Hard"
	clear(1, 4)
	RoundService.OnRoundStarted:Fire(5)
	CharacterService.OnHurt:Fire(1, four[1])
	CharacterService.OnHurt:Fire(1, four[1])
	RoundService.OnRoundCleared:Fire(5)
	clear(6, 9)
	settle()
	judge()
	check(feat(four[1], EFeats.CleanWaves) == 4, `hit in the fifth: {feat(four[1], EFeats.CleanWaves)} in a row`)
	check(not has(four[1], "WhileTheyPartied"), "four waves in a row finish it")
	check(feat(four[2], EFeats.CleanWaves) == 9 and has(four[2], "WhileTheyPartied"), "five unhit do not")
	clear(10, 10)
	settle()
	judge()
	check(has(four[1], "WhileTheyPartied"), "five in a row after a blow do not")

	World = { Rex = { IsBoss = true } }
	CharacterService.OnHurt:Fire(1, four[3])
	EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
	RoundService.Difficulty = "Normal"
	EnemiesService.OnEnemyDied:Fire(nil, { IsBoss = true })
	settle()
	judge()
	check(has(four[2], "InfiniteAura") and feat(four[2], EFeats.UnhitBosses) == 1, "a boss unhit on Hard")
	check(not has(four[3], "InfiniteAura"), "one the boss's fight hit has it")
	RoundService.Difficulty = "Hard"

	clear(11, 20)
	settle()
	judge()
	check(has(four[4], "MonkeySee"), "wave 20 with four up")
	clear(1, 3)
	CharacterService.OnCharacterDied:Fire(1, four[4], "Mummy")
	CharacterService.OnCharacterReady:Fire(1, four[4])
	local fifth = profiles[four[1]].Feats
	fifth.WaveTogether = 0
	clear(4, 20)
	settle()
	check(feat(four[1], EFeats.WaveTogether) <= 3, "one got back up and it still counts")
	World = {}
end

-- The lab's and the market's: 25 brews over every recipe, a command's apart, and every weapon only the Queen sells.
local BlackMarketCore = H.require("ReplicatedStorage/GlobalShared/Core/BlackMarketCore")
emptyRun()
local brewer = join(newProfile())
judge()
DatabaseService.Update(brewer, function(profile)
	profile.Mutation = { Found = { A = { Brewed = 20 }, B = { Brewed = 4 } } }
	for index, gun in BlackMarketCore.Exclusive do
		if index > 1 then profile.Loadout.Owned[gun.Name] = 1 end
	end
	return true
end)
judge()
check(not has(brewer, "MadScientist") and not has(brewer, "WebCollector"), "24 brews and all but one weapon")
runCheats.Mark(brewer)
DatabaseService.Update(brewer, function(profile)
	profile.Mutation.Found.C = { Brewed = 9 }
	return true
end)
judge()
runCheats.Forget(brewer)
judge()
check(not has(brewer, "MadScientist"), "a command's brews counted")
DatabaseService.Update(brewer, function(profile)
	profile.Mutation.Found.B.Brewed = 5
	profile.Loadout.Owned[BlackMarketCore.Exclusive[1].Name] = 1
	return true
end)
judge()
check(has(brewer, "MadScientist") and has(brewer, "WebCollector"), "25 brews and every weapon")

-- A command's run leaves nothing.
emptyRun()
local cheat = comeIn()
runCheats.Mark(cheat)
clear(1, 50)
reads(cheat, "a command's run", { 0, 0, 0, 0, 0 })

-- NO GUNS ALLOWED, JUST BORROWING IT, CASE CLOSED and PERFECT ATTENDANCE.
do
	local function gunNamed(name: string)
		for _, gun in DataCore.Weapons.Every do
			if gun.Name == name then return gun end
		end
		error(name)
	end
	emptyRun()
	local brute, shooter = comeIn(), comeIn()
	RoundService.OnRoundStarted:Fire(1)
	ownGuns[brute], ownGuns[shooter] = gunNamed("Knight Sword"), gunNamed("Knight Sword")
	clear(1, 5)
	-- A loan of a gun is forgiven, and its kills are the loan's.
	lentTo[brute] = true
	EnemiesService.OnEnemyKilled:Fire(brute, 60)
	lentTo[brute] = nil
	-- One kill with a gun between two waves ends it, whatever is held when the wave is over.
	ownGuns[shooter] = gunNamed("SCAR")
	EnemiesService.OnEnemyKilled:Fire(shooter, 1)
	ownGuns[shooter] = gunNamed("Spear")
	clear(6, 19)
	settle()
	check(feat(brute, EFeats.WaveMelee) == 19 and not has(brute, "NoGunsAllowed"), "19 waves of melee")
	check(feat(shooter, EFeats.WaveMelee) == 5, `a gun between: {feat(shooter, EFeats.WaveMelee)} waves`)
	-- The Shark Launcher bites, and is a launcher.
	check(gunNamed("Shark Launcher").Kinds[1] ~= "Melee", "the Shark Launcher passes for a melee weapon")
	clear(20, 20)
	settle()
	judge()
	check(has(brute, "NoGunsAllowed"), "wave 20 with melee alone did not finish it")
	check(feat(brute, EFeats.LoanKills) == 60 and not has(brute, "JustBorrowingIt"), "the loan's kills")
	lentTo[brute] = true
	EnemiesService.OnEnemyKilled:Fire(brute, 40)
	settle()
	judge()
	check(has(brute, "JustBorrowingIt"), "100 kills with a loan did not finish it")
	lentTo[brute] = nil
	table.clear(ownGuns)

	local MissionsCore = H.require("ReplicatedStorage/GlobalShared/Core/MissionsCore")
	local story = newProfile()
	story.Missions, story.DifficultyBest = {}, {}
	local closed = Core.ByName.CaseClosed
	local last: string = ""
	for _, mission in MissionsCore.LIST do
		if not mission.Enabled then continue end
		last = mission.Name
		story.Missions[last] = { IsDone = true }
		story.DifficultyBest[MapsCore.DifficultyKey(last, "Normal")] = MapsCore.BossBest(1)
	end
	check(TitlesCore.ProgressOf(story, closed) == Core.TargetOf(closed), "every mission finished does not finish it")
	story.DifficultyBest[MapsCore.DifficultyKey(last, "Normal")] = nil
	check(TitlesCore.ProgressOf(story, closed) == Core.TargetOf(closed) - 1, "a boss left standing counts as finished")

	local attendance = Core.ByName.PerfectAttendance
	local DAYS = tonumber(
		string.match(
			fs.readFile(process.args[1] .. "/src/Lobby/Shared/Core/DailyRewardsCore.luau"),
			"DailyRewardsCore.DAYS = (%d+)"
		)
	)
	check(Core.TargetOf(attendance) == DAYS, "PERFECT ATTENDANCE asks for another number of days than there are")
	local regular = join(newProfile())
	local function claimed(day: number)
		DatabaseService.Update(regular, function(profile)
			profile.Daily = { Day = day, LastDay = day }
			return true
		end)
		judge()
	end
	claimed(27)
	check(not has(regular, "PerfectAttendance"), "27 days finish it")
	claimed(28)
	check(has(regular, "PerfectAttendance"), "28 days do not")
	claimed(1)
	check(TitlesCore.ProgressOf(profiles[regular], attendance) == DAYS, "the next cycle takes it back")
end

-- FINAL BOSS: wave 100's boss in each mission that has him, on each difficulty.
do
	local MissionsCore = H.require("ReplicatedStorage/GlobalShared/Core/MissionsCore")
	local final = Core.ByName[TitlesCore.FINAL]
	check((final ~= nil) == IS_DEEP, "FINAL BOSS is where the giants are not, or the other way round")
	local isListed = false
	for _, entry in TitlesCore.TITLES do
		if entry.Name == "Final Boss" then isListed = true end
	end
	check(isListed == IS_DEEP, "its title is listed where it cannot be won, or the other way round")
	-- A mission on a map with no giants can never be finished: one added so is told here.
	for _, mission in DataCore.Missions.Every do
		if mission.Enabled and not table.find(MissionsCore.FINALS, mission) then
			print(
				`NOTE: {mission.Name} has no wave 100 boss, so FINAL BOSS does not ask for it ({mission.MapName}, MapsCore.DEEP)`
			)
		end
	end
	if final then
		local core = DataCore.Enemies.ById[MapsCore.LAST_BOSS]
		local other = DataCore.Enemies.ById[MapsCore.DEEP.Giants[4]]
		check(core.Name == "The Core", `the last boss is {core.Name}`)
		check(Core.TargetOf(final) == #MissionsCore.FINALS * 4, "its target")
		check(#MissionsCore.FINALS == 4, `{#MissionsCore.FINALS} missions have him, not 4`)
		local function wins(player: any): number
			settle()
			return TitlesCore.ProgressOf(profiles[player], final)
		end
		local function fell(enemy: any)
			EnemiesService.OnEnemyDied:Fire(nil, enemy, nil)
		end

		emptyRun()
		local hunter, tag = comeIn(), comeIn()
		lateJoiner = tag
		RoundService.MissionName, RoundService.Difficulty = "Crystals", "Normal"
		fell(other)
		check(wins(hunter) == 0, "another giant counts as him")
		fell(core)
		check(wins(hunter) == 1 and wins(tag) == 0, "a win counts once, and for nobody who came late")
		fell(core)
		check(wins(hunter) == 1, "the same mission and difficulty twice is two")
		RoundService.MissionName = nil
		fell(core)
		check(wins(hunter) == 1, "a run with no mission counts")
		RoundService.MissionName, RoundService.Difficulty = "Crystals", "Hard"
		hasSoldForRun = true
		fell(core)
		check(wins(hunter) == 1, "a run something was bought for counts")
		hasSoldForRun = false
		lateJoiner = nil
		for _, mission in MissionsCore.FINALS do
			for _, difficulty in MapsCore.DIFFICULTIES do
				if mission.Name == "TRex" and difficulty == "Hell" then continue end
				RoundService.MissionName, RoundService.Difficulty = mission.Name, difficulty
				fell(core)
			end
		end
		check(wins(hunter) == 15 and not has(hunter, TitlesCore.FINAL), "fifteen of sixteen finish it")
		check(#states[hunter].Finals == 16 and states[hunter].Finals[16] == 0, "the card's cells")
		runCheats.Mark(hunter)
		RoundService.MissionName, RoundService.Difficulty = "TRex", "Hell"
		fell(core)
		check(wins(hunter) == 15, "a command's run counts")
		emptyRun()
		hunter = comeIn()
		profiles[hunter].Feats = {}
		for _, mission in MissionsCore.FINALS do
			for _, difficulty in MapsCore.DIFFICULTIES do
				RoundService.MissionName, RoundService.Difficulty = mission.Name, difficulty
				fell(core)
			end
		end
		check(wins(hunter) == 16, "sixteen")
		judge()
		check(has(hunter, TitlesCore.FINAL), "every one of them does not finish it")
		-- A mission added later asks it again of nobody who has it.
		profiles[hunter].Feats = {}
		check(wins(hunter) == 16, "one who has it loses it")
		RoundService.MissionName, RoundService.Difficulty = nil, "Normal"
	end
end

-- 100%: every other one, none of them the console's.
emptyRun()
local all = newProfile()
for _, entry in Core.LIST do
	if entry.Name ~= "HundredPercent" then all.Achievements[entry.Name] = os.time() end
end
all.Achievements.Impossible = 0
local collector = join(all)
judge()
-- Those asking for a boss nobody can meet yet are out of the count (TitlesCore.ASKS_FOR_BOSS holds every one).
local waiting = 0
for _, entry in Core.LIST do
	if entry.Goal.Kind ~= "Boss" then continue end
	local bossId = TitlesCore.ASKS_FOR_BOSS[entry.Name]
	local boss = if bossId then DataCore.Enemies.ById[bossId] else nil
	check(boss ~= nil and boss.Name == entry.Goal.Of, `{entry.Name} is not in TitlesCore.ASKS_FOR_BOSS`)
	if bossId and not IndexCore.IsBossPlayed(bossId) then
		waiting += 1
	end
end
print(`100% asks for {Core.COUNT - 1 - waiting}: {waiting} wait for a boss with no map`)
check(states[collector].Progress[Core.COUNT] == Core.COUNT - 2 - waiting, "100% counted a given one")
check(not has(collector, "HundredPercent"), "100% with one given")
DatabaseService.Update(collector, function(profile)
	profile.Achievements.Impossible = os.time()
	return true
end)
judge()
check(has(collector, "HundredPercent"), "every other one did not finish 100%")

-- ============================== The tab (AchievementsController), its pieces and its flights faked

local clock = 100
local function sourceOf(value: any)
	return function(...: any)
		if select("#", ...) == 0 then return value end
		value = ...
		return value
	end
end
local function call(fn: any)
	return fn()
end
local UI = "StarterPlayer/StarterPlayerScripts/GlobalClient/UI/"
local CONTROLLER = "StarterPlayer/StarterPlayerScripts/Client/Controllers/AchievementsController"
H.Stub("ReplicatedStorage/Packages/vide", { source = sourceOf, batch = call, untrack = call })
H.Stub(UI .. "UiClock", {
	Now = function()
		return clock
	end,
	Motion = function()
		return function() end
	end,
})
-- Where the wall was brought to, by what Wall.SpanOf says of each medal: its index.
local followed: { number } = {}
H.Stub(UI .. "Scrollbar", {
	Follow = function(_, top)
		table.insert(followed, top)
	end,
})
local rarityLooks = {}
for name in Core.RARITY_ORDER do
	rarityLooks[name] = { Accent = name, Pick = `Pick{name}` }
end
H.Stub(UI .. "Theme", { Rarities = rarityLooks, Palette = {} })
H.Stub(UI .. "OrderLook", {})
-- A payout that lands half of what it carries a step.
local thrown = { Gems = 0, Xp = 0 }
H.Stub(UI .. "GemPayout", {
	Build = function(_, _, picture)
		local kind = if picture then "Xp" else "Gems"
		local left, tell = 0, nil
		return {
			Layer = {},
			Burst = function(_, amount, _, onLanding)
				if tell and left > 0 then tell(0) end
				thrown[kind] += amount
				left, tell = amount, onLanding
			end,
			Step = function()
				if left <= 0 then return false end
				left = if left > 5 then left // 2 else 0
				tell(left)
				return left > 0
			end,
		}
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/frameLabel", function(_, fn)
	return fn
end)
H.Stub("ProfileController", { Level = 5, Xp = 40 })
H.Stub(
	"ReplicatedStorage/GlobalShared/Core/SoundsCore",
	setmetatable({}, {
		__index = function()
			return function() end
		end,
	})
)
local frames = {}
H.StubService("RunService", {
	PreRender = {
		Connect = function(_, fn)
			table.insert(frames, fn)
		end,
	},
	IsStudio = function()
		return true
	end,
})
local hear, saidSeen = nil, 0
local equipped = {}
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/NetworkMeta", {
	Server = {
		Achievements = {
			State = {
				On = function(fn)
					hear = fn
				end,
			},
			Shares = { On = function() end },
		},
	},
	Client = {
		Achievements = { Seen = {
			Fire = function()
				saidSeen += 1
			end,
		} },
		Loadout = { Equip = {
			Fire = function(id)
				table.insert(equipped, id)
			end,
		} },
	},
})
local pageActions
H.Stub(`{CONTROLLER}/Wall`, {
	SpanOf = function(index)
		return index, index + 1
	end,
})
H.Stub(`{CONTROLLER}/Stage`, {
	Build = function(_, actions)
		pageActions = actions
		return {}
	end,
})
H.Stub(`{CONTROLLER}/Page`, {})
-- The weapons screen's levels, and a reveal that ends when it is answered.
local levels: { [number]: number } = {}
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/WeaponsController", {
	Levels = function()
		return levels
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/lobbyGuide", {
	IsHeld = function()
		return false
	end,
})
local revealed, answer = {}, nil :: any
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/weaponReveal", {
	Warm = function() end,
	Play = function(gun, _, onEnd, options)
		table.insert(revealed, gun.Name)
		answer = { End = onEnd, Equip = options.Choice.Equip, Asking = options.Choice.OnAsking }
		return onEnd
	end,
})
for _, name in { "heldPrizes", "prizeFlights" } do
	H.Replace(
		`StarterPlayer/StarterPlayerScripts/Client/Utils/{name}`,
		`{process.args[1]}/src/Lobby/Client/Utils/{name}.luau`
	)
end
for _, name in { "init", "Parts", "Play", "Types" } do
	H.Replace(
		if name == "init" then CONTROLLER else `{CONTROLLER}/{name}`,
		`{process.args[1]}/src/Lobby/Client/Controllers/AchievementsController/{name}.luau`
	)
end
local Tab = H.require(CONTROLLER)
Tab.OnStart()
Tab.BuildStage()
Tab.BuildPayouts(sourceOf(1), Tab.HeldXp)
local function thing()
	return { Parent = {}, AbsolutePosition = vector.zero, AbsoluteSize = vector.zero }
end
Tab.SetGemsTarget(thing())
Tab.SetXpTarget(thing())
for order = 1, 2 do
	pageActions.MarkPrize("Stage", order, thing())
end
for index in Core.LIST do
	local medal = thing()
	medal.FindFirstAncestorWhichIsA = function()
		return nil
	end
	pageActions.MarkMedal(index, medal)
end
pageActions.MarkWindow(thing())

-- What the server would say with `names` finished, and `seenNames` shown before.
-- `moved`: counts of some not finished, further on than at the last look.
local function tell(names: { string }, seenNames: { string }, moved: { [string]: number }?)
	local done, progress, seen = {}, table.create(Core.COUNT, 0), table.create(Core.COUNT, 0)
	for _, name in names do
		local entry = Core.ByName[name]
		table.insert(done, entry.Id)
		progress[Core.IndexOf[entry.Id]] = Core.TargetOf(entry)
	end
	for _, name in seenNames do
		local entry = Core.ByName[name]
		seen[Core.IndexOf[entry.Id]] = Core.TargetOf(entry)
	end
	for name, count in moved or {} do
		progress[Core.IndexOf[Core.ByName[name].Id]] = count
	end
	hear(done, table.create(#done, 1797379200), progress, seen)
end
local function run(seconds: number)
	for _ = 1, math.ceil(seconds * 30) do
		clock += 1 / 30
		for _, frame in frames do
			frame()
		end
	end
end

-- What `names` pay in all.
local function pays(kind: string, names: { string }): number
	local total = 0
	for _, name in names do
		total += PrizesCore.AmountOf(Core.ByName[name].Prizes, kind)
	end
	return total
end

local five = { "PestControl", "Extinct", "BugSpray", "SeenItAll", "NightTerror" }
local four = { "Extinct", "BugSpray", "SeenItAll", "NightTerror" }
local gemsOfFour, xpOfFour = pays("Gems", four), pays("Xp", four)
tell(five, { "PestControl" })
check(Tab.UnseenCount() == 4, `{Tab.UnseenCount()} unseen of 4`)
check(Tab.WaitingXp() == xpOfFour, `{Tab.WaitingXp()} XP waits`)
check(Tab.HeldGems() == 0 and Tab.HeldXp() == 0, "held before it is paid")
Tab.SetOpen(true, clock)
Tab.SetShown(true, clock)
check(saidSeen == 1 and Tab.HeldGems() == 0, "asked for as the look begins, held only once paid")
tell(five, five)
check(Tab.HeldGems() == gemsOfFour and Tab.HeldXp() == xpOfFour, `held {Tab.HeldGems()} Gems {Tab.HeldXp()} XP`)
run(4)
check(
	Tab.HeldGems() < gemsOfFour and Tab.HeldGems() >= pays("Gems", { "SeenItAll", "NightTerror" }) - 400,
	"the first to land after 4 s"
)
run(20)
check(Tab.HeldGems() == 0 and Tab.HeldXp() == 0, "everything has landed")
check(thrown.Gems == gemsOfFour and thrown.Xp == xpOfFour, `threw {thrown.Gems} Gems and {thrown.Xp} XP`)
check(saidSeen == 1 and Tab.UnseenCount() == 0, "seen, once")
-- The State the server sends back, and a second look: nothing again.
tell(five, five)
Tab.SetShown(false, clock)
Tab.SetShown(true, clock)
run(5)
check(thrown.Gems == gemsOfFour and saidSeen == 1, "a second look paid or told again")

-- A look cut short lets everything through and counts as one.
local eight = table.clone(five)
table.insert(eight, "Curator")
table.insert(eight, "Unbreakable")
table.insert(eight, "HellAndBack")
tell(eight, five)
check(
	Tab.HeldGems() == 0 or Tab.HeldGems() == pays("Gems", { "Curator", "Unbreakable", "HellAndBack" }),
	"held while the tab is up"
)
run(0.5)
Tab.SetShown(false, clock)
Tab.SetOpen(false, clock)
run(3)
check(Tab.HeldGems() == 0 and Tab.UnseenCount() == 0 and saidSeen == 2, "a look cut short")
-- An old State still on its way says they are unseen: never held twice.
tell(eight, five)
check(Tab.HeldGems() == 0, "held again by a late State")

-- A press sends the one on the stage home sooner, its prizes all the same.
local nine = table.clone(eight)
table.insert(nine, "Apocalypse")
tell(nine, eight)
thrown.Gems = 0
Tab.SetOpen(true, clock)
Tab.SetShown(true, clock)
local from = clock
while thrown.Gems == 0 and clock < from + 30 do
	run(1 / 30)
	if clock > from + 1.5 then pageActions.Skip() end
end
local took = clock - from
run(3)
check(thrown.Gems == pays("Gems", { "Apocalypse" }), "a hurried one paid")
check(took < 4.5, `a hurried look took {took} s`)

-- A look that gives two weapons shows one after the other, each over its question; one had already is not shown, and a tab
-- shut on one shows no more of them.
do
	local LoadoutCore = H.require("ReplicatedStorage/GlobalShared/Core/LoadoutCore")
	local function idOf(name: string): number
		return LoadoutCore.ByName[name].Id
	end
	Tab.SetShown(false, clock)
	run(3)
	levels = { [idOf("Yo-Yo")] = 1 }
	local more = table.clone(nine)
	for _, name in { "Exterminator", "CrowdControl", "HeavyHitter" } do
		table.insert(more, name)
	end
	tell(more, nine)
	Tab.SetShown(true, clock)
	tell(more, more)
	levels = { [idOf("Yo-Yo")] = 1, [idOf("Knight Sword")] = 1, [idOf("Mace")] = 1 }
	local started = clock
	while #revealed == 0 and clock < started + 40 do
		run(1 / 30)
	end
	check(#revealed == 1, `{#revealed} revealed first`)
	answer.Asking(true)
	check(Tab.IsAsking(), "it asks nothing")
	run(3)
	check(#revealed == 1, "the next came over the first")
	answer.Equip()
	answer.End()
	check(#equipped == 1 and equipped[1] == idOf(revealed[1]), "EQUIP put nothing on")
	check(#revealed == 2 and not Tab.IsAsking(), "the second did not follow")
	answer.End()
	run(1)
	check(#revealed == 2 and not table.find(revealed, "Yo-Yo"), "one they had was revealed")

	table.insert(more, "MowedDown")
	tell(more, more)
	Tab.SetShown(false, clock)
	run(1)
	table.clear(revealed)
	levels[idOf("Spear")] = nil
	local last = table.clone(more)
	table.insert(last, "BoneToPick")
	tell(last, more)
	Tab.SetShown(true, clock)
	tell(last, last)
	levels[idOf("Spear")] = 1
	run(0.3)
	Tab.SetShown(false, clock)
	run(8)
	check(#revealed == 0, "a tab shut before its moment revealed one")
end

-- Opened on one (the weapons screen's ACHIEVEMENT): the wall goes to it, with nothing to play and after a look.
do
	local function opensOn(
		name: string,
		done: { string },
		seenNames: { string },
		what: string,
		moved: { [string]: number }?
	)
		Tab.SetShown(false, clock)
		run(2)
		tell(done, seenNames, moved)
		table.clear(followed)
		Tab.SetShown(true, clock, name)
		tell(done, done, moved)
		run(40)
		local index = Core.IndexOf[Core.ByName[name].Id]
		check(followed[#followed] ~= nil, `{what}: the wall stayed where it was`)
		if #done == #seenNames then check(followed[#followed] == index, `{what}: the wall went to another`) end
	end
	local done = { "PestControl", "Extinct" }
	opensOn("CrowdControl", done, done, "nothing new")
	opensOn("ArmedToTheTeeth", done, done, "nothing new, another")
	-- A weapon won moves ARMED TO THE TEETH's bar: the next look fills it first, and once dropped the scroll for that.
	opensOn("CrowdControl", done, done, "a bar to fill first", { ArmedToTheTeeth = 2 })
	opensOn("CrowdControl", done, { "PestControl" }, "one to play first")
end

-- Every screen a gun's slab opens is watched, or its EXIT leaves the player in the lobby and not on the gun.
do
	local file = `{process.args[1]}/src/Lobby/Client/Controllers/LobbyController/init.luau`
	local text = require("@lune/fs").readFile(file)
	local watched =
		string.match(text, "vide%.effect%(function%(%)([^\n]*\n[%s%w%.%(%)]-)vide%.untrack%(backToWeapons%)")
	check(watched ~= nil, "nothing watches for the way back to the weapons")
	local count = 0
	for screen in string.gmatch(text, "swap%.Back = { IsOpen = (%w+)%.IsOpen") do
		count += 1
		check(
			string.find(watched or "", `{screen}.IsOpen()`, 1, true) ~= nil,
			`{screen}'s EXIT does not go back to the gun`
		)
	end
	check(count >= 4, `{count} screens go back to the gun`)
end

print(if failures == 0 then "every check passed" else `{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
