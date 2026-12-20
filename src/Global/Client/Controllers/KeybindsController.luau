-- Turns the player's keys into actions (KeybindsCore), in both places: a system asks for an action by name (Bind) and
-- hears its presses and releases from whichever keys the player has given it, in either list. A key in several
-- actions' slots is a press for each of them. A HUD sticker reads an action's key as a source (Key), so a key changed
-- on the settings screen is drawn at once.
-- Heard on UserInputService and only when nothing took the input first: a button under the mouse, a focused text box,
-- or a binding above the default priority (a menu's, a scene's skip, the lobby's pad holding the body still) sink it,
-- as they did each system's own bindings.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

type TListener = (isDown: boolean, input: InputObject) -> ()
-- A held key: the actions its press began, so its release ends exactly those (its binding may have changed meanwhile),
-- and the press, handed back with the release.
type THeld = { Actions: { string }, Input: InputObject }

local NONE = KeybindsCore.NONE

local KeybindsController = {}

local listeners: { [string]: { TListener } } = {}
local held: { [number]: THeld } = {}
-- The wheel's notches have no release: each is let go on the next Heartbeat, after the frame's step has read it.
local notches: { number } = {}
-- The settings screen is waiting for a key: no press is an action meanwhile.
local isListening = false
-- By list, one source per action, made on first ask.
local shownKeys: { [number]: { [string]: vide.Source<Enum.KeyCode?> } } = {
	[EKeybindsPlatform.PC] = {},
	[EKeybindsPlatform.Gamepad] = {},
}

-- `listener` hears the action's every press (true) and release (false) from now on.
function KeybindsController.Bind(action: string, listener: TListener)
	-- A misspelt action would otherwise never fire and never say so.
	assert(EKeybinds[action] == action, `unknown action {action}`)
	local list = listeners[action]
	if not list then
		list = {}
		listeners[action] = list
	end

	table.insert(list, listener)
end

-- The key a sticker draws for the action in that list (KeybindsCore.ShownKey), as a source.
function KeybindsController.Key(action: string, platform: number): () -> Enum.KeyCode?
	local byAction = shownKeys[platform]
	local shown = byAction[action]
	if not shown then
		shown = vide.source(KeybindsCore.ShownKey(platform, action))
		byAction[action] = shown
	end

	return shown
end

-- Key for each of `actions` in that list, in their order (a row of slots').
function KeybindsController.Keys(actions: { string }, platform: number): { () -> Enum.KeyCode? }
	local keys = table.create(#actions)
	for index, action in actions do
		keys[index] = KeybindsController.Key(action, platform)
	end

	return table.freeze(keys)
end

local function deliver(actions: { string }, isDown: boolean, input: InputObject)
	for _, action in actions do
		KeybindsCore.AddHeld(action, if isDown then 1 else -1)
		for _, listener in listeners[action] do
			listener(isDown, input)
		end
	end
end

local function release(value: number)
	local key = held[value]
	if not key then return end
	held[value] = nil
	deliver(key.Actions, false, key.Input)
end

-- Every key let go at once: the window lost focus, or the settings screen began listening for a key.
local function releaseAll()
	for value in held do
		release(value)
	end
	table.clear(notches)
end

-- The settings screen waits for a key (true) and is done (false). What is held is let go first.
function KeybindsController.SetListening(isOn: boolean)
	isListening = isOn
	if isOn then releaseAll() end
end

-- Begins every action listened to that the key is bound to. Returns whether there was one.
local function press(value: number, input: InputObject): boolean
	if held[value] then return false end
	local actions = {}
	for action in listeners do
		if KeybindsCore.IsBound(action, value) then table.insert(actions, action) end
	end
	if #actions == 0 then return false end

	held[value] = { Actions = actions, Input = input }
	deliver(actions, true, input)
	return true
end

KeybindsController.OnStart = function()
	-- The PlayerModule's ControlModule reads Jump as held (KeybindsCore.IsHeld) every frame; a press is only counted
	-- for an action something listens to.
	KeybindsController.Bind(EKeybinds.Jump, function() end)

	UserInputService.InputBegan:Connect(function(input: InputObject, isProcessed: boolean)
		if isProcessed or isListening then return end
		local value = KeybindsCore.InputValue(input)
		if value ~= NONE then press(value, input) end
	end)
	-- Whatever took the press, its release is heard: an action begun is always ended.
	UserInputService.InputEnded:Connect(function(input: InputObject)
		release(KeybindsCore.InputValue(input))
	end)
	UserInputService.InputChanged:Connect(function(input: InputObject, isProcessed: boolean)
		if isProcessed or isListening or input.UserInputType ~= Enum.UserInputType.MouseWheel then return end
		local value = KeybindsCore.InputValue(input)
		if press(value, input) then table.insert(notches, value) end
	end)
	RunService.Heartbeat:Connect(frameLabel("KeybindsController", function()
		if #notches == 0 then return end
		for _, value in notches do
			release(value)
		end
		table.clear(notches)
	end))
	UserInputService.WindowFocusReleased:Connect(releaseAll)

	KeybindsCore.OnChanged:Connect(function(action: string, platform: number)
		local shown = shownKeys[platform][action]
		if shown then shown(KeybindsCore.ShownKey(platform, action)) end
	end)
end

return Ignis.Register(KeybindsController)
