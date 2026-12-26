-- A run as the analytics hear of it (AnalyticsEventsService, Analytics.md): listens to the run's own signals and works
-- out from them the steps of its funnel, who was downed by what, and how each event and boss ended. MatchService says
-- when a run begins and ends for a player.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local jecs = require(ReplicatedStorage.Packages.jecs)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local CharacterService = require(script.Parent.CharacterService)
local EnemiesService = require(script.Parent.EnemiesService)
local EventsService = require(script.Parent.EventsService)
local RoundService = require(script.Parent.RoundService)
local unsavedRun = require(ServerScriptService.Server.Utils.unsavedRun)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local Tags = require(ReplicatedStorage.GlobalShared.ECS.Tags)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local BossesQuery = EnemyWorld:query(Components.Data):with(Tags.Boss):without(Tags.Ambush):cached()

local RunAnalyticsService = {}

-- A boss is looked for this often: nothing tells that one has come.
local BOSS_POLL_SECONDS = 1
-- Currencies go out as every wave this many apart is cleared (the bands they are told by end on them).
local FLUSH_WAVES = 5

-- Players in a run, and those of them down.
local inRun: { [Player]: true } = {}
local downed: { [Player]: true } = {}
-- The bosses up: what each is and the game clock it was first seen at.
type TBossUp = { Name: string, At: number }
local bosses: { [jecs.Entity<any>]: TBossUp } = {}
-- The event that came last in each player's run and whether it paid them, told once the next one comes or the run ends:
-- one runs at a time, and none says it ended without paying.
type TMet = { Name: string, Wave: number, IsCompleted: boolean }
local lastEvents: { [Player]: TMet } = {}
local lastEventName = ""
local hasRested = false
local bossAccumulator = 0

local function settleEvent(player: Player)
	local met = lastEvents[player]
	if not met then return end
	lastEvents[player] = nil
	AnalyticsEventsService.LogEvent(player, met.Name, met.IsCompleted, met.Wave)
end

-- The run begins for `player`, or they came into it under way (`isLate`), their profile open. The tutorial's is no run of
-- theirs: its own steps are TutorialService's to tell.
function RunAnalyticsService.Begin(player: Player, mapName: string, difficulty: string, isLate: boolean)
	if unsavedRun.IsOn then return end
	local profile = DatabaseService.Get(player)
	local weapons = {}
	if profile then
		for tier = 1, LoadoutCore.TIERS do
			local gun = LoadoutCore.EquippedOf(profile.Loadout.Equipped, tier)
			weapons[tier] = { Name = gun.Name, Level = LoadoutCore.LevelOf(profile.Loadout.Owned, gun) or 1 }
		end
	end

	inRun[player] = true
	downed[player] = nil
	lastEvents[player] = nil
	AnalyticsEventsService.StartRun(player, {
		MapName = mapName,
		Difficulty = difficulty,
		ClassName = AbilityService.GetClass(player).Name,
		PartySize = #Players:GetPlayers(),
		IsLate = isLate,
		Weapons = weapons,
	})
end

-- The run is over for `player` at wave `wave`, `seconds` in. A player already out of it is passed over, so whoever ends
-- the run for everybody names only how it ended for those still in it.
function RunAnalyticsService.End(
	player: Player,
	result: AnalyticsEventsService.TRunResult,
	wave: number,
	seconds: number
)
	if not inRun[player] then return end
	inRun[player] = nil
	settleEvent(player)
	for _, boss in bosses do
		local outcome = if result == "Wiped" then "Wiped" else "Left"
		AnalyticsEventsService.LogBoss(player, boss.Name, outcome, TimeCore.GameClock - boss.At)
	end
	AnalyticsEventsService.EndRun(player, result, wave, seconds)
end

-- `player` is gone from the server with the run going on.
function RunAnalyticsService.Leave(player: Player, isToLobby: boolean, wave: number, seconds: number)
	local result: AnalyticsEventsService.TRunResult = "LeftStanding"
	if isToLobby then
		result = "LeftToLobby"
	elseif downed[player] then
		result = "LeftDowned"
	end
	RunAnalyticsService.End(player, result, wave, seconds)
end

-- The run is over for everybody in it.
function RunAnalyticsService.EndAll(result: AnalyticsEventsService.TRunResult, wave: number, seconds: number)
	for player in inRun do
		RunAnalyticsService.End(player, result, wave, seconds)
	end
end

local function logStepForAll(step: string)
	for player in inRun do
		AnalyticsEventsService.LogRunStep(player, step)
	end
end

-- What downed a player: the enemy whose blow it was, or with none, the run's event that came last (a meteor, the
-- Boulder, the Hot Potato): only they hurt with no enemy's name on it.
local function causeOf(source: any): string
	if source ~= nil and EnemyWorld:contains(source) then
		local enemyData = EnemyWorld:get(source, Components.Data)
		if enemyData then return enemyData.Name end
	end
	if source ~= nil or lastEventName == "" then return "Unknown" end
	return lastEventName
end

local function seeBosses()
	for enemyEntity, enemyData: TData.TEnemy in BossesQuery do
		if bosses[enemyEntity] then continue end
		bosses[enemyEntity] = { Name = enemyData.Name, At = TimeCore.GameClock }
		logStepForAll("BossArrived")
	end
end

RunAnalyticsService.OnPlayerDisconnected = function(player: Player)
	-- After MatchService's own hook, which says how they left (Leave).
	task.defer(function()
		inRun[player] = nil
		downed[player] = nil
		lastEvents[player] = nil
	end)
end :: TPlayerEvents.OnPlayerDisconnected

RoundService.OnRoundStarted:Connect(function(round: number)
	AnalyticsEventsService.SetWave(round)
	for player in inRun do
		AnalyticsEventsService.LogOnboarding(player, "FirstWaveStarted")
	end
	if round <= 1 then
		hasRested = false
		lastEventName = ""
		AnalyticsEventsService.SetEvent(nil)
	elseif hasRested then
		hasRested = false
		logStepForAll("WentOn")
	end
end)

RoundService.OnRestStarted:Connect(function()
	hasRested = true
end)

RoundService.OnRoundCleared:Connect(function(round: number)
	for player in inRun do
		AnalyticsEventsService.LogWaveCleared(player, round)
	end
	if round % FLUSH_WAVES == 0 then AnalyticsEventsService.FlushRun(round) end
end)

EnemiesService.OnEnemyDied:Connect(function(_, _, killer: Player?)
	if killer and inRun[killer] then AnalyticsEventsService.LogKill(killer) end
end)

EnemiesService.OnEnemyRemoving:Connect(function(enemyEntity: jecs.Entity<any>, isKilled: boolean)
	local boss = bosses[enemyEntity]
	if not boss then return end
	bosses[enemyEntity] = nil
	if not isKilled then return end
	logStepForAll("BossBeaten")
	for player in inRun do
		AnalyticsEventsService.LogBoss(player, boss.Name, "Beaten", TimeCore.GameClock - boss.At)
	end
end)

EventsService.OnEventMet:Connect(function(player: Player, eventId: number)
	local event = DataCore.Events.ById[eventId]
	if not event then return end
	lastEventName = event.Name
	AnalyticsEventsService.SetEvent(event.Name)
	if not inRun[player] then return end
	settleEvent(player)
	lastEvents[player] = { Name = event.Name, Wave = math.max(RoundService.Round, 1), IsCompleted = false }
end)

EventsService.OnEventCompleted:Connect(function(player: Player)
	local met = lastEvents[player]
	if met then met.IsCompleted = true end
end)

CharacterService.OnCharacterReady:Connect(function(_, player: Player)
	if downed[player] then AnalyticsEventsService.LogBackUp(player) end
	downed[player] = nil
end)

CharacterService.OnCharacterDied:Connect(function(_, player: Player?, source: any)
	if not player or not inRun[player] or downed[player] then return end
	downed[player] = true
	AnalyticsEventsService.LogDeath(player, causeOf(source), AbilityService.GetClass(player).Name)
end)

RunService.Heartbeat:Connect(function(dt: number)
	if next(inRun) == nil then return end
	bossAccumulator += dt
	if bossAccumulator < BOSS_POLL_SECONDS then return end
	bossAccumulator = 0
	seeBosses()
end)

return Ignis.Register(RunAnalyticsService)
