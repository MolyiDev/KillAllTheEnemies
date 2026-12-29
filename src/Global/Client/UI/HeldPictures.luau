-- Pictures kept ready to be drawn. Fetching one ahead is not enough: the engine has a picture ready only while something on
-- the screen draws it (measured in Studio, 2026-12-26: fetched and let go, or on a hidden label, it is missing for its first
-- 0.4 s; on a phone whose map is loading too, for 8 to 10), and only as sharp as it is drawn large (at 4 px a side they came
-- up blurred, 4 s on the phone). So each is drawn at the size it is about to be needed at, too faint to be seen, in a
-- ScreenGui of its own that stays on through scenes and hidden HUDs, and through a window of CELL px: any number of them
-- fits on any screen, where one off its foot is never ready (whole, two rows of them were a phone's screen; seen through
-- 2 px, they were in and sharp from their first frame: the A13, 2026-12-29). Held for a moment about to come, then let
-- go: a page of the icons takes a phone's memory for as long as it is held.
local Players = game:GetService("Players")

local HeldPictures = {}

local FAINT = 0.99
local CELL = 2
-- A page of the icons holds 4 by 4, so a HUD's icon of about 70 px is drawn as sharp as its page this wide.
HeldPictures.HUD = 288

local gui: ScreenGui? = nil

local function guiOf(): ScreenGui
	if gui then return gui end
	local new = Instance.new("ScreenGui")
	new.Name = "HeldPictures"
	new.ResetOnSpawn = false
	new.DisplayOrder = -100
	new.IgnoreGuiInset = true
	-- Side by side: one over another, a dozen faint ones would be seen.
	local row = Instance.new("UIListLayout")
	row.FillDirection = Enum.FillDirection.Horizontal
	row.Wraps = true
	row.Parent = new
	new.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	gui = new
	return new
end

-- Holds `images` (content ids), each once, as sharp as they are drawn whole at `side` px of the screen.
function HeldPictures.Hold(images: { string }, side: number): { ImageLabel }
	local seen, labels = {}, {}
	for _, image in images do
		if seen[image] then continue end
		seen[image] = true
		local window = Instance.new("Frame")
		window.Size = UDim2.fromOffset(CELL, CELL)
		window.BackgroundTransparency = 1
		window.ClipsDescendants = true
		local label = Instance.new("ImageLabel")
		label.AnchorPoint = Vector2.new(0.5, 0.5)
		label.Position = UDim2.fromScale(0.5, 0.5)
		label.Size = UDim2.fromOffset(side, side)
		label.BackgroundTransparency = 1
		label.ImageTransparency = FAINT
		label.Image = image
		label.Parent = window
		window.Parent = guiOf()
		table.insert(labels, label)
	end
	return labels
end

-- Whether every one held is ready to be drawn.
function HeldPictures.IsReady(labels: { ImageLabel }): boolean
	for _, label in labels do
		if not label.IsLoaded then return false end
	end
	return true
end

function HeldPictures.LetGo(labels: { ImageLabel })
	for _, label in labels do
		(label.Parent :: Instance):Destroy()
	end
	table.clear(labels)
end

return HeldPictures
