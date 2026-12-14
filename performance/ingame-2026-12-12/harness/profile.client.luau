-- In-game MicroProfiler capture (2026-12-12): Studio's own profiler through LibMP, summed per timer and thread over
-- FRAMES frames, printed as PROF lines and read back with LogService (a client execute_luau that yields loses its
-- answer, so the capture runs in a task.spawn). run.py pastes it with FRAMES and TAG filled in.
-- Self time = a timer's inclusive time less its children's on the same thread. The profiler's own cost inflates every
-- millisecond (performance/17): compare captures taken the same way, and trust ratios.
local RunService = game:GetService("RunService")

local FRAMES = __FRAMES__
local TAG = "__TAG__"

-- Every line goes to `out`, kept whole in a StringValue (ReplicatedStorage.PerfResult<TAG>, this client's only): the log
-- history keeps a few hundred lines.
local out = {}
local function emit(line: string)
	table.insert(out, line)
end

task.spawn(function()
	local ok, err = pcall(function()
		local LibMP = (require :: any)("@rbx/LibMP")
		local control = LibMP.Control
		control:SetMemTargetMB(300)
		control:EnableProfiler(true)
		control:EnableCapture(true)
		control:SetFrameLimit(FRAMES + 16)
		for _ = 1, FRAMES + 12 do
			RunService.RenderStepped:Wait()
		end
		control:CaptureToSlotSync(1)
		control:EnableCapture(false)
		control:EnableProfiler(false)

		local session = LibMP.Session.OpenFromSlot(1)
		local tick = session:FetchGlobalDesc().TickToMsCpu
		local maxId = session:GetFrameIdMax() - 1
		local minId = math.max(session:GetFrameIdMin() + 1, maxId - FRAMES + 1)
		local frames = maxId - minId + 1

		local frameMs = {}
		for f = minId, maxId do
			local desc = session:FetchFrameDesc(f)
			table.insert(frameMs, (desc.TickEndCpu - desc.TickStartCpu) * tick)
		end

		local threadNames = {}
		local function threadOf(id: number): string
			local name = threadNames[id]
			if name then return name end
			local okDesc, desc = pcall(function()
				return session:FetchThreadDesc(id)
			end)
			name = if okDesc and desc then tostring(desc.ThreadName or desc.Name or id) else tostring(id)
			threadNames[id] = name
			return name
		end

		local timerNames = {}
		local function nameOf(id: number): string
			local name = timerNames[id]
			if name then return name end
			local desc = session:FetchTimerDesc(id)
			name = if desc then desc.TimerName else ("timer" .. id)
			timerNames[id] = name
			return name
		end

		-- key "thread|timer" -> { self, incl, count }
		local stats = {}
		-- "parent > child" on the main thread, for the roots asked: incl ms
		local ROOTS = { __ROOTS__ }
		local isRoot = {}
		for _, name in ROOTS do
			isRoot[name] = true
		end
		local edges = {}
		local childSums = {}
		local iterator = session:CreateLogIterator()
		iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
		local state = iterator:GetState()
		iterator:RewindTo(minId, maxId)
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
			local incl = (state:Timestamp() - entered:EnterTimestamp()) * tick
			local children = sums[depth] or 0
			sums[depth] = 0
			if depth > 0 then sums[depth - 1] = (sums[depth - 1] or 0) + incl end
			local timerName = nameOf(state:TimerId())
			local key = threadOf(threadId) .. "|" .. timerName
			if depth > 0 and next(ROOTS) then
				local parent = iterator:GetCurrentThreadStackElement(depth - 1)
				if parent then
					local parentName = nameOf(parent:EnterTimerId())
					if isRoot[parentName] then
						local edge = threadOf(threadId) .. "|" .. parentName .. " > " .. timerName
						edges[edge] = (edges[edge] or 0) + incl
					end
				end
			end
			local entry = stats[key]
			if not entry then
				entry = { 0, 0, 0 }
				stats[key] = entry
			end
			entry[1] += incl - children
			entry[2] += incl
			entry[3] += 1
		end
		iterator:Dispose()
		session:Dispose()

		table.sort(frameMs)
		local sum = 0
		for _, ms in frameMs do
			sum += ms
		end
		local summary = (
			("PROF %s frames %d mean %.2f median %.2f p90 %.2f p99 %.2f max %.2f"):format(
				TAG,
				frames,
				sum / frames,
				frameMs[math.floor(frames / 2) + 1],
				frameMs[math.floor(frames * 0.9) + 1],
				frameMs[math.min(frames, math.floor(frames * 0.99) + 1)],
				frameMs[frames]
			)
		)
		print(summary)
		emit(summary)

		local list = {}
		for key, entry in stats do
			if key:find("|Sleep", 1, true) or key:find("Idle", 1, true) or key:find("Wait", 1, true) then continue end
			table.insert(list, { key, entry[1] / frames, entry[2] / frames, entry[3] / frames })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		for index = 1, math.min(__TOP__, #list) do
			local row = list[index]
			emit(("PROF %s self %.3f incl %.3f n %.1f %s"):format(TAG, row[2], row[3], row[4], row[1]))
		end
		-- By inclusive time: the scopes that hold the self time above.
		table.sort(list, function(a, b)
			return a[3] > b[3]
		end)
		for index = 1, math.min(__TOP__, #list) do
			local row = list[index]
			emit(("PROF %s incl %.3f self %.3f n %.1f %s"):format(TAG, row[3], row[2], row[4], row[1]))
		end
		local edgeList = {}
		for edge, ms in edges do
			table.insert(edgeList, { edge, ms / frames })
		end
		table.sort(edgeList, function(a, b)
			return a[2] > b[2]
		end)
		for index = 1, math.min(__TOP__, #edgeList) do
			emit(("PROF %s edge %.3f %s"):format(TAG, edgeList[index][2], edgeList[index][1]))
		end
	end)
	local value = Instance.new("StringValue")
	value.Name = "PerfResult" .. TAG
	value.Value = table.concat(out, "\n")
	value.Parent = game:GetService("ReplicatedStorage")
	print("PROF " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
