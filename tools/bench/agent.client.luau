-- The benchmark's MicroProfiler, pasted into a Studio playtest's client by bench.py (LibMP loads only for the Studio
-- MCP's execute_luau). It answers ReplicatedStorage.BenchProfiler (GlobalClient/Bench/Runner): "Begin" a case, "Snap" the
-- last frames under a name, "Read" every snap summed per timer. Snaps are parsed only at "Read", so no phase holds it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local LibMP = (require :: any)("@rbx/LibMP")

local TOP = 30
local MAX_FRAMES = 240
local STITCH_MS = 3000
-- Read whole, a snap takes seconds: the last frames stand for it, and the longest is read besides.
local READ_FRAMES = 60
local control = LibMP.Control

local old = ReplicatedStorage:FindFirstChild("BenchProfiler")
if old then old:Destroy() end

control:SetMemTargetMB(300)
control:SetFrameLimit(MAX_FRAMES)
control:EnableProfiler(true)
control:EnableCapture(false)

local snaps = {}

local function isIdle(name: string): boolean
	return name:find("Sleep", 1, true) ~= nil
		or name:find("Idle", 1, true) ~= nil
		or name:find("Wait", 1, true) ~= nil
		or name == "Present"
		-- Studio's own and its plugins'.
		or name:find("WsClient", 1, true) ~= nil
		or name:find("ParticleEditor", 1, true) ~= nil
		or name:find("Script_Plugin", 1, true) ~= nil
end

-- A snap's timers: self and inclusive ms a frame and calls a frame, per thread; and the longest frame's own.
local function summed(snap)
	local session = LibMP.Session.OpenFromBuffer(snap)
	local tick = session:FetchGlobalDesc().TickToMsCpu
	local first, last = session:GetFrameIdMin() + 1, session:GetFrameIdMax() - 1
	-- A pause in the capture (between two cases) reads as one long frame: only what came after the last one counts.
	for f = first, last do
		local desc = session:FetchFrameDesc(f)
		if (desc.TickEndCpu - desc.TickStartCpu) * tick > STITCH_MS then first = math.min(f + 1, last) end
	end
	local worst, worstMs, totalMs = first, 0, 0
	for f = first, last do
		local desc = session:FetchFrameDesc(f)
		local ms = (desc.TickEndCpu - desc.TickStartCpu) * tick
		totalMs += ms
		if ms > worstMs then
			worst, worstMs = f, ms
		end
	end

	local meanMs = totalMs / math.max(last - first + 1, 1)
	first = math.max(first, last - READ_FRAMES + 1)
	local frames = last - first + 1

	local threadNames, timerNames = {}, {}
	local function threadOf(id: number): string
		local name = threadNames[id]
		if name then return name end
		local ok, desc = pcall(session.FetchThreadDesc, session, id)
		name = if ok and desc then tostring(desc.ThreadName or desc.Name or id) else tostring(id)
		threadNames[id] = name
		return name
	end
	local function timerOf(id: number): string
		local name = timerNames[id]
		if name then return name end
		local desc = session:FetchTimerDesc(id)
		name = if desc then desc.TimerName else `timer{id}`
		timerNames[id] = name
		return name
	end

	local stats, worstStats = {}, {}
	local function note(into, key, self, incl)
		local entry = into[key]
		if not entry then
			entry = { 0, 0, 0 }
			into[key] = entry
		end
		entry[1] += self
		entry[2] += incl
		entry[3] += 1
	end
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	local function read(from: number, to: number, isWorst: boolean)
		local childSums = {}
		iterator:RewindTo(from, to)
		while iterator:Step() do
			if not state:IsExit() or state:ThreadStackIsUnderflowed() or state:ThreadStackWasOverflowed() then
				continue
			end
			local depth = state:ThreadStackDepth()
			local entered = iterator:GetCurrentThreadStackElement(depth)
			if not entered then continue end
			local threadId = state:ThreadId()
			local sums = childSums[threadId]
			if not sums then
				sums = {}
				childSums[threadId] = sums
			end
			-- From the frame's start at most: a scope a frame was entered in and left in another is not all this frame's.
			local incl = (state:Timestamp() - entered:EnterTimestampFrameLocal()) * tick
			local self = incl - (sums[depth] or 0)
			sums[depth] = 0
			if depth > 0 then sums[depth - 1] = (sums[depth - 1] or 0) + incl end
			local key = threadOf(threadId) .. "|" .. timerOf(state:TimerId())
			note(if isWorst then worstStats else stats, key, self, incl)
		end
	end
	read(first, last, false)
	read(worst, worst, true)
	iterator:Dispose()
	session:Dispose()

	local function top(from, by: number, over: number)
		local list = {}
		for key, entry in from do
			if isIdle(string.match(key, "|(.*)$") or key) then continue end
			table.insert(list, { key, entry[1] / over, entry[2] / over, entry[3] / over })
		end
		table.sort(list, function(a, b)
			return a[by] > b[by]
		end)
		return table.move(list, 1, math.min(TOP, #list), 1, {})
	end

	return {
		Frames = frames,
		MeanMs = meanMs,
		WorstMs = worstMs,
		Self = top(stats, 2, frames),
		Incl = top(stats, 3, frames),
		Worst = top(worstStats, 2, 1),
		WorstIncl = top(worstStats, 3, 1),
	}
end

local profiler = Instance.new("BindableFunction")
profiler.Name = "BenchProfiler"
profiler.OnInvoke = function(what: string, name: string?)
	if what == "Begin" then
		table.clear(snaps)
		control:EnableCapture(true)
	elseif what == "Snap" then
		control:EnableCapture(false)
		snaps[name :: string] = control:CaptureToBufferSync()
		control:EnableCapture(true)
	elseif what == "Read" then
		control:EnableCapture(false)
		local read = {}
		for key, snap in snaps do
			local ok, answer = pcall(summed, snap)
			read[key] = if ok then answer else { Error = tostring(answer) }
			task.wait()
		end
		table.clear(snaps)
		return read
	end
	return true
end
profiler.Parent = ReplicatedStorage

return "ready"
