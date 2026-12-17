--!strict
-- Every screen's UI giving way to a cutscene as one (a boss's intro): `Shown` runs from 1 (up) to 0 (gone) while
-- `SetHidden(true)` holds, and back after. Each ScreenGui wraps its content in `Group`, so nothing is drawn through a
-- CanvasGroup at rest, and takes `IsUp` as its Enabled. Roblox's own stick and jump button cannot fade: they go and come
-- back halfway through.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local UiFade = {}

local Tune = table.freeze({
	HIDE_SECONDS = 0.5,
	SHOW_SECONDS = 0.6,
})

UiFade.Shown = vide.source(1)
-- Anything left to draw. Set only as it flips, so an Enabled bound to it is not rewritten every frame of the fade.
UiFade.IsUp = vide.source(true)
-- What was last asked for, for a piece with its own way out (a top bar icon stepping aside).
UiFade.IsHidden = vide.source(false)

-- Linear 0 (gone) to 1 (up); Shown is it eased. The fade is one of UiClock's gestures (every HUD root, the crosshair
-- and the fire button are written with it, so it keeps the tier's rate), timed from its last step.
local progress = 1
local isFading = false
local lastAt = 0

-- `content` in a screen-sized frame that fades with every screen's UI.
function UiFade.Group(content: { any }): { Instance }
	return Components.FadeGroup("Fade", UiFade.Shown, { Size = UDim2.fromScale(1, 1) }, content)
end

-- Runs only while the fade moves; UiClock time counts a hitch as MAX_STEP, so a freeze never skips the fade.
local function step(at: number): boolean
	local dt = at - lastAt
	lastAt = at
	local isHidden = UiFade.IsHidden()
	local seconds = if isHidden then Tune.HIDE_SECONDS else Tune.SHOW_SECONDS
	progress = math.clamp(progress + (if isHidden then -dt else dt) / seconds, 0, 1)
	UiFade.Shown(progress * progress * (3 - 2 * progress))

	local isUp = progress > 0
	if isUp ~= UiFade.IsUp() then UiFade.IsUp(isUp) end
	local hasTouchControls = progress > 0.5
	if hasTouchControls ~= GuiService.TouchControlsEnabled then GuiService.TouchControlsEnabled = hasTouchControls end
	isFading = if isHidden then progress > 0 else progress < 1

	return isFading
end

function UiFade.SetHidden(isHidden: boolean)
	if isHidden == UiFade.IsHidden() then return end
	UiFade.IsHidden(isHidden)
	if isFading then return end
	isFading = true
	lastAt = UiClock.Now()
	UiClock.Wake(step)
end

return UiFade
