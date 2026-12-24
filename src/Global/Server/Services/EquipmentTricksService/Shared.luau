-- What the tricks share (a leaf beside them): the wearers by player, the field they play on, the blow a trick deals
-- round a point, and what goes to the clients. init.luau writes the wearers and the field; a trick never requires
-- another.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Network = require(ServerScriptService.GlobalServer.Network)
local TricksCore = require(ReplicatedStorage.GlobalShared.Core.TricksCore)
local TData = require(ReplicatedStorage.Types.TData)
local Types = require(script.Parent.Types)

local ServerNetworkTricks = Network.Server.Tricks

local Shared = {}

Shared.Wearers = {} :: { [Player]: Types.TWearer }
-- The place's field (EquipmentTricksService.SetField): nil until it is set, and nothing plays meanwhile.
Shared.Field = nil :: Types.TField?

local numberOf: { [TData.TEquipmentTrick]: number } = {}
for index, trick in TricksCore.ORDER do
	numberOf[trick] = index
end

-- Everything within `radius` (and the grace) of `center` takes `seconds` of the wearer's gun's damage (none with no
-- gun, or 0 seconds) and what is left standing is shoved `shove` studs away (TField.Strike).
function Shared.Strike(wearer: Types.TWearer, center: Vector3, radius: number, seconds: number, shove: number)
	local field = Shared.Field
	if not field then return end
	local damage = field.GunDamage(wearer.Player) * seconds
	field.Strike(wearer, center, radius + TricksCore.GRACE, damage, shove)
end

-- Everybody draws what happened (TricksCore.FIRED) at `at`, to `body` (its id on the wire) when it is about one; all
-- but the wearer when `isExceptWearer`.
function Shared.Fire(wearer: Types.TWearer, what: number, at: Vector3, isExceptWearer: boolean?, body: number?)
	if isExceptWearer then
		ServerNetworkTricks.Fired.FireExcept(wearer.Player, wearer.InstanceId, what, at, body)
	else
		ServerNetworkTricks.Fired.FireAll(wearer.InstanceId, what, at, body)
	end
end

-- The wearer hears `trick` is ready in `seconds` (0 now, TricksCore.NOT_WORN no longer worn).
function Shared.Charged(player: Player, trick: TData.TEquipmentTrick, seconds: number)
	ServerNetworkTricks.Charged.Fire(player, numberOf[trick], math.max(seconds, 0))
end

return Shared
