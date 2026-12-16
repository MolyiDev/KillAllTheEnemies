-- Admin abuse (AbuseCore): what an admin sets loose on this server, or on every server of the game, for a while. This side
-- starts it, pays what it pays and ends it; each client draws it on the world and the bodies (AbuseController), and the
-- Game place does what only a match has (MatchAbuseService). Its console commands are `abuse` and `announce`.
local MessagingService = game:GetService("MessagingService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TextService = game:GetService("TextService")
local Conch = require(ReplicatedStorage.Packages.conch)
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local commandContext = require(ServerScriptService.GlobalServer.Utils.commandContext)
local commandSaves = require(ServerScriptService.GlobalServer.Utils.commandSaves)
local commandTargets = require(ServerScriptService.GlobalServer.Utils.commandTargets)
local AbuseCore = require(ReplicatedStorage.GlobalShared.Core.AbuseCore)
local CommandTypes = require(ReplicatedStorage.Types.CommandTypes)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkAbuse = NetworkMeta.Server.Abuse
local args = Conch.args

local AbuseService = {}

-- (kind, the players it is for, what each is paid) as one begins, and (kind, its players) as it ends.
AbuseService.OnStarted = Signal.new()
AbuseService.OnEnded = Signal.new()

local PERMISSION_DEV = "command.dev"
local TOPIC = "AdminAbuse"
local MAX_GEMS = 2 ^ 32 - 1

-- Who did it, kept as words: they may be in another server.
type TBy = { Name: string, UserId: number }
-- One going on. Until: os.clock; Players: whose it is, for one that is personal.
type TRunning = { Kind: AbuseCore.TKind, By: TBy, Until: number, Amount: number, Players: { Player } }
-- What one server tells the others.
type TMessage = { From: string, Kind: number?, Value: number?, Text: string?, By: TBy }

local running: { [number]: TRunning } = {}
-- When each admin last announced (os.clock).
local announcedAt: { [number]: number } = {}

local function idsOf(players: { Player }): { number }
	local userIds = table.create(#players)
	for index, player in players do
		userIds[index] = player.UserId
	end

	return userIds
end

-- Told to `player` alone as they join late, or to everybody.
local function tell(entry: TRunning, player: Player?)
	local start = {
		Kind = entry.Kind.Id,
		Seconds = math.max(entry.Until - os.clock(), 0),
		By = entry.By.Name,
		ById = entry.By.UserId,
		Amount = entry.Amount,
		Players = idsOf(entry.Players),
		IsLate = player ~= nil,
	}
	if player then
		ServerNetworkAbuse.Started.Fire(player, start)
	else
		ServerNetworkAbuse.Started.FireAll(start)
	end
end

function AbuseService.Stop(kindId: number)
	local entry = running[kindId]
	if not entry then return end
	running[kindId] = nil
	ServerNetworkAbuse.Ended.FireAll(kindId)
	AbuseService.OnEnded:Fire(entry.Kind, entry.Players)
end

-- A part of the rain of Gems to everybody here, until it is over.
local function payGems(entry: TRunning)
	local part = math.max(entry.Amount // AbuseCore.RAIN_PARTS, 1)
	local paid: { [Player]: number } = {}
	for index = 1, AbuseCore.RAIN_PARTS do
		task.wait(AbuseCore.RAIN_SECONDS / AbuseCore.RAIN_PARTS)
		if running[entry.Kind.Id] ~= entry then return end
		for _, player in Players:GetPlayers() do
			local before = paid[player] or 0
			-- The last part is what is left, for whoever was here for all of it.
			local isWhole = index == AbuseCore.RAIN_PARTS and before == part * (index - 1)
			local amount = if isWhole then entry.Amount - before else math.min(part, entry.Amount - before)
			if amount <= 0 then continue end
			local isPaid = commandSaves.WriteTo(player, function(profile)
				profile.Gems = math.min(profile.Gems + amount, MAX_GEMS)
				return true
			end)
			if isPaid then paid[player] = before + amount end
		end
	end
end

-- Begins `kind` here: `value` is the seconds it lasts, or what it pays each player. `players` for one that is personal.
-- One of the same kind going on starts over (a personal one joined by the players it had). False where it has no place.
function AbuseService.Start(kind: AbuseCore.TKind, value: number, by: TBy, players: { Player }): boolean
	if kind.IsMatchOnly and game.PlaceId ~= EPlaceIds.Game then return false end

	local seconds = if kind.Pays
		then AbuseCore.RAIN_SECONDS
		else math.clamp(math.floor(value), 1, AbuseCore.MAX_SECONDS)
	local amount = if kind.Pays then math.clamp(math.floor(value), 1, AbuseCore.MAX_RAIN[kind.Pays]) else 0
	local entry: TRunning = {
		Kind = kind,
		By = by,
		Until = os.clock() + (if kind.IsInstant then 0 else seconds),
		Amount = amount,
		Players = players,
	}
	if kind.IsInstant then
		tell(entry)
		return true
	end

	local opposite = AbuseCore.OPPOSITES[kind.Id]
	if opposite then AbuseService.Stop(opposite) end
	local before = running[kind.Id]
	if before then
		for _, player in before.Players do
			if player.Parent and not table.find(players, player) then table.insert(players, player) end
		end
	end
	running[kind.Id] = entry
	tell(entry)
	AbuseService.OnStarted:Fire(kind, players, amount)
	if kind.Pays == "Gems" then task.spawn(payGems, entry) end
	task.delay(seconds, function()
		if running[kind.Id] == entry then AbuseService.Stop(kind.Id) end
	end)

	return true
end

-- The same in every other server. False when Roblox would not carry it.
local function publish(message: TMessage): boolean
	local isOk, err = pcall(MessagingService.PublishAsync, MessagingService, TOPIC, message)
	if not isOk then warn(`[AbuseService] publish: {err}`) end

	return isOk
end

local function byOf(player: Player): TBy
	return { Name = player.DisplayName, UserId = player.UserId }
end

-- `abuse <kind> <seconds or amount> [here|everywhere] [who]`; `abuse stop` ends every one here.
local function registerAbuse()
	Conch.register("abuse", {
		permissions = { PERMISSION_DEV },
		description = "Admin abuse for a while: disco, moon, gemrain, goldrain, giant, tiny, speed, power or launch, or stop.",
		arguments = function()
			return CommandTypes.abuseKind("kind", "What to set loose, or stop."),
				args.optional(
					CommandTypes.seconds("value", "How many seconds, or how much a rain pays each (default 30).")
				),
				args.optional(CommandTypes.serverScope("where", "here, or everywhere: every server of the game.")),
				CommandTypes.whoOrYou()
		end,
		callback = function(word: string, value: number?, where: string?, who: string?)
			local player = commandContext.Player()
			if not player then return end
			if word == "stop" then
				local count = 0
				for kindId in table.clone(running) do
					AbuseService.Stop(kindId)
					count += 1
				end
				commandContext.Log(
					if count > 0 then "normal" else "error",
					if count > 0 then "Stopped it all." else "Nothing is going on."
				)
				return
			end

			local kind = AbuseCore.ByWord[word]
			local isEverywhere = where == "everywhere"
			if kind.IsPersonal and isEverywhere then
				commandContext.Log("error", "That one is for players you pick.")
				return
			end
			-- What helps nobody's score marks nobody: OVERPOWERED does.
			local targets = if kind.IsPersonal then commandTargets.Of(who, kind.Name ~= "Power") else {}
			if kind.IsPersonal and #targets == 0 then return end
			local asked = value or 30
			local isOn = AbuseService.Start(kind, asked, byOf(player), targets)
			if not isOn and not isEverywhere then
				commandContext.Log("error", "That one is only for a match.")
				return
			end

			if isEverywhere then
				local message: TMessage = { From = game.JobId, Kind = kind.Id, Value = asked, By = byOf(player) }
				if not publish(message) then
					commandContext.Log("error", `{kind.Title}: here only. Roblox did not reach the other servers.`)
					return
				end
			end
			local reach = if kind.IsPersonal
				then ` for {commandTargets.Names(targets)}`
				elseif isEverywhere then ", in every server"
				else ""
			commandContext.Log("normal", `{kind.Title}{reach}.`)
		end,
	})
end

-- `announce <text> [here|everywhere]`: on everybody's screen, as Roblox's filter leaves it, and no more than one a minute an
-- admin (its rule for what a player writes and everybody reads).
local function registerAnnounce()
	Conch.register("announce", {
		permissions = { PERMISSION_DEV },
		description = "Put your words across everybody's screen, here or in every server. One a minute.",
		arguments = function()
			return args.string("text", "What to say, in quotes."),
				args.optional(CommandTypes.serverScope("where", "here, or everywhere: every server of the game."))
		end,
		callback = function(text: string, where: string?)
			local player = commandContext.Player()
			if not player then return end
			local length = utf8.len(text)
			if not length or length == 0 or length > AbuseCore.MAX_LETTERS then
				commandContext.Log("error", `Between 1 and {AbuseCore.MAX_LETTERS} letters.`)
				return
			end
			local left = (announcedAt[player.UserId] or -math.huge) + AbuseCore.ANNOUNCE_SPACING - os.clock()
			if left > 0 then
				commandContext.Log("error", `One a minute: {math.ceil(left)} seconds left.`)
				return
			end
			announcedAt[player.UserId] = os.clock()

			local isOk, said = pcall(function()
				return TextService:FilterStringAsync(text, player.UserId):GetNonChatStringForBroadcastAsync()
			end)
			if not isOk then
				announcedAt[player.UserId] = nil
				commandContext.Log("error", "Roblox could not check the words. Try again.")
				return
			end
			ServerNetworkAbuse.Announced.FireAll(player.DisplayName, player.UserId, said)
			if where ~= "everywhere" then
				commandContext.Log("normal", "Everybody here saw it.")
				return
			end
			local isSent = publish({ From = game.JobId, Text = said, By = byOf(player) })
			commandContext.Log(
				if isSent then "normal" else "error",
				if isSent then "Every server saw it." else "Here only. Roblox did not reach the other servers."
			)
		end,
	})
end

AbuseService.OnStart = function()
	registerAbuse()
	registerAnnounce()

	-- Yields, and Studio has no messages between servers.
	task.spawn(function()
		local isOk, err = pcall(MessagingService.SubscribeAsync, MessagingService, TOPIC, function(received: any)
			local message: TMessage = received.Data
			-- A server hears itself.
			if message.From == game.JobId then return end
			if message.Text then
				ServerNetworkAbuse.Announced.FireAll(message.By.Name, message.By.UserId, message.Text)
				return
			end
			local kind = AbuseCore.ById[message.Kind :: number]
			if kind then AbuseService.Start(kind, message.Value :: number, message.By, {}) end
		end)
		if not isOk then warn(`[AbuseService] subscribe: {err}`) end
	end)
end

AbuseService.OnPlayerConnected = function(player: Player)
	for _, entry in running do
		tell(entry, player)
	end
end :: TPlayerEvents.OnPlayerConnected

AbuseService.OnPlayerDisconnected = function(player: Player)
	for _, entry in running do
		local at = table.find(entry.Players, player)
		if at then table.remove(entry.Players, at) end
	end
end :: TPlayerEvents.OnPlayerDisconnected

return Ignis.Register(AbuseService)
