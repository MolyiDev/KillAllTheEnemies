--!nonstrict
-- The tutorial's prompt on a button where the HUD keeps it (the user's, 2026-12-18, after Ballarc's: each button taught
-- in its own place, never in a spot the player will never see it again): the screen dimmed round it (UI/Spotlight), the
-- key that presses it and what it does big beside it (the user's, 2026-12-21), squares from GOOBER's face to it. Always
-- the HUD's own card (the user's, 2026-12-20: the real one with all it has, never one drawn for the prompt), and nothing
-- is ever asked for but the real button. Nobody is left in it: louder after a while, then pressed for them (Step).
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Network = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Network)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local SoundsCore = require(ReplicatedStorage.GlobalShared.Core.SoundsCore)
local TimeCore = require(ReplicatedStorage.GlobalShared.Core.TimeCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)

local tutorialPrompt = {}

-- Real seconds a prompt is up before it is louder, and before it is pressed for them: the world crawls meanwhile, so a
-- player who never presses is not left in it, and GOOBER's line (3 s at most) is said and read before the first.
local LOUDER, PRESS_FOR = 3.5, 10
-- Over the HUD and a scene's letterbox (50), under the lines spoken (55) and HOLD TO SKIP (60).
local SPOTLIGHT_ORDER = 52
-- The ScreenGui each card is in (HudController's roots), by the card's own name.
local ROOTS = table.freeze({
	Weapon = "Hud",
	Health = "Hud",
	Ability1 = "HudAbilities",
	Ability2 = "HudAbilities",
	Ultimate = "HudUltimate",
	SkipWave = "HudLive",
	AutoSkip = "HudLive",
})

export type TSpec = {
	-- The HUD's card it is on (ROOTS), lit once it is drawn.
	Card: string,
	-- A scene has the HUD down: its abilities column is kept up through it (UiFade.SetKept) while the prompt is.
	IsKept: boolean?,
	-- The world crawls while it is up: the server is told so (TutorialCore.PROMPT_SLOW).
	IsSlow: boolean?,
	-- The action its press is (EKeybinds): the key drawn beside it.
	Action: string,
	Accent: Color3,
	-- What to do, beside it.
	Word: string,
	-- A press on the call itself (its key and words read as a button, on a touch screen above all): as the card's own.
	Press: () -> (),
}

export type TPrompt = {
	-- One frame of it up, none of them counted under Roblox's menu. Returns whether it is to be pressed for them now,
	-- once.
	Step: (dt: number) -> boolean,
	-- Where the squares run from (GOOBER's face while it speaks).
	SetLineFrom: (from: GuiObject?) -> (),
	-- The press went in and waits on the server's word: the key goes down.
	Press: () -> (),
	-- Taken: the light lets go, irising out on its own.
	Done: () -> (),
	-- Gone (once its light is out, if it was letting go), and a card kept up for it let go with the rest of the HUD.
	Destroy: () -> (),
}

-- The HUD's own card `name` once it is drawn: nil while its root or any frame over it is hidden.
function tutorialPrompt.HudCard(name: string): GuiObject?
	local gui = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	local root = if gui then gui:FindFirstChild(ROOTS[name]) else nil
	if not root or not root:IsA("ScreenGui") or not root.Enabled then return nil end
	-- The button itself: the ULT card's column is a screen-sized Frame of the same name over it, and lit, its hole was
	-- the whole screen (no prompt to be seen).
	local card: GuiObject? = nil
	for _, item in root:GetDescendants() do
		if item.Name == name and item:IsA("GuiButton") then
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

-- `spec`'s prompt, its card lit as soon as it is drawn.
function tutorialPrompt.Show(spec: TSpec): TPrompt
	local spotlight = Spotlight.New(SPOTLIGHT_ORDER)
	local up, toldAt = 0, 0
	local isGone, isTaken = false, false
	if spec.IsKept then UiFade.SetKept(true) end

	task.spawn(function()
		local card = tutorialPrompt.HudCard(spec.Card)
		while not card do
			task.wait()
			if isGone then return end
			card = tutorialPrompt.HudCard(spec.Card)
		end
		-- The world slows under it (the Cannon's scene slows it before its own prompt, and says so itself).
		if spec.IsSlow then SoundsCore.PlayFlatNamed("Station.Field", "TimeSlows") end
		spotlight.Focus(card, spec.Accent, {
			Word = spec.Word,
			Key = KeybindsController.Key(spec.Action, EKeybindsPlatform.PC),
			PadKey = KeybindsController.Key(spec.Action, EKeybindsPlatform.Gamepad),
			Press = spec.Press,
			-- The ULT card's charge bar stands beside it.
			Clear = if spec.Card == "Ultimate" then AbilityColumn.CHARGE_LEFT - AbilityColumn.RIGHT else 0,
		})
		-- Focus takes the last one's urgency off.
		spotlight.SetUrgent(up >= LOUDER)
	end)

	return {
		Step = function(dt: number): boolean
			local now = os.clock()
			if spec.IsSlow and now - toldAt >= TutorialCore.PROMPT_TOLD_EVERY then
				toldAt = now
				Network.Client.Cutscenes.TutorialBeat.Fire(TutorialCore.EBeats.PromptUp)
			end
			if TimeCore.IsPaused then return false end
			local before = up
			up += dt
			if before < LOUDER and up >= LOUDER then spotlight.SetUrgent(true) end
			local isForThem = before < PRESS_FOR and up >= PRESS_FOR
			if isForThem then Network.Client.Cutscenes.TutorialBeat.Fire(TutorialCore.EBeats.PressedFor) end
			return isForThem
		end,
		SetLineFrom = spotlight.SetLineFrom,
		Press = spotlight.Press,
		Done = function()
			-- Time is let go of here and by the server on what the press does, whichever is first.
			if toldAt > 0 then Network.Client.Cutscenes.TutorialBeat.Fire(TutorialCore.EBeats.PromptDown) end
			if not isTaken then
				isTaken = true
				SoundsCore.PlayFlatNamed("Station.Field", "PromptTaken")
			end
			spotlight.Clear()
		end,
		Destroy = function()
			if isGone then return end
			isGone = true
			spotlight.Destroy()
			if spec.IsKept then UiFade.SetKept(false) end
		end,
	}
end

return tutorialPrompt
