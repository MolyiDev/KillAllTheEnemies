-- What each player's relics add up to in a match (PlanRelics.md): their copies by relic id, Blood Moon's extra copy of
-- every other relic while it lasts, the passives those make (RelicsCore.Sum), and what a growing relic adds for now
-- (Hunter's Tally, Dragon Hoard, Boar Tusk: never a passive that shapes a weapon, which every client works out from the
-- copies alone). A leaf holding state on purpose: RelicsService writes it, and Utils/passives and the services whose
-- numbers a relic changes read it without requiring the service that requires them.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local TData = require(ReplicatedStorage.Types.TData)

type TSums = { [TData.TPassive]: number }

local relicsHeld = {}

local NONE: TSums = table.freeze({})

-- Each player's copies by relic id, as found.
local held: { [Player]: { [number]: number } } = {}
-- The relic whose extra copy of every other one is on now (Blood Moon Idol), by player.
local boostedBy: { [Player]: number } = {}
-- Each player's passives from their copies, frozen and replaced whole on a change (Utils/passives keeps shaped weapons
-- by it).
local sums: { [Player]: TSums } = {}
-- What each growing relic adds for now: its passive and how much, by relic id.
local live: { [Player]: { [number]: { Name: TData.TPassive, Value: number } } } = {}
local scratchCopies: { [number]: number } = {}

-- `player`'s copies of `relicId` as they count now: one more while another relic's boost is on.
function relicsHeld.Copies(player: Player, relicId: number): number
	local own = held[player]
	local copies = if own then own[relicId] or 0 else 0
	if copies == 0 then return 0 end
	local booster = boostedBy[player]
	return if booster and booster ~= relicId then copies + 1 else copies
end

-- `player`'s copies by relic id, as found (no boost). Never written by the reader.
function relicsHeld.Held(player: Player): { [number]: number }?
	return held[player]
end

-- What `player`'s relics add to `name` now.
function relicsHeld.Stat(player: Player, name: TData.TPassive): number
	local sum = sums[player]
	local total = if sum then sum[name] or 0 else 0
	local growing = live[player]
	if not growing then return total end
	for _, entry in growing do
		if entry.Name == name then
			total += entry.Value
		end
	end

	return total
end

-- `player`'s passives from their copies: one table until they change.
function relicsHeld.Sums(player: Player): TSums
	return sums[player] or NONE
end

local function resum(player: Player)
	local own = held[player]
	if not own then
		sums[player] = nil
		return
	end
	table.clear(scratchCopies)
	for id in own do
		scratchCopies[id] = relicsHeld.Copies(player, id)
	end
	sums[player] = table.freeze(RelicsCore.Sum(scratchCopies, {}))
end

-- Sets `player`'s copies of `relicId` as found (0 takes it away).
function relicsHeld.Set(player: Player, relicId: number, copies: number)
	local own = held[player]
	if not own then
		own = {}
		held[player] = own
	end
	own[relicId] = if copies > 0 then copies else nil
	if not next(own) then held[player] = nil end
	resum(player)
end

-- Every other relic of `player`'s counts one more copy while `boosterId` (a relic's id) is set; nil ends it.
function relicsHeld.SetBoost(player: Player, boosterId: number?)
	boostedBy[player] = boosterId
	resum(player)
end

-- The relic whose boost is on for `player` now, nil for none.
function relicsHeld.BoosterOf(player: Player): number?
	return boostedBy[player]
end

-- A growing relic's (`relicId`): `value` of `name` for `player` for now (0 takes it off).
function relicsHeld.SetLive(player: Player, relicId: number, name: TData.TPassive, value: number)
	local own = live[player] or {}
	local entry = own[relicId]
	if value == 0 then
		own[relicId] = nil
	elseif entry then
		entry.Name = name
		entry.Value = value
	else
		own[relicId] = { Name = name, Value = value }
	end
	live[player] = if next(own) then own else nil
end

function relicsHeld.Clear(player: Player)
	held[player] = nil
	boostedBy[player] = nil
	sums[player] = nil
	live[player] = nil
end

function relicsHeld.ClearAll()
	table.clear(held)
	table.clear(boostedBy)
	table.clear(sums)
	table.clear(live)
end

return relicsHeld
