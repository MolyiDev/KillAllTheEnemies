--!nonstrict
-- What a paid random prize can turn out to be, every outcome with its chance, beside whatever sells it: a glass panel
-- with a row an outcome (its tag, a bar as long as its chance, its percent), best first. An outcome that
-- cannot come keeps its row and says why, so no rarity looks forgotten. Roblox asks for every outcome's
-- odds before a purchase, adding up to 100%: the percents are tenths that always do, what rounding down leaves going to
-- the largest remainders. One look wherever odds are shown.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Heading = require(script.Parent.Heading)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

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
	-- A stat bar's (StatParts).
	TRACK = Color3.fromRGB(8, 6, 18),
	TRACK_EDGE = Color3.fromRGB(70, 58, 110),
})

export type TOutcome = {
	Text: string,
	Accent: Color3,
	-- Ink letters on a bright accent, as Components.Tag's.
	IsInk: boolean?,
	-- Its chance against the others', any scale.
	Share: () -> number,
	-- What its row says in place of a chance of 0 ("ALL OWNED"); nil for 0.0%.
	Gone: string?,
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

-- `spec`: Title, Outcomes (best first), Width, Shown (0 to 1). `props` places it; its height is its rows'.
function OddsPanel.Build(
	spec: {
		Title: string,
		Outcomes: { TOutcome },
		Width: number,
		Shown: () -> number,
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
	local rows = {}
	for index, outcome in spec.Outcomes do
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
			create("Frame")({
				Name = "Track",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Look.BAR_X, 0.5, 0),
				Size = UDim2.new(1, -(Look.BAR_X + Look.PERCENT_WIDTH), 0, Look.BAR_HEIGHT),
				BackgroundColor3 = Look.TRACK,
				BorderSizePixel = 0,
				ZIndex = 5,
				Visible = function()
					return not isGone()
				end,
				create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				create("UIStroke")({
					Color = Look.TRACK_EDGE,
					Thickness = 1,
					BorderStrokePosition = Enum.BorderStrokePosition.Inner,
				}),
				create("Frame")({
					Name = "Fill",
					Size = function()
						return UDim2.fromScale(share(), 1)
					end,
					BackgroundColor3 = outcome.Accent,
					BorderSizePixel = 0,
					ZIndex = 6,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
				}),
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

	return create("Frame")({
		Name = "Odds",
		Size = UDim2.fromOffset(spec.Width, Look.ROWS_Y + #spec.Outcomes * Look.ROW + Look.BOTTOM),
		BackgroundTransparency = 1,
		Visible = function()
			return spec.Shown() > 0.01
		end,
		props,
		Components.FadeGroup("Fade", spec.Shown, { Size = UDim2.fromScale(1, 1) }, {
			Components.Panel({ GlowTransparency = 0.6, HasInsetLine = false, Brackets = true }, {
				Name = "Panel",
				Size = UDim2.fromScale(1, 1),
				Heading.Title("Section", { Text = spec.Title }, {
					Position = UDim2.fromOffset(Look.PAD, Look.TITLE_MIDDLE),
				}),
				rows,
			}),
		}),
	}) :: Frame
end

return OddsPanel
