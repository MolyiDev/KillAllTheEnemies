-- The player's saved profile, in both places (GDD 10): one session-locked DocumentService document per player.
--
-- WRITES GO THROUGH Update: the cache is deep-frozen, so a write clones it, changes the clone and sets it back.
-- NOTHING SAVES ON A GRANT: DocumentService writes the cache on its autosave (every 150 s) and when the document
-- closes (the player leaving, the server shutting down). The one exception is what was paid for with Robux
-- (SaveAsync: a receipt, a gift's pick, a gift taken), because Roblox never sends a receipt again once it is told it
-- was granted.
--
-- A change to DEFAULT needs a migration (MIGRATIONS): `check` refuses a document missing a key the default has, and a
-- refused document is a save the player cannot open.
local DataStoreService = game:GetService("DataStoreService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local DocumentService = require(ReplicatedStorage.Packages.DocumentService)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local userKey = require(ServerScriptService.GlobalServer.Utils.userKey)
local getStoreName = require(ReplicatedStorage.GlobalShared.Utils.Functions.getStoreName)
local EClassesIds = require(ReplicatedStorage.Types.Enums.Data.EClassesIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

-- The saves asked for on one document. Waiting: the threads the next one answers. At: when its last write began, the
-- autosave's included.
type TSave = { Waiting: { thread }, IsRunning: boolean, At: number }

local onDataLoaded = Ignis.RegisterLifecycle("OnDataLoaded") :: Ignis.Lifecycle<Player>

-- Receipts kept for duplicate protection. Roblox retries a receipt until it is acknowledged, for days at most, so
-- the most recent ones are all that can come back.
local MAX_RECEIPTS = 200

-- The least time between a document's last write and one SaveAsync makes: what is asked for meanwhile shares the next.
local SAVE_SPACING = 6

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

local DatabaseService = {}

-- (player, profile) after every successful Update, for whoever mirrors part of it to the client.
DatabaseService.OnProfileChanged = Signal.new()

-- Players whose profile was reset (Reset): nothing more is written to it until they join again, as another Player.
local sealed: { [Player]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local saves: { [any]: TSave } = setmetatable({}, { __mode = "k" }) :: any
-- The documents one join is still opening (or closing again, its player gone meanwhile).
local opening: { [any]: boolean } = setmetatable({}, { __mode = "k" }) :: any

-- Shallow structural check: every top-level key the default has, with the same type. Strict enough to catch a
-- corrupt or foreign document, loose enough that adding a key to DEFAULT is a migration rather than a rejection.
local function check(value: unknown): (boolean, any)
	if type(value) ~= "table" then return false, "not a table" end
	for key, default in DEFAULT :: any do
		if type((value :: any)[key]) ~= type(default) then return false, `bad {key}` end
	end

	return true, value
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

-- Each one takes a saved profile one version on (DocumentService counts from 0, a document saved before any). Never
-- edit or drop one that has shipped.
local MIGRATIONS: DocumentService.Migrations = {
	-- 0 -> 1: the daily and weekly boards were renamed from quests to orders.
	{
		backwardsCompatible = false,
		migrate = function(data: any): any
			local migrated = table.clone(data)
			migrated.Orders = if type(data.Quests) == "table" then data.Quests else {}
			migrated.Quests = nil
			return migrated
		end,
	},
}

local store = DocumentService.DocumentStore.new({
	dataStore = guardSessions(DataStoreService:GetDataStore(getStoreName())),
	check = check,
	default = DEFAULT,
	migrations = MIGRATIONS,
	lockSessions = true,
	bindToClose = true,
})

local function getOpenDocument(player: Player): any
	local document = store:GetDocument(userKey.Of(player.UserId))
	if not document:IsOpen() then return nil end
	return document
end

-- The frozen profile, or nil when it is not open (still loading, or the player left). Never hold it across a yield.
function DatabaseService.Get(player: Player): TProfile.TProfile?
	local document = getOpenDocument(player)
	return if document then document:GetCache() else nil
end

-- Clones the profile, hands the clone to `mutate`, and stores it. `mutate` returns false to cancel (a failed check
-- made after reading the fresh profile). Returns whether the write happened. Must not yield.
function DatabaseService.Update(player: Player, mutate: (profile: TProfile.TProfile) -> boolean?): boolean
	local document = getOpenDocument(player)
	if not document or sealed[player] then return false end
	local draft = DatabaseService.DeepClone(document:GetCache())
	if mutate(draft) == false then return false end
	local profile = document:SetCache(draft)
	DatabaseService.OnProfileChanged:Fire(player, profile)
	return true
end

-- Starts `player`'s profile over as a new player's and seals it: what this server still had to write (the run they
-- leave, a receipt) is refused, so the caller kicks them and they join again onto it. The receipts stay, or Roblox
-- sending one again would pay it twice, and so do the gifts they paid for that are still on their way to somebody else.
-- A game pass they own on Roblox gives its contents again on that join (ShopService). Returns whether it was open.
function DatabaseService.Reset(player: Player): boolean
	local isReset = DatabaseService.Update(player, function(profile)
		local receipts, giftsOut = profile.Receipts, profile.GiftsOut
		table.clear(profile :: any)
		for key, value in DatabaseService.DeepClone(DEFAULT) :: any do
			(profile :: any)[key] = value
		end
		profile.Receipts = receipts
		profile.GiftsOut = giftsOut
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
			if not isStored then warn(`Save failed: {if ok then result.reason else result}`) end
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
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value :: any do
		copy[key] = DatabaseService.DeepClone(inner)
	end

	return copy :: any
end

DatabaseService.Store = store

-- Opens `document` for `player` and returns whether it is theirs: they are kicked when it cannot be, and it is closed
-- again when they left meanwhile.
local function openFor(player: Player, document: any): boolean
	-- The same document comes back to a player who rejoins before it is collected.
	if not saves[document] then
		local save: TSave = { Waiting = {}, IsRunning = false, At = 0 }
		saves[document] = save
		document:HookBefore("Update", function()
			save.At = os.clock()
		end)
	end
	-- A killed Studio session's lock would otherwise cost ~15 s of retries. Never in production: a live teleport can
	-- still be releasing the lock, and that wait is what protects its save.
	if RunService:IsStudio() then pcall(document.Steal, document) end
	if document:IsOpen() then
		player:Kick("This server is in a bad state. Please rejoin in a minute.")
		return false
	end

	local function tryOpen(): { success: boolean, reason: string? }
		local ok, result: any = pcall(document.Open, document)
		if not ok then return { success = false, reason = `OpenThrew: {result}` } end
		return result
	end

	local result = tryOpen()
	-- Never for a player who has gone: the lock may be the server's they are on by now, and taken from it nothing they
	-- do there could be saved.
	if not result.success and result.reason == "SessionLockedError" and player.Parent then
		local stolen, err: any = pcall(document.Steal, document)
		result = if stolen then tryOpen() else { success = false, reason = `StealThrew: {err}` }
	end

	if not result.success then
		player:Kick(`Failed to load data: {result.reason}. Please rejoin.`)
		return false
	end

	if not player.Parent then
		pcall(document.Close, document)
		return false
	end

	return true
end

DatabaseService.OnPlayerConnected = function(player: Player)
	local document = store:GetDocument(userKey.Of(player.UserId))
	-- A player who left as it was opening and is back on this server already: the close their last join still owes would
	-- shut it under this one, with everything they buy from then on kept nowhere.
	while opening[document] do
		task.wait()
	end
	if not player.Parent then return end

	opening[document] = true
	local isOpen = openFor(player, document)
	opening[document] = nil
	if isOpen then onDataLoaded:Fire(player) end
end :: TPlayerEvents.OnPlayerConnected

DatabaseService.OnPlayerDisconnected = function(player: Player)
	local document = getOpenDocument(player)
	-- Deferred, so what the other OnPlayerDisconnected hooks write as the player leaves (the run they walked out of)
	-- is in the save: this one is connected first, since every service that writes requires this one.
	if document then task.defer(document.Close, document) end
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(DatabaseService)
