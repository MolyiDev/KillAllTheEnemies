--!nonstrict
-- What a price in shards looks like beside its Gems (DetailParts.Cost, the last two levels of a weapon or an ability):
-- a plate of its own for each type, beside the Gems' plate and never in it, filling in the type's colour with how much
-- of it is in, so what is missing is a gap seen before it is read. Its words are the black market's cost row's: the
-- type's word in its colour, held in green or (short) gold, asked in lavender, all lettered.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local PotionsCore = require(ReplicatedStorage.GlobalShared.Core.PotionsCore)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

-- In px at 1080.
local Look = table.freeze({
	-- Between the Gems' plate and the shards', and between two types' plates. The two sides are as wide as each other.
	GAP = 10,
	-- The dark plate's own corner (Components.DarkPlate).
	CORNER = 5,
	-- A plate is drawn from this wide, as the block splits: under it its corners would cross.
	LEAST_WIDTH = 14,
	-- Each plate's top and height. Two types: a row each. One type: one plate as tall as the Gems', laid out as theirs
	-- is (amount over YOU HAVE).
	ROWS = table.freeze({ Vector2.new(0, 43), Vector2.new(53, 43) }),
	SINGLE = Vector2.new(0, 96),
	-- On each side of a count's slash: nearer, its ink is drawn over the digit beside it.
	SLASH_GAP = 3,
	-- The shard: its picture's longer side and its middle from the cell's left.
	ROW_SHARD = 28,
	ROW_SHARD_X = 19,
	ROW_WORD_X = 36,
	ROW_WORD = 20,
	ROW_COUNT = 22,
	ROW_PAD = 10,
	-- The least between a row's word and its count.
	ROW_GAP = 8,
	SINGLE_SHARD = 52,
	SINGLE_SHARD_X = 30,
	SINGLE_X = 58,
	SINGLE_PAD = 10,
	-- The amount and its word, and the least each is drawn at where a long word needs the room; their tops and YOU
	-- HAVE's are the Gems'.
	SINGLE_AMOUNT = 34,
	SINGLE_AMOUNT_LEAST = 24,
	SINGLE_AMOUNT_Y = 12,
	SINGLE_WORD = 20,
	SINGLE_WORD_GAP = 8,
	SINGLE_HAVE = 20,
	SINGLE_HAVE_Y = 58,
	-- How strong a plate's fill is at its start and at its head, and the edge of a full one and of one still short.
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
	-- The second type's words come in this far behind the first's (of the whole way in).
	STAGGER = 0.25,
	-- No words before the Gems have made this much of their room: the plates are too narrow for them.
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

-- Held / asked, lettered: held in `Color`, the rest in lavender. Pieces side by side, since one label takes one colour.
-- As wide as its words and as tall as its parent; `props` places it.
function ShardParts.HeldOfAsked(
	spec: {
		Size: number,
		Color: () -> Color3,
		Held: () -> string,
		Asked: string | () -> string,
		TextTransparency: () -> number,
		ZIndex: number,
	},
	props: { [any]: any }
): Frame
	local function piece(order: number, text: string | () -> string, color: Color3 | () -> Color3): Frame
		return Lettered.Words({
			LayoutOrder = order,
			Size = spec.Size,
			Color = color,
			TextTransparency = spec.TextTransparency,
			IsVerbatim = true,
			Text = text,
			ZIndex = spec.ZIndex,
		})
	end

	return create("Frame")({
		Name = "Count",
		Size = UDim2.fromScale(0, 1),
		AutomaticSize = Enum.AutomaticSize.X,
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Look.SLASH_GAP),
		}),
		piece(1, spec.Held, spec.Color),
		piece(2, "/", Palette.Lavender),
		piece(3, spec.Asked, Palette.Lavender),
		props,
	})
end

-- How wide HeldOfAsked draws, for the room its row leaves the word beside it. Hand it what is held, not the count
-- rolling to it, or the word is measured and fitted again at every step.
function ShardParts.HeldOfAskedWidth(held: string, asked: string, size: number): number
	return TextFit.Width(`{held}/{asked}`, size) + 2 * Look.SLASH_GAP
end

-- How wide a side is of a block `width` wide once it is split: the Gems' plate, and the shards' beside it.
function ShardParts.SideWidth(width: number): number
	return math.floor((width - Look.GAP) / 2)
end

-- The Gems' plate's width, `split` (0 whole, 1 made room) of the way to its side. In whole px: two plates move by it.
function ShardParts.GemsWidth(width: number, split: number): number
	return math.round(Motion.Lerp(width, ShardParts.SideWidth(width), math.clamp(split, 0, 1)))
end

-- The middle of plate `index`'s shard out of `types`, from the corner of a block `width` wide: what is paid flies out
-- of it.
function ShardParts.ShardAt(width: number, types: number, index: number): Vector2
	local at = if types == 1 then Look.SINGLE else Look.ROWS[index]
	return Vector2.new(
		ShardParts.SideWidth(width) + Look.GAP + (if types == 1 then Look.SINGLE_SHARD_X else Look.ROW_SHARD_X),
		at.X + at.Y / 2
	)
end

local function cell(spec: TSpec, index: number): Frame
	local isSingle = spec.Types == 1
	local at = if isSingle then Look.SINGLE else Look.ROWS[index]
	local sideWidth = spec.Width - ShardParts.SideWidth(spec.Width) - Look.GAP
	-- It opens from the block's right edge as the Gems' plate draws back, always a gap from it.
	local left = derive(function(): number
		return ShardParts.GemsWidth(spec.Width, spec.Shown()) + Look.GAP
	end)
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
	local heldColor = derive(function(): Color3
		return if isEnough() then Palette.Green else Palette.Gold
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
	local function swell(fit: (() -> number)?): UIScale
		return create("UIScale")({
			Scale = function()
				return (if fit then fit() else 1) * (1 + Look.REFUSED_SWELL * Motion.Bump(1 - refused()))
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
		-- The amount and its word as one line that always fits: the amount gives way to a long word (EXPLOSIVE, or a longer
		-- language's) first, down to its least, then the word takes what is left.
		local lineWidth = sideWidth - Look.SINGLE_X - Look.SINGLE_PAD
		local room = lineWidth - Look.SINGLE_WORD_GAP
		local amountRoom = derive(function(): number
			local wide = TextFit.Width(tostring(amount()), Look.SINGLE_AMOUNT)
			local spare = room - TextFit.Width(Translate.T(word()), Look.SINGLE_WORD)
			return math.clamp(spare, wide * Look.SINGLE_AMOUNT_LEAST / Look.SINGLE_AMOUNT, wide)
		end)
		words = {
			create("Frame")({
				Name = "Price",
				Position = UDim2.fromOffset(Look.SINGLE_X, Look.SINGLE_AMOUNT_Y),
				Size = UDim2.fromOffset(lineWidth, Look.SINGLE_AMOUNT + 2),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIListLayout")({
					FillDirection = Enum.FillDirection.Horizontal,
					VerticalAlignment = Enum.VerticalAlignment.Bottom,
					SortOrder = Enum.SortOrder.LayoutOrder,
					Padding = UDim.new(0, Look.SINGLE_WORD_GAP),
				}),
				Lettered.Words({
					Name = "Amount",
					LayoutOrder = 1,
					Size = Look.SINGLE_AMOUNT,
					MaxWidth = amountRoom,
					Color = Palette.Lavender,
					TextTransparency = textShown,
					IsVerbatim = true,
					Text = function()
						return tostring(amount())
					end,
					ZIndex = 5,
				}),
				Lettered.Words({
					Name = "Kind",
					LayoutOrder = 2,
					Size = Look.SINGLE_WORD,
					MaxWidth = function()
						return room - amountRoom()
					end,
					Color = color,
					TextTransparency = textShown,
					Text = word,
					ZIndex = 5,
				}),
			}),
			create("TextLabel")({
				Name = "Have",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.fromOffset(Look.SINGLE_X, Look.SINGLE_HAVE_Y + (Look.SINGLE_HAVE + 4) / 2),
				Size = UDim2.fromOffset(lineWidth, Look.SINGLE_HAVE + 4),
				BackgroundTransparency = 1,
				ZIndex = 5,
				FontFace = Font.DisplayBold,
				TextSize = Look.SINGLE_HAVE,
				TextXAlignment = Enum.TextXAlignment.Left,
				AutoLocalize = false,
				RichText = true,
				TextColor3 = function()
					return Palette.Lavender:Lerp(Palette.White, refused())
				end,
				TextTransparency = textShown,
				Text = function()
					return Translate.F("YOU HAVE {held}", {
						held = `<font color="#{heldColor():ToHex()}">{counted()}</font>`,
					})
				end,
				swell(),
			}),
		}
	else
		local rowRoom = sideWidth - Look.ROW_WORD_X - Look.ROW_GAP - Look.ROW_PAD
		local countWidth = derive(function(): number
			return ShardParts.HeldOfAskedWidth(ShardParts.Count(held(), true), tostring(amount()), Look.ROW_COUNT)
		end)
		-- The count gives way only to a word (a longer language's) that would go under what can be read.
		local countFit = derive(function(): number
			local spare = rowRoom - TextFit.Width(Translate.T(word()), TextFit.LEAST)
			return math.clamp(spare / countWidth(), TextFit.LEAST / Look.ROW_COUNT, 1)
		end)
		local wordRoom = derive(function(): number
			return rowRoom - countWidth() * countFit()
		end)
		words = {
			Lettered.Words({
				Name = "Kind",
				AnchorPoint = Vector2.new(0, 0.5),
				Position = UDim2.new(0, Look.ROW_WORD_X, 0.5, 0),
				Size = Look.ROW_WORD,
				MaxWidth = wordRoom,
				Color = color,
				TextXAlignment = Enum.TextXAlignment.Left,
				TextTransparency = textShown,
				Text = word,
				ZIndex = 5,
			}),
			ShardParts.HeldOfAsked({
				Size = Look.ROW_COUNT,
				Color = heldColor,
				Held = counted,
				Asked = function(): string
					return tostring(amount())
				end,
				TextTransparency = textShown,
				ZIndex = 5,
			}, {
				AnchorPoint = Vector2.new(1, 0.5),
				-- Off the open plate's width, or it would run over the word as the plate closes.
				Position = UDim2.new(0, sideWidth - Look.ROW_PAD, 0.5, 0),
				swell(countFit),
			}),
		}
	end

	return Components.DarkPlate({}, {
		Name = `Shards{index}`,
		Position = function()
			return UDim2.fromOffset(left(), at.X)
		end,
		Size = function()
			return UDim2.fromOffset(math.max(spec.Width - left(), 0), at.Y)
		end,
		Visible = function(): boolean
			return spec.Width - left() >= Look.LEAST_WIDTH
		end,
		-- Its words stand at their places while it is still narrower than they are.
		ClipsDescendants = true,
		ZIndex = 4,
		-- How much of it is in, brightest at its head. In its colour for as long as the plate is there, opening or closing:
		-- only the words wait.
		create("Frame")({
			Name = "Fill",
			Size = function()
				return UDim2.fromScale(filled(), 1)
			end,
			BackgroundColor3 = color,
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
		-- Over the plate's own rim, which would hide it on the plate itself.
		create("Frame")({
			Name = "Edge",
			Size = UDim2.fromScale(1, 1),
			BackgroundTransparency = 1,
			ZIndex = 4,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.CORNER) }),
			create("UIStroke")({
				Color = color,
				Thickness = 2,
				Transparency = function()
					return 1 - (if isEnough() then Look.EDGE else Look.EDGE_SHORT)
				end,
				BorderStrokePosition = Enum.BorderStrokePosition.Inner,
			}),
		}),
		Lettered.Picture({
			Name = "Shard",
			Picture = function(): string
				local current = cost()
				return if current then current.Shard.Icon else EIcons.Shard
			end,
			Longest = if isSingle then Look.SINGLE_SHARD else Look.ROW_SHARD,
			LetterSize = if isSingle then Look.SINGLE_AMOUNT else Look.ROW_COUNT,
			-- At a card's size the letters' own ink has no bake, and is thin beside the gem's.
			Weight = if isSingle then Lettered.GLYPH_WEIGHT else nil,
			Color = color,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0, if isSingle then Look.SINGLE_SHARD_X else Look.ROW_SHARD_X, 0.5, 0),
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

-- The plates, in a frame as big as the block.
function ShardParts.Cells(spec: TSpec): Frame
	local cells = table.create(spec.Types)
	for index = 1, spec.Types do
		cells[index] = cell(spec, index)
	end

	return create("Frame")({
		Name = "Shards",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		cells,
	})
end

return ShardParts
