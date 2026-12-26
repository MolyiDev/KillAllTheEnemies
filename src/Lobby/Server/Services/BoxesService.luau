-- The cosmetic boxes (BoxesCore's rules): what each player's counts and snacks are, told to their screen (Boxes.State),
-- and the openings themselves. Up to ten are drawn, given and paid for in one write, before anything moves on a screen,
-- so nothing is lost by leaving half way through the show.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkBoxes = NetworkMeta.Server.Boxes
local ClientNetworkBoxes = NetworkMeta.Client.Boxes

-- The snacks every player has once, as a box first waits for them: the first opening is free.
local FIRST_SNACKS = 1
-- The largest count of snacks the network carries.
local MAX_TOLD = 65535

-- What an opening did: each box's outcome in the order drawn, and what they took.
export type TOpened = {
	Results: { BoxesCore.TResult },
	Snacks: number,
	Gems: number,
}

local BoxesService = {}

local random = Random.new()

local function ownedOf(profile: TProfile.TProfile): { [string]: boolean }
	local save = profile.Equipment
	return if save and save.CosmeticsOwned then save.CosmeticsOwned else {}
end

-- Whether any box is there for players now: with none, nobody is told or given anything.
local function hasBox(): boolean
	for _, box in DataCore.Boxes.Every do
		if BoxesCore.IsOut(box) then return true end
	end
	return false
end

-- Opens up to `asked` of `box` for `player`, paid for as BoxesCore.CostOf says. Fewer when the box is complete before
-- the last, and then only those opened are paid for. Nil when none was.
function BoxesService.Open(player: Player, box: TData.TBox, asked: number): TOpened?
	local looks = BoxesCore.LooksOf(box)
	local isRestricted = ShopService.IsRandomRestricted(player)
	local opened: TOpened? = nil

	DatabaseService.Update(player, function(profile)
		local snacks = profile.Snacks or BoxesCore.NoSnacks()
		local cost = BoxesCore.CostOf(
			box,
			math.clamp(asked, 0, BoxesCore.MAX_COUNT),
			BoxesCore.SnacksOf(snacks, isRestricted),
			profile.Gems,
			isRestricted
		)
		if not cost then return false end

		local boxes = profile.Boxes or {}
		local save = boxes[box.Name] or BoxesCore.Empty()
		local results: { BoxesCore.TResult } = {}
		local back = 0
		for _ = 1, cost.Count do
			local owned = ownedOf(profile)
			if BoxesCore.IsComplete(looks, owned) then break end
			local result = BoxesCore.Open(box, looks, save, owned, random)
			for _, name in result.Looks do
				EquipmentService.GiveCosmetic(profile, name)
			end
			back += result.Back
			table.insert(results, result)
		end
		if #results == 0 then return false end

		local eaten = if cost.Snacks > 0 then #results * box.Snacks else 0
		local paid = if cost.Gems > 0 then #results * box.Price else 0
		if eaten > 0 then
			BoxesCore.TakeSnacks(snacks, eaten, isRestricted)
			profile.Snacks = snacks
		end
		boxes[box.Name] = save
		profile.Boxes = boxes
		profile.Gems += back - paid
		AnalyticsEventsService.SetSource(
			profile,
			-- One tried out before it is out is no real spending.
			if box.Enabled then EEconomySources.Box else EEconomySources.Console,
			box.Name
		)

		opened = { Results = results, Snacks = eaten, Gems = paid }
		return true
	end)

	return opened
end

local function send(player: Player, profile: TProfile.TProfile)
	if not hasBox() then return end
	local snacks = profile.Snacks or BoxesCore.NoSnacks()
	local list = {}
	for _, box in DataCore.Boxes.Every do
		local save = if profile.Boxes then profile.Boxes[box.Name] else nil
		if save then
			table.insert(list, { Box = box.Id, Openings = save.Openings, Fill = save.Fill, Stars = save.Stars })
		end
	end

	ServerNetworkBoxes.State.Fire(player, math.min(snacks.Free, MAX_TOLD), math.min(snacks.Bought, MAX_TOLD), list)
end

-- The free first opening, once: Boxes is nil only until then.
local function giveFirst(player: Player)
	DatabaseService.Update(player, function(profile)
		if profile.Boxes then return false end
		local snacks = profile.Snacks or BoxesCore.NoSnacks()
		BoxesCore.AddSnacks(snacks, FIRST_SNACKS, false)
		profile.Snacks = snacks
		profile.Boxes = {}
		return true
	end)
end

-- A result as the wire has it: its looks by their places in the prize's.
local function packed(box: TData.TBox, result: BoxesCore.TResult): any
	local places = {}
	for _, name in result.Looks do
		table.insert(places, table.find(box.Prizes[result.Prize].Looks, name) :: number)
	end
	return { Prize = result.Prize, Looks = places, Back = result.Back }
end

BoxesService.OnDataLoaded = function(player: Player)
	if not hasBox() then return end
	giveFirst(player)
	local profile = DatabaseService.Get(player)
	if profile then send(player, profile) end
end :: TPlayerEvents.OnDataLoaded

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile, old: TProfile.TProfile?)
	if old and profile.Snacks == old.Snacks and profile.Boxes == old.Boxes then return end
	send(player, profile)
end)

-- Needs no character: a box is opened from its screen whatever their body is doing. Every Open is answered, a refused
-- one too, so the box waiting on it never stays agape. It is fired in the same frame as the profile it changed, so the
-- client hears both together and the HUD's hold puts its numbers back before drawing.
ClientNetworkBoxes.Open.On(function(player: Player, boxId: number, count: number)
	local box = DataCore.Boxes.ById[boxId]
	local opened = if box and BoxesCore.IsOut(box) then BoxesService.Open(player, box, count) else nil
	if not box or not opened then
		ServerNetworkBoxes.Opened.Fire(player, boxId, 0, 0, {})
		return
	end

	local results = table.create(#opened.Results)
	for index, result in opened.Results do
		results[index] = packed(box, result)
	end
	ServerNetworkBoxes.Opened.Fire(player, boxId, opened.Snacks, opened.Gems, results)
end)

return Ignis.Register(BoxesService)
