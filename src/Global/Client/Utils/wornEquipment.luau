-- The pieces each player wears, for what a client works out the way the server does: the local player's as the server
-- last sent them (Equipment.Sync, written by whoever hears it in the place: a match's EquipmentDropController), and
-- everybody's, drawn or not, as Equipment.Worn tells them (EquipmentWearController). A weapon's record is shaped by
-- its holder's (PassivesCore.Shape) from what they wear and what an ultimate adds to their passives meanwhile
-- (SetBoosts: Frenzy's Area), as the server shapes it, so what is drawn is what is dealt.
-- It holds state, so every side requires the running copy (Players.LocalPlayer.PlayerScripts.GlobalClient), never the
-- StarterPlayer template: those are two modules.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local TData = require(ReplicatedStorage.Types.TData)

local LocalPlayer = Players.LocalPlayer

local wornEquipment = {}

local NONE: { TData.TEquipment } = table.freeze({})

local worn: { TData.TEquipment } = {}
local wornBy: { [Player]: { TData.TEquipment } } = {}
-- What an ultimate adds to each player's passives for now, by name (the server's AbilityService/Empower).
local boosts: { [Player]: { [TData.TPassive]: number } } = {}
-- Each player's weapons with their passives laid on, by the plain record: forgotten when what they wear or what
-- boosts them changes.
local shaped: { [Player]: { [TData.TGun]: TData.TGun } } = {}

-- `pieces`: the piece in each slot that holds one.
function wornEquipment.Set(pieces: { TData.TEquipment })
	worn = pieces
	shaped[LocalPlayer] = nil
end

-- What `player` wears, drawn or not (Equipment.Worn).
function wornEquipment.SetFor(player: Player, pieces: { TData.TEquipment })
	wornBy[player] = pieces
	shaped[player] = nil
end

function wornEquipment.Forget(player: Player)
	wornBy[player] = nil
	boosts[player] = nil
	shaped[player] = nil
end

-- What an ultimate adds to `player`'s passives while it lasts, by name; nil once it is over. Their weapons are shaped
-- again from the next shot.
function wornEquipment.SetBoosts(player: Player, added: { [TData.TPassive]: number }?)
	boosts[player] = added
	shaped[player] = nil
end

-- What `player` wears: the local player's as Equipment.Sync last said, once it has, else as Equipment.Worn says.
local function piecesOf(player: Player): { TData.TEquipment }
	if player == LocalPlayer and #worn > 0 then return worn end
	return wornBy[player] or NONE
end

-- What the local player's worn pieces add to `stat`, a whole set's own with them (EquipmentCore.StatOfPieces).
function wornEquipment.StatOf(stat: TData.TEquipmentStat): number
	return EquipmentCore.StatOfPieces(piecesOf(LocalPlayer), stat)
end

-- What `player` wears, drawn or not.
function wornEquipment.PiecesOf(player: Player): { TData.TEquipment }
	return piecesOf(player)
end

-- What `player`'s worn pieces add to `stat`, a whole set's own with them.
function wornEquipment.StatOfPlayer(player: Player, stat: TData.TEquipmentStat): number
	return EquipmentCore.StatOfPieces(piecesOf(player), stat)
end

-- `gun` as `player` holds it: their worn pieces' passives and marks, and an ultimate's boosts, laid on
-- (PassivesCore.Shape). Nobody's holder is the plain record.
function wornEquipment.Shape(gun: TData.TGun, player: Player?): TData.TGun
	if not player then return gun end
	local own = shaped[player]
	local known = if own then own[gun] else nil
	if known then return known end

	local pieces = piecesOf(player)
	local added = boosts[player]
	local result = PassivesCore.Shape(gun, function(name)
		return EquipmentCore.StatOfPieces(pieces, name) + (if added then added[name] or 0 else 0)
	end, EquipmentCore.MarksOfPieces(pieces))
	if not own then
		own = {}
		shaped[player] = own
	end
	own[gun] = result
	return result
end

return wornEquipment
