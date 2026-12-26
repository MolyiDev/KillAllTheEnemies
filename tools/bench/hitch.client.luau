-- Every long frame's own timers, as it happens (hitch.py pastes it into a playtest's client): the profiler keeps only the
-- last KEEP frames, and is read out LATE_FRAMES after one of them ran past OVER_MS. bench.py's snaps are the end of a phase,
-- so what a scene's first frame cost is never in them. Answers ReplicatedStorage.HitchProbe: "Begin", "Read".
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LibMP = (require :: any)("@rbx/LibMP")

local OVER_MS = 11
local KEEP = 34
-- The profiler has a frame this many frames after it was drawn.
local LATE_FRAMES = 25
-- The read out holds a few frames itself: they are not hitches of the game's.
local BLIND_FRAMES = 4
local TOP = 44
-- The longest of a step's frames read out.
local MOST_FRAMES = 14
local control = LibMP.Control

local old = ReplicatedStorage:FindFirstChild("HitchProbe")
if old then old:Destroy() end
control:SetMemTargetMB(100)
control:SetFrameLimit(KEEP)
control:EnableProfiler(true)
control:EnableCapture(true)

local snaps = {}
local begunAt, last = os.clock(), os.clock()
local blind, after, long, longAt = 0, 0, 0, 0
local isOn = false

-- What came into the world in the frames up to a long one, by where it stands and what it is.
local FRESH_SECONDS = 0.12
local fresh: { { Clock: number, What: string } } = {}
local freshStep = workspace.DescendantAdded:Connect(function(item)
	if not isOn then return end
	local top: Instance = item
	while top.Parent and top.Parent ~= workspace do
		top = top.Parent :: Instance
	end
	table.insert(fresh, { Clock = os.clock(), What = `{top.Name}/{item.ClassName}` })
	if #fresh > 6000 then fresh = table.move(fresh, 3000, #fresh, 1, {}) end
end)

local function freshAt(clock: number): { [string]: number }
	local counts = {}
	for i = #fresh, 1, -1 do
		local one = fresh[i]
		if one.Clock < clock - FRESH_SECONDS then break end
		if one.Clock <= clock then counts[one.What] = (counts[one.What] or 0) + 1 end
	end
	return counts
end

local connection = RunService.PreRender:Connect(function()
	local now = os.clock()
	local ms = (now - last) * 1000
	last = now
	if not isOn then return end
	if blind > 0 then
		blind -= 1
		return
	end
	if after > 0 then
		after -= 1
		long = math.max(long, ms)
		if after == 0 then
			control:EnableCapture(false)
			table.insert(
				snaps,
				{
					Clock = longAt,
					At = longAt - begunAt,
					Ms = long,
					Fresh = freshAt(longAt),
					Buffer = control:CaptureToBufferSync(),
				}
			)
			control:EnableCapture(true)
			blind = BLIND_FRAMES
		end
		return
	end
	if ms > OVER_MS then
		after, long, longAt = LATE_FRAMES, ms, now
	end
end)

local function read(snap)
	local session = LibMP.Session.OpenFromBuffer(snap.Buffer)
	local tick = session:FetchGlobalDesc().TickToMsCpu
	local worst, worstMs = session:GetFrameIdMin(), 0
	for f = session:GetFrameIdMin(), session:GetFrameIdMax() - 1 do
		local desc = session:FetchFrameDesc(f)
		local ms = (desc.TickEndCpu - desc.TickStartCpu) * tick
		if ms > worstMs then
			worst, worstMs = f, ms
		end
	end
	local stats, sums = {}, {}
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	iterator:RewindTo(worst, worst)
	while iterator:Step() do
		if not state:IsExit() or state:ThreadStackIsUnderflowed() or state:ThreadStackWasOverflowed() then continue end
		local depth = state:ThreadStackDepth()
		local entered = iterator:GetCurrentThreadStackElement(depth)
		if not entered then continue end
		local thread = state:ThreadId()
		local own = sums[thread] or {}
		sums[thread] = own
		local incl = (state:Timestamp() - entered:EnterTimestampFrameLocal()) * tick
		local self = incl - (own[depth] or 0)
		own[depth] = 0
		if depth > 0 then own[depth - 1] = (own[depth - 1] or 0) + incl end
		local ok, desc = pcall(session.FetchThreadDesc, session, thread)
		local timer = session:FetchTimerDesc(state:TimerId())
		local key =
			`{if ok and desc then desc.ThreadName or thread else thread}|{if timer then timer.TimerName else "?"}`
		local entry = stats[key] or { 0, 0, 0 }
		stats[key] = entry
		entry[1] += self
		entry[2] += incl
		entry[3] += 1
	end
	iterator:Dispose()
	session:Dispose()
	local function top(by: number)
		local list = {}
		for key, entry in stats do
			if string.find(key, "Sleep") or string.find(key, "Idle") or string.find(key, "Wait") then continue end
			table.insert(list, { key, entry[1], entry[2], entry[3] })
		end
		table.sort(list, function(a, b)
			return a[by] > b[by]
		end)
		return table.move(list, 1, math.min(TOP, #list), 1, {})
	end
	return {
		Clock = snap.Clock,
		At = snap.At,
		Ms = snap.Ms,
		Fresh = snap.Fresh,
		FrameMs = worstMs,
		Self = top(2),
		Incl = top(3),
	}
end

local probe = Instance.new("BindableFunction")
probe.Name = "HitchProbe"
probe.OnInvoke = function(what: string)
	if what == "Begin" then
		table.clear(snaps)
		begunAt, blind, after, isOn = os.clock(), 0, 0, true
		return true
	elseif what == "Read" then
		isOn = false
		-- More than one answer holds would come back cut short, and be lost whole.
		table.sort(snaps, function(a, b)
			return a.Ms > b.Ms
		end)
		for index = #snaps, MOST_FRAMES + 1, -1 do
			table.remove(snaps, index)
		end
		table.sort(snaps, function(a, b)
			return a.At < b.At
		end)
		local list = {}
		for _, snap in snaps do
			local ok, answer = pcall(read, snap)
			table.insert(list, if ok then answer else { At = snap.At, Ms = snap.Ms, Error = tostring(answer) })
			task.wait()
		end
		table.clear(snaps)
		return list
	end
	connection:Disconnect()
	freshStep:Disconnect()
	return true
end
probe.Parent = ReplicatedStorage

return "ready"
