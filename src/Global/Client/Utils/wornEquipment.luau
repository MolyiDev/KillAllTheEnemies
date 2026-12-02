-- The pieces the local player wears, as the server last sent them (Equipment.Sync), for what a client works out the
-- way the server does (an ability's cooldown). Whoever hears Equipment.Sync in the place writes it (a match's
-- EquipmentDropController); until then it holds none. It holds state, so every side requires the running copy
-- (Players.LocalPlayer.PlayerScripts.GlobalClient), never the StarterPlayer template: those are two modules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
local TData = require(ReplicatedStorage.Types.TData)

local wornEquipment = {}

local worn: { TData.TEquipment } = {}

-- `pieces`: the piece in each slot that holds one.
function wornEquipment.Set(pieces: { TData.TEquipment })
	worn = pieces
end

-- What the worn pieces add to `stat`, a whole set's own with them (EquipmentCore.StatOfPieces).
function wornEquipment.StatOf(stat: TData.TEquipmentStat): number
	return EquipmentCore.StatOfPieces(worn, stat)
end

return wornEquipment
