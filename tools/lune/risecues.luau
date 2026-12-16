-- The climbs out of the sand (Client/Utils/riseCues) with no engine: the real module over a wave pouring in, its sounds
-- counted, each as long as its takes. `lune run tools/lune/risecues.luau "$PWD"` after changing it.
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local process = require("@lune/process")
local roblox = require("@lune/roblox")

local Vector3 = roblox.Vector3
local root = process.args[1] or "."
local DT = 1 / 60
-- The Mummy's takes.
local SECONDS = 2.05

local tier = 3
local now = 0
local rises: { any } = {}
-- What the sounds say their length is: 0 while their audio is on its way.
local length = SECONDS

local SoundsCore = {
	PlayWorldNamed = function(group: string, name: string, at: any)
		assert(group == "Horde.Rise", group)
		if name == "Zombie" then return false, nil end
		local sound =
			{ Name = name, At = now, Where = at, Volume = 1, IsPlaying = true, Left = SECONDS, TimeLength = length }
		function sound:Stop()
			self.IsPlaying = false
			self.Left = 0
			self.StoppedAt = now
		end
		function sound:Pause()
			self.IsPlaying = false
			self.IsPaused = true
		end
		function sound:Resume()
			assert(self.IsPaused, "resumed and never paused")
			self.IsPaused = false
			self.IsPlaying = true
		end
		table.insert(rises, sound)
		return true, sound
	end,
}
local modules: { [string]: any } = {}
local any
any = setmetatable({}, {
	__index = function(_, key)
		if modules[key] then return modules[key] end
		if key == "SoundsCore" then return SoundsCore end
		if key == "GraphicsQualityController" then return {
			Tier = function()
				return tier
			end,
		} end
		return any
	end,
})
local camera = { Focus = { Position = Vector3.zero } }

local function load()
	table.clear(rises)
	now = 0
	local bodyCues = luau.load(fs.readFile(`{root}/src/Game/Client/Utils/bodyCues.luau`), { debugName = "bodyCues" })()
	modules.bodyCues = bodyCues
	return luau.load(fs.readFile(`{root}/src/Game/Client/Utils/riseCues.luau`), {
		debugName = "riseCues",
		environment = {
			game = {
				GetService = function(_, name: string)
					return if name == "Workspace" then { CurrentCamera = camera } else any
				end,
			},
			script = any,
			require = function(module)
				return module
			end,
		},
	})()
end

-- A frame: the enemy clock and the sounds move on, unless held.
local function frame(cues, isHeld: boolean?)
	if not isHeld then
		now += DT
	end
	for _, rise in rises do
		if not rise.IsPlaying then continue end
		rise.Left -= DT
		if rise.Left <= 0 then rise.IsPlaying = false end
	end
	cues.Step(DT, if isHeld then 0 else DT)
end

local failures = 0
local function check(name: string, isRight: boolean, said: string)
	if not isRight then
		failures += 1
	end
	print(`{if isRight then "ok  " else "FAIL"} {name}: {said}`)
end

-- `seconds` of 20 bodies a second climbing out `far` studs off: the most climbs heard at once.
local function wave(cues, seconds: number, far: number): number
	local most = 0
	for index = 1, math.round((seconds + 4) / DT) do
		if index % 3 == 0 and now < seconds then cues.Start(index, "Mummy", Vector3.new(far, 0, 0), now) end
		local live = 0
		for _, rise in rises do
			if rise.IsPlaying then
				live += 1
			end
		end
		most = math.max(most, live)
		frame(cues)
	end

	return most
end

for level, voices in { 1, 2, 3 } do
	tier = level
	local most = wave(load(), 10, 50)
	check(`tier {level}, 20 a second`, most == voices, `{most} climbs at once, {#rises / 10} a second`)
end
local most = wave(load(), 10, 15)
check("a wave close by", most == 4, `{most} climbs at once`)
local nearest = math.huge
for index = 2, #rises do
	nearest = math.min(nearest, rises[index].At - rises[index - 1].At)
end
check("two starts", nearest >= 0.12 - 1e-6, `{math.round(nearest * 1000)} ms apart at the least`)
wave(load(), 5, 95)
check("far", #rises == 0, `{#rises} climbs heard at 95 studs`)

length = 0
most = wave(load(), 10, 50)
check("audio not here yet", most == 3, `{most} climbs at once`)
length = SECONDS

local cues = load()
cues.Start(1, "Zombie", Vector3.new(40, 0, 0), 0)
cues.Start(2, "Mummy", Vector3.new(40, 0, 0), 0)
check("a set with no climb", #rises == 1, `{#rises} heard, and it takes no turn`)

cues = load()
cues.Start(1, "Mummy", Vector3.new(40, 0, 0), 0)
for index = 1, 120 do
	if index == 30 then cues.Stop(1) end
	frame(cues)
end
check("killed in its climb", rises[1].StoppedAt < 0.65, `stopped at {rises[1].StoppedAt} s`)

-- Held half a second in for 2 s: the climb waits, none starts, and it ends as late as it was held.
cues = load()
cues.Start(1, "Mummy", Vector3.new(40, 0, 0), 0)
for _ = 1, 30 do
	frame(cues)
end
for _ = 1, 120 do
	frame(cues, true)
end
local left = rises[1].Left
cues.Start(2, "Mummy", Vector3.new(40, 0, 0), now)
local isWaiting = rises[1].IsPaused and #rises == 1
cues.Step(0, 0)
for _ = 1, 30 do
	frame(cues)
end
check(
	"held",
	isWaiting and left > 1.4 and rises[1].IsPlaying and rises[1].Left < left,
	`{left} s left all through the hold, {rises[1].Left} half a second after it`
)
-- bodyCues alone: a body's next sound takes the last one's place, and a voice started over for another body is no
-- longer the first's to fade.
load()
local bodyCues = modules.bodyCues
local cues = bodyCues.New()
local function voice()
	local _, sound = SoundsCore.PlayWorldNamed("Horde.Rise", "Mummy", Vector3.zero)
	return sound
end
local dig, sprint, shared = voice(), voice(), voice()
bodyCues.Start(cues, 1, dig)
bodyCues.Start(cues, 1, sprint)
for _ = 1, 12 do
	bodyCues.Step(cues, DT, DT)
end
check(
	"a charge's next part",
	not dig.IsPlaying and sprint.IsPlaying and cues.Count == 1,
	`the first let go, {cues.Count} live`
)
bodyCues.Start(cues, 2, shared)
bodyCues.Start(cues, 3, shared)
bodyCues.Stop(cues, 2)
for _ = 1, 12 do
	bodyCues.Step(cues, DT, DT)
end
check(
	"a voice taken back",
	shared.IsPlaying and shared.Volume == 1 and cues.Count == 2,
	`still whole, {cues.Count} live`
)
bodyCues.Stop(cues, 3)
bodyCues.Start(cues, 4, shared)
for _ = 1, 12 do
	bodyCues.Step(cues, DT, DT)
end
check("a fading voice started over", shared.IsPlaying and cues.Count == 2, `still whole, {cues.Count} live`)

process.exit(if failures > 0 then 1 else 0)
