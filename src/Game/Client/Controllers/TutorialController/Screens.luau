--!nonstrict
-- The tutorial's two pieces of screen (PlanTutorial.md sections 3 and 4): the goal, one line under the top bar that
-- changes as the story does (FIND BRAVO, HOLD ON, TAKE THE CRYSTAL, GET TO THE POD), slammed in on each change; and the
-- results over the escape's black, framed as what the trip won, row by row (Bravo found, four names alive, the crystal
-- sample, the Gems), then what comes next (RESCUE BRAVO 0 / 4). A plain module: TutorialController shows them.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local Workspace = game:GetService("Workspace")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local UiFade = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiFade)
local uiSounds = require(Players.LocalPlayer.PlayerScripts.GlobalClient.Utils.uiSounds)
local TutorialCore = require(ReplicatedStorage.Shared.Core.TutorialCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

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
	-- The results: each row this long after the last, from the card's opening.
	ROW_EVERY = 0.55,
	ROW_WORD = 40,
	NAME_WORD = 26,
	TITLE_WORD = 64,
	GEMS_WORD = 44,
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
					Components.Tracked("GOAL", Look.GOAL_TAG, 3, Theme.Font.Display, {
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0),
						Color = Palette.Gold,
						create("UIScale")({
							Scale = function()
								return 1 + scale() * 0.25
							end,
						}),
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

-- The results over black: shown row by row from now, `gems` the Gems the trip paid.
function Screens.Results(gems: number): () -> ()
	local gui: ScreenGui
	local unmount = vide.root(function()
		local openedAt = UiClock.Now()
		local now = source(openedAt)
		local stir = UiClock.Motion(now)
		stir(openedAt + 8)
		local rows = 0
		local function row(index: number): () -> number
			-- 0 before its turn, easing to 1 as it lands.
			return function(): number
				local t = (now() - openedAt - index * Look.ROW_EVERY) / 0.22
				return math.clamp(t, 0, 1)
			end
		end
		local function rowFrame(index: number, height: number, content: { any }): Frame
			rows = math.max(rows, index)
			local shown = row(index)
			return create("Frame")({
				Name = `Row{index}`,
				LayoutOrder = index,
				Size = UDim2.new(1, 0, 0, height),
				BackgroundTransparency = 1,
				create("UIScale")({
					Scale = function()
						local u = shown()
						return if u <= 0 then 0.01 else 1 + (1 - u) * 0.6
					end,
				}),
				create("CanvasGroup")({
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					GroupTransparency = function()
						return 1 - shown()
					end,
					content,
				}),
			})
		end
		local function word(text: string, size: number, color: Color3): TextLabel
			return create("TextLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = Theme.Font.Display,
				TextSize = size,
				TextColor3 = color,
				Text = text,
				Components.Ink(3),
			})
		end
		local names = {}
		for i, name in TutorialCore.BRAVO do
			names[i] = create("Frame")({
				LayoutOrder = i,
				Size = UDim2.fromOffset(200, 64),
				BackgroundTransparency = 1,
				create("TextLabel")({
					Size = UDim2.fromScale(1, 0.6),
					BackgroundTransparency = 1,
					FontFace = Theme.Font.Display,
					TextSize = Look.NAME_WORD,
					TextColor3 = Palette.White,
					Text = name,
					Components.Ink(2),
				}),
				Components.Tracked("ALIVE", 18, 2, Theme.Font.Display, {
					AnchorPoint = Vector2.new(0.5, 1),
					Position = UDim2.fromScale(0.5, 1),
					Color = Palette.Green,
				}),
			})
		end
		gui = screenGui("TutorialResults", 70, {
			create("Frame")({
				Name = "Results",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromOffset(900, 620),
				BackgroundTransparency = 1,
				create("UIScale")({ Scale = design }),
				create("UIListLayout")({
					SortOrder = Enum.SortOrder.LayoutOrder,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					Padding = UDim.new(0, 14),
				}),
				rowFrame(0, 80, { word("BRAVO FOUND", Look.TITLE_WORD, Palette.Gold) }),
				rowFrame(1, 64, {
					create("Frame")({
						Size = UDim2.fromScale(1, 1),
						BackgroundTransparency = 1,
						create("UIListLayout")({
							FillDirection = Enum.FillDirection.Horizontal,
							HorizontalAlignment = Enum.HorizontalAlignment.Center,
							SortOrder = Enum.SortOrder.LayoutOrder,
							Padding = UDim.new(0, 12),
						}),
						names,
					}),
				}),
				rowFrame(2, 64, {
					Components.Picture(EIcons.MeteorCrystal, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(0.5, -170, 0.5, 0),
						Size = UDim2.fromOffset(56, 56),
						ImageColor3 = TutorialCore.GREEN,
					}),
					word("CRYSTAL SAMPLE", Look.ROW_WORD, TutorialCore.GREEN),
				}),
				rowFrame(3, 64, {
					Components.Picture(EIcons.Gem, {
						AnchorPoint = Vector2.new(1, 0.5),
						Position = UDim2.new(0.5, -70, 0.5, 0),
						Size = UDim2.fromOffset(52, 52),
					}),
					word(`+{gems}`, Look.GEMS_WORD, Palette.White),
				}),
				rowFrame(5, 70, {
					Components.Tracked("NEXT", 18, 3, Theme.Font.Display, {
						AnchorPoint = Vector2.new(0.5, 0),
						Position = UDim2.fromScale(0.5, 0),
						Color = Palette.Grey,
					}),
					create("TextLabel")({
						AnchorPoint = Vector2.new(0.5, 1),
						Position = UDim2.fromScale(0.5, 1),
						Size = UDim2.fromScale(1, 0.7),
						BackgroundTransparency = 1,
						FontFace = Theme.Font.Display,
						TextSize = Look.ROW_WORD,
						TextColor3 = Color3.fromRGB(89, 191, 255),
						Text = "RESCUE BRAVO  0 / 4",
						Components.Ink(3),
					}),
				}),
			}),
		})
		-- Each row's stamp as it lands, the Gems' burst on theirs.
		uiSounds.Play("OpenResults")
		for _, index in { 0, 1, 2, 3, rows } do
			task.delay(index * Look.ROW_EVERY + 0.12, function()
				if not gui.Parent then return end
				uiSounds.Play(if index == 3 then "GemBurst" else "Stamp")
			end)
		end
	end)
	return function()
		gui:Destroy()
		unmount()
	end
end

return Screens
