-- Every line spoken in the game: a radio line in the bottom bar of the scene that says it (Radio). GOOBER, the
-- station's AI, says every line the game itself says, with its face (Goober); a trooper of Bravo's says theirs with
-- theirs (Bravo: the face their head wears in the world); any other voice has the meter. A scene tells it its
-- letterbox's bar first (Begin), or that the line is said over the HUD, where it stands over the Gold counter and the
-- toast rises out of its way (hudLine), and lets go as it ends (End); a line takes no input, a scene's skip skipping it
-- with the rest. GOOBER's and Bravo's lines are voiced (UI/Radio/speak), one voice at a time.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Bravo = require(script.Bravo)
local Gold = require(script.Parent.HudController.Gold)
local hudLine = require(script.Parent.Parent.Utils.hudLine)
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Radio = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio)
local Goober = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

local DialogueController = {}

-- Over the scenes' letterboxes and their black (50), under HOLD TO SKIP (60); under the squad screen while that is open
-- (HudController's DISPLAY_ORDERS), whose rows it would be written across.
local ORDER = 55
local UNDER_SQUAD_ORDER = 11

-- Lines said so far: whoever said one knows by it whether another has taken its place.
DialogueController.LineId = 0

local screen: ScreenGui? = nil
-- Lines stand over the HUD, no scene up (Begin).
local isOverHud = false
local radio: Radio.TRadio? = nil
local goober: Radio.TPortrait? = nil
-- Bravo's portraits, made as each first speaks.
local bravo: { [number]: Radio.TPortrait } = {}

-- The camera's, never the ScreenGui's own: switched off it has no size of the screen's yet, and a match's first line was
-- laid out for one 600 px tall.
local function screenSize(): Vector2
	return Workspace.CurrentCamera.ViewportSize
end

-- Where a line over the HUD stands: its lowest edge in screen px over the screen's bottom.
local function overGold(): number
	return math.round(Theme.HudScale(screenSize().Y) * (Gold.Top() + hudLine.OVER_GOLD))
end

-- A line over the HUD came in with its top `top` screen px over the screen's bottom, or went (nil).
local function placed(top: number?)
	hudLine.Set(if top then top / Theme.HudScale(screenSize().Y) else 0, UiClock.Now())
end

local function step(now: number): boolean
	local current = radio
	if not current then return false end
	local isUp = current.Step(now)
	local gui = screen
	if gui then
		local order = if isOverHud and hudLine.IsSquadUp then UNDER_SQUAD_ORDER else ORDER
		if gui.DisplayOrder ~= order then gui.DisplayOrder = order end
		if not isUp then gui.Enabled = false end
	end
	return isUp
end

-- A scene with its letterbox is up: lines sit in its bottom bar (`bar`, its height as drawn: a share of the screen's);
-- with `isBare`, none is: they stand over the HUD's Gold counter.
function DialogueController.Begin(bar: () -> number, isBare: boolean?)
	isOverHud = isBare == true
	if radio then radio.SetBar(bar, if isBare then overGold else nil) end
end

-- GOOBER says `text` with its face in `mood`, staying `hold` seconds once whole. Rich text: a word in a `<font color>`
-- is lit and bobs (and lifts its brows). `voice`: its words in English, which name its voice, for a line built with a
-- number and so already in the player's language.
function DialogueController.Goober(text: string, mood: GooberFace.TMood?, hold: number?, voice: string?)
	local current = radio
	if not current or not screen then return end
	screen.Enabled = true
	DialogueController.LineId += 1
	current.Say(text, Goober.NAME, Goober.COLOR, hold, goober, mood)
	speak.Say("Goober", voice or text)
	UiClock.Wake(step)
end

-- Whether a line is up, whoever's.
function DialogueController.IsSpeaking(): boolean
	return screen ~= nil and screen.Enabled
end

-- GOOBER's face as it is drawn while it speaks (a story's spotlight runs its squares from it); its Parent is nil while
-- it is not up.
function DialogueController.GooberFrame(): GuiObject?
	local current = goober
	return if current then current.Frame else nil
end

-- Bravo's trooper `index` (1 Reyes to 4 Doc) says `text` over the radio as `speaker` in `color`, their face in `mood`
-- (bravoFace's moods), as Goober.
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
	DialogueController.LineId += 1
	current.Say(text, speaker, color, hold, portrait, mood)
	speak.Say("Bravo", text)
	UiClock.Wake(step)
end

-- `text` said over the radio by `speaker` in `color` (a voice with no face: the meter jumps with it), as Goober.
function DialogueController.Say(text: string, speaker: string, color: Color3, hold: number?)
	local current = radio
	if not current or not screen then return end
	screen.Enabled = true
	DialogueController.LineId += 1
	current.Say(text, speaker, color, hold)
	-- A voice with no face has no file: the line before stops all the same.
	speak.Hush()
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
		speak.Hush()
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
	-- Across the whole screen, as the scenes' bars are.
	made.DisplayOrder = ORDER
	made.ScreenInsets = Enum.ScreenInsets.None
	made.Enabled = false
	local area = Instance.new("Frame")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Size = UDim2.fromScale(1, 1)
	area.Parent = made
	radio = Radio.New(area, UiClock.Now, placed, screenSize)
	goober = Goober.New(UiClock.Now)
	made.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")
	screen = made
end

return Ignis.Register(DialogueController)
