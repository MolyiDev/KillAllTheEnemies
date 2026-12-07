--!nonstrict
-- The card a thing is picked from (a gun, a piece of equipment, an ability, an enemy, a recipe) and the lobby rail's
-- buttons: one look and one feel everywhere (UI.md "One card"). His accent card in the gloss look with its name on a
-- plate in the accent at the bottom, the picture above it, a badge in each top corner.
--
-- Under the hand the picture rises and grows and the glow lifts; a press pops the picture. Picked, the brackets close
-- into an outline and the glow brightens; the plate stays as it is. A gain (bought, put on, discovered) is the caller's
-- Flash, Ring and Pop: a white flash, one ring of the accent off the card's outline and a pop of the card, the same on
-- every screen.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font

-- One value each, in px at 1080, whatever the card's size: the plate and its title, the corner badges' inset and
-- side and their chips' words, the brackets' legs. The title is 21 and wraps to a second line in the band rather than
-- shrinking: at 15 it drew under 6 pt on a phone, where most names were shrunk further still.
local Look = table.freeze({
	EDGE = 3,
	-- The edge is the accent this much darker; the face warms this far toward it at the bottom.
	EDGE_SHARE = 0.85,
	TINT = 0.35,
	BAND = 44,
	TITLE_TEXT = 21,
	TITLE_INSET = 8,
	-- A wide card (a line across a grid's columns): no band, the picture in a square at its left and the title beside
	-- it, bigger, in from the picture and the right edge.
	WIDE_TITLE_TEXT = 30,
	WIDE_TITLE_INSET = 18,
	-- A compact card (a row of small ones beside its own info, the classes screen's abilities): a slimmer band and a
	-- one-line title, and smaller chips, so the picture has the room; what it names is written out beside it.
	COMPACT_BAND = 30,
	COMPACT_TITLE_TEXT = 16,
	COMPACT_BADGE = 24,
	COMPACT_CHIP_TEXT = 15,
	COMPACT_CHIP_PICTURE = 15,
	CORNER = 8,
	BADGE = 30,
	CHIP_TEXT = 20,
	CHIP_PICTURE = 20,
	BRACKET_LENGTH = 20,
})

-- The light: the glow at rest, how much the hand, a gain and a pick lift it; the brackets; a gain's flash; how dark the
-- edge round a plate's name.
local Light = table.freeze({
	GLOW = 0.7,
	GLOW_LIT = 0.35,
	GLOW_PICKED = 0.18,
	BRACKETS = 0.6,
	BRACKETS_LIT = 0.3,
	FLASH = 0.75,
	PLATE_STROKE = 0.6,
})

local Gesture = table.freeze({
	-- Under the hand the picture grows this share and rises this many px with the hand's rise.
	PICTURE_GROW = 0.1,
	PICTURE_LIFT = 4,
	-- A press that goes through pops the picture this share, on a spring that rings once.
	POP = 0.16,
	POP_PERIOD = 0.3,
	POP_DAMPING = 0.5,
	-- Picked or not, the glow settles in this long, with no overshoot.
	PICK_PERIOD = 0.18,
	-- A gain's ring: how far it grows past the card's outline and how thick it is.
	RING_REACH = 24,
	RING_LINE = 3,
})

export type TSpec = {
	-- The instance's name.
	Name: string,
	-- The card's outer drawn rect, edge included.
	Size: Vector2,
	Position: any,
	ZIndex: number?,
	Hand: Hand.TReaction,
	Accent: Color3 | () -> Color3,
	-- The glow's colour where it is not the accent.
	Glow: (Color3 | () -> Color3)?,
	Title: string | () -> string,
	-- The most the title may grow to, for a set of cards drawn at one size (ItemCard.TitleFit). nil: the card's own.
	TitleMax: (() -> number)?,
	-- 0 to 1: how far the thing is the player's (owned, discovered); the title goes from lavender to white. nil: 1.
	Lit: (() -> number)?,
	IsSelected: (() -> boolean)?,
	-- What the whole card grows by as it is dealt in (0 to 1, eased by the caller), and a pop added to the hand's scale.
	Grown: (() -> number)?,
	Pop: (() -> number)?,
	-- A gain: the flash (1 at the strike, fading to 0) and the ring (0 to 1 as it grows; 1 or more, none).
	Flash: (() -> number)?,
	Ring: (() -> number)?,
	-- How much brighter the glow is besides (a call while something waits).
	GlowLift: (() -> number)?,
	-- Another light crossing the face (a landing, a call), 1 at rest: it shares the hand's glint's layer.
	Sheen: (() -> number)?,
	-- The picture, centred in the room over the band: built by the caller around the middle of the frame it is put
	-- in (AnchorPoint 0.5, Position 0.5), which rises and grows with the hand and pops on a press.
	Picture: Instance?,
	-- A line rather than a card: the picture at the left and the title beside it, with no band.
	IsWide: boolean?,
	-- Smaller words and chips (Look.COMPACT_*), for a small card whose picture matters most.
	IsCompact: boolean?,
	-- Badges, chips, ribbons and the rest, laid over the face (ItemCard.TopLeft / TopRight place a badge).
	Children: { any }?,
	Activated: (() -> ())?,
	-- The pad's selection landing on it: a list a pad walks picks what it walks onto, A being the screen's own key.
	OnSelected: (() -> ())?,
}

local ItemCard = {}

ItemCard.BADGE = Look.BADGE

-- The one size a set of cards `size` big draws its titles at (TitleMax): the biggest, up to a card's title size, that
-- fits every one of `titles` in its band, wrapping to a second line on a card and on one line on a compact one. A row
-- whose names each shrank to fit read as names at three sizes (the user, 2026-11-30). Measured off the thread; the
-- card's own size until then.
function ItemCard.TitleFit(titles: { string }, size: Vector2, isCompact: boolean?): () -> number
	local most = if isCompact then Look.COMPACT_TITLE_TEXT else Look.TITLE_TEXT
	local fitted = vide.source(most)
	local width = size.X - 2 * Look.TITLE_INSET
	local height = if isCompact then Look.COMPACT_TITLE_TEXT else Look.BAND - 4
	task.spawn(function()
		local params = Instance.new("GetTextBoundsParams")
		params.Font = Font.Display
		local function measure(text: string, textSize: number, wrapAt: number): Vector2?
			params.Text = text
			params.Size = textSize
			params.Width = wrapAt
			local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			return if isMeasured then bounds else nil
		end
		-- The title's lines stand LineHeight 0.9 apart (Build), closer than a measure lays them.
		local function fits(text: string, textSize: number): boolean
			if isCompact then
				local line = measure(text, textSize, 0)
				return line ~= nil and line.X <= width
			end
			for word in string.gmatch(text, "%S+") do
				local bounds = measure(word, textSize, 0)
				if not bounds or bounds.X > width then return false end
			end
			local wrapped = measure(text, textSize, width)
			return wrapped ~= nil and wrapped.Y * 0.9 <= height
		end

		local best = most
		for _, text in titles do
			while best > 8 and not fits(text, best) do
				best -= 1
			end
		end

		params:Destroy()
		fitted(best)
	end)
	return fitted
end

-- A badge's middle in the top left corner, and in the top right of a card `width` px wide.
function ItemCard.TopLeft(): Vector2
	local half = Look.BADGE / 2
	return Vector2.new(Look.CORNER + half, Look.CORNER + half)
end

function ItemCard.TopRight(width: number): Vector2
	local half = Look.BADGE / 2
	return Vector2.new(width - Look.CORNER - half, Look.CORNER + half)
end

-- The middle of the room over the band on a card `size` px: where the picture stands.
function ItemCard.PictureAt(size: Vector2): Vector2
	return Vector2.new(size.X / 2, math.round((size.Y - Look.BAND) / 2))
end

-- A chip in the top left corner (a price, ULT): `color`'s 1 px edge round ink and the text in `color`, or with
-- `isSolid` a flat block of `color` with ink text. `picture` (an EIcons name, or Roblox's flat Plus in the text's colour)
-- stands before the text.
function ItemCard.Chip(
	text: string,
	color: Color3,
	isSolid: boolean?,
	picture: string?,
	props: { [any]: any }?,
	isCompact: boolean?
): Frame
	local badge = if isCompact then Look.COMPACT_BADGE else Look.BADGE
	local words = if isCompact then Look.COMPACT_CHIP_TEXT else Look.CHIP_TEXT
	local glyph = if isCompact then Look.COMPACT_CHIP_PICTURE else Look.CHIP_PICTURE
	return create("Frame")({
		Name = "Chip",
		AutomaticSize = Enum.AutomaticSize.X,
		Position = UDim2.fromOffset(Look.CORNER, Look.CORNER),
		Size = UDim2.fromOffset(0, badge),
		BackgroundColor3 = if isSolid then color else Palette.Ink,
		BorderSizePixel = 0,
		ZIndex = 5,
		create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
		Components.Border(2, { { Name = "Edge", Px = 1, Color = color } }),
		-- The face's 1 px offset is counted in the automatic width; this is the edge's px on the right.
		create("UIPadding")({ PaddingRight = UDim.new(0, 1) }),
		-- Lays the picture and the words out inside the edge.
		create("Frame")({
			Name = "Face",
			AutomaticSize = Enum.AutomaticSize.X,
			Position = UDim2.fromOffset(1, 1),
			Size = UDim2.fromOffset(0, badge - 2),
			BackgroundTransparency = 1,
			BorderSizePixel = 0,
			create("UICorner")({ CornerRadius = UDim.new(0, 1) }),
			create("UIPadding")({ PaddingLeft = UDim.new(0, 6), PaddingRight = UDim.new(0, 7) }),
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				VerticalAlignment = Enum.VerticalAlignment.Center,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, 4),
			}),
			if picture
				then Components.Mark(picture, glyph, if isSolid then Palette.Ink else color, { LayoutOrder = 1 })
				else nil,
			create("TextLabel")({
				LayoutOrder = 2,
				AutomaticSize = Enum.AutomaticSize.X,
				Size = UDim2.fromOffset(0, words),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = words,
				TextColor3 = if isSolid then Palette.Ink else color,
				Text = text,
			}),
		}),
		props,
	})
end

local function nothing(): number
	return 0
end

function ItemCard.Build(spec: TSpec): TextButton
	local hand = spec.Hand
	local size = spec.Size
	local lit = spec.Lit
	local flash = spec.Flash
	local ring = spec.Ring
	local grown = spec.Grown
	local gained = spec.Pop
	local glowLift = spec.GlowLift
	local isSelected = spec.IsSelected
	local given = spec.Accent
	local accent: () -> Color3 = if type(given) == "function"
		then given
		else function(): Color3
			return given
		end
	local isWide = spec.IsWide == true
	local band = if spec.IsCompact then Look.COMPACT_BAND else Look.BAND
	local bandTop = if isWide then size.Y else size.Y - Look.EDGE - band
	local pop, strikePop = Hand.Kick(Gesture.POP_PERIOD, Gesture.POP_DAMPING)
	-- What a card that cannot be picked (the rail's) cannot do is not built. Picked, only its glow lifts and its
	-- brackets close: its name plate stays as it is (the user, 2026-11-30).
	local picked = nothing
	if isSelected and not isWide then
		picked = Hand.Spring(function(): number
			return if isSelected() then 1 else 0
		end, Gesture.PICK_PERIOD)
	end
	local pictureAt = if isWide
		then Vector2.new(size.Y / 2, size.Y / 2)
		else Vector2.new(size.X / 2, math.round((size.Y - band) / 2))
	local pictureBox = if isWide then Vector2.new(size.Y, size.Y) else Vector2.new(size.X, bandTop)
	local isRinging = if ring
		then derive(function(): boolean
			local at = ring()
			return at > 0 and at < 1
		end)
		else nil

	return Components.Button({
		Name = spec.Name,
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = spec.Position,
		Size = UDim2.fromOffset(size.X, size.Y),
		BackgroundTransparency = 1,
		ZIndex = spec.ZIndex or 3,
		Activated = function()
			hand.Commit()
			strikePop(Gesture.POP)
			if spec.Activated then spec.Activated() end
		end,
		-- Beside the hand's own SelectionGained (its light), not over it.
		if spec.OnSelected
			then vide.action(function(instance: Instance)
				(instance :: GuiButton).SelectionGained:Connect(spec.OnSelected)
			end)
			else nil,
		hand.Events,
		Components.Card({
			Accent = function()
				local color = accent()
				local share = Look.EDGE_SHARE
				return Color3.new(color.R * share, color.G * share, color.B * share)
			end,
			Glow = spec.Glow or accent,
			GlowTransparency = function()
				local lift = math.max(hand.Light(), if flash then flash() else 0)
				return math.max(
					Light.GLOW
						- Light.GLOW_LIT * lift
						- Light.GLOW_PICKED * picked()
						- (if glowLift then glowLift() else 0),
					0
				)
			end,
			Tint = Look.TINT,
			Band = if isWide then nil else band,
			Marks = true,
			Brackets = hand.Rise,
			BracketLength = Look.BRACKET_LENGTH,
			BracketTransparency = function()
				return Light.BRACKETS - Light.BRACKETS_LIT * hand.Light()
			end,
			BracketsClosed = isSelected,
		}, {
			Name = "Card",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({
				Scale = function()
					return (if grown then grown() else 1) * (hand.Scale() + (if gained then gained() else 0))
				end,
			}),
			-- A gain's one ring, the card's own outline grown off it.
			if ring
				then create("Frame")({
					Name = "Ring",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromScale(0.5, 0.5),
					Size = function()
						local grow = math.round(Gesture.RING_REACH * Motion.Out(math.clamp(ring(), 0, 1)))
						return UDim2.new(1, 2 * grow, 1, 2 * grow)
					end,
					BackgroundTransparency = 1,
					Visible = isRinging,
					create("UICorner")({ CornerRadius = UDim.new(0, 8) }),
					create("UIStroke")({
						Color = accent,
						Thickness = Gesture.RING_LINE,
						Transparency = ring,
					}),
				})
				else nil,
			Hand.WashLayer(hand, 3, 6),
			Components.Sheen(if spec.Sheen then Hand.Sheen(hand, spec.Sheen) else hand.Glint, 3),
			create("Frame")({
				Name = "Art",
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = function()
					return UDim2.fromOffset(pictureAt.X, pictureAt.Y - math.round(Gesture.PICTURE_LIFT * hand.Rise()))
				end,
				Size = UDim2.fromOffset(pictureBox.X, pictureBox.Y),
				BackgroundTransparency = 1,
				ZIndex = 4,
				create("UIScale")({
					Scale = function()
						return 1 + Gesture.PICTURE_GROW * hand.Rise() + pop()
					end,
				}),
				spec.Picture,
			}),
			create("TextLabel")({
				Name = "Title",
				AnchorPoint = if isWide then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5),
				Position = if isWide
					then UDim2.fromOffset(size.Y, size.Y / 2)
					else UDim2.fromOffset(size.X / 2, bandTop + band / 2),
				-- A one-line title's box is one line tall: scaled text wraps wherever two lines come out bigger.
				Size = if isWide
					then UDim2.fromOffset(size.X - size.Y - Look.WIDE_TITLE_INSET, Look.WIDE_TITLE_TEXT)
					elseif spec.IsCompact then UDim2.fromOffset(
						size.X - 2 * Look.TITLE_INSET,
						Look.COMPACT_TITLE_TEXT
					)
					else UDim2.fromOffset(size.X - 2 * Look.TITLE_INSET, band - 4),
				TextXAlignment = if isWide then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center,
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextScaled = true,
				-- A wide or compact card's title is one line, shrinking to fit; a card's wraps to a second in its band.
				TextWrapped = not isWide and not spec.IsCompact,
				LineHeight = 0.9,
				-- On a plate the name is white and edged in the plate's dark, which a lavender name did not read on.
				TextColor3 = function()
					if not isWide then return Palette.White end
					return if lit then Palette.Lavender:Lerp(Palette.White, lit()) else Palette.White
				end,
				Text = spec.Title,
				ZIndex = 5,
				if not isWide
					then create("UIStroke")({ Color = Color3.new(), Transparency = Light.PLATE_STROKE, Thickness = 1.5 })
					else nil,
				create("UITextSizeConstraint")({
					MaxTextSize = if spec.TitleMax
						then spec.TitleMax
						elseif isWide then Look.WIDE_TITLE_TEXT
						elseif spec.IsCompact then Look.COMPACT_TITLE_TEXT
						else Look.TITLE_TEXT,
				}),
			}),
			spec.Children,
			if flash
				then create("Frame")({
					Name = "Flash",
					Size = UDim2.fromScale(1, 1),
					BackgroundColor3 = Palette.White,
					BorderSizePixel = 0,
					ZIndex = 7,
					Visible = function()
						return flash() > 0.01
					end,
					BackgroundTransparency = function()
						return 1 - Light.FLASH * flash()
					end,
					create("UICorner")({ CornerRadius = UDim.new(0, 6) }),
				})
				else nil,
		}),
	}) :: TextButton
end

return ItemCard
