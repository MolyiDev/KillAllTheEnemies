--!nonstrict
-- What every details panel (the picked gun's, ability's, piece's) draws the same way, so no two panels draw one thing
-- two ways (the user, 2026-11-30): the ? that opens what a thing is or where it comes from, the next level's price as
-- his cost block, SHOW / HIDE for what is worn on the avatar, and a slab's glyph and spaced-out word. The weapons
-- screen's are the model; a panel places them and drives their entrance.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local PriceStrike = require(script.Parent.PriceStrike)
local ShardParts = require(script.Parent.ShardParts)
local TextFit = require(script.Parent.TextFit)
local Theme = require(script.Parent.Theme)
local UiClock = require(script.Parent.UiClock)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local ShardsCore = require(ReplicatedStorage.GlobalShared.Core.ShardsCore)
local EIcons = require(ReplicatedStorage.Types.Enums.EIcons)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

local DetailParts = {}

-- In px at 1080: the ?, the cost block (its gem, the price, GEMS, YOU HAVE), the slabs' and the small buttons' words
-- and glyphs.
DetailParts.Look = table.freeze({
	HELP_SIZE = 40,
	HELP_TEXT = 26,
	-- What the ? opens: its words and the room round them.
	EXPLAIN_TEXT = 26,
	EXPLAIN_PAD = 22,
	COST_HEIGHT = 96,
	COST_CORNER = 5,
	-- The gem (the crown at the top level) standing in the floor's glow, by its middle.
	GEM = 64,
	GEM_MIDDLE = Vector2.new(46, 48),
	COST_VALUE = Vector2.new(96, 12),
	COST_VALUE_TEXT = 40,
	COST_CURRENCY_TEXT = 21,
	-- The line that strikes the price out (PriceStrike): about two figures and GEMS.
	STRIKE_WIDTH = 128,
	COST_CURRENCY_GAP = 6,
	BALANCE = Vector2.new(96, 58),
	BALANCE_TEXT = 20,
	-- The same beside a price in shards (ShardParts), whose plates take the block's right half: the gem, the words' left
	-- and the room kept on their right, and the price's size. The picture says GEMS there.
	SPLIT_GEM = 46,
	SPLIT_GEM_X = 31,
	SPLIT_X = 58,
	SPLIT_PAD = 8,
	SPLIT_VALUE_TEXT = 34,
	-- How long the Gems take to make room for the shards.
	SPLIT_PERIOD = 0.34,
	-- The crown struck, and the light crossing the block, as the last level lands.
	CROWN_KICK = 0.35,
	CROWN_PERIOD = 0.3,
	CROWN_DAMPING = 0.5,
	CROWN_SHEEN = 0.6,
	-- How strong the floor glows at its left (the top level's gold glows more), the top level's edge and glow, a
	-- refusal's wash.
	FLOOR = 0.28,
	MAX_FLOOR = 0.4,
	MAX_EDGE = 0.3,
	MAX_GLOW = 0.6,
	REFUSED_WASH = 0.2,
	SLAB_TEXT = 30,
	SLAB_GLYPH = 30,
	SLAB_TRACKING = 2,
	SLAB_GAP = 12,
	SMALL_HEIGHT = 64,
	SMALL_TEXT = 25,
})
local Look = DetailParts.Look

-- His colours that are not in the Palette: the small buttons' edge.
local Colors = table.freeze({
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

-- Roblox's Plus mark (Icons.Cells), drawn flat where a slab's glyph names it.
local PLUS = "Plus"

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

-- What the ? opens: a green panel `Width` wide, as tall as the words of the thing picked (`Texts` by `Key`; a source
-- for words that change, measured again with them), grown on `Opened` (0 to 1) from the middle of its top edge.
-- `props` places it (by that middle).
function DetailParts.Explain(
	spec: {
		Width: number,
		Texts: { [any]: string } | () -> { [any]: string },
		Key: () -> any,
		Opened: () -> number,
	},
	props: { [any]: any }
): Frame
	local opened = spec.Opened
	local given = spec.Texts
	local texts = if type(given) == "function"
		then given
		else function()
			return given
		end
	local textWidth = spec.Width - 2 * Look.EXPLAIN_PAD
	-- In the player's language (T of words a caller already translated comes back as they are), drawn and measured as
	-- they are, never looked up again by the engine.
	local text = derive(function(): string?
		local words = texts()[spec.Key()]
		return if words then Translate.T(words) else nil
	end)
	-- The words' height as drawn, in design px by text, read off a hidden copy outside the panel's opening UIScale:
	-- the box is shut until the ? is pressed, so the copy has been drawn by then. A measure (GetTextBoundsAsync) wraps
	-- at 1080's px, and a screen drawn smaller can fit the words in a line fewer (the Grand Crown's: 4 lines measured,
	-- 3 drawn at 0.8), which left the box a blank line tall under them.
	local drawnHeights = vide.source({})
	local function readCopy(copy: TextLabel, isRescaled: boolean)
		local words = copy.Text
		local width = copy.AbsoluteSize.X
		local bounds = copy.TextBounds.Y
		if words == "" or width <= 0 or bounds <= 0 then return end
		local height = math.ceil(bounds * textWidth / width)
		local heights = vide.untrack(drawnHeights)
		if heights[words] == height and not isRescaled then return end
		heights = if isRescaled then {} else table.clone(heights)
		heights[words] = height
		drawnHeights(heights)
	end

	return create("Frame")({
		Name = "Explain",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, 0),
		ZIndex = 6,
		Components.Panel(
			{ Glow = Palette.Green, GlowTransparency = 0.6, Stroke = Palette.Green, HasInsetLine = false },
			{
				Name = "Panel",
				AnchorPoint = Vector2.new(0.5, 0),
				Size = function()
					local words = text()
					local textHeight = if words then drawnHeights()[words] else nil
					return UDim2.fromOffset(spec.Width, (textHeight or Look.EXPLAIN_TEXT) + 2 * Look.EXPLAIN_PAD)
				end,
				Visible = function()
					return opened() > 0.01 and text() ~= nil
				end,
				ZIndex = 6,
				create("UIScale")({ Scale = opened }),
				label({
					Position = UDim2.fromOffset(Look.EXPLAIN_PAD, Look.EXPLAIN_PAD),
					Size = UDim2.new(1, -2 * Look.EXPLAIN_PAD, 1, -2 * Look.EXPLAIN_PAD),
					TextXAlignment = Enum.TextXAlignment.Center,
					FontFace = Font.DisplayBold,
					TextSize = Look.EXPLAIN_TEXT,
					TextWrapped = true,
					AutoLocalize = false,
					TextTransparency = function()
						return 1 - opened()
					end,
					Text = function()
						return text() or ""
					end,
					ZIndex = 2,
				}),
			}
		),
		-- Never seen: tall enough for any of the words, so TextBounds is the whole wrapped block.
		label({
			Name = "Measure",
			Position = UDim2.fromOffset(-textWidth / 2, 0),
			Size = UDim2.fromOffset(textWidth, 16 * Look.EXPLAIN_TEXT),
			TextXAlignment = Enum.TextXAlignment.Center,
			FontFace = Font.DisplayBold,
			TextSize = Look.EXPLAIN_TEXT,
			TextWrapped = true,
			TextTransparency = 1,
			AutoLocalize = false,
			Text = function()
				return text() or ""
			end,
			vide.action(function(instance: Instance)
				local copy = instance :: TextLabel
				copy:GetPropertyChangedSignal("TextBounds"):Connect(function()
					readCopy(copy, false)
				end)
				copy:GetPropertyChangedSignal("Text"):Connect(function()
					readCopy(copy, false)
				end)
				copy:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
					readCopy(copy, true)
				end)
			end),
		}),
		props,
	}) :: Frame
end

-- The cost block, `width` wide (the Plates look with the Wells' floor, picked 2026-12-01; the candidates in
-- Assets/ui/stats/preview): a lit dark plate whose floor glows in the Gems' blue from its left, the gem standing in
-- it, the price and GEMS, and YOU HAVE the Gems held under them. Once `cost` is nil it reads the top level: the floor
-- and the edge gold, a crown for the gem, MAX LEVEL over `maxed`'s words. While `gift` answers words, it is a thing no
-- Gems buy: pink, the gift box for the gem, DAILY REWARD over those words. `refused` (0 to 1) washes it pink and
-- flashes the price and the balance pink. `props` places it (by its top left).
-- A screen whose last levels ask for shards too hands `Shards` (ShardParts): while the next level asks for some the
-- Gems' plate draws back to the left half and a plate for each type opens beside it, and a refusal flashes what is
-- short alone.
-- `CrownedAt`: the moment the last level lands, on the screen's clock `Now`; the crown is struck then.
function DetailParts.Cost(
	spec: {
		Width: number,
		Cost: () -> number?,
		Gems: () -> number,
		Maxed: () -> string,
		Gift: (() -> string?)?,
		GiftTitle: string?,
		Strike: PriceStrike.TStrike?,
		Refused: (() -> number)?,
		Shards: {
			Types: number,
			Costs: () -> { ShardsCore.TCost }?,
			Held: (shardId: number) -> number,
		}?,
		Now: (() -> number)?,
		CrownedAt: (() -> number)?,
	},
	props: { [any]: any }
): Frame
	local flash = spec.Refused or function(): number
		return 0
	end
	local strike = spec.Strike
	local shards = spec.Shards
	local split = if shards
		then Hand.Spring(function(): number
			return if shards.Costs() then 1 else 0
		end, Look.SPLIT_PERIOD)
		else function(): number
			return 0
		end
	local isSplit = derive(function(): boolean
		return split() > 0.5
	end)
	-- The Gems answer a refusal unless it is the shards alone that are short.
	local refused = derive(function(): number
		local costs = if shards then shards.Costs() else nil
		if not costs or spec.Gems() < (spec.Cost() or 0) then return flash() end
		for _, cost in costs do
			if shards.Held(cost.Shard.Id) < cost.Amount then return 0 end
		end
		return flash()
	end)
	local priceColor = function(): Color3
		return Palette.Gold:Lerp(Palette.Pink, refused())
	end
	local crown, strikeCrown = Hand.Kick(Look.CROWN_PERIOD, Look.CROWN_DAMPING)
	local crowned = derive(function(): number
		if not spec.Now or not spec.CrownedAt then return 1 end
		return Motion.Progress(spec.Now(), spec.CrownedAt(), Look.CROWN_SHEEN)
	end)
	local isCrowning = derive(function(): boolean
		return crowned() > 0 and crowned() < 1
	end)
	vide.effect(function()
		if not isCrowning() then return end
		vide.untrack(function()
			strikeCrown(Look.CROWN_KICK)
		end)
	end)
	local wordsLeft = function(wide: number): number
		return math.round(Motion.Lerp(wide, Look.SPLIT_X, split()))
	end
	local function giftWords(): string?
		return if spec.Gift then spec.Gift() else nil
	end
	-- Derived, so the floor, edge, glow and gem change as the top level is reached, not with each price.
	local isGift = derive(function(): boolean
		return giftWords() ~= nil
	end)
	local isMaxed = derive(function(): boolean
		return not isGift() and spec.Cost() == nil
	end)
	-- Lit: the top level's gold or a gift's pink, edged and glowing.
	local isLit = derive(function(): boolean
		return isMaxed() or isGift()
	end)
	local accent = derive(function(): Color3
		if isGift() then return Palette.Pink end
		return if isMaxed() then Palette.Gold else Theme.Color.Gem
	end)

	local splitRoom = ShardParts.SideWidth(spec.Width) - Look.SPLIT_X - Look.SPLIT_PAD
	-- What stands under the price. Beside the shards the Gems held are written short (48.2K) once whole they would leave
	-- their plate.
	local balance = derive(function(): string
		if isGift() then return Translate.T(giftWords() or "") end
		if isMaxed() then return Translate.T(spec.Maxed()) end
		local gems = spec.Gems()
		local whole = Translate.F("YOU HAVE {held}", { held = Components.Commas(gems) })
		if not isSplit() or TextFit.Width(whole, TextFit.LEAST) <= splitRoom then return whole end
		return Translate.F("YOU HAVE {held}", { held = ShardParts.Count(gems) })
	end)

	local gemsPlate = Components.DarkPlate({
		Glow = accent,
		GlowTransparency = function(): number
			return if isLit() then Look.MAX_GLOW else 1
		end,
	}, {
		Name = "Gems",
		Size = function()
			return UDim2.fromOffset(ShardParts.GemsWidth(spec.Width, split()), Look.COST_HEIGHT)
		end,
		ZIndex = 4,
		-- The floor's glow, strongest at the left where the gem stands.
		create("Frame")({
			Name = "Floor",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = accent,
			BorderSizePixel = 0,
			ZIndex = 2,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.COST_CORNER) }),
			create("UIGradient")({
				Transparency = function()
					local strength = if isLit() then Look.MAX_FLOOR else Look.FLOOR
					return NumberSequence.new({
						NumberSequenceKeypoint.new(0, 1 - strength),
						NumberSequenceKeypoint.new(0.45, 1 - strength * 0.3),
						NumberSequenceKeypoint.new(1, 1),
					})
				end,
			}),
		}),
		create("Frame")({
			Name = "Refused",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Palette.Pink,
			BorderSizePixel = 0,
			BackgroundTransparency = function()
				return 1 - Look.REFUSED_WASH * refused()
			end,
			Visible = function()
				return refused() > 0.002
			end,
			ZIndex = 3,
			create("UICorner")({ CornerRadius = UDim.new(0, Look.COST_CORNER) }),
		}),
		create("UIStroke")({
			Name = "MaxEdge",
			Color = accent,
			Thickness = 2,
			Transparency = function()
				return if isLit() then Look.MAX_EDGE else 1
			end,
			BorderStrokePosition = Enum.BorderStrokePosition.Inner,
		}),
		-- Lettered with the price, in its gold (pink as a press is refused).
		Lettered.Picture({
			Picture = function(): string
				if isGift() then return EIcons.GiftBox end
				return if isMaxed() then EIcons.Crown else EIcons.Gem
			end,
			Longest = Look.GEM,
			LetterSize = Look.COST_VALUE_TEXT,
			Color = priceColor,
			Name = "Gem",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = function()
				return UDim2.fromOffset(Motion.Lerp(Look.GEM_MIDDLE.X, Look.SPLIT_GEM_X, split()), Look.GEM_MIDDLE.Y)
			end,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					return Motion.Lerp(1, Look.SPLIT_GEM / Look.GEM, split()) + crown()
				end,
			}),
		}),
		Components.Sheen(crowned, 6),
		if strike
			then PriceStrike.Build(
				strike,
				Look.STRIKE_WIDTH,
				Palette.Pink,
				UDim2.fromOffset(
					Look.COST_VALUE.X + Look.STRIKE_WIDTH / 2,
					Look.COST_VALUE.Y + (Look.COST_VALUE_TEXT + 2) / 2
				)
			)
			else nil,
		-- The price lettered, GEMS small after it; the row shrinks as the shards take the block's right half.
		create("Frame")({
			Name = "Price",
			AnchorPoint = Vector2.new(0, 0.5),
			Position = function()
				return UDim2.fromOffset(
					wordsLeft(Look.COST_VALUE.X),
					Look.COST_VALUE.Y + (Look.COST_VALUE_TEXT + 2) / 2
				)
			end,
			Size = UDim2.fromOffset(spec.Width - Look.COST_VALUE.X - 12, Look.COST_VALUE_TEXT + 2),
			BackgroundTransparency = 1,
			ZIndex = 5,
			create("UIScale")({
				Scale = function()
					local struck = if strike then PriceStrike.Scale(strike.Since()) else 1
					return Motion.Lerp(1, Look.SPLIT_VALUE_TEXT / Look.COST_VALUE_TEXT, split()) * struck
				end,
			}),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Bottom,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, Look.COST_CURRENCY_GAP),
			}),
			Lettered.Words({
				Name = "Value",
				LayoutOrder = 1,
				Text = function()
					if isGift() then return spec.GiftTitle or Translate.Mark("DAILY REWARD") end
					local price = spec.Cost()
					return if price then Components.Commas(price) else Translate.Mark("MAX LEVEL")
				end,
				Size = Look.COST_VALUE_TEXT,
				Color = priceColor,
				ZIndex = 5,
			}),
			Lettered.Words({
				Name = "Currency",
				LayoutOrder = 2,
				Text = "GEMS",
				Size = Look.COST_CURRENCY_TEXT,
				Color = priceColor,
				Visible = function(): boolean
					return not isGift() and spec.Cost() ~= nil and not isSplit()
				end,
				ZIndex = 5,
			}),
		}),
		label({
			Name = "Balance",
			Position = function()
				return UDim2.fromOffset(wordsLeft(Look.BALANCE.X), Look.BALANCE.Y)
			end,
			Size = UDim2.fromOffset(spec.Width - Look.BALANCE.X - 12, Look.BALANCE_TEXT + 4),
			FontFace = Font.DisplayBold,
			TextSize = function()
				if not isSplit() then return Look.BALANCE_TEXT end
				local fit = Look.BALANCE_TEXT * splitRoom / TextFit.Width(balance(), Look.BALANCE_TEXT)
				return math.clamp(math.floor(fit), TextFit.LEAST, Look.BALANCE_TEXT)
			end,
			TextYAlignment = Enum.TextYAlignment.Center,
			AutoLocalize = false,
			TextColor3 = function()
				return Palette.Lavender:Lerp(Palette.Pink, refused())
			end,
			Text = balance,
			ZIndex = 5,
		}),
	})

	return create("Frame")({
		Name = "Cost",
		Size = UDim2.fromOffset(spec.Width, Look.COST_HEIGHT),
		BackgroundTransparency = 1,
		ZIndex = 4,
		gemsPlate,
		if shards
			then ShardParts.Cells({
				Width = spec.Width,
				Types = shards.Types,
				Costs = shards.Costs,
				Held = shards.Held,
				Shown = split,
				Refused = flash,
			})
			else nil,
		props,
	})
end

-- A slab's glyph (nil for none) and spaced-out word, lettered in the slab's colour, centred on it. `spec` fields that
-- may be sources: Glyph (an EIcons picture or Roblox's Plus mark; a source follows it), Word, Kind (the slab's, whose
-- colour the words take). Pop (added to the glyph's scale) and Transparency are sources or nil. `props` goes on the row.
function DetailParts.SlabWords(
	spec: {
		Glyph: any?,
		Word: string | () -> string,
		Kind: string | () -> string,
		Pop: (() -> number)?,
		Transparency: (() -> number)?,
	},
	props: { [any]: any }?
): Frame
	local glyph, word, pop, transparency = spec.Glyph, spec.Word, spec.Pop, spec.Transparency
	local kind = spec.Kind
	local color = if type(kind) == "function"
		then function(): Color3
			return Components.SlabColor(kind())
		end
		else Components.SlabColor(kind)
	local text = if type(word) == "string"
		then function(): string
			return word
		end
		else word
	-- A string, so a word worked out again the same is not laid out again.
	local current = derive(function(): string
		return text()
	end)
	local isLive = type(glyph) == "function"
	local function glyphOf(): string?
		return if isLive then glyph() else glyph
	end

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
				Visible = if isLive
					then function(): boolean
						return glyph() ~= nil
					end
					else nil,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + (if pop then pop() else 0)
					end,
				}),
				-- Lettered with the words; a glyph that changes (a function) follows it, and hides for a flat mark.
				if isLive or glyph ~= PLUS
					then Lettered.Picture({
						Picture = if isLive
							then function(): string?
								local name = glyphOf()
								return if name and not Components.IsFlatMark(name) then name else EIcons.Rank
							end
							else glyph,
						Longest = Look.SLAB_GLYPH,
						LetterSize = Look.SLAB_TEXT,
						Color = color,
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						ImageTransparency = transparency,
						Visible = if isLive
							then function(): boolean
								local name = glyphOf()
								return name ~= nil and not Components.IsFlatMark(name)
							end
							else nil,
					})
					else nil,
				-- Roblox's Plus mark, the one flat mark a slab wears (GET ROBLOX PLUS), white as a slab's words are. Only
				-- on a slab whose glyph can name it: the rest build no image for it.
				if isLive or glyph == PLUS
					then Components.Icon(PLUS, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = Components.GlyphBox(Look.SLAB_GLYPH),
						ImageTransparency = transparency,
						Visible = function(): boolean
							return glyphOf() == PLUS
						end,
					})
					else nil,
			})
			else nil,
		-- vide unparents the old row itself, and it holds no connections, so it is not destroyed here (a row destroyed
		-- in a cleanup is then unparented by vide, which errors on its locked Parent).
		derive(function()
			local shown = current()
			return vide.untrack(function()
				return Lettered.Tracked({
					Text = shown,
					Size = Look.SLAB_TEXT,
					Tracking = Look.SLAB_TRACKING,
					Color = color,
					TextTransparency = transparency,
					LayoutOrder = 2,
					ZIndex = 4,
				})
			end)
		end),
		props,
	})
end

-- SHOW, or HIDE on what is worn, `size` big. Both words are on it, one in its window and the other parked above or
-- below, so an answer rolls one out as the other comes in. `spec.AnsweredAt` stamps the answer this button is for (it
-- rolls, kicks, flashes and rings then); `spec.IsLive` says a press can do anything; `spec.Dim` (0 to 1) dims its words
-- for a thing not got. Another switch of the same kind (USE AS COSMETIC) gives its own `spec.Words` (what a press does
-- while off, and while on), `spec.OnColor` (what it flashes in as it goes on: green by default) and `spec.Name`.
-- `props` places it (by its middle).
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
		Words: { Off: string, On: string }?,
		OnColor: Color3?,
		Name: string?,
	},
	props: { [any]: any }
): TextButton
	local words = spec.Words or { Off = "SHOW", On = "HIDE" }
	local onColor = spec.OnColor or Palette.Green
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
		return if spec.IsWorn() then onColor else Palette.Lavender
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
		return Lettered.Tracked({
			Name = text,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = wordAt(isHide),
			Text = text,
			Size = Look.SMALL_TEXT,
			Tracking = Look.SLAB_TRACKING,
			Color = function(): Color3
				return Palette.Lavender:Lerp(Palette.White, flash())
			end,
			TextTransparency = dim,
			ZIndex = 4,
		})
	end

	return Components.Button({
		Name = spec.Name or "Show",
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
			-- No line inside the edge, as on the small buttons beside it (the user, 2026-12-21).
			HasInsetLine = false,
			HasRimLight = false,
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
				word(words.Off, false),
				word(words.On, true),
			}),
		}),
		props,
	}) :: TextButton
end

return DetailParts
