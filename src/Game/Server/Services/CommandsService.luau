-- The arena's console commands. Every one needs the developer permission, which GlobalCommandsService gives by group
-- rank (everybody in Studio and the test places). A command run takes its runner's run off the leaderboards
-- (GlobalCommandsService's hook), and one aimed at other players takes theirs off too (getTargets).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local AbilityService = require(ServerScriptService.GlobalServer.Services.AbilityService)
local BossIntroService = require(script.Parent.BossIntroService)
local BossService = require(script.Parent.BossService)
local CharacterService = require(script.Parent.CharacterService)
local ChestsService = require(script.Parent.ChestsService)
local DebuffsService = require(script.Parent.DebuffsService)
local EconomyService = require(script.Parent.EconomyService)
local EnemiesService = require(script.Parent.EnemiesService)
local EventsService = require(script.Parent.EventsService)
local EnemyMovementService = require(script.Parent.EnemyMovementService)
local MatchService = require(script.Parent.MatchService)
local NavService = require(script.Parent.NavService)
local QuestProgressService = require(script.Parent.QuestProgressService)
local RelicsService = require(script.Parent.RelicsService)
local RestService = require(script.Parent.RestService)
local RoundService = require(script.Parent.RoundService)
local TimeService = require(script.Parent.TimeService)
local UpgradesService = require(script.Parent.UpgradesService)
local WeaponService = require(script.Parent.WeaponService)
local navDebug = require(script.Parent.Parent.Utils.navDebug)
local passives = require(script.Parent.Parent.Utils.passives)
local runCheats = require(ServerScriptService.GlobalServer.Utils.runCheats)
local ArenaCore = require(ReplicatedStorage.Shared.Core.ArenaCore)
local EnemiesCore = require(ReplicatedStorage.Shared.Core.EnemiesCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local PassivesCore = require(ReplicatedStorage.GlobalShared.Core.PassivesCore)
local RelicsCore = require(ReplicatedStorage.GlobalShared.Core.RelicsCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local QuestsCore = require(ReplicatedStorage.GlobalShared.Core.QuestsCore)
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
local TData = require(ReplicatedStorage.Types.TData)

local args = Conch.args

local CommandsService = {}

local PERMISSION_DEV = "command.dev"
local SPAWN_SPREAD_STUDS = 12
-- `enemy spawn ... random`: tries at a node the caller's field reaches before one is taken anyway.
local RANDOM_SPAWN_TRIES = 40
local NAV_DEFAULT_RADIUS = 24
local NAV_MAX_RADIUS = 60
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

local function getContextPlayer(): Player?
	return (Conch.get_command_context() :: any).executor.player
end

-- The id `name` (lowercase, as the console's enums list it) stands for in an ids enum.
local function getIdByName(ids: any, name: string): number?
	for key, id in ids :: { [string]: number } do
		if string.lower(key) == name then return id end
	end

	return nil
end

-- The players a command's `who` names: the caller when empty, everybody for "all", else every player whose name or
-- display name starts with it (any case). Each one's run is off the leaderboards from now: the command helped it.
local function getTargets(who: string?): { Player }
	local caller = getContextPlayer()
	if not who or who == "" then return if caller then { caller } else {} end
	local wanted = string.lower(who)
	local found = {}
	for _, player in Players:GetPlayers() do
		local name, display = string.lower(player.Name), string.lower(player.DisplayName)
		if wanted == "all" or string.sub(name, 1, #wanted) == wanted or string.sub(display, 1, #wanted) == wanted then
			table.insert(found, player)
			runCheats.Mark(player)
		end
	end

	return found
end

-- The caller's root and the flowfield enemies walk down to them; either nil when they have no body or none yet.
local function getCallerField(): (BasePart?, NavService.TNavField?)
	local player = getContextPlayer()
	local characterEntity = if player then getCharacterEntityFromPlayer(player) else nil
	if not characterEntity then return nil, nil end
	local root = World:get(characterEntity, Components.HumanoidRootPart)
	local instanceId = World:get(characterEntity, Components.InstanceId)
	return root, if instanceId then NavService.CharacterFields[instanceId] else nil
end

-- A floor anywhere in the arena, one `field` reaches when it can find one.
local function pickRandomFloor(field: NavService.TNavField?): vector?
	local nav = ArenaCore.Nav
	if not nav then return nil end
	local fallback: vector? = nil
	for _ = 1, RANDOM_SPAWN_TRIES do
		local cell = math.random(0, nav.Width * nav.Depth - 1)
		local layers = buffer.readu8(nav.CellLayerCount, cell)
		if layers == 0 then continue end
		local node = buffer.readu32(nav.CellFirstNode, cell * 4) + math.random(0, layers - 1)
		local x, z = ArenaCore.NodeXZ(nav, node)
		local at = vector.create(x, ArenaCore.NodeHeight(nav, node), z)
		if not field or not field.IsReady or buffer.readu32(field.Dist, node * 4) ~= NavService.INF then return at end
		fallback = fallback or at
	end

	return fallback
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
				Conch.log("normal", `Enemies {onOff(TimeCore.IsEnemiesManualPaused)}.`)
			elseif target == "spawns" then
				RoundService.IsSpawningPaused = not RoundService.IsSpawningPaused
				Conch.log("normal", `Spawns {onOff(RoundService.IsSpawningPaused)}.`)
			elseif target == "all" then
				TimeService.SetManualPause(not TimeCore.IsManualPaused)
				Conch.log("normal", `Match {onOff(TimeCore.IsManualPaused)}.`)
			elseif target == "reset" then
				TimeService.SetEnemiesPaused(false)
				TimeService.SetManualPause(false)
				RoundService.IsSpawningPaused = false
				Conch.log("normal", "All pauses reset.")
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
				Conch.log("normal", `The crowd hunts as on {difficulty}.`)
				return
			end
			Conch.log("error", `Unknown difficulty: {name}`)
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
					arguments = { args.number("scale", "The time scale (0 to inf).") },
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
			Conch.log("normal", `Time scale set to {scale}.`)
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
			return CommandTypes.enemyName("name", "The boss.")
		end,
		callback = function(name: string)
			local dataId = getIdByName(EEnemiesIds, name)
			if not dataId then
				Conch.log("error", `Unknown enemy: {name}`)
				return
			end
			local healthScale = RoundCore.GetBossHealthScale(RoundCore.BOSS_EVERY, #Players:GetPlayers())
			local enemyEntity = BossIntroService.Arrive(dataId, healthScale)
			if not enemyEntity then
				Conch.log("error", "Nowhere to stage it: nobody standing, or no floor round them.")
				return
			end
			RoundService.HoldForBoss(enemyEntity)

			Conch.log("normal", `{name} is coming.`)
		end,
	})
end

-- Any of a boss's moves on demand, to see and tune each one.
local function registerBossMove()
	Conch.register("bossmove", {
		permissions = { PERMISSION_DEV },
		description = "Make the boss up take a move next. T-Rex: chomp, tailsweep, stomp, quake, charge, barrage, barrage4, dive, summon. Spider: scythecross, scytheflurry, impale, impale2, pounce, webvolley, webvolley5, brood.",
		arguments = function()
			return args.string("move", "The move: its clip's name or its kind.")
		end,
		callback = function(move: string)
			local count = BossService.ForceNext(move)
			Conch.log(
				if count > 0 then "normal" else "error",
				if count > 0 then `Next move: {move}.` else "No boss up."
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
			local player = getContextPlayer()
			if not player then return end
			local isDone = BossService.Execute(player)
			Conch.log(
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
						args.optional(args.number("amount", "How many (default 1).")),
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
				Conch.log("normal", "Cleared every enemy.")
				return
			end

			local dataId = getIdByName(EEnemiesIds, name :: string)
			if not dataId then
				Conch.log("error", `Unknown enemy: {name}`)
				return
			end
			local rootPart, field = getCallerField()
			if not rootPart then
				Conch.log("error", "No character to spawn around.")
				return
			end

			-- Spawned outside a round: no round counts them, so they never hold a wave open.
			local origin = rootPart.Position
			local spawned = 0
			for _ = 1, amount or 1 do
				local at: vector? = nil
				if isRandom then
					at = pickRandomFloor(field)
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

			Conch.log("normal", `Spawned {spawned}x {name}.`)
		end,
	})
end

local function registerWeapon()
	Conch.register("weapon", {
		permissions = { PERMISSION_DEV },
		description = "Put a weapon in your hands (the lobby gives, clears and skins them).",
		arguments = function()
			return args.overload({
				{
					description = "Hold a weapon",
					arguments = { args.literal("hold"), CommandTypes.weaponName("name", "The weapon to hold.") },
				},
			})
		end,
		callback = function(_: string, name: string)
			local gunId = getIdByName(EWeaponsIds, name)
			local player = getContextPlayer()
			if not gunId or not player then
				Conch.log("error", `Unknown weapon: {name}`)
				return
			end

			if WeaponService.Equip(player, gunId) then
				Conch.log("normal", `Holding {name}.`)
			else
				Conch.log("error", `Could not hand you {name} (no character, or no model).`)
			end
		end,
	})
end

-- `quest <daily|weekly|all>` finishes the board's quests as if played, so their notices come up in the HUD.
local function registerQuest()
	Conch.register("quest", {
		permissions = { PERMISSION_DEV },
		description = "Complete your daily or weekly missions, or both, and see their notices.",
		arguments = function()
			return CommandTypes.questBoardOrAll("board", "Daily, weekly, or all.")
		end,
		callback = function(target: string)
			local player = getContextPlayer()
			if not player then return end
			local kind: QuestsCore.TBoardKind? = nil
			for _, boardKind in QuestsCore.BOARDS do
				if string.lower(boardKind) == target then kind = boardKind end
			end

			local finished = QuestProgressService.Complete(player, kind)
			Conch.log("normal", `Completed {finished} mission(s).`)
		end,
	})
end

local function registerGold()
	Conch.register("gold", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself run Gold.",
		arguments = function()
			return args.number("amount", "How much Gold to add.")
		end,
		callback = function(amount: number)
			local player = getContextPlayer()
			if not player then return end
			if amount <= 0 then
				Conch.log("error", "The amount must be above 0.")
				return
			end

			EconomyService.AddGold(player, amount)
			Conch.log("normal", `Added {math.floor(amount)} Gold ({EconomyService.GetGold(player)} now).`)
		end,
	})
end

-- The Gold packs' grant without the purchase (MatchService.GrantGold), for seeing its show.
local function registerGoldPack()
	Conch.register("goldpack", {
		permissions = { PERMISSION_DEV },
		description = "Get a Gold pack's Gold as if you had bought it, with its show.",
		arguments = function()
			return args.number("amount", "How much Gold the pack holds (1000 and 99999 are the two sold).")
		end,
		callback = function(amount: number)
			local player = getContextPlayer()
			if not player then return end
			if amount <= 0 then
				Conch.log("error", "The amount must be above 0.")
				return
			end

			MatchService.GrantGold(player, math.floor(amount))
			Conch.log("normal", `Gold pack of {math.floor(amount)} granted ({EconomyService.GetGold(player)} now).`)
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
				Conch.log("normal", if cleared then `{cleared} event ended.` else "No event was running.")
				return
			end
			local event = EVENT_WORDS[word]
			if not event then return end
			local isStarted, why = EventsService.Start(event.Kind, event.Choice)
			if not isStarted then
				Conch.log("error", `None came: {why or event.Refused}`)
				return
			end

			Conch.log("normal", event.Came)
		end,
	})
end

local function registerSiege()
	Conch.register("siege", {
		permissions = { PERMISSION_DEV },
		description = "Give yourself this many crystals in the Crystal Siege standing and end it now as held: 12 a Wooden Chest, 28 Rare, 50 Epic, 80 Legendary.",
		arguments = function()
			return args.number("crystals", "Your crystals (12 Wooden, 28 Rare, 50 Epic, 80 Legendary).")
		end,
		callback = function(souls: number)
			local player = getContextPlayer()
			if not player then return end
			if not EventsService.WinSiege(player, math.max(math.floor(souls), 0)) then
				Conch.log("error", "No Crystal Siege is standing (event siege brings one).")
				return
			end
			Conch.log("normal", `Crystal Siege held with {math.floor(souls)} crystals.`)
		end,
	})
end

local function registerChest()
	Conch.register("chest", {
		permissions = { PERMISSION_DEV },
		description = "Put a chest for sale on the map now (1 Wooden, 2 Rare, 3 Epic, 4 Legendary; none rolls it), in front of you or somewhere on the map.",
		arguments = function()
			return args.optional(args.number("grade", "1 Wooden, 2 Rare, 3 Epic, 4 Legendary (default: rolled).")),
				args.optional(args.boolean("here", "In front of you instead of somewhere on the map."))
		end,
		callback = function(grade: number?, isHere: boolean?)
			local player = getContextPlayer()
			if not player then return end
			local picked = if grade then math.clamp(math.floor(grade), 1, 4) else nil
			if not ChestsService.Place(picked, if isHere then player else nil) then
				Conch.log("error", "No floor was found for a chest (or you are down).")
				return
			end
			Conch.log("normal", "Chest placed.")
		end,
	})
end

local function registerUlt()
	Conch.register("ult", {
		permissions = { PERMISSION_DEV },
		description = "Fill your ultimate's meter.",
		arguments = function() end,
		callback = function()
			local player = getContextPlayer()
			if not player then return end
			AbilityService.FillUltimate(player)
			Conch.log("normal", "Ultimate ready.")
		end,
	})
end

local function registerGod()
	Conch.register("god", {
		permissions = { PERMISSION_DEV },
		description = "Toggle god mode: nothing hurts you.",
		arguments = function() end,
		callback = function()
			local player = getContextPlayer()
			if not player then return end
			local isGod = CharacterService.ToggleGod(player)
			Conch.log("normal", if isGod then "God mode on." else "God mode off.")
		end,
	})
end

-- Full health for whoever is standing; a downed player needs `revive`.
local function registerHeal()
	Conch.register("heal", {
		permissions = { PERMISSION_DEV },
		description = "Heal a standing player to full health: you, a name, or all.",
		arguments = function()
			return args.optional(args.string("who", "A player's name (its start), or all. Default: you."))
		end,
		callback = function(who: string?)
			local count = 0
			for _, player in getTargets(who) do
				if not CharacterService.IsAlive(player) then continue end
				local characterEntity = getCharacterEntityFromPlayer(player)
				if not characterEntity then continue end
				local max = World:get(characterEntity, Components.MaxHealth)
				if not max then continue end
				CharacterService.Heal(characterEntity, max)
				count += 1
			end
			Conch.log("normal", `Healed {count} player(s) to full health.`)
		end,
	})
end

-- Down as a blow would down them: the body falls to bricks, and the run goes on (or ends, if nobody is left standing).
local function registerKill()
	Conch.register("kill", {
		permissions = { PERMISSION_DEV },
		description = "Down a player: you, a name, or all.",
		arguments = function()
			return args.optional(args.string("who", "A player's name (its start), or all. Default: you."))
		end,
		callback = function(who: string?)
			local count = 0
			for _, player in getTargets(who) do
				local characterEntity = getCharacterEntityFromPlayer(player)
				if not characterEntity then continue end
				CharacterService.Kill(characterEntity)
				count += 1
			end
			Conch.log("normal", `Downed {count} player(s).`)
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
			local player = getContextPlayer()
			if not player then return end
			local characterEntity = getCharacterEntityFromPlayer(player)
			if not characterEntity then return end
			MatchService.HoldDown(player)
			CharacterService.Kill(characterEntity)
			Conch.log("normal", "Down (the run goes on). `revive` to come back.")
		end,
	})
end

-- Back up as a wave's end or a bought revive brings a player: rebuilt where the body fell.
local function registerRevive()
	Conch.register("revive", {
		permissions = { PERMISSION_DEV },
		description = "Revive a downed player: you, a name, or all.",
		arguments = function()
			return args.optional(args.string("who", "A player's name (its start), or all. Default: you."))
		end,
		callback = function(who: string?)
			local count = 0
			for _, player in getTargets(who) do
				if CharacterService.IsAlive(player) then continue end
				task.spawn(CharacterService.Revive, player)
				count += 1
			end
			Conch.log("normal", `Reviving {count} player(s).`)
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
			Conch.log("normal", if UpgradesService.PickAll() then "Upgrade pod cleared." else "No pod was out or due.")
		end,
	})
end

local function registerUpgrade()
	Conch.register("upgrade", {
		permissions = { PERMISSION_DEV },
		description = "Owe yourself a hand of upgrade cards and call the upgrade pod down.",
		arguments = function() end,
		callback = function()
			local player = getContextPlayer()
			if not player then return end
			UpgradesService.Grant(player, 1)
			Conch.log("normal", "A hand of upgrades is owed: the upgrade pod is on its way (or holds it, if open).")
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
						args.optional(args.number("copies", "How many copies (default 1).")),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
				{
					description = "Take every copy of a relic",
					arguments = {
						args.literal("take"),
						CommandTypes.relicName("name", "The relic."),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
				{
					description = "Take every relic",
					arguments = {
						args.literal("clear"),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
			})
		end,
		callback = function(action: string, nameOrWho: string?, copiesOrWho: any?, who: string?)
			if action == "clear" then
				local targets = getTargets(nameOrWho)
				for _, player in targets do
					for _, relic in DataCore.Relics.Every do
						RelicsService.Take(player, relic)
					end
				end
				Conch.log("normal", `Cleared the relics of {#targets} player(s).`)
				return
			end

			local isRandom = nameOrWho == "random"
			local relicId = if isRandom then nil else getIdByName(ERelicsIds, nameOrWho :: string)
			local named = if relicId then DataCore.Relics.ById[relicId] else nil
			if not isRandom and not named then
				Conch.log("error", `Unknown relic: {nameOrWho}`)
				return
			end
			if action == "take" then
				local targets = getTargets(if type(copiesOrWho) == "string" then copiesOrWho else nil)
				for _, player in targets do
					RelicsService.Take(player, named :: TData.TRelic)
				end
				Conch.log("normal", `Took {nameOrWho} from {#targets} player(s).`)
				return
			end

			local copies = math.clamp(math.floor(if type(copiesOrWho) == "number" then copiesOrWho else 1), 1, 50)
			local targets = getTargets(who)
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

			Conch.log("normal", `Gave {given} relic(s) to {#targets} player(s).`)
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
						args.optional(args.number("value", "Its sum: 1 is +100% (default 1).")),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
				{
					description = "Set every upgrade's sum to 0",
					arguments = {
						args.literal("clear"),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
			})
		end,
		callback = function(action: string, nameOrWho: string?, value: number?, who: string?)
			if action == "clear" then
				local targets = getTargets(nameOrWho)

				for _, player in targets do
					for _, upgradeId in EUpgradesIds :: { [string]: number } do
						UpgradesService.SetStat(player, upgradeId, 0)
					end
				end

				Conch.log("normal", `Cleared the upgrades of {#targets} player(s).`)
				return
			end

			local upgradeId = getIdByName(EUpgradesIds, nameOrWho :: string)
			if not upgradeId then
				Conch.log("error", `Unknown upgrade: {nameOrWho}`)
				return
			end
			local amount = math.max(value or 1, 0)
			local targets = getTargets(who)

			for _, player in targets do
				UpgradesService.SetStat(player, upgradeId, amount)
			end

			Conch.log("normal", `{nameOrWho} set to {amount} for {#targets} player(s).`)
		end,
	})
end

-- A passive's sum set by hand (on top of the cards and the equipment), to try one with no piece that has it. It shapes
-- the player's weapons on the server only: other clients draw what they wear (Utils/passives).
local function registerPassive()
	Conch.register("passive", {
		permissions = { PERMISSION_DEV },
		description = "Add to one of your passives (area, firedamage, pierce, ...) on top of cards and equipment.",
		arguments = function()
			return args.overload({
				{
					description = "Add to a passive",
					arguments = {
						CommandTypes.passiveName("name", "The passive."),
						args.number(
							"value",
							"What it adds: 0.1 is +10%, or a count (pierce, pellets, charge). 0 clears it."
						),
						args.optional(args.string("who", "A player's name (its start), or all. Default: you.")),
					},
				},
			})
		end,
		callback = function(name: string, value: number, who: string?)
			local passive = nil
			for _, info in PassivesCore.PASSIVES do
				if string.lower(info.Name) == name then passive = info.Name end
			end
			if not passive then
				Conch.log("error", `Unknown passive: {name}`)
				return
			end

			local targets = getTargets(who)
			for _, player in targets do
				passives.SetConsole(player, passive, value)
			end
			Conch.log("normal", `{passive} +{value} for {#targets} player(s).`)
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
							args.number("strength", "Its mark's Strength (TData.TDebuff). Default: a middling one.")
						),
						args.optional(args.number("radius", "Studs round you (default 40).")),
					},
				},
			})
		end,
		callback = function(name: string, strength: number?, radius: number?)
			local player = getContextPlayer()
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
			Conch.log("normal", `{debuff} laid on {#near} bodies.`)
		end,
	})
end

-- Whether the run is on (and, for `isWaveMoving`, not in its rest), said in the console when it is not.
local function isRunning(isWaveMoving: boolean?): boolean
	local isOn = MatchService.State == MatchService.EMatchState.Running
		and RoundService.State ~= RoundService.ERoundState.Idle
	if not isOn then
		Conch.log("error", "No run going on.")
		return false
	end
	if isWaveMoving and RestService.IsResting() then
		Conch.log("error", "Not during the rest.")
		return false
	end

	return true
end

-- The caller's run is off the leaderboards now: for a command that saves the run inside its own callback, before
-- GlobalCommandsService's hook would mark it.
local function markCaller()
	local player = getContextPlayer()
	if player then runCheats.Mark(player) end
end

local function registerRestart()
	Conch.register("restart", {
		permissions = { PERMISSION_DEV },
		description = "Start the run over from wave 1, every player on a fresh body.",
		arguments = function() end,
		callback = function()
			MatchService.Restart()
			Conch.log("normal", "Run restarted.")
		end,
	})
end

-- `wave <n>` goes on from wave n's countdown with no bodies up, the waves before it counted as cleared.
local function registerWave()
	Conch.register("wave", {
		permissions = { PERMISSION_DEV },
		description = "Jump to a wave's countdown, every body gone (the waves before it count as cleared, unpaid).",
		arguments = function()
			return args.number("wave", "The wave (1 or more).")
		end,
		callback = function(wave: number)
			local round = math.floor(wave)
			if not (round >= 1) then
				Conch.log("error", "The wave must be 1 or more.")
				return
			end
			if not isRunning(true) then return end

			markCaller()
			-- Stopped before the bodies go: a removal counts as a kill toward a clear, and a clear pays.
			RoundService.Stop()
			EnemiesService.ClearAll()
			RoundService.JumpTo(round)
			Conch.log("normal", `Wave {round}.`)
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
			Conch.log("normal", `Wave {RoundService.Round}.`)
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
				Conch.log("error", "An extraction is already on.")
				return
			end

			-- Nothing pours in or bites while the pods lift off.
			RoundService.Stop()
			EnemiesService.ClearAll()
			Conch.log("normal", "Extracting.")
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
			Conch.log("normal", "Resting.")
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
						args.optional(args.number("radius", `Studs round you (default {NAV_DEFAULT_RADIUS}).`)),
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
				Conch.log("normal", "Hidden.")
				return
			end
			local nav = ArenaCore.Nav
			if not nav then
				Conch.log("error", "No nav grid: the arena is not baked.")
				return
			end
			if action == "rebuild" then
				NavService.RefloodAll()
				Conch.log("normal", "Every field floods again.")
				return
			end
			if action == "stats" then
				Conch.log("normal", describeNav(nav))
				return
			end

			local root, field = getCallerField()
			if not root or not field or not field.IsReady then
				Conch.log("error", "No field of yours yet: stand on the floor a moment.")
				return
			end

			local reach = math.clamp(radius or NAV_DEFAULT_RADIUS, 2, NAV_MAX_RADIUS)
			local count = navDebug.Show(nav, field.Dist, NavService.Blocked, root.Position, reach)
			Conch.log("normal", `{count} floors drawn ({reach} studs round you).`)
		end,
	})
end

CommandsService.OnStart = function()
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
	registerSiege()
	registerChest()
	registerUlt()
	registerGod()
	registerHeal()
	registerUpgrade()
	registerPod()
	registerRelic()
	registerStat()
	registerQuest()
	registerKill()
	registerExecute()
	registerKillTest()
	registerRevive()
	registerRestart()
	registerWave()
	registerNextWave()
	registerWin()
	registerRest()
	registerNav()
end

return Ignis.Register(CommandsService)
