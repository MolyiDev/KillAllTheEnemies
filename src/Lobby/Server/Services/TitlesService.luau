-- The titles (TitlesCore): each player's owned ones, the one worn and how far every goal has got to their client
-- (Titles.Sync), once their profile loads and whenever any of it changes, and their requests to wear one and to say
-- which have been shown in the list or toasted. What is owned as a profile first loads is never news. Only the lobby
-- (and the AFK world, its copy) shows titles, so only it sends them; a match writes the kills and waves they are worked
-- out from, and the next lobby sees them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkTitles = NetworkMeta.Server.Titles
local ClientNetworkTitles = NetworkMeta.Client.Titles

local TITLES = TitlesCore.TITLES

type TSnapshot = { Worn: number, Owned: { number }, Seen: { number }, Toasted: { number }, Progress: { number } }
type TTitles = TProfile.TTitles

local TitlesService = {}

-- What each player's client last heard, so a profile change that moves no title sends nothing.
local sent: { [Player]: TSnapshot } = {}

local function snapshot(profile: TProfile.TProfile): TSnapshot
	local titles = profile.Titles
	local seenNames = if titles then titles.Seen else nil
	local toastedNames = if titles then titles.Toasted else nil
	local worn = TitlesCore.WornOf(profile)
	local owned, seen, toasted = {}, {}, {}
	local progress = table.create(#TITLES)
	for index, entry in TITLES do
		local have = TitlesCore.ProgressOf(profile, entry)
		progress[index] = have
		if not TitlesCore.Owns(profile, entry, have) then continue end
		table.insert(owned, entry.Id)
		if seenNames and seenNames[entry.Name] then table.insert(seen, entry.Id) end
		if toastedNames and toastedNames[entry.Name] then table.insert(toasted, entry.Id) end
	end

	return {
		Worn = if worn then worn.Id else 0,
		Owned = owned,
		Seen = seen,
		Toasted = toasted,
		Progress = progress,
	}
end

local function isSame(a: { number }, b: { number }): boolean
	if #a ~= #b then return false end
	for index, value in a do
		if b[index] ~= value then return false end
	end

	return true
end

local function send(player: Player, profile: TProfile.TProfile)
	local now = snapshot(profile)
	local last = sent[player]
	if
		last
		and last.Worn == now.Worn
		and isSame(last.Owned, now.Owned)
		and isSame(last.Seen, now.Seen)
		and isSame(last.Toasted, now.Toasted)
		and isSame(last.Progress, now.Progress)
	then
		return
	end

	sent[player] = now
	ServerNetworkTitles.Sync.Fire(player, now.Worn, now.Owned, now.Seen, now.Toasted, now.Progress)
end

-- A profile's first load (Toasted nil): what it owns already was not won in play, so it is neither NEW nor toasted.
local function settleFirstLoad(player: Player, profile: TProfile.TProfile)
	if profile.Titles and profile.Titles.Toasted then return end

	DatabaseService.Update(player, function(draft)
		local titles: TTitles = draft.Titles or {}
		local seen = titles.Seen or {}
		local toasted = {}
		for _, entry in TITLES do
			if not TitlesCore.Owns(draft, entry) then continue end
			seen[entry.Name] = true
			toasted[entry.Name] = true
		end
		titles.Seen = seen
		titles.Toasted = toasted
		draft.Titles = titles
		return true
	end)
end

-- Owned titles `ids` from a client go into the profile's `field` set; any not owned are left out.
local function markOwned(player: Player, ids: { number }, field: "Seen" | "Toasted")
	if not DatabaseService.Get(player) then return end

	DatabaseService.Update(player, function(draft)
		local titles: TTitles = draft.Titles or {}
		local marked = (if field == "Seen" then titles.Seen else titles.Toasted) or {}
		local isChanged = false
		for _, id in ids do
			local entry = TitlesCore.ById[id]
			if not entry or marked[entry.Name] or not TitlesCore.Owns(draft, entry) then continue end
			marked[entry.Name] = true
			isChanged = true
		end
		if not isChanged then return false end
		if field == "Seen" then
			titles.Seen = marked
		else
			titles.Toasted = marked
		end
		draft.Titles = titles
		return true
	end)
end

TitlesService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	settleFirstLoad(player, profile)

	profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

TitlesService.OnPlayerDisconnected = function(player: Player)
	sent[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	-- Not loaded yet (OnDataLoaded sends the first).
	if not sent[player] then return end
	send(player, profile)
end)

ClientNetworkTitles.Wear.On(function(player: Player, id: number)
	local entry = TitlesCore.ById[id]
	if id ~= 0 and not entry then return end
	local profile = DatabaseService.Get(player)
	if not profile then return end
	if entry and not TitlesCore.Owns(profile, entry) then return end

	DatabaseService.Update(player, function(draft)
		local titles: TTitles = draft.Titles or {}
		if titles.Worn == (if entry then entry.Name else nil) then return false end
		titles.Worn = if entry then entry.Name else nil
		draft.Titles = titles
		return true
	end)
end)

ClientNetworkTitles.Seen.On(function(player: Player, ids: { number })
	markOwned(player, ids, "Seen")
end)

ClientNetworkTitles.Toasted.On(function(player: Player, ids: { number })
	markOwned(player, ids, "Toasted")
end)

return Ignis.Register(TitlesService)
