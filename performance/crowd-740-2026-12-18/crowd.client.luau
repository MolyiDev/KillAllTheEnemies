-- The 740-body crowd probe (2026-12-18): how the hit flash can be kept with ~740 skinned bodies drawn (the user's
-- plan, performance/crowd-740-2026-12-18/RESULTS.md). Pasted by run.py into a playtest's Client with __VARIANT__,
-- __PHASES__ and __TAG__ filled; it builds its own crowd of `Mummy4` rigs in front of the camera (the game's crowd
-- cleared and its spawns paused first), measures, and destroys it all. Lines go to a StringValue
-- (ReplicatedStorage.CrowdResult<TAG>) and a DONE line is printed.
--
-- Variants:
--   A  255 rigs, 16 a home, each owning a bound Highlight (today's game)
--   B  740 plain rigs, 16 a home, and 200 Highlight rigs in homes of their own: the 200 nearest bodies wear a
--      Highlight rig, a swap moves a Highlight rig onto a far body by its Root.Transform and parks the body's plain rig
--   C  740 rigs, 16 a home, each in a Model holding a Humanoid (its own FastCluster); a pool of 64 Highlights re-aimed
--      (Adornee) at whoever is hit
--   D  740 rigs, each alone at its own home (its own cluster), the same pool
--   E  740 rigs, 16 a home, no Humanoid, the same pool (the home rebuilt per re-aim)
-- Phases: "rest", "hit<k>" (k hits a frame), "swap<s>" (B: s swaps a frame, fractions allowed, with 30 hits a frame).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local VARIANT = "__VARIANT__"
local PHASES = string.split("__PHASES__", ",")
local TAG = "__TAG__"

local HOME_SPACING = 1024
local RIGS_PER_HOME = 16
local NEAR_COUNT = 200
local ANIMATED = 100
local POOL = 64
local FLASH_FRAMES = tonumber("__FLASH__") or 4
local WARM_FRAMES = 90
local CAPTURE_FRAMES = 180
local FAR = CFrame.new(0, 2 ^ 24, 0)

local out = {}
local function emit(line: string)
	table.insert(out, line)
end

local folder = Instance.new("Folder")
folder.Name = "CrowdProbe"

local template = ReplicatedStorage.Models.Enemies.Mummy4
local walk = ReplicatedStorage.Animations.Enemies.Mummy:FindFirstChild("Walk")

-- Homes: a grid round the origin HOME_SPACING apart, the middle left out.
local homeCount = 0
local function nextHome(): Vector3
	homeCount += 1
	local row = 40
	local column, line = (homeCount - 1) % row, (homeCount - 1) // row
	return Vector3.new(column - row / 2 + 0.5, 0, line - row / 2 + 0.5) * HOME_SPACING
end

type TRig = {
	model: Model,
	mesh: MeshPart,
	root: Bone,
	base: CFrame,
	highlight: Highlight?,
	track: AnimationTrack?,
}

-- A rig anchored at `home`, with a bound Highlight if `withFlash`, a Humanoid if `withHumanoid`.
local function makeRig(home: Vector3, withFlash: boolean, withHumanoid: boolean): TRig
	local model = template:Clone()
	local mesh = model.PrimaryPart :: MeshPart
	for _, part in model:GetDescendants() do
		if part:IsA("BasePart") then part.CFrame += home end
	end
	local highlight = nil
	if withFlash then
		highlight = Instance.new("Highlight")
		highlight.Name = "Flash"
		highlight.FillColor = Color3.new(1, 1, 1)
		highlight.FillTransparency = 1
		highlight.OutlineTransparency = 1
		highlight.DepthMode = Enum.HighlightDepthMode.Occluded
		highlight.Parent = model
	end
	if withHumanoid then
		local humanoid = Instance.new("Humanoid")
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		humanoid.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
		humanoid.EvaluateStateMachine = false
		humanoid.Parent = model
	end
	local root = mesh:FindFirstChild("Root") :: Bone
	root.Transform = FAR
	model.Parent = folder
	return {
		model = model,
		mesh = mesh,
		root = root,
		base = (mesh.CFrame * root.CFrame):Inverse(),
		highlight = highlight,
		track = nil,
	}
end

-- Builds `count` rigs, a few a frame (each parented is a rebuild).
local function makeRigs(count: number, perHome: number, withFlash: boolean, withHumanoid: boolean): { TRig }
	local rigs = table.create(count)
	local home = nextHome()
	local inHome = 0
	for index = 1, count do
		if inHome >= perHome then
			home = nextHome()
			inHome = 0
		end
		inHome += 1
		rigs[index] = makeRig(home, withFlash, withHumanoid)
		if index % 40 == 0 then RunService.RenderStepped:Wait() end
	end
	return rigs
end

-- The bodies: spots in a fan before the camera, nearest first, each walking a small circle.
type TBody = { at: Vector3, phase: number, rig: TRig, plain: TRig?, isNear: boolean }

local function makeBodies(count: number): { TBody }
	local camera = Workspace.CurrentCamera
	local character = Players.LocalPlayer.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local origin = if hrp then hrp.Position - Vector3.new(0, 3, 0) else camera.CFrame.Position - Vector3.new(0, 8, 0)
	local look = camera.CFrame.LookVector * Vector3.new(1, 0, 1)
	look = if look.Magnitude > 0.01 then look.Unit else Vector3.new(0, 0, -1)
	local yaw = math.atan2(look.X, look.Z)
	local bodies = table.create(count)
	local random = Random.new(7)
	for index = 1, count do
		-- Even over the fan's area: the distance grows with the square root of the index.
		local distance = 14 + 150 * math.sqrt(index / count)
		local angle = yaw + (random:NextNumber() - 0.5) * math.rad(70)
		local at = origin + Vector3.new(math.sin(angle), 0, math.cos(angle)) * distance
		bodies[index] = { at = at, phase = random:NextNumber() * math.pi * 2, rig = nil :: any, plain = nil, isNear = false }
	end
	return bodies
end

local clock = 0
local function place(body: TBody)
	local angle = clock * 0.8 + body.phase
	local offset = Vector3.new(math.cos(angle), 0, math.sin(angle)) * 2
	local facing = Vector3.new(-math.sin(angle), 0, math.cos(angle))
	local rig = body.rig
	rig.root.Transform = rig.base * CFrame.lookAt(body.at + offset, body.at + offset + facing)
end

-- Variant setup: every body given a rig, the first ANIMATED walking.
local bodies: { TBody } = {}
local plainRigs: { TRig } = {}
local nearRigs: { TRig } = {}
local pool: { Highlight } = {}
local isPooled = VARIANT == "C" or VARIANT == "D" or VARIANT == "E"

local function build()
	local count = if VARIANT == "A" then 255 else 740
	bodies = makeBodies(count)
	if VARIANT == "A" then
		local rigs = makeRigs(count, RIGS_PER_HOME, true, false)
		for index, body in bodies do
			body.rig = rigs[index]
		end
	elseif VARIANT == "B" then
		plainRigs = makeRigs(count, RIGS_PER_HOME, false, false)
		nearRigs = makeRigs(NEAR_COUNT, RIGS_PER_HOME, true, false)
		for index, body in bodies do
			body.plain = plainRigs[index]
			if index <= NEAR_COUNT then
				body.rig = nearRigs[index]
				body.isNear = true
			else
				body.rig = plainRigs[index]
			end
		end
	else
		local perHome = if VARIANT == "D" then 1 else RIGS_PER_HOME
		local rigs = makeRigs(count, perHome, false, VARIANT == "C")
		for index, body in bodies do
			body.rig = rigs[index]
		end
	end
	if isPooled then
		local flashes = Instance.new("Folder")
		flashes.Name = "Flashes"
		for _ = 1, POOL do
			local highlight = Instance.new("Highlight")
			highlight.FillColor = Color3.new(1, 1, 1)
			highlight.FillTransparency = 1
			highlight.OutlineTransparency = 1
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.Parent = flashes
			table.insert(pool, highlight)
		end
		flashes.Parent = folder
	end
	folder.Parent = Workspace
	for index = 1, math.min(ANIMATED, #bodies) do
		local rig = bodies[index].rig
		local animator = rig.model:FindFirstChild("AnimationController"):FindFirstChildOfClass("Animator")
		if walk and animator then
			local track = animator:LoadAnimation(walk)
			track:Play(0)
			rig.track = track
		end
	end
end

-- The phase's work this frame: hits and swaps. Returns the Luau seconds it spent.
local fading: { [any]: number } = {}
local poolNext = 1
local swapDebt = 0
local random = Random.new(11)

local function hit(frame: number)
	local body = bodies[random:NextInteger(1, #bodies)]
	if VARIANT == "B" then
		-- Only near bodies can flash: a hit on a far one shows nothing (the user's: fine).
		if not body.isNear then return end
	end
	if isPooled then
		local highlight = pool[poolNext]
		poolNext = poolNext % POOL + 1
		highlight.Adornee = body.rig.model
		highlight.FillTransparency = 0
		fading[highlight] = frame + FLASH_FRAMES
	else
		local highlight = body.rig.highlight :: Highlight
		highlight.FillTransparency = 0
		fading[highlight] = frame + FLASH_FRAMES
	end
end

-- B: a far body takes a near body's Highlight rig; the near one goes back to its plain rig. Moved by Root alone.
local function swap()
	local far, near
	for _ = 1, 20 do
		local candidate = bodies[random:NextInteger(NEAR_COUNT + 1, #bodies)]
		if not candidate.isNear then far = candidate break end
	end
	for _ = 1, 20 do
		local candidate = bodies[random:NextInteger(ANIMATED + 1, #bodies)]
		if candidate.isNear then near = candidate break end
	end
	if not far or not near then return end
	local flashRig = near.rig
	near.rig = near.plain :: TRig
	near.isNear = false
	far.rig.root.Transform = FAR
	far.rig = flashRig
	far.isNear = true
	place(near)
	place(far)
end

local function step(phase: string, frame: number): number
	local started = os.clock()
	for highlight, endFrame in fading do
		if frame >= endFrame then
			highlight.FillTransparency = 1
			fading[highlight] = nil
		end
	end
	local hits = tonumber(phase:match("^hit(%d+)")) or 0
	local swaps = tonumber(phase:match("^swap([%d%.]+)")) or 0
	if swaps > 0 then hits = 30 end
	for _ = 1, hits do
		hit(frame)
	end
	swapDebt += swaps
	while swapDebt >= 1 do
		swapDebt -= 1
		swap()
	end
	return os.clock() - started
end

-- Every body moved each frame (as the game's loop does), and the phase's work.
local frame = 0
local phaseNow = "rest"
local workSeconds = 0
local moveSeconds = 0
local connection = RunService.RenderStepped:Connect(function(dt)
	frame += 1
	clock += dt
	local started = os.clock()
	for _, body in bodies do
		place(body)
	end
	moveSeconds += os.clock() - started
	workSeconds += step(phaseNow, frame)
end)

-- A capture of CAPTURE_FRAMES frames: frame times, FastCluster rebuilds, and the main thread's biggest self timers.
local WATCH = {
	["FastCluster::updateGeometry"] = true,
	["updateInvalidatedFastClusters"] = true,
}
local function capture(label: string)
	local LibMP = (require :: any)("@rbx/LibMP")
	local control = LibMP.Control
	control:SetMemTargetMB(300)
	control:EnableProfiler(true)
	control:EnableCapture(true)
	control:SetFrameLimit(CAPTURE_FRAMES + 16)
	workSeconds, moveSeconds = 0, 0
	for _ = 1, CAPTURE_FRAMES + 12 do
		RunService.RenderStepped:Wait()
	end
	local work, move = workSeconds, moveSeconds
	control:CaptureToSlotSync(1)
	control:EnableCapture(false)
	control:EnableProfiler(false)

	local session = LibMP.Session.OpenFromSlot(1)
	local tick = session:FetchGlobalDesc().TickToMsCpu
	local maxId = session:GetFrameIdMax() - 1
	local minId = math.max(session:GetFrameIdMin() + 1, maxId - CAPTURE_FRAMES + 1)
	local frames = maxId - minId + 1
	local frameMs = {}
	for f = minId, maxId do
		local desc = session:FetchFrameDesc(f)
		table.insert(frameMs, (desc.TickEndCpu - desc.TickStartCpu) * tick)
	end
	table.sort(frameMs)
	local sum = 0
	for _, ms in frameMs do
		sum += ms
	end

	local names = {}
	local selfMs: { [string]: number } = {}
	local watched: { [string]: { number } } = {}
	local childSums = {}
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	iterator:RewindTo(minId, maxId)
	local mainThread = nil
	while iterator:Step() do
		if not state:IsExit() or state:ThreadStackIsUnderflowed() or state:ThreadStackWasOverflowed() then continue end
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
		local id = state:TimerId()
		local name = names[id]
		if not name then
			local desc = session:FetchTimerDesc(id)
			name = if desc then desc.TimerName else ("timer" .. id)
			names[id] = name
		end
		if WATCH[name] then
			local entry = watched[name] or { 0, 0 }
			entry[1] += 1
			entry[2] += incl
			watched[name] = entry
		end
		if mainThread == nil and name == "RenderJob" then mainThread = threadId end
		local key = threadId .. "|" .. name
		selfMs[key] = (selfMs[key] or 0) + incl - children
	end
	iterator:Dispose()
	session:Dispose()

	local geometry = watched["FastCluster::updateGeometry"] or { 0, 0 }
	local invalidated = watched["updateInvalidatedFastClusters"] or { 0, 0 }
	emit(
		("CROWD %s %s %s frames %d | frame mean %.2f p50 %.2f p90 %.2f p99 %.2f | rebuilds %d (%.2f a frame) %.2f ms a frame, updateInvalidated %.2f ms a frame | luau move %.3f work %.3f ms a frame"):format(
			TAG,
			VARIANT,
			label,
			frames,
			sum / frames,
			frameMs[math.ceil(frames * 0.5)],
			frameMs[math.ceil(frames * 0.9)],
			frameMs[math.ceil(frames * 0.99)],
			geometry[1],
			geometry[1] / frames,
			geometry[2] / frames,
			invalidated[2] / frames,
			move * 1000 / (CAPTURE_FRAMES + 12),
			work * 1000 / (CAPTURE_FRAMES + 12)
		)
	)
	local list = {}
	for key, ms in selfMs do
		local lower = string.lower(key)
		if lower:find("sleep") or lower:find("wait") or lower:find("idle") or lower:find("yield") then continue end
		table.insert(list, { key, ms / frames })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	for index = 1, math.min(14, #list) do
		emit(("CROWD %s %s %s self %.3f %s"):format(TAG, VARIANT, label, list[index][2], list[index][1]))
	end
end

local function countHighlights(): number
	local count = 0
	for _, item in folder:GetDescendants() do
		if item:IsA("Highlight") then count += 1 end
	end
	return count
end

task.spawn(function()
	local ok, err = pcall(function()
		build()
		emit(("CROWD %s %s built %d bodies, %d homes, %d Highlights"):format(TAG, VARIANT, #bodies, homeCount, countHighlights()))
		for _, phase in PHASES do
			phaseNow = phase
			-- "look": a few seconds with the crowd up and nothing captured, to see it.
			if phase:match("^look") then
				phaseNow = phase:match("^look_(.+)") or "hit3"
				local endAt = os.clock() + 40
				while os.clock() < endAt do
					RunService.RenderStepped:Wait()
				end
				continue
			end
			for _ = 1, WARM_FRAMES do
				RunService.RenderStepped:Wait()
			end
			capture(phase)
		end
	end)
	connection:Disconnect()
	for highlight in fading do
		highlight.FillTransparency = 1
	end
	folder:Destroy()
	local value = Instance.new("StringValue")
	value.Name = "CrowdResult" .. TAG
	value.Value = table.concat(out, "\n")
	value.Parent = ReplicatedStorage
	print("CROWD " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
