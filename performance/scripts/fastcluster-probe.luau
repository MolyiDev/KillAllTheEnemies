-- FastCluster rebuild probe (2026-12-07, VFX.md 76): counts FastCluster::updateGeometry in Studio's own MicroProfiler
-- through LibMP, frame by frame. Paste into the Studio MCP's execute_luau on the playtest's Client.
--
-- How it must be run (each one cost a wrong reading first):
-- - A client execute_luau that yields at all loses its answer ("Target is not reachable"): the bench runs in a
--   task.spawn, prints lines tagged PROBE, and is read back with calls that never wait (the reader at the bottom).
-- - The Studio window must be in front: hidden or behind another, Studio prepares one frame in four and runs no
--   SceneUpdater::UpdatePrepare, so nothing is rebuilt and nothing can be measured. Edit mode draws no world either.
-- - Window the capture as below (the last frames + 12 the profiler kept, counted from minId): a window that ends at
--   the profiler's own last frames loses most writes and read 3 of 12 where the truth was 12 of 12.
-- - Take worn pieces off first (folder.Parent = nil, back after) or anything else glowing in a Humanoid's model,
--   or its rebuilds every frame drown the write under test. A clean scene reads 0.
-- - Raise the profiler's memory first (`SetMemTargetMB`, 300): in the Game place, a fight logs so many timers a frame
--   that the default buffer kept 2 of 240 frames, and every window read 0 rebuilds with the window in front and
--   focused; at 1500 it hoarded frames until the place ran at 7 fps (2026-12-07). Switch the profiler off between
--   windows, and check what was kept: `session:GetFrameIdMin()` must be at or under `minId`. Reading a capture stalls
--   Studio, server included: a server script driving the test counts Heartbeats, never seconds.
-- - Run a control before trusting a 0: a glow write on a mesh with an emissive mask (`EmissiveMaskContent`) in a fresh
--   Model holding a Humanoid reads about 12 of 12. With the profiler capturing a fight the place runs slow, so trust
--   counts and ratios, not its milliseconds; a server script driving a test counts Heartbeats, and builds any jecs
--   query it loops again each time (an uncached one is spent after one loop).
-- - ror, ree and rur do not emulate FastCluster rebuilds.

local RunService = game:GetService("RunService")

local PERIOD = 10

-- Frames (counted from the capture's first) a FastCluster was rebuilt in, and the ms spent, over `frames` frames with
-- `onFrame(f)` called on each.
local function capture(frames: number, onFrame: ((f: number) -> ())?): ({ number }, number)
	local LibMP = (require :: any)("@rbx/LibMP")
	local control = LibMP.Control
	control:SetMemTargetMB(300)
	control:EnableProfiler(true)
	control:EnableCapture(true)
	control:SetFrameLimit(frames + 16)
	for f = 1, frames + 12 do
		RunService.RenderStepped:Wait()
		if onFrame then onFrame(f) end
	end
	control:CaptureToSlotSync(1)
	local session = LibMP.Session.OpenFromSlot(1)
	local tick = session:FetchGlobalDesc().TickToMsCpu
	local maxId = session:GetFrameIdMax() - 1
	local minId = maxId - (frames + 12) + 1
	local names, hits, ms = {}, {}, 0
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	iterator:RewindTo(math.max(minId, session:GetFrameIdMin()), maxId)
	while iterator:Step() do
		if state:IsExit() and not state:ThreadStackIsUnderflowed() and not state:ThreadStackWasOverflowed() then
			local entered = iterator:GetCurrentThreadStackElement(state:ThreadStackDepth())
			local id = state:TimerId()
			local name = names[id]
			if name == nil then
				local desc = session:FetchTimerDesc(id)
				name = if desc then desc.TimerName else ""
				names[id] = name
			end
			if name == "FastCluster::updateGeometry" and entered then
				table.insert(hits, state:FrameId() - minId + 1)
				ms += (state:Timestamp() - entered:EnterTimestamp()) * tick
			end
		end
	end
	iterator:Dispose()
	session:Dispose()
	control:EnableCapture(false)
	control:EnableProfiler(false)
	table.sort(hits)
	return hits, ms
end

-- One write every PERIOD frames, 12 of them: a write that rebuilds shows a rebuild a fixed few frames after each.
-- `write(isOn)` makes the write under test (e.g. surface.EmissiveTint = if isOn then RED else WHITE).
local function probe(tag: string, write: (isOn: boolean) -> ())
	local isOn = false
	local hits, ms = capture(120, function(f: number)
		if f % PERIOD ~= 0 or f > 120 then return end
		isOn = not isOn
		write(isOn)
	end)
	print(("PROBE %-40s 12 writes | %d rebuilds, %.2f ms | at %s"):format(tag, #hits, ms, table.concat(hits, ",")))
end

task.spawn(function()
	local ok, err = pcall(function()
		-- Build the case here, then: probe("my case", function(isOn) ... end)
		print("PROBE quiet: " .. #(capture(60)) .. " rebuilds in 60 frames")
	end)
	print("PROBE DONE " .. tostring(ok) .. " " .. tostring(err))
end)

--[[ The reader, in its own execute_luau call (never waits):
local lines = {}
for _, entry in game:GetService("LogService"):GetLogHistory() do
	if entry.message:find("^PROBE") then table.insert(lines, entry.message) end
end
return table.concat(lines, "\n")
]]
