--!nonstrict
-- What a paid random prize can turn out to be, every outcome with its chance, beside whatever sells it: a glass panel
-- with a row an outcome (its tag, a bar as long as its chance, its percent), best first. An outcome that
-- cannot come keeps its row and says why, so no rarity looks forgotten. Roblox asks for every outcome's
-- odds before a purchase, adding up to 100%: the percents are tenths that always do, what rounding down leaves going to
-- the largest remainders. One look wherever odds are shown.
--
-- An outcome that is a rarity is a line: its tag, a bar, its percent. One that is a prize of its own (`Picture`: the
-- daily spins') is a card: its picture, its amount over its word, its percent, the bar along its foot; the best
-- (`IsTop`) lit, one a paid boost makes likelier saying by how much, each answering the hand and its own win.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Heading = require(script.Parent.Heading)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local ScreenMotion = require(script.Parent.ScreenMotion)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

local OddsPanel = {}

-- In px at 1080.
local Look = table.freeze({
	PAD = 20,
	TITLE_MIDDLE = 30,
	ROWS_Y = 54,
	ROW = 34,
	TAG_WIDTH = 150,
	TAG_HEIGHT = 28,
	TAG_TEXT = 20,
	BAR_X = 164,
	BAR_HEIGHT = 8,
	PERCENT_WIDTH = 84,
	PERCENT_TEXT = 22,
	GONE_TEXT = 20,
	-- How far an outcome that cannot come is faded.
	GONE_FADE = 0.45,
	BOTTOM = 16,
	MARGIN = 48,
	-- A stat bar's (StatParts).
	TRACK = Color3.fromRGB(8, 6, 18),
	TRACK_EDGE = Color3.fromRGB(70, 58, 110),
})

-- A prize's row, in px at 1080.
local Prize = table.freeze({
	GAP = 6,
	AMOUNT_TEXT = 24,
	WORD_TEXT = 20,
	BOOST_TEXT = 20,
	BOOST_ICON = 19,
	RIGHT = 12,
	-- The amount's and the word's middles off the middle of the room over the bar.
	UPPER = -10,
	LOWER = 11,
	-- A row under this height (eight prizes, or a boost named under seven) keeps its words' size and closes them up,
	-- its bar nearer its foot: this much off UPPER and LOWER, and that foot.
	SHORT = 60,
	SHORT_CLOSER = 1,
	SHORT_FOOT = 4,
	-- What the card's lit top edge takes of that room.
	LIP = 4,
	BAR = 6,
	BAR_SIDE = 11,
	BAR_FOOT = 7,
	CORNER = 6,
	-- The faces, each among the baked (Components.Card): the best prize's fuller of its colour.
	TINT = 0.3,
	EDGE = 2,
	TOP_TINT = 0.95,
	-- And its bar paler than its face, by this share of white.
	TOP_BAR = 0.55,
	-- The boost's name under the rows: its room and its tag.
	FOOT = 40,
	FOOT_TAG = 30,
	-- How see-through a row's glow is at rest, the best prize's, and how much its win and the hand light it.
	GLOW = 0.92,
	TOP_GLOW = 0.35,
	GLOW_WON = 0.75,
	GLOW_HAND = 0.3,
})

-- A panel this wide lays its rows out Roomy; a narrower one (Slim) keeps every word and gives up a little of the room
-- round them.
local ROOMY = 264
type TFit = { SIDE: number, PICTURE: number, PICTURE_X: number, TEXT_X: number, PERCENT_TEXT: number }
local Roomy: TFit = table.freeze({ SIDE = 16, PICTURE = 34, PICTURE_X = 30, TEXT_X = 56, PERCENT_TEXT = 27 })
local Slim: TFit = table.freeze({ SIDE = 11, PICTURE = 30, PICTURE_X = 25, TEXT_X = 47, PERCENT_TEXT = 24 })

-- A win answered by its row, in seconds from the landing, as the reel's own card does: it punches, flashes and throws
-- one ring, then stays lit while the prize flies.
local Won = table.freeze({
	PUNCH = 0.09,
	PUNCH_IN = 0.06,
	PUNCH_OUT = 0.42,
	FLASH = 0.34,
	FLASH_STRENGTH = 0.75,
	RING = 0.5,
	RING_REACH = 16,
	RING_LINE = 3,
	HOLD = 1.8,
	OUT = 0.4,
	SHEEN = 0.7,
	-- The white outline it holds, and how dark the rows that did not win stand meanwhile, as the reel's cards step back.
	LINE = 2,
	DIM = 0.5,
	DIM_IN = 0.15,
})
-- How long a win's light lasts: Deal's clock has to run that long past it.
local WON_SECONDS = Won.HOLD + Won.OUT

export type TOutcome = {
	Text: string,
	Accent: Color3,
	-- Ink letters on a bright accent, as Components.Tag's.
	IsInk: boolean?,
	-- Its chance against the others', any scale.
	Share: () -> number,
	-- What its row says in place of a chance of 0 ("ALL OWNED"); nil for 0.0%.
	Gone: string?,
	-- A prize's row: its picture (EIcons), Text its amount ("2,500"), and the word under it (GEMS).
	Picture: string?,
	Word: string?,
	-- The best prize: its row lit and glowing.
	IsTop: boolean?,
	-- How many times as likely a paid boost makes it now (1: not at all).
	Boost: (() -> number)?,
	-- When it was last won, on Deal's clock; nil when it was not.
	WonAt: (() -> number?)?,
}

export type TDeal = {
	Now: () -> number,
	IsOpen: () -> boolean,
	-- Seconds since the screen opened or shut, and how long after it the panel starts.
	Elapsed: () -> number,
	Delay: number,
}

-- What a prize's row reads of its panel.
type TPanel = {
	Deal: TDeal?,
	-- A row's height in px.
	Height: () -> number,
	Fit: () -> TFit,
	-- How much any row answers a win now, 0 to 1.
	Answered: () -> number,
}

-- Each share as tenths of a percent, adding up to 1000 (nothing when every share is 0).
function OddsPanel.Tenths(shares: { number }): { number }
	local total = 0
	for _, share in shares do
		total += share
	end
	local tenths = table.create(#shares, 0)
	if total <= 0 then return tenths end

	local left = 1000
	local byRest = table.create(#shares)
	for index, share in shares do
		local exact = share / total * 1000
		tenths[index] = math.floor(exact)
		left -= tenths[index]
		byRest[index] = { Index = index, Rest = exact - tenths[index] }
	end
	table.sort(byRest, function(a, b)
		if a.Rest ~= b.Rest then return a.Rest > b.Rest end
		return a.Index < b.Index
	end)
	for place = 1, left do
		tenths[byRest[place].Index] += 1
	end

	return tenths
end

local function one(): number
	return 1
end

-- A chance's bar: its track, edged on a bare panel (a card's own face sets it off), and the fill as long as its share.
local function bar(accent: Color3, share: () -> number, hasEdge: boolean, props: { [any]: any }): Frame
	return create("Frame")({
		Name = "Track",
		BackgroundColor3 = Look.TRACK,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		if hasEdge
			then create("UIStroke")({
				Color = Look.TRACK_EDGE,
				Thickness = 1,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			})
			else nil,
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromScale(share(), 1)
			end,
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ZIndex = 6,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		}),
		props,
	})
end

-- A prize's row: a card in a slot the panel places, grown about its middle as it is dealt, under the hand and as it is
-- won. `tenths` is its chance in tenths of a percent.
local function prizeRow(panel: TPanel, outcome: TOutcome, index: number, tenths: () -> number): Frame
	local deal, height, fit, answered = panel.Deal, panel.Height, panel.Fit, panel.Answered
	local accent = outcome.Accent
	local isTop = outcome.IsTop == true
	local hand = Hand.React("Operate")
	local dealAt = if deal then ScreenMotion.Deal(deal.Delay, index) else 0
	local dealt = if deal
		then derive(function(): number
			return ScreenMotion.Piece(deal.IsOpen(), deal.Elapsed(), dealAt)
		end)
		else one
	local counted = if deal
		then derive(function(): number
			return ScreenMotion.Count(deal.IsOpen(), deal.Elapsed(), dealAt)
		end)
		else one
	-- Seconds since it was won, held once its light is out; nil with no win.
	local won = derive(function(): number?
		local at = if deal and outcome.WonAt then outcome.WonAt() else nil
		if not at then return nil end
		return math.clamp((deal :: TDeal).Now() - at, 0, WON_SECONDS)
	end)
	local punch = derive(function(): number
		local since = won()
		if not since then return 0 end
		local up = Motion.Decelerate(math.clamp(since / Won.PUNCH_IN, 0, 1))
		return Won.PUNCH * up * (1 - Motion.Out(math.clamp((since - Won.PUNCH_IN) / Won.PUNCH_OUT, 0, 1)))
	end)
	-- Every row won stays lit until the last one's light is out, so none goes dark while reels still land.
	local lit = derive(function(): number
		return if won() then answered() else 0
	end)
	local flash = derive(function(): number
		local since = won()
		if not since then return 0 end
		return (1 - math.clamp(since / Won.FLASH, 0, 1)) ^ 2
	end)
	-- Stepped back while another row answers.
	local dim = derive(function(): number
		return if won() then 0 else Won.DIM * answered()
	end)
	local ring = derive(function(): number
		local since = won()
		return if since then math.clamp(since / Won.RING, 0, 1) else 0
	end)
	-- The light across it: the best prize's as it lands, any row's as it is won, and the hand's.
	local light = derive(function(): number
		local since = won()
		if since and since < Won.SHEEN then return since / Won.SHEEN end
		if not isTop or not deal or not deal.IsOpen() then return 1 end
		local timing = ScreenMotion.Timing
		return Motion.Progress(deal.Elapsed(), dealAt + timing.DEAL - timing.SHEEN_LEAD, timing.SHEEN)
	end)
	local share = function(): number
		return tenths() / 1000 * counted()
	end
	local boost = derive(function(): number
		return if outcome.Boost then outcome.Boost() else 1
	end)
	local isBoosted = derive(function(): boolean
		return boost() > 1
	end)
	local isShort = derive(function(): boolean
		return height() < Prize.SHORT
	end)
	local barFoot = derive(function(): number
		return if isShort() then Prize.SHORT_FOOT else Prize.BAR_FOOT
	end)
	-- The middle of the room over the bar, and of its two lines.
	local middle = derive(function(): number
		return math.round((height() - Prize.BAR - barFoot() + Prize.LIP) / 2)
	end)
	local upper = derive(function(): number
		return middle() + Prize.UPPER + (if isShort() then Prize.SHORT_CLOSER else 0)
	end)
	local lower = derive(function(): number
		return middle() + Prize.LOWER - (if isShort() then Prize.SHORT_CLOSER else 0)
	end)

	return create("Frame")({
		Name = `Slot{index}`,
		Position = function()
			return UDim2.fromOffset(fit().SIDE, Look.ROWS_Y + (index - 1) * (height() + Prize.GAP))
		end,
		Size = function()
			return UDim2.new(1, -2 * fit().SIDE, 0, height())
		end,
		BackgroundTransparency = 1,
		-- Over its neighbours while it is won, so the next row never cuts its ring and glow.
		ZIndex = function()
			return if lit() > 0 then 6 else 4
		end,
		Components.Button({
			Name = `Odds{index}`,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			-- Nothing to pick on a pad: the selection stays on SPIN and its count.
			Selectable = false,
			Visible = function()
				return dealt() > ScreenMotion.SHOWN_FROM
			end,
			Activated = hand.Commit,
			hand.Events,
			create("UIScale")({
				Scale = function()
					return dealt() * hand.Scale() + punch()
				end,
			}),
			create("Frame")({
				Name = "Ring",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = function()
					local grow = 2 * math.round(Won.RING_REACH * Motion.Out(ring()))
					return UDim2.new(1, grow, 1, grow)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					return ring() > 0 and ring() < 1
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
				create("UIStroke")({
					Color = accent,
					Thickness = function()
						return Won.RING_LINE * (1 - ring()) + 1
					end,
					Transparency = ring,
				}),
			}),
			Components.Card({
				Accent = accent,
				Tint = if isTop then Prize.TOP_TINT else Prize.TINT,
				Edge = Prize.EDGE,
				Wide = if isTop then nil else true,
				Glow = accent,
				GlowTransparency = function()
					local rest = if isTop then Prize.TOP_GLOW else Prize.GLOW
					return math.max(rest - Prize.GLOW_WON * lit() - Prize.GLOW_HAND * hand.Light(), 0)
				end,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Hand.WashLayer(hand, 5, Prize.CORNER),
				Components.Sheen(Hand.Sheen(hand, light), 5, 4),
				Components.Picture(outcome.Picture :: string, {
					Name = "Picture",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = function()
						return UDim2.fromOffset(fit().PICTURE_X, middle())
					end,
					Size = function()
						return Components.PictureBox(fit().PICTURE)
					end,
					ZIndex = 6,
				}),
				Lettered.Words({
					Name = "Amount",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(fit().TEXT_X, upper())
					end,
					Text = outcome.Text,
					IsVerbatim = true,
					Size = Prize.AMOUNT_TEXT,
					Color = accent,
					TextXAlignment = Enum.TextXAlignment.Left,
					ZIndex = 6,
				}),
				create("TextLabel")({
					Name = "Word",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = function()
						return UDim2.fromOffset(fit().TEXT_X, lower())
					end,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Prize.WORD_TEXT),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = Prize.WORD_TEXT,
					-- White on the best prize's full colour, where lavender is lost.
					TextColor3 = if isTop then Palette.White else Palette.Lavender,
					TextXAlignment = Enum.TextXAlignment.Left,
					Text = outcome.Word,
					ZIndex = 6,
				}),
				create("TextLabel")({
					Name = "Percent",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = function()
						return UDim2.new(1, -Prize.RIGHT, 0, if isBoosted() then upper() else middle())
					end,
					Size = UDim2.fromOffset(Look.PERCENT_WIDTH, Roomy.PERCENT_TEXT + 4),
					BackgroundTransparency = 1,
					FontFace = Font.Display,
					TextSize = function()
						return fit().PERCENT_TEXT
					end,
					TextXAlignment = Enum.TextXAlignment.Right,
					AutoLocalize = false,
					TextColor3 = function()
						return if isBoosted() then Palette.Green else Palette.White
					end,
					Text = function()
						return string.format("%.1f%%", math.round(tenths() * counted()) / 10)
					end,
					ZIndex = 6,
				}),
				-- What a paid boost does to it, in numbers, under its chance.
				create("Frame")({
					Name = "Boost",
					AnchorPoint = Vector2.new(1, 0.5),
					Position = function()
						return UDim2.new(1, -Prize.RIGHT, 0, lower())
					end,
					AutomaticSize = Enum.AutomaticSize.X,
					Size = UDim2.fromOffset(0, Prize.BOOST_TEXT),
					BackgroundTransparency = 1,
					Visible = isBoosted,
					ZIndex = 6,
					create("UIListLayout")({
						FillDirection = Enum.FillDirection.Horizontal,
						HorizontalAlignment = Enum.HorizontalAlignment.Right,
						VerticalAlignment = Enum.VerticalAlignment.Center,
						Padding = UDim.new(0, 5),
						SortOrder = Enum.SortOrder.LayoutOrder,
					}),
					Components.Picture(EIcons.Clover, {
						LayoutOrder = 1,
						Size = Components.PictureBox(Prize.BOOST_ICON),
						ZIndex = 6,
					}),
					create("TextLabel")({
						Name = "Times",
						LayoutOrder = 2,
						AutomaticSize = Enum.AutomaticSize.X,
						Size = UDim2.fromOffset(0, Prize.BOOST_TEXT),
						BackgroundTransparency = 1,
						FontFace = Font.Display,
						TextSize = Prize.BOOST_TEXT,
						TextColor3 = Palette.White,
						AutoLocalize = false,
						Text = function()
							return `{boost()}x`
						end,
						ZIndex = 6,
					}),
				}),
				bar(if isTop then accent:Lerp(Palette.White, Prize.TOP_BAR) else accent, share, false, {
					AnchorPoint = Vector2.new(0, 1),
					Position = function()
						return UDim2.new(0, Prize.BAR_SIDE, 1, -barFoot())
					end,
					Size = UDim2.new(1, -2 * Prize.BAR_SIDE, 0, Prize.BAR),
				}),
				create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 8,
					Visible = function()
						return flash() > 0.004
					end,
					BackgroundTransparency = function()
						return 1 - Won.FLASH_STRENGTH * flash()
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, Prize.CORNER) }),
				}),
				create("Frame")({
					Name = "Dim",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Color3.new(),
					BorderSizePixel = 0,
					ZIndex = 8,
					Visible = function()
						return dim() > 0.004
					end,
					BackgroundTransparency = function()
						return 1 - dim()
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, Prize.CORNER) }),
				}),
				create("Frame")({
					Name = "Line",
					Size = UDim2.fromScale(1, 1),
					BackgroundTransparency = 1,
					ZIndex = 9,
					Visible = function()
						return lit() > 0
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, Prize.CORNER) }),
					create("UIStroke")({
						Color = Palette.White,
						Thickness = Won.LINE,
						Transparency = function()
							return 1 - lit()
						end,
					}),
				}),
			}),
		}),
	})
end

-- `spec`: Title, Outcomes (best first), Width (a number or a source), Shown (0 to 1). For a panel of prizes: Deal, the
-- clock its rows are dealt in and won on; Height (px), shared out between its rows; Boost, the paid boost named under
-- them while its number is over 1. `props` places it; with no Height it is as tall as its rows.
function OddsPanel.Build(
	spec: {
		Title: string,
		Outcomes: { TOutcome },
		Width: number | () -> number,
		Shown: () -> number,
		Deal: TDeal?,
		Height: number?,
		Boost: { Word: string, Times: () -> number }?,
	},
	props: { [any]: any }
): Frame
	local tenths = derive(function(): { number }
		local shares = table.create(#spec.Outcomes)
		for index, outcome in spec.Outcomes do
			shares[index] = outcome.Share()
		end
		return OddsPanel.Tenths(shares)
	end)
	local deal, boost = spec.Deal, spec.Boost
	local isBoosted = derive(function(): boolean
		return boost ~= nil and boost.Times() > 1
	end)
	local width = spec.Width
	local fit = derive(function(): TFit
		return if (if type(width) == "function" then width() else width) >= ROOMY then Roomy else Slim
	end)
	-- A prize's row's height: the panel's, less its title and the boost's name, shared out.
	local prizeHeight = derive(function(): number
		local room = (spec.Height or 0) - Look.ROWS_Y - Look.BOTTOM - (if isBoosted() then Prize.FOOT else 0)
		return math.floor((room + Prize.GAP) / #spec.Outcomes) - Prize.GAP
	end)
	-- How much any row answers a win now: up at the first landing, held while there is one, down with the last's light.
	local answered = derive(function(): number
		if not deal then return 0 end
		local first, last = math.huge, -math.huge
		for _, outcome in spec.Outcomes do
			local at = if outcome.WonAt then outcome.WonAt() else nil
			if not at then continue end
			first = math.min(first, at)
			last = math.max(last, at)
		end
		if last == -math.huge then return 0 end
		local now = deal.Now()
		return Motion.Out(math.clamp((now - first) / Won.DIM_IN, 0, 1))
			* (1 - Motion.Out(math.clamp((now - last - Won.HOLD) / Won.OUT, 0, 1)))
	end)
	-- The boost's name comes in as the row after the last.
	local named = derive(function(): number
		if not deal then return 1 end
		return ScreenMotion.Piece(deal.IsOpen(), deal.Elapsed(), ScreenMotion.Deal(deal.Delay, #spec.Outcomes + 1))
	end)
	-- The boost's name, a tag at the panel's foot: `whose` is the fit it is worded for.
	local function footProps(name: string, whose: TFit): { [any]: any }
		return {
			Name = name,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, 0, 1, -Look.BOTTOM - Prize.FOOT_TAG / 2),
			Visible = function()
				return fit() == whose and isBoosted() and named() > ScreenMotion.SHOWN_FROM
			end,
			create("UIScale")({ Scale = named }),
		}
	end

	local panel: TPanel = { Deal = deal, Height = prizeHeight, Fit = fit, Answered = answered }
	local rows = {}
	for index, outcome in spec.Outcomes do
		if outcome.Picture then
			rows[index] = prizeRow(panel, outcome, index, function(): number
				return tenths()[index] or 0
			end)
			continue
		end

		local share = function(): number
			return (tenths()[index] or 0) / 1000
		end
		local isGone = derive(function(): boolean
			return outcome.Gone ~= nil and (tenths()[index] or 0) == 0
		end)
		rows[index] = create("Frame")({
			Name = `Odds{index}`,
			Position = UDim2.fromOffset(Look.PAD, Look.ROWS_Y + (index - 1) * Look.ROW),
			Size = UDim2.new(1, -2 * Look.PAD, 0, Look.ROW),
			BackgroundTransparency = 1,
			ZIndex = 4,
			Components.Tag({
				Accent = outcome.Accent,
				Text = outcome.Text,
				IsInk = outcome.IsInk,
				Width = Look.TAG_WIDTH,
				Height = Look.TAG_HEIGHT,
				TextSize = Look.TAG_TEXT,
				Transparency = function()
					return if isGone() then Look.GONE_FADE else 0
				end,
			}, {
				Name = "Outcome",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromScale(0, 0.5),
				ZIndex = 5,
			}),
			bar(outcome.Accent, share, true, {
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Look.BAR_X, 0.5, 0),
				Size = UDim2.new(1, -(Look.BAR_X + Look.PERCENT_WIDTH), 0, Look.BAR_HEIGHT),
				Visible = function()
					return not isGone()
				end,
			}),
			create("TextLabel")({
				Name = "Percent",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.fromScale(1, 0.5),
				Size = UDim2.new(1, -Look.BAR_X, 0, Look.PERCENT_TEXT + 6),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = function()
					return if isGone() then Look.GONE_TEXT else Look.PERCENT_TEXT
				end,
				TextXAlignment = Enum.TextXAlignment.Right,
				-- A percentage, or the words for an outcome no longer possible.
				AutoLocalize = false,
				TextColor3 = function()
					return if isGone() then Palette.Lavender else Palette.White
				end,
				Text = function()
					if isGone() then return Translate.T(outcome.Gone) end
					return string.format("%.1f%%", (tenths()[index] or 0) / 10)
				end,
				ZIndex = 5,
			}),
		})
	end

	local height = spec.Height or Look.ROWS_Y + #spec.Outcomes * Look.ROW + Look.BOTTOM
	-- Room round it in the group that fades it, which clips, for its brackets and glow.
	local margin = if deal then Look.MARGIN else 0
	local titleAt = if deal then deal.Delay + ScreenMotion.Timing.TITLE_DELAY else 0

	return create("Frame")({
		Name = "Odds",
		Size = if type(width) == "function"
			then function()
				return UDim2.fromOffset(width(), height)
			end
			else UDim2.fromOffset(width, height),
		BackgroundTransparency = 1,
		Visible = function()
			return spec.Shown() > 0.01
		end,
		props,
		Components.FadeGroup("Fade", spec.Shown, {
			Position = UDim2.fromOffset(-margin, -margin),
			Size = UDim2.new(1, 2 * margin, 1, 2 * margin),
		}, {
			Components.Panel({ GlowTransparency = 0.6, HasInsetLine = false, Brackets = true }, {
				Name = "Panel",
				Position = UDim2.fromOffset(margin, margin),
				Size = UDim2.new(1, -2 * margin, 1, -2 * margin),
				Heading.Title("Section", {
					Text = spec.Title,
					Slide = if deal
						then function(): number
							return ScreenMotion.Title(deal.IsOpen(), deal.Elapsed(), titleAt)
						end
						else nil,
					Shown = if deal
						then function(): number
							return if deal.IsOpen() then ScreenMotion.Shown(true, deal.Elapsed(), titleAt) else 1
						end
						else nil,
				}, {
					Position = UDim2.fromOffset(Look.PAD, Look.TITLE_MIDDLE),
				}),
				rows,
				if deal
					then Components.Sheen(function(): number
						return ScreenMotion.Landed(deal.IsOpen(), deal.Elapsed(), deal.Delay)
					end, 3, 0.5)
					else nil,
				if boost
					then Components.TagPair({
						Text = function(): string
							return `{boost.Times()}x`
						end,
						Kind = boost.Word,
						Accent = Palette.Green,
						IsInk = true,
						Height = Prize.FOOT_TAG,
						TextSize = Prize.BOOST_TEXT,
					}, footProps("Boosted", Roomy))
					else nil,
				-- With less room its name alone: the rows say by how much.
				if boost
					then Components.Tag({
						Text = boost.Word,
						Accent = Palette.Green,
						IsInk = true,
						Height = Prize.FOOT_TAG,
						TextSize = Prize.BOOST_TEXT,
						Pad = 8,
					}, footProps("BoostedName", Slim))
					else nil,
			}),
		}),
	}) :: Frame
end

return OddsPanel
