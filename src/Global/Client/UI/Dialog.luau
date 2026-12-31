--!nonstrict
-- A question over a screen (UIMatt.md, Settings - Reset Confirm, made the one dialog): a second dim, his panel with a
-- tile, a title and a few words, a quiet way back on the left and the answer on the right. It comes forward out of the
-- screen behind it, the tile throws one ring, and the words and buttons drop in after it, as every screen's pieces do
-- (ScreenMotion). A click on the dim is the way back. The settings' RESET ALL and the shop's free trials ask through it.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local TextService = game:GetService("TextService")
local vide = require(ReplicatedStorage.Packages.vide)
local Components = require(script.Parent.Components)
local DetailParts = require(script.Parent.DetailParts)
local Hand = require(script.Parent.Hand)
local Motion = require(script.Parent.Motion)
local ScreenMotion = require(script.Parent.ScreenMotion)
local Sentence = require(script.Parent.Sentence)
local Theme = require(script.Parent.Theme)
local TextSizeBoost = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextSizeBoost)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress
local Lerp = Motion.Lerp

-- The tile: a picture (an EIcons name) on a card of its accent, `Edge` its edge's colour.
export type TTile = {
	Picture: string | () -> string?,
	Accent: Color3,
	Edge: Color3,
	-- Px, his 95 for a warning; a thing for sale stands bigger.
	Size: number?,
	-- The picture's share of the tile (his warning 57 of 95).
	Share: number?,
}

export type TSpec = {
	-- The Frame's name (a controller's pad finds the dialog by it).
	Name: string?,
	IsOpen: () -> boolean,
	-- When it last opened or shut, and the clock it reads (UiClock time).
	ToggledAt: () -> number,
	Now: () -> number,
	Tile: TTile,
	Title: string | () -> string,
	Body: string | () -> string,
	-- Lines of body words to make room for: his two, more for a longer answer (more again where the player's language
	-- wraps the words to more).
	BodyLines: number?,
	-- Px from the body's foot to the buttons, his 74 unless said: less under words that already fill the panel.
	ButtonsGap: number?,
	-- The left button and what a press of it (or of the dim) does: a word for the quiet way back, or a button of the
	-- owner's own, built as Answer is (one that is held).
	Back: string | (props: { [any]: any }) -> GuiObject,
	OnBack: () -> (),
	-- The answer's button, built placed by its middle and sized to `props` (Dialog.Slab, or the settings' own).
	Answer: (props: { [any]: any }) -> GuiObject,
}

-- His drawn rects in px at 1080, from the modal's top left corner.
local Layout = table.freeze({
	WIDTH = 640,
	TILE_TOP = 32,
	TILE_SIZE = 95,
	PICTURE_SHARE = 57 / 95,
	-- Under the tile, then under the title, then under the body; the bottom's room.
	TITLE_GAP = 22,
	TITLE_SIZE = 41,
	-- Centred, then this far right of it, as his is.
	TITLE_X = 3,
	BODY_GAP = 53,
	BODY_X = 50,
	BODY_WIDTH = 540,
	BODY_LINE = 22,
	-- His two lines took 44 px; each line more takes this.
	BODY_LINE_STEP = 26,
	BODY_LINES = 2,
	BUTTONS_GAP = 74,
	BOTTOM = 26,
	CANCEL_X = 40,
	CANCEL_SIZE = Vector2.new(268, 72),
	CANCEL_TEXT_SIZE = 27,
	ANSWER_X = 330,
	ANSWER_SIZE = Vector2.new(270, 74),
	-- The room round the panel inside the group that fades it, for its shadow and brackets (a CanvasGroup clips).
	MARGIN = 48,
})

local Timing = table.freeze({
	-- The modal comes forward from a little small and goes back a little small, fading on the clock both ways.
	OPEN = 0.28,
	FADE = 0.2,
	FROM_SCALE = 0.94,
	CLOSE = 0.16,
	TO_SCALE = 0.97,
	DIM = 0.6,
	-- The tile lands, flares and throws its one ring; the words and the buttons drop in after it.
	TILE_DELAY = 0.06,
	TILE = 0.3,
	TILE_FROM = 0.8,
	RING_DELAY = 0.2,
	RING = 0.55,
	RING_GROW = 26,
	FLARE = 0.6,
	TITLE_DELAY = 0.1,
	BODY_DELAY = 0.15,
	BUTTONS_DELAY = 0.2,
	WORDS = 0.3,
	DROP = 10,
	-- Every gesture of an open or a shut is over by now.
	SETTLED = 1,
	-- An answer slab's light crosses it this often while the dialog waits, starting a beat after it lands.
	CALL_EVERY = 2.6,
	CALL_AT = 1.1,
	CALL = 0.6,
	SLAB_GLYPH = 30,
})

local Dialog = {}

Dialog.Timing = Timing

local function text(value: string | () -> string): () -> string
	if type(value) == "function" then return value end
	return function(): string
		return value
	end
end

-- How many lines `words` (source words, as the engine draws them translated) wrap to in the player's language, their
-- markup left out. Measured in GothamBlack, a little wider than the body's face, so the box is never a line short.
local function linesOf(words: string): number
	local plain = string.gsub(Translate.T(words), "%b<>", "")
	if plain == "" then return 0 end
	local isMeasured, bounds = pcall(
		TextService.GetTextSize,
		TextService,
		plain,
		math.max(1, Layout.BODY_LINE - TextSizeBoost()),
		Enum.Font.GothamBlack,
		Vector2.new(Layout.BODY_WIDTH, 1e4)
	)
	if not isMeasured then return 0 end

	return math.ceil(bounds.Y / Layout.BODY_LINE - 0.25)
end

-- Where each piece stands for a tile of `tileSize`, `lines` of body and `buttonsGap` under it: the title's, the body's and
-- the buttons' tops, and the whole height.
local function placesOf(tileSize: number, lines: number, buttonsGap: number): (number, number, number, number, number)
	local titleY = Layout.TILE_TOP + tileSize + Layout.TITLE_GAP
	local bodyY = titleY + Layout.BODY_GAP
	local bodyHeight = Layout.BODY_LINE * 2 + (lines - 2) * Layout.BODY_LINE_STEP
	local buttonsY = bodyY + bodyHeight + buttonsGap
	local height = buttonsY + Layout.ANSWER_SIZE.Y + Layout.BOTTOM

	return titleY, bodyY, bodyHeight, buttonsY, height
end

-- The tile and four brackets standing off it, the ring it throws and its flare. `elapsed` is the seconds since the
-- dialog was opened or shut.
local function tile(spec: TSpec, elapsed: () -> number, width: number): Frame
	local look = spec.Tile
	local size = look.Size or Layout.TILE_SIZE
	local function since(delay: number, seconds: number): number
		if not spec.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end

	return create("Frame")({
		Name = "Tile",
		AnchorPoint = Vector2.new(0.5, 0.5),
		-- His tile's left edge is a whole px, its middle on the half (272 + 47.5 in 640).
		Position = UDim2.fromOffset(math.floor((width - size) / 2) + size / 2, Layout.TILE_TOP + size / 2),
		Size = UDim2.fromOffset(size, size),
		BackgroundTransparency = 1,
		ZIndex = 2,
		create("Frame")({
			Name = "Ring",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local grow = 2 * Timing.RING_GROW * Motion.Out(since(Timing.RING_DELAY, Timing.RING))
				return UDim2.new(1, grow, 1, grow)
			end,
			BackgroundTransparency = 1,
			create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
			create("UIStroke")({
				Color = look.Accent,
				Thickness = 1.5,
				ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
				Transparency = function()
					return Lerp(0.15, 1, Motion.Out(since(Timing.RING_DELAY, Timing.RING)))
				end,
			}),
		}),
		Components.Card({
			Accent = look.Edge,
			Edge = 2,
			Tint = 0.45,
			Glow = look.Accent,
			Brackets = true,
			BracketLength = 16,
			GlowTransparency = function()
				return Lerp(0.3, 0.6, Motion.Out(since(Timing.RING_DELAY, Timing.FLARE)))
			end,
		}, {
			Name = "Face",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = UDim2.fromScale(1, 1),
			create("UIScale")({
				Scale = function()
					return Lerp(Timing.TILE_FROM, 1, Motion.Decelerate(since(Timing.TILE_DELAY, Timing.TILE)))
				end,
			}),
			Components.Picture(look.Picture, {
				AnchorPoint = Vector2.new(0.5, 0.5),
				Position = UDim2.new(0.5, 0, 0.5, -1),
				Size = Components.PictureBox(math.round(size * (look.Share or Layout.PICTURE_SHARE))),
				ZIndex = 3,
			}),
		}),
	})
end

-- His dark way back: a quiet panel beside the answer, its top `buttonsUp` px over the window's foot. Under the hand its
-- edge and its word come alight.
local function backButton(spec: TSpec, buttonsUp: number): GuiObject
	local back = spec.Back
	local position = UDim2.new(0, Layout.CANCEL_X + Layout.CANCEL_SIZE.X / 2, 1, -buttonsUp + Layout.CANCEL_SIZE.Y / 2)
	local size = UDim2.fromOffset(Layout.CANCEL_SIZE.X, Layout.CANCEL_SIZE.Y)
	if type(back) == "function" then return back({ Position = position, Size = size }) end

	local events, isHovered, isPressed = Hand.Track()
	local hover = Hand.Spring(function()
		return if isHovered() then 1 else 0
	end, 0.18)
	local scale = Hand.Spring(function()
		return if isPressed() then 0.96 elseif isHovered() then 1.03 else 1
	end, 0.14, 0.85)

	return Components.Button({
		Name = "Cancel",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = position,
		Size = size,
		BackgroundTransparency = 1,
		Activated = spec.OnBack,
		events,
		create("UIScale")({ Scale = scale }),
		Components.DarkPlate({
			Brackets = true,
			Stroke = function()
				return Palette.EdgePink:Lerp(Palette.Pink, hover())
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			create("TextLabel")({
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.CANCEL_TEXT_SIZE,
				Text = spec.Back,
				ZIndex = 2,
				TextColor3 = function()
					return Palette.Lavender:Lerp(Palette.White, hover())
				end,
			}),
		}),
	}) :: TextButton
end

-- The answer as one of his glossy slabs: `glyph` (an EIcons name, "Robux" for its flat mark, nil for none) and `word`
-- (may change), `kind` its colour (Components.Slab's), a light crossing it every Timing.CALL_EVERY while `isOpen` and
-- `now` say the dialog waits. Placed by its middle by `props`.
function Dialog.Slab(
	glyph: any?,
	word: string | () -> string,
	kind: string | () -> string,
	onPress: () -> (),
	isOpen: () -> boolean,
	now: () -> number,
	props: { [any]: any }
): TextButton
	local hand = Hand.React("Take")
	local openedAt = derive(function(): number
		return if isOpen() then now() else -math.huge
	end)
	local call = function(): number
		if not isOpen() then return 1 end
		local since = now() - openedAt() - Timing.CALL_AT
		if since < 0 then return 1 end
		return Progress(since % Timing.CALL_EVERY, 0, Timing.CALL)
	end

	return Components.Button({
		Name = "Answer",
		AnchorPoint = Vector2.new(0.5, 0.5),
		BackgroundTransparency = 1,
		Activated = function()
			hand.Commit()
			onPress()
		end,
		hand.Events,
		create("UIScale")({ Scale = hand.Scale }),
		Components.Slab({
			Kind = kind,
			Brackets = hand.Rise,
			GlowTransparency = function()
				return 0.6 - 0.3 * hand.Light()
			end,
		}, {
			Name = "Face",
			Size = UDim2.fromScale(1, 1),
			Hand.WashLayer(hand, 3, 3),
			Components.Sheen(Hand.Sheen(hand, call), 3),
			DetailParts.SlabWords({ Glyph = glyph, Word = word, Kind = kind }),
		}),
		props,
	}) :: TextButton
end

function Dialog.Build(spec: TSpec): Frame
	local tileSize = spec.Tile.Size or Layout.TILE_SIZE
	local width = Layout.WIDTH
	local buttonsGap = spec.ButtonsGap or Layout.BUTTONS_GAP
	local title, body = text(spec.Title), text(spec.Body)
	local lines = derive(function(): number
		return math.max(spec.BodyLines or Layout.BODY_LINES, linesOf(body()))
	end)
	local titleY, bodyY, _, buttonsY, height = placesOf(tileSize, Layout.BODY_LINES, buttonsGap)
	-- The buttons stand this far over the window's foot, however many lines the body takes.
	local buttonsUp = height - buttonsY
	local function sized(): (number, number)
		local _, _, bodyHeight, _, total = placesOf(tileSize, lines(), buttonsGap)
		return bodyHeight, total
	end

	-- Seconds since the dialog was opened or shut, held once every gesture is over.
	local elapsed = derive(function(): number
		return math.min(spec.Now() - spec.ToggledAt(), Timing.SETTLED)
	end)
	local shown = function(): number
		if spec.IsOpen() then return Motion.Out(Progress(elapsed(), 0, Timing.FADE)) end
		return 1 - Progress(elapsed(), 0, Timing.CLOSE)
	end
	-- 0 to 1 as a piece's own gesture runs after the dialog opens; all done while it shuts.
	local function since(delay: number, seconds: number): number
		if not spec.IsOpen() then return 1 end
		return Progress(elapsed(), delay, seconds)
	end
	-- Px a piece that drops in a beat after the dialog still stands off its place (above it), and how faded.
	local function dropping(delay: number): number
		return -math.round(Timing.DROP * (1 - Motion.Decelerate(since(delay, Timing.WORDS))))
	end
	local function faded(delay: number): number
		if not spec.IsOpen() then return 1 - shown() end
		return 1 - Motion.Out(since(delay, Timing.WORDS))
	end

	return create("Frame")({
		Name = spec.Name or "Dialog",
		Size = UDim2.fromScale(1, 1),
		BackgroundTransparency = 1,
		ZIndex = 5,
		Visible = function()
			return shown() > 0.001
		end,
		create("TextButton")({
			Name = "Dim",
			Size = UDim2.fromScale(1, 1),
			BackgroundColor3 = Color3.new(),
			BorderSizePixel = 0,
			AutoButtonColor = false,
			Text = "",
			BackgroundTransparency = function()
				return 1 - Timing.DIM * shown()
			end,
			Interactable = spec.IsOpen,
			Activated = spec.OnBack,
		}),
		create("Frame")({
			Name = "Window",
			AnchorPoint = Vector2.new(0.5, 0.5),
			Position = UDim2.fromScale(0.5, 0.5),
			Size = function()
				local _, total = sized()
				return UDim2.fromOffset(width, total)
			end,
			BackgroundTransparency = 1,
			ZIndex = 2,
			create("UIScale")({
				Scale = function()
					if spec.IsOpen() then
						return Lerp(Timing.FROM_SCALE, 1, Motion.Decelerate(Progress(elapsed(), 0, Timing.OPEN)))
					end
					return Lerp(1, Timing.TO_SCALE, Motion.Accelerate(Progress(elapsed(), 0, Timing.CLOSE)))
				end,
			}),
			-- A press on the panel stops here. A Frame lets it through to the dim, which would go back.
			create("TextButton")({
				Name = "Sink",
				Size = UDim2.fromScale(1, 1),
				BackgroundTransparency = 1,
				AutoButtonColor = false,
				Text = "",
			}),
			create("CanvasGroup")({
				Name = "Chrome",
				Position = UDim2.fromOffset(-Layout.MARGIN, -Layout.MARGIN),
				Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
				BackgroundTransparency = 1,
				GroupTransparency = function()
					return 1 - shown()
				end,
				Components.Panel({ Brackets = true, Tall = true, HasInsetLine = false }, {
					Name = "Panel",
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
					tile(spec, elapsed, width),
				}),
			}),
			-- Words fade by their own ink; only the buttons, which are built of many pieces, need a group to fade in. The
			-- title slides in from the left as every title does (ScreenMotion.Title).
			create("TextLabel")({
				Name = "Title",
				Position = function()
					local slide = ScreenMotion.Title(spec.IsOpen(), elapsed(), Timing.TITLE_DELAY)
					return UDim2.fromOffset(Layout.TITLE_X + math.round(slide), titleY)
				end,
				Size = UDim2.new(1, 0, 0, Layout.TITLE_SIZE),
				BackgroundTransparency = 1,
				FontFace = Font.Display,
				TextSize = Layout.TITLE_SIZE,
				TextColor3 = Palette.White,
				Text = title,
				ZIndex = 2,
				TextTransparency = function()
					return faded(Timing.TITLE_DELAY)
				end,
			}),
			create("TextLabel")({
				Name = "Body",
				Position = function()
					return UDim2.fromOffset(Layout.BODY_X, bodyY + dropping(Timing.BODY_DELAY))
				end,
				Size = function()
					local bodyHeight = sized()
					return UDim2.fromOffset(Layout.BODY_WIDTH, bodyHeight)
				end,
				BackgroundTransparency = 1,
				FontFace = Font.DisplayBold,
				TextSize = Layout.BODY_LINE,
				TextColor3 = Sentence.Color,
				TextWrapped = true,
				RichText = true,
				TextYAlignment = Enum.TextYAlignment.Top,
				Text = body,
				ZIndex = 2,
				TextTransparency = function()
					return faded(Timing.BODY_DELAY)
				end,
			}),
			create("CanvasGroup")({
				Name = "Buttons",
				Position = function()
					return UDim2.fromOffset(-Layout.MARGIN, dropping(Timing.BUTTONS_DELAY) - Layout.MARGIN)
				end,
				Size = UDim2.new(1, 2 * Layout.MARGIN, 1, 2 * Layout.MARGIN),
				BackgroundTransparency = 1,
				ZIndex = 2,
				GroupTransparency = function()
					return faded(Timing.BUTTONS_DELAY)
				end,
				create("Frame")({
					Position = UDim2.fromOffset(Layout.MARGIN, Layout.MARGIN),
					Size = UDim2.new(1, -2 * Layout.MARGIN, 1, -2 * Layout.MARGIN),
					BackgroundTransparency = 1,
					backButton(spec, buttonsUp),
					spec.Answer({
						-- His answer stands a px higher than CANCEL, both middles level.
						Position = UDim2.new(
							0,
							Layout.ANSWER_X + Layout.ANSWER_SIZE.X / 2,
							1,
							Layout.ANSWER_SIZE.Y / 2 - buttonsUp - 1
						),
						Size = UDim2.fromOffset(Layout.ANSWER_SIZE.X, Layout.ANSWER_SIZE.Y),
					}),
				}),
			}),
		}),
	})
end

return Dialog
