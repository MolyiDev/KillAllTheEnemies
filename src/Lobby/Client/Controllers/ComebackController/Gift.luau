--!nonstrict
-- The gift on the WELCOME BACK screen: each prize spat out of GOOBER's screen onto a card of its own, and, once taken,
-- on its way to where it is kept (the Gems fly by themselves: UI/GemPayout, out of the picture marked).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Lettered = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Lettered)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Timing = require(script.Parent.Timing)
local burstPieces = require(script.Parent.Parent.Parent.Utils.burstPieces)
local Types = require(script.Parent.Types)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Progress = Motion.Progress
local Open = Timing.Open
local Taken = Timing.Taken
local CENTRE = Vector2.new(0.5, 0.5)

-- A card's plate, and where its picture stands from its middle.
local HEADER = 48
local PICTURE_AT = Vector2.new(0, HEADER / 2 - 34)
-- From one card's middle to the next's.
local STEP = 363

local Gift = {}

export type TSpec = {
	Prizes: { Types.TPrizeCard },
	Open: () -> number,
	Taken: () -> number,
	-- The row's middle, a card's size and its picture's.
	Center: Vector2,
	Size: Vector2,
	Picture: number,
	-- His mouth.
	From: Vector2,
	-- Where a prize that is not Gems is kept, on the page.
	KeptAt: (kind: string) -> Vector2,
	MarkGems: (GuiObject) -> (),
}

-- One prize on a card as the daily rewards draw a day: its kind on the plate, its picture on a sunburst, its count big.
-- It grows in place from `BornAt`, struck white and counting as it lands.
local function card(
	spec: {
		Prize: Types.TPrizeCard,
		Center: Vector2,
		Size: Vector2,
		Picture: number,
		Since: () -> number,
		BornAt: number,
		-- Its prize leaves it at `FoldAt` on this clock, and the card folds up after it.
		FoldSince: () -> number,
		FoldAt: number,
		Mark: ((GuiObject) -> ())?,
	}
): Frame
	local prize, size, since = spec.Prize, spec.Size, spec.Since
	local accent = prize.Accent
	local at = Vector2.new(size.X / 2, size.Y / 2) + PICTURE_AT
	local flash = derive(function(): number
		return Timing.Struck(since(), spec.BornAt, 0.34)
	end)
	local function folded(late: number, seconds: number): number
		return Progress(spec.FoldSince(), spec.FoldAt + late, seconds)
	end

	return create("Frame")({
		Name = "Gift",
		AnchorPoint = CENTRE,
		Position = UDim2.fromOffset(spec.Center.X, spec.Center.Y),
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Visible = function()
			return since() > spec.BornAt and folded(0.1, 0.24) < 1
		end,
		create("UIScale")({
			Scale = function()
				-- Squeezed as its prize gathers itself, sprung as it leaves, then gone.
				local squeezed = 0.07 * Motion.Bump(folded(-0.12, 0.16)) - 0.08 * Motion.Bump(folded(0, 0.14))
				local gone = 1 - Motion.InBack(folded(0.1, 0.24))
				return math.max(0.01, Timing.Pop(since(), spec.BornAt, 0.34) * (1 - squeezed) * gone)
			end,
		}),
		Components.Card({
			Accent = accent,
			Tint = 0.35,
			Header = HEADER,
			Brackets = true,
			GlowTransparency = function()
				return 0.62 - 0.4 * flash()
			end,
		}, { Name = "Card", Size = UDim2.fromScale(1, 1) }),
		create("Frame")({
			Name = "Art",
			Position = UDim2.fromOffset(4, HEADER + 4),
			Size = UDim2.fromOffset(size.X - 8, size.Y - HEADER - 8),
			BackgroundTransparency = 1,
			ClipsDescendants = true,
			ZIndex = 2,
			burstPieces.Rays(at - Vector2.new(4, HEADER + 4), size.X * 1.5, accent, 1),
		}),
		Lettered.Words({
			Name = "Kind",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(size.X / 2, HEADER / 2 + 3),
			Text = prize.Word,
			Size = 28,
			Color = accent,
			MaxWidth = size.X - 30,
			ZIndex = 4,
		}),
		Components.Picture(prize.Picture, {
			Name = "Picture",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(at.X, at.Y),
			Size = Components.PictureBox(spec.Picture * prize.Share),
			ZIndex = 4,
			Visible = function()
				return folded(0, 0.01) == 0
			end,
			create("UIScale")({
				Scale = function()
					return 1 + 0.3 * Timing.Struck(since(), spec.BornAt + 0.06, 0.4)
				end,
			}),
			vide.action(function(instance: Instance)
				if spec.Mark then spec.Mark(instance :: GuiObject) end
			end),
		}),
		Lettered.Words({
			Name = "Count",
			AnchorPoint = CENTRE,
			Position = UDim2.fromOffset(size.X / 2, size.Y - 46),
			Text = function()
				local t = Motion.Out(Progress(since(), spec.BornAt + 0.08, 0.45))
				return Components.Commas(math.max(1, math.round(prize.Amount * t)))
			end,
			IsVerbatim = true,
			Size = 62,
			Color = prize.Color,
			ZIndex = 5,
		}),
		create("Frame")({
			Name = "Flash",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BorderSizePixel = 0,
			ZIndex = 7,
			Visible = function()
				return flash() > 0.01
			end,
			BackgroundTransparency = function()
				return 1 - 0.85 * flash()
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 5) }),
		}),
	})
end

-- A prize out of his screen, small and fast, in a bow onto its card at `to`.
local function spat(
	open: () -> number,
	index: number,
	prize: Types.TPrizeCard,
	from: Vector2,
	to: Vector2,
	size: number
): ImageLabel
	local flown = derive(function(): number
		return Progress(open(), Timing.PrizeLands(index) - Open.FLIGHT, Open.FLIGHT)
	end)

	return Components.Picture(prize.Picture, {
		Name = "Spat",
		AnchorPoint = CENTRE,
		Position = function()
			local t = flown()
			local at = from:Lerp(to, Motion.Out(t))
			return UDim2.fromOffset(math.round(at.X), math.round(at.Y - 110 * math.sin(math.pi * t)))
		end,
		Size = Components.PictureBox(size * prize.Share),
		Rotation = function()
			return -200 * (1 - Motion.Out(flown()))
		end,
		Visible = function()
			local t = flown()
			return t > 0 and t < 1
		end,
		ZIndex = 9,
		create("UIScale")({
			Scale = function()
				local t = flown()
				return 0.25 + 0.75 * t + 0.6 * math.sin(math.pi * t)
			end,
		}),
	})
end

-- A prize on its way from its card to where it is kept in the lobby: up off the card, over in a bow, small as it lands.
local function kept(
	taken: () -> number,
	prize: Types.TPrizeCard,
	from: Vector2,
	to: () -> Vector2,
	size: number
): ImageLabel
	local flown = derive(function(): number
		return Progress(taken(), Timing.PrizeLeaves(prize.Kind), Taken.GO)
	end)

	return Components.Picture(prize.Picture, {
		Name = "Kept",
		AnchorPoint = CENTRE,
		Position = function()
			local t = flown()
			-- Out of sight, it asks nobody where it goes: that is a search of the lobby.
			if t <= 0 or t >= 1 then return UDim2.fromOffset(from.X, from.Y) end
			local rise = 90 * Motion.Out(math.min(1, t / 0.35))
			local way = from:Lerp(to() + Vector2.new(0, 90), t * t * (3 - 2 * t))
			return UDim2.fromOffset(math.round(way.X), math.round(way.Y - rise - 60 * math.sin(math.pi * t)))
		end,
		Size = Components.PictureBox(size * prize.Share),
		Rotation = function()
			return (if prize.Kind == "Spins" then 540 else -20) * Motion.Accelerate(flown())
		end,
		Visible = function()
			local t = flown()
			return t > 0 and t < 1
		end,
		ZIndex = 14,
		create("UIScale")({
			Scale = function()
				local t = flown()
				return 1 + 0.45 * Motion.Bump(math.min(1, t * 1.6)) - 0.55 * t * t
			end,
		}),
	})
end

-- The row's cards and what flies onto them, and, apart (over the page as it fades), what leaves them.
function Gift.Build(spec: TSpec): ({ any }, { any })
	local open, taken = spec.Open, spec.Taken
	local count = #spec.Prizes
	-- One prize alone (all of it Gems) takes the row's width.
	local size = if count == 1 then Vector2.new(2 * STEP + spec.Size.X, spec.Size.Y) else spec.Size
	local row: { any }, leaving: { any } = {}, {}
	for index, prize in spec.Prizes do
		local center = spec.Center + Vector2.new((index - (count + 1) / 2) * STEP, 0)
		local pictureAt = center + PICTURE_AT
		local isGems = prize.Kind == "Gems"
		table.insert(
			row,
			card({
				Prize = prize,
				Center = center,
				Size = size,
				Picture = spec.Picture,
				Since = open,
				BornAt = Timing.PrizeLands(index),
				FoldSince = taken,
				FoldAt = Timing.PrizeLeaves(prize.Kind),
				Mark = if isGems then spec.MarkGems else nil,
			})
		)
		table.insert(row, spat(open, index, prize, spec.From, pictureAt, spec.Picture))
		table.insert(
			row,
			burstPieces.Burst({
				Since = open,
				At = Timing.PrizeLands(index),
				Center = center,
				Size = 250,
				Color = prize.Accent,
				Chips = 12,
				Glow = 0.45,
				ZIndex = 4,
				Seed = index,
			})
		)
		-- Let go: a puff of its colour.
		table.insert(
			row,
			burstPieces.Burst({
				Since = taken,
				At = Timing.PrizeLeaves(prize.Kind),
				Center = pictureAt,
				Size = 210,
				Color = prize.Accent,
				Chips = 14,
				Glow = 0.5,
				ZIndex = 8,
				Seed = index + 5,
			})
		)
		if isGems then continue end
		table.insert(
			leaving,
			kept(taken, prize, pictureAt, function(): Vector2
				return spec.KeptAt(prize.Kind)
			end, spec.Picture)
		)
	end

	return row, leaving
end

return table.freeze(Gift)
