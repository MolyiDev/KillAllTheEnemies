--!nonstrict
-- What the box's screen is made of, in every part of it (Screen, Opening, Mythic, Path): an item's picture and its
-- white shape, a button with a price, the odds, the reveal, what something landing throws.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Hand = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Hand)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local OddsPanel = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.OddsPanel)
local Reveal = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Reveal)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local CENTRE = Vector2.new(0.5, 0.5)
local SOFT = "rbxassetid://131076345923453"

local Parts = {}

-- A picture is drawn this much over its box: its spikes reach past the piece.
Parts.WIDE = 1.12

-- `one`'s picture (an item, or a source of one), its box filled to its size: a piece lying down is drawn as big as one
-- standing.
function Parts.Picture(one: any, props: { [any]: any }): ImageLabel
	return Components.Picture(
		if type(one) == "function"
			then function()
				return one().Picture
			end
			else one.Picture,
		props
	)
end

-- Its white shape, without the spikes behind it (EIcons.<Picture>Shape).
function Parts.White(one: Types.TItem, props: { [any]: any }): ImageLabel
	local picture = Components.Picture(`{one.Picture}Shape`, props)
	picture.Name = "White"
	return picture
end

-- A chance as it is, so that all of them still add up to 100: two places only where one would not say it (4.45%).
function Parts.Chance(percent: number): string
	return if math.abs(percent * 10 - math.round(percent * 10)) < 1e-6
		then string.format("%.1f%%", percent)
		else string.format("%.2f%%", percent)
end

-- 1 at `at` falling to 0 over `seconds` on the clock `since`; 0 before it.
function Parts.Struck(since: number, at: number, seconds: number): number
	local t = since - at
	if t < 0 or t >= seconds then return 0 end
	local k = 1 - t / seconds
	return k * k
end

-- The clock `since` between `from` and `to`, still outside them: what only moves then costs nothing while it waits, and
-- nothing once it is over (vide runs only what read something that changed).
function Parts.Within(since: () -> number, from: number, to: number): () -> number
	return derive(function(): number
		return math.clamp(since(), from - 0.01, to)
	end)
end

-- 0 to 1 as something steps back over `seconds` from `at`, and comes again at `back`.
function Parts.Away(t: number, at: number, back: number, seconds: number): number
	return Motion.Out(Progress(t, at, seconds)) * (1 - Motion.Out(Progress(t, back, seconds)))
end

-- The rarities' chances in percent (UI/OddsPanel), as the black market's, for the `tiers` a box has.
function Parts.Odds(shares: () -> { [string]: number }, width: number, props: { [any]: any }, rows: { string }): Frame
	local outcomes = table.create(#rows)
	for index, tier in rows do
		local look = Theme.Rarities[tier]
		outcomes[index] = {
			Text = look.Text,
			Accent = look.Accent,
			IsInk = look.IsInk,
			Gone = "ALL YOURS",
			Share = function()
				return shares()[tier]
			end,
		}
	end
	return OddsPanel.Build({
		Title = "ODDS",
		Outcomes = outcomes,
		Width = width,
		Shown = function()
			return 1
		end,
	}, props)
end

-- A slab with a word and what it takes, grown about its middle by `Grown`.
function Parts.Button(
	spec: {
		Name: string,
		Word: string | () -> string,
		Kind: string,
		-- What stands after the word (Snacks.Price).
		After: { Instance }?,
		Center: Vector2,
		Size: Vector2,
		TextSize: number,
		Grown: () -> number,
		Pop: () -> number,
		ZIndex: number,
		Activated: () -> (),
	}
): TextButton
	local hand = Hand.React("Take")
	local color = Components.SlabColor(spec.Kind)
	return Components.Button({
		Name = spec.Name,
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
		Size = UDim2.fromOffset(spec.Size.X, spec.Size.Y),
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex,
		Visible = function()
			return spec.Grown() > 0.06
		end,
		Activated = function()
			hand.Commit()
			spec.Activated()
		end,
		hand.Events,
		create("UIScale")({
			Scale = function()
				return math.max(0.01, spec.Grown() * hand.Scale() * (1 + spec.Pop()))
			end,
		}),
		Components.Slab({ Kind = spec.Kind, Brackets = hand.Rise, GlowTransparency = 0.5 }, {
			Name = "Slab",
			Size = UDim2.fromScale(1, 1),
			create("Frame")({
				Name = "Row",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					HorizontalAlignment = Enum.HorizontalAlignment.Center,
					VerticalAlignment = Enum.VerticalAlignment.Center,
					Padding = UDim.new(0, 14),
					SortOrder = Enum.SortOrder.LayoutOrder,
				}),
				Lettered.Words({
					Name = "Word",
					LayoutOrder = 1,
					Text = spec.Word,
					Size = spec.TextSize,
					Color = color,
					ZIndex = 4,
				}),
				spec.After,
			}),
		}),
	}) :: TextButton
end

-- The game's one reveal (UI/Reveal) of `one`, out of `from` and home to `to`, on the clock `since` (seconds from the
-- press at `pressedAt`).
function Parts.Reveal(
	spec: {
		Item: Types.TItem,
		Since: () -> number,
		PressedAt: number,
		LeaveAt: number,
		From: Vector2,
		FromSize: number,
		To: Vector2,
		-- Over a set's, whose own dark, rays and words are BoxMythic's: nothing behind it and no caption.
		IsBare: boolean?,
		ToSize: number,
		Dark: number,
		-- What it says over the name and under it, in place of a new piece's.
		Caption: string?,
		Lines: { Reveal.TLine }?,
	}
): Frame
	local one = spec.Item
	local size = 600
	local shown = Reveal.Build({
		Clock = spec.Since,
		OpenedAt = spec.PressedAt,
		LeaveAt = spec.LeaveAt,
		Rarity = one.Rarity,
		Picture = one.Picture,
		White = `{one.Picture}Shape`,
		Caption = spec.Caption
			or if spec.IsBare then "" else Translate.F("NEW {kind}", { kind = Translate.T(one.Kind) }),
		Name = Translate.T(one.Name),
		Lines = spec.Lines or { { Text = Translate.T(one.Line), Color = Palette.White } },
		From = function()
			return spec.From
		end,
		To = function()
			return spec.To
		end,
		FromScale = spec.FromSize / size,
		ToScale = spec.ToSize / size,
		Middle = function()
			return Vector2.new(960, 470)
		end,
		Size = size,
		CaptionY = -308,
		CaptionSize = 40,
		NameY = if spec.IsBare then 322 else 300,
		NameSize = 92,
		LineY = if spec.IsBare then 400 else 380,
		LineSize = 34,
		LineGap = 52,
		MaxWidth = 1500,
		Dark = "Room",
		DarkAlpha = spec.Dark,
	})
	shown.ZIndex = 40
	return shown
end

-- What something landing throws: a soft light, `Rings` rings in a card's shape, `Chips` square chips against drag then
-- falling (Reveal's throw), all of it once at `At` on the clock `Since`.
function Parts.Burst(spec: {
	Since: () -> number,
	At: number,
	Center: Vector2,
	Size: number,
	Color: Color3,
	Chips: number,
	Rings: number,
	Glow: number,
	ZIndex: number,
	Seed: number?,
}): { Instance }
	local since = Parts.Within(spec.Since, spec.At, spec.At + 1.2)
	local random = Random.new(spec.Seed or 11)
	local center = UDim2.fromOffset(spec.Center.X, spec.Center.Y)
	local pieces: { Instance } = {
		create("ImageLabel")({
			Name = "Glow",
			AnchorPoint = CENTRE,
			Position = center,
			Size = UDim2.fromOffset(spec.Size * 3, spec.Size * 3),
			BackgroundTransparency = 1,
			Image = SOFT,
			ImageColor3 = spec.Color,
			ImageTransparency = function()
				return 1 - spec.Glow * Parts.Struck(since(), spec.At, 0.7)
			end,
			ZIndex = spec.ZIndex,
		}),
	}
	for index = 1, spec.Rings do
		local at = spec.At + 0.13 * (index - 1)
		local grown = function(): number
			return Progress(since(), at, 0.6)
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "Ring",
				AnchorPoint = CENTRE,
				Position = center,
				Size = function()
					local side = math.round(spec.Size * (0.6 + 1.05 * Motion.Decelerate(grown())))
					return UDim2.fromOffset(side, side)
				end,
				BackgroundTransparency = 1,
				Visible = function()
					local t = grown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex,
				create("UICorner")({ CornerRadius = UDim.new(0, 10) }),
				create("UIStroke")({
					Color = spec.Color:Lerp(Palette.White, 0.4),
					Thickness = 6,
					Transparency = grown,
				}),
			})
		)
	end
	for index = 1, spec.Chips do
		local angle = index * 2.39996 + random:NextNumber(-0.2, 0.2)
		local reach = random:NextNumber(0.5, 0.98)
		local side = random:NextInteger(3, 7) * 0.007 * spec.Size
		local late = random:NextNumber(0, 0.1)
		local pick = random:NextNumber()
		local flown = function(): number
			return Progress(since(), spec.At + late, 0.95)
		end
		table.insert(
			pieces,
			create("Frame")({
				Name = "Chip",
				AnchorPoint = CENTRE,
				Position = function()
					local t = flown()
					local out = spec.Size * (1 - math.exp(-5 * t))
					return UDim2.fromOffset(
						math.round(spec.Center.X + math.cos(angle) * reach * out),
						math.round(spec.Center.Y + math.sin(angle) * reach * 0.82 * out + 0.44 * spec.Size * t * t)
					)
				end,
				Size = function()
					local px = math.round(side * (1 - flown() ^ 3))
					return UDim2.fromOffset(px, px)
				end,
				BackgroundColor3 = if pick < 0.5 then spec.Color elseif pick < 0.8 then Palette.White else Palette.Gold,
				BorderSizePixel = 0,
				Visible = function()
					local t = flown()
					return t > 0 and t < 1
				end,
				ZIndex = spec.ZIndex + 1,
			})
		)
	end
	return pieces
end

return table.freeze(Parts)
