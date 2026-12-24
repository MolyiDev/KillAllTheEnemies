-- The tutorial from the lobby's side, on the server (PlanTutorial.md sections 5 and 7, LobbyTutorialCore). A new player is
-- sent straight on to its run, on a server of their own, before they have seen the lobby: under their loading screen,
-- once any pre-roll ad over it is past. Back from it, each player's client is told the step they are on, as their profile
-- loads and as it changes, and the tutorial is closed as their party leaves. The gifts are given where they are bought
-- (LoadoutService, ClassesService), at no price.
--
-- Nobody is ever kept from playing by it: a teleport that keeps failing, a tutorial left MOST_SENDS times or switched
-- off (ESystems.Tutorial) leaves them in an ordinary lobby.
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
	-- Sent on this many joins at most: whoever has left it that often is let into the lobby.
	MOST_SENDS = 3,
	-- Teleports tried in one join, this long after one that failed; one that never starts counts as failed after
	-- STUCK_SECONDS. All of it is inside the loading screen's own patience (LoadingScreen.client's READY_CAP_SECONDS).
	TRIES = 3,
	RETRY_SECONDS = 2,
	STUCK_SECONDS = 18,
	-- A fresh server has the live switches in about a second.
	SWITCHES_WAIT_SECONDS = 5,
})

-- The onboarding funnel's step (AnalyticsEventsService) for what a client says it has got to.
local SEEN_STEPS: { [number]: string } = table.freeze({
	[ESeen.Lifted] = "LobbyScreenLifted",
	[ESeen.WeaponsAsked] = "WeaponsAsked",
	[ESeen.WeaponsOpened] = "WeaponsOpened",
	[ESeen.GunAsked] = "UziAsked",
	[ESeen.CharacterAsked] = "CharacterAsked",
	[ESeen.CharacterOpened] = "CharacterOpened",
	[ESeen.LevelAsked] = "DecoyLevelAsked",
	[ESeen.Freed] = "LobbyIsTheirs",
})

-- A player on their way to the run, and whether Roblox has said this try of it failed.
type TTrip = { HasFailed: boolean }

-- The AFK world runs the lobby's code with no way to play from it.
local isAfkWorld = AfkCore.IsAfkWorld()
-- The step each client was last told; nobody is told None before there was one.
local told: { [Player]: number } = {}
local trips: { [Player]: TTrip } = {}
-- Invited into a friend's match and not let in: theirs to be sent after all (Send).
local turnedAway: { [Player]: boolean } = {}

-- The gift of the step a player was on is theirs now, by the profile.
local function logGift(player: Player, profile: TProfile.TProfile, was: number)
	if was == ESteps.Weapon and LoadoutCore.LevelOf(profile.Loadout.Owned, LobbyTutorialCore.GUN) then
		AnalyticsEventsService.LogOnboarding(player, "UziTaken")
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
	local step = if trips[player] then ESteps.Sent else LobbyTutorialCore.StepOf(profile)
	local was = told[player] or ESteps.None
	if step == was then return end
	told[player] = step
	logGift(player, profile, was)
	ServerNetworkLobby.TutorialStep.Fire(player, step)
end

-- ============================== On to its run

-- Yields. One try at the teleport, onto a reserved server of theirs alone. Returns whether the call was taken, which is
-- not yet the teleport (TeleportInitFailed).
local function launch(player: Player): boolean
	local ok, err = pcall(function()
		local token = HttpService:GenerateGUID(false)
		local code = TeleportService:ReserveServer(EPlaceIds.Game)
		-- With no access code: a tutorial takes no friends, so it is never listed for them.
		JoinData.StoreAsync(token, {
			SupposedPlayers = 1,
			PadName = "Tutorial",
			MapName = MapsCore.TUTORIAL,
			IsTutorial = true,
			HostUserId = player.UserId,
			SentAtMs = DateTime.now().UnixTimestampMillis,
		})
		if not player.Parent then return end
		TeleportService:TeleportToPrivateServer(EPlaceIds.Game, code, { player }, nil, { SecureToken = token })
	end)
	if not ok then warn(`[LobbyTutorialService] sending {player.Name} to the tutorial failed: {err}`) end
	return ok
end

-- `player` stays: the lobby is theirs, as it is to anybody (`why`: LogTutorialMissed's).
local function letIn(player: Player, why: string)
	trips[player] = nil
	if not player.Parent then return end
	AnalyticsEventsService.LogTutorialMissed(player, why)
	local profile = DatabaseService.Get(player)
	if profile then tell(player, profile) end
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
	playerPresence.WaitAsync(player)
	if not player.Parent then return end
	AnalyticsEventsService.LogOnboarding(player, "LobbyLoaded")

	DatabaseService.Update(player, function(profile)
		profile.Tutorial.Sent = (profile.Tutorial.Sent or 0) + 1
		return true
	end)
	for _ = 1, Tune.TRIES do
		trip.HasFailed = false
		if launch(player) then
			AnalyticsEventsService.LogOnboarding(player, "SentToTutorial")
			local waited = 0
			while player.Parent and not trip.HasFailed and waited < Tune.STUCK_SECONDS do
				waited += task.wait(0.25)
			end
		end
		if not player.Parent then return end
		task.wait(Tune.RETRY_SECONDS)
		if not player.Parent then return end
	end
	letIn(player, "Failed")
end

-- Sends `player` to the tutorial's run, new or not (the console's `tutorial run`). False where nobody can be: Studio
-- teleports nowhere.
function LobbyTutorialService.Send(player: Player): boolean
	if isAfkWorld or RunService:IsStudio() or EPlaceIds.Game == 0 then return false end
	local profile = DatabaseService.Get(player)
	if not profile or trips[player] then return false end
	local trip: TTrip = { HasFailed = false }
	trips[player] = trip
	tell(player, profile)
	task.spawn(travel, player, trip)
	return true
end

-- Sends `player` if they are new: no run played, and the tutorial neither done nor left too often.
local function sendNew(player: Player, profile: TProfile.TProfile)
	if isAfkWorld or profile.Tutorial.Step ~= 0 or hasPlayed(profile) then return end
	local joinData = player:GetJoinData() :: TJoinData.TJoin
	-- On to the friend who asked for them: LobbyService sends them, and says so if it cannot (TurnAway).
	if InvitesCore.MatchOf(joinData.LaunchData) and not turnedAway[player] then return end
	if (profile.Tutorial.Sent or 0) >= Tune.MOST_SENDS then
		AnalyticsEventsService.LogTutorialMissed(player, "GaveUp")
		return
	end
	LobbyTutorialService.Send(player)
end

-- The match a friend invited `player` into takes nobody: a new one goes to the tutorial as any other does.
function LobbyTutorialService.TurnAway(player: Player)
	turnedAway[player] = true
	local profile = DatabaseService.Get(player)
	if profile then sendNew(player, profile) end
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

-- Counted and nothing else, and only of who is on it.
ClientNetworkLobby.TutorialSeen.On(function(player: Player, seen: number)
	local step = SEEN_STEPS[seen]
	local profile = DatabaseService.Get(player)
	if not step or not profile or profile.Tutorial.Step ~= LobbyTutorialCore.RUN_DONE then return end
	AnalyticsEventsService.LogOnboarding(player, step)
end)

return Ignis.Register(LobbyTutorialService)
