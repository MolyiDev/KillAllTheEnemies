-- The tutorial from the lobby's side, on the server (PlanTutorial.md sections 5 and 7, LobbyTutorialCore). A new player is
-- sent straight on to its run, on a server of their own, before they have seen the lobby: under their loading screen,
-- once their client says it is ready. Back from it, each player's client is told the step they are on, as their profile
-- loads and as it changes, and the tutorial is closed as their party leaves. The gifts are given where they are bought
-- (LoadoutService, ClassesService), at no price.
--
-- Nobody is ever kept from playing by it: a teleport that fails or never starts, a tutorial left MOST_ARRIVALS times or
-- switched off (ESystems.Tutorial) leaves them in an ordinary lobby.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local AnalyticsEventsService = require(ServerScriptService.GlobalServer.Services.AnalyticsEventsService)
local DatabaseService = require(ServerScriptService.GlobalServer.Services.DatabaseService)
local JoinData = require(ServerScriptService.GlobalServer.Utils.JoinData)
local hasPlayed = require(ServerScriptService.GlobalServer.Utils.hasPlayed)
local AbilitiesCore = require(ReplicatedStorage.GlobalShared.Core.AbilitiesCore)
local ConfigsCore = require(ReplicatedStorage.GlobalShared.Core.ConfigsCore)
local InvitesCore = require(ReplicatedStorage.GlobalShared.Core.InvitesCore)
local LoadoutCore = require(ReplicatedStorage.GlobalShared.Core.LoadoutCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local AfkCore = require(ReplicatedStorage.Shared.Core.AfkCore)
local LobbyTutorialCore = require(ReplicatedStorage.Shared.Core.LobbyTutorialCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local playerPresence = require(ReplicatedStorage.GlobalShared.Utils.playerPresence)
local EConfigKeys = require(ReplicatedStorage.Types.Enums.EConfigKeys)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local TJoinData = require(ReplicatedStorage.Types.TJoinData)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ServerNetworkLobby = NetworkMeta.Server.Lobby
local ClientNetworkLobby = NetworkMeta.Client.Lobby
local ESteps = LobbyTutorialCore.ESteps
local ESeen = LobbyTutorialCore.ESeen

local LobbyTutorialService = {}

local Tune = table.freeze({
	-- Whoever has been in it this often and never through it is let into the lobby.
	MOST_ARRIVALS = 3,
	-- From their client saying it is ready to the teleport: one sent on at once could freeze and crash (Roblox's own advice).
	SETTLE_SECONDS = 2,
	-- Teleports tried in one join, each this long after one Roblox said had failed. One it says nothing of is waited for
	-- ANSWER_SECONDS, and no try starts later than that after the first: all of it is inside the loading screen's own
	-- patience (LoadingScreen.client's READY_CAP_SECONDS).
	TRIES = 3,
	RETRY_SECONDS = 2,
	ANSWER_SECONDS = 30,
	-- A fresh server has the live switches in about a second.
	SWITCHES_WAIT_SECONDS = 5,
})

-- The onboarding funnel's step (AnalyticsEventsService) for what a client says it has got to.
local SEEN_STEPS: { [number]: string } = table.freeze({
	[ESeen.Lifted] = "LobbyScreenLifted",
	[ESeen.WeaponsAsked] = "WeaponsAsked",
	[ESeen.WeaponsOpened] = "WeaponsOpened",
	[ESeen.GunAsked] = "GiftGunAsked",
	[ESeen.CharacterAsked] = "CharacterAsked",
	[ESeen.CharacterOpened] = "CharacterOpened",
	[ESeen.LevelAsked] = "DecoyLevelAsked",
	[ESeen.Freed] = "LobbyIsTheirs",
})

-- A player on their way to the run: its server and the token they carry there (JoinData), and whether this try of it
-- has failed.
type TTrip = { ServerId: string, Token: string, HasFailed: boolean }

-- The AFK world runs the lobby's code with no way to play from it.
local isAfkWorld = AfkCore.IsAfkWorld()
-- The step each client was last told; nobody is told None before there was one.
local told: { [Player]: number } = {}
local trips: { [Player]: TTrip } = {}
-- Whose client has said it is ready to be sent on.
local readyPlayers: { [Player]: boolean } = {}
-- On their way to a friend's match (Hold).
local held: { [Player]: boolean } = {}
-- Invited into a friend's match and not let in: theirs to be sent after all (Send).
local turnedAway: { [Player]: boolean } = {}

-- The gift of the step a player was on is theirs now, by the profile.
local function logGift(player: Player, profile: TProfile.TProfile, was: number)
	if was == ESteps.Weapon and LoadoutCore.LevelOf(profile.Loadout.Owned, LobbyTutorialCore.GUN) then
		AnalyticsEventsService.LogOnboarding(player, "GiftGunTaken")
	elseif was == ESteps.Ability then
		local class = LobbyTutorialCore.CLASS
		local ability = AbilitiesCore.AbilityAt(class, LobbyTutorialCore.SLOT)
		if ability and AbilitiesCore.LevelOf(profile.AbilityLevels, class, ability) > 1 then
			AnalyticsEventsService.LogOnboarding(player, "DecoyLevelTaken")
		end
	end
end

local function tell(player: Player, profile: TProfile.TProfile)
	if isAfkWorld then return end
	local step = if trips[player] or held[player] then ESteps.Sent else LobbyTutorialCore.StepOf(profile)
	local was = told[player] or ESteps.None
	if step == was then return end
	told[player] = step
	logGift(player, profile, was)
	ServerNetworkLobby.TutorialStep.Fire(player, step)
end

-- ============================== On to its run

-- One try at the teleport, onto a reserved server of theirs alone (`trip`'s, the same at every try). In a thread of its
-- own: the call may never come back.
local function launch(player: Player, trip: TTrip)
	task.spawn(function()
		local ok, result: any = pcall(function(): boolean
			-- With no access code: a tutorial takes no friends, so it is never listed for them.
			JoinData.StoreAsync(trip.Token, {
				SupposedPlayers = 1,
				PadName = "Tutorial",
				MapName = MapsCore.TUTORIAL,
				IsTutorial = true,
				HostUserId = player.UserId,
				SentAtMs = DateTime.now().UnixTimestampMillis,
			})
			-- Gone, or let into the lobby meanwhile.
			if not player.Parent or trips[player] ~= trip then return false end
			local options = Instance.new("TeleportOptions")
			options.ReservedServerId = trip.ServerId
			options:SetTeleportData({ SecureToken = trip.Token })
			TeleportService:TeleportAsync(EPlaceIds.Game, { player }, options)
			return true
		end)
		if not ok then
			warn(`[LobbyTutorialService] sending {player.Name} to the tutorial failed: {result}`)
			trip.HasFailed = true
			return
		end
		if result then AnalyticsEventsService.LogOnboarding(player, "SentToTutorial") end
	end)
end

-- `player` stays: the lobby is theirs, as it is to anybody (`why`: LogTutorialMissed's).
local function letIn(player: Player, why: string)
	trips[player] = nil
	if not player.Parent then return end
	AnalyticsEventsService.LogTutorialMissed(player, why)
	local profile = DatabaseService.Get(player)
	if profile then tell(player, profile) end
end

-- Yields until `player` can be sent on to another place: their client runs with its loading screen drawn, no ad is over
-- it, and it has had a moment to settle. With no limit: one still loading is never sent, however long it takes, as a
-- teleport then can freeze it for good. They may have left meanwhile: check their Parent.
function LobbyTutorialService.WaitReadyAsync(player: Player)
	while player.Parent and not readyPlayers[player] do
		task.wait(0.25)
	end
	playerPresence.WaitAsync(player)
	if player.Parent then task.wait(Tune.SETTLE_SECONDS) end
end

local function isSwitchedOff(): boolean
	return not SwitchesCore.IsSystemOn(ESystems.Tutorial) or not MapsCore.IsOn(MapsCore.MAPS[MapsCore.TUTORIAL])
end

-- Yields until they are gone, or let in.
local function travel(player: Player, trip: TTrip)
	-- Off, it is off for whoever is first on a fresh server too.
	ConfigsCore.WaitFor(EConfigKeys.Disabled, Tune.SWITCHES_WAIT_SECONDS)
	if isSwitchedOff() then
		letIn(player, "SwitchedOff")
		return
	end
	LobbyTutorialService.WaitReadyAsync(player)
	if not player.Parent then return end
	AnalyticsEventsService.LogOnboarding(player, "LobbyLoaded")

	local startedAt = os.clock()
	for try = 1, Tune.TRIES do
		trip.HasFailed = false
		launch(player, trip)
		local triedAt = os.clock()
		while player.Parent and not trip.HasFailed and os.clock() - triedAt < Tune.ANSWER_SECONDS do
			task.wait(0.25)
		end
		if not player.Parent then return end
		if not trip.HasFailed then
			-- Never tried again: Roblox refuses another ("already in progress") while this one stands.
			warn(
				`[LobbyTutorialService] no answer from {player.Name}'s teleport to the tutorial in `
					.. `{Tune.ANSWER_SECONDS} s: let into the lobby`
			)
			letIn(player, "NoAnswer")
			return
		end
		if try == Tune.TRIES or os.clock() - startedAt >= Tune.ANSWER_SECONDS then break end
		task.wait(Tune.RETRY_SECONDS)
		if not player.Parent then return end
	end
	letIn(player, "Failed")
end

-- Sends `player` to the tutorial's run, new or not (the console's `tutorial run`). False where nobody can be, and for
-- one on their way already.
function LobbyTutorialService.Send(player: Player): boolean
	if isAfkWorld or EPlaceIds.Game == 0 then return false end
	local profile = DatabaseService.Get(player)
	if not profile or trips[player] then return false end
	local trip: TTrip =
		{ ServerId = HttpService:GenerateGUID(false), Token = HttpService:GenerateGUID(false), HasFailed = false }
	trips[player] = trip
	tell(player, profile)
	task.spawn(travel, player, trip)
	return true
end

-- Sends `player` if they are new: no run played, and the tutorial neither done nor left too often. In Studio only the
-- console sends anybody.
local function sendNew(player: Player, profile: TProfile.TProfile)
	if RunService:IsStudio() or isAfkWorld or profile.Tutorial.Step ~= 0 or hasPlayed(profile) then return end
	local joinData = player:GetJoinData() :: TJoinData.TJoin
	-- On to the friend who asked for them: LobbyService sends them, and says so if it cannot (TurnAway).
	if InvitesCore.MatchOf(joinData.LaunchData) and not turnedAway[player] then return end
	if (profile.Tutorial.Arrivals or 0) >= Tune.MOST_ARRIVALS then
		AnalyticsEventsService.LogTutorialMissed(player, "GaveUp")
		return
	end
	LobbyTutorialService.Send(player)
end

-- `player` is on their way to a friend's match (LobbyService), or stays after all: their loading screen is kept over the
-- lobby meanwhile, as it is on the way to the tutorial.
function LobbyTutorialService.Hold(player: Player, isHeld: boolean)
	held[player] = if isHeld then true else nil
	local profile = DatabaseService.Get(player)
	if profile then tell(player, profile) end
end

-- The match a friend invited `player` into takes nobody: a new one goes to the tutorial as any other does.
function LobbyTutorialService.TurnAway(player: Player)
	turnedAway[player] = true
	local profile = DatabaseService.Get(player)
	if profile then sendNew(player, profile) end
	LobbyTutorialService.Hold(player, false)
end

-- They are off to that match: with a run of it played they are new no longer.
function LobbyTutorialService.PassOn(player: Player)
	local profile = DatabaseService.Get(player)
	if profile and profile.Tutorial.Step == 0 and not hasPlayed(profile) then
		AnalyticsEventsService.LogTutorialMissed(player, "Invited")
	end
end

-- ============================== Back from it

-- The tutorial is over for good, whatever was left of it: their party is leaving for a run.
function LobbyTutorialService.Finish(player: Player)
	DatabaseService.Update(player, function(profile)
		if profile.Tutorial.Step ~= LobbyTutorialCore.RUN_DONE then return false end
		profile.Tutorial.Step = LobbyTutorialCore.ALL_DONE
		return true
	end)
end

-- A run played with the tutorial never seen through (a friend's match came first, it could not be reached, or it was left
-- too often): the two gifts are theirs all the same, on their first time back in the lobby.
local function oweGifts(player: Player)
	DatabaseService.Update(player, function(profile)
		if isAfkWorld or profile.Tutorial.Step ~= 0 or not hasPlayed(profile) then return false end
		profile.Tutorial.Step = LobbyTutorialCore.RUN_DONE
		return true
	end)
end

LobbyTutorialService.OnDataLoaded = function(player: Player)
	oweGifts(player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	sendNew(player, profile)
	tell(player, profile)
end :: TPlayerEvents.OnDataLoaded

LobbyTutorialService.OnPlayerDisconnected = function(player: Player)
	told[player] = nil
	trips[player] = nil
	readyPlayers[player] = nil
	held[player] = nil
	turnedAway[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	if player.Parent then tell(player, profile) end
end)

-- A gift switched off while a player is on its step: on to the next one.
SwitchesCore.Observe(function()
	for _, player in Players:GetPlayers() do
		local profile = DatabaseService.Get(player)
		if profile then tell(player, profile) end
	end
end)

TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult, message: string)
	local trip = trips[player]
	if not trip then return end
	warn(`[LobbyTutorialService] {player.Name}'s teleport to the tutorial failed: {result.Name} {message}`)
	trip.HasFailed = true
end)

-- The rest are counted and nothing else, and only of who is on it.
ClientNetworkLobby.TutorialSeen.On(function(player: Player, seen: number)
	if seen == ESeen.Ready then
		readyPlayers[player] = true
		return
	end
	local step = SEEN_STEPS[seen]
	local profile = DatabaseService.Get(player)
	if not step or not profile or profile.Tutorial.Step ~= LobbyTutorialCore.RUN_DONE then return end
	AnalyticsEventsService.LogOnboarding(player, step)
end)

return Ignis.Register(LobbyTutorialService)
