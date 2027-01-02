-- The match as the field emotes are played on (EmotesService.SetField): who may play one, and what a lucky dap does to it.
-- The match goes slow while the drawn frames are up, then the dap's front rolls out (EnemiesService.DapBlast).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local EmotesService = require(ServerScriptService.GlobalServer.Services.EmotesService)
local EnemiesService = require(ServerScriptService.Server.Services.EnemiesService)
local FeatsService = require(ServerScriptService.Server.Services.FeatsService)
local RoundService = require(ServerScriptService.Server.Services.RoundService)
local TimeService = require(ServerScriptService.Server.Services.TimeService)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EFeats = require(ReplicatedStorage.Types.Enums.EFeats)

-- How long the match takes to come back to its own speed after the drawn frames (real seconds).
local OUT_SECONDS = 0.3

local emotesArena = {}

function emotesArena.Install()
	EmotesService.SetField({
		Standing = function(player: Player): BasePart?
			local entity = getCharacterEntityFromPlayer(player)
			if not entity or not World:has(entity, Tags.Alive) then return nil end
			if (World:get(entity, Components.CurrentHealth) or 0) <= 0 then return nil end
			return World:get(entity, Components.HumanoidRootPart)
		end,
		Turn = function(): number
			return RoundService.Round
		end,
		Met = function(luck: number)
			local speed = EmotesCore.INK_SPEED[luck]
			TimeService.SlowMotion({ At = 0, Scale = speed, In = 0, Hold = EmotesCore.INK / speed, Out = OUT_SECONDS })
		end,
		Blast = function(one: Player, two: Player, middle: Vector3, luck: number)
			if luck == EDapLuck.Mega then
				-- A bot's stand-in (standIns) has no Parent, and is nobody's feat.
				for _, player in { one, two } do
					if player.Parent then FeatsService.Count(player, EFeats.MegaDaps, 1) end
				end
			end
			local first, second = getCharacterEntityFromPlayer(one), getCharacterEntityFromPlayer(two)
			-- With a bot (standIns) both are the one player's.
			EnemiesService.DapBlast(
				first or second,
				if first and second ~= first then second else nil,
				middle :: any,
				luck == EDapLuck.Mega
			)
		end,
	})
end

return emotesArena
