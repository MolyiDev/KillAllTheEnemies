-- The letterbox's bars in a scene whose lines are spoken in its bottom bar (UI/Radio): never lower than
-- the line needs, so neither the speaker's face nor the words leave the bar. On a phone the face keeps whole px and is
-- taller than a tenth of the screen. The sizes the line is drawn at in a bar are here, for the bars and the line both.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local sceneBar = {}

-- Px at 1080, scaled by Theme.HudScale: the words, a row (its letters and their block under them) as a share of them,
-- and the most rows a bar holds.
sceneBar.TEXT = 40
sceneBar.LINE_HEIGHT = 1.3
sceneBar.ROWS = 2
-- A face is 32 x 24 of its pixels, each this many screen px at 1080.
sceneBar.PORTRAIT = Vector2.new(32, 24)
sceneBar.PORTRAIT_PIXEL = 4
-- Clear over and under the face, and the rows (a letter stamps in from over its place, bigger).
local MARGIN = 10

local camera = Workspace.CurrentCamera
local screenHeight = vide.source(camera.ViewportSize.Y)
camera:GetPropertyChangedSignal("ViewportSize"):Connect(function()
	screenHeight(camera.ViewportSize.Y)
end)

-- A face's pixel in screen px, `design` at 1080: whole, so it stays square, and never under 2.
function sceneBar.FacePixel(design: number, scale: number): number
	return math.max(2, math.round(design * scale))
end

-- The least a bar can be on a screen `height` px tall, in px: a face or its rows, with their margins.
function sceneBar.Least(height: number): number
	local scale = Theme.HudScale(height)
	local face = sceneBar.PORTRAIT.Y * sceneBar.FacePixel(sceneBar.PORTRAIT_PIXEL, scale)
	local row = math.round(math.round(sceneBar.TEXT * scale) * sceneBar.LINE_HEIGHT)
	return math.max(face, sceneBar.ROWS * row) + 2 * math.round(MARGIN * scale)
end

-- A letterbox's bar, `share` of the screen's height, as it has to be drawn on this screen (a share too). Reactive.
function sceneBar.Share(share: number): number
	local height = screenHeight()
	if height <= 0 then return share end
	return math.max(share, sceneBar.Least(height) / height)
end

return sceneBar
