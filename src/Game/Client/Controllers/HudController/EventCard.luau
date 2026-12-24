--!nonstrict
-- How an event went, for this player, in the announcements' family (UI/BurstCard) where its panel or its bar stood. Won:
-- its picture slams down over its light, what happened is written beside it, and the loot pours out of the picture into
-- its counts (Gold, then Gems), each on a path of its own; the last piece in lands the total: white, swelling, a ring and
-- chips off it, and the card lit once more. Lost, or nothing earned: a small grey or red card, no light, and whatever it
-- still paid.
--
-- Born out of an event's bar (Announce.FromBar) the bar flies down into the picture's place and is it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local BurstCard = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.BurstCard)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Kept = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Kept)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OrderLook = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OrderLook)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local uiSounds = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.uiSounds)
local BossBar = require(script.Parent.BossBar)
local EventKinds = require(script.Parent.EventKinds)
local Types = require(script.Parent.Types)
local bannerMoment = require(script.Parent.bannerMoment)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)
local ERarities = require(ReplicatedStorage.Types.Enums.ERarities)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress

-- Px at 1080, from the card's top left. Its width is its words' and counts', between WIDTH_LEAST and WIDTH_MOST (clear
-- of the items' strip on a 4:3 screen).
type TLayout = {
	UnderBar: number,
	UnderSquare: number,
	Height: number,
	WidthLeast: number,
	WidthMost: number,
	Picture: number,
	PictureAt: Vector2,
	HeaderAt: Vector2,
	HeaderHeight: number,
	HeaderText: number,
	WordsX: number,
	Right: number,
	-- The word's middle over the counts, and alone; and its size.
	WordY: number,
	WordAloneY: number,
	Word: number,
	-- The counts' plaque: its middle, its height, the pictures' and the numbers' sizes.
	StripY: number,
	StripHeight: number,
	StripPad: number,
	Icon: number,
	Count: number,
	IconGap: number,
	Gap: number,
}

local WON: TLayout = table.freeze({
	UnderBar = 42,
	UnderSquare = 14,
	Height = 142,
	WidthLeast = 430,
	WidthMost = 712,
	Picture = 184,
	PictureAt = Vector2.new(88, 62),
	HeaderAt = Vector2.new(188, 1),
	HeaderHeight = 34,
	HeaderText = 21,
	WordsX = 194,
	Right = 20,
	WordY = 46,
	WordAloneY = 76,
	Word = 46,
	StripY = 101,
	StripHeight = 56,
	StripPad = 14,
	Icon = 46,
	Count = 46,
	IconGap = 10,
	Gap = 28,
})

local LOST: TLayout = table.freeze({
	UnderBar = 30,
	UnderSquare = 12,
	Height = 92,
	WidthLeast = 320,
	WidthMost = 620,
	Picture = 104,
	PictureAt = Vector2.new(52, 42),
	HeaderAt = Vector2.new(112, 1),
	HeaderHeight = 28,
	HeaderText = 20,
	WordsX = 116,
	Right = 20,
	WordY = 36,
	WordAloneY = 52,
	Word = 32,
	StripY = 68,
	StripHeight = 32,
	StripPad = 10,
	Icon = 27,
	Count = 26,
	IconGap = 6,
	Gap = 18,
})

local Timing = table.freeze({
	-- From the strike: the plaque opens, and the first piece of loot leaves the picture.
	STRIP = 0.12,
	STRIP_SECONDS = 0.3,
	POUR = 0.26,
	-- Pieces of one prize leave STEP apart, the second prize's after the first's by NEXT of its run; each is TRIP on the way.
	STEP = 0.07,
	NEXT = 0.55,
	TRIP = 0.62,
	PIECES = 11,
	-- A total lands.
	LAND = 0.5,
	COOL = 0.4,
	PUNCH = 0.34,
	OUT = 0.28,
	-- Out of a bar: the picture is there as the bar is.
	FROM_BAR_FALL = 0.03,
})

-- The loot's way: it spills out of the picture, down past the card's foot, and is pulled up into its count from under it,
-- so nothing of it crosses the words. How far under the foot each swings (px) and where along the way (a share).
local SWINGS: { Vector2 } = table.freeze({
	Vector2.new(0.1, 150),
	Vector2.new(0.42, 70),
	Vector2.new(-0.12, 110),
	Vector2.new(0.3, 175),
	Vector2.new(0.02, 60),
	Vector2.new(0.5, 125),
	Vector2.new(-0.2, 165),
	Vector2.new(0.22, 95),
	Vector2.new(0.36, 150),
	Vector2.new(-0.05, 85),
	Vector2.new(0.16, 190),
})
local LAND_CHIPS = 12

-- A count's picture and colour.
local COUNTS: { [EventKinds.TCount]: { Icon: string, Color: Color3 } } = table.freeze({
	Gold = table.freeze({ Icon = EIcons.GoldCoin, Color = Palette.Gold }),
	Gems = table.freeze({ Icon = EIcons.Gem, Color = Theme.Color.Gem }),
	Killed = table.freeze({ Icon = EIcons.Skull, Color = Palette.White }),
})

type TKind = EventKinds.TKind

local EventCard = {}

-- Whether the banner `kind` is one of these.
function EventCard.Owns(kind: string): boolean
	local look = EventKinds[kind]
	return look ~= nil and look.End ~= nil
end

-- A point `t` of the way from `from` to `to` by way of `through`.
local function bowed(from: Vector2, through: Vector2, to: Vector2, t: number): Vector2
	return from:Lerp(through, t):Lerp(through:Lerp(to, t), t)
end

-- A colour light enough for ink letters on it.
local function isLight(color: Color3): boolean
	return 0.3 * color.R + 0.59 * color.G + 0.11 * color.B > 0.5
end

local function commas(value: number): string
	return Components.Commas(math.round(value))
end

-- One of the two cards, hidden while the other or anything else is up. `titleOf` is an event's name as its kind tells it, in
-- the player's language; `barBottom` and `clearOfSquare` are Announce.Build's. Returns it, its bottom edge while it stands
-- (0 otherwise), and where its picture stands (its middle from the screen's top middle, its side).
local function card(
	state: Types.THudState,
	layout: TLayout,
	isWon: boolean,
	titleOf: (kind: TKind, name: string) -> string,
	barBottom: () -> number,
	clearOfSquare: () -> number
): (() -> any, () -> number, () -> (Vector2, number))
	local announce = state.Announce
	local ending = if isWon then "Won" else "Lost"
	local moment = bannerMoment(state, function(kind: string): boolean
		local look = EventKinds[kind]
		return look ~= nil and look.End == ending
	end)
	local isMine, clock, at, elapsed, isStanding =
		moment.IsMine, moment.Clock, moment.At, moment.Elapsed, moment.IsStanding
	-- The last one of these stays drawn while something else is up, so it never changes under its own fade.
	local last: TKind = if isWon then EventKinds.HuntDone else EventKinds.HuntGone
	local kind = derive(function(): TKind
		-- The kind changes a step before isMine says so: another card's is none of these, and drew an error that froze the HUD.
		if isMine() then last = EventKinds[announce.Kind()] or last end
		return last
	end)
	local accent = derive(function(): Color3
		return kind().Accent
	end)
	local fall = derive(function(): number
		return if announce.FromBar() then Timing.FROM_BAR_FALL else BurstCard.Timing.FALL
	end)
	-- Seconds from the strike.
	local since = derive(function(): number
		return elapsed() - fall()
	end)

	local title = derive(function(): string
		return titleOf(kind(), if isMine() then announce.Name() else "")
	end)
	local word = derive(function(): string
		return Translate.T(kind().Words)
	end)

	-- How much of each count there is, 0 for one not shown, and how it looks.
	local function totalOf(index: number, amount: () -> number): () -> number
		return derive(function(): number
			local counts = kind().Counts
			return if isMine() and counts and counts[index] then amount() else 0
		end)
	end
	local function lookOf(index: number): () -> { Icon: string, Color: Color3 }
		return derive(function()
			local counts = kind().Counts
			return COUNTS[(counts and counts[index]) or "Gold"]
		end)
	end
	local totals = { totalOf(1, announce.Count), totalOf(2, announce.Second) }
	local looks = { lookOf(1), lookOf(2) }
	local function countWidth(index: number): number
		local total = totals[index]()
		if total <= 0 then return 0 end
		-- Every number it counts up through has at most its digits.
		local digits = string.gsub(commas(total), "%d", "0")
		return layout.Icon + layout.IconGap + math.ceil(TextFit.Width(digits, layout.Count))
	end
	local widths = {
		derive(function(): number
			return countWidth(1)
		end),
		derive(function(): number
			return countWidth(2)
		end),
	}
	local hasCounts = derive(function(): boolean
		return widths[1]() + widths[2]() > 0
	end)
	local stripWidth = derive(function(): number
		local both = widths[1]() + widths[2]()
		if both == 0 then return 0 end
		return both + 2 * layout.StripPad + (if widths[1]() > 0 and widths[2]() > 0 then layout.Gap else 0)
	end)
	-- Each count's left end on the plaque.
	local function countX(index: number): number
		if index == 1 or widths[1]() == 0 then return layout.StripPad end
		return layout.StripPad + widths[1]() + layout.Gap
	end

	local header: BurstCard.THeader = {
		Text = title,
		Accent = accent,
		IsInk = function(): boolean
			return isLight(accent())
		end,
		Height = layout.HeaderHeight,
		TextSize = layout.HeaderText,
	}
	local width = derive(function(): number
		local widest = math.max(
			layout.HeaderAt.X + BurstCard.HeaderWidth(header),
			layout.WordsX + TextFit.Width(word(), layout.Word),
			layout.WordsX + stripWidth()
		)
		return math.clamp(math.ceil(widest) + layout.Right, layout.WidthLeast, layout.WidthMost)
	end)
	local top = derive(function(): number
		return math.round(math.max(barBottom() + layout.UnderBar, clearOfSquare() + layout.UnderSquare))
	end)

	local burst: BurstCard.TBurst = {
		Clock = clock,
		At = at,
		Fall = fall,
		StrikeAt = derive(function(): number
			return at() + fall()
		end),
		Accent = accent,
		Power = function(): number
			return kind().Power or ERarities.Common
		end,
		IsQuiet = not isWon,
		Picture = layout.Picture,
		PictureAt = layout.PictureAt,
	}

	-- When a prize's first piece leaves the picture and when its last is in, seconds from the strike.
	local function pouredFrom(index: number): number
		local run = Timing.STEP * (Timing.PIECES - 1)
		return Timing.POUR + (if index == 2 and totals[1]() > 0 then Timing.NEXT * run else 0)
	end
	local function landedAt(index: number): number
		return pouredFrom(index) + Timing.STEP * (Timing.PIECES - 1) + Timing.TRIP
	end
	-- 1 as a prize's total lands, to 0.
	local lands = {}
	for index = 1, 2 do
		lands[index] = derive(function(): number
			if totals[index]() <= 0 then return 0 end
			return BurstCard.Struck(since(), landedAt(index), Timing.LAND)
		end)
	end

	-- Heard: how good it is as the picture lands, the count climbing, and its total landing. A loss has its word stamped on
	-- its panel already.
	if isWon then
		local isStruck = derive(function(): boolean
			return isMine() and isStanding() and since() >= 0
		end)
		vide.effect(function()
			local isOn = isStruck()
			vide.untrack(function()
				if isOn then uiSounds.Reward(kind().Power or ERarities.Common) end
			end)
		end)
		for index = 1, 2 do
			-- Pieces in so far.
			local step = derive(function(): number
				if not isStruck() or totals[index]() <= 0 then return 0 end
				local first = pouredFrom(index) + Timing.TRIP
				return math.clamp(math.floor((since() - first) / Timing.STEP) + 1, 0, Timing.PIECES)
			end)
			vide.effect(function()
				local now = step()
				vide.untrack(function()
					if now <= 0 then return end
					if now < Timing.PIECES then
						uiSounds.Count(now - 1, Timing.PIECES)
					else
						uiSounds.Play("CountLand")
					end
				end)
			end)
		end
	end

	local stripLeft = layout.WordsX
	local stripTop = layout.StripY - layout.StripHeight / 2
	-- A count's picture's middle, on the card.
	local function iconAt(index: number): Vector2
		return Vector2.new(stripLeft + countX(index) + layout.Icon / 2, layout.StripY)
	end

	-- One count: its picture swelling while the loot comes in, its number going up with it and landing white.
	local function count(index: number): Frame
		local landed = derive(function(): number
			return Progress(since(), landedAt(index), Timing.PUNCH)
		end)
		-- In tenths, as every lettered word cools: each step repaints the letters' gradients.
		local hot = derive(function(): number
			local t = since() - landedAt(index)
			if t < 0 then return 0 end
			return math.ceil(Motion.Fade(t, 0, Timing.COOL) * 10) / 10
		end)
		-- A smooth swell over the pour, never a kick a piece: a dozen kicks read as shivering.
		local fed = derive(function(): number
			if not isWon then return 0 end
			local first = pouredFrom(index) + Timing.TRIP
			return Motion.Bump(Progress(since(), first - 0.05, landedAt(index) - first + 0.25))
		end)
		return create("Frame")({
			Name = "Count",
			Position = function()
				return UDim2.fromOffset(countX(index), 0)
			end,
			Size = function()
				return UDim2.new(0, widths[index](), 1, 0)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return widths[index]() > 0
			end,
			ZIndex = 2,
			Lettered.Picture({
				Name = "Icon",
				Picture = function(): string
					return looks[index]().Icon
				end,
				Longest = layout.Icon,
				LetterSize = layout.Count,
				Weight = Lettered.GLYPH_WEIGHT,
				Color = Palette.Gold,
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0, layout.Icon / 2, 0.5, 0),
				ZIndex = 3,
				create("UIScale")({
					Scale = function()
						return 1 + 0.16 * fed() + 0.24 * Motion.Bump(Motion.Out(landed()))
					end,
				}),
			}),
			create("Frame")({
				Name = "Number",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local room = widths[index]() - layout.Icon - layout.IconGap
					return UDim2.new(0, layout.Icon + layout.IconGap + room / 2, 0.5, 0)
				end,
				Size = function()
					return UDim2.new(0, widths[index]() - layout.Icon - layout.IconGap, 1, 0)
				end,
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + 0.22 * Motion.Bump(Motion.Out(landed()))
					end,
				}),
				Lettered.Words({
					Name = "Words",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.fromScale(0, 0.5),
					Size = layout.Count,
					Color = function(): Color3
						return looks[index]().Color:Lerp(Palette.White, hot())
					end,
					TextXAlignment = Enum.TextXAlignment.Left,
					IsVerbatim = true,
					ZIndex = 4,
					Text = derive(function(): string
						if not isWon then return commas(totals[index]()) end
						local first = pouredFrom(index) + Timing.TRIP
						return commas(totals[index]() * Progress(since(), first - 0.06, landedAt(index) - first + 0.06))
					end),
				}),
			}),
		})
	end

	-- The loot on its way: small pictures of it out of the big one into the count's.
	local function pieces(index: number): { Instance }
		local out = table.create(Timing.PIECES)
		for piece = 1, Timing.PIECES do
			local swing = SWINGS[(piece + 4 * index) % #SWINGS + 1]
			local spin = if piece % 2 == 0 then 70 else -70
			local flown = derive(function(): number
				local total = totals[index]()
				-- Never more pieces than there is of it.
				if total <= 0 or piece > total then return 0 end
				return Progress(since(), pouredFrom(index) + Timing.STEP * (piece - 1), Timing.TRIP)
			end)
			out[piece] = Components.Picture(function(): string
				return looks[index]().Icon
			end, {
				Name = "Loot",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Visible = derive(function(): boolean
					local t = flown()
					return t > 0 and t < 1
				end),
				Position = function()
					-- Out fast, slow at the bottom of its swing, then up faster and faster.
					local t = flown()
					local k = 0.5 + 0.5 * (2 * t - 1) * (0.45 + 0.55 * (2 * t - 1) ^ 2)
					local from = layout.PictureAt + Vector2.new(0, layout.Picture * 0.14)
					local to = iconAt(index)
					local through = Vector2.new(from.X + (to.X - from.X) * swing.X, layout.Height + swing.Y)
					local place = bowed(from, through, to, k)
					return UDim2.fromOffset(math.round(place.X), math.round(place.Y))
				end,
				Size = Components.PictureBox(math.round(layout.Icon * 0.86)),
				Rotation = function()
					return spin * (1 - flown())
				end,
				ZIndex = 9,
				create("UIScale")({
					Scale = function()
						local t = flown()
						return math.max(math.min(t / 0.18, 1) * (1.15 - 0.35 * t), 0.01)
					end,
				}),
			})
		end
		return out
	end

	-- What a total throws as it lands: a ring off the plaque and chips out of the number.
	local function landing(index: number): { Instance }
		local color = function(): Color3
			return looks[index]().Color
		end
		local rung = derive(function(): number
			if totals[index]() <= 0 then return 0 end
			return Progress(since(), landedAt(index), Timing.LAND)
		end)
		local function middle(): Vector2
			return Vector2.new(stripLeft + countX(index) + widths[index]() / 2, layout.StripY)
		end
		local out: { Instance } = {
			create("Frame")({
				Name = "LandRing",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					local centre = middle()
					return UDim2.fromOffset(centre.X, centre.Y)
				end,
				Size = function()
					local grown = math.round(46 * Motion.Decelerate(rung()))
					return UDim2.fromOffset(widths[index]() + 12 + 2 * grown, layout.StripHeight - 8 + 2 * grown)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return rung() > 0 and rung() < 1
				end,
				ZIndex = 5,
				create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
				create("UIStroke")({
					Color = function()
						return color():Lerp(Palette.White, 0.4)
					end,
					Thickness = 4,
					Transparency = rung,
				}),
			}),
		}
		for piece = 1, LAND_CHIPS do
			local angle = piece * 2.39996
			local reach = 60 + 70 * ((piece * 37) % 10) / 10
			local side = 6 + (piece * 5) % 7
			table.insert(
				out,
				create("Frame")({
					Name = "LandChip",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						local t = rung()
						local gone = 1 - math.exp(-5 * t)
						local centre = middle()
						return UDim2.fromOffset(
							math.round(centre.X + (widths[index]() * 0.35 + reach) * math.cos(angle) * gone),
							math.round(centre.Y + reach * math.sin(angle) * gone + 40 * t * t)
						)
					end,
					Size = function()
						local now = math.round(side * (1 - rung() ^ 3))
						return UDim2.fromOffset(now, now)
					end,
					BackgroundColor3 = function()
						return if piece % 3 == 0 then Palette.White else color()
					end,
					BorderSizePixel = 0,
					Visible = function()
						return rung() > 0 and rung() < 1
					end,
					ZIndex = 5,
				})
			)
		end
		return out
	end

	local opened = derive(function(): number
		return Motion.Decelerate(Progress(since(), Timing.STRIP, Timing.STRIP_SECONDS))
	end)

	local function build(): Frame
		return create("Frame")({
			Name = if isWon then "EventWon" else "EventLost",
			AnchorPoint = Vector2.new(0.5, 0),
			Position = function()
				-- Knocked down by the strike, and a little by each total.
				local knock = BurstCard.Dip(burst) + 4 * (lands[1]() + lands[2]())
				return UDim2.new(0.5, 0, 0, top() + math.round(knock))
			end,
			Size = function()
				return UDim2.fromOffset(width(), layout.Height)
			end,
			BackgroundTransparency = 1,
			ZIndex = 6,
			Visible = isStanding,
			BurstCard.Build({
				Name = "EventCard",
				Burst = burst,
				Size = function(): Vector2
					return Vector2.new(width(), layout.Height)
				end,
				LeaveAt = function(): number
					return BossBar.BANNER_SECONDS - Timing.OUT
				end,
				LeaveSeconds = function(): number
					return Timing.OUT
				end,
				Header = header,
				HeaderAt = layout.HeaderAt,
				Content = function(fade: () -> number)
					return BurstCard.Icon(function(): string
						return kind().Icon
					end, fade)
				end,
				Words = function(slid)
					local slide, fade = slid(0)
					return {
						Lettered.Words({
							Name = "Word",
							AnchorPoint = Vector2.new(0, 0.5),
							Position = function()
								local y = if hasCounts() then layout.WordY else layout.WordAloneY
								return UDim2.fromOffset(layout.WordsX + slide(), y)
							end,
							Size = layout.Word,
							Color = accent,
							MaxWidth = layout.WidthMost - layout.WordsX - layout.Right,
							IsVerbatim = true,
							TextXAlignment = Enum.TextXAlignment.Left,
							TextTransparency = fade,
							ZIndex = 4,
							Text = word,
						}),
						-- The card lit once more as a total lands.
						create("Frame")({
							Name = "Lit",
							Size = UDim2.fromScale(1, 1),
							BorderSizePixel = 0,
							BackgroundColor3 = function()
								return (if lands[2]() > lands[1]() then looks[2]() else looks[1]()).Color
							end,
							BackgroundTransparency = function()
								return 1 - 0.34 * math.max(lands[1](), lands[2]())
							end,
							ZIndex = 1,
							create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
						}),
					}
				end,
				-- Over the card, not in its words' clip: the counts swell and throw past its edges.
				Over = {
					create("Frame")({
						Name = "Strip",
						AnchorPoint = Vector2.new(0, 0.5),
						Position = UDim2.fromOffset(stripLeft, layout.StripY),
						Size = function()
							return UDim2.fromOffset(math.round(stripWidth() * opened()), layout.StripHeight)
						end,
						BackgroundColor3 = OrderLook.PLAQUE_FACE,
						BackgroundTransparency = 0.1,
						BorderSizePixel = 0,
						Visible = function()
							return hasCounts() and opened() > 0
						end,
						ClipsDescendants = true,
						ZIndex = 6,
						create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
					}),
					create("Frame")({
						Name = "Counts",
						Position = UDim2.fromOffset(stripLeft, stripTop),
						Size = function()
							return UDim2.fromOffset(stripWidth(), layout.StripHeight)
						end,
						BackgroundTransparency = 1,
						Visible = function()
							return hasCounts() and opened() > 0.6
						end,
						ZIndex = 7,
						count(1),
						count(2),
					}),
					if isWon then { landing(1), landing(2), pieces(1), pieces(2) } else nil,
				},
			}),
		})
	end

	return Kept.Later(build, isMine),
		function(): number
			return if isStanding() then top() + layout.Height + 6 else 0
		end,
		function(): (Vector2, number)
			return Vector2.new(layout.PictureAt.X - width() / 2, top() + layout.PictureAt.Y), layout.Picture
		end
end

-- Both cards. Returns them, the bottom edge of the one that stands (0: none), and where the picture of the kind up now
-- stands (its middle from the screen's top middle, its side): what a bar flies down into.
function EventCard.Build(
	state: Types.THudState,
	titleOf: (kind: TKind, name: string) -> string,
	barBottom: () -> number,
	clearOfSquare: () -> number
): ({ () -> any }, () -> number, () -> (Vector2, number))
	local wonCard, wonBottom, wonSeat = card(state, WON, true, titleOf, barBottom, clearOfSquare)
	local lostCard, lostBottom, lostSeat = card(state, LOST, false, titleOf, barBottom, clearOfSquare)
	return { wonCard, lostCard }, function(): number
		return math.max(wonBottom(), lostBottom())
	end, function(): (Vector2, number)
		local look = EventKinds[state.Announce.Kind()]
		local seat = if look and look.End == "Lost" then lostSeat else wonSeat
		return seat()
	end
end

return EventCard
