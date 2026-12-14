-- Do parked (disabled, empty) ParticleEmitters cost the engine every frame? (2026-12-12) Two LibMP windows of the
-- effect timers: the pools as they are, then with every disabled emitter under Terrain unparented (put back after).
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FRAMES = 150
local NAMES = {
	["Emitter estimated boundings"] = true,
	updateParticles = true,
	updateEffectBoundings = true,
	updatePlaneEffect = true,
	updateParticleBoundings = true,
	Trails = true,
}

local function window(): { [string]: number }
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
	local names, sums = {}, {}
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	iterator:RewindTo(minId, maxId)
	while iterator:Step() do
		if not state:IsExit() or state:ThreadStackIsUnderflowed() or state:ThreadStackWasOverflowed() then continue end
		local entered = iterator:GetCurrentThreadStackElement(state:ThreadStackDepth())
		if not entered then continue end
		local id = state:TimerId()
		local name = names[id]
		if name == nil then
			local desc = session:FetchTimerDesc(id)
			name = if desc then desc.TimerName else ""
			names[id] = name
		end
		if NAMES[name] then sums[name] = (sums[name] or 0) + (state:Timestamp() - entered:EnterTimestamp()) * tick end
	end
	iterator:Dispose()
	session:Dispose()
	local frames = maxId - minId + 1
	for name, ms in sums do
		sums[name] = ms / frames
	end
	return sums
end

local function line(tag: string, sums: { [string]: number }): string
	local parts = {}
	for name in NAMES do
		table.insert(parts, ("%s %.3f"):format(name, sums[name] or 0))
	end
	table.sort(parts)
	return "EMIT " .. tag .. " " .. table.concat(parts, " | ")
end

task.spawn(function()
	local ok, err = pcall(function()
		print(line("pools", window()))
		local moved = {}
		for _, item in Workspace.Terrain:GetDescendants() do
			if item:IsA("ParticleEmitter") and not item.Enabled then table.insert(moved, { item, item.Parent }) end
		end
		for _, pair in moved do
			pair[1].Parent = nil
		end
		for _ = 1, 30 do
			RunService.RenderStepped:Wait()
		end
		print(line("without " .. #moved, window()))
		for _, pair in moved do
			if pair[2].Parent then pair[1].Parent = pair[2] end
		end
		print(line("restored", window()))
	end)
	print("EMIT DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
