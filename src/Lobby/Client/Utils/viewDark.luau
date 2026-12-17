-- The view cut in the dark: the world goes dark, the camera is moved while nothing shows, and the light comes back on
-- where it stands then. Every jump the lobby's camera makes (onto a pad from across the place, to the mission map and
-- back) goes through here, so a cut is never seen and the view never flies through a wall to get somewhere.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local Tune = table.freeze({
	-- Seconds to the dark, in it (the frames the camera takes to move), and out of it.
	IN = 0.2,
	HOLD = 0.06,
	OUT = 0.4,
	-- Over the world and under every screen.
	DISPLAY_ORDER = 3,
})

local viewDark = {}

viewDark.IN_SECONDS = Tune.IN

local cover: Frame? = nil
-- What is done at full dark, in the order it was asked; how dark it is (0 to 1); and when the light may come back.
local swaps: { () -> () } = {}
local share = 0
local heldUntil = -math.huge
local lastAt = 0

local function coverOf(): Frame
	if cover then return cover end
	local gui = Instance.new("ScreenGui")
	gui.Name = "ViewDark"
	gui.ResetOnSpawn = false
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.DisplayOrder = Tune.DISPLAY_ORDER
	gui.Enabled = false
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(1, 1)
	frame.BackgroundColor3 = Color3.new()
	frame.BorderSizePixel = 0
	frame.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	cover = frame
	return frame
end

local stir = UiClock.Motion(function(now: number): number
	local dt = now - lastAt
	lastAt = now
	if #swaps > 0 then
		share = math.min(share + dt / Tune.IN, 1)
		if share >= 1 then
			local due = swaps
			swaps = {}
			heldUntil = now + Tune.HOLD
			for _, swap in due do
				swap()
			end
		end
	elseif now >= heldUntil then
		share = math.max(share - dt / Tune.OUT, 0)
	end

	local frame = coverOf()
	frame.BackgroundTransparency = 1 - share * share * (3 - 2 * share)
	local gui = frame.Parent :: ScreenGui
	gui.Enabled = share > 0
	return share
end)

-- Whether the dark is coming: what is asked now is done in the same one.
function viewDark.IsComing(): boolean
	return #swaps > 0
end

-- Goes dark, calls `swap` there, and comes back.
function viewDark.Cut(swap: () -> ())
	local now = UiClock.Now()
	if share == 0 and #swaps == 0 then lastAt = now end
	swaps[#swaps + 1] = swap
	stir(now + Tune.IN + Tune.HOLD + Tune.OUT + 0.1)
end

return viewDark
