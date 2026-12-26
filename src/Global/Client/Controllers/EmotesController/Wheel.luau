-- The emote wheel's hand: the key held, what points, what is let go (UI/EmoteWheel draws it). The match goes on under it:
-- the player walks, the view stands still, the gun holds (CameraController.SetPointing), and the world and the HUD's
-- middle step back. It never stands over a screen, a scene or a down, and shuts as one comes.
-- Held it opens, let go it plays what is pointed at; a tap plays the last one again. On a pad the same button may be
-- another's too (AUTO-SKIP, the lobby's LAB): that one acts on the tap, as it is let go (Acts).
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local BlurController = require(script.Parent.Parent.BlurController)
local CameraController = require(script.Parent.Parent.CameraController)
local GamepadController = require(script.Parent.Parent.GamepadController)
local KeybindsController = require(script.Parent.Parent.KeybindsController)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local EmotesCore = require(ReplicatedStorage.GlobalShared.Core.EmotesCore)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EmoteButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteButton)
local EmoteWheel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EmoteWheel)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local LoadingGate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.LoadingGate)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Switched = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Switched)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local ESystems = require(ReplicatedStorage.Types.Enums.ESystems)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)

local source = vide.source

local Wheel = {}

local Tune = table.freeze({
	-- A press let go before this is a tap; one held past it opens the wheel.
	TAP_SECONDS = 0.18,
	-- The mouse's way from the middle, px of a 1080-tall screen: where a slot begins, and as far as it is counted, so
	-- the way back is as short from a wide throw as from a small one.
	MOUSE_FROM = 34,
	MOUSE_MOST = 110,
	-- The stick's tilt that points, the tilt it has to fall under to let go of the pick, and how long after: a thumb off
	-- the stick a hair before the button still plays what it pointed at.
	STICK_FROM = 0.5,
	STICK_BACK = 0.3,
	STICK_GRACE = 0.12,
	-- A neighbour is picked only this many degrees past the line between the two, so a hand on the line never flickers.
	STICKY_DEG = 5,
	-- Let go, the stick is on its way back: the view waits for it this long at most.
	STICK_HOME = 0.35,
	-- The rumble of a slot passed and of one played.
	TICK = 0.14,
	TICK_SECONDS = 0.03,
	PLAY = 0.45,
	PLAY_SECONDS = 0.09,
	DISPLAY_ORDER = 9,
})

local emotes: any = nil
local now = source(UiClock.Now())
local stir = UiClock.Motion(now)
local slots = source({} :: { EmoteWheel.TSlot })
local picked = source(0)
local played = source(0)
local openedAt = source(-math.huge)
local letGoAt = source(-math.huge)
local isUp = source(false)
local isLatched = source(false)
-- What it is worked with, held from its opening on: a pad set down half way would change its middle.
local hub = source("Dot" :: "Dot" | "Stick" | "Close")
local height = source(1080)
local button = source(nil :: GuiObject?)

-- The press of the key under way, or the last one: when it went down (os.clock), whether it may still open the wheel or
-- play, and whether the wheel was up for it.
local press = { At = -math.huge, IsLive = false, HasOpened = false }
-- The mouse's way from the middle (px), the stick's last tilt past STICK_FROM, and when it last had one.
local reach = Vector2.zero
local tiltedAt = -math.huge
local stepping: RBXScriptConnection? = nil
-- What is drawn of it, once built.
local drawn: Frame? = nil
local releaseBack: (() -> ())? = nil
-- The mouse was free and is held where it stands meanwhile.
local hasHeldMouse = false
-- The view is let go of on its own a moment after (the stick's way home, a click's end).
local homingFrom = 0
local homing: RBXScriptConnection? = nil

-- Whether the wheel may be up now: nothing covers the match, and the player can play one.
local function canOpen(): boolean
	return LoadingGate.IsLifted
		and Switched.IsSystemOn(ESystems.Emotes)
		and emotes.IsLoaded()
		and emotes.CanPlay()
		and not UiFade.IsHidden()
		and not CameraController.IsScripted()
		and not CameraController.IsMouseFreed()
		and not GamepadController.IsMenuOpen()
		and not GuiService.MenuIsOpen
end

local function stopHoming()
	if not homing then return end
	homing:Disconnect()
	homing = nil
end

-- Gives the view and the gun back, once the stick is home and the click that picked is over.
local function letView()
	stopHoming()
	homingFrom = os.clock()
	local function step()
		local isTilted = Pad.RightStick().Magnitude > 0
		local isWaiting = os.clock() - homingFrom < Tune.STICK_HOME
		if (isTilted and isWaiting) or (isLatched() and KeybindsCore.IsHeld(EKeybinds.Fire)) then return end
		stopHoming()
		CameraController.SetPointing(false)
	end
	homing = RunService.PreRender:Connect(frameLabel("EmoteWheelHome", step))
	step()
end

-- A free mouse is held where it stands while it points, so it is back where it was after, and its moves are read as a
-- locked one's are.
local function holdMouse(isHeld: boolean)
	if isHeld then
		if hub() ~= "Dot" or UserInputService.MouseBehavior ~= Enum.MouseBehavior.Default then return end
		hasHeldMouse = true
		UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition
		return
	end
	if not hasHeldMouse then return end
	hasHeldMouse = false
	if UserInputService.MouseBehavior == Enum.MouseBehavior.LockCurrentPosition then
		UserInputService.MouseBehavior = Enum.MouseBehavior.Default
	end
end

local function readSlots()
	local owned = emotes.Owned()
	local ids = EmotesCore.WheelOf(emotes.Layout())
	local list = table.create(#ids)
	for index, id in ids do
		local emote = DataCore.Emotes.ById[id]
		list[index] = { Emote = emote, IsOwned = emote ~= nil and owned[id] == true }
	end
	slots(list)
end

-- What is in its middle for whoever opens it now, `by` a button pressed or not.
local function hubOf(by: GuiObject?): "Dot" | "Stick" | "Close"
	return if by or Pad.IsTouch() then "Close" elseif Pad.IsActive() then "Stick" else "Dot"
end

-- Takes the wheel down: `slot` is what it was let go on (0: nothing).
local function shut(slot: number)
	if not isUp() then return end
	if stepping then stepping:Disconnect() end
	stepping = nil
	if releaseBack then releaseBack() end
	releaseBack = nil
	press.IsLive = false
	local held = slots()[slot]
	local emote = if held and held.IsOwned then held.Emote else nil
	local at = UiClock.Now()
	stir(at + EmoteWheel.SHUT_SECONDS)
	vide.batch(function()
		now(at)
		letGoAt(at)
		played(if emote then slot else 0)
		isUp(false)
	end)
	BlurController.SetSoft(false)
	holdMouse(false)
	letView()
	if emote then
		SoundsCore.PlayClick()
		GamepadController.Rumble(Tune.PLAY, Tune.PLAY_SECONDS)
		emotes.Play(emote.Id)
	elseif held then
		uiSounds.Play("Back")
	end
end

local function point(slot: number)
	if slot == picked() then return end
	local at = UiClock.Now()
	vide.batch(function()
		now(at)
		picked(slot)
	end)
	stir(at + EmoteWheel.PICK_SECONDS)
	if slot == 0 then return end
	SoundsCore.PlayHover()
	GamepadController.Rumble(Tune.TICK, Tune.TICK_SECONDS)
end

-- The slot the way `toward` (y down) points at, the one already picked kept a little past its edge.
local function slotToward(toward: Vector2): number
	local count = #slots()
	local turn = math.deg(math.atan2(toward.X, -toward.Y))
	local current = picked()
	if current > 0 then
		local off = math.abs((turn - (current - 1) * 360 / count + 180) % 360 - 180)
		if off <= 180 / count + Tune.STICKY_DEG then return current end
	end
	return math.round(turn / 360 * count) % count + 1
end

local function readMouse()
	local unit = Workspace.CurrentCamera.ViewportSize.Y / 1080
	reach += UserInputService:GetMouseDelta()
	local most = Tune.MOUSE_MOST * unit
	if reach.Magnitude > most then reach = reach.Unit * most end
	point(if reach.Magnitude < Tune.MOUSE_FROM * unit then 0 else slotToward(reach))
end

local function readStick()
	local tilt = Pad.RightStick()
	if tilt.Magnitude >= Tune.STICK_FROM then
		tiltedAt = os.clock()
		point(slotToward(Vector2.new(tilt.X, -tilt.Y)))
	elseif tilt.Magnitude < Tune.STICK_BACK and os.clock() - tiltedAt > Tune.STICK_GRACE then
		point(0)
	end
end

local function step()
	if not canOpen() then
		shut(0)
		return
	end
	height(Workspace.CurrentCamera.ViewportSize.Y)
	local kind = hub()
	if kind == "Dot" then
		-- The PlayerModule puts back a behaviour it once set itself (a right-drag's), and this is the same one.
		if hasHeldMouse then UserInputService.MouseBehavior = Enum.MouseBehavior.LockCurrentPosition end
		readMouse()
	elseif kind == "Stick" then
		readStick()
	end
end

local function open(shouldLatch: boolean, by: GuiObject?)
	if isUp() or not canOpen() then return end
	stopHoming()
	readSlots()
	reach = Vector2.zero
	tiltedAt = -math.huge
	local at = UiClock.Now()
	stir(at + EmoteWheel.OPEN_SECONDS)
	vide.batch(function()
		now(at)
		hub(hubOf(by))
		height(Workspace.CurrentCamera.ViewportSize.Y)
		button(by)
		isLatched(shouldLatch)
		picked(0)
		played(0)
		openedAt(at)
		letGoAt(math.huge)
		isUp(true)
	end)
	CameraController.SetPointing(true)
	BlurController.SetSoft(true)
	holdMouse(true)
	-- A card dealt, in a place whose sounds have no wheel.
	if not SoundsCore.PlayFlatNamed("Emotes", "Wheel") then uiSounds.Play("Deal") end
	releaseBack = GamepadController.PushBack(function()
		shut(0)
	end)
	stepping = RunService.PreRender:Connect(frameLabel("EmoteWheel", step))
end

-- Opens the wheel as a held key would, and shuts it with nothing played (the benchmark's).
function Wheel.Open()
	open(true)
end

function Wheel.Shut()
	shut(0)
end

-- Whether a press of the wheel's key let go now was a tap (AUTO-SKIP and LAB share the pad's D-pad left with it): any
-- that opened no wheel, however long, so where the wheel may not open the button is the other one's whole.
function Wheel.IsTap(): boolean
	return not press.HasOpened
end

-- Whether a press (`isDown`) or a release of `input` is the moment another action on that key acts: at once, or for the
-- wheel's own key as a tap of it is let go.
function Wheel.Acts(isDown: boolean, input: InputObject): boolean
	if not KeybindsCore.IsBound(EKeybinds.Emotes, KeybindsCore.InputValue(input)) then return isDown end
	return not isDown and Wheel.IsTap()
end

-- Whether another action has this key too (the pad's D-pad left, by default), so a tap is that one's and plays no emote.
local function isShared(input: InputObject): boolean
	local value = KeybindsCore.InputValue(input)
	for _, action in EKeybinds do
		if action ~= EKeybinds.Emotes and KeybindsCore.IsBound(action, value) then return true end
	end

	return Wheel.IsTaken ~= nil and Wheel.IsTaken(input.KeyCode)
end

-- A place's own pad buttons that are no keybind (the lobby's cards): set by it.
Wheel.IsTaken = nil :: ((key: Enum.KeyCode) -> boolean)?

local function onKey(isDown: boolean, input: InputObject)
	if isDown then
		-- Up from a tap: the next press picks.
		if isUp() then
			press = { At = os.clock(), IsLive = false, HasOpened = true }
			if isLatched() then shut(picked()) end
			return
		end
		press = { At = os.clock(), IsLive = true, HasOpened = false }
		local mine = press
		task.delay(Tune.TAP_SECONDS, function()
			if press ~= mine or not mine.IsLive or isUp() then return end
			open(false)
			mine.HasOpened = isUp()
		end)
		return
	end

	local mine = press
	if not mine.IsLive then return end
	local isTap = Wheel.IsTap() and os.clock() - mine.At < Tune.TAP_SECONDS
	-- A step later: the window losing focus lets every key go too (KeybindsController), and that plays nothing.
	task.defer(function()
		if not mine.IsLive then return end
		mine.IsLive = false
		if isUp() and not isLatched() then
			shut(picked())
			return
		end
		if not isTap or isUp() or isShared(input) then return end
		local last = emotes.Last()
		if last == 0 then
			open(true)
		elseif canOpen() then
			emotes.Play(last)
		end
	end)
end

local function isOver(piece: GuiObject?, at: Vector2): boolean
	if not piece then return false end
	local from = at - piece.AbsolutePosition
	return from.X >= 0 and from.Y >= 0 and from.X <= piece.AbsoluteSize.X and from.Y <= piece.AbsoluteSize.Y
end

function Wheel.Build(controller: any)
	emotes = controller

	KeybindsController.Bind(EKeybinds.Emotes, onKey)
	-- Up from a tap, a click picks.
	KeybindsController.Bind(EKeybinds.Fire, function(isDown: boolean)
		if isDown and isUp() and isLatched() and hub() ~= "Close" then shut(picked()) end
	end)
	EmoteButton.OnPressed:Connect(function(by: GuiObject)
		if isUp() then
			shut(0)
		else
			open(true, by)
		end
	end)
	-- A finger down anywhere but on the wheel shuts it, and does what it came to do.
	UserInputService.InputBegan:Connect(function(input: InputObject)
		if input.UserInputType ~= Enum.UserInputType.Touch or not isUp() or hub() ~= "Close" then return end
		-- The hand button answers for itself (OnPressed), and the wheel's square for what is on it (Pressed).
		local at = Vector2.new(input.Position.X, input.Position.Y)
		local wheel = if drawn then drawn:FindFirstChild("Wheel", true) :: GuiObject? else nil
		if not isOver(button(), at) and not isOver(wheel, at) then shut(0) end
	end)
	UserInputService.WindowFocusReleased:Connect(function()
		press.IsLive = false
		shut(0)
	end)
	GuiService.MenuOpened:Connect(function()
		press.IsLive = false
		shut(0)
	end)

	-- Its sheets before its first open, and those of one with more slices, built while it is shut, as emotes are put on it.
	LoadingGate.OnLifted(function()
		vide.root(function()
			vide.effect(function()
				local ids = EmotesCore.WheelOf(controller.Layout())
				if #ids == 0 then return end
				task.spawn(EmoteWheel.Preload, ids)
				vide.untrack(function()
					if not isUp() then readSlots() end
				end)
			end)
		end)
	end)

	-- The HUD's middle steps aside with the dark (UiFade.Middle), off the same clock.
	vide.root(function()
		vide.effect(function()
			local share = EmoteWheel.Share(now(), openedAt(), letGoAt())
			vide.untrack(function()
				if UiFade.Middle() ~= 1 - share then UiFade.Middle(1 - share) end
			end)
		end)
	end)

	local _, isDrawn = vide.root(function()
		return vide.derive(function(): boolean
			return isUp() or now() - letGoAt() < EmoteWheel.SHUT_SECONDS
		end)
	end)
	Kept.Mount(function()
		-- Built ahead for this player's own slots and hand: a finger's wheel is another one, and a phone built the
		-- whole of it again in the frame of its first open.
		if not isUp() then
			readSlots()
			hub(hubOf())
		end
		local screen = EmoteWheel.Screen({
			Slots = slots,
			Picked = picked,
			Now = now,
			OpenedAt = openedAt,
			LetGoAt = letGoAt,
			Played = played,
			Hub = hub,
			Pressed = function(slot: number?)
				if not isUp() then return end
				-- A finger's: a mouse and a stick point, and let go. A click over the wheel is no press of the trigger's.
				if hub() ~= "Close" then
					if isLatched() then shut(picked()) end
				elseif slot and slot > 0 then
					point(slot)
					shut(slot)
				else
					shut(0)
				end
			end,
			Height = height,
			Key = KeybindsController.Key(EKeybinds.Emotes, EKeybindsPlatform.PC),
			PadKey = KeybindsController.Key(EKeybinds.Emotes, EKeybindsPlatform.Gamepad),
			IsLatched = isLatched,
			Button = button,
		})
		drawn = screen
		return vide.create("ScreenGui")({
			Name = "EmoteWheel",
			ResetOnSpawn = false,
			DisplayOrder = Tune.DISPLAY_ORDER,
			ScreenInsets = Enum.ScreenInsets.None,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			Enabled = isDrawn,
			screen,
		})
	end, Players.LocalPlayer:WaitForChild("PlayerGui"), isDrawn)
end

return Wheel
