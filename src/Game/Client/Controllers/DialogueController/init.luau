-- Every line spoken in the game: a radio line in the bottom bar of the scene that says it (Radio). ECHO, the station's
-- AI, says every line the game itself says, with its face (Echo); a trooper of Bravo's says theirs with theirs (Bravo:
-- the face their head wears in the world); any other voice has the meter. A scene tells it its letterbox's bar first (Begin), or that the line is said over the HUD, where it
-- stands over the Gold counter and the toast rises out of its way (hudLine), and lets go as it ends (End); a line
-- takes no input, a scene's skip skipping it with the rest.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Bravo = require(script.Bravo)
local Echo = require(script.Echo)
local Radio = require(script.Radio)
local Gold = require(script.Parent.HudController.Gold)
local hudLine = require(script.Parent.Parent.Utils.hudLine)
local EchoFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.EchoFace)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local DialogueController = {}

local screen: ScreenGui? = nil
local radio: Radio.TRadio? = nil
local echo: Radio.TPortrait? = nil
-- Bravo's portraits, made as each first speaks.
local bravo: { [number]: Radio.TPortrait } = {}

-- Where a line over the HUD stands: its lowest edge in screen px over the screen's bottom.
local function overGold(): number
	local height = if screen then screen.AbsoluteSize.Y else 1080
	return math.round(Theme.HudScale(height) * (Gold.HEIGHT + hudLine.OVER_GOLD))
end

-- A line over the HUD came in with its top `top` screen px over the screen's bottom, or went (nil).
local function placed(top: number?)
	local height = if screen then screen.AbsoluteSize.Y else 1080
	hudLine.Set(if top then top / Theme.HudScale(height) else 0, UiClock.Now())
end

local function step(now: number): boolean
	local current = radio
	if not current then return false end
	local isUp = current.Step(now)
	if not isUp and screen then screen.Enabled = false end
	return isUp
end

-- A scene with its letterbox is up: lines sit in its bottom bar (`bar`, its height as drawn: a share of the screen's);
-- with `isBare`, none is: they stand over the HUD's Gold counter.
function DialogueController.Begin(bar: () -> number, isBare: boolean?)
	if radio then radio.SetBar(bar, if isBare then overGold else nil) end
end

-- ECHO says `text` with its face in `mood`, staying `hold` seconds once whole. Rich text: a word in a `<font color>` is
-- lit and bobs (and lifts its brows).
function DialogueController.Echo(text: string, mood: EchoFace.TMood?, hold: number?)
	local current = radio
	if not current or not screen then return end
	screen.Enabled = true
	current.Say(text, Echo.NAME, Echo.COLOR, hold, echo, mood)
	UiClock.Wake(step)
end

-- ECHO's face as it is drawn while it speaks (a story's spotlight runs its squares from it); its Parent is nil while it
-- is not up.
function DialogueController.EchoFrame(): GuiObject?
	local current = echo
	return if current then current.Frame else nil
end

-- Bravo's trooper `index` (1 Reyes to 4 Doc) says `text` over the radio as `speaker` in `color`, their face in `mood`
-- (bravoFace's moods), as Echo.
function DialogueController.Bravo(
	text: string,
	index: number,
	speaker: string,
	color: Color3,
	mood: string?,
	hold: number?
)
	local current = radio
	if not current or not screen then return end
	local portrait = bravo[index]
	if not portrait then
		portrait = Bravo.New(index)
		bravo[index] = portrait
	end
	screen.Enabled = true
	current.Say(text, speaker, color, hold, portrait, mood)
	UiClock.Wake(step)
end

-- `text` said over the radio by `speaker` in `color` (a voice with no face: the meter jumps with it), as Echo.
function DialogueController.Say(text: string, speaker: string, color: Color3, hold: number?)
	local current = radio
	if not current or not screen then return end
	screen.Enabled = true
	current.Say(text, speaker, color, hold)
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
	radio = Radio.New(area, UiClock.Now, placed)
	echo = Echo.New(UiClock.Now)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = made
end

return Ignis.Register(DialogueController)
