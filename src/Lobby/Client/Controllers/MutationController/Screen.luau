--!nonstrict
-- The Mutation Lab on his 1920 x 1080 (UIMatt.md, Monster Mutation): the lobby dimmed, his panel with the BREW |
-- POTIONS tabs and the ? (HowToBrew), the brews left, the page on show (Mutate, Potions) and EXIT. The HUD's pills stay
-- up over it. Pieces arrive staged by what the screen is for: the panel and its page, the tabs; EXIT with the panel.
--
-- The panel is raised to just under the top bar, its bottom staying put: everything on it, and what flies and shows
-- over it, is laid in his rects in a layer raised with its top (`lift`); the pages keep their bottom rows in place and
-- grow into the room themselves (Mutate, Potions).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local ExitButton = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ExitButton)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local HowTo = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.HowTo)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local ScreenMotion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.ScreenMotion)
local TabBar = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TabBar)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Brew = require(script.Parent.Brew)
local Flight = require(script.Parent.Flight)
local HowToBrew = require(script.Parent.HowToBrew)
local Mutate = require(script.Parent.Mutate)
local Parts = require(script.Parent.Parts)
local Picks = require(script.Parent.Picks)
local Potions = require(script.Parent.Potions)
local formatCountdown = require(ReplicatedStorage.GlobalShared.Utils.Functions.formatCountdown)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Label = Parts.Label

-- His drawn rects in px at 1080, from the screen's top left. The header (tabs, words, rule) is every tab bar's (TabBar),
-- laid from the panel's corner.
local Layout = table.freeze({
	DESIGN = Vector2.new(1920, 1080),
	-- A tab's glyph from its middle (the glyph, its gap and the word centred in the tab), where flights land.
	TAB_GLYPH_FROM_MIDDLE = { -54, -59 },
	TOAST_Y = 146,
	TOAST_TEXT = 22,
	-- The shards a dissolve gave back, rising over the BREW tab.
	GAINED_TEXT = 24,
	GAINED_RISE = 34,
})

local Shared = ScreenMotion.Timing
local Timing = table.freeze({
	DIM = Shared.DIM,
	-- The page going fades this fast; the page coming deals in on its own (Parts.Dealt).
	PAGE_PERIOD = 0.12,
	-- A refusal's line over the panel, and how long it stays.
	TOAST = 2.4,
	-- The ? growing into its place as GOOBER goes into it.
	HELP = 0.36,
	-- A Legendary's or Mythic's landing lights the whole view in its colour.
	SCREEN_FLASH = 0.6,
	-- How long the shards given back stay over the BREW tab.
	GAINED = 1.6,
})

-- The lab's two tabs, laid out by TabBar and found again by TabTop.
local TABS = table.freeze({
	table.freeze({ Word = "BREW", Glyph = EIcons.Flask }),
	table.freeze({ Word = "POTIONS", Glyph = EIcons.PotionBottle }),
})

local Screen = {}

Screen.DESIGN = Layout.DESIGN
-- How far a pad has the tabs shifted now: 0 off one.
Screen.PadShift = function(): number
	return 0
end

local tabMetrics: TabBar.TMetrics? = nil

-- Tab `index`'s middle top in the lab's raised layer (the pad's shift left out), for what rises over it.
function Screen.TabTop(index: number): Vector2
	local bar = TabBar.Layout
	-- Measured once: a flight asks every frame.
	tabMetrics = tabMetrics or TabBar.Metrics(TABS)
	local metrics = tabMetrics :: TabBar.TMetrics
	return Parts.PANEL.Min + Vector2.new(bar.TAB_X + metrics.Step * (index - 1) + metrics.Size.X / 2, bar.TAB_Y)
end

-- Where a flight into tab `index` lands: its glyph, in the lab's raised layer.
function Screen.TabGlyphAt(index: number): Vector2
	return Screen.TabTop(index) + Vector2.new(Layout.TAB_GLYPH_FROM_MIDDLE[index], TabBar.Layout.TAB_SIZE.Y / 2)
end

-- The middle of the ? after the last tab, in the lab's raised layer. On a pad it stands past RB's picture, `shift` (the
-- tabs') again.
function Screen.HelpAt(shift: number): Vector2
	local size = (tabMetrics or TabBar.Metrics(TABS)).Size
	return Screen.TabTop(#TABS)
		+ Vector2.new(
			size.X / 2 + TabBar.Layout.TAB_SPACE + HowTo.BUTTON.X / 2 + 2 * shift,
			TabBar.Layout.TAB_SIZE.Y / 2
		)
end

-- The brews left today, or how long until there are more: the header's words (TabBar's Info), the same on both tabs.
local function brewsWords(state: Types.TLabState): string
	local left = state.BrewsLeft()
	if left > 0 then
		return if left == 1 then Translate.T("1 BREW LEFT") else Translate.F("{left} BREWS LEFT", { left = left })
	end
	return Translate.F("NEW BREWS IN {time}", { time = formatCountdown(state.BrewsBackAt() - state.Clock()) })
end

-- The shards a dissolve gave back, rising over the BREW tab as the last of them lands, then fading.
local function gained(state: Types.TLabState, shift: () -> number): Frame
	local t = derive(function(): number
		return Progress(state.Now(), state.GainedAt(), Timing.GAINED)
	end)
	local faded = derive(function(): number
		return Progress(t(), 0.7, 0.3)
	end)
	local at = Screen.TabTop(1) - Vector2.new(0, 6)

	return create("Frame")({
		Name = "Gained",
		AnchorPoint = Vector2.new(0.5, 1),
		Position = function()
			return UDim2.fromOffset(
				at.X + math.round(shift()),
				at.Y - math.round(Layout.GAINED_RISE * Motion.Decelerate(t()))
			)
		end,
		Size = UDim2.fromOffset(300, Layout.GAINED_TEXT),
		BackgroundTransparency = 1,
		ZIndex = 21,
		Visible = function()
			local now = t()
			return now > 0 and now < 1
		end,
		create("UIScale")({
			Scale = function()
				return 1 + 0.4 * (1 - Motion.Decelerate(math.clamp(t() * 5, 0, 1)))
			end,
		}),
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, 6),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		Lettered.Picture({
			LayoutOrder = 1,
			Picture = EIcons.Shard,
			Longest = Layout.GAINED_TEXT + 4,
			LetterSize = Layout.GAINED_TEXT,
			Color = Palette.Gold,
			IsLeaning = true,
			ImageTransparency = faded,
		}),
		-- No landing of its own: the pop above carries it with its shard.
		Lettered.Words({
			LayoutOrder = 2,
			Size = Layout.GAINED_TEXT,
			Color = Palette.Gold,
			IsLeaning = true,
			TextTransparency = faded,
			Text = state.Gained,
		}),
	})
end

-- A Legendary or a Mythic landing lights the whole view in its colour, once.
local function screenFlash(state: Types.TLabState): Frame
	local flash = derive(function(): number
		local times = Brew.Times(state)
		local shown = state.Shown()
		if not times or not shown or shown.Rarity < ERarities.Legendary then return 1 end
		local t = Progress(state.Now(), times.LandAt, Timing.SCREEN_FLASH)
		if t <= 0 or t >= 1 then return 1 end
		return 0.55 + 0.45 * Motion.Out(t)
	end)

	return create("Frame")({
		Name = "ScreenFlash",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = UDim2.fromScale(0.5, 0.5),
		Size = UDim2.fromScale(4, 4),
		BorderSizePixel = 0,
		BackgroundColor3 = function()
			local shown = state.Shown()
			return if shown then Parts.Rarity(shown.Rarity).Accent else Palette.White
		end,
		BackgroundTransparency = flash,
		Visible = function()
			return flash() < 1
		end,
		ZIndex = 1,
	})
end

local function toast(state: Types.TLabState): TextLabel
	local shown = derive(function(): number
		local since = state.Now() - state.RefusedAt()
		if since < 0 or since > Timing.TOAST then return 0 end
		return math.min(since / 0.12, 1, (Timing.TOAST - since) / 0.3)
	end)

	return Label({
		Name = "Toast",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			return UDim2.fromOffset(Layout.DESIGN.X / 2, Layout.TOAST_Y - math.round(8 * (1 - shown())))
		end,
		Size = UDim2.fromOffset(900, Layout.TOAST_TEXT),
		TextSize = Layout.TOAST_TEXT,
		TextXAlignment = Enum.TextXAlignment.Center,
		TextColor3 = Palette.Pink,
		TextTransparency = function()
			return 1 - shown()
		end,
		-- Translated where the refusal is made.
		AutoLocalize = false,
		Text = state.RefusedText,
		Visible = function()
			return shown() > 0
		end,
		ZIndex = 8,
	})
end

-- One page, faded through a group only while it fades, and out of the hit test while it is gone.
local function page(
	state: Types.TLabState,
	index: number,
	panelShown: () -> number,
	content: (shown: () -> number) -> { Instance }
)
	local onShow = Hand.Spring(function(): number
		return if state.Tab() == index then 1 else 0
	end, Timing.PAGE_PERIOD)
	local shown = derive(function(): number
		return math.clamp(onShow(), 0, 1) * panelShown()
	end)

	return create("Frame")({
		Name = if index == 1 then "MutatePage" else "PotionsPage",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 3,
		Visible = function()
			return shown() > 0.01
		end,
		Components.FadeGroup("Page", shown, { Size = UDim2.fromScale(1, 1), ZIndex = 1 }, content(shown)),
	})
end

function Screen.Build(state: Types.TLabState, actions: Types.TLabActions): { any }
	local elapsed = Parts.Elapsed(state)
	local dimFaded = Parts.Faded(state, elapsed, 0)
	local panelDrop = derive(function(): number
		return ScreenMotion.Drop(state.IsOpen(), elapsed())
	end)
	local panelShown = derive(function(): number
		return ScreenMotion.Shown(state.IsOpen(), elapsed())
	end)
	local landed = derive(function(): number
		return ScreenMotion.Landed(state.IsOpen(), elapsed())
	end)
	-- On a pad the tabs stand right of LB's picture, inside the panel.
	local shift = Components.PadTabShift()
	Screen.PadShift = shift
	local panel = Parts.PANEL
	local tabBar = TabBar.Build({
		Tabs = TABS,
		Picked = state.Tab,
		PickedAt = state.TabAt,
		Pick = actions.PickTab,
		IsOpen = state.IsOpen,
		OpenedAt = state.ToggledAt,
		Now = state.Now,
		Elapsed = elapsed,
		-- The panel's corner in the lab's raised layer, where his rects are laid.
		Origin = function(): Vector2
			return panel.Min
		end,
		Width = panel.Width,
		Info = function(): string
			return brewsWords(state)
		end,
		HasRule = true,
		Shift = shift,
		-- A brew that could go, which the LAB card calls for; potions brewed and not looked at.
		IsWaiting = function(index: number): boolean
			return if index == 1 then Parts.CanBrew(state) else state.Unseen() > 0
		end,
		IsLive = Parts.Uncovered(state),
		LandedAt = function(index: number): number
			return state.LandedAt()[index] or -math.huge
		end,
	})

	return {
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
		screenFlash(state),
		create("Frame")({
			Name = "Lab",
			Position = function()
				local jolt = state.Jolt()
				return UDim2.fromOffset(jolt.X, math.round(panelDrop()) - Parts.Lift() + jolt.Y)
			end,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 2,
			Components.FadeGroup("Panel", panelShown, { Size = UDim2.fromScale(1, 1) }, {
				Components.Panel({ Brackets = true, Tall = true }, {
					Name = "Panel",
					Position = UDim2.fromOffset(panel.Min.X, panel.Min.Y),
					Size = function()
						return UDim2.fromOffset(panel.Width, panel.Height + Parts.Lift())
					end,
					ZIndex = 1,
					Components.Sheen(landed, 3, panel.Width / panel.Height),
				}),
				-- Everything on the panel leaves with it (UI.md, "A screen's life").
				page(state, 1, function()
					return 1
				end, function()
					return Mutate.Build(state, actions)
				end),
				page(state, 2, function()
					return 1
				end, function()
					return {
						Kept.Soon(function(): { any }
							return Potions.Build(state, actions, panelShown)
						end, function(): boolean
							return state.Tab() == 2
						end),
					}
				end),
				-- Over the pages.
				create("Frame")({
					Name = "Header",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 4,
					tabBar,
					HowTo.Button(function()
						actions.SetHowTo(true)
					end, function(): number
						return Motion.OutBack(Progress(state.Now(), state.HelpAt(), Timing.HELP))
					end, function(): Vector2
						return Screen.HelpAt(shift())
					end),
				}),
			}),
		}),
		-- In the panel's raised layer, over EXIT as they always stood.
		create("Frame")({
			Name = "Over",
			Position = function()
				return UDim2.fromOffset(0, -Parts.Lift())
			end,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 8,
			Picks.Build(state),
			Flight.Build(state),
			gained(state, shift),
			toast(state),
		}),
		ExitButton.Build(
			derive(function(): number
				-- Away while GOOBER teaches, whose seat is in its place.
				return math.max(ScreenMotion.Gone(state.IsOpen(), elapsed()), state.ExitAway())
			end),
			actions.Close,
			{ Interactable = Parts.Uncovered(state) }
		),
		Kept.Show(
			derive(function(): boolean
				return state.IsHowToOpen() or state.Now() - state.HowToAt() < HowTo.CLOSE_SECONDS
			end),
			function(): { any }
				return {
					HowToBrew.Build(state, function()
						actions.SetHowTo(false)
					end),
				}
			end
		),
	}
end

return Screen
