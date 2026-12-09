-- The cosmetics locker's cost a change (2026-12-08): what Studio's own MicroProfiler (LibMP) records while the locker
-- answers looks worn. Paste into the Studio MCP's execute_luau on a Lobby playtest's Client with the classes screen up
-- on COSMETICS, then read the PROBE lines with the reader at the bottom after ~15 s.
--
-- How it must be run (each one cost a wrong reading first):
-- - The input tools cannot reach the client while a bench thread runs there ("Target is not reachable"), so the bench
--   makes the changes itself: it sends the locker's own request (Equipment.Dress, through this copy of NetworkMeta),
--   and the server's answer runs the real EquipmentController's handler, grids and stage (labelled LockerLooks,
--   LockerGrids, LockerDress), as a press does. Count the answers (this copy's own listener) before trusting the
--   timings: the first run's window held 1 of 8.
-- - The rules of fastcluster-probe.luau hold: Studio in front, the bench in a task.spawn, the profiler's memory raised.
-- - A timer's exclusive time worked out from the stack depths mixes threads: read each timer's worst entry (inclusive)
--   and the labels instead.
--
-- Measured: before, one answer ran 80 ms in Script_NetworkMeta (a 118 ms frame): every answer wrote new owned tables,
-- which built the six ITEMS grids again, and an ADJUST step put the look on again (clone and repaint). After writing a
-- source only when its bytes change and moving an adjusted look in place (equipmentPieces.Readjust), 6 answers:
-- LockerLooks 6.9 ms worst (3.1 average), LockerDress 2.6 ms worst, no grid built, the worst frame's main thread 7.5 ms.
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FRAMES = 330
-- A change every STEP frames: a look on, moved, painted, another, ...
local STEP = 45

task.spawn(function()
	local ok, err = pcall(function()
		local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
		local EquipmentCore = require(ReplicatedStorage.GlobalShared.Core.EquipmentCore)
		local ColorsCore = require(ReplicatedStorage.GlobalShared.Core.ColorsCore)
		local answers = 0
		NetworkMeta.Server.Equipment.Looks.On(function()
			answers += 1
		end)
		-- The Witch Hat's and the Horns' look Ids (EquipmentCore.LOOK_IDS past their cosmetic Ids).
		local hat, horns = 132, 140
		local function dress(head: number, height: number, top: Color3?)
			local worn = EquipmentCore.EmptyDress()
			worn.Slots.Head1 = head
			if head == hat then
				worn.Paints[hat] =
					{ if top then ColorsCore.Flat(top) else ColorsCore.OWN, ColorsCore.OWN, ColorsCore.OWN }
			end
			worn.Adjusts[head] = { height, 50, 50, 50, 50 }
			local bytes = {}
			EquipmentCore.PackDress(worn, bytes)
			NetworkMeta.Client.Equipment.Dress.Fire(bytes)
		end
		local steps = {
			function()
				dress(horns, 50, nil)
			end,
			function()
				dress(hat, 50, nil)
			end,
			function()
				dress(hat, 75, nil)
			end,
			function()
				dress(hat, 75, Color3.fromRGB(200, 40, 120))
			end,
			function()
				dress(horns, 60, nil)
			end,
			function()
				dress(hat, 50, Color3.fromRGB(40, 200, 220))
			end,
		}

		local LibMP = (require :: any)("@rbx/LibMP")
		local control = LibMP.Control
		control:SetMemTargetMB(300)
		control:EnableProfiler(true)
		control:EnableCapture(true)
		control:SetFrameLimit(FRAMES + 16)
		for f = 1, FRAMES + 12 do
			RunService.RenderStepped:Wait()
			if f % STEP == 0 and f // STEP <= #steps then steps[f // STEP]() end
		end
		control:CaptureToSlotSync(1)
		local session = LibMP.Session.OpenFromSlot(1)
		local tick = session:FetchGlobalDesc().TickToMsCpu
		local maxId = session:GetFrameIdMax() - 1
		local minId = math.max(maxId - FRAMES + 1, session:GetFrameIdMin())
		local names, worst, total, count = {}, {}, {}, {}
		local iterator = session:CreateLogIterator()
		iterator:Configure({ SkipGpuThreads = true, SkipEvents = true })
		local state = iterator:GetState()
		iterator:RewindTo(minId, maxId)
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
				name = if desc then desc.TimerName else "?"
				names[id] = name
			end
			local ms = (state:Timestamp() - entered:EnterTimestamp()) * tick
			if ms > (worst[name] or 0) then worst[name] = ms end
			total[name] = (total[name] or 0) + ms
			count[name] = (count[name] or 0) + 1
		end
		iterator:Dispose()
		session:Dispose()
		control:EnableCapture(false)
		control:EnableProfiler(false)

		local list = {}
		for name, ms in worst do
			if name ~= "Sleep" then table.insert(list, { name, ms }) end
		end
		table.sort(list, function(a, b)
			return a[2] > b[2]
		end)
		local parts = {}
		for index = 1, math.min(16, #list) do
			table.insert(parts, ("%s %.1f"):format(list[index][1], list[index][2]))
		end
		print("PROBE answers " .. tostring(answers))
		print("PROBE worst: " .. table.concat(parts, " | "))
		for _, name in { "LockerLooks", "LockerDress", "LockerGrids", "OutfitPicture", "Thread (FG)" } do
			print(
				("PROBE %s: %d entries, worst %.2f ms, total %.1f ms"):format(
					name,
					count[name] or 0,
					worst[name] or 0,
					total[name] or 0
				)
			)
		end
	end)
	print("PROBE DONE " .. tostring(ok) .. " " .. tostring(err))
end)

--[[ The reader, in its own execute_luau call (never waits):
local lines = {}
for _, entry in game:GetService("LogService"):GetLogHistory() do
	if entry.message:find("^PROBE") then table.insert(lines, entry.message) end
end
return table.concat(lines, "\n")
]]
