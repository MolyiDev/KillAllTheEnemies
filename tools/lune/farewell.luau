-- Bravo's four in the lift-off, on the real PodService and PodController with the scenes themselves (Farewell), the pods and
-- the lens stood in for: who goes home with whom on which map, what the match is held for, what is taken from a player who
-- goes and from one who stays, and that the four are given back or gone. Run after changing either's extraction:
--   lune run tools/lune/farewell.luau "$PWD"
local fs = require("@lune/fs")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])

local checks, failed = 0, 0
local where = ""
local function check(isRight: any, what: string)
	checks += 1
	if isRight then return end
	failed += 1
	print(`FAILED: {where}: {what}`)
end

local clock = 100
H.Os = {
	clock = function()
		return clock
	end,
}
local deferred: { () -> () } = {}
H.Task = {
	defer = function(fn, ...)
		local args = table.pack(...)
		table.insert(deferred, function()
			fn(table.unpack(args, 1, args.n))
		end)
	end,
}

-- Whatever is asked of it is itself, and calling it gives itself: the parts of the client this is not about.
local silent: any
silent = setmetatable({}, {
	__index = function()
		return silent
	end,
	__newindex = function() end,
	__call = function()
		return silent
	end,
	__iter = function()
		return next, {}
	end,
	__len = function()
		return 0
	end,
	__unm = function()
		return 0
	end,
	__mul = function()
		return roblox.CFrame.new()
	end,
})

local NAME = "StarterPlayer/StarterPlayerScripts/Client/Controllers/PodController"
-- What it requires, all silent but what times the arrival.
local REAL = { "Timeline", "PodCore", "podClips", "RestCore", "Ignis", "Signal", "Translate", "TutorialCore" }
local file = fs.readFile(`{process.args[1]}/src/Game/Client/Controllers/PodController/init.luau`)
for asked in string.gmatch(file, "require%(([%w%.]+)%)") do
	local name = string.match(asked, "[%w_]+$") :: string
	if table.find(REAL, name) and name ~= "Translate" then continue end
	local path = string.gsub(asked, "%.", "/")
	path = string.gsub(path, "^script/Parent/Parent/", "StarterPlayer/StarterPlayerScripts/Client/")
	path = string.gsub(path, "^script/Parent/", "StarterPlayer/StarterPlayerScripts/Client/Controllers/")
	path = string.gsub(path, "^script/", NAME .. "/")
	H.Stub(path, silent)
end
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/UI/Translate", {
	Mark = function(text)
		return text
	end,
})
local function path(at: string): any
	return setmetatable({ __path = at }, {
		__index = function(_, key)
			return path(`{at}/{key}`)
		end,
	})
end
local localPlayer = path("Players/LocalPlayer")
rawset(localPlayer, "WaitForChild", function() end)
H.StubService("Players", { LocalPlayer = localPlayer })

local heard: { [string]: any } = {}
local network = setmetatable({}, {
	__index = function(_, name: string)
		return {
			On = function(fn)
				heard[name] = fn
			end,
			Fire = function() end,
		}
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Network", {
	Server = { Cutscenes = network, Rest = network },
	Client = { Rest = network },
})
local sources: { any } = {}
H.Stub("ReplicatedStorage/Packages/vide", {
	source = function(value)
		local read = function(...)
			if select("#", ...) > 0 then value = ... end
			return value
		end
		table.insert(sources, read)
		return read
	end,
	create = silent,
	mount = function() end,
})
local onSkipped: () -> ()
-- What the client's scene does, by name.
local said: { [string]: any } = {}
local function count(name: string): () -> ()
	return function()
		said[name] = (said[name] or 0) + 1
	end
end
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/CutsceneController", {
	Begin = function()
		said.Plate = true
	end,
	End = function()
		said.Plate = false
	end,
	OnSkipped = {
		Connect = function(_, fn)
			onSkipped = fn
		end,
	},
})
local lens: any = nil
H.Stub("Players/LocalPlayer/PlayerScripts/GlobalClient/Controllers/CameraController", {
	Script = function(step)
		lens = step
	end,
	SetMouseFreed = function() end,
	ReturnPose = function()
		return nil, 70
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/frameLabel", function(_, fn)
	return fn
end)
-- A pod is only when it was last stepped at, and whether it was stood down and shut.
local pods: { any } = {}
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/dropPodShow", {
	Tune = { LIFT_DELAY = 0.4 },
	New = function(at, landsAt)
		local pod = { At = at, Frame = at, LandsAt = landsAt, IsShown = true, IsStood = false, Clock = 0 }
		table.insert(pods, pod)
		return pod
	end,
	Step = function(pod, at)
		pod.Clock = at
	end,
	Stand = function(pod)
		pod.IsStood = true
	end,
	Open = function() end,
	Shut = function() end,
	Lift = function() end,
	Timer = function() end,
	Destroy = function() end,
	FallAt = function()
		return roblox.Vector3.zero
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/MatchController", {
	Round = 5,
	IsPreparing = false,
	Scores = {},
	FriendGems = 0,
	OnChanged = silent,
	OnMatchStarted = silent,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/TimeCore", { GameClock = 300, TimeScale = 0 })
H.Stub(NAME .. "/Shots", {
	Extraction = function()
		return roblox.Vector3.new(0, 5, 20), roblox.Vector3.zero, 50
	end,
})
H.Stub(NAME .. "/Riders", {
	Build = function() end,
	Destroy = function() end,
	KeepHidden = function() end,
})
local canShow = true
local function newShow(isHome: boolean, lead: number)
	return function(players)
		said.Players = players
		said.IsHome = isHome
		return {
			IsHome = isHome,
			Riders = {},
			Lead = lead,
			Pods = { L1 = { At = roblox.CFrame.new(0, 22, 0), Frame = roblox.CFrame.new(), Rig = {} } },
		}
	end
end
H.Stub(NAME .. "/Farewell", {
	CanShow = function()
		return canShow
	end,
	Home = newShow(true, 0.5),
	SeeOff = newShow(false, 1.6),
	Step = function(_, elapsed)
		said.Elapsed = elapsed
	end,
	Lens = function()
		return roblox.CFrame.new(0, 7, 0), 50
	end,
	LetPodsGo = function(show)
		count("LetGo")()
		return { show.Pods.L1 }
	end,
	End = count("Ended"),
})
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/MissionsController", {
	State = {},
	OnDone = { Connect = function() end },
	IsUndone = function()
		return false
	end,
	ClearBravo = count("Cleared"),
	StandBravo = count("Stood"),
	SetBravoHidden = function(isHidden)
		said.Hidden = isHidden
	end,
	BravoBody = function() end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/UI/UiFade", {
	SetHidden = function(isHidden)
		said.Faded = isHidden
	end,
})
H.Stub("Players/LocalPlayer/PlayerScripts/GlobalClient/Controllers/BodyPoseController", {
	RunThroughHold = function() end,
})
H.StubService("Workspace", {
	CurrentCamera = { ViewportSize = roblox.Vector2.new(1920, 1080), CFrame = roblox.CFrame.new(), FieldOfView = 70 },
})
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/cameraPath", {
	From = function()
		return { Eye = roblox.Vector3.new(0, 5, 20), Look = roblox.Vector3.zero, Fov = 60 }
	end,
	Step = function() end,
})
H.Env.Instance = {
	new = function()
		return { Destroy = function() end }
	end,
}
local black: any = nil
H.Rewrite[NAME] = function(source: string): string
	local out, made = string.gsub(source, "local black = source%(0%)", "local black = source(0); BLACK(black)", 1)
	assert(made == 1, "its black is made another way")
	return out
end
H.Env.BLACK = function(read)
	black = read
end
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local Timeline = H.require(NAME .. "/Timeline")
local PodController = H.require(NAME)
PodController.OnStart()

local function flush()
	while deferred[1] do
		table.remove(deferred, 1)()
	end
end
local function run(seconds: number, each: (() -> ())?)
	for _ = 1, math.round(seconds * 60) do
		clock += 1 / 60
		H.step(1 / 60)
		if lens then lens(1 / 60) end
		flush()
		if each then each() end
	end
end
localPlayer = rawset(localPlayer, "DisplayName", "own")
local mate = { DisplayName = "mate" }
local AT = { At = roblox.Vector3.zero, Yaw = 0 }
local function extract(players, bravoPods, isSeenOff: boolean)
	table.clear(said)
	table.clear(pods)
	black(0)
	local at = table.create(#players, AT)
	heard.Extraction(players, at, bravoPods, isSeenOff)
	flush()
end

-- ============================== What the client does with it
PodController.EndHold()
local FOUR = { AT, AT, AT, AT }

for _, case in { "none of Bravo's", "nothing to show them with" } do
	where = `a lift-off with {case}`
	canShow = case == "none of Bravo's"
	extract({ mate, localPlayer }, if canShow then {} else FOUR, false)
	check(said.Players == nil, "it went to Bravo's scenes")
	check(#pods == 2 and lens ~= nil and said.Faded, "it is not today's own")
	run(PodCore.EXTRACTION_SECONDS + 0.05)
	check(lens == nil and black() == 1, "it does not end in the black under the panel")
end
canShow = true

where = "everybody going home with the four"
extract({ mate, localPlayer }, FOUR, false)
check(said.IsHome and said.Players[1] == localPlayer and #said.Players == 2, "this player is not in the first seat")
check(#pods == 0 and lens ~= nil and said.Faded and said.Plate, "it has not taken the screen")
run(PodCore.HOME_LEAD_SECONDS - 0.05, function()
	check(black() == 1, "it is seen being made")
end)
run(1.2)
check(black() == 0, "its black never lifts")
run(PodCore.HOME_SECONDS - 1.5)
check(lens ~= nil, "it ends early")
run(0.6)
check(lens == nil and said.Ended == 1 and said.Cleared == 1, "it is not cleared away, and the four with it")
check(black() == 1, "the panel has no black under it")

where = "seen off, going"
extract({ localPlayer }, {}, true)
check(said.IsHome == false and lens ~= nil and said.Faded, "it has not taken the screen")
run(PodCore.EXTRACTION_SECONDS + 0.05)
check(said.Ended == 1 and said.Stood == 4 and said.Hidden == false and not said.LetGo, "the four are not given back")
check(black() == 1, "the panel has no black under it")

for _, skipAt in { math.huge, 2 } do
	where = if skipAt < math.huge then "seen off, staying, skipped" else "seen off, staying"
	extract({ mate }, {}, true)
	local ended = nil
	local since = 0
	run(PodCore.EXTRACTION_SECONDS + 0.05, function()
		since += 1 / 60
		check(lens == nil and black() == 0 and said.Faded == nil, "something of theirs is taken")
		if since >= skipAt and not ended then
			ended = since
			onSkipped()
		end
		if not ended or since < skipAt + PodCore.SKIP_FADE_SECONDS + 0.05 then return end
		check(said.Ended == 1, "the skip is not heard")
	end)
	check(
		said.Ended == 1 and said.Stood == 4 and said.LetGo == 1 and said.Hidden == false,
		"the four are not given back"
	)
	check(not said.Plate, "the skip plate stays")
	run(1)
	check(pods[1] == nil, "a pod of its own")
end

-- ============================== What the server makes of it
local SERVER = "ServerScriptService/Server/Services/PodService"
local here: { any } = {}
H.StubService("Players", {
	GetPlayers = function()
		return here
	end,
})
local mapName: string?, isRoofed = "FossilDig", false
local told: any = nil
local held = 0
local onEnded: () -> ()
local source = fs.readFile(`{process.args[1]}/src/Game/Server/Services/PodService/init.luau`)
for asked in string.gmatch(source, "require%(([%w%.]+)%)") do
	local name = string.match(asked, "[%w_]+$") :: string
	if table.find(REAL, name) or name == "TimeCore" then continue end
	local at = string.gsub(asked, "%.", "/")
	at = string.gsub(at, "^script/Parent/Parent/", "ServerScriptService/Server/")
	at = string.gsub(at, "^script/Parent/", "ServerScriptService/Server/Services/")
	at = string.gsub(at, "^script/", SERVER .. "/")
	H.Stub(at, silent)
end
H.Stub("ServerScriptService/GlobalServer/Network", {
	Server = {
		Cutscenes = {
			Extraction = {
				FireAll = function(players, at, bravoAt, isSeenOff)
					told = { Players = players, Pods = at, Bravo = bravoAt, IsSeenOff = isSeenOff }
				end,
			},
		},
		Rest = silent,
	},
})
H.Stub("ServerScriptService/Server/Services/CutsceneService", {
	Play = function(seconds)
		held = seconds
	end,
	OnEnded = {
		Connect = function(_, fn)
			onEnded = fn
		end,
	},
})
H.Stub("ServerScriptService/Server/Utils/arenaMap", {
	Placed = function()
		return mapName
	end,
	IsRoofed = function()
		return isRoofed
	end,
})
H.Stub(SERVER .. "/Spots", {
	KeptBeside = function()
		return roblox.CFrame.new(-161, 22, -65)
	end,
})
local PodService = H.require(SERVER)
local ends: { any } = {}
local isCleared = false
local bravo = {
	Stand = function(who, at, yaw)
		ends[who] = { At = at, Yaw = yaw }
	end,
	Clear = function()
		isCleared = true
	end,
}
local a, b = { Character = nil }, { Character = nil }
local function lift(all, going, four, map: string?, hasRoof: boolean)
	here, mapName, isRoofed, told, isCleared = all, map, hasRoof, nil, false
	table.clear(ends)
	PodService.Extract(going, four)
	onEnded()
end

where = "all going, the four out, on the dig"
lift({ a, b }, { a, b }, bravo, "FossilDig", false)
check(#told.Pods == 2 and #told.Bravo == 4 and not told.IsSeenOff and isCleared, "they do not go home with the squad")
check(held == PodCore.HOME_LEAD_SECONDS + PodCore.HOME_SECONDS, "the match is not held for it")
local seats = { table.unpack(told.Pods) }
for _, pod in told.Bravo do
	table.insert(seats, pod)
end
for i, one in seats do
	for k = i + 1, #seats do
		check((one.At - seats[k].At).Magnitude > 2 * PodCore.RADIUS, "two pods stand in each other")
	end
end
for _, case in
	{
		{ "all going, with none of the four", { a, b }, { a, b }, nil, "FossilDig", false },
		{ "all going, the four out, on another map", { a }, { a }, bravo, "Oasis", false },
		{ "one going, with none of the four", { a, b }, { a }, nil, "FossilDig", false },
		{ "one going, under a roof", { a, b }, { a }, bravo, "SpiderCave", true },
	} :: { { any } }
do
	where = case[1]
	lift(case[2], case[3], case[4], case[5], case[6])
	check(#told.Bravo == 0 and not told.IsSeenOff and not isCleared and #ends == 0, "it is not today's lift-off")
	check(held == PodCore.EXTRACTION_SECONDS, "it is held for another's length")
end
where = "one going, the four out"
lift({ a, b }, { a }, bravo, "FossilDig", false)
check(told.IsSeenOff and #told.Bravo == 0 and not isCleared and #ends == 4, "they do not see them off")
check(held == PodCore.EXTRACTION_SECONDS, "it is held for another's length")
for who, one in ends do
	local off = roblox.Vector3.new(one.At.x + 161, 0, one.At.z + 65).Magnitude
	check(off > 12 and off < 19 and math.abs(one.At.y - 22) < 1e-3, `{who} is left {off} studs from the pod`)
end

print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
