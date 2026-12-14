-- The titles (TitlesCore): each player's owned ones, the one worn and how far every goal has got to their client
-- (Titles.Sync), once their profile loads and whenever any of it changes, and their requests to wear one and to say
-- which have been shown. Only the lobby (and the AFK world, its copy) shows titles, so only it sends them; a match
-- writes the kills and waves they are worked out from, and the next lobby sees them.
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

type TSnapshot = { Worn: number, Owned: { number }, Seen: { number }, Progress: { number } }
type TTitles = { Worn: string?, Seen: { [string]: boolean }?, Granted: { [string]: boolean }? }

local TitlesService = {}

-- What each player's client last heard, so a profile change that moves no title sends nothing.
local sent: { [Player]: TSnapshot } = {}

local function snapshot(profile: TProfile.TProfile): TSnapshot
	local titles = profile.Titles
	local seenNames = if titles then titles.Seen else nil
	local worn = TitlesCore.WornOf(profile)
	local owned, seen = {}, {}
	local progress = table.create(#TITLES)
	for index, entry in TITLES do
		local have = TitlesCore.ProgressOf(profile, entry)
		progress[index] = have
		if not TitlesCore.Owns(profile, entry, have) then continue end
		table.insert(owned, entry.Id)
		if seenNames and seenNames[entry.Name] then table.insert(seen, entry.Id) end
	end

	return { Worn = if worn then worn.Id else 0, Owned = owned, Seen = seen, Progress = progress }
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
		and isSame(last.Progress, now.Progress)
	then
		return
	end

	sent[player] = now
	ServerNetworkTitles.Sync.Fire(player, now.Worn, now.Owned, now.Seen, now.Progress)
end

TitlesService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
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
	local profile = DatabaseService.Get(player)
	if not profile then return end

	DatabaseService.Update(player, function(draft)
		local titles: TTitles = draft.Titles or {}
		local seen = titles.Seen or {}
		local isChanged = false
		for _, id in ids do
			local entry = TitlesCore.ById[id]
			if not entry or seen[entry.Name] or not TitlesCore.Owns(draft, entry) then continue end
			seen[entry.Name] = true
			isChanged = true
		end
		if not isChanged then return false end
		titles.Seen = seen
		draft.Titles = titles
		return true
	end)
end)

return Ignis.Register(TitlesService)
