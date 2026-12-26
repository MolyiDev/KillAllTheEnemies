-- SwitchesCore for the screens: the same questions, read through a vide source, so whatever asks one inside a derive or
-- an effect is worked out again when something is turned off or on live. Outside vide it answers the same.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)

local Switched = {}

local version = vide.source(0)
SwitchesCore.Observe(function()
	version(SwitchesCore.Version)
end)

-- For what asks a Core that asks the switches itself: read inside a derive, it is worked out again on every change.
function Switched.Track()
	version()
end

function Switched.IsOn(kind: SwitchesCore.TKind, name: string): boolean
	version()
	return SwitchesCore.IsOn(kind, name)
end

-- `system`: an ESystems value.
function Switched.IsSystemOn(system: string): boolean
	version()
	return SwitchesCore.IsSystemOn(system)
end

-- Whether a developer product may be prompted: asked right before the prompt too, not only where its button is drawn.
function Switched.IsProductOn(productId: number): boolean
	version()
	return SwitchesCore.IsProductOn(productId)
end

function Switched.IsOnSale(offer: ShopCore.TOffer): boolean
	version()
	return ShopCore.IsOnSale(offer)
end

return table.freeze(Switched)
