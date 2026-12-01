-- The Gems a purchase or a level is paid with (GemFlight), flying out of the HUD's Gems pill into what they buy: the gun
-- on the stage, or the star the level lights. Each lands with a tick, and the moment they buy starts on the last. Each
-- star has its own flight on its own stamp, so levels pressed one after another fly at once.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local Info = require(script.Parent.Info)
local Stage = require(script.Parent.Stage)
local Types = require(script.Parent.Types)

local STARS = LevelStars.Count(LoadoutCore.MAX_LEVEL)

local Flight = {}

-- How long from the Gems setting off to the last landing: the moment a purchase is shown.
Flight.SECONDS = GemFlight.SECONDS

local function gunTo(): Vector2
	return Stage.GUN_AT
end

local function onBought(isLast: boolean)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
	if isLast then SoundsCore.PlayUINamed("UI.UpgradePick", "RevealLegendary") end
end

local function onLevel(isLast: boolean)
	SoundsCore.PlayUINamed("UI.UpgradePick", "Tick")
	if isLast then SoundsCore.PlayUINamed("UI", "WeaponUpgrade") end
end

function Flight.Build(state: Types.TWeaponsState): { ImageLabel }
	local pieces = GemFlight.Build({
		Now = state.Now,
		PaidAt = state.PaidAt,
		From = state.GemsFrom,
		To = gunTo,
		OnLanded = onBought,
	})
	local count = #pieces

	-- The gun on show's stars: picking another gun while they fly takes them off with its stars.
	local paidAt = function(): { [number]: number }?
		return state.UpgradeFlights()[state.Selected()]
	end
	for star = 1, STARS do
		for _, piece in
			GemFlight.Build({
				Now = state.Now,
				PaidAt = LevelStars.PaidAt(paidAt, star),
				From = state.GemsFrom,
				-- Read as they fly: the panel rides up under the top bar.
				To = function(): Vector2
					return Info.StarAt(star)
				end,
				OnLanded = onLevel,
			})
		do
			count += 1
			pieces[count] = piece
		end
	end

	return pieces
end

return Flight
