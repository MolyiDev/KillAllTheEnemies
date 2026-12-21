--!nonstrict
-- A time running out: a stopwatch and its lettered words, gold, then pink near the end, each of the last seconds
-- landing both as one piece with the words white. Its look and jump live here for every screen; the screen gives the
-- seconds, the words, the place and any sound. It jumps on a clock of its own, so its owner stirs nothing for it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local UiClock = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.UiClock)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local source = vide.source
local untrack = vide.untrack
local Palette = Theme.Palette

local Timer = {}

-- From this many seconds left each one is struck as it is counted.
Timer.LAST_SECONDS = 10

local Look = table.freeze({
	-- The stopwatch and the space after it, as shares of the words' size.
	WATCH = 1.07,
	GAP = 0.25,
})

export type TTimer = {
	-- Whole seconds left; below 0 for none running.
	Seconds: () -> number,
	-- The words, translated already.
	Text: () -> string,
	-- The words it is laid out for, where they are not Text (a time still winding up to them).
	Room: (() -> string)?,
	-- The words' size in px.
	Size: number,
	-- Pink from this many seconds left (LAST_SECONDS by default).
	PinkUnder: number?,
	-- The stopwatch turned this much, degrees.
	Turn: (() -> number)?,
	-- Its screen's motion (ScreenMotion.Title and Shown): px added to X, and 0 to 1.
	Slide: (() -> number)?,
	Shown: (() -> number)?,
}

-- Placed by `props` (AnchorPoint, Position): the frame is as wide as the timer at rest, so any anchor places it and its
-- jump is always about its own middle.
function Timer.Build(spec: TTimer, props: { [any]: any }): Frame
	local size = spec.Size
	local watch = math.round(size * Look.WATCH)
	local wordsX = watch + math.round(size * Look.GAP)
	local pinkUnder = spec.PinkUnder or Timer.LAST_SECONDS
	local slide = spec.Slide
	local room = spec.Room or spec.Text
	local shown = spec.Shown or function(): number
		return 1
	end
	local faded = function(): number
		return 1 - shown()
	end
	local color = derive(function(): Color3
		return if spec.Seconds() <= pinkUnder then Palette.Pink else Palette.Gold
	end)

	local now = source(UiClock.Now())
	local stir = UiClock.Motion(now)
	local struckAt = source(-math.huge)
	local last: number? = nil
	vide.effect(function()
		local left = spec.Seconds()
		untrack(function()
			local isCounted = last ~= nil and left ~= last
			last = left
			if not isCounted or left < 0 or left > Timer.LAST_SECONDS or shown() <= 0 then return end
			local at = UiClock.Now()
			struckAt(at)
			stir(at + Lettered.LAND_SECONDS)
		end)
	end)

	return create("Frame")({
		Name = "Timer",
		AutomaticSize = Enum.AutomaticSize.X,
		Size = UDim2.fromOffset(0, size),
		BackgroundTransparency = 1,
		Visible = function(): boolean
			return shown() > 0
		end,
		ZIndex = 4,
		props,
		-- Its width at rest, every digit taken as the widest, so the row holds still as they change.
		create("TextLabel")({
			Name = "Measure",
			AutomaticSize = Enum.AutomaticSize.X,
			Size = UDim2.fromOffset(0, size),
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			AutoLocalize = false,
			TextSize = size,
			TextTransparency = 1,
			Text = function(): string
				return (string.gsub(room(), "%d", "0"))
			end,
			create("UIPadding")({ PaddingLeft = UDim.new(0, wordsX) }),
		}),
		create("Frame")({
			Name = "Slide",
			Position = if slide
				then function(): UDim2
					return UDim2.fromOffset(math.round(slide()), 0)
				end
				else nil,
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
			-- What jumps is never the timer's own child: a frame sized by its content counts a child's UIScale, and the
			-- timer would widen from the side it is placed by.
			create("Frame")({
				Name = "Row",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function(): number
						return Lettered.Slam(now(), struckAt())
					end,
				}),
				Lettered.Picture({
					Picture = EIcons.Stopwatch,
					Longest = watch,
					LetterSize = size,
					Weight = Lettered.GLYPH_WEIGHT,
					Color = color,
					Rotation = spec.Turn,
					ImageTransparency = faded,
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.new(0, watch / 2, 0.5, 0),
					ZIndex = 4,
				}),
				Lettered.Words({
					Text = spec.Text,
					IsVerbatim = true,
					Size = size,
					Color = color,
					Clock = now,
					SlamAt = struckAt,
					IsHeld = true,
					TextTransparency = faded,
					TextXAlignment = Enum.TextXAlignment.Left,
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, wordsX, 0.5, 0),
					ZIndex = 4,
				}),
			}),
		}),
	})
end

return Timer
