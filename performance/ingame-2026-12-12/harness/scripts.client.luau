-- Where the client's Luau time goes (2026-12-12): ScriptProfilerService for SECONDS at 4 kHz, self time summed per
-- function (source:line name) and printed as SPROF lines, ms per second of play. Method: performance/18 (the player
-- first in every call, the JSON parsed with HttpService, durations in microseconds, self = total less children).
local HttpService = game:GetService("HttpService")
local Players = game:GetService("Players")
local ScriptProfilerService = game:GetService("ScriptProfilerService")

local SECONDS = __SECONDS__
local TAG = "__TAG__"

task.spawn(function()
	local ok, err = pcall(function()
		local player = Players.LocalPlayer
		local answer
		local connection = ScriptProfilerService.OnNewData:Connect(function(_, json)
			answer = json
		end)
		ScriptProfilerService:ClientStart(player, 4000)
		task.wait(SECONDS)
		ScriptProfilerService:ClientStop(player)
		ScriptProfilerService:ClientRequestData(player)
		local waited = 0
		while not answer and waited < 15 do
			waited += task.wait(0.2)
		end
		connection:Disconnect()
		if not answer then error("no data") end

		local data = HttpService:JSONDecode(answer)
		local functions = data.Functions
		-- A node's function is on its parent's edge to it: NodeIds[i] is reached by calling FunctionIds[i].
		local nodeFunction = {}
		for _, node in data.Nodes do
			for index, childId in node.NodeIds or {} do
				nodeFunction[childId] = node.FunctionIds[index]
			end
		end
		local selfUs, totalUs = {}, {}
		for nodeId, node in data.Nodes do
			local functionId = nodeFunction[nodeId]
			if not functionId then continue end
			local children = 0
			for _, childId in node.NodeIds or {} do
				local child = data.Nodes[childId]
				if child then
					children += child.TotalDuration
				end
			end
			selfUs[functionId] = (selfUs[functionId] or 0) + node.TotalDuration - children
			totalUs[functionId] = (totalUs[functionId] or 0) + node.TotalDuration
		end
		local function label(id: number): string
			local fn = functions[id]
			if not fn then return "?" .. id end
			local source = tostring(fn.Source or "?"):gsub("^.*%.([%w_]+%.[%w_]+)$", "%1")
			return ("%s:%s %s"):format(source, tostring(fn.Line or "?"), tostring(fn.Name or "?"))
		end
		local list = {}
		local sum = 0
		for id, us in selfUs do
			sum += us
			table.insert(list, { id, us })
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		print(("SPROF %s total %.2f ms/s over %d s"):format(TAG, sum / 1000 / SECONDS, SECONDS))
		for index = 1, math.min(__TOP__, #list) do
			local id, us = list[index][1], list[index][2]
			print(
				("SPROF %s self %.3f total %.3f %s"):format(
					TAG,
					us / 1000 / SECONDS,
					(totalUs[id] or 0) / 1000 / SECONDS,
					label(id)
				)
			)
		end
		-- Entry points: the first two levels under each category's root (the callbacks the engine runs), inclusive.
		local entries = {}
		local function walk(nodeId: number, depth: number, path: string)
			local node = data.Nodes[nodeId]
			if not node then return end
			local functionId = nodeFunction[nodeId]
			local name = if functionId then label(functionId) else "root"
			local here = if path == "" then name else path .. " > " .. name
			if depth >= 1 then entries[here] = (entries[here] or 0) + node.TotalDuration end
			if depth < 2 then
				for _, childId in node.NodeIds or {} do
					walk(childId, depth + 1, if depth == 0 then "" else here)
				end
			end
		end
		for _, category in data.Categories or {} do
			walk(category.NodeId, 0, "")
		end
		local entryList = {}
		for name, us in entries do
			table.insert(entryList, { name, us })
		end
		table.sort(entryList, function(a, b)
			return a[2] > b[2]
		end)
		for index = 1, math.min(__TOP__, #entryList) do
			print(("SPROF %s entry %.3f %s"):format(TAG, entryList[index][2] / 1000 / SECONDS, entryList[index][1]))
		end
		-- Under each callback named in FOCUS (a substring of its function's label), its callees to a few levels,
		-- summed by function along the path, inclusive ms a second.
		local FOCUS = { __FOCUS__ }
		local below = {}
		local function descend(nodeId: number, path: string, depth: number)
			local node = data.Nodes[nodeId]
			if not node or depth > 4 then return end
			for index, childId in node.NodeIds or {} do
				local child = data.Nodes[childId]
				if not child then continue end
				local here = path .. " > " .. label(node.FunctionIds[index])
				below[here] = (below[here] or 0) + child.TotalDuration
				descend(childId, here, depth + 1)
			end
		end
		for nodeId in data.Nodes do
			local functionId = nodeFunction[nodeId]
			if not functionId then continue end
			local name = label(functionId)
			for _, focus in FOCUS do
				if name:find(focus, 1, true) then descend(nodeId, name, 1) end
			end
		end
		-- Direct callees of every FOCUS node, summed by callee wherever the focus was called from.
		local direct = {}
		for nodeId, node in data.Nodes do
			local functionId = nodeFunction[nodeId]
			if not functionId then continue end
			local name = label(functionId)
			local isFocus = false
			for _, focus in FOCUS do
				if name:find(focus, 1, true) then isFocus = true end
			end
			if not isFocus then continue end
			for index, childId in node.NodeIds or {} do
				local child = data.Nodes[childId]
				if child then
					local key = label(node.FunctionIds[index])
					direct[key] = (direct[key] or 0) + child.TotalDuration
				end
			end
		end
		local directList = {}
		for key, us in direct do
			table.insert(directList, { key, us })
		end
		table.sort(directList, function(a, b)
			return a[2] > b[2]
		end)
		for index = 1, math.min(40, #directList) do
			print(("SPROF %s callee %.2f %s"):format(TAG, directList[index][2] / 1000 / SECONDS, directList[index][1]))
		end
		local belowList = {}
		for path, us in below do
			if us / 1000 / SECONDS >= 0.3 then table.insert(belowList, { path, us }) end
		end
		table.sort(belowList, function(a, b)
			return a[1] < b[1]
		end)
		for _, row in belowList do
			print(("SPROF %s tree %.2f %s"):format(TAG, row[2] / 1000 / SECONDS, row[1]))
		end
	end)
	print("SPROF " .. TAG .. " DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
