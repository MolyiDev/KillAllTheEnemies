-- On a touch screen, a press on a button no longer keeps the finger from the thumbstick and the camera (a Gold pack
-- touched on the way to the stick held the player in place): every button in PlayerGui left at the default InputSink
-- (Activate) is set to None while the player's input is touch. A tap let go on the button still activates it (None
-- keeps Activated, measured in Studio with a mouse); a finger that slides off to move or look does not.
--
-- Such a touch reaches UserInputService unprocessed, so a listener acting on the world at a touch checks for a button
-- at the point first (LobbyController's ghosts). Roblox's own touch controls (TouchGui) and a button that chose its own
-- sink (the fire button, whose drag is its own) are left as they are; so is every button under a mouse or a pad.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)

local PlayerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

local TouchPassController = {}

-- The buttons this lets touches through, weak so a destroyed one goes with its screen.
local passed: { [GuiButton]: boolean } = setmetatable({}, { __mode = "k" }) :: any
local isTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch

local function sinkFor(): Enum.InputSink
	return if isTouch then Enum.InputSink.None else Enum.InputSink.Activate
end

-- Decided once, on arrival: vide sets a button's own InputSink before the button reaches PlayerGui.
local function track(instance: Instance)
	if not instance:IsA("GuiButton") or passed[instance] then return end
	if instance.InputSink ~= Enum.InputSink.Activate then return end
	if instance:FindFirstAncestor("TouchGui") then return end

	passed[instance] = true
	if isTouch then instance.InputSink = Enum.InputSink.None end
end

TouchPassController.OnStart = function()
	PlayerGui.DescendantAdded:Connect(track)
	for _, descendant in PlayerGui:GetDescendants() do
		track(descendant)
	end

	-- A pad or a keyboard picked up on a touch device: the buttons sink again.
	UserInputService:GetPropertyChangedSignal("PreferredInput"):Connect(function()
		local isNowTouch = UserInputService.PreferredInput == Enum.PreferredInput.Touch
		if isNowTouch == isTouch then return end
		isTouch = isNowTouch
		local sink = sinkFor()
		for button in passed do
			button.InputSink = sink
		end
	end)
end

return Ignis.Register(TouchPassController)
