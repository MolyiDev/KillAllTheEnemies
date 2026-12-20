--!nonstrict
-- What a price in shards looks like beside its Gems (DetailParts.Cost, the last two levels of a weapon or an ability):
-- a cell for each type, its shard in the type's colour, the type's word, held / asked, and the cell itself filling in
-- that colour with how much of it is in. A type short of its price keeps its gap open, so what is missing is seen
-- before it is read.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

-- In px at 1080, from the cost block's corner.
local Look = table.freeze({
	LEFT = 242,
	RIGHT = 8,
	CORNER = 4,
	-- Two types: a row each. One type: one cell as tall as both, laid out as the Gems are (amount over YOU HAVE).
	ROWS = table.freeze({ Vector2.new(6, 39), Vector2.new(51, 39) }),
	SINGLE = Vector2.new(6, 84),
	-- The shard: its picture's longer side and its middle from the cell's left.
	ROW_SHARD = 28,
	ROW_SHARD_X = 19,
	ROW_WORD_X = 36,
	ROW_WORD = 20,
	ROW_COUNT = 20,
	ROW_COUNT_WIDTH = 120,
	ROW_PAD = 8,
	SINGLE_SHARD = 52,
	SINGLE_SHARD_X = 36,
	SINGLE_X = 74,
	SINGLE_AMOUNT = 34,
	SINGLE_WORD = 20,
	SINGLE_HAVE = 20,
	-- The cell: its dark floor, how strong its fill is at its start and at its head, and the edge of a full one and of
	-- one still short, whose gap would be lost in the block without it.
	FLOOR = 0.45,
	FILL_FROM = 0.16,
	FILL_HEAD = 0.36,
	EDGE = 0.55,
	EDGE_SHORT = 0.24,
	-- A refusal on a type that is short: a white flash (the house's pink is Magic's own colour), its shard shaking this
	-- many degrees and its count swelling.
	REFUSED_WASH = 0.5,
	REFUSED_TILT = 18,
	REFUSED_SWELL = 0.22,
})

local Timing = table.freeze({
	-- A cell slides in from this far right as the price first asks for shards, the second this far behind the first (of
	-- the whole way in).
	SLIDE = 34,
	STAGGER = 0.25,
	-- Not before the Gems have made this much of their room: their price and MAX LEVEL stand where the cells do.
	ROOM = 0.4,
	-- The fill and the count running down as the shards are spent.
	FILL = 0.4,
	-- The shard struck as its own leave it.
	KICK = 0.34,
	KICK_PERIOD = 0.28,
	KICK_DAMPING = 0.5,
})

export type TSpec = {
	-- The block's width, and how many types its prices ask for (1 or 2), fixed for a screen.
	Width: number,
	Types: number,
	-- What the next level asks for, nil for none, and the shards of a type left to pay it with.
	Costs: () -> { ShardsCore.TCost }?,
	Held: (shardId: number) -> number,
	-- 0 away to 1 in place, and a refusal's flash (1 to 0).
	Shown: () -> number,
	Refused: () -> number,
}

local ShardParts = {}

-- A count in the room a row has: whole to 999, then 1.2K, then 1.2M (1K and 1M when `isWhole`, beside EXPLOSIVE).
-- Rounded down, so it never shows more than is held.
function ShardParts.Count(amount: number, isWhole: boolean?): string
	if amount < 1000 then return tostring(math.floor(amount)) end
	local unit, size = "K", 1000
	if amount >= 1000000 then
		unit, size = "M", 1000000
	end
	if isWhole then return `{amount // size}{unit}` end
	return string.format("%.1f%s", math.floor(amount / size * 10) / 10, unit)
end

-- The middle of cell `index`'s shard out of `types`, from the block's corner: what is paid flies out of it.
function ShardParts.ShardAt(types: number, index: number): Vector2
	local at = if types == 1 then Look.SINGLE else Look.ROWS[index]
	return Vector2.new(Look.LEFT + (if types == 1 then Look.SINGLE_SHARD_X else Look.ROW_SHARD_X), at.X + at.Y / 2)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Center,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

local function cell(spec: TSpec, index: number): Frame
	local isSingle = spec.Types == 1
	local at = if isSingle then Look.SINGLE else Look.ROWS[index]
	-- The last price it showed, so a cell leaving (the top level bought) goes as it was rather than blank.
	local last: ShardsCore.TCost? = nil
	local cost = derive(function(): ShardsCore.TCost?
		local costs = spec.Costs()
		local now = if costs then costs[index] else nil
		last = now or last
		return last
	end)
	-- Kept too as it leaves: what the last level took is not shown missing from a price nobody pays again.
	local lastLeft = 0
	local held = derive(function(): number
		local current = cost()
		if current and spec.Costs() then lastLeft = math.max(spec.Held(current.Shard.Id), 0) end
		return lastLeft
	end)
	local amount = derive(function(): number
		local current = cost()
		return if current then current.Amount else 1
	end)
	local color = derive(function(): Color3
		local current = cost()
		return if current then current.Shard.Color else Palette.White
	end)
	local word = derive(function(): string
		local current = cost()
		return if current then PotionsCore.ShardWord(current.Shard) else ""
	end)
	local isEnough = derive(function(): boolean
		return held() >= amount()
	end)
	local share = derive(function(): number
		return math.clamp(held() / amount(), 0, 1)
	end)
	local filled = Hand.Spring(share, Timing.FILL)
	local count = Hand.Spring(held, Timing.FILL)
	local counted = derive(function(): string
		return ShardParts.Count(math.round(count()), not isSingle)
	end)
	-- Only a type that is short answers a refusal: what is missing is what flashes.
	local refused = derive(function(): number
		return if isEnough() then 0 else spec.Refused()
	end)
	local shown = derive(function(): number
		local late = Timing.ROOM + Timing.STAGGER * (index - 1)
		return math.clamp((spec.Shown() - late) / (1 - late), 0, 1)
	end)
	local textShown = function(): number
		return 1 - shown()
	end
	-- What is held swells as a press is refused for it, from where its words are anchored.
	local function swell(): UIScale
		return create("UIScale")({
			Scale = function()
				return 1 + Look.REFUSED_SWELL * Motion.Bump(1 - refused())
			end,
		})
	end

	-- Struck as its shards are spent: less of the same type than a moment ago. Another type's are shown as they are, not
	-- rolled to from the last one's.
	local kick, strike = Hand.Kick(Timing.KICK_PERIOD, Timing.KICK_DAMPING)
	local lastHeld, lastShard = nil, nil
	vide.effect(function()
		local now, current = held(), cost()
		local shard = if current then current.Shard.Id else nil
		vide.untrack(function()
			if shard ~= lastShard then
				filled(share())
				count(now)
			elseif lastHeld and now < lastHeld then
				strike(Timing.KICK)
			end
			lastHeld, lastShard = now, shard
		end)
	end)

	local words
	if isSingle then
		words = {
			label({
				Name = "Amount",
				Position = UDim2.fromOffset(Look.SINGLE_X, 8),
				Size = UDim2.new(1, -Look.SINGLE_X, 0, Look.SINGLE_AMOUNT + 2),
				TextSize = Look.SINGLE_AMOUNT,
				RichText = true,
				AutoLocalize = false,
				TextColor3 = function()
					return color():Lerp(Palette.White, 0.25 + 0.75 * refused())
				end,
				TextTransparency = textShown,
				Text = function()
					return Translate.F(
						"{amount} <font size='{size}'>{shards}</font>",
						{ amount = amount(), size = Look.SINGLE_WORD, shards = Translate.T(word()) }
					)
				end,
			}),
			label({
				Name = "Have",
				Position = UDim2.fromOffset(Look.SINGLE_X, 50 + (Look.SINGLE_HAVE + 4) / 2),
				Size = UDim2.new(1, -Look.SINGLE_X, 0, Look.SINGLE_HAVE + 4),
				FontFace = Font.DisplayBold,
				TextSize = Look.SINGLE_HAVE,
				AutoLocalize = false,
				AnchorPoint = Vector2.new(0, 0.5),
				TextColor3 = function()
					return Palette.Lavender:Lerp(Palette.White, refused())
				end,
				TextTransparency = textShown,
				Text = function()
					return Translate.F("YOU HAVE {held}", { held = counted() })
				end,
				swell(),
			}),
		}
	else
		words = {
			label({
				Name = "Kind",
				Position = UDim2.fromOffset(Look.ROW_WORD_X, 0),
				Size = UDim2.new(1, -Look.ROW_WORD_X, 1, 0),
				FontFace = Font.DisplayBold,
				TextSize = Look.ROW_WORD,
				TextTransparency = textShown,
				Text = word,
			}),
			label({
				Name = "Count",
				AnchorPoint = Vector2.new(1, 0.5),
				Position = UDim2.new(1, -Look.ROW_PAD, 0.5, 0),
				Size = UDim2.new(0, Look.ROW_COUNT_WIDTH, 1, 0),
				TextSize = Look.ROW_COUNT,
				TextXAlignment = Enum.TextXAlignment.Right,
				RichText = true,
				AutoLocalize = false,
				TextColor3 = function()
					return if isEnough() then Palette.Green else Palette.White
				end,
				TextTransparency = textShown,
				Text = function()
					return `{counted()}<font transparency="0.25">/{amount()}</font>`
				end,
				swell(),
			}),
		}
	end

	return create("Frame")({
		Name = `Shards{index}`,
		Position = function()
			return UDim2.fromOffset(Look.LEFT + math.round(Timing.SLIDE * (1 - shown())), at.X)
		end,
		Size = UDim2.fromOffset(spec.Width - Look.LEFT - Look.RIGHT, at.Y),
		BackgroundColor3 = Palette.Ink,
		BackgroundTransparency = function()
			return 1 - Look.FLOOR * shown()
		end,
		BorderSizePixel = 0,
		Visible = function(): boolean
			return shown() > 0.002
		end,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
		-- How much of it is in, brightest at its head.
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromScale(filled(), 1)
			end,
			BackgroundColor3 = color,
			BackgroundTransparency = textShown,
			BorderSizePixel = 0,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
			create("UIGradient")({
				Transparency = NumberSequence.new(1 - Look.FILL_FROM, 1 - Look.FILL_HEAD),
			}),
		}),
		create("Frame")({
			Name = "Refused",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.White,
			BackgroundTransparency = function()
				return 1 - Look.REFUSED_WASH * refused()
			end,
			BorderSizePixel = 0,
			Visible = function(): boolean
				return refused() > 0.002
			end,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
		}),
		create("UIStroke")({
			Name = "Edge",
			Color = color,
			Thickness = 2,
			Transparency = function()
				return 1 - (if isEnough() then Look.EDGE else Look.EDGE_SHORT) * shown()
			end,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),
		Components.Picture(function(): string
			local current = cost()
			return if current then current.Shard.Icon else EIcons.Shard
		end, {
			Name = "Shard",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, if isSingle then Look.SINGLE_SHARD_X else Look.ROW_SHARD_X, 0.5, 0),
			Size = Components.PictureBox(if isSingle then Look.SINGLE_SHARD else Look.ROW_SHARD),

			ImageTransparency = textShown,
			Rotation = function()
				return Look.REFUSED_TILT * Motion.Swing(1 - refused())
			end,
			ZIndex = 6,
			create("UIScale")({
				Scale = function()
					return 1 + kick()
				end,
			}),
		}),
		words,
	})
end

-- The cells, in a frame as big as the block that cuts them off at its edges as they slide.
function ShardParts.Cells(spec: TSpec): Frame
	local cells = table.create(spec.Types)
	for index = 1, spec.Types do
		cells[index] = cell(spec, index)
	end

	return create("Frame")({
		Name = "Shards",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ClipsDescendants = true,
		ZIndex = 4,
		cells,
	})
end

return ShardParts
