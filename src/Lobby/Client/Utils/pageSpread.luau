-- How far past his 1920 the lobby's pages reach on each side, in their design px: a page's 1920 x 1080 is fitted to
-- the screen's height, so on a screen wider than 16:9 (a phone is about 2.2:1) the sides are left empty, and the side
-- panels stand that much further out (as Survive a Million Monkeys' do). Measured in the safe area the pages draw in
-- (DeviceSafeInsets), so a panel never goes under a notch.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local vide = require(ReplicatedStorage.Packages.vide)

local camera = Workspace.CurrentCamera
local player = Players.LocalPlayer

local DESIGN = Vector2.new(1920, 1080)

local pageSpread = {}

-- Design px each side.
pageSpread.Spread = vide.source(0)

-- An empty gui in the pages' safe area, read for its width (nil where there is no PlayerGui, as in a story).
local probe: ScreenGui? = nil

local function update()
	local viewport = camera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end

	local scale = math.min(viewport.Y / DESIGN.Y, viewport.X / DESIGN.X)
	local width = if probe and probe.AbsoluteSize.X > 0 then probe.AbsoluteSize.X else viewport.X
	local spread = math.max(0, math.floor((width / scale - DESIGN.X) / 2))
	if pageSpread.Spread() ~= spread then pageSpread.Spread(spread) end
end

local playerGui = if player then player:FindFirstChildOfClass("PlayerGui") else nil
if playerGui then
	local gui = Instance.new("ScreenGui")
	gui.Name = "PageSpread"
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets
	gui.Parent = playerGui
	probe = gui
	gui:GetPropertyChangedSignal("AbsoluteSize"):Connect(update)
end
camera:GetPropertyChangedSignal("ViewportSize"):Connect(update)
update()

return pageSpread
