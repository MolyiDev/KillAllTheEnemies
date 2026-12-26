--!nonstrict
-- The screen as a HUD laid out at Theme.HudScale has it, in vide sources: its size and Roblox's top bar in the HUD's
-- own px. Below the scale's floor the screen is shorter than the design's 1080, and in a small window or on a phone
-- Roblox's buttons reach far over its top left: a tall panel asks here where it may start and how much room it has.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local HudScreen = {}

-- Under the bar, for a panel's brackets.
local CLEAR = 16

HudScreen.Scale = vide.source(1)
HudScreen.Size = vide.source(Vector2.new(1920, Theme.DESIGN_HEIGHT))
-- Where Roblox's buttons end across, and the bar down.
HudScreen.Bar = vide.source(Vector2.zero)

-- The size of a frame filling the screen under a UIScale at Scale. Reactive.
function HudScreen.Fill(): UDim2
	local scale = HudScreen.Scale()
	return UDim2.fromScale(1 / scale, 1 / scale)
end

-- The highest a piece may start whose left edge is `left` px in: under Roblox's buttons where it would reach them, else
-- `least`. Reactive.
function HudScreen.Top(left: number, least: number): number
	local bar = HudScreen.Bar()
	return if left < bar.X + CLEAR then math.max(least, bar.Y + CLEAR) else least
end

-- The scale of a panel `size` px standing in the screen's middle at `scale` (screen px a design px) at most: smaller
-- where it would run past the screen, or under Roblox's buttons.
function HudScreen.FitMiddle(size: Vector2, scale: number): number
	local viewport = Workspace.CurrentCamera.ViewportSize
	local inset = GuiService.TopbarInset
	local fitted = math.min(scale, viewport.Y / (size.Y + 2 * CLEAR))
	local left = (viewport.X - size.X * fitted) / 2
	if left < inset.Min.X then fitted = math.min(fitted, (viewport.Y - 2 * inset.Max.Y) / size.Y) end
	return math.max(fitted, 0.01)
end

local function read()
	local viewport = Workspace.CurrentCamera.ViewportSize
	if viewport.X <= 0 or viewport.Y <= 0 then return end
	local scale = Theme.HudScale(viewport.Y)
	local inset = GuiService.TopbarInset
	vide.batch(function()
		HudScreen.Scale(scale)
		HudScreen.Size(viewport / scale)
		HudScreen.Bar(Vector2.new(inset.Min.X, inset.Max.Y) / scale)
	end)
end
read()
Theme.OnScreenChanged(read)

return HudScreen
