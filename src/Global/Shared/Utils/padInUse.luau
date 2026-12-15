-- Whether the player is on a gamepad: what every pad reader asks (the camera's lock, the HUD's key pictures, the pad's
-- selection), never PreferredInput itself. A pad only plugged in is the preferred input from the join until a key is
-- pressed, so a mouse player would start on the pad: it counts once it has been touched, or from the start where there
-- is no keyboard (a console). Client only.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Signal = require(ReplicatedStorage.Packages.Signal)

local padInUse = {}

padInUse.OnChanged = Signal.new() :: Signal.Signal<boolean>

local isInUse = false

function padInUse.Get(): boolean
	return isInUse
end

-- Once touched, the pad stays in use while it is the preferred input: the mouse only brushed does not put it down.
local function refresh()
	local isNowInUse = UserInputService.PreferredInput == Enum.PreferredInput.Gamepad
		and (
			isInUse
			or not UserInputService.KeyboardEnabled
			or string.sub(UserInputService:GetLastInputType().Name, 1, 7) == "Gamepad"
		)
	if isNowInUse == isInUse then return end
	isInUse = isNowInUse
	padInUse.OnChanged:Fire(isNowInUse)
end

refresh()
UserInputService.LastInputTypeChanged:Connect(refresh)
UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(refresh)

return padInUse
