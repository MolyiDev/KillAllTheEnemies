-- Runs the benchmark's cases one after another and reports each. Every case prints one `[bench]` line of JSON (a phone's
-- output reaches `adb logcat`, where tools/bench reads it) and, in Studio, its whole reading is kept under
-- ReplicatedStorage.BenchResults. When tools/bench has put a profiler there (ReplicatedStorage.BenchProfiler, a
-- BindableFunction), each phase and its hitches are snapped with the MicroProfiler as well.
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local ScriptContext = game:GetService("ScriptContext")
local Stats = game:GetService("Stats")
local GraphicsQualityController =
	require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GraphicsQualityController)
local Meter = require(script.Parent.Meter)
local Types = require(script.Parent.Types)
local plainWords = require(ReplicatedStorage.GlobalShared.Utils.plainWords)

local Runner = {}

local Tune = table.freeze({
	-- Between a case's set-up and its first phase, and after its tidying.
	SETTLE_SECONDS = 0.6,
	REST_SECONDS = 0.5,
	-- A frame this long in a phase is snapped (the profiler's own, when it is there), at most so many a phase.
	HITCH_MS = 24,
	HITCH_SNAPS = 1,
	-- One this long is called out as it happens, once a phase: tools/bench then keeps the profiler's recording of the
	-- phase (`--catch`).
	FREEZE_MS = 200,
	-- The profiler has a frame a few after it ended.
	SNAP_AFTER_FRAMES = 4,
	SNAP_FRAMES = 5,
	-- Roblox on Android cuts a printed line at about 1,000 bytes: a longer one goes out in pieces, each but the last
	-- marked `+`, which tools/bench joins.
	PIECE = 700,
	NOTHING_SECONDS = 4,
	-- The base case comes again after so many others.
	BASE_EVERY = 14,
	-- The different script errors a case's result carries, each cut to so many letters.
	FAULTS = 5,
	FAULT_LETTERS = 160,
})

Runner.IsRunning = false
local isStopping = false
-- The client's script errors since the case began, how many times each: a thing that broke draws nothing, and its case
-- would pass for a light one.
local faults: { [string]: number } = {}

local function say(kind: string, what: any)
	local line = HttpService:JSONEncode(what)
	local from = 1
	while #line - from + 1 > Tune.PIECE do
		local to = from + Tune.PIECE - 1
		-- Never between the bytes of one letter, nor after a space (a log may trim it).
		while to > from do
			local after = string.byte(line, to + 1)
			if not ((after >= 0x80 and after < 0xC0) or string.byte(line, to) == 0x20) then break end
			to -= 1
		end
		print(`[bench] {kind}+ {string.sub(line, from, to)}`)
		from = to + 1
	end
	print(`[bench] {kind} {string.sub(line, from)}`)
end

local function profilerOf(): BindableFunction?
	return ReplicatedStorage:FindFirstChild("BenchProfiler") :: BindableFunction?
end

-- The profiler's answer, nil with none or when it failed.
local function askProfiler(what: string, name: string?): any
	local profiler = profilerOf()
	if not profiler then return nil end
	local isOk, answer = pcall(profiler.Invoke, profiler, what, name)
	if not isOk then warn(`[bench] profiler: {answer}`) end
	return if isOk then answer else nil
end

local function rest(frames: number)
	for _ = 1, frames do
		RunService.RenderStepped:Wait()
	end
end

local function runPhase(phase: Types.TPhase): Types.TReading?
	local hasEnded = phase.Until
	if hasEnded and hasEnded(0) then return nil end
	local snaps = 0
	local framesToSnap = 0
	local hasFrozen = false
	Meter.OnFrame = function(ms: number)
		if ms >= Tune.FREEZE_MS and not hasFrozen then
			hasFrozen = true
			say("FREEZE", { Phase = phase.Name, Ms = math.round(ms) })
		end
		if ms < Tune.HITCH_MS or snaps >= Tune.HITCH_SNAPS then return end
		snaps += 1
		framesToSnap = Tune.SNAP_AFTER_FRAMES
	end

	-- tools/bench takes a phone's profiler dump on this word.
	say("PHASE", { Phase = phase.Name, Seconds = phase.Seconds })
	Meter.Start()
	local from = os.clock()
	if phase.Run then phase.Run() end
	repeat
		RunService.RenderStepped:Wait()
		local elapsed = os.clock() - from
		if phase.Each then phase.Each(elapsed) end
		if framesToSnap > 0 then
			framesToSnap -= 1
			if framesToSnap == 0 then
				askProfiler("Snap", `{phase.Name} hitch`)
				Meter.Skip()
			end
		end
	until elapsed >= phase.Seconds or isStopping or (hasEnded ~= nil and hasEnded(elapsed))
	local reading = Meter.Stop(phase.Name)
	Meter.OnFrame = nil
	-- A snap's own frames are over before the next phase is timed: its first frame is often its worst.
	if askProfiler("Snap", phase.Name) ~= nil then rest(Tune.SNAP_FRAMES) end

	return reading
end

local function rounded(value: any): any
	if type(value) == "number" then return math.round(value * 100) / 100 end
	if type(value) ~= "table" then return value end
	local copy = {}
	for key, inner in value do
		copy[key] = rounded(inner)
	end
	return copy
end

local function runCase(case: Types.TCase, pass: number): any
	local record: any = { Case = case.Name, Pass = pass, IsBase = case.IsBase, Phases = {} }
	table.clear(faults)
	local isOk, err = pcall(function()
		local why = if case.Before then case.Before() else nil
		if why then
			record.Skipped = why
			return
		end
		task.wait(Tune.SETTLE_SECONDS)
		if askProfiler("Begin") ~= nil then rest(Tune.SNAP_FRAMES) end
		for _, phase in case.Phases do
			if isStopping then break end
			local reading = runPhase(phase)
			if reading then table.insert(record.Phases, reading) end
			if case.IsUp then record.WasOpen = record.WasOpen or case.IsUp() end
		end
		if case.Note then record.Note = case.Note() end
	end)
	Meter.OnFrame = nil
	if not isOk then record.Error = tostring(err) end

	local isTidy, tidyErr = pcall(function()
		if case.After then case.After() end
	end)
	if not isTidy then record.Error = `{record.Error or ""} After: {tidyErr}` end
	local profiles = askProfiler("Read")
	for _, reading in record.Phases do
		if not profiles then break end
		reading.Profile = profiles[reading.Phase]
		reading.Hitch = profiles[`{reading.Phase} hitch`]
	end
	task.wait(Tune.REST_SECONDS)
	if next(faults) then record.Faults = table.clone(faults) end

	return rounded(record)
end

-- The line a phone's log takes: no profile, and only the heaviest labels.
local function brief(record: any): any
	local short = table.clone(record)
	short.Phases = table.create(#record.Phases)
	for index, reading in record.Phases do
		local copy = table.clone(reading)
		copy.Profile, copy.Hitch = nil, nil
		short.Phases[index] = copy
	end
	return short
end

local function keep(index: number, record: any)
	if not RunService:IsStudio() then return end
	local folder = ReplicatedStorage:FindFirstChild("BenchResults")
	if not folder then return end
	local value = Instance.new("StringValue")
	value.Name = tostring(index)
	value.Value = HttpService:JSONEncode(record)
	value.Parent = folder
end

-- Whether `name` holds one of `filter`'s words (parted by commas) and none of its words that start with `-`. A word that
-- starts with `>` is where to begin (wantedOf), no word of its own; `ofmap` is every case that differs by the map.
local function isWanted(case: Types.TCase, filter: string): boolean
	local plain = plainWords(case.Name, "/")
	local isAsked, isAny = false, false
	for _, word in string.split(plainWords(filter, "/,>%-"), ",") do
		if string.sub(word, 1, 1) == "-" then
			local left = string.sub(word, 2)
			if left ~= "" and string.find(plain, left, 1, true) then return false end
		elseif string.sub(word, 1, 1) == ">" then
			continue
		elseif word ~= "" then
			isAny = true
			local isIt = if word == "ofmap" then case.IsOfMap == true else string.find(plain, word, 1, true) ~= nil
			if isIt then isAsked = true end
		end
	end
	return isAsked or not isAny
end

-- The cases `filter` wants, in order, from the first that holds its `>` word on: a bench the phone cut short goes on
-- from there. The word found in none: nothing, as a word that names no case.
local function wantedOf(cases: { Types.TCase }, filter: string): { Types.TCase }
	local from = string.match(plainWords(filter, "/,>%-"), ">([^,]+)")
	local hasBegun = from == nil
	local wanted = {}
	for _, case in cases do
		if from and string.find(plainWords(case.Name, "/"), from, 1, true) then hasBegun = true end
		if hasBegun and isWanted(case, filter) then table.insert(wanted, case) end
	end

	return wanted
end

type TTurn = { Case: Types.TCase, Pass: number }

-- Every run of every case in order, the base one again after each BASE_EVERY cases and at the end of a bench that long.
local function turnsOf(cases: { Types.TCase }, base: Types.TCase?): { TTurn }
	local turns: { TTurn } = {}
	local basePass = 0
	for index, case in cases do
		for pass = 1, case.Times or 1 do
			table.insert(turns, { Case = case, Pass = pass })
		end
		if case == base then basePass = case.Times or 1 end
		if not base or #cases < Tune.BASE_EVERY or (index % Tune.BASE_EVERY ~= 0 and index ~= #cases) then continue end
		basePass += 1
		table.insert(turns, { Case = base, Pass = basePass })
	end

	return turns
end

local function makeLabel(): (TextLabel, ScreenGui)
	local gui = Instance.new("ScreenGui")
	gui.Name = "Bench"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 1000
	local label = Instance.new("TextLabel")
	label.AnchorPoint = Vector2.new(0.5, 1)
	label.Position = UDim2.fromScale(0.5, 1)
	label.Size = UDim2.fromOffset(520, 20)
	label.BackgroundColor3 = Color3.new()
	label.BackgroundTransparency = 0.4
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextSize = 14
	label.Font = Enum.Font.Code
	label.Parent = gui
	gui.Parent = Players.LocalPlayer.PlayerGui
	return label, gui
end

function Runner.Stop()
	isStopping = true
end

-- Runs every one of `cases` that `filter` wants, on `mapName` where the place has maps. `finish` puts the player back as
-- they were.
function Runner.Run(cases: { Types.TCase }, filter: string, finish: () -> (), mapName: string?)
	if Runner.IsRunning then return end
	Runner.IsRunning = true
	isStopping = false
	local wanted = wantedOf(cases, filter)
	local base: Types.TCase? = nil
	for _, case in cases do
		if case.IsBase then base = case end
	end
	local turns = turnsOf(wanted, base)
	if RunService:IsStudio() then
		local old = ReplicatedStorage:FindFirstChild("BenchResults")
		if old then old:Destroy() end
		local folder = Instance.new("Folder")
		folder.Name = "BenchResults"
		folder.Parent = ReplicatedStorage
	end

	local viewport = workspace.CurrentCamera.ViewportSize
	say("START", {
		PlaceId = game.PlaceId,
		PlaceVersion = game.PlaceVersion,
		Map = mapName,
		Cases = #turns,
		MemoryMb = Stats:GetTotalMemoryUsageMb(),
		Filter = filter,
		Tier = GraphicsQualityController.Tier(),
		Scale = GraphicsQualityController.Scale(),
		Viewport = { viewport.X, viewport.Y },
	})
	local label, gui = makeLabel()
	-- Told on the screen: on a phone a bench of nothing looks like one that ran.
	if #wanted == 0 then
		local names = {}
		for _, case in cases do
			table.insert(names, case.Name)
		end
		warn("[bench] nothing is called that; there are:", table.concat(names, " "))
		label.Text = `BENCH: NOTHING IS CALLED "{filter}"`
		task.wait(Tune.NOTHING_SECONDS)
	end
	local listening = ScriptContext.Error:Connect(function(message: string)
		local short = string.sub(message, 1, Tune.FAULT_LETTERS)
		local known = 0
		for _ in faults do
			known += 1
		end
		if faults[short] or known < Tune.FAULTS then faults[short] = (faults[short] or 0) + 1 end
	end)
	local count = 0
	for index, turn in turns do
		if isStopping then break end
		label.Text = `BENCH {index}/{#turns}  {turn.Case.Name}`
		say("CASE", { Case = turn.Case.Name, Pass = turn.Pass })
		local record = runCase(turn.Case, turn.Pass)
		count += 1
		keep(count, record)
		say("RESULT", brief(record))
	end

	listening:Disconnect()
	pcall(finish)
	gui:Destroy()
	Runner.IsRunning = false
	say("DONE", { Results = count, IsStopped = isStopping })
end

return Runner
