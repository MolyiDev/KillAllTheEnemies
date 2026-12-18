-- Every line spoken in the game: a radio line in the bottom bar of the scene that says it (Radio). Lines are only said
-- under a scene's letterbox, so a scene tells it its bar first (Begin) and lets go as it ends (End); a line takes no
-- input, the scene's skip skipping it with the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Radio = require(script.Radio)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local DialogueController = {}

-- Who says a line when the scene names nobody.
local SPEAKER = "RADIO"
local COLOR = Theme.Palette.Steel

local screen: ScreenGui? = nil
local radio: Radio.TRadio? = nil

local function step(now: number): boolean
	local current = radio
	if not current then return false end
	local isUp = current.Step(now)
	if not isUp and screen then screen.Enabled = false end
	return isUp
end

-- A scene with its letterbox is up: lines sit in its bottom bar (`bar`, its height as drawn: a share of the screen's).
function DialogueController.Begin(bar: () -> number)
	if radio then radio.SetBar(bar) end
end

-- `text` said by `speaker` (RADIO without one) in `color`, staying `hold` seconds once whole. Rich text: a word in a
-- `<font color>` is lit and bobs. `portrait`: a face in the meter's place (EchoFace's frame), made to talk by the caller.
function DialogueController.Say(text: string, speaker: string?, color: Color3?, hold: number?, portrait: GuiObject?)
	local current = radio
	if not current or not screen then return end
	screen.Enabled = true
	current.Say(text, speaker or SPEAKER, color or COLOR, hold, portrait)
	UiClock.Wake(step)
end

-- The voice cut off mid-word: the line breaks up.
function DialogueController.Cut()
	if radio then radio.Cut() end
end

-- The scene is over: the line up falls out, or with `isAtOnce` (a skip's cut to black) is gone.
function DialogueController.End(isAtOnce: boolean?)
	local current = radio
	if not current then return end
	if isAtOnce then
		current.Clear()
		if screen then screen.Enabled = false end
		return
	end
	current.Leave()
end

DialogueController.OnStart = function()
	-- Measured now, so the first line of the match is laid out from its letters' own widths.
	TypedLine.Warm(Theme.Font.Bold)
	TypedLine.Warm(Theme.Font.Display)

	local made = Instance.new("ScreenGui")
	made.Name = "Dialogue"
	made.ResetOnSpawn = false
	-- Over the scenes' letterboxes and their black (50), under HOLD TO SKIP (60), across the whole screen as the bars are.
	made.DisplayOrder = 55
	made.ScreenInsets = Enum.ScreenInsets.None
	made.Enabled = false
	local area = Instance.new("Frame")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Size = UDim2.fromScale(1, 1)
	area.Parent = made
	radio = Radio.New(area, UiClock.Now)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = made
end

return Ignis.Register(DialogueController)
