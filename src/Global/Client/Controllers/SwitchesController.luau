-- What is turned off live (SwitchesCore) on this client, in every place: the value the server relays (ConfigsService)
-- read as the server reads it (SwitchesCatalog), so both find the same names off. The server decides: this only lets
-- the screens leave out, or show as unavailable, what it would refuse. UI/Switched is what a screen asks.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local SwitchesCatalog = require(ReplicatedStorage.GlobalShared.Core.SwitchesCatalog)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)

local SwitchesController = {}

-- What was left out of it is warned about once, by the server.
ConfigsCore.Observe(EConfigKeys.Disabled, function(raw: any)
	local off = SwitchesCatalog.Resolve(raw)
	SwitchesCore.Set(off)
end)

return Ignis.Register(SwitchesController)
