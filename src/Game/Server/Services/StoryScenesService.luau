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
--
-- A boss's two are told once a run (StoryScenesCore): past them it comes in its Intro and falls in its Death clip, in slow
-- motion. A giant of the great pool has an ending alone, and what his lava does in it is DeepService's Tide.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local CharacterService = require(script.Parent.CharacterService)
local CutsceneService = require(script.Parent.CutsceneService)
local EnemiesService = require(script.Parent.EnemiesService)
local MissionsService = require(script.Parent.MissionsService)
local PodService = require(script.Parent.PodService)
local RoundService = require(script.Parent.RoundService)
local TimeService = require(script.Parent.TimeService)
local arenaMap = require(script.Parent.Parent.Utils.arenaMap)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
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

local SCENES = EStoryScenes :: { [string]: number }

local Tune = table.freeze({
	-- Everybody standing is unhurt this long once an ending lets the match go: the crowd stands where it was, and they
	-- have been looking elsewhere.
	SHIELD_SECONDS = 3,
	-- Where the match has its boss fall after an ending, in its stage's frame: its Gold flies from there and its chests
	-- rise round it (ChestsCore's BOSS_RING, 15 studs). Before the Crystal T-Rex's skull, clear of the bones he leaves (they
	-- lie 20 studs each way of the stage's middle).
	RESTS = table.freeze({
		[EStoryScenes.BrokenEnding] = Vector3.new(-16, 0, 10),
		[EStoryScenes.CrystalDeath] = Vector3.new(-1.6, 0, 38),
		-- Both Queens fall over the ground the trader's stall and the squad's pods are about to take, which no chest may
		-- stand on: the nearest open floor with room for them on nearly every side.
		[EStoryScenes.QueenEnding] = Vector3.new(-16, 0, -30),
		[EStoryScenes.RedEnding] = Vector3.new(-16, 0, -30),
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
-- The bosses (data Ids) that have fallen in their ending in this run.
local hasFallen: { [number]: true } = {}
-- What follows the opening playing.
local afterOpening: (() -> ())? = nil
-- The boss brought for the console's entrance (Play), taken away as it ends.
local rehearsed: any? = nil

local function isOn(): boolean
	return SwitchesCore.IsSystemOn(ESystems.StoryScenes)
end

-- ============================== An ending ==============================

-- Whether a boss has been put down and its kill waits for its scene: the squad has won, however many of them stand.
function StoryScenesService.IsEnding(): boolean
	return ending ~= nil
end

-- Whether the kill going through now is that of boss `dataId` after its ending: its fall has been seen.
function StoryScenesService.HasPlayed(dataId: number): boolean
	local held = ending
	if not held or not held.IsOver or not EnemyWorld:contains(held.Entity) then return false end
	local data = EnemyWorld:get(held.Entity, Components.Data) :: TData.TEnemy?
	return data ~= nil and data.Id == dataId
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
	BossIntroService.PlayScene(held.Scene, held.InstanceId, held.Stage, PodCore.SKIP_FADE_SECONDS)
	-- After it: a scene it ended settles before this one is marked as playing.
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
	local scene = if data
		then StoryScenesCore.EndingOf(data.Boss, arenaMap.Placed(), hasFallen[data.Id] == true)
		else nil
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
	hasFallen[data.Id] = true
	task.defer(beginEnding, made)
	return true
end

-- ============================== An opening ==============================

-- The run's mission's, on every run of it, its boss beaten or not (the user, 2026-12-26): whoever has seen it holds to
-- skip it.
local function openingOf(): number?
	local name = MissionsService.ChosenName()
	if not name then return nil end
	for _, data in DataCore.Missions.Every do
		if data.Name == name then return data.OpeningScene end
	end

	return nil
end

-- Who `scene` leaves standing, in the world with its stage at `stage`.
local function standsOn(scene: number, stage: CFrame): { StoryScenesCore.TStand }?
	local stands = StoryScenesCore.Stands(scene)
	if not stands then return nil end
	local placed = table.create(#stands)
	for i, stand in stands do
		placed[i] = { At = stage:PointToWorldSpace(stand.At), Id = stand.Id }
	end

	return placed
end

-- Where the pods of a squad of `count` come down in `scene`, on its stage at `stage`: one a player, and the same whenever it
-- is asked for so many, so the squad is stood where it was shown to land. Nil for a scene that shows none, or no room for
-- so many.
local function podsOf(scene: number, stage: CFrame, count: number): { CFrame }?
	local own = StoryScenesCore.Pods(scene)
	if not own or count == 0 then return nil end
	if #own == 0 then return PodService.PlacesFor(count) end
	if count > #own then return nil end
	local frames = table.create(count)
	for i = 1, count do
		local frame = stage * own[i]
		local at = frame.Position
		frames[i] = frame + Vector3.yAxis * ((ArenaCore.GetFloorY(at.X, at.Z, at.Y + PodCore.RADIUS) or at.Y) - at.Y)
	end

	return frames
end

-- The middle of who a scene leaves standing: what the squad looks at as it lands.
local function middleOf(stands: { StoryScenesCore.TStand }): Vector3
	local sum = Vector3.zero
	for _, stand in stands do
		sum += stand.At
	end

	return sum / math.max(#stands, 1)
end

-- `scene` plays with no boss in it, the match held under it and for the moment a skip takes to go to black.
local function play(scene: number, stage: CFrame)
	-- In the order PodService.Arrive stands them at their pods after it.
	local riders = Players:GetPlayers()
	local frames = podsOf(scene, stage, #riders)
	local pods = if frames then PodService.Told(frames) else nil
	BossIntroService.PlayScene(scene, 0, stage, PodCore.SKIP_FADE_SECONDS, pods, riders)
end

-- What an opening leaves on the map, in the world: who it leaves standing, and where the squad's pods came down in it, a
-- frame a player, and what they look at (nil: they land as in any run, by the arrival's last beat).
export type TLeft = { Stands: { StoryScenesCore.TStand }?, Pods: { CFrame }?, LookAt: Vector3? }

-- An opening is on: the squad is not down yet.
function StoryScenesService.IsOpening(): boolean
	return afterOpening ~= nil
end

-- Plays the run's mission's opening, `onDone` once it is over (skipped too, never after Reset) with what it leaves. False
-- when there is none to play now: nothing is held and `onDone` is never called.
function StoryScenesService.Open(onDone: (left: TLeft) -> ()): boolean
	local scene = if isOn() then openingOf() else nil
	local stage = if scene then StoryScenesCore.StageOf(scene, RoundService.MapName) else nil
	if not scene or not stage then return false end

	-- What the mission stands on the map stands in its scene.
	MissionsService.Lay()
	play(scene, stage)
	afterOpening = function()
		local stands = standsOn(scene, stage)
		-- At the map's own places the arrival lands them on the same ones, and its last beat is wanted: a pod there stands
		-- behind its player, where their view would be given back inside it.
		local own = StoryScenesCore.Pods(scene)
		local isSeen = stands ~= nil and own ~= nil and #own > 0
		-- As many as are here now: somebody may have come or gone under it.
		local pods = if isSeen then podsOf(scene, stage, #Players:GetPlayers()) else nil
		onDone({ Stands = stands, Pods = pods, LookAt = if stands then middleOf(stands) else nil })
	end
	return true
end

-- ============================== The console, a run's end ==============================

-- Every scene's name the console can play (EStoryScenes; a giant's fall is on him alone), in its order.
function StoryScenesService.Names(): { string }
	local names = {}
	for name, id in SCENES do
		if not StoryScenesCore.GiantFall(id) then table.insert(names, name) end
	end
	table.sort(names, function(a, b)
		return SCENES[a] < SCENES[b]
	end)

	return names
end

-- The console's: scene `name` (in any case) plays now for everybody, by itself: the match is held and goes on as it
-- was, with no boss put down. An entrance is drawn on the boss's own body, so its boss is brought for it and taken away as
-- it ends. Returns why not, nil when it plays.
function StoryScenesService.Play(name: string): string?
	local scene: number? = nil
	for key, id in SCENES do
		if string.lower(key) == string.lower(name) then scene = id end
	end
	if not scene then return `No scene of that name. They are: {table.concat(StoryScenesService.Names(), ", ")}.` end
	if ending or CutsceneService.IsPlaying() then return "A scene is playing: wait for it to end." end
	if TimeCore.IsPaused then return "The match is stopped: let it go first." end
	if StoryScenesCore.GiantFall(scene) then return "A giant falls in his own fight alone: bring him, and kill him." end
	if not StoryScenesCore.PlaysOn(scene, arenaMap.Placed()) then
		return "That scene plays in the Spider Cave alone."
	end

	-- The boss it is about, for a map with no place of its own for it.
	-- An opening is of no boss's data: the room of any of them will do.
	local boss: TData.TEnemy? = nil
	for _, data in DataCore.Enemies.Every do
		local kit = data.Boss
		if not kit or not kit.EndingScene or kit.Giant then continue end
		if not boss or kit.EntranceScene == scene or kit.EndingScene == scene then boss = data end
	end
	if not boss then return "No boss has a scene yet." end
	local kit = boss.Boss
	if kit and kit.EntranceScene == scene then
		rehearsed = BossIntroService.Rehearse(boss.Id)
		return if rehearsed then nil else "Nobody is standing, so there is nowhere to play it."
	end
	local stage = BossIntroService.SceneStage(scene, boss)
	if not stage then return "Nobody is standing, so there is nowhere to play it." end

	play(scene, stage)
	return nil
end

-- The run is over (MatchService): the scene playing for it lets the match go, and nothing it was for happens.
function StoryScenesService.Reset()
	BossIntroService.Reset()
	table.clear(hasFallen)
	rehearsed = nil
	if not ending and not afterOpening then return end
	ending = nil
	afterOpening = nil
	CutsceneService.Drop()
end

-- ============================== Wiring ==============================

EnemiesService.HoldDeath = holdDeath

-- A boss that falls in no scene: the whole match drops into slow motion for it.
EnemiesService.OnEnemyDied:Connect(function(_, enemyData: TData.TEnemy)
	if enemyData.IsBoss and not ending then TimeService.SlowMotion() end
end)

CutsceneService.OnEnded:Connect(function()
	local held = ending
	if held and held.HasBegun and not held.IsOver then settleEnding(held) end
	local shown = rehearsed
	rehearsed = nil
	if shown and EnemyWorld:contains(shown) then EnemiesService.Remove(shown, true) end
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
