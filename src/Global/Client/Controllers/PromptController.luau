-- The ProximityPrompts drawn in the house look (UI/WorldPrompt), in either place. A system asks for its prompt by name
-- (`PromptController.Draw`) and sets that prompt's Style to Custom in Studio, so Roblox draws nothing of its own; a
-- Custom prompt nobody asks for stays undrawn (a prompt left in a place by an older build).
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)

type TPlacement = WorldPrompt.TPlacement

local PromptController = {}

-- Each prompt name drawn, with the picture (an EIcons name) its plate hangs off its end, or false for none.
local drawn: { [string]: string | false } = {}
-- Each prompt name's thing, which its plate stands under (WorldPrompt.TPlacement); none: under the prompt's own point.
local placements: { [string]: TPlacement? } = {}
-- Each prompt up, with the function that takes its plate down; false while its plate is still being made (Show
-- yields while it measures the words).
local hides: { [ProximityPrompt]: (() -> ()) | false } = {}

-- Draws every prompt named `name` in the house look while Roblox shows it, with `picture` (an EIcons name) on its plate
-- if it gives something, under its thing by `placement` (nil: under the prompt's own point).
function PromptController.Draw(name: string, picture: string?, placement: TPlacement?)
	drawn[name] = picture or false
	placements[name] = placement
end

PromptController.OnStart = function()
	ProximityPromptService.PromptShown:Connect(function(prompt: ProximityPrompt)
		local picture = drawn[prompt.Name]
		if picture == nil then return end
		local hide = hides[prompt]
		if hide then hide() end
		hides[prompt] = false
		local shownHide = WorldPrompt.Show(prompt, picture or nil, placements[prompt.Name])
		-- Hidden while it was being made: take it down at once.
		if hides[prompt] ~= false then
			shownHide()
			return
		end
		hides[prompt] = shownHide
	end)
	ProximityPromptService.PromptHidden:Connect(function(prompt: ProximityPrompt)
		local hide = hides[prompt]
		if hide == nil then return end
		hides[prompt] = nil
		if hide then hide() end
	end)
end

return Ignis.Register(PromptController)
