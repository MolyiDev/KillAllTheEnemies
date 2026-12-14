-- Which GUI roots are rewritten, and how big they are (2026-12-12): over FRAMES frames, for every ScreenGui in
-- PlayerGui and every BillboardGui / SurfaceGui in the Workspace, its shown elements and the frames anything in it was
-- written (a write lays the whole root out again: performance/runui-2026-11-09). UCEN lines, read back by run.py.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local FRAMES = __FRAMES__
local TAG = "__TAG__"
local SKIP = {
	AbsoluteSize = true,
	AbsolutePosition = true,
	AbsoluteRotation = true,
	AbsoluteCanvasSize = true,
	AbsoluteWindowSize = true,
	TextBounds = true,
	TextFits = true,
	GuiState = true,
	AbsoluteContentSize = true,
}

task.spawn(function()
	local ok, err = pcall(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local frame = 0
		local roots = {}
		-- HudLive is split by piece (the frame under Fight or LowerLive), so each piece's share shows.
		local function rootOf(inst: Instance): Instance?
			local gui = inst:FindFirstAncestorWhichIsA("LayerCollector") or (inst:IsA("LayerCollector") and inst or nil)
			if not gui or gui.Name ~= "HudLive" then return gui end
			local node = inst
			while node and node.Parent and node.Parent ~= gui do
				local parent = node.Parent
				if parent.Name == "Fight" and parent.Parent and parent.Parent.Name == "FightStill" then return node end
				if parent.Name == "LowerLive" and parent.Parent and parent.Parent.Name == "LowerLiveStill" then
					return node
				end
				node = parent
			end
			return gui
		end
		local function entryOf(root: Instance)
			local entry = roots[root]
			if not entry then
				entry = {
					name = root:GetFullName():gsub("^Players%.[^.]+%.PlayerGui%.", ""),
					frames = {},
					writes = 0,
					props = {},
					shown = 0,
					insts = {},
				}
				roots[root] = entry
			end
			return entry
		end
		local function isShown(inst: Instance): boolean
			local node = inst
			while node do
				if node:IsA("GuiObject") and not node.Visible then return false end
				if node:IsA("LayerCollector") then return node.Enabled end
				node = node.Parent
			end
			return false
		end
		local connections = {}
		local function watch(inst: Instance)
			if not (inst:IsA("GuiBase") or inst:IsA("UIBase")) then return end
			local root = rootOf(inst)
			if not root then return end
			local entry = entryOf(root)
			table.insert(
				connections,
				inst.Changed:Connect(function(prop)
					if SKIP[prop] then return end
					entry.frames[frame] = true
					entry.writes += 1
					entry.props[prop] = (entry.props[prop] or 0) + 1
					local key = inst:GetFullName():gsub("^.-PlayerGui%.", "") .. "." .. prop
					entry.insts[key] = (entry.insts[key] or 0) + 1
				end)
			)
		end
		for _, inst in playerGui:GetDescendants() do
			watch(inst)
		end
		local billboards = 0
		for _, inst in Workspace:GetDescendants() do
			if inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
				billboards += 1
				watch(inst)
				for _, child in inst:GetDescendants() do
					watch(child)
				end
			end
		end
		local added = 0
		table.insert(
			connections,
			Workspace.DescendantAdded:Connect(function(inst)
				if inst:IsA("BillboardGui") or inst:IsA("SurfaceGui") then
					added += 1
				end
			end)
		)
		for f = 1, FRAMES do
			frame = f
			RunService.RenderStepped:Wait()
		end
		for _, connection in connections do
			connection:Disconnect()
		end
		for root, entry in roots do
			for _, inst in root:GetDescendants() do
				if inst:IsA("GuiObject") and isShown(inst) then
					entry.shown += 1
				end
			end
		end
		local list = {}
		for _, entry in roots do
			local frames = 0
			for _ in entry.frames do
				frames += 1
			end
			entry.frameCount = frames
			table.insert(list, entry)
		end
		table.sort(list, function(a, b)
			return a.frameCount * a.shown > b.frameCount * b.shown
		end)
		print(("UCEN %s billboards %d added %d over %d frames"):format(TAG, billboards, added, FRAMES))
		for index = 1, math.min(30, #list) do
			local entry = list[index]
			local props = {}
			for prop, count in entry.props do
				table.insert(props, { prop, count })
			end
			table.sort(props, function(a, b)
				return a[2] > b[2]
			end)
			local top = {}
			for k = 1, math.min(4, #props) do
				table.insert(top, props[k][1] .. "x" .. props[k][2])
			end
			print(
				("UCEN %s %s shown %d framesWritten %d writes %d %s"):format(
					TAG,
					entry.name,
					entry.shown,
					entry.frameCount,
					entry.writes,
					table.concat(top, ",")
				)
			)
			if index <= 5 then
				local insts = {}
				for key, count in entry.insts do
					table.insert(insts, { key, count })
				end
				table.sort(insts, function(a, b)
					return a[2] > b[2]
				end)
				for k = 1, math.min(8, #insts) do
					print(("UCEN %s   %s x%d"):format(TAG, insts[k][1], insts[k][2]))
				end
			end
		end
	end)
	print("UCEN " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
