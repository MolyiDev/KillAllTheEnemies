-- What each player's passives add up to in a match (PassivesCore): their run cards and the potions they drank (summed by
-- upgrade id in upgradeStats, each read as the passive its card adds to), the equipment they wear, and what the console
-- set. And each weapon's record with their passives laid on (PassivesCore.Shape), kept by the outfit it was shaped for,
-- so a new outfit is shaped again. A leaf holding state on purpose: the services that read a passive require it, and
-- it requires none of theirs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local upgradeStats = require(script.Parent.upgradeStats)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local passives = {}

-- What the console added to each player's passives (`passive`), by name.
local console: { [Player]: { [string]: number } } = {}
-- Each player's weapons shaped, by the outfit (EquipmentService.WornOf's list) and the plain record.
local shaped: { [Player]: { Outfit: { TData.TEquipment }, Guns: { [TData.TGun]: TData.TGun } } } = {}

-- What every one of `player`'s sources adds to `name`.
function passives.Get(player: Player, name: TData.TPassive): number
	local card = PassivesCore.CARDS[name]
	local total = if card then upgradeStats.Get(player, card) else 0
	local own = console[player]
	return total + EquipmentService.StatOf(player, name) + (if own then own[name] or 0 else 0)
end

-- `gun` as `player` holds it. Only the equipment shapes it (no card or potion changes a weapon's shape or kind), since
-- every client shapes it too from what each player wears (the client's Utils/wornEquipment): what is dealt is what is
-- drawn. The console's passives shape it here alone.
function passives.Shape(player: Player, gun: TData.TGun): TData.TGun
	local outfit = EquipmentService.WornOf(player)
	local own = shaped[player]
	if not own or own.Outfit ~= outfit then
		own = { Outfit = outfit, Guns = {} }
		shaped[player] = own
	end
	local known = own.Guns[gun]
	if known then return known end

	local set = console[player]
	local result = PassivesCore.Shape(gun, function(name)
		return EquipmentService.StatOf(player, name) + (if set then set[name] or 0 else 0)
	end, EquipmentCore.MarksOfPieces(outfit))
	own.Guns[gun] = result
	return result
end

-- The console's: `value` more of `name` for `player` (0 takes it off), shaping their weapons again.
function passives.SetConsole(player: Player, name: TData.TPassive, value: number)
	local own = console[player] or {}
	own[name] = if value == 0 then nil else value
	console[player] = own
	shaped[player] = nil
end

function passives.Clear(player: Player)
	console[player] = nil
	shaped[player] = nil
end

return passives
