--!nonstrict
-- A class's passive on the classes screen (PlanAbilities.md: a class above Rare has one): a plate on the front of the
-- stage's floor, under the avatar, in the class's rarity: its picture in a box (rendered: a scene of its class's
-- models where it has one), PASSIVE, its name and its line. The passive is the class itself, always on and never
-- bought, so it stands with the class on its stage rather than among the abilities, whose panel is for picking and
-- levelling. It is read, never pressed: no hover and no press. It acts as
-- it lands (its picture thumps and a ring goes out of its box), as the passive will each time it goes off in a match.
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterPlayer = game:GetService("StarterPlayer")
local vide = require(ReplicatedStorage.Packages.vide)
local AbilityPicture = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.AbilityPicture)
local Components = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Components)
local Motion = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Motion)
local TextFit = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.TextFit)
local drawnHeight = require(StarterPlayer.StarterPlayerScripts.GlobalClient.Utils.drawnHeight)
local Sentence = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Sentence)
local Theme = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Theme)
local Translate = require(StarterPlayer.StarterPlayerScripts.GlobalClient.UI.Translate)
local TData = require(ReplicatedStorage.Types.TData)

local create = vide.create
local derive = vide.derive
local Palette = Theme.Palette
local Font = Theme.Font
local Progress = Motion.Progress

-- In the stage's px at 1080, x from the screen's middle: the plate's bottom and its size with a line of one row (its
-- top just over the floor's front edge, its bottom clear of EXIT's brackets), and inside it the picture's box, the
-- PASSIVE tag, the name and the line. A line too long for one row wraps, and the plate grows up by the rows it adds:
-- down, it would meet EXIT.
local Layout = table.freeze({
	BOTTOM_Y = 936,
	SIZE = Vector2.new(600, 76),
	BOX_X = 10,
	BOX_SIZE = 58,
	-- The box's stroke: a model's picture is drawn inside it (a viewport fills its whole frame, over the stroke).
	BOX_EDGE = 2,
	GLYPH = 44,
	TEXT_X = 84,
	TAG_Y = 11,
	TAG_SIZE = Vector2.new(112, 26),
	TAG_TEXT = 20,
	NAME_Y = 9,
	NAME_GAP = 12,
	NAME_TEXT = 28,
	LINE_Y = 43,
	LINE_TEXT = 20,
})

local Colors = table.freeze({
	BOX_FACE = Color3.fromRGB(40, 35, 60),
	-- The card's edge and the box's are the accent this much darker, as a class card's.
	CARD_EDGE = 0.77,
	BOX_EDGE = 0.65,
	TINT = 0.16,
})

-- Seconds and sizes of its gestures: it rises this far (px) and grows from this share as it comes in, the tag stamps
-- down from this much bigger this long after, and as it acts the picture thumps by this share, swings and turns round
-- its model (deg), and the ring grows to this many times the box as it fades.
local Gesture = table.freeze({
	RISE = 26,
	GROW_FROM = 0.9,
	IN = 0.4,
	TAG_DELAY = 0.22,
	TAG = 0.3,
	STAMP = 0.6,
	ACT_DELAY = 0.32,
	ACT = 0.6,
	THUMP = 0.35,
	SWING = 14,
	RING = 0.7,
	RING_GROWTH = 2.6,
	RING_PX = 3,
	GLOW = 0.8,
	GLOW_ACT = 0.45,
})

local Passive = {}

-- The line's width: the plate's past TEXT_X, less a pad on the right.
local LINE_WIDTH = Layout.SIZE.X - Layout.TEXT_X - 12

-- The px a line's rows past its first add, by its scale and words: the plate is built again on each pick, and measured once it
-- is drawn at its height from the first frame.
local extraByLine: { [string]: number } = {}

local function shade(color: Color3, share: number): Color3
	return Color3.new(color.R * share, color.G * share, color.B * share)
end

local function label(props: { [any]: any }): TextLabel
	return create("TextLabel")({
		BackgroundTransparency = 1,
		TextXAlignment = Enum.TextXAlignment.Left,
		TextYAlignment = Enum.TextYAlignment.Top,
		FontFace = Font.Display,
		TextColor3 = Palette.White,
		ZIndex = 5,
		props,
	})
end

-- Measures how many px `line`'s rows past its first add as they are drawn at `scale`, into the cache and `into`.
-- Measured, not read off the label: a label's TextBounds come back under the UIScale.
local function measureExtra(line: string, scale: number, into: (number) -> ())
	local row = drawnHeight("A", Font.DisplayBold, Layout.LINE_TEXT, LINE_WIDTH, scale)
	local rows = drawnHeight(line, Font.DisplayBold, Layout.LINE_TEXT, LINE_WIDTH, scale)
	if not (row and rows) then return end

	local key = `{scale}|{line}`
	extraByLine[key] = math.max(0, rows - row)
	into(extraByLine[key])
end

export type TSpec = {
	Class: TData.TClass,
	-- The clock, and when the plate starts in (the page coming up or this class picked, its own delay laid on).
	Now: () -> number,
	At: () -> number,
	-- Whether its page is on show: off it, it stands as it is and leaves with the page, fading as `Leaving` says (1
	-- solid to 0 gone, the stage's own leave).
	IsShown: () -> boolean,
	Leaving: () -> number,
	-- The page's UIScale: its words are measured as they are drawn.
	Scale: () -> number,
}

-- The plate for `spec.Class`'s passive, or nil for a class with none.
function Passive.Build(spec: TSpec): Frame?
	local passive = spec.Class.Passive
	if not passive then return nil end

	local rarity = Theme.Rarities[spec.Class.Rarity]
	local accent = rarity.Accent
	-- 0 to 1 as it comes in, and its tag; 1 off the page.
	local arrived = derive(function(): number
		if not spec.IsShown() then return 1 end
		return Progress(spec.Now(), spec.At(), Gesture.IN)
	end)
	local tagIn = derive(function(): number
		if not spec.IsShown() then return 1 end
		return Progress(spec.Now(), spec.At(), Gesture.TAG, Gesture.TAG_DELAY)
	end)
	-- Its act, 0 to 1, as it lands.
	local acting = derive(function(): number
		if not spec.IsShown() then return 1 end
		return Progress(spec.Now(), spec.At(), Gesture.ACT, Gesture.ACT_DELAY)
	end)
	local ring = derive(function(): number
		return math.min(1, acting() / Gesture.RING)
	end)
	local size = Layout.SIZE
	local box = Layout.BOX_SIZE
	-- The line as drawn, in the player's language, measured again as that changes.
	local extra = vide.source(0)
	vide.effect(function()
		local line = Translate.T(passive.Description)
		local scale = spec.Scale()
		local known = extraByLine[`{scale}|{line}`]
		if known then
			extra(known)
		else
			task.defer(measureExtra, line, scale, extra)
		end
	end)
	local height = function(): number
		return size.Y + extra()
	end

	-- Anchored at its middle for its grow-in, its bottom kept on BOTTOM_Y as its words make it taller.
	return create("Frame")({
		Name = "Passive",
		AnchorPoint = Vector2.new(0.5, 0.5),
		Position = function()
			local rise = Gesture.RISE * (1 - Motion.Decelerate(arrived()))
			return UDim2.new(0.5, 0, 0, Layout.BOTTOM_Y + math.round(rise) - height() / 2)
		end,
		Size = function()
			return UDim2.fromOffset(size.X, height())
		end,
		BackgroundTransparency = 1,
		ZIndex = 4,
		create("UIScale")({
			Scale = function()
				return Gesture.GROW_FROM + (1 - Gesture.GROW_FROM) * Motion.OutBack(arrived())
			end,
		}),
		Components.FadeGroup("Plate", function(): number
			if not spec.IsShown() then return spec.Leaving() end
			return Motion.Out(arrived())
		end, { Size = UDim2.fromScale(1, 1) }, {
			Components.Card({
				Accent = shade(accent, Colors.CARD_EDGE),
				Glow = accent,
				GlowTransparency = function()
					return Gesture.GLOW - Gesture.GLOW_ACT * Motion.Bump(acting())
				end,
				Tint = Colors.TINT,
				Edge = 3,
				Wide = true,
			}, {
				Name = "Card",
				Size = UDim2.fromScale(1, 1),
				Components.Sheen(arrived, 3),
				create("Frame")({
					Name = "GlyphBox",
					AnchorPoint = Vector2.new(0, 0.5),
					Position = UDim2.new(0, Layout.BOX_X, 0.5, 0),
					Size = UDim2.fromOffset(box, box),
					BackgroundColor3 = Colors.BOX_FACE,
					BorderSizePixel = 0,
					ZIndex = 4,
					create("UICorner")({ CornerRadius = UDim.new(0, 2) }),
					-- Over the picture: a model's shadow is drawn a little under it, across the stroke.
					Components.Border(Layout.BOX_EDGE, {
						{ Name = "Edge", Px = Layout.BOX_EDGE, Color = shade(accent, Colors.BOX_EDGE) },
					}, 8),
					-- Its scene of the class's own models rendered when it has one (the Gargoyle's statue), filling
					-- the box, else its icon.
					AbilityPicture.Icon(passive.Kind or "", {
						Rotation = function(): number
							return Gesture.SWING * Motion.Swing(acting())
						end,
						Scale = function(): number
							return 1 + Gesture.THUMP * Motion.Bump(acting())
						end,
						Icon = passive.Scene or passive.Icon,
					}, {
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = if passive.Scene
							then UDim2.fromOffset(box - 2 * Layout.BOX_EDGE, box - 2 * Layout.BOX_EDGE)
							else Components.PictureBox(Layout.GLYPH),
						ZIndex = 6,
					}),
					-- The act's ring, out of the box and away.
					create("Frame")({
						Name = "Ring",
						AnchorPoint = Vector2.new(0.5, 0.5),
						Position = UDim2.fromScale(0.5, 0.5),
						Size = function()
							local grown = 1 + (Gesture.RING_GROWTH - 1) * Motion.Decelerate(ring())
							return UDim2.fromOffset(math.round(box * grown), math.round(box * grown))
						end,
						BackgroundTransparency = 1,
						Visible = function()
							return ring() < 1
						end,
						ZIndex = 5,
						create("UICorner")({ CornerRadius = UDim.new(0, 4) }),
						create("UIStroke")({
							Color = accent,
							Thickness = Gesture.RING_PX,
							Transparency = function()
								return Motion.Accelerate(ring())
							end,
						}),
					}),
				}),
				Components.Tag({
					Accent = accent,
					Text = "PASSIVE",
					IsInk = rarity.IsInk,
					Height = Layout.TAG_SIZE.Y,
					Width = Layout.TAG_SIZE.X,
					TextSize = TextFit.Fit("PASSIVE", Layout.TAG_TEXT, Layout.TAG_SIZE.X - 12),
					Pad = 0,
				}, {
					Name = "Tag",
					AnchorPoint = Vector2.new(0.5, 0.5),
					Position = UDim2.fromOffset(
						Layout.TEXT_X + Layout.TAG_SIZE.X / 2,
						Layout.TAG_Y + Layout.TAG_SIZE.Y / 2
					),
					ZIndex = 5,
					create("UIScale")({
						Scale = function()
							local t = tagIn()
							return if t <= 0 then 0 else 1 + Gesture.STAMP * (1 - Motion.Decelerate(t))
						end,
					}),
				}),
				label({
					Name = "PassiveName",
					Position = UDim2.fromOffset(Layout.TEXT_X + Layout.TAG_SIZE.X + Layout.NAME_GAP, Layout.NAME_Y),
					Size = UDim2.fromOffset(
						size.X - Layout.TEXT_X - Layout.TAG_SIZE.X - Layout.NAME_GAP,
						Layout.NAME_TEXT
					),
					TextSize = Layout.NAME_TEXT,
					Text = string.upper(passive.Name),
				}),
				label({
					Name = "Line",
					Position = UDim2.fromOffset(Layout.TEXT_X, Layout.LINE_Y),
					Size = function()
						return UDim2.fromOffset(LINE_WIDTH, Layout.LINE_TEXT + 4 + extra())
					end,
					TextWrapped = true,
					FontFace = Font.DisplayBold,
					TextSize = Layout.LINE_TEXT,
					TextColor3 = Sentence.Color,
					RichText = true,
					AutoLocalize = false,
					Text = function()
						return Sentence.Rich(Translate.T(passive.Description))
					end,
				}),
			}),
		}),
	})
end

return Passive
