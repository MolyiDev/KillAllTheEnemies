-- The player's settings on this client, in both places: the values the settings screen shows (UI/SettingsUI), what
-- each one does here (the sound buses, the camera's shake, the damage numbers, the debug readout), and the screen's
-- opening and shutting.
-- A change is applied at once and sent to SettingsService to be saved; the saved values arrive once the profile loads.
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
local DamageNumbersController = require(script.Parent.DamageNumbersController)
local DebugInfoController = require(script.Parent.DebugInfoController)
local GamepadController = require(script.Parent.GamepadController)
local TouchFireController = require(script.Parent.TouchFireController)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local SettingsUI = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local ESoundGroups = require(ReplicatedStorage.Types.Enums.Sounds.ESoundGroups)
local Types = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.SettingsUI.Types)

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
	-- Above the HUD, the lobby's screens, the upgrade cards (10) and the hurt vignette (11): a tie with the cards left
	-- their full-screen catch over it, taking every press.
	DISPLAY_ORDER = 15,
	-- RESET ALL sends each changed row home this long after the one above it.
	RESET_STAGGER = 0.05,
	-- The menu sounds slider is heard as it moves: one click each time it crosses this many percent.
	TICK_PERCENT = 10,
	-- The pad's left or right on a slider's row moves it this many percent, again after a beat while held and then
	-- steadily; the left stick counts past this tilt.
	PAD_STEP = 5,
	PAD_REPEAT_DELAY = 0.35,
	PAD_REPEAT_EVERY = 0.06,
	PAD_STICK = 0.5,
})

-- The buses each slider turns, and the level each bus has in the place: a slider is a share of that.
local BUSES: { [number]: { string } } = {
	[ESettings.MusicVolume] = { ESoundGroups.Music },
	[ESettings.SoundEffectsVolume] = { ESoundGroups.Effects },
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

-- Drag Fire To Aim works the touch fire button, so only a device with a touch screen lists it.
local function toggleRows(): { Types.TToggleRow }
	local rows = {
		toggleRow(ESettings.IsCameraShakeReduced, 2, "REDUCE CAMERA SHAKE", "No camera shake; weapon kick stays"),
		toggleRow(ESettings.ShouldShowDamageNumbers, 3, "DAMAGE NUMBERS", "Show the damage each hit deals"),
		toggleRow(ESettings.ShouldShowDebugInfo, 3, "DEBUG INFO", "FPS, ping, enemies and more in the corner"),
	}
	if UserInputService.TouchEnabled then
		table.insert(
			rows,
			2,
			toggleRow(ESettings.IsDragFireToAim, 2, "DRAG FIRE TO AIM", "Drag the fire button to look around")
		)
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
	PickedRow = source(0),
	SavedAt = source(-math.huge),
}

-- The value each slider had when the hand took its knob.
local draggedFrom: { [Types.TVolumeRow]: number } = {}
-- The pad's left (-1) or right (1) held on a row, when it next steps, and the slider it holds.
local nudgeDirection = 0
local nudgeAt = 0
local nudged: Types.TVolumeRow? = nil
-- Screen px from the top that the panel stays under: Roblox's top bar, unless the place stands something lower in its
-- strip (SetTopReach).
local topReach = function(): number
	return GuiService.TopbarInset.Max.Y
end

local SettingsController = {}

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

function SettingsController.Open()
	if state.IsOpen() then return end
	state.IsOpen(true)
	CameraController.SetMouseFreed("Settings", true)
	stamp(state.ToggledAt, UiClock.Now())
end

function SettingsController.Close()
	if not state.IsOpen() then return end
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
	elseif row.Id == ESettings.IsDragFireToAim then
		TouchFireController.IsDragToAim = row.IsOn()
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

local function setToggle(row: Types.TToggleRow, isOn: boolean)
	row.IsOn(isOn)
	applyToggle(row)
	ClientNetworkSettings.SetToggle.Fire(row.Id, isOn)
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
		markSaved(now)
	end,
	ResetToggle = function(row: Types.TToggleRow)
		local now = UiClock.Now()
		setToggle(row, row.Default)
		stamp(row.ResetAt, now)
		markSaved(now)
	end,
	AskResetAll = function()
		setConfirmOpen(true)
	end,
	CancelResetAll = function()
		setConfirmOpen(false)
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

		ClientNetworkSettings.ResetAll.Fire()
		setConfirmOpen(false)
		markSaved(now)
	end,
}

-- The row the pad's selection is on: a slider's or a switch's.
local function pickedRow(): (Types.TVolumeRow?, Types.TToggleRow?)
	local index = state.PickedRow()
	local count = #state.Volumes
	if index <= count then return state.Volumes[index], nil end
	return nil, state.Toggles[index - count]
end

-- Which way the pad is held: the d-pad's left or right, or the left stick tilted past PAD_STICK.
local function padDirection(): number
	for _, gamepad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(gamepad) do
			local key = input.KeyCode
			if key == Enum.KeyCode.DPadLeft and input.UserInputState == Enum.UserInputState.Begin then return -1 end
			if key == Enum.KeyCode.DPadRight and input.UserInputState == Enum.UserInputState.Begin then return 1 end
			if key == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) >= Tune.PAD_STICK then
				return math.sign(input.Position.X)
			end
		end
	end

	return 0
end

-- The slider the pad held is let go: saved once, not at every step.
local function releaseNudge()
	nudgeDirection = 0
	local row = nudged
	nudged = nil
	if row then actions.ReleaseVolume(row) end
end

-- The pad's left and right on the picked row: a slider moves a step, a switch goes off to the left and on to the right.
local function nudge(direction: number)
	local volume, toggle = pickedRow()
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
	local isOnRow = state.IsOpen() and not state.IsConfirmOpen() and state.PickedRow() ~= 0
	local direction = if isOnRow and GamepadController.IsGamepad() then padDirection() else 0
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
	local volume, toggle = pickedRow()
	if volume and volume.Value() ~= volume.Default then
		SoundsCore.PlayClick()
		actions.ResetVolume(volume)
	elseif toggle and toggle.IsOn() ~= toggle.Default then
		SoundsCore.PlayClick()
		actions.ResetToggle(toggle)
	end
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

SettingsController.OnStart = function()
	vide.mount(function()
		-- Drawn only while it is up or still leaving: shut, the screen costs nothing.
		local isDrawn = vide.derive(function(): boolean
			return state.IsOpen() or state.Now() - state.ToggledAt() < Tune.LEAVE_SECONDS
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
				SettingsUI.Build(state, actions),
			}),
		})
	end, LocalPlayer:WaitForChild("PlayerGui"))

	-- The pad's held step repeats on real time.
	RunService.PreRender:Connect(function()
		stepNudge(os.clock())
	end)

	-- On a pad the selection comes onto the first row and walks whole rows, B shuts the screen (or the confirm over it
	-- first), left and right move the row's control, A flips a switch and Y sends the row home.
	GamepadController.Screen({
		IsOpen = state.IsOpen,
		Close = SettingsController.Close,
		First = GamepadController.FirstIn("Settings", { "Row", "Exit" }),
		Root = GamepadController.RootOf("Settings"),
		Gui = "Settings",
		Keys = {
			{ Key = Enum.KeyCode.ButtonY, Press = resetPicked },
		},
	})
	-- A on a row is not a button's press (the row is a card): a switch's row flips it.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.KeyCode ~= Enum.KeyCode.ButtonA or not state.IsOpen() or state.IsConfirmOpen() then return end
		local _, toggle = pickedRow()
		if not toggle then return end
		SoundsCore.PlayClick()
		actions.SetToggle(toggle, not toggle.IsOn())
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
end

-- The saved values. A slider under the hand keeps the hand's value: it is sent when it is let go.
ServerNetworkSettings.Sync.On(
	function(
		music: number,
		effects: number,
		menu: number,
		isShakeReduced: boolean,
		isDragFire: boolean,
		shouldShowDamage: boolean,
		shouldShowDebug: boolean
	)
		local volumes = { music, effects, menu }
		local toggles = {
			[ESettings.IsCameraShakeReduced] = isShakeReduced,
			[ESettings.IsDragFireToAim] = isDragFire,
			[ESettings.ShouldShowDamageNumbers] = shouldShowDamage,
			[ESettings.ShouldShowDebugInfo] = shouldShowDebug,
		}
		vide.batch(function()
			for index, row in state.Volumes do
				if row.IsDragging() then continue end
				row.Value(volumes[index])
				applyVolume(row)
			end
			for _, row in state.Toggles do
				row.IsOn(toggles[row.Id])
				applyToggle(row)
			end
		end)
	end
)

return Ignis.Register(SettingsController)
