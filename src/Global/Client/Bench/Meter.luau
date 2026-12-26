-- The benchmark's stopwatch: every frame's length, what the engine's own counters say, and what each labelled hook
-- cost (frameCosts), between Start and Stop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local frameCosts = require(ReplicatedStorage.GlobalShared.Utils.frameCosts)
local Types = require(script.Parent.Types)

local Meter = {}

local TOP_LABELS = 14
local TOP_MAX_LABELS = 5
-- The frames after a profiler snapshot hold the snapshot itself.
local SKIPPED_AFTER_SNAP = 3
-- A kind of memory (Enum.DeveloperMemoryTag) under this many MB is left out of a reading.
local LEAST_TAG_MB = 4

-- Stats' properties read each frame; one this engine build lacks is left out.
local COUNTERS: { string } = {}
for _, name in
	{
		"RenderCPUFrameTime",
		"RenderGPUFrameTime",
		"HeartbeatTime",
		"PhysicsStepTime",
		"SceneDrawcallCount",
		"SceneTriangleCount",
		"ShadowsDrawcallCount",
		"ShadowsTriangleCount",
		"UI2DDrawcallCount",
		"UI2DTriangleCount",
	}
do
	local isThere = pcall(function()
		return (Stats :: any)[name]
	end)
	if isThere then table.insert(COUNTERS, name) end
end

local frameMs: { number } = {}
local sums: { [string]: number } = {}
local startedAt = 0
local instancesAt = 0
local luauMbAt = 0
local skipped = 0
-- When the last frame was counted (os.clock), and the longest so far.
local lastAt = 0
local longest = 0
-- What each hook cost over the phase (seconds), and in its longest frame: a phone's profiler starts too late for one.
local costs: { [string]: number } = {}
local worstCosts: { [string]: number } = {}
local connection: RBXScriptConnection? = nil

-- Called with a frame's length in ms, for who looks for hitches.
Meter.OnFrame = nil :: ((ms: number) -> ())?

-- The `most` dearest of `from` (seconds), each times `scale`.
local function heaviest(from: { [string]: number }, most: number, scale: number): { [string]: number }
	local order = {}
	for label in from do
		table.insert(order, label)
	end
	table.sort(order, function(a, b)
		return from[a] > from[b]
	end)

	local kept = {}
	for index = 1, math.min(most, #order) do
		kept[order[index]] = from[order[index]] * scale
	end

	return kept
end

-- What the game's memory is made of, in MB by kind; empty where the engine keeps no count of it (a phone: each ask
-- there writes a warning instead, 130 a phase).
local function memoryTags(): { [string]: number }
	local tags = {}
	if not Stats.MemoryTrackingEnabled then return tags end
	for _, tag in Enum.DeveloperMemoryTag:GetEnumItems() do
		local mb = Stats:GetMemoryUsageMbForTag(tag)
		if mb >= LEAST_TAG_MB then tags[tag.Name] = math.round(mb) end
	end

	return tags
end

-- The next frames are not the game's.
function Meter.Skip()
	skipped = SKIPPED_AFTER_SNAP
end

function Meter.Start()
	table.clear(frameMs)
	table.clear(sums)
	table.clear(costs)
	worstCosts = {}
	frameCosts.IsOn = true
	frameCosts.Take()
	startedAt = os.clock()
	lastAt, longest = startedAt, 0
	instancesAt = Stats.InstanceCount
	luauMbAt = gcinfo() / 1024

	connection = RunService.RenderStepped:Connect(function(dt: number)
		lastAt = os.clock()
		local taken = frameCosts.Take()
		for label, cost in taken do
			costs[label] = (costs[label] or 0) + cost
		end
		if skipped > 0 then
			skipped -= 1
			return
		end
		local ms = dt * 1000
		table.insert(frameMs, ms)
		if ms > longest then
			longest = ms
			worstCosts = taken
		end
		for _, name in COUNTERS do
			sums[name] = (sums[name] or 0) + (Stats :: any)[name]
		end
		local onFrame = Meter.OnFrame
		if onFrame then onFrame(ms) end
	end)
end

function Meter.Stop(phase: string): Types.TReading
	if connection then connection:Disconnect() end
	connection = nil
	frameCosts.IsOn = false
	local seconds = os.clock() - startedAt
	-- The frame under way is told only by the next one: a phase that was one long freeze read as no frames and 0 ms.
	local underWay = (os.clock() - lastAt) * 1000
	if underWay > longest then
		table.insert(frameMs, underWay)
		if Meter.OnFrame then Meter.OnFrame(underWay) end
	end
	local count = math.max(#frameMs, 1)
	local sorted = table.clone(frameMs)
	table.sort(sorted)

	local total, over16, over33 = 0, 0, 0
	for _, ms in sorted do
		total += ms
		-- A display's own frame wobbles past 16.7.
		if ms > 18 then
			over16 += 1
		end
		if ms > 35 then
			over33 += 1
		end
	end
	local function at(share: number): number
		return sorted[math.clamp(math.ceil(count * share), 1, count)] or 0
	end

	local engine = {}
	for name, sum in sums do
		-- Stats' times are in seconds.
		engine[name] = sum / count * (if string.find(name, "Time", 1, true) then 1000 else 1)
	end

	-- What the frame under way has cost so far.
	local last = frameCosts.Take()
	for label, cost in last do
		costs[label] = (costs[label] or 0) + cost
	end
	if underWay > longest then worstCosts = last end

	return {
		Phase = phase,
		Frames = #frameMs,
		Seconds = seconds,
		Mean = total / count,
		P50 = at(0.5),
		P95 = at(0.95),
		P99 = at(0.99),
		Max = at(1),
		Over16 = over16,
		Over33 = over33,
		Engine = engine,
		Labels = heaviest(costs, TOP_LABELS, 1000 / count),
		MaxLabels = heaviest(worstCosts, TOP_MAX_LABELS, 1000),
		InstancesAdded = Stats.InstanceCount - instancesAt,
		LuauMbAdded = gcinfo() / 1024 - luauMbAt,
		MemoryMb = Stats:GetTotalMemoryUsageMb(),
		MemoryTags = memoryTags(),
	}
end

return Meter
