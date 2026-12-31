-- Tells the server what only this client knows of how the player is doing (VisitsService): the device, the screen open,
-- the frame rate, the memory, the graphics, how long since a press, and whether the loading screen has lifted. Said every
-- VisitsCore.PULSE_SECONDS and as a screen opens or shuts, so the last word is never far from the moment they leave,
-- and no word at all is a game that stopped.
local GuiService = game:GetService("GuiService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Stats = game:GetService("Stats")
local UserInputService = game:GetService("UserInputService")
local VRService = game:GetService("VRService")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local DebugInfoController = require(script.Parent.DebugInfoController)
local GamepadController = require(script.Parent.GamepadController)
local GraphicsQualityController = require(script.Parent.GraphicsQualityController)
local VisitsCore = require(ReplicatedStorage.GlobalShared.Core.VisitsCore)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local NetworkMeta = require(StarterPlayer.StarterPlayerScripts.GlobalClient.NetworkMeta)
local TCharacterEvents = require(ReplicatedStorage.Types.Events.TCharacterEvents)

local ClientNetworkAnalytics = NetworkMeta.Client.Analytics

local Tune = table.freeze({
	LOOK_SECONDS = 1,
	-- A touch screen with its short side at least this many px is a tablet.
	TABLET_PX = 600,
	-- A rate counted over less than this says little: the last one stands.
	FPS_SECONDS = 2,
	MAX_U16 = 65535,
})

local VisitController = {}

local lastInputAt = os.clock()
local lastPointer = Vector2.zero
local selfHumanoid: Humanoid? = nil
local isDeviceTold = false
local fps = 0
local framesAt = 0
local countedAt = os.clock()

local function u16(value: number): number
	return math.clamp(math.floor(value), 0, Tune.MAX_U16)
end

local function deviceName(viewport: Vector2): string
	if VRService.VREnabled then return "VR" end
	if GuiService:IsTenFootInterface() then return "Console" end
	if UserInputService.PreferredInput ~= Enum.PreferredInput.Touch then return "Computer" end
	return if math.min(viewport.X, viewport.Y) >= Tune.TABLET_PX then "Tablet" else "Phone"
end

-- The place in VisitsCore.SCREENS of the screen in front, 0 for none.
local function openScreen(): number
	local front = 0
	for _, spec in GamepadController.Screens do
		local index = table.find(VisitsCore.SCREENS, spec.Name or spec.Gui or "")
		if index and index > front and spec.IsOpen() then front = index end
	end

	return front
end

-- A press is an event, but a stick or a key held is not told again: a body walking or a pointer moved counts too.
local function watchHeld(now: number)
	local pointer = UserInputService:GetMouseLocation()
	local humanoid = selfHumanoid
	local isMoving = humanoid ~= nil and humanoid.MoveDirection.Magnitude > 0
	if pointer ~= lastPointer or isMoving then lastInputAt = now end
	lastPointer = pointer
end

local function tellDevice()
	local viewport = Workspace.CurrentCamera.ViewportSize
	-- 1 by 1 until the window is up.
	if viewport.X <= 1 then return end
	isDeviceTold = true
	local index = table.find(VisitsCore.DEVICES, deviceName(viewport)) or 0
	ClientNetworkAnalytics.Device.Fire(index, u16(viewport.X), u16(viewport.Y))
end

local function pulse(now: number, screen: number)
	local elapsed = now - countedAt
	if elapsed >= Tune.FPS_SECONDS then
		local frames = DebugInfoController.Frames()
		fps = (frames - framesAt) / elapsed
		framesAt, countedAt = frames, now
	end
	ClientNetworkAnalytics.Pulse.Fire(
		screen,
		u16(fps),
		u16(Stats:GetTotalMemoryUsageMb()),
		u16(now - lastInputAt),
		LoadingGate.IsLifted,
		GuiService.MenuIsOpen,
		GraphicsQualityController.Level(),
		math.round(GraphicsQualityController.Scale() * 100)
	)
end

local function watch()
	local toldAt = -math.huge
	local toldScreen = 0
	local wasLifted = false
	local wasMenuOpen = false
	while true do
		local now = os.clock()
		if not isDeviceTold then tellDevice() end
		watchHeld(now)
		local screen = openScreen()
		local isNews = screen ~= toldScreen or LoadingGate.IsLifted ~= wasLifted or GuiService.MenuIsOpen ~= wasMenuOpen
		if isNews or now - toldAt >= VisitsCore.PULSE_SECONDS then
			toldAt, toldScreen = now, screen
			wasLifted, wasMenuOpen = LoadingGate.IsLifted, GuiService.MenuIsOpen
			pulse(now, screen)
		end
		task.wait(Tune.LOOK_SECONDS)
	end
end

VisitController.OnStart = function()
	local function touch()
		lastInputAt = os.clock()
	end
	UserInputService.InputBegan:Connect(touch)
	UserInputService.InputEnded:Connect(touch)
	task.spawn(watch)
end

VisitController.OnSelfCharacterAdded = function(character)
	selfHumanoid = character.Humanoid
end :: TCharacterEvents.OnCharacterAdded

VisitController.OnSelfCharacterRemoving = function()
	selfHumanoid = nil
end :: TCharacterEvents.OnCharacterRemoving

return Ignis.Register(VisitController)
