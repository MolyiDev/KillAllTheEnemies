-- The treasure hunt's panel (TreasureHuntController.Bar, fed by HudController's updateHunt): the hunt has no bar of its
-- own (the user, 2026-12-10: "no need to have a healthbar on this one, just a custom announcement with the piles of dirt
-- that are left and the timer"), so its banner stays up for the whole hunt in the banners' place under the wave plate.
-- It lands as a banner does, and holds a chest for each one buried (lit as it is dug out), the dirt piles still to dig
-- and the time left; at the end it stamps how it went and leaves, the closing banner landing where it stood. Built
-- from the banner's panel, fonts and motion (Announce).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- In px at 1080: how far under the strip it stands (Announce's), its size, and its pieces from its left edge.
local Layout = table.freeze({
	GAP = 24,
	BRACKETS = 6,
	WIDTH = 620,
	HEIGHT = 96,
	-- Room round it inside the group that fades it, for its glow and brackets (a CanvasGroup clips).
	MARGIN = 64,
	GLYPH = Vector2.new(50, 48),
	PICTURE_SIZE = 62,
	TEXT_LEFT = 96,
	NAME_TOP = 13,
	NAME_SIZE = 20,
	-- A chest each: this big, this far apart, from TEXT_LEFT; the row's middle this far down.
	CHEST = 36,
	CHEST_STEP = 42,
	CHESTS_MIDDLE = 62,
	-- The word that takes the chests' place at the end.
	WORD_SIZE = 32,
	-- Two columns at the right end, each behind a divider: the piles and the time.
	COLUMN = 132,
	COUNT_TOP = 12,
	COUNT_SIZE = 38,
	COUNT_ICON = 34,
	LABEL_TOP = 58,
	LABEL_SIZE = 18,
})

local Timing = table.freeze({
	-- Its landing, as a banner's (Announce): a little large and settling, born white, one ring, the glyph punched in,
	-- a light across it once settled.
	IN = 0.22,
	IN_SCALE = 1.2,
	FLASH = 0.32,
	RING = 0.5,
	RING_GROWTH = 44,
	GLYPH = 0.38,
	GLYPH_SCALE = 1.7,
	SHEEN_DELAY = 0.3,
	SHEEN = 0.7,
	-- A chest found: its own picture punched in from this big and lit, a ring thrown off it, the panel's face
	-- flashing gold and the glyph punched again.
	FOUND = 0.45,
	FOUND_SCALE = 2,
	FOUND_RING = 0.55,
	FOUND_RING_GROWTH = 26,
	FOUND_FLASH = 0.4,
	-- A pile dug out: its count punched and struck white.
	DUG = 0.3,
	DUG_SCALE = 0.32,
	-- The time's last seconds turn red and tick with a punch each.
	HURRY_SECONDS = 10,
	TICK = 0.3,
	TICK_SCALE = 0.22,
	-- Over: its word stamped in over the chests and held, then it leaves a little small.
	STAMP = 0.3,
	STAMP_SCALE = 1.6,
	HOLD = 1.4,
	OUT = 0.28,
	OUT_SCALE = 0.94,
})

local HURRY = Theme.Color.HealthLow
-- A chest still buried: a grey silhouette of one, there to find (darker was not seen on the panel's face).
local BURIED_CHEST = Color3.fromRGB(128, 120, 160)

local HuntPanel = {}

-- How long it stays after the hunt's end: the closing banner lands as it goes.
HuntPanel.LEAVE_SECONDS = Timing.HOLD + Timing.OUT
-- How long each gesture runs, for the HUD's clock.
HuntPanel.MOTION_SECONDS = math.max(Timing.SHEEN_DELAY + Timing.SHEEN, Timing.FOUND_RING)

local function column(index: number, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Column" .. index,
		AnchorPoint = Vector2.new(1, 0),
		Position = UDim2.new(1, -Layout.COLUMN * (2 - index), 0, 0),
		Size = UDim2.new(0, Layout.COLUMN, 1, 0),
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("Frame")({
			Name = "Divider",
			Position = UDim2.fromOffset(0, 16),
			Size = UDim2.new(0, 2, 1, -32),
			BackgroundColor3 = Palette.Gold,
			BackgroundTransparency = 0.6,
			BorderSizePixel = 0,
		}),
		props,
	})
end

local function label(text: string): TextLabel
	return create("TextLabel")({
		Name = "Label",
		Position = UDim2.fromOffset(2, Layout.LABEL_TOP),
		Size = UDim2.new(1, -2, 0, Layout.LABEL_SIZE),
		BackgroundTransparency = 1,
		FontFace = Font.DisplayBold,
		TextSize = Layout.LABEL_SIZE,
		TextColor3 = Palette.Lavender,
		Text = text,
	})
end

-- "1:24" from whole seconds.
local function clockText(seconds: number): string
	return string.format("%d:%02d", seconds // 60, seconds % 60)
end

-- From HudController: `barBottom` is the boss strip's or bar's bottom edge now and `clearOfSquare` the highest the
-- countdown's square leaves free (Announce's). Returns the panel, and the bottom edge the banners stand under (its own
-- while it is up, the strip's otherwise).
function HuntPanel.Build(
	state: Types.THudState,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (Frame, () -> number)
	local hunt = state.Hunt
	-- Seconds since it landed, held once its motions are done so nothing below is worked out again each frame.
	local elapsed = derive(function(): number
		return math.min(state.Now() - hunt.At(), Timing.SHEEN_DELAY + Timing.SHEEN)
	end)
	-- Seconds since it ended (negative while it runs).
	local ended = derive(function(): number
		local endedAt = hunt.EndedAt()
		if endedAt < hunt.At() then return -1 end
		return math.min(state.Now() - endedAt, HuntPanel.LEAVE_SECONDS)
	end)
	-- Off over the results, as the wave plate is: the run has ended under it.
	local isShown = derive(function(): boolean
		if state.Phase() == "Ended" then return false end
		return hunt.At() > -math.huge and state.Now() >= hunt.At() and ended() < HuntPanel.LEAVE_SECONDS
	end)
	local isOver = function(): boolean
		return ended() >= 0
	end
	local isFound = function(): boolean
		return hunt.Outcome() == 0
	end
	local accent = function(): Color3
		return if isOver() and not isFound() then Palette.Grey else Palette.Gold
	end
	local top = function(): number
		return math.round(math.max(barBottom() + Layout.GAP, clearOfSquare() + Layout.BRACKETS))
	end
	local below = function(): number
		return if isShown() then top() + Layout.HEIGHT + Layout.BRACKETS else barBottom()
	end
	-- Each gesture's age, held at its end: derived, so a gesture done reads one value and its bindings stop.
	local foundAge = derive(function(): number
		return math.min(state.Now() - hunt.FoundAt(), Timing.FOUND_RING)
	end)
	local dugAge = derive(function(): number
		return math.min(state.Now() - hunt.DugAt(), Timing.DUG)
	end)
	local tickAge = derive(function(): number
		return math.min(state.Now() - hunt.TickAt(), Timing.TICK)
	end)

	-- A chest each, dark until found; the last found is punched in and throws a ring.
	local chests = {}
	for index = 1, 8 do
		local isLit = function(): boolean
			return index <= hunt.Found()
		end
		local isNewest = function(): boolean
			return index == hunt.Found()
		end
		local middle = UDim2.fromOffset(
			Layout.TEXT_LEFT + (index - 1) * Layout.CHEST_STEP + Layout.CHEST / 2,
			Layout.CHESTS_MIDDLE
		)
		chests[index] = create("Frame")({
			Name = "Chest" .. index,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = middle,
			Size = UDim2.fromOffset(Layout.CHEST, Layout.CHEST),
			BackgroundTransparency = 1,
			ZIndex = 3,
			Visible = function()
				return index <= hunt.Chests() and not isOver()
			end,
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				BackgroundTransparency = 1,
				Visible = function()
					return isNewest() and foundAge() < Timing.FOUND_RING
				end,
				Size = function()
					if not isNewest() then return UDim2.fromScale(1, 1) end
					local p = Progress(foundAge(), 0, Timing.FOUND_RING)
					local grown = math.round(Timing.FOUND_RING_GROWTH * Motion.Out(p))
					return UDim2.new(1, grown * 2, 1, grown * 2)
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
				create("UIStroke")({
					Thickness = 2,
					Color = Palette.Gold,
					Transparency = function()
						if not isNewest() then return 1 end
						return 1 - 0.9 * Motion.Fade(foundAge(), 0, Timing.FOUND_RING)
					end,
				}),
			}),
			Components.Picture(EIcons.TreasureChest, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Layout.CHEST),
				ImageColor3 = function()
					return if isLit() then Palette.White else BURIED_CHEST
				end,
				ImageTransparency = function()
					return if isLit() then 0 else 0.3
				end,
				create("UIScale")({
					Scale = function()
						if not isNewest() then return 1 end
						return Lerp(Timing.FOUND_SCALE, 1, Motion.OutBack(Progress(foundAge(), 0, Timing.FOUND)))
					end,
				}),
			}),
		})
	end

	local piles = column(1, {
		create("Frame")({
			Name = "Count",
			Position = UDim2.fromOffset(2, Layout.COUNT_TOP),
			Size = UDim2.new(1, -2, 0, Layout.COUNT_SIZE),
			BackgroundTransparency = 1,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				HorizontalAlignment = Enum.HorizontalAlignment.Center,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				Padding = UDim.new(0, 4),
				SortOrder = Enum.SortOrder.LayoutOrder,
			}),
			Components.Picture(EIcons.DirtPile, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Layout.COUNT_ICON),
			}),
			create("TextLabel")({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Layout.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.COUNT_SIZE,
				AutoLocalize = false,
				TextColor3 = function()
					local k = Motion.Fade(dugAge(), 0, Timing.DUG)
					return Palette.Gold:Lerp(Palette.White, k)
				end,
				Text = function()
					return tostring(hunt.Left())
				end,
				create("UIScale")({
					Scale = function()
						local p = Progress(dugAge(), 0, Timing.DUG)
						return 1 + Timing.DUG_SCALE * Motion.Bump(p)
					end,
				}),
			}),
		}),
		label("PILES LEFT"),
	})

	local isHurry = function(): boolean
		return hunt.Seconds() <= Timing.HURRY_SECONDS and not isOver()
	end
	local time = column(2, {
		create("TextLabel")({
			Name = "Seconds",
			Position = UDim2.fromOffset(2, Layout.COUNT_TOP),
			Size = UDim2.new(1, -2, 0, Layout.COUNT_SIZE),
			BackgroundTransparency = 1,
			FontFace = Font.Display,
			TextSize = Layout.COUNT_SIZE,
			AutoLocalize = false,
			TextColor3 = function()
				return if isHurry() then HURRY else Palette.White
			end,
			Text = function()
				return clockText(hunt.Seconds())
			end,
			create("UIScale")({
				Scale = function()
					if not isHurry() then return 1 end
					local p = Progress(tickAge(), 0, Timing.TICK)
					return 1 + Timing.TICK_SCALE * Motion.Bump(p)
				end,
			}),
		}),
		label("TIME LEFT"),
	})

	local panel = create("Frame")({
		Name = "HuntPanel",
		AnchorPoint = Vector2.new(0.5, 0),
		Position = function()
			return UDim2.new(0.5, 0, 0, top())
		end,
		Size = UDim2.fromOffset(Layout.WIDTH, Layout.HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 6,
		Visible = isShown,
		create("UIScale")({
			Scale = function()
				local arriving = Lerp(Timing.IN_SCALE, 1, Motion.Decelerate(Progress(elapsed(), 0, Timing.IN)))
				local leaving = Lerp(1, Timing.OUT_SCALE, Motion.Accelerate(Progress(ended(), Timing.HOLD, Timing.OUT)))
				return arriving * leaving
			end,
		}),
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			BackgroundTransparency = 1,
			Size = function()
				local grown = math.round(Timing.RING_GROWTH * Motion.Out(Progress(elapsed(), 0, Timing.RING)))
				return UDim2.new(1, grown * 2, 1, grown * 2)
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
			create("UIStroke")({
				Thickness = 2,
				Color = accent,
				Transparency = function()
					return 1 - 0.9 * Motion.Fade(elapsed(), 0, Timing.RING)
				end,
			}),
		}),
		create("CanvasGroup")({
			Name = "Banner",
			Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
			Size = UDim2.new(1, Layout.MARGIN * 2, 1, Layout.MARGIN * 2),
			BackgroundTransparency = 1,
			GroupTransparency = function()
				return Motion.Accelerate(Progress(ended(), Timing.HOLD, Timing.OUT))
			end,
			Components.Panel({
				Stroke = accent,
				Glow = accent,
				GlowTransparency = 0.45,
				Brackets = true,
				HasInsetLine = false,
			}, {
				Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
				Size = UDim2.new(1, -Layout.MARGIN * 2, 1, -Layout.MARGIN * 2),
				Components.Picture(EIcons.TreasureChest, {
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(Layout.GLYPH.X, Layout.GLYPH.Y),
					Size = Components.PictureBox(Layout.PICTURE_SIZE),
					ZIndex = 2,
					create("UIScale")({
						Scale = function()
							local landing =
								Lerp(Timing.GLYPH_SCALE, 1, Motion.OutBack(Progress(elapsed(), 0, Timing.GLYPH)))
							local found = 1 + 0.35 * Motion.Bump(Progress(foundAge(), 0, Timing.FOUND))
							return landing * found
						end,
					}),
				}),
				create("TextLabel")({
					Name = "Title",
					Position = UDim2.fromOffset(Layout.TEXT_LEFT, Layout.NAME_TOP),
					Size = UDim2.fromOffset(Layout.WIDTH - Layout.TEXT_LEFT - Layout.COLUMN * 2 - 8, Layout.NAME_SIZE),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.NAME_SIZE,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = accent,
					Text = "TREASURE HUNT",
					ZIndex = 2,
				}),
				chests,
				create("TextLabel")({
					Name = "Word",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromOffset(Layout.TEXT_LEFT, Layout.CHESTS_MIDDLE),
					Size = UDim2.fromOffset(Layout.WIDTH - Layout.TEXT_LEFT - Layout.COLUMN * 2 - 8, Layout.WORD_SIZE),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Layout.WORD_SIZE,
					TextXAlignment = Enum.TextXAlignment.Left,
					TextColor3 = function()
						return if isFound() then Palette.White else Palette.Grey
					end,
					Text = function()
						return if isFound() then "ALL FOUND!" else "TIME UP"
					end,
					ZIndex = 3,
					Visible = isOver,
					create("UIScale")({
						Scale = function()
							return Lerp(Timing.STAMP_SCALE, 1, Motion.Decelerate(Progress(ended(), 0, Timing.STAMP)))
						end,
					}),
				}),
				piles,
				time,
				-- Born white, and flashed gold as a chest is found or it ends.
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = function()
						return if elapsed() < Timing.FLASH then Palette.White else accent()
					end,
					BorderSizePixel = 0,
					ZIndex = 4,
					BackgroundTransparency = function()
						local landing = Motion.Fade(elapsed(), 0, Timing.FLASH)
						local found = Motion.Fade(foundAge(), 0, Timing.FOUND_FLASH)
						local over = if isOver() then Motion.Fade(ended(), 0, Timing.FOUND_FLASH) else 0
						return 1 - math.max(0.95 * landing * landing, 0.4 * found * found, 0.5 * over * over)
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				}),
				create("Frame")({
					Name = "SheenWindow",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ClipsDescendants = true,
					ZIndex = 3,
					Components.Sheen(function()
						return Progress(elapsed(), Timing.SHEEN_DELAY, Timing.SHEEN)
					end, 3),
				}),
			}),
		}),
	})

	return panel, below
end

return HuntPanel
