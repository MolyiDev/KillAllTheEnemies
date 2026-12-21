--!nonstrict
-- The tutorial's prompt on a button where the HUD keeps it (the user's, 2026-12-18, after Ballarc's: each button taught
-- in its own place, never in a spot the player will never see it again): the screen dimmed round it (UI/Spotlight),
-- what to do written under it, squares from GOOBER's face to it. Always the HUD's own button (the user's, 2026-12-20:
-- the real card with all it has, never one drawn for the prompt): under a scene that has the HUD down, the abilities
-- column's card is kept up through it (UiFade.SetKept) while the prompt is. Its fallback ladder is its caller's (louder
-- at 4 s, any shoulder or trigger at 8 s, pressed for them at 12 s): `SetLevel` 2 grows the ring and the word, 3 adds
-- the pad's shoulders to the word.
local Players = game:GetService("Players")
local StarterPlayer = game:GetService("StarterPlayer")
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)

local tutorialPrompt = {}

export type TSpec = {
	-- The HUD's own button; or, with none, the abilities column's card in `Slot` (1, 2; 3 the ULT card), kept up
	-- through a scene, lit once it is drawn.
	Target: GuiObject?,
	Slot: number?,
	-- Read no more: the HUD's card shows its own picture, key and name. Kept so callers that still pass them run.
	Picture: string?,
	Action: string?,
	Name: string?,
	Accent: Color3,
	-- What to do, under it.
	Word: string,
}

export type TPrompt = {
	SetLevel: (level: number) -> (),
	-- Where the squares run from (GOOBER's face while it speaks).
	SetLineFrom: (from: GuiObject?) -> (),
	-- Taken: the light lets go, irising out on its own.
	Done: () -> (),
	-- Gone (once its light is out, if it was letting go), and a card kept up for it let go with the rest of the HUD.
	Destroy: () -> (),
}

-- Over the HUD and a scene's letterbox (50), under the lines spoken (55) and HOLD TO SKIP (60).
local SPOTLIGHT_ORDER = 52

-- The ScreenGui and the button each slot's card is (HudController's roots, AbilityColumn's cards).
local CARDS = table.freeze({
	{ Root = "HudAbilities", Name = "Ability1" },
	{ Root = "HudAbilities", Name = "Ability2" },
	{ Root = "HudUltimate", Name = "Ultimate" },
})

-- The HUD's own card in the abilities column's `slot` (1, 2; 3 the ULT card), once it is drawn: nil while its root or
-- any frame over it is hidden.
function tutorialPrompt.HudCard(slot: number): GuiObject?
	local spot = CARDS[slot]
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local root = if spot and gui then gui:FindFirstChild(spot.Root) else nil
	if not root or not root:IsA("ScreenGui") or not root.Enabled then return nil end
	-- The button itself: the ULT card's column is a screen-sized Frame of the same name over it, and lit, its hole was
	-- the whole screen (no prompt to be seen).
	local card: GuiObject? = nil
	for _, item in root:GetDescendants() do
		if item:IsA("GuiButton") and item.Name == spot.Name then
			card = item
			break
		end
	end
	if not card or card.AbsoluteSize.X <= 0 then return nil end
	local node: Instance? = card
	while node and node:IsA("GuiObject") do
		if not node.Visible then return nil end
		node = node.Parent
	end

	return card
end

-- `spec`'s prompt, lit at once (a card kept up for it, as soon as it is drawn).
function tutorialPrompt.Show(spec: TSpec): TPrompt
	local spotlight = Spotlight.New(SPOTLIGHT_ORDER)
	local target = spec.Target
	local isKeeping = target == nil
	local level = 1
	local isGone = false

	local function focus()
		local words = if level >= 3
			then Translate.F("{word}  OR ANY SHOULDER BUTTON", { word = Translate.T(spec.Word) })
			else spec.Word
		-- Spotlight letters its word, which translates itself.
		spotlight.Focus(target :: GuiObject, spec.Accent, words)
		spotlight.SetUrgent(level >= 2)
	end

	if target then
		focus()
	else
		-- The scene has the HUD down: its column stays up through it, and is lit once it has come in.
		UiFade.SetKept(true)
		task.spawn(function()
			while not isGone and not target do
				target = tutorialPrompt.HudCard(spec.Slot or 1)
				if not target then task.wait() end
			end
			if target then focus() end
		end)
	end

	return {
		SetLevel = function(next: number)
			if next == level then return end
			local isWordy = (next >= 3) ~= (level >= 3)
			level = next
			if not target then return end
			if isWordy then
				focus()
			else
				spotlight.SetUrgent(level >= 2)
			end
		end,
		SetLineFrom = function(from: GuiObject?)
			spotlight.SetLineFrom(from)
		end,
		Done = function()
			spotlight.Clear()
		end,
		Destroy = function()
			if isGone then return end
			isGone = true
			spotlight.Destroy()
			if isKeeping then UiFade.SetKept(false) end
		end,
	}
end

return tutorialPrompt
