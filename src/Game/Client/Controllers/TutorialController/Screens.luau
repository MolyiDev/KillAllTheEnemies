--!nonstrict
-- The tutorial's two pieces of screen (PlanTutorial.md sections 3 and 4): the goal, one line under the top bar that
-- changes as the story does (FIND BRAVO, HOLD ON, TAKE THE CRYSTAL, GET TO THE POD), slammed in on each change; and the
-- results over the escape's black, framed as what the trip won (Bravo found, four names alive, the crystal sample; no
-- Gems: the tutorial pays nothing to keep), then what comes next (RESCUE BRAVO 0 / 4). A plain module: TutorialController
-- shows them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local extractedPanel = require(script.Parent.Parent.Parent.Utils.extractedPanel)
local DataCore = require(ReplicatedStorage.GlobalShared.Core.DataCore)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)

local create = vide.create
local source = vide.source
local spring = vide.spring
local Palette = Theme.Palette

local Screens = {}

local Look = table.freeze({
	GOAL_TOP = 0.13,
	GOAL_WORD = 34,
	GOAL_TAG = 20,
	GOAL_NOTE = 24,
	-- How long the goal's words take to land and cool (Lettered's slam).
	GOAL_SLAM = 0.4,
	-- The results' ScreenGui, over the escape's black.
	RESULTS_ORDER = 70,
})

local function design(): number
	return Workspace.CurrentCamera.ViewportSize.Y / 1080
end

local function screenGui(name: string, order: number, content: { any }): ScreenGui
	local gui = create("ScreenGui")({
		Name = name,
		ResetOnSpawn = false,
		DisplayOrder = order,
		IgnoreGuiInset = true,
		ScreenInsets = Enum.ScreenInsets.None,
		ZIndexBehavior = Enum.ZIndexBehavior.Sibling,
		content,
	})
	gui.Parent = Players.LocalPlayer:FindFirstChildOfClass("PlayerGui")
	return gui
end

export type TGoal = {
	Set: (words: string?) -> (),
	-- A quiet line under the words (a countdown: written each second with no slam or sound), nil for none.
	Note: (words: string?) -> (),
	Destroy: () -> (),
}

-- The goal's line: `Set` changes it (lettered, slammed in), nil takes it away.
function Screens.Goal(): TGoal
	local words, slam, slamAt, stir, note
	local gui: ScreenGui
	local unmount = vide.root(function()
		words = source("")
		note = source("")
		slam = source(0)
		local scale = spring(slam, 0.18, 0.5)
		local now = source(UiClock.Now())
		stir = UiClock.Motion(now)
		slamAt = source(-math.huge)
		gui = screenGui("TutorialGoal", 12, {
			-- Away with the HUD under a scene (UiFade).
			UiFade.Group({
				create("Frame")({
					Name = "Goal",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, Look.GOAL_TOP),
					Size = UDim2.fromOffset(520, 64),
					BackgroundTransparency = 1,
					Visible = function()
						return words() ~= ""
					end,
					create("UIScale")({ Scale = design }),
					Lettered.Tracked({
						Text = "GOAL",
						Size = Look.GOAL_TAG,
						Tracking = 3,
						Color = Palette.Gold,
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0),
						create("UIScale")({
							Scale = function()
								return 1 + scale() * 0.25
							end,
						}),
						ZIndex = 4,
					}),
					-- The words slam in on their own (Lettered), in the goal's gold.
					Lettered.Words({
						Name = "Words",
						Text = words,
						Size = Look.GOAL_WORD,
						Color = Palette.Gold,
						Clock = now,
						SlamAt = slamAt,
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.fromScale(0.5, 1),
					}),
					create("TextLabel")({
						Name = "Note",
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.new(0.5, 0, 1, 8),
						Size = UDim2.fromOffset(520, Look.GOAL_NOTE),
						BackgroundTransparency = 1,
						FontFace = Theme.Font.Display,
						TextSize = Look.GOAL_NOTE,
						TextColor3 = Palette.White,
						-- Rewritten every second.
						AutoLocalize = false,
						Text = note,
						Visible = function()
							return note() ~= ""
						end,
						create("UIStroke")({ Thickness = 2, Color = Color3.new(0, 0, 0), Transparency = 0.25 }),
					}),
				}),
			}),
		})
	end)
	return {
		Set = function(text: string?)
			if (text or "") == words() then return end
			words(text or "")
			if not text then return end
			local at = UiClock.Now()
			slamAt(at)
			stir(at + Look.GOAL_SLAM)
			slam(1)
			uiSounds.Play("Stamp")
			task.delay(0.12, function()
				slam(0)
			end)
		end,
		Note = function(text: string?)
			if (text or "") ~= note() then note(text or "") end
		end,
		Destroy = function()
			gui:Destroy()
			unmount()
		end,
	}
end

-- The results over the escape's black (Utils/extractedPanel, the run's EXTRACTED panel's look), up until the escape
-- ends and the squad goes to the lobby.
function Screens.Results(): () -> ()
	return extractedPanel.Tutorial(
		TutorialCore.BRAVO,
		DataCore.Missions.ById[TutorialCore.NEXT_MISSION],
		Look.RESULTS_ORDER,
		TutorialCore.ESCAPE_SECONDS - TutorialCore.ESCAPE_RESULTS_AT
	)
end

return Screens
