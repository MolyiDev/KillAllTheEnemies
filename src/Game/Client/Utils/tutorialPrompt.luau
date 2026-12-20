--!nonstrict
-- The tutorial's prompt on a button where the HUD keeps it (the user's, 2026-12-18, after Ballarc's: each button taught
-- in its own place, never in a spot the player will never see it again): the screen dimmed round it (UI/Spotlight),
-- what to do written under it, squares from ECHO's face to it. A button the HUD is not drawing now (in a scene: the
-- Decoy in the dark pod) is drawn for it at the HUD's own place and scale, so the real one stands there once the HUD is
-- back. Its fallback ladder is its caller's (louder at 4 s, any shoulder or trigger at 8 s, pressed for them at 12 s):
-- `SetLevel` 2 grows the ring and the word, 3 adds the pad's shoulders to the word.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityColumn = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityColumn)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Spotlight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Spotlight)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local KeybindsController = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Controllers.KeybindsController)
local EKeybindsPlatform = require(ReplicatedStorage.Types.Enums.EKeybindsPlatform)

local create = vide.create
local source = vide.source
local Palette = Theme.Palette
local Card = AbilityColumn.Card

local tutorialPrompt = {}

export type TSpec = {
	-- The HUD's own button; or, with none, the abilities column's slot (1, 2; 3 the ULT card) drawn for it.
	Target: GuiObject?,
	Slot: number?,
	-- What a drawn card shows: an EIcons name, the action whose key presses it, its name; its accent.
	Picture: string?,
	Action: string?,
	Name: string?,
	Accent: Color3,
	-- What to do, under it.
	Word: string,
}

export type TPrompt = {
	SetLevel: (level: number) -> (),
	-- Where the squares run from (ECHO's face while it speaks).
	SetLineFrom: (from: GuiObject?) -> (),
	-- Taken: the light lets go.
	Done: () -> (),
	Destroy: () -> (),
}

-- Over the HUD and a scene's letterbox (50), under the lines spoken (55) and HOLD TO SKIP (60); a card drawn for a
-- button goes under the dim, in its hole.
local SPOTLIGHT_ORDER = 52
local CARD_ORDER = 51

-- The abilities column's card `slot`, drawn as the HUD draws it, in a root as the HUD's: the device's safe area, a
-- 1080-tall design scaled as Theme.HudScale scales it. Hands back the card and what takes it down.
local function drawnCard(spec: TSpec): (GuiObject, () -> ())
	local slot = spec.Slot or 1
	local card: GuiObject
	local unmount = vide.root(function()
		local scale = source(Theme.HudScale(Workspace.CurrentCamera.ViewportSize.Y))
		local key = KeybindsController.Key(spec.Action or "", EKeybindsPlatform.PC)
		local padKey = KeybindsController.Key(spec.Action or "", EKeybindsPlatform.Gamepad)
		card = create("Frame")({
			Name = "Slot",
			Position = UDim2.new(1, -AbilityColumn.RIGHT, 0, Card.TOP + Card.STEP * (slot - 1)),
			Size = UDim2.fromOffset(Card.SIZE, Card.SIZE),
			BackgroundTransparency = 1,
			Components.Card({ Accent = spec.Accent, Band = Card.BAND }, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Components.Picture(spec.Picture or "", {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Card.SIZE / 2, (Card.PLATE_TOP + 6) / 2),
					Size = UDim2.fromOffset(math.round(Card.SIZE * 0.66), math.round(Card.SIZE * 0.66)),
					ZIndex = 5,
				}),
				create("TextLabel")({
					Name = "Name",
					Position = UDim2.fromOffset(Card.NAME.X, Card.NAME.Y),
					Size = UDim2.fromOffset(Card.SIZE - Card.NAME.X * 2, Card.NAME_TEXT),
					BackgroundTransparency = 1,
					FontFace = Theme.Font.Display,
					TextSize = Card.NAME_TEXT,
					TextColor3 = Palette.White,
					TextXAlignment = Enum.TextXAlignment.Left,
					-- A source word (Translate.Mark), translated here.
					AutoLocalize = false,
					Text = function()
						return Translate.T(spec.Name or "")
					end,
					ZIndex = 6,
				}),
				Components.KeyBadge(key, Card.KEY_SIZE, {
					Position = UDim2.fromOffset(Card.KEY.X, Card.KEY.Y),
					ZIndex = 8,
				}, padKey),
			}),
		})
		local gui = create("ScreenGui")({
			Name = "TutorialPromptCard",
			ResetOnSpawn = false,
			DisplayOrder = CARD_ORDER,
			IgnoreGuiInset = true,
			ScreenInsets = Enum.ScreenInsets.DeviceSafeInsets,
			ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
			create("Frame")({
				Name = "Root",
				BackgroundTransparency = 1,
				Size = function()
					return UDim2.fromScale(1 / scale(), 1 / scale())
				end,
				create("UIScale")({ Scale = scale }),
				card,
			}),
		})
		gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
		vide.cleanup(function()
			task.defer(gui.Destroy, gui)
		end)
	end)

	return card, unmount
end

-- `spec`'s prompt, lit at once.
function tutorialPrompt.Show(spec: TSpec): TPrompt
	local target = spec.Target
	local unmount: (() -> ())? = nil
	if not target then
		target, unmount = drawnCard(spec)
	end
	local spotlight = Spotlight.New(SPOTLIGHT_ORDER)
	-- Spotlight letters its word, which translates itself.
	spotlight.Focus(target :: GuiObject, spec.Accent, spec.Word)
	local isGone = false

	return {
		SetLevel = function(level: number)
			spotlight.SetUrgent(level >= 2)
			if level < 3 then return end
			local words = Translate.F("{word}  OR ANY SHOULDER BUTTON", { word = Translate.T(spec.Word) })
			spotlight.Focus(target :: GuiObject, spec.Accent, words)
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
			if unmount then unmount() end
		end,
	}
end

return tutorialPrompt
