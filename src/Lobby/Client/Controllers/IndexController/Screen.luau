--!nonstrict
-- The index screen on his 1920 x 1080: the lobby dimmed as his lobby screens dim it, the categories (Categories), the
-- enemy grid (Grid), the picked enemy's stage and info (Info) and EXIT. The HUD's pills stay up over it. Pieces arrive
-- staged by what the screen is for (ScreenMotion): the grid, then the categories, the info and its stage; EXIT comes
-- in with the first panel.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local Categories = require(script.Parent.Categories)
local Grid = require(script.Parent.Grid)
local Info = require(script.Parent.Info)
local Parts = require(script.Parent.Parts)
local Types = require(script.Parent.Types)

local create = vide.create

local Timing = table.freeze({
	DIM = ScreenMotion.Timing.DIM,
})

local Screen = {}

function Screen.Build(state: Types.TIndexState, actions: Types.TIndexActions): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)

	return {
		-- Past the screen's edges whatever its shape, and it takes the clicks the pieces do not: this is a page, so a
		-- click on nothing shuts nothing.
		create("TextButton")({
			Name = "Dim",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(4, 4),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * (1 - dimFaded())
			end,
		}),
		-- A frame each, in the order they drop in: the three in one held a phone 590 ms as it first opened.
		Kept.Part(function(): Frame
			return Categories.Build(state, actions, elapsed)
		end),
		Kept.Part(function(): Frame
			return Grid.Build(state, actions, elapsed)
		end),
		Kept.Part(function(): Frame
			return Info.Build(state, actions, elapsed)
		end),
		ExitButton.Build(
			vide.derive(function(): number
				return ScreenMotion.Gone(state.IsOpen(), elapsed())
			end),
			actions.Close
		),
	}
end

return Screen
