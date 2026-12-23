-- The skip vote under every scene that holds the match (CutsceneService): a boss's intro, the aircraft bringing the
-- squad in or taking whoever extracts out. HOLD TO SKIP rides the right of the scene's bottom bar while one plays: held
-- (the player's SKIP SCENE keys, Space and a pad's X by default, or the plate itself under a finger or the mouse) it
-- fills, ticking up (UI/HoldButton), and once full the vote goes to the server and the plate shows how many of the
-- squad have held. Once everybody has, the server skips the scene: OnSkipped tells the scene playing to cut to its end.
-- The tutorial's intro plays on one client alone: its hold is that client's, with no vote (Begin's `skip`).
local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Signal = require(ReplicatedStorage.Packages.Signal)
local vide = require(ReplicatedStorage.Packages.vide)
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local GamepadController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.GamepadController)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local HoldButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HoldButton)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local storyRun = require(script.Parent.Parent.Utils.storyRun)

local ServerNetworkCutscenes = Network.Server.Cutscenes
local ClientNetworkCutscenes = Network.Client.Cutscenes

local LocalPlayer = Players.LocalPlayer
local create = vide.create
local source = vide.source
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local ACTION = "CutsceneSkip"
local SKIP_KEY = KeybindsController.Key(EKeybinds.SkipScene, EKeybindsPlatform.PC)
local SKIP_PAD_KEY = KeybindsController.Key(EKeybinds.SkipScene, EKeybindsPlatform.Gamepad)

-- Px at 1080, from the screen's right edge.
local Layout = table.freeze({
	EDGE = 28,
	-- A phone's: the plate is laid on the whole screen, as the bars are, so this keeps it off a rounded corner.
	TOUCH_EDGE = 64,
	-- How far past the plate its brackets and glow reach: parked off screen by this too, or they peek in at the edge.
	OVERHANG = 32,
	HEIGHT = 66,
	KEY = 38,
	KEY_X = 16,
	KEY_GAP = 12,
	TEXT = 25,
	-- HOLD TO SKIP's room at TEXT: 185 drawn at 1080, more on a small screen, where each letter's box rounds up to a
	-- whole px. Measure it again after changing the words or TEXT.
	WORDS = 197,
	-- From the words to the plate's right edge, with no count there.
	WORDS_EDGE = 55,
	COUNT = Vector2.new(70, 40),
	COUNT_TEXT = 24,
	COUNT_GAP = 14,
	COUNT_EDGE = 12,
})

local Tune = table.freeze({
	-- Seconds a hold takes to fill, and to drain once let go short.
	HOLD_SECONDS = 0.9,
	DRAIN_SECONDS = 0.35,
	TICKS = 6,
	-- The plate's way in (after the scene's first beat) and out, a count's pop.
	IN_DELAY = 1.2,
	IN = 0.45,
	OUT = 0.3,
	POP = 0.3,
	-- How much bigger the plate is held full, and at a count's pop.
	SWELL = 0.015,
	POP_SWELL = 0.06,
	RUMBLE = 0.35,
	RUMBLE_SECONDS = 0.12,
})

-- Who skips a scene (Begin): "Squad" by the squad's vote, in the tutorial too; a function by this client alone, called
-- as its hold is done.
export type TSkip = "Squad" | () -> ()

local CutsceneController = {}

-- Everybody watching held: the scene playing cuts to its end.
CutsceneController.OnSkipped = Signal.new()

local isShown = source(false)
local shownAt = source(-math.huge)
local hiddenAt = source(-math.huge)
local isSent = source(false)
local votes = source(0)
local needed = source(0)
local votedAt = source(-math.huge)
local now = source(0)
-- The scene's bottom bar as drawn, a share of the screen's height.
local barShare = source(function(): number
	return 0
end)

local isUp = false
-- Whether the scene up can be skipped: the tutorial's only where its scene says so (Begin), and no plate comes in for
-- the others.
local isSkippable = false
-- This client's own skip of the scene up, nil where the squad votes.
local ownSkip: (() -> ())? = nil
local isOwn = source(false)
local hold = HoldButton.Clock({
	Seconds = Tune.HOLD_SECONDS,
	DrainSeconds = Tune.DRAIN_SECONDS,
	Ticks = Tune.TICKS,
	CanHold = function(): boolean
		return isUp and isSkippable and not isSent()
	end,
	OnDone = function()
		isSent(true)
		SoundsCore.PlayClick()
		GamepadController.Rumble(Tune.RUMBLE, Tune.RUMBLE_SECONDS)
		local skip = ownSkip
		if skip then
			skip()
			return
		end
		ClientNetworkCutscenes.VoteSkip.Fire()
	end,
})
local fill = hold.Fill

-- A scene is up on this client: the plate comes in on its bottom bar (`bar`, its height as drawn: a share of the
-- screen's) and a hold can start. `skip`: who skips it (TSkip); by default the squad, and in the tutorial nobody.
function CutsceneController.Begin(bar: () -> number, skip: TSkip?)
	barShare(bar)
	if isUp then return end
	isUp = true
	isSkippable = skip ~= nil or not storyRun.IsOn()
	ownSkip = if type(skip) == "function" then skip else nil
	isOwn(ownSkip ~= nil)
	hold.Reset()
	isSent(false)
	if not isSkippable then return end
	isShown(true)
	shownAt(UiClock.Now())
end

-- Whether a scene is up on this client (Begin to End): the body is held still through it (TimeController).
function CutsceneController.IsPlaying(): boolean
	return isUp
end

-- The scene is over here: the plate goes.
function CutsceneController.End()
	if not isUp then return end
	isUp = false
	hold.Hold(false)
	isShown(false)
	hiddenAt(UiClock.Now())
end

local function step(dt: number)
	local t = UiClock.Now()
	now(t)
	if not isUp then return end
	hold.Step(t, dt)
end

local function plate()
	-- 1 in, 0 out. Derived: the plate's place and the ScreenGui's switch both read it every frame.
	local present = derive(function(): number
		local t = now()
		if isShown() then return Motion.OutBack(Progress(t, shownAt(), Tune.IN, Tune.IN_DELAY)) end
		return 1 - Motion.Out(Progress(t, hiddenAt(), Tune.OUT))
	end)
	local isKeyboard = function(): boolean
		return not Pad.IsActive() and not Pad.IsTouch() and SKIP_KEY() ~= nil
	end
	local keyWidth = derive(function(): number
		return if isKeyboard() then Components.WORD_KEY_SIZE.X else Layout.KEY
	end)
	-- The squad's count shows only with somebody else to wait for.
	local hasCount = function(): boolean
		return needed() > 1 and not isOwn()
	end
	local wordsX = function(): number
		return Layout.KEY_X + keyWidth() + Layout.KEY_GAP
	end
	-- HOLD TO SKIP's room, grown by as much as the player's language makes it (or WAITING) longer than the English.
	local wordsRoom = derive(function(): number
		local english = TextFit.Width("HOLD TO SKIP", Layout.TEXT)
		local skip = TextFit.Width(Translate.T("HOLD TO SKIP"), Layout.TEXT)
		local waiting = TextFit.Width(Translate.T("WAITING"), Layout.TEXT)
		return math.max(Layout.WORDS, math.ceil(Layout.WORDS * math.max(skip, waiting) / english))
	end)
	local width = function(): number
		local past = if hasCount() then Layout.COUNT_GAP + Layout.COUNT.X + Layout.COUNT_EDGE else Layout.WORDS_EDGE
		return wordsX() + wordsRoom() + past
	end
	local textX = function(): UDim2
		return UDim2.new(0, wordsX(), 0.5, 0)
	end

	-- Laid out at 1080 and scaled to the screen about its middle.
	local scale = create("UIScale")({ Scale = 1 })
	local root = create("Frame")({
		Name = "Root",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		scale,
		create("TextButton")({
			Name = "Skip",
			-- Centred, so the hold's swell and the vote's pop grow about its middle.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				local w = width()
				local edge = if Pad.IsTouch() then Layout.TOUCH_EDGE else Layout.EDGE
				local away = math.round((1 - present()) * (w + edge + Layout.OVERHANG))
				local bar = barShare()
				return UDim2.new(1, -edge - w / 2 + away, 1 - bar() / 2, 0)
			end,
			Size = function()
				return UDim2.fromOffset(width(), Layout.HEIGHT)
			end,
			BackgroundTransparency = 1,
			AutoButtonColor = false,
			Text = "",
			HoldButton.Pointer(hold),
			create("UIScale")({
				Scale = function()
					local pop = Motion.Bump(Progress(now(), votedAt(), Tune.POP))
					return 1 + Tune.SWELL * fill() + Tune.POP_SWELL * pop
				end,
			}),
			Components.DarkPlate({
				Brackets = function()
					return math.max(fill(), if isSent() then 1 else 0)
				end,
				BracketsClosed = isSent,
				Glow = Palette.Pink,
				GlowTransparency = function()
					return 0.8 - 0.4 * fill()
				end,
			}, {
				Name = "Plate",
				Size = UDim2.fromScale(1, 1),
				Components.WordKey(SKIP_KEY, {
					Name = "SpaceKey",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Layout.KEY_X, 0.5, 0),
					ZIndex = 4,
				}),
				Components.PadGlyph(SKIP_PAD_KEY, Layout.KEY, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Layout.KEY_X, 0.5, 0),
					ZIndex = 4,
				}),
				Lettered.Tracked({
					Text = "HOLD TO SKIP",
					Size = Layout.TEXT,
					Tracking = 2,
					Color = Palette.White,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = textX,
					Visible = function()
						return not isSent()
					end,
					ZIndex = 4,
				}),
				Lettered.Tracked({
					Text = "WAITING",
					Size = Layout.TEXT,
					Tracking = 2,
					Color = Palette.Lavender,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = textX,
					Visible = isSent,
					ZIndex = 4,
				}),
				Components.Slab({
					Kind = function()
						return if isSent() then "Pink" else "Steel"
					end,
				}, {
					Name = "Count",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = UDim2.new(1, -Layout.COUNT_EDGE, 0.5, 0),
					Size = UDim2.fromOffset(Layout.COUNT.X, Layout.COUNT.Y),
					Visible = hasCount,
					create("TextLabel")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						FontFace = Font.Display,
						TextSize = Layout.COUNT_TEXT,
						TextColor3 = Palette.White,
						AutoLocalize = false,
						Text = function()
							return `{votes()}/{needed()}`
						end,
						ZIndex = 5,
					}),
				}),
				HoldButton.Face(hold, now, Palette.Pink, 3),
			}),
			HoldButton.Ring(hold, now, Palette.Pink),
		}),
	})
	local function fit()
		local s = Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y)
		scale.Scale = s
		root.Size = UDim2.fromScale(1 / s, 1 / s)
	end
	fit()
	Workspace.CurrentCamera:GetPropertyChangedSignal("ViewportSize"):Connect(fit)

	return create("ScreenGui")({
		Name = "CutsceneSkip",
		ResetOnSpawn = false,
		-- Over the scenes' letterboxes, in their space: the whole screen.
		DisplayOrder = 60,
		ScreenInsets = Enum.ScreenInsets.None,
		-- Off until the plate starts in (it waits out the scene's first beat), and again once it is out; OutBack(0) leaves
		-- float dust over 0.
		Enabled = function()
			return present() > 0.001
		end,
		root,
	})
end

ServerNetworkCutscenes.SkipVotes.On(function(count: number, total: number)
	if count > votes() then votedAt(UiClock.Now()) end
	votes(count)
	needed(total)
end)

ServerNetworkCutscenes.Skipped.On(function()
	CutsceneController.OnSkipped:Fire()
end)

-- Above the default bindings and KeybindsController (Space is jump by default): while a scene plays, its skip keys
-- skip it and do nothing else.
local function bindSkip()
	ContextActionService:UnbindAction(ACTION)
	local keys = KeybindsCore.Bindables(EKeybinds.SkipScene)
	if #keys == 0 then return end
	ContextActionService:BindActionAtPriority(ACTION, function(_, inputState: Enum.UserInputState)
		if not isUp then return Enum.ContextActionResult.Pass end
		if inputState == Enum.UserInputState.Begin then
			hold.Hold(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			hold.Hold(false)
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.ContextActionPriority.High.Value, table.unpack(keys))
end

CutsceneController.OnStart = function()
	vide.mount(plate, LocalPlayer:WaitForChild("PlayerGui"))
	bindSkip()
	KeybindsCore.OnChanged:Connect(function(action: string)
		if action == EKeybinds.SkipScene then bindSkip() end
	end)
	RunService.PreRender:Connect(frameLabel("CutsceneController", step))
end

return Ignis.Register(CutsceneController)
