--!nonstrict
-- Whether the player is on a gamepad, as vide sources any UI piece can read (a key shown as the pad's button, a hint
-- only a pad needs, a glyph that dips while its button is held), and the pad's brand its glyphs are drawn in. Read off
-- padInUse and the engine's own state, so the copy a view requires through StarterPlayer and the one a controller
-- requires through PlayerScripts agree.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local vide = require(ReplicatedStorage.Packages.vide)
local padInUse = require(ReplicatedStorage.GlobalShared.Utils.padInUse)

local source = vide.source

local Pad = {}

local STICK_DEADZONE = 0.2

local function isPadInput(input: InputObject): boolean
	return string.sub(input.UserInputType.Name, 1, 7) == "Gamepad"
end

Pad.IsActive = source(padInUse.Get())
-- Whether the player is on a touch screen, where a keyboard's keys mean nothing: a key badge is not drawn.
Pad.IsTouch = source(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
-- What the pad calls its A button: a pad answers the Xbox labels until one of its buttons is pressed, and a DualSense
-- then calls it ButtonCross, so every glyph is looked up again when this changes.
Pad.Brand = source(UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA))

-- Each button's held state, made the first time something asks for it.
local held: { [Enum.KeyCode]: vide.Source<boolean> } = {}

-- Whether `keyCode` is held on the pad, as a source.
function Pad.IsDown(keyCode: Enum.KeyCode): () -> boolean
	local down = held[keyCode]
	if not down then
		down = source(false)
		held[keyCode] = down
	end

	return down
end

-- The right stick's tilt (x right, y up, each -1 to 1), zero inside its dead zone or off a pad: what a screen turns
-- what it shows with (the guns' and the avatar's turntables). Read when wanted, not a source.
function Pad.RightStick(): Vector2
	if not padInUse.Get() then return Vector2.zero end
	for _, gamepad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(gamepad) do
			if input.KeyCode ~= Enum.KeyCode.Thumbstick2 then continue end
			local tilt = Vector2.new(input.Position.X, input.Position.Y)
			-- Of two pads plugged in, the one being pushed: the first's stick at rest hid the other's.
			if tilt.Magnitude > STICK_DEADZONE then return tilt end
		end
	end

	return Vector2.zero
end

padInUse.OnChanged:Connect(function(isInUse: boolean)
	Pad.IsActive(isInUse)
end)

UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
	Pad.IsTouch(UserInputService.PreferredInput == Enum.PreferredInput.Touch)
end)

UserInputService.InputBegan:Connect(function(input: InputObject)
	if not isPadInput(input) then return end
	local brand = UserInputService:GetStringForKeyCode(Enum.KeyCode.ButtonA)
	if brand ~= Pad.Brand() then Pad.Brand(brand) end
	local down = held[input.KeyCode]
	if down then down(true) end
end)

UserInputService.InputEnded:Connect(function(input: InputObject)
	if not isPadInput(input) then return end
	local down = held[input.KeyCode]
	if down then down(false) end
end)

return Pad
