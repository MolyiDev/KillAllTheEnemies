-- The benchmark's stopwatch: every frame's length, what the engine's own counters say, and what each labelled hook
-- cost (frameCosts), between Start and Stop.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Stats = game:GetService("Stats")
local frameCosts = require(ReplicatedStorage.GlobalShared.Utils.frameCosts)
local Types = require(script.Parent.Types)

local Meter = {}

local TOP_LABELS = 14
-- The frames after a profiler snapshot hold the snapshot itself.
local SKIPPED_AFTER_SNAP = 3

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
local connection: RBXScriptConnection? = nil

-- Called with a frame's length in ms, for who looks for hitches.
Meter.OnFrame = nil :: ((ms: number) -> ())?

-- The next frames are not the game's.
function Meter.Skip()
	skipped = SKIPPED_AFTER_SNAP
end

function Meter.Start()
	table.clear(frameMs)
	table.clear(sums)
	frameCosts.IsOn = true
	frameCosts.Take()
	startedAt = os.clock()
	lastAt, longest = startedAt, 0
	instancesAt = Stats.InstanceCount
	luauMbAt = gcinfo() / 1024

	connection = RunService.RenderStepped:Connect(function(dt: number)
		lastAt = os.clock()
		if skipped > 0 then
			skipped -= 1
			return
		end
		local ms = dt * 1000
		table.insert(frameMs, ms)
		longest = math.max(longest, ms)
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

	local costs = {}
	for label, cost in frameCosts.Take() do
		table.insert(costs, { Label = label, Ms = cost * 1000 / count })
	end
	table.sort(costs, function(a, b)
		return a.Ms > b.Ms
	end)
	local labels = {}
	for index = 1, math.min(TOP_LABELS, #costs) do
		labels[costs[index].Label] = costs[index].Ms
	end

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
		Labels = labels,
		InstancesAdded = Stats.InstanceCount - instancesAt,
		LuauMbAdded = gcinfo() / 1024 - luauMbAt,
		MemoryMb = Stats:GetTotalMemoryUsageMb(),
	}
end

return Meter
