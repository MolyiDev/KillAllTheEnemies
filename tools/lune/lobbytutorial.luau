-- How a new player is sent from the lobby to the tutorial (LobbyTutorialService), on a clock of its own: a teleport that
-- starts, fails, or never answers, and a client slow to load. Nobody may be kept from playing by it, sent twice while one
-- stands, nor sent before their client has said it is ready.
--   lune run tools/lune/lobbytutorial.luau "$PWD"
local process = require("@lune/process")
local H = require("./harness")(process.args[1])

local LOBBY = "ServerScriptService/Server/Services/"
local SERVICES = "ServerScriptService/GlobalServer/Services/"
-- LoadingScreen.client's READY_CAP_SECONDS: past it the screen lifts whatever the lobby says.
local SCREEN_SECONDS = 75

-- ============================== The clock

local now = 0
local sleeping: { { At: number, Thread: thread } } = {}
local function resume(thread: thread, ...: any)
	local ok, err = coroutine.resume(thread, ...)
	if not ok then error(debug.traceback(thread, tostring(err)), 0) end
end
local clock = {
	spawn = function(fn: any, ...: any)
		resume(coroutine.create(fn), ...)
	end,
	wait = function(seconds: number?): number
		local from = now
		table.insert(sleeping, { At = now + math.max(seconds or 0, 1 / 60), Thread = coroutine.running() })
		coroutine.yield()
		return now - from
	end,
}
H.Task = clock
H.Os = {
	clock = function()
		return now
	end,
}

local function runTo(at: number)
	while true do
		table.sort(sleeping, function(a, b)
			return a.At < b.At
		end)
		local nextUp = sleeping[1]
		if not nextUp or nextUp.At > at then break end
		table.remove(sleeping, 1)
		now = nextUp.At
		resume(nextUp.Thread)
	end
	now = at
end

-- ============================== The lobby round it

type TSent = { At: number, ServerId: string, Token: string }
type TCase = {
	-- What the call to teleport does (it may wait or throw), given the number of the try.
	Teleport: (player: any, try: number) -> (),
	Store: (() -> ())?,
	Arrivals: number?,
	-- When their client says it is ready (0 when nil), math.huge for never.
	ReadyAt: number?,
	-- Invited into a friend's match (LobbyService's sendToMatch): what comes of it, given the player, 10 s after they join.
	Invited: ((player: any) -> ())?,
	IsOff: boolean?,
	IsStudio: boolean?,
}

local silent = setmetatable({}, {
	__index = function()
		return function() end
	end,
})
local initFailed: ((...any) -> ())? = nil
local clientSays: ((...any) -> ())? = nil
local sent: { TSent } = {}
local stored: { [string]: any } = {}
local steps, missed = {}, {}
local ids = 0
local profile: any = nil
local case: TCase

H.Env.DateTime = {
	now = function()
		return { UnixTimestampMillis = 0 }
	end,
}
H.Env.Instance = {
	new = function(class: string)
		assert(class == "TeleportOptions", class)
		return {
			SetTeleportData = function(self, data)
				self.Data = data
			end,
		}
	end,
}
H.Env.warn = function() end
H.StubService("HttpService", {
	GenerateGUID = function()
		ids += 1
		return `id{ids}`
	end,
})
H.StubService("Players", {
	GetPlayers = function()
		return {}
	end,
})
H.StubService("RunService", {
	IsStudio = function()
		return case.IsStudio == true
	end,
})
H.StubService("TeleportService", {
	TeleportInitFailed = {
		Connect = function(_, fn)
			initFailed = fn
		end,
	},
	TeleportAsync = function(_, _, players, options)
		table.insert(sent, { At = now, ServerId = options.ReservedServerId, Token = options.Data.SecureToken })
		case.Teleport(players[1], #sent)
	end,
})
local connect = { Connect = function() end }
H.Stub("ServerScriptService/GlobalServer/NetworkMeta", {
	Client = {
		Lobby = {
			TutorialSeen = {
				On = function(fn)
					clientSays = fn
				end,
			},
		},
	},
	Server = {
		Lobby = {
			TutorialStep = {
				Fire = function(_, step)
					table.insert(steps, { At = now, Step = step })
				end,
			},
		},
	},
})
H.Stub(SERVICES .. "AnalyticsEventsService", {
	LogOnboarding = function() end,
	LogTutorialMissed = function(_, why)
		table.insert(missed, why)
	end,
})
H.Stub(SERVICES .. "DatabaseService", {
	OnProfileChanged = connect,
	Get = function()
		return profile
	end,
	Update = function(_, mutate)
		mutate(profile)
	end,
})
H.Stub("ServerScriptService/GlobalServer/Utils/JoinData", {
	StoreAsync = function(token, message)
		if case.Store then case.Store() end
		stored[token] = message
	end,
})
H.Stub("ReplicatedStorage/Shared/Core/AfkCore", {
	IsAfkWorld = function()
		return false
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/ConfigsCore", { Observe = function() end, WaitFor = function() end })
H.Stub("ReplicatedStorage/GlobalShared/Core/SwitchesCore", {
	Observe = function() end,
	IsOn = function()
		return true
	end,
	IsSystemOn = function()
		return not case.IsOff
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/playerPresence", silent)
H.Replace(
	"ReplicatedStorage/Shared/Core/LobbyTutorialCore",
	`{process.args[1]}/src/Lobby/Shared/Core/LobbyTutorialCore.luau`
)
H.Replace(LOBBY .. "LobbyTutorialService", `{process.args[1]}/src/Lobby/Server/Services/LobbyTutorialService.luau`)
case = { Teleport = function() end }
local Service = H.require(LOBBY .. "LobbyTutorialService")
local LobbyTutorialCore = H.require("ReplicatedStorage/Shared/Core/LobbyTutorialCore")
local ESteps = LobbyTutorialCore.ESteps
local InvitesCore = H.require("ReplicatedStorage/GlobalShared/Core/InvitesCore")
assert(initFailed, "nothing listens to TeleportInitFailed")
assert(clientSays, "nothing listens to TutorialSeen")

local problems = 0
local function check(isRight: boolean, what: string)
	print(if isRight then "  ok  " else "  FAIL", what)
	if not isRight then
		problems += 1
	end
end

local function play(name: string, played: TCase): any
	case = played
	now, ids = 0, 0
	table.clear(sleeping)
	table.clear(sent)
	table.clear(stored)
	table.clear(steps)
	table.clear(missed)
	profile = { Tutorial = { Step = 0, Arrivals = played.Arrivals }, Records = {} }
	local player = {
		Name = "New",
		UserId = 1,
		Parent = "Players",
		GetJoinData = function()
			return { LaunchData = if played.Invited then InvitesCore.MATCH_LAUNCH_PREFIX .. "job" else nil }
		end,
	}
	print(name)
	if played.Invited then Service.Hold(player, true) end
	Service.OnDataLoaded(player)
	local readyAt = played.ReadyAt or 0
	runTo(math.min(readyAt, 200))
	if readyAt < 200 then (clientSays :: any)(player, LobbyTutorialCore.ESeen.Ready) end
	if played.Invited then
		runTo(10)
		played.Invited(player)
	end
	runTo(200)
	Service.OnPlayerDisconnected(player)
	return player
end

-- When the lobby became theirs, nil if it never did.
local function letInAt(): number?
	local last = steps[#steps]
	return if last and last.Step ~= ESteps.Sent then last.At else nil
end

local function checkLetIn(why: string)
	local at = letInAt()
	check(at ~= nil and at < SCREEN_SECONDS, `let into the lobby, under the loading screen ({at} s)`)
	check(#missed == 1 and missed[1] == why, `told as {why} ({table.concat(missed, ", ")})`)
end

local function fail(player: any)
	(initFailed :: any)(player, { Name = "Failure" }, "")
end

-- ============================== The checks

play("It starts", {
	Teleport = function(player)
		clock.wait(6)
		player.Parent = nil
	end,
})
check(#sent == 1 and sent[1].At >= 2, "one teleport, once the client has settled")
check(stored[sent[1].Token] ~= nil and stored[sent[1].Token].IsTutorial, "its token says it is the tutorial")
check(#missed == 0 and letInAt() == nil, "and nothing after it")

play("A client that takes 70 s to load", {
	Teleport = function(player)
		player.Parent = nil
	end,
	ReadyAt = 70,
})
check(#sent == 1 and sent[1].At >= 72, "sent once it is ready and has settled, never before")
play("A client that never gets there", { Teleport = function() end, ReadyAt = math.huge })
check(#sent == 0, "never sent")

play("It neither starts nor fails", { Teleport = function() end })
check(#sent == 1, `never sent again while it stands ({#sent})`)
checkLetIn("NoAnswer")
check(profile.Tutorial.Arrivals == nil, "and it costs no try at the tutorial")

play("The call never comes back", {
	Teleport = function()
		coroutine.yield()
	end,
})
check(#sent == 1, "one teleport")
checkLetIn("NoAnswer")

play("The first fails after the call, the second starts", {
	Teleport = function(player, try)
		clock.wait(3)
		if try == 1 then
			fail(player)
		else
			player.Parent = nil
		end
	end,
})
check(#sent == 2 and sent[2].At - sent[1].At >= 5, "tried again, a moment later")
check(sent[1].ServerId == sent[2].ServerId and sent[1].Token == sent[2].Token, "to the same server")
check(#missed == 0, "and they are on their way")

play("Every call throws", {
	Teleport = function()
		error("refused")
	end,
})
check(#sent == 3, `three tries ({#sent})`)
checkLetIn("Failed")

play("Every one fails at the last moment", {
	Teleport = function(player)
		clock.wait(29)
		fail(player)
	end,
})
check(#sent == 2, `no try starts too late for the screen ({#sent})`)
checkLetIn("Failed")

play("The token is stored only after they were let in", {
	Teleport = function() end,
	Store = function()
		clock.wait(40)
	end,
})
check(#sent == 0, "they are not taken out of the lobby")
checkLetIn("NoAnswer")

play("Invited into a friend's match, and it takes them", {
	Teleport = function() end,
	Invited = function(player)
		player.Parent = nil
	end,
})
check(#steps == 1 and steps[1].Step == ESteps.Sent and #sent == 0, "their screen stays over the lobby until they go")
play("Invited, and the teleport fails", {
	Teleport = function() end,
	Invited = function(player)
		Service.Hold(player, false)
	end,
})
check(letInAt() == 10 and #sent == 0, "the lobby is theirs at once")
play("Invited, and the match takes nobody", {
	Teleport = function(player)
		player.Parent = nil
	end,
	Invited = Service.TurnAway,
})
check(#steps == 1 and #sent == 1, "on to the tutorial, the screen up all the way")

play("In it three times already", { Teleport = function() end, Arrivals = 3 })
check(#sent == 0 and missed[1] == "GaveUp", "not sent")
play("In it twice", {
	Teleport = function(player)
		player.Parent = nil
	end,
	Arrivals = 2,
})
check(#sent == 1, "sent")
play("Switched off", { Teleport = function() end, IsOff = true })
check(#sent == 0 and missed[1] == "SwitchedOff", "not sent")
play("A new profile in Studio", { Teleport = function() end, IsStudio = true })
check(#sent == 0 and #steps == 0, "not sent by itself")

print(`{problems} problems`)
process.exit(if problems > 0 then 1 else 0)
