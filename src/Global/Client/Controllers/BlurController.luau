-- The one blur over the world, held by every screen that covers it (UI.md 5o). A BlurEffect never blurs the GUI, so
-- the HUD a screen pays into stays sharp.
local Lighting = game:GetService("Lighting")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)

local Tune = table.freeze({
	SIZE = 20,
	-- Eased on a sine in-out (UI.md 5o, "ease what is perceived").
	IN = TweenInfo.new(0.5, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
	OUT = TweenInfo.new(0.35, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut),
	-- What stands over a match that goes on under it (the emote wheel): the world is still played in, so it goes only a
	-- little soft, and at once.
	SOFT_SIZE = 9,
	SOFT = TweenInfo.new(0.14, Enum.EasingStyle.Sine, Enum.EasingDirection.Out),
})

local BlurController = {}

local reasons: { [string]: true } = {}
local isBlurred = false

local effect = Instance.new("BlurEffect")
effect.Name = "ScreenBlur"
-- On under the loading screen, where nobody sees it: a phone sets a first blur up in one long frame, else the first
-- screen's.
effect.Size = Tune.SIZE
effect.Parent = Lighting
local blurIn = TweenService:Create(effect, Tune.IN, { Size = Tune.SIZE })
local blurOut = TweenService:Create(effect, Tune.OUT, { Size = 0 })
local softIn = TweenService:Create(effect, Tune.SOFT, { Size = Tune.SOFT_SIZE })
local softOut = TweenService:Create(effect, Tune.SOFT, { Size = 0 })
local isSoft = false

-- The world is blurred while any reason holds it, so two screens handing over never let it clear between them.
function BlurController.SetBlurred(reason: string, isOn: boolean)
	reasons[reason] = if isOn then true else nil
	local shouldBlur = next(reasons) ~= nil
	if shouldBlur == isBlurred then return end
	isBlurred = shouldBlur

	if shouldBlur then
		effect.Enabled = true
		blurIn:Play()
	elseif isSoft then
		softIn:Play()
	else
		blurOut:Play()
	end
end

-- The world a little soft under something that does not cover it. A screen's own blur wins over it.
function BlurController.SetSoft(isOn: boolean)
	if isOn == isSoft then return end
	isSoft = isOn
	if isBlurred then return end
	if isOn then
		effect.Enabled = true
		softIn:Play()
	else
		softOut:Play()
	end
end

-- Whether a screen covers the world now.
function BlurController.IsBlurred(): boolean
	return isBlurred
end

-- Switched off once it has eased out, so no blur pass runs while nothing covers the world. Playing the other tween
-- cancels this one, which is not a completion.
local function cleared(playbackState: Enum.PlaybackState)
	if playbackState == Enum.PlaybackState.Completed then effect.Enabled = false end
end
blurOut.Completed:Connect(cleared)
softOut.Completed:Connect(cleared)

LoadingGate.OnLifted(function()
	if isBlurred or isSoft then return end
	effect.Size = 0
	effect.Enabled = false
end)

return BlurController
