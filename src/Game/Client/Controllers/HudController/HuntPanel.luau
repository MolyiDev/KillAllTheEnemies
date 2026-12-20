-- The treasure hunt's panel (EventsController.Hunt.Bar, fed by HudController's updateHunt): the hunt has no bar of its
-- own (the user, 2026-12-10: "no need to have a healthbar on this one, just a custom announcement with the piles of dirt
-- that are left and the timer"), so its panel (EventPanel) stays up for the whole hunt. It holds a chest for each one
-- buried (lit as it is dug out), the dirt piles still to dig and the time left, and at the end stamps how it went.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EventPanel = require(script.Parent.EventPanel)
local Types = require(script.Parent.Types)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Lerp = Motion.Lerp
local Shared = EventPanel.Layout

-- In px at 1080: a chest each, this big, this far apart, from the name's left edge, on the row's middle.
local Layout = table.freeze({
	CHEST = 36,
	CHEST_STEP = 42,
})

local Timing = table.freeze({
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
})

local HURRY = Theme.Color.HealthLow
-- A chest still buried: a grey silhouette of one, there to find (darker was not seen on the panel's face).
local BURIED_CHEST = Color3.fromRGB(128, 120, 160)

local HuntPanel = {}

-- How long it stays after the hunt's end: the closing banner lands as it goes.
HuntPanel.LEAVE_SECONDS = EventPanel.LEAVE_SECONDS
-- How long each gesture runs, for the HUD's clock.
HuntPanel.MOTION_SECONDS = math.max(EventPanel.LANDING_SECONDS, Timing.FOUND_RING)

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
	local clocks = EventPanel.Clocks(state, hunt.At, hunt.EndedAt)
	local isOver = clocks.IsOver
	local isFound = function(): boolean
		return hunt.Outcome() == 0
	end
	local accent = function(): Color3
		return if isOver() and not isFound() then Palette.Grey else Palette.Gold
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
		local middle =
			UDim2.fromOffset(Shared.TEXT_LEFT + (index - 1) * Layout.CHEST_STEP + Layout.CHEST / 2, Shared.ROW_MIDDLE)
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

	local piles = EventPanel.Column(1, {
		EventPanel.Count(
			Components.Picture(EIcons.DirtPile, {
				LayoutOrder = 1,
				Size = Components.PictureBox(Shared.COUNT_ICON),
			}),
			EventPanel.Number({
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Shared.COUNT_SIZE),
				AutomaticSize = Enum.AutomaticSize.X,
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
			})
		),
		EventPanel.Label(Translate.Mark("PILES LEFT")),
	})

	local isHurry = function(): boolean
		return hunt.Seconds() <= Timing.HURRY_SECONDS and not isOver()
	end
	local time = EventPanel.Column(2, {
		EventPanel.Number({
			Name = "Seconds",
			-- Anchored at its middle, so the last seconds' punch grows it about its centre.
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 1, 0, Shared.COUNT_TOP + Shared.COUNT_SIZE / 2),
			Size = UDim2.new(1, -2, 0, Shared.COUNT_SIZE),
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
		EventPanel.Label(Translate.Mark("TIME LEFT")),
	})

	return EventPanel.Build({
		Name = "HuntPanel",
		BarBottom = barBottom,
		ClearOfSquare = clearOfSquare,
		Picture = EIcons.TreasureHunt,
		Title = Translate.Mark("TREASURE HUNT"),
		Accent = accent,
		Word = function()
			return if isFound() then Translate.Mark("ALL FOUND!") else Translate.Mark("TIME UP")
		end,
		WordColor = function()
			return if isFound() then Palette.White else Palette.Grey
		end,
		GlyphScale = function()
			return 1 + 0.35 * Motion.Bump(Progress(foundAge(), 0, Timing.FOUND))
		end,
		Flash = function()
			local found = Motion.Fade(foundAge(), 0, Timing.FOUND_FLASH)
			return 0.4 * found * found
		end,
		Children = { chests },
		Columns = { piles, time },
	}, clocks)
end

return HuntPanel
