-- On a touch screen a button never takes the finger from the thumbstick (the user's rule, from SAMM): a finger that
-- lands on a button in the stick's area and moves is handed to the stick (its TakeTouch, added to the forked
-- PlayerModule), centred where it landed; one that lifts without moving taps the button.
--
-- Roblox marks a touch that starts on a button processed whatever its InputSink, and the sticks take only unprocessed
-- ones; Active = false lets a touch through but never fires Activated (measured 2026-12-13, Studio's touch emulation).
-- So the buttons under a handed-over touch are switched off until the frame after it lifts: the release fires nothing.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)

local LocalPlayer = Players.LocalPlayer
local PlayerGui = LocalPlayer:WaitForChild("PlayerGui")
-- The forked PlayerModule's, already loaded by PlayerScriptsLoader: the same instance.
local controls =
	require(LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PlayerModule"):WaitForChild("ControlModule"))

local TouchPassController = {}

-- How far a finger moves, as a share of the screen's height, before it is a drag and not a tap.
local SLOP_SHARE = 0.025
-- A button this share of the screen both ways is a screen's dim.
local SCREEN_SHARE = 0.9

type TPending = { Start: Vector3, Buttons: { GuiButton } }

local pending: { [InputObject]: TPending } = {}
local muted: { [InputObject]: { GuiButton } } = {}

-- The buttons a touch at `position` presses, or nil when what is there keeps the drag for itself: a piece sinking all
-- input (the fire button, whose drag is its aim), a list that scrolls, Roblox's jump button, or a screen's dim
-- (a button the size of the screen behind an open window).
local function buttonsAt(position: Vector3): { GuiButton }?
	local screen = Workspace.CurrentCamera.ViewportSize * SCREEN_SHARE
	local buttons: { GuiButton } = {}
	local count = 0
	for _, object in PlayerGui:GetGuiObjectsAtPosition(position.X, position.Y) do
		-- The list holds pieces of switched-off ScreenGuis too.
		local layer = object:FindFirstAncestorWhichIsA("LayerCollector")
		if not layer or not layer.Enabled then continue end
		-- Its container covers the whole screen: only its buttons (jump) are a control.
		if layer.Name == "TouchGui" then
			if object:IsA("GuiButton") then return nil end
			continue
		end
		if object.InputSink == Enum.InputSink.All then return nil end
		if object:IsA("ScrollingFrame") and object.ScrollingEnabled then
			local room = object.AbsoluteCanvasSize - object.AbsoluteWindowSize
			if room.X > 0 or room.Y > 0 then return nil end
		end
		if object:IsA("GuiButton") and object.Active then
			local size = object.AbsoluteSize
			if size.X >= screen.X and size.Y >= screen.Y then return nil end
			count += 1
			buttons[count] = object
		end
	end

	return if count > 0 then buttons else nil
end

local function onTouchStarted(input: InputObject, isProcessed: boolean)
	-- Unprocessed, the stick already had its chance at it.
	if not isProcessed then return end
	local buttons = buttonsAt(input.Position)
	if not buttons then return end

	pending[input] = { Start = input.Position, Buttons = buttons }
end

local function onTouchMoved(input: InputObject)
	local touch = pending[input]
	if not touch then return end
	if (input.Position - touch.Start).Magnitude < Workspace.CurrentCamera.ViewportSize.Y * SLOP_SHARE then return end

	pending[input] = nil
	local stick = controls:GetActiveController()
	if not stick or not stick.TakeTouch or not stick:TakeTouch(input, touch.Start) then return end

	for _, button in touch.Buttons do
		button.Active = false
	end
	muted[input] = touch.Buttons
end

local function onTouchEnded(input: InputObject)
	pending[input] = nil
	local buttons = muted[input]
	if not buttons then return end

	muted[input] = nil
	-- After the release's own events, so it activates nothing.
	RunService.Heartbeat:Once(function()
		for _, button in buttons do
			button.Active = true
		end
	end)
end

TouchPassController.OnStart = function()
	UserInputService.TouchStarted:Connect(onTouchStarted)
	UserInputService.TouchMoved:Connect(onTouchMoved)
	UserInputService.TouchEnded:Connect(onTouchEnded)
end

return Ignis.Register(TouchPassController)
