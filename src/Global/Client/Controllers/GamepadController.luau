-- The pad's hand on the UI, in both places: where its selection is (GuiService.SelectedObject, written only while the
-- player is on a pad), what B, LB / RB and the other buttons do while a screen is up (stacks: the newest owner wins,
-- popping it hands back to the one under it), and the rumble. The pad's marker (UI/PadMarker) draws the selection.
--
-- The engine's own box and its Select-to-enter are turned off: Select is the game's (each place's HUD pushes it), and
-- a full-screen catcher (a dim behind a window) is never a place for the selection to land.
local ContextActionService = game:GetService("ContextActionService")
local GuiService = game:GetService("GuiService")
local HapticService = game:GetService("HapticService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local KeyImages = require(ReplicatedStorage.GlobalShared.Utils.KeyImages)
local padInUse = require(ReplicatedStorage.GlobalShared.Utils.padInUse)
-- By the path every UI module requires them by: each path is a copy of its own at run time, and through PlayerScripts
-- PadMarker brought a second Components, Hand, PixelSnap and Baked with it.
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local PadMarker = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PadMarker)
local Scrollbar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Scrollbar)
local frameLabel = require(script.Parent.Parent.Utils.frameLabel)

local LocalPlayer = Players.LocalPlayer

-- Over the run's own binds (Default) and the upgrade cards' (High): a menu's keys are the menu's.
local MENU_PRIORITY = Enum.ContextActionPriority.High.Value + 1
local STACK_PRIORITY = Enum.ContextActionPriority.High.Value + 2
-- The run's buttons a menu silences. Digital buttons, the triggers and the camera's stick are three binds: one bind
-- mixing digital and analog keycodes stops the digital ones firing.
local MENU_BUTTONS = table.freeze({
	Enum.KeyCode.ButtonX,
	Enum.KeyCode.ButtonY,
	Enum.KeyCode.ButtonL1,
	Enum.KeyCode.ButtonR1,
	Enum.KeyCode.ButtonL3,
	Enum.KeyCode.ButtonR3,
})
local MENU_TRIGGERS = table.freeze({ Enum.KeyCode.ButtonL2, Enum.KeyCode.ButtonR2 })
-- While anything is selected the engine keeps these from ContextActionService: A presses the selected button, and R3 is
-- its own too (measured 2026-12-28: a bind at any priority hears nothing). L3, Select and the rest come through.
local ENGINE_KEYS = table.freeze({
	[Enum.KeyCode.ButtonA] = true,
	[Enum.KeyCode.ButtonR3] = true,
})
local DPAD_WAYS: { [Enum.KeyCode]: Vector2 } = table.freeze({
	[Enum.KeyCode.DPadLeft] = Vector2.new(-1, 0),
	[Enum.KeyCode.DPadRight] = Vector2.new(1, 0),
	[Enum.KeyCode.DPadUp] = Vector2.new(0, -1),
	[Enum.KeyCode.DPadDown] = Vector2.new(0, 1),
})
local BUTTON_CLASSES = table.freeze({ TextButton = true, ImageButton = true })
-- Full-screen buttons that catch a click behind a window or under a drag: never a place for the selection.
local CATCHERS = table.freeze({
	Dim = true,
	Sink = true,
	Catcher = true,
	Grab = true,
	PromptDim = true,
	GiftDim = true,
})
-- A focus that will not take (its screen still being built, still sliding in) is tried this many frames.
local MAX_APPLY_FRAMES = 30
-- And at least this long (seconds): thirty frames of a fast screen are over before a turned page is drawn.
local MIN_APPLY_SECONDS = 0.5
-- Past the first try, a screen's First (a getter) is looked after: a window opened for the first time is still being
-- built, for seconds on a phone, and a page turned takes the card the selection was on away a moment later, when the
-- engine throws the selection anywhere. All until the player moves it.
local Follow = table.freeze({
	-- The last resort of every First: taken only once nothing better has come for this long, and left for what does.
	STAND_IN = "Exit",
	STAND_IN_AFTER = 0.6,
	-- What it landed on is held this long; with nothing (or the last resort) it is looked for this long, this often.
	HOLD = 2,
	SEARCH = 12,
	EVERY = 0.2,
})
-- A move off to the side: further across than this many times what it went the way it was pushed, with no row or
-- column shared. Out of its list it is taken back (the last card's Down went to a button on the screen's other half).
local SIDEWAYS = 2.2
-- A stick this near its other axis (a share of the way it leans most) is pushed both ways: neither is judged.
local DIAGONAL_SHARE = 0.7
-- A button smaller than this (screen px) takes no selection yet.
local LEAST_SIZE = 4
-- The left stick is held left or right (HeldDirection) once tilted this far that way.
local STICK_TILT = 0.5
-- The ticks in the hands as the selection moves and as A presses it.
local Ticks = table.freeze({
	MOVE = 0.12,
	MOVE_SECONDS = 0.035,
	PRESS = 0.32,
	PRESS_SECONDS = 0.07,
})

-- Lists under a menu, in design px (CanvasPosition is in screen px: Scrollbar.Units).
local Scroll = table.freeze({
	-- The right stick scrolls this fast at full tilt (its dead zone is Pad's), and only once tilted this far up or down.
	SPEED = 1500,
	DEADZONE = 0.2,
	-- A selection is scrolled into view with this much room round it, for the marker's corners as they arrive.
	ROOM = 30,
	-- A row this close to either end of the list (a share of its height) takes the list to that end, so the list's own
	-- room past its first and last rows is seen.
	EDGE_SHARE = 0.5,
})

export type TTarget = GuiObject | () -> GuiObject?

-- Where a key's picture stands on what it is worn by: its top right corner (every button's), its top left
-- ("CornerLeft", for a button at a window's right edge), off its left or right side ("Before" / "After", a row's
-- shoulder keys), or in the middle of a PadSlot* frame a view stands beside a row it draws in for it
-- (Components.PadSlot).
type TPlacement = "Corner" | "CornerLeft" | "Before" | "After" | "Slot"

-- A pad button a screen gives an action of its own, so the player presses it instead of walking the selection there.
export type TScreenKey = {
	Key: Enum.KeyCode,
	Press: () -> (),
	-- The button it does the work of (GamepadController.Find patterns, the first drawn one): it wears the key's picture
	-- on its top right corner. nil for an action with no button on show.
	Button: { string }?,
	-- Where on the button (TPlacement): "Corner" unless said.
	Place: TPlacement?,
	-- Only while this says so does the key work and its picture show (a key for one card of a screen: while the
	-- selection is on it). Read each time the selection moves and at the poll.
	When: (() -> boolean)?,
}

-- `Page`: the tab it is on (from 1, the one it opens on). `Seconds`: how long what it sets going is looked at, before the
-- lists are run.
export type TScreenPress = { Name: string, Page: number?, Seconds: number?, Press: () -> () }

export type TScreenBench = {
	Open: () -> (),
	-- What its cases are called; its Gui when nil.
	Name: string?,
	Pages: number?,
	Presses: { TScreenPress }?,
	-- How it is shut, for one B does not shut (Close) or shuts another way.
	Shut: (() -> ())?,
	-- How long it is looked at once open, over the usual: one whose way in goes on a while.
	RestSeconds: number?,
}

-- A screen as GamepadController.Screen keeps it while it is up.
export type TScreen = {
	IsOpen: () -> boolean,
	-- What B does; nil for a screen B does not shut (the results, the down plate).
	Close: (() -> ())?,
	-- Where the selection lands as it opens: tried each frame until it gives a button that can take it.
	First: () -> GuiObject?,
	-- Its tabs, for LB / RB; nil for none.
	Prev: (() -> ())?,
	Next: (() -> ())?,
	-- What the selection is kept inside while it is up; nil for no fence.
	Root: (() -> GuiBase2d?)?,
	-- True for a plate over the run that leaves the run's pad buttons and the camera's stick working (the receipt).
	KeepsRunKeys: boolean?,
	-- A source of the page the screen shows: each time it changes while the screen is up, the selection lands on First
	-- again (a page that turned by itself took the old page's buttons with it).
	Refocus: (() -> any)?,
	-- The player's ScreenGui it is drawn in, for the key pictures below. Without it the screen wears none.
	Gui: string?,
	-- What a player's visits call it (VisitsCore.SCREENS), where Gui does not say or another screen shares it.
	Name: string?,
	-- The ScreenGui its EXIT stands in, where that is not Gui (the pad's EXIT, over both party screens).
	ExitGui: string?,
	-- Its own pad buttons, each worn on the button it presses.
	Keys: { TScreenKey }?,
	-- Its tab row's first and last tabs (Find patterns): LB stands before the first, RB after the last.
	Tabs: { First: string, Last: string }?,
	-- The containers (by name, in Gui) whose buttons are the only places for the selection while it is up: a screen
	-- whose every other button has a key of its own (Keys, Tabs, B) is walked in its list alone.
	List: { string }?,
	-- True for a screen whose view turns what it shows with the right stick (the guns', the avatar's turntables): the
	-- stick scrolls no list under it.
	OwnsStick: boolean?,
	-- The room its lists keep round a selected card (px at 1080), where they are cut nearer to their rows than the usual
	-- one (Scroll.ROOM): with more, each step stops short of a row and shows a strip of the next.
	ScrollRoom: number?,
	-- How the benchmark (GlobalClient/Bench) opens it, turns it (its Next, Pages times when Tabs does not say how many)
	-- and what else it presses on it, each a case of its own. A screen without one is named in the bench's log.
	Bench: TScreenBench?,
}

local GamepadController = {}

-- Fires as the first menu opens and the last one shuts (PushMenu): a place that stops the body walking under a menu
-- asks IsMenuOpen again.
GamepadController.MenuChanged = Signal.new()
-- Every screen this place has, as given to Screen: what the benchmark walks.
GamepadController.Screens = {} :: { TScreen }

local playerGui = LocalPlayer:WaitForChild("PlayerGui")

type TFocusEntry = { Previous: TTarget? }
local focusStack: { TFocusEntry } = {}
local desiredFocus: TTarget? = nil
local applyToken = 0
local isApplying = false
-- What this file last put the selection on, and when the player last moved or pressed it (os.clock): the rest of its
-- changes are the engine's.
local written: GuiObject? = nil
local steeredAt = -math.huge
-- The button the selection was on as a show took it off the screen (judgeMove): gone back to, before the target asked for.
local hidden: GuiObject? = nil

local backStack: { () -> () } = {}
type TCycle = { Prev: () -> (), Next: () -> () }
local cycleStack: { TCycle } = {}
local buttonStacks: { [Enum.KeyCode]: { () -> () } } = {}
local menuCount = 0
-- The buzz last asked for, and what the motor was last told: a word to it or about it goes through the phone's own system and
-- costs milliseconds, so it is asked once whether it can (nil: not yet) and told once a frame, and only what is new.
local buzz = { Amplitude = 0, Seconds = 0, Until = 0, IsNew = false, Told = 0, CanBuzz = nil :: boolean? }

-- The key pictures worn on the screens that are up: each is put back on its button (rebuilt by a page or a tier) and
-- shown or hidden with the pad by one poll, a few times a second, only while any is up.
type TSticker = {
	Gui: string,
	Patterns: { string },
	Key: Enum.KeyCode,
	When: (() -> boolean)?,
	Frame: Frame,
	Glyph: ImageLabel,
	Scale: UIScale,
	-- The tween its scale is on (arriving, dipping or going), stopped for the next.
	Tween: Tween?,
	-- Shrinking away from where it stands, to be taken off it.
	IsLeaving: boolean,
}
local stickers: { TSticker } = {}
local stickerPollAt = 0
-- Each screen's ScrollRoom, by its ScreenGui's name.
local scrollRooms: { [string]: number } = {}
-- How many screens up own the right stick (OwnsStick).
local stickOwners = 0
-- The list the right stick scrolls, found once for each selection.
local stickFor: GuiObject? = nil
local stickList: ScrollingFrame? = nil
local Sticker = table.freeze({
	-- Design px in the screen's own scale; the art's button fills this share of its picture, and an ink disc fills
	-- the letter it cuts out.
	SIZE = 34,
	ART_SHARE = 0.75,
	FILL = Color3.fromRGB(13, 10, 28),
	-- Off the button's side, for a tab's shoulder. SIZE and GAP are Components' PAD_STICKER and PAD_STICKER_GAP: the
	-- room its tab rows and row slots keep for it.
	GAP = 10,
	POLL_SECONDS = 0.25,
	-- A press dips it this far and lets it spring back.
	DIP = 0.78,
	DIP_IN = 0.05,
	DIP_OUT = 0.22,
	-- It grows in from nothing past its size as it lands on a button, and shrinks away as its screen shuts.
	IN = 0.3,
	OUT = 0.14,
})

function GamepadController.IsGamepad(): boolean
	return padInUse.Get()
end

-- Which way the pad is held across: -1 or 1 for the d-pad's left or right or the left stick tilted past STICK_TILT
-- that way, 0 for neither.
function GamepadController.HeldDirection(): number
	for _, gamepad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(gamepad) do
			local key = input.KeyCode
			if key == Enum.KeyCode.DPadLeft and input.UserInputState == Enum.UserInputState.Begin then return -1 end
			if key == Enum.KeyCode.DPadRight and input.UserInputState == Enum.UserInputState.Begin then return 1 end
			if key == Enum.KeyCode.Thumbstick1 and math.abs(input.Position.X) >= STICK_TILT then
				return math.sign(input.Position.X)
			end
		end
	end

	return 0
end

-- A buzz on the pad (a phone's motor too), `amplitude` 0 to 1 for `seconds`. Feedback, not play: real time. The newest one
-- asked for is the one felt.
function GamepadController.Rumble(amplitude: number, seconds: number)
	buzz.Amplitude, buzz.Seconds, buzz.IsNew = math.clamp(amplitude, 0, 1), seconds, true
end

-- The motor told what it is to do as the frame ends.
local function stepBuzz()
	local now = os.clock()
	if buzz.IsNew then
		-- Counted from here: a tick shorter than a slow frame would be over before the motor heard of it.
		buzz.IsNew = false
		buzz.Until = now + buzz.Seconds
	end
	local wanted = if now < buzz.Until then buzz.Amplitude else 0
	if wanted == buzz.Told then return end
	local input, motor = Enum.UserInputType.Gamepad1, Enum.VibrationMotor.Small
	if buzz.CanBuzz == nil then
		buzz.CanBuzz = HapticService:IsVibrationSupported(input) and HapticService:IsMotorSupported(input, motor)
	end
	buzz.Told = wanted
	if buzz.CanBuzz then HapticService:SetMotor(input, motor, wanted) end
end

local function forgetBuzz()
	buzz.CanBuzz = nil
end

-- The engine only takes a selection that is drawn: in the player's gui, selectable, laid out, every GuiObject over it
-- visible and its layer on. A write it refuses is dropped with a warning.
local function isDrawn(gui: GuiObject): boolean
	if not gui:IsDescendantOf(playerGui) or gui.AbsoluteSize.X <= 0 or gui.AbsoluteSize.Y <= 0 then return false end
	local node: Instance? = gui
	while node and node:IsA("GuiObject") do
		if not node.Visible then return false end
		node = node.Parent
	end
	local layer = gui:FindFirstAncestorWhichIsA("LayerCollector")
	return layer == nil or layer.Enabled
end

local function canTake(gui: GuiObject?): boolean
	return gui ~= nil and gui.Selectable and isDrawn(gui)
end

-- Whether it can take the selection and has grown in enough to be put on: on a card a hair wide the engine gave the
-- selection to its neighbour, and the classes screen opened on another class than the player's. Waited for, never passed
-- over in a search (canTake): the settings opened on the first row to have grown, half way down.
local function isReady(gui: GuiObject): boolean
	local size = gui.AbsoluteSize
	return math.min(size.X, size.Y) >= LEAST_SIZE and canTake(gui)
end

-- Whether the selection can be put on `gui` now: selectable and drawn.
function GamepadController.CanTake(gui: GuiObject?): boolean
	return canTake(gui)
end

local function resolve(target: TTarget?): GuiObject?
	if hidden and canTake(hidden) then return hidden end
	if type(target) == "function" then return target() end
	return target :: GuiObject?
end

-- Puts the selection on `gui`; whether the engine took it.
local function putOn(gui: GuiObject): boolean
	written = gui
	GuiService.SelectedObject = gui
	return GuiService.SelectedObject == gui
end

local function isStandIn(gui: GuiObject?): boolean
	return gui ~= nil and gui.Name == Follow.STAND_IN
end

-- Looks after the selection `target` was given (Follow), `taken` being what it landed on, until the player steers it,
-- another focus is asked for or its time is over. The screen is searched only while the selection is on nothing, or on
-- the last resort.
local function followFocus(target: () -> GuiObject?, token: number, taken: GuiObject?)
	local since = os.clock()
	local lookAt = since + Follow.EVERY
	while true do
		RunService.Heartbeat:Wait()
		if applyToken ~= token or desiredFocus ~= target then return end
		-- With nothing selected a push moves nothing: still looked for, or a push during a show left the screen dead.
		if steeredAt >= since and GuiService.SelectedObject then return end
		if not GamepadController.IsGamepad() then return end
		local now = os.clock()
		if now - since >= Follow.SEARCH then return end

		local isThere = taken ~= nil and GuiService.SelectedObject == taken and canTake(taken)
		if isThere and not isStandIn(taken) then
			if now - since >= Follow.HOLD then return end
			continue
		end
		-- Just taken away: looked for at once, then as often as ever.
		if taken and not isThere then
			taken, lookAt = nil, now
		end
		if now < lookAt then continue end
		lookAt = now + Follow.EVERY
		local gui = resolve(target)
		if not gui or gui == taken or not isReady(gui) then continue end
		if isStandIn(gui) and now - since < Follow.STAND_IN_AFTER then continue end
		if putOn(gui) then taken = gui end
	end
end

-- Writes the wanted selection, trying again each frame while its target is not there to take it (a screen building):
-- the engine refuses a selection on what it has not drawn once.
local function applyFocus()
	if not GamepadController.IsGamepad() or desiredFocus == nil then
		if GuiService.SelectedObject ~= nil then GuiService.SelectedObject = nil end
		return
	end
	applyToken += 1
	if isApplying then return end
	isApplying = true
	task.spawn(function()
		local seen = applyToken
		local framesLeft, since = MAX_APPLY_FRAMES, os.clock()
		local taken: GuiObject? = nil
		while true do
			RunService.Heartbeat:Wait()
			if applyToken ~= seen then
				seen = applyToken
				framesLeft, since = MAX_APPLY_FRAMES, os.clock()
			end
			if not GamepadController.IsGamepad() or desiredFocus == nil then
				if GuiService.SelectedObject ~= nil then GuiService.SelectedObject = nil end
				break
			end
			local gui = resolve(desiredFocus)
			local isEarly = isStandIn(gui)
				and type(desiredFocus) == "function"
				and os.clock() - since < Follow.STAND_IN_AFTER
			if gui and not isEarly and isReady(gui) and putOn(gui) then
				taken = gui
				break
			end
			framesLeft -= 1
			if framesLeft <= 0 and not isEarly and os.clock() - since >= MIN_APPLY_SECONDS then break end
		end
		isApplying = false
		local target = desiredFocus
		if type(target) == "function" then followFocus(target, seen, taken) end
	end)
end

-- Puts the pad's selection on `target` (a button, or a getter tried until it gives one); nil clears it.
function GamepadController.SetFocus(target: TTarget?)
	desiredFocus = target
	hidden = nil
	applyFocus()
end

local function releaseFocus(entry: TFocusEntry)
	local index = table.find(focusStack, entry)
	if not index then return end
	local above = focusStack[index + 1]
	if above then above.Previous = entry.Previous end
	table.remove(focusStack, index)
	if not above then GamepadController.SetFocus(entry.Previous) end
end

-- A layer over the focus (a screen, a popup): the selection goes to `target`, and the returned release hands it back
-- to where it was, or to nowhere if it was nowhere. Releasing a layer under another leaves the top one where it is.
function GamepadController.PushFocus(target: TTarget?): () -> ()
	local live = if isApplying and desiredFocus then desiredFocus else GuiService.SelectedObject
	local entry: TFocusEntry = { Previous = live }
	table.insert(focusStack, entry)
	GamepadController.SetFocus(target)
	return function()
		releaseFocus(entry)
	end
end

local function onBack(_, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
	local handler = backStack[#backStack]
	if not handler then return Enum.ContextActionResult.Pass end
	handler()
	return Enum.ContextActionResult.Sink
end

local function bindBack()
	if #backStack > 0 then
		ContextActionService:BindActionAtPriority("PadBack", onBack, false, STACK_PRIORITY, Enum.KeyCode.ButtonB)
	else
		ContextActionService:UnbindAction("PadBack")
	end
end

local function remover(list: { any }, item: any, rebind: () -> ()): () -> ()
	local isRemoved = false
	return function()
		if isRemoved then return end
		isRemoved = true
		local index = table.find(list, item)
		if index then table.remove(list, index) end
		rebind()
	end
end

-- What B does while `handler` is the newest: it goes back one step (shuts the screen, leaves the cursor).
function GamepadController.PushBack(handler: () -> ()): () -> ()
	table.insert(backStack, handler)
	bindBack()
	return remover(backStack, handler, bindBack)
end

local function onCycle(actionName: string, inputState: Enum.UserInputState): Enum.ContextActionResult
	if inputState ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
	local cycle = cycleStack[#cycleStack]
	if not cycle then return Enum.ContextActionResult.Pass end
	if actionName == "PadCyclePrev" then
		cycle.Prev()
	else
		cycle.Next()
	end
	SoundsCore.PlayHover()
	GamepadController.Rumble(Ticks.MOVE, Ticks.MOVE_SECONDS)
	return Enum.ContextActionResult.Sink
end

local function bindCycle()
	if #cycleStack > 0 then
		ContextActionService:BindActionAtPriority("PadCyclePrev", onCycle, false, STACK_PRIORITY, Enum.KeyCode.ButtonL1)
		ContextActionService:BindActionAtPriority("PadCycleNext", onCycle, false, STACK_PRIORITY, Enum.KeyCode.ButtonR1)
	else
		ContextActionService:UnbindAction("PadCyclePrev")
		ContextActionService:UnbindAction("PadCycleNext")
	end
end

-- What LB and RB do while this is the newest: a screen's tabs, one each way.
function GamepadController.PushCycle(prev: () -> (), nextFn: () -> ()): () -> ()
	local cycle: TCycle = { Prev = prev, Next = nextFn }
	table.insert(cycleStack, cycle)
	bindCycle()
	return remover(cycleStack, cycle, bindCycle)
end

local function sink(): Enum.ContextActionResult
	return Enum.ContextActionResult.Sink
end

-- A menu is up: the run's pad buttons (abilities, the trigger, the camera's stick and zoom, the hotbar) are quiet until
-- the returned release. The trigger is held too because the engine presses the selected button on R2 as well as on A.
function GamepadController.PushMenu(): () -> ()
	menuCount += 1
	if menuCount == 1 then
		GamepadController.MenuChanged:Fire()
		ContextActionService:BindActionAtPriority(
			"PadMenuButtons",
			sink,
			false,
			MENU_PRIORITY,
			table.unpack(MENU_BUTTONS)
		)
		ContextActionService:BindActionAtPriority(
			"PadMenuTriggers",
			sink,
			false,
			MENU_PRIORITY,
			table.unpack(MENU_TRIGGERS)
		)
		ContextActionService:BindActionAtPriority("PadMenuStick", sink, false, MENU_PRIORITY, Enum.KeyCode.Thumbstick2)
	end
	local isRemoved = false
	return function()
		if isRemoved then return end
		isRemoved = true
		menuCount -= 1
		if menuCount > 0 then return end
		ContextActionService:UnbindAction("PadMenuButtons")
		ContextActionService:UnbindAction("PadMenuTriggers")
		ContextActionService:UnbindAction("PadMenuStick")
		GamepadController.MenuChanged:Fire()
	end
end

function GamepadController.IsMenuOpen(): boolean
	return menuCount > 0
end

-- What a pad button does while `handler` is the newest for it (Select, a screen's own X).
function GamepadController.PushButton(keyCode: Enum.KeyCode, handler: () -> ()): () -> ()
	local stack = buttonStacks[keyCode]
	if not stack then
		stack = {}
		buttonStacks[keyCode] = stack
	end
	local actionName = `PadButton{keyCode.Name}`
	local function rebind()
		if #stack == 0 then
			ContextActionService:UnbindAction(actionName)
			return
		end
		ContextActionService:BindActionAtPriority(actionName, function(_, inputState)
			if inputState ~= Enum.UserInputState.Begin then return Enum.ContextActionResult.Sink end
			-- With a selection up these are the engine's, and heard in OnStart instead.
			if ENGINE_KEYS[keyCode] and GuiService.SelectedObject then return Enum.ContextActionResult.Sink end
			local top = stack[#stack]
			if top then top() end
			return Enum.ContextActionResult.Sink
		end, false, STACK_PRIORITY, keyCode)
	end

	table.insert(stack, handler)
	rebind()
	return remover(stack, handler, rebind)
end

-- The pad's cursor on a place's HUD (Select brings it): a menu, so the run's buttons are quiet, the selection on
-- `target`, and B letting go. `keys` are the HUD's own pad buttons the menu would quiet: each still does its work,
-- letting the cursor go first. Returns the release (B's own, or for the caller) and whether it is still up.
function GamepadController.PushCursor(target: TTarget, keys: { [Enum.KeyCode]: () -> () }?): (() -> (), () -> boolean)
	local releases: { () -> () } = {}
	local isUp = true
	local function release()
		if not isUp then return end
		isUp = false
		for index = #releases, 1, -1 do
			releases[index]()
		end
	end

	table.insert(releases, GamepadController.PushMenu())
	table.insert(releases, GamepadController.PushBack(release))
	table.insert(releases, GamepadController.PushFocus(target))
	for key, action in keys or {} do
		table.insert(
			releases,
			GamepadController.PushButton(key, function()
				release()
				action()
			end)
		)
	end
	return release, function(): boolean
		return isUp
	end
end

-- Keeps the pad's selection inside `gui` (a window over the HUD, its whole ScreenGui): the engine's own fence, so a d-pad
-- press at the window's edge stays on it.
function GamepadController.Fence(gui: GuiBase2d)
	gui.SelectionGroup = true
	gui.SelectionBehaviorUp = Enum.SelectionBehavior.Stop
	gui.SelectionBehaviorDown = Enum.SelectionBehavior.Stop
	gui.SelectionBehaviorLeft = Enum.SelectionBehavior.Stop
	gui.SelectionBehaviorRight = Enum.SelectionBehavior.Stop
end

-- Whether `name` fits `pattern`: the name itself, a start ending in * ("Day*") or an end after one ("*Page").
local function fits(name: string, pattern: string): boolean
	if string.sub(pattern, -1) == "*" then return string.sub(name, 1, #pattern - 1) == string.sub(pattern, 1, -2) end
	if string.sub(pattern, 1, 1) == "*" then return string.sub(name, -(#pattern - 1)) == string.sub(pattern, 2) end
	return name == pattern
end

-- The top-left of the descendants of `root` that fit `pattern` and that the selection can take, or of the buttons
-- inside the first drawn container that fits it, with "Container>": a screen's first card, read as a player reads it.
local function topLeft(root: Instance, pattern: string, accepts: (GuiObject) -> boolean): GuiObject?
	local container = string.match(pattern, "^(.-)>$")
	local best: GuiObject? = nil
	local bestAt = Vector2.new(math.huge, math.huge)
	local function consider(gui: GuiObject)
		if not accepts(gui) then return end
		local at = gui.AbsolutePosition
		if at.Y < bestAt.Y - 1 or (math.abs(at.Y - bestAt.Y) <= 1 and at.X < bestAt.X) then
			best = gui
			bestAt = at
		end
	end

	for _, descendant in root:GetDescendants() do
		if not descendant:IsA("GuiObject") or not fits(descendant.Name, container or pattern) then continue end
		if not container then
			consider(descendant)
			continue
		end
		if not isDrawn(descendant) then continue end
		for _, inner in descendant:GetDescendants() do
			if inner:IsA("GuiButton") then consider(inner) end
		end
		if best then return best end
	end

	return best
end

-- The first of `patterns` in `root` (Find's patterns) that `accepts` takes, top-left first.
local function findIn(root: Instance?, patterns: { string }, accepts: (GuiObject) -> boolean): GuiObject?
	if not root then return nil end
	for _, pattern in patterns do
		local found = topLeft(root, pattern, accepts)
		if found then return found end
	end

	return nil
end

local function newSticker(
	gui: string,
	patterns: { string },
	placement: TPlacement,
	key: Enum.KeyCode,
	when: (() -> boolean)?
): TSticker
	local frame = Instance.new("Frame")
	frame.Name = "PadKey"
	frame.BackgroundTransparency = 1
	frame.Size = UDim2.fromOffset(Sticker.SIZE, Sticker.SIZE)
	frame.ZIndex = 50
	-- From its middle, so it grows, dips and shrinks about it.
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	local away = Sticker.GAP + Sticker.SIZE / 2
	if placement == "Corner" then
		frame.Position = UDim2.fromScale(1, 0)
	elseif placement == "CornerLeft" then
		frame.Position = UDim2.fromScale(0, 0)
	elseif placement == "Before" then
		frame.Position = UDim2.new(0, -away, 0.5, 0)
	elseif placement == "After" then
		frame.Position = UDim2.new(1, away, 0.5, 0)
	else
		frame.Position = UDim2.fromScale(0.5, 0.5)
	end
	local scale = Instance.new("UIScale")
	scale.Scale = 0
	scale.Parent = frame
	local fill = Instance.new("Frame")
	fill.AnchorPoint = Vector2.new(0.5, 0.5)
	fill.Position = UDim2.fromScale(0.5, 0.5)
	fill.Size = UDim2.fromScale(0.5, 0.5)
	fill.BackgroundColor3 = Sticker.FILL
	fill.BorderSizePixel = 0
	fill.ZIndex = 50
	local round = Instance.new("UICorner")
	round.CornerRadius = UDim.new(0.5, 0)
	round.Parent = fill
	fill.Parent = frame
	local glyph = Instance.new("ImageLabel")
	glyph.AnchorPoint = Vector2.new(0.5, 0.5)
	glyph.Position = UDim2.fromScale(0.5, 0.5)
	glyph.Size = UDim2.fromScale(1 / Sticker.ART_SHARE, 1 / Sticker.ART_SHARE)
	glyph.BackgroundTransparency = 1
	glyph.ScaleType = Enum.ScaleType.Fit
	glyph.ZIndex = 51
	glyph.Parent = frame

	return {
		Gui = gui,
		Patterns = patterns,
		Key = key,
		When = when,
		IsLeaving = false,
		Frame = frame,
		Glyph = glyph,
		Scale = scale,
		Tween = nil,
	}
end

-- Its scale tweened to `goal`; `after` runs once it gets there.
local function tweenSticker(sticker: TSticker, goal: number, info: TweenInfo, after: (() -> ())?)
	local running = sticker.Tween
	if running then running:Cancel() end
	local tween = TweenService:Create(sticker.Scale, info, { Scale = goal })
	sticker.Tween = tween
	if after then
		tween.Completed:Once(function(state: Enum.PlaybackState)
			if state == Enum.PlaybackState.Completed then after() end
		end)
	end
	tween:Play()
end

-- Whether a picture can be worn by `gui`: a drawn button (selectable or not: a screen walked in its list alone keeps
-- its other buttons for their keys), or a view's PadSlot* frame.
local function canWear(gui: GuiObject): boolean
	return isDrawn(gui) and (gui:IsA("GuiButton") or string.sub(gui.Name, 1, 7) == "PadSlot")
end

-- Each worn picture on the button it belongs to now (or none), in the pad's brand, shown only on a pad. A picture still
-- on a drawn button stays there: the screen is searched only for one whose button went (a page or a tier rebuilt it).
local function placeStickers()
	local isPad = GamepadController.IsGamepad()
	for _, sticker in stickers do
		local current = sticker.Frame.Parent
		local button: GuiObject? = nil
		local when = sticker.When
		if isPad and (not when or when()) then
			button = if current
					and current:IsA("GuiObject")
					and canWear(current)
				then current
				else findIn(playerGui:FindFirstChild(sticker.Gui), sticker.Patterns, canWear)
		end
		-- Landing on a button (or wanted again while it went) it grows in; no longer wanted, it shrinks away there.
		if button and (current ~= button or sticker.IsLeaving) then
			sticker.IsLeaving = false
			if current ~= button then
				sticker.Frame.Parent = button
				sticker.Scale.Scale = 0
			end
			tweenSticker(sticker, 1, TweenInfo.new(Sticker.IN, Enum.EasingStyle.Back))
		elseif not button and current and not sticker.IsLeaving then
			sticker.IsLeaving = true
			tweenSticker(
				sticker,
				0,
				TweenInfo.new(Sticker.OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				function()
					sticker.IsLeaving = false
					sticker.Frame.Parent = nil
				end
			)
		end
		if not button then continue end
		local image = KeyImages.GetForPad(sticker.Key)
		if sticker.Glyph.Image ~= image then sticker.Glyph.Image = image end
	end
end

-- The press answered on the picture: it dips and springs back.
local function dip(sticker: TSticker)
	tweenSticker(sticker, Sticker.DIP, TweenInfo.new(Sticker.DIP_IN, Enum.EasingStyle.Quad), function()
		tweenSticker(sticker, 1, TweenInfo.new(Sticker.DIP_OUT, Enum.EasingStyle.Back))
	end)
end

-- A screen's worn pictures and its own keys, as it opens; the returned release takes them away.
local function wearKeys(spec: TScreen): () -> ()
	local gui = spec.Gui
	local exitGui = spec.ExitGui or gui
	if not gui and not exitGui then
		return function() end
	end
	local own: { TSticker } = {}
	local releases: { () -> () } = {}
	local function wear(
		layer: string,
		patterns: { string },
		placement: TPlacement,
		key: Enum.KeyCode,
		when: (() -> boolean)?
	): TSticker
		local sticker = newSticker(layer, patterns, placement, key, when)
		table.insert(own, sticker)
		table.insert(stickers, sticker)
		return sticker
	end

	-- On EXIT's top right corner, where every other button wears its key.
	if spec.Close and exitGui then wear(exitGui, { "Exit" }, "Corner", Enum.KeyCode.ButtonB) end
	local tabs = spec.Tabs
	if tabs and gui then
		wear(gui, { tabs.First }, "Before", Enum.KeyCode.ButtonL1)
		wear(gui, { tabs.Last }, "After", Enum.KeyCode.ButtonR1)
	end
	-- One handler a key, run by the newest of its entries whose When holds: a second push would shadow the first, so a
	-- key doing a different job on each page of a screen is an entry a page, each wearing its own picture.
	local byKey: { [Enum.KeyCode]: { TScreenKey } } = {}
	for _, entry in spec.Keys or {} do
		if entry.Button and gui then wear(gui, entry.Button, entry.Place or "Corner", entry.Key, entry.When) end
		local entries = byKey[entry.Key]
		if entries then
			table.insert(entries, entry)
			continue
		end
		local shared = { entry }
		byKey[entry.Key] = shared
		table.insert(
			releases,
			GamepadController.PushButton(entry.Key, function()
				for index = #shared, 1, -1 do
					local candidate = shared[index]
					local when = candidate.When
					if when and not when() then continue end
					candidate.Press()
					return
				end
			end)
		)
	end
	placeStickers()

	return function()
		for _, release in releases do
			release()
		end
		-- Each shrinks away where it stands as the screen goes, a picture on nothing at once.
		for _, sticker in own do
			local index = table.find(stickers, sticker)
			if index then table.remove(stickers, index) end
			local frame = sticker.Frame
			if not frame.Parent then
				frame:Destroy()
				continue
			end
			tweenSticker(
				sticker,
				0,
				TweenInfo.new(Sticker.OUT, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
				function()
					frame:Destroy()
				end
			)
		end
	end
end

-- While a screen with a List is up, every button in its gui outside those containers is no place for the selection
-- (each has its key), built now or later. The mouse never reads Selectable, so nothing is put back. Nor does a finger:
-- the gui is only walked once a pad is in use, as the classes screen's 16,000 objects were a fifth of its first open.
local function keepToList(spec: TScreen): () -> ()
	local lists, name = spec.List, spec.Gui
	if not lists or not name then
		return function() end
	end
	local names: { [string]: boolean } = {}
	for _, list in lists do
		names[list] = true
	end
	local connections: { RBXScriptConnection } = {}
	local function watch(gui: Instance)
		local function isInList(instance: Instance): boolean
			local node = instance.Parent
			while node and node ~= gui do
				if names[node.Name] then return true end
				node = node.Parent
			end
			return false
		end
		local function keep(instance: Instance)
			if not BUTTON_CLASSES[instance.ClassName] then return end
			local button = instance :: GuiButton
			if not button.Selectable or isInList(button) then return end
			button.Selectable = false
		end

		for _, descendant in gui:GetDescendants() do
			keep(descendant)
		end
		table.insert(connections, gui.DescendantAdded:Connect(keep))
	end

	local isWatching = false
	local function start()
		if isWatching or not GamepadController.IsGamepad() then return end
		isWatching = true
		local gui = playerGui:FindFirstChild(name)
		if gui then
			watch(gui)
			return
		end

		-- A screen built as it opens may not be in the player's gui yet.
		local isFound = false
		table.insert(
			connections,
			playerGui.ChildAdded:Connect(function(child: Instance)
				if isFound or child.Name ~= name then return end
				isFound = true
				watch(child)
			end)
		)
	end
	table.insert(connections, padInUse.OnChanged:Connect(start))
	start()

	return function()
		for _, connection in connections do
			connection:Disconnect()
		end
	end
end

-- Fences what `root` gives, at once or as soon as it is there: a screen opened for the first time is built after its
-- IsOpen turns, and went unfenced until its second opening. Returns the release (the fence itself may stay: a shut
-- screen has nothing to select).
local function fenceWhenBuilt(root: () -> GuiBase2d?): () -> ()
	local gui = root()
	if gui then
		GamepadController.Fence(gui)
		return function() end
	end

	local waiting: RBXScriptConnection
	waiting = RunService.Heartbeat:Connect(function()
		local built = root()
		if not built then return end
		GamepadController.Fence(built)
		waiting:Disconnect()
	end)
	return function()
		waiting:Disconnect()
	end
end

-- A screen the pad can work: from the frame it opens until it shuts, the selection is on it (its First, then wherever
-- the pad takes it, fenced in its Root), B shuts it, LB / RB turn its tabs and the run's buttons are quiet. Shut, the
-- selection goes back to where it was before it opened.
function GamepadController.Screen(spec: TScreen)
	table.insert(GamepadController.Screens, spec)
	if spec.Gui and spec.ScrollRoom then scrollRooms[spec.Gui] = spec.ScrollRoom end
	-- Set once the screen's layers are pushed: a page change in the batch that opens it is the opening, not a turn.
	local isUp = false
	vide.root(function()
		-- Beside the opening's effect, not in it: vide makes no effect inside another.
		local refocus = spec.Refocus
		if refocus then
			local seen = nil
			vide.effect(function()
				local page = refocus()
				if page == seen then return end
				seen = page
				if not isUp then return end
				vide.untrack(function()
					GamepadController.SetFocus(spec.First)
				end)
			end)
		end
		vide.effect(function()
			if not spec.IsOpen() then return end
			local releases = vide.untrack(function()
				local list = {}
				if not spec.KeepsRunKeys then table.insert(list, GamepadController.PushMenu()) end
				if spec.Close then table.insert(list, GamepadController.PushBack(spec.Close)) end
				table.insert(list, GamepadController.PushFocus(spec.First))
				local prev, nextFn = spec.Prev, spec.Next
				if prev and nextFn then
					-- A tab turned takes its page's cards with it: the selection lands on the new page's first.
					table.insert(
						list,
						GamepadController.PushCycle(function()
							prev()
							GamepadController.SetFocus(spec.First)
						end, function()
							nextFn()
							GamepadController.SetFocus(spec.First)
						end)
					)
				end
				if spec.Root then table.insert(list, fenceWhenBuilt(spec.Root)) end
				table.insert(list, keepToList(spec))
				if spec.OwnsStick then
					stickOwners += 1
					table.insert(list, function()
						stickOwners -= 1
					end)
				end
				table.insert(list, wearKeys(spec))
				return list
			end)
			isUp = true
			vide.cleanup(function()
				isUp = false
				for index = #releases, 1, -1 do
					releases[index]()
				end
			end)
		end)
	end)
end

-- Where the selection lands in `root`: for each of `patterns` in turn (a name, "Start*", "*End", or "Container>" for
-- the buttons inside one), the top-left one it can take.
function GamepadController.Find(root: Instance?, patterns: { string }): GuiObject?
	return findIn(root, patterns, canTake)
end

-- A getter for GamepadController.Screen's First: the first of `names` in the player's ScreenGui `screen`.
function GamepadController.FirstIn(screen: string, names: { string }): () -> GuiObject?
	return function(): GuiObject?
		return GamepadController.Find(playerGui:FindFirstChild(screen), names)
	end
end

-- A getter for GamepadController.Screen's Root: the player's ScreenGui `screen`, whole. On many its first frame is
-- the dim or the flying Gems, and fencing that alone left the window beside it open to the HUD.
function GamepadController.RootOf(screen: string): () -> GuiBase2d?
	return function(): GuiBase2d?
		return playerGui:FindFirstChild(screen) :: GuiBase2d?
	end
end

-- The farthest `list` scrolls, in its canvas px. An offset canvas is read off its own size, which no UIScale touches.
local function rangeOf(list: ScrollingFrame, scale: number): number
	local canvas = list.CanvasSize.Y
	local height = if canvas.Scale == 0 and list.AutomaticCanvasSize == Enum.AutomaticSize.None
		then canvas.Offset
		else list.AbsoluteCanvasSize.Y / scale
	return math.max(height - list.AbsoluteSize.Y / scale, 0)
end

-- The list the right stick scrolls: the one the selection is in, or else the biggest one in its layer with more to show
-- (a tab or EXIT selected over a page).
local function stickListOf(selected: GuiObject): ScrollingFrame?
	local own = selected:FindFirstAncestorWhichIsA("ScrollingFrame")
	if own then return own end
	local layer = selected:FindFirstAncestorWhichIsA("LayerCollector")
	if not layer then return nil end

	local best: ScrollingFrame? = nil
	local bestArea = 0
	for _, descendant in layer:GetDescendants() do
		if not descendant:IsA("ScrollingFrame") or descendant.ScrollingDirection == Enum.ScrollingDirection.X then
			continue
		end
		local size = descendant.AbsoluteSize
		local area = size.X * size.Y
		if area <= bestArea or not isDrawn(descendant) or rangeOf(descendant, Scrollbar.Units(descendant)) <= 0 then
			continue
		end
		best = descendant
		bestArea = area
	end

	return best
end

-- The right stick scrolls a list under a menu (the menu has taken the stick off the camera).
local function stepStick(dt: number)
	if menuCount == 0 or stickOwners > 0 or not GamepadController.IsGamepad() then return end
	local selected = GuiService.SelectedObject
	if not selected then return end
	local y = Pad.RightStick().Y
	if math.abs(y) <= Scroll.DEADZONE then return end
	if selected ~= stickFor or (stickList and not isDrawn(stickList)) then
		stickFor = selected
		stickList = stickListOf(selected)
	end
	local list = stickList
	if not list then return end

	local units = Scrollbar.Units(list)
	local position = list.CanvasPosition
	local goal = math.clamp(position.Y / units - y * Scroll.SPEED * dt, 0, rangeOf(list, units)) * units
	if goal ~= position.Y then list.CanvasPosition = Vector2.new(position.X, goal) end
end

-- What is scrolled into view for `selected` in `list`: the biggest box over it, under the list, that fits the window
-- (its card, its row), so a price is seen with its card.
local function rowOf(selected: GuiObject, list: ScrollingFrame): GuiObject
	local most = list.AbsoluteSize.Y * 0.8
	local row = selected
	local node = selected.Parent
	while node and node ~= list do
		if node:IsA("GuiObject") then
			local height = node.AbsoluteSize.Y
			if height >= row.AbsoluteSize.Y and height <= most then row = node end
		end
		node = node.Parent
	end

	return row
end

-- Scrolls `list` so the selection is seen whole with room round it, moving it no further than that from `from` (where it
-- stood as the selection moved); a row at either end takes it to that end. The engine's own scroll into view works in
-- screen px, which a screen's UIScale makes wrong for a canvas, and stops at the row, leaving the list's ends unseen.
local function scrollToSelection(selected: GuiObject, list: ScrollingFrame, from: number)
	if GuiService.SelectedObject ~= selected or not selected:IsDescendantOf(list) or not isDrawn(list) then return end
	local scale = Scrollbar.Units(list)
	local window = list.AbsoluteSize.Y / scale
	local range = rangeOf(list, scale)
	local row = rowOf(selected, list)
	local position = list.CanvasPosition
	local top = (row.AbsolutePosition.Y - list.AbsolutePosition.Y + position.Y) / scale
	local height = row.AbsoluteSize.Y / scale
	local bottom = top + height
	local edge = height * Scroll.EDGE_SHARE

	local goal
	if top < edge then
		goal = 0
	elseif bottom > range + window - edge then
		goal = range
	else
		local layer = list:FindFirstAncestorWhichIsA("LayerCollector")
		local room = if layer then scrollRooms[layer.Name] or Scroll.ROOM else Scroll.ROOM
		local low, high = bottom + room - window, top - room
		if low > high then
			low, high = bottom - window, top
		end
		goal = if low > high then top else math.clamp(from, low, high)
	end
	goal = math.clamp(goal, 0, range) * scale
	if math.abs(goal - position.Y) > 0.5 then list.CanvasPosition = Vector2.new(position.X, goal) end
end

-- A list is never a place for the selection either (the engine makes every ScrollingFrame selectable): the right
-- stick scrolls it, and the d-pad walks what is in it.
local function guard(instance: Instance)
	-- Asked of every object of a panel that comes in or moves for its fade, thousands in a frame: one read each.
	local class = instance.ClassName
	if class ~= "ScrollingFrame" then
		if not BUTTON_CLASSES[class] then return end
		-- A board out in the world is drawn in px of its own: the engine took them for the screen's, and the d-pad went
		-- from the HUD's buttons onto the plaza's leaderboards.
		if not CATCHERS[instance.Name] and not instance:FindFirstAncestorWhichIsA("SurfaceGui") then return end
	end
	(instance :: GuiObject).Selectable = false
end

-- The way the pad is pushed now, by the d-pad or the left stick; nil for neither, or a stick between two ways.
local function heldWay(): Vector2?
	for _, gamepad in UserInputService:GetConnectedGamepads() do
		for _, input in UserInputService:GetGamepadState(gamepad) do
			local way = DPAD_WAYS[input.KeyCode]
			if way and input.UserInputState == Enum.UserInputState.Begin then return way end
			if input.KeyCode ~= Enum.KeyCode.Thumbstick1 then continue end
			local across, up = input.Position.X, input.Position.Y
			local most, least = math.max(math.abs(across), math.abs(up)), math.min(math.abs(across), math.abs(up))
			if most < STICK_TILT then continue end
			if least > most * DIAGONAL_SHARE then return nil end
			return if math.abs(across) == most
				then Vector2.new(math.sign(across), 0)
				else Vector2.new(0, -math.sign(up))
		end
	end

	return nil
end

-- Takes back a move the engine made from `from` to `to` that went off to the side (SIDEWAYS): what the player sees that
-- way is what is selected, or nothing is. Inside one list any card is near enough (a last row with one card), and EXIT
-- is under everything. And one the player never made: with `from` hidden the engine takes any button there is, out of
-- its layer (`fromLayer`) too (the black market's sale left the pad on the shop's Gems, a press from opening it).
local function judgeMove(from: GuiObject, fromLayer: LayerCollector?, to: GuiObject)
	if GuiService.SelectedObject ~= to then return end
	if not canTake(from) then
		if type(desiredFocus) ~= "function" or not fromLayer or to:IsDescendantOf(fromLayer) then return end
		GuiService.SelectedObject = nil
		hidden = from
		applyFocus()
		return
	end
	if isStandIn(to) then return end
	local list = from:FindFirstAncestorWhichIsA("ScrollingFrame")
	if list and to:IsDescendantOf(list) then return end
	local way = heldWay()
	if not way then return end

	local fromLow, toLow = from.AbsolutePosition, to.AbsolutePosition
	local fromHigh, toHigh = fromLow + from.AbsoluteSize, toLow + to.AbsoluteSize
	local moved = (toLow + toHigh - fromLow - fromHigh) / 2
	local isAcross = way.X ~= 0
	local along = if isAcross then moved.X * way.X else moved.Y * way.Y
	local aside = math.abs(if isAcross then moved.Y else moved.X)
	local shared = if isAcross
		then math.min(fromHigh.Y, toHigh.Y) - math.max(fromLow.Y, toLow.Y)
		else math.min(fromHigh.X, toHigh.X) - math.max(fromLow.X, toLow.X)
	-- Nor the way it was not pushed at all: a button's own card, whose middle is behind it.
	if along > 0 and (shared > 0 or aside <= along * SIDEWAYS) then return end
	putOn(from)
end

PadMarker.Moved = function()
	SoundsCore.PlayHover()
	GamepadController.Rumble(Ticks.MOVE, Ticks.MOVE_SECONDS)
end

GamepadController.OnStart = function()
	-- An empty image: the marker is the only mark on the selection.
	local blank = Instance.new("Frame")
	blank.Name = "PadSelection"
	blank.BackgroundTransparency = 1
	blank.BorderSizePixel = 0
	playerGui.SelectionImageObject = blank
	GuiService.AutoSelectGuiEnabled = false

	for _, descendant in playerGui:GetDescendants() do
		guard(descendant)
	end
	playerGui.DescendantAdded:Connect(guard)

	-- Picking up the pad puts the selection back where it is wanted; putting it down takes it away.
	padInUse.OnChanged:Connect(applyFocus)
	padInUse.OnChanged:Connect(placeStickers)
	UserInputService.GamepadConnected:Connect(forgetBuzz)
	UserInputService.GamepadDisconnected:Connect(forgetBuzz)
	RunService.Heartbeat:Connect(frameLabel("GamepadController1", function()
		stepBuzz()
		if #stickers == 0 then return end
		local now = os.clock()
		if now < stickerPollAt then return end
		stickerPollAt = now + Sticker.POLL_SECONDS
		placeStickers()
	end))

	UserInputService.InputBegan:Connect(function(input: InputObject)
		-- Every worn picture answers its button's press, whatever the press does (a tab turned, a window shut).
		for _, sticker in stickers do
			if sticker.Key == input.KeyCode and sticker.Frame.Parent and not sticker.IsLeaving then dip(sticker) end
		end
		local isPress = input.KeyCode == Enum.KeyCode.ButtonA
		if isPress or DPAD_WAYS[input.KeyCode] then steeredAt = os.clock() end
		if not ENGINE_KEYS[input.KeyCode] or not GuiService.SelectedObject then return end

		if isPress then GamepadController.Rumble(Ticks.PRESS, Ticks.PRESS_SECONDS) end
		-- A screen's own A or R3 (Keys) is heard here (ENGINE_KEYS). The selected list card is pressed too by A: it only
		-- picks what is picked already.
		local stack = buttonStacks[input.KeyCode]
		local top = if stack then stack[#stack] else nil
		if top then top() end
	end)

	UserInputService.InputChanged:Connect(function(input: InputObject)
		if input.KeyCode ~= Enum.KeyCode.Thumbstick1 or input.Position.Magnitude < STICK_TILT then return end
		steeredAt = os.clock()
	end)

	-- Deferred past the engine's own scroll into view, which this corrects.
	local last: GuiObject? = nil
	local lastLayer: LayerCollector? = nil
	GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
		local from, fromLayer, to = last, lastLayer, GuiService.SelectedObject
		last = to
		lastLayer = if to then to:FindFirstAncestorWhichIsA("LayerCollector") else nil
		-- Deferred: the engine moves the selection before the press that moved it is heard.
		if from and to and from ~= to and to ~= written then task.defer(judgeMove, from, fromLayer, to) end
		written = nil
		-- A key worn only while the selection is somewhere (When) shows or goes as it moves.
		if #stickers > 0 then placeStickers() end
		local selected = GuiService.SelectedObject
		if not selected or not GamepadController.IsGamepad() then return end
		local list = selected:FindFirstAncestorWhichIsA("ScrollingFrame")
		if not list then return end
		task.defer(scrollToSelection, selected, list, list.CanvasPosition.Y / Scrollbar.Units(list))
	end)
	RunService.PreRender:Connect(frameLabel("GamepadController2", stepStick))
end

return Ignis.Register(GamepadController)
