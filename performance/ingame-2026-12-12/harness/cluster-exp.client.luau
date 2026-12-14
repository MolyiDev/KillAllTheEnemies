-- What one write on an enemy rig costs the crowd's FastCluster at ~250 rigs, and whether a rig whose MeshPart stands
-- away from the others (every rig is anchored at the origin, Root.Transform carrying the world CFrame) is a cluster
-- of its own (2026-12-12). run.py fills __ACTION__; the window method is scripts/fastcluster-probe.luau's.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local TAG = "__TAG__"
local ACTION = "__ACTION__"
local PERIOD = 10
local WRITES = 12

local function capture(frames: number, onFrame: (f: number) -> ()): (number, number)
	local LibMP = (require :: any)("@rbx/LibMP")
	local control = LibMP.Control
	control:SetMemTargetMB(300)
	control:EnableProfiler(true)
	control:EnableCapture(true)
	control:SetFrameLimit(frames + 16)
	for f = 1, frames + 12 do
		RunService.RenderStepped:Wait()
		onFrame(f)
	end
	control:CaptureToSlotSync(1)
	control:EnableCapture(false)
	control:EnableProfiler(false)
	local session = LibMP.Session.OpenFromSlot(1)
	local tick = session:FetchGlobalDesc().TickToMsCpu
	local maxId = session:GetFrameIdMax() - 1
	local minId = maxId - (frames + 12) + 1
	local names, count, ms = {}, 0, 0
	local iterator = session:CreateLogIterator()
	iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
	local state = iterator:GetState()
	iterator:RewindTo(math.max(minId, session:GetFrameIdMin()), maxId)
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
		if name == "FastCluster::updateGeometry" then
			count += 1
			ms += (state:Timestamp() - entered:EnterTimestamp()) * tick
		end
	end
	iterator:Dispose()
	session:Dispose()
	return count, ms
end

task.spawn(function()
	local ok, err = pcall(function()
		local folder = Workspace:WaitForChild("Enemies")
		local rigs = {}
		for _, model in folder:GetChildren() do
			if model:IsA("Model") and model.PrimaryPart then table.insert(rigs, model) end
		end
		-- a live body (a parked rig's Root is 2^24 studs off)
		local subject, live = rigs[1], 0
		for _, model in rigs do
			local root = model.PrimaryPart:FindFirstChild("Root") :: Bone?
			if root and root.Transform.Position.X < 1e6 then
				if live == 0 then subject = model end
				live += 1
			end
		end
		local mesh = subject.PrimaryPart :: MeshPart
		local template = subject:Clone()
		local isOn = false
		local spare: Instance? = nil
		local actions = {
			-- control: a write that touches nothing
			none = function() end,
			transparency = function()
				mesh.Transparency = if isOn then 0.5 else 0
			end,
			parent = function()
				if spare then
					spare:Destroy()
					spare = nil
				else
					spare = template:Clone()
					spare.Parent = folder
				end
			end,
			-- the subject's MeshPart moved 5000 studs off (its bones go with it), then its Transparency written
			farTransparency = function()
				mesh.Transparency = if isOn then 0.5 else 0
			end,
			-- a clone parented with its MeshPart 5000 studs off, then destroyed
			farParent = function()
				if spare then
					spare:Destroy()
					spare = nil
				else
					local copy = template:Clone()
					copy.PrimaryPart.CFrame = CFrame.new(5000, 0, 5000)
					copy.Parent = folder
					spare = copy
				end
			end,
		}
		-- "far<N>": the subject's MeshPart N studs off along X, its Transparency written
		local farBy = tonumber(ACTION:match("^far(%d+)$"))
		if farBy then actions[ACTION] = actions.transparency end
		local restore = mesh.CFrame
		if ACTION == "farTransparency" then mesh.CFrame = CFrame.new(5000, 0, 5000) end
		if farBy then mesh.CFrame = CFrame.new(farBy, 0, 0) end
		-- "inModel" / "inFolder": the subject moved into a container of its own beside the folder, at the origin still
		local restoreParent = subject.Parent
		if ACTION == "inModel" or ACTION == "inFolder" or ACTION == "inHumanoidModel" then
			local box = Instance.new(if ACTION == "inFolder" then "Folder" else "Model")
			if ACTION == "inHumanoidModel" then Instance.new("Humanoid").Parent = box end
			box.Name = "PerfGroup"
			box.Parent = Workspace
			subject.Parent = box
			actions[ACTION] = actions.transparency
		end
		local action = actions[ACTION]
		-- settle the move before the window
		for _ = 1, 30 do
			RunService.RenderStepped:Wait()
		end
		local count, ms = capture(WRITES * PERIOD, function(f: number)
			if f % PERIOD ~= 0 or f > WRITES * PERIOD then return end
			isOn = not isOn
			action()
		end)
		mesh.Transparency = 0
		mesh.CFrame = restore
		if subject.Parent ~= restoreParent then
			local box = subject.Parent
			subject.Parent = restoreParent
			box:Destroy()
		end
		if spare then spare:Destroy() end
		print(
			("CEXP %s %s live %d rigs %d rebuilds %d ms %.1f each %.2f"):format(
				TAG,
				ACTION,
				live,
				#rigs,
				count,
				ms,
				ms / math.max(1, count)
			)
		)
	end)
	print("CEXP " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
