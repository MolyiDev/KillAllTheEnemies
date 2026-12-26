-- Words, numbers and the pictures beside them lettered as the world's billboard words are (WorldWords): a white face
-- whose lower half turns to its colour, an ink outline and a block of the colour's deep tone under it. Two labels for
-- the whole word, as the squad cards' count is; a picture is two, its baked under-layer and itself. For what changes
-- often or is short (a count, a price, a call): it moves as one piece, slamming down from big as it lands and white
-- cooling to its colours. No idle (the user's, 2026-12-19). It leans only where something happens or lands (a gain, a
-- spend, a count in a corner, the ultimate's word): names, titles, signs, rows and prices stand level (the user's
-- picks, 2026-12-19). Words that should come and go letter by letter are WorldWords'. The words are translated here
-- (UI/Translate's T: the labels are measured and fitted, so the engine's own translation is off on them).
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Icons = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Icons)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local effect = vide.effect
local source = vide.source
local untrack = vide.untrack

local Lettered = {}

local INK = Color3.fromRGB(14, 12, 18)
local WHITE = Color3.new(1, 1, 1)

-- The ink round a picture: copies of it this far off each way, as a share of the ink's thickness (WorldWords').
local OUTLINE = table.freeze({
	Vector2.new(1, 0),
	Vector2.new(-1, 0),
	Vector2.new(0, 1),
	Vector2.new(0, -1),
	Vector2.new(0.71, 0.71),
	Vector2.new(-0.71, 0.71),
	Vector2.new(0.71, -0.71),
	Vector2.new(-0.71, -0.71),
})

local Tune = table.freeze({
	-- WorldWords' block, lean and deep tone.
	DEEP_SHARE = 7 / 84,
	LEAN = -4,
	DEEP = 0.45,
	-- The face's lower half: this far to white (the billboards'), or deeper at a card's size and under, where the
	-- billboards' read as white (the squad count's).
	PALE = 0.62,
	PALER = 0.45,
	SMALL = 40,
	SMALL_PALE = 0.3,
	SMALL_PALER = 0.1,
	-- The outline's px at most: past it big letters read as stickers (the results' 100 px wave was "too much stroke").
	INK_MAX = 4,
	-- Landing: from POP times its size over SLAM, white cooling over COOL.
	POP = 1.6,
	SLAM = 0.2,
	COOL = 0.35,
	-- A light crossing the words (Shine): a band of the colour this far to white, over the middle BAND of the face.
	SHINE_PALE = 0.2,
	BAND = 0.08,
	-- An Amount's picture and the gap beside it, as shares of its letters.
	LEAD = 1.2,
	LEAD_GAP = 0.2,
})

-- The baked under-layer's cell (Assets/ui/rendered/build.py's LETTER_SCALE and LETTER_LIFT: change them together), and
-- the steps its weights are baked in (build.py's LETTERED, in hundredths).
local Under = table.freeze({
	SCALE = 0.8,
	LIFT = 8,
	STEP = 5,
})

-- A glyph's outline beside its words (a tab's, a title's, a stat's): the letters' 2 px ink round a 23 px glyph is
-- 125, and swamped its detail ("too much stroke").
Lettered.GLYPH_WEIGHT = 80
-- How long a landing runs, its cooling included.
Lettered.LAND_SECONDS = math.max(Tune.SLAM, Tune.COOL)

-- The missing bakes Studio has named already.
local warned: { [string]: boolean } = {}

-- Keys Words, Tracked and Picture read themselves; the rest goes on the frame holding the pieces.
local OWN_KEYS = table.freeze({
	Text = true,
	IsVerbatim = true,
	Size = true,
	Tracking = true,
	Color = true,
	Clock = true,
	SlamAt = true,
	IsHeld = true,
	IsLeaning = true,
	Ink = true,
	Shine = true,
	MaxWidth = true,
	Part = true,
	TextTransparency = true,
	TextXAlignment = true,
	ZIndex = true,
	Picture = true,
	Longest = true,
	LetterSize = true,
	Rotation = true,
	ImageTransparency = true,
	IsLetter = true,
	Weight = true,
	Tint = true,
	Lead = true,
	HasLead = true,
	Before = true,
})

export type TWords = {
	Text: string | () -> string,
	-- Drawn as it is, never translated: a player's name, a code, what a player typed.
	IsVerbatim: boolean?,
	-- The letters' size in px.
	Size: number,
	Color: Color3 | () -> Color3,
	-- When it lands (slams in, cooling from white), on its owner's clock: both or neither.
	Clock: (() -> number)?,
	SlamAt: (() -> number)?,
	-- Its row slams it (Lettered.Slam on the row, its glyph with it): only the white cooling is drawn here.
	IsHeld: boolean?,
	-- Leaning as the billboards do (see the header for which pieces lean).
	IsLeaning: boolean?,
	-- The outline's px, where a piece holds its own (else a share of the letters).
	Ink: number?,
	-- A light crossing the words: where its middle is across them, -1 (gone, left) to 1 (gone, right).
	Shine: (() -> number)?,
	-- The widest the words may draw (px): longer ones are shrunk to it about the frame's AnchorPoint.
	MaxWidth: (number | () -> number)?,
	-- Only the block ("Block") or only the face ("Face"): words lettered a label each (rolling digits) draw every
	-- block on a layer under every face, or a letter's ink paints over its neighbour's face.
	Part: ("Block" | "Face")?,
	TextTransparency: (number | () -> number)?,
	TextXAlignment: Enum.TextXAlignment?,
	-- The rest (Name, AnchorPoint, Position, ZIndex, LayoutOrder, Visible, children) goes on the frame holding the labels.
	[any]: any,
}

export type TPicture = {
	-- An EIcons picture (in its own colours) or a source of one, or one of Roblox's own flat marks (white, lettered as
	-- a letter is).
	Picture: string | () -> string?,
	-- Its longer side in px, and the size of the letters it stands by (its ink and block are theirs).
	Longest: number,
	LetterSize: number,
	Color: Color3 | () -> Color3,
	IsLeaning: boolean?,
	-- A white picture (Hot, Check, Arrow) whose face takes the words' face colours, as a letter's does; a flat mark
	-- always does.
	IsLetter: boolean?,
	-- The outline's px, where its words hold their own (it picks the baked weight as the letters' ink does).
	Ink: number?,
	-- The outline as a share of the picture (Under.STEP steps), in place of the letters' ink: a glyph beside words
	-- (Lettered.GLYPH_WEIGHT), whose letters' ink would swamp it.
	Weight: number?,
	-- The face's ImageColor3 (a reward out of reach, dimmed); the outline and block keep theirs.
	Tint: (Color3 | () -> Color3)?,
	-- Turned this much more, on its own.
	Rotation: (number | () -> number)?,
	ImageTransparency: (number | () -> number)?,
	[any]: any,
}

-- The outline's px round letters `size` px, and how far under them their block drops: room a holder leaves for them.
function Lettered.InkOf(size: number): number
	return math.clamp(math.round(size * Theme.INK_SHARE), 1, Tune.INK_MAX)
end

function Lettered.DeepOf(size: number): number
	return math.max(1, math.round(size * Tune.DEEP_SHARE))
end

-- The scale at `now` of what lands at `slamAt`, down from big to 1: for a row whose glyph and words land as one piece
-- (its words take IsHeld).
function Lettered.Slam(now: number, slamAt: number): number
	return Motion.Lerp(Tune.POP, 1, Motion.Decelerate(Motion.Progress(now, slamAt, Tune.SLAM)))
end

local function read(value: any): any
	return if type(value) == "function" then value() else value
end

-- The words in the player's language, read again as the language changes.
local function translated(text: string | () -> string): () -> string
	return function(): string
		return Translate.T(read(text))
	end
end

local function faceColors(color: Color3, hot: number, isSmall: boolean): ColorSequence
	local pale = color:Lerp(WHITE, if isSmall then Tune.SMALL_PALE else Tune.PALE):Lerp(WHITE, hot)
	local paler = color:Lerp(WHITE, if isSmall then Tune.SMALL_PALER else Tune.PALER):Lerp(WHITE, hot)
	return ColorSequence.new({
		ColorSequenceKeypoint.new(0, WHITE),
		ColorSequenceKeypoint.new(0.5, WHITE),
		ColorSequenceKeypoint.new(0.51, pale),
		ColorSequenceKeypoint.new(1, paler),
	})
end

local function restOf(props: { [any]: any }): { [any]: any }
	local rest = {}
	for key, value in props do
		if not OWN_KEYS[key] then rest[key] = value end
	end
	return rest
end

-- How far `text` at `size` px must shrink to draw within `maxWidth`, measured apart from the screen's UIScale (a
-- label's TextBounds comes back under it), again as the text changes.
local function fitOf(text: string | () -> string, size: number, maxWidth: number | () -> number): () -> number
	local fit = source(1)
	local asked = 0
	effect(function()
		local words, room = read(text), read(maxWidth)
		asked += 1
		local this = asked
		task.spawn(function()
			local params = Instance.new("GetTextBoundsParams")
			params.Font = Theme.Font.Display
			params.Size = math.max(1, size - TextSizeBoost())
			params.Width = 1e5
			params.Text = words
			local isMeasured, bounds = pcall(TextService.GetTextBoundsAsync, TextService, params)
			params:Destroy()
			-- A measure that comes back after a newer text's is dropped.
			if isMeasured and this == asked and bounds.X > 0 then fit(math.min(1, room / bounds.X)) end
		end)
	end)
	return fit
end

function Lettered.Words(props: TWords): Frame
	local size = props.Size
	local deep = Lettered.DeepOf(size)
	local ink = props.Ink or Lettered.InkOf(size)
	local isSmall = size <= Tune.SMALL
	local lean = if props.IsLeaning then Tune.LEAN else 0
	local clock, slamAt, shine = props.Clock, props.SlamAt, props.Shine
	local alignment = props.TextXAlignment or Enum.TextXAlignment.Center
	local transparency = props.TextTransparency or 0
	local zIndex = props.ZIndex or 1
	local text = if props.IsVerbatim then props.Text else translated(props.Text)

	local fit = if props.MaxWidth then fitOf(text, size, props.MaxWidth) else nil
	local slam = nil
	local hot: any = 0
	if clock and slamAt then
		slam = if props.IsHeld
			then nil
			else function(): number
				return Lettered.Slam(clock(), slamAt())
			end
		-- In tenths, so the cooling writes its gradient ten times, not every frame.
		hot = derive(function(): number
			return math.ceil(Motion.Fade(clock(), slamAt(), Tune.COOL) * 10) / 10
		end)
	end

	-- Every copy sizes itself to the words, held by the edge they are aligned to: one as wide as the frame (a Size of 1
	-- across) left the frame too wide under a scale above 1, and what stood beside the words (a stamp's tick, a key) off
	-- them (UI.md, "lettered words across the game").
	local share = if alignment == Enum.TextXAlignment.Left
		then 0
		elseif alignment == Enum.TextXAlignment.Right then 1
		else 0.5
	-- `color` is the text's own wherever it is one colour: a UIGradient on text is worked out letter by letter, and
	-- again for its outline (performance/phone, round 16), so only the face and the light have one.
	local function letters(name: string, drop: number, layer: number, color: any, extras: { any }): TextLabel
		return create("TextLabel")({
			Name = name,
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			AutoLocalize = false,
			TextColor3 = color,
			AnchorPoint = Vector2.new(share, 0),
			Position = UDim2.new(share, 0, 0, drop),
			Size = UDim2.fromOffset(0, size),
			AutomaticSize = Enum.AutomaticSize.X,
			TextSize = size,
			TextXAlignment = alignment,
			TextYAlignment = Enum.TextYAlignment.Center,
			Rotation = lean,
			Text = text,
			TextTransparency = transparency,
			ZIndex = layer,
			extras,
		})
	end

	local function outline(): UIStroke
		return create("UIStroke")({
			Color = INK,
			Thickness = ink,
			LineJoinMode = Enum.LineJoinMode.Round,
			Transparency = transparency,
		})
	end

	local light = nil
	if shine and props.Part ~= "Block" then
		-- A third copy over the face, seen only in its band, so the face keeps its own colours.
		light = letters("Shine", 0, zIndex + 2, WHITE, {
			Visible = function(): boolean
				return shine() > -1
			end,
			create("UIGradient")({
				Color = function(): ColorSequence
					return ColorSequence.new(read(props.Color):Lerp(WHITE, Tune.SHINE_PALE))
				end,
				Transparency = NumberSequence.new({
					NumberSequenceKeypoint.new(0, 1),
					NumberSequenceKeypoint.new(0.5 - Tune.BAND, 1),
					NumberSequenceKeypoint.new(0.5, 0),
					NumberSequenceKeypoint.new(0.5 + Tune.BAND, 1),
					NumberSequenceKeypoint.new(1, 1),
				}),
				Offset = function(): Vector2
					return Vector2.new(shine(), 0)
				end,
			}),
		})
	end

	return create("Frame")({
		Name = "Lettered",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, size + deep),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = zIndex,
		if slam or fit
			then create("UIScale")({
				Scale = function(): number
					return (if slam then slam() else 1) * (if fit then fit() else 1)
				end,
			})
			else nil,
		-- Sized by its words: this one stands at the frame's corner, so it holds the width the copies are placed by (a copy
		-- held by its middle or right edge alone leaves the frame short).
		create("TextLabel")({
			Name = "Measure",
			BackgroundTransparency = 1,
			FontFace = Theme.Font.Display,
			AutoLocalize = false,
			Size = UDim2.fromOffset(0, size),
			AutomaticSize = Enum.AutomaticSize.X,
			TextSize = size,
			Text = text,
			TextTransparency = 1,
			ZIndex = zIndex,
		}),
		if props.Part ~= "Face"
			then letters("Block", deep, zIndex, function(): Color3
				return read(props.Color):Lerp(INK, Tune.DEEP)
			end, { outline() })
			else nil,
		if props.Part ~= "Block"
			then letters("Face", 0, zIndex + 1, WHITE, {
				outline(),
				create("UIGradient")({
					Rotation = 90,
					Color = function(): ColorSequence
						return faceColors(read(props.Color), read(hot), isSmall)
					end,
				}),
			})
			else nil,
		light,
		restOf(props),
	})
end

export type TTracked = {
	Text: string | () -> string,
	-- Drawn as it is, never translated (Words').
	IsVerbatim: boolean?,
	Size: number,
	-- Px between letters (a button's spaced-out word: PLAY, CREATE).
	Tracking: number,
	Color: Color3 | () -> Color3,
	TextTransparency: (number | () -> number)?,
	ZIndex: number?,
	-- The rest (Name, AnchorPoint, Position, LayoutOrder, Visible, children) goes on the frame holding the rows.
	[any]: any,
}

local function lettersOf(words: string, part: "Block" | "Face", layer: number, props: TTracked): { Instance }
	local letters: { Instance } = {}
	local count = 0
	-- By character, not byte: a letter may be more than one.
	for _, code in utf8.codes(words) do
		count += 1
		letters[count] = Lettered.Words({
			Text = utf8.char(code),
			IsVerbatim = true,
			Size = props.Size,
			Color = props.Color,
			TextTransparency = props.TextTransparency,
			Part = part,
			LayoutOrder = count,
			ZIndex = layer,
		})
	end

	return letters
end

-- The room Tracked needs for `text`, already in the language drawn. TextFit's measure runs a little wide, which holds a
-- small screen's rounding of each letter's box up to a whole px.
function Lettered.TrackedWidth(text: string, size: number, tracking: number): number
	return math.ceil(TextFit.Width(text, size)) + (utf8.len(text) or #text) * tracking
end

-- Words spaced out a letter at a time, lettered: a TextLabel has no tracking, so each letter is its own, every block on
-- a row under every face (a letter's ink would paint over its neighbour's face, as the Gold counter's digits did).
function Lettered.Tracked(props: TTracked): Frame
	local zIndex = props.ZIndex or 1
	local function row(part: "Block" | "Face", layer: number): Frame
		-- Cut into letters again when the language changes.
		local function letters(): { Instance }
			local text = read(props.Text)
			local words = if props.IsVerbatim then text else Translate.T(text)
			return untrack(function()
				return lettersOf(words, part, layer, props)
			end)
		end

		return create("Frame")({
			Name = part,
			BackgroundTransparency = 1,
			Size = UDim2.fromScale(0, 1),
			AutomaticSize = Enum.AutomaticSize.X,
			ZIndex = layer,
			create("UIListLayout")({
				FillDirection = Enum.FillDirection.Horizontal,
				SortOrder = Enum.SortOrder.LayoutOrder,
				Padding = UDim.new(0, props.Tracking),
			}),
			letters,
		})
	end

	-- The two rows lie on each other, the faces' over the blocks'.
	return create("Frame")({
		Name = "Tracked",
		BackgroundTransparency = 1,
		Size = UDim2.fromOffset(0, props.Size + Lettered.DeepOf(props.Size)),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = zIndex,
		row("Block", zIndex),
		row("Face", zIndex + 2),
		restOf(props),
	})
end

-- A white picture's face in the words' face colours, its split across the screen whichever way it is turned.
local function faceGradient(props: TPicture, rotation: any): UIGradient
	return create("UIGradient")({
		Rotation = if type(rotation) == "function"
			then function(): number
				return 90 - rotation()
			end
			else 90 - rotation,
		Color = function(): ColorSequence
			return faceColors(read(props.Color), 0, props.LetterSize <= Tune.SMALL)
		end,
	})
end

-- The outline's px round the picture: its Weight's share of it, else its words' ink.
local function inkOf(props: TPicture): number
	if props.Weight then return props.Weight / 100 * Theme.INK_SHARE * props.Longest end
	return props.Ink or Lettered.InkOf(props.LetterSize)
end

-- The copies' way (tinted copies of the picture: 18 ImageLabels), kept for a picture with no baked under-layer (a
-- flat mark, or one not yet in build.py's LETTERED: Studio prints it).
local function copiesOf(props: TPicture, rotation: any, deepColor: any, box: UDim2): { Instance }
	local name = props.Picture
	local isMark = type(name) == "string" and Components.IsFlatMark(name)
	local isLetter = isMark or props.IsLetter == true
	local letterSize = props.LetterSize
	local deep = Lettered.DeepOf(letterSize)
	local ink = inkOf(props)
	local transparency = props.ImageTransparency or 0
	local zIndex = props.ZIndex or 1

	local function copy(color: any, layer: number, offset: Vector2, extras: { any }?): ImageLabel
		local imageProps = {
			Name = "Copy",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.new(0.5, math.round(offset.X), 0.5, math.round(offset.Y)),
			Size = box,
			Rotation = rotation,
			ImageColor3 = color,
			ImageTransparency = transparency,
			ZIndex = zIndex + layer,
			extras or {},
		}
		return if isMark then Components.Icon(name :: string, imageProps) else Components.Picture(name, imageProps)
	end

	local copies: { Instance } = {}
	local count = 0
	local under = Vector2.new(0, deep)
	for _, way in OUTLINE do
		count += 1
		copies[count] = copy(INK, 0, under + way * ink)
	end
	count += 1
	copies[count] = copy(deepColor, 1, under)
	for _, way in OUTLINE do
		count += 1
		copies[count] = copy(INK, 2, way * ink)
	end
	count += 1
	copies[count] =
		copy(props.Tint or WHITE, 3, Vector2.zero, if isLetter then { faceGradient(props, rotation) } else nil)
	return copies
end

-- Where the under-layer's middle goes in its frame: `lift` px down the picture's turned way.
local function underPlace(lift: number, rotation: number): UDim2
	local turned = math.rad(rotation)
	return UDim2.new(0.5, -lift * math.sin(turned), 0.5, lift * math.cos(turned))
end

-- The baked under-layer's entry for `name` at `weight` (Icons.Pictures' `<name>Under<weight>`), nil where build.py has
-- none.
local function underOf(name: string?, weight: number): any
	if not name then return nil end
	return Icons.Pictures[`{name}Under{weight}`]
end

local function warnMissing(name: string, weight: number)
	local key = `{name}Under{weight}`
	if warned[key] or not RunService:IsStudio() then return end
	warned[key] = true
	print(`[LETTER-MISS] {key}: no baked under-layer (Assets/ui/rendered/build.py LETTERED)`)
end

-- The baked way: the under-layer build.py bakes for `weight` and the picture over it.
local function bakedOf(props: TPicture, weight: number, box: UDim2, rotation: any, deepColor: any): { Instance }
	local name = props.Picture
	local transparency = props.ImageTransparency or 0
	local zIndex = props.ZIndex or 1
	local under = derive(function(): any
		return underOf(read(name), weight)
	end)
	-- The under-layer's cell holds the picture LETTER_SCALE as big and LETTER_LIFT px above its middle: drawn
	-- that much bigger, its middle carried down the picture's turned way.
	local side = box.X.Offset / Under.SCALE
	local lift = Under.LIFT / Icons.PICTURE_CELL_SIZE.Y * side
	return {
		create("ImageLabel")({
			Name = "Under",
			BackgroundTransparency = 1,
			AnchorPoint = Vector2.new(0.5, 0.5),
			Size = UDim2.fromOffset(side, side),
			Position = if type(rotation) == "function"
				then function(): UDim2
					return underPlace(lift, rotation())
				end
				else underPlace(lift, rotation),
			Rotation = rotation,
			Image = function(): string
				local found = under()
				return if found then found.Image else ""
			end,
			ImageRectOffset = function(): Vector2
				local found = under()
				return if found then found.Offset else Vector2.zero
			end,
			ImageRectSize = Icons.PICTURE_CELL_SIZE,
			ScaleType = Enum.ScaleType.Fit,
			ImageColor3 = deepColor,
			ImageTransparency = transparency,
			ZIndex = zIndex,
		}),
		Components.Picture(name, {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = box,
			Rotation = rotation,
			ImageColor3 = props.Tint,
			ImageTransparency = transparency,
			ZIndex = zIndex + 1,
			if props.IsLetter then faceGradient(props, rotation) else nil,
		}),
	}
end

-- A picture beside lettered words, lettered with them as the chests' coin is: an ink outline round it and its block in
-- the words' deep tone, its face in its own colours (a white picture with IsLetter takes the words' face). Two
-- ImageLabels: the under-layer build.py bakes (one bevelled outline round the picture and its block swept down under
-- it, the block white so the deep tone tints it) and the picture over it.
function Lettered.Picture(props: TPicture): Frame
	local name = props.Picture
	local isMark = type(name) == "string" and Components.IsFlatMark(name)
	local box = if isMark then Components.GlyphBox(props.Longest) else Components.PictureBox(props.Longest)
	-- The letters' ink over the picture's share, in the steps it is baked in: the outline the copies drew.
	local weight = math.round(inkOf(props) / (Theme.INK_SHARE * props.Longest) * 100 / Under.STEP) * Under.STEP
	local lean = if props.IsLeaning then Tune.LEAN else 0
	local turn = props.Rotation or 0
	local zIndex = props.ZIndex or 1

	-- Written once where nothing turns or changes colour (a head tag's, a sign's), as a binding only where it does.
	local rotation: any = if type(turn) == "function"
		then function(): number
			return lean + turn()
		end
		else lean + turn
	local deepColor: any = if type(props.Color) == "function"
		then function(): Color3
			return (props.Color :: () -> Color3)():Lerp(INK, Tune.DEEP)
		end
		else (props.Color :: Color3):Lerp(INK, Tune.DEEP)

	local pieces: any
	-- Roblox's own marks are glyphs build.py cannot bake: always the copies.
	if isMark then
		pieces = copiesOf(props, rotation, deepColor, box)
	elseif type(name) == "string" then
		if underOf(name, weight) then
			pieces = bakedOf(props, weight, box, rotation, deepColor)
		else
			warnMissing(name, weight)
			pieces = copiesOf(props, rotation, deepColor, box)
		end
	else
		-- A source: the copies stand in while what it names has no bake, or it would draw bare.
		local isBaked = derive(function(): boolean
			local current = (name :: () -> string?)()
			if current and not underOf(current, weight) then
				warnMissing(current, weight)
				return false
			end
			return true
		end)
		pieces = vide.switch(isBaked)({
			[true] = function()
				return bakedOf(props, weight, box, rotation, deepColor)
			end,
			[false] = function()
				return copiesOf(props, rotation, deepColor, box)
			end,
		})
	end

	return create("Frame")({
		Name = "LetteredPicture",
		BackgroundTransparency = 1,
		Size = box,
		ZIndex = zIndex,
		pieces,
		restOf(props),
	})
end

-- An amount of a currency: its picture, then the number, never the currency's word ("+73 GEMS"). `Lead` is the picture
-- (an EIcons name, or a flat mark: Robux) and `Before` the words ahead of it, translated here (FRIEND BOOST); `HasLead`,
-- a source, says whether those two show now (nil: always). Text (in the player's language already), Size, Color,
-- MaxWidth (the number's alone) and TextTransparency are Words', every other key the row's.
function Lettered.Amount(props: TWords): Frame
	local size = props.Size
	local zIndex = props.ZIndex or 1
	local hasLead = props.HasLead

	return create("Frame")({
		Name = "Amount",
		BackgroundTransparency = 1,
		-- As tall as Words, the picture standing out of it, so it takes a line's place and moves nothing round it.
		Size = UDim2.fromOffset(0, size + Lettered.DeepOf(size)),
		AutomaticSize = Enum.AutomaticSize.X,
		ZIndex = zIndex,
		create("UIListLayout")({
			FillDirection = Enum.FillDirection.Horizontal,
			VerticalAlignment = Enum.VerticalAlignment.Center,
			Padding = UDim.new(0, math.round(size * Tune.LEAD_GAP)),
			SortOrder = Enum.SortOrder.LayoutOrder,
		}),
		if props.Before
			then {
				Lettered.Words({
					Text = props.Before,
					Size = size,
					Color = props.Color,
					TextTransparency = props.TextTransparency,
					Visible = hasLead,
					ZIndex = zIndex,
				}),
				-- One more gap: the picture stands nearer its number than the words before it.
				create("Frame")({
					Name = "Gap",
					LayoutOrder = 1,
					Size = UDim2.fromOffset(0, 1),
					BackgroundTransparency = 1,
					Visible = hasLead,
				}),
			}
			else nil,
		Lettered.Picture({
			LayoutOrder = 2,
			Picture = props.Lead,
			Longest = math.round(size * Tune.LEAD),
			LetterSize = size,
			Weight = Lettered.GLYPH_WEIGHT,
			Color = props.Color,
			ImageTransparency = props.TextTransparency,
			Visible = hasLead,
			ZIndex = zIndex,
		}),
		Lettered.Words({
			LayoutOrder = 3,
			Text = props.Text,
			IsVerbatim = true,
			Size = size,
			MaxWidth = props.MaxWidth,
			Color = props.Color,
			TextTransparency = props.TextTransparency,
			ZIndex = zIndex,
		}),
		restOf(props),
	})
end

return Lettered
