-- The fire button on a touch screen, the one button this game adds to Roblox's own touch controls (the thumbstick and
-- the jump button), in both places wherever a gun is in hand. Held, the gun fires; held still a moment, a lock rises
-- above it, and let go on the lock the gun aims and fires by itself (WeaponController.IsAutoFire) until the button is
-- pressed again. With Drag Fire To Aim on (SettingsController), dragging the held button turns the view as a drag on
-- the open screen does.
--
-- The button stands up and to the left of Roblox's jump button, sized from it, so it follows the default controls on
-- every device (create.roblox.com, cross-platform design). A touch's Position and a frame's AbsolutePosition are one
-- space (UI.md, "A GUI mouse event is in RAW screen space").
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local vide = require(ReplicatedStorage.Packages.vide)
local CameraController = require(script.Parent.CameraController)
local GamepadController = require(script.Parent.GamepadController)
local WeaponController = require(script.Parent.WeaponController)
local SettingsCore = require(ReplicatedStorage.GlobalShared.Core.SettingsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local FireButton = require(script.FireButton)
local ESettings = require(ReplicatedStorage.Types.Enums.ESettings)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

local LocalPlayer = Players.LocalPlayer

local Tune = table.freeze({
	-- The button against the jump button's diameter: its own, and its middle from the jump's.
	SIZE = 1.2,
	OFFSET = Vector2.new(-1.25, -1.15),
	-- Roblox's jump button when its gui is not there yet (TouchJump): SMALL_JUMP px on a screen whose short side is
	-- SMALL_SCREEN px or less, else LARGE_JUMP, inset from the bottom right corner by its own size.
	SMALL_SCREEN = 500,
	SMALL_JUMP = 70,
	LARGE_JUMP = 120,
	-- The lock rises only for a hold kept this long with the finger and the view still: a tap to shoot, or a drag
	-- turning the view, shows nothing. Still is the finger within STILL_SLOP of the button's diameter of where it
	-- settled and the view within STILL_DEGREES of where it looked.
	OFFER_DELAY = 0.4,
	STILL_SLOP = 0.15,
	STILL_DEGREES = 2,
	-- Up, the finger may slide toward the lock (within this cosine of the way to it) without taking it away.
	TOWARD_COS = 0.7,
	-- The touch gui and its jump button are looked for again this often while missing.
	FIND_SECONDS = 1,
	-- Haptics (GamepadController.Rumble drives a phone's motor too): onto the lock, locked, let go.
	OVER_RUMBLE = 0.25,
	LOCK_RUMBLE = 0.55,
	UNLOCK_RUMBLE = 0.3,
	RUMBLE_SECONDS = 0.05,
	DISPLAY_ORDER = 1,
})

local STILL_COS = math.cos(math.rad(Tune.STILL_DEGREES))

local TouchFireController = {}

-- Drag Fire To Aim: dragging the held button turns the view (SettingsController sets it from the saved setting; its
-- default until the profile's word arrives).
TouchFireController.IsDragToAim = SettingsCore.Toggles[ESettings.IsDragFireToAim].Default

local state = FireButton.State()
local root: Frame? = nil
local jumpButton: GuiObject? = nil
local foundAt = -math.huge
-- The button's place is worked out again only once the jump button or the screen has moved or changed size: a frame's
-- AbsolutePosition or AbsoluteSize read every frame is a reflection call each, and the layout it may have to run.
local isLayoutStale = true
local jumpWatches: { RBXScriptConnection } = {}
-- The finger on the button, and where it was at its last move.
local touch: InputObject? = nil
local lastPosition = Vector2.zero
-- Where the finger and the view last settled, and when: the lock waits for them to hold still (Tune.OFFER_DELAY).
local stillPosition = Vector2.zero
local stillLook = Vector3.zAxis
local stillAt = -math.huge
-- Why the button is hidden, as last printed.
local hiddenReason: string? = nil
-- The wall clock (time()) of the next drawing report after it shows, and how many are left.
local reportAt = math.huge
local reportsLeft = 0
-- The button's clock runs while a gesture lands or the finger is on it.
local stir = UiClock.Motion(state.Now)

local function wake(now: number)
	stir(now + FireButton.LONGEST)
end

-- Writes a source only when its value changes, stamping `at` (if given) and waking the clock.
local function set(value: any, to: any, at: vide.Source<number>?, now: number)
	if value() == to then return end
	value(to)
	if not at then return end
	at(now)
	wake(now)
end

local function markLayoutStale()
	isLayoutStale = true
end

-- Keeps `jumpButton` to Roblox's, looked for again now and then while it is missing.
local function findJumpButton(now: number)
	local button = jumpButton
	if button and button.Parent then return end
	if button then
		jumpButton = nil
		for _, watch in jumpWatches do
			watch:Disconnect()
		end
		table.clear(jumpWatches)
		isLayoutStale = true
	end
	if now - foundAt < Tune.FIND_SECONDS then return end
	foundAt = now
	local touchGui = LocalPlayer.PlayerGui:FindFirstChild("TouchGui")
	local found = if touchGui then touchGui:FindFirstChild("JumpButton", true) else nil
	if not found or not found:IsA("GuiObject") then return end
	jumpButton = found
	jumpWatches[1] = found:GetPropertyChangedSignal("AbsolutePosition"):Connect(markLayoutStale)
	jumpWatches[2] = found:GetPropertyChangedSignal("AbsoluteSize"):Connect(markLayoutStale)
	isLayoutStale = true
end

-- The jump button's middle and diameter in AbsolutePosition space, or where Roblox puts it on this screen.
local function jumpGeometry(frame: Frame): (Vector2, number)
	local button = jumpButton
	if button then
		local size = button.AbsoluteSize
		return button.AbsolutePosition + size * 0.5, size.X
	end

	local corner = frame.AbsolutePosition + frame.AbsoluteSize
	local isSmall = math.min(frame.AbsoluteSize.X, frame.AbsoluteSize.Y) <= Tune.SMALL_SCREEN
	local side = if isSmall then Tune.SMALL_JUMP else Tune.LARGE_JUMP
	local fromCorner = if isSmall
		then Vector2.new(side * 1.5 - 10, side + 20)
		else Vector2.new(side * 1.5 - 10, side * 1.75)
	return corner - fromCorner + Vector2.new(side, side) * 0.5, side
end

local function layout(now: number, frame: Frame)
	findJumpButton(now)
	if not isLayoutStale then return end
	isLayoutStale = false
	local jumpCenter, jumpSize = jumpGeometry(frame)
	local center = jumpCenter + Tune.OFFSET * jumpSize - frame.AbsolutePosition
	set(state.Center, Vector2.new(math.round(center.X), math.round(center.Y)), nil, now)
	set(state.Size, math.round(jumpSize * Tune.SIZE), nil, now)
end

local function setLocked(isLocked: boolean, now: number)
	if state.IsLocked() == isLocked then return end
	set(state.IsLocked, isLocked, state.LockedAt, now)
	WeaponController.IsAutoFire = isLocked
	if isLocked then
		uiSounds.Play("CountLand")
		GamepadController.Rumble(Tune.LOCK_RUMBLE, Tune.RUMBLE_SECONDS * 2)
	else
		SoundsCore.PlayClick()
		GamepadController.Rumble(Tune.UNLOCK_RUMBLE, Tune.RUMBLE_SECONDS)
	end
end

-- The finger and the view settle here: the lock's wait starts again.
local function settle(position: Vector2, now: number)
	stillPosition = position
	stillLook = CameraController.AimCFrame.LookVector
	stillAt = now
end

-- The lock goes back down: the finger or the view moved on.
local function withdraw(now: number)
	set(state.IsOffered, false, state.OfferedAt, now)
	set(state.IsOverLock, false, state.OverAt, now)
end

-- The finger lets go (or the button goes away under it): on the lock, auto-fire comes on.
local function release(now: number)
	if not touch then return end
	touch = nil
	if state.IsOverLock() then setLocked(true, now) end
	WeaponController.IsTouchTriggerDown = false
	vide.batch(function()
		set(state.IsHeld, false, state.HeldAt, now)
		set(state.IsOffered, false, state.OfferedAt, now)
		set(state.IsOverLock, false, state.OverAt, now)
	end)
end

-- A press on the button fires; pressed while auto-fire is on, it hands the trigger back to the finger.
local function press(input: InputObject)
	if touch or input.UserInputType ~= Enum.UserInputType.Touch then return end
	if input.UserInputState ~= Enum.UserInputState.Begin or not state.IsShown() then return end

	local now = UiClock.Now()
	touch = input
	lastPosition = Vector2.new(input.Position.X, input.Position.Y)
	settle(lastPosition, now)
	WeaponController.IsTouchTriggerDown = true
	vide.batch(function()
		setLocked(false, now)
		set(state.IsHeld, true, state.HeldAt, now)
	end)
end

local function move(input: InputObject)
	if input ~= touch then return end
	local frame = root
	if not frame then return end

	local now = UiClock.Now()
	local position = Vector2.new(input.Position.X, input.Position.Y)
	local delta = position - lastPosition
	lastPosition = position

	local lockAt, reach = FireButton.LockAt(state.Center(), state.Size())
	local lockPosition = frame.AbsolutePosition + lockAt
	-- Off where it settled, the finger is dragging the view: the lock goes and waits for it to hold still again. Up,
	-- the lock lets the finger slide its way.
	local moved = position - stillPosition
	if moved.Magnitude > state.Size() * Tune.STILL_SLOP then
		local toLock = lockPosition - stillPosition
		local isToward = state.IsOffered() and moved:Dot(toLock) >= Tune.TOWARD_COS * moved.Magnitude * toLock.Magnitude
		if not isToward then
			withdraw(now)
			settle(position, now)
		end
	end

	local isOver = state.IsOffered() and (position - lockPosition).Magnitude <= reach
	if isOver ~= state.IsOverLock() then
		set(state.IsOverLock, isOver, state.OverAt, now)
		if isOver then
			uiSounds.Count(0)
			GamepadController.Rumble(Tune.OVER_RUMBLE, Tune.RUMBLE_SECONDS)
		end
	end
	-- With the lock up the finger is choosing, not aiming: the view holds still under it.
	if TouchFireController.IsDragToAim and not state.IsOffered() and delta ~= Vector2.zero then
		CameraController.Pan(delta)
	end
end

-- Why the button is hidden, nil while it shows.
local function whyHidden(): string?
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then
		return `input {UserInputService.PreferredInput.Name}`
	end
	if not GuiService.TouchControlsEnabled then return "touch controls off" end
	if not WeaponController.IsArmed then return "not armed" end
	if CameraController.IsMouseFreed() then return "mouse freed" end
	return nil
end

-- How the button is drawn, for the developer console: on a phone it said "shown" and nothing was on screen, while
-- Studio's phone emulator drew it. Its clock against the wall clock, where and how big, the jump button it is sized
-- from, what keeps it off, and the first opaque piece drawn over its middle.
local function report(frame: Frame, now: number)
	local gui = frame:FindFirstAncestorOfClass("ScreenGui")
	local button = frame:FindFirstChild("FireButton") :: GuiObject?
	local scale = if button then button:FindFirstChildOfClass("UIScale") else nil
	local jump = jumpButton
	local lines = {
		`clock {string.format("%.2f", now - state.ShownAt())} drawn {string.format(
			"%.2f",
			state.Now() - state.ShownAt()
		)}`,
		`center {state.Center()} size {state.Size()} root {frame.AbsolutePosition} {frame.AbsoluteSize}`,
		if jump then `jump {jump.AbsolutePosition} {jump.AbsoluteSize} visible {jump.Visible}` else "jump not found",
		`gui {gui and gui.Enabled} fade {UiFade.IsUp()} button {button and button.Visible} {button and button.AbsoluteSize} scale {scale and scale.Scale}`,
	}
	if button then
		local middle = button.AbsolutePosition + button.AbsoluteSize * 0.5
		for _, over in LocalPlayer.PlayerGui:GetGuiObjectsAtPosition(middle.X, middle.Y) do
			if over:IsDescendantOf(frame) then break end
			local isImage = over:IsA("ImageLabel") or over:IsA("ImageButton")
			if over.BackgroundTransparency < 1 or (isImage and (over :: ImageLabel).ImageTransparency < 1) then
				table.insert(lines, `under {over:GetFullName()}`)
				break
			end
		end
	end
	print(`[TouchFire] {table.concat(lines, "\n")}`)
end

-- One frame, run inside a batch: the sources are written together.
local function updateFrame()
	local frame = root
	if not frame then return end
	local now = UiClock.Now()

	-- Printed on change (the developer console, /console): on a phone it came up a while into a match, cause unknown.
	local reason = whyHidden()
	if reason ~= hiddenReason then
		hiddenReason = reason
		print(`[TouchFire] {reason or "shown"}`)
		reportAt = if reason then math.huge else time() + 1
		reportsLeft = 2
	end
	if time() >= reportAt then
		report(frame, now)
		reportsLeft -= 1
		reportAt = if reportsLeft > 0 then time() + 5 else math.huge
	end
	local isShown = reason == nil
	set(state.IsShown, isShown, state.ShownAt, now)
	if isShown then
		layout(now, frame)
	else
		release(now)
	end

	if touch then
		-- The view turned (another finger, or the drag before the lock was up): the lock goes and waits again.
		if CameraController.AimCFrame.LookVector:Dot(stillLook) < STILL_COS then
			withdraw(now)
			settle(lastPosition, now)
		end
		if not state.IsOffered() and now - stillAt >= Tune.OFFER_DELAY then
			set(state.IsOffered, true, state.OfferedAt, now)
		end
	end

	-- The breath keeps the UI's rate (UiClock.HasStepped), as the HUD's update does: locked, it runs most of a fight.
	if state.IsLocked() and UiClock.HasStepped() then state.Breath(now) end
	-- Held, the chevron bobs.
	if touch then stir(now) end
end

TouchFireController.OnStart = function()
	-- Only a touch screen ever shows it; a device that cannot touch builds nothing.
	if not UserInputService.TouchEnabled then return end
	local playerGui = LocalPlayer:WaitForChild("PlayerGui")

	vide.mount(function()
		local frame = vide.create("Frame")({
			Name = "Root",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			FireButton.Build(state, { InputBegan = press }),
		}) :: Frame
		root = frame

		return vide.create("ScreenGui")({
			Name = "TouchFire",
			ScreenInsets = Enum.ScreenInsets.None,
			ResetOnSpawn = false,
			DisplayOrder = Tune.DISPLAY_ORDER,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Enabled = function()
				return UiFade.IsUp() and (state.IsShown() or state.Now() - state.ShownAt() < FireButton.HIDE)
			end,
			UiFade.Group({ frame }),
		})
	end, playerGui)

	local frame = root :: Frame
	frame:GetPropertyChangedSignal("AbsolutePosition"):Connect(markLayoutStale)
	frame:GetPropertyChangedSignal("AbsoluteSize"):Connect(markLayoutStale)
	UserInputService.InputChanged:Connect(move)
	UserInputService.InputEnded:Connect(function(input: InputObject)
		if input == touch then release(UiClock.Now()) end
	end)
	RunService.PreRender:Connect(frameLabel("TouchFireController", function()
		vide.batch(updateFrame)
	end))
end

return Ignis.Register(TouchFireController)
