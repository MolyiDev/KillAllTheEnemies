-- The in-game bench's server side (2026-12-12): a Script run.py parents into a playtest's ServerScriptService, so it
-- requires the game's own module copies (an execute_luau gets copies of its own). Commands come through
-- ServerStorage.PerfDriver (a BindableEvent) and answers print as DRIVER lines.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local ServerStorage = game:GetService("ServerStorage")
local Services = ServerScriptService.Server.Services
local BossIntroService = require(Services.BossIntroService)
local CharacterService = require(Services.CharacterService)
local EnemiesService = require(Services.EnemiesService)
local RoundService = require(Services.RoundService)
local WeaponService = require(Services.WeaponService)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)

local event = ServerStorage:FindFirstChild("PerfDriver") or Instance.new("BindableEvent")
event.Name = "PerfDriver"
event.Parent = ServerStorage

local commands = {}
-- Until when (os.clock) the kill loops run: a new command replaces the old window, `cycle 1 0` stops it.
local cycleUntil = 0
local churnUntil = 0

local function rootOf(): BasePart?
	local player = Players:GetPlayers()[1]
	local character = if player then player.Character else nil
	return if character then character:FindFirstChild("HumanoidRootPart") :: BasePart? else nil
end

-- Every type a wave sends (no boss, prop or treasure body).
local function roster(): { number }
	local ids = {}
	for _, enemy in DataCore.Enemies.All do
		if enemy.IsBoss or enemy.Boss or enemy.IsProp or enemy.Treasure or enemy.SpawnWeight <= 0 then continue end
		table.insert(ids, enemy.Id)
	end
	return ids
end

-- One body of type `dataId` on the floor in a ring round the player, a few spots tried: true when it stood.
local function spawnAround(root: BasePart, dataId: number, low: number, high: number): boolean
	for _ = 1, 12 do
		local angle = math.random() * math.pi * 2
		local radius = low + math.random() * (high - low)
		local x, z = root.Position.X + math.cos(angle) * radius, root.Position.Z + math.sin(angle) * radius
		local y = ArenaCore.GetFloorY(x, z, root.Position.Y + 20)
		if y then return EnemiesService.Spawn(dataId, vector.create(x, y, z)) ~= nil end
	end
	return false
end

-- The player kills one random body (bosses spared) through Kill, so the client ragdolls it as a shot's kill would.
local function killRandom()
	local player = Players:GetPlayers()[1]
	local inflictor = if player then getCharacterEntityFromPlayer(player) else nil
	local bodies = {}
	for entity in EnemyWorld:query(Tags.Enemy) do
		if not EnemyWorld:has(entity, Tags.Boss) then table.insert(bodies, entity) end
	end
	if #bodies == 0 then return end

	local entity = bodies[math.random(#bodies)]
	EnemiesService.Kill(inflictor, entity, EnemyWorld:get(entity, Components.MaxHealth) or 100)
end

function commands.god()
	return CharacterService.ToggleGod(Players:GetPlayers()[1])
end

-- `hold <EWeaponsIds key>`: the console's `weapon hold`.
function commands.hold(key: string)
	return WeaponService.Equip(Players:GetPlayers()[1], (EWeaponsIds :: any)[key])
end

-- `crowd <n> <min> <max>`: spawning paused, n mixed bodies in a ring round the player.
function commands.crowd(count: string?, minRadius: string?, maxRadius: string?)
	local root = rootOf()
	if not root then return "no root" end
	RoundService.IsSpawningPaused = true
	local ids = roster()
	local low, high = tonumber(minRadius) or 30, tonumber(maxRadius) or 100
	local spawned = 0
	for index = 1, tonumber(count) or 255 do
		if spawnAround(root, ids[index % #ids + 1], low, high) then
			spawned += 1
		end
		if index % 20 == 0 then task.wait() end
	end
	return spawned
end

-- `cycle <a second> <seconds>`: spawning paused, a random body killed and another of a random type arriving in its
-- place that many times a second, so the crowd stays full while bodies die and arrive.
function commands.cycle(rate: string?, seconds: string?)
	local perSecond = tonumber(rate) or 12
	cycleUntil = os.clock() + (tonumber(seconds) or 60)
	RoundService.IsSpawningPaused = true
	local ids = roster()
	task.spawn(function()
		while os.clock() < cycleUntil do
			killRandom()
			local root = rootOf()
			if root then spawnAround(root, ids[math.random(#ids)], 30, 90) end
			task.wait(1 / perSecond)
		end
	end)
	return "cycling"
end

-- `churn <a second> <seconds>`: a random body killed that many times a second, the wave sending its own bodies.
function commands.churn(rate: string?, seconds: string?)
	local perSecond = tonumber(rate) or 10
	churnUntil = os.clock() + (tonumber(seconds) or 30)
	task.spawn(function()
		while os.clock() < churnUntil do
			killRandom()
			task.wait(1 / perSecond)
		end
	end)
	return "churning"
end

-- `wave <n>`: the console's jump, spawns running as a wave runs them.
function commands.wave(round: string?)
	RoundService.IsSpawningPaused = false
	RoundService.Stop()
	EnemiesService.ClearAll()
	RoundService.JumpTo(tonumber(round) or 20)
	return "wave"
end

-- `boss <EEnemiesIds key>`: the console's `boss`, intro and all.
function commands.boss(key: string)
	local dataId = (EEnemiesIds :: any)[key]
	local entity = BossIntroService.Arrive(dataId, RoundCore.GetBossHealthScale(RoundCore.BOSS_EVERY, 1))
	if entity then RoundService.HoldForBoss(entity) end
	return entity ~= nil
end

function commands.clear()
	EnemiesService.ClearAll()
	return "cleared"
end

function commands.count()
	return EnemiesService.GetCount()
end

event.Event:Connect(function(line: string)
	local words = string.split(line, " ")
	local command = commands[words[1]]
	if not command then
		print("DRIVER unknown " .. line)
		return
	end
	local ok, result = pcall(command, table.unpack(words, 2))
	print("DRIVER " .. line .. " -> " .. tostring(ok) .. " " .. tostring(result))
end)

print("DRIVER ready")
