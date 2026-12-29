-- What each player's passives add up to in a match (PassivesCore): their run cards and the potions they drank (summed
-- by upgrade id in upgradeStats, each read as the passive its card adds to), the equipment they wear, their relics
-- (relicsHeld), what an ultimate adds while it lasts (AbilityService/Empower) and what the console set. And each
-- weapon's record with their passives laid on (PassivesCore.Shape), kept by what it was shaped for (the outfit, the
-- relics, the ultimate's passives), so a new one is shaped again. A leaf holding state on purpose: the
-- services that read a passive require it, and it requires none of theirs.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Empower = require(ServerScriptService.GlobalServer.Services.AbilityService.Empower)
local EquipmentService = require(ServerScriptService.GlobalServer.Services.EquipmentService)
local relicsHeld = require(script.Parent.relicsHeld)
local upgradeStats = require(script.Parent.upgradeStats)
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local lentGuns = require(ReplicatedStorage.GlobalShared.Utils.lentGuns)
local TData = require(ReplicatedStorage.Types.TData)

local passives = {}

-- What the console added to each player's passives (`passive`), by name.
local console: { [Player]: { [string]: number } } = {}
-- What the equipment's tricks add for now (the Queen's Fangs' stack of damage), by name.
local tricks: { [Player]: { [string]: number } } = {}
-- Each player's weapons shaped, by what they were shaped for (the outfit, EquipmentService.WornOf's list, and the
-- passives an ultimate adds, Empower.Passives) and the plain record.
local shaped: {
	[Player]: {
		Outfit: { TData.TEquipment },
		Relics: { [TData.TPassive]: number },
		Empowered: { [TData.TPassive]: number }?,
		Guns: { [TData.TGun]: TData.TGun },
	},
} =
	{}

-- What every one of `player`'s sources adds to `name`.
function passives.Get(player: Player, name: TData.TPassive): number
	local card = PassivesCore.CARDS[name]
	local total = if card then upgradeStats.Get(player, card) else 0
	local own = console[player]
	local trick = tricks[player]
	return total
		+ EquipmentService.StatOf(player, name)
		+ relicsHeld.Stat(player, name)
		+ Empower.Stat(player, name)
		+ (if own then own[name] or 0 else 0)
		+ (if trick then trick[name] or 0 else 0)
end

-- A trick's: `value` more of `name` for `player` while it lasts (0 takes it off). Never a passive that shapes a weapon:
-- what a client draws of a weapon is shaped from what is worn alone.
function passives.SetTrick(player: Player, name: TData.TPassive, value: number)
	local own = tricks[player] or {}
	own[name] = if value == 0 then nil else value
	tricks[player] = if next(own) then own else nil
end

-- `gun` as `player` holds it. Only the equipment, the relics, an ultimate, the console and a loan of it (lentGuns) shape it (no card or potion
-- changes a weapon's shape or kind), since every client shapes it too from those five (its Utils/wornEquipment): what is
-- dealt is what is drawn. `levelScale`: its loadout level's damage, which no match changes, so one shape a gun is kept.
function passives.Shape(player: Player, gun: TData.TGun, levelScale: number): TData.TGun
	local outfit = EquipmentService.WornOf(player)
	local relics = relicsHeld.Sums(player)
	local empowered = Empower.Passives(player)
	local own = shaped[player]
	if not own or own.Outfit ~= outfit or own.Relics ~= relics or own.Empowered ~= empowered then
		own = { Outfit = outfit, Relics = relics, Empowered = empowered, Guns = {} }
		shaped[player] = own
	end
	local known = own.Guns[gun]
	if known then return known end

	local set = console[player]
	local lent = lentGuns.BoostOf(player, gun.Id)
	local result = PassivesCore.Shape(gun, function(name)
		return EquipmentService.StatOf(player, name)
			+ (relics[name] or 0)
			+ (if empowered then empowered[name] or 0 else 0)
			+ (if set then set[name] or 0 else 0)
			+ (if lent then lent.Passives[name] or 0 else 0)
	end, EquipmentCore.MarksOfPieces(outfit), if lent then levelScale * lent.Damage else levelScale)
	own.Guns[gun] = result
	return result
end

-- What the console added to `name` for `player`.
function passives.Console(player: Player, name: TData.TPassive): number
	local own = console[player]
	return if own then own[name] or 0 else 0
end

-- What the console added to everybody, by player and name: for a client that joins after.
function passives.EveryConsole(): { [Player]: { [string]: number } }
	return console
end

-- The console's: `value` more of `name` for `player` (0 takes it off), shaping their weapons again. Called through
-- UpgradesService.SetPassive alone, which tells the clients.
function passives.SetConsole(player: Player, name: TData.TPassive, value: number)
	local own = console[player] or {}
	own[name] = if value == 0 then nil else value
	console[player] = own
	shaped[player] = nil
end

-- `player`'s weapons are shaped again on their next shot: what their level makes of them changed (WeaponService's run
-- weapon levels).
function passives.Reshape(player: Player)
	shaped[player] = nil
end

function passives.Clear(player: Player)
	console[player] = nil
	tricks[player] = nil
	shaped[player] = nil
end

return passives
