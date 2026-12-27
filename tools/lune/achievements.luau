-- The achievements through the real modules (AchievementsCore, AchievementsService, AchievementsBoardService,
-- BadgesService, FeatsService), with the profile store, the network and Roblox's badges faked. Run from the repo root,
-- after changing an achievement, a goal (TitlesCore) or what decides one:
--   lune run tools/lune/achievements.luau "$PWD"          the checks
--   lune run tools/lune/achievements.luau "$PWD" list     and the whole list, as a table, with what it pays
--   lune run tools/lune/achievements.luau "$PWD" json     the list alone, for tools/badges/catalog.py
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
				Fire = function(player, done, doneAt, progress, seen)
					states[player] = { Done = done, DoneAt = doneAt, Progress = progress, Seen = seen }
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
	end,
})

local awarded, listed = {}, 0
local ownedBadges = {}
local isRobloxDown = false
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
		return { AwardCount = if badgeId == 1001 then 2000 elseif badgeId == 1030 then 1 else 500 }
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

local Core = H.require("ReplicatedStorage/GlobalShared/Core/AchievementsCore")
local TitlesCore = H.require("ReplicatedStorage/GlobalShared/Core/TitlesCore")
local DataCore = H.require("ReplicatedStorage/GlobalShared/Core/DataCore")
local IndexCore = H.require("ReplicatedStorage/GlobalShared/Core/IndexCore")
local EPlaceIds = H.require("ReplicatedStorage/Types/Enums/EPlaceIds")
local EFeats = H.require("ReplicatedStorage/Types/Enums/EFeats")
local EBadges = H.require("ReplicatedStorage/Types/Enums/EBadges")
local EIcons = H.require("ReplicatedStorage/Types/Enums/EIcons")
for name in EBadges do
	check(Core.ByName[name] ~= nil, `EBadges names {name}, which is no achievement`)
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
	}
do
	check(has(two, name), `a veteran has no {name}`)
end
check(#completed == 9, `a veteran was told of {#completed}`)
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
check(made == 8, `a visit made up {made} badges of 8`)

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
task.wait(8)
check(sharesTold ~= nil, "no shares told")
if sharesTold then
	check(sharesTold[1] == 1000 and sharesTold[3] == 250, "the shares")
	check(sharesTold[2] == 65535, "a badge not made yet has a share")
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
H.Stub("ServerScriptService/Server/Services/CharacterService", CharacterService)
H.Stub("ServerScriptService/Server/Services/EnemiesService", EnemiesService)
H.Stub("ServerScriptService/Server/Services/RoundService", RoundService)
-- The gun each has had since the run began, and the match's clock.
local firstGuns: { [any]: any } = {}
H.Stub("ServerScriptService/Server/Services/WeaponService", {
	FirstGun = function(player)
		return firstGuns[player]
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
H.Stub(UI .. "Scrollbar", { Follow = function() end })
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
	Client = { Achievements = { Seen = {
		Fire = function()
			saidSeen += 1
		end,
	} } },
})
local pageActions
H.Stub(`{CONTROLLER}/Wall`, {
	SpanOf = function()
		return 0, 1
	end,
})
H.Stub(`{CONTROLLER}/Stage`, {
	Build = function(_, actions)
		pageActions = actions
		return {}
	end,
})
H.Stub(`{CONTROLLER}/Page`, {})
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

-- What the server would say with `names` finished, and `seenNames` shown before.
local function tell(names: { string }, seenNames: { string })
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

print(if failures == 0 then "every check passed" else `{failures} failed`)
process.exit(if failures == 0 then 0 else 1)
