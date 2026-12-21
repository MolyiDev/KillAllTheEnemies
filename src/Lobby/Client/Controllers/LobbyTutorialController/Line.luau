-- GOOBER's line in the lobby: the radio's (UI/Radio), with its face and its voice, bare over whatever is up. Each place
-- it speaks over says where it has room (TSpot): over the HUD's slabs, or between a page's two panels.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local GooberFace = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.GooberFace)
local Radio = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio)
local Goober = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.Goober)
local speak = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Radio.speak)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local TypedLine = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TypedLine)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)

-- All in screen px: how far its lowest edge stands over the screen's bottom, its middle, the most it takes across.
export type TSpot = () -> (number, number, number)

export type TLine = {
	-- Said at `spot`, up until the next one or Leave.
	Say: (text: string, mood: GooberFace.TMood, spot: TSpot) -> (),
	-- Falls out.
	Leave: () -> (),
	-- GOOBER's face as drawn: its Parent is nil while it is not up.
	Face: () -> GuiObject,
	Destroy: () -> (),
}

local Line = {}

function Line.New(order: number): TLine
	TypedLine.Warm(Theme.Font.Display)
	local screen = Instance.new("ScreenGui")
	screen.Name = "Dialogue"
	screen.ResetOnSpawn = false
	screen.DisplayOrder = order
	screen.ScreenInsets = Enum.ScreenInsets.None
	screen.Enabled = false
	local area = Instance.new("Frame")
	area.Name = "Area"
	area.BackgroundTransparency = 1
	area.Size = UDim2.fromScale(1, 1)
	area.Parent = screen

	local radio = Radio.New(area, UiClock.Now, nil, function(): Vector2
		return Workspace.CurrentCamera.ViewportSize
	end)
	local goober = Goober.New(UiClock.Now)
	local isDead = false
	screen.Parent = Players.LocalPlayer:WaitForChild("PlayerGui")

	local function step(now: number): boolean
		if isDead then return false end
		local isUp = radio.Step(now)
		if not isUp then screen.Enabled = false end
		return isUp
	end

	return {
		Say = function(text: string, mood: GooberFace.TMood, spot: TSpot)
			radio.SetBar(function(): number
				return 0
			end, function(): number
				return (spot())
			end, function(): (number, number)
				local _, middle, most = spot()
				return middle, most
			end)
			screen.Enabled = true
			radio.Say(text, Goober.NAME, Goober.COLOR, math.huge, goober, mood)
			speak.Say("Goober", text)
			UiClock.Wake(step)
		end,
		Leave = radio.Leave,
		Face = function(): GuiObject
			return goober.Frame
		end,
		Destroy = function()
			isDead = true
			speak.Hush()
			screen:Destroy()
		end,
	}
end

return Line
