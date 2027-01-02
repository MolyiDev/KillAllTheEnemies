-- The match's cases (GlobalClient/Bench), most of them off the game's own lists through the console's words: the crowd
-- at its sizes and the hit flash on 600 bodies (FlashCrowd), real waves, every enemy, gun, ability, look and trick, the
-- debuffs, every event with its card, mission, story scene and boss move, the map's places and crystals, the pods, the stall, every potion drunk, the weapon pad, a run's pickups, cards and
-- reveals, the whole tutorial scene by scene, the squad's fall and its way home.
local ContentProvider = game:GetService("ContentProvider")
local Players = game:GetService("Players")
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GlobalBench = Players.LocalPlayer.PlayerScripts.GlobalClient.Bench
local Common = require(GlobalBench.Common)
local CameraController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.CameraController)
local EmotesController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.EmotesController)
local FlashCrowd = require(script.Parent.FlashCrowd)
local Kit = require(GlobalBench.Kit)
local Parts = require(script.Parent.Parts)
local Types = require(GlobalBench.Types)
local CutsceneController = require(script.Parent.Parent.Controllers.CutsceneController)
local DialogueController = require(script.Parent.Parent.Controllers.DialogueController)
local DownedController = require(script.Parent.Parent.Controllers.DownedController)
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local EventsController = require(script.Parent.Parent.Controllers.EventsController)
local LoanerController = require(script.Parent.Parent.Controllers.LoanerController)
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local MissionsController = require(script.Parent.Parent.Controllers.MissionsController)
local PodController = require(script.Parent.Parent.Controllers.PodController)
local StallController = require(script.Parent.Parent.Controllers.StallController)
local Drink = require(script.Parent.Parent.Controllers.StallController.Drink)
local Goods = require(script.Parent.Parent.Controllers.StallController.Goods)
local StationController = require(script.Parent.Parent.Controllers.StationController)
local StoryScenesController = require(script.Parent.Parent.Controllers.StoryScenesController)
local TutorialController = require(script.Parent.Parent.Controllers.TutorialController)
local WeaponRunController = require(script.Parent.Parent.Controllers.WeaponRunController)
local enemyImpacts = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.enemyImpacts)
local goalGuide = require(script.Parent.Parent.Utils.goalGuide)
local loanerFx = require(script.Parent.Parent.Utils.loanerFx)
local megaDrillShow = require(script.Parent.Parent.Utils.megaDrillShow)
local missionDusk = require(script.Parent.Parent.Utils.missionDusk)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local GiantCore = require(ReplicatedStorage.Shared.Core.GiantCore)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local RestCore = require(ReplicatedStorage.Shared.Core.RestCore)
local MapCrystalsCore = require(ReplicatedStorage.Shared.Core.MapCrystalsCore)
local StoryScenesCore = require(ReplicatedStorage.Shared.Core.StoryScenesCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local PodCore = require(ReplicatedStorage.Shared.Core.PodCore)
local bravoHug = require(ReplicatedStorage.Shared.Utils.bravoHug)
local bravoOut = require(ReplicatedStorage.Shared.Utils.bravoOut)
local breakerTune = require(ReplicatedStorage.Shared.Utils.breakerTune)
local megaDrillTune = require(ReplicatedStorage.Shared.Utils.megaDrillTune)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local TData = require(ReplicatedStorage.Types.TData)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EEmotesIds = require(ReplicatedStorage.Types.Enums.Data.EEmotesIds)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EStoryScenes = require(ReplicatedStorage.Types.Enums.EStoryScenes)

local Cases = {}

local Tune = table.freeze({
	-- The crowd a gun, an ability and a trick are measured in.
	CROWD = 90,
	-- Of one kind (mass/), and in the fight a part is taken out of (part/).
	MASS = 150,
	PARTS_CROWD = 600,
	-- The wave a mission's stages are brought into: past the first, which would start its run's own mission over.
	MISSION_WAVE = 3,
	-- The crowd a squad's emotes are measured in, and how long a lucky dap on a boss is looked at.
	EMOTE_CROWD = 255,
	DAP_SECONDS = 9,
	-- The fight things are turned off and on in (turns/), and with (true) or without in this order.
	TURNS_CROWD = 255,
	TURNS_FEW = 60,
	TURNS = table.freeze({ true, false, false, true, true, false, false, true }),
	-- The blows of a fight at its worst with nothing else on (turns/storm): bodies hit and killed a frame, how far before the
	-- camera they stand and how wide, and every how many kills are overkills. enemyImpacts' caps a frame do the rest.
	STORM_HITS = 24,
	STORM_KILLS = 12,
	STORM_OVERKILL = 3,
	STORM_NEAR = 14,
	STORM_FAR = 46,
	STORM_WIDE = 18,
	WAVE_BATCH = 20,
	-- The last is the most there can be (EnemiesCore.MAX_ALIVE).
	CROWDS = table.freeze({ 60, 120, 255, 600 }),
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
	-- One that calls up a shield is over once its time is up (nobody shoots what holds it), and this much more to get up.
	SHIELD_ROOM = 12,
	-- A boss in armor shot from its whole plates, with this gun: long enough for a piece to crack and fly apart.
	SHOT_SECONDS = 15,
	SHOT_GUN = "lasercannon",
	-- GOOBER's loaners measured: a ray, a blade and a spell, each in a phase of its own, and how far round the player the rest
	-- of a squad's come down.
	LOANERS = table.freeze({ "lasercannon", "spatula", "eyebook" }),
	SQUAD_LOANERS = table.freeze({ "LaserCannon", "DoubleAxe", "EyeBook", "SharkLauncher" }),
	SQUAD_LOANERS_AWAY = 14,
	-- Between two of the console's asks in one step.
	ASK_EVERY = 0.7,
	CRACK_TRIES = 6,
	STAGE_TRIES = 10,
	-- Past the hand over of a trooper's scene out of their crystal, and past the last one's: two palms meet in it, and the
	-- dead the blast throws are to land.
	OUT_ROOM = 1.5,
	LAST_OUT_ROOM = 4.5,
	-- The sunset of the missions that have one, down and back.
	DUSK_SECONDS = 10,
	DAY_SECONDS = 6,
	-- A run started on its mission: its bodies in and its opening over, at most, past the opening's own length.
	OPENING_ROOM = 30,
	-- The wave a run is on as it is measured: every type can come.
	GOLD = 100000,
	-- Over the spawn, for a body's root.
	STAND = 3.5,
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
	-- A new player's run with the Gold for the next gun and no buy: GOOBER speaks 10 s on (Lessons), and is gone by then.
	LESSONS_WAVE = 4,
	LESSONS_SECONDS = 18,
	-- Under what NUKE ALL asks at: no line comes while it does.
	LESSONS_CROWD = 15,
	-- More bodies than NUKE ALL asks to be bought over.
	NUKE_CROWD = 60,
	-- The longest a wave is given to pour in and die, and the drill to end after it.
	RACE_SECONDS = 60,
	-- The longest a case waits for a scene still playing.
	SCENE_WAIT_SECONDS = 30,
	-- A held prompt let go this soon was tapped.
	TAP_SECONDS = 0.1,
	-- How far into the drill's ring its guard stands, and how long.
	IN_RING = 0.6,
	RING_SECONDS = 15,
	-- What an event's card counts up.
	CARD_GOLD = 5000,
	CARD_GEMS = 25,
	-- After wave 20 (DeepCore): the wave of a stage its ground is stood on at, past its first; how long that is given to lie and
	-- its field to be read; a stage's coming; and the crowd that climbs out on it.
	DEEP_WAVE = 3,
	DEEP_LIES = 4,
	DEEP_COMES = 14,
	DEEP_CROWD = 255,
	-- The crowd a giant's heaviest move is measured in, and how long it takes to climb out.
	GIANT_CROWD = 150,
	CLIMB_SECONDS = 7,
	GIANT_FALLS = 8,
	-- The Core's flood: a level under every so often, told this long ahead at most, its last one all the ground there is.
	FLOOD_EVERY = GiantCore.Core.FloodEvery,
	FLOOD_TOLD = 8,
	FLOOD_ASK = 9,
	-- From his last hit until the rest opens (DeepService's TheEnd).
	THE_END = 25,
})

-- What each giant is seen doing (his clips' names, and seconds with the wait for the move he is in), the heaviest last: it is
-- done once more in a crowd.
local GIANT_MOVES: { [string]: { { Move: string, Seconds: number } } } = table.freeze({
	CrystalGiant = table.freeze({
		table.freeze({ Move = "spear", Seconds = 8 }),
		table.freeze({ Move = "sweep", Seconds = 8 }),
		table.freeze({ Move = "under", Seconds = 9 }),
		table.freeze({ Move = "drink", Seconds = 12 }),
		table.freeze({ Move = "slam", Seconds = 9 }),
	}),
	MoltenGiant = table.freeze({
		table.freeze({ Move = "prisms5", Seconds = 7 }),
		table.freeze({ Move = "ray", Seconds = 10 }),
		table.freeze({ Move = "meltdown", Seconds = 11 }),
		table.freeze({ Move = "lighthousel", Seconds = 16 }),
		table.freeze({ Move = "overload", Seconds = 18 }),
	}),
	ShatteredGiant = table.freeze({
		table.freeze({ Move = "hunt", Seconds = 8 }),
		table.freeze({ Move = "clap", Seconds = 8 }),
		table.freeze({ Move = "cage", Seconds = 9 }),
		table.freeze({ Move = "rip", Seconds = 8 }),
		table.freeze({ Move = "bare", Seconds = 10 }),
		table.freeze({ Move = "collapse", Seconds = 10 }),
		table.freeze({ Move = "lock", Seconds = 15 }),
	}),
})
-- The Core's, asked for in turn all through his flood: his hands broken off and his rise after it are the heaviest.
local CORE_MOVES = table.freeze({ "bare", "ray", "collapse", "clap", "rip" })

-- The guns' crowd stays up from one case to the next: only what fell is sent again.
local isReady = false
-- The mission's stages that came since its case began (MissionsController.OnStageStarted).
local stagesCame = 0
local SELF = `@{Players.LocalPlayer.Name}`
local home: CFrame? = nil

-- Nobody dies in what is measured: asked again before every case (started from the admin panel, its own guard ends as it
-- closes), and a body that went down meanwhile stood up again.
local function guard()
	Kit.Command(`god {SELF} on`)
	if DownedController.IsDown then Kit.Command(`revive {SELF}`) end
end

local function goHome()
	if home then Kit.Stand(home) end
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
	-- One body for a moment: the players' fields are flooded only while one stands, and with none yet no drill, crystal or
	-- mound finds floor they reach. A few cases by themselves start before any crowd.
	Kit.Command("enemy spawn basic 1")
	task.wait(1.5)
	Kit.Command("enemy clear")
	Kit.Command(`gold {Tune.GOLD}`)
	-- The map's own spawn, the same in every run and after a boss's fresh one: where the pod came down is anywhere, and
	-- a rest measured from another place draws twice as much of the map (2026-12-25, phone-r3-game against phone-r3-rest-a).
	local arena = Workspace:FindFirstChild("Arena")
	local spawnPad = if arena then arena:FindFirstChildWhichIsA("SpawnLocation") else nil
	local root = Kit.Root()
	home = if spawnPad then spawnPad.CFrame * CFrame.new(0, Tune.STAND, 0) elseif root then root.CFrame else nil
	goHome()
	isReady = true
	return nil
end

-- The run started over: whatever comes next waits for it to be on again (readyRun).
local function startOver(words: string)
	isReady = false
	Kit.Command(words)
end

local function emptied(): string?
	local why = readyRun()
	if why then return why end
	-- A boss's entrance the case before brought on holds the match, and what this one asks for would wait under it.
	local from = os.clock()
	while CutsceneController.IsPlaying() and os.clock() - from < Tune.SCENE_WAIT_SECONDS do
		task.wait(0.5)
	end
	guard()
	-- An event that came by itself first: what it stood goes as it should, and nothing of it is measured. No event comes
	-- with the upgrade pod due, which the waves a case has passed call.
	Kit.Command("event clear")
	Kit.Command("pod clear")
	Kit.Command("enemy clear")
	goHome()
	task.wait(1)
	return nil
end

-- The map as it was before wave 20's boss, past the wave that would start the run's own mission over.
local function dryGround()
	Kit.Command(`wave {Tune.MISSION_WAVE}`)
	Kit.Command("pause reset")
	Kit.Command("pause spawns")
	task.wait(1)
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

-- `count` bodies as a late wave has them: by TEnemy.SpawnWeight, and past TEnemy.MostAlive the map's commonest instead
-- (EnemiesService.Room). `horde` brings as many of each kind, and a kind that never stands five at once is a tenth of it.
local function bringWave(count: number)
	local pool, whole, commonest = {}, 0, nil
	for key, id in EEnemiesIds :: { [string]: number } do
		local enemy = DataCore.Enemies.ById[id]
		if not enemy or not enemy.Enabled or enemy.IsBoss or enemy.IsProp or enemy.Treasure then continue end
		if enemy.SpawnWeight <= 0 or (enemy.Maps and not table.find(enemy.Maps, MatchController.MapName)) then
			continue
		end
		local kind =
			{ Word = string.lower(key), Weight = enemy.SpawnWeight, Most = enemy.MostAlive or math.huge, Count = 0 }
		table.insert(pool, kind)
		whole += kind.Weight
		if not commonest or kind.Weight > commonest.Weight then commonest = kind end
	end
	if not commonest then return end
	local left = count
	for _, kind in pool do
		kind.Count = math.min(math.floor(count * kind.Weight / whole), kind.Most)
		left -= kind.Count
	end
	commonest.Count += left
	for _, kind in pool do
		while kind.Count > 0 do
			local batch = math.min(kind.Count, Tune.WAVE_BATCH)
			kind.Count -= batch
			Kit.Command(`enemy spawn {kind.Word} {batch} true`)
			task.wait(0.1)
		end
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

-- The most that may stand, as a wave makes them up.
local function addRealCrowd(cases: { Types.TCase })
	local stood = 0
	add(cases, "crowd/as a wave", function()
		local why = emptied()
		if why then return why end
		bringWave(Tune.PARTS_CROWD)
		task.wait(6)
		return nil
	end, {
		-- Twice round: a body is this client's from the first time its camera is on it (AOIService), and what is not its is
		-- neither drawn nor counted.
		{ Name = "look round", Seconds = 8, Each = Kit.Spin(0.25) },
		{ Name = "stand", Seconds = 4 },
		{
			Name = "fire",
			Seconds = 4,
			Run = function()
				stood = EnemiesController.Count
				Kit.Trigger(true)
			end,
		},
	}, function()
		Kit.Trigger(false)
		Kit.Command("enemy clear")
	end)
	cases[#cases].Note = function()
		return { Stood = stood, Left = EnemiesController.Count }
	end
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
			-- Past wave 20 the ground is another: whatever comes next is measured on the map's own.
			if DeepCore.StageOf(wave) > 0 then dryGround() end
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
			Count = 600,
			Work = {
				{ Name = "swap0.5 hit30", Hits = 30, Swaps = 0.5 },
				{ Name = "swap5 hit30", Hits = 30, Swaps = 5 },
			},
		},
		{
			-- The same with every body's mesh at RenderFidelity Performance: what 600 costs is the triangles.
			Kind = "swap",
			Count = 600,
			Model = "Mummy4Perf",
			Work = {
				{ Name = "swap0.5 hit30", Hits = 30, Swaps = 0.5 },
				{ Name = "swap5 hit30", Hits = 30, Swaps = 5 },
			},
		},
		-- A whole family each, in the shares its waves draw it (SpawnWeight): the mummies' and the Spider Queen's cave's.
		{
			Kind = "swap",
			Count = 600,
			Model = "Mummy,Mummy2,MummyCat,Mummy3,Mummy4,MummyGuard,Mummy5,MummyCat,Mummy,MummyCroc,Mummy2,MummyUshabti,Mummy3,MummyCat,Mummy4,MummyPriest,Mummy5,MummyUshabti,MummyCroc,MummyCat,MummyGuard,Pterodactyl,MummyEmbalmer",
			Name = "tomb",
			Work = { { Name = "swap5 hit30", Hits = 30, Swaps = 5 } },
		},
		{
			Kind = "swap",
			Count = 600,
			Model = "MinerBone,MinerSilk,SkullCrawler,MinerChitin,MinerRider,CartCrab,MinerNest,SkullCrawler,MinerBone,BurstTick,MinerSilk,BentMiner,MinerChitin,SkullCrawler,MinerRider,CrystalEye,MinerNest,BurstTick,CartCrab,SkullCrawler,BentMiner,RockWorm,WebSpinner",
			Name = "cave",
			Work = { { Name = "swap5 hit30", Hits = 30, Swaps = 5 } },
		},
		{
			Kind = "pool",
			Count = 600,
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

-- One kind of the map's at a time, as many of each as may stand: which of them a crowd is dear for.
local function addMass(cases: { Types.TCase })
	for key, id in EEnemiesIds :: { [string]: number } do
		local enemy = DataCore.Enemies.ById[id]
		if not enemy or not enemy.Enabled or enemy.IsBoss or enemy.IsProp or enemy.Treasure then continue end
		if enemy.Maps and not table.find(enemy.Maps, MatchController.MapName) then continue end
		local stood = 0
		add(cases, `mass/{key}`, emptied, {
			{ Name = "arrive", Seconds = 3, Run = command(`enemy spawn {string.lower(key)} {Tune.MASS}`) },
			{
				Name = "fight",
				Seconds = 4,
				Run = function()
					stood = EnemiesController.Count
				end,
			},
		}, command("enemy clear"))
		cases[#cases].Note = function()
			return { Stood = stood }
		end
	end
end

-- A fight with one part of the picture taken out (Parts), between the same fight whole: the crowd held where it stands, or
-- it closes in meanwhile and is another crowd.
local function addParts(cases: { Types.TCase })
	local arena = Workspace:FindFirstChild("Arena")
	if not arena then return end
	for _, part in Parts.Of(arena) do
		local undo: (() -> ())? = nil
		local function putBack()
			if undo then undo() end
			undo = nil
		end
		add(cases, `part/{part.Name}`, function()
			local why = crowded(Tune.PARTS_CROWD)
			if why then return why end
			Kit.Command("pause enemies")
			task.wait(1)
			return nil
		end, {
			{ Name = "whole", Seconds = 1.5 },
			{
				Name = "taken out",
				Seconds = 0.8,
				Run = function()
					undo = part.Off()
				end,
			},
			{ Name = "without", Seconds = 1.5 },
			{ Name = "put back", Seconds = 0.8, Run = putBack },
			{ Name = "whole again", Seconds = 1.5 },
		}, function()
			putBack()
			Kit.Command("pause reset")
			Kit.Command("pause spawns")
		end)
	end
end

-- The blows alone, more of them than a fight ever has, on bodies that are not there, in the empty arena, turned off and on by
-- turns as addTurns does (read by tools/bench/turns.py). The same every run and on every build, which a crowd is not: two
-- builds' differences are their looks' costs.
local function addStorm(cases: { Types.TCase })
	local bodies: { TData.TEnemy } = {}
	for _, id in EEnemiesIds :: { [string]: number } do
		local enemy = DataCore.Enemies.ById[id]
		if not enemy or not enemy.Enabled or enemy.IsBoss or enemy.IsProp or enemy.Treasure then continue end
		if enemy.Maps and not table.find(enemy.Maps, MatchController.MapName) then continue end
		table.insert(bodies, enemy)
	end
	if #bodies == 0 then return end
	table.sort(bodies, function(a, b)
		return a.Id < b.Id
	end)

	local part = Parts.BURSTS
	local random = Random.new(1)
	local undo: (() -> ())? = nil
	local count = 0
	local function strike(emit: string, view: CFrame, ahead: Vector3, right: Vector3, feet: number)
		count += 1
		local enemy = bodies[count % #bodies + 1]
		local aim = EnemiesCore.AimShape(enemy)
		local chest = Vector3.new(view.X, feet + aim.x, view.Z)
			+ ahead * random:NextNumber(Tune.STORM_NEAR, Tune.STORM_FAR)
			+ right * random:NextNumber(-Tune.STORM_WIDE, Tune.STORM_WIDE);
		(enemyImpacts :: any)[emit](enemy, chest, aim, view.Position)
	end
	local function storm()
		local view = (Workspace.CurrentCamera :: Camera).CFrame
		local ahead = Vector3.new(view.LookVector.X, 0, view.LookVector.Z).Unit
		local right = Vector3.new(view.RightVector.X, 0, view.RightVector.Z).Unit
		local feet = (if home then home.Position else view.Position).Y - Tune.STAND
		for _ = 1, Tune.STORM_HITS do
			strike("EmitHit", view, ahead, right, feet)
		end
		for kill = 1, Tune.STORM_KILLS do
			strike(if kill % Tune.STORM_OVERKILL == 0 then "EmitOverkill" else "EmitKill", view, ahead, right, feet)
		end
	end
	-- The first pass builds the pools and fetches the pieces: not one of the halves.
	local phases: { Types.TPhase } = { { Name = "warm", Seconds = 3, Each = storm } }
	for index, isWith in Tune.TURNS do
		table.insert(phases, {
			Name = `turn {index}`,
			Seconds = 1.5,
			Run = function()
				if undo then undo() end
				undo = if isWith then nil else part.Off()
			end,
			Each = storm,
		})
		table.insert(phases, { Name = `{if isWith then "with" else "without"} {index}`, Seconds = 3, Each = storm })
	end
	add(cases, `turns/storm {part.Name}`, emptied, phases, function()
		if undo then undo() end
		undo = nil
	end)
end

-- A fight that goes on, one thing (Parts.TURNS) turned off and on in it by turns: with, without, without, with, twice over,
-- so what the crowd does meanwhile falls on both alike. Two runs of one crowd are up to a third apart on a phone; two
-- halves of one fight are not. Read by tools/bench/turns.py.
local function addTurnsOf(cases: { Types.TCase }, family: string, crowd: number, isFiring: boolean)
	for _, part in Parts.Turns(Workspace:FindFirstChild("Arena")) do
		local undo: (() -> ())? = nil
		local finish: (() -> ())? = nil
		local function turn(isWith: boolean)
			if isWith == (undo == nil) then return end
			if undo then
				undo()
				undo = nil
			else
				undo = part.Off()
			end
		end
		local phases: { Types.TPhase } = {
			{
				Name = "arrive",
				Seconds = 7,
				Run = function()
					if part.Start then finish = part.Start() end
					command(`horde {crowd}`)()
				end,
			},
			{
				Name = "close in",
				Seconds = 5,
				Run = function()
					Kit.Trigger(isFiring)
				end,
			},
		}
		for index, isWith in Tune.TURNS do
			table.insert(phases, {
				Name = `turn {index}`,
				Seconds = 0.7,
				Run = function()
					turn(isWith)
				end,
			})
			table.insert(phases, { Name = `{if isWith then "with" else "without"} {index}`, Seconds = 3 })
		end
		add(cases, `{family}/{part.Name}`, emptied, phases, function()
			turn(true)
			if finish then finish() end
			finish = nil
			Kit.Trigger(false)
		end)
	end
end

-- turns60/: a crowd as an early wave leaves standing, not fired at (it would be gone half way). At 255 the frame waits for
-- the scripts and hides what the drawing costs; there it does not.
local function addTurns(cases: { Types.TCase })
	addTurnsOf(cases, "turns", Tune.TURNS_CROWD, true)
	addTurnsOf(cases, "turns60", Tune.TURNS_FEW, false)
end

-- As turns/, for what costs a few ms (Common.Quick).
local function addQuickOf(
	cases: { Types.TCase },
	parts: { Common.TPart },
	family: string,
	crowd: number,
	isFiring: boolean
)
	for _, part in parts do
		local lead: { Types.TPhase } = {
			{ Name = "arrive", Seconds = 7, Run = command(`horde {crowd}`) },
			{
				Name = "close in",
				Seconds = 5,
				Run = function()
					Kit.Trigger(isFiring)
				end,
			},
		}
		table.insert(
			cases,
			Common.Quick(`{family}/{part.Name}`, part, emptied, lead, function()
				Kit.Trigger(false)
			end)
		)
	end
end

local function addQuick(cases: { Types.TCase })
	local parts = Parts.Turns(Workspace:FindFirstChild("Arena"))
	addQuickOf(cases, parts, "quick", Tune.TURNS_CROWD, true)
	addQuickOf(cases, parts, "quick60", Tune.TURNS_FEW, false)
	addQuickOf(cases, Parts.Hooks(), "quick60", Tune.TURNS_FEW, false)
	addQuickOf(cases, Parts.THROWN, "quick60", Tune.TURNS_FEW, false)
end

-- A full ultimate waiting to be used: its card breathes for as long as it does, so its ScreenGui is laid out again at every
-- step of the UI's clock. Alone in the empty arena, then with the card's ScreenGui off: what is left is the script's.
local function addUltimate(cases: { Types.TCase })
	local function show(isShown: boolean)
		local gui = Players.LocalPlayer.PlayerGui:FindFirstChild("HudUltimate") :: ScreenGui?
		if gui then gui.Enabled = isShown end
	end
	add(cases, "hud/ultimate waiting", emptied, {
		{ Name = "before", Seconds = 6 },
		{ Name = "fills", Seconds = 3, Run = command("ult") },
		{ Name = "waiting", Seconds = 8 },
		{
			Name = "card off",
			Seconds = 6,
			Run = function()
				show(false)
			end,
		},
		{
			Name = "waiting again",
			Seconds = 8,
			Run = function()
				show(true)
			end,
		},
	}, function()
		show(true)
	end)
end

-- The HUD's own words to a player in a fight: GOOBER telling a new player of a gun they could buy and have not (Lessons),
-- the next gun told of under the crosshair as the Gold covers it (ReadyTag), and NUKE ALL asking to be bought over a crowd
-- and leaving with it.
local function addAsks(cases: { Types.TCase })
	local spoke = false
	add(cases, "hud/first run", function()
		spoke = false
		local why = emptied()
		if why then return why end
		if not WeaponRunController.Offer() then return "no gun left to buy" end
		Kit.Command(`wave {Tune.LESSONS_WAVE}`)
		Kit.Command("nextwave")
		task.wait(1)
		return crowded(Tune.LESSONS_CROWD)
	end, {
		{ Name = "before", Seconds = 5 },
		{
			Name = "the gun told of",
			Seconds = Tune.LESSONS_SECONDS,
			Run = function()
				Kit.Command(`gold {Tune.GOLD}`)
				Kit.Command("lessons")
			end,
			Each = function()
				spoke = spoke or DialogueController.IsSpeaking()
			end,
		},
	}, function()
		Kit.Command("lessons off")
		Kit.Command("enemy clear")
	end)
	cases[#cases].IsUp = function(): boolean
		return spoke
	end

	-- Bought, the next one is offered, and is told of as soon as its card has dealt it in.
	local boughtAt = 0
	add(cases, "hud/next gun", function()
		local why = atCrowd()
		if why then return why end
		if not WeaponRunController.Offer() then return "no gun left to buy" end
		boughtAt = WeaponRunController.BoughtAt
		Kit.Command(`gold {Tune.GOLD}`)
		return nil
	end, {
		{ Name = "before", Seconds = 4 },
		{ Name = "bought, the next told", Seconds = 9, Run = WeaponRunController.Upgrade },
	})
	cases[#cases].Note = function()
		return { Bought = WeaponRunController.BoughtAt > boughtAt }
	end

	add(cases, "hud/nuke asks", emptied, {
		{ Name = "before", Seconds = 4 },
		{ Name = "crowd in", Seconds = 5, Run = command(`horde {Tune.NUKE_CROWD}`) },
		{ Name = "asked", Seconds = 5 },
		{ Name = "crowd gone", Seconds = 4, Run = command("enemy clear") },
	})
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
	return if sceneId then math.max(StoryScenesCore.HeldSeconds(sceneId) + Tune.SCENE_ROOM, least) else least
end

-- The camera kept on the boss up, for a shot at it.
local function atBoss()
	local instanceId = next(EnemiesController.Bosses)
	local at = if instanceId then EnemiesController.GetPosition(instanceId) else nil
	if at then CameraController.LookAt(at + Vector3.new(0, 6, 0)) end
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
		local hasScene = kit ~= nil and (kit.EntranceScene ~= nil or kit.EndingScene ~= nil)
		local played: { [string]: boolean } = {}
		-- Whether the story's own came where it was to: past a boss's first time in a run it does not.
		local function watch(which: string): () -> ()
			return function()
				if StoryScenesController.IsPlaying() then played[which] = true end
			end
		end
		phases[1].Each = watch("Entrance")

		if kit and kit.Armor then
			table.insert(phases, {
				Name = "armor shot",
				Seconds = Tune.SHOT_SECONDS,
				Run = function()
					task.spawn(Kit.Command, `weapon give {Tune.SHOT_GUN}`)
					Kit.Trigger(true)
				end,
				Each = atBoss,
			})
			table.insert(phases, { Name = "held fire", Seconds = 2, Run = rest })
		end
		local seen: { [string]: true } = {}
		for _, attack in boss.Attacks do
			local move = string.lower(attack.AnimationName or attack.Kind)
			if seen[move] then continue end
			seen[move] = true
			table.insert(phases, {
				Name = move,
				Seconds = if attack.HealthLines
					then (attack.ShieldSeconds or 0) + Tune.SHIELD_ROOM
					else Tune.MOVE_SECONDS,
				Run = command(`bossmove {move}`),
			})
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
			Each = watch("Ending"),
		})
		-- Its story is told once a run: whoever stays on meets it again as only a boss.
		if hasScene then
			table.insert(phases, {
				Name = "intro again",
				Seconds = Tune.INTRO_SECONDS,
				Run = command(`boss {string.lower(key)}`),
			})
			table.insert(phases, { Name = "die again", Seconds = 8, Run = command("nuke") })
		end
		add(
			cases,
			`boss/{key}`,
			function()
				table.clear(played)
				return emptied()
			end,
			phases,
			function()
				rest()
				guard()
			end
		)
		if not hasScene then continue end
		cases[#cases].Note = function()
			return { ScenesPlayed = table.clone(played) }
		end
	end
end

-- The camera on the great pool, where all of it happens.
local function atPool()
	local pool = DeepCore.PoolOf(MatchController.MapName)
	if pool then CameraController.LookAt(pool.Center + Vector3.new(0, 10, 0)) end
end

-- Stood on the ground wave `wave` is fought on, as if it had long come: a body on ground that is lava is put on dry floor by the
-- server, so home is not gone back to.
local function onGroundOf(wave: number): string?
	local why = emptied()
	if why then return why end
	Kit.Command(`wave {wave}`)
	task.wait(Tune.DEEP_LIES)
	return nil
end

local function afterDeep()
	rest()
	guard()
	dryGround()
end

-- After wave 20, for who stays (DeepCore): every stage's ground as it comes, and stood on empty and with a crowd beside the map's
-- own (stage 0), each giant through his moves on his own ground, and The Core with all his flood and his end.
local function addDeep(cases: { Types.TCase })
	if not DeepCore.IsOn(MatchController.MapName) then return end
	for stage = 0, DeepCore.STAGES do
		-- The map's own at the last wave it is fought on: bodies as hard to kill as they get there.
		local wave = if stage == 0 then DeepCore.STAGE_WAVES else stage * DeepCore.STAGE_WAVES + Tune.DEEP_WAVE
		local note: { [string]: any } = {}
		add(cases, `deep/stage {stage}`, function()
			return onGroundOf(wave)
		end, {
			{ Name = "stand", Seconds = 5, Each = atPool },
			{
				Name = "crowd climbs out",
				Seconds = Tune.CLIMB_SECONDS,
				Run = command(`horde {Tune.DEEP_CROWD}`),
				Each = atPool,
			},
			{
				Name = "stand in it",
				Seconds = 4,
				Run = function()
					local root = Kit.Root()
					local at = if root then root.Position else Vector3.zero
					-- A stage leaves less floor, so the same crowd stands closer: where from it was seen, and how many.
					note.Bodies, note.X, note.Z = EnemiesController.Count, at.X, at.Z
				end,
				Each = atPool,
			},
			{ Name = "fight", Seconds = Tune.FIGHT_SECONDS, Run = fight },
		}, afterDeep)
		cases[#cases].Note = function()
			return note
		end
		-- The last has no coming: its ground dies before the players' eyes (deep/TheCore), and only the console lays it at once.
		if stage == 0 or stage == DeepCore.STAGES then continue end
		add(cases, `deep/stage {stage} comes`, function()
			-- Near enough to it that what a run has ready by then is (DeepController).
			return onGroundOf(stage * DeepCore.STAGE_WAVES - Tune.DEEP_WAVE)
		end, {
			{ Name = "comes", Seconds = Tune.DEEP_COMES, Run = command(`deep {stage}`), Each = atPool },
			{ Name = "lies", Seconds = 4, Each = atPool },
		}, afterDeep)
	end

	for key, id in EEnemiesIds :: { [string]: number } do
		if not DeepCore.IsGiant(id) then continue end
		local phases: { Types.TPhase } = {
			{ Name = "intro", Seconds = Tune.INTRO_SECONDS, Run = command(`boss {string.lower(key)}`) },
		}
		local moves = GIANT_MOVES[key]
		if moves then
			for _, each in moves do
				table.insert(phases, {
					Name = each.Move,
					Seconds = each.Seconds,
					Run = command(`bossmove {each.Move}`),
					Each = atPool,
				})
			end
			local heaviest = moves[#moves]
			table.insert(phases, {
				Name = "crowd climbs out",
				Seconds = Tune.CLIMB_SECONDS,
				Run = command(`horde {Tune.GIANT_CROWD}`),
				Each = atPool,
			})
			table.insert(phases, {
				Name = `{heaviest.Move} in a crowd`,
				Seconds = heaviest.Seconds,
				Run = command(`bossmove {heaviest.Move}`),
				Each = atPool,
			})
			table.insert(phases, {
				Name = "falls",
				Seconds = Tune.GIANT_FALLS,
				Run = command("boss fall"),
				Each = atPool,
			})
		else
			local asked, turn = 0, 0
			local function askInTurn()
				atPool()
				if os.clock() - asked < Tune.FLOOD_ASK then return end
				asked = os.clock()
				turn = turn % #CORE_MOVES + 1
				task.spawn(Kit.Command, `bossmove {CORE_MOVES[turn]}`)
			end
			table.insert(phases, {
				Name = "before the flood",
				Seconds = Tune.FLOOD_EVERY - Tune.FLOOD_TOLD - Tune.INTRO_SECONDS,
				Each = askInTurn,
			})
			for level = 1, DeepCore.FLOODS + 1 do
				table.insert(phases, { Name = `flood {level}`, Seconds = Tune.FLOOD_EVERY, Each = askInTurn })
			end
			-- The camera is his ending's own.
			table.insert(phases, { Name = "the end", Seconds = Tune.THE_END, Run = command("boss fall") })
		end
		add(cases, `deep/{key}`, function()
			local why = onGroundOf(DeepCore.WaveOf(id))
			if why then return why end
			-- In a wave being fought: his ending is told only in one.
			Kit.Command("nextwave")
			task.wait(1)
			return nil
		end, phases, afterDeep)
		cases[#cases].IsUp = function()
			return next(EnemiesController.Bosses) ~= nil
		end
	end
end

-- What an emote is in a match: a squad dancing and a mega dap with a late wave round them, and the lucky daps done for real
-- on a boss (EmotesService.DapAlone), whose slow motion is everybody's and whose mega throws him out of the map.
local function addEmotes(cases: { Types.TCase })
	add(cases, "emote/in a crowd", function()
		local why = crowded(Tune.EMOTE_CROWD)
		if why then return why end
		Common.GiveEmotes()
		return nil
	end, {
		{ Name = "crowd", Seconds = 3 },
		{
			Name = "squad dances",
			Seconds = 6,
			Run = function()
				EmotesController.ShowDancers(EEmotesIds.Floss, 3)
			end,
		},
		{
			Name = "mega dap",
			Seconds = 7,
			Run = function()
				EmotesController.DropDancers()
				EmotesController.ShowPair(EEmotesIds.Dap, EDapLuck.Mega)
			end,
		},
	}, EmotesController.DropDancers)
	local here = bossesHere()
	for key, id in EEnemiesIds :: { [string]: number } do
		local boss = DataCore.Enemies.ById[id]
		if not boss or not boss.Enabled or not boss.IsBoss or not here[id] or not boss.Boss then continue end
		if boss.Boss.EntranceScene then continue end
		local isDapped = false
		local function dap(luck: string): Types.TPhase
			return {
				Name = luck,
				Seconds = Tune.DAP_SECONDS,
				Run = command(`emote dap {luck}`),
				Each = function()
					local held = EmotesController.Of(Players.LocalPlayer)
					if held and held.Pair then isDapped = true end
				end,
			}
		end
		add(cases, `emote/daps on {key}`, function()
			isDapped = false
			return emptied()
		end, {
			{ Name = "intro", Seconds = Tune.INTRO_SECONDS, Run = command(`boss {string.lower(key)}`) },
			dap("super"),
			dap("mega"),
		}, function()
			guard()
			Kit.Command("enemy clear")
		end)
		cases[#cases].IsUp = function(): boolean
			return isDapped
		end
		return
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

-- The Gem Drill with its wave fought out and the boss due: it races to its end (Hurry), what its veins pay bursting out in
-- seconds. The bodies go as they pour in.
local function addDrillRace(cases: { Types.TCase })
	local hasEnded, isRacing = false, false
	EventsController.Drill.OnEnded:Connect(function()
		hasEnded = true
	end)
	add(cases, "event/drill races to its end", function()
		local why = emptied()
		if why then return why end
		Kit.Command("event clear")
		Kit.Command(`wave {Tune.MISSION_WAVE}`)
		Kit.Command("nextwave")
		-- After the jump: the waves it passes call the upgrade pod, and no event comes with one due.
		Kit.Command("pod clear")
		task.wait(1)
		hasEnded = false
		return nil
	end, {
		{ Name = "come", Seconds = 8, Run = command("event drill") },
		{
			Name = "its wave dies and it races",
			Seconds = Tune.RACE_SECONDS,
			Run = function()
				isRacing = true
				task.spawn(function()
					Kit.Command("pause reset")
					Kit.Command("boss due")
					while isRacing and not hasEnded do
						Kit.Command("enemy clear")
						task.wait(Tune.ASK_EVERY)
					end
				end)
			end,
			Until = function()
				return hasEnded
			end,
		},
		-- Back to a plain wave: the boss waiting for it to end would come, and the rest after it, under the cases to follow.
		{ Name = "paid", Seconds = 5, Run = command("wave 1") },
	}, function()
		isRacing = false
		Kit.Command("pause reset")
		Kit.Command("pause spawns")
		Kit.Command("event clear")
		Kit.Command("enemy clear")
	end)
	cases[#cases].IsUp = function(): boolean
		return hasEnded
	end
	cases[#cases].Note = function()
		return { HasEnded = hasEnded }
	end
end

-- What an event stood goes with it when every body is cleared (`enemy clear`): its crystals or mounds left standing for good
-- were the user's find (2026-12-27).
local CLEARED = {
	{ Word = "meteor", Folder = "MeteorFx", Pattern = "^MeteorCrystal%d", Seconds = 24 },
	{ Word = "hunt", Folder = "HuntFx", Pattern = "Mound", Seconds = 8 },
}

local function addCleared(cases: { Types.TCase })
	local arena = Workspace:FindFirstChild("Arena")
	for _, event in CLEARED do
		-- The cave's own crystals, in the same folder, stand again as they are cleared: nothing to tell the shower's by.
		if event.Word == "meteor" and arena and arena:FindFirstChild("Bores") then continue end
		local before, stood, left = 0, 0, -1
		local function standing(): number
			local folder = Workspace:FindFirstChild(event.Folder)
			local count = 0
			for _, item in if folder then folder:GetChildren() else {} do
				if string.find(item.Name, event.Pattern) then
					count += 1
				end
			end
			return count
		end
		add(cases, `event/{event.Word} cleared away`, function()
			local why = emptied()
			before, stood, left = standing(), 0, -1
			return why
		end, {
			{
				Name = "come",
				Seconds = event.Seconds,
				Run = command(`event {event.Word}`),
				Each = function()
					stood = math.max(stood, standing() - before)
				end,
			},
			{ Name = "cleared", Seconds = 4, Run = command("enemy clear") },
			{
				Name = "after",
				Seconds = 1,
				Run = function()
					left = math.max(standing() - before, 0)
				end,
			},
		})
		cases[#cases].IsUp = function(): boolean
			return stood > 0
		end
		cases[#cases].Note = function()
			return { Stood = stood, Left = left }
		end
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

-- `text` asked `times` over, a moment apart.
local function commands(text: string, times: number): () -> ()
	return function()
		task.spawn(function()
			for _ = 1, times do
				Kit.Command(text)
				task.wait(Tune.ASK_EVERY)
			end
		end)
	end
end

-- The T-Rex's piece cracked in his ambush, asked again until it is: he takes nothing while he is still coming up.
local function crackPiece()
	local before = MissionsController.State.Done
	task.spawn(function()
		for _ = 1, Tune.CRACK_TRIES do
			Kit.Command("mission crack")
			task.wait(Tune.ASK_EVERY)
			if MissionsController.State.Done > before then return end
		end
	end)
end

-- The mission's next stage, asked for until it comes: while the last one is still leaving the console brings none.
local function nextStage()
	local before = stagesCame
	task.spawn(function()
		for _ = 1, Tune.STAGE_TRIES do
			Kit.Command("mission next")
			task.wait(Tune.ASK_EVERY)
			if stagesCame > before then return end
		end
	end)
end

-- Rescue Bravo whole: for each of the four the key's pieces flown in, the breaker's opening with all its crystal raises,
-- and the trooper's own scene out of it; the four in a fight beside the runner; and the scenes they are all in.
local function bravoSteps(): { Types.TPhase }
	local steps: { Types.TPhase } = {}
	local pieces = breakerTune.PIECES
	for number, who in breakerTune.ORDER do
		local name = bravoOut.NAMES[who]
		local room = if number == #breakerTune.ORDER then Tune.LAST_OUT_ROOM else Tune.OUT_ROOM
		if number > 1 then
			table.insert(steps, { Name = `{name}: carriers`, Seconds = 6, Run = command("mission next") })
		end
		table.insert(steps, {
			Name = `{name}: key`,
			Seconds = pieces * Tune.ASK_EVERY + breakerTune.FLY_SECONDS + 0.5,
			Run = commands("mission fuel", pieces),
		})
		table.insert(steps, { Name = `{name}: opening`, Seconds = breakerTune.OPENS_AT })
		table.insert(steps, { Name = `{name}: out`, Seconds = bravoOut.FREE[who] + room })
	end
	table.insert(steps, {
		Name = "the four in a fight",
		Seconds = 12,
		Run = function()
			task.spawn(Kit.Command, `horde {Tune.CROWD}`)
			fight()
		end,
	})
	-- The rest that takes them home: the group hug first, then its pods and the stall. The four seeing off a teammate who
	-- leaves early (the runner, nobody else is here); and the squad and the four gone home.
	table.insert(steps, {
		Name = "group hug",
		Seconds = bravoHug.AFTER + bravoHug.SECONDS + 1,
		Run = function()
			rest()
			Kit.Command("enemy clear")
			task.spawn(Kit.Command, "rest")
		end,
	})
	table.insert(steps, { Name = "pods and stall", Seconds = 8 })
	table.insert(steps, { Name = "see-off", Seconds = PodCore.EXTRACTION_SECONDS + 1, Run = Kit.Show("SeenOff") })
	table.insert(steps, {
		Name = "all home",
		Seconds = PodCore.HOME_LEAD_SECONDS + PodCore.HOME_SECONDS + 6,
		Run = command("win"),
	})
	return steps
end

-- In the drill's ring with a gun, as its guard stands: it fills by that alone, and digs monsters up while it is quiet.
local ringFuel = 0
local function guardDrill()
	ringFuel = megaDrillShow.Bar.Places[1].Health
	local at, root = goalGuide.Place(), Kit.Root()
	if not at or not root then return end
	local out = (root.Position - at) * Vector3.new(1, 0, 1)
	local way = if out.Magnitude > 0.1 then out.Unit else Vector3.zAxis
	local from = at + way * megaDrillTune.RING * Tune.IN_RING + Vector3.new(0, Tune.STAND, 0)
	Kit.Stand(CFrame.lookAt(from, Vector3.new(at.X, from.Y, at.Z)))
	Kit.Trigger(true)
end

-- What a mission's stage is put through beside its coming, by its console word; one with none here is only ended.
local STAGE_DONE: Types.TPhase = { Name = "done", Seconds = 5, Run = command("mission next") }
local MISSION_STEPS: { [string]: { Types.TPhase } } = {
	bravo = bravoSteps(),
	-- To its last pair, broken with a crowd on the map: the last one's burst takes all of it.
	crystals = {
		{ Name = "first pair broken", Seconds = 5, Run = command("mission next") },
		{ Name = "second pair", Seconds = 8, Run = nextStage },
		{ Name = "second pair broken", Seconds = 5, Run = command("mission next") },
		{ Name = "last pair", Seconds = 8, Run = nextStage },
		{ Name = "crowd in", Seconds = 7, Run = command(`horde {Tune.TURNS_CROWD}`) },
		-- With the boss's bar full, as its kills may fill it in play: he waits for the burst to end. The waves run again
		-- from here (what pauses them holds him too).
		{
			Name = "the last one bursts",
			Seconds = 7,
			Run = function()
				task.spawn(function()
					Kit.Command("mission next")
					Kit.Command("pause reset")
					Kit.Command("boss due")
				end)
			end,
		},
		{
			Name = "its boss comes after it",
			Seconds = sceneSeconds(EStoryScenes.QueenEntrance, Tune.INTRO_SECONDS) + 4,
		},
	},
	drill = {
		{ Name = "guarded in its ring", Seconds = Tune.RING_SECONDS, Run = guardDrill },
		{
			Name = "fuelled",
			Seconds = 4,
			Run = function()
				ringFuel = megaDrillShow.Bar.Places[1].Health - ringFuel
				Kit.Trigger(false)
				task.spawn(Kit.Command, "mission fuel")
			end,
		},
		{ Name = "breaks down", Seconds = 6, Run = command("mission down") },
		STAGE_DONE,
	},
	-- The first ambush is its stage, left to its end: he goes under whole and comes back for the same piece. Two more, then
	-- the three pieces broken off him as the boss.
	trex = {
		{ Name = "comes back", Seconds = 12, Run = nextStage },
		{ Name = "piece cracked", Seconds = 5, Run = crackPiece },
		{ Name = "second ambush", Seconds = 12, Run = nextStage },
		{ Name = "second piece cracked", Seconds = 5, Run = crackPiece },
		{ Name = "third ambush", Seconds = 12, Run = nextStage },
		{ Name = "third piece cracked", Seconds = 5, Run = crackPiece },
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
	MissionsController.OnStageStarted:Connect(function()
		stagesCame += 1
	end)
	for _, mission in DataCore.Missions.Every do
		local word = string.lower(mission.Name)
		if mission.MapName ~= MatchController.MapName then continue end
		if not table.find(Kit.Words(CommandTypes.missionWord), word) then continue end
		local phases: { Types.TPhase } = {
			{ Name = "begin", Seconds = 10, Run = command(`mission {word}`) },
			{ Name = "stage", Seconds = 12 },
		}
		for _, step in MISSION_STEPS[word] or { STAGE_DONE } do
			table.insert(phases, step)
		end
		add(
			cases,
			`mission/{word}`,
			function()
				local why = emptied()
				if why then return why end
				stagesCame = 0
				-- From a wave with no boss's way behind it: one full or a boss's rest
				-- holds every stage back, and a phone's run measured both missions on an empty map (2026-12-26).
				Kit.Command(`wave {Tune.MISSION_WAVE}`)
				Kit.Command("nextwave")
				-- After the jump: the waves it passes call the upgrade pod, and no stage comes with one due.
				Kit.Command("pod clear")
				task.wait(1)
				return nil
			end,
			phases,
			function()
				rest()
				-- Its boss gone, the run is in a rest, which no wave is jumped in and no stage comes in (the drill never came
				-- after the crystals), or it ended on the way home: the next one has a run of its own.
				startOver("restart none")
			end
		)
		-- One whose stage never came measured an empty map: the report says so.
		cases[#cases].IsUp = function(): boolean
			return stagesCame > 0
		end
		cases[#cases].Note = function()
			return { StagesCame = stagesCame, Done = MissionsController.State.Done, RingFuel = ringFuel }
		end
	end
end

-- Each mission's run as it starts for a squad that never beat its boss: the opening scene, the pods down where it showed
-- them, and its first monsters standing there already. Unlike a real join, the scene is made here with nothing of it
-- fetched ahead (its loading screen does that), the match held under black meanwhile.
local function addStarts(cases: { Types.TCase })
	for _, mission in DataCore.Missions.Every do
		if mission.MapName ~= MatchController.MapName or not mission.OpeningScene then continue end
		local hasPlayed = false
		add(cases, `start/{string.lower(mission.Name)}`, emptied, {
			{
				Name = "opening",
				Seconds = sceneSeconds(mission.OpeningScene, 0) + Tune.OPENING_ROOM,
				Run = function()
					hasPlayed = false
					task.spawn(startOver, `restart {string.lower(mission.Name)}`)
				end,
				Until = function()
					if StoryScenesController.IsPlaying() then hasPlayed = true end
					return hasPlayed and not StoryScenesController.IsPlaying()
				end,
			},
			{ Name = "landing", Seconds = 6 },
			{ Name = "first wave", Seconds = 12, Run = fight },
		}, function()
			rest()
			startOver("restart none")
		end)
		cases[#cases].IsUp = function(): boolean
			return hasPlayed
		end
	end
end

-- The sun going down with the way to the boss, and the day back: every step of it moves the sun, and each shadow with it.
local function addSunset(cases: { Types.TCase })
	local hasSunset = false
	for _, mission in DataCore.Missions.Every do
		if mission.MapName == MatchController.MapName and mission.Sunset then hasSunset = true end
	end
	if not hasSunset then return end
	-- Every frame: the run asks for its own day again as it moves on.
	local function to(share: number, seconds: number): () -> ()
		return function()
			missionDusk.Set(share, seconds)
		end
	end
	add(cases, "light/sunset", atCrowd, {
		{ Name = "goes down", Seconds = Tune.DUSK_SECONDS, Each = to(1, Tune.DUSK_SECONDS) },
		{ Name = "dark", Seconds = 3, Each = to(1, Tune.DUSK_SECONDS) },
		{ Name = "day again", Seconds = Tune.DAY_SECONDS, Each = to(0, Tune.DAY_SECONDS) },
	}, to(0, 0))
end

-- Scene `name` by itself, for `seconds`, through the console's `mission scene`.
local function addScene(cases: { Types.TCase }, name: string, seconds: number)
	local hasPlayed = false
	add(cases, `story/{name}`, function()
		hasPlayed = false
		return emptied()
	end, {
		{
			Name = "scene",
			Seconds = seconds,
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

-- The story's scenes on the map they are staged on, and Rescue Bravo's group hug, which is none of EStoryScenes.
local function addStory(cases: { Types.TCase })
	for name, id in EStoryScenes :: { [string]: number } do
		-- (A giant's fall is on him alone, in his own fight.)
		if StoryScenesCore.GiantFall(id) then continue end
		if StoryScenesCore.StageOf(id, MatchController.MapName) then addScene(cases, name, sceneSeconds(id, 0)) end
	end
	if bravoHug.PLACES[MatchController.MapName] then addScene(cases, bravoHug.NAME, bravoHug.SECONDS + 2) end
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

-- The prompt on the screen, the last of them to come up; nil with none.
local promptUp: ProximityPrompt? = nil
ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
	promptUp = prompt
end)
ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
	if promptUp == prompt then promptUp = nil end
end)
local wasTapped = false

-- The held prompt on the screen only tapped, three times over: it says HOLD TO BUY (PromptController).
local function tapPrompt()
	wasTapped = false
	for _ = 1, 3 do
		local prompt = promptUp
		if prompt and prompt.HoldDuration > 0 then
			prompt:InputHoldBegin()
			task.wait(Tune.TAP_SECONDS)
			prompt:InputHoldEnd()
			wasTapped = true
		end
		task.wait(1)
	end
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

-- How long a loaner takes from its call to the hands.
local LOANER_COMING = LoanerCore.FALL_SECONDS + LoanerCore.OPEN_SECONDS + LoanerCore.FLY_SECONDS

-- A squad's four come down at once, each with a weapon of its own: the bench plays alone, so the other three are this
-- player's body under other names, told of as the server's word would be (LoanerController).
local function squadLoaners()
	local character = Players.LocalPlayer.Character
	local root = if character then character:FindFirstChild("HumanoidRootPart") else nil
	if not root then return end

	local floor = (root :: BasePart).Position - Vector3.yAxis * Tune.STAND
	local landAt = TimeCore.GameClock + LoanerCore.FALL_SECONDS
	local mates: { any } = {}
	for index, name in Tune.SQUAD_LOANERS do
		local gun = nil
		for _, data in DataCore.Weapons.All do
			if data.ModelName == name then gun = data end
		end
		if not gun then continue end
		local turn = CFrame.Angles(0, index * math.pi / 2, 0)
		local mate: any = if index == 1
			then Players.LocalPlayer
			else { Name = `Mate{index}`, DisplayName = `Mate{index}`, UserId = -index, Character = character }
		LoanerController.Loans[mate] = {
			Gun = gun,
			At = floor + turn.LookVector * Tune.SQUAD_LOANERS_AWAY,
			LandAt = landAt,
			HeldAt = landAt + LoanerCore.OPEN_SECONDS + LoanerCore.FLY_SECONDS,
		}
		table.insert(mates, mate)
	end
	for _, mate in mates do
		LoanerController.OnChanged:Fire(mate, "Dropped")
	end

	local function tell(change: "Started" | "Ended")
		for _, mate in mates do
			local loan = LoanerController.Loans[mate]
			if not loan then continue end
			if change == "Started" then
				loan.StartedAt = TimeCore.GameClock
				loan.EndsAt = TimeCore.GameClock + LoanerCore.LOW_SECONDS + 1
			else
				loan.EndedAt = TimeCore.GameClock
				loan.Why = LoanerCore.EEnds.Dry
			end
			LoanerController.OnChanged:Fire(mate, change)
		end
	end
	task.delay(LOANER_COMING + 1, function()
		tell("Started")
	end)
	task.delay(LOANER_COMING + LoanerCore.LOW_SECONDS + 2, function()
		tell("Ended")
	end)
end

-- What a loan draws besides its weapon (its fire, its shots' and kills'), taken out of the world and put back by turns while it is
-- in hand, as addTurns does. Its charge is all the time there is.
local function addLoanerTurns(cases: { Types.TCase })
	local folder: Instance? = nil
	local world: Instance? = nil
	local function show(isShown: boolean)
		local drawn = folder
		-- Not nil: loanerFx would make another.
		if drawn then drawn.Parent = if isShown then world else ReplicatedStorage end
	end
	local phases: { Types.TPhase } = {
		{ Name = "coming", Seconds = LOANER_COMING + 0.6, Run = command(`loaner {Tune.LOANERS[1]}`) },
		{ Name = "close in", Seconds = 1, Run = fight },
	}
	for index, isWith in Tune.TURNS do
		table.insert(phases, {
			Name = `turn {index}`,
			Seconds = 0.35,
			Run = function()
				show(isWith)
			end,
		})
		table.insert(phases, { Name = `{if isWith then "with" else "without"} {index}`, Seconds = 1.3 })
	end
	add(
		cases,
		"turns/loaner fire",
		function()
			folder = loanerFx.Folder()
			world = (folder :: Instance).Parent
			return atCrowd()
		end,
		phases,
		function()
			show(true)
			rest()
		end
	)
end

-- GOOBER's loaners from the call to the next one's shape, in a crowd: coming, in hand and shot, its last seconds, dry.
local function addLoaners(cases: { Types.TCase })
	for _, gun in Tune.LOANERS do
		add(cases, `run/loaner {gun}`, atCrowd, {
			{ Name = "coming", Seconds = LOANER_COMING + 0.6, Run = command(`loaner {gun}`) },
			{ Name = "in hand", Seconds = LoanerCore.CHARGE_SECONDS - LoanerCore.LOW_SECONDS, Run = fight },
			{ Name = "running out", Seconds = LoanerCore.LOW_SECONDS },
			{ Name = "dry", Seconds = 4 },
		}, rest)
	end
	-- A loaner by an event: neither waits for the other, and the loaner's charge stands under the event's panel.
	add(cases, "run/loaner by an event", atCrowd, {
		{ Name = "the event comes", Seconds = 5, Run = command("event hunt") },
		{ Name = "loaner coming", Seconds = LOANER_COMING + 0.6, Run = command("loaner lasercannon") },
		{ Name = "loaner in hand", Seconds = LoanerCore.CHARGE_SECONDS - LoanerCore.LOW_SECONDS, Run = fight },
		{ Name = "loaner running out", Seconds = LoanerCore.LOW_SECONDS + 1 },
	}, function()
		Kit.Command("event clear")
		rest()
	end)
	add(cases, "run/loaners of a squad", atCrowd, {
		{ Name = "four coming", Seconds = LOANER_COMING + 0.6, Run = squadLoaners },
		{ Name = "four in hand", Seconds = LoanerCore.LOW_SECONDS + 1.4 },
		{ Name = "four dry", Seconds = 4 },
	}, function()
		for mate in LoanerController.Loans do
			if mate ~= Players.LocalPlayer then LoanerController.Loans[mate] = nil end
		end
	end)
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
	addLoaners(cases)
	addLoanerTurns(cases)
	add(cases, "run/shards", emptied, { { Name = "fly in", Seconds = 4, Run = Kit.Show("Shards") } })
	add(cases, "run/potions drunk", emptied, { { Name = "banner", Seconds = 9, Run = Kit.Show("PotionsDrunk") } })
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
	-- What the match sells, bought: the shows alone, then the meter filled as it is.
	add(cases, "show/heal all", emptied, { { Name = "show", Seconds = 5, Run = Kit.Show("HealedAll") } })
	add(cases, "show/charge now", emptied, {
		{
			Name = "show",
			Seconds = 4,
			Run = function()
				Kit.Show("UltimateBought")()
				task.spawn(Kit.Command, "ult")
			end,
		},
	})
	add(cases, "show/paused", emptied, {
		{ Name = "held", Seconds = 3, Run = Kit.Show("Paused") },
		{ Name = "let go", Seconds = 1.5, Run = Kit.Show("PausedOver") },
	})
	add(cases, "run/gold pack", emptied, { { Name = "show", Seconds = 5, Run = command("goldpack 99999") } })
	add(cases, "run/horde dies to a nuke", atCrowd, { { Name = "nuke", Seconds = 5, Run = command("nuke") } })
	add(cases, "run/down and up", atCrowd, {
		{ Name = "down", Seconds = 5, Run = command("killtest") },
		{ Name = "up", Seconds = 4, Run = command("revive") },
	}, function()
		Kit.Command("revive")
		Kit.Command(`god {SELF} on`)
	end)
	-- A new player's fall alone, in a crowd and to a boss, which leaves the body alone: up again by itself with its blast (NewcomerCore), or the
	-- run would end here.
	local fellAt = 0
	local function falls(name: string, ready: () -> string?, phases: { Types.TPhase })
		add(
			cases,
			name,
			function()
				Kit.Command("newcomer")
				fellAt = os.clock()
				return ready()
			end,
			phases,
			function()
				Kit.Command("newcomer off")
				Kit.Command("nuke")
				guard()
			end
		)
		cases[#cases].IsUp = function(): boolean
			return DownedController.StoodAt > fellAt
		end
		cases[#cases].Note = function()
			return { GoesOn = MatchController.IsRunning }
		end
	end
	falls("run/free revive", atCrowd, {
		{ Name = "down, back up", Seconds = 5, Run = command(`kill {SELF}`) },
		{ Name = "goes on", Seconds = 3 },
	})
	local map = MapsCore.MAPS[MatchController.MapName]
	for key, id in EEnemiesIds :: { [string]: number } do
		if not map or id ~= map.Bosses[1] then continue end
		local kit = DataCore.Enemies.ById[id].Boss
		local entrance =
			sceneSeconds(StoryScenesCore.EntranceOf(kit, MatchController.MapName, false), Tune.INTRO_SECONDS)
		falls("run/free revive, boss", emptied, {
			{ Name = "intro", Seconds = entrance, Run = command(`boss {string.lower(key)}`) },
			{ Name = "down, back up", Seconds = 5, Run = command("execute") },
			{ Name = "goes on", Seconds = 3 },
		})
	end
	add(cases, "run/rest", emptied, {
		{ Name = "pods", Seconds = 12, Run = command("rest") },
		{ Name = "stall", Seconds = 8, Each = Kit.Spin(0.125) },
		{ Name = "potion taken", Seconds = 9, Run = takePotion, Each = watchPotion },
		{
			Name = "relic only tapped",
			Seconds = 5,
			Run = function()
				takeFrom(StallCore.EStands.Relics, 1, tapPrompt)
			end,
		},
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
		return { PotionTaken = isPotionTaken, Tapped = wasTapped, Paid = table.clone(paidFor) }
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
-- With the waves counted the scan is the third's (TutorialCore.COUNTS_WAVES).
if TutorialCore.COUNTS_WAVES then
	for index, stage in TUTORIAL do
		if stage.Step ~= ESteps.More then continue end
		stage.Name = "second wave"
		table.insert(
			TUTORIAL,
			index + 1,
			{ Name = "third wave and scan", Seconds = 60, Step = ESteps.Third, IsFight = true }
		)
		break
	end
end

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
		{ Name = "gems doubled", Seconds = 4, Run = Kit.Show("GemsDoubled") },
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
	"light/",
	"crowd/",
	"wave/",
	"enemy/",
	"mass/",
	"part/",
	"event/",
	"mission/",
	"start/",
	"story/",
	"boss/",
	"deep/",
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
	addRealCrowd(cases)
	addPlaces(cases)
	addWaves(cases)
	addFlashCrowds(cases)
	Common.Screens(cases, { unnamed = true })
	addEnemies(cases)
	addMass(cases)
	addParts(cases)
	addTurns(cases)
	addQuick(cases)
	addStorm(cases)
	addUltimate(cases)
	addAsks(cases)
	Common.Guns(cases, atCrowd, function(word: string)
		Kit.Command(`weapon give {word}`)
	end)
	Common.Abilities(cases, atCrowd, command("ult"))
	Common.Looks(cases, atCrowd)
	Common.Emotes(cases, emptied, 3)
	addEmotes(cases)
	addEvents(cases)
	addDrillRace(cases)
	addCleared(cases)
	addCards(cases)
	addSunset(cases)
	addMissions(cases)
	-- Before the bosses: a run started over forgets who has come, so each comes in its own scene.
	addStarts(cases)
	addStory(cases)
	addBosses(cases)
	addDeep(cases)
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
