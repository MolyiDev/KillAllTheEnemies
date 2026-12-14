-- Which writes the crowd's FastCluster rebuilds follow (2026-12-12): every frame of a LibMP capture, the rebuilds
-- (FastCluster::updateGeometry, count and ms) next to what happened to Workspace.Enemies that frame (rigs parented or
-- removed, mesh Transparency / Size writes, descendants added or removed). Pasted by run.py like profile.client.luau.
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FRAMES = __FRAMES__
local TAG = "__TAG__"

task.spawn(function()
	local ok, err = pcall(function()
		local folder = Workspace:WaitForChild("Enemies")
		local frame = 0
		local events = {}
		local function note(kind: string)
			local list = events[frame]
			if not list then
				list = {}
				events[frame] = list
			end
			list[kind] = (list[kind] or 0) + 1
		end
		local connections = {}
		local function watchMesh(model: Instance)
			local mesh = model:IsA("Model") and model.PrimaryPart
			if not mesh then return end
			table.insert(
				connections,
				mesh:GetPropertyChangedSignal("Transparency"):Connect(function()
					note("transparency")
				end)
			)
			table.insert(
				connections,
				mesh:GetPropertyChangedSignal("Size"):Connect(function()
					note("size")
				end)
			)
			table.insert(
				connections,
				mesh:GetPropertyChangedSignal("LocalTransparencyModifier"):Connect(function()
					note("ltm")
				end)
			)
		end
		for _, model in folder:GetChildren() do
			watchMesh(model)
		end
		table.insert(
			connections,
			folder.ChildAdded:Connect(function(model)
				note("parented")
				watchMesh(model)
			end)
		)
		table.insert(
			connections,
			folder.ChildRemoved:Connect(function()
				note("removed")
			end)
		)
		table.insert(
			connections,
			folder.DescendantAdded:Connect(function(item)
				if item.Parent ~= folder then note("+" .. item.ClassName) end
			end)
		)
		table.insert(
			connections,
			folder.DescendantRemoving:Connect(function(item)
				if item.Parent ~= folder then note("-" .. item.ClassName) end
			end)
		)
		table.insert(
			connections,
			Workspace.DescendantAdded:Connect(function(item)
				if item:IsA("Model") and item:FindFirstChildWhichIsA("Humanoid") then note("humanoidModel") end
			end)
		)

		local LibMP = (require :: any)("@rbx/LibMP")
		local control = LibMP.Control
		control:SetMemTargetMB(300)
		control:EnableProfiler(true)
		control:EnableCapture(true)
		control:SetFrameLimit(FRAMES + 16)
		for f = 1, FRAMES + 12 do
			frame = f
			RunService.RenderStepped:Wait()
		end
		control:CaptureToSlotSync(1)
		control:EnableCapture(false)
		control:EnableProfiler(false)
		for _, connection in connections do
			connection:Disconnect()
		end

		local session = LibMP.Session.OpenFromSlot(1)
		local tick = session:FetchGlobalDesc().TickToMsCpu
		local maxId = session:GetFrameIdMax() - 1
		local minId = maxId - (FRAMES + 12) + 1
		local names, rebuilds = {}, {}
		local iterator = session:CreateLogIterator()
		iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
		local state = iterator:GetState()
		iterator:RewindTo(math.max(minId, session:GetFrameIdMin()), maxId)
		while iterator:Step() do
			if not state:IsExit() or state:ThreadStackIsUnderflowed() or state:ThreadStackWasOverflowed() then
				continue
			end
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
				local f = state:FrameId() - minId + 1
				local entry = rebuilds[f] or { 0, 0 }
				entry[1] += 1
				entry[2] += (state:Timestamp() - entered:EnterTimestamp()) * tick
				rebuilds[f] = entry
			end
		end
		iterator:Dispose()
		session:Dispose()

		local rebuildFrames, rebuildMs = 0, 0
		local lines = {}
		for f = 1, FRAMES + 12 do
			local entry = rebuilds[f]
			local list = events[f]
			if not entry and not list then continue end
			if entry then
				rebuildFrames += 1
				rebuildMs += entry[2]
			end
			local parts = {}
			for kind, count in list or {} do
				table.insert(parts, kind .. "x" .. count)
			end
			table.sort(parts)
			table.insert(
				lines,
				("%d:%s%s"):format(
					f,
					if entry then ("R%d/%.1fms "):format(entry[1], entry[2]) else "",
					table.concat(parts, ",")
				)
			)
		end
		print(("REB %s frames %d rebuildFrames %d rebuildMs %.1f"):format(TAG, FRAMES + 12, rebuildFrames, rebuildMs))
		for index = 1, #lines, 12 do
			print("REB " .. TAG .. " " .. table.concat(lines, " | ", index, math.min(#lines, index + 11)))
		end
	end)
	print("REB " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
