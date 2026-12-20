-- The run's relics on this client (PlanRelics.md; RelicsService decides who holds what, and nothing is asked of it):
-- every player's copies as the server tells them, the passives they add handed to wornEquipment (so walk speed, fire
-- rate, crits and haste are worked out as the server does), each find drawn in the world from where it was found to
-- its taker (Utils/relicShow), and each find (as it lands), loss, boost and deed as a signal for the HUD. It asks the
-- server to throw a copy on the floor (the squad screen's DROP) or pick one up (a drop's GRAB prompt), and draws what
-- lies there (Utils/relicDrops).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local PromptController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.PromptController)
local relicDrops = require(script.Parent.Parent.Utils.relicDrops)
local relicShow = require(script.Parent.Parent.Utils.relicShow)
local fovPunch = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.fovPunch)
local wornEquipment = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.wornEquipment)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local frameLabel = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.frameLabel)

local ServerNetworkRelics = Network.Server.Relics
local ClientNetworkRelics = Network.Client.Relics
local LocalPlayer = Players.LocalPlayer

local RELICS = DataCore.Relics.ById
local NO_ORDER: { number } = table.freeze({})
-- A find landing on this player punches the lens out a little (the hunt chest's pop is 3).
local LAND_PUNCH = 2
local LAND_PUNCH_SECONDS = 0.3

local RelicsController = {}

-- How a relic came (Relics.Held), for the HUD: a sync is drawn silently.
RelicsController.HOW = RelicsCore.HOW

-- (player, relic, copies, how) `player` holds `copies` of `relic` now (RelicsCore.HOW: a sync is drawn silently). A find
-- from somewhere fires as it lands on its taker, its flight there drawn in the world.
RelicsController.OnFound = Signal.new()
-- (player, relic, how) `player` holds no more of `relic` (an Ammo relic taken over, or its last copy dropped: how is
-- HOW.Dropped).
RelicsController.OnLost = Signal.new()
-- (drop) the relic lying on the floor whose GRAB prompt is up for this player now, or nil once none is: { Relic, By
-- (who dropped it), At (where its prompt stands: the relic's middle), Around (its half height) }.
RelicsController.OnNear = Signal.new()
-- (player, relic, at, size) `player`'s `relic` did something at `at` (a reach in studs, or a count: Relics.Proc).
RelicsController.OnProc = Signal.new()
-- (player, seconds) every other relic of `player`'s counts one more copy for `seconds` more (0: it ended).
RelicsController.OnBoost = Signal.new()
-- A new run: every relic gone.
RelicsController.OnReset = Signal.new()
-- Asked of a find of `relic` by `player` out of `from` as it is drawn: what it rides out there (the stall's Mythic
-- Chest flying with its buyer: StallController), or nil for a find that hangs where it came out.
RelicsController.Ride = nil :: ((player: Player, relic: TData.TRelic, from: Vector3) -> relicShow.TRide?)?

-- Each player's copies by relic id as found, the ids in the order they were first found, and the relic whose boost is
-- on for them (a Blood Moon Idol's: every other relic counts one more copy until the server ends it).
local held: { [Player]: { [number]: number } } = {}
local order: { [Player]: { number } } = {}
local boostedBy: { [Player]: number } = {}
local scratchCopies: { [number]: number } = {}
-- The relics lying on the floor, by drop id (At: where each one's prompt stands), and the one whose prompt is up for
-- this player.
export type TDrop = { Relic: TData.TRelic, By: string, At: Vector3, Around: number }
local drops: { [number]: TDrop } = {}
local nearId: number? = nil

-- `player`'s copies of `relicId` as they count now: one more while another relic's boost is on.
function RelicsController.Copies(player: Player, relicId: number): number
	local own = held[player]
	local copies = if own then own[relicId] or 0 else 0
	if copies == 0 then return 0 end
	local booster = boostedBy[player]
	return if booster and booster ~= relicId then copies + 1 else copies
end

-- Asks to throw one copy of `relicId` on the floor (the server answers with Held or Lost as Dropped, and Dropped).
function RelicsController.Drop(relicId: number)
	ClientNetworkRelics.DropRelic.Fire(relicId)
end

-- `player`'s relic ids in the order they were first found.
function RelicsController.Order(player: Player): { number }
	return order[player] or NO_ORDER
end

-- `player`'s passives from their relics, handed to wornEquipment.
local function resum(player: Player)
	local own = held[player]
	if not own then
		wornEquipment.SetRelics(player, nil)
		return
	end
	table.clear(scratchCopies)
	for id in own do
		scratchCopies[id] = RelicsController.Copies(player, id)
	end
	wornEquipment.SetRelics(player, table.freeze(RelicsCore.Sum(scratchCopies, {})))
end

-- `player`'s root, for a find flying to them (nil while they have no body).
local function rootOf(player: Player): BasePart?
	local characterEntity = getCharacterEntityFromPlayer(player)
	return if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
end

local function colorOf(relic: TData.TRelic): Color3
	return (Theme.RaritiesByNumber[relic.Rarity] or Theme.Rarities.Common).Accent
end

-- A find of `relic` by `player` out of `from`: drawn rising there and flying to them, told as it lands. One picked up
-- off the floor hops out of where it hung and flies at once.
local function show(player: Player, relic: TData.TRelic, how: number, from: Vector3)
	local isGrab = how == RelicsCore.HOW.Grabbed
	local start = if isGrab then from + Vector3.yAxis * relicDrops.HOVER else from
	local rideOf = RelicsController.Ride
	local ride = if rideOf and not isGrab then rideOf(player, relic, from) else nil
	relicShow.Play(relic, colorOf(relic), start, function(): BasePart?
		return rootOf(player)
	end, function()
		local own = held[player]
		local copies = if own then own[relic.Id] else nil
		if player.Parent == nil or not copies then return end
		if player == LocalPlayer then fovPunch.Punch(LAND_PUNCH, LAND_PUNCH_SECONDS) end
		RelicsController.OnFound:Fire(player, relic, copies, how)
	end, isGrab, ride)
end

-- The drop whose prompt is up for this player: `id`, or none.
local function setNear(id: number?)
	if id == nearId then return end
	nearId = id
	RelicsController.OnNear:Fire(if id then drops[id] else nil)
end

local function forget(player: Player)
	held[player] = nil
	order[player] = nil
	boostedBy[player] = nil
	wornEquipment.SetRelics(player, nil)
end

RelicsController.OnStart = function()
	-- Its plate under the relic, the tip over it (HudController/Relics.NearTip): the relic between them, as in Survive a
	-- Million Monkeys, so both stay in view with the camera close or tilted down.
	PromptController.Draw(relicDrops.PROMPT, nil, { Around = relicDrops.AROUND })
	local lastFrameAt = os.clock()
	RunService.PreRender:Connect(frameLabel("RelicsController", function()
		local now = os.clock()
		relicShow.Step(now - lastFrameAt, TimeCore.TimeScale)
		relicDrops.Step(now - lastFrameAt, TimeCore.TimeScale)
		lastFrameAt = now
	end))
end

RelicsController.OnPlayerDisconnected = function(player: Player)
	forget(player)
end :: TPlayerEvents.OnPlayerDisconnected

ServerNetworkRelics.Held.On(function(player: Player, relicId: number, copies: number, how: number, from: Vector3)
	local relic = RELICS[relicId]
	if not relic or not player then return end
	local own = held[player]
	if not own then
		own = {}
		held[player] = own
	end
	if not own[relicId] then
		local list = order[player] or {}
		table.insert(list, relicId)
		order[player] = list
	end
	own[relicId] = copies
	resum(player)
	if how ~= RelicsCore.HOW.Synced and from.Magnitude > 0 then
		show(player, relic, how, from)
		return
	end
	RelicsController.OnFound:Fire(player, relic, copies, how)
end)

ServerNetworkRelics.Lost.On(function(player: Player, relicId: number, how: number)
	local relic = RELICS[relicId]
	local own = held[player]
	if not relic or not own or not own[relicId] then return end
	own[relicId] = nil
	local list = order[player]
	local index = if list then table.find(list, relicId) else nil
	if list and index then table.remove(list, index) end
	resum(player)
	RelicsController.OnLost:Fire(player, relic, how)
end)

ServerNetworkRelics.Reset.On(function()
	relicShow.Clear()
	relicDrops.Clear()
	table.clear(drops)
	setNear(nil)
	for player in table.clone(held) do
		forget(player)
	end
	table.clear(boostedBy)
	RelicsController.OnReset:Fire()
end)

ServerNetworkRelics.Boost.On(function(player: Player, boosterId: number, seconds: number)
	boostedBy[player] = if seconds > 0 then boosterId else nil
	resum(player)
	RelicsController.OnBoost:Fire(player, seconds)
end)

ServerNetworkRelics.Proc.On(function(player: Player, relicId: number, at: Vector3, size: number)
	local relic = RELICS[relicId] :: TData.TRelic?
	if not relic or not player then return end
	RelicsController.OnProc:Fire(player, relic, at, size)
end)

-- A relic on the floor: drawn thrown there from `from` (the zero vector: already lying there), its GRAB prompt asking
-- the server for it.
ServerNetworkRelics.Dropped.On(function(id: number, relicId: number, by: string, at: Vector3, from: Vector3)
	local relic = RELICS[relicId]
	if not relic then return end
	drops[id] = { Relic = relic, By = by, At = at + Vector3.yAxis * relicDrops.HOVER, Around = relicDrops.AROUND }
	relicDrops.Add(id, relic, colorOf(relic), at, if from.Magnitude > 0 then from else nil, function()
		ClientNetworkRelics.GrabRelic.Fire(id)
	end, function(isNear: boolean)
		if isNear then
			setNear(id)
		elseif nearId == id then
			setNear(nil)
		end
	end)
end)

-- Picked up: it bursts off the floor; its copy flies to its taker as the Held that follows.
ServerNetworkRelics.Taken.On(function(id: number, _: Player)
	drops[id] = nil
	relicDrops.Take(id, true)
	if nearId == id then setNear(nil) end
end)

return Ignis.Register(RelicsController)
