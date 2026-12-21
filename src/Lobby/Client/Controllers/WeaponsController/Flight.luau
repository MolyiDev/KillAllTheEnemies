-- The Gems a purchase or a level is paid with (GemFlight), flying out of the HUD's Gems pill into what they buy: the gun
-- on the stage, or the star the level lights. Each lands with a tick, and the moment they buy starts on the last. Each
-- star has its own flight on its own stamp, so levels pressed one after another fly at once. A last level's shards fly
-- beside its Gems, out of the cost block (ShardFlight).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local GemFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GemFlight)
local LevelStars = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LevelStars)
local ShardFlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ShardFlight)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local Info = require(script.Parent.Info)
local Stage = require(script.Parent.Stage)
local Types = require(script.Parent.Types)
local lobbyGuide = require(script.Parent.Parent.Parent.Utils.lobbyGuide)

local derive = vide.derive

local STARS = LevelStars.Count(LoadoutCore.MAX_LEVEL)

local Flight = {}

-- How long from the Gems setting off to the last landing: the moment a purchase is shown.
Flight.SECONDS = GemFlight.SECONDS

local function gunTo(): Vector2
	return Stage.GUN_AT
end

local function onBought(isLast: boolean, landed: number)
	uiSounds.Land("GemLand", landed - 1)
	if isLast then uiSounds.Play("Bought") end
end

function Flight.Build(state: Types.TWeaponsState): { ImageLabel }
	local pieces = {}
	local function add(flight: { ImageLabel })
		table.move(flight, 1, #flight, #pieces + 1, pieces)
	end

	local gemsFrom = function(): Vector2
		return state.GemsFrom()
	end
	add(GemFlight.Build({
		Now = state.Now,
		PaidAt = state.PaidAt,
		From = gemsFrom,
		ThrowAngle = lobbyGuide.GemThrow,
		Grow = lobbyGuide.GemSize,
		To = gunTo,
		OnLanded = onBought,
	}))

	-- The gun on show's stars: picking another gun while they fly takes them off with its stars.
	local paidAt = function(): { [number]: number }?
		return state.UpgradeFlights()[state.Selected()]
	end
	for star = 1, STARS do
		local starPaidAt = LevelStars.PaidAt(paidAt, star)
		-- Read as they fly: the panel rides up under the top bar.
		local to = function(): Vector2
			return Info.StarAt(star)
		end
		local shards = derive(function(): { ShardsCore.TCost }?
			local gun = DataCore.Weapons.ById[state.Selected()]
			return if gun then LoadoutCore.UpgradeShards(gun, star) else nil
		end)
		add(GemFlight.Build({
			Now = state.Now,
			PaidAt = starPaidAt,
			From = gemsFrom,
			To = to,
			OnLanded = function(isLast: boolean, landed: number)
				LevelStars.PlayLanding(isLast, landed, shards() ~= nil, star == STARS)
			end,
		}))
		if not LoadoutCore.HasShards(star) then continue end
		add(ShardFlight.Build({
			Now = state.Now,
			PaidAt = starPaidAt,
			Costs = shards,
			From = Info.ShardAt,
			To = to,
		}))
	end

	return pieces
end

return Flight
