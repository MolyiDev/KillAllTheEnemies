-- The ProximityPrompts drawn in the house look (UI/WorldPrompt), in either place. A system asks for its prompt by name
-- (`PromptController.Draw`) and sets that prompt's Style to Custom in Studio, so Roblox draws nothing of its own; a
-- Custom prompt nobody asks for stays undrawn (a prompt left in a place by an older build). One that is held and was only
-- tapped says so on its plate, refused (HOLD TO BUY): a tap did nothing and never said why.
local ProximityPromptService = game:GetService("ProximityPromptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Ignis = require(ReplicatedStorage.Packages.Ignis)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local WorldPrompt = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.WorldPrompt)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)

type TPlacement = WorldPrompt.TPlacement

-- What a prompt let go too soon says, by its action (ActionText); any other says HOLD_WORD.
local HOLD_WORDS: { [string]: string } = table.freeze({
	["BUY"] = Translate.Mark("HOLD TO BUY"),
	["OPEN"] = Translate.Mark("HOLD TO OPEN"),
	["ROLL"] = Translate.Mark("HOLD TO ROLL"),
	["DRINK"] = Translate.Mark("HOLD TO DRINK"),
	["TAKE"] = Translate.Mark("HOLD TO TAKE"),
	["REROLL"] = Translate.Mark("HOLD TO REROLL"),
	["EXTRACT"] = Translate.Mark("HOLD TO EXTRACT"),
	["ESCAPE"] = Translate.Mark("HOLD TO ESCAPE"),
	["GET OUT"] = Translate.Mark("HOLD TO GET OUT"),
	["SEND IT BACK"] = Translate.Mark("HOLD TO SEND IT BACK"),
	["USE TURRET"] = Translate.Mark("HOLD TO USE"),
})
local HOLD_WORD = Translate.Mark("HOLD LONGER")
-- Held through, the engine ends the hold too, in no promised order with Triggered: a hold of this share of its time went
-- through.
local HELD_SHARE = 0.9

-- Every prompt's button on a pad, as F is every prompt's key: the left stick pressed in, free in every place.
local PAD_KEY = Enum.KeyCode.ButtonL3

local PromptController = {}

-- Each prompt name drawn, with the picture (an EIcons name) its plate hangs off its end, or false for none.
local drawn: { [string]: string | false } = {}
-- Each prompt name's thing, which its plate stands under (WorldPrompt.TPlacement); none: under the prompt's own point.
local placements: { [string]: TPlacement? } = {}
-- Each prompt up, with the function that takes its plate down; false while its plate is still being made (Show
-- yields while it measures the words).
local hides: { [ProximityPrompt]: (() -> ()) | false } = {}
-- When the hold of each prompt held now began (os.clock).
local heldAt: { [ProximityPrompt]: number } = {}

-- `prompt` was let go: too soon, and still up to be pressed, it says that it is held.
local function letGo(prompt: ProximityPrompt)
	local began = heldAt[prompt]
	heldAt[prompt] = nil
	if not began or os.clock() - began >= prompt.HoldDuration * HELD_SHARE then return end

	-- Walking off or a scene ends a hold too, and hides the prompt by the next frame.
	task.wait()
	if hides[prompt] == nil or not prompt.Enabled then return end
	WorldPrompt.Refuse(prompt, HOLD_WORDS[prompt.ActionText] or HOLD_WORD)
	local middle = WorldPrompt.MiddleOf(prompt, placements[prompt.Name])
	if middle then SoundsCore.PlayWorldNamed("Events", "HuntTooFar", middle) end
end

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
		-- Whoever made it: Roblox's own (X) is a button of the lobby's HUD and an ability of a match.
		if prompt.GamepadKeyCode ~= PAD_KEY then prompt.GamepadKeyCode = PAD_KEY end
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
		-- One destroyed while held never says its hold ended.
		heldAt[prompt] = nil
		local hide = hides[prompt]
		if hide == nil then return end
		hides[prompt] = nil
		if hide then hide() end
	end)
	ProximityPromptService.PromptButtonHoldBegan:Connect(function(prompt: ProximityPrompt)
		if hides[prompt] ~= nil and prompt.HoldDuration > 0 then heldAt[prompt] = os.clock() end
	end)
	ProximityPromptService.PromptButtonHoldEnded:Connect(letGo)
end

return Ignis.Register(PromptController)
