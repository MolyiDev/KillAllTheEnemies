-- The player's saved profile, in both places (GDD 10): one session-locked DocumentService document per player.
--
-- WRITES GO THROUGH Update: the cache is deep-frozen, so a write clones it, changes the clone and sets it back. Each
-- write is checked before it is kept (a NaN, a wrong type, anything a DataStore cannot hold is put back as it was):
-- one bad value would otherwise stop every save of that player for the rest of their visit.
-- NOTHING SAVES ON A GRANT: DocumentService writes the cache on its autosave (every 150 s) and when the document
-- closes (the player leaving, the server shutting down). The one exception is what was paid for with Robux
-- (SaveAsync: a receipt, a gift's pick, a gift taken), because Roblox never sends a receipt again once it is told it
-- was granted.
--
-- A DAMAGED SAVE IS REPAIRED, NEVER REFUSED (`repair`): what is wrong is replaced with a new player's, the save as it
-- was read is kept in it (Recovery), the player is told and the server logs an error, so a developer can put it back
-- (`savebackup`). A key added to DEFAULT is filled in as a save loads: no migration. A migration is for a key that
-- changes meaning or shape (MIGRATIONS). Only a save written by a newer server is refused: it is not damaged, and
-- "repaired" here it would roll the player back.
local DataStoreService = game:GetService("DataStoreService")
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local DocumentService = require(ReplicatedStorage.Packages.DocumentService)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local userKey = require(ServerScriptService.GlobalServer.Utils.userKey)
local getStoreName = require(ReplicatedStorage.GlobalShared.Utils.Functions.getStoreName)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- The saves asked for on one document. Waiting: the threads the next one answers. At: when its last write began, the
-- autosave's included.
type TSave = { Waiting: { thread }, IsRunning: boolean, At: number }

-- How the saves have gone since this server started (`savehealth`).
export type THealth = {
	Loads: number,
	LoadFailures: number,
	Repairs: number,
	Steals: number,
	Saves: number,
	SaveFailures: number,
	CloseFailures: number,
	WritesMended: number,
	LastError: string?,
}

local onDataLoaded = Ignis.RegisterLifecycle("OnDataLoaded") :: Ignis.Lifecycle<Player>

-- Receipts kept for duplicate protection. Roblox retries a receipt until it is acknowledged, for days at most, so
-- the most recent ones are all that can come back.
local MAX_RECEIPTS = 200

-- The least time between a document's last write and one SaveAsync makes: what is asked for meanwhile shares the next.
local SAVE_SPACING = 6

-- Seconds. A store that will not answer is tried for LOAD_PATIENCE before the player is sent away (each open already
-- retries for ~15 s on its own). A save another server holds is taken after that first ~15 s: a crashed server's
-- player would otherwise wait longer for nothing, and their Robux receipts with them.
-- A close that failed is tried again after each of CLOSE_WAITS. A rejoin waits CLOSE_WAIT at most for its last
-- visit's close here. SHUTDOWN is what a closing server spends on its saves (Roblox gives it 30).
local Tune = table.freeze({
	LOAD_PATIENCE = 60,
	OPEN_RETRY = 2,
	CLOSE_WAITS = table.freeze({ 5, 15, 30, 60, 120 }),
	CLOSE_WAIT = 20,
	SHUTDOWN = 25,
	-- Reasons a Recovery keeps, the oldest dropped first.
	MAX_REASONS = 20,
	-- Tables deeper than this in a write are taken for a cycle (the profile's deepest is a handful).
	MAX_DEPTH = 32,
	-- A report's values are cut to this many characters, and its trace of the writing code to this many calls.
	SAMPLE = 100,
	TRACE_CALLS = 6,
})

-- A migration that threw hands this on instead of its result (MIGRATIONS' `guarded`), for `repair` to find.
local MIGRATION_FAILED = "__MigrationFailed"

local DEFAULT: TProfile.TProfile = {
	Version = 1,
	Gems = 0,
	Xp = 0,
	Level = 1,
	OwnedClasses = { EClassesIds.Human },
	SelectedClass = EClassesIds.Human,
	Loadout = { Owned = {}, Equipped = {} },
	Orders = {},
	Achievements = {},
	Records = {},
	Entitlements = {},
	Receipts = {},
	Tutorial = { Step = 0 },
	Settings = { IsAutoSkip = false, CameraMode = 0 },
}

-- The type of every top-level key DEFAULT leaves out (TProfile: nil until its first write). A key of another type is
-- damaged and goes back to nil, a new player's. A key in neither list is kept as it is: add each new optional key here.
local OPTIONAL_TYPES: { [string]: string } = table.freeze({
	AbilityLevels = "table",
	Equipment = "table",
	Emotes = "table",
	Daily = "table",
	Comeback = "table",
	Spins = "table",
	Boxes = "table",
	Snacks = "table",
	LevelRewards = "table",
	LastMatch = "table",
	Stats = "table",
	Index = "table",
	Events = "table",
	Relics = "table",
	Passives = "table",
	IndexClaimed = "table",
	Mutation = "table",
	BlackMarket = "table",
	HasMetQueen = "boolean",
	RedeemedCodes = "table",
	InvitedBy = "number",
	InvitedFriends = "table",
	PlayedWith = "table",
	InviteGift = "table",
	Titles = "table",
	FreeRewards = "table",
	AchievementsSeen = "table",
	Waiting = "table",
	Feats = "table",
	Cheated = "table",
	BossKills = "table",
	BossFights = "table",
	BossDry = "table",
	DifficultyBest = "table",
	DifficultyShown = "table",
	Missions = "table",
	PendingGift = "table",
	IsRandomRestricted = "boolean",
	GiftsOut = "table",
	Onboarding = "table",
	Recovery = "table",
	IsOffBoards = "boolean",
	Donations = "table",
	Trials = "table",
	TrialsDeclined = "table",
	StarterEndsAt = "number",
	Visits = "table",
})

local DatabaseService = {}

-- (player, profile, old) after every successful Update, for whoever mirrors part of it to the client. A top-level
-- table the write left alone is the same table in both, so a listener skips with `profile.X == old.X`. `old` is nil
-- when the profile is sent again unchanged (ShopService).
DatabaseService.OnProfileChanged = Signal.new()

-- Players whose profile was reset (Reset): nothing more is written to it until they join again, as another Player.
local sealed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local saves: { [any]: TSave } = setmetatable({}, { __mode = "k" }) :: any
-- The documents one join, or a command's edit of somebody gone, is still opening.
local opening: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any
-- The open document of each player, kept until it is closed (their leave hooks still write to it), and whose each one
-- is: the player who left, until it closes or they are back on this server.
local documents: { [Player]: any } = {}
local owners: { [any]: Player } = {}
-- What `repair` found as it opened a document, by key: told once the open is through (the open's transform may run
-- more than once, so it never logs).
local repairedNow: { [string]: { string } } = {}
local isShuttingDown = false
-- The keys down to the value `scrub` is at, written in place as it walks: joined into words only for a problem.
local walkedPath: { string | number } = {}

local health: THealth = {
	Loads = 0,
	LoadFailures = 0,
	Repairs = 0,
	Steals = 0,
	Saves = 0,
	SaveFailures = 0,
	CloseFailures = 0,
	WritesMended = 0,
	LastError = nil,
}

local function deepClone(value: any): any
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = deepClone(inner)
	end

	return copy
end

local function deepEqual(a: any, b: any): boolean
	if a == b then return true end
	if type(a) ~= "table" or type(b) ~= "table" then return false end
	for key, value in a do
		if not deepEqual(value, b[key]) then return false end
	end
	for key in b do
		if a[key] == nil then return false end
	end

	return true
end

local function isBadNumber(value: number): boolean
	return value ~= value or value == math.huge or value == -math.huge
end

local function note(text: string)
	health.LastError = text
	warn(`[DatabaseService] {text}`)
end

-- A value in a report: its kind and enough of it to tell what wrote it.
local function sample(value: any): string
	local kind = type(value)
	local text = tostring(value)
	if kind == "string" then
		text = `"{value}"`
	elseif kind == "table" then
		local isEncoded, json = pcall(HttpService.JSONEncode, HttpService, value)
		text = if isEncoded then json else "that cannot be written out"
	end
	if #text > Tune.SAMPLE then text = string.sub(text, 1, Tune.SAMPLE) .. "..." end

	return `the {kind} {text}`
end

-- A traceback as the calls in our own code, innermost first ("FeatsService:97 <- FeatsService:160"): packages left
-- out, and this file too unless `isSelfKept` (a migration, which is in it).
local function traceOf(trace: string, isSelfKept: boolean?): string
	local calls = {}
	for line in string.gmatch(trace, "[^\n]+") do
		if string.find(line, "Packages", 1, true) then continue end
		local path, number = string.match(line, "([%w_%./]+)%]?:(%d+)")
		if not path then continue end
		local name = string.match(path, "([%w_]+)$") or path
		if name == "DatabaseService" and not isSelfKept then continue end
		table.insert(calls, `{name}:{number}`)
		if #calls >= Tune.TRACE_CALLS then break end
	end

	return if #calls > 0 then table.concat(calls, " <- ") else "nowhere known"
end

-- Who and where, for a report a developer acts on with nothing else: the player, the save's store and key, the place,
-- its version and the server.
local function whereOf(userId: number, name: string): string
	local place = `place {game.PlaceId}`
	for placeName, id in EPlaceIds :: any do
		if id == game.PlaceId then place = `{placeName} place` end
	end
	local server = if game.JobId == "" then "Studio" else game.JobId

	return `User {userId} ({name}), store {getStoreName()}, key {userKey.Of(userId)}, {place} v{game.PlaceVersion}, `
		.. `server {server}`
end

-- The type a top-level key must hold, nil for one this file does not know.
local function typeOf(key: string): string?
	local default = (DEFAULT :: any)[key]
	if default ~= nil then return type(default) end

	return OPTIONAL_TYPES[key]
end

-- Fills `value` out along `shape` (DEFAULT or one of its records), in place: a key missing is a new one and is filled
-- in without a word; one of the wrong type is damaged, put back to the shape's and said in `problems`. Dictionaries and
-- lists (an empty table, or one with [1]) hold whatever their writers keep, so they are not entered.
local function mend(value: { [any]: any }, shape: { [string]: any }, path: string, problems: { string })
	for key, default in shape do
		local held = value[key]
		if held == nil then
			value[key] = deepClone(default)
		elseif type(held) ~= type(default) then
			table.insert(problems, `{path}{key} held {sample(held)}`)
			value[key] = deepClone(default)
		elseif type(default) == "table" and next(default) ~= nil and default[1] == nil then
			mend(held, default, `{path}{key}.`, problems)
		end
	end
end

-- `value` as a DataStore can hold it, for a backup of whatever was read: a list stays a list, any other table is keyed
-- by words (a value read with no DocumentService wrapping comes as { value }, numbers among names), and a number JSON
-- cannot hold is written as words.
local function storable(value: any): any
	if type(value) == "number" then return if isBadNumber(value) then tostring(value) else value end
	if type(value) ~= "table" then
		return if type(value) == "string" or type(value) == "boolean" then value else tostring(value)
	end
	local count, isList = 0, true
	for key in value do
		count += 1
		if type(key) ~= "number" then isList = false end
	end
	isList = isList and count == #value
	local copy = {}
	for key, inner in value do
		copy[if isList then key else tostring(key)] = storable(inner)
	end

	return copy
end

-- The save as a profile, whatever was read: a copy, mended (DEFAULT's keys, OPTIONAL_TYPES' types), with the read save
-- kept in Recovery when anything had to be replaced. Pure: the open's transform may run it more than once.
local function repair(data: any): (TProfile.TProfile, { string })
	local problems: { string } = {}
	local original = data
	if type(data) == "table" and data[MIGRATION_FAILED] then
		table.insert(problems, `a migration failed: {data.Reason}`)
		original = data.Raw
	end

	local profile: any
	if type(original) == "table" then
		profile = deepClone(original)
	else
		table.insert(problems, `the save held {sample(original)}, not a table`)
		profile = {}
	end
	for key in profile do
		if type(key) == "string" then continue end
		table.insert(problems, `the save held the {type(key)} key {key}, holding {sample(profile[key])}`)
		profile[key] = nil
	end
	mend(profile, DEFAULT :: any, "", problems)
	for key, expected in OPTIONAL_TYPES do
		local held = profile[key]
		if held == nil or type(held) == expected then continue end
		table.insert(problems, `{key} held {sample(held)}`)
		profile[key] = nil
	end
	if #problems == 0 then return profile, problems end

	-- A backup already kept is the older save, from before the first repair: it stays.
	local recovery = profile.Recovery
	if not recovery or type(recovery.Reasons) ~= "table" then
		recovery = { At = os.time(), Reasons = {}, Backup = storable(original) }
		profile.Recovery = recovery
	end
	for _, problem in problems do
		table.insert(recovery.Reasons, problem)
	end
	while #recovery.Reasons > Tune.MAX_REASONS do
		table.remove(recovery.Reasons, 1)
	end
	recovery.IsTold = nil

	return profile, problems
end

-- The transform every open of a profile runs: `repair`, and a repair that itself threw keeps the save whole in the
-- backup over a new player's, rather than leaving it unopenable.
local function openTransform(key: string): (data: any) -> TProfile.TProfile
	return function(data: any): TProfile.TProfile
		local ok, profile, problems = pcall(repair, data)
		if not ok then
			local fresh: any = deepClone(DEFAULT)
			fresh.Recovery = { At = os.time(), Reasons = { `the repair failed: {profile}` }, Backup = storable(data) }
			repairedNow[key] = fresh.Recovery.Reasons
			return fresh
		end
		repairedNow[key] = if problems and #problems > 0 then problems else nil

		return profile
	end
end

-- `value`, at the first `depth` keys of walkedPath in a write, as it can be kept: a NaN or infinite number becomes what
-- `old` held at the same place (0 where it held none), said in `problems`. False with what no DataStore can hold (a
-- function, a string not UTF-8, keys of two kinds, a list with holes, a cycle): its top-level key is put back whole.
-- Only tables the write made are entered: anything frozen came from the save as it was. Allocates nothing unless
-- something is wrong: it runs on every write.
local function scrub(value: any, old: any, depth: number, problems: { string }): (any, boolean)
	local kind = type(value)
	if kind == "number" then
		if not isBadNumber(value) then return value, true end
		local kept = if type(old) == "number" and not isBadNumber(old) then old else 0
		table.insert(problems, `{table.concat(walkedPath, ".", 1, depth)} was {value}, put back to {kept}`)
		return kept, true
	end
	if kind == "boolean" or (kind == "string" and utf8.len(value)) then return value, true end
	if kind ~= "table" or getmetatable(value) ~= nil or depth > Tune.MAX_DEPTH then
		table.insert(problems, `{table.concat(walkedPath, ".", 1, depth)} cannot be saved ({kind})`)
		return value, false
	end
	if table.isfrozen(value) then return value, true end

	local keyKind: string? = nil
	local count = 0
	for key, inner in value do
		local thisKind = type(key)
		keyKind = keyKind or thisKind
		if thisKind ~= keyKind or (thisKind ~= "string" and thisKind ~= "number") then
			table.insert(problems, `{table.concat(walkedPath, ".", 1, depth)} has keys of two kinds`)
			return value, false
		end
		count += 1
		walkedPath[depth + 1] = key
		local kept, isKept = scrub(inner, if type(old) == "table" then old[key] else nil, depth + 1, problems)
		if not isKept then return value, false end
		if kept ~= inner then value[key] = kept end
	end
	if keyKind == "number" and count ~= #value then
		table.insert(problems, `{table.concat(walkedPath, ".", 1, depth)} is a list with holes`)
		return value, false
	end

	return value, true
end

-- Settles `draft` against `old`, the profile it was cloned from: each top-level table left as it was becomes `old`'s
-- again (shared, so listeners and the freeze skip it), and each one changed is checked; what cannot be kept goes back
-- to `old`'s, said in `problems`.
local function settle(draft: { [string]: any }, old: { [string]: any }, problems: { string })
	for key, value in draft do
		local was = old[key]
		if value == was then continue end
		if type(value) == "table" and type(was) == "table" and deepEqual(value, was) then
			draft[key] = was
			continue
		end
		local expected = typeOf(key)
		if expected and type(value) ~= expected then
			table.insert(problems, `{key} was written as {sample(value)}, put back as it was`)
			draft[key] = was
			continue
		end
		walkedPath[1] = key
		local kept, isKept = scrub(value, was, 1, problems)
		if not isKept then table.insert(problems, `{key} put back as it was`) end
		draft[key] = if isKept then kept else was
	end
	for key, was in old do
		if draft[key] ~= nil or (DEFAULT :: any)[key] == nil then continue end
		table.insert(problems, `{key} was removed`)
		draft[key] = was
	end
end

-- The DataStore as DocumentService is given it. DocumentService refuses to save over a lock another session holds, but
-- once that session has closed it would write this server's old copy over the newer one (a close that failed here leaves
-- its autosave running), purchases included. Here a document another session has opened since is refused for good.
local function guardSessions(dataStore: DataStore): any
	local sessions: { [string]: string } = {}

	return {
		GetAsync = function(_, ...)
			return dataStore:GetAsync(...)
		end,
		RemoveAsync = function(_, ...)
			return dataStore:RemoveAsync(...)
		end,
		UpdateAsync = function(_, key: string, transform: (value: any, info: any) -> any)
			local userIds = userKey.IdsOf(key)
			return dataStore:UpdateAsync(key, function(value: any, info: any)
				local result = transform(value, info)
				-- Nothing to write, or an open given up (it hands the value back as it was).
				if type(result) ~= "table" or result == value then return result, userIds end
				-- Only an open changes whose document it is.
				if type(value) ~= "table" or result.sessionLockId ~= value.sessionLockId then
					sessions[key] = result.sessionLockId
					return result, userIds
				end
				if sessions[key] == result.sessionLockId then return result, userIds end

				-- Shown as still locked by the other session, which is what DocumentService answers SessionLockedError to.
				local held = table.clone(value)
				held.isLocked = true
				held.lockTimestamp = os.time()
				return transform(held, info), userIds
			end)
		end,
	}
end

-- A migration that throws hands its input on, marked, through every later one, for `repair` to keep whole in the
-- backup: a migration's bug never makes a save unopenable.
local function guarded(migrate: (data: any) -> any): (data: any) -> any
	return function(data: any): any
		if type(data) == "table" and data[MIGRATION_FAILED] then return data end
		local ok, result = xpcall(migrate, function(err: any): string
			return `{err} at {traceOf(debug.traceback(nil, 2), true)}`
		end, data)
		if ok then return result end

		return { [MIGRATION_FAILED] = true, Reason = tostring(result), Raw = data }
	end
end

-- Each one takes a saved profile one version on (DocumentService counts from 0, a document saved before any). Never
-- edit or drop one that has shipped, and wrap each in `guarded`.
local MIGRATIONS: DocumentService.Migrations = {
	-- 0 -> 1: the daily and weekly boards were renamed from quests to orders.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local migrated = table.clone(data)
			migrated.Orders = if type(data.Quests) == "table" then data.Quests else {}
			migrated.Quests = nil
			return migrated
		end),
	},
	-- 1 -> 2: seventeen of the Mutation Lab's potions were renamed to plain words a kid reads (2026-12-20). A potion is
	-- saved by its recipe's Name, in the bag and in Found's keys.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local renamed = {
				["Second Wind"] = "Quick Feet",
				["Undying Fury"] = "Bull Rage",
				["Bloodroot"] = "Tough Root",
				["Iron Hide"] = "Iron Skin",
				["Healing Hex"] = "Heart Brew",
				["Golden Pulse"] = "Gold Beat",
				["Trigger Storm"] = "Fast Shots",
				["Leech Volley"] = "Life Steal",
				["Steel Rush"] = "Rocket Run",
				["Quick Spell"] = "Fast Magic",
				["Juggernaut"] = "Big Tank",
				["Vampire's Kiss"] = "Vampire Bite",
				["Hex Bomb"] = "Magic Bomb",
				["Bounty Hunter"] = "Gold Hunter",
				["Bone Ward"] = "Bone Shield",
				["King's Feast"] = "King's Cup",
				["Vault Guard"] = "Gold Lock",
			}
			local mutation = data.Mutation
			if type(mutation) ~= "table" then return data end
			local migrated = table.clone(data)
			local moved = table.clone(mutation)
			if type(mutation.Potions) == "table" then
				local potions: { any } = table.clone(mutation.Potions)
				for index, potion in potions do
					local name = if type(potion) == "table" then renamed[potion.Name] else nil
					if not name then continue end
					local copy = table.clone(potion)
					copy.Name = name
					potions[index] = copy
				end
				moved.Potions = potions
			end
			if type(mutation.Found) == "table" then
				local found = {}
				for name, entry in mutation.Found do
					found[renamed[name] or name] = entry
				end
				moved.Found = found
			end
			migrated.Mutation = moved
			return migrated
		end),
	},
	-- 2 -> 3: the first three pieces of equipment gave way to the commander's headset and squad Bravo's (2026-12-21).
	-- Each is saved by its Name, as a piece, as a look and in the outfits. How the old one was painted and moved is
	-- let go: its colour slots and its shape were others.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local renamed = {
				["Knight Helmet"] = "Commander Headset",
				["Knight Shoulders"] = "Bravo Vest",
				["Hip Pack"] = "Bravo Pack",
			}
			local equipment = data.Equipment
			if type(equipment) ~= "table" then return data end

			-- Names kept as values, by slot.
			local function slots(held: any): any
				if type(held) ~= "table" then return held end
				local moved = {}
				for slot, name in held do
					moved[slot] = renamed[name] or name
				end
				return moved
			end
			-- Things kept by name, the old names' let go.
			local function without(byName: any): any
				if type(byName) ~= "table" then return byName end
				local kept = table.clone(byName)
				for name in renamed do
					kept[name] = nil
				end
				return kept
			end

			local moved = table.clone(equipment)
			if type(equipment.Owned) == "table" then
				local owned = {}
				for name, isOwned in equipment.Owned do
					owned[renamed[name] or name] = isOwned
				end
				moved.Owned = owned
			end
			moved.Equipped = slots(equipment.Equipped)
			moved.Looks = slots(equipment.Looks)
			moved.Colors = without(equipment.Colors)
			moved.Adjust = without(equipment.Adjust)
			if type(equipment.Outfits) == "table" then
				local outfits = {}
				for number, outfit in equipment.Outfits do
					if type(outfit) ~= "table" then continue end
					local copy = table.clone(outfit)
					copy.Looks = slots(outfit.Looks)
					copy.Colors = without(outfit.Colors)
					copy.Adjust = without(outfit.Adjust)
					outfits[number] = copy
				end
				moved.Outfits = outfits
			end
			local migrated = table.clone(data)
			migrated.Equipment = moved
			return migrated
		end),
	},
	-- 3 -> 4: twenty-seven relics were renamed to plain words a kid reads (2026-12-22). A relic is saved by its Name, in
	-- the relics found, as "Relics:<Name>" in the index's paid prizes and as "Relic:<Name>" in what commands gave.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local renamed = {
				["Troll Tooth"] = "Big Tooth",
				["Ghoul Eye"] = "Monster Eye",
				["Ogre Knuckle"] = "Spiked Fist",
				["Croc Scale"] = "Croc Skin",
				["Goblin Coin"] = "Bitten Coin",
				["Golem Pebble"] = "Rock Head",
				["Fire Beetle"] = "Fire Bug",
				["Toad Venom"] = "Toad Poison",
				["Frost Feather"] = "Ice Feather",
				["Eel Spine"] = "Zap Bones",
				["Imp Bomb"] = "Evil Bomb",
				["Flea Jar"] = "Bug Jar",
				["Thorn Collar"] = "Spiky Collar",
				["Goblin Purse"] = "Coin Bag",
				["Wisp Lantern"] = "Ghost Lamp",
				["Leech"] = "Hungry Worm",
				["Bone Hourglass"] = "Bone Timer",
				["Storm Horn"] = "Thunder Horn",
				["Blast Rounds"] = "Boom Bullets",
				["Silver Rounds"] = "Silver Bullets",
				["Hunter's Tally"] = "Kill Counter",
				["Dragon Hoard"] = "Dragon Gold",
				["Brimstone"] = "Toxic Crystal",
				["Boar Tusk"] = "Angry Tusk",
				["Powder Keg"] = "Boom Barrel",
				["Blood Moon Idol"] = "Blood Moon",
				["Plague Bloom"] = "Poison Flower",
			}
			local migrated = table.clone(data)
			if type(data.Relics) == "table" then
				local relics = {}
				for name, entry in data.Relics do
					relics[renamed[name] or name] = entry
				end
				migrated.Relics = relics
			end
			if type(data.IndexClaimed) == "table" then
				local claimed = {}
				for key, isPaid in data.IndexClaimed do
					local name = if type(key) == "string" then string.match(key, "^Relics:(.+)$") else nil
					claimed[if name then `Relics:{renamed[name] or name}` else key] = isPaid
				end
				migrated.IndexClaimed = claimed
			end
			if type(data.Cheated) == "table" then
				local cheated = {}
				for key, count in data.Cheated do
					local name = if type(key) == "string" then string.match(key, "^Relic:(.+)$") else nil
					cheated[if name then `Relic:{renamed[name] or name}` else key] = count
				end
				migrated.Cheated = cheated
			end
			return migrated
		end),
	},
	-- 4 -> 5: the Skull Crawler was made a scorpion (2026-12-25). An enemy is saved by its Name, in the index and as
	-- "Monsters:<Name>" in the index's paid prizes.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local migrated = table.clone(data)
			for key, prefix in { Index = "", IndexClaimed = "Monsters:" } :: { [string]: string } do
				local was, now = `{prefix}Skull Crawler`, `{prefix}Cave Scorpion`
				if type(data[key]) ~= "table" or data[key][was] == nil then continue end
				local moved = table.clone(data[key])
				moved[now] = moved[was]
				moved[was] = nil
				migrated[key] = moved
			end
			return migrated
		end),
	},
	-- 5 -> 6: the word blood left the game (2026-12-26): the relic Blood Moon is the Red Moon, the potion Blood Magic is
	-- Dark Magic. The relic is saved by its Name as 3 -> 4 says; the potion in the bag, in Found, as "Potions:<Name>" in
	-- the index's paid prizes and as "Brew:<Name>" in what commands gave. A save holding both names keeps the two's sum.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local RELIC, RED = "Blood Moon", "Red Moon"
			local POTION, DARK = "Blood Magic", "Dark Magic"

			-- `held` with what is under `was` moved to `now`, added to what is there: a count, or an entry's `count`.
			local function moved(held: any, was: string, now: string, count: string?): any
				if type(held) ~= "table" or held[was] == nil then return held end
				local copy = table.clone(held)
				local old, new = held[was], held[now]
				copy[was] = nil
				copy[now] = old
				if new == nil then return copy end
				if type(old) == "number" and type(new) == "number" then
					copy[now] = old + new
				elseif count and type(old) == "table" and type(new) == "table" then
					local both = table.clone(new)
					both[count] = (tonumber(old[count]) or 0) + (tonumber(new[count]) or 0)
					copy[now] = both
				end
				return copy
			end

			local migrated = table.clone(data)
			migrated.Relics = moved(data.Relics, RELIC, RED, "Found")
			migrated.IndexClaimed =
				moved(moved(data.IndexClaimed, `Relics:{RELIC}`, `Relics:{RED}`), `Potions:{POTION}`, `Potions:{DARK}`)
			migrated.Cheated =
				moved(moved(data.Cheated, `Relic:{RELIC}`, `Relic:{RED}`), `Brew:{POTION}`, `Brew:{DARK}`)
			local mutation = data.Mutation
			if type(mutation) ~= "table" then return migrated end

			local lab = table.clone(mutation)
			lab.Found = moved(mutation.Found, POTION, DARK, "Brewed")
			if type(mutation.Potions) == "table" then
				local potions: { any } = table.clone(mutation.Potions)
				for index, potion in potions do
					if type(potion) ~= "table" or potion.Name ~= POTION then continue end
					local copy = table.clone(potion)
					copy.Name = DARK
					potions[index] = copy
				end
				lab.Potions = potions
			end
			migrated.Mutation = lab
			return migrated
		end),
	},
	-- 6 -> 7: the Gargoyle's movement Wing Flight is Gargoyle Flight (2026-12-31), beside the Dragon's own. A look is saved
	-- by its Name: owned, held a while and new, its paint and its place, and in the slot that draws it, worn and in each outfit.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local WAS, NOW = "Wing Flight", "Gargoyle Flight"
			local save = data.Equipment
			if type(save) ~= "table" then return data end

			-- `held` with its key renamed, or with the slots that name the look renamed.
			local function keyed(held: any): any
				if type(held) ~= "table" or held[WAS] == nil then return held end
				local copy = table.clone(held)
				if copy[NOW] == nil then copy[NOW] = copy[WAS] end
				copy[WAS] = nil
				return copy
			end
			local function slotted(held: any): any
				if type(held) ~= "table" then return held end
				local copy = table.clone(held)
				for slot, name in held do
					if name == WAS then copy[slot] = NOW end
				end
				return copy
			end
			-- What the worn dress and an outfit keep alike.
			local function dressed(from: any): any
				local copy = table.clone(from)
				copy.Looks = slotted(from.Looks)
				copy.Colors = keyed(from.Colors)
				copy.Adjust = keyed(from.Adjust)
				return copy
			end

			local moved = dressed(save)
			moved.CosmeticsOwned = keyed(save.CosmeticsOwned)
			moved.CosmeticsHeldUntil = keyed(save.CosmeticsHeldUntil)
			moved.New = keyed(save.New)
			if type(save.Outfits) == "table" then
				local outfits = table.clone(save.Outfits)
				for slot, outfit in save.Outfits do
					if type(outfit) == "table" then outfits[slot] = dressed(outfit) end
				end
				moved.Outfits = outfits
			end
			local migrated = table.clone(data)
			migrated.Equipment = moved
			return migrated
		end),
	},
	-- 7 -> 8: the Multi Pistol gave way to the Twin Pistols (2027-01-01). A weapon is saved by its Name: owned at its level,
	-- equipped, on the back, its skin, and as "Gun:<Name>" in what commands gave. How it was painted is let go: its slots were others.
	{
		backwardsCompatible = false,
		migrate = guarded(function(data: any): any
			local WAS, NOW = "Multi Pistol", "Twin Pistols"

			-- `held` with its key renamed; with both there, the higher of two numbers, else the new one's.
			local function keyed(held: any, was: string, now: string): any
				if type(held) ~= "table" or held[was] == nil then return held end
				local copy = table.clone(held)
				local old, new = held[was], held[now]
				copy[was] = nil
				copy[now] = if type(old) == "number" and type(new) == "number"
					then math.max(old, new)
					elseif new == nil then old
					else new
				return copy
			end

			local migrated = table.clone(data)
			migrated.Cheated = keyed(data.Cheated, `Gun:{WAS}`, `Gun:{NOW}`)
			local loadout = data.Loadout
			if type(loadout) ~= "table" then return migrated end

			local moved = table.clone(loadout)
			moved.Owned = keyed(loadout.Owned, WAS, NOW)
			moved.Skins = keyed(loadout.Skins, WAS, NOW)
			moved.SkinsOwned = keyed(loadout.SkinsOwned, WAS, NOW)
			if loadout.Shown == WAS then moved.Shown = NOW end
			if type(loadout.Equipped) == "table" then
				local equipped = table.clone(loadout.Equipped)
				for tier, name in loadout.Equipped do
					if name == WAS then equipped[tier] = NOW end
				end
				moved.Equipped = equipped
			end
			if type(loadout.Paints) == "table" then
				local paints = table.clone(loadout.Paints)
				paints[WAS] = nil
				moved.Paints = paints
			end
			migrated.Loadout = moved
			return migrated
		end),
	},
}

local store = DocumentService.DocumentStore.new({
	dataStore = guardSessions(DataStoreService:GetDataStore(getStoreName())),
	-- Everything opens: `repair` mends what is wrong (openTransform), and every write is checked in Update.
	check = function(): (boolean, any)
		return true, nil
	end,
	default = DEFAULT,
	migrations = MIGRATIONS,
	lockSessions = true,
	-- Our own (shutDown): the players' leave hooks must write the run before their documents close.
	bindToClose = false,
})

local function getOpenDocument(player: Player): any
	local document = documents[player]
	if not document or not document:IsOpen() then return nil end
	return document
end

-- The frozen profile, or nil when it is not open (still loading, or the player left). Never hold it across a yield.
function DatabaseService.Get(player: Player): TProfile.TProfile?
	local document = getOpenDocument(player)
	return if document then document:GetCache() else nil
end

-- Clones the profile, hands the clone to `mutate`, and stores it. `mutate` returns false to cancel (a failed check
-- made after reading the fresh profile). Returns whether the write happened. Must not yield.
-- `roots`, for a write made often: the top-level keys it changes, the only ones cloned. The rest stay frozen, so a
-- write outside them throws.
function DatabaseService.Update(
	player: Player,
	mutate: (profile: TProfile.TProfile) -> boolean?,
	roots: { string }?
): boolean
	local document = getOpenDocument(player)
	if not document or sealed[player] then return false end
	local old = document:GetCache()
	local draft
	if roots then
		draft = table.clone(old)
		for _, key in roots do
			draft[key] = deepClone(old[key])
		end
	else
		draft = deepClone(old)
	end
	if mutate(draft) == false then return false end

	local problems = {}
	settle(draft, old, problems)
	if #problems > 0 then
		health.WritesMended += 1
		-- An error, for the error report, without stopping the write: what could be kept was. Its trace is the code
		-- that wrote it, the bug to fix.
		task.spawn(
			error,
			`[DatabaseService] A write was mended. {whereOf(player.UserId, player.Name)}. `
				.. `{table.concat(problems, "; ")}. Written from: {traceOf(debug.traceback(nil, 2))}.`
		)
	end
	local profile = document:SetCache(draft)
	DatabaseService.OnProfileChanged:Fire(player, profile, old)
	return true
end

-- Why `value` cannot be kept at top-level key `key` (the type that key must hold, what no DataStore can hold), nil when
-- it can: for a value written by hand (the console's `savebackup set`), before it is.
function DatabaseService.Check(key: string, value: any): string?
	if value == nil then
		return if (DEFAULT :: any)[key] ~= nil then `{key} cannot be removed: every save has one` else nil
	end
	local expected = typeOf(key)
	if expected and type(value) ~= expected then return `{key} must hold a {expected}, not {sample(value)}` end
	local problems = {}
	walkedPath[1] = key
	local _, isKept = scrub(deepClone(value), nil, 1, problems)

	return if isKept and #problems == 0 then nil else table.concat(problems, "; ")
end

-- Starts `player`'s profile over as a new player's and seals it: what this server still had to write (the run they
-- leave, a receipt) is refused, so the caller kicks them and they join again onto it. The receipts stay, or Roblox
-- sending one again would pay it twice, and so do the gifts they paid for that are still on their way to somebody else,
-- a ban from the leaderboards (IsOffBoards): starting over is no way back onto them, and what they donated (Donations),
-- which was paid for with Robux.
-- A game pass they own on Roblox gives its contents again on that join (ShopService). Returns whether it was open.
function DatabaseService.Reset(player: Player): boolean
	local isReset = DatabaseService.Update(player, function(profile)
		local receipts, giftsOut, isOffBoards = profile.Receipts, profile.GiftsOut, profile.IsOffBoards
		local donations = profile.Donations
		table.clear(profile :: any)
		for key, value in deepClone(DEFAULT) :: any do
			(profile :: any)[key] = value
		end
		profile.Receipts = receipts
		profile.GiftsOut = giftsOut
		profile.IsOffBoards = isOffBoards
		profile.Donations = donations
		return true
	end)
	if isReset then sealed[player] = true end

	return isReset
end

-- Saves on `document` until nobody waits: one at a time, SAVE_SPACING apart, each answering everybody who asked before
-- it began. A close under way is waited for, and one that went through was their save.
local function runSaves(document: any, save: TSave)
	while #save.Waiting > 0 do
		while document:IsOpen() and (document:IsClosing() or os.clock() - save.At < SAVE_SPACING) do
			task.wait()
		end

		local waiting = save.Waiting
		save.Waiting = {}
		local isStored = true
		if document:IsOpen() then
			-- DocumentService has its own retries (five, over 15 s): a failure here is the last word.
			local ok, result: any = pcall(document.Save, document)
			isStored = ok and result.success
			if not isStored then note(`Save failed: {if ok then result.reason else result}`) end
		end
		for _, thread in waiting do
			task.spawn(thread, isStored)
		end
	end

	save.IsRunning = false
end

-- Writes `player`'s profile to the DataStore and yields until it is there; false when it could not be. Only for what
-- was paid for with Robux (see the header). Everything written by Update before the call is in it.
function DatabaseService.SaveAsync(player: Player): boolean
	local document = getOpenDocument(player)
	-- A close under way may have read the profile before the caller's change.
	if not document or document:IsClosing() then return false end
	local save = saves[document]
	table.insert(save.Waiting, coroutine.running())
	if not save.IsRunning then
		save.IsRunning = true
		task.defer(runSaves, document, save)
	end

	return coroutine.yield()
end

-- Closes `document` once `player`, its owner, has left: tried again after each of CLOSE_WAITS while it fails, and
-- given up on as soon as the player is back on this server (it is theirs again) or the shutdown closes it.
local function closeFor(player: Player, document: any)
	for attempt = 1, #Tune.CLOSE_WAITS + 1 do
		if attempt > 1 then task.wait(Tune.CLOSE_WAITS[attempt - 1]) end
		if owners[document] ~= player or not document:IsOpen() then break end
		if document:IsClosing() then continue end
		local ok, result: any = pcall(document.Close, document)
		if ok and result.success then break end
		health.CloseFailures += 1
		note(`{player.Name}'s save did not close: {if ok then result.reason else result}`)
	end

	if documents[player] == document and not document:IsOpen() then documents[player] = nil end
	if owners[document] == player and not document:IsOpen() then owners[document] = nil end
end

-- Why a save of somebody's cannot be read or written now, for a command's answer.
-- ReadUser's and UpdateUser's word for somebody who has never played.
DatabaseService.NO_SAVE = "They have no save."

local function whyNot(reason: string?): string
	if reason == "SessionLockedError" then
		return "They are in a game now: run it where they are, or once they leave."
	end
	if reason == "SchemaError" then return DatabaseService.NO_SAVE end
	if reason == "BackwardsCompatibilityError" then return "Their save is from a newer server: run it there." end

	return `Roblox did not answer ({reason}). Try again.`
end

-- `userId`'s profile, here or gone: the one open here, or the save as it would load (repaired, written nowhere). Nil
-- and why when it cannot be read. Yields for somebody not here.
function DatabaseService.ReadUser(userId: number): (TProfile.TProfile?, string?)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		local profile = DatabaseService.Get(player)
		return profile, if profile then nil else "Their save is still loading."
	end

	local result: any = store:GetDocument(userKey.Of(userId)):Read()
	if not result.success then return nil, whyNot(result.reason) end
	local profile = repair(result.data)

	return profile, nil
end

-- One write to `userId`'s save, here (Update) or gone (opened, written and closed again; never over a lock another
-- server holds). `mutate` as Update's. Whether it was written, and why not. Yields for somebody not here.
function DatabaseService.UpdateUser(
	userId: number,
	mutate: (profile: TProfile.TProfile) -> boolean?
): (boolean, string?)
	local player = Players:GetPlayerByUserId(userId)
	if player then
		if not DatabaseService.Get(player) then return false, "Their save is still loading." end
		local isDone = DatabaseService.Update(player, mutate)
		return isDone, if isDone then nil else "Nothing to change."
	end

	local key = userKey.Of(userId)
	local document = store:GetDocument(key)
	if opening[document] or document:IsOpen() or document:IsClosing() then
		return false, "Their save is in use on this server: try again in a moment."
	end

	local isRefused = false
	opening[document] = true
	local transform = openTransform(key)
	local ok, result: any = pcall(document.OpenAndUpdate, document, function(data: any)
		local old = transform(data)
		local draft = deepClone(old)
		if mutate(draft) == false then
			isRefused = true
			return old
		end
		settle(draft, old, {})
		return draft
	end)
	if ok and result.success then
		local isClosed, closed: any = pcall(document.Close, document)
		-- Left open, it is tried again as a leave's is; a join of theirs here meanwhile takes it.
		if not isClosed or not closed.success then
			local holder: any = { Name = `user {userId}` }
			owners[document] = holder
			task.spawn(closeFor, holder, document)
		end
	end
	opening[document] = nil
	repairedNow[key] = nil
	if not ok then return false, `It could not be written: {result}` end
	if not result.success then return false, whyNot(result.reason) end

	return not isRefused, if isRefused then "Nothing to change." else nil
end

function DatabaseService.HasReceipt(profile: TProfile.TProfile, receiptId: string): boolean
	return table.find(profile.Receipts, receiptId) ~= nil
end

-- Records a purchase receipt inside the same write as its grant; false when it was already processed.
function DatabaseService.ClaimReceipt(profile: TProfile.TProfile, receiptId: string): boolean
	if DatabaseService.HasReceipt(profile, receiptId) then return false end
	table.insert(profile.Receipts, receiptId)
	if #profile.Receipts > MAX_RECEIPTS then table.remove(profile.Receipts, 1) end
	return true
end

function DatabaseService.DeepClone<T>(value: T): T
	return deepClone(value)
end

function DatabaseService.Health(): THealth
	return table.clone(health)
end

-- One open of `document`: through `repair`, the open's errors as results.
local function tryOpen(key: string, document: any): { success: boolean, reason: string? }
	local ok, result: any = pcall(document.OpenAndUpdate, document, openTransform(key))
	if not ok then return { success = false, reason = `OpenThrew: {result}` } end
	return result
end

-- Opens `document` for `player` and returns whether it opened (they may have left meanwhile); they are kicked when it
-- cannot.
local function openFor(player: Player, key: string, document: any): boolean
	-- The same document comes back to a player who rejoins before it is collected.
	if not saves[document] then
		local save: TSave = { Waiting = {}, IsRunning = false, At = 0 }
		saves[document] = save
		document:HookBefore("Update", function()
			save.At = os.clock()
		end)
		document:HookAfter("Update", function()
			health.Saves += 1
		end)
		document:HookFail("Update", function()
			health.SaveFailures += 1
		end)
	end
	-- A killed Studio session's lock would otherwise cost the whole wait. Never in production: a live teleport can
	-- still be releasing the lock, and that wait is what protects its save.
	if RunService:IsStudio() then pcall(document.Steal, document) end

	local startedAt = os.clock()
	local result = tryOpen(key, document)
	while not result.success and player.Parent do
		if result.reason == "SessionLockedError" then
			-- Never for a player who has gone: the lock may be the server's they are on by now, and taken from it
			-- nothing they do there could be saved.
			local stolen, err: any = pcall(document.Steal, document)
			health.Steals += 1
			result = if stolen then tryOpen(key, document) else { success = false, reason = `StealThrew: {err}` }
			break
		end
		if result.reason ~= "RobloxAPIError" or os.clock() - startedAt >= Tune.LOAD_PATIENCE then break end
		task.wait(Tune.OPEN_RETRY)
		if player.Parent then result = tryOpen(key, document) end
	end

	local problems = repairedNow[key]
	repairedNow[key] = nil
	if not result.success then
		if not player.Parent then return false end
		health.LoadFailures += 1
		note(`{player.Name}'s save did not open: {result.reason}`)
		if result.reason == "BackwardsCompatibilityError" then
			player:Kick("This server is older than your save. Join again to get onto an updated server.")
		else
			player:Kick(`Failed to load data: {result.reason}. Please rejoin.`)
		end
		return false
	end

	-- The open ran the Update hooks: it is no save of the player's to space the next one from.
	saves[document].At = 0
	health.Loads += 1
	if problems then
		health.Repairs += 1
		-- An error, for the error report: a developer puts back what was lost from the backup (`savebackup`).
		task.spawn(
			error,
			`[DatabaseService] Save repaired on load. {whereOf(player.UserId, player.Name)}. Replaced with a new `
				.. `player's: {table.concat(problems, "; ")}. The save as read is in its Recovery.Backup: savebackup `
				.. `{player.Name} show | restore <part> | set '<part>' '<json>' | clear.`
		)
	end

	return true
end

-- The players' leave hooks write the run they were in, then every save closes: theirs as any leave does, the rest here.
-- Kicked rather than waited for, as Roblox may run this before or after their PlayerRemoving.
local function shutDown()
	isShuttingDown = true
	for _, player in Players:GetPlayers() do
		player:Kick("The server is restarting. Join again in a moment.")
	end

	local deadline = os.clock() + Tune.SHUTDOWN
	task.wait()
	repeat
		local isAnyOpen = false
		for document in owners do
			if not document:IsOpen() then continue end
			isAnyOpen = true
			if not document:IsClosing() then task.spawn(pcall, document.Close, document) end
		end
		if not isAnyOpen then break end
		task.wait(0.2)
	until os.clock() > deadline
end

DatabaseService.OnStart = function()
	game:BindToClose(shutDown)
end

DatabaseService.OnPlayerConnected = function(player: Player)
	if isShuttingDown then
		player:Kick("The server is restarting. Join again in a moment.")
		return
	end
	local key = userKey.Of(player.UserId)
	local document = store:GetDocument(key)
	-- A player who left as it was opening and is back on this server already: the close their last join still owes would
	-- shut it under this one, with everything they buy from then on kept nowhere.
	while opening[document] do
		task.wait()
	end
	local waitUntil = os.clock() + Tune.CLOSE_WAIT
	while document:IsClosing() and os.clock() < waitUntil do
		task.wait()
	end
	if not player.Parent then return end

	if document:IsOpen() then
		local previous = owners[document]
		-- Their last visit's save, still open here (its close failed, or waits to be tried again): it holds their newest
		-- data and this server's lock, so it is theirs again.
		if not previous or previous == player or previous.Parent or document:IsClosing() then
			player:Kick("This server is in a bad state. Please rejoin in a minute.")
			return
		end
		owners[document] = player
		documents[player] = document
		if documents[previous] == document then documents[previous] = nil end
		onDataLoaded:Fire(player)
		return
	end

	opening[document] = true
	local isOpen = openFor(player, key, document)
	opening[document] = nil
	if not isOpen then return end
	documents[player] = document
	owners[document] = player
	-- Gone as it opened: closed as any leave is, tried again while it fails.
	if not player.Parent then
		task.spawn(closeFor, player, document)
		return
	end
	onDataLoaded:Fire(player)
end :: TPlayerEvents.OnPlayerConnected

DatabaseService.OnPlayerDisconnected = function(player: Player)
	local document = getOpenDocument(player)
	-- Deferred, so what the other OnPlayerDisconnected hooks write as the player leaves (the run they walked out of)
	-- is in the save: this one is connected first, since every service that writes requires this one.
	if document then task.defer(closeFor, player, document) end
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(DatabaseService)
