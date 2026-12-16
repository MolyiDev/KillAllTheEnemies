-- The black market queen's clips as Lair runs them, with no engine: `lune run tools/lune/lair.luau "$PWD"`. The real
-- Lair.luau on stand-in tracks, cocoons and body, at 60 frames a second, through a body caught, hovering, sales, a
-- restock, a hitch and both ways out. It fails when two clips of hers play at once, the body is played another clip than
-- hers, a picked cocoon is not held out, a show is cut into by a hover, or she is left holding a line nobody is on.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local root = process.args[1] or "."
local FOLDER = `{root}/src/Lobby/Client/Controllers/BlackMarketController`
local LENGTHS = {}
local clipsJson = `{root}/Assets/models/Bosses/Spider/anim/held_clips.json`
for name, clip in require("@lune/serde").decode("json", fs.readFile(clipsJson)) do
	if clip.hers then LENGTHS[name] = clip.length end
end

local clock = 100
local lair
local log = {}
local failures = 0
local function check(ok, what)
	if ok then return end
	failures += 1
	print(string.format("FAIL at %.2f: %s", clock, what))
end

local Timing = luau.load(fs.readFile(`{FOLDER}/Timing.luau`))()
local noop = function() end
local tracks = {}
local function newTrack(name)
	local track = { Name = name, Length = LENGTHS[name], TimePosition = 0, IsPlaying = false, Speed = 1 }
	function track:Play()
		self.IsPlaying, self.TimePosition, self.Speed = true, 0, 1
		table.insert(log, { At = clock, Name = name })
	end
	function track:Stop()
		self.IsPlaying = false
	end
	function track:AdjustSpeed(speed)
		self.Speed = speed
	end
	tracks[name] = track
	return track
end

local blend = { Watched = nil }
function blend:Start() end
function blend:Run() end
function blend:Cancel() end
function blend:PlayOneShot(track)
	track:Play()
	self.Watched = track
end

local function instance(fields)
	fields.IsA = function(_, class)
		return class == fields.ClassName or (class == "Animation" and fields.ClassName == "Animation")
	end
	fields.FindFirstChild = function(self, name)
		return self[name]
	end
	fields.Destroy = noop
	return fields
end
local clips = {}
for name in LENGTHS do
	table.insert(clips, instance({ ClassName = "Animation", Name = name }))
end
local set = instance({ ClassName = "Folder" })
set.GetChildren = function()
	return clips
end
local animator = {}
function animator:LoadAnimation(clip)
	return newTrack(clip.Name)
end
local template = instance({ ClassName = "Model", PrimaryPart = {} })
template.Clone = function()
	return template
end
template.GetExtentsSize = function()
	return roblox.Vector3.new(24, 16, 22)
end
template.GetDescendants = function()
	return {}
end
template.PrimaryPart.FindFirstChild = noop
template.FindFirstChildWhichIsA = function()
	return {
		FindFirstChildWhichIsA = function()
			return animator
		end,
	}
end

local Cocoon = {}
function Cocoon.New(_, index)
	return {
		Index = index,
		IsGone = false,
		IsPicked = false,
		IsReached = false,
		Shell = { Position = roblox.Vector3.zero },
		SwingSpeed = { Magnitude = 0 },
		Flash = 0,
		Reel = 0,
	}
end
function Cocoon.Fill(cocoon, gun, owned, gone)
	cocoon.GunData, cocoon.IsOwned, cocoon.IsGone, cocoon.HaulAt = gun, owned, gone or gun == nil, nil
end
-- The real one takes its new weapon (and lets go of a past sale's haul) as it comes down: at once here.
function Cocoon.Swap(cocoon, gun)
	cocoon.GunData, cocoon.IsGone, cocoon.HaulAt = gun, gun == nil, nil
end
function Cocoon.Haul(cocoon, now)
	cocoon.HaulAt = now
end
function Cocoon.Cut(cocoon)
	cocoon.IsGone = true
end
Cocoon.Shove, Cocoon.Pulse, Cocoon.Sound, Cocoon.Step, Cocoon.Burst = noop, noop, noop, noop, noop
function Cocoon.Grade()
	return 1
end

-- The held body: what it was last played, and whether it was let go into its Hold.
local bodyClip
local Body = {}
function Body.Play(_, name)
	bodyClip = if name == "Hold" then nil else name
end
function Body.Settle()
	bodyClip = nil
end
Body.Place, Body.KeepTime, Body.Hands = noop, noop, noop

local cocoonsAt = table.create(6, roblox.CFrame.new())
local modules = {
	LairCore = {
		QUEEN = roblox.CFrame.new(),
		COCOONS = cocoonsAt,
		At = function()
			return roblox.Vector3.zero
		end,
	},
	Body = Body,
	inertialBlend = {
		new = function()
			return blend
		end,
		JointsOf = noop,
	},
	spiderFx = { Snap = noop, StepUnlessDriven = noop },
	TData = {},
	Cocoon = Cocoon,
	Timing = Timing,
}
local function path(name)
	return setmetatable({ __name = name }, {
		__index = function(_, key)
			return path(key)
		end,
	})
end
local replicated = path("ReplicatedStorage")
rawset(replicated, "FindFirstChild", function(_, name)
	if name == "Models" then return true end
	return instance({ ClassName = "Folder", Enemies = instance({ ClassName = "Folder", SpiderMarketHeld = set }) })
end)
rawset(
	replicated,
	"Models",
	instance({ ClassName = "Folder", Enemies = instance({ ClassName = "Folder", SpiderQueenMarket = template }) })
)
rawset(
	replicated,
	"Animations",
	instance({ ClassName = "Folder", Enemies = instance({ ClassName = "Folder", SpiderMarketHeld = set }) })
)
local services = {
	Players = path("Players"),
	ReplicatedStorage = replicated,
	Workspace = { CurrentCamera = { CFrame = roblox.CFrame.new() } },
}
local Lair = luau.load(fs.readFile(`{FOLDER}/Lair.luau`), {
	debugName = "Lair",
	environment = {
		game = {
			GetService = function(_, name)
				return services[name]
			end,
		},
		script = { Parent = path("BlackMarketController") },
		require = function(module)
			return modules[module.__name]
		end,
		os = {
			clock = function()
				return clock
			end,
		},
		Instance = {
			new = function(class)
				return instance({ ClassName = class })
			end,
		},
		CFrame = roblox.CFrame,
		Vector3 = roblox.Vector3,
		Vector2 = roblox.Vector2,
		Enum = { AnimationPriority = { Idle = 0, Action = 1 } },
		NumberRange = {
			new = function(low, high)
				return { Min = low, Max = high }
			end,
		},
	},
})()

lair = Lair.New()
local guns = { {}, {}, {}, {}, {}, {} }
local owned = table.create(6, false)
local function step(dt)
	clock += dt
	for _, track in tracks do
		if track.IsPlaying then
			track.TimePosition += dt * track.Speed
		end
	end
	local watched = blend.Watched
	if watched and watched.IsPlaying and watched.TimePosition + dt * 1.5 >= watched.Length then watched:Stop() end
	Lair.Step(lair, true, clock)
	local playing = {}
	for name, track in tracks do
		if name ~= "Hold" and track.IsPlaying then table.insert(playing, name) end
	end
	check(#playing <= 1, `two clips at once: {table.concat(playing, ", ")}`)
	if lair.Held and playing[1] then
		check(bodyClip == playing[1], `she plays {playing[1]}, the body {bodyClip or "Hold"}`)
	end
	return playing[1]
end
local function run(seconds)
	local shown
	for _ = 1, math.round(seconds * 60) do
		shown = step(1 / 60)
	end
	return shown
end

Lair.SetStock(lair, guns, owned, false, clock)
Lair.SetDrawn(lair, true)
run(3)
Lair.Catch(lair, { Tracks = {} } :: any, 0, clock)
Lair.Pick(lair, 2)
check(run(2.5) == "Snatch", "a hover cut into the catch")
check(run(0.8) == "Offer2", "caught, the hovered cocoon is not held out")
Lair.Pick(lair, 0)
check(run(0.5) == nil, "let go of, she still holds its line")
Lair.Pick(lair, 2)
check(run(0.2) == "Offer2", "picked, cocoon 2 is not held out")
check(run(12) == "Offer2", "held for 12 s, cocoon 2 was let go")
Lair.Pick(lair, 0)
check(run(0.2) == nil, "let go of, she still holds its line")
-- A hand run across the six, a twentieth of a second on each: only where it stops is held out.
local before = #log
for index = 1, 6 do
	Lair.Pick(lair, index)
	run(0.05)
end
check(run(0.2) == "Offer6", "the last of six hovered is not held out")
check(#log - before == 1, `{#log - before} clips for one hand passing over six`)
step(1)
run(0.1)
step(3)
check(run(0.2) == "Offer6", "a 3 s hitch lost the offer")

local function sell(index)
	Lair.Pick(lair, index)
	run(0.6)
	Lair.Sell(lair, index, clock)
	check(Lair.IsBusy(lair, clock), "a sale is nothing to wait for")
	check(run(0.5) == `Sale{index}`, `sold, cocoon {index} is not hauled`)
	local next = index % 6 + 1
	Lair.Pick(lair, next)
	check(run(Timing.SOLD - 0.7) == `Sale{index}`, `a hover cut into the sale of {index}`)
	check(run(0.5) == `Offer{next}`, "after the sale the hovered one is not held out")
	Lair.Pick(lair, 0)
	run(0.3)
end
sell(2)
sell(4)

Lair.SetStock(lair, { {}, {}, {}, {}, {}, {} }, owned, true, clock)
check(run(2) == "Restock", "a restock does not play")
run(3)
Lair.Stir(lair, 5, clock)
check(run(0.5) == "Offer5", "a sale elsewhere does not take its cocoon")
check(lair.Cocoons[5].IsReached, "its cocoon is not pulled out")
run(1)
check(not lair.Cocoons[5].IsReached and not tracks.Offer5.IsPlaying, "a sale elsewhere is never let go")
before = #log
run(60)
check(#log == before, "left alone, she plays something with nobody asking")

-- A stock of four hangs in the middle four cocoons, and each slot reaches its own.
Lair.SetStock(lair, { {}, {}, {}, {} }, { false, false, false, false }, true, clock)
run(5)
check(lair.Guns[1] == nil and lair.Guns[6] == nil, "a stock of four hangs in an end cocoon")
check(lair.Guns[2] ~= nil and lair.Guns[5] ~= nil, "a stock of four is not in the middle four")
Lair.Pick(lair, 1)
check(run(0.6) == "Offer2", "the first of four does not hold out cocoon 2")
Lair.Pick(lair, 0)
run(0.6)
Lair.Sell(lair, 4, clock)
check(run(0.5) == "Sale5", "the last of four is not sold from cocoon 5")
run(Timing.SALE)
Lair.SetStock(lair, { {}, {}, {}, {}, {}, {} }, owned, true, clock)
run(5)

-- Each way out runs from its From at its Speed.
local function outSeconds(timing)
	return (timing.Seconds - timing.From) / timing.Speed
end
Lair.Send(lair, false, clock)
check(run(outSeconds(Timing.FLING) - 0.2) == "Fling", "nobody is thrown out")
check(not Lair.IsBusy(lair, clock + 0.25), "thrown out, she is busy past the end of the throw")
Lair.LetGo(lair)
run(1)
-- Called in from the weapons screen: caught already flying.
Lair.Catch(lair, { Tracks = {} } :: any, Timing.CALLED_FROM, clock)
check(run(Timing.GRAB - Timing.CALLED_FROM) == "Snatch", "a body called in is not caught")
check(math.abs(tracks.Snatch.TimePosition - Timing.GRAB) < 0.05, "a body called in is caught off her clip's time")
run(4)
Lair.Send(lair, true, clock)
check(run(outSeconds(Timing.SLIDE) - 0.2) == "Slide", "nobody slides out")
print(if failures == 0 then "lair: PASS" else `lair: {failures} FAILED`)
process.exit(if failures == 0 then 0 else 1)
