-- What the game tells Roblox Analytics (Analytics.md has every event and the question it answers): the onboarding
-- funnel, a funnel a run, one of the minutes played, what Gold, Gems and shards come from and go to, and a few custom
-- events.
--
-- CURRENCIES ARE ADDED UP, never logged a change at a time: a kill pays Gold dozens of times a second, and Roblox takes
-- 20 events a minute a player. What moved goes out summed by source and item: at each fifth wave cleared and as a run
-- ends for somebody, or every so often outside a run. Gems and shards are read off the profile as it changes
-- (DatabaseService.OnProfileChanged), so no change is missed; the write that moves them names why (SetSource), and one
-- that does not is logged as Unknown.
--
-- A CONSOLE COMMAND SILENCES (runCheats): its runner until they leave the server, and in a match everybody until the
-- next run, unless they were let through (`imacheater`). Studio sends nothing either (Roblox takes no events from it); the console's `analytics` prints them.
local AnalyticsService = game:GetService("AnalyticsService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local VisitsService = require(script.Parent.VisitsService)
local hasPlayed = require(script.Parent.Parent.Utils.hasPlayed)
local runCheats = require(script.Parent.Parent.Utils.runCheats)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local ECannotAfford = require(ReplicatedStorage.Types.Enums.ECannotAfford)
local EEconomySources = require(ReplicatedStorage.Types.Enums.EEconomySources)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ClientNetworkAnalytics = NetworkMeta.Client.Analytics

local IS_STUDIO = RunService:IsStudio()
local IS_MATCH = game.PlaceId == EPlaceIds.Game
local IS_AFK = game.PlaceId == EPlaceIds.Afk

export type TCurrency = "Gold" | "Gems" | "Shards"

-- How a run ended for a player: the squad fell, they went home in a pod, they went back to the lobby with it going on,
-- or they were gone from the server standing or down.
export type TRunResult = "Wiped" | "Extracted" | "LeftToLobby" | "LeftStanding" | "LeftDowned"

export type TRunStart = {
	MapName: string,
	Difficulty: string,
	ClassName: string,
	PartySize: number,
	-- Came in on a run under way: out of the Run funnel, and its end is an event of its own.
	IsLate: boolean,
	-- What they brought, by tier.
	Weapons: { { Name: string, Level: number } },
}

type TRun = {
	Id: string,
	Start: TRunStart,
	-- "Baseplate Normal": one field for both.
	Place: string,
	-- Which of the player's runs it is ("First", "Second", "Later").
	Number: string,
	Logged: { [string]: boolean },
	HasBought: boolean,
}

type TMoved = {
	Currency: TCurrency,
	IsSpent: boolean,
	Source: string,
	Item: string?,
	-- A shard's type, the potion brewed, or which event, offer or code paid.
	Detail: string?,
	Amount: number,
}

type TSource = { Name: string, Item: string? }

type TOnboarding = {
	Done: { [string]: boolean },
	-- False for who played before the funnel was, or began it under other steps: nothing more of theirs is logged.
	IsCounted: boolean,
	IsDirty: boolean,
	-- The furthest step told of them, and os.clock() as it was (as they came into this server, for one from before).
	Last: string?,
	LastAt: number,
	-- The last thing told of them is that they were sent on (SENT_STEPS): leaving this server is no drop.
	IsSentOn: boolean,
}

local AnalyticsEventsService = {}

local Tune = table.freeze({
	-- How often the currencies moved go out in the lobby and in the AFK world (which pays every minute).
	LOBBY_FLUSH_SECONDS = 60,
	AFK_FLUSH_SECONDS = 600,
	-- How often the minutes played are looked at; a player leaving is told up to their last.
	PLAYTIME_SECONDS = 5,
	-- The most times a session a thing a client can ask for over and over is logged.
	MOST_ASKED = 5,
	MOST_UNPAID = 20,
})

-- Roblox's own types, which the Economy dashboard groups by (at most 20 are told apart); the source rides a field.
local TRANSACTION_TYPES: { [string]: string } = table.freeze({
	[EEconomySources.Kill] = "Gameplay",
	[EEconomySources.Wave] = "Gameplay",
	[EEconomySources.Event] = "Gameplay",
	[EEconomySources.Relic] = "Gameplay",
	[EEconomySources.Extract] = "Gameplay",
	[EEconomySources.Order] = "Gameplay",
	[EEconomySources.Achievement] = "Gameplay",
	[EEconomySources.Index] = "Gameplay",
	[EEconomySources.LevelReward] = "Gameplay",
	[EEconomySources.Dissolve] = "Shop",
	[EEconomySources.DailyReward] = "TimedReward",
	[EEconomySources.Spin] = "TimedReward",
	[EEconomySources.Afk] = "TimedReward",
	[EEconomySources.Code] = "Code",
	[EEconomySources.Unknown] = "Unknown",
	[EEconomySources.FreeReward] = "Onboarding",
	[EEconomySources.Invite] = "Onboarding",
	[EEconomySources.Tutorial] = "Onboarding",
	[EEconomySources.Robux] = "IAP",
	[EEconomySources.Gift] = "IAP",
	[EEconomySources.DoubleGems] = "IAP",
	[EEconomySources.Undelivered] = "IAP",
	[EEconomySources.Weapon] = "Shop",
	[EEconomySources.WeaponLevel] = "Shop",
	[EEconomySources.MarketWeapon] = "Shop",
	[EEconomySources.Class] = "Shop",
	[EEconomySources.AbilityLevel] = "Shop",
	[EEconomySources.Box] = "Shop",
	[EEconomySources.PotionBag] = "Shop",
	[EEconomySources.Brew] = "Shop",
	[EEconomySources.Health] = "Shop",
	-- Paid for in the moment.
	[EEconomySources.Ability] = "ContextualPurchase",
	[EEconomySources.Reroll] = "ContextualPurchase",
	[EEconomySources.Stall] = "Shop",
	[EEconomySources.StallDice] = "ContextualPurchase",
	[EEconomySources.StallSale] = "Gameplay",
})

-- Roblox tells 100 items apart, so the item is kept for weapons and classes: what these bought rides the event's
-- third field instead, in the place of a shard's type.
local BOUGHT_IN_FIELD = table.freeze({
	[EEconomySources.Ability] = true,
	[EEconomySources.Box] = true,
	[EEconomySources.Chest] = true,
	[EEconomySources.AbilityLevel] = true,
	[EEconomySources.WeaponLevel] = true,
	[EEconomySources.Brew] = true,
	[EEconomySources.Stall] = true,
})

-- THE RUN'S FUNNEL: what every run that goes on passes, in this order. Roblox counts every earlier step as done once a
-- later one is logged, so nothing a run can skip may be a step (a first purchase is an event of its own, FirstBuy).
-- "Cleared" is the wave cleared, never reached: the opening waves can be skipped the moment they start.
local RUN_FUNNEL = "Run"
local RUN_STEPS = table.freeze({
	"Started",
	"FirstKill",
	"Cleared1",
	"Cleared2",
	"Cleared3",
	"Cleared5",
	"FirstPodPick",
	"Cleared10",
	"Cleared15",
	"BossArrived",
	"BossBeaten",
	-- Stayed past the rest after it; who does not may have gone home with the prize (RunEnded says).
	"WentOn",
	"Cleared30",
	"Cleared40",
	"Cleared60",
	"Cleared100",
})

-- THE PLAYTIME FUNNEL: one session a visit, across every server a teleport takes them through (VisitsService.PlayOf), a
-- step for its start and one for each minute played ("1 min" is step 2). The AFK world's time is left out.
local PLAYTIME_FUNNEL = "Playtime"
local PLAYTIME_MINUTES = 45

-- THE ONBOARDING FUNNEL, each step named for what the player has done. Roblox counts each once a player for good, so
-- the ones done are kept in the profile by name, with the version of the list they began under.
--
-- Every step here is one everybody passes, in this order, however they play: Roblox counts every step before the one
-- logged as done, so what a player can skip (moving, shooting, pressing a prompt themselves) is told by TutorialBeat.
--
-- CHANGING THE STEPS: put them in their place here and raise the version. Whoever began under another version is
-- logged no further, so the new numbers hold only players who could pass them. 100 steps at most.
local ONBOARDING_VERSION = 3
local ONBOARDING_STEPS = table.freeze({
	-- The lobby, on the way through (LobbyTutorialService).
	"Joined",
	"LobbyLoaded",
	"SentToTutorial",
	-- The tutorial's run loads (MatchService).
	"ArrivedInTutorial",
	"TutorialLoaded",
	"TutorialScreenLifted",
	-- Its intro, on the client's word (TutorialService's SCENE_STEPS and beats).
	"SceneQuietEvening",
	"SceneDeadRising",
	"SceneRexBurst",
	"SceneCommandDeck",
	"SceneToThePod",
	"SceneTheDrop",
	"SceneTheLanding",
	"PodHit",
	"SceneInsideThePod",
	"DecoyAsked",
	"DecoyThrown",
	-- Its story, on the server's clock (TutorialService's phases).
	"PodOpened",
	"DecoyPopped",
	"Wave1Started",
	"Wave1FirstKill",
	"Wave1Cleared",
	"GunOffered",
	"GunBought",
	"Wave2Started",
	"ScanCalled",
	"Wave2HalfDead",
	"Wave2Cleared",
	"CrystalAsked",
	"StandStarted",
	"StandHalfway",
	"TRexArrived",
	"TRexIntroOver",
	"CannonAsked",
	"CannonCalled",
	"TRexDown",
	"ShardTaken",
	"PodCalled",
	"PodLanded",
	"PodBoarded",
	"SceneLiftOff",
	"ScenePhoto",
	"SceneDigAfter",
	"TutorialOver",
	"SentToLobby",
	-- The lobby's two gifts (LobbyTutorialService).
	"ArrivedInLobby",
	"LobbyScreenLifted",
	"WeaponsAsked",
	"WeaponsOpened",
	"GiftGunAsked",
	"GiftGunTaken",
	"CharacterAsked",
	"CharacterOpened",
	"DecoyLevelAsked",
	"DecoyLevelTaken",
	"LobbyIsTheirs",
	-- The first real run.
	"PadEntered",
	"PartyMade",
	"SentToRun",
	"ArrivedInRun",
	"RunLoaded",
	"RunStarted",
	"RunScreenLifted",
	"FirstWaveStarted",
	"FirstKill",
	"FirstWaveCleared",
	"FirstRunOver",
	"BackInLobby",
	-- And the one after.
	"SecondRun",
	"SecondRunCleared5",
})
local STEP_INDEX: { [string]: number } = {}
for index, step in ONBOARDING_STEPS do
	STEP_INDEX[step] = index
end
-- A step past one of these is told only of who did it. Somebody who never played the tutorial (it could not be reached,
-- a friend's match came first) still goes on to a first run, and its steps would count the whole tutorial as done.
local GATES = table.freeze({ "SentToTutorial", "TutorialOver" })
-- The steps a player leaves the server on because they were sent on: going then is no drop.
local SENT_STEPS = table.freeze(
	{ SentToTutorial = true, TutorialOver = true, SentToLobby = true, SentToRun = true } :: { [string]: boolean }
)

-- The steps that are a teleport setting off, and where to. Told every time, whoever it is.
local SENT_TO: { [string]: string } = table.freeze({
	SentToTutorial = "tutorial",
	SentToLobby = "lobby",
	SentToRun = "run",
})
-- A visit has a line for each step up to here (VisitsService); from a first run on, the runs' own lines say it.
local LAST_NOTED = STEP_INDEX.LobbyIsTheirs

-- The last wave of each band a wave is told by, where its number alone would be too many values.
local BANDS = table.freeze({
	{ Last = 5, Name = "1-5" },
	{ Last = 10, Name = "6-10" },
	{ Last = 15, Name = "11-15" },
	{ Last = 20, Name = "16-20" },
	{ Last = 40, Name = "21-40" },
	{ Last = 60, Name = "41-60" },
	{ Last = math.huge, Name = "61+" },
})

-- What a press a player could not pay for was, by its ECannotAfford number: the kind's name and the data its thing is
-- in (none for a kind with only one).
type TUnpaid = { Name: string, Things: { [number]: { Name: string } }? }
local UNPAID_THINGS: { [string]: any } = table.freeze({
	Weapon = DataCore.Weapons.ById,
	WeaponLevel = DataCore.Weapons.ById,
	MarketWeapon = DataCore.Weapons.ById,
	RunWeapon = DataCore.Weapons.ById,
	Class = DataCore.Classes.ById,
	AbilityLevel = DataCore.Abilities.ById,
	RunAbility = DataCore.Abilities.ById,
})
local UNPAID: { [number]: TUnpaid } = {}
for name, kind in ECannotAfford :: { [string]: number } do
	UNPAID[kind] = { Name = name, Things = UNPAID_THINGS[name] }
end

local runs: { [Player]: TRun } = {}
local onboarding: { [Player]: TOnboarding } = {}
-- The minutes of this visit told of each player so far, those on the servers before this one in.
local minutesTold: { [Player]: number } = {}
-- Each player's profile as it was last seen: what the next change is measured against.
local lastProfiles: { [Player]: TProfile.TProfile } = {}
local goldOf: { [Player]: number } = {}
local moved: { [Player]: { [string]: TMoved } } = {}
-- Why a write moves its currencies, by the draft it changes, which is the profile OnProfileChanged then hands over.
local sources: { [TProfile.TProfile]: TSource } = setmetatable({}, { __mode = "k" }) :: any
-- Times each capped thing was logged, by player and what it was.
local asked: { [Player]: { [string]: number } } = {}
-- Leaving, silenced by a command of their own: runCheats forgets them before their last events go out.
local silenced: { [Player]: boolean } = {}
-- The newest wave opened, and the run's event that came last (one runs at a time).
local wave = 1
local eventName: string? = nil
local isPrinting = false
local failed: { [string]: boolean } = {}

local function isSilent(player: Player): boolean
	if silenced[player] or runCheats.HasUsedCommand(player) then return true end
	return IS_MATCH and runCheats.IsRunTouched()
end

-- Roblox refuses an event with a comma or a quote in a field ("Giant's Club").
local function clean(value: any): string
	return (string.gsub(tostring(value), "[,\"']", ""))
end

local function fields(first: any?, second: any?, third: any?): { [string]: string }
	local result = {}
	if first ~= nil then result[Enum.AnalyticsCustomFieldKeys.CustomField01.Name] = clean(first) end
	if second ~= nil then result[Enum.AnalyticsCustomFieldKeys.CustomField02.Name] = clean(second) end
	if third ~= nil then result[Enum.AnalyticsCustomFieldKeys.CustomField03.Name] = clean(third) end
	return result
end

local function deliver(player: Player, isKnownSilent: boolean, method: string, ...: any)
	local isHeard = not isKnownSilent and not isSilent(player)
	if isPrinting then
		print(`[Analytics] {player.Name} {method}{if isHeard then "" else " (silenced by a command)"}`, ...)
	end
	if not isHeard or IS_STUDIO then return end

	local ok, err = pcall((AnalyticsService :: any)[method], AnalyticsService, player, ...)
	if ok or failed[method] then return end
	failed[method] = true
	warn(`[AnalyticsEventsService] {method} failed: {err}`)
end

-- The one way out to Roblox, by the name of AnalyticsService's method. Deferred: nothing it does reaches who called, and
-- a console command marks its runner only once its callback is done, so what the callback itself set off is silenced
-- too. Who is silent is asked now as well: by then a player leaving may have been forgotten.
local function send(player: Player, method: string, ...: any)
	task.defer(deliver, player, isSilent(player), method, ...)
end

local function logCustom(player: Player, name: string, value: number, first: any?, second: any?, third: any?)
	send(player, "LogCustomEvent", name, value, fields(first, second, third))
end

-- Whether `player` has been logged for `what` `most` times already; counts this one when not.
local function isCapped(player: Player, what: string, most: number): boolean
	local counts = asked[player]
	if not counts then
		counts = {}
		asked[player] = counts
	end
	local count = counts[what] or 0
	if count >= most then return true end
	counts[what] = count + 1
	return false
end

local function bandOf(number: number): string
	for _, band in BANDS do
		if number <= band.Last then return band.Name end
	end

	return BANDS[#BANDS].Name
end

-- Where a thing outside any run's count happens: the wave band in a match, else the place.
local function where(): string
	if IS_MATCH then return bandOf(wave) end
	return if IS_AFK then "AFK" else "Lobby"
end

-- What `player` paid Gems for, or got them from, outside a run and the AFK world's pay, as a line of their visit.
local function noteGems(player: Player, change: number, source: string, item: string?)
	if IS_MATCH or change == 0 or source == EEconomySources.Afk then return end
	local what = if item then `{source} {item}` else source
	VisitsService.Note(player, if change < 0 then `Paid {-change} Gems: {what}` else `Got {change} Gems: {what}`)
end

-- ============================== Currencies ==============================

local function add(player: Player, currency: TCurrency, change: number, source: string, item: string?, detail: string?)
	if change == 0 or source == EEconomySources.Console then return end
	-- Which event or code paid rides the field too, and the weapons a run's Gold buys: any weapon owned can be on the ladder, and
	-- with each one's levels they alone would pass Roblox's 100.
	local isOfRun = currency == "Gold" and source == EEconomySources.Weapon
	if BOUGHT_IN_FIELD[source] or isOfRun or (change > 0 and not detail) then
		detail, item = item, nil
	end
	local entries = moved[player]
	if not entries then
		entries = {}
		moved[player] = entries
	end

	local isSpent = change < 0
	local key = `{currency}|{isSpent}|{source}|{item}|{detail}`
	local entry = entries[key]
	if not entry then
		entry = { Currency = currency, IsSpent = isSpent, Source = source, Item = item, Detail = detail, Amount = 0 }
		entries[key] = entry
	end
	entry.Amount += math.abs(change)
end

local function heldShards(profile: TProfile.TProfile?): number
	local held: { [string]: number } = if profile and profile.Mutation then profile.Mutation.Energy else {}
	local total = 0
	for _, amount in held do
		total += amount
	end

	return total
end

-- Sends what `player`'s currencies moved since the last time, `at` the wave band or place it moved in. Each event's
-- balance is the wallet as it stands now. `isRunGoingOn` keeps the shards for its end: a kind of them an event, and
-- seven kinds, for what a wave band says little about.
local function flush(player: Player, at: string, isRunGoingOn: boolean?)
	local entries = moved[player]
	if not entries then return end
	moved[player] = nil
	local kept: { [string]: TMoved } = {}

	local profile = lastProfiles[player]
	local balances: { [TCurrency]: number } = {
		Gold = goldOf[player] or 0,
		Gems = if profile then profile.Gems else 0,
		Shards = heldShards(profile),
	}
	for key, entry in entries do
		if isRunGoingOn and entry.Currency == "Shards" then
			kept[key] = entry
			continue
		end
		send(
			player,
			"LogEconomyEvent",
			if entry.IsSpent then Enum.AnalyticsEconomyFlowType.Sink else Enum.AnalyticsEconomyFlowType.Source,
			entry.Currency,
			entry.Amount,
			balances[entry.Currency],
			-- A source both earned and spent (a boss's chest, one for sale) is the shop's when it costs.
			TRANSACTION_TYPES[entry.Source] or (if entry.IsSpent then "Shop" else "Gameplay"),
			clean(entry.Item or entry.Source),
			fields(entry.Source, at, entry.Detail)
		)
	end
	if next(kept) ~= nil then moved[player] = kept end
end

-- Names why the write in hand moves Gems or shards: called inside DatabaseService.Update on the draft it hands over.
-- `source` is an EEconomySources, `item` what was bought or which of them paid. One name a write, the last one said.
function AnalyticsEventsService.SetSource(profile: TProfile.TProfile, source: string, item: string?)
	sources[profile] = { Name = source, Item = item }
end

-- `player`'s run Gold changed by `change` (below 0 when spent) to `balance`, for `source` (an EEconomySources) and the
-- `item` bought. An event's is told by the event that came last.
function AnalyticsEventsService.LogGold(player: Player, change: number, balance: number, source: string, item: string?)
	goldOf[player] = balance
	local named = if source == EEconomySources.Event then eventName else item
	add(player, "Gold", change, source, named)

	local run = runs[player]
	if change >= 0 or not run or run.HasBought or run.Start.IsLate then return end
	run.HasBought = true
	logCustom(player, "FirstBuy", wave, source, run.Number)
end

-- ============================== Onboarding ==============================

local function readOnboarding(profile: TProfile.TProfile): TOnboarding
	local saved = profile.Onboarding
	local state: TOnboarding = {
		Done = if saved then table.clone(saved.Done) else {},
		-- None kept but runs played: a player from before the funnel.
		IsCounted = if saved then saved.Version == ONBOARDING_VERSION else not hasPlayed(profile),
		IsDirty = false,
		Last = nil,
		LastAt = os.clock(),
		IsSentOn = false,
	}
	for index = #ONBOARDING_STEPS, 1, -1 do
		if not state.Done[ONBOARDING_STEPS[index]] then continue end
		state.Last = ONBOARDING_STEPS[index]
		break
	end

	return state
end

-- `player` has done `step` (ONBOARDING_STEPS), the first time it is told. Kept even where it is not sent on (GATES):
-- which of their runs is their first is read off it.
function AnalyticsEventsService.LogOnboarding(player: Player, step: string)
	local sentTo = SENT_TO[step]
	if sentTo then VisitsService.MarkSent(player, sentTo) end
	if step == "ArrivedInTutorial" then VisitsService.SetTutorial(player) end
	if step == "PadEntered" then VisitsService.Note(player, "Stepped on a pad") end
	local state = onboarding[player]
	if not state or not state.IsCounted then return end
	local place = STEP_INDEX[step]
	if place and place <= LAST_NOTED and not sentTo and not state.Done.FirstRunOver then
		VisitsService.NoteOnce(player, step)
	end
	-- Told again as well: somebody back for a second go at the tutorial is sent on once more.
	state.IsSentOn = SENT_STEPS[step] == true
	if state.Done[step] or isSilent(player) then return end
	local index = STEP_INDEX[step]
	if not index then return end

	state.Done[step] = true
	state.IsDirty = true
	for _, gate in GATES do
		if index > STEP_INDEX[gate] and not state.Done[gate] then return end
	end
	if not state.Last or index > STEP_INDEX[state.Last] then
		state.Last, state.LastAt = step, os.clock()
	end
	send(player, "LogOnboardingFunnelStepEvent", index, step)
end

-- Whether `player` has been told to have done `step` before now, whichever server it was in.
function AnalyticsEventsService.HasDone(player: Player, step: string): boolean
	local state = onboarding[player]
	return state ~= nil and state.Done[step] == true
end

-- A beat of the tutorial over for `player` after `seconds` of it, and how it ended (TutorialService's THow): what the
-- funnel cannot say, whose steps are passed whether the player did them or the show went on without them.
function AnalyticsEventsService.LogTutorialBeat(player: Player, beat: string, seconds: number, how: string)
	logCustom(player, "TutorialBeat", math.floor(seconds * 10 + 0.5) / 10, beat, how)
	if how == "Skipped" or how == "Left" or how == "Stuck" then VisitsService.Note(player, `Tutorial {beat}: {how}`) end
end

-- A new player starts with no tutorial: "Invited" (on to a friend's match), "Failed" (the teleport), "NoAnswer" (it
-- neither started nor failed), "GaveUp" (in it too many times and never through it) or "SwitchedOff".
function AnalyticsEventsService.LogTutorialMissed(player: Player, why: string)
	logCustom(player, "TutorialMissed", 1, why)
	VisitsService.ClearSent(player, `the tutorial ({why})`)
end

-- `player` is gone before their first run was over, and not because they were sent on: the step they had last done and
-- the seconds they stood on it. The funnel counts a player once; this tells every time one leaves. Sent on by a teleport
-- that never took them (`cause`: VisitsCore.CauseOf's) is a drop too.
local function logDrop(player: Player, cause: string?)
	local state = onboarding[player]
	if not state or not state.IsCounted or state.Done.FirstRunOver then return end
	local last = state.Last
	if not last or (state.IsSentOn and cause ~= "StuckTeleport") then return end
	logCustom(player, "OnboardingLeft", math.floor(os.clock() - state.LastAt + 0.5), last, where())
end

-- `player` has left the game, and was not sent on: why, as far as it shows, where, and the screen they had open. Whoever
-- they are, new or not.
local function logLeft(player: Player, left: VisitsService.TLeft)
	if left.Cause == "SentOn" then return end
	local place = if left.Place == "Tutorial" then left.Place else where()
	logCustom(player, "Left", left.Seconds, left.Cause, place, left.Screen or "None")
end

local function saveOnboarding(player: Player)
	local state = onboarding[player]
	if not state or not state.IsDirty then return end
	DatabaseService.Update(player, function(profile)
		profile.Onboarding = { Version = ONBOARDING_VERSION, Done = state.Done }
		return true
	end)
end

-- ============================== Playtime ==============================

-- `player`'s save is open: their visit begins here, or goes on from another server. `profile` as it loaded.
local function startPlaytime(player: Player, profile: TProfile.TProfile)
	local play = VisitsService.PlayOf(player)
	if not play then return end
	minutesTold[player] = play.Before // 60
	if not play.IsNew then return end
	-- No visit kept but runs played: a player from before the visits were.
	local isFirst = profile.Visits == nil and not hasPlayed(profile)
	local breakdown = fields(if isFirst then "First visit" else "Later visit")
	send(player, "LogFunnelStepEvent", PLAYTIME_FUNNEL, play.Id, 1, "Joined", breakdown)
end

-- Every minute `player` has played since the last one told.
local function tellPlaytime(player: Player)
	local told = minutesTold[player]
	if not told or told >= PLAYTIME_MINUTES then return end
	local play = VisitsService.PlayOf(player)
	if not play then return end
	for minute = told + 1, math.min(play.Seconds // 60, PLAYTIME_MINUTES) do
		send(player, "LogFunnelStepEvent", PLAYTIME_FUNNEL, play.Id, minute + 1, `{minute} min`)
		minutesTold[player] = minute
	end
end

-- ============================== The run ==============================

function AnalyticsEventsService.LogRunStep(player: Player, step: string)
	local run = runs[player]
	if not run or run.Start.IsLate or run.Logged[step] then return end
	local index = table.find(RUN_STEPS, step)
	if not index then return end

	run.Logged[step] = true
	send(player, "LogFunnelStepEvent", RUN_FUNNEL, run.Id, index, step)
end

-- A kill of `player`'s own. Called for every one.
function AnalyticsEventsService.LogKill(player: Player)
	AnalyticsEventsService.LogRunStep(player, "FirstKill")
	AnalyticsEventsService.LogOnboarding(player, "FirstKill")
end

-- Wave `number` cleared with `player` in the run. A wave with no step of its own is none of the funnel's.
function AnalyticsEventsService.LogWaveCleared(player: Player, number: number)
	AnalyticsEventsService.LogRunStep(player, `Cleared{number}`)
	AnalyticsEventsService.LogOnboarding(player, "FirstWaveCleared")
	if number <= 3 or number % 5 == 0 then VisitsService.Note(player, `Cleared wave {number}`) end
	local run = runs[player]
	if run and run.Number == "Second" and number >= 5 then
		AnalyticsEventsService.LogOnboarding(player, "SecondRunCleared5")
	end
end

-- Whether the run `player` is in is the first they ever play (the tutorial's is none).
function AnalyticsEventsService.IsFirstRun(player: Player): boolean
	local run = runs[player]
	return run ~= nil and run.Number == "First"
end

-- A run begins for `player`: one session of the funnel, whose breakdowns Roblox reads off this first step alone.
function AnalyticsEventsService.StartRun(player: Player, start: TRunStart)
	local state = onboarding[player]
	local done = if state and state.IsCounted then state.Done else nil
	local number = "Later"
	if done and not done.RunStarted then
		number = "First"
	elseif done and not done.SecondRun then
		number = "Second"
	end

	local run: TRun = {
		Id = HttpService:GenerateGUID(false),
		Start = start,
		Place = `{start.MapName} {start.Difficulty}`,
		Number = number,
		Logged = { Started = true },
		HasBought = false,
	}
	runs[player] = run
	goldOf[player] = 0
	VisitsService.SetLost(player, false)
	VisitsService.SetInRun(player, true)
	local late = if start.IsLate then ", came in late" else ""
	VisitsService.Note(player, `Run begins: {run.Place}, {start.ClassName}, party of {start.PartySize}{late}`)

	if not start.IsLate then
		local breakdown = fields(run.Place, start.ClassName, number)
		send(player, "LogFunnelStepEvent", RUN_FUNNEL, run.Id, 1, "Started", breakdown)
	end
	for tier, weapon in start.Weapons do
		logCustom(player, "WeaponTaken", weapon.Level, `Tier {tier}`, weapon.Name)
	end
	if number ~= "Later" then
		AnalyticsEventsService.LogOnboarding(player, if number == "First" then "RunStarted" else "SecondRun")
	end
end

-- The run is over for `player` at wave `reached` after `seconds`. Once a run: a player already out of it is passed over.
function AnalyticsEventsService.EndRun(player: Player, result: TRunResult, reached: number, seconds: number)
	local run = runs[player]
	if not run then return end
	runs[player] = nil
	if result == "Wiped" then VisitsService.SetLost(player, true) end
	VisitsService.SetInRun(player, false)
	VisitsService.Note(player, `Run over: {result}, wave {reached}, {math.floor(seconds / 60 + 0.5)} min`)

	local band = bandOf(reached)
	flush(player, band)
	if run.Start.IsLate then
		logCustom(player, "LateRunEnded", reached, result, run.Place, band)
		return
	end
	logCustom(player, "RunEnded", reached, result, run.Place, band)
	logCustom(player, "RunMinutes", math.floor(seconds / 60 + 0.5), result, run.Place, `Party of {run.Start.PartySize}`)
	logCustom(player, "ClassRun", reached, run.Start.ClassName, result, run.Place)
end

-- A wave opened: what is told by a wave from now on is told by this one.
function AnalyticsEventsService.SetWave(number: number)
	wave = math.max(number, 1)
	VisitsService.SetWave(wave)
end

-- Everybody's Gold and Gems go out, told by the band of wave `number`.
function AnalyticsEventsService.FlushRun(number: number)
	for player in table.clone(moved) do
		flush(player, bandOf(number), true)
	end
end

-- The run's event that came last (its data Name), nil as a run starts: what its Gold and Gems are told by.
function AnalyticsEventsService.SetEvent(name: string?)
	eventName = name
end

function AnalyticsEventsService.LogEvent(player: Player, name: string, isCompleted: boolean, number: number)
	logCustom(player, "EventEnded", 1, name, if isCompleted then "Completed" else "Missed", bandOf(number))
	VisitsService.Note(player, `Event {name}: {if isCompleted then "completed" else "missed"}`)
end

-- `cause` is what downed them: an enemy's Name, or the event's.
function AnalyticsEventsService.LogDeath(player: Player, cause: string, className: string)
	logCustom(player, "PlayerDeath", wave, cause, className, bandOf(wave))
	VisitsService.SetDowned(player, true)
	VisitsService.Note(player, `Downed by {cause}, wave {wave}`)
end

-- `player` is on their feet again.
function AnalyticsEventsService.LogBackUp(player: Player)
	VisitsService.SetDowned(player, false)
	VisitsService.Note(player, "Back up")
end

-- A boss's fight is over for `player`, `seconds` after it came: "Beaten", "Wiped" or "Left".
function AnalyticsEventsService.LogBoss(player: Player, name: string, outcome: string, seconds: number)
	local run = runs[player]
	logCustom(player, "BossFight", math.floor(seconds + 0.5), name, outcome, if run then run.Place else nil)
	VisitsService.Note(player, `Boss {name}: {outcome}, {math.floor(seconds + 0.5)} s`)
end

-- A card of the upgrade pod's, kept by hand or dealt to them as its time ran out.
function AnalyticsEventsService.LogUpgradePicked(player: Player, card: string, rarity: string, isAuto: boolean)
	AnalyticsEventsService.LogRunStep(player, "FirstPodPick")
	logCustom(player, "UpgradePicked", 1, card, rarity, if isAuto then "Auto" else "Hand")
end

-- The goal of the run's mission, by its data's Name, was done with `player` in it: their first time or again.
function AnalyticsEventsService.LogMissionGoal(player: Player, name: string, isFirst: boolean)
	local run = runs[player]
	logCustom(
		player,
		"MissionGoalDone",
		wave,
		name,
		if isFirst then "First" else "Again",
		if run then run.Place else nil
	)
	VisitsService.Note(player, `Mission {name}: goal done`)
end

-- What `player` did with their pod at the rest after boss number `bosses`: "Extracted", "SentBack" or "LeftEmpty".
function AnalyticsEventsService.LogRestChoice(player: Player, choice: string, bosses: number)
	logCustom(player, "RestChoice", bosses, choice, if bosses >= 4 then "Boss 4+" else `Boss {bosses}`)
	VisitsService.Note(player, `Pod after boss {bosses}: {choice}`)
end

-- ============================== Anywhere ==============================

function AnalyticsEventsService.LogOrder(player: Player, board: string, name: string)
	logCustom(player, "OrderDone", 1, board, name)
	VisitsService.Note(player, `Order done: {name}`)
end

function AnalyticsEventsService.LogAchievement(player: Player, name: string)
	logCustom(player, "AchievementDone", 1, name)
	VisitsService.Note(player, `Achievement: {name}`)
end

-- `player` is back in the lobby after `days` away ("Back"), owed the gift for it or not; or takes that gift ("Taken").
function AnalyticsEventsService.LogComeback(player: Player, stage: "Back" | "Taken", days: number, isOwed: boolean)
	logCustom(player, "Comeback", days, stage, if isOwed then "Gift" else "No gift")
end

-- An offer the server put in front of `player` ("Shown"), one they asked the price of ("Asked") or paid for
-- ("Bought"), or whose free trial they began ("Tried"). The Robux are Roblox's to count.
function AnalyticsEventsService.LogOffer(player: Player, offer: string, stage: "Shown" | "Asked" | "Tried" | "Bought")
	if stage ~= "Bought" and isCapped(player, `{offer} {stage}`, Tune.MOST_ASKED) then return end
	logCustom(player, "Offer", 1, offer, stage, where())
	-- A price asked for or paid is noted as Roblox's dialog shuts.
	if stage == "Shown" or stage == "Tried" then VisitsService.Note(player, `Offer {offer}: {string.lower(stage)}`) end
end

-- A press their client refused as they could not pay, for a thing of `kind` (ECannotAfford) with data Id `id`. The
-- client's word, so each thing is told once a session and only so many of them.
function AnalyticsEventsService.LogCannotAfford(player: Player, kind: number, id: number)
	local unpaid = UNPAID[kind]
	if not unpaid then return end
	local things = unpaid.Things
	local thing = if things then things[id] else nil
	if things and not thing then return end

	local item = if thing then thing.Name else unpaid.Name
	if isCapped(player, `Unpaid {unpaid.Name} {item}`, 1) or isCapped(player, "Unpaid", Tune.MOST_UNPAID) then
		return
	end
	logCustom(player, "CannotAfford", 1, unpaid.Name, item, where())
	VisitsService.Note(player, `Could not afford {item}`)
end

-- The black market's Queen let `player` go: how they came to her and whether they leave with a weapon.
function AnalyticsEventsService.LogMarketVisit(player: Player, way: string, hasBought: boolean)
	if isCapped(player, "MarketVisit", Tune.MOST_ASKED) then return end
	logCustom(player, "MarketVisit", 1, way, if hasBought then "Bought" else "Nothing")
	VisitsService.Note(player, `Black market: {if hasBought then "bought a weapon" else "left with nothing"}`)
end

-- The console's `analytics`: prints every event in the server's output as it would go out. Returns whether it is on.
function AnalyticsEventsService.TogglePrint(): boolean
	isPrinting = not isPrinting
	return isPrinting
end

AnalyticsEventsService.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.PLAYTIME_SECONDS)
			for player in minutesTold do
				tellPlaytime(player)
			end
		end
	end)
	if IS_MATCH then return end
	task.spawn(function()
		while true do
			task.wait(if IS_AFK then Tune.AFK_FLUSH_SECONDS else Tune.LOBBY_FLUSH_SECONDS)
			for player in moved do
				flush(player, where())
			end
		end
	end)
end

AnalyticsEventsService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	lastProfiles[player] = profile
	onboarding[player] = readOnboarding(profile)
	startPlaytime(player, profile)

	-- A match's arrival is MatchService's to tell: which run it is comes with the party's token.
	if IS_MATCH or IS_AFK then return end
	local done = onboarding[player].Done
	AnalyticsEventsService.LogOnboarding(player, "Joined")
	if done.TutorialOver then AnalyticsEventsService.LogOnboarding(player, "ArrivedInLobby") end
	if done.RunStarted then AnalyticsEventsService.LogOnboarding(player, "BackInLobby") end
end :: TPlayerEvents.OnDataLoaded

AnalyticsEventsService.OnPlayerDisconnected = function(player: Player)
	-- Read now: the console's service forgets who used a command on this same event.
	if runCheats.HasUsedCommand(player) then silenced[player] = true end
	saveOnboarding(player)
	-- After the other hooks: they end the run they walk out of and write the last of what they gathered.
	task.defer(function()
		tellPlaytime(player)
		local left = VisitsService.Finish(player)
		if left then logLeft(player, left) end
		logDrop(player, if left then left.Cause else nil)
		flush(player, where())
		runs[player] = nil
		onboarding[player] = nil
		minutesTold[player] = nil
		lastProfiles[player] = nil
		goldOf[player] = nil
		moved[player] = nil
		asked[player] = nil
		silenced[player] = nil
	end)
end :: TPlayerEvents.OnPlayerDisconnected

DatabaseService.OnProfileChanged:Connect(function(player: Player, profile: TProfile.TProfile)
	local before = lastProfiles[player]
	lastProfiles[player] = profile
	local said = sources[profile]
	sources[profile] = nil
	if not before or before == profile then return end

	local source = if said then said.Name else EEconomySources.Unknown
	local item = if said then said.Item else nil
	if source == EEconomySources.Event then item = eventName end
	local gems = profile.Gems - before.Gems
	add(player, "Gems", gems, source, item)
	noteGems(player, gems, source, item)

	local hasMoved = gems ~= 0
	local held: { [string]: number } = if profile.Mutation then profile.Mutation.Energy else {}
	local heldBefore: { [string]: number } = if before.Mutation then before.Mutation.Energy else {}
	for shard, amount in held do
		local change = amount - (heldBefore[shard] or 0)
		if change == 0 then continue end
		hasMoved = true
		add(player, "Shards", change, source, item, shard)
	end
	for shard, amount in heldBefore do
		if held[shard] then continue end
		hasMoved = true
		add(player, "Shards", -amount, source, item, shard)
	end
	if hasMoved and not said and IS_STUDIO then
		warn("[AnalyticsEventsService] Gems or shards moved by a write that names no source (SetSource)")
	end
end)

-- Needs nothing checked but that the thing exists: it is a count and changes nothing.
ClientNetworkAnalytics.CannotAfford.On(function(player: Player, kind: number, id: number)
	AnalyticsEventsService.LogCannotAfford(player, kind, id)
end)

return Ignis.Register(AnalyticsEventsService)
