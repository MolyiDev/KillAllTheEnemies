-- What admin abuse does that only a match has (AbuseService runs it): the disco's double Gold, the rain of Gold,
-- OVERPOWERED's passives; and the two commands that are the monsters', `horde` and `nuke`.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AbuseService = require(ServerScriptService.GlobalServer.Services.AbuseService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local MatchService = require(script.Parent.MatchService)
local RoundService = require(script.Parent.RoundService)
local UpgradesService = require(script.Parent.UpgradesService)
local arenaFloor = require(script.Parent.Parent.Utils.arenaFloor)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local MatchAbuseService = {}

local PERMISSION_DEV = "command.dev"
-- A horde climbs out this many at a time, so it pours in and no one frame makes them all.
local HORDE_BATCH = 8
local HORDE_GAP = 0.12

-- Which horde is pouring in: a newer one, or a stop, ends the one before.
local horde = 0
-- The same for a rain of Gold.
local rain = 0

local function setPower(players: { Player }, isOn: boolean)
	for _, player in players do
		if not player.Parent then continue end
		for passive, value in AbuseCore.POWER :: { [string]: number } do
			UpgradesService.SetPassive(player, passive :: TData.TPassive, if isOn then value else 0)
		end
	end
end

-- A part of the rain of Gold to everybody here, until it is over.
local function payGold(amount: number)
	rain += 1
	local mine = rain
	local part = math.max(amount // AbuseCore.RAIN_PARTS, 1)
	for _ = 1, AbuseCore.RAIN_PARTS do
		task.wait(AbuseCore.RAIN_SECONDS / AbuseCore.RAIN_PARTS)
		if rain ~= mine then return end
		for _, player in Players:GetPlayers() do
			EconomyService.AddGold(player, part, EEconomySources.Console)
		end
	end
end

-- The bodies a horde is made of: everything the Index knows but the bosses.
local function hordeTypes(): { number }
	local ids = {}
	for _, enemy in DataCore.Enemies.All do
		if enemy.IndexIcon and not enemy.IsBoss then table.insert(ids, enemy.Id) end
	end

	return ids
end

local function registerHorde()
	Conch.register("horde", {
		permissions = { PERMISSION_DEV },
		description = "Monsters of every kind climb out all over the map at once.",
		arguments = function()
			return CommandTypes.count("amount", "How many.")
		end,
		callback = function(amount: number)
			local ids = hordeTypes()
			local count = math.clamp(math.floor(amount), 1, 255)
			local first = arenaFloor.Random()
			if not first or not EnemiesService.Spawn(ids[math.random(#ids)], first) then
				commandContext.Log("error", "None came: the arena is full, or not ready yet.")
				return
			end

			horde += 1
			local mine = horde
			-- No round counts them, so they never hold a wave open. Past the cap the rest are let go.
			task.spawn(function()
				for index = 2, count do
					if index % HORDE_BATCH == 0 then task.wait(HORDE_GAP) end
					if horde ~= mine then return end
					local at = arenaFloor.Random()
					if at then EnemiesService.Spawn(ids[math.random(#ids)], at) end
				end
			end)
			commandContext.Log("normal", `A horde of {count} is climbing out.`)
		end,
	})
end

local function registerNuke()
	Conch.register("nuke", {
		permissions = { PERMISSION_DEV },
		description = "Blow up every monster on the map, bosses too: the Nuke All without buying it.",
		arguments = function() end,
		callback = function()
			local player = commandContext.Player()
			horde += 1
			if not player or not MatchService.Nuke(player) then
				commandContext.Log("error", "Nothing to blow up.")
				return
			end
			commandContext.Log("normal", "Boom.")
		end,
	})
end

MatchAbuseService.OnStart = function()
	registerHorde()
	registerNuke()
end

AbuseService.OnStarted:Connect(function(kind: AbuseCore.TKind, players: { Player }, amount: number)
	if kind.Name == "Disco" then
		RoundService.KillGold = AbuseCore.DISCO_GOLD
	elseif kind.Name == "Power" then
		setPower(players, true)
	elseif kind.Pays == "Gold" then
		task.spawn(payGold, amount)
	end
end)

AbuseService.OnEnded:Connect(function(kind: AbuseCore.TKind, players: { Player })
	if kind.Name == "Disco" then
		RoundService.KillGold = 1
	elseif kind.Name == "Power" then
		setPower(players, false)
	end
end)

return Ignis.Register(MatchAbuseService)
