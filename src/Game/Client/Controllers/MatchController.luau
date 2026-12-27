-- The client's view of the run and its rounds: tells the server it has loaded, and mirrors every beat as state and
-- signals for the HUD to hang off. Draws nothing itself (HudController does).
local AdService = game:GetService("AdService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
-- Through PlayerScripts, the copy that runs: requiring the StarterPlayer one would load a second controller.
local DamageNumbersController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.DamageNumbersController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local MusicController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.MusicController)
local animalBox = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.animalBox)
local toyParade = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.toyParade)
local warmAssets = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.warmAssets)
local bore = require(script.Parent.Parent.Utils.bore)
local surgeShow = require(script.Parent.Parent.Utils.surgeShow)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local MapsCore = require(ReplicatedStorage.GlobalShared.Core.MapsCore)
local SwitchesCore = require(ReplicatedStorage.GlobalShared.Core.SwitchesCore)
local RoundCore = require(ReplicatedStorage.Shared.Core.RoundCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local NetworkTypes = require(ReplicatedStorage.Types.NetworkTypes)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)

local ServerNetworkGame = Network.Server.Game
local ServerNetworkRounds = Network.Server.Rounds
local ServerNetworkEnemies = Network.Server.Enemies
local ServerNetworkEconomy = Network.Server.Economy
local ServerNetworkResults = NetworkMeta.Server.Results
local ClientNetworkGame = Network.Client.Game
local ClientNetworkRounds = Network.Client.Rounds

-- What the results show, as the server sent it (Game.MatchEnded), and what has happened on them since.
export type TResults = {
	Wave: number,
	IsNewBest: boolean,
	SquadKills: number,
	SecondsSurvived: number,
	-- The run's Gems as it ended.
	Gems: number,
	-- The product that doubles them, 0 with nothing to double or once it is done.
	DoubleProductId: number,
	-- An ad that pays the doubling can be shown to this player right now.
	CanWatchAd: boolean,
	-- The Gems a doubling bought on these results added, and the os.clock they arrived.
	Doubled: number,
	DoubledAt: number,
	-- The countdown to the lobby: the os.clock it runs out at, or the seconds left on it while it waits for a
	-- purchase.
	ReturnAt: number,
	ReturnSeconds: number,
	IsReturnHeld: boolean,
	-- The seconds the countdown started with.
	ReturnTotal: number,
	-- PLAY AGAIN's count, and whether the local player is in it.
	Votes: number,
	VotesNeeded: number,
	HasVoted: boolean,
}

-- Gone home in a pod: the EXTRACTED panel's PLAY AGAIN count and its countdown to the lobby (the results' events, heard
-- with no results up).
export type THomeward = {
	ReturnAt: number,
	Votes: number,
	VotesNeeded: number,
	HasVoted: boolean,
}

export type TScore = { ClassId: number, Kills: number, Deaths: number, Gold: number }

-- The longest a join is kept under its loading screen for what its run opens on.
local OPENING_WAIT_SECONDS = 6
-- What a run opens on is fetched first, with the line to itself (warmAssets.InOrder, by the first words of the groups): the
-- mission's story scene, the pods, and under a rock roof what they drill in through.
local OPENING_GROUPS = table.freeze({ "Set Story ", "Place Arrival", "Place Cave" })
-- The rest behind it, in the order it is wanted: what is in the squad's hands, the monsters and the rest of the first
-- wave, then what comes waves later.
local FETCH_ORDER = table.freeze({
	"Class ",
	"Gun ",
	"Place RockRoof",
	"Enemies",
	"Place Game",
	"Mission ",
	"Event ",
	"Boss ",
	"Set Stall",
})

local MatchController = {}

-- Whether the scene the run opens on, if any, can be drawn (StoryScenesController writes it: it requires this).
MatchController.IsOpeningReady = function(): boolean
	return true
end

-- Whether all a run opens on is here. One already on (a late joiner's) has no opening left to wait for, and the
-- tutorial's has its own hold (StationController).
local function isOpeningIn(): boolean
	if MatchController.IsRunning or MatchController.IsBehind or LoadingGate.IsHeld then return true end
	return MatchController.IsOpeningReady()
		and warmAssets.IsIn("Place Arrival")
		and (not bore.HasRoof() or warmAssets.IsIn("Place Cave"))
end

-- Votes to skip the rest of the preparation, or the wave once it has run RoundCore.GetSkipAfterSeconds.
MatchController.SKIP_ACTION = EKeybinds.SkipWave

-- The fight's track: silent while a wave is prepared, in with the first fight and at its peak by the first boss.
local TENSION_FIRST = 0.15
local TENSION_PEAK = 0.6
-- The run's pacing round this player (Rounds.Pace) on top: its peak swells the track, the rest after it lets it
-- breathe, each over its own fade.
local TENSION_PEAK_ADD = 0.35
local TENSION_REST_SHARE = 0.45
local PEAK_FADE, REST_FADE = 1.2, 4
-- How long after the results' REVIVE a body coming back is still one of that squad's (IsReviveBuild): past the
-- slowest body's load and its build (EnemiesCore.REVIVE_BLAST_AFTER).
local REVIVE_BUILD_WINDOW = 5
-- Until this os.clock a body coming back is one of a revived squad's (IsReviveBuild).
local reviveBuildUntil = 0
-- The wave's tension and the pace's phase (0 build-up, 1 peak, 2 rest).
local baseTension = 0
local pacePhase = 0
-- Whether a purchase prompt opened from the results is up, and the Gems of a doubling that came in under it (0: none).
local isPromptUp = false
local heldDoubling = 0

MatchController.IsRunning = false
-- The run began without this player, who was still loading: they saw nothing of its opening. HasNoArrival: their body is
-- theirs, with no arrival to play first.
MatchController.IsBehind = false
MatchController.HasNoArrival = false
-- The map this match is played on (a MapsCore name), from MatchStarted.
MatchController.MapName = MapsCore.DEFAULT
-- Everybody is down and the run is held under the results (MatchEnded), until a revive resumes it or it starts over.
MatchController.IsEnded = false
MatchController.Results = nil :: TResults?
MatchController.Homeward = nil :: THomeward?
MatchController.Round = 0
MatchController.IsPreparing = false
-- TimeCore.GameClock the preparation ends at, and the one the wave being fought can be skipped from.
MatchController.PrepareEndsAt = 0
MatchController.SkipOpensAt = 0
-- Wave bodies still to come: SKIP WAVE opens only at 0 (RoundService waits for a wave to finish spawning).
MatchController.Owed = 0
MatchController.Votes = 0
MatchController.VotesNeeded = 0
-- Whether a vote to skip would count now: HudController's word, which knows all that holds a wave.
MatchController.IsSkipOpen = false
-- This player's last vote that did: when (os.clock()), and in which round. Alone, the wave is skipped with it and its
-- count (Votes) never comes.
MatchController.VotedAt = -math.huge
MatchController.VotedRound = 0
-- Bodies still to kill in the rounds being fought.
MatchController.Remaining = 0
MatchController.Gold = 0
-- The Gems the Roblox friends in the run have added to this player's, for the panel it ends on.
MatchController.FriendGems = 0
MatchController.BossDataId = 0
-- os.clock() the last boss went (its id to 0): the rest waits for its bar to be read (RestController).
MatchController.BossFellAt = -math.huge
MatchController.BossHealth = 0
MatchController.BossMaxHealth = 0
-- The two who have taken the most health off it (UserId 0 for nobody) and how much.
MatchController.BossFirstId = 0
MatchController.BossFirstDamage = 0
MatchController.BossSecondId = 0
MatchController.BossSecondDamage = 0
-- The way to the next boss (Rounds.BossWay): which boss of the run (0 before the server has said), how full it is as
-- bodies, and how many it takes.
MatchController.BossWayNumber = 0
MatchController.BossWayKills = 0
MatchController.BossWayNeeded = 0
-- A boss has fallen and its rest is still to come: nothing is skipped until then (Rounds.RestOwed).
MatchController.IsRestOwed = false
-- os.clock of the last clear that left no body anywhere (Rounds.Cleared), for the HUD's green edge.
MatchController.WaveDoneAt = -math.huge
-- The revive product the results offer, or 0.
MatchController.ReviveProductId = 0
-- Each player's line on the squad screen, once the server has sent one.
MatchController.Scores = {} :: { [Player]: TScore }

-- Fired on every change of the above.
MatchController.OnChanged = Signal.new()
-- (position, amount): Gold the local player already earned, to draw as coins.
MatchController.OnCoins = Signal.new()
-- (buyer, where it was set off, bodies alive as it started): NUKE ALL was used. The kills follow as the blast rolls
-- out (EnemiesCore.NUKE_SPEED).
MatchController.OnNukedAll = Signal.new()
-- (buyer): HEAL ALL was used.
MatchController.OnHealedAll = Signal.new()
-- (buyer, amount): a Gold pack was bought. The buyer's Gold already holds it.
MatchController.OnGoldBought = Signal.new()
-- (whose body, where it goes off, whether it is the first, which lets the match go): a body of the squad the results'
-- REVIVE brought back stands, and its blast rolls out (EnemiesCore.REVIVE_BLAST_SPEED). The kills follow as it rolls.
MatchController.OnReviveBlast = Signal.new()
-- The results' REVIVE was bought and the match is held while the squad is built back, until the first blast lets it go:
-- what builds them runs on real time meanwhile. Who bought it, for its banner.
MatchController.IsReviveHeld = false
MatchController.ReviveBuyer = nil :: Player?
-- A run started, the first or one over again (PLAY AGAIN, Studio's loop). Blink's MatchStarted takes one listener,
-- this one's: everybody else listens here.
MatchController.OnMatchStarted = Signal.new()

-- Whether a body coming back now is one of the squad the results' REVIVE brings back: built on real time, drawing its
-- breath for its blast (DownedController), even once the first blast has let the match go, as bodies load at their own
-- pace.
function MatchController.IsReviveBuild(): boolean
	return os.clock() < reviveBuildUntil
end

function MatchController.VoteStart()
	if MatchController.IsSkipOpen then
		MatchController.VotedAt = os.clock()
		MatchController.VotedRound = MatchController.Round
	end
	ClientNetworkRounds.VoteStart.Fire()
end

function MatchController.SetAutoSkip(isOn: boolean)
	ClientNetworkRounds.SetAutoSkip.Fire(isOn)
end

-- PLAY AGAIN on the results. The count comes back from the server.
function MatchController.VotePlayAgain()
	local results: { HasVoted: boolean }? = MatchController.Results or MatchController.Homeward
	if not results or results.HasVoted then return end
	results.HasVoted = true
	ClientNetworkGame.VotePlayAgain.Fire()
	MatchController.OnChanged:Fire()
end

-- LOBBY on the results, or RETURN TO LOBBY held on the squad screen: the server sends this player back.
function MatchController.LeaveToLobby()
	ClientNetworkGame.LeaveToLobby.Fire()
end

-- WATCH AD on the results: the server shows the ad, and its reward arrives as a doubling (GemsDoubled).
function MatchController.WatchAd()
	local results = MatchController.Results
	if not results or not results.CanWatchAd then return end
	results.CanWatchAd = false
	ClientNetworkGame.WatchAd.Fire()
	MatchController.OnChanged:Fire()
end

-- The rest opened (RestController's Rest.Started): no countdown and no wave is up through it. One after a clear has
-- neither already; the console's `rest` opens one over a countdown, which no Rounds event takes down.
function MatchController.RestStarted()
	if not MatchController.IsPreparing and MatchController.Remaining == 0 then return end
	MatchController.IsPreparing = false
	MatchController.Remaining = 0
	MatchController.OnChanged:Fire()
end

local function showDoubled(gems: number)
	local results = MatchController.Results
	if not results then return end
	results.Doubled = gems
	results.DoubledAt = os.clock()
	results.DoubleProductId = 0
	MatchController.OnChanged:Fire()
end

-- A purchase prompt opened from the results is up, or was closed: the countdown waits for it, and so does the show of
-- a doubling bought through it. A prompt opened anywhere else closing changes nothing.
function MatchController.SetBuying(isBuying: boolean)
	if not isBuying and not isPromptUp then return end
	isPromptUp = isBuying
	if MatchController.Results then ClientNetworkGame.SetBuying.Fire(isBuying) end
	if isBuying or heldDoubling == 0 then return end
	local gems = heldDoubling
	heldDoubling = 0
	showDoubled(gems)
end

-- The track at the wave's tension as the pace's phase shapes it.
local function setTension(fadeSeconds: number?)
	if baseTension <= 0 then return end
	local level = if pacePhase == 1
		then math.min(baseTension + TENSION_PEAK_ADD, 1)
		elseif pacePhase == 2 then baseTension * TENSION_REST_SHARE
		else baseTension
	MusicController.SetLevel("Tension", level, fadeSeconds)
end

local function changed()
	MatchController.OnChanged:Fire()
end

-- Asks whether an ad can be shown for `results`' doubling. One answer is good for one ad. Yields.
local function checkAd(results: TResults)
	local ok, answer = pcall(function()
		return AdService:GetAdAvailabilityNowAsync(Enum.AdFormat.RewardedVideo)
	end)
	if MatchController.Results ~= results or results.DoubleProductId == 0 then return end
	results.CanWatchAd = ok and answer.AdAvailabilityResult == Enum.AdAvailabilityResult.IsAvailable
	changed()
end

-- The server's clock stops under the results and runs again after them, and this side's follows it (TimeController),
-- so a countdown or a skip that was running when the squad fell picks up where it was.
local function leaveResults()
	MatchController.IsRunning = true
	MatchController.IsEnded = false
	MatchController.Results = nil
	MatchController.Homeward = nil
	MatchController.IsReviveHeld = false
	heldDoubling = 0
	SoundsCore.SetHushed("Results", false)
end

-- As this loads, before anything asks for a fetch. The tutorial's run puts its own order in place of it.
LoadingGate.IsOpeningOwed = not LoadingGate.IsLifted
warmAssets.InOrder(OPENING_GROUPS, FETCH_ORDER)

ServerNetworkGame.MatchStarted.On(function(mapIndex: number)
	local map = MapsCore.LIST[mapIndex]
	MatchController.MapName = if map then map.Name else MapsCore.DEFAULT
	-- Another run, which this player sees from its start. The first's word may come behind Squad.Behind's.
	if MatchController.IsRunning or MatchController.IsEnded then
		MatchController.IsBehind = false
		MatchController.HasNoArrival = false
	end
	leaveResults()
	changed()
	LoadingGate.MarkReady()
	MatchController.OnMatchStarted:Fire()
end)

NetworkMeta.Server.Squad.Behind.On(function(isLoading: boolean)
	MatchController.IsBehind = true
	MatchController.HasNoArrival = not isLoading
	-- The HUD is what they see first, and nothing of the opening is worth their wait.
	LoadingGate.NeedsImages = true
	LoadingGate.IsOpeningOwed = false
	changed()
end)

ServerNetworkGame.MatchEnded.On(function(results: NetworkTypes.Server_Game_Results)
	MatchController.IsRunning = false
	MatchController.IsEnded = true
	MatchController.ReviveProductId = results.ReviveProductId
	MatchController.Results = {
		Wave = results.Wave,
		IsNewBest = results.IsNewBest,
		SquadKills = results.SquadKills,
		SecondsSurvived = results.SecondsSurvived,
		Gems = results.Gems,
		DoubleProductId = results.DoubleProductId,
		CanWatchAd = false,
		Doubled = 0,
		DoubledAt = -math.huge,
		ReturnAt = os.clock() + results.ReturnSeconds,
		ReturnSeconds = results.ReturnSeconds,
		IsReturnHeld = false,
		ReturnTotal = results.ReturnSeconds,
		Votes = 0,
		VotesNeeded = 0,
		HasVoted = false,
	}
	MusicController.SetLevel("Tension", 0)
	SoundsCore.SetHushed("Results", true)
	changed()
	if results.DoubleProductId ~= 0 then task.spawn(checkAd, MatchController.Results) end
end)

ServerNetworkGame.MatchResumed.On(function(buyer: Player)
	leaveResults()
	MatchController.ReviveProductId = 0
	MatchController.IsReviveHeld = true
	MatchController.ReviveBuyer = buyer
	reviveBuildUntil = os.clock() + REVIVE_BUILD_WINDOW
	changed()
end)

ServerNetworkGame.ReviveBlast.On(function(player: Player, origin: Vector3)
	local isFirst = MatchController.IsReviveHeld
	MatchController.IsReviveHeld = false
	MatchController.OnReviveBlast:Fire(player, origin, isFirst)
end)

-- With no results up, the panel of a trip home is what they are for.
local function homeward(): THomeward
	local home = MatchController.Homeward
	if home then return home end
	local made: THomeward = { ReturnAt = math.huge, Votes = 0, VotesNeeded = 0, HasVoted = false }
	MatchController.Homeward = made
	return made
end

ServerNetworkGame.PlayAgainVotes.On(function(votes: number, needed: number)
	local results = MatchController.Results
	if not results then
		local home = homeward()
		home.Votes, home.VotesNeeded = votes, needed
		changed()
		return
	end
	results.Votes = votes
	results.VotesNeeded = needed
	changed()
end)

ServerNetworkGame.ReturnTimer.On(function(seconds: number, isHeld: boolean)
	local results = MatchController.Results
	if not results then
		homeward().ReturnAt = os.clock() + seconds
		changed()
		return
	end
	results.ReturnAt = os.clock() + seconds
	results.ReturnSeconds = seconds
	results.IsReturnHeld = isHeld
	changed()
end)

-- Granted as soon as it is paid for, never after the prompt's OK as other products are: the run it doubles may be gone
-- by then, and an ad's doubling has no prompt to close. Only its show waits for the prompt.
ServerNetworkGame.GemsDoubled.On(function(gems: number)
	if isPromptUp then
		heldDoubling = gems
		return
	end
	showDoubled(gems)
end)

-- What the results sell, switched off while they are up: gone, as if it had never been offered.
SwitchesCore.Observe(function()
	if not SwitchesCore.IsProductOn(MatchController.ReviveProductId) then MatchController.ReviveProductId = 0 end
	local results = MatchController.Results
	if results and not SwitchesCore.IsProductOn(results.DoubleProductId) then results.DoubleProductId = 0 end
	changed()
end)

ServerNetworkGame.NukedAll.On(function(buyer: Player, origin: Vector3, bodies: number)
	MatchController.OnNukedAll:Fire(buyer, origin, bodies)
end)

ServerNetworkGame.HealedAll.On(function(buyer: Player)
	MatchController.OnHealedAll:Fire(buyer)
end)

ServerNetworkGame.GoldBought.On(function(buyer: Player, amount: number)
	MatchController.OnGoldBought:Fire(buyer, amount)
end)

ServerNetworkGame.Score.On(function(player: Player, classId: number, kills: number, deaths: number, gold: number)
	MatchController.Scores[player] = { ClassId = classId, Kills = kills, Deaths = deaths, Gold = gold }
	changed()
end)

ServerNetworkRounds.Preparing.On(function(round: number, seconds: number)
	MatchController.Round = round
	MatchController.IsPreparing = true
	MatchController.PrepareEndsAt = TimeCore.GameClock + seconds
	baseTension = 0
	MusicController.SetLevel("Tension", 0)
	-- The countdown is the quiet moment to fetch again what the client has let go of since (warmAssets.Refresh).
	warmAssets.Refresh(true)
	changed()
end)

ServerNetworkRounds.Started.On(function(round: number, bodies: number, skipInSeconds: number)
	MatchController.Round = round
	MatchController.IsPreparing = false
	MatchController.SkipOpensAt = TimeCore.GameClock + skipInSeconds
	MatchController.Remaining = bodies
	MatchController.Owed = bodies
	MatchController.ReviveProductId = 0
	local climb = math.min(1, (round - 1) / (RoundCore.BOSS_EVERY - 1))
	baseTension = TENSION_FIRST + (TENSION_PEAK - TENSION_FIRST) * climb
	setTension(nil)
	changed()
end)

ServerNetworkRounds.Pace.On(function(phase: number)
	pacePhase = phase
	setTension(if phase == 1 then PEAK_FADE elseif phase == 2 then REST_FADE else nil)
end)

ServerNetworkRounds.Surge.On(surgeShow.Play)

ServerNetworkRounds.Remaining.On(function(remaining: number, owed: number)
	MatchController.Remaining = remaining
	MatchController.Owed = owed
	changed()
end)

-- A clear field greeted: the green edge and the cue (a round's, and a wave of the tutorial's, which has no rounds).
function MatchController.GreetClear()
	MatchController.WaveDoneAt = os.clock()
	SoundsCore.PlayUINamed("UI", "WaveDone")
end

-- The green edge and the cue greet a clear field only: never a wave cleared while one skipped past still pours in.
-- Only the newest round's clear empties the count: an older one skipped past clears with the newer still open.
ServerNetworkRounds.Cleared.On(function(round: number, isAllKilled: boolean)
	if isAllKilled then MatchController.GreetClear() end
	if round ~= MatchController.Round then return end
	MatchController.Remaining = 0
	MatchController.Owed = 0
	changed()
end)

ServerNetworkRounds.BossWay.On(function(bossNumber: number, kills: number, needed: number)
	MatchController.BossWayNumber = bossNumber
	MatchController.BossWayKills = kills
	MatchController.BossWayNeeded = needed
	changed()
end)

ServerNetworkRounds.RestOwed.On(function(isOwed: boolean)
	MatchController.IsRestOwed = isOwed
	changed()
end)

ServerNetworkRounds.Votes.On(function(votes: number, needed: number)
	MatchController.Votes = votes
	MatchController.VotesNeeded = needed
	changed()
end)

-- Nothing here shows them (the Gems come with the results, the XP is the lobby's), but an event nobody listens to
-- keeps every payload it is sent.
ServerNetworkRounds.Rewards.On(function() end)

ServerNetworkEnemies.BossHealth.On(
	function(
		dataId: number,
		health: number,
		maxHealth: number,
		firstId: number,
		firstDamage: number,
		secondId: number,
		secondDamage: number
	)
		if dataId == 0 and MatchController.BossDataId ~= 0 then MatchController.BossFellAt = os.clock() end
		MatchController.BossDataId = dataId
		MatchController.BossHealth = health
		MatchController.BossMaxHealth = maxHealth
		MatchController.BossFirstId = firstId
		MatchController.BossFirstDamage = firstDamage
		MatchController.BossSecondId = secondId
		MatchController.BossSecondDamage = secondDamage
		changed()
	end
)

ServerNetworkEconomy.Gold.On(function(gold: number)
	MatchController.Gold = gold
	changed()
end)

ServerNetworkResults.FriendGems.On(function(gems: number)
	MatchController.FriendGems = gems
	changed()
end)

ServerNetworkEconomy.Coins.On(function(position: Vector3, amount: number, isJackpot: boolean)
	MatchController.OnCoins:Fire(position, amount, isJackpot)
	DamageNumbersController.ShowGold(position, amount)
end)

MatchController.OnPlayerDisconnected = function(player: Player)
	MatchController.Scores[player] = nil
end :: TPlayerEvents.OnPlayerDisconnected

MatchController.OnStart = function()
	KeybindsController.Bind(MatchController.SKIP_ACTION, function(isDown: boolean)
		if isDown then MatchController.VoteStart() end
	end)
	warmAssets.Place("Arrival")
	-- Last thing on start, as every module's network listeners were connected when it loaded, and only once the
	-- loading screen's assets are in, so the first countdown never runs under it.
	LoadingGate.OnLoaded(function()
		-- What the run opens on is drawn whole from its first frame, never blank while its paint comes in.
		local giveUpAt = os.clock() + OPENING_WAIT_SECONDS
		while not isOpeningIn() and os.clock() < giveUpAt do
			task.wait()
		end
		LoadingGate.IsOpeningOwed = false
		ClientNetworkGame.GameLoaded.Fire()
		-- After the screen's own assets, so the join is no slower; the run's first wave is still a countdown away.
		warmAssets.Place("Game")
	end)
	-- The arrival waits for this from everybody (MatchService).
	LoadingGate.OnLifted(function()
		ClientNetworkGame.ScreenLifted.Fire()
	end)
end

-- The Collector Aura's toys climb onto their player while a monster is left, and are off the floor its warnings are
-- read on; the Animal Box's looks mind a boss.
MatchController.OnChanged:Connect(function()
	local isLeft = MatchController.Remaining > 0 or MatchController.BossDataId ~= 0
	toyParade.SetFight(MatchController.IsRunning and not MatchController.IsEnded and isLeft)
	animalBox.SetBoss(MatchController.IsRunning and not MatchController.IsEnded and MatchController.BossDataId ~= 0)
end)

return Ignis.Register(MatchController)
