-- What each GUI root costs to draw (2026-12-12): LibMP windows of the engine's 2D work (Prepare2dWindow, Pass2d,
-- fillGuiVertices, layouts, the UI pass) with everything up, then with one ScreenGui switched off at a time (put back
-- after each). Only the roots named in ROOTS.
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")

local FRAMES = 120
local ROOTS = { "Hud", "HudLive", "HudItems", "HudAbilities", "HudGold", "FloatingNumbers", "Crosshair" }
local NAMES = {
	Prepare2dWindow = true,
	["Pass2d/PlayerGui"] = true,
	fillGuiVertices = true,
	UpdateUILayouts = true,
	UI = true,
	["UITextureRenderer::compositeUITextures"] = true,
}

local function window(): number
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
	local names, sum = {}, 0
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
		if NAMES[name] then
			sum += (state:Timestamp() - entered:EnterTimestamp()) * tick
		end
	end
	iterator:Dispose()
	session:Dispose()
	return sum / (maxId - minId + 1)
end

task.spawn(function()
	local ok, err = pcall(function()
		local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")
		local base = window()
		print(("UIROOT all-up %.3f ms"):format(base))
		for _, name in ROOTS do
			local gui = playerGui:FindFirstChild(name)
			if not gui or not gui:IsA("ScreenGui") or not gui.Enabled then
				print("UIROOT " .. name .. " absent or off")
				continue
			end
			gui.Enabled = false
			for _ = 1, 10 do
				RunService.RenderStepped:Wait()
			end
			local without = window()
			gui.Enabled = true
			print(("UIROOT %s costs %.3f ms (%.3f without)"):format(name, base - without, without))
		end
		print(("UIROOT all-up again %.3f ms"):format(window()))
	end)
	print("UIROOT DONE " .. tostring(ok) .. " " .. tostring(err))
end)

return "started"
