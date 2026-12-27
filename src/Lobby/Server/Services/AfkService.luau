-- The AFK world on the server (AfkCore). In it, every player whose profile is loaded is paid Gems and XP each interval
-- just for being there, a session's time and totals are kept and carried over a rejoin, an idle client is moved to
-- another server of it before Roblox's idle kick, and LOBBY or the keeper's prompt sends a player back to the lobby. In
-- the lobby, the keeper's prompt sends a player to the AFK world.
--
-- The payout writes the profile's cache only: DocumentService saves it on its own (CLAUDE.md, Persistence).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local ShopService = require(ServerScriptService.GlobalServer.Services.ShopService)
local VisitsService = require(ServerScriptService.GlobalServer.Services.VisitsService)
local LobbyService = require(script.Parent.LobbyService)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local BoxesCore = require(ReplicatedStorage.GlobalShared.Core.BoxesCore)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local PrizesCore = require(ReplicatedStorage.GlobalShared.Core.PrizesCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local prizes = require(ServerScriptService.GlobalServer.Utils.prizes)
local getCharacterEntityFromPlayer =
	require(ReplicatedStorage.GlobalShared.Utils.Functions.getCharacterEntityFromPlayer)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkAfk = NetworkMeta.Server.Afk
local ClientNetworkAfk = NetworkMeta.Client.Afk

local AfkService = {}

local Tune = table.freeze({
	-- Sessions are looked at this often; a payout is never later than this past its time.
	TICK_SECONDS = 0.5,
	-- A player may ask to be moved (a rejoin, LOBBY, the prompt) at most this often: each one is a teleport.
	MOVE_COOLDOWN_SECONDS = 10,
	-- A rejoin asked this soon after arriving is refused: a client stuck asking would bounce between servers.
	REJOIN_MIN_STAY_SECONDS = 60,
})

type TSession = {
	-- os.clock() the session began, set back by the seconds a rejoin carried.
	StartedAt: number,
	NextAt: number,
	Gems: number,
	Xp: number,
	Snacks: number,
	-- Whether the profile has loaded: nothing is paid before.
	IsLoaded: boolean,
	ArrivedAt: number,
}

local isAfkWorld = AfkCore.IsAfkWorld()
local rates = AfkCore.ReadRates(nil)
local random = Random.new()
local sessions: { [Player]: TSession } = {}
-- os.clock() of each player's last move asked for, and the players being moved now.
local movedAt: { [Player]: number } = {}
local moving: { [Player]: true } = {}

-- What an interval pays `player` now: nothing with the payout switched off (SwitchesCore).
local function payoutOf(player: Player): (number, number)
	if not SwitchesCore.IsSystemOn(ESystems.AfkPay) then return 0, 0 end
	return AfkCore.Payout(rates, ShopService.IsPremium(player))
end

-- Sends a player the session as it stands.
function AfkService.SendSession(player: Player)
	local session = sessions[player]
	if not session or not session.IsLoaded then return end
	local now = os.clock()
	local gems, xp = payoutOf(player)
	ServerNetworkAfk.Session.Fire(
		player,
		math.floor(now - session.StartedAt),
		session.Gems,
		session.Xp,
		session.Snacks,
		math.max(session.NextAt - now, 0),
		rates.IntervalSeconds,
		gems,
		xp
	)
end

-- What the teleport data of a player arriving in the AFK world carried over from their last server, capped: (seconds,
-- Gems, XP, snacks), zeros for a fresh visit.
local function carriedOver(player: Player): (number, number, number, number)
	local joinData = player:GetJoinData()
	local data = if type(joinData) == "table" then joinData.TeleportData else nil
	local carried = if type(data) == "table" then data.Afk else nil
	if type(carried) ~= "table" then return 0, 0, 0, 0 end

	local cap = AfkCore.MAX_CARRIED
	local function read(value: any, max: number): number
		if type(value) ~= "number" or value ~= value then return 0 end
		return math.clamp(value, 0, max)
	end
	return read(carried.Seconds, cap.Seconds),
		math.floor(read(carried.Gems, cap.Gems)),
		read(carried.Xp, cap.Xp),
		math.floor(read(carried.Snacks, cap.Snacks))
end

local function pay(player: Player, session: TSession)
	local gems, xp = payoutOf(player)
	if gems <= 0 and xp <= 0 then return end
	local hasSnack = BoxesCore.HasOut() and AfkCore.RollsSnack(rates, random)
	local isPaid = DatabaseService.Update(player, function(profile)
		-- Full, it rolls none.
		hasSnack = hasSnack and BoxesCore.SnacksOf(profile.Snacks, false) < BoxesCore.MAX_SNACKS
		local paid = { PrizesCore.Gems(gems), PrizesCore.Xp(xp) }
		if hasSnack then table.insert(paid, PrizesCore.Snacks(1)) end
		prizes.Grant(profile, paid)
		AnalyticsEventsService.SetSource(profile, EEconomySources.Afk)
		return true
	end)
	if not isPaid then return end

	session.Gems += gems
	session.Xp += xp
	if hasSnack then session.Snacks = math.min(session.Snacks + 1, AfkCore.MAX_CARRIED.Snacks) end
	ServerNetworkAfk.Paid.Fire(player, gems, xp, hasSnack)
end

local function step()
	local now = os.clock()
	for player, session in sessions do
		if not session.IsLoaded or now < session.NextAt then continue end
		-- Paid once however late the tick: a hitch never pays twice.
		session.NextAt = math.max(session.NextAt + rates.IntervalSeconds, now)
		pay(player, session)
		AfkService.SendSession(player)
	end
end

-- Teleports `player` to `placeId` (this place: another server of it), with `data` in its teleport data. Returns
-- whether the teleport was started; a refusal is told to the player.
local function move(player: Player, placeId: number, data: { [string]: any }?): boolean
	if moving[player] then return false end
	if RunService:IsStudio() or placeId == 0 then
		ServerNetworkAfk.Failed.Fire(player, AfkCore.EFail.Studio)
		return false
	end

	-- A player on a pad leaves its party first, as one walking off it does.
	LobbyService.Leave(player)
	moving[player] = true
	local options = Instance.new("TeleportOptions")
	if data then options:SetTeleportData(data) end
	local ok, err = pcall(TeleportService.TeleportAsync, TeleportService, placeId, { player }, options)
	if ok then
		VisitsService.MarkSent(player, if placeId == EPlaceIds.Lobby then "lobby" else "AFK world")
		return true
	end

	moving[player] = nil
	warn(`[AfkService] teleport for {player.Name} failed: {err}`)
	ServerNetworkAfk.Failed.Fire(player, AfkCore.EFail.Teleport)
	return false
end

-- Whether `player` may ask for a move now; asking stamps it.
local function canMove(player: Player): boolean
	local now = os.clock()
	local last = movedAt[player]
	if last and now - last < Tune.MOVE_COOLDOWN_SECONDS then return false end
	movedAt[player] = now
	return true
end

-- The keeper's prompt and LOBBY: from the lobby to the AFK world, and back.
local function travel(player: Player)
	if not getCharacterEntityFromPlayer(player) then return end
	if not DatabaseService.Get(player) then return end
	if not canMove(player) then return end
	move(player, if isAfkWorld then EPlaceIds.Lobby else EPlaceIds.Afk, nil)
end

local function begin(player: Player)
	local seconds, gems, xp, snacks = carriedOver(player)
	local now = os.clock()
	sessions[player] = {
		StartedAt = now - seconds,
		NextAt = now + rates.IntervalSeconds,
		Gems = gems,
		Xp = xp,
		Snacks = snacks,
		IsLoaded = DatabaseService.Get(player) ~= nil,
		ArrivedAt = now,
	}
end

AfkService.OnStart = function()
	local prompt = AfkCore.FindPrompt()
	if prompt then
		prompt.HoldDuration = AfkCore.PROMPT_HOLD_SECONDS
		prompt.Triggered:Connect(travel)
	else
		warn("[AfkService] no keeper's prompt here: nobody travels between the lobby and the AFK world through it")
	end
	if not isAfkWorld then return end

	for _, player in Players:GetPlayers() do
		if not sessions[player] then begin(player) end
	end
	task.spawn(function()
		while true do
			task.wait(Tune.TICK_SECONDS)
			step()
		end
	end)
end

AfkService.OnPlayerConnected = function(player: Player)
	if not isAfkWorld then return end
	begin(player)
end :: TPlayerEvents.OnPlayerConnected

AfkService.OnDataLoaded = function(player: Player)
	local session = sessions[player]
	if not session then return end
	session.IsLoaded = true
	-- The first interval counts from the profile, not the join: nothing could be paid before it.
	session.NextAt = os.clock() + rates.IntervalSeconds
	AfkService.SendSession(player)
end :: TPlayerEvents.OnDataLoaded

AfkService.OnPlayerDisconnected = function(player: Player)
	sessions[player] = nil
	movedAt[player] = nil
	moving[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

-- A new interval applies from the next payout on.
ConfigsCore.Observe(EConfigKeys.Afk, function(raw: any)
	rates = AfkCore.ReadRates(raw)
	for player in sessions do
		AfkService.SendSession(player)
	end
end)

SwitchesCore.Observe(function()
	for player in sessions do
		AfkService.SendSession(player)
	end
end)

-- A player's own membership changes their rate.
Players.PlayerMembershipChanged:Connect(function(player: Player)
	AfkService.SendSession(player)
end)

-- A teleport that failed after it started hands the player back to this server.
TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	if not moving[player] then return end
	moving[player] = nil
	warn(`[AfkService] teleport for {player.Name} failed: {result.Name} {message}`)
	ServerNetworkAfk.Failed.Fire(player, AfkCore.EFail.Teleport)
end)

-- Checks the place, the session and how long the player has been here; the idleness itself only the client can see,
-- and a rejoin asked for too early only moves the asker.
ClientNetworkAfk.Rejoin.On(function(player: Player)
	if not isAfkWorld then return end
	local session = sessions[player]
	if not session or not session.IsLoaded then return end
	if os.clock() - session.ArrivedAt < Tune.REJOIN_MIN_STAY_SECONDS then return end
	if not canMove(player) then return end

	move(player, game.PlaceId, {
		Afk = {
			Seconds = math.floor(os.clock() - session.StartedAt),
			Gems = session.Gems,
			Xp = session.Xp,
			Snacks = session.Snacks,
		},
	})
end)

ClientNetworkAfk.Leave.On(function(player: Player)
	if not isAfkWorld then return end
	travel(player)
end)

return Ignis.Register(AfkService)
