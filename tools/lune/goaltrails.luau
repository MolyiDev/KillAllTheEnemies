-- Headless check of the arrows to all a run asks for at once (Client/Utils/goalGuide and podGuide, the real files, over
-- a built map): players walk, shoot and stand about with two crystals standing, and an event's thing or the upgrade pod
-- beside them. Keep at 0:
--   missing   a thing that stands and is not reached with no arrows of its own nor the start of its way under another's
--   over      two trails' arrows lying over each other
--   blinks    a trail gone and back within a second of a player who shoots, stands or walks on
-- Prints what a frame writes with one, two and three trails out. Run after changing either file:
--
--   lune run tools/lune/goaltrails.luau "$PWD" <map.rbxm>
local process = require("@lune/process")
local roblox = require("@lune/roblox")
local H = require("./harness")(process.args[1])
local floorsOf = require("../maps/floors")

local Vector3 = roblox.Vector3
local ArenaCore = H.require("ReplicatedStorage/Shared/Core/ArenaCore")
local nav = floorsOf.Of(H, floorsOf.Read(process.args[2])).Nav
ArenaCore.Nav = nav
local FLAT = Vector3.new(1, 0, 1)
local DT = 1 / 30
local RUNS = tonumber(process.env.RUNS) or 12
local SECONDS = 14

-- Everything made is counted as it is written.
local writes = 0
local arrows = {}
local function newInstance(class: string)
	local store = { ClassName = class }
	local made = setmetatable({}, {
		__index = store,
		__newindex = function(_, key, value)
			store[key] = value
			writes += 1
		end,
	})
	if class == "Part" then table.insert(arrows, made) end
	return made
end
H.Env.Instance = { new = newInstance }
for _, name in { "ColorSequence", "NumberSequence", "NumberSequenceKeypoint" } do
	H.Env[name] = (roblox :: any)[name]
end

local clock = 100
H.Os = setmetatable({
	clock = function()
		return clock
	end,
}, { __index = os })
local moved = 0
local terrain = {}
H.StubService("Workspace", {
	Terrain = terrain,
	FindFirstChild = function()
		return nil
	end,
	BulkMoveTo = function(_, parts, frames)
		moved += #parts
		for index, part in parts do
			local store = getmetatable(part).__index
			store.CFrame = frames[index]
		end
	end,
})
local waves, heard = 0, 0
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/fxBudget", { Emit = function() end })
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/voxels", { Dress = function() end })
H.Stub("StarterPlayer/StarterPlayerScripts/GlobalClient/Utils/frameLabel", function(_, fn)
	return fn
end)
H.Stub("StarterPlayer/StarterPlayerScripts/Client/Utils/siegeFx", {
	Wave = function()
		waves += 1
	end,
	Glints = function() end,
})
H.Stub("ReplicatedStorage/GlobalShared/Core/SoundsCore", {
	PlayFlatNamed = function()
		heard += 1
	end,
})
H.Stub("ReplicatedStorage/GlobalShared/Utils/sightCast", function(origin)
	return { Position = Vector3.new(origin.X, origin.Y - 2.5, origin.Z), Normal = Vector3.yAxis }, 2.5
end)
local steps = {}
H.StubService("RunService", {
	PreRender = {
		Connect = function(_, fn)
			steps[fn] = true
			return {
				Disconnect = function()
					steps[fn] = nil
				end,
			}
		end,
	},
})
local navRoute = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/navRoute")
local podGuide = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/podGuide")
local goalGuide = H.require("StarterPlayer/StarterPlayerScripts/Client/Utils/goalGuide")

local random = H.Random.new(tonumber(process.env.SEED) or 5)
local function pointOf(node: number)
	local x, z = ArenaCore.NodeXZ(nav, node)
	return Vector3.new(x, ArenaCore.NodeHeight(nav, node), z)
end
-- The biggest piece of floor walked all through.
local open = {}
for try = 1, 6 do
	local hub = navRoute.New(pointOf(nav.NodeCount * try // 7))
	navRoute.Step(hub, math.huge)
	local reached = {}
	for node = 0, nav.NodeCount - 1 do
		if navRoute.Far(hub, pointOf(node)) then table.insert(reached, node) end
	end
	if #reached > #open then open = reached end
end
local function anywhere()
	return pointOf(open[random:NextInteger(1, #open)])
end

local feet = Vector3.zero
goalGuide.Context.RootOf = function()
	return { Position = feet + Vector3.yAxis * 3 }
end
local crystals = goalGuide.New({ Priority = goalGuide.EPriority.Mission, Until = "Struck" })
local other = goalGuide.New({ Priority = goalGuide.EPriority.Pod, Until = "Near" })

-- What a way and its arrows are now, by the thing.
local function countOf(guide): number
	local count = 0
	for _ in guide.Slots do
		count += 1
	end
	return count
end

local faults = { missing = 0, over = 0, blinks = 0 }
local spent = { { 0, 0, 0, 0 }, { 0, 0, 0, 0 }, { 0, 0, 0, 0 } }
for run = 1, RUNS do
	local things = {}
	local function thing(goal, name, stop)
		local at
		repeat
			at = anywhere()
			local isClear = (at - feet).Magnitude > 30
			for _, one in things do
				if (one.At - at).Magnitude < 45 then isClear = false end
			end
		until isClear
		table.insert(things, { Goal = goal, Name = name, At = at, Stop = stop, GoneAt = nil, HadAt = nil })
	end
	feet = anywhere()
	thing(crystals, 1, 12)
	thing(crystals, 2, 12)
	if run % 3 ~= 0 then thing(other, "Pod", 10) end
	for _, one in things do
		goalGuide.Stand(one.Goal, one.Name, one.At, one.Stop, 18, one.At + Vector3.yAxis * 5)
	end
	local aim = things[run % #things + 1]
	local corners = {}
	local own = navRoute.New(aim.At)
	navRoute.Step(own, math.huge)
	local startAt = clock
	local overFor = 0
	while clock - startAt < SECONDS do
		clock += DT
		local age = clock - startAt
		-- They stand and shoot whichever it is for a moment, then walk to one, shooting.
		if age > 4 then
			navRoute.Follow(own, feet, corners)
			local way = ((corners[1] or aim.At) - feet) * FLAT
			if way.Magnitude > (if corners[1] then 0.5 else aim.Stop - 3) then
				feet += way.Unit * math.min(16 * DT, way.Magnitude)
				feet = Vector3.new(feet.X, navRoute.FloorAt(feet) or feet.Y, feet.Z)
			end
		end
		if age > 1.5 and math.floor(age * 4) % 3 == 0 then goalGuide.Struck(crystals, 1) end
		local wasWrites, wasMoved, from = writes, moved, os.clock()
		for fn in table.clone(steps) do
			fn(DT)
		end
		local took = os.clock() - from
		local row = podGuide.Row
		if age < 1 then continue end
		if #row > 0 then
			local sum = spent[#row]
			sum[1] += 1
			sum[2] += writes - wasWrites
			sum[3] += moved - wasMoved
			sum[4] += took
		end

		for _, one in things do
			local spot = one.Goal.Spots[one.Name]
			local isBy = ((one.At - feet) * FLAT).Magnitude < one.Stop + 7
			local guide = spot.Trail
			local isOut = guide ~= nil and guide.IsShown and countOf(guide) > 0
			-- Its way runs under another's, whole or as far as a trail lies: that one's arrows lead there meanwhile.
			local isUnder = guide ~= nil
				and guide.IsShown
				and (guide.PartsAt <= 0 or guide.PartsAt < guide.Path.Length - 20)
			if not isOut and not isBy and not isUnder then
				faults.missing += 1
				one.GoneAt = one.GoneAt or clock
			end
			if isOut then
				if one.GoneAt and clock - one.GoneAt < 1 then
					faults.blinks += 1
					if process.env.SHOW then
						print("blink", run, age, one.Name, #row, guide.PartsAt, guide.Path.Length)
					end
				end
				one.GoneAt = nil
			end
		end
		local isOver = false
		for index, guide in row do
			for before = 1, index - 1 do
				for _, slot in guide.Slots do
					if not slot.At or clock < slot.ArriveAt then continue end
					for _, theirs in row[before].Slots do
						if not theirs.At or clock < theirs.ArriveAt then continue end
						if ((slot.At - theirs.At) * FLAT).Magnitude < 3 and clock - slot.ArriveAt > 0.3 then
							isOver = true
						end
					end
				end
			end
		end
		-- Two change places in a moment, one easing off as the other comes in.
		overFor = if isOver then overFor + DT else 0
		if overFor > 0.3 then
			faults.over += 1
		end
	end
	for _, one in things do
		goalGuide.Drop(one.Goal, one.Name, true)
	end
	for _ = 1, 60 do
		clock += DT
		for fn in table.clone(steps) do
			fn(DT)
		end
	end
	if next(steps) then
		faults.missing += 1
		print("  still stepping with nothing left, run", run)
	end
end

print(`{RUNS} runs, {#arrows} arrows ever made, {waves} rings, {heard} calls heard`)
for count, sum in spent do
	if sum[1] == 0 then continue end
	print(
		string.format(
			"  %d out: %.1f property writes and %.1f parts moved a frame, %.3f ms (lune, no native code)",
			count,
			sum[2] / sum[1],
			sum[3] / sum[1],
			sum[4] / sum[1] * 1000
		)
	)
end
local total = 0
for _, name in { "missing", "over", "blinks" } do
	total += faults[name]
	print(string.format("  %-8s %d", name, faults[name]))
end
if total > 0 then process.exit(1) end
