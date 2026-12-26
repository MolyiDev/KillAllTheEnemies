-- Every action's keys, for both sides: two slots an action (its key and a second one), one list for a keyboard and
-- mouse and one for a pad, each the defaults with the player's changes laid over them. Any key, mouse button, wheel
-- notch or pad button can go in a slot, and a key can be in several actions' slots: each of them happens.
-- A binding is a number: a KeyCode's Value (a mouse button's KeyCode for a mouse button), WHEEL_UP / WHEEL_DOWN for
-- the wheel, which has no KeyCode, or NONE. The client keeps the player's changes here (SettingsController loads and
-- writes them, KeybindsController acts on them); the server saves them (SettingsService) by the same rules.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Signal = require(ReplicatedStorage.Packages.Signal)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)

export type TBinding = { Primary: number, Alt: number }

local KeybindsCore = {}

-- The Value of the KeyCode an input with no key carries (a mouse button, a move).
KeybindsCore.NONE = 0
KeybindsCore.SLOT_PRIMARY = 1
KeybindsCore.SLOT_ALT = 2
-- Past every KeyCode's Value.
KeybindsCore.WHEEL_UP = 4096
KeybindsCore.WHEEL_DOWN = 4097

-- (action, platform) whenever an action's keys change on this client.
KeybindsCore.OnChanged = Signal.new() :: Signal.Signal<string, number>

local NONE = KeybindsCore.NONE

local function bind(primary: Enum.KeyCode?, alt: Enum.KeyCode?): TBinding
	return table.freeze({
		Primary = if primary then primary.Value else NONE,
		Alt = if alt then alt.Value else NONE,
	})
end

-- An action missing from a list has no key there until the player gives it one.
local DEFAULTS: { [number]: { [string]: TBinding } } = table.freeze({
	[EKeybindsPlatform.PC] = table.freeze({
		[EKeybinds.Fire] = bind(Enum.KeyCode.MouseLeftButton),
		[EKeybinds.Aim] = bind(Enum.KeyCode.MouseRightButton),
		[EKeybinds.Jump] = bind(Enum.KeyCode.Space),
		[EKeybinds.AbilityOne] = bind(Enum.KeyCode.Q),
		[EKeybinds.AbilityTwo] = bind(Enum.KeyCode.E),
		[EKeybinds.Ultimate] = bind(Enum.KeyCode.G),
		[EKeybinds.UpgradeWeapon] = bind(Enum.KeyCode.V),
		[EKeybinds.UpgradeHealth] = bind(Enum.KeyCode.C),
		[EKeybinds.SkipWave] = bind(Enum.KeyCode.N),
		[EKeybinds.GunOne] = bind(Enum.KeyCode.One),
		[EKeybinds.GunTwo] = bind(Enum.KeyCode.Two),
		[EKeybinds.GunThree] = bind(Enum.KeyCode.Three),
		[EKeybinds.GunFour] = bind(Enum.KeyCode.Four),
		[EKeybinds.ShoulderLock] = bind(Enum.KeyCode.LeftShift),
		[EKeybinds.Emotes] = bind(Enum.KeyCode.B),
		[EKeybinds.SkipScene] = bind(Enum.KeyCode.Space),
		[EKeybinds.Squad] = bind(Enum.KeyCode.Tab),
		[EKeybinds.UseCharge] = bind(Enum.KeyCode.Two),
		[EKeybinds.UseChargeTwo] = bind(Enum.KeyCode.Three),
		[EKeybinds.UseChargeThree] = bind(Enum.KeyCode.Four),
		[EKeybinds.UseChargeFour] = bind(Enum.KeyCode.Five),
		[EKeybinds.UseChargeFive] = bind(Enum.KeyCode.Six),
		[EKeybinds.UseChargeSix] = bind(Enum.KeyCode.Seven),
		[EKeybinds.UseChargeSeven] = bind(Enum.KeyCode.Eight),
		[EKeybinds.UseChargeEight] = bind(Enum.KeyCode.Nine),
		[EKeybinds.UseChargeNine] = bind(Enum.KeyCode.Zero),
	}),
	-- A jumps, so the abilities take the other face buttons and the ultimate the top one; the d-pad runs the run.
	[EKeybindsPlatform.Gamepad] = table.freeze({
		[EKeybinds.Fire] = bind(Enum.KeyCode.ButtonR2),
		[EKeybinds.Aim] = bind(Enum.KeyCode.ButtonL2),
		[EKeybinds.Jump] = bind(Enum.KeyCode.ButtonA),
		[EKeybinds.AbilityOne] = bind(Enum.KeyCode.ButtonX),
		[EKeybinds.AbilityTwo] = bind(Enum.KeyCode.ButtonB),
		[EKeybinds.Ultimate] = bind(Enum.KeyCode.ButtonY),
		[EKeybinds.UpgradeWeapon] = bind(Enum.KeyCode.DPadDown),
		[EKeybinds.UpgradeHealth] = bind(Enum.KeyCode.DPadUp),
		[EKeybinds.SkipWave] = bind(Enum.KeyCode.DPadRight),
		-- Tapped it is AUTO-SKIP (the lobby: LAB), held the emote wheel: whoever else has the wheel's key acts when
		-- EmotesController.Wheel.Acts says so, as a tap of it is let go.
		[EKeybinds.AutoSkip] = bind(Enum.KeyCode.DPadLeft),
		[EKeybinds.Emotes] = bind(Enum.KeyCode.DPadLeft),
		[EKeybinds.PreviousGun] = bind(Enum.KeyCode.ButtonL1),
		[EKeybinds.NextGun] = bind(Enum.KeyCode.ButtonR1),
		[EKeybinds.Zoom] = bind(Enum.KeyCode.ButtonR3),
		-- The shoulder only turns the hotbar in a match, so the first bought ability is cast on it while R2 keeps firing
		-- (the others close up behind it to be next).
		[EKeybinds.UseCharge] = bind(Enum.KeyCode.ButtonR1),
		[EKeybinds.SkipScene] = bind(Enum.KeyCode.ButtonX),
	}),
})
local UNBOUND = bind()

-- An InputObject's KeyCode is Unknown for a mouse button: these are what its binding holds.
local MOUSE_BUTTONS: { [Enum.UserInputType]: number } = table.freeze({
	[Enum.UserInputType.MouseButton1] = Enum.KeyCode.MouseLeftButton.Value,
	[Enum.UserInputType.MouseButton2] = Enum.KeyCode.MouseRightButton.Value,
	[Enum.UserInputType.MouseButton3] = Enum.KeyCode.MouseMiddleButton.Value,
})
-- And back: what ContextActionService binds for a mouse button's binding.
local MOUSE_INPUTS: { [number]: Enum.UserInputType } = {}
for inputType, value in MOUSE_BUTTONS do
	MOUSE_INPUTS[value] = inputType
end
-- The wheel's notches have no KeyCode to name them by: they are drawn as these words.
local WORDS: { [number]: string } = table.freeze({
	[KeybindsCore.WHEEL_UP] = "WHEEL UP",
	[KeybindsCore.WHEEL_DOWN] = "WHEEL DOWN",
})

local keyCodes: { [number]: Enum.KeyCode } = {}
for _, keyCode in Enum.KeyCode:GetEnumItems() do
	keyCodes[keyCode.Value] = keyCode
end
local isAction: { [string]: boolean } = {}
for _, action in EKeybinds do
	isAction[action] = true
end

-- This client's player's changes, by platform: only the actions that differ from their default.
local overrides: { [number]: { [string]: TBinding } } = {
	[EKeybindsPlatform.PC] = {},
	[EKeybindsPlatform.Gamepad] = {},
}
-- How many of each action's keys are held down on this client (KeybindsController), for what reads it every frame
-- instead of hearing each press (the PlayerModule's jump).
local heldCounts: { [string]: number } = {}

function KeybindsCore.IsAction(action: string): boolean
	return isAction[action] == true
end

-- Whether `value` can be held in a slot: NONE, a KeyCode's Value or a wheel notch.
function KeybindsCore.IsValue(value: number): boolean
	return value == NONE or keyCodes[value] ~= nil or WORDS[value] ~= nil
end

function KeybindsCore.GetDefault(platform: number, action: string): TBinding
	local defaults = DEFAULTS[platform]
	return if defaults then defaults[action] or UNBOUND else UNBOUND
end

-- The action's keys in this list now.
function KeybindsCore.Get(platform: number, action: string): TBinding
	local changed = overrides[platform]
	return if changed then changed[action] or KeybindsCore.GetDefault(platform, action) else UNBOUND
end

function KeybindsCore.IsDefault(platform: number, action: string): boolean
	local changed = overrides[platform]
	return changed == nil or changed[action] == nil
end

-- Whether `value` is one of the action's keys, in either list: a pad's button is only ever in the pad's, a key or a
-- mouse button only in the keyboard's (the settings screen takes only the list's own), so both can be asked at once.
function KeybindsCore.IsBound(action: string, value: number): boolean
	if value == NONE then return false end
	for platform in DEFAULTS do
		local binding = KeybindsCore.Get(platform, action)
		if binding.Primary == value or binding.Alt == value then return true end
	end

	return false
end

-- `binding` with `value` put in `slot`. A key already in the other slot moves out of it: one key twice in one action
-- would only show the player a slot that does nothing.
function KeybindsCore.Apply(binding: TBinding, slot: number, value: number): TBinding
	local primary, alt = binding.Primary, binding.Alt
	if slot == KeybindsCore.SLOT_ALT then
		alt = value
		if primary == value then primary = NONE end
	else
		primary = value
		if alt == value then alt = NONE end
	end

	return table.freeze({ Primary = primary, Alt = alt })
end

-- What is saved for `binding`: nil when it is the default, so a default changed later reaches whoever never moved it.
function KeybindsCore.Stored(platform: number, action: string, binding: TBinding): TBinding?
	local default = KeybindsCore.GetDefault(platform, action)
	if binding.Primary == default.Primary and binding.Alt == default.Alt then return nil end
	return binding
end

-- Puts `value` in one of this client's slots. Returns the binding as it now is.
function KeybindsCore.Set(platform: number, action: string, slot: number, value: number): TBinding
	local changed = overrides[platform]
	local binding = KeybindsCore.Apply(KeybindsCore.Get(platform, action), slot, value)
	if not changed then return binding end
	changed[action] = KeybindsCore.Stored(platform, action, binding)
	KeybindsCore.OnChanged:Fire(action, platform)
	return binding
end

-- One list's changes, as saved, in place of this client's. Fires OnChanged for every action.
function KeybindsCore.Load(platform: number, saved: { [string]: TBinding })
	local changed = overrides[platform]
	if not changed then return end
	table.clear(changed)
	for action, binding in saved do
		if not isAction[action] then continue end
		changed[action] =
			KeybindsCore.Stored(platform, action, table.freeze({ Primary = binding.Primary, Alt = binding.Alt }))
	end

	for _, action in EKeybinds do
		KeybindsCore.OnChanged:Fire(action, platform)
	end
end

-- The value a binding holds for this input, or NONE for one that cannot be bound (a move, a stick, a touch).
function KeybindsCore.InputValue(input: InputObject): number
	local kind = input.UserInputType
	local mouse = MOUSE_BUTTONS[kind]
	if mouse then return mouse end
	if kind == Enum.UserInputType.MouseWheel then
		return if input.Position.Z > 0 then KeybindsCore.WHEEL_UP else KeybindsCore.WHEEL_DOWN
	end
	local keyCode = input.KeyCode
	if keyCode == Enum.KeyCode.Thumbstick1 or keyCode == Enum.KeyCode.Thumbstick2 then return NONE end
	return keyCode.Value
end

-- Which list a value belongs in: a pad's buttons in the pad's, everything else in the keyboard's.
function KeybindsCore.PlatformOf(value: number): number
	local keyCode = keyCodes[value]
	if not keyCode then return EKeybindsPlatform.PC end
	local name = keyCode.Name
	local isPad = string.sub(name, 1, 6) == "Button" or string.sub(name, 1, 4) == "DPad"
	return if isPad then EKeybindsPlatform.Gamepad else EKeybindsPlatform.PC
end

-- The KeyCode a value is, nil for none and for the wheel.
function KeybindsCore.KeyCodeOf(value: number): Enum.KeyCode?
	if value == NONE then return nil end
	return keyCodes[value]
end

-- What ContextActionService binds for the action's keys in both lists, for what must take them above everything else
-- (a scene's skip): KeyCodes and mouse buttons' input types. The wheel has no release, so it is left out.
function KeybindsCore.Bindables(action: string): { Enum.KeyCode | Enum.UserInputType }
	local bindables: { Enum.KeyCode | Enum.UserInputType } = {}
	for platform in DEFAULTS do
		local binding = KeybindsCore.Get(platform, action)
		for _, value in { binding.Primary, binding.Alt } do
			local keyCode = KeybindsCore.KeyCodeOf(value)
			if not keyCode then continue end
			local bindable = MOUSE_INPUTS[value] or keyCode
			if not table.find(bindables, bindable) then table.insert(bindables, bindable) end
		end
	end

	return bindables
end

-- The words a wheel notch is drawn as, or nil for any other value.
function KeybindsCore.WordsOf(value: number): string?
	return WORDS[value]
end

-- The key a HUD sticker shows for the action in this list: its first slot's, or its second's when the first is empty;
-- nil when neither holds a key (the wheel has none to show).
function KeybindsCore.ShownKey(platform: number, action: string): Enum.KeyCode?
	local binding = KeybindsCore.Get(platform, action)
	return KeybindsCore.KeyCodeOf(binding.Primary) or KeybindsCore.KeyCodeOf(binding.Alt)
end

function KeybindsCore.AddHeld(action: string, delta: number)
	heldCounts[action] = math.max((heldCounts[action] or 0) + delta, 0)
end

function KeybindsCore.IsHeld(action: string): boolean
	return (heldCounts[action] or 0) > 0
end

return table.freeze(KeybindsCore)
