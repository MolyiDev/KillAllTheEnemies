-- The pad's marker (UI/PadMarker) on the HUD's own pieces, for rur: two upgrade-style cards wearing their pad keys and
-- an EXIT slab. The selection lands on the first card 0.3 s in (it arrives from outside), glides to the second at 1.2
-- (it stretches toward it), and to EXIT at 2.1, then leaves at 3 (it lingers, drifts out and goes):
--   rur-native render --headless --offline --rojo <game.project.json without its comments> \
--     --story tools/uimatt/PadMarker.story.luau --viewport 1920x1080 --scale 1 --background 40,40,60 --time <s> --dir <out>
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.PadMarker)

local create = vide.create

local function card(name: string, x: number, key: Enum.KeyCode, padKey: Enum.KeyCode, accent: Color3): TextButton
	local hand = Hand.React("Take")
	return Components.Button({
		Name = name,
		Position = UDim2.fromOffset(x, 380),
		Size = UDim2.fromOffset(150, 150),
		BackgroundTransparency = 1,
		hand.Events,
		Components.Card({
			Accent = accent,
			Band = 35,
			Brackets = hand.Rise,
			BracketTransparency = function()
				return 0.65 - 0.35 * hand.Light()
			end,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({ Scale = hand.Scale }),
			Components.KeyBadge(key, 30, { Position = UDim2.fromOffset(112, 8), ZIndex = 3 }, padKey),
		}),
	}) :: TextButton
end

return {
	vide = vide,
	story = function()
		local stage = Instance.new("Frame")
		stage.Size = UDim2.fromOffset(1920, 1080)
		stage.BackgroundTransparency = 1
		local buttons = {}
		vide.mount(function()
			buttons[1] = card("Health", 640, Enum.KeyCode.C, Enum.KeyCode.DPadUp, Color3.fromRGB(51, 217, 128))
			buttons[2] = card("Gun", 860, Enum.KeyCode.V, Enum.KeyCode.DPadDown, Color3.fromRGB(255, 193, 59))
			buttons[3] = ExitButton.Build(function()
				return 0
			end, function() end)
			return create("Frame")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				buttons[1],
				buttons[2],
				buttons[3],
			})
		end, stage)

		-- rur draws the story's own tree only: the marker's pieces are laid over it, in its own px.
		local overlay = Instance.new("Frame")
		overlay.Name = "Marker"
		overlay.Size = UDim2.fromScale(1, 1)
		overlay.BackgroundTransparency = 1
		overlay.ZIndex = 50
		overlay.Parent = stage
		local marker = Players.LocalPlayer:WaitForChild("PlayerGui"):WaitForChild("PadMarker") :: ScreenGui
		for _, child in marker:GetChildren() do
			child.Parent = overlay
		end
		marker:GetPropertyChangedSignal("Enabled"):Connect(function()
			overlay.Visible = marker.Enabled
		end)
		overlay.Visible = false

		task.delay(0.3, function()
			GuiService.SelectedObject = buttons[1]
		end)
		task.delay(1.2, function()
			GuiService.SelectedObject = buttons[2]
		end)
		task.delay(2.1, function()
			GuiService.SelectedObject = buttons[3]
		end)
		task.delay(3, function()
			GuiService.SelectedObject = nil
		end)

		return stage
	end,
}
