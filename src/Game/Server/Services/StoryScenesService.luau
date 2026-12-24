-- The missions' story scenes (PlanMissions.md, "The scenes") on the server: which plays, when, and what waits for it. The
-- match is held under each as under any scene (CutsceneService), and the squad's hold skips it.
--
--   An opening   as the squad lands (Open, for MatchService): while anybody here has not beaten that mission's boss. The
--                pods' arrival follows, its last beat alone.
--   An entrance  is the boss's own arrival's: BossIntroService.Arrive.
--   An ending    before its boss's death: the blow that puts it down is held (EnemiesService.HoldDeath), the scene plays,
--                and only then does the same kill go through. So what hangs on a boss falling (its Gold, Gems, chests,
--                pieces and achievements, the rest, the mission's end, everybody down back up) happens once, after the
--                scene, and nothing has to know of it. Until then the squad is not wiped (IsEnding), and whatever ends
--                the scene, run out, skipped or cut short, deals the kill.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnemiesService = require(script.Parent.EnemiesService)
local MissionsService = require(script.Parent.MissionsService)
local RoundService = require(script.Parent.RoundService)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local EnemyWorld = require(ReplicatedStorage.GlobalShared.ECS.Worlds.EnemyWorld)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local getPlayerFromCharacterEntity =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getPlayerFromCharacterEntity)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TData = require(ReplicatedStorage.Types.TData)

local Tune = table.freeze({
	-- Everybody standing is unhurt this long once an ending lets the match go: the crowd stands where it was, and they
	-- have been looking elsewhere.
	SHIELD_SECONDS = 3,
	-- Where an ending leaves its boss, in its stage's frame: its chests rise round it and its Gold flies from it.
	RESTS = table.freeze({
		[EStoryScenes.BrokenEnding] = Vector3.new(-16, 0, 10),
		[EStoryScenes.CrystalDeath] = Vector3.new(-1.6, 0, 8.9),
	}) :: { [number]: Vector3 },
})

type TEnding = {
	Scene: number,
	Stage: CFrame,
	Entity: any,
	InstanceId: number,
	-- The held blow: whose, whether a player's (its kill pays only through one), and how hard.
	Inflictor: any?,
	IsPlayers: boolean,
	Damage: number,
	-- Its scene holds the match; and the kill is going through now.
	HasBegun: boolean,
	IsOver: boolean,
}

local StoryScenesService = {}

local ending: TEnding? = nil
-- What follows the opening playing.
local afterOpening: (() -> ())? = nil

local function isOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.StoryScenes)
end

-- Holds the match for `scene`, with the moment a skip takes to go to black.
local function hold(scene: number)
	CutsceneService.Play(StoryScenesCore.Seconds(scene), PodCore.SKIP_FADE_SECONDS)
end

-- ============================== An ending ==============================

-- Whether a boss has been put down and its kill waits for its scene: the squad has won, however many of them stand.
function StoryScenesService.IsEnding(): boolean
	return ending ~= nil
end

-- Who the held kill is credited to: whoever dealt it, or if they left meanwhile whoever here hurt the boss most, since a
-- kill of nobody's pays nobody anything.
local function killerOf(held: TEnding): any?
	local inflictor = held.Inflictor
	if not held.IsPlayers then return if inflictor and World:contains(inflictor) then inflictor else nil end
	if inflictor and World:contains(inflictor) and getPlayerFromCharacterEntity(inflictor) then return inflictor end

	local damage = EnemiesService.BossDamage()
	local best, bestDamage = nil, -1
	for _, player in Players:GetPlayers() do
		local entity = getCharacterEntityFromPlayer(player)
		local dealt = damage[player] or 0
		if entity and dealt > bestDamage then
			best, bestDamage = entity, dealt
		end
	end

	return best
end

-- The scene is over, however it ended: the kill goes through.
local function settleEnding(held: TEnding)
	held.IsOver = true
	if EnemyWorld:contains(held.Entity) then
		CharacterService.ShieldAll(Tune.SHIELD_SECONDS)
		EnemiesService.Kill(killerOf(held), held.Entity, held.Damage)
	end
	if ending == held then ending = nil end
end

local function beginEnding(held: TEnding)
	-- Reset, or taken out in the same frame.
	if ending ~= held then return end
	if not EnemyWorld:contains(held.Entity) then
		ending = nil
		return
	end

	-- Whoever it was finishing is let go, and its own warnings with them.
	BossService.LetGo(held.Entity)
	local rest = held.Stage:PointToWorldSpace(Tune.RESTS[held.Scene] or Vector3.zero) :: any
	EnemyWorld:set(held.Entity, Components.Position, rest)
	EnemiesCore.EnemiesSpatialHash:Update(held.Entity, rest)
	BossIntroService.SendScene(held.Scene, held.InstanceId, held.Stage)
	hold(held.Scene)
	-- After Play: a scene it ended settles before this one is marked as playing.
	held.HasBegun = true
end

-- EnemiesService.HoldDeath. Its scene starts once the volley it fell in is through (deferred), and it is untouchable from
-- here on. Not with the match stopped: another scene has the screen, or the console holds it.
local function holdDeath(entity: any, inflictor: any?, damage: number): boolean
	local held = ending
	if held then return held.Entity == entity and not held.IsOver end
	if TimeCore.IsPaused or RoundService.State == RoundService.ERoundState.Idle or not isOn() then return false end
	local data = EnemyWorld:get(entity, Components.Data) :: TData.TEnemy?
	local instanceId = EnemyWorld:get(entity, Components.InstanceId)
	local scene = if data and data.Boss then data.Boss.EndingScene else nil
	if not data or not instanceId or not scene then return false end
	local stage = BossIntroService.SceneStage(scene, data)
	if not stage then return false end

	EnemyWorld:set(entity, Components.CurrentHealth, 1)
	EnemyWorld:set(entity, Components.Immunity, math.huge)
	local made: TEnding = {
		Scene = scene,
		Stage = stage,
		Entity = entity,
		InstanceId = instanceId,
		Inflictor = inflictor,
		IsPlayers = inflictor ~= nil and World:contains(inflictor) and getPlayerFromCharacterEntity(inflictor) ~= nil,
		Damage = damage,
		HasBegun = false,
		IsOver = false,
	}
	ending = made
	task.defer(beginEnding, made)
	return true
end

-- ============================== An opening ==============================

-- Whether `player` has put down the boss of mission `name`, on any difficulty.
local function hasBeaten(player: Player, name: string): boolean
	local profile = DatabaseService.Get(player)
	local best = if profile then profile.DifficultyBest else nil
	if not best then return false end
	for _, difficulty in MapsCore.DIFFICULTIES do
		if (best[MapsCore.DifficultyKey(name, difficulty)] or 0) >= MapsCore.BossBest(1) then return true end
	end

	return false
end

local function openingOf(): number?
	local name = MissionsService.ChosenName()
	if not name then return nil end
	local scene: number? = nil
	for _, data in DataCore.Missions.Every do
		if data.Name == name then scene = data.OpeningScene end
	end
	if not scene then return nil end
	for _, player in Players:GetPlayers() do
		if not hasBeaten(player, name) then return scene end
	end

	return nil
end

-- Plays the run's mission's opening, `onDone` once it is over (skipped too, never after Reset). False when there is none
-- to play now: nothing is held and `onDone` is never called.
function StoryScenesService.Open(onDone: () -> ()): boolean
	local scene = if isOn() then openingOf() else nil
	local stage = if scene then StoryScenesCore.StageOf(scene, RoundService.MapName) else nil
	if not scene or not stage then return false end

	BossIntroService.SendScene(scene, 0, stage)
	hold(scene)
	afterOpening = onDone
	return true
end

-- ============================== The console, a run's end ==============================

-- Every scene's name (EStoryScenes), in its order.
function StoryScenesService.Names(): { string }
	local names = {}
	for name in EStoryScenes do
		table.insert(names, name)
	end
	table.sort(names, function(a, b)
		return EStoryScenes[a] < EStoryScenes[b]
	end)

	return names
end

-- The console's: scene `name` (in any case) plays now for everybody, by itself: the match is held and goes on as it
-- was, with no boss brought or put down. Returns why not, nil when it plays.
function StoryScenesService.Play(name: string): string?
	local scene: number? = nil
	for key, id in EStoryScenes do
		if string.lower(key) == string.lower(name) then scene = id end
	end
	if not scene then return `No scene of that name. They are: {table.concat(StoryScenesService.Names(), ", ")}.` end
	if ending or CutsceneService.IsPlaying() then return "A scene is playing: wait for it to end." end
	if TimeCore.IsPaused then return "The match is stopped: let it go first." end

	-- The boss it is about, for a map with no place of its own for it.
	local boss: TData.TEnemy? = nil
	for _, data in DataCore.Enemies.Every do
		local kit = data.Boss
		if not kit then continue end
		if kit.EntranceScene == scene or kit.EndingScene == scene then boss = data end
	end
	-- An opening is of no boss's data: any boss's room will do for its stage.
	for _, data in if boss then {} else DataCore.Enemies.Every do
		if data.Boss and data.Boss.EndingScene then boss = data end
	end
	if not boss then return "No boss has a scene yet." end
	local stage = BossIntroService.SceneStage(scene, boss)
	if not stage then return "Nobody is standing, so there is nowhere to play it." end

	BossIntroService.SendScene(scene, 0, stage)
	hold(scene)
	return nil
end

-- The run is over (MatchService): the scene playing for it lets the match go, and nothing it was for happens.
function StoryScenesService.Reset()
	if not ending and not afterOpening then return end
	ending = nil
	afterOpening = nil
	CutsceneService.Drop()
end

-- ============================== Wiring ==============================

EnemiesService.HoldDeath = holdDeath

CutsceneService.OnEnded:Connect(function()
	local held = ending
	if held and held.HasBegun and not held.IsOver then settleEnding(held) end
	local follow = afterOpening
	if not follow then return end
	afterOpening = nil
	follow()
end)

-- The clocks started over under an ending with nobody telling (TimeCore.Reset lets a scene go with no end): the kill still
-- goes through, or its boss would stand for ever.
RunService.Heartbeat:Connect(function()
	local held = ending
	if held and held.HasBegun and not held.IsOver and not CutsceneService.IsPlaying() then settleEnding(held) end
end)

return Ignis.Register(StoryScenesService)
