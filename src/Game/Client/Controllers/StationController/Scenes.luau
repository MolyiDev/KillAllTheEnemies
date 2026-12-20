-- The tutorial's cinematic in numbered scenes (PlanTutorial.md, "The scenes, numbered"), so "scene 3" names one place in
-- it: each scene is a stretch of one part's own clock (the dig, the station, the fall, the landing, the scan, the Cannon
-- and the escape), and the tag in the screen's top right corner (StationController: on in Studio, `station scenes` flips it) shows
-- the one playing and how far into it. A beat moved in a part moves its scene with it: the edges are read off the
-- parts' own beats, never written here as numbers.
-- A plain module: StationController asks it which scene a part's clock is in and draws the tag it makes.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Cannon = require(script.Parent.Cannon)
local Dig = require(script.Parent.Dig)
local Escape = require(script.Parent.Escape)
local Landing = require(script.Parent.Landing)
local Scene = require(script.Parent.Scene)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)

local Scenes = {}

-- Each part of the cinematic with a clock of its own. "Cannon" is the T-Rex's charge up to the press, "Fired" the
-- Cannon's scene from the press (its clock from the press).
export type TPart = "Dig" | "Station" | "Fall" | "Landing" | "Scan" | "Cannon" | "Fired" | "Escape"

-- Number: what the user calls it by. From: where it starts on its part's clock (it runs to the next one of the same
-- part, or the part's end).
export type TScene = { Number: number, Name: string, Part: TPart, From: number }

local DIG_T = Dig.T :: any
local STATION_T = Scene.T :: any
local LANDING_T = Landing.T :: any
local ESCAPE_T = Escape.T :: any

local function scene(number: number, name: string, part: TPart, from: number): TScene
	return table.freeze({ Number = number, Name = name, Part = part, From = from })
end

Scenes.LIST = table.freeze({
	scene(1, "THE QUIET EVENING", "Dig", 0),
	scene(2, "BRAVO'S STAND", "Dig", DIG_T.SHOT2),
	scene(3, "THE COMMAND DECK", "Station", 0),
	scene(4, "TO THE POD", "Station", STATION_T.DESK_END),
	scene(5, "THE DROP", "Station", STATION_T.LAUNCH),
	scene(5, "THE DROP", "Fall", 0),
	scene(6, "THE LANDING", "Landing", 0),
	scene(7, "THE DECOY", "Landing", LANDING_T.CUT_INSIDE),
	scene(8, "THE SCAN", "Scan", 0),
	scene(9, "THE T-REX'S CHARGE", "Cannon", 0),
	scene(10, "THE ORBITAL CANNON", "Fired", 0),
	scene(11, "LIFT-OFF", "Escape", 0),
	scene(12, "OVER THE PLANET", "Escape", ESCAPE_T.CUT_SPACE),
	scene(13, "THE DIG, AFTER", "Escape", ESCAPE_T.CUT_DIG),
})

-- Scene 5 starts in the station (the hatch) and goes on in the fall: its seconds count from its start in the station.
local DROP_BEFORE_FALL: number = STATION_T.LENGTH - STATION_T.LAUNCH

export type TTag = { Gui: ScreenGui, Label: TextLabel, Text: string }

-- The scene `t` seconds into `part`, and how far into that scene it is.
function Scenes.Of(part: TPart, t: number): (TScene?, number)
	local found: TScene? = nil
	for _, scene in Scenes.LIST do
		if scene.Part == part and t >= scene.From then found = scene end
	end
	if not found then return nil, 0 end
	local into = t - found.From
	if part == "Fall" then
		into += DROP_BEFORE_FALL
	end

	return found, into
end

-- The Cannon's scene: the charge until the press, then the Cannon fired (its clock from the press).
function Scenes.OfCannon(cannon: Cannon.TCannon): (TScene?, number)
	local pressAt = cannon.PressAt
	if pressAt then return Scenes.Of("Fired", cannon.Clock - pressAt) end

	return Scenes.Of("Cannon", cannon.Clock)
end

-- The corner tag, made hidden.
function Scenes.NewTag(): TTag
	local gui = Instance.new("ScreenGui")
	gui.Name = "TutorialSceneTag"
	gui.ResetOnSpawn = false
	gui.DisplayOrder = 100
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.Enabled = false
	local label = Instance.new("TextLabel")
	label.AutoLocalize = false
	label.BackgroundTransparency = 1
	-- Top right, in the letterbox's top bar: Roblox's own buttons hold the top left.
	label.AnchorPoint = Vector2.new(1, 0)
	label.Position = UDim2.new(1, -18, 0, 12)
	label.Size = UDim2.fromOffset(600, 24)
	label.TextXAlignment = Enum.TextXAlignment.Right
	label.FontFace = Theme.Font.Bold
	label.TextSize = 20
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = ""
	label.Parent = gui
	gui.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	return { Gui = gui, Label = label, Text = "" }
end

-- The tag shows `scene`, `into` seconds in; nil hides it. Written only when its words change (a tenth of a second).
function Scenes.Write(tag: TTag, scene: TScene?, into: number)
	local text = if scene then string.format("SCENE %d  %s  %.1f s", scene.Number, scene.Name, into) else ""
	if text == tag.Text then return end
	tag.Text = text
	tag.Label.Text = text
	tag.Gui.Enabled = scene ~= nil
end

return Scenes
