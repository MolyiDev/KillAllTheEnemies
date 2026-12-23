-- The player's settings on this client, in both places: the values the settings screen shows (UI/SettingsUI), what
-- each one does here (the sound buses, the camera's shake, the damage numbers, the debug readout), the key bindings
-- (KeybindsCore: the rows show the list of the device in hand, and a slot pressed waits for the key to put in it),
-- and the screen's opening and shutting.
-- A change is applied at once and sent to SettingsService to be saved; the saved values arrive once the profile loads.
-- MEGA DEBUG alone is neither sent nor saved: staff only, it costs frames, so it ends with the session.
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local SoundService = game:GetService("SoundService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local CameraController = require(script.Parent.CameraController)
local ConsoleController = require(script.Parent.ConsoleController)
local DamageNumbersController = require(script.Parent.DamageNumbersController)
local DebugInfoController = require(script.Parent.DebugInfoController)
local GamepadController = require(script.Parent.GamepadController)
local KeybindsController = require(script.Parent.KeybindsController)
local TouchFireController = require(script.Parent.TouchFireController)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local padInUse = require(ReplicatedStorage.GlobalShared.Utils.padInUse)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SettingsUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local EPlaceIds = require(ReplicatedStorage.Types.Enums.EPlaceIds)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)
local Types = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI.Types)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local rewardFlights = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.rewardFlights)

local ServerNetworkSettings = NetworkMeta.Server.Settings
local ClientNetworkSettings = NetworkMeta.Client.Settings
local LocalPlayer = Players.LocalPlayer
local source = vide.source
local create = vide.create

local Tune = table.freeze({
	-- How long Now keeps ticking after anything starts a timed gesture: the longest one is shorter.
	MOTION_SECONDS = 1.6,
	-- The panel is 1040 px of a 1080-tall design; on a screen narrower than this many design px it is fitted to the
	-- width instead.
	DESIGN_WIDTH = 1120,
	-- It is drawn this long after it is shut, for its way out.
	LEAVE_SECONDS = ScreenMotion.LEAVE_SECONDS,
	-- Above the HUD, the lobby's screens and the upgrade cards (10): a tie with the cards left
	-- their full-screen catch over it, taking every press.
	DISPLAY_ORDER = 15,
	-- RESET ALL sends each changed row home this long after the one above it.
	RESET_STAGGER = 0.05,
	-- The menu sounds slider is heard as it moves: one click each time it crosses this many percent.
	TICK_PERCENT = 10,
	-- The pad's left or right on a slider's row moves it this many percent, again after a beat while held and then
	-- steadily (GamepadController.HeldDirection).
	PAD_STEP = 5,
	PAD_REPEAT_DELAY = 0.35,
	PAD_REPEAT_EVERY = 0.06,
	-- A slot pressed waits for a key: a press this soon after is the one that pressed it, and a slot that just took a
	-- key does not wait again this soon (the pad's A both binds and presses the row).
	LISTEN_GRACE = 0.08,
	LISTEN_GUARD = 0.3,
	-- A pad has no key that cannot be bound (B, the screen's way back, can be), so its wait ends by itself after this.
	PAD_LISTEN_SECONDS = 6,
})

-- The CONTROLS section's rows, top to bottom: what each action is called on the screen, and what it does where that
-- is not plain from its name.
local KEYBIND_ROWS = table.freeze({
	{ Action = EKeybinds.Fire, Label = "SHOOT" },
	{ Action = EKeybinds.Aim, Label = "AIM", Description = "Hold to steady your aim" },
	{ Action = EKeybinds.Jump, Label = "JUMP" },
	{ Action = EKeybinds.AbilityOne, Label = "ABILITY 1", Description = "Your class's first ability" },
	{ Action = EKeybinds.AbilityTwo, Label = "ABILITY 2", Description = "Your class's second ability" },
	{ Action = EKeybinds.Ultimate, Label = "ULTIMATE", Description = "Your class's ultimate, once charged" },
	{
		Action = EKeybinds.UseCharge,
		Label = "HOTBAR SLOT 2",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeTwo,
		Label = "HOTBAR SLOT 3",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeThree,
		Label = "HOTBAR SLOT 4",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeFour,
		Label = "HOTBAR SLOT 5",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeFive,
		Label = "HOTBAR SLOT 6",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeSix,
		Label = "HOTBAR SLOT 7",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeSeven,
		Label = "HOTBAR SLOT 8",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeEight,
		Label = "HOTBAR SLOT 9",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{
		Action = EKeybinds.UseChargeNine,
		Label = "HOTBAR SLOT 10",
		Description = "Use the ability bought at the robot's stall in this slot",
	},
	{ Action = EKeybinds.UpgradeWeapon, Label = "UPGRADE WEAPON", Description = "Step up to your next gun" },
	{ Action = EKeybinds.UpgradeHealth, Label = "UPGRADE HEALTH", Description = "Buy more max health" },
	{ Action = EKeybinds.SkipWave, Label = "SKIP WAVE", Description = "Vote to start the next wave" },
	{ Action = EKeybinds.AutoSkip, Label = "AUTO-SKIP", Description = "Turn auto-skip on or off" },
	{ Action = EKeybinds.Squad, Label = "SQUAD", Description = "Open or close the squad screen" },
	{ Action = EKeybinds.ShoulderLock, Label = "SHOULDER LOCK", Description = "Lock the camera over your shoulder" },
	{ Action = EKeybinds.Zoom, Label = "ZOOM", Description = "Step the camera in and out" },
	{ Action = EKeybinds.SkipScene, Label = "SKIP SCENE", Description = "Hold to skip a scene" },
	{ Action = EKeybinds.PreviousGun, Label = "PREVIOUS GUN", Description = "Switch guns at the shooting range" },
	{ Action = EKeybinds.NextGun, Label = "NEXT GUN", Description = "Switch guns at the shooting range" },
	{ Action = EKeybinds.GunOne, Label = "GUN 1", Description = "Pick a gun at the shooting range" },
	{ Action = EKeybinds.GunTwo, Label = "GUN 2", Description = "Pick a gun at the shooting range" },
	{ Action = EKeybinds.GunThree, Label = "GUN 3", Description = "Pick a gun at the shooting range" },
	{ Action = EKeybinds.GunFour, Label = "GUN 4", Description = "Pick a gun at the shooting range" },
})
local NONE = KeybindsCore.NONE

-- The buses each slider turns, and the level each bus has in the place: a slider is a share of that.
local BUSES: { [number]: { string } } = {
	[ESettings.MusicVolume] = { ESoundGroups.Music },
	[ESettings.SoundEffectsVolume] = { ESoundGroups.Effects, ESoundGroups.Voice },
	[ESettings.MenuSoundsVolume] = { ESoundGroups.UI },
}
local busLevels: { [SoundGroup]: number } = {}
local busesById: { [number]: { SoundGroup } } = {}
for id, names in BUSES do
	local groups = table.create(#names)
	for _, name in names do
		local group = SoundService:FindFirstChild(name)
		if not group or not group:IsA("SoundGroup") then continue end
		busLevels[group] = group.Volume
		table.insert(groups, group)
	end

	busesById[id] = groups
end

local function volumeRow(id: number, text: string): Types.TVolumeRow
	local default = SettingsCore.Volumes[id].Default
	return {
		Id = id,
		Label = text,
		Default = default,
		Value = source(default),
		IsDragging = source(false),
		ResetAt = source(-math.huge),
	}
end

local function toggleRow(id: number, section: number, text: string, description: string): Types.TToggleRow
	local default = SettingsCore.Toggles[id].Default
	return {
		Id = id,
		Section = section,
		Label = text,
		Description = description,
		Default = default,
		IsOn = source(default),
		ChangedAt = source(-math.huge),
		ResetAt = source(-math.huge),
	}
end

-- Drag Fire To Aim works the touch fire button, so only a device with a touch screen lists it; head tags are drawn only
-- in the lobby and the AFK world, so only those list theirs.
local function toggleRows(): { Types.TToggleRow }
	local rows = {
		toggleRow(ESettings.IsCameraShakeReduced, 2, "REDUCE CAMERA SHAKE", "No camera shake; weapon kick stays"),
		toggleRow(ESettings.ShouldShowDamageNumbers, 3, "DAMAGE NUMBERS", "Show the damage each hit deals"),
		toggleRow(ESettings.ShouldShowDebugInfo, 3, "DEBUG INFO", "FPS, ping, enemies and more in the corner"),
		toggleRow(
			ESettings.ShouldShowRewardFlights,
			3,
			"REWARD FLIGHTS",
			"Coins and Gems flying to you; you get them anyway"
		),
	}
	if game.PlaceId ~= EPlaceIds.Game then
		table.insert(
			rows,
			toggleRow(ESettings.ShouldShowHeadTags, 3, "HEAD TAGS", "Names and levels over players in the lobby")
		)
	end
	if UserInputService.TouchEnabled then
		table.insert(
			rows,
			2,
			toggleRow(ESettings.IsDragFireToAim, 2, "DRAG FIRE TO AIM", "Drag the fire button to look around")
		)
	end

	return rows
end

-- Whoever the server gave a console gets this row under DEBUG INFO once it says so (ConsoleController.OnAccess). Not in
-- SettingsCore, so the server neither saves it nor resets it.
local megaDebugRow: Types.TToggleRow = {
	Id = ESettings.ShouldRunMegaDebug,
	Section = 3,
	Label = "MEGA DEBUG",
	Description = "Kills FPS: only for testing",
	Default = false,
	IsDanger = true,
	IsOn = source(false),
	ChangedAt = source(-math.huge),
	ResetAt = source(-math.huge),
}

-- The list of bindings for the device in hand: a pad's while the player is on one, the keyboard's otherwise.
local function platformInHand(): number
	return if GamepadController.IsGamepad() then EKeybindsPlatform.Gamepad else EKeybindsPlatform.PC
end

local function keybindRow(entry: { Action: string, Label: string, Description: string? }): Types.TKeybindRow
	local platform = platformInHand()
	local binding = KeybindsCore.Get(platform, entry.Action)
	return {
		Action = entry.Action,
		Label = entry.Label,
		Description = entry.Description,
		Keys = { source(binding.Primary), source(binding.Alt) },
		IsDefault = source(KeybindsCore.IsDefault(platform, entry.Action)),
		LandedAt = { source(-math.huge), source(-math.huge) },
		ResetAt = source(-math.huge),
	}
end

-- A device with only a touch screen has no keys to bind: its buttons are on the screen.
local function keybindRows(): { Types.TKeybindRow }
	local isTouchOnly = UserInputService.TouchEnabled
		and not UserInputService.KeyboardEnabled
		and not UserInputService.GamepadEnabled
	if isTouchOnly then return {} end
	local rows = table.create(#KEYBIND_ROWS)
	for index, entry in KEYBIND_ROWS do
		rows[index] = keybindRow(entry)
	end

	return rows
end

local state: Types.TSettingsState = {
	Scale = source(1),
	Height = source(SettingsUI.HeightFor(Theme.DESIGN_HEIGHT, 0)),
	Now = source(UiClock.Now()),
	IsOpen = source(false),
	ToggledAt = source(-math.huge),
	IsConfirmOpen = source(false),
	ConfirmToggledAt = source(-math.huge),
	Volumes = {
		volumeRow(ESettings.MusicVolume, "MUSIC"),
		volumeRow(ESettings.SoundEffectsVolume, "SOUND EFFECTS"),
		volumeRow(ESettings.MenuSoundsVolume, "MENU SOUNDS"),
	},
	Toggles = toggleRows(),
	Keybinds = keybindRows(),
	Platform = source(platformInHand()),
	ListeningRow = source(0),
	ListeningSlot = source(0),
	ListeningAt = source(-math.huge),
	PickedRow = source(0),
	PickedSlot = source(1),
	SavedAt = source(-math.huge),
}
-- Whether the staff row is in: the screen lays its rows out as it is built, so it is built again when this turns.
local hasMegaDebug = source(false)

-- Each action's row, for the key changes KeybindsCore announces by action.
local keybindRowOf: { [string]: Types.TKeybindRow } = {}
for _, row in state.Keybinds do
	keybindRowOf[row.Action] = row
end
-- The value each slider had when the hand took its knob.
local draggedFrom: { [Types.TVolumeRow]: number } = {}
-- The pad's left (-1) or right (1) held on a row, when it next steps, and the slider it holds.
local nudgeDirection = 0
local nudgeAt = 0
local nudged: Types.TVolumeRow? = nil
-- The slot waiting for a key: its row, the slot, the list it is for, and when it began (os.clock). Nil while none is.
type TListen = { Row: Types.TKeybindRow, Slot: number, Platform: number, StartedAt: number }
local listening: TListen? = nil
-- When a slot last took a key (os.clock).
local tookAt = -math.huge
-- Screen px from the top that the panel stays under: Roblox's top bar, unless the place stands something lower in its
-- strip (SetTopReach).
local topReach = function(): number
	return GuiService.TopbarInset.Max.Y
end

local SettingsController = {}
-- Read by the lobby's HeadTagController each frame: a lobby system, which this global one cannot require.
SettingsController.ShouldShowHeadTags = SettingsCore.Toggles[ESettings.ShouldShowHeadTags].Default

-- Whether the screen is up. Reads a vide source, so a view that calls it follows it.
function SettingsController.IsOpen(): boolean
	return state.IsOpen()
end

-- Now runs only while something moves, so a screen at rest, open or shut, redraws nothing.
local stir = UiClock.Motion(state.Now)

-- Stamps a gesture's start and keeps Now ticking for it. `at` may be a moment still to come.
local function stamp(at: Types.Source<number>, moment: number)
	at(moment)
	stir(moment + Tune.MOTION_SECONDS)
end

local function setConfirmOpen(isOpen: boolean)
	if state.IsConfirmOpen() == isOpen then return end
	state.IsConfirmOpen(isOpen)
	stamp(state.ConfirmToggledAt, UiClock.Now())
end

-- The slot waiting for a key stops waiting, its key unchanged.
local function stopListening()
	if not listening then return end
	listening = nil
	vide.batch(function()
		state.ListeningRow(0)
		state.ListeningSlot(0)
	end)
	KeybindsController.SetListening(false)
	-- Off while a pad's slot waits, so its d-pad and A are keys to bind rather than the selection's moves.
	GuiService.GuiNavigationEnabled = true
end

function SettingsController.Open()
	if state.IsOpen() then return end
	state.IsOpen(true)
	CameraController.SetMouseFreed("Settings", true)
	stamp(state.ToggledAt, UiClock.Now())
end

function SettingsController.Close()
	if not state.IsOpen() then return end
	stopListening()
	setConfirmOpen(false)
	state.IsOpen(false)
	CameraController.SetMouseFreed("Settings", false)
	stamp(state.ToggledAt, UiClock.Now())
end

local function applyVolume(row: Types.TVolumeRow)
	local share = row.Value() / SettingsCore.MAX_VOLUME
	for _, group in busesById[row.Id] do
		group.Volume = busLevels[group] * share
	end
end

local function applyToggle(row: Types.TToggleRow)
	if row.Id == ESettings.IsCameraShakeReduced then
		CameraController.ShakeMultiplier = if row.IsOn() then 0 else 1
	elseif row.Id == ESettings.ShouldShowDamageNumbers then
		DamageNumbersController.IsDamageShown = row.IsOn()
	elseif row.Id == ESettings.ShouldShowDebugInfo then
		DebugInfoController.SetShown(row.IsOn())
	elseif row.Id == ESettings.ShouldRunMegaDebug then
		DebugInfoController.SetMega(row.IsOn())
	elseif row.Id == ESettings.IsDragFireToAim then
		TouchFireController.IsDragToAim = row.IsOn()
	elseif row.Id == ESettings.ShouldShowHeadTags then
		SettingsController.ShouldShowHeadTags = row.IsOn()
	elseif row.Id == ESettings.ShouldShowRewardFlights then
		rewardFlights.IsShown = row.IsOn()
	end
end

-- The hint's flash: a change was just sent to be saved.
local function markSaved(now: number)
	stamp(state.SavedAt, now)
end

local function setVolume(row: Types.TVolumeRow, percent: number)
	row.Value(percent)
	applyVolume(row)
	ClientNetworkSettings.SetVolume.Fire(row.Id, percent)
end

-- Whether a switch is kept in the profile (every one but the staff's).
local function isSaved(row: Types.TToggleRow): boolean
	return SettingsCore.Toggles[row.Id] ~= nil
end

local function setToggle(row: Types.TToggleRow, isOn: boolean)
	row.IsOn(isOn)
	applyToggle(row)
	if isSaved(row) then ClientNetworkSettings.SetToggle.Fire(row.Id, isOn) end
end

-- A row's slots and whether it is at its default, read again from KeybindsCore for the list on show.
local function refreshKeybind(row: Types.TKeybindRow)
	local platform = state.Platform()
	local binding = KeybindsCore.Get(platform, row.Action)
	row.Keys[KeybindsCore.SLOT_PRIMARY](binding.Primary)
	row.Keys[KeybindsCore.SLOT_ALT](binding.Alt)
	row.IsDefault(KeybindsCore.IsDefault(platform, row.Action))
end

-- Puts `value` in one of the list on show's slots and sends it to be saved. The row follows through
-- KeybindsCore.OnChanged (a key that was in the other slot moves out of it).
local function setKey(row: Types.TKeybindRow, slot: number, value: number)
	local platform = state.Platform()
	KeybindsCore.Set(platform, row.Action, slot, value)
	ClientNetworkSettings.SetKeybind.Fire(platform, row.Action, slot, value)
end

-- A key put in a slot, or the slot emptied, by hand: the slot pops and the hint flashes.
local function landKey(row: Types.TKeybindRow, slot: number, value: number)
	setKey(row, slot, value)
	local now = UiClock.Now()
	stamp(row.LandedAt[slot], now)
	markSaved(now)
end

local actions: Types.TActions = {
	Close = SettingsController.Close,
	DragVolume = function(row: Types.TVolumeRow, percent: number)
		local before = row.Value()
		if not row.IsDragging() then
			row.IsDragging(true)
			draggedFrom[row] = before
		end
		if percent == before then return end
		row.Value(percent)
		applyVolume(row)
		if row.Id ~= ESettings.MenuSoundsVolume then return end
		if percent // Tune.TICK_PERCENT ~= before // Tune.TICK_PERCENT then SoundsCore.PlayClick() end
	end,
	ReleaseVolume = function(row: Types.TVolumeRow)
		row.IsDragging(false)
		-- A knob put back where it was picked up changed nothing.
		if row.Value() == draggedFrom[row] then return end
		ClientNetworkSettings.SetVolume.Fire(row.Id, row.Value())
		markSaved(UiClock.Now())
	end,
	ResetVolume = function(row: Types.TVolumeRow)
		local now = UiClock.Now()
		setVolume(row, row.Default)
		stamp(row.ResetAt, now)
		markSaved(now)
	end,
	SetToggle = function(row: Types.TToggleRow, isOn: boolean)
		local now = UiClock.Now()
		setToggle(row, isOn)
		stamp(row.ChangedAt, now)
		if isSaved(row) then markSaved(now) end
	end,
	ResetToggle = function(row: Types.TToggleRow)
		local now = UiClock.Now()
		setToggle(row, row.Default)
		stamp(row.ResetAt, now)
		if isSaved(row) then markSaved(now) end
	end,
	AskResetAll = function()
		setConfirmOpen(true)
	end,
	CancelResetAll = function()
		setConfirmOpen(false)
	end,
	Listen = function(row: Types.TKeybindRow, slot: number)
		if not state.IsOpen() or state.IsConfirmOpen() then return end
		if os.clock() - tookAt < Tune.LISTEN_GUARD then return end
		local index = table.find(state.Keybinds, row)
		if not index then return end
		stopListening()

		local platform = state.Platform()
		listening = { Row = row, Slot = slot, Platform = platform, StartedAt = os.clock() }
		vide.batch(function()
			state.ListeningRow(index)
			state.ListeningSlot(slot)
		end)
		stamp(state.ListeningAt, UiClock.Now())
		KeybindsController.SetListening(true)
		if platform == EKeybindsPlatform.Gamepad then GuiService.GuiNavigationEnabled = false end
	end,
	ClearKey = function(row: Types.TKeybindRow, slot: number)
		if row.Keys[slot]() == NONE then return end
		stopListening()
		landKey(row, slot, NONE)
	end,
	-- Each slot that differs from its default is sent back to it, the second after the first.
	ResetKeybind = function(row: Types.TKeybindRow)
		if row.IsDefault() then return end
		stopListening()
		local default = KeybindsCore.GetDefault(state.Platform(), row.Action)
		for slot, value in { default.Primary, default.Alt } do
			if row.Keys[slot]() ~= value then setKey(row, slot, value) end
		end

		local now = UiClock.Now()
		stamp(row.ResetAt, now)
		markSaved(now)
	end,
	-- Every changed row goes home, each a beat after the one above it. One event: the server clears them together.
	ConfirmResetAll = function()
		local now = UiClock.Now()
		local at = now
		for _, row in state.Volumes do
			if row.Value() == row.Default then continue end
			row.Value(row.Default)
			applyVolume(row)
			stamp(row.ResetAt, at)
			at += Tune.RESET_STAGGER
		end
		for _, row in state.Toggles do
			if row.IsOn() == row.Default then continue end
			row.IsOn(row.Default)
			applyToggle(row)
			stamp(row.ResetAt, at)
			at += Tune.RESET_STAGGER
		end
		-- Only the list on show: the other device's keys were not in front of the player.
		for _, row in state.Keybinds do
			if row.IsDefault() then continue end
			stamp(row.ResetAt, at)
			at += Tune.RESET_STAGGER
		end
		stopListening()
		KeybindsCore.Load(state.Platform(), {})

		ClientNetworkSettings.ResetAll.Fire(state.Platform())
		setConfirmOpen(false)
		markSaved(now)
	end,
}

-- A slot is waiting for a key, or has just taken one: the press that bound a key (the pad's B, X or Y) is heard by the
-- screen's own keys too, in either order, and is not also their press.
local function isTakingKey(): boolean
	return listening ~= nil or os.clock() - tookAt < Tune.LISTEN_GUARD
end

-- The row the pad's selection is on: a slider's, a switch's or a keybind's.
local function pickedRow(): (Types.TVolumeRow?, Types.TToggleRow?, Types.TKeybindRow?)
	local index = state.PickedRow()
	local volumes, toggles = #state.Volumes, #state.Toggles
	if index <= volumes then return state.Volumes[index], nil, nil end
	if index <= volumes + toggles then return nil, state.Toggles[index - volumes], nil end
	return nil, nil, state.Keybinds[index - volumes - toggles]
end

-- The slider the pad held is let go: saved once, not at every step.
local function releaseNudge()
	nudgeDirection = 0
	local row = nudged
	nudged = nil
	if row then actions.ReleaseVolume(row) end
end

-- The pad's left and right on the picked row: a slider moves a step, a switch goes off to the left and on to the right,
-- a keybind's row picks its first slot to the left and its second to the right.
local function nudge(direction: number)
	local volume, toggle, keybind = pickedRow()
	if keybind then
		local slot = if direction > 0 then KeybindsCore.SLOT_ALT else KeybindsCore.SLOT_PRIMARY
		if state.PickedSlot() == slot then return end
		SoundsCore.PlayHover()
		state.PickedSlot(slot)
		return
	end
	if volume then
		if nudged ~= volume then releaseNudge() end
		nudged = volume
		actions.DragVolume(volume, math.clamp(volume.Value() + direction * Tune.PAD_STEP, 0, SettingsCore.MAX_VOLUME))
		return
	end
	if not toggle or toggle.IsOn() == (direction > 0) then return end
	SoundsCore.PlayClick()
	actions.SetToggle(toggle, direction > 0)
end

-- Each frame while a pad is on a row: held, a direction steps once, then again after a beat and then steadily.
local function stepNudge(now: number)
	local isOnRow = state.IsOpen() and not state.IsConfirmOpen() and state.PickedRow() ~= 0 and not listening
	local direction = if isOnRow and GamepadController.IsGamepad() then GamepadController.HeldDirection() else 0
	if direction == 0 then
		if nudgeDirection ~= 0 then releaseNudge() end
		return
	end
	if direction == nudgeDirection and now < nudgeAt then return end

	nudgeAt = now + (if direction == nudgeDirection then Tune.PAD_REPEAT_EVERY else Tune.PAD_REPEAT_DELAY)
	nudgeDirection = direction
	nudge(direction)
end

-- The picked row sent home (the pad's Y, its reset button's work).
local function resetPicked()
	if isTakingKey() then return end
	local volume, toggle, keybind = pickedRow()
	if keybind and not keybind.IsDefault() then
		SoundsCore.PlayClick()
		actions.ResetKeybind(keybind)
	elseif volume and volume.Value() ~= volume.Default then
		SoundsCore.PlayClick()
		actions.ResetVolume(volume)
	elseif toggle and toggle.IsOn() ~= toggle.Default then
		SoundsCore.PlayClick()
		actions.ResetToggle(toggle)
	end
end

-- The picked keybind row's picked slot emptied (the pad's X, a right click's work).
local function clearPicked()
	if isTakingKey() then return end
	local _, _, keybind = pickedRow()
	if not keybind or keybind.Keys[state.PickedSlot()]() == NONE then return end
	SoundsCore.PlayClick()
	actions.ClearKey(keybind, state.PickedSlot())
end

-- A press while a slot waits: the key it puts there. Taken processed too, as the pad's buttons arrive while a menu
-- holds the selection; only the waiting list's own keys are taken (a pad's buttons for the pad's), and Escape, which
-- opens Roblox's menu, or the pad's Start or Select stop the wait instead.
local function take(input: InputObject)
	local wait = listening
	if not wait or os.clock() - wait.StartedAt < Tune.LISTEN_GRACE then return end
	local keyCode = input.KeyCode
	local isStop = keyCode == Enum.KeyCode.Escape
		or keyCode == Enum.KeyCode.ButtonStart
		or keyCode == Enum.KeyCode.ButtonSelect
	if isStop then
		SoundsCore.PlayClick()
		stopListening()
		return
	end
	local value = KeybindsCore.InputValue(input)
	if value == NONE or KeybindsCore.PlatformOf(value) ~= wait.Platform then return end

	stopListening()
	tookAt = os.clock()
	landKey(wait.Row, wait.Slot, value)
	SoundsCore.PlayClick()
end

local function updateScale()
	local viewport = Workspace.CurrentCamera.ViewportSize
	local scale = math.max(math.min(viewport.Y / Theme.DESIGN_HEIGHT, viewport.X / Tune.DESIGN_WIDTH), 0.01)
	vide.batch(function()
		state.Scale(scale)
		state.Height(SettingsUI.HeightFor(viewport.Y / scale, topReach() / scale))
	end)
end

-- What the place stands in the top strip that the panel must stay under, in screen px from the top (the lobby's Gems
-- counter). Read again whenever the screen or Roblox's top bar changes size.
function SettingsController.SetTopReach(reach: () -> number)
	topReach = reach
	updateScale()
end

-- The staff row, under DEBUG INFO; the screen is built again with it, so shut it first.
local function addMegaDebug()
	if hasMegaDebug() then return end
	SettingsController.Close()
	local debugIndex = 0
	for index, row in state.Toggles do
		if row.Id ~= ESettings.ShouldShowDebugInfo then continue end
		debugIndex = index
		break
	end

	table.insert(state.Toggles, debugIndex + 1, megaDebugRow)
	hasMegaDebug(true)
end

SettingsController.OnStart = function()
	local function build(): Frame
		return SettingsUI.Build(state, actions)
	end

	vide.mount(function()
		-- Drawn only while it is up or still leaving: shut, the screen costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
		end)
		-- Built the first time it is opened. Nil until then.
		local isOpened = Kept.Opened(isDrawn)
		local shownFor = vide.derive(function(): boolean?
			if not isOpened() then return nil end
			return hasMegaDebug()
		end)

		return create("ScreenGui")({
			Name = "Settings",
			ResetOnSpawn = false,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			DisplayOrder = Tune.DISPLAY_ORDER,
			Enabled = isDrawn,
			-- Scaled from a 1080-tall design: the root is sized 1 / scale so that after its UIScale it fills the
			-- screen.
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					local scale = state.Scale()
					return UDim2.fromScale(1 / scale, 1 / scale)
				end,
				create("UIScale")({ Scale = state.Scale }),
				vide.switch(shownFor)({ [false] = build, [true] = build }),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- The pad's held step repeats on real time.
	RunService.PreRender:Connect(frameLabel("SettingsController", function()
		local now = os.clock()
		stepNudge(now)
		local wait = listening
		if not wait then return end
		-- The waiting slot breathes until a key comes.
		stir(UiClock.Now() + 0.1)
		if wait.Platform == EKeybindsPlatform.Gamepad and now - wait.StartedAt > Tune.PAD_LISTEN_SECONDS then
			stopListening()
		end
	end))

	-- On a pad the selection comes onto the first row and walks whole rows, B shuts the screen (or the confirm over it
	-- first), left and right move the row's control, A flips a switch and Y sends the row home.
	GamepadController.Screen({
		IsOpen = state.IsOpen,
		-- B while a slot waits is the key it takes (take), not the way out.
		Close = function()
			if not isTakingKey() then SettingsController.Close() end
		end,
		Bench = { Open = SettingsController.Open },
		First = GamepadController.FirstIn("Settings", { "Row", "Exit" }),
		Root = GamepadController.RootOf("Settings"),
		Gui = "Settings",
		Keys = {
			{ Key = Enum.KeyCode.ButtonY, Press = resetPicked },
			{ Key = Enum.KeyCode.ButtonX, Press = clearPicked },
		},
	})
	-- A on a row is not a button's press (the row is a card): a switch's row flips it, a keybind's row waits for a key
	-- in its picked slot.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if listening then
			take(input)
			return
		end
		if input.KeyCode ~= Enum.KeyCode.ButtonA or not state.IsOpen() or state.IsConfirmOpen() then return end
		local _, toggle, keybind = pickedRow()
		if keybind then
			SoundsCore.PlayClick()
			actions.Listen(keybind, state.PickedSlot())
			return
		end
		if not toggle then return end
		SoundsCore.PlayClick()
		actions.SetToggle(toggle, not toggle.IsOn())
	end)
	-- A wheel notch is a key too.
	UserInputService.InputChanged:Connect(function(input: InputObject)
		if listening and input.UserInputType == Enum.UserInputType.MouseWheel then take(input) end
	end)
	-- The rows follow the device in hand; a slot waiting for the other device's key stops.
	padInUse.OnChanged:Connect(function()
		stopListening()
		state.Platform(platformInHand())
		vide.batch(function()
			for _, row in state.Keybinds do
				refreshKeybind(row)
			end
		end)
	end)
	GamepadController.Screen({
		IsOpen = state.IsConfirmOpen,
		Close = actions.CancelResetAll,
		First = GamepadController.FirstIn("Settings", { "Cancel" }),
		Root = function(): GuiObject?
			local gui = LocalPlayer.PlayerGui:FindFirstChild("Settings")
			local confirm = if gui then gui:FindFirstChild("Confirm", true) else nil
			return if confirm and confirm:IsA("GuiObject") then confirm else nil
		end,
	})

	local camera = Workspace.CurrentCamera
	camera:GetPropertyChangedSignal("ViewportSize"):Connect(updateScale)
	GuiService:GetPropertyChangedSignal("TopbarInset"):Connect(updateScale)
	updateScale()

	ConsoleController.OnAccess:Connect(addMegaDebug)
	if ConsoleController.IsDeveloper ~= nil then addMegaDebug() end
end

KeybindsCore.OnChanged:Connect(function(action: string, platform: number)
	local row = keybindRowOf[action]
	if row and platform == state.Platform() then refreshKeybind(row) end
end)

-- The saved bindings, each list in place of what this client had.
ServerNetworkSettings.SyncKeybinds.On(function(pc, gamepad)
	KeybindsCore.Load(EKeybindsPlatform.PC, pc)
	KeybindsCore.Load(EKeybindsPlatform.Gamepad, gamepad)
end)

-- The saved values. A slider under the hand keeps the hand's value: it is sent when it is let go.
ServerNetworkSettings.Sync.On(
	function(
		music: number,
		effects: number,
		menu: number,
		isShakeReduced: boolean,
		isDragFire: boolean,
		shouldShowDamage: boolean,
		shouldShowDebug: boolean,
		shouldShowHeadTags: boolean,
		shouldShowRewardFlights: boolean
	)
		local volumes = { music, effects, menu }
		local toggles = {
			[ESettings.IsCameraShakeReduced] = isShakeReduced,
			[ESettings.IsDragFireToAim] = isDragFire,
			[ESettings.ShouldShowDamageNumbers] = shouldShowDamage,
			[ESettings.ShouldShowDebugInfo] = shouldShowDebug,
			[ESettings.ShouldShowHeadTags] = shouldShowHeadTags,
			[ESettings.ShouldShowRewardFlights] = shouldShowRewardFlights,
		}
		vide.batch(function()
			for index, row in state.Volumes do
				if row.IsDragging() then continue end
				row.Value(volumes[index])
				applyVolume(row)
			end
			for _, row in state.Toggles do
				-- The staff row is in no save.
				local isOn = toggles[row.Id]
				if isOn == nil then continue end
				row.IsOn(isOn)
				applyToggle(row)
			end
		end)
	end
)

return Ignis.Register(SettingsController)
