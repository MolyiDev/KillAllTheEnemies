-- The skip vote under every scene that holds the match (CutsceneService): a boss's intro, the aircraft bringing the
-- squad in or taking whoever extracts out. HOLD TO SKIP rides the right of the scene's bottom bar while one plays: held
-- (the player's SKIP SCENE keys, Space and a pad's X by default, or the plate itself under a finger or the mouse) it
-- fills, ticking up, and once full the vote goes to the server and the plate shows how many of the squad have held.
-- Once everybody has, the server skips the scene: OnSkipped tells the scene playing to cut to its end.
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
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Pad = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Pad)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local KeybindsCore = require(ReplicatedStorage.GlobalShared.Core.KeybindsCore)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local EKeybinds = require(ReplicatedStorage.Types.Enums.EKeybinds)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)
local frameLabel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.frameLabel)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)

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
	-- The keyboard's cap is a wide key (SPACE by default).
	SPACE_KEY = 76,
	SPACE_TEXT = 16,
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
	-- The fill's bar along the bottom of the face.
	BAR = 5,
})

local Tune = table.freeze({
	-- Seconds a hold takes to fill, and to drain once let go short.
	HOLD_SECONDS = 0.9,
	DRAIN_SECONDS = 0.35,
	TICKS = 6,
	-- The plate's way in (after the scene's first beat) and out, its flash and ring as the vote goes, a count's pop.
	IN_DELAY = 1.2,
	IN = 0.45,
	OUT = 0.3,
	FLASH = 0.35,
	RING = 0.5,
	RING_GROWTH = 18,
	POP = 0.3,
	-- How much bigger the plate is held full, and at a count's pop.
	SWELL = 0.015,
	POP_SWELL = 0.06,
	RUMBLE = 0.35,
	RUMBLE_SECONDS = 0.12,
})

local CutsceneController = {}

-- Everybody watching held: the scene playing cuts to its end.
CutsceneController.OnSkipped = Signal.new()

local isShown = source(false)
local shownAt = source(-math.huge)
local hiddenAt = source(-math.huge)
local fill = source(0)
local isSent = source(false)
local sentAt = source(-math.huge)
local votes = source(0)
local needed = source(0)
local votedAt = source(-math.huge)
local now = source(0)
-- The scene's bottom bar as drawn, a share of the screen's height.
local barShare = source(function(): number
	return 0
end)

local heldAt: number? = nil
local fillValue = 0
local ticks = 0
local isUp = false

-- A scene is up on this client: the plate comes in on its bottom bar (`bar`, its height as drawn: a share of the
-- screen's) and a hold can start.
function CutsceneController.Begin(bar: () -> number)
	barShare(bar)
	if isUp then return end
	isUp = true
	heldAt = nil
	fillValue = 0
	ticks = 0
	fill(0)
	isSent(false)
	isShown(true)
	shownAt(UiClock.Now())
end

-- The scene is over here: the plate goes.
function CutsceneController.End()
	if not isUp then return end
	isUp = false
	heldAt = nil
	isShown(false)
	hiddenAt(UiClock.Now())
end

local function hold(isHeld: boolean)
	if not isUp or isSent() then return end
	if isHeld then
		if not heldAt then
			heldAt = UiClock.Now() - fillValue * Tune.HOLD_SECONDS
			ticks = math.floor(fillValue * Tune.TICKS)
		end
		return
	end
	heldAt = nil
end

local function step(dt: number)
	local t = UiClock.Now()
	now(t)
	if not isUp then return end
	if heldAt then
		fillValue = math.clamp((t - heldAt) / Tune.HOLD_SECONDS, 0, 1)
		local tick = math.floor(fillValue * Tune.TICKS)
		if tick > ticks then
			ticks = tick
			if tick < Tune.TICKS then uiSounds.Count(tick - 1, Tune.TICKS, 2) end
		end
		if fillValue >= 1 then
			heldAt = nil
			isSent(true)
			sentAt(t)
			SoundsCore.PlayClick()
			GamepadController.Rumble(Tune.RUMBLE, Tune.RUMBLE_SECONDS)
			ClientNetworkCutscenes.VoteSkip.Fire()
		end
	elseif not isSent() and fillValue > 0 then
		fillValue = math.max(fillValue - dt / Tune.DRAIN_SECONDS, 0)
	end
	fill(fillValue)
end

local function plate()
	-- 1 in, 0 out. Derived: the plate's place and the ScreenGui's switch both read it every frame.
	local present = derive(function(): number
		local t = now()
		if isShown() then return Motion.OutBack(Progress(t, shownAt(), Tune.IN, Tune.IN_DELAY)) end
		return 1 - Motion.Out(Progress(t, hiddenAt(), Tune.OUT))
	end)
	local sent = function(): number
		return now() - sentAt()
	end
	local isKeyboard = function(): boolean
		return not Pad.IsActive() and not Pad.IsTouch() and SKIP_KEY() ~= nil
	end
	local keyWidth = derive(function(): number
		return if isKeyboard() then Layout.SPACE_KEY else Layout.KEY
	end)
	-- The squad's count shows only with somebody else to wait for.
	local hasCount = function(): boolean
		return needed() > 1
	end
	local wordsX = function(): number
		return Layout.KEY_X + keyWidth() + Layout.KEY_GAP
	end
	local width = function(): number
		local past = if hasCount() then Layout.COUNT_GAP + Layout.COUNT.X + Layout.COUNT_EDGE else Layout.WORDS_EDGE
		return wordsX() + Layout.WORDS + past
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
			InputBegan = function(input: InputObject)
				-- Not a finger sliding in, which fires InputBegan too.
				if input.UserInputState ~= Enum.UserInputState.Begin then return end
				local kind = input.UserInputType
				if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then hold(true) end
			end,
			InputEnded = function(input: InputObject)
				local kind = input.UserInputType
				if kind == Enum.UserInputType.Touch or kind == Enum.UserInputType.MouseButton1 then hold(false) end
			end,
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
				Components.Plaque({
					Name = "SpaceKey",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Layout.KEY_X, 0.5, 0),
					Size = UDim2.fromOffset(Layout.SPACE_KEY, Layout.KEY),
					Visible = isKeyboard,
					ZIndex = 4,
					create("TextLabel")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						FontFace = Font.Display,
						TextSize = Layout.SPACE_TEXT,
						TextColor3 = Palette.White,
						Text = function()
							local key = SKIP_KEY()
							return if key then Components.KeyLabel(key) else ""
						end,
						ZIndex = 2,
					}),
				}),
				Components.PadGlyph(SKIP_PAD_KEY, Layout.KEY, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Layout.KEY_X, 0.5, 0),
					ZIndex = 4,
				}),
				Components.Tracked("HOLD TO SKIP", Layout.TEXT, 2, Font.Display, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = textX,
					Visible = function()
						return not isSent()
					end,
				}),
				Components.Tracked("WAITING", Layout.TEXT, 2, Font.Display, {
					AnchorPoint = Vector2.new(0, 0.5),
					Position = textX,
					Color = Palette.Lavender,
					Visible = isSent,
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
						Text = function()
							return `{votes()}/{needed()}`
						end,
						ZIndex = 5,
					}),
				}),
				-- The hold's fill: a white wash over the face and a bar along its bottom.
				create("Frame")({
					Name = "FillWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					create("Frame")({
						Name = "Wash",
						Size = function()
							return UDim2.fromScale(fill(), 1)
						end,
						BackgroundColor3 = Palette.White,
						BackgroundTransparency = 0.82,
						BorderSizePixel = 0,
					}),
					create("Frame")({
						Name = "Bar",
						AnchorPoint = Vector2.new(0, 1),
						Position = UDim2.fromScale(0, 1),
						Size = function()
							return UDim2.new(fill(), 0, 0, Layout.BAR)
						end,
						BackgroundColor3 = Palette.Pink,
						BorderSizePixel = 0,
					}),
				}),
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 6,
					BackgroundTransparency = function()
						local left = 1 - Progress(now(), sentAt(), Tune.FLASH)
						return 1 - 0.85 * left * left
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				}),
			}),
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Visible = function()
					return sent() < Tune.RING
				end,
				Size = function()
					local grown = math.round(Tune.RING_GROWTH * Motion.Out(Progress(now(), sentAt(), Tune.RING)))
					return UDim2.new(1, grown * 2, 1, grown * 2)
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				create("UIStroke")({
					Color = Palette.Pink,
					Thickness = 2,
					Transparency = function()
						return Progress(now(), sentAt(), Tune.RING)
					end,
				}),
			}),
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
			hold(true)
		elseif inputState == Enum.UserInputState.End or inputState == Enum.UserInputState.Cancel then
			hold(false)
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
