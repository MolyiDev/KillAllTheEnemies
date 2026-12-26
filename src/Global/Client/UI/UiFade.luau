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
-- Pieces drawn through GroupKept stay up while this holds, the rest hidden (the tutorial's dark pod: the Decoy's card
-- taught where the HUD keeps it, its cooldown seen as the scene goes on): KeptShown is their Shown, IsKeptUp their IsUp.
UiFade.IsKept = vide.source(false)
UiFade.KeptShown = vide.source(1)
UiFade.IsKeptUp = vide.source(true)

-- What stands in the screen's lower middle and under the boss's bar (the Gold, the gun, the boss's shares) steps aside
-- for the emote wheel while the match goes on: 1 up, 0 gone, written by the wheel off its own clock.
UiFade.Middle = vide.source(1)

-- Linear 0 (gone) to 1 (up); Shown is it eased. The fade is one of UiClock's gestures (every HUD root, the crosshair
-- and the fire button are written with it, so it keeps the tier's rate), timed from its last step.
local progress = 1
local keptProgress = 1
local isFading = false
local lastAt = 0
-- Hidden by Cut: its content was never put in a fade.
local isCut = false

-- `content` in a screen-sized frame that fades with every screen's UI.
function UiFade.Group(content: { any }): { Instance }
	return Components.FadeGroup("Fade", UiFade.Shown, { Size = UDim2.fromScale(1, 1) }, content)
end

-- `content` in a screen-sized frame that fades with every screen's UI, but stays up while IsKept holds.
function UiFade.GroupKept(content: { any }): { Instance }
	return Components.FadeGroup("Fade", UiFade.KeptShown, { Size = UDim2.fromScale(1, 1) }, content)
end

-- Runs only while the fade moves; UiClock time counts a hitch as MAX_STEP, so a freeze never skips the fade.
local function step(at: number): boolean
	local dt = at - lastAt
	lastAt = at
	local isHidden = UiFade.IsHidden()
	local seconds = if isHidden then Tune.HIDE_SECONDS else Tune.SHOW_SECONDS
	progress = math.clamp(progress + (if isHidden then -dt else dt) / seconds, 0, 1)
	UiFade.Shown(progress * progress * (3 - 2 * progress))
	local isKeptHidden = isHidden and not UiFade.IsKept()
	keptProgress = math.clamp(
		keptProgress
			+ (if isKeptHidden then -dt else dt) / (if isKeptHidden then Tune.HIDE_SECONDS else Tune.SHOW_SECONDS),
		0,
		1
	)
	UiFade.KeptShown(keptProgress * keptProgress * (3 - 2 * keptProgress))
	local isKeptUp = keptProgress > 0
	if isKeptUp ~= UiFade.IsKeptUp() then UiFade.IsKeptUp(isKeptUp) end

	local isUp = progress > 0
	if isUp ~= UiFade.IsUp() then UiFade.IsUp(isUp) end
	local hasTouchControls = progress > 0.5
	if hasTouchControls ~= GuiService.TouchControlsEnabled then GuiService.TouchControlsEnabled = hasTouchControls end
	isFading = (if isHidden then progress > 0 else progress < 1)
		or (if isKeptHidden then keptProgress > 0 else keptProgress < 1)

	return isFading
end

local function wake()
	if isFading then return end
	isFading = true
	lastAt = UiClock.Now()
	UiClock.Wake(step)
end

function UiFade.SetHidden(isHidden: boolean)
	if isHidden == UiFade.IsHidden() then return end
	UiFade.IsHidden(isHidden)
	if isCut then
		isCut = false
		progress, keptProgress = 0, 0
		UiFade.Shown(0)
		UiFade.KeptShown(0)
	end
	wake()
end

-- Every screen's UI out, or back, at once, for a scene that begins on a cut and ends under black: a fade puts all of the
-- HUD in groups and takes it out again, and each way is a long frame (31 ms and 21 on a PC). SetHidden brings one cut
-- out back with its fade.
function UiFade.Cut(isHidden: boolean)
	if isHidden == UiFade.IsHidden() then return end
	if not isHidden and not isCut then
		UiFade.SetHidden(false)
		return
	end
	UiFade.IsHidden(isHidden)
	-- Part way through a fade, or with a piece kept up: the fade it is.
	if isHidden and (isFading or progress < 1 or UiFade.IsKept()) then
		wake()
		return
	end
	isCut = isHidden
	UiFade.IsUp(not isHidden)
	UiFade.IsKeptUp(not isHidden)
	GuiService.TouchControlsEnabled = not isHidden
end

-- The GroupKept pieces stay up (or come back) through a hide while `isKept`.
function UiFade.SetKept(isKept: boolean)
	if isKept == UiFade.IsKept() then return end
	UiFade.IsKept(isKept)
	wake()
end

return UiFade
