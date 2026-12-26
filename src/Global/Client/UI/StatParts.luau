--!nonstrict
-- Every details panel's stats drawn one way (the Meters look, picked 2026-12-01; the candidates in Assets/ui/stats/preview):
-- a stat is a row of its picture, its caption and its number over a level bar, the next level's number in green after
-- it and its reach a green ghost in the bar; a stat with nothing to measure against stands over a line. A bonus (a
-- piece's, a potion's effect) is its picture, its amount in its colour and its words on a band of that colour lit from
-- a bar at its left. A panel places them; a stat that levels goes through LevelRow, so a level lands the same way on
-- every screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local UiClock = require(script.Parent.UiClock)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local source = vide.source
local Palette = Theme.Palette
local Font = Theme.Font

local StatParts = {}

-- In px at 1080.
StatParts.Look = table.freeze({
	-- A stat's row: its words' line, the bar under it; a row with a line under it in place of a bar is shorter.
	ROW_HEIGHT = 54,
	LINE_ROW_HEIGHT = 44,
	WORDS_HEIGHT = 36,
	-- The share of the row the caption and the numbers each take.
	NUMBERS_SHARE = 0.6,
	BAR_Y = 42,
	BAR_HEIGHT = 10,
	LINE_Y = 41,
	ICON = 34,
	CAPTION_X = 44,
	CAPTION_TEXT = 20,
	VALUE_TEXT = 32,
	NEXT_TEXT = 24,
	NEXT_GAP = 8,
	-- The least air between a caption and its number.
	VALUE_GAP = 16,
	-- The next number is raised this much: a bigger text leaves more room under its digits, so with the two boxes'
	-- bottoms level the smaller number's digits stood 3 px lower (measured off a render).
	NEXT_RISE = 3,
	-- A bonus's row: the bar down its left, the picture and the words after it.
	BONUS_HEIGHT = 44,
	BONUS_BAR = 4,
	BONUS_CORNER = 4,
	BONUS_ICON_X = 14,
	BONUS_AMOUNT_TEXT = 30,
	BONUS_WORDS_TEXT = 21,
	BONUS_GAP = 10,
	-- A stacked bonus (half a row wide): its amount over its words.
	STACKED_HEIGHT = 50,
	STACKED_ICON = 34,
	STACKED_AMOUNT_TEXT = 24,
	STACKED_WORDS_TEXT = 20,
})
local Look = StatParts.Look

local Colors = table.freeze({
	BAR_TRACK = Color3.fromRGB(8, 6, 18),
	BAR_EDGE = Color3.fromRGB(70, 58, 110),
	NOTCH = Palette.Ink,
	-- The ghost of the next level's reach.
	GHOST_TRANSPARENCY = 0.5,
	-- The band behind a bonus: strongest at its left.
	BAND = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.72),
		NumberSequenceKeypoint.new(0.6, 0.93),
		NumberSequenceKeypoint.new(1, 1),
	}),
	HEAD = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(1, 0),
	}),
})

local function read(value: any): any
	return if type(value) == "function" then value() else value
end

local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		ZIndex = 6,
		props,
	})
end

local function zero(): number
	return 0
end

-- A number's roll and the level bar's (ScreenMotion's count); a level landing: the number lit green over FLASH, the
-- picture punched up in PUNCH_RISE and eased back over PUNCH_FALL with no swing (a readout does not bounce).
local Timing = table.freeze({
	ROLL = 0.45,
	FLASH = 0.55,
	PUNCH_RISE = 0.07,
	PUNCH_FALL = 0.38,
})

-- The green on a number a level landed on `since` seconds ago, falling off squared; 0 before it.
local function flashAt(since: number): number
	if since < 0 then return 0 end
	local left = 1 - math.clamp(since / Timing.FLASH, 0, 1)
	return left * left
end

-- The picture's punch for a level landed `since` seconds ago; 0 before it.
local function punchAt(since: number): number
	if since <= 0 then return 0 end
	if since < Timing.PUNCH_RISE then
		local t = since / Timing.PUNCH_RISE
		return 1 - (1 - t) * (1 - t)
	end
	local u = math.clamp((since - Timing.PUNCH_RISE) / Timing.PUNCH_FALL, 0, 1)
	return (1 - u) ^ 3
end

-- A level bar, `cells` equal cells (a level each): the fill in `accent` to `fill` (0 to 1) with a light at its head as
-- bright as `head` (0 to 1: while it moves), the next level's reach a green ghost to `ghost`. `props` places it.
local function bar(
	spec: {
		Cells: number,
		Fill: () -> number,
		Ghost: (() -> number)?,
		Head: (() -> number)?,
		Accent: any,
	},
	props: { [any]: any }
): Frame
	local ghost = spec.Ghost or zero
	local head = spec.Head or zero
	local notches = {}
	for index = 1, spec.Cells - 1 do
		notches[index] = create("Frame")({
			Name = "Notch",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = UDim2.fromScale(index / spec.Cells, 0),
			Size = UDim2.new(0, 2, 1, 0),
			BackgroundColor3 = Colors.NOTCH,
			BorderSizePixel = 0,
			ZIndex = 8,
		})
	end

	return create("Frame")({
		Name = "Bar",
		BackgroundColor3 = Colors.BAR_TRACK,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		create("UIStroke")({
			Color = Colors.BAR_EDGE,
			Thickness = 1,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),
		create("Frame")({
			Name = "Ghost",
			Size = function()
				return UDim2.fromScale(math.clamp(ghost(), 0, 1), 1)
			end,
			Visible = function()
				return ghost() > 0.001
			end,
			BackgroundColor3 = Palette.Green,
			BackgroundTransparency = Colors.GHOST_TRANSPARENCY,
			BorderSizePixel = 0,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
		}),
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromScale(math.clamp(spec.Fill(), 0, 1), 1)
			end,
			Visible = function()
				return spec.Fill() > 0.001
			end,
			BackgroundColor3 = Color3.new(1, 1, 1),
			BorderSizePixel = 0,
			ZIndex = 7,
			create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
			create("UIGradient")({
				Rotation = 90,
				Color = function()
					local accent = read(spec.Accent)
					return ColorSequence.new({
						ColorSequenceKeypoint.new(0, accent:Lerp(Palette.White, 0.55)),
						ColorSequenceKeypoint.new(0.45, accent),
						ColorSequenceKeypoint.new(1, shade(accent, 0.6)),
					})
				end,
			}),
			create("Frame")({
				Name = "Head",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(0, 14, 1, 6),
				BackgroundColor3 = Palette.White,
				BorderSizePixel = 0,
				BackgroundTransparency = function()
					return 1 - math.clamp(0.25 + head(), 0, 0.95)
				end,
				ZIndex = 8,
				create("UICorner")({ CornerRadius = UDim.new(0, 3) }),
				create("UIGradient")({ Transparency = Colors.HEAD }),
			}),
		}),
		notches,
		props,
	})
end

-- A stat's row, ROW_HEIGHT high: its picture, caption and number, the next level's words after the number in green, and
-- under them a level bar of `Cells` cells, or a line where `Cells` is nil. `spec` fields that may be sources: Icon (an
-- EIcons picture, nil for none), Caption, Value (its words), Next (the words after it, "→ 270" or "+5.5"; nil or "" for
-- none), ValueWidth (px the number may take, shrunk to fit past it; without one, what the caption leaves of a row of a
-- set width), Color (the number's lettered colour, else the bar's Accent, else gold: never white, which leaves its
-- lower half and block without a colour), Flash (0 to 1, the number lit green as a level lands), Punch (0 to 1, the
-- picture swelling as it lands), Accent (the bar's). Plain: Cells, and the bar's sources Fill, Ghost and Head (`bar`).
-- `props` places the row.
function StatParts.Meter(spec: { [string]: any }, props: { [any]: any }): Frame
	local flash = spec.Flash or zero
	local punch = spec.Punch or zero
	local hasIcon = spec.Icon ~= nil
	local color = function(): Color3
		return read(spec.Color) or read(spec.Accent) or Palette.Gold
	end
	local rowWidth = if typeof(props.Size) == "UDim2" then props.Size.X.Offset else 0
	local valueWidth = spec.ValueWidth
	if not valueWidth and rowWidth > 0 then
		valueWidth = derive(function(): number
			local caption = TextFit.Width(Translate.T(read(spec.Caption) or ""), Look.CAPTION_TEXT)
			local nextWords = read(spec.Next) or ""
			local after = if nextWords == "" then 0 else TextFit.Width(nextWords, Look.NEXT_TEXT) + Look.NEXT_GAP
			local captionX = if hasIcon then Look.CAPTION_X else 0
			return math.max(rowWidth - captionX - caption - Look.VALUE_GAP - after, Look.VALUE_TEXT)
		end)
	end

	return create("Frame")({
		Name = "Stat",
		Size = UDim2.new(1, 0, 0, if spec.Cells then Look.ROW_HEIGHT else Look.LINE_ROW_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 4,
		if hasIcon
			then Lettered.Picture({
				Picture = spec.Icon,
				Longest = Look.ICON,
				LetterSize = Look.VALUE_TEXT,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = color,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromOffset(Look.ICON / 2, Look.WORDS_HEIGHT / 2),
				ZIndex = 6,
				create("UIScale")({
					Scale = function()
						return 1 + 0.25 * punch()
					end,
				}),
			})
			else nil,
		label({
			Name = "Caption",
			Position = UDim2.fromOffset(if hasIcon then Look.CAPTION_X else 0, 0),
			Size = UDim2.new(Look.NUMBERS_SHARE, 0, 0, Look.WORDS_HEIGHT),
			FontFace = Font.DisplayBold,
			TextSize = Look.CAPTION_TEXT,
			TextColor3 = Palette.Lavender,
			Text = spec.Caption,
		}),
		create("Frame")({
			Name = "Numbers",
			AnchorPoint = Vector2.new(1, 0),
			Position = UDim2.fromScale(1, 0),
			Size = UDim2.new(Look.NUMBERS_SHARE, 0, 0, Look.WORDS_HEIGHT),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				HorizontalAlignment = Enum.HorizontalAlignment.Right,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Look.NEXT_GAP),
			}),
			-- Lettered; a fit shrinks it toward the row's right.
			Lettered.Words({
				Name = "Value",
				LayoutOrder = 1,
				AnchorPoint = Vector2.new(1, 1),
				Text = spec.Value,
				Size = Look.VALUE_TEXT,
				Color = function()
					return color():Lerp(Palette.Green, flash())
				end,
				MaxWidth = valueWidth,
				TextXAlignment = Enum.TextXAlignment.Right,
				ZIndex = 6,
			}),
			-- Its digits stand on the same line as the value's (NEXT_RISE).
			create("Frame")({
				Name = "Next",
				LayoutOrder = 2,
				Size = UDim2.fromOffset(0, Look.NEXT_TEXT + Lettered.DeepOf(Look.NEXT_TEXT) + Look.NEXT_RISE),
				AutomaticSize = Enum.AutomaticSize.X,
				BackgroundTransparency = 1,
				Visible = function()
					local words = read(spec.Next)
					return words ~= nil and words ~= ""
				end,
				ZIndex = 6,
				Lettered.Words({
					Text = function()
						return read(spec.Next) or ""
					end,
					Size = Look.NEXT_TEXT,
					Color = Palette.Green,
					ZIndex = 6,
				}),
			}),
		}),
		if spec.Cells
			then bar({
				Cells = spec.Cells,
				Fill = spec.Fill,
				Ghost = spec.Ghost,
				Head = spec.Head,
				Accent = spec.Accent or Palette.Gold,
			}, {
				Position = UDim2.fromOffset(0, Look.BAR_Y),
				Size = UDim2.new(1, 0, 0, Look.BAR_HEIGHT),
			})
			else Components.Hairline(1, Palette.Lavender, 0.7, {
				Position = UDim2.fromOffset(0, Look.LINE_Y),
				Size = UDim2.new(1, 0, 0, 1),
				ZIndex = 5,
			}),
		props,
	})
end

-- A bonus's row, BONUS_HEIGHT high: a bar in its colour down its left, square where it meets the band, a band of the
-- colour behind it drawn out as far as `Drawn` (0 to 1) and fading by its right, its picture, its amount in its colour
-- and its words. `spec` fields that may be sources: Icon, Amount ("+20%"), Words, Accent (green by default), Drawn,
-- Transparency (0 to 1: the whole row dimmed, a set's bonus not yet whole). Plain: IsStacked (the amount over the words,
-- STACKED_HEIGHT high, for a bonus half a row wide). `props` places the row.
function StatParts.Bonus(spec: { [string]: any }, props: { [any]: any }): Frame
	local accent = spec.Accent or Palette.Green
	local drawn = spec.Drawn or function(): number
		return 1
	end
	local fade = spec.Transparency or zero
	local isStacked = spec.IsStacked == true
	local height = if isStacked then Look.STACKED_HEIGHT else Look.BONUS_HEIGHT
	local icon = if isStacked then Look.STACKED_ICON else Look.BONUS_HEIGHT - 10
	local wordsLeft = Look.BONUS_ICON_X + icon + 10
	local amountText = if isStacked then Look.STACKED_AMOUNT_TEXT else Look.BONUS_AMOUNT_TEXT

	return create("Frame")({
		Name = "Bonus",
		Size = UDim2.new(1, 0, 0, height),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("Frame")({
			Name = "Bar",
			Size = UDim2.new(0, Look.BONUS_BAR, 1, 0),
			BackgroundColor3 = accent,
			BackgroundTransparency = fade,
			BorderSizePixel = 0,
			ZIndex = 5,
			Components.Corner(Look.BONUS_CORNER, "Right"),
		}),
		create("Frame")({
			Name = "Band",
			Position = UDim2.fromOffset(Look.BONUS_BAR, 0),
			Size = function()
				return UDim2.new(drawn(), -Look.BONUS_BAR, 1, 0)
			end,
			BackgroundColor3 = accent,
			BackgroundTransparency = fade,
			BorderSizePixel = 0,
			ZIndex = 4,
			Components.Corner(Look.BONUS_CORNER, "Left"),
			create("UIGradient")({ Transparency = Colors.BAND }),
		}),
		Lettered.Picture({
			Picture = spec.Icon,
			Longest = icon,
			LetterSize = amountText,
			Color = accent,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromOffset(Look.BONUS_ICON_X + icon / 2, height / 2),
			ImageTransparency = fade,
			ZIndex = 6,
		}),
		create("Frame")({
			Name = "Words",
			Position = UDim2.fromOffset(wordsLeft, 0),
			Size = UDim2.new(1, -wordsLeft, 1, 0),
			BackgroundTransparency = 1,
			ZIndex = 6,
			create("UIListLayout")({
				FillDirection = if isStacked then Enum.FillDirection.Vertical else Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, if isStacked then 0 else Look.BONUS_GAP),
			}),
			Lettered.Words({
				Name = "Amount",
				LayoutOrder = 1,
				Text = spec.Amount,
				Size = amountText,
				Color = accent,
				TextTransparency = fade,
				TextXAlignment = Enum.TextXAlignment.Left,
				ZIndex = 6,
				-- With no amount, the words alone stand in the middle.
				Visible = function()
					return read(spec.Amount) ~= ""
				end,
			}),
			-- Stacked, as wide as its words; in a row, the room the amount leaves, where a longer language's words take a
			-- second line (the row holds two).
			label({
				Name = "Words",
				LayoutOrder = 2,
				AutomaticSize = if isStacked then Enum.AutomaticSize.X else Enum.AutomaticSize.None,
				Size = if isStacked
					then UDim2.fromOffset(0, Look.STACKED_WORDS_TEXT + 2)
					else function()
						local amount = read(spec.Amount) or ""
						local amountWidth = if amount == ""
							then 0
							else math.ceil(TextFit.Width(Translate.T(amount), amountText)) + Look.BONUS_GAP
						return UDim2.new(1, -amountWidth, 1, 0)
					end,
				TextWrapped = not isStacked,
				LineHeight = if isStacked then 1 else 0.95,
				FontFace = Font.DisplayBold,
				TextSize = if isStacked then Look.STACKED_WORDS_TEXT else Look.BONUS_WORDS_TEXT,
				TextTransparency = fade,
				Text = spec.Words,
			}),
		}),
		props,
	})
end

-- A number rolling to `Target` (a source) whenever it changes, over ROLL: on from `From` where that answers a number
-- (where a change of stat should roll from that stat's own value), else on from where it stands; and up from 0 each
-- time `Start` answers a new moment (the screen opening, a pick), from that moment. `Start` answering nil leaves the
-- roll as it is. `Stir` keeps the screen's clock running for the seconds a roll takes.
local function rolling(spec: {
	Target: () -> number,
	Now: () -> number,
	Start: (() -> number?)?,
	From: (() -> number?)?,
	Stir: ((seconds: number) -> ())?,
}): () -> number
	local from, to, at = source(0), source(0), source(-math.huge)
	local lastStart: number? = nil
	vide.effect(function()
		local value = spec.Target()
		local start = if spec.Start then spec.Start() else nil
		vide.untrack(function()
			local now = UiClock.Now()
			local shown = Motion.Lerp(from(), to(), Motion.Out(Motion.Progress(now, at(), Timing.ROLL)))
			if start and start ~= lastStart then
				lastStart = start
				from(0)
				at(start)
			else
				local rebase = if spec.From then spec.From() else nil
				from(rebase or shown)
				at(now)
			end
			to(value)
			if spec.Stir then spec.Stir(math.max(at() - now, 0) + Timing.ROLL) end
		end)
	end)

	return derive(function(): number
		return Motion.Lerp(from(), to(), Motion.Out(Motion.Progress(spec.Now(), at(), Timing.ROLL)))
	end)
end

-- A stat's level row (StatParts.Meter) driven the one way every screen drives it: its number and the next level's
-- roll (`rolling`), the bar fills to `Level` (levels bought, the cells lit; nil for a stat that does not level,
-- which stands over a line) rolling on a cell as a level lands, the next level's reach a ghost one cell on while
-- `Next` answers, and a level landing on the same thing (`Identity` unchanged) lights the number and punches the
-- picture. `spec`: Icon, Caption, Accent, Color (as Meter's); Value and Next (numbers: Next nil for none), Format and
-- NextFormat (a number to its words), ValueFrom and NextFrom (`rolling`'s From for each), Level, Cells, Identity,
-- Start, Now, Stir (`rolling`'s). `props` places the row.
function StatParts.LevelRow(spec: { [string]: any }, props: { [any]: any }): Frame
	local function roll(target: () -> number, from: (() -> number?)?): () -> number
		return rolling({ Target = target, Now = spec.Now, Start = spec.Start, From = from, Stir = spec.Stir })
	end
	local value = roll(spec.Value, spec.ValueFrom)
	local nextValue = if spec.Next
		then roll(function(): number
			return spec.Next() or 0
		end, spec.NextFrom)
		else nil
	local levelOf = spec.Level
	local bought = if levelOf
		then roll(function(): number
			return levelOf() or 0
		end)
		else nil

	-- When a level last landed on the same thing.
	local landedAt = source(-math.huge)
	if levelOf then
		local lastLevel, lastIdentity = nil, nil
		vide.effect(function()
			local level = levelOf()
			local identity = spec.Identity()
			vide.untrack(function()
				if identity == lastIdentity and level and lastLevel and level > lastLevel then
					landedAt(UiClock.Now())
					if spec.Stir then spec.Stir(Timing.FLASH) end
				end
				lastLevel, lastIdentity = level, identity
			end)
		end)
	end
	-- Derived, so at rest (0) they write nothing however often the screen's clock ticks.
	local flash = derive(function(): number
		return flashAt(spec.Now() - landedAt())
	end)
	local punch = derive(function(): number
		return punchAt(spec.Now() - landedAt())
	end)
	local hasNext = function(): boolean
		return spec.Next ~= nil and spec.Next() ~= nil
	end

	return StatParts.Meter({
		Icon = spec.Icon,
		Caption = spec.Caption,
		Color = spec.Color,
		Accent = spec.Accent,
		Value = derive(function(): string
			return spec.Format(value())
		end),
		Next = if nextValue
			then derive(function(): string?
				return if hasNext() then spec.NextFormat(nextValue()) else nil
			end)
			else nil,
		Cells = if bought then spec.Cells else nil,
		Fill = if bought
			then function(): number
				return bought() / spec.Cells
			end
			else nil,
		Ghost = if bought
			then function(): number
				return if hasNext() then (bought() + 1) / spec.Cells else 0
			end
			else nil,
		Head = if bought and levelOf
			then function(): number
				return math.clamp(math.abs((levelOf() or 0) - bought()), 0, 1)
			end
			else nil,
		Flash = flash,
		Punch = punch,
	}, props)
end

return StatParts
