-- The hand over of a mission's opening to the pods, on the real PodController (its scene, clocks and black) with the pods,
-- the riders and the lens stood in for: the black held from the opening's last frame never lifts before the arrival's
-- last beat, the fall is never seen, and the arrival ends inside what the server holds the match for. An ordinary
-- arrival still plays whole. Run after changing PodController's arrival or PodService.Arrive:
--   lune run tools/lune/storyscenes_landing.luau "$PWD"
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
local REAL = { "Timeline", "PodCore", "podClips", "RestCore", "Ignis", "Signal", "Translate" }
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
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/CutsceneController", {
	Begin = function() end,
	End = function() end,
	OnSkipped = {
		Connect = function(_, fn)
			onSkipped = fn
		end,
	},
})
-- What the run is to this client, and what listens to it.
local onChanged: { () -> () } = {}
local match: any = setmetatable({
	HasNoArrival = false,
	OnChanged = {
		Connect = function(_, fn)
			table.insert(onChanged, fn)
		end,
	},
}, {
	__index = function()
		return silent
	end,
})
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Controllers/MatchController", match)
local lens: any = nil
H.Stub("Players/LocalPlayer/PlayerScripts/GlobalClient/Controllers/CameraController", {
	Script = function(step)
		lens = step
	end,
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
-- A copy in each seat, counted until it is let go of.
local copies = 0
H.Stub(
	NAME .. "/Riders",
	setmetatable({
		Build = function(player, body)
			copies += 1
			return { Player = player, Body = body, Seat = roblox.CFrame.new() }
		end,
		Destroy = function()
			copies -= 1
		end,
	}, {
		__index = function()
			return silent
		end,
	})
)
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
	local out, count = string.gsub(source, "local black = source%(0%)", "local black = source(0); BLACK(black)", 1)
	assert(count == 1, "its black is made another way")
	return out
end
H.Env.BLACK = function(read)
	black = read
end
local PodCore = H.require("ReplicatedStorage/Shared/Core/PodCore")
local Timeline = H.require(NAME .. "/Timeline")
local PodController = H.require(NAME)
PodController.OnStart()
where = "the run's word before the client is up"
check(black() == 1, "no black under the loading screen")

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
local player = { DisplayName = "player" }
local function arrive()
	table.clear(pods)
	heard.Arrival({ player, player }, { { At = roblox.Vector3.zero, Yaw = 0 }, { At = roblox.Vector3.zero, Yaw = 0 } })
	flush()
end

for _, wait in { 0, 0.05, 0.4 } do
	where = `after an opening, the word {wait} s late`
	PodController.HoldBlack()
	check(black() == 1, "no black held")
	run(wait, function()
		check(black() == 1, "the black lifts before the pods' word")
	end)
	arrive()
	onSkipped()
	local seen = 0
	local began = clock
	run(PodCore.ARRIVAL_AFTER_SKIP_SECONDS + 0.05, function()
		if not PodController.IsPlaying() or black() >= 1 then return end
		seen += 1
		for _, pod in pods do
			check(pod.IsStood, `the fall is seen {math.round((clock - began) * 100) / 100} s in, black {black()}`)
			check(pod.Clock >= Timeline.ARRIVAL.SKIP_TO, "a pod is still coming down")
		end
	end)
	check(seen > 60, `the last beat is seen for {seen} frames`)
	check(not PodController.IsPlaying(), "the arrival outlasts the server's hold")
	run(2)
	check(black() == 0, "the black never lifts")
end

where = "an arrival of its own"
arrive()
local fell = 0
run(PodCore.ARRIVAL_SECONDS + 0.05, function()
	if black() < 1 and pods[1].Clock < Timeline.ARRIVAL.LAST_LAND then
		fell += 1
	end
end)
check(fell > 60 and not pods[1].IsStood, "its fall is not seen")
check(not PodController.IsPlaying(), "it outlasts the server's hold")

where = "one leaves as the pods land"
local body = { FindFirstChild = function() end }
local stays = { DisplayName = "stays", Character = body }
local leaves = { DisplayName = "leaves", Character = body }
copies = 0
heard.Arrival({ stays, leaves }, { { At = roblox.Vector3.zero, Yaw = 0 }, { At = roblox.Vector3.zero, Yaw = 0 } })
flush()
check(copies == 2, `{copies} copies for two`)
run(1)
PodController.OnPlayerDisconnected(leaves)
check(copies == 1, `{copies} copies with one of two gone`)
run(PodCore.ARRIVAL_SECONDS + 3)
check(copies == 0, `{copies} copies left behind`)

-- The run began without this player: their own view, with no arrival waited for.
where = "taking over a body"
PodController.HoldBlack()
check(black() == 1, "no black held")
match.HasNoArrival = true
for _, listener in onChanged do
	listener()
end
run(2)
check(black() == 0, "the black never lifts")

print(`{checks} checks, {failed} failed`)
process.exit(if failed > 0 then 1 else 0)
