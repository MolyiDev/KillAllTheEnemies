-- Who may open the conch command console, in both places: a role by the player's rank in the studio's group, and
-- the full role for everybody in Studio and in the test places. Also the commands both places share (gear, trick,
-- crown, ...). Every command run on the server marks its runner's run (runCheats) but those in UNMARKED.
local GroupService = game:GetService("GroupService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AchievementsService = require(script.Parent.AchievementsService)
local AnalyticsEventsService = require(script.Parent.AnalyticsEventsService)
local DatabaseService = require(script.Parent.DatabaseService)
local EquipmentService = require(script.Parent.EquipmentService)
local EmotesService = require(script.Parent.EmotesService)
local EquipmentTricksService = require(script.Parent.EquipmentTricksService)
local LeaderboardService = require(script.Parent.LeaderboardService)
local ShopService = require(script.Parent.ShopService)
local TrialsService = require(script.Parent.TrialsService)
local bodyMoves = require(script.Parent.Parent.Utils.bodyMoves)
local commandContext = require(script.Parent.Parent.Utils.commandContext)
local commandSaves = require(script.Parent.Parent.Utils.commandSaves)
local commandTargets = require(script.Parent.Parent.Utils.commandTargets)
local prizes = require(script.Parent.Parent.Utils.prizes)
local runCheats = require(script.Parent.Parent.Utils.runCheats)
local waitingPrizes = require(script.Parent.Parent.Utils.waitingPrizes)
local AchievementsCore = require(ReplicatedStorage.GlobalShared.Core.AchievementsCore)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local LeaderboardsCore = require(ReplicatedStorage.GlobalShared.Core.LeaderboardsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local ECosmeticsIds = require(ReplicatedStorage.Types.Enums.Data.ECosmeticsIds)
local EEquipmentIds = require(ReplicatedStorage.Types.Enums.Data.EEquipmentIds)
local EDapLuck = require(ReplicatedStorage.Types.Enums.EDapLuck)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TData = require(ReplicatedStorage.Types.TData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkConsole = NetworkMeta.Server.Console
local ServerNetworkEquipment = NetworkMeta.Server.Equipment
local args = Conch.args

local GlobalCommandsService = {}

local CONSOLE_GROUP_ID = 34796361
-- "super-user" is conch's built-in role and passes every permission check, so it is given no permissions here.
local ROLE_ADMIN = "super-user"
local ROLE_DEVELOPER = "developer"
local ROLE_MODERATOR = "moderator"
-- A developer holds the moderator's permission too, so the player-support commands need no second role.
local PERMISSION_DEV = "command.dev"
local PERMISSION_MOD = "command.mod"
-- How lucky a dap is, by its word in `emote`.
local DAP_LUCKS =
	table.freeze({ super = EDapLuck.Super, mega = EDapLuck.Mega, plain = EDapLuck.Plain }) :: { [string]: number }
-- The lowest group rank for each role; below the moderator's there is no console at all.
local MIN_ADMIN_RANK = 254
local MIN_DEVELOPER_RANK = 200
local MIN_MODERATOR_RANK = 100
-- The admin's rank whatever their rank in the group, by user id.
local ADMIN_USER_IDS = table.freeze({
	[702304787] = true,
	[7394165640] = true,
})
-- `crown`'s words for each champion's crown.
local CROWN_WORDS = table.freeze({ kills = "Kills", wave = "Wave", both = "Both", donations = "Donations" } :: {
	[string]: LeaderboardsCore.TCrown,
})

-- Profile.Sync sends Gems as a u32 and the level as a u16.
local MAX_GEMS = 2 ^ 32 - 1
local MAX_LEVEL = 2 ^ 16 - 1
local DAY_SECONDS = 86400
-- The most letters Roblox shows somebody banned.
local MAX_BAN_REASON = 400

-- Commands that cannot change a score: they leave the runner's run on the leaderboards.
local UNMARKED = table.freeze({
	analytics = true,
	announce = true,
	ban = true,
	banuser = true,
	imacheater = true,
	kick = true,
	nav = true,
	reboard = true,
	resetdata = true,
	savebackup = true,
	savehealth = true,
	starterpack = true,
	switch = true,
	trials = true,
	titles = true,
	unban = true,
	unboard = true,
	visits = true,
})

local areRolesInitialized = false
-- The group rank of everybody with a role, for who may kick whom; everybody's is the admin's in Studio.
local ranks: { [Player]: number } = {}

-- set_role_permissions fires a network event, so it only works once the lifecycle below has started the server side
-- of conch's network: it is deferred to the first player.
local function ensureRolesInitialized()
	if areRolesInitialized then return end
	areRolesInitialized = true
	Conch.set_role_permissions(ROLE_DEVELOPER, PERMISSION_DEV, PERMISSION_MOD)
	Conch.set_role_permissions(ROLE_MODERATOR, PERMISSION_MOD)
end

local function roleForRank(rank: number): string?
	if rank >= MIN_ADMIN_RANK then return ROLE_ADMIN end
	if rank >= MIN_DEVELOPER_RANK then return ROLE_DEVELOPER end
	if rank >= MIN_MODERATOR_RANK then return ROLE_MODERATOR end
	return nil
end

-- The player's role, given and announced to their client so it binds the console; nil when they get no console.
function GlobalCommandsService.AssignRoles(player: Player): string?
	ensureRolesInitialized()
	local user = Conch.get_user(player)
	if not user then return nil end

	local rank = MIN_ADMIN_RANK
	if not RunService:IsStudio() and not EPlaceIds.IsTest then
		local isOk, found = pcall(player.GetRankInGroup, player, CONSOLE_GROUP_ID)
		rank = if isOk then found else 0
		if ADMIN_USER_IDS[player.UserId] then rank = math.max(rank, MIN_ADMIN_RANK) end
	end
	-- They may have left while Roblox was asked.
	local role = roleForRank(rank)
	if not role or not player.Parent then return nil end

	ranks[player] = rank
	Conch.give_roles(user, role)
	ServerNetworkConsole.AccessGranted.Fire(player, role ~= ROLE_MODERATOR)
	return role
end

-- Whether `player` was given a role: nobody else is answered by the admin panel's service.
function GlobalCommandsService.HasAccess(player: Player): boolean
	return ranks[player] ~= nil
end

-- Whether `player` is an admin or a developer (in Studio and the test game, anybody).
function GlobalCommandsService.IsDeveloper(player: Player): boolean
	local rank = ranks[player]
	return rank ~= nil and rank >= MIN_DEVELOPER_RANK
end

-- Runs the command `name` for `player` as their console would: refused without its permission, and their run marked as
-- a command typed marks it. `arguments` as conch hands them to the callback, already the types it takes.
function GlobalCommandsService.Run(player: Player, name: string, arguments: { [any]: any }): commandContext.TReply
	local user = Conch.get_user(player)
	local command = Conch.console.commands[name]
	if not user or not command then return { IsOk = false, Text = "That is not in this place." } end
	if not Conch.has_permissions(user, table.unpack(command.permissions)) then
		return { IsOk = false, Text = "Your role can't do that." }
	end

	local reply = commandContext.Run(player, command.callback, arguments)
	if not UNMARKED[name] then runCheats.Mark(player) end
	return reply
end

-- `gear give <piece|all>` gives pieces as a boss drop would (in a match, its reveal plays); `gear clear` takes every
-- piece, cosmetic and choice back to a new player's; `gear cosmetic <cosmetic>` owns a cosmetic (Data/Cosmetics) and
-- draws its slot as it, `gear cosmetic all` owns every one.
local function registerGear()
	Conch.register("gear", {
		permissions = { PERMISSION_DEV },
		description = "Give equipment as a boss drop would, or a cosmetic, or clear yours back to a new player's.",
		arguments = function()
			return args.overload({
				{
					description = "Give a piece, or all",
					arguments = {
						args.literal("give"),
						CommandTypes.equipmentOrAll("piece", "The piece, or all."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Open the next outfit slot",
					arguments = { args.literal("slot"), CommandTypes.whoOrYou() },
				},
				{
					description = "Clear your equipment",
					arguments = { args.literal("clear") },
				},
				{
					description = "Give a cosmetic and put it on, or every one",
					arguments = {
						args.literal("cosmetic"),
						CommandTypes.cosmeticOrAll("cosmetic", "The cosmetic, or all."),
						CommandTypes.whoOrYou(),
					},
				},
			})
		end,
		callback = function(verb: string, target: string?, who: string?)
			if verb == "clear" then
				local player = commandContext.Player()
				local isDone = player ~= nil
					and DatabaseService.Update(player, function(profile)
						profile.Equipment = nil
						return true
					end)
				if not player or not isDone then
					commandContext.Log("error", "Your profile is not loaded.")
					return
				end
				EquipmentService.Reload(player)
				commandContext.Log("normal", "Equipment cleared.")
				return
			end

			if verb == "slot" then
				local isFull = false
				local written = commandSaves.Write(target, function(profile)
					-- With none left to sell, the levels' next.
					if
						not EquipmentService.OpenOutfitSlot(profile)
						and not EquipmentService.OpenOutfitSlot(profile, true)
					then
						isFull = true
					end
					return nil
				end, EquipmentService.SyncLooks)
				if #written == 0 then return end
				local names = commandTargets.Names(written)
				if isFull and #written == 1 then
					commandContext.Log("error", `Every outfit slot of {names} is open already.`)
					return
				end
				commandContext.Log("normal", `Opened an outfit slot for {names}.`)
				return
			end

			-- Kept for good and worth nothing to a score: nobody given one is taken off the leaderboards.
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end
			local isCosmetic = verb == "cosmetic"
			local isAll = target == "all"
			local given = 0
			local last = ""
			for _, player in targets do
				for name, id in (if isCosmetic then ECosmeticsIds else EEquipmentIds) :: { [string]: number } do
					if not isAll and string.lower(name) ~= target then continue end
					if isCosmetic then
						local cosmetic = DataCore.Cosmetics.ById[id]
						if not cosmetic or not EquipmentService.GrantCosmetic(player, cosmetic, not isAll) then
							continue
						end
						last = cosmetic.Name
					else
						local item = DataCore.Equipment.ById[id]
						if not item or not EquipmentService.Grant(player, item) then continue end
						ServerNetworkEquipment.Dropped.Fire(player, item.Id)
						last = item.Name
					end
					given += 1
				end
			end

			local names = commandTargets.Names(targets)
			if given == 0 then
				commandContext.Log("error", `Nothing new for {names}: owned already, or still loading.`)
				return
			end
			local what = if isAll then commandContext.Count(given, "thing") else last
			commandContext.Log("normal", `Gave {what} to {names}.`)
		end,
	})
end

local function registerGems()
	Conch.register("gems", {
		permissions = { PERMISSION_DEV },
		description = "Give Gems: to you, a player, several or all.",
		arguments = function()
			return CommandTypes.amount("amount", "How many Gems to add."), CommandTypes.whoOrYou()
		end,
		callback = function(amount: number, who: string?)
			local gems = commandContext.WholeAmount(amount)
			if not gems then return end
			local written = commandSaves.Write(who, function(profile)
				profile.Gems = math.min(profile.Gems + gems, MAX_GEMS)
				return nil
			end)
			if #written == 0 then return end
			commandContext.Log("normal", `Gave {commandContext.Count(gems, "Gem")} to {commandTargets.Names(written)}.`)
		end,
	})
end

-- XP as a run pays it: the level plate fills and turns over (100 XP is a level).
local function registerXp()
	Conch.register("xp", {
		permissions = { PERMISSION_DEV },
		description = "Give XP: 100 is a level up to level 20, more after.",
		arguments = function()
			return CommandTypes.xp("amount", "How much XP to add."), CommandTypes.whoOrYou()
		end,
		callback = function(amount: number, who: string?)
			local xp = commandContext.WholeAmount(amount)
			if not xp then return end
			xp = math.min(xp, MAX_LEVEL * PrizesCore.XP_PER_LEVEL)
			local written = commandSaves.Write(who, function(profile)
				prizes.AddXp(profile, xp)
				profile.Level = math.min(profile.Level, MAX_LEVEL)
				return nil
			end)
			if #written == 0 then return end
			local names = commandTargets.Names(written)
			local level = if #written == 1 then DatabaseService.Get(written[1]) else nil
			local now = if level then " Level " .. level.Level .. " now." else ""
			commandContext.Log("normal", `Gave {commandContext.Number(xp)} XP to {names}.{now}`)
		end,
	})
end

-- `bring <who>` stands players round you and `goto <who>` stands you by one: for a moderator too, to see what somebody
-- is up to. A body held where it is (on a pad, in a pod, in a scene) stays there.
local function registerMoves()
	Conch.register("bring", {
		permissions = { PERMISSION_MOD },
		description = "Bring players to where you stand.",
		arguments = function()
			return CommandTypes.who("who", "A player, several (@Ann,@Bob), or all.")
		end,
		callback = function(who: string)
			local caller = commandContext.Player()
			if not caller then return end
			local targets = commandTargets.Of(who, true)
			if #targets == 0 then return end
			local others = {}
			for _, player in targets do
				if player ~= caller then table.insert(others, player) end
			end
			if #others == 0 then
				commandContext.Log("error", "Pick somebody else: you are here already.")
				return
			end

			local moved, why = bodyMoves.Gather(others, caller)
			if #moved == 0 then
				commandContext.Log("error", why or "Nobody could be moved.")
				return
			end
			commandContext.Log("normal", `Brought {commandTargets.Names(moved)} to you.`)
		end,
	})
	Conch.register("goto", {
		permissions = { PERMISSION_MOD },
		description = "Go to where a player stands.",
		arguments = function()
			return CommandTypes.otherPlayer("who", "The player.")
		end,
		callback = function(who: string)
			local caller = commandContext.Player()
			local found = commandTargets.Of(who, true)
			if not caller or #found == 0 then return end
			if #found > 1 or found[1] == caller then
				commandContext.Log("error", "One other player at a time.")
				return
			end

			local moved, why = bodyMoves.Gather({ caller }, found[1])
			if #moved == 0 then
				commandContext.Log("error", why or "You could not be moved.")
				return
			end
			commandContext.Log("normal", `You are with {found[1].DisplayName}.`)
		end,
	})
end

-- `crown <kills|wave|both|donations>` crowns you as that board's #1 would be, its crown and its aura (its receipt in the lobby, a
-- day's hold); `crown clear` takes every crown and aura back, and a lobby reading you #1 gives them back.
local function registerCrown()
	Conch.register("crown", {
		permissions = { PERMISSION_DEV },
		description = "Wear a champion's crown and aura as a board's #1 would, for a day: kills, wave, both, donations, or clear.",
		arguments = function()
			return CommandTypes.crownBoard("board", "kills, wave, both, donations or clear.")
		end,
		callback = function(board: string)
			local player = commandContext.Player()
			if not player or not DatabaseService.Get(player) then
				commandContext.Log("error", "Your profile is not loaded.")
				return
			end

			local word = string.lower(board)
			local crown = CROWN_WORDS[word]
			if word == "clear" then
				for _, name in LeaderboardsCore.CROWNS do
					LeaderboardService.Uncrown(player, name)
				end
				commandContext.Log("normal", "Crowns taken back.")
			elseif crown then
				LeaderboardService.Crown(player, crown)
				commandContext.Log("normal", "Crowned.")
			else
				commandContext.Log("error", "kills, wave, both, donations or clear.")
			end
		end,
	})
end

-- `donate <robux>` gives you a donation as a tier's receipt would: into your save, onto TOP DONATORS, with the room's
-- show and your receipt. Studio only: anywhere else it would put Robux nobody paid on the live boards.
local function registerDonate()
	Conch.register("donate", {
		permissions = { PERMISSION_DEV },
		description = "Studio only: donate Robux as a receipt would, to try TOP DONATORS, its show and the receipt.",
		arguments = function()
			return CommandTypes.amount("robux", "How many Robux.")
		end,
		callback = function(amount: number)
			local player = commandContext.Player()
			if not RunService:IsStudio() then
				commandContext.Log("error", "Only in Studio: anywhere else it would go on the live boards.")
				return
			end
			if not player then
				commandContext.Log("error", "Run it in the game.")
				return
			end
			local robux = commandContext.WholeAmount(amount)
			if not robux then return end
			if not LeaderboardService.Donate(player, robux) then
				commandContext.Log("error", "Your profile is not loaded.")
				return
			end
			commandContext.Log("normal", `Donated {robux} Robux.`)
		end,
	})
end

-- `trick <roar|shield|stomp|impale|jar|trophy|goober|crystals|hatch|horn|hoard>` sets one of your worn pieces' tricks off now,
-- ready or not (`shield` grows the plate, `impale` rears the Spider Legs unfed, `jar` opens the Phylactery unfilled,
-- `trophy` hangs a skull on the Trophy Belt, `goober` has the Mini GOOBER throw what you need now, `crystals` stands
-- the Crystal Heart's round you and pulls them, `hatch` fills the Egg Sac, `horn` the War Horn, `hoard` Dragon's Hoard):
-- in a match, or in the lobby's shooting range.
-- `emote give <emote|all>` gives emotes for good, `emote slot` opens the wheel's next slot, `emote luck <super|mega>` makes
-- your next dap that one, `emote dap <super|mega|plain>` has a copy of you dap you now, blast and all, and `emote clear` takes
-- back everything but what the rest of the save earns.
local function registerEmote()
	Conch.register("emote", {
		permissions = { PERMISSION_DEV },
		description = "Emotes: give one or all, open a slot of the wheel, choose your next dap's luck, dap yourself, or clear them.",
		arguments = function()
			return args.overload({
				{
					description = "Give an emote, or all",
					arguments = {
						args.literal("give"),
						CommandTypes.emoteOrAll("emote", "The emote, or all."),
						CommandTypes.whoOrYou(),
					},
				},
				{
					description = "Open the wheel's next slot",
					arguments = { args.literal("slot"), CommandTypes.whoOrYou() },
				},
				{
					description = "Your next dap is a super or a mega one",
					arguments = { args.literal("luck"), CommandTypes.dapLuck("luck", "super or mega.") },
				},
				{
					description = "A copy of you daps you now, for real",
					arguments = { args.literal("dap"), CommandTypes.dapKind("luck", "super, mega or plain.") },
				},
				{ description = "Clear your emotes", arguments = { args.literal("clear") } },
			})
		end,
		callback = function(verb: string, what: string?, who: string?)
			if verb == "luck" then
				local player = commandContext.Player()
				if not player then return end
				EmotesService.Force(player, DAP_LUCKS[what or ""] or EDapLuck.Super)
				commandContext.Log("normal", `Your next dap is a {what} one.`)
				return
			end
			if verb == "dap" then
				local player = commandContext.Player()
				if not player then return end
				local isDone, why = EmotesService.DapAlone(player, DAP_LUCKS[what or ""] or EDapLuck.Plain)
				commandContext.Log(if isDone then "normal" else "error", why or `A {what} dap with yourself.`)
				return
			end
			if verb == "slot" then who = what end
			local given: { string } = {}
			if verb == "give" then
				for _, emote in DataCore.Emotes.Every do
					local isAsked = what == "all" or string.lower(emote.Name) == string.lower(what or "")
					if isAsked then table.insert(given, emote.Name) end
				end
				if #given == 0 then
					commandContext.Log("error", `No emote is called {what}.`)
					return
				end
			end
			local written = commandSaves.Write(if verb == "clear" then nil else who, function(profile)
				if verb == "clear" then
					profile.Emotes = nil
				elseif verb == "slot" then
					-- With none left to sell, the levels' next.
					local save = profile.Emotes or {}
					if EmotesCore.Open(save) or EmotesCore.OpenReward(save) then profile.Emotes = save end
				else
					local save = profile.Emotes or {} :: any
					local granted = save.Granted or {}
					for _, name in given do
						granted[name] = true
					end
					save.Granted = granted
					profile.Emotes = save
				end
				return nil
			end)
			if #written == 0 then return end
			local done = if verb == "give"
				then `Gave {table.concat(given, ", ")} to`
				elseif verb == "slot" then "Opened a slot for"
				else "Cleared the emotes of"
			commandContext.Log("normal", `{done} {commandTargets.Names(written)}.`)
		end,
	})
end

local function registerTrick()
	Conch.register("trick", {
		permissions = { PERMISSION_DEV },
		description = "Set off a worn piece's trick now: roar, shield (grows the plate), stomp, impale, jar, trophy, goober, crystals, hatch, horn or hoard.",
		arguments = function()
			return CommandTypes.trickName(
				"trick",
				"roar, shield, stomp, impale, jar, trophy, goober, crystals, hatch, horn or hoard."
			)
		end,
		callback = function(name: string)
			local player = commandContext.Player()
			if not player then return end
			local wanted = string.lower(name)
			local trick: TData.TEquipmentTrick? = if wanted == "roar"
				then "Roar"
				elseif wanted == "shield" then "BoneShield"
				elseif wanted == "stomp" then "Stomp"
				elseif wanted == "impale" then "Impale"
				elseif wanted == "jar" then "SoulJar"
				elseif wanted == "trophy" then "Trophies"
				elseif wanted == "goober" then "Service"
				elseif wanted == "crystals" then "CrystalPull"
				elseif wanted == "hatch" then "Hatch"
				elseif wanted == "horn" then "WarCall"
				elseif wanted == "hoard" then "Hoard"
				else nil
			if not trick then
				commandContext.Log(
					"error",
					"roar, shield, stomp, impale, jar, trophy, goober, crystals, hatch, horn or hoard."
				)
				return
			end
			local isWorn = EquipmentTricksService.Force(player, trick)
			commandContext.Log(
				if isWorn then "normal" else "error",
				if isWorn then `{trick}.` else `You wear nothing that does {trick}.`
			)
		end,
	})
end

-- What a command just turned off for `player`, in their console. Whoever leaves something else out of a run with commands
-- in it (runCheats) adds it here.
local function tellMarked(player: Player)
	if game.PlaceId == EPlaceIds.Game then
		Conch.log_to(
			player,
			"warn",
			"A command was used. Off until the next run: leaderboards, records, trophies, achievements."
		)
		Conch.log_to(
			player,
			"warn",
			"Analytics are off too: for the whole squad this run, and for you until you leave this server."
		)
	else
		Conch.log_to(player, "warn", "A command was used. Off until you leave this server: achievements and analytics.")
	end
	Conch.log_to(player, "warn", "To have them all back, use: imacheater")
end

-- `imacheater` lets your runs count for everything whatever commands you use (the leaderboards, records, trophies,
-- achievements and analytics), to try them with a big score; again, and this run no longer counts.
local function registerCheater()
	Conch.register("imacheater", {
		permissions = { PERMISSION_DEV },
		description = "Keep leaderboards, records, achievements and analytics on even with commands used (again to stop).",
		arguments = function() end,
		callback = function()
			local player = commandContext.Player()
			if not player then return end
			if runCheats.Toggle(player) then
				commandContext.Log(
					"normal",
					"Cheater: everything counts whatever you use, until you leave this server or use this again."
				)
				commandContext.Log("normal", "Back on: leaderboards, records, trophies, achievements and analytics.")
				if not runCheats.IsRunTouched() then return end
				commandContext.Log("warn", "Analytics stay off this run: somebody else in the squad used a command.")
			end
		end,
	})
end

-- `achievements finish` finishes one as if it had just happened (its notice in a match, its moment on the tab in the
-- lobby), `unsee` plays every finished one again on the tab's next look, `clear` forgets them all. None gives a badge.
local function registerAchievements()
	Conch.register("achievements", {
		permissions = { PERMISSION_DEV },
		description = "Test the achievements: finish one or all, play them again on the tab, or forget them.",
		arguments = function()
			return args.overload({
				{
					description = "Finish an achievement, or all, and pay it (no badge)",
					arguments = {
						args.literal("finish"),
						CommandTypes.achievementOrAll("achievement", "Which, or all."),
					},
				},
				{ description = "Play every finished one again on the tab", arguments = { args.literal("unsee") } },
				{ description = "Forget every one finished", arguments = { args.literal("clear") } },
			})
		end,
		callback = function(action: string, name: string?)
			local player = commandContext.Player()
			if not player then return end
			if action == "finish" then
				local entry: AchievementsCore.TAchievement? = nil
				for _, each in AchievementsCore.LIST do
					if string.lower(each.Name) == name then entry = each end
				end
				if not entry and name ~= "all" then return end
				local count = AchievementsService.Finish(player, entry)
				commandContext.Log("normal", `{count} achievement(s) finished.`)
				return
			end

			local isDone = DatabaseService.Update(player, function(profile)
				profile.AchievementsSeen = nil
				if action == "clear" then
					profile.Achievements = {}
					if profile.Waiting then profile.Waiting.Achievements = nil end
					return true
				end
				-- What waits is what the tab plays: one got already waits again, with nothing in it.
				local isWaiting = {}
				for _, waiting in waitingPrizes.On(profile, "Achievements") do
					isWaiting[waiting.Name] = true
				end
				for finished in profile.Achievements do
					if isWaiting[finished] then continue end
					waitingPrizes.Keep(profile, "Achievements", { Name = finished, Prizes = {} })
				end
				return true
			end)
			if isDone then
				commandContext.Log(
					"normal",
					if action == "clear" then "Achievements forgotten." else "The tab plays them again."
				)
			end
		end,
	})
end

-- `analytics` prints every event the server would send Roblox (AnalyticsEventsService) in its output: Studio sends none,
-- so this is how they are seen in a playtest. Again to stop.
local function registerAnalytics()
	Conch.register("analytics", {
		permissions = { PERMISSION_DEV },
		description = "Print every analytics event in the server's output as it happens (again to stop).",
		arguments = function() end,
		callback = function()
			local isOn = AnalyticsEventsService.TogglePrint()
			commandContext.Log("normal", if isOn then "Analytics: printing." else "Analytics: no longer printing.")
		end,
	})
end

-- `targets` less whoever is ranked over the command's runner: nobody is thrown out by somebody under them. The console is
-- told when that leaves none.
function GlobalCommandsService.NotOutranking(targets: { Player }): { Player }
	local caller = commandContext.Player()
	local rank = if caller then ranks[caller] or 0 else 0
	local allowed = {}
	for _, player in targets do
		if player == caller or (ranks[player] or 0) <= rank then table.insert(allowed, player) end
	end
	if #targets > 0 and #allowed == 0 then commandContext.Log("error", "They outrank you.") end

	return allowed
end

-- `text` as Roblox lets `reader` see what `writer` typed; nil when it cannot be told, or there is none. Yields.
local function filtered(text: string?, writer: Player, reader: Player): string?
	if not text or string.match(text, "^%s*$") then return nil end
	local isOk, result = pcall(function()
		return TextService:FilterStringAsync(text, writer.UserId):GetNonChatStringForUserAsync(reader.UserId)
	end)
	return if isOk then result else nil
end

-- `kick <who> [reason]`: yourself too, to see what it says.
local function registerKick()
	Conch.register("kick", {
		permissions = { PERMISSION_MOD },
		description = "Kick a player, or several, from this server: never anybody ranked over you.",
		arguments = function()
			return args.overload({
				{
					description = "Kick a player",
					arguments = {
						CommandTypes.who("who", "The player, or several (@Ann,@Bob)."),
						args.optional(args.string("reason", "What they are told.")),
					},
				},
			})
		end,
		callback = function(who: string, reason: string?)
			local caller = commandContext.Player()
			-- A moderator's command changes nothing in anybody's run.
			local kicked = GlobalCommandsService.NotOutranking(commandTargets.Of(who, true))
			if not caller or #kicked == 0 then return end

			local names = commandTargets.Names(kicked)
			for _, player in kicked do
				local told = filtered(reason, caller, player)
				player:Kick(if told then `Kicked: {told}` else "Kicked by a moderator.")
			end
			commandContext.Log("normal", `Kicked {names}.`)
		end,
	})
end

-- One of Roblox's ban calls. False, the console told why, when it did not go through. Yields.
local function tryBans(method: "BanAsync" | "UnbanAsync", config: { [string]: any }): boolean
	local isOk, err = pcall((Players :: any)[method], Players, config)
	if isOk then return true end

	warn(`[GlobalCommandsService] {method}: {err}`)
	commandContext.Log(
		"error",
		if RunService:IsStudio() then "Roblox doesn't ban in Studio." else "Roblox did not take it. Try again."
	)
	return false
end

-- The user id of `username` and the name as typed, an @ before it taken off; nil when nobody on Roblox is called that.
-- Yields.
local function userIdOf(username: string): (number?, string)
	local name = string.match(username, "^%s*@?(%S+)%s*$")
	if not name then return nil, username end
	local isFound, userId = pcall(Players.GetUserIdFromNameAsync, Players, name)
	return if isFound then userId else nil, name
end

-- `userId`'s rank in the studio's group: their own here, Roblox's word for somebody gone. Nil when Roblox did not
-- answer. Yields.
local function rankOf(userId: number): number?
	local here = Players:GetPlayerByUserId(userId)
	if here then return ranks[here] or 0 end
	if ADMIN_USER_IDS[userId] then return MIN_ADMIN_RANK end
	local isOk, groups = pcall(GroupService.GetGroupsAsync, GroupService, userId)
	if not isOk then return nil end
	for _, group in groups do
		if group.Id == CONSOLE_GROUP_ID then return group.Rank end
	end

	return 0
end

-- How long a ban is for Roblox, and in words; nil, the console told why, for anything but whole days or 0 (for ever).
local function banLength(days: number): (number?, string)
	if days == 0 then return -1, "for ever" end
	if not (days >= 1 and days < math.huge) then
		commandContext.Log("error", "Whole days, or 0 for ever.")
		return nil, ""
	end
	local whole = math.floor(days)
	return whole * DAY_SECONDS, `for {commandContext.Count(whole, "day")}`
end

-- What a banned player reads: what was typed, or a plain line; nil, the console told why, past Roblox's length.
local function banReason(reason: string?): string?
	local why = if reason and string.match(reason, "%S") then reason else "Banned by a moderator."
	if (utf8.len(why) or math.huge) > MAX_BAN_REASON then
		commandContext.Log("error", `The reason is {MAX_BAN_REASON} letters at most.`)
		return nil
	end

	return why
end

-- What a ban adds about the leaderboards it took the banned off: nothing when every board let them go.
local function offBoards(isOff: boolean): string
	return if isOff then "" else " A leaderboard kept them: run unboard with their username."
end

-- `ban <who> <days> [reason]`, `banuser <username> <days> [reason]` (somebody gone already) and `unban <username>`:
-- Roblox's own bans, from every place of the game and on the accounts
-- it takes for theirs, taking them off the leaderboards. Roblox filters the reason itself. `unboard <username>`
-- keeps somebody off the leaderboards for good without a ban (a flag in their save), `reboard` lets them back on.
local function registerBans()
	Conch.register("ban", {
		permissions = { PERMISSION_DEV },
		description = "Ban a player, or several, from the whole game: never you, nor anybody ranked over you.",
		arguments = function()
			return args.overload({
				{
					description = "Ban a player",
					arguments = {
						CommandTypes.otherPlayer("who", "The player, or several (@Ann,@Bob)."),
						CommandTypes.banDays("days", "How many days (0: for ever)."),
						args.optional(args.string("reason", "What they are told.")),
					},
				},
			})
		end,
		callback = function(who: string, days: number, reason: string?)
			local caller = commandContext.Player()
			local found = commandTargets.Of(who, true)
			local isSelf = table.find(found, caller :: Player)
			if isSelf then table.remove(found, isSelf) end
			if isSelf and #found == 0 then commandContext.Log("error", "You can't ban yourself.") end
			local banned = GlobalCommandsService.NotOutranking(found)
			if not caller or #banned == 0 then return end

			-- Anything but 0 is whole days: half a day must not come out as for ever.
			local duration, long = banLength(days)
			local why = banReason(reason)
			if not duration or not why then return end

			local userIds = table.create(#banned)
			for index, player in banned do
				userIds[index] = player.UserId
			end
			-- Read before they go.
			local names = commandTargets.Names(banned)
			local isDone = tryBans("BanAsync", {
				UserIds = userIds,
				Duration = duration,
				DisplayReason = why,
				PrivateReason = `By {caller.Name} ({caller.UserId}), from the admin panel or console.`,
			})
			if not isDone then return end
			local isOff = true
			for _, userId in userIds do
				isOff = LeaderboardService.ForgetUser(userId) and isOff
			end
			commandContext.Log("normal", `Banned {names} {long}.{offBoards(isOff)}`)
		end,
	})
	Conch.register("banuser", {
		permissions = { PERMISSION_DEV },
		description = "Ban somebody by their username, here or gone already: never you, nor anybody ranked over you.",
		arguments = function()
			return args.string("username", "Their username, not their display name."),
				CommandTypes.banDays("days", "How many days (0: for ever)."),
				args.optional(args.string("reason", "What they are told."))
		end,
		callback = function(username: string, days: number, reason: string?)
			local caller = commandContext.Player()
			if not caller then return end
			local duration, long = banLength(days)
			local why = banReason(reason)
			if not duration or not why then return end
			local userId, name = userIdOf(username)
			if not userId then
				commandContext.Log("error", `Nobody on Roblox is called {name}.`)
				return
			end
			if userId == caller.UserId then
				commandContext.Log("error", "You can't ban yourself.")
				return
			end
			local rank = rankOf(userId)
			if not rank then
				commandContext.Log("error", "Roblox did not say what rank they have. Try again.")
				return
			end
			if rank > (ranks[caller] or 0) then
				commandContext.Log("error", "They outrank you.")
				return
			end

			local isDone = tryBans("BanAsync", {
				UserIds = { userId },
				Duration = duration,
				DisplayReason = why,
				PrivateReason = `By {caller.Name} ({caller.UserId}), from the admin panel or console.`,
			})
			if not isDone then return end
			commandContext.Log("normal", `Banned {name} {long}.{offBoards(LeaderboardService.ForgetUser(userId))}`)
		end,
	})
	Conch.register("unban", {
		permissions = { PERMISSION_DEV },
		description = "Let a banned player back in, by their username.",
		arguments = function()
			return args.string("username", "Their username, not their display name.")
		end,
		callback = function(username: string)
			local userId, name = userIdOf(username)
			if not userId then
				commandContext.Log("error", `Nobody on Roblox is called {name}.`)
				return
			end
			if not tryBans("UnbanAsync", { UserIds = { userId } }) then return end
			commandContext.Log("normal", `{name} can play again.`)
		end,
	})
	-- `unboard` keeps them off for good (a flag in their save), `reboard` lets them back on from their next join.
	local function registerBoards(command: string, isOff: boolean, description: string)
		Conch.register(command, {
			permissions = { PERMISSION_DEV },
			description = description,
			arguments = function()
				return args.string("username", "Their username, not their display name.")
			end,
			callback = function(username: string)
				local caller = commandContext.Player()
				if not caller then return end
				local userId, name = userIdOf(username)
				if not userId then
					commandContext.Log("error", `Nobody on Roblox is called {name}.`)
					return
				end
				local rank = rankOf(userId)
				if not rank then
					commandContext.Log("error", "Roblox did not say what rank they have. Try again.")
					return
				end
				if userId ~= caller.UserId and rank > (ranks[caller] or 0) then
					commandContext.Log("error", "They outrank you.")
					return
				end

				local isDone, why = LeaderboardService.SetOffBoards(userId, isOff)
				if not isDone then
					local done = if isOff then `Took {name} off the leaderboards for now, not for good` else "Not done"
					commandContext.Log("error", `{done}: {why}`)
					return
				end
				commandContext.Log(
					"normal",
					if isOff
						then `Took {name} off the leaderboards for good.`
						else `{name} is back on the leaderboards from their next join.`
				)
			end,
		})
	end
	registerBoards(
		"unboard",
		true,
		"Keep somebody off every leaderboard for good by their username, here or gone already, without a ban: "
			.. "never anybody ranked over you."
	)
	registerBoards("reboard", false, "Let somebody unboarded back onto the leaderboards, from their next join.")
end

-- `plus`, `premium` and `policy` stand in for what Roblox says of you: on, off, or reset (Roblox's word again).
-- `trials end` ends every free trial of yours that is on (its question then comes in the lobby); `trials clear` forgets
-- them all as well, so each offer can be tried again.
local function registerTrials()
	Conch.register("trials", {
		permissions = { PERMISSION_DEV },
		description = "End your free trials now, or forget them all to try each again.",
		arguments = function()
			return args.overload({
				{ description = "End every trial on", arguments = { args.literal("end") } },
				{ description = "End and forget them all", arguments = { args.literal("clear") } },
			})
		end,
		callback = function(word: string)
			local player = commandContext.Player()
			if not player then return end
			if word == "clear" then
				TrialsService.Forget(player)
				commandContext.Log("normal", "Every free trial forgotten: each can be tried again.")
				return
			end
			local count = TrialsService.EndAll(player)
			if count == 0 then
				commandContext.Log("error", "No free trial of yours is on.")
				return
			end
			commandContext.Log("normal", `Ended {count} free trial{if count == 1 then "" else "s"}.`)
		end,
	})
end

-- `starterpack 30` leaves your Starter Pack 30 seconds; `starterpack clear` forgets its clock, which the next lobby you
-- load into starts again. With the pack held, `take offer` it first to see its badge.
local function registerStarterPack()
	Conch.register("starterpack", {
		permissions = { PERMISSION_DEV },
		description = "Set how long your Starter Pack is still offered, or forget its clock.",
		arguments = function()
			return args.overload({
				{
					description = "Leave it this many seconds",
					arguments = { CommandTypes.amount("seconds", "How many seconds.") },
				},
				{ description = "Forget its clock", arguments = { args.literal("clear") } },
			})
		end,
		callback = function(word: number | string)
			local player = commandContext.Player()
			if not player then return end
			local seconds = if type(word) == "number" then math.max(math.floor(word), 1) else nil
			if not ShopService.SetStarterLeft(player, seconds) then
				commandContext.Log("error", "Your profile is not loaded.")
				return
			end
			commandContext.Log(
				"normal",
				if seconds
					then `Your Starter Pack is offered for {seconds} s more.`
					else "Your Starter Pack's clock is forgotten: it starts in the next lobby you load into."
			)
		end,
	})
end

local function registerStandIn(name: string, description: string, set: (Player, boolean?) -> ())
	Conch.register(name, {
		permissions = { PERMISSION_DEV },
		description = description,
		arguments = function()
			return args.overload({
				{ description = "On", arguments = { args.literal("on") } },
				{ description = "Off", arguments = { args.literal("off") } },
				{ description = "As Roblox says", arguments = { args.literal("reset") } },
			})
		end,
		callback = function(word: string)
			local player = commandContext.Player()
			if not player then return end
			local value: boolean? = if word == "on" then true elseif word == "off" then false else nil
			set(player, value)
			commandContext.Log("normal", `{name}: {word}.`)
		end,
	})
end

Conch.initiate_default_lifecycle()

-- Every server command run, after its permission check: its runner's run is off the leaderboards from now. A command
-- that saves or ends the run inside its own callback marks first itself (this hook runs after it).
Conch.on_command_run(function(context)
	local player = (context.who :: any).player :: Player?
	if not player then return end
	-- Conch 0.3.1 tells the runner only that something went wrong on the server.
	if not context.ok and Conch.has_permissions(context.who, PERMISSION_DEV) then
		Conch.log_to(player, "error", tostring(context.result[1]))
	end
	if UNMARKED[context.command] then return end
	runCheats.Mark(player)
end)

runCheats.OnMarked:Connect(tellMarked)

GlobalCommandsService.OnStart = function()
	registerGear()
	registerTrick()
	registerEmote()
	registerCrown()
	registerDonate()
	registerCheater()
	registerAnalytics()
	registerAchievements()
	registerKick()
	registerBans()
	registerGems()
	registerXp()
	registerMoves()
	registerStandIn(
		"plus",
		"Count as a Roblox Plus member or not (the Plus weapon's offer).",
		ShopService.SetPlusOverride
	)
	registerStandIn(
		"premium",
		"Count as a Premium member or not (the AFK world's doubled Gems).",
		ShopService.SetPremiumOverride
	)
	registerStandIn(
		"policy",
		"Paid random items off (on) or allowed (off) for you: the shop, spins and brews.",
		ShopService.SetRestrictedOverride
	)
	registerTrials()
	registerStarterPack()
	registerStandIn(
		"trial",
		"Try the passes a Roblox free trial unlocks (STYLE PASS) for this session, or not.",
		ShopService.SetTrialOverride
	)
end

GlobalCommandsService.OnPlayerConnected = function(player)
	GlobalCommandsService.AssignRoles(player)
end :: TPlayerEvents.OnPlayerConnected

GlobalCommandsService.OnPlayerDisconnected = function(player)
	runCheats.Forget(player)
	ranks[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(GlobalCommandsService)
