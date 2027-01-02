-- What each player did on this server and how they left it, kept in their save (TProfile.Visits, VisitsCore) for whoever
-- asks later what became of them: the console's `visits`, `tools/visits.py`. The analytics (AnalyticsEventsService) tell
-- it what happens and ask it why somebody left; what only a client knows, that client says (VisitController).
-- A console command silences the analytics and never this.
local HttpService = game:GetService("HttpService")
local MarketplaceService = game:GetService("MarketplaceService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")
local TeleportService = game:GetService("TeleportService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local NetworkMeta = require(ServerScriptService.GlobalServer.NetworkMeta)
local DatabaseService = require(script.Parent.DatabaseService)
local runCheats = require(script.Parent.Parent.Utils.runCheats)
local ShopCore = require(ReplicatedStorage.GlobalShared.Core.ShopCore)
local VisitsCore = require(ReplicatedStorage.GlobalShared.Core.VisitsCore)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local EProducts = require(ReplicatedStorage.Types.Enums.EProducts)
local TPlayerEvents = require(ReplicatedStorage.Types.Events.TPlayerEvents)
local TProfile = require(ReplicatedStorage.Types.TProfile)

local ClientNetworkAnalytics = NetworkMeta.Client.Analytics

local Tune = table.freeze({
	-- A stay is written this often as it goes, so somebody still here can be read, and a server that crashes loses little.
	WRITE_SECONDS = 120,
	-- A save this long (JSON characters, about half of what a DataStore takes) keeps no visits: they are the first to go.
	-- The fullest one there can be is far under it (tools/lune/savesize.luau), so it is a fault worth an error.
	SAVE_CHARS = 2_000_000,
})

-- How somebody left.
export type TLeft = { Cause: string, Place: string, Screen: string?, Seconds: number }

-- How long somebody has played this visit, every server of it together (VisitsCore.PlayedBy). Before: the seconds
-- before this server. IsNew: the visit began on this one.
export type TPlay = { Id: string, Before: number, Seconds: number, IsNew: boolean }

type TVisit = {
	JoinedAt: number,
	Stay: TProfile.TStay,
	-- The stays before this one, as their save held them; nil until it is open, and nothing is written before then.
	Before: { TProfile.TStay }?,
	-- Seconds of this stay from before this server, by the clock: the AFK world moves its players from one to the next.
	Carried: number,
	SentAt: number?,
	PulseAt: number?,
	IsLoaded: boolean,
	IsMenuOpen: boolean,
	Idle: number,
	Fps: number?,
	PingMs: number?,
	MemoryMb: number,
	-- In a run: the wave its frame rates are being added up for, their sum and how many (settleFps).
	IsInRun: boolean,
	FpsWave: number,
	FpsSum: number,
	FpsCount: number,
	-- The screen open now, since when, and its line in the log.
	Screen: string?,
	ScreenAt: number,
	ScreenLine: string?,
	IsDowned: boolean,
	LostAt: number?,
	-- What NoteOnce has said.
	Noted: { [string]: boolean },
	-- Gone or going, and whether they were kicked: whatever is still told of them is written at once.
	IsLeaving: boolean,
	IsKicked: boolean,
	-- Their save is past SAVE_CHARS: nil until they leave.
	IsSaveFull: boolean?,
}

local PLACE = if game.PlaceId == EPlaceIds.Game then "Game" elseif game.PlaceId == EPlaceIds.Afk then "AFK" else "Lobby"

local productNames: { [number]: string } = {}
for name, productId in EProducts :: { [string]: number } do
	productNames[productId] = name
end

local visits: { [Player]: TVisit } = {}
-- The run's last wave to start, 0 before the first.
local currentWave = 0

local VisitsService = {}

local function lengthOf(value: any): number
	return #HttpService:JSONEncode(value)
end

-- `player`'s visit here, begun when it is first asked for: their save may be open before this service hears they joined.
local function visitOf(player: Player): TVisit
	local visit = visits[player]
	if visit then return visit end

	local made: TVisit = {
		JoinedAt = os.clock(),
		Stay = { At = os.time(), Place = PLACE, Seconds = 0, Log = {} },
		Before = nil,
		Carried = 0,
		SentAt = nil,
		PulseAt = nil,
		IsLoaded = false,
		IsMenuOpen = false,
		Idle = 0,
		Fps = nil,
		PingMs = nil,
		MemoryMb = 0,
		IsInRun = false,
		FpsWave = 0,
		FpsSum = 0,
		FpsCount = 0,
		Screen = nil,
		ScreenAt = 0,
		ScreenLine = nil,
		IsDowned = false,
		LostAt = nil,
		Noted = {},
		IsLeaving = false,
		IsKicked = false,
		IsSaveFull = nil,
	}
	visits[player] = made
	return made
end

local function secondsOf(visit: TVisit): number
	return visit.Carried + math.floor(os.clock() - visit.JoinedAt)
end

local function causeOf(visit: TVisit): string
	local now = os.clock()
	return VisitsCore.CauseOf({
		IsKicked = visit.IsKicked,
		SentSeconds = if visit.SentAt then now - visit.SentAt else nil,
		IsLoaded = visit.IsLoaded,
		SilentSeconds = if visit.PulseAt then now - visit.PulseAt else nil,
		-- As it was last heard: what they pressed since is not known.
		IdleSeconds = visit.Idle,
		IsDowned = visit.IsDowned,
		LostSeconds = if visit.LostAt then now - visit.LostAt else nil,
		Fps = visit.Fps,
		PingMs = visit.PingMs,
		Screen = visit.Screen,
	})
end

-- How they were just as they left, in words.
local function lastOf(visit: TVisit): string
	local parts = {}
	if visit.SentAt then table.insert(parts, `{math.floor(os.clock() - visit.SentAt)} s after a teleport set off`) end
	if visit.Screen then table.insert(parts, `{visit.Screen} open`) end
	if visit.IsMenuOpen then table.insert(parts, "Roblox's menu open") end
	if visit.IsDowned then table.insert(parts, "downed") end
	local pulseAt = visit.PulseAt
	if not pulseAt then
		table.insert(parts, "their game was never heard from")
		return table.concat(parts, ", ")
	end
	table.insert(parts, `last heard {math.floor(os.clock() - pulseAt)} s before`)
	table.insert(parts, `{visit.Idle} s since a press`)
	table.insert(parts, `{visit.Fps or "?"} FPS`)
	table.insert(parts, `{visit.PingMs or "?"} ms`)
	table.insert(parts, `{visit.MemoryMb} MB`)

	return table.concat(parts, ", ")
end

-- `rates` with the wave being played on it.
local function fpsWith(visit: TVisit): string?
	if visit.FpsCount == 0 then return visit.Stay.Fps end
	return VisitsCore.AddFps(visit.Stay.Fps, visit.FpsWave, visit.FpsSum / visit.FpsCount)
end

local function settleFps(visit: TVisit)
	visit.Stay.Fps = fpsWith(visit)
	visit.FpsSum, visit.FpsCount = 0, 0
end

local function isSaveFull(player: Player): boolean
	local profile = DatabaseService.Get(player)
	local length = if profile then lengthOf(profile) else 0
	if length <= Tune.SAVE_CHARS then return false end
	task.spawn(error, `[VisitsService] The save of user {player.UserId} is {length} characters: no visits kept in it.`)
	return true
end

local function write(player: Player, visit: TVisit)
	local before = visit.Before
	if not before then return end
	local stay = visit.Stay
	stay.Seconds = secondsOf(visit)
	stay.End = if visit.IsLeaving then causeOf(visit) else nil
	stay.Last = if visit.IsLeaving then lastOf(visit) else nil

	local stays = table.clone(before)
	-- A copy: what is written is frozen, and this stay goes on.
	local copy = table.clone(stay)
	copy.Log = table.clone(stay.Log)
	copy.Fps = fpsWith(visit)
	table.insert(stays, copy)
	-- Asked once, though a leave writes several times (Note): it reads the whole save.
	if visit.IsLeaving and visit.IsSaveFull == nil then visit.IsSaveFull = isSaveFull(player) end
	local kept = if visit.IsSaveFull then nil else VisitsCore.Trim(stays, lengthOf)
	DatabaseService.Update(player, function(profile)
		profile.Visits = kept
		return true
	end, { "Visits" })
end

-- `player` did something worth a line. `text` in plain words: names, never ids.
function VisitsService.Note(player: Player, text: string)
	local visit = visits[player]
	if not visit then return end
	VisitsCore.Add(visit.Stay, secondsOf(visit), text)
	-- Told by the hooks that come after this service's: the save closes once they are done. In a thread of its own, so a
	-- fault here never stops whoever told it (a run being ended).
	if visit.IsLeaving then task.spawn(write, player, visit) end
end

-- As Note, the first time in this stay that `text` is said: for what is told again and again.
function VisitsService.NoteOnce(player: Player, text: string)
	local visit = visits[player]
	if not visit or visit.Noted[text] then return end
	visit.Noted[text] = true
	VisitsService.Note(player, text)
end

-- `player`'s stay is the tutorial's run, not any other.
function VisitsService.SetTutorial(player: Player)
	local visit = visits[player]
	if visit then visit.Stay.Place = "Tutorial" end
end

-- A teleport of `player`'s set off to `where`: called where it is made. Leaving soon after is no drop.
function VisitsService.MarkSent(player: Player, where: string)
	local visit = visits[player]
	if not visit then return end
	visit.SentAt = os.clock()
	VisitsService.Note(player, `Sent to the {where}`)
end

-- It came to nothing (`why`), and they stay.
function VisitsService.ClearSent(player: Player, why: string)
	local visit = visits[player]
	if not visit or not visit.SentAt then return end
	visit.SentAt = nil
	VisitsService.Note(player, `Not sent: {why}`)
end

-- Whether `player` is on the floor in a run.
function VisitsService.SetDowned(player: Player, isDowned: boolean)
	local visit = visits[player]
	if visit then visit.IsDowned = isDowned end
end

-- A run begins for `player`, or their squad fell in it.
function VisitsService.SetLost(player: Player, isLost: boolean)
	local visit = visits[player]
	if not visit then return end
	visit.LostAt = if isLost then os.clock() else nil
	visit.IsDowned = false
end

-- Wave `wave` of the run has started, for everybody in it.
function VisitsService.SetWave(wave: number)
	currentWave = wave
end

-- A run begins for `player` or is over for them: their frame rate is kept wave by wave in between.
function VisitsService.SetInRun(player: Player, isInRun: boolean)
	local visit = visits[player]
	if not visit then return end
	settleFps(visit)
	visit.IsInRun = isInRun
	if isInRun then return end
	-- The last one out: the next run's first pulses come before its wave 1, and are not this one's last wave.
	for _, other in visits do
		if other.IsInRun then return end
	end
	currentWave = 0
end

-- `player`'s visit so far, `Id` its own however many servers it takes. Nil until their save is open.
function VisitsService.PlayOf(player: Player): TPlay?
	local visit = visits[player]
	if not visit or not visit.Before then return nil end
	local stay = visit.Stay
	return {
		Id = `{player.UserId}-{stay.VisitAt or stay.At}`,
		Before = stay.PlayedBefore or 0,
		Seconds = VisitsCore.PlayedBy(stay, secondsOf(visit)),
		IsNew = not stay.VisitAt and visit.Carried == 0,
	}
end

-- How `player`, who is gone, left; forgets them. Asked once every leave hook has run.
function VisitsService.Finish(player: Player): TLeft?
	local visit = visits[player]
	if not visit then return nil end
	visits[player] = nil
	return {
		Cause = causeOf(visit),
		Place = visit.Stay.Place,
		Screen = visit.Screen,
		Seconds = math.floor(os.clock() - visit.JoinedAt),
	}
end

-- The open screen's line says how long it was open, once it shuts.
local function shutScreen(visit: TVisit)
	local line = visit.ScreenLine
	visit.ScreenLine = nil
	if not line then return end
	-- By its words: lines let go from the middle move the rest up.
	local at = table.find(visit.Stay.Log, line)
	if at then visit.Stay.Log[at] = `{line} for {math.floor(os.clock() - visit.ScreenAt + 0.5)} s` end
end

local function setScreen(player: Player, visit: TVisit, screen: string?)
	if screen == visit.Screen then return end
	shutScreen(visit)
	visit.Screen = screen
	visit.ScreenAt = os.clock()
	if not screen then return end
	local at = VisitsCore.Add(visit.Stay, secondsOf(visit), `Opened {screen}`)
	visit.ScreenLine = visit.Stay.Log[at]
end

VisitsService.OnStart = function()
	task.spawn(function()
		while true do
			task.wait(Tune.WRITE_SECONDS)
			for player, visit in visits do
				if not visit.IsLeaving then write(player, visit) end
			end
		end
	end)
end

VisitsService.OnPlayerConnected = function(player: Player)
	visitOf(player)
end :: TPlayerEvents.OnPlayerConnected

VisitsService.OnDataLoaded = function(player: Player)
	local profile = DatabaseService.Get(player)
	if not profile then return end
	local visit = visitOf(player)
	local before = table.clone(profile.Visits or {})
	local last = before[#before]
	local isGoingOn = last ~= nil and VisitsCore.IsSameVisit(last, visit.Stay)
	if isGoingOn and PLACE == "AFK" and last.Place == PLACE then
		-- One stay however many servers the AFK world moves them through, or a night of it would push out every other.
		table.remove(before)
		local stay = table.clone(last)
		stay.Log = table.clone(last.Log)
		visit.Carried = visit.Stay.At - last.At
		visit.Stay = stay
	elseif isGoingOn then
		VisitsCore.GoOn(last, visit.Stay)
	end
	visit.Before = before
end :: TPlayerEvents.OnDataLoaded

VisitsService.OnPlayerDisconnected = function(player: Player, _, reason: Enum.PlayerExitReason?)
	local visit = visits[player]
	if not visit then return end
	visit.IsLeaving = true
	visit.IsKicked = reason ~= nil and reason ~= Enum.PlayerExitReason.Unknown
	shutScreen(visit)
	write(player, visit)
end :: TPlayerEvents.OnPlayerDisconnected

-- What a client says of itself is only written down and counted, never acted on: a lie changes nothing but its own
-- visit. Nothing is kept as it came: a number is a place in a list or held to a range.
ClientNetworkAnalytics.Device.On(function(player: Player, device: number, width: number, height: number)
	local visit = visits[player]
	if not visit then return end
	visit.Stay.Device = `{VisitsCore.DEVICES[device] or "Unknown"} {width}x{height}`
end)

ClientNetworkAnalytics.Pulse.On(
	function(
		player: Player,
		screen: number,
		fps: number,
		memoryMb: number,
		idle: number,
		isLoaded: boolean,
		isMenuOpen: boolean,
		graphicsLevel: number,
		drawnPercent: number
	)
		local visit = visits[player]
		if not visit or visit.IsLeaving then return end
		visit.PulseAt = os.clock()
		visit.Fps = math.min(fps, 999)
		visit.MemoryMb = memoryMb
		visit.Idle = idle
		visit.IsMenuOpen = isMenuOpen
		visit.PingMs = math.floor(player:GetNetworkPing() * 1000)
		if isLoaded and not visit.IsLoaded then
			visit.IsLoaded = true
			visit.Stay.LoadSeconds = visit.Stay.LoadSeconds or math.floor(os.clock() - visit.JoinedAt)
		end
		-- 0 until it has counted any.
		if visit.IsInRun and currentWave > 0 and visit.Fps > 0 then
			if visit.FpsWave ~= currentWave then settleFps(visit) end
			visit.FpsWave = currentWave
			visit.FpsSum += visit.Fps
			visit.FpsCount += 1
		end
		local level = if graphicsLevel == 0 then "Automatic" else `level {math.min(graphicsLevel, 10)}`
		VisitsService.NoteOnce(player, `Graphics: {level}, drawing {math.min(drawnPercent, 200) // 10 * 10}%`)
		setScreen(player, visit, VisitsCore.SCREENS[screen])
	end
)

TeleportService.TeleportInitFailed:Connect(function(player: Player, result: Enum.TeleportResult)
	VisitsService.ClearSent(player, `the teleport failed ({result.Name})`)
end)

local function notePrice(player: Player?, name: string, isPurchased: boolean)
	if not player then return end
	VisitsService.Note(player, if isPurchased then `Bought {name} with Robux` else `Shut the Robux price of {name}`)
end

MarketplaceService.PromptProductPurchaseFinished:Connect(
	function(userId: number, productId: number, isPurchased: boolean)
		local sold = ShopCore.ByProduct[productId]
		local name = if sold then sold.Offer.Name else productNames[productId]
		notePrice(Players:GetPlayerByUserId(userId), name or "something", isPurchased)
	end
)

MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player: Player, passId: number, isPurchased: boolean)
	local offer = ShopCore.ByPass[passId]
	notePrice(player, if offer then offer.Name else "a pass", isPurchased)
end)

runCheats.OnMarked:Connect(function(player: Player)
	VisitsService.Note(player, "Used a console command")
end)

return Ignis.Register(VisitsService)
