-- The arena's console commands. Every one needs the developer permission, which GlobalCommandsService gives by group
-- rank (everybody in Studio and the test places). A command run takes its runner's run off the leaderboards
-- (GlobalCommandsService's hook), and one aimed at other players takes theirs off too (commandTargets).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local AdminService = require(ServerScriptService.GlobalServer.Services.AdminService)
local SaveCommandsService = require(ServerScriptService.GlobalServer.Services.SaveCommandsService)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local BotsService = require(script.Parent.BotsService)
local CharacterService = require(script.Parent.CharacterService)
local ChestsService = require(script.Parent.ChestsService)
local CutsceneService = require(script.Parent.CutsceneService)
local DeepService = require(script.Parent.DeepService)
local DebuffsService = require(script.Parent.DebuffsService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EquipmentDropsService = require(script.Parent.EquipmentDropsService)
local EventsService = require(script.Parent.EventsService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local LoanerService = require(script.Parent.LoanerService)
local MapCrystalsService = require(script.Parent.MapCrystalsService)
local MatchService = require(script.Parent.MatchService)
local MissionsService = require(script.Parent.MissionsService)
local StoryScenesService = require(script.Parent.StoryScenesService)
local NavService = require(script.Parent.NavService)
local OrderProgressService = require(script.Parent.OrderProgressService)
local RelicsService = require(script.Parent.RelicsService)
local RestService = require(script.Parent.RestService)
local RoundService = require(script.Parent.RoundService)
local StallService = require(script.Parent.StallService)
local TutorialService = require(script.Parent.TutorialService)
local TimeService = require(script.Parent.TimeService)
local UpgradesService = require(script.Parent.UpgradesService)
local WeaponPadService = require(script.Parent.WeaponPadService)
local WeaponService = require(script.Parent.WeaponService)
local arenaFloor = require(script.Parent.Parent.Utils.arenaFloor)
local navDebug = require(script.Parent.Parent.Utils.navDebug)
local newcomers = require(script.Parent.Parent.Utils.newcomers)
local passives = require(script.Parent.Parent.Utils.passives)
local relicsHeld = require(script.Parent.Parent.Utils.relicsHeld)
local botFriends = require(ServerScriptService.GlobalServer.Utils.botFriends)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local DeepCore = require(ReplicatedStorage.Shared.Core.DeepCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local LoanerCore = require(ReplicatedStorage.Shared.Core.LoanerCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local StallCore = require(ReplicatedStorage.Shared.Core.StallCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local bravoHug = require(ReplicatedStorage.Shared.Utils.bravoHug)
local OrdersCore = require(ReplicatedStorage.GlobalShared.Core.OrdersCore)
local BotsCore = require(ReplicatedStorage.GlobalShared.Core.BotsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local Components = require(ReplicatedStorage.GlobalShared.ECS.Components)
local World = require(ReplicatedStorage.GlobalShared.ECS.Worlds.World)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EEnemiesIds = require(ReplicatedStorage.Types.Enums.Data.EEnemiesIds)
local EWeaponsIds = require(ReplicatedStorage.Types.Enums.Data.EWeaponsIds)
local ERelicsIds = require(ReplicatedStorage.Types.Enums.Data.ERelicsIds)
local EUpgradesIds = require(ReplicatedStorage.Types.Enums.Data.EUpgradesIds)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local TData = require(ReplicatedStorage.Types.TData)

local args = Conch.args

local CommandsService = {}

local PERMISSION_DEV = "command.dev"
local SPAWN_SPREAD_STUDS = 12
-- Economy.Gold sends a purse as a u32.
local MAX_GOLD = 2 ^ 32 - 1
local MAX_UPGRADE_HANDS = 10
local NAV_DEFAULT_RADIUS = 24
local NAV_MAX_RADIUS = 60
-- The console's word for each mission: its data's Name (Data/Missions).
local MISSION_WORDS: { [string]: string } =
	table.freeze({ crystals = "Crystals", drill = "Drill", trex = "TRex", bravo = "Bravo" })
-- The console's short word for a version of a boss, beside its EEnemiesIds key.
local BOSS_WORDS: { [string]: string } = table.freeze({ broken = "brokentrex", crystal = "crystaltrex" })
-- The console's word for each event: its kind (EventsService's Kinds), the variant picked (Treasure: the enemy's data
-- id), and what the console says when it came or why it might not have.
local EVENT_WORDS: { [string]: { Kind: string, Choice: number?, Came: string, Refused: string } } = {
	gold = {
		Kind = "Treasure",
		Choice = EEnemiesIds.GoldZombie,
		Came = "Gold Enemy on.",
		Refused = "an event is running, the arena is full, or nobody is standing.",
	},
	gem = {
		Kind = "Treasure",
		Choice = EEnemiesIds.GemZombie,
		Came = "Gem Enemy on.",
		Refused = "an event is running, the arena is full, or nobody is standing.",
	},
	totem = {
		Kind = "Totem",
		Came = "Cursed Totem falling.",
		Refused = "an event is running, nobody is standing, or no floor was found.",
	},
	hunt = {
		Kind = "Hunt",
		Came = "Treasure hunt on.",
		Refused = "an event is running, nobody is standing, or too little floor was found.",
	},
	meteor = {
		Kind = "Meteor",
		Came = "Meteor shower on.",
		Refused = "an event is running, or nobody is standing.",
	},
	siege = {
		Kind = "Siege",
		Came = "Crystal Siege falling.",
		Refused = "an event or the upgrade pod is out (or due), nobody stands, the map is still being scanned for open "
			.. "floor (try again in a moment), or no open spot is free.",
	},
	drill = {
		Kind = "Drill",
		Came = "Gem Drill falling.",
		Refused = "an event or the upgrade pod is out (or due), nobody stands, or no floor was found.",
	},
	-- Its Choice lets it come for one player alone (a wave's needs two standing), so it can be tested solo.
	potato = {
		Kind = "Potato",
		Choice = 1,
		Came = "Hot Potato falling.",
		Refused = "an event or the upgrade pod is out (or due), or nobody stands.",
	},
	boulder = {
		Kind = "Boulder",
		Came = "Boulder heaving up.",
		Refused = "an event or the upgrade pod is out (or due), nobody stands, or no open floor was found.",
	},
	crusher = {
		Kind = "Crusher",
		Came = "Crusher falling.",
		Refused = "an event or the upgrade pod is out (or due), nobody stands, or no open floor was found.",
	},
}

-- The id `name` (lowercase, as the console's enums list it) stands for in an ids enum.
local function getIdByName(ids: any, name: string): number?
	for key, id in ids :: { [string]: number } do
		if string.lower(key) == name then return id end
	end

	return nil
end

-- The caller's root and the flowfield enemies walk down to them; either nil when they have no body or none yet.
local function getCallerField(): (BasePart?, NavService.TNavField?)
	local player = commandContext.Player()
	local characterEntity = if player then getCharacterEntityFromPlayer(player) else nil
	if not characterEntity then return nil, nil end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	return root, if instanceId then NavService.CharacterFields[instanceId] else nil
end

local function onOff(isOn: boolean): string
	return if isOn then "paused" else "resumed"
end

local function registerPause()
	Conch.register("pause", {
		permissions = { PERMISSION_DEV },
		description = "Toggle a pause: enemies (frozen in place), spawns, all (the whole match), or reset.",
		arguments = function()
			return CommandTypes.pauseTarget("target", "What to pause (enemies, spawns, all, reset).")
		end,
		callback = function(target: string)
			if target == "enemies" then
				TimeService.SetEnemiesPaused(not TimeCore.IsEnemiesManualPaused)
				commandContext.Log("normal", `Enemies {onOff(TimeCore.IsEnemiesManualPaused)}.`)
			elseif target == "spawns" then
				RoundService.IsSpawningPaused = not RoundService.IsSpawningPaused
				commandContext.Log("normal", `Spawns {onOff(RoundService.IsSpawningPaused)}.`)
			elseif target == "all" then
				TimeService.SetManualPause(not TimeCore.IsManualPaused)
				commandContext.Log("normal", `Match {onOff(TimeCore.IsManualPaused)}.`)
			elseif target == "reset" then
				TimeService.SetEnemiesPaused(false)
				TimeService.SetManualPause(false)
				RoundService.IsSpawningPaused = false
				commandContext.Log("normal", "All pauses reset.")
			end
		end,
	})
end

-- The crowd's tactics only (EnemyMovementService.SetDifficulty): a Studio run has no lobby to pick a difficulty in.
-- The run's own difficulty, its health and its records stay as they were.
local function registerTactics()
	Conch.register("tactics", {
		permissions = { PERMISSION_DEV },
		description = "Make the crowd hunt as cleverly as a difficulty does (normal, hard, nightmare, hell).",
		arguments = function()
			return CommandTypes.difficulty("difficulty", "The difficulty whose tactics the crowd uses.")
		end,
		callback = function(name: string)
			for _, difficulty in MapsCore.DIFFICULTIES do
				if string.lower(difficulty) ~= name then continue end
				EnemyMovementService.SetDifficulty(difficulty)
				commandContext.Log("normal", `The crowd hunts as on {difficulty}.`)
				return
			end
			commandContext.Log("error", `Unknown difficulty: {name}`)
		end,
	})
end

local function registerTimeScale()
	Conch.register("timescale", {
		permissions = { PERMISSION_DEV },
		description = "Change the match's time scale, on every side.",
		arguments = function()
			return args.overload({
				{
					description = "Set the time scale",
					arguments = { CommandTypes.timeScale("scale", "The time scale (0 to inf).") },
				},
				{
					description = "Reset the time scale to 1",
					arguments = { args.literal("reset") },
				},
			})
		end,
		callback = function(value: number | string)
			local scale = if value == "reset" then 1 else math.max(value :: number, 0)
			TimeService.SetTimeScale(scale)
			commandContext.Log("normal", `Time scale set to {scale}.`)
		end,
	})
end

-- A boss as a boss wave brings it: on its stage, with its intro, and with the first boss wave's health for the players
-- in the server, so the fight tested is the fight played. Outside a round, so no wave's clear waits on its kill, and
-- nothing else pours in while it is up (RoundService.HoldForBoss).
local function registerBoss()
	Conch.register("boss", {
		permissions = { PERMISSION_DEV },
		description = "Bring a boss on as its wave does: its stage, its intro, its fight.",
		arguments = function()
			return CommandTypes.bossName(
				"name",
				"The boss; due: the run's own, its bar full now; fall: the boss up dies, a giant too."
			)
		end,
		callback = function(name: string)
			if name == "due" then
				local isFilled = RoundService.FillWay()
				commandContext.Log(
					if isFilled then "normal" else "error",
					if isFilled
						then "The boss's bar is full: he comes once nothing holds him."
						else "No run is on, or its boss is due or up already."
				)
				return
			end
			if name == "fall" then
				local player = commandContext.Player()
				local isDone = player ~= nil and BossService.Fell(player)
				commandContext.Log(
					if isDone then "normal" else "error",
					if isDone then "The boss falls." else "No boss up."
				)
				return
			end
			local dataId = getIdByName(EEnemiesIds, BOSS_WORDS[name] or name)
			if not dataId then
				commandContext.Log("error", `Unknown enemy: {name}`)
				return
			end
			-- The scene playing gives the camera back as it ends: an intro begun under it is cut there, its bars and its
			-- black left on the screen.
			if CutsceneService.IsPlaying() then
				commandContext.Log("error", "Not during a scene: try again once it is over.")
				return
			end
			-- A giant (DeepCore) as his own wave brings him, every other boss as the first.
			local healthScale = RoundCore.GetBossHealthScale(DeepCore.WaveOf(dataId), #Players:GetPlayers())
			local enemyEntity = BossIntroService.Arrive(dataId, healthScale)
			if not enemyEntity then
				commandContext.Log("error", "Nowhere to stage it: nobody standing, or no floor round them.")
				return
			end
			RoundService.HoldForBoss(enemyEntity)

			commandContext.Log("normal", `{DataCore.Enemies.ById[dataId].Name} is coming.`)
		end,
	})
end

-- Any of a boss's moves on demand, to see and tune each one.
local function registerBossMove()
	Conch.register("bossmove", {
		permissions = { PERMISSION_DEV },
		description = "Make the boss up take a move next. T-Rex: chomp, tailsweep, stomp, quake, charge, barrage, barrage4, dive, summon. Spider: scythecross, scytheflurry, impale, impale2, pounce, webvolley, webvolley5, webstorm, brood. Red Queen: eggburst, haul.",
		arguments = function()
			return CommandTypes.bossMove("move", "The move: its clip's name or its kind.")
		end,
		callback = function(move: string)
			local count = BossService.ForceNext(move)
			commandContext.Log(
				if count > 0 then "normal" else "error",
				if count > 0 then `Next move: {move}.` else "No boss up that has that move."
			)
		end,
	})
end

-- Killed by the boss up as its own blow would kill: its execution, and `revive` in time for the escape.
local function registerExecute()
	Conch.register("execute", {
		permissions = { PERMISSION_DEV },
		description = "Die to the boss up as to its own blow, to see its execution; `revive` before its bite breaks you out.",
		arguments = function() end,
		callback = function()
			local player = commandContext.Player()
			if not player then return end
			local isDone = BossService.Execute(player)
			commandContext.Log(
				if isDone then "normal" else "error",
				if isDone then "Killed by the boss. `revive` before the bite to escape." else "No boss up, or no body."
			)
		end,
	})
end

local function registerEnemy()
	Conch.register("enemy", {
		permissions = { PERMISSION_DEV },
		description = "Spawn enemies around you, or clear every enemy.",
		arguments = function()
			return args.overload({
				{
					description = "Spawn enemies around you",
					arguments = {
						args.literal("spawn"),
						CommandTypes.enemyName("name", "The enemy to spawn."),
						args.optional(CommandTypes.count("amount", "How many (default 1).")),
						args.optional(args.boolean("random", "Anywhere in the arena instead of round you.")),
					},
				},
				{
					description = "Remove every enemy",
					arguments = { args.literal("clear") },
				},
			})
		end,
		callback = function(action: string, name: string?, amount: number?, isRandom: boolean?)
			if action == "clear" then
				EnemiesService.ClearAll()
				commandContext.Log("normal", "Cleared every enemy.")
				return
			end

			local dataId = getIdByName(EEnemiesIds, name :: string)
			if not dataId then
				commandContext.Log("error", `Unknown enemy: {name}`)
				return
			end
			local rootPart, field = getCallerField()
			if not rootPart then
				commandContext.Log("error", "No character to spawn around.")
				return
			end

			-- Spawned outside a round: no round counts them, so they never hold a wave open.
			local origin = rootPart.Position
			local spawned = 0
			for _ = 1, amount or 1 do
				local at: vector? = nil
				if isRandom then
					at = arenaFloor.Random(field)
				else
					local x = origin.X + math.random(-SPAWN_SPREAD_STUDS, SPAWN_SPREAD_STUDS)
					local z = origin.Z + math.random(-SPAWN_SPREAD_STUDS, SPAWN_SPREAD_STUDS)
					local floorY = ArenaCore.GetFloorY(x, z, origin.Y)
					at = if floorY then vector.create(x, floorY, z) else nil
				end
				if at and EnemiesService.Spawn(dataId, at) then
					spawned += 1
				end
			end

			if spawned == 0 then
				commandContext.Log("error", "None came: the arena is full, or there is no floor round you.")
				return
			end
			commandContext.Log("normal", `Spawned {DataCore.Enemies.ById[dataId].Name} x{spawned}.`)
		end,
	})
end

local function registerWeapon()
	Conch.register("weapon", {
		permissions = { PERMISSION_DEV },
		description = "Put a weapon in a player's hands for this run (the lobby gives them for good, clears and skins them).",
		arguments = function()
			local overloads = {}
			-- `hold` is the older word for the same thing.
			for index, verb in { "give", "hold" } do
				overloads[index] = {
					description = "Put a weapon in a player's hands",
					arguments = {
						args.literal(verb),
						CommandTypes.weaponName("name", "The weapon."),
						CommandTypes.whoOrYou(),
					},
				}
			end
			return args.overload(overloads)
		end,
		callback = function(_: string, name: string, who: string?)
			local gunId = getIdByName(EWeaponsIds, name)
			local gun = if gunId then DataCore.Weapons.ById[gunId] else nil
			if not gunId or not gun then
				commandContext.Log("error", `Unknown weapon: {name}`)
				return
			end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end

			local armed = {}
			for _, player in targets do
				if WeaponService.Equip(player, gunId) then table.insert(armed, player) end
			end
			if #armed == 0 then
				commandContext.Log("error", `Nobody took the {gun.Name}: they have no body yet.`)
				return
			end
			commandContext.Log("normal", `Gave the {gun.Name} to {commandTargets.Names(armed)}.`)
		end,
	})
end

-- `order <daily|weekly|all>` finishes the board's orders as if played, so their notices come up in the HUD.
local function registerOrder()
	Conch.register("order", {
		permissions = { PERMISSION_DEV },
		description = "Complete a player's daily or weekly orders, or both, and show their notices.",
		arguments = function()
			return CommandTypes.orderBoardOrAll("board", "Daily, weekly, or all."), CommandTypes.whoOrYou()
		end,
		callback = function(target: string, who: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local boards = {}
			for _, kind in OrdersCore.BOARDS do
				if target == "all" or string.lower(kind) == target then table.insert(boards, kind) end
			end

			local finished = 0
			for _, player in targets do
				finished += #OrderProgressService.Complete(player, boards)
			end
			if finished == 0 then
				commandContext.Log("error", `No orders left to finish for {commandTargets.Names(targets)}.`)
				return
			end
			commandContext.Log(
				"normal",
				`Finished {commandContext.Count(finished, "order")} for {commandTargets.Names(targets)}.`
			)
		end,
	})
end

-- Takes up to `gold` run Gold from each of `targets`.
local function takeGold(targets: { Player }, gold: number)
	local poorer = {}
	local taken = 0
	for _, player in targets do
		local amount = math.min(gold, EconomyService.GetGold(player))
		if amount <= 0 then continue end
		EconomyService.TrySpendGold(player, amount, EEconomySources.Console)
		taken += amount
		table.insert(poorer, player)
	end
	if #poorer == 0 then
		commandContext.Log("error", `No Gold to take from {commandTargets.Names(targets)}.`)
		return
	end
	commandContext.Log("normal", `Took {commandContext.Number(taken)} Gold from {commandTargets.Names(poorer)}.`)
end

local function registerGold()
	Conch.register("gold", {
		permissions = { PERMISSION_DEV },
		description = "Give run Gold: to you, a player, several or all. Below 0 takes it.",
		arguments = function()
			return CommandTypes.amount("amount", "How much Gold to add."), CommandTypes.whoOrYou()
		end,
		callback = function(amount: number, who: string?)
			local gold = commandContext.WholeAmount(math.abs(amount))
			if not gold then return end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			if amount < 0 then
				takeGold(targets, gold)
				return
			end

			for _, player in targets do
				local room = MAX_GOLD - EconomyService.GetGold(player)
				EconomyService.AddGold(player, math.min(gold, room), EEconomySources.Console)
			end
			commandContext.Log("normal", `Gave {commandContext.Number(gold)} Gold to {commandTargets.Names(targets)}.`)
		end,
	})
end

-- The Gold packs' grant without the purchase (MatchService.GrantGold), for seeing its show.
local function registerGoldPack()
	Conch.register("goldpack", {
		permissions = { PERMISSION_DEV },
		description = "Give a Gold pack's Gold as if it had been bought, with its show.",
		arguments = function()
			return CommandTypes.goldPack("amount", "How much Gold the pack holds (1000 and 99999 are the two sold)."),
				CommandTypes.whoOrYou()
		end,
		callback = function(amount: number, who: string?)
			local gold = commandContext.WholeAmount(amount)
			if not gold then return end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end

			for _, player in targets do
				local room = MAX_GOLD - EconomyService.GetGold(player)
				MatchService.GrantGold(player, math.min(gold, room), EEconomySources.Console)
			end
			commandContext.Log(
				"normal",
				`Gold pack of {commandContext.Number(gold)} given to {commandTargets.Names(targets)}.`
			)
		end,
	})
end

-- Any of the run's events now, as a wave brings it (EventsService): one command for them all, the kind named. A Gold or
-- Gem Zombie near the party with its loot for the wave, the Cursed Totem warned on the floor near it, the treasure
-- hunt's mounds rising round it, the meteor shower falling on it, the Gem Drill dropped near it, the Crusher, or the
-- Boulder Run.
local function registerEvent()
	Conch.register("event", {
		permissions = { PERMISSION_DEV },
		description = "Start one of the run's events now, as a wave brings it: gold, gem, totem, hunt, meteor, drill, potato, crusher, boulder or siege; clear ends the one running.",
		arguments = function()
			return CommandTypes.eventKind(
				"kind",
				"gold, gem, totem, hunt, meteor, drill, potato, crusher, boulder or siege; clear ends the one running."
			)
		end,
		callback = function(word: string)
			if word == "clear" then
				local cleared = EventsService.Clear()
				commandContext.Log(
					if cleared then "normal" else "error",
					if cleared then `{cleared} event ended.` else "No event was running."
				)
				return
			end
			local event = EVENT_WORDS[word]
			if not event then return end
			local isStarted, why = EventsService.Start(event.Kind, event.Choice)
			if not isStarted then
				commandContext.Log("error", `None came: {why or event.Refused}`)
				return
			end

			commandContext.Log("normal", event.Came)
		end,
	})
end

-- The run's mission (MissionsService): takes one on now, brings its next stage or ends the one on as done, or takes it off;
-- or plays one of the story's scenes (StoryScenesService), whatever mission the run has.
local function registerMission()
	Conch.register("mission", {
		permissions = { PERMISSION_DEV },
		description = "Give the run a mission now (crystals, drill, bravo, trex). next ends the stage on as done, or brings the next one; clear takes the mission off; fuel and down fill a cell of the mission's drill (or bring a piece of the breaker's key) or break it down; crack cracks the T-Rex's next piece of armor, or breaks it off as the boss; scene <name> plays a story scene; armor makes your next completed mission give a piece for sure.",
		arguments = function()
			return CommandTypes.missionWord(
				"mission",
				"crystals, drill, bravo or trex; next for its next stage; clear takes it off; fuel or down for its drill (fuel: a piece for the breaker); crack for the T-Rex's armor; scene and its name; armor for a sure piece."
			),
				args.optional(CommandTypes.storyScene("scene", "With scene: which one."))
		end,
		callback = function(word: string, scene: string?)
			if word == "scene" then
				local refused = if not scene
					then "Which scene?"
					elseif scene == string.lower(bravoHug.NAME) then RestService.ShowHug()
					else StoryScenesService.Play(scene)
				commandContext.Log(if refused then "error" else "normal", refused or `Playing {scene}.`)
				return
			end
			if word == "crack" then
				local did = MissionsService.CrackArmor()
				commandContext.Log(
					if did then "normal" else "error",
					did or "The run is not on the T-Rex's mission, or it is not out (`mission next` brings it)."
				)
				return
			end
			if word == "clear" then
				local isCleared = MissionsService.Clear()
				commandContext.Log(
					if isCleared then "normal" else "error",
					if isCleared then "The run has no mission now." else "The run has no mission."
				)
				return
			end
			if word == "next" then
				local did = MissionsService.Next()
				commandContext.Log(if did then "normal" else "error", did or "The run has no mission left to do.")
				return
			end
			if word == "fuel" or word == "down" then
				local did = if word == "fuel" then MissionsService.FuelDrill() else MissionsService.BreakDrill()
				commandContext.Log(
					if did then "normal" else "error",
					if not did
						then "No drill of the mission's is running."
						elseif word == "fuel" then "One cell of fuel."
						else "The drill broke down."
				)
				return
			end
			if word == "armor" then
				local player = commandContext.Player()
				if not player then return end
				EquipmentDropsService.MakeSure(player)
				commandContext.Log("normal", "Your next completed mission gives a piece of Bravo's armor you lack.")
				return
			end
			local name = MISSION_WORDS[word]
			if not name then return end
			if not MissionsService.Begin(name) then
				commandContext.Log("error", "No run is on.")
				return
			end
			commandContext.Log("normal", "Mission on: its first stage comes as soon as no boss is out.")
		end,
	})
end

local function registerSiege()
	Conch.register("siege", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself this many crystals in the Crystal Siege standing and end it now as held: 12 a Wooden Chest, 28 Rare, 50 Epic, 80 Legendary.",
		arguments = function()
			return CommandTypes.crystals("crystals", "Your crystals (12 Wooden, 28 Rare, 50 Epic, 80 Legendary).")
		end,
		callback = function(souls: number)
			local player = commandContext.Player()
			if not player then return end
			if not EventsService.WinSiege(player, math.max(math.floor(souls), 0)) then
				commandContext.Log("error", "No Crystal Siege is standing (event siege brings one).")
				return
			end
			commandContext.Log("normal", `Crystal Siege held with {math.floor(souls)} crystals.`)
		end,
	})
end

local function registerChest()
	Conch.register("chest", {
		permissions = { PERMISSION_DEV },
		description = "Put a chest for sale on the map now (1 Wooden, 2 Rare, 3 Epic, 4 Legendary; none rolls it), in front of you or somewhere on the map.",
		arguments = function()
			return args.optional(
				CommandTypes.chestGrade("grade", "1 Wooden, 2 Rare, 3 Epic, 4 Legendary (default: rolled).")
			),
				args.optional(args.boolean("here", "In front of you instead of somewhere on the map."))
		end,
		callback = function(grade: number?, isHere: boolean?)
			local player = commandContext.Player()
			if not player then return end
			local picked = if grade then math.clamp(math.floor(grade), 1, 4) else nil
			if not ChestsService.Place(picked, if isHere then player else nil) then
				commandContext.Log("error", "No floor was found for a chest (or you are down).")
				return
			end
			commandContext.Log("normal", "Chest placed.")
		end,
	})
end

-- GOOBER's loaners (LoanerService) without waiting for their wave: one for the runner, or everybody's as their wave brings
-- them.
local function registerLoaner()
	Conch.register("loaner", {
		permissions = { PERMISSION_DEV },
		description = "GOOBER's loaners: `loaner` sends you the one he has for you now, `loaner <weapon>` that weapon, `loaner next` everybody's, as their wave brings them.",
		arguments = function()
			return args.overload({
				{
					description = "Everybody's next one comes now, as its wave brings it",
					arguments = { args.literal("next") },
				},
				{
					description = "One comes to you now",
					arguments = {
						args.optional(
							CommandTypes.weaponName("weapon", "The weapon (default: the one he has for you).")
						),
					},
				},
			})
		end,
		callback = function(word: string?)
			if not LoanerCore.IsOut() then
				commandContext.Log("error", "The live game has no loaners yet (LoanerCore.IS_LIVE).")
				return
			end
			if word == "next" then
				local count, why = LoanerService.ComeNow()
				commandContext.Log(
					if count > 0 then "normal" else "error",
					if count > 0
						then `{commandContext.Count(count, "loaner")} on the way down.`
						else `None came: {why or "nobody stands."}`
				)
				return
			end
			local player = commandContext.Player()
			if not player then return end
			local gunId = if word then getIdByName(EWeaponsIds, string.lower(word)) else nil
			local gun = if gunId then DataCore.Weapons.ById[gunId] else nil
			if word and not gun then
				commandContext.Log("error", `Unknown weapon: {word}`)
				return
			end
			local sent, why = LoanerService.Give(player, gun)
			commandContext.Log(
				if sent then "normal" else "error",
				if sent then `The {sent.Name} is on its way down.` else `None came: {why or "no room."}`
			)
		end,
	})
end

-- Bots for the run going on (BotsService), as the lobby's ADD BOT draws them: the runner's friends, then the recruits.
local function registerBots()
	Conch.register("bots", {
		permissions = { PERMISSION_DEV },
		description = "The party's bots: `bots 3` brings three down now (the friends you play with the most, or recruits with none left), in place of any there are; `bots 0` sends them away. `bots 3 bravo` brings Bravo's own.",
		arguments = function()
			return args.number("count", `How many (0 to {BotsCore.MOST}).`), args.optional(args.literal("bravo"))
		end,
		callback = function(count: number, bravo: string?)
			local player = commandContext.Player()
			if not player then return end
			if RoundService.State == RoundService.ERoundState.Idle then
				commandContext.Log("error", "No run is on.")
				return
			end
			botFriends.FetchAsync(player)
			-- The run may be over by now, or they gone.
			if RoundService.State == RoundService.ERoundState.Idle or not player.Parent then return end
			local mission = MissionsService.ChosenName()
			local bots: { BotsCore.TBot } = {}
			for index = 1, math.clamp(math.floor(count), 0, BotsCore.MOST) do
				bots[index] = botFriends.Draw(player, bots, mission, bravo ~= nil) :: BotsCore.TBot
			end
			BotsService.SetParty(bots)
			BotsService.Land()
			if BotsService.Count() < #bots then
				commandContext.Log("error", "Bots are switched off (the switch Systems, Bots).")
				return
			end
			commandContext.Log(
				"normal",
				if #bots > 0 then `{commandContext.Count(#bots, "bot")} on the way down.` else "No bots."
			)
		end,
	})
end

local function registerPad()
	Conch.register("pad", {
		permissions = { PERMISSION_DEV },
		description = "The weapon pads: `pad climb` moves your offer on to the next better weapon, `pad buy` gives you the one offered as if you had paid for it.",
		arguments = function()
			return CommandTypes.padAction("what", "climb or buy")
		end,
		callback = function(what: string)
			local player = commandContext.Player()
			if not player then return end
			local isBuy = what == "buy"
			if not isBuy and what ~= "climb" then
				commandContext.Log("error", "pad climb or pad buy.")
				return
			end
			local gun = if isBuy then WeaponPadService.GiveOffer(player) else WeaponPadService.Climb(player)
			if not gun then
				commandContext.Log(
					"error",
					"The pads offer you nothing: none are down yet, or you have nothing better to buy."
				)
				return
			end
			commandContext.Log(
				"normal",
				if isBuy then `{gun.Name} is yours for this run.` else `The pads offer you the {gun.Name}.`
			)
		end,
	})
end

local function registerShop()
	Conch.register("shop", {
		permissions = { PERMISSION_DEV },
		description = "The trader robot's stall (open it with `rest`): `shop chest` gives you the Mythic Chest as if you had paid for it, `shop charge` a random ability under your Gold (a copy of one you hold stacks on it; three different ones at most).",
		arguments = function()
			return CommandTypes.shopAction("what", "chest or charge")
		end,
		callback = function(what: string)
			local player = commandContext.Player()
			if not player then return end
			if what == "chest" then
				StallService.GiveChest(player)
				commandContext.Log("normal", "The Mythic Chest is flying to you.")
				return
			end
			local pool = StallCore.ABILITIES_SOLD
			local ability = pool[math.random(1, #pool)]
			if not AbilityService.GiveCharge(player, ability) then
				commandContext.Log("error", `You hold three abilities already: no room for {ability.Name}.`)
				return
			end
			commandContext.Log("normal", `{ability.Name} is under your Gold.`)
		end,
	})
end

local function registerUlt()
	Conch.register("ult", {
		permissions = { PERMISSION_DEV },
		description = "Fill the ultimate's meter: yours, a player's, or everybody's.",
		arguments = CommandTypes.whoOrYou,
		callback = function(who: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			for _, player in targets do
				AbilityService.FillUltimate(player)
			end
			commandContext.Log("normal", `Ultimate ready for {commandTargets.Names(targets)}.`)
		end,
	})
end

-- `cooldowns off` sets casts free of cost and cooldown, the ultimate full again as soon as it is over, until they leave
-- or `cooldowns on`.
local function registerCooldowns()
	Conch.register("cooldowns", {
		permissions = { PERMISSION_DEV },
		description = "Abilities with no cooldowns and no cost, and the ultimate always full (off), or as normal (on).",
		arguments = function()
			return CommandTypes.onOff("state", "off: none. on: as normal."), CommandTypes.whoOrYou()
		end,
		callback = function(state: string, who: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local isFree = state == "off"
			for _, player in targets do
				AbilityService.SetCooldownFree(player, isFree)
			end
			local names = commandTargets.Names(targets)
			commandContext.Log("normal", if isFree then `No cooldowns for {names}.` else `Cooldowns back for {names}.`)
		end,
	})
end

-- The map's own crystals (MapCrystalsService).
local function registerCrystals()
	Conch.register("crystals", {
		permissions = { PERMISSION_DEV },
		description = "The map's crystals: break them all, or grow the broken ones back.",
		arguments = function()
			return CommandTypes.crystalAction("action", "break or grow.")
		end,
		callback = function(action: string)
			if not MapCrystalsService.HasAny() then
				commandContext.Log("error", "This map has no crystals.")
				return
			end
			if action == "break" then
				MapCrystalsService.BreakAll()
			else
				MapCrystalsService.GrowAll()
			end
			commandContext.Log(
				"normal",
				if action == "break" then "Every crystal breaks." else "The crystals grow back."
			)
		end,
	})
end

local function registerGod()
	Conch.register("god", {
		permissions = { PERMISSION_DEV },
		description = "God mode (nothing hurts them) for you, a player or all: on, off, or switched over.",
		arguments = function()
			return CommandTypes.whoOrYou(),
				args.optional(CommandTypes.onOff("state", "on or off. Default: the other one."))
		end,
		callback = function(who: string?, state: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local isGod = false
			for _, player in targets do
				isGod = if state then state == "on" else not CharacterService.IsGod(player)
				CharacterService.SetGod(player, isGod)
			end
			-- Several switched over at once may each go their own way.
			local word = if not state and #targets > 1 then "switched" elseif isGod then "on" else "off"
			commandContext.Log("normal", `God mode {word} for {commandTargets.Names(targets)}.`)
		end,
	})
end

-- Full health for whoever is standing; a downed player needs `revive`.
local function registerHeal()
	Conch.register("heal", {
		permissions = { PERMISSION_DEV },
		description = "Heal a standing player to full health: you, a name, or all.",
		arguments = CommandTypes.whoOrYou,
		callback = function(who: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local healed = {}
			for _, player in targets do
				if not CharacterService.IsAlive(player) then continue end
				local characterEntity = getCharacterEntityFromPlayer(player)
				if not characterEntity then continue end
				local max = World:get(characterEntity, Components.MaxHealth)
				if not max then continue end
				CharacterService.Heal(characterEntity, max)
				table.insert(healed, player)
			end
			if #healed == 0 then
				commandContext.Log("error", "Nobody standing to heal. Use revive for who is down.")
				return
			end
			commandContext.Log("normal", `Healed {commandTargets.Names(healed)} to full health.`)
		end,
	})
end

-- Down as a blow would down them: the body falls to bricks, and the run goes on (or ends, if nobody is left standing).
local function registerKill()
	Conch.register("kill", {
		permissions = { PERMISSION_DEV },
		description = "Down a player: you, a name, or all.",
		arguments = CommandTypes.whoOrYou,
		callback = function(who: string?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local downed = {}
			for _, player in targets do
				local characterEntity = getCharacterEntityFromPlayer(player)
				if not characterEntity or not CharacterService.IsAlive(player) then continue end
				table.insert(downed, player)
				CharacterService.Kill(characterEntity)
			end
			if #downed == 0 then
				commandContext.Log("error", "Nobody standing to down.")
				return
			end
			commandContext.Log("normal", `Downed {commandTargets.Names(downed)}.`)
		end,
	})
end

-- Down without ending the run, even alone, to see being down (spectating, the plate, REVIVE) until `revive`.
local function registerKillTest()
	Conch.register("killtest", {
		permissions = { PERMISSION_DEV },
		description = "Go down without ending the run, even alone; `revive` brings you back.",
		arguments = function() end,
		callback = function()
			local player = commandContext.Player()
			if not player then return end
			local characterEntity = getCharacterEntityFromPlayer(player)
			if not characterEntity then return end
			MatchService.HoldDown(player)
			CharacterService.Kill(characterEntity)
			commandContext.Log("normal", "Down (the run goes on). `revive` to come back.")
		end,
	})
end

-- A run as one of a new player's first, for whoever is long past theirs.
local function registerNewcomer()
	Conch.register("newcomer", {
		permissions = { PERMISSION_DEV },
		description = "This run as one of your first 3: softer waves 3 to 9 and one free revive. `newcomer off` ends it.",
		arguments = function()
			return Conch.args.optional(Conch.args.literal("off"))
		end,
		callback = function(off: string?)
			local player = commandContext.Player()
			if not player then return end
			newcomers.Set(player, off == nil)
			commandContext.Log("normal", if off then "An ordinary run." else "A new player's run, from the next wave.")
		end,
	})
end

-- Back up as a wave's end or a bought revive brings a player: rebuilt where the body fell.
local function registerRevive()
	Conch.register("revive", {
		permissions = { PERMISSION_DEV },
		description = "Revive a downed player: you, a name, or all. Under the results, the bought revive: the whole squad.",
		arguments = CommandTypes.whoOrYou,
		callback = function(who: string?)
			-- The squad wiped: what the results' REVIVE does, every blast with it.
			local runner = commandContext.Player()
			if runner and MatchService.ReviveSquad(runner) then
				commandContext.Log("normal", "Reviving the squad, as the results' REVIVE does.")
				return
			end
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local raised = {}
			for _, player in targets do
				if CharacterService.IsAlive(player) then continue end
				task.spawn(CharacterService.Revive, player)
				table.insert(raised, player)
			end
			if #raised == 0 then
				commandContext.Log("error", "Nobody is down.")
				return
			end
			commandContext.Log("normal", `Reviving {commandTargets.Names(raised)}.`)
		end,
	})
end

-- A hand of upgrade cards without clearing a wave, for seeing the pick: the upgrade pod is called for it at once (or
-- takes it if one is open). Only during a run.
-- The upgrade pod out or due cleared at once (its hands picked at random, as its time running out does), so an event
-- that cannot share the match with it can be started.
local function registerPod()
	Conch.register("pod", {
		permissions = { PERMISSION_DEV },
		description = "Clear the upgrade pod: pick the hands on it at random, send it off, and call no pod due.",
		arguments = function()
			return args.literal("clear")
		end,
		callback = function()
			local isCleared = UpgradesService.PickAll()
			commandContext.Log(
				if isCleared then "normal" else "error",
				if isCleared then "Upgrade pod cleared." else "No pod was out or due."
			)
		end,
	})
end

local function registerUpgrade()
	Conch.register("upgrade", {
		permissions = { PERMISSION_DEV },
		description = "Owe a player hands of upgrade cards and call the upgrade pod down.",
		arguments = function()
			return CommandTypes.whoOrYou(), args.optional(CommandTypes.count("hands", "How many hands (default 1)."))
		end,
		callback = function(who: string?, count: number?)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local hands = math.clamp(math.floor(count or 1), 1, MAX_UPGRADE_HANDS)
			for _, player in targets do
				UpgradesService.Grant(player, hands)
			end
			commandContext.Log(
				"normal",
				`{commandContext.Count(hands, "hand")} of upgrades for {commandTargets.Names(targets)}: the upgrade pod brings them.`
			)
		end,
	})
end

-- Relics given, taken or cleared by hand (PlanRelics.md), each given one flying out over its player as a found one does,
-- so its show is seen. `random` rolls one as the treasure hunt's chest does.
local function registerRelic()
	Conch.register("relic", {
		permissions = { PERMISSION_DEV },
		description = "Give, take or clear run relics.",
		arguments = function()
			return args.overload({
				{
					description = "Give copies of a relic (or a random one, as the hunt's chest rolls)",
					arguments = {
						args.literal("give"),
						CommandTypes.relicOrRandom("name", "The relic, or random."),
						args.optional(CommandTypes.count("copies", "How many copies (default 1).")),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Take every copy of a relic",
					arguments = {
						args.literal("take"),
						CommandTypes.relicName("name", "The relic."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Take every relic",
					arguments = {
						args.literal("clear"),
						CommandTypes.whoOrYou(),
					},
				},
			})
		end,
		callback = function(action: string, nameOrWho: string?, copiesOrWho: any?, who: string?)
			if action == "clear" then
				local targets = commandTargets.Of(nameOrWho)
				if #targets == 0 then return end
				for _, player in targets do
					for _, relic in DataCore.Relics.Every do
						RelicsService.Take(player, relic)
					end
				end
				commandContext.Log("normal", `Cleared the relics of {#targets} player(s).`)
				return
			end

			local isRandom = nameOrWho == "random"
			local relicId = if isRandom then nil else getIdByName(ERelicsIds, nameOrWho :: string)
			local named = if relicId then DataCore.Relics.ById[relicId] else nil
			if not isRandom and not named then
				commandContext.Log("error", `Unknown relic: {nameOrWho}`)
				return
			end
			if action == "take" then
				local targets = commandTargets.Of(if type(copiesOrWho) == "string" then copiesOrWho else nil)
				if #targets == 0 then return end
				for _, player in targets do
					RelicsService.Take(player, named :: TData.TRelic)
				end
				commandContext.Log(
					"normal",
					`Took every {(named :: TData.TRelic).Name} from {commandTargets.Names(targets)}.`
				)
				return
			end

			local copies = math.clamp(math.floor(if type(copiesOrWho) == "number" then copiesOrWho else 1), 1, 50)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			local given = 0
			for _, player in targets do
				local characterEntity = getCharacterEntityFromPlayer(player)
				local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
				local from = if root then root.Position + Vector3.new(0, 4, 0) else nil
				for _ = 1, copies do
					local relic = if named
						then if RelicsService.Grant(player, named, RelicsCore.HOW.Console, from) then named else nil
						else RelicsService.GrantRolled(player, RelicsCore.HUNT_ODDS, RelicsCore.HOW.Console, from)
					if relic then
						given += 1
					end
				end
			end

			if given == 0 then
				commandContext.Log("error", "No relic given: they hold all they can of it.")
				return
			end
			local what = if named then `{named.Name} x{copies}` else commandContext.Count(copies, "random relic")
			local each = if #targets > 1 then " each" else ""
			commandContext.Log("normal", `Gave {what}{each} to {commandTargets.Names(targets)}.`)
		end,
	})
end

-- A run upgrade's sum set outright, as if that much of it had been picked: 1 is +100% where the stat is a share
-- (damage, fire rate, speed), the amount itself where it is not (regeneration, lifesteal). The caps on a stat
-- (UpgradesCore.MAX_ARMOR, MAX_DISCOUNT, MAX_SPEED) still hold.
local function registerStat()
	Conch.register("stat", {
		permissions = { PERMISSION_DEV },
		description = "Set what a run upgrade adds up to (damage, speed, ...), or clear them all.",
		arguments = function()
			return args.overload({
				{
					description = "Set an upgrade's sum",
					arguments = {
						args.literal("set"),
						CommandTypes.upgradeName("name", "The upgrade."),
						args.optional(CommandTypes.upgradeSum("value", "Its sum: 1 is +100% (default 1).")),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Set every upgrade's sum to 0",
					arguments = {
						args.literal("clear"),
						CommandTypes.whoOrYou(),
					},
				},
			})
		end,
		callback = function(action: string, nameOrWho: string?, value: number?, who: string?)
			if action == "clear" then
				local targets = commandTargets.Of(nameOrWho)
				if #targets == 0 then return end

				for _, player in targets do
					for _, upgradeId in EUpgradesIds :: { [string]: number } do
						UpgradesService.SetStat(player, upgradeId, 0)
					end
				end

				commandContext.Log("normal", `Took every upgrade from {commandTargets.Names(targets)}.`)
				return
			end

			local upgradeId = getIdByName(EUpgradesIds, nameOrWho :: string)
			if not upgradeId then
				commandContext.Log("error", `Unknown upgrade: {nameOrWho}`)
				return
			end
			local amount = math.max(value or 1, 0)
			local targets = commandTargets.Of(who)
			if #targets == 0 then return end

			for _, player in targets do
				UpgradesService.SetStat(player, upgradeId, amount)
			end

			commandContext.Log("normal", `{nameOrWho} set to {amount} for {#targets} player(s).`)
		end,
	})
end

-- A passive's sum set by hand (on top of the cards and the equipment), to try one with no piece that has it.
local function registerPassive()
	Conch.register("passive", {
		permissions = { PERMISSION_DEV },
		description = "Add to one of your passives (area, firedamage, pierce, ...) on top of cards and equipment; `passive all 0` clears them.",
		arguments = function()
			return args.overload({
				{
					description = "Add to a passive",
					arguments = {
						CommandTypes.passiveOrAll("name", "The passive, or all."),
						CommandTypes.passiveValue(
							"value",
							"What it adds: 0.1 is +10%, or a count (pierce, pellets, charge). 0 clears it."
						),
						CommandTypes.whoOrYou(),
					},
				},
			})
		end,
		callback = function(name: string, value: number, who: string?)
			local isAll = name == "all"
			local named: { TData.TPassive } = {}
			for _, info in PassivesCore.PASSIVES do
				if isAll or string.lower(info.Name) == name then table.insert(named, info.Name) end
			end
			if #named == 0 then
				commandContext.Log("error", `Unknown passive: {name}`)
				return
			end

			local targets = commandTargets.Of(who)
			if #targets == 0 then return end
			for _, player in targets do
				for _, passive in named do
					UpgradesService.SetPassive(player, passive, value)
				end
			end

			local label = if isAll then "Every passive" else named[1]
			local change = if value == 0 then "cleared" else `+{value}`
			commandContext.Log("normal", `{label} {change} for {commandTargets.Names(targets)}.`)
		end,
	})
end

-- A debuff laid by hand on every body near you, as a hit of DEBUFF_BLOW would lay it.
local DEBUFF_BLOW = 50
local DEBUFF_STRENGTHS: { [TData.TDebuff]: number } = table.freeze({
	Burn = 0.3,
	Poison = 0.02,
	Chill = 0.5,
	Shock = 0.5,
	Curse = 2,
	Execute = 0.3,
})

local function registerDebuff()
	Conch.register("debuff", {
		permissions = { PERMISSION_DEV },
		description = "Lay a debuff on every enemy near you, as one hit would.",
		arguments = function()
			return args.overload({
				{
					description = "Lay a debuff",
					arguments = {
						CommandTypes.debuffName("name", "The debuff."),
						args.optional(
							CommandTypes.debuffStrength(
								"strength",
								"Its mark's Strength (TData.TDebuff). Default: a middling one."
							)
						),
						args.optional(CommandTypes.studs("radius", "Studs round you (default 40).")),
					},
				},
			})
		end,
		callback = function(name: string, strength: number?, radius: number?)
			local player = commandContext.Player()
			local characterEntity = if player then getCharacterEntityFromPlayer(player) else nil
			local root = if characterEntity then World:get(characterEntity, Components.HumanoidRootPart) else nil
			if not characterEntity or not root then return end
			local debuff: TData.TDebuff? = nil
			for known in DEBUFF_STRENGTHS do
				if string.lower(known) == name then debuff = known end
			end
			if not debuff then return end

			local near = {}
			EnemiesCore.EnemiesSpatialHash:QueryRadiusAsPoints(
				root.Position.X,
				root.Position.Z,
				radius or 40,
				function(enemyEntity: any)
					near[#near + 1] = enemyEntity
				end
			)
			local mark = { Debuff = debuff, Strength = strength or DEBUFF_STRENGTHS[debuff] }
			DebuffsService.Lay(characterEntity, mark, near, DEBUFF_BLOW)
			commandContext.Log("normal", `{debuff} laid on {#near} bodies.`)
		end,
	})
end

-- Whether the run is on (and, for `isWaveMoving`, not in its rest), said in the console when it is not.
local function isRunning(isWaveMoving: boolean?): boolean
	local isOn = MatchService.State == MatchService.EMatchState.Running
		and RoundService.State ~= RoundService.ERoundState.Idle
	if not isOn then
		commandContext.Log("error", "No run going on.")
		return false
	end
	if isWaveMoving and RestService.IsResting() then
		commandContext.Log("error", "Not during the rest.")
		return false
	end

	return true
end

-- The caller's run is off the leaderboards now: for a command that saves the run inside its own callback, before
-- GlobalCommandsService's hook would mark it.
local function markCaller()
	local player = commandContext.Player()
	if player then runCheats.Mark(player) end
end

local function registerRestart()
	Conch.register("restart", {
		permissions = { PERMISSION_DEV },
		description = "Start the run over from wave 1, every player on a fresh body; with a mission (crystals, drill, bravo, trex), as its run starts, its opening scene first; none: on no mission.",
		arguments = function()
			return args.optional(
				CommandTypes.missionOrNone("mission", "The mission it is for, or none. Default: its own.")
			)
		end,
		callback = function(mission: string?)
			if mission then MissionsService.Choose(MISSION_WORDS[mission], true) end
			MatchService.Restart()
			commandContext.Log("normal", "Run restarted.")
		end,
	})
end

-- `tutorial on` starts the run over as the tutorial's: everything of the run cleared, every body fresh and parked off the
-- map, and the intro (the station, the fall, the landing) in place of the pods' arrival. `tutorial scene <n>` does the
-- same from one of its numbered scenes (TutorialService.SetOn). `tutorial off` starts it over as an ordinary run.
local function registerTutorial()
	Conch.register("tutorial", {
		permissions = { PERMISSION_DEV },
		description = "Start the run over as the tutorial (the intro in place of the arrival), or as an ordinary run.",
		arguments = function()
			return args.overload({
				{
					description = "The run over as the tutorial: the station, the fall, the landing and its story",
					arguments = { args.literal("on") },
				},
				{
					description = "The run over as the tutorial from one of its scenes (PlanTutorial.md, the scenes, numbered)",
					arguments = { args.literal("scene"), CommandTypes.tutorialScene("scene", "Its number, 1 to 13") },
				},
				{
					description = "The run over as an ordinary one, with the pods' arrival",
					arguments = { args.literal("off") },
				},
			})
		end,
		callback = function(word: string, scene: number?)
			if word == "scene" then
				local number = math.floor(scene or 0)
				if number < 1 or number > TutorialCore.SCENES.LAST then
					commandContext.Log("error", `No scene {scene}: they are 1 to {TutorialCore.SCENES.LAST}.`)
					return
				end
				TutorialService.SetOn(true, number)
				MatchService.Restart()
				commandContext.Log("normal", `Tutorial from scene {number}.`)
				return
			end
			-- From its first scene, whatever this save has seen of it.
			TutorialService.SetOn(word == "on", 1)
			MatchService.Restart()
			commandContext.Log(
				"normal",
				if TutorialService.IsOn then "Tutorial on: the intro plays." else "Tutorial off: an ordinary run."
			)
		end,
	})
end

-- `wave <n>` goes on from wave n's countdown with no bodies up, the waves before it counted as cleared.
local function registerWave()
	Conch.register("wave", {
		permissions = { PERMISSION_DEV },
		description = "Jump to a wave's countdown, every body gone (the waves before it count as cleared, unpaid).",
		arguments = function()
			return CommandTypes.wave("wave", "The wave (1 or more).")
		end,
		callback = function(wave: number)
			local round = math.floor(wave)
			if not (round >= 1) then
				commandContext.Log("error", "The wave must be 1 or more.")
				return
			end
			if not isRunning(true) then return end

			markCaller()
			-- Stopped before the bodies go: a removal counts as a kill toward a clear, and a clear pays.
			RoundService.Stop()
			EnemiesService.ClearAll()
			RoundService.JumpTo(round)
			commandContext.Log("normal", `Wave {round}.`)
		end,
	})
end

local function registerNextWave()
	Conch.register("nextwave", {
		permissions = { PERMISSION_DEV },
		description = "Open the next wave now, with no countdown (one being fought stays open, as a skip leaves it).",
		arguments = function() end,
		callback = function()
			if not isRunning(true) then return end

			markCaller()
			RoundService.StartNext()
			commandContext.Log("normal", `Wave {RoundService.Round}.`)
		end,
	})
end

-- `deep <stage>`: the squad has just chosen to stay after wave 20 x stage's boss, and the ground comes up as it does then.
local function registerDeep()
	Conch.register("deep", {
		permissions = { PERMISSION_DEV },
		description = "The map as staying after a boss makes it, coming up now: 1 after wave 20's to 5 after wave 100's.",
		arguments = function()
			return CommandTypes.wave("stage", "The stage (1 to 5), or 0: the map as it was.")
		end,
		callback = function(number: number)
			local stage = math.floor(number)
			if not (stage >= 0 and stage <= DeepCore.STAGES) then
				commandContext.Log("error", `The stage must be 0 to {DeepCore.STAGES}.`)
				return
			end
			if not isRunning(true) then return end
			if not DeepCore.IsOn(RoundService.MapName) then
				commandContext.Log("error", "This map has no stages after wave 20, or they are switched off.")
				return
			end
			if CutsceneService.IsPlaying() then
				commandContext.Log("error", "Not during a scene: try again once it is over.")
				return
			end

			markCaller()
			RoundService.Stop()
			EnemiesService.ClearAll()
			if stage == 0 then
				RoundService.JumpTo(1)
				commandContext.Log("normal", "The map as it was, from wave 1.")
				return
			end
			local round = stage * DeepCore.STAGE_WAVES + 1
			DeepService.Set(stage - 1)
			RoundService.HoldAt(round)
			if not DeepService.Stay(RoundService.EndRest) then RoundService.EndRest() end
			commandContext.Log("normal", `Stage {stage}: wave {round} once the ground lies still.`)
		end,
	})
end

-- `win` ends the run the way it is won: everybody extracts now, paid for the bosses beaten so far.
local function registerWin()
	Conch.register("win", {
		permissions = { PERMISSION_DEV },
		description = "Extract the whole squad now, as the rest's EXTRACT does, with the bonus for the bosses beaten.",
		arguments = function() end,
		callback = function()
			if not isRunning() then return end
			markCaller()
			if not RestService.ExtractAll() then
				commandContext.Log("error", "An extraction is already on.")
				return
			end

			-- Nothing pours in or bites while the pods lift off.
			RoundService.Stop()
			EnemiesService.ClearAll()
			commandContext.Log("normal", "Extracting.")
		end,
	})
end

-- `rest` opens the rest after a boss now, to try the drop pods: nothing left alive, a pod by each player.
local function registerRest()
	Conch.register("rest", {
		permissions = { PERMISSION_DEV },
		description = "Open the rest after a boss now: a drop pod falls by each player.",
		arguments = function() end,
		callback = function()
			if not isRunning() then return end
			markCaller()
			EnemiesService.ClearAll()
			RoundService.Rest()
			commandContext.Log("normal", "Resting.")
		end,
	})
end

-- `nav stats`: the grid's size and the fields' state.
local function describeNav(nav: ArenaCore.TNavGrid): string
	local fields, ready, dirty = 0, 0, 0
	for _, field in NavService.CharacterFields do
		fields += 1
		if field.IsReady then
			ready += 1
		end
		if field.IsDirty then
			dirty += 1
		end
	end

	local blocked = 0
	for node = 0, nav.NodeCount - 1 do
		blocked += buffer.readu8(NavService.Blocked, node)
	end

	return `Grid {nav.Width} x {nav.Depth} cells of {nav.CellSize} studs, {nav.NodeCount} floors. Fields: {fields}`
		.. ` ({ready} ready, {dirty} waiting to flood), wards on {blocked} floors, barricade field`
		.. ` {if NavService.BarricadeField then "on" else "off"}.`
end

-- `nav show [radius]` draws your flowfield round you, `nav hide` takes it away, `nav stats` counts the grid and the
-- fields, `nav rebuild` floods every field again. Seeing it changes nothing: it leaves the run on the leaderboards.
local function registerNav()
	Conch.register("nav", {
		permissions = { PERMISSION_DEV },
		description = "See the enemies' navigation: your flowfield round you (show / hide), its numbers, or flood again.",
		arguments = function()
			return args.overload({
				{
					description = "Draw the way enemies walk to you, round you",
					arguments = {
						args.literal("show"),
						args.optional(CommandTypes.studs("radius", `Studs round you (default {NAV_DEFAULT_RADIUS}).`)),
					},
				},
				{ description = "Take the drawing away", arguments = { args.literal("hide") } },
				{ description = "The grid's and the fields' numbers", arguments = { args.literal("stats") } },
				{ description = "Flood every field again", arguments = { args.literal("rebuild") } },
			})
		end,
		callback = function(action: string, radius: number?)
			if action == "hide" then
				navDebug.Hide()
				commandContext.Log("normal", "Hidden.")
				return
			end
			local nav = ArenaCore.Nav
			if not nav then
				commandContext.Log("error", "No nav grid: the arena is not baked.")
				return
			end
			if action == "rebuild" then
				NavService.RefloodAll()
				commandContext.Log("normal", "Every field floods again.")
				return
			end
			if action == "stats" then
				commandContext.Log("normal", describeNav(nav))
				return
			end

			local root, field = getCallerField()
			if not root or not field or not field.IsReady then
				commandContext.Log("error", "No field of yours yet: stand on the floor a moment.")
				return
			end

			local reach = math.clamp(radius or NAV_DEFAULT_RADIUS, 2, NAV_MAX_RADIUS)
			local count = navDebug.Show(nav, field.Dist, NavService.Blocked, root.Position, reach)
			commandContext.Log("normal", `{count} floors drawn ({reach} studs round you).`)
		end,
	})
end

-- What the admin panel shows of a player's run: their Gold, the weapon held, their relics, the passives set by hand and
-- whether their cooldowns are off, by AdminCore's keys.
local function runHoldings(player: Player): { [string]: number }
	local held: { [string]: number } = { Gold = EconomyService.GetGold(player) }
	local gun = WeaponService.HeldGun(player)
	for word, id in EWeaponsIds :: { [string]: number } do
		if gun and id == gun.Id then held[`Hold:{string.lower(word)}`] = 1 end
	end
	local copies = relicsHeld.Held(player) or {}
	for word, id in ERelicsIds :: { [string]: number } do
		held[`Relic:{string.lower(word)}`] = copies[id]
	end
	for _, info in PassivesCore.PASSIVES do
		local value = passives.Console(player, info.Name)
		if value ~= 0 then held[`Passive:{string.lower(info.Name)}`] = value end
	end
	if AbilityService.IsCooldownFree(player) then held.NoCooldowns = 1 end

	return held
end

CommandsService.OnStart = function()
	-- `gift order` shows each one's notice, as an order finished by playing does.
	SaveCommandsService.FinishOrders = OrderProgressService.Complete
	AdminService.RunHoldings = runHoldings
	-- `level` reaches the run's weapons at once (its abilities are AbilityService's own).
	SaveCommandsService.OnChanged:Connect(WeaponService.Reread)
	registerPassive()
	registerDebuff()
	registerPause()
	registerTimeScale()
	registerTactics()
	registerEnemy()
	registerBoss()
	registerBossMove()
	registerWeapon()
	registerGold()
	registerGoldPack()
	registerEvent()
	registerMission()
	registerSiege()
	registerChest()
	registerPad()
	registerBots()
	registerLoaner()
	registerShop()
	registerUlt()
	registerCooldowns()
	registerGod()
	registerCrystals()
	registerHeal()
	registerUpgrade()
	registerPod()
	registerRelic()
	registerStat()
	registerOrder()
	registerKill()
	registerExecute()
	registerKillTest()
	registerNewcomer()
	registerRevive()
	registerRestart()
	registerTutorial()
	registerWave()
	registerNextWave()
	registerDeep()
	registerWin()
	registerRest()
	registerNav()
end

return Ignis.Register(CommandsService)
