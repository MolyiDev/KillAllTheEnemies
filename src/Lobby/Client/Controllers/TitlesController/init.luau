-- The titles on this client (TitlesCore): what is owned, worn and seen and how far each goal has got, from the server
-- (Titles.Sync), for the cosmetics locker's TITLES (EquipmentController's Locker/Titles reads State and asks Wear and
-- MarkSeen) and the toast a title just won comes in on (TitleToastController takes what waits for it). A wear shows
-- at once and is sent; the server's answer puts right what it refuses. A title owned and never shown in the list is
-- NEW, and is toasted once a visit.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TitlesCore = require(ReplicatedStorage.GlobalShared.Core.TitlesCore)
local Types = require(script.Types)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local ServerNetworkTitles = NetworkMeta.Server.Titles
local ClientNetworkTitles = NetworkMeta.Client.Titles
local source = vide.source

local TitlesController = {}

TitlesController.State = {
	Worn = source(0),
	Owned = source({} :: { [number]: boolean }),
	Seen = source({} :: { [number]: boolean }),
	Progress = source({} :: { number }),
	IsLoaded = source(false),
	WornAt = source(-math.huge),
} :: Types.TTitlesState

local state = TitlesController.State

-- The titles toasted (or shown in the list) this visit, and those won and waiting for the toast.
local toasted: { [number]: boolean } = {}
local waiting: { number } = {}

-- How many titles are owned and NEW. Reads sources.
function TitlesController.NewCount(): number
	local seen = state.Seen()
	local count = 0
	for id in state.Owned() do
		if not seen[id] then
			count += 1
		end
	end

	return count
end

-- Wears owned title `id` (0 takes the worn one off), shown at once.
function TitlesController.Wear(id: number)
	if id ~= 0 and not state.Owned()[id] then return end
	if state.Worn() == id then return end
	vide.batch(function()
		state.Worn(id)
		state.WornAt(UiClock.Now())
	end)
	local entry = TitlesCore.ById[id]
	SoundsCore.PlayUINamed("UI.UpgradePick", if entry then Theme.Rarities[entry.Rarity].Pick else "Tick")
	ClientNetworkTitles.Wear.Fire(id)
end

-- Owned titles `ids` have been shown in the list: no longer NEW, here at once and on the server.
function TitlesController.MarkSeen(ids: { number })
	local owned, seen = state.Owned(), state.Seen()
	local fresh = {}
	for _, id in ids do
		if owned[id] and not seen[id] then table.insert(fresh, id) end
	end
	if #fresh == 0 then return end
	local now = table.clone(seen)
	for _, id in fresh do
		now[id] = true
		toasted[id] = true
		local at = table.find(waiting, id)
		if at then table.remove(waiting, at) end
	end
	state.Seen(now)
	ClientNetworkTitles.Seen.Fire(fresh)
end

-- Whether a title won waits for the toast.
function TitlesController.HasWaiting(): boolean
	return #waiting > 0
end

-- The titles waiting for the toast, the best first (by rarity, then the newest), taken: none is toasted again this
-- visit.
function TitlesController.TakeWaiting(): { number }
	local taken = table.clone(waiting)
	table.clear(waiting)
	table.sort(taken, function(a: number, b: number): boolean
		local first, second = TitlesCore.ById[a], TitlesCore.ById[b]
		if first.Rarity ~= second.Rarity then return ERarities[first.Rarity] > ERarities[second.Rarity] end
		return a > b
	end)
	for _, id in taken do
		toasted[id] = true
	end

	return taken
end

-- Titles taken for a toast that was pushed aside before it was answered or ran out (another card came to its place):
-- they wait for the next one.
function TitlesController.PutBack(ids: { number })
	local seen = state.Seen()
	for index = #ids, 1, -1 do
		local id = ids[index]
		toasted[id] = nil
		if not seen[id] and not table.find(waiting, id) then table.insert(waiting, 1, id) end
	end
end

local function toSet(ids: { number }): { [number]: boolean }
	local set = {}
	for _, id in ids do
		set[id] = true
	end

	return set
end

ServerNetworkTitles.Sync.On(function(worn: number, owned: { number }, seen: { number }, progress: { number })
	local seenSet = toSet(seen)
	for _, id in owned do
		if not seenSet[id] and not toasted[id] and not table.find(waiting, id) and TitlesCore.ById[id] then
			table.insert(waiting, id)
		end
	end
	vide.batch(function()
		state.Worn(worn)
		state.Owned(toSet(owned))
		state.Seen(seenSet)
		state.Progress(progress)
		state.IsLoaded(true)
	end)
end)

return Ignis.Register(TitlesController)
