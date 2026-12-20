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
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local Hand = require(script.Parent.Hand)
local Lettered = require(script.Parent.Lettered)
local Motion = require(script.Parent.Motion)
local Theme = require(script.Parent.Theme)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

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
	-- A title's lines stand this far apart, closer than a measure lays them.
	TITLE_LINE_HEIGHT = 0.9,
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
	CORNER = 8,
	BADGE = 30,
	CHIP_TEXT = 20,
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

-- A title as drawn: its lines, cut by `\n`, and its size.
type TTitle = { Text: string, Size: number }

export type TSpec = {
	-- The instance's name.
	Name: string,
	-- The card's outer drawn rect, edge included.
	Size: Vector2,
	Position: any,
	-- A source for a card that must stand over its neighbours for a while (a burst thrown past its outline).
	ZIndex: (number | () -> number)?,
	Hand: Hand.TReaction,
	Accent: Color3 | () -> Color3,
	-- The glow's colour where it is not the accent.
	Glow: (Color3 | () -> Color3)?,
	Title: string | () -> string,
	-- The most the title may grow to, for a set of cards drawn at one size (ItemCard.TitleFit). nil: the card's own.
	TitleMax: (() -> number)?,
	-- The title's own most size in place of the card's (Look.TITLE_TEXT): a card whose name is one short word (the
	-- lobby's rail).
	TitleSize: number?,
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
ItemCard.Look = Look

-- Each title's layout by text, room, most size and line count (`layoutOf`): a source, nil until measured.
local layouts: { [string]: any } = {}

-- `text` in Font.Display at the biggest size up to `most` that fits a box `room` px at 1080: on one line with
-- `isOneLine`, else broken between words into lines within its width and height. Under TextFit.LEAST (or `most` where
-- that is less) only for a word that fits no line: a one-line title that `canBreak` takes a second line first. The
-- lines are cut once, here, and drawn unwrapped at a fixed size: scaled text under a UITextSizeConstraint, which bounds
-- the size after the UIScales, wrapped onto another line as a card shrank under a press. Yields.
local function layOut(text: string, room: Vector2, most: number, isOneLine: boolean, canBreak: boolean?): TTitle
	local width = room.X
	local params = Instance.new("GetTextBoundsParams")
	params.Font = Font.Display
	params.Width = 0

	local function measure(line: string, textSize: number): Vector2
		params.Text = line
		params.Size = textSize
		return TextService:GetTextBoundsAsync(params)
	end

	-- Greedy, as the engine wraps: each word goes on the line before it while the line still fits.
	local function wrap(textSize: number, isOne: boolean): string?
		if isOne then return if measure(text, textSize).X <= width then text else nil end

		local lines = {}
		local count = 0
		local line: string? = nil
		for word in string.gmatch(text, "%S+") do
			if measure(word, textSize).X > width then return nil end
			local joined = if line then `{line} {word}` else word
			if line and measure(joined, textSize).X > width then
				count += 1
				lines[count] = line
				joined = word
			end
			line = joined
		end
		if line then
			count += 1
			lines[count] = line
		end

		local laid = table.concat(lines, "\n")
		return if measure(laid, textSize).Y * Look.TITLE_LINE_HEIGHT <= room.Y then laid else nil
	end

	local function fit(isOne: boolean, from: number, least: number): (string?, number)
		local size = from
		local laid = wrap(size, isOne)
		while not laid and size > least do
			size -= 1
			laid = wrap(size, isOne)
		end
		return laid, size
	end

	local least = math.min(most, TextFit.LEAST)
	local laid, size = fit(isOneLine, most, least)
	if not laid and isOneLine and canBreak then
		laid, size = fit(false, most, least)
	end
	-- A word too long for the card's width at the least size (no space to break it at): smaller, not out of the card.
	if not laid then
		laid, size = fit(isOneLine and not canBreak, least, 8)
	end

	params:Destroy()
	return { Text = laid or text, Size = size }
end

-- The source of `text`'s layout (layOut), measured once off the thread for every card that asks.
local function layoutOf(
	text: string,
	room: Vector2,
	most: number,
	isOneLine: boolean,
	canBreak: boolean?
): () -> TTitle?
	local key = `{text}|{room.X}|{room.Y}|{most}|{isOneLine}|{canBreak}`
	local found = layouts[key]
	if found then return found end
	local laid = vide.source(nil :: TTitle?)
	layouts[key] = laid
	-- Deferred: a measure that does not yield would set the source inside the derive that asked for it.
	task.defer(function()
		local isMeasured, result = pcall(layOut, text, room, most, isOneLine, canBreak)
		laid(if isMeasured then result else { Text = text, Size = most })
	end)
	return laid
end

-- The box a card `size` big lays its title in: a card's band, or one line on a wide card. A compact card's title is
-- one line, broken onto a second (its band holds two) rather than shrunk under the least size.
local function titleRoom(size: Vector2, isCompact: boolean?, isWide: boolean?): Vector2
	if isWide then return Vector2.new(size.X - size.Y - Look.WIDE_TITLE_INSET, Look.WIDE_TITLE_TEXT) end
	if isCompact then return Vector2.new(size.X - 2 * Look.TITLE_INSET, Look.COMPACT_BAND) end
	return Vector2.new(size.X - 2 * Look.TITLE_INSET, Look.BAND - 4)
end

-- The one size a set of cards `size` big draws its titles at (TitleMax): the biggest, up to a card's title size, that
-- fits every one of `titles` in its band, wrapping to a second line on a card, on a compact one only past the least.
-- A row whose names each shrank to fit read as names at three sizes (the user, 2026-11-30). Measured off the thread;
-- the card's own size until then.
function ItemCard.TitleFit(titles: { string }, size: Vector2, isCompact: boolean?): () -> number
	local most = if isCompact then Look.COMPACT_TITLE_TEXT else Look.TITLE_TEXT
	local fitted = vide.source(most)
	local room = titleRoom(size, isCompact)
	task.spawn(function()
		local best = most
		for _, text in titles do
			local isMeasured, laid = pcall(layOut, Translate.T(text), room, best, isCompact == true, isCompact == true)
			-- A word too long for any line at the least size shrinks on its own card, not every card's.
			if isMeasured then best = math.max(laid.Size, math.min(most, TextFit.LEAST)) end
		end
		fitted(best)
	end)
	return fitted
end

-- The size `text` (in the language drawn: Translate.T) is drawn at on one line `width` px wide, `most` where it fits:
-- for a name on a card of its own. Read inside a derive.
function ItemCard.LineFit(text: string, width: number, most: number): number
	local laid = layoutOf(text, Vector2.new(width, most * 2), most, true)()
	return if laid then laid.Size else most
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

-- A chip in the top left corner (a price, ULT): a quiet word tag in `color` (Components.Tag), or with `isSolid` a strong
-- one with ink words. `picture` (an EIcons name, or Roblox's flat Plus in the words' colour) stands before the words.
function ItemCard.Chip(
	text: string,
	color: Color3,
	isSolid: boolean?,
	picture: string?,
	props: { [any]: any }?,
	isCompact: boolean?
): Frame
	return Components.Tag({
		Accent = color,
		IsQuiet = not isSolid,
		IsInk = isSolid == true,
		Text = text,
		Icon = picture,
		Height = if isCompact then Look.COMPACT_BADGE else Look.BADGE,
		TextSize = if isCompact then Look.COMPACT_CHIP_TEXT else Look.CHIP_TEXT,
	}, {
		Name = "Chip",
		Position = UDim2.fromOffset(Look.CORNER, Look.CORNER),
		ZIndex = 5,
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
	-- The title's lines and size, cut at rest (layOut); nothing is drawn until they are measured, which a card being dealt
	-- in from nothing never shows.
	local room = titleRoom(size, spec.IsCompact, isWide)
	local mostTitle = if spec.TitleSize
		then spec.TitleSize
		elseif isWide then Look.WIDE_TITLE_TEXT
		elseif spec.IsCompact then Look.COMPACT_TITLE_TEXT
		else Look.TITLE_TEXT
	local isOneLine = isWide or spec.IsCompact == true
	local givenTitle = spec.Title
	local titleMax = spec.TitleMax
	-- Laid out in the player's language, so its lines are drawn as they are.
	local title = derive(function(): TTitle?
		local text = Translate.T(if type(givenTitle) == "function" then givenTitle() else givenTitle)
		local most = if titleMax then math.min(titleMax(), mostTitle) else mostTitle
		return layoutOf(text, room, most, isOneLine, spec.IsCompact == true)()
	end)
	local titleAnchor = if isWide then Vector2.new(0, 0.5) else Vector2.new(0.5, 0.5)
	local titleAt = if isWide
		then UDim2.fromOffset(size.Y, size.Y / 2)
		else UDim2.fromOffset(size.X / 2, bandTop + band / 2)
	local titleAlignment = if isWide then Enum.TextXAlignment.Left else Enum.TextXAlignment.Center
	local titleLines = derive(function(): { string }
		local laid = title()
		return if laid then string.split(laid.Text, "\n") else {}
	end)
	-- Line `index` of the title, the lines standing as one block about the room's middle.
	local function titleLine(index: number): Frame
		return Lettered.Words({
			Name = `Line{index}`,
			AnchorPoint = Vector2.new(if isWide then 0 else 0.5, 0.5),
			Position = function()
				local count = math.max(#titleLines(), 1)
				local offset = (index - (count + 1) / 2) * mostTitle * Look.TITLE_LINE_HEIGHT
				return UDim2.new(if isWide then 0 else 0.5, 0, 0.5, math.round(offset))
			end,
			Text = function()
				return titleLines()[index] or ""
			end,
			IsVerbatim = true,
			Size = mostTitle,
			Color = function(): Color3
				if isWide and lit then return Palette.Lavender:Lerp(accent(), lit()) end
				return accent()
			end,
			TextXAlignment = titleAlignment,
			ZIndex = 5,
		})
	end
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
			-- Lettered in the accent, a line a piece (each with its own white top), in the lines and size layOut cut:
			-- drawn at the most size and scaled down to it, a lettered word's size being fixed.
			create("Frame")({
				Name = "Title",
				AnchorPoint = titleAnchor,
				Position = titleAt,
				Size = UDim2.fromOffset(room.X, room.Y),
				BackgroundTransparency = 1,
				ZIndex = 5,
				create("UIScale")({
					Scale = function()
						local laid = title()
						return if laid then laid.Size / mostTitle else 1
					end,
				}),
				titleLine(1),
				if isWide then nil else titleLine(2),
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
