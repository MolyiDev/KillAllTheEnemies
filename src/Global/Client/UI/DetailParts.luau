--!nonstrict
-- What every details panel (the picked gun's, ability's, piece's) draws the same way, so no two panels draw one thing
-- two ways (the user, 2026-11-30): the ? that opens what a thing is or where it comes from, the next level's price as
-- his cost block, SHOW / HIDE for what is worn on the avatar, and a slab's glyph and spaced-out word. The weapons
-- screen's are the model; a panel places them and drives their entrance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local UiClock = require(script.Parent.UiClock)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local DetailParts = {}

-- In px at 1080: the ?, the cost block (his gem tile, the price, GEMS, YOU HAVE), the slabs' and the small buttons'
-- words and glyphs.
DetailParts.Look = table.freeze({
	HELP_SIZE = 40,
	HELP_TEXT = 26,
	COST_HEIGHT = 96,
	TILE = Vector2.new(12, 12),
	TILE_SIZE = 72,
	-- The gem fills its tile: at 40 it read as a speck on a phone.
	TILE_GLYPH = 60,
	COST_VALUE = Vector2.new(100, 10),
	COST_VALUE_TEXT = 40,
	COST_CURRENCY_TEXT = 21,
	BALANCE = Vector2.new(100, 60),
	BALANCE_TEXT = 20,
	SLAB_TEXT = 30,
	SLAB_GLYPH = 30,
	SLAB_TRACKING = 2,
	SLAB_GAP = 12,
	SMALL_HEIGHT = 64,
	SMALL_TEXT = 25,
})
local Look = DetailParts.Look

-- His colours that are not in the Palette: the cost block's edge and face, its tile's, the small buttons' edge.
local Colors = table.freeze({
	COST_EDGE = Color3.fromRGB(90, 70, 46),
	COST_FACE = Color3.fromRGB(28, 23, 45),
	TILE_EDGE = Color3.fromRGB(106, 79, 47),
	TILE_FACE = Color3.fromRGB(54, 41, 44),
	SMALL_EDGE = Color3.fromRGB(150, 28, 92),
})
DetailParts.SMALL_EDGE = Colors.SMALL_EDGE

-- SHOW / HIDE answered: the word rolls over (up into HIDE, down into SHOW), the button kicks, its edge flashes and
-- throws one ring, and a glint crosses it. Putting a thing on hits harder than taking it off.
local Timing = table.freeze({
	WORD_ROLL = 0.34,
	KICK_PERIOD = 0.28,
	KICK_DAMPING = 0.45,
	SHOW_KICK = 0.16,
	HIDE_KICK = 0.08,
	FLASH = 0.55,
	RING = 0.5,
	RING_REACH = 18,
	GLINT = 0.4,
})

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 4,
		props,
	})
end

-- The ?: his ink square with a green ?, HELP_SIZE square, growing in on `grown` (0 to 1) and pressed by its own hand.
-- `props` places it (by its middle).
function DetailParts.Help(onPress: () -> (), grown: () -> number, props: { [any]: any }): TextButton
	local hand = Hand.React("Operate")

	return Components.Button({
		Name = "Help",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(Look.HELP_SIZE, Look.HELP_SIZE),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			onPress()
		end,
		hand.Events,
		Components.Plaque({
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({
				Scale = function()
					return grown() * hand.Scale()
				end,
			}),
			create("TextLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Look.HELP_TEXT,
				TextColor3 = Palette.Green,
				Text = "?",
				ZIndex = 2,
			}),
		}),
		props,
	}) :: TextButton
end

-- His cost block, `width` wide: the gem on its tile, the price and GEMS, and YOU HAVE the Gems held under them, or
-- `maxed` (the words for nothing left to buy) once `cost` is nil. `refused` (0 to 1) flashes the price and the balance
-- pink. `props` places it (by its top left).
function DetailParts.Cost(
	spec: {
		Width: number,
		Cost: () -> number?,
		Gems: () -> number,
		Maxed: () -> string,
		Refused: (() -> number)?,
	},
	props: { [any]: any }
): Frame
	local refused = spec.Refused or function(): number
		return 0
	end

	return create("Frame")({
		Name = "Cost",
		Size = UDim2.fromOffset(spec.Width, Look.COST_HEIGHT),
		BackgroundColor3 = Colors.COST_FACE,
		BorderSizePixel = 0,
		ZIndex = 4,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		Components.Border(2, { { Name = "Edge", Px = 1, Color = Colors.COST_EDGE } }),
		create("Frame")({
			Name = "Tile",
			Position = UDim2.fromOffset(Look.TILE.X, Look.TILE.Y),
			Size = UDim2.fromOffset(Look.TILE_SIZE, Look.TILE_SIZE),
			BackgroundColor3 = Colors.TILE_FACE,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
			Components.Border(2, { { Name = "Edge", Px = 2, Color = Colors.TILE_EDGE } }),
			Components.Picture(EIcons.Gem, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.fromScale(0.5, 0.5),
				Size = Components.PictureBox(Look.TILE_GLYPH),
				ZIndex = 3,
			}),
		}),
		create("Frame")({
			Name = "Price",
			Position = UDim2.fromOffset(Look.COST_VALUE.X, Look.COST_VALUE.Y),
			Size = UDim2.fromOffset(spec.Width - Look.COST_VALUE.X - 12, Look.COST_VALUE_TEXT),
			BackgroundTransparency = 1,
			ZIndex = 3,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 8),
			}),
			label({
				LayoutOrder = 1,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Look.COST_VALUE_TEXT),
				TextSize = Look.COST_VALUE_TEXT,
				TextColor3 = function()
					return Palette.Gold:Lerp(Palette.Pink, refused())
				end,
				Text = function()
					local price = spec.Cost()
					return if price then Components.Commas(price) else "MAX"
				end,
				ZIndex = 3,
			}),
			label({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, Look.COST_CURRENCY_TEXT + 6),
				TextSize = Look.COST_CURRENCY_TEXT,
				TextColor3 = Palette.Gold,
				Text = function()
					return if spec.Cost() then "GEMS" else ""
				end,
				ZIndex = 3,
			}),
		}),
		label({
			Name = "Balance",
			Position = UDim2.fromOffset(Look.BALANCE.X, Look.BALANCE.Y),
			Size = UDim2.fromOffset(spec.Width - Look.BALANCE.X - 12, Look.BALANCE_TEXT),
			FontFace = Font.DisplayBold,
			TextSize = Look.BALANCE_TEXT,
			TextColor3 = function()
				return Palette.Lavender:Lerp(Palette.Pink, refused())
			end,
			Text = function()
				if not spec.Cost() then return spec.Maxed() end
				return `YOU HAVE {Components.Commas(spec.Gems())}`
			end,
			ZIndex = 3,
		}),
		props,
	})
end

-- A slab's words: its glyph (nil for none) and the spaced-out word, centred in the slab. `word` may change: a word's
-- letters are laid out once, so the row is laid out again with it. `glyph` may change too (a function), and answer
-- nil to leave the glyph out. `pop` swells the glyph, `transparency` fades both.
function DetailParts.SlabWords(
	glyph: any?,
	word: string | () -> string,
	props: { [any]: any }?,
	pop: (() -> number)?,
	transparency: (() -> number)?
): Frame
	local text = if type(word) == "string"
		then function(): string
			return word
		end
		else word
	-- A string, so a word worked out again the same is not laid out again.
	local current = derive(function(): string
		return text()
	end)

	return create("Frame")({
		Name = "Words",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			HorizontalAlignment = Enum.HorizontalAlignment.Center,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			SortOrder = Enum.SortOrder.LayoutOrder,
			Padding = UDim.new(0, Look.SLAB_GAP),
		}),
		if glyph
			then create("Frame")({
				Name = "Glyph",
				LayoutOrder = 1,
				Size = Components.PictureBox(Look.SLAB_GLYPH),
				BackgroundTransparency = 1,
				Visible = if type(glyph) == "function"
					then function(): boolean
						return glyph() ~= nil
					end
					else nil,
				ZIndex = 4,
				Components.Picture(
					if type(glyph) == "function"
						then function()
							return glyph() or EIcons.Rank
						end
						else glyph,
					{
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = UDim2.fromScale(1, 1),
						ImageTransparency = transparency,
						create("UIScale")({
							Scale = function()
								return 1 + (if pop then pop() else 0)
							end,
						}),
					}
				),
			})
			else nil,
		-- vide unparents the old row itself, and it holds no connections, so it is not destroyed here (a row destroyed
		-- in a cleanup is then unparented by vide, which errors on its locked Parent).
		derive(function()
			local shown = current()
			return vide.untrack(function()
				return Components.Tracked(shown, Look.SLAB_TEXT, Look.SLAB_TRACKING, Font.Display, {
					LayoutOrder = 2,
					ZIndex = 4,
					TextTransparency = transparency,
				})
			end)
		end),
		props,
	})
end

-- SHOW, or HIDE on what is worn, `size` big. Both words are on it, one in its window and the other parked above or
-- below, so an answer rolls one out as the other comes in. `spec.AnsweredAt` stamps the answer this button is for (it
-- rolls, kicks, flashes and rings then); `spec.IsLive` says a press can do anything; `spec.Dim` (0 to 1) dims its words
-- for a thing not got. `props` places it (by its middle).
function DetailParts.Show(
	spec: {
		Size: Vector2,
		IsWorn: () -> boolean,
		IsAnswered: () -> boolean,
		AnsweredAt: () -> number,
		Now: () -> number,
		IsLive: (() -> boolean)?,
		Dim: (() -> number)?,
		OnPress: () -> (),
	},
	props: { [any]: any }
): TextButton
	local hand = Hand.React("Operate", spec.IsLive)
	local swapped = derive(function(): number
		if not spec.IsAnswered() then return 1 end
		return Progress(spec.Now(), spec.AnsweredAt(), Timing.WORD_ROLL)
	end)
	local flash = derive(function(): number
		if not spec.IsAnswered() then return 0 end
		return Motion.Fade(spec.Now(), spec.AnsweredAt(), Timing.FLASH)
	end)
	local ring = derive(function(): number
		if not spec.IsAnswered() then return 1 end
		return Progress(spec.Now(), spec.AnsweredAt(), Timing.RING)
	end)
	local sweep = derive(function(): number
		if not spec.IsAnswered() then return 1 end
		return Progress(spec.Now(), spec.AnsweredAt(), Timing.GLINT)
	end)
	local kick, strikeKick = Hand.Kick(Timing.KICK_PERIOD, Timing.KICK_DAMPING)
	vide.effect(function()
		spec.AnsweredAt()
		vide.untrack(function()
			if not spec.IsAnswered() or UiClock.Now() - spec.AnsweredAt() > 0.1 then return end
			strikeKick(if spec.IsWorn() then Timing.SHOW_KICK else Timing.HIDE_KICK)
		end)
	end)
	-- What the edge and the ring flash in: green as a thing goes on, the words' lavender as it comes off.
	local flashColor = function(): Color3
		return if spec.IsWorn() then Palette.Green else Palette.Lavender
	end
	local dim = spec.Dim or function(): number
		return 0
	end

	-- A word's place in the window: 0 in it, 1 a whole button below, -1 one above.
	local function wordAt(isHide: boolean): () -> UDim2
		return function()
			local t = swapped()
			local isCurrent = isHide == spec.IsWorn()
			-- Into HIDE the words go up, into SHOW down: the new one comes from the far side and sails a touch past, the
			-- old one a whole button ahead of it, so the two never overlap.
			local from = if spec.IsWorn() then 1 else -1
			local along = from * (1 - Motion.OutBack(t))
			if not isCurrent then
				along -= from
			end
			return UDim2.new(0.5, 0, 0.5, math.round(along * spec.Size.Y))
		end
	end

	local function word(text: string, isHide: boolean): Frame
		return Components.Tracked(text, Look.SMALL_TEXT, Look.SLAB_TRACKING, Font.Display, {
			Name = text,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = wordAt(isHide),
			Color = function()
				return Palette.Lavender:Lerp(Palette.White, flash())
			end,
			TextTransparency = dim,
			ZIndex = 4,
		})
	end

	return Components.Button({
		Name = "Show",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Size = UDim2.fromOffset(spec.Size.X, spec.Size.Y),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Activated = function()
			hand.Commit()
			spec.OnPress()
		end,
		hand.Events,
		-- The one ring, round the button's own rect; at rest it is back at the rect, so it shows from there.
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local t = ring()
				local grown = if t < 1 then math.round(Timing.RING_REACH * Motion.Out(t)) else 0
				return UDim2.new(1, 2 * grown, 1, 2 * grown)
			end,
			BackgroundTransparency = 1,
			Visible = function()
				return ring() < 1
			end,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({ Color = flashColor, Thickness = 2, Transparency = ring }),
		}),
		Components.Panel({
			Stroke = function()
				return Colors.SMALL_EDGE:Lerp(flashColor(), flash())
			end,
			Brackets = hand.Rise,
		}, {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({
				Scale = function()
					return hand.Scale() + kick()
				end,
			}),
			Hand.WashLayer(hand, 3, 2),
			Components.Sheen(Hand.Sheen(hand, sweep), 3),
			create("Frame")({
				Name = "Window",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				ClipsDescendants = true,
				ZIndex = 4,
				word("SHOW", false),
				word("HIDE", true),
			}),
		}),
		props,
	}) :: TextButton
end

return DetailParts
