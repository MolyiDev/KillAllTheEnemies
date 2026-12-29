-- UI/Breath and UI/Kept against the vide the game runs: a shut screen's piece built a slice a frame comes out as built whole,
-- whatever happens to it half way.   lune run tools/lune/breath.luau
local fs = require("@lune/fs")
local luau = require("@lune/luau")
local root = "Packages/_Index/centau_vide@0.4.1/vide/src/"
local loaded: { [string]: any } = {}
local clock = 0
local connections: { [any]: boolean } = {}

local mock = {}
function mock.typeof(value: any): string
	return type(value)
end
local function module(name: string): any
	if loaded[name] == nil then
		local text = fs.readFile(root .. name .. ".luau")
		local chunk = luau.load(luau.compile(text, { optimizationLevel = 2 }), {
			debugName = name,
			environment = {
				require = function(path: string): any
					if string.find(path, "test/mock", 1, true) then return mock end
					return module((string.gsub(path, "^%./", "")))
				end,
			},
		})
		loaded[name] = chunk()
	end
	return loaded[name]
end
-- In a place the package IS its src folder: vide.graph, never vide.src.graph.
assert(
	string.find(fs.readFile("Packages/_Index/centau_vide@0.4.1/vide/default.project.json"), '"$path": "src"', 1, true)
)
local graph, flags = module("graph"), module("flags")
flags.strict = false
local vide = {
	source = module("source"),
	effect = module("effect"),
	untrack = module("untrack"),
	show = module("show"),
	switch = module("switch"),
	cleanup = module("cleanup"),
	root = module("root"),
	batch = module("batch"),
	derive = module("derive"),
}
vide.mount = function(build)
	return vide.root(build)
end

local signal = {}
function signal.Connect(_, callback)
	local connection = {}
	connections[connection] = callback
	function connection.Disconnect()
		connections[connection] = nil
	end
	return connection
end
local steppers: { [any]: boolean } = {}
local lift: any = nil
local gate = { IsLifted = false }
function gate.OnLifted(callback)
	lift = callback
end
local ui = {
	Now = function()
		return clock
	end,
	Wake = function(stepper)
		steppers[stepper] = true
	end,
}
local game = {
	GetService = function(_, name: string): any
		if name == "RunService" then return { PreRender = signal } end
		return {
			Packages = {
				vide = "vide",
				_Index = { ["centau_vide@0.4.1"] = { vide = { flags = "flags", graph = "graph" } } },
			},
		}
	end,
}
local given: any = {
	vide = vide,
	flags = flags,
	graph = graph,
	LoadingGate = gate,
	UiClock = ui,
	frameLabel = function(_, callback)
		return callback
	end,
}
local function ours(name: string): any
	local text = fs.readFile(`src/Global/Client/UI/{name}.luau`)
	local names = { LoadingGate = "LoadingGate", UiClock = "UiClock", Breath = "Breath" }
	return luau.load(luau.compile(text, { optimizationLevel = 2 }), {
		debugName = name,
		environment = {
			game = game,
			script = {
				Parent = setmetatable({ Parent = { Utils = { frameLabel = "frameLabel" } } }, { __index = names }),
			},
			require = function(key)
				return given[key]
			end,
			os = {
				clock = function()
					return clock
				end,
			},
			task = task,
			typeof = typeof,
		},
	})()
end
given.Breath = ours("Breath")
local Breath = given.Breath
local Kept = ours("Kept")

local checks, failed = 0, 0
local function check(isTrue: boolean, words: string)
	checks += 1
	if isTrue then return end
	failed += 1
	print("FAILED", words)
end

local function frame()
	clock += 0.016
	local now = table.clone(connections)
	for connection, callback in now :: any do
		if connections[connection] then callback() end
	end
	for stepper in table.clone(steppers) :: any do
		if not stepper(clock) then steppers[stepper] = nil end
	end
end

local steps = 0
-- One part of a build: 2 ms of work.
local function work(): number
	Breath.Point()
	clock += 0.002
	steps += 1
	return steps
end
local function isClean(words: string)
	check(graph.scopes.n == 0, `{words}: no scope left open ({graph.scopes.n})`)
	check(graph.q.n == 0 or not Breath.IsWaiting(), `{words}: the queue`)
end

gate.IsLifted = true
lift()

-- A piece built in turn: spread over frames, whole at the end, its effects alive, its own sources free to change.
local function newPiece(count: number, tick: any, log: { any }, inner: any?)
	return function()
		for index = 1, count do
			work()
			vide.effect(function()
				log[index] = tick()
			end)
			if inner and index == math.ceil(count / 2) then inner() end
		end
		vide.cleanup(function()
			log.IsGone = true
		end)
		return "content"
	end
end

do
	local tick, log = vide.source(1), {}
	local output, longest, last
	local isOpen = vide.source(false)
	vide.root(function()
		output = Kept.Later(newPiece(40, tick, log), isOpen)
	end)
	local frames, spread = 0, 0
	while output() ~= "content" and frames < 400 do
		last = clock
		frame()
		local took = clock - last - 0.016
		longest = math.max(longest or 0, took)
		if took > 0 then
			spread += 1
		end
		frames += 1
		-- What the finished half reads changes while the rest waits.
		tick(frames)
		if Breath.IsWaiting() then check(log[1] == frames, "an effect of the half built is alive") end
	end
	check(output() == "content", "a piece is built in the end")
	check(spread > 8, `it is spread over frames ({spread})`)
	check(longest < 0.009, `no frame holds more than a slice ({longest})`)
	tick(-5)
	for index = 1, 40 do
		check(log[index] == -5, `effect {index} hears its source`)
	end
	isClean("after a whole piece")
end

-- Waits until a build is half way.
local function halfWay()
	for _ = 1, 400 do
		frame()
		if Breath.IsWaiting() then
			frame()
			return
		end
	end
	check(false, "a build is caught half way")
end

-- Opened half way: there at once.
do
	local tick, log = vide.source(1), {}
	local isOpen = vide.source(false)
	local output
	vide.root(function()
		output = Kept.Later(newPiece(40, tick, log), isOpen)
	end)
	halfWay()
	check(output() == nil, "half built is not on show")
	isOpen(true)
	Kept.Hold(true)
	check(output() == "content" and #log == 40, "opened half way: whole at once")
	isClean("opened half way")
	Kept.Hold(false)
end

-- The same inside a batch, with the screen's other effects waiting behind it.
do
	local tick, log, seen = vide.source(1), {}, {}
	local isOpen = vide.source(false)
	local output
	vide.root(function()
		output = Kept.Later(newPiece(40, tick, log), isOpen)
		for index = 1, 6 do
			vide.effect(function()
				seen[index] = (seen[index] or 0) + 1
				if isOpen() and index == 3 then Kept.Hold(true) end
			end)
		end
	end)
	halfWay()
	vide.batch(function()
		tick(2)
		isOpen(true)
	end)
	check(output() == "content", "opened in a batch: whole at once")
	for index = 1, 6 do
		check(seen[index] == 2, `effect {index} beside it ran once more, not {seen[index]}`)
	end
	check(log[40] == 2 and log[1] == 2, "what the batch wrote is heard by both halves")
	isClean("opened in a batch")
	Kept.Hold(false)
end

-- Its page destroyed half way, from an effect: nothing left alive.
do
	local tick, log = vide.source(1), {}
	local isThere = vide.source(true)
	local kept = vide.source(false)
	vide.root(function()
		vide.show(isThere, function()
			return Kept.Later(newPiece(40, tick, log), kept)
		end)
	end)
	halfWay()
	isThere(false)
	check(log.IsGone == true, "destroyed half way: cleaned up")
	check(not Breath.IsWaiting(), "destroyed half way: nothing waits")
	local was = log[1]
	tick(99)
	check(log[1] == was, "destroyed half way: its effects are dead")
	isClean("destroyed half way")
end

-- Kept.Show ahead: its version changes half way, and again, then it opens.
do
	local version, isDrawn, built = vide.source("a"), vide.source(false), {}
	local output
	vide.root(function()
		output = Kept.Show(isDrawn, function()
			local mine = version()
			for _ = 1, 30 do
				work()
			end
			table.insert(built, mine)
			vide.cleanup(function()
				table.insert(built, "-" .. mine)
			end)
			return { mine }
		end, version, true)
	end)
	halfWay()
	version("b")
	for _ = 1, 200 do
		frame()
	end
	check(output()[1] == "b", `another version half way: built for it while shut ({table.concat(built, " ")})`)
	version("c")
	halfWay()
	isDrawn(true)
	check(output()[1] == "c", `and for the last as it opens half way ({table.concat(built, " ")})`)
	check(built[#built] == "-b" or built[#built] == "c", `only the last is alive ({table.concat(built, " ")})`)
	isClean("another version")
end

-- A part of it on show for a source of its own is never waited in: that source may run it again.
for round = 1, 20 do
	local isOn, isPaused, probe, alive = vide.source(true), false, vide.source(0), 0
	local log, output = {}, nil
	vide.root(function()
		output = Kept.Later(
			newPiece(20, vide.source(1), log, function()
				vide.show(isOn, function()
					for _ = 1, 10 + round do
						work()
					end
					vide.effect(function()
						if probe() > 0 then
							alive += 1
						end
					end)
					return "inner"
				end)
			end),
			vide.source(false)
		)
	end)
	for _ = 1, 400 do
		frame()
		if output() then break end
		if Breath.IsWaiting() then
			isPaused = true
			isOn(false)
			isOn(true)
		end
	end
	probe(1)
	check(isPaused and output() == "content", "a piece with a part of its own source is built")
	check(alive == 1, `and that part is there once, not {alive} times`)
	isClean("a part of its own source")
end

-- A page's parts, each on a turn of its own (Kept.Part), destroyed with the page as one is half built.
for round = 1, 20 do
	local tick, isThere, logs = vide.source(1), vide.source(true), { {}, {}, {} }
	vide.root(function()
		vide.show(isThere, function()
			return Kept.Later(function()
				for _, log in logs do
					Kept.Part(newPiece(20, tick, log))
				end
				return "page"
			end, vide.source(false))
		end)
	end)
	halfWay()
	for _ = 1, round % 5 do
		frame()
	end
	isThere(false)
	check(not Breath.IsWaiting(), "a page's part destroyed half way: nothing waits")
	for _ = 1, 60 do
		frame()
	end
	tick(-7)
	for index, log in logs do
		check(table.find(log, -7) == nil, `part {index} of a page destroyed half way is dead`)
	end
	isClean("a page's parts")
end

-- A whole screen mounted, one that raises an error half way, and the next one after it.
do
	local mounted = false
	Kept.Mount(function()
		for _ = 1, 30 do
			work()
		end
		mounted = true
	end, nil :: any, vide.source(false))
	Kept.Mount(function()
		for _ = 1, 30 do
			work()
		end
		error("broken")
	end, nil :: any, vide.source(false))
	local after = false
	Kept.Mount(function()
		for _ = 1, 30 do
			work()
		end
		after = true
	end, nil :: any, vide.source(false))
	local errors = 0
	for _ = 1, 600 do
		if not pcall(frame) then
			errors += 1
		end
		if after then break end
	end
	check(mounted, "a whole screen is mounted")
	check(errors == 1, `an error half way is told once ({errors})`)
	check(after, "and the next is still built")
	isClean("after an error")
end

-- Many at once, opened, changed and destroyed at random: each comes out whole or gone.
local random = math.random
math.randomseed(7)
for round = 1, 300 do
	local tick, screens = vide.source(0), {}
	for index = 1, 6 do
		local log, isOpen, isThere = {}, vide.source(false), vide.source(true)
		local count, output = random(3, 30), nil
		local stop = vide.root(function()
			vide.show(isThere, function()
				output = Kept.Later(newPiece(count, tick, log), isOpen)
				return "page"
			end)
		end)
		screens[index] = {
			Log = log,
			IsOpen = isOpen,
			IsThere = isThere,
			Count = count,
			Out = function()
				return output()
			end,
			Stop = stop,
		}
	end
	for step = 1, 60 do
		local one, pick = screens[random(6)], random(12)
		if pick == 1 then
			one.IsOpen(true)
			Kept.Hold(true)
			check(not one.IsThere() or one.Out() == "content", `round {round}: opened is whole`)
			Kept.Hold(false)
		elseif pick == 2 then
			one.IsThere(false)
		elseif pick <= 5 then
			vide.batch(function()
				tick(round * 1000 + step)
			end)
		end
		frame()
	end
	for _ = 1, 400 do
		frame()
	end
	tick(-round)
	for index, one in screens do
		if one.IsThere() then
			local isWhole = one.Out() == "content"
			for place = 1, one.Count do
				isWhole = isWhole and one.Log[place] == -round
			end
			check(isWhole, `round {round}: screen {index} is whole and hears its source`)
		else
			check(one.Log[1] ~= -round, `round {round}: screen {index} is gone`)
		end
		one.Stop()
	end
	isClean(`round {round}`)
end

print(`{checks} checks, {failed} failed`)
if failed > 0 then require("@lune/process").exit(1) end
