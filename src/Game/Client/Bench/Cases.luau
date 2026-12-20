-- The match's cases (GlobalClient/Bench), most of them off the game's own lists through the console's words: the crowd
-- at its sizes and the hit flash on 740 bodies (FlashCrowd), every enemy, gun, ability, look and trick, every event, mission and boss move, the pods, a run's
-- pickups and its end.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local GlobalBench = Players.LocalPlayer.PlayerScripts.GlobalClient.Bench
local Common = require(GlobalBench.Common)
local FlashCrowd = require(script.Parent.FlashCrowd)
local Kit = require(GlobalBench.Kit)
local Types = require(GlobalBench.Types)
local DownedController = require(script.Parent.Parent.Controllers.DownedController)
local EnemiesController = require(script.Parent.Parent.Controllers.EnemiesController)
local MatchController = require(script.Parent.Parent.Controllers.MatchController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)

local Cases = {}

local Tune = table.freeze({
	-- The crowd a gun, an ability and a trick are measured in.
	CROWD = 90,
	CROWDS = table.freeze({ 60, 120, 255 }),
	TYPE_COUNT = 30,
	RUN_WAIT_SECONDS = 60,
	-- A boss's way in with its scene, and one move of its fight.
	INTRO_SECONDS = 10,
	MOVE_SECONDS = 6,
	-- The wave a run is on as it is measured: every type can come.
	GOLD = 100000,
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
	Kit.Command("pause spawns")
	-- Down from the pod.
	task.wait(12)
	Kit.Command("enemy clear")
	Kit.Command(`gold {Tune.GOLD}`)
	local root = Kit.Root()
	home = if root then root.CFrame else nil
	isReady = true
	return nil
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
		local suffix = if crowd.Model then " perf" else ""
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

local function addEnemies(cases: { Types.TCase })
	for key, id in EEnemiesIds :: { [string]: number } do
		local enemy = DataCore.Enemies.ById[id]
		if not enemy or not enemy.Enabled or enemy.IsBoss or enemy.IsProp or enemy.Treasure then continue end
		add(cases, `enemy/{key}`, emptied, {
			{ Name = "arrive", Seconds = 2, Run = command(`enemy spawn {string.lower(key)} {Tune.TYPE_COUNT}`) },
			{ Name = "fight", Seconds = 5 },
			{ Name = "die", Seconds = 2.5, Run = command("nuke") },
		})
	end
end

local function addBosses(cases: { Types.TCase })
	for key, id in EEnemiesIds :: { [string]: number } do
		local boss = DataCore.Enemies.ById[id]
		if not boss or not boss.Enabled or not boss.IsBoss then continue end
		local phases: { Types.TPhase } =
			{ { Name = "intro", Seconds = Tune.INTRO_SECONDS, Run = command(`boss {string.lower(key)}`) } }
		local seen: { [string]: true } = {}
		for _, attack in boss.Attacks do
			local move = string.lower(attack.AnimationName or attack.Kind)
			if seen[move] then continue end
			seen[move] = true
			table.insert(phases, { Name = move, Seconds = Tune.MOVE_SECONDS, Run = command(`bossmove {move}`) })
		end
		table.insert(phases, { Name = "die", Seconds = 8, Run = command("nuke") })
		add(cases, `boss/{key}`, emptied, phases)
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

local function addMissions(cases: { Types.TCase })
	for _, mission in DataCore.Missions.All do
		local word = string.lower(mission.Name)
		if not table.find(Kit.Words(CommandTypes.missionWord), word) then continue end
		add(cases, `mission/{word}`, emptied, {
			{ Name = "begin", Seconds = 10, Run = command(`mission {word}`) },
			{ Name = "stage", Seconds = 12 },
			{ Name = "done", Seconds = 5, Run = command("mission next") },
		}, function()
			Kit.Command("mission clear")
		end)
	end
end

local function addRun(cases: { Types.TCase })
	add(cases, "run/upgrade pod", emptied, {
		{ Name = "fall", Seconds = 8, Run = command(`upgrade {SELF} 2`) },
		{ Name = "stand", Seconds = 3 },
		{ Name = "leave", Seconds = 4, Run = command("pod clear") },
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
	add(cases, "run/gold pack", emptied, { { Name = "show", Seconds = 5, Run = command("goldpack 99999") } })
	add(cases, "run/horde dies to a nuke", atCrowd, { { Name = "nuke", Seconds = 5, Run = command("nuke") } })
	add(cases, "run/down and up", atCrowd, {
		{ Name = "down", Seconds = 5, Run = command("killtest") },
		{ Name = "up", Seconds = 4, Run = command("revive") },
	}, function()
		Kit.Command("revive")
		Kit.Command(`god {SELF} on`)
	end)
	add(cases, "run/rest", emptied, { { Name = "pods", Seconds = 12, Run = command("rest") } })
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

function Cases.Build(): { Types.TCase }
	isReady = false
	local cases: { Types.TCase } = {}
	addCrowds(cases)
	addFlashCrowds(cases)
	Common.Screens(cases, { unnamed = true })
	addEnemies(cases)
	Common.Guns(cases, atCrowd, function(word: string)
		Kit.Command(`weapon give {word}`)
	end)
	Common.Abilities(cases, atCrowd, command("ult"))
	Common.Looks(cases, atCrowd)
	addEvents(cases)
	addMissions(cases)
	addBosses(cases)
	addRun(cases)
	-- Last: the run is over with it.
	add(cases, "end/extract", emptied, { { Name = "ride and results", Seconds = 20, Run = command("win") } })

	return cases
end

return Cases
