-- Run through the Studio MCP's execute_luau on the Server during a playtest: profiles the first player's client with
-- ScriptProfilerService (the Developer Console's Script Profiler) and gives ms a frame for each per-frame callback
-- (script > its first function) and each function's self time. Calibrated: a RenderStepped burning 1 ms a frame read
-- 1.09. The MicroProfiler names every client script "Script_Client" (one entry script requires them all); this names
-- the module and line. ScriptProfilerService is PluginSecurity: the MCP's execute_luau can call it.
local SECONDS, TOP = 12, 30
local SPS = game:GetService("ScriptProfilerService")
local player = game:GetService("Players"):GetPlayers()[1]
local got
local connection = SPS.OnNewData:Connect(function(_, json)
	got = json
end)
SPS:ClientStart(player, 2000)
task.wait(SECONDS)
SPS:ClientRequestData(player)
local startedAt = os.clock()
while not got and os.clock() - startedAt < 15 do
	task.wait(0.2)
end
SPS:ClientStop(player)
connection:Disconnect()

local data = SPS:DeserializeJSON(got)
local nodes, fns = data.Nodes, data.Functions
local function short(source)
	return (
		(source or "?")
			:gsub("^Players%.[^%.]+%.PlayerScripts%.", "")
			:gsub("^ReplicatedStorage%.", "RS.")
			:gsub("^StarterPlayer%.StarterPlayerScripts%.", "")
			:gsub("Controllers%.", "")
	)
end
local byCallback, bySelf = {}, {}
local total = 0
local function walk(nodeId, depth, rootKey)
	local node = nodes[nodeId]
	if not node.Children then return end
	for fid, cid in node.Children do
		local fn, child = fns[fid], nodes[cid]
		local key = short(fn.Source) .. ":" .. tostring(fn.Name) .. ":" .. tostring(fn.Line)
		bySelf[key] = (bySelf[key] or 0) + child.Duration
		if depth == 1 then
			local callback = rootKey .. " > " .. key
			byCallback[callback] = (byCallback[callback] or 0) + child.TotalDuration
		end
		walk(cid, depth + 1, if depth == 0 then tostring(fn.Name) else rootKey)
	end
end
for _, category in data.Categories do
	total += nodes[category.NodeId].TotalDuration
	walk(category.NodeId, 0, category.Name)
end

local out = { string.format("TOTAL %.3f ms a frame", total) }
local function top(map, label)
	local list = {}
	for name, value in map do
		table.insert(list, { name, value })
	end
	table.sort(list, function(a, b)
		return a[2] > b[2]
	end)
	table.insert(out, "== " .. label)
	for index = 1, math.min(TOP, #list) do
		table.insert(out, string.format("%6.3f %s", list[index][2], list[index][1]))
	end
end
top(byCallback, "inclusive, each callback")
top(bySelf, "self, each function")
return table.concat(out, "\n")
