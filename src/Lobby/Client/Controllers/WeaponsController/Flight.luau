-- The Gems a purchase or a level is paid with (GemFlight), flying out of the HUD's Gems pill into what they buy: the gun
-- on the stage, or the star the level lights. Each lands with a tick, and the moment they buy starts on the last.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Info = require(script.Parent.Info)
local Stage = require(script.Parent.Stage)
local Types = require(script.Parent.Types)

local derive = vide.derive

local Flight = {}

-- How long from the Gems setting off to the last landing: the moment a purchase is shown.
Flight.SECONDS = GemFlight.SECONDS

function Flight.Build(state: Types.TWeaponsState): { ImageLabel }
	local target = derive(function(): Vector2
		if state.PaidFor() == "Buy" then return Stage.GUN_AT end
		local level = (state.Levels()[state.UpgradedGun()] or 1)
		-- Before the Sync is let through the level shown is the old one: the star lit is the next.
		local star = if state.Now() < state.UpgradedAt() then level + 1 else level
		return Info.StarAt(math.min(star, LoadoutCore.MAX_LEVEL))
	end)

	return GemFlight.Build({
		Now = state.Now,
		PaidAt = state.PaidAt,
		From = state.GemsFrom,
		To = target,
		OnLanded = function(isLast: boolean)
			SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
			if not isLast then return end
			if state.PaidFor() == "Buy" then
				SoundsCore.PlayUINamed("UI.UpgradePick", "RevealLegendary")
			else
				SoundsCore.PlayUINamed("UI", "WeaponUpgrade")
			end
		end,
	})
end

return Flight
