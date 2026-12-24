-- The match's cases (GlobalClient/Bench), most of them off the game's own lists through the console's words: the crowd
-- at its sizes and the hit flash on 740 bodies (FlashCrowd), real waves, every enemy, gun, ability, look and trick, the
-- debuffs, every event with its card, mission, story scene and boss move, the map's places and crystals, the pods, the stall, every potion drunk, the weapon pad, a run's pickups, cards and
-- reveals, the whole tutorial scene by scene, the squad's fall and its way home.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GlobalBench = Players.LocalPlayer.PlayerScripts.GlobalClient.Bench
local Common = require(GlobalBench.Common)
local FlashCrowd = require(script.Parent.FlashCrowd)
local Kit = require(GlobalBench.Kit)
local Types = require(GlobalBench.Types)
local CutsceneController = require(script.Parent.Parent.Controllers.CutsceneController)
local DownedController = require(script.Parent.Parent.Controllers.DownedController)
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local EventsController = require(script.Parent.Parent.Controllers.EventsController)
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local MissionsController = require(script.Parent.Parent.Controllers.MissionsController)
local PodController = require(script.Parent.Parent.Controllers.PodController)
local StallController = require(script.Parent.Parent.Controllers.StallController)
local Drink = require(script.Parent.Parent.Controllers.StallController.Drink)
local Goods = require(script.Parent.Parent.Controllers.StallController.Goods)
local StationController = require(script.Parent.Parent.Controllers.StationController)
local TutorialController = require(script.Parent.Parent.Controllers.TutorialController)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local TData = require(ReplicatedStorage.Types.TData)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)

local Cases = {}

local Tune = table.freeze({
	-- The crowd a gun, an ability and a trick are measured in.
	CROWD = 90,
	-- The last is the most there can be (EnemiesCore.MAX_ALIVE).
	CROWDS = table.freeze({ 60, 120, 255, 740 }),
	-- Waves fought as they come: an early one, one at a boss's and a late one.
	WAVES = table.freeze({ 5, 20, 45 }),
	WAVE_SECONDS = 25,
	TYPE_COUNT = 30,
	-- One with no MostAlive but this much health is a big body: as many as the T-Rex's guard.
	BIG_HEALTH = 500,
	BIG_COUNT = 4,
	FIGHT_SECONDS = 5,
	-- One with a move of its own (TEnemy.IsCreature) is given the time to make it.
	CREATURE_SECONDS = 10,
	-- What a boss's story scene is given past its own length: its wait for a client that has not got it all yet, and its
	-- armor's breaking (one piece at a time).
	SCENE_ROOM = StoryScenesCore.READY_SECONDS + 3,
	-- A map with a sky is walked at places this far off the spawn too, a floor looked for so far over and under it.
	PLACE_AWAY = 90,
	PLACE_UP = 60,
	PLACE_DOWN = 120,
	RUN_WAIT_SECONDS = 60,
	-- A boss's way in with its scene, and one move of its fight.
	INTRO_SECONDS = 10,
	MOVE_SECONDS = 6,
	-- The wave a run is on as it is measured: every type can come.
	GOLD = 100000,
	-- A run over from its start: the pods' arrival, at most.
	ARRIVAL_SECONDS = 40,
	-- The tutorial: how long its first scene may take to come, and how long before its end the bench calls it off (its
	-- end sends the player to the lobby).
	TUTORIAL_WAIT = 45,
	TUTORIAL_LEAVE = 3,
	-- The relics worn all at once: each flies in first.
	RELICS_WAIT = 6,
	-- A potion's bottle stands this far before its drinker, and they this far off the table it is taken from.
	BOTTLE_AWAY = 4,
	TABLE_AWAY = 4,
	PAY_SECONDS = 4,
	-- What an event's card counts up.
	CARD_GOLD = 5000,
	CARD_GEMS = 25,
})

-- The guns' crowd stays up from one case to the next: only what fell is sent again.
local isReady = false
local SELF = `@{Players.LocalPlayer.Name}`
local home: CFrame? = nil

-- Nobody dies in what is measured: asked again before every case (started from the admin panel, its own guard ends as it
-- closes), and a body that went down meanwhile stood up again.
local function guard()
	Kit.Command(`god {SELF} on`)
	if DownedController.IsDown then Kit.Command(`revive {SELF}`) end
end

-- The run on, nobody able to die in it, no wave pouring over what is measured.
local function readyRun(): string?
	if isReady then return nil end
	local from = os.clock()
	while not MatchController.IsRunning or MatchController.Round == 0 do
		if os.clock() - from > Tune.RUN_WAIT_SECONDS then return "no run on" end
		task.wait(0.5)
	end
	-- Before the wait: a run already going is a crowd on them meanwhile.
	guard()
	-- `pause spawns` turns it over: from a known state, the run may have been paused by the bench already.
	Kit.Command("pause reset")
	Kit.Command("pause spawns")
	-- Down from the pod.
	task.wait(12)
	while PodController.IsPlaying() and os.clock() - from < Tune.RUN_WAIT_SECONDS do
		task.wait(0.5)
	end
	Kit.Command("enemy clear")
	Kit.Command(`gold {Tune.GOLD}`)
	local root = Kit.Root()
	home = if root then root.CFrame else nil
	isReady = true
	return nil
end

-- The run started over: whatever comes next waits for it to be on again (readyRun).
local function startOver(words: string)
	isReady = false
	Kit.Command(words)
end

local function goHome()
	if home then Kit.Stand(home) end
end

local function emptied(): string?
	local why = readyRun()
	if why then return why end
	guard()
	Kit.Command("enemy clear")
	goHome()
	task.wait(1)
	return nil
end

-- At least `count` bodies round the player, sent again as they fall.
local function crowded(count: number): string?
	local why = readyRun()
	if why then return why end
	guard()
	goHome()
	local missing = count - EnemiesController.Count
	if missing > count * 0.2 then
		Kit.Command(`horde {missing}`)
		task.wait(3 + missing * 0.03)
	end
	return nil
end

local function atCrowd(): string?
	return crowded(Tune.CROWD)
end

local function add(
	cases: { Types.TCase },
	name: string,
	before: () -> string?,
	phases: { Types.TPhase },
	after: (() -> ())?
)
	table.insert(cases, { Name = name, Before = before, Phases = phases, After = after })
end

local function command(text: string): () -> ()
	return function()
		task.spawn(Kit.Command, text)
	end
end

local function addCrowds(cases: { Types.TCase })
	add(
		cases,
		"idle/stand",
		emptied,
		{ { Name = "stand", Seconds = 3 }, { Name = "look round", Seconds = 4, Each = Kit.Spin(0.25) } }
	)
	cases[#cases].IsBase = true
	for _, count in Tune.CROWDS do
		add(cases, `crowd/{count}`, emptied, {
			{ Name = "arrive", Seconds = 2 + count * 0.02, Run = command(`horde {count}`) },
			{ Name = "close in", Seconds = 8 },
			{ Name = "stand", Seconds = 4 },
			{
				Name = "run",
				Seconds = 4,
				Run = function()
					Kit.Walk(true)
				end,
			},
			{
				Name = "fire",
				Seconds = 4,
				Run = function()
					Kit.Trigger(true)
				end,
			},
			{
				Name = "nuke",
				Seconds = 4,
				Run = function()
					Kit.Trigger(false)
					Kit.Walk(false)
					task.spawn(Kit.Command, "nuke")
				end,
			},
		}, function()
			Kit.Trigger(false)
			Kit.Walk(false)
		end)
	end
end

-- Runs and fires at once, as a player does.
local function fight()
	Kit.Trigger(true)
	Kit.Walk(true)
end

local function rest()
	Kit.Trigger(false)
	Kit.Walk(false)
end

-- A wave as the run brings it (its pace, its mix, its surges, what comes in it), run and shot through; and the same
-- crowd seen in first person.
local function addWaves(cases: { Types.TCase })
	for _, wave in Tune.WAVES do
		add(cases, `wave/{wave}`, function()
			local why = emptied()
			if why then return why end
			Kit.Command("pause reset")
			Kit.Command(`wave {wave}`)
			return nil
		end, {
			{ Name = "open", Seconds = 4, Run = command("nextwave") },
			{ Name = "fight", Seconds = Tune.WAVE_SECONDS, Run = fight },
		}, function()
			rest()
			Kit.Command("pause spawns")
			Kit.Command("enemy clear")
			Kit.Command("event clear")
			Kit.Command("pod clear")
		end)
	end
	add(cases, "crowd/first person", function()
		local why = atCrowd()
		if why then return why end
		Kit.Command("camera first")
		task.wait(1)
		return nil
	end, {
		{ Name = "stand", Seconds = 3 },
		{ Name = "fight", Seconds = 5, Run = fight },
	}, function()
		rest()
		Kit.Command("camera third")
	end)
	for _, word in Kit.Words(CommandTypes.debuffName) do
		add(cases, `debuff/{word}`, atCrowd, {
			{ Name = "lay", Seconds = 5, Run = command(`debuff {word}`) },
		})
	end
end

-- The hit flash with more bodies than Highlights (FlashCrowd): the game's way at 255, the near bodies' rigs swapped,
-- and a pool re-aimed at bodies that are each their own cluster (performance/crowd-740-2026-12-18).
local function addFlashCrowds(cases: { Types.TCase })
	local crowds = {
		{
			Kind = "own",
			Count = 255,
			Work = { { Name = "hit3", Hits = 3, Swaps = 0 }, { Name = "hit30", Hits = 30, Swaps = 0 } },
		},
		{
			Kind = "swap",
			Count = 740,
			Work = {
				{ Name = "swap0.5 hit30", Hits = 30, Swaps = 0.5 },
				{ Name = "swap5 hit30", Hits = 30, Swaps = 5 },
			},
		},
		{
			-- The same with every body's mesh at RenderFidelity Performance: what 740 costs is the triangles.
			Kind = "swap",
			Count = 740,
			Model = "Mummy4Perf",
			Work = {
				{ Name = "swap0.5 hit30", Hits = 30, Swaps = 0.5 },
				{ Name = "swap5 hit30", Hits = 30, Swaps = 5 },
			},
		},
		-- A whole family each, in the shares its waves draw it (SpawnWeight): the mummies' and the Spider Queen's cave's.
		{
			Kind = "swap",
			Count = 740,
			Model = "Mummy,Mummy2,MummyCat,Mummy3,Mummy4,MummyGuard,Mummy5,MummyCat,Mummy,MummyCroc,Mummy2,MummyUshabti,Mummy3,MummyCat,Mummy4,MummyPriest,Mummy5,MummyUshabti,MummyCroc,MummyCat,MummyGuard,Pterodactyl,MummyEmbalmer",
			Name = "tomb",
			Work = { { Name = "swap5 hit30", Hits = 30, Swaps = 5 } },
		},
		{
			Kind = "swap",
			Count = 740,
			Model = "MinerBone,MinerSilk,SkullCrawler,MinerChitin,MinerRider,CartCrab,MinerNest,SkullCrawler,MinerBone,BurstTick,MinerSilk,BentMiner,MinerChitin,SkullCrawler,MinerRider,CrystalEye,MinerNest,BurstTick,CartCrab,SkullCrawler,BentMiner,RockWorm,WebSpinner",
			Name = "cave",
			Work = { { Name = "swap5 hit30", Hits = 30, Swaps = 5 } },
		},
		{
			Kind = "pool",
			Count = 740,
			Work = { { Name = "hit3", Hits = 3, Swaps = 0 }, { Name = "hit30", Hits = 30, Swaps = 0 } },
		},
	}
	for _, crowd in crowds do
		local phases: { Types.TPhase } = { { Name = "rest", Seconds = 6 } }
		for _, work in crowd.Work do
			table.insert(phases, { Name = work.Name, Seconds = 6, Each = FlashCrowd.Work(work.Hits, work.Swaps) })
		end
		table.insert(phases, { Name = "rest again", Seconds = 6, Each = FlashCrowd.Work(0, 0) })
		local suffix = if crowd.Name then ` {crowd.Name}` elseif crowd.Model then " perf" else ""
		add(cases, `flash/{crowd.Kind} {crowd.Count}{suffix}`, function()
			local why = emptied()
			if why then return why end
			local root = Kit.Root()
			if not root then return "no body" end
			print(
				`[flash] {FlashCrowd.Build(crowd.Kind, crowd.Count, root.Position - Vector3.new(0, 3, 0), crowd.Model)}`
			)
			task.wait(2)
			return nil
		end, phases, FlashCrowd.Destroy)
	end
end

-- How many of `enemy` stand together: no more than a wave ever leaves alive of it.
local function countOf(enemy: TData.TEnemy): number
	if enemy.MostAlive then return enemy.MostAlive end
	return if enemy.BaseMaxHealth >= Tune.BIG_HEALTH then Tune.BIG_COUNT else Tune.TYPE_COUNT
end

local function addEnemies(cases: { Types.TCase })
	for key, id in EEnemiesIds :: { [string]: number } do
		local enemy = DataCore.Enemies.ById[id]
		if not enemy or not enemy.Enabled or enemy.IsBoss or enemy.IsProp or enemy.Treasure then continue end
		-- Another map's family: measured there.
		if enemy.Maps and not table.find(enemy.Maps, MatchController.MapName) then continue end
		add(cases, `enemy/{key}`, emptied, {
			{ Name = "arrive", Seconds = 2, Run = command(`enemy spawn {string.lower(key)} {countOf(enemy)}`) },
			{ Name = "fight", Seconds = if enemy.IsCreature then Tune.CREATURE_SECONDS else Tune.FIGHT_SECONDS },
			{ Name = "die", Seconds = 2.5, Run = command("nuke") },
		})
	end
end

-- The bosses this map can bring: its own, its missions' and the tutorial's.
local function bossesHere(): { [number]: boolean }
	local mapName = MatchController.MapName
	local ids: { [number]: boolean } = {}
	local map = MapsCore.MAPS[mapName]
	for _, id in if map then map.Bosses else {} do
		ids[id] = true
	end
	for _, mission in DataCore.Missions.Every do
		if mission.MapName ~= mapName then continue end
		for _, id in mission.Bosses or {} do
			ids[id] = true
		end
	end
	if mapName == MapsCore.TUTORIAL then ids[EEnemiesIds.TRex] = true end
	return ids
end

-- How long story scene `sceneId` plays, with room; `least` without one.
local function sceneSeconds(sceneId: number?, least: number): number
	return if sceneId then math.max(StoryScenesCore.Seconds(sceneId) + Tune.SCENE_ROOM, least) else least
end

local function addBosses(cases: { Types.TCase })
	local here = bossesHere()
	for key, id in EEnemiesIds :: { [string]: number } do
		local boss = DataCore.Enemies.ById[id]
		if not boss or not boss.Enabled or not boss.IsBoss or not here[id] then continue end
		local kit = boss.Boss
		local phases: { Types.TPhase } = {
			{
				Name = "intro",
				Seconds = sceneSeconds(
					StoryScenesCore.EntranceOf(kit, MatchController.MapName, false),
					Tune.INTRO_SECONDS
				),
				Run = command(`boss {string.lower(key)}`),
			},
		}
		local seen: { [string]: true } = {}
		for _, attack in boss.Attacks do
			local move = string.lower(attack.AnimationName or attack.Kind)
			if seen[move] then continue end
			seen[move] = true
			table.insert(phases, { Name = move, Seconds = Tune.MOVE_SECONDS, Run = command(`bossmove {move}`) })
		end
		table.insert(phases, { Name = "execution", Seconds = 2.5, Run = command("execute") })
		table.insert(phases, {
			Name = "escape",
			Seconds = 4,
			Run = function()
				task.spawn(guard)
			end,
		})
		table.insert(phases, {
			Name = "die",
			Seconds = sceneSeconds(StoryScenesCore.EndingOf(kit, MatchController.MapName, false), 8),
			Run = command("nuke"),
		})
		add(cases, `boss/{key}`, emptied, phases, guard)
	end
end

local function addEvents(cases: { Types.TCase })
	for _, word in Kit.Words(CommandTypes.eventKind) do
		if word == "clear" then continue end
		add(cases, `event/{word}`, function()
			local why = emptied()
			Kit.Command("event clear")
			Kit.Command("pod clear")
			task.wait(1)
			return why
		end, {
			{ Name = "come", Seconds = 5, Run = command(`event {word}`) },
			{ Name = "on", Seconds = 14 },
			{
				Name = "fire",
				Seconds = 5,
				Run = function()
					Kit.Trigger(true)
				end,
			},
			{
				Name = "end",
				Seconds = 5,
				Run = function()
					Kit.Trigger(false)
					task.spawn(Kit.Command, "event clear")
				end,
			},
		}, function()
			Kit.Trigger(false)
		end)
	end
end

-- How each event ended, on its card (HudController/EventCard), and one that got away: the card alone, with no event on,
-- as its controller tells the HUD.
local CARDS: { { Name: string, Show: () -> () } } = {
	{
		Name = "gold enemy",
		Show = function()
			local gold = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
			EventsController.Treasure.OnEnded:Fire(gold, EventsController.Treasure.EOutcome.Killed, Tune.CARD_GOLD)
		end,
	},
	{
		Name = "gold enemy got away",
		Show = function()
			local gold = DataCore.Enemies.ById[EEnemiesIds.GoldZombie]
			EventsController.Treasure.OnEnded:Fire(gold, EventsController.Treasure.EOutcome.DugOut, 0)
		end,
	},
	{
		Name = "totem",
		Show = function()
			EventsController.Totem.OnEnded:Fire(EventsController.Totem.EOutcome.Broken, Tune.CARD_GOLD)
		end,
	},
	{
		Name = "hunt",
		Show = function()
			EventsController.Hunt.OnEnded:Fire(EventsController.Hunt.EOutcome.AllFound, Tune.CARD_GOLD, Tune.CARD_GEMS)
		end,
	},
	{
		Name = "meteor",
		Show = function()
			EventsController.Meteor.OnEnded:Fire(EventsController.Meteor.EOutcome.Done, Tune.CARD_GOLD, Tune.CARD_GEMS)
		end,
	},
	{
		Name = "drill",
		Show = function()
			EventsController.Drill.OnEnded:Fire(EventsController.Drill.EOutcome.Done, Tune.CARD_GOLD, Tune.CARD_GEMS)
		end,
	},
	{
		Name = "boulder",
		Show = function()
			EventsController.Boulder.OnEnded:Fire(
				EventsController.Boulder.EOutcome.Burst,
				Tune.CARD_GOLD,
				Tune.CARD_GEMS
			)
		end,
	},
	{
		Name = "crusher",
		Show = function()
			EventsController.Crusher.OnEnded:Fire(
				EventsController.Crusher.EOutcome.Done,
				Tune.CARD_GOLD,
				Tune.CARD_GEMS
			)
		end,
	},
}

local function addCards(cases: { Types.TCase })
	for _, card in CARDS do
		add(cases, `card/{card.Name}`, function()
			local why = emptied()
			Kit.Command("event clear")
			task.wait(1)
			return why
		end, { { Name = "show", Seconds = 6, Run = card.Show } })
	end
end

-- What a mission's stage is put through beside its coming and its end, by its console word.
local MISSION_STEPS: { [string]: { Types.TPhase } } = {
	drill = {
		{ Name = "fuelled", Seconds = 4, Run = command("mission fuel") },
		{ Name = "breaks down", Seconds = 6, Run = command("mission down") },
	},
	-- The first ambush is its stage; two more, then the three pieces broken off him as the boss.
	trex = {
		{ Name = "piece cracked", Seconds = 4, Run = command("mission crack") },
		{ Name = "second ambush", Seconds = 10, Run = command("mission next") },
		{ Name = "second piece cracked", Seconds = 4, Run = command("mission crack") },
		{ Name = "third ambush", Seconds = 10, Run = command("mission next") },
		{ Name = "third piece cracked", Seconds = 4, Run = command("mission crack") },
		{
			Name = "comes as the boss",
			Seconds = sceneSeconds(EStoryScenes.CrystalEntrance, Tune.INTRO_SECONDS),
			Run = command("boss crystaltrex"),
		},
		{ Name = "armor breaks", Seconds = 4, Run = command("mission crack") },
		{ Name = "armor breaks again", Seconds = 4, Run = command("mission crack") },
		{ Name = "the last of it breaks", Seconds = 4, Run = command("mission crack") },
	},
}

-- The missions made for this map, the ones not switched on yet too. A stage comes only into a wave being fought: one is opened, with nothing pouring.
local function addMissions(cases: { Types.TCase })
	local stages = 0
	MissionsController.OnStageStarted:Connect(function()
		stages += 1
	end)
	for _, mission in DataCore.Missions.Every do
		local word = string.lower(mission.Name)
		if mission.MapName ~= MatchController.MapName then continue end
		if not table.find(Kit.Words(CommandTypes.missionWord), word) then continue end
		local phases: { Types.TPhase } = {
			{ Name = "begin", Seconds = 10, Run = command(`mission {word}`) },
			{ Name = "stage", Seconds = 12 },
		}
		for _, step in MISSION_STEPS[word] or {} do
			table.insert(phases, step)
		end
		if word ~= "trex" then table.insert(phases, { Name = "done", Seconds = 5, Run = command("mission next") }) end
		add(
			cases,
			`mission/{word}`,
			function()
				local why = emptied()
				if why then return why end
				stages = 0
				Kit.Command("event clear")
				Kit.Command("pod clear")
				Kit.Command("nextwave")
				task.wait(1)
				return nil
			end,
			phases,
			function()
				Kit.Command("mission clear")
				Kit.Command("enemy clear")
			end
		)
		-- One whose stage never came measured an empty map: the report says so.
		cases[#cases].IsUp = function(): boolean
			return stages > 0
		end
		cases[#cases].Note = function()
			return { StagesCame = stages }
		end
	end
end

-- The story's scenes, each on its own, on the map they are staged on.
local function addStory(cases: { Types.TCase })
	for name, id in EStoryScenes :: { [string]: number } do
		if not StoryScenesCore.StageOf(id, MatchController.MapName) then continue end
		local hasPlayed = false
		add(cases, `story/{name}`, function()
			hasPlayed = false
			return emptied()
		end, {
			{
				Name = "scene",
				Seconds = sceneSeconds(id, 0),
				Run = command(`mission scene {string.lower(name)}`),
				Each = function()
					if CutsceneController.IsPlaying() then hasPlayed = true end
				end,
			},
		})
		cases[#cases].IsUp = function(): boolean
			return hasPlayed
		end
	end
end

-- Where the map is looked at and walked: the places it keeps for what comes down to it, one of each kind and every one of
-- the upgrade pod's (all over it), and with a sky, floors round the spawn.
local function placesOf(arena: Instance): { { Name: string, At: Vector3 } }
	local list = {}
	local folder = arena:FindFirstChild("Places")
	for _, place in if folder then folder:GetChildren() else {} do
		if not place:IsA("PVInstance") then continue end
		if string.match(place.Name, "^Pod") and place.Name ~= "Pod1_1" then continue end
		table.insert(list, { Name = string.lower(place.Name), At = place:GetPivot().Position })
	end
	table.sort(list, function(a, b)
		return a.Name < b.Name
	end)
	local root = Kit.Root()
	if arena:FindFirstChild("Bores") or not root then return list end
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = { arena }
	for name, way in { east = Vector3.xAxis, west = -Vector3.xAxis, south = Vector3.zAxis, north = -Vector3.zAxis } do
		local over = root.Position + way * Tune.PLACE_AWAY + Vector3.new(0, Tune.PLACE_UP, 0)
		local hit = Workspace:Raycast(over, Vector3.new(0, -Tune.PLACE_UP - Tune.PLACE_DOWN, 0), params)
		if hit then table.insert(list, { Name = name, At = hit.Position }) end
	end
	return list
end

local function addPlaces(cases: { Types.TCase })
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end
	for _, place in placesOf(arena) do
		add(cases, `place/{place.Name}`, function()
			local why = emptied()
			if why then return why end
			Kit.Stand(CFrame.new(place.At + Vector3.new(0, 4, 0)))
			task.wait(1)
			return nil
		end, {
			{ Name = "look round", Seconds = 4, Each = Kit.Spin(0.25) },
			{
				Name = "walk",
				Seconds = 3,
				Run = function()
					Kit.Walk(true)
				end,
			},
		}, function()
			Kit.Walk(false)
			goHome()
		end)
	end
	-- The map's own crystals, shot down onto a crowd all at once, and grown back as each rest does.
	if next(MapCrystalsCore.Read(arena)) == nil then return end
	add(cases, "crystals/map", atCrowd, {
		{ Name = "all break", Seconds = 5, Run = command("crystals break") },
		{ Name = "bare", Seconds = 2, Each = Kit.Spin(0.25) },
		{ Name = "grow back", Seconds = 5, Run = command("crystals grow") },
	}, command("crystals grow"))
end

-- What the rest's stall was paid for, by its name (the note: a refused one shows nothing), and whether its potion got to the body's hand (its case's note: refused by the server, the phase shows nothing).
local paidFor: { [string]: number } = {}
local isPotionTaken = false

local function watchPotion()
	local character = Players.LocalPlayer.Character
	if character and Drink.HoldOf(character) then isPotionTaken = true end
end

-- The good on `stand`'s `pad` taken as its prompt held takes it: `ask`ed of the server from beside it.
local function takeFrom(stand: number, pad: number, ask: () -> ())
	local at = StallController.PadAt(stand, pad)
	local root = Kit.Root()
	if not at or not root then return end
	local out = (root.Position - at) * Vector3.new(1, 0, 1)
	local way = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	local from = Vector3.new(at.X, root.Position.Y, at.Z) + way * Tune.TABLE_AWAY
	Kit.Stand(CFrame.lookAt(from, Vector3.new(at.X, from.Y, at.Z)))
	-- The server has to have seen the body there.
	task.delay(0.5, ask)
end

local function takeGood(stand: number, pad: number)
	takeFrom(stand, pad, function()
		NetworkMeta.Client.Stall.Buy.Fire(stand, pad)
	end)
end

local function takePotion()
	isPotionTaken = false
	table.clear(paidFor)
	takeGood(StallCore.EStands.Potions, 1)
end

-- Notes the Gold `ask` is paid within PAY_SECONDS as `name`.
local function paid(name: string, ask: () -> ())
	local before = MatchController.Gold
	ask()
	task.delay(Tune.PAY_SECONDS, function()
		paidFor[name] = before - MatchController.Gold
	end)
end

-- A good of the stall's `stand` bought: its vase opens and hands it over.
local function buy(name: string, stand: number): () -> ()
	return function()
		paid(name, function()
			takeGood(stand, 1)
		end)
	end
end

-- The dice's prompt held: a fresh counter of relics.
local function rollDice()
	paid("Dice", function()
		takeFrom(StallCore.EStands.Relics, StallCore.DICE_PAD, function()
			NetworkMeta.Client.Stall.Roll.Fire()
		end)
	end)
end

-- Every potion's bottle drunk, on this client alone and giving nothing: its models fetched first and its looks kept drawn,
-- as the stall does (StallController's warmDealt, Drink.Keep). The last case is seen through first person.
local function addDrinks(cases: { Types.TCase })
	local kept: Folder? = nil
	local hasDrunk = false
	local function case(name: string, potion: TData.TPotion, isFirstPerson: boolean)
		add(cases, name, function()
			local why = emptied()
			if why then return why end
			local root = Kit.Root()
			if not root then return "no body" end
			local folder = Instance.new("Folder")
			folder.Name = "BenchDrinks"
			folder.Parent = Workspace
			kept = folder
			hasDrunk = false
			Drink.Keep(root.CFrame * CFrame.new(0, -12, 0), folder)
			local models = {}
			for _, model in { Goods.BottleOf(potion) :: any, Drink.OpenedOf(Goods.BottleName(potion)) :: any } do
				table.insert(models, model)
			end
			pcall(ContentProvider.PreloadAsync, ContentProvider, models)
			if isFirstPerson then
				Kit.Command("camera first")
				task.wait(1)
			end
			return nil
		end, {
			{
				Name = "drink",
				Seconds = 5,
				Run = function()
					local root, folder = Kit.Root(), kept
					if not root or not folder then return end
					local bottle, scale =
						Goods.BottleAt(potion, root.CFrame * CFrame.new(0, 0, -Tune.BOTTLE_AWAY), folder)
					local color = DataCore.Shards.ById[potion.Shards[1]].Color
					hasDrunk =
						Drink.Start(Players.LocalPlayer, bottle, Goods.BottleName(potion), scale, true, color, nil)
				end,
			},
			{ Name = "thrown away", Seconds = 2 },
		}, function()
			if kept then kept:Destroy() end
			kept = nil
			if isFirstPerson then Kit.Command("camera third") end
		end)
		cases[#cases].IsUp = function(): boolean
			return hasDrunk
		end
	end
	for _, potion in DataCore.Potions.All do
		case(`drink/{potion.Name}`, potion, false)
	end
	case("drink/first person", DataCore.Potions.All[1], true)
end

local function addRun(cases: { Types.TCase })
	add(cases, "run/upgrade pod", emptied, {
		{ Name = "fall", Seconds = 8, Run = command(`upgrade {SELF} 2`) },
		{ Name = "stand", Seconds = 3 },
		-- Its hands picked: each card's vase opens.
		{ Name = "hands picked", Seconds = 8, Run = command("pod clear") },
	})
	for grade = 1, 4 do
		add(
			cases,
			`run/chest {grade}`,
			emptied,
			{ { Name = "come", Seconds = 4, Run = command(`chest {grade} true`) } }
		)
	end
	add(cases, "run/relics", emptied, { { Name = "fly in", Seconds = 5, Run = command("relic give random 5") } })
	-- Every relic there is, held through a fight: all they add to a shot, a kill and a step at once.
	add(cases, "run/every relic", function()
		local why = atCrowd()
		if why then return why end
		for _, word in Kit.Words(CommandTypes.relicName) do
			Kit.Command(`relic give {word}`)
		end
		task.wait(Tune.RELICS_WAIT)
		return crowded(Tune.CROWD)
	end, {
		{ Name = "stand", Seconds = 3 },
		{ Name = "fight", Seconds = 8, Run = fight },
	}, function()
		rest()
		Kit.Command("relic clear")
	end)
	add(cases, "run/weapon pad", emptied, {
		{ Name = "climb", Seconds = 4, Run = command("pad climb") },
		{ Name = "bought", Seconds = 5, Run = command("pad buy") },
	})
	add(cases, "run/shards", emptied, { { Name = "fly in", Seconds = 4, Run = Kit.Show("Shards") } })
	add(cases, "run/potions drunk", emptied, { { Name = "banner", Seconds = 5, Run = Kit.Show("PotionsDrunk") } })
	add(cases, "run/equipment won", emptied, { { Name = "reveal", Seconds = 8, Run = Kit.Show("EquipmentDrop") } })
	for _, toast in { "Order", "Achievement", "Difficulty", "MarketStocked" } do
		add(cases, `toast/{toast}`, emptied, { { Name = "show", Seconds = 7, Run = Kit.Show(toast) } })
	end
	-- The Crystal Siege held, its Legendary Chest opened.
	add(cases, "run/siege prize", function()
		local why = emptied()
		if why then return why end
		Kit.Command("event clear")
		Kit.Command("pod clear")
		Kit.Command("event siege")
		task.wait(6)
		return nil
	end, { { Name = "won", Seconds = 14, Run = command("siege 80") } }, function()
		Kit.Command("event clear")
	end)
	add(cases, "run/gold pack", emptied, { { Name = "show", Seconds = 5, Run = command("goldpack 99999") } })
	add(cases, "run/horde dies to a nuke", atCrowd, { { Name = "nuke", Seconds = 5, Run = command("nuke") } })
	add(cases, "run/down and up", atCrowd, {
		{ Name = "down", Seconds = 5, Run = command("killtest") },
		{ Name = "up", Seconds = 4, Run = command("revive") },
	}, function()
		Kit.Command("revive")
		Kit.Command(`god {SELF} on`)
	end)
	add(cases, "run/rest", emptied, {
		{ Name = "pods", Seconds = 12, Run = command("rest") },
		{ Name = "stall", Seconds = 8, Each = Kit.Spin(0.125) },
		{ Name = "potion taken", Seconds = 7, Run = takePotion, Each = watchPotion },
		{ Name = "relic bought", Seconds = 5, Run = buy("Relic", StallCore.EStands.Relics) },
		{ Name = "card bought", Seconds = 5, Run = buy("Card", StallCore.EStands.Cards) },
		{ Name = "ability bought", Seconds = 5, Run = buy("Ability", StallCore.EStands.Abilities) },
		{ Name = "dice rolled", Seconds = 6, Run = rollDice },
		{ Name = "mythic chest", Seconds = 12, Run = command("shop chest") },
		{
			Name = "sent back",
			Seconds = 6,
			-- KEEP GOING, as its prompt at the pod says it: alone, it ends the rest.
			Run = function()
				Network.Client.Rest.Choose.Fire(RestCore.EChoices.Continue)
			end,
		},
	})
	cases[#cases].Note = function()
		return { PotionTaken = isPotionTaken, Paid = table.clone(paidFor) }
	end
	for _, kind in Kit.Words(CommandTypes.abuseKind) do
		if kind == "stop" then continue end
		local amount = if string.find(kind, "rain") then 100 else 6
		add(
			cases,
			`abuse/{kind}`,
			atCrowd,
			{ { Name = "on", Seconds = 6, Run = command(`abuse {kind} {amount} here`) } },
			function()
				Kit.Command("abuse stop")
			end
		)
	end
end

-- What the tutorial goes through, in order: its numbered scenes (StationController/Scenes) and the story's steps between
-- them (TutorialCore.ESteps), each for as long as it lasts (it goes on by itself with nobody playing). Seconds: more
-- than the longest it can take; a phone's slow frames stretch the intro.
local ESteps = TutorialCore.ESteps
type TStage = {
	Name: string,
	Seconds: number,
	Scene: number?,
	Step: number?,
	IsFight: boolean?,
	-- The boss's intro that ends the stage before it: neither a scene nor a step of its own.
	IsBossIntro: boolean?,
}
local TUTORIAL: { TStage } = {
	{ Name = "load", Seconds = Tune.TUTORIAL_WAIT },
	{ Name = "scene 1 the quiet evening", Seconds = 60, Scene = 1 },
	{ Name = "scene 2 bravo's stand", Seconds = 60, Scene = 2 },
	{ Name = "scene 3 the command deck", Seconds = 60, Scene = 3 },
	{ Name = "scene 4 to the pod", Seconds = 60, Scene = 4 },
	{ Name = "scene 5 the drop", Seconds = 60, Scene = 5 },
	{ Name = "scene 6 the landing", Seconds = 60, Scene = 6 },
	{ Name = "scene 7 the decoy", Seconds = 60, Scene = 7 },
	{ Name = "first wave", Seconds = 60, Step = ESteps.Wave, IsFight = true },
	{ Name = "gun offered", Seconds = 40, Step = ESteps.Upgrade },
	{ Name = "second wave and scan", Seconds = 60, Step = ESteps.More, IsFight = true },
	{ Name = "shoot the crystal", Seconds = 30, Step = ESteps.Shoot, IsFight = true },
	{ Name = "the stand", Seconds = 40, Step = ESteps.Stand, IsFight = true },
	{ Name = "the t-rex comes", Seconds = 40, IsBossIntro = true },
	{ Name = "scene 9 his charge", Seconds = 40, Scene = 9, Step = ESteps.Charge },
	{ Name = "scene 10 the orbital cannon", Seconds = 40, Scene = 10, Step = ESteps.Cannon },
	{ Name = "the shard", Seconds = 20, Step = ESteps.Shard },
	{ Name = "one pod home", Seconds = 40, Step = ESteps.OnePod },
	{ Name = "scene 11 lift-off", Seconds = 40, Scene = 11, Step = ESteps.Escape },
	{ Name = "scene 12 the photo", Seconds = 40, Scene = 12 },
	{ Name = "scene 13 the dig and results", Seconds = 40, Scene = 13 },
}

-- The run over again as an ordinary one, its pods coming down.
local function addArrival(cases: { Types.TCase })
	local hasArrived = false
	add(cases, "run/arrival", emptied, {
		{
			Name = "pods come down",
			Seconds = Tune.ARRIVAL_SECONDS,
			Run = function()
				hasArrived = false
				task.spawn(startOver, "restart")
			end,
			Until = function()
				if PodController.IsPlaying() then hasArrived = true end
				return hasArrived and not PodController.IsPlaying()
			end,
		},
		{ Name = "stand out", Seconds = 4 },
	})
end

-- The whole tutorial, played once through; the run started over as an ordinary one after.
local function addTutorial(cases: { Types.TCase })
	addArrival(cases)
	-- Its scenes, crystals and pit are one map's.
	if MatchController.MapName ~= MapsCore.TUTORIAL then return end
	local reached = 1
	local hasBegun = false
	local escapeAt: number? = nil
	local askedAt = 0
	local function at(): number
		local step = TutorialController.StepOn()
		local scene = StationController.SceneOn()
		if not step then
			-- Over, or never on (the map has no room for it): nothing is left to wait for.
			local isLost = hasBegun or os.clock() - askedAt > Tune.TUTORIAL_WAIT - 1
			return if isLost then #TUTORIAL + 1 else reached
		end
		hasBegun = true
		for index = #TUTORIAL, reached + 1, -1 do
			local stage = TUTORIAL[index]
			local isIntro = stage.IsBossIntro and reached == index - 1 and CutsceneController.IsPlaying()
			if stage.Scene == scene or stage.Step == step or isIntro then
				reached = index
				break
			end
		end
		if step == ESteps.Escape then
			escapeAt = escapeAt or os.clock()
			-- The server sends the player to the lobby as it ends: called off before.
			if os.clock() - (escapeAt :: number) > TutorialCore.ESCAPE_SECONDS - Tune.TUTORIAL_LEAVE then
				return #TUTORIAL + 1
			end
		end

		return reached
	end

	local stages: { Types.TPhase } = {}
	for index, stage in TUTORIAL do
		stages[index] = {
			Name = stage.Name,
			Seconds = stage.Seconds,
			Run = if index == 1
				then command("tutorial on")
				else function()
					Kit.Trigger(stage.IsFight == true)
				end,
			Each = if stage.IsFight then Kit.Spin(0.1) else nil,
		}
	end
	add(
		cases,
		"tutorial/whole",
		function()
			local why = emptied()
			reached, hasBegun, escapeAt, askedAt = 1, false, nil, os.clock()
			return why
		end,
		Kit.Through(stages, at),
		function()
			Kit.Trigger(false)
			startOver("tutorial off")
			-- Its results leave before the next case's scene comes.
			task.wait(2)
		end
	)
	cases[#cases].Note = function()
		return { Reached = if hasBegun then TUTORIAL[reached].Name else "never began" }
	end
	-- One cut off before its last scene is named by the report, as a screen that never opened is.
	cases[#cases].IsUp = function(): boolean
		return hasBegun and reached == #TUTORIAL
	end
end

-- The squad wiped: the fall, the results with their count, and the bought REVIVE's blast. Then the way home and the
-- EXTRACTED panel. Each leaves for the lobby if it is let, so the run is started over before it does.
local function addEnds(cases: { Types.TCase })
	add(cases, "end/wiped", atCrowd, {
		{
			Name = "down",
			Seconds = 4,
			Run = function()
				task.spawn(function()
					Kit.Command(`god {SELF} off`)
					Kit.Command(`kill {SELF}`)
				end)
			end,
		},
		{ Name = "results", Seconds = 8 },
		{ Name = "revived", Seconds = 6, Run = command("revive") },
	}, function()
		if MatchController.IsEnded then startOver("restart") end
		guard()
	end)
	-- The results: a body that did not go down brings none.
	cases[#cases].IsUp = function()
		return MatchController.IsEnded
	end
	add(cases, "end/extract", emptied, {
		{ Name = "ride and results", Seconds = 20, Run = command("win") },
	}, function()
		startOver("restart")
	end)
end

-- What is another thing on another map (Types.TCase.IsOfMap), by how its case's name starts: what stands on it, what comes
-- through its sky or its roof, and its crowd. The rest (guns, abilities, looks, cards) is measured on one.
local OF_MAP = table.freeze({
	"idle/",
	"place/",
	"crystals/",
	"crowd/",
	"wave/",
	"enemy/",
	"event/",
	"mission/",
	"story/",
	"boss/",
	"tutorial/",
	"run/upgrade pod",
	"run/rest",
	"run/arrival",
	"end/",
})

function Cases.Build(): { Types.TCase }
	isReady = false
	local cases: { Types.TCase } = {}
	addCrowds(cases)
	addPlaces(cases)
	addWaves(cases)
	addFlashCrowds(cases)
	Common.Screens(cases, { unnamed = true })
	addEnemies(cases)
	Common.Guns(cases, atCrowd, function(word: string)
		Kit.Command(`weapon give {word}`)
	end)
	Common.Abilities(cases, atCrowd, command("ult"))
	Common.Looks(cases, atCrowd)
	addEvents(cases)
	addCards(cases)
	addMissions(cases)
	addStory(cases)
	addBosses(cases)
	addDrinks(cases)
	addRun(cases)
	addTutorial(cases)
	-- Last: the run is over with each.
	addEnds(cases)
	for _, case in cases do
		for _, start in OF_MAP do
			if string.sub(case.Name, 1, #start) == start then case.IsOfMap = true end
		end
	end

	return cases
end

-- The map measured: the report's.
function Cases.MapName(): string
	return MatchController.MapName
end

return Cases
